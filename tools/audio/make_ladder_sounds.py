"""Synthesise the three ladders at the sawmill into assets/sounds/: ladder_alu, ladder_wood and ladder_iron, one take for each rung.
And screw, a small cordless driver.

Run from the project root:
    python tools/audio/make_ladder_sounds.py            write every file
    python tools/audio/make_ladder_sounds.py --verify   also print levels and check the ends

A take is a boot on a rung and a glove on a rail. Aluminium is hollow and rattles where the two halves meet. Wood
takes the weight with a creak. Iron is dull, since it is bolted to a wall, and rings a little after.
"""
import sys

import numpy as np

import make_sounds as base
from make_sawmill_sounds import take_of
from make_sounds import burst, creak, finish, grains, mix, modes, room


def boot(rng, low, level):
    return [(burst(rng, 0.040, 80.0, low, 0.035), 0.0, level), (grains(rng, 0.10, 700.0, 0.004, 1200.0, 6000.0, shape=lambda a: 1.0 - a), 0.004, 0.10)]


def glove(rng, at):
    return [(grains(rng, 0.09, 500.0, 0.007, 500.0, 3200.0, shape=lambda a: np.sin(np.pi * a)), at, 0.16), (burst(rng, 0.012, 200.0, 1400.0, 0.012), at + 0.085, 0.20)]


def ladder_alu(rng):
    pitch = rng.uniform(0.93, 1.08)
    tube = modes(rng, 0.42, [(312 * pitch, 0.16, 0.9), (705 * pitch, 0.13, 0.55), (1290 * pitch, 0.10, 0.34), (2140 * pitch, 0.07, 0.20), (3480 * pitch, 0.05, 0.10)], spread=0.015)
    parts = boot(rng, 620.0, 0.9) + glove(rng, rng.uniform(0.20, 0.30)) + [(tube, 0.001, 0.42)]
    for k in range(int(rng.integers(2, 5))):
        at = 0.05 + 0.035 * k + rng.uniform(0.0, 0.02)
        parts.append((modes(rng, 0.05, [(1850 * rng.uniform(0.9, 1.1), 0.020, 0.7), (3300 * rng.uniform(0.9, 1.1), 0.014, 0.4)]), at, 0.16 / (k + 1)))
    return finish(room(rng, mix(parts), wet=0.05), rng.uniform(-11.0, -8.5), fade_out=0.05)


def ladder_wood(rng):
    seconds = rng.uniform(0.20, 0.38)
    pitch = rng.uniform(0.88, 1.12)
    knock = modes(rng, 0.10, [(188 * pitch, 0.050, 0.9), (402 * pitch, 0.034, 0.5), (760 * pitch, 0.020, 0.25)], spread=0.05)
    parts = boot(rng, 520.0, 0.9) + glove(rng, rng.uniform(0.22, 0.32)) + [(knock, 0.001, 0.6), (creak(rng, seconds, 35.0, 110.0, bool(rng.integers(0, 2))), rng.uniform(0.03, 0.08), rng.uniform(0.10, 0.24))]
    return finish(room(rng, mix(parts), wet=0.05), rng.uniform(-11.0, -8.5), fade_out=0.05)


def ladder_iron(rng):
    pitch = rng.uniform(0.95, 1.06)
    bar = modes(rng, 0.65, [(241 * pitch, 0.22, 0.8), (662 * pitch, 0.30, 0.38), (1297 * pitch, 0.24, 0.20), (2145 * pitch, 0.15, 0.09)], spread=0.012)
    parts = boot(rng, 700.0, 1.0) + glove(rng, rng.uniform(0.21, 0.30)) + [(bar, 0.001, 0.34), (grains(rng, 0.16, 90.0, 0.004, 2500.0, 8000.0, shape=lambda a: 1.0 - a), 0.05, 0.10)]
    return finish(room(rng, mix(parts), wet=0.08), rng.uniform(-11.0, -8.5), fade_out=0.06)


def screw(rng):
    """A small cordless driver: the motor comes up, the screw bites, and the clutch lets go."""
    seconds = rng.uniform(0.62, 0.80)
    n = base.samples(seconds)
    t = np.linspace(0.0, 1.0, n)
    pitch = rng.uniform(0.95, 1.06)
    turns = 330.0 * pitch * np.minimum(1.0, t * 9.0) ** 0.6 * (1.0 - 0.34 * t ** 2.2) * (1.0 + 0.02 * base.noise(rng, seconds, 5.0, 40.0))
    phase = 2 * np.pi * np.cumsum(turns) / base.RATE
    motor = sum(level * np.sin(k * phase + k) for k, level in ((1, 0.5), (2, 0.8), (3, 0.35), (5, 0.25), (8, 0.18), (13, 0.10)))
    motor = (motor + base.noise(rng, seconds, 900.0, 6500.0) * 0.45) * np.minimum(1.0, t * 14.0) * np.minimum(1.0, (1.0 - t) * 22.0)
    parts = [(motor, 0.0, 0.5), (creak(rng, seconds * 0.5, 60.0, 150.0, True), seconds * 0.45, 0.10)]
    for k in range(int(rng.integers(3, 5))):
        parts.append((mix(boot(rng, 1500.0, 0.6)[:1] + [(modes(rng, 0.05, [(1420 * pitch, 0.012, 0.6), (2900 * pitch, 0.008, 0.4)]), 0.0, 0.4)]), seconds - 0.03 + 0.042 * k, 0.55))
    return finish(room(rng, mix(parts), wet=0.10), rng.uniform(-13.0, -11.0), fade_out=0.03)


ALL = [("ladder_alu", 611, 6, ladder_alu), ("ladder_wood", 612, 6, ladder_wood), ("ladder_iron", 613, 6, ladder_iron), ("screw", 614, 4, screw)]

if __name__ == "__main__":
    for name, seed, takes, maker in ALL:
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(take_of(name, seed, take)))
    print("LADDER_SOUNDS wrote %s" % ", ".join(entry[0] for entry in ALL))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table([entry[0] for entry in ALL]) else 0)
