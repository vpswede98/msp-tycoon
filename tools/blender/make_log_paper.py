"""The router's log on fan-fold paper: forty-one pages from the bench to where the car stood.

    blender -b --factory-startup --python tools/blender/make_log_paper.py

log_paper.glb   Objects: LogPaper (the underside) and its child Print (the top). The origin is the
middle of the garage's floor, so it is put in the room without being moved. UV: 0 to 1 across, and
one for each page along, which is what game/materials/shaders/fan_fold.gdshader prints on.
"""
import math
import os
import random
import sys

import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from mathutils import Vector

OUT = kit.out_dir(sys.argv)
WIDE = 0.240
PAGE = 0.2794
PAGES = 41
STEPS = 8          # along each page
ACROSS = 5
BENCH = 0.9025     # just over the bench's top, where the first page lies
# In the room's own measures: x, and z towards the garage door.
BEGIN = (-0.135, -2.70)
EDGE_Z = -2.335
FLOOR_WAY = [(-0.135, -2.20), (-0.10, -1.75), (0.06, -1.10), (0.13, -0.45), (0.02, 0.20), (-0.17, 0.80), (-0.20, 1.35), (-0.12, 1.72)]
HEAP_PAGES = 21


def smooth(points, count):
    """A curve through the points, as `count` places the same way apart."""
    dense = []
    for i in range(len(points) - 1):
        a, b, c, d = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]
        for s in range(24):
            t = s / 24.0
            dense.append(tuple(0.5 * ((2 * b[k]) + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                                      + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in range(2)))
    dense.append(points[-1])
    far = [0.0]
    for i in range(1, len(dense)):
        far.append(far[-1] + math.dist(dense[i], dense[i - 1]))
    out = []
    for n in range(count + 1):
        want = far[-1] * n / count
        i = max(1, next(k for k in range(len(far)) if far[k] >= want - 1e-9))
        t = (want - far[i - 1]) / max(far[i] - far[i - 1], 1e-9)
        out.append(tuple(dense[i - 1][k] + (dense[i][k] - dense[i - 1][k]) * t for k in range(2)))
    return out, far[-1]


def rows():
    """The middle of the paper row by row: (place in the room, sideways, page number)."""
    random.seed(41)
    out = []
    page = 0.0

    def add(x, high, z, side):
        out.append((Vector((x, high, z)), Vector(side).normalized(), page))

    # On the bench. It has been unfolded and does not lie quite flat.
    flat = EDGE_Z - BEGIN[1]
    count = max(2, round(flat / PAGE * STEPS))
    for i in range(count + 1):
        far = flat * i / count
        page = far / PAGE
        lift = 0.010 * abs(math.sin(page * math.pi)) ** 1.5 * (1 - i / count)
        add(BEGIN[0], BENCH + lift, BEGIN[1] + far, (1, 0, 0.02))
    # Over the edge and down, a hand's breadth out from it at the bottom.
    start = page
    drop = []
    for i in range(1, 27):
        t = i / 26.0
        z = EDGE_Z + 0.026 * math.sin(min(t * 6.0, math.pi / 2)) + 0.055 * t * t
        high = BENCH - 0.004 - (BENCH - 0.012) * t
        # The folds still show in it.
        z += 0.007 * math.sin((start + t * (BENCH / PAGE)) * math.pi)
        drop.append((z, high))
    before = (EDGE_Z, BENCH)
    for z, high in drop:
        page += math.dist((z, high), before) / PAGE
        before = (z, high)
        add(BEGIN[0], high, z, (1, 0, 0.02))
    # Along the floor. Each fold stands up a little, every other one the other way.
    way = [(BEGIN[0], drop[-1][0])] + FLOOR_WAY[1:]
    _, long = smooth(way, 10)
    whole = PAGES - HEAP_PAGES - page
    # The folds take some of the length, so the pages are a little shorter seen from above.
    count = round(whole * STEPS)
    places, _ = smooth(way, count)
    first = page
    tall = [random.uniform(0.012, 0.038) for _ in range(PAGES + 2)]
    for i in range(1, count + 1):
        page = first + whole * i / count
        at = page % 1.0
        n = int(page)
        up = tall[n] if n % 2 else tall[n + 1]
        ridge = at if n % 2 == 0 else 1.0 - at
        high = 0.0022 + up * ridge ** 1.7
        a, b = places[max(i - 1, 0)], places[min(i + 1, count)]
        ahead = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized()
        side = Vector((ahead.z, 0, -ahead.x))
        add(places[i][0], high, places[i][1], side)
    # The rest never got unfolded all the way. It lies where the box was let go of, a little askew.
    ahead = Vector((places[-1][0] - places[-3][0], 0, places[-1][1] - places[-3][1])).normalized()
    base = Vector((places[-1][0], 0, places[-1][1]))
    high = out[-1][0].y
    n_first = math.ceil(page)
    for n in range(HEAP_PAGES):
        way_on = 1.0 if n % 2 == 0 else -1.0
        turn = math.radians(9.0 * math.sin(n * 0.45) + random.uniform(-1.5, 1.5) - n * 0.7)
        cos, sin = math.cos(turn), math.sin(turn)
        along = Vector((ahead.x * cos - ahead.z * sin, 0, ahead.x * sin + ahead.z * cos))
        side = Vector((along.z, 0, -along.x))
        slip = along * (0.012 * math.sin(n * 1.9))
        for i in range(STEPS + 1):
            t = i / STEPS
            # A turn is round, and the pages under it hold it up at the ends more than in the middle.
            out_to = t if way_on > 0 else 1.0 - t
            bow = 0.0018 + 0.0048 * abs(2 * t - 1) ** 3
            high_now = 0.004 + n * 0.0056 + t * 0.0056 + bow
            page = n_first + n + t
            add(base.x + along.x * out_to * PAGE * 0.985 + slip.x, high_now, base.z + along.z * out_to * PAGE * 0.985 + slip.z, side)
    return out


def paper(up):
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    grid = []
    for at, side, page in rows():
        row = []
        for i in range(ACROSS + 1):
            u = i / ACROSS
            place = at + side * ((u - 0.5) * WIDE)
            # The long edges curl.
            place.y += 0.0016 * (abs(2 * u - 1) ** 3) if at.y < 0.8 else 0.0
            if not up:
                place.y -= 0.0004
            row.append((tmp.verts.new((place.x, -place.z, place.y)), u, page))
        grid.append(row)
    for j in range(len(grid) - 1):
        for i in range(ACROSS):
            quad = [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
            if up:
                quad.reverse()
            face = tmp.faces.new([q[0] for q in quad])
            for loop, q in zip(face.loops, quad):
                loop[uv].uv = (q[1], q[2])
    return tmp


m = kit.Model("LogPaper")
m.root._merge(paper(False), "PaperShade", (0, 0, 0), (0, 0, 0))
top = m.part("Print")
top._merge(paper(True), "Paper", (0, 0, 0), (0, 0, 0))
m.export(os.path.join(OUT, "log_paper.glb"))
