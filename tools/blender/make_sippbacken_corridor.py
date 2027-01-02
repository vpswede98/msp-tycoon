"""Sippbacken: the corridor. What hangs there, what is parked there, and what each of the nine has on the door.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_corridor.py

The front faces -Y. sipp_corridor_things is written in room coordinates, through at(x, y, z). What hangs on a door has its origin at the nail.
Markers: sipp_corridor_things (Caption_1971), sipp_floor_times (Text), sipp_wheelchair (Name), sipp_on_w3 (Text), sipp_on_e2 (Text, Button).
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, at, cloth, oval_face, paper_on, rod, rounded, save  # noqa: E402
import kit  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "HoseBlack": ("#1C1C1C", 0.0, 0.6, 0.0, 1.0),
    "PlasticFirPale": ("#4B6A3F", 0.0, 0.6, 0.0, 1.0),
    "BinderGreen": ("#3F5B48", 0.0, 0.5, 0.0, 1.0),
    "WheelGrey": ("#8D8F90", 0.0, 0.6, 0.0, 1.0),
    "ChairFrame": ("#3E4B63", 0.4, 0.4, 0.0, 1.0),
    "ChairCloth": ("#2B3140", 0.0, 0.85, 0.0, 1.0),
    "BagRed": ("#8D4038", 0.0, 0.9, 0.0, 1.0),
    "BagLinen": ("#CFCCBE", 0.0, 0.95, 0.0, 1.0),
    "PolishYellow": ("#B98F2C", 0.0, 0.5, 0.0, 1.0),
    "PolishGrey": ("#5B5F62", 0.2, 0.5, 0.0, 1.0),
    "WovenWarm": ("#8E4A2E", 0.0, 0.97, 0.0, 1.0),
    "WovenPale": ("#CDBF9C", 0.0, 0.97, 0.0, 1.0),
    "WovenBlue": ("#3E5570", 0.0, 0.97, 0.0, 1.0),
    "CardSea": ("#5E8FA8", 0.0, 0.35, 0.0, 1.0),
    "CardSand": ("#D2BE8E", 0.0, 0.35, 0.0, 1.0),
    "CardSunset": ("#C98A5A", 0.0, 0.35, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


@model
def sipp_corridor_things():
    """What hangs in the corridor, in room coordinates: the extinguisher, the sign for the way out, the alarm button, hand rub, two pictures."""
    m = kit.Model("SippCorridorThings")
    b = m.root

    def on(x, y, z, yaw):
        b.xform = Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    # The way out: green and lit, under the ceiling, seen from both ends.
    on(0.0, 2.40, -0.62, 0)
    for x in (-0.12, 0.12):
        b.cyl(0.004, 0.060, (x, 0, -0.060), "SippSteel", segs=8)
    b.box((0.330, 0.030, 0.160), (0, 0, -0.140), "SippTrim", bevel=0.003)
    for turn in (0, 180):
        on(0.0, 2.40, -0.62, turn)
        b.box((0.314, 0.0010, 0.144), (0, -0.0154, -0.140), "SippExit", bevel=0.0)
        y = -0.0166
        # A figure on its way through a door, and an arrow.
        b.box((0.066, 0.0002, 0.110), (0.105, y, -0.140), "SippExitWhite", bevel=0.0)
        oval_face(b, 0.000, -0.096, 0.0100, 0.0100, y, "SippExitWhite", 12)
        for a, c in (((-0.004, -0.112), (-0.016, -0.150)), ((-0.016, -0.150), (0.008, -0.172)), ((0.008, -0.172), (-0.004, -0.198)), ((-0.016, -0.150), (-0.040, -0.180)),
                     ((-0.004, -0.114), (0.026, -0.134)), ((-0.006, -0.116), (-0.034, -0.128))):
            d = (Vector(c) - Vector(a)).normalized() * 0.0062
            b.poly([(a[0] + d.y, y, a[1] - d.x), (c[0] + d.y, y, c[1] - d.x), (c[0] - d.y, y, c[1] + d.x), (a[0] - d.y, y, a[1] + d.x)], "SippExitWhite")
            b.poly([(a[0] - d.y, y, a[1] + d.x), (c[0] - d.y, y, c[1] + d.x), (c[0] + d.y, y, c[1] - d.x), (a[0] + d.y, y, a[1] - d.x)], "SippExitWhite")
        b.poly([(-0.135, y, -0.140), (-0.100, y, -0.168), (-0.100, y, -0.112)], "SippExitWhite")
        b.box((0.034, 0.0002, 0.020), (-0.084, y, -0.140), "SippExitWhite", bevel=0.0)
    # The extinguisher in its bracket, on the right between the lift room and the first door.
    on(1.10, 0.0, -2.62, -90)
    b.box((0.050, 0.010, 0.200), (0, -0.005, 0.78), "SippSteel", bevel=0.001)
    b.lathe([(0, 0), (0.066, 0), (0.074, 0.010), (0.074, 0.380), (0.058, 0.424), (0.026, 0.440), (0.022, 0.462), (0, 0.462)], "ExtinguisherRed", loc=(0, -0.090, 0.42), segs=22)
    b.box((0.022, 0.090, 0.012), (0, -0.108, 0.905), "BlackPlastic", rot=(12, 0, 0), bevel=0.002)
    b.box((0.020, 0.070, 0.008), (0, -0.108, 0.882), "BlackPlastic", bevel=0.002)
    b.tube([(0.024, -0.090, 0.872), (0.070, -0.096, 0.850), (0.092, -0.110, 0.720), (0.084, -0.112, 0.560), (0.076, -0.110, 0.500)], 0.0085, "HoseBlack", segs=8, step=0.03)
    b.paper(0.098, 0.150, (0, -0.1646, 0.60), "PaperGloss", bend=0.0746)
    b.box((0.150, 0.0015, 0.150), (0, -0.0008, 1.90), "ExtinguisherRed", bevel=0.0006)
    b.box((0.032, 0.0004, 0.072), (0.010, -0.0018, 1.888), "PaperGloss", bevel=0.0)
    b.box((0.012, 0.0004, 0.018), (0.010, -0.0018, 1.932), "PaperGloss", bevel=0.0)
    b.box((0.040, 0.0004, 0.007), (-0.006, -0.0018, 1.942), "PaperGloss", rot=(0, -14, 0), bevel=0.0)
    # The button behind glass, and the little box with something for the hands.
    on(-1.10, 1.30, -0.62, 90)
    b.box((0.090, 0.040, 0.090), (0, -0.020, 0), "ExtinguisherRed", bevel=0.004, segs=2)
    b.box((0.060, 0.0010, 0.060), (0, -0.0404, 0), "StickerWhite", bevel=0.0)
    b.lathe([(0.010, 0.0), (0.012, 0.0012), (0.010, 0.0012)], "PrintDark", loc=(0, -0.0410, 0), rot=(90, 0, 0), segs=14, side="up")
    on(-1.10, 1.14, 0.42, 90)
    b.box((0.105, 0.090, 0.215), (0, -0.045, 0.10), "SippTrim", bevel=0.010, segs=2)
    b.box((0.090, 0.040, 0.020), (0, -0.098, -0.002), "SippSteel", rot=(16, 0, 0), bevel=0.004)
    b.box((0.050, 0.0008, 0.120), (0, -0.0905, 0.115), "PotGlass", bevel=0.0)
    # Two pictures between the doors: a farm sewn in wool, and the opening of the house in 1971, which hangs lower, for those who sit.
    on(-1.10, 1.50, -5.72, 90)
    b.box((0.500, 0.020, 0.380), (0, -0.010, 0), "ShopTeak", bevel=0.004)
    b.box((0.460, 0.0010, 0.340), (0, -0.0206, 0), "WovenPale", bevel=0.0)
    b.box((0.460, 0.0010, 0.110), (0, -0.0210, -0.115), "CrochetCream", bevel=0.0)
    b.poly([(-0.230, -0.0214, -0.060), (0.230, -0.0214, -0.060), (0.230, -0.0214, 0.050), (0.120, -0.0214, 0.070), (-0.060, -0.0214, 0.030), (-0.230, -0.0214, 0.045)], "PlasticFirPale")
    b.box((0.130, 0.0010, 0.060), (-0.060, -0.0218, -0.040), "FaluRed", bevel=0.0)
    b.poly([(-0.135, -0.0224, -0.012), (0.015, -0.0224, -0.012), (-0.005, -0.0224, 0.026), (-0.115, -0.0224, 0.026)], "SippPhotoDark")
    b.box((0.060, 0.0010, 0.044), (0.090, -0.0218, -0.048), "FaluRed", bevel=0.0)
    for x in (-0.095, -0.060, -0.025, 0.090):
        b.box((0.014, 0.0010, 0.018), (x, -0.0224, -0.034), "CrochetCream", bevel=0.0)
    on(1.10, 1.34, -8.16, -90)
    b.box((0.420, 0.018, 0.320), (0, -0.009, 0), "BlackPlastic", bevel=0.003)
    b.box((0.396, 0.0008, 0.296), (0, -0.0184, 0), "PaperGloss", bevel=0.0)
    b.box((0.300, 0.0008, 0.200), (0, -0.0188, 0.022), "SippPhotoPale", bevel=0.0)
    b.box((0.300, 0.0008, 0.060), (0, -0.0192, -0.048), "SippPhotoMid", bevel=0.0)
    b.box((0.200, 0.0008, 0.070), (0.020, -0.0196, 0.014), "SippPhotoDark", bevel=0.0)
    for i in range(6):
        b.box((0.020, 0.0008, 0.018), (-0.060 + i * 0.032, -0.0200, 0.026), "SippPhotoPale", bevel=0.0)
    for i in range(9):
        b.box((0.009, 0.0008, 0.032), (-0.118 + i * 0.028, -0.0202, -0.040 + 0.003 * (i % 3)), "SippPhotoDark" if i % 2 else "PaperGloss", bevel=0.0)
    m.marker("Caption_1971", (0, -0.0196, -0.116), xform=b.xform)
    b.xform = HOME
    save(m, "sipp_corridor_things")


@model
def sipp_wheelchair():
    """A folding wheelchair, parked. It decides how low anything may hang: it is 0.64 wide, and its handles are at 0.93."""
    m = kit.Model("SippWheelchair")
    b = m.root
    f, r = "ChairFrame", 0.300
    c = m.part("Cloth", weighted=False)
    for s in (-1, 1):
        # The big wheel with its push rim, the small one in front.
        b.xform = Matrix.Translation((s * 0.275, 0.10, r)) @ Matrix.Rotation(math.radians(90), 4, "Y")
        b.lathe([(r - 0.020, -0.012), (r - 0.004, -0.013), (r, 0.0), (r - 0.004, 0.013), (r - 0.020, 0.012), (r - 0.020, -0.012)], "RubberBlack", segs=36)
        b.lathe([(r - 0.030, -0.009), (r - 0.020, -0.011), (r - 0.020, 0.011), (r - 0.030, 0.009), (r - 0.030, -0.009)], "SippSteel", segs=36)
        b.lathe([(0, -0.030), (0.026, -0.030), (0.026, 0.030), (0, 0.030)], "SippSteel", segs=14)
        off = 0.034 * s
        b.lathe([(r - 0.045, off - 0.008), (r - 0.037, off), (r - 0.045, off + 0.008), (r - 0.053, off), (r - 0.045, off - 0.008)], "SippSteel", segs=36)
        for i in range(14):
            a = 2 * math.pi * i / 14
            b.box((r - 0.040, 0.0022, 0.0022), (math.cos(a) * (r / 2 + 0.002), math.sin(a) * (r / 2 + 0.002), 0.010 * (1 if i % 2 else -1)), "SippSteel", rot=(0, 0, math.degrees(a)), bevel=0.0)
        b.xform = Matrix.Translation((s * 0.235, -0.31, 0.090)) @ Matrix.Rotation(math.radians(90), 4, "Y")
        b.lathe([(0, -0.013), (0.060, -0.013), (0.088, -0.015), (0.090, 0.0), (0.088, 0.015), (0.060, 0.013), (0, 0.013)], "WheelGrey", segs=20)
        b.xform = HOME
        x = s * 0.222
        rod(b, [(x, 0.235, 0.13), (x, 0.235, 0.905), (x, 0.330, 0.930)], 0.0115, f, bend=0.05)
        b.cyl(0.0165, 0.110, (x, 0.265, 0.915), "RubberBlack", rot=(-75, 0, 0), segs=12, bevel=0.003)
        rod(b, [(x, 0.235, 0.700), (x, -0.200, 0.700), (x, -0.200, 0.480), (x, -0.330, 0.460), (x, -0.440, 0.160)], 0.0115, f, bend=0.05)
        b.box((0.040, 0.300, 0.026), (x, 0.010, 0.722), "RubberBlack", bevel=0.008, segs=2)
        for z in (0.480, 0.190):
            rod(b, [(x, 0.235, z), (x, -0.300, z)], 0.0115, f)
        b.cyl(0.0115, 0.300, (s * 0.235, -0.300, 0.185), f, segs=10)
        b.box((0.150, 0.130, 0.010), (s * 0.118, -0.475, 0.128), "RubberBlack", rot=(10, 0, 0), bevel=0.003)
        rod(b, [(s * 0.222, 0.10, 0.485), (-s * 0.222, 0.06, 0.190)], 0.0095, "SippSteel")
    rounded(b, (0.430, 0.430, 0.052), (0, 0.010, 0.505), "ChairCloth", r=0.022, sag=0.014)
    cloth(c, -0.215, 0.215, 0.540, 0.880, 0.236, "ChairCloth", 1, 0.008, 2, cols=8)
    # A blanket over one arm, and the home's name on a label behind.
    cloth(c, 0.246, 0.262, 0.470, 0.742, -0.110, "SippWine", 1, 0.004, 7)
    rounded(b, (0.100, 0.200, 0.024), (0.216, -0.010, 0.748), "SippWine", r=0.010)
    b.box((0.012, 0.196, 0.210), (0.262, -0.010, 0.640), "SippWine", rot=(0, 2, 0), bevel=0.004)
    b.box((0.130, 0.0010, 0.026), (0.0, 0.2478, 0.800), "StickerWhite", bevel=0.0)
    m.marker("Name", (0.0, 0.2488, 0.800), rot=(0, 0, 180))
    save(m, "sipp_wheelchair")


@model
def sipp_linen_cart():
    """Clean things on the shelves, the other things in the two bags."""
    m = kit.Model("SippLinenCart")
    b = m.root
    w, d, h = 0.92, 0.44, 1.02
    posts = (-w / 2 + 0.02, 0.06, w / 2 - 0.02)
    for x in posts:
        for y in (-d / 2 + 0.02, d / 2 - 0.02):
            b.cyl(0.0110, h - 0.12, (x, y, 0.12), "SippSteel", segs=10)
            if x != 0.06:
                b.cyl(0.045, 0.022, (x - 0.011, y, 0.045), "RubberBlack", rot=(0, 90, 0), segs=16, bevel=0.004)
                b.box((0.034, 0.030, 0.060), (x, y, 0.095), "SippSteel", bevel=0.003)
        for z in (0.13, h):
            rod(b, [(x, -d / 2 + 0.02, z), (x, d / 2 - 0.02, z)], 0.0110, "SippSteel")
    for y in (-d / 2 + 0.02, d / 2 - 0.02):
        for z in (0.13, h):
            rod(b, [(-w / 2 + 0.02, y, z), (w / 2 - 0.02, y, z)], 0.0110, "SippSteel")
    mid, sw = -0.20, 0.48
    rng = random.Random(6)
    for z in (0.150, 0.470, 0.790):
        b.box((sw, d - 0.05, 0.014), (mid, 0, z), "SippTrim", bevel=0.002)
        x = mid - sw / 2 + 0.085
        for k in range(3):
            for i in range(rng.randint(4, 8) if z < 0.7 else rng.randint(2, 5)):
                b.box((0.142 + rng.uniform(-0.006, 0.006), 0.300 + rng.uniform(-0.01, 0.01), 0.030), (x + rng.uniform(-0.004, 0.004), rng.uniform(-0.01, 0.01), z + 0.022 + i * 0.0285),
                      ("SippSheet", "SippTowelBlue", "SippTowelYellow")[(k + (i > 5)) % 3], rot=(0, 0, rng.uniform(-2, 2)), bevel=0.012, segs=2)
            x += 0.155
    # The two bags on their hoops, one full.
    for x, mat in ((0.165, "BagRed"), (0.335, "BagLinen")):
        rounded(b, (0.160, d - 0.07, 0.72), (x, 0, 0.60), mat, r=0.060, steps=3)
        b.box((0.170, d - 0.06, 0.020), (x, 0, 0.965), mat, bevel=0.006)
    rounded(b, (0.150, 0.300, 0.110), (0.165, 0.0, 1.000), "SippSheet", rot=(4, 9, 6), r=0.05, crown=0.02)
    b.lathe([(0, 0), (0.034, 0), (0.034, 0.140), (0.014, 0.172), (0.014, 0.186), (0, 0.186)], "BottleWhite", loc=(mid - 0.16, -0.05, 0.798 + 0.145), segs=16)
    b.box((0.050, 0.024, 0.030), (mid - 0.16, -0.062, 1.143), "SippAnemone", bevel=0.005)
    save(m, "sipp_linen_cart")


@model
def sipp_end_chair():
    """An armchair for one, in the sun. Its owner has turned it from the garden toward the corridor, to see who comes."""
    m = kit.Model("SippEndChair")
    b = m.root
    wood = "SippBeechWorn"
    for s in (-1, 1):
        x = s * 0.265
        rod(b, [(x, -0.270, 0.0), (x, -0.250, 0.300), (x, -0.262, 0.585)], 0.0165, wood, bend=0.1)
        rod(b, [(x, 0.330, 0.0), (x, 0.265, 0.320), (x, 0.330, 0.900)], 0.0165, wood, bend=0.1)
        b.box((0.058, 0.560, 0.026), (x, 0.010, 0.598), wood, rot=(-2, 0, 0), bevel=0.011, segs=2)
        b.box((0.024, 0.560, 0.055), (x, 0.0, 0.330), wood, rot=(3, 0, 0), bevel=0.004)
    for y, z in ((-0.250, 0.325), (0.262, 0.300)):
        b.box((0.520, 0.024, 0.055), (0, y, z), wood, bevel=0.004)
    rounded(b, (0.500, 0.540, 0.115), (0, -0.005, 0.400), "SippWine", rot=(3, 0, 0), r=0.045, crown=0.012, sag=0.030)
    rounded(b, (0.500, 0.105, 0.560), (0, 0.262, 0.680), "SippWine", rot=(-11, 0, 0), r=0.045)
    # A crocheted square where the head is, and a cushion somebody has sewn.
    b.box((0.320, 0.012, 0.200), (0, 0.243, 0.868), "CrochetCream", rot=(-11, 0, 0), bevel=0.003)
    rounded(b, (0.360, 0.110, 0.280), (0.015, 0.150, 0.590), "WovenBlue", rot=(-20, 4, 0), r=0.05)
    save(m, "sipp_end_chair")


def geranium(b, x, y, z, seed, big=1.0, flowers=(1, 4)):
    """A geranium in its pot, on (x, y, z). It leans the way its light comes from, -Y."""
    b.lathe([(0, 0), (0.046, 0), (0.064, 0.095), (0.068, 0.096), (0.068, 0.112), (0.060, 0.112), (0.056, 0.098), (0, 0.096)], "PotTerra", loc=(x, y, z), segs=20)
    rng = random.Random(seed)
    top = z + 0.095
    for i in range(6):
        a, lean = 2 * math.pi * i / 6 + rng.uniform(-0.3, 0.3), rng.uniform(0.04, 0.12) * big
        high = rng.uniform(0.10, 0.22) * big
        dx, dy = lean * math.cos(a), lean * math.sin(a) - 0.02
        tip = (x + dx, y + dy, top + high)
        b.tube([(x, y, top), (x + dx * 0.5, y + dy * 0.5, top + high * 0.6), tip], 0.0042, "LeafGreen", segs=6, step=0.04)
        for k in range(4):
            t, turn = 0.55 + 0.15 * k, a + rng.uniform(-1.6, 1.6)
            p = Vector((x + dx * t + 0.036 * math.cos(turn), y + dy * t + 0.036 * math.sin(turn), top + high * t))
            r = rng.uniform(0.024, 0.036)
            ring = [tuple(p + Vector((r * math.cos(q), r * math.sin(q), 0.006 * math.cos(3 * q) + 0.25 * r * math.cos(q - turn)))) for q in [2 * math.pi * j / 9 for j in range(9)]]
            b.poly(ring, "LeafGreen" if (i + k) % 3 else "LeafDark")
            b.poly(ring[::-1], "LeafDark")
        if i in flowers:
            for k in range(7):
                q = 2 * math.pi * k / 7
                b.lathe([(0, -0.004), (0.0085, 0), (0.005, 0.006), (0, 0.007)], "PetalRed", loc=(tip[0] + 0.013 * math.cos(q), tip[1] + 0.013 * math.sin(q), tip[2] + 0.012 + 0.004 * (k % 2)), segs=6)


@model
def sipp_end_table():
    """A small table with a geranium, a bird book and a pair of field glasses."""
    m = kit.Model("SippEndTable")
    b = m.root
    b.lathe([(0, 0.520), (0.215, 0.520), (0.222, 0.530), (0.222, 0.540), (0.215, 0.546), (0, 0.546)], "ShopTeak", segs=30)
    for i in range(3):
        a = math.radians(90 + 120 * i)
        rod(b, [(0.06 * math.cos(a), 0.06 * math.sin(a), 0.525), (0.19 * math.cos(a), 0.19 * math.sin(a), 0.0)], 0.012, "ShopTeak")
    b.cyl(0.128, 0.0016, (0.02, 0.05, 0.546), "CrochetCream", segs=20)
    geranium(b, 0.02, 0.05, 0.5476, 17)
    b.xform = Matrix.Translation((-0.105, -0.080, 0.547)) @ Matrix.Rotation(math.radians(24), 4, "Z")
    b.box((0.130, 0.190, 0.022), (0, 0, 0.011), "BinderGreen", bevel=0.002)
    b.box((0.022, 0.060, 0.0005), (0.020, -0.115, 0.013), "StickerWhite", bevel=0.0)
    b.xform = Matrix.Translation((0.100, -0.110, 0.547)) @ Matrix.Rotation(math.radians(-32), 4, "Z")
    for x in (-0.032, 0.032):
        b.lathe([(0, 0), (0.026, 0), (0.027, 0.004), (0.026, 0.050), (0.019, 0.066), (0.017, 0.105), (0.020, 0.107), (0.020, 0.120), (0, 0.120)], "BlackPlastic", loc=(x, -0.05, 0.027), rot=(-90, 0, 0), segs=16)
    b.box((0.034, 0.040, 0.016), (0, 0.020, 0.030), "BlackPlastic", bevel=0.004)
    b.xform = HOME
    save(m, "sipp_end_table")


@model
def sipp_floor_times():
    """The paper about the floor, in a plastic sleeve on the wall. Origin on the wall, in the middle."""
    m = kit.Model("SippFloorTimes")
    b = m.root
    keep = paper_on(b, 0.210, 0.297, 0, 0, 0, "CopyPaper", -1.0, 0.0)
    for x, z, t in ((-0.092, 0.146, 36), (0.095, 0.143, -40)):
        b.box((0.046, 0.0002, 0.017), (x, -0.0016, z), "ShopTape", rot=(0, t, 0), bevel=0.0)
    m.marker("Text", (0.0, -0.0020, 0.0), xform=b.xform)
    b.xform = keep
    save(m, "sipp_floor_times")


@model
def sipp_polisher():
    """The floor polisher, which has the corridor to itself between twelve and two."""
    m = kit.Model("SippPolisher")
    b = m.root
    b.cyl(0.195, 0.030, (0, 0, 0.004), "CrochetCream", segs=30)
    b.lathe([(0.214, 0.030), (0.220, 0.034), (0.220, 0.070), (0.200, 0.110), (0.120, 0.135), (0.110, 0.250), (0.090, 0.300), (0, 0.306)], "PolishYellow", segs=30)
    b.lathe([(0.221, 0.030), (0.224, 0.046), (0.221, 0.062)], "RubberBlack", segs=30)
    rod(b, [(0, 0.120, 0.105), (0, 0.200, 0.180), (0, 0.330, 1.060)], 0.0165, "PolishGrey", bend=0.05)
    b.box((0.400, 0.040, 0.040), (0, 0.335, 1.085), "PolishGrey", rot=(-10, 0, 0), bevel=0.010, segs=2)
    for x in (-0.22, 0.22):
        b.cyl(0.0165, 0.090, (x - 0.045, 0.335, 1.085), "RubberBlack", rot=(0, 90, 0), segs=12, bevel=0.003)
    for x in (-0.110, 0.110):
        b.cyl(0.040, 0.026, (x - 0.013, 0.232, 0.042), "RubberBlack", rot=(0, 90, 0), segs=16, bevel=0.004)
    b.box((0.180, 0.020, 0.024), (0, 0.232, 0.060), "PolishGrey", bevel=0.002)
    # Its flex over the handle, in loops of different size.
    for i in range(7):
        r = 0.105 + 0.004 * (i % 3)
        loop = [(r * 0.62 * math.sin(a), 0.300 + 0.007 * i + 0.055 * math.cos(a), 0.860 + r * 1.95 * math.cos(a)) for a in [2 * math.pi * k / 14 for k in range(15)]]
        b.tube(loop, 0.0042, "KopparboOrange", segs=6, step=0.05)
    save(m, "sipp_polisher")


# ------------------------------------------------------------------------ what each door has
def on_door(name, make):
    """Something on a door, hung from a nail at (0, 0). It faces -Y and its origin is on the door."""
    def build():
        m = kit.Model("SippDoorThing")
        make(m.root, m)
        save(m, name)
    MAKERS[name] = build


def _nail(b, z=0.0):
    b.cyl(0.0016, 0.012, (0, 0, z), "BrassPin", rot=(90, 0, 0), segs=8)
    b.cyl(0.0040, 0.0010, (0, -0.012, z), "BrassPin", rot=(90, 0, 0), segs=10)


def _wreath(b, m):
    _nail(b)
    rng = random.Random(5)
    b.lathe([(0.082, -0.010), (0.096, -0.012), (0.110, 0.0), (0.096, 0.012), (0.082, 0.010), (0.074, 0.0), (0.082, -0.010)], "SippLingonLeaf", loc=(0, -0.014, -0.100), rot=(90, 0, 0), segs=26)
    for i in range(130):
        a, r = rng.uniform(0, 2 * math.pi), rng.uniform(0.070, 0.118)
        x, z, y = r * math.cos(a), -0.100 + r * math.sin(a), -0.016 - rng.uniform(0.0, 0.014)
        q, s = a + rng.uniform(-1.2, 1.2), rng.uniform(0.010, 0.016)
        c, d = math.cos(q), math.sin(q)
        b.poly([(x, y, z), (x + s * c + s * 0.4 * d, y - 0.004, z + s * d - s * 0.4 * c), (x + 2 * s * c, y - 0.002, z + 2 * s * d), (x + s * c - s * 0.4 * d, y - 0.004, z + s * d + s * 0.4 * c)],
               "SippLingonLeaf" if i % 3 else "LeafGreen")
    for i in range(17):
        a, r = rng.uniform(0, 2 * math.pi), rng.uniform(0.078, 0.110)
        b.lathe([(0, -0.0058), (0.0050, -0.003), (0.0058, 0), (0.0050, 0.003), (0, 0.0058)], "SippLingon", loc=(r * math.cos(a), -0.032, -0.100 + r * math.sin(a)), segs=8)
    b.box((0.012, 0.0008, 0.050), (0, -0.0145, -0.018), "SippRibbon", bevel=0.0)
    for s in (-1, 1):
        b.box((0.011, 0.0008, 0.085), (s * 0.014, -0.034, -0.242), "SippRibbon", rot=(0, s * -9, 0), bevel=0.0)
        rounded(b, (0.040, 0.010, 0.022), (s * 0.022, -0.036, -0.196), "SippRibbon", rot=(0, s * 14, 0), r=0.004)


def _horse(b, m):
    """Nils and a horse called Brunte, with timber, about 1951."""
    _nail(b)
    b.box((0.236, 0.014, 0.178), (0, -0.008, -0.092), "SippPhotoDark", bevel=0.003)
    b.box((0.216, 0.0008, 0.158), (0, -0.0154, -0.092), "PaperGloss", bevel=0.0)
    y = -0.0160
    b.box((0.196, 0.0004, 0.138), (0, y, -0.092), "SippPhotoPale", bevel=0.0)
    b.box((0.196, 0.0004, 0.050), (0, y - 0.0003, -0.136), "PaperGloss", bevel=0.0)
    for i in range(14):
        x = -0.088 + i * 0.0135
        high = 0.030 + 0.014 * ((i * 5) % 4) / 3
        b.poly([(x - 0.009, y - 0.0006, -0.112), (x + 0.009, y - 0.0006, -0.112), (x, y - 0.0006, -0.112 + high)], "SippPhotoMid")
    dark = "SippPhotoDark"
    y -= 0.0010
    b.poly([(-0.020, y, -0.112), (0.036, y, -0.112), (0.044, y, -0.094), (0.040, y, -0.082), (-0.016, y, -0.084), (-0.026, y, -0.096)], dark)       # the body
    b.poly([(0.030, y, -0.094), (0.042, y, -0.096), (0.062, y, -0.066), (0.056, y, -0.058), (0.044, y, -0.066)], dark)                                 # the neck
    b.poly([(0.050, y, -0.066), (0.076, y, -0.082), (0.080, y, -0.074), (0.058, y, -0.058)], dark)                                                     # the head
    for x in (-0.018, -0.008, 0.026, 0.036):
        b.box((0.0056, 0.0003, 0.036), (x, y, -0.128), dark, bevel=0.0)
    for k in range(3):
        b.box((0.052, 0.0006, 0.008), (-0.058, y - 0.0002 * k, -0.138 + 0.009 * k), "SippPhotoMid", bevel=0.0)
    b.box((0.012, 0.0003, 0.040), (0.088, y, -0.118), dark, bevel=0.0)
    oval_face(b, 0.088, -0.092, 0.0050, 0.0062, y - 0.0002, "SippPhotoPale", 9)
    b.box((0.013, 0.0003, 0.004), (0.088, y - 0.0004, -0.0855), dark, bevel=0.0)


def _drawing(b, m):
    """A grandchild's: a house, a sun, somebody with very long arms, a cat bigger than the door. Two corners are held by plasters."""
    keep = paper_on(b, 0.210, 0.160, 0, -0.090, 0, "DrawingPaper", -3.0, 0.010)
    y = -0.0060
    b.box((0.200, 0.0003, 0.008), (0, y, -0.066), "SippCrayonC", rot=(0, 1.5, 0), bevel=0.0)
    for k in range(9):
        b.box((0.0030, 0.0003, 0.060), (-0.052 + 0.0072 * k, y, -0.034), "SippCrayonA", rot=(0, 4 - k, 0), bevel=0.0)
    b.poly([(-0.066, y - 0.0002, -0.004), (0.020, y - 0.0002, -0.002), (-0.020, y - 0.0002, 0.032)], "SippInk")
    b.poly([(-0.058, y - 0.0006, -0.001), (0.012, y - 0.0006, 0.001), (-0.020, y - 0.0006, 0.027)], "DrawingPaper")
    b.box((0.014, 0.0003, 0.030), (-0.022, y - 0.0006, -0.047), "SippCrayonB", bevel=0.0)
    oval_face(b, 0.070, 0.050, 0.015, 0.014, y, "SippCrayonD", 11)
    for k in range(9):
        a = 2 * math.pi * k / 9
        b.box((0.012, 0.0003, 0.0022), (0.070 + 0.025 * math.cos(a), y, 0.050 + 0.024 * math.sin(a)), "SippCrayonD", rot=(0, -math.degrees(a), 0), bevel=0.0)
    b.box((0.012, 0.0003, 0.030), (0.052, y - 0.0002, -0.034), "SippCrayonB", bevel=0.0)
    oval_face(b, 0.052, -0.010, 0.009, 0.009, y - 0.0002, "SippInk", 11)
    oval_face(b, 0.052, -0.010, 0.0074, 0.0074, y - 0.0007, "DrawingPaper", 11)
    for s in (-1, 1):
        b.box((0.040, 0.0003, 0.0022), (0.052 + s * 0.024, y - 0.0003, -0.020), "SippInk", rot=(0, -s * 16, 0), bevel=0.0)
        b.box((0.0024, 0.0003, 0.018), (0.052 + s * 0.004, y - 0.0003, -0.056), "SippInk", rot=(0, s * 7, 0), bevel=0.0)
    oval_face(b, 0.084, -0.050, 0.013, 0.010, y - 0.0006, "KopparboOrange", 10)
    oval_face(b, 0.071, -0.038, 0.008, 0.007, y - 0.0010, "KopparboOrange", 9)
    b.xform = keep
    m.marker("Text", (-0.045, y - 0.0012, -0.030), rot=(0, -4, 0))
    for x, z, t in ((-0.094, -0.016, 40), (0.094, -0.012, -38)):
        b.box((0.052, 0.0006, 0.018), (x, y, z), "BeechPale", rot=(0, t, 0), bevel=0.0002)
        b.box((0.016, 0.0003, 0.014), (x, y - 0.0006, z), "Plaster", rot=(0, t, 0), bevel=0.0)


def _heart(b, m):
    """Straw, plaited, with a ribbon washed pink."""
    _nail(b)
    for s in (-1, 1):
        points = [(0, -0.012, -0.170), (s * 0.040, -0.014, -0.128), (s * 0.068, -0.014, -0.082), (s * 0.058, -0.014, -0.046), (s * 0.028, -0.014, -0.040), (0, -0.012, -0.068)]
        for k in range(3):
            off = (k - 1) * 0.0055
            b.tube([(x + off * (1 if abs(x) > 0.01 else 0.4) * s, y - 0.003 * (k % 2), z + off * 0.5) for x, y, z in points], 0.0034, "SippStraw", segs=6, step=0.016)
        b.tube([(0, -0.013, -0.066), (s * 0.006, -0.012, -0.030), (0, -0.010, 0.0)], 0.0015, "TowelRose", segs=5, step=0.02)
        for k in range(5):
            b.tube([(0, -0.012, -0.166), (s * (0.004 + 0.005 * k), -0.013, -0.215 - 0.006 * (k % 2))], 0.0015, "SippStraw", segs=5, smooth=False)
        b.box((0.007, 0.0008, 0.050), (s * 0.010, -0.018, -0.190), "TowelRose", rot=(0, s * -12, 0), bevel=0.0)


def _house(b, m):
    """The house Elsa moved from. It is sold, but the photograph does not know."""
    _nail(b)
    b.box((0.200, 0.014, 0.150), (0, -0.008, -0.078), "BrassPin", bevel=0.003)
    y = -0.0156
    b.box((0.184, 0.0006, 0.134), (0, y, -0.078), "CardSea", bevel=0.0)
    b.box((0.184, 0.0006, 0.044), (0, y - 0.0003, -0.123), "LeafGreen", bevel=0.0)
    b.box((0.088, 0.0004, 0.044), (0.006, y - 0.0008, -0.088), "SippTowelYellow", bevel=0.0)
    b.poly([(-0.046, y - 0.0012, -0.066), (0.058, y - 0.0012, -0.066), (0.044, y - 0.0012, -0.040), (-0.032, y - 0.0012, -0.040)], "PotTerra")
    for x, w, z, high in ((-0.024, 0.013, -0.084, 0.016), (0.036, 0.013, -0.084, 0.016), (0.006, 0.012, -0.096, 0.028)):
        b.box((w, 0.0004, high), (x, y - 0.0012, z), "PaperGloss", bevel=0.0)
    oval_face(b, -0.066, -0.070, 0.017, 0.028, y - 0.0012, "LeafDark", 11)
    b.box((0.0030, 0.0004, 0.074), (0.074, y - 0.0010, -0.078), "PaperGloss", bevel=0.0)
    b.poly([(0.0760, y - 0.0012, -0.056), (0.0880, y - 0.0012, -0.057), (0.0880, y - 0.0012, -0.050), (0.0760, y - 0.0012, -0.046)], "SippCrayonB")


def _bell(b, m):
    """A real bell push, brass and bakelite, with its flex stapled as it was done in 1948. It works. He wired it himself."""
    b.lathe([(0, 0), (0.030, 0), (0.032, 0.003), (0.028, 0.009), (0.016, 0.012), (0.014, 0.010)], "BrassPin", loc=(0.0, 0, -0.050), rot=(90, 0, 0), segs=24, side="up")
    b.lathe([(0.0135, 0.008), (0.0130, 0.0145), (0.0080, 0.0165), (0, 0.0168)], "MugEnamel", loc=(0.0, 0, -0.050), rot=(90, 0, 0), segs=18, side="up")
    for s in (-1, 1):
        points = [(0.0012 * s, -0.004, -0.080), (0.0012 * s + 0.0008, -0.0022, -0.140), (0.0012 * s, -0.0022, -0.240), (0.010 + 0.0012 * s, -0.0022, -0.262 + 0.0024 * s), (0.140, -0.0022, -0.264 + 0.0024 * s)]
        b.tube(points, 0.0013, "CordBrown", segs=5, step=0.03)
    for x, z, t in ((0.0, -0.110, 0), (0.0, -0.165, 0), (0.0, -0.220, 0), (0.050, -0.264, 90), (0.105, -0.264, 90)):
        b.box((0.0090, 0.0030, 0.0022), (x, -0.0036, z), "BrassPin", rot=(0, t, 0), bevel=0.0004)
    b.box((0.070, 0.0008, 0.020), (0, -0.0006, -0.006), "BrassPin", bevel=0.0003)
    m.marker("Text", (0, -0.0014, -0.006))
    m.marker("Button", (0, -0.017, -0.050))


def _woven(b, m):
    """Signe's own weave, on a stick. The blue ran out before the end, and she went on with brown."""
    b.cyl(0.0060, 0.230, (-0.115, -0.012, -0.020), "SippBeechWorn", rot=(0, 90, 0), segs=10)
    for s in (-1, 1):
        b.tube([(s * 0.100, -0.012, -0.018), (0, -0.010, 0.030)], 0.0012, "WovenPale", segs=5, smooth=False)
    _nail(b, 0.030)
    rng, z = random.Random(8), -0.026
    rows = (("WovenPale", 0.022), ("WovenBlue", 0.010), ("WovenPale", 0.006), ("WovenBlue", 0.020), ("WovenWarm", 0.008), ("WovenPale", 0.014), ("WovenBlue", 0.010), ("WovenWarm", 0.018), ("WovenPale", 0.006),
            ("WovenWarm", 0.012), ("WovenPale", 0.020), ("WovenWarm", 0.010), ("WovenPale", 0.016))
    for i, (mat, high) in enumerate(rows):
        b.box((0.200 + 0.003 * math.sin(i * 1.7), 0.0030, high), (0.001 * math.sin(i), -0.0110, z - high / 2), mat, bevel=0.0006)
        z -= high
    for k in range(25):
        b.box((0.0022, 0.0016, 0.024 + rng.uniform(-0.004, 0.004)), (-0.096 + 0.008 * k, -0.0110, z - 0.012), "WovenPale", rot=(0, rng.uniform(-8, 8), 0), bevel=0.0)


def _cards(b, m):
    """Postcards from a daughter who travels. The newest is on top."""
    spots = ((-0.052, -0.040, 4, "CardSea", "CardSand"), (0.058, -0.052, -5, "CardSunset", "SippPhotoDark"), (-0.040, -0.150, -3, "CardMint", "LeafDark"), (0.054, -0.160, 7, "CardSea", "PaperGloss"), (0.004, -0.098, 1, "CardSunset", "CardSea"))
    for i, (x, z, turn, sky, land) in enumerate(spots):
        b.xform = Matrix.Translation((x, -0.0010 - 0.0024 * i, z)) @ Matrix.Rotation(math.radians(turn), 4, "Y")
        b.box((0.140, 0.0006, 0.098), (0, 0, 0), "PaperGloss", bevel=0.0)
        b.box((0.132, 0.0003, 0.090), (0, -0.0005, 0), sky, bevel=0.0)
        b.poly([(-0.066, -0.0010, -0.045), (0.066, -0.0010, -0.045), (0.066, -0.0010, -0.010), (0.020, -0.0010, 0.004 + 0.004 * i), (-0.026, -0.0010, -0.014), (-0.066, -0.0010, -0.002)], land)
        if i in (0, 4):
            oval_face(b, 0.036, 0.024, 0.009, 0.009, -0.0010, "SippStamen", 12)
        if i == 3:
            b.poly([(-0.020, -0.0014, -0.010), (0.010, -0.0014, -0.010), (-0.004, -0.0014, 0.032)], "SippPenRed")
        b.lathe([(0, 0.0035), (0.0040, 0.0025), (0.0052, 0)], ("BrassPin", "PrintRed", "BrassPin", "SugarBlue", "BrassPin")[i], loc=(0.002, -0.0004, 0.041), rot=(90, 0, 0), segs=10)
    b.xform = HOME


for _room, _make in (("w1", _wreath), ("w2", _horse), ("w3", _drawing), ("w5", _heart), ("e1", _house), ("e2", _bell), ("e3", _woven), ("e4", _cards)):
    on_door("sipp_on_" + _room, _make)

if __name__ == "__main__":
    house.run(MAKERS)
