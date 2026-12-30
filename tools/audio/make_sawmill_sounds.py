"""Synthesise what is heard at the sawmill into assets/sounds/.

Run from the project root:
    python tools/audio/make_sawmill_sounds.py                write every file
    python tools/audio/make_sawmill_sounds.py --verify       also print levels and check the ends
    python tools/audio/make_sawmill_sounds.py --only saw_work

As in make_place_sounds.py each file is one thing that stands somewhere. The saw is 140 m of cable and
two walls away and is made for that: what is left of it is the low part. It is no loop. A log is one
file, no two logs are alike, and between them the blade runs free (saw_free) or is stopped (saw_stop).
The takes named _near are the same machine from inside the saw house's door, behind the plastic strips.

The order to play them in: saw_start, then saw_free and saw_work by turns with uneven waits, then
saw_stop. The game tells the lamps to sink with it through set_saw() in sawmill_room.gd:
the log meets the blade 0.7 to 1.6 s into a take.
"""
import sys

import numpy as np

import make_sounds as base
from make_car_sounds import STEP, Shaft, pipe, rises, slope, spread, strike
from make_place_sounds import coloured, ease, heavy, lever, line, on_the_phone, spoken, syllable
from make_room_sounds import as_event, unit, wander, write_half
from make_sounds import RATE, SEED, burst, creak, decay, grains, lowpass, mix, modes, noise, samples

TEETH = 46           # as many as on the blade one sees (make_sawmill_hall.py), which is 1.24 m across
BLADE = 545.0       # teeth past the wood each second when it runs free: 711 turns a minute, 46 m a second at the rim
JOIN = 0.5          # every take comes in under the end of the last one, so that the blade never stops between two logs
TAIL = 0.55         # and the room answers so long after it. place_mix.gd takes both off: SAW_JOIN


def room(rng, sig, wet=0.12, size=0.06, dark=3500.0):
    """make_sounds.room(), worked out in the frequency domain: a log is ten seconds long."""
    n = samples(size)
    tail = noise(rng, size, 200.0 if size < 0.3 else 110.0, dark) * decay(n, size * 0.8, attack=0.002)
    tail[:samples(0.004)] = 0.0
    whole = len(sig) + n - 1
    turns = 2 ** int(np.ceil(np.log2(whole)))
    smear = np.fft.irfft(np.fft.rfft(sig, turns) * np.fft.rfft(tail, turns), turns)[:whole]
    smear *= np.sqrt(np.mean(sig ** 2) / (np.mean(smear ** 2) + 1e-18)) * np.sqrt(len(sig) / whole)
    out = wet * 3.0 * smear
    out[:len(sig)] += sig
    return out


def through(rng, sig, cutoff, order=1.2, wet=0.18, size=0.12):
    """On the other side of something, with a little of the room it is in."""
    return lowpass(room(rng, sig, wet=wet, size=size, dark=min(3000.0, cutoff * 1.4)), cutoff, order)


# ---------------------------------------------------------------------------
# The saw

def machine(rng, speed, bite, near):
    """The blade, the motor and the belt between them. speed: 1 is full. bite: how hard the wood holds."""
    n = len(speed)
    seconds = n / RATE
    bite = np.clip(bite, 0.0, 1.5)
    # Wood holds it back, late and unevenly, and the belt gives way a little.
    turning = heavy(speed - 0.115 * bite, 0.55, 0.24, speed[0])
    turning = turning * (1.0 + 0.004 * wander(rng, seconds, 5.0, n) + 0.008 * bite * wander(rng, seconds, 14.0, n))
    phase = 2 * np.pi * np.cumsum(turning) / RATE
    lap = phase * BLADE / TEETH
    wobble = 1.0 + 0.30 * np.sin(lap + rng.uniform(0, 6)) + 0.12 * np.sin(2 * lap + 1.0)     # it has never been quite true
    # Free: a hollow whirr that sings. In the wood: every tooth is a blow, and it roars.
    teeth = phase * BLADE + 0.5 * wander(rng, seconds, 25.0, n) * (0.4 + bite)
    sings = (0.50 * np.sin(teeth) + 0.16 * np.sin(2.0 * teeth + 0.6)) * wobble * (0.30 + 0.35 * bite)
    air = coloured(rng, seconds, 330.0 * np.maximum(turning, 0.05), 60.0)[:n] * wobble * 0.42
    blows = np.maximum(0.0, np.sin(teeth)) ** 3
    fibre = unit(noise(rng, seconds, 170.0, 1500.0 if near else 900.0, order=1.2, tilt=-3.0)[:n])
    grit = unit(grains(rng, seconds, 120.0, 0.022, 220.0, 1400.0 if near else 800.0)[:n])
    roar = (fibre * (0.35 + 0.9 * blows) * (1.0 + 0.5 * wander(rng, seconds, 7.0, n)) + 0.8 * grit) * bite ** 1.25
    # So near one hears the points of the teeth: they whistle when nothing is in them, and scream in the wood.
    if near:
        sharp = unit(noise(rng, seconds, 1100.0, 6500.0, order=1.0, tilt=-4.0)[:n])
        sings += 0.10 * np.sin(3.0 * teeth + 1.1) + 0.07 * np.sin(4.0 * teeth) + 0.05 * np.sin(6.0 * teeth + 0.4) + 0.10 * sharp * (0.35 + 0.65 * blows) * wobble
        roar += 0.45 * sharp * (0.25 + blows) * bite ** 1.1 + 0.22 * np.sin(2.0 * teeth) * bite + 0.16 * np.sin(3.0 * teeth + 0.8) * bite
    # The motor: iron at twice the mains, and the slip of it as the load comes on.
    hum = np.sin(2 * np.pi * 100.0 * np.arange(n) / RATE) * (0.16 + 0.22 * bite) + 0.10 * np.sin(phase * 24.3 * 2 + 0.8) * (0.7 + bite)
    belt = np.sin(phase * 7.9) ** 9 * 0.16
    drive = np.clip(turning, 0.0, 1.0) ** 1.5
    return (sings + air + 0.66 * roar + belt) * drive + hum * np.clip(speed * 4.0, 0.0, 1.0)


def knock(rng, deep, near):
    """A log that comes against iron, or a slab that falls on the ones that fell before it."""
    low = rng.uniform(62.0, 95.0) * (1.0 if deep else 2.3)
    parts = [(modes(rng, 0.45, [(low, 0.30, 1.0), (low * 2.3, 0.18, 0.6), (low * 3.9, 0.11, 0.4), (low * 6.1, 0.07, 0.25)]), 0.0, 1.0),
             (burst(rng, 0.05, 120.0, 1400.0 if near else 600.0, 0.045), 0.0, 0.8)]
    if not deep:
        parts.append((modes(rng, 0.3, [(low * 1.2, 0.2, 0.6), (low * 2.9, 0.12, 0.5)]), rng.uniform(0.07, 0.16), rng.uniform(0.3, 0.7)))
    return mix(parts)


def far_or_near(sig, near, rise=JOIN):
    """The same machine is equally loud in every take, and it sinks when there is nothing in it: nothing here is
    made as loud as the next one, as other sounds are. The numbers put a log where EVENT_LOUDNESS is."""
    n = len(sig)
    sig = sig * np.sqrt(ease(n, rise, JOIN))      # two of them on top of each other are as loud as one
    # The room keeps its own length, and is over when TAIL is.
    if near:
        out = lowpass(room(rng_of_the_room(near), sig, wet=0.30, size=TAIL, dark=2400.0), 5200.0, 1.0) * 0.066
    else:
        out = through(rng_of_the_room(near), room(rng_of_the_room(near), sig, wet=0.16, size=0.42, dark=700.0), 620.0, 1.1, wet=0.12) * 0.105
    whole = np.zeros(n + samples(TAIL))
    out = out[:len(whole)]
    whole[:len(out)] = out
    whole[-samples(0.05):] *= np.linspace(1.0, 0.0, samples(0.05))
    whole[:samples(0.002)] *= np.linspace(0.0, 1.0, samples(0.002))
    return np.tanh(whole)


def rng_of_the_room(near):
    """The hall does not change from one log to the next."""
    return np.random.default_rng([SEED, 499, int(near)])


def saw_work(rng, near=False):
    """One log. It is rolled on, it comes to the blade, the blade takes it, meets a knot or two, slows,
    is given time, goes on, and the slab falls."""
    lead = rng.uniform(0.7, 1.6)
    cut = rng.uniform(4.2, 8.6)
    load = [[0.0, 0.0], [lead, 0.0], [lead + 0.05, rng.uniform(0.75, 1.05)], [lead + 0.30, rng.uniform(0.45, 0.65)]]
    at = lead + 0.30
    while at < lead + cut - 0.9:
        at += rng.uniform(0.35, 1.25)
        kind = rng.uniform()
        if kind < 0.24:     # a knot: hard and short, and it goes easier after it
            load += [[at, 0.62], [at + 0.07, rng.uniform(1.15, 1.45)], [at + rng.uniform(0.18, 0.34), 1.0], [at + 0.45, rng.uniform(0.40, 0.55)]]
            at += 0.45
        elif kind < 0.38:   # he holds back and lets it gain speed
            load += [[at, 0.60], [at + 0.15, 0.14], [at + 0.45, 0.10], [at + 0.65, rng.uniform(0.6, 0.85)]]
            at += 0.65
        else:
            load.append([at, rng.uniform(0.48, 0.92)])
    out_at = max(at + 0.25, lead + cut)
    load += [[out_at, rng.uniform(0.35, 0.6)], [out_at + 0.05, 0.0]]
    n = samples(out_at + rng.uniform(1.6, 2.4))
    load.append([n / RATE, 0.0])
    whole = machine(rng, np.ones(n), line(n, load), near)
    parts = [(whole, 0.0, 1.0), (knock(rng, True, near), max(0.05, lead - rng.uniform(0.35, 0.6)), 0.75), (knock(rng, False, near), out_at + rng.uniform(0.12, 0.30), 0.9)]
    if rng.uniform() < 0.5:
        parts.append((knock(rng, False, near), out_at + rng.uniform(0.75, 1.1), 0.45))
    return far_or_near(mix(parts, tail=0.0)[:n], near)


def saw_free(rng, near=False):
    """Nothing in it. He turns the log, or looks for his snuff."""
    n = samples(rng.uniform(5.0, 9.0))
    out = machine(rng, np.ones(n) * (1.0 + 0.012 * wander(rng, n / RATE, 0.5, n)), np.zeros(n), near)
    parts = [(out, 0.0, 1.0)]
    for _ in range(int(rng.integers(0, 3))):
        parts.append((knock(rng, rng.uniform() < 0.6, near), rng.uniform(1.0, n / RATE - 1.2), rng.uniform(0.2, 0.5)))
    return far_or_near(mix(parts, tail=0.0)[:n], near)


def saw_start(rng, near=False):
    """A contactor, a motor that is held down in star, and changes to delta when it dares."""
    change = rng.uniform(3.0, 4.2)
    n = samples(change + rng.uniform(3.0, 4.0))
    speed = line(n, [[0.0, 0.0], [0.12, 0.0], [change * 0.5, 0.44], [change, 0.71], [change + 0.10, 0.70], [change + 1.3, 1.0], [n / RATE, 1.0]])
    strain = line(n, [[0.0, 0.0], [0.13, 0.55], [change * 0.6, 0.35], [change, 0.10], [change + 0.12, 0.45], [change + 1.2, 0.05], [n / RATE, 0.0]])
    t = np.arange(n) / RATE
    growl = sum(level * np.sin(2 * np.pi * hz * t + k) for k, (hz, level) in enumerate(((100.0, 0.7), (200.0, 0.35), (300.0, 0.25), (500.0, 0.10)))) * strain
    out = (machine(rng, speed, np.zeros(n), near) + 1.1 * growl)
    clack = lambda: mix([(modes(rng, 0.12, [(180.0, 0.06, 1.0), (420.0, 0.05, 0.8), (930.0, 0.03, 0.5)]), 0.0, 1.0), (burst(rng, 0.012, 200.0, 1800.0, 0.010), 0.0, 0.9)])  # noqa: E731
    return far_or_near(mix([(out, 0.0, 1.0), (clack(), 0.10, 0.9), (clack(), change, 0.6), (clack(), change + 0.07, 0.8)], tail=0.0)[:n], near, 0.02)


def saw_stop(rng, near=False):
    """Let go. There is a hundred kilos of blade, and nobody waits for it."""
    long = rng.uniform(8.0, 10.5)
    n = samples(long)
    t = np.arange(n) / RATE
    speed = np.clip(1.0 - (t - 0.3) / (long - 1.0), 0.0, 1.0) ** np.where(t < 0.3, 0.0, 1.25)
    out = machine(rng, speed, np.zeros(n), near)
    out -= np.sin(2 * np.pi * 100.0 * t) * 0.16 * np.clip(speed * 4.0, 0.0, 1.0) * (t > 0.3)      # the current is off
    ticks = [(modes(rng, 0.09, [(240.0, 0.05, 1.0), (610.0, 0.03, 0.4)]), long - 2.6 + 0.42 * k ** 1.18, 0.22 * 0.86 ** k) for k in range(5)]
    return far_or_near(mix([(out, 0.0, 1.0)] + ticks, tail=0.0)[:n], near)


# ---------------------------------------------------------------------------
# The yard, through a single pane

def yard_loader(rng):
    """The wheel loader, a diesel of four litres and a half. It stands and thuds, more in one cylinder than in the
    others. Then it has to think before it pulls: the smoke first, the turns after. It drives into the pile, lifts,
    backs out and stands again. The shaft is that of make_car_sounds.py, heavier and slower. It is as worn as the car
    is: no two cylinders alike, now and then one that hardly burns, and a guard that has come loose."""
    stands = rng.uniform(1.2, 2.2)
    idle, works = rng.uniform(640.0, 700.0), rng.uniform(1500.0, 1700.0)
    lifts = stands + rng.uniform(1.9, 2.8)
    backs = lifts + rng.uniform(1.0, 1.6)
    long = backs + rng.uniform(2.6, 3.6)
    rev = [[0.0, idle], [stands, idle], [stands + 0.35, idle * 1.25], [stands + 1.3, works], [lifts - 0.25, works * 1.02], [lifts + 0.15, works * 0.80],
           [backs - 0.1, works * 0.95], [backs + 0.35, idle * 1.15], [backs + 1.1, 1180.0], [long - 1.4, 1090.0], [long - 0.5, idle], [long, idle]]
    # The governor hunts when it stands.
    hunt = rng.uniform(0.0, 2.0 * np.pi)
    rev = [[s, turns] for s, turns in rev if s > 0.0]
    rev = [[s, idle * (1.0 + 0.035 * np.sin(2.0 * np.pi * 1.1 * s + hunt))] for s in np.arange(0.0, stands - 0.1, 0.1)] + rev
    shaft = Shaft(rng, long)
    same = Shaft(np.random.default_rng([SEED, 411]), 0.1)       # it is one loader, and it is worn in the same places every time
    shaft.weak, shaft.path, shaft.late = same.weak, same.path, same.late
    shaft.run(0.0, 0, 99.0, False, True, rev)
    n = shaft.n * STEP
    at = shaft.whole(shaft.at)
    work = np.clip(line(n, [[0.0, 0.0], [stands - 0.05, 0.0], [stands + 0.12, 0.85], [stands + 1.2, 0.60], [lifts, 1.0], [backs - 0.1, 0.90], [backs, 0.05],
                            [backs + 0.4, 0.45], [long - 1.4, 0.30], [long - 1.2, 0.0], [long, 0.0]]), 0.0, 1.0)

    blow, clatter, guard = np.zeros(n + RATE), [], []
    whole = float(np.median([share for _w, _c, share, _s in shaft.blows[4:]]))
    for when, cylinder, share, w in shaft.blows:
        k = min(n - 1, int(when * RATE))
        burned = float(np.clip(share / whole, 0.35, 1.35))
        level = burned * float(np.clip(shaft.path[cylinder], 0.70, 1.30)) * (0.42 + 0.70 * work[k])
        out_at = int((when + 2.3 / w + shaft.late[cylinder]) * RATE)
        s = np.arange(samples(0.09)) / RATE
        if out_at < n:
            blow[out_at:out_at + len(s)] += level * np.exp(-s / 0.0034) * (1.0 - np.exp(-s / 0.0005))
        # It lights by itself, all at once, and most when it is given little to do: that is the knock.
        clatter.append((when + 0.10 / w, burned * (0.85 + 0.35 * work[k]) * rng.uniform(0.75, 1.15)))
        # It rings along when the engine shakes at the right pace, going up and coming down.
        loose = np.exp(-((w * 60.0 / (2.0 * np.pi) - 1080.0) / 190.0) ** 2)
        if loose > 0.05:
            guard.append((when + rng.uniform(0.0, 0.006), loose * burned * rng.uniform(0.4, 1.3)))
    blow = blow[:n]
    pipe_sound = spread(np.diff(blow, prepend=0.0) * 8.0 + blow, lambda f: rises(f, 38.0) * pipe(f, 1.9, 520.0, -0.50) * pipe(f, 0.6, 470.0, -0.35) * (0.7 * slope(f, 260.0) + 0.3 * slope(f, 1500.0)))
    iron = strike(rng, n, clatter, lambda: modes(rng, 0.035, [(310.0, 0.026, 1.0), (640.0, 0.020, 0.9), (1130.0, 0.013, 0.8), (1870.0, 0.008, 0.5)], spread=0.04))
    rattle = strike(rng, n, guard, lambda: modes(rng, 0.05, [(870.0, 0.030, 1.0), (1540.0, 0.022, 0.8), (2310.0, 0.014, 0.5)], spread=0.03))
    # The pump for the arms is driven all the time, and complains when they are loaded.
    arms = np.clip(line(n, [[0.0, 0.0], [lifts - 0.1, 0.0], [lifts + 0.1, 1.0], [backs - 0.15, 1.0], [backs + 0.1, 0.0], [long, 0.0]]), 0.0, 1.0)
    pump = (np.sin(9.0 * at) + 0.5 * np.sin(18.0 * at + 0.7)) * arms
    out = (unit(pipe_sound) + 0.42 * unit(iron) + 0.14 * unit(rattle) + 0.16 * pump) * ease(n, 0.9, 1.3)
    parts = [(out, 0.0, 1.0)]
    for hit in (lifts - 0.15, backs + rng.uniform(0.2, 0.5)):       # into the pile, and what is loose as it backs over a rut
        hz = rng.uniform(210.0, 300.0)
        for k, d in enumerate((0.0, rng.uniform(0.07, 0.12), rng.uniform(0.17, 0.26))):
            parts.append((mix([(modes(rng, 0.40, [(hz, 0.28, 1.0), (hz * 1.72, 0.19, 0.7), (hz * 2.9, 0.12, 0.4)]), 0.0, 1.0), (burst(rng, 0.03, 90.0, 900.0, 0.028), 0.0, 0.7)]), hit + d, rng.uniform(0.8, 1.2) * 0.62 ** k))
    return as_event(rng, through(rng, mix(parts), 1300.0, 1.1, wet=0.12), fade_out=0.6, vary=2.0)


def yard_boards(rng):
    """Planks put down on planks, out in the open: flat, and an answer from the shed wall."""
    parts, at = [], 0.0
    for k in range(int(rng.integers(1, 5))):
        hz = rng.uniform(150.0, 260.0)
        slap = mix([(modes(rng, 0.30, [(hz, 0.16, 1.0), (hz * 2.1, 0.10, 0.7), (hz * 3.7, 0.06, 0.5), (hz * 5.6, 0.04, 0.3)]), 0.0, 1.0), (burst(rng, 0.03, 250.0, 2200.0, 0.028), 0.0, 0.8)])
        level = rng.uniform(0.45, 1.0)
        parts.append((slap, at, level))
        if rng.uniform() < 0.6:     # its other end comes down after
            parts.append((slap * 0.7, at + rng.uniform(0.06, 0.15), level))
        parts.append((lowpass(slap, 700.0), at + 0.105, level * 0.20))
        at += rng.uniform(0.55, 1.5)
    return as_event(rng, through(rng, mix(parts, tail=0.1), 1500.0, 1.1, wet=0.10), fade_out=0.08, vary=2.5)


def sawdust_trickle(rng):
    """A pinch of it lets go in the hole in the wall and runs down into the tin."""
    seconds = rng.uniform(0.7, 1.6)
    parts = [(grains(rng, seconds, 260.0, 0.003, 1300.0, 4300.0, shape=lambda x: (1.0 - x) ** 1.4 * min(1.0, x * 9.0)), 0.0, 0.8)]
    for _ in range(int(rng.integers(5, 14))):
        hz = rng.uniform(1500.0, 2700.0)
        parts.append((modes(rng, 0.05, [(hz, 0.030, 1.0), (hz * 1.63, 0.018, 0.5)]), rng.uniform(0.04, seconds * 0.8), rng.uniform(0.05, 0.35)))
    return as_event(rng, lowpass(mix(parts), 4500.0), fade_out=0.05, vary=2.5)


# ---------------------------------------------------------------------------
# What hands do

def hut_door(rng, opening):
    """It has swollen. The handle, a shoulder, it gives, sticks at the sill, and then comes all at once.
    The times are those of set_door() in sawmill_room.gd."""
    pitch = rng.uniform(0.92, 1.08)

    def thump(level, deep=1.0):
        return (mix([(modes(rng, 0.40, [(74.0 * pitch * deep, 0.22, 1.0), (128.0 * pitch, 0.16, 0.7), (246.0 * pitch, 0.09, 0.45), (510.0, 0.05, 0.2)]), 0.0, 1.0),
                     (burst(rng, 0.03, 130.0, 1500.0, 0.028), 0.0, 0.7)]), level)
    if opening:
        rub = grains(rng, 0.30, 420.0, 0.006, 260.0, 1700.0, shape=lambda x: 1.0 - 0.6 * x)
        scrape = grains(rng, 0.85, 300.0, 0.008, 220.0, 1300.0, shape=lambda x: (1.0 - x) ** 1.2)
        parts = [(lever(rng, pitch), 0.0, 0.55), (thump(1.0)[0], 0.12, 0.75), (rub, 0.14, 0.9), (creak(rng, 0.16, 42.0 * pitch, 70.0 * pitch, True), 0.20, 0.25),
                 (thump(1.0, 1.25)[0], 0.36, 0.55), (scrape, 0.38, 0.55), (creak(rng, 0.62, 30.0 * pitch, 85.0 * pitch, True), 0.46, 0.20)]
        pane = 0.38
    else:
        scrape = grains(rng, 0.42, 340.0, 0.008, 240.0, 1400.0, shape=lambda x: 0.4 + 0.6 * x)
        shut = rng.uniform(0.60, 0.70)
        parts = [(creak(rng, 0.48, 34.0 * pitch, 80.0 * pitch, False), 0.02, 0.18), (scrape, shut - 0.40, 0.55), (thump(1.0)[0], shut, 1.0), (lever(rng, pitch * 0.94), shut + 0.03, 0.5)]
        if rng.uniform() < 0.6:     # it did not go home the first time
            parts.append((thump(1.0, 1.3)[0], shut + rng.uniform(0.28, 0.42), 0.7))
        pane = shut
    for k in range(4):      # the little window in it is loose
        parts.append((modes(rng, 0.09, [(1240.0 * pitch, 0.05, 1.0), (2050.0 * pitch, 0.035, 0.6)]), pane + 0.015 + 0.031 * k + rng.uniform(0, 0.008), 0.16 * 0.62 ** k))
    return base.finish(room(rng, mix(parts), wet=0.14, size=0.09, dark=2600.0), -7.0 + rng.uniform(-1.5, 1.0), fade_out=0.04)


def needle_printer(rng):
    """A delivery note on nine needles: a line there, a line back, the paper up a notch, some lines short."""
    parts, at = [], 0.10
    hz = rng.uniform(610.0, 660.0)
    for k in range(int(rng.integers(6, 11))):
        long = rng.choice([0.14, 0.24, 0.33, 0.46]) * rng.uniform(0.9, 1.1)
        n = samples(long)
        t = np.arange(n) / RATE
        # Letters: needles strike in groups with holes between the words.
        struck = np.repeat(rng.uniform(0.0, 1.0, int(long / 0.011) + 1) > 0.26, samples(0.011) + 1)[:n] * (np.repeat(rng.uniform(0.0, 1.0, int(long / 0.052) + 1) > 0.15, samples(0.052) + 1)[:n])
        needles = np.maximum(0.0, np.sin(2 * np.pi * hz * t + 0.8 * wander(rng, long, 60.0, n))) ** 4 * lowpass(struck.astype(float), 400.0)
        sound = needles * (unit(noise(rng, long, 700.0, 3300.0, order=1.0, tilt=-2.0)[:n]) * 0.8 + np.sin(2 * np.pi * 2.02 * hz * t))
        slide = np.sin(2 * np.pi * np.cumsum(line(n, [[0.0, 150.0], [0.03, 240.0], [long - 0.03, 240.0], [long, 130.0]])) / RATE) * 0.16 * ease(n, 0.02, 0.02)
        parts.append((sound * ease(n, 0.003, 0.006) + slide, at, rng.uniform(0.8, 1.0)))
        at += long + 0.012
        steps = int(rng.integers(1, 4))
        for q in range(steps):
            parts.append((modes(rng, 0.05, [(310.0, 0.03, 1.0), (890.0, 0.02, 0.6), (1700.0, 0.012, 0.3)]), at + 0.017 * q, 0.34))
        at += 0.020 * steps + rng.uniform(0.02, 0.09)
    return base.finish(lowpass(room(rng, mix(parts), wet=0.12, size=0.07), 5200.0), -10.0 + rng.uniform(-1.0, 1.0), fade_out=0.03)


def strips(rng):
    """Shoulders through hanging plastic: it is pushed, it slaps, it swings and slaps less."""
    parts, at, level = [], 0.0, 1.0
    for k in range(int(rng.integers(5, 9))):
        hz = rng.uniform(150.0, 330.0)
        parts.append((mix([(modes(rng, 0.14, [(hz, 0.07, 1.0), (hz * 2.7, 0.04, 0.5)]), 0.0, 0.8), (burst(rng, 0.035, 350.0, 2300.0, 0.030), 0.0, 0.9)]), at, level * rng.uniform(0.5, 1.0)))
        at += rng.uniform(0.045, 0.13) * (1.0 + 0.35 * k)
        level *= 0.80
    parts.append((grains(rng, 0.5, 160.0, 0.012, 380.0, 1900.0, shape=lambda x: 1.0 - x), 0.0, 0.5))
    return base.finish(lowpass(room(rng, mix(parts), wet=0.18, size=0.12), 4200.0), -9.0 + rng.uniform(-1.5, 1.0), fade_out=0.04)


# ---------------------------------------------------------------------------
# Who speaks

def voice_sawyer(rng, take):
    """The owner. He has talked over a saw for forty years and cannot stop: hoarse, hard at the front,
    and every one falls. Between Jocke's chest and Birgitta's even alto, and rougher than both."""
    seconds = rng.uniform(0.088, 0.112)
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    fall = 1.16 - 0.36 * x ** 0.8
    out = syllable(rng, seconds, 128.0 * rng.uniform(0.95, 1.06) * fall, [(730.0, 170.0, 1.0), (1180.0, 220.0, 0.95), (2650.0, 420.0, 0.42)], tilt=0.72, breath=0.075, attack=0.003, hold=0.50, shake=0.22)
    # The voice breaks up under the push: every other pulse of it is weaker.
    rough = 1.0 + 0.42 * np.sin(np.pi * np.cumsum(128.0 * fall) / RATE * 1.0 + rng.uniform(0.0, 6.0))
    return spoken(rng, np.tanh(1.6 * out * rough / (np.max(np.abs(out)) + 1e-9)), fade_out=0.018)


def take_of(name, seed, take):
    """The numbers a take is drawn from. The fifth of the owner's came out close to Zeb, so it was said again."""
    return np.random.default_rng([SEED, seed, take] + ([AGAIN[(name, take)]] if (name, take) in AGAIN else []))


def voice_sawyer_phone(rng, take):
    return on_the_phone(rng, voice_sawyer(take_of("voice_sawyer", 431, take), take))


# ---------------------------------------------------------------------------
# After the thunder

def thunder_far(rng):
    """It is ten kilometres off by now. Nothing is left of the crack: a long uneven roll, as of something heavy
    that is moved about on a floor above, that comes back twice when one thinks it is over."""
    n = samples(rng.uniform(9.0, 13.0))
    seconds = n / RATE
    points, at = [[0.0, 0.0]], rng.uniform(0.3, 0.8)
    level = rng.uniform(0.7, 1.0)
    while at < seconds - 3.0:
        points += [[at, level], [at + rng.uniform(0.25, 0.7), level * rng.uniform(0.25, 0.5)]]
        at = points[-1][0] + rng.uniform(0.2, 1.3)
        level *= rng.uniform(0.62, 1.12)
    points += [[seconds - 1.6, 0.06], [seconds, 0.0]]
    swell = np.maximum(line(n, sorted(points)), 0.0)
    deep = unit(noise(rng, seconds, 28.0, 85.0, order=2.0)[:n])
    body = unit(noise(rng, seconds, 60.0, 190.0, order=1.6)[:n]) * (0.6 + 0.4 * wander(rng, seconds, 3.0, n))
    return as_event(rng, lowpass(room(rng, (deep + 0.75 * body) * swell, wet=0.5, size=1.1, dark=260.0), 240.0, 1.4), fade_out=1.5, vary=1.0)


# ---------------------------------------------------------------------------
# (name, seed, takes, maker)

ROOM = [
    ("saw_start", 401, 3, saw_start),
    ("saw_free", 402, 4, saw_free),
    ("saw_work", 403, 8, saw_work),
    ("saw_stop", 404, 2, saw_stop),
    ("saw_work_near", 405, 5, lambda rng: saw_work(rng, True)),
    ("saw_free_near", 406, 3, lambda rng: saw_free(rng, True)),
    ("saw_start_near", 407, 2, lambda rng: saw_start(rng, True)),
    ("saw_stop_near", 408, 2, lambda rng: saw_stop(rng, True)),
    ("yard_loader", 411, 5, yard_loader),
    ("yard_boards", 412, 7, yard_boards),
    ("sawdust_trickle", 413, 6, sawdust_trickle),
    ("thunder_far", 414, 4, thunder_far),
]
HANDS = [
    ("sawmill_door_open", 421, 4, lambda rng: hut_door(rng, True)),
    ("sawmill_door_shut", 422, 4, lambda rng: hut_door(rng, False)),
    ("needle_printer", 423, 4, needle_printer),
    ("strips", 424, 5, strips),
]
VOICES = [("voice_sawyer", 431, 7, voice_sawyer), ("voice_sawyer_phone", 432, 7, voice_sawyer_phone)]
AGAIN = {("voice_sawyer", 5): 3}


def build(only=None):
    written = []
    for kind in (ROOM, HANDS, VOICES):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                rng = take_of(name, seed, take)
                sig = maker(rng, take) if kind is VOICES else maker(rng)
                (write_half if kind is ROOM else base.write)("%s_%d" % (name, take), sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("SAWMILL_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
