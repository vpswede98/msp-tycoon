"""What Lagerlund has round him in the packing room at Barometerboden: the cupboard with the coffee, the stool, the radiator, the calendar
with the post van's times, his coat, the keys, the barograph in the window, and the tall clock under its cloth. See tools/blender/baro_kit.py.

    blender -b --factory-startup --python tools/blender/make_baro_things.py
"""
import math
import os
import random
import sys

import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import dial, extrude, flat, ring_disc, save, words, write  # noqa: E402

FRONT = (90, 0, 0)
bk.COLOURS.update({"SeaBlue": ("#33485A", bk.CARD), "SeaPale": ("#8FA3AC", bk.CARD), "CalRed": ("#A32C22", bk.CARD), "Lino": ("#3B4238", bk.SATIN), "CoffeeRing": ("#5A3B22", bk.CARD), "CupWhite": ("#DDD9CE", bk.GLOSS), "CupBlue": ("#33507A", bk.GLOSS),
                   "Stoneware": ("#6A4A30", bk.GLOSS), "Coffee": ("#1E120B", bk.GLOSS), "TinYellow": ("#B8933B", bk.SATIN), "StoolGreen": ("#51604F", bk.SATIN), "Sheet": ("#A9A28E", bk.CARD), "SheetDark": ("#8D8673", bk.CARD), "CapGrey": ("#3B3C3C", bk.CARD),
                   "Lining": ("#2C2F33", bk.CARD), "SmokeInk": ("#3B2F55", bk.CARD)})


def cloth(part, rings, mat, folds, seed, segs=44, close=0.0, soft=1.0):
    """Something soft that hangs. rings: (z, half wide, half deep, middle x, middle y, how deep the folds are), from the top down."""
    rng = random.Random(seed)
    waves = [(folds, rng.uniform(0, 6.28), 1.0), (folds * 2 - 1, rng.uniform(0, 6.28), 0.45), (3, rng.uniform(0, 6.28), 0.5)]
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rows = []
    for j, (z, w, d, cx, cy, deep) in enumerate(rings):
        row = []
        for i in range(segs):
            a = math.tau * i / segs
            k = sum(math.sin(a * n + p + 0.12 * j * soft) * level for n, p, level in waves) / 1.6
            c, s = math.cos(a), math.sin(a)
            # Between a circle and a square: what is under it has corners.
            grow = 1.0 / max(abs(c) ** 1.35 + abs(s) ** 1.35, 1e-6) ** (1 / 1.35) if close else 1.0
            row.append(tmp.verts.new((cx + (w * grow + deep * k) * c, cy + (d * grow + deep * k) * s, z + (0.010 * k if j == len(rings) - 1 else 0.0))))
        rows.append(row)
    for j in range(len(rows) - 1):
        for i in range(segs):
            f = tmp.faces.new((rows[j][i], rows[j + 1][i], rows[j + 1][(i + 1) % segs], rows[j][(i + 1) % segs]))
            for loop in f.loops:
                loop[uv].uv = (loop.vert.co.x + loop.vert.co.y, loop.vert.co.z)
    tmp.faces.new(rows[0])
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def baro_cupboard():
    """A kitchen cupboard that was too good to throw away, painted three times. The top is linoleum."""
    m = kit.Model("BaroCupboard")
    b = m.root
    w, d, h = 0.840, 0.420, 0.860
    b.box((w - 0.030, d - 0.030, h - 0.110), (0, 0.010, 0.080 + (h - 0.110) / 2), "FramePaint", bevel=0.004)
    b.box((w - 0.080, d - 0.080, 0.080), (0, 0.020, 0.040), "FrameWorn", bevel=0.002)
    b.box((w, d, 0.026), (0, 0, h - 0.017), "PineOld", bevel=0.004, segs=2)
    b.box((w - 0.010, d - 0.010, 0.004), (0, 0, h - 0.002), "Lino", bevel=0.001)
    b.box((w, 0.004, 0.022), (0, -d / 2 - 0.001, h - 0.014), "Steel", bevel=0.001)
    y = -d / 2 + 0.022
    for s in (-1, 1):
        cx = s * 0.198
        # A drawer over each door. The left one has never shut quite.
        out = 0.012 if s < 0 else 0.0
        b.box((0.380, 0.020, 0.118), (cx, y - out, 0.758), "FramePaint", bevel=0.004, segs=2)
        b.box((0.382, 0.020, 0.560), (cx, y, 0.400), "FramePaint", bevel=0.004, segs=2)
        for sx, sz, bw, bh in ((0, 0.250, 0.300, 0.010), (0, -0.250, 0.300, 0.010), (-0.150, 0, 0.010, 0.510), (0.150, 0, 0.010, 0.510)):
            b.box((bw, 0.004, bh), (cx + sx, y - 0.0110, 0.400 + sz), "FrameWorn", bevel=0.001)
        # Cups to pull a drawer by, and a knob; the paint is gone round them.
        b.lathe([(0, 0), (0.030, 0.003), (0.034, 0.012), (0.030, 0.018)], "BrassOld", loc=(cx, y - out - 0.010, 0.766), rot=FRONT, segs=18, scale=(1.25, 1, 1))
        flat(b, ring_disc(-s * 0.026 + 0.0, 0.470, 0.030, 12), y - 0.01025, "PineOld")
        b.lathe([(0.006, 0), (0.006, 0.010), (0.014, 0.018), (0.012, 0.025), (0, 0.027)], "BrassOld", loc=(-s * 0.026, y - 0.010, 0.470), rot=FRONT, segs=14)
        for z in (0.200, 0.600):
            b.box((0.010, 0.006, 0.046), (s * 0.391, y - 0.009, z), "BrassOld", bevel=0.001)
    # Rings from a cup that always stands in the same place, and once beside it.
    for x, yy, turn in ((0.105, -0.060, 0.4), (0.117, -0.050, 3.6)):
        for i in range(20):
            if i in (3, 4, 11):
                continue
            a = turn + math.tau * i / 20
            b.box((0.0125, 0.0020, 0.0002), (x + 0.036 * math.cos(a), yy + 0.036 * math.sin(a), h + 0.0002), "CoffeeRing", rot=(0, 0, math.degrees(a) + 90), bevel=0.0)
    save(m, "baro_cupboard")


def baro_cups():
    """Two cups. One is his. The other one stands upside down on a napkin, for who may come."""
    m = kit.Model("BaroCups")
    b = m.root
    his = [(0, 0.004), (0.026, 0.004), (0.028, 0), (0.036, 0.020), (0.0385, 0.058), (0.0392, 0.078), (0.0368, 0.078), (0.0345, 0.040), (0.026, 0.012), (0, 0.010)]
    b.lathe(his, "Stoneware", loc=(-0.070, 0.0, 0), segs=26)
    b.lathe([(0, 0), (0.0353, 0)], "Coffee", loc=(-0.070, 0.0, 0.046), segs=22)
    b.tube([(-0.070 + 0.036, -0.004, 0.062), (-0.070 + 0.060, -0.010, 0.060), (-0.070 + 0.062, -0.010, 0.036), (-0.070 + 0.036, -0.004, 0.024)], 0.0046, "Stoneware", segs=8)
    b.box((0.120, 0.120, 0.0012), (0.072, 0.004, 0.0006), "Paper", rot=(0, 0, 12), bevel=0.0)
    guest = [(0.0360, 0), (0.0372, 0.002), (0.0350, 0.034), (0.0260, 0.056), (0.0200, 0.060), (0.0200, 0.064), (0.0170, 0.064), (0.0165, 0.061), (0, 0.061)]
    b.lathe(guest, "CupWhite", loc=(0.072, 0.004, 0.0012), segs=26)
    b.lathe([(0.0375, 0), (0.0377, 0.0035), (0.0366, 0.0068)], "CupBlue", loc=(0.072, 0.004, 0.0016), segs=26)
    b.tube([(0.072 + 0.030, 0.012, 0.044), (0.072 + 0.054, 0.020, 0.040), (0.072 + 0.054, 0.020, 0.020), (0.072 + 0.035, 0.013, 0.013)], 0.0034, "CupWhite", segs=8)
    # Lumps of sugar in a tin, and a spoon.
    b.cyl(0.036, 0.070, (0.010, 0.085, 0), "TinYellow", segs=22, bevel=0.002)
    b.cyl(0.0372, 0.012, (0.010, 0.085, 0.066), "TinYellow", segs=22, bevel=0.002)
    b.quad(0.042, 0.026, (0.010, 0.0483, 0.034), "Label")
    write(b, "SOCKER", 0.0072, (0.010, 0.0478, 0.030), "Pencil", wide=0.14)
    b.box((0.088, 0.0050, 0.0014), (-0.012, -0.058, 0.0030), "Steel", rot=(0, 0, 24), bevel=0.0005)
    b.lathe([(0, 0), (0.010, 0.0016), (0.013, 0.004)], "Steel", loc=(0.032, -0.0385, 0.0004), rot=(0, 0, 24), segs=14, scale=(1.5, 1, 1))
    save(m, "baro_cups")


def baro_stool():
    """Two steps and a seat: he sits on it at three, and stands on it when somebody wants an A or a B."""
    m = kit.Model("BaroStool")
    b = m.root
    h = 0.560
    b.box((0.350, 0.270, 0.026), (0, 0.030, h - 0.013), "StoolGreen", bevel=0.006, segs=2)
    # Bare wood where he sits, and on the step where his shoe goes.
    flat(b, [(0.115 * math.cos(math.tau * i / 16) * (1 + 0.10 * math.sin(3 * i)), 0.078 * math.sin(math.tau * i / 16) * (1 + 0.12 * math.cos(2 * i))) for i in range(16)], 0, "BenchWorn", loc=(0.008, 0.022, h + 0.0005), rot=(-90, 0, 0))
    for s in (-1, 1):
        x = s * 0.150
        b.box((0.022, 0.044, h - 0.020), (x, 0.140, (h - 0.026) / 2), "StoolGreen", rot=(-3, 0, 0), bevel=0.003)
        b.box((0.022, 0.044, h - 0.020), (x, -0.060, (h - 0.026) / 2), "StoolGreen", rot=(8, 0, 0), bevel=0.003)
        b.box((0.020, 0.240, 0.040), (x, 0.040, 0.215), "StoolGreen", bevel=0.003)
        b.box((0.018, 0.180, 0.036), (x, -0.090, 0.224), "StoolGreen", bevel=0.003)
        b.box((0.022, 0.034, 0.225), (x, -0.158, 0.1125), "StoolGreen", bevel=0.003)
    b.box((0.330, 0.150, 0.022), (0, -0.115, 0.253), "StoolGreen", bevel=0.005, segs=2)
    flat(b, [(0.100 * math.cos(math.tau * i / 14) * (1 + 0.14 * math.sin(2 * i)), 0.045 * math.sin(math.tau * i / 14)) for i in range(14)], 0, "BenchWorn", loc=(-0.020, -0.128, 0.2646), rot=(-90, 0, 0))
    b.box((0.290, 0.018, 0.036), (0, 0.142, 0.330), "StoolGreen", bevel=0.003)
    save(m, "baro_stool")


def baro_radiator():
    """An electric one, from when they still were heavy. It is always on, and always at three."""
    m = kit.Model("BaroRadiator")
    b = m.root
    w, low, high = 0.900, 0.155, 0.600
    mid, tall = (low + high) / 2, high - low
    for s in (-1, 1):
        b.box((0.026, 0.028, 0.120), (s * 0.300, -0.013, mid), "SteelDark", bevel=0.002)
    extrude(b, bk.rounded(w, tall, 0.018), -0.086, -0.026, "RadiatorCream", loc=(0, 0, mid))
    # Pressed ribs, and the slits along the top where the warm air comes out.
    for k in range(17):
        x = -0.355 + 0.0405 * k
        b.box((0.016, 0.006, tall - 0.110), (x, -0.0870, mid - 0.014), "RadiatorCream", bevel=0.0028, segs=2)
    for k in range(26):
        b.box((0.020, 0.034, 0.0012), (-0.400 + 0.032 * k, -0.056, high + 0.0003), "Dark", bevel=0.0)
    b.box((0.078, 0.010, tall - 0.050), (w / 2 - 0.058, -0.088, mid), "PlasticGrey", bevel=0.003)
    b.lathe([(0.022, 0), (0.022, 0.012), (0.019, 0.016), (0, 0.016)], "PlasticDark", loc=(w / 2 - 0.058, -0.093, mid + 0.085), rot=FRONT, segs=20)
    b.box((0.0028, 0.0006, 0.013), (w / 2 - 0.053, -0.1094, mid + 0.097), "White", rot=(0, 24, 0), bevel=0.0)
    for k in range(6):
        a = math.radians(-130 + 52 * k)
        words(b, str(k), 0.0085, (w / 2 - 0.058 + 0.031 * math.sin(a), -0.0934, mid + 0.082 + 0.031 * math.cos(a)), "PrintDark")
    b.box((0.012, 0.0030, 0.007), (w / 2 - 0.058, -0.0936, mid - 0.010), "HandRed", bevel=0.0008)
    # He dries his gloves on it. They lie on the end where it is not too hot.
    for x, turn in ((-0.315, 4), (-0.225, -7)):
        b.box((0.074, 0.070, 0.016), (x, -0.050, high + 0.0095), "CapGrey", rot=(0, 0, turn), bevel=0.006, segs=2)
        b.box((0.068, 0.012, 0.105), (x + 0.002, -0.0915, high - 0.046), "CapGrey", rot=(5, turn * 0.4, 0), bevel=0.005, segs=2)
        for k in range(4):
            b.box((0.0145, 0.011, 0.050 - 0.006 * abs(k - 1.3)), (x - 0.025 + 0.0172 * k, -0.0935, high - 0.118), "CapGrey", rot=(3, turn * 0.4 + (k - 1.5) * 2, 0), bevel=0.004, segs=2)
        b.box((0.015, 0.012, 0.050), (x + 0.044, -0.090, high - 0.052), "CapGrey", rot=(5, -26, 0), bevel=0.004, segs=2)
    m.marker("Cable_Power", (w / 2 - 0.090, -0.050, low), (180, 0, 0))
    save(m, "baro_radiator")


def baro_calendar():
    """January 2009, up to this morning, and when the post van comes."""
    m = kit.Model("BaroCalendar")
    b = m.root
    b.box((0.240, 0.0040, 0.360), (0, -0.0022, 0), "CardWhite", bevel=0.0008)
    y = -0.0045
    # The picture: a skerry with a light, printed in three colours.
    b.box((0.216, 0.0004, 0.118), (0, y, 0.106), "SeaPale", bevel=0.0)
    flat(b, [(-0.108, 0.047), (0.108, 0.047), (0.108, 0.088), (-0.108, 0.086)], y - 0.0004, "SeaBlue")
    flat(b, [(-0.004, 0.079), (0.020, 0.074), (0.076, 0.078), (0.084, 0.088), (0.062, 0.095), (0.040, 0.094), (0.022, 0.100), (0.006, 0.091)], y - 0.0008, "CardGrey")
    flat(b, [(0.030, 0.095), (0.046, 0.095), (0.0435, 0.134), (0.0325, 0.134)], y - 0.0010, "Paper")
    flat(b, [(0.0315, 0.110), (0.0450, 0.110), (0.0442, 0.121), (0.0320, 0.121)], y - 0.0012, "CalRed")
    flat(b, [(0.0305, 0.134), (0.0455, 0.134), (0.0420, 0.147), (0.0380, 0.152), (0.0340, 0.147)], y - 0.0011, "PrintDark")
    words(b, "MISTLUR", 0.0200, (-0.052, y - 0.0012, 0.132), "SeaBlue", bold=True)
    words(b, "Barometrar och skeppsur", 0.0068, (-0.052, y - 0.0012, 0.119), "PrintDark")
    b.box((0.224, 0.0060, 0.008), (0, -0.0040, 0.0385), "SteelDark", bevel=0.001)
    b.box((0.216, 0.0022, 0.200), (0, y, -0.066), "Paper", bevel=0.0)
    y -= 0.0014
    words(b, "Januari 2009", 0.0150, (-0.100, y, 0.0135), "PrintDark", bold=True, align="LEFT")
    left, step, down = -0.074, 0.0272, 0.0245
    for k, day in enumerate(["M", "T", "O", "T", "F", "L", "S"]):
        words(b, day, 0.0070, (left + step * k, y, -0.0050), "CalRed" if k == 6 else "PrintDark")
    b.box((0.196, 0.0002, 0.0005), (0.000, y, -0.0085), "PrintDark", bevel=0.0)
    for date in range(1, 32):
        slot = date + 2            # the first was a Thursday
        col, row = slot % 7, slot // 7
        x, z = left + step * col, -0.0265 - down * row
        words(b, str(date), 0.0128, (x, y, z), "CalRed" if col == 6 or date in (1, 6) else "PrintDark", bold=col == 6)
        if date < 28:
            rng = random.Random(date)
            b.box((0.0200, 0.0002, 0.0009), (x + rng.uniform(-0.001, 0.001), y - 0.0004, z + 0.0046), "Pencil", rot=(0, -34 + rng.uniform(-7, 7), 0), bevel=0.0)
        if col == 0 or date == 1:
            words(b, str(row + 1), 0.0056, (-0.0985, y, z + 0.002), "CardGrey")
    # His own slip under it, on a pin.
    b.box((0.170, 0.0008, 0.066), (0.006, -0.0030, -0.212), "PaperOld", rot=(0, -1.2, 0), bevel=0.0)
    write(b, "POSTBILEN 12.30", 0.0145, (0.006, -0.0038, -0.206), "PenBlue", wide=0.14)
    write(b, "LÖRDAG INGEN", 0.0105, (0.006, -0.0038, -0.232), "PenBlue", wide=0.14)
    b.cyl(0.0036, 0.0040, (0.000, -0.0030, -0.184), "HandRed", rot=FRONT, segs=10)
    b.cyl(0.0030, 0.010, (0, 0.002, 0.176), "Steel", rot=FRONT, segs=8)
    save(m, "baro_calendar")


def baro_coat():
    """His outdoor coat, a scarf put in the sleeve so that it is not forgotten, and a cap over it all."""
    m = kit.Model("BaroCoat")
    b = m.root
    b.box((0.300, 0.020, 0.070), (0, -0.010, 0.030), "PineOld", bevel=0.004, segs=2)
    for x in (-0.095, 0.0, 0.095):
        b.tube([(x, -0.020, 0.040), (x, -0.052, 0.034), (x, -0.066, 0.044), (x, -0.068, 0.062)], 0.0042, "CastBlack", segs=8)
        b.tube([(x, -0.020, 0.020), (x, -0.040, 0.012), (x, -0.052, 0.022)], 0.0036, "CastBlack", segs=8)
    # It hangs by its loop, so the shoulders fall together.
    cloth(b, [(0.040, 0.030, 0.026, 0.0, -0.058, 0.002), (0.010, 0.085, 0.045, 0.0, -0.066, 0.006), (-0.070, 0.128, 0.058, 0.0, -0.074, 0.010), (-0.260, 0.142, 0.062, 0.004, -0.076, 0.014), (-0.520, 0.152, 0.064, 0.002, -0.078, 0.018),
              (-0.780, 0.166, 0.068, -0.004, -0.080, 0.022), (-0.985, 0.176, 0.070, -0.006, -0.082, 0.026)], "CoatWool", 7, 3)
    for s, reach in ((-1, -0.640), (1, -0.610)):
        cloth(b, [(-0.020, 0.030, 0.034, s * 0.105, -0.080, 0.002), (-0.120, 0.044, 0.044, s * 0.146, -0.088, 0.004), (-0.360, 0.042, 0.044, s * 0.164, -0.092, 0.005), (reach, 0.046, 0.046, s * 0.168, -0.094, 0.004)], "CoatWool", 3, 5 + s, segs=18)
    b.box((0.012, 0.004, 0.860), (0.018, -0.158, -0.500), "Lining", rot=(-1.2, 0.8, 0), bevel=0.001)
    for k in range(4):
        b.cyl(0.0105, 0.0040, (-0.012, -0.152 - 0.004 * k, -0.170 - 0.165 * k), "Ink", rot=FRONT, segs=12)
    # The scarf looks out of the left sleeve.
    cloth(b, [(-0.560, 0.030, 0.030, 0.168, -0.094, 0.003), (-0.640, 0.036, 0.030, 0.172, -0.096, 0.006), (-0.720, 0.044, 0.022, 0.176, -0.096, 0.008)], "ScarfRed", 5, 8, segs=20)
    cloth(b, [(0.112, 0.048, 0.050, -0.095, -0.066, 0.003), (0.094, 0.104, 0.086, -0.095, -0.072, 0.004), (0.070, 0.106, 0.092, -0.095, -0.074, 0.003), (0.054, 0.092, 0.080, -0.095, -0.072, 0.001)], "CapGrey", 4, 9, segs=26)
    b.box((0.120, 0.058, 0.006), (-0.095, -0.158, 0.056), "CapGrey", rot=(-16, 0, 0), bevel=0.0028, segs=2)
    save(m, "baro_coat")


def baro_keys():
    """The keys that wind them, one for each kind, on nails. What belongs on an empty nail is in his pocket."""
    m = kit.Model("BaroKeys")
    b = m.root
    b.box((0.240, 0.014, 0.300), (0, -0.007, 0), "PineOld", bevel=0.003)
    write(b, "NYCKLAR", 0.0150, (0, -0.0146, 0.118), "Pencil", wide=0.12)
    rng = random.Random(8)
    names = ["2", "4", "6", "8", "10", "11", "14", "GÖK", "SKEPP"]
    for i, name in enumerate(names):
        x, z = -0.076 + 0.076 * (i % 3), 0.082 - 0.098 * (i // 3)
        b.cyl(0.0014, 0.014, (x, -0.012, z), "Steel", rot=FRONT, segs=6)
        write(b, name, 0.0082, (x, -0.0146, z + 0.008), "Pencil", wide=0.14, seed=i)
        if i == 4:
            continue
        lean, big = rng.uniform(-4, 4), 0.72 + 0.05 * (i % 4)
        for s in (-1, 1):
            b.lathe([(0.0040 * big, -0.0008), (0.0120 * big, -0.0008), (0.0120 * big, 0.0008), (0.0040 * big, 0.0008), (0.0040 * big, -0.0008)], "BrassOld" if i % 3 else "Steel", loc=(x + s * 0.0100 * big, -0.0195, z - 0.010 * big), rot=(90, lean, 0), segs=14)
        b.cyl(0.0036 * big, 0.038 * big, (x, -0.0195, z - 0.056 * big), "BrassOld" if i % 3 else "Steel", rot=(0, lean, 0), segs=8)
    save(m, "baro_keys")


def baro_barograph():
    """It has drawn the air of Gävle once a week since 1951. The sheet is changed on Mondays, so the line has come to Wednesday."""
    m = kit.Model("BaroBarograph")
    b = m.root
    b.box((0.300, 0.150, 0.022), (0, 0, 0.011), "Mahogany", bevel=0.006, segs=2)
    b.box((0.270, 0.122, 0.006), (0, 0, 0.025), "BrassOld", bevel=0.001)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((0.0060, 0.0060, 0.128), (sx * 0.136, sy * 0.062, 0.086), "Brass", bevel=0.0008)
        b.box((0.0050, 0.124, 0.0050), (sx * 0.136, 0, 0.1515), "Brass", bevel=0.0008)
    for sy in (-1, 1):
        b.box((0.272, 0.0050, 0.0050), (0, sy * 0.062, 0.1515), "Brass", bevel=0.0008)
    # The drum turns once in seven days. The paper goes round it.
    b.cyl(0.0400, 0.092, (0.072, 0.004, 0.030), "Paper", segs=28, bevel=0.0)
    b.cyl(0.0416, 0.0040, (0.072, 0.004, 0.028), "Brass", segs=28, bevel=0.0008)
    b.cyl(0.0190, 0.0060, (0.072, 0.004, 0.122), "Brass", segs=20, bevel=0.0010)
    for k in range(5):
        b.cyl(0.0402, 0.0005, (0.072, 0.004, 0.044 + 0.015 * k), "CalRed", segs=28)
    line = [(math.radians(-90 + t), 0.0405, 0.073 + 0.009 * math.sin(t / 26.0) + 0.004 * math.sin(t / 9.0)) for t in range(-88, 4, 8)]
    b.tube([(0.072 + rr * math.cos(a), 0.004 + rr * math.sin(a), z) for a, rr, z in line], 0.0006, "SmokeInk", segs=4, step=0.01)
    # A pile of boxes without air in them, that rises and sinks, and the arm that is moved by it.
    for k in range(6):
        b.lathe([(0, 0), (0.0200, 0.001), (0.0220, 0.0035), (0.0200, 0.006), (0, 0.007)], "BrassOld", loc=(-0.088, 0.010, 0.030 + 0.0085 * k), segs=20)
    b.box((0.0040, 0.0040, 0.040), (-0.088, 0.010, 0.100), "Steel", bevel=0.0005)
    b.tube([(-0.088, 0.010, 0.118), (-0.060, -0.020, 0.100), (0.071, -0.0385, 0.0745)], 0.0011, "Steel", segs=6, step=0.03)
    glass = m.part("Glass", weighted=False)
    glass.box((0.268, 0.0015, 0.122), (0, -0.0625, 0.088), "BaroPane", bevel=0.0)
    glass.box((0.268, 0.120, 0.0015), (0, 0, 0.1530), "BaroPane", bevel=0.0)
    save(m, "baro_barograph")


def _belly(z):
    """As in make_baro_clocks.py: the foot of the tall clock looks out under its cloth."""
    return 0.195 if z <= 0.10 else (0.180 if z < 0.12 else 0.158 + 0.022 * max(0.0, (0.30 - z) / 0.18))


def baro_tall_cloth():
    """The tall clock where it has stood since the computer came: a bed sheet over it, a string round its neck, and two feet on a mat."""
    m = kit.Model("BaroTallCloth")
    b = m.root
    b.box((0.460, 0.300, 0.010), (0, -0.115, 0.005), "CardDark", rot=(0, 0, 2), bevel=0.0)
    zs = [0.10, 0.115, 0.16, 0.22, 0.30, 0.40, 0.50]
    right = [(_belly(z), z) for z in zs]
    extrude(b, right + [(-x, z) for x, z in reversed(right)], -0.205, 0.0, "MoraPaint", loc=(0, 0, 0.010))
    b.box((0.410, 0.232, 0.100), (0, -0.110, 0.060), "MoraDark", bevel=0.006, segs=2)
    b.box((0.396, 0.222, 0.016), (0, -0.109, 0.118), "MoraPaint", bevel=0.004)
    # What one sees of the shape: a round head, a neck where the string is, and a belly.
    cy = -0.108
    cloth(b, [(2.150, 0.030, 0.020, 0, cy, 0.001), (2.120, 0.075, 0.055, 0, cy, 0.002), (2.060, 0.140, 0.108, 0, cy, 0.004), (1.980, 0.192, 0.128, 0, cy, 0.005), (1.870, 0.216, 0.134, 0, cy, 0.007), (1.760, 0.200, 0.130, 0, cy, 0.010),
              (1.660, 0.150, 0.116, 0, cy, 0.012), (1.585, 0.118, 0.104, 0, cy, 0.010), (1.520, 0.140, 0.112, 0, cy, 0.013), (1.380, 0.172, 0.124, 0, cy, 0.016), (1.180, 0.202, 0.132, 0.002, cy, 0.018), (0.960, 0.222, 0.138, 0.004, cy, 0.022),
              (0.720, 0.226, 0.142, 0.004, cy - 0.002, 0.027), (0.500, 0.234, 0.146, 0.002, cy - 0.004, 0.032), (0.345, 0.240, 0.150, 0, cy - 0.006, 0.036)], "Sheet", 9, 17, segs=64, close=1.0)
    ring = [(0.124 * math.cos(math.tau * i / 26), cy + 0.110 * math.sin(math.tau * i / 26), 1.585 + 0.004 * math.sin(i * 1.7)) for i in range(27)]
    b.tube(ring, 0.0030, "String", segs=6, step=0.03)
    b.tube([(0.010, cy - 0.111, 1.585), (0.040, cy - 0.124, 1.600), (0.050, cy - 0.128, 1.575), (0.008, cy - 0.114, 1.583), (-0.006, cy - 0.126, 1.520), (0.002, cy - 0.134, 1.450)], 0.0026, "String", segs=6, step=0.02)
    # A label on the string, so that nobody sells it.
    b.box((0.078, 0.0010, 0.046), (0.002, cy - 0.140, 1.420), "Label", rot=(-4, 6, 0), bevel=0.0)
    write(b, "EJ TILL SALU", 0.0088, (0.002, cy - 0.1412, 1.416), "PenBlue", rot=(-4, 6, 0), wide=0.15)
    save(m, "baro_tall_cloth")


bk.run([baro_cupboard, baro_cups, baro_stool, baro_radiator, baro_calendar, baro_coat, baro_keys, baro_barograph, baro_tall_cloth])
