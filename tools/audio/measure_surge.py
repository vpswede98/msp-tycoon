"""How loud everything is when the generator feeds the street, from what record_surge.gd recorded.

    python tools/audio/measure_surge.py <folder>

For each place, in dB(A), the loudest 40 milliseconds and the mean of each part, from the street alone and from
all the rest (the generator, the night), and how far the one is over the other. The arc's first crack is found
in the street's own recording, and every time counts from there.
"""
import os
import sys
import wave

import numpy as np

# From lineman.gd: (what, from, to)
PARTS = [("crack", 0.0, 0.14), ("yell", 0.27, 1.12), ("its echo", 1.17, 1.36), ("scream", 1.38, 2.40), ("landing", 2.70, 2.93), ("ladder down", 2.95, 3.25),
         ("quiet", 3.80, 4.40), ("grumbling", 4.47, 5.90)]


def read(path):
    with wave.open(path) as w:
        data = np.frombuffer(w.readframes(-1), "<i2").astype(float) / 32768.0
        return data.reshape(-1, w.getnchannels()), w.getframerate()


def heard(sig, rate):
    """The power of both ears together after the A curve, smoothed over 40 ms."""
    out = 0.0
    freqs = np.fft.rfftfreq(len(sig), 1.0 / rate)
    f2 = np.maximum(freqs, 1.0) ** 2
    curve = 1.2589 * 12194.0 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    for ear in sig.T:
        out = out + np.fft.irfft(np.fft.rfft(ear) * curve, len(ear)) ** 2
    width = int(rate * 0.040)
    total = np.cumsum(np.concatenate([[0.0], out / sig.shape[1]]))
    return np.maximum((total[width:] - total[:-width]) / width, 1e-12)


def db(power):
    return 10.0 * np.log10(power)


folder = sys.argv[1]
for place in ("generator", "doorway", "bench"):
    everything, rate = read(os.path.join(folder, place + "_all.wav"))
    street, _ = read(os.path.join(folder, place + "_street.wav"))
    n = min(len(everything), len(street))
    a, b = everything[:n], street[:n]
    zero = int(np.argmax(np.abs(b).max(1) > 0.02))
    print("%s: the first crack at %.2f s, highest sample %.1f dB" % (place, zero / rate, 20 * np.log10(np.abs(a).max())))
    print("  %-12s %9s %9s %11s %9s" % ("", "loudest", "mean", "the rest", "over it"))
    for what, start, end in PARTS:
        part = slice(zero + int(start * rate), zero + int(end * rate))
        # The limiter on the master is a few milliseconds late while it is on.
        off = min(range(0, 200), key=lambda k: float(np.sum((a[part.start + k:part.stop + k] - b[part]) ** 2)))
        s, r = heard(b[part], rate), heard(a[part.start + off:part.stop + off] - b[part], rate)
        print("  %-12s %9.1f %9.1f %11.1f %9.1f" % (what, db(s.max()), db(s.mean()), db(r.mean()), db(s.mean()) - db(r.mean())))
