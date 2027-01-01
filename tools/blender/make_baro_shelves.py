"""The shelves at Barometerboden, what stands on them, and the list on its nail. See tools/blender/baro_kit.py.

    blender -b --factory-startup --python tools/blender/make_baro_shelves.py

Five bays, A to E, from the curtain to the door. He numbers from the top and down, as he took the cartons up in 1994. What stands where
is written out below: nothing is scattered.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import flat, r, ring_disc, save, words, write  # noqa: E402

bk.COLOURS.update({"SeaBlue": ("#33485A", bk.CARD), "TinRed": ("#7A3427", bk.SATIN), "Board": ("#5D4430", bk.SATIN)})
Matrix = kit.Matrix
FACE, BACK, FIRST, WIDE, BAYS = 2.00, 2.39, -2.50, 0.78, "ABCDE"
PLANK, POST, UP = 0.022, 0.024, 2.66
# The top of each board, from the floor. C and D came later, from another carpenter.
OLD, NEW = [0.09, 0.44, 0.78, 1.10, 1.41, 1.70, 1.99, 2.28], [0.09, 0.40, 0.70, 0.98, 1.26, 1.54, 1.82, 2.10, 2.36]
LEVELS = {"A": OLD, "B": OLD, "C": NEW, "D": NEW, "E": [0.09, 0.46, 0.80, 1.08, 1.358, 1.66, 1.98, 2.28]}
# wide, high, deep, card
KINDS = {
    "K": (0.245, 0.240, 0.340, "Card"), "H": (0.232, 0.250, 0.320, "CardWhite"), "M": (0.200, 0.190, 0.300, "CardGrey"), "B": (0.178, 0.170, 0.280, "CardPale"), "C": (0.300, 0.220, 0.340, "CardDark"),
    "D": (0.352, 0.262, 0.350, "Card"), "L": (0.345, 0.082, 0.340, "CardPale"), "S": (0.125, 0.104, 0.250, "CardGreen"), "T": (0.150, 0.165, 0.200, "GreenBox"), "W": (0.275, 0.150, 0.330, "PineGrey"), "R": (0.250, 0.200, 0.340, "CardPale"),
}
# From the top down, in each bay from the left as one stands before it. A figure is how many lie on each other, _ is a place where something has been sold.
STANDS = {
    "A": ["D D", "K K K", "K K _ S2", "K M M", "L3 H", "C C S2", "D B B", "D D"],
    "B": ["D _ K", "K K B", "M M M", "C S2 S2 B", "W W S2", "L3 L2", "H H H", "F D"],
    "C": ["D C", "M M M", "M M _ B", "B B B B", "M _ M M", "S2 S2 S1 T T", "B L2 B", "T T S2 B", "D D"],
    "D": ["C C", "S2 S2 M M", "M M _ B", "L2 L2", "W W T", "S2 S1 S2 B", "B B _ B", "C C S2", "D R"],
    "E": ["D _ S2", "H H H", "H H _", "> S2", "T T W", "C S2 B", "W W S1", "D D"],
}


def bay(letter):
    return FIRST + WIDE * BAYS.index(letter)


def count(letter):
    return sum(int(c[1:] or 1) for row in STANDS[letter] for c in row.split() if c[0] in KINDS)


def put(b, x, y, z, yaw=0.0):
    """From here on the front of a thing is its own x, and up is z. It stands on a shelf and looks into the room."""
    b.xform = Matrix.Translation(r(x, y, z)) @ Matrix.Rotation(math.radians(-90 + yaw), 4, "Z")


def baro_shelves():
    m = kit.Model("BaroShelves")
    b = m.root
    deep = BACK - FACE
    for i in range(6):
        z = FIRST + WIDE * i
        wood = "PineOld" if i in (0, 1, 5) else "Pine"
        b.box((deep, POST, UP), r(FACE + deep / 2, UP / 2, z), wood, bevel=0.003)
        # Where he has taken hold of it on the way past.
        if 0 < i < 5:
            b.box((0.0008, POST * 0.72, 0.24), r(FACE - 0.0002, 1.18 + 0.04 * i, z), "BenchWorn", bevel=0.0)
    for letter in BAYS:
        a = bay(letter) + POST / 2
        c = a + WIDE - POST
        wood = "Pine" if letter in "CD" else "PineOld"
        for k, top in enumerate(LEVELS[letter]):
            b.box((deep - 0.004, c - a, PLANK), r(FACE + 0.002 + deep / 2, top - PLANK / 2, (a + c) / 2), wood, bevel=0.0025)
            for z in (a + 0.009, c - 0.009):
                b.box((deep - 0.05, 0.018, 0.020), r(FACE + 0.03 + deep / 2, top - PLANK - 0.010, z), "PineGrey", bevel=0.001)
        b.box((deep, c - a, 0.070), r(FACE + 0.030 + deep / 2, 0.033, (a + c) / 2), "PineGrey", bevel=0.001)
        # The letter of the bay, on a card with two tacks.
        top = min(LEVELS[letter], key=lambda y: abs(y - 1.98))
        put(b, FACE - 0.0012, top - PLANK / 2, (a + c) / 2 - 0.30, 0)
        b.box((0.050, 0.0014, 0.046), (0, 0, -0.018), "Label", rot=(0, 1.5 if letter in "AD" else -1.0, 0), bevel=0.0)
        write(b, letter, 0.034, (0, -0.0010, -0.036), "PrintDark", wide=0.14)
        for s in (-1, 1):
            b.cyl(0.0024, 0.0010, (s * 0.019, -0.0006, 0.001), "Steel", rot=(90, 0, 0), segs=8)
        b.xform = Matrix.Identity(4)
    # The wall behind them is boards: they stand on it, with a lath along the top.
    b.box((0.030, WIDE * 5, 0.060), r(BACK - 0.018, UP - 0.04, FIRST + WIDE * 2.5), "PineGrey", bevel=0.002)
    save(m, "baro_shelves")


def carton(b, code, mark, rng, seed):
    w, h, d, mat = KINDS[code]
    mark_size, at = 0.044, (rng.uniform(-0.012, 0.012), h * 0.36)
    pen = "Pencil"
    if code == "W":
        # A wooden box, open at the top, with cog wheels and springs in it.
        for s in (-1, 1):
            b.box((0.009, d, h), (s * (w / 2 - 0.0045), d / 2, h / 2), mat, bevel=0.0015)
        for y in (0.0045, d - 0.0045):
            b.box((w - 0.018, 0.009, h), (0, y, h / 2), "PineOld", bevel=0.0015)
        b.box((w - 0.018, d - 0.018, 0.006), (0, d / 2, h * 0.62), "Dark", bevel=0.0)
        for _ in range(11):
            x, y, big = rng.uniform(-w * 0.38, w * 0.38), rng.uniform(0.04, d * 0.55), rng.uniform(0.012, 0.030)
            b.cyl(big, 0.0022, (x, y, h * 0.66 + rng.uniform(0, 0.018)), rng.choice(["BrassOld", "Brass", "SteelDark", "BrassOld"]), rot=(rng.uniform(-28, 28), rng.uniform(-28, 28), 0), segs=14)
        b.box((0.070, 0.0010, 0.044), (-w * 0.18, -0.0006, h * 0.46), "Label", bevel=0.0)
        at, mark_size = (-w * 0.18, h * 0.46 - 0.015), 0.030
    elif code == "T":
        b.box((w, d, h), (0, d / 2, h / 2), mat if seed % 3 else "TinRed", bevel=0.006, segs=2)
        b.box((w + 0.003, d + 0.003, 0.022), (0, d / 2, h - 0.012), mat if seed % 3 else "TinRed", bevel=0.002)
        b.box((0.082, 0.0010, 0.050), (0, -0.0006, h * 0.44), "Label", bevel=0.0)
        at, mark_size = (0, h * 0.44 - 0.017), 0.034
    elif code == "S":
        b.box((w - 0.004, d - 0.004, h - 0.012), (0, d / 2, (h - 0.012) / 2), mat if seed % 4 else "CardGrey", bevel=0.0015)
        b.box((w, d, 0.030), (0, d / 2, h - 0.016), "CardGreen" if seed % 4 else "CardDark", bevel=0.0015)
        at, mark_size = (0, h * 0.18), 0.034
    elif code == "R":
        for i, (x, z, big) in enumerate([(-0.085, 0.037, 0.036), (-0.010, 0.034, 0.033), (0.066, 0.038, 0.037), (-0.048, 0.100, 0.034), (0.026, 0.102, 0.036), (0.098, 0.099, 0.030), (-0.012, 0.164, 0.033)]):
            back = rng.uniform(0.0, 0.03)
            b.cyl(big, d - 0.04, (x, d - 0.01 + back * 0, z), ["CardPale", "Card", "Kraft"][i % 3], rot=(90, 0, 0), segs=16)
            flat(b, ring_disc(x, z, big * 0.86, 14), 0.029, "CardDark" if i % 2 else "CardWhite")
        b.box((0.060, 0.0010, 0.038), (-0.010, 0.0275, 0.034), "Label", bevel=0.0)
        write(b, mark, 0.028, (-0.010, 0.0268, 0.021), "Pencil", wide=0.11, seed=seed)
        return h
    else:
        b.box((w, d, h), (0, d / 2, h / 2), mat, bevel=0.0025)
        if code != "L":
            b.box((0.048, d - 0.004, 0.0006), (0, d / 2, h + 0.0002), "Tape", bevel=0.0)
            b.box((0.048, 0.0006, min(0.060, h * 0.26)), (0, -0.0002, h - min(0.030, h * 0.13)), "Tape", bevel=0.0)
        if code == "K":
            words(b, "TANNHORST", 0.0165, (0, -0.0007, h * 0.655), "PrintDark", bold=True)
            b.box((0.150, 0.0004, 0.0022), (0, -0.0003, h * 0.625), "PrintDark", bevel=0.0)
        elif code == "H":
            b.box((w - 0.004, 0.0004, 0.034), (0, -0.0003, h * 0.625), "PenRed", bevel=0.0)
            words(b, "HALVTOLV", 0.0190, (0, -0.0010, h * 0.597), "Paper", bold=True)
        elif code == "M":
            words(b, "MISTLUR", 0.0190, (0, -0.0007, h * 0.62), "SeaBlue", bold=True)
        elif code == "L":
            at, mark_size = (-0.085 + rng.uniform(-0.01, 0.01), 0.024), 0.036
        elif code in "BC" and seed % 3 == 0:
            # A carton that has been another one before.
            old = "%s%d" % ("ABCDE"[(seed * 7) % 5], 3 + (seed * 5) % 19)
            write(b, old, 0.034, (0.030, -0.0007, h * 0.58), pen, wide=0.10, seed=seed)
            b.box((0.070, 0.0004, 0.0032), (0.032, -0.0009, h * 0.58 + 0.017), pen, rot=(0, -7, 0), bevel=0.0)
            at = (-0.030, h * 0.24)
    write(b, mark, mark_size, (at[0], -0.0014, at[1]), pen, wide=0.105, seed=seed)
    return h


def baro_cartons():
    m = kit.Model("BaroCartons")
    b = m.root
    rng = random.Random(1994)
    seed = 0
    for letter in BAYS:
        a = bay(letter) + POST / 2 + 0.006
        room_wide = WIDE - POST - 0.012
        tops = list(reversed(LEVELS[letter]))
        number = 0
        for k, row in enumerate(STANDS[letter]):
            codes = row.split()
            free = (tops[k - 1] - PLANK if k else 2.735) - tops[k]
            wide = sum({"_": 0.085, ">": 0.0, "F": 0.30}.get(c[0]) if c[0] in "_>F" else KINDS[c[0]][0] for c in codes)
            assert wide <= room_wide + 1e-6, (letter, k, wide)
            # They stand close, from the left; the slack is where one takes hold of them.
            slack = (room_wide - wide) / max(1, len(codes))
            z = a + rng.uniform(0.0, min(0.012, slack))
            if codes[0] == ">":
                z = a + room_wide - wide - 0.010
            for c in codes:
                if c == ">":
                    continue
                if c == "_":
                    z += 0.085 + slack
                    continue
                if c == "F":
                    # Cartons laid flat, for the next time, on their edges.
                    for i in range(9):
                        put(b, FACE + 0.030 + rng.uniform(0, 0.02), tops[k], z + 0.030 + 0.026 * i, 0)
                        b.box((0.0055, 0.33, 0.27 + rng.uniform(-0.03, 0.03)), (0, 0.17, 0.140), ["Card", "CardPale", "CardDark"][i % 3], rot=(0, 5.0, 0), bevel=0.0)
                    z += 0.30 + slack
                    continue
                w = KINDS[c[0]][0]
                y = tops[k]
                for lying in range(int(c[1:] or 1)):
                    number += 1
                    seed += 1
                    put(b, FACE + 0.022 + rng.uniform(-0.007, 0.010), y, z + w / 2, rng.uniform(-1.1, 1.1))
                    y += carton(b, c[0], "%s%d" % (letter, number), rng, seed) + 0.0008
                assert y - tops[k] < free, (letter, k, c)
                z += w + min(slack, rng.uniform(0.004, 0.030))
    b.xform = Matrix.Identity(4)
    print("cartons", {letter: count(letter) for letter in BAYS}, seed)
    save(m, "baro_cartons")


def baro_shelf_list():
    """What only he can read out in his sleep: which bay holds what. Origin at the middle, on the nail's side."""
    m = kit.Model("BaroShelfList")
    b = m.root
    b.box((0.230, 0.004, 0.320), (0, -0.003, 0), "Hardboard", bevel=0.0015)
    for k in range(3):
        b.box((0.204 - 0.002 * k, 0.0004, 0.286), (0.001 * k, -0.0054 - 0.0005 * k, -0.012), "PaperOld" if k < 2 else "Paper", rot=(0, 0.5 * (k - 1), 0), bevel=0.0)
    y = -0.0068
    b.box((0.092, 0.010, 0.026), (0, -0.010, 0.140), "SteelDark", bevel=0.003, segs=2)
    b.cyl(0.0050, 0.084, (-0.042, -0.0165, 0.146), "Steel", rot=(0, 90, 0), segs=10)
    b.lathe([(0.0060, -0.0012), (0.0074, 0), (0.0060, 0.0012), (0.0048, 0), (0.0060, -0.0012)], "Steel", loc=(0, -0.006, 0.160), rot=(90, 0, 0), segs=14)
    b.cyl(0.0022, 0.022, (0, 0.004, 0.1655), "Steel", rot=(90, 0, 0), segs=8)
    write(b, "HYLLORNA", 0.0150, (-0.088, y, 0.100), "Pencil", align="LEFT", wide=0.13)
    b.box((0.112, 0.0002, 0.0011), (-0.034, y, 0.095), "Pencil", rot=(0, -0.8, 0), bevel=0.0)
    holds = {"A": ["GÖKUR", "VÄGGUR, LOD"], "B": ["GÖKUR, KÖKSUR", "SMÅTT NEDANFÖR"], "C": ["BAROMETRAR", "GLAS, NYCKLAR"], "D": ["SKEPPSUR", "PENDLAR LÄNGST NER"], "E": ["KÖKSUR", "SKRUV, FJÄDRAR"]}
    for i, letter in enumerate(BAYS):
        z = 0.070 - 0.0385 * i
        write(b, letter, 0.0170, (-0.088, y, z - 0.004), "Pencil", align="LEFT", wide=0.13)
        write(b, "1-%d" % count(letter), 0.0110, (-0.068, y, z), "Pencil", align="LEFT", wide=0.13)
        for j, line in enumerate(holds[letter]):
            write(b, line, 0.0092, (-0.030, y, z + 0.002 - 0.0150 * j), "Pencil", align="LEFT", wide=0.13)
    write(b, "NYTT NUMMER: STRYK DET GAMLA", 0.0072, (-0.088, y, -0.142), "PenBlue", align="LEFT", wide=0.14)
    # A pencil on a string, sharpened with a knife.
    b.tube([(0.036, -0.012, 0.146), (0.060, -0.013, 0.120), (0.100, -0.010, 0.060), (0.112, -0.009, -0.020), (0.110, -0.009, -0.058)], 0.0008, "String", segs=5, step=0.02)
    b.cyl(0.0036, 0.094, (0.109, -0.0095, -0.152), "RedPaint", rot=(0, 1.2, 0), segs=6)
    b.lathe([(0, -0.016), (0.0012, -0.012), (0.0036, 0)], "Pine", loc=(0.109, -0.0095, -0.152), rot=(0, 1.2, 0), segs=6)
    save(m, "baro_shelf_list")


bk.run([baro_shelves, baro_cartons, baro_shelf_list])
