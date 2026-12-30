"""What stood in the rooms of Dygnsdata AB and has a number on it now: desks, chairs, the rota, the safe, the rack.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_auction_things.py
ONLY=auction_desk,auction_phone does only those. The materials are written by make_auction.py.

The origin is at the bottom in the middle and the front faces -Y, unless the text of a model says something else.
The lots by number: 1 whiteboard, 2 coat stand, 3 and 4 filing cabinets, 5 to 7 desks, 8 chairs, 9 screens, 10 clock,
11 yucca, 12 rack, 13 battery box, 14 the loose door, 15 cooler, 16 fridge, 17 carton of keyboards, 18 blinds, 19 safe,
20 telephone. 21 to 25 are in make_auction_lots.py. The numbers themselves are written by tools/godot/build_auction.gd.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import make_sawmill as saw  # noqa: E402
from make_auction import HOME, make, save  # noqa: E402
from make_clinic import fillet, ribbon, rod, rounded, scuffs  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

MAKERS = []


def model(function):
    MAKERS.append(function)
    return function


def flat_paper(p, w, d, loc, yaw, mat="CopyPaper"):
    p.box((w, d, 0.0004), loc, mat, rot=(0, 0, yaw), bevel=0.0)


# ------------------------------------------------------------------------ what they worked at
def t_legs(b, w, d, h, mat="AucLeg"):
    for s in (-1, 1):
        x = s * (w / 2 - 0.16)
        rounded(b, (0.055, d - 0.10, 0.030), (x, 0.0, 0.028), mat, r=0.010, steps=2, cells=1)
        b.box((0.050, 0.090, h - 0.075), (x, 0.06, 0.040 + (h - 0.075) / 2), mat, bevel=0.006, segs=2)
        b.box((0.050, d - 0.20, 0.030), (x, 0.0, h - 0.045), mat, bevel=0.004)
        for y in (-1, 1):
            b.cyl(0.018, 0.014, (x, y * (d / 2 - 0.09), 0.0), "RubberBlack", segs=12)
    b.box((w - 0.37, 0.030, 0.050), (0, 0.10, h - 0.060), mat, bevel=0.004)


@model
def auction_desk():
    """1.6 by 0.8 in birch laminate, from the good years. Its back (+Y) is what stood against another desk."""
    m = kit.Model("AuctionDesk")
    b = m.root
    w, d, h, t = 1.6, 0.8, 0.72, 0.025
    b.box((w, d, t), (0, 0, h - t / 2), "AucBirch", bevel=0.0012)
    for s in (-1, 1):
        b.box((w, 0.003, t - 0.001), (0, s * (d / 2 + 0.0008), h - t / 2), "AucBirch", bevel=0.001)
        b.box((0.003, d, t - 0.001), (s * (w / 2 + 0.0008), 0, h - t / 2), "AucBirch", bevel=0.001)
    # The edging has let go at one corner, and the chipboard shows.
    e, z = w / 2, h - t / 2
    b.box((0.135, 0.0040, t - 0.003), (e - 0.075, -d / 2 - 0.0009, z), "AucChipEdge", bevel=0.0)
    ribbon(b, [(e - 0.14, -d / 2 - 0.002, z), (e - 0.09, -d / 2 - 0.006, z - 0.001), (e - 0.04, -d / 2 - 0.020, z - 0.004), (e - 0.005, -d / 2 - 0.045, z - 0.010)], (t,) * 4, "AucBirch", (0, 0, 1))
    t_legs(b, w, d, h)
    # The hole for the cables with half of its lid, and the tray below with an extension block nobody unscrewed.
    b.cyl(0.032, 0.0012, (0.52, 0.31, h - 0.0008), "PortCavity", segs=24)
    b.lathe([(0.030, 0.0004), (0.034, 0.0016), (0.040, 0.0010), (0.0405, 0.0)], "AucDark", loc=(0.52, 0.31, h), segs=24, side="up")
    b.poly([(0.52 + 0.030 * math.cos(a), 0.31 + 0.030 * math.sin(a), h + 0.0009) for a in [math.radians(20 + 180 * k / 10) for k in range(11)]], "AucDark")
    for y in (0.26, 0.355):
        b.box((1.0, 0.002, 0.045), (0, y, h - 0.095), "AucGalv", bevel=0.0)
    b.box((1.0, 0.095, 0.002), (0, 0.3075, h - 0.117), "AucGalv", bevel=0.0)
    b.box((0.30, 0.048, 0.040), (-0.18, 0.305, h - 0.095), "StripWhite", bevel=0.004)
    b.tube([(-0.33, 0.305, h - 0.095), (-0.42, 0.30, h - 0.10), (-0.47, 0.33, h - 0.15), (-0.48, 0.355, h - 0.35), (-0.46, 0.37, 0.12), (-0.36, 0.34, 0.012), (-0.20, 0.28, 0.006), (-0.12, 0.31, 0.006)], 0.0042, "CordWhite", segs=7, step=0.03)
    for x in (0.30, 0.41):      # two ties cut open, still in place
        b.tube([(x, 0.27, h - 0.118), (x + 0.004, 0.24, h - 0.135), (x + 0.010, 0.225, h - 0.118)], 0.0012, "BlackPlastic", segs=4, step=0.02)
    b.lathe([(0.041, 0.0001), (0.042, 0.00025), (0.0445, 0.00025), (0.0455, 0.0001)], "CoffeeStain", loc=(0.38, -0.17, h), segs=30, side="up")
    save(m, "auction_desk")


@model
def auction_desk_grey():
    """The oldest one, 1.4 by 0.75, grey laminate with a pedestal. The lowest drawer is missing and the lock is drilled."""
    m = kit.Model("AuctionDeskGrey")
    b = m.root
    w, d, h, t = 1.4, 0.75, 0.72, 0.028
    b.box((w, d, t), (0, 0, h - t / 2), "AucGrey", bevel=0.004, segs=2)
    b.box((w + 0.002, d + 0.002, 0.014), (0, 0, h - t / 2), "AucEdge", bevel=0.002)
    for y in (-0.30, 0.30):
        b.box((0.040, 0.040, h - t), (-0.62, y, (h - t) / 2), "AucLeg", bevel=0.004)
        b.cyl(0.024, 0.012, (-0.62, y, 0.0), "RubberBlack", segs=12)
    b.box((0.040, 0.56, 0.040), (-0.62, 0, h - t - 0.025), "AucLeg", bevel=0.003)
    b.box((0.86, 0.016, 0.34), (-0.19, 0.33, h - t - 0.17), "AucGrey", bevel=0.002)
    # Pedestal
    px, pw, pd = 0.45, 0.42, 0.66
    for s in (-1, 1):
        b.box((0.016, pd, h - t - 0.04), (px + s * (pw / 2 - 0.008), 0.0, 0.04 + (h - t - 0.04) / 2), "AucGrey", bevel=0.001)
    b.box((pw - 0.03, 0.012, h - t - 0.04), (px, pd / 2 - 0.006, 0.04 + (h - t - 0.04) / 2), "AucGrey", bevel=0.0)
    b.box((pw - 0.03, pd - 0.02, 0.014), (px, 0, 0.047), "AucGrey", bevel=0.0)
    b.box((pw - 0.02, pd - 0.06, 0.04), (px, 0.01, 0.020), "AucEdge", bevel=0.0)
    for k, (z, high) in enumerate(((0.610, 0.125), (0.480, 0.125), (0.350, 0.125))):
        out = (0.0, 0.055, 0.0)[k]
        b.box((pw - 0.008, 0.016, high), (px, -pd / 2 - 0.004 - out, z), "AucGrey", bevel=0.002)
        b.box((0.12, 0.008, 0.012), (px, -pd / 2 - 0.016 - out, z + 0.030), "AucEdge", bevel=0.003)
        if out:
            for s in (-1, 1):
                b.box((0.010, 0.30, 0.08), (px + s * 0.17, -pd / 2 + 0.10, z - 0.01), "AucLeg", bevel=0.0)
            b.box((0.34, 0.30, 0.004), (px, -pd / 2 + 0.10, z - 0.045), "AucLeg", bevel=0.0)
    for s in (-1, 1):
        b.box((0.004, pd - 0.06, 0.020), (px + s * (pw / 2 - 0.019), 0.0, 0.17), "AucGalv", bevel=0.0)
    b.box((pw - 0.034, pd - 0.03, 0.002), (px, 0.0, 0.281), "PortCavity", bevel=0.0)
    b.cyl(0.0075, 0.002, (px + 0.15, -pd / 2 - 0.0115, 0.648), "HandleAlu", rot=(90, 0, 0), segs=14)
    b.cyl(0.0045, 0.0024, (px + 0.15, -pd / 2 - 0.0117, 0.648), "PortCavity", rot=(90, 0, 0), segs=10)
    scuffs(b, 23, 9, px - 0.18, px + 0.18, 0.30, 0.41, -pd / 2 - 0.0125)
    b.box((0.21, 0.17, 0.0003), (0.16, -0.14, h + 0.0001), "GuardGrey", rot=(0, 0, 4), bevel=0.0)      # paler, where a mouse mat was glued
    save(m, "auction_desk_grey")


@model
def auction_chair():
    """What visitors sat on, and can be piled: bent tube, a seat and a back in cloth."""
    m = kit.Model("AuctionChair")
    b = m.root
    for s in (-1, 1):
        x = s * 0.225
        rod(b, [(x + s * 0.020, -0.225, 0.008), (x, -0.205, 0.43), (x, 0.13, 0.445), (x - s * 0.004, 0.215, 0.60), (x - s * 0.008, 0.245, 0.82)], 0.0100, "Chrome", bend=0.045, segs=8)
        rod(b, [(x + s * 0.020, 0.245, 0.008), (x + s * 0.006, 0.10, 0.40), (x, 0.03, 0.436)], 0.0100, "Chrome", bend=0.03, segs=8)
        for y in (-0.226, 0.246):
            b.cyl(0.0135, 0.022, (x + s * 0.020, y, 0.0), "RubberBlack", segs=8)
    b.tube([(-0.225, -0.13, 0.428), (0.225, -0.13, 0.428)], 0.008, "Chrome", segs=8, smooth=False)
    rounded(b, (0.445, 0.430, 0.048), (0, -0.005, 0.470), "AucCloth", rot=(-3, 0, 0), r=0.020, crown=0.010, sag=0.014, steps=2, cells=4)
    b.box((0.40, 0.38, 0.012), (0, -0.005, 0.442), "AucDark", rot=(-3, 0, 0), bevel=0.003)
    # The back bends round whoever sits there.
    front, back = [], []
    us = [k / 4 - 1 for k in range(9)]
    for j in range(6):
        t = j / 5
        z, y = 0.635 + 0.235 * t, 0.222 + 0.036 * t
        wide = 0.215 - 0.018 * (max(0.0, abs(t - 0.5) * 2 - 0.7) / 0.3) ** 2
        front.append([(wide * u, y - 0.032 + 0.030 * u * u - 0.006 * math.sin(math.pi * t), z) for u in us])
        back.append([(wide * u, y + 0.006 + 0.030 * u * u, z) for u in us])
    saw.grid(b, front, "AucCloth")
    saw.grid(b, [r[::-1] for r in back], "AucDark")

    def rim(rows):
        return rows[0] + [r[-1] for r in rows[1:]] + rows[-1][::-1][1:] + [r[0] for r in rows[::-1][1:]]
    saw.grid(b, [rim(front), rim(back)], "AucCloth", both=True)
    save(m, "auction_chair")


@model
def auction_whiteboard():
    """Lot 1, 1.5 by 1.0. Black tape for the lines, because it has been the same table for nine years. Back at y = 0, origin in the middle."""
    m = kit.Model("AuctionWhiteboard")
    b = m.root
    w, h = 1.5, 1.0
    b.box((w - 0.02, 0.012, h - 0.02), (0, -0.007, 0), "AucBoard", bevel=0.0)
    for s in (-1, 1):
        b.box((w - 0.05, 0.020, 0.022), (0, -0.010, s * (h / 2 - 0.011)), "HandleAlu", bevel=0.003)
        b.box((0.022, 0.020, h - 0.05), (s * (w / 2 - 0.011), -0.010, 0), "HandleAlu", bevel=0.003)
        for q in (-1, 1):
            b.box((0.036, 0.023, 0.036), (s * (w / 2 - 0.018), -0.0112, q * (h / 2 - 0.018)), "PhoneGrey", bevel=0.005, segs=2)
    f = -0.0133
    # Lines: 12 weeks after a wider column, four rows under the numbers of the weeks. One tape is loose.
    left, right = -0.715, 0.715
    for k in range(13):
        x, short = -0.545 + 0.105 * k, k == 9
        b.box((0.0030, 0.0003, 0.620 if short else 0.705), (x + 0.0006 * math.sin(k * 2.1), f, -0.0525 + (0.0425 if short else 0.0)), "AucLineTape", rot=(0, 0.12 * math.sin(k * 1.7), 0), bevel=0.0)
    ribbon(b, [(0.400, f, -0.318), (0.402, f - 0.006, -0.345), (0.409, f - 0.018, -0.366), (0.421, f - 0.022, -0.390)], (0.003,) * 4, "AucLineTape", (1, 0, 0))
    for k, z in enumerate((0.300, 0.215, 0.060, -0.095, -0.250, -0.405)):
        b.box((right - left, 0.0003, 0.0030), (0, f, z), "AucLineTape", rot=(0, 0.10 * math.sin(k * 3.1), 0), bevel=0.0)
    # What nine autumns have left in the white: older letters that were never quite rubbed out.
    rng = random.Random(8)
    for _ in range(34):
        c, r = rng.randrange(12), rng.randrange(4)
        b.text(rng.choice(("PO", "LE", "JO", "MA", "TK")), 0.040, (-0.4925 + 0.105 * c + rng.uniform(-0.01, 0.01), f + 0.0002, (0.1375, -0.0175, -0.1725, -0.3275)[r] + rng.uniform(-0.03, 0.03)), "AucGhostInk", rot=(0, rng.uniform(-6, 6), 0))
    # The shelf: a sponge, a pen without a cap, two caps without pens.
    low = -h / 2
    b.box((0.42, 0.055, 0.004), (0.40, -0.045, low - 0.002), "HandleAlu", bevel=0.001)
    b.box((0.42, 0.004, 0.014), (0.40, -0.072, low + 0.004), "HandleAlu", bevel=0.001)
    b.box((0.110, 0.040, 0.026), (0.28, -0.042, low + 0.013), "AucWaste", rot=(0, 0, 4), bevel=0.004)
    b.cyl(0.0085, 0.115, (0.40, -0.044, low + 0.0085), "PenWhite", rot=(0, 90, 6), segs=12)
    b.cyl(0.0030, 0.012, (0.390, -0.045, low + 0.0085), "PrintDark", rot=(0, 90, 6), segs=8)
    for x, mat in ((0.556, "PrintRed"), (0.583, "PenBlue")):
        b.cyl(0.0092, 0.036, (x, -0.050, low), mat, segs=12, bevel=0.002)
    # Magnets, one with the corner of a paper under it.
    for x, z, mat in ((0.020, 0.468, "PrintRed"), (0.62, 0.42, "PenBlue"), (0.655, 0.375, "PrintDark"), (-0.105, 0.462, "PrintDark")):
        b.cyl(0.0125, 0.007, (x, f, z), mat, rot=(90, 0, 0), segs=16, bevel=0.0015)
    b.poly([(0.595, f - 0.0004, 0.428), (0.612, f - 0.0010, 0.398), (0.634, f - 0.0004, 0.406), (0.640, f - 0.0004, 0.432)], "CopyPaper")
    save(m, "auction_whiteboard")


@model
def auction_phone():
    """Lot 20, the support telephone. The receiver lies beside it, so that it will be quiet."""
    m = kit.Model("AuctionPhone")
    b = m.root
    rounded(b, (0.185, 0.205, 0.040), (0, 0, 0.034), "AucPhone", rot=(9, 0, 0), r=0.010, steps=2, cells=1)
    b.box((0.16, 0.15, 0.020), (0, 0.010, 0.010), "AucPhone", bevel=0.004)
    b.xform = kit._matrix((0, 0, 0.0545), (9, 0, 0))
    b.box((0.052, 0.185, 0.006), (-0.060, 0, 0.0), "AucPhone", bevel=0.002)          # where the receiver ought to lie
    for y in (0.062, -0.066):
        rounded(b, (0.046, 0.046, 0.014), (-0.060, y, 0.002), "AucPhone", r=0.006, sag=0.008, steps=2, cells=3)
    b.box((0.010, 0.006, 0.010), (-0.060, 0.030, 0.007), "PhoneGrey", bevel=0.002)
    b.box((0.095, 0.034, 0.002), (0.034, 0.066, 0.0005), "KvittaLcd", bevel=0.0)
    for r in range(4):
        for c in range(3):
            b.box((0.0135, 0.0105, 0.005), (0.002 + 0.019 * c, 0.018 - 0.0165 * r, 0.0016), "PhoneGrey", bevel=0.0016)
            b.text("123456789*0#"[r * 3 + c], 0.0062, (0.002 + 0.019 * c, 0.018 - 0.0165 * r, 0.0043), "PrintDark", rot=(-90, 0, 0))
    for r in range(5):
        b.box((0.024, 0.0085, 0.004), (0.070, 0.022 - 0.0145 * r, 0.0014), "PhoneGrey" if r else "PrintRed", bevel=0.0012)
    b.box((0.090, 0.012, 0.0004), (0.034, 0.041, 0.0002), "StickerWhite", bevel=0.0)
    b.text("SUPPORT DYGNET RUNT", 0.0062, (0.034, 0.041, 0.0006), "PrintDark", rot=(-90, 0, 0))
    # The receiver on its back.
    b.xform = kit._matrix((0.205, -0.045, 0.0), (0, 0, 28))
    rounded(b, (0.040, 0.205, 0.022), (0, 0, 0.0135), "AucPhone", r=0.008, steps=2, cells=3)
    for y in (0.078, -0.080):
        rounded(b, (0.050, 0.050, 0.024), (0, y, 0.026), "AucPhone", r=0.010, sag=0.003, steps=2, cells=3)
        for k in range(7):
            a, r = k * 1.047, 0.0 if k == 6 else 0.009
            b.cyl(0.0014, 0.0006, (r * math.cos(a), y + r * math.sin(a), 0.0365), "PortCavity", segs=6)
    b.xform = HOME
    # The curly cord.
    path = fillet([(-0.085, -0.085, 0.022), (-0.105, -0.150, 0.010), (0.02, -0.190, 0.010), (0.150, -0.185, 0.010), (0.232, -0.155, 0.014)], 0.05, 6)
    points, along = [], 0.0
    for a, e in zip(path[:-1], path[1:]):
        n = max(1, int((e - a).length / 0.0019))
        d = (e - a).normalized()
        side = Vector((-d.y, d.x, 0)).normalized()
        for k in range(n):
            along += (e - a).length / n
            q = along / 0.0080 * 2 * math.pi
            points.append(a + (e - a) * k / n + side * 0.0058 * math.cos(q) + Vector((0, 0, 0.0058 * math.sin(q))))
    b.tube(points, 0.0015, "AucPhone", segs=4, smooth=False)
    b.tube([(0.03, 0.105, 0.012), (0.05, 0.14, 0.004), (0.12, 0.150, 0.004), (0.24, 0.145, 0.004), (0.36, 0.155, 0.004)], 0.0019, "FibreGreyDark", segs=6, step=0.02)
    save(m, "auction_phone")


@model
def auction_letters():
    """Envelopes with windows, as they fell through the slot, and what a boot has done to the top ones."""
    m = kit.Model("AuctionLetters")
    b = m.root
    rng = random.Random(19)
    z = 0.0006
    spots = [(rng.gauss(0, 0.13), rng.gauss(0, 0.10), rng.uniform(-75, 75)) for _ in range(23)]
    spots[-1], spots[-2], spots[-3] = (0.02, -0.05, 12), (-0.15, 0.02, -38), (0.14, 0.06, 61)
    for k, (x, y, yaw) in enumerate(spots):
        wide, high = (0.229, 0.162) if k % 5 == 0 else (0.220, 0.110)
        near = math.hypot(x, y) < 0.17
        z += rng.uniform(0.0008, 0.0022) if near else 0.0
        mat = ("PaperGloss", "CopyPaper", "PaperShade", "PaperGloss", "CarbonYellow")[k % 5]
        b.xform = kit._matrix((x, y, z if near else 0.0012 + 0.0004 * k), (rng.uniform(-1.6, 1.6), rng.uniform(-1.6, 1.6), yaw))
        b.box((wide, high, 0.0014), (0, 0, 0), mat, bevel=0.0004)
        if k % 6 == 3:          # with the back up
            for s in (-1, 1):
                b.box((0.115, 0.0006, 0.0002), (s * 0.052, 0.018, 0.0009), "PaperShade", rot=(0, 0, s * 27), bevel=0.0)
            continue
        left = -wide / 2 + 0.020 if k % 2 else wide / 2 - 0.105
        b.box((0.085, 0.036, 0.0002), (left + 0.0425, -high / 2 + 0.042, 0.0008), "PaperShade", bevel=0.0)
        for q in range(3):
            b.box((0.050 - 0.012 * q, 0.0016, 0.0001), (left + 0.031 - 0.006 * q, -high / 2 + 0.050 - 0.007 * q, 0.00098), "NewsInk", bevel=0.0)
        b.box((0.022, 0.012, 0.0002), (wide / 2 - 0.021, high / 2 - 0.016, 0.0008), ("PrintRed", "PenBlue", "FormGreen")[k % 3], bevel=0.0)
        if k % 4 == 1:
            b.text("PÅMINNELSE", 0.0085, (-0.045, high / 2 - 0.017, 0.0010), "PrintRed", rot=(-90, 0, 0), bold=True)
    # The sole of a boot, wet on the way in.
    b.xform = kit._matrix((0.0, -0.03, z + 0.0014), (0, 0, 24))
    for k in range(11):
        t = k / 10
        half = 0.044 * math.sin(math.pi * min(1.0, 0.16 + 0.80 * t)) ** 0.6 * (0.78 if 0.32 < t < 0.52 else 1.0)
        if k == 4:
            continue
        for s in (-1, 1):
            b.box((half * 0.86, 0.0085, 0.0001), (s * half * 0.5, -0.135 + 0.27 * t, 0.0), "DustGrey", rot=(0, 0, s * 13), bevel=0.0)
    b.xform = HOME
    save(m, "auction_letters")


# ------------------------------------------------------------------------ the evening itself
@model
def auction_pallet():
    """120 by 80, 14.4 high, and nothing on it but somebody's shoes. Long side along X."""
    m = kit.Model("AuctionPallet")
    b = m.root
    rng = random.Random(4)
    for y, wide in ((-0.3275, 0.145), (-0.185, 0.100), (0.0, 0.145), (0.187, 0.100), (0.3275, 0.145)):
        b.box((1.2, wide, 0.022), (rng.uniform(-0.002, 0.002), y, 0.133), "AucPalletNew" if y == 0.187 else "AucPallet", rot=(rng.uniform(-0.4, 0.4), 0, rng.uniform(-0.2, 0.2)), bevel=0.0025)
        for x in (-0.53, 0.0, 0.53):
            for dx, dy in ((-0.02, -0.028), (0.025, 0.03)):
                b.cyl(0.0042, 0.0006, (x + dx, y + dy * wide / 0.145, 0.1442), "RustRing", segs=8)
    for x in (-0.5275, 0.0, 0.5275):
        b.box((0.80, 0.145, 0.022), (x, 0, 0.111), "AucPallet", rot=(0, 0, 90), bevel=0.0025)
        for y, wide in ((-0.350, 0.100), (0.0, 0.145), (0.350, 0.100)):
            b.box((0.145, wide, 0.078), (x + rng.uniform(-0.004, 0.004), y, 0.061), "AucChipEdge" if (x > 0.5 and y < -0.3) else "AucPallet", rot=(0, 0, rng.uniform(-1.5, 1.5)), bevel=0.004)
    for y, wide in ((-0.350, 0.100), (0.0, 0.145), (0.350, 0.100)):
        b.box((1.2, wide, 0.022), (0, y, 0.011), "AucPallet", bevel=0.0025)
    # A board that has split, and the staples that held a paper.
    b.box((0.30, 0.0016, 0.0005), (0.42, -0.305, 0.1443), "PortCavity", rot=(0, 0, 2.5), bevel=0.0)
    for s in (-1, 1):
        b.cyl(0.0006, 0.004, (-0.41 + s * 0.005, -0.3985, 0.118), "BareZinc", rot=(90, 0, 0), segs=5)
    b.box((0.034, 0.0004, 0.021), (-0.402, -0.4006, 0.110), "CopyPaper", rot=(0, 9, 0), bevel=0.0)
    save(m, "auction_pallet")


@model
def auction_table():
    """The clerk's: the sort that is folded and carried under one arm. 122 by 61, 73.5 high."""
    m = kit.Model("AuctionTable")
    b = m.root
    h = 0.735
    rounded(b, (1.22, 0.61, 0.044), (0, 0, h - 0.022), "AucFoldTop", r=0.016, steps=3, cells=2)
    for s in (-1, 1):
        x = s * 0.44
        for y in (-0.215, 0.215):
            rod(b, [(x, y, h - 0.050), (x, y, 0.020)], 0.0125, "AucLeg", segs=10)
            b.cyl(0.0165, 0.028, (x, y, 0.0), "RubberBlack", segs=12, bevel=0.003)
        rod(b, [(x, -0.215, 0.15), (x, 0.215, 0.15)], 0.0095, "AucLeg", segs=8)
        rod(b, [(x, -0.215, h - 0.055), (x, 0.215, h - 0.055)], 0.0110, "AucLeg", segs=8)
        rod(b, [(x, 0.0, 0.150), (x - s * 0.010, 0.0, 0.33), (x - s * 0.25, 0.0, h - 0.050)], 0.0060, "AucGalv", bend=0.02, segs=6)
    save(m, "auction_table")


@model
def auction_table_things():
    """On the clerk's table: a cash box, a receipt book, the list, a roll of stickers, a calculator and cards with numbers.
    The clerk sits at -Y, so that everything is turned that way. Origin on the table top."""
    m = kit.Model("AuctionTableThings")
    b = m.root
    b.xform = kit._matrix((-0.40, -0.06, 0), (0, 0, -8))
    b.box((0.300, 0.220, 0.072), (0, 0, 0.036), "AucSafe", bevel=0.004, segs=2)
    b.box((0.302, 0.012, 0.150), (0, 0.128, 0.140), "AucSafe", rot=(-14, 0, 0), bevel=0.003)
    b.box((0.286, 0.206, 0.002), (0, 0, 0.0725), "PortCavity", bevel=0.0)
    for k in range(5):
        b.box((0.0025, 0.200, 0.006), (-0.143 + 0.0715 * k, 0, 0.0755), "AucGrey", bevel=0.0)
    for k, (x, mat) in enumerate(((-0.107, "CardMint"), (-0.036, "StampRust"), (0.036, "PaperOld"), (0.107, "PaperShade"))):
        for q in range(3 if k != 3 else 1):
            b.box((0.060, 0.120, 0.0008), (x, 0.030 + 0.002 * q, 0.0740 + 0.0009 * q), mat, rot=(0, 0, 2 * q - 2), bevel=0.0)
    # The list of lots on a clipboard: lines, and ticks down to twenty.
    b.xform = kit._matrix((0.05, -0.08, 0.001), (0, 0, -4))
    b.box((0.228, 0.318, 0.003), (0, 0, 0.0015), "Hardboard", bevel=0.001)
    for q in range(3):
        flat_paper(b, 0.210, 0.297, (0.001 * q, -0.006, 0.0034 + 0.0005 * q), 0.6 * q)
    b.text("DYGNSDATA AB I KONKURS", 0.0095, (0.0, 0.118, 0.0050), "PrintDark", rot=(-90, 0, 0), bold=True)
    for q in range(25):
        y = 0.100 - 0.0092 * q
        long = 0.050 + 0.045 * abs(math.sin(q * 2.3))
        b.text(str(q + 1), 0.0060, (-0.090, y, 0.0050), "PrintDark", rot=(-90, 0, 0))
        b.box((long, 0.0014, 0.0001), (-0.075 + long / 2, y, 0.0050), "NewsGrey", bevel=0.0)
        if q < 20:
            b.box((0.011, 0.0011, 0.0001), (0.082, y, 0.0051), "PencilRed", rot=(0, 0, 50 + 8 * math.sin(q)), bevel=0.0)
    b.box((0.060, 0.022, 0.012), (0, 0.150, 0.007), "HandleAlu", bevel=0.003)
    # Receipts, and a pen.
    b.xform = kit._matrix((0.31, -0.10, 0.0), (0, 0, 5))
    b.box((0.110, 0.200, 0.014), (0, 0, 0.007), "PaperEdge", bevel=0.001)
    flat_paper(b, 0.108, 0.198, (0, 0, 0.0146), 0, "PaperGloss")
    for q in range(7):
        b.box((0.090, 0.0006, 0.0001), (0, 0.050 - 0.018 * q, 0.0150), "NewsGrey", bevel=0.0)
    b.text("KVITTO", 0.0095, (-0.024, 0.076, 0.0150), "PrintDark", rot=(-90, 0, 0), bold=True)
    b.xform = HOME
    b.cyl(0.0040, 0.140, (0.225, -0.13, 0.0045), "PenBlue", rot=(0, 90, 67), segs=10)
    # A roll of yellow stickers: what is left of a hundred.
    b.lathe([(0.020, 0), (0.046, 0), (0.046, 0.052), (0.020, 0.052), (0.020, 0)], "AucSticker", loc=(-0.17, 0.20, 0), segs=30)
    ribbon(b, [(-0.216, 0.205, 0.026), (-0.225, 0.240, 0.026), (-0.260, 0.262, 0.026), (-0.300, 0.258, 0.026)], (0.052,) * 4, "AucSticker", (0, 0, 1))
    b.xform = kit._matrix((0.225, 0.16, 0.0), (3, 0, -11))
    b.box((0.070, 0.125, 0.016), (0, 0, 0.012), "KvittaDark", bevel=0.004)
    b.box((0.054, 0.020, 0.0010), (0, 0.040, 0.0203), "KvittaLcd", bevel=0.0)
    for r in range(5):
        for c in range(4):
            b.box((0.0105, 0.0090, 0.003), (-0.0215 + 0.0143 * c, 0.016 - 0.0148 * r, 0.0208), "KeyStop" if (r, c) == (0, 3) else "KvittaGrey", bevel=0.001)
    b.xform = HOME
    # Cards for those who bid, with numbers as tall as a hand.
    for q in range(6):
        b.box((0.148, 0.210, 0.0016), (0.500 - 0.003 * q, 0.10 - 0.004 * q, 0.0010 + 0.0017 * q), "PaperGloss", rot=(0, 0, 8 - 3 * q), bevel=0.0)
    b.text("31", 0.105, (0.485, 0.080, 0.0106), "PrintDark", rot=(-90, 0, -7), bold=True)
    save(m, "auction_table_things")


@model
def auction_sticker():
    """The yellow number, 74 by 52, with one corner that did not take. Back at y = 0; what is on it is written by the builder."""
    m = kit.Model("AuctionSticker")
    kit.sheet(m.root, 0.074, 0.052, lambda u, v: 0.0004 + 0.0055 * max(0.0, u + v - 1.55) ** 1.6, "AucSticker", nx=5, ny=4)
    save(m, "auction_sticker")


@model
def auction_frame():
    """A frame for A3 with a sheet in it, 32 by 44.5 cm. The middle is at the origin and the back at y = 0."""
    m = kit.Model("AuctionFrame")
    b = m.root
    w, h = 0.320, 0.445
    b.box((w - 0.01, 0.004, h - 0.01), (0, -0.004, 0), "PaperGloss", bevel=0.0)
    for s in (-1, 1):
        b.box((w, 0.016, 0.012), (0, -0.008, s * (h / 2 - 0.006)), "HandleAlu", bevel=0.0015)
        b.box((0.012, 0.016, h - 0.024), (s * (w / 2 - 0.006), -0.008, 0), "HandleAlu", bevel=0.0015)
    save(m, "auction_frame")


# ------------------------------------------------------------------------ the corner with the sink
@model
def auction_kitchen():
    """1.86 m of it. Left end at x = 0, back at y = 0. A sink, cupboards above, a hole on the right where the fridge goes."""
    m = kit.Model("AuctionKitchen")
    b = m.root
    w, d, h = 1.86, 0.60, 0.90
    sx, sy, bw, bd = 0.235, -0.31, 0.34, 0.36         # the bowl
    top = (h - 0.015, 0.030)
    for x0, x1, y0, y1 in ((0.0, sx - bw / 2, -d - 0.02, 0), (sx + bw / 2, w, -d - 0.02, 0), (sx - bw / 2, sx + bw / 2, -d - 0.02, sy - bd / 2), (sx - bw / 2, sx + bw / 2, sy + bd / 2, 0)):
        b.box((x1 - x0, y1 - y0, top[1]), ((x0 + x1) / 2, (y0 + y1) / 2, top[0]), "AucWorktop", bevel=0.0)
    b.box((w, 0.004, 0.030), (w / 2, -d - 0.021, top[0]), "AucEdge", bevel=0.001)
    for x in (0.009, 0.80, 1.231, w - 0.009):
        b.box((0.018, d - 0.02, h - 0.03), (x, -(d - 0.02) / 2, (h - 0.03) / 2), "AucKitchen", bevel=0.001)
    b.box((1.22, 0.02, 0.12), (0.62, -d + 0.08, 0.06), "AucEdge", bevel=0.0)
    for k in range(2):
        cx, tilt = 0.205 + 0.396 * k, 1.2 if k else 0.0           # one hinge has given up
        b.box((0.390, 0.018, h - 0.165), (cx, -d + 0.010, 0.125 + (h - 0.165) / 2 - (0.004 if k else 0)), "AucKitchen", rot=(0, tilt, 0), bevel=0.003)
        b.box((0.100, 0.016, 0.010), (cx + (0.11 if k == 0 else -0.11), -d - 0.006, h - 0.105), "HandleAlu", rot=(0, tilt, 0), bevel=0.003)
    z = h - 0.035
    for high in (0.140, 0.140, 0.140, 0.300):
        z -= high + 0.004
        b.box((0.424, 0.018, high), (1.018, -d + 0.010, z + high / 2), "AucKitchen", bevel=0.003)
        b.box((0.100, 0.016, 0.010), (1.018, -d - 0.006, z + high - 0.035), "HandleAlu", bevel=0.003)
    # The sink: a steel sheet round one bowl, grooves beside it, the tap, a cloth that has dried as it hung.
    for x0, x1, y0, y1 in ((0.02, sx - bw / 2, -0.56, -0.06), (sx + bw / 2, 0.79, -0.56, -0.06), (sx - bw / 2, sx + bw / 2, -0.56, sy - bd / 2), (sx - bw / 2, sx + bw / 2, sy + bd / 2, -0.06)):
        b.box((x1 - x0, y1 - y0, 0.004), ((x0 + x1) / 2, (y0 + y1) / 2, h + 0.002), "SinkSteel", bevel=0.0)
    b.cavity((bw, 0.165, bd), (sx, sy, h + 0.004 - 0.0825), "SinkShade", rot=(-90, 0, 0))
    b.lathe([(0.0, 0.0), (0.020, 0.0004), (0.034, 0.0016), (0.038, 0.0010)], "SinkSteel", loc=(sx, sy, h - 0.1605), segs=20, side="up")
    for k in range(9):
        b.box((0.003, 0.36, 0.003), (0.47 + 0.032 * k, -0.31, h + 0.005), "SinkSteel", bevel=0.001)
    b.cyl(0.024, 0.030, (sx, -0.085, h + 0.003), "Chrome", segs=18, bevel=0.004)
    rod(b, [(sx, -0.085, h + 0.03), (sx, -0.085, h + 0.20), (sx, -0.16, h + 0.225), (sx, -0.245, h + 0.165)], 0.0095, "Chrome", bend=0.05, segs=12)
    b.box((0.018, 0.075, 0.010), (sx + 0.013, -0.105, h + 0.050), "Chrome", rot=(-14, 0, -12), bevel=0.004, segs=2)
    rows = [[(sx - 0.055 + 0.11 * u + 0.004 * math.sin(6 * t), -0.150 - 0.012 * math.cos(t * 9 + u * 3) - 0.020 * math.cos(math.pi * t), h + 0.236 - 0.13 * abs(2 * t - 0.8)) for u in (0, 0.33, 0.66, 1)] for t in [k / 8 for k in range(9)]]
    saw.grid(b, rows, "ClothBlueRag", both=True)
    # Tiles in four rows, two of them gone, and three cupboards, where one door stands open on next to nothing.
    b.box((1.80, 0.002, 0.60), (0.90, -0.001, h + 0.30), "Putty", bevel=0.0)
    for r in range(4):
        for c in range(12):
            if (r, c) not in ((2, 7), (3, 11)):
                b.box((0.1475, 0.007, 0.1475), (0.075 + 0.150 * c, -0.0035, h + 0.076 + 0.150 * r), "AucKitchen" if (r * 5 + c) % 11 else "StoneWarm", bevel=0.0015)
    base = h + 0.62
    for k in range(3):
        cx = 0.30 + 0.60 * k
        for s in (-1, 1):
            b.box((0.016, 0.31, 0.60), (cx + s * 0.292, -0.155, base + 0.30), "AucKitchen", bevel=0.001)
        for z in (0.008, 0.30, 0.592):
            b.box((0.568, 0.30, 0.016), (cx, -0.150, base + z), "AucKitchen", bevel=0.001)
        b.box((0.57, 0.006, 0.59), (cx, -0.004, base + 0.30), "AucKitchen", bevel=0.0)
        if k == 1:
            b.xform = kit._matrix((cx - 0.298, -0.312, 0), (0, 0, -118))
            b.box((0.594, 0.018, 0.596), (0.297, 0.009, base + 0.30), "AucKitchen", bevel=0.003)
            b.box((0.100, 0.016, 0.010), (0.52, -0.010, base + 0.05), "HandleAlu", bevel=0.003)
            b.xform = HOME
            for q in range(4):       # filters for a machine they no longer had
                b.lathe([(0.030, 0), (0.052, 0.030)], "BeerMat", loc=(cx - 0.13, -0.17, base + 0.018 + 0.004 * q), segs=16)
            b.cyl(0.036, 0.105, (cx + 0.15, -0.14, base + 0.018), "SugarBlue", segs=18, bevel=0.003)
        else:
            b.box((0.594, 0.018, 0.596), (cx, -0.319, base + 0.30), "AucKitchen", bevel=0.003)
            b.box((0.100, 0.016, 0.010), (cx + 0.22 * (1 if k == 0 else -1), -0.334, base + 0.05), "HandleAlu", bevel=0.003)
    # Washing-up liquid, upside down against the tiles for the last drop.
    b.cyl(0.026, 0.135, (0.055, -0.045, h + 0.040), "BottleGreen", segs=16, bevel=0.012)
    b.cyl(0.012, 0.038, (0.055, -0.045, h + 0.004), "PenWhite", segs=12, bevel=0.002)
    save(m, "auction_kitchen")


@model
def auction_mugs():
    """Three hooks with room for a name under each. Two mugs still hang there. Back at y = 0."""
    m = kit.Model("AuctionMugs")
    b = m.root
    b.box((0.46, 0.016, 0.070), (0, -0.008, 0), "Beech", bevel=0.004, segs=2)
    for k, x in enumerate((-0.155, 0.0, 0.155)):
        rod(b, [(x, -0.014, 0.012), (x, -0.050, 0.010), (x, -0.062, 0.030)], 0.0030, "BrassPin", bend=0.012, segs=8)
        b.box((0.062, 0.0005, 0.015), (x, -0.0163, -0.021), "MaskingTape", rot=(0, (-1.5, 0.8, 2.0)[k], 0), bevel=0.0)
        if k:
            mat, stripe = (("MugStone", "SugarBlue"), ("PenWhite", "StampRust"))[k - 1]
            # A mug that hangs by its handle: the opening looks down and out from the wall.
            b.xform = Matrix.Translation((x, -0.052, -0.052)) @ Matrix.Rotation(math.radians((0, 24, -31)[k]), 4, "Z") @ Matrix.Rotation(math.radians(76), 4, "X")
            b.lathe([(0, -0.048), (0.036, -0.048), (0.040, -0.044), (0.041, 0.044), (0.0405, 0.047), (0.0375, 0.047), (0.0370, -0.040), (0, -0.042)], mat, segs=26)
            b.lathe([(0.0412, 0.020), (0.0416, 0.021), (0.0416, 0.034), (0.0412, 0.035)], stripe, segs=26)
            rod(b, [(0, 0.040, 0.026), (0, 0.066, 0.024), (0, 0.066, -0.020), (0, 0.040, -0.022)], 0.0052, mat, bend=0.014, segs=8)
            b.xform = HOME
    save(m, "auction_mugs")


@model
def auction_fridge():
    """Lot 16, 55 wide, for under a worktop. The door stands on a towel so that it will not smell. Hinges on the right."""
    m = kit.Model("AuctionFridge")
    b = m.root
    w, d, h = 0.55, 0.52, 0.845
    for s in (-1, 1):
        b.box((0.035, d, h - 0.03), (s * (w / 2 - 0.0175), 0.02, 0.03 + (h - 0.03) / 2), "AucFridge", bevel=0.004)
    b.box((w - 0.07, d, 0.035), (0, 0.02, h - 0.0175), "AucFridge", bevel=0.002)
    b.box((w - 0.07, 0.02, h - 0.10), (0, d / 2 + 0.005, h / 2), "AucFridge", bevel=0.0)
    b.box((w - 0.07, d - 0.03, 0.09), (0, 0.02, 0.075), "AucFridge", bevel=0.002)
    for z in (0.35, 0.56):
        for k in range(8):
            b.cyl(0.0018, w - 0.075, (-w / 2 + 0.0375, -0.18 + 0.055 * k, z), "BareZinc", rot=(0, 90, 0), segs=5)
    b.box((0.42, 0.20, 0.13), (0, 0.10, 0.735), "AucFridge", bevel=0.004)
    for x, y in ((-0.22, -0.18), (0.22, -0.18), (-0.22, 0.22), (0.22, 0.22)):
        b.cyl(0.018, 0.032, (x, y, 0), "RubberBlack", segs=10)
    # A jar of mustard. There is always one.
    b.cyl(0.030, 0.080, (0.11, 0.02, 0.352), "FoodYellow", segs=18, bevel=0.003)
    b.cyl(0.031, 0.014, (0.11, 0.02, 0.432), "PrintRed", segs=18, bevel=0.002)
    b.xform = kit._matrix((w / 2, -d / 2 + 0.02, 0), (0, 0, 27))
    rounded(b, (w, 0.045, h - 0.035), (-w / 2, -0.024, 0.035 + (h - 0.035) / 2), "AucFridge", r=0.010, steps=2, cells=1)
    b.box((w - 0.05, 0.004, h - 0.09), (-w / 2, 0.0005, 0.035 + (h - 0.035) / 2), "StripWhite", bevel=0.0)
    b.box((0.024, 0.012, 0.18), (-w + 0.035, -0.052, h - 0.16), "PhoneGrey", bevel=0.004)
    for x, z, mat in ((-0.31, 0.66, "PrintRed"), (-0.22, 0.56, "PenBlue")):
        b.cyl(0.011, 0.006, (x, -0.047, z), mat, rot=(90, 0, 0), segs=14, bevel=0.001)
    b.box((0.105, 0.0005, 0.148), (-0.30, -0.0472, 0.598), "CopyPaper", rot=(0, 2, 0), bevel=0.0)
    # The towel over the top of the door.
    rows = [[(-0.36 + 0.17 * u + 0.004 * math.sin(9 * t), -0.024 + 0.034 * math.cos(math.pi * min(1.0, max(0.0, (t - 0.35) / 0.3))) * -1.0 - 0.004 * math.sin(7 * u + 5 * t), h + 0.006 - 0.19 * max(0.0, abs(t - 0.5) - 0.12) / 0.38) for u in (0, 0.35, 0.7, 1)] for t in [k / 14 for k in range(15)]]
    saw.grid(b, rows, "TowelTeal", both=True)
    b.xform = HOME
    save(m, "auction_fridge")


# ------------------------------------------------------------------------ the rest of what they owned
@model
def auction_coat_stand():
    """Lot 2. Somebody's umbrella is still in it."""
    m = kit.Model("AuctionCoatStand")
    b = m.root
    b.lathe([(0, 0), (0.175, 0), (0.180, 0.008), (0.172, 0.020), (0.05, 0.030), (0.030, 0.045), (0, 0.045)], "AucDark", segs=36)
    b.cyl(0.0140, 1.68, (0, 0, 0.03), "Chrome", segs=14)
    b.lathe([(0.0, 0.0), (0.020, 0.004), (0.024, 0.018), (0.015, 0.034), (0.0, 0.040)], "AucDark", loc=(0, 0, 1.70), segs=16)
    for k in range(6):
        a = math.radians(60 * k + 11)
        c, s = math.cos(a), math.sin(a)
        droop = 0.04 if k == 2 else 0.0
        rod(b, [(0.012 * c, 0.012 * s, 1.60), (0.10 * c, 0.10 * s, 1.585 - droop), (0.155 * c, 0.155 * s, 1.655 - 2 * droop)], 0.0060, "Chrome", bend=0.04, segs=8)
        b.cyl(0.0095, 0.016, (0.155 * c, 0.155 * s, 1.650 - 2 * droop), "AucDark", segs=10, bevel=0.003)
        rod(b, [(0.012 * c, 0.012 * s, 1.36), (0.07 * c, 0.07 * s, 1.35), (0.095 * c, 0.095 * s, 1.385)], 0.0050, "Chrome", bend=0.03, segs=6)
    # One wire hanger, and the ring for umbrellas with one in it.
    rod(b, [(0.150, 0.029, 1.640), (0.156, 0.033, 1.678), (0.170, 0.036, 1.690), (0.182, 0.040, 1.672), (0.176, 0.040, 1.635), (0.300, 0.190, 1.535), (0.060, -0.120, 1.535), (0.174, 0.038, 1.632)], 0.0014, "BareZinc", bend=0.012, segs=5)
    b.tube([(0.150 * math.cos(q), 0.150 * math.sin(q), 0.42) for q in [0.2618 * k for k in range(25)]], 0.0045, "Chrome", segs=6, smooth=False)
    for a in (0.4, 2.5, 4.6):
        b.tube([(0.014 * math.cos(a), 0.014 * math.sin(a), 0.42), (0.15 * math.cos(a), 0.15 * math.sin(a), 0.42)], 0.0035, "Chrome", segs=5, smooth=False)
    b.xform = kit._matrix((-0.085, -0.055, 0.028), (5, -8, 0))
    b.lathe([(0, 0.0), (0.004, 0.001), (0.004, 0.05), (0.012, 0.06), (0.030, 0.42), (0.022, 0.55), (0.006, 0.59), (0.005, 0.70), (0, 0.70)], "UmbrellaBlack", segs=9)
    rod(b, [(0, 0, 0.70), (0, 0, 0.785), (0.028, 0, 0.812), (0.055, 0, 0.775)], 0.0085, "Beech", bend=0.022, segs=10)
    b.xform = HOME
    save(m, "auction_coat_stand")


@model
def auction_safe():
    """Lot 19: open and empty. Hinges on the left."""
    m = kit.Model("AuctionSafe")
    b = m.root
    w, d, h, t = 0.48, 0.46, 0.62, 0.045
    for s in (-1, 1):
        b.box((t, d, h), (s * (w - t) / 2, 0, h / 2), "AucSafe", bevel=0.005, segs=2)
        b.box((w - 2 * t, d, t), (0, 0, t / 2 if s < 0 else h - t / 2), "AucSafe", bevel=0.002)
        b.box((0.002, d - t - 0.02, h - 2 * t), (s * (w / 2 - t - 0.001), -0.01, h / 2), "AucGrey", bevel=0.0)
    b.box((w - 2 * t, t, h - 2 * t), (0, d / 2 - t / 2, h / 2), "AucSafe", bevel=0.0)
    b.box((w - 2 * t, d - t - 0.02, 0.002), (0, -0.01, t + 0.001), "AucGrey", bevel=0.0)
    b.box((w - 2 * t - 0.004, d - t - 0.06, 0.004), (0, 0.0, 0.33), "AucGrey", bevel=0.001)
    b.box((0.090, 0.055, 0.0006), (0.05, -0.04, t + 0.0026), "CopyPaper", rot=(0, 0, 31), bevel=0.0)     # a receipt for the safe
    b.xform = kit._matrix((-w / 2, -d / 2, 0), (0, 0, -112))
    b.box((w - 0.004, 0.060, h - 0.004), (w / 2, -0.030, h / 2), "AucSafe", bevel=0.005, segs=2)
    b.box((w - 2 * t - 0.012, 0.022, h - 2 * t - 0.012), (w / 2, 0.011, h / 2), "AucGrey", bevel=0.003)
    for z in (0.17, 0.31, 0.45):
        b.cyl(0.0125, 0.030, (w - t - 0.014, 0.012, z), "Chrome", rot=(0, 90, 0), segs=14, bevel=0.002)
    b.lathe([(0, 0), (0.034, 0), (0.034, 0.004), (0.026, 0.008), (0.022, 0.022), (0, 0.024)], "HandleAlu", loc=(w * 0.62, -0.060, h * 0.60), rot=(90, 0, 0), segs=24)
    for a in (90, 210, 330):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        b.tube([(w * 0.62, -0.074, h * 0.40), (w * 0.62 + 0.055 * c, -0.080, h * 0.40 + 0.055 * s)], 0.0055, "Chrome", segs=8, smooth=False)
    b.cyl(0.016, 0.022, (w * 0.62, -0.060, h * 0.40), "Chrome", rot=(90, 0, 0), segs=16, bevel=0.003)
    b.xform = HOME
    save(m, "auction_safe")


@model
def auction_yucca():
    """Lot 11. It has not had water since the middle of October. Origin under the pot."""
    m = kit.Model("AuctionYucca")
    b = m.root
    b.lathe([(0, 0.012), (0.130, 0.012), (0.158, 0.250), (0.166, 0.252), (0.166, 0.272), (0.150, 0.272), (0.146, 0.235), (0, 0.232)], "PotTerra", segs=28)
    b.lathe([(0, 0.0), (0.150, 0.0), (0.172, 0.022), (0.164, 0.022), (0.145, 0.006), (0, 0.006)], "PotTerra", segs=28)
    b.lathe([(0, 0.240), (0.147, 0.234)], "PotSoil", segs=20, side="up")
    rng = random.Random(27)
    for tx, ty, high, lean, count in ((-0.03, 0.02, 1.12, 0.05, 34), (0.055, -0.03, 0.66, -0.07, 26)):
        b.tube([(tx, ty, 0.22), (tx + lean * 0.3, ty, 0.22 + high * 0.4), (tx + lean, ty + 0.01, 0.22 + high)], 0.027 if high > 1 else 0.022, "AucBark", segs=10, step=0.08)
        top = Vector((tx + lean, ty + 0.01, 0.22 + high))
        b.lathe([(0, 0.02), (0.022, 0.012), (0.027, -0.01)], "AucBark", loc=tuple(top), segs=10, side="up")
        for k in range(count):
            t = k / count
            a = 2.4 * k + rng.uniform(-0.2, 0.2)
            dry = t < 0.42
            rise = rng.uniform(-1.3, -0.7) if dry else 0.10 + 1.15 * t
            long = rng.uniform(0.34, 0.50) * (0.85 if t > 0.9 else 1.0)
            out = Vector((math.cos(a), math.sin(a), 0))
            base = top + Vector((0, 0, -0.10 + 0.11 * t)) + out * 0.020
            fall = 0.10 if dry else 0.30
            points = [tuple(base + out * long * s * math.cos(rise) + Vector((0, 0, long * s * math.sin(rise) - fall * s * s * long))) for s in (0, 0.25, 0.5, 0.75, 1)]
            wide = 0.020 if dry else 0.030
            widths = (wide * 0.7, wide, wide * 0.95, wide * 0.6, 0.002)
            tone, side = "AucYuccaDry" if dry else "AucYucca", Vector((-out.y, out.x, 0.0))
            ribbon(b, points, widths, tone, side)
            ribbon(b, points[::-1], widths[::-1], tone, side)
    for x, y, yaw in ((0.21, -0.10, 30), (-0.17, -0.19, 100), (0.05, -0.235, -20)):         # and what has fallen
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        points = [(x + c * 0.17 * k, y + s * 0.17 * k, 0.004 + 0.012 * abs(math.sin(k * 1.6))) for k in (-1, -0.4, 0.3, 1)]
        ribbon(b, points, (0.012, 0.022, 0.018, 0.002), "AucYuccaDry", (-s, c, 0))
        ribbon(b, points[::-1], (0.002, 0.018, 0.022, 0.012), "AucYuccaDry", (-s, c, 0))
    save(m, "auction_yucca")


@model
def auction_rack():
    """Lot 12: 60 by 80, 1.98 high, its door already gone. Markers: Server, where lot 24 stands: the middle of its
    front edge, on the rails."""
    m = kit.Model("AuctionRack")
    b = m.root
    w, d, h = 0.60, 0.80, 1.98
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((0.045, 0.045, h - 0.10), (sx * (w / 2 - 0.0225), sy * (d / 2 - 0.0225), 0.05 + (h - 0.10) / 2), "AucRack", bevel=0.003)
        for z in (0.095, h - 0.045):
            b.box((0.020, d - 0.09, 0.040), (sx * (w / 2 - 0.022), 0, z), "AucRack", bevel=0.0)
    b.box((0.002, d - 0.09, h - 0.12), (w / 2 - 0.006, 0, h / 2), "AucRack", bevel=0.0)       # one side panel is left
    b.box((w, d, 0.050), (0, 0, 0.055), "AucRack", bevel=0.004)
    b.box((w, d, 0.030), (0, 0, h - 0.015), "AucRack", bevel=0.004)
    for x, y in ((-0.25, -0.34), (0.25, -0.34), (-0.25, 0.34), (0.25, 0.34)):
        b.cyl(0.022, 0.032, (x, y, 0), "BareZinc", segs=12)
    # The rails with their square holes, three to a unit.
    units, base, face = 40, 0.115, -0.332
    for sx in (-1, 1):
        for y in (-0.33, 0.30):
            b.box((0.022, 0.003, units * 0.04445 + 0.02), (sx * 0.2415, y, base + units * 0.04445 / 2), "AucGalv", bevel=0.0)
            b.box((0.003, 0.030, units * 0.04445 + 0.02), (sx * 0.2525, y + 0.015, base + units * 0.04445 / 2), "AucGalv", bevel=0.0)
        for u in range(units):
            for dz in (0.00635, 0.02222, 0.03810):
                x, z = sx * 0.2375, base + u * 0.04445 + dz
                b.poly([(x - 0.0047, -0.3318, z - 0.0047), (x + 0.0047, -0.3318, z - 0.0047), (x + 0.0047, -0.3318, z + 0.0047), (x - 0.0047, -0.3318, z + 0.0047)], "PortCavity")

    def unit(u):
        return base + u * 0.04445
    # At the top: the two panels where all the outlets of the house end. Their cables are cut, as one cuts a hedge.
    for row, u in enumerate((36, 34)):
        z = unit(u) + 0.022
        b.box((0.482, 0.012, 0.0435), (0, face - 0.006, z), "PanelBlack", bevel=0.001)
        for k in range(24):
            x = -0.198 + 0.0162 * k + (0.012 if k > 11 else 0.0)
            b.box((0.0118, 0.0008, 0.0110), (x, face - 0.0124, z - 0.004), "PortCavity", bevel=0.0)
            b.box((0.0125, 0.0004, 0.0060), (x, face - 0.0123, z + 0.011), "StickerWhite", bevel=0.0)
        b.text("A" if row == 0 else "B", 0.012, (-0.222, face - 0.0126, z), "PrintLight", bold=True)
        rng = random.Random(30 + row)
        for k in range(16):
            x = -0.18 + 0.024 * k
            b.tube([(x, face + 0.02, z), (x + 0.004, face + 0.10, z + 0.004), (x * 0.7 - 0.05, face + 0.19, z + 0.03), (-0.20 + 0.012 * (k % 5), 0.05 + 0.008 * (k // 5), z + 0.10), (-0.21 + 0.012 * (k % 5), 0.07, min(h - 0.05, z + 0.22 + 0.1 * rng.random()))],
                   0.0029, "CableOldGrey", segs=5, step=0.08)
    # Four plugs that stayed in the sockets with a hand's length of lead.
    for k, (x, u, mat) in enumerate(((-0.1494, 36, "ConnBlue"), (-0.0360, 36, "FibreGrey"), (0.1050, 34, "PrintRed"), (0.1536, 34, "ConnBlue"))):
        z = unit(u) + 0.018
        b.box((0.0115, 0.022, 0.0100), (x, face - 0.022, z), "ClearPlastic", bevel=0.001)
        b.tube([(x, face - 0.032, z), (x + 0.004, face - 0.070, z - 0.006), (x + 0.012, face - 0.090, z - 0.050 - 0.012 * k), (x + 0.018, face - 0.082, z - 0.105 - 0.016 * k)], 0.0029, mat, segs=6, step=0.02)
    # Blank plates, a shelf with the ring of a mug, and cage nuts that were in the way for whoever unscrewed the rest.
    for u, high in ((32, 1), (31, 1), (26, 3)):
        b.box((0.482, 0.004, 0.04445 * high - 0.001), (0, face - 0.002, unit(u) + 0.04445 * high / 2), "PanelBlack" if u != 31 else "AucGrey", bevel=0.0008)
        for sx in (-1, 1):
            b.cyl(0.0045, 0.003, (sx * 0.2325, face - 0.004, unit(u) + 0.006), "ScrewZinc", rot=(90, 0, 0), segs=10)
    b.box((0.446, 0.46, 0.002), (0, face + 0.23, unit(23)), "AucGalv", bevel=0.0)
    b.box((0.482, 0.002, 0.044), (0, face - 0.001, unit(23) + 0.021), "AucGalv", bevel=0.0)
    b.lathe([(0.039, 0.0001), (0.040, 0.0003), (0.0425, 0.0003), (0.0435, 0.0001)], "CoffeeStain", loc=(0.10, face + 0.16, unit(23) + 0.0012), segs=28, side="up")
    for u, sx, dz in ((29, -1, 0.0063), (29, 1, 0.0381), (12, -1, 0.0222), (9, 1, 0.0063), (5, 1, 0.0381), (21, -1, 0.0381)):
        b.box((0.0105, 0.003, 0.0105), (sx * 0.2375, face - 0.0008, unit(u) + dz), "ScrewZinc", bevel=0.0008)
        b.cyl(0.0030, 0.0006, (sx * 0.2375, face - 0.0024, unit(u) + dz), "PortCavity", rot=(90, 0, 0), segs=8)
    for sx in (-1, 1):      # the rails lot 24 stands on
        b.box((0.012, 0.64, 0.040), (sx * 0.2265, face + 0.32, unit(18) + 0.020), "AucGalv", bevel=0.001)
        b.box((0.020, 0.64, 0.002), (sx * 0.2150, face + 0.32, unit(18) + 0.001), "AucGalv", bevel=0.0)
    m.marker("Server", (0, face, unit(18) + 0.002))
    # The power rail at the back, upright, and its lead.
    b.box((0.050, 0.045, 1.30), (-0.245, 0.345, 0.95), "AucDark", bevel=0.003)
    for k in range(9):
        b.cyl(0.0185, 0.0008, (-0.245, 0.322, 0.42 + 0.13 * k), "PortCavity", rot=(90, 0, 0), segs=16)
    b.tube([(-0.235, 0.33, 0.33), (-0.20, 0.31, 0.20), (-0.12, 0.33, 0.105), (0.02, 0.40, 0.088), (0.10, 0.46, 0.03), (0.13, 0.58, 0.008)], 0.0050, "RubberBlack", segs=8, step=0.03)
    save(m, "auction_rack")


@model
def auction_ups():
    """Lot 13. Batteries from 2003, and it weighs more than a person."""
    m = kit.Model("AuctionUps")
    b = m.root
    w, d, h = 0.215, 0.48, 0.46
    b.box((w, d - 0.03, h - 0.02), (0, 0.015, 0.02 + (h - 0.02) / 2), "AucDark", bevel=0.004)
    rounded(b, (w + 0.004, 0.045, h - 0.016), (0, -d / 2 + 0.018, 0.018 + (h - 0.016) / 2), "AucPhone", r=0.012, steps=2, cells=1)
    f = -d / 2 - 0.0045
    b.box((0.110, 0.003, 0.036), (0, f, h - 0.085), "KvittaLcd", bevel=0.001)
    for k in range(4):
        b.cyl(0.0075, 0.004, (-0.042 + 0.028 * k, f, h - 0.130), "PhoneGrey" if k else "KeyStop", rot=(90, 0, 0), segs=12, bevel=0.001)
    for k in range(11):
        b.box((0.150, 0.0008, 0.004), (0, f, 0.065 + 0.013 * k), "PortCavity", bevel=0.0)
    b.text("kvarto 1500", 0.0125, (0, f - 0.0005, h - 0.040), "PrintLight", bold=True)
    for x in (-0.08, 0.08):
        for y in (-0.18, 0.18):
            b.cyl(0.017, 0.022, (x, y, 0), "RubberBlack", segs=10)
    b.box((0.120, 0.0004, 0.038), (-0.02, f - 0.0006, 0.255), "MaskingTape", rot=(0, -4, 0), bevel=0.0)
    b.text("byt batt. -05", 0.0170, (-0.02, f - 0.0010, 0.252), "PenBlue", rot=(0, -4, 0))
    save(m, "auction_ups")


@model
def auction_cooler():
    """Lot 15: the cooler over the rack, and the pipes that go out through the wall. Back at y = 0, origin in the middle."""
    m = kit.Model("AuctionCooler")
    b = m.root
    rounded(b, (0.82, 0.200, 0.280), (0, -0.100, 0), "AucFridge", r=0.030, steps=3, cells=1)
    b.box((0.74, 0.004, 0.050), (0, -0.196, -0.095), "PortCavity", rot=(24, 0, 0), bevel=0.0)
    b.box((0.73, 0.052, 0.004), (0, -0.196, -0.126), "AucFridge", rot=(-30, 0, 0), bevel=0.001)
    for k in range(17):
        b.box((0.72, 0.0008, 0.0022), (0, -0.2004, 0.030 + 0.0052 * k), "PhoneGrey", bevel=0.0)
    b.box((0.050, 0.0006, 0.010), (0.33, -0.2004, -0.030), "AucDark", bevel=0.0)
    rod(b, [(-0.40, -0.06, -0.05), (-0.50, -0.05, -0.055), (-0.56, -0.05, -0.05), (-0.56, 0.02, -0.05)], 0.019, "AucInsul", bend=0.05, segs=10)
    b.tube([(-0.38, -0.05, -0.10), (-0.47, -0.045, -0.14), (-0.49, -0.04, -0.50), (-0.47, -0.045, -1.30)], 0.0080, "HoseGrey", segs=8, step=0.05)
    save(m, "auction_cooler")


@model
def auction_carton():
    """The one box that has not been fetched yet: the books of five years, with their backs up. 60 by 40 by 34."""
    m = kit.Model("AuctionCarton")
    b = m.root
    w, d, h, t = 0.60, 0.40, 0.34, 0.005
    for s in (-1, 1):
        b.box((w, t, h), (0, s * (d / 2 - t / 2), h / 2), "Cardboard", bevel=0.0)
        b.box((t, d - 2 * t, h), (s * (w / 2 - t / 2), 0, h / 2), "Cardboard", bevel=0.0)
        b.xform = kit._matrix((0, s * d / 2, h), (s * -118, 0, 0))
        b.box((w - 0.004, t, 0.195), (0, 0, 0.0975), "Cardboard", bevel=0.0)
        b.xform = kit._matrix((s * w / 2, 0, h), (0, s * (124 if s > 0 else 98), 0))
        b.box((t, d - 0.004, 0.195), (0, 0, 0.0975), "Cardboard", bevel=0.0)
        b.xform = HOME
    b.box((w - 0.01, d - 0.01, 0.004), (0, 0, 0.002), "CardboardDark", bevel=0.0)
    x = -0.285
    for k, (label, mat, wide) in enumerate((("2003", "AucBinder", 0.078), ("2004", "AucBinder", 0.078), ("2005 A", "AucBinderRed", 0.078), ("2005 B", "AucBinderRed", 0.050), ("2006", "AucBinder", 0.078), ("2007", "AucEdge", 0.078), ("LÖNER", "BookBlack", 0.050))):
        b.xform = kit._matrix((x + wide / 2, 0, 0.006), (0, (0, 0, 0, 1.5, 3, 4, 9)[k], 0))
        b.box((wide - 0.003, 0.318, 0.285), (0, 0, 0.1425), mat, bevel=0.0015)
        b.box((wide * 0.62, 0.160, 0.0006), (0, 0.02, 0.2853), "StickerWhite", bevel=0.0)
        b.text(label, 0.024 if wide > 0.06 else 0.017, (0, 0.02, 0.2858), "PenBlue", rot=(-90, 0, 90))
        b.cyl(0.010, 0.0010, (0, -0.110, 0.2850), "BareZinc", segs=16)
        b.xform = HOME
        x += wide + 0.0015
    b.text("BOKFÖRING", 0.046, (-0.05, -d / 2 - 0.0006, 0.150), "PrintDark", rot=(0, -3, 0), bold=True)
    b.text("till Dahl", 0.032, (0.02, -d / 2 - 0.0006, 0.095), "PrintDark", rot=(0, -2, 0))
    save(m, "auction_carton")


@model
def auction_keys_carton():
    """Lot 17: a carton full of keyboards on their ends, with their leads round them, and three mice. 50 by 32 by 28."""
    m = kit.Model("AuctionKeysCarton")
    b = m.root
    w, d, h, t = 0.50, 0.32, 0.28, 0.005
    for s in (-1, 1):
        b.box((w, t, h), (0, s * (d / 2 - t / 2), h / 2), "CardboardDark", bevel=0.0)
        b.box((t, d - 2 * t, h), (s * (w / 2 - t / 2), 0, h / 2), "CardboardDark", bevel=0.0)
    b.box((w - 0.01, d - 0.01, 0.004), (0, 0, 0.002), "CardboardDark", bevel=0.0)
    b.box((0.30, 0.0006, 0.050), (-0.04, -d / 2 - 0.0002, 0.235), "PackingTape", bevel=0.0)
    rng = random.Random(61)
    for k in range(6):
        y = -0.115 + 0.044 * k
        mat, key = (("CasePlastic", "KeyLight"), ("AucDark", "AucPhone"), ("CasePlastic", "KeyLight"))[k % 3]
        lean, up = rng.uniform(-7, 9), rng.uniform(0.0, 0.05)
        b.xform = kit._matrix((-0.045 + 0.02 * (k % 2), y, 0.02 + up), (rng.uniform(-8, 2), lean, rng.uniform(-3, 3)))
        b.box((0.160, 0.022, 0.440), (0, 0, 0.220), mat, bevel=0.004)
        for r in range(5):
            b.box((0.0155, 0.007, 0.380), (-0.055 + 0.0205 * r, -0.0135, 0.215), key, bevel=0.002)
        for q in range(19):          # the gaps between the keys, across the rows
            b.box((0.108, 0.0012, 0.0024), (-0.014, -0.0170, 0.036 + 0.0200 * q), "PortCavity", bevel=0.0)
        b.tube([(0.03, 0.0, 0.440), (0.05, 0.010, 0.462), (0.075, 0.018, 0.40), (0.088, 0.0, 0.32), (0.086, -0.018, 0.40), (0.050, -0.022, 0.455), (0.0, 0.0, 0.452)], 0.0024, "AucDark" if k % 3 else "CordWhite", segs=5, step=0.03)
        b.xform = HOME
    for x, y, z, yaw in ((0.17, -0.06, 0.235, 20), (0.185, 0.05, 0.24, -60), (0.16, 0.0, 0.262, 110)):
        rounded(b, (0.060, 0.112, 0.036), (x, y, z), "CasePlastic" if yaw != 20 else "AucDark", rot=(6, -8, yaw), r=0.016, crown=0.006, steps=2, cells=2)
    b.tube([(0.17, 0.0, 0.25), (0.22, -0.10, 0.285), (0.262, -0.13, 0.22), (0.266, -0.12, 0.10), (0.272, -0.17, 0.004), (0.30, -0.24, 0.0032)], 0.0024, "CordWhite", segs=5, step=0.02)
    save(m, "auction_keys_carton")


@model
def auction_bin():
    """A bin for paper that has got everything."""
    m = kit.Model("AuctionBin")
    b = m.root
    b.lathe([(0, 0.004), (0.105, 0.004), (0.110, 0.0), (0.138, 0.295), (0.144, 0.297), (0.144, 0.305), (0.134, 0.305), (0.106, 0.010), (0, 0.010)], "AucWaste", segs=28)
    rng = random.Random(77)
    for k in range(7):          # crumpled sheets
        a, r = 2.4 * k, 0.020 + 0.075 * (k / 7)
        c = Vector((r * math.cos(a), r * math.sin(a), 0.262 + 0.045 * rng.random() - 0.25 * r))
        size = rng.uniform(0.036, 0.048)
        rows = []
        for i in range(6):
            t = math.pi * i / 5
            row = [tuple(c + Vector((math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t))) * size * (1 if i in (0, 5) else rng.uniform(0.74, 1.12))) for p in [2 * math.pi * j / 8 for j in range(8)]]
            rows.append(row + [row[0]] if i not in (0, 5) else [row[0]] * 9)
        saw.grid(b, rows, "CopyPaper" if k % 3 else "PaperOld", both=True)
    b.xform = kit._matrix((0.03, -0.02, 0.30), (68, 12, 20))
    flat_paper(b, 0.150, 0.210, (0, 0, 0), 0)
    b.xform = HOME
    save(m, "auction_bin")


if __name__ == "__main__":
    make(MAKERS)
    print("AUCTION_THINGS_OK")
