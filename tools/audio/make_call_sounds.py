"""Synthesise what is heard when Zeb rings from a customer into assets/sounds/: the pencil on the paper, the
rubber, and what he does at the other end of the line.

Run from the project root:
    python tools/audio/make_call_sounds.py                write every file
    python tools/audio/make_call_sounds.py --verify       also print levels and check the ends
    python tools/audio/make_call_sounds.py --only pencil_line
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import SEED_OF, ease, line, on_the_phone, voice_zeb
from make_sounds import RATE, SEED, burst, finish, grains, key, lowpass, mix, modes, noise, paper, phone_line, plug_in, room, samples


# ---------------------------------------------------------------------------
# At the desk

def graphite(rng, seconds, speed):
    """Graphite over the tooth of the paper: grains, more of them and brighter the faster it goes, and the
    desk under the paper that sounds a little with it. `speed` is a line of how fast, 0 to 1."""
    n = samples(seconds)
    tooth = np.zeros(n)
    walked = np.cumsum(np.clip(speed, 0.0, None)) / RATE * 1500.0
    ticks = np.nonzero(np.diff(np.floor(walked + 0.35 * noise(rng, seconds, 40.0, 400.0)[:n])) > 0)[0]
    tooth[ticks] = rng.uniform(0.15, 1.0, len(ticks)) ** 1.6
    grain = np.hanning(samples(0.0011))
    rough = np.convolve(tooth, grain, "same")
    hiss = noise(rng, seconds, 1400.0, 6800.0, tilt=0.9)[:n]
    wood = lowpass(np.convolve(tooth, np.hanning(samples(0.004)), "same") * noise(rng, seconds, 160.0, 900.0)[:n], 1100.0)
    return hiss * rough * (0.35 + 0.65 * speed) + 0.45 * wood


def pencil_line(rng):
    """One stroke with a ruler's patience and without the ruler: set down, drawn, and lifted."""
    seconds = rng.uniform(0.34, 0.52)
    n = samples(seconds)
    speed = line(n, [[0.0, 0.1], [seconds * 0.25, 0.8], [seconds * rng.uniform(0.5, 0.7), 1.0], [seconds, 0.35]]) * ease(n, 0.02, 0.06)
    touch = burst(rng, 0.010, 300.0, 2400.0, 0.007)
    return finish(room(rng, mix([(touch, 0.0, 0.16), (graphite(rng, seconds, speed), 0.004, 1.0)]), wet=0.04), rng.uniform(-17.0, -14.5), fade_out=0.03)


def pencil_write(rng):
    """A few letters: short strokes that turn, with the hand lifted between them."""
    parts, at = [], 0.0
    for _ in range(rng.integers(4, 7)):
        seconds = rng.uniform(0.045, 0.105)
        n = samples(seconds)
        parts.append((graphite(rng, seconds, ease(n, 0.008, 0.015) * rng.uniform(0.6, 1.0)), at, rng.uniform(0.6, 1.0)))
        parts.append((burst(rng, 0.006, 350.0, 2600.0, 0.005), at, rng.uniform(0.05, 0.14)))
        at += seconds + rng.uniform(0.012, 0.055)
    return finish(room(rng, mix(parts), wet=0.04), rng.uniform(-18.0, -15.5), fade_out=0.02)


def pencil_rub(rng):
    """The rubber at the end of the pencil: back and forth, soft, and a hand that brushes the crumbs away."""
    parts, at = [], 0.0
    for turn in range(rng.integers(4, 6)):
        seconds = rng.uniform(0.070, 0.105)
        n = samples(seconds)
        rub = noise(rng, seconds, 300.0, 1700.0, tilt=1.2)[:n] * np.sin(np.pi * np.linspace(0.0, 1.0, n)) ** 0.8
        grip = 1.0 + 0.6 * np.sin(2.0 * np.pi * rng.uniform(95.0, 140.0) * np.arange(n) / RATE)
        parts.append((rub * grip, at, 1.0 if turn % 2 else 0.75))
        at += seconds * rng.uniform(0.85, 1.05)
    swipe = grains(rng, 0.16, 900.0, 0.005, 900.0, 5200.0, shape=lambda a: np.sin(np.pi * a))
    parts.append((swipe, at + 0.05, 0.45))
    return finish(room(rng, mix(parts), wet=0.04), rng.uniform(-18.0, -16.0), fade_out=0.04)


# ---------------------------------------------------------------------------
# At the other end

def far(rng, sig, peak_db):
    """Heard through his telephone, which lies on something or is held in the wrong hand."""
    return finish(phone_line(rng, sig, wet=0.6), peak_db, fade_out=0.05)


def far_crawl(rng):
    """He goes down on his knees: cloth, a hand on the floor, and something that is knocked into."""
    cloth_s = rng.uniform(0.45, 0.65)
    cloth = noise(rng, cloth_s, 500.0, 3000.0) * np.hanning(samples(cloth_s)) ** 1.5
    knock = mix([(burst(rng, 0.03, 160.0, 1300.0, 0.02), 0.0, 1.0), (modes(rng, 0.12, [(310.0, 0.05, 0.9), (640.0, 0.03, 0.6), (1180.0, 0.015, 0.4)]), 0.0004, 0.9)])
    parts = [(cloth, 0.0, 0.55), (knock, cloth_s * rng.uniform(0.5, 0.8), 0.7), (cloth[: samples(0.3)] * np.hanning(samples(0.3)), cloth_s, 0.4)]
    return far(rng, mix(parts), rng.uniform(-19.0, -17.0))


def far_plug(rng):
    """A plug out, and one in, close to his telephone."""
    return far(rng, mix([(plug_in(rng), rng.uniform(0.10, 0.2), 1.0), (grains(rng, 0.22, 700.0, 0.006, 500.0, 3000.0), 0.0, 0.18)]), rng.uniform(-18.0, -16.0))


def far_keys(rng):
    """He types something, fast, on somebody else's keyboard."""
    parts, at = [], 0.0
    for _ in range(rng.integers(5, 9)):
        parts.append((key(rng), at, rng.uniform(0.5, 1.0)))
        at += rng.uniform(0.07, 0.17)
    parts.append((key(rng, True), at + rng.uniform(0.05, 0.15), 1.0))
    return far(rng, mix(parts), rng.uniform(-20.0, -18.0))


def voice_zeb_phone(rng, take):
    """The same syllable as voice_zeb_<take>, through a telephone."""
    return on_the_phone(rng, voice_zeb(np.random.default_rng([SEED, SEED_OF["voice_zeb"], take]), take))


# ---------------------------------------------------------------------------
# (name, seed, takes, maker)

HANDS = [
    ("pencil_line", 601, 9, pencil_line),
    ("pencil_write", 602, 9, pencil_write),
    ("pencil_rub", 603, 6, pencil_rub),
    ("far_crawl", 611, 5, far_crawl),
    ("far_plug", 612, 5, far_plug),
    ("far_keys", 613, 5, far_keys),
]
VOICES = [("voice_zeb_phone", 621, 7, voice_zeb_phone)]


def build(only=None):
    written = []
    for kind in (HANDS, VOICES):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                rng = np.random.default_rng([SEED, seed, take])
                base.write("%s_%d" % (name, take), maker(rng, take) if kind is VOICES else maker(rng))
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("CALL_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
