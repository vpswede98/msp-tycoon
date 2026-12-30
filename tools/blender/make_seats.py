"""Things to sit on, and a sheet of paper. Exports four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_seats.py

Front faces -Y. Origins are at floor (or table) level, in the centre.

stool.glb          Object: Stool. A worn pine workshop stool, seat top at 0.62 for a
                   0.90 bench. Four splayed legs, a ring of stretchers at two heights.
                   The front stretcher is worn pale where feet rest. No markers.
kitchen_chair.glb  Object: KitchenChair. A plain 1970s spindle-back chair, seat top at
                   0.45, painted white, with bare wood showing where the paint has
                   chipped: feet, seat front, top rail. No markers.
paper_sheet.glb    Objects: PaperSheet (the underside) and its child Paper (the top,
                   UVs 0..1, readable from the -Y side). One A4 sheet lying flat with
                   one corner curling up. No markers.
paper_sheet_flat.glb  The same sheet where it lies on a table with leads over it: only the
                   near left corner has lifted, by 3 mm.
"""
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "PineWorn": ("#E6D3AB", 0.0, 0.42, 0.0, 1.0),
    "PineDark": ("#B28E5A", 0.0, 0.75, 0.0, 1.0),
    "ChairBareWood": ("#A58558", 0.0, 0.8, 0.0, 1.0),
    "Paper": ("#EFE8D6", 0.0, 0.75, 0.0, 1.0),
    "PaperBack": ("#E6DFCC", 0.0, 0.8, 0.0, 1.0),
})

OUT = kit.out_dir(sys.argv)


def rod(part, a, b, radius, mat, segs=10, bevel=0.0):
    """A round bar from point a to point b."""
    a = Vector(a)
    b = Vector(b)
    d = b - a
    turn = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    old = part.xform
    part.xform = old @ Matrix.Translation(a) @ turn
    part.cyl(radius, d.length, (0, 0, 0), mat, segs=segs, bevel=bevel)
    part.xform = old


def lerp(a, b, t):
    return Vector(a).lerp(Vector(b), t)


# ---------------------------------------------------------------------------
# Stool

def make_stool():
    m = kit.Model("Stool")
    s = m.root
    seat_top = 0.62
    seat_r = 0.16
    # Seat: a turned disc with a rounded edge and a very shallow dish.
    s.lathe([(0, seat_top - 0.032), (seat_r - 0.012, seat_top - 0.032), (seat_r - 0.002, seat_top - 0.026),
             (seat_r, seat_top - 0.014), (seat_r - 0.004, seat_top - 0.003), (seat_r - 0.016, seat_top),
             (seat_r - 0.06, seat_top - 0.0025), (0, seat_top - 0.004)], "Pine", segs=32)
    # The middle of the seat is polished pale by years of trousers.
    s.lathe([(0, seat_top - 0.0037), (0.085, seat_top - 0.0026), (0.098, seat_top - 0.0022)], "PineWorn",
            segs=24, side="up", scale=(1.0, 0.86, 1.0))

    foot_r, top_r, leg_top = 0.195, 0.098, seat_top - 0.02
    feet = []
    tops = []
    # Not quite square: the stool was made by eye.
    for i, az in enumerate((-135.0, -45.0, 46.5, 134.0)):
        a = math.radians(az)
        foot = Vector((foot_r * math.cos(a), foot_r * math.sin(a), 0.0025))
        top = Vector((top_r * math.cos(a), top_r * math.sin(a), leg_top))
        feet.append(foot)
        tops.append(top)
        rod(s, foot, top, 0.0165, "Pine", segs=12, bevel=0.002)
        # End grain at the foot is darker with dirt.
        rod(s, foot + Vector((0, 0, -0.0005)), lerp(foot, top, 0.045), 0.0168, "PineDark", segs=12)
    # Stretchers at two heights so the tenons do not meet inside the legs.
    heights = (0.215, 0.262, 0.221, 0.258)
    for i in range(4):
        j = (i + 1) % 4
        z = heights[i]
        ta = (z - feet[i].z) / (tops[i].z - feet[i].z)
        tb = (z - feet[j].z) / (tops[j].z - feet[j].z)
        a = lerp(feet[i], tops[i], ta)
        b = lerp(feet[j], tops[j], tb)
        rod(s, a, b, 0.0105, "Pine", segs=10)
        if i == 0:
            # Front stretcher: worn pale and slightly thin in the middle, where feet rest.
            rod(s, lerp(a, b, 0.17) + Vector((0, 0, 0.0006)), lerp(a, b, 0.80) + Vector((0, 0, 0.0006)),
                0.0106, "PineWorn", segs=10)
    m.export(os.path.join(OUT, "stool.glb"))


# ---------------------------------------------------------------------------
# Kitchen chair

def make_chair():
    m = kit.Model("KitchenChair")
    c = m.root
    paint = "WhitePaintWood"
    bare = "ChairBareWood"
    seat_top = 0.45
    seat_t = 0.026
    c.box((0.400, 0.400, seat_t), (0, 0, seat_top - seat_t / 2), paint, bevel=0.007, segs=2)
    # Paint worn through along the front edge: clusters of small flakes, no two alike.
    for cx, spread, count in ((-0.112, 0.050, 6), (0.015, 0.030, 4), (0.128, 0.045, 7)):
        for _ in range(count):
            w = 0.012 + m.rng.random() * 0.030
            d = 0.006 + m.rng.random() * 0.016
            x = cx + (m.rng.random() - 0.5) * 2.0 * spread
            y = -0.191 + d / 2 + m.rng.random() * 0.012
            c.box((w, d, 0.0005), (x, y, seat_top + 0.0001), bare, rot=(0, 0, (m.rng.random() - 0.5) * 50.0), bevel=0.0)
        for _ in range(count // 2):
            w = 0.010 + m.rng.random() * 0.022
            x = cx + (m.rng.random() - 0.5) * 2.0 * spread
            c.box((w, 0.0006, 0.004 + m.rng.random() * 0.006), (x, -0.2001, seat_top - seat_t / 2 + (m.rng.random() - 0.5) * 0.004),
                  bare, rot=(0, (m.rng.random() - 0.5) * 30.0, 0), bevel=0.0)

    under = seat_top - seat_t
    front = [(-0.176, -0.172), (0.176, -0.172)]
    back = [(-0.168, 0.186), (0.168, 0.186)]
    # Front legs: turned, splayed a little.
    for sx, (x, y) in zip((-1, 1), front):
        foot = Vector((x + sx * 0.012, y - 0.012, 0.0))
        top = Vector((x - sx * 0.006, y + 0.008, under + 0.004))
        rod(c, foot, top, 0.0165, paint, segs=12)
        rod(c, foot, lerp(foot, top, 0.085 if sx < 0 else 0.055), 0.0168, bare, segs=12)
    # Back legs run up through the seat and lean back to carry the top rail.
    post_tops = []
    for sx, (x, y) in zip((-1, 1), back):
        foot = Vector((x + sx * 0.010, y + 0.030, 0.0))
        knee = Vector((x, y, seat_top - 0.004))
        top = Vector((x - sx * 0.004, y + 0.062, 0.862))
        rod(c, foot, knee, 0.0165, paint, segs=12)
        rod(c, knee, top, 0.0150, paint, segs=12, bevel=0.003)
        rod(c, foot, lerp(foot, knee, 0.06 if sx < 0 else 0.10), 0.0168, bare, segs=12)
        post_tops.append(top)
    # Top rail and a thinner rail under it, both leaning with the posts.
    lean = math.degrees(math.atan2(0.062, 0.862 - seat_top))
    rail_y = back[0][1] + 0.062 - 0.006
    c.box((0.372, 0.020, 0.062), (0, rail_y, 0.838), paint, rot=(-lean, 0, 0), bevel=0.006, segs=2)
    # Chipped corner and a rubbed top edge on the rail, placed in the rail's own leaning frame.
    sin_l, cos_l = math.sin(math.radians(lean)), math.cos(math.radians(lean))

    def on_rail(x, up, out, size):
        # up: along the rail's height from its centre; out: toward the back (+) or the front (-).
        pos = (x, rail_y + sin_l * up + cos_l * out, 0.838 + cos_l * up - sin_l * out)
        c.box(size, pos, bare, rot=(-lean, 0, 0), bevel=0.0)

    for x, w, h in ((0.166, 0.034, 0.016), (0.150, 0.022, 0.009), (0.176, 0.014, 0.026)):
        on_rail(x - w / 2, 0.031 - h / 2 - 0.004, -0.0102, (w, 0.0006, h))
    for x, w in ((-0.085, 0.050), (-0.040, 0.028), (0.004, 0.018)):
        on_rail(x, 0.0296, 0.0, (w, 0.011, 0.0034))
    # Five spindles from the seat to the rail, spaced by hand.
    for x in (-0.118, -0.061, -0.002, 0.058, 0.119):
        rod(c, (x, back[0][1] - 0.012, seat_top - 0.003), (x * 0.96, rail_y - 0.003, 0.815), 0.0068, paint, segs=8)
    # Stretchers: two sides, one front, one back, at different heights.
    def on_leg(foot, top, z):
        return lerp(foot, top, (z - foot[2]) / (top[2] - foot[2]))
    fl = (Vector((front[0][0] - 0.012, front[0][1] - 0.012, 0.0)), Vector((front[0][0] + 0.006, front[0][1] + 0.008, under)))
    fr = (Vector((front[1][0] + 0.012, front[1][1] - 0.012, 0.0)), Vector((front[1][0] - 0.006, front[1][1] + 0.008, under)))
    bl = (Vector((back[0][0] - 0.010, back[0][1] + 0.030, 0.0)), Vector((back[0][0], back[0][1], seat_top)))
    br = (Vector((back[1][0] + 0.010, back[1][1] + 0.030, 0.0)), Vector((back[1][0], back[1][1], seat_top)))
    rod(c, on_leg(*fl, 0.175), on_leg(*bl, 0.165), 0.0095, paint, segs=8)
    rod(c, on_leg(*fr, 0.178), on_leg(*br, 0.168), 0.0095, paint, segs=8)
    rod(c, on_leg(*fl, 0.245), on_leg(*fr, 0.248), 0.0095, paint, segs=8)
    rod(c, on_leg(*bl, 0.215), on_leg(*br, 0.212), 0.0095, paint, segs=8)
    # Shoes rub the front stretcher bare in the middle.
    a, b = on_leg(*fl, 0.245), on_leg(*fr, 0.248)
    rod(c, lerp(a, b, 0.28) + Vector((0, 0, 0.0005)), lerp(a, b, 0.74) + Vector((0, 0, 0.0005)), 0.0096, bare, segs=8)
    m.export(os.path.join(OUT, "kitchen_chair.glb"))


# ---------------------------------------------------------------------------
# Paper sheet

def paper_grid(up, flat=False):
    """An A4 grid with one corner curling up. up=True gives the top face with 0..1 UVs."""
    w, h = 0.210, 0.297
    nx, ny = 8, 12
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rows = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx
            v = j / ny
            t = max(0.0, min(1.0, (u + v - 1.42) / 0.58))
            # The far right corner lifts, and the sheet is never perfectly flat.
            if flat:
                t = max(0.0, min(1.0, (0.58 - u - v) / 0.58)) * 0.27
            z = 0.0005 + 0.034 * t * t + 0.0009 * math.sin(u * 5.0 + 0.7) * math.sin(v * 3.1 + 0.3) ** 2
            pull = 0.010 * t * t * (-1 if flat else 1)
            vert = tmp.verts.new(((u - 0.5) * w - pull, (v - 0.5) * h - pull, z if up else z - 0.00025))
            row.append((vert, u, v))
        rows.append(row)
    for j in range(ny):
        for i in range(nx):
            quad = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
            if not up:
                quad.reverse()
            face = tmp.faces.new([q[0] for q in quad])
            for loop, q in zip(face.loops, quad):
                loop[uv].uv = (q[1], q[2])
    return tmp


def make_paper():
    m = kit.Model("PaperSheet")
    m.root._merge(paper_grid(False), "PaperBack", (0, 0, 0), (0, 0, 0))
    top = m.part("Paper")
    top._merge(paper_grid(True), "Paper", (0, 0, 0), (0, 0, 0))
    m.export(os.path.join(OUT, "paper_sheet.glb"))


def make_paper_flat():
    m = kit.Model("PaperSheetFlat")
    m.root._merge(paper_grid(False, True), "PaperBack", (0, 0, 0), (0, 0, 0))
    top = m.part("Paper")
    top._merge(paper_grid(True, True), "Paper", (0, 0, 0), (0, 0, 0))
    m.export(os.path.join(OUT, "paper_sheet_flat.glb"))


make_stool()
make_chair()
make_paper()
make_paper_flat()
