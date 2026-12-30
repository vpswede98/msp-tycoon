"""Synthesise what is heard in the red shed at the sawmill into assets/sounds/.

Run from the project root:
    python tools/audio/make_barn_sounds.py                 write every file
    python tools/audio/make_barn_sounds.py --verify        also print levels and check the ends
    python tools/audio/make_barn_sounds.py --only cat_purr

As in make_sawmill_sounds.py each file is one thing that stands somewhere. The door takes as long as it does in
set_shed_door() in game/places/sawmill_room.gd: a push, the wheels, the stop. cat_purr is some breaths of it, and the game
plays one after the other for as long as she likes it.
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import ease, line
from make_room_sounds import unit, wander
from make_sawmill_sounds import room
from make_sounds import RATE, SEED, burst, creak, grains, lowpass, mix, modes, noise, samples


def shed_door(rng, opening):
    """Seventy kilos of boards on two iron wheels. It rattles in the rail, and the whole wall answers when it stops."""
    pitch = rng.uniform(0.93, 1.07)

    def thump(deep=1.0):
        return mix([(modes(rng, 0.55, [(58.0 * pitch * deep, 0.30, 1.0), (103.0 * pitch, 0.20, 0.7), (187.0 * pitch, 0.12, 0.5), (402.0 * pitch, 0.06, 0.25)]), 0.0, 1.0),
                    (burst(rng, 0.04, 110.0, 1300.0, 0.035), 0.0, 0.6)])

    def clank(level):
        hz = rng.uniform(540.0, 700.0) * pitch
        return (modes(rng, 0.28, [(hz, 0.16, 1.0), (hz * 1.62, 0.11, 0.6), (hz * 2.71, 0.06, 0.35)]), level)
    long, begins = (1.55, 0.30) if opening else (1.45, 0.16)
    n = samples(long)
    speed = np.clip(line(n, [[0.0, 0.0], [0.25, 0.7], [0.75, 1.0], [long - 0.1, 0.55 if opening else 0.85], [long, 0.0]]), 0.0, 1.0)
    # The wheel is not round any more: a beat for every turn, and grit under it.
    turn = np.cumsum(speed) / RATE * 7.2 * 2 * np.pi
    beat = 0.45 + 0.55 * np.maximum(0.0, np.sin(turn + rng.uniform(0, 6))) ** 3 + 0.3 * np.maximum(0.0, np.sin(turn * 1.03 + 2.0)) ** 5
    roll = (unit(noise(rng, long, 85.0, 620.0, order=1.3, tilt=-3.0)[:n]) * beat + 0.5 * unit(grains(rng, long, 150.0, 0.010, 260.0, 1500.0)[:n])) * speed ** 1.3
    parts = [(roll * ease(n, 0.05, 0.05), begins, 0.55), (thump(1.2) * 0.35, 0.02, 1.0)]
    parts.append((creak(rng, 0.34, 26.0 * pitch, 58.0 * pitch, True), 0.05, 0.22))
    at = begins + 0.1
    while at < begins + long - 0.15:        # irons that hang loose in the rail
        clank_, level = clank(rng.uniform(0.05, 0.16))
        parts.append((clank_, at, level))
        at += rng.uniform(0.12, 0.34)
    stops = begins + long
    parts += [(thump(), stops, 1.0), (*clank(0.40)[:1], stops + 0.004, 0.40), (thump(1.3), stops + rng.uniform(0.17, 0.24), 0.28)]
    return base.finish(room(rng, mix(parts, tail=0.1), wet=0.22, size=0.22, dark=1900.0), -6.5 + rng.uniform(-1.0, 1.0), fade_out=0.08)


def cat_purr(rng):
    """Out and in, 25 beats a second. In is shorter, a little faster and weaker, and between them there is hardly a stop."""
    parts, at = [], 0.0
    for _ in range(3):
        for inward in (False, True):
            long = rng.uniform(0.62, 0.80) if inward else rng.uniform(0.85, 1.10)
            n = samples(long)
            rate = (27.0 if inward else 24.2) * (1.0 + 0.03 * wander(rng, long, 3.0, n))
            phase = 2 * np.pi * np.cumsum(rate) / RATE
            pulse = np.maximum(0.0, np.sin(phase)) ** 6
            uneven = 1.0 + 0.22 * wander(rng, long, 18.0, n)
            chest = unit(noise(rng, long, 60.0, 340.0, order=1.4, tilt=-3.0)[:n]) + 0.7 * np.sin(2 * np.pi * 118.0 * np.arange(n) / RATE + 0.9 * wander(rng, long, 30.0, n))
            throat = unit(noise(rng, long, 420.0, 1500.0, order=1.2, tilt=-4.0)[:n]) * 0.22
            parts.append(((chest + throat) * pulse * uneven * ease(n, 0.12, 0.10), at, 0.62 if inward else 1.0))
            at += long + rng.uniform(0.0, 0.05)
    return base.finish(lowpass(mix(parts), 1500.0, 1.2), -13.0 + rng.uniform(-1.0, 1.0), fade_out=0.10)


def cat_voice(rng, seconds, tune, vowels, level, rough=0.10):
    """A small throat: pulses at the pitch, and a mouth that opens and shuts while it sounds."""
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    pitch = np.interp(x, [p[0] for p in tune], [p[1] for p in tune]) * (1.0 + 0.012 * wander(rng, seconds, 9.0, n))
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    out = np.zeros(n)
    for k in range(1, 9):
        hz = pitch * k
        gain = np.zeros(n)
        for (place, width, strong) in vowels:
            middle = np.interp(x, [0.0, 0.45, 1.0], place)
            gain += strong * np.exp(-0.5 * ((hz - middle) / width) ** 2)
        out += np.sin(k * phase + 0.4 * k) * (gain + 0.03) / k ** 0.35
    out *= 1.0 + rough * wander(rng, seconds, 60.0, n)
    out += 0.05 * unit(noise(rng, seconds, 900.0, 2800.0)[:n]) * np.abs(out)
    return base.finish(lowpass(room(rng, out * ease(n, 0.05, 0.14), wet=0.12, size=0.12, dark=2200.0), 4200.0), level + rng.uniform(-1.5, 1.0), fade_out=0.05)


def cat_mew(rng):
    """An old one, and short. It is a remark more than a question."""
    top = rng.uniform(520.0, 640.0)
    return cat_voice(rng, rng.uniform(0.34, 0.60), [[0.0, top * 0.80], [0.25, top], [0.6, top * 0.93], [1.0, top * 0.66]],
                     [((700.0, 1250.0, 750.0), 330.0, 1.0), ((2100.0, 1800.0, 1300.0), 420.0, 0.5)], -13.0, rough=0.20)


def cat_chirr(rng):
    """What she says when she is woken: a roll in the throat with the mouth shut."""
    seconds = rng.uniform(0.28, 0.42)
    n = samples(seconds)
    sig = cat_voice(rng, seconds, [[0.0, 300.0], [1.0, rng.uniform(430.0, 520.0)]], [((500.0, 650.0, 900.0), 280.0, 1.0)], -14.0)
    t = np.arange(len(sig)) / RATE
    del n
    return base.finish(sig * (0.45 + 0.55 * np.maximum(0.0, np.sin(2 * np.pi * 26.0 * t)) ** 2), -14.0, fade_out=0.05)


def cat_pet(rng):
    """A hand along a coat: a soft rustle that comes, passes and is gone, low because hair is."""
    seconds = rng.uniform(0.55, 0.85)
    sig = grains(rng, seconds, 520.0, 0.014, 240.0, 1700.0, shape=lambda x: np.sin(np.pi * min(1.0, x * 1.15)) ** 1.3)
    return base.finish(lowpass(sig, 1900.0, 1.3), -21.0 + rng.uniform(-1.5, 1.0), fade_out=0.08)


def old_switch(rng):
    """Turned, not pressed: a spring that is wound until it throws over, in a case of bakelite."""
    pitch = rng.uniform(0.94, 1.06)
    snap = mix([(modes(rng, 0.09, [(760.0 * pitch, 0.040, 1.0), (1490.0 * pitch, 0.026, 0.7), (2600.0 * pitch, 0.014, 0.35)]), 0.0, 1.0), (burst(rng, 0.008, 500.0, 3600.0, 0.006), 0.0, 0.9)])
    wind = creak(rng, 0.10, 90.0, 190.0, True)
    return base.finish(room(rng, mix([(wind, 0.0, 0.10), (snap, 0.105, 1.0), (snap * 0.8, 0.105 + rng.uniform(0.011, 0.019), 0.35)]), wet=0.16, size=0.12, dark=2600.0), -11.0 + rng.uniform(-1.0, 1.0))


def drip_sack(rng):
    """A drop from four metres into wet sacking, with a little of the water that already lies there."""
    hz = rng.uniform(310.0, 460.0)
    n = samples(0.09)
    t = np.arange(n) / RATE
    plop = np.sin(2 * np.pi * np.cumsum(hz * (1.0 + 2.4 * t / 0.09)) / RATE) * np.exp(-t / 0.020)
    parts = [(modes(rng, 0.12, [(128.0, 0.05, 1.0), (240.0, 0.035, 0.5)]), 0.0, 0.8), (burst(rng, 0.03, 260.0, 1500.0, 0.018), 0.0, 0.5), (plop, 0.012, rng.uniform(0.1, 0.5))]
    return base.finish(room(rng, mix(parts, tail=0.05), wet=0.2, size=0.18, dark=1800.0), -17.0 + rng.uniform(-2.5, 1.0))


# (name, seed, takes, maker)
SOUNDS = [
    ("shed_door_open", 501, 4, lambda rng: shed_door(rng, True)),
    ("shed_door_shut", 502, 4, lambda rng: shed_door(rng, False)),
    ("cat_purr", 503, 5, cat_purr),
    ("cat_mew", 504, 4, cat_mew),
    ("cat_chirr", 505, 4, cat_chirr),
    ("cat_pet", 506, 6, cat_pet),
    ("old_switch", 507, 4, old_switch),
    ("drip_sack", 508, 6, drip_sack),
]


def build(only=None):
    written = []
    for name, seed, takes, maker in SOUNDS:
        if only not in (None, name):
            continue
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take])))
        written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("BARN_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
