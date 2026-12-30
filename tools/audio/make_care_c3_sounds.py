"""Synthesise the start lamp in the office and the call to the cleaner into assets/sounds/.

Run from the project root:
    python tools/audio/make_care_c3_sounds.py                    write every file
    python tools/audio/make_care_c3_sounds.py --verify           also print levels and check the ends and the seam
    python tools/audio/make_care_c3_sounds.py --only relay_old   write one sound and leave the rest

MSP_SOUND_DIR says where the files go, when it is not assets/sounds/.

The lamp is one thing: a steel plate from a folkrace track, with rust from its edges, on two chains that do not match.
So the plate has one set of notes, PLATE, and they are heard after a relay as well as when it is hung.
The vacuum cleaner is one machine too. vacuum_phone is it at full speed and vacuum_down_phone is the same motor with the
same strength when it is switched off, so that one can lead over into the other.
"""
import functools
import os
import sys

import numpy as np

import make_room_sounds as rooms
import make_sounds as base
from make_place_sounds import as_loud, ease
from make_room_sounds import LOOP_LOUDNESS, unit, wander, weighted_rms, write_half
from make_sounds import HIGH_LOUDNESS, RATE, SEED, band_gain, burst, finish, grains, lowpass, mix, modes, noise, room, samples

if os.environ.get("MSP_SOUND_DIR"):
    # Both writers have the folder in a name of their own.
    base.OUT = rooms.OUT = os.path.abspath(os.environ["MSP_SOUND_DIR"])
os.makedirs(base.OUT, exist_ok=True)


def until_gone(sig, under=60.0):
    """Without what nobody hears at the end of it: more than that many dB under the top."""
    return sig[:np.nonzero(np.abs(sig) > np.max(np.abs(sig)) * 10.0 ** (-under / 20.0))[0][-1] + 1]


def after(seconds, sig):
    """A little nothing in front. A filter that looks both ways would else put the first click at the end too."""
    return np.concatenate([np.zeros(samples(seconds)), sig])


# ---------------------------------------------------------------------------
# The start lamp

# 62 x 24 cm of 2 mm steel, with mud and rust on it: (Hz, seconds until it is gone, level). Rust eats the high ones.
PLATE = ((243.0, 0.42, 0.50), (391.0, 0.50, 0.80), (567.0, 0.38, 1.00), (838.0, 0.33, 0.75), (1127.0, 0.25, 0.70),
         (1493.0, 0.20, 0.50), (1986.0, 0.14, 0.36), (2617.0, 0.09, 0.22))


def plate(rng, damp=1.0):
    """The plate answers. Where it is struck decides which of its notes are heard, never what they are."""
    return modes(rng, 0.55, [(hz, fall * damp * rng.uniform(0.85, 1.15), level * rng.uniform(0.15, 1.0)) for hz, fall, level in PLATE], spread=0.004)


# What each take does: (how hard the armature lands, ms before it lands, ms to each bounce, how much of the plate, how
# long it rings, the pitch of the box).
# 1 and 4 pull in, 2 and 5 let go, and 3 is the one that sticks a little first.
RELAY_TAKES = ((1.00, 3.5, (2.6, 4.1), 0.34, 1.0, 1.00), (0.72, 1.2, (4.8, 9.4, 12.6), 0.20, 0.6, 0.82), (0.90, 14.0, (2.2,), 0.46, 1.2, 0.92),
               (1.10, 5.8, (6.2, 9.0), 0.26, 0.75, 1.14), (0.62, 0.8, (8.1, 14.8, 19.4, 22.7), 0.36, 0.9, 0.74))


def relay_old(rng, take):
    """A 12 V relay out of a car, in a grey box screwed to the plate. The armature lands, the contacts bounce, and the
    plate goes on for a moment. No room: the box is shut and everything in it is dry."""
    lands, wait, bounces, rings, damp, pitch = RELAY_TAKES[(take - 1) % len(RELAY_TAKES)]
    pitch *= rng.uniform(0.97, 1.03)
    at = wait / 1000.0
    clack = [(burst(rng, 0.004, 700.0, 5200.0, 0.0030), at, 1.0),
             (modes(rng, 0.040, [(690.0 * pitch, 0.017, 0.9), (1340.0 * pitch, 0.011, 0.8), (2480.0 * pitch, 0.006, 0.5), (365.0 * pitch, 0.022, 0.6)], spread=0.03), at + 0.0002, 0.85)]
    parts = [(sig, start, level * lands) for sig, start, level in clack]
    parts.append((burst(rng, 0.003, 500.0, 2600.0, 0.0024), 0.0, 0.20))  # the coil takes hold, or lets go
    for i, later in enumerate(bounces):
        parts.append((burst(rng, 0.0025, 1500.0, 6200.0, 0.0016), at + later / 1000.0, 0.42 * 0.62 ** i * rng.uniform(0.8, 1.2)))
    parts.append((plate(rng, damp), at + 0.0008, rings * 0.5))
    return finish(until_gone(lowpass(after(0.003, mix(parts)), 5600.0, 1.0)), rng.uniform(-9.5, -7.5), fade_out=0.06)


def link(rng, size):
    """One link of chain against iron. Size 1 is the thin chain, 1.5 the heavy one."""
    return modes(rng, 0.11, [(2310.0 / size, 0.060, 0.7), (3870.0 / size, 0.045, 1.0), (5480.0 / size, 0.028, 0.6), (7150.0 / size, 0.014, 0.3)], spread=0.09)


def chain(rng, seconds, size, count):
    """A bit of chain that is moved: links that fall over each other, closer at first."""
    parts = [(link(rng, size), seconds * rng.uniform(0.0, 1.0) ** 1.4, rng.uniform(0.12, 1.0) ** 1.5) for _ in range(count)]
    return mix(parts + [(grains(rng, seconds, 500.0, 0.004, 1400.0, 5200.0, shape=lambda a: 1.0 - 0.7 * a), 0.0, 0.18)])


def on_the_hook(rng, size):
    """The chain goes over a screw hook in the window's wooden frame and takes the weight."""
    slips = rng.uniform(0.035, 0.065)
    return mix([(link(rng, size), 0.0, 0.8), (link(rng, size * 1.08), slips, 0.55), (burst(rng, 0.020, 180.0, 1500.0, 0.015), slips, 0.5),
                (modes(rng, 0.07, [(312.0, 0.040, 0.8), (655.0, 0.024, 0.5)], spread=0.05), slips + 0.0004, 0.45)])


def against_wood(rng, strength):
    """The lower edge of the plate against painted wood. The softer it comes, the less of the steel is heard."""
    return strength * mix([(burst(rng, 0.018, 140.0, 1300.0, 0.013), 0.0, 1.0),
                           (modes(rng, 0.09, [(196.0, 0.050, 0.8), (428.0, 0.032, 0.7), (905.0, 0.014, 0.35)], spread=0.05), 0.0004, 0.8),
                           (plate(rng, 0.7), 0.0008, 0.16 + 0.22 * strength)])


def lamp_hang(rng):
    """Up with the thin chain, then with the heavy one, and the plate swings in against the frame until it hangs still."""
    parts = [(chain(rng, rng.uniform(0.20, 0.32), 1.0, int(rng.integers(6, 11))), 0.0, 0.36)]
    at = rng.uniform(0.30, 0.42)
    parts += [(on_the_hook(rng, 1.0), at, 0.80), (against_wood(rng, rng.uniform(0.40, 0.60)), at + rng.uniform(0.09, 0.15), 0.9)]
    at += rng.uniform(0.42, 0.60)
    parts.append((chain(rng, rng.uniform(0.24, 0.36), 1.5, int(rng.integers(7, 12))), at, 0.42))
    at += rng.uniform(0.34, 0.46)
    parts.append((on_the_hook(rng, 1.5), at, 1.0))
    at += rng.uniform(0.10, 0.16)
    strength = rng.uniform(0.70, 0.90)
    for _ in range(int(rng.integers(3, 5))):
        parts.append((against_wood(rng, strength), at, 0.9))
        if rng.uniform() < 0.6:  # the chain follows
            parts.append((link(rng, 1.5), at + rng.uniform(0.02, 0.07), 0.16 * strength))
        at += rng.uniform(0.17, 0.25) * (0.55 + 0.45 * strength)
        strength *= rng.uniform(0.42, 0.62)
    return finish(until_gone(room(rng, lowpass(after(0.003, mix(parts)), 7000.0, 1.0), wet=0.11, size=0.11, dark=3000.0)), rng.uniform(-9.0, -7.0), fade_out=0.10)


# ---------------------------------------------------------------------------
# At the other end of the call

TURNS = 238.0   # Hz: 14 280 turns a minute, a tired motor from the eighties
BLADES = 7      # on its fan, so it sings at 1 666 Hz
STEADY = 23.0   # seconds, a whole number, so that everything below meets itself


def spectrum_gain(sig, curve):
    """In the frequency domain, so that a loop still meets itself."""
    return np.fft.irfft(np.fft.rfft(sig) * curve(np.fft.rfftfreq(len(sig), 1.0 / RATE)), len(sig))


def cupboard(freqs):
    """Between shelves, with the door ajar: it booms at the width, the depth and the height, and the rest is dull."""
    gain = np.full_like(freqs, 0.55)
    for hz, wide, level in ((322.0, 34.0, 1.00), (548.0, 48.0, 0.85), (795.0, 60.0, 0.55), (1260.0, 110.0, 0.30)):
        gain += level * np.exp(-0.5 * ((freqs - hz) / wide) ** 2)
    return gain * band_gain(freqs, None, 2100.0, 0.8)


def telephone(rng, sig):
    """A landline in 2008: 300 to 3400 Hz, 8000 samples a second, and 8 bits with the small steps for what is quiet, as
    the exchange does it. The line is never quite silent while somebody holds it. The strength is kept, so that two sounds from the same call can follow each other."""
    live = 0.0016 * unit(noise(rng, len(sig) / RATE, 350.0, 3000.0, tilt=-3.0))
    band = np.tanh(spectrum_gain(sig + live, lambda f: band_gain(f, 300.0, 3400.0, 6.0)))
    held = band[(np.arange(len(band)) * 8000 // RATE) * RATE // 8000]
    squeeze = np.log1p(255.0)
    coded = np.round(np.sign(held) * np.log1p(255.0 * np.abs(held)) / squeeze * 127.0) / 127.0
    out = np.sign(coded) * np.expm1(np.abs(coded) * squeeze) / 255.0
    return spectrum_gain(out, lambda f: band_gain(f, 300.0, 3400.0, 6.0))


def machine(rng, turned, speed):
    """The vacuum cleaner. turned is how many turns the motor has made, speed is 1 when it runs as it should."""
    n = len(turned)
    seconds = n / RATE
    turn = 2 * np.pi * turned
    motor = np.zeros(n)
    for times, level in ((1, 0.55), (2, 0.50), (3, 0.26), (4, 0.20), (5, 0.10), (BLADES - 1, 0.07), (BLADES, 0.34), (BLADES + 1, 0.08), (2 * BLADES, 0.12)):
        motor += level * np.sin(times * turn + rng.uniform(0, 6.28)) * (1.0 + 0.25 * wander(rng, seconds, 1.3, n))
    bearing = unit(noise(rng, seconds, 420.0, 2300.0)[:n]) * np.clip(np.sin(turn + 0.8), 0.0, 1.0) ** 3
    bright = unit(noise(rng, seconds, 700.0, 4200.0, order=1.2, tilt=-2.0)[:n])
    dull = unit(noise(rng, seconds, 200.0, 900.0, order=1.2, tilt=-3.0)[:n])
    # The nozzle lies on the floor and the hose moves a little: the air never goes quite evenly.
    breath = 1.0 + 0.13 * wander(rng, seconds, 0.8, n) + 0.06 * wander(rng, seconds, 5.0, n)
    air = (0.50 * bright * speed ** 2.3 + 0.55 * dull * speed ** 1.4) * breath
    return 0.30 * spectrum_gain(0.85 * motor * speed ** 0.8 + 0.30 * bearing * speed + air, cupboard)


def steady(rng):
    n = samples(STEADY)
    pace = 1.0 + 0.006 * wander(rng, STEADY, 0.6) + 0.002 * wander(rng, STEADY, 4.0)  # it pulls harder, and slows
    turned = np.cumsum(pace) * TURNS / RATE
    turned += (round(turned[-1]) - turned[-1]) * np.arange(1, n + 1) / n
    out = telephone(rng, machine(rng, turned, pace))
    return out - np.mean(out)


@functools.cache
def as_strong_as_the_loop():
    """What the loop is multiplied with. The run-down gets the same."""
    return 10.0 ** ((LOOP_LOUDNESS - weighted_rms(steady(np.random.default_rng([SEED, SEED_OF["vacuum_phone"], 0])))) / 20.0)


def vacuum_phone(rng):
    """It runs in the cupboard behind Marja-Leena."""
    out = steady(rng)
    return out * 10.0 ** ((LOOP_LOUDNESS - weighted_rms(out)) / 20.0)


def tick(rng, pitch):
    """Thin brown plastic: the lid over the dust bag."""
    return mix([(burst(rng, 0.006, 500.0, 3400.0, 0.004), 0.0, 0.8), (modes(rng, 0.05, [(610.0 * pitch, 0.026, 0.8), (1090.0 * pitch, 0.018, 0.9), (1870.0 * pitch, 0.009, 0.5)], spread=0.05), 0.0003, 0.7)])


def vacuum_down_phone(rng):
    """The foot on its button. The air goes first, then the note, and the fan runs on until the bearing holds it. In the
    last turns the lid rattles, and then the hose sinks down."""
    falls = rng.uniform(2.35, 2.60)
    n = samples(falls + 0.32)
    t = np.arange(n) / RATE
    # Air holds it back at speed and the bearing when it is slow: that is a tangent, not a straight line.
    dry = rng.uniform(0.62, 0.80)
    speed = dry * np.tan(np.arctan(1.0 / dry) * np.clip(1.0 - np.maximum(t - 0.03, 0.0) / falls, 0.0, 1.0))
    turned = np.cumsum(speed) * TURNS / RATE
    out = machine(rng, turned, speed)

    pitch = rng.uniform(0.92, 1.08)
    extra = [(np.zeros(n - samples(0.02)), 0.0, 0.0), (tick(rng, 0.7), 0.012, 0.14)]
    # The lid is thrown up every third turn as soon as there is no air to hold it down.
    loose = np.clip((0.30 - speed) / 0.14, 0.0, 1.0) * np.clip(speed / 0.05, 0.0, 1.0) ** 0.6
    for i in np.nonzero(np.diff(np.floor(turned / 3.0)) > 0)[0]:
        if loose[i] > 0.05 and rng.uniform() < 0.85:
            extra.append((tick(rng, pitch), i / RATE, 0.24 * loose[i] * rng.uniform(0.3, 1.0)))
    at = falls - rng.uniform(0.02, 0.10)
    for level in (0.42, 0.24, 0.13)[:int(rng.integers(2, 4))]:  # the hose: ribbed plastic that settles
        extra.append((tick(rng, pitch * 0.62), at, level * rng.uniform(0.8, 1.2)))
        extra.append((grains(rng, 0.05, 900.0, 0.004, 500.0, 2600.0, shape=lambda a: 1.0 - a), at + 0.006, level * 0.5))
        at += rng.uniform(0.065, 0.105)
    out += spectrum_gain(mix(extra)[:n], cupboard)
    out = telephone(rng, out)
    return (out - np.mean(out)) * ease(n, 0.012, 0.10) * as_strong_as_the_loop()


def plug_in_phone(rng):
    """A flat hand on the wall, the pins look for the holes, and the plug goes home in a socket behind the shelf.
    She holds the telephone with her shoulder."""
    find, drag = 0.16, rng.uniform(0.10, 0.13)
    home = find + rng.uniform(0.07, 0.10) + drag
    wall = modes(rng, 0.10, [(337.0, 0.050, 0.9), (521.0, 0.036, 0.7), (884.0, 0.020, 0.5), (1610.0, 0.009, 0.3)], spread=0.03)
    parts = [(burst(rng, 0.030, 200.0, 1300.0, 0.024), 0.0, 0.16),
             (burst(rng, 0.006, 500.0, 3400.0, 0.005), find, 0.32), (burst(rng, 0.005, 600.0, 3200.0, 0.004), find + rng.uniform(0.035, 0.055), 0.24),
             (grains(rng, drag, 1400.0, 0.005, 400.0, 2700.0, shape=lambda a: 0.35 + 0.65 * a), home - drag, 0.28),
             (burst(rng, 0.040, 250.0, 1200.0, 0.030), home, 1.0), (burst(rng, 0.006, 800.0, 3600.0, 0.005), home, 0.55), (wall, home + 0.0004, 0.9),
             (grains(rng, 0.12, 500.0, 0.007, 500.0, 2200.0, shape=lambda a: np.sin(np.pi * a)), home + 0.09, 0.10)]  # the hand lets go of the lead
    heard = spectrum_gain(after(0.015, mix(parts, tail=0.09)), cupboard)
    return as_loud(rng, finish(telephone(rng, 1.6 * heard / np.max(np.abs(heard))), -12.0, fade_out=0.05), HIGH_LOUDNESS + 1.0)


# ---------------------------------------------------------------------------
# (name, seed, takes, maker). A maker with a second argument is told which take it is.
# From 691: make_care_night_sounds.py has numbers up to 684.

LOOPS = [("vacuum_phone", 691, 0, vacuum_phone)]
PHONE = [("vacuum_down_phone", 692, 2, vacuum_down_phone), ("plug_in_phone", 693, 0, plug_in_phone)]  # 22 kHz is plenty
LAMP = [("relay_old", 694, 5, relay_old), ("lamp_hang", 695, 3, lamp_hang)]
SEED_OF = {name: seed for name, seed, _takes, _maker in LOOPS + PHONE + LAMP}


def build(only=None):
    """Writes them, and gives their names and how many loops click where they go round."""
    written, clicks = [], 0
    for kind in (LOOPS, PHONE, LAMP):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            if kind is LOOPS:
                sig = write_half(name, maker(np.random.default_rng([SEED, seed, 0])), loop=True)
                seam, most = abs(sig[0] - sig[-1]), np.percentile(np.abs(np.diff(sig)), 99.9)
                clicks += seam > most
                print("%s goes round with a step of %.5f, and its own steps go up to %.5f%s" % (name, seam, most, "  <-- CLICK" if seam > most else ""))
            for take in range(1, takes + 1) if takes else [0] if kind is not LOOPS else []:
                rng = np.random.default_rng([SEED, seed, take])
                sig = maker(rng, take) if maker is relay_old else maker(rng)
                (write_half if kind is PHONE else base.write)("%s_%d" % (name, take) if take else name, sig)
            written.append(name)
    return written, clicks


if __name__ == "__main__":
    names, wrong = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("CARE_C3_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        import measure_sounds
        measure_sounds.OUT = base.OUT
        wrong += measure_sounds.table([name for name in names if name not in [loop[0] for loop in LOOPS]])
    sys.exit(1 if wrong else 0)
