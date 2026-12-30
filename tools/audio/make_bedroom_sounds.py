"""Synthesise the sounds of the night the phone wakes the owner into assets/sounds/.

Run from the project root:
    python tools/audio/make_bedroom_sounds.py                  write every file
    python tools/audio/make_bedroom_sounds.py --verify         also print levels, and check ends and seam
    python tools/audio/make_bedroom_sounds.py --only bed_buzz  write one sound and leave the rest

A small bedroom with a wooden floor, a slatted bed and a wooden bedside table, close to the ear.
Nothing is sampled. What moves is worked out as something that moves: the phone is a stiff body
with a lopsided motor in one end that hops on a table top, cloth is thousands of threads that let
go one by one, wood creaks when a joint sticks and slips.

bed_ring is the tune of phone_ring without the motor, which is in bed_buzz, so that the two can be
laid over each other. bed_house goes round (see LOOPS in make_sounds.py about loop_end).
"""
import os
import sys
import wave

import numpy as np

from make_room_sounds import unit, wander, weighted_rms, write_half
from make_sounds import OUT, RATE, RING_STEP, RING_TUNE, SEED, band_gain, burst, decay, finish, loudness, mix, modes, noise, samples, write


# ---------------------------------------------------------------------------
# Building blocks

def convolve(sig, tail):
    size = len(sig) + len(tail) - 1
    fast = 2 ** int(np.ceil(np.log2(size)))
    return np.fft.irfft(np.fft.rfft(sig, fast) * np.fft.rfft(tail, fast), fast)[:size]


def bedroom(rng, sig, wet=0.10):
    """A bed, a carpet's worth of clothes, curtains: a few dull reflections and hardly a tail.
    wet is what comes back, as a share of the sound itself."""
    n = samples(0.26)
    back = noise(rng, 0.26, 160.0, 1900.0) * decay(n, 0.24, attack=0.010) * 0.12
    for at in (0.0031, 0.0067, 0.0104, 0.0172):  # table or floor, wall, ceiling, the other wall
        start = samples(at * rng.uniform(0.9, 1.1))
        hit = burst(rng, 0.0025, 200.0, 2600.0, 0.002)
        back[start:start + len(hit)] += hit * rng.uniform(0.5, 1.0) * 0.003 / at
    heard = convolve(sig, back)
    heard *= wet * np.sqrt(np.sum(sig ** 2) / (np.sum(heard ** 2) + 1e-18))
    heard[:len(sig)] += sig
    return heard


def at_loudness(sig, level, fade_out=0.03):
    """Nothing under 45 Hz: a small speaker cannot say it, and it only takes room from the rest."""
    size = len(sig) + samples(0.1)
    sig = np.fft.irfft(np.fft.rfft(sig, size) * band_gain(np.fft.rfftfreq(size, 1.0 / RATE), 45.0, None), size)[:len(sig)]
    done = finish(sig, -12.0, fade_out=fade_out)
    done *= 10.0 ** ((level - loudness(done)) / 20.0)
    peak = np.max(np.abs(done))
    return done if peak < 0.7 else done * 0.7 / peak


def strokes(rng, seconds, pushes):
    """How fast a hand or a body moves. pushes: (middle, rise, fall, speed), all but speed in seconds."""
    n = samples(seconds)
    t = np.arange(n) / RATE
    speed = np.zeros(n)
    for middle, rise, fall, much in pushes:
        speed += much * np.exp(-0.5 * ((t - middle) / np.where(t < middle, rise, fall)) ** 2)
    speed *= np.clip(1.0 + 0.45 * wander(rng, seconds, 7.0, n) + 0.40 * wander(rng, seconds, 28.0, n), 0.05, None)
    return speed * np.minimum(1.0, np.minimum(t, t[::-1]) / 0.03)


OCTAVES = (180.0, 320.0, 570.0, 1000.0, 1800.0, 3200.0, 5700.0)


def cloth(rng, speed, centre=900.0, rate=1500.0, width=0.9, weight=0.5):
    """Cloth that slides over cloth or skin. Threads catch and let go, each with a little snap of its
    own; a few are much louder than the rest, and faster is brighter. That is what tells it from
    a hiss. weight is the soft air and stuffing under it."""
    n = len(speed)
    seconds = n / RATE
    banks = [unit(noise(rng, seconds + 0.1, f / 1.35, f * 1.35, order=2.0)) for f in OCTAVES]
    out = np.zeros(n + samples(0.1))
    chance = np.cumsum(speed)
    top = np.max(speed)
    count = int(rate * chance[-1] / RATE)
    for at in np.searchsorted(chance, rng.uniform(0.0, chance[-1], count)):
        fast = speed[min(at, n - 1)] / top
        hz = centre * 2.0 ** (rng.normal(0.0, width) + 1.1 * (fast - 0.6))
        bank = banks[int(np.argmin(np.abs(np.log(np.array(OCTAVES) / hz))))]
        length = samples(min(0.030, rng.uniform(2.5, 9.0) / hz + 0.0012))
        shape = np.exp(-4.0 * np.arange(length) / length) * np.minimum(np.arange(length) / samples(0.0004), 1.0)
        shape[-20:] *= np.linspace(1.0, 0.0, 20)
        start = int(rng.integers(0, len(bank) - length))
        much = min((1.0 - rng.uniform()) ** -0.55, 9.0) * (0.3 + 0.7 * fast) * (centre / hz) ** 0.35
        out[at:at + length] += bank[start:start + length] * shape * much
    out = unit(out[:n])
    air = unit(noise(rng, seconds, 70.0, 330.0, order=1.5) * speed ** 1.5)
    return (out + weight * air) * 0.2


def creaking(rng, seconds, slow, fast, pitch=1.0, dull=2600.0):
    """A joint of wood under a load that shifts: it sticks, slips, and sticks again. The slips come
    closer as the load moves, never evenly, and some fail to come at all."""
    n = samples(seconds)
    out = np.zeros(n)
    bend = rng.uniform(0.3, 0.7)
    at = rng.uniform(0.0, 0.01)
    while at < seconds - 0.002:
        x = at / seconds
        lean = np.exp(-0.5 * ((x - bend) / 0.28) ** 2)
        if rng.uniform() > 0.10:
            out[int(at * RATE)] += lean ** 1.3 * rng.uniform(0.35, 1.0)
        at += rng.normal(1.0, 0.13) / (slow + (fast - slow) * lean) + 1e-4
    partials = [(f * pitch * rng.uniform(0.92, 1.08), fall * rng.uniform(0.7, 1.4), level * rng.uniform(0.5, 1.0))
                for f, fall, level in ((212, 0.060, 0.8), (347, 0.045, 1.0), (561, 0.034, 0.9), (838, 0.024, 0.7), (1270, 0.016, 0.5), (1910, 0.010, 0.3), (2870, 0.006, 0.18))]
    snap = np.fft.irfft(np.fft.rfft(modes(rng, 0.09, partials)) * band_gain(np.fft.rfftfreq(samples(0.09), 1.0 / RATE), 150.0, dull), samples(0.09))
    grit = noise(rng, seconds, 500.0, 2400.0)[:n] * np.convolve(out, np.hanning(samples(0.004)), "same") * 0.10
    return convolve(out, snap)[:n] / 1.5 + grit


def heel_and_sole(rng, power):
    """A bare foot put down on floorboards: soft, so nothing clicks. The boards answer low."""
    soft = noise(rng, 0.11, 55.0, 300.0) * decay(samples(0.11), 0.085, attack=0.006)
    skin = noise(rng, 0.05, 350.0, 1700.0) * decay(samples(0.05), 0.035, attack=0.003)
    boards = modes(rng, 0.28, [(88.0, 0.20, 1.0), (131.0, 0.15, 0.8), (204.0, 0.10, 0.5), (318.0, 0.06, 0.25), (505.0, 0.035, 0.12)], spread=0.07)
    boards = np.convolve(boards, np.hanning(samples(0.004)), "full") / samples(0.002)
    roll = rng.uniform(0.045, 0.080)
    return mix([(soft, 0.0, 0.8 * power), (boards, 0.001, 0.38 * power), (skin, 0.002, 0.16 * power),
                (soft, roll, 0.34 * power), (skin, roll + 0.004, 0.13 * power)])


# ---------------------------------------------------------------------------
# The phone

TABLE = ((148, 0.075, 0.55), (233, 0.070, 1.0), (341, 0.055, 0.9), (487, 0.045, 0.7), (702, 0.030, 0.6), (1015, 0.020, 0.45), (1490, 0.013, 0.35), (2230, 0.008, 0.22))
SHELL = ((1240, 0.012, 0.35), (1930, 0.010, 0.5), (2840, 0.008, 0.55), (4150, 0.006, 0.35), (5900, 0.004, 0.15))


def answer(rng, partials, seconds, force, spread=0.02):
    """What a body made of these resonances gives back when it is pushed with this force."""
    n = samples(seconds)
    t = np.arange(n) / RATE
    ring = sum(level * np.sin(2 * np.pi * f * rng.uniform(1.0 - spread, 1.0 + spread) * t) * np.exp(-6.908 * t / fall) for f, fall, level in partials)
    return convolve(force, ring)


PULL = (0.61, 0.70)  # of its weight. Over 0.8 it only tumbles, and the pitch of the motor is gone


def bed_buzz(rng):
    """The motor pulls the phone up and down 160 times a second with most of its own weight. The end where the
    motor sits lifts and lands, never quite the same way twice, and it walks. The table is what is heard."""
    on = rng.uniform(0.90, 1.00)
    n = samples(on + 0.22)
    t = np.arange(n) / RATE
    # The motor needs a moment to get going and runs out when the current goes.
    speed = np.where(t < on, 1.0 - np.exp(-t / 0.045), (1.0 - np.exp(-on / 0.045)) * np.exp(-np.maximum(t - on, 0.0) / 0.055))
    speed *= 1.0 + 0.022 * wander(rng, 1.0, 9.0, n)
    phase = 2 * np.pi * np.cumsum(rng.uniform(157.0, 168.0) * speed) / RATE + rng.uniform(0, 6.28)
    mass, half = 0.088, 0.050
    inertia = mass * half ** 2 / 3.0
    pull = mass * 9.81 * rng.uniform(*PULL) * speed ** 2
    up, along = pull * np.cos(phase), pull * np.sin(phase)
    arm = rng.uniform(0.022, 0.032)
    # The table top is not flat: as the phone creeps the feet meet it higher or lower.
    ground = 1.5e-5 * wander(rng, 1.0, 14.0, n), 1.5e-5 * wander(rng, 1.0, 14.0, n)
    z, tilt, vz, vt = 0.0, 0.0, 0.0, 0.0
    step = 1.0 / RATE
    load = np.zeros((2, n))
    for i in range(n):
        push = [0.0, 0.0]
        for side, sign in ((0, 1.0), (1, -1.0)):
            deep = ground[side][i] - (z + sign * half * tilt)
            if deep > 0.0:
                push[side] = max(0.0, 3.2e5 * deep - 16.0 * (vz + sign * half * vt))
        vz += step * ((up[i] + push[0] + push[1]) / mass - 9.81)
        vt += step * ((half * (push[0] - push[1]) + arm * up[i]) / inertia)
        z += step * vz
        tilt += step * vt
        load[0, i], load[1, i] = push
    force = load[0] + 0.8 * load[1]
    force = force - mass * 9.81
    force[:samples(0.004)] *= np.linspace(0.0, 1.0, samples(0.004))
    knock = np.diff(force, prepend=force[0])
    wood = answer(rng, TABLE, 0.10, force)[:n]
    wood = np.fft.irfft(np.fft.rfft(wood) * band_gain(np.fft.rfftfreq(n, 1.0 / RATE), 260.0, None, 1.0), n)  # a small table top is poor at the deep part
    shell = answer(rng, SHELL, 0.02, knock)[:n]
    # It slides whenever it weighs less than the motor pulls sideways.
    slip = np.clip(np.abs(along) - 0.45 * (load[0] + load[1]), 0.0, None)
    slip = np.convolve(slip, np.hanning(40) / 20.0, "same") * np.clip(0.5 + wander(rng, 1.0, 6.0, n), 0.0, None)
    creep = unit(noise(rng, n / RATE, 600.0, 3600.0)[:n] * slip)
    whirr = unit(np.sin(2.0 * phase + 0.4) + 0.5 * np.sin(5.0 * phase) + 0.25 * np.sin(8.0 * phase + 1.0)) * speed ** 2
    lull = np.clip(1.0 + 0.30 * wander(rng, 1.0, 8.0, n), 0.3, None)
    lull *= np.clip((t[-1] - t) / 0.08, 0.0, 1.0)
    out = (unit(wood) + 0.42 * unit(shell) + 0.09 * creep * speed + 0.12 * whirr) * lull
    return at_loudness(bedroom(rng, out, wet=0.16), -20.0 + rng.uniform(-0.8, 0.8), fade_out=0.09)


def bed_ring(rng):
    """The tune of phone_ring once through, half a metre from the ear, without the motor. The
    speaker sits in the back of the phone, against the table, so the wood is in it."""
    n = samples(RING_STEP * 42 + 0.45)
    tune = np.zeros(n)
    for step, length, note in RING_TUNE:  # the same two operators as in phone_ring
        hz = 440.0 * 2.0 ** ((note - 69) / 12.0)
        m = samples(length * RING_STEP + 0.10)
        t = np.arange(m) / RATE
        tone = np.sin(2 * np.pi * hz * t + 2.6 * np.exp(-t / 0.05) * np.sin(2 * np.pi * hz * 3.0 * t))
        tone += 0.35 * np.sin(2 * np.pi * hz * 0.5 * t + 1.2 * np.exp(-t / 0.08) * np.sin(2 * np.pi * hz * t))
        start = samples(step * RING_STEP)
        tune[start:start + m] += tone * np.minimum(t / 0.003, 1.0) * np.exp(-t / (0.10 + 0.05 * length)) * np.minimum((t[-1] - t) / 0.02, 1.0)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    speaker = band_gain(freqs, 750.0, 4600.0, 2.0) * (1.0 + 0.9 * np.exp(-0.5 * ((freqs - 2300.0) / 500.0) ** 2))
    dry = np.fft.irfft(np.fft.rfft(np.tanh(tune * 1.3)) * speaker, n)
    wood = answer(rng, TABLE, 0.10, dry, spread=0.04)[:n]
    out = unit(dry) + 0.22 * unit(wood)
    return at_loudness(bedroom(rng, out, wet=0.30), -17.0, fade_out=0.15)


def bed_take_phone(rng):
    """Fingers find it, close round it, one edge drags on the wood and lets go."""
    parts = []
    at = 0.01
    for _ in range(int(rng.integers(2, 5))):
        tip = mix([(noise(rng, 0.03, 140.0, 1100.0) * decay(samples(0.03), 0.022, attack=0.0012), 0.0, 1.0),
                   (modes(rng, 0.03, [(f, fall, level) for f, fall, level in SHELL[:3]], spread=0.08), 0.0005, 0.16),
                   (modes(rng, 0.08, [(f, fall * 0.7, level) for f, fall, level in TABLE[1:6]], spread=0.05), 0.0005, 0.12)])
        parts.append((tip, at, rng.uniform(0.35, 0.9)))
        at += rng.uniform(0.022, 0.065)
    drag_s = rng.uniform(0.13, 0.20)
    m = samples(drag_s)
    pull = strokes(rng, drag_s, [(drag_s * 0.55, drag_s * 0.22, drag_s * 0.20, 1.0)])
    force = np.zeros(m)
    for hit in np.searchsorted(np.cumsum(pull), rng.uniform(0.0, np.sum(pull), int(drag_s * 1300))):
        force[min(hit, m - 1)] += (1.0 - rng.uniform()) ** -0.4 * rng.choice((-1.0, 1.0))
    drag = unit(answer(rng, TABLE[2:], 0.05, force)) + 0.55 * unit(answer(rng, SHELL, 0.05, force))
    parts.append((drag * 0.10, at, 0.85))
    off = at + drag_s * rng.uniform(0.86, 0.96)
    parts.append((modes(rng, 0.09, [(f, fall, level) for f, fall, level in TABLE[1:7]], spread=0.05), off, 0.20))
    parts.append((burst(rng, 0.006, 700.0, 3800.0, 0.005), off, 0.26))
    held = rng.uniform(0.34, 0.44)
    parts.append((cloth(rng, strokes(rng, held, [(held * 0.3, 0.07, 0.10, 1.0), (held * 0.75, 0.04, 0.06, 0.4)]), centre=750.0, rate=900.0, weight=0.7), at + 0.05, 0.42))
    return at_loudness(bedroom(rng, mix(parts), wet=0.12), -23.0 + rng.uniform(-0.7, 0.7), fade_out=0.05)


def bed_lamp_click(rng):
    """The switch on the cord of a bedside lamp: the thumb pushes, the spring goes over, and the contact
    bounces inside two halves of bakelite with a hand round them."""
    pitch = rng.uniform(0.90, 1.12)
    over = rng.uniform(0.060, 0.095)
    case = [(f * pitch, fall, level) for f, fall, level in ((560, 0.018, 0.5), (1180, 0.014, 0.9), (1870, 0.011, 0.8), (2960, 0.008, 0.5), (4400, 0.005, 0.25))]
    thumb = cloth(rng, strokes(rng, 0.09, [(0.05, 0.02, 0.015, 1.0)]), centre=1100.0, rate=700.0, weight=0.3)
    give = mix([(burst(rng, 0.004, 500.0, 2800.0, 0.003), 0.0, 0.6), (modes(rng, 0.03, case[:3], spread=0.05), 0.0002, 0.3)])
    snap = mix([(burst(rng, 0.004, 700.0, 6500.0, 0.0028), 0.0, 0.9), (modes(rng, 0.05, case, spread=0.03), 0.0002, 0.6)])
    parts = [(thumb, 0.0, 0.16), (give, over - rng.uniform(0.012, 0.022), 0.22), (snap, over, 1.0)]
    at = over
    for level in (0.42, 0.18):
        at += rng.uniform(0.0035, 0.0085)
        parts.append((mix([(burst(rng, 0.003, 900.0, 5500.0, 0.002), 0.0, 0.8), (modes(rng, 0.04, case, spread=0.06), 0.0002, 0.5)]), at, level * rng.uniform(0.7, 1.2)))
    parts.append((give, over + rng.uniform(0.075, 0.12), 0.13))  # the thumb lets go
    return at_loudness(bedroom(rng, mix(parts), wet=0.14), -23.0 + rng.uniform(-0.8, 0.8), fade_out=0.05)


# ---------------------------------------------------------------------------
# The bed

def bed_sheets(rng):
    """Somebody turns over: the duvet is dragged along, the body follows, it all settles."""
    seconds = rng.uniform(1.3, 2.0)
    pushes = [(seconds * rng.uniform(0.18, 0.28), 0.09, 0.15, rng.uniform(0.6, 1.0)),
              (seconds * rng.uniform(0.42, 0.56), 0.12, 0.13, rng.uniform(0.7, 1.0)),
              (seconds * rng.uniform(0.74, 0.84), 0.05, 0.08, rng.uniform(0.2, 0.5))]
    if rng.uniform() < 0.5:
        pushes.append((seconds * rng.uniform(0.32, 0.40), 0.03, 0.05, rng.uniform(0.4, 0.8)))
    speed = strokes(rng, seconds, pushes)
    parts = [(cloth(rng, speed, centre=rng.uniform(620.0, 900.0), rate=rng.uniform(900.0, 1500.0), weight=rng.uniform(0.6, 0.9)), 0.0, 1.0)]
    flop = noise(rng, 0.20, 50.0, 260.0) * decay(samples(0.20), 0.17, attack=0.018)
    parts.append((flop, seconds * rng.uniform(0.55, 0.70), rng.uniform(0.25, 0.5)))
    if rng.uniform() < 0.6:  # the slats notice
        parts.append((creaking(rng, rng.uniform(0.16, 0.30), 22.0, rng.uniform(45.0, 70.0), rng.uniform(0.8, 1.1), dull=1300.0), seconds * rng.uniform(0.40, 0.55), 0.10))
    return at_loudness(bedroom(rng, mix(parts), wet=0.10), -25.0 + rng.uniform(-1.0, 1.0), fade_out=0.12)


def bed_sit_up(rng):
    """The duvet goes aside, the weight moves to the edge and the slats complain, then one foot
    and the other on the floorboards."""
    throw = cloth(rng, strokes(rng, 0.95, [(0.20, 0.08, 0.11, 0.8), (0.46, 0.09, 0.16, 1.0), (0.80, 0.04, 0.05, 0.25)]), centre=780.0, rate=1300.0, weight=0.8)
    slide = cloth(rng, strokes(rng, 0.42, [(0.18, 0.08, 0.09, 1.0)]), centre=560.0, rate=900.0, weight=0.9)
    flop = noise(rng, 0.26, 45.0, 230.0) * decay(samples(0.26), 0.20, attack=0.020)
    frame = modes(rng, 0.16, [(118.0, 0.10, 1.0), (187.0, 0.08, 0.8), (296.0, 0.055, 0.5), (640.0, 0.025, 0.2)], spread=0.05)
    first, second = 1.16, 1.16 + rng.uniform(0.17, 0.23)
    parts = [(throw, 0.0, 0.70), (flop, 0.60, 0.65), (slide, 0.78, 0.38),
             (creaking(rng, 0.36, 24.0, 62.0, 0.82, dull=1700.0), 0.38, 0.32),
             (creaking(rng, 0.21, 38.0, 88.0, 1.12, dull=2100.0), 0.80, 0.22),
             (frame, 0.635, 0.17), (frame, 0.915, 0.08),
             (heel_and_sole(rng, 1.0), first, 1.0), (heel_and_sole(rng, 0.8), second, 1.0),
             (creaking(rng, 0.17, 20.0, 44.0, 0.70, dull=1200.0), second + 0.07, 0.13)]
    return at_loudness(bedroom(rng, mix(parts), wet=0.14), -21.0, fade_out=0.14)


# ---------------------------------------------------------------------------
# The house

def bed_house(rng):
    """73 s that go round. The power is out, so nothing in the house is on. A little wind leans on the
    wall and lets go, and four times a beam gives by a hair as the cold gets in."""
    seconds = 73.0
    n = samples(seconds)
    lean = np.clip(0.42 + 0.55 * wander(rng, seconds, 0.10, n) + 0.14 * wander(rng, seconds, 0.7, n), 0.05, None)
    out = np.zeros(n)
    for low, high, level, power in ((48, 105, 1.0, 1.0), (95, 190, 0.75, 1.5), (180, 340, 0.40, 2.2), (320, 620, 0.17, 3.0)):
        out += level * unit(noise(rng, seconds, low, high, order=1.5)) * lean ** power * (1.0 + 0.2 * wander(rng, seconds, 1.7, n))
    out *= 10.0 ** ((-39.0 - weighted_rms(out)) / 20.0)
    for at, length, pitch, level in ((9.3, 0.42, 0.62, -32.0), (27.8, 0.09, 0.90, -36.0), (31.1, 0.55, 0.52, -34.0), (58.6, 0.24, 0.74, -33.0)):
        wood = creaking(rng, length, 11.0, rng.uniform(26.0, 40.0), pitch, dull=900.0)
        wood = bedroom(rng, np.concatenate([wood, np.zeros(samples(0.05))]), wet=0.45)
        wood[-samples(0.05):] *= np.linspace(1.0, 0.0, samples(0.05))
        start = samples(at)
        out[start:start + len(wood)] += wood * 10.0 ** ((level - loudness(wood)) / 20.0)
    return out - np.mean(out)


# ---------------------------------------------------------------------------

SOUNDS = [  # name, seed, takes (0: one file without a number), maker
    ("bed_buzz", 301, 4, bed_buzz),
    ("bed_ring", 302, 0, bed_ring),
    ("bed_sheets", 303, 4, bed_sheets),
    ("bed_sit_up", 304, 0, bed_sit_up),
    ("bed_take_phone", 305, 2, bed_take_phone),
    ("bed_lamp_click", 306, 3, bed_lamp_click),
    ("bed_house", 308, 0, bed_house),
]


def build(only=None, verify=False):
    bad = count = 0
    for name, seed, takes, maker in SOUNDS:
        if only not in (None, name):
            continue
        for take in range(1, max(takes, 1) + 1):
            file = "%s_%d" % (name, take) if takes else name
            sig = maker(np.random.default_rng([SEED, seed, take]))
            if name == "bed_house":
                write_half(file, sig, loop=True)
            else:
                write(file, sig)
            count += 1
            with wave.open(os.path.join(OUT, file + ".wav"), "rb") as f:
                rate = f.getframerate()
                sig = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2") / 32768.0
            peak = np.max(np.abs(sig))
            ends = max(abs(sig[0]), abs(sig[-1])) / peak
            note = ""
            if name == "bed_house":
                ends = abs(sig[0] - sig[-1])
                note = "  seam"
                ends = ends / np.percentile(np.abs(np.diff(sig)), 99.9)
            wrong = peak > 0.9 or abs(np.mean(sig)) > 0.002 or ends > (1.0 if name == "bed_house" else 0.01)
            bad += wrong
            if verify:
                print("%-18s %6.2f s  peak %6.1f dB  DC %8.5f  ends %.4f%s%s" % (file, len(sig) / rate, 20 * np.log10(peak), np.mean(sig), ends, note, "  <-- CHECK" if wrong else ""))
    print("BEDROOM_SOUNDS %s, %d files" % ("OK" if bad == 0 else "FOUND %d PROBLEMS" % bad, count))
    return bad


if __name__ == "__main__":
    sys.exit(1 if build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None, "--verify" in sys.argv) else 0)
