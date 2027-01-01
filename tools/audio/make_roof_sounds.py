"""Synthesise what is heard on the roof over our office on a cold Saturday, into assets/sounds/.

Run from the project root:
    python tools/audio/make_roof_sounds.py              write every file
    python tools/audio/make_roof_sounds.py --only NAME  write one

roof_air            the air over a town, a loop: no wind to speak of, only that one is high up
roof_step(_snow)    boots on a steel grating, with and without packed snow in it
roof_gust           now and then it takes hold of the aerial's one arm and of the wire
skates_far          somebody on the ice by the school, a long way off
bell_far            the church, once
band_tighten        a steel band is lifted, and drawn tight with a spanner
dish_lift, dish_hang  the antenna against brick, and on its pipe
dish_creak          two bolts that sit half tight
bolt_turn           the two bolts, a quarter of a turn at a time
cable_slide         the cable goes over the edge of the hatch, and down through the attic
attic_stairs, attic_hatch  the way up, in the dark
"""
import sys

import numpy as np

import make_sounds as base
from make_room_sounds import as_event, as_loop, unit, wander, write_half
from make_sawmill_sounds import take_of
from make_sounds import RATE, burst, creak, decay, finish, grains, lowpass, mix, modes, noise, room, samples


# ---------------------------------------------------------------------------
# What goes on

def roof_air(rng):
    """Two layers of air that lean on each other, and far under them the main road."""
    seconds = 47.0
    low = unit(noise(rng, seconds, 70.0, 210.0, order=1.4, tilt=-3.0)) * (1.0 + 0.35 * wander(rng, seconds, 0.18))
    thin = unit(noise(rng, seconds, 380.0, 1300.0, order=1.2, tilt=-5.0)) * np.maximum(0.35 + 0.65 * wander(rng, seconds, 0.25), 0.05)
    return as_loop(low + 0.22 * thin)


# ---------------------------------------------------------------------------
# What happens far off

def roof_gust(rng):
    seconds = rng.uniform(3.5, 6.5)
    n = samples(seconds)
    x = np.arange(n) / n
    push = np.sin(np.pi * x ** rng.uniform(0.7, 1.4)) ** 2.0 * (1.0 + 0.2 * wander(rng, seconds, 3.0, n))
    out = np.zeros(n)
    for low, high, level, power in ((90, 190, 0.8, 1.0), (180, 420, 0.7, 1.5), (420, 900, 0.35, 2.2)):
        out += level * unit(noise(rng, seconds, low, high)) * np.maximum(push, 0.0) ** power
    # The wire that the rope hangs on hums, just.
    pitch = rng.uniform(205.0, 260.0) * (1.0 + 0.03 * push)
    out += 0.10 * np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.maximum(push, 0.0) ** 3.0
    return as_event(rng, out, fade_out=0.5, vary=2.0)


def skates_far(rng):
    """Some strokes of a skate, a puck now and then, and nothing of it above what the air lets through."""
    parts, at = [], 0.0
    for _ in range(int(rng.integers(3, 7))):
        long = rng.uniform(0.28, 0.46)
        parts.append((grains(rng, long, 900.0, 0.009, 700.0, 2600.0, shape=lambda a: np.sin(np.pi * a ** 0.6)), at, rng.uniform(0.5, 1.0)))
        at += long + rng.uniform(0.05, 0.22)
    if rng.uniform() < 0.6:
        knock = modes(rng, 0.10, [(420.0, 0.05, 1.0), (930.0, 0.03, 0.6), (1650.0, 0.02, 0.3)], spread=0.08)
        parts.append((knock, rng.uniform(0.2, at), 1.3))
    return as_event(rng, lowpass(room(rng, mix(parts), wet=0.5, size=0.45, dark=1500.0), 1900.0, 1.2), fade_out=0.15, vary=2.5)


def bell_far(rng):
    """One stroke of a bell of some hundred kilos, over the roofs."""
    hum = 196.0
    out = modes(rng, 7.0, [(hum, 7.5, 0.75), (hum * 2.01, 5.0, 0.9), (hum * 2.41, 3.4, 0.6), (hum * 3.02, 2.6, 0.35), (hum * 4.05, 1.8, 0.25), (hum * 5.4, 0.9, 0.12)], spread=0.001)
    clapper = burst(rng, 0.05, 500.0, 1800.0, 0.03)
    return as_event(rng, lowpass(room(rng, mix([(out, 0.0, 1.0), (clapper, 0.0, 0.25)]), wet=0.35, size=0.6, dark=1300.0), 1700.0, 1.2), fade_out=1.5, vary=1.0)


# ---------------------------------------------------------------------------
# Boots

def grating(rng, level):
    pitch = rng.uniform(0.94, 1.07)
    return modes(rng, 0.34, [(228 * pitch, 0.16, 0.9), (517 * pitch, 0.13, 0.5), (986 * pitch, 0.09, 0.28), (1760 * pitch, 0.06, 0.14)], spread=0.03) * level


def roof_step(rng):
    roll = rng.uniform(0.13, 0.20)
    parts = [(burst(rng, 0.045, 70.0, 520.0, 0.035), 0.0, 0.9), (grating(rng, 0.40), 0.001, 1.0), (burst(rng, 0.03, 100.0, 800.0, 0.022), roll, 0.4), (grating(rng, 0.16), roll, 1.0),
             (grains(rng, 0.10, 500.0, 0.004, 1200.0, 5200.0, shape=lambda a: 1.0 - a), 0.005, 0.12)]
    return finish(lowpass(mix(parts), 6000.0, 1.0), rng.uniform(-12.0, -9.0), fade_out=0.05)


def roof_step_snow(rng):
    """Trodden snow in the holes of the grating: it creaks, and what rings under it is damped."""
    long = rng.uniform(0.17, 0.25)
    parts = [(grains(rng, long, 1500.0, 0.009, 300.0, 2300.0, shape=lambda a: a ** 0.4 * (1.0 - a) ** 0.8), 0.0, 1.0), (burst(rng, 0.06, 55.0, 280.0, 0.05), 0.008, 0.6), (grating(rng, 0.13), 0.012, 1.0),
             (grains(rng, 0.09, 700.0, 0.007, 600.0, 2800.0, shape=lambda a: (1.0 - a) ** 1.5), long - 0.02, 0.4)]
    return finish(lowpass(mix(parts), 4600.0, 1.0), rng.uniform(-12.5, -9.5), fade_out=0.05)


# ---------------------------------------------------------------------------
# What the hands do

def steel(rng, pitch, long, level):
    return modes(rng, long, [(640 * pitch, long * 0.55, 0.8), (1540 * pitch, long * 0.42, 0.5), (2870 * pitch, long * 0.28, 0.28), (4300 * pitch, long * 0.16, 0.12)], spread=0.03) * level


def band_tighten(rng):
    """It scrapes up along the brick, and then the nut goes round three times, harder each time."""
    parts = [(grains(rng, 0.62, 800.0, 0.007, 500.0, 3600.0, shape=lambda a: np.sin(np.pi * a) ** 0.7), 0.0, 0.55), (steel(rng, 0.62, 0.30, 0.5), 0.60, 1.0), (burst(rng, 0.03, 150.0, 1200.0, 0.02), 0.60, 0.7)]
    at = 0.88
    for k in range(3):
        parts += [(steel(rng, 1.0 + 0.05 * k, 0.09, 0.22), at, 1.0), (creak(rng, 0.13, 60.0 + 25.0 * k, 130.0 + 40.0 * k, True), at + 0.02, 0.20 + 0.10 * k)]
        at += rng.uniform(0.21, 0.26)
    return finish(mix(parts), rng.uniform(-11.0, -9.5), fade_out=0.06)


def dish_lift(rng):
    """A flat box of plastic and aluminium, off the brick."""
    shell = modes(rng, 0.22, [(182.0, 0.10, 1.0), (390.0, 0.07, 0.6), (840.0, 0.04, 0.3)], spread=0.05)
    parts = [(grains(rng, 0.16, 700.0, 0.007, 600.0, 3400.0, shape=lambda a: 1.0 - a), 0.0, 0.5), (shell, 0.02, 0.7), (steel(rng, 0.9, 0.12, 0.14), 0.05, 1.0)]
    return finish(mix(parts), rng.uniform(-13.0, -11.0), fade_out=0.04)


def dish_hang(rng):
    """The clamp goes over the pipe, slides, and stands."""
    slide = grains(rng, 0.30, 900.0, 0.006, 900.0, 4600.0, shape=lambda a: np.sin(np.pi * a))
    shell = modes(rng, 0.24, [(176.0, 0.12, 1.0), (402.0, 0.08, 0.6), (815.0, 0.05, 0.3)], spread=0.04)
    parts = [(steel(rng, 0.75, 0.34, 0.5), 0.14, 1.0), (burst(rng, 0.03, 120.0, 1500.0, 0.02), 0.14, 0.6), (slide, 0.18, 0.4), (steel(rng, 0.58, 0.40, 0.65), 0.56, 1.0), (shell, 0.56, 0.7), (burst(rng, 0.04, 80.0, 900.0, 0.03), 0.56, 0.8)]
    return finish(mix(parts), rng.uniform(-10.5, -9.0), fade_out=0.06)


def dish_creak(rng):
    """Steel on zinc that lets go: a low complaint and then a small tick through the pipe."""
    seconds = rng.uniform(0.14, 0.38)
    complaint = creak(rng, seconds, rng.uniform(38.0, 60.0), rng.uniform(95.0, 180.0), bool(rng.integers(0, 2)))
    pipe = steel(rng, rng.uniform(0.42, 0.55), 0.26, 0.30)
    return finish(mix([(complaint, 0.0, 0.9), (pipe, seconds * 0.85, 1.0), (burst(rng, 0.012, 300.0, 2600.0, 0.008), seconds * 0.85, 0.35)]), rng.uniform(-13.0, -10.5), fade_out=0.05)


def bolt_turn(rng):
    """Seven quarters of a turn on one bolt and seven on the other, in step with RoofRoom.set_clamped()."""
    parts, at = [], 0.0
    for bolt in range(2):
        for k in range(7):
            long = 0.15 + 0.02 * k
            parts += [(steel(rng, 1.15 - 0.10 * bolt, 0.07, 0.20), at, 1.0), (creak(rng, long * 0.8, 50.0 + 9.0 * k, 90.0 + 26.0 * k, True), at + 0.02, 0.05 + 0.045 * k)]
            at += long
    return finish(mix(parts), rng.uniform(-12.0, -11.0), fade_out=0.05)


def cable_slide(rng):
    """Twelve metres of it, faster and faster, and the end of it on the attic's floor."""
    seconds = rng.uniform(1.5, 1.9)
    slide = grains(rng, seconds, 1100.0, 0.006, 700.0, 4200.0, shape=lambda a: 0.25 + 0.75 * a ** 1.5)
    parts = [(slide, 0.0, 0.7), (burst(rng, 0.05, 90.0, 900.0, 0.04), seconds + 0.05, 0.9), (grains(rng, 0.25, 260.0, 0.01, 400.0, 2600.0, shape=lambda a: 1.0 - a), seconds + 0.06, 0.45)]
    return finish(room(rng, mix(parts), wet=0.25, size=0.16, dark=2200.0), rng.uniform(-13.0, -12.0), fade_out=0.10)


# ---------------------------------------------------------------------------
# The way up

def attic_stairs(rng):
    """Four treads of an old wooden stair, in a stairwell."""
    parts, at = [], 0.0
    for _ in range(4):
        pitch = rng.uniform(0.88, 1.12)
        knock = modes(rng, 0.12, [(148 * pitch, 0.07, 1.0), (330 * pitch, 0.05, 0.5), (620 * pitch, 0.03, 0.25)], spread=0.05)
        parts += [(burst(rng, 0.05, 60.0, 480.0, 0.04), at, 0.8), (knock, at, 0.7), (creak(rng, rng.uniform(0.16, 0.30), 34.0, 100.0, True), at + 0.05, rng.uniform(0.08, 0.26))]
        at += rng.uniform(0.40, 0.46)
    return finish(room(rng, mix(parts), wet=0.30, size=0.30, dark=2100.0), rng.uniform(-11.0, -9.5), fade_out=0.12)


def attic_hatch(rng):
    """A wooden frame with tin on it is pushed up, and laid over."""
    tin = modes(rng, 0.7, [(96.0, 0.40, 1.0), (173.0, 0.30, 0.7), (311.0, 0.22, 0.45), (548.0, 0.14, 0.25), (1210.0, 0.08, 0.10)], spread=0.03)
    parts = [(creak(rng, 0.42, 30.0, 85.0, True), 0.0, 0.6), (grains(rng, 0.40, 500.0, 0.008, 400.0, 2600.0, shape=lambda a: np.sin(np.pi * a)), 0.05, 0.3), (tin, 0.62, 0.9), (burst(rng, 0.06, 60.0, 500.0, 0.05), 0.62, 0.9)]
    return finish(room(rng, mix(parts), wet=0.15, size=0.12, dark=2400.0), rng.uniform(-10.5, -9.0), fade_out=0.15)


LOOPS = [("roof_air", 901, roof_air)]
FAR = [("roof_gust", 902, 5, roof_gust), ("skates_far", 903, 6, skates_far), ("bell_far", 904, 2, bell_far)]
NEAR = [("roof_step", 905, 7, roof_step), ("roof_step_snow", 906, 7, roof_step_snow), ("band_tighten", 907, 2, band_tighten), ("dish_lift", 908, 3, dish_lift), ("dish_hang", 909, 2, dish_hang),
        ("dish_creak", 910, 8, dish_creak), ("bolt_turn", 911, 2, bolt_turn), ("cable_slide", 912, 2, cable_slide), ("attic_stairs", 913, 3, attic_stairs), ("attic_hatch", 914, 2, attic_hatch)]

if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    for name, seed, maker in LOOPS:
        if only in (None, name):
            write_half(name, maker(take_of(name, seed, 0)), True)
    for name, seed, takes, maker in FAR:
        if only in (None, name):
            for take in range(1, takes + 1):
                write_half("%s_%d" % (name, take), maker(take_of(name, seed, take)))
    for name, seed, takes, maker in NEAR:
        if only in (None, name):
            for take in range(1, takes + 1):
                base.write("%s_%d" % (name, take), maker(take_of(name, seed, take)))
    print("ROOF_SOUNDS_OK")
