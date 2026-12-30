"""What the fibre at the sawmill is hung up with: assets/models/sawmill_ladders.glb, in the coordinates of build_sawmill.gd.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_ladders.py

Three ladders that stand there for reasons of their own. Rolf's aluminium one leans on the edge of the hut's roof, since the gutters
are not going to clean themselves. A wooden one, mended once, leans on the barge board of the shed and goes up to the aerial, from when the lads had a television
in there. The one on the saw house is iron and bolted to the wall, for the chimney sweep. It was galvanized once, and stands on the ground.
Where they stand is in LADDERS here and in _ladders() in build_sawmill.gd: the same figures.
Every hook is a bent eye of galvanized wire on a board, and by each hole there is a stub of grey pipe.
"""
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
from outside_kit import C, Mesh, mix, save, shade  # noqa: E402

OUT = os.path.join(kit.out_dir(sys.argv), "sawmill_ladders.glb")
C.update({name: kit.srgb(value) for name, value in {
    "alu": "#A9ADAD", "alu_worn": "#7E8383", "rubber": "#1C1C1B", "sticker": "#B9962E", "old_pine": "#8F8370", "new_pine": "#C9A874",
    "black": "#131313", "iron": "#54453B", "iron_rust": "#7A4A2E", "zinc_old": "#A3A69F", "galv": "#8E9593", "pipe_grey": "#77797A", "rope": "#8E8064",
}.items()})

# foot and top of the middle between the rails: (x, y, z)
LADDERS = {
    "hut": ((6.10, -0.57, -2.10), (5.17, 2.92, -2.10)),
    "shed": ((12.62, -0.60, -19.22), (13.654, 4.45, -19.22)),
    "sawhouse": ((37.00, -0.62, -46.56), (37.00, 3.55, -46.56)),
}
# The eye of each hook, and the wall behind it.
HOOKS = {"hut": (5.105, 2.27, -2.52), "shed": (13.41, 4.32, -19.72), "sawhouse": (36.60, 3.02, -46.665)}


def at(foot, top, t):
    return tuple(a + (b - a) * t for a, b in zip(foot, top))


def aluminium(m, rng):
    foot, top = LADDERS["hut"]
    for side in (-1, 1):
        z = foot[2] + side * 0.19
        for lift, tone in ((0.0, C["alu"]),):
            a, b = (foot[0], foot[1] + 0.03, z), (top[0], top[1], z)
            # A rail is a box section: two sticks and what is between them.
            m.stick(a, b, 0.026, 0.026, tone, 4)
            m.stick((a[0] + 0.035, a[1], z), (b[0] + 0.035, b[1], z), 0.020, 0.020, shade(tone, 0.9), 4)
        m.box((foot[0] + 0.01, foot[1] + 0.02, z), (0.11, 0.07, 0.055), C["rubber"], bottom=True)
    steps = 12
    for i in range(steps):
        p = at(foot, top, (i + 0.85) / (steps + 0.4))
        worn = 0.75 if i < 7 else 0.95
        m.stick((p[0] + 0.012, p[1], p[2] - 0.185), (p[0] + 0.012, p[1], p[2] + 0.185), 0.016, 0.016, shade(C["alu"], worn), 6)
    p = at(foot, top, 0.40)
    m.box((p[0] + 0.045, p[1], p[2] - 0.215), (0.030, 0.17, 0.004), C["sticker"])
    # Somebody ties it to the gutter board when it blows.
    q = at(foot, top, 0.865)
    m.path([(q[0] - 0.02, q[1], q[2] + 0.21), (q[0] - 0.05, q[1] - 0.05, q[2] + 0.25), (q[0] - 0.02, q[1] - 0.34, q[2] + 0.24), (q[0] + 0.02, q[1] - 0.52, q[2] + 0.22)], 0.006, C["rope"], 4)


def wooden(m, rng):
    foot, top = LADDERS["shed"]
    for side in (-1, 1):
        a = (foot[0], foot[1] - 0.05, foot[2] + side * 0.225)
        b = (top[0], top[1], top[2] + side * 0.185)
        m.stick(a, b, 0.036, 0.029, shade(C["old_pine"], 0.92 + 0.06 * side), 6)
    steps = 16
    for i in range(steps):
        t = (i + 0.9) / (steps + 0.5)
        p, half = at(foot, top, t), 0.235 - 0.045 * t
        if i == 4:
            # The one that broke. A lath and four nails.
            m.box((p[0] - 0.045, p[1], p[2]), (0.024, 0.050, half * 2 + 0.07), C["new_pine"], bottom=True)
            for side in (-1, 1):
                for up in (-0.012, 0.012):
                    m.box((p[0] - 0.059, p[1] + up, p[2] + side * half), (0.004, 0.007, 0.007), C["iron"])
            continue
        m.stick((p[0], p[1], p[2] - half), (p[0], p[1] + rng.uniform(-0.008, 0.008), p[2] + half), 0.0165, 0.0165, shade(C["old_pine"], rng.uniform(0.74, 1.02)), 6)


def iron(m, rng):
    foot, top = LADDERS["sawhouse"]
    for side in (-1, 1):
        x = foot[0] + side * 0.20
        m.box((x, (foot[1] + top[1]) / 2, foot[2]), (0.012, top[1] - foot[1], 0.050), mix(C["zinc_old"], C["iron_rust"], 0.12), foot=0.75, bottom=True)
        for y in (0.35, 1.75, 3.20):
            m.box((x, y, (foot[2] - 46.76) / 2), (0.040, 0.030, 46.76 + foot[2] + 0.02), C["iron"], bottom=True)
    for i in range(14):
        y = -0.48 + 0.30 * i
        if y > top[1] - 0.05:
            break
        m.stick((foot[0] - 0.20, y, foot[2]), (foot[0] + 0.20, y, foot[2]), 0.0125, 0.0125, mix(C["zinc_old"], C["iron_rust"], rng.uniform(0.02, 0.30)), 6)


def aerial(m, rng):
    x, z = 13.50, -19.72
    m.stick((x, 2.30, z), (x, 5.55, z), 0.021, 0.021, C["galv"], 8)
    for y in (2.55, 3.20):
        m.box(((x + 14.0) / 2, y, z), (14.0 - x, 0.032, 0.032), shade(C["galv"], 0.8), bottom=True)
        m.box((13.985, y, z), (0.012, 0.16, 0.10), shade(C["galv"], 0.75))
        m.box((x, y, z), (0.060, 0.050, 0.060), shade(C["galv"], 0.7), bottom=True)
    # Toward the mast in Gävle. One of its arms has been bent by a crow.
    boom_a, boom_b = (x - 0.10, 5.40, z - 0.62), (x + 0.06, 5.40, z + 0.42)
    m.stick(boom_a, boom_b, 0.011, 0.011, C["alu_worn"], 5)
    for i in range(8):
        t = i / 7
        c = tuple(a + (b - a) * t for a, b in zip(boom_a, boom_b))
        half = 0.17 + 0.13 * t
        droop = -0.09 if i == 2 else 0.0
        m.stick((c[0] - half, c[1] + 0.01 + droop, c[2] + 0.02 * half), (c[0], c[1] + 0.01, c[2]), 0.004, 0.004, C["alu_worn"], 4)
        m.stick((c[0], c[1] + 0.01, c[2]), (c[0] + half, c[1] + 0.01, c[2] - 0.02 * half), 0.004, 0.004, C["alu_worn"], 4)
    m.box((x - 0.01, 5.36, z + 0.02), (0.055, 0.075, 0.04), C["black"], bottom=True)
    # Its lead has come loose from the top and was wound round the pipe.
    m.path([(x, 5.33, z + 0.02), (x + 0.028, 5.0, z + 0.01), (x - 0.020, 4.75, z + 0.024), (x + 0.018, 4.5, z - 0.024), (x - 0.02, 4.52, z + 0.02), (x - 0.05, 4.62, z + 0.04)], 0.0035, C["black"], 4)


def hook(m, eye, out):
    """An eye of wire, open upward on one side so that a cable can be laid in it. `out` is the way it points from what it sits on."""
    x, y, z = eye
    ox, oz = out
    back = (x - ox * 0.055, z - oz * 0.055)
    m.box((back[0] - ox * 0.004, y + 0.01, back[1] - oz * 0.004), (0.010 + abs(oz) * 0.034, 0.085, 0.010 + abs(ox) * 0.034), C["galv"], bottom=True)
    r = 0.020
    ring = [(back[0], y + 0.012, back[1]), (x - ox * r, y - 0.004, z - oz * r), (x - ox * r * 0.6, y - r, z - oz * r * 0.6), (x + ox * r * 0.5, y - r, z + oz * r * 0.5), (x + ox * r, y - 0.002, z + oz * r), (x + ox * r * 0.9, y + 0.024, z + oz * r * 0.9)]
    m.path(ring, 0.0036, C["galv"], 5)


def stub(m, a, b):
    """The end of a pipe through a wall, with putty round it."""
    m.stick(a, b, 0.0125, 0.0125, C["pipe_grey"], 9)
    m.stick(a, b, 0.0085, 0.0085, C["black"], 7)
    m.stick(a, tuple(p + (q - p) * 0.12 for p, q in zip(a, b)), 0.026, 0.017, shade(C["stone"], 1.05), 9)


rng = random.Random(41)
ladders = Mesh("Ladders", 41)
aluminium(ladders, rng)
wooden(ladders, rng)
iron(ladders, rng)
aerial(ladders, rng)
hooks = Mesh("Hooks", 42)
hook(hooks, HOOKS["hut"], (1, 0))
hook(hooks, HOOKS["shed"], (-1, 0))
hook(hooks, HOOKS["sawhouse"], (0, 1))
stub(hooks, (5.040, 1.945, -2.49), (5.085, 1.935, -2.49))
stub(hooks, (36.60, 2.45, -46.76), (36.60, 2.44, -46.715))
if __name__ == "__main__":
    save([(ladders, "Outside"), (hooks, "Outside")], "SawmillLadders", OUT)
