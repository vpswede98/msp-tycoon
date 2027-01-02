"""Synthesise the second-hand switch in our office into assets/sounds/.

Run from the project root:
    python tools/audio/make_console_sounds.py              write every file
    python tools/audio/make_console_sounds.py --verify     also print levels and check the seam

k24_fan.wav     Two fans of 40 mm behind bent wire, going round. game/devices/k24_view.gd plays it slower while they come up and run down, so
                there is no other sound for that.
k24_button_N    The small grey button on its front: in, and out again.
"""
import sys

import numpy as np

import make_sounds as base
from make_room_sounds import as_loop, tone, unit, wander, write_half
from make_sounds import SEED, burst, lowpass, mix, modes, noise


def k24_fan(rng):
    """Small, fast and near: more air than hum. The two do not go equally fast, and that is heard as a slow beat. One of them has a dry bearing."""
    seconds = 31.0
    air = unit(noise(rng, seconds, 420.0, 4600.0, order=1.1, tilt=-2.6)) * (1.0 + 0.07 * wander(rng, seconds, 1.1))
    low = unit(noise(rng, seconds, 120.0, 420.0, order=1.2, tilt=-3.0))
    out = 1.0 * air + 0.40 * low
    for turns, level in ((121.0, 1.0), (118.6, 0.8)):                 # rounds a second, and seven blades
        breath = 1.0 + 0.16 * wander(rng, seconds, 0.7)
        for blade, part in ((1, 0.06), (2, 0.05), (7, 0.44), (14, 0.20), (21, 0.075), (28, 0.03)):
            out = out + level * part * breath * tone(rng, seconds, turns * blade, 0.0016)
    dry = unit(noise(rng, seconds, 1900.0, 3300.0, order=1.6, tilt=0.0)) * np.clip(tone(rng, seconds, 118.6, 0.0016), 0.0, 1.0) ** 3
    out = out + 0.22 * dry * (1.0 + 0.6 * wander(rng, seconds, 0.35))
    return as_loop(lowpass(out, 5200.0, order=1.0))


def k24_button(rng, down):
    """A hard little button on a tin front: a dull tick that way, a lighter one back."""
    hz = rng.uniform(1700.0, 2000.0) * (1.0 if down else 1.28)
    parts = [(burst(rng, 0.003, 1200.0, 6000.0, 0.0012), 0.0, 0.55), (modes(rng, 0.05, [(hz, 0.006, 1.0), (hz * 2.3, 0.003, 0.4), (410.0, 0.014, 0.5 if down else 0.2)]), 0.0006, 0.8)]
    return lowpass(mix(parts), 7000.0, 1.0)


def build():
    write_half("k24_fan", k24_fan(np.random.default_rng([SEED, 751, 1])), loop=True)
    names = ["k24_fan"]
    for name, seed, down in (("k24_button_in", 752, True), ("k24_button_out", 753, False)):
        for take in range(1, 4):
            base.write("%s_%d" % (name, take), k24_button(np.random.default_rng([SEED, seed, take]), down))
        names.append(name)
    return names


if __name__ == "__main__":
    written = build()
    print("CONSOLE_SOUNDS wrote %s" % ", ".join(written))
    if "--verify" in sys.argv:
        from measure_sounds import table
        sys.exit(1 if table(written) else 0)
