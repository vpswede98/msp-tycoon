"""Synthesise what is heard in the school's computer room into assets/sounds/.

Run from the project root:
    python tools/audio/make_school_sounds.py                write every file
    python tools/audio/make_school_sounds.py --verify       also print levels and check the ends
    python tools/audio/make_school_sounds.py --only keys

As in make_place_sounds.py each file is one thing that stands somewhere, and there is no sound of "a room".
What belongs to the evening: school_pcs only while computers are on, tube_buzz while the lamps by the door
are lit, boiler and boiler_fires under the corner by the bench. What belongs to the morning: school_bell,
then a few corridor_break, and corridor_lesson the rest of the time, all from behind the door.
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import ease, heavy, lever, line, on_the_phone, spoken, syllable, voice_birgitta, voice_gittan
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sawmill_sounds import room
from make_sounds import RATE, SEED, burst, creak, grains, lowpass, mix, modes, noise, samples


# ---------------------------------------------------------------------------
# What goes on

def school_pcs(rng):
    """Sixteen of them, bought twice: ten small fans that run at the same speed, nearly, and six larger ones
    that do not. What is heard is that they do not agree. Dull air, and disks that turn."""
    seconds = 53.0
    air = unit(noise(rng, seconds, 110.0, 430.0, order=1.2, tilt=-3.5)) * (1.0 + 0.10 * wander(rng, seconds, 0.3))
    out = 0.9 * air
    for k in range(10):
        hz = 218.0 + rng.uniform(-5.0, 5.0)
        near = rng.uniform(0.25, 1.0)
        out = out + 0.22 * near * (tone(rng, seconds, hz, 0.004) + 0.22 * tone(rng, seconds, hz * 2.0, 0.004)) * (1.0 + 0.25 * wander(rng, seconds, 0.3))
    for k in range(6):
        hz = 141.0 + rng.uniform(-7.0, 7.0)
        out = out + 0.26 * rng.uniform(0.3, 1.0) * tone(rng, seconds, hz, 0.006) * (1.0 + 0.25 * wander(rng, seconds, 0.4))
    for hz in (90.0, 90.15, 120.0, 119.8):
        out = out + 0.20 * tone(rng, seconds, hz)
    return as_loop(lowpass(out, 1100.0, order=1.4))


def tube_buzz(rng):
    """The lamp by the door: its ballast has come loose from the tin, and the tin joins in. Overtones of 100 Hz
    that lean to the odd side, and a rattle that swells and lets go by itself."""
    seconds = 47.0
    n = samples(seconds)
    out = np.zeros(n)
    loose = np.clip(0.55 + 0.6 * wander(rng, seconds, 0.35), 0.05, 1.2)
    for k, db, tin in ((1, -4.0, 0), (2, -3.0, 0), (3, -6.0, 1), (4, -12.0, 0), (5, -8.0, 1), (7, -12.0, 1), (9, -17.0, 1), (11, -21.0, 1), (14, -27.0, 1), (17, -31.0, 1)):
        out += 10.0 ** (db / 20.0) * tone(rng, seconds, 100.0 * k) * (loose if tin else 1.0 + 0.08 * wander(rng, seconds, 0.3))
    return as_loop(out)


def boiler(rng):
    """Fifty kilowatts of oil burner under a concrete floor. The fan of it, the pump, and the flame: all that is
    left up here is what the floor can carry."""
    seconds = 59.0
    n = samples(seconds)
    flame = unit(noise(rng, seconds, 38.0, 120.0, order=1.6, tilt=-3.0)) * (1.0 + 0.22 * wander(rng, seconds, 1.8))
    out = 0.75 * flame + 0.75 * tone(rng, seconds, 49.0, 0.002) + 0.55 * tone(rng, seconds, 98.0, 0.002) * (1.0 + 0.2 * wander(rng, seconds, 0.5))
    out += 0.24 * tone(rng, seconds, 147.0, 0.002) + 0.20 * tone(rng, seconds, 196.0, 0.002) * (1.0 + 0.3 * wander(rng, seconds, 0.3))
    return as_loop(lowpass(out[:n], 260.0, order=1.6))


# ---------------------------------------------------------------------------
# What happens

def boiler_fires(rng):
    """It stops and starts by itself: a relay, the fan runs up, a tick of the spark, and it catches with a thump
    in the pipes."""
    catch = rng.uniform(2.4, 3.6)
    long = catch + rng.uniform(3.2, 4.4)
    n = samples(long)
    speed = heavy(line(n, [[0.0, 0.0], [0.15, 0.0], [0.2, 1.0], [long, 1.0]]), 0.55, 0.3)
    phase = 2 * np.pi * np.cumsum(49.0 * speed) / RATE
    fan = (np.sin(phase) + 0.7 * np.sin(2 * phase + 0.6) + 0.35 * np.sin(4 * phase + 1.1)) * speed
    lit = line(n, [[0.0, 0.0], [catch, 0.0], [catch + 0.06, 1.0], [catch + 0.7, 0.55], [long, 0.5]])
    flame = unit(noise(rng, long, 35.0, 130.0, order=1.5, tilt=-3.0)[:n]) * lit
    parts = [((0.5 * fan + 0.9 * flame) * ease(n, 0.02, 1.6), 0.0, 1.0),
             (modes(rng, 0.10, [(210.0, 0.05, 1.0), (470.0, 0.03, 0.5)]), 0.14, 0.7),
             (modes(rng, 0.8, [(46.0, 0.45, 1.0), (71.0, 0.35, 0.7), (118.0, 0.2, 0.4)]), catch, 1.3)]
    for k in range(int(rng.integers(2, 6))):        # the pipes give way as they warm
        hz = rng.uniform(380.0, 900.0)
        parts.append((modes(rng, 0.25, [(hz, 0.13, 1.0), (hz * 2.3, 0.07, 0.4)]), catch + rng.uniform(0.4, long - catch - 0.4), rng.uniform(0.05, 0.16)))
    return as_event(rng, lowpass(mix(parts), 620.0, 1.2), fade_out=0.5, vary=1.5)


def school_bell(rng):
    """The bell over the door in the corridor: two brass cups and a hammer on a 50 Hz coil, let go by a clock
    that is somebody's job. Heard through the wall."""
    long = rng.uniform(3.4, 5.2)
    n = samples(long + 1.6)
    t = np.arange(n) / RATE
    strikes = np.zeros(n)
    at = 0.0
    while at < long:
        strikes[samples(at)] += rng.uniform(0.6, 1.0)
        at += (1.0 / 24.0) * rng.uniform(0.96, 1.04)
    cup = np.zeros(samples(1.6))
    tt = np.arange(len(cup)) / RATE
    for hz, fall, level in ((1130.0, 0.9, 1.0), (1172.0, 0.8, 0.8), (2710.0, 0.55, 0.7), (2795.0, 0.5, 0.5), (4660.0, 0.28, 0.3), (5480.0, 0.2, 0.15)):
        cup += level * np.sin(2 * np.pi * hz * tt * rng.uniform(0.998, 1.002) + rng.uniform(0, 6)) * np.exp(-tt * 6.9 / fall)
    whole = 2 ** int(np.ceil(np.log2(n + len(cup))))
    ring = np.fft.irfft(np.fft.rfft(strikes, whole) * np.fft.rfft(cup, whole), whole)[:n]
    ring *= 1.0 + 0.12 * wander(rng, n / RATE, 3.0, n)
    coil = np.sin(2 * np.pi * 100.0 * t) * (t < long) * 0.05 * np.max(np.abs(ring))
    return as_event(rng, lowpass(room(rng, ring + coil, wet=0.30, size=0.9, dark=2600.0), 2300.0, 1.0), fade_out=0.4, vary=0.8)


def child(rng, kind):
    """One voice of ten to fifteen years down a corridor, too far off for words. A row of syllables with a tune."""
    pitch = rng.uniform(235.0, 330.0) * (0.62 if rng.uniform() < 0.22 else 1.0)
    parts, at = [], 0.0
    shout = kind == "shout"
    for k in range(int(rng.integers(1, 3) if shout else rng.integers(3, 10))):
        seconds = rng.uniform(0.22, 0.60) if shout else rng.uniform(0.07, 0.17)
        n = samples(seconds)
        x = np.linspace(0.0, 1.0, n)
        way = (1.5 + 0.35 * np.sin(np.pi * x)) if shout else (1.0 + rng.uniform(-0.18, 0.22) * x + rng.uniform(-0.08, 0.12))
        vowel = [(420.0, 2300.0), (760.0, 1350.0), (560.0, 1000.0), (640.0, 1900.0)][int(rng.integers(0, 4))]
        parts.append((syllable(rng, seconds, pitch * way, [(vowel[0] * 1.12, 150.0, 1.0), (vowel[1] * 1.12, 240.0, 0.7), (3200.0, 500.0, 0.25)], tilt=0.85, breath=0.03, attack=0.02 if shout else 0.008, hold=0.6), at, rng.uniform(0.6, 1.0)))
        at += seconds + rng.uniform(0.01, 0.10) + (0.25 if rng.uniform() < 0.12 else 0.0)
    if rng.uniform() < 0.25 and not shout:      # and laughs at it
        for k in range(int(rng.integers(3, 6))):
            parts.append((syllable(rng, 0.07, pitch * (1.35 - 0.06 * k) * np.ones(samples(0.07)), [(800.0, 200.0, 1.0), (1500.0, 260.0, 0.6)], breath=0.12), at + 0.13 * k, 0.7 * 0.86 ** k))
    return mix(parts)


def feet(rng, runs, seconds):
    parts, at, side = [], 0.0, 0
    step = rng.uniform(0.27, 0.33) if runs else rng.uniform(0.50, 0.62)
    n_all = max(2, int(seconds / step))
    for k in range(n_all):
        come = np.sin(np.pi * (k + 0.5) / n_all) ** 0.8
        low = rng.uniform(80.0, 120.0)
        foot = mix([(modes(rng, 0.12, [(low, 0.07, 1.0), (low * 2.6, 0.04, 0.5)]), 0.0, 1.0), (burst(rng, 0.03, 200.0, 1600.0, 0.02), 0.0, 0.5 if runs else 0.35)])
        parts.append((foot, at, come * rng.uniform(0.7, 1.0)))
        if rng.uniform() < 0.05:        # rubber soles on polished stone
            hz = rng.uniform(1300.0, 2100.0)
            n = samples(0.09)
            parts.append((np.sin(2 * np.pi * np.cumsum(np.linspace(hz, hz * 1.25, n)) / RATE) * ease(n, 0.01, 0.03), at + 0.05, 0.10))
        at += step * rng.uniform(0.93, 1.07)
    return mix(parts)


def locker(rng):
    hz = rng.uniform(170.0, 260.0)
    return mix([(modes(rng, 0.6, [(hz, 0.30, 1.0), (hz * 1.6, 0.22, 0.8), (hz * 2.7, 0.16, 0.6), (hz * 4.4, 0.10, 0.4)]), 0.0, 1.0), (burst(rng, 0.03, 200.0, 2500.0, 0.025), 0.0, 0.8),
                (modes(rng, 0.3, [(hz * 1.1, 0.15, 0.5), (hz * 3.0, 0.1, 0.4)]), rng.uniform(0.05, 0.12), 0.5)])


def corridor_break(rng):
    """Three hundred of them, let out at once: eight seconds of it, through a door with a pane in it."""
    long = rng.uniform(8.0, 11.0)
    parts = []
    for k in range(int(rng.integers(13, 19))):
        parts.append((child(rng, "shout" if rng.uniform() < 0.24 else "talk"), rng.uniform(0.0, long - 1.3), rng.uniform(0.15, 1.0) ** 1.5))
    for k in range(int(rng.integers(3, 6))):
        parts.append((feet(rng, rng.uniform() < 0.6, rng.uniform(1.5, 3.5)), rng.uniform(0.0, long - 3.0), rng.uniform(0.25, 0.8)))
    for k in range(int(rng.integers(1, 4))):
        parts.append((locker(rng), rng.uniform(0.5, long - 1.5), rng.uniform(0.25, 0.6)))
    whole = mix(parts)
    whole = whole * ease(len(whole), 1.2, 1.8)
    return as_event(rng, lowpass(room(rng, whole, wet=0.42, size=1.1, dark=1700.0), 1250.0, 1.1), fade_out=0.8, vary=1.5)


def corridor_lesson(rng):
    """One at a time, a long way off: somebody late, a door, a chair, a class that answers."""
    kind = rng.integers(0, 4)
    if kind == 0:
        parts = [(feet(rng, False, rng.uniform(3.5, 6.0)), 0.0, 1.0)]
    elif kind == 1:
        parts = [(feet(rng, True, rng.uniform(2.0, 3.0)), 0.0, 1.0), (locker(rng), rng.uniform(3.0, 3.6), 0.9)]
    elif kind == 2:
        parts = [(lever(rng, 0.9), 0.0, 0.6), (modes(rng, 0.5, [(82.0, 0.25, 1.0), (150.0, 0.16, 0.7), (290.0, 0.09, 0.4)]), rng.uniform(0.9, 1.6), 1.2), (feet(rng, False, 2.5), rng.uniform(1.9, 2.4), 0.6)]
    else:
        n = samples(0.5)
        scrape = np.sin(2 * np.pi * np.cumsum(line(n, [[0.0, 190.0], [0.2, 240.0], [0.5, 205.0]]) * (1.0 + 0.05 * wander(rng, 0.5, 40.0, n))) / RATE) ** 5 * ease(n, 0.05, 0.1)
        parts = [(scrape, 0.0, 0.9), (child(rng, "talk"), 0.8, 0.45), (child(rng, "talk"), rng.uniform(1.8, 2.8), 0.35)]
    return as_event(rng, lowpass(room(rng, mix(parts), wet=0.40, size=1.2, dark=1500.0), 1000.0, 1.1), fade_out=0.6, vary=2.5)


# ---------------------------------------------------------------------------
# What hands do

def clink(rng, big=False):
    """Two keys that meet. Steel and brass, held in the middle or not."""
    hz = rng.uniform(2100.0, 3900.0) * (0.62 if big else 1.0)
    fall = rng.uniform(0.05, 0.16)
    return mix([(modes(rng, 0.30, [(hz, fall, 1.0), (hz * 1.47, fall * 0.8, 0.7), (hz * 2.31, fall * 0.5, 0.4), (hz * 0.53, fall * 0.4, 0.35)], spread=0.05), 0.0, 1.0), (burst(rng, 0.003, 1200.0, 6500.0, 0.002), 0.0, 0.5)])


def keys(rng):
    """One key goes round the ring: it slides on the wire, and falls against the others."""
    parts = [(grains(rng, 0.13, 210.0, 0.004, 1500.0, 4600.0, shape=lambda x: 0.4 + 0.6 * x), 0.0, 0.16)]
    at = rng.uniform(0.09, 0.15)
    for k in range(int(rng.integers(2, 6))):
        parts.append((clink(rng, rng.uniform() < 0.3), at, rng.uniform(0.6, 1.0) * 0.62 ** k))
        at += rng.uniform(0.018, 0.075)
    return base.finish(lowpass(room(rng, mix(parts), wet=0.08, size=0.07), 6500.0), -15.0 + rng.uniform(-2.5, 1.5), fade_out=0.04)


def keys_walk(rng):
    """Forty of them on a belt or in a hand, somebody walks with them: a shake for each step."""
    parts, at = [], 0.0
    for step in range(int(rng.integers(3, 6))):
        for k in range(int(rng.integers(5, 10))):
            parts.append((clink(rng, rng.uniform() < 0.3), at + abs(rng.normal(0.0, 0.055)), rng.uniform(0.25, 0.9)))
        at += rng.uniform(0.50, 0.58)
    return base.finish(lowpass(room(rng, mix(parts), wet=0.10, size=0.08), 5800.0), -13.0 + rng.uniform(-1.5, 1.0), fade_out=0.05)


def keys_caught(rng):
    """The hand closes round them, because she has made up her mind."""
    parts = []
    for k in range(int(rng.integers(8, 14))):
        when = rng.uniform(0.0, 0.10)
        parts.append((clink(rng, rng.uniform() < 0.5) [: samples(0.05)], when, rng.uniform(0.3, 0.9)))
    parts.append((burst(rng, 0.05, 180.0, 1100.0, 0.045), 0.10, 0.9))
    return base.finish(lowpass(room(rng, mix(parts), wet=0.08, size=0.06), 5200.0), -12.0 + rng.uniform(-1.5, 1.0), fade_out=0.03)


def phone_boiler(rng):
    """Agneta's mobile, 2008: a tune of its own that somebody else put in it, sixteen notes and a hole, out of a
    speaker in the back of a tough little phone in a fleece pocket. 6.4 s that loops. She lets it ring."""
    beat = 0.133
    n_all = samples(6.4)
    out = np.zeros(n_all)
    # A stubborn walk up in E minor that turns back every time it is about to arrive.
    tune = [(0, 76), (2, 79), (3, 78), (4, 76), (6, 71), (8, 74), (10, 78), (11, 76), (12, 74), (14, 69), (16, 72), (18, 76), (19, 74), (20, 72), (22, 71), (24, 75), (26, 78), (28, 83), (30, 82)]
    under = [(0, 52), (4, 59), (8, 50), (12, 57), (16, 48), (20, 55), (24, 47), (28, 54)]
    for notes, long, level in ((tune, 1.7, 1.0), (under, 3.2, 0.40)):
        for step, key in notes:
            hz = 440.0 * 2.0 ** ((key - 69) / 12.0)
            n = samples(beat * long)
            t = np.arange(n) / RATE
            # A cheap synthesiser: one sine that bends another, brighter at the start.
            note = np.sin(2 * np.pi * hz * t + 2.4 * np.exp(-t * 11.0) * np.sin(2 * np.pi * 3.0 * hz * t)) + 0.28 * np.sin(2 * np.pi * 2.0 * hz * t)
            note *= np.exp(-t * (5.5 if level == 1.0 else 7.0)) * ease(n, 0.003, 0.02)
            base.add_round(out, note, samples(0.04 + step * beat), level)
    motor = np.zeros(n_all)
    for start in (0.04, 2.17):
        n = samples(1.0)
        t = np.arange(n) / RATE
        shake = (np.sin(2 * np.pi * 172.0 * t) + 0.4 * np.sin(2 * np.pi * 344.0 * t)) * ease(n, 0.05, 0.12) * (1.0 + 0.2 * wander(rng, 1.0, 12.0, n))
        base.add_round(motor, shake, samples(start), 0.30)
    small = np.fft.irfft(np.fft.rfft(np.tanh(1.3 * out)) * base.band_gain(np.fft.rfftfreq(n_all, 1.0 / RATE), 560.0, 3000.0, 1.5), n_all)       # the coin, and the fleece round it
    whole = small + motor * 0.35
    return whole * 10.0 ** (-10.0 / 20.0) / np.max(np.abs(whole))


def class_door(rng, opening):
    """A school door: heavy, with a pane that is held by putty, a lever that ten thousand hands have been on."""
    pitch = rng.uniform(0.94, 1.06)
    slam = mix([(modes(rng, 0.5, [(68.0 * pitch, 0.26, 1.0), (121.0 * pitch, 0.18, 0.8), (233.0 * pitch, 0.10, 0.5), (420.0, 0.05, 0.25)]), 0.0, 1.0), (burst(rng, 0.03, 120.0, 1300.0, 0.03), 0.0, 0.7)])
    if opening:
        parts = [(lever(rng, 0.86 * pitch), 0.0, 0.8), (slam, 0.11, 0.25), (creak(rng, 0.55, 24.0 * pitch, 52.0 * pitch, True), 0.22, 0.20)]
        pane = 0.12
    else:
        shut = rng.uniform(0.62, 0.74)
        parts = [(creak(rng, 0.45, 26.0 * pitch, 50.0 * pitch, False), 0.02, 0.15), (slam, shut, 1.0), (lever(rng, 0.8 * pitch), shut + 0.02, 0.6)]
        pane = shut
    for k in range(5):
        parts.append((modes(rng, 0.10, [(830.0 * pitch, 0.06, 1.0), (1490.0 * pitch, 0.04, 0.6)]), pane + 0.012 + 0.024 * k, 0.12 * 0.6 ** k))
    return base.finish(room(rng, mix(parts), wet=0.22, size=0.35, dark=2200.0), -7.0 + rng.uniform(-1.5, 1.0), fade_out=0.05)


def chair_scrape(rng):
    """Steel tubes with one plastic foot missing, on linoleum."""
    seconds = rng.uniform(0.28, 0.6)
    n = samples(seconds)
    hz = rng.uniform(150.0, 260.0)
    pitch = hz * line(n, [[0.0, 0.8], [seconds * 0.3, 1.1], [seconds, 0.9]]) * (1.0 + 0.06 * wander(rng, seconds, 45.0, n))
    sticks = np.abs(np.sin(np.pi * np.cumsum(pitch) / RATE)) ** 0.4
    body = (sticks - np.mean(sticks)) * 2.0 + 0.4 * unit(noise(rng, seconds, 250.0, 1700.0, tilt=-3.0)[:n]) * sticks
    parts = [(body * ease(n, 0.04, 0.09), 0.0, 1.0), (modes(rng, 0.2, [(310.0, 0.10, 1.0), (740.0, 0.07, 0.5)]), seconds * 0.95, 0.35)]
    return base.finish(lowpass(room(rng, mix(parts), wet=0.20, size=0.3, dark=2000.0), 2600.0), -13.0 + rng.uniform(-2.0, 1.5), fade_out=0.04)


# ---------------------------------------------------------------------------
# Who speaks

def voice_agneta(rng, take):
    """Agneta: a warm, low, quick voice that has called things out in a boiler room for years. It starts high in
    each syllable and is thrown away at the end, because she is already on her way."""
    seconds = rng.uniform(0.070, 0.092)
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    pitch = 196.0 * rng.uniform(0.94, 1.08) * (1.10 - 0.22 * x ** 1.4)
    out = syllable(rng, seconds, pitch, [(610.0, 130.0, 1.0), (1560.0, 210.0, 0.72), (2780.0, 380.0, 0.30)], tilt=0.95, breath=0.035, attack=0.005, hold=0.42, shake=0.08)
    return spoken(rng, out, fade_out=0.014)


def voice_pupil(rng, take):
    """Twelve years old and not very interested: high, flat, and through the nose."""
    seconds = rng.uniform(0.082, 0.118)
    n = samples(seconds)
    pitch = 262.0 * rng.uniform(0.96, 1.05) * np.linspace(1.0, 0.95, n)
    out = syllable(rng, seconds, pitch, [(480.0, 110.0, 1.0), (1150.0, 160.0, 0.35), (2550.0, 330.0, 0.50)], tilt=1.0, breath=0.02, attack=0.012, hold=0.6, shake=0.05)
    return spoken(rng, out, fade_out=0.018)


def voice_malin(rng, take):
    """Malin: quick and light, and every one slides up at the end as if she were asking."""
    seconds = rng.uniform(0.050, 0.068)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 286.0 * rng.uniform(0.94, 1.08) * (0.93 + 0.20 * x ** 2.0)
    return spoken(rng, syllable(rng, seconds, pitch, [(640.0, 150.0, 1.0), (1980.0, 280.0, 0.80), (3100.0, 380.0, 0.35)], tilt=0.95, breath=0.05, attack=0.006, hold=0.5, shake=0.09), fade_out=0.012)


def voice_kent_ove(rng, take):
    """Kent-Ove: broad, dark and level, and it takes its time to stop."""
    seconds = rng.uniform(0.112, 0.140)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 98.0 * rng.uniform(0.97, 1.04) * (1.02 - 0.06 * x)
    return spoken(rng, syllable(rng, seconds, pitch, [(430.0, 120.0, 1.0), (900.0, 170.0, 0.65), (2150.0, 300.0, 0.14)], tilt=1.0, breath=0.02, attack=0.014, hold=0.6, shake=0.07), fade_out=0.025)


def voice_dragan(rng, take):
    """Dragan: low and clear, each syllable set down by itself, with a hard beginning."""
    seconds = rng.uniform(0.074, 0.092)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 124.0 * rng.uniform(0.94, 1.07) * (1.08 - 0.16 * x)
    return spoken(rng, syllable(rng, seconds, pitch, [(600.0, 130.0, 1.0), (1240.0, 190.0, 0.85), (2500.0, 320.0, 0.30)], tilt=0.88, breath=0.012, attack=0.003, hold=0.48, shake=0.08), fade_out=0.014)


def voice_marita(rng, take):
    """Marita: short, dry and even, a little hoarse after eleven years of calling across a yard."""
    seconds = rng.uniform(0.056, 0.072)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 178.0 * rng.uniform(0.96, 1.05) * (1.04 - 0.10 * x)
    return spoken(rng, syllable(rng, seconds, pitch, [(700.0, 150.0, 1.0), (1420.0, 210.0, 0.90), (2900.0, 400.0, 0.26)], tilt=0.86, breath=0.085, attack=0.003, hold=0.40, shake=0.12), fade_out=0.010)


def voice_tomas(rng, take):
    """Tomas is only heard on the telephone: careful, in the middle, a little through the teeth."""
    seconds = rng.uniform(0.066, 0.084)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 151.0 * rng.uniform(0.97, 1.04) * (1.03 - 0.08 * x)
    return spoken(rng, syllable(rng, seconds, pitch, [(420.0, 110.0, 0.9), (1720.0, 230.0, 0.9), (2700.0, 320.0, 0.45)], tilt=0.92, breath=0.03, attack=0.007, hold=0.5, shake=0.06), fade_out=0.014)


def rung(maker):
    """The same voice at the other end of a call."""
    return lambda rng, take: on_the_phone(rng, maker(rng, take))


# ---------------------------------------------------------------------------
# (name, seed, takes, maker)

ROOM = [
    ("school_pcs", 501, 1, school_pcs),
    ("tube_buzz", 502, 1, tube_buzz),
    ("boiler", 503, 1, boiler),
    ("boiler_fires", 511, 4, boiler_fires),
    ("school_bell", 512, 4, school_bell),
    ("corridor_break", 513, 6, corridor_break),
    ("corridor_lesson", 514, 10, corridor_lesson),
]
HANDS = [
    ("keys", 521, 12, keys),
    ("keys_walk", 522, 5, keys_walk),
    ("keys_caught", 523, 4, keys_caught),
    ("phone_boiler", 524, 1, phone_boiler),
    ("school_door_open", 525, 4, lambda rng: class_door(rng, True)),
    ("school_door_shut", 526, 4, lambda rng: class_door(rng, False)),
    ("chair_scrape", 527, 6, chair_scrape),
]
VOICES = [("voice_agneta", 531, 7, voice_agneta), ("voice_pupil", 532, 7, voice_pupil),
          ("voice_malin", 533, 7, voice_malin), ("voice_kent_ove", 534, 7, voice_kent_ove), ("voice_dragan", 535, 7, voice_dragan),
          ("voice_malin_phone", 536, 7, rung(voice_malin)), ("voice_kent_ove_phone", 537, 7, rung(voice_kent_ove)), ("voice_dragan_phone", 538, 7, rung(voice_dragan)),
          ("voice_marita", 543, 7, voice_marita), ("voice_marita_phone", 544, 7, rung(voice_marita)),
          ("voice_tomas_phone", 539, 7, rung(voice_tomas)), ("voice_birgitta_phone", 540, 7, rung(voice_birgitta)), ("voice_gittan_phone", 545, 7, rung(voice_gittan)),
          ("voice_agneta_phone", 546, 7, rung(voice_agneta))]


def build(only=None):
    written = []
    for kind in (ROOM, HANDS, VOICES):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                rng = np.random.default_rng([SEED, seed, take])
                sig = maker(rng, take) if kind is VOICES else maker(rng)
                (write_half if kind is ROOM else base.write)(name if takes == 1 else "%s_%d" % (name, take), sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("SCHOOL_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
