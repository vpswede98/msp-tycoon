"""Synthesise the milestone 1 sounds into assets/sounds/.

Run from the project root:
    python tools/audio/make_sounds.py            write every file
    python tools/audio/make_sounds.py --verify   also print duration, peak, RMS, loudness, DC, loop check
    python tools/audio/make_sounds.py --only voice_high   write one sound and leave the rest

Every sound here is made from scratch: shaped noise bursts, short damped resonances and a
little room. Nothing is sampled. The generator is seeded, so the files are the same on
every run. Each take of a sound differs in timing, pitch and level, so a click never
repeats exactly (see "Sound" in docs/ART_DIRECTION.md).

What the garage sounds like by itself is made in make_room_sounds.py.

Output: 44.1 kHz, 16-bit, mono WAV. Needs numpy.
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sounds")
SEED = 20080124  # a Thursday in late January 2008


# ---------------------------------------------------------------------------
# Building blocks

def samples(seconds):
    return int(round(seconds * RATE))


def band_gain(freqs, low, high, order=2.0):
    """A smooth band-pass curve. low or high may be None."""
    gain = np.ones_like(freqs)
    safe = np.maximum(freqs, 1e-6)
    if low:
        gain *= 1.0 / np.sqrt(1.0 + (low / safe) ** (2.0 * order))
    if high:
        gain *= 1.0 / np.sqrt(1.0 + (safe / high) ** (2.0 * order))
    return gain


def noise(rng, seconds, low=None, high=None, order=2.0, tilt=0.0):
    """Gaussian noise shaped in the frequency domain. tilt is dB per octave around 1 kHz."""
    n = samples(seconds)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    gain = band_gain(freqs, low, high, order)
    if tilt != 0.0:
        gain *= (np.maximum(freqs, 20.0) / 1000.0) ** (tilt / 6.0206)
    out = np.fft.irfft(spectrum * gain, n)
    return out / (np.max(np.abs(out)) + 1e-12)


def decay(n, seconds, attack=0.0003):
    """Fast attack, exponential decay. `seconds` is the time to fall by 60 dB."""
    t = np.arange(n) / RATE
    env = np.exp(-6.908 * t / max(seconds, 1e-5))
    rise = max(1, samples(attack))
    env[:rise] *= np.linspace(0.0, 1.0, rise)
    return env


def burst(rng, length, low, high, fall, order=2.0):
    """A short noise hit: the body of a click."""
    sig = noise(rng, length, low, high, order)
    return sig * decay(len(sig), fall)


def modes(rng, length, partials, spread=0.02):
    """Damped resonances. partials is a list of (frequency, 60 dB decay time, level)."""
    n = samples(length)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for freq, fall, level in partials:
        f = freq * (1.0 + rng.uniform(-spread, spread))
        out += level * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi)) * np.exp(-6.908 * t / fall)
    rise = samples(0.0004)
    out[:rise] *= np.linspace(0.0, 1.0, rise)
    return out


def grains(rng, seconds, rate_hz, grain_s, low, high, shape=None):
    """Many small overlapping noise grains: rustle, grit, scrape. shape(t01) scales density."""
    n = samples(seconds)
    env = np.zeros(n)
    count = max(1, int(seconds * rate_hz))
    for _ in range(count):
        at = rng.uniform(0.0, 1.0)
        if shape is not None and rng.uniform() > shape(at):
            continue
        length = samples(grain_s * rng.uniform(0.4, 1.8))
        start = int(at * (n - length - 1))
        env[start:start + length] += np.hanning(length) * rng.uniform(0.2, 1.0) ** 2
    return noise(rng, seconds, low, high) * env


def mix(parts, tail=0.02):
    """Sum (signal, start time, level) triples into one buffer."""
    end = max(start + len(sig) / RATE for sig, start, _ in parts) + tail
    out = np.zeros(samples(end))
    for sig, start, level in parts:
        at = samples(start)
        out[at:at + len(sig)] += sig * level
    return out


def room(rng, sig, wet=0.12, size=0.06, dark=3500.0):
    """A small hard room: the dry sound plus a short, dull, decaying smear."""
    n = samples(size)
    tail = noise(rng, size, 200.0, dark) * decay(n, size * 0.8, attack=0.002)
    tail[:samples(0.004)] = 0.0  # the first reflection is a few milliseconds away
    smear = np.convolve(sig, tail)
    smear *= np.sqrt(np.mean(sig ** 2) / (np.mean(smear ** 2) + 1e-18)) * np.sqrt(len(sig) / len(smear))
    out = np.zeros(len(smear))
    out[:len(sig)] += sig
    return out + wet * smear * 3.0


def lowpass(sig, cutoff, order=2.0):
    spectrum = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(len(sig), 1.0 / RATE)
    return np.fft.irfft(spectrum * band_gain(freqs, None, cutoff, order), len(sig))


def finish(sig, peak_db, fade_out=0.008, lead=0.002):
    """Remove DC, fade the ends, set the peak level, add a little silence in front."""
    sig = sig - np.mean(sig)
    fade = min(len(sig) // 2, samples(fade_out))
    sig[-fade:] *= np.linspace(1.0, 0.0, fade) ** 2
    rise = samples(0.0005)
    sig[:rise] *= np.linspace(0.0, 1.0, rise)
    sig = sig / (np.max(np.abs(sig)) + 1e-12) * 10.0 ** (peak_db / 20.0)
    return np.concatenate([np.zeros(samples(lead)), sig])


def write(name, sig):
    data = np.clip(np.round(sig * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


# ---------------------------------------------------------------------------
# The room


def add_round(out, sig, at, level):
    """Add a sound to a loop. What runs past the end comes back in at the start."""
    n = len(out)
    start = samples(at) % n
    index = (start + np.arange(len(sig))) % n
    np.add.at(out, index, sig * level)


# The melody on the owner's phone: (step, length in steps, MIDI note). A step is a sixteenth of
# a tune at 150 to the minute. Made up for the game.
RING_STEP = 0.1
RING_TUNE = [(0, 2, 81), (2, 1, 78), (3, 3, 74), (7, 1, 76), (8, 2, 78), (10, 1, 71), (11, 4, 83),
             (16, 2, 81), (18, 1, 78), (19, 3, 74), (23, 1, 73), (24, 2, 76), (26, 1, 69), (27, 4, 80),
             (32, 1, 81), (33, 1, 83), (34, 2, 78), (37, 1, 76), (38, 4, 74)]


def phone_ring(rng):
    """6 s that loops: a mobile from 2006 on a bedside table in the dark. A thin polyphonic tune
    out of a speaker the size of a coin, and the motor that makes the phone walk on the wood."""
    seconds = 6.0
    n = samples(seconds)
    out = np.zeros(n)
    tune = np.zeros(n)
    for step, length, note in RING_TUNE:
        hz = 440.0 * 2.0 ** ((note - 69) / 12.0)
        m = samples(length * RING_STEP + 0.10)
        t = np.arange(m) / RATE
        # Two operators, the way such chips made a bell: bright at first, then nearly a sine.
        tone = np.sin(2 * np.pi * hz * t + 2.6 * np.exp(-t / 0.05) * np.sin(2 * np.pi * hz * 3.0 * t))
        tone += 0.35 * np.sin(2 * np.pi * hz * 0.5 * t + 1.2 * np.exp(-t / 0.08) * np.sin(2 * np.pi * hz * t))
        env = np.minimum(t / 0.003, 1.0) * np.exp(-t / (0.10 + 0.05 * length)) * np.minimum((t[-1] - t) / 0.02, 1.0)
        add_round(tune, tone * env, step * RING_STEP, 1.0)
    spectrum = np.fft.rfft(np.tanh(tune * 1.3))
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    speaker = band_gain(freqs, 750.0, 5200.0, 2.0) * (1.0 + 0.9 * np.exp(-0.5 * ((freqs - 2300.0) / 500.0) ** 2))
    tune = np.fft.irfft(spectrum * speaker, n)
    out += tune / np.max(np.abs(tune)) * 0.80
    # The motor: one second on, one off. Where the phone touches the wood it rattles.
    for at in (0.0, 2.0, 4.0):
        m = samples(1.08)
        t = np.arange(m) / RATE
        spin = np.minimum(t / 0.07, 1.0) * np.minimum((t[-1] - t) / 0.09, 1.0)
        phase = 2 * np.pi * np.cumsum(172.0 * (0.72 + 0.28 * spin) * (1.0 + 0.006 * np.sin(2 * np.pi * 5.3 * t))) / RATE
        wood = np.sin(phase) + 0.55 * np.sin(2 * phase + 0.6) + 0.22 * np.sin(3 * phase + 1.9)
        hop = np.clip(np.sin(phase * 0.5 + 0.4), 0.0, 1.0) ** 14 * (0.6 + 0.4 * np.sin(2 * np.pi * 7.1 * t))
        rattle = noise(rng, 1.08, 700.0, 4200.0)[:m] * hop
        add_round(out, (wood * 0.16 + rattle * 0.55) * spin, at, 0.85)
    # A bedroom: soft things everywhere, so the room says next to nothing back.
    tail = noise(rng, 0.09, 250.0, 2600.0) * decay(samples(0.09), 0.08, attack=0.003)
    padded = np.zeros(n)
    padded[:len(tail)] = tail
    wet = np.fft.irfft(np.fft.rfft(out) * np.fft.rfft(padded), n)
    out = out + wet / np.max(np.abs(wet)) * 0.10
    out -= np.mean(out)
    return out / np.max(np.abs(out)) * 10.0 ** (-7.0 / 20.0)


def phone_line(rng, sig, wet=1.0):
    """What is left of a sound after a telephone: 300 to 3400 Hz, squeezed, coarse, with a little
    of the line's own noise under it for as long as it lasts."""
    band = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(len(sig), 1.0 / RATE)
    out = np.fft.irfft(band * band_gain(freqs, 420.0, 3100.0, 5.0), len(sig))
    out = out / (np.max(np.abs(out)) + 1e-12)
    out = np.tanh(out * 2.4)
    # 8000 samples a second and few steps, as over the radio.
    held = out[(np.arange(len(out)) * 8000 // RATE) * RATE // 8000]
    out = np.round(held * 24.0) / 24.0
    hiss = noise(rng, len(sig) / RATE, 600.0, 3000.0)[:len(out)] * 0.015
    spectrum = np.fft.rfft(out + hiss * wet)
    return np.fft.irfft(spectrum * band_gain(freqs, 380.0, 3400.0, 5.0), len(sig))


def voice_phone(rng, take):
    """Micke from the other end: the same syllable as voice_high_<take>, through a telephone."""
    done = finish(phone_line(rng, voice_high(np.random.default_rng([SEED, VOICE_HIGH_INDEX, take]))), -12.0, fade_out=0.012)
    return done * 10.0 ** ((HIGH_LOUDNESS + 1.0 + rng.uniform(-0.9, 0.9) - loudness(done)) / 20.0)


def phone_pick_up(rng):
    """A hand finds it on the table, drags it off the wood, a soft key, and the line opens."""
    grab_s = rng.uniform(0.16, 0.24)
    hand = burst(rng, 0.06, 120.0, 900.0, 0.05)
    drag = grains(rng, grab_s, 800.0, 0.006, 500.0, 3800.0, shape=lambda a: np.sin(np.pi * a) ** 0.6)
    cloth = noise(rng, 0.40, 500.0, 3200.0) * np.hanning(samples(0.40)) ** 2
    pressed = grab_s + rng.uniform(0.34, 0.46)
    soft_key = mix([(burst(rng, 0.004, 1200.0, 5200.0, 0.003), 0.0, 1.0), (modes(rng, 0.03, [(1650.0, 0.007, 0.6), (740.0, 0.010, 0.5)]), 0.0002, 0.7),
                    (burst(rng, 0.003, 1500.0, 5000.0, 0.002), rng.uniform(0.07, 0.10), 0.4)])
    line_s = 0.55
    line = phone_line(rng, noise(rng, line_s, 400.0, 3000.0)) * np.minimum(np.arange(samples(line_s)) / samples(0.02), 1.0)
    line *= np.linspace(1.0, 0.0, len(line)) ** 1.5
    parts = [(hand, 0.0, 0.7), (drag, 0.03, 0.55), (cloth, grab_s * 0.6, 0.20), (soft_key, pressed, 0.6), (line, pressed + 0.05, 0.05)]
    return finish(room(rng, mix(parts), wet=0.05, size=0.05), rng.uniform(-11.0, -9.0), fade_out=0.06)


def phone_hang_up(rng):
    """The line goes with a tick, a soft key, and the phone is put down on the wood again."""
    drop = phone_line(rng, burst(rng, 0.03, 500.0, 3000.0, 0.006))
    pressed = rng.uniform(0.10, 0.16)
    soft_key = mix([(burst(rng, 0.004, 1100.0, 4800.0, 0.003), 0.0, 1.0), (modes(rng, 0.03, [(1500.0, 0.007, 0.6), (690.0, 0.010, 0.5)]), 0.0002, 0.7)])
    down = pressed + rng.uniform(0.42, 0.60)
    wood = mix([(burst(rng, 0.03, 160.0, 1400.0, 0.022), 0.0, 1.0), (modes(rng, 0.10, [(235.0, 0.045, 0.8), (520.0, 0.028, 0.5), (1320.0, 0.010, 0.3)]), 0.0004, 0.7),
                (burst(rng, 0.010, 400.0, 2600.0, 0.008), rng.uniform(0.035, 0.060), 0.45)])
    return finish(room(rng, mix([(drop, 0.0, 0.22), (soft_key, pressed, 0.45), (wood, down, 0.8)]), wet=0.06, size=0.05), rng.uniform(-11.0, -9.0), fade_out=0.04)


def phone_tone(rng):
    """The other phone rings: the one note a Swedish exchange sends, 425 Hz for a second, heard
    at the ear. How long it is quiet in between is up to whoever plays it."""
    m = samples(1.0)
    t = np.arange(m) / RATE
    tone = np.sin(2.0 * np.pi * 425.0 * t) + 0.10 * np.sin(2.0 * np.pi * 850.0 * t + 0.7)
    tone *= np.minimum(t / 0.012, 1.0) * np.minimum((t[-1] - t) / 0.018, 1.0)
    return finish(phone_line(rng, tone, wet=0.6), -17.0, fade_out=0.02)


def voice_birgit(rng):
    """Birgit, on the telephone at the office: 31 years of cigarillos and of other people's
    receipts. A dry, level alto that grates a little and ends downwards."""
    seconds = rng.uniform(0.066, 0.086)
    said = voice(rng, 196.0, [(640.0, 170.0, 1.0), (1450.0, 260.0, 0.80), (2700.0, 380.0, 0.35)], seconds)
    t = np.arange(len(said)) / RATE
    said = said * (1.0 + 0.32 * np.sin(2.0 * np.pi * rng.uniform(58.0, 74.0) * t + rng.uniform(0.0, 6.0)))
    done = finish(phone_line(rng, said), -13.0, fade_out=0.014)
    return done * 10.0 ** ((LOW_LOUDNESS + rng.uniform(-0.9, 0.9) - loudness(done)) / 20.0)


def rubber_stamp(rng):
    """A wooden stamp out of its tin and down on paper with a bench under it: the rubber gives,
    the handle knocks, and it comes loose again with a small sticky sound."""
    knock = mix([(burst(rng, 0.040, 90.0, 700.0, 0.030), 0.0, 1.0),
                 (modes(rng, 0.12, [(148.0, 0.050, 0.9), (310.0, 0.034, 0.6), (720.0, 0.014, 0.3)]), 0.0006, 0.8),
                 (burst(rng, 0.006, 900.0, 3600.0, 0.004), 0.002, 0.25)])
    rock = burst(rng, 0.030, 140.0, 900.0, 0.022)
    lift = grains(rng, 0.055, 1500.0, 0.004, 900.0, 4200.0, shape=lambda a: (1.0 - a) ** 0.7)
    up = rng.uniform(0.20, 0.27)
    return finish(room(rng, mix([(knock, 0.0, 1.0), (rock, rng.uniform(0.05, 0.08), 0.28), (lift, up, 0.12)]), wet=0.10, size=0.06),
                  rng.uniform(-8.5, -7.0), fade_out=0.03)


def new_mail(rng):
    """The mail program has something: two short notes out of the little speaker in a grey PC."""
    n = samples(0.62)
    out = np.zeros(n)
    for at, hz, level in [(0.0, 659.3, 0.8), (0.115, 987.8, 1.0)]:
        m = n - samples(at)
        t = np.arange(m) / RATE
        note = np.sin(2.0 * np.pi * hz * t + 0.9 * np.exp(-t / 0.05) * np.sin(2.0 * np.pi * hz * 2.0 * t))
        out[samples(at):] += note * np.minimum(t / 0.003, 1.0) * np.exp(-t / 0.13) * level
    spectrum = np.fft.rfft(np.tanh(out * 1.2))
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    small = np.fft.irfft(spectrum * band_gain(freqs, 520.0, 3800.0, 2.0), n)
    return finish(room(rng, small, wet=0.10, size=0.05), -15.0, fade_out=0.08)


def wall_switch(rng):
    """The rocker by the door: a spring that lets go inside a hollow box on a block wall."""
    pitch = rng.uniform(0.92, 1.09)
    give = (burst(rng, 0.006, 500.0, 2500.0, 0.005), 0.0, 0.22)
    at = rng.uniform(0.018, 0.030)
    snap = [(burst(rng, 0.005, 1300.0, 8000.0, 0.003), at, 1.0),
            (modes(rng, 0.07, [(610 * pitch, 0.026, 0.9), (1180 * pitch, 0.018, 0.7), (2350 * pitch, 0.010, 0.5), (240 * pitch, 0.030, 0.5)]), at + 0.0003, 0.9),
            (burst(rng, 0.003, 2000.0, 8000.0, 0.002), at + rng.uniform(0.006, 0.010), 0.35)]
    return finish(room(rng, mix([give] + snap), wet=0.16, size=0.09, dark=3000.0), rng.uniform(-8.5, -6.5))


def torch_click(rng):
    """The slide switch on the torch: a scrape and a small click."""
    pitch = rng.uniform(0.92, 1.1)
    slide = (grains(rng, 0.030, 2200.0, 0.003, 1500.0, 6000.0), 0.0, 0.20)
    click = [(burst(rng, 0.003, 1800.0, 8500.0, 0.002), 0.030, 1.0),
             (modes(rng, 0.03, [(1420 * pitch, 0.009, 0.8), (2900 * pitch, 0.006, 0.6), (4700 * pitch, 0.004, 0.3)]), 0.0303, 0.7)]
    return finish(room(rng, mix([slide] + click), wet=0.08), rng.uniform(-13.0, -11.0))


# When each tube flashes and when it is lit: TUBE_START in game/garage/season_light.gd.
TUBE_FLASHES = (0.12, 0.31, 0.66, 1.02)
TUBE_LIT = (1.28, 1.74)


def tube_start(rng):
    """Two cold tubes: the starters try, glass and tin answer, and the ballast settles."""
    seconds = 3.6
    n = samples(seconds)
    t = np.arange(n) / RATE
    parts = []
    for at in TUBE_FLASHES + TUBE_LIT:
        pitch = rng.uniform(0.94, 1.06)
        loud = 1.0 if at in TUBE_LIT else rng.uniform(0.55, 0.85)
        parts.append((burst(rng, 0.004, 1500.0, 7000.0, 0.003), at, 0.8 * loud))
        parts.append((modes(rng, 0.14, [(1890 * pitch, 0.075, 0.6), (3310 * pitch, 0.045, 0.45), (760 * pitch, 0.050, 0.5), (4900 * pitch, 0.020, 0.2)]), at + 0.0004, 0.5 * loud))
        parts.append((np.sin(2 * np.pi * 100.0 * np.arange(samples(0.07)) / RATE) * np.hanning(samples(0.07)), at, 0.35 * loud))
    hum = np.zeros(n)
    for at in TUBE_LIT:
        rise = np.clip((t - at) / 0.05, 0.0, 1.0) * (0.25 + 0.75 * np.exp(-np.clip(t - at, 0.0, None) / 0.5))
        hum += rise * (np.sin(2 * np.pi * 100.0 * t + at) + 0.4 * np.sin(2 * np.pi * 200.0 * t) + 0.2 * np.sin(2 * np.pi * 400.0 * t))
    parts.append((hum * np.minimum(1.0, (seconds - t) / 1.2), 0.0, 0.10))
    return finish(room(rng, mix(parts), wet=0.12, size=0.08), -14.0, fade_out=0.2)


def garage_door(rng, opening):
    """Forty kilos of sheet steel on two springs: the latch, the rollers, the springs singing."""
    seconds = 2.6 if opening else 2.3
    n = samples(seconds)
    x = np.linspace(0.0, 1.0, n)
    speed = np.sin(np.pi * np.clip(x * 1.08, 0.0, 1.0)) ** 1.3
    roll = noise(rng, seconds, 110.0, 900.0, order=1.5) * speed
    rattle = grains(rng, seconds, 120.0, 0.012, 500.0, 3600.0, shape=lambda a: float(np.sin(np.pi * a)) ** 0.8)
    t = np.arange(n) / RATE
    sing = np.zeros(n)
    for hz in (214.0, 367.0, 583.0):
        glide = hz * (1.0 + (0.22 if opening else -0.16) * x)
        sing += np.sin(2 * np.pi * np.cumsum(glide) / RATE + rng.uniform(0, 6.28)) * (0.6 + 0.4 * np.sin(2 * np.pi * rng.uniform(5.0, 9.0) * t))
    sheet = [(47.0, 0.50, 0.7), (96.0, 0.42, 1.0), (163.0, 0.30, 0.7), (288.0, 0.20, 0.5), (640.0, 0.09, 0.3), (1420.0, 0.05, 0.2)]
    latch = mix([(burst(rng, 0.006, 700.0, 5000.0, 0.005), 0.0, 1.0), (modes(rng, 0.20, [(480.0, 0.07, 0.8), (1130.0, 0.05, 0.6), (2240.0, 0.03, 0.4)]), 0.0005, 0.8)])
    end = seconds - 0.42 if opening else seconds - 0.30
    slam = mix([(burst(rng, 0.05, 60.0, 700.0, 0.045), 0.0, 1.0), (modes(rng, 0.7, sheet, spread=0.05), 0.001, 0.9), (burst(rng, 0.02, 300.0, 2400.0, 0.02), 0.09, 0.3)])
    parts = [(roll, 0.10, 0.50), (rattle, 0.10, 0.28), (sing * speed, 0.10, 0.020), (slam, 0.10 + end, 0.45 if opening else 0.95)]
    parts.append((latch, 0.0, 0.5) if opening else (latch, 0.10 + end + 0.12, 0.5))
    return finish(room(rng, mix(parts), wet=0.22, size=0.13, dark=2400.0), -7.0, fade_out=0.15)


# ---------------------------------------------------------------------------
# The generator: one cylinder, four strokes, 3000 turns a minute. It fires 25 times a second.

def stroke(rng, power=1.0, slow=1.0):
    """One firing: the knock of cold diesel in the iron, the thump out of the pipe, the valves."""
    knock = modes(rng, 0.05, [(820.0, 0.020, 0.6), (1460.0, 0.014, 0.7), (2380.0, 0.010, 0.5), (3650.0, 0.006, 0.28)], spread=0.03)
    crack = burst(rng, 0.008, 900.0, 5200.0, 0.007)
    thump = modes(rng, 0.13 * slow, [(74.0, 0.11 * slow, 1.0), (118.0, 0.085 * slow, 0.8), (205.0, 0.05, 0.5), (340.0, 0.035, 0.3)], spread=0.02)
    puff = burst(rng, 0.045 * slow, 120.0, 900.0, 0.040 * slow)
    valve = burst(rng, 0.004, 1800.0, 6500.0, 0.003)
    return mix([(knock, 0.0, 0.80 * power), (crack, 0.0, 0.55 * power), (thump, 0.004, 0.55 * power), (puff, 0.005, 0.50 * power), (valve, 0.016 * slow, 0.09)], tail=0.0)


def from_the_quiet(loop, within):
    """Turn a loop round so that it goes round where it crosses zero in the stillest place of its
    first `within` seconds: between two strokes, not in the middle of one."""
    reach = samples(0.003)
    around = np.concatenate([loop[-reach:], loop, loop[:reach]])
    level = np.convolve(np.abs(around), np.ones(2 * reach + 1) / (2 * reach + 1), "valid")[:samples(within)]
    crosses = (np.roll(loop, 1) * loop <= 0.0)[:len(level)]
    return np.roll(loop, -int(np.argmin(np.where(crosses, level, np.inf))))


def generator_loop(rng):
    """8 s that loops, 200 strokes and no two alike. Heard from a few metres, in the open."""
    seconds, count = 8.0, 200
    n = samples(seconds)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    hunt = [1.0 + 0.10 * np.sin(2 * np.pi * 3 * i / count) + 0.07 * np.sin(2 * np.pi * 11 * i / count + 1.0) for i in range(count)]
    for i in range(count):
        add_round(out, stroke(rng, hunt[i] * rng.uniform(0.84, 1.12)), i * seconds / count + rng.uniform(-0.0006, 0.0006), 1.0)
    whirr = noise(rng, seconds, 350.0, 2600.0, tilt=-2.0) * (0.8 + 0.2 * np.sin(2 * np.pi * 50.0 * t))   # the cooling fan
    field = np.sin(2 * np.pi * 100.0 * t) + 0.4 * np.sin(2 * np.pi * 300.0 * t + 1.0) + 0.12 * np.sin(2 * np.pi * 600.0 * t)
    out = out / np.max(np.abs(out)) + whirr * 0.10 + field * 0.018
    return out - np.mean(out)


def generator_run(rng):
    out = from_the_quiet(np.tanh(generator_loop(rng) * 2.6), 0.5)
    return out / np.max(np.abs(out)) * 10.0 ** (-6.0 / 20.0)


def generator_run_wall(rng):
    """The same engine from inside, with the door shut: only what goes through sheet steel and
    block. The door itself hums along."""
    out = generator_loop(rng)
    spectrum = np.fft.rfft(out)
    freqs = np.fft.rfftfreq(len(out), 1.0 / RATE)
    wall = band_gain(freqs, 60.0, 330.0, 1.2) * (1.0 + 1.6 * np.exp(-0.5 * ((freqs - 112.0) / 14.0) ** 2)) + 0.03 * band_gain(freqs, 500.0, 1700.0)
    out = from_the_quiet(np.fft.irfft(spectrum * wall, len(out)), 0.5)
    return out / np.max(np.abs(out)) * 10.0 ** (-10.0 / 20.0)


# When the cord is pulled: PULLS and CAUGHT in game/devices/generator_view.gd.
PULLS = (0.25, 1.95, 3.75)
CAUGHT = 4.15


def generator_start(rng):
    """Twice it only turns over. The third time it catches. What follows is generator_run."""
    parts = []
    for number, at in enumerate(PULLS):
        cord_s = 0.27
        m = samples(cord_s)
        run = np.linspace(0.15, 1.0, m)
        zip_noise = noise(rng, cord_s, 700.0, 4200.0)[:m] * run * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * np.cumsum(60.0 + 150.0 * run) / RATE)))
        parts.append((zip_noise, at, 0.22))
        parts.append((grains(rng, 0.40, 140.0, 0.005, 1200.0, 5200.0, shape=lambda a: (1.0 - a) ** 0.5), at + 0.30, 0.10))  # the cord going home
        # Compression without fire: soft, heavy, slower each time.
        when, gap = at + 0.10, 0.085
        for i in range(3 if number < 2 else 2):
            chuff = mix([(burst(rng, 0.07, 70.0, 520.0, 0.065), 0.0, 1.0), (modes(rng, 0.12, [(66.0, 0.10, 0.8), (150.0, 0.05, 0.4)]), 0.0, 0.7), (burst(rng, 0.004, 1200.0, 4500.0, 0.003), 0.02, 0.15)])
            parts.append((chuff, when, 0.42 - 0.08 * i))
            when += gap
            gap *= 1.45
        if number == 1:  # it coughs once and thinks better of it
            parts.append((stroke(rng, 0.8, 1.6), at + 0.44, 0.60))
            parts.append((burst(rng, 0.16, 90.0, 700.0, 0.15), at + 0.60, 0.16))
    # The first strokes of its own. The loop starts under them at CAUGHT.
    when, rate = CAUGHT, 7.0
    while when < CAUGHT + 1.5:
        part = (when - CAUGHT) / 1.5
        parts.append((stroke(rng, 1.15 * rng.uniform(0.8, 1.15), 1.5 - 0.5 * part), when, 0.85 * (1.0 - part) ** 0.7))
        rate = 7.0 + 18.0 * part ** 0.8
        when += 1.0 / rate
    return finish(mix(parts), -5.0, fade_out=0.05)


def generator_stop(rng):
    """The fuel is shut off: it runs down, fires late twice, and rocks on its feet."""
    parts = []
    when, last = 0.0, 1.55
    while when < last:
        part = when / last
        parts.append((stroke(rng, (1.0 - 0.75 * part) * rng.uniform(0.85, 1.1), 1.0 + 0.7 * part), when, 0.85 - 0.35 * part))
        when += 1.0 / (25.0 * (1.0 - part) ** 0.8 + 4.5)
    for at, level in ((1.78, 0.32), (2.12, 0.20)):
        parts.append((mix([(burst(rng, 0.08, 60.0, 420.0, 0.07), 0.0, 1.0), (modes(rng, 0.15, [(58.0, 0.12, 0.8), (132.0, 0.06, 0.4)]), 0.0, 0.7)]), at, level))
    for i in range(5):
        parts.append((modes(rng, 0.05, [(690.0, 0.018, 0.5), (1550.0, 0.010, 0.4)], spread=0.1), 2.18 + 0.07 * i * (1 + 0.2 * i), 0.10 / (1 + i)))
    return finish(mix(parts), -6.0, fade_out=0.10)


def flag_tick(rng):
    """A little flag planted on a device: a dry tick with a thin ring."""
    pitch = rng.uniform(0.85, 1.2)
    ring = modes(rng, 0.16, [(1130 * pitch, 0.060, 0.5), (2310 * pitch, 0.045, 0.8), (3720 * pitch, 0.030, 0.6),
                             (5890 * pitch, 0.018, 0.35), (410 * pitch, 0.050, 0.25)], spread=0.05)
    tick = burst(rng, 0.006, 1500.0, 9000.0, 0.004)
    parts = [(tick, 0.0, 0.9), (ring, 0.0003, 0.7)]
    if rng.uniform() < 0.5:  # sometimes it ticks twice
        parts.append((burst(rng, 0.005, 1800.0, 8000.0, 0.003), rng.uniform(0.05, 0.11), 0.35))
    return finish(room(rng, mix(parts), wet=0.10), rng.uniform(-14.0, -11.0))


# ---------------------------------------------------------------------------
# Hands

def plug_in(rng):
    """RJ45 going home: the latch tab snaps over, then the plug seats."""
    pitch = rng.uniform(0.9, 1.12)
    gap = rng.uniform(0.031, 0.049)
    tab = [(burst(rng, 0.004, 2500.0, 11000.0, 0.0025), 0.0, 1.0),
           (modes(rng, 0.03, [(3250 * pitch, 0.007, 0.8), (5150 * pitch, 0.005, 0.6), (7400 * pitch, 0.004, 0.4)]), 0.0002, 0.6)]
    seat = [(burst(rng, 0.008, 500.0, 4500.0, 0.006), gap, 0.95),
            (modes(rng, 0.06, [(920 * pitch, 0.018, 0.8), (1710 * pitch, 0.014, 0.7), (2630 * pitch, 0.010, 0.45),
                               (185 * pitch, 0.022, 0.5)]), gap + 0.0003, 0.75),
            (burst(rng, 0.003, 3000.0, 9000.0, 0.002), gap + rng.uniform(0.006, 0.011), 0.22)]  # contacts settling
    slide = (grains(rng, gap, 2500.0, 0.003, 1500.0, 6000.0), 0.002, 0.10)
    return finish(room(rng, mix(tab + seat + [slide]), wet=0.10), rng.uniform(-7.5, -5.0))


def plug_out(rng):
    """Tab pressed, plug drawn out: one soft click and a short scrape."""
    pitch = rng.uniform(0.9, 1.12)
    click = [(burst(rng, 0.004, 1800.0, 7000.0, 0.003), 0.0, 0.8),
             (modes(rng, 0.03, [(2100 * pitch, 0.008, 0.7), (3900 * pitch, 0.005, 0.4), (640 * pitch, 0.012, 0.3)]), 0.0002, 0.5)]
    start = rng.uniform(0.018, 0.032)
    length = rng.uniform(0.055, 0.085)
    scrape = (grains(rng, length, 1400.0, 0.004, 1300.0, 6500.0, shape=lambda a: 1.0 - a * 0.7), start, 0.38)
    release = (burst(rng, 0.004, 900.0, 3500.0, 0.004), start + length * rng.uniform(0.85, 1.0), 0.30)
    return finish(room(rng, mix(click + [scrape, release]), wet=0.10), rng.uniform(-11.0, -8.5))


def cable_take(rng):
    """A coiled patch cable lifted off a nail."""
    seconds = rng.uniform(0.42, 0.60)
    rustle = grains(rng, seconds, 260.0, 0.012, 700.0, 7500.0, shape=lambda a: np.sin(np.pi * min(1.0, a * 1.15)) ** 0.7)
    brush = noise(rng, seconds, 300.0, 2200.0) * np.hanning(samples(seconds)) ** 2
    nail = modes(rng, 0.05, [(4400 * rng.uniform(0.9, 1.1), 0.020, 0.7), (6900, 0.012, 0.4)], spread=0.04)
    out = mix([(rustle, 0.0, 1.0), (brush, 0.0, 0.25), (nail, rng.uniform(0.04, 0.10), 0.16),
               (burst(rng, 0.004, 2000.0, 8000.0, 0.003), rng.uniform(0.20, 0.32), 0.30)])  # plug knocks plug
    return finish(room(rng, out, wet=0.10), rng.uniform(-12.0, -9.5), fade_out=0.04)


def cable_drop(rng):
    """A cable put back: a soft landing and the coil settling."""
    thud = burst(rng, 0.05, 140.0, 1300.0, 0.045)
    settle_s = rng.uniform(0.30, 0.42)
    settle = grains(rng, settle_s, 120.0, 0.010, 600.0, 5000.0, shape=lambda a: (1.0 - a) ** 2)
    knock = modes(rng, 0.04, [(2300 * rng.uniform(0.85, 1.15), 0.008, 0.8), (3700, 0.006, 0.5)], spread=0.05)
    out = mix([(thud, 0.0, 1.0), (settle, 0.012, 0.6), (knock, rng.uniform(0.03, 0.07), 0.35),
               (burst(rng, 0.004, 1500.0, 7000.0, 0.003), rng.uniform(0.09, 0.16), 0.25)])
    return finish(room(rng, out, wet=0.12), rng.uniform(-11.0, -8.5), fade_out=0.03)


def key(rng, heavy=False):
    """A membrane keyboard key: down against the dome and the board, then back up."""
    pitch = rng.uniform(0.88, 1.14) * (0.78 if heavy else 1.0)
    hold = rng.uniform(0.085, 0.135) * (1.15 if heavy else 1.0)
    down = [(burst(rng, 0.005, 900.0, 5500.0, 0.004), 0.0, 1.0),
            (modes(rng, 0.07, [(340 * pitch, 0.022, 0.9), (560 * pitch, 0.016, 0.6), (1850 * pitch, 0.008, 0.45),
                               (2900 * pitch, 0.006, 0.30)]), 0.0003, 0.85),
            (burst(rng, 0.012, 120.0, 700.0, 0.012), 0.001, 0.5)]  # the desk under the board
    up = [(burst(rng, 0.004, 1400.0, 7000.0, 0.003), hold, 0.42),
          (modes(rng, 0.04, [(520 * pitch, 0.012, 0.5), (2300 * pitch, 0.006, 0.4), (3600 * pitch, 0.004, 0.25)]), hold + 0.0003, 0.34)]
    parts = down + up
    if heavy:  # the stabiliser bar of a wide key rattles once on each side
        parts.append((burst(rng, 0.003, 2200.0, 8000.0, 0.002), rng.uniform(0.004, 0.009), 0.35))
        parts.append((modes(rng, 0.03, [(1250 * pitch, 0.010, 0.7), (4100, 0.004, 0.3)]), rng.uniform(0.005, 0.010), 0.3))
        parts.append((burst(rng, 0.003, 2200.0, 8000.0, 0.002), hold + rng.uniform(0.004, 0.010), 0.2))
    peak = rng.uniform(-6.5, -5.0) if heavy else rng.uniform(-9.5, -6.5)
    return finish(room(rng, mix(parts), wet=0.09), peak)


def mouse_click(rng):
    """A micro-switch under a thin plastic shell: sharp down, lighter up."""
    pitch = rng.uniform(0.92, 1.1)
    hold = rng.uniform(0.068, 0.105)
    down = [(burst(rng, 0.003, 2000.0, 11000.0, 0.002), 0.0, 1.0),
            (modes(rng, 0.03, [(2250 * pitch, 0.006, 0.8), (4150 * pitch, 0.004, 0.6), (880 * pitch, 0.012, 0.35)]), 0.0002, 0.7)]
    up = [(burst(rng, 0.003, 2500.0, 11000.0, 0.0018), hold, 0.5),
          (modes(rng, 0.02, [(2700 * pitch, 0.005, 0.6), (4800 * pitch, 0.003, 0.4)]), hold + 0.0002, 0.35)]
    return finish(room(rng, mix(down + up), wet=0.08), rng.uniform(-10.5, -8.0))


def paper(rng):
    """A sheet picked up or put down: an airy swish and the sheet buckling."""
    seconds = rng.uniform(0.30, 0.46)
    n = samples(seconds)
    t = np.linspace(0.0, 1.0, n)
    lean = rng.uniform(0.25, 0.6)
    swell = np.exp(-0.5 * ((t - lean) / 0.22) ** 2)
    flutter = 1.0 + 0.45 * noise(rng, seconds, 12.0, 60.0)
    swish = noise(rng, seconds, 1600.0, 11000.0, tilt=1.5) * swell * np.clip(flutter, 0.2, 2.0)
    crackle = grains(rng, seconds, 300.0, 0.003, 2500.0, 12000.0, shape=lambda a: float(np.exp(-0.5 * ((a - lean) / 0.25) ** 2)))
    flop = burst(rng, 0.04, 180.0, 700.0, 0.035)
    out = mix([(swish, 0.0, 1.0), (crackle, 0.0, 0.5), (flop, seconds * rng.uniform(0.55, 0.8), 0.30)])
    return finish(room(rng, out, wet=0.08), rng.uniform(-13.0, -10.0), fade_out=0.04)


def step(rng):
    """A shoe on painted concrete: heel, grit turning under the sole, then the toe."""
    pitch = rng.uniform(0.85, 1.15)
    roll = rng.uniform(0.085, 0.140)
    heel = [(burst(rng, 0.035, 70.0 * pitch, 480.0 * pitch, 0.030), 0.0, 1.0),
            (burst(rng, 0.006, 900.0, 4000.0, 0.005), 0.0, 0.42),
            (modes(rng, 0.05, [(150 * pitch, 0.030, 0.7), (265 * pitch, 0.020, 0.4)], spread=0.06), 0.0005, 0.6)]
    grit = (grains(rng, roll + 0.05, 1100.0, 0.004, 1600.0, 8000.0, shape=lambda a: 0.35 + 0.65 * (1.0 - abs(a - 0.4))), 0.006, rng.uniform(0.16, 0.30))
    toe = [(burst(rng, 0.025, 110.0 * pitch, 800.0 * pitch, 0.020), roll, 0.5),
           (burst(rng, 0.005, 1200.0, 5000.0, 0.004), roll, 0.22)]
    return finish(room(rng, mix(heel + [grit] + toe), wet=0.20, size=0.11, dark=2600.0), rng.uniform(-10.0, -7.0), fade_out=0.03)


def creak(rng, seconds, low_rate, high_rate, rising):
    """Wood under load: stick-slip pulses through the resonances of a joint."""
    n = samples(seconds)
    t = np.linspace(0.0, 1.0, n)
    sweep = t if rising else 1.0 - t
    rate = low_rate + (high_rate - low_rate) * sweep ** 1.4
    rate *= 1.0 + 0.12 * noise(rng, seconds, 3.0, 25.0)  # the grip is never even
    phase = np.cumsum(np.clip(rate, 20.0, None)) / RATE
    pulses = np.zeros(n)
    ticks = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
    pulses[ticks] = rng.uniform(0.4, 1.0, len(ticks))
    body = np.zeros(samples(0.03))
    for freq, fall, level in ((430.0, 0.012, 1.0), (910.0, 0.009, 0.8), (1480.0, 0.006, 0.5), (2600.0, 0.004, 0.25)):
        k = np.arange(len(body)) / RATE
        body += level * np.sin(2 * np.pi * freq * rng.uniform(0.92, 1.08) * k) * np.exp(-6.908 * k / fall)
    out = np.convolve(pulses, body)[:n]
    return out * np.sin(np.pi * t) ** 0.6


def chair(rng, sitting):
    """A wooden stool: legs scrape on concrete, the joints creak when weight goes on or off."""
    scrape_s = rng.uniform(0.16, 0.26)
    scrape = grains(rng, scrape_s, 700.0, 0.008, 260.0, 3200.0, shape=lambda a: np.sin(np.pi * a) ** 0.5)
    stutter = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * rng.uniform(28.0, 44.0) * np.arange(len(scrape)) / RATE))
    scrape = scrape * stutter
    creak_s = rng.uniform(0.26, 0.40) if sitting else rng.uniform(0.16, 0.24)
    wood = creak(rng, creak_s, rng.uniform(55.0, 75.0), rng.uniform(120.0, 165.0), rising=sitting)
    weight = burst(rng, 0.06, 60.0, 380.0, 0.05)
    knock = modes(rng, 0.08, [(210.0, 0.035, 0.8), (480.0, 0.020, 0.5), (1150.0, 0.010, 0.25)], spread=0.08)
    if sitting:
        at = rng.uniform(0.08, 0.14)
        parts = [(weight, at, 0.9), (wood, at + 0.01, 0.55), (scrape, at + creak_s * 0.5, 0.35), (knock, at + 0.004, 0.4)]
    else:
        parts = [(wood, 0.0, 0.5), (scrape, creak_s * 0.6, 0.6), (knock, creak_s * 0.6 + scrape_s, 0.55),
                 (burst(rng, 0.02, 120.0, 900.0, 0.018), creak_s * 0.6 + scrape_s, 0.5)]
    return finish(room(rng, mix(parts), wet=0.18, size=0.10, dark=2800.0), rng.uniform(-9.0, -7.0), fade_out=0.04)


def switch_relay(rng):
    """The tick inside a device when a link comes up. It is small and you only hear it close."""
    pitch = rng.uniform(0.9, 1.15)
    out = mix([(burst(rng, 0.002, 2200.0, 9000.0, 0.0015), 0.0, 1.0),
               (modes(rng, 0.02, [(3600 * pitch, 0.004, 0.7), (5600 * pitch, 0.003, 0.4), (1300 * pitch, 0.006, 0.3)]), 0.0002, 0.6),
               (burst(rng, 0.002, 2500.0, 9000.0, 0.0012), rng.uniform(0.0022, 0.0040), 0.3)])  # contact bounce
    return finish(room(rng, lowpass(out, 6500.0), wet=0.05, size=0.02), rng.uniform(-17.0, -14.0))


def server_start(rng):
    """The button, one beep, and every fan at full speed until the server has thought about it."""
    seconds = 9.5
    n = samples(seconds)
    t = np.arange(n) / RATE
    speed = np.clip(1.0 - np.exp(-t / 0.9), 0.0, 1.0) * (1.0 - 0.52 / (1.0 + np.exp(-(t - 6.6) / 0.45)))
    air = noise(rng, seconds, 250.0, 4200.0, tilt=-2.0) * speed ** 2.2
    phase = 2 * np.pi * np.cumsum(speed) / RATE
    whine = 0.10 * np.sin(phase * 410.0) + 0.05 * np.sin(phase * 820.0 + 1.0) + 0.05 * np.sin(phase * 637.0)
    fans = (air * 0.75 + whine * speed) * np.minimum(1.0, (seconds - t) / 1.6)
    # The disks run up behind it, slower and higher.
    turn = np.clip((t - 0.7) / 3.2, 0.0, 1.0) ** 0.7
    disks = 0.05 * np.sin(2 * np.pi * np.cumsum(166.0 * turn * 4) / RATE) * turn * np.minimum(1.0, (seconds - t) / 2.0)
    m = samples(0.17)
    tone = np.arange(m) / RATE
    beep = sum(np.sin(2 * np.pi * 988.0 * k * tone) / k for k in (1, 3, 5, 7)) * np.minimum(1.0, np.minimum(tone, 0.17 - tone) / 0.002)
    parts = [(fans + disks, 0.0, 1.0), (burst(rng, 0.004, 900.0, 5000.0, 0.003), 0.0, 0.7), (lowpass(beep, 3600.0), 4.3, 0.17)]
    for _ in range(26):  # the heads looking for their place
        parts.append((burst(rng, 0.006, 500.0, 2600.0, 0.004), float(rng.uniform(4.5, 8.6)), float(rng.uniform(0.06, 0.16))))
    return finish(mix(parts), -9.0, fade_out=0.3)


def voice(rng, pitch_hz, formants, seconds):
    """One syllable of a talking sound: a buzz at the speaker's pitch through a mouth
    shape. No words, only the tone of the person. Each take has its own vowel."""
    n = samples(seconds)
    t = np.arange(n) / RATE
    pitch = pitch_hz * rng.uniform(0.94, 1.06) * (1.0 + rng.uniform(-0.05, 0.03) * t / seconds)
    phase = 2.0 * np.pi * np.cumsum(pitch) / RATE
    buzz = np.zeros(n)
    for harmonic in range(1, 40):
        if harmonic * pitch_hz > 7000.0:
            break
        buzz += np.sin(harmonic * phase + rng.uniform(0.0, 0.4)) / harmonic ** 0.9
    spectrum = np.fft.rfft(buzz)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    shape = np.zeros(len(freqs))
    for centre, width, level in formants:
        centre *= rng.uniform(0.88, 1.14)
        shape += level * np.exp(-0.5 * ((freqs - centre) / width) ** 2)
    out = np.fft.irfft(spectrum * (shape + 0.02), n)
    out += noise(rng, seconds, 1500.0, 5000.0)[:n] * 0.015 * np.max(np.abs(out))  # breath
    swell = np.minimum(t / 0.008, 1.0) * np.exp(-t / (seconds * 0.45))
    return finish(room(rng, out * swell, wet=0.08, size=0.04), rng.uniform(-15.0, -13.0), fade_out=0.015)


def voice_low(rng):
    """Jocke: a big chest, in no hurry. The mouth is open enough to be heard over the fan:
    most of what the ear gets is between 500 Hz and 2.5 kHz, not in the chest."""
    done = voice(rng, 106.0, [(560.0, 150.0, 1.0), (1250.0, 230.0, 0.85), (2500.0, 380.0, 0.40)], rng.uniform(0.070, 0.090))
    return done * 10.0 ** ((LOW_LOUDNESS + rng.uniform(-0.9, 0.9) - loudness(done)) / 20.0)


def loudness(sig):
    """How loud the ear finds the loudest 40 ms, in dB: the level after the A curve, which
    lets a deep sound and a high one be compared."""
    freqs = np.fft.rfftfreq(len(sig), 1.0 / RATE)
    f2 = np.maximum(freqs, 1.0) ** 2
    curve = 12194.0 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    heard = np.fft.irfft(np.fft.rfft(sig) * curve * 1.2589, len(sig)) ** 2
    width = min(samples(0.040), len(heard))
    return 10.0 * np.log10(np.max(np.convolve(heard, np.ones(width) / width, "valid")) + 1e-12)


LOW_LOUDNESS = -23.0  # dB(A)
HIGH_LOUDNESS = -24.0


def voice_high(rng):
    """Micke: two metres of welder, and this comes out. A cartoon mouse: a squeak through a
    very small mouth that leaps up, trips over itself and falls off the end. From 4.5 kHz it
    falls away, so it is ridiculous without hurting."""
    seconds = rng.uniform(0.058, 0.078)
    n = samples(seconds)
    t = np.arange(n) / RATE
    x = t / seconds
    base = 1080.0 * rng.uniform(0.80, 1.24)
    jump = rng.uniform(0.18, 0.55) * (1.0 - np.exp(-x * 7.0))            # up into the note
    slide = rng.uniform(-0.45, 0.30) * np.maximum(x - 0.45, 0.0) / 0.55  # and off it again
    crack = 0.030 * np.sin(2.0 * np.pi * rng.uniform(38.0, 52.0) * t + rng.uniform(0.0, 6.0))
    phase = 2.0 * np.pi * np.cumsum(base * (0.86 + jump + slide + crack)) / RATE
    buzz = np.zeros(n)
    for harmonic in range(1, 9):
        buzz += np.sin(harmonic * phase + rng.uniform(0.0, 0.4)) / harmonic ** 1.15
    spectrum = np.fft.rfft(buzz)
    freqs = np.fft.rfftfreq(n, 1.0 / RATE)
    shape = np.zeros(len(freqs))
    for centre, width, level in [(1250.0, 380.0, 0.9), (2500.0, 520.0, 1.0), (3800.0, 520.0, 0.35)]:
        shape += level * np.exp(-0.5 * ((freqs - centre * rng.uniform(0.90, 1.12)) / width) ** 2)
    out = np.fft.irfft(spectrum * (shape + 0.01), n)
    out += noise(rng, seconds, 1800.0, 4500.0)[:n] * 0.02 * np.max(np.abs(out))  # breath
    swell = np.minimum(t / 0.006, 1.0) * np.exp(-t / (seconds * 0.5))
    done = finish(room(rng, lowpass(out * swell, 4500.0), wet=0.08, size=0.04), -14.0, fade_out=0.015)
    return done * 10.0 ** ((HIGH_LOUDNESS + rng.uniform(-0.9, 0.9) - loudness(done)) / 20.0)


# ---------------------------------------------------------------------------
# The night of the power cut: Jocke's car with the trailer, the generator coming off it, the strip

def over_ground(rng, speed, low, high, grain):
    """Something rolling: a surface that is read faster the faster it goes. speed is 0..1 for each
    sample. The sound gets deeper and weaker as it slows down, and is gone when it stands."""
    n = len(speed)
    surface = noise(rng, n / RATE + 0.1, low, high, order=1.5)
    place = np.cumsum(0.35 + 0.65 * speed)
    out = np.interp(place, np.arange(len(surface)), surface)
    rough = np.interp(np.cumsum(speed) / RATE * grain, np.arange(4000), rng.uniform(0.45, 1.0, 4000))
    return out * rough * speed ** 1.2


def firing(rng, power):
    """One cylinder of an old petrol engine, out of a pipe with a hole in it."""
    pipe = modes(rng, 0.09, [(58.0, 0.075, 1.0), (97.0, 0.060, 0.9), (171.0, 0.040, 0.55), (296.0, 0.025, 0.30)], spread=0.03)
    return mix([(pipe, 0.0, 0.8 * power), (burst(rng, 0.030, 90.0, 750.0, 0.026), 0.001, 0.55 * power), (burst(rng, 0.004, 900.0, 3500.0, 0.003), 0.008, 0.10)], tail=0.0)


def boot(rng, weight):
    """A heavy man's boot on wet asphalt."""
    return mix([(burst(rng, 0.055, 55.0, 380.0, 0.050), 0.0, weight), (modes(rng, 0.07, [(92.0, 0.050, 0.8), (178.0, 0.030, 0.5)], spread=0.06), 0.0005, 0.7 * weight),
                (grains(rng, 0.13, 700.0, 0.006, 500.0, 3200.0, shape=lambda a: 1.0 - 0.6 * a), 0.01, 0.35 * weight), (burst(rng, 0.035, 90.0, 600.0, 0.030), rng.uniform(0.11, 0.14), 0.45 * weight)])


def trailer_arrive(rng):
    """Jocke comes up the drive, heard from inside with the door shut. The engine labours, the
    trailer knocks on its hitch, everything stops, and he gets out."""
    stop, off = 3.55, 4.25
    seconds = 7.3
    n = samples(seconds)
    t = np.arange(n) / RATE
    near = 0.10 + 0.90 * np.clip(t / stop, 0.0, 1.0) ** 1.7
    speed = np.clip((stop - t) / 1.3, 0.0, 1.0) ** 0.75 * (1.0 + 0.06 * np.sin(2 * np.pi * 0.9 * t))
    parts = [(over_ground(rng, np.clip(speed, 0.0, 1.0), 120.0, 900.0, 45.0) * near, 0.0, 0.40)]
    # The engine: pulling up the slope, easing off, then idling a little unevenly.
    cylinders = (1.0, 0.86, 1.06, 0.78)
    when, i = 0.0, 0
    while when < off + 0.42:
        close = float(np.interp(when, [0.0, stop], [0.0, 1.0]))
        rate = float(np.interp(when, [0.0, 1.2, 2.5, stop - 0.35, stop + 0.1, off, off + 0.42], [47.0, 52.0, 44.0, 31.0, 26.0, 26.5, 7.0]))
        pull = float(np.interp(when, [0.0, 2.4, stop, off, off + 0.42], [1.0, 1.0, 0.72, 0.72, 0.30]))
        parts.append((firing(rng, cylinders[i % 4] * rng.uniform(0.88, 1.10) * pull), when, 0.10 + 0.72 * close ** 1.5))
        when += rng.uniform(0.975, 1.025) / rate
        i += 1
    # The trailer behind it: planks, chain and a generator on their way over every hole.
    for at in (0.55, 1.12, 1.31, 2.04, 2.47, 2.62, 3.12):
        loud = float(np.interp(at, [0.0, stop], [0.15, 0.8])) * rng.uniform(0.7, 1.1)
        rattle = mix([(burst(rng, 0.045, 70.0, 600.0, 0.040), 0.0, 0.8), (modes(rng, 0.12, [(134.0, 0.07, 0.7), (263.0, 0.05, 0.6), (515.0, 0.04, 0.5), (890.0, 0.03, 0.3)], spread=0.07), 0.001, 0.6),
                      (modes(rng, 0.06, [(420.0, 0.035, 0.6), (980.0, 0.025, 0.5)], spread=0.1), rng.uniform(0.05, 0.09), 0.4)])
        parts.append((rattle, at + rng.uniform(-0.03, 0.03), 0.60 * loud))
    hitch = mix([(burst(rng, 0.050, 60.0, 800.0, 0.045), 0.0, 1.0), (modes(rng, 0.20, [(88.0, 0.12, 0.8), (217.0, 0.09, 0.7), (463.0, 0.07, 0.6), (1010.0, 0.04, 0.3)], spread=0.04), 0.001, 0.8)])
    parts += [(hitch, stop + 0.02, 0.95), (hitch * 0.5, stop + 0.19, 0.7)]
    parts.append((mix([(burst(rng, 0.06, 55.0, 350.0, 0.055), 0.0, 1.0), (modes(rng, 0.12, [(310.0, 0.05, 0.4), (620.0, 0.03, 0.3)], spread=0.05), 0.02, 0.6)]), off + 0.46, 0.50))  # it rocks on its mounts
    when = off + 0.72
    for i in range(6):  # the handbrake
        parts.append((mix([(burst(rng, 0.005, 400.0, 3000.0, 0.004), 0.0, 1.0), (modes(rng, 0.03, [(355.0, 0.018, 0.8), (720.0, 0.012, 0.7), (1350.0, 0.008, 0.4)], spread=0.05), 0.0003, 0.8)]), when, 0.55 + 0.05 * i))
        when += 0.034 + 0.006 * i + rng.uniform(-0.003, 0.003)
    parts.append((mix([(burst(rng, 0.010, 300.0, 2500.0, 0.008), 0.0, 1.0), (modes(rng, 0.05, [(290.0, 0.03, 0.7), (660.0, 0.02, 0.5)]), 0.0005, 0.7)]), 5.30, 0.55))  # the door opens
    shut = mix([(burst(rng, 0.09, 50.0, 420.0, 0.080), 0.0, 1.0), (modes(rng, 0.25, [(71.0, 0.15, 1.0), (126.0, 0.11, 0.7), (233.0, 0.07, 0.5), (510.0, 0.04, 0.3)], spread=0.04), 0.001, 0.9),
                (burst(rng, 0.008, 400.0, 3000.0, 0.007), 0.012, 0.5), (modes(rng, 0.08, [(385.0, 0.04, 0.4), (840.0, 0.025, 0.3)]), 0.035, 0.4)])
    parts += [(shut, 5.82, 1.15), (boot(rng, 1.0), 6.34, 0.62), (boot(rng, 0.9), 6.90, 0.70)]
    out = mix(parts, tail=0.5)  # the filters reach round from the start to the end: that part is cut off
    # Sheet steel in a frame: little gets through above 700 Hz, and the sheet answers low down.
    freqs = np.fft.rfftfreq(len(out), 1.0 / RATE)
    door = band_gain(freqs, 45.0, 620.0, 1.3) * (1.0 + 0.5 * np.exp(-0.5 * ((freqs - 96.0) / 16.0) ** 2) + 0.4 * np.exp(-0.5 * ((freqs - 163.0) / 22.0) ** 2))
    out = np.fft.irfft(np.fft.rfft(out) * door, len(out))
    out = lowpass(room(rng, out, wet=0.16, size=0.13, dark=1400.0), 1500.0)
    out = out[:samples(seconds)]
    rise = samples(0.45)
    out[:rise] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(rise) / rise)
    return finish(np.tanh(out / np.max(np.abs(out)) * 1.5), -8.0, fade_out=0.15)


def plank(rng, pitch, wet_end):
    """One end of a two-inch plank landing, and the plank bending after it."""
    ring = modes(rng, 0.22, [(104.0 * pitch, 0.13, 0.8), (247.0 * pitch, 0.10, 1.0), (468.0 * pitch, 0.065, 0.7), (815.0 * pitch, 0.040, 0.45), (1340.0 * pitch, 0.022, 0.25)], spread=0.03)
    hit = burst(rng, 0.030, 90.0, 1500.0 if wet_end else 2600.0, 0.022)
    return mix([(hit, 0.0, 0.9), (ring, 0.0006, 0.8)] + ([(grains(rng, 0.10, 500.0, 0.006, 700.0, 3500.0, shape=lambda a: 1.0 - a), 0.004, 0.3)] if wet_end else []))


def generator_roll(rng):
    """Off the trailer: the strap, the tailgate, two planks, and ninety kilos on two small wheels
    that would like to go faster than the two who hold them."""
    parts = []
    # The ratchet lets go and the strap runs out of it.
    clack = mix([(burst(rng, 0.007, 600.0, 6000.0, 0.006), 0.0, 1.0), (modes(rng, 0.10, [(530.0, 0.045, 0.7), (1270.0, 0.032, 0.7), (2140.0, 0.020, 0.5), (3380.0, 0.012, 0.3)], spread=0.04), 0.0004, 0.8)])
    parts += [(clack, 0.0, 0.55), (clack[:samples(0.05)] * np.linspace(1.0, 0.0, samples(0.05)), 0.055, 0.30)]
    parts.append((grains(rng, 0.24, 520.0, 0.007, 500.0, 3800.0, shape=lambda a: (1.0 - a) ** 0.6), 0.06, 0.40))
    parts.append((mix([(burst(rng, 0.006, 500.0, 4500.0, 0.005), 0.0, 0.8), (modes(rng, 0.07, [(760.0, 0.03, 0.6), (1690.0, 0.02, 0.5)], spread=0.05), 0.0004, 0.7)]), 0.31, 0.32))
    # The tailgate: 0.6 s from the bolt to the frame.
    bolt = 0.42
    parts.append((mix([(burst(rng, 0.008, 400.0, 4000.0, 0.007), 0.0, 0.9), (modes(rng, 0.06, [(440.0, 0.03, 0.6), (1120.0, 0.02, 0.5)], spread=0.05), 0.0004, 0.7)]), bolt, 0.42))
    parts.append((creak(rng, 0.50, 32.0, 85.0, rising=True), bolt + 0.06, 0.12))
    gate = mix([(burst(rng, 0.08, 50.0, 900.0, 0.060), 0.0, 1.0), (modes(rng, 0.40, [(76.0, 0.24, 1.0), (149.0, 0.18, 0.9), (281.0, 0.12, 0.7), (524.0, 0.07, 0.5), (1180.0, 0.05, 0.25), (1930.0, 0.035, 0.18)], spread=0.04), 0.001, 0.9)])
    parts += [(gate, bolt + 0.60, 1.0), (gate, bolt + 0.755, 0.30), (gate, bolt + 0.84, 0.10)]
    for i in range(5):  # its chains
        parts.append((modes(rng, 0.05, [(1480.0, 0.020, 0.6), (2650.0, 0.014, 0.5), (4100.0, 0.008, 0.25)], spread=0.12), bolt + 0.62 + 0.045 * i + rng.uniform(0.0, 0.02), 0.13 / (1 + 0.4 * i)))
    # Two planks, each with one end on the trailer and one on the drive.
    for at, pitch, gap in ((1.44, 1.0, 0.13), (1.86, 1.09, 0.10)):
        parts += [(plank(rng, pitch, False), at, 0.55), (plank(rng, pitch * 0.97, True), at + gap, 0.60)]
    # Down the planks: it picks up speed, is held, and gets away from them a little at the end.
    begin, down = 2.30, 3.86
    m = samples(down - begin)
    x = np.linspace(0.0, 1.0, m)
    speed = np.interp(x, [0.0, 0.10, 0.34, 0.46, 0.72, 0.80, 1.0], [0.0, 0.22, 0.52, 0.36, 0.74, 0.62, 1.0])
    parts.append((over_ground(rng, speed, 45.0, 300.0, 55.0), begin, 0.85))
    parts.append((over_ground(rng, speed, 300.0, 1100.0, 80.0), begin, 0.13))
    travelled = np.cumsum(speed) / RATE
    for number in range(1, int(travelled[-1] / 0.042)):  # knots and grooves under hard little tyres
        at = begin + float(np.interp(number * 0.042 + rng.uniform(-0.016, 0.016), travelled, x)) * (down - begin)
        fast = float(np.interp(at, begin + x * (down - begin), speed))
        parts.append((plank(rng, rng.choice([1.0, 1.09]) * rng.uniform(0.94, 1.06), False), at, (0.16 + 0.42 * fast) * rng.uniform(0.6, 1.2)))
        if rng.uniform() < 0.6:  # the tank and the covers
            parts.append((modes(rng, 0.07, [(395.0, 0.040, 0.7), (870.0, 0.030, 0.6), (1610.0, 0.018, 0.4)], spread=0.08), at + 0.012, 0.20 * fast + 0.04))
    parts.append((creak(rng, 0.62, 34.0, 78.0, rising=True), begin + 0.02, 0.26))
    parts.append((creak(rng, 0.50, 45.0, 105.0, rising=False), begin + 0.62, 0.28))
    # Off the ends of the planks, one wheel and then the other, and the planks jump.
    for at, level in ((down, 1.0), (down + 0.045, 0.75)):
        parts.append((mix([(burst(rng, 0.07, 45.0, 420.0, 0.060), 0.0, 1.0), (modes(rng, 0.16, [(63.0, 0.12, 1.0), (118.0, 0.08, 0.7), (402.0, 0.05, 0.3), (905.0, 0.035, 0.2)], spread=0.05), 0.001, 0.8)]), at, level))
    parts.append((plank(rng, 1.03, True), down + 0.12, 0.34))
    # A metre of wet asphalt.
    rest = 4.78
    m = samples(rest - down - 0.03)
    x = np.linspace(0.0, 1.0, m)
    speed = np.interp(x, [0.0, 0.08, 0.35, 0.8, 1.0], [0.55, 0.85, 0.70, 0.42, 0.0])
    ease = np.minimum(1.0, np.arange(m) / samples(0.02))
    parts.append((over_ground(rng, speed, 60.0, 420.0, 70.0) * ease, down + 0.03, 0.55))
    parts.append((over_ground(rng, speed, 500.0, 1700.0, 110.0) * ease, down + 0.03, 0.15))
    for _ in range(6):
        at = float(rng.uniform(0.08, 0.75))
        parts.append((modes(rng, 0.07, [(395.0, 0.040, 0.7), (870.0, 0.030, 0.6), (1610.0, 0.018, 0.4)], spread=0.08), down + at * (rest - down), 0.09 * (1.1 - at)))
    # Let down on its feet: one, then the other, and it scrapes a finger's width.
    for at, level, pitch in ((rest + 0.13, 0.80, 1.0), (rest + 0.205, 0.95, 0.93)):
        foot = mix([(burst(rng, 0.012, 300.0, 3800.0, 0.010), 0.0, 0.7), (burst(rng, 0.06, 50.0, 450.0, 0.050), 0.0, 0.9),
                    (modes(rng, 0.24, [(94.0 * pitch, 0.13, 0.9), (318.0 * pitch, 0.10, 0.7), (742.0 * pitch, 0.075, 0.5), (1390.0 * pitch, 0.05, 0.3), (2480.0 * pitch, 0.03, 0.15)], spread=0.04), 0.0008, 0.8)])
        parts.append((foot, at, level))
    parts.append((grains(rng, 0.09, 900.0, 0.004, 600.0, 3600.0, shape=lambda a: 1.0 - a), rest + 0.23, 0.30))
    out = mix(parts, tail=0.18)
    return finish(np.tanh(out / np.max(np.abs(out)) * 1.7), -6.0, fade_out=0.12)


def strip_box(rng, pitch):
    """The hollow plastic of a power strip, lying on concrete."""
    return modes(rng, 0.12, [(148.0 * pitch, 0.050, 0.9), (287.0 * pitch, 0.042, 1.0), (545.0 * pitch, 0.028, 0.7), (960.0 * pitch, 0.018, 0.4), (1730.0 * pitch, 0.010, 0.2)], spread=0.04)


def plug_strip_in(rng):
    """A Schuko plug: the pins find the holes, the sides drag against the well, and it bottoms."""
    pitch = rng.uniform(0.92, 1.08)
    find = rng.uniform(0.035, 0.060)
    drag = rng.uniform(0.075, 0.115)
    home = find + drag
    parts = [(burst(rng, 0.007, 500.0, 3600.0, 0.006), 0.0, 0.34), (strip_box(rng, pitch * 1.12), 0.0004, 0.16),
             (grains(rng, drag, 1500.0, 0.005, 400.0, 2300.0, shape=lambda a: 0.4 + 0.6 * a), find, 0.24),
             (grains(rng, drag * 0.8, 260.0, 0.004, 1500.0, 5000.0), find + 0.012, 0.09),  # the earth springs
             (burst(rng, 0.045, 80.0, 850.0, 0.038), home, 1.0), (burst(rng, 0.006, 700.0, 4000.0, 0.005), home, 0.50), (strip_box(rng, pitch), home + 0.0004, 0.85),
             (burst(rng, 0.020, 110.0, 900.0, 0.018), home + rng.uniform(0.030, 0.045), 0.22)]  # the strip rocks back
    return finish(room(rng, mix(parts), wet=0.14, size=0.09, dark=2600.0), rng.uniform(-5.5, -4.5), fade_out=0.02)


def plug_strip_out(rng):
    """It holds, it gives, it drags its way out, and the strip drops back on the floor."""
    pitch = rng.uniform(0.92, 1.08)
    drag = rng.uniform(0.070, 0.105)
    land = drag + rng.uniform(0.050, 0.080)
    parts = [(burst(rng, 0.022, 130.0, 1300.0, 0.018), 0.0, 0.70), (strip_box(rng, pitch * 1.08), 0.0004, 0.45),
             (grains(rng, drag, 1400.0, 0.005, 400.0, 2500.0, shape=lambda a: 1.0 - 0.5 * a), 0.006, 0.32),
             (burst(rng, 0.008, 500.0, 3200.0, 0.007), drag, 0.42), (strip_box(rng, pitch * 1.15), drag + 0.0004, 0.28),
             (burst(rng, 0.038, 80.0, 700.0, 0.032), land, 0.75), (strip_box(rng, pitch * 0.96), land + 0.0004, 0.50)]
    return finish(room(rng, mix(parts), wet=0.14, size=0.09, dark=2600.0), rng.uniform(-8.0, -6.5), fade_out=0.02)


def drill(rng):
    """A cordless drill drives a long screw into a plug in the wall: it runs up, works harder as
    the screw goes in, and the clutch rattles before the finger lets go."""
    seconds = rng.uniform(0.95, 1.30)
    n = samples(seconds)
    t = np.arange(n) / RATE
    clutch = seconds - rng.uniform(0.20, 0.27)
    off = seconds - 0.09
    speed = np.minimum(t / 0.13, 1.0) * (1.0 - 0.26 * np.clip(t / clutch, 0.0, 1.0) ** 1.6)
    speed *= np.where(t > off, np.exp(-(t - off) / 0.05), 1.0)
    speed *= 1.0 + 0.012 * np.convolve(rng.standard_normal(n), np.ones(900) / 30.0, mode="same")
    turn = 2.0 * np.pi * np.cumsum(speed) / RATE * rng.uniform(0.96, 1.04)
    gears = sum(level * np.sin(turn * hz + rng.uniform(0.0, 6.28)) for hz, level in
                [(310.0, 0.50), (620.0, 0.34), (935.0, 0.26), (1545.0, 0.20), (2470.0, 0.12), (3390.0, 0.06)])
    gears *= 0.75 + 0.25 * np.sin(turn * 21.0)
    loud = np.minimum(speed, 1.0) ** 1.3
    whirr = noise(rng, seconds, 700.0, 5200.0) * loud * 0.28
    grip = noise(rng, seconds, 160.0, 900.0) * np.clip(t / clutch, 0.0, 1.0) ** 2 * loud * 0.30
    parts = [(gears * loud * 0.55 + whirr + grip, 0.03, 1.0), (burst(rng, 0.004, 900.0, 5000.0, 0.003), 0.0, 0.30)]
    at = clutch
    while at < off:
        parts.append((burst(rng, 0.010, 500.0, 4200.0, 0.008), at + 0.03, rng.uniform(0.55, 0.80)))
        at += rng.uniform(0.024, 0.029)
    return finish(room(rng, mix(parts), wet=0.15, size=0.09, dark=3000.0), rng.uniform(-10.0, -8.5), fade_out=0.03)


# ---------------------------------------------------------------------------

SOUNDS = [
    ("flag_tick", 5, flag_tick),
    ("moved_away", 0, None),  # made in make_room_sounds.py now. It keeps the seeds of the rest.
    ("plug_in", 5, plug_in),
    ("plug_out", 5, plug_out),
    ("cable_take", 3, cable_take),
    ("cable_drop", 2, cable_drop),
    ("key", 8, key),
    ("key_enter", 3, lambda rng: key(rng, heavy=True)),
    ("mouse_click", 4, mouse_click),
    ("paper", 4, paper),
    ("step", 8, step),
    ("chair_sit", 2, lambda rng: chair(rng, sitting=True)),
    ("chair_stand", 2, lambda rng: chair(rng, sitting=False)),
    ("switch_relay", 3, switch_relay),
    ("voice_low", 7, voice_low),
    ("voice_high", 7, voice_high),
    ("server_start", 1, server_start),
    # The night. New sounds go last: a sound's place in this list is part of its seed.
    ("wall_switch", 4, wall_switch),
    ("tube_start", 1, tube_start),
    ("phone_pick_up", 2, phone_pick_up),
    ("phone_hang_up", 2, phone_hang_up),
    ("torch_click", 4, torch_click),
    ("garage_door_up", 1, lambda rng: garage_door(rng, True)),
    ("garage_door_down", 1, lambda rng: garage_door(rng, False)),
    ("generator_start", 1, generator_start),
    ("generator_stop", 1, generator_stop),
    ("trailer_arrive", 1, trailer_arrive),
    ("generator_roll", 1, generator_roll),
    ("plug_strip_in", 3, plug_strip_in),
    ("plug_strip_out", 3, plug_strip_out),
    ("phone_tone", 1, phone_tone),
    ("voice_birgit", 7, voice_birgit),
    ("rubber_stamp", 2, rubber_stamp),
    ("new_mail", 1, new_mail),
    ("drill", 4, drill),
]
VOICE_HIGH_INDEX = 1 + [name for name, _takes, _maker in SOUNDS].index("voice_high")

# Sounds without takes, that go round for as long as they are wanted. The last sample leads on to
# the first. Godot plays the sample at loop_end too, so whoever plays one sets loop_end to the
# number of samples minus one. One more is read past the end of the sound, and clicks.
LOOPS = [
    ("phone_ring", 93, phone_ring),
    ("generator_run", 94, generator_run),
    ("generator_run_wall", 94, generator_run_wall),
]


def build(only=None):
    os.makedirs(OUT, exist_ok=True)
    names = []
    for name, seed, maker in LOOPS:
        if only in (None, name):
            names.append(name)
            write(name, maker(np.random.default_rng([SEED, seed])))
    if only in (None, "voice_phone"):
        for take in range(1, SOUNDS[VOICE_HIGH_INDEX - 1][1] + 1):
            names.append("voice_phone_%d" % take)
            write(names[-1], voice_phone(np.random.default_rng([SEED, 95, take]), take))
    for index, (base, takes, maker) in enumerate(SOUNDS, start=1):
        if only not in (None, base):
            continue
        for take in range(1, takes + 1):
            name = "%s_%d" % (base, take)
            write(name, maker(np.random.default_rng([SEED, index, take])))
            names.append(name)
    return names


def verify(names):
    print("%-18s %7s %8s %8s %8s %9s %5s" % ("file", "seconds", "peak dB", "RMS dB", "loud dBA", "DC", "clip"))
    problems = 0
    for name in names:
        with wave.open(os.path.join(OUT, name + ".wav"), "rb") as f:
            assert (f.getframerate(), f.getsampwidth(), f.getnchannels()) == (RATE, 2, 1), name
            raw = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2")
        sig = raw.astype(np.float64) / 32768.0
        peak = 20 * np.log10(np.max(np.abs(sig)) + 1e-12)
        rms = 20 * np.log10(np.sqrt(np.mean(sig ** 2)) + 1e-12)
        dc = float(np.mean(sig))
        clipped = int(np.sum(np.abs(raw) >= 32767))
        note = ""
        if clipped or abs(dc) > 0.002 or peak > -0.5:
            note = "  <-- CHECK"
            problems += 1
        print("%-18s %7.3f %8.2f %8.2f %8.2f %9.5f %5d%s" % (name, len(sig) / RATE, peak, rms, loudness(sig), dc, clipped, note))
        if name in [loop[0] for loop in LOOPS]:
            steps = np.abs(np.diff(sig))
            seam = abs(sig[0] - sig[-1])
            ok = seam <= np.percentile(steps, 99.9)
            print("    loop seam step %.5f, typical step %.5f, 99.9th percentile %.5f -> %s"
                  % (seam, np.median(steps), np.percentile(steps, 99.9), "continuous" if ok else "CLICK"))
            problems += 0 if ok else 1
    print("VERIFY %s, %d files" % ("OK" if problems == 0 else "FOUND %d PROBLEMS" % problems, len(names)))
    return problems


if __name__ == "__main__":
    written = build(sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None)
    print("SOUNDS_OK %d files in %s" % (len(written), OUT))
    if "--verify" in sys.argv:
        sys.exit(1 if verify(written) else 0)
