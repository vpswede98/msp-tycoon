"""Sippbacken: the day room, the medicine room, and the room of Elsa R\u00f6nn.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_day.py

The front faces -Y. Markers: sipp_tv (Picture), sipp_radio (Top), sipp_cage (Perch_A, Perch_B), sipp_armchair (Seat), sipp_reading_lamp (Bulb, Cable_Power),
sipp_dining (Seat_1..4), sipp_day_desk (Tower, Screen, Keyboard, Mouse), sipp_medicine_desk (Tower, Screen, Keyboard, Mouse),
sipp_medicine_room (Name_1..9, Text), sipp_bookshelf (Top).
"""
import math
import os
import random
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, cloth, fillet, oval_face, rod, rounded, save, screw, scuffs, upright  # noqa: E402
from make_sippbacken_corridor import geranium  # noqa: E402
import kit  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "SippWalnut": ("#5C3B25", 0.0, 0.24, 0.0, 1.0),
    "SippWalnutDark": ("#3C2618", 0.0, 0.3, 0.0, 1.0),
    "SippMoss": ("#5B6340", 0.0, 0.97, 0.0, 1.0),
    "SippMossWorn": ("#777B55", 0.0, 0.97, 0.0, 1.0),
    "SippCord": ("#7A5336", 0.0, 0.97, 0.0, 1.0),
    "SippCordDark": ("#67452D", 0.0, 0.97, 0.0, 1.0),
    "SippGranny": ("#C9BD9C", 0.0, 0.97, 0.0, 1.0),
    "RadioCloth": ("#A08A5E", 0.0, 0.97, 0.0, 1.0),
    "RadioGold": ("#A88746", 0.6, 0.35, 0.0, 1.0),
    "RadioGlass": ("#E0B873", 0.0, 0.18, 0.9, 1.0),
    "TvGrey": ("#4A4C4D", 0.0, 0.5, 0.0, 1.0),
    "TvSilver": ("#8E9293", 0.2, 0.4, 0.0, 1.0),
    "TvPicture": ("#9DB4C8", 0.0, 0.12, 0.8, 1.0),
    "CageWire": ("#C9C6BA", 0.3, 0.4, 0.0, 1.0),
    "CageTray": ("#7FA08E", 0.0, 0.45, 0.0, 1.0),
    "BudgieGreen": ("#6FA23A", 0.0, 0.9, 0.0, 1.0),
    "BudgieYellow": ("#D9C23F", 0.0, 0.9, 0.0, 1.0),
    "BudgieBar": ("#3B3A2C", 0.0, 0.9, 0.0, 1.0),
    "BudgieBeak": ("#B79A62", 0.0, 0.5, 0.0, 1.0),
    "PuzzleSky": ("#7F9DBB", 0.0, 0.5, 0.0, 1.0),
    "PuzzleSea": ("#3E5F72", 0.0, 0.5, 0.0, 1.0),
    "PuzzleRock": ("#8A7C6C", 0.0, 0.5, 0.0, 1.0),
    "PuzzleRed": ("#8E3A2C", 0.0, 0.5, 0.0, 1.0),
    "WaxCloth": ("#AFC0B4", 0.0, 0.42, 0.0, 1.0),
    "MedWhite": ("#C9CCC8", 0.0, 0.4, 0.0, 1.0),
    "MedGlass": ("#B9C9CC", 0.0, 0.06, 0.0, 0.12),
    "DoseBlue": ("#6E93AE", 0.0, 0.3, 0.0, 1.0),
    "DoseClear": ("#C6D2D6", 0.0, 0.25, 0.0, 1.0),
    "SippQuilt": ("#D0C8B4", 0.0, 0.97, 0.0, 1.0),
    "SippQuiltRose": ("#B57E74", 0.0, 0.97, 0.0, 1.0),
    "SippQuiltGreen": ("#7E8F68", 0.0, 0.97, 0.0, 1.0),
    "SippPaintedBlue": ("#4F6A78", 0.0, 0.55, 0.0, 1.0),
    "RugRed": ("#8A3B33", 0.0, 0.97, 0.0, 1.0),
    "RugBlue": ("#4D6379", 0.0, 0.97, 0.0, 1.0),
    "RugPale": ("#C3B79A", 0.0, 0.97, 0.0, 1.0),
})
BOOKS = ["SippWine", "SippPaintedBlue", "SippMoss", "RadioCloth", "SippWalnutDark", "SippPhotoPale", "RugBlue", "SippCord", "SippPhotoDark", "SippQuiltRose"]


def model(function):
    MAKERS[function.__name__] = function
    return function


def framed(b, x, y, z, w, h, turn, frame, seed, lean=12):
    """A photograph in a frame that stands on something, leaning back on its foot. Two people, or one, or a boat."""
    keep = b.xform.copy()
    b.xform = keep @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(-lean), 4, "X")
    b.box((w, 0.012, h), (0, 0, h / 2), frame, bevel=0.003)
    b.box((w - 0.026, 0.001, h - 0.026), (0, -0.0065, h / 2), "SippPhotoPale", bevel=0.0)
    y0 = -0.0074
    rng = random.Random(seed)
    if seed % 3 == 0:
        b.box((w - 0.030, 0.0002, h * 0.34), (0, y0, h * 0.24), "SippPhotoMid", bevel=0.0)
        b.poly([(-w * 0.26, y0 - 0.0002, h * 0.34), (w * 0.22, y0 - 0.0002, h * 0.34), (w * 0.30, y0 - 0.0002, h * 0.46), (-w * 0.30, y0 - 0.0002, h * 0.46)], "SippPhotoDark")
        b.poly([(-w * 0.02, y0 - 0.0003, h * 0.46), (w * 0.16, y0 - 0.0003, h * 0.50), (-w * 0.02, y0 - 0.0003, h * 0.82)], "SippPhotoMid")
    else:
        people = [(-0.15, "SippPhotoDark"), (0.14, "SippPhotoMid")] if seed % 3 == 1 else [(rng.uniform(-0.05, 0.05), "SippPhotoDark")]
        for k, (px, mat) in enumerate(people):
            px *= w
            b.poly([(px - w * 0.17, y0 - 0.0002 * k, 0.015), (px + w * 0.17, y0 - 0.0002 * k, 0.015), (px + w * 0.15, y0 - 0.0002 * k, h * 0.42), (px + w * 0.05, y0 - 0.0002 * k, h * 0.50), (px - w * 0.05, y0 - 0.0002 * k, h * 0.50), (px - w * 0.15, y0 - 0.0002 * k, h * 0.42)], mat)
            oval_face(b, px, h * 0.61, w * 0.085, h * 0.090, y0 - 0.0006, "SippPhotoMid", 10)
            oval_face(b, px, h * 0.67, w * 0.092, h * 0.055, y0 - 0.0008, "SippPhotoDark", 10)
    b.box((0.030, 0.003, h * 0.7), (0, 0.035, h * 0.34), frame, rot=(28, 0, 0), bevel=0.001)
    b.xform = keep


# ------------------------------------------------------------------------ the day room
@model
def sipp_armchair():
    """The chair by the window that nobody else sits in: wings, moss-green wool gone pale where his arms lie, a crocheted cloth for the head,
    a pocket on the side for his folding rule and his glasses. Seat height 0.44."""
    m = kit.Model("SippArmchair")
    b = m.root
    green, worn = "SippMoss", "SippMossWorn"
    for x in (-0.27, 0.27):
        for y, lean in ((-0.300, 0), (0.300, 7)):
            b.lathe([(0.014, 0.0), (0.021, 0.18), (0.021, 0.21)], "SippWalnut", loc=(x, y, 0), rot=(-lean, 0, 0), segs=12)
    rounded(b, (0.70, 0.72, 0.160), (0, -0.010, 0.270), green, r=0.050, crown=0.0)
    rounded(b, (0.540, 0.600, 0.130), (0, -0.060, 0.400), green, rot=(-3, 0, 0), r=0.050, sag=0.022, crown=0.014)
    rounded(b, (0.460, 0.430, 0.012), (0, -0.090, 0.4590), worn, rot=(-3, 0, 0), r=0.006, sag=0.018, crown=0.0)
    # The back, a cushion in it, and the wings.
    keep = b.xform.copy()
    b.xform = Matrix.Translation((0, 0.285, 0.36)) @ Matrix.Rotation(math.radians(-11), 4, "X")
    rounded(b, (0.660, 0.130, 0.790), (0, 0.030, 0.350), green, r=0.060, crown=0.010)
    rounded(b, (0.500, 0.090, 0.640), (0, -0.060, 0.370), green, r=0.044, crown=0.020)
    for s in (-1, 1):
        rounded(b, (0.080, 0.250, 0.420), (s * 0.315, -0.110, 0.500), green, rot=(0, 0, s * -8), r=0.038)
    for x, z in ((-0.12, 0.27), (0.12, 0.27), (0.0, 0.44)):
        b.lathe([(0, 0.008), (0.010, 0.006), (0.013, 0)], "SippMossWorn", loc=(x, -0.110, z), rot=(90, 0, 0), segs=10)
    c = m.part("Lace", weighted=False)
    c.xform = b.xform @ Matrix.Translation((0, -0.115, 0.700)) @ Matrix.Rotation(math.radians(6), 4, "X")
    cloth(c, -0.150, 0.150, -0.180, 0.020, 0.0, "SippLace", 6, 0.003, 5, rows=3, under=lambda u: 0.016 * abs(math.sin(u * 18.85)))
    b.xform = keep
    b.xform = HOME
    for s in (-1, 1):
        rounded(b, (0.110, 0.640, 0.250), (s * 0.330, -0.030, 0.440), green, r=0.050)
        rounded(b, (0.094, 0.360, 0.014), (s * 0.330, -0.150, 0.5660), worn, r=0.007, crown=0.004)
    # The pocket on his right: a folding rule, yellow, and the handle of a screwdriver.
    x = -0.392
    b.box((0.012, 0.240, 0.170), (x, -0.090, 0.410), "SippCord", bevel=0.004, segs=2)
    b.box((0.014, 0.034, 0.200), (x - 0.004, -0.130, 0.460), "TeamYellow", rot=(4, 0, 0), bevel=0.002)
    for i in range(3):
        b.box((0.0142, 0.0344, 0.0012), (x - 0.004, -0.133 - 0.001 * i, 0.505 + 0.018 * i), "PrintDark", rot=(4, 0, 0), bevel=0.0)
    b.cyl(0.0105, 0.080, (x - 0.002, -0.040, 0.470), "PrintRed", rot=(-6, 0, 0), segs=6, bevel=0.003)
    m.marker("Seat", (0, -0.060, 0.445))
    save(m, "sipp_armchair")


@model
def sipp_side_table():
    """The little table at his left: the paper with the crossword, coffee, a magnifying glass, and a plug taken apart, because it was badly done."""
    m = kit.Model("SippSideTable")
    b = m.root
    b.cyl(0.230, 0.022, (0, 0, 0.500), "SippWalnut", segs=32, bevel=0.006)
    for i in range(3):
        a = math.radians(120 * i + 20)
        b.tube([(0.10 * math.cos(a), 0.10 * math.sin(a), 0.500), (0.20 * math.cos(a), 0.20 * math.sin(a), 0.005)], 0.0135, "SippWalnut", segs=10, step=0.5)
    z = 0.522
    b.box((0.205, 0.285, 0.008), (-0.055, 0.030, z + 0.0045), "Newsprint", rot=(0, 0, 18), bevel=0.0)
    b.xform = Matrix.Translation((-0.055, 0.030, z + 0.0088)) @ Matrix.Rotation(math.radians(18), 4, "Z")
    rng = random.Random(2)
    b.box((0.098, 0.098, 0.0002), (0.035, -0.070, 0), "PaperGloss", bevel=0.0)
    for i in range(9):
        for j in range(9):
            if rng.random() < 0.26:
                b.box((0.0098, 0.0098, 0.0002), (-0.009 + 0.0108 * i, -0.114 + 0.0108 * j, 0.0002), "PrintDark", bevel=0.0)
    for k in range(5):
        b.box((0.075, 0.0020, 0.0002), (-0.052, 0.112 - 0.012 * k, 0.0001), "PrintDark", bevel=0.0)
    b.xform = HOME
    b.lathe([(0, 0), (0.028, 0), (0.036, 0.012), (0.038, 0.062), (0.035, 0.062), (0.032, 0.020), (0, 0.018)], "MugStone", loc=(0.110, -0.095, z), segs=20)
    b.cyl(0.0335, 0.0008, (0.110, -0.095, z + 0.040), "Coffee", segs=16)
    b.tube(fillet([(0.147, -0.095, z + 0.050), (0.172, -0.095, z + 0.050), (0.172, -0.095, z + 0.018), (0.146, -0.095, z + 0.016)], 0.012, 4), 0.0045, "MugStone", segs=8, smooth=False)
    b.lathe([(0.033, -0.003), (0.038, 0), (0.033, 0.003), (0.030, 0), (0.033, -0.003)], "Chrome", loc=(0.120, 0.055, z + 0.005), segs=24)
    b.cyl(0.0305, 0.0016, (0.120, 0.055, z + 0.0042), "SippPane", segs=22)
    b.cyl(0.0060, 0.085, (0.143, 0.086, z + 0.005), "BlackPlastic", rot=(90, 0, 143), segs=8, bevel=0.002)
    # The plug in its three pieces.
    b.lathe([(0, 0), (0.018, 0), (0.019, 0.010), (0.010, 0.022), (0, 0.022)], "BlackPlastic", loc=(-0.020, -0.165, z), segs=14)
    for dx, dy, t in ((0.045, -0.170, 20), (0.060, -0.180, -30)):
        b.cyl(0.0024, 0.019, (dx, dy, z + 0.0024), "BrassPin", rot=(90, 0, t), segs=8)
    save(m, "sipp_side_table")


@model
def sipp_reading_lamp():
    """A standard lamp from the sixties with a pleated shade that has gone the colour of tea."""
    m = kit.Model("SippReadingLamp")
    b = m.root
    b.lathe([(0, 0), (0.130, 0), (0.134, 0.008), (0.110, 0.020), (0.030, 0.034), (0.012, 0.050)], "BrassPin", segs=28)
    b.cyl(0.0090, 1.240, (0, 0, 0.045), "BrassPin", segs=12)
    b.lathe([(0.020, 0), (0.024, 0.02), (0.012, 0.05)], "SippWalnut", loc=(0, 0, 0.62), segs=14)
    p = m.part("Shade", weighted=False)
    n = 44
    lower, upper = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        d = 1.0 if i % 2 else 0.965
        lower.append((0.205 * d * math.cos(a), 0.205 * d * math.sin(a), 1.260))
        upper.append((0.120 * d * math.cos(a), 0.120 * d * math.sin(a), 1.530))
    for i in range(n):
        j = (i + 1) % n
        quad = [lower[i], lower[j], upper[j], upper[i]]
        p.poly(quad, "SippShade")
        p.poly(quad[::-1], "SippShade")
    b.lathe([(0.2055, 1.254), (0.2070, 1.262), (0.2045, 1.266)], "SippWine", segs=44)
    b.lathe([(0.1205, 1.524), (0.1220, 1.532), (0.1195, 1.536)], "SippWine", segs=44)
    b.lathe([(0, 0.045), (0.024, 0.030), (0.029, 0.0), (0.016, -0.035), (0.013, -0.050)], "BulbGlow", loc=(0, 0, 1.385), segs=14)
    b.tube([(0.060, 0, 1.270), (0.060, -0.002, 1.150)], 0.0010, "BrassPin", segs=5, step=0.05)
    b.lathe([(0, 0), (0.005, 0.003), (0.004, 0.012), (0, 0.014)], "BrassPin", loc=(0.060, -0.002, 1.140), segs=8)
    m.marker("Bulb", (0, 0, 1.385))
    m.marker("Cable_Power", (0, 0.132, 0.008), rot=(0, 0, 180))
    save(m, "sipp_reading_lamp")


@model
def sipp_sofa():
    """The sofa, brown corduroy, three places of which two are used. A blanket of crocheted squares over one arm."""
    m = kit.Model("SippSofa")
    b = m.root
    cord, dark = "SippCord", "SippCordDark"
    w = 1.86
    for x in (-w / 2 + 0.10, w / 2 - 0.10):
        for y in (-0.300, 0.290):
            b.box((0.055, 0.055, 0.120), (x, y, 0.060), "SippWalnut", bevel=0.004)
    rounded(b, (w, 0.780, 0.170), (0, 0, 0.200), dark, r=0.045)
    for i, (sag, turn) in enumerate(((0.030, -1), (0.038, 1), (0.012, 0))):
        x = -0.520 + 0.520 * i
        rounded(b, (0.510, 0.610, 0.160), (x, -0.070, 0.355), cord, rot=(-2, 0, turn), r=0.052, sag=sag, crown=0.016)
        rounded(b, (0.505, 0.180, 0.420), (x, 0.260, 0.590), cord, rot=(-14, 0, turn), r=0.062, crown=0.022, sag=sag * 0.6)
        for k in range(9):
            b.box((0.0045, 0.560, 0.0020), (x - 0.200 + 0.050 * k, -0.080, 0.4350 - sag * (1 - ((k - 4) / 4.6) ** 2) + 0.010), dark, rot=(-2, 0, turn), bevel=0.0)
    for s in (-1, 1):
        rounded(b, (0.150, 0.780, 0.360), (s * (w / 2 - 0.070), 0, 0.400), cord, r=0.062)
    # Squares, sewn together by three people who did not agree about the brown.
    colours = ["SippQuiltRose", "SippMoss", "TeamYellow", "SippAnemone", "SippWine", "SippTowelBlue"]
    side = 0.105
    x0 = -w / 2 + 0.070
    rng = random.Random(12)
    for i in range(4):
        for j in range(8):
            # Over the arm: down its outside, over the top, down its inside.
            y = -0.250 + side * i
            path = j * side
            if path < 0.300:
                loc, rot = (x0 - 0.0830, y, 0.290 + path), (0, -90, 0)
            elif path < 0.500:
                loc, rot = (x0 - 0.0380 + (path - 0.315) * 0.72, y, 0.5860), (0, 0, 0)
            else:
                loc, rot = (x0 + 0.0830, y, 0.560 - (path - 0.525)), (0, 90, 0)
            b.xform = Matrix.Translation(loc) @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
            b.box((side - 0.001, side - 0.001, 0.006), (0, 0, 0.003), "SippGranny", bevel=0.002)
            b.box((side * 0.70, side * 0.70, 0.0075), (0, 0, 0.0040), rng.choice(colours), bevel=0.002)
            b.box((side * 0.30, side * 0.30, 0.0088), (0, 0, 0.0046), rng.choice(colours), bevel=0.002)
    b.xform = HOME
    rounded(b, (0.420, 0.120, 0.400), (0.560, 0.080, 0.640), "SippPaintedBlue", rot=(-22, 9, -6), r=0.056, crown=0.040)
    save(m, "sipp_sofa")


@model
def sipp_radio():
    """A radiogram from 1957, fourteen years older than the house. It came with somebody who lived in W3 and was left when she was not there any more.
    On it a cloth, four photographs of people who have lived here, and a place that is free. Origin at the foot of the wall."""
    m = kit.Model("SippRadio")
    b = m.root
    w, d, z0, z1 = 0.980, 0.390, 0.240, 0.860
    for x in (-w / 2 + 0.070, w / 2 - 0.070):
        for y in (-0.070, -d + 0.050):
            b.lathe([(0.0105, 0.0), (0.0110, 0.018), (0.0190, z0)], "SippWalnutDark", loc=(x, y, 0), segs=12)
    b.box((w, d, 0.024), (0, -d / 2, z0 + 0.012), "SippWalnut", bevel=0.006, segs=2)
    b.box((w, d + 0.010, 0.026), (0, -d / 2 - 0.002, z1 - 0.013), "SippWalnut", bevel=0.008, segs=3)
    for x in (-w / 2 + 0.013, w / 2 - 0.013):
        b.box((0.026, d, z1 - z0 - 0.04), (x, -d / 2, (z0 + z1) / 2), "SippWalnut", bevel=0.006, segs=2)
    b.box((w - 0.05, d - 0.06, z1 - z0 - 0.05), (0, -d / 2 + 0.024, (z0 + z1) / 2), "SippWalnutDark", bevel=0.0)
    y = -d + 0.034
    # The cloth with the loudspeaker behind it, woven with gold, and the brass line round it.
    b.box((w - 0.075, 0.008, 0.290), (0, y, 0.420), "RadioCloth", bevel=0.002)
    for i in range(21):
        b.box((0.0024, 0.003, 0.284), (-0.440 + 0.044 * i, y - 0.0045, 0.420), "RadioGold", bevel=0.0)
    for z in (0.268, 0.572):
        b.box((w - 0.060, 0.012, 0.010), (0, y - 0.004, z), "RadioGold", bevel=0.003, segs=2)
    # The scale: a lit glass with the names of cities one could hear in the evenings.
    b.box((0.660, 0.010, 0.112), (0, y, 0.655), "RadioGlass", bevel=0.003)
    b.box((0.680, 0.006, 0.132), (0, y + 0.004, 0.655), "RadioGold", bevel=0.002)
    names = [["MOTALA", "H\u00d6RBY", "OSLO", "KALUNDBORG"], ["LUXEMBOURG", "HILVERSUM", "SUNDSVALL", "RIGA"], ["LULE\u00c5", "HAMBURG", "LAHTI", "WIEN"]]
    for j, row in enumerate(names):
        for i, word in enumerate(row):
            b.text(word, 0.0092, (-0.235 + 0.157 * i + 0.014 * j, y - 0.0056, 0.684 - 0.029 * j), "PrintDark")
        b.box((0.620, 0.0006, 0.0010), (0, y - 0.0054, 0.6735 - 0.029 * j), "PrintDark", bevel=0.0)
    b.box((0.0024, 0.0020, 0.100), (0.118, y - 0.0066, 0.655), "PrintRed", bevel=0.0)
    for x in (-0.405, 0.405):
        b.lathe([(0, 0.030), (0.024, 0.030), (0.030, 0.024), (0.032, 0.0)], "SippGranny", loc=(x, y - 0.004, 0.655), rot=(90, 0, 0), segs=26)
        b.lathe([(0, 0.0315), (0.013, 0.0315), (0.014, 0.0300)], "RadioGold", loc=(x, y - 0.004, 0.655), rot=(90, 0, 0), segs=20)
    for i in range(6):
        down = 0.004 if i == 2 else 0.0
        b.box((0.052, 0.020, 0.018), (-0.150 + 0.060 * i, y - 0.006 + down, 0.752), "SippGranny", bevel=0.004, segs=2)
    b.box((0.420, 0.010, 0.040), (0, y + 0.004, 0.752), "SippWalnut", bevel=0.003)
    b.lathe([(0, 0.004), (0.020, 0.003), (0.022, 0.0)], "SippExitDim", loc=(0.330, y - 0.001, 0.752), rot=(90, 0, 0), segs=18)
    # On top.
    c = m.part("Cloth", weighted=False)
    b.box((0.760, 0.250, 0.0014), (-0.030, -0.185, z1 + 0.0007), "SippLace", bevel=0.0)
    cloth(c, -0.410, 0.350, z1 - 0.075, z1 + 0.001, -d - 0.0095, "SippLace", 9, 0.003, 3, rows=1, under=lambda u: 0.024 * abs(math.sin(u * 28.3)))
    b.box((0.760, 0.100, 0.0014), (-0.030, -0.348, z1 + 0.0007), "SippLace", bevel=0.0)
    framed(b, -0.350, -0.140, z1 + 0.0014, 0.150, 0.200, 14, "RadioGold", 4)
    framed(b, -0.190, -0.200, z1 + 0.0014, 0.110, 0.150, 4, "SippWalnutDark", 6)
    framed(b, -0.070, -0.130, z1 + 0.0014, 0.130, 0.175, -7, "SippWalnut", 5)
    framed(b, 0.040, -0.215, z1 + 0.0014, 0.095, 0.125, -14, "SippSteel", 7)
    b.lathe([(0, 0), (0.034, 0), (0.040, 0.030), (0.018, 0.085), (0.020, 0.110), (0.016, 0.110), (0.012, 0.085), (0, 0.085)], "SippPaintedBlue", loc=(0.160, -0.120, z1 + 0.0014), segs=18)
    rng = random.Random(5)
    for k in range(5):
        a = k * 1.3
        tip = (0.160 + 0.07 * math.cos(a), -0.120 + 0.05 * math.sin(a), z1 + 0.300 + rng.uniform(-0.03, 0.05))
        b.tube([(0.160, -0.120, z1 + 0.090), (0.160 + 0.025 * math.cos(a), -0.120 + 0.02 * math.sin(a), z1 + 0.200), tip], 0.0014, "SippStraw", segs=5, step=0.05)
        b.lathe([(0, 0.010), (0.010, 0.006), (0.013, 0.0), (0, -0.006)], ("SippLingon", "SippGranny")[k % 2], loc=tip, rot=(30 * math.sin(a), 30, 0), segs=9)
    m.marker("Top", (0.360, -0.190, z1 + 0.001))
    save(m, "sipp_radio")


@model
def sipp_tv():
    """The television on its table: a 28-inch tube, the box it has needed since the autumn of 2007, and the place the remote control is tied to. The screen has its own surface."""
    m = kit.Model("SippTv")
    b = m.root
    # The table, on wheels, with a shelf.
    for z, high in ((0.480, 0.022), (0.180, 0.018)):
        b.box((0.820, 0.460, high), (0, 0, z), "SippBeechWorn", bevel=0.004, segs=2)
    for x in (-0.380, 0.380):
        for y in (-0.200, 0.200):
            b.box((0.032, 0.032, 0.420), (x, y, 0.270), "SippBeechWorn", bevel=0.003)
            b.lathe([(0, -0.011), (0.022, -0.011), (0.025, 0), (0.022, 0.011), (0, 0.011)], "BlackPlastic", loc=(x, y, 0.026), rot=(0, 90, 0), segs=14)
            b.cyl(0.008, 0.03, (x, y, 0.036), "SippSteel", segs=8)
    # The set: a frame, a tube that bulges, a back that narrows.
    z0, w, h = 0.491, 0.760, 0.590
    zc = z0 + 0.014 + h / 2
    y = -0.205
    b.box((w, 0.090, h), (0, y + 0.045, zc), "TvSilver", bevel=0.014, segs=3)
    b.box((w - 0.05, 0.150, h - 0.04), (0, y + 0.160, zc), "TvGrey", bevel=0.012, segs=2)
    b.box((w - 0.24, 0.170, h - 0.17), (0, y + 0.310, zc - 0.01), "TvGrey", bevel=0.030, segs=2)
    for i in range(9):
        b.box((0.300, 0.004, 0.006), (0, y + 0.3955, zc - 0.10 + 0.024 * i), "PortCavity", bevel=0.0)
    for x in (-0.28, 0.28):
        b.box((0.080, 0.200, 0.014), (x, y + 0.150, z0 + 0.007), "BlackPlastic", bevel=0.003)
    sw, sh, sz = 0.590, 0.450, zc + 0.030
    b.box((sw + 0.036, 0.006, sh + 0.036), (0, y - 0.001, sz), "TvGrey", bevel=0.006, segs=2)
    p = m.part("Screen", weighted=False)
    nx, ny = 12, 9
    from make_sippbacken import _skin
    grid = []
    for j in range(ny + 1):
        line = []
        for i in range(nx + 1):
            u, v = i / nx - 0.5, j / ny - 0.5
            bulge = 0.012 * (1 - 4 * u * u) * (1 - 4 * v * v) + 0.004
            line.append((u * sw, y - 0.0045 - bulge, sz + v * sh))
        grid.append(line)
    _skin(p, grid, "TvPicture")
    b.text("ORRVIK", 0.0140, (0, y - 0.0008, zc - h / 2 + 0.026), "PrintDark", bold=True)
    for i in range(4):
        b.box((0.016, 0.006, 0.007), (0.180 + 0.026 * i, y - 0.002, zc - h / 2 + 0.030), "TvGrey", bevel=0.002)
    b.box((0.005, 0.002, 0.005), (0.330, y - 0.0008, zc - h / 2 + 0.030), "AlarmGlowDay", bevel=0.001)
    # The box under it, with a light of its own, and the video recorder that still has last year's skiing in it.
    b.box((0.300, 0.190, 0.044), (-0.180, -0.080, 0.212), "BlackPlastic", bevel=0.004, segs=2)
    b.box((0.060, 0.002, 0.014), (-0.120, -0.1755, 0.214), "ButtonDull", bevel=0.0)
    b.box((0.400, 0.270, 0.088), (0.140, -0.040, 0.234), "TvGrey", bevel=0.005, segs=2)
    b.box((0.190, 0.004, 0.026), (0.080, -0.1755, 0.252), "PortCavity", bevel=0.001)
    b.box((0.120, 0.090, 0.022), (0.180, -0.050, 0.289), "SippGranny", rot=(0, 0, 8), bevel=0.002)
    # On the set: a doily, a wooden horse with a leg that has been glued. The remote control has a string, and the string has a nail.
    top = z0 + 0.014 + h
    b.box((0.300, 0.080, 0.0014), (-0.150, y + 0.046, top + 0.0007), "SippLace", bevel=0.0)
    horse = "SippRibbon"
    b.xform = Matrix.Translation((-0.180, y + 0.046, top + 0.0014)) @ Matrix.Rotation(math.radians(-14), 4, "Z")
    b.box((0.085, 0.030, 0.034), (0, 0, 0.058), horse, bevel=0.008, segs=2)
    for x, t in ((-0.030, -4), (-0.018, 3), (0.026, 4), (0.034, -2)):
        b.box((0.013, 0.013, 0.046), (x, 0.007 if t > 0 else -0.007, 0.023), horse, rot=(0, t, 0), bevel=0.003)
    b.box((0.026, 0.022, 0.056), (0.042, 0, 0.088), horse, rot=(0, 24, 0), bevel=0.006, segs=2)
    b.box((0.042, 0.018, 0.020), (0.062, 0, 0.110), horse, rot=(0, 14, 0), bevel=0.005, segs=2)
    b.box((0.030, 0.0315, 0.006), (0.0, 0, 0.074), "SippStamen", bevel=0.001)
    b.box((0.010, 0.0325, 0.030), (0.0, 0, 0.058), "SippStamen", bevel=0.001)
    b.xform = HOME
    b.box((0.048, 0.170, 0.020), (0.300, -0.120, 0.501), "BlackPlastic", rot=(0, 0, 24), bevel=0.004, segs=2)
    for i in range(8):
        a = math.radians(24)
        u, v = -0.010 + 0.010 * (i % 3), -0.05 + 0.030 * (i // 3)
        b.box((0.007, 0.007, 0.004), (0.300 + u * math.cos(a) - v * math.sin(a), -0.120 + u * math.sin(a) + v * math.cos(a), 0.512), ("SippGranny", "PrintRed")[i == 7], bevel=0.001)
    b.tube([(0.335, -0.045, 0.504), (0.372, -0.060, 0.494), (0.405, -0.100, 0.470), (0.412, -0.150, 0.482)], 0.0014, "SippStraw", segs=5, step=0.03)
    m.marker("Picture", (0, y - 0.02, sz))
    save(m, "sipp_tv")


@model
def sipp_cage():
    """The bird's cage on its stand, with a cloth for the nights hung over its side, and a mirror he talks to."""
    m = kit.Model("SippCage")
    b = m.root
    wire = "CageWire"
    for i in range(4):
        a = math.radians(45 + 90 * i)
        rod(b, [(0.205 * math.cos(a), 0.190 * math.sin(a), 0.010), (0.045 * math.cos(a), 0.040 * math.sin(a), 0.100), (0.012 * math.cos(a), 0.012 * math.sin(a), 0.200)], 0.0085, "SippSteel", bend=0.06)
    b.cyl(0.0130, 0.760, (0, 0, 0.140), "SippSteel", segs=14)
    b.box((0.360, 0.260, 0.014), (0, 0, 0.900), "SippBeechWorn", bevel=0.004)
    z0, z1, wx, wy = 0.907, 1.420, 0.440, 0.300
    b.box((wx + 0.016, wy + 0.016, 0.060), (0, 0, z0 + 0.030), "CageTray", bevel=0.010, segs=2)
    b.box((wx - 0.02, wy - 0.02, 0.002), (0, 0, z0 + 0.0605), "SippStraw", bevel=0.0)
    r = 0.0011
    n = 21
    for i in range(n):
        x = -wx / 2 + wx * i / (n - 1)
        high = z1 + 0.060 * math.cos(x / wx * math.pi)
        for y in (-wy / 2, wy / 2):
            b.cyl(r, high - z0 - 0.055, (x, y, z0 + 0.055), wire, segs=4)
        b.tube([(x, -wy / 2, high), (x, wy / 2, high)], r, wire, segs=4, step=1.0)
    for i in range(1, 14):
        y = -wy / 2 + wy * i / 14
        for x in (-wx / 2, wx / 2):
            b.cyl(r, z1 - z0 - 0.055, (x, y, z0 + 0.055), wire, segs=4)
    for z in (z0 + 0.20, z0 + 0.36, z1):
        b.tube([(-wx / 2, -wy / 2, z), (wx / 2, -wy / 2, z), (wx / 2, wy / 2, z), (-wx / 2, wy / 2, z), (-wx / 2, -wy / 2, z)], r * 1.7, wire, segs=5, step=1.0, smooth=False)
    b.tube(fillet([(-0.030, 0, z1 + 0.060), (-0.030, 0, z1 + 0.110), (0.030, 0, z1 + 0.110), (0.030, 0, z1 + 0.060)], 0.025, 5), 0.0030, "SippSteel", segs=8, smooth=False)
    # The door, two perches, water, seed, the mirror with its bell.
    b.box((0.096, 0.003, 0.004), (0.060, -wy / 2 - 0.002, z0 + 0.300), wire, bevel=0.0)
    for x in (0.012, 0.108):
        b.box((0.004, 0.003, 0.130), (x, -wy / 2 - 0.002, z0 + 0.235), wire, bevel=0.0)
    for x, z in ((-0.100, z0 + 0.215), (0.105, z0 + 0.330)):
        b.cyl(0.0060, wy - 0.004, (x, wy / 2 - 0.002, z), "SippBeechPale", rot=(90, 0, 0), segs=10)
    for x, mat in ((-0.130, "SippPane"), (0.170, "PearlDull")):
        b.cyl(0.018, 0.080, (x, -wy / 2 + 0.024, z0 + 0.110), mat, segs=12, bevel=0.002)
    b.box((0.002, 0.052, 0.070), (-wx / 2 + 0.012, 0.0, z0 + 0.290), "MirrorDull", bevel=0.0)
    b.box((0.004, 0.062, 0.080), (-wx / 2 + 0.009, 0.0, z0 + 0.290), "PrintRed", bevel=0.002)
    b.lathe([(0, 0.018), (0.007, 0.015), (0.011, 0.0), (0.012, -0.002)], "BrassPin", loc=(-wx / 2 + 0.020, 0, z0 + 0.225), segs=12)
    b.box((0.004, 0.034, 0.085), (wx / 2 - 0.010, 0.030, z0 + 0.260), "SippPhotoPale", rot=(0, 0, 0), bevel=0.012)   # the bone he files his beak on
    # The cloth for the night, folded over the back.
    c = m.part("Cloth", weighted=False)
    c.xform = Matrix.Rotation(math.radians(180), 4, "Z")
    cloth(c, -0.200, 0.200, z0 + 0.160, z1 + 0.030, -wy / 2 - 0.010, "SippWine", 4, 0.008, 9, rows=3)
    m.marker("Perch_A", (-0.100, -0.030, z0 + 0.221))
    m.marker("Perch_B", (0.105, 0.040, z0 + 0.336))
    save(m, "sipp_cage")


@model
def sipp_budgie():
    """The budgerigar. Origin between his feet, on the perch; he looks along -Y. Nineteen centimetres, most of it tail."""
    m = kit.Model("SippBudgie")
    b = m.root
    g, y = "BudgieGreen", "BudgieYellow"
    b.lathe([(0, 0.000), (0.012, 0.004), (0.0205, 0.024), (0.0200, 0.046), (0.0150, 0.064), (0.0145, 0.070)], g, loc=(0, 0.010, 0.004), rot=(-14, 0, 0), segs=14, scale=(1.0, 0.94, 1))
    b.lathe([(0, 0.032), (0.0095, 0.029), (0.0155, 0.018), (0.0160, 0.008), (0.0140, 0.0), (0, -0.002)], y, loc=(0, -0.008, 0.066), segs=14)
    b.box((0.017, 0.006, 0.088), (0, 0.044, -0.022), "RugBlue", rot=(32, 0, 0), bevel=0.003)
    b.box((0.010, 0.004, 0.105), (0, 0.047, -0.030), g, rot=(32, 0, 0), bevel=0.002)
    for s in (-1, 1):
        b.box((0.006, 0.026, 0.068), (s * 0.0195, 0.022, 0.034), y, rot=(16, s * 5, 0), bevel=0.003, segs=2)
        for k in range(6):
            b.box((0.0064, 0.022 - 0.002 * k, 0.0026), (s * 0.0198, 0.015 + 0.0024 * k, 0.058 - 0.0095 * k), "BudgieBar", rot=(16, s * 5, 0), bevel=0.0)
        b.lathe([(0, 0.0016), (0.0021, 0.0010), (0.0024, 0)], "BudgieBar", loc=(s * 0.0136, -0.0150, 0.084), rot=(90, 0, s * 52), segs=8)
        b.box((0.0052, 0.0022, 0.0052), (s * 0.0075, -0.0212, 0.0735), "SippAnemone", rot=(0, 0, s * 20), bevel=0.001)
        b.tube([(s * 0.007, 0.004, 0.010), (s * 0.007, -0.002, 0.001)], 0.0017, "BudgieBeak", segs=6, step=0.02)
    for k in range(4):
        b.box((0.019 - 0.002 * k, 0.0010, 0.0014), (0, 0.0075 - 0.0010 * k, 0.092 - 0.0055 * k), "BudgieBar", rot=(-40 + 14 * k, 0, 0), bevel=0.0)
    b.box((0.0060, 0.0070, 0.0100), (0, -0.0235, 0.0790), "BudgieBeak", rot=(24, 0, 0), bevel=0.0024, segs=2)
    b.box((0.0072, 0.0030, 0.0034), (0, -0.0226, 0.0850), "RugBlue", bevel=0.001)
    save(m, "sipp_budgie")


@model
def sipp_dining():
    """The table by the hatch, for those who eat here. A jigsaw of a harbour that has been the sky for two weeks. Four chairs, left the way they were got up from."""
    m = kit.Model("SippDining")
    b = m.root
    w, d, h = 1.20, 0.80, 0.735
    b.box((w, d, 0.026), (0, 0, h - 0.013), "SippBeechPale", bevel=0.005, segs=2)
    for x in (-w / 2 + 0.07, w / 2 - 0.07):
        for y in (-d / 2 + 0.07, d / 2 - 0.07):
            b.lathe([(0.017, 0), (0.024, h - 0.03)], "SippBeechPale", loc=(x, y, 0), segs=12)
    # The jigsaw on its own board: a frame, the harbour, and a hole where the sky will be.
    b.xform = Matrix.Translation((-0.120, -0.020, h)) @ Matrix.Rotation(math.radians(-5), 4, "Z")
    b.box((0.720, 0.520, 0.006), (0, 0, 0.003), "MasoniteDull", bevel=0.001)
    rng = random.Random(19)
    nx, ny, s = 26, 18, 0.0255

    def colour(i, j):
        if j <= 5:
            return "PuzzleSea" if (i * 3 + j * 5) % 7 else "PuzzleSky"
        if j <= 8:
            return "PuzzleRock" if i < 8 or i > 21 else ("PuzzleRed" if (i // 3) % 2 else "SippGranny")
        if j == 9:
            return "PuzzleRock" if i % 5 < 3 else "PuzzleRed"
        return "PuzzleSky"
    for i in range(nx):
        for j in range(ny):
            edge = i in (0, nx - 1) or j in (0, ny - 1)
            there = edge or j < 9 or (j == 9 and i % 9 != 4) or (j == 10 and i in (3, 4, 5, 16, 17)) or (j == 11 and i in (4, 17))
            if there and rng.random() > 0.012:
                b.box((s - 0.0007, s - 0.0007, 0.0024), ((i - (nx - 1) / 2) * s, (j - (ny - 1) / 2) * s, 0.0074), colour(i, j), bevel=0.0)
    b.xform = HOME
    for k in range(34):
        x, y = rng.uniform(0.27, 0.56), rng.uniform(-0.33, 0.12)
        b.box((0.024, 0.024, 0.0024), (x, y, h + 0.0013 + 0.0004 * (k % 3)), "PuzzleSky" if k % 6 else "SippPhotoPale", rot=(0, 0, rng.uniform(0, 90)), bevel=0.0)
    b.box((0.360, 0.250, 0.045), (0.400, 0.260, h + 0.0225), "PuzzleSea", rot=(0, 0, 9), bevel=0.002)
    b.box((0.350, 0.240, 0.001), (0.400, 0.260, h + 0.0452), "PuzzleSky", rot=(0, 0, 9), bevel=0.0)
    b.box((0.350, 0.085, 0.0012), (0.412, 0.184, h + 0.0454), "PuzzleRock", rot=(0, 0, 9), bevel=0.0)
    for k in range(4):
        b.box((0.040, 0.050, 0.0014), (0.300 + 0.062 * k, 0.215 + 0.010 * k, h + 0.0456), "PuzzleRed", rot=(0, 0, 9), bevel=0.0)
    b.lathe([(0, 0), (0.028, 0), (0.036, 0.012), (0.038, 0.062), (0.035, 0.062), (0.032, 0.020), (0, 0.018)], "SippTowelBlue", loc=(-0.530, 0.300, h), segs=18)
    # The chairs, with arms to get up by.
    for n, (x, y, turn) in enumerate(((-0.300, -0.620, 4), (0.340, -0.700, -16), (-0.250, 0.640, 184), (0.930, 0.040, 74))):
        b.xform = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn + 180), 4, "Z")
        _arm_chair(b, "SippWine" if n != 2 else "SippPaintedBlue")
        m.marker("Seat_%d" % (n + 1), (0, -0.03, 0.465), xform=b.xform)
    b.xform = HOME
    save(m, "sipp_dining")


def _arm_chair(b, seat):
    """A chair for somebody who needs its arms. It faces -Y."""
    wood = "SippBeech"
    for s in (-1, 1):
        x = s * 0.265
        b.tube([(x, -0.220, 0.0), (x, -0.205, 0.640)], 0.0145, wood, segs=8, step=1.0, smooth=False)
        b.tube([(x, 0.245, 0.0), (x, 0.200, 0.450), (x * 0.96, 0.260, 0.880)], 0.0145, wood, segs=8, step=0.3)
        b.box((0.042, 0.450, 0.020), (x, -0.005, 0.650), "SippBeechWorn", bevel=0.008, segs=2)
    for y in (-0.210, 0.200):
        b.box((0.520, 0.022, 0.050), (0, y, 0.405), wood, bevel=0.003)
    rounded(b, (0.500, 0.450, 0.058), (0, -0.010, 0.445), seat, r=0.024, crown=0.010, sag=0.008)
    rounded(b, (0.480, 0.040, 0.200), (0, 0.232, 0.770), seat, rot=(-8, 0, 0), r=0.018)


@model
def sipp_day_desk():
    """The desk with the computer for everybody. A sheet beside it says how one opens the cards. Origin at the foot of the wall."""
    m = kit.Model("SippDayDesk")
    b = m.root
    w, d, h = 1.00, 0.600, 0.720
    b.box((w, d, 0.024), (0, -d / 2 - 0.060, h - 0.012), "SippBeechWorn", bevel=0.004, segs=2)
    for x in (-w / 2 + 0.014, w / 2 - 0.014):
        upright(b, (0.022, d - 0.06, h - 0.026), (x, -d / 2 - 0.060, (h - 0.026) / 2), "SippBeechWorn", bevel=0.003)
    b.box((w - 0.06, 0.016, 0.200), (0, -0.090, h - 0.130), "SippBeechWorn", bevel=0.002)
    b.box((0.210, 0.148, 0.0010), (0.355, -0.500, h + 0.0006), "CopyPaper", rot=(0, 0, 8), bevel=0.0)
    # A pack of real cards beside it, for those who do not trust it. Laid out, and left.
    rng = random.Random(3)
    for i in range(5):
        for k in range(1 + i % 3):
            b.box((0.058, 0.088, 0.0006), (-0.420 + 0.066 * i, -0.585 + 0.020 * k * -1 + 0.03, h + 0.0004 + 0.0006 * k), "PaperGloss", rot=(0, 0, rng.uniform(-3, 3)), bevel=0.0)
            b.box((0.010, 0.012, 0.0002), (-0.440 + 0.066 * i, -0.520 - 0.020 * k, h + 0.0009 + 0.0006 * k), "PrintRed" if (i + k) % 2 else "PrintDark", bevel=0.0)
    m.marker("Screen", (0.060, -0.260, h))
    m.marker("Keyboard", (0.050, -0.520, h))
    m.marker("Mouse", (0.330, -0.420, h))
    m.marker("Tower", (-0.335, -0.330, 0))
    m.marker("Text", (0.355, -0.500, h + 0.0014), rot=(-90, 0, 8))
    save(m, "sipp_day_desk")


@model
def sipp_day_chair():
    m = kit.Model("SippDayChair")
    _arm_chair(m.root, "SippWine")
    m.marker("Seat", (0, -0.03, 0.465))
    save(m, "sipp_day_chair")


@model
def sipp_medicine_desk():
    """Where medicine is ticked off, standing up: a narrow desk with a lock. The list is on the machine, and since November on nothing else. Origin at the foot of the wall."""
    m = kit.Model("SippMedicineDesk")
    b = m.root
    w, d, h = 0.700, 0.520, 1.000
    white = "MedWhite"
    y = -d / 2 - 0.050
    b.box((w, d, 0.026), (0, y, h - 0.013), "SippBeechPale", bevel=0.004, segs=2)
    for x in (-w / 2 + 0.012, w / 2 - 0.012):
        upright(b, (0.020, d - 0.02, h - 0.028), (x, y, (h - 0.028) / 2), white, bevel=0.002)
    b.box((w - 0.05, d - 0.03, 0.020), (0, y, 0.120), white, bevel=0.002)
    b.box((w - 0.05, d - 0.03, 0.020), (0, y, h - 0.190), white, bevel=0.002)
    b.box((w - 0.052, 0.018, 0.140), (0, -d - 0.040, h - 0.102), white, bevel=0.003)
    b.cyl(0.0095, 0.004, (0.250, -d - 0.049, h - 0.100), "SippSteel", rot=(90, 0, 0), segs=14)
    b.box((0.100, 0.018, 0.012), (0, -d - 0.056, h - 0.060), "SippSteel", bevel=0.004, segs=2)
    b.box((0.030, 0.050, 0.110), (0.310, -0.200, h + 0.055), "SippPane", bevel=0.006, segs=2)   # hand rub
    b.box((0.032, 0.052, 0.060), (0.310, -0.200, h + 0.040), "DoseBlue", bevel=0.006, segs=2)
    b.box((0.014, 0.038, 0.010), (0.310, -0.215, h + 0.124), "MedWhite", bevel=0.003)
    m.marker("Screen", (-0.040, -0.250, h))
    m.marker("Keyboard", (-0.060, -0.450, h))
    m.marker("Mouse", (0.235, -0.400, h))
    m.marker("Tower", (-0.180, -0.335, 0.130))
    save(m, "sipp_medicine_desk")


@model
def sipp_bookshelf():
    """Large print, a Bible in three editions, crime, and the games. Origin at the foot of the wall."""
    m = kit.Model("SippBookshelf")
    b = m.root
    w, d, h = 0.800, 0.290, 1.420
    for x in (-w / 2 + 0.011, w / 2 - 0.011):
        upright(b, (0.022, d, h), (x, -d / 2, h / 2), "SippWalnut", bevel=0.002)
    b.box((w - 0.044, 0.006, h - 0.05), (0, -0.004, h / 2), "SippWalnutDark", bevel=0.0)
    rows = [0.060, 0.400, 0.740, 1.060, h - 0.011]
    for z in rows:
        b.box((w - 0.044, d - 0.004, 0.022), (0, -d / 2, z), "SippWalnut", bevel=0.002)
    rng = random.Random(8)
    for r, z in enumerate(rows[:-1]):
        z += 0.011
        x, end = -w / 2 + 0.030, w / 2 - (0.030 if r != 1 else 0.260)
        if r == 0:
            # Games in their boxes, on top of each other, all with a corner taped.
            for k, (bw, bd, bh, mat) in enumerate(((0.420, 0.250, 0.052, "PuzzleRed"), (0.380, 0.240, 0.040, "SippPaintedBlue"), (0.400, 0.250, 0.046, "SippMoss"), (0.300, 0.220, 0.060, "SippGranny"))):
                low = [0.0, 0.052, 0.092, 0.138][k]
                b.box((bw, bd, bh - 0.002), (-0.120 + 0.012 * (k % 2), -0.145, z + low + bh / 2), mat, rot=(0, 0, (2, -3, 1, 5)[k]), bevel=0.002)
                b.box((0.090, 0.002, bh * 0.5), (-0.120 - bw * 0.22, -0.145 - bd / 2 - 0.004, z + low + bh / 2), "PaperGloss", rot=(0, 0, (2, -3, 1, 5)[k]), bevel=0.0)
            b.lathe([(0, 0), (0.075, 0), (0.080, 0.140), (0.070, 0.140), (0.066, 0.02), (0, 0.02)], "SippStraw", loc=(0.260, -0.150, z), segs=18)
            for k in range(5):
                b.lathe([(0, -0.030), (0.022, -0.020), (0.032, 0), (0.022, 0.020), (0, 0.030)], ("SippWine", "SippTowelBlue", "SippMoss", "SippGranny", "TeamYellow")[k], loc=(0.260 + 0.035 * math.cos(k * 1.3), -0.150 + 0.035 * math.sin(k * 1.3), z + 0.125 + 0.012 * (k % 2)), rot=(40 * k, 25, 0), segs=12)
            continue
        while x < end - 0.02:
            t = rng.uniform(0.016, 0.046)
            bh, bd = rng.uniform(0.185, 0.250), rng.uniform(0.140, 0.190)
            lean = -9 if rng.random() < 0.05 else 0
            mat = rng.choice(BOOKS)
            b.box((t - 0.0015, bd, bh), (x + t / 2 + (0.018 if lean else 0), -d + 0.040 + bd / 2, z + bh / 2 + 0.001), mat, bevel=0.002, rot=(0, lean, 0))
            if rng.random() < 0.6:
                b.box((t - 0.006, 0.0006, bh * 0.16), (x + t / 2 + (0.018 if lean else 0), -d + 0.0396, z + bh * 0.72), rng.choice(["RadioGold", "SippGranny"]), rot=(0, lean, 0), bevel=0.0)
            x += t + (0.034 if lean else 0)
        if r == 1:
            for k in range(4):
                b.box((0.190, 0.140, 0.026), (0.245, -0.140, z + 0.014 + 0.027 * k), BOOKS[(k * 3 + 1) % len(BOOKS)], rot=(0, 0, 5 * (k % 3) - 4), bevel=0.002)
    # On top: a globe lamp was here. Now a wooden bowl and the anemone from the needlework group.
    top = h
    b.lathe([(0, 0), (0.050, 0), (0.120, 0.050), (0.124, 0.052), (0.112, 0.050), (0.050, 0.010), (0, 0.010)], "SippBeechWorn", loc=(-0.230, -0.150, top), segs=24)
    m.marker("Top", (0.150, -0.150, top))
    save(m, "sipp_bookshelf")


# ------------------------------------------------------------------------ curtains
def _pair(name, w, z_rod, foot, mat, band, seed, side=0.30, lace=False):
    """Two curtains and a valance on a rod, for a window w wide. Origin on the sill's line, on the wall."""
    m = kit.Model("SippCurtains")
    b = m.root
    y = -0.070
    half = w / 2 + 0.14
    b.tube([(-half, y, z_rod), (half, y, z_rod)], 0.0100, "BrassPin", segs=10, smooth=False)
    for s in (-1, 1):
        b.lathe([(0, 0.026), (0.015, 0.020), (0.017, 0.010), (0.010, 0.0)], "BrassPin", loc=(s * half, y, z_rod), rot=(0, 90 * s, 0), segs=12)
        b.box((0.011, 0.074, 0.011), (s * (half - 0.07), -0.035, z_rod), "BrassPin", bevel=0.002)
    c = m.part("Cloth", weighted=False)
    rng = random.Random(seed)
    for s in (-1, 1):
        a, e = s * (half - 0.04), s * (half - 0.04 - side)
        lift = rng.uniform(-0.012, 0.012)
        cloth(c, min(a, e), max(a, e), foot + lift, z_rod - 0.006, y, mat, 4, 0.020, seed + s, flare=0.08)
        if band:
            cloth(c, min(a, e) - 0.012, max(a, e) + 0.012, foot + lift + 0.030, foot + lift + 0.070, y - 0.0016, band, 4, 0.020, seed + s, rows=1)
    cloth(c, -half + 0.02, half - 0.02, z_rod - 0.240, z_rod + 0.016, y - 0.028, "SippLace" if lace else mat, max(8, int(w * 8)), 0.012, seed + 7, cols=4, rows=2, under=lambda u: 0.016 * math.sin(u * 34) ** 2)
    if band:
        cloth(c, -half + 0.018, half - 0.018, z_rod - 0.215, z_rod - 0.190, y - 0.0305, band, max(8, int(w * 8)), 0.012, seed + 7, cols=4, rows=1)
    save(m, name)


@model
def sipp_curtains_day_a():
    _pair("sipp_curtains_day_a", 1.60, 1.47, 0.03, "SippCurtain", "SippCurtainRed", 31)


@model
def sipp_curtains_day_b():
    _pair("sipp_curtains_day_b", 1.60, 1.47, 0.03, "SippCurtain", "SippCurtainRed", 44, side=0.36)


@model
def sipp_curtains_day_c():
    _pair("sipp_curtains_day_c", 2.00, 1.47, 0.03, "SippCurtain", "SippCurtainRed", 58)


@model
def sipp_curtains_room():
    _pair("sipp_curtains_room", 1.40, 1.44, 0.03, "SippQuilt", "SippQuiltRose", 12, side=0.26, lace=True)


@model
def sipp_curtains_kitchen():
    """In the kitchen half a curtain, on a wire, so that one can see the birds over it."""
    m = kit.Model("SippCurtains")
    b = m.root
    b.tube([(-0.64, -0.012, 0.520), (0, -0.012, 0.516), (0.64, -0.012, 0.520)], 0.0026, "BrassPin", segs=6)
    c = m.part("Cloth", weighted=False)
    for x0, x1, seed in ((-0.62, -0.17, 3), (0.24, 0.62, 5)):
        cloth(c, x0, x1, 0.075, 0.528, -0.014, "SippLace", 7, 0.008, seed, rows=2)
        cloth(c, x0, x1, 0.090, 0.112, -0.0156, "SippCurtainRed", 7, 0.008, seed, rows=1)
        cloth(c, x0, x1, 0.125, 0.133, -0.0156, "SippCurtainRed", 7, 0.008, seed, rows=1)
    cloth(c, -0.70, 0.70, 0.930, 1.140, -0.052, "SippLace", 12, 0.010, 9, rows=2)
    cloth(c, -0.70, 0.70, 0.945, 0.970, -0.0536, "SippCurtainRed", 12, 0.010, 9, rows=1)
    b.tube([(-0.72, -0.050, 1.130), (0.72, -0.050, 1.130)], 0.0090, "SippTrim", segs=10, smooth=False)
    for s in (-1, 1):
        b.box((0.012, 0.055, 0.012), (s * 0.66, -0.026, 1.130), "SippTrim", bevel=0.002)
    save(m, "sipp_curtains_kitchen")


@model
def sipp_lamp_kitchen():
    """The lamp over the kitchen table, opal glass in a wooden ring. Origin at the ceiling."""
    m = kit.Model("SippLampKitchen")
    b = m.root
    b.lathe([(0, -0.050), (0.030, -0.046), (0.046, -0.010), (0.046, 0.0)], "SippTrim", segs=20)
    b.cyl(0.0030, 0.440, (0, 0, -0.490), "SippTrim", segs=8)
    b.lathe([(0.018, -0.480), (0.022, -0.510), (0.060, -0.520), (0.170, -0.590), (0.205, -0.650), (0.205, -0.668), (0.198, -0.668), (0.196, -0.650), (0.160, -0.600), (0.050, -0.532), (0, -0.530)], "OpalWarm", segs=32)
    b.lathe([(0.2065, -0.640), (0.2140, -0.644), (0.2140, -0.672), (0.2065, -0.676), (0.2060, -0.640)], "SippBeechWorn", segs=32)
    b.lathe([(0, -0.640), (0.022, -0.628), (0.028, -0.600), (0.014, -0.560)], "BulbGlow", segs=12)
    m.marker("Bulb", (0, 0, -0.620))
    save(m, "sipp_lamp_kitchen")


# ------------------------------------------------------------------------ the medicine room
@model
def sipp_medicine_room():
    """Behind the glass door: cabinets with locks, a refrigerator with a thermometer, and nine boxes with a lid for each day of the week. Origin at the foot of the wall."""
    m = kit.Model("SippMedicineRoom")
    b = m.root
    w = 1.56
    white = "MedWhite"
    # Under: cupboards with a top. Over: two cabinets, one with glass.
    b.box((w, 0.400, 0.026), (0, -0.200, 0.887), "SippBeechPale", bevel=0.004)
    b.box((w - 0.01, 0.370, 0.800), (0, -0.185, 0.474), white, bevel=0.002)
    b.box((w - 0.01, 0.330, 0.074), (0, -0.165, 0.037), "PlinthDark", bevel=0.0)
    for i in range(3):
        x = -0.520 + 0.520 * i
        b.box((0.512, 0.016, 0.780), (x, -0.378, 0.474), white, bevel=0.003)
        b.cyl(0.0085, 0.006, (x + 0.215, -0.386, 0.800), "SippSteel", rot=(90, 0, 0), segs=14)
        b.box((0.010, 0.018, 0.090), (x + 0.215, -0.394, 0.700), "SippSteel", bevel=0.003)
    z0, z1 = 1.360, 2.080
    b.box((0.780, 0.300, z1 - z0), (-0.390, -0.150, (z0 + z1) / 2), white, bevel=0.003)
    b.box((0.770, 0.016, z1 - z0 - 0.01), (-0.390, -0.308, (z0 + z1) / 2), white, bevel=0.003)
    b.cyl(0.0095, 0.008, (-0.050, -0.316, 1.700), "SippSteel", rot=(90, 0, 0), segs=14)
    b.box((0.150, 0.0010, 0.105), (-0.420, -0.3166, 1.780), "PaperGloss", bevel=0.0)
    m.marker("Text", (-0.420, -0.3180, 1.780))
    x0, x1 = 0.010, w / 2
    for x in (x0 + 0.010, x1 - 0.010):
        b.box((0.020, 0.300, z1 - z0), (x, -0.150, (z0 + z1) / 2), white, bevel=0.002)
    b.box((x1 - x0, 0.006, z1 - z0), ((x0 + x1) / 2, -0.004, (z0 + z1) / 2), white, bevel=0.0)
    for z in (z0 + 0.010, 1.610, 1.850, z1 - 0.010):
        b.box((x1 - x0, 0.296, 0.018), ((x0 + x1) / 2, -0.150, z), white, bevel=0.002)
    rng = random.Random(6)
    for z in (z0 + 0.019, 1.619, 1.859):
        x = x0 + 0.040
        while x < x1 - 0.060:
            kind = rng.random()
            if kind < 0.6:
                bw, bh = rng.uniform(0.030, 0.085), rng.uniform(0.050, 0.150)
                b.box((bw, 0.060, bh), (x + bw / 2, -0.180 + rng.uniform(-0.03, 0.03), z + bh / 2), rng.choice(["PaperGloss", "MedWhite", "PaperGloss"]), rot=(0, 0, rng.uniform(-6, 6)), bevel=0.001)
                b.box((bw * 0.9, 0.0608, bh * 0.22), (x + bw / 2, -0.180, z + bh * 0.62), rng.choice(["DoseBlue", "SippQuiltRose", "SippQuiltGreen", "SippAnemone"]), bevel=0.0)
            else:
                bw = 0.050
                b.lathe([(0, 0), (0.021, 0), (0.022, 0.004), (0.022, 0.060), (0.014, 0.070), (0.014, 0.076)], "BottleBrown", loc=(x + 0.025, -0.170, z), segs=14)
                b.lathe([(0.017, 0.074), (0.017, 0.094), (0, 0.095)], "PaperGloss", loc=(x + 0.025, -0.170, z), segs=14)
            x += bw + rng.uniform(0.006, 0.030)
    p = m.part("Glass", weighted=False)
    p.box((x1 - x0 - 0.05, 0.005, z1 - z0 - 0.05), ((x0 + x1) / 2, -0.306, (z0 + z1) / 2), "MedGlass", bevel=0.0)
    for x in (x0 + 0.016, x1 - 0.016):
        b.box((0.030, 0.016, z1 - z0), (x, -0.308, (z0 + z1) / 2), white, bevel=0.002)
    for z in (z0 + 0.015, z1 - 0.015):
        b.box((x1 - x0, 0.0162, 0.030), ((x0 + x1) / 2, -0.308, z), white, bevel=0.002)
    # The boxes of the week, one for each door in the corridor. Nine names, seven lids, four of today's already empty.
    for i in range(9):
        x = -0.660 + 0.152 * (i % 5) + (0.02 if i > 4 else 0)
        y = -0.290 + 0.125 * (i // 5)
        turn = (3, -2, 0, 5, -3, 1, -6, 2, 0)[i]
        b.xform = Matrix.Translation((x, y, 0.900)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        b.box((0.136, 0.086, 0.018), (0, 0, 0.009), "DoseClear", bevel=0.003)
        for k in range(7):
            b.box((0.0165, 0.052, 0.004), (-0.0560 + 0.0187 * k, 0.012, 0.0195), "DoseBlue" if k > 0 or i > 3 else "DoseClear", rot=(0 if k > 0 or i > 3 else 0, 0, 0), bevel=0.001)
        b.box((0.120, 0.018, 0.0006), (0, -0.030, 0.0184), "PaperGloss", bevel=0.0)
        m.marker("Name_%d" % (i + 1), (0, -0.030, 0.0190), rot=(-90, 0, 0), xform=b.xform)
    b.xform = HOME
    # The refrigerator, small, with its thermometer and the list of readings.
    b.box((0.420, 0.360, 0.400), (0.520, -0.190, 1.100), white, bevel=0.012, segs=3)
    b.box((0.412, 0.004, 0.0030), (0.520, -0.3715, 1.268), "PlinthDark", bevel=0.0)
    b.box((0.014, 0.022, 0.120), (0.345, -0.380, 1.180), "SippSteel", bevel=0.004)
    b.box((0.058, 0.010, 0.036), (0.620, -0.3745, 1.220), "BlackPlastic", bevel=0.003)
    b.text("4,8", 0.0180, (0.620, -0.3800, 1.220), "AlarmGlowDay", bold=True)
    b.box((0.105, 0.0010, 0.148), (0.500, -0.3710, 1.060), "CopyPaper", rot=(0, 1.5, 0), bevel=0.0)
    for k in range(9):
        b.box((0.085, 0.0004, 0.0008), (0.500, -0.3718, 1.110 - 0.012 * k), "SippInk", rot=(0, 1.5, 0), bevel=0.0)
    save(m, "sipp_medicine_room")


# ------------------------------------------------------------------------ Elsa's room
@model
def sipp_bed():
    """A care bed that has been made to look like hers: her own spread, crocheted in the winter of 1962. Head end at +Y, the foot at -Y. Origin on the floor, in the middle."""
    m = kit.Model("SippBed")
    b = m.root
    w, long = 0.90, 2.02
    for y, h in ((long / 2, 0.980), (-long / 2, 0.780)):
        upright(b, (w + 0.04, 0.032, h - 0.24), (0, y, 0.240 + (h - 0.24) / 2), "SippBeech", bevel=0.010, segs=3)
        b.box((w + 0.06, 0.044, 0.040), (0, y, h), "SippBeechWorn", bevel=0.012, segs=3)
        for x in (-w / 2 + 0.05, w / 2 - 0.05):
            b.box((0.040, 0.040, 0.220), (x, y, 0.170), "SippSteel", bevel=0.003)
            b.lathe([(0, -0.016), (0.040, -0.016), (0.044, 0), (0.040, 0.016), (0, 0.016)], "WheelGreyDay", loc=(x, y, 0.046), rot=(0, 90, 0), segs=18)
    b.box((w - 0.04, long - 0.08, 0.060), (0, 0, 0.360), "SippSteel", bevel=0.004)
    rounded(b, (w, long - 0.05, 0.150), (0, 0, 0.460), "SippSheet", r=0.050)
    rounded(b, (w + 0.050, 1.500, 0.090), (0, -0.215, 0.555), "SippQuilt", r=0.044, crown=0.024)
    # The spread in squares, over the edge on both sides.
    c = m.part("Cloth", weighted=False)
    rng = random.Random(62)
    side = 0.150
    for i in range(6):
        for j in range(10):
            x, y = (i - 2.5) * side, -0.925 + j * side
            z = 0.6060 + 0.018 * (1 - (x / 0.46) ** 2)
            tilt = -math.degrees(math.atan(2 * 0.018 * x / 0.46 ** 2))
            b.box((side - 0.004, side - 0.004, 0.006), (x, y, z), "SippQuilt" if (i + j) % 2 else "SippGranny", rot=(0, -tilt, 0), bevel=0.002)
            oval = "SippQuiltRose" if (i + j) % 3 == 0 else ("SippQuiltGreen" if (i + 2 * j) % 5 == 0 else "SippQuilt")
            b.lathe([(0.046, 0.0), (0.040, 0.006), (0.018, 0.005), (0.012, 0.009), (0, 0.010)], oval, loc=(x, y, z + 0.002), segs=8, side="up")
    for s in (-1, 1):
        c.xform = Matrix.Rotation(math.radians(90 * s), 4, "Z")
        cloth(c, -0.500 if s > 0 else -0.980 + 0.0, 0.980 if s < 0 else 0.500 + 0.0, 0.300, 0.590, -(w / 2 + 0.032), "SippQuilt", 9, 0.010, 7 + s, rows=2, under=lambda u: 0.022 * abs(math.sin(u * 31.4)))
    c.xform = HOME
    rounded(b, (0.700, 0.440, 0.130), (0.010, 0.740, 0.600), "SippSheet", rot=(-8, 0, 2), r=0.060, crown=0.030)
    rounded(b, (0.300, 0.240, 0.100), (-0.140, 0.560, 0.690), "SippQuiltRose", rot=(-24, 0, 10), r=0.044, crown=0.030)
    # The pole one pulls oneself up by.
    b.tube(fillet([(0.330, long / 2 + 0.050, 0.300), (0.330, long / 2 + 0.050, 1.780), (0.330, long / 2 - 0.560, 1.900)], 0.16, 8), 0.0150, "SippTrim", segs=14, smooth=False)
    b.box((0.022, 0.004, 0.430), (0.330, long / 2 - 0.520, 1.670), "SippWine", bevel=0.001)
    b.tube([(0.270, long / 2 - 0.520, 1.400), (0.330, long / 2 - 0.520, 1.462), (0.390, long / 2 - 0.520, 1.400), (0.270, long / 2 - 0.520, 1.400)], 0.0085, "SippTrim", segs=8, step=0.2, smooth=False)
    save(m, "sipp_bed")


@model
def sipp_dresser():
    """Her own chest of drawers, blue, from the house in the photograph on the door. On it what was in the kitchen window there. Origin at the foot of the wall."""
    m = kit.Model("SippDresser")
    b = m.root
    w, d, h = 0.980, 0.460, 0.860
    blue = "SippPaintedBlue"
    b.box((w, d - 0.02, h - 0.110), (0, -d / 2 + 0.01, 0.090 + (h - 0.110) / 2), blue, bevel=0.004)
    b.box((w + 0.040, d + 0.020, 0.024), (0, -d / 2 - 0.010, h - 0.012), blue, bevel=0.008, segs=3)
    b.box((w + 0.02, d, 0.090), (0, -d / 2, 0.045), blue, bevel=0.006)
    for k in range(3):
        z = 0.215 + 0.225 * k
        b.box((w - 0.080, 0.020, 0.200), (0, -d + 0.012, z), blue, bevel=0.006, segs=2)
        for s in (-1, 1):
            b.lathe([(0, 0.022), (0.013, 0.018), (0.015, 0.010), (0.008, 0.0)], "BrassPin", loc=(s * 0.260, -d + 0.002, z), rot=(90, 0, 0), segs=14)
        b.box((0.008, 0.002, 0.014), (0, -d + 0.0012, z + 0.050), "PortCavity", bevel=0.0)
    b.box((0.640, 0.260, 0.0016), (-0.020, -0.240, h + 0.0008), "SippLace", bevel=0.0)
    framed(b, -0.330, -0.150, h + 0.0016, 0.180, 0.240, 12, "RadioGold", 10)
    framed(b, -0.130, -0.190, h + 0.0016, 0.110, 0.150, 2, "SippWalnut", 9)
    framed(b, 0.010, -0.140, h + 0.0016, 0.130, 0.170, -8, "SippWalnutDark", 8)
    # A clock that is wound every Sunday, and a brush with its mirror.
    b.box((0.210, 0.110, 0.030), (0.240, -0.150, h + 0.015), "SippWalnut", bevel=0.006, segs=2)
    b.lathe([(0, 0.0), (0.096, 0.0), (0.100, 0.010), (0.100, 0.080), (0.096, 0.090), (0, 0.090)], "SippWalnut", loc=(0.240, -0.105, h + 0.125), rot=(90, 0, 0), segs=30, side="up")
    b.lathe([(0.080, 0.0), (0.076, 0.004), (0, 0.004)], "SippPhotoPale", loc=(0.240, -0.195, h + 0.125), rot=(90, 0, 0), segs=28, side="up")
    b.lathe([(0.084, 0.000), (0.086, 0.007), (0.080, 0.009), (0.078, 0.004)], "BrassPin", loc=(0.240, -0.195, h + 0.125), rot=(90, 0, 0), segs=28, side="up")
    for a, r, t in ((-65, 0.040, 0.005), (30, 0.060, 0.0035)):
        b.box((t, 0.0010, r), (0.240 + r / 2 * math.sin(math.radians(a)), -0.2002, h + 0.125 + r / 2 * math.cos(math.radians(a))), "PrintDark", rot=(0, a, 0), bevel=0.0)
    for i in range(12):
        a = math.radians(30 * i)
        b.box((0.0024, 0.0008, 0.0095), (0.240 + 0.066 * math.sin(a), -0.1996, h + 0.125 + 0.066 * math.cos(a)), "PrintDark", rot=(0, 30 * i, 0), bevel=0.0)
    b.box((0.052, 0.200, 0.018), (0.410, -0.240, h + 0.010), "SippWalnut", rot=(0, 0, -24), bevel=0.007, segs=2)
    save(m, "sipp_dresser")


@model
def sipp_room_things():
    """What else is hers: a rug of rags, a chair with a dress on it, a plant, a picture of a lake. In room coordinates for x and z, through at()."""
    m = kit.Model("SippRoomThings")
    b = m.root
    at = house.at
    rng = random.Random(33)
    # The rug, along the bed. Strips as they came: his shirts, her aprons, a sheet.
    z = -4.02
    x = 2.10
    k = 0
    while x < 4.55:
        t = rng.uniform(0.020, 0.060)
        mat = ("RugPale", "RugRed", "RugPale", "RugBlue", "SippQuiltGreen", "RugPale", "SippQuiltRose")[k % 7]
        b.box((t - 0.001, 0.680 + rng.uniform(-0.008, 0.008), 0.008), at(x + t / 2, 0.004, z + rng.uniform(-0.004, 0.004)), mat, bevel=0.0022)
        x += t
        k += 1
    for end in (2.10, x):
        for i in range(24):
            s = -1 if end < 3 else 1
            b.box((0.040, 0.004, 0.003), at(end + s * 0.020, 0.0020, z - 0.330 + 0.0287 * i), "RugPale", rot=(0, 0, rng.uniform(-14, 14)), bevel=0.0)
    # The picture over the bed: a lake, a boat drawn up, the frame she had from her mother.
    px, py, pz = 3.60, 1.62, -5.258
    b.xform = Matrix.Translation(at(px, py, pz)) @ Matrix.Rotation(math.radians(0.8), 4, "Y")
    b.box((0.620, 0.024, 0.440), (0, -0.012, 0), "RadioGold", bevel=0.006, segs=2)
    b.box((0.540, 0.002, 0.360), (0, -0.0245, 0), "PuzzleSky", bevel=0.0)
    b.box((0.540, 0.0006, 0.130), (0, -0.0258, -0.115), "PuzzleSea", bevel=0.0)
    b.poly([(-0.270, -0.0263, -0.050), (0.270, -0.0263, -0.050), (0.270, -0.0263, -0.010), (0.190, -0.0263, 0.020), (0.080, -0.0263, 0.000), (-0.020, -0.0263, 0.050), (-0.120, -0.0263, 0.030), (-0.270, -0.0263, 0.070)], "SippMoss")
    b.poly([(-0.150, -0.0266, -0.130), (0.030, -0.0266, -0.150), (0.060, -0.0266, -0.118), (-0.170, -0.0266, -0.100)], "SippWalnutDark")
    b.xform = HOME
    # The chair at the foot of the bed, turned to the window, with her cardigan over its back.
    b.xform = Matrix.Translation(at(4.52, 0, -2.98)) @ Matrix.Rotation(math.radians(-122), 4, "Z")
    _arm_chair(b, "SippPaintedBlue")
    c = m.part("Cloth", weighted=False)
    c.xform = b.xform @ Matrix.Translation((0, 0.275, 0)) @ Matrix.Rotation(math.radians(180), 4, "Z")
    cloth(c, -0.200, 0.200, 0.430, 0.880, 0.0, "SippQuiltRose", 3, 0.016, 4, rows=3)
    c.xform = b.xform @ Matrix.Translation((0, 0.205, 0))
    cloth(c, -0.200, 0.200, 0.600, 0.880, 0.0, "SippQuiltRose", 3, 0.012, 6, rows=2)
    b.box((0.400, 0.075, 0.010), (0, 0.240, 0.884), "SippQuiltRose", bevel=0.004)
    b.xform = HOME
    # In the window: a geranium that has never stopped, and one cut back.
    b.xform = Matrix.Translation(at(5.31, 0.745, -3.52)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    geranium(b, 0, 0, 0, 9, 1.0, flowers=(1, 3))
    b.xform = Matrix.Translation(at(5.31, 0.745, -4.18)) @ Matrix.Rotation(math.radians(70), 4, "Z")
    geranium(b, 0, 0, 0, 27, 0.62, flowers=())
    b.xform = HOME
    save(m, "sipp_room_things")


@model
def sipp_window_flowers():
    """In the day room's windows: three pots in saucers that nobody bought together. Origin on the sill."""
    m = kit.Model("SippWindowFlowers")
    b = m.root
    geranium(b, -0.52, 0.02, 0, 14, 0.95, flowers=(0, 2))
    geranium(b, 0.05, 0.03, 0, 22, 0.70, flowers=(1,))
    # An amaryllis that is over, tied to a stick.
    b.lathe([(0, 0), (0.055, 0), (0.070, 0.105), (0.074, 0.106), (0.074, 0.118), (0.064, 0.118), (0.060, 0.104), (0, 0.102)], "SippPaintedBlue", loc=(0.56, 0.02, 0), segs=18)
    b.cyl(0.0040, 0.420, (0.545, 0.02, 0.100), "SippStraw", segs=6)
    b.tube([(0.56, 0.02, 0.100), (0.555, 0.02, 0.300), (0.540, 0.015, 0.440), (0.520, 0.010, 0.480)], 0.0085, "LeafPale", segs=8, step=0.06)
    for k in range(4):
        a = k * 1.57 + 0.4
        p = [(0.520, 0.010, 0.480), (0.520 + 0.030 * math.cos(a), 0.010 + 0.030 * math.sin(a), 0.470), (0.520 + 0.052 * math.cos(a), 0.010 + 0.048 * math.sin(a), 0.420)]
        b.tube(p, 0.0075, "SippWineWorn", segs=6, step=0.03, )
    save(m, "sipp_window_flowers")


kit.MATERIALS.update({
    "ButtonDull": ("#D98A3C", 0.0, 0.3, 1.2, 1.0),
    "AlarmGlowDay": ("#5BE06A", 0.0, 0.3, 1.6, 1.0),
    "SippShade": ("#E8C48C", 0.0, 0.9, 1.1, 1.0),
    "SippExitDim": ("#3F7A52", 0.0, 0.3, 0.8, 1.0),
    "PearlDull": ("#CFC9A6", 0.0, 0.7, 0.0, 1.0),
    "MirrorDull": ("#BFC6C8", 0.9, 0.1, 0.0, 1.0),
    "MasoniteDull": ("#7A5C3E", 0.0, 0.8, 0.0, 1.0),
    "WheelGreyDay": ("#8D8F90", 0.0, 0.6, 0.0, 1.0),
    "BottleBrown": ("#5A3318", 0.0, 0.12, 0.0, 1.0),
})

if __name__ == "__main__":
    house.run(MAKERS)
