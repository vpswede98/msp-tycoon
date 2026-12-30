"""The Wilhelm scream, for the man who falls off his ladder: cut out of the tape it was recorded on.

Run from the project root:
    python tools/audio/cut_wilhelm.py                    write assets/sounds/surge_scream_1.wav
    python tools/audio/cut_wilhelm.py --takes <folder>   write every scream on the tape as 1.wav to 6.wav, and
                                                         all.wav, where take 3 has three beeps in front of it

The tape is tools/audio/source/Wilhelm_CS_USC.wav, untouched: 39 seconds, with the tone and the voices at the
beginning, and one man who screams six times (CREDITS.md says where it is from). The fourth is the one from the
films. It is cut where the tape is quiet before and after it, and nothing else is done to it but the level and
the sample rate of the game. The air and the houses come from the game (game/devices/street_surge.gd).

Output: 44.1 kHz, 16-bit, mono WAV. Needs numpy.
"""
import hashlib
import os
import struct
import sys

import numpy as np

import make_sounds as base
from make_sounds import RATE, finish, samples

TAPE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "source", "Wilhelm_CS_USC.wav")
SHA1 = "76d3ccb36da6655ee551abcf0407424266d23bea"
## From and to, in seconds on the tape. Between them somebody talks.
TAKES = [(13.85, 14.95), (16.63, 17.72), (22.69, 23.62), (27.23, 28.43), (30.74, 31.94), (34.50, 35.70)]
CHOSEN = 4
FADE = 0.09  # the last of it is under the noise of the tape by then


def tape():
    """The whole tape, -1 to 1, and its rate. 24 bits, one channel."""
    with open(TAPE, "rb") as f:
        raw = f.read()
    if hashlib.sha1(raw).hexdigest() != SHA1:
        sys.exit("%s is not the tape as it came" % TAPE)
    at, rate = 12, 0
    while at + 8 <= len(raw):
        name, size = raw[at:at + 4], struct.unpack("<I", raw[at + 4:at + 8])[0]
        if name == b"fmt ":
            kind, channels, rate, _, _, bits = struct.unpack("<HHIIHH", raw[at + 8:at + 24])
            assert (kind, channels, bits) == (1, 1, 24)
        elif name == b"data":
            bytes_ = np.frombuffer(raw[at + 8:at + 8 + size], np.uint8).reshape(-1, 3).astype(np.int32)
            whole = bytes_[:, 0] | bytes_[:, 1] << 8 | bytes_[:, 2] << 16
            return np.where(whole >= 1 << 23, whole - (1 << 24), whole) / float(1 << 23), rate
        at += 8 + size + size % 2
    sys.exit("%s has no sound in it" % TAPE)


def take(number):
    sound, rate = tape()
    start, end = TAKES[number - 1]
    step = rate // 100  # so that it comes out even in the game's rate as well
    n = int(round((end - start) * rate)) // step * step
    first = int(round(start * rate))
    # A little more than is wanted on each side: the change of rate takes the ends for neighbours.
    wide = sound[first - 10 * step:first + n + 10 * step]
    out = np.fft.irfft(np.fft.rfft(wide)[:len(wide) * RATE // rate // 2 + 1], len(wide) * RATE // rate) * RATE / rate
    edge = 10 * step * RATE // rate
    return finish(out[edge:-edge], -1.5, fade_out=FADE)


if __name__ == "__main__":
    if "--takes" in sys.argv:
        base.OUT = os.path.abspath(sys.argv[sys.argv.index("--takes") + 1])
        os.makedirs(base.OUT, exist_ok=True)
        beep = 0.12 * np.sin(2.0 * np.pi * 880.0 * np.arange(samples(0.09)) / RATE) * np.hanning(samples(0.09))
        every = []
        for number in range(1, len(TAKES) + 1):
            base.write(str(number), take(number))
            every += [np.zeros(samples(0.9))] + [beep, np.zeros(samples(0.12))] * number + [np.zeros(samples(0.4)), take(number)]
        base.write("all", np.concatenate(every))
        print("TAKES_OK %d in %s" % (len(TAKES), base.OUT))
    else:
        base.write("surge_scream_1", take(CHOSEN))
        sys.exit(1 if base.verify(["surge_scream_1"]) else 0)
