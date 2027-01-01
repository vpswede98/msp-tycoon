"""The packing room at Barometerboden itself: trim, the deep window, the door and its bell, the curtain to the old shop and the sign
over it, the lamp and the mat. See tools/blender/baro_kit.py and tools/godot/build_barometerboden.gd.

    blender -b --factory-startup --python tools/blender/make_baro_room.py
"""
import math
import os
import random
import sys

import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import extrude, flat, moving, r, save, write  # noqa: E402

FRONT = (90, 0, 0)
X0, X1, Z0, Z1, HIGH = -2.40, 2.40, -2.60, 2.30, 2.80
kit.MATERIALS.update({
    "BaroShadeIn": ("#F2DDB0", 0.0, 0.6, 1.5, 1.0),
    "BaroBulb": ("#FFE3B4", 0.0, 0.4, 7.0, 1.0),
})
bk.COLOURS.update({"Stain": ("#4A3020", bk.POLISHED), "StainPale": ("#5E4029", bk.POLISHED), "SnowWet": ("#C9D2D8", bk.CARD), "Cotton": ("#DAD8D0", bk.CARD), "DoorGreen": ("#3F5144", bk.SATIN), "DoorGreenOld": ("#34443A", bk.SATIN),
                   "CordBrown": ("#4A3526", bk.CARD)})


def lath(b, wall, a, c, low, high, out, mat, bevel=0.003, off=0.0):
    """A board along a wall, from a to c, `out` into the room. N and S run along x, W and E along z."""
    mid, long, y, h = (a + c) / 2, abs(c - a), (low + high) / 2, high - low
    if wall in "NS":
        z = Z0 + out / 2 + off if wall == "N" else Z1 - out / 2 - off
        b.box((long, out, h), r(mid, y, z), mat, bevel=bevel)
    else:
        x = X0 + out / 2 + off if wall == "W" else X1 - out / 2 - off
        b.box((out, long, h), r(x, y, mid), mat, bevel=bevel)


def baro_trim():
    m = kit.Model("BaroTrim")
    b = m.root
    runs = [("N", X0, 0.865), ("N", 1.835, X1), ("W", Z0, Z1), ("S", X0, 0.105), ("S", 1.195, X1), ("E", Z0, Z1)]
    for wall, a, c in runs:
        lath(b, wall, a, c, 0.0, 0.150, 0.020, "Stain")
        lath(b, wall, a, c, 0.150, 0.168, 0.013, "Stain", 0.004)
    for wall, a, c in [("N", X0, 0.865), ("N", 1.835, X1), ("W", Z0, -1.20), ("W", 0.20, Z1), ("S", X0, 0.105), ("S", 1.195, X1), ("E", Z0, Z1)]:
        lath(b, wall, a, c, 0.985, 1.030, 0.024, "StainPale", 0.006)
        lath(b, wall, a, c, 1.030, 1.042, 0.038, "Stain", 0.004)
    for wall, a, c in [("N", X0, X1), ("W", Z0, Z1), ("S", X0, X1), ("E", Z0, Z1)]:
        lath(b, wall, a, c, HIGH - 0.075, HIGH, 0.022, "FramePaint", 0.004)
        lath(b, wall, a, c, HIGH - 0.030, HIGH, 0.052, "FramePaint", 0.008)
    # Round the door to the yard, the way to the shop and the window. The feet are thicker, and have been kicked.
    for wall, a, c, top in (("S", 0.20, 1.10, 2.06), ("N", 0.95, 1.75, 2.46)):
        for side in (a - 0.0475, c + 0.0475):
            lath(b, wall, side - 0.0475, side + 0.0475, 0.19, top, 0.024, "FramePaint", 0.004)
            lath(b, wall, side - 0.030, side + 0.030, 0.19, top, 0.030, "FramePaint", 0.004)
            lath(b, wall, side - 0.052, side + 0.052, 0.0, 0.19, 0.032, "FrameWorn", 0.004)
        lath(b, wall, a - 0.105, c + 0.105, top, top + 0.095, 0.026, "FramePaint", 0.004)
        lath(b, wall, a - 0.125, c + 0.125, top + 0.095, top + 0.113, 0.044, "FramePaint", 0.005)
    # What lines the two openings.
    for x in (0.957, 1.743):
        b.box((0.014, 0.15, 2.46), r(x, 1.23, Z0 - 0.075), "FramePaint", bevel=0.0)
    b.box((0.80, 0.15, 0.014), r(1.35, 2.453, Z0 - 0.075), "FramePaint", bevel=0.0)
    b.box((0.772, 0.060, 0.050), r(1.35, 2.045, Z0 - 0.072), "FramePaint", bevel=0.005)
    for x in (0.207, 1.093):
        b.box((0.014, 0.50, 2.06), r(x, 1.03, Z1 + 0.325), "FrameWorn", bevel=0.0)
        b.box((0.024, 0.030, 2.04), r(x + (0.010 if x < 0.6 else -0.010), 1.02, Z1 + 0.086), "FrameWorn", bevel=0.002)
    b.box((0.90, 0.50, 0.014), r(0.65, 2.053, Z1 + 0.325), "FrameWorn", bevel=0.0)
    b.box((0.88, 0.16, 0.022), r(0.65, 0.007, Z1 + 0.060), "PineGrey", bevel=0.006)
    b.box((0.90, 0.42, 0.030), r(0.65, -0.012, Z1 + 0.36), "CardGrey", bevel=0.004)
    # The switch by the door, of the sort one turns, and the pipe up from it.
    b.cyl(0.032, 0.006, r(-0.035, 1.30, Z1), "WalnutDark", rot=FRONT, segs=24)
    b.lathe([(0.026, 0), (0.027, 0.010), (0.021, 0.024), (0, 0.027)], "Black", loc=r(-0.035, 1.30, Z1 - 0.006), rot=FRONT, segs=24)
    b.box((0.007, 0.016, 0.026), r(-0.035, 1.30, Z1 - 0.038), "Black", rot=(0, 34, 0), bevel=0.003)
    b.tube([r(-0.035, 1.33, Z1 - 0.008), r(-0.035, 2.725, Z1 - 0.008)], 0.0055, "FramePaint", segs=8, smooth=False)
    for y in (1.52, 1.96, 2.42):
        b.box((0.022, 0.012, 0.010), r(-0.035, y, Z1 - 0.006), "FramePaint", bevel=0.002)
    save(m, "baro_trim")


def baro_window():
    """1.20 by 1.42 in a wall of 0.55. The room is at -Y. Double panes, with cotton wool and dried flowers between them for the winter."""
    m = kit.Model("BaroWindow")
    b = m.root
    w, h, deep = 1.20, 1.42, 0.44
    white = "FramePaint"
    # The sill has been leaned on.
    b.box((w + 0.20, deep + 0.045, 0.032), (0, (deep - 0.045) / 2, 0.0), "FrameWorn", bevel=0.007, segs=2)
    b.box((w + 0.14, 0.020, 0.060), (0, -0.012, -0.046), white, bevel=0.005)
    for s in (-1, 1):
        x = s * (w / 2 + 0.0475)
        b.box((0.095, 0.024, h + 0.02), (x, -0.012, h / 2 + 0.02), white, bevel=0.004)
        b.box((0.060, 0.030, h + 0.02), (x, -0.015, h / 2 + 0.02), white, bevel=0.004)
        # The sides, with a panel in each.
        b.box((0.012, deep, h), (s * (w / 2 - 0.006), deep / 2, h / 2 + 0.012), white, bevel=0.0)
        for z0, z1 in ((0.07, 0.62), (0.70, 1.34)):
            for zz in (z0, z1):
                b.box((0.010, deep - 0.12, 0.012), (s * (w / 2 - 0.014), deep / 2 - 0.02, zz), white, bevel=0.002)
            for yy in (0.045, deep - 0.085):
                b.box((0.010, 0.012, z1 - z0), (s * (w / 2 - 0.014), yy, (z0 + z1) / 2), white, bevel=0.002)
    b.box((w + 0.21, 0.026, 0.095), (0, -0.013, h + 0.0475), white, bevel=0.004)
    b.box((w + 0.25, 0.044, 0.018), (0, -0.022, h + 0.104), white, bevel=0.005)
    b.box((w, deep, 0.012), (0, deep / 2, h - 0.006), white, bevel=0.0)
    y = deep - 0.030
    for x in (-w / 2 + 0.036, w / 2 - 0.036):
        b.box((0.048, 0.110, h), (x, y, h / 2), white, bevel=0.003)
    b.box((w - 0.03, 0.110, 0.048), (0, y, h - 0.030), white, bevel=0.003)
    b.box((w - 0.03, 0.110, 0.040), (0, y, 0.036), white, bevel=0.003)
    b.box((0.070, 0.080, h - 0.06), (0, y, h / 2), white, bevel=0.008, segs=2)
    cross = 0.985
    b.box((w - 0.08, 0.080, 0.070), (0, y, cross), white, bevel=0.008, segs=2)
    glass = m.part("Glass", weighted=False)
    for s in (-1, 1):
        x0, x1 = (0.035, w / 2 - 0.060)
        cx = s * (x0 + x1) / 2
        for z0, z1, bars in ((0.056, cross - 0.035, (0.335, 0.62)), (cross + 0.035, h - 0.054, ())):
            for x in (x0 + 0.019, x1 - 0.019):
                b.box((0.038, 0.034, z1 - z0), (s * x, y - 0.048, (z0 + z1) / 2), white, bevel=0.003)
            for z in (z0 + 0.019, z1 - 0.019):
                b.box((x1 - x0 - 0.074, 0.034, 0.038), (cx, y - 0.048, z), white, bevel=0.003)
            for z in bars:
                b.box((x1 - x0 - 0.074, 0.024, 0.018), (cx, y - 0.046, z), white, bevel=0.002)
                b.box((x1 - x0 - 0.074, 0.024, 0.018), (cx, y + 0.040, z), white, bevel=0.002)
            glass.box((x1 - x0 - 0.070, 0.003, z1 - z0 - 0.070), (cx, y - 0.046, (z0 + z1) / 2), "BaroPane", bevel=0.0)
        # A hook to each half, and a stay that is never used.
        b.tube([(s * 0.052, y - 0.068, 0.50), (s * 0.052, y - 0.078, 0.47), (s * 0.018, y - 0.076, 0.462)], 0.0024, "Iron", segs=6, step=0.01)
        b.cyl(0.0060, 0.050, (s * (w / 2 - 0.050), y - 0.070, 0.20), "SteelDark", segs=8)
        b.cyl(0.0060, 0.050, (s * (w / 2 - 0.050), y - 0.070, 0.74), "SteelDark", segs=8)
    # Cotton wool, and four everlasting flowers from an August a long time ago.
    rng = random.Random(9)
    for s in (-1, 1):
        for k in range(9):
            x = s * (0.085 + 0.050 * k)
            b.lathe([(0, 0), (0.024, 0.004), (0.031, 0.016), (0.022, 0.030), (0, 0.036)], "Cotton", loc=(x, y, 0.066 + rng.uniform(-0.003, 0.004)), scale=(1.15, 0.9, rng.uniform(0.75, 1.1)), segs=8)
        for x, mat in ((s * 0.17, "RedPaint"), (s * 0.38, "MoraGold")):
            b.lathe([(0, 0), (0.012, 0.003), (0.015, 0.009), (0.006, 0.013), (0, 0.012)], mat, loc=(x, y - 0.012, 0.096), rot=(38, 0, 12 * s), segs=9)
    # What has blown against the outside.
    for s in (-1, 1):
        b.box((0.44, 0.030, 0.030), (s * 0.29, y + 0.062, 0.070), "SnowWet", rot=(0, s * 3, 0), bevel=0.012, segs=2)
    save(m, "baro_window")


def baro_door():
    """The leaf from its hinge at x 0 to -0.90. Its front is the yard. Four panes above, boards below."""
    m = kit.Model("BaroDoor")
    b = m.root
    w, h, t = 0.885, 2.035, 0.044
    mid = -w / 2 - 0.004
    x0, x1, z0, z1 = -0.735, -0.155, 1.050, 1.860
    for x, wide in ((-0.075, 0.142), (-w + 0.071, 0.142)):
        for side, mat in ((-1, "DoorGreen"), (1, "FrameWorn")):
            b.box((wide, t / 2, h), (x, side * t / 4, h / 2 + 0.010), mat, bevel=0.002)
    for z, high in ((h - 0.080, 0.180), (z0 - 0.075, 0.150), (0.120, 0.220)):
        for side, mat in ((-1, "DoorGreen"), (1, "FrameWorn")):
            b.box((x1 - x0 + 0.02, t / 2, high), ((x0 + x1) / 2, side * t / 4, z), mat, bevel=0.002)
    # Boards in the lower half, both sides.
    n = 6
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        for side, mat in ((-1, "DoorGreenOld" if i % 3 == 1 else "DoorGreen"), (1, "FramePaint" if i % 2 else "FrameWorn")):
            b.box(((x1 - x0) / n - 0.004, 0.010, 0.70), (x, side * 0.010, 0.575), mat, bevel=0.002)
    # The panes with their bars.
    glass = m.part("Glass", weighted=False)
    glass.box((x1 - x0, 0.003, z1 - z0), ((x0 + x1) / 2, 0, (z0 + z1) / 2), "BaroPane", bevel=0.0)
    for side, mat in ((-1, "DoorGreen"), (1, "FramePaint")):
        b.box((0.024, 0.016, z1 - z0), ((x0 + x1) / 2, side * 0.0105, (z0 + z1) / 2), mat, bevel=0.003)
        b.box((x1 - x0, 0.016, 0.024), ((x0 + x1) / 2, side * 0.0105, (z0 + z1) / 2 + 0.02), mat, bevel=0.003)
        for x in (x0, x1):
            b.box((0.016, 0.014, z1 - z0), (x, side * 0.012, (z0 + z1) / 2), mat, bevel=0.003)
        for z in (z0, z1):
            b.box((x1 - x0, 0.014, 0.016), ((x0 + x1) / 2, side * 0.012, z), mat, bevel=0.003)
    # Lock, handles, a bolt nobody shoots, hinges.
    for side in (-1, 1):
        y = side * t / 2
        b.box((0.040, 0.004, 0.170), (-w + 0.052, y + side * 0.002, 1.000), "Iron", bevel=0.0015)
        b.cyl(0.0085, 0.040, (-w + 0.052, y + (0 if side > 0 else 0), 1.030), "Iron", rot=(-90 * side, 0, 0), segs=10)
        b.box((0.112, 0.013, 0.017), (-w + 0.100, y + side * 0.044, 1.030), "Iron", bevel=0.005, segs=2)
        b.box((0.0040, 0.0010, 0.0130), (-w + 0.052, y + side * 0.0045, 0.955), "Dark", bevel=0.0)
    b.box((0.022, 0.012, 0.140), (-w + 0.040, t / 2 + 0.006, 1.42), "SteelDark", bevel=0.002)
    b.cyl(0.0050, 0.110, (-w + 0.040, t / 2 + 0.015, 1.365), "Steel", segs=8)
    for z in (0.25, 1.05, 1.80):
        b.cyl(0.0085, 0.105, (-0.003, t / 2 + 0.004, z), "Iron", segs=10, bevel=0.002)
        extrude(b, [(-0.200, z + 0.052), (-0.205, z + 0.060), (-0.200, z + 0.068), (-0.006, z + 0.080), (-0.006, z + 0.040)][::-1], t / 2, t / 2 + 0.004, "Iron")
    # A card in the lowest pane, for whoever stands outside.
    b.box((0.200, 0.0006, 0.110), (-0.300, -0.0032, 1.155), "Label", rot=(0, 1.6, 0), bevel=0.0)
    write(b, "KNACKA HÅRT", 0.0190, (-0.300, -0.0038, 1.168), "PenBlue", rot=(0, 1.6, 0))
    write(b, "HÄR TICKAR DET", 0.0145, (-0.300, -0.0038, 1.128), "PenBlue", rot=(0, 1.6, 0))
    for x in (-0.396, -0.204):
        b.box((0.026, 0.0004, 0.014), (x, -0.0040, 1.206), "Tape", rot=(0, 40 if x < -0.3 else -38, 0), bevel=0.0)
        b.box((0.026, 0.0004, 0.014), (x, 0.0032, 1.206), "Tape", rot=(0, 40 if x < -0.3 else -38, 0), bevel=0.0)
    # Where forty winters of boots have pushed it open.
    rng = random.Random(4)
    for k in range(10):
        b.box((rng.uniform(0.02, 0.09), 0.0004, rng.uniform(0.002, 0.005)), (rng.uniform(-0.70, -0.25), -t / 2 - 0.0003, rng.uniform(0.05, 0.21)), "PineGrey", rot=(0, rng.uniform(-24, 24), 0), bevel=0.0)
    save(m, "baro_door")


def baro_door_bell():
    """The bell over the door: a strip of steel rolled into a curl, that the edge of the door takes with it. The room is at -Y."""
    m = kit.Model("BaroDoorBell")
    b = m.root
    b.box((0.030, 0.010, 0.060), (0, -0.031, 0.030), "BrassOld", bevel=0.002)
    for z in (0.012, 0.048):
        b.cyl(0.0035, 0.002, (0, -0.036, z), "Steel", rot=FRONT, segs=8)
    s = moving(m, "Spring", (0, -0.034, 0.050))
    path = [(0, -0.036, 0.050), (0, -0.060, 0.074), (0, -0.096, 0.078), (0, -0.128, 0.056), (0, -0.134, 0.022), (0, -0.114, -0.002), (0, -0.090, 0.006), (0, -0.084, 0.026)]
    pts = []
    for i in range(len(path) - 1):
        p0, p1, p2, p3 = path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, len(path) - 1)]
        for k in range(5):
            u = k / 5
            pts.append(tuple(0.5 * (2 * p1[c] + (p2[c] - p0[c]) * u + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * u * u + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * u ** 3) for c in range(3)))
    pts.append(path[-1])
    for a, c in zip(pts, pts[1:]):
        dy, dz = c[1] - a[1], c[2] - a[2]
        s.box((0.011, math.hypot(dy, dz) + 0.0006, 0.0011), (0, (a[1] + c[1]) / 2, (a[2] + c[2]) / 2), "Steel", rot=(math.degrees(math.atan2(dz, dy)), 0, 0), bevel=0.0)
    # The bell hangs in the curl.
    s.lathe([(0, 0), (0.006, 0.0), (0.012, -0.006), (0.0155, -0.018), (0.0180, -0.030), (0.0235, -0.038), (0.0220, -0.039), (0.0160, -0.030), (0, -0.026)], "Brass", loc=(0, -0.114, -0.004), segs=18)
    s.lathe([(0, 0), (0.0040, 0.003), (0.0040, 0.007), (0, 0.010)], "Iron", loc=(0, -0.112, -0.048), segs=8)
    s.cyl(0.0008, 0.022, (0, -0.112, -0.040), "Iron", segs=5)
    # The tongue that the door meets.
    s.box((0.011, 0.0011, 0.062), (0, -0.041, 0.022), "Steel", rot=(8, 0, 0), bevel=0.0)
    save(m, "baro_door_bell")


def _folds(part, x0, x1, z0, z1, y, mat, folds, deep, seed, cols=6, rows=5):
    rng = random.Random(seed)
    phase, second = rng.uniform(0, 6), rng.uniform(1.3, 1.9)
    n = folds * cols
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    lines = []
    for j in range(rows + 1):
        v = j / rows
        line = []
        for i in range(n + 1):
            u = i / n
            wave = math.sin(phase + u * folds * math.tau) + 0.35 * math.sin(phase * 2 + u * folds * second * math.tau)
            line.append(tmp.verts.new((x0 + (x1 - x0) * u, y - deep * (0.55 + 0.45 * (1 - v)) * wave, z0 + (z1 - z0) * v)))
        lines.append(line)
    for j in range(rows):
        for i in range(n):
            f = tmp.faces.new((lines[j][i], lines[j][i + 1], lines[j + 1][i + 1], lines[j + 1][i]))
            for loop in f.loops:
                loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def baro_curtain():
    """A blanket-thick curtain on a rail: what is left of the shop is behind it, and it is cold there."""
    m = kit.Model("BaroCurtain")
    b = m.root
    b.cyl(0.0085, 0.90, (-0.45, -0.050, 1.985), "BrassOld", rot=(0, 90, 0), segs=10)
    for s in (-1, 1):
        b.lathe([(0, 0), (0.012, 0.003), (0.015, 0.012), (0.008, 0.022), (0, 0.024)], "BrassOld", loc=(s * 0.45, -0.050, 1.985), rot=(0, 90 * s, 0), segs=12)
        b.box((0.012, 0.050, 0.012), (s * 0.425, -0.026, 1.985), "BrassOld", bevel=0.002)
    for k in range(9):
        b.lathe([(0.0130, -0.0016), (0.0152, 0), (0.0130, 0.0016), (0.0114, 0), (0.0130, -0.0016)], "BrassOld", loc=(-0.375 + 0.094 * k, -0.050, 1.978), rot=(0, 90, 6 * math.sin(k * 2.1)), segs=14)
    _folds(b, -0.405, 0.405, 0.035, 1.962, -0.050, "Curtain", 8, 0.020, 12)
    # A strip of another cloth along the foot, where it has been let down.
    _folds(b, -0.405, 0.405, 0.012, 0.115, -0.052, "CurtainDark", 8, 0.0205, 12, rows=1)
    save(m, "baro_curtain")


# ---------------------------------------------------------------- the sign: nine letters, drawn with a broad brush and gilt

def _stem(x, wide=0.17, z0=0.0, z1=1.0, foot=True, head=True):
    out = [[(x - wide / 2, z0), (x + wide / 2, z0), (x + wide / 2, z1), (x - wide / 2, z1)]]
    serif = wide / 2 + 0.085
    if foot:
        out.append([(x - serif, z0), (x + serif, z0), (x + wide / 2, z0 + 0.075), (x - wide / 2, z0 + 0.075)])
    if head:
        out.append([(x - wide / 2, z1 - 0.075), (x + wide / 2, z1 - 0.075), (x + serif, z1), (x - serif, z1)])
    return out


def _bowl(x, z0, z1, wide, thick, thin=0.055, a0=-90, a1=90, n=10):
    out = []
    cz, rz = (z0 + z1) / 2, (z1 - z0) / 2
    for i in range(n):
        quad = []
        for k, side in ((i, 1), (i + 1, 1), (i + 1, 0), (i, 0)):
            a = math.radians(a0 + (a1 - a0) * k / n)
            t = thin + (thick - thin) * abs(math.cos(a)) ** 1.6
            rx, rr = (wide, rz) if side else (wide - t, rz - thin - (0.02 * abs(math.cos(a))))
            quad.append((x + rx * math.cos(a), cz + rr * math.sin(a)))
        out.append(quad)
    return out


def _slant(x0, x1, wide, z0=0.0, z1=1.0):
    return [[(x0 - wide / 2, z0), (x0 + wide / 2, z0), (x1 + wide / 2, z1), (x1 - wide / 2, z1)]]


SIGN = {
    "B": (0.74, _stem(0.20) + _bowl(0.27, 0.48, 1.0, 0.36, 0.17) + _bowl(0.27, 0.0, 0.535, 0.42, 0.18) + [[(0.2, 0.0), (0.3, 0.0), (0.3, 0.055), (0.2, 0.055)], [(0.2, 0.945), (0.3, 0.945), (0.3, 1.0), (0.2, 1.0)], [(0.2, 0.48), (0.3, 0.48), (0.3, 0.535), (0.2, 0.535)]]),
    "A": (0.86, _slant(0.14, 0.40, 0.065) + _slant(0.70, 0.44, 0.17) + [[(0.24, 0.30), (0.62, 0.30), (0.60, 0.36), (0.26, 0.36)], [(0.02, 0.0), (0.27, 0.0), (0.19, 0.07), (0.12, 0.07)], [(0.54, 0.0), (0.86, 0.0), (0.77, 0.07), (0.62, 0.07)]]),
    "R": (0.84, _stem(0.20) + _bowl(0.27, 0.46, 1.0, 0.37, 0.17) + [[(0.2, 0.945), (0.3, 0.945), (0.3, 1.0), (0.2, 1.0)], [(0.2, 0.46), (0.3, 0.46), (0.3, 0.515), (0.2, 0.515)], [(0.36, 0.48), (0.54, 0.48), (0.80, 0.0), (0.60, 0.0)], [(0.58, 0.0), (0.88, 0.0), (0.82, 0.06), (0.62, 0.06)]]),
    "O": (0.86, _bowl(0.43, 0.0, 1.0, 0.41, 0.17, 0.05, -90, 270, 22)),
    "M": (1.04, _stem(0.15, 0.065) + _stem(0.88, 0.17) + _slant(0.50, 0.19, 0.17) + _slant(0.51, 0.82, 0.065)),
    "E": (0.72, _stem(0.20) + [[(0.2, 0.0), (0.60, 0.0), (0.64, 0.24), (0.58, 0.24), (0.52, 0.06), (0.2, 0.06)], [(0.2, 0.94), (0.52, 0.94), (0.56, 0.78), (0.62, 0.78), (0.60, 1.0), (0.2, 1.0)], [(0.2, 0.48), (0.44, 0.48), (0.46, 0.40), (0.50, 0.40), (0.50, 0.62), (0.46, 0.62), (0.44, 0.54), (0.2, 0.54)]]),
    "T": (0.78, _stem(0.39, head=False) + [[(0.04, 0.94), (0.74, 0.94), (0.74, 1.0), (0.04, 1.0)], [(0.02, 0.76), (0.07, 0.76), (0.13, 0.94), (0.03, 0.94)], [(0.71, 0.76), (0.76, 0.76), (0.75, 0.94), (0.65, 0.94)]]),
    "D": (0.86, _stem(0.20) + _bowl(0.29, 0.0, 1.0, 0.52, 0.18) + [[(0.2, 0.0), (0.32, 0.0), (0.32, 0.055), (0.2, 0.055)], [(0.2, 0.945), (0.32, 0.945), (0.32, 1.0), (0.2, 1.0)]]),
    "N": (0.90, _stem(0.15, 0.065) + _stem(0.77, 0.065, foot=False) + _slant(0.75, 0.17, 0.17)),
}


def baro_sign():
    """BAROMETERBODEN in gilt on the pane over the curtain, for whoever stood in the shop. In here it is the wrong way round."""
    m = kit.Model("BaroSign")
    b = m.root
    glass = m.part("Glass", weighted=False)
    glass.box((0.772, 0.003, 0.372), (0, 0, 0.0), "BaroPane", bevel=0.0)
    text, size = "BAROMETERBODEN", 0.0735
    gap = 0.085
    total = sum(SIGN[ch][0] + gap for ch in text) - gap
    squeeze = 0.715 / (total * size)
    x = -0.715 / 2
    rng = random.Random(1894)
    radius = 1.9
    for ch in text:
        wide, shapes = SIGN[ch]
        mid = x + wide * size * squeeze / 2
        turn = mid / radius
        for n, shape in enumerate(shapes):
            pts = []
            for px, pz in shape:
                u, v = (px - wide / 2) * size * squeeze, (pz - 0.5) * size
                rr = radius + v
                a = turn + u / radius
                # Seen from the shop: what is to the right there is to the left in here.
                pts.append((-rr * math.sin(a), rr * math.cos(a) - radius + 0.026))
            worn = rng.random() < 0.10
            flat(b, pts, -0.0021 - 0.00002 * (n % 3), "GiltBack" if worn else "Gilt")
            back = [(-px, pz) for px, pz in pts]
            flat(b, back, -0.0021, "Gilt", rot=(0, 0, 180))
        x += (wide + gap) * size * squeeze
    # A line under it, with a drop in the middle.
    for s in (-1, 1):
        flat(b, [(s * 0.030, -0.0885), (s * 0.300, -0.0800), (s * 0.300, -0.0785), (s * 0.030, -0.0815)], -0.0021, "Gilt")
    flat(b, [(0, -0.0990), (0.0100, -0.0850), (0, -0.0710), (-0.0100, -0.0850)], -0.0021, "Gilt")
    save(m, "baro_sign")


def baro_lamp():
    """Enamel, on a cord with cloth round it. The origin is on the ceiling; the rim of the shade is at 1.60 over the floor."""
    m = kit.Model("BaroLamp")
    b = m.root
    b.lathe([(0, 0), (0.046, 0), (0.044, -0.014), (0.016, -0.034), (0, -0.034)], "Black", segs=24)
    b.tube([(0, 0, -0.030), (0, 0, -0.985)], 0.0036, "CordBrown", segs=8, smooth=False)
    # Somebody has taken it up a hand, and tied the slack.
    b.tube([(0.002, -0.004, -0.300), (0.026, -0.008, -0.330), (0.018, -0.006, -0.400), (-0.012, -0.006, -0.420), (-0.024, -0.004, -0.360), (-0.004, -0.006, -0.310)], 0.0034, "CordBrown", segs=7, step=0.012)
    b.lathe([(0.0070, 0.006), (0.0094, 0), (0.0070, -0.006)], "String", loc=(0, 0, -0.312), segs=10)
    b.lathe([(0, -0.970), (0.018, -0.974), (0.022, -0.990), (0.022, -1.040), (0.030, -1.048)], "Brass", segs=20, side="out")
    b.lathe([(0.028, -1.046), (0.046, -1.056), (0.075, -1.080), (0.108, -1.116), (0.140, -1.160), (0.168, -1.192), (0.176, -1.200), (0.178, -1.196)], "LampGreen", segs=40, side="out")
    b.lathe([(0.1775, -1.1965), (0.1740, -1.2010)], "Dark", segs=40, side="out")
    b.lathe([(0.026, -1.050), (0.074, -1.084), (0.107, -1.120), (0.139, -1.164), (0.172, -1.199)], "BaroShadeIn", segs=40, side="in")
    b.lathe([(0.012, -1.062), (0.016, -1.080), (0.030, -1.108), (0.033, -1.128), (0.026, -1.150), (0.010, -1.162), (0, -1.164)], "BaroBulb", segs=18, side="out")
    save(m, "baro_lamp")


def baro_mat():
    m = kit.Model("BaroMat")
    b = m.root
    b.box((0.72, 0.44, 0.011), (0, 0, 0.0055), "Coir", bevel=0.003)
    rng = random.Random(3)
    for k in range(26):
        a, d = rng.uniform(0, math.tau), rng.uniform(0.02, 1.0) ** 0.6
        size = rng.uniform(0.006, 0.020)
        b.lathe([(0, 0), (size, 0.001), (size * 0.8, size * 0.35), (0, size * 0.5)], "SnowWet", loc=(0.30 * d * math.cos(a), 0.17 * d * math.sin(a) - 0.02, 0.0108), rot=(0, 0, rng.uniform(0, 90)), scale=(1, rng.uniform(0.5, 0.9), 1), segs=6)
    save(m, "baro_mat")


bk.run([baro_trim, baro_window, baro_door, baro_door_bell, baro_curtain, baro_sign, baro_lamp, baro_mat])
