"""Synthesise what the garage sounds like by itself into assets/sounds/.

Run from the project root:
    python tools/audio/make_room_sounds.py                 write every file
    python tools/audio/make_room_sounds.py --verify        also print levels and check the seams
    python tools/audio/make_room_sounds.py --only car_wet  write one sound and leave the rest

There is no sound of "a room" here. Every file is one thing that stands somewhere: a fan, a
ballast, a car on the street. game/audio/room_ambience.gd puts each where it belongs and
game/audio/room_mix.gd says how loud and how often.

Every loop has the same loudness in its file, and so has every single sound, so that the levels in
room_mix.gd can be compared with each other. The loops are longer than 30 s, of lengths that
do not divide each other, and hold nothing that happens: only things that go on. They are made
in the frequency domain over their whole length, so the end meets the beginning by itself.

In Godot the loops are imported without compression (compress/mode=0 in their .import files): the
compressed kind lays a hiss under a pure tone.
"""
import os
import sys
import wave

import numpy as np

from make_sounds import OUT, RATE, SEED, band_gain, burst, decay, finish, grains, lowpass, loudness, mix, modes, noise, room, samples

LOOP_LOUDNESS = -36.0   # dB(A), the whole loop
EVENT_LOUDNESS = -24.0  # dB(A), the loudest 40 ms


# ---------------------------------------------------------------------------
# Building blocks

def wander(rng, seconds, fastest_hz, n=None):
    """A slow random line round 0, about 1 at its widest, that ends where it began."""
    n = n or samples(seconds)
    spectrum = np.zeros(n // 2 + 1, dtype=complex)
    top = max(2, int(fastest_hz * seconds))
    spectrum[1:top + 1] = rng.standard_normal(top) + 1j * rng.standard_normal(top)
    line = np.fft.irfft(spectrum, n)
    return line / np.max(np.abs(line))


def tone(rng, seconds, hz, drift=0.0):
    """A sine that keeps its phase over the seam. drift is how far the pitch wanders, 0.01 = 1 %."""
    n = samples(seconds)
    turns = round(hz * seconds)
    speed = turns / n * (1.0 + drift * wander(rng, seconds, 0.4))
    phase = np.cumsum(speed)
    phase += (turns - phase[-1]) * np.arange(1, n + 1) / n
    return np.sin(2 * np.pi * phase + rng.uniform(0, 6.28))


def unit(sig):
    return sig / (np.sqrt(np.mean(sig ** 2)) + 1e-12)


def weighted_rms(sig):
    freqs = np.fft.rfftfreq(len(sig), 1.0 / RATE)
    f2 = np.maximum(freqs, 1.0) ** 2
    curve = 12194.0 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    heard = np.fft.irfft(np.fft.rfft(sig) * curve * 1.2589, len(sig))
    return 10.0 * np.log10(np.mean(heard ** 2) + 1e-14)


def as_loop(sig):
    sig = sig - np.mean(sig)
    return sig * 10.0 ** ((LOOP_LOUDNESS - weighted_rms(sig)) / 20.0)


def as_event(rng, sig, fade_out=0.02, vary=1.5):
    """Same loudness for all of them, give or take: the real thing is never equally loud."""
    done = finish(sig, -12.0, fade_out=fade_out)
    done *= 10.0 ** ((EVENT_LOUDNESS + rng.uniform(-vary, vary) - loudness(done)) / 20.0)
    peak = np.max(np.abs(done))
    return done if peak < 0.7 else done * 0.7 / peak


# ---------------------------------------------------------------------------
# What goes on

def tube_hum(rng):
    """The ballast in the lamp: iron pulled a hundred times a second. Only overtones of 100 Hz,
    no noise. The old one was carried by hiss, and hiss is what was heard."""
    seconds = 41.0
    out = np.zeros(samples(seconds))
    for k, db in ((1, 0.0), (2, -7.0), (3, -13.0), (4, -16.0), (5, -23.0), (6, -21.0), (8, -29.0), (10, -33.0), (12, -38.0)):
        out += 10.0 ** (db / 20.0) * tone(rng, seconds, 100.0 * k) * (1.0 + 0.10 * wander(rng, seconds, 0.25))
    return as_loop(out)


def server_hum(rng):
    """Two 80 mm fans that never quite agree, a third in the power supply, and two disks. The air
    is dull and low: what hisses in a fan stays inside the case."""
    seconds = 37.0
    air = unit(noise(rng, seconds, 140.0, 520.0, order=1.2, tilt=-3.0)) * (1.0 + 0.07 * wander(rng, seconds, 0.5))
    out = air
    # Blades past the grille, and the turning of the disks: 7 200 a minute.
    for hz, db, drift in ((233.0, -10.0, 0.004), (238.4, -12.0, 0.004), (466.0, -21.0, 0.004), (301.0, -17.0, 0.006),
                          (120.0, -11.0, 0.0), (120.3, -13.0, 0.0), (240.0, -20.0, 0.0)):
        out = out + 1.414 * 10.0 ** (db / 20.0) * tone(rng, seconds, hz, drift) * (1.0 + 0.12 * wander(rng, seconds, 0.6))
    return as_loop(lowpass(out, 1500.0, order=1.5))


def pc_hum(rng):
    """One slow fan in a beige tower."""
    seconds = 43.0
    air = unit(noise(rng, seconds, 120.0, 380.0, order=1.2, tilt=-3.0)) * (1.0 + 0.06 * wander(rng, seconds, 0.4))
    out = air + 0.35 * tone(rng, seconds, 174.0, 0.005) + 0.12 * tone(rng, seconds, 348.0, 0.005) + 0.25 * tone(rng, seconds, 90.0)
    return as_loop(lowpass(out, 1000.0, order=1.5))


def outside_low(rng):
    """Sandviken through a wall: the works and the main road, far off. Next to nothing over 200 Hz."""
    seconds = 61.0
    far = unit(noise(rng, seconds, 45.0, 130.0, order=1.5, tilt=-3.0)) * (1.0 + 0.30 * wander(rng, seconds, 0.12))
    works = 0.10 * tone(rng, seconds, 98.0, 0.003) * (1.0 + 0.5 * wander(rng, seconds, 0.1))
    return as_loop(far + works)


# ---------------------------------------------------------------------------
# What happens

def radiator_tick(rng):
    """Sheet steel giving way by a hair as it warms: dry, thin and small. Some are a duller tock
    from the oil side."""
    dull = rng.uniform() < 0.35
    pitch = rng.uniform(0.80, 1.30) * (0.55 if dull else 1.0)
    partials = [(f * pitch * rng.uniform(0.93, 1.07), fall * rng.uniform(0.6, 1.5), level * rng.uniform(0.3, 1.0))
                for f, fall, level in ((960, 0.075, 0.6), (1710, 0.060, 0.9), (2480, 0.045, 0.8), (3620, 0.030, 0.4), (410, 0.050, 0.3))]
    parts = [(burst(rng, 0.004, 900.0, 5000.0, 0.003), 0.0, 0.5), (modes(rng, 0.18, partials), 0.0002, 0.7)]
    if rng.uniform() < 0.3:
        parts.append((modes(rng, 0.10, [(f * 1.06, fall * 0.6, level) for f, fall, level in partials]), rng.uniform(0.04, 0.16), rng.uniform(0.15, 0.4)))
    return as_event(rng, room(rng, lowpass(mix(parts), 4200.0), wet=0.14, size=0.09), vary=3.0)


def radiator_click(rng):
    """The thermostat: a bimetal snaps over inside the plastic knob."""
    out = mix([(burst(rng, 0.004, 500.0, 3500.0, 0.003), 0.0, 1.0),
               (modes(rng, 0.05, [(720.0, 0.020, 0.7), (1480.0, 0.012, 0.5), (2300.0, 0.008, 0.3)], spread=0.06), 0.0003, 0.6),
               (burst(rng, 0.003, 700.0, 3500.0, 0.002), rng.uniform(0.004, 0.009), 0.4)])
    return as_event(rng, room(rng, lowpass(out, 3000.0), wet=0.12, size=0.07))


def car(rng, road):
    """A car on the street, 20 m off, through a block wall and a sheet door. It comes and goes the
    way distance does it, and the higher it sounds the closer it has to be to be heard."""
    speed = rng.uniform(9.0, 12.5)   # metres a second: a street with houses
    seconds = rng.uniform(11.0, 14.0)
    n = samples(seconds)
    t = np.arange(n) / RATE
    centre = seconds * rng.uniform(0.45, 0.55)
    near = 1.0 / np.sqrt(1.0 + ((t - centre) * speed / rng.uniform(13.0, 17.0)) ** 2)
    bands = {
        "snow": ((60, 160, 1.0, 1.6), (140, 330, 0.8, 2.2), (300, 620, 0.22, 3.2)),
        "wet": ((60, 160, 0.7, 1.6), (180, 480, 0.8, 2.2), (450, 1100, 0.75, 3.0), (1000, 2000, 0.30, 4.2)),
        "dry": ((60, 170, 0.9, 1.6), (160, 420, 0.9, 2.2), (400, 850, 0.40, 3.4)),
    }[road]
    out = np.zeros(n)
    for low, high, level, power in bands:
        rough = 1.0 + 0.12 * wander(rng, seconds, 5.0, n)
        out += level * unit(noise(rng, seconds, low, high, order=1.5)) * near ** power * rough
    if road == "snow":  # the frozen crust breaks up under the tread
        out += 0.30 * unit(grains(rng, seconds, 260.0, 0.014, 260.0, 900.0)) * near ** 3.5
    # Four cylinders at low revs. The pitch drops a little as it goes by.
    revs = rng.uniform(46.0, 62.0) * (1.0 - 0.03 * np.tanh((t - centre) * 0.8)) * (1.0 + 0.012 * wander(rng, seconds, 0.5, n))
    phase = 2 * np.pi * np.cumsum(revs) / RATE
    engine = sum(level * np.sin(k * phase + rng.uniform(0, 6.28)) for k, level in ((1, 1.0), (1.5, 0.25), (2, 0.55), (3, 0.25), (4, 0.12)))
    out += 0.55 * unit(engine) * near ** 1.7
    out = lowpass(out, 700.0 if road != "wet" else 1100.0, order=1.0)
    edge = samples(2.5)
    ease = 0.5 - 0.5 * np.cos(np.pi * np.arange(edge) / edge)
    out[:edge] *= ease
    out[-edge:] *= ease[::-1]
    return as_event(rng, out, fade_out=0.3)


def wind_gust(rng):
    """A gust against the sheet door. It gets brighter as it gets harder, whistles low in the gap at
    the floor, and the sheet gives once or twice. Then it is over."""
    seconds = rng.uniform(4.0, 8.0)
    n = samples(seconds)
    x = np.arange(n) / n
    push = np.zeros(n)
    for _ in range(int(rng.integers(2, 5))):  # it leans, lets go and leans again
        at = rng.uniform(0.22, 0.68)
        rise, fall = rng.uniform(0.05, 0.13), rng.uniform(0.10, 0.22)
        push += rng.uniform(0.4, 1.0) * np.exp(-0.5 * ((x - at) / np.where(x < at, rise, fall)) ** 2)
    push = push / np.max(push) * (1.0 + 0.15 * wander(rng, seconds, 3.0, n))
    push *= np.sin(np.pi * x) ** 0.6
    out = np.zeros(n)
    for low, high, level, power in ((70, 130, 1.0, 1.2), (120, 220, 0.8, 1.7), (210, 380, 0.45, 2.4), (360, 640, 0.20, 3.4)):
        out += level * unit(noise(rng, seconds, low, high, order=2.0)) * np.maximum(push, 0.0) ** power
    pitch = rng.uniform(300.0, 390.0) * (1.0 + 0.28 * push + 0.04 * wander(rng, seconds, 2.0, n))
    gap = np.sin(2 * np.pi * np.cumsum(pitch) / RATE + 2.2 * wander(rng, seconds, 9.0, n))
    out += 0.16 * gap * np.maximum(push, 0.0) ** 3.0 * (1.0 + 0.5 * wander(rng, seconds, 6.0, n))
    top = int(np.argmax(push))
    for _ in range(int(rng.integers(1, 4))):
        thud = modes(rng, 0.35, [(64.0, 0.30, 1.0), (97.0, 0.20, 0.6), (181.0, 0.10, 0.25)], spread=0.08)
        at = min(max(0, top + samples(rng.uniform(-0.3, 0.6))), n - len(thud))
        out[at:at + len(thud)] += thud * rng.uniform(0.4, 1.1)
    return as_event(rng, out, fade_out=0.4, vary=2.5)


def drip(rng):
    """Melt water from the eaves, through the pane. Into the puddle: a bubble that sings upwards.
    Onto the window tin: a small flat knock."""
    parts = []
    if rng.uniform() < 0.6:
        seconds = 0.09
        t = np.arange(samples(seconds)) / RATE
        start = rng.uniform(750.0, 1500.0)
        phase = 2 * np.pi * np.cumsum(start * (1.0 + t * rng.uniform(4.0, 11.0))) / RATE
        parts.append((np.sin(phase) * decay(len(t), rng.uniform(0.045, 0.080), attack=0.002), rng.uniform(0.008, 0.022), 0.9))
        parts.append((burst(rng, 0.006, 600.0, 3000.0, 0.005), 0.0, 0.25))
    else:
        pitch = rng.uniform(0.85, 1.2)
        parts.append((modes(rng, 0.12, [(520 * pitch, 0.050, 0.8), (1130 * pitch, 0.035, 0.6), (1890 * pitch, 0.022, 0.3)], spread=0.05), 0.0, 0.8))
        parts.append((burst(rng, 0.005, 500.0, 2600.0, 0.004), 0.0, 0.5))
        if rng.uniform() < 0.5:  # what splashes up comes down again
            parts.append((burst(rng, 0.004, 900.0, 2600.0, 0.003), rng.uniform(0.05, 0.12), 0.12))
    return as_event(rng, room(rng, lowpass(mix(parts), 2200.0, order=1.2), wet=0.06), vary=2.5)


def blackbird(rng):
    """A blackbird on a ridge in the evening, a garden away and through a pane. A few slow flute
    notes, never the same phrase, and a thin scratchy end it never quite manages."""
    parts = []
    at = 0.0
    pitch = rng.uniform(1750.0, 2150.0)
    for _ in range(int(rng.integers(4, 8))):
        seconds = rng.uniform(0.09, 0.32)
        n = samples(seconds)
        x = np.arange(n) / n
        hz = pitch * rng.choice([0.84, 0.94, 1.0, 1.12, 1.26, 1.33]) * rng.uniform(0.98, 1.02)
        bend = rng.uniform(-0.12, 0.12) * x + rng.uniform(-0.09, 0.09) * np.sin(np.pi * x)
        if rng.uniform() < 0.25:  # a slow roll in the note
            bend = bend + 0.035 * np.sin(2 * np.pi * rng.uniform(18.0, 28.0) * x * seconds)
        phase = 2 * np.pi * np.cumsum(hz * (1.0 + bend)) / RATE
        note = (np.sin(phase) + 0.05 * np.sin(2 * phase)) * np.sin(np.pi * x) ** rng.uniform(0.5, 1.0)
        parts.append((note, at, rng.uniform(0.55, 1.0)))
        at += seconds + rng.uniform(0.015, 0.11)
    for _ in range(int(rng.integers(3, 9))):
        n = samples(rng.uniform(0.025, 0.06))
        x = np.arange(n) / n
        phase = 2 * np.pi * np.cumsum(rng.uniform(3300.0, 5200.0) * (1.0 + rng.uniform(-0.25, 0.25) * x)) / RATE
        parts.append((np.sin(phase) * np.sin(np.pi * x), at, rng.uniform(0.10, 0.28)))
        at += n / RATE + rng.uniform(0.01, 0.05)
    dry = lowpass(mix(parts), 3000.0, order=1.0)
    # Between houses it answers itself for half a second.
    tail = noise(rng, 0.7, 900.0, 2800.0) * decay(samples(0.7), 0.65, attack=0.03)
    size = len(dry) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(tail, size), size)
    out = 0.35 * wet / np.max(np.abs(wet))
    out[:len(dry)] += dry / np.max(np.abs(dry))
    return as_event(rng, out, fade_out=0.1)


def disk_seek(rng):
    """The heads of two disks moving about: soft knocks inside a closed case, close together."""
    parts = []
    at = 0.0
    for _ in range(int(rng.integers(3, 12))):
        parts.append((modes(rng, 0.03, [(430.0, 0.014, 0.7), (880.0, 0.010, 0.6), (1540.0, 0.006, 0.3)], spread=0.10), at, rng.uniform(0.35, 1.0)))
        at += rng.uniform(0.009, 0.034) if rng.uniform() < 0.8 else rng.uniform(0.06, 0.18)
    return as_event(rng, lowpass(mix(parts), 1700.0), vary=2.5)


# ---------------------------------------------------------------------------

LOOPS = [("tube_hum", 201, tube_hum), ("server_hum", 202, server_hum), ("pc_hum", 203, pc_hum), ("outside_low", 204, outside_low)]
EVENTS = [
    ("radiator_tick", 211, 10, radiator_tick),
    ("radiator_click", 212, 3, radiator_click),
    ("car_snow", 213, 4, lambda rng: car(rng, "snow")),
    ("car_wet", 214, 4, lambda rng: car(rng, "wet")),
    ("car_dry", 215, 4, lambda rng: car(rng, "dry")),
    ("wind_gust", 216, 6, wind_gust),
    ("drip", 217, 10, drip),
    ("blackbird", 218, 10, blackbird),
    ("disk_seek", 219, 8, disk_seek),
]


def write_half(name, sig, loop=False):
    """22 kHz is plenty: nothing in here reaches 5 kHz. Cut in the frequency domain, so that a
    loop still meets itself. The engine forgets the samples before the seam when it fills in
    between two of them, so a loop is turned until the seam lies where the line is flattest."""
    sig = sig[:len(sig) // 2 * 2]
    half = len(sig) // 2
    sig = np.fft.irfft(np.fft.rfft(sig)[:half // 2 + 1], half) * 0.5
    if loop:
        moves = np.abs(np.diff(sig, append=sig[0]))
        around = sum(np.roll(moves, k) for k in range(-4, 5))
        sig = np.roll(sig, -int(np.argmin(around)))
    data = np.clip(np.round(sig * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE // 2)
        f.writeframes(data.tobytes())
    return data / 32768.0


def build(only=None, verify=False):
    count = 0
    bad = 0
    jobs = [(name, name, seed, 0, maker) for name, seed, maker in LOOPS]
    jobs += [("%s_%d" % (name, take), name, seed, take, maker) for name, seed, takes, maker in EVENTS for take in range(1, takes + 1)]
    for file, name, seed, take, maker in jobs:
        if only not in (None, name):
            continue
        sig = write_half(file, maker(np.random.default_rng([SEED, seed, take])), take == 0)
        count += 1
        peak = 20 * np.log10(np.max(np.abs(sig)) + 1e-12)
        note = ""
        if peak > -1.0 or abs(np.mean(sig)) > 0.002:
            note = "  <-- CHECK"
        if take == 0:
            step = abs(sig[0] - sig[-1])
            most = np.percentile(np.abs(np.diff(sig)), 99.9)
            note += "  seam %.5f of %.5f" % (step, most) + ("" if step <= most else "  <-- CLICK")
        bad += "<--" in note
        if verify:
            print("%-18s %6.2f s  peak %6.1f dB%s" % (file, len(sig) / (RATE // 2), peak, note))
    print("ROOM_SOUNDS %s, %d files" % ("OK" if bad == 0 else "FOUND %d PROBLEMS" % bad, count))
    return bad


if __name__ == "__main__":
    sys.exit(1 if build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None, "--verify" in sys.argv) else 0)
