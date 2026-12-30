"""Synthesise what is done in the firm's premises into assets/sounds/: a desk that is put together out of a
door and two trestles, and the drying hood the hairdresser left.

Run from the project root:
    python tools/audio/make_office_sounds.py                    write every file
    python tools/audio/make_office_sounds.py --only hood_run    write one sound and leave the rest

As in make_place_sounds.py every file is one thing, and nothing hisses evenly. The hood is a motor and air
in a plastic bowl: the hum carries it, and what air there is moves all the time.
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import ease, line
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sounds import RATE, SEED, burst, decay, finish, grains, lowpass, mix, modes, noise, room, samples

PINE = [(168.0, 0.10, 1.0), (331.0, 0.07, 0.7), (612.0, 0.045, 0.45), (1140.0, 0.025, 0.25)]
DOOR = [(74.0, 0.24, 1.0), (128.0, 0.19, 0.8), (233.0, 0.12, 0.55), (418.0, 0.07, 0.35), (760.0, 0.04, 0.18)]


def knock(rng, partials, power=1.0):
    """Wood against something hard: the blow, and what the wood says."""
    return mix([(modes(rng, 0.4, partials, spread=0.05), 0.0, 0.55 * power), (burst(rng, 0.02, 120.0, 2600.0, 0.012), 0.0, 0.40 * power)])


def desk_trestle(rng):
    """A pair of trestle legs opened and set down: a squeak in the hinge, then four feet, never all at once."""
    parts, at = [], 0.0
    for i in range(int(rng.integers(3, 5))):
        parts.append((knock(rng, PINE), at, [1.0, 0.75, 0.5, 0.35][i] * rng.uniform(0.8, 1.1)))
        at += rng.uniform(0.035, 0.11)
    return finish(room(rng, mix(parts), wet=0.18, size=0.12, dark=2600.0), rng.uniform(-8.5, -7.0), fade_out=0.04)


def desk_leaf(rng):
    """A whole door laid on two trestles: one end, then the other, and the lock rattles in it."""
    gap = rng.uniform(0.13, 0.20)
    lock = [(2150.0, 0.05, 0.6), (3320.0, 0.035, 0.4), (1480.0, 0.06, 0.5)]
    parts = [(knock(rng, DOOR), 0.0, 1.0), (knock(rng, DOOR), gap, 0.8), (knock(rng, PINE), gap + 0.045, 0.30)]
    for k in range(4):
        parts.append((modes(rng, 0.1, lock, spread=0.03), 0.012 + 0.031 * k * rng.uniform(0.8, 1.3), 0.10 * 0.7 ** k))
    return finish(room(rng, mix(parts), wet=0.22, size=0.16, dark=2200.0), rng.uniform(-7.0, -6.0), fade_out=0.06)


def desk_nudge(rng):
    """And pushed straight with a hip: wood that sticks and slips on wood."""
    seconds = rng.uniform(0.34, 0.48)
    parts, at = [], 0.0
    while at < seconds:
        on = np.sin(np.pi * min(at / seconds + 0.08, 1.0))
        parts.append((modes(rng, 0.09, [(205.0, 0.05, 1.0), (392.0, 0.035, 0.6), (690.0, 0.02, 0.4)], spread=0.07), at, 0.5 * on * rng.uniform(0.5, 1.0)))
        at += rng.uniform(0.012, 0.030)
    parts.append((grains(rng, seconds, 160.0, 0.012, 250.0, 1700.0), 0.0, 0.22))
    parts.append((knock(rng, DOOR), seconds * 0.96, 0.45))
    return finish(room(rng, mix(parts), wet=0.18, size=0.12, dark=2400.0), rng.uniform(-9.5, -8.0), fade_out=0.05)


def desk_thing(rng):
    """Something of plastic and sheet metal on a door: a dull knock, and what is loose in it."""
    case = [(142.0, 0.09, 1.0), (268.0, 0.06, 0.8), (497.0, 0.035, 0.4)]
    parts = [(knock(rng, case), 0.0, 1.0), (knock(rng, case), rng.uniform(0.07, 0.12), 0.42)]
    for k in range(3):
        parts.append((burst(rng, 0.006, 900.0, 3400.0, 0.004), rng.uniform(0.01, 0.10), rng.uniform(0.05, 0.14)))
    return finish(room(rng, mix(parts), wet=0.16, size=0.11, dark=2600.0), rng.uniform(-9.5, -8.0), fade_out=0.04)


def desk_small(rng):
    """The keyboard, the mug, the lamp's foot."""
    top = [(310.0, 0.05, 1.0), (590.0, 0.03, 0.6), (1210.0, 0.016, 0.35)]
    parts = [(knock(rng, top), 0.0, 1.0), (knock(rng, top), rng.uniform(0.04, 0.09), 0.5)]
    return finish(room(rng, mix(parts), wet=0.15, size=0.10, dark=3000.0), rng.uniform(-13.0, -11.0), fade_out=0.03)


# ---------------------------------------------------------------------------
# The hood

def hood_voice(n, hz, rng):
    """The motor at a speed that may change: a hum with a shake in it, for the brushes are worn."""
    phase = 2 * np.pi * np.cumsum(hz) / RATE
    out = np.zeros(n)
    for k, db in ((1, 0.0), (2, -5.0), (3, -13.0), (4, -16.0), (6, -24.0)):
        out += 10.0 ** (db / 20.0) * np.sin(k * phase + rng.uniform(0, 6.28))
    return out


def hood_run(rng):
    """It goes on: 34 s. Air through a felt filter and round a bowl, a motor, and the pane of the visor that
    buzzes along now and then."""
    seconds = 34.0
    gusts = 1.0 + 0.20 * wander(rng, seconds, 1.4) + 0.10 * wander(rng, seconds, 5.0)
    air = unit(noise(rng, seconds, 190.0, 950.0, order=1.3, tilt=-3.5)) * gusts
    bowl = unit(noise(rng, seconds, 330.0, 420.0, order=3.0)) * (1.0 + 0.45 * wander(rng, seconds, 0.7))
    out = 0.62 * air + 0.30 * bowl
    for hz, db in ((118.0, -1.0), (236.0, -6.0), (354.0, -14.0), (472.0, -17.0), (708.0, -25.0)):
        out += 1.414 * 10.0 ** (db / 20.0) * tone(rng, seconds, hz, 0.006) * (1.0 + 0.10 * wander(rng, seconds, 0.5))
    buzz = np.clip(wander(rng, seconds, 0.22) - 0.25, 0.0, 1.0)
    out += 0.35 * buzz * tone(rng, seconds, 590.0, 0.006) * (1.0 + 0.5 * tone(rng, seconds, 29.5))
    return as_loop(lowpass(out, 1800.0, order=1.5))


def hood_turn(rng, on):
    """It comes up in a second and a half, and takes three to come to rest."""
    seconds = 1.7 if on else 3.2
    n = samples(seconds)
    t = np.arange(n) / RATE
    speed = 1.0 - np.exp(-t / 0.36) if on else np.exp(-t / 0.95)
    hum = hood_voice(n, 118.0 * np.maximum(speed, 0.02), rng) * speed ** 1.3
    air = unit(noise(rng, seconds, 190.0, 900.0, order=1.3, tilt=-3.5)) * speed ** 2.2 * (1.0 + 0.2 * wander(rng, seconds, 2.0, n))
    sig = (0.55 * unit(hum) + 0.45 * air) * (ease(n, 0.02, 0.45) if on else ease(n, 0.03, 0.8))
    parts = [(sig * 0.35, 0.05, 1.0)]
    if on:
        parts.append((modes(rng, 0.15, [(96.0, 0.12, 1.0), (241.0, 0.07, 0.6)]), 0.03, 0.35))   # the motor takes hold in the stand
    else:
        parts.append((burst(rng, 0.01, 500.0, 2400.0, 0.008), seconds - 0.25, 0.10))
    return as_event(rng, lowpass(mix(parts), 1900.0, 1.5), fade_out=0.2, vary=0.5)


def hood_tick(rng):
    """Its timer: a clockwork behind the knob with the minutes. One tick."""
    parts = [(modes(rng, 0.05, [(1720.0, 0.018, 1.0), (2650.0, 0.012, 0.6), (840.0, 0.02, 0.5)], spread=0.02), 0.0, 1.0),
             (burst(rng, 0.004, 900.0, 3800.0, 0.003), 0.0, 0.5)]
    return as_event(rng, room(rng, mix(parts), wet=0.12, size=0.07, dark=2600.0), fade_out=0.02, vary=1.0)


def hood_bell(rng):
    """The bell in it, struck once by the clockwork: small, round, and nobody has told it that the shop is shut."""
    pitch = rng.uniform(0.997, 1.003)
    parts = [(modes(rng, 1.6, [(1318.0 * pitch, 1.5, 1.0), (1326.0 * pitch, 1.3, 0.6), (3070.0 * pitch, 0.6, 0.35), (4920.0 * pitch, 0.25, 0.12)], spread=0.0008), 0.0, 1.0),
             (burst(rng, 0.005, 1200.0, 4200.0, 0.003), 0.0, 0.25)]
    return as_event(rng, room(rng, lowpass(mix(parts), 4600.0, 1.2), wet=0.16, size=0.16, dark=2600.0), fade_out=0.25, vary=0.8)


LOOPS = [("hood_run", 501, hood_run)]
ROOM = [
    ("hood_start", 502, 3, lambda rng: hood_turn(rng, True)), ("hood_stop", 503, 3, lambda rng: hood_turn(rng, False)),
    ("hood_tick", 504, 6, hood_tick), ("hood_bell", 505, 4, hood_bell),
]
HANDS = [
    ("desk_trestle", 511, 5, desk_trestle), ("desk_leaf", 512, 4, desk_leaf), ("desk_nudge", 513, 4, desk_nudge),
    ("desk_thing", 514, 5, desk_thing), ("desk_small", 515, 5, desk_small),
]


def build(only=None):
    written = []
    for name, seed, maker in LOOPS:
        if only in (None, name):
            sig = write_half(name, maker(np.random.default_rng([SEED, seed, 0])), loop=True)
            if abs(sig[0] - sig[-1]) > np.percentile(np.abs(np.diff(sig)), 99.9):
                print("%s CLICKS where it goes round" % name)
            written.append(name)
    for kind in (ROOM, HANDS):
        for name, seed, takes, maker in kind:
            if only in (None, name):
                for take in range(1, takes + 1):
                    (write_half if kind is ROOM else base.write)("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take])))
                written.append(name)
    return written


if __name__ == "__main__":
    print("OFFICE_SOUNDS wrote %s" % ", ".join(build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)))
