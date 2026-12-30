"""Synthesise the night at the clinic and the morning in the churchyard into assets/sounds/.

Run from the project root:
    python tools/audio/make_care_night_sounds.py                 write every file
    python tools/audio/make_care_night_sounds.py --verify        also print levels and check the ends
    python tools/audio/make_care_night_sounds.py --only disk_net write one sound and leave the rest
    python tools/audio/make_care_night_sounds.py --extras        only the four that place_mix.gd does not ask for

MSP_SOUND_DIR says where the files go, when it is not assets/sounds/.

One disk is heard in three ways. disk_net is its heads while it writes over the network: only the heads, so that
nothing is left when it is cut. disk_alone is the same disk with only its own files to work on. disk_stop is when the
power goes. That it turns is in night_fan, which goes on when the network plug is out, because a plug does not stop
a fan. The rest is hands: a switch, matches, a candle set down, an iron gate, and Marja-Leena's voice.
"""
import os
import sys

import numpy as np

import make_room_sounds as rooms
import make_sounds as base
from make_place_sounds import bubble, ease, line, on_the_phone, spoken, syllable
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sounds import RATE, SEED, add_round, band_gain, burst, decay, finish, grains, lowpass, mix, modes, noise, room, samples

if os.environ.get("MSP_SOUND_DIR"):
    # Both writers have the folder in a name of their own.
    base.OUT = rooms.OUT = os.path.abspath(os.environ["MSP_SOUND_DIR"])
    os.makedirs(base.OUT, exist_ok=True)

SPINDLE = 120.0  # Hz: 7 200 turns a minute
BLADES = 191.0   # Hz: seven blades, 1 640 turns a minute


# ---------------------------------------------------------------------------
# The disk

def in_case(sig, low, high, order=1.5):
    """Inside a shut case of tin. In the frequency domain, so that a loop still meets itself."""
    return np.fft.irfft(np.fft.rfft(sig) * band_gain(np.fft.rfftfreq(len(sig), 1.0 / RATE), low, high, order), len(sig))


def heads(rng, reach):
    """The arm is thrown to another track and stops there. The longer the way, the more of the case answers."""
    return modes(rng, 0.040, [(208.0, 0.034, 0.75 * reach), (436.0, 0.020, 0.9), (775.0, 0.013, 0.7), (1290.0, 0.007, 0.35 + 0.25 * reach)], spread=0.05)


def thrash(rng, seconds):
    """Heads that never get to rest, 9 to 16 times a second, never evenly: it reads a file, writes it, notes
    where it was, and takes the next."""
    out = np.zeros(samples(seconds))
    busy = wander(rng, seconds, 0.45)
    at = 0.0
    while at < seconds:
        rate = 12.5 + 3.5 * float(busy[min(samples(at), len(busy) - 1)])
        reach = rng.uniform(0.7, 1.2) if rng.uniform() < 0.3 else rng.uniform(0.15, 0.6)
        add_round(out, heads(rng, reach), at, (0.45 + 0.55 * reach) * rng.uniform(0.7, 1.1))
        if rng.uniform() < 0.18:  # it settles one track too far, and goes back
            add_round(out, heads(rng, 0.15), at + rng.uniform(0.012, 0.020), 0.35)
        at += rng.uniform(0.62, 1.38) / rate
    return out


def disk_net(rng):
    """Birgitta's computer, busy with everybody's files."""
    return as_loop(in_case(thrash(rng, 37.0), 180.0, 1400.0))


def disk_net_far(rng):
    """The one in the treatment room, through a door with felt round it."""
    return as_loop(in_case(thrash(rng, 41.0), 160.0, 620.0))


def night_fan(rng):
    """One 80 mm fan with dust on it, and the disk that turns behind it. Next to no air: what would hiss stays in
    the case."""
    seconds = 53.0
    out = 0.55 * unit(noise(rng, seconds, 130.0, 300.0, order=1.6, tilt=-3.0)) * (1.0 + 0.08 * wander(rng, seconds, 0.4))
    for hz, db, drift in ((BLADES, 0.0, 0.004), (2.0 * BLADES, -10.0, 0.004), (3.0 * BLADES, -19.0, 0.004),
                          (SPINDLE, -5.0, 0.0), (2.0 * SPINDLE, -14.0, 0.0), (100.0, -12.0, 0.0), (300.0, -20.0, 0.0)):
        out += 1.414 * 10.0 ** (db / 20.0) * tone(rng, seconds, hz, drift) * (1.0 + 0.14 * wander(rng, seconds, 0.5))
    return as_loop(lowpass(out, 700.0, order=1.5))


def disk_alone(rng):
    """The same heads with nobody else's files to fetch: a few throws, a wait, a few more."""
    seconds = rng.uniform(0.78, 2.45)
    parts, at = [(heads(rng, 0.9), seconds, 0.8)], 0.0  # the last one, so that it is as long as it should be
    while at < seconds - 0.08:
        for _ in range(int(rng.integers(2, 7))):
            reach = rng.uniform(0.7, 1.2) if rng.uniform() < 0.35 else rng.uniform(0.15, 0.6)
            parts.append((heads(rng, reach), at, (0.45 + 0.55 * reach) * rng.uniform(0.7, 1.1)))
            at += rng.uniform(0.085, 0.215)
            if at >= seconds - 0.08:
                break
        at += rng.uniform(0.14, 0.42)
    return as_event(rng, in_case(mix(parts, tail=0.05), 180.0, 1400.0), fade_out=0.03, vary=2.0)


def disk_stop(rng):
    """The power goes. The arm flies home and hits its stop, and what turned runs out in a second and a third."""
    falls = rng.uniform(1.22, 1.38)
    home = rng.uniform(0.045, 0.075)
    n = samples(home + falls + 0.12)
    t = np.arange(n) / RATE
    left = np.clip(1.0 - np.maximum(t - 0.02, 0.0) / (home + falls), 0.0, 1.0)  # of its speed
    out = np.zeros(n)
    for hz, level in ((SPINDLE, 0.9), (2.0 * SPINDLE, 0.7), (3.0 * SPINDLE, 0.35), (4.0 * SPINDLE, 0.22), (BLADES, 0.75), (2.0 * BLADES, 0.28)):
        out += level * np.sin(2 * np.pi * np.cumsum(hz * rng.uniform(0.99, 1.01) * left ** 1.25) / RATE + rng.uniform(0, 6.28))
    out = 0.30 * out * left ** 1.5 * ease(n, 0.012, 0.10)
    clack = mix([(heads(rng, 1.3), 0.0, 1.0), (modes(rng, 0.09, [(196.0, 0.060, 0.8), (352.0, 0.034, 0.6), (905.0, 0.012, 0.4)], spread=0.05), 0.001, 0.8), (heads(rng, 0.4), rng.uniform(0.024, 0.034), 0.4)])
    return as_event(rng, in_case(mix([(out, 0.0, 1.0), (heads(rng, 0.5), 0.004, 0.45), (clack, home, 1.0)]), 45.0, 1500.0), fade_out=0.12, vary=1.0)


# ---------------------------------------------------------------------------
# What hands do

def clinic_switch(rng):
    """A white plastic rocker from the nineties in a plastered wall: lighter than the garage's, and it is over at once."""
    pitch = rng.uniform(0.94, 1.07)
    at = rng.uniform(0.010, 0.018)
    parts = [(burst(rng, 0.006, 400.0, 2200.0, 0.005), 0.0, 0.16), (burst(rng, 0.004, 1100.0, 6500.0, 0.003), at, 0.9),
             (modes(rng, 0.05, [(890.0 * pitch, 0.018, 0.8), (1730.0 * pitch, 0.012, 0.7), (3050.0 * pitch, 0.006, 0.35), (330.0 * pitch, 0.024, 0.45)]), at + 0.0003, 0.85),
             (burst(rng, 0.003, 1400.0, 6000.0, 0.002), at + rng.uniform(0.005, 0.009), 0.28)]
    return finish(room(rng, mix(parts), wet=0.17, size=0.12, dark=2600.0), rng.uniform(-9.5, -7.5), fade_out=0.02)


def candle_light(rng):
    """A match along its box, the head catches, and it is held down in the cup until the wick has taken."""
    parts, at = [], 0.0
    if rng.uniform() < 0.4:  # the first one only scratches
        parts.append((grains(rng, 0.10, 1500.0, 0.004, 900.0, 5200.0, shape=lambda a: 1.0 - a), 0.0, 0.45))
        at = rng.uniform(0.28, 0.40)
    scratch = rng.uniform(0.11, 0.17)
    parts.append((grains(rng, scratch, 2000.0, 0.004, 700.0, 4200.0, shape=lambda a: 0.35 + 0.65 * a), at, 0.75))
    at += scratch * 0.85
    flare_s = rng.uniform(0.50, 0.70)
    n = samples(flare_s)
    x = np.arange(n) / n
    flap = np.clip(1.0 + 0.75 * wander(rng, flare_s, 26.0, n), 0.1, 1.8)
    flare = unit(noise(rng, flare_s, 380.0, 2400.0)[:n]) * np.exp(-9.0 * x) + 0.6 * unit(noise(rng, flare_s, 110.0, 480.0)[:n]) * x ** 0.3 * np.exp(-4.0 * x)
    parts.append((flare * flap * ease(n, 0.006, 0.15), at, 0.30))
    at += flare_s * 0.75
    for _ in range(int(rng.integers(3, 8))):  # damp in the wick
        parts.append((burst(rng, 0.005, 900.0, 5200.0, 0.004), at + rng.uniform(0.0, 0.55), rng.uniform(0.05, 0.22)))
    return finish(room(rng, mix(parts), wet=0.05, size=0.04), rng.uniform(-12.5, -10.5), fade_out=0.06)


def candle_down(rng):
    """A full grave candle pressed down into a few centimetres of new snow: it packs, and is turned once so that it stands."""
    long = rng.uniform(0.20, 0.28)
    turn_s = rng.uniform(0.13, 0.19)
    parts = [(grains(rng, long, 1200.0, 0.010, 240.0, 1900.0, shape=lambda a: a ** 0.6 * (1.0 - a) ** 0.6), 0.0, 1.0),
             (burst(rng, 0.07, 60.0, 280.0, 0.055), long * 0.75, 0.50),
             (grains(rng, turn_s, 800.0, 0.008, 420.0, 2500.0, shape=lambda a: np.sin(np.pi * a)), long + rng.uniform(0.05, 0.10), 0.45)]
    lid = rng.uniform(2350.0, 2700.0)  # the tin lid is loose
    for at, level in ((long * 0.8, 0.10), (long * 0.8 + rng.uniform(0.03, 0.05), 0.05)):
        parts.append((modes(rng, 0.05, [(lid, 0.024, 1.0), (lid * 1.51, 0.014, 0.6)]), at, level))
    return finish(lowpass(mix(parts), 4200.0, 1.0), rng.uniform(-14.0, -11.5), fade_out=0.06)


def candle_counter(rng):
    """The same candle on the reception's counter: wax in a plastic cup on laminate, put down by somebody who takes care."""
    pitch = rng.uniform(0.94, 1.07)
    rim = rng.uniform(0.028, 0.050)
    parts = [(burst(rng, 0.018, 120.0, 1200.0, 0.014), 0.0, 0.55), (modes(rng, 0.10, [(168.0 * pitch, 0.050, 0.8), (347.0 * pitch, 0.032, 0.6), (810.0 * pitch, 0.018, 0.6)], spread=0.04), 0.0005, 0.6),
             (burst(rng, 0.022, 90.0, 850.0, 0.018), rim, 1.0), (modes(rng, 0.12, [(141.0 * pitch, 0.060, 1.0), (298.0 * pitch, 0.036, 0.6), (690.0 * pitch, 0.020, 0.7)], spread=0.04), rim + 0.0005, 0.9),
             (modes(rng, 0.05, [(2480.0 * pitch, 0.026, 1.0), (3700.0 * pitch, 0.014, 0.5)]), rim + 0.004, 0.13)]
    return finish(room(rng, mix(parts), wet=0.13, size=0.10, dark=2400.0), rng.uniform(-7.5, -5.5), fade_out=0.04)


def gate_iron(rng):
    """One leaf of the churchyard's gate: forty kilos on two pins that want oil, and its foot goes through the snow."""
    long = rng.uniform(0.95, 1.25)
    n = samples(long)
    pitch = rng.uniform(0.94, 1.06)
    speed = np.clip(line(n, [[0.0, 0.0], [0.12, 0.6], [long * 0.45, 1.0], [long - 0.15, 0.55], [long, 0.0]]), 0.0, 1.0)
    rate = (28.0 + 62.0 * speed ** 1.3) * pitch * (1.0 + 0.16 * wander(rng, long, 7.0, n))
    ticks = np.nonzero(np.diff(np.floor(np.cumsum(rate) / RATE)) > 0)[0]
    pulses = np.zeros(n)
    pulses[ticks] = rng.uniform(0.35, 1.0, len(ticks))
    iron = modes(rng, 0.12, [(327.0 * pitch, 0.070, 1.0), (764.0 * pitch, 0.060, 0.8), (1210.0 * pitch, 0.042, 0.45), (2140.0 * pitch, 0.022, 0.18)], spread=0.02)
    cry = np.convolve(pulses, iron)[:n] * np.clip(0.45 + 0.9 * wander(rng, long, 4.0, n), 0.04, 1.3) * speed ** 0.7
    snow = grains(rng, long, 700.0, 0.012, 240.0, 1700.0)[:n] * speed
    clank = mix([(burst(rng, 0.008, 400.0, 3400.0, 0.006), 0.0, 0.7), (modes(rng, 0.40, [(287.0 * pitch, 0.26, 0.8), (655.0 * pitch, 0.20, 1.0), (1384.0 * pitch, 0.13, 0.55), (2270.0 * pitch, 0.07, 0.25)], spread=0.03), 0.0004, 0.7)])
    parts = [(clank, 0.0, 0.55), (0.45 * cry, 0.05, 1.0), (snow, 0.06, 0.55), (burst(rng, 0.12, 50.0, 260.0, 0.09), 0.03 + long, 0.55),
             (clank, 0.04 + long, rng.uniform(0.16, 0.30))]
    return finish(lowpass(mix(parts), 4800.0, 1.0), rng.uniform(-11.0, -9.0), fade_out=0.08)


# ---------------------------------------------------------------------------
# Marja-Leena

def marja_says(rng, take):
    """Slow and level, and set down whole. In every third one there are two notes, the second three semitones up."""
    seconds = rng.uniform(0.115, 0.140)
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    pitch = 150.0 * rng.uniform(0.975, 1.025) * (1.01 - 0.025 * x)
    two = take % 3 == 0
    if two:
        pitch *= 1.0 + (2.0 ** (3.0 / 12.0) - 1.0) / (1.0 + np.exp(-(x - 0.46) / 0.016))
    out = syllable(rng, seconds, pitch, [(440.0, 120.0, 1.0), (1150.0, 170.0, 0.80), (2300.0, 280.0, 0.24)],
                   tilt=0.98, breath=0.022, attack=0.012, hold=1.1 if two else 0.70, shake=0.05)
    if two:
        out *= 1.0 - 0.55 * np.exp(-0.5 * ((x - 0.46) / 0.05) ** 2)
    return out


def voice_marja(rng, take):
    return spoken(rng, marja_says(rng, take), fade_out=0.022)


def voice_marja_phone(rng, take):
    """The same syllable as voice_marja_<take>, through a telephone."""
    return on_the_phone(rng, voice_marja(np.random.default_rng([SEED, SEED_OF["voice_marja"], take]), take))


# ---------------------------------------------------------------------------
# Not asked for by place_mix.gd

def marja_step(rng):
    """Worn winter boots with rubber soles on the clinic's vinyl floor. She does not lift them more than she has to."""
    pitch, roll = rng.uniform(0.90, 1.10), rng.uniform(0.13, 0.19)
    parts = [(burst(rng, 0.045, 60.0 * pitch, 380.0 * pitch, 0.038), 0.0, 1.0), (modes(rng, 0.06, [(118.0 * pitch, 0.036, 0.7), (231.0 * pitch, 0.022, 0.4)], spread=0.05), 0.0005, 0.6),
             (grains(rng, roll, 500.0, 0.007, 500.0, 2600.0, shape=lambda a: np.sin(np.pi * a)), 0.02, 0.22), (burst(rng, 0.030, 90.0 * pitch, 620.0 * pitch, 0.024), roll, 0.42)]
    return finish(room(rng, mix(parts), wet=0.16, size=0.11, dark=2200.0), rng.uniform(-14.0, -11.5), fade_out=0.03)


def thermos(rng):
    """The cup is screwed off, the stopper gives, and it is half filled."""
    parts, at = [], 0.0
    for _ in range(int(rng.integers(2, 4))):
        long = rng.uniform(0.16, 0.24)
        parts.append((grains(rng, long, 700.0, 0.007, 500.0, 2800.0, shape=lambda a: np.sin(np.pi * a)), at, 0.40))
        at += long + rng.uniform(0.09, 0.16)
    parts += [(burst(rng, 0.030, 180.0, 1400.0, 0.024), at, 0.8), (modes(rng, 0.09, [(410.0, 0.050, 0.8), (930.0, 0.026, 0.4)], spread=0.06), at, 0.5)]
    at += rng.uniform(0.45, 0.65)
    begins, long = at, rng.uniform(1.0, 1.4)
    while at < begins + long:  # the cup sings higher as it fills
        full = (at - begins) / long
        parts.append((bubble(rng, rng.uniform(420.0, 760.0) * (1.0 + 0.9 * full), rng.uniform(0.030, 0.060), rng.uniform(0.0, 4.0)), at, rng.uniform(0.10, 0.45) * np.sin(np.pi * min(0.95, full + 0.08)) ** 0.5))
        at += rng.uniform(0.010, 0.034)
    return finish(room(rng, lowpass(mix(parts), 3600.0), wet=0.08, size=0.06), rng.uniform(-15.0, -13.0), fade_out=0.06)


def step_thin_snow(rng):
    """Two centimetres of new snow with gravel under it: a short crunch, and then the stones."""
    pitch, roll = rng.uniform(0.88, 1.12), rng.uniform(0.14, 0.20)
    parts = [(grains(rng, roll + 0.03, 1300.0, 0.009, 280.0, 2300.0, shape=lambda a: a ** 0.3 * (1.0 - a)), 0.0, 1.0), (burst(rng, 0.05, 60.0 * pitch, 300.0 * pitch, 0.042), 0.006, 0.55),
             (grains(rng, 0.10, 380.0, 0.006, 700.0, 3600.0, shape=lambda a: (1.0 - a) ** 1.4), 0.035, 0.40), (grains(rng, 0.10, 600.0, 0.007, 500.0, 2800.0, shape=lambda a: (1.0 - a) ** 1.6), roll, 0.50)]
    return finish(lowpass(mix(parts), 4400.0, 1.0), rng.uniform(-13.0, -10.5), fade_out=0.05)


def churchyard_air(rng):
    """Open air over snow before the town is up. No gusts, no bird: something wide and low that leans a little."""
    seconds = 59.0
    far = unit(noise(rng, seconds, 50.0, 150.0, order=1.5, tilt=-3.0)) * (1.0 + 0.35 * wander(rng, seconds, 0.10))
    near = 0.30 * unit(noise(rng, seconds, 160.0, 420.0, order=1.6, tilt=-3.0)) * np.clip(0.6 + 0.7 * wander(rng, seconds, 0.16), 0.0, 1.3) ** 1.5
    return as_loop(far + near)


# ---------------------------------------------------------------------------
# (name, seed, takes, maker). A maker with a second argument is told which take it is.
# From 641: make_call_sounds.py and make_ladder_sounds.py have numbers between 601 and 621.

LOOPS = [("disk_net", 641, 0, disk_net), ("disk_net_far", 642, 0, disk_net_far), ("night_fan", 643, 0, night_fan)]
ROOM = [("disk_alone", 651, 8, disk_alone), ("disk_stop", 652, 4, disk_stop)]
HANDS = [
    ("candle_light", 661, 4, candle_light),
    ("candle_down", 662, 4, candle_down),
    ("candle_counter", 663, 4, candle_counter),
    ("gate_iron", 664, 4, gate_iron),
    ("clinic_switch", 665, 4, clinic_switch),
]
VOICES = [("voice_marja", 671, 7, voice_marja), ("voice_marja_phone", 672, 7, voice_marja_phone)]
EXTRA_LOOPS = [("churchyard_air", 681, 0, churchyard_air)]
EXTRA_HANDS = [("marja_step", 682, 6, marja_step), ("thermos", 683, 4, thermos), ("step_thin_snow", 684, 6, step_thin_snow)]
SEED_OF = {name: seed for name, seed, _takes, _maker in VOICES}


def build(only=None, extras=False):
    written = []
    for kind in (EXTRA_LOOPS, EXTRA_HANDS) if extras else (LOOPS, ROOM, HANDS, VOICES):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            if takes == 0:
                sig = write_half(name, maker(np.random.default_rng([SEED, seed, 0])), loop=True)
                if abs(sig[0] - sig[-1]) > np.percentile(np.abs(np.diff(sig)), 99.9):
                    print("%s CLICKS where it goes round" % name)
            for take in range(1, takes + 1):
                rng = np.random.default_rng([SEED, seed, take])
                sig = maker(rng, take) if kind is VOICES else maker(rng)
                (write_half if kind is ROOM else base.write)("%s_%d" % (name, take), sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None, "--extras" in sys.argv)
    print("CARE_NIGHT_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table([name for name in names if name not in [loop[0] for loop in LOOPS + EXTRA_LOOPS]]) else 0)
