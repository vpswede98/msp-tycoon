"""Sippbacken: what hangs on the walls of the hall, the stair hall, the kitchen and the day room, and the basket of slippers.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_walls.py

The front faces -Y and the back is at y = 0. Markers: sipp_evacuation (Head, Here, Out), sipp_aerial (Caption), sipp_calendar (Head, Day, Number,
Month, Name), sipp_bonad (Text). The drawing on sipp_evacuation is made from the numbers of tools/godot/build_sippbacken.gd.
"""
import math
import os
import random
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, oval_face, save  # noqa: E402
import kit  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "PaintSkyHigh": ("#8C8492", 0.0, 0.55, 0.0, 1.0), "PaintSkyMid": ("#C48E63", 0.0, 0.55, 0.0, 1.0), "PaintSkyLow": ("#DDB06C", 0.0, 0.55, 0.0, 1.0),
    "PaintSun": ("#EBCB86", 0.0, 0.5, 0.0, 1.0), "PaintWoodFar": ("#6A626B", 0.0, 0.55, 0.0, 1.0), "PaintWood": ("#30352B", 0.0, 0.5, 0.0, 1.0),
    "PaintLake": ("#A97F60", 0.0, 0.42, 0.0, 1.0), "PaintLakeLit": ("#D8AE72", 0.0, 0.42, 0.0, 1.0), "PaintMoss": ("#4B4A2D", 0.0, 0.5, 0.0, 1.0),
    "PaintElk": ("#2F221A", 0.0, 0.45, 0.0, 1.0), "PaintElkLit": ("#6B4830", 0.0, 0.45, 0.0, 1.0), "PaintAntler": ("#8E7452", 0.0, 0.5, 0.0, 1.0),
    "FrameGilt": ("#927443", 0.35, 0.45, 0.0, 1.0), "FrameGiltDark": ("#634A28", 0.2, 0.5, 0.0, 1.0),
    "AirGrass": ("#8B9763", 0.0, 0.3, 0.0, 1.0), "AirField": ("#B7A66C", 0.0, 0.3, 0.0, 1.0), "AirFieldB": ("#9C9A5C", 0.0, 0.3, 0.0, 1.0), "AirRoof": ("#80695E", 0.0, 0.3, 0.0, 1.0),
    "AirRoofLit": ("#9B8475", 0.0, 0.3, 0.0, 1.0), "AirBrick": ("#A8644C", 0.0, 0.3, 0.0, 1.0), "AirBrickDark": ("#7B4A3B", 0.0, 0.3, 0.0, 1.0), "AirRoad": ("#C0B7A4", 0.0, 0.3, 0.0, 1.0),
    "AirTree": ("#566943", 0.0, 0.3, 0.0, 1.0), "AirTreeLit": ("#75885A", 0.0, 0.3, 0.0, 1.0), "AirWhite": ("#DDD6C4", 0.0, 0.3, 0.0, 1.0),
    "PlanLine": ("#2F3436", 0.0, 0.6, 0.0, 1.0), "PlanFloor": ("#E9EBE4", 0.0, 0.6, 0.0, 1.0), "PlanGreen": ("#23805A", 0.0, 0.6, 0.0, 1.0), "PlanRed": ("#C1372C", 0.0, 0.6, 0.0, 1.0),
    "CardCream": ("#E8E3D2", 0.0, 0.7, 0.0, 1.0), "CardBlue": ("#43617F", 0.0, 0.7, 0.0, 1.0),
    "FeltGreyS": ("#74736E", 0.0, 0.97, 0.0, 1.0), "FeltRedS": ("#7C3631", 0.0, 0.97, 0.0, 1.0), "FeltBlueS": ("#3F5470", 0.0, 0.97, 0.0, 1.0), "FeltSole": ("#3A332D", 0.0, 0.9, 0.0, 1.0),
    "WickerS": ("#A47B48", 0.0, 0.7, 0.0, 1.0), "WickerDarkS": ("#6D4D2B", 0.0, 0.8, 0.0, 1.0), "LinenS": ("#D3C8AC", 0.0, 0.97, 0.0, 1.0), "StitchRed": ("#96342B", 0.0, 0.95, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


def frame(b, w, h, wide, deep, mat, inner=None):
    """Four mitred lengths round a picture of w x h, whose face lies at y = -deep * 0.6."""
    for s in (-1, 1):
        b.box((w + 2 * wide, deep, wide), (0, -deep / 2, s * (h + wide) / 2), mat, bevel=wide * 0.16, segs=2)
        b.box((wide, deep, h), (s * (w + wide) / 2, -deep / 2, 0), mat, bevel=wide * 0.16, segs=2)
        if inner:
            b.box((w + 0.004, deep * 1.06, wide * 0.22), (0, -deep * 0.53, s * (h / 2 + wide * 0.16)), inner, bevel=0.0)
            b.box((wide * 0.22, deep * 1.06, h), (s * (w / 2 + wide * 0.16), -deep * 0.53, 0), inner, bevel=0.0)


class Flat:
    """Flat shapes painted on each other: each is a hair further out than the one before."""

    def __init__(self, part, y, step=0.00016):
        self.part, self.y, self.step = part, y, step

    def __call__(self, points, mat):
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
        self.part.poly([(x, self.y, z) for x, z in (points if area > 0 else points[::-1])], mat)
        self.y -= self.step

    def oval(self, x, z, rx, rz, mat, n=12, turn=0.0):
        oval_face(self.part, x, z, rx, rz, self.y, mat, n, turn)
        self.y -= self.step

    def rect(self, x0, z0, x1, z1, mat):
        self([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], mat)


@model
def sipp_elk():
    """An elk by a lake at sunset, as in every second Swedish home, and in its best frame. Somebody's son left it here with the furniture."""
    m = kit.Model("SippElk")
    b = m.root
    w, h = 0.860, 0.560
    frame(b, w, h, 0.052, 0.034, "FrameGilt", "FrameGiltDark")
    b.box((w, 0.006, h), (0, -0.012, 0), "FrameGiltDark", bevel=0.0)
    art = m.part("Paint", weighted=False)
    p = Flat(art, -0.0156)
    X, Z = w / 2, h / 2
    p.rect(-X, -Z, X, Z, "PaintSkyHigh")
    p([(-X, -0.02), (X, -0.02), (X, 0.150), (0.10, 0.130), (-0.12, 0.165), (-X, 0.120)], "PaintSkyMid")
    p([(-X, -0.02), (X, -0.02), (X, 0.074), (0.16, 0.086), (-0.20, 0.070), (-X, 0.082)], "PaintSkyLow")
    for x0, x1, z in ((-0.30, -0.06, 0.196), (0.02, 0.34, 0.214), (0.16, 0.40, 0.160)):
        p([(x0, z), ((x0 + x1) / 2, z - 0.010), (x1, z + 0.004), ((x0 + x1) / 2 + 0.03, z + 0.012)], "PaintSkyMid")
    p.oval(-0.176, 0.040, 0.038, 0.038, "PaintSun", 20)
    p([(-X, 0.0), (X, 0.0), (X, 0.060), (0.30, 0.082), (0.18, 0.050), (0.02, 0.040), (-0.10, 0.022), (-0.24, 0.026), (-0.33, 0.058), (-X, 0.066)], "PaintWoodFar")
    p.rect(-X, -Z, X, 0.004, "PaintLake")
    rng = random.Random(4)
    for i in range(9):
        z = -0.012 - 0.022 * i
        half = 0.030 + 0.007 * i
        p([(-0.176 - half * rng.uniform(0.6, 1.2), z), (-0.176, z - 0.004), (-0.176 + half * rng.uniform(0.6, 1.2), z + 0.001), (-0.170, z + 0.005)], "PaintLakeLit")
    # spruces on both sides, one row deep, each with its own width
    for x, z, high, wide in ((-0.415, -0.10, 0.30, 0.055), (-0.372, -0.11, 0.24, 0.046), (-0.335, -0.115, 0.17, 0.038), (0.405, -0.08, 0.35, 0.062), (0.356, -0.09, 0.27, 0.052), (0.318, -0.10, 0.19, 0.040)):
        for k in range(4):
            y0 = z + high * (0.10 + 0.21 * k)
            half = min(wide * (1.0 - 0.20 * k), X - abs(x))
            p([(x - half, y0), (x, y0 - 0.010), (x + half, y0 + 0.003), (x + 0.002, y0 + high * 0.34)], "PaintWood")
    p([(-X, -Z), (X, -Z), (X, -0.100), (0.32, -0.112), (0.14, -0.150), (-0.02, -0.164), (-0.20, -0.180), (-0.34, -0.128), (-X, -0.108)], "PaintMoss")
    o = lambda pts: [(x * 1.12 + 0.050, z * 1.12 - 0.020) for x, z in pts]  # noqa: E731
    for x, lean, mat in ((-0.128, 0.012, "PaintElkLit"), (0.062, -0.006, "PaintElkLit"), (-0.105, -0.010, "PaintElk"), (0.040, 0.010, "PaintElk")):
        p(o([(x - 0.013, 0.000), (x + 0.013, 0.000), (x + 0.007 + lean, -0.070), (x + 0.008 + lean * 0.4, -0.152), (x - 0.004 + lean * 0.4, -0.152), (x - 0.005 + lean, -0.070)]), "PaintElk" if mat == "PaintElk" else "PaintWood")
    p(o([(-0.160, -0.010), (-0.172, 0.050), (-0.140, 0.094), (-0.050, 0.098), (0.020, 0.128), (0.070, 0.118), (0.102, 0.070), (0.092, 0.004), (0.040, -0.030), (-0.100, -0.026)]), "PaintElk")
    p(o([(-0.140, 0.092), (-0.050, 0.096), (0.020, 0.126), (0.050, 0.120), (0.010, 0.100), (-0.060, 0.078), (-0.130, 0.076)]), "PaintElkLit")
    p(o([(0.040, 0.118), (0.092, 0.166), (0.128, 0.176), (0.196, 0.136), (0.206, 0.116), (0.188, 0.104), (0.150, 0.116), (0.128, 0.098), (0.094, 0.040)]), "PaintElk")
    p(o([(0.112, 0.102), (0.108, 0.066), (0.120, 0.056), (0.130, 0.100)]), "PaintElk")
    p(o([(0.104, 0.170), (0.088, 0.192), (0.100, 0.196), (0.118, 0.176)]), "PaintElkLit")
    p(o([(0.108, 0.172), (0.072, 0.206), (0.020, 0.222), (0.014, 0.248), (0.044, 0.238), (0.052, 0.266), (0.076, 0.240), (0.094, 0.268), (0.108, 0.236), (0.120, 0.176)]), "PaintAntler")
    p(o([(0.120, 0.174), (0.140, 0.206), (0.176, 0.216), (0.186, 0.240), (0.160, 0.234), (0.154, 0.258), (0.138, 0.232), (0.124, 0.250), (0.118, 0.214)]), "PaintAntler")
    for i in range(16):       # reeds in front
        x = -0.40 + 0.052 * i + rng.uniform(-0.015, 0.015)
        z = -0.265 + rng.uniform(0, 0.02)
        p([(x, z), (x + 0.004, z), (x + rng.uniform(-0.012, 0.018), z + rng.uniform(0.05, 0.10))], "PaintWood" if i % 3 else "PaintSkyLow")
    save(m, "sipp_elk")


@model
def sipp_aerial():
    """The house from the air, in the colours of 1974. A man went from door to door with these. Everybody who comes looks for their own window."""
    m = kit.Model("SippAerial")
    b = m.root
    w, h = 0.600, 0.440
    frame(b, w, h, 0.014, 0.020, "ShopTeak")
    b.box((w, 0.006, h), (0, -0.008, 0), "AirWhite", bevel=0.0)
    art = m.part("Photo", weighted=False)
    p = Flat(art, -0.0116)
    X, Z0, Z1 = 0.272, -0.160, 0.192
    p.rect(-X, Z0, X, Z1, "AirGrass")
    p([(-X, 0.112), (-0.10, 0.128), (-0.14, Z1), (-X, Z1)], "AirField")
    p([(-0.10, 0.128), (0.12, 0.146), (0.10, Z1), (-0.14, Z1)], "AirFieldB")
    p([(0.12, 0.146), (X, 0.136), (X, Z1), (0.10, Z1)], "AirField")
    for i in range(6):
        p([(-X + 0.022 * i, 0.116 + 0.001 * i), (-X + 0.022 * i + 0.004, 0.116 + 0.001 * i), (-X + 0.014 * i + 0.010, Z1), (-X + 0.014 * i + 0.008, Z1)], "AirFieldB")
    p([(-X, -0.118), (X, -0.052), (X, -0.080), (-X, -0.150)], "AirRoad")
    p([(-0.012, -0.108), (0.030, -0.100), (0.030, -0.034), (-0.004, -0.044)], "AirRoad")
    # the long wing with its nine windows, and the short one with the day room
    p([(-0.150, 0.010), (0.190, 0.078), (0.200, 0.060), (-0.130, -0.026)], "AirTree")                  # its shadow
    p([(-0.105, 0.002), (0.180, 0.066), (0.180, 0.098), (-0.105, 0.040)], "AirBrick")
    p([(-0.118, 0.040), (0.186, 0.100), (0.166, 0.128), (-0.134, 0.074)], "AirRoofLit")
    p([(-0.134, 0.074), (0.166, 0.128), (0.150, 0.142), (-0.146, 0.092)], "AirRoof")
    for i in range(9):
        x = -0.080 + 0.029 * i
        z = 0.022 + (x + 0.105) * 0.2246
        p([(x, z - 0.007), (x + 0.012, z - 0.0043), (x + 0.012, z + 0.0087), (x, z + 0.006)], "AirWhite")
    p([(-0.200, -0.052), (-0.060, -0.024), (-0.060, 0.008), (-0.200, -0.018)], "AirBrick")
    p([(-0.060, -0.024), (-0.018, 0.018), (-0.018, 0.046), (-0.060, 0.008)], "AirBrickDark")
    p([(-0.210, -0.018), (-0.054, 0.010), (-0.036, 0.036), (-0.190, 0.012)], "AirRoofLit")
    p([(-0.190, 0.012), (-0.036, 0.036), (-0.012, 0.050), (-0.168, 0.040)], "AirRoof")
    for x in (-0.180, -0.146, -0.108):
        z = -0.034 + (x + 0.200) * 0.193
        p([(x, z - 0.008), (x + 0.022, z - 0.0038), (x + 0.022, z + 0.0092), (x, z + 0.005)], "AirWhite")
    p([(0.040, 0.112), (0.056, 0.115), (0.056, 0.140), (0.040, 0.137)], "AirBrickDark")
    # trees they had just planted, and older ones
    rng = random.Random(8)
    for x, z, r in ((-0.236, 0.050, 0.030), (-0.250, 0.010, 0.024), (-0.222, 0.092, 0.022), (0.214, 0.110, 0.028), (0.244, 0.080, 0.032), (0.232, 0.030, 0.018), (0.120, 0.012, 0.010), (0.150, 0.016, 0.009), (0.090, 0.004, 0.010),
                    (-0.150, -0.096, 0.010), (-0.110, -0.088, 0.009), (-0.070, -0.082, 0.010), (0.080, -0.020, 0.011)):
        p.oval(x + r * 0.3, z - r * 0.5, r * 1.05, r * 0.7, "AirTree", 9, rng.uniform(0, 40))
        p.oval(x, z, r * 0.9, r * 0.95, "AirTreeLit" if r < 0.02 else "AirTree", 9, rng.uniform(0, 40))
        p.oval(x - r * 0.25, z + r * 0.3, r * 0.5, r * 0.45, "AirTreeLit", 7, rng.uniform(0, 40))
    for x, z, mat in ((0.052, -0.052, "PlanRed"), (0.080, -0.046, "AirWhite"), (-0.180, -0.128, "CardBlue")):       # two cars that are parked, and one that has slowed down
        p([(x, z), (x + 0.020, z + 0.004), (x + 0.020, z + 0.013), (x, z + 0.009)], mat)
        p([(x + 0.004, z + 0.007), (x + 0.016, z + 0.0095), (x + 0.015, z + 0.016), (x + 0.006, z + 0.014)], "PlanLine")
    p.rect(0.0100, -0.040, 0.0112, 0.030, "AirWhite")
    p([(0.0112, 0.020), (0.030, 0.024), (0.030, 0.034), (0.0112, 0.030)], "CardBlue")
    p([(0.0112, 0.0238), (0.030, 0.0278), (0.030, 0.0300), (0.0112, 0.0260)], "SippCrayonD")
    b.box((w, 0.0016, h), (0, -0.0150, 0), "PotGlass", bevel=0.0)
    m.marker("Caption", (0.0, -0.0162, -0.190))
    save(m, "sipp_aerial")


@model
def sipp_evacuation():
    """How to get out, drawn the way one stands before it: the front door is to the right. In a frame with four screws."""
    m = kit.Model("SippEvacuation")
    b = m.root
    b.box((0.440, 0.010, 0.317), (0, -0.005, 0), "SippTrim", bevel=0.003, segs=2)
    b.box((0.420, 0.0010, 0.297), (0, -0.0104, 0), "PaperGloss", bevel=0.0)
    k, cx, cz = 0.0168, -3.0, -0.6           # metres on the paper for a metre of floor; what is in the middle
    p = Flat(m.part("Drawing", weighted=False), -0.0112, 0.0001)

    def spot(x, z):
        return ((z - cx) * k, (x - cz) * k - 0.004)

    def room(x0, z0, x1, z1, mat="PlanFloor"):
        (a, c), (d, e) = spot(x0, z0), spot(x1, z1)
        p.rect(min(a, d), min(c, e), max(a, d), max(c, e), mat)

    def wall(x0, z0, x1, z1, t=0.0011, mat="PlanLine"):
        (a, c), (d, e) = spot(x0, z0), spot(x1, z1)
        p.rect(min(a, d) - t / 2, min(c, e) - t / 2, max(a, d) + t / 2, max(c, e) + t / 2, mat)
    room(-5.2, -14.0, 5.2, 0.0)
    room(-5.2, 0.0, 3.2, 3.1)
    room(-7.2, 3.05, 3.2, 8.1)
    room(3.2, 0.0, 6.0, 3.62)
    room(-1.1, 6.6, 3.2, 8.1, "PaperGloss")
    room(-1.1, -14.0, 1.1, 6.6, "AirWhite")
    room(-1.1, 2.1, 3.2, 6.6, "AirWhite")
    for x0, z0, x1, z1 in ((-5.2, -14, 5.2, -14), (-5.2, -14, -5.2, 0), (5.2, -14, 5.2, 0), (-7.2, 3.05, -7.2, 8.1), (-7.2, 8.1, -1.1, 8.1), (-7.2, 3.05, -1.1, 3.05), (-5.2, 0, -5.2, 3.05), (6.0, 0, 6.0, 3.62), (3.2, 3.62, 6.0, 3.62), (3.2, 3.62, 3.2, 6.6), (3.2, 0, 6.0, 0),
                           (-1.1, 6.6, -0.5, 6.6), (0.6, 6.6, 3.2, 6.6), (-1.1, 6.6, -1.1, 8.1)):
        wall(x0, z0, x1, z1, 0.0022)
    for i in range(1, 5):
        wall(-5.2, -14 + 2.8 * i, -1.1, -14 + 2.8 * i)
    for z in (-11.1, -8.2, -5.3, -2.35, -0.10):
        wall(1.1, z, 5.2 if z < -2.3 else 3.2, z)
    wall(3.2, -2.35, 3.2, 3.62)
    wall(1.1, 2.1, 3.2, 2.1)
    wall(-5.2, 0, -1.1, 0)
    # the walls along the corridor, open where the doors are
    west, east = [-0.9 - 2.8 * i for i in range(5)], [-4.52, -5.98, -10.36, -11.82, -1.36]
    for x, doors, end in ((-1.1, west + [1.42, 4.70], 6.6), (1.1, east, 2.1)):
        z = -14.0
        for d in sorted(doors):
            half = 0.75 if d == 4.70 else 0.45
            wall(x, z, x, d - half)
            z = d + half
        wall(x, z, x, end)

    def arrow(x0, z0, x1, z1):
        (a, c), (d, e) = spot(x0, z0), spot(x1, z1)
        long = math.hypot(d - a, e - c)
        u, v = (d - a) / long, (e - c) / long
        q = lambda s, t: (a + u * s - v * t, c + v * s + u * t)  # noqa: E731
        p([q(0, -0.0011), q(long - 0.007, -0.0011), q(long - 0.007, 0.0011), q(0, 0.0011)], "PlanGreen")
        p([q(long - 0.008, -0.0036), q(long, 0), q(long - 0.008, 0.0036)], "PlanGreen")
    arrow(0, -5.0, 0, 0.6)
    arrow(0, 1.2, 0, 6.3)
    arrow(0, -8.4, 0, -13.7)
    arrow(4.4, 2.6, 0.7, 2.9)
    arrow(-4.4, 5.6, -0.7, 4.7)
    for x, z in ((0.9, -3.3), (-0.9, 3.7)):       # where the extinguishers hang
        a, c = spot(x, z)
        p.rect(a - 0.0032, c - 0.0032, a + 0.0032, c + 0.0032, "PlanRed")
    a, c = spot(5.55, 2.1)
    p.oval(a, c, 0.0048, 0.0048, "PlanRed", 14)
    m.marker("Here", (a + 0.030, -0.0140, c))
    m.marker("Head", (0, -0.0140, 0.128))
    m.marker("Out", (0, -0.0140, -0.132))
    b.box((0.424, 0.0016, 0.301), (0, -0.0150, 0), "PotGlass", bevel=0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.cyl(0.0042, 0.003, (sx * 0.2145, -0.0110, sz * 0.153), "SippSteel", rot=(90, 0, 0), segs=12, bevel=0.0008)
    save(m, "sipp_evacuation")


@model
def sipp_calendar():
    """The board that says what day it is, so that nobody has to ask. Four cards in slots; somebody changes them before breakfast."""
    m = kit.Model("SippCalendar")
    b = m.root
    b.box((0.360, 0.016, 0.470), (0, -0.008, 0), "ShopTeak", bevel=0.005, segs=3)
    for z, h, mat, turn in ((0.105, 0.070, "CardCream", 0.0), (-0.012, 0.140, "CardCream", 0.7), (-0.128, 0.060, "CardCream", -0.5), (-0.196, 0.040, "CardCream", 0.0)):
        b.box((0.316, 0.0018, h), (0, -0.0172, z), mat, rot=(0, turn, 0), bevel=0.0005)
        for s in (-1, 1):
            b.box((0.014, 0.008, h + 0.006), (s * 0.160, -0.0180, z), "ShopTeak", bevel=0.002)
        b.box((0.330, 0.010, 0.008), (0, -0.0190, z - h / 2 - 0.003), "ShopTeak", bevel=0.002)
    b.cyl(0.004, 0.006, (0, -0.018, 0.222), "BrassPin", rot=(90, 0, 0), segs=14, bevel=0.001)
    for name, z in (("Head", 0.180), ("Day", 0.105), ("Number", -0.012), ("Month", -0.128), ("Name", -0.196)):
        m.marker(name, (0, -0.0186, z))
    save(m, "sipp_calendar")


@model
def sipp_bonad():
    """A cloth somebody sewed, with a stove on it and the words every kitchen had. On a rod, a little tighter at one end."""
    m = kit.Model("SippBonad")
    b = m.root
    b.tube([(-0.350, -0.016, 0.190), (0.350, -0.016, 0.190)], 0.0055, "ShopTeak", segs=10)
    for s in (-1, 1):
        b.cyl(0.0095, 0.012, (s * 0.352, -0.016, 0.190), "ShopTeak", rot=(0, 90, 0), segs=12, bevel=0.003)
        b.cyl(0.0022, 0.020, (s * 0.300, -0.010, 0.197), "SippSteel", rot=(90, 0, 0), segs=8, bevel=0.0)
    c = m.part("Cloth", weighted=False)
    kit.sheet(c, 0.640, 0.370, lambda u, v: 0.010 + 0.0016 * math.sin(u * 17.0) * (1 - v) + 0.0010 * math.sin(u * 7.0), "LinenS", nx=24, ny=4)
    p = Flat(c, -0.0150, 0.00008)
    for z in (-0.164, 0.158):
        for i in range(26):
            x = -0.300 + i * 0.024
            p([(x - 0.007, z), (x, z - 0.006), (x + 0.007, z), (x, z + 0.006)], "StitchRed")
    # the stove, in cross stitches of 5 mm, as far as she could be bothered: 13 across
    rows = ("...##........", "...##........", "...##........", "...##........", ".##########..", ".#........#..", ".#..####..#..", ".#..#++#..#..", ".#..####..#..", ".#........#..", ".##########..", ".#........#..", ".#........#..")
    for j, row in enumerate(rows):
        for i, sign in enumerate(row):
            if sign != ".":
                x, z = -0.030 + (i - 6) * 0.0075, 0.108 - j * 0.0075
                p.rect(x, z, x + 0.0064, z + 0.0064, "StitchRed" if sign == "#" else "SippCrayonD")
    for s in (-1, 1):       # and a flower on each side, not the same
        x = s * 0.170
        for i, (dx, dz) in enumerate(((0, 0.022), (0.016, 0.012), (-0.016, 0.012), (0.010, -0.006), (-0.010, -0.006))):
            p.rect(x + dx - 0.006, 0.062 + dz - 0.006, x + dx + 0.006, 0.062 + dz + 0.006, "CardBlue" if s < 0 else "StitchRed")
        p.rect(x - 0.004, 0.062, x + 0.004, 0.072, "SippCrayonD")
        p.rect(x - 0.0015, 0.006, x + 0.0015, 0.052, "AirTree")
        p([(x, 0.020), (x + s * 0.020, 0.034), (x + s * 0.004, 0.036)], "AirTree")
    m.marker("Text", (0, -0.0170, -0.075))
    save(m, "sipp_bonad")


def slipper(b, at, rot, mat, length=0.262):
    keep = b.xform.copy()
    b.xform = keep @ Matrix.Translation(at) @ kit._matrix((0, 0, 0), rot)
    k = length / 0.262
    b.lathe([(0, 0), (0.129, 0), (0.131, 0.008), (0.128, 0.016), (0, 0.016)], "FeltSole", segs=18, scale=(0.36 * k, k, 1.0))
    b.lathe([(0.124, 0.016), (0.121, 0.022), (0, 0.022)], mat, segs=18, scale=(0.36 * k, k, 1.0), side="up")
    b.lathe([(0.125, 0.012), (0.122, 0.034), (0.098, 0.052), (0.052, 0.061), (0, 0.063)], mat, loc=(0, -0.050 * k, 0), segs=16, scale=(0.385 * k, 0.62 * k, 1.0))
    b.box((0.070 * k, 0.0060, 0.026), (0, 0.021 * k, 0.036), "FeltSole", rot=(28, 0, 0), bevel=0.002)
    b.xform = keep


@model
def sipp_slippers():
    """A basket with slippers for whoever comes, and a pair that did not find its way back."""
    m = kit.Model("SippSlippers")
    b = m.root
    b.lathe([(0, 0.0), (0.170, 0.0), (0.186, 0.010), (0.206, 0.170), (0.214, 0.178), (0.206, 0.186), (0.196, 0.176), (0.176, 0.020), (0, 0.016)], "WickerS", segs=28, scale=(1.18, 0.82, 1.0))
    for k in range(5):
        z = 0.030 + 0.034 * k
        r = 0.1885 + 0.0205 * (z / 0.17)
        points = [(1.18 * r * math.cos(2 * math.pi * i / 28), 0.82 * r * math.sin(2 * math.pi * i / 28), z + (0.0022 if i % 2 else -0.0022)) for i in range(29)]
        b.tube(points, 0.0048, "WickerDarkS" if k in (1, 3) else "WickerS", segs=5, step=1.0)
    for at, rot, mat in (((-0.072, 0.004, 0.112), (26, 12, 8), "FeltGreyS"), ((0.010, -0.020, 0.100), (30, -8, -20), "FeltRedS"), ((0.066, 0.006, 0.112), (24, -14, 24), "FeltGreyS"), ((-0.020, 0.050, 0.140), (-12, 20, 96), "FeltBlueS"), ((0.060, -0.040, 0.150), (14, 12, 72), "FeltRedS")):
        slipper(b, at, rot, mat)
    slipper(b, (0.330, -0.070, 0.0), (0, 0, 24), "FeltBlueS", 0.284)
    slipper(b, (0.440, -0.020, 0.0), (0, 0, 9), "FeltBlueS", 0.284)
    save(m, "sipp_slippers")


if __name__ == "__main__":
    house.run(MAKERS)
