"""Synthesise January into assets/sounds/: the voices of those who wrote the two letters and of those who are met in the home, what is heard in the home, and
the tape measure and the pad.

Run from the project root:
    python tools/audio/make_spring_sounds.py                write every file
    python tools/audio/make_spring_sounds.py --verify       also print levels and check the ends
    python tools/audio/make_spring_sounds.py --only voice_manager
"""
import sys

import numpy as np

import make_sounds as base
from make_auction_sounds import says
from make_place_sounds import ease, lever, line, on_the_phone, spoken, syllable
from make_room_sounds import as_event, as_loop, tone, unit, wander, write_half
from make_sawmill_sounds import room
from make_sounds import RATE, SEED, burst, decay, grains, lowpass, mix, modes, noise, samples


def said(rng, seconds, pitch, bend, formants, **how):
    """One syllable. `bend` is where its pitch begins and ends, as parts of `pitch`."""
    x = np.linspace(0.0, 1.0, samples(seconds))
    return syllable(rng, seconds, pitch * (bend[0] + (bend[1] - bend[0]) * x), formants, **how)


def voice_manager(rng, take):
    """Inger Stavling: a middle voice, quick and level, and every syllable is finished before the next. She has said it before."""
    out = said(rng, rng.uniform(0.060, 0.076), 204.0 * rng.uniform(0.97, 1.04), (1.03, 0.95), [(560.0, 120.0, 1.0), (1700.0, 220.0, 0.85), (2650.0, 330.0, 0.34)],
               tilt=0.90, breath=0.030, attack=0.004, hold=0.50, shake=0.05)
    return spoken(rng, out, fade_out=0.011)


def voice_lagerlund(rng, take):
    """Sixten Lagerlund: light for a man, slow, with a lift in the middle, as one who listens to clocks while talking."""
    seconds = rng.uniform(0.098, 0.126)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 163.0 * rng.uniform(0.95, 1.05) * (0.97 + 0.09 * np.sin(np.pi * x))
    out = syllable(rng, seconds, pitch, [(500.0, 110.0, 1.0), (1320.0, 180.0, 0.60), (2450.0, 300.0, 0.30)], tilt=1.0, breath=0.055, attack=0.012, hold=0.55, shake=0.10)
    return spoken(rng, out, fade_out=0.022)


def voice_night_nurse(rng, take):
    """The night nurse: low and soft, after nine hours, and nobody is to be woken."""
    out = said(rng, rng.uniform(0.084, 0.106), 171.0 * rng.uniform(0.96, 1.04), (1.02, 0.90), [(520.0, 120.0, 1.0), (1380.0, 200.0, 0.50), (2500.0, 330.0, 0.18)],
               tilt=1.05, breath=0.10, attack=0.012, hold=0.45, shake=0.07)
    return spoken(rng, out, fade_out=0.020)


def voice_electrician(rng, take):
    """The man in the armchair: old, broad and a little rough, with a hard end to each of them."""
    out = said(rng, rng.uniform(0.088, 0.112), 109.0 * rng.uniform(0.95, 1.06), (1.06, 0.92), [(560.0, 130.0, 1.0), (1080.0, 180.0, 0.75), (2300.0, 320.0, 0.22)],
               tilt=0.92, breath=0.075, attack=0.005, hold=0.55, shake=0.20)
    return spoken(rng, out, fade_out=0.013)


def voice_aunt(rng, take):
    """The woman who takes the player for her nephew: high, thin and glad."""
    seconds = rng.uniform(0.080, 0.104)
    x = np.linspace(0.0, 1.0, samples(seconds))
    pitch = 236.0 * rng.uniform(0.92, 1.09) * (0.95 + 0.12 * np.sin(np.pi * 0.8 * x))
    out = syllable(rng, seconds, pitch, [(590.0, 130.0, 1.0), (1850.0, 250.0, 0.60), (2900.0, 360.0, 0.26)], tilt=0.98, breath=0.085, attack=0.009, hold=0.46, shake=0.26)
    return spoken(rng, out, fade_out=0.018)


def rung(maker):
    """The same voice at the other end of a call."""
    return lambda rng, take: on_the_phone(rng, maker(rng, take))


VOICES = [("voice_manager", 811, 7, voice_manager), ("voice_lagerlund", 817, 7, voice_lagerlund), ("voice_manager_phone", 812, 7, rung(voice_manager)), ("voice_lagerlund_phone", 813, 7, rung(voice_lagerlund)),
          ("voice_night_nurse", 814, 7, voice_night_nurse), ("voice_electrician", 815, 7, voice_electrician), ("voice_aunt", 816, 7, voice_aunt)]


# ---------------------------------------------------------------------------
# What is heard in the home

def indoors(rng, sig, wet=0.14, dark=2600.0):
    """A house from 1974: linoleum, plasterboard and curtains."""
    return room(rng, sig, wet=wet, size=0.16, dark=dark)


def fridge_hum(rng):
    """The kitchen's fridge: fifty times a second and what it makes the door hum. No hiss."""
    seconds = 37.0
    out = np.zeros(samples(seconds))
    for hz, level in ((50.0, 0.55), (100.0, 1.0), (150.0, 0.35), (200.0, 0.42), (300.0, 0.16), (400.0, 0.08)):
        out = out + level * tone(rng, seconds, hz, 0.0015) * (1.0 + 0.16 * wander(rng, seconds, 0.3))
    return as_loop(out + 0.05 * unit(noise(rng, seconds, 90.0, 420.0, order=1.4, tilt=-3.0)))


def tv_talk(rng):
    """Morning television in the next room. Two who agree about something in a kitchen, through one small loudspeaker."""
    first, second = rng.uniform(104.0, 124.0), rng.uniform(186.0, 218.0)
    parts, at = [], 0.0
    for k in range(int(rng.integers(2, 5))):
        long = rng.uniform(0.7, 2.4)
        parts.append((says(rng, first if k % 2 == 0 else second, long), at, rng.uniform(0.75, 1.0)))
        at += long + rng.uniform(0.15, 0.5)
    box = mix(parts)
    box = box - lowpass(box, 260.0, 1.2)          # there is no bass in it
    return as_event(rng, indoors(rng, lowpass(box, 2100.0, 1.1), wet=0.24), fade_out=0.2, vary=1.0)


def chirp(rng, low, high, seconds, up):
    x = np.linspace(0.0, 1.0, samples(seconds))
    way = low + (high - low) * (x if up else 1.0 - x) + rng.uniform(60.0, 160.0) * np.sin(2 * np.pi * rng.uniform(28.0, 44.0) * x * seconds)
    phase = 2.0 * np.pi * np.cumsum(way) / RATE
    return (np.sin(phase) + 0.22 * np.sin(2.0 * phase + 0.4)) * np.sin(np.pi * x) ** 0.7


def budgie_row(rng, length):
    parts, at = [], 0.0
    while at < length:
        if rng.uniform() < 0.24:                   # the dry rattle, when somebody is in the way
            pulses = int(rng.integers(5, 10))
            for k in range(pulses):
                parts.append((burst(rng, 0.012, 2300.0, 6200.0, 0.007), at, 0.42))
                at += rng.uniform(0.024, 0.031)
        else:
            low = rng.uniform(2300.0, 3000.0)
            seconds = rng.uniform(0.045, 0.110)
            parts.append((chirp(rng, low, low + rng.uniform(500.0, 1500.0), seconds, rng.uniform() < 0.6), at, rng.uniform(0.35, 1.0)))
            at += seconds
        at += rng.uniform(0.03, 0.10) if rng.uniform() < 0.7 else rng.uniform(0.18, 0.42)
    return mix(parts)


def budgie(rng):
    """The budgerigar in the day room, talking to its mirror."""
    return as_event(rng, indoors(rng, lowpass(budgie_row(rng, rng.uniform(0.8, 2.2)), 5200.0, 1.0), wet=0.22, dark=3600.0), fade_out=0.12, vary=1.5)


def budgie_near(rng):
    return as_event(rng, indoors(rng, budgie_row(rng, rng.uniform(0.5, 1.0)), wet=0.09, dark=4200.0), fade_out=0.08, vary=0.8)


def clock_second(rng):
    """The wall clock. One second of it."""
    pitch = rng.uniform(0.98, 1.03)
    out = mix([(burst(rng, 0.004, 1300.0, 5200.0, 0.0022), 0.0, 0.7), (modes(rng, 0.04, [(870.0 * pitch, 0.012, 0.6), (2140.0 * pitch, 0.007, 0.5)]), 0.0003, 0.8)])
    return as_event(rng, indoors(rng, out, wet=0.16), fade_out=0.03, vary=0.5)


def lift_goes(rng):
    """The doors shut, the pump under the floor takes hold, and it goes up."""
    at = rng.uniform(1.15, 1.3)
    long = 3.4
    n = samples(long)
    slide = noise(rng, 1.0, 160.0, 1100.0, tilt=-2.5)[:samples(1.0)] * ease(samples(1.0), 0.25, 0.2)
    pump = sum(level * tone(rng, long, hz, 0.004) for hz, level in ((48.0, 0.8), (96.0, 1.0), (192.0, 0.45), (288.0, 0.22), (576.0, 0.07)))[:n] * line(n, [[0.0, 0.0], [0.25, 1.0], [1.6, 0.7], [long, 0.0]])
    parts = [(unit(slide), 0.0, 0.16), (modes(rng, 0.25, [(92.0, 0.10, 1.0), (171.0, 0.07, 0.7), (420.0, 0.03, 0.3)]), 0.98, 0.7), (burst(rng, 0.008, 500.0, 3000.0, 0.006), 0.99, 0.3), (unit(pump), at, 0.22)]
    return as_event(rng, lowpass(indoors(rng, mix(parts), wet=0.2), 1900.0, 1.1), fade_out=0.4, vary=0.4)


def door_bell(rng):
    """Two plates in a box on the wall: one when it is pressed, the other when it is let go."""
    parts, at = [], 0.0
    for hz in (659.0, 523.0):
        parts.append((modes(rng, 1.3, [(hz, 0.42, 1.0), (hz * 2.76, 0.16, 0.30), (hz * 5.4, 0.05, 0.12)], spread=0.002), at, 0.9))
        parts.append((burst(rng, 0.005, 900.0, 4200.0, 0.004), at, 0.28))
        at += rng.uniform(0.30, 0.38)
    return as_event(rng, indoors(rng, mix(parts), wet=0.18), fade_out=0.4, vary=0.4)


# ---------------------------------------------------------------------------
# What the player does there

def tape_ticks(rng, seconds, first, last):
    """A steel tape through its mouth. `first` and `last`: how many times a second it catches on the edge."""
    parts, at = [], 0.0
    while at < seconds:
        rate = first + (last - first) * at / seconds
        parts.append((modes(rng, 0.012, [(rng.uniform(2300.0, 3300.0), 0.004, 1.0), (rng.uniform(4200.0, 6100.0), 0.0025, 0.5)]), at, rng.uniform(0.15, 0.6)))
        at += rng.uniform(0.6, 1.4) / rate
    return mix(parts)


def tape_slide(rng, seconds, rise, fall, first, last):
    n = samples(seconds)
    steel = noise(rng, seconds, 1700.0, 6800.0, tilt=-1.0)[:n] * np.clip(0.8 + 0.4 * wander(rng, seconds, 9.0, n), 0.2, 1.6)
    return mix([(unit(steel) * ease(n, rise, fall), 0.0, 0.13), (tape_ticks(rng, seconds * 0.94, first, last), 0.0, 0.55)])


def tape_pull(rng):
    seconds = rng.uniform(0.55, 0.75)
    return as_event(rng, indoors(rng, tape_slide(rng, seconds, 0.10, 0.2, 60.0, 34.0), wet=0.07), fade_out=0.05, vary=0.8)


def tape_tight(rng):
    """It lifts from the floor, sings once and is straight."""
    hz = rng.uniform(225.0, 270.0)
    ring = modes(rng, 0.5, [(hz, 0.13, 1.0), (hz * 2.02, 0.08, 0.6), (hz * 3.05, 0.05, 0.4), (hz * 6.9, 0.02, 0.3)], spread=0.004)
    return as_event(rng, indoors(rng, mix([(tape_slide(rng, 0.24, 0.03, 0.08, 90.0, 60.0), 0.0, 0.7), (burst(rng, 0.006, 900.0, 5000.0, 0.004), 0.23, 0.6), (ring, 0.232, 0.5)]), wet=0.10), fade_out=0.12, vary=0.6)


def tape_wind(rng):
    """Wound in with the little crank."""
    seconds = rng.uniform(1.0, 1.2)
    parts = [(tape_slide(rng, seconds, 0.08, 0.10, 70.0, 130.0), 0.0, 0.8)]
    at = 0.03
    while at < seconds - 0.05:
        parts.append((mix([(burst(rng, 0.006, 700.0, 3000.0, 0.004), 0.0, 0.5), (modes(rng, 0.04, [(610.0, 0.014, 0.8), (1330.0, 0.009, 0.5)]), 0.0004, 0.6)]), at, rng.uniform(0.35, 0.5)))
        at += rng.uniform(0.165, 0.195)
    return as_event(rng, indoors(rng, mix(parts), wet=0.07), fade_out=0.05, vary=0.6)


def tape_shut(rng):
    """The end of it meets the case."""
    out = mix([(burst(rng, 0.005, 700.0, 4800.0, 0.004), 0.0, 0.9), (modes(rng, 0.09, [(540.0, 0.030, 1.0), (1180.0, 0.020, 0.7), (2650.0, 0.009, 0.4)], spread=0.05), 0.0004, 0.9)])
    return as_event(rng, indoors(rng, out, wet=0.08), fade_out=0.04, vary=0.8)


def page_turn(rng):
    """A page of a pad with a wire at the top: the paper bends, goes over and the holes tick along the wire."""
    seconds = rng.uniform(0.34, 0.44)
    n = samples(seconds)
    t = np.linspace(0.0, 1.0, n)
    swell = np.exp(-0.5 * ((t - 0.45) / 0.20) ** 2)
    swish = noise(rng, seconds, 1300.0, 7000.0, tilt=1.0)[:n] * swell * np.clip(1.0 + 0.5 * wander(rng, seconds, 30.0, n), 0.2, 2.0)
    parts = [(unit(swish), 0.0, 0.16), (burst(rng, 0.03, 220.0, 900.0, 0.022), seconds * 0.86, 0.5)]
    at = 0.04
    for k in range(int(rng.integers(9, 14))):
        parts.append((modes(rng, 0.008, [(rng.uniform(2600.0, 3600.0), 0.003, 1.0)]), at, rng.uniform(0.08, 0.2)))
        at += rng.uniform(0.010, 0.026)
    return as_event(rng, mix(parts), fade_out=0.04, vary=0.8)


def keyboard_thing(rng, down):
    """A keyboard with 105 loose keys, lifted at the front edge, or put down on its rubber feet."""
    parts = []
    for k in range(int(rng.integers(5, 9)) if not down else int(rng.integers(9, 14))):
        parts.append((modes(rng, 0.02, [(rng.uniform(900.0, 1500.0), 0.007, 1.0), (rng.uniform(2300.0, 3300.0), 0.004, 0.5)]), rng.uniform(0.0, 0.16 if not down else 0.05), rng.uniform(0.10, 0.32)))
    if down:
        parts.append((modes(rng, 0.10, [(148.0, 0.035, 1.0), (262.0, 0.025, 0.7), (530.0, 0.014, 0.3)]), 0.0, 1.0))
    else:
        parts.append((grains(rng, 0.14, 420.0, 0.005, 400.0, 2400.0), 0.0, 0.22))
    return as_event(rng, indoors(rng, mix(parts), wet=0.08), fade_out=0.04, vary=0.8)


def door_locked(rng):
    """The handle goes down, and the door stays where it is."""
    thud = modes(rng, 0.14, [(96.0, 0.05, 1.0), (171.0, 0.035, 0.6), (402.0, 0.02, 0.3)])
    return as_event(rng, indoors(rng, mix([(lever(rng, 0.96), 0.0, 0.9), (thud, 0.12, 0.45), (lever(rng, 1.04)[::-1].copy(), 0.26, 0.35)]), wet=0.12), fade_out=0.06, vary=0.6)


def knock(rng, hollow):
    """Two knuckles, three times. Concrete says nothing back. Plasterboard is a drum."""
    parts, at = [], 0.0
    for k in range(3):
        pitch = rng.uniform(0.97, 1.03)
        bone = burst(rng, 0.008, 420.0, 2600.0, 0.005)
        if hollow:
            answer = modes(rng, 0.22, [(118.0 * pitch, 0.075, 1.0), (176.0 * pitch, 0.055, 0.7), (287.0 * pitch, 0.032, 0.4), (455.0 * pitch, 0.018, 0.2)], spread=0.02)
            parts += [(bone, at, 0.35), (answer, at + 0.0006, 1.0)]
        else:
            answer = modes(rng, 0.04, [(760.0 * pitch, 0.007, 0.7), (1420.0 * pitch, 0.004, 0.4)], spread=0.02)
            parts += [(bone, at, 1.0), (answer, at + 0.0004, 0.6)]
        at += rng.uniform(0.17, 0.21)
    return as_event(rng, indoors(rng, mix(parts), wet=0.10 if hollow else 0.06), fade_out=0.06, vary=0.6)


def envelope_lick(rng):
    """The gum on the flap, from one end to the other. Hardly anything is heard."""
    seconds = rng.uniform(0.46, 0.56)
    n = samples(seconds)
    wet = noise(rng, seconds, 420.0, 2300.0, tilt=-2.0)[:n] * np.clip(0.7 + 0.5 * wander(rng, seconds, 14.0, n), 0.1, 1.6) * ease(n, 0.08, 0.16)
    return as_event(rng, mix([(unit(wet), 0.0, 0.5), (grains(rng, seconds * 0.9, 90.0, 0.004, 900.0, 3000.0), 0.02, 0.10)]), fade_out=0.06, vary=0.6)


def envelope_press(rng):
    """The flap goes down, and a thumb goes along it."""
    seconds = rng.uniform(0.26, 0.34)
    n = samples(seconds)
    rub = noise(rng, seconds, 900.0, 5200.0, tilt=-1.0)[:n] * ease(n, 0.05, 0.12)
    return as_event(rng, indoors(rng, mix([(burst(rng, 0.03, 170.0, 900.0, 0.022), 0.0, 0.9), (unit(rub), 0.10, 0.10)]), wet=0.06), fade_out=0.05, vary=0.6)


STEP_UNDER = -3.0


def lino_step(rng):
    """A shoe on linoleum that was waxed on Friday: a soft heel, and now and then the sole lets go of the floor."""
    pitch, roll = rng.uniform(0.90, 1.12), rng.uniform(0.09, 0.14)
    parts = [(burst(rng, 0.040, 65.0 * pitch, 340.0 * pitch, 0.030), 0.0, 1.0), (modes(rng, 0.06, [(134.0 * pitch, 0.030, 0.8), (243.0 * pitch, 0.018, 0.4)]), 0.0006, 0.6),
             (burst(rng, 0.004, 700.0, 2600.0, 0.003), 0.0, 0.16), (burst(rng, 0.030, 95.0 * pitch, 520.0 * pitch, 0.022), roll, 0.45)]
    if rng.uniform() < 0.3:
        x = np.linspace(0.0, 1.0, samples(0.05))
        parts.append((np.sin(2.0 * np.pi * np.cumsum(620.0 + 260.0 * x) / RATE) * np.sin(np.pi * x), roll + 0.03, 0.045))
    return as_event(rng, lowpass(indoors(rng, mix(parts), wet=0.12), 3200.0, 1.0), fade_out=0.04, vary=1.0) * 10.0 ** (STEP_UNDER / 20.0)


ROOM = [("fridge_hum", 831, 1, fridge_hum)]
LONG = [("tv_talk", 832, 9, tv_talk), ("budgie", 833, 8, budgie), ("lift_goes", 834, 2, lift_goes), ("door_bell", 835, 2, door_bell)]
HANDS = [("budgie_near", 841, 4, budgie_near), ("clock_second", 842, 6, clock_second), ("tape_pull", 843, 4, tape_pull), ("tape_tight", 844, 4, tape_tight), ("tape_wind", 845, 3, tape_wind),
         ("tape_shut", 846, 4, tape_shut), ("page_turn", 847, 5, page_turn), ("keyboard_up", 848, 3, lambda rng: keyboard_thing(rng, False)), ("keyboard_down", 849, 3, lambda rng: keyboard_thing(rng, True)),
         ("knock_concrete", 850, 4, lambda rng: knock(rng, False)), ("knock_plaster", 851, 4, lambda rng: knock(rng, True)), ("lino_step", 852, 8, lino_step), ("door_locked", 853, 3, door_locked),
         ("envelope_lick", 854, 3, envelope_lick), ("envelope_press", 855, 3, envelope_press)]


def build(only=None):
    written = []
    for name, seed, takes, maker in VOICES:
        if only not in (None, name):
            continue
        for take in range(1, takes + 1):
            base.write("%s_%d" % (name, take), maker(np.random.default_rng([SEED, seed, take]), take))
        written.append(name)
    for kind in (ROOM, LONG, HANDS):
        for name, seed, takes, maker in kind:
            if only not in (None, name):
                continue
            for take in range(1, takes + 1):
                sig = maker(np.random.default_rng([SEED, seed, take]))
                called = name if takes == 1 else "%s_%d" % (name, take)
                if kind is HANDS:
                    base.write(called, sig)
                else:
                    write_half(called, sig, loop=kind is ROOM)
            written.append(name)
    return written


if __name__ == "__main__":
    names = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("SPRING_SOUNDS wrote %s" % ", ".join(names))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(names) else 0)
