"""Synthesise the sounds of the night with the phone into assets/sounds/.

Run from the project root:
    python tools/audio/make_phone_week_sounds.py

digger_idle       A small diesel with two cylinders that stands and runs for nothing, heard from the kerb. It goes round.
digger_idle_wall  The same from a bed two floors up, through a pane and a wall. It goes round, and starts at the same stroke.
melt_water        March: water under the snow along the kerb and down in the drain. It goes round.
blind_up, blind_down  Thin metal strips on cords, and the cord through its lock.
get_dressed       Trousers over pyjamas, a zip and a jacket.
"""
import os
import sys

import numpy as np

from make_bedroom_sounds import at_loudness, bedroom, cloth, strokes
from make_room_sounds import wander, write_half
from make_sounds import RATE, SEED, add_round, band_gain, burst, from_the_quiet, grains, mix, modes, noise, samples, write

SECONDS, COUNT = 8.0, 140   # 1050 turns a minute, and a stroke for each of them


def knock(rng, power, cylinder):
    """What a diesel says and a petrol engine does not: the fuel goes off all at once, and the whole block rings."""
    parts = [(burst(rng, 0.055, 55.0, 380.0, 0.045), 0.0, 1.0),
             (modes(rng, 0.11, [(48.0 + 3.0 * cylinder, 0.085, 1.0), (97.0, 0.05, 0.6), (188.0, 0.03, 0.3)]), 0.0, 0.8),
             (burst(rng, 0.006, 900.0, 3600.0, 0.004), 0.002, 0.30 + 0.10 * cylinder),
             (modes(rng, 0.05, [(1240.0, 0.010, 0.5), (2050.0, 0.007, 0.35), (3100.0, 0.004, 0.2)], spread=0.05), 0.002, 0.16)]
    return mix(parts) * power


def engine(rng):
    n = samples(SECONDS)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for i in range(COUNT):
        # It hunts: the regulator gives a little more, and then a little less.
        hunt = 1.0 + 0.09 * np.sin(2 * np.pi * 4 * i / COUNT) + 0.06 * np.sin(2 * np.pi * 13 * i / COUNT + 0.7)
        late = 0.0022 * np.sin(2 * np.pi * 4 * i / COUNT + 1.1)
        add_round(out, knock(rng, hunt * rng.uniform(0.86, 1.10) * (1.0 if i % 2 else 0.88), i % 2), (i + 0.5) * SECONDS / COUNT + late + rng.uniform(-0.0007, 0.0007), 1.0)
    out /= np.max(np.abs(out))
    whirr = noise(rng, SECONDS, 260.0, 1900.0, tilt=-2.5) * (0.8 + 0.2 * np.sin(2 * np.pi * 35.0 * t))
    # A sheet of the hood that is loose, and buzzes on some of the strokes.
    loose = noise(rng, SECONDS, 1500.0, 3400.0) * np.clip(np.sin(2 * np.pi * 17.5 * t), 0.0, 1.0) ** 6 * np.clip(np.sin(2 * np.pi * 0.375 * t), 0.0, 1.0)
    return out + 0.12 * whirr + 0.05 * loose


def level(sig, db):
    sig = sig - np.mean(sig)
    return sig / np.max(np.abs(sig)) * 10.0 ** (db / 20.0)


def digger(rng):
    street = from_the_quiet(np.tanh(engine(rng) * 1.6), 0.5)
    freqs = np.fft.rfftfreq(len(street), 1.0 / RATE)
    # A pane hums where it likes to, and what is sharp stays outside.
    wall = band_gain(freqs, 42.0, 210.0, 1.3) * (1.0 + 1.3 * np.exp(-0.5 * ((freqs - 88.0) / 12.0) ** 2)) + 0.018 * band_gain(freqs, 400.0, 1200.0)
    inside = np.fft.irfft(np.fft.rfft(street) * wall, len(street))
    return level(street, -7.0), level(inside, -12.0)


def melt(rng):
    """Water that runs under old snow. Not a brook: a thread of it, with bubbles that let go."""
    seconds = 11.0
    n = samples(seconds)
    t = np.arange(n) / RATE
    slow = np.interp(t, np.linspace(0, seconds, 45), np.append(np.random.default_rng(3).uniform(0.6, 1.0, 44), 0.8))
    out = noise(rng, seconds, 500.0, 2600.0, tilt=-1.5) * 0.10 * slow
    for _ in range(620):
        f = rng.uniform(420.0, 1500.0) * (1.6 if rng.random() < 0.15 else 1.0)
        m = samples(rng.uniform(0.018, 0.060))
        x = np.arange(m) / RATE
        bubble = np.sin(2 * np.pi * (f * x + 0.5 * f * rng.uniform(1.0, 5.0) * x ** 2)) * np.exp(-x / (0.22 * m / RATE)) * np.minimum(1.0, x / 0.001)
        add_round(out, bubble, rng.uniform(0, seconds), rng.uniform(0.1, 1.0) ** 2 * 0.55)
    for at in (1.3, 4.7, 5.15, 8.9):       # down in the drain, a larger drop with the pipe round it
        drop = modes(rng, 0.30, [(310.0, 0.07, 0.8), (640.0, 0.05, 0.5), (1130.0, 0.03, 0.3)], spread=0.06)
        add_round(out, drop, at, 0.38)
    return level(out, -11.0)


def slats(rng, up):
    seconds = 1.25 if up else 0.85
    parts = [(grains(rng, seconds, 260.0, 0.006, 1800.0, 7000.0, shape=lambda a: np.sin(np.pi * np.clip(a, 0, 1)) ** 0.7), 0.05, 0.30)]
    # One strip after the other meets the next.
    count = 14
    for i in range(count):
        at = 0.10 + (seconds - 0.2) * (i / count) ** (0.9 if up else 1.2)
        parts.append((modes(rng, 0.10, [(rng.uniform(1500, 2300), 0.020, 0.6), (rng.uniform(3000, 4300), 0.012, 0.4), (rng.uniform(5200, 6800), 0.007, 0.25)], spread=0.1), at, rng.uniform(0.16, 0.34)))
    for at in ((0.03, 0.46, 0.88) if up else (0.02,)):   # the hand takes a new hold of the cord
        parts.append((noise(rng, 0.26, 900.0, 3800.0) * np.hanning(samples(0.26)), at, 0.10))
        parts.append((burst(rng, 0.01, 1200.0, 5000.0, 0.006), at + 0.27, 0.30))
    return at_loudness(bedroom(rng, mix(parts), 0.12), -27.0)


def dressed(rng):
    out = cloth(rng, strokes(rng, 2.5, [(0.35, 0.14, 0.20, 0.9), (0.85, 0.12, 0.22, 1.0), (1.95, 0.16, 0.26, 1.1)]), centre=1100.0)
    n = samples(0.24)
    teeth = noise(rng, 0.24, 1800.0, 6500.0) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(170.0, 420.0, n)) / RATE))) * np.hanning(n) ** 0.4
    out = out / np.max(np.abs(out))
    return at_loudness(bedroom(rng, mix([(out, 0.0, 1.0), (teeth, 1.35, 0.30)]), 0.10), -28.0)


def build():
    street, inside = digger(np.random.default_rng([SEED, 311, 1]))
    write_half("digger_idle", street / 0.5, loop=False)   # from_the_quiet has turned it already
    write_half("digger_idle_wall", inside / 0.5, loop=False)
    write_half("melt_water", melt(np.random.default_rng([SEED, 312, 1])) / 0.5, loop=True)
    for take in (1, 2, 3):
        write("blind_up_%d" % take, slats(np.random.default_rng([SEED, 313, take]), True))
        write("blind_down_%d" % take, slats(np.random.default_rng([SEED, 314, take]), False))
    for take in (1, 2):
        write("get_dressed_%d" % take, dressed(np.random.default_rng([SEED, 315, take])))
    print("PHONE_WEEK_SOUNDS OK")


if __name__ == "__main__":
    sys.exit(build())
