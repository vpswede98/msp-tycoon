"""Synthesise what is heard at Sippbacken on the twenty-eighth and was not there before, into assets/sounds/.

Run from the project root:
    python tools/audio/make_home_day_sounds.py            write every file
    python tools/audio/make_home_day_sounds.py --verify   also print levels and check the ends

hammer_drill_1..3   the firm's drill against concrete: it runs up, the hammer catches, dust falls, and it is let go of
carton_open_1..3    a knife through brown tape, and two flaps
floor_polisher_1..3  the machine in the corridor, three seconds of it: the motor, and the brush on linoleum. They are laid over each other
voice_nephew, voice_polisher, voice_driver    one syllable a take, as for everybody else
voice_alarm_centre_phone                      the same on a telephone
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import spoken
from make_sounds import burst, finish, grains, lowpass, mix, modes, room
from make_spring_sounds import rung, said

SEED = 20090128


def highpass(sig, cutoff):
    return sig - lowpass(sig, cutoff)


def hammer_drill(rng):
    seconds = rng.uniform(1.9, 2.3)
    n = base.samples(seconds)
    t = np.arange(n) / base.RATE
    up = np.clip(t / 0.22, 0, 1) ** 0.6
    down = np.clip((seconds - 0.05 - t) / 0.30, 0, 1) ** 0.7
    speed = up * down
    bites = np.clip((t - 0.38) / 0.10, 0, 1) * np.clip((seconds - 0.42 - t) / 0.06, 0, 1)
    slow = 1.0 - 0.18 * bites + 0.015 * base.noise(rng, seconds, 2.0, 9.0)[:n]
    whine = 2 * np.pi * np.cumsum(410.0 * speed * slow) / base.RATE
    motor = 0.34 * np.sin(whine) + 0.20 * np.sin(2 * whine + 0.6) + 0.12 * np.sin(5.0 * whine) + 0.10 * np.sin(9.0 * whine + 1.0)
    motor = motor * speed ** 1.3
    # The hammer: a knock into the wall some forty times a second, never two alike.
    out = motor * 0.55
    at = 0.40
    while at < seconds - 0.44:
        i = base.samples(at)
        blow = burst(rng, 0.020, 90.0, 2600.0, 0.006)
        wall = modes(rng, 0.045, [(148 * rng.uniform(0.97, 1.03), 0.020, 0.9), (312 * rng.uniform(0.97, 1.03), 0.012, 0.5), (1650 * rng.uniform(0.9, 1.1), 0.004, 0.35)])
        for part, level in ((blow, 0.62), (wall, 0.85)):
            end = min(n, i + len(part))
            out[i:end] += part[: end - i] * level * rng.uniform(0.75, 1.0)
        at += rng.uniform(0.0215, 0.0265)
    dust = grains(rng, seconds, 420.0, 0.003, 2200.0, 8500.0, shape=lambda a: np.clip((a - 0.25) * 4, 0, 1) * np.clip((1.0 - a) * 6, 0, 1))
    k = min(n, len(dust))
    out[:k] += dust[:k] * 0.10
    return finish(room(rng, highpass(out, 60.0), wet=0.16), rng.uniform(-8.5, -7.0), fade_out=0.10)


def floor_polisher(rng):
    """A heavy motor that turns one large brush: a hum that never stands quite still, and a soft wet swish at each turn. It fades in and out, so that they join."""
    seconds = 3.2
    n = base.samples(seconds)
    t = np.arange(n) / base.RATE
    pace = 1.0 + 0.012 * base.noise(rng, seconds, 0.3, 2.0)[:n]
    turn = 2 * np.pi * np.cumsum(97.0 * pace) / base.RATE
    motor = 0.42 * np.sin(turn) + 0.30 * np.sin(2 * turn + 0.4) + 0.10 * np.sin(3 * turn + 1.1) + 0.05 * np.sin(6 * turn)
    brush = base.noise(rng, seconds, 500.0, 3800.0)[:n] * (0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(2.9 * pace) / base.RATE) ** 2)
    edge = np.clip(t / 0.6, 0, 1) * np.clip((seconds - t) / 0.6, 0, 1)
    out = (motor * 0.5 + brush * 0.22) * np.sin(edge * np.pi / 2)
    return finish(room(rng, highpass(out, 55.0), wet=0.22), -14.0, fade_out=0.05)


def carton_open(rng):
    knife = grains(rng, 0.34, 900.0, 0.004, 900.0, 5200.0, shape=lambda a: np.sin(np.pi * a) ** 0.6)
    parts = [(knife, 0.0, 0.42)]
    for at in (rng.uniform(0.46, 0.54), rng.uniform(0.74, 0.86)):
        flap = lowpass(grains(rng, 0.16, 260.0, 0.010, 160.0, 1500.0, shape=lambda a: (1.0 - a) ** 1.5), 1800.0)
        parts += [(flap, at, 0.62), (burst(rng, 0.040, 110.0, 700.0, 0.030), at + 0.01, 0.50)]
    return finish(room(rng, mix(parts), wet=0.06), rng.uniform(-13.0, -11.0), fade_out=0.06)


def voice_nephew(rng, take):
    """A man of fifty who explains things: even, a little through the nose."""
    out = said(rng, rng.uniform(0.070, 0.090), 124.0 * rng.uniform(0.95, 1.06), (1.00, 1.04), [(530.0, 120.0, 1.0), (1480.0, 200.0, 0.78), (2350.0, 300.0, 0.34)],
               tilt=0.95, breath=0.045, attack=0.006, hold=0.52, shake=0.07)
    return spoken(rng, out, fade_out=0.014)


def voice_polisher(rng, take):
    """Short, deep and friendly, and used to talking over a machine."""
    out = said(rng, rng.uniform(0.076, 0.098), 98.0 * rng.uniform(0.95, 1.05), (1.05, 0.94), [(610.0, 140.0, 1.0), (1020.0, 180.0, 0.82), (2250.0, 320.0, 0.24)],
               tilt=0.86, breath=0.030, attack=0.004, hold=0.56, shake=0.10)
    return spoken(rng, out, fade_out=0.013)


def voice_driver(rng, take):
    """Has driven two miles for nothing, and says so without raising his voice."""
    out = said(rng, rng.uniform(0.088, 0.110), 112.0 * rng.uniform(0.96, 1.04), (0.99, 0.91), [(480.0, 110.0, 1.0), (1240.0, 190.0, 0.62), (2420.0, 300.0, 0.26)],
               tilt=1.02, breath=0.050, attack=0.009, hold=0.50, shake=0.06)
    return spoken(rng, out, fade_out=0.018)


def voice_alarm_centre(rng, take):
    """She sits in Falun and has said the same sentence since seven: clear, friendly, and through a telephone."""
    out = said(rng, rng.uniform(0.068, 0.084), 216.0 * rng.uniform(0.96, 1.05), (1.02, 1.00), [(590.0, 120.0, 1.0), (1850.0, 220.0, 0.80), (2700.0, 330.0, 0.40)],
               tilt=0.92, breath=0.030, attack=0.005, hold=0.54, shake=0.04)
    return spoken(rng, out, fade_out=0.010)


HANDS = [("hammer_drill", 901, 3, hammer_drill), ("carton_open", 902, 3, carton_open), ("floor_polisher", 903, 3, floor_polisher)]
VOICES = [("voice_nephew", 911, 6, voice_nephew), ("voice_polisher", 912, 6, voice_polisher), ("voice_driver", 913, 6, voice_driver), ("voice_alarm_centre_phone", 914, 6, rung(voice_alarm_centre))]


if __name__ == "__main__":
    for name, seed, takes, maker in HANDS:
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take])))
    for name, seed, takes, maker in VOICES:
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take]), take))
    names = [one[0] for one in HANDS + VOICES]
    print("HOME_DAY_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
