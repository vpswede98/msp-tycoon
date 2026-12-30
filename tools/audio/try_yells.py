"""New tries for the man who falls off his ladder: a yell when it hits him, and a scream on the way down.

Run from the project root:
    python tools/audio/try_yells.py <folder>     write 1.wav to 5.wav and all.wav, and each pair dry
    python tools/audio/try_yells.py <folder> --yell-only    without the scream of the fall

The yell of number 2 is the one in the game (make_surge_sounds.py). He falls with another scream (cut_wilhelm.py).

The first voice was too well made: no two pulses differed by much, the mouth stood still, the level was flat, and
he never drew breath. Here the folds slip: they skip every other beat, or lose the beat
altogether. A second pair of folds rattles above them. The air is heard, the mouth moves all the time, and he
has to breathe.

Nothing is sampled, and no person is imitated. Output: 44.1 kHz, 16-bit WAV. Needs numpy.
"""
import os
import sys
import wave

import numpy as np

from make_sounds import RATE, SEED, lowpass, noise, samples

# The first five resonances of a man's mouth.
VOWELS = {
    "a": (860, 1330, 2600, 3450, 4400), "ae": (800, 1680, 2650, 3550, 4450), "o": (560, 930, 2450, 3300, 4200),
    "u": (400, 760, 2300, 3200, 4100), "e": (560, 1880, 2620, 3550, 4500), "i": (380, 2150, 2850, 3600, 4550),
    "uh": (680, 1180, 2480, 3400, 4300), "w": (330, 640, 2250, 3200, 4100), "n": (290, 1350, 2400, 3300, 4200),
}
WIDTHS = (110.0, 130.0, 190.0, 280.0, 400.0)


def track(keys, field, n):
    return np.interp(np.arange(n), [k[0] * RATE for k in keys], [k[1 + field] for k in keys])


def wander(rng, n, slow, size):
    """Something that is never still, and never regular."""
    points = max(4, int(n / RATE * slow) + 3)
    return np.interp(np.linspace(0, points - 1, n), np.arange(points), rng.standard_normal(points)) * size


def folds(rng, pitch, effort, rattle, skips, lost):
    """The pulses one by one, and when the throat is open. `skips` is how much weaker the beats between are,
    `lost` how far it is from any beat at all, `rattle` how much the false folds above close with them."""
    n = len(pitch)
    out, open_now = np.zeros(n + 4000), np.zeros(n + 4000)
    at, number, drift = 0.0, 0, 0.0
    beat, beat_left = 2, 0
    second = rng.uniform(0, 1)
    while at < n - 2:
        i = int(at)
        drift = 0.8 * drift + rng.normal(0.0, 0.006 + 0.012 * rattle[i])
        if beat_left <= 0:  # for a few hundredths of a second it is every second beat, then every third
            beat, beat_left = int(rng.choice([2, 2, 3, 4])), int(rng.integers(5, 26))
        beat_left -= 1
        weak = skips[i] * (0.75 if number % beat else 0.0)
        period = RATE / pitch[i] * (1.0 + drift + rng.normal(0.0, 0.004 + 0.21 * lost[i]) + skips[i] * 0.07 * (1 if number % beat else -1))
        period = max(RATE / 1500.0, period)
        second += period / RATE * pitch[i] * 0.41 * (1.0 + rng.normal(0.0, 0.25))
        flap = 1.0 - rattle[i] * 0.72 * (0.5 + 0.5 * np.cos(2 * np.pi * second))
        level = (1.0 - weak) * flap * max(0.1, 1.0 + rng.normal(0.0, 0.06 + 0.30 * lost[i]))
        opens = period * (0.70 - 0.26 * effort[i])
        falls = period * (0.13 - 0.105 * effort[i])
        length = int(period) + 1
        t = np.arange(length) - (at - i)
        pulse = np.where(t < opens, np.exp(1.9 * t / opens) * np.sin(np.pi * 1.28 * t / opens),
                         np.exp(1.9) * np.sin(np.pi * 1.28) * np.exp(-(t - opens) / falls))
        pulse[t < 0] = 0.0
        out[i:i + length] += (pulse - pulse.mean()) * level / 5.15
        open_now[i:i + length] = np.where(t < opens * 1.1, 1.0, 0.18) * (0.6 + 0.4 * flap)
        at += period
        number += 1
    return out[:n], open_now[:n]


def resonance(sig, centre, width):
    r = np.exp(-np.pi * width / RATE)
    a1 = (2.0 * r * np.cos(2.0 * np.pi * centre / RATE)).tolist()
    a2 = (-r * r).tolist()
    gain = (1.0 - np.array(a1) - np.array(a2)) * sig
    out = [0.0] * len(sig)
    y1 = y2 = 0.0
    for i, g in enumerate(gain.tolist()):
        y = g + a1[i] * y1 + a2[i] * y2
        out[i] = y
        y2, y1 = y1, y
    return np.array(out)


def voice(rng, keys, size=1.0, hard=1.6):
    """`keys`: (second, pitch, voice, effort, rattle, skips, lost, air, vowel). Everything between them moves."""
    n = samples(keys[-1][0])
    pitch, loud, effort, rattle, skips, lost, air = (track(keys, f, n) for f in range(7))
    smooth = np.hanning(samples(0.018))
    smooth /= smooth.sum()

    def soft(line):
        w = len(smooth)
        return np.convolve(np.pad(line, w, mode="edge"), smooth, "same")[w:-w]
    pitch = soft(pitch) * (1.0 + wander(rng, n, 9.0, 0.014) + wander(rng, n, 34.0, 0.010))
    loud = soft(loud) * np.clip(1.0 + wander(rng, n, 14.0, 0.10), 0.3, 1.5)
    uneven = np.clip(1.0 + wander(rng, n, 11.0, 0.35), 0.2, 2.0)
    pulses, opened = folds(rng, pitch, np.clip(effort, 0, 1), np.clip(rattle * uneven, 0, 1), np.clip(skips * uneven, 0, 1), np.clip(lost * uneven, 0, 1))
    dull = lowpass(pulses, 900.0, order=1.0)  # a softer voice is a duller one
    pulses = dull + (pulses - dull) * np.clip(0.25 + effort, 0, 1.25)
    hiss = noise(rng, n / RATE, 300.0, 9500.0, order=1.0, tilt=-2.0)[:n]
    hiss /= np.std(hiss)
    source = pulses * loud + hiss * air * np.where(loud > 0.03, opened, 1.0) * 0.16
    table = np.array([VOWELS[k[8]] for k in keys], float)
    at = [k[0] * RATE for k in keys]
    sig = source
    for f in range(5):
        centre = soft(np.interp(np.arange(n), at, table[:, f])) * size * (1.0 + wander(rng, n, 13.0, 0.022))
        if f == 0:  # who shouts high opens his mouth until the first resonance is over the pitch
            centre = np.maximum(centre, np.minimum(pitch * 1.06, 1250.0) * np.clip(loud * 2.0, 0, 1))
        width = WIDTHS[f] * (1.0 + 0.55 * opened) * (1.0 + 1.2 * np.clip(air - 0.5, 0, 1))
        sig = resonance(sig, centre, width)
    # What passes the mouth without its resonances: teeth and spit.
    sig = sig / np.max(np.abs(sig)) + 0.05 * (source - lowpass(source, 3200.0)) / (np.max(np.abs(source)) + 1e-9)
    sig = sig - lowpass(sig, 130.0)
    # Whoever screams narrows the throat right above the folds, and it rings there: it is what carries over a street.
    ring = lowpass(sig, 4600.0, order=1.5) - lowpass(sig, 1900.0, order=1.5)
    sig = sig + ring * 4.5 * np.clip(effort, 0, 1) ** 2
    sig = sig / np.max(np.abs(sig))
    return np.tanh(sig * hard) / np.tanh(hard)


def outside(rng, sig):
    """From the doorway: fourteen metres of air, the ground, and the houses. They answer blurred, later and from
    their own side. Returns left and right."""
    fronts = ((0.085, 0.20, 0.75, 0.010), (0.140, 0.15, 0.70, 0.016), (0.230, 0.13, -0.80, 0.022), (0.370, 0.10, 0.05, 0.040), (0.52, 0.05, -0.4, 0.06))
    size = len(sig) + samples(1.9)
    near = np.zeros(size)
    near[:len(sig)] += lowpass(sig, 6500.0, order=0.8)
    ground = samples(0.0011)
    near[ground:ground + len(sig)] += lowpass(sig, 1500.0, order=0.7) * 0.45
    ears = [near.copy(), near.copy()]
    for at, level, side, blur in fronts:
        n = samples(blur)
        for ear in (0, 1):
            hit = rng.standard_normal(n) * np.hanning(n)
            hit /= np.sqrt(np.sum(hit ** 2))
            echo = np.convolve(lowpass(sig, 2400.0, order=1.0), hit) * level * (1.0 + (side if ear else -side) * 0.6)
            i = samples(at)
            ears[ear][i:i + len(echo)] += echo
    n = samples(1.7)
    for ear in (0, 1):
        tail = noise(rng, 1.7, 200.0, 1900.0) * np.exp(-6.9 * np.arange(n) / RATE / 1.5) * np.clip(np.arange(n) / RATE / 0.06, 0, 1)
        tail *= 0.16 / np.sqrt(np.sum(tail ** 2))
        ears[ear] += np.fft.irfft(np.fft.rfft(sig, size + n) * np.fft.rfft(tail, size + n), size + n)[:size]
    return np.stack(ears, axis=1)


# (second, pitch, voice, effort, rattle, skips, lost, air, mouth). The scream begins 1.11 s after the yell and
# he is in the hedge about 1.55 s after that.
PAIRS = {
    "1": dict(size=0.97, hard=1.7, yell=[  # "whoa-ah": it goes through him, and the voice breaks on the way up
        (0.00, 170, 0.0, .5, .2, .0, .0, .1, "w"), (0.03, 185, .45, .6, .2, .0, .0, .1, "w"), (0.09, 265, .9, .85, .25, .1, .0, .15, "o"),
        (0.17, 330, 1., 1., .4, .2, .05, .2, "a"), (0.27, 345, 1., 1., .6, .5, .15, .3, "a"), (0.285, 545, .7, .7, .2, .1, .3, .4, "a"),
        (0.36, 520, .75, .8, .3, .1, .1, .3, "a"), (0.375, 300, .95, 1., .8, .7, .3, .4, "a"), (0.52, 255, .7, .8, .7, .6, .1, .4, "uh"),
        (0.66, 190, .3, .5, .6, .4, .0, .5, "uh"), (0.76, 150, .0, .3, .5, .2, .0, .3, "uh"), (0.84, 150, .0, .2, 0, 0, 0, .0, "uh")],
        scream=[(0.00, 260, .0, .5, .2, 0, 0, .3, "uh"), (0.04, 330, .8, .9, .3, .1, .1, .3, "a"), (0.16, 415, 1., 1., .4, .2, .05, .25, "a"), (0.40, 440, 1., 1., .55, .3, .1, .3, "ae"),
        (0.62, 425, 1., 1., .8, .6, .25, .4, "a"), (0.85, 370, .9, .95, .8, .7, .3, .5, "a"), (1.10, 300, .7, .8, .7, .5, .1, .5, "a"), (1.30, 235, .45, .6, .6, .3, 0, .5, "o"), (1.42, 190, .0, .3, .3, 0, 0, .2, "o")]),
    "2": dict(size=1.0, hard=1.5, yell=[  # the current shakes it out of him: "a-a-a-a-AH"
        (0.00, 230, .0, .8, .3, 0, .2, .2, "ae"), (0.012, 300, .8, 1., .5, .3, .3, .3, "ae"), (0.05, 330, .9, 1., .6, .4, .2, .3, "ae"), (0.075, 280, .05, .4, .5, .2, .1, .5, "uh"),
        (0.10, 340, .95, 1., .6, .5, .2, .3, "ae"), (0.15, 330, .8, .9, .6, .4, .3, .3, "ae"), (0.17, 270, .08, .4, .5, .2, .1, .4, "uh"), (0.195, 365, .9, 1., .7, .6, .3, .3, "a"), (0.235, 340, .8, .9, .6, .3, .2, .3, "ae"),
        (0.262, 280, .04, .4, .5, .2, .1, .5, "uh"), (0.285, 375, 1., 1., .6, .3, .3, .3, "a"), (0.44, 395, 1., 1., .7, .5, .35, .4, "a"), (0.60, 320, .8, .9, .8, .7, .2, .5, "a"), (0.72, 230, .3, .5, .6, .4, 0, .6, "uh"),
        (0.80, 200, .0, .2, .3, 0, 0, .5, "uh"), (0.90, 200, .0, .2, 0, 0, 0, .0, "uh")],
        scream=[(0.00, 300, .0, .4, 0, 0, 0, .0, "i"), (0.03, 300, .0, .4, 0, 0, 0, .75, "e"), (0.17, 300, .0, .4, 0, 0, 0, 1.0, "uh"), (0.20, 420, .3, .7, .2, 0, .1, .4, "uh"), (0.24, 610, .9, .9, .2, .1, .05, .25, "a"), (0.45, 690, 1., .95, .3, .1, .05, .25, "a"),
        (0.60, 665, 1., 1., .5, .5, .2, .3, "ae"), (0.615, 380, .9, 1., .8, .7, .4, .4, "a"), (0.74, 390, .9, 1., .7, .6, .3, .4, "a"), (0.755, 600, .85, .9, .3, .1, .1, .3, "a"), (1.00, 520, .8, .8, .4, .3, .1, .4, "a"), (1.22, 380, .5, .6, .5, .2, 0, .5, "uh"), (1.36, 280, .0, .3, .3, 0, 0, .3, "uh")]),
    "3": dict(size=0.95, hard=1.6, yell=[  # "aj", as anybody says who touches something live
        (0.00, 200, .0, .8, .2, 0, .1, .1, "a"), (0.010, 270, .9, 1., .3, .1, .2, .2, "a"), (0.07, 360, 1., 1., .4, .2, .05, .2, "a"), (0.20, 385, 1., 1., .5, .4, .1, .25, "a"), (0.29, 340, .9, .95, .5, .3, .1, .2, "ae"), (0.37, 280, .65, .8, .4, .2, 0, .2, "e"),
        (0.45, 220, .35, .5, .4, .2, 0, .3, "i"), (0.52, 180, .0, .3, .3, 0, 0, .4, "i"), (0.62, 180, .0, .3, 0, 0, 0, .0, "i")],
        scream=[(0.00, 210, .0, .5, .1, 0, 0, .0, "n"), (0.03, 250, .35, .6, .1, 0, 0, .05, "n"), (0.09, 300, .4, .7, .1, 0, 0, .1, "n"), (0.13, 350, .95, 1., .3, .1, 0, .2, "ae"), (0.24, 330, .8, .9, .3, .2, 0, .2, "e"), (0.30, 280, .35, .6, .2, 0, 0, .1, "n"), (0.36, 330, .4, .7, .2, 0, 0, .1, "n"),
        (0.40, 410, 1., 1., .4, .2, .1, .2, "ae"), (0.50, 390, .85, .95, .4, .3, .05, .2, "e"), (0.56, 340, .35, .7, .2, 0, 0, .1, "n"), (0.61, 390, .45, .8, .2, 0, 0, .1, "n"), (0.65, 480, 1., 1., .5, .3, .1, .3, "ae"), (0.85, 520, 1., 1., .7, .5, .25, .35, "a"), (1.08, 440, .9, .95, .8, .7, .3, .5, "a"),
        (1.28, 320, .55, .7, .6, .4, .1, .5, "uh"), (1.42, 230, .0, .3, .3, 0, 0, .3, "uh")]),
    "4": dict(size=0.90, hard=2.0, yell=[  # an old smoker: a roar, more gravel than note
        (0.00, 120, .0, .6, .7, .3, .3, .5, "uh"), (0.05, 150, .6, .9, .9, .6, .4, .6, "uh"), (0.14, 215, 1., 1., 1., .8, .5, .6, "a"), (0.34, 235, 1., 1., 1., .9, .6, .7, "a"), (0.52, 200, .9, 1., 1., .9, .5, .7, "o"), (0.68, 150, .5, .7, .9, .8, .3, .8, "o"), (0.80, 115, .0, .4, .7, .5, 0, .7, "uh"), (0.92, 110, .0, .3, 0, 0, 0, .0, "uh")],
        scream=[(0.00, 170, .0, .6, .6, .3, .2, .3, "uh"), (0.05, 230, .85, 1., .8, .5, .3, .5, "a"), (0.25, 300, 1., 1., .9, .7, .5, .6, "a"), (0.50, 320, 1., 1., 1., .8, .7, .8, "ae"), (0.70, 300, .75, .9, 1., .8, .8, 1., "a"), (0.86, 270, .35, .7, .9, .7, .7, 1., "a"), (1.00, 250, .7, .9, .9, .8, .5, .8, "a"), (1.20, 190, .4, .6, .9, .6, .3, .9, "o"), (1.38, 140, .0, .3, .6, .3, 0, .4, "uh")]),
    "5": dict(size=1.04, hard=1.5, yell=[  # short: he has no time for more than a yelp
        (0.00, 300, .0, .7, .1, 0, .1, .4, "uh"), (0.025, 380, .8, .9, .2, 0, .1, .3, "a"), (0.09, 560, 1., 1., .2, .1, .05, .2, "a"), (0.17, 590, .9, .95, .4, .4, .2, .3, "ae"), (0.23, 430, .45, .7, .4, .3, .1, .4, "ae"), (0.28, 330, .0, .3, .2, 0, 0, .4, "uh"), (0.38, 300, .0, .3, 0, 0, 0, .0, "uh")],
        scream=[(0.00, 420, .0, .6, .1, 0, 0, .2, "uh"), (0.03, 540, .8, .9, .2, .1, .1, .25, "a"), (0.12, 640, .95, 1., .3, .2, .1, .25, "a"), (0.20, 700, .9, .9, .3, .1, .05, .25, "ae"), (0.27, 610, .55, .8, .3, .2, .1, .35, "a"), (0.33, 790, 1., 1., .3, .1, .05, .25, "a"), (0.52, 860, 1., 1., .45, .3, .1, .3, "a"), (0.72, 800, 1., 1., .6, .6, .25, .4, "a"),
        (0.735, 450, .8, .95, .8, .6, .4, .5, "a"), (0.83, 470, .8, .9, .7, .5, .2, .4, "a"), (0.845, 690, .75, .85, .3, .1, .1, .35, "a"), (1.05, 540, .7, .75, .3, .2, .05, .4, "o"), (1.25, 360, .4, .5, .3, .1, 0, .45, "u"), (1.38, 260, .0, .3, .2, 0, 0, .2, "u")]),
}
FALLS_AFTER = 1.11


def pair(name, with_the_fall=True):
    rng = np.random.default_rng([SEED, 90, int(name)])
    who = PAIRS[name]
    first = voice(rng, who["yell"], who["size"], who["hard"])
    if not with_the_fall:
        return first
    second = voice(rng, who["scream"], who["size"], who["hard"])
    # As loud as each other, whatever their peaks are.
    loud = [np.sqrt(np.mean(part[np.abs(part) > 0.05] ** 2)) for part in (first, second)]
    dry = np.zeros(samples(FALLS_AFTER) + len(second))
    dry[:len(first)] += first
    dry[samples(FALLS_AFTER):] += second * loud[0] / loud[1]
    return dry


def write(path, sig, peak=None):
    if peak:
        sig = sig / np.max(np.abs(sig)) * peak
    with wave.open(path, "wb") as out:
        out.setnchannels(1 if sig.ndim == 1 else sig.shape[1])
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((np.clip(sig, -1, 1) * 32767.0).astype("<i2").tobytes())


if __name__ == "__main__":
    folder = os.path.abspath(sys.argv[1])
    os.makedirs(os.path.join(folder, "dry"), exist_ok=True)
    heard = {}
    for name in PAIRS:
        dry = pair(name, "--yell-only" not in sys.argv)
        write(os.path.join(folder, "dry", name + ".wav"), dry, 0.8)
        out = outside(np.random.default_rng([SEED, 91]), dry)
        heard[name] = out / np.sqrt(np.mean(out ** 2))
    top = 0.8 / max(np.max(np.abs(sig)) for sig in heard.values())  # all as loud as each other
    every = [np.zeros((samples(0.4), 2))]
    for name, sig in heard.items():
        write(os.path.join(folder, name + ".wav"), sig * top)
        every += [sig * top, np.zeros((samples(1.3), 2))]
    write(os.path.join(folder, "all.wav"), np.concatenate(every))
    print("TRIES_OK %d pairs in %s" % (len(PAIRS), folder))
