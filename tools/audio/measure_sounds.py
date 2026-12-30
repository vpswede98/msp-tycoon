"""Measure sounds against the ones that are approved, without playing anything.

Run from the project root:
    python tools/audio/measure_sounds.py car_dry blackbird drill      one line for each kind of sound
    python tools/audio/measure_sounds.py --voices                     who can be told from whom
    python tools/audio/measure_sounds.py --recording room.wav         what comes back in a recorded room

What the columns say:
    loud    the loudest 40 ms as the ear weighs it, dB(A), lowest and highest take
    peak    the highest sample, dB
    ends    the highest jump in the first and the last 2 ms, as a share of the peak. A click is over 0.1
    centre  where the middle of what is heard lies, Hz
    moves   how far that middle wanders while the sound goes on, in octaves. A dead sound stands still
    swing   how much the level wanders, in dB. A hiss has next to none
    even    the longest stretch of noise over 1 kHz that stays within 3 dB, in seconds: that is a hiss
    alike   the most any two takes resemble each other, 1.0 is the same sound
"""
import glob
import os
import re
import sys
import wave

import numpy as np

from make_sounds import OUT

FRAME = 1024


def read(path):
    with wave.open(path, "rb") as f:
        data = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
        channels, rate = f.getnchannels(), f.getframerate()
    return data.reshape(-1, channels).mean(axis=1), rate


def takes(name):
    found = [p for p in glob.glob(os.path.join(OUT, name + "_*.wav")) if re.fullmatch(re.escape(name) + r"_\d+\.wav", os.path.basename(p))]
    found.sort(key=lambda p: int(re.search(r"(\d+)\.wav$", p)[1]))
    single = os.path.join(OUT, name + ".wav")
    return found or ([single] if os.path.exists(single) else [])


def ear(freqs):
    """The A curve, as power."""
    f2 = np.maximum(freqs, 1.0) ** 2
    curve = 12194.0 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    return (curve * 1.2589) ** 2


def frames(sig, rate, seconds=0.046, hop=0.5):
    """Power in every frame and frequency, weighted for the ear."""
    n = max(64, int(rate * seconds) // 2 * 2)
    step = max(1, int(n * hop))
    sig = np.concatenate([sig, np.zeros(max(0, n - len(sig)))])
    count = 1 + (len(sig) - n) // step
    cut = np.lib.stride_tricks.sliding_window_view(sig, n)[::step][:count] * np.hanning(n)
    freqs = np.fft.rfftfreq(n, 1.0 / rate)
    power = np.abs(np.fft.rfft(cut, axis=1)) ** 2 * ear(freqs) * 2.0 / (n * np.sum(np.hanning(n) ** 2))
    return power, freqs, step / rate


def loudest(sig, rate):
    spectrum = np.fft.rfft(sig) * np.sqrt(ear(np.fft.rfftfreq(len(sig), 1.0 / rate)))
    heard = np.fft.irfft(spectrum, len(sig)) ** 2
    width = min(int(0.040 * rate), len(heard))
    run = np.convolve(heard, np.ones(width) / width, "valid")
    return 10.0 * np.log10(np.max(run) + 1e-12)


def bands(power, freqs, count=28, low=60.0, high=10000.0):
    edges = np.geomspace(low, min(high, freqs[-1]), count + 1)
    out = np.zeros((len(power), count))
    for i in range(count):
        inside = (freqs >= edges[i]) & (freqs < edges[i + 1])
        out[:, i] = power[:, inside].sum(axis=1) if inside.any() else 0.0
    return 10.0 * np.log10(out + 1e-11)


def longest_even(power, freqs, hop):
    """Seconds of noise between 1 and 9 kHz that neither swells nor fades, while it is worth hearing."""
    inside = (freqs > 1000.0) & (freqs < min(9000.0, freqs[-1] * 0.95))
    part = power[:, inside] + 1e-14
    level = 10.0 * np.log10(part.sum(axis=1))
    total = 10.0 * np.log10(power.sum(axis=1) + 1e-14)
    flat = np.exp(np.mean(np.log(part), axis=1)) / np.mean(part, axis=1)
    worth = (level > np.max(total) - 22.0) & (flat > 0.20)
    best = 0
    i = 0
    while i < len(level):
        if not worth[i]:
            i += 1
            continue
        j, low, high = i, level[i], level[i]
        while j < len(level) and worth[j] and max(high, level[j]) - min(low, level[j]) <= 3.0:
            low, high = min(low, level[j]), max(high, level[j])
            j += 1
        best = max(best, j - i)
        i += 1
    return best * hop


def likeness(a, b):
    """How alike two band pictures are, moved against each other for the best fit."""
    if len(a) > len(b):
        a, b = b, a
    size = max(len(b), 4)
    best = -1.0
    for shift in range(-min(12, size // 3), min(12, size // 3) + 1, 1 if size < 80 else 3):
        first, second = np.full((size, a.shape[1]), a.min()), np.full((size, a.shape[1]), b.min())
        second[:len(b)] = b
        start = max(0, shift)
        part = a[max(0, -shift):][:size - start]
        first[start:start + len(part)] = part
        # Below 45 dB under the top nobody hears a difference.
        first, second = np.maximum(first, a.max() - 45.0), np.maximum(second, b.max() - 45.0)
        x, y = first - first.mean(axis=0), second - second.mean(axis=0)
        if x.std() > 0.0 and y.std() > 0.0:
            best = max(best, float(np.sum(x * y) / np.sqrt(np.sum(x ** 2) * np.sum(y ** 2))))
    return best


def about(name):
    rows, pictures = [], []
    for path in takes(name):
        sig, rate = read(path)
        power, freqs, hop = frames(sig, rate)
        total = power.sum(axis=1)
        heard = total > np.max(total) * 10 ** -2.5
        middle = (power @ freqs) / (total + 1e-20)
        peak = np.max(np.abs(sig)) + 1e-12
        edge = max(2, int(0.002 * rate))
        padded = np.concatenate([[0.0], sig, [0.0]])
        jumps = np.abs(np.diff(padded)) / peak
        rows.append([len(sig) / rate, loudest(sig, rate), 20 * np.log10(peak), abs(sig[0]) / peak, np.max(jumps[-edge:]),
                     np.average(middle[heard], weights=total[heard]), np.std(np.log2(middle[heard])),
                     np.std(10 * np.log10(total[heard])), longest_even(power, freqs, hop), abs(np.mean(sig)), np.sum(np.abs(sig) > 0.99)])
        fine, fine_freqs, _hop = frames(sig, rate, 0.012 if len(sig) < rate else 0.046)
        pictures.append(bands(fine, fine_freqs))
    rows = np.array(rows)
    alike = max([likeness(pictures[i], pictures[j]) for i in range(len(pictures)) for j in range(i)], default=0.0)
    return rows, alike


def table(names):
    print("%-20s %2s %11s %13s %13s %9s %6s %5s %5s %5s %5s" % ("sound", "n", "seconds", "loud dB(A)", "peak dB", "ends", "centre", "moves", "swing", "even", "alike"))
    bad = 0
    for name in names:
        rows, alike = about(name)
        low, high, mean = rows.min(axis=0), rows.max(axis=0), rows.mean(axis=0)
        note = ""
        if high[10] > 0 or high[2] > -0.5 or high[9] > 0.002:
            note += "  <-- CLIPS OR LEANS"
        if name[-4:] != "_hum" and max(high[3], high[4]) > 0.1:
            note += "  <-- CLICK"
        bad += note != ""
        print("%-20s %2d %5.2f-%5.2f %6.1f/%6.1f %6.1f/%6.1f %4.2f/%4.2f %6.0f %5.2f %5.1f %5.2f %5.2f%s"
              % (name, len(rows), low[0], high[0], low[1], high[1], low[2], high[2], high[3], high[4], mean[5], mean[6], mean[7], high[8], alike, note))
    return bad


def pitch_track(sig, rate):
    """The pitch of a syllable, every 5 ms, by how well it fits onto itself."""
    n = int(rate * 0.030)
    out = []
    for at in range(0, max(1, len(sig) - n), int(rate * 0.005)):
        part = sig[at:at + n] - np.mean(sig[at:at + n])
        if np.sqrt(np.mean(part ** 2)) < 0.25 * np.sqrt(np.max(np.convolve(sig ** 2, np.ones(n) / n, "valid"))):
            continue
        size = 4 * n
        fit = np.fft.irfft(np.abs(np.fft.rfft(part, size)) ** 2)[:n] / (np.arange(n, 0, -1))
        first, last = int(rate / 1600.0), int(rate / 75.0)
        area = fit[first:last]
        good = np.nonzero(area > 0.93 * area.max())[0]
        out.append(rate / (first + good[0] + int(np.argmax(area[good[0]:good[0] + 6]))))
    return np.array(out)


def cut_off(sig, rate):
    """How far a click where the syllable ends stands out over what was above 5 kHz just before it, dB."""
    power, freqs, _hop = frames(sig, rate, 0.004)
    high = 10.0 * np.log10(power[:, freqs > 5000.0].sum(axis=1) + 1e-11)
    late = len(high) // 4
    return max((high[i] - np.median(high[max(0, i - 6):i]) for i in range(late, len(high))), default=0.0)


def voices(names):
    """Each syllable is given to the speaker whose other syllables it is nearest to."""
    marks, owner = [], []
    print("%-18s %9s %13s %9s %8s %8s %9s" % ("voice", "pitch Hz", "lowest-highest", "seconds", "centre", "bends", "click dB"))
    for name in names:
        rows, bends = [], []
        for path in takes(name):
            sig, rate = read(path)
            power, freqs, _hop = frames(sig, rate, 0.040)
            track = pitch_track(sig, rate)
            colour = bands(power.sum(axis=0)[None, :], freqs, 12, 200.0, 6000.0)[0]
            middle = float(power.sum(axis=0) @ freqs / power.sum())
            # Where it begins and where it ends is what the ear follows, not the middle between them.
            third = max(1, len(track) // 3)
            first, last = float(np.median(track[:third])), float(np.median(track[-third:]))
            bend = abs(float(np.log2(last / first)))
            bends.append(bend)
            rows.append([np.median(track), len(sig) / rate, middle, cut_off(sig, rate)])
            marks.append(np.concatenate([[3.0 * np.log2(first * last), 6.0 * bend], (colour - colour.mean()) / 12.0]))
            owner.append(name)
        rows = np.array(rows)
        print("%-18s %9.0f %6.0f-%6.0f %9.3f %8.0f %8.2f %9.1f" % (name, np.median(rows[:, 0]), rows[:, 0].min(), rows[:, 0].max(), rows[:, 1].mean(), rows[:, 2].mean(), np.mean(bends), rows[:, 3].max()))
    marks = np.array(marks)
    wrong = 0
    print("\nHow far apart (1.0: as far as two syllables of the same person are)")
    for i, mark in enumerate(marks):
        far = {name: np.median([np.linalg.norm(mark - marks[j]) for j in range(len(marks)) if owner[j] == name and j != i]) for name in names}
        nearest = min(far, key=far.get)
        if nearest != owner[i]:
            wrong += 1
            print("  a syllable of %s sounds like %s" % (owner[i], nearest))
    inside = np.mean([np.linalg.norm(marks[i] - marks[j]) for i in range(len(marks)) for j in range(i) if owner[i] == owner[j]])
    print("%-18s" % "" + "".join("%9s" % n.replace("voice_", "")[:8] for n in names))
    for a in names:
        print("%-18s" % a + "".join("%9.1f" % (np.mean([np.linalg.norm(marks[i] - marks[j]) for i in range(len(marks)) for j in range(len(marks)) if owner[i] == a and owner[j] == b and i != j]) / inside) for b in names))
    print("VOICES %d of %d syllables are nearest to somebody else" % (wrong, len(marks)))
    return wrong


def recording(path, longest=200.0):
    """What comes back in a recorded room: how alike the room is to itself, moved by every time from
    one second up. A row of the same sound at the same distance would stand out as a peak."""
    sig, rate = read(path)
    power, freqs, hop = frames(sig, rate, 0.092)
    picture = bands(power, freqs, 24)
    total = 10 * np.log10(power.sum(axis=1) + 1e-12)
    rises = np.maximum(np.diff(np.maximum(picture, picture.max() - 60.0), axis=0), 0.0)  # what begins, in each band
    rises -= rises.mean(axis=0)
    size = 2 ** int(np.ceil(np.log2(2 * len(rises))))
    fit = np.fft.irfft((np.abs(np.fft.rfft(rises, size, axis=0)) ** 2).sum(axis=1), size)[:len(rises)]
    lags = np.arange(len(rises)) * hop
    fit = fit / fit[0] * len(rises) / np.maximum(len(rises) - np.arange(len(rises)), 1)
    wanted = (lags >= 1.0) & (lags <= min(longest, lags[-1] * 0.6))
    top = np.argsort(np.where(wanted, fit, -1.0))[::-1][:3]
    spread = np.std(fit[wanted])
    print("%s: %.0f s, median %.1f dB(A), loudest %.1f, quietest tenth %.1f" % (os.path.basename(path), len(sig) / rate, np.median(total), np.max(total), np.percentile(total, 10)))
    print("  likeness to itself: " + ", ".join("%.3f at %.1f s" % (fit[i], lags[i]) for i in top) + "  (chance is about %.3f)" % (4.0 * spread))
    print("  evenest noise over 1 kHz: %.2f s" % longest_even(power, freqs, hop))
    return fit[top[0]], lags[top[0]]


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["--voices"]:
        sys.exit(1 if voices(args[1:] or ["voice_low", "voice_high", "voice_eva", "voice_birgitta", "voice_zeb", "voice_gittan"]) else 0)
    if args[:1] == ["--recording"]:
        for one in args[1:]:
            recording(one)
        sys.exit(0)
    sys.exit(1 if table(args) else 0)
