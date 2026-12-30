"""The school's computers, the cabinet, what is left of the geography, and what pupils have with them.
The house and the furniture are in make_school.py.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_school_things.py

Only some of them:  set ONLY=school_map,school_pc_a  before the command.
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from make_school import HOME, grid, make, rod, rounded, save, upright  # noqa: E402

# ------------------------------------------------------------------------ the map
LAND = {
    "NORGE": ("MapC", [(5, 58.8), (7, 58), (8.3, 58.1), (10.5, 59.2), (11.2, 59), (11.8, 60), (12.5, 61.2), (12.2, 62.5), (12.1, 63.6), (13.9, 64.2), (14.3, 65.3), (15.5, 66.3), (16.4, 67.5), (18.1, 68.5), (20.2, 69.05), (21.3, 69.3), (23.6, 68.7), (25.8, 69.7), (27.9, 70.05), (28.9, 69.1), (31, 70.3), (28, 71.1), (25, 71), (21, 70.2), (18, 69.5), (15, 68.3), (13, 66.4), (11, 64.6), (9, 63.4), (6, 62.5), (5, 61.5)]),
    "SVERIGE": ("MapD", [(11.2, 59), (11.8, 60), (12.5, 61.2), (12.2, 62.5), (12.1, 63.6), (13.9, 64.2), (14.3, 65.3), (15.5, 66.3), (16.4, 67.5), (18.1, 68.5), (20.2, 69.05), (23.5, 67.9), (24.1, 65.8), (22, 65.5), (21.3, 64.5), (19, 63.3), (17.5, 62.3), (17.3, 60.8), (18.9, 59.9), (17.8, 58.8), (16.6, 57.5), (16.2, 56.4), (14.5, 56), (14.2, 55.4), (12.9, 55.5), (12.6, 56.3), (11.8, 57.7)]),
    "FINLAND": ("MapB", [(20.2, 69.05), (21.3, 69.3), (23.6, 68.7), (25.8, 69.7), (27.9, 70.05), (28.9, 69.1), (28.5, 68.2), (30, 67.6), (29.2, 66.8), (30.1, 65.7), (29.7, 64.5), (31.5, 62.9), (29.5, 61.3), (27.8, 60.5), (25, 60.1), (22.9, 59.9), (21.3, 60.8), (21.4, 62.5), (23.5, 64.1), (25.4, 65.1), (24.1, 65.8), (23.5, 67.9)]),
    "DANMARK": ("MapA", [(8.1, 55.5), (8.2, 57), (10.6, 57.7), (10.3, 56.6), (10.9, 56.3), (9.8, 55.5), (9.5, 54.8), (8.7, 54.9)]),
    "_sj": ("MapA", [(11.1, 55.7), (12.5, 56.1), (12.5, 55.3), (11.8, 54.7), (11.1, 55.2)]),
    "FÖRBUNDS-\nREPUBLIKEN\nTYSKLAND": ("MapD", [(8.7, 54.9), (9.5, 54.8), (10, 54.5), (11, 54.1), (10.9, 53.4), (11.3, 52.9), (10.7, 52.4), (10.7, 51.6), (10, 50.8), (10.9, 50.4), (12.1, 50.3), (12.5, 49.6), (13.8, 48.7), (13, 47.6), (11, 47.4), (9.6, 47.5), (7.6, 47.6), (8.2, 49), (6.5, 49.4), (6.1, 50.2), (6, 51.2), (7, 52.3), (7.1, 53.4), (8.5, 53.7), (8.8, 54.3)]),
    "DDR": ("MapC", [(11, 54.1), (12.5, 54.5), (14.2, 53.9), (14.4, 52.9), (14.7, 51.9), (15, 51), (13, 50.4), (12.1, 50.3), (10.9, 50.4), (10, 50.8), (10.7, 51.6), (10.7, 52.4), (11.3, 52.9), (10.9, 53.4)]),
    "POLEN": ("MapA", [(14.2, 53.9), (16.5, 54.5), (18.4, 54.8), (19.7, 54.4), (22.8, 54.4), (23.6, 53.8), (23.6, 52.1), (24.1, 50.8), (22.7, 49.6), (22.5, 49.1), (20.2, 49.3), (18.8, 49.5), (17.5, 50.2), (16.2, 50.5), (15, 51), (14.7, 51.9), (14.4, 52.9)]),
    "TJECKOSLOVAKIEN": ("MapB", [(15, 51), (16.2, 50.5), (17.5, 50.2), (18.8, 49.5), (20.2, 49.3), (22.5, 49.1), (22.1, 48.4), (20.3, 48.2), (18.8, 47.8), (17.2, 48), (16.9, 48.7), (15, 49), (13.8, 48.7), (12.5, 49.6), (12.1, 50.3), (13, 50.4)]),
    "ÖSTERRIKE": ("MapE", [(13.8, 48.7), (15, 49), (16.9, 48.7), (17.2, 48), (16.2, 46.9), (14.6, 46.4), (13.6, 46.5), (12.4, 46.7), (10.5, 46.9), (9.6, 47.1), (9.6, 47.5), (11, 47.4), (13, 47.6)]),
    "UNGERN": ("MapD", [(17.2, 48), (18.8, 47.8), (20.3, 48.2), (22.1, 48.4), (22.9, 48), (21.2, 46.2), (18.9, 45.9), (16.6, 46.5), (16.2, 46.9)]),
    "_ch": ("MapA", [(9.6, 47.5), (9.6, 47.1), (10.5, 46.9), (10.2, 46.3), (9, 46), (7.9, 46), (6.8, 46.2), (6.1, 46.3), (7, 47.4), (7.6, 47.6)]),
    "ITALIEN": ("MapB", [(10.5, 46.9), (12.4, 46.7), (13.6, 46.5), (13.6, 45.7), (12.3, 45.3), (12.5, 44.2), (13.6, 43.6), (14.2, 42.4), (16, 41.8), (18.4, 40.1), (17, 40.5), (16.6, 39.7), (17.1, 39), (16, 38), (15.7, 38.1), (16.1, 39), (15.6, 40.1), (14.2, 40.8), (12.3, 41.7), (11, 42.4), (10.3, 43.5), (8.8, 44.4), (7.5, 43.8), (7, 44.3), (7, 45.7), (6.8, 46.2), (7.9, 46), (9, 46), (10.2, 46.3)]),
    "_sic": ("MapB", [(12.5, 37.8), (15.5, 38.2), (15.1, 36.7), (12.6, 37.5)]),
    "_sar": ("MapB", [(8.3, 40.9), (9.5, 41.1), (9.6, 39.2), (8.5, 39.0)]),
    "FRANKRIKE": ("MapC", [(2.5, 51), (4.2, 50), (5.8, 49.5), (6.5, 49.4), (8.2, 49), (7.6, 47.6), (7, 47.4), (6.1, 46.3), (6.8, 46.2), (7, 45.7), (7, 44.3), (7.5, 43.8), (6.5, 43.1), (4.5, 43.4), (3.1, 43.1), (3.1, 42.5), (0.7, 42.8), (-1.8, 43.4), (-1.2, 45), (-2.2, 47.2), (-4.7, 47.9), (-4.7, 48.5), (-1.6, 48.7), (-1.6, 49.7), (0.1, 49.5), (1.6, 50.3)]),
    "_cor": ("MapC", [(8.6, 42.5), (9.4, 43), (9.4, 41.5), (8.8, 41.6)]),
    "_be": ("MapB", [(2.5, 51), (3.4, 51.4), (5.5, 51.3), (6, 51.2), (6.1, 50.2), (5.8, 49.5), (4.2, 50)]),
    "_nl": ("MapE", [(3.4, 51.4), (4.2, 52.1), (4.8, 53), (7.1, 53.4), (7, 52.3), (6, 51.2), (5.5, 51.3)]),
    "STOR-\nBRITANNIEN": ("MapA", [(-5.6, 50), (-3.5, 50.3), (1.4, 51.2), (0.9, 51.6), (1.7, 52.6), (0.2, 52.9), (-1.3, 54.5), (-2, 55.9), (-3.3, 56), (-2, 57.5), (-4, 57.7), (-3.1, 58.6), (-5, 58.6), (-5.8, 57.4), (-5.5, 56), (-4.9, 54.8), (-3.2, 54.9), (-3, 53.8), (-4.5, 53.2), (-4.2, 52.4), (-5.2, 51.8), (-3, 51.4), (-4.2, 51.1)]),
    "_ni": ("MapA", [(-7.3, 55.2), (-6, 55.2), (-5.5, 54.5), (-6.2, 54.1), (-7.5, 54.3)]),
    "IRLAND": ("MapB", [(-6, 52.2), (-9.7, 51.6), (-9.5, 53.2), (-10, 54.2), (-8.3, 55.1), (-7.3, 55.2), (-7.5, 54.3), (-6.2, 54.1)]),
    "SPANIEN": ("MapD", [(-1.8, 43.4), (0.7, 42.8), (3.1, 42.5), (0.7, 40.8), (-0.2, 39.5), (0.1, 38.7), (-0.7, 37.7), (-2.2, 36.7), (-5.5, 36.1), (-7.4, 37.2), (-7, 38.2), (-6.9, 41), (-6.6, 41.9), (-8.8, 41.9), (-9.2, 43.1), (-5.5, 43.6)]),
    "_pt": ("MapB", [(-7.4, 37.2), (-8.9, 37), (-9.4, 38.7), (-8.8, 41.9), (-6.6, 41.9), (-6.9, 41), (-7, 38.2)]),
    "JUGOSLAVIEN": ("MapC", [(13.6, 46.5), (14.6, 46.4), (16.2, 46.9), (16.6, 46.5), (18.9, 45.9), (21.2, 46.2), (21.5, 44.8), (22.7, 44.4), (22.4, 43.4), (23, 42), (22.9, 41.3), (21, 40.9), (20.5, 41.6), (20.1, 42.6), (19.4, 41.9), (17.5, 42.9), (15.2, 44.3), (14.5, 45.2), (13.6, 45.3), (13.6, 45.7)]),
    "_al": ("MapE", [(19.4, 41.9), (20.1, 42.6), (20.5, 41.6), (21, 40.9), (20.2, 39.7), (19.4, 40.4)]),
    "RUMÄNIEN": ("MapA", [(22.9, 48), (24.9, 47.8), (26.6, 48.2), (28.2, 46.5), (28.2, 45.4), (29.7, 45.2), (28.6, 43.8), (27, 44.1), (25.4, 43.6), (22.7, 44.4), (21.5, 44.8), (21.2, 46.2)]),
    "BULGARIEN": ("MapB", [(22.7, 44.4), (25.4, 43.6), (27, 44.1), (28.6, 43.8), (27.9, 42), (26.3, 41.7), (25.3, 41.2), (22.9, 41.3), (23, 42), (22.4, 43.4)]),
    "GREKLAND": ("MapD", [(20.2, 39.7), (21, 40.9), (22.9, 41.3), (25.3, 41.2), (26.3, 41.7), (26, 40.8), (24, 40.6), (23.7, 39.9), (22.9, 40.5), (22.7, 39.5), (24, 38), (23.1, 37.4), (22.8, 36.6), (21.7, 36.9), (21.1, 38.3)]),
    "_cre": ("MapD", [(23.6, 35.5), (26.2, 35.2), (24.7, 34.9)]),
    "TURKIET": ("MapE", [(26.3, 41.7), (27.9, 42), (29, 41.1), (31.5, 41.2), (35, 42), (38, 41), (41.5, 41.5), (43, 41), (44, 39.5), (44, 37.2), (40, 37), (36, 36), (34, 36.2), (30.7, 36.8), (28.2, 36.7), (26.5, 38.5), (26.1, 39.5), (26, 40.8)]),
    "SOVJETUNIONEN": ("MapE", [(28.9, 69.1), (31, 69.8), (36, 69.1), (41, 67.5), (40, 66.2), (34, 66.6), (33, 66.4), (34.8, 64.4), (37.5, 63.9), (38, 64.8), (40.5, 64.6), (41, 66.2), (44, 66.2), (44, 68.3), (48, 67.8), (55, 68.4), (62, 69), (75, 66), (75, 40), (53, 40), (54, 43), (51, 45), (51, 46.8), (47, 44.5), (48, 42), (49, 40.5), (48.5, 38.6), (45, 39.6), (44, 39.5), (43, 41), (41.5, 41.5), (41.5, 42.6), (38.5, 44.4), (37, 45), (38.2, 46.8), (35, 46.2), (35.2, 45.3), (33.6, 44.5), (32.6, 45.5), (33.5, 46.1), (30.8, 46.5), (29.7, 45.2), (28.2, 45.4), (28.2, 46.5), (26.6, 48.2), (24.9, 47.8), (22.9, 48), (22.1, 48.4), (22.5, 49.1), (22.7, 49.6), (24.1, 50.8), (23.6, 52.1), (23.6, 53.8), (22.8, 54.4), (19.7, 54.4), (21, 55.3), (21, 57), (22.5, 57.7), (24.3, 57.1), (23.5, 58.7), (24.5, 59.5), (28, 59.5), (30.2, 59.9), (27.8, 60.5), (29.5, 61.3), (31.5, 62.9), (29.7, 64.5), (30.1, 65.7), (29.2, 66.8), (30, 67.6), (28.5, 68.2)]),
    "_af": ("MapNone", [(-7, 34.2), (-6, 35.8), (-2, 35.2), (3, 36.8), (10, 37.3), (11, 35.2), (10.4, 34.2), (11.5, 33), (15, 32.2), (15, 28), (-14, 28)]),
    "ISLAND": ("MapC", [(-22.5, 64), (-24, 65.6), (-21.5, 66.3), (-16, 66.5), (-14, 65), (-18.5, 63.4)]),
}
# Where each name stands: longitude, latitude, its size, and how it is turned.
NAMES = {
    "NORGE": (8.9, 61.0, 1.0, 40), "SVERIGE": (15.6, 61.6, 1.25, 74), "FINLAND": (26.4, 62.9, 1.2, 40), "DANMARK": (5.3, 56.3, 0.8, 0), "ISLAND": (-19, 64.7, 0.8, -24),
    "FÖRBUNDS-\nREPUBLIKEN\nTYSKLAND": (9.2, 50.1, 0.62, 0), "DDR": (12.6, 52.3, 0.9, 0), "POLEN": (19.2, 52.1, 1.2, 0), "TJECKOSLOVAKIEN": (17.3, 49.25, 0.62, -6),
    "ÖSTERRIKE": (13.7, 47.55, 0.62, 0), "UNGERN": (19.4, 47.1, 0.8, 0), "ITALIEN": (12.9, 42.9, 0.95, -48), "FRANKRIKE": (2.2, 46.7, 1.2, 0), "STOR-\nBRITANNIEN": (-1.6, 52.6, 0.62, 0),
    "IRLAND": (-8.0, 53.2, 0.7, 0), "SPANIEN": (-3.6, 40.0, 1.3, 6), "JUGOSLAVIEN": (18.2, 44.2, 1.0, -34), "RUMÄNIEN": (25.1, 46.0, 1.0, 0), "BULGARIEN": (25.3, 42.7, 0.72, 0),
    "GREKLAND": (22.4, 39.0, 0.7, -50), "TURKIET": (33.8, 39.0, 1.2, -4), "SOVJETUNIONEN": (37.0, 54.5, 2.0, -14),
}


def on_map(lon, lat):
    """Cone projection. A degree north is 32.5 mm."""
    k, turn = 0.0325, math.radians((lon - 14.0) * math.sin(math.radians(53)))
    r = 90.0 - lat
    return (k * r * 0.98 * math.sin(turn), -k * (r * math.cos(turn) - 37.0))


def clipped(points, lo, hi):
    """Sutherland and Hodgman: what goes over the frame is cut off by it."""
    for axis, limit, sign in ((0, lo[0], 1), (0, hi[0], -1), (1, lo[1], 1), (1, hi[1], -1)):
        out = []
        for a, c in zip(points, points[1:] + points[:1]):
            ina, inc = sign * (a[axis] - limit) >= 0, sign * (c[axis] - limit) >= 0
            if ina:
                out.append(a)
            if ina != inc:
                t = (limit - a[axis]) / (c[axis] - a[axis])
                out.append(tuple(a[i] + (c[i] - a[i]) * t for i in (0, 1)))
        points = out
        if not points:
            return []
    return points


def school_map():
    """Europe, printed in 1987. 1.56 x 1.28 m of cloth between two rods. Nobody has changed it, because then
    somebody would have to decide with what. Origin at the upper rod."""
    m = kit.Model("SchoolMap")
    b = m.root
    w, h, cz, front = 1.56, 1.28, -0.645, -0.0132
    b.box((w, 0.0010, h), (0, -0.0126, cz), "SchoolCanvas", bevel=0.0)
    fw, fh, fz = w - 0.09, h - 0.15, cz - 0.025
    b.box((fw, 0.0002, fh), (0, front - 0.0001, fz), "SchoolSea", bevel=0.0)
    lo, hi = (-fw / 2, fz - fh / 2), (fw / 2, fz + fh / 2)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 2

    def line(p, q, y, wide):
        d = Vector((q[0] - p[0], 0, q[1] - p[1]))
        if d.length > 1e-5:
            n = Vector((-d.z, 0, d.x)).normalized() * wide
            p, q = Vector((p[0], y, p[1])), Vector((q[0], y, q[1]))
            b.poly([p - n, q - n, q + n, p + n], "MapLine")
    for name, (mat, outline) in LAND.items():
        pts = clipped([(x, z + fz) for x, z in (on_map(*p) for p in outline)], lo, hi)
        if len(pts) < 3:
            continue
        if sum(a[0] * c[1] - c[0] * a[1] for a, c in zip(pts, pts[1:] + pts[:1])) < 0:
            pts.reverse()
        b.poly([(x, front - 0.0006, z) for x, z in pts], mat)
        for a, c in zip(pts, pts[1:] + pts[:1]):
            line(a, c, front - 0.0010, 0.0009)
    corners = [lo, (hi[0], lo[1]), hi, (lo[0], hi[1])]
    for a, c in zip(corners, corners[1:] + corners[:1]):
        line(a, c, front - 0.0010, 0.0016)
    for name, (lon, lat, size, turn) in NAMES.items():
        x, z = on_map(lon, lat)
        b.text(name, 0.0205 * size, (x, front - 0.0014, z + fz), "PrintDark", rot=(0, turn, 0), bold=size > 0.9)
    b.text("EUROPA", 0.060, (0, front - 0.0009, cz + h / 2 - 0.034), "PrintDark", bold=True)
    b.text("POLITISK KARTA  1:4 500 000", 0.017, (0.50, front - 0.0009, cz + h / 2 - 0.036), "PrintDark")
    b.text("Tryckt 1987", 0.017, (-0.62, front - 0.0009, cz + h / 2 - 0.036), "PrintDark")
    kit.TEXT_STEPS = was
    # A pin at the town. The paper round it is worn: everybody has pointed there.
    x, z = on_map(16.8, 60.6)
    b.cyl(0.0085, 0.0003, (x, front - 0.0011, z + fz), "SchoolCanvas", rot=(90, 0, 0), segs=12)
    b.lathe([(0, 0.010), (0.004, 0.009), (0.005, 0.005), (0.001, 0.0)], "PrintRed", loc=(x, front - 0.0012, z + fz), rot=(90, 0, 0), segs=8)
    for rz in (0.0, cz - h / 2 - 0.005):
        b.cyl(0.013, w + 0.07, (-(w + 0.07) / 2, -0.013, rz), "SchoolOak", rot=(0, 90, 0), segs=12, bevel=0.002)
    rod(b, [(-0.45, -0.012, 0.010), (0.0, -0.004, 0.135), (0.45, -0.012, 0.010)], 0.0018, "CordWhite", bend=0.01, segs=5)
    b.cyl(0.005, 0.022, (0, 0, 0.135), "BrassPin", rot=(90, 0, 0), segs=10)
    b.box((0.022, 0.0004, 0.19), (-0.60, front - 0.0018, cz - 0.42), "TapeOld", rot=(0, 9, 0), bevel=0.0)      # a tear, taped twice
    b.box((0.022, 0.0004, 0.10), (-0.585, front - 0.0022, cz - 0.50), "TapeOld", rot=(0, 24, 0), bevel=0.0)
    save(m, "school_map")


# ------------------------------------------------------------------------ the computers
def school_pc_a():
    """2001: a flat case with the screen on it. 0.42 x 0.40 x 0.108."""
    m = kit.Model("SchoolPcA")
    b = m.root
    w, d, h, foot = 0.42, 0.40, 0.108, 0.006
    b.box((w, d - 0.03, h - foot), (0, 0.015, foot + (h - foot) / 2), "SchoolCase", bevel=0.002)
    b.box((w + 0.004, 0.032, h - foot + 0.002), (0, -d / 2 + 0.014, foot + (h - foot) / 2), "CasePlastic", bevel=0.005, segs=2)
    f = -d / 2 - 0.0022
    b.box((0.150, 0.003, 0.042), (0.105, f, 0.074), "DriveFace", bevel=0.001)
    b.box((0.128, 0.002, 0.0012), (0.105, f - 0.0016, 0.066), "PortCavity", bevel=0.0)
    b.box((0.012, 0.003, 0.005), (0.165, f - 0.0016, 0.060), "CasePlastic", bevel=0.001)
    b.box((0.102, 0.003, 0.026), (0.105, f, 0.034), "DriveFace", bevel=0.001)
    b.box((0.090, 0.002, 0.004), (0.105, f - 0.0014, 0.038), "PortCavity", bevel=0.0)
    b.cyl(0.0095, 0.004, (-0.165, f + 0.001, 0.060), "CasePlasticDark", rot=(90, 0, 0), segs=16, bevel=0.001)
    for k in range(7):
        b.box((0.075, 0.002, 0.0025), (-0.055, f - 0.0002, 0.030 + 0.0085 * k), "PortCavity", bevel=0.0)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 1
    b.box((0.034, 0.0015, 0.012), (-0.165, f - 0.0004, 0.090), "SilverPlastic", bevel=0.0005)
    b.text("DH-01C", 0.0062, (-0.165, f - 0.0016, 0.090), "PrintDark")
    kit.TEXT_STEPS = was
    b.box((0.050, 0.0006, 0.022), (-0.165, f - 0.0003, 0.027), "StickerWhite", rot=(0, 2, 0), bevel=0.0)
    for k in range(11):
        b.box((0.0010 + 0.0008 * (k % 3), 0.0002, 0.010), (-0.183 + 0.0035 * k, f - 0.0008, 0.030), "PrintDark", rot=(0, 2, 0), bevel=0.0)
    m.part("Led_Power", weighted=False).box((0.005, 0.002, 0.003), (-0.143, f - 0.0006, 0.060), "LedOff", bevel=0.0)
    for x in (-0.17, 0.17):
        for y in (-0.15, 0.16):
            b.cyl(0.010, foot + 0.001, (x, y, 0), "RubberBlack", segs=8)
    b.xform = Matrix.Rotation(math.pi, 4, "Z")
    y = -d / 2
    b.box((w - 0.02, 0.002, h - 0.022), (0, y, foot + h / 2 - 0.004), "BareZinc", bevel=0.0)
    kit.rj45_socket(m, b, 1, -0.060, 0.032, y - 0.0012, tab_up=True)
    b.box((0.050, 0.003, 0.030), (0.150, y - 0.001, 0.060), "BlackPlastic", bevel=0.001)
    for x, mat, dx in ((0.010, "ConnBlue", 0.032), (0.052, "ConnGreen", 0.012), (0.070, "ConnPurple", 0.012), (0.088, "ConnPink", 0.012)):
        b.box((dx, 0.004, 0.012), (x, y - 0.002, 0.034), mat, bevel=0.001)
    for k in range(3):
        b.box((0.012, 0.0008, 0.072), (-0.110 - 0.026 * k, y - 0.0012, 0.056), "DoorZinc", bevel=0.0)
    for name, x, z in (("Cable_Power", 0.150, 0.060), ("Cable_Vga", 0.010, 0.034), ("Cable_Mouse", 0.052, 0.034), ("Cable_Kbd", 0.070, 0.034)):
        m.marker(name, (x, y - 0.004, z), xform=b.xform)
    save(m, "school_pc_a")


def school_pc_b():
    """2005: a small tower, black and silver, bought because the first ones could not play films. 0.17 x 0.38 x 0.36."""
    m = kit.Model("SchoolPcB")
    b = m.root
    w, d, h, foot = 0.170, 0.38, 0.360, 0.008
    b.box((w, d - 0.03, h - foot), (0, 0.015, foot + (h - foot) / 2), "SchoolCaseDark", bevel=0.002)
    b.box((w + 0.003, 0.034, h - foot + 0.002), (0, -d / 2 + 0.014, foot + (h - foot) / 2), "BlackPlastic", bevel=0.007, segs=2)
    f = -d / 2 - 0.0032
    b.box((0.060, 0.004, h - 0.07), (0, f + 0.001, h / 2), "SilverPlastic", bevel=0.0015)
    b.box((0.148, 0.004, 0.041), (0, f - 0.001, h - 0.062), "SilverPlastic", bevel=0.001)
    b.box((0.126, 0.002, 0.0012), (0, f - 0.0030, h - 0.069), "PortCavity", bevel=0.0)
    b.cyl(0.012, 0.004, (0, f, h - 0.130), "BlackPlastic", rot=(90, 0, 0), segs=16, bevel=0.001)
    for x in (-0.010, 0.010):
        b.box((0.012, 0.002, 0.005), (x, f - 0.0012, 0.120), "PortCavity", bevel=0.0)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 1
    b.text("DH-05A", 0.0070, (0, f - 0.0014, 0.055), "PrintDark")
    kit.TEXT_STEPS = was
    m.part("Led_Power", weighted=False).box((0.012, 0.002, 0.003), (0, f - 0.0012, h - 0.152), "LedOff", bevel=0.0)
    for x in (-0.06, 0.06):
        for y in (-0.14, 0.15):
            b.cyl(0.010, foot + 0.001, (x, y, 0), "RubberBlack", segs=8)
    for k in range(6):
        b.box((0.0008, 0.10, 0.004), (-w / 2 - 0.0002, 0.02, 0.10 + 0.012 * k), "PortCavity", bevel=0.0)
    b.xform = Matrix.Rotation(math.pi, 4, "Z")
    y = -d / 2
    b.box((w - 0.016, 0.002, h - 0.03), (0, y, foot + h / 2 - 0.006), "BareZinc", bevel=0.0)
    kit.rj45_socket(m, b, 1, 0.048, 0.196, y - 0.0012, tab_up=True)
    b.box((0.030, 0.003, 0.050), (-0.045, y - 0.001, 0.310), "BlackPlastic", bevel=0.001)
    for z, mat, dz in ((0.150, "ConnBlue", 0.032), (0.262, "ConnGreen", 0.012), (0.280, "ConnPurple", 0.012)):
        b.box((0.012, 0.004, dz), (0.048, y - 0.002, z), mat, bevel=0.001)
    b.lathe([(0.040, 0.0), (0.038, 0.002), (0.030, 0.001), (0.0, 0.001)], "PortCavity", loc=(-0.028, y - 0.001, 0.215), rot=(90, 0, 0), segs=16, side="up")
    for name, x, z in (("Cable_Power", -0.045, 0.310), ("Cable_Vga", 0.048, 0.150), ("Cable_Mouse", 0.048, 0.262), ("Cable_Kbd", 0.048, 0.280)):
        m.marker(name, (x, y - 0.004, z), xform=b.xform)
    save(m, "school_pc_b")


def keyboard(name, body, keys_mat):
    """A box a key: sixteen of these are in the room, and the bench keyboard in the garage has five thousand triangles."""
    m = kit.Model("SchoolKeyboard")
    b = m.root
    b.box((0.445, 0.155, 0.016), (0, 0, 0.012), body, rot=(3.0, 0, 0), bevel=0.004)
    unit = 0.0190

    def key(x, y, wide):
        b.box((wide, 0.0160, 0.007), (x, y, 0.0220 + y * 0.052), keys_mat, rot=(3, 0, 0), bevel=0.0)
    for y, keys in ((0.060, [1, -1, 1, 1, 1, 1, -.5, 1, 1, 1, 1, -.5, 1, 1, 1, 1]), (0.036, [1] * 13 + [2]), (0.017, [1.5] + [1] * 12 + [1.5]), (-0.002, [1.75] + [1] * 12 + [1.25]),
                    (-0.021, [1.25] + [1] * 11 + [2.75]), (-0.040, [1.5, 1.25, 1.25, 6, 1.25, 1.25, 1.25, 1.25])):
        x = -0.213
        for k in keys:
            if k > 0:
                key(x + unit * k / 2, y, unit * k - 0.0026)
            x += unit * abs(k)
    for j, y in enumerate((0.036, 0.017, -0.002, -0.021, -0.040)):
        for i in range(3):
            if j in (0, 1, 4) or (j == 3 and i == 1):
                key(0.083 + unit * i, y, 0.0164)
        for i in range(4):
            key(0.147 + unit * i, y, 0.0164)
    m.marker("Cable_Out", (0, 0.078, 0.012))
    save(m, name)


def school_keyboard():
    keyboard("school_keyboard", "CasePlastic", "KeyLight")


def school_keyboard_dark():
    keyboard("school_keyboard_dark", "BlackPlastic", "ServerCage")


def school_mouse_over():
    """A mouse on its back. The ring is gone, and the ball sits in glue: they used to be thrown."""
    m = kit.Model("SchoolMouseOver")
    b = m.root
    rounded(b, (0.060, 0.112, 0.028), (0, 0, 0.014), "KeyLight", r=0.012, steps=2, cells=3)
    b.box((0.050, 0.100, 0.002), (0, 0, 0.0280), "CasePlasticDark", bevel=0.0008)
    b.lathe([(0.0165, 0.0292), (0.0150, 0.0298), (0.0130, 0.0294), (0.0125, 0.0230)], "KeyLight", loc=(0, 0.006, 0), segs=18, side="up")
    b.lathe([(0.0128, 0.0270), (0.0118, 0.0300), (0.0070, 0.0335), (0, 0.0345)], "AdapterGrey", loc=(0, 0.006, 0), segs=16, side="up")
    rounded(b, (0.031, 0.022, 0.007), (0.004, 0.001, 0.0300), "SchoolGlue", rot=(0, 0, 25), r=0.003, crown=0.001, steps=2, cells=2)
    b.box((0.012, 0.009, 0.004), (-0.012, 0.016, 0.0302), "SchoolGlue", rot=(0, 0, 40), bevel=0.0015)
    for y in (-0.044, 0.044):
        b.box((0.030, 0.006, 0.0010), (0, y, 0.0292), "PenWhite", bevel=0.0)
    m.marker("Cable_Out", (0, 0.056, 0.012))
    save(m, "school_mouse_over")


def school_tag():
    """A piece of a squared exercise book, taped to the top of a screen. The number goes on Label."""
    m = kit.Model("SchoolTag")
    b = m.root
    b.box((0.066, 0.0006, 0.064), (0, -0.0010, 0.006), "Paper", bevel=0.0)
    b.box((0.034, 0.0004, 0.018), (0.004, -0.0016, -0.022), "MaskingTape", rot=(0, 5, 0), bevel=0.0)
    m.marker("Label", (0, -0.0018, 0.009))
    save(m, "school_tag")


def school_hood():
    """Cardboard round a screen, against the sun from the gap in the curtain. Made by pupils, with a stapler.
    Origin at the upper front edge of the screen."""
    m = kit.Model("SchoolHood")
    b = m.root
    b.box((0.405, 0.24, 0.004), (0, -0.115, 0.004), "Cardboard", rot=(4, 0, 0), bevel=0.0)
    b.box((0.004, 0.235, 0.27), (-0.202, -0.115, -0.130), "Cardboard", rot=(0, 0, 3), bevel=0.0)
    b.box((0.004, 0.20, 0.22), (0.202, -0.098, -0.108), "Cardboard", rot=(0, 0, -5), bevel=0.0)
    for x in (-0.180, 0.180):
        b.box((0.034, 0.10, 0.0006), (x, -0.10, 0.0074), "PackingTape", rot=(4, 0, 6), bevel=0.0)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 2
    b.text("SOLSKYDD", 0.040, (0.0, -0.13, 0.0068), "PrintDark", rot=(-86, 0, 3))
    kit.TEXT_STEPS = was
    save(m, "school_hood")


def school_rack():
    """The cabinet on the back wall, 0.60 x 0.42 x 0.56. The door stands under it: it was always in the way.
    Panel_NN are the twelve sockets that were ever wired, and 24 at the far end, for the staff room. Shelf_Switch and Shelf_Box for what stands in it.
    Origin at the lower edge, on the wall; the floor is 1.24 below."""
    m = kit.Model("SchoolRack")
    b = m.root
    w, h, d, t, steel = 0.60, 0.56, 0.42, 0.012, "SchoolSteel"
    for s in (-1, 1):
        b.box((t, d, h), (s * (w / 2 - t / 2), -d / 2, h / 2), steel, bevel=0.002)
        b.box((0.024, 0.020, h - 0.03), (s * 0.254, -d + 0.05, h / 2), "ScrewZinc", bevel=0.001)
        b.box((0.03, 0.26, 0.003), (s * 0.228, -0.27, 0.3165), "ScrewZinc", bevel=0.0)
    for z in (t / 2, h - t / 2):
        b.box((w, d, t), (0, -d / 2, z), steel, bevel=0.002)
    b.box((w - 0.02, 0.004, h - 0.02), (0, -0.004, h / 2), steel, bevel=0.0)
    b.box((0.50, 0.30, 0.004), (0, -0.215, 0.150), "ScrewZinc", bevel=0.001)      # a shelf of its own for the box: it was never made for a cabinet
    front, z = -d + 0.032, 0.455
    b.box((0.500, 0.004, 0.044), (0, front + 0.012, z), "PanelBlack", bevel=0.0008)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 2
    for i in range(24):
        x = -0.207 + 0.018 * i
        if 12 <= i < 23:
            b.box((0.0125, 0.003, 0.0115), (x, front + 0.009, z - 0.002), "BlackPlastic", bevel=0.0008)
            continue
        b.box((0.0150, 0.010, 0.0160), (x, front + 0.007, z - 0.002), "StripWhite", bevel=0.0008)
        b.quad(0.0117, 0.0100, (x, front + 0.0018, z - 0.002), "PortCavity")
        b.box((0.0088, 0.0008, 0.0008), (x, front + 0.0014, z - 0.0055), "Gold", bevel=0.0)
        m.marker("Panel_%02d" % (i + 1), (x, front + 0.0015, z - 0.002))
        b.text(str(i + 1), 0.0072, (x, front + 0.0096, z + 0.0145), "PrintLight")
    kit.TEXT_STEPS = was
    b.box((0.218, 0.0004, 0.0125), (-0.108, front + 0.0096, 0.4405), "MaskingTape", rot=(0, -0.4, 0), bevel=0.0)
    b.box((0.056, 0.0004, 0.0110), (0.182, front + 0.0096, 0.4400), "MaskingTape", rot=(0, 1.6, 0), bevel=0.0)
    m.marker("Label_Staff", (0.182, front + 0.0092, 0.4400), rot=(0, 1.6, 0))
    m.marker("Label_Strip", (-0.108, front + 0.0092, 0.4405))
    m.marker("Shelf_Switch", (0, -d + 0.135, 0.318))
    m.marker("Shelf_Box", (0.075, -0.225, 0.152))
    m.marker("Label_Top", (0, -d - 0.0008, h - 0.030))
    # 2005: a cheap box with six places, laid in the bottom for the cables that came later. Panel_13 .. Panel_18.
    b.xform = Matrix.Translation((-0.115, -0.352, 0.012)) @ Matrix.Rotation(math.radians(-3), 4, "Z")
    b.box((0.150, 0.050, 0.034), (0, 0.025, 0.017), "CasePlastic", bevel=0.003)
    for i in range(6):
        x = -0.0575 + 0.023 * i
        b.box((0.0165, 0.0012, 0.0165), (x, -0.0004, 0.018), "StripWhite", bevel=0.0004)
        b.quad(0.0117, 0.0100, (x, -0.0012, 0.0175), "PortCavity")
        b.box((0.0088, 0.0004, 0.0008), (x, -0.0014, 0.0135), "Gold", bevel=0.0)
        m.marker("Panel_%02d" % (i + 13), (x, -0.0014, 0.0175), xform=b.xform)
    b.xform = HOME
    for i in range(5):      # and the cables in at the back of it
        b.tube([(0.052 - 0.009 * i, -0.057, -0.004), (0.050 - 0.010 * i, -0.075, 0.016), (-0.02 - 0.022 * i, -0.18, 0.016), (-0.07 - 0.020 * i, -0.302, 0.022)], 0.0028, ["CoilBlue", "FibreYellow", "CoilBlue", "CoilGrey", "CoilBlue"][i], segs=5, step=0.03)
    b.tube([(-0.44, -0.020, -0.005), (-0.30, -0.030, 0.10), (-0.27, -0.05, 0.030), (-0.22, -0.20, 0.016), (-0.180, -0.302, 0.022)], 0.0028, "CoilGrey", segs=5, step=0.03)
    # The hole for the strip's lead, low at the back.
    kit.drilled(m, b, (-(w / 2 - t / 2), -0.060, 0.035), "x", radius=0.0085, deep=t / 2)
    # And one for what goes out to the line, low at the front.
    kit.drilled(m, b, (-(w / 2 - t / 2), -0.401, 0.060), "x", radius=0.0120, deep=t / 2)
    # The door, off its hinges, leaning on the wall below.
    b.xform = Matrix.Translation((-0.06, -0.115, -1.235)) @ Matrix.Rotation(math.radians(-9), 4, "X")
    for x, sx, dz, sz in ((-0.265, 0.05, 0.26, 0.52), (0.265, 0.05, 0.26, 0.52), (0, 0.48, 0.025, 0.05), (0, 0.48, 0.495, 0.05)):
        b.box((sx, 0.018, sz), (x, 0, dz), steel, bevel=0.002)
    b.quad(0.48, 0.42, (0, 0, 0.26), "SchoolPane")
    b.cyl(0.010, 0.008, (0.265, -0.009, 0.26), "Chrome", rot=(90, 0, 0), segs=12)
    b.xform = HOME
    save(m, "school_rack")


def school_socket_box():
    """2005: one socket in a box of its own, for a table that has none. Port at Mouth, the cable goes out behind at Tail."""
    m = kit.Model("SchoolSocketBox")
    b = m.root
    b.box((0.046, 0.058, 0.028), (0, 0, 0.014), "CasePlastic", bevel=0.003)
    b.box((0.0165, 0.0012, 0.0165), (0, -0.0294, 0.015), "StripWhite", bevel=0.0004)
    b.quad(0.0117, 0.0100, (0, -0.0302, 0.0145), "PortCavity")
    b.box((0.0088, 0.0004, 0.0008), (0, -0.0304, 0.0105), "Gold", bevel=0.0)
    m.marker("Mouth", (0, -0.0304, 0.0145))
    m.marker("Tail", (0.010, 0.029, 0.008), (0, 0, 180))
    save(m, "school_socket_box")


# ------------------------------------------------------------------------ what belongs to the geography
def school_cupboard():
    """Oak with glass doors, locked since 2001. Stones with numbers, and atlases."""
    m = kit.Model("SchoolCupboard")
    b = m.root
    w, d, h = 0.92, 0.42, 1.86
    for s in (-1, 1):
        upright(b, (0.022, d, h), (s * (w / 2 - 0.011), 0, h / 2), "SchoolOak", bevel=0.002)
    for z in (0.05, 0.66, 0.98, 1.27, 1.55, h - 0.012):
        b.box((w - 0.044, d - 0.03, 0.022), (0, 0.010, z), "SchoolOak", bevel=0.002)
    b.box((w + 0.02, d + 0.015, 0.022), (0, 0, h), "SchoolOak", bevel=0.004)
    b.box((w - 0.03, 0.008, h - 0.05), (0, d / 2 - 0.006, h / 2), "SchoolBirch", bevel=0.0)
    glass = m.part("Pane", weighted=False)
    y = -d / 2 + 0.012
    for s in (-1, 1):
        x = s * 0.218
        upright(b, (0.430, 0.020, 0.60), (x, y, 0.355), "SchoolOak", bevel=0.002)
        for dx in (-0.195, 0.195):
            upright(b, (0.042, 0.020, 1.17), (x + dx, y, 1.255), "SchoolOak", bevel=0.002)
        for z in (0.692, 1.818):
            b.box((0.350, 0.020, 0.044), (x, y, z), "SchoolOak", bevel=0.002)
        glass.quad(0.352, 1.09, (x, y, 1.255), "SchoolPane")
        b.cyl(0.009, 0.012, (s * 0.022, y - 0.010, 1.18), "BrassPin", rot=(90, 0, 0), segs=12, bevel=0.002)
    rng = random.Random(12)
    kinds = ["SchoolStone", "StoneRose", "StoneOre", "StoneQuartz", "SchoolStone", "StoneWarm"]
    for z in (0.991, 1.281):
        x = -0.36
        while x < 0.36:
            r = rng.uniform(0.030, 0.052)
            y = rng.uniform(-0.05, 0.07)
            rounded(b, (r * 2, r * rng.uniform(1.3, 1.9), r * rng.uniform(1.0, 1.5)), (x, y, z + r * 0.62), kinds[rng.randrange(6)], rot=(rng.uniform(-10, 10), rng.uniform(-10, 10), rng.uniform(0, 180)), r=r * 0.4, steps=1, cells=2)
            b.box((0.030, 0.0006, 0.016), (x, y - r - 0.016, z + 0.008), "PaperOld", rot=(-25, 0, rng.uniform(-8, 8)), bevel=0.0)
            x += r + rng.uniform(0.065, 0.13)
    for k in range(13):     # atlases, all the same and all used differently
        lean = 0 if k < 11 else -9
        b.box((0.024, 0.24, 0.255 - 0.004 * (k % 3)), (-0.40 + 0.030 * k + (0.02 if lean else 0), -0.03 + 0.008 * (k % 4), 0.671 + 0.128), ["BookCloth", "BookCloth", "BookClothWorn"][k % 3], rot=(0, lean, 0), bevel=0.002)
    for z, hh, mat, turn in ((1.586, 0.05, "Greyboard", 2), (1.6285, 0.035, "PaperOld", -4), (1.676, 0.06, "Cardboard", 7)):
        b.box((0.30, 0.24, hh), (0.18, 0.0, z), mat, rot=(0, 0, turn), bevel=0.002)
    save(m, "school_cupboard")


def school_globe():
    """Europe and Africa towards the front, worn by fingers."""
    m = kit.Model("SchoolGlobe")
    b = m.root
    b.lathe([(0, 0), (0.095, 0), (0.095, 0.010), (0.030, 0.022), (0.014, 0.050), (0.012, 0.075), (0, 0.075)], "SchoolOak", segs=24)
    b.xform = Matrix.Translation((0, 0, 0.245)) @ Matrix.Rotation(math.radians(23.5), 4, "Y") @ Matrix.Rotation(math.radians(-115), 4, "Z")
    n = 12
    b.lathe([(0.150 * math.sin(math.pi * k / n), 0.150 * math.cos(math.pi * k / n)) for k in range(n + 1)], "SchoolSea", segs=24)

    def spot(lon, lat):
        a, c = math.radians(lon), math.radians(lat)
        return Vector((math.cos(c) * math.cos(a), math.cos(c) * math.sin(a), math.sin(c))) * 0.1525
    for mat, pts in (("MapE", [(28, 69), (60, 70), (100, 76), (140, 72), (178, 68), (160, 60), (140, 54), (131, 43), (110, 50), (80, 50), (60, 43), (45, 42), (30, 46), (23, 54)]),
                     ("MapD", [(-10, 36), (3, 43), (20, 40), (30, 46), (23, 54), (28, 69), (15, 68), (5, 60), (-5, 48)]), ("MapA", [(-17, 15), (-6, 35), (10, 37), (32, 31), (43, 12), (51, 11), (40, -15), (30, -32), (18, -34), (12, -5), (8, 5), (-8, 5)]),
                     ("MapB", [(45, 42), (60, 43), (80, 50), (110, 50), (131, 43), (121, 30), (108, 15), (100, 14), (90, 22), (78, 8), (68, 24), (52, 26), (45, 13), (36, 32)]),
                     ("MapC", [(-80, 9), (-60, 10), (-35, -6), (-48, -27), (-68, -54), (-75, -45), (-71, -18), (-81, -5)]), ("MapB", [(-165, 66), (-125, 71), (-80, 72), (-56, 52), (-75, 38), (-81, 25), (-97, 26), (-80, 9), (-105, 20), (-124, 40), (-135, 58)]),
                     ("MapC", [(114, -22), (130, -12), (142, -11), (153, -27), (147, -38), (131, -32), (115, -34)])):
        cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        for p, q in zip(pts, pts[1:] + pts[:1]):
            for i in range(4):          # fans, in rings, so that they follow the ball
                u0, u1 = i / 4, (i + 1) / 4
                a0, a1, b0, b1 = [spot(cx + (e[0] - cx) * u, cy + (e[1] - cy) * u) for e, u in ((p, u0), (p, u1), (q, u0), (q, u1))]
                tri = [a0, a1, b1] + ([b0] if i else [])
                if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(tri[0]) < 0:
                    tri.reverse()
                b.poly(tri, mat)
    b.xform = HOME
    b.tube([(0.166 * math.sin(math.radians(a)), 0, 0.245 + 0.166 * math.cos(math.radians(a))) for a in range(18, 206, 12)], 0.0045, "BrassPin", segs=6, step=0.03)
    save(m, "school_globe")


def school_papers():
    """The board of cork and what is pinned to it. Origin on the wall, at its middle. 1.40 x 0.90.
    Sheet_Rules 0.42 x 0.62, Sheet_Turns 0.297 x 0.42, Sheet_Lunch 0.21 x 0.297, Sheet_Lost 0.21 x 0.16: markers at the upper edge."""
    m = kit.Model("SchoolPapers")
    b = m.root
    b.box((1.40, 0.012, 0.90), (0, -0.006, 0), "SchoolCork", bevel=0.0)
    for s in (-1, 1):
        b.box((1.44, 0.020, 0.026), (0, -0.010, s * 0.452), "SchoolOak", bevel=0.003)
        b.box((0.026, 0.0202, 0.93), (s * 0.708, -0.010, 0), "SchoolOak", bevel=0.003)

    def pin(x, y, z, colour):
        b.lathe([(0, 0.009), (0.0042, 0.008), (0.0045, 0.004), (0.0015, 0.001)], colour, loc=(x, y, z), rot=(90, 0, 0), segs=8, side="up")

    def sheet(name, x, z, w, h, turn, mat, pins, curl=0.0):
        b.xform = Matrix.Translation((x, -0.0125, z)) @ Matrix.Rotation(math.radians(turn), 4, "Y")
        kit.sheet(b, w, h, lambda u, v: 0.0008 + curl * (1 - v) ** 3 * (0.3 + 0.7 * u), mat, nx=3, ny=5)
        for px, pz, colour in pins:
            pin(px * w, -0.0016, pz * h, colour)
        m.marker("Sheet_" + name, (0, -0.0022, h / 2), xform=b.xform)
        b.xform = HOME
    sheet("Rules", -0.42, 0.03, 0.42, 0.62, 0.7, "CopyPaper", ((-0.44, 0.46, "PrintRed"), (0.45, 0.465, "PenBlue"), (-0.45, -0.46, "KeyBack"), (0.45, -0.465, "PrintRed")))
    sheet("Turns", 0.065, 0.09, 0.297, 0.42, -1.6, "Paper", ((-0.42, 0.46, "KeyBack"), (0.44, 0.45, "KeyBack")))
    sheet("Lunch", 0.42, 0.20, 0.21, 0.297, 2.4, "CarbonYellow", ((0.0, 0.46, "PrintRed"),))
    sheet("Lost", 0.47, -0.21, 0.21, 0.16, -4.0, "PaperOld", ((0.02, 0.42, "PenBlue"),))
    # Pins that hold nothing, and the corner of something torn down.
    for x, z, c in ((0.21, -0.30, "PrintRed"), (0.02, -0.36, "KeyBack"), (0.61, 0.38, "PenBlue"), (-0.665, 0.37, "KeyBack")):
        pin(x, -0.0125, z, c)
    b.poly([(0.185, -0.0132, -0.290), (0.225, -0.0132, -0.315), (0.215, -0.0132, -0.285)], "CopyPaper")
    save(m, "school_papers")


def school_plan():
    """The way out, in a frame. Every school has one, and it shows the room as it was before 2001."""
    m = kit.Model("SchoolPlan")
    b = m.root
    b.box((0.315, 0.012, 0.228), (0, -0.006, 0), "SchoolAlu", bevel=0.003)
    b.box((0.297, 0.001, 0.210), (0, -0.0124, 0), "PaperGloss", bevel=0.0)
    f = -0.0133
    b.box((0.297, 0.0003, 0.030), (0, f, 0.090), "LeafGreen", bevel=0.0)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 2
    b.text("UTRYMNINGSPLAN", 0.0170, (0, f - 0.0006, 0.090), "PenWhite", bold=True)
    b.text("Du är här", 0.0085, (-0.072, f - 0.0006, -0.044), "PrintRed")
    b.text("Samling på fotbollsplanen", 0.0085, (0, f - 0.0006, -0.091), "PrintDark")
    kit.TEXT_STEPS = was
    for x0, x1, z0, z1 in ((-0.13, 0.13, 0.055, 0.055), (-0.13, 0.13, -0.075, -0.075), (-0.13, -0.13, -0.075, 0.055), (0.13, 0.13, -0.075, 0.055), (-0.13, 0.13, 0.008, 0.008), (-0.13, 0.13, -0.022, -0.022),
                           (-0.04, -0.04, 0.008, 0.055), (0.05, 0.05, 0.008, 0.055), (-0.02, -0.02, -0.075, -0.022), (0.06, 0.06, -0.075, -0.022)):
        b.box((abs(x1 - x0) + 0.0016, 0.0003, abs(z1 - z0) + 0.0016), ((x0 + x1) / 2, f, (z0 + z1) / 2), "PrintDark", bevel=0.0)
    b.cyl(0.0042, 0.0006, (-0.072, f, -0.033), "PrintRed", rot=(90, 0, 0), segs=12)
    b.box((0.17, 0.0003, 0.0030), (0.020, f - 0.0002, -0.007), "LeafGreen", bevel=0.0)
    b.poly([(0.105, f - 0.0006, -0.015), (0.122, f - 0.0006, -0.007), (0.105, f - 0.0006, 0.001)], "LeafGreen")
    save(m, "school_plan")


# ------------------------------------------------------------------------ what lies about
def school_lost():
    """The box of lost things, on the sill. One mitten in it is from a pupil who has children here now."""
    m = kit.Model("SchoolLost")
    b = m.root
    w, d, h = 0.42, 0.24, 0.20
    for x, y, sx, sy in ((-w / 2, 0, 0.005, d), (w / 2, 0, 0.005, d), (0, -d / 2, w, 0.005), (0, d / 2, w, 0.005)):
        b.box((sx, sy, h), (x, y, h / 2), "Cardboard", bevel=0.001)
    b.box((w, d, 0.005), (0, 0, 0.003), "Cardboard", bevel=0.0)
    rng = random.Random(4)
    for k, mat in enumerate(("MittenRed", "SchoolBagGrey", "SchoolJacketGreen", "WoolBrown", "SchoolJacketPink", "MittenRed")):
        rounded(b, (rng.uniform(0.12, 0.18), rng.uniform(0.08, 0.12), 0.07), (rng.uniform(-0.10, 0.10), rng.uniform(-0.03, 0.03), 0.12 + 0.017 * k), mat, rot=(rng.uniform(-22, 22), rng.uniform(-22, 22), rng.uniform(0, 180)), r=0.03, crown=0.01, steps=2, cells=2)
    b.xform = Matrix.Translation((0.11, -0.01, 0.245)) @ Matrix.Rotation(math.radians(35), 4, "Z") @ Matrix.Rotation(math.radians(20), 4, "X")      # one shoe
    rounded(b, (0.085, 0.22, 0.075), (0, 0, 0.040), "SchoolCanvas", r=0.034, steps=2, cells=2)
    b.box((0.090, 0.225, 0.016), (0, 0, 0.0), "SchoolBlue", bevel=0.004)
    b.xform = HOME
    m.marker("Label", (-0.05, -d / 2 - 0.0034, 0.085))
    save(m, "school_lost")


def bag(name, mat, trim, badges, fat):
    m = kit.Model("SchoolBag")
    b = m.root
    b.xform = Matrix.Translation((0, 0, 0.010)) @ Matrix.Rotation(math.radians(-11), 4, "X")
    rounded(b, (0.31, 0.17 * fat, 0.42), (0, 0, 0.215), mat, r=0.065, steps=3, cells=3)
    front = -0.085 * fat
    rounded(b, (0.25, 0.09, 0.22), (0.004, front - 0.018, 0.145), mat, r=0.036, steps=2, cells=3)
    rod(b, [(-0.12, front - 0.050, 0.225), (0.0, front - 0.058, 0.232), (0.12, front - 0.050, 0.225)], 0.003, trim, segs=5)
    b.box((0.008, 0.004, 0.030), (0.112, front - 0.062, 0.208), "ScrewZinc", rot=(0, 14, 0), bevel=0.001)
    for s in (-1, 1):
        rod(b, [(s * 0.075, 0.082 * fat, 0.375), (s * 0.115, 0.150 * fat, 0.26), (s * 0.13, 0.115 * fat, 0.11), (s * 0.135, 0.07 * fat, 0.045)], 0.011, trim, bend=0.06, segs=6)
    rod(b, [(-0.045, 0.055 * fat, 0.425), (-0.035, 0.055 * fat, 0.47), (0.035, 0.055 * fat, 0.468), (0.045, 0.055 * fat, 0.425)], 0.006, trim, bend=0.02, segs=6)
    if badges:
        for x, z, r, c in ((-0.07, 0.13, 0.016, "KeyBack"), (-0.035, 0.155, 0.012, "PrintRed")):
            b.lathe([(0, 0.004), (r * 0.9, 0.003), (r, 0.0)], c, loc=(x, front - 0.0632, z), rot=(90, 0, 0), segs=14, side="up")
    b.xform = HOME
    save(m, name)


def school_bag():
    bag("school_bag", "SchoolBagRed", "BlackPlastic", True, 1.0)


def school_bag_grey():
    bag("school_bag_grey", "SchoolBagGrey", "SchoolJacketGreen", False, 0.72)


def school_jacket():
    """Over the back of a school_chair, and placed as the chair is. One sleeve is on the floor."""
    m = kit.Model("SchoolJacket")
    b = m.root
    mat, segs = "SchoolJacketBlue", 16
    first = None
    for side in (-1, 1):         # in front of the back and behind it
        rows = []
        for k in range(7):
            t, row = k / 6, []
            for i in range(segs + 1):
                u = 2 * i / segs - 1
                y = 0.205 + side * (0.020 + 0.024 * min(1, 3 * t) + 0.010 * math.sin(7 * u + 3 * t + side) * t) + 0.016 * (1 - t) - 0.022 * u * u
                z = 0.812 - (0.44 if side > 0 else 0.20) * t - 0.030 * u * u + 0.014 * math.sin(5 * u + side) * t
                row.append((u * (0.205 + 0.028 * t), y, z))
            rows.append(row)
        grid(b, rows, mat, both=True)
        if first:
            grid(b, [first, rows[0]], mat, both=True)
        first = rows[0]
    rod(b, [(-0.22, 0.215, 0.76), (-0.262, 0.225, 0.52), (-0.255, 0.255, 0.26), (-0.285, 0.29, 0.045), (-0.34, 0.33, 0.034)], 0.036, mat, bend=0.08, segs=8)
    rod(b, [(0.215, 0.215, 0.76), (0.250, 0.235, 0.55), (0.238, 0.250, 0.36)], 0.036, mat, bend=0.08, segs=8)
    rounded(b, (0.24, 0.06, 0.15), (0.01, 0.275, 0.72), mat, rot=(8, 0, 4), r=0.026, steps=2, cells=3)
    save(m, "school_jacket")


def school_pencils():
    """A pencil case with its insides out, and a bitten eraser."""
    m = kit.Model("SchoolPencils")
    b = m.root
    rounded(b, (0.20, 0.075, 0.040), (0, 0, 0.020), "TowelTeal", rot=(0, 0, 12), r=0.018, steps=2, cells=3)
    for k, (x, y, turn, mat) in enumerate(((0.10, -0.075, -20, "WarnYellow"), (0.02, -0.090, 35, "PrintRed"), (-0.07, -0.082, 4, "WarnYellow"))):
        b.cyl(0.0036, 0.12 + 0.03 * k, (x, y, 0.0036), mat, rot=(90, 0, turn), segs=6)
    b.box((0.034, 0.018, 0.012), (0.135, -0.045, 0.006), "GloveWhite", rot=(0, 0, 33), bevel=0.004)
    save(m, "school_pencils")


def school_book():
    m = kit.Model("SchoolBook")
    b = m.root
    for s in (-1, 1):
        b.box((0.170, 0.210, 0.004), (s * 0.085, 0, 0.0045), "Paper", rot=(0, s * -1.6, 0), bevel=0.0)
        b.box((0.174, 0.214, 0.0012), (s * 0.087, 0, 0.0012), "StadsnatGreen", bevel=0.0)
        for k in range(11):
            if not (s > 0 and k > 6):
                b.box((0.135 - 0.03 * ((k * 7 + s) % 3), 0.0011, 0.0002), (s * 0.085 - 0.004 * (k % 2), 0.080 - 0.015 * k, 0.0068), "PenBlue", rot=(0, s * -1.6, 0.6), bevel=0.0)
    save(m, "school_book")


def school_laptop():
    """The teacher's own, dark grey, brought from home every day. Port_01 on its left side."""
    m = kit.Model("SchoolLaptop")
    b = m.root
    b.box((0.330, 0.240, 0.024), (0, 0, 0.015), "LaptopDeck", bevel=0.004, segs=2)
    b.box((0.285, 0.100, 0.0010), (0, 0.030, 0.0272), "BlackPlastic", bevel=0.0)
    for j in range(5):
        for i in range(13):
            b.box((0.0180, 0.0160, 0.0022), (-0.129 + 0.0215 * i, 0.068 - 0.019 * j, 0.0282), "ServerCage", bevel=0.0)
    b.box((0.075, 0.045, 0.0008), (0, -0.075, 0.0272), "LaptopLid", bevel=0.0)
    lid = Matrix.Translation((0, 0.118, 0.026)) @ Matrix.Rotation(math.radians(-16), 4, "X")
    b.xform = lid
    b.box((0.330, 0.012, 0.228), (0, 0.004, 0.116), "LaptopLid", bevel=0.004, segs=2)
    b.box((0.316, 0.001, 0.214), (0, -0.0024, 0.116), "ScreenBezel", bevel=0.0)
    screen = m.part("Screen", weighted=False)
    screen.xform = lid
    screen.quad(0.286, 0.186, (0, -0.0034, 0.120), "ScreenGlass")
    b.xform = Matrix.Translation((-0.165, 0.02, 0)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    kit.rj45_socket(m, b, 1, 0.0, 0.0150, -0.0004, tab_up=False, lamp_z=0.0235)
    b.xform = HOME
    m.marker("Cable_Power", (-0.10, 0.121, 0.014))
    save(m, "school_laptop")


def school_teacher_things():
    """On the teacher's desk: a register, a heap of tests, a pot of pens, and the pointer for the old map.
    Placed as the desk is, on its top; the pointer lies along the edge towards the class."""
    m = kit.Model("SchoolTeacherThings")
    b = m.root
    b.box((0.24, 0.31, 0.022), (0.50, 0.08, 0.011), "BookCloth", rot=(0, 0, 7), bevel=0.003)
    rng = random.Random(9)
    for k in range(7):
        b.box((0.21, 0.297, 0.0016), (-0.52 + rng.uniform(-0.01, 0.01), 0.08 + rng.uniform(-0.01, 0.01), 0.001 + 0.0017 * k), "CopyPaper", rot=(0, 0, rng.uniform(-7, 5)), bevel=0.0)
    b.lathe([(0, 0.004), (0.034, 0.0), (0.038, 0.004), (0.038, 0.095), (0.035, 0.095), (0.034, 0.012), (0, 0.012)], "PotTerra", loc=(0.30, -0.20, 0), segs=16)
    for k in range(6):
        a = k * 1.1
        b.cyl(0.0040, 0.165, (0.30 + 0.012 * math.cos(a), -0.20 + 0.012 * math.sin(a), 0.014), ["PrintRed", "PenBlue", "WarnYellow", "PrintDark", "PrintRed", "LeafGreen"][k], rot=(9 * math.sin(a), 9 * math.cos(a), 0), segs=6)
    b.tube([(-0.66, -0.30, 0.007), (0.36, -0.27, 0.007)], 0.0065, "SchoolBirch", segs=8, smooth=False)
    b.lathe([(0, 0), (0.007, 0), (0.005, 0.022), (0, 0.024)], "PrintRed", loc=(-0.655, -0.30, 0.007), rot=(0, -90, 2), segs=8)
    m.marker("Label_Top", (-0.52, 0.08, 0.0130), (-90, 0, 0))
    save(m, "school_teacher_things")


def school_bin():
    """Origin on the floor. The part Full is what a day leaves in it."""
    m = kit.Model("SchoolBin")
    m.root.lathe([(0, 0.002), (0.105, 0.002), (0.108, 0.006), (0.138, 0.32), (0.143, 0.325), (0.136, 0.325), (0.106, 0.012), (0, 0.012)], "SchoolSteel", segs=22)
    full = m.part("Full")
    rng = random.Random(6)
    for k in range(13):         # crumpled: a few points, and paper pulled round them
        r, a, far = rng.uniform(0.028, 0.046), rng.uniform(0, 6.28), rng.uniform(0.02, 0.075)
        ball = bmesh.new()
        for _ in range(16):
            v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 0.8))).normalized() * r * rng.uniform(0.72, 1.1)
            ball.verts.new(v)
        bmesh.ops.convex_hull(ball, input=ball.verts)
        bmesh.ops.recalc_face_normals(ball, faces=ball.faces)
        middle = Vector((far * math.cos(a), far * math.sin(a), 0.23 + 0.009 * k))
        for face in ball.faces:
            full.poly([v.co + middle for v in face.verts], ["CopyPaper", "Paper", "CarbonYellow"][k % 3])
        ball.free()
    save(m, "school_bin")


def school_plant():
    """A geranium that Agneta waters and nobody else has noticed. For a sill of 0.2 m."""
    m = kit.Model("SchoolPlant")
    b = m.root
    b.lathe([(0, 0.0), (0.050, 0.0), (0.064, 0.090), (0.069, 0.092), (0.069, 0.108), (0.062, 0.108), (0.060, 0.094), (0, 0.090)], "PotTerra", segs=18)
    b.lathe([(0, 0.0), (0.085, 0.0), (0.094, 0.014), (0.090, 0.014), (0.080, 0.004), (0, 0.004)], "SaucerBlue", segs=18)
    rng = random.Random(21)
    for k in range(7):
        a = k * 2.4 + rng.uniform(-0.3, 0.3)
        reach, tall = rng.uniform(0.03, 0.09), rng.uniform(0.12, 0.27)
        tip = Vector((reach * math.cos(a), reach * math.sin(a), 0.095 + tall))
        b.tube([(0.02 * math.cos(a), 0.02 * math.sin(a), 0.09), (0.6 * tip.x, 0.6 * tip.y, 0.09 + tall * 0.55), tuple(tip)], 0.0035, "LeafDark", segs=5, step=0.04)
        for j in range(6):
            t, r = a + j * 1.05, rng.uniform(0.022, 0.036)
            c = tip + Vector((0.040 * math.cos(t), 0.040 * math.sin(t), rng.uniform(-0.09, 0.01)))
            leaf = [c + Vector((r * math.cos(6.283 * i / 7), r * math.sin(6.283 * i / 7), 0.35 * r * math.sin(12.566 * i / 7 + t))) for i in range(7)]
            b.poly(leaf, "LeafDry" if (j * 5 + k) % 13 == 3 else ["LeafGreen", "LeafGreen", "LeafDark"][(j + k) % 3])
            b.poly([p - Vector((0, 0, 0.0006)) for p in leaf[::-1]], "LeafDark")
        if k in (1, 4, 5):
            for j in range(6):
                b.lathe([(0, 0.0), (0.011, 0.006), (0, 0.012)], "PetalRed", loc=(tip.x + 0.016 * math.cos(j * 1.05), tip.y + 0.016 * math.sin(j * 1.05), tip.z + 0.012), segs=5)
    save(m, "school_plant")


MAKERS = [school_map, school_pc_a, school_pc_b, school_keyboard, school_keyboard_dark, school_mouse_over, school_tag, school_hood, school_socket_box, school_rack, school_cupboard, school_globe,
          school_papers, school_plan, school_lost, school_bag, school_bag_grey, school_jacket, school_pencils, school_book, school_laptop, school_teacher_things, school_bin, school_plant]

if __name__ == "__main__":
    make(MAKERS)
    print("SCHOOL_THINGS_OK")
