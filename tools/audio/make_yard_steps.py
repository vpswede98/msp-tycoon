"""Shoes on the sawmill's yard, into assets/sounds/: yard_step (gravel and bark) and yard_step_snow.

Run from the project root:
    python tools/audio/make_yard_steps.py
"""
import numpy as np

import make_sounds as base
from make_sounds import SEED, burst, finish, grains, lowpass, mix


def gravel(rng):
    """The heel sinks in, the stones turn under the sole, and the toe pushes a few of them away."""
    pitch, roll = rng.uniform(0.85, 1.15), rng.uniform(0.15, 0.22)
    parts = [(burst(rng, 0.05, 60.0 * pitch, 320.0 * pitch, 0.040), 0.0, 0.75),
             (grains(rng, 0.09, 900.0, 0.006, 700.0, 4200.0, shape=lambda a: (1.0 - a) ** 1.4), 0.0, 0.85),
             (grains(rng, roll + 0.06, 520.0, 0.008, 500.0, 3200.0, shape=lambda a: 0.25 + 0.75 * (1.0 - abs(2.0 * a - 1.0))), 0.05, 0.55),
             (burst(rng, 0.03, 90.0 * pitch, 600.0 * pitch, 0.025), roll, 0.35),
             (grains(rng, 0.12, 420.0, 0.007, 900.0, 5200.0, shape=lambda a: (1.0 - a) ** 2.0), roll + 0.01, 0.6)]
    return finish(lowpass(mix(parts), 6500.0, 1.0), rng.uniform(-11.0, -8.0), fade_out=0.05)


def snow(rng):
    """It gives way with a creak, and packs."""
    long = rng.uniform(0.20, 0.27)
    parts = [(grains(rng, long, 1500.0, 0.010, 260.0, 2100.0, shape=lambda a: a ** 0.4 * (1.0 - a) ** 0.8), 0.0, 1.0),
             (burst(rng, 0.06, 50.0, 260.0, 0.05), 0.01, 0.5),
             (grains(rng, 0.12, 700.0, 0.008, 500.0, 2600.0, shape=lambda a: (1.0 - a) ** 1.5), long - 0.02, 0.45)]
    return finish(lowpass(mix(parts), 4200.0, 1.0), rng.uniform(-12.0, -9.0), fade_out=0.06)


for name, seed, takes, maker in (("yard_step", 441, 8, gravel), ("yard_step_snow", 442, 6, snow)):
    for take in range(1, takes + 1):
        base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take])))
print("YARD_STEPS_OK")
