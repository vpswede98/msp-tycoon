"""Synthesise what is heard when a car goes over a cable at the race into assets/sounds/. The cars themselves are in make_race_sounds.py.

Run from the project root:
    python tools/audio/make_race_crunch.py

race_crunch_1..3   both axles, and gravel that is pressed aside

Output: 22 kHz, 16-bit, mono WAV. Needs numpy.
"""
import numpy as np

from make_place_sounds import ease
from make_room_sounds import unit, write_half
from make_sounds import SEED, burst, grains, loudness, samples


def level(sig, wanted):
    return sig * 10 ** ((wanted - loudness(sig)) / 20.0)


def put(out, sig, at, strong=1.0):
    i = samples(at)
    k = min(len(sig), len(out) - i)
    out[i:i + k] += sig[:k] * strong


def stones(rng, seconds, rate, swell):
    part = unit(grains(rng, seconds, rate, 0.012, 700.0, 6200.0))
    return part * np.interp(np.arange(len(part)) / len(part), [p[0] for p in swell], [p[1] for p in swell])


def crunch(rng):
    out = np.zeros(samples(1.0))
    for at, strong in ((0.02, 1.0), (0.02 + rng.uniform(0.26, 0.32), 0.85)):
        put(out, burst(rng, 0.12, 45.0, 170.0, 0.045), at, 0.9 * strong)
        put(out, stones(rng, 0.26, 170.0, [(0.0, 0.0), (0.12, 1.0), (1.0, 0.0)]), at, 0.20 * strong)
        put(out, burst(rng, 0.03, 900.0, 3000.0, 0.007), at + 0.03, 0.35 * strong)     # what it is about: the plastic gives
    return out


def shut(sig, fade):
    return sig * ease(len(sig), 0.001, fade)


if __name__ == "__main__":
    for i in range(3):
        write_half("race_crunch_%d" % (i + 1), level(shut(crunch(np.random.default_rng(SEED + 9200 + i)), 0.2), -23.0))
