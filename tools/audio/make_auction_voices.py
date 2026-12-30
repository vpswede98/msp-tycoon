"""Synthesise the voices of the five who speak at the auction into assets/sounds/. One short sound for each syllable, no words, as for everybody else.

Run from the project root:
    python tools/audio/make_auction_voices.py                      write every file
    python tools/audio/make_auction_voices.py --verify             also print levels and check the ends
    python tools/audio/make_auction_voices.py --only voice_majvor  write one voice and leave the rest

Nobody else in the game is at these pitches: Majvor 236 Hz, Ann-Christine 212, the clerk 141, the man in the blue jacket 109, P-O 104 and falling. The two men who
are close to each other are told apart by the rest: one laughs in it, and the other hardly lets it out.
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import spoken, syllable
from make_sounds import RATE, SEED, samples


def voice_majvor(rng, take):
    """She has sold cows across a yard. Short, hard in front and through the nose, and quick after the last one. Every third goes up, because it is a price."""
    seconds = rng.uniform(0.044, 0.056)
    x = np.linspace(0.0, 1.0, samples(seconds))
    bend = 0.95 + 0.17 * x ** 1.2 if take % 3 == 0 else 1.05 - 0.10 * x
    return spoken(rng, syllable(rng, seconds, 236.0 * rng.uniform(0.97, 1.03) * bend, [(760.0, 150.0, 1.0), (1320.0, 180.0, 0.95), (2700.0, 320.0, 0.55)], tilt=0.80, breath=0.02, attack=0.002, hold=0.46, shake=0.07), fade_out=0.009)


def voice_auction_clerk(rng, take):
    """He reads out sums and has a cold: flat, on one note, and shut in the nose."""
    seconds = rng.uniform(0.066, 0.080)
    x = np.linspace(0.0, 1.0, samples(seconds))
    return spoken(rng, syllable(rng, seconds, 141.0 * rng.uniform(0.990, 1.010) * (1.0 - 0.015 * x), [(310.0, 90.0, 1.0), (1080.0, 130.0, 0.42), (2250.0, 220.0, 0.36)], tilt=1.0, breath=0.012, attack=0.009, hold=0.70, shake=0.04), fade_out=0.014)


def voice_blue_jacket(rng, take):
    """Wide and good-natured. There is a laugh lying under it: the sound comes in two or three pushes, and slides down off the end."""
    seconds = rng.uniform(0.092, 0.118)
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    out = syllable(rng, seconds, 109.0 * rng.uniform(0.95, 1.06) * (1.10 - 0.20 * x), [(620.0, 160.0, 1.0), (1040.0, 190.0, 0.85), (2350.0, 340.0, 0.24)], tilt=0.86, breath=0.045, attack=0.005, hold=0.66, shake=0.08)
    pushes = 0.72 + 0.28 * np.cos(2.0 * np.pi * rng.uniform(21.0, 27.0) * np.arange(n) / RATE)
    return spoken(rng, out * pushes, fade_out=0.018)


def voice_ann_christine(rng, take):
    """Made to carry from a quay to a boat: open, clear and a little long, and it falls a fourth where others would have stopped."""
    seconds = rng.uniform(0.080, 0.100)
    x = np.linspace(0.0, 1.0, samples(seconds))
    falls = take % 4 == 1
    bend = 1.04 - 0.24 / (1.0 + np.exp(-(x - 0.62) / 0.05)) if falls else 1.02 - 0.04 * x
    return spoken(rng, syllable(rng, seconds, 212.0 * rng.uniform(0.975, 1.025) * bend, [(720.0, 160.0, 1.0), (1640.0, 240.0, 0.62), (3000.0, 380.0, 0.26)], tilt=0.98, breath=0.018, attack=0.007, hold=0.78, shake=0.06), fade_out=0.016)


def voice_p_o(rng, take):
    """He does not use more of it than he has to. More air than tone, lower at the end of each, and quieter than everybody else in the room."""
    seconds = rng.uniform(0.078, 0.104)
    x = np.linspace(0.0, 1.0, samples(seconds))
    out = syllable(rng, seconds, 104.0 * rng.uniform(0.98, 1.03) * (1.07 - 0.17 * x ** 0.8), [(480.0, 130.0, 1.0), (1240.0, 200.0, 0.38), (2400.0, 320.0, 0.16)], tilt=1.10, breath=0.11, attack=0.016, hold=0.50, shake=0.06)
    return 0.74 * spoken(rng, out, fade_out=0.026)


# (name, seed, takes, maker). 701 to 705: the last ones before were 691 to 695.
VOICES = [("voice_majvor", 701, 7, voice_majvor), ("voice_auction_clerk", 702, 7, voice_auction_clerk), ("voice_blue_jacket", 703, 7, voice_blue_jacket),
          ("voice_ann_christine", 704, 7, voice_ann_christine), ("voice_p_o", 705, 7, voice_p_o)]


def build(only=None):
    written = []
    for name, seed, takes, maker in VOICES:
        if only not in (None, name):
            continue
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take]), take))
        written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("AUCTION_VOICES wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
