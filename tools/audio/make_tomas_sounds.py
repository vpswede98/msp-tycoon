"""Tomas Hedlund in the same room as us, and his wife on the telephone in April.

    python tools/audio/make_tomas_sounds.py

He has the voice he has always had on the telephone (make_school_sounds.py), a little lower when nobody has to hear him over a drill. She is short and clear, somebody who
has been spelling out figures for thirty-one years. Fixed seeds, as everywhere.
"""
import numpy as np

import make_sounds as base
from make_place_sounds import on_the_phone, spoken, syllable
from make_sounds import SEED, samples


def voice_tomas(rng, take):
    seconds = rng.uniform(0.070, 0.092)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 138.0 * rng.uniform(0.96, 1.04) * (1.03 - 0.10 * x)
    return spoken(rng, syllable(rng, seconds, pitch, [(420.0, 110.0, 0.9), (1650.0, 230.0, 0.8), (2600.0, 320.0, 0.36)], tilt=0.90, breath=0.045, attack=0.008, hold=0.5, shake=0.06), fade_out=0.016)


def voice_solveig_phone(rng, take):
    seconds = rng.uniform(0.058, 0.076)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 205.0 * rng.uniform(0.97, 1.05) * (1.05 - 0.12 * x)
    return on_the_phone(rng, spoken(rng, syllable(rng, seconds, pitch, [(560.0, 130.0, 1.0), (1880.0, 240.0, 0.85), (2950.0, 380.0, 0.38)], tilt=0.90, breath=0.03, attack=0.004, hold=0.46, shake=0.07), fade_out=0.012))


if __name__ == "__main__":
    for name, seed, maker in (("voice_tomas", 921, voice_tomas), ("voice_solveig_phone", 922, voice_solveig_phone)):
        for take in range(1, 8):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take]), take))
    print("TOMAS_SOUNDS ok")
