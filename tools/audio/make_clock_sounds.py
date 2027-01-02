"""Synthesise the packing room at Barometerboden into assets/sounds/: thirty clocks, and one man who wraps parcels.

Run from the project root:
    python tools/audio/make_clock_sounds.py                     write every file
    python tools/audio/make_clock_sounds.py --only strike_tall  write one and leave the rest
    python tools/audio/make_clock_sounds.py --verify            also print levels and check the seams

`clock_<kind>` are loops of one clock each. Their beats are those of data/shop_clocks.json, and the ticks fall half a beat
into the file and then once a beat, so that a pendulum and its sound can be kept together, and the seam lies in the silence between two. No two ticks in a file are the same: a wheel has teeth, and
each of them is a little different. `clocks_far` is all the others through one's own ears: no clock can be picked out of it.
`strike_<kind>` is one stroke. How many there are is up to the hour. Everything above some 4 kHz is taken down, as in a room full of
paper and wood wool.
"""
import json
import os
import sys

import numpy as np

from make_room_sounds import EVENT_LOUDNESS, as_event, as_loop, tone, unit, wander, weighted_rms, write_half
from make_sounds import RATE, ROOT, SEED, band_gain, burst, decay, grains, loudness, lowpass, mix, modes, noise, room, samples, write

BEATS = json.load(open(os.path.join(ROOT, "data", "shop_clocks.json"), encoding="utf-8"))["beat"]

# What a tick is made of: [frequency, how long it rings, how strong] of the case, then the same for the tock, how sharp the teeth are,
# how dull the whole is, and how far the tock falls beside the middle.
TICKS = {
    "station": ([(880, 0.030, 1.0), (2050, 0.016, 0.5)], [(840, 0.028, 0.9), (1980, 0.016, 0.4)], 0.30, 3200, 0.000),
    "regulator": ([(455, 0.075, 1.0), (1130, 0.040, 0.45), (2500, 0.016, 0.20)], [(395, 0.085, 1.0), (980, 0.042, 0.40), (2200, 0.016, 0.14)], 0.22, 3000, 0.004),
    "cuckoo": ([(760, 0.045, 1.0), (1480, 0.026, 0.55), (2900, 0.012, 0.25)], [(640, 0.048, 1.0), (1290, 0.028, 0.50), (2600, 0.012, 0.20)], 0.35, 3600, 0.022),
    "enamel": ([(1420, 0.030, 0.7), (2380, 0.020, 1.0), (3900, 0.009, 0.4)], [(1350, 0.030, 0.8), (2210, 0.018, 0.8), (3700, 0.009, 0.3)], 0.45, 4600, 0.003),
    "ship": ([(2650, 0.014, 0.8), (3900, 0.009, 0.7), (1100, 0.020, 0.3)], [(2480, 0.014, 0.7), (3650, 0.009, 0.6), (1050, 0.020, 0.3)], 0.40, 5000, 0.001),
    "weights": ([(610, 0.050, 0.8), (1720, 0.034, 0.7), (2950, 0.016, 0.3)], [(545, 0.055, 0.9), (1560, 0.030, 0.6), (2750, 0.014, 0.2)], 0.40, 3800, 0.012),
    "mantel": ([(520, 0.055, 1.0), (1240, 0.026, 0.35)], [(470, 0.058, 1.0), (1160, 0.024, 0.30)], 0.20, 2400, 0.002),
    "drop": ([(705, 0.050, 1.0), (1640, 0.030, 0.60), (2850, 0.012, 0.28)], [(600, 0.055, 1.0), (1420, 0.030, 0.50), (2500, 0.012, 0.18)], 0.38, 3600, 0.008),
    "tall": ([(205, 0.140, 1.0), (510, 0.080, 0.75), (1220, 0.036, 0.35)], [(178, 0.150, 1.0), (450, 0.080, 0.70), (1080, 0.036, 0.28)], 0.26, 2600, 0.003),
}


def tick(rng, body, sharp, dull):
    """The tooth is let go, the next one lands, and the case answers."""
    parts = [(burst(rng, 0.010, 1200, dull * 1.6, 0.004), 0.0, sharp * 0.35 * rng.uniform(0.5, 1.2))]
    land = rng.uniform(0.0085, 0.0115)
    parts.append((burst(rng, 0.016, 700, dull * 1.4, 0.007), land, sharp * rng.uniform(0.8, 1.1)))
    parts.append((modes(rng, max(p[1] for p in body) * 1.3 + 0.02, body, spread=0.006), land, 1.0))
    sig = lowpass(mix(parts, tail=0.006), dull)
    return sig / (np.sqrt(np.sum(sig ** 2)) + 1e-12)


def lay(out, sig, at, level):
    """Into a loop: what goes over the end comes in at the beginning."""
    n = len(out)
    first = int(round(at)) % n
    idx = (first + np.arange(len(sig))) % n
    np.add.at(out, idx, sig * level)


def clock(rng, kind, seconds=8.0, other=1.0):
    tick_body, tock_body, sharp, dull, limp = TICKS[kind]
    beat = BEATS[kind]
    pairs = max(2, round(seconds / (2 * beat)))
    n = samples(pairs * 2 * beat)
    out = np.zeros(n)
    change = lambda body: [(f * other, t, a) for f, t, a in body]  # noqa: E731
    # One wheel: the same tooth comes back, but never at the same place in the row.
    teeth = rng.uniform(0.82, 1.12, 15)
    for i in range(pairs * 2):
        body = tick_body if i % 2 == 0 else tock_body
        sig = tick(rng, change(body), sharp, dull)
        # The tick is heard when it lands. That is what lies on the beat.
        at = ((i + 0.5) * beat + (limp * beat if i % 2 else 0.0)) * RATE - 0.010 * RATE
        lay(out, sig, at, teeth[(i // 2) % 15] * (1.0 if i % 2 == 0 else 0.86) * rng.uniform(0.93, 1.07))
    return as_loop(out)


def clock_electric(rng):
    """A little motor on fifty cycles, and three plastic wheels. It leans on one tooth every third second."""
    seconds = 12.0
    lean = 0.75 + 0.25 * np.sin(2 * np.pi * np.arange(samples(seconds)) / samples(3.0))
    low = tone(rng, seconds, 100) + 0.42 * tone(rng, seconds, 200) + 0.26 * tone(rng, seconds, 300) + 0.07 * tone(rng, seconds, 500)
    n = samples(seconds)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    rub = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * band_gain(freqs, 260, 900), n)
    return as_loop(unit(low) * (0.9 + 0.1 * wander(rng, seconds, 0.5)) + 0.20 * unit(rub) * lean)


def clocks_far(rng):
    """Everything that is further off than one can point at."""
    seconds = 24.0
    n = samples(seconds)
    out = np.zeros(n)
    many = {"drop": 4, "enamel": 4, "ship": 3, "cuckoo": 2, "regulator": 2, "weights": 2, "mantel": 3, "station": 2}
    for kind, count in many.items():
        body_a, body_b, sharp, dull, limp = TICKS[kind]
        for _ in range(count):
            beats = 2 * round(seconds / (2 * BEATS[kind] * rng.uniform(0.985, 1.015)))
            step, start, level, high = n / beats, rng.uniform(0, n), rng.uniform(0.45, 1.0), rng.uniform(0.92, 1.09)
            some = [tick(rng, [(f * high, t, a) for f, t, a in (body_a if k % 2 == 0 else body_b)], sharp * 0.6, dull * 0.7) for k in range(8)]
            for i in range(beats):
                lay(out, some[(i % 2) + 2 * int(rng.integers(4))], start + i * step + (limp * step if i % 2 else 0), level * rng.uniform(0.8, 1.1) * BEATS[kind] ** 0.25)
    # The room: paper and card take the top, and the boards give back the rest a little later.
    tail = noise(rng, 0.16, 180, 1700) * decay(samples(0.16), 0.13, attack=0.004)
    spread = np.fft.irfft(np.fft.rfft(out) * np.fft.rfft(tail, n), n)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    both = 0.55 * unit(out) + unit(spread)
    return as_loop(np.fft.irfft(np.fft.rfft(both) * band_gain(freqs, 140, 2300, 1.5), n))


# ---------------------------------------------------------------------------
# The hours

def gong(rng, partials, length, thud, dull, beat_hz=0.0):
    """A hammer with leather on it, and what it hits."""
    n = samples(length)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for freq, fall, level in partials:
        # Two that are nearly the same: a coil or a bell is never quite round, and the sound turns slowly.
        f = freq * (1.0 + rng.uniform(-0.0012, 0.0012))
        apart = beat_hz * rng.uniform(0.6, 1.3)
        env = np.exp(-6.908 * t / fall)
        out += level * env * (np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) + 0.35 * np.sin(2 * np.pi * (f + apart) * t + rng.uniform(0, 6.28)))
    out *= np.minimum(1.0, t / 0.0022)
    hit = burst(rng, 0.05, 120, 900, 0.030)
    return lowpass(mix([(out, 0.0, 1.0), (hit, 0.0, thud)], tail=0.0), dull)


def strike_regulator(rng):
    k = rng.uniform(0.94, 1.06)
    return room(rng, gong(rng, [(207, 3.0, 0.9), (414.6, 2.5, 0.8 * k), (623, 1.8, 0.42), (872, 1.2, 0.24 / k), (1240, 0.7, 0.10), (1710, 0.4, 0.05)], 3.2, 0.7, 2600, 0.7), 0.10, 0.09, 2200)


def strike_drop(rng):
    return room(rng, gong(rng, [(284, 1.7, 1.0), (571, 1.3, 0.7), (905, 0.9, 0.40), (1330, 0.5, 0.20), (1905, 0.3, 0.09)], 1.9, 0.9, 2900, 1.6), 0.10, 0.07, 2400)


def strike_cuckoo(rng):
    return room(rng, gong(rng, [(468, 1.1, 0.9), (941, 0.9, 0.7), (1505, 0.6, 0.35), (2160, 0.35, 0.14)], 1.3, 0.6, 3300, 2.2), 0.10, 0.06, 2600)


def strike_weights(rng):
    """A small bell of cast bronze."""
    return room(rng, gong(rng, [(352, 1.6, 0.35), (706, 1.7, 1.0), (846, 1.2, 0.45), (1058, 0.9, 0.35), (1415, 0.7, 0.32), (2110, 0.35, 0.10)], 2.0, 0.35, 3400, 1.3), 0.10, 0.07, 2600)


def strike_mantel(rng):
    """Two rods, one after the other: the second lower."""
    a = gong(rng, [(330, 2.1, 1.0), (662, 1.5, 0.5), (1120, 0.7, 0.18), (1905, 0.3, 0.05)], 2.3, 0.55, 2500, 0.8)
    b = gong(rng, [(262, 2.4, 1.0), (526, 1.7, 0.5), (890, 0.8, 0.18), (1500, 0.3, 0.05)], 2.5, 0.55, 2500, 0.8)
    return room(rng, mix([(a, 0.0, 0.85), (b, 0.38 + rng.uniform(-0.02, 0.02), 1.0)]), 0.10, 0.08, 2200)


def strike_tall(rng):
    """The oldest of them: a bell as large as a hand, and a case as high as a man round it."""
    return room(rng, gong(rng, [(147, 3.6, 0.55), (294, 4.4, 1.0), (352, 3.0, 0.42), (441, 2.4, 0.34), (590, 2.0, 0.40), (884, 1.1, 0.14), (1240, 0.6, 0.07)], 4.6, 1.0, 2300, 0.5), 0.12, 0.12, 1900)


def pipe(rng, hz, seconds, fall):
    """One of the two little bellows: a wooden whistle that finds its note and loses it again."""
    n = samples(seconds)
    t = np.arange(n) / n
    note = hz * (1.0 - 0.045 * np.exp(-t * 16) - fall * np.maximum(0, t - 0.72) ** 1.5)
    phase = 2 * np.pi * np.cumsum(note) / RATE
    air = np.sin(np.pi * np.clip(t * 1.02, 0, 1)) ** 0.55
    sound = np.sin(phase) + 0.13 * np.sin(2 * phase + 0.4) + 0.045 * np.sin(3 * phase)
    breath = noise(rng, seconds, hz * 0.8, hz * 2.6)
    return (sound * (1 + 0.05 * wander(rng, seconds, 14)) + 0.20 * breath) * air


def cuckoo_call(rng):
    """The bird: a third down, the door of its house before it, and wood on wood after."""
    high = 638 * rng.uniform(0.996, 1.004)
    parts = [(burst(rng, 0.03, 500, 2200, 0.018), 0.0, 0.30), (pipe(rng, high, 0.235, 0.10), 0.055, 0.9), (pipe(rng, high * 0.797, 0.335, 0.16), 0.375, 1.0), (burst(rng, 0.04, 350, 1500, 0.022), 0.80, 0.34)]
    return room(rng, lowpass(mix(parts), 3000), 0.16, 0.09, 2200)


# ---------------------------------------------------------------------------
# The printer, and the bell on its lid

def printer_bell(rng, take):
    """Brass, three centimetres across, on a string: it is pulled, and hits its own clapper two to four times."""
    base = 1840 * rng.uniform(0.985, 1.015)
    hits = [[0.0, 0.118, 0.205], [0.0, 0.094], [0.0, 0.142, 0.226, 0.338], [0.0, 0.078, 0.187], [0.0, 0.166, 0.251], [0.0, 0.103, 0.171, 0.296]][take % 6]
    out = np.zeros(samples(1.25))
    level = 1.0
    for i, at in enumerate(hits):
        n = samples(1.25 - at - 0.02)
        t = np.arange(n) / RATE
        ring = np.zeros(n)
        for ratio, fall, share in ((1.0, 0.80, 1.0), (1.006, 0.72, 0.35), (2.02, 0.30, 0.30), (2.71, 0.16, 0.16)):
            ring += share * rng.uniform(0.7, 1.2) * np.sin(2 * np.pi * base * ratio * t + rng.uniform(0, 6.28)) * np.exp(-6.908 * t / fall)
        ring *= np.minimum(1.0, t / 0.0006)
        tap = burst(rng, 0.012, 1500, 5000, 0.005)
        ring[:len(tap)] += 0.35 * tap
        start = samples(at)
        out[start:start + n] += level * ring
        level *= rng.uniform(0.50, 0.85)
    return room(rng, lowpass(out, 5200, 3.0), 0.08, 0.06, 3000)


def printer_sheet(rng):
    """It wakes, takes a sheet, warms it and lets it out under the lid. As long as print_sheet() in barometerboden_room.gd."""
    seconds = 3.0
    n = samples(seconds)
    t = np.arange(n) / RATE
    up = np.clip(t / 0.22, 0, 1) * np.clip((seconds - t) / 0.40, 0, 1)
    speed = 176 * (0.75 + 0.25 * np.clip(t / 0.25, 0, 1)) * (1 + 0.004 * wander(rng, seconds, 3))
    phase = 2 * np.pi * np.cumsum(speed) / RATE
    motor = (np.sin(phase) + 0.5 * np.sin(2 * phase + 1) + 0.30 * np.sin(5 * phase + 2) + 0.12 * np.sin(11 * phase)) * (1 + 0.12 * np.sin(phase / 9))
    wheels = noise(rng, seconds, 500, 2600) * (0.6 + 0.4 * np.maximum(0, np.sin(2 * np.pi * 23 * t)) ** 3)
    slide = grains(rng, 1.9, 420, 0.012, 1200, 5200, lambda x: 0.5 + 0.5 * x)
    parts = [(motor * up, 0.0, 0.16), (wheels * up, 0.0, 0.30), (burst(rng, 0.05, 250, 1700, 0.03), 0.10, 0.7), (burst(rng, 0.04, 400, 2400, 0.02), 0.34, 0.5), (slide, 0.52, 0.5),
             (burst(rng, 0.06, 180, 1300, 0.035), 2.50, 0.8), (grains(rng, 0.14, 300, 0.01, 900, 4200), 2.50, 0.5)]
    return room(rng, lowpass(mix(parts), 5200), 0.08, 0.06, 2600)


# ---------------------------------------------------------------------------
# What his hands do

def kraft_tear(rng):
    """Heavy paper against a steel edge: it goes in one pull, faster at the end."""
    seconds = rng.uniform(0.62, 0.85)
    rip = grains(rng, seconds, 760, 0.0046, 700, 6200, lambda x: 0.35 + 0.65 * x)
    n = len(rip)
    t = np.arange(n) / n
    rip *= 0.35 + 0.65 * t ** 0.8
    body = noise(rng, seconds, 180, 700) * (0.4 + 0.6 * t) * (0.7 + 0.3 * wander(rng, seconds, 9))
    let = grains(rng, 0.35, 160, 0.016, 300, 2600, lambda x: 1 - x)
    return room(rng, lowpass(mix([(rip, 0.0, 1.0), (body, 0.0, 0.32), (let, seconds - 0.02, 0.8)]), 5600), 0.06, 0.05, 3000)


def kraft_fold(rng):
    """Stiff paper that is bent over an edge and pressed with the side of a hand."""
    bend = grains(rng, 0.34, 130, 0.018, 260, 3200, lambda x: np.sin(np.pi * x) ** 0.7)
    cracks = [(burst(rng, 0.012, 900, 4200, 0.006), rng.uniform(0.04, 0.34), rng.uniform(0.3, 0.9)) for _ in range(int(rng.integers(6, 12)))]
    long = rng.uniform(0.30, 0.46)
    press = noise(rng, long, 500, 3000) * np.sin(np.pi * np.linspace(0, 1, samples(long))) ** 1.4 * (0.75 + 0.25 * wander(rng, long, 12))
    return room(rng, lowpass(mix([(bend, 0.0, 1.0), (press, 0.40, 0.45), (burst(rng, 0.05, 90, 420, 0.04), 0.41, 0.35)] + cracks), 4800), 0.06, 0.05, 2800)


def string_pull(rng):
    """Off the ball and out through the hole in the iron: it runs, and catches once or twice."""
    seconds = rng.uniform(0.7, 1.05)
    n = samples(seconds)
    t = np.arange(n) / n
    run = np.sin(np.pi * t ** 0.8) ** 0.8 * (0.65 + 0.35 * np.abs(wander(rng, seconds, 7)))
    hiss = noise(rng, seconds, 900, 4600) * run
    spin = grains(rng, seconds, 90, 0.010, 350, 1500, lambda x: np.sin(np.pi * x))
    iron = [(modes(rng, 0.16, [(1260, 0.10, 0.6), (2140, 0.06, 0.3)]), rng.uniform(0.1, 0.8) * seconds, rng.uniform(0.10, 0.22)) for _ in range(3)]
    return room(rng, lowpass(mix([(hiss, 0.0, 0.7), (spin, 0.0, 0.6)] + iron), 5000), 0.06, 0.05, 3000)


def string_snap(rng):
    """Round, under, tight, and off with the scissors."""
    pull = grains(rng, 0.16, 260, 0.006, 700, 3600, lambda x: x)
    twang = modes(rng, 0.22, [(212, 0.16, 1.0), (431, 0.10, 0.5), (905, 0.05, 0.2)])
    blades = noise(rng, 0.075, 1700, 5600) * np.linspace(0.2, 1.0, samples(0.075)) ** 2
    shut = burst(rng, 0.03, 1100, 4300, 0.012)
    gap = rng.uniform(0.40, 0.56)
    return room(rng, lowpass(mix([(pull, 0.0, 0.8), (twang, 0.15, 0.30), (blades, gap, 0.35), (shut, gap + 0.073, 1.0), (modes(rng, 0.10, [(2350, 0.05, 0.4), (3420, 0.03, 0.2)]), gap + 0.074, 0.25)]), 5200), 0.06, 0.05, 3000)


def parcel_stamp(rng):
    """Beech and rubber on a parcel: the box gives, and the table under it answers."""
    land = burst(rng, 0.06, 90, 900, 0.040)
    board = modes(rng, 0.20, [(96, 0.12, 1.0), (163, 0.10, 0.7), (322, 0.06, 0.35)])
    lift = burst(rng, 0.03, 700, 2600, 0.015)
    return room(rng, lowpass(mix([(land, 0.0, 1.0), (board, 0.001, 0.8), (burst(rng, 0.03, 500, 2300, 0.012), 0.002, 0.45), (lift, rng.uniform(0.16, 0.24), 0.16)]), 3400), 0.08, 0.06, 2200)


def stamp_pad(rng):
    """Twice in the ink, softly."""
    gap = rng.uniform(0.17, 0.25)
    press = lambda: burst(rng, 0.05, 160, 1300, 0.028)  # noqa: E731
    wet = lambda: grains(rng, 0.05, 420, 0.004, 900, 3600, lambda x: 1 - x)  # noqa: E731
    return room(rng, lowpass(mix([(press(), 0.0, 1.0), (wet(), 0.05, 0.30), (press(), gap, rng.uniform(0.6, 0.9)), (wet(), gap + 0.05, 0.30)]), 3200), 0.06, 0.05, 2200)


def wood_wool(rng):
    """An armful out of the crate."""
    seconds = rng.uniform(0.8, 1.2)
    rustle = grains(rng, seconds, 240, 0.011, 1100, 5200, lambda x: np.sin(np.pi * x) ** 0.6)
    snaps = [(burst(rng, 0.008, 1400, 4600, 0.004), rng.uniform(0.05, 0.95) * seconds, rng.uniform(0.2, 0.7)) for _ in range(int(rng.integers(12, 20)))]
    return room(rng, lowpass(mix([(rustle, 0.0, 1.0)] + snaps), 4800), 0.06, 0.05, 2800)


def table_leaf(rng):
    """The end of the table goes down on its hinges for the first time in ten years."""
    seconds = 0.85
    n = samples(seconds)
    t = np.arange(n) / n
    rate = 34 + 40 * t
    teeth = (np.sin(2 * np.pi * np.cumsum(rate) / RATE) > 0.93).astype(float)
    creak = np.convolve(teeth * rng.uniform(0.5, 1.0, n), modes(rng, 0.03, [(540, 0.02, 1.0), (1180, 0.015, 0.7), (2050, 0.01, 0.3)]))[:n] * np.sin(np.pi * t) ** 0.5
    knock = modes(rng, 0.30, [(118, 0.18, 1.0), (236, 0.13, 0.8), (505, 0.07, 0.4), (980, 0.04, 0.2)])
    return room(rng, lowpass(mix([(burst(rng, 0.05, 200, 1800, 0.03), 0.0, 0.5), (creak / (np.max(np.abs(creak)) + 1e-9), 0.05, 0.42), (knock, 0.92, 1.0), (knock, 1.06, 0.35)]), 3600), 0.10, 0.08, 2200)


def tall_clock_down(rng):
    """It is set on the boards, first one foot and then the other, and its bell hums by itself."""
    foot = lambda k: modes(rng, 0.34, [(72 * k, 0.22, 1.0), (131 * k, 0.17, 0.9), (244 * k, 0.10, 0.5), (610 * k, 0.05, 0.2)])  # noqa: E731
    hum = gong(rng, [(147, 2.6, 0.4), (294, 3.2, 1.0), (441, 1.8, 0.25)], 3.0, 0.0, 1400, 0.5)
    slide = noise(rng, 0.30, 180, 1300) * np.hanning(samples(0.30))
    return room(rng, lowpass(mix([(foot(1.0), 0.0, 1.0), (slide, 0.20, 0.25), (foot(1.12), 0.52, 0.9), (hum, 0.02, 0.10), (hum, 0.54, 0.08)]), 2600), 0.12, 0.10, 1800)


LOOPS = {"clock_" + kind: (lambda r, k=kind: clock(r, k)) for kind in TICKS}
LOOPS.update({"clock_%s_b" % kind: (lambda r, k=kind: clock(r, k, 8.0, 0.915)) for kind in ("drop", "enamel", "ship", "mantel")})
LOOPS.update({"clock_electric": clock_electric, "clocks_far": clocks_far})
TAKES = {"strike_regulator": 3, "strike_drop": 3, "strike_cuckoo": 3, "strike_weights": 3, "strike_mantel": 3, "strike_tall": 3, "cuckoo_call": 3, "printer_bell": 6, "printer_sheet": 3,
         "kraft_tear": 3, "kraft_fold": 4, "string_pull": 3, "string_snap": 3, "parcel_stamp": 4, "stamp_pad": 3, "wood_wool": 3, "table_leaf": 1, "tall_clock_down": 1}


def build(only, verify):
    for number, name in enumerate(sorted(LOOPS)):
        if only and name != only:
            continue
        rng = np.random.default_rng([SEED, 77, number])
        sig = LOOPS[name](rng)
        # A clock keeps its beat: its seam is already in a silence and must not be moved.
        write_half(name, sig, loop=name in ("clock_electric", "clocks_far"))
        if verify:
            print("%-20s %6.2f s  %6.1f dB(A)  peak %6.1f dB" % (name, len(sig) / RATE, weighted_rms(sig), 20 * np.log10(np.max(np.abs(sig)))))
    for number, name in enumerate(sorted(TAKES)):
        if only and name != only:
            continue
        for take in range(TAKES[name]):
            rng = np.random.default_rng([SEED, 78, number, take])
            made = globals()[name](rng, take) if name == "printer_bell" else globals()[name](rng)
            sig = as_event(rng, made, fade_out=0.06 if name.startswith(("strike", "tall", "printer_bell")) else 0.02)
            if name.startswith("strike") or name == "tall_clock_down":
                write_half(name if TAKES[name] == 1 else "%s_%d" % (name, take + 1), sig)
            else:
                write(name if TAKES[name] == 1 else "%s_%d" % (name, take + 1), sig)
            if verify:
                print("%-20s %6.2f s  %6.1f dB(A)  peak %6.1f dB" % ("%s_%d" % (name, take + 1), len(sig) / RATE, loudness(sig), 20 * np.log10(np.max(np.abs(sig)))))


if __name__ == "__main__":
    build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None, "--verify" in sys.argv)
    print("CLOCK_SOUNDS_OK", len(LOOPS) + sum(TAKES.values()), "files, events at", EVENT_LOUDNESS)
