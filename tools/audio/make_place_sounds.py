"""Synthesise what the dentist's clinic and the firm's premises sound like into assets/sounds/.

Run from the project root:
    python tools/audio/make_place_sounds.py                 write every file
    python tools/audio/make_place_sounds.py --verify        also print levels and check the ends
    python tools/audio/make_place_sounds.py --only tooth_drill    write one sound and leave the rest

As in make_room_sounds.py there is no sound of "a room": every file is one thing that stands
somewhere. game/audio/place_mix.gd says where, how loud and how often. Only the pump goes round, and
nothing happens in it. The bubbles do not: they are many short takes, laid one after the other by the
game, so that there is no round to hear.

Nothing may hiss evenly. Where air or paper needs noise, it is broken up into grains, or it swells and
moves in pitch for as long as it lasts. tools/audio/measure_sounds.py measures that.

What is heard through a wall, a door or a pane is damped here, in the file, not in the game.
"""
import sys

import numpy as np

import make_sounds as base
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sounds import (HIGH_LOUDNESS, LOW_LOUDNESS, RATE, SEED, burst, creak, decay, finish, grains, loudness, lowpass, mix,
                         modes, noise, phone_line, room, samples)


# ---------------------------------------------------------------------------
# Building blocks

def ease(n, rise, fall):
    """Up in `rise` seconds and down in `fall`, both round."""
    t = np.arange(n) / RATE
    up = np.clip(t / max(rise, 1e-4), 0.0, 1.0)
    down = np.clip((n / RATE - t) / max(fall, 1e-4), 0.0, 1.0)
    return (0.5 - 0.5 * np.cos(np.pi * up)) * (0.5 - 0.5 * np.cos(np.pi * down))


def line(n, points):
    """A line through [second, value] points, a little rounded."""
    t = np.arange(n) / RATE
    drawn = np.interp(t, [p[0] for p in points], [p[1] for p in points])
    width = min(samples(0.03), n // 4)
    window = np.hanning(width + 2)[1:-1]
    padded = np.concatenate([np.full(width, drawn[0]), drawn, np.full(width, drawn[-1])])
    return np.convolve(padded, window / window.sum(), "same")[width:width + n]


def heavy(wanted, up, down, turns=0.0):
    """Something that turns and has weight: it goes towards what is wanted of it, faster at first, in
    `up` seconds when it gains speed and `down` when it loses it. `turns` is how fast it goes already."""
    every = 32
    out, now = np.zeros(len(wanted) // every + 1), turns
    for i, goal in enumerate(wanted[::every][:len(out)]):
        now += (goal - now) * (1.0 - np.exp(-every / RATE / (up if goal > now else down)))
        out[i] = now
    return np.interp(np.arange(len(wanted)) / every, np.arange(len(out)), out)


def coloured(rng, seconds, pitch, width):
    """Air that sings without being a tone: a narrow band that follows a line of pitch."""
    n = len(pitch)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    slow = [unit(noise(rng, seconds, None, width, order=2.0)[:n]) for _ in range(2)]
    return 0.7 * (slow[0] * np.cos(phase) + slow[1] * np.sin(phase))


def bubble(rng, hz, seconds, rise):
    """One bubble that lets go: it sings at the pitch of its size, and a little higher as it goes."""
    n = samples(seconds * 1.4)
    t = np.arange(n) / RATE
    phase = 2 * np.pi * np.cumsum(hz * (1.0 + rise * t)) / RATE
    return np.sin(phase + rng.uniform(0, 6.28)) * decay(n, seconds, attack=0.0025)


def through(rng, sig, cutoff, order=1.2, wet=0.18, size=0.12):
    """On the other side of something, with a little of the room it is in."""
    return lowpass(room(rng, sig, wet=wet, size=size, dark=min(3000.0, cutoff * 1.4)), cutoff, order)


# ---------------------------------------------------------------------------
# The clinic

def aquarium_pump(rng):
    """The air pump inside the cabinet: a rubber membrane pulled by the mains, fifty times a second, on
    a shelf that hums along. No air is heard, only the iron and the wood."""
    seconds = 47.0
    out = np.zeros(samples(seconds))
    for hz, db in ((50.0, -4.0), (100.0, 0.0), (150.0, -6.0), (200.0, -9.0), (250.0, -12.0), (350.0, -17.0), (400.0, -21.0), (550.0, -25.0), (650.0, -29.0)):
        out += 10.0 ** (db / 20.0) * tone(rng, seconds, hz) * (1.0 + 0.16 * wander(rng, seconds, 0.3))
    # The cabinet's back is loose along one edge and answers a hair off.
    out += 10.0 ** (-13.0 / 20.0) * tone(rng, seconds, 187.0, 0.012) * (1.0 + 0.6 * wander(rng, seconds, 0.2))
    return as_loop(lowpass(out, 700.0, order=1.5))


def aquarium_bubbles(rng):
    """Air out of a stone at the bottom, under a lid. They come in clumps: a string of small ones, a
    fat one that was late, then hardly any."""
    seconds = rng.uniform(1.4, 3.0)
    parts, at = [], 0.0
    size = rng.uniform(0.85, 1.2)
    while at < seconds:
        clump = int(rng.integers(2, 9))
        for _ in range(clump):
            fat = rng.uniform() < 0.16
            hz = size * (rng.uniform(430.0, 700.0) if fat else rng.uniform(800.0, 1750.0))
            parts.append((bubble(rng, hz, rng.uniform(0.035, 0.075) * (1.5 if fat else 1.0), rng.uniform(1.0, 5.0)), at, (0.9 if fat else 0.6) * rng.uniform(0.15, 1.0)))
            at += rng.uniform(0.025, 0.115)
        at += rng.uniform(0.04, 0.34)
    out = mix(parts, tail=0.08)
    swell = np.maximum(0.25, 0.75 + 0.45 * wander(rng, len(out) / RATE, 1.2, len(out)))
    return as_event(rng, lowpass(room(rng, out * swell * ease(len(out), 0.12, 0.35), wet=0.10, size=0.05, dark=1800.0), 2000.0, 1.2), fade_out=0.10, vary=2.0)


def drill(rng):
    """The turbine through a shut door. It runs up, it touches, and under the hand it sinks and growls. It
    is never held long: a second here, half a second there, and it whistles down."""
    touches = int(rng.integers(1, 4))
    at = rng.uniform(0.28, 0.45)
    free = rng.uniform(3150.0, 3650.0)
    speed, load = [[0.0, 0.9], [0.05, 1.0], [at, 1.0]], [[0.0, 0.0], [at, 0.0]]
    for _ in range(touches):
        held = rng.uniform(0.30, 0.95)
        sunk = rng.uniform(0.68, 0.84)
        middle = at + held * rng.uniform(0.35, 0.65)
        speed += [[at + 0.03, sunk], [middle, sunk * rng.uniform(0.88, 1.10)], [at + held, sunk], [at + held + 0.03, 1.0]]
        load += [[at + 0.05, rng.uniform(0.7, 1.0)], [middle, rng.uniform(0.5, 1.0)], [at + held, 0.75], [at + held + 0.05, 0.0]]
        at += held + rng.uniform(0.18, 0.42)
        speed.append([at, 0.99])
        load.append([at, 0.0])
    stop = rng.uniform(0.45, 0.65)
    speed += [[at + 0.03, 0.0], [at + stop, 0.0]]
    load.append([at + stop, 0.0])
    n = samples(at + stop)
    seconds = n / RATE
    pressed = np.clip(line(n, load) * (1.0 + 0.55 * wander(rng, seconds, 9.0, n)), 0.0, 1.4)
    # The hand is never still, and the rotor answers every change of it a little late.
    turning = heavy(line(n, speed) - 0.09 * pressed * (1.0 + wander(rng, seconds, 6.0, n)), 0.085, 0.20)
    turning *= 1.0 + 0.006 * wander(rng, seconds, 11.0, n) + 0.010 * pressed * wander(rng, seconds, 45.0, n)
    phase = 2 * np.pi * np.cumsum(free * turning) / RATE
    # The rotor, and what its bearings make of it: half and a third of the speed, stronger under load.
    out = 0.75 * np.sin(phase) * (0.55 + 0.45 * pressed) + 0.50 * np.sin(phase * 0.5 + 1.0) * (0.35 + 0.9 * pressed)
    out += 0.34 * np.sin(phase / 3.0 + 2.0) * pressed + 0.15 * np.sin(phase * 0.5 + 6.0 * wander(rng, seconds, 40.0, n)) * pressed
    # The tooth: a chatter that has a jaw round it.
    chatter = unit(grains(rng, seconds, 170.0, 0.010, 380.0, 1500.0)) * pressed ** 1.4
    out = (out + 0.42 * chatter) * np.clip(turning, 0.0, 1.0) ** 1.6 * ease(n, 0.10, 0.22)
    return as_event(rng, through(rng, out, 1900.0, 1.4), fade_out=0.10, vary=2.0)


def suction(rng):
    """The little hose in the corner of a mouth, through the same door. It gurgles, catches a cheek, lets go."""
    seconds = rng.uniform(1.8, 3.4)
    n = samples(seconds)
    t = np.arange(n) / RATE
    parts, at = [], 0.10
    wet = 1.0 + 0.7 * wander(rng, seconds, 1.4, n)
    while at < seconds - 0.25:  # water going up it in lumps
        much = float(np.clip(wet[samples(at)], 0.1, 1.7))
        parts.append((bubble(rng, rng.uniform(260.0, 900.0), rng.uniform(0.030, 0.070), rng.uniform(-4.0, 7.0)), at, much * rng.uniform(0.2, 0.9)))
        at += rng.uniform(0.016, 0.075) / (0.4 + 0.6 * much)
    out = np.zeros(n + samples(0.3))
    drops = mix(parts)
    out[:min(len(drops), len(out))] += drops[:len(out)]
    out = out[:n]
    # The air itself sings in the hose. Its pitch wanders with what is in the way.
    way = wander(rng, seconds, 5.0, n)
    pitch = rng.uniform(520.0, 760.0) * (1.0 + 0.38 * way)
    sing = coloured(rng, seconds, pitch, 130.0) + 0.45 * coloured(rng, seconds, pitch * 1.9, 210.0)
    out += 0.30 * sing * np.clip(0.55 + 0.75 * wander(rng, seconds, 6.0, n), 0.0, 1.2) ** 1.5
    for _ in range(int(rng.integers(0, 3))):  # it catches: shut, then a smack
        gone = rng.uniform(0.35, seconds - 0.45)
        held = rng.uniform(0.09, 0.20)
        out *= 1.0 - 0.92 * np.clip(1.0 - np.abs(t - gone - held / 2) / (held / 2 + 0.012), 0.0, 1.0) ** 0.4
        smack = burst(rng, 0.030, 250.0, 1300.0, 0.022)
        at = samples(gone + held)
        out[at:at + len(smack)] += 0.9 * smack[:max(0, n - at)]
    return as_event(rng, through(rng, out * ease(n, 0.14, 0.18), 1300.0), fade_out=0.08, vary=2.0)


def compressor(rng):
    """The clinic's compressor, in the cellar. A knock, the motor takes hold, two pistons beat against
    the pressure and get slower as it grows. It stops with a shudder and lets out a breath."""
    runs = rng.uniform(11.0, 17.0)
    parts = [(modes(rng, 0.30, [(61.0, 0.20, 1.0), (118.0, 0.14, 0.7), (242.0, 0.07, 0.4)], spread=0.05), 0.0, 1.0)]
    when, i, full = 0.06, 0, rng.uniform(20.5, 23.5)
    while when < runs:
        rate = full * float(np.interp(when, [0.0, 0.9, 1.6, runs - 0.01, runs], [0.30, 0.92, 1.0, 0.86, 0.80]))
        beat = modes(rng, 0.10, [(74.0, 0.085, 1.0), (131.0, 0.070, 0.8), (207.0, 0.045, 0.5), (338.0, 0.030, 0.24)], spread=0.025)
        parts.append((beat, when, (1.0 if i % 2 else 0.76) * rng.uniform(0.75, 1.15) * float(np.interp(when, [0.0, 0.5, runs], [1.25, 0.85, 1.05]))))
        if rng.uniform() < 0.10:  # a pipe that is not clamped
            parts.append((modes(rng, 0.09, [(311.0, 0.05, 0.8), (522.0, 0.03, 0.5)], spread=0.05), when + 0.02, rng.uniform(0.2, 0.5)))
        when += rng.uniform(0.985, 1.015) / rate
        i += 1
    for k, gap in enumerate((0.055, 0.135, 0.25)):  # it rocks on its feet
        parts.append((modes(rng, 0.25, [(48.0, 0.18, 1.0), (97.0, 0.12, 0.7), (181.0, 0.06, 0.3)], spread=0.06), when + gap, 0.9 * 0.55 ** k))
    breath_s = rng.uniform(0.45, 0.70)
    breath = noise(rng, breath_s, 220.0, 700.0) * decay(samples(breath_s), breath_s * 0.8, attack=0.03)
    parts.append((breath, when + 0.42, 0.45))
    out = mix(parts, tail=0.3)
    hum = sum(level * np.sin(2 * np.pi * hz * np.arange(len(out)) / RATE + rng.uniform(0, 6.28)) for hz, level in ((100.0, 0.16), (200.0, 0.10), (300.0, 0.05)))
    out += hum * np.interp(np.arange(len(out)) / RATE, [0.0, 0.05, 0.6, when, when + 0.06], [0.0, 2.2, 1.0, 1.0, 0.0])
    drift = 1.0 + 0.22 * wander(rng, len(out) / RATE, 0.8, len(out))
    return as_event(rng, lowpass(out * drift, 420.0, 1.2), fade_out=0.15, vary=1.0)


def card_key(rng):
    """A rubber key on a card machine: a soft dome under it, and a machine that is hollow."""
    pitch = rng.uniform(0.90, 1.12)
    hold = rng.uniform(0.070, 0.125)
    parts = [(burst(rng, 0.008, 350.0, 2600.0, 0.007), 0.0, 0.9),
             (modes(rng, 0.07, [(385.0 * pitch, 0.026, 0.9), (790.0 * pitch, 0.018, 0.7), (1460.0 * pitch, 0.010, 0.4)], spread=0.05), 0.0004, 0.8),
             (burst(rng, 0.014, 110.0, 520.0, 0.012), 0.002, 0.5),
             (burst(rng, 0.006, 500.0, 2800.0, 0.005), hold, 0.26), (modes(rng, 0.04, [(520.0 * pitch, 0.014, 0.6), (1130.0 * pitch, 0.009, 0.4)], spread=0.05), hold + 0.0004, 0.22)]
    return finish(room(rng, mix(parts), wet=0.10, size=0.06), rng.uniform(-10.5, -8.0))


def card_print(rng):
    """The receipt. A small motor pulls the paper a dot at a time: one buzz for each line of print, a
    shorter hop for an empty one, and a long pull at the end so that it can be torn off."""
    parts, at = [], 0.0
    step_hz = rng.uniform(395.0, 440.0)

    def pull(seconds, hz, level):
        nonlocal at
        n = samples(seconds)
        phase = np.cumsum(np.full(n, hz) * (1.0 + 0.02 * wander(rng, seconds, 30.0, n))) / RATE
        ticks = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
        kicks = np.zeros(n)
        kicks[ticks] = rng.uniform(0.75, 1.0, len(ticks)) * np.where(np.arange(len(ticks)) % 2, 1.0, -0.8)
        body = modes(rng, 0.020, [(610.0, 0.012, 0.8), (1240.0, 0.010, 1.0), (2150.0, 0.006, 0.5), (3300.0, 0.004, 0.22)], spread=0.0)
        sound = np.convolve(kicks, body)[:n] * ease(n, 0.006, 0.012)
        slide = grains(rng, seconds, 420.0, 0.006, 900.0, 4200.0)
        parts.append((sound, at, level))
        parts.append((slide, at, 0.10 * level))
        at += seconds

    pull(0.10, step_hz * 0.7, 0.6)
    at += rng.uniform(0.12, 0.22)
    for _ in range(int(rng.integers(9, 15))):
        if rng.uniform() < 0.22:
            pull(rng.uniform(0.022, 0.034), step_hz * 1.45, 0.65)
        else:
            pull(rng.uniform(0.062, 0.092), step_hz * rng.choice([0.94, 1.0, 1.06]), rng.uniform(0.75, 1.0))
        at += rng.uniform(0.022, 0.050) if rng.uniform() < 0.85 else rng.uniform(0.12, 0.26)
    at += 0.05
    pull(rng.uniform(0.24, 0.34), step_hz * 1.5, 0.9)
    parts.append((burst(rng, 0.008, 500.0, 2600.0, 0.006), at + 0.004, 0.5))
    return finish(room(rng, lowpass(mix(parts), 4200.0), wet=0.10, size=0.08), rng.uniform(-11.0, -9.5), fade_out=0.03)


def vinyl_cry(rng, seconds, low, high):
    """Vinyl against vinyl or cloth: it sticks and slips, and the skin of the cushion answers."""
    n = samples(seconds)
    x = np.arange(n) / n
    rate = low + (high - low) * np.sin(np.pi * np.clip(x * rng.uniform(0.7, 1.2), 0.0, 1.0)) ** 1.3
    rate = rate * (1.0 + 0.16 * wander(rng, seconds, 14.0, n))
    phase = np.cumsum(np.clip(rate, 25.0, None)) / RATE
    ticks = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
    pulses = np.zeros(n)
    pulses[ticks] = rng.uniform(0.35, 1.0, len(ticks))
    body = modes(rng, 0.022, [(340.0, 0.016, 0.8), (690.0, 0.013, 1.0), (1180.0, 0.009, 0.6), (2050.0, 0.005, 0.25)], spread=0.10)
    grip = np.clip(0.55 + 0.8 * wander(rng, seconds, 6.0, n), 0.0, 1.3)
    return np.convolve(pulses, body)[:n] * grip * np.sin(np.pi * x) ** 0.7


def cushion(rng, seconds, out_of_it):
    """The air in the foam going out by the seams, or in again: it whistles in more than one hole."""
    n = samples(seconds)
    x = np.arange(n) / n
    push = x ** 0.25 * (1.0 - x) ** 1.5 if out_of_it else x ** 0.9 * (1.0 - x) ** 0.8
    push = push / np.max(push)
    breath = noise(rng, seconds, 220.0, 900.0) * push * np.clip(0.8 + 0.6 * wander(rng, seconds, 9.0, n), 0.1, 1.5)
    for _ in range(2):
        hz = rng.uniform(480.0, 1150.0) * (0.75 + 0.45 * push + 0.05 * wander(rng, seconds, 12.0, n))
        breath += 0.12 * np.sin(2 * np.pi * np.cumsum(hz) / RATE + 2.5 * wander(rng, seconds, 70.0, n)) * push ** 2
    return breath


def vinyl(rng, sitting):
    """Somebody sits down on a vinyl seat, or gets up from it."""
    if sitting:
        air = rng.uniform(0.45, 0.75)
        parts = [(burst(rng, 0.07, 60.0, 420.0, 0.055), 0.0, 1.0), (vinyl_cry(rng, rng.uniform(0.16, 0.30), 60.0, rng.uniform(170.0, 260.0)), 0.015, 0.40),
                 (cushion(rng, air, True), 0.03, 0.62), (vinyl_cry(rng, rng.uniform(0.10, 0.22), 45.0, rng.uniform(110.0, 170.0)), air * rng.uniform(0.55, 0.8), 0.22),
                 (modes(rng, 0.10, [(176.0, 0.05, 0.7), (395.0, 0.03, 0.4), (870.0, 0.018, 0.2)], spread=0.08), 0.02, 0.4)]
    else:
        peel = rng.uniform(0.14, 0.26)
        parts = [(vinyl_cry(rng, peel, 70.0, rng.uniform(200.0, 300.0)), 0.0, 0.55), (cushion(rng, rng.uniform(0.40, 0.65), False), peel * 0.7, 0.50),
                 (modes(rng, 0.10, [(205.0, 0.045, 0.7), (430.0, 0.03, 0.5), (980.0, 0.014, 0.2)], spread=0.08), peel + rng.uniform(0.02, 0.07), 0.5)]
    return finish(room(rng, mix(parts), wet=0.12, size=0.08, dark=2600.0), rng.uniform(-10.5, -8.5), fade_out=0.05)


def vinyl_shift(rng):
    """Somebody who has sat for a while moves a little."""
    parts, at = [], 0.0
    for _ in range(int(rng.integers(1, 4))):
        seconds = rng.uniform(0.12, 0.34)
        parts.append((vinyl_cry(rng, seconds, rng.uniform(40.0, 70.0), rng.uniform(100.0, 230.0)), at, rng.uniform(0.35, 1.0)))
        at += seconds * rng.uniform(0.8, 1.7)
    parts.append((cushion(rng, rng.uniform(0.2, 0.4), True), at * rng.uniform(0.1, 0.5), 0.22))
    return as_event(rng, room(rng, lowpass(mix(parts), 2800.0), wet=0.12, size=0.07), fade_out=0.05, vary=2.5)


def lever(rng, pitch=1.0):
    """A door handle pressed down: the follower turns and the latch goes in."""
    return mix([(grains(rng, 0.07, 260.0, 0.004, 500.0, 2600.0, shape=lambda a: a), 0.0, 0.25),
                (burst(rng, 0.007, 450.0, 3200.0, 0.006), 0.075, 0.8),
                (modes(rng, 0.07, [(520.0 * pitch, 0.030, 0.7), (1190.0 * pitch, 0.020, 0.6), (2240.0 * pitch, 0.010, 0.3)], spread=0.05), 0.0755, 0.7)])


def latch(rng, weight, pitch=1.0):
    """A door meeting its frame, and the latch jumping into the plate."""
    return mix([(burst(rng, 0.07, 55.0, 480.0, 0.050), 0.0, weight),
                (modes(rng, 0.22, [(88.0 * pitch, 0.11, 0.9), (163.0 * pitch, 0.08, 0.7), (327.0 * pitch, 0.045, 0.45), (610.0 * pitch, 0.025, 0.25)], spread=0.05), 0.0008, 0.9 * weight),
                (burst(rng, 0.006, 500.0, 3600.0, 0.005), rng.uniform(0.008, 0.016), 0.45),
                (modes(rng, 0.06, [(690.0, 0.025, 0.6), (1480.0, 0.016, 0.5)], spread=0.06), rng.uniform(0.010, 0.018), 0.4)])


def hinge(rng, seconds, low, high, rising=True):
    """A dry pin in a hinge. Most of the way it says nothing."""
    cry = creak(rng, seconds, low, high, rising)
    return cry * np.clip(0.25 + 1.1 * wander(rng, seconds, 5.0, len(cry)), 0.0, 1.2)


def cupboard(rng, opening):
    """The cleaner's cupboard: painted shut every ten years. ClinicRoom takes 0.75 s for it."""
    if opening:
        gives = rng.uniform(0.10, 0.15)
        parts = [(lever(rng, 0.92), 0.0, 0.55), (burst(rng, 0.030, 200.0, 1900.0, 0.022), gives, 1.0),  # the paint lets go
                 (modes(rng, 0.16, [(119.0, 0.09, 1.0), (236.0, 0.06, 0.7), (498.0, 0.035, 0.4)], spread=0.06), gives + 0.0006, 0.9),
                 (hinge(rng, 0.46, 38.0, rng.uniform(95.0, 135.0)), gives + 0.06, 0.30),
                 (burst(rng, 0.004, 600.0, 3400.0, 0.003), rng.uniform(0.28, 0.32), 0.38)]  # the lamp's contact in the frame
        if rng.uniform() < 0.6:  # the mop leans on something else
            parts.append((modes(rng, 0.12, [(455.0, 0.05, 0.7), (1020.0, 0.035, 0.5), (1720.0, 0.02, 0.25)], spread=0.08), rng.uniform(0.62, 0.78), 0.22))
    else:
        home = rng.uniform(0.66, 0.72)
        parts = [(hinge(rng, 0.42, 40.0, rng.uniform(85.0, 120.0), rising=False), 0.08, 0.28), (burst(rng, 0.004, 600.0, 3400.0, 0.003), home - rng.uniform(0.09, 0.13), 0.30),
                 (latch(rng, 1.0, 1.12), home, 1.0), (burst(rng, 0.025, 160.0, 1100.0, 0.020), home + rng.uniform(0.045, 0.07), 0.30)]
    return finish(room(rng, mix(parts), wet=0.18, size=0.10, dark=2600.0), rng.uniform(-9.5, -8.0), fade_out=0.05)


def clinic_door(rng, opening):
    """The door to the treatment room, heavier, oiled, with a strip of felt. 0.95 s in ClinicRoom."""
    if opening:
        parts = [(lever(rng), 0.0, 0.8), (burst(rng, 0.04, 90.0, 700.0, 0.032), rng.uniform(0.11, 0.14), 0.7), (hinge(rng, 0.5, 30.0, 70.0), 0.30, 0.10)]
    else:
        home = rng.uniform(0.84, 0.92)
        brush = grains(rng, 0.16, 500.0, 0.008, 250.0, 1800.0, shape=lambda a: a)
        parts = [(lever(rng), 0.0, 0.25), (brush, home - 0.15, 0.22), (latch(rng, 1.0, 0.90), home, 1.0)]
    return finish(room(rng, mix(parts), wet=0.20, size=0.13, dark=2400.0), rng.uniform(-10.5, -9.0), fade_out=0.05)


# ---------------------------------------------------------------------------
# The premises

def shop_bell(rng):
    """Gittan's shop door, on her side of the wall. A brass bell on a steel spring: the door knocks it, it
    swings, and hits itself slower and softer until it only trembles. Then the door falls shut."""
    pitch = rng.uniform(0.995, 1.005)  # it is the same bell every time
    partials = [(1046.0, 0.95, 0.8), (1580.0, 0.70, 1.0), (2437.0, 0.45, 0.6), (3390.0, 0.25, 0.3)]
    parts, at = [], 0.0
    swing, power = rng.uniform(0.085, 0.125), 1.0
    for i in range(int(rng.integers(6, 13))):
        if i > 1 and rng.uniform() < 0.16:  # the clapper misses
            at += swing
            continue
        hit = modes(rng, 1.0, [(hz * pitch, fall * rng.uniform(0.85, 1.1), level * rng.uniform(0.45, 1.0)) for hz, fall, level in partials], spread=0.0015)
        parts.append((hit * decay(len(hit), 1.4), at, power * rng.uniform(0.6, 1.0)))
        at += swing * rng.uniform(0.75, 1.3)
        swing *= rng.uniform(1.00, 1.09)
        power *= rng.uniform(0.70, 0.90)
    shut = rng.uniform(1.5, 2.6)
    parts.append((latch(rng, 1.0, 0.85), shut, 1.5))
    parts.append((modes(rng, 0.8, [(hz * pitch, fall, level) for hz, fall, level in partials], spread=0.0015), shut + 0.02, rng.uniform(0.05, 0.14)))
    return as_event(rng, through(rng, mix(parts), 1500.0, 1.0, wet=0.22, size=0.22), fade_out=0.15, vary=1.5)


def pane_shiver(rng, seconds, pitch=1.0):
    """A big pane in dry putty: it buzzes against its beads for a moment, and rings a little."""
    parts = [(modes(rng, seconds, [(147.0 * pitch, seconds, 0.8), (311.0 * pitch, seconds * 0.8, 0.7), (548.0 * pitch, seconds * 0.6, 0.5), (1270.0 * pitch, seconds * 0.35, 0.28)], spread=0.03), 0.0, 0.7)]
    at, gap, power = 0.004, 0.009, 1.0
    while at < seconds * 0.75:
        parts.append((burst(rng, 0.004, 700.0, 3600.0, 0.003), at, 0.30 * power * rng.uniform(0.5, 1.0)))
        at += gap * rng.uniform(0.8, 1.25)
        gap *= 1.10
        power *= 0.84
    return mix(parts)


def glass_door(rng, opening):
    """The door to the street: a heavy pane in a teak frame, and a brass handle that has been polished by hands."""
    if opening:
        parts = [(lever(rng, 0.85), 0.0, 0.75), (burst(rng, 0.045, 80.0, 800.0, 0.035), 0.12, 0.8), (pane_shiver(rng, rng.uniform(0.16, 0.26), rng.uniform(0.95, 1.05)), 0.125, 0.55),
                 (hinge(rng, 0.45, 28.0, rng.uniform(60.0, 85.0)), 0.28, 0.16)]
    else:
        home = rng.uniform(0.50, 0.62)
        parts = [(hinge(rng, 0.35, 30.0, 70.0, rising=False), 0.06, 0.12), (latch(rng, 1.0, 0.80), home, 1.0), (pane_shiver(rng, rng.uniform(0.26, 0.40), rng.uniform(0.95, 1.05)), home + 0.004, 0.70)]
    return finish(room(rng, mix(parts), wet=0.20, size=0.15, dark=2600.0), rng.uniform(-9.5, -8.0), fade_out=0.05)


def pane_car(rng, road):
    """A car across the little square, seven or eight metres off, through one pane. Made as the ones the
    garage hears, but nearer: it is there and gone sooner, more of the tyres get through, and one in
    two makes the pane answer."""
    speed = rng.uniform(6.0, 9.0)
    seconds = rng.uniform(8.0, 10.5)
    n = samples(seconds)
    t = np.arange(n) / RATE
    centre = seconds * rng.uniform(0.44, 0.56)
    near = 1.0 / np.sqrt(1.0 + ((t - centre) * speed / rng.uniform(7.0, 9.5)) ** 2)
    bands = {
        "snow": ((70, 170, 0.9, 1.6), (150, 360, 0.8, 2.2), (320, 700, 0.30, 3.0)),
        "wet": ((70, 170, 0.6, 1.6), (180, 520, 0.8, 2.1), (480, 1300, 0.70, 2.8), (1200, 2300, 0.26, 4.0)),
        "dry": ((70, 180, 0.8, 1.6), (170, 460, 0.9, 2.1), (430, 1000, 0.45, 3.2)),
    }[road]
    out = np.zeros(n)
    for low, high, level, power in bands:
        out += level * unit(noise(rng, seconds, low, high, order=1.5)) * near ** power * (1.0 + 0.16 * wander(rng, seconds, 5.0, n))
    if road == "snow":
        out += 0.36 * unit(grains(rng, seconds, 230.0, 0.013, 280.0, 1200.0)) * near ** 3.2
    revs = rng.uniform(38.0, 58.0) * (1.0 - 0.04 * np.tanh((t - centre) * 0.9)) * (1.0 + 0.03 * wander(rng, seconds, 0.6, n))
    phase = 2 * np.pi * np.cumsum(revs) / RATE
    engine = sum(level * np.sin(k * phase + rng.uniform(0, 6.28)) for k, level in ((1, 0.8), (1.5, 0.25), (2, 0.65), (3, 0.32), (4, 0.18), (6, 0.08)))
    out += 0.70 * unit(engine) * near ** 1.7
    if rng.uniform() < 0.5:
        shiver = pane_shiver(rng, 0.5, 0.8) * 0.8
        at = samples(centre + rng.uniform(-0.4, 0.4))
        out[at:at + len(shiver)] += shiver[:n - at]
    out = lowpass(out, 1000.0 if road != "wet" else 1500.0, order=1.0)
    return as_event(rng, out * ease(n, 2.0, 2.2), fade_out=0.3)


def pane_steps(rng, ground):
    """Somebody walks past on the pavement outside the window, six or seven steps of it."""
    count = int(rng.integers(6, 11))
    beat = rng.uniform(0.48, 0.62)
    pitch = rng.uniform(0.85, 1.2)
    parts, at = [], 0.05
    for i in range(count):
        near = np.exp(-0.5 * ((i - (count - 1) * 0.5) / (count * 0.27)) ** 2)
        if ground == "snow":  # it packs and creaks: one long crunch for each foot
            crunch = grains(rng, rng.uniform(0.17, 0.25), 420.0, 0.009, 320.0, 2300.0, shape=lambda a: np.sin(np.pi * min(1.0, a * 1.3)) ** 0.7)
            foot = mix([(burst(rng, 0.05, 70.0, 330.0, 0.040), 0.0, 0.7), (crunch, 0.004, 0.85), (creak(rng, 0.11, 70.0, 190.0 * pitch, True), 0.05, 0.16)])
        else:
            foot = mix([(burst(rng, 0.035, 80.0 * pitch, 520.0 * pitch, 0.028), 0.0, 1.0), (burst(rng, 0.005, 700.0, 3000.0, 0.004), 0.0, 0.35),
                        (grains(rng, 0.12, 500.0, 0.005, 700.0, 3200.0, shape=lambda a: 1.0 - 0.7 * a), 0.01, 0.30), (burst(rng, 0.022, 110.0, 850.0, 0.018), rng.uniform(0.10, 0.13), 0.40)])
        parts.append((foot, at, near * rng.uniform(0.75, 1.0) * (1.0 if i % 2 else 0.86)))
        at += beat * rng.uniform(0.94, 1.06)
    return as_event(rng, through(rng, mix(parts), 1500.0, 1.0, wet=0.12, size=0.10), fade_out=0.08, vary=2.0)


def paper_tear(rng):
    """Brown paper off a shop window: the tape gives at a corner, a long uneven rip with a new grip in the
    middle, and the whole sheet comes down in the arms."""
    parts, at = [], 0.0
    for _ in range(int(rng.integers(2, 4))):  # tape
        seconds = rng.uniform(0.10, 0.20)
        parts.append((grains(rng, seconds, 330.0, 0.003, 700.0, 5200.0, shape=lambda a: 0.3 + 0.7 * a), at, rng.uniform(0.45, 0.8)))
        at += seconds + rng.uniform(0.03, 0.12)
    for grip in range(int(rng.integers(2, 4))):
        seconds = rng.uniform(0.40, 0.85)
        n = samples(seconds)
        x = np.arange(n) / n
        pull = np.clip(0.55 + 0.75 * wander(rng, seconds, 9.0, n), 0.05, 1.4) * np.sin(np.pi * x) ** 0.45
        # Fibres, a few hundred a second, faster where the hand is faster. Low ones are the sheet itself.
        rate = 420.0 * pull * (0.6 + 0.9 * x)
        ticks = np.nonzero(rng.uniform(size=n) < rate / RATE)[0]
        kicks = np.zeros(n)
        kicks[ticks] = rng.uniform(0.15, 1.0, len(ticks)) ** 2 * rng.choice([-1.0, 1.0], len(ticks))
        colour = rng.uniform(0.85, 1.2)
        snap = modes(rng, 0.012, [(760.0 * colour, 0.009, 0.8), (1650.0 * colour, 0.006, 0.9), (2900.0 * colour, 0.004, 0.6), (4700.0 * colour, 0.003, 0.3)], spread=0.03)
        rip = np.convolve(kicks, snap)[:n] * (0.5 + 0.5 * pull)
        flap = noise(rng, seconds, 130.0, 620.0) * pull ** 2
        parts += [(rip, at, 0.62), (flap, at, 0.38)]
        at += seconds + rng.uniform(0.05, 0.22)
    for _ in range(int(rng.integers(5, 9))):  # gathered up: stiff paper folding, one crack at a time
        fold = mix([(burst(rng, 0.030, 180.0, 1300.0, 0.022), 0.0, 0.8), (grains(rng, rng.uniform(0.05, 0.12), 380.0, 0.004, 900.0, 5000.0, shape=lambda a: 1.0 - a), 0.0, 0.55)])
        parts.append((fold, at, rng.uniform(0.25, 0.85)))
        at += rng.uniform(0.05, 0.16)
    parts.append((burst(rng, 0.09, 70.0, 520.0, 0.07), at + 0.06, 0.7))
    return finish(room(rng, mix(parts), wet=0.14, size=0.14, dark=2800.0), rng.uniform(-9.0, -7.5), fade_out=0.05)


# ---------------------------------------------------------------------------
# Between two places. The car itself is in make_car_sounds.py

def pen_ring(rng):
    """A ballpoint round one line of print, on paper that lies on a bench: the ball sets down, scratches along, slows
    where the loop turns at each end, and is lifted."""
    seconds = rng.uniform(0.36, 0.47)
    n = samples(seconds)
    x = np.arange(n) / n
    speed = np.clip(0.25 + 0.75 * np.abs(np.sin(np.pi * (2.0 * x ** 0.9 + rng.uniform(-0.05, 0.05)))) + 0.2 * wander(rng, seconds, 14.0, n), 0.08, 1.3)
    ticks = np.nonzero(rng.uniform(size=n) < 900.0 * speed / RATE)[0]
    kicks = np.zeros(n)
    kicks[ticks] = rng.uniform(0.2, 1.0, len(ticks)) ** 2 * rng.choice([-1.0, 1.0], len(ticks))
    colour = rng.uniform(0.9, 1.15)
    fibre = modes(rng, 0.008, [(980.0 * colour, 0.005, 0.8), (2150.0 * colour, 0.004, 0.8), (3900.0 * colour, 0.0025, 0.5)], spread=0.04)
    scratch = np.convolve(kicks, fibre)[:n] * speed * np.sin(np.pi * np.clip(x, 0.02, 0.98)) ** 0.3
    down = mix([(burst(rng, 0.006, 700.0, 4200.0, 0.004), 0.0, 0.8), (modes(rng, 0.05, [(210.0 * colour, 0.018, 0.8), (480.0 * colour, 0.012, 0.4)]), 0.0003, 0.6)])
    out = mix([(down, 0.0, 0.55), (scratch, 0.012, 0.8), (burst(rng, 0.004, 1200.0, 5000.0, 0.003), seconds + 0.01, 0.2)])
    return finish(room(rng, out, wet=0.07), rng.uniform(-17.0, -14.5), fade_out=0.03)


def car_door(rng):
    """The door of an old estate car pulled shut from the driver's seat."""
    pitch = rng.uniform(0.95, 1.06)
    weather = grains(rng, 0.12, 380.0, 0.007, 250.0, 1500.0, shape=lambda a: a)  # the rubber round it
    shut = mix([(burst(rng, 0.10, 45.0, 380.0, 0.080), 0.0, 1.0), (modes(rng, 0.30, [(66.0 * pitch, 0.16, 1.0), (121.0 * pitch, 0.12, 0.8), (228.0 * pitch, 0.07, 0.5), (505.0 * pitch, 0.04, 0.3)], spread=0.04), 0.001, 0.95),
                (burst(rng, 0.008, 400.0, 2800.0, 0.007), rng.uniform(0.010, 0.016), 0.50), (modes(rng, 0.09, [(372.0, 0.045, 0.5), (860.0, 0.026, 0.35)], spread=0.05), rng.uniform(0.030, 0.042), 0.4)])
    parts = [(hinge(rng, 0.22, 35.0, 70.0), 0.0, 0.10), (weather, 0.13, 0.20), (shut, 0.25, 1.0)]
    return finish(room(rng, mix(parts), wet=0.10, size=0.06, dark=1600.0), rng.uniform(-8.0, -6.5), fade_out=0.05)


# ---------------------------------------------------------------------------
# The people. As with Jocke and Micke: one short sound for each syllable, no words, and nobody
# else's. What tells them apart is pitch, length, and what the pitch does on the way.

def syllable(rng, seconds, pitch, formants, tilt=0.9, breath=0.015, attack=0.008, hold=0.45, shake=0.10):
    """pitch is a line of Hz as long as the syllable."""
    n = len(pitch)
    t = np.arange(n) / RATE
    phase = 2.0 * np.pi * np.cumsum(pitch) / RATE
    buzz = np.zeros(n)
    for harmonic in range(1, 48):
        if harmonic * np.max(pitch) > 7000.0:
            break
        buzz += np.sin(harmonic * phase + rng.uniform(0.0, 0.4)) / harmonic ** tilt
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    shape = np.zeros(len(freqs))
    for centre, width, level in formants:
        shape += level * np.exp(-0.5 * ((freqs - centre * rng.uniform(1.0 - shake, 1.0 + shake)) / width) ** 2)
    out = np.fft.irfft(np.fft.rfft(buzz) * (shape + 0.02), n)
    out += noise(rng, n / RATE, 1500.0, 4500.0)[:n] * breath * np.max(np.abs(out))
    # The mouth shuts: a syllable that is cut off while it still sounds ends in a click.
    shuts = np.clip((n / RATE - t) / 0.012, 0.0, 1.0)
    return out * np.minimum(t / attack, 1.0) * np.exp(-t / (seconds * hold)) * (0.5 - 0.5 * np.cos(np.pi * shuts))


def spoken(rng, out, fade_out=0.015):
    done = finish(room(rng, out, wet=0.08, size=0.04), -14.0, fade_out=fade_out)
    return as_loud(rng, done, LOW_LOUDNESS)


def as_loud(rng, done, wanted):
    return done * 10.0 ** ((wanted + rng.uniform(-0.9, 0.9) - loudness(done)) / 20.0)


def eva_says(rng, take):
    """Eva: in the middle, and quick. She asks and answers herself, so every other one goes up."""
    seconds = rng.uniform(0.046, 0.060)
    x = np.linspace(0.0, 1.0, samples(seconds))
    asks = take % 2 == 1
    bend = (0.90 + 0.34 * x ** 1.3) if asks else (1.10 - 0.24 * x)
    return syllable(rng, seconds, 262.0 * rng.uniform(0.95, 1.05) * bend, [(690.0, 170.0, 0.9), (1850.0, 300.0, 1.0), (2950.0, 380.0, 0.40)], tilt=0.85, attack=0.005, hold=0.55)


def voice_eva(rng, take):
    return spoken(rng, eva_says(rng, take))


def voice_birgitta(rng, take):
    """Birgitta: low, round and even. She has told things in order since 1984 and does not hurry now."""
    seconds = rng.uniform(0.104, 0.124)
    x = np.linspace(0.0, 1.0, samples(seconds))
    return spoken(rng, syllable(rng, seconds, 164.0 * rng.uniform(0.975, 1.025) * (1.01 - 0.03 * x), [(470.0, 130.0, 1.0), (980.0, 190.0, 0.75), (2250.0, 300.0, 0.16)],
                                tilt=1.05, breath=0.008, attack=0.018, hold=0.62, shake=0.07), fade_out=0.025)


def voice_zeb(rng, take):
    """Zeb is sixteen. It starts in one voice and ends in the other, and he never knows which way."""
    seconds = rng.uniform(0.078, 0.098)
    x = np.linspace(0.0, 1.0, samples(seconds))
    low, high = 136.0 * rng.uniform(0.96, 1.05), 318.0 * rng.uniform(0.92, 1.08)
    breaks = 1.0 / (1.0 + np.exp(-(x - rng.uniform(0.38, 0.50)) / 0.022))
    pitch = low + (high - low) * (breaks if take % 7 in (1, 2, 4, 6) else 1.0 - breaks)
    return spoken(rng, syllable(rng, seconds, pitch, [(540.0, 150.0, 1.0), (1380.0, 240.0, 0.75), (2500.0, 360.0, 0.30)], tilt=0.9, breath=0.03, hold=1.0))


def voice_gittan(rng, take):
    """Gittan: high and dry, like a note on a shop door. Cut off as soon as it is said."""
    seconds = rng.uniform(0.050, 0.064)
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    out = syllable(rng, seconds, 452.0 * rng.uniform(0.96, 1.04) * (1.03 - 0.07 * x), [(930.0, 200.0, 1.0), (2250.0, 330.0, 0.85), (3500.0, 380.0, 0.30)], tilt=1.0, breath=0.05, attack=0.003, hold=0.40)
    rasp = 1.0 + 0.55 * np.sin(2.0 * np.pi * rng.uniform(88.0, 108.0) * np.arange(n) / RATE + rng.uniform(0.0, 6.0))
    return spoken(rng, lowpass(out * rasp, 4500.0), fade_out=0.010)


def on_the_phone(rng, sig):
    """The same syllable at the other end of a call, as voice_phone is for Micke."""
    return as_loud(rng, finish(phone_line(rng, sig), -12.0, fade_out=0.012), HIGH_LOUDNESS + 1.0)


def voice_eva_phone(rng, take):
    return on_the_phone(rng, voice_eva(np.random.default_rng([SEED, SEED_OF["voice_eva"], take]), take))


def voice_stellan_phone(rng, take):
    """Stellan at Corvane, who is only ever heard on a telephone. Level and in no hurry, with a small lift at the end of
    every third one, where he turns the page. Now and then there is a sandwich in the way."""
    seconds = rng.uniform(0.086, 0.104)
    x = np.linspace(0.0, 1.0, samples(seconds))
    bend = 0.94 + 0.17 * x ** 2 if take % 3 == 0 else 1.03 - 0.05 * x
    chews = take % 7 == 5
    formants = [(430.0, 110.0, 1.0), (1020.0, 170.0, 0.55), (2300.0, 280.0, 0.12)] if chews else [(610.0, 150.0, 1.0), (1560.0, 230.0, 0.80), (2450.0, 340.0, 0.35)]
    return on_the_phone(rng, spoken(rng, syllable(rng, seconds, 134.0 * rng.uniform(0.975, 1.025) * bend, formants, tilt=0.95, breath=0.02, attack=0.013, hold=0.60, shake=0.06)))


def voice_jocke_phone(rng, take):
    index = 1 + [name for name, _takes, _maker in base.SOUNDS].index("voice_low")
    return on_the_phone(rng, base.voice_low(np.random.default_rng([SEED, index, take])))


# ---------------------------------------------------------------------------
# (name, seed, takes, maker). A maker with a second argument is told which take it is.

LOOPS = [("aquarium_pump", 301, aquarium_pump)]
ROOM = [  # heard through something, or small: 22 kHz, and as loud as the garage's own events
    ("aquarium_bubbles", 311, 11, aquarium_bubbles),
    ("tooth_drill", 312, 8, drill),
    ("suction", 313, 6, suction),
    ("compressor", 314, 4, compressor),
    ("vinyl_shift", 315, 8, vinyl_shift),
    ("shop_bell", 316, 6, shop_bell),
    ("pane_car_snow", 317, 4, lambda rng: pane_car(rng, "snow")),
    ("pane_car_wet", 318, 4, lambda rng: pane_car(rng, "wet")),
    ("pane_car_dry", 319, 4, lambda rng: pane_car(rng, "dry")),
    ("pane_steps_snow", 320, 5, lambda rng: pane_steps(rng, "snow")),
    ("pane_steps_dry", 321, 5, lambda rng: pane_steps(rng, "dry")),
]
HANDS = [  # what somebody does
    ("card_key", 331, 8, card_key),
    ("card_print", 332, 5, card_print),
    ("vinyl_sit", 333, 4, lambda rng: vinyl(rng, True)),
    ("vinyl_stand", 334, 4, lambda rng: vinyl(rng, False)),
    ("cupboard_open", 335, 4, lambda rng: cupboard(rng, True)),
    ("cupboard_shut", 336, 4, lambda rng: cupboard(rng, False)),
    ("clinic_door_open", 337, 4, lambda rng: clinic_door(rng, True)),
    ("clinic_door_shut", 338, 4, lambda rng: clinic_door(rng, False)),
    ("glass_door_open", 339, 4, lambda rng: glass_door(rng, True)),
    ("glass_door_shut", 340, 4, lambda rng: glass_door(rng, False)),
    ("paper_tear", 341, 4, paper_tear),
    ("car_door", 342, 4, car_door),
    ("pen_ring", 344, 6, pen_ring),
]
VOICES = [
    ("voice_eva", 351, 7, voice_eva),
    ("voice_birgitta", 352, 7, voice_birgitta),
    ("voice_zeb", 353, 7, voice_zeb),
    ("voice_gittan", 354, 7, voice_gittan),
    ("voice_eva_phone", 355, 7, voice_eva_phone),
    ("voice_jocke_phone", 356, 7, voice_jocke_phone),
    ("voice_stellan_phone", 357, 7, voice_stellan_phone),
]
SEED_OF = {name: seed for name, seed, _takes, _maker in ROOM + HANDS + VOICES}


def build(only=None):
    written = []
    for name, seed, maker in LOOPS:
        if only in (None, name):
            sig = write_half(name, maker(np.random.default_rng([SEED, seed, 0])), loop=True)
            if abs(sig[0] - sig[-1]) > np.percentile(np.abs(np.diff(sig)), 99.9):
                print("%s CLICKS where it goes round" % name)
            written.append(name)
    for kind in (ROOM, HANDS, VOICES):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                rng = np.random.default_rng([SEED, seed, take])
                sig = maker(rng, take) if kind is VOICES else maker(rng)
                (write_half if kind is ROOM else base.write)("%s_%d" % (name, take), sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("PLACE_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table([name for name in names if name not in [loop[0] for loop in LOOPS]]) else 0)
