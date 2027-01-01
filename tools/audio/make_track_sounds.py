"""Synthesise the race track's own sounds into assets/sounds/: larks over the pit, the wind in the pines, the water in the ditch, a woodpecker, tyres in wet gravel,
and what the ground says when somebody walks on it. What the cars and the megaphone sound like is made elsewhere.

Run from the project root:
    python tools/audio/make_track_sounds.py                write every file
    python tools/audio/make_track_sounds.py --verify       also print levels and check the ends
    python tools/audio/make_track_sounds.py --only lark
"""
import sys

import numpy as np

import make_sounds as base
from make_room_sounds import as_event, as_loop, unit, wander, write_half
from make_sawmill_sounds import room
from make_sounds import RATE, SEED, burst, decay, grains, lowpass, mix, modes, noise, samples


# ---------------------------------------------------------------------------
# What goes on

def pines_wind(rng):
    """Wind in tall pines a hundred metres off: a breath that comes and goes, never the same height. It is low, and nothing of it is a hiss."""
    seconds = 53.0
    out = np.zeros(samples(seconds))
    for low, high, fastest, level in ((90.0, 260.0, 0.10, 1.0), (240.0, 620.0, 0.16, 0.62), (560.0, 1300.0, 0.24, 0.26)):
        swell = np.clip(0.45 + 0.62 * wander(rng, seconds, fastest) + 0.20 * wander(rng, seconds, 0.9), 0.02, None) ** 1.7
        out += level * unit(noise(rng, seconds, low, high, order=1.3, tilt=-2.0)) * swell
    return as_loop(out)


def ditch_water(rng):
    """Water that runs out of a concrete pipe into a ditch: drops and pockets of air, each with its own note, in a hollow place."""
    seconds = 31.0
    n = samples(seconds)
    out = np.zeros(n)
    busy = 0.55 + 0.45 * wander(rng, seconds, 0.35)
    for _ in range(int(seconds * 44)):
        at = rng.uniform(0.0, 1.0)
        if rng.uniform() > busy[int(at * (n - 1))]:
            continue
        length = rng.uniform(0.014, 0.060)
        k = samples(length)
        x = np.arange(k) / k
        hz = rng.choice((410.0, 560.0, 720.0, 930.0, 1240.0, 1650.0)) * rng.uniform(0.86, 1.16)
        # The note of a bubble rises as it comes up.
        phase = 2 * np.pi * np.cumsum(hz * (1.0 + rng.uniform(0.05, 0.38) * x ** 2)) / RATE
        drop = np.sin(phase) * np.sin(np.pi * x ** 0.45) * rng.uniform(0.12, 1.0) ** 1.8 * (700.0 / hz) ** 0.5
        base.add_round(out, drop, int(at * n), 1.0)
    out = unit(out) + 0.20 * unit(noise(rng, seconds, 160.0, 620.0, order=1.4)) * (0.75 + 0.3 * wander(rng, seconds, 0.7))
    return as_loop(lowpass(out, 3200.0, 1.0))


def gravel_roll(rng):
    """Tyres in wet gravel: small stones that are pressed and let go of, a splash of grit under the wings, and the tread itself low down."""
    seconds = 9.0
    n = samples(seconds)
    out = np.zeros(n)
    for low, high, rate, grain, level in ((500.0, 2200.0, 260.0, 0.007, 1.0), (1100.0, 4200.0, 150.0, 0.004, 0.55), (180.0, 700.0, 70.0, 0.022, 0.85)):
        part = grains(rng, seconds, rate, grain, low, high)
        out[:len(part)] += level * unit(part[:n]) * (0.80 + 0.35 * wander(rng, seconds, 2.6))
    out += 0.45 * unit(noise(rng, seconds, 45.0, 150.0, order=1.6)) * (0.8 + 0.3 * wander(rng, seconds, 5.0))
    # The seam: the end is laid over the beginning.
    k = samples(0.35)
    fade = np.sqrt(np.linspace(0.0, 1.0, k))
    out[:k] = out[:k] * fade + out[-k:] * fade[::-1]
    return as_loop(out[:-k])


# ---------------------------------------------------------------------------
# What happens

def lark(rng):
    """A skylark far up over the pit. It never draws breath: one figure four or nine times, and already the next one. Heard from below, so it has no edges."""
    long, at, parts = rng.uniform(9.0, 13.5), 0.0, []
    while at < long:
        kind = rng.uniform()
        low, high = sorted((rng.uniform(2300.0, 3900.0), rng.uniform(3000.0, 5200.0)))
        seconds = rng.uniform(0.028, 0.085)
        gap = rng.uniform(0.010, 0.034)
        up = rng.uniform() < 0.5
        turn = rng.uniform(0.15, 0.5)
        times = int(rng.integers(3, 11)) if kind < 0.72 else int(rng.integers(1, 3))
        if kind > 0.86:                            # a longer whistle in between, that slides
            seconds, low, high, times = rng.uniform(0.12, 0.24), rng.uniform(2300.0, 2800.0), rng.uniform(2900.0, 3600.0), 1
        strong = rng.uniform(0.35, 1.0)
        for i in range(times):
            k = samples(seconds * rng.uniform(0.96, 1.04))
            x = np.arange(k) / k
            way = x if up else 1.0 - x
            hz = low + (high - low) * way + turn * (high - low) * np.sin(2 * np.pi * x) + rng.uniform(-40.0, 40.0)
            phase = 2 * np.pi * np.cumsum(hz) / RATE
            note = (np.sin(phase) + 0.10 * np.sin(2 * phase)) * np.sin(np.pi * x) ** 0.8
            parts.append((note, at, strong * (0.75 + 0.25 * np.sin(np.pi * (i + 1) / (times + 1)))))
            at += seconds + gap
        at += rng.uniform(0.0, 0.035)
    song = lowpass(mix(parts), 4300.0, 1.0)
    # It turns up there, and the air takes it now and then. And it has been singing for a while when one notices.
    n = len(song)
    song *= np.clip(0.72 + 0.34 * wander(rng, n / RATE, 0.5, n), 0.2, None)
    k = samples(1.6)
    song[:k] *= np.linspace(0.0, 1.0, k) ** 1.5
    return as_event(rng, room(rng, song, wet=0.10, size=0.35, dark=3000.0), fade_out=1.4, vary=1.0)


def woodpecker(rng):
    """A great spotted woodpecker on a dead pine at the edge of the pit: half a second, quicker toward the end, and the wood answers."""
    parts, at, gap = [], 0.0, rng.uniform(0.058, 0.066)
    count = int(rng.integers(9, 14))
    pitch = rng.uniform(0.9, 1.15)
    for k in range(count):
        strong = np.sin(np.pi * (k + 1.4) / (count + 1.6)) ** 0.6
        parts.append((modes(rng, 0.09, [(640.0 * pitch, 0.050, 1.0), (1180.0 * pitch, 0.030, 0.6), (1930.0 * pitch, 0.016, 0.32)], spread=0.012), at, strong))
        parts.append((burst(rng, 0.006, 900.0, 3600.0, 0.004), at, 0.30 * strong))
        at += gap
        gap *= 0.955
    return as_event(rng, lowpass(room(rng, mix(parts), wet=0.42, size=0.9, dark=1500.0), 2600.0, 1.0), fade_out=0.3, vary=1.5)


def gravel_spray(rng):
    """A car goes sideways through a corner: the stones leave in a sheet, and come down in the woods and on the sheet metal of somebody else."""
    long = rng.uniform(0.7, 1.3)
    parts = [(grains(rng, long, 900.0, 0.006, 600.0, 4300.0, shape=lambda a: min(1.0, a * 6.0) * (1.0 - a) ** 0.8), 0.0, 1.0),
             (grains(rng, long, 260.0, 0.016, 170.0, 900.0, shape=lambda a: min(1.0, a * 5.0) * (1.0 - a)), 0.02, 0.8),
             (grains(rng, long * 0.9, 60.0, 0.007, 1500.0, 5200.0, shape=lambda a: (1.0 - a) ** 0.7), long * 0.55, 0.40)]
    for _ in range(int(rng.integers(0, 4))):
        parts.append((modes(rng, 0.05, [(rng.uniform(1200.0, 2400.0), 0.030, 1.0), (rng.uniform(2600.0, 3900.0), 0.016, 0.5)]), rng.uniform(0.3, 0.8) * long, rng.uniform(0.05, 0.12)))
    return as_event(rng, lowpass(mix(parts), 5200.0, 1.0), fade_out=0.25, vary=1.5)


def rut_splash(rng):
    """A wheel through a rut with water in it: a slap, a sheet of water, and the drops afterwards."""
    long = rng.uniform(0.45, 0.75)
    n = samples(long)
    x = np.arange(n) / n
    sheet = noise(rng, long, 350.0, 2600.0, order=1.4, tilt=-3.0)[:n] * np.minimum(1.0, x * 14.0) * (1.0 - x) ** 2.2 * (0.8 + 0.3 * wander(rng, long, 22.0, n))
    parts = [(burst(rng, 0.09, 70.0, 420.0, 0.070), 0.0, 1.0), (unit(sheet) * 0.22, 0.008, 1.0)]
    for _ in range(int(rng.integers(6, 14))):
        k = samples(rng.uniform(0.012, 0.035))
        y = np.arange(k) / k
        parts.append((np.sin(2 * np.pi * np.cumsum(rng.uniform(600.0, 1700.0) * (1.0 + 0.3 * y)) / RATE) * np.sin(np.pi * y ** 0.5), rng.uniform(0.15, 1.0) * long, rng.uniform(0.02, 0.10)))
    return as_event(rng, lowpass(mix(parts), 4200.0, 1.0), fade_out=0.12, vary=1.5)


# ---------------------------------------------------------------------------
# Feet

def mud_step(rng):
    """A boot in mud that has been driven soft: it goes down with a thud, and the mud wants to keep it."""
    pitch, roll = rng.uniform(0.86, 1.15), rng.uniform(0.20, 0.29)
    long = rng.uniform(0.07, 0.13)
    k = samples(long)
    x = np.arange(k) / k
    suck = noise(rng, long, 260.0, 1500.0, order=1.6)[:k] * x ** 1.6 * (1.0 - x) ** 0.25
    parts = [(burst(rng, 0.07, 48.0 * pitch, 260.0 * pitch, 0.055), 0.0, 1.0), (grains(rng, 0.13, 420.0, 0.011, 220.0, 1500.0, shape=lambda a: (1.0 - a) ** 1.2), 0.004, 0.75), (suck, roll, rng.uniform(0.25, 0.65))]
    for _ in range(int(rng.integers(1, 4))):
        j = samples(rng.uniform(0.014, 0.030))
        y = np.arange(j) / j
        parts.append((np.sin(2 * np.pi * np.cumsum(rng.uniform(320.0, 760.0) * (1.0 + 0.5 * y)) / RATE) * np.sin(np.pi * y), roll + long * rng.uniform(0.7, 1.1), rng.uniform(0.08, 0.22)))
    return base.finish(lowpass(mix(parts), 2600.0, 1.0), rng.uniform(-12.0, -9.0), fade_out=0.05)


def puddle_step(rng):
    """And in water: over the sole, not over the boot."""
    pitch = rng.uniform(0.88, 1.12)
    long = rng.uniform(0.22, 0.34)
    n = samples(long)
    x = np.arange(n) / n
    sheet = noise(rng, long, 420.0, 2800.0, order=1.4, tilt=-3.0)[:n] * np.minimum(1.0, x * 20.0) * (1.0 - x) ** 2.6
    parts = [(burst(rng, 0.05, 60.0 * pitch, 330.0 * pitch, 0.040), 0.0, 0.9), (unit(sheet) * 0.20, 0.003, 1.0)]
    for _ in range(int(rng.integers(5, 11))):
        k = samples(rng.uniform(0.012, 0.034))
        y = np.arange(k) / k
        parts.append((np.sin(2 * np.pi * np.cumsum(rng.uniform(520.0, 1500.0) * (1.0 + 0.35 * y)) / RATE) * np.sin(np.pi * y ** 0.5), rng.uniform(0.05, 0.34), rng.uniform(0.05, 0.20)))
    return base.finish(lowpass(mix(parts), 3800.0, 1.0), rng.uniform(-12.0, -9.0), fade_out=0.06)


def straw_step(rng):
    """Last year's grass, flat after the snow and wet at the root: it gives way, and a few straws break."""
    pitch, roll = rng.uniform(0.88, 1.12), rng.uniform(0.15, 0.22)
    parts = [(burst(rng, 0.06, 50.0 * pitch, 230.0 * pitch, 0.050), 0.0, 0.8), (grains(rng, 0.16, 500.0, 0.007, 700.0, 3400.0, shape=lambda a: (1.0 - a) ** 1.3), 0.0, 0.55),
             (grains(rng, 0.18, 330.0, 0.008, 500.0, 2700.0, shape=lambda a: 1.0 - abs(2.0 * a - 1.0)), roll, 0.42)]
    for _ in range(int(rng.integers(0, 3))):
        parts.append((burst(rng, 0.004, 1500.0, 5200.0, 0.003), rng.uniform(0.0, roll + 0.1), rng.uniform(0.15, 0.35)))
    return base.finish(lowpass(mix(parts), 4200.0, 1.0), rng.uniform(-14.0, -11.0), fade_out=0.05)


def wood_step(rng):
    """The floor of the wood: needles on moss. One hears one's own weight, and now and then a twig."""
    pitch = rng.uniform(0.86, 1.14)
    parts = [(burst(rng, 0.08, 42.0 * pitch, 190.0 * pitch, 0.065), 0.0, 1.0), (grains(rng, 0.20, 260.0, 0.012, 300.0, 1700.0, shape=lambda a: (1.0 - a) ** 1.1), 0.0, 0.45)]
    if rng.uniform() < 0.4:
        parts.append((modes(rng, 0.03, [(rng.uniform(900.0, 1500.0), 0.018, 1.0), (rng.uniform(2100.0, 3200.0), 0.009, 0.6)]), rng.uniform(0.02, 0.14), rng.uniform(0.25, 0.5)))
    return base.finish(lowpass(mix(parts), 2800.0, 1.0), rng.uniform(-15.0, -12.0), fade_out=0.06)


LOOPS = [("pines_wind", 901, pines_wind), ("ditch_water", 902, ditch_water), ("gravel_roll", 903, gravel_roll)]
LONG = [("lark", 911, 5, lark), ("woodpecker", 912, 4, woodpecker), ("gravel_spray", 913, 7, gravel_spray), ("rut_splash", 914, 6, rut_splash)]
FEET = [("mud_step", 921, 8, mud_step), ("puddle_step", 922, 7, puddle_step), ("straw_step", 923, 8, straw_step), ("wood_step", 924, 8, wood_step)]


def build(only=None):
    written = []
    for name, seed, maker in LOOPS:
        if only in (None, name):
            write_half(name, maker(np.random.default_rng([SEED, seed])), loop=True)
            written.append(name)
    for kind in (LONG, FEET):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                sig = maker(np.random.default_rng([SEED, seed, take]))
                if kind is LONG:
                    write_half("%s_%d" % (name, take), sig)
                else:
                    base.write("%s_%d" % (name, take), sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("TRACK_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
