"""Synthesise the player's own car into assets/sounds/: an estate from about 1990, four cylinders, 2.3 litres,
an exhaust with a loose clamp. Heard from the driver's seat.

Run from the project root:
    python tools/audio/make_car_sounds.py                      write every file
    python tools/audio/make_car_sounds.py --verify             also print levels, joins and what the engine does
    python tools/audio/make_car_sounds.py --demo <file.wav>    a whole trip to listen to, as the game plays it
    python tools/audio/make_car_sounds.py --demo <file.wav> --car tidy --starter 1.4    the same with other values
    python tools/audio/make_car_sounds.py --pictures <folder>  spectrograms, with the turns a minute (needs matplotlib)

car_start_<ground>, and car_start_<ground>_cold where the starter has to work longer
              the key, the starter against one compression after the other, it catches, the revs rise and fall to
              the idle, first gear, the clutch, away, and second gear. It fades where the arrival comes in
car_arrive_<ground>
              in second gear, the clutch, it stands, it idles, it is switched off and shakes, the hand brake
              The grounds are asphalt, wet, gravel and snow. The engine is always louder than the wheels
car_road      on the way, goes round. Only heard when the next place is not ready in time

Nothing is noise with a filter on it. A crankshaft with a weight is turned by a starter, held back by the
compression and driven on by what burns, and every sound is made by where that shaft is: the blow out of each
cylinder down a pipe with its echoes, the valves, the teeth of the starter in the flywheel, the gearbox.
The numbers of an engine like this: 200 to 300 turns a minute on the starter, up to 1 500 to 2 000 as it
catches, 850 when it idles, and two cylinders that burn for every turn.

Output: 22 kHz, 16-bit, mono WAV. Needs numpy.
"""
import os
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import ease, line
from make_room_sounds import unit, wander, write_half
from make_sounds import RATE, SEED, burst, grains, loudness, lowpass, mix, modes, noise, over_ground, samples

# ---------------------------------------------------------------------------
# To change after somebody has listened: these two, and write the files again.
STARTER = 1.0               # how loud the starter is against the engine: 0.7 is weak, 1.4 is strong
CAR = "worn"                # one of CARS

# How much of the blow comes past the silencer, how loud the loose clamp and the valves are, the idle in turns a
# minute, how uneven the cylinders are, and how long the pipe is (longer is deeper).
CARS = {
    "worn": dict(leak=0.22, clamp=0.085, valves=0.050, idle=850.0, uneven=1.0, long=1.0),      # as it has looked for years
    "tidy": dict(leak=0.10, clamp=0.0, valves=0.028, idle=820.0, uneven=0.55, long=1.08),      # has been to the garage
    "rough": dict(leak=0.42, clamp=0.15, valves=0.075, idle=900.0, uneven=1.7, long=0.92),     # a hole in the pipe
}
CAR = sys.argv[sys.argv.index("--car") + 1] if "--car" in sys.argv else CAR
STARTER = float(sys.argv[sys.argv.index("--starter") + 1]) if "--starter" in sys.argv else STARTER
KIND = CARS[CAR]

STEP = 8                    # the shaft is worked out this many samples apart
WEIGHT = 0.21               # flywheel and crank, kg m2
IDLE = KIND["idle"]
RING = 142                  # teeth round the flywheel
WANTED = -26.5              # dB(A) of the loudest 40 ms: a little over car_door
TURN = 60.0 / (2.0 * np.pi)


# ---------------------------------------------------------------------------
# The shaft

class Shaft:
    """What the crankshaft does: where it is, how fast it goes, how hard the starter pulls, what the cylinders
    give back, and when each of them burned."""

    def __init__(self, rng, seconds):
        self.rng = rng
        self.n = int(seconds * RATE / STEP)
        self.at = np.zeros(self.n)          # radians
        self.speed = np.zeros(self.n)       # radians a second
        self.starter = np.zeros(self.n)     # Nm
        self.gas = np.zeros(self.n)         # Nm, what shakes the engine on its rubber
        self.blows = []                     # [second, which cylinder, how much burned 0..1]
        self.caught = 0.0
        self.weak = 1.0 + rng.normal(0.0, 0.07 * KIND["uneven"], 4)      # no two cylinders are alike
        self.weak[int(rng.integers(4))] *= 0.80         # and one is worn
        self.path = 1.0 + rng.normal(0.0, 0.24 * KIND["uneven"], 4)      # nor are their pipes: how much of each is heard,
        self.late = rng.uniform(0.0, 0.0013, 4)         # and how much later it comes

    def run(self, crank_at, compressions, off_at, cold, running, rev=None):
        """crank_at: when the starter takes hold. It burns after so many compressions. off_at: the key is turned
        back. running: it goes already. rev: [seconds, turns a minute] from where the clutch and the foot decide."""
        rng, dt = self.rng, STEP / RATE
        angle = 0.55 * np.pi if not running else 0.0
        speed = IDLE / TURN if not running else (rev[0][1] if rev else IDLE) / TURN
        if not running:
            speed = 0.0
        drag = (33.0 if cold else 25.0) * rng.uniform(0.92, 1.10)
        foot = not running                          # a touch on the pedal, until it answers
        answers = rng.uniform(1450.0, 1650.0)
        charge = 0.125 if running else 1.0          # how full a cylinder is. The pipe is full of air when it stands
        air = 1.75 if cold else 1.06                # a cold one idles faster
        burning, counted, tdc, let_go = 0.0, 0, int(np.floor(angle / np.pi)), None
        led = np.interp(np.arange(self.n) * dt, [p[0] for p in rev], [p[1] for p in rev]) / TURN if rev else None
        from_, to_ = (rev[0][0], rev[-1][0]) if rev else (1e9, 1e9)
        burns_from = 0 if running else compressions
        for i in range(self.n):
            t = i * dt
            phase = angle % np.pi                   # 0 where a piston is at the top
            starter = 0.0
            if not running and crank_at <= t and (let_go is None or t < let_go):
                free = 47.0 if not cold else 40.0
                starter = max(0.0, (112.0 if not cold else 118.0) * (1.0 - speed / free)) * min(1.0, (t - crank_at) / 0.03)
            on = t < off_at
            # The air that is squeezed pushes back, and gives most of it again. Less of it behind a shut throttle.
            spring = 9.0 + 33.0 * np.exp(-abs(speed) / 34.0) if self.caught or running else 38.0
            top = 0.5 + 0.5 * np.cos(2.0 * phase)
            squeeze = spring * 3.0 * top ** 2 * np.sin(2.0 * phase)
            push = burning * (4.0 / np.pi) * np.sin(2.0 * phase) ** 2 if phase < np.pi / 2.0 else 0.0
            loss = (drag + 0.16 * abs(speed)) * np.tanh(speed / 0.8)
            guided = from_ <= t <= to_
            if guided:
                goal = led[i] * (1.0 + 0.012 * (push - 40.0) / 300.0)
                speed += (goal - speed) * min(1.0, dt / 0.030)
            else:
                speed += (starter + squeeze + push - loss) / WEIGHT * dt
                if not running and not self.caught and speed < 0.0 and starter > 0.0:
                    speed = 0.0
            angle += speed * dt
            self.at[i], self.speed[i], self.starter[i], self.gas[i] = angle, speed, starter, push + squeeze
            now = int(np.floor(angle / np.pi))
            if now > tdc:                           # over the top: does it burn
                tdc = now
                counted += 1
                burning, share = 0.0, 0.0
                if on and counted > burns_from:
                    young = counted - burns_from
                    lit = running or young > 3 or rng.uniform() < (0.55 if cold else 0.80)
                    if lit:
                        if not self.caught:
                            self.caught = t
                        uneven = 1.0 + rng.normal(0.0, 0.10) - (0.45 if rng.uniform() < 0.05 else 0.0)
                        share = charge * self.weak[now % 4] * uneven * (0.6 if young == 1 and not running else 1.0)
                        burning = 560.0 * share
                    if let_go is None and speed * TURN > 560.0:
                        let_go = t + 0.05
                    foot = foot and speed * TURN < answers
                    wanted = 0.55 if foot else np.clip(0.215 * air * IDLE / max(speed * TURN, 300.0), 0.03, 1.0)
                    charge += (wanted - charge) * (0.24 if foot else 0.34)
                self.blows.append([t, now % 4, share, abs(speed)])
        return self

    def whole(self, what):
        """One of the lines at the rate of the sound."""
        return np.interp(np.arange(self.n * STEP) / STEP, np.arange(self.n), what)

    def turns(self):
        return self.speed * TURN


# ---------------------------------------------------------------------------
# Pipes, sheet metal, and the seat one sits in

def spread(sig, answer):
    """A sound through something that answers to each frequency. answer(freqs) is complex."""
    size = 2 ** int(np.ceil(np.log2(len(sig) + RATE)))
    freqs = np.fft.rfftfreq(size, 1.0 / RATE)
    return np.fft.irfft(np.fft.rfft(sig, size) * answer(freqs), size)[:len(sig)]


def pipe(freqs, metres, hot, back):
    """There and back in a pipe. back is under 0 for an open end. The highs do not come back."""
    trip = 2.0 * metres / hot
    dull = back / (1.0 + (freqs / 900.0) ** 2) ** 0.5
    return 1.0 / (1.0 - dull * np.exp(-2j * np.pi * freqs * trip))


def peak(freqs, hz, q, gain):
    """A bump that rings, as a panel or a small space does."""
    s = 1j * freqs / hz
    return (1.0 + s * gain / q + s ** 2) / (1.0 + s / q + s ** 2)


def slope(freqs, hz, order=1):
    return 1.0 / (1.0 + 1j * freqs / hz) ** order


def rises(freqs, hz, order=1):
    s = 1j * freqs / hz
    return (s / (1.0 + s)) ** order


def cabin(freqs):
    """A tin box with four windows, and seats that swallow the highs."""
    return rises(freqs, 46.0, 2) * peak(freqs, 61.0, 3.0, 1.35) * peak(freqs, 113.0, 5.0, 1.6) * peak(freqs, 172.0, 5.0, 1.9) * peak(freqs, 246.0, 6.0, 1.9) * peak(freqs, 340.0, 5.0, 1.7)


def exhaust(freqs):
    """Four short pipes into one, four metres of it under the floor, a silencer, and the end behind the car."""
    size = KIND["long"]
    whole = pipe(freqs, 0.55 * size, 560.0, -0.45) * pipe(freqs, 1.35 * size, 500.0, -0.50) * pipe(freqs, 4.1 * size, 440.0, -0.42) * pipe(freqs, 0.75 * size, 380.0, -0.35)
    silencer = (1.0 - KIND["leak"]) * slope(freqs, 340.0, 1) + KIND["leak"] * slope(freqs, 1700.0, 1)
    return whole * silencer


def strike(rng, n, when, hit):
    """hit() laid at each [second, level], between the samples where it falls there."""
    out = np.zeros(n + RATE)
    for at, level in when:
        i = int(at * RATE)
        if 0 <= i < n:
            one = hit()
            out[i:i + len(one)] += one * level
    return out[:n]


# ---------------------------------------------------------------------------
# The engine

def engine(rng, shaft, pull, gear=None):
    """Everything under the bonnet and the floor. pull: how hard it works, 0..1, over the idle's share.
    gear: [lines of 0..1 for first and second], for the teeth of the gearbox."""
    n = shaft.n * STEP
    at, speed = shaft.whole(shaft.at), np.maximum(shaft.whole(shaft.speed), 0.0)
    fast = speed * TURN
    t = np.arange(n) / RATE

    # Each cylinder lets go of what it burned 130 degrees after the top: a blow, and a tail as the piston
    # pushes the rest out. When nothing burned it is only a breath.
    blow, puff, knocks = np.zeros(n + RATE), np.zeros(n + RATE), []
    for when, cylinder, share, w in shaft.blows:
        out_at = when + 2.27 / max(w, 9.0) + shaft.late[cylinder]
        i = out_at * RATE
        k = int(i)
        if k >= n:
            continue
        works = share + (0.55 * pull[min(k, n - 1)] * shaft.weak[cylinder] * rng.uniform(0.92, 1.08) if share > 0.0 else 0.0)
        level = 0.07 + 0.95 * works ** 0.62 if share > 0.0 else 0.10 * min(1.0, w / 30.0)
        level *= shaft.path[cylinder]
        tail = 0.55 * np.pi / max(w, 9.0)
        m = samples(min(0.12, tail * 2.0))
        s = (np.arange(m) + 1.0 - (i - k)) / RATE
        shape = np.exp(-s / 0.0021) * (1.0 - np.exp(-s / 0.00035)) + 0.20 * np.sin(np.pi * np.clip(s / (2.0 * tail), 0.0, 1.0)) * np.exp(-s / tail)
        blow[k:k + m] += shape * level
        puff[k:k + m] += np.exp(-s / 0.006) * level
        if share > 0.0:
            knocks.append((when + 0.28 / max(w, 9.0), (0.25 + works) * rng.uniform(0.7, 1.15)))
    blow, puff = blow[:n], puff[:n]
    rush = noise(rng, n / RATE, 130.0, 1500.0, order=1.0, tilt=-3.0)[:n] * puff
    pipe_sound = spread(np.diff(blow, prepend=0.0) * 5.0 + 1.1 * blow + 0.30 * rush, exhaust)

    # The burning itself, through the block and the bulkhead: short and hard.
    knock = strike(rng, n, knocks, lambda: modes(rng, 0.030, [(205.0, 0.022, 1.0), (390.0, 0.016, 0.8), (735.0, 0.011, 0.55), (1420.0, 0.007, 0.35), (2350.0, 0.005, 0.18)], spread=0.05))

    # Eight valves in two turns. They want adjusting, and one of them more than the others.
    slack = rng.uniform(0.35, 0.8, 8)
    slack[int(rng.integers(8))] = 1.35
    eighth = np.floor(at / (np.pi / 2.0) + 0.31)
    ticks = [(i / RATE, slack[int(eighth[i]) % 8] * min(1.0, speed[i] / 95.0) * rng.uniform(0.75, 1.1)) for i in np.nonzero(np.diff(eighth) > 0)[0]]
    valves = strike(rng, n, ticks, lambda: modes(rng, 0.010, [(1650.0, 0.006, 0.8), (2780.0, 0.005, 1.0), (4300.0, 0.003, 0.5)], spread=0.05))

    # What it breathes in, and how the whole of it moves on its rubber.
    breath = spread(np.maximum(0.0, np.sin(2.0 * at)) ** 2 * (0.10 + pull) * np.clip(speed / 90.0, 0.0, 1.6), lambda f: rises(f, 60.0) * peak(f, 92.0, 3.0, 2.0) * peak(f, 208.0, 4.0, 2.2) * slope(f, 420.0, 2))
    gas = shaft.whole(shaft.gas)
    # At a few turns a second every compression throws it from one side to the other.
    loose = 1.0 + 9.0 * np.exp(-(speed / 52.0) ** 2) * np.clip(speed / 9.0, 0.0, 1.0)
    shakes = spread(np.tanh(gas / 260.0) * loose, lambda f: rises(f, 26.0, 1) * peak(f, 41.0, 3.0, 2.2) * peak(f, 88.0, 5.0, 2.4) * peak(f, 146.0, 6.0, 2.0) * slope(f, 330.0, 2))

    # It gets over the top, and falls down on the other side: that is heard in the whole floor.
    falls = [(when + 0.62 / max(w, 6.0), np.exp(-(w / 48.0) ** 2) * min(1.0, w / 9.0) * rng.uniform(0.8, 1.15)) for when, _c, share, w in shaft.blows if share == 0.0]
    shakes += 0.55 * strike(rng, n, falls, lambda: modes(rng, 0.16, [(52.0, 0.11, 0.8), (97.0, 0.085, 1.0), (188.0, 0.055, 0.75), (331.0, 0.030, 0.35), (610.0, 0.014, 0.12)], spread=0.05))

    # The belt, and the generator it turns.
    belt = (np.sin(at * 2.31 * 6.0) + 0.5 * np.sin(at * 2.31 * 12.0 + 1.0)) * np.clip(fast / 2600.0, 0.0, 1.0) ** 1.6

    out = 1.00 * pipe_sound + 0.30 * knock + KIND["valves"] * valves + 0.55 * breath + 0.62 * shakes + 0.016 * belt

    # The clamp on the exhaust. It is loose, and buzzes when the pipe swings at just that pace.
    hard = np.abs(lowpass(pipe_sound, 120.0))
    hard /= np.percentile(hard, 99.0) + 1e-9
    at_idle = np.exp(-((fast - 820.0) / 210.0) ** 2) + 0.55 * np.exp(-((fast - 1480.0) / 170.0) ** 2)
    clamp = [(when + 2.27 / max(w, 9.0) + rng.uniform(0.004, 0.009), rng.uniform(0.2, 1.0) ** 2 * at_idle[min(n - 1, int(when * RATE))]) for when, _c, share, w in shaft.blows if share > 0.0]
    clamp += [(a + rng.uniform(0.006, 0.013), level * 0.55) for a, level in clamp]
    rattle = strike(rng, n, clamp, lambda: modes(rng, 0.030, [(870.0, 0.020, 0.9), (1390.0, 0.017, 1.0), (2210.0, 0.012, 0.6), (3120.0, 0.008, 0.3)], spread=0.03))
    out += KIND["clamp"] * rattle

    # The starter: its little wheel in the teeth of the big one, higher and lower with every compression, and
    # louder the harder it has to pull.
    pulls = shaft.whole(shaft.starter) / 112.0
    if np.max(pulls) > 0.0:
        mesh = at * RING + 0.35 * lowpass(rng.standard_normal(n), 160.0) * 9.0      # no two teeth are alike
        teeth = 0.80 * np.sin(mesh) + 0.62 * np.sin(2.0 * mesh + 0.7) + 0.34 * np.sin(3.0 * mesh + 1.9) + 0.16 * np.sin(4.0 * mesh)
        teeth *= 1.0 + 0.30 * np.sin(at * RING / 9.0)               # the little wheel is not quite round
        motor = np.sin(at * RING / 9.0 * 2.0) + 0.5 * np.sin(at * RING / 9.0 * 4.0 + 0.4)
        brushes = noise(rng, n / RATE, 900.0, 3800.0, order=1.0)[:n] * (0.55 + 0.45 * np.sin(mesh * 0.5))
        held = lowpass(np.clip(pulls, 0.0, 1.2), 30.0)
        out += STARTER * np.clip(held, 0.0, 1.2) ** 0.9 * (0.150 * teeth + 0.150 * motor + 0.110 * brushes)
        # Let go of, it runs out by itself.
        last = np.nonzero(pulls > 0.02)[0][-1]
        m = min(samples(0.30), n - last)
        s = np.arange(m) / RATE
        free = 2.0 * np.pi * np.cumsum(1180.0 * np.exp(-s / 0.16)) / RATE
        out[last:last + m] += STARTER * 0.035 * (np.sin(free) + 0.6 * np.sin(2.0 * free)) * np.exp(-s / 0.085) * np.clip(s / 0.008, 0.0, 1.0)

    # The gearbox. First gear has straight teeth, or sounds like it.
    if gear is not None:
        for amount, teeth, level in ((gear[0], 14.0 / 1.0, 0.060), (gear[1], 21.0, 0.030)):
            whine = np.sin(at * teeth + 0.4 * np.sin(at)) + 0.45 * np.sin(2.0 * at * teeth + 0.9)
            out += whine * amount * (0.35 + 0.65 * np.clip(pull, 0.0, 1.0)) * np.clip(fast / 1500.0, 0.0, 1.3) * level
    del t
    return out


def inside(sig):
    """All of that, from the driver's seat."""
    return spread(sig, lambda f: cabin(f) * (0.68 * slope(f, 600.0, 1) + 0.32 * slope(f, 2800.0, 1)))


def outside(sig):
    """And from ten metres behind the car."""
    return spread(sig, lambda f: rises(f, 55.0, 1) * slope(f, 3800.0, 1) * (1.0 + 0.35 * np.exp(-2j * np.pi * f * 0.021) + 0.2 * np.exp(-2j * np.pi * f * 0.047)))


# ---------------------------------------------------------------------------
# Wheels, and what hands and feet do

def wheels(rng, fast, ground):
    """fast: 0..1, where 1 is about 40 kilometres an hour. On gravel one hears the stones one by one: they
    are pressed aside, and some of them hit the floor."""
    n = len(fast)
    seconds = n / RATE
    low = over_ground(rng, fast, 45.0, 260.0, 45.0)
    out = 0.34 * low
    if ground == "gravel":
        chance = 900.0 * fast ** 0.9 / RATE
        hits = np.nonzero(rng.uniform(size=n) < chance)[0]
        kicks = np.zeros(n)
        kicks[hits] = rng.uniform(0.1, 1.0, len(hits)) ** 3 * rng.choice([-1.0, 1.0], len(hits))
        stone = modes(rng, 0.012, [(520.0, 0.010, 1.0), (1130.0, 0.007, 0.9), (2250.0, 0.004, 0.5)], spread=0.04)
        crunch = np.convolve(kicks, stone)[:n] * (0.7 + 0.5 * wander(rng, seconds, 5.0, n))
        out += 0.30 * crunch
        for _ in range(int(3 + 5 * np.mean(fast) * seconds)):       # under the floor
            i = int(rng.uniform(0.0, n - RATE * 0.1))
            tin = modes(rng, 0.06, [(rng.uniform(260.0, 480.0), 0.035, 1.0), (rng.uniform(800.0, 1300.0), 0.018, 0.6)])
            out[i:i + len(tin)] += tin * rng.uniform(0.03, 0.16) * fast[i] ** 1.2
    if ground == "wet":         # the film of water is thrown off, a bit at a time
        out += 0.16 * unit(noise(rng, seconds, 500.0, 2400.0, order=1.0, tilt=-3.0)[:n]) * fast ** 1.5 * (0.6 + 0.4 * wander(rng, seconds, 8.0, n)) * 0.3
    if ground == "snow":        # it packs and creaks under the wheels, most when they go slowly
        packs = grains(rng, seconds, 130.0, 0.012, 240.0, 1500.0)[:n]
        out = 0.45 * out + 0.050 * packs * np.minimum(1.0, fast * 6.0)
    bump = rng.uniform(0.3, 0.6)
    while bump < seconds - 0.4:         # holes and patches: front wheels, back wheels
        speed = fast[int(bump * RATE)]
        if speed > 0.12:
            for behind, level in ((0.0, 1.0), (min(0.6, 0.25 / speed), 0.75)):
                i = int((bump + behind) * RATE)
                thud = modes(rng, 0.20, [(47.0, 0.13, 1.0), (83.0, 0.10, 0.9), (166.0, 0.05, 0.4), (520.0, 0.02, 0.08)], spread=0.06)
                if i + len(thud) < n:
                    out[i:i + len(thud)] += thud * level * speed * rng.uniform(0.10, 0.34)
        bump += rng.uniform(0.45, 1.1)
    return out


def key_in(rng):
    """The key finds its hole, and is turned until the lamps are lit."""
    p = rng.uniform(0.94, 1.07)
    return mix([(grains(rng, 0.05, 700.0, 0.002, 1800.0, 6500.0), 0.0, 0.30),
                (modes(rng, 0.04, [(1900.0 * p, 0.012, 0.6), (3300.0 * p, 0.009, 0.5), (5200.0 * p, 0.006, 0.3)], spread=0.04), 0.045, 0.45),
                (burst(rng, 0.006, 600.0, 4200.0, 0.005), 0.135, 0.8),
                (modes(rng, 0.05, [(680.0 * p, 0.020, 0.7), (1500.0 * p, 0.012, 0.6)], spread=0.04), 0.1355, 0.6)])


def solenoid(rng):
    """The starter's little wheel is thrown into the big one."""
    return mix([(burst(rng, 0.012, 250.0, 2800.0, 0.010), 0.0, 0.8), (modes(rng, 0.09, [(168.0, 0.05, 1.0), (412.0, 0.035, 0.8), (955.0, 0.02, 0.5), (2100.0, 0.010, 0.25)], spread=0.05), 0.0004, 0.9)])


def stick(rng):
    """Out of one gate and into the next. The lever is long and the bushing old."""
    p = rng.uniform(0.92, 1.08)
    knock = lambda: mix([(burst(rng, 0.012, 180.0, 1700.0, 0.010), 0.0, 0.8), (modes(rng, 0.07, [(152.0 * p, 0.045, 1.0), (330.0 * p, 0.03, 0.8), (790.0 * p, 0.016, 0.4)], spread=0.05), 0.0004, 0.9)])  # noqa: E731
    return mix([(knock(), 0.0, 0.55), (knock(), rng.uniform(0.10, 0.14), 1.0)])


def pedal(rng):
    return mix([(burst(rng, 0.03, 90.0, 700.0, 0.024), 0.0, 1.0), (modes(rng, 0.06, [(118.0, 0.04, 1.0), (290.0, 0.02, 0.4)], spread=0.05), 0.0, 0.7)])


def hand_brake(rng):
    """Up over the teeth, slower at the end where it is heavy."""
    parts, at, gap = [], 0.0, 0.034
    count = int(rng.integers(5, 8))
    for k in range(count):
        p = 1.0 + 0.035 * k
        tooth = mix([(burst(rng, 0.004, 700.0, 5200.0, 0.003), 0.0, 0.9), (modes(rng, 0.03, [(610.0 * p, 0.014, 0.8), (1240.0 * p, 0.010, 0.9), (2650.0 * p, 0.006, 0.5)], spread=0.03), 0.0003, 0.8)])
        parts.append((tooth, at, rng.uniform(0.75, 1.0)))
        at += gap
        gap *= rng.uniform(1.06, 1.22)
    parts.append((modes(rng, 0.09, [(97.0, 0.05, 1.0), (240.0, 0.03, 0.4)], spread=0.05), at, 0.4))
    return mix(parts)


def switch_off(rng):
    return mix([(burst(rng, 0.005, 600.0, 4000.0, 0.004), 0.0, 0.7), (modes(rng, 0.04, [(720.0, 0.018, 0.7), (1560.0, 0.011, 0.5)], spread=0.05), 0.0004, 0.6)])


# ---------------------------------------------------------------------------
# A trip

def done(out, seconds, fade_in, fade_out, hear=inside, extra=()):
    n = samples(seconds)
    whole = hear(out[:n])
    whole = whole / (np.percentile(np.abs(whole), 99.7) + 1e-9)
    for sig, at, level in extra:        # what is done with the hands is close to the ear
        i = samples(at)
        end = min(n, i + len(sig))
        whole[i:end] += lowpass(sig, 6500.0, 1.0)[:end - i] * level
    whole = np.tanh(whole * 0.95) * ease(n, fade_in, fade_out)
    whole -= np.mean(whole)
    whole[:samples(0.003)] *= np.linspace(0.0, 1.0, samples(0.003))
    whole[-samples(0.01):] *= np.linspace(1.0, 0.0, samples(0.01))
    return whole * 10.0 ** ((WANTED - loudness(whole)) / 20.0)


def start(rng, ground, cold, hear=inside):
    """Gives the sound, and the shaft that made it."""
    crank_at = 0.20 + rng.uniform(0.0, 0.05)
    compressions = int(rng.integers(7, 10)) if cold else int(rng.integers(4, 7))
    plan = np.random.default_rng(rng.integers(2 ** 31))
    twin = plan.bit_generator.state
    first = Shaft(plan, 3.4).run(crank_at, compressions, 99.0, cold, False)     # once to hear when it catches
    caught = first.caught
    away = caught + rng.uniform(1.15, 1.30)
    bite = float(first.turns()[int(away * RATE / STEP)])
    up = rng.uniform(1.25, 1.45)
    change = away + up
    end = change + 0.26 + rng.uniform(0.85, 1.0)
    top, second = rng.uniform(2300.0, 2550.0), rng.uniform(1480.0, 1600.0)
    rev = [[away, bite], [away + 0.16, 1330.0 * rng.uniform(0.95, 1.05)], [away + 0.42, 1190.0], [change - 0.05, top], [change + 0.05, top * 0.93], [change + 0.25, second], [end, 2150.0]]
    plan.bit_generator.state = twin
    shaft = Shaft(plan, end).run(crank_at, compressions, 99.0, cold, False, rev)
    n = shaft.n * STEP
    pull = np.clip(line(n, [[0.0, 0.0], [away - 0.02, 0.0], [away + 0.15, 0.30], [away + 0.45, 0.75], [change - 0.10, 0.95], [change - 0.02, 0.04], [change + 0.22, 0.05], [change + 0.42, 0.75], [end, 0.70]]), 0.0, 1.0)
    in_first = np.clip(line(n, [[0.0, 0.0], [away + 0.05, 0.0], [away + 0.35, 1.0], [change - 0.04, 1.0], [change, 0.0], [end, 0.0]]), 0.0, 1.0)
    in_second = np.clip(line(n, [[0.0, 0.0], [change + 0.20, 0.0], [change + 0.34, 1.0], [end, 1.0]]), 0.0, 1.0)
    fast = np.clip(line(n, [[0.0, 0.0], [away + 0.10, 0.0], [change, 0.42], [change + 0.25, 0.41], [end, 0.66]]), 0.0, 1.0)
    out = engine(rng, shaft, pull, (in_first, in_second)) + 0.65 * wheels(rng, fast, ground)
    hands = [(key_in(rng), 0.0, 0.55), (solenoid(rng), crank_at - 0.012, 0.60), (pedal(rng), away - 0.52, 0.18), (stick(rng), away - 0.40, 0.42), (stick(rng), change + 0.02, 0.40)]
    return done(out, n / RATE, 0.0, 0.60, hear, hands), shaft


def arrive(rng, ground, hear=inside):
    stands = rng.uniform(1.55, 1.75)
    clutch = stands - rng.uniform(0.50, 0.62)
    off = stands + rng.uniform(0.50, 0.66)
    end = off + 1.20
    rev = [[0.0, rng.uniform(1650.0, 1800.0)], [clutch, 1120.0], [clutch + 0.40, 905.0]]
    shaft = Shaft(rng, end).run(0.0, 0, off, False, True, rev)
    n = shaft.n * STEP
    pull = np.clip(line(n, [[0.0, 0.40], [0.45, 0.30], [0.75, 0.06], [clutch, 0.0], [end, 0.0]]), 0.0, 1.0)
    second = np.clip(line(n, [[0.0, 1.0], [clutch, 0.8], [clutch + 0.05, 0.0], [end, 0.0]]), 0.0, 1.0)
    fast = np.clip(line(n, [[0.0, 0.52], [clutch, 0.27], [stands - 0.03, 0.05], [stands, 0.0], [end, 0.0]]), 0.0, 1.0)
    out = engine(rng, shaft, pull, (second * 0.0, second)) + 0.80 * wheels(rng, fast, ground)
    lurch = modes(rng, 0.30, [(39.0, 0.22, 1.0), (71.0, 0.16, 0.8), (150.0, 0.06, 0.3)], spread=0.05)
    i = samples(stands)
    out[i:i + len(lurch)] += lurch * 0.28
    still = off + 0.62
    hands = [(pedal(rng), clutch - 0.02, 0.16), (switch_off(rng), off - 0.008, 0.34), (hand_brake(rng), still, 0.30)]
    return done(out, n / RATE, 0.45, 0.04, hear, hands), shaft


def road(rng):
    """Second gear, a steady foot. It ends exactly where it began: the engine turns a whole number of times
    in it, and the end is laid over the beginning."""
    seconds, lap = 7.0, 0.8
    turns = 1960.0
    whole = seconds + lap + 0.5
    shaft = Shaft(rng, whole)
    n = shaft.n * STEP
    t = np.arange(shaft.n) * STEP / RATE
    lean = 0.018 * np.sin(2.0 * np.pi * t / seconds) + 0.010 * np.sin(4.0 * np.pi * t / seconds + 1.0)
    rounds = round(turns / 60.0 * seconds / 2.0) * 2
    shaft.speed = rounds / seconds * 2.0 * np.pi * (1.0 + lean)
    shaft.at = np.cumsum(shaft.speed) * STEP / RATE
    per = np.interp(np.arange(np.pi, shaft.at[-1], np.pi), shaft.at, t)
    burn = 0.12 * rng.uniform(0.90, 1.10, rounds * 2)
    shaft.blows = [[when, k % 4, burn[k % len(burn)], float(np.interp(when, t, shaft.speed))] for k, when in enumerate(per)]
    shaft.gas = 90.0 * np.sin(2.0 * shaft.at)
    out = engine(rng, shaft, np.full(n, 0.55), (np.zeros(n), np.ones(n))) + 0.65 * wheels(rng, np.full(n, 0.66), "asphalt")
    out = inside(out)[samples(0.4):]
    long, over = samples(seconds), samples(lap)
    piece = out[:long].copy()
    x = np.linspace(0.0, 1.0, over)
    piece[:over] = out[:over] * x + out[long:long + over] * (1.0 - x)
    piece = np.tanh(piece / np.percentile(np.abs(piece), 99.7) * 0.95)
    piece -= np.mean(piece)
    return piece * 10.0 ** ((WANTED - 1.5 - loudness(piece)) / 20.0)


STARTS = [("car_start_asphalt", 501, "asphalt", False), ("car_start_asphalt_cold", 502, "asphalt", True),
          ("car_start_gravel", 503, "gravel", False), ("car_start_gravel_cold", 504, "gravel", True),
          ("car_start_wet_cold", 505, "wet", True), ("car_start_snow_cold", 506, "snow", True)]
ARRIVALS = [("car_arrive_asphalt", 511, "asphalt"), ("car_arrive_gravel", 512, "gravel"),
            ("car_arrive_wet", 513, "wet"), ("car_arrive_snow", 514, "snow")]
TAKES = 4


def everything(hear=inside):
    """[name, take, sound, shaft] one after the other."""
    for name, seed, ground, cold in STARTS:
        for take in range(1, TAKES + 1):
            yield (name, take) + start(np.random.default_rng([SEED, seed, take]), ground, cold, hear)
    for name, seed, ground in ARRIVALS:
        for take in range(1, TAKES + 1):
            yield (name, take) + arrive(np.random.default_rng([SEED, seed, take]), ground, hear)


def heard(name, sig, shaft):
    """What the shaft does, in the numbers one can compare with a real one."""
    turns = shaft.turns()
    t = np.arange(shaft.n) * STEP / RATE
    level = 20 * np.log10(np.max(np.abs(sig)))
    said = "%-24s %5.2f s  %6.1f dBA  peak %5.1f  ends %.4f %.4f" % (name, len(sig) / RATE, loudness(sig), level, np.max(np.abs(sig[:44])), np.max(np.abs(sig[-44:])))
    if shaft.starter.max() > 0.0:
        cranks = (shaft.starter > 1.0) & (t < shaft.caught)
        began = t[cranks][0]
        tops = sum(1 for blow in shaft.blows if blow[0] < shaft.caught)
        after = (t > shaft.caught) & (t < shaft.caught + 0.95)
        said += "  starter %.2f s, %d compressions, %3.0f/min (%3.0f to %3.0f)  peak %4.0f  before away %4.0f" % (
            shaft.caught - began, tops, 60.0 * (shaft.at[cranks][-1] - shaft.at[cranks][0]) / (2 * np.pi) / (shaft.caught - began),
            turns[cranks & (t > began + 0.15)].min(), turns[cranks & (t > began + 0.15)].max(), turns[after].max(), np.mean(turns[(t > shaft.caught + 0.80) & (t < shaft.caught + 0.98)]))
    else:
        said += "  back %.0f/min" % turns.min()
    return said


def demo():
    """The whole of it, laid as game/audio/car_trip.gd lays it."""
    from make_place_sounds import car_door

    def file(name):
        name, take = name.rsplit("_", 1)
        for kinds, made in ((STARTS, start), (ARRIVALS, arrive)):
            for one in kinds:
                if one[0] == name:
                    return made(np.random.default_rng([SEED, one[1], int(take)]), *one[2:])[0]
        return car_door(np.random.default_rng([SEED, 342, int(take)]))
    parts, at = [], 0.2
    for away, there in (("car_start_asphalt_2", "car_arrive_gravel_1"), ("car_start_gravel_cold_3", "car_arrive_asphalt_2")):
        a, b = file(away), file(there)
        parts += [(file("car_door_1"), at, 0.56), (a, at + 0.50, 0.63), (b, at + 0.50 + len(a) / RATE - 0.55, 0.63)]
        at += 0.50 + len(a) / RATE - 0.55 + len(b) / RATE
        parts.append((file("car_door_3"), at - 0.05, 0.45))
        at += 2.2
    out = mix(parts, tail=0.3)
    return out / np.max(np.abs(out)) * 0.7


def pictures(folder):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    os.makedirs(folder, exist_ok=True)
    shown = [one for one in everything() if one[1] <= 2]
    for name, take, sig, shaft in shown:
        fig, (high, low, wave_) = plt.subplots(3, 1, figsize=(15, 11), sharex=True, gridspec_kw={"height_ratios": [3, 3, 1.3]})
        high.specgram(sig, NFFT=2048, Fs=RATE, noverlap=1792, vmin=-120, vmax=-35, cmap="magma")
        high.set_ylim(0, 5000)
        low.specgram(sig, NFFT=4096, Fs=RATE, noverlap=3800, vmin=-100, vmax=-30, cmap="magma")
        low.set_ylim(0, 400)
        t = np.arange(shaft.n) * STEP / RATE
        for k, colour in ((1, "cyan"), (2, "white")):
            low.plot(t, k * shaft.turns() / 30.0, color=colour, lw=0.7, ls=":")
        wave_.plot(np.arange(len(sig)) / RATE, sig, lw=0.3)
        right = wave_.twinx()
        right.plot(t, shaft.turns(), color="red", lw=1.0)
        high.set_title("%s_%d   dotted: the firing (turns a minute / 30) and twice that. red: turns a minute" % (name, take))
        fig.tight_layout()
        fig.savefig(os.path.join(folder, "%s_%d.png" % (name, take)), dpi=75)
        plt.close(fig)


if __name__ == "__main__":
    if "--demo" in sys.argv:
        path = os.path.abspath(sys.argv[sys.argv.index("--demo") + 1])
        whole_trip = demo()
        base.OUT = os.path.dirname(path)
        base.write(os.path.basename(path)[:-4], whole_trip)
        print("DEMO %.1f s in %s" % (len(whole_trip) / RATE, path))
    elif "--pictures" in sys.argv:
        pictures(sys.argv[sys.argv.index("--pictures") + 1])
    elif "--outside" in sys.argv:       # for whoever needs the car from the yard one day
        base.OUT = os.path.abspath(sys.argv[sys.argv.index("--outside") + 1])
        os.makedirs(base.OUT, exist_ok=True)
        for a_name, a_take, a_sig, _shaft in everything(outside):
            write_half("%s_outside_%d" % (a_name, a_take), a_sig)
    else:
        for a_name, a_take, a_sig, a_shaft in everything():
            write_half("%s_%d" % (a_name, a_take), a_sig)
            if "--verify" in sys.argv:
                print(heard("%s_%d" % (a_name, a_take), a_sig, a_shaft))
        on_the_way = write_half("car_road", road(np.random.default_rng([SEED, 521])), loop=True)
        seam = abs(on_the_way[0] - on_the_way[-1])
        print("car_road %.2f s, seam %.5f, 99.9th percentile of the steps %.5f" % (len(on_the_way) / RATE * 2, seam, np.percentile(np.abs(np.diff(on_the_way)), 99.9)))
        print("CAR_SOUNDS_OK")
