"""The packing table at Barometerboden and all that lies on it, the printer with a bell on its lid, the computer under it and the
parcels that wait for the post van. See tools/blender/baro_kit.py and tools/godot/build_barometerboden.gd.

    blender -b --factory-startup --python tools/blender/make_baro_table.py
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import dial, extrude, flat, moving, ring_disc, save, words, write  # noqa: E402

FRONT = (90, 0, 0)
HOME = kit.Matrix.Identity(4)
BACK = kit.Matrix.Rotation(math.radians(180), 4, "Z")
kit.MATERIALS.update({"BaroLedGreen": ("#6BD37E", 0.0, 0.4, 2.2, 1.0), "BaroLedAmber": ("#E0A23C", 0.0, 0.4, 1.6, 1.0)})
bk.COLOURS.update({"BenchEdge": ("#755433", bk.WOOD), "PadGreen": ("#4B5A4A", bk.CARD), "InkPad": ("#2A2138", bk.CARD), "PrinterGrey": ("#C3BFB2", bk.SATIN), "PrinterDark": ("#6F6E69", bk.SATIN), "TowerGrey": ("#9C9B95", bk.SATIN),
                   "Clean": ("#C9C0A6", bk.SATIN), "PortBurgundy": ("#7A2F45", bk.SATIN), "PortBlue": ("#2F4A84", bk.SATIN), "PortGreen": ("#4E8A56", bk.SATIN), "PortViolet": ("#6C4C86", bk.SATIN), "ScaleGreen": ("#5E6B58", bk.GLOSS)})


def string_round(b, size, loc, yaw, mat="String", t=0.0022, knot=True):
    """String both ways round a parcel, with its knot on top a little beside the middle."""
    w, d, h = size
    turn = kit.Matrix.Translation(loc) @ kit.Matrix.Rotation(math.radians(yaw), 4, "Z")
    before = b.xform
    b.xform = before @ turn
    ox, oy = w * 0.06, -d * 0.05
    b.box((w + 2 * t, t, t), (0, oy, h + t / 2), mat, bevel=0.0)
    b.box((t, d + 2 * t, t), (ox, 0, h + t / 2), mat, bevel=0.0)
    for s in (-1, 1):
        b.box((t, t, h), (s * (w / 2 + t / 2), oy, h / 2), mat, bevel=0.0)
        b.box((t, t, h), (ox, s * (d / 2 + t / 2), h / 2), mat, bevel=0.0)
    if knot:
        b.lathe([(0, 0), (0.0052, 0.002), (0.0052, 0.006), (0, 0.008)], mat, loc=(ox, oy, h), segs=7)
        for a in (20, 155, 250):
            b.tube([(ox, oy, h + 0.005), (ox + 0.018 * math.cos(math.radians(a)), oy + 0.018 * math.sin(math.radians(a)), h + 0.010), (ox + 0.034 * math.cos(math.radians(a + 14)), oy + 0.034 * math.sin(math.radians(a + 14)), h + 0.003)], 0.0009, mat, segs=4, step=0.012)
    b.xform = before


def parcel(b, size, loc, yaw, lines, mat="Kraft", seed=0, label=(0.105, 0.068), face="top"):
    """A box in brown paper: folded ends, string, and a label he has written."""
    w, d, h = size
    rng = random.Random(seed)
    b.box(size, (loc[0], loc[1], loc[2] + h / 2), mat, rot=(0, 0, yaw), bevel=0.004)
    before = b.xform
    b.xform = before @ kit.Matrix.Translation(loc) @ kit.Matrix.Rotation(math.radians(yaw), 4, "Z")
    # The paper is folded in to a point at each end, and there is a seam along the top.
    for s in (-1, 1):
        y = s * (d / 2 + 0.0006)
        for up in (0, 1):
            z0, z1 = (h * 0.98, h * 0.42) if up else (h * 0.02, h * 0.56)
            pts = [(-w * 0.49, z0), (w * 0.49, z0), (w * 0.14, z1), (-w * 0.14, z1)]
            turn = 0 if s < 0 else 180
            flat(b, pts, -abs(y) - 0.0004 * up, "KraftDark" if up else mat, rot=(0, 0, turn))
    b.box((w * 0.98, 0.012, 0.0006), (0, d * 0.24, h + 0.0002), "KraftDark", bevel=0.0)
    if lines:
        lw, lh = label
        if face == "top":
            at, rot = (-w * 0.20, -d * 0.24, h + 0.0008), (-90, 0, rng.uniform(-3, 3))
            up = lambda dz: (at[0], at[1] + dz, at[2] + 0.0006)  # noqa: E731
        else:
            at, rot = (-w * 0.16, -d / 2 - 0.0022, h * 0.55), (0, rng.uniform(-3, 3), 0)
            up = lambda dz: (at[0], at[1] - 0.0006, at[2] + dz)  # noqa: E731
        b.quad(lw, lh, at, "Label", rot=rot)
        n = len(lines)
        for i, line in enumerate(lines):
            write(b, line, min(0.0125, lh / n * 0.55), up(lh * (0.5 - (i + 0.62) / n)), "PenBlue", rot=rot, seed=seed + i)
        b.xform = b.xform @ kit.Matrix.Translation((w * 0.30, d * 0.10, 0)) if face == "top" else b.xform
        if face == "top":
            # The stamp: a round one, with the name of the shop, in violet.
            for k in range(20):
                a = math.tau * k / 20
                b.box((0.0062, 0.0010, 0.0002), (0.018 * math.cos(a), 0.018 * math.sin(a), h + 0.0004), "InkPad", rot=(0, 0, math.degrees(a) + 90), bevel=0.0)
            for dy, wide in ((0.004, 0.022), (-0.003, 0.026)):
                b.box((wide, 0.0022, 0.0002), (0, dy, h + 0.0004), "InkPad", bevel=0.0)
    b.xform = before
    string_round(b, size, loc, yaw)


# ---------------------------------------------------------------- the table

def baro_table():
    m = kit.Model("BaroTable")
    b = m.root
    top, thick = 0.94, 0.045
    # Four boards along it. The two on his side are worn hollow and pale where he works.
    for k, (x, wide, mat) in enumerate(((-0.342, 0.214, "BenchWood"), (-0.118, 0.230, "BenchWood"), (0.114, 0.230, "BenchWorn"), (0.341, 0.216, "BenchWorn"))):
        b.box((wide, 1.70, thick), (x, 0, top - thick / 2 - (0.0006 if k > 1 else 0.0)), mat, bevel=0.004 if k < 3 else 0.009, segs=2)
    b.box((0.020, 1.56, 0.110), (-0.405, 0, top - thick - 0.055), "BenchEdge", bevel=0.002)
    b.box((0.020, 1.56, 0.110), (0.405, 0, top - thick - 0.055), "BenchEdge", bevel=0.002)
    for y in (-0.800, 0.800):
        b.box((0.80, 0.020, 0.110), (0, y, top - thick - 0.055), "BenchEdge", bevel=0.002)
    for x in (-0.385, 0.385):
        for y in (-0.780, 0.780):
            b.box((0.078, 0.078, top - thick), (x, y, (top - thick) / 2), "BenchEdge", bevel=0.005)
    # A shelf of slats under the end toward the door. The other end is open.
    for x in (-0.385, 0.385):
        b.box((0.030, 1.49, 0.050), (x, 0, 0.255), "BenchEdge", bevel=0.003)
    for k in range(8):
        b.box((0.80, 0.082, 0.016), (0, -0.750 + 0.098 * k, 0.288), "PineGrey", rot=(0, 0, 0.5 * math.sin(k * 2.0)), bevel=0.002)
    # Flattened cartons on end, and three rolls of corrugated paper.
    for k in range(9):
        b.box((0.60 - 0.02 * (k % 3), 0.0055, 0.40 - 0.03 * (k % 2)), (-0.04 + 0.01 * (k % 2), -0.700 + 0.0085 * k, 0.500), ("Card", "CardPale", "CardDark")[k % 3], rot=(-7, 0.6 * math.sin(k), 0), bevel=0.0)
    for x, z, length in ((-0.18, 0.362, 0.42), (-0.045, 0.358, 0.40), (0.13, 0.366, 0.44)):
        b.lathe([(0, 0), (0.064, 0), (0.064, length), (0.020, length), (0.018, length - 0.03), (0, length - 0.03)], "CardPale", loc=(x, -0.560, z), rot=(-90, 0, 0), segs=20)
    # The drawer on his side, with a handle of brass, and a rag on the corner post.
    b.box((0.012, 0.440, 0.086), (0.419, -0.250, top - thick - 0.054), "BenchWood", bevel=0.003)
    b.lathe([(0.030, 0), (0.031, 0.006), (0.024, 0.018), (0, 0.021)], "BrassOld", loc=(0.424, -0.250, top - thick - 0.054), rot=(90, 0, 90), scale=(1.4, 0.55, 1), segs=16)
    b.tube([(0.400, 0.745, 0.72), (0.432, 0.744, 0.735), (0.440, 0.742, 0.690), (0.437, 0.740, 0.560)], 0.020, "Cloth", segs=6, step=0.03)
    # Three cup rings, a burn, and saw marks at the edge.
    for x, y, rad in ((0.300, -0.300, 0.038), (0.345, -0.268, 0.038), (0.250, 0.455, 0.036)):
        b.lathe([(rad - 0.0016, 0), (rad, 0.00012), (rad + 0.0016, 0)], "BenchEdge", loc=(x, y, top - 0.0004), segs=30, side="up")
    for k in range(7):
        b.box((0.0300 + 0.012 * (k % 3), 0.0014, 0.0006), (0.430, 0.10 + 0.021 * k + 0.004 * math.sin(k * 3), top - 0.0004), "Dark", bevel=0.0)
    # Four clips along the edge toward the window. The leads of the printer lie in them.
    for y in (-0.200, 0.040, 0.320, 0.610):
        b.box((0.0018, 0.010, 0.036), (-0.4275, y, 0.862), "PlasticGrey", rot=(0, 0, 2 * math.sin(y * 9)), bevel=0.0005)
        for z in (0.8785, 0.8455):
            b.box((0.0125, 0.010, 0.0030), (-0.4212, y, z), "PlasticGrey", bevel=0.0)
    # Two bars that are drawn out to carry the leaf.
    s = moving(m, "Lopers", (0, 0, 0))
    for x in (-0.285, 0.285):
        s.box((0.034, 0.90, 0.034), (x, 0.870, top - thick - 0.022), "PineOld", bevel=0.002)
    save(m, "baro_table")


def baro_table_leaf():
    """The last half metre. Its origin is on the hinge, in the middle of the board's thickness, and it goes away from the room (+Y)."""
    m = kit.Model("BaroTableLeaf")
    b = m.root
    for x, wide, mat in ((-0.300, 0.298, "BenchWood"), (0.001, 0.298, "BenchWood"), (0.301, 0.296, "BenchWorn")):
        b.box((wide, 0.494, 0.038), (x, 0.250, 0.0), mat, bevel=0.004, segs=2)
    for y in (0.110, 0.400):
        b.box((0.82, 0.050, 0.020), (0, y, -0.029), "BenchEdge", bevel=0.002)
    for x in (-0.300, 0.300):
        b.box((0.070, 0.060, 0.003), (x, 0.032, -0.0205), "Iron", bevel=0.0008)
        b.cyl(0.0050, 0.070, (x - 0.035, 0.0, -0.0225), "Iron", rot=(0, 90, 0), segs=8)
    save(m, "baro_table_leaf")


def baro_paper_roll():
    """Brown paper on a roll between two feet of cast iron, with a bar to tear it against. The paper goes out toward -Y."""
    m = kit.Model("BaroPaperRoll")
    b = m.root
    half, rad, cz = 0.385, 0.066, 0.098
    for s in (-1, 1):
        x = s * (half + 0.018)
        side = [(-0.105, 0.0), (0.095, 0.0), (0.095, 0.014), (0.040, 0.030), (0.026, 0.090), (0.026, 0.120), (0.0, 0.138), (-0.026, 0.120), (-0.030, 0.090), (-0.050, 0.038), (-0.105, 0.016)]
        b.xform = kit.Matrix.Translation((x, 0, 0)) @ kit.Matrix.Rotation(math.radians(90), 4, "Z")
        extrude(b, side, -0.008, 0.008, "CastGreen")
        b.xform = HOME
        b.cyl(0.011, 0.030, (x - 0.015, 0, cz), "Steel", rot=(0, 90, 0), segs=12)
    b.lathe([(0.018, 0), (rad, 0), (rad, 2 * half), (0.018, 2 * half)], "Kraft", loc=(-half, 0, cz), rot=(0, 90, 0), segs=32)
    for s in (-1, 1):
        b.lathe([(0.0, 0.0), (0.019, 0.0006)], "Dark", loc=(s * (half + 0.0004), 0, cz), rot=(0, 90 * s, 0), segs=14, side="up")
        for k in range(4):
            q = 0.028 + 0.010 * k
            b.lathe([(q, 0), (q + 0.0012, 0.0003), (q + 0.0024, 0)], "KraftDark", loc=(s * (half + 0.0003), 0, cz), rot=(0, 90 * s, 0), segs=24, side="up")
    b.box((2 * half + 0.05, 0.026, 0.005), (0, -0.092, 0.016), "Steel", rot=(14, 0, 0), bevel=0.0012)
    # The sheet: off the top of the roll, down behind the bar, and out over the table with a torn edge and a will to roll up again.
    prof = [(0.0, cz + rad + 0.0004), (-0.034, cz + 0.057), (-0.058, cz + 0.030), (-0.074, 0.058), (-0.085, 0.026), (-0.100, 0.006), (-0.140, 0.0014), (-0.200, 0.0012), (-0.262, 0.0030), (-0.300, 0.0125)]
    n = 26
    rng = random.Random(5)
    edge = [rng.uniform(-0.006, 0.006) + 0.010 * math.sin(i * 0.5) for i in range(n + 1)]
    for i in range(n):
        xa, xb = -half + 0.004 + (2 * half - 0.008) * i / n, -half + 0.004 + (2 * half - 0.008) * (i + 1) / n
        for k, ((ya, za), (yb, zb)) in enumerate(zip(prof, prof[1:])):
            last = k == len(prof) - 2
            ea, eb = (edge[i], edge[i + 1]) if last else (0, 0)
            quad = [(xa, yb + ea, zb), (xb, yb + eb, zb), (xb, ya, za), (xa, ya, za)]
            b.poly(quad, "Kraft")
            if k > 5:
                b.poly([(x, y, z - 0.0005) for x, y, z in reversed(quad)], "KraftDark")
    save(m, "baro_paper_roll")


def baro_string():
    """A beehive of cast iron with the ball inside it, and the string out at its top."""
    m = kit.Model("BaroString")
    b = m.root
    b.lathe([(0, 0), (0.062, 0), (0.064, 0.006), (0.060, 0.012), (0.056, 0.014), (0.058, 0.030), (0.057, 0.050), (0.050, 0.076), (0.036, 0.098), (0.018, 0.110), (0.012, 0.118), (0.013, 0.126), (0.008, 0.130), (0, 0.130)], "CastBlack", segs=28)
    for k in range(4):
        z, rad = 0.024 + 0.022 * k, (0.0580, 0.0575, 0.0525, 0.0405)[k]
        b.lathe([(rad, -0.0022), (rad + 0.0022, 0), (rad, 0.0022)], "Iron", loc=(0, 0, z), segs=28)
    b.tube([(0, 0, 0.128), (0.004, -0.002, 0.150), (0.030, -0.018, 0.158), (0.066, -0.040, 0.110), (0.082, -0.056, 0.030), (0.100, -0.080, 0.0030), (0.150, -0.110, 0.0016), (0.205, -0.092, 0.0016), (0.240, -0.130, 0.0016), (0.262, -0.190, 0.0016)], 0.0011, "String", segs=5, step=0.014)
    save(m, "baro_string")


def baro_scales():
    """For letters and small parcels, to five kilos: a plate on top, and a fan of figures in front."""
    m = kit.Model("BaroScales")
    b = m.root
    b.box((0.190, 0.210, 0.020), (0, 0, 0.018), "ScaleGreen", bevel=0.006, segs=2)
    for x in (-0.078, 0.078):
        for y in (-0.086, 0.086):
            b.cyl(0.010, 0.009, (x, y, 0), "Rubber", segs=10)
    body = [(-0.088, 0.028), (0.088, 0.028), (0.104, 0.170), (0.080, 0.206), (0.0, 0.222), (-0.080, 0.206), (-0.104, 0.170)]
    extrude(b, body, -0.052, 0.040, "ScaleGreen")
    # The window: a fan, with marks and a needle that stands at nothing.
    fan = [(0.078 * math.sin(math.radians(a)), 0.100 + 0.090 * math.cos(math.radians(a))) for a in range(-62, 63, 8)]
    flat(b, [(0, 0.052)] + fan[::-1], -0.0526, "Label")
    for k in range(21):
        a = math.radians(-58 + 116 * k / 20)
        long = 0.013 if k % 4 == 0 else 0.007
        b.box((0.0011, 0.0004, long), (0.066 * math.sin(a), -0.0529, 0.098 + 0.080 * math.cos(a) - long / 2), "Ink", rot=(0, math.degrees(a), 0), bevel=0.0)
        if k % 4 == 0:
            words(b, str(k // 4), 0.0115, (0.050 * math.sin(a), -0.0530, 0.094 + 0.062 * math.cos(a)), "Ink", rot=(0, math.degrees(a), 0), bold=True)
    b.box((0.0016, 0.0006, 0.088), (-0.0325, -0.0540, 0.104), "HandRed", rot=(0, -36, 0), bevel=0.0)
    b.lathe([(0, 0.004), (0.006, 0.003), (0.007, 0)], "Brass", loc=(0, -0.0530, 0.062), rot=FRONT, segs=12)
    words(b, "5 kg", 0.0110, (0, -0.0530, 0.042), "Label")
    b.cyl(0.0110, 0.045, (0, 0.0, 0.215), "Steel", segs=12)
    b.box((0.220, 0.260, 0.006), (0, 0.0, 0.262), "Steel", bevel=0.002)
    for x in (-0.110, 0.110):
        b.box((0.0030, 0.260, 0.012), (x, 0, 0.267), "Steel", bevel=0.001)
    save(m, "baro_scales")


def curls(b, spots, seed, long=0.050, mats=("WoodWool", "WoodWoolDark")):
    """Wood wool: thin shavings that bend back on themselves. spots: (x, y, z, how far out from it, how many)."""
    rng = random.Random(seed)
    for cx, cy, cz, out, many in spots:
        for _ in range(many):
            a, tip = rng.uniform(0, math.tau), rng.uniform(0.15, 1.3)
            x, y, z = cx + out * rng.uniform(0.2, 1) * math.cos(a), cy + out * rng.uniform(0.2, 1) * math.sin(a), cz + rng.uniform(-0.2, 0.5) * out * 0.4
            way, turn, size = a + rng.uniform(-0.9, 0.9), rng.uniform(-2.8, 2.8), long * rng.uniform(0.6, 1.3)
            pts = [(x, y, z)]
            for k in range(5):
                x += size / 5 * math.cos(way) * math.cos(tip)
                y += size / 5 * math.sin(way) * math.cos(tip)
                z += size / 5 * math.sin(tip)
                way += turn / 5
                tip -= rng.uniform(0.2, 0.9)
                pts.append((x, y, z))
            wide = rng.uniform(0.0016, 0.0032)
            mat = mats[0] if rng.random() < 0.7 else mats[1]
            for p, q in zip(pts, pts[1:]):
                dx, dy = q[0] - p[0], q[1] - p[1]
                n = math.hypot(dx, dy) or 1.0
                sx, sy = -dy / n * wide, dx / n * wide
                b.poly([(p[0] - sx, p[1] - sy, p[2]), (q[0] - sx, q[1] - sy, q[2]), (q[0] + sx, q[1] + sy, q[2]), (p[0] + sx, p[1] + sy, p[2])], mat)


def heap(b, wide, deep, z, high, seed, mat="WoodWoolDark", nx=12, ny=9, x0=0.0, y0=0.0):
    """The mass under the curls."""
    rng = random.Random(seed)
    hs = [[(high * (1 - (2 * i / nx - 1) ** 4) * (1 - (2 * j / ny - 1) ** 4) * rng.uniform(0.62, 1.0)) for i in range(nx + 1)] for j in range(ny + 1)]
    for j in range(ny):
        for i in range(nx):
            q = [(x0 + (u / nx - 0.5) * wide, y0 + (v / ny - 0.5) * deep, z + hs[v][u]) for u, v in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            b.poly(q, mat if (i + j) % 3 else "WoodWool")


def open_box(b, w, d, h, mat, inside, flaps, t=0.004, z=0.0):
    """A carton without a lid. flaps: how far each of the four stands out, in degrees from straight up: front, back, left, right."""
    b.box((w, d, t), (0, 0, z + t / 2), mat, bevel=0.0)
    for s in (-1, 1):
        b.box((w, t, h), (0, s * (d - t) / 2, z + h / 2), mat, bevel=0.0)
        b.box((t, d, h), (s * (w - t) / 2, 0, z + h / 2), mat, bevel=0.0)
    for (axis, s), lean in zip((("y", -1), ("y", 1), ("x", -1), ("x", 1)), flaps):
        a = math.radians(lean)
        long = d * 0.49
        if axis == "y":
            b.box((w - 0.004, t * 0.9, long), (0, s * (d / 2 + math.sin(a) * long / 2), z + h + math.cos(a) * long / 2), inside if lean > 60 else mat, rot=(lean if s < 0 else -lean, 0, 0), bevel=0.0)
        else:
            b.box((t * 0.9, d - 0.004, long), (s * (w / 2 + math.sin(a) * long / 2), 0, z + h + math.cos(a) * long / 2), mat, rot=(0, s * lean, 0), bevel=0.0)


def baro_packing():
    """What he is in the middle of: a barometer that lies in its carton, half covered."""
    m = kit.Model("BaroPacking")
    b = m.root
    b.box((0.46, 0.40, 0.0008), (0.01, -0.01, 0.0006), "KraftDark", rot=(0, 0, 4), bevel=0.0)
    open_box(b, 0.310, 0.240, 0.150, "Card", "CardPale", (128, 116, 104, 122), z=0.001)
    heap(b, 0.296, 0.226, 0.085, 0.045, 6)
    curls(b, [(-0.06, 0.02, 0.120, 0.075, 60), (0.08, -0.04, 0.118, 0.065, 50), (0.02, 0.06, 0.120, 0.070, 34)], 6)
    b.xform = kit.Matrix.Translation((0.020, 0.0, 0.143)) @ kit.Matrix.Rotation(math.radians(-72), 4, "X") @ kit.Matrix.Rotation(math.radians(14), 4, "Y")
    b.lathe([(0.078, 0), (0.0790, 0.004), (0.0720, 0.010), (0.0720, 0.030), (0.0765, 0.034), (0.0700, 0.040), (0.0680, 0.036)], "Brass", rot=FRONT, segs=28)
    dial(b, 0.0690, bk.GLASS, (0, -0.0335, 0), 28)
    b.box((0.0016, 0.0006, 0.060), (-0.014, -0.0350, 0.018), "HandBlue", rot=(0, -31, 0), bevel=0.0)
    b.xform = HOME
    curls(b, [(0.075, 0.045, 0.158, 0.030, 16), (-0.045, -0.050, 0.152, 0.030, 16)], 9)
    save(m, "baro_packing")


def baro_bench_things():
    """What else lies there. The origin is the middle of the table, at its top. x is toward his side, y toward the wall with the clocks."""
    m = kit.Model("BaroBenchThings")
    b = m.root
    # Two parcels that are done.
    parcel(b, (0.300, 0.220, 0.130), (0.085, 0.700, 0.0), 4, ["A. BERGLUND", "RÖNNVÄGEN 4", "ORSA"], seed=2)
    parcel(b, (0.190, 0.150, 0.095), (0.110, 0.690, 0.134), -11, ["K. FORS", "ÅMÅL"], "KraftDark", seed=3, label=(0.085, 0.052))
    # The orders of the day, under a weight, with a line through those that are packed.
    for k in range(5):
        b.box((0.210, 0.297, 0.0004), (0.330 + 0.003 * math.sin(k * 2.2), 0.445 + 0.002 * k, 0.0003 + 0.0005 * k), "Paper", rot=(0, 0, 94 + 1.6 * math.sin(k * 1.7)), bevel=0.0)
    b.xform = kit.Matrix.Translation((0.330, 0.452, 0.0028)) @ kit.Matrix.Rotation(math.radians(94), 4, "Z")
    words(b, "BESTÄLLNING 4417", 0.0095, (-0.085, 0.122, 0), "PrintDark", rot=(-90, 0, 0), bold=True, align="LEFT")
    for k in range(6):
        b.box((0.060 + 0.022 * ((k * 7) % 4), 0.0032, 0.0002), (-0.048 + 0.011 * ((k * 7) % 4), 0.096 - 0.012 * k, 0), "PrintDark", bevel=0.0)
    b.box((0.150, 0.0014, 0.0002), (-0.010, 0.050, 0.0002), "Pencil", rot=(0, 0, 8), bevel=0.0)
    b.xform = HOME
    b.lathe([(0, 0), (0.024, 0), (0.025, 0.003), (0.025, 0.030), (0.022, 0.034), (0.009, 0.036), (0.007, 0.042), (0.012, 0.050), (0.009, 0.056), (0, 0.058)], "BrassOld", loc=(0.350, 0.545, 0.003), segs=20)
    # Labels, tape, a knife, a pencil with bite marks, a lens, scissors on a nail's shadow of themselves.
    for k in range(14):
        b.box((0.105, 0.068, 0.0008), (0.075 + 0.0012 * math.sin(k * 3), -0.330 + 0.0012 * math.cos(k * 2), 0.0004 + 0.0009 * k), "Label", rot=(0, 0, 12 + math.sin(k * 5)), bevel=0.0)
    b.lathe([(0.026, 0), (0.044, 0), (0.044, 0.048), (0.026, 0.048), (0.026, 0)], "Tape", loc=(0.215, -0.185, 0), segs=26)
    b.lathe([(0.0258, 0.001), (0.0258, 0.047)], "Card", loc=(0.215, -0.185, 0), segs=26, side="in")
    b.tube([(0.355, -0.045, 0.0040), (0.300, -0.190, 0.0040)], 0.0038, "RedPaint", segs=6, smooth=False)
    b.lathe([(0.0038, 0), (0.0008, 0.016), (0, 0.018)], "Pine", loc=(0.300, -0.190, 0.0040), rot=(90, 0, -20.8), segs=6)
    for s in (-1, 1):
        b.xform = kit.Matrix.Translation((0.385, 0.215, 0.004)) @ kit.Matrix.Rotation(math.radians(84 + 7 * s), 4, "Z")
        b.lathe([(0.017, -0.002), (0.022, 0), (0.017, 0.002), (0.0145, 0), (0.017, -0.002)], "Black", loc=(-0.070, -0.012 * s, 0), scale=(1.35, 0.9, 1), segs=16)
        b.box((0.060, 0.008, 0.004), (-0.022, -0.004 * s, 0), "Black", bevel=0.001)
        b.poly([(0.005, -0.006, 0.001 * s), (0.110, 0.0, 0.001 * s), (0.005, 0.006, 0.001 * s)], "Steel")
    b.xform = HOME
    b.cyl(0.0040, 0.006, (0.383, 0.222, 0.002), "SteelDark", segs=8)
    b.lathe([(0.017, 0), (0.021, 0.002), (0.021, 0.012), (0.017, 0.014)], "Black", loc=(-0.045, -0.310, 0), segs=20)
    b.lathe([(0, 0.011), (0.016, 0.010)], "Steel", loc=(-0.045, -0.310, 0), segs=18, side="up")
    # A saucer of brass screws and hooks, and a hammer that is too small for anything but this.
    b.lathe([(0, 0.003), (0.030, 0.004), (0.045, 0.012), (0.047, 0.012), (0.034, 0), (0, 0)], "White", loc=(-0.360, 0.520, 0), segs=24)
    rng = random.Random(8)
    for k in range(18):
        a, d = rng.uniform(0, math.tau), rng.uniform(0, 0.028)
        b.box((0.012, 0.0022, 0.0022), (-0.360 + d * math.cos(a), 0.520 + d * math.sin(a), 0.006 + 0.004 * rng.random()), "Brass", rot=(0, rng.uniform(-20, 20), rng.uniform(0, 180)), bevel=0.0)
    b.tube([(-0.395, -0.240, 0.008), (-0.385, -0.020, 0.008)], 0.0062, "Birch", segs=8, smooth=False)
    b.box((0.066, 0.013, 0.013), (-0.396, -0.248, 0.009), "Steel", rot=(0, 0, 3), bevel=0.003)
    save(m, "baro_bench_things")


def baro_stamp_pad():
    m = kit.Model("BaroStampPad")
    b = m.root
    b.box((0.118, 0.080, 0.014), (0, 0, 0.007), "SteelDark", bevel=0.003)
    b.box((0.104, 0.066, 0.003), (0, 0, 0.0145), "InkPad", bevel=0.001)
    b.box((0.118, 0.004, 0.076), (0, 0.044, 0.050), "SteelDark", rot=(-14, 0, 0), bevel=0.002)
    words(b, "VIOLETT", 0.0100, (0, 0.0400, 0.052), "Label", rot=(-14, 0, 0))
    save(m, "baro_stamp_pad")


def baro_stamp():
    """The stamp itself: beech, with a knob somebody's palm has made dark."""
    m = kit.Model("BaroStamp")
    b = m.root
    b.box((0.066, 0.024, 0.004), (0, 0, 0.002), "InkPad", bevel=0.0)
    b.box((0.068, 0.026, 0.016), (0, 0, 0.012), "Birch", bevel=0.003)
    b.lathe([(0, 0), (0.0085, 0), (0.0065, 0.012), (0.0060, 0.028), (0.0110, 0.044), (0.0140, 0.056), (0.0120, 0.068), (0, 0.073)], "Oak", loc=(0, 0, 0.020), segs=14)
    save(m, "baro_stamp")


# ---------------------------------------------------------------- the printer

def baro_printer():
    """A small laser printer from 1999. The sheet comes out in front and lifts a lid that hangs over the opening, and on the lid somebody
    has tied a bell. Behind: a wide socket for the computer, and one for a network that nothing has been put in."""
    m = kit.Model("BaroPrinter")
    b = m.root
    w, d, h = 0.360, 0.300, 0.250
    grey, dark = "PrinterGrey", "PrinterDark"
    front = -d / 2
    b.box((w, d, 0.082), (0, 0, 0.049), grey, bevel=0.008, segs=2)
    b.box((w - 0.004, 0.196, h - 0.086), (0, 0.052, 0.088 + (h - 0.088) / 2), grey, bevel=0.014, segs=2)
    for s in (-1, 1):
        cheek = [(-0.046, 0.088), (0.146, 0.088), (0.146, 0.112), (0.070, 0.216), (0.046, h - 0.004), (-0.046, h - 0.004)]
        b.xform = kit.Matrix.Translation((s * (w / 2 - 0.022), 0, 0)) @ kit.Matrix.Rotation(math.radians(-90), 4, "Z")
        extrude(b, cheek, -0.020, 0.020, grey)
        b.xform = HOME
    # The mouth: dark, with two rollers.
    b.box((w - 0.080, 0.004, 0.110), (0, -0.047, 0.150), "Dark", bevel=0.0)
    b.cyl(0.0070, w - 0.090, (-(w - 0.090) / 2, -0.058, 0.128), "Rubber", rot=(0, 90, 0), segs=10)
    b.box((w - 0.080, 0.100, 0.004), (0, -0.098, 0.093), dark, bevel=0.0)
    # The tray it comes to rest on.
    b.box((w - 0.100, 0.215, 0.005), (0, front - 0.090, 0.092), dark, rot=(-9, 0, 0), bevel=0.0015)
    for s in (-1, 1):
        b.box((0.006, 0.210, 0.012), (s * (w / 2 - 0.053), front - 0.090, 0.098), dark, rot=(-9, 0, 0), bevel=0.0015)
    b.box((w - 0.104, 0.005, 0.022), (0, front - 0.197, 0.117), dark, bevel=0.002)
    # The panel, a grille on the side, the drawer below.
    b.box((0.070, 0.050, 0.003), (w / 2 - 0.066, 0.050, h + 0.0008), dark, bevel=0.001)
    b.cyl(0.0062, 0.003, (w / 2 - 0.082, 0.050, h + 0.002), "PlasticGrey", segs=12)
    b.box((0.0060, 0.0040, 0.0016), (w / 2 - 0.058, 0.058, h + 0.0030), "BaroLedGreen", bevel=0.0)
    b.box((0.0060, 0.0040, 0.0016), (w / 2 - 0.058, 0.044, h + 0.0030), "PlasticDark", bevel=0.0)
    b.box((w - 0.050, 0.004, 0.040), (0, front - 0.0010, 0.040), dark, bevel=0.0015)
    b.box((0.090, 0.006, 0.010), (0, front - 0.0036, 0.054), "Dark", bevel=0.001)
    words(b, "skriva", 0.0170, (-w / 2 + 0.058, front - 0.0006, 0.076), dark, bold=True)
    words(b, "L 60", 0.0090, (w / 2 - 0.040, front - 0.0006, 0.076), dark)
    for s in (-1, 1):
        for k in range(7):
            b.box((0.0008, 0.070, 0.0032), (s * (w / 2 - 0.0016), 0.060, 0.150 + 0.0085 * k), "Dark", bevel=0.0)
        for y in (-0.120, 0.120):
            b.cyl(0.011, 0.009, (s * (w / 2 - 0.030), y, 0), "Rubber", segs=10)
    # His note on the top, for the day somebody else has to do this.
    b.box((0.076, 0.076, 0.0005), (-0.075, 0.075, h + 0.0004), "PaperOld", rot=(0, 0, 7), bevel=0.0)
    write(b, "KLINGAR", 0.0092, (-0.078, 0.092, h + 0.0009), "PenBlue", rot=(-90, 0, 7))
    write(b, "= ORDER", 0.0092, (-0.074, 0.070, h + 0.0009), "PenBlue", rot=(-90, 0, 7))
    # Behind.
    back = d / 2
    b.xform = BACK
    face = -back - 0.0008
    kit.socket_frame(b, [0.125], [0.052], face, dark, 0.105, 0.145, 0.036, 0.072, 0.006)
    kit.rj45_socket(m, b, 1, 0.125, 0.052, face, tab_up=True)
    b.box((0.062, 0.006, 0.020), (0.020, face - 0.001, 0.052), dark, bevel=0.002)
    b.box((0.050, 0.004, 0.0120), (0.020, face - 0.0042, 0.052), "PortBurgundy", bevel=0.001)
    b.box((0.044, 0.0010, 0.0070), (0.020, face - 0.0060, 0.052), "Dark", bevel=0.0)
    b.box((0.030, 0.004, 0.024), (-0.120, face, 0.052), "Dark", bevel=0.001)
    m.marker("Cable_Printer", (0.020, face - 0.0060, 0.052), xform=b.xform)
    m.marker("Cable_Power", (-0.120, face - 0.0024, 0.052), xform=b.xform)
    b.xform = HOME
    # The lid over the mouth.
    hinge = (0, -0.046, 0.236)
    lid = moving(m, "Lid", hinge)
    lid.box((w - 0.086, 0.0040, 0.128), (0, -0.0885, 0.189), dark, rot=(-42, 0, 0), bevel=0.0012)
    lid.cyl(0.0045, w - 0.092, (-(w - 0.092) / 2, hinge[1], hinge[2]), dark, rot=(0, 90, 0), segs=8)
    # A hole made with something hot, and the string through it.
    edge = (0.092, -0.1270, 0.146)
    lid.lathe([(0.0030, 0), (0.0062, 0.0008), (0.0040, 0.0014)], "Dark", loc=(edge[0], edge[1] + 0.0040, edge[2] + 0.0080), rot=(90 - 42, 0, 0), segs=9)
    bell = moving(m, "Bell", edge, lid)
    x, y, z = edge
    bell.lathe([(0.0040, -0.0010), (0.0052, 0), (0.0040, 0.0010)], "String", loc=(x, y, z + 0.003), rot=(0, 90, 0), segs=9)
    bell.cyl(0.0009, 0.018, (x, y, z - 0.0190), "String", segs=5)
    for turn in (35, 140):
        a = math.radians(turn)
        bell.tube([(x, y, z - 0.0165), (x + 0.007 * math.cos(a), y + 0.004 * math.sin(a) - 0.002, z - 0.0125), (x + 0.013 * math.cos(a), y - 0.003, z - 0.0190)], 0.0007, "String", segs=4, step=0.01)
    bell.lathe([(0, 0), (0.0036, -0.0004), (0.0036, -0.0036), (0.0070, -0.0066), (0.0092, -0.0130), (0.0105, -0.0190), (0.0146, -0.0240), (0.0138, -0.0246), (0.0094, -0.0190), (0, -0.0160)], "Brass", loc=(x, y, z - 0.0185), segs=20)
    bell.lathe([(0, 0), (0.0026, 0.0018), (0.0026, 0.0040), (0, 0.0056)], "Iron", loc=(x, y, z - 0.0475), segs=8)
    # The sheet, where it comes to rest.
    p = moving(m, "Paper", (0, front - 0.076, 0.1115))
    for flip in (0, 1):
        for k in range(6):
            t0, t1 = -0.1485 + 0.297 * k / 6, -0.1485 + 0.297 * (k + 1) / 6
            z0, z1 = 0.010 * (t0 / 0.1485) ** 2, 0.010 * (t1 / 0.1485) ** 2
            a = math.radians(-9)
            def at(px, t, up):
                return (px, front - 0.076 + t * math.cos(a) - up * math.sin(a), 0.1115 + t * math.sin(a) + up * math.cos(a) - 0.0003 * flip)
            q = [at(-0.105, t0, z0), at(0.105, t0, z0), at(0.105, t1, z1), at(-0.105, t1, z1)]
            p.poly(q if not flip else q[::-1], "Paper")
    # An order, to be read by whoever stands before it. It has no number: every sheet that comes is this one.
    was = p.xform
    p.xform = was @ kit.Matrix.Translation((0, front - 0.076, 0.1115)) @ kit.Matrix.Rotation(math.radians(-9), 4, "X")
    lift = lambda t: 0.010 * (t / 0.1485) ** 2 + 0.0007
    words(p, "BESTÄLLNING", 0.0105, (-0.085, 0.118, lift(0.124)), "PrintDark", rot=(-90, 0, 0), bold=True, align="LEFT")
    for k, (long, gap) in enumerate([(0.062, 0.096), (0.048, 0.085), (0.055, 0.074), (0.150, 0.052), (0.118, 0.041), (0.134, 0.030), (0.040, 0.006)]):
        p.box((long, 0.0034, 0.0002), (-0.085 + long / 2, gap, lift(gap)), "PrintDark", bevel=0.0)
    p.xform = was
    m.marker("Paper_Way", (0, 0, 0))
    save(m, "baro_printer")


# ---------------------------------------------------------------- the computer

def baro_tower():
    """The computer the whole shop hangs on. Beige and grey, put together in 1999 by somebody in Valbo, on two planks since the pipe
    in the wall froze. Where it is switched on, the dust has the marks of one finger in it."""
    m = kit.Model("BaroTower")
    b = m.root
    lift, w, d, h = 0.045, 0.204, 0.440, 0.440
    front = -d / 2
    for y in (-0.155, 0.155):
        b.box((0.262, 0.078, lift), (0.004, y, lift / 2), "PineGrey", rot=(0, 0, 1.4 if y < 0 else -2.0), bevel=0.003)
    cz = lift + h / 2
    b.box((w - 0.004, d - 0.030, h - 0.004), (0, 0.012, cz), "TowerGrey", bevel=0.002)
    # The front: beige above, grey below with slots for the air.
    b.box((w, 0.034, h * 0.70), (0, front + 0.017, lift + h * 0.65), "Beige", bevel=0.008, segs=2)
    b.box((w, 0.030, h * 0.30), (0, front + 0.017, lift + h * 0.150), "TowerGrey", bevel=0.008, segs=2)
    y = front - 0.0004
    for k, (z, high, mat) in enumerate(((lift + 0.392, 0.040, "BeigeOld"), (lift + 0.346, 0.040, "Beige"), (lift + 0.300, 0.040, "Beige"))):
        b.box((0.150, 0.004, high), (0, y, z), mat, bevel=0.0015)
        if k == 0:
            b.box((0.128, 0.002, 0.0016), (0, y - 0.0024, z + 0.003), "Dark", bevel=0.0)
            b.box((0.010, 0.003, 0.004), (0.058, y - 0.0028, z - 0.011), "Beige", bevel=0.0008)
            words(b, "48x", 0.0070, (-0.056, y - 0.0022, z - 0.011), "PrinterDark")
    b.box((0.104, 0.004, 0.026), (0, y, lift + 0.256), "BeigeOld", bevel=0.0012)
    b.box((0.092, 0.002, 0.004), (0, y - 0.0024, lift + 0.261), "Dark", bevel=0.0)
    b.box((0.011, 0.004, 0.005), (0.038, y - 0.0030, lift + 0.249), "Beige", bevel=0.0008)
    # The button, two lamps, and what the finger has left.
    bz = lift + 0.186
    b.lathe([(0.0120, 0), (0.0130, 0.0030), (0.0150, 0.0030), (0.0160, 0)], "BeigeOld", loc=(0.040, y + 0.001, bz), rot=FRONT, segs=20)
    b.lathe([(0.0115, 0), (0.0112, 0.0038), (0.0090, 0.0048), (0, 0.0044)], "Clean", loc=(0.040, y + 0.001, bz), rot=FRONT, segs=20)
    b.box((0.0060, 0.003, 0.0034), (-0.030, y - 0.0010, bz + 0.005), "BaroLedGreen", bevel=0.0)
    b.box((0.0060, 0.003, 0.0034), (-0.030, y - 0.0010, bz - 0.006), "BaroLedAmber", bevel=0.0)
    for k in range(7):
        b.box((0.138, 0.002, 0.0052), (0, y - 0.0002, lift + 0.028 + 0.0120 * k), "Dark", bevel=0.0)
    # Dust: a film on the front that is gone where he puts his thumb, wads in the slots, and felt on the top.
    rng = random.Random(1999)
    cells = 26
    for i in range(cells):
        for j in range(cells):
            x0, z0 = -0.094 + 0.188 * i / cells, lift + 0.120 + 0.118 * j / cells
            x, z = x0 + 0.0036, z0 + 0.0023
            near = min(math.hypot((x - 0.040) / 1.25, z - bz), math.hypot(x - 0.018, (z - bz + 0.020) / 1.4) + 0.008, math.hypot(x - 0.064, (z - bz - 0.012) / 1.2) + 0.010)
            if near < 0.0215 + rng.uniform(-0.002, 0.002) or abs(x + 0.030) < 0.006 and abs(z - bz) < 0.011:
                continue
            b.poly([(x0, y - 0.0003, z0), (x0 + 0.0073, y - 0.0003, z0), (x0 + 0.0073, y - 0.0003, z0 + 0.0046), (x0, y - 0.0003, z0 + 0.0046)], "DustThin")
    for k in range(34):
        x, row = rng.uniform(-0.066, 0.066), rng.randrange(7)
        b.lathe([(0, 0), (0.0040, 0.0010), (0, 0.0022)], "Dust", loc=(x, y - 0.0006, lift + 0.026 + 0.0120 * row), rot=(90, 0, 0), scale=(rng.uniform(0.8, 2.4), 0.6, 1), segs=6)
    top = lift + h - 0.002
    nx, ny = 9, 18
    hs = [[0.0010 + 0.0022 * rng.random() for _ in range(nx + 1)] for _ in range(ny + 1)]
    for j in range(ny):
        for i in range(nx):
            q = [(-w / 2 + 0.004 + (w - 0.008) * u / nx, front + 0.036 + (d - 0.046) * v / ny, top + hs[v][u]) for u, v in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            b.poly(q, "Dust")
    # Whose it is.
    b.box((0.056, 0.0006, 0.024), (-0.062, y - 0.0024, lift + 0.302), "Label", rot=(0, -1.5, 0), bevel=0.0)
    words(b, "Valbo Data 1999", 0.0060, (-0.062, y - 0.0030, lift + 0.306), "PrintDark", rot=(0, -1.5, 0))
    write(b, "STÄNG EJ AV", 0.0060, (-0.062, y - 0.0030, lift + 0.297), "PenRed", rot=(0, -1.5, 0))
    # The back.
    b.xform = BACK
    face = -(d / 2 - 0.003) - 0.0002
    b.box((w - 0.010, 0.0014, h - 0.012), (0, face + 0.0006, cz), "SteelDark", bevel=0.0)
    f = face - 0.0004
    # The power supply with its fan, up to the left, seen from behind.
    pz = lift + 0.372
    b.box((0.150, 0.002, 0.086), (0.012, f, pz), "Steel", bevel=0.0008)
    b.lathe([(0, 0), (0.0345, 0.0002)], "Dark", loc=(0.040, f - 0.0008, pz), rot=FRONT, segs=26, side="up")
    b.box((0.028, 0.004, 0.022), (-0.038, f - 0.0010, pz), "Dark", bevel=0.001)
    m.marker("Cable_Power", (-0.038, f - 0.0030, pz), xform=b.xform)
    for k in range(4):
        b.lathe([(0.0080 + 0.0085 * k, 0), (0.0088 + 0.0085 * k, 0.0010), (0.0096 + 0.0085 * k, 0)], "Steel", loc=(0.040, f - 0.0048, pz), rot=FRONT, segs=22)
    for a in (45, 135):
        b.box((0.070, 0.0010, 0.0014), (0.040, f - 0.0050, pz), "Steel", rot=(0, a, 0), bevel=0.0)
    # Round and square sockets, one over the other.
    sx = 0.066
    for z, mat, name in ((lift + 0.292, "PortViolet", "Cable_Kbd"), (lift + 0.270, "PortGreen", "Cable_Mouse")):
        b.lathe([(0.0068, 0.0020), (0.0072, 0)], "Steel", loc=(sx, f, z), rot=FRONT, segs=16)
        b.lathe([(0, 0.0022), (0.0066, 0.0020)], mat, loc=(sx, f, z), rot=FRONT, segs=16, side="up")
        m.marker(name, (sx, f - 0.0022, z), xform=b.xform)
    pz = lift + 0.216
    b.box((0.014, 0.004, 0.054), (sx, f, pz), "PortBurgundy", bevel=0.0012)
    b.box((0.0075, 0.0010, 0.045), (sx, f - 0.0024, pz), "Dark", bevel=0.0)
    m.marker("Cable_Printer", (sx, f - 0.0030, pz), rot=(0, 90, 0), xform=b.xform)
    pz = lift + 0.160
    b.box((0.013, 0.004, 0.032), (sx, f, pz), "PortBlue", bevel=0.0012)
    b.box((0.0070, 0.0010, 0.022), (sx, f - 0.0024, pz), "Dark", bevel=0.0)
    m.marker("Cable_Vga", (sx, f - 0.0030, pz), xform=b.xform)
    # Cards: four plates across, the third with a network socket.
    for k in range(4):
        z = lift + 0.108 - 0.0225 * k
        if k != 1:
            b.box((0.120, 0.0016, 0.0170), (0.020, f, z), "Steel", bevel=0.0006)
    nz = lift + 0.0855
    kit.socket_frame(b, [0.030], [nz], f - 0.0004, "Steel", -0.040, 0.080, nz - 0.0085, nz + 0.0085, 0.004)
    kit.rj45_socket(m, b, 1, 0.030, nz, f - 0.0004, tab_up=True)
    for k in range(11):
        b.box((0.0030, 0.0006, 0.034), (-0.070 + 0.0062 * k, f - 0.0002, lift + 0.262), "Dark", bevel=0.0)
    fan = moving(m, "Fan", (-0.040, d / 2 - 0.003 + 0.0010, lift + 0.372))
    fan.xform = BACK
    for k in range(7):
        a = math.tau * k / 7
        flat(fan, [(0.040 + rad * math.cos(a + t), lift + 0.372 + rad * math.sin(a + t)) for rad, t in ((0.010, -0.3), (0.0315, -0.05), (0.0325, 0.55), (0.010, 0.35))], f - 0.0024, "PlasticDark")
    flat(fan, ring_disc(0.040, lift + 0.372, 0.0125, 14), f - 0.0030, "PlasticDark")
    b.xform = HOME
    m.marker("Button", (0.040, y - 0.004, bz))
    save(m, "baro_tower")


def baro_carton_front():
    """The carton that stands before it, so that nobody kicks it: keys for clocks, of all sizes."""
    m = kit.Model("BaroCartonFront")
    b = m.root
    w, d, h = 0.350, 0.220, 0.385
    b.box((w, d, h), (0, 0, h / 2), "CardPale", bevel=0.003)
    b.box((w - 0.002, 0.050, 0.0006), (0, 0, h + 0.0003), "Tape", bevel=0.0)
    for s in (-1, 1):
        b.box((0.0006, 0.050, 0.055), (s * (w / 2 + 0.0003), 0, h - 0.0275), "Tape", bevel=0.0)
    write(b, "NYCKLAR", 0.044, (0, -d / 2 - 0.0006, h * 0.62), "Pencil", wide=0.09)
    write(b, "DIV. STORLEKAR", 0.020, (0.004, -d / 2 - 0.0006, h * 0.45), "Pencil", wide=0.10)
    # The corner that a foot has met.
    b.box((0.050, 0.004, 0.040), (-w / 2 + 0.030, -d / 2 - 0.001, 0.034), "CardDark", rot=(6, 30, 0), bevel=0.001)
    save(m, "baro_carton_front")


def baro_parcels():
    """By the door: what goes with the post van at half past twelve, on a pallet he has made himself."""
    m = kit.Model("BaroParcels")
    b = m.root
    for x in (-0.24, 0, 0.24):
        b.box((0.045, 0.38, 0.060), (x, 0, 0.030), "PineGrey", bevel=0.003)
    for k in range(5):
        b.box((0.62, 0.066, 0.016), (0, -0.155 + 0.078 * k, 0.068), "PineOld" if k % 2 else "PineGrey", bevel=0.002)
    z = 0.076
    parcel(b, (0.400, 0.300, 0.200), (-0.085, 0.020, z), 2, ["FAM. HEDLUND", "STORGATAN 11", "ARVIKA"], seed=11, label=(0.120, 0.080), face="front")
    parcel(b, (0.180, 0.260, 0.170), (0.222, 0.010, z), -5, ["O. NORDIN", "UMEÅ"], "KraftDark", seed=12, label=(0.090, 0.055), face="front")
    parcel(b, (0.300, 0.240, 0.130), (-0.120, 0.015, z + 0.204), -7, ["S. ÅKERMAN", "BOX 9", "HJO"], seed=13, label=(0.105, 0.066), face="front")
    parcel(b, (0.165, 0.140, 0.100), (0.205, -0.010, z + 0.174), 14, ["I. LÖV", "YSTAD"], seed=14, label=(0.082, 0.050), face="front")
    parcel(b, (0.220, 0.160, 0.090), (-0.105, 0.010, z + 0.338), 9, ["G. MALM", "KIRUNA"], "KraftDark", seed=15, label=(0.088, 0.052), face="front")
    save(m, "baro_parcels")


def baro_wood_wool():
    """A margarine crate, and wood wool that will not stay in it."""
    m = kit.Model("BaroWoodWool")
    b = m.root
    w, d, h = 0.540, 0.360, 0.310
    for s in (-1, 1):
        for k in range(3):
            b.box((w, 0.012, 0.094), (0, s * (d / 2 - 0.006), 0.055 + 0.100 * k), "PineOld" if k != 1 else "Pine", rot=(0, 0.3 * s * (k - 1), 0), bevel=0.002)
            b.box((0.012, d - 0.026, 0.094), (s * (w / 2 - 0.006), 0, 0.055 + 0.100 * k), "PineOld" if k != 2 else "Pine", bevel=0.002)
        for t in (-1, 1):
            b.box((0.026, 0.026, h - 0.01), (s * (w / 2 - 0.026), t * (d / 2 - 0.026), h / 2), "PineGrey", bevel=0.002)
    b.box((w - 0.02, d - 0.02, 0.012), (0, 0, 0.012), "PineGrey", bevel=0.0)
    write(b, "TRÄULL", 0.052, (-0.02, -d / 2 - 0.0008, 0.160), "PrintDark", wide=0.13, slant=0.02)
    heap(b, w - 0.030, d - 0.030, 0.215, 0.150, 21, nx=16, ny=11)
    curls(b, [(-0.13, 0.02, 0.335, 0.11, 90), (0.10, -0.03, 0.340, 0.12, 100), (0.0, 0.08, 0.335, 0.11, 60), (0.17, 0.08, 0.310, 0.08, 40), (-0.20, -0.09, 0.300, 0.06, 40), (0.05, -0.15, 0.305, 0.07, 46)], 21, 0.075)
    curls(b, [(0.33, -0.06, 0.004, 0.05, 9), (0.12, -0.25, 0.004, 0.07, 10)], 22, 0.050)
    save(m, "baro_wood_wool")


bk.run([baro_table, baro_table_leaf, baro_paper_roll, baro_string, baro_scales, baro_packing, baro_bench_things, baro_stamp_pad, baro_stamp, baro_printer, baro_tower, baro_carton_front, baro_parcels, baro_wood_wool])
