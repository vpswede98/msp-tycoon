"""Synthesise what is heard at the auction in Gävle, and the coffee machine that comes home from it, into assets/sounds/.

Run from the project root:
    python tools/audio/make_auction_sounds.py              write every file
    python tools/audio/make_auction_sounds.py --verify     also print levels and check the ends
    python tools/audio/make_auction_sounds.py --only hammer

As in make_place_sounds.py there is no sound of "a room". What people talk low about is many short takes, laid one after the other by
game/audio/place_mix.gd from where they stand, so that there is no round to hear and all of it can stop at once when the hammer is lifted.
The rooms are empty and have a low ceiling and carpet tiles: there is little of the room in anything, and what there is of it is dull.
"""
import sys

import numpy as np

import make_sounds as base
from make_place_sounds import ease, heavy, hinge, lever, line, syllable
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sawmill_sounds import room
from make_sounds import RATE, SEED, burst, decay, grains, lowpass, mix, modes, noise, samples


def hall(rng, sig, wet=0.16):
    return room(rng, sig, wet=wet, size=0.26, dark=1900.0)


# ---------------------------------------------------------------------------
# What goes on

def auction_fan(rng):
    """The cooling in the server room. There is nothing left in there to cool. A fan with one blade that has gathered dust, the air in a tin
    channel, and a compressor behind it that has given up."""
    seconds = 43.0
    air = unit(noise(rng, seconds, 90.0, 520.0, order=1.3, tilt=-3.6)) * (1.0 + 0.12 * wander(rng, seconds, 0.4))
    out = 0.85 * air
    for hz, level in ((49.0, 0.5), (98.0, 0.45), (147.0, 0.30), (196.0, 0.22), (294.0, 0.10)):
        out = out + level * tone(rng, seconds, hz, 0.003) * (1.0 + 0.2 * wander(rng, seconds, 0.5))
    beat = 1.0 + 0.16 * tone(rng, seconds, 5.44, 0.004)          # the dusty blade, once round
    return as_loop(lowpass(out * beat, 900.0, order=1.4))


# ---------------------------------------------------------------------------
# What happens in the hall

def says(rng, pitch, long):
    """Somebody who does not want to be heard by all of them: no words, only the tune, with most of the mouth left out."""
    parts, at = [], 0.0
    fall = rng.uniform(0.82, 0.92)
    while at < long:
        seconds = rng.uniform(0.085, 0.19)
        x = np.linspace(0.0, 1.0, samples(seconds))
        part = at / long
        way = (1.08 + (fall - 1.08) * part) * (1.0 + rng.uniform(-0.10, 0.12) * x + rng.uniform(-0.07, 0.07))
        vowel = [(430.0, 1500.0), (610.0, 1150.0), (520.0, 900.0), (560.0, 1450.0)][int(rng.integers(0, 4))]
        parts.append((syllable(rng, seconds, pitch * way, [(vowel[0], 130.0, 1.0), (vowel[1], 210.0, 0.35), (2400.0, 380.0, 0.07)], tilt=1.15, breath=0.05, attack=0.018, hold=0.75), at,
                      rng.uniform(0.55, 1.0)))
        at += seconds * rng.uniform(0.85, 1.05) + (rng.uniform(0.10, 0.26) if rng.uniform() < 0.16 else 0.0)
    return mix(parts)


def auction_murmur(rng):
    """Two who stand beside each other. One says something about a price, and the other one agrees."""
    first, second = rng.uniform(92.0, 128.0), rng.uniform(98.0, 142.0) * (1.55 if rng.uniform() < 0.3 else 1.0)
    one = says(rng, first, rng.uniform(1.0, 2.3))
    parts = [(one, 0.0, 1.0)]
    at = len(one) / RATE + rng.uniform(0.15, 0.6)
    if rng.uniform() < 0.8:
        parts.append((says(rng, second, rng.uniform(0.25, 1.3)), at, rng.uniform(0.5, 0.8)))
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.30), 1500.0, 1.1), fade_out=0.25, vary=1.5)


def auction_cough(rng):
    """Into a sleeve."""
    parts, at = [], 0.0
    for k in range(int(rng.integers(1, 3))):
        long = rng.uniform(0.16, 0.24)
        n = samples(long)
        air = noise(rng, long, 260.0, 1500.0, tilt=-2.0)[:n] * decay(n, long * 0.7, 0.004)
        x = np.linspace(0.0, 1.0, n)
        chest = syllable(rng, long, 150.0 * (1.0 - 0.35 * x), [(520.0, 180.0, 1.0), (1150.0, 260.0, 0.5)], tilt=0.9, breath=0.4, attack=0.004, hold=0.35)
        parts += [(unit(air), at, 0.5 * 0.8 ** k), (unit(chest), at + 0.004, 0.55 * 0.8 ** k)]
        at += long + rng.uniform(0.10, 0.20)
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.28), 1500.0, 1.1), fade_out=0.15, vary=1.5)


def hammer(rng):
    """A small hammer of birch on a block of birch. Hard and short, and then the hall is quieter than it was."""
    pitch = rng.uniform(0.97, 1.04)
    wood = modes(rng, 0.16, [(612.0 * pitch, 0.050, 1.0), (1010.0 * pitch, 0.034, 0.8), (1675.0 * pitch, 0.020, 0.6), (2790.0 * pitch, 0.010, 0.35), (212.0, 0.070, 0.7)], spread=0.012)
    face = burst(rng, 0.005, 700.0, 6500.0, 0.0032)
    under = modes(rng, 0.25, [(96.0, 0.12, 1.0), (143.0, 0.09, 0.6)])       # the pallet she stands on answers
    back = rng.uniform(0.072, 0.095)
    parts = [(face, 0.0, 0.8), (wood, 0.0004, 1.0), (under, 0.002, 0.45), (wood * 0.9, back, 0.16), (wood, back * 1.6, 0.05)]
    return base.finish(room(rng, mix(parts), wet=0.24, size=0.34, dark=2600.0), rng.uniform(-4.0, -3.0), fade_out=0.08)


def carpet(rng, weight=1.0):
    """A shoe on carpet tiles laid straight on concrete: no click at all, a dull heel, and the pile that brushes the sole."""
    pitch, roll = rng.uniform(0.86, 1.14), rng.uniform(0.11, 0.17)
    return mix([(burst(rng, 0.05, 55.0 * pitch, 230.0 * pitch, 0.036), 0.0, 1.0 * weight), (modes(rng, 0.06, [(112.0 * pitch, 0.040, 0.8), (188.0 * pitch, 0.022, 0.3)]), 0.001, 0.6 * weight),
                (grains(rng, roll + 0.05, 1500.0, 0.006, 380.0, 1900.0, shape=lambda a: 0.2 + 0.8 * (1.0 - abs(2.0 * a - 1.0))), 0.012, rng.uniform(0.10, 0.17)),
                (burst(rng, 0.035, 80.0 * pitch, 330.0 * pitch, 0.026), roll, 0.42 * weight)])


STEP_UNDER = -5.0      # carpet is quieter than concrete


def carpet_step(rng):
    return as_event(rng, lowpass(hall(rng, carpet(rng), wet=0.10), 2400.0, 1.1), fade_out=0.04, vary=1.0) * 10.0 ** (STEP_UNDER / 20.0)


def carpet_crowd(rng):
    """Eight people who come nearer, or leave: shoes on carpet, and coats."""
    parts = []
    for k in range(9):
        at, step = rng.uniform(0.0, 0.8), rng.uniform(0.50, 0.68)
        for i in range(int(rng.integers(2, 6))):
            if at > 2.7:
                break
            parts.append((carpet(rng, rng.uniform(0.5, 1.1)), at, rng.uniform(0.25, 0.9)))
            at += step * rng.uniform(0.93, 1.08)
    for k in range(6):
        long = rng.uniform(0.25, 0.5)
        n = samples(long)
        coat = grains(rng, long, 700.0, 0.010, 500.0, 2600.0)[:n]
        parts.append((unit(coat) * ease(len(coat), long * 0.4, long * 0.4), rng.uniform(0.0, 2.2), rng.uniform(0.010, 0.028)))
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.22), 2300.0, 1.0), fade_out=0.35, vary=0.8)


def jocke_breath(rng):
    """He breathes out through his nose. It is all he says about it."""
    long = rng.uniform(0.62, 0.80)
    n = samples(long)
    swell = line(n, [[0.0, 0.0], [0.07, 1.0], [0.24, 0.62], [long * 0.8, 0.2], [long, 0.0]])
    flutter = np.clip(1.0 + 0.35 * wander(rng, long, 24.0, n), 0.3, 1.8)
    low, high = noise(rng, long, 380.0, 900.0, order=1.6)[:n], noise(rng, long, 1300.0, 2700.0, order=1.8, tilt=-2.0)[:n]
    out = (unit(low) * 0.55 + unit(high) * 0.75 * line(n, [[0.0, 1.0], [long, 0.3]])) * swell * flutter
    return as_event(rng, hall(rng, out, wet=0.07), fade_out=0.08, vary=0.8)


# ---------------------------------------------------------------------------
# What the player does there

def steel_door(rng, opening):
    """The door to the yard: 60 kilos of plate on three hinges, with a rubber list all round it."""
    sheet = modes(rng, 0.9, [(58.0, 0.30, 1.0), (91.0, 0.24, 0.8), (137.0, 0.20, 0.5), (238.0, 0.13, 0.35), (402.0, 0.09, 0.2), (715.0, 0.05, 0.10)])
    if opening:
        parts = [(lever(rng, 0.82), 0.0, 0.8), (burst(rng, 0.03, 140.0, 900.0, 0.022), 0.13, 0.7), (sheet, 0.14, 0.28),
                 (grains(rng, 0.10, 900.0, 0.008, 300.0, 1600.0), 0.14, 0.35),         # the list lets go of the frame
                 (hinge(rng, rng.uniform(0.55, 0.75), 38.0, 72.0, rising=True), 0.26, 0.16)]
    else:
        at = 0.52
        parts = [(hinge(rng, 0.42, 44.0, 78.0, rising=False), 0.0, 0.12), (sheet, at, 1.0), (burst(rng, 0.045, 60.0, 420.0, 0.035), at, 0.9),
                 (burst(rng, 0.006, 800.0, 3800.0, 0.005), at + 0.012, 0.35), (lever(rng, 0.78), at + 0.02, 0.6)]
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.20), 3600.0, 1.0), fade_out=0.15, vary=0.8)


def server_bay(rng):
    """The catch gives, a tray of thin steel comes out in its rails, and stops. There is no weight in it, and that is heard."""
    slide = rng.uniform(0.32, 0.42)
    n = samples(slide)
    runs = grains(rng, slide, 900.0, 0.005, 1100.0, 5200.0, shape=lambda a: 0.4 + 0.6 * np.sin(np.pi * a))[:n]
    ring = noise(rng, slide, 620.0, 1500.0, tilt=-1.0)[:n] * (0.6 + 0.4 * np.sin(2 * np.pi * 47.0 * np.arange(n) / RATE))
    stop = modes(rng, 0.22, [(890.0, 0.07, 1.0), (1530.0, 0.05, 0.8), (2380.0, 0.035, 0.6), (3920.0, 0.02, 0.35)])
    parts = [(burst(rng, 0.004, 1600.0, 7000.0, 0.003), 0.0, 0.9), (modes(rng, 0.04, [(2100.0, 0.012, 0.7), (3400.0, 0.008, 0.5)]), 0.0005, 0.6),
             (unit(runs) * ease(n, 0.03, 0.04), 0.12, 0.10), (unit(ring) * ease(n, 0.05, 0.05), 0.12, 0.05), (stop, 0.12 + slide, 0.55), (burst(rng, 0.008, 300.0, 2000.0, 0.006), 0.12 + slide, 0.5)]
    return as_event(rng, hall(rng, mix(parts), wet=0.12), fade_out=0.06, vary=0.8)


def charger_box(rng):
    """Forty chargers in a carton, turned over with one hand: hard plastic against hard plastic, and leads that will not let go of each other."""
    parts = []
    for turn in range(int(rng.integers(3, 5))):
        at = 0.32 * turn + rng.uniform(0.0, 0.10)
        for k in range(int(rng.integers(4, 9))):
            hz = rng.uniform(420.0, 1150.0)
            knock = mix([(modes(rng, 0.05, [(hz, 0.016, 1.0), (hz * 1.9, 0.010, 0.6), (hz * 3.1, 0.006, 0.3)]), 0.0, 1.0), (burst(rng, 0.003, 900.0, 5000.0, 0.002), 0.0, 0.5)])
            parts.append((knock, at + rng.uniform(0.0, 0.26), rng.uniform(0.2, 1.0)))
        long = rng.uniform(0.22, 0.36)
        parts.append((grains(rng, long, 520.0, 0.009, 500.0, 2800.0, shape=lambda a: np.sin(np.pi * a)), at, 0.30))
    parts.append((burst(rng, 0.05, 90.0, 420.0, 0.04), 0.32 * 3, 0.5))      # the carton
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.12), 5200.0, 1.0), fade_out=0.06, vary=1.0)


def boot_thing(rng):
    """Something set down in the back of a car: felt over thin steel, and the springs that give."""
    drop = [(burst(rng, 0.06, 50.0, 260.0, 0.050), 0.0, 1.0), (modes(rng, 0.35, [(64.0, 0.16, 1.0), (118.0, 0.10, 0.6), (205.0, 0.06, 0.3)]), 0.001, 0.8), (burst(rng, 0.02, 300.0, 1400.0, 0.014), 0.0, 0.25)]
    push = rng.uniform(0.18, 0.28)
    drop.append((grains(rng, push, 900.0, 0.009, 260.0, 1500.0, shape=lambda a: np.sin(np.pi * a) ** 0.6), 0.16, 0.22))
    drop.append((hinge(rng, 0.20, 60.0, 95.0, rising=False), 0.05, 0.05))
    return as_event(rng, lowpass(mix(drop), 2600.0, 1.1), fade_out=0.06, vary=1.0)


def adding_machine(rng):
    """The keys have been pressed already. The motor goes round once for each row, the figures are struck, and the strip is torn off."""
    parts, at = [], 0.0
    rows = int(rng.integers(4, 6))
    for k in range(rows):
        turn = rng.uniform(0.165, 0.185)
        n = samples(turn)
        gear = grains(rng, turn, 700.0, 0.004, 500.0, 2600.0)[:n]
        whirr = np.sin(2 * np.pi * np.cumsum(line(n, [[0.0, 90.0], [turn * 0.4, 190.0], [turn, 120.0]])) / RATE)
        strike = mix([(modes(rng, 0.06, [(310.0, 0.030, 1.0), (760.0, 0.016, 0.8), (1480.0, 0.010, 0.5), (2600.0, 0.006, 0.25)], spread=0.04), 0.0, 1.0), (burst(rng, 0.007, 500.0, 4200.0, 0.005), 0.0, 0.8)])
        parts += [(unit(gear) * ease(n, 0.02, 0.03), at, 0.06), (whirr * ease(n, 0.03, 0.04), at, 0.05), (strike, at + turn * 0.55, rng.uniform(0.75, 1.0)), (strike * 0.5, at + turn * 0.55 + 0.012, 0.4)]
        at += turn + rng.uniform(0.02, 0.05)
    tear = rng.uniform(0.16, 0.22)
    parts.append((grains(rng, tear, 1500.0, 0.003, 1400.0, 7000.0, shape=lambda a: 0.4 + 0.6 * a), at + 0.16, 0.42))
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.12), 5600.0, 1.0), fade_out=0.05, vary=0.6)


def cash_box(rng):
    """The lid of a tin box, coins in a tray of plastic, and the lid again."""
    def lid(shut):
        return mix([(modes(rng, 0.16, [(820.0, 0.05, 1.0), (1390.0, 0.04, 0.7), (2270.0, 0.03, 0.5), (3600.0, 0.016, 0.3), (330.0, 0.05, 0.6)]), 0.0, 1.0), (burst(rng, 0.006, 700.0, 4500.0, 0.005), 0.0, 0.7 if shut else 0.3)])
    parts = [(lid(False), 0.0, 0.35)]
    at = 0.24
    for k in range(int(rng.integers(3, 6))):
        hz = rng.uniform(3600.0, 6200.0)
        parts.append((modes(rng, 0.10, [(hz, 0.045, 1.0), (hz * 1.53, 0.03, 0.5)]), at, rng.uniform(0.05, 0.13)))
        at += rng.uniform(0.03, 0.11)
    parts.append((lid(True), at + 0.20, 0.9))
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.12), 6500.0, 1.0), fade_out=0.06, vary=0.6)


# ---------------------------------------------------------------------------
# What comes home

def coffee_machine(rng):
    """An office machine, one button: the mill, a clank when the piston goes up, the pump against the coffee, two thin jets into a cup that
    fills, and the last drops when nobody is waiting any longer."""
    mill, pump, start = rng.uniform(1.7, 2.1), rng.uniform(5.2, 6.2), 0.12
    n = samples(mill)
    speed = heavy(line(n, [[0.0, 1.0], [mill - 0.25, 1.0], [mill - 0.2, 0.0], [mill, 0.0]]), 0.09, 0.10)
    phase = 2 * np.pi * np.cumsum(112.0 * speed * (1.0 + 0.03 * wander(rng, mill, 14.0, n))) / RATE
    motor = sum(level * np.sin(k * phase + k) for k, level in ((1, 0.6), (2, 1.0), (3, 0.5), (5, 0.35), (8, 0.16))) * speed
    beans = grains(rng, mill, 1300.0, 0.005, 700.0, 4200.0)[:n] * speed
    parts = [(burst(rng, 0.004, 900.0, 4000.0, 0.003), 0.0, 0.4), (motor, start, 0.24), (unit(beans), start, 0.24)]
    at = start + mill + 0.10
    parts += [(modes(rng, 0.20, [(170.0, 0.07, 1.0), (410.0, 0.04, 0.7), (930.0, 0.02, 0.4)]), at, 0.9), (burst(rng, 0.02, 200.0, 1600.0, 0.014), at, 0.5)]
    at += 0.45
    m = samples(pump)
    t = np.arange(m) / RATE
    press = line(m, [[0.0, 0.0], [0.12, 0.7], [1.1, 1.0], [pump - 0.3, 0.92], [pump, 0.0]])
    hum = sum(level * np.sin(2 * np.pi * 50.0 * k * t + k * 1.7) for k, level in ((1, 0.5), (2, 1.0), (3, 0.45), (4, 0.4), (6, 0.22), (9, 0.10))) * press * (1.0 + 0.08 * wander(rng, pump, 2.0, m))
    parts.append((hum, at, 0.20))
    # The jets begin when the coffee is wet through, and sound higher as the cup fills.
    pours = pump - 1.2
    p = samples(pours)
    thin = unit(noise(rng, pours, 700.0, 2600.0, order=1.6, tilt=-1.5)[:p]) * np.clip(1.0 + 0.5 * wander(rng, pours, 22.0, p), 0.2, 2.0)
    parts.append((thin * ease(p, 0.5, 0.7), at + 1.2, 0.060))
    for k in range(int(pours * 26)):
        when = rng.uniform(0.0, pours)
        hz = (520.0 + 620.0 * when / pours) * rng.uniform(0.8, 1.35)
        parts.append((modes(rng, 0.035, [(hz, 0.016, 1.0)]), at + 1.2 + when, rng.uniform(0.02, 0.09)))
    at += pump
    parts.append((modes(rng, 0.16, [(150.0, 0.06, 1.0), (380.0, 0.03, 0.5)]), at + 0.18, 0.6))
    drip = at + 0.3
    for k in range(int(rng.integers(4, 7))):
        hz = rng.uniform(980.0, 1300.0)
        parts.append((modes(rng, 0.05, [(hz, 0.022, 1.0), (hz * 1.6, 0.010, 0.3)]), drip, 0.16 * 0.85 ** k))
        drip += rng.uniform(0.16, 0.24) * (1.25 ** k)
    return as_event(rng, lowpass(hall(rng, mix(parts), wet=0.10), 5200.0, 1.0), fade_out=0.2, vary=0.5)


def coffee_sip(rng):
    """Hot coffee, drawn in with some air so that it can be drunk at all, and swallowed. Nobody is meant to hear it."""
    long = rng.uniform(0.34, 0.48)
    n = samples(long)
    draws = line(n, [[0.0, 0.0], [0.05, 0.45], [long * 0.65, 1.0], [long - 0.03, 0.7], [long, 0.0]])
    # The surface trembles against the lip: many small gulps of air, not one even stream.
    trembles = np.clip(1.0 + 0.9 * wander(rng, long, 44.0, n), 0.05, 2.4)
    wet = unit(noise(rng, long, 820.0, 2300.0, order=1.7)[:n]) * 0.7 + unit(noise(rng, long, 2600.0, 5200.0, order=1.6, tilt=-2.0)[:n]) * 0.32
    parts = [(wet * draws * trembles, 0.0, 0.55), (grains(rng, long, 170.0, 0.006, 500.0, 1500.0, shape=lambda a: a), 0.0, 0.20)]
    at = long + rng.uniform(0.16, 0.26)
    parts += [(modes(rng, 0.10, [(168.0, 0.026, 1.0), (330.0, 0.014, 0.5)]), at, 0.30), (burst(rng, 0.010, 250.0, 1300.0, 0.008), at, 0.12),
              (modes(rng, 0.10, [(121.0, 0.034, 1.0), (262.0, 0.018, 0.4)]), at + rng.uniform(0.10, 0.14), 0.36)]
    return as_event(rng, lowpass(room(rng, mix(parts), wet=0.05, size=0.2, dark=2400.0), 4800.0, 1.0), fade_out=0.06, vary=1.0)


ROOM = [("auction_fan", 721, 1, auction_fan)]
LONG = [("auction_murmur", 722, 9, auction_murmur), ("auction_cough", 723, 3, auction_cough), ("carpet_crowd", 724, 2, carpet_crowd), ("coffee_machine", 725, 2, coffee_machine)]
HANDS = [("hammer", 731, 4, hammer), ("carpet_step", 732, 8, carpet_step), ("jocke_breath", 733, 3, jocke_breath), ("steel_door_open", 734, 2, lambda rng: steel_door(rng, True)),
         ("steel_door_shut", 735, 2, lambda rng: steel_door(rng, False)), ("server_bay", 736, 2, server_bay), ("charger_box", 737, 3, charger_box), ("boot_thing", 738, 3, boot_thing),
         ("adding_machine", 739, 2, adding_machine), ("cash_box", 740, 2, cash_box), ("coffee_sip", 741, 4, coffee_sip)]


def build(only=None):
    written = []
    for kind in (ROOM, LONG, HANDS):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                sig = maker(np.random.default_rng([SEED, seed, take]))
                called = name if takes == 1 else "%s_%d" % (name, take)
                if kind is ROOM:
                    write_half(called, sig, loop=True)
                elif kind is LONG:
                    write_half(called, sig)
                else:
                    base.write(called, sig)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("AUCTION_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
