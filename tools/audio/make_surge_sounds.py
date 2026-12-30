"""Synthesise what is heard down the street when the generator feeds the wires into assets/sounds/.

Run from the project root:
    python tools/audio/make_surge_sounds.py

surge_arc_1       the crack of the arc, four more as it strikes again, and the 100 hertz buzz between them
surge_yell_1      the man on the ladder, as it leaves him
                  (surge_scream_1, as he falls, is no work of ours: tools/audio/cut_wilhelm.py)
surge_landing_1   a hedge, and somebody in it
surge_ladder_1    his ladder goes down the pole and falls on the verge
surge_helmet_1    his helmet, out of the hedge and over the lawn
wall_plug_out_1   the strip's own plug comes out of the wall: it holds, it gives, and it falls to the end of its cord
                  and knocks on the wall. The times are those of StripPlugs, which moves it (and _2)
surge_grumble_1   he is on his feet again, and has something to say about it. No words

What a house gives back of the yell and the scream is not in the files. The game plays them again from the
house fronts, later and weaker (game/devices/street_surge.gd).

The voice of the yell is in try_yells.py. Nothing is sampled. The generators are seeded, so the files are the same on every run.

Output: 44.1 kHz, 16-bit, mono WAV. Needs numpy.
"""
import os
import sys

import numpy as np

import make_sounds as base
from make_sounds import RATE, SEED, burst, decay, finish, grains, lowpass, mix, modes, noise, room, samples
from try_yells import pair


def down_the_street(rng, sig, near=1.0):
    """The same, from a street away: the air takes the top, and the fronts of the houses give it back one by one."""
    seconds = 1.7
    answer = np.zeros(samples(seconds))
    answer[0] = near
    for at, level in ((0.043, 0.34), (0.071, 0.26), (0.118, 0.30), (0.187, 0.20), (0.241, 0.21), (0.342, 0.13), (0.455, 0.11), (0.61, 0.06)):
        spread = samples(0.012)
        hit = rng.standard_normal(spread) * np.hanning(spread)
        i = samples(at)
        answer[i:i + spread] += hit / np.sqrt(np.sum(hit ** 2)) * level
    smear = noise(rng, seconds, 250.0, 2600.0) * decay(len(answer), 1.35, attack=0.03)
    answer += smear / np.sqrt(np.sum(smear ** 2)) * 0.33
    size = len(sig) + len(answer)
    out = np.fft.irfft(np.fft.rfft(sig, size) * np.fft.rfft(answer, size), size)
    return lowpass(out, 4200.0, order=1.2)


def surge_yell(rng):
    """The current shakes it out of him: number 2 of the five in try_yells.py.
    The air on the way to the garage takes a little of the top, and no more: he shouts with everything he has."""
    return finish(lowpass(pair("2", False), 6200.0, order=1.0), -1.0, fade_out=0.04)


def surge_landing(rng):
    """Twigs first, then all of him, and what springs back after."""
    parts = [(grains(rng, 0.55, 420.0, 0.012, 900.0, 9000.0, lambda x: 1.0 - 0.75 * x), 0.0, 1.1),
             (grains(rng, 1.3, 60.0, 0.018, 1200.0, 7000.0, lambda x: (1.0 - x) ** 2), 0.35, 0.45)]
    for _ in range(9):  # what breaks
        parts.append((burst(rng, 0.02, 700.0, 5200.0, 0.010, order=1.0), float(rng.uniform(0.01, 0.30)), float(rng.uniform(0.4, 0.95))))
    for at, level in ((0.13, 1.6), (0.24, 0.8)):
        parts.append((modes(rng, 0.35, [(58.0, 0.16, 1.0), (92.0, 0.12, 0.8), (171.0, 0.07, 0.45)]), at, level))
        parts.append((burst(rng, 0.14, 60.0, 700.0, 0.09), at, level * 0.8))
    return finish(np.tanh(mix(parts) * 1.1), -3.0, fade_out=0.2)


def surge_ladder(rng):
    """Aluminium against tarred wood, faster and faster, and then flat on the ground: it rings twice."""
    seconds = 1.02
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    scrape = grains(rng, seconds, 260.0, 0.010, 1500.0, 7000.0, lambda a: 0.25 + 0.75 * a) * (0.15 + 0.85 * x ** 1.5)
    parts = [(scrape, 0.0, 0.5)]
    k = 0.05
    while k < seconds:  # the rungs over the edge of the pole
        parts.append((modes(rng, 0.16, [(610.0, 0.10, 0.7), (1370.0, 0.07, 0.6), (2560.0, 0.04, 0.4)], spread=0.05), k, 0.12 + 0.25 * k))
        k += max(0.055, 0.24 * (1.0 - 0.75 * k / seconds))
    for at, level in ((seconds, 1.0), (seconds + 0.17, 0.45), (seconds + 0.27, 0.2)):
        parts.append((modes(rng, 0.9, [(233.0, 0.40, 0.7), (418.0, 0.60, 0.8), (787.0, 0.50, 0.7), (1465.0, 0.35, 0.5), (2710.0, 0.2, 0.35)], spread=0.03), at, level * 0.8))
        parts.append((burst(rng, 0.05, 200.0, 3500.0, 0.03), at, level))
    return finish(mix(parts), -3.0, fade_out=0.2)


def surge_helmet(rng):
    """Hard plastic on frozen grass: two hops, and round and round until it lies."""
    parts, at, gap = [], 0.10, 0.26
    for k in range(9):
        parts.append((modes(rng, 0.10, [(310.0, 0.050, 0.9), (690.0, 0.035, 0.8), (1480.0, 0.020, 0.5), (2900.0, 0.010, 0.25)], spread=0.06), at, 0.9 * 0.80 ** k))
        parts.append((burst(rng, 0.02, 400.0, 4000.0, 0.012), at, 0.5 * 0.80 ** k))
        at += gap
        gap = max(0.06, gap * 0.72)
    parts.append((grains(rng, 0.7, 120.0, 0.012, 800.0, 5000.0, lambda x: 1.0 - x), 0.30, 0.25))
    return finish(mix(parts), -4.0, fade_out=0.05)


# How long, how high at the start and at the end, how loud, and how long until the next. It gets worse, and
# then it goes away.
GRUMBLE = [(0.11, 150, 138, 0.7, 0.05), (0.09, 160, 150, 0.75, 0.04), (0.20, 198, 142, 1.0, 0.36),
           (0.08, 150, 158, 0.7, 0.03), (0.08, 165, 160, 0.8, 0.03), (0.10, 172, 170, 0.8, 0.04), (0.27, 232, 134, 1.0, 0.75),
           (0.12, 142, 130, 0.6, 0.06), (0.10, 138, 128, 0.55, 0.05), (0.30, 158, 104, 0.6, 0.30), (0.10, 130, 122, 0.45, 0.05), (0.24, 140, 98, 0.45, 0.10)]


def surge_grumble(rng):
    """The voice of the yell when there is no hurry any more, made a syllable at a time like the other voices in
    the game, with the teeth together."""
    from make_place_sounds import syllable
    parts, at = [], 0.0
    for seconds, high, low, level, rest in GRUMBLE:
        n = samples(seconds)
        x = np.linspace(0.0, 1.0, n)
        pitch = (high + (low - high) * x ** 1.4) * (1.0 + 0.02 * np.sin(2.0 * np.pi * 27.0 * np.arange(n) / RATE))
        first = rng.uniform(430.0, 640.0)
        out = syllable(rng, seconds, pitch, [(first, 130.0, 1.0), (rng.uniform(980.0, 1450.0), 220.0, 0.7), (2350.0, 320.0, 0.3)], tilt=0.75, breath=0.03, attack=0.012, hold=0.9)
        parts.append((out / np.max(np.abs(out)), at, level))
        at += seconds + rest
    return finish(np.tanh(mix(parts) * 1.8), -3.0, fade_out=0.05)


def wall_plug_out(rng):
    """An earthed plug in an old outlet. It creaks while it holds, the clips let go one after the other, and then it
    swings into the wall, twice."""
    def knock(level, low):
        return mix([(modes(rng, 0.12, [(low, 0.055, 1.0), (low * 2.3, 0.035, 0.6), (low * 5.1, 0.016, 0.35)], spread=0.04), 0.0, level),
                    (burst(rng, 0.012, 500.0, 5200.0, 0.006, order=1.0), 0.0, level * 0.7)])
    gives, falls = 0.30, 0.66
    parts = [(grains(rng, gives, 260.0, 0.007, 600.0, 3800.0, lambda x: 0.25 + 0.75 * x), 0.0, 0.30),
             (modes(rng, 0.06, [(420.0, 0.030, 0.6), (1150.0, 0.020, 0.5)]), 0.12, 0.30),  # the box moves on its screws
             (knock(1.0, 235.0), gives, 1.0), (burst(rng, 0.010, 1800.0, 9000.0, 0.005), gives + 0.013, 0.75),
             (modes(rng, 0.08, [(2350.0, 0.050, 0.5), (3900.0, 0.035, 0.35)]), gives + 0.012, 0.35),  # the clips
             (grains(rng, 0.09, 900.0, 0.005, 700.0, 4200.0, lambda x: 1.0 - x), gives + 0.02, 0.40),
             (knock(1.0, 310.0), falls, 0.85), (knock(1.0, 330.0), falls + 0.27 + rng.uniform(-0.01, 0.01), 0.35)]
    return finish(room(rng, np.tanh(mix(parts) * 1.3), wet=0.13, size=0.09, dark=2800.0), -2.0, fade_out=0.03)


def surge_arc(rng):
    """It strikes five times, as STRIKES in street_surge.gd says. Each is a crack of the air, and then a hundred small ones a second for as long
    as the arc holds, with the hum of the wires under them."""
    parts = []
    for at, holds, level in ((0.0, 0.14, 1.0), (0.26, 0.09, 0.62), (0.50, 0.62, 0.60), (1.24, 0.30, 0.50), (1.66, 0.84, 0.62)):
        parts.append((burst(rng, 0.060, 600.0, 9000.0, 0.045, order=1.0), at, 1.5 * level))
        parts.append((burst(rng, 0.16, 110.0, 700.0, 0.11), at + 0.002, 0.50 * level))
        parts.append((burst(rng, 0.012, 2500.0, 14000.0, 0.007, order=1.0), at + rng.uniform(0.014, 0.022), 0.6 * level))
        n = samples(holds)
        t = np.arange(n) / RATE
        beat = np.zeros(n)
        k = 0.0
        while k < holds:
            i, long = samples(k), samples(0.0052)
            hit = noise(rng, 0.0052, 900.0, 9500.0, order=1.0) * np.exp(-np.arange(long) / RATE / 0.0016) * rng.uniform(0.55, 1.0)
            beat[i:i + long] += hit[:len(beat[i:i + long])]
            k += 0.010 + rng.normal(0.0, 0.0004)
        hum = np.tanh(3.0 * np.sin(2 * np.pi * 100.0 * t + 0.4)) + 0.5 * np.tanh(4.0 * np.sin(2 * np.pi * 200.0 * t))
        fades = np.clip(t / 0.004, 0, 1) * np.clip((holds - t) / (holds * 0.35), 0, 1)
        parts.append(((beat * 0.8 + lowpass(hum, 1400.0) * 0.20) * fades, at + 0.004, level))
    for _ in range(26):  # what falls down from there, still burning
        parts.append((burst(rng, 0.004, 2500.0, 9000.0, 0.002), float(0.5 + rng.gamma(1.6, 0.30)), float(rng.uniform(0.03, 0.10))))
    dry = np.tanh(mix(parts) * 2.8)
    return finish(lowpass(down_the_street(rng, dry), 9000.0), -2.0, fade_out=0.25)


SOUNDS = [("surge_arc_1", 71, surge_arc), ("surge_yell_1", 72, surge_yell),
          ("surge_landing_1", 74, surge_landing), ("surge_ladder_1", 75, surge_ladder), ("surge_grumble_1", 76, surge_grumble), ("surge_helmet_1", 78, surge_helmet),
          ("wall_plug_out_1", 79, wall_plug_out), ("wall_plug_out_2", 80, wall_plug_out)]

if __name__ == "__main__":
    for name, seed, maker in SOUNDS:
        base.write(name, maker(np.random.default_rng([SEED, seed])))
    print("SOUNDS_OK %d files in %s" % (len(SOUNDS), base.OUT))
    sys.exit(1 if base.verify([name for name, _seed, _maker in SOUNDS]) else 0)
