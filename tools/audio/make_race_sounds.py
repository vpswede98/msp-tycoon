"""Synthesise what the race day's things sound like into assets/sounds/: eight cars, one that will not start, Micke's megaphone, sheet
metal, the cable drum and the time box. What the place itself sounds like is made elsewhere.

Run from the project root:
    python tools/audio/make_race_sounds.py                 write every file
    python tools/audio/make_race_sounds.py --verify        also print levels, seams and what the engines do
    python tools/audio/make_race_sounds.py --only race_idle

race_start_<car>_1, _2   the starter, it catches, it is given the foot once to stay awake, and falls to its idle. It ends in the idle
race_idle_<car>          goes round
race_drive_<car>         goes round: second gear, the foot down, 3000 to 4500 turns a minute (FULL). The game turns it up and down with the speed
race_wont_start          the starter turns it over, it coughs, and the battery gets tired. Four takes, the last ones slower
voice_horn               Micke's syllables (voice_high) out of the megaphone, with the pit's walls behind them
megaphone_press          its switch, and the breath of its amplifier
megaphone_howl           it hears itself
race_bang                a car meets another, or the tyres in the corner
race_scrape              and slides along it
drum_turn                half a turn of the drum: a steel axle in plywood, and cable that lets go of cable
time_box_print           eight dots wide, one row of a strip, and the paper moves on

The engines are the crankshaft of make_car_sounds.py with other numbers: cars that have lost their silencers one by one, each
pipe cut where it rusted. Heard from ten metres. Output: 22 kHz, 16-bit, mono WAV. Needs numpy.
"""
import os
import sys
import wave

import numpy as np

import make_car_sounds as motor
import make_sounds as base
from make_place_sounds import line
from make_room_sounds import unit, wander, write_half
from make_sounds import OUT, RATE, SEED, burst, grains, loudness, lowpass, mix, modes, noise, samples

# How much comes past the silencer (or where it was), the clamp, the valves, the idle, how uneven, how long the pipe is.
CARS = {
    1: dict(leak=0.55, clamp=0.06, valves=0.050, idle=930.0, uneven=0.9, long=0.92),      # Micke: tidy, and still loud
    2: dict(leak=0.92, clamp=0.30, valves=0.085, idle=1010.0, uneven=2.0, long=0.66),     # Bengan: the pipe ends under his seat
    3: dict(leak=0.45, clamp=0.00, valves=0.070, idle=1120.0, uneven=0.6, long=0.58),     # Anki: small, and well kept
    4: dict(leak=0.80, clamp=0.12, valves=0.060, idle=840.0, uneven=1.4, long=1.18),      # Tompa: deep
    5: dict(leak=0.70, clamp=0.34, valves=0.095, idle=790.0, uneven=2.3, long=1.02),      # for sale, and one hears why
    6: dict(leak=0.60, clamp=0.10, valves=0.055, idle=900.0, uneven=1.0, long=0.80),      # Roffe: welded his own
    7: dict(leak=0.88, clamp=0.05, valves=0.080, idle=1190.0, uneven=1.5, long=0.50),     # Lillen: as short as a pipe gets
    8: dict(leak=0.66, clamp=0.22, valves=0.070, idle=870.0, uneven=1.6, long=1.10),      # Jimmy's, that was Linda's too
}
FULL = {1: 3500.0, 2: 3900.0, 3: 4250.0, 4: 3050.0, 5: 3250.0, 6: 3650.0, 7: 4500.0, 8: 3350.0}     # turns a minute in race_drive: a small engine sings, a tired one does not get there
LEVEL = -24.0               # dB(A) of the loudest 40 ms, a little over the player's own car: they have no silencers


def as_car(number):
    motor.KIND = CARS[number]
    motor.IDLE = CARS[number]["idle"]


def level(sig, wanted):
    return sig * 10.0 ** ((wanted - loudness(sig)) / 20.0)


def softly(sig, fade_in, fade_out):
    a, b = samples(fade_in), samples(fade_out)
    sig = sig - np.mean(sig)
    sig[:a] *= np.sin(np.linspace(0.0, np.pi / 2.0, a)) ** 2
    sig[-b:] *= np.cos(np.linspace(0.0, np.pi / 2.0, b)) ** 2
    return sig


def field(sig, rng=None):
    """Ten metres off in an open pit: the wall behind answers once, late and dull."""
    out = np.concatenate([motor.outside(sig), np.zeros(samples(0.02))])
    late = samples(0.21)
    back = lowpass(out, 900.0, 1.0) * 0.10
    out[late:] += back[:-late]
    return out[:len(sig)]


# ---------------------------------------------------------------------------
# The engines

def start(rng, number):
    as_car(number)
    crank_at, compressions = 0.03, int(rng.integers(4, 11))
    plan = np.random.default_rng(rng.integers(2 ** 31))
    twin = plan.bit_generator.state
    caught = motor.Shaft(plan, 3.2).run(crank_at, compressions, 99.0, False, False).caught
    foot = caught + rng.uniform(0.75, 1.0)
    end = foot + 2.7
    top = rng.uniform(2700.0, 3500.0)
    plan.bit_generator.state = twin
    first = motor.Shaft(plan, foot + 0.05).run(crank_at, compressions, 99.0, False, False)
    bite = float(first.turns()[int(foot * RATE / motor.STEP)])
    plan.bit_generator.state = twin
    rev = [[foot, bite], [foot + 0.28, top], [foot + 0.42, top * 0.97], [foot + 1.15, motor.IDLE * 1.12], [foot + 1.6, motor.IDLE], [end, motor.IDLE]]
    shaft = motor.Shaft(plan, end).run(crank_at, compressions, 99.0, False, False, rev)
    n = shaft.n * motor.STEP
    pull = np.clip(line(n, [[0.0, 0.0], [foot, 0.02], [foot + 0.06, 0.95], [foot + 0.30, 0.85], [foot + 0.42, 0.0], [end, 0.0]]), 0.0, 1.0)
    out = motor.engine(rng, shaft, pull)
    push = motor.solenoid(rng)
    out[:len(push)] += push * 0.25
    out = field(out)
    out = np.tanh(out / np.percentile(np.abs(out), 99.7) * 1.05)
    return level(softly(out, 0.004, 0.45), LEVEL), "caught %.2f s, foot %4.0f/min, idle %4.0f/min" % (caught, shaft.turns().max(), np.mean(shaft.turns()[-200:]))


def turning(rng, number, turns, burn, pull, seconds, lap=0.6):
    """It ends exactly where it began: a whole number of rounds in it, and the end is laid over the beginning."""
    as_car(number)
    whole = seconds + lap + 0.5
    shaft = motor.Shaft(rng, whole)
    n = shaft.n * motor.STEP
    t = np.arange(shaft.n) * motor.STEP / RATE
    uneven = CARS[number]["uneven"]
    lean = 0.010 * uneven * (np.sin(2.0 * np.pi * t / seconds * 2.0) + 0.7 * np.sin(2.0 * np.pi * t / seconds * 5.0 + 1.0)) * (900.0 / turns)
    rounds = round(turns / 60.0 * seconds / 2.0) * 2
    shaft.speed = rounds / seconds * 2.0 * np.pi * (1.0 + lean)
    shaft.at = np.cumsum(shaft.speed) * motor.STEP / RATE
    per = np.interp(np.arange(np.pi, shaft.at[-1], np.pi), shaft.at, t)
    burns = burn * shaft.weak[np.arange(rounds * 2) % 4] * rng.uniform(1.0 - 0.10 * uneven, 1.0 + 0.10 * uneven, rounds * 2)
    # At the idle a tired one skips now and then.
    if turns < 1500.0:
        burns[rng.uniform(size=len(burns)) < 0.018 * uneven] *= 0.25
    shaft.blows = [[when, k % 4, burns[k % len(burns)], float(np.interp(when, t, shaft.speed))] for k, when in enumerate(per)]
    shaft.gas = 90.0 * np.sin(2.0 * shaft.at)
    out = motor.engine(rng, shaft, np.full(n, pull), (np.zeros(n), np.full(n, 0.6 if pull > 0.3 else 0.0)))
    out = field(out)[samples(0.4):]
    long, over = samples(seconds), samples(lap)
    piece = out[:long].copy()
    x = np.linspace(0.0, np.pi / 2.0, over)
    piece[:over] = out[:over] * np.sin(x) ** 2 + out[long:long + over] * np.cos(x) ** 2
    piece = np.tanh(piece / np.percentile(np.abs(piece), 99.7) * 1.05)
    piece -= np.mean(piece)
    return piece, "%4.0f/min" % (rounds / seconds * 60.0)


def idle(rng, number):
    piece, said = turning(rng, number, CARS[number]["idle"], 0.125, 0.0, 6.0)
    return level(piece, LEVEL - 3.0), said


def drive(rng, number):
    piece, said = turning(rng, number, FULL[number], 0.55, 0.9, 3.0, 0.4)
    return level(piece, LEVEL), said


def wont_start(rng, take):
    """It turns over, and over. Two coughs that are nearly something."""
    as_car(5)
    seconds = rng.uniform(2.3, 3.2)
    shaft = motor.Shaft(rng, seconds + 0.2).run(0.03, 9999, 99.0, True, False)
    tops = [k for k, blow in enumerate(shaft.blows) if 0.8 < blow[0] < seconds - 0.5]
    for k in rng.choice(tops, size=min(len(tops), int(rng.integers(1, 4))), replace=False):
        shaft.blows[k][2] = rng.uniform(0.25, 0.60)         # it burned, a little, and too late
    n = shaft.n * motor.STEP
    out = motor.engine(rng, shaft, np.zeros(n))[:samples(seconds)]
    # The battery: each take has less in it, and it falls while the key is held.
    tired = 1.0 - 0.07 * (take - 1)
    speed = tired * np.linspace(1.0, 0.86 - 0.03 * take, int(len(out) / (tired * (0.93 - 0.015 * take))))
    at = np.cumsum(speed)
    at = at[at < len(out) - 2]
    out = np.interp(at, np.arange(len(out)), out)
    out *= np.clip((len(out) - np.arange(len(out))) / samples(0.09), 0.0, 1.0)
    lets_go = mix([(modes(rng, 0.16, [(168.0, 0.10, 1.0), (412.0, 0.06, 0.6), (955.0, 0.03, 0.4)], spread=0.05), 0.0, 1.0), (motor.solenoid(rng), 0.02, 0.6)])
    out = np.concatenate([out, np.zeros(samples(0.5))])
    i = len(out) - samples(0.52)
    out[i:i + len(lets_go)] += lets_go * 0.20 * np.max(np.abs(out))
    push = motor.solenoid(rng)
    out[:len(push)] += push * 0.35
    out = field(out)
    out = np.tanh(out / np.percentile(np.abs(out), 99.7) * 0.95)
    return level(softly(out, 0.004, 0.10), LEVEL - 2.0), "%.1f s, %d times over the top" % (seconds, len(shaft.blows))


# ---------------------------------------------------------------------------
# The megaphone

def horn(sig):
    """A small driver at the end of a plastic horn: nothing under 450 Hz, a nose at 1 kHz, and it is pushed too hard."""
    pushed = np.tanh(unit(motor.spread(sig, lambda f: motor.rises(f, 420.0, 2) * motor.slope(f, 5200.0, 1))) * 1.15)
    return motor.spread(pushed, lambda f: motor.rises(f, 430.0, 3) * motor.peak(f, 980.0, 3.0, 2.3) * motor.peak(f, 1720.0, 5.0, 2.0) * motor.peak(f, 2650.0, 6.0, 1.7) * motor.slope(f, 3900.0, 2))


def pit(sig, seconds):
    """The walls of the gravel pit: they say it again, twice, without its edges."""
    out = np.concatenate([sig, np.zeros(samples(seconds))])
    for late, share, dull in ((0.17, 0.16, 1500.0), (0.39, 0.09, 950.0)):
        i = samples(late)
        soft = lowpass(np.concatenate([sig, np.zeros(samples(0.05))]), dull, 1.0) * share
        end = min(len(out), i + len(soft))
        out[i:end] += soft[:end - i]
    return out


def voice_horn(rng, take):
    path = os.path.join(OUT, "voice_high_%d.wav" % take)
    with wave.open(path, "rb") as f:
        sig = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
    sig = np.concatenate([sig, np.zeros(samples(0.03))])
    said = horn(sig) + 0.02 * noise(rng, len(sig) / RATE, 900.0, 3200.0, 1.0)[:len(sig)]
    return level(softly(pit(said, 0.42), 0.002, 0.10), -23.0), "from " + os.path.basename(path)


def megaphone_press(rng, take):
    """The switch in the grip, the amplifier that wakes, and lets go again on every other take."""
    p = rng.uniform(0.80, 1.22)
    click = mix([(burst(rng, 0.005, 700.0, 5000.0, 0.004), 0.0, 0.8), (modes(rng, 0.04, [(890.0 * p, 0.018, 0.8), (1980.0 * p, 0.011, 0.6), (3300.0 * p, 0.006, 0.3)], spread=0.04), 0.0004, 0.7)])
    breath = np.zeros(samples(0.26))
    n = len(breath)
    x = np.arange(n) / n
    breath += horn(noise(rng, 0.26, 700.0, 3000.0, 1.0)[:n]) * 0.045 * (np.minimum(1.0, x * 14.0) if take % 2 else np.maximum(0.0, 1.0 - x * 5.0)) * np.clip((1.0 - x) * 4.0, 0.0, 1.0)
    pop = horn(np.concatenate([np.diff(np.exp(-np.arange(samples(0.05)) / rng.uniform(22.0, 150.0)), prepend=0.0), np.zeros(samples(0.02))])) * rng.uniform(0.08, 0.30)
    return level(softly(mix([(click, 0.0, 1.0), (pop, rng.uniform(0.006, 0.030), 1.0), (breath, 0.014, rng.uniform(0.7, 1.6))]), 0.001, 0.03), -33.0), ""


def megaphone_howl(rng, take):
    """It hears itself. One note grows out of nothing, a second joins it, and somebody turns it away."""
    seconds = rng.uniform(0.75, 1.3)
    n = samples(seconds)
    t = np.arange(n) / RATE
    first = rng.uniform(1050.0, 1500.0)
    bend = 1.0 + 0.012 * wander(rng, seconds, 3.0, n) - 0.05 * np.clip((t - seconds + 0.22) / 0.22, 0.0, 1.0) ** 2
    turn = 2.0 * np.pi * np.cumsum(first * bend) / RATE
    grows = np.minimum(1.0, 0.004 * np.exp(t * rng.uniform(13.0, 18.0)))
    second = np.minimum(0.6, 0.0004 * np.exp(t * 13.0))
    sig = grows * np.sin(turn) + second * np.sin(turn * rng.choice([1.498, 1.62, 1.337]) + 1.0)
    sig = np.tanh(sig * 1.8) + 0.10 * np.sin(2.0 * turn) * grows ** 2
    away = np.clip((seconds - t) / 0.11, 0.0, 1.0) ** 1.5
    sig = lowpass(sig * away, 5200.0, 1.0)
    return level(softly(pit(sig, 0.5), 0.004, 0.12), -26.0), "%.0f Hz" % first


# ---------------------------------------------------------------------------
# Sheet metal, the drum, the paper

def race_bang(rng, take):
    """A car is a box of thin sheet with something heavy in it. First the edge, then the whole of it, then what comes loose."""
    size = rng.uniform(0.85, 1.2)
    panel = lambda q: modes(rng, 0.42 * q, [(74.0 * size, 0.30, 1.0), (131.0 * size, 0.24, 1.0), (226.0 * size, 0.20, 0.8), (388.0 * size, 0.16, 0.6), (617.0 * size, 0.12, 0.42), (1090.0 * size, 0.07, 0.28), (1810.0 * size, 0.04, 0.16)], spread=0.09)  # noqa: E731
    crumple = grains(rng, 0.22, 260.0, 0.006, 300.0, 2600.0, lambda x: (1.0 - x) ** 1.6)
    parts = [(burst(rng, 0.03, 90.0, 1500.0, 0.028), 0.0, 1.0), (panel(1.0), 0.0005, 0.9), (crumple, 0.004, 0.55), (panel(0.7), rng.uniform(0.045, 0.085), 0.5)]
    at = 0.12
    for _ in range(int(rng.integers(2, 6))):        # a clip, a bit of trim, a stone
        at += rng.uniform(0.03, 0.13)
        parts.append((modes(rng, 0.08, [(rng.uniform(700.0, 1500.0), 0.05, 1.0), (rng.uniform(1900.0, 3200.0), 0.03, 0.6)], spread=0.05), at, rng.uniform(0.04, 0.13)))
    return level(softly(field(np.concatenate([np.tanh(mix(parts) * 1.3), np.zeros(samples(0.25))])), 0.001, 0.12), -20.0), ""


def race_scrape(rng, take):
    """Door along door: it sticks and lets go, a hundred times a second and never evenly."""
    seconds = rng.uniform(0.6, 1.1)
    n = samples(seconds)
    t = np.arange(n) / RATE
    fast = np.sin(np.pi * np.clip(t / seconds, 0.0, 1.0)) ** 0.6 * (1.0 - 0.5 * t / seconds)
    hits, at = [], 0.004
    while at < seconds - 0.03:
        hits.append((at, rng.uniform(0.2, 1.0) ** 1.5 * fast[int(at * RATE)]))
        at += rng.exponential(1.0 / (70.0 + 110.0 * fast[int(at * RATE)]))
    size = rng.uniform(0.85, 1.2)
    sig = motor.strike(rng, n, hits, lambda: modes(rng, 0.09, [(212.0 * size, 0.07, 0.9), (447.0 * size, 0.06, 1.0), (803.0 * size, 0.045, 0.8), (1370.0 * size, 0.03, 0.5), (2150.0 * size, 0.02, 0.3)], spread=0.10))
    return level(softly(field(np.tanh(sig * 0.5)), 0.01, 0.10), -23.0), ""


def drum_turn(rng, take):
    """Half a turn. The axle squeaks where the wood is dry, always in the same half; and the cable lets go of itself."""
    seconds = rng.uniform(0.42, 0.62)
    n = samples(seconds)
    t = np.arange(n) / RATE
    turn = np.sin(np.pi * t / seconds)
    sig = np.zeros(n)
    if take % 3 != 0:
        hz = rng.uniform(310.0, 420.0)
        way = 2.0 * np.pi * np.cumsum(hz * (1.0 + 0.16 * turn + 0.02 * wander(rng, seconds, 14.0, n))) / RATE
        dry = np.exp(-((t - seconds * rng.uniform(0.35, 0.55)) / (0.16 * seconds)) ** 2)
        teeth = np.tanh(3.0 * np.sin(way)) * 0.5 + 0.35 * np.sin(2.0 * way + 0.5) + 0.2 * np.sin(3.0 * way)
        sig += 0.16 * dry * motor.spread(teeth, lambda f: motor.peak(f, 640.0, 4.0, 2.4) * motor.peak(f, 1280.0, 5.0, 1.8) * motor.slope(f, 2400.0, 1))
    hollow = lambda: modes(rng, 0.11, [(148.0, 0.08, 1.0), (263.0, 0.06, 0.8), (521.0, 0.035, 0.4), (980.0, 0.018, 0.15)], spread=0.07)  # noqa: E731
    sig += motor.strike(rng, n, [(rng.uniform(0.02, seconds - 0.12), rng.uniform(0.15, 0.5)) for _ in range(int(rng.integers(2, 5)))], hollow)
    rubs = grains(rng, seconds, 90.0, 0.012, 260.0, 1500.0, lambda x: np.sin(np.pi * x))
    sig[:len(rubs[:n])] += 0.40 * rubs[:n]
    sig += 0.12 * modes(rng, seconds, [(96.0, seconds, 1.0)], spread=0.05)[:n] * turn
    return level(softly(sig, 0.012, 0.06), -34.0), ""


def time_box_print(rng, take):
    """Eight needles on a carriage as wide as a till roll, there and back, and a ratchet that moves the paper."""
    parts, at = [], 0.0
    for row in range(2):
        dots = int(rng.integers(26, 34))
        for k in range(dots):
            if rng.uniform() < 0.78:
                parts.append((modes(rng, 0.018, [(1480.0, 0.010, 0.7), (2620.0, 0.007, 1.0), (4100.0, 0.004, 0.4)], spread=0.05), at + k * 0.0052 + rng.uniform(0.0, 0.0006), rng.uniform(0.35, 0.8)))
        length = dots * 0.0052
        x = np.arange(samples(length)) / RATE
        parts.append((0.10 * np.sin(2.0 * np.pi * 233.0 * x) * np.sin(np.pi * x / length) + 0.05 * np.sin(2.0 * np.pi * 466.0 * x + 1.0) * np.sin(np.pi * x / length), at, 1.0))
        at += length + 0.012
        for k in range(3):
            parts.append((mix([(burst(rng, 0.004, 500.0, 3500.0, 0.003), 0.0, 0.7), (modes(rng, 0.03, [(720.0, 0.018, 1.0), (1540.0, 0.010, 0.6)], spread=0.05), 0.0003, 0.6)]), at + 0.014 * k, 0.7))
        at += 0.060
    return level(softly(np.concatenate([mix(parts), np.zeros(samples(0.03))]), 0.001, 0.02), -34.0), ""


LOOPS = [("race_idle", 1601, idle), ("race_drive", 1602, drive)]
EVENTS = [("race_wont_start", 1611, 4, wont_start), ("voice_horn", 1612, 7, voice_horn), ("megaphone_press", 1613, 4, megaphone_press), ("megaphone_howl", 1614, 3, megaphone_howl),
          ("race_bang", 1615, 5, race_bang), ("race_scrape", 1616, 3, race_scrape), ("drum_turn", 1617, 8, drum_turn), ("time_box_print", 1618, 4, time_box_print)]


def build(only=None, verify=False):
    names = []
    for number in CARS:
        if only in (None, "race_start"):
            for take in (1, 2):
                sig, said = start(np.random.default_rng([SEED, 1600, number, take]), number)
                write_half("race_start_%d_%d" % (number, take), sig)
                if verify:
                    print("race_start_%d_%d  %4.1f s  %s" % (number, take, len(sig) / RATE, said))
            names.append("race_start_%d" % number)
        for name, seed, maker in LOOPS:
            if only in (None, name):
                sig, said = maker(np.random.default_rng([SEED, seed, number]), number)
                laid = write_half("%s_%d" % (name, number), sig, loop=True)
                if verify:
                    steps = np.abs(np.diff(laid))
                    print("%s_%d  %4.1f s  %s  seam %.4f of %.4f  %s" % (name, number, len(sig) / RATE, said, abs(laid[0] - laid[-1]), np.percentile(steps, 99.9), "ok" if abs(laid[0] - laid[-1]) <= np.percentile(steps, 99.9) else "A CLICK"))
    for name, seed, takes, maker in EVENTS:
        if only in (None, name):
            for take in range(1, takes + 1):
                sig, said = maker(np.random.default_rng([SEED, seed, take]), take)
                write_half("%s_%d" % (name, take), sig)
                if verify and said:
                    print("%s_%d  %4.2f s  %s" % (name, take, len(sig) / RATE, said))
            names.append(name)
    return names


if __name__ == "__main__":
    done = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None, "--verify" in sys.argv)
    print("RACE_SOUNDS wrote %d kinds" % len(done))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(done) else 0)
