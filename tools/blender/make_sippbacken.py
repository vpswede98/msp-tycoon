"""Sippbacken, the home: the house's own parts. Trim, rails, trunking, windows, curtains, doors, lamps.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken.py

Only some of them:  set ONLY=sipp_trim,sipp_rail  before the command.

A brick house from 1971, painted in 1996. The front faces -Y. Things that stand have their origin at the bottom centre, things on a
wall have it on the wall, with the room at -Y. A door leaf has its origin at the hinge, on the floor, and goes along +X; the one that
ends in _r goes along -X. sipp_trim, sipp_rail, sipp_trunks and sipp_corridor_things are written in room coordinates, those of
tools/godot/build_sippbacken.gd, through at(x, y, z).

This file is also what make_sippbacken_office.py, _hall.py and _day.py build with.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402

_only = os.environ.pop("ONLY", "")
os.environ["ONLY"] = "nothing"
import make_clinic  # noqa: E402
from make_clinic import at, fillet, letters, lever, ribbon, rod, rounded, screw, scuffs, upright  # noqa: E402,F401
os.environ["ONLY"] = _only

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in _only.split(",") if n]
HOME = Matrix.Identity(4)
MAKERS = {}
kit.MATERIALS.update({
    # The house
    "SippBeech": ("#B9905F", 0.0, 0.42, 0.0, 1.0),
    "SippBeechPale": ("#CDAA7C", 0.0, 0.5, 0.0, 1.0),
    "SippBeechWorn": ("#A07A50", 0.0, 0.36, 0.0, 1.0),
    "SippRail": ("#A9804F", 0.0, 0.30, 0.0, 1.0),
    "SippTrim": ("#D3CDBB", 0.0, 0.42, 0.0, 1.0),
    "SippCove": ("#5C6455", 0.0, 0.4, 0.0, 1.0),
    "SippKick": ("#9DA09A", 0.7, 0.45, 0.0, 1.0),
    "SippSill": ("#7D7B73", 0.0, 0.4, 0.0, 1.0),
    "SippPane": ("#B8C4C6", 0.0, 0.05, 0.0, 0.05),
    "SippWired": ("#A9B7B2", 0.0, 0.08, 0.0, 0.16),
    "SippWire": ("#5F6664", 0.3, 0.5, 0.0, 1.0),
    "SippDome": ("#FFE6C2", 0.0, 0.3, 1.9, 1.0),
    "SippDomeOff": ("#CFC9B8", 0.0, 0.3, 0.0, 1.0),
    "SippCurtain": ("#C7B88F", 0.0, 0.95, 0.0, 1.0),
    "SippCurtainBlue": ("#5F7F99", 0.0, 0.95, 0.0, 1.0),
    "SippCurtainRed": ("#8C3F38", 0.0, 0.95, 0.0, 1.0),
    "SippLace": ("#DAD5C6", 0.0, 0.95, 0.0, 1.0),
    "SippWine": ("#6B2F33", 0.0, 0.92, 0.0, 1.0),
    "SippWineWorn": ("#84504C", 0.0, 0.95, 0.0, 1.0),
    "SippSteel": ("#A6A9AB", 0.8, 0.34, 0.0, 1.0),
    "SippExit": ("#1F7A4C", 0.0, 0.4, 0.9, 1.0),
    "SippExitWhite": ("#E8F2EA", 0.0, 0.4, 1.3, 1.0),
    "SippInk": ("#2B2E35", 0.0, 0.8, 0.0, 1.0),
    "SippPenBlue": ("#2C3A6B", 0.0, 0.7, 0.0, 1.0),
    "SippPenRed": ("#A23127", 0.0, 0.7, 0.0, 1.0),
    "SippAnemone": ("#4D5FA8", 0.0, 0.7, 0.0, 1.0),
    "SippStamen": ("#E0D9A8", 0.0, 0.7, 0.0, 1.0),
    "SippLingon": ("#93261F", 0.0, 0.35, 0.0, 1.0),
    "SippLingonLeaf": ("#3C5230", 0.0, 0.45, 0.0, 1.0),
    "SippStraw": ("#C2A055", 0.0, 0.8, 0.0, 1.0),
    "SippRibbon": ("#A32A22", 0.0, 0.6, 0.0, 1.0),
    "SippPhotoPale": ("#CFC3A3", 0.0, 0.35, 0.0, 1.0),
    "SippPhotoMid": ("#8E8268", 0.0, 0.35, 0.0, 1.0),
    "SippPhotoDark": ("#453D31", 0.0, 0.35, 0.0, 1.0),
    "SippCrayonA": ("#C4452F", 0.0, 0.8, 0.0, 1.0),
    "SippCrayonB": ("#3D74A8", 0.0, 0.8, 0.0, 1.0),
    "SippCrayonC": ("#4F8A3F", 0.0, 0.8, 0.0, 1.0),
    "SippCrayonD": ("#D8A92F", 0.0, 0.8, 0.0, 1.0),
    "SippBakelite": ("#2E2320", 0.0, 0.25, 0.0, 1.0),
    "SippLeather": ("#4B3524", 0.0, 0.5, 0.0, 1.0),
    "SippSheet": ("#D2D3CD", 0.0, 0.95, 0.0, 1.0),
    "SippTowelBlue": ("#8FA3AE", 0.0, 0.97, 0.0, 1.0),
    "SippTowelYellow": ("#CDB77E", 0.0, 0.97, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def run(makers):
    for name, make in makers.items():
        if not ONLY or name in ONLY:
            make()


# ------------------------------------------------------------------------ small helpers
def cloth(part, x0, x1, z0, z1, y, mat, folds, deep, seed, flare=0.0, cols=5, rows=4, under=None):
    """Hanging cloth that faces -Y, in folds. flare: how much wider its foot is. under(u): how far up its lower edge is."""
    rng = random.Random(seed)
    phase, second = rng.uniform(0, 6), rng.uniform(1.3, 1.9)
    n = max(4, folds * cols)
    for back in (False, True):
        grid = []
        for j in range(rows + 1):
            v = j / rows
            line = []
            for i in range(n + 1):
                u = i / n
                low = z0 + (under(u) if under else 0.0)
                z = low + (z1 - low) * v
                wide = 1.0 + flare * (1 - v)
                x = (x0 + x1) / 2 + (u - 0.5) * (x1 - x0) * wide
                wave = math.sin(phase + u * folds * 2 * math.pi) + 0.35 * math.sin(phase * 2 + u * folds * second * 2 * math.pi)
                line.append((x, y - deep * (0.55 + 0.45 * (1 - v)) * wave + (0.0012 if back else 0.0), z))
            grid.append(line)
        _skin(part, grid, mat, back)


def _skin(part, grid, mat, flip=False):
    import bmesh
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    verts = [[tmp.verts.new(p) for p in line] for line in grid]
    for j in range(len(verts) - 1):
        for i in range(len(verts[0]) - 1):
            quad = [verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]]
            if flip:
                quad.reverse()
            face = tmp.faces.new(quad)
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co.x + loop.vert.co.y, loop.vert.co.z)
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def oval_face(part, cx, cz, rx, rz, y, mat, n=16, turn=0.0):
    """A flat oval that faces -Y."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    points = []
    for i in range(n):
        a = 2 * math.pi * i / n
        u, v = rx * math.cos(a), rz * math.sin(a)
        points.append((cx + u * c - v * s, y, cz + u * s + v * c))
    part.poly(points, mat)


def anemone(part, cx, cz, r, y, missing=2, mat="SippAnemone", turn=14.0):
    """The home's mark: a blue anemone with six petals, of which one is gone. Flat, facing -Y."""
    for i in range(6):
        if i == missing:
            continue
        a = math.radians(turn + 60 * i)
        oval_face(part, cx + math.cos(a) * r * 0.60, cz + math.sin(a) * r * 0.60, r * 0.42, r * 0.27, y - 0.0001 * i, mat, 12, math.degrees(a))
    oval_face(part, cx, cz, r * 0.17, r * 0.17, y - 0.0009, "SippStamen", 10)


def paper_on(part, w, h, x, z, y, mat="CopyPaper", turn=0.0, curl=0.003):
    """A sheet on a wall or a door that faces -Y, hung a little askew. Returns the frame to write in."""
    keep = part.xform.copy()
    part.xform = keep @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Y")
    kit.sheet(part, w, h, lambda u, v: 0.0006 + curl * max(0.0, 0.35 - v) ** 2 * 8, mat, nx=2, ny=5)
    return keep


def scrawl(part, x0, x1, z, y, mat, seed, high=0.004, thick=0.0011):
    """A line somebody has written, too small to be read."""
    rng = random.Random(seed)
    x = x0
    while x < x1:
        w = min(rng.uniform(0.008, 0.026), x1 - x)
        points, n = [], max(3, int(w / 0.0028))
        for i in range(n + 1):
            points.append((x + w * i / n, z + (high * 0.5 if i % 2 else -high * 0.35) * rng.uniform(0.5, 1.2)))
        for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
            d = Vector((bx - ax, bz - az)).normalized() * thick / 2
            part.poly([(ax + d.y, y, az - d.x), (bx + d.y, y, bz - d.x), (bx - d.y, y, bz + d.x), (ax - d.y, y, az + d.x)], mat)
        x += w + rng.uniform(0.004, 0.008)


# ------------------------------------------------------------------------ trim
@model
def sipp_trim():
    m = kit.Model("SippTrim")
    b = m.root
    trim, cove = "SippTrim", "SippCove"

    def skirting(p0, p1, face, high=0.085, thick=0.004, mat=cove):
        """Along a wall from p0 to p1 (room x, z). face: which way the wall looks (x, z)."""
        (x0, z0), (x1, z1) = p0, p1
        cx, cz = (x0 + x1) / 2 + face[0] * thick / 2, (z0 + z1) / 2 + face[1] * thick / 2
        length = max(abs(x1 - x0), abs(z1 - z0))
        size = (length, thick, high) if abs(x1 - x0) > abs(z1 - z0) else (thick, length, high)
        b.box(size, at(cx, high / 2, cz), mat, bevel=0.0012)
    half = 0.56
    # The lino goes up the wall, so that a machine can wash along it. It is cut at every door.
    west = [(-0.25, "")] + [(z, "d") for z in (-2.30, -3.72, -7.78, -9.22, -12.08)] + [(-14.0, "")]
    east = [(-0.25, "")] + [(z, "d") for z in (-1.36, -4.52, -5.98, -10.36, -11.82)] + [(-14.0, "")]
    for x, look, row in ((-1.10, 1, west), (1.10, -1, east)):
        for (za, ka), (zb, kb) in zip(row[:-1], row[1:]):
            a, c = za - (half if ka else 0.0), zb + (half if kb else 0.0)
            if a - c > 0.03:
                skirting((x, a), (x, c), (look, 0))
    skirting((-1.10, -14.0), (1.10, -14.0), (0, 1))
    for p0, p1, face in (((-1.10, 0.05), (-1.10, 0.92), (1, 0)), ((-1.10, 1.93), (-1.10, 3.89), (1, 0)), ((-1.10, 5.51), (-1.10, 6.6), (1, 0)),
                         ((-1.10, 6.6), (-0.58, 6.6), (0, -1)), ((0.58, 6.6), (3.20, 6.6), (0, -1)), ((3.20, 6.6), (3.20, 3.68), (-1, 0)),
                         ((1.10, 0.05), (1.10, 2.15), (-1, 0)), ((1.10, 2.15), (2.04, 2.15), (0, 1)), ((3.06, 2.15), (3.20, 2.15), (0, 1)),
                         ((1.20, 0.05), (1.20, 2.05), (1, 0)), ((3.20, 0.05), (3.20, 2.05), (-1, 0)), ((3.30, 0.05), (3.30, 2.10), (1, 0)),
                         ((3.30, 3.62), (6.0, 3.62), (0, -1)), ((6.0, 1.1), (6.0, 3.62), (-1, 0)),
                         ((-1.20, 3.10), (-7.20, 3.10), (0, 1)), ((-7.20, 3.10), (-7.20, 8.10), (1, 0)), ((-7.20, 8.10), (-3.0, 8.10), (0, -1)),
                         ((-3.0, 8.10), (-3.0, 7.67), (-1, 0)), ((-3.0, 6.65), (-3.0, 6.40), (-1, 0)), ((-3.0, 6.40), (-1.20, 6.40), (0, -1)),
                         ((-1.20, 6.40), (-1.20, 5.51), (-1, 0)), ((-1.20, 3.89), (-1.20, 3.10), (-1, 0)),
                         ((1.23, -5.26), (5.20, -5.26), (0, 1)), ((5.20, -5.26), (5.20, -2.40), (-1, 0)), ((5.20, -2.40), (1.23, -2.40), (0, -1))):
        skirting(p0, p1, face)

    def frame(middle, wide, high, wall, look, deep, along="z", mat=trim, board=0.060):
        """A door frame. `along`: which way the wall runs. `look`: which side of it the boards are on."""
        def put(u, y, w, size_u, size_y, size_w, bevel=0.002):
            if along == "z":
                b.box((size_w, size_u, size_y), at(wall + w, y, middle + u), mat, bevel=bevel)
            else:
                b.box((size_u, size_w, size_y), at(middle + u, y, wall + w), mat, bevel=bevel)
        for s in (-1, 1):
            put(s * (wide / 2 - 0.010), high / 2, -look * deep / 2, 0.020, high, deep)
            put(s * (wide / 2 + board / 2 - 0.006), (high + board) / 2, look * 0.007, board, high + board, 0.014, 0.003)
        put(0, high - 0.010, -look * deep / 2, wide, 0.020, deep)
        put(0, high + board / 2, look * 0.0072, wide + 2 * board - 0.012, board, 0.0146, 0.003)
    for z in (-2.30, -3.72, -7.78, -9.22, -12.08):
        frame(z, 1.0, 2.10, -1.10, 1, 0.12)
    for z in (-4.52, -5.98, -10.36, -11.82):
        frame(z, 1.0, 2.10, 1.10, -1, 0.12)
    frame(-1.36, 0.90, 2.10, 1.10, -1, 0.13)
    frame(1.42, 0.90, 2.10, -1.10, 1, 0.10)
    frame(4.70, 1.50, 2.10, -1.10, 1, 0.10)
    frame(2.55, 0.90, 2.10, 2.15, 1, 0.10, along="x")
    frame(7.16, 0.90, 2.10, -3.0, -1, 0.10)
    frame(0.0, 1.04, 2.10, 6.60, -1, 0.10, along="x")
    # Low thresholds where the lino ends: steel to the lift room and the kitchen, none where a wheelchair goes every day.
    b.box((0.050, 0.86, 0.003), at(1.165, 0.0015, -1.36), "SippKick", bevel=0.001)
    b.box((0.050, 0.86, 0.003), at(-1.19, 0.0015, 1.42), "SippKick", bevel=0.001)
    # Corner guards at the neck, from the day the linen trolley came.
    for x, z, sx, sz in ((1.10, 2.15, 1, -1), (3.20, 2.15, -1, -1), (3.20, 3.62, -1, 1)):
        b.box((0.032, 0.0022, 1.30), at(x + sx * 0.016, 0.75, z - sz * 0.0011), "SippKick", bevel=0.0008)
        b.box((0.0022, 0.032, 1.30), at(x - sx * 0.0011, 0.75, z + sz * 0.016), "SippKick", bevel=0.0008)
    # A rail for the chairs' backs in the day room.
    b.box((2.9, 0.018, 0.110), at(-4.6, 0.80, 8.091), "SippBeechWorn", bevel=0.004)
    save(m, "sipp_trim")


def rail(b, x, look, z0, z1):
    """A round handrail on the corridor's wall, on steel brackets, its ends turned in to the wall."""
    out, y, r = 0.072, 0.90, 0.0205
    path = [(x + look * 0.006, y, z0), (x + look * out, y, z0), (x + look * out, y, z1), (x + look * 0.006, y, z1)]
    b.tube(fillet([at(*p) for p in path], 0.05, 6), r, "SippRail", segs=14, smooth=False)
    n = max(2, round(abs(z1 - z0) / 1.15) + 1)
    for i in range(n):
        z = z0 + (z1 - z0) * ((i + 0.5) / n if n == 2 else (0.10 + 0.80 * i / (n - 1)))
        b.cyl(0.024, 0.005, at(x, y - 0.066, z), "SippSteel", rot=(0, 90 * look, 0), segs=16, bevel=0.001)
        b.tube(fillet([at(x + look * 0.004, y - 0.066, z), at(x + look * out, y - 0.066, z), at(x + look * out, y - 0.018, z)], 0.03, 4), 0.0060, "SippSteel", segs=8, smooth=False)


@model
def sipp_rail():
    """The handrails. On both sides, broken by the doors, polished where nine people have had a hand on them."""
    m = kit.Model("SippRail")
    b = m.root
    gap = 0.60
    for x, look, doors in ((-1.10, 1, (-2.30, -3.72, -7.78, -9.22, -12.08)), (1.10, -1, (-1.36, -4.52, -5.98, -10.36, -11.82))):
        edges = [-0.30] + [e for z in doors for e in (z + gap, z - gap)] + [-13.90]
        for a, c in zip(edges[::2], edges[1::2]):
            if a - c > 0.24:
                rail(b, x, look, a, c)
    save(m, "sipp_rail")


# ------------------------------------------------------------------------ windows
def window(name, w, h, casements, deep=0.24, open_one=None, sill=True, bar=None):
    """A wooden window from 1971 in a wall of 0.3 m, painted white too many times. The room is at -Y, the wall's face at y = 0 .. the glass at 0.22."""
    m = kit.Model("SippWindow")
    b = m.root
    white = "WindowPaint"
    y, f = deep - 0.02, 0.052
    if sill:
        b.box((w + 0.09, deep + 0.030, 0.024), (0, (deep - 0.030) / 2, 0.004), "SippSill", bevel=0.004, segs=2)
    for x in (-w / 2 + f / 2, w / 2 - f / 2):
        b.box((f, 0.070, h), (x, y, h / 2), white, bevel=0.003)
    for z in (h - f / 2, f / 2 + 0.014):
        b.box((w, 0.070, f), (0, y, z), white, bevel=0.003)
    glass = m.part("Glass", weighted=False)
    edges = [-w / 2 + f + (w - 2 * f) * i / casements for i in range(casements + 1)]
    s = 0.046
    for i in range(casements):
        lo, hi, zl, zh = edges[i] + 0.002, edges[i + 1] - 0.002, f + 0.016, h - f - 0.002
        for x in (lo + s / 2, hi - s / 2):
            b.box((s, 0.050, zh - zl), (x, y - 0.012, (zl + zh) / 2), white, bevel=0.004)
        for z in (zl + s / 2, zh - s / 2):
            b.box((hi - lo - 2 * s + 0.004, 0.050, s), ((lo + hi) / 2, y - 0.012, z), white, bevel=0.004)
        if bar:
            b.box((hi - lo - 2 * s + 0.004, 0.034, 0.024), ((lo + hi) / 2, y - 0.010, zl + (zh - zl) * bar), white, bevel=0.003)
        glass.box((hi - lo - 2 * s, 0.003, zh - zl - 2 * s), ((lo + hi) / 2, y - 0.004, (zl + zh) / 2), "SippPane", bevel=0.0)
        side = 1 if i % 2 == 0 else -1
        hx = hi - s / 2 if side > 0 else lo + s / 2
        b.box((0.020, 0.006, 0.058), (hx, y - 0.0385, zl + 0.36), "HandleAlu", bevel=0.002)
        b.box((0.012, 0.012, 0.110), (hx, y - 0.051, zl + 0.325), "HandleAlu", bevel=0.004, segs=2)
    save(m, name)


@model
def sipp_window_end():
    window("sipp_window_end", 1.40, 1.46, 2, bar=0.70)


@model
def sipp_window_kitchen():
    window("sipp_window_kitchen", 1.30, 1.10, 2)


@model
def sipp_window_day():
    window("sipp_window_day", 1.60, 1.40, 2)


@model
def sipp_window_south():
    window("sipp_window_south", 2.00, 1.40, 3)


@model
def sipp_window_room():
    window("sipp_window_room", 1.40, 1.33, 2)


@model
def sipp_window_hall():
    window("sipp_window_hall", 1.00, 1.15, 1)


@model
def sipp_window_stairs():
    window("sipp_window_stairs", 0.90, 1.20, 1)


@model
def sipp_office_pane():
    """The pane in the office's wall. From the office one sees who comes; from the neck one sees whether anybody is in."""
    m = kit.Model("SippOfficePane")
    b = m.root
    w, h = 1.00, 0.90
    for x in (-w / 2 + 0.019, w / 2 - 0.019):
        b.box((0.038, 0.122, h), (x, 0.05, h / 2), "SippBeech", bevel=0.002)
    for z in (0.019, h - 0.019):
        b.box((w - 0.076, 0.122, 0.038), (0, 0.05, z), "SippBeech", bevel=0.002)
    for x in (-w / 2 - 0.018, w / 2 + 0.018):
        for y in (-0.006, 0.106):
            b.box((0.046, 0.012, h + 0.08), (x, y, h / 2), "SippTrim", bevel=0.002)
    for z in (-0.018, h + 0.018):
        for y in (-0.006, 0.106):
            b.box((w + 0.08, 0.0122, 0.046), (0, y, z), "SippTrim", bevel=0.002)
    pane = m.part("Pane", weighted=False)
    pane.box((w - 0.076, 0.004, h - 0.076), (0, 0.05, h / 2), "SippPane", bevel=0.0)
    save(m, "sipp_office_pane")


@model
def sipp_curtains_end():
    """Curtains sewn at home by somebody who measured from the wrong hem: the left one is a hand shorter. Origin on the floor, on the wall."""
    m = kit.Model("SippCurtains")
    b = m.root
    y = -0.075
    b.tube([(-1.02, y, 2.235), (1.02, y, 2.235)], 0.0115, "BrassPin", segs=12, smooth=False)
    for x in (-1.02, 1.02):
        b.lathe([(0, 0.030), (0.017, 0.024), (0.020, 0.012), (0.012, 0.0)], "BrassPin", loc=(x, y, 2.235), rot=(0, 90 if x > 0 else -90, 0), segs=14)
    for x in (-0.93, 0.93):
        b.box((0.012, 0.080, 0.012), (x, -0.037, 2.235), "BrassPin", bevel=0.002)
        b.box((0.026, 0.004, 0.060), (x, -0.002, 2.225), "BrassPin", bevel=0.001)
    c = m.part("Cloth", weighted=False)
    cloth(c, -0.96, -0.63, 0.555, 2.226, y, "SippCurtain", 4, 0.022, 3, flare=0.10)
    cloth(c, 0.62, 0.95, 0.475, 2.226, y, "SippCurtain", 4, 0.022, 8, flare=0.12)
    # A blue band along each foot, and a short one across the top.
    cloth(c, -0.977, -0.613, 0.575, 0.625, y - 0.0016, "SippCurtainBlue", 4, 0.022, 3, rows=1)
    cloth(c, 0.600, 0.970, 0.495, 0.545, y - 0.0016, "SippCurtainBlue", 4, 0.022, 8, rows=1)
    cloth(c, -0.97, 0.97, 1.985, 2.250, y - 0.030, "SippCurtain", 13, 0.013, 21, cols=4, rows=2, under=lambda u: 0.018 * math.sin(u * 40) ** 2)
    cloth(c, -0.972, 0.972, 2.004, 2.030, y - 0.0325, "SippCurtainBlue", 13, 0.013, 21, cols=4, rows=1)
    save(m, "sipp_curtains_end")


# ------------------------------------------------------------------------ doors
def leaf(name, hand, w, paint, extra, h=2.075, t=0.042, inner=None):
    """A flat door. `extra(b, m, s, w, t)` puts what is on it; s is +1 or -1, the way it goes from its hinge."""
    s = 1 if hand == "l" else -1
    m = kit.Model("SippDoor")
    b = m.root
    y = 0.0
    b.xform = HOME
    extra(b, m, s, w, t, h, paint)
    for z in (0.22, 1.04, 1.86):
        b.cyl(0.0075, 0.085, (0.0, -t / 2 - 0.003, z - 0.042), "SippSteel", segs=10, bevel=0.001)
    m.marker("Handle", (s * (w - 0.055), -t / 2 - 0.05, 1.03))
    save(m, name + ("_r" if hand == "r" else ""))


def _plain_leaf(b, s, w, t, h, paint, lever_mat="SippSteel"):
    upright(b, (w, t, h), (s * (w / 2 + 0.003), 0, 0.008 + h / 2), paint, bevel=0.002)
    for side in (-1, 1):
        lever(b, s * (w - 0.055), 1.03, side * t / 2, -s, lever_mat)


def _room_door(b, m, s, w, t, h, paint):
    _plain_leaf(b, s, w, t, h, paint)
    mid = s * w / 2
    # A steel sheet at the foot, for the beds and the wheelchairs, and what they have done to it.
    for side in (-1, 1):
        b.box((w - 0.03, 0.0014, 0.40), (mid, side * (t / 2 + 0.0007), 0.215), "SippKick", bevel=0.0004)
    scuffs(b, 5 + s, 16, mid - 0.40, mid + 0.40, 0.05, 0.36, -t / 2 - 0.0016)
    # The brass frame for a name. The name itself is put there by the scene.
    x = s * 0.30
    b.box((0.172, 0.0022, 0.058), (x, -t / 2 - 0.0011, 1.560), "BrassPin", bevel=0.0008)
    b.box((0.160, 0.0010, 0.046), (x, -t / 2 - 0.0024, 1.560), "PaperGloss", bevel=0.0)
    for dx in (-0.081, 0.081):
        screw(b, x + dx, -t / 2 - 0.0022, 1.560, 30 + dx * 400, 0.0022, "BrassPin")
    m.marker("Name", (x, -t / 2 - 0.0034, 1.560))
    m.marker("Hang", (x, -t / 2 - 0.001, 1.700))


def _plain_door(b, m, s, w, t, h, paint):
    _plain_leaf(b, s, w, t, h, paint)
    scuffs(b, 9 + s, 11, s * w / 2 - 0.36, s * w / 2 + 0.36, 0.03, 0.20, -t / 2 - 0.0003)
    m.marker("Sign", (s * w / 2, -t / 2 - 0.001, 1.60))


def _pane_door(b, m, s, w, t, h, paint, x0, x1, z0, z1, glass, wire=False):
    """A leaf with a pane in it, from x0 to x1 (from the hinge) and z0 to z1."""
    def bar(a, c, za, zc):
        upright(b, (c - a, t, zc - za), (s * (a + c) / 2, 0, (za + zc) / 2), paint, bevel=0.0015)
    lo, hi = 0.008, 0.008 + h
    bar(0.003, x0, lo, hi)
    bar(x1, w, lo, hi)
    bar(x0, x1, lo, z0)
    bar(x0, x1, z1, hi)
    for side in (-1, 1):
        for x in (x0, x1):
            upright(b, (0.018, 0.007, z1 - z0 + 0.018), (s * x, side * (t / 2 + 0.002), (z0 + z1) / 2), paint, bevel=0.002)
        for z in (z0, z1):
            b.box((x1 - x0 + 0.018, 0.0072, 0.018), (s * (x0 + x1) / 2, side * (t / 2 + 0.002), z), paint, bevel=0.002)
        lever(b, s * (w - 0.055), 1.03, side * t / 2, -s, "SippSteel")
    p = m.part("Pane", weighted=False)
    p.box((x1 - x0, 0.006, z1 - z0), (s * (x0 + x1) / 2, 0, (z0 + z1) / 2), glass, bevel=0.0)
    if wire:
        n = int((x1 - x0) / 0.0254)
        for i in range(1, n):
            p.box((0.0008, 0.0008, z1 - z0), (s * (x0 + (x1 - x0) * i / n), 0, (z0 + z1) / 2), "SippWire", bevel=0.0)
        k = int((z1 - z0) / 0.0254)
        for i in range(1, k):
            p.box((x1 - x0, 0.0008, 0.0008), (s * (x0 + x1) / 2, 0, z0 + (z1 - z0) * i / k), "SippWire", bevel=0.0)


def _glass_door(b, m, s, w, t, h, paint):
    _pane_door(b, m, s, w, t, h, paint, 0.13, w - 0.13, 0.92, 1.92, "SippWired", wire=True)
    # A lock with buttons, whose three used ones are shinier than the rest, over the lever.
    x = s * (w - 0.055)
    b.box((0.050, 0.020, 0.120), (x, -t / 2 - 0.010, 1.215), "SippSteel", bevel=0.004, segs=2)
    for i in range(4):
        for j in range(2):
            worn = (i, j) in ((1, 0), (3, 1), (2, 1))
            b.cyl(0.0062, 0.0035, (x - 0.011 + 0.022 * j, -t / 2 - 0.020, 1.258 - 0.026 * i), "Chrome" if worn else "AdapterGrey", rot=(90, 0, 0), segs=12, bevel=0.0008)


def _double_door(b, m, s, w, t, h, paint):
    _pane_door(b, m, s, w, t, h, paint, 0.12, w - 0.12, 0.42, 1.92, "SippPane")
    b.box((w - 0.03, 0.0014, 0.26), (s * w / 2, -t / 2 - 0.0007, 0.150), "SippKick", bevel=0.0004)
    scuffs(b, 41 + s, 10, s * w / 2 - 0.36, s * w / 2 + 0.36, 0.04, 0.26, -t / 2 - 0.0016)


def _kitchen_door(b, m, s, w, t, h, paint):
    _pane_door(b, m, s, w, t, h, paint, w / 2 - 0.15, w / 2 + 0.15, 1.18, 1.82, "SippPane")
    m.marker("Sign", (s * w / 2, -t / 2 - 0.001, 1.02))
    # A tea towel over the lever, always.
    cloth(m.part("Towel", weighted=False), s * (w - 0.165), s * (w - 0.075), 0.70, 1.020, -t / 2 - 0.066, "SippTowelYellow", 2, 0.007, 4, flare=0.12)


def _entrance_door(b, m, s, w, t, h, paint):
    _pane_door(b, m, s, w, t, h, paint, 0.15, w - 0.15, 0.90, 1.90, "SippPane")
    b.box((w - 0.03, 0.0014, 0.26), (s * w / 2, -t / 2 - 0.0007, 0.150), "SippKick", bevel=0.0004)
    b.box((0.330, 0.062, 0.075), (s * 0.26, -t / 2 - 0.031, 2.005), "HandleAlu", bevel=0.005, segs=2)
    rod(b, [(s * 0.30, -t / 2 - 0.066, 2.03), (s * 0.56, -t / 2 - 0.150, 2.05)], 0.008, "HandleAlu")
    # The code for those who may not go out alone is on a note by the door, written backwards for the same reason.


for _name, _wide, _paint, _extra in (("sipp_door_room", 0.965, "SippBeech", _room_door), ("sipp_door_plain", 0.862, "SippBeech", _plain_door),
                                     ("sipp_door_glass", 0.862, "DoorPaint", _glass_door), ("sipp_door_double", 0.738, "SippBeech", _double_door),
                                     ("sipp_door_kitchen", 0.862, "SippBeech", _kitchen_door), ("sipp_door_entrance", 1.000, "SippBeech", _entrance_door)):
    for _hand in ("l", "r"):
        if (_name, _hand) in (("sipp_door_plain", "l"), ("sipp_door_glass", "l"), ("sipp_door_kitchen", "r"), ("sipp_door_entrance", "r")):
            continue
        MAKERS[_name + ("_r" if _hand == "r" else "")] = (lambda n=_name, k=_hand, w=_wide, p=_paint, e=_extra: leaf(n, k, w, p, e))


# ------------------------------------------------------------------------ lamps
def dome(name, lit):
    """A glass bowl on the ceiling, with the flies of thirty-seven summers. Origin on the ceiling."""
    m = kit.Model("SippDomeLamp")
    b = m.root
    b.lathe([(0.0, 0.0), (0.158, 0.0), (0.158, -0.012), (0.150, -0.016)], "SippTrim", segs=28)
    b.lathe([(0.150, -0.012), (0.152, -0.034), (0.134, -0.070), (0.094, -0.096), (0.045, -0.107), (0.0, -0.109)], "SippDome" if lit else "SippDomeOff", segs=28)
    b.lathe([(0.012, -0.106), (0.012, -0.116), (0.0, -0.119)], "BrassPin", segs=12)
    for a, r in ((0.4, 0.05), (1.9, 0.07), (2.2, 0.06), (4.0, 0.03)):
        z = -0.107 + (r / 0.15) ** 2 * 0.040
        b.box((0.005, 0.003, 0.002), (r * math.cos(a), r * math.sin(a), z - 0.0005), "FlySpeck", rot=(0, 0, a * 80), bevel=0.0)
    save(m, name)


@model
def sipp_dome():
    dome("sipp_dome", True)


@model
def sipp_dome_off():
    dome("sipp_dome_off", False)


if __name__ == "__main__":
    run(MAKERS)
