"""Kvarnbackens Tandvård: the house's own parts, the furniture and everything people left there.
Exports about fifty models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_clinic.py

Only some of them:  set ONLY=dental_chair,aquarium  before the command.

A white room with one dark cupboard. What patients see is wiped, straight and labelled. The rest is
where the cleaner, Birgitta or Viktor put it. The front faces -Y. Things that stand have their
origin at the bottom centre, things on a wall have it on the wall, with the room at -Y. Doors have
theirs at the hinge. clinic_trim.glb and wall_things.glb are written in room coordinates, those of
tools/godot/build_clinic.gd, through at(x, y, z).

Markers: aquarium (Fish_Low and Fish_High: opposite corners of the water, Bubbles, Label_Food),
steel_trolley (Keyboard), socket_list (Text_Top), birgitta_notebook (Text_Left, Text_Right),
filing_cabinet (Label_1..4), clinic_door_treatment (Label_Sign), wall_things (Label_Fees,
Label_Cancel), desk_things (Label_Counter), cupboard_things (Label_Box), wall_clock (Hands).
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import outside_kit  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in os.environ.get("ONLY", "").split(",") if n]
kit.TEXT_STEPS = 3
# Already in game/materials (tools/godot/make_materials.py), from the garage door and the torch.
kit.MATERIALS.update({
    "DoorZinc": ("#8B8F8E", 0.7, 0.5, 0.0, 1.0),
    "Hardboard": ("#6B4A2E", 0.0, 0.75, 0.0, 1.0),
    "TorchRed": ("#8E2B22", 0.0, 0.42, 0.0, 1.0),
})
HOME = Matrix.Identity(4)
MAKERS = {}


def model(function):
    MAKERS[function.__name__] = function
    return function


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def at(x, y, z):
    """A point of the room (Godot: y up, z toward the entrance) in Blender's axes."""
    return (x, -z, y)


# ------------------------------------------------------------------------ helpers
def rounded(part, size, loc, mat, rot=(0, 0, 0), r=0.02, crown=0.0, sag=0.0, steps=3, cells=4):
    """A box with round edges whose top may swell (crown) or be sat in (sag). For cushions and covers."""
    h = [s / 2 for s in size]
    r = min(r, min(h) * 0.98)

    def line(half):
        inner = half - r
        turn = [half - r * (1 - math.sin(math.pi / 2 * i / steps)) for i in range(steps + 1)]
        middle = [inner * (2 * i / cells - 1) for i in range(1, cells)] if inner > 1e-5 else []
        return [-t for t in reversed(turn)] + middle + turn
    lines = [line(v) for v in h]
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    verts = {}

    def vert(p):
        q = [max(-(h[i] - r), min(h[i] - r, p[i])) for i in range(3)]
        d = Vector([p[i] - q[i] for i in range(3)])
        pos = Vector(q) + (d.normalized() * r if d.length > 1e-9 else d)
        if pos.z > 0:
            swell = max(0.0, 1 - (pos.x / h[0]) ** 2) * max(0.0, 1 - (pos.y / h[1]) ** 2)
            pos.z += crown * swell ** 0.7 - sag * max(0.0, 1 - ((pos.x / h[0]) / 0.8) ** 2) * max(0.0, 1 - ((pos.y / h[1]) / 0.8) ** 2)
        key = tuple(round(v, 6) for v in pos)
        if key not in verts:
            verts[key] = tmp.verts.new(pos)
        return verts[key]
    for axis in range(3):
        a, b = [i for i in range(3) if i != axis]
        for side in (-1, 1):
            for i in range(len(lines[a]) - 1):
                for j in range(len(lines[b]) - 1):
                    corners = []
                    for u, v in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        p = [0, 0, 0]
                        p[axis], p[a], p[b] = side * h[axis], lines[a][u], lines[b][v]
                        corners.append(vert(p))
                    corners = list(dict.fromkeys(corners))
                    if len(corners) < 3:
                        continue
                    try:
                        face = tmp.faces.new(corners)
                    except ValueError:
                        continue
                    for loop in face.loops:
                        loop[uv].uv = (loop.vert.co[a], loop.vert.co[b])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    part._merge(tmp, mat, loc, rot)


def fillet(points, radius, steps=5):
    """A line of points with its corners rounded, for bent steel tube."""
    pts = [Vector(p) for p in points]
    out = [pts[0]]
    for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:]):
        u, v = (a - b), (c - b)
        r = min(radius, u.length * 0.48, v.length * 0.48)
        p, q = b + u.normalized() * r, b + v.normalized() * r
        for i in range(steps + 1):
            t = i / steps
            out.append((1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q)
    out.append(pts[-1])
    return out


def rod(part, points, radius, mat, bend=0.03, segs=10):
    part.tube(fillet(points, bend) if len(points) > 2 else points, radius, mat, segs=segs, smooth=False)


def ribbon(part, points, widths, mat, side):
    """A flat strip, for leaves and paper. side: the direction across it. Seen from both sides."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    side = Vector(side).normalized()
    rows = []
    for p, w in zip(points, widths):
        rows.append((tmp.verts.new(Vector(p) - side * w / 2), tmp.verts.new(Vector(p) + side * w / 2)))
    for a, b in zip(rows[:-1], rows[1:]):
        tmp.faces.new((a[0], a[1], b[1], b[0]))
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def letters(part, body, size, loc, mat, rot=(0, 0, 0), deep=0.006, bevel=0.0005):
    """Cut letters with a thickness, standing out from a wall. Returns how wide they are."""
    curve = bpy.data.curves.new("letters", "FONT")
    curve.body, curve.size, curve.resolution_u = body, size, 5
    curve.extrude, curve.bevel_depth, curve.bevel_resolution = deep / 2, bevel, 0
    curve.align_x, curve.align_y = "LEFT", "BOTTOM_BASELINE"
    obj = bpy.data.objects.new("letters", curve)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    tmp = bmesh.new()
    tmp.from_mesh(mesh)
    if not tmp.loops.layers.uv:
        tmp.loops.layers.uv.new("UVMap")
    wide = max((v.co.x for v in tmp.verts), default=0.0)
    bpy.data.meshes.remove(mesh)
    bpy.data.objects.remove(obj)
    bpy.data.curves.remove(curve)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation((0, -deep / 2, 0)) @ Matrix.Rotation(math.radians(90), 4, "X"), verts=tmp.verts)
    part._merge(tmp, mat, loc, rot)
    return wide


def upright(part, size, loc, mat, bevel=0.002, segs=1):
    """A box whose grain runs up and down: doors and posts. size as for box."""
    part.box((size[2], size[1], size[0]), loc, mat, rot=(0, 90, 0), bevel=bevel, segs=segs)


def screw(part, x, y, z, turn=20, r=0.0035, mat="ScrewZinc"):
    part.cyl(r, 0.0012, (x, y, z), mat, rot=(90, 0, 0), segs=10)
    part.box((r * 1.5, 0.0003, r * 0.26), (x, y - 0.0013, z), "PortCavity", rot=(0, turn, 0), bevel=0.0)


def scuffs(part, seed, count, x0, x1, z0, z1, y, mat="ScuffGrey"):
    """Marks from shoes, on something that faces the room at y."""
    rng = random.Random(seed)
    for _ in range(count):
        x, z = rng.uniform(x0, x1), z0 + (z1 - z0) * rng.random() ** 1.8
        w = rng.uniform(0.006, 0.045)
        part.box((w, 0.0002, rng.uniform(0.0008, 0.0026)), (x, y, z), mat, rot=(0, rng.uniform(-14, 9), 0), bevel=0.0)


# ------------------------------------------------------------------------ the house
@model
def clinic_trim():
    m = kit.Model("ClinicTrim")
    b = m.root
    white = "TrimWhite"

    def skirting(p0, p1, face, high=0.070, thick=0.014, mat=white):
        """Along a wall from p0 to p1 (room x, z). face: which way the wall looks (x, z)."""
        (x0, z0), (x1, z1) = p0, p1
        cx, cz = (x0 + x1) / 2 + face[0] * thick / 2, (z0 + z1) / 2 + face[1] * thick / 2
        length = max(abs(x1 - x0), abs(z1 - z0))
        size = (length, thick, high) if abs(x1 - x0) > abs(z1 - z0) else (thick, length, high)
        b.box(size, at(cx, high / 2, cz), mat, bevel=0.004)
    # Waiting room and passage: painted boards, in lengths, with the joints where they came.
    for p0, p1, face in (((-2.3, 0.0), (-2.3, 1.62), (1, 0)), ((-2.3, 1.623), (-2.3, 3.8), (1, 0)), ((-2.3, 3.8), (0.10, 3.8), (0, -1)),
                         ((0.103, 3.8), (1.04, 3.8), (0, -1)), ((2.06, 3.8), (2.3, 3.8), (0, -1)), ((2.3, 3.8), (2.3, 0.0), (-1, 0)),
                         ((-2.3, 0.0), (0.80, 0.0), (0, 1)), ((2.0, 0.0), (2.3, 0.0), (0, 1)), ((0.80, -0.05), (0.80, -0.94), (1, 0)),
                         ((0.80, -1.96), (0.80, -2.4), (1, 0)), ((2.0, -0.05), (2.0, -2.4), (-1, 0))):
        skirting(p0, p1, face)
    # The treatment room: the floor goes up the wall, so that it can be washed.
    for p0, p1, face in (((-2.3, -3.7), (-2.3, -0.1), (1, 0)), ((-2.3, -0.1), (0.70, -0.1), (0, -1)), ((0.70, -0.1), (0.70, -0.94), (-1, 0)),
                         ((0.70, -1.96), (0.70, -3.7), (-1, 0))):
        skirting(p0, p1, face, high=0.095, thick=0.005, mat="VinylCove")

    def frame(x0, x1, high, z, look, deep, board=0.058):
        """A door frame in a wall that runs along x. look: which side the boards are on (+1: +z)."""
        for x, side in ((x0, 1), (x1, -1)):
            b.box((0.016, deep, high), at(x + side * 0.008, high / 2, z - look * deep / 2), white, bevel=0.002)
            b.box((board, 0.012, high + board), at(x - side * (board / 2 - 0.006), (high + board) / 2, z + look * 0.006), white, bevel=0.003)
        b.box((x1 - x0, deep, 0.016), at((x0 + x1) / 2, high - 0.008, z - look * deep / 2), white, bevel=0.002)
        b.box((x1 - x0 + 2 * board - 0.012, 0.0122, board), at((x0 + x1) / 2, high + board / 2, z + look * 0.006), white, bevel=0.003)
    frame(1.05, 1.75, 2.00, -2.40, 1, 0.10)
    frame(1.10, 2.00, 2.10, 3.80, -1, 0.12)
    # The treatment room's door is in a wall that runs along z.
    for z, side in ((-1.90, 1), (-1.00, -1)):
        b.box((0.10, 0.016, 2.10), at(0.75, 1.05, z + side * 0.008), white, bevel=0.002)
        for x, look in ((0.80, 1), (0.70, -1)):
            b.box((0.012, 0.058, 2.158), at(x + look * 0.006, 1.079, z - side * 0.023), white, bevel=0.003)
    b.box((0.10, 0.90, 0.016), at(0.75, 2.092, -1.45), white, bevel=0.002)
    for x, look in ((0.80, 1), (0.70, -1)):
        b.box((0.0122, 1.004, 0.058), at(x + look * 0.006, 2.129, -1.45), white, bevel=0.003)
    # Thresholds: beech at the treatment room and the entrance, a steel strip at the cupboard.
    b.box((0.105, 0.868, 0.012), at(0.75, 0.006, -1.45), "BeechWorn", bevel=0.004)
    b.box((0.868, 0.115, 0.014), at(1.55, 0.007, 3.855), "BeechWorn", bevel=0.004)
    b.box((0.668, 0.040, 0.0025), at(1.40, 0.00125, -2.43), "DoorZinc", bevel=0.001)
    for x in (1.12, 1.38, 1.67):
        b.cyl(0.0035, 0.0012, at(x, 0.0024, -2.431), "ScrewZinc", segs=8)
    # The opening to the passage has corner guards, because of the tank for the compressor in 1991.
    for x, side in ((0.80, -1), (2.0, 1)):
        b.box((0.030, 0.0022, 1.25), at(x + side * 0.0150, 0.70, 0.0011), "GuardGrey", bevel=0.0008)
        b.box((0.0022, 0.030, 1.25), at(x - side * 0.0011, 0.70, -0.0150), "GuardGrey", bevel=0.0008)

    # A rail for the backs of the chairs. It went up after the wall had taken the first ten years.
    b.box((3.02, 0.018, 0.110), at(-0.62, 0.79, 3.791), "BeechWorn", bevel=0.004)
    for i, x in enumerate((-2.02, -1.31, -0.58, 0.16, 0.79)):
        b.cyl(0.0052, 0.0012, at(x, 0.79 + (0.004 if i == 2 else 0.0), 3.7821), "PlugBeech", rot=(-90, 0, 0), segs=12)
    # The trunking of 1998: from socket 1 along under the ceiling and in to the cupboard.
    b.box((0.468, 0.0110, 0.0165), at(0.4660, 2.478, -3.6945), "TrunkWhite", bevel=0.0012)
    b.box((0.030, 0.0125, 0.0300), at(0.2390, 2.475, -3.6938), "TrunkWhite", bevel=0.0015)
    b.box((0.0110, 0.190, 0.0165), at(0.6945, 2.478, -3.600), "TrunkWhite", bevel=0.0012)
    # A mains socket under the window for the trolley, and one behind the desk, in the wall.
    for i, (x, y, z, yaw) in enumerate(((-2.30, 0.30, -2.345, 90), (-2.30, 0.42, 1.965, 90), (0.62, 1.13, -3.70, 0), (-2.30, 1.08, -2.95, 90), (0.10, 1.02, 0.0, 0))):
        b.xform = Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        b.box((0.082, 0.010, 0.082), (0, -0.005, 0), "StripWhite", bevel=0.003, segs=2)
        b.lathe([(0.0270, -0.0005), (0.0285, 0.0012), (0.0265, 0.0020), (0.0225, 0.0010), (0.0205, -0.0085), (0, -0.0085)], "StripWhite",
                loc=(0, -0.0100, 0), rot=(90, 0, 0), segs=24, side="up")
        for dx in (-0.0095, 0.0095):
            b.cyl(0.0026, 0.0005, (dx, -0.0017, 0), "PortCavity", rot=(90, 0, 0), segs=8)
        for dz in (-0.0195, 0.0195):
            b.box((0.0050, 0.0080, 0.0014), (0, -0.0060, dz), "BareZinc", bevel=0.0)
        m.marker("Socket_%d" % (i + 1), tuple(b.xform @ Vector((0, -0.0100, 0))))
    b.xform = Matrix.Translation(at(-2.30, 0.30, -2.345)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    # The plug of the trolley's lead.
    b.cyl(0.0185, 0.026, (0, -0.0060, 0), "BlackPlastic", rot=(90, 0, 0), segs=18, bevel=0.003)
    b.cyl(0.0050, 0.016, (0, -0.0230, -0.012), "BlackPlastic", rot=(180, 0, 0), segs=10, bevel=0.001)
    m.marker("Lead_Trolley", tuple(b.xform @ Vector((0, -0.0230, -0.0270))))
    # And of the desk's strip.
    b.xform = Matrix.Translation(at(-2.30, 0.42, 1.965)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    b.cyl(0.0185, 0.026, (0, -0.0060, 0), "StripWhite", rot=(90, 0, 0), segs=18, bevel=0.003)
    b.xform = HOME
    # Light switches by the doors, in frames that have been wiped more than the wall round them.
    for x, y, z, yaw in ((0.96, 1.05, 3.80, 180), (0.80, 1.05, -0.86, 90), (0.70, 1.06, -2.06, -90), (0.93, 1.06, -2.40, 0)):
        b.xform = Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        b.box((0.082, 0.009, 0.082), (0, -0.0045, 0), "StripWhite", bevel=0.003, segs=2)
        b.box((0.0585, 0.0010, 0.0585), (0, -0.0092, 0), "PaperShade", bevel=0.0)
        b.box((0.0570, 0.0050, 0.0570), (0, -0.0105, 0), "KeyLight", rot=(3.0 if x > 0.9 else -3.0, 0, 0), bevel=0.0012)
        b.xform = HOME
    # A ventilation valve high up over the cupboard, with the grey fan of dust they all have.
    b.lathe([(0.062, 0), (0.066, 0.006), (0.058, 0.014), (0.045, 0.012), (0.043, 0.004)], white, loc=at(0.30, 2.30, 0.0), rot=(90, 0, 0), segs=28, side="up")
    b.lathe([(0, 0.018), (0.030, 0.017), (0.036, 0.010), (0.034, 0.004)], white, loc=at(0.30, 2.30, 0.0), rot=(90, 0, 0), segs=24, side="up")
    b.cyl(0.044, 0.0015, at(0.30, 2.30, 0.0), "PortCavity", rot=(90, 0, 0), segs=24)
    save(m, "clinic_trim")


def window(name, w, h, casements, lift, tilt, sill_deep=0.24):
    """A wooden window with the blinds between its two panes, as they are here. 0.3 m wall.

    lift: for each casement how far its blind hangs above the bottom, and how much it leans.
    """
    m = kit.Model("ClinicWindow")
    b = m.root
    white = "WindowPaint"
    back = 0.235          # where the frame stands in the wall
    f, deep = 0.048, 0.060
    # The sill is a slab of grey limestone, and stands out into the room.
    b.box((w + 0.10, sill_deep + 0.035, 0.022), (0, (sill_deep - 0.035) / 2, 0.006), "Limestone", bevel=0.003, segs=2)
    y = back
    for x in (-w / 2 + f / 2, w / 2 - f / 2):
        b.box((f, deep, h - 0.017), (x, y, h / 2 + 0.0085), white, bevel=0.003)
    b.box((w, deep, f), (0, y, h - f / 2), white, bevel=0.003)
    b.box((w, deep, f), (0, y, f / 2 + 0.017), white, bevel=0.003)
    slats = m.part("Slats", weighted=False)
    glass = m.part("Glass", weighted=False)
    edges = [-w / 2 + f + (w - 2 * f) * i / casements for i in range(casements + 1)]
    s = 0.044
    for i in range(casements):
        lo, hi = edges[i] + 0.002, edges[i + 1] - 0.002
        zl, zh = f + 0.019, h - f - 0.002
        for x in (lo + s / 2, hi - s / 2):
            b.box((s, 0.046, zh - zl), (x, y - 0.012, (zl + zh) / 2), white, bevel=0.004)
        for z in (zl + s / 2, zh - s / 2):
            b.box((hi - lo - 2 * s + 0.004, 0.046, s), ((lo + hi) / 2, y - 0.012, z), white, bevel=0.004)
        gx0, gx1, gz0, gz1 = lo + s, hi - s, zl + s, zh - s
        glass.box((gx1 - gx0, 0.003, gz1 - gz0), ((gx0 + gx1) / 2, y - 0.026, (gz0 + gz1) / 2), "PaneInner", bevel=0.0)
        # The blind: slats 25 mm wide, on two cords, with a weight at the bottom.
        up, lean = lift[i]
        pitch, z = 0.0212, gz1 - 0.022
        b.box((gx1 - gx0, 0.018, 0.020), ((gx0 + gx1) / 2, y, gz1 - 0.008), "SlatWhite", bevel=0.001)
        count = int((gz1 - 0.022 - gz0 - up) / pitch)
        rng = random.Random(name + str(i))
        for k in range(count):
            t = k / max(1, count - 1)
            droop = lean * t ** 3
            turn = tilt + rng.uniform(-1.2, 1.2) + (9.0 if (i, k) in ((0, 17), (1, 31)) else 0.0)
            slats.box((gx1 - gx0 - 0.006, 0.0250, 0.0007), ((gx0 + gx1) / 2, y, z - k * pitch - droop * 0.01), "SlatWhite", rot=(turn, droop, 0), bevel=0.0)
        end = z - count * pitch - lean * 0.01
        slats.box((gx1 - gx0 - 0.006, 0.020, 0.012), ((gx0 + gx1) / 2, y, end), "SlatWhite", rot=(0, lean, 0), bevel=0.002)
        for x in (gx0 + 0.09, gx1 - 0.09):
            slats.box((0.0012, 0.0012, gz1 - end), (x, y - 0.0125, (gz1 + end) / 2), "SlatWhite", bevel=0.0)
        # The knob the blind is turned with, and the handle of the casement.
        side = 1 if i % 2 == 0 else -1
        kx = lo + s / 2 if side > 0 else hi - s / 2
        b.cyl(0.0065, 0.012, (kx, y - 0.034, zh - 0.135), "SlatWhite", rot=(90, 0, 0), segs=12, bevel=0.001)
        hx = hi - s / 2 if side > 0 else lo + s / 2
        b.box((0.022, 0.007, 0.060), (hx, y - 0.0375, zl + 0.36), "HandleAlu", bevel=0.002)
        b.box((0.013, 0.012, 0.115), (hx, y - 0.051, zl + 0.325), "HandleAlu", bevel=0.004, segs=2)
    save(m, name)


@model
def clinic_window_a():
    window("clinic_window_a", 1.40, 1.20, 2, ((0.0, 0.0), (0.165, -1.7)), 40.0)


@model
def clinic_window_b():
    window("clinic_window_b", 1.20, 1.10, 2, ((0.0, 0.0), (0.0, 0.5)), 47.0)


@model
def clinic_hedge():
    """The hedge between the windows and the pavement. Nothing else shows out there."""
    mesh = outside_kit.Mesh("ClinicHedge", 21)
    line = [(-6.6, -0.65, -9.0), (-6.4, -0.65, -2.5), (-6.55, -0.65, 3.4), (-6.3, -0.65, 9.5)]
    outside_kit.hedge(mesh, line, 1.95, 0.95, 21, dense=52, snow=0.45, near=300)
    outside_kit.save([(mesh, "Outside")], "ClinicHedge", os.path.join(OUT, "clinic_hedge.glb"))


def radiator(name, w, seed):
    m = kit.Model("PanelRadiator")
    b = m.root
    z0, h, y = 0.165, 0.500, -0.085
    enamel = "RadiatorEnamel"
    b.box((w, 0.014, h), (0, y - 0.018, z0 + h / 2), enamel, bevel=0.005, segs=2)
    b.box((w, 0.012, h), (0, y + 0.034, z0 + h / 2), enamel, bevel=0.005)
    ribs = int((w - 0.06) / 0.0333)
    for i in range(ribs):
        x = -w / 2 + 0.03 + (i + 0.5) * (w - 0.06) / ribs
        b.box((0.0150, 0.006, h - 0.085), (x, y - 0.0252, z0 + h / 2), enamel, bevel=0.0029)
    # The grille on top: slots, and what children have dropped through them.
    b.box((w - 0.004, 0.078, 0.008), (0, y + 0.006, z0 + h + 0.001), enamel, bevel=0.002)
    slots = int((w - 0.05) / 0.021)
    for i in range(slots):
        b.box((0.0125, 0.044, 0.0006), (-w / 2 + 0.030 + i * 0.021, y + 0.006, z0 + h + 0.0051), "PortCavity", bevel=0.0)
    for x in (-w / 2 + 0.16, w / 2 - 0.16):
        b.box((0.030, 0.050, 0.20), (x, -0.025, z0 + h * 0.55), enamel, bevel=0.002)
    # Pipes up from the floor, the valve and its thermostat.
    x = w / 2 + 0.035
    rod(b, [(x, y, 0), (x, y, z0 + h - 0.045), (w / 2 - 0.005, y, z0 + h - 0.045)], 0.0075, enamel, bend=0.02)
    rod(b, [(x + 0.040, y, 0), (x + 0.040, y, z0 + 0.045), (w / 2 - 0.005, y, z0 + 0.045)], 0.0075, enamel, bend=0.02)
    for px in (x, x + 0.040):
        b.lathe([(0.0085, 0.0), (0.0180, 0.0), (0.0165, 0.006), (0.0085, 0.007)], "StripWhite", loc=(px, y, 0), segs=16)
    b.cyl(0.0120, 0.030, (x, y + 0.004, z0 + h - 0.045), "BareZinc", rot=(90, 0, 0), segs=12, bevel=0.001)
    b.cyl(0.0235, 0.055, (x, y - 0.026, z0 + h - 0.045), "StripWhite", rot=(90, 0, 0), segs=20, bevel=0.005)
    for i in range(10):
        a = 2 * math.pi * i / 10
        b.box((0.0032, 0.040, 0.0032), (x + 0.0235 * math.cos(a), y - 0.058, z0 + h - 0.045 + 0.0235 * math.sin(a)), "StripWhite", rot=(0, -math.degrees(a), 0), bevel=0.001)
    scuffs(b, seed, 6, -w / 2 + 0.05, w / 2 - 0.05, z0 + 0.03, z0 + 0.12, y - 0.0284)
    save(m, name)


@model
def panel_radiator_a():
    radiator("panel_radiator_a", 1.20, 4)


@model
def panel_radiator_b():
    radiator("panel_radiator_b", 0.90, 9)


# -------------------------------------------------------------------------- doors
def lever(b, x, z, front, way, mat="HandleAlu"):
    """A door handle on the face at y = front (-1: that faces -Y), pointing along x by way."""
    s = -1 if front <= 0 else 1
    b.box((0.040, 0.008, 0.170), (x, front + s * 0.004, z - 0.035), mat, bevel=0.003, segs=2)
    b.cyl(0.0085, 0.040, (x, front + s * 0.004, z), mat, rot=(90 if s < 0 else -90, 0, 0), segs=14)
    rod(b, [(x, front + s * 0.040, z), (x, front + s * 0.050, z), (x + way * 0.020, front + s * 0.054, z), (x + way * 0.118, front + s * 0.052, z - 0.002)],
        0.0088, mat, bend=0.014, segs=12)
    b.box((0.005, 0.0012, 0.014), (x, front + s * 0.0085, z - 0.085), "PortCavity", bevel=0.0)


@model
def clinic_door_entrance():
    m = kit.Model("EntranceDoor")
    b = m.root
    w, h, t = 0.866, 2.080, 0.045
    x0 = -0.017
    mid = x0 - w / 2
    # Oak veneer that has been oiled more often round the handle than anywhere else.
    zg0, zg1, gx0, gx1 = 1.12, 1.86, mid - 0.13, mid + 0.13
    y = -0.002
    upright(b, (gx0 - (x0 - w), t, h), ((gx0 + x0 - w) / 2, y + t / 2, 0.012 + h / 2), "DoorOak", bevel=0.002)
    upright(b, (x0 - gx1, t, h), ((gx1 + x0) / 2, y + t / 2, 0.012 + h / 2), "DoorOak", bevel=0.002)
    upright(b, (gx1 - gx0, t, zg0 - 0.012), (mid, y + t / 2, (zg0 + 0.012) / 2), "DoorOak", bevel=0.0)
    upright(b, (gx1 - gx0, t, 0.012 + h - zg1), (mid, y + t / 2, (zg1 + 0.012 + h) / 2), "DoorOak", bevel=0.0)
    for x in (gx0, gx1):
        upright(b, (0.022, 0.008, zg1 - zg0 + 0.022), (x, y - 0.003, (zg0 + zg1) / 2), "DoorOak", bevel=0.003)
    for z in (zg0, zg1):
        b.box((gx1 - gx0 + 0.022, 0.0082, 0.022), (mid, y - 0.003, z), "DoorOak", bevel=0.003)
    pane = m.part("Pane", weighted=False)
    pane.box((gx1 - gx0, 0.006, zg1 - zg0), (mid, y + t / 2, (zg0 + zg1) / 2), "PaneFrosted", bevel=0.0)
    b.box((0.76, 0.0012, 0.200), (mid, y - 0.0006, 0.125), "KickSteel", bevel=0.0004)
    for x in (-0.36, -0.12, 0.13, 0.36):
        screw(b, mid + x, y - 0.0012, 0.212, 40 + 300 * x, 0.003)
    scuffs(b, 77, 16, mid - 0.34, mid + 0.34, 0.04, 0.20, y - 0.0014, "PrintDark")
    lever(b, x0 - w + 0.058, 1.05, y, 1)
    b.cyl(0.0125, 0.010, (x0 - w + 0.058, y, 1.205), "HandleAlu", rot=(90, 0, 0), segs=16, bevel=0.002)
    # The closer, with its arm, and a bell over the door that rings when somebody comes.
    b.box((0.230, 0.045, 0.058), (x0 - 0.190, y - 0.022, 0.012 + h - 0.062), "HandleAlu", bevel=0.004, segs=2)
    rod(b, [(x0 - 0.140, y - 0.050, 0.012 + h - 0.030), (x0 - 0.330, y - 0.120, 0.012 + h - 0.026)], 0.006, "HandleAlu")
    rod(b, [(x0 - 0.330, y - 0.120, 0.012 + h - 0.026), (x0 - 0.190, y - 0.010, 0.012 + h + 0.040)], 0.005, "HandleAlu")
    for z in (0.24, 1.05, 1.86):
        b.cyl(0.0075, 0.085, (x0 + 0.006, y - 0.004, z), "HandleAlu", segs=12, bevel=0.001)
    b.box((w, 0.030, 0.012), (mid, y + 0.02, 0.006), "RubberBlack", bevel=0.001)
    save(m, "clinic_door_entrance")


@model
def clinic_door_treatment():
    m = kit.Model("TreatmentDoor")
    b = m.root
    w, h, t = 0.836, 2.066, 0.040
    # The leaf runs along +Y from the hinge. Its room side is -X, and the passage is +X.
    b.xform = Matrix.Rotation(math.radians(90), 4, "Z")
    # From here on: along the leaf is x, the passage side is -Y.
    b.box((w, t, h), (w / 2 + 0.002, 0.0, 0.010 + h / 2), "DoorPaint", bevel=0.002)
    for side in (-1, 1):
        b.box((w - 0.05, 0.0012, 0.300), (w / 2, side * (t / 2 + 0.0006), 0.175), "KickGrey", bevel=0.0004)
        lever(b, w - 0.055, 1.05, side * t / 2, -1)
    scuffs(b, 12, 12, 0.10, w - 0.10, 0.05, 0.26, -t / 2 - 0.0015)
    for z in (0.25, 1.80):
        b.cyl(0.0070, 0.080, (0.000, -t / 2 - 0.004, z), "HandleAlu", segs=12, bevel=0.001)
    # A plate with what the room is, and a slide under it: LEDIGT or UPPTAGET.
    b.box((0.190, 0.0030, 0.050), (w / 2, -t / 2 - 0.0015, 1.62), "PlateBrown", bevel=0.001)
    m.marker("Label_Sign", (w / 2, -t / 2 - 0.0034, 1.62), xform=b.xform)
    for x in (-0.085, 0.085):
        screw(b, w / 2 + x, -t / 2 - 0.0030, 1.62, 60 * x * 40, 0.0026)
    b.xform = HOME
    save(m, "clinic_door_treatment")


@model
def clinic_door_cupboard():
    m = kit.Model("CupboardDoor")
    b = m.root
    w, h, t = 0.664, 1.974, 0.034
    mid = -w / 2 - 0.003
    # White toward the passage. The inside was never painted: hardboard on a frame.
    b.box((w, t * 0.5, h), (mid, -t * 0.25, 0.008 + h / 2), "DoorPaint", bevel=0.002)
    b.box((w - 0.004, 0.0040, h - 0.004), (mid, 0.0010, 0.008 + h / 2), "Hardboard", bevel=0.0005)
    for x in (mid - w / 2 + 0.026, mid + w / 2 - 0.026):
        upright(b, (0.046, t * 0.46, h - 0.006), (x, t * 0.25, 0.008 + h / 2), "PineOld", bevel=0.002)
    for z in (0.038, 0.98, 0.008 + h - 0.026):
        b.box((w - 0.100, t * 0.46, 0.046), (mid, t * 0.25, z), "PineOld", bevel=0.002)
    # A cupboard's knob, a magnet catch that no longer catches, and where hands have pushed.
    b.cyl(0.0060, 0.018, (mid - w / 2 + 0.042, -t / 2, 1.05), "HandleAlu", rot=(90, 0, 0), segs=12)
    b.lathe([(0, 0.030), (0.011, 0.029), (0.0155, 0.022), (0.013, 0.013), (0.007, 0.010)], "HandleAlu", loc=(mid - w / 2 + 0.042, -t / 2, 1.05), rot=(90, 0, 0), segs=18)
    b.box((0.035, 0.010, 0.016), (mid - w / 2 + 0.030, t / 2 + 0.004, 1.870), "KeyLight", bevel=0.001)
    scuffs(b, 31, 9, mid - 0.25, mid + 0.25, 0.03, 0.22, -t / 2 - 0.0002)
    for z in (0.22, 1.72):
        b.box((0.050, 0.0016, 0.070), (mid + w / 2 - 0.026, t / 2 - 0.0006, z), "BareZinc", bevel=0.0004)
        for dz in (-0.022, 0.022):
            screw(b, mid + w / 2 - 0.030, -t / 2 + 0.034 + 0.0012, z + dz, 33, 0.003)
        b.cyl(0.0050, 0.070, (0.002, t / 2, z - 0.035), "BareZinc", segs=10)
    # Two hooks inside: a bag of bags, and the cleaner's apron.
    for x, z in ((mid + 0.17, 0.966),):
        rod(b, [(x, t / 2 - 0.004, z), (x, t / 2 + 0.035, z), (x, t / 2 + 0.042, z + 0.022)], 0.0024, "BareZinc", bend=0.01, segs=8)
        b.tube([(x - 0.040, t / 2 + 0.038, 0.895), (x - 0.006, t / 2 + 0.036, z + 0.004), (x + 0.006, t / 2 + 0.036, z + 0.004), (x + 0.040, t / 2 + 0.038, 0.895)], 0.0030, "BagWhite", segs=6, step=0.02)
    rounded(b, (0.150, 0.055, 0.230), (mid + 0.168, t / 2 + 0.038, 0.800), "BagWhite", rot=(0, 3, 0), r=0.027, crown=0.0)
    rounded(b, (0.110, 0.045, 0.080), (mid + 0.172, t / 2 + 0.044, 0.700), "BagYellowish", rot=(0, -8, 0), r=0.022)
    save(m, "clinic_door_cupboard")


@model
def socket_list():
    m = kit.Model("SocketList")
    b = m.root
    kit.sheet(b, 0.210, 0.297, lambda u, v: 0.0010 + 0.010 * max(0, 0.30 - v) ** 2 * 6 + 0.004 * max(0.0, u - 0.8) * 5 * (1 - v), "PaperOld")
    for x, z, turn in ((-0.090, 0.138, 38), (0.092, 0.139, -44)):
        b.box((0.044, 0.0002, 0.0165), (x, -0.0030, z), "TapeOld", rot=(0, turn, 0), bevel=0.0)
    m.marker("Text_Top", (0.0, -0.0038, 0.120))
    save(m, "socket_list")


# ---------------------------------------------------------------------- reception
@model
def reception_desk():
    m = kit.Model("ReceptionDesk")
    b = m.root
    lam, wood = "DeskLaminate", "BeechWorn"
    w = 1.80
    # World z = 1.55 - y. The front, toward the patients, is at -Y.
    front = -0.335
    b.box((w - 0.012, 0.022, 0.985), (0.0, front, 0.090 + 0.985 / 2), lam, bevel=0.0015)
    # The front is three panels with a groove between. The middle one was changed: another batch.
    for x in (-0.300, 0.300):
        b.box((0.006, 0.0006, 0.985), (x, front - 0.0112, 0.090 + 0.985 / 2), "PortCavity", bevel=0.0)
    b.box((0.592, 0.0010, 0.983), (0.0, front - 0.0114, 0.090 + 0.985 / 2), "DeskLaminateNew", bevel=0.0003)
    # A batten where knees and bags hit, and the plinth where shoes do.
    b.box((w - 0.010, 0.014, 0.075), (0.0, front - 0.0180, 0.560), wood, bevel=0.004)
    for x in (-0.80, -0.31, 0.29, 0.82):
        b.cyl(0.0050, 0.0010, (x, front - 0.0250, 0.560), "PlugBeech", rot=(90, 0, 0), segs=12)
    b.box((w - 0.030, 0.018, 0.090), (0.0, front + 0.045, 0.045), "PlinthDark", bevel=0.001)
    scuffs(b, 5, 26, -0.55, 0.86, 0.012, 0.080, front + 0.0358, "KickGrey")
    scuffs(b, 6, 9, -0.40, 0.80, 0.100, 0.210, front - 0.0121)
    # The end by the opening. The other end is the wall.
    b.box((0.022, 0.755, 1.075), (w / 2 - 0.011, 0.028, 1.075 / 2), lam, bevel=0.0015)
    b.box((0.008, 0.010, 1.075), (w / 2 - 0.004, front - 0.006, 1.075 / 2), wood, bevel=0.003)
    # The counter patients lean on: laminate with a round beech edge.
    b.box((w - 0.020, 0.300, 0.026), (-0.008, -0.262, 1.092), lam, bevel=0.001)
    b.box((w, 0.030, 0.030), (0.0, -0.420, 1.090), wood, bevel=0.0125, segs=4)
    b.box((0.030, 0.310, 0.030), (w / 2 - 0.002, -0.268, 1.090), wood, bevel=0.0125, segs=4)
    b.box((w - 0.030, 0.018, 0.330), (0.0, -0.140, 0.910), lam, bevel=0.001)
    # The worktop, its edge, and the hole somebody sawed in it afterwards.
    b.box((w - 0.024, 0.535, 0.028), (-0.010, 0.1325, 0.706), "DeskTop", bevel=0.001)
    b.box((w - 0.024, 0.016, 0.030), (-0.010, 0.402, 0.7055), wood, bevel=0.006, segs=3)
    b.lathe([(0.0235, 0.0), (0.0330, 0.0), (0.0320, 0.0024), (0.0245, 0.0024), (0.0235, 0.0)], "SocketDark", loc=(-0.340, -0.075, 0.7200), segs=24)
    b.cyl(0.0236, 0.0005, (-0.340, -0.075, 0.7200), "PortCavity", segs=20)
    b.cyl(0.0236, 0.0005, (-0.340, -0.075, 0.6914), "PortCavity", segs=20)
    # A batten on the wall carries that end. Bracing under, and a unit of drawers at the other.
    b.box((0.022, 0.500, 0.060), (-w / 2 + 0.012, 0.120, 0.662), "PineOld", bevel=0.002)
    b.box((w - 0.05, 0.020, 0.110), (-0.010, -0.115, 0.637), "Chipboard", bevel=0.001)
    dx = 0.640
    b.box((0.400, 0.480, 0.560), (dx, 0.130, 0.345), lam, bevel=0.002)
    for i, (z, high) in enumerate(((0.555, 0.105), (0.437, 0.115), (0.230, 0.280))):
        out = 0.006 if i == 1 else 0.0
        b.box((0.388, 0.018, high), (dx, 0.380 + out, z), "DeskLaminateNew" if i == 1 else lam, bevel=0.002)
        b.box((0.110, 0.014, 0.010), (dx, 0.396 + out, z + high / 2 - 0.026), "HandleAlu", bevel=0.003, segs=2)
        if out:
            # It does not go all the way in. The box behind the front shows in the gap.
            b.box((0.356, 0.020, high - 0.024), (dx, 0.368, z), "Chipboard", bevel=0.0)
    for x in (-0.16, 0.16):
        for y in (-0.06, 0.32):
            b.cyl(0.018, 0.066, (dx + x, y, 0), "BlackPlastic", segs=14, bevel=0.002)
    # What nobody has swept: dust in the corner behind the plinth, a paper clip, a pen cap.
    rng = random.Random(8)
    for _ in range(26):
        x, y = -0.86 + 0.75 * rng.random() ** 1.6, -0.265 + 0.10 * rng.random() ** 2
        rounded(b, (rng.uniform(0.012, 0.045), rng.uniform(0.010, 0.026), rng.uniform(0.004, 0.010)), (x, y, 0.003), "DustGrey", rot=(0, 0, rng.uniform(0, 180)), r=0.004, steps=1, cells=2)
    b.lathe([(0, 0.0), (0.0042, 0.0), (0.0044, 0.022), (0.003, 0.027), (0, 0.028)], "PenBlue", loc=(-0.02, -0.170, 0.0045), rot=(90, 0, 63), segs=10)
    save(m, "reception_desk")


@model
def desk_things():
    """On the desk and the counter, in the desk's own frame."""
    m = kit.Model("DeskThings")
    b = m.root
    top, counter = 0.720, 1.105
    # The telephone, turned to where she sits. It stands up on the counter, between the sign and the pen.
    # Tilted as it is, its low end would go 9 mm into the laminate, so it is lifted by that.
    b.xform = kit._matrix((0.050, -0.262, counter + 0.0092), (0, 0, 171))
    rounded(b, (0.185, 0.215, 0.036), (0, 0, 0.022), "PhoneGrey", rot=(7, 0, 0), r=0.010)
    for i in range(12):
        b.box((0.0145, 0.0105, 0.004), (0.000 + (i % 3) * 0.020, 0.016 - (i // 3) * 0.0165, 0.0432 - (i // 3) * 0.0020), "KeyLight", rot=(7, 0, 0), bevel=0.001)
    for i in range(4):
        b.box((0.0120, 0.0070, 0.003), (0.066, 0.040 - i * 0.0185, 0.0455 - i * 0.0022), "PhoneDark", rot=(7, 0, 0), bevel=0.001)
    b.box((0.062, 0.022, 0.0012), (0.026, 0.067, 0.0502), "LcdGrey", rot=(7, 0, 0), bevel=0.0)
    # The dip where the handset lies, and the two studs it presses down.
    b.box((0.040, 0.150, 0.003), (-0.062, 0, 0.0405), "PhoneDark", rot=(7, 0, 0), bevel=0.001)
    for y in (-0.052, 0.052):
        b.box((0.012, 0.008, 0.006), (-0.062, y, 0.0430 + y * 0.12), "KeyLight", rot=(7, 0, 0), bevel=0.0012)
    on, off = m.part("HandsetOn"), m.part("HandsetOff")
    on.xform = b.xform
    rounded(on, (0.046, 0.208, 0.030), (-0.062, 0, 0.056), "PhoneGrey", rot=(7, 0, 1.5), r=0.013)
    # The prop under the high end. Without it that end hangs in the air.
    b.box((0.150, 0.014, 0.0240), (0, 0.082, 0.0026), "PhoneDark", bevel=0.002)
    # The cord, from the side of the telephone in a loop on the counter and up into the low end of the handset.
    ends = [Vector((-0.091, -0.055, 0.014)), Vector((-0.140, -0.065, -0.006)), Vector((-0.112, -0.158, 0.000)), Vector((-0.061, -0.101, 0.035))]
    coil = []
    for i in range(110):
        t = i / 109
        p = (1 - t) ** 3 * ends[0] + 3 * (1 - t) ** 2 * t * ends[1] + 3 * (1 - t) * t * t * ends[2] + t ** 3 * ends[3]
        a = i * 1.05
        wide = 0.0052 * (1.0 - 0.6 * abs(2 * t - 1) ** 6)
        coil.append((p.x + wide * math.cos(a), p.y, max(-0.0076, p.z + wide * math.sin(a))))
    on.tube(coil, 0.0011, "PhoneDark", segs=5, smooth=False, lead="HandsetCord", ends=("the phone", "the handset"))
    # The same one lying on the counter, on its back, with somebody at the other end. Its cord is pulled out straight in the middle.
    lies = kit._matrix((0.240, -0.262, counter), (0, 0, 194))
    lies.translation.z -= 0.002  # its rounded ends begin 2 mm up
    off.xform = lies
    rounded(off, (0.044, 0.150, 0.020), (0, 0, 0.013), "PhoneGrey", r=0.009)
    for y in (-0.078, 0.078):
        off.lathe([(0, 0.002), (0.020, 0.002), (0.0245, 0.008), (0.0245, 0.026), (0.0215, 0.031), (0, 0.031)], "PhoneGrey", loc=(0, y, 0), segs=28)
        off.lathe([(0, 0.0315), (0.0190, 0.0315), (0.0205, 0.0300)], "PhoneDark", loc=(0, y, 0), segs=28)
        for i in range(7 if y > 0 else 3):
            a = i * math.tau / 6
            r = 0.0 if i == 6 else 0.0085 if y > 0 else 0.004
            off.cyl(0.0013, 0.0004, (r * math.cos(a), y + r * math.sin(a), 0.0314), "PortCavity", segs=8, bevel=0.0)
    off.xform = HOME
    ends = [lies @ Vector((0.004, -0.104, 0.012)), Vector((0.225, -0.125, counter + 0.006)), Vector((0.175, -0.125, counter + 0.006)), b.xform @ Vector((-0.091, -0.098, 0.014))]
    coil = []
    for i in range(150):
        t = i / 149
        p = (1 - t) ** 3 * ends[0] + 3 * (1 - t) ** 2 * t * ends[1] + 3 * (1 - t) * t * t * ends[2] + t ** 3 * ends[3]
        a = i * 1.05
        wide = 0.0050 * (1.0 - 0.45 * math.sin(math.pi * t))
        coil.append((p.x + wide * math.cos(a), p.y, max(counter + 0.0016, p.z + wide * math.sin(a))))
    off.tube(coil, 0.0011, "PhoneDark", segs=5, smooth=False, lead="HandsetCordOff", ends=("the phone", "the handset"))
    b.xform = HOME
    # A letter tray with two floors. The upper one is for what is not finished.
    b.xform = kit._matrix((0.702, 0.012, top), (0, 0, 88))
    for z in (0.004, 0.066):
        b.box((0.255, 0.330, 0.003), (0, 0, z), "TraySmoke", bevel=0.0008)
        for x in (-0.126, 0.126):
            b.box((0.003, 0.330, 0.040), (x, 0, z + 0.020), "TraySmoke", bevel=0.0008)
        b.box((0.255, 0.003, 0.040), (0, -0.164, z + 0.020), "TraySmoke", bevel=0.0008)
    for i in range(9):
        b.box((0.210, 0.297, 0.0016), (0.004 * math.sin(i * 2.4), 0.006 + 0.004 * math.cos(i * 1.7), 0.0068 + i * 0.0017), "CopyPaper" if i % 3 else "FormGreen", rot=(0, 0, 1.2 * math.sin(i * 1.9)), bevel=0.0)
    for i in range(4):
        b.box((0.210, 0.297, 0.0010), (0.006 * math.sin(i * 3.1), 0.010, 0.0686 + i * 0.0011), "CopyPaper" if i != 1 else "CarbonYellow", rot=(0, 0, 2.8 * math.sin(i * 2.2)), bevel=0.0)
    b.xform = HOME
    # A mug that lost its handle holds the pens. It stands between the screen and the letter tray: the screen reaches over the desk to x 0.2.
    b.lathe([(0, 0), (0.036, 0), (0.039, 0.004), (0.040, 0.092), (0.0365, 0.092), (0.035, 0.006), (0, 0.006)], "MugStone", loc=(0.380, -0.070, top), segs=24)
    b.box((0.010, 0.012, 0.012), (0.340, -0.070, top + 0.070), "BeechPale", bevel=0.002)
    for i, (lx, ly, mat, long) in enumerate(((14, 6, "PenWhite", 0.142), (-9, 12, "PenBlue", 0.145), (5, -15, "PrintRed", 0.138), (-14, -4, "Pine", 0.170), (10, -10, "PenWhite", 0.142))):
        b.cyl(0.0042 if mat != "Pine" else 0.0036, long, (0.380 + 0.006 * math.sin(i * 2), -0.070 + 0.006 * math.cos(i * 2), top + 0.008), mat, rot=(lx, ly, 0), segs=8, bevel=0.0008)
    # On the counter: a small sign in a block of plastic, the pen on its chain, and mint green cards.
    b.xform = kit._matrix((-0.180, -0.300, counter), (0, 0, 7))
    b.box((0.150, 0.036, 0.006), (0, 0, 0.003), "ClearPlastic", bevel=0.001)
    b.box((0.150, 0.0040, 0.108), (0, 0.004, 0.058), "CopyPaper", rot=(-12, 0, 0), bevel=0.0006)
    m.marker("Label_Counter", (0, 0.0012, 0.062), rot=(-12, 0, 0), xform=b.xform)
    b.xform = HOME
    b.lathe([(0, 0), (0.024, 0), (0.024, 0.004), (0.010, 0.012), (0.006, 0.020), (0, 0.021)], "SocketDark", loc=(0.330, -0.330, counter), segs=18)
    chain = [(0.330, -0.330, counter + 0.018), (0.345, -0.345, counter + 0.006), (0.375, -0.352, counter + 0.0015), (0.415, -0.330, counter + 0.0015), (0.440, -0.300, counter + 0.0015), (0.462, -0.296, counter + 0.004)]
    pts = [Vector(p) for p in chain]
    for a, c in zip(pts[:-1], pts[1:]):
        n = max(1, int((c - a).length / 0.0042))
        for i in range(n):
            b.lathe([(0, -0.0013), (0.0013, 0), (0, 0.0013)], "BareZinc", loc=tuple(a.lerp(c, i / n)), segs=6)
    b.cyl(0.0040, 0.128, (0.462, -0.296, counter + 0.0042), "PenBlue", rot=(90, 0, 124), segs=10, bevel=0.001)
    b.xform = kit._matrix((-0.420, -0.290, counter), (0, 0, -11))
    b.box((0.094, 0.062, 0.020), (0, 0, 0.010), "SocketDark", bevel=0.002)
    for i in range(12):
        b.box((0.086, 0.054, 0.0009), (0.0006 * math.sin(i * 3), 0.001 * math.cos(i * 2.3), 0.0190 + i * 0.0010), "CardMint", rot=(0, 0, 0.9 * math.sin(i * 1.3)), bevel=0.0)
    b.text("N\u00c4STA BES\u00d6K", 0.0068, (0, 0.012, 0.0308), "PrintDark", rot=(-90, 0, 0), bold=True)
    for z in (0.002, -0.010):
        b.box((0.066, 0.0004, 0.0001), (0, z, 0.0307), "PrintDark", bevel=0.0)
    b.xform = HOME
    save(m, "desk_things")


@model
def birgitta_notebook():
    """Open, two pages, with a rubber band and a pencil. Read from -Y."""
    m = kit.Model("Notebook")
    b = m.root
    b.box((0.302, 0.214, 0.003), (0, 0, 0.0015), "BookOil", bevel=0.001)
    for side in (-1, 1):
        for i in range(5):
            b.box((0.142 - i * 0.0012, 0.205, 0.0011), (side * (0.0735 - i * 0.0004), 0, 0.0036 + i * 0.0011 * (0.7 if side > 0 else 1.0)), "NotePaper", rot=(0, side * -0.4, 0), bevel=0.0)
        z = 0.0086 if side < 0 else 0.0071
        for k in range(19):
            b.box((0.134, 0.00035, 0.0001), (side * 0.0735, 0.080 - k * 0.0090, z), "StampSky", rot=(0, side * -0.4, 0), bevel=0.0)
        m.marker("Text_Left" if side < 0 else "Text_Right", (side * 0.0735, 0.0845, z + 0.0006), rot=(-90, 0, 0))
    b.box((0.0040, 0.205, 0.0060), (0, 0, 0.0040), "NotePaper", bevel=0.0018)
    b.cyl(0.0036, 0.150, (0.040, -0.080, 0.0120), "PencilRed", rot=(90, 0, 68), segs=6)
    b.lathe([(0.0036, 0), (0.0006, 0.014), (0, 0.015)], "Pine", loc=(0.040 + 0.150 * math.sin(math.radians(68)), -0.080 - 0.150 * math.cos(math.radians(68)), 0.0120), rot=(90, 0, 68), segs=6)
    save(m, "birgitta_notebook")


@model
def clinic_sign():
    """KVARNBACKENS TANDVÅRD in cut letters from 1984. One fell and was replaced."""
    m = kit.Model("ClinicSign")
    b = m.root
    words = "KVARNBACKENS TANDV\u00c5RD"
    size, x = 0.134, 0.0
    spots = []
    rng = random.Random(1984)
    for i, letter in enumerate(words):
        if letter == " ":
            x += size * 0.42
            continue
        spots.append((i, letter, x))
        tmp = kit.Part(m, "measure")
        wide = letters(tmp, letter, size, (0, 0, 0), "SignBrown")
        tmp.bm.free()
        x += wide + size * (0.095 if letter not in "AV" else 0.055)
    half = x / 2
    for i, letter, lx in spots:
        new = i == 6   # the second A: ordered from another firm in 2003, and a little too white
        lean = rng.uniform(-0.5, 0.5) if i != 17 else -2.6
        letters(b, letter, size * (0.985 if new else 1.0), (lx - half, -0.004, -size * 0.36 + (0.002 if new else 0.0)), "SignNew" if new else "SignBrown",
                rot=(0, lean, 0), deep=0.010 if not new else 0.006, bevel=0.0008)
        for dz in (0.25, 0.75):
            b.cyl(0.0022, 0.005, (lx - half + size * 0.10, 0.0, -size * 0.36 + size * 0.70 * dz), "BlackPlastic", rot=(90, 0, 0), segs=6)
    print("SIGN_WIDTH %.3f" % x)
    save(m, "clinic_sign")


@model
def filing_cabinet():
    m = kit.Model("FilingCabinet")
    b = m.root
    w, d, h = 0.420, 0.620, 1.300
    steel = "CabinetSteel"
    b.box((w, d - 0.020, h - 0.030), (0, 0.010, 0.030 + (h - 0.030) / 2), steel, bevel=0.003)
    b.box((w - 0.030, d - 0.050, 0.032), (0, 0.006, 0.016), "BlackPlastic", bevel=0.001)
    high = (h - 0.030 - 0.040) / 4
    for i in range(4):
        z = 0.030 + 0.020 + high * (3 - i) + high / 2
        out = (0.0, 0.0, 0.012, 0.0)[i]
        y = -d / 2 + 0.010 - out
        b.box((w - 0.010, 0.0010, high - 0.002), (0, -d / 2 + 0.0195, z), "PortCavity", bevel=0.0)
        b.box((w - 0.016, 0.020, high - 0.008), (0, y, z), steel, bevel=0.003, segs=2)
        # A pressed handle along the top of each drawer, bare where it is taken hold of, and the card.
        b.box((0.150, 0.016, 0.012), (0, y - 0.016, z + high * 0.18), "HandleAlu", bevel=0.004, segs=2)
        for x in (-0.066, 0.066):
            b.box((0.010, 0.010, 0.010), (x, y - 0.012, z + high * 0.18), "HandleAlu", bevel=0.001)
        b.box((0.094, 0.0020, 0.040), (0, y - 0.0108, z + high * 0.18 - 0.050), "HandleAlu", bevel=0.0006)
        b.box((0.084, 0.0006, 0.030), (0, y - 0.0121, z + high * 0.18 - 0.050), "PaperEdge", bevel=0.0)
        m.marker("Label_%d" % (i + 1), (0, y - 0.0128, z + high * 0.18 - 0.050))
    b.cyl(0.0085, 0.004, (w / 2 - 0.040, -d / 2 + 0.002, h - 0.022), "HandleAlu", rot=(90, 0, 0), segs=16, bevel=0.0008)
    b.box((0.0015, 0.0006, 0.007), (w / 2 - 0.040, -d / 2 - 0.0021, h - 0.022), "PortCavity", bevel=0.0)
    scuffs(b, 19, 8, -0.18, 0.18, 0.05, 0.16, -d / 2 - 0.0002)
    # Rings from other pots, on top.
    for x, y, r in ((0.05, 0.16, 0.052), (0.075, 0.085, 0.047)):
        b.lathe([(r - 0.0016, 0), (r + 0.0014, 0), (r + 0.0014, 0.0002), (r - 0.0016, 0.0002), (r - 0.0016, 0)], "WaterRing", loc=(x, y, h), segs=36)
    save(m, "filing_cabinet")


@model
def clinic_plant():
    """A spider plant that has had the same pot since the nineties. Its leaves lie over the W4."""
    m = kit.Model("ClinicPlant")
    b = m.root
    b.lathe([(0, 0), (0.078, 0), (0.092, 0.016), (0.089, 0.017), (0.074, 0.004), (0, 0.004)], "PotTerra", segs=30)
    b.lathe([(0, 0.004), (0.056, 0.004), (0.074, 0.098), (0.080, 0.099), (0.081, 0.121), (0.074, 0.121), (0.071, 0.104), (0, 0.104)], "PotTerra", segs=30)
    b.cyl(0.070, 0.003, (0, 0, 0.104), "PotSoil", segs=20)
    rng = random.Random(41)
    for i in range(58):
        a = rng.uniform(0, 2 * math.pi)
        long = rng.uniform(0.18, 0.36)
        rise = rng.uniform(0.35, 1.15)
        dry = i % 13 == 0
        out = Vector((math.cos(a), math.sin(a), 0))
        # The wall is close behind and to one side: leaves there are bent up.
        near = max(0.0, out.y * 0.7 - out.x * 0.1)
        pts, widths = [], []
        n = 9
        for k in range(n):
            t = k / (n - 1)
            r = 0.012 + long * (0.72 * t - 0.10 * t * t) * (1 - 0.45 * near)
            z = 0.106 + long * (rise * t - (rise * 0.62 + 0.52) * t * t) + near * 0.10 * t
            z = max(z, 0.012 if r > 0.10 else 0.112)
            twist = 0.030 * math.sin(i * 1.7) * t * t
            pts.append((out.x * r - out.y * twist, out.y * r + out.x * twist, z))
            widths.append(0.0125 * min(1.0, 0.45 + 2.6 * t) * (1 - t ** 3.2) + 0.0008)
        side = (-out.y, out.x, 0.12 * math.sin(i))
        ribbon(b, pts, widths, "LeafDry" if dry else ("LeafGreen" if i % 3 else "LeafDark"), side)
        if not dry:  # the pale stripe down the middle
            ribbon(b, [(p[0], p[1], p[2] + 0.0008) for p in pts[:-1]], [w * 0.34 for w in widths[:-1]], "LeafPale", side)
    # A runner with a small one on it, hanging over the edge.
    run = [(0.02, -0.03, 0.115), (0.09, -0.10, 0.175), (0.17, -0.10, 0.150), (0.225, -0.085, 0.075)]
    b.tube(run, 0.0012, "LeafPale", segs=5, step=0.02)
    for i in range(9):
        a = i * 0.7
        o = Vector((math.cos(a), math.sin(a), 0))
        ribbon(b, [tuple(Vector(run[-1]) + o * r + Vector((0, 0, z))) for r, z in ((0, 0), (0.03, 0.022), (0.058, 0.012), (0.078, -0.012))], (0.004, 0.007, 0.005, 0.001), "LeafGreen", (-o.y, o.x, 0))
    save(m, "clinic_plant")


@model
def office_chair():
    m = kit.Model("OfficeChair")
    b = m.root
    for i in range(5):
        a = math.radians(72 * i + 11)
        c, s = math.cos(a), math.sin(a)
        b.xform = Matrix.Rotation(a, 4, "Z")
        rounded(b, (0.285, 0.046, 0.030), (0.150, 0, 0.082), "BlackPlastic", rot=(0, 5, 0), r=0.012, steps=2)
        b.xform = Matrix.Translation((0.275 * c, 0.275 * s, 0)) @ Matrix.Rotation(a + 0.9 * i, 4, "Z")
        for y in (-0.014, 0.014):
            b.cyl(0.0265, 0.016, (0.010, y + 0.008, 0.0265), "BlackPlastic", rot=(90, 0, 0), segs=18, bevel=0.003)
        b.cyl(0.008, 0.045, (0, 0, 0.030), "HandleAlu", segs=10)
        b.xform = HOME
    b.cyl(0.028, 0.130, (0, 0, 0.070), "BlackPlastic", segs=16, bevel=0.003)
    b.cyl(0.014, 0.190, (0, 0, 0.190), "HandleAlu", segs=14)
    b.box((0.180, 0.200, 0.045), (0, 0.010, 0.395), "BlackPlastic", bevel=0.006)
    rounded(b, (0.480, 0.460, 0.075), (0, -0.010, 0.440), "ChairBlue", r=0.034, crown=0.012, sag=0.014)
    rounded(b, (0.470, 0.450, 0.020), (0, -0.010, 0.408), "BlackPlastic", r=0.009)
    # The back, on its bracket, and a knob nobody turns.
    rod(b, [(0, 0.09, 0.392), (0, 0.285, 0.392), (0, 0.262, 0.760)], 0.014, "BlackPlastic", bend=0.06)
    rounded(b, (0.420, 0.070, 0.400), (0, 0.232, 0.735), "ChairBlue", rot=(-8, 0, 0), r=0.032)
    rounded(b, (0.400, 0.018, 0.380), (0, 0.272, 0.738), "BlackPlastic", rot=(-8, 0, 0), r=0.008)
    b.cyl(0.022, 0.030, (0, 0.300, 0.560), "BlackPlastic", rot=(90, 0, 0), segs=12, bevel=0.004)
    rod(b, [(0.09, 0.0, 0.392), (0.235, -0.01, 0.386)], 0.0045, "HandleAlu")
    b.cyl(0.0075, 0.035, (0.225, -0.01, 0.386), "BlackPlastic", rot=(0, 90, 0), segs=10, bevel=0.002)
    # A crocheted cushion. It is hers, and has been washed.
    rounded(b, (0.330, 0.320, 0.026), (0.012, -0.005, 0.489), "CrochetRust", rot=(0, 0, 9), r=0.012, sag=0.006)
    rounded(b, (0.215, 0.205, 0.028), (0.012, -0.005, 0.4893), "CrochetCream", rot=(0, 0, 9), r=0.012, sag=0.006)
    rounded(b, (0.105, 0.098, 0.030), (0.012, -0.005, 0.4897), "CrochetRust", rot=(0, 0, 9), r=0.012, sag=0.006)
    save(m, "office_chair")


@model
def sideboard():
    m = kit.Model("Sideboard")
    b = m.root
    w, d, h = 0.820, 0.400, 0.860
    b.box((w - 0.004, d - 0.022, h - 0.090), (0, 0.010, 0.070 + (h - 0.095) / 2), "DeskLaminate", bevel=0.001)
    b.box((w - 0.030, d - 0.060, 0.070), (0, 0.020, 0.035), "PlinthDark", bevel=0.001)
    b.box((w + 0.010, d + 0.006, 0.026), (0, -0.002, h - 0.013), "BeechWorn", bevel=0.004, segs=2)
    for side in (-1, 1):
        turn = 0.0 if side < 0 else -1.6
        b.xform = kit._matrix((side * w / 2, -d / 2 + 0.010, 0), (0, 0, turn))
        b.box((w / 2 - 0.004, 0.018, h - 0.108), (-side * (w / 4), 0, 0.074 + (h - 0.108) / 2), "DeskLaminate", bevel=0.002)
        b.box((0.012, 0.018, 0.100), (-side * (w / 2 - 0.045), -0.018, h - 0.170), "HandleAlu", bevel=0.004, segs=2)
        b.xform = HOME
    scuffs(b, 22, 8, -0.36, 0.36, 0.02, 0.065, -d / 2 + 0.0499, "KickGrey")
    # Coffee, from the years before the tray.
    b.lathe([(0.0330, 0), (0.0355, 0), (0.0355, 0.0002), (0.0330, 0.0002), (0.0330, 0)], "CoffeeStain", loc=(0.045, -0.120, h), segs=32)
    save(m, "sideboard")


@model
def coffee_maker():
    m = kit.Model("CoffeeMaker")
    b = m.root
    body = "MakerCream"
    b.box((0.165, 0.235, 0.030), (0, 0, 0.018), body, bevel=0.008, segs=3)
    b.lathe([(0, 0.0), (0.058, 0.0), (0.060, 0.004), (0, 0.005)], "BlackPlastic", loc=(0, -0.045, 0.032), segs=26)
    b.box((0.155, 0.080, 0.290), (0, 0.075, 0.175), body, bevel=0.010, segs=3)
    b.box((0.165, 0.215, 0.050), (0, 0.006, 0.300), body, bevel=0.012, segs=3)
    b.lathe([(0.034, 0), (0.052, 0.050), (0.060, 0.092), (0.056, 0.092), (0.030, 0.004)], "MakerBrown", loc=(0, -0.045, 0.186), segs=24)
    b.box((0.012, 0.004, 0.140), (0.058, 0.0340, 0.170), "ClearPlastic", bevel=0.001)
    glass = m.part("Pot", weighted=False)
    glass.lathe([(0.052, 0), (0.060, 0.012), (0.062, 0.060), (0.050, 0.108), (0.048, 0.120)], "PotGlass", loc=(0, -0.045, 0.038), segs=26)
    b.lathe([(0, 0.002), (0.050, 0.002), (0.0580, 0.012), (0.0590, 0.036), (0, 0.036)], "Coffee", loc=(0, -0.045, 0.038), segs=26)
    b.lathe([(0.049, 0.112), (0.053, 0.112), (0.053, 0.126), (0.049, 0.126), (0.049, 0.112)], "MakerBrown", loc=(0, -0.045, 0.038), segs=26)
    rod(b, [(0, -0.096, 0.158), (0, -0.145, 0.158), (0, -0.150, 0.068), (0, -0.105, 0.062)], 0.0075, "MakerBrown", bend=0.022)
    b.box((0.022, 0.006, 0.014), (-0.045, -0.1185, 0.020), "RockerGlow", bevel=0.001)
    b.text("BRYGGA", 0.0055, (0.020, -0.1180, 0.020), "PrintDark")
    # Its lead comes out at the back, low down. The room's script lays it to a socket.
    b.cyl(0.0052, 0.010, (-0.050, 0.1140, 0.0200), body, rot=(-90, 0, 0), segs=12, bevel=0.001)
    m.marker("Cable_Out", (-0.050, 0.1235, 0.0200), rot=(0, 0, 180))
    save(m, "coffee_maker")


def cup(b, x, y, z, mat, band, turn, r=0.036, h=0.078):
    b.xform = kit._matrix((x, y, z), (0, 0, turn))
    b.lathe([(0, 0), (r * 0.80, 0), (r, 0.012), (r * 1.02, h), (r * 0.94, h), (r * 0.90, 0.014), (0, 0.008)], mat, segs=22)
    if band:
        b.lathe([(r * 1.024, h * 0.62), (r * 1.032, h * 0.62), (r * 1.034, h * 0.74), (r * 1.024, h * 0.74)], band, segs=22)
    rod(b, [(r * 0.98, 0, h * 0.80), (r * 1.62, 0, h * 0.76), (r * 1.56, 0, h * 0.30), (r * 0.98, 0, h * 0.24)], 0.0042, mat, bend=0.014, segs=8)
    b.xform = HOME


@model
def clinic_cups():
    m = kit.Model("ClinicCups")
    b = m.root
    b.box((0.310, 0.205, 0.004), (0, 0, 0.002), "TrayBirch", bevel=0.001)
    for y in (-0.100, 0.100):
        b.box((0.310, 0.007, 0.016), (0, y, 0.008), "TrayBirch", bevel=0.003)
    for x in (-0.153, 0.153):
        b.box((0.007, 0.205, 0.016), (x, 0, 0.008), "TrayBirch", bevel=0.003)
    cup(b, -0.085, 0.035, 0.004, "MugStone", "StampRust", 130)
    cup(b, 0.000, 0.045, 0.004, "MugEnamel", "ConnBlue", 215, r=0.034, h=0.088)
    cup(b, 0.082, -0.030, 0.004, "MugStone", "StampRust", 28)
    # The fourth of that set is upside down: it leaks.
    b.xform = kit._matrix((-0.050, -0.052, 0.082), (180, 0, 40))
    b.lathe([(0, 0), (0.029, 0), (0.036, 0.012), (0.0367, 0.078), (0.034, 0.078), (0.032, 0.014), (0, 0.008)], "MugStone", segs=22)
    b.xform = HOME
    # Sugar lumps in their carton, opened at the wrong end.
    b.box((0.052, 0.096, 0.050), (0.112, 0.045, 0.029), "SugarBlue", rot=(0, 0, -14), bevel=0.001)
    b.box((0.044, 0.0005, 0.018), (0.1005, -0.0022, 0.030), "StickerWhite", rot=(0, 0, -14), bevel=0.0)
    b.text("BITSOCKER", 0.0070, (0.1003, -0.0028, 0.030), "PrintRed", rot=(0, 0, -14), bold=True)
    for i in range(3):
        b.box((0.016, 0.016, 0.011), (0.030 + 0.021 * i, -0.078 + 0.004 * i, 0.0095), "StickerWhite", rot=(0, 0, 23 * i), bevel=0.001)
    save(m, "clinic_cups")


@model
def wall_clock():
    m = kit.Model("WallClock")
    b = m.root
    b.lathe([(0.128, 0), (0.132, 0.004), (0.132, 0.032), (0.126, 0.040), (0.120, 0.040), (0.119, 0.028), (0.119, 0.010)], "SignBrown", rot=(90, 0, 0), segs=48)
    b.cyl(0.120, 0.012, (0, 0, 0), "StickerWhite", rot=(90, 0, 0), segs=48)
    for i in range(60):
        a = math.radians(6 * i)
        big = i % 5 == 0
        r = 0.105 if big else 0.110
        b.box((0.0044 if big else 0.0012, 0.0003, 0.017 if big else 0.006), (r * math.sin(a), -0.0122, r * math.cos(a)), "PrintDark", rot=(0, math.degrees(a), 0), bevel=0.0)
    m.marker("Hands", (0, -0.0140, 0))
    for name, long, wide, y in (("HourHand", 0.066, 0.0070, -0.0150), ("MinuteHand", 0.098, 0.0050, -0.0165), ("SecondHand", 0.102, 0.0014, -0.0180)):
        hand = m.part(name, weighted=False)
        hand.box((wide, 0.0008, long + 0.018), (0, y, long / 2 - 0.009), "PrintDark" if name != "SecondHand" else "PrintRed", bevel=0.0)
    b.cyl(0.0060, 0.008, (0, -0.0120, 0), "PrintDark", rot=(90, 0, 0), segs=14)
    save(m, "wall_clock")


# ------------------------------------------------------------------- waiting room
def chair_old(name, seed, seat_mat, turn):
    """Laminated beech and brown wool, 1984. Arms worn through to pale wood."""
    m = kit.Model("WaitingChairOld")
    b = m.root
    wood = "BeechWorn"
    for side in (-1, 1):
        x = side * 0.262
        # One bent piece: the front leg turns into the arm and comes down as the back leg.
        path = fillet([(x, -0.232, 0.0), (x, -0.215, 0.615), (x, 0.225, 0.585), (x, 0.268, 0.0)], 0.070, 6)
        for a, c in zip(path[:-1], path[1:]):
            d = Vector(c) - Vector(a)
            mid = (Vector(a) + Vector(c)) / 2
            b.box((0.040, d.length + 0.0035, 0.022), tuple(mid), wood, rot=(math.degrees(math.atan2(d.z, d.y)), 0, 0), bevel=0.0035)
        b.box((0.0402, 0.190, 0.0006), (x, -0.055 + 0.03 * side, 0.6135), "BeechPale", rot=(-3.9, 0, 0), bevel=0.0)
        for y in (-0.150, 0.180):
            b.cyl(0.0060, 0.0014, (x + side * 0.0195, y, 0.375), "BareZinc", rot=(0, 90 * side, 0), segs=12)
    for y, z in ((-0.175, 0.372), (0.205, 0.350)):
        b.box((0.490, 0.022, 0.050), (0, y, z), wood, bevel=0.003)
    rounded(b, (0.480, 0.485, 0.085), (0, -0.010, 0.420), seat_mat, rot=(3, 0, turn), r=0.036, crown=0.016, sag=0.018)
    rounded(b, (0.480, 0.080, 0.400), (0, 0.222, 0.655), seat_mat, rot=(-13, 0, -turn), r=0.036)
    # Buttons in the back, one of them lost.
    rng = random.Random(seed)
    for i, x in enumerate((-0.115, 0.115)):
        if seed == 2 and i == 0:
            continue
        b.lathe([(0, 0.004), (0.007, 0.003), (0.010, 0)], "WoolBrownDark", loc=(x, 0.180 + rng.uniform(-0.001, 0.001), 0.670), rot=(77, 0, 0), segs=12)
    # Piping along the front of the seat.
    b.tube([(-0.222, -0.238, 0.440), (0, -0.247, 0.446), (0.222, -0.238, 0.440)], 0.0032, "WoolBrownDark", segs=6, step=0.03)
    save(m, name)


@model
def waiting_chair_old():
    chair_old("waiting_chair_old", 1, "WoolBrown", 0.6)


@model
def waiting_chair_old_b():
    chair_old("waiting_chair_old_b", 2, "WoolBrownWorn", -1.8)


def chair_new(name, seed, turn):
    """Steel legs, a moulded back, grey-blue cloth. Bought by the pair in 1999."""
    m = kit.Model("WaitingChairNew")
    b = m.root
    steel = "TubeGrey"
    for side in (-1, 1):
        x = side * 0.235
        rod(b, [(x, -0.225, 0.008), (x * 0.96, -0.205, 0.425), (x * 0.96, 0.150, 0.415), (x * 0.92, 0.235, 0.520), (x * 0.86, 0.290, 0.790)], 0.0110, steel, bend=0.05)
        rod(b, [(x, 0.255, 0.008), (x * 0.97, 0.110, 0.405)], 0.0110, steel)
        for y in (-0.225, 0.255):
            b.cyl(0.0145, 0.016, (x, y, 0), "BlackPlastic", segs=12, bevel=0.002)
    for y, z in ((-0.150, 0.412), (0.120, 0.405)):
        rod(b, [(-0.225, y, z), (0.225, y, z)], 0.0085, steel)
    rounded(b, (0.470, 0.440, 0.055), (0, -0.020, 0.448), "ClothBlueGrey", rot=(2.5, 0, turn), r=0.026, crown=0.010, sag=0.012)
    rounded(b, (0.455, 0.425, 0.014), (0, -0.020, 0.420), "BlackPlastic", rot=(2.5, 0, turn), r=0.006)
    rounded(b, (0.440, 0.045, 0.310), (0, 0.250, 0.690), "ClothBlueGrey", rot=(-12, 0, -turn), r=0.021)
    rounded(b, (0.446, 0.014, 0.318), (0, 0.276, 0.695), "BlackPlastic", rot=(-12, 0, -turn), r=0.006)
    if seed == 1:  # a dark patch where a coffee was
        b.lathe([(0, 0.0006), (0.045, 0.0005), (0.052, 0)], "ClothStain", loc=(0.085, -0.130, 0.4758), rot=(3, 1, 0), segs=20, scale=(1.3, 0.8, 1))
    save(m, name)


@model
def waiting_chair_new():
    chair_new("waiting_chair_new", 1, 0.8)


@model
def waiting_chair_new_b():
    chair_new("waiting_chair_new_b", 2, -0.7)


@model
def magazine_table():
    m = kit.Model("MagazineTable")
    b = m.root
    for x in (-0.195, 0.195):
        for y in (-0.195, 0.195):
            b.box((0.036, 0.036, 0.418), (x, y, 0.209), "BeechWorn", bevel=0.005, segs=2)
    for s in (-1, 1):
        b.box((0.360, 0.018, 0.050), (0, s * 0.195, 0.400), "BeechWorn", bevel=0.002)
        b.box((0.018, 0.360, 0.050), (s * 0.195, 0, 0.400), "BeechWorn", bevel=0.002)
    b.box((0.460, 0.460, 0.022), (0, 0, 0.440), "BeechWorn", bevel=0.005, segs=2)
    b.box((0.370, 0.370, 0.012), (0, 0, 0.150), "BeechWorn", bevel=0.002)
    for i in range(7):
        b.box((0.205, 0.275, 0.0055), (-0.03 + 0.006 * math.sin(i * 2.2), 0.01 + 0.005 * math.cos(i * 3.1), 0.159 + i * 0.0056), ("PaperGloss", "StampSky", "PaperShade")[i % 3], rot=(0, 0, 3 * math.sin(i * 1.4)), bevel=0.0012)
    save(m, "magazine_table")


def cover(b, kind, title, issue, back, ink, w=0.205, d=0.275):
    """A magazine cover lying in the part's frame, top at z = 0, read from -Y."""
    flat = b.xform
    b.xform = flat @ kit._matrix((0, 0, 0.0004), (-90, 0, 0))
    b.box((w - 0.004, 0.0002, d - 0.004), (0, 0, 0), back, bevel=0.0)
    size = min(0.036, w * 1.35 / max(4, len(title)))
    b.text(title, size, (0, -0.0004, d / 2 - 0.026), ink, bold=True)
    b.text(issue, 0.0058, (w / 2 - 0.010, -0.0004, d / 2 - 0.048), ink, align="RIGHT")
    y = -0.0004
    if kind == "sail":
        b.poly([(-0.085, y, -0.075), (0.085, y, -0.075), (0.085, y, -0.125), (-0.085, y, -0.125)], "PetrolDeep")
        b.poly([(-0.060, y * 1.5, -0.068), (-0.045, y * 1.5, -0.088), (0.035, y * 1.5, -0.088), (0.062, y * 1.5, -0.060)], "StickerWhite")
        b.poly([(-0.006, y * 1.5, -0.056), (0.052, y * 1.5, -0.050), (-0.002, y * 1.5, 0.070)], "PaperGloss")
        b.poly([(-0.011, y * 1.5, -0.056), (-0.050, y * 1.5, -0.052), (-0.009, y * 1.5, 0.050)], "StampRust")
        b.box((0.0016, 0.0001, 0.140), (-0.008, y * 1.6, 0.008), "PrintDark", bevel=0.0)
    elif kind == "motor":
        b.poly([(-0.085, y, 0.000), (0.085, y, 0.014), (0.085, y, -0.120), (-0.085, y, -0.120)], "StampSky")
        b.poly([(-0.070, y * 1.5, -0.028), (0.078, y * 1.5, -0.014), (0.044, y * 1.5, -0.058), (-0.062, y * 1.5, -0.060)], "FaluRed")
        b.poly([(-0.030, y * 1.6, -0.024), (0.020, y * 1.6, -0.019), (0.006, y * 1.6, 0.008), (-0.030, y * 1.6, 0.006)], "StickerWhite")
        b.poly([(-0.082, y * 1.6, -0.064), (0.020, y * 1.6, -0.066), (-0.082, y * 1.6, -0.088)], "StickerWhite")
    else:
        b.poly([(-0.080, y, 0.056), (0.080, y, 0.056), (0.080, y, -0.120), (-0.080, y, -0.120)], "CrateRed")
        b.lathe([(0, 0), (0.034, 0), (0.034, 0.0001), (0, 0.0001)], "FriendSkinPrint", loc=(0.0, y * 1.5, -0.010), rot=(90, 0, 0), segs=16, scale=(0.8, 1.0, 1))
        b.poly([(-0.056, y * 1.5, -0.120), (0.056, y * 1.5, -0.120), (0.030, y * 1.5, -0.048), (-0.030, y * 1.5, -0.048)], "StampSky")
    for i in range(3):
        b.box((0.055 + 0.012 * i, 0.0001, 0.0035), (-w / 2 + 0.040 + 0.006 * i, y * 1.8, -d / 2 + 0.028 - i * 0.0075), ink, bevel=0.0)
    b.xform = flat


@model
def magazines():
    """Boats, all of them: Eva's husband brings them when he has read them. One is about people."""
    m = kit.Model("Magazines")
    b = m.root
    pile = (("PaperGloss", -4), ("PaperGloss", 2.5), ("PaperShade", -9), ("PaperGloss", 5))
    for i, (mat, turn) in enumerate(pile):
        b.box((0.205, 0.275, 0.0050), (-0.080 + 0.004 * math.sin(i * 2), 0.030 + 0.004 * math.cos(i), 0.0025 + i * 0.0051), mat, rot=(0, 0, turn), bevel=0.001)
    b.xform = kit._matrix((-0.080, 0.030, 0.0205), (0, 0, 5))
    cover(b, "sail", "RORKULTEN", "Nr 4  2006", "PaperGloss", "PetrolDeep")
    b.xform = kit._matrix((0.105, -0.035, 0.0), (0, 0, -17))
    b.box((0.205, 0.275, 0.0045), (0, 0, 0.0023), "PaperGloss", bevel=0.001)
    b.xform = b.xform @ Matrix.Translation((0, 0, 0.0046))
    cover(b, "motor", "RORKULTEN", "Nr 1  2008", "PaperGloss", "PrintDark")
    b.xform = kit._matrix((0.060, 0.085, 0.0052), (0, 0, 24))
    b.xform = b.xform @ Matrix.Translation((0.0, 0.0, 0.0150))
    b.box((0.190, 0.255, 0.0030), (0, 0, -0.0016), "PaperGloss", bevel=0.0008)
    cover(b, "face", "HEMVECKAN", "Nr 31  2007", "CarbonPink", "PrintRed", 0.190, 0.255)
    b.xform = HOME
    save(m, "magazines")


@model
def aquarium():
    m = kit.Model("Aquarium")
    b = m.root
    w, d, h0 = 0.620, 0.320, 0.720
    # The cabinet it came with: a folder-brown laminate that was called oak.
    upright(b, (w, d - 0.018, h0 - 0.060), (0, 0.009, 0.050 + (h0 - 0.060) / 2), "TankOak", bevel=0.001)
    b.box((w - 0.030, d - 0.050, 0.052), (0, 0.010, 0.026), "PlinthDark", bevel=0.001)
    b.box((w + 0.012, d + 0.010, 0.022), (0, 0, h0 - 0.011), "TankOak", bevel=0.003, segs=2)
    for side in (-1, 1):
        upright(b, (w / 2 - 0.004, 0.018, h0 - 0.095), (side * w / 4, -d / 2 + 0.009, 0.055 + (h0 - 0.095) / 2), "TankOak", bevel=0.002)
        b.cyl(0.011, 0.018, (side * 0.045, -d / 2, h0 - 0.190), "HandleAlu", rot=(90, 0, 0), segs=16, bevel=0.003)
    # Water has got under the edge of the laminate at one corner.
    b.box((0.070, 0.0004, 0.030), (0.255, -d / 2 - 0.0003, 0.090), "WaterRing", rot=(0, 8, 0), bevel=0.0)
    # The tank: 600 x 300 x 360, glass of 6 mm, silicone in the corners, a black plastic rim.
    tw, td, th, z0 = 0.600, 0.300, 0.360, h0 + 0.004
    glass = m.part("TankGlass", weighted=False)
    glass.box((tw, 0.006, th), (0, -td / 2 + 0.003, z0 + th / 2), "TankPane", bevel=0.0)
    for s in (-1, 1):
        glass.box((0.006, td - 0.012, th), (s * (tw / 2 - 0.003), 0, z0 + th / 2), "TankPane", bevel=0.0)
        for y in (-td / 2 + 0.008, td / 2 - 0.008):
            b.box((0.004, 0.004, th), (s * (tw / 2 - 0.008), y, z0 + th / 2), "PortCavity", bevel=0.0)
    b.box((tw + 0.004, td + 0.004, 0.012), (0, 0, z0 + 0.004), "BlackPlastic", bevel=0.002)
    # The back is a sheet of paper with nothing on it, faded where the lamp is.
    b.box((tw - 0.004, 0.002, th - 0.010), (0, td / 2 - 0.001, z0 + th / 2), "TankBack", bevel=0.0)
    water = m.part("Water", weighted=False)
    water.box((tw - 0.013, td - 0.016, 0.0006), (0, 0, z0 + 0.316), "WaterTop", bevel=0.0)
    # Gravel in a slope, stones, a piece of root.
    rng = random.Random(60)

    def sand(x, y):
        return z0 + 0.034 + 0.020 * (y / td + 0.5) + 0.010 * outside_kit.noise(x * 9, y * 9, 4) + 0.006 * outside_kit.noise(x * 31, y * 31, 5)
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    nx, ny = 36, 18
    grid = [[tmp.verts.new((-tw / 2 + 0.007 + (tw - 0.014) * i / nx, -td / 2 + 0.007 + (td - 0.014) * j / ny,
                            sand(-tw / 2 + tw * i / nx, -td / 2 + td * j / ny))) for i in range(nx + 1)] for j in range(ny + 1)]
    for j in range(ny):
        for i in range(nx):
            tmp.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    front = [tmp.verts.new((v.co.x, v.co.y, z0 + 0.010)) for v in grid[0]]
    for i in range(nx):
        tmp.faces.new((front[i], front[i + 1], grid[0][i + 1], grid[0][i]))
    b._merge(tmp, "Gravel", (0, 0, 0), (0, 0, 0))
    for _ in range(330):
        x, y = rng.uniform(-tw / 2 + 0.012, tw / 2 - 0.012), -td / 2 + 0.010 + (td - 0.03) * rng.random() ** 1.6
        r = rng.uniform(0.0018, 0.0042)
        b.lathe([(0, -r * 0.6), (r, 0), (0, r * 0.7)], ("GravelLight", "Gravel", "GravelDark")[rng.randrange(3)], loc=(x, y, sand(x, y) + r * 0.2), rot=(rng.uniform(-30, 30), 0, rng.uniform(0, 90)), segs=5)
    for x, y, s, mat in ((-0.155, 0.020, (0.090, 0.060, 0.048), "StoneGrey"), (-0.085, 0.055, (0.060, 0.050, 0.080), "StoneGrey"), (0.215, -0.040, (0.055, 0.040, 0.026), "StoneWarm")):
        rounded(b, s, (x, y, sand(x, y) + s[2] * 0.30), mat, rot=(9, -12, 40 * x * 9), r=min(s) * 0.42, steps=2, cells=2)
    b.tube([(-0.02, 0.05, sand(0, 0.05)), (0.05, 0.035, z0 + 0.10), (0.105, 0.05, z0 + 0.135), (0.150, 0.02, z0 + 0.205)], 0.011, "RootBrown", segs=7, step=0.02)
    b.tube([(0.07, 0.038, z0 + 0.115), (0.095, 0.0, z0 + 0.150), (0.090, -0.03, z0 + 0.185)], 0.006, "RootBrown", segs=6, step=0.02)
    # Plants: long grass at the back that bends along the surface, a broad one by the stones.
    for i in range(34):
        x = (-0.27 + 0.20 * rng.random()) if i < 22 else (0.13 + 0.15 * rng.random())
        y = rng.uniform(0.03, 0.115)
        high = rng.uniform(0.16, 0.36)
        sway = rng.uniform(-0.05, 0.05)
        pts, widths = [], []
        for k in range(9):
            t = k / 8
            z = min(sand(x, y) + high * t, z0 + 0.310)
            over = max(0.0, sand(x, y) + high * t - z0 - 0.310)
            pts.append((x + sway * t * t + over * (1.0 if sway > 0 else -1.0), y - 0.02 * math.sin(t * 3 + i), z))
            widths.append(0.0075 * (1 - t ** 4) + 0.0012)
        ribbon(b, pts, widths, "WaterGrass" if i % 4 else "WaterGrassDark", (math.cos(i), math.sin(i), 0))
    for i in range(13):
        a = i * 2.39
        o = Vector((math.cos(a), 0.6 * math.sin(a), 0))
        root = Vector((-0.115, -0.010, sand(-0.115, -0.01)))
        long = 0.075 + 0.045 * rng.random()
        ribbon(b, [tuple(root + o * long * r + Vector((0, 0, long * z))) for r, z in ((0, 0), (0.25, 0.55), (0.55, 0.95), (0.85, 1.05), (1.05, 0.92))], (0.003, 0.004, 0.022, 0.026, 0.004), "WaterGrassDark" if i % 3 else "WaterGrass", (-o.y, o.x, 0.2))
    # Filter, heater, thermometer.
    b.box((0.052, 0.046, 0.150), (0.262, 0.105, z0 + 0.225), "BlackPlastic", bevel=0.005, segs=2)
    for i in range(7):
        b.box((0.040, 0.0004, 0.003), (0.262, 0.0815, z0 + 0.170 + i * 0.008), "PrintLight", bevel=0.0)
    b.cyl(0.0085, 0.175, (0.205, 0.118, z0 + 0.105), "ClearPlastic", segs=12, bevel=0.002)
    b.cyl(0.0050, 0.110, (0.205, 0.118, z0 + 0.110), "ScrewZinc", segs=8)
    b.box((0.014, 0.0006, 0.072), (0.262, -td / 2 - 0.0004, z0 + 0.225), "StickerWhite", bevel=0.0)
    b.box((0.0040, 0.0003, 0.041), (0.262, -td / 2 - 0.0010, z0 + 0.214), "PrintRed", bevel=0.0)
    # The hood with the lamp in it. The feeding flap does not close.
    b.box((tw + 0.008, td + 0.008, 0.012), (0, 0, z0 + th - 0.003), "BlackPlastic", bevel=0.002)
    b.box((tw - 0.004, td - 0.004, 0.046), (0, 0, z0 + th + 0.026), "BlackPlastic", bevel=0.007, segs=3)
    b.box((0.150, 0.100, 0.0040), (0.160, -0.080, z0 + th + 0.0520), "BlackPlastic", rot=(3.5, 0, 0), bevel=0.001)
    lamp = m.part("TankLamp", weighted=False)
    lamp.box((tw - 0.08, 0.026, 0.004), (0, -0.045, z0 + th - 0.0125), "TankGlow", bevel=0.0)
    # On top: food, a net, and a note about who does this.
    b.lathe([(0, 0), (0.0275, 0), (0.0275, 0.082), (0, 0.082)], "FoodYellow", loc=(-0.215, 0.050, z0 + th + 0.049), segs=22)
    b.lathe([(0.0278, 0.018), (0.0280, 0.018), (0.0280, 0.060), (0.0278, 0.060)], "PetrolDeep", loc=(-0.215, 0.050, z0 + th + 0.049), segs=22)
    b.lathe([(0, 0.082), (0.0290, 0.082), (0.0290, 0.094), (0, 0.095)], "PrintRed", loc=(-0.215, 0.050, z0 + th + 0.049), segs=22)
    rod(b, [(-0.150, 0.110, z0 + th + 0.052), (0.040, 0.070, z0 + th + 0.053)], 0.0022, "BareZinc", segs=6)
    net = [(0.040 + 0.048 * (1 + math.cos(a)), 0.070 + 0.034 * math.sin(a), z0 + th + 0.053) for a in [math.pi + 2 * math.pi * i / 16 for i in range(17)]]
    b.tube(net, 0.0018, "BareZinc", segs=5, smooth=False)
    ribbon(b, [(0.055, 0.070, z0 + th + 0.0525), (0.088, 0.066, z0 + th + 0.0515), (0.124, 0.070, z0 + th + 0.0525)], (0.045, 0.060, 0.045), "NetGreen", (0, 1, 0))
    b.box((0.135, 0.0003, 0.040), (-0.070, -td / 2 - 0.0040, z0 + th + 0.026), "PaperEdge", rot=(0, -1.4, 0), bevel=0.0)
    m.marker("Label_Food", (-0.070, -td / 2 - 0.0046, z0 + th + 0.026), rot=(0, -1.4, 0))
    # The cords go down behind, together, to a socket that is behind it as well.
    for i, x in enumerate((0.240, 0.256, 0.268)):
        b.tube([(x, td / 2 - 0.02, z0 + th + 0.030), (x, td / 2 + 0.022, z0 + th + 0.015), (x - 0.01, td / 2 + 0.030, z0 + 0.10), (x - 0.02 * i, td / 2 + 0.034, 0.45), (0.215 - 0.03 * i, td / 2 + 0.040, 0.10), (0.05, td / 2 + 0.045, 0.006 + 0.004 * i), (-0.02, td / 2 + 0.046, 0.022)],
               0.0024, "CordWhite" if i else "BlackPlastic", segs=6, step=0.03, lead="FishCord%d" % (i + 1), ends=("the hood", "the strip behind"))
    b.box((0.190, 0.044, 0.036), (-0.105, td / 2 + 0.048, 0.018), "StripWhite", bevel=0.004)
    m.marker("Fish_Low", (-tw / 2 + 0.035, -td / 2 + 0.030, z0 + 0.085))
    m.marker("Fish_High", (tw / 2 - 0.075, td / 2 - 0.070, z0 + 0.290))
    m.marker("Bubbles", (0.236, 0.085, z0 + 0.170))
    save(m, "aquarium")


def fish(name, long, high, thick, back, belly, stripe, tail):
    """Along +Y: the head looks to -Y, which is +Z in the game. Origin in the middle of the fish."""
    m = kit.Model("Fish")
    b = m.root
    shape = ((0.0, 0.10), (0.10, 0.50), (0.26, 0.92), (0.42, 1.0), (0.60, 0.80), (0.78, 0.42), (0.88, 0.26), (0.92, 0.24))
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rings = []
    for t, k in shape:
        y = (t - 0.5) * long
        rings.append([tmp.verts.new((thick / 2 * k ** 0.8 * math.cos(a), y, high / 2 * k * math.sin(a))) for a in [2 * math.pi * i / 10 for i in range(10)]])
    colours = []
    for r0, r1 in zip(rings[:-1], rings[1:]):
        for i in range(10):
            f = tmp.faces.new((r0[i], r0[(i + 1) % 10], r1[(i + 1) % 10], r1[i]))
            colours.append((f, i))
    tmp.faces.new(rings[0])
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    mats = [b._mat_index(n) for n in (back, belly, stripe)]
    mesh = bpy.data.meshes.new("tmp")
    for f in tmp.faces:
        f.smooth = True
        f.material_index = mats[0]
    for f, i in colours:
        f.material_index = mats[2] if i in (0, 4) else (mats[0] if i in (1, 2, 3) else mats[1])
    tmp.to_mesh(mesh)
    tmp.free()
    b.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    y = 0.42 * long
    b.poly([(0, y, 0.10 * high), (0, y, -0.10 * high), (0, y + 0.22 * long, -0.55 * high), (0, y + 0.13 * long, 0.0), (0, y + 0.24 * long, 0.55 * high)], tail)
    b.poly([(0, -0.08 * long, 0.46 * high), (0, 0.16 * long, 0.40 * high), (0, 0.24 * long, 0.74 * high)], tail)
    b.poly([(0, 0.02 * long, -0.46 * high), (0, 0.20 * long, -0.36 * high), (0, 0.26 * long, -0.66 * high)], tail)
    for s in (-1, 1):
        b.cyl(high * 0.085, 0.0004, (s * thick * 0.33, -0.36 * long, high * 0.09), "PortCavity", rot=(0, 90 * s, 0), segs=8)
    save(m, name)


@model
def fish_tetra():
    fish("fish_tetra", 0.030, 0.0095, 0.0055, "FishBlue", "FishSilver", "FishRed", "FishFin")


@model
def fish_gourami():
    fish("fish_gourami", 0.062, 0.030, 0.0105, "FishGold", "FishGoldPale", "FishGold", "FishFin")


@model
def fish_catfish():
    fish("fish_catfish", 0.048, 0.017, 0.015, "FishBrown", "FishGoldPale", "FishBrown", "FishFin")


@model
def coat_hooks():
    m = kit.Model("CoatHooks")
    b = m.root
    b.box((1.000, 0.018, 0.110), (0, -0.009, 0), "BeechWorn", bevel=0.004, segs=2)
    for x in (-0.44, 0.02, 0.45):
        b.cyl(0.0055, 0.0012, (x, -0.0178, 0.034), "PlugBeech", rot=(90, 0, 0), segs=12)
    for i, x in enumerate((-0.405, -0.205, 0.005, 0.200, 0.400)):
        # The third has been straightened by hand after a school satchel.
        lean = 0.0 if i != 2 else 11.0
        b.xform = kit._matrix((x, -0.018, -0.006), (0, lean, 0))
        b.box((0.026, 0.0030, 0.070), (0, -0.0015, 0), "HandleAlu", bevel=0.001)
        rod(b, [(0, -0.002, 0.015), (0, -0.045, 0.030), (0, -0.075, 0.060)], 0.0050, "HandleAlu", bend=0.03, segs=8)
        rod(b, [(0, -0.002, -0.015), (0, -0.036, -0.030), (0, -0.046, -0.002)], 0.0050, "HandleAlu", bend=0.016, segs=8)
        b.lathe([(0, -0.007), (0.0068, 0), (0, 0.007)], "HandleAlu", loc=(0, -0.076, 0.062), segs=10)
        b.xform = HOME
    # One mitten. It has hung here since February.
    b.xform = kit._matrix((0.200, -0.066, -0.075), (4, 7, 24))
    rounded(b, (0.085, 0.030, 0.125), (0, 0, -0.020), "MittenRed", r=0.014, steps=3)
    rounded(b, (0.030, 0.026, 0.062), (0.050, 0, -0.005), "MittenRed", rot=(0, -28, 0), r=0.012, steps=3)
    rounded(b, (0.070, 0.027, 0.050), (0, 0, 0.055), "CrochetCream", r=0.012, steps=3)
    b.box((0.066, 0.0004, 0.006), (0, -0.0152, -0.010), "CrochetCream", bevel=0.0)
    b.box((0.050, 0.0004, 0.004), (0, -0.0152, 0.004), "CrochetCream", bevel=0.0)
    b.xform = HOME
    rod(b, [(0.200, -0.064, 0.020), (0.206, -0.066, -0.010)], 0.0014, "CrochetCream", segs=5)
    # A shoe horn on the last hook, for those who take them off.
    b.tube([(0.400, -0.060, -0.010), (0.402, -0.058, -0.20), (0.400, -0.050, -0.42)], 0.0045, "BeechPale", segs=6, step=0.05)
    rounded(b, (0.036, 0.008, 0.120), (0.400, -0.050, -0.46), "BeechPale", r=0.0038, steps=1)
    save(m, "coat_hooks")


@model
def door_mat():
    m = kit.Model("DoorMat")
    b = m.root
    b.box((0.800, 0.600, 0.004), (0, 0, 0.002), "RubberBlack", bevel=0.0015)
    rng = random.Random(3)
    for i in range(26):
        y = -0.272 + i * 0.0218
        # Flattened where people step.
        b.box((0.752, 0.0135, 0.0065 if 7 < i < 20 else 0.0085), (0, y, 0.0060), "MatRib", rot=(0, 0, rng.uniform(-0.12, 0.12)), bevel=0.0022)
    # The gravel of a whole winter.
    for _ in range(70):
        x, y = rng.gauss(0.05, 0.20), rng.gauss(0.02, 0.16)
        if abs(x) > 0.38 or abs(y) > 0.28:
            continue
        r = rng.uniform(0.0012, 0.0030)
        b.lathe([(0, -r * 0.5), (r, 0), (0, r * 0.8)], "GravelDark", loc=(x, y, 0.0085), rot=(20, 10, 40), segs=5)
    save(m, "door_mat")


@model
def wall_things():
    """What hangs on the walls of the waiting room, in room coordinates."""
    m = kit.Model("WallThings")
    b = m.root

    def frame(xform, w, h, mat, inside, border):
        b.xform = xform
        for s in (-1, 1):
            b.box((0.016, 0.018, h), (s * (w / 2 - 0.008), -0.010, 0), mat, bevel=0.002)
            b.box((w - 0.030, 0.018, 0.016), (0, -0.010, s * (h / 2 - 0.008)), mat, bevel=0.002)
        b.box((w - 0.020, 0.004, h - 0.020), (0, -0.004, 0), "PaperEdge", bevel=0.0)
        b.box((w - 0.020 - border * 2, 0.001, h - 0.020 - border * 2), (0, -0.0065, 0), inside, bevel=0.0)

    def south(x, y, lean=0.0):
        return Matrix.Translation(at(x, y, 3.80)) @ Matrix.Rotation(math.radians(180), 4, "Z") @ Matrix.Rotation(math.radians(lean), 4, "Y")
    line = "PetrolDeep"

    def stroke(points, y=-0.0074, r=0.0006):
        for a, c in zip(points[:-1], points[1:]):
            dx, dz = c[0] - a[0], c[1] - a[1]
            long = math.hypot(dx, dz)
            b.box((long + r, 0.0002, r * 2), ((a[0] + c[0]) / 2, y, (a[1] + c[1]) / 2), line, rot=(0, -math.degrees(math.atan2(dz, dx)), 0), bevel=0.0)
    # Two sheets of the drawings for a wooden boat, framed. Her husband has been building it since 1994.
    frame(south(-1.28, 1.58, 0.7), 0.70, 0.50, "BeechWorn", "DrawingPaper", 0.012)
    sheer = [(-0.26 + 0.52 * t, 0.075 - 0.085 * math.sin(math.pi * (0.10 + 0.80 * t)) + 0.045 * t) for t in [i / 24 for i in range(25)]]
    keel = [(-0.215 + 0.40 * t, -0.098 + 0.012 * t + 0.10 * max(0, t - 0.86) * 4) for t in [i / 16 for i in range(17)]]
    stroke(sheer, r=0.0009)
    stroke(keel, r=0.0009)
    stroke([sheer[0], (-0.245, -0.02), keel[0]], r=0.0009)
    stroke([sheer[-1], (0.248, 0.03), (0.215, -0.045), keel[-1]], r=0.0009)
    for k in range(1, 6):   # the planks
        f = k / 6
        stroke([(s[0] * (1 - 0.10 * f), s[1] * (1 - f) + (-0.095) * f) for s in sheer[1:-1]], r=0.00035)
    for i in range(2, 24, 2):   # the frames
        stroke([sheer[i], (sheer[i][0] * 0.96, -0.090)], r=0.00035)
    stroke([(-0.29, -0.130), (0.29, -0.130)], r=0.00035)
    for i in range(12):
        stroke([(-0.275 + i * 0.05, -0.126), (-0.275 + i * 0.05, -0.134)], r=0.00035)
    b.text("SNIPA  22 FOT", 0.0130, (0.185, -0.0080, 0.190), line, bold=True)
    b.text("Spantruta och linjer    skala 1:10    blad 2 av 7", 0.0072, (0.135, -0.0080, 0.172), line)
    # The next sheet hangs a hand's width away and a little lower: another nail.
    frame(south(-0.26, 1.555, -0.5), 0.50, 0.50, "BeechWorn", "DrawingPaper", 0.012)
    for k in range(7):   # the sections, seen from the end: the bow on one side, the stern on the other
        s = 0.35 + 0.65 * k / 6
        for side, full in ((1, 0.62), (-1, 0.42)):
            stroke([(side * 0.155 * s * (math.sin(math.pi / 2 * t) ** full), -0.115 + (0.205 + 0.03 * (1 - s)) * t ** 1.7) for t in [i / 9 for i in range(10)]], r=0.00045 if k < 6 else 0.0009)
    stroke([(0, -0.140), (0, 0.150)], r=0.00035)
    stroke([(-0.185, 0.0), (0.185, 0.0)], r=0.00035)
    b.text("blad 5 av 7", 0.0072, (0.150, -0.0080, 0.190), line)
    b.text("AKTER", 0.0066, (-0.120, -0.0080, -0.155), line)
    b.text("F\u00d6R", 0.0066, (0.120, -0.0080, -0.155), line)

    # By the desk, on the west wall: what it costs, typed and put in plastic.
    b.xform = Matrix.Translation(at(-2.30, 1.52, 1.98)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    b.box((0.222, 0.0016, 0.312), (0, -0.0010, 0), "ClearPlastic", bevel=0.0004)
    b.box((0.210, 0.0006, 0.297), (0, -0.0021, 0), "CopyPaper", bevel=0.0)
    m.marker("Label_Fees", (0, -0.0030, 0.128), xform=b.xform)
    for x, z in ((-0.100, 0.146), (0.101, 0.146)):
        b.lathe([(0, 0.006), (0.0045, 0.005), (0.0050, 0.002), (0.0030, 0)], "PrintRed" if x > 0 else "ConnBlue", loc=(x, -0.0022, z), rot=(90, 0, 0), segs=10)
    # Inside the entrance: turn off your phone. It was printed when that was a new thing to ask.
    b.xform = Matrix.Translation(at(2.30, 1.50, 3.36)) @ Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Rotation(math.radians(-1.0), 4, "Y")
    b.box((0.210, 0.0006, 0.148), (0, -0.0008, 0), "CopyPaper", bevel=0.0)
    for x in (-0.09, 0.09):
        b.box((0.028, 0.0002, 0.014), (x, -0.0014, 0.070), "TapeOld", rot=(0, 30 * x * 9, 0), bevel=0.0)
    m.marker("Label_Cancel", (0, -0.0016, 0.036), xform=b.xform)
    b.xform = HOME

    # On the window sill: a pelargonium that wants more light than it gets, and a wooden bird.
    sx, sz, sy = -2.43, 3.22, 0.917
    p = at(sx, sy, sz)
    b.lathe([(0, 0), (0.060, 0), (0.070, 0.012), (0, 0.010)], "MugStone", loc=p, segs=24)
    b.lathe([(0, 0.008), (0.042, 0.008), (0.058, 0.090), (0.062, 0.090), (0.062, 0.104), (0.055, 0.104), (0.053, 0.092), (0, 0.092)], "PotTerra", loc=p, segs=24)
    rng = random.Random(17)
    for i in range(7):
        a = i * 2.2
        top = Vector((0.050 * math.cos(a), 0.070 * math.sin(a), 0.170 + 0.012 * (i % 4) * 3))
        b.tube([(p[0], p[1], p[2] + 0.09), (p[0] + top.x * 0.5, p[1] + top.y * 0.6, p[2] + 0.14), (p[0] + top.x, p[1] + top.y, p[2] + top.z)], 0.0032, "LeafDry" if i % 3 == 0 else "LeafPale", segs=6, step=0.02)
        for k in range(5):
            q = top + Vector((rng.uniform(-0.045, 0.045), rng.uniform(-0.05, 0.05), rng.uniform(-0.055, 0.025)))
            r = rng.uniform(0.016, 0.030)
            b.lathe([(0, -0.004), (r * 0.5, -0.0015), (r, 0.003)], "LeafGreen" if k % 2 else "LeafDark", loc=(p[0] + q.x, p[1] + q.y, p[2] + q.z), rot=(rng.uniform(-45, 45), rng.uniform(-45, 45), 0), segs=9)
        if i in (1, 4):
            for k in range(16):
                q = top + Vector((rng.gauss(0, 0.012), rng.gauss(0, 0.012), 0.045 + rng.gauss(0, 0.009)))
                b.lathe([(0, 0), (0.0075, 0.003)], "PetalRed", loc=(p[0] + q.x, p[1] + q.y, p[2] + q.z), rot=(rng.uniform(-60, 60), rng.uniform(-60, 60), 0), segs=6)
    q = at(-2.40, 0.917, 2.44)
    b.xform = Matrix.Translation(q) @ Matrix.Rotation(math.radians(125), 4, "Z")
    b.lathe([(0, 0), (0.022, 0), (0.020, 0.010), (0.004, 0.012), (0.003, 0.050), (0, 0.050)], "BeechPale", segs=14)
    rounded(b, (0.034, 0.090, 0.036), (0, 0, 0.066), "BirdGrey", rot=(-14, 0, 0), r=0.016, steps=3)
    rounded(b, (0.026, 0.032, 0.026), (0, -0.044, 0.088), "BirdGrey", r=0.012, steps=3)
    b.lathe([(0.004, 0), (0, 0.022)], "PrintDark", loc=(0, -0.058, 0.087), rot=(95, 0, 0), segs=8)
    b.box((0.018, 0.046, 0.004), (0, 0.060, 0.056), "PrintDark", rot=(-20, 0, 0), bevel=0.001)
    b.xform = HOME
    save(m, "wall_things")


@model
def clinic_life():
    """What came in with the people and stayed, in room coordinates."""
    m = kit.Model("ClinicLife")
    b = m.root
    # A year on one sheet, by the filing cabinet: every day a box, crossed out as far as somebody cared.
    b.xform = Matrix.Translation(at(-2.30, 1.62, 0.98)) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(0.6), 4, "Y")
    b.box((0.500, 0.0010, 0.350), (0, -0.0010, 0), "CopyPaper", bevel=0.0)
    b.text("2008", 0.030, (-0.236, -0.0018, 0.146), "PetrolDeep", align="LEFT", bold=True)
    kit.TEXT_STEPS = 2
    b.text("V\u00c5R KALENDER", 0.0085, (0.236, -0.0018, 0.150), "PrintDark", align="RIGHT")
    rng = random.Random(2008)
    days = (31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
    names = ("jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec")
    week = 1    # the first of January 2008 was a Tuesday
    for month, count in enumerate(days):
        x = -0.2350 + month * 0.0398
        b.text(names[month], 0.0082, (x + 0.018, -0.0018, 0.1290), "PrintDark", bold=True)
        for day in range(count):
            z = 0.1185 - day * 0.0090
            sunday = week == 6
            b.box((0.0376, 0.0002, 0.0083), (x + 0.018, -0.0017, z), "PaperShade" if not sunday else "CarbonPink", bevel=0.0)
            if month < 2 or (month == 2 and day < 9):
                b.box((0.0150, 0.0001, 0.0009), (x + 0.018 + rng.uniform(-0.005, 0.005), -0.0020, z), "PenBlue", rot=(0, rng.uniform(-24, 8), 0), bevel=0.0)
            elif week < 5 and rng.random() < 0.10:
                b.box((rng.uniform(0.010, 0.030), 0.0001, 0.0014), (x + 0.017, -0.0020, z), "PenBlue" if rng.random() < 0.7 else "PrintRed", rot=(0, rng.uniform(-3, 3), 0), bevel=0.0)
            week = (week + 1) % 7
    # Three weeks in July: a line down them, and nothing else is written there.
    b.box((0.0016, 0.0001, 0.182), (-0.2350 + 6 * 0.0398 + 0.034, -0.0020, 0.030), "PenBlue", rot=(0, 0.6, 0), bevel=0.0)
    kit.TEXT_STEPS = 3
    for x, z, turn in ((-0.232, 0.168, 40), (0.233, 0.167, -47), (0.236, -0.166, 38)):
        b.box((0.040, 0.0002, 0.0150), (x, -0.0022, z), "TapeOld", rot=(0, turn, 0), bevel=0.0)

    # Under the hooks: what is left of the children's corner that socket 5 was meant for.
    b.xform = Matrix.Translation(at(2.105, 0, 2.52)) @ Matrix.Rotation(math.radians(-90 + 5), 4, "Z")
    for s in (-1, 1):
        b.box((0.440, 0.012, 0.190), (0, s * 0.144, 0.105), "BeechWorn", bevel=0.003)
        b.box((0.012, 0.276, 0.190), (s * 0.214, 0, 0.105), "BeechWorn", bevel=0.003)
        b.box((0.090, 0.0010, 0.026), (0, s * 0.1505, 0.160), "PortCavity", bevel=0.0)
    b.box((0.420, 0.276, 0.010), (0, 0, 0.020), "BeechWorn", bevel=0.001)
    rng = random.Random(5)
    paints = ("CrateRed", "WarnYellow", "SugarBlue", "BeechPale", "BottleGreen", "BeechPale")
    for i in range(30):
        s = rng.choice((0.036, 0.036, 0.044))
        long = rng.choice((1.0, 1.0, 2.0))
        b.box((s * long, s, s), (rng.uniform(-0.165, 0.165), rng.uniform(-0.105, 0.105), 0.045 + 0.105 * (i / 30.0) + rng.uniform(0, 0.012)), paints[i % 6],
              rot=(rng.uniform(-35, 35), rng.uniform(-35, 35), rng.uniform(0, 180)), bevel=0.003, segs=2)
    # A digger that lost its bucket, and two bricks that did not go back.
    b.xform = b.xform @ kit._matrix((-0.040, -0.030, 0.190), (0, -9, 24))
    b.box((0.110, 0.066, 0.022), (0, 0, 0.018), "PhoneDark", bevel=0.009, segs=3)
    b.box((0.085, 0.058, 0.030), (0.004, 0, 0.046), "WarnYellow", bevel=0.005, segs=2)
    b.box((0.034, 0.030, 0.036), (0.016, 0.013, 0.078), "WarnYellow", bevel=0.004, segs=2)
    b.box((0.036, 0.022, 0.020), (0.017, 0.013, 0.082), "PortCavity", bevel=0.002)
    b.box((0.078, 0.012, 0.012), (-0.060, -0.012, 0.082), "WarnYellow", rot=(0, 28, 0), bevel=0.002)
    b.box((0.060, 0.010, 0.010), (-0.112, -0.012, 0.076), "WarnYellow", rot=(0, -48, 0), bevel=0.002)
    b.xform = HOME
    for x, z, turn, mat in ((1.905, 2.34, 31, "CrateRed"), (1.850, 2.61, 12, "BeechPale")):
        b.xform = Matrix.Translation(at(x, 0, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        b.box((0.044, 0.044, 0.044), (0, 0, 0.022), mat, bevel=0.003, segs=2)
    b.xform = HOME

    # A black umbrella in the corner by the door, forgotten since the autumn. It is rolled, not buttoned.
    foot, top = Vector(at(2.175, 0.012, 3.640)), Vector(at(2.262, 0.860, 3.752))
    way = (top - foot).normalized()
    rod(b, [tuple(foot), tuple(top)], 0.0050, "BareZinc", segs=8)
    turn = way.to_track_quat("Z", "Y").to_euler()
    turn = tuple(math.degrees(v) for v in turn)
    b.lathe([(0.006, 0.05), (0.013, 0.07), (0.030, 0.30), (0.036, 0.50), (0.022, 0.62), (0.008, 0.66)], "UmbrellaBlack", loc=tuple(foot), rot=turn, segs=9)
    side = way.cross(Vector((0, 0, 1))).normalized()
    hook = [tuple(top - way * 0.10), tuple(top), tuple(top + way * 0.045 + side * 0.006)] + [tuple(top + way * (0.045 + 0.024 * math.sin(a)) + side * (0.030 - 0.024 * math.cos(a))) for a in [math.pi * k / 7 for k in range(1, 8)]]
    b.tube(hook, 0.0085, "BeechWorn", segs=8, step=0.01)

    # The passage: a fire extinguisher where the rules say, with its tag, and a certificate opposite.
    b.xform = Matrix.Translation(at(2.0, 0.62, -0.42)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    b.lathe([(0, 0), (0.066, 0), (0.075, 0.012), (0.075, 0.330), (0.062, 0.375), (0.022, 0.402), (0.022, 0.418), (0, 0.418)], "ExtinguisherRed", loc=(0, -0.090, 0.0), segs=36)
    b.paper(0.095, 0.150, (0, -0.1656, 0.190), "StickerWhite", bend=0.0756)
    b.text("PULVER", 0.0170, (0, -0.1660, 0.238), "PrintRed", bold=True, bend=0.0760)
    b.text("6 kg", 0.0150, (0, -0.1660, 0.215), "PrintDark", bold=True, bend=0.0760)
    for i in range(3):
        a = (-0.030 + 0.030 * i) / 0.0760
        b.paper(0.024, 0.026, (0.0760 * math.sin(a), -0.0900 - 0.0760 * math.cos(a), 0.178), "PrintDark", rot=(0, 0, math.degrees(a)), bend=0.0760)
        b.paper(0.066 - 0.012 * i, 0.0022, (0, -0.1660, 0.152 - 0.007 * i), "PrintDark", bend=0.0760)
    b.box((0.034, 0.080, 0.012), (0, -0.108, 0.438), "BlackPlastic", rot=(7, 0, 0), bevel=0.003)
    b.box((0.030, 0.090, 0.010), (0, -0.112, 0.462), "BlackPlastic", rot=(16, 0, 0), bevel=0.003)
    b.cyl(0.015, 0.012, (0.024, -0.088, 0.420), "StickerWhite", rot=(0, 90, 0), segs=16)
    b.tube([(-0.020, -0.090, 0.425), (-0.070, -0.095, 0.410), (-0.092, -0.100, 0.310), (-0.086, -0.105, 0.130), (-0.082, -0.108, 0.100)], 0.0085, "BlackPlastic", segs=9, step=0.02)
    b.lathe([(0.0075, 0), (0.013, 0.05), (0.0115, 0.052)], "BlackPlastic", loc=(-0.083, -0.108, 0.102), rot=(180, 0, 0), segs=12)
    b.box((0.040, 0.016, 0.200), (0, -0.008, 0.300), "BareZinc", bevel=0.002)
    b.box((0.042, 0.0006, 0.070), (0.046, -0.112, 0.385), "CarbonYellow", rot=(4, 12, 0), bevel=0.0)
    for i in range(4):
        b.box((0.030, 0.0002, 0.0014), (0.044, -0.1126, 0.398 - 0.012 * i), "PrintDark", rot=(4, 12, 0), bevel=0.0)
    b.xform = Matrix.Translation(at(2.0, 1.56, -1.42)) @ Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Rotation(math.radians(-1.1), 4, "Y")
    for s in (-1, 1):
        b.box((0.012, 0.016, 0.330), (s * 0.114, -0.009, 0), "SignBrown", bevel=0.002)
        b.box((0.216, 0.016, 0.012), (0, -0.009, s * 0.159), "SignBrown", bevel=0.002)
    b.box((0.220, 0.003, 0.310), (0, -0.004, 0), "PaperOld", bevel=0.0)
    b.text("LEGITIMATION", 0.0150, (0, -0.0060, 0.098), "PrintDark", bold=True)
    b.text("som tandl\u00e4kare", 0.0100, (0, -0.0060, 0.078), "PrintDark")
    for i, wide in enumerate((0.150, 0.158, 0.149, 0.155, 0.090)):
        b.box((wide, 0.0002, 0.0016), ((wide - 0.158) / 2, -0.0060, 0.040 - 0.014 * i), "PrintDark", bevel=0.0)
    b.text("1983", 0.0085, (-0.062, -0.0060, -0.052), "PrintDark")
    b.lathe([(0.0150, 0), (0.0168, 0), (0.0168, 0.0002), (0.0150, 0.0002)], "StampRust", loc=(0.052, -0.0058, -0.092), rot=(90, 0, 0), segs=26)
    b.lathe([(0.0090, 0), (0.0098, 0), (0.0098, 0.0002), (0.0090, 0.0002)], "StampRust", loc=(0.052, -0.0058, -0.092), rot=(90, 0, 0), segs=22)
    # A name written fast: a tall first letter, a few low ones, and a line where the rest should be.
    name = [(-0.078, -0.104), (-0.070, -0.076), (-0.064, -0.082), (-0.067, -0.103), (-0.058, -0.093), (-0.055, -0.100),
        (-0.049, -0.094), (-0.045, -0.101), (-0.036, -0.079), (-0.039, -0.101), (-0.028, -0.096), (-0.016, -0.099), (0.012, -0.095)]
    b.tube([(x, -0.0062, z) for x, z in name], 0.0005, "PenBlue", segs=4)
    b.xform = HOME
    # The wedge that holds the treatment room's door, kicked aside.
    b.xform = Matrix.Translation(at(0.62, 0, -2.06)) @ Matrix.Rotation(math.radians(38), 4, "Z")
    b.box((0.110, 0.040, 0.004), (0, 0, 0.002), "RubberBlack", bevel=0.001)
    b.box((0.108, 0.038, 0.010), (0, 0, 0.0125), "RubberBlack", rot=(0, 11, 0), bevel=0.002)
    b.xform = HOME
    save(m, "clinic_life")


# ------------------------------------------------------------ passage and cupboard
@model
def shoe_covers():
    m = kit.Model("ShoeCovers")
    b = m.root
    w, d, h = 0.340, 0.240, 0.300
    # A carton with its flaps cut off, on a stool that is too low for anything else.
    for x in (-0.120, 0.120):
        for y in (-0.080, 0.080):
            b.cyl(0.013, 0.105, (x, y, 0), "BeechWorn", rot=(4 if y > 0 else -4, 4 if x < 0 else -4, 0), segs=10)
    b.box((0.330, 0.240, 0.018), (0, 0, 0.112), "BeechWorn", bevel=0.005, segs=2)
    z0 = 0.121
    for s in (-1, 1):
        b.box((w - 0.03, 0.004, h - 0.121), (0, s * (d / 2 - 0.016), z0 + (h - 0.121) / 2), "Cardboard", bevel=0.0005)
        b.box((0.004, d - 0.032, h - 0.121), (s * (w / 2 - 0.016), 0, z0 + (h - 0.121) / 2), "Cardboard", bevel=0.0005)
    b.text("SKOSKYDD", 0.040, (0, -d / 2 + 0.0134, z0 + 0.105), "PrintDark", bold=True)
    b.text("100 st", 0.018, (0.09, -d / 2 + 0.0134, z0 + 0.060), "PrintDark")
    rng = random.Random(5)
    for i in range(17):
        x, y = rng.uniform(-0.105, 0.105), rng.uniform(-0.060, 0.060)
        rounded(b, (rng.uniform(0.09, 0.15), rng.uniform(0.05, 0.08), rng.uniform(0.018, 0.034)), (x, y, z0 + 0.120 + rng.uniform(0, 0.060)), "CoverBlue", rot=(rng.uniform(-25, 25), rng.uniform(-25, 25), rng.uniform(0, 180)), r=0.012, steps=2, cells=3)
    # Two that somebody took off, on the floor beside.
    rounded(b, (0.170, 0.085, 0.022), (0.235, -0.020, 0.012), "CoverBlue", rot=(0, 0, 32), r=0.010, steps=2, sag=0.008)
    rounded(b, (0.150, 0.080, 0.018), (0.300, -0.085, 0.010), "CoverBlue", rot=(0, 0, -21), r=0.009, steps=2, sag=0.006)
    save(m, "shoe_covers")


@model
def cupboard_shelf():
    m = kit.Model("CupboardShelf")
    b = m.root
    # Shelf board from a wardrobe, cut by eye: it stands 5 mm short on the right.
    b.box((1.090, 0.360, 0.019), (-0.003, -0.180, -0.0095), "ShelfOld", bevel=0.001)
    b.box((1.090, 0.0008, 0.0185), (-0.003, -0.3604, -0.0095), "Chipboard", bevel=0.0)
    for x, turn in ((-0.40, 0), (0.05, 1.2), (0.42, -0.8)):
        b.xform = kit._matrix((x, 0, 0), (0, turn, 0))
        b.box((0.025, 0.0030, 0.200), (0, -0.0015, -0.119), "DoorZinc", bevel=0.0008)
        b.box((0.025, 0.250, 0.0030), (0, -0.125, -0.0205), "DoorZinc", bevel=0.0008)
        rod(b, [(0, -0.008, -0.190), (0, -0.200, -0.024)], 0.0050, "DoorZinc", segs=8)
        for z in (-0.060, -0.180):
            screw(b, 0, -0.0030, z, 40 * x * 9, 0.0042)
        b.xform = HOME
    # Two holes for the leads, drilled from above with the splinters left under.
    kit.drilled(m, b, (-0.500, -0.058, -0.0095), "z", 0.0085, 0.0095)
    kit.drilled(m, b, (0.509, -0.059, -0.0095), "z", 0.0085, 0.0095)
    # What has been spilt and never wiped, and a ring from a tin.
    b.lathe([(0.0480, 0), (0.0510, 0), (0.0510, 0.0002), (0.0480, 0.0002), (0.0480, 0)], "RustRing", loc=(0.075, -0.295, 0), segs=32)
    save(m, "cupboard_shelf")


@model
def mop_bucket():
    m = kit.Model("MopBucket")
    b = m.root
    b.lathe([(0, 0.004), (0.105, 0.004), (0.110, 0.0), (0.114, 0.004), (0.145, 0.255), (0.152, 0.258), (0.152, 0.268), (0.143, 0.268), (0.140, 0.255), (0.108, 0.010), (0, 0.010)], "BucketRed", segs=32)
    b.lathe([(0, 0.070), (0.115, 0.070)], "DirtyWater", segs=28, side="up")
    # The handle hangs down over the front.
    hoop = [(0.148 * math.cos(a), -0.150 * abs(math.sin(a)) - 0.004, 0.245 - 0.095 * abs(math.sin(a)) ** 0.8) for a in [math.pi * i / 14 for i in range(15)]]
    b.tube(hoop, 0.0024, "BareZinc", segs=6, smooth=False)
    b.cyl(0.0085, 0.080, (-0.040, -0.154, 0.150), "BlackPlastic", rot=(0, 90, 0), segs=10, bevel=0.002)
    # A mop in it, its stick against the corner. The wood is grey where it is held.
    foot, top = Vector((0.02, 0.0, 0.090)), Vector((-0.150, 0.215, 1.300))
    rod(b, [tuple(foot), tuple(top)], 0.0115, "BeechWorn", segs=12)
    g0, g1 = foot.lerp(top, 0.66), foot.lerp(top, 0.90)
    rod(b, [tuple(g0), tuple(g1)], 0.0118, "PineOld", segs=12)
    b.lathe([(0, 0.0), (0.0135, 0.0), (0.0135, 0.018), (0, 0.020)], "BlackPlastic", loc=tuple(top - (top - foot).normalized() * 0.012), rot=(-10, -8, 0), segs=12)
    b.box((0.062, 0.040, 0.045), (0.022, -0.002, 0.108), "SocketDark", bevel=0.008, segs=2)
    rng = random.Random(9)
    for i in range(56):
        a = 2 * math.pi * i / 56 + rng.uniform(-0.1, 0.1)
        r = rng.uniform(0.060, 0.094)
        b.tube([(0.022 + 0.02 * math.cos(a), 0.016 * math.sin(a), 0.112), (0.022 + r * 0.7 * math.cos(a), r * 0.7 * math.sin(a), 0.108 + rng.uniform(-0.01, 0.02)), (0.012 + r * math.cos(a), r * math.sin(a), 0.066)],
               0.0038, "MopGrey" if i % 4 else "MopLight", segs=5, step=0.03)
    # A floor cloth over the rim, dried stiff.
    ribbon(b, [(0.120, -0.115, 0.120), (0.112, -0.108, 0.200), (0.103, -0.099, 0.268), (0.090, -0.086, 0.272), (0.082, -0.078, 0.190)], (0.130, 0.150, 0.145, 0.140, 0.120), "ClothBlueRag", (0.7, 0.7, 0.05))
    save(m, "mop_bucket")


@model
def vacuum_cleaner():
    m = kit.Model("VacuumCleaner")
    b = m.root
    body = "VacGreen"
    rounded(b, (0.270, 0.400, 0.175), (0, 0.010, 0.125), body, r=0.075, steps=4, crown=0.012)
    rounded(b, (0.285, 0.415, 0.040), (0, 0.010, 0.085), "BlackPlastic", r=0.018, steps=2)
    for x in (-0.142, 0.142):
        b.cyl(0.078, 0.030, (x - 0.015, 0.130, 0.078), "BlackPlastic", rot=(0, 90, 0), segs=26, bevel=0.006)
        b.cyl(0.040, 0.034, (x - 0.017, 0.130, 0.078), body, rot=(0, 90, 0), segs=20, bevel=0.004)
    b.cyl(0.028, 0.036, (-0.018, -0.140, 0.028), "BlackPlastic", rot=(0, 90, 0), segs=16, bevel=0.004)
    b.cyl(0.034, 0.030, (0, -0.196, 0.140), "BlackPlastic", rot=(75, 0, 0), segs=20, bevel=0.003)
    rounded(b, (0.030, 0.150, 0.026), (0, 0.030, 0.236), "BlackPlastic", r=0.011, steps=2)
    b.cyl(0.021, 0.006, (0.066, 0.115, 0.214), "BlackPlastic", segs=18, bevel=0.002)
    b.text("VRÅL", 0.030, (0, -0.108, 0.2075), "PrintLight", rot=(-72, 0, 0), bold=True)
    b.text("1200 W", 0.012, (0, -0.133, 0.1950), "PrintLight", rot=(-62, 0, 0))
    # The hose: ribbed, round the body once, with the tube stood up against the wall.
    path = kit.Part(m, "path")
    path.bm.free()
    pts = [Vector(p) for p in ((0, -0.225, 0.150), (0.02, -0.300, 0.150), (0.140, -0.300, 0.060), (0.230, -0.160, 0.030), (0.250, 0.060, 0.030), (0.215, 0.230, 0.060), (0.130, 0.275, 0.200), (0.095, 0.262, 0.420))]
    line = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        n = max(2, int((p2 - p1).length / 0.0060))
        for k in range(n):
            t = k / n
            line.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    b.tube([tuple(p) for p in line], 0.0165, "PhoneDark", segs=10, smooth=False)
    for p, q in zip(line[::2], line[1::2]):
        d = (q - p).normalized().to_track_quat("Z", "Y").to_euler()
        b.lathe([(0.0160, -0.0012), (0.0196, 0), (0.0160, 0.0012)], "PhoneDark", loc=tuple(p), rot=tuple(math.degrees(a) for a in d), segs=10)
    rod(b, [(0.095, 0.262, 0.40), (0.080, 0.255, 0.54), (0.070, 0.262, 0.74)], 0.0165, "BareZinc", bend=0.1, segs=14)
    rounded(b, (0.270, 0.080, 0.036), (0.070, 0.245, 0.760), "BlackPlastic", rot=(18, 0, 6), r=0.012, steps=2)
    save(m, "vacuum_cleaner")


@model
def cupboard_things():
    """Everything else that ended up in there. Origin at the floor, at the middle of the back wall."""
    m = kit.Model("CupboardThings")
    b = m.root
    s = 1.350
    # The left wall, from the front: a coil of cable that was over in 1998, on a nail.
    b.xform = Matrix.Translation((-0.55, -0.330, 1.86)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    # The nail and the tape hold the coil and touch it: parts of their own, by names that tests/cable_follow.gd knows.
    nail = m.part("CoilNail")
    nail.xform = b.xform
    nail.cyl(0.0022, 0.070, (0, 0.002, 0.006), "BareZinc", rot=(82, 0, 0), segs=6)
    coil = []
    for i in range(150):
        a = i / 149 * 2 * math.pi * 6.4
        r = 0.105 + 0.007 * math.sin(i * 0.31)
        coil.append((r * 0.92 * math.sin(a), -0.012 - 0.0052 * (i / 23.4) - 0.003 * math.sin(a * 2), -0.108 + r * 1.05 * math.cos(a)))
    coil += [(0.05, -0.052, -0.26), (0.075, -0.050, -0.335)]
    b.tube(coil, 0.0027, "CableOldGrey", segs=6, smooth=False, lead="OldCoil", ends=("the coil on its nail", "it hangs from the coil"))
    tape = m.part("TapeCoil")
    tape.xform = b.xform
    tape.box((0.022, 0.050, 0.006), (0.0, -0.028, -0.214), "TapeOld", bevel=0.001)
    b.xform = HOME
    # A dusty upper shelf with what the clinic thinks it might need.
    z = 2.020
    b.box((1.080, 0.240, 0.018), (0, -0.120, z - 0.009), "ShelfOld", bevel=0.001)
    for x in (-0.38, 0.36):
        b.box((0.022, 0.200, 0.0030), (x, -0.100, z - 0.0195), "DoorZinc", bevel=0.0005)
        b.box((0.022, 0.0030, 0.150), (x, -0.0015, z - 0.095), "DoorZinc", bevel=0.0005)
    b.xform = kit._matrix((-0.355, -0.115, z), (0, 0, 6))
    b.box((0.290, 0.190, 0.170), (0, 0, 0.085), "CardboardDamp", bevel=0.002)
    b.box((0.292, 0.050, 0.0010), (0, 0, 0.1705), "PackingTape", bevel=0.0)
    m.marker("Label_Box", (0, -0.0956, 0.095), xform=b.xform)
    b.xform = kit._matrix((-0.045, -0.120, z), (0, 0, -8))
    for i, (w, d, h, mat) in enumerate(((0.230, 0.150, 0.045, "CardboardDark"), (0.205, 0.140, 0.040, "PaperShade"), (0.160, 0.120, 0.052, "Cardboard"))):
        b.box((w, d, h), (0.006 * i, 0.004 * i, sum((0.045, 0.040, 0.052)[:i]) + h / 2), mat, rot=(0, 0, 5 * i), bevel=0.0012)
    b.xform = HOME
    # Fluorescent tubes in their sleeves, and the old modem nobody dared to throw away.
    for i, (y, zz) in enumerate(((-0.055, 0.017), (-0.090, 0.017), (-0.072, 0.047))):
        b.box((0.330, 0.030, 0.030), (0.330 + 0.010 * i, y - 0.03, z + zz), "PaperShade" if i != 1 else "SugarBlue", rot=(0, 0, 1.5 * i), bevel=0.001)
    b.xform = kit._matrix((0.300, -0.175, z), (0, 0, 12))
    b.box((0.150, 0.110, 0.026), (0, 0, 0.013), "CasePlasticDark", bevel=0.003)
    for i in range(6):
        b.box((0.005, 0.0006, 0.003), (-0.050 + i * 0.013, -0.0553, 0.015), "LedOff", bevel=0.0)
    b.tube([(0.074, 0.010, 0.012), (0.098, -0.005, 0.008), (0.100, -0.055, 0.006), (0.060, -0.094, 0.002), (0.030, -0.100, -0.03), (0.020, -0.098, -0.16)], 0.0022, "BlackPlastic", segs=6, step=0.02, lead="OldModemLead", ends=("the old modem", "it hangs over the edge"))
    b.xform = HOME
    # The floor: bottles, a rag, a pack of paper that got wet, the box the router came in.
    for x, y, r, h, mat, cap in ((-0.190, -0.090, 0.040, 0.245, "BottleGreen", "StickerWhite"), (-0.095, -0.075, 0.036, 0.215, "BottleWhite", "PrintRed"), (-0.010, -0.110, 0.043, 0.270, "BottleWhite", "ConnBlue")):
        b.lathe([(0, 0), (r * 0.92, 0), (r, 0.006), (r, h * 0.68), (r * 0.55, h * 0.84), (r * 0.36, h * 0.88), (r * 0.36, h * 0.92), (0, h * 0.92)], mat, loc=(x, y, 0), segs=20, scale=(1.0, 0.72, 1.0))
        b.lathe([(0, 0), (r * 0.42, 0), (r * 0.40, h * 0.10), (0, h * 0.10)], cap, loc=(x, y, h * 0.90), segs=14)
        b.box((r * 1.35, 0.0006, h * 0.34), (x, y - r * 0.72 - 0.0002, h * 0.36), "PaperEdge", bevel=0.0)
        b.box((r * 1.35, 0.0007, h * 0.08), (x, y - r * 0.72 - 0.0004, h * 0.46), cap if cap != "StickerWhite" else "BottleGreen", bevel=0.0)
    b.xform = kit._matrix((0.400, -0.130, 0), (0, 0, -7))
    b.box((0.270, 0.200, 0.320), (0, 0, 0.160), "CardboardDamp", bevel=0.002)
    for i, turn in enumerate((62, 118)):
        b.box((0.268, 0.100, 0.003), (0, (-0.100 if i == 0 else 0.100) + (0.047 if i == 0 else -0.047) * -1 * math.cos(math.radians(turn)) * (1 if i == 0 else 1), 0.320 + 0.047 * math.sin(math.radians(turn))), "CardboardDamp", rot=(turn if i == 0 else turn, 0, 0), bevel=0.0005)
    for i in range(5):
        b.cyl(0.055, 0.100, (-0.070 + 0.115 * (i % 2), -0.045 + 0.088 * (i // 2 % 2), 0.262 + 0.01 * (i % 3)), "PaperGloss", segs=18, bevel=0.004)
    b.xform = HOME
    # Zip ties and a screwdriver on the shelf, from the last one who was in here.
    b.xform = kit._matrix((0.460, -0.150, s), (0, 0, 28))
    b.cyl(0.0105, 0.085, (0, 0.040, 0.0105), "TorchRed", rot=(90, 0, 0), segs=8, bevel=0.003)
    b.cyl(0.0024, 0.095, (0, -0.044, 0.0100), "BareZinc", rot=(90, 0, 0), segs=8)
    b.xform = HOME
    for i in range(4):
        b.box((0.0024, 0.105, 0.0010), (0.020 + 0.006 * i, -0.330 + 0.004 * i, s + 0.0008), "StickerWhite", rot=(0, 0, 50 + 17 * i), bevel=0.0)
    # Bits of cut cable and insulation. Nobody is ever going to pick them up.
    bits = m.part("Spill", weighted=False)
    rng = random.Random(6)
    for i in range(11):
        x, y = rng.uniform(-0.45, 0.46), rng.uniform(-0.345, -0.300)
        bits.cyl(0.0014 if i % 2 else 0.0026, rng.uniform(0.006, 0.020), (x, y, s + 0.0028), ("ConnBlue", "KopparboOrange", "CableOldGrey", "FormGreen")[i % 4], rot=(90, 0, rng.uniform(0, 180)), segs=6)
    # A cobweb of dust along the back corner of the shelf.
    for i in range(20):
        rounded(b, (rng.uniform(0.02, 0.06), 0.014, 0.006), (rng.uniform(-0.50, 0.50), -0.010, s + 0.003), "DustGrey", rot=(0, 0, rng.uniform(-9, 9)), r=0.003, steps=1, cells=2)
    save(m, "cupboard_things")


@model
def cupboard_lamp():
    """A short tube over the door, on the inside. Origin on the wall, middle of the back."""
    m = kit.Model("CupboardLamp")
    b = m.root
    b.box((0.620, 0.042, 0.050), (0, -0.021, 0.0), "FixtureYellowed", bevel=0.004, segs=2)
    for x in (-0.292, 0.292):
        b.box((0.018, 0.034, 0.036), (x, -0.056, -0.004), "StripWhite", bevel=0.003)
    tube = m.part("CupboardTube", weighted=False)
    tube.cyl(0.0130, 0.566, (-0.283, -0.060, -0.006), "CupboardGlow", rot=(0, 90, 0), segs=16)
    for x in (-0.283, 0.263):
        b.cyl(0.0135, 0.020, (x, -0.060, -0.006), "BareZinc", rot=(0, 90, 0), segs=14)
    b.box((0.022, 0.020, 0.020), (0.215, -0.030, -0.031), "StripWhite", bevel=0.003)
    b.tube([(0.215, -0.030, -0.040), (0.216, -0.029, -0.20), (0.214, -0.030, -0.34)], 0.0010, "CrochetCream", segs=5, step=0.03)
    b.lathe([(0, 0), (0.006, 0.003), (0.004, 0.020), (0, 0.022)], "StripWhite", loc=(0.214, -0.030, -0.362), segs=10)
    save(m, "cupboard_lamp")


@model
def ceiling_lamp_old():
    m = kit.Model("CeilingLampOld")
    b = m.root
    b.lathe([(0, 0), (0.150, 0), (0.158, -0.006), (0.158, -0.026), (0.150, -0.030)], "FixtureYellowed", segs=44)
    glass = m.part("LampGlass")
    glass.lathe([(0.156, -0.022), (0.176, -0.034), (0.182, -0.058), (0.172, -0.086), (0.140, -0.108), (0.085, -0.120), (0, -0.124)], "OpalWarm", segs=44)
    for i in range(3):
        a = 2.09 * i + 0.4
        b.cyl(0.006, 0.010, (0.160 * math.cos(a), 0.160 * math.sin(a), -0.024), "BareZinc", segs=8, rot=(0, 90, math.degrees(a)))
    # The flies of several summers.
    rng = random.Random(14)
    for i in range(6):
        r, a = 0.075 * rng.random() ** 0.5, rng.uniform(0, 6.28)
        b.box((0.006, 0.003, 0.0006), (r * math.cos(a), r * math.sin(a), -0.1238 + 0.10 * r * r), "FlySpeck", rot=(0, 0, rng.uniform(0, 180)), bevel=0.0)
    save(m, "ceiling_lamp_old")


@model
def ceiling_lamp_new():
    m = kit.Model("CeilingLampNew")
    b = m.root
    # Bought in 2006, square, and smaller than the mark the old one left.
    b.lathe([(0, -0.0006), (0.182, -0.0006)], "CeilingMark", segs=44, side="down")
    b.box((0.300, 0.300, 0.030), (0, 0, -0.015), "FixtureWhite", rot=(0, 0, 3.0), bevel=0.004)
    glass = m.part("LampGlass")
    rounded(glass, (0.322, 0.322, 0.060), (0, 0, -0.056), "OpalCold", rot=(0, 0, 3.0), r=0.022, steps=3)
    save(m, "ceiling_lamp_new")


# ----------------------------------------------------------------- treatment room
@model
def treatment_worktop():
    m = kit.Model("TreatmentWorktop")
    b = m.root
    w, d, top = 3.000, 0.600, 0.900
    front = -d + 0.030
    x0 = -w / 2
    # Units under it. One is open for knees, by the computer.
    units = [(0.000, 0.600, "doors"), (0.600, 0.450, "drawers"), (1.050, 0.450, "drawers2"), (1.500, 0.600, "doors")]
    for start, wide, kind in units:
        cx = x0 + start + wide / 2
        b.box((wide - 0.002, d - 0.060, 0.750), (cx, front / 2 - 0.005, 0.105 + 0.375), "CabinetWhite", bevel=0.001)
        if kind == "doors":
            for s in (-1, 1):
                b.box((wide / 2 - 0.004, 0.018, 0.744), (cx + s * wide / 4, front - 0.004, 0.482), "CabinetWhite", bevel=0.002)
                b.box((0.012, 0.018, 0.110), (cx + s * 0.032, front - 0.024, 0.760), "HandleAlu", bevel=0.004, segs=2)
        else:
            heights = (0.120, 0.120, 0.240, 0.256) if kind == "drawers" else (0.180, 0.180, 0.180, 0.196)
            z = 0.854
            for i, high in enumerate(heights):
                b.box((wide - 0.004, 0.018, high - 0.004), (cx, front - 0.004 - (0.005 if kind == "drawers2" and i == 1 else 0), z - high / 2), "CabinetWhite", bevel=0.002)
                b.box((0.120, 0.018, 0.012), (cx, front - 0.024 - (0.005 if kind == "drawers2" and i == 1 else 0), z - 0.032), "HandleAlu", bevel=0.004, segs=2)
                z -= high
    b.box((2.080, 0.016, 0.100), (x0 + 1.050, front + 0.050, 0.050), "PlinthDark", bevel=0.001)
    b.box((0.022, d - 0.050, 0.868), (w / 2 - 0.012, -(d - 0.050) / 2, 0.434), "CabinetWhite", bevel=0.001)
    b.box((0.860, 0.018, 0.080), (w / 2 - 0.45, -0.040, 0.826), "CabinetWhite", bevel=0.001)
    # The top is one piece with an upstand, so that nothing runs down behind. The sink is set in.
    sx, sw, sd = x0 + 0.780, 0.400, 0.340
    mat = "TopGrey"
    for lo, hi in ((x0, sx - sw / 2), (sx + sw / 2, w / 2)):
        b.box((hi - lo, d, 0.032), ((lo + hi) / 2, -d / 2, top - 0.016), mat, bevel=0.0)
    for lo, hi in ((-d, -0.300 - sd / 2), (-0.300 + sd / 2, 0.0)):
        b.box((sw, hi - lo, 0.032), (sx, (lo + hi) / 2, top - 0.016), mat, bevel=0.0)
    b.box((w, 0.020, 0.036), (0, -d + 0.002, top - 0.018), mat, bevel=0.009, segs=3)
    b.box((w, 0.012, 0.050), (0, -0.006, top + 0.025), mat, bevel=0.003)
    bowl = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    b.box((sw + 0.030, sd + 0.030, 0.0026), (sx, -0.300, top + 0.0006), "SinkSteel", bevel=0.001)
    # The bowl: a dark well drawn over the rim, with its own floor.
    b.box((sw - 0.010, sd - 0.010, 0.0006), (sx, -0.300, top + 0.0021), "SinkShade", bevel=0.0)
    del bowl
    b.xform = kit._matrix((sx, -0.300, top + 0.0024), (90, 0, 0))
    b.xform = HOME
    b.lathe([(0, 0), (0.020, 0), (0.022, 0.0012), (0.030, 0.0012), (0.031, 0)], "SinkSteel", loc=(sx + 0.04, -0.290, top + 0.0024), segs=20)
    # A tap with a long arm, to be used with the elbow.
    b.cyl(0.024, 0.055, (sx, -0.075, top), "Chrome", segs=20, bevel=0.004)
    rod(b, [(sx, -0.075, top + 0.045), (sx, -0.075, top + 0.250), (sx, -0.255, top + 0.250), (sx, -0.262, top + 0.215)], 0.0105, "Chrome", bend=0.060, segs=14)
    rod(b, [(sx, -0.075, top + 0.060), (sx + 0.070, -0.100, top + 0.075), (sx + 0.175, -0.165, top + 0.078)], 0.0070, "Chrome", bend=0.03)
    save(m, "treatment_worktop")


@model
def wall_cabinets():
    m = kit.Model("WallCabinets")
    b = m.root
    w, d, h = 1.800, 0.320, 0.640
    b.box((w - 0.002, d - 0.022, h), (0, -(d - 0.022) / 2, h / 2), "CabinetWhite", bevel=0.001)
    for i in range(4):
        x = -w / 2 + 0.225 + 0.450 * i
        out = 0.0 if i != 2 else 1.4   # one hinge has given
        b.box((0.446, 0.018, h - 0.004), (x, -d + 0.011, h / 2 - (0.003 if i == 2 else 0)), "CabinetWhite", rot=(0, out * 0.3, 0), bevel=0.002)
        b.box((0.012, 0.018, 0.110), (x + (0.190 if i % 2 == 0 else -0.190), -d - 0.009, 0.100), "HandleAlu", bevel=0.004, segs=2)
    # Tape and paper: which cupboard has what. Two hands wrote this.
    for i, x in enumerate((-0.675, -0.225, 0.225, 0.675)):
        b.box((0.105 + 0.012 * (i % 2), 0.0003, 0.019), (x - 0.10 + 0.02 * i, -d + 0.0016, h - 0.045 - 0.004 * i), "PaperEdge", rot=(0, (0.8, -1.2, 0.3, 1.6)[i], 0), bevel=0.0)
        m.marker("Label_%d" % (i + 1), (x - 0.10 + 0.02 * i, -d + 0.0010, h - 0.045 - 0.004 * i), rot=(0, (0.8, -1.2, 0.3, 1.6)[i], 0))
    b.box((w - 0.004, 0.040, 0.022), (0, -d + 0.030, -0.011), "CabinetWhite", bevel=0.002)
    save(m, "wall_cabinets")


@model
def worktop_things():
    """On the worktop. Origin: the middle of its back edge, on the wall, at the height of the top."""
    m = kit.Model("WorktopThings")
    b = m.root
    # Gloves in three sizes, on their sides, the way the hand comes. S is nearly full: nobody has it.
    for i, (size, mat) in enumerate((("S", "GloveBoxA"), ("M", "GloveBoxB"), ("L", "GloveBoxA"))):
        b.xform = kit._matrix((-0.060 + 0.004 * i, -0.110, 0.0415 + 0.083 * i), (0, 0, (2, -3, 1.5)[i]))
        b.box((0.235, 0.120, 0.080), (0, 0, 0), mat, bevel=0.0012)
        b.box((0.120, 0.0010, 0.034), (0.020, -0.0602, 0.002), "PortCavity", bevel=0.0004)
        b.text(size, 0.034, (-0.085, -0.0608, 0.002), "PrintDark", bold=True)
        rounded(b, (0.062, 0.024, 0.024), (0.022 + 0.01 * i, -0.064, 0.000), "GloveWhite", rot=(20, 9 * i - 12, 0), r=0.010, steps=2)
    b.xform = HOME
    # Soap and spirit on the wall over the sink, and folded towels.
    for x, mat in ((-0.860, "StickerWhite"), (-0.745, "CardMint")):
        b.box((0.085, 0.080, 0.165), (x, -0.042, 0.300), "StripWhite", bevel=0.006, segs=2)
        b.box((0.060, 0.0006, 0.070), (x, -0.0823, 0.315), mat, bevel=0.0)
        b.box((0.050, 0.120, 0.010), (x, -0.110, 0.222), "HandleAlu", rot=(-8, 0, 0), bevel=0.004)
    b.text("TV\u00c5L", 0.014, (-0.860, -0.0830, 0.315), "PrintDark", bold=True)
    b.text("SPRIT", 0.014, (-0.745, -0.0830, 0.315), "PrintDark", bold=True)
    b.xform = kit._matrix((-1.085, -0.150, 0), (0, 0, 4))
    for i in range(22):
        b.box((0.225 + 0.002 * math.sin(i * 2), 0.105, 0.0042), (0.0012 * math.sin(i * 3.3), 0.001 * math.cos(i * 2.1), 0.0021 + i * 0.0043), "CopyPaper", bevel=0.0008)
    b.xform = HOME
    # A plaster cast of somebody's teeth, with a name in pencil. It is a tool, not a joke.
    b.xform = kit._matrix((-1.330, -0.200, 0), (0, 0, 24))
    for low, high, up in ((0.0, 0.026, 1), (0.046, 0.026, -1)):
        pts = [(0.034 * math.sin(a), -0.030 * math.cos(a)) for a in [math.radians(-105 + 210 * k / 14) for k in range(15)]]
        b.poly([(x, y, low + high) for x, y in pts], "Plaster")
        for (xa, ya), (xb, yb) in zip(pts, pts[1:] + pts[:1]):
            b.poly([(xa, ya, low), (xb, yb, low), (xb, yb, low + high), (xa, ya, low + high)], "Plaster")
        for k in range(12):
            a = math.radians(-88 + 176 * k / 11)
            big = abs(k - 5.5) > 3
            b.box((0.0085 if big else 0.0060, 0.0078 if big else 0.0040, 0.0105), (0.0285 * math.sin(a), -0.0250 * math.cos(a), (low + high + 0.003) if up > 0 else (low - 0.002)), "Plaster", rot=(0, 0, math.degrees(a)), bevel=0.0016)
    b.xform = HOME
    # A steel tray with four instruments laid on a paper, one crooked.
    b.xform = kit._matrix((-0.330, -0.300, 0), (0, 0, -5))
    b.box((0.285, 0.185, 0.0025), (0, 0, 0.0040), "SinkSteel", bevel=0.001)
    for s in (-1, 1):
        b.box((0.285, 0.004, 0.012), (0, s * 0.0915, 0.0075), "SinkSteel", bevel=0.0015)
        b.box((0.004, 0.185, 0.012), (s * 0.1415, 0, 0.0075), "SinkSteel", bevel=0.0015)
    b.box((0.250, 0.150, 0.0006), (0.004, 0, 0.0057), "CardMint", rot=(0, 0, 1.5), bevel=0.0)
    for i, turn in enumerate((2, -1, 1, 13)):
        b.xform = kit._matrix((-0.330, -0.300, 0.0085), (0, 0, -5 + 90 + turn)) @ Matrix.Translation((0.052 - i * 0.027, 0.0, 0))
        b.cyl(0.0036, 0.100, (0, 0.050, 0), "SinkSteel", rot=(90, 0, 0), segs=8, bevel=0.001)
        rod(b, [(0, -0.050, 0), (0, -0.072, 0), (0.004, -0.082, 0.004)], 0.0012, "SinkSteel", bend=0.005, segs=6)
        if i == 0:
            b.lathe([(0, 0), (0.0110, 0), (0.0110, 0.0014), (0, 0.0014)], "Chrome", loc=(0.004, -0.090, 0.004), rot=(20, 0, 0), segs=18)
    b.xform = HOME
    save(m, "worktop_things")


def pad(b, a, c, wide, thick, mat, sag=0.0, narrow=None):
    """A cushion between two points in the side view (y, z): a is the foot end, c the head end."""
    d = Vector((0, c[0] - a[0], c[1] - a[1]))
    up = Vector((0, -d.z, d.y)).normalized()
    mid = Vector((0, (a[0] + c[0]) / 2, (a[1] + c[1]) / 2)) + up * thick / 2
    rounded(b, (wide, d.length, thick), tuple(mid), mat, rot=(math.degrees(math.atan2(d.z, d.y)), 0, 0), r=thick * 0.42, crown=thick * 0.10, sag=sag, steps=4, cells=6)
    return d.length


@model
def dental_chair():
    """The patient's chair, lying half back. The head is at +Y, the feet at -Y."""
    m = kit.Model("DentalChair")
    b = m.root
    shell, hide = "UnitWhite", "ChairHide"
    # The foot: a cast plate, a pillar and the arm that lifts.
    rounded(b, (0.420, 0.760, 0.040), (0, 0.060, 0.020), shell, r=0.018, steps=3)
    b.box((0.430, 0.770, 0.010), (0, 0.060, 0.005), "RubberBlack", bevel=0.003)
    rounded(b, (0.250, 0.330, 0.330), (0, 0.130, 0.190), shell, rot=(0, 0, 0), r=0.050, steps=4)
    for i in range(6):   # bellows between the pillar and the seat
        b.box((0.215 - 0.004 * (i % 2) * 3, 0.270 - 0.012 * (i % 2), 0.014), (0, 0.125, 0.352 + i * 0.0125), "RubberBlack", bevel=0.004)
    # What carries the cushions.
    for a, c, wide in (((-0.880, 0.500), (-0.340, 0.470), 0.300), ((-0.380, 0.440), (0.230, 0.420), 0.400), ((0.215, 0.425), (0.700, 0.740), 0.360)):
        pad(b, a, c, wide, 0.050, shell)
    # Vinyl that has been wiped with spirit for fifteen years: paler where heads and heels are.
    pad(b, (-0.920, 0.548), (-0.385, 0.516), 0.470, 0.070, hide, sag=0.010)
    pad(b, (-0.390, 0.500), (0.205, 0.474), 0.530, 0.085, hide, sag=0.018)
    pad(b, (0.195, 0.482), (0.735, 0.828), 0.540, 0.080, hide, sag=0.014)
    for x in (-0.170, 0.170):    # seams along the back and the seat
        b.tube([(x, -0.340, 0.5935), (x, -0.090, 0.5790), (x, 0.170, 0.5680)], 0.0022, "ChairHideDark", segs=5, step=0.05)
    # The head rest on its steel tongue, with a paper cover, changed for every patient.
    b.box((0.090, 0.240, 0.010), (0, 0.770, 0.869), "SinkSteel", rot=(32, 0, 0), bevel=0.003)
    pad(b, (0.755, 0.872), (0.955, 0.985), 0.290, 0.068, hide, sag=0.012)
    pad(b, (0.772, 0.886), (0.940, 0.980), 0.298, 0.071, "CopyPaper", sag=0.012)
    # Clear plastic over the foot end, for shoes. It has cracked along the fold.
    pad(b, (-0.930, 0.552), (-0.640, 0.532), 0.482, 0.078, "FootPlastic", sag=0.010)
    scuffs_y = random.Random(4)
    for i in range(8):
        b.box((scuffs_y.uniform(0.01, 0.05), 0.002, 0.0003), (scuffs_y.uniform(-0.17, 0.17), scuffs_y.uniform(-0.89, -0.72), 0.6215), "ScuffGrey", rot=(-3, 0, scuffs_y.uniform(-50, 50)), bevel=0.0)
    # Arms. The left one is folded away for people to get in.
    rod(b, [(0.185, 0.120, 0.428), (0.300, 0.120, 0.440), (0.300, 0.120, 0.660)], 0.013, "SinkSteel", bend=0.03)
    rounded(b, (0.062, 0.330, 0.036), (0.300, 0.050, 0.675), hide, rot=(-2, 0, 0), r=0.016, steps=3)
    rod(b, [(-0.185, 0.120, 0.428), (-0.300, 0.120, 0.440), (-0.300, 0.330, 0.500), (-0.300, 0.355, 0.570)], 0.013, "SinkSteel", bend=0.03)
    rounded(b, (0.062, 0.330, 0.036), (-0.300, 0.395, 0.690), hide, rot=(64, 0, 0), r=0.016, steps=3)
    # The pedal on the floor, with its hose. It is where a foot left it.
    b.lathe([(0, 0), (0.085, 0), (0.090, 0.010), (0.080, 0.028), (0.045, 0.040), (0, 0.042)], "PhoneGrey", loc=(0.395, 0.600, 0), segs=28)
    b.box((0.120, 0.034, 0.012), (0.395, 0.590, 0.045), "SinkSteel", rot=(-6, 0, 28), bevel=0.005, segs=2)
    b.tube([(0.31, 0.590, 0.012), (0.24, 0.560, 0.010), (0.27, 0.430, 0.010), (0.18, 0.400, 0.012)], 0.0075, "HoseGrey", segs=8, step=0.03)
    save(m, "dental_chair")


@model
def dental_unit():
    """What stands to the patient's right hand and hangs over: bowl, lamp and tray. Same origin as the chair."""
    m = kit.Model("DentalUnit")
    b = m.root
    shell = "UnitWhite"
    ux, uy = -0.600, 0.040
    rounded(b, (0.300, 0.400, 0.640), (ux, uy, 0.360), shell, r=0.045, steps=4)
    b.box((0.280, 0.380, 0.050), (ux, uy, 0.025), "PlinthDark", bevel=0.004)
    b.box((0.0010, 0.340, 0.003), (ux - 0.1502, uy, 0.420), "PortCavity", bevel=0.0)
    b.box((0.003, 0.090, 0.022), (ux - 0.1505, uy, 0.460), "HandleAlu", bevel=0.002)
    b.box((0.302, 0.0012, 0.003), (ux, uy - 0.2003, 0.420), "PortCavity", bevel=0.0)
    # The bowl to spit in, of glass, with a pipe that rinses it and one that fills the cup.
    bx, by = ux + 0.020, uy - 0.060
    b.lathe([(0.030, 0.0), (0.040, 0.010), (0.075, 0.034), (0.118, 0.056), (0.126, 0.060), (0.126, 0.066), (0.116, 0.064), (0.070, 0.044), (0.026, 0.020), (0, 0.019)], "SpitGlass", loc=(bx, by, 0.672), segs=36)
    b.cyl(0.013, 0.002, (bx, by, 0.6900), "SinkSteel", segs=14)
    rod(b, [(bx - 0.120, by + 0.085, 0.670), (bx - 0.120, by + 0.085, 0.800), (bx - 0.060, by + 0.045, 0.790), (bx - 0.045, by + 0.036, 0.755)], 0.0055, "Chrome", bend=0.03)
    rod(b, [(bx + 0.060, by + 0.190, 0.670), (bx + 0.060, by + 0.190, 0.850), (bx + 0.060, by + 0.120, 0.850), (bx + 0.060, by + 0.112, 0.825)], 0.0055, "Chrome", bend=0.025)
    b.lathe([(0, 0.0), (0.024, 0.0), (0.033, 0.080), (0.035, 0.080), (0.035, 0.083), (0.032, 0.083), (0.0225, 0.003), (0, 0.003)], "CupPlastic", loc=(bx + 0.060, by + 0.112, 0.682), segs=20)
    # The suction hoses in their holder on the side by the dentist's helper.
    b.box((0.050, 0.170, 0.030), (ux + 0.020, uy + 0.250, 0.640), shell, bevel=0.006, segs=2)
    for i, (y, r) in enumerate(((0.205, 0.0085), (0.262, 0.0060), (0.312, 0.0060))):
        b.cyl(r + 0.003, 0.090, (ux + 0.020, uy + y - 0.010, 0.625), "PhoneGrey", rot=(6, 0, 0), segs=12, bevel=0.002)
        b.cyl(r * 0.7, 0.075, (ux + 0.020, uy + y - 0.020, 0.712), "CupPlastic" if i else "CardMint", rot=(6, 0, 0), segs=10)
        b.tube([(ux + 0.020, uy + y - 0.008, 0.625), (ux + 0.015, uy + y + 0.010, 0.480), (ux - 0.010, uy + y + 0.035, 0.250 - 0.05 * i), (ux - 0.03, uy + 0.215, 0.140), (ux - 0.03, uy + 0.180, 0.170)], r, "HoseGrey", segs=8, step=0.03)
    # The pole, with the lamp's arm above and the tray's arm below it.
    px, py = ux - 0.040, uy + 0.110
    b.cyl(0.030, 1.140, (px, py, 0.660), shell, segs=20, bevel=0.004)
    b.cyl(0.037, 0.060, (px, py, 1.755), shell, segs=20, bevel=0.006)
    e1 = (px + 0.430, py + 0.170, 1.805)
    rod(b, [(px, py, 1.800), e1], 0.019, shell, segs=14)
    b.cyl(0.030, 0.085, (e1[0], e1[1], 1.762), shell, segs=18, bevel=0.006)
    e2 = (-0.330, 0.600, 1.790)
    rod(b, [(e1[0], e1[1], 1.775), e2], 0.015, shell, segs=12)
    # The head: a dish of facets that looks at a mouth. Two handles, taped at one of them.
    rod(b, [e2, (e2[0], e2[1], 1.700)], 0.012, shell, segs=12)
    head = kit._matrix((-0.330, 0.592, 1.650), (-16, 0, 48))
    b.xform = head
    rounded(b, (0.250, 0.150, 0.080), (0, 0, 0.018), shell, r=0.034, steps=3)
    dish = m.part("OpLampGlass", weighted=False)
    dish.xform = head
    dish.box((0.215, 0.118, 0.004), (0, 0, -0.0225), "LampFacet", bevel=0.001)
    for s in (-1, 1):
        rod(b, [(s * 0.120, -0.030, 0.015), (s * 0.165, -0.045, 0.000), (s * 0.168, -0.050, -0.070)], 0.0085, "PhoneGrey", bend=0.03)
    b.cyl(0.0102, 0.030, (0.168, -0.050, -0.055), "MaskingTape", segs=10)
    b.xform = HOME
    # The tray over the patient, with four hand pieces on their hoses.
    a1 = (px + 0.300, py - 0.290, 1.060)
    b.cyl(0.037, 0.055, (px, py, 1.035), shell, segs=20, bevel=0.006)
    rod(b, [(px, py, 1.062), a1], 0.018, shell, segs=14)
    b.cyl(0.028, 0.080, (a1[0], a1[1], 1.020), shell, segs=18, bevel=0.005)
    tray = kit._matrix((0.075, -0.330, 0.985), (0, 0, 12))
    a2 = tuple(tray @ Vector((-0.120, 0.050, 0.020)))
    rod(b, [(a1[0], a1[1], 1.050), a2], 0.015, shell, segs=12)
    b.xform = tray
    rounded(b, (0.370, 0.250, 0.050), (0, 0, 0), shell, r=0.018, steps=3)
    b.box((0.300, 0.150, 0.0024), (0.015, 0.035, 0.0262), "SinkSteel", bevel=0.001)
    b.box((0.270, 0.130, 0.0006), (0.017, 0.034, 0.0278), "CardMint", rot=(0, 0, -2), bevel=0.0)
    for i in range(3):
        b.cyl(0.0030, 0.120, (-0.050 + 0.034 * i, 0.090, 0.0312), "SinkSteel", rot=(90, 0, (3, -2, 9)[i]), segs=8)
    for i in range(4):
        x = -0.120 + 0.078 * i
        b.box((0.034, 0.030, 0.034), (x, -0.130, 0.000), "PhoneGrey", bevel=0.006, segs=2)
        lift = (0.0, 0.004, 0.0, -0.002)[i]
        b.lathe([(0, 0), (0.0085, 0), (0.0095, 0.030), (0.0075, 0.090), (0.0060, 0.115), (0, 0.116)], ("SinkSteel", "SinkSteel", "PhoneGrey", "UnitWhite")[i], loc=(x, -0.142, -0.020 + lift), rot=(9, 0, 0), segs=12)
        b.cyl(0.0055, 0.016, (x, -0.158, 0.088 + lift), "SinkSteel", rot=(100, 0, 0), segs=10, bevel=0.001)
        b.tube([(x, -0.140, -0.018), (x, -0.133, -0.090), (x * 0.92, -0.110, -0.235 - 0.018 * i), (x * 0.70, -0.030, -0.290 - 0.014 * i), (x * 0.45 - 0.03, 0.050, -0.175), (x * 0.30 - 0.05, 0.075, -0.028)], 0.0048, "HoseGrey", segs=7, step=0.03)
    b.box((0.090, 0.0010, 0.024), (0.095, -0.1252, 0.004), "ScreenBezel", bevel=0.0)
    for i in range(5):
        b.cyl(0.0042, 0.0014, (0.060 + 0.0165 * i, -0.1254, 0.004), "KeyLight", rot=(90, 0, 0), segs=10)
    b.xform = HOME
    save(m, "dental_unit")


@model
def doctor_stool():
    m = kit.Model("DoctorStool")
    b = m.root
    for i in range(5):
        a = math.radians(72 * i + 30)
        b.xform = Matrix.Rotation(a, 4, "Z")
        rounded(b, (0.230, 0.040, 0.026), (0.120, 0, 0.078), "Chrome", rot=(0, 6, 0), r=0.010, steps=2)
        b.xform = Matrix.Translation((0.222 * math.cos(a), 0.222 * math.sin(a), 0)) @ Matrix.Rotation(1.3 * i, 4, "Z")
        for y in (-0.013, 0.013):
            b.cyl(0.0245, 0.014, (0.010, y + 0.007, 0.0245), "PhoneDark", rot=(90, 0, 0), segs=16, bevel=0.003)
        b.xform = HOME
    b.cyl(0.024, 0.250, (0, 0, 0.066), "PhoneDark", segs=16, bevel=0.003)
    b.cyl(0.013, 0.230, (0, 0, 0.290), "Chrome", segs=14)
    b.lathe([(0, 0), (0.150, 0), (0.158, 0.010), (0, 0.014)], "PhoneDark", loc=(0, 0, 0.500), segs=32)
    b.lathe([(0.0, 0.066), (0.080, 0.068), (0.150, 0.072), (0.176, 0.062), (0.184, 0.040), (0.176, 0.016), (0.160, 0.010), (0, 0.010)], "ChairHide", loc=(0, 0, 0.502), segs=40)
    rod(b, [(0, 0.120, 0.500), (0, 0.215, 0.505), (0, 0.225, 0.780)], 0.009, "Chrome", bend=0.05)
    rounded(b, (0.300, 0.045, 0.130), (0, 0.205, 0.800), "ChairHide", r=0.020, steps=3)
    save(m, "doctor_stool")


@model
def xray_head():
    """The X-ray tube on its folding arm. Origin on the wall, at the middle of the plate."""
    m = kit.Model("XrayHead")
    b = m.root
    shell = "UnitWhite"
    b.box((0.200, 0.055, 0.300), (0, -0.0275, 0), shell, bevel=0.010, segs=3)
    b.box((0.150, 0.0008, 0.085), (0, -0.0554, 0.075), "PhoneGrey", bevel=0.0)
    b.text("ALMSTR\u00d6MS", 0.0150, (0, -0.0562, 0.095), "PrintDark", bold=True)
    b.text("R\u00f6ntgen 70 kV  8 mA", 0.0085, (0, -0.0562, 0.074), "PrintDark")
    b.text("Dosa inte i on\u00f6dan", 0.0070, (0, -0.0562, 0.058), "PrintRed")
    for x in (-0.085, 0.085):
        for z in (-0.135, 0.135):
            screw(b, x, -0.0550, z, 70 * (x + z) * 9, 0.004)
    # The arm: a bar that swings, then two links with springs under a cover. It is folded in flat along the wall, on the side of the
    # door, as Eva pushes it back after every patient: nothing of it reaches further out than a hand is long.
    b.cyl(0.022, 0.120, (0, -0.075, -0.080), shell, segs=18, bevel=0.004)
    p1 = Vector((0.235, -0.088, 0.020))
    rod(b, [(0, -0.080, 0.000), tuple(p1)], 0.024, shell, segs=14)
    b.cyl(0.032, 0.110, (p1.x, p1.y, -0.035), shell, segs=20, bevel=0.006)
    p2 = Vector((0.272, -0.088, 0.450))
    for off in (-0.017, 0.017):
        rod(b, [(p1.x + off, p1.y, 0.060), (p2.x + off, p2.y, p2.z)], 0.0105, shell, segs=10)
    b.cyl(0.030, 0.060, (p2.x, p2.y + 0.030, p2.z), shell, rot=(90, 0, 0), segs=18, bevel=0.005)
    p3 = Vector((0.372, -0.088, 0.200))
    for off in (-0.015, 0.015):
        rod(b, [(p2.x + off, p2.y, p2.z), (p3.x + off, p3.y, p3.z)], 0.0095, shell, segs=10)
    b.cyl(0.024, 0.044, (p3.x, p3.y + 0.022, p3.z), shell, rot=(90, 0, 0), segs=18, bevel=0.005)
    # The yoke and the head, with its long round cone hanging straight down. Nobody gets it quite straight.
    b.xform = kit._matrix(tuple(p3), (0, 0, 5))
    rod(b, [(0, 0, 0.000), (0, 0, -0.048), (0.082, 0, -0.054), (0.082, 0, -0.175)], 0.010, shell, bend=0.03)
    b.cyl(0.017, 0.020, (0.074, 0, -0.175), shell, rot=(0, 90, 0), segs=18, bevel=0.004)
    b.xform = b.xform @ kit._matrix((0, 0, -0.175), (86, 0, 0))
    rounded(b, (0.140, 0.190, 0.130), (0, 0.010, 0), shell, r=0.045, steps=4)
    b.lathe([(0.050, 0), (0.050, 0.020), (0.036, 0.030), (0.034, 0.200), (0.036, 0.206), (0.030, 0.206), (0.030, 0.030)], "ConePlastic", loc=(0, -0.080, 0), rot=(90, 0, 0), segs=28)
    b.lathe([(0.0715, -0.02), (0.0725, -0.02), (0.0725, 0.02), (0.0715, 0.02)], "PhoneGrey", loc=(0, 0.010, 0), rot=(0, 90, 0), segs=28)
    # The warning they all carry: three blades. Small, and faded.
    for i in range(3):
        a = math.radians(120 * i + 90)
        b.poly([(-0.0712, 0.010 + 0.004 * math.cos(a), 0.004 * math.sin(a)), (-0.0712, 0.010 + 0.014 * math.cos(a + 0.5), 0.014 * math.sin(a + 0.5)), (-0.0712, 0.010 + 0.014 * math.cos(a - 0.5), 0.014 * math.sin(a - 0.5))], "PrintDark")
    b.xform = HOME
    # The cord with the button, on a hook: whoever takes the picture walks out with it.
    b.cyl(0.0035, 0.030, (-0.075, -0.055, -0.110), "BareZinc", rot=(90, 0, 0), segs=8)
    curl = []
    for i in range(200):
        t = i / 199
        a = i * 0.95
        z = -0.135 - 0.36 * math.sin(math.pi * t) ** 0.8
        curl.append((-0.040 - 0.035 * t + 0.0055 * math.cos(a), -0.070, z + 0.0055 * math.sin(a)))
    b.tube(curl, 0.0013, "HoseGrey", segs=5, smooth=False)
    b.cyl(0.0125, 0.085, (-0.075, -0.074, -0.205), "PhoneGrey", segs=14, bevel=0.004)
    b.cyl(0.0070, 0.007, (-0.075, -0.074, -0.121), "PrintRed", segs=12, bevel=0.002)
    save(m, "xray_head")


@model
def steel_trolley():
    m = kit.Model("SteelTrolley")
    b = m.root
    w, d = 0.500, 0.500
    steel = "SinkSteel"
    for x in (-w / 2 + 0.014, w / 2 - 0.014):
        for y in (-d / 2 + 0.014, d / 2 - 0.014):
            rod(b, [(x, y, 0.090), (x, y, 0.850)], 0.0125, steel, segs=12)
            b.xform = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(3 * x + 5 * y, 4, "Z")
            b.cyl(0.0375, 0.022, (0.018, 0.011, 0.0375), "PhoneDark", rot=(90, 0, 0), segs=20, bevel=0.004)
            b.box((0.044, 0.030, 0.004), (0.006, 0, 0.082), "BareZinc", bevel=0.001)
            for s in (-1, 1):
                b.box((0.030, 0.002, 0.050), (0.012, s * 0.014, 0.060), "BareZinc", rot=(0, 20, 0), bevel=0.0005)
            b.xform = HOME
    for z, lip in ((0.230, 0.022), (0.840, 0.022)):
        b.box((w - 0.030, d - 0.030, 0.0020), (0, 0, z), steel, bevel=0.0005)
        for s in (-1, 1):
            b.box((w - 0.028, 0.0020, lip), (0, s * (d / 2 - 0.015), z - lip / 2 + 0.001), steel, bevel=0.0005)
            b.box((0.0020, d - 0.028, lip), (s * (w / 2 - 0.015), 0, z - lip / 2 + 0.001), steel, bevel=0.0005)
    # A tray for the keys, bolted on by whoever installed it. It sags.
    b.box((0.480, 0.215, 0.0025), (0, -d / 2 - 0.035, 0.7225), "BareZinc", rot=(1.2, 0, 0), bevel=0.0008)
    b.box((0.480, 0.0025, 0.014), (0, -d / 2 - 0.142, 0.7270), "BareZinc", rot=(1.2, 0, 0), bevel=0.0008)
    for x in (-0.236, 0.236):
        rod(b, [(x, -d / 2 + 0.014, 0.760), (x, -d / 2 - 0.110, 0.724)], 0.004, "BareZinc", segs=8)
    m.marker("Keyboard", (0.006, -d / 2 - 0.052, 0.7246), rot=(1.2, 0, 2.0))
    # The handle to push it by.
    rod(b, [(w / 2 - 0.014, -d / 2 + 0.040, 0.790), (w / 2 + 0.050, -d / 2 + 0.040, 0.800), (w / 2 + 0.050, d / 2 - 0.040, 0.800), (w / 2 - 0.014, d / 2 - 0.040, 0.790)], 0.010, steel, bend=0.03)
    save(m, "steel_trolley")


@model
def treatment_things():
    """On the walls and the floor of the treatment room, in room coordinates."""
    m = kit.Model("TreatmentThings")
    b = m.root
    # The lead apron on its hook by the door: heavy, and it shows.
    b.xform = Matrix.Translation(at(0.70, 1.62, -2.98)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    b.box((0.110, 0.012, 0.040), (0, -0.006, 0), "BeechWorn", bevel=0.003)
    rod(b, [(0, -0.010, 0), (0, -0.050, -0.004), (0, -0.056, 0.022)], 0.0050, "HandleAlu", bend=0.015, segs=8)
    rounded(b, (0.300, 0.045, 0.600), (0, -0.034, -0.360), "ApronGreen", r=0.020, steps=3)
    rounded(b, (0.170, 0.050, 0.170), (0, -0.036, -0.070), "ApronGreen", r=0.022, steps=3)
    for x in (-0.09, 0.02, 0.10):
        b.tube([(x * 0.7, -0.060, -0.10), (x, -0.0605, -0.35), (x * 1.15, -0.0585, -0.64)], 0.0030, "ApronDark", segs=5, step=0.06)
    b.tube([(-0.148, -0.034, -0.10 - 0.02), (-0.152, -0.036, -0.40), (-0.146, -0.034, -0.655), (0, -0.036, -0.662), (0.146, -0.034, -0.655), (0.152, -0.036, -0.40), (0.148, -0.034, -0.12)], 0.0050, "ApronDark", segs=6, step=0.05)
    b.xform = HOME
    # A bin with a pedal, under the end of the worktop.
    p = at(0.47, 0, -3.36)
    b.lathe([(0, 0.01), (0.118, 0.01), (0.122, 0.0), (0.126, 0.02), (0.126, 0.400), (0, 0.402)], "UnitWhite", loc=p, segs=32)
    b.lathe([(0.128, 0.398), (0.130, 0.402), (0.128, 0.418), (0.090, 0.440), (0, 0.448)], "SinkSteel", loc=p, segs=32)
    b.box((0.050, 0.060, 0.010), (p[0], p[1] - 0.145, 0.030), "PhoneDark", rot=(-10, 0, 0), bevel=0.003)
    # A calendar of the days that are full, and a child's picture that says thank you.
    b.xform = Matrix.Translation(at(-0.020, 1.86, -3.70)) @ Matrix.Rotation(math.radians(1.6), 4, "Y")
    kit.sheet(b, 0.297, 0.210, lambda u, v: 0.0012 + 0.006 * max(0.0, 0.25 - v) * 4 * u, "CopyPaper")
    for x, z in ((-0.138, 0.095), (0.139, 0.094)):
        b.box((0.030, 0.0002, 0.014), (x, -0.0034, z), "TapeOld", rot=(0, 40 * x * 7, 0), bevel=0.0)
    y = -0.0036

    def crayon(points, mat, r=0.0016):
        for a, c in zip(points[:-1], points[1:]):
            dx, dz = c[0] - a[0], c[1] - a[1]
            b.box((math.hypot(dx, dz) + r, 0.0002, r * 2), ((a[0] + c[0]) / 2, y, (a[1] + c[1]) / 2), mat, rot=(0, -math.degrees(math.atan2(dz, dx)), 0), bevel=0.0)
    # A dentist drawn by somebody of six: round head, chair, a very large lamp, and the sun indoors.
    ring = [(math.cos(2 * math.pi * i / 14), math.sin(2 * math.pi * i / 14)) for i in range(15)]
    crayon([(-0.060 + 0.022 * c, 0.030 + 0.023 * s) for c, s in ring], "PrintRed")
    crayon([(-0.060, 0.008), (-0.064, -0.045), (-0.080, -0.080)], "PrintRed")
    crayon([(-0.064, -0.045), (-0.046, -0.082)], "PrintRed")
    crayon([(-0.062, -0.010), (-0.020, 0.002), (0.004, -0.012)], "PrintRed")
    crayon([(-0.070, 0.024), (-0.060, 0.018), (-0.050, 0.025)], "PrintRed", 0.0010)
    crayon([(0.010, -0.060), (0.070, -0.052), (0.110, 0.005)], "PetrolDeep", 0.0024)
    crayon([(0.050, -0.055), (0.048, -0.086)], "PetrolDeep", 0.0024)
    crayon([(0.030 + 0.015 * c, -0.022 + 0.015 * s) for c, s in ring], "PencilRed")
    crayon([(0.050, 0.075), (0.075, 0.040), (0.030, 0.036), (0.050, 0.075)], "WarnYellow", 0.0024)
    for i in range(7):
        a = 0.9 * i
        crayon([(-0.115 + 0.012 * math.cos(a), 0.072 + 0.012 * math.sin(a)), (-0.115 + 0.026 * math.cos(a), 0.072 + 0.026 * math.sin(a))], "WarnYellow", 0.0018)
    b.xform = HOME
    save(m, "treatment_things")


@model
def ceiling_chart():
    """A sea chart for whoever lies in the chair. Origin at its middle, against the ceiling.

    Blender: it looks down (-Z). For the patient, whose head is at +Y, the top is at +Y.
    """
    m = kit.Model("CeilingChart")
    b = m.root
    # In the frame of the print: X to the right, Z up the page, looking at -Y.
    b.xform = kit._matrix((0, 0, 0), (90, 0, 180))
    w, h = 0.980, 0.680
    b.box((w, 0.0030, h), (0, -0.0015, 0), "ChartWhite", bevel=0.0005)
    y = [-0.0032, -0.0034, -0.0036, -0.0038, -0.0040]
    rng = random.Random(5341)

    def blob(cx, cz, rx, rz, seed, n=26, rough=0.30):
        out = []
        for i in range(n):
            a = 2 * math.pi * i / n
            k = 1 + rough * (outside_kit.noise(math.cos(a) * 1.7 + seed, math.sin(a) * 1.7 + seed, seed) - 0.5) * 2 + 0.14 * (outside_kit.noise(a * 3.1, seed, seed + 3) - 0.5)
            out.append((cx + rx * k * math.cos(a), cz + rz * k * math.sin(a)))
        return out

    def fill(points, mat, level):
        inside = [(max(-w / 2 + 0.022, min(w / 2 - 0.022, x)), max(-h / 2 + 0.022, min(h / 2 - 0.052, z))) for x, z in points]
        b.poly([(x, y[level], z) for x, z in inside], mat)

    def outline(points, r=0.0005, level=3):
        for a, c in zip(points, points[1:] + points[:1]):
            if max(abs(a[0]), abs(c[0])) > w / 2 - 0.022 or min(a[1], c[1]) < -h / 2 + 0.022 or max(a[1], c[1]) > h / 2 - 0.052:
                continue
            dx, dz = c[0] - a[0], c[1] - a[1]
            b.box((math.hypot(dx, dz) + r, 0.0001, r * 2), ((a[0] + c[0]) / 2, y[level], (a[1] + c[1]) / 2), "PrintDark", rot=(0, -math.degrees(math.atan2(dz, dx)), 0), bevel=0.0)
    islands = [(-0.40, -0.02, 0.150, 0.300, 2, "Kvarnn\u00e4set"), (-0.105, 0.120, 0.070, 0.048, 5, "L\u00f6v\u00f6n"), (0.060, -0.135, 0.052, 0.066, 7, "Stora H\u00f6gan"),
               (0.190, 0.135, 0.030, 0.022, 9, "Gr\u00e5kobben"), (0.320, -0.040, 0.026, 0.034, 11, "Tv\u00e4ttaren"), (-0.095, -0.200, 0.028, 0.020, 13, "Lill-H\u00f6gan"),
               (0.255, -0.215, 0.018, 0.013, 15, ""), (0.105, 0.035, 0.014, 0.010, 17, ""), (0.395, 0.175, 0.012, 0.009, 19, "Pr\u00e4stens hatt")]
    for cx, cz, rx, rz, seed, _name in islands:
        fill(blob(cx, cz, rx + 0.062, rz + 0.056, seed), "ChartShallow", 0)
    for cx, cz, rx, rz, seed, _name in islands:
        fill(blob(cx, cz, rx + 0.026, rz + 0.022, seed), "ChartShoal", 1)
        fill(blob(cx, cz, rx, rz, seed), "ChartLand", 2)
        outline(blob(cx, cz, rx, rz, seed))
    for cx, cz, rx, rz, _seed, name in islands:
        if name:
            big = rx > 0.1
            b.text(name, 0.019 if big else 0.0115, (cx + (0 if big else rx + 0.012), y[4], cz + (0.02 if big else rz * 0.4)), "PrintDark", align="CENTER" if big else "LEFT", bold=big)
    # Depths in metres, deeper farther out, as they were sounded: not in rows.
    kit.TEXT_STEPS = 2
    for _ in range(150):
        x, z = rng.uniform(-0.25, w / 2 - 0.040), rng.uniform(-h / 2 + 0.040, h / 2 - 0.080)
        near = min(math.hypot((x - cx) / (rx + 0.010), (z - cz) / (rz + 0.010)) for cx, cz, rx, rz, _s, _n in islands)
        if near < 1.25:
            continue
        away = min(math.hypot(x - cx, z - cz) - min(rx, rz) for cx, cz, rx, rz, _s, _n in islands)
        b.text(str(max(1, int(away * 120 + rng.uniform(0, 7)))), 0.0088, (x, y[4], z), "ChartInk")
    kit.TEXT_STEPS = 3
    # The way in, by the marks, and one island ringed with a pen: that is where the boat is going.
    way = [(0.46, 0.055), (0.250, 0.030), (0.150, -0.030), (-0.020, -0.030), (-0.130, -0.075), (-0.215, -0.060)]
    for a, c in zip(way[:-1], way[1:]):
        dx, dz = c[0] - a[0], c[1] - a[1]
        b.box((math.hypot(dx, dz), 0.0001, 0.0011), ((a[0] + c[0]) / 2, y[3], (a[1] + c[1]) / 2), "ChartMagenta", rot=(0, -math.degrees(math.atan2(dz, dx)), 0), bevel=0.0)
    ring = [(0.066 + 0.098 * math.cos(a) + 0.006 * math.sin(3 * a), -0.132 + 0.090 * math.sin(a)) for a in [2 * math.pi * i / 40 for i in range(43)]]
    for i, (a, c) in enumerate(zip(ring[:-1], ring[1:])):
        dx, dz = c[0] - a[0], c[1] - a[1]
        b.box((math.hypot(dx, dz) + 0.002, 0.0001, 0.0030), ((a[0] + c[0]) / 2, y[4] - 0.0002, (a[1] + c[1]) / 2 + 0.00012 * i), "PenBlue", rot=(0, -math.degrees(math.atan2(dz, dx)), 0), bevel=0.0)
    m.marker("Label_Ring", (0.215, y[4] - 0.0006, -0.128), xform=b.xform)
    # The frame of the chart, with its degrees, and the title.
    x0, x1, z0, z1 = -w / 2 + 0.018, w / 2 - 0.018, -h / 2 + 0.018, h / 2 - 0.048
    for (ax, az), (cx, cz) in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, z1)), ((x1, z0), (x1, z1))):
        b.box((max(abs(cx - ax), 0.0016), 0.0001, max(abs(cz - az), 0.0016)), ((ax + cx) / 2, y[4], (az + cz) / 2), "PrintDark", bevel=0.0)
    for i in range(24):
        if i % 2:
            for z in (z0 - 0.0040, z1 + 0.0040):
                b.box(((x1 - x0) / 24, 0.0001, 0.0040), (x0 + (i + 0.5) * (x1 - x0) / 24, y[4], z), "PrintDark", bevel=0.0)
    b.text("SKEPPSVIKEN MED INLOPPEN", 0.0170, (x0, y[4], h / 2 - 0.022), "PrintDark", align="LEFT", bold=True)
    b.text("Djup i meter     skala 1:25 000     r\u00e4ttat t.o.m. 1996", 0.0095, (x1, y[4], h / 2 - 0.022), "PrintDark", align="RIGHT")
    # Folds, from the years it was used at sea, and four drawing pins. One is another colour.
    for x in (-0.245, 0.0, 0.245):
        b.box((0.0016, 0.0001, h - 0.002), (x, y[4] - 0.0001, 0), "PaperShade", bevel=0.0)
    b.box((w - 0.002, 0.0001, 0.0016), (0, y[4] - 0.0001, 0.004), "PaperShade", bevel=0.0)
    for i, (x, z) in enumerate(((-w / 2 + 0.010, h / 2 - 0.009), (w / 2 - 0.011, h / 2 - 0.010), (-w / 2 + 0.009, -h / 2 + 0.010), (w / 2 - 0.010, -h / 2 + 0.009))):
        b.lathe([(0, 0.0035), (0.0040, 0.0025), (0.0052, 0)], "BrassPin" if i != 2 else "PrintRed", loc=(x, -0.0030, z), rot=(90, 0, 0), segs=14)
    b.xform = HOME
    save(m, "ceiling_chart")


for made, function in MAKERS.items():
    if not ONLY or made in ONLY:
        print("MAKING", made, flush=True)
        function()
print("CLINIC_MODELS_OK")
