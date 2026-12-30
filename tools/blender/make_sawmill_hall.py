"""The hall of the saw house: the big saw and everything round it.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_hall.py

Only some of them:  set ONLY=sawmill_hall_saw  before the command.

Written in room coordinates, those of tools/godot/build_sawmill.gd. The measures it shares with the outside of the house
are in mill_hall_plan.py. What stops the feet is in _hall_solids() in build_sawmill.gd.

The way of the wood: logs roll in on two beams from the table outside, onto a carriage on a track. The carriage goes past
a blade of 1.24 m. What falls off goes on along a table with rollers, through the edger, and is carried to the stacks by hand.
Slabs and edgings go behind, for firewood. The sawdust is sucked out over the heads and blown through the wall.

sawmill_hall_shell.glb    boards, posts, trusses, the landing behind the strips, what lies on the loft
sawmill_hall_saw.glb      the saw, its motor, the carriage with a log half sawn, the track, the table
sawmill_hall_edger.glb    the edger, its rollers, slabs, edgings and the stacks
sawmill_hall_pipes.glb    the fan on the wall and the pipes to it
sawmill_hall_electric.glb what feeds the motors, the fan, the grinder and the lamps: tests/cable_clear.gd follows it
sawmill_hall_things.glb   the place where the sawyer stands, the bench where the blades are filed, and what has been left
sawmill_hall_drifts.glb   sawdust where it has gathered
sawmill_hall_calendar.glb from Sandlunds Klingservice (invented). Origin at the nail. Marker: Page
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_only = os.environ.get("ONLY", "")
os.environ["ONLY"] = "nothing"
import kit  # noqa: E402
import make_sawmill as mill  # noqa: E402
from make_clinic import at, rod, rounded  # noqa: E402
from make_sawmill import ear_defenders, extrude, grid, heap  # noqa: E402
import mill_hall_plan as hall  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in _only.split(",") if n]
kit.TEXT_STEPS = 3
HOME = Matrix.Identity(4)
F = hall.FLOOR
IN_FRONT, IN_BACK, IN_WEST, IN_EAST = -47.0, -56.955, 8.62, 37.4
TRUSSES = (9.0, 12.6, 16.2, 19.9, 23.5, 27.1, 30.7, 34.3)
BLADE = (18.35, 0.08, -50.25)       # the middle of the big blade
BLADE_R = 0.62

# name: (colour, metallic, roughness, shader, its parameters)
OWN = {
    "HallGreen": ("#4B5F4E", 0.1, 0.5, "surface", {"dust": 0.5, "rough_var": 0.3, "speckle": 0.12, "dust_colour": "#A98F66"}),
    "HallGreenDark": ("#35443A", 0.1, 0.55, "surface", {"dust": 0.5, "rough_var": 0.3, "speckle": 0.15, "dust_colour": "#A98F66"}),
    "HallGrey": ("#7D8078", 0.1, 0.5, "surface", {"dust": 0.45, "rough_var": 0.3, "dust_colour": "#A98F66"}),
    "HallBlade": ("#9A9C98", 0.65, 0.38, "surface", {"dust": 0.0, "rough_var": 0.12, "speckle": 0.0}),
    "HallBladeOld": ("#75695A", 0.25, 0.6, "surface", {"dust": 0.25, "rough_var": 0.15, "speckle": 0.10, "dust_colour": "#7A5A3C"}),
    "HallBarkDark": ("#3E2E22", 0.0, 0.95, "surface", {"dust": 0.15, "speckle": 0.6, "grain_depth": 0.0022, "grain_scale": 60.0}),
    "HallBarkLight": ("#6B4E37", 0.0, 0.95, "surface", {"dust": 0.2, "speckle": 0.5, "grain_depth": 0.0022, "grain_scale": 60.0}),
    "HallLogEnd": ("#DDBE8C", 0.0, 0.85, "surface", {"dust": 0.1, "speckle": 0.15}),
    "HallTooth": ("#C4C6C2", 0.9, 0.24, "surface", {"dust": 0.0, "rough_var": 0.1}),
    "HallRail": ("#8C8A84", 0.8, 0.38, "surface", {"dust": 0.2, "rough_var": 0.3, "dust_colour": "#A98F66"}),
    "HallDuct": ("#8E9391", 0.6, 0.48, "surface", {"dust": 0.35, "rough_var": 0.35, "speckle": 0.10, "dust_colour": "#A98F66"}),
    "HallYellow": ("#B8902F", 0.0, 0.5, "surface", {"dust": 0.35, "rough_var": 0.3, "speckle": 0.12, "dust_colour": "#A98F66"}),
    "HallOrange": ("#B35A28", 0.0, 0.5, "surface", {"dust": 0.35, "rough_var": 0.3, "speckle": 0.10, "dust_colour": "#A98F66"}),
    "HallOil": ("#2A251F", 0.0, 0.35, "surface", {"dust": 0.15, "rough_var": 0.4}),
    "HallMotor": ("#46566A", 0.1, 0.5, "surface", {"dust": 0.5, "rough_var": 0.3, "dust_colour": "#A98F66"}),
    "HallPineFresh": ("#D9BB86", 0.0, 0.75, "wood", {"grain": "#B68F58", "knots": 0.9}),
    "HallPineFreshB": ("#CDAA74", 0.0, 0.75, "wood", {"grain": "#A57E4B", "knots": 0.8}),
}
for _name, (_colour, _metal, _rough, _shader, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _metal, _rough, 0.0, 1.0)
kit.MATERIALS.update({
    "SawmillBoards": ("#6F5B40", 0.0, 0.9, 0.0, 1.0),
    "HallPane": ("#B9BBAE", 0.0, 0.2, 0.0, 0.35),
    "HallSwitchOn": ("#3F7A4A", 0.0, 0.4, 0.0, 1.0),
})
BOARDS = ("SawPineGrey", "SawBoards", "SawPineOld", "SawBoards", "SawPineGrey", "SawPineOiled")
MAKERS = {}


def write_materials():
    def rgb(h):
        return "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    for name, (colour, metal, rough, shader, extra) in OWN.items():
        params = {"base": colour, "roughness": rough} if shader == "wood" else {"albedo": colour, "roughness": rough, "metallic": metal}
        params.update(extra)
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
        lines += ["shader_parameter/%s = %s" % (k, rgb(v) if isinstance(v, str) else repr(float(v))) for k, v in params.items()]
        with open(os.path.join(mill.MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


def model(function):
    MAKERS[function.__name__] = function
    return function


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


# ------------------------------------------------------------------------ helpers, all in room coordinates
def bx(b, lo, hi, mat, bevel=0.0):
    """A box from one corner of the room's air to another."""
    b.box((hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]), at((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2), mat, bevel=bevel)


def beam(b, p, q, wide, high, mat, bevel=0.0, roll=0.0):
    """A length of timber or iron from p to q. `high` is the way that is up when it lies."""
    a, c = Vector(at(*p)), Vector(at(*q))
    way = c - a
    turn = way.to_track_quat("X", "Z").to_matrix().to_4x4()
    old, b.xform = b.xform, Matrix.Translation((a + c) / 2) @ turn @ Matrix.Rotation(roll, 4, "X")
    b.box((way.length, wide, high), (0, 0, 0), mat, bevel=bevel)
    b.xform = old


def round_(b, p, q, r, mat, segs=14, bevel=0.0):
    """A round bar from p to q."""
    a, c = Vector(at(*p)), Vector(at(*q))
    way = c - a
    old, b.xform = b.xform, Matrix.Translation(a) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
    b.cyl(r, way.length, (0, 0, 0), mat, segs=segs, bevel=bevel)
    b.xform = old


def turned(b, p, q, profile, mat, segs=24, side="out"):
    """Something turned: `profile` is (radius, metres from p toward q)."""
    a, c = Vector(at(*p)), Vector(at(*q))
    old, b.xform = b.xform, Matrix.Translation(a) @ (c - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    b.lathe(profile, mat, segs=segs, side=side)
    b.xform = old


def run(b, points, r, mat, bend=0.12, segs=12):
    rod(b, [at(*p) for p in points], r, mat, bend=bend, segs=segs)


def on_wall(x, y, z, turn):
    """A frame on a wall: its -Y looks out into the room. turn 180: the front wall, 90: the west one, 0: the back one."""
    return Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z")


def bed(part, p, q, y, wide, high, seed, step=0.14):
    """A drift of sawdust along a line, cheap: on a beam, or along the foot of a wall."""
    rng = random.Random(seed)
    a, c = Vector(at(p[0], y, p[1])), Vector(at(q[0], y, q[1]))
    way = c - a
    side = Vector((-way.y, way.x, 0)).normalized()
    count = max(3, int(way.length / step))
    waves = [(rng.uniform(0, 6.28), rng.uniform(0.7, 4.5), rng.uniform(0.12, 0.30)) for _ in range(4)]
    rows = []
    for i in range(count + 1):
        s = way.length * i / count
        much = max(0.12, 0.62 + sum(k * math.sin(f * s + ph) for ph, f, k in waves)) * min(1.0, 0.2 + 3.0 * min(s, way.length - s))
        rows.append([a + way * (i / count) + side * (u * wide * (0.6 + 0.6 * much)) + Vector((0, 0, h * high * much)) for u, h in ((-1.0, -0.06), (-0.5, 0.30), (0.0, 1.0), (0.5, 0.30), (1.0, -0.06))])
    grid(part, rows, "Sawdust")


def log(b, x0, x1, y, z, r, seed, cut=None, up=None):
    """A log along x. `cut` is how far from its heart, toward +z, it has been sawn flat, and `up` the same on top."""
    rng = random.Random(seed)
    n = 14 if cut is None else 26      # in facets, as the piles in the yard
    shape, flat = [], []
    phase = rng.uniform(0, 6.28)
    for k in range(n):
        a = 2 * math.pi * k / n
        rr = r * (1 + 0.025 * math.sin(3 * a + phase) + 0.015 * math.sin(7 * a + 2 * phase))
        u, v = rr * math.cos(a), rr * math.sin(a)
        f = False
        if cut is not None and u > cut:
            v, u, f = v * 1.0, cut, True
        if up is not None and v > up:
            v, f = up, True
        shape.append((u, v))
        flat.append(f)
    tmp = {}
    for mat in ("SawBark", "HallBarkDark", "HallBarkLight", "HallPineFresh"):
        tmp[mat] = bmesh.new()
        tmp[mat].loops.layers.uv.new("UVMap")
    pieces = 7
    plates = [rng.choice(("SawBark", "SawBark", "SawBark", "HallBarkDark", "HallBarkLight")) for _ in range(n)]
    torn = {(rng.randrange(n), rng.randrange(1, pieces - 1)) for _ in range(3)}      # where the loader's claw has had it
    for i in range(n):
        j = (i + 1) % n
        for s in range(pieces):
            mat = plates[i] if rng.random() < 0.6 else rng.choice(("SawBark", "HallBarkDark", "HallBarkLight"))
            if flat[i] and flat[j] or (i, s) in torn:
                mat = "HallPineFresh"
            t = tmp[mat]
            uv = t.loops.layers.uv.active
            xa, xb = x0 + (x1 - x0) * s / pieces, x0 + (x1 - x0) * (s + 1) / pieces
            ta, tb = 1 - 0.03 * s / pieces * 2, 1 - 0.03 * (s + 1) / pieces * 2
            pts = [(xa, shape[i], ta), (xb, shape[i], tb), (xb, shape[j], tb), (xa, shape[j], ta)]
            face = t.faces.new([t.verts.new(at(x, y + sh[1] * k, z + sh[0] * k)) for x, sh, k in pts])
            coords = [(xa, i), (xb, i), (xb, i + 1), (xa, i + 1)]
            for loop, (u, v) in zip(face.loops, coords):
                loop[uv].uv = (u, v * 2 * math.pi * r / n)
    for mat, t in tmp.items():
        b._merge(t, mat, (0, 0, 0), (0, 0, 0))
    for x, k, way in ((x0, 1.0, -1), (x1, 0.94, 1)):
        pts = [at(x, y + v * k, z + u * k) for u, v in shape]
        b.poly(pts if way < 0 else pts[::-1], "HallLogEnd")
        if cut is None:
            for i in range(n):      # the bark round the cut
                (u0, v0), (u1, v1), j = shape[i], shape[(i + 1) % n], k * 0.91
                quad = [at(x + way * 0.003, y + v * m, z + u * m) for u, v, m in ((u0, v0, k), (u1, v1, k), (u1, v1, j), (u0, v0, j))]
                b.poly(quad if way < 0 else quad[::-1], "HallBarkDark")
            for q in (0.62, 0.30):
                c, s = Vector(at(x + way * 0.002, y, z)), []
                for h in range(20):
                    a = 2 * math.pi * h / 20
                    s.append((a, q * r * k))
                for h in range(20):
                    (a0, r0), (a1, _r1) = s[h], s[(h + 1) % 20]
                    quad = [c + Vector((0, -math.cos(a0) * r0, math.sin(a0) * r0)), c + Vector((0, -math.cos(a1) * r0, math.sin(a1) * r0)), c + Vector((0, -math.cos(a1) * r0 * 0.94, math.sin(a1) * r0 * 0.94)), c + Vector((0, -math.cos(a0) * r0 * 0.94, math.sin(a0) * r0 * 0.94))]
                    b.poly(quad if way < 0 else quad[::-1], "SawRing")


def stack(b, x0, x1, z0, z1, layers, thick, seed, mats, sticks=True, bearers=True, ragged=0.05):
    """Boards laid to dry, with laths between the layers. x is along the boards."""
    rng = random.Random(seed)
    y = F
    if bearers:
        for x in (x0 + 0.5, (x0 + x1) / 2, x1 - 0.5):
            bx(b, (x - 0.06, y, z0 - 0.08), (x + 0.06, y + 0.12, z1 + 0.06), "SawPineGrey")
        y += 0.12
    for k in range(layers):
        z = z0 + rng.uniform(-0.012, 0.012)
        while z < z1 - 0.07:
            w = min(rng.choice((0.100, 0.125, 0.125, 0.150)), z1 - z)
            a, c = x0 + rng.uniform(-ragged, ragged), x1 + rng.uniform(-ragged, ragged)
            mat = rng.choice(mats)
            bx(b, (a, y, z), (c, y + thick, z + w - 0.006), mat)
            for x, s in ((a - 0.0012, -1), (c + 0.0012, 1)):
                pts = [at(x, y, z), at(x, y, z + w - 0.006), at(x, y + thick, z + w - 0.006), at(x, y + thick, z)]
                b.poly(pts if s < 0 else pts[::-1], "SawEnd")
            z += w
        y += thick
        if sticks and k < layers - 1:
            for i in range(6):
                x = x0 + 0.12 + (x1 - x0 - 0.24) * i / 5 + rng.uniform(-0.02, 0.02)
                bx(b, (x - 0.02, y, z0 - rng.uniform(0.0, 0.05)), (x + 0.02, y + 0.022, z1 + rng.uniform(0.0, 0.05)), "HallPineFreshB")
            y += 0.022
    return y


def gable(x, inward):
    """The inside of a gable: from the floor up under the roof."""
    mid, w = hall.MIDDLE, 5.12
    top = lambda z: 6.36 - (6.36 - 3.82) * abs(z - mid) / w  # noqa: E731
    pts = [at(x, F - 0.05, IN_BACK - 0.03), at(x, F - 0.05, IN_FRONT), at(x, top(IN_FRONT), IN_FRONT), at(x, 6.36, mid), at(x, top(IN_BACK - 0.03), IN_BACK - 0.03)]
    return pts if inward else pts[::-1]


# ------------------------------------------------------------------------ the house
@model
def sawmill_hall_shell():
    m = kit.Model("SawmillHallShell")
    b = m.root
    rng = random.Random(4)
    a, c, top = hall.OPENING

    # The front wall, round the opening and the windows. Seen from inside, so it looks toward -z.
    def wall(x0, x1, y0, y1):
        b.poly([at(x1, y0, IN_FRONT), at(x0, y0, IN_FRONT), at(x0, y1, IN_FRONT), at(x1, y1, IN_FRONT)], "SawmillBoards")
    high = 3.90
    wall(IN_WEST, a, F - 0.05, high)
    wall(a, c, top, high)
    x = c
    for wx, wy, wide, tall in hall.WINDOWS:
        wall(x, wx - wide / 2, F - 0.05, high)
        wall(wx - wide / 2, wx + wide / 2, F - 0.05, wy - tall / 2)
        wall(wx - wide / 2, wx + wide / 2, wy + tall / 2, high)
        x = wx + wide / 2
        # The hole in the wall is boarded, with a sill that is full of things that died there.
        z0, z1 = IN_FRONT - 0.03, hall.FRONT - 0.01
        for lo, hi in (((wx - wide / 2 - 0.10, wy - tall / 2 - 0.035, z0 - 0.05), (wx + wide / 2 + 0.10, wy - tall / 2, z1)), ((wx - wide / 2 - 0.09, wy + tall / 2, z0), (wx + wide / 2 + 0.09, wy + tall / 2 + 0.09, z1)),
                       ((wx - wide / 2 - 0.09, wy - tall / 2, z0), (wx - wide / 2, wy + tall / 2, z1)), ((wx + wide / 2, wy - tall / 2, z0), (wx + wide / 2 + 0.09, wy + tall / 2, z1))):
            bx(b, lo, hi, "SawPineGrey", 0.002)
        pane = m.part("HallPane%d" % int(wx), weighted=False)
        for s in (-1, 1):
            pane.quad(wide / 2, tall, at(wx + s * wide / 4, wy, hall.FRONT - 0.02), "HallPane", rot=(0, 0, 180))
    wall(x, 34.8, F - 0.05, high)
    wall(34.8, IN_EAST, 2.98, high)
    b.poly(gable(IN_WEST, False), "SawmillBoards")
    b.poly(gable(IN_EAST, True), "SawmillBoards")
    # The roof from below.
    for s in (-1, 1):
        z = hall.MIDDLE + s * 5.12
        pts = [at(IN_WEST - 0.05, 6.36, hall.MIDDLE), at(IN_EAST + 0.05, 6.36, hall.MIDDLE), at(IN_EAST + 0.05, 3.82, z), at(IN_WEST - 0.05, 3.82, z)]
        b.poly(pts if s > 0 else pts[::-1], "SawmillBoards")

    # The back wall, board for board as the outside has it, and the light between them.
    for x0, x1, y0, y1 in hall.back_boards():
        x0, x1 = max(x0, IN_WEST), min(x1, IN_EAST)
        if x1 - x0 < 0.03:
            continue
        b.box((min(y1, 3.9) - y0, 0.024, x1 - x0), at((x0 + x1) / 2, (y0 + min(y1, 3.9)) / 2, hall.BACK + 0.016), rng.choice(BOARDS), rot=(0, 90, 0), bevel=0.0)
    # Roofing sheets over the worst of it, one of them from a sign.
    for x0, x1, y0, y1, turn, mat in ((12.9, 14.6, F, 1.05, 2, "SawRust"), (21.4, 22.6, 0.4, 2.0, -3, "HallDuct"), (31.6, 33.4, F, 0.9, 1, "SawRust")):
        b.box((x1 - x0, 0.004, y1 - y0), at((x0 + x1) / 2, (y0 + y1) / 2, IN_BACK + 0.012), mat, rot=(0, turn, 0), bevel=0.0)

    # Posts and rails. They were hewn for another house, and have the notches still.
    old = "SawPineGrey"
    for x in TRUSSES:
        bx(b, (x - 0.075, F - 0.03, IN_BACK), (x + 0.075, 3.84, IN_BACK + 0.15), old, 0.006)
        if not a < x < c and x < 34.0:
            bx(b, (x - 0.075, F - 0.03, IN_FRONT - 0.15), (x + 0.075, 3.84, IN_FRONT), old, 0.006)
    for y in (0.72, 2.42):
        bx(b, (IN_WEST, y - 0.05, IN_BACK), (IN_EAST, y + 0.05, IN_BACK + 0.10), "SawBoards", 0.004)
        for x0, x1 in ((IN_WEST, a - 0.05), (c + 0.12, 34.78)):
            if y > 2:
                bx(b, (x0, y - 0.05, IN_FRONT - 0.10), (x1, y + 0.05, IN_FRONT), "SawBoards", 0.004)
        bx(b, (IN_WEST, y - 0.05, IN_BACK), (IN_WEST + 0.10, y + 0.05, IN_FRONT), "SawBoards", 0.004)
    for z in (-49.5, -54.4):
        bx(b, (IN_WEST, F, z - 0.07), (IN_WEST + 0.14, 4.2, z + 0.07), old, 0.006)
    bx(b, (IN_WEST, 3.74, IN_BACK), (IN_EAST, 3.90, IN_BACK + 0.15), old, 0.006)
    bx(b, (IN_WEST, 3.74, IN_FRONT - 0.15), (IN_EAST, 3.90, IN_FRONT), old, 0.006)
    # Round the opening: thick, and rounded by logs that have hit it.
    for x in (a - 0.02, c + 0.02):
        s = -1 if x < 15 else 1
        bx(b, (min(x, x + s * 0.17), F - 0.05, IN_FRONT - 0.06), (max(x, x + s * 0.17), top + 0.02, hall.FRONT - 0.03), "SawPineOld", 0.015)
    bx(b, (a - 0.2, top, IN_FRONT - 0.08), (c + 0.2, top + 0.24, hall.FRONT - 0.03), "SawPineOld", 0.010)   # behind the boards, or it shows between the laths
    for x in (a - 0.17, c + 0.17):
        bx(b, (x - 0.02, top + 0.22, IN_FRONT - 0.03), (x + 0.02, 3.76, IN_FRONT), old)

    # Trusses.
    mid = hall.MIDDLE
    for x in TRUSSES:
        w = 0.055
        beam(b, (x, 3.98, IN_BACK), (x, 3.98, IN_FRONT), 2 * w, 0.17, old, 0.006)
        for s in (-1, 1):
            beam(b, (x, 3.86, mid + s * 4.98), (x, 6.26, mid + s * 0.04), 2 * w, 0.15, old, 0.004)
            beam(b, (x, 4.06, mid + s * 0.10), (x, 5.12, mid + s * 2.24), 0.09, 0.11, "SawBoards", 0.003)
            # An iron plate with bolts where they meet.
            bx(b, (x - w - 0.006, 3.90, mid + s * 4.62 - 0.14), (x + w + 0.006, 4.16, mid + s * 4.62 + 0.14), "SawIron")
        beam(b, (x, 4.02, mid), (x, 6.30, mid), 0.12, 0.12, old, 0.004)
    # Laths that keep them upright, and the ridge.
    for z, y in ((mid, 6.20), (mid - 2.4, 5.14), (mid + 2.4, 5.14)):
        bx(b, (IN_WEST, y - 0.05, z - 0.04), (IN_EAST, y + 0.05, z + 0.04), "SawBoards")
    # Posts in the middle, behind the track.
    for x in (16.2, 23.5, 30.7):
        bx(b, (x - 0.09, F, -52.79), (x + 0.09, 3.90, -52.61), "SawPineOld", 0.010)
        bx(b, (x - 0.14, F, -52.84), (x + 0.14, F + 0.16, -52.56), "SawmillBoards", 0.006)
        for s in (-1, 1):
            beam(b, (x, 3.05, -52.70 + s * 0.06), (x, 3.88, -52.70 + s * 0.80), 0.09, 0.10, old, 0.004)

    # The landing behind the strips, and two steps down into the hall.
    for i in range(6):
        z = -49.42 - 0.155 * i
        bx(b, (35.02, -0.045, z - 0.148), (36.88, 0.0, z), ("SawPineOld", "SawPineGrey", "SawPineRubbed")[(i * 2) % 3], 0.004)
    for x in (35.10, 36.80):
        bx(b, (x - 0.04, F, -50.32), (x + 0.04, -0.045, -49.42), old, 0.003)
    for k, y in enumerate((-0.17, -0.335)):
        z = -50.36 - 0.30 * k
        bx(b, (35.06, y - 0.045, z - 0.31), (36.84, y, z + 0.02), "SawPineRubbed", 0.006)
        for x in (35.12, 36.78):
            bx(b, (x - 0.03, F, z - 0.27), (x + 0.03, y - 0.045, z), old)
    bx(b, (35.10, F, -50.36), (36.80, -0.045, -50.33), "SawBoards")
    for x in (35.03, 36.87):
        for z in (-49.47, -50.30):
            bx(b, (x - 0.045, F, z - 0.045), (x + 0.045, 1.0, z + 0.045), old, 0.005)
        bx(b, (x - 0.05, 0.96, -50.38), (x + 0.05, 1.01, -49.42), "SawPineRubbed", 0.008)
        bx(b, (x - 0.02, 0.44, -50.32), (x + 0.02, 0.56, -49.44), old, 0.003)
    # Over the little room by the door: a loft where things are put that may come in handy.
    y = 3.0
    for k in range(9):
        z = -47.35 - 0.21 * k
        bx(b, (33.9 + 0.3 * (k % 3), y + 0.03 * (k % 2), z - 0.09), (37.2, y + 0.05 + 0.03 * (k % 2), z + 0.09), rng.choice(("SawPineOld", "HallPineFreshB", "SawPineGrey")))
    round_(b, (35.0, y + 0.42, -48.2), (35.0, y + 0.42, -48.45), 0.33, "TyreRubber", 26, 0.03)
    round_(b, (35.0, y + 0.42, -48.19), (35.0, y + 0.42, -48.46), 0.19, "SawRust", 18)
    bx(b, (36.0, y + 0.09, -48.9), (36.7, y + 0.50, -48.3), "CrateRed", 0.012)
    save(m, "sawmill_hall_shell")


# ------------------------------------------------------------------------ the saw
def blade(b, x, y, z, r, teeth, face="z", thick=0.005, start=0.0, flange=True):
    """A circular blade that stands in the plane of the wall (z) or hangs on one across (x). Every tooth is there."""
    def p(u, v, w):
        return at(x + u, y + v, z + w) if face == "z" else at(x + w, y + v, z - u)
    rim, back = [], []
    for k in range(teeth):
        a = start + 2 * math.pi * k / teeth
        s = 2 * math.pi / teeth
        for t, rr in ((0.0, 1.0), (0.10, 0.925), (0.34, 0.905), (0.62, 0.945), (0.97, 0.985)):
            rim.append((r * rr * math.cos(a + s * t), r * rr * math.sin(a + s * t)))
    inner = [(0.80 * r * math.cos(2 * math.pi * k / len(rim) + start), 0.80 * r * math.sin(2 * math.pi * k / len(rim) + start)) for k in range(len(rim))]
    for w, front in ((thick / 2, True), (-thick / 2, False)):
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        vo, vi = [tmp.verts.new(p(u, v, w)) for u, v in rim], [tmp.verts.new(p(u, v, w)) for u, v in inner]
        n = len(rim)
        for i in range(n):
            j = (i + 1) % n
            q = [vi[i], vo[i], vo[j], vi[j]]
            tmp.faces.new(q if front else q[::-1])
        tmp.faces.new(vi if front else vi[::-1])
        for f in tmp.faces:
            f.normal_update()
        b._merge(tmp, "HallBlade" if flange else "HallBladeOld", (0, 0, 0), (0, 0, 0))
    for i in range(len(rim)):
        (u0, v0), (u1, v1) = rim[i], rim[(i + 1) % len(rim)]
        b.poly([p(u0, v0, thick / 2), p(u0, v0, -thick / 2), p(u1, v1, -thick / 2), p(u1, v1, thick / 2)], "HallTooth")
    if flange:
        for s in (-1, 1):
            q = p(0, 0, s * thick / 2), p(0, 0, s * (thick / 2 + 0.022))
            aa, cc = Vector(q[0]), Vector(q[1])
            old, b.xform = b.xform, Matrix.Translation(aa) @ (cc - aa).to_track_quat("Z", "Y").to_matrix().to_4x4()
            b.lathe([(0.105, 0.0), (0.105, 0.014), (0.090, 0.022), (0.048, 0.022), (0.048, 0.050), (0, 0.050)], "SawIron", segs=28)
            for k in range(6):
                a = k * math.pi / 3
                b.cyl(0.010, 0.012, (0.072 * math.cos(a), 0.072 * math.sin(a), 0.020), "SawIron", segs=6)
            b.xform = old


@model
def sawmill_hall_saw():
    m = kit.Model("SawmillHallSaw")
    b = m.root
    g, d, iron = "HallGreen", "HallGreenDark", "SawIron"
    bxm, bym, bzm = BLADE

    # The beams the logs roll in on, from the table outside.
    for x in (14.05, 16.65):
        bx(b, (x - 0.06, 0.30, -49.86), (x + 0.06, 0.46, hall.FRONT), g, 0.004)
        for z in (-47.6, -49.6):
            bx(b, (x - 0.07, F, z - 0.07), (x + 0.07, 0.30, z + 0.07), d, 0.004)
            bx(b, (x - 0.13, F, z - 0.13), (x + 0.13, F + 0.012, z + 0.13), d)
        # The arm that lets them go one at a time.
        beam(b, (x + 0.12, 0.28, -49.62), (x + 0.12, 0.60, -49.84), 0.020, 0.07, "HallOrange", 0.003)
        bx(b, (x + 0.10, 0.22, -49.76), (x + 0.14, 0.32, -49.45), "HallOrange", 0.003)
    round_(b, (13.7, 0.26, -49.60), (17.1, 0.26, -49.60), 0.022, "HallRail", 10)
    bx(b, (14.05, -0.08, -47.63), (16.65, 0.0, -47.57), d, 0.003)
    bx(b, (14.05, -0.08, -49.63), (16.65, 0.0, -49.57), d, 0.003)
    for z, r, x0, x1, seed in ((-49.63, 0.150, 13.42, 17.30, 1), (-49.28, 0.170, 13.55, 17.22, 2), (-48.05, 0.140, 13.40, 17.05, 3)):
        log(b, x0, x1, 0.46 + r, z, r, seed)

    # The track, on legs, and a wire that pulls the carriage back and forth.
    for z in (-50.55, -51.25):
        bx(b, (12.3, -0.24, z - 0.05), (23.7, -0.12, z + 0.05), d, 0.004)
        bx(b, (12.3, -0.12, z - 0.016), (23.7, -0.075, z + 0.016), "HallRail", 0.004)
    for i in range(8):
        x = 12.55 + 1.555 * i
        for z in (-50.55, -51.25):
            bx(b, (x - 0.045, F, z - 0.045), (x + 0.045, -0.24, z + 0.045), d, 0.003)
        bx(b, (x - 0.04, -0.34, -51.25), (x + 0.04, -0.27, -50.55), d)
    for x in (12.33, 23.67):
        bx(b, (x - 0.04, -0.12, -51.32), (x + 0.04, 0.12, -50.48), "HallYellow", 0.005)
        for z in (-50.75, -51.05):
            round_(b, (x, 0.02, z), (x + (0.16 if x < 15 else -0.16), 0.02, z), 0.045, "RubberBlack", 12, 0.01)
    round_(b, (12.7, -0.16, -50.90), (23.4, -0.16, -50.90), 0.006, iron, 6)
    turned(b, (12.95, -0.16, -51.10), (12.95, -0.16, -50.70), [(0.0, 0), (0.17, 0), (0.17, 0.02), (0.12, 0.03), (0.12, 0.37), (0.17, 0.38), (0.17, 0.40), (0, 0.40)], iron)
    bx(b, (12.72, F, -51.86), (13.18, -0.02, -51.42), "HallMotor", 0.02)
    round_(b, (12.95, -0.16, -51.42), (12.95, -0.16, -51.10), 0.030, "HallRail", 12)

    # The carriage: it has stopped short of the blade, where it is loaded.
    c0, c1 = 13.30, 17.30
    for z in (-50.56, -51.24):
        bx(b, (c0, 0.02, z - 0.055), (c1, 0.14, z + 0.055), g, 0.006)
        for x in (c0 + 0.35, c1 - 0.35):
            turned(b, (x, 0.02, z - 0.035), (x, 0.02, z + 0.035), [(0, 0), (0.105, 0), (0.105, 0.012), (0.094, 0.016), (0.094, 0.07), (0, 0.07)], "HallRail", 20)
    for x in (c0 + 0.06, 15.3, c1 - 0.06):
        bx(b, (x - 0.05, 0.03, -51.24), (x + 0.05, 0.12, -50.56), d, 0.004)
    for k, x in enumerate((13.85, 15.30, 16.75)):
        bx(b, (x - 0.09, 0.14, -51.34), (x + 0.09, 0.20, -50.34), iron, 0.005)
        bx(b, (x - 0.065, 0.20, -50.92), (x + 0.065, 0.80, -50.72), g, 0.010)       # the knee the log stands against
        bx(b, (x - 0.065, 0.20, -51.16), (x + 0.065, 0.30, -50.90), g, 0.008)
        beam(b, (x, 0.74, -50.92), (x, 0.28, -51.14), 0.05, 0.05, g, 0.004)
        bx(b, (x - 0.010, 0.20, -50.72), (x + 0.010, 0.78, -50.714), "HallRail")
        # The hook that is knocked down into the log, with a handle that has been held.
        round_(b, (x - 0.085, 0.30, -50.82), (x - 0.085, 1.02, -50.82), 0.014, "HallRail", 10)
        bx(b, (x - 0.115, 0.56, -50.84), (x - 0.055, 0.61, -50.50), "HallOrange", 0.005)
        beam(b, (x - 0.085, 0.60, -50.51), (x - 0.085, 0.50, -50.53), 0.016, 0.03, "HallRail")
        beam(b, (x - 0.085, 0.60, -50.80), (x - 0.02, 0.86, -51.02), 0.022, 0.022, "SawRust", 0.004)
        # Millimetres, on a brass strip.
        bx(b, (x + 0.075, 0.20, -51.30), (x + 0.088, 0.206, -50.40), "SawBrass")
    round_(b, (13.4, 0.25, -51.22), (17.2, 0.25, -51.22), 0.018, "HallRail", 10)
    turned(b, (17.10, 0.25, -51.22), (17.14, 0.25, -51.22), [(0.21, 0), (0.225, 0.008), (0.225, 0.026), (0.21, 0.034), (0.20, 0.026), (0.20, 0.008), (0.21, 0)], iron, 28)
    for k in range(4):
        a = k * math.pi / 4 + 0.3
        round_(b, (17.12, 0.25 + 0.21 * math.sin(a), -51.22 + 0.21 * math.cos(a)), (17.12, 0.25 - 0.21 * math.sin(a), -51.22 - 0.21 * math.cos(a)), 0.009, iron, 6)
    # On it a log with one side off. It is for the morning.
    log(b, 13.42, 17.22, 0.355, -50.535, 0.18, 9, cut=0.115)

    # The bench round the blade: open at the front, because the plate stands beside it until somebody sweeps.
    x0, x1, z0, z1 = 17.62, 19.22, -50.32, -49.62
    for x in (x0, x1):
        for z in (z0 + 0.04, z1 - 0.04):
            bx(b, (x - 0.045, F, z - 0.045), (x + 0.045, 0.16, z + 0.045), g, 0.005)
            bx(b, (x - 0.09, F, z - 0.09), (x + 0.09, F + 0.014, z + 0.09), d)
    for z in (z0 + 0.04, z1 - 0.04):
        bx(b, (x0, 0.08, z - 0.035), (x1, 0.16, z + 0.035), g, 0.004)
        bx(b, (x0, F + 0.10, z - 0.03), (x1, F + 0.17, z + 0.03), d, 0.003)
    for x in (x0, x1):
        bx(b, (x - 0.035, 0.08, z0), (x + 0.035, 0.16, z1), g, 0.004)
    bx(b, (x0 - 0.05, 0.16, bzm + 0.035), (x1 + 0.05, 0.185, z1 + 0.03), "HallRail", 0.004)      # the plate the board slides on
    bx(b, (x1 - 0.42, F + 0.18, z1 - 0.012), (x1 - 0.03, 0.08, z1 - 0.004), g)                      # half of the front is shut
    # The other half of it, that leans on the leg.
    b.box((0.98, 0.004, 0.50), at(18.86, F + 0.250, z1 + 0.046), g, rot=(9, 0, 0), bevel=0.0)
    b.box((0.16, 0.012, 0.022), at(18.86, F + 0.40, z1 + 0.043), iron, rot=(9, 0, 0), bevel=0.003)
    blade(b, bxm, bym, bzm, BLADE_R, 46, start=0.05)
    round_(b, (bxm, bym, bzm - 0.10), (bxm, bym, -49.52), 0.032, "HallRail", 16)
    for z in (-50.02, -49.68):
        bx(b, (bxm - 0.13, bym - 0.09, z - 0.05), (bxm + 0.13, bym - 0.02, z + 0.05), d, 0.006)
        turned(b, (bxm, bym, z - 0.045), (bxm, bym, z + 0.045), [(0.032, 0), (0.075, 0.004), (0.080, 0.02), (0.080, 0.07), (0.075, 0.086), (0.032, 0.09)], g, 20)
    # The knife that keeps the cut open behind the blade.
    ring = [(0.655 * math.cos(t), 0.655 * math.sin(t)) for t in [math.radians(v) for v in range(8, 62, 6)]]
    ring += [(0.76 * math.cos(t), 0.72 * math.sin(t)) for t in [math.radians(v) for v in range(58, 2, -8)]]
    for w, way in ((0.0025, 1), (-0.0025, -1)):
        pts = [at(bxm + u, bym + v, bzm + w) for u, v in ring]
        b.poly(pts if way > 0 else pts[::-1], "HallRail")
    # The hood, swung up out of the way on its arm.
    bx(b, (19.30, F, -50.28), (19.42, 1.86, -50.16), d, 0.006)
    beam(b, (19.36, 1.80, -50.22), (18.62, 1.52, -50.22), 0.06, 0.06, d, 0.005)
    beam(b, (19.36, 1.30, -50.22), (18.95, 1.62, -50.22), 0.035, 0.035, d, 0.004)
    old, b.xform = b.xform, Matrix.Translation(at(18.40, 1.36, bzm)) @ Matrix.Rotation(math.radians(-17), 4, "Y")
    arc = [(-0.56, 0.0)] + [(0.60 * math.cos(math.radians(t)) - 0.0, 0.32 * math.sin(math.radians(t))) for t in range(168, 8, -16)] + [(0.60, 0.0)]
    for y, way in ((-0.06, 1), (0.06, -1)):
        pts = [(u, y, v) for u, v in arc]
        b.poly(pts[::-1] if way > 0 else pts, "HallOrange")
        b.poly([(u, y - 0.004 * way * -1, v) for u, v in (pts and [(p[0], p[2]) for p in pts])][::1 if way > 0 else -1], "HallOrange")
    for (u0, v0), (u1, v1) in zip(arc[:-1], arc[1:]):
        for flip in (1, -1):
            b.poly([(u0, -0.06, v0), (u1, -0.06, v1), (u1, 0.06, v1), (u0, 0.06, v0)][::flip], "HallOrange")
    b.xform = old

    # What turns it: 45 kW, under the rollers, and four belts.
    turned(b, (20.32, -0.19, -50.12), (20.32, -0.19, -49.62), [(0, 0), (0.15, 0), (0.19, 0.03), (0.20, 0.06), (0.20, 0.42), (0.19, 0.46), (0.10, 0.50), (0, 0.50)], "HallMotor", 28)
    for k in range(20):
        a = 2 * math.pi * k / 20
        y, z = -0.19 + 0.205 * math.sin(a), 0.205 * math.cos(a)
        beam(b, (20.32 + z, y, -50.05), (20.32 + z, y, -49.72), 0.008, 0.018, "HallMotor", roll=a)
    bx(b, (20.10, F, -50.10), (20.54, -0.36, -49.66), "HallMotor", 0.006)
    bx(b, (20.42, -0.02, -49.98), (20.62, 0.08, -49.78), "HallMotor", 0.010)
    for (x, y, r) in ((bxm, bym, 0.15), (20.32, -0.19, 0.12)):
        turned(b, (x, y, -49.61), (x, y, -49.51), [(0, 0), (r, 0), (r, 0.10), (r * 0.7, 0.10), (r * 0.6, 0.06), (0, 0.06)], iron, 24)
    for k in range(4):
        z = -49.595 + 0.024 * k
        for s, r0, r1 in ((1, 0.152, 0.122), (-1, 0.152, 0.122)):
            beam(b, (bxm + 0.02, bym + s * r0, z), (20.30, -0.19 + s * r1, z), 0.014, 0.010, "RubberBlack")
    bx(b, (18.62, -0.36, -49.47), (20.52, -0.30, -49.44), "HallYellow", 0.003)
    bx(b, (18.62, 0.04, -49.47), (20.52, 0.10, -49.44), "HallYellow", 0.003)
    for i in range(20):
        x = 18.65 + 0.0975 * i
        bx(b, (x - 0.004, -0.32, -49.460), (x + 0.004, 0.06, -49.452), "HallYellow")
    for i in range(4):
        y = -0.24 + 0.08 * i
        bx(b, (18.64, y - 0.004, -49.464), (20.50, y + 0.004, -49.456), "HallYellow")

    # The table the board goes on along: rollers, and what was last on it.
    t0, t1 = 19.30, 24.15
    for z in (-50.18, -49.60):
        bx(b, (t0, 0.03, z - 0.025), (t1, 0.17, z + 0.025), g, 0.004)
        for x in (19.75, 21.2, 22.7, 24.05):
            bx(b, (x - 0.035, F, z - 0.03), (x + 0.035, 0.03, z + 0.03), d, 0.003)
    for i in range(12):
        x = t0 + 0.22 + 0.40 * i
        turned(b, (x, 0.150, -50.15), (x, 0.150, -49.63), [(0, 0), (0.012, 0.0), (0.012, 0.01), (0.045, 0.012), (0.045, 0.508), (0.012, 0.51), (0.012, 0.52), (0, 0.52)], "HallRail", 14)
    for lo, hi, mat, turn in (((20.1, 0.196, -50.06), (23.75, 0.221, -49.88), "HallPineFresh", 0.3), ((20.55, 0.196, -49.84), (24.1, 0.221, -49.68), "HallPineFreshB", -0.6)):
        b.box((hi[0] - lo[0], hi[2] - lo[2], 0.025), at((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2), mat, rot=(0, 0, turn), bevel=0.0)
        for s in (-1, 1):   # the bark is still on its edges
            z = lo[2] if s < 0 else hi[2]
            b.box((hi[0] - lo[0], 0.006, 0.022), at((lo[0] + hi[0]) / 2, 0.2075, z + s * 0.003), "SawBark", rot=(0, 0, turn), bevel=0.0)
    save(m, "sawmill_hall_saw")


# ------------------------------------------------------------------------ edger, slabs, stacks
@model
def sawmill_hall_edger():
    m = kit.Model("SawmillHallEdger")
    b = m.root
    rng = random.Random(12)
    g, d = "HallGrey", "HallGreenDark"
    # Its own table before it, of planks worn round by boards.
    for i in range(6):
        z = -50.52 + 0.17 * i
        bx(b, (24.25, 0.16, z), (25.02, 0.20, z + 0.16), "SawPineRubbed", 0.006)
    for x in (24.35, 24.95):
        bx(b, (x - 0.04, F, -50.46), (x + 0.04, 0.16, -50.38), d, 0.003)
        bx(b, (x - 0.04, F, -49.68), (x + 0.04, 0.16, -49.60), d, 0.003)
        bx(b, (x - 0.03, 0.08, -50.46), (x + 0.03, 0.16, -49.60), d, 0.003)
    # The fence with a rule, and the wheel that moves the other blade.
    bx(b, (24.30, 0.20, -50.50), (25.02, 0.26, -50.46), "HallRail", 0.003)
    rounded(b, (1.36, 1.10, 0.62), at(25.72, -0.19, -50.05), g, r=0.03)
    rounded(b, (1.26, 1.04, 0.42), at(25.72, 0.46, -50.05), "HallOrange", r=0.07)
    bx(b, (25.02, 0.13, -50.50), (25.06, 0.30, -49.60), "PortCavity")
    bx(b, (26.36, 0.13, -50.50), (26.42, 0.30, -49.60), "PortCavity")
    for i in range(7):      # a curtain of steel tongues in the mouth, that stops what flies back
        z = -50.44 + 0.125 * i
        bx(b, (25.00, 0.20, z), (25.012, 0.33, z + 0.11), "HallRail", 0.002)
    turned(b, (25.40, 0.36, -49.58), (25.40, 0.36, -49.38), [(0, 0), (0.022, 0), (0.022, 0.18), (0, 0.18)], "SawIron", 12)
    turned(b, (25.40, 0.36, -49.42), (25.40, 0.36, -49.39), [(0.145, 0), (0.160, 0.008), (0.160, 0.022), (0.145, 0.030), (0.135, 0.022), (0.135, 0.008), (0.145, 0)], "SawIron", 26)
    for k in range(3):
        a = k * math.pi / 3
        round_(b, (25.40 + 0.146 * math.cos(a), 0.36 + 0.146 * math.sin(a), -49.405), (25.40 - 0.146 * math.cos(a), 0.36 - 0.146 * math.sin(a), -49.405), 0.008, "SawIron", 6)
    round_(b, (25.40 + 0.10, 0.36 + 0.10, -49.40), (25.50, 0.46, -49.33), 0.013, "SawPineRubbed", 10, 0.004)
    bx(b, (25.72, 0.02, -49.505), (26.02, 0.20, -49.490), "SawBinderBlack", 0.003)
    # After it: open rollers on two rails.
    for z in (-50.40, -49.72):
        bx(b, (26.42, 0.03, z - 0.02), (30.45, 0.15, z + 0.02), d, 0.003)
        for x in (27.2, 28.8, 30.3):
            bx(b, (x - 0.03, F, z - 0.025), (x + 0.03, 0.03, z + 0.025), d, 0.003)
    for i in range(10):
        x = 26.64 + 0.41 * i
        turned(b, (x, 0.155, -50.38), (x, 0.155, -49.74), [(0, 0), (0.040, 0.004), (0.040, 0.636), (0, 0.64)], "HallRail", 12)
    for z, x0, x1 in ((-50.28, 26.7, 30.3), (-50.13, 26.95, 30.55), (-49.99, 26.6, 30.2)):
        bx(b, (x0, 0.196, z), (x1, 0.221, z + 0.125), rng.choice(("HallPineFresh", "HallPineFreshB")))
    # The edgings go over the back into a cradle of iron, and are sawn up for the stove.
    for x in (26.9, 28.4):
        for z in (-52.02, -51.18):
            beam(b, (x, F, z), (x, 0.42, z + (0.06 if z > -51.5 else -0.06)), 0.05, 0.05, "SawRust", 0.004)
        bx(b, (x - 0.03, F + 0.02, -52.02), (x + 0.03, F + 0.07, -51.18), "SawRust")
    for i in range(95):
        k = i / 95
        y = F + 0.10 + 0.60 * k + rng.uniform(-0.02, 0.02)
        z = rng.uniform(-51.94, -51.26)
        w, t = rng.uniform(0.018, 0.060), rng.uniform(0.020, 0.027)
        x, l = 27.65 + rng.uniform(-0.35, 0.35), rng.uniform(2.7, 3.7)
        mat = rng.choice(("HallPineFresh", "HallPineFreshB", "SawPineOld"))
        turn = (0, rng.uniform(-1.2, 1.2), rng.uniform(-4, 4))
        b.box((l, w, t), at(x, y, z), mat, rot=turn, bevel=0.0)
        b.box((l, 0.004, t * 0.9), at(x, y, z + w / 2 + 0.002), "SawBark", rot=turn, bevel=0.0)
    # Slabs, the outsides of logs, in a heap behind the track.
    for i in range(30):
        layer = i // 8
        r, l = rng.uniform(0.09, 0.15), rng.uniform(2.9, 3.9)
        z = -52.45 + 0.17 * (i % 8) - 0.70 + rng.uniform(-0.03, 0.03) + 0.07 * layer
        x = 20.9 + rng.uniform(-0.25, 0.25)
        up = i % 3 != 0
        old, b.xform = b.xform, Matrix.Translation(at(x, F + 0.035 + 0.068 * layer + rng.uniform(0, 0.018), z)) @ Matrix.Rotation(math.radians(rng.uniform(-3, 3)), 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(-9, 9) + (0 if up else 180)), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Y")
        # Its flat side down: a slice off a round.
        arc = [(-(0.055 * math.sin(math.pi * t / 6)), -r + 2 * r * t / 6) for t in range(7)]
        for (ax, ay), (cx, cy) in zip(arc[:-1], arc[1:]):
            b.poly([(ax, ay, -l / 2), (cx, cy, -l / 2), (cx, cy, l / 2), (ax, ay, l / 2)][::-1], "SawBark")
        b.poly([(0, -r, -l / 2), (0, r, -l / 2), (0, r, l / 2), (0, -r, l / 2)], "HallPineFreshB")
        for s in (-1, 1):
            b.poly([(u, v, s * l / 2) for u, v in arc][::-s], "SawEnd")
        b.xform = old
    # Stacks that wait to be carried out. One is done, one is being built, one is bundled for somebody.
    fresh = ("HallPineFresh", "HallPineFreshB", "HallPineFresh")
    stack(b, 26.3, 31.2, -56.45, -55.35, 17, 0.025, 1, fresh)
    top = stack(b, 28.2, 33.1, -48.32, -47.35, 9, 0.032, 2, fresh, ragged=0.08)
    bx(b, (31.2, top, -48.3), (31.245, top + 0.020, -47.3), "HallPineFreshB")
    stack(b, 19.6, 23.4, -56.42, -55.62, 9, 0.045, 3, ("HallPineFreshB", "SawPineOld"), sticks=False)
    for x in (20.3, 22.7):
        bx(b, (x - 0.008, F + 0.12, -56.43), (x + 0.008, F + 0.527, -56.42), "BlackPlastic")
        bx(b, (x - 0.008, F + 0.525, -56.43), (x + 0.008, F + 0.529, -55.60), "BlackPlastic")
        bx(b, (x - 0.008, F + 0.10, -55.61), (x + 0.008, F + 0.528, -55.60), "BlackPlastic")
    # A bundle of laths against the wall.
    for i in range(16):
        x = 32.35 + 0.052 * (i % 8) + rng.uniform(-0.01, 0.01)
        beam(b, (x, F, -56.35 + 0.05 * (i // 8)), (x + rng.uniform(-0.12, 0.12), F + rng.uniform(2.3, 2.9), -56.80 + 0.05 * (i // 8)), 0.045, 0.024, rng.choice(fresh))
    m.marker("Label_Rule", at(25.87, 0.11, -49.488), rot=(0, 0, 0))
    save(m, "sawmill_hall_edger")


# ------------------------------------------------------------------------ pipes
@model
def sawmill_hall_pipes():
    m = kit.Model("SawmillHallPipes")
    b = m.root
    t = "HallDuct"
    px, py = hall.PIPE

    def joints(points, r, every=1.45):
        """The rims where one length of pipe is riveted to the next."""
        for p, q in zip(points[:-1], points[1:]):
            a, c = Vector(p), Vector(q)
            n = int((c - a).length / every)
            for k in range(1, n + 1):
                s = a + (c - a) * (k / (n + 1))
                w = (c - a).normalized() * 0.02
                round_(b, tuple(s - w), tuple(s + w), r + 0.007, t, 18, 0.004)
    # Round the lower half of the big blade stands a trough of tin, open at the top, and there the dust is drawn away.
    z0, z1, end, low = -50.48, -50.14, 19.00, (-0.36, -50.415)
    side = [(17.70, -0.04), (17.70, -0.22), (17.95, F), (end, F), (end, -0.04)]
    for z, way in ((z0, -1), (z1, 1)):
        pts = [at(x, y, z) for x, y in side]
        b.poly(pts, t)
        b.poly(pts[::-1], t)
        bx(b, (17.69, -0.052, z - 0.008), (end + 0.01, -0.036, z + 0.008), t, 0.002)     # its edge is folded
        for x in (18.02, 18.70):
            bx(b, (x - 0.012, F, z + way * 0.001), (x + 0.012, -0.05, z + way * 0.010), t, 0.002)
    for (xa, ya), (xb, yb) in zip(side[:-1], side[1:]):
        pts = [at(xa, ya, z0), at(xb, yb, z0), at(xb, yb, z1), at(xa, ya, z1)]
        b.poly(pts, t)
        b.poly(pts[::-1], t)
    for x in (17.70, end):
        bx(b, (x - 0.008, -0.052, z0), (x + 0.008, -0.036, z1), t, 0.002)
    grid(b, [[at(x, y, z) for x, y in ((17.82, -0.34), (17.98, F + 0.05), (18.35, F + 0.02), (18.75, F + 0.045), (end - 0.004, F + 0.10))] for z in (z0 + 0.004, -50.31, z1 - 0.004)], "Sawdust", both=True)
    # From there between the track and the table, behind the motor, under the rollers, up, and over the heads.
    under = [(end - 0.01, *low), (21.55, *low), (21.55, low[0], -49.36), (21.55, 0.02, -49.36)]
    run(b, under, 0.08, t, 0.18, 18)
    round_(b, (end, *low), (end + 0.022, *low), 0.094, t, 18, 0.004)
    for x in (19.95, 20.95):
        round_(b, (x - 0.02, *low), (x + 0.02, *low), 0.086, t, 18, 0.003)
    turned(b, (21.55, -0.04, -49.36), (21.55, 0.08, -49.36), [(0.08, 0), (0.088, 0.002), (0.106, 0.10), (0.106, 0.12), (0.098, 0.12)], t, 18)
    main = [(21.55, 0.06, -49.36), (21.55, 3.00, -49.36), (23.75, 3.00, -48.20), (px - 0.30, 3.0, -47.72), (px - 0.30, 2.62, -47.62)]
    run(b, main, 0.10, t, 0.20, 18)
    joints(main[:3], 0.10)
    # From the edger, up, and in to the other.
    second = [(25.75, 0.62, -50.05), (25.75, 3.22, -50.05), (24.70, 3.22, -49.0), (px - 0.06, 3.02, -47.95)]
    run(b, second, 0.075, t, 0.20, 16)
    joints(second[:2], 0.075, 0.9)
    for p in ((21.55, 1.55, -49.36),):
        round_(b, (p[0], p[1] - 0.02, p[2]), (p[0], p[1] + 0.02, p[2]), 0.108, "HallYellow", 18)
    # Hung in wire from the beams.
    for x, y, z in ((23.5, 3.0, -48.34),):
        round_(b, (x, y, z), (x, 3.92, z), 0.003, "SawIron", 5)
        round_(b, (x + 0.02, y - 0.10, z), (x + 0.02, y + 0.10, z), 0.109, "SawIron", 16)
    # The fan, on two irons on the wall. Its house is a snail.
    cx, cy, z0, z1 = px - 0.02, 2.36, -47.62, -47.30
    snail = []
    for k in range(28):
        a = math.radians(-90 + 360 * k / 28)
        r = 0.27 + 0.13 * k / 28
        snail.append((cx - r * math.cos(a), cy + r * math.sin(a)))
    snail.append((cx + 0.17, cy - 0.10))
    out_line = [p for p in snail if not (p[0] > cx and p[1] > cy)] if False else snail
    for z, way in ((z0, -1), (z1, 1)):
        pts = [at(x, y, z) for x, y in out_line]
        b.poly(pts if way < 0 else pts[::-1], "HallGreen")
        b.poly(pts[::-1] if way < 0 else pts, "HallGreen")
    n = len(out_line)
    for i in range(n):
        (x0, y0), (x1, y1) = out_line[i], out_line[(i + 1) % n]
        for flip in (1, -1):
            b.poly([at(x0, y0, z0), at(x1, y1, z0), at(x1, y1, z1), at(x0, y0, z1)][::flip], "HallGreen")
    round_(b, (px - 0.30, 2.64, z0 - 0.02), (cx - 0.05, 2.36, z0 - 0.02), 0.09, t, 16)
    turned(b, (cx, cy, z0 - 0.06), (cx, cy, z0 + 0.02), [(0, 0), (0.15, 0), (0.16, 0.01), (0.16, 0.08)], t, 24)
    turned(b, (cx, cy, z1), (cx, cy, z1 + 0.27), [(0.10, 0), (0.12, 0.02), (0.12, 0.24), (0.08, 0.27), (0, 0.27)], "HallMotor", 22)
    for s in (-1, 1):
        bx(b, (cx + s * 0.26 - 0.025, 1.92, -47.68), (cx + s * 0.26 + 0.025, 1.97, IN_FRONT), "SawIron", 0.003)
        beam(b, (cx + s * 0.26, 1.94, -47.64), (cx + s * 0.26, 1.50, IN_FRONT - 0.01), 0.04, 0.04, "SawIron", 0.003)
    bx(b, (cx - 0.34, 1.97, -47.66), (cx + 0.34, 2.02, -47.04), "SawPineGrey", 0.004)
    # Out through the wall, to the heap.
    out = [(px + 0.18, 2.42, -47.46), (px + 0.18, 2.80, -47.46), (px, py, -47.30), (px, py, hall.FRONT - 0.18)]
    run(b, out, 0.155, t, 0.12, 20)
    b.lathe([(0.155, 0.0), (0.24, 0.002), (0.24, 0.008), (0.155, 0.010)], t, loc=at(px, py, IN_FRONT - 0.004), rot=(90, 0, 0), segs=24)
    save(m, "sawmill_hall_pipes")


# ------------------------------------------------------------------------ electricity
@model
def sawmill_hall_electric():
    """In from the ground to the main switch, from there to the box with the contactors, and out: in pipes cast in the floor to the machines,
    along the wall plate and the trusses to the lamps. The lads who built it had more pipe than patience."""
    m = kit.Model("SawmillHallElectric")
    b = m.root
    zinc, white, black = "BareZinc", "ConduitWhite", "RubberBlack"

    def lead(name, points, r, mat=black, bend=0.05):
        """A cable through these points with round corners, written down for the test. Both ends have to be in a hole."""
        pts = [Vector(p) for p in points]
        path = [pts[0]]
        for p, q, n in zip(pts, pts[1:], pts[2:]):
            cut = min(bend, (q - p).length * 0.45, (n - q).length * 0.45)
            a, c = q + (p - q).normalized() * cut, q + (n - q).normalized() * cut
            path += [a * (1 - t) ** 2 + q * 2 * t * (1 - t) + c * t * t for t in (0, 0.2, 0.4, 0.6, 0.8, 1)]
        path.append(pts[-1])
        b.tube([at(*p) for p in path], r, mat, segs=8, smooth=False, lead=name)

    def gland(p, way, r):
        """Where a cable goes in: a nut with a dark hole in it. `way` is out of the box."""
        q = tuple(p[i] + way[i] * 0.010 for i in range(3))
        turned(b, p, q, [(0, 0), (r + 0.007, 0), (r + 0.007, 0.007), (r + 0.004, 0.010), (0, 0.010)], "BlackPlastic", 10)
        axis = [i for i in range(3) if way[i]][0]
        turn = {0: (0, 0, 90), 1: (-90, 0, 0), 2: (0, 0, 180)}[axis]
        m.marker("Bore_%03d_%03d_%d" % (round((r + 0.004) * 10000), 160, len(m.markers)), at(*q), rot=turn)

    def stub(x, z, r):
        """The end of a pipe that is cast in the floor."""
        round_(b, (x, F - 0.02, z), (x, F + 0.090, z), 0.019, zinc, 14, 0.002)
        gland((x, F + 0.090, z), (0, 1, 0), r)

    # What comes from the road, out of the floor. Next to the switch: the contactors.
    round_(b, (21.60, F - 0.02, -47.06), (21.60, 0.872, -47.06), 0.024, zinc, 16)
    bx(b, (21.74, 0.83, -47.16), (22.02, 1.37, IN_FRONT), "HallGrey", 0.008)
    bx(b, (21.755, 0.85, -47.166), (22.005, 1.35, -47.160), "HallGrey", 0.002)
    for y in (0.90, 1.30):
        bx(b, (21.985, y - 0.02, -47.172), (22.012, y + 0.02, -47.160), "SawIron", 0.002)
    round_(b, (21.685, 1.10, -47.08), (21.745, 1.10, -47.08), 0.017, zinc, 14)
    for x in (21.80, 21.88, 21.96):
        round_(b, (x, F - 0.02, -47.06), (x, 0.834, -47.06), 0.0165, zinc, 14)
    for y in (-0.10, 0.45):
        bx(b, (21.57, y - 0.012, -47.036), (21.99, y + 0.012, IN_FRONT), "SawPineGrey", 0.002)

    # To the motors, out of the floor beside each of them.
    stub(20.70, -49.71, 0.010)
    gland((20.58, 0.03, -49.78), (0, 0, 1), 0.010)
    lead("SawMotorLead", [(20.58, 0.03, -49.772), (20.585, 0.022, -49.725), (20.66, -0.06, -49.700), (20.705, -0.26, -49.705), (20.70, F + 0.098, -49.71)], 0.010)
    bx(b, (12.80, -0.022, -51.72), (12.94, 0.060, -51.58), "HallMotor", 0.006)
    stub(12.655, -51.65, 0.007)
    gland((12.80, 0.022, -51.65), (-1, 0, 0), 0.007)
    lead("TrackMotorLead", [(12.792, 0.022, -51.65), (12.70, 0.022, -51.65), (12.660, -0.06, -51.65), (12.650, -0.26, -51.652), (12.655, F + 0.098, -51.65)], 0.007)
    bx(b, (26.395, -0.20, -50.00), (26.47, -0.08, -49.88), "HallMotor", 0.006)
    stub(26.445, -49.90, 0.008)
    gland((26.435, -0.20, -49.94), (0, -1, 0), 0.008)
    lead("EdgerLead", [(26.435, -0.208, -49.94), (26.436, -0.26, -49.942), (26.475, -0.31, -49.93), (26.450, -0.36, -49.902), (26.445, F + 0.098, -49.90)], 0.008)

    # The fan: a pipe up beside the window, a switch of its own before the post, and a cable from there round the post.
    run(b, [(21.84, 1.36, IN_FRONT - 0.02), (21.84, 2.30, IN_FRONT - 0.02), (23.25, 2.30, IN_FRONT - 0.02)], 0.011, white, 0.05, 8)
    bx(b, (23.24, 2.22, -47.075), (23.36, 2.36, IN_FRONT), "StripWhite", 0.004)
    b.cyl(0.020, 0.012, at(23.30, 2.29, -47.075), "BlackPlastic", rot=(-90, 0, 0), segs=16)
    bx(b, (24.310, 2.30, -47.24), (24.375, 2.42, -47.12), "HallMotor", 0.005)
    gland((23.36, 2.27, -47.045), (1, 0, 0), 0.006)
    gland((24.342, 2.30, -47.18), (0, -1, 0), 0.006)
    lead("FanLead", [(23.368, 2.27, -47.045), (23.398, 2.268, -47.055), (23.402, 2.262, -47.160), (23.600, 2.250, -47.160), (23.80, 2.185, -47.150), (24.10, 2.165, -47.160), (24.30, 2.190, -47.178), (24.342, 2.235, -47.180), (24.342, 2.292, -47.18)], 0.006)

    # The light: up in a pipe, and from the box on the wall plate both ways.
    face, y0 = -47.15, 3.82

    def box_at(x):
        bx(b, (x - 0.05, 3.765, face - 0.050), (x + 0.05, 3.875, face), "StripWhite", 0.004)
        b.box((0.012, 0.001, 0.012), at(x, y0, face - 0.0505), zinc, bevel=0.0)

    run(b, [(21.94, 1.36, -47.115), (21.94, 3.62, -47.115), (21.94, 3.68, -47.175), (21.94, 3.768, -47.175)], 0.011, white, 0.03, 8)
    box_at(21.94)
    lamps = [("Saw", 19.9, -1, 18.8, -49.35, 3.02), ("Files", 9.0, 1, 10.0, -49.35, 2.72), ("Edger", 27.1, -1, 26.1, -50.0, 3.05), ("Stacks", 30.7, 1, 31.9, -53.1, 3.02)]
    spots = {name: x + 0.13 * side for name, x, side, *_ in lamps}
    for x in spots.values():
        box_at(x)
    r = 0.0052
    for name, x0, x1 in (("LightToSaw", 21.94, spots["Saw"]), ("LightToFiles", spots["Saw"], spots["Files"]), ("LightToEdger", 21.94, spots["Edger"]), ("LightToStacks", spots["Edger"], spots["Stacks"])):
        s = 1 if x1 > x0 else -1
        a, c, z = x0 + 0.05 * s, x1 - 0.05 * s, face - 0.022
        gland((a, y0, z), (s, 0, 0), r)
        gland((c, y0, z), (-s, 0, 0), r)
        lead(name, [(a + 0.008 * s, y0, z), (a + 0.05 * s, y0, z), (a + 0.12 * s, y0, face - 0.0065), (c - 0.12 * s, y0, face - 0.0065), (c - 0.05 * s, y0, z), (c - 0.008 * s, y0, z)], r, bend=0.03)
        n = int(abs(c - a) / 0.85)
        for k in range(1, n):       # saddles, about an arm's length apart
            x = a + (c - a) * k / n + 0.05 * math.sin(k * 5.0 + x0)
            for d in (-1, 1):
                bx(b, (x - 0.006, y0 + d * 0.010 - 0.0035, face - 0.0135), (x + 0.006, y0 + d * 0.010 + 0.0035, face), "StripWhite")
            bx(b, (x - 0.006, y0 - 0.0135, face - 0.0150), (x + 0.006, y0 + 0.0135, face - 0.0130), "StripWhite")
    for name, truss, side, cx, z, y in lamps:
        x, near = spots[name], truss + side * 0.069
        # Laths under the trusses for the chains to hang in.
        other = {"Saw": 16.2, "Files": 12.6, "Edger": 23.5, "Stacks": 34.3}[name]
        for zl in ((z,) if name in ("Saw", "Edger") else (z, z - 1.0)):
            bx(b, (min(truss, other) - 0.07, 3.853, zl - 0.025), (max(truss, other) + 0.07, 3.895, zl + 0.025), "SawBoards", 0.003)
        gland((x, 3.875, face - 0.030), (0, 1, 0), 0.0045)
        gland((cx, y, z + 0.0135), (0, 1, 0), 0.0045)
        lead("Lamp%sLead" % name, [(x, 3.883, face - 0.030), (x, 3.945, face - 0.032), (near, 3.952, face - 0.10), (near, 3.952, z + 0.14), (near, 3.905, z + 0.036), (near + side * 0.05, 3.875, z + 0.032),
             (cx - side * 0.04, 3.872, z + 0.032), (cx, 3.866, z + 0.032), (cx, 3.826, z + 0.031), (cx, 3.780, z + 0.0135), (cx, y + 0.008, z + 0.0135)], 0.0045, "BlackPlastic", 0.03)

    # A socket for the grinder on the rail of the gable, and its lead over the bench.
    zs = -48.42
    run(b, [(8.742, 0.755, zs), (8.742, y0, zs), (8.742, y0, face - 0.025), (spots["Files"] - 0.045, y0, face - 0.025)], 0.009, white, 0.05, 8)
    bx(b, (8.718, 0.675, zs - 0.04), (8.768, 0.765, zs + 0.04), "StripWhite", 0.004)
    round_(b, (8.766, 0.715, zs), (8.800, 0.715, zs), 0.0185, "BlackPlastic", 18, 0.004)
    gland((8.800, 0.715, zs), (1, 0, 0), 0.0036)
    gland((9.02, 0.425, -49.18), (0, 0, 1), 0.0036)
    lead("GrinderLead", [(8.808, 0.715, zs), (8.835, 0.712, zs - 0.002), (8.870, 0.62, zs - 0.06), (8.895, 0.47, -48.62), (8.915, 0.3950, -48.74), (8.955, 0.3950, -48.98), (9.010, 0.3950, -49.085), (9.02, 0.425, -49.13), (9.02, 0.425, -49.172)], 0.0036, "BlackPlastic", 0.04)
    save(m, "sawmill_hall_electric")


# ------------------------------------------------------------------------ where people stand
@model
def sawmill_hall_things():
    m = kit.Model("SawmillHallThings")
    b = m.root
    rng = random.Random(8)

    # The desk: a box of sheet iron on a leg, with what one needs to run the saw. It leans toward the one who stands there.
    cx, cz = 20.25, -49.02
    bx(b, (cx - 0.20, F, cz - 0.10), (cx + 0.20, F + 0.72, cz + 0.12), "HallGreenDark", 0.008)
    bx(b, (cx - 0.28, F, cz - 0.17), (cx + 0.28, F + 0.02, cz + 0.20), "HallGreenDark", 0.004)
    old, b.xform = b.xform, Matrix.Translation(at(cx, F + 0.86, cz)) @ Matrix.Rotation(math.pi, 4, "Z")
    # Now -Y is toward the man, who stands on the wall's side with the saw before him.
    b.xform = Matrix.Translation(at(cx, F + 0.86, cz)) @ Matrix.Rotation(math.radians(24), 4, "X")
    b.box((0.92, 0.42, 0.20), (0, 0, 0), "HallGreen", bevel=0.012)
    b.box((0.86, 0.36, 0.004), (0, 0, 0.101), "HallGrey", bevel=0.001)
    for x, mat in ((-0.36, "HallSwitchOn"), (-0.29, "SawEnamelRed"), (-0.18, "HallSwitchOn"), (-0.11, "SawEnamelRed")):
        b.lathe([(0.021, 0), (0.021, 0.006), (0.016, 0.008), (0.016, 0.014), (0, 0.015)], mat, loc=(x, -0.07, 0.103), segs=16)
        b.lathe([(0.024, 0), (0.024, 0.004), (0.021, 0.005), (0.021, 0)], "BareZinc", loc=(x, -0.07, 0.103), segs=16)
    for x in (-0.325, -0.145):
        b.box((0.13, 0.03, 0.0015), (x, -0.02, 0.1035), "LabelTape", bevel=0.0)
    # Ampere: it stands at nothing.
    b.lathe([(0.055, 0), (0.055, 0.016), (0.050, 0.020), (0.050, 0.014), (0, 0.014)], "BlackPlastic", loc=(-0.24, 0.09, 0.103), segs=24)
    b.cyl(0.049, 0.001, (-0.24, 0.09, 0.1175), "CopyPaper", segs=24)
    b.box((0.040, 0.0016, 0.0008), (-0.257, 0.079, 0.119), "PrintDark", rot=(0, 0, 35), bevel=0.0)
    # The levers for the carriage and the setworks, with knobs from an old gear stick.
    for x, lean, knob in ((0.10, -14, "BlackPlastic"), (0.20, 6, "BlackPlastic"), (0.33, 0, "SawEnamelRed")):
        b.box((0.034, 0.15, 0.003), (x, 0.0, 0.104), "PortCavity", bevel=0.0)
        s, c = math.sin(math.radians(lean)), math.cos(math.radians(lean))
        b.tube([(x, 0, 0.09), (x, 0.20 * s, 0.10 + 0.20 * c)], 0.007, "HallRail", smooth=False)
        b.lathe([(0, -0.022), (0.016, -0.016), (0.022, 0.0), (0.017, 0.015), (0, 0.021)], knob, loc=(x, 0.225 * s, 0.10 + 0.225 * c), segs=16)
    # The key is out of the lock. That is why it stands still.
    b.lathe([(0.017, 0), (0.017, 0.007), (0.010, 0.008), (0, 0.008)], "SawBrass", loc=(-0.02, -0.09, 0.103), segs=16)
    b.box((0.003, 0.012, 0.001), (-0.02, -0.09, 0.1115), "PortCavity", bevel=0.0)
    # Papers under a bolt: what the lad has run across the yard with.
    b.xform = b.xform @ Matrix.Translation((0.02, 0.10, 0.104))
    for k in range(13):
        b.box((rng.uniform(0.07, 0.10), rng.uniform(0.10, 0.14), 0.0006), (rng.uniform(-0.006, 0.006), rng.uniform(-0.008, 0.008), 0.0006 + 0.0011 * k), rng.choice(("NotePaper", "CopyPaper", "PaperOld", "CarbonYellow")), rot=(0, 0, rng.uniform(-24, 24)), bevel=0.0)
    b.cyl(0.014, 0.022, (0.01, 0.045, 0.014), "SawRust", segs=6, bevel=0.002)
    b.xform = old
    m.marker("Label_Paper", at(cx + 0.02, 0, cz))
    # A grate to stand on, trodden hollow.
    for i in range(9):
        z = -48.62 + 0.105 * i
        bx(b, (19.72, F + 0.035, z), (20.92, F + 0.058, z + 0.075), "SawPineRubbed" if 2 < i < 7 else "SawPineOld", 0.004)
    for x in (19.80, 20.84):
        bx(b, (x - 0.03, F, -48.62), (x + 0.03, F + 0.035, -47.70), "SawPineGrey")

    # The wall behind him.
    w = on_wall(20.55, 0.0, IN_FRONT, 180)      # its x runs toward -x of the room
    b.xform = w
    b.box((1.15, 0.20, 0.028), (0.05, -0.10, 0.62), "SawPineOld", bevel=0.004)
    for x in (-0.40, 0.50):
        b.box((0.022, 0.16, 0.14), (x, -0.08, 0.535), "SawPineOld", bevel=0.003)
    b.box((1.15, 0.014, 0.10), (0.05, -0.007, 1.36), "SawPineGrey", bevel=0.003)
    for k, (x, mat, tape, lean) in enumerate(((-0.32, "SawTinGold", None, 5), (0.02, "SawOrange", "SilverTape", -4))):
        b.xform = w
        b.cyl(0.0030, 0.090, (x, 0.0, 1.372), "SawIron", rot=(80, 0, 0), segs=6)
        ear_defenders(b, w @ Matrix.Translation((x, -0.065, 1.370)) @ Matrix.Rotation(math.radians(lean), 4, "Y"), mat, tape=tape)
    b.xform = w
    b.cyl(0.0030, 0.090, (0.42, 0.0, 1.372), "SawIron", rot=(80, 0, 0), segs=6)
    # Safety glasses that nobody can see through any more.
    b.tube([(0.36, -0.03, 1.33), (0.40, -0.075, 1.37), (0.44, -0.075, 1.37), (0.48, -0.03, 1.33)], 0.0022, "BlackPlastic", segs=6)
    for x in (0.375, 0.465):
        b.box((0.062, 0.006, 0.042), (x, -0.030, 1.305), "SawFoam", rot=(0, 6, 0), bevel=0.003)
    # The coffee: a tin with screws in it, a thermos, a mug, and the ring where it always stands.
    b.lathe([(0, 0), (0.052, 0), (0.052, 0.150), (0.054, 0.153), (0.050, 0.153), (0.049, 0.120), (0, 0.120)], "SawTinRed", loc=(-0.38, -0.10, 0.634), segs=26)
    b.lathe([(0.0523, 0), (0.0523, 0.046)], "SawTinGold", loc=(-0.38, -0.10, 0.676), segs=26)
    for k in range(9):
        b.tube([(-0.38 + rng.uniform(-0.03, 0.03), -0.10 + rng.uniform(-0.03, 0.03), 0.74), (-0.38 + rng.uniform(-0.045, 0.045), -0.10 + rng.uniform(-0.045, 0.045), 0.80 + rng.uniform(0, 0.03))], 0.003, "SawIron", segs=5, smooth=False)
    b.lathe([(0, 0), (0.046, 0), (0.048, 0.01), (0.048, 0.20), (0.034, 0.235), (0.034, 0.245), (0.040, 0.247), (0.040, 0.300), (0.034, 0.306), (0, 0.306)], "SawEnamelBlue", loc=(-0.12, -0.10, 0.634), segs=24)
    mill.mug(b, 0.06, -0.11, 0.634, "SawEnamel", "SawEnamelBlue", False, 40)
    b.lathe([(0.036, 0), (0.040, 0.0006), (0.044, 0)], "CoffeeStain", loc=(0.19, -0.12, 0.6342), segs=24, side="up")
    # Chalk, a folding rule, and files with corn cobs of wood for handles.
    for k in range(4):
        x = 0.30 + 0.055 * k
        b.cyl(0.013, 0.11, (x, -0.06 - 0.012 * (k % 2), 0.648), "SawPineRubbed", rot=(90, 0, 8 * k - 10), segs=10, bevel=0.004)
        b.box((0.018, 0.20, 0.004), (x + 0.004, -0.02, 0.655), "SawIron", rot=(0, 0, 8 * k - 10), bevel=0.0)
    b.box((0.030, 0.17, 0.012), (0.56, -0.10, 0.640), "HallYellow", rot=(0, 0, 14), bevel=0.002)
    # A sign and a first aid box.
    b.box((0.30, 0.010, 0.22), (-0.70, -0.006, 1.66), "SawPly", rot=(0, -1.2, 0), bevel=0.002)
    b.box((0.26, 0.09, 0.20), (0.33, -0.045, 1.62), "SawEnamel", bevel=0.010, segs=2)
    for size in ((0.09, 0.028), (0.028, 0.09)):
        b.box((size[0], 0.001, size[1]), (0.33, -0.0905, 1.62), "HallSwitchOn", bevel=0.0)
    b.lathe([(0, 0), (0.068, 0), (0.072, 0.01), (0.072, 0.40), (0.050, 0.46), (0.022, 0.475), (0.022, 0.51), (0, 0.51)], "ExtinguisherRed", loc=(-1.72, -0.085, 0.30), segs=24)
    b.tube([(-1.72, -0.10, 0.80), (-1.65, -0.13, 0.78), (-1.62, -0.12, 0.58), (-1.63, -0.10, 0.42)], 0.010, "RubberBlack", segs=8)
    b.box((0.14, 0.02, 0.012), (-1.72, -0.10, 0.815), "SawIron", bevel=0.003)
    b.xform = HOME
    m.marker("Label_Sign", (w @ Vector((-0.70, -0.0125, 1.66)))[:], rot=(0, 1.2, 180))
    # The main switch, turned to nothing, and a padlock through it.
    w = on_wall(21.52, 1.10, IN_FRONT, 180)
    b.xform = w
    b.box((0.34, 0.16, 0.46), (0, -0.08, 0), "HallGrey", bevel=0.008)
    b.box((0.11, 0.004, 0.11), (0, -0.162, 0.05), "HallYellow", bevel=0.001)
    b.cyl(0.036, 0.022, (0, -0.164, 0.05), "SawEnamelRed", rot=(90, 0, 0), segs=20, bevel=0.003)
    b.box((0.030, 0.030, 0.112), (0, -0.196, 0.05), "SawEnamelRed", rot=(0, 90, 0), bevel=0.006)
    b.tube([(0.036, -0.190, 0.040), (0.036, -0.200, 0.005), (0.058, -0.200, 0.005), (0.058, -0.190, 0.040)], 0.0030, "BareZinc", segs=8)
    b.box((0.040, 0.016, 0.036), (0.047, -0.200, -0.016), "SawBrass", bevel=0.003)
    b.box((0.20, 0.001, 0.05), (0, -0.1605, 0.17), "StickerWhite", bevel=0.0)
    b.xform = HOME
    m.marker("Label_Main", (w @ Vector((0, -0.1620, 0.17)))[:], rot=(0, 0, 180))

    # Between the front posts, further in: a jacket, and the broom that moves the heaps about.
    w = on_wall(26.0, 0.0, IN_FRONT, 180)
    b.xform = w
    b.box((0.70, 0.024, 0.11), (0, -0.012, 1.30), "SawPineGrey", bevel=0.004)
    for x in (-0.24, 0.02, 0.26):
        b.tube([(x, -0.02, 1.31), (x, -0.075, 1.29), (x, -0.090, 1.33)], 0.0055, "SawIron", segs=6)
    mill.hang(b, -0.24, -0.03, 1.30, 0.86, 0.10, 0.23, 0.10, 5, "SawOilcloth", 3)
    b.tube([(0.26, -0.10, 1.30), (0.33, -0.11, 0.95), (0.27, -0.12, 0.66), (0.18, -0.11, 0.95), (0.25, -0.10, 1.29)], 0.016, "HallOil", segs=8)
    b.xform = HOME
    for x, z, lean in ((26.62, -47.28, 0.20), (26.86, -47.22, 0.12)):
        beam(b, (x, F + 0.03, z), (x + 0.10, F + 1.45, z + lean), 0.030, 0.030, "SawPineRubbed", 0.010)
    bx(b, (26.40, F, -47.36), (26.84, F + 0.07, -47.24), "SawPineGrey", 0.006)
    b.box((0.30, 0.006, 0.36), at(26.93, F + 0.18, -47.26), "SawIron", rot=(8, 0, 12), bevel=0.002)

    # At the west gable: where the blades are filed. A vice for the blade, a lamp, more blades on the wall.
    bx(b, (8.70, 0.32, -51.0), (9.34, 0.39, -48.7), "SawPineOiled", 0.008)
    for z in (-50.9, -48.8):
        for x in (8.80, 9.26):
            bx(b, (x - 0.045, F, z - 0.045), (x + 0.045, 0.32, z + 0.045), "SawPineGrey", 0.004)
    bx(b, (8.78, F + 0.16, -50.9), (9.28, F + 0.19, -48.8), "SawPineOld", 0.003)
    for k in range(5):
        x, z = 8.95 + 0.07 * (k % 2), -50.6 + 0.36 * k
        round_(b, (x, F + 0.19, z), (x, F + 0.19 + 0.17 + 0.03 * (k % 3), z), 0.065 + 0.015 * (k % 2), ("SawRust", "SawTinRed", "HallOil", "BareZinc", "SawTinGold")[k], 18, 0.004)
    # The grinder: a green motor with a stone at each end.
    round_(b, (9.02, 0.56, -49.42), (9.02, 0.56, -49.14), 0.085, "HallGreen", 22, 0.012)
    bx(b, (8.92, 0.39, -49.38), (9.12, 0.50, -49.18), "HallGreenDark", 0.010)
    round_(b, (9.02, 0.56, -49.575), (9.02, 0.56, -48.985), 0.013, "SawIron", 12)
    for z in (-49.55, -49.01):
        round_(b, (9.02, 0.56, z - 0.014), (9.02, 0.56, z + 0.014), 0.100, "SawmillBoards" if False else "StoneGrey", 28, 0.003)
        bx(b, (8.90, 0.60, z - 0.030), (9.05, 0.675, z + 0.030), "HallGreen", 0.012)
    # In the vice: a blade that is being done, with red chalk where he began.
    blade(b, 9.10, 0.80, -50.35, 0.40, 40, face="x", start=0.02)
    bx(b, (9.03, 0.39, -50.47), (9.17, 0.62, -50.23), "SawIron", 0.008)
    b.box((0.002, 0.05, 0.03), at(9.106, 1.17, -50.35), "PrintRed", bevel=0.0)
    for z, y, r, n in ((-51.55, 1.62, 0.48, 42), (-52.62, 1.50, 0.40, 36), (-53.50, 1.72, 0.30, 30)):
        blade(b, IN_WEST + 0.19, y, z, r, n, face="x", start=z, flange=False)
        round_(b, (IN_WEST, y - 0.012, z), (IN_WEST + 0.25, y + 0.012, z), 0.022, "SawPineRubbed", 10, 0.004)
        round_(b, (IN_WEST + 0.185, y, z), (IN_WEST + 0.196, y, z), 0.036, "PortCavity", 16)
    bx(b, (IN_WEST + 0.10, 1.04, -51.7), (IN_WEST + 0.13, 1.16, -48.6), "SawPineGrey", 0.003)
    for k in range(7):      # spanners by size, and the one that is always missing
        if k == 4:
            continue
        z, l = -49.0 - 0.13 * k, 0.17 + 0.030 * k
        b.box((0.007, 0.022 + 0.002 * k, l), at(IN_WEST + 0.140, 1.09 - l / 2, z), "BareZinc", bevel=0.002)
        b.box((0.009, 0.046 + 0.004 * k, 0.036), at(IN_WEST + 0.140, 1.09, z), "BareZinc", bevel=0.006)
        b.box((0.009, 0.044 + 0.004 * k, 0.034), at(IN_WEST + 0.140, 1.09 - l, z), "BareZinc", bevel=0.006)
    # An oil drum with a pump, and the wet ring round it.
    round_(b, (9.15, F, -47.65), (9.15, F + 0.88, -47.65), 0.29, "SawEnamelBlue", 30, 0.012)
    for y in (0.29, 0.58):
        round_(b, (9.15, F + y - 0.014, -47.65), (9.15, F + y + 0.014, -47.65), 0.300, "SawEnamelBlue", 30, 0.010)
    run(b, [(9.28, F + 0.86, -47.58), (9.28, F + 1.22, -47.58), (9.55, F + 1.24, -47.58), (9.57, F + 1.10, -47.58)], 0.016, "SawIron", 0.05, 8)
    # An engine block nobody has the heart to throw away, on a pallet.
    for i in range(6):
        bx(b, (10.35 + 0.17 * i, F + 0.10, -47.95), (10.48 + 0.17 * i, F + 0.125, -47.15), "SawPineGrey", 0.002)
    for z in (-47.90, -47.55, -47.20):
        bx(b, (10.35, F, z - 0.045), (11.33, F + 0.10, z + 0.045), "SawPineGrey", 0.002)
    rounded(b, (0.62, 0.34, 0.34), at(10.82, F + 0.30, -47.56), "SawRust", r=0.02)
    bx(b, (10.55, F + 0.47, -47.70), (11.09, F + 0.55, -47.42), "SawIron", 0.008)
    for k in range(4):
        round_(b, (10.63 + 0.127 * k, F + 0.54, -47.56), (10.63 + 0.127 * k, F + 0.556, -47.56), 0.045, "PortCavity", 16)

    # A wheelbarrow full of it, in the way.
    old, b.xform = b.xform, Matrix.Translation(at(14.4, F, -54.35)) @ Matrix.Rotation(math.radians(24), 4, "Z")
    tray = [[(-0.42, -0.30, 0.62), (0.52, -0.33, 0.60), (0.52, 0.33, 0.60), (-0.42, 0.30, 0.62), (-0.42, -0.30, 0.62)], [(-0.30, -0.20, 0.32), (0.26, -0.22, 0.32), (0.26, 0.22, 0.32), (-0.30, 0.20, 0.32), (-0.30, -0.20, 0.32)]]
    grid(b, tray, "HallGreenDark", both=True)
    b.poly([tray[1][k] for k in range(4)], "HallGreenDark")
    b.lathe([(0, -0.045), (0.15, -0.045), (0.19, -0.03), (0.19, 0.03), (0.15, 0.045), (0, 0.045)], "TyreRubber", loc=(0.62, 0, 0.19), rot=(90, 0, 0), segs=22)
    for s in (-1, 1):
        b.tube([(0.64, s * 0.07, 0.19), (0.30, s * 0.20, 0.30), (-0.45, s * 0.26, 0.34), (-1.0, s * 0.29, 0.50)], 0.016, "SawRust", segs=8, step=0.06)
        b.tube([(-1.0, s * 0.29, 0.50), (-1.13, s * 0.295, 0.535)], 0.021, "RubberBlack", segs=8, smooth=False)
        b.tube([(-0.26, s * 0.22, 0.32), (-0.34, s * 0.25, 0.0)], 0.014, "SawRust", segs=8, smooth=False)
    heap(b, 0.04, 0.0, 0.55, 0.46, 0.30, 0.26, 41)
    b.tube([(-0.05, 0.05, 0.70), (-0.55, 0.42, 1.25)], 0.017, "SawPineRubbed", segs=8, smooth=False)
    b.xform = old
    # Beside the stacks: a trestle, a tape and a pencil, and the box he sits on when he counts.
    bx(b, (24.7, F, -55.9), (25.15, F + 0.40, -55.5), "CrateRed", 0.012)
    for x in (24.55, 25.45):
        for s in (-1, 1):
            beam(b, (x, F, -54.35 + s * 0.22), (x, F + 0.72, -54.35 + s * 0.05), 0.05, 0.07, "SawPineOld", 0.004)
    bx(b, (24.35, F + 0.70, -54.41), (25.65, F + 0.78, -54.29), "SawPineRubbed", 0.006)
    round_(b, (24.85, F + 0.78, -54.35), (24.85, F + 0.80, -54.35), 0.035, "HallYellow", 16, 0.004)
    # What leans by the back wall: canthooks and a pole with a hook.
    for x, h, lean in ((17.4, 1.6, 0.16), (17.62, 1.45, -0.05), (17.9, 2.1, 0.22)):
        beam(b, (x, F, -56.45), (x + lean, F + h, -56.80), 0.036, 0.036, "SawPineRubbed", 0.012)
        beam(b, (x + 0.01, F + 0.02, -56.44), (x + 0.02, F + 0.34, -56.50), 0.045, 0.045, "SawIron", 0.008)
        run(b, [(x + 0.03, F + 0.34, -56.50), (x + 0.17, F + 0.26, -56.40), (x + 0.12, F + 0.10, -56.36)], 0.009, "SawIron", 0.05, 6)
    # A plank somebody counted on, at the post by the stacks: five strokes to a bundle.
    bx(b, (30.52, 0.55, -52.602), (30.88, 1.45, -52.585), "SawPineRubbed", 0.003)
    for row in range(5):
        for k in range(5 if row < 4 else 3):
            x, y = 30.60 + 0.045 * k, 1.30 - 0.15 * row
            if k < 4:
                b.box((0.004, 0.0008, 0.075), at(x, y, -52.5845), "PrintDark", rot=(0, rng.uniform(-9, 9), 0), bevel=0.0)
            else:
                b.box((0.004, 0.0008, 0.19), at(30.665, y, -52.5842), "PrintDark", rot=(0, 66, 0), bevel=0.0)
    m.marker("Label_Post", at(30.70, 1.395, -52.583))
    # The lad's corner: a stool, a cap on a nail, and a paper bag from a lunch.
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.4
        beam(b, (32.9 + 0.17 * math.cos(a), F, -54.7 + 0.17 * math.sin(a)), (32.9 + 0.08 * math.cos(a), F + 0.44, -54.7 + 0.08 * math.sin(a)), 0.04, 0.04, "SawPineOld", 0.006)
    round_(b, (32.9, F + 0.43, -54.7), (32.9, F + 0.475, -54.7), 0.17, "SawPineRubbed", 20, 0.010)
    rounded(b, (0.10, 0.07, 0.13), at(32.93, F + 0.54, -54.72), "BrownPaper", rot=(0, 4, 20), r=0.012)
    save(m, "sawmill_hall_things")


@model
def sawmill_hall_drifts():
    m = kit.Model("SawmillHallDrifts")
    b = m.root
    # On the beams, where nobody has been since they were put up.
    for k, x in enumerate(TRUSSES):
        bed(b, (x, IN_BACK + 0.15), (x, IN_FRONT - 0.15), 4.063, 0.055, 0.055, 20 + k, 0.25)
    for k, (y, z) in enumerate(((2.47, IN_BACK + 0.05), (0.77, IN_BACK + 0.05), (3.90, IN_BACK + 0.08))):
        bed(b, (IN_WEST, z), (IN_EAST, z), y, 0.05, 0.035, 40 + k, 0.30)
    bed(b, (IN_WEST, IN_FRONT - 0.05), (13.0, IN_FRONT - 0.05), 2.47, 0.05, 0.035, 45, 0.25)
    bed(b, (19.9, IN_FRONT - 0.05), (34.7, IN_FRONT - 0.05), 2.47, 0.05, 0.035, 46, 0.25)
    # Along the feet of the walls.
    bed(b, (IN_WEST + 0.05, IN_BACK), (19.0, IN_BACK), F, 0.42, 0.24, 1)
    bed(b, (19.0, IN_BACK), (IN_EAST, IN_BACK), F, 0.34, 0.20, 2)
    bed(b, (IN_WEST, IN_BACK), (IN_WEST, IN_FRONT), F, 0.30, 0.18, 3)
    bed(b, (IN_EAST, IN_BACK), (IN_EAST, -49.4), F, 0.38, 0.26, 4)
    bed(b, (19.9, IN_FRONT), (28.0, IN_FRONT), F, 0.18, 0.12, 5)
    bed(b, (34.8, -49.4), (34.8, IN_FRONT), F, 0.24, 0.16, 6)
    bed(b, (IN_WEST, IN_FRONT), (13.2, IN_FRONT), F, 0.26, 0.15, 7)
    # Under and round the saw. What the fan does not take.
    heap(b, *at(18.25, 0, -50.18)[:2], F, 0.78, 0.42, 0.36, 61)
    heap(b, *at(17.7, 0, -50.85)[:2], F, 0.95, 0.40, 0.20, 62)
    heap(b, *at(25.7, 0, -50.75)[:2], F, 0.80, 0.34, 0.24, 63)
    heap(b, *at(20.1, 0, -50.95)[:2], F, 1.60, 0.34, 0.13, 64)
    heap(b, *at(10.1, 0, -56.0)[:2], F, 1.35, 0.95, 0.85, 65)
    heap(b, *at(36.4, 0, -55.9)[:2], F, 1.10, 1.05, 0.62, 66)
    bed(b, (13.0, -50.9), (23.6, -50.9), F, 0.30, 0.07, 8)
    bed(b, (26.5, -50.05), (30.4, -50.05), F, 0.36, 0.08, 9)
    save(m, "sawmill_hall_drifts")


@model
def sawmill_hall_calendar():
    """What Sandlunds Klingservice gives those who send their blades there. Two men and a horse with a load of logs, a long time ago."""
    m = kit.Model("SawmillHallCalendar")
    b = m.root
    cw, ch, top = 0.300, 0.545, 0.012
    kit.MATERIALS.update({"CalSky": ("#CDBF9C", 0.0, 0.7, 0.0, 1.0), "CalSnow": ("#DDD3B8", 0.0, 0.7, 0.0, 1.0), "CalWood": ("#8D7650", 0.0, 0.7, 0.0, 1.0), "CalDark": ("#4A3A27", 0.0, 0.7, 0.0, 1.0), "CalFar": ("#A8946B", 0.0, 0.7, 0.0, 1.0)})
    b.box((cw, 0.0015, ch), (0, -0.00125, top - ch / 2), "CalendarCard", bevel=0.0004)
    b.cyl(0.0026, 0.0022, (0, -0.0010, 0.0026), "BareZinc", rot=(82, 0, 0), segs=8)
    x0, x1, z1, z0 = -0.138, 0.138, -0.012, -0.150
    layer = [-0.0021]

    def ink(points, mat):
        layer[0] -= 0.00005
        b.poly([(x0 + u * (x1 - x0), layer[0], z0 + v * (z1 - z0)) for u, v in points], mat)

    def disc(u, v, r, mat):
        k = (x1 - x0) / (z1 - z0)
        ink([(u + r * math.cos(2 * math.pi * i / 12), v + r * k * math.sin(2 * math.pi * i / 12)) for i in range(12)], mat)
    ink([(0, 0), (1, 0), (1, 1), (0, 1)], "CalSky")
    rng = random.Random(5)
    u = 0.0
    while u < 0.98:
        w, h = rng.uniform(0.03, 0.055), rng.uniform(0.62, 0.92)
        ink([(u, 0.40), (min(1, u + w), 0.40), (min(1, u + w / 2), h)], "CalFar")
        u += w * 0.8
    ink([(0, 0), (1, 0), (1, 0.42), (0.6, 0.46), (0, 0.40)], "CalSnow")
    for v, n in ((0.26, 5), (0.37, 4), (0.48, 3)):
        for i in range(n):
            ink([(0.10 + 0.02 * i, v - 0.045), (0.52 - 0.01 * i, v - 0.045), (0.52 - 0.01 * i, v + 0.045), (0.10 + 0.02 * i, v + 0.045)], "CalWood")
        for i in range(n):
            disc(0.52, v, 0.024, "CalDark" if i % 2 else "CalWood")
    ink([(0.08, 0.17), (0.60, 0.17), (0.64, 0.23), (0.62, 0.24), (0.58, 0.20), (0.08, 0.20)], "CalDark")
    # The horse.
    ink([(0.68, 0.36), (0.71, 0.32), (0.83, 0.32), (0.86, 0.38), (0.90, 0.52), (0.945, 0.50), (0.94, 0.56), (0.89, 0.64), (0.85, 0.56), (0.80, 0.49), (0.69, 0.49), (0.665, 0.42)], "CalDark")
    for u, lean in ((0.70, -0.01), (0.725, 0.015), (0.815, -0.01), (0.84, 0.02)):
        ink([(u + lean, 0.16), (u + lean + 0.014, 0.16), (u + 0.022, 0.36), (u - 0.004, 0.36)], "CalDark")
    # The men: one on the load, one beside it.
    for u, v, s in ((0.30, 0.54, 0.26), (0.61, 0.18, 0.34)):
        ink([(u - 0.022, v), (u + 0.022, v), (u + 0.026, v + s * 0.72), (u - 0.026, v + s * 0.72)], "CalDark")
        disc(u, v + s * 0.84, 0.016, "CalDark")
    b.text("SANDLUNDS KLINGSERVICE", 0.0140, (0, -0.0022, -0.166), "PrintDark", bold=True)
    b.text("Omtandning  Riktning  Hämtar och lämnar varannan torsdag", 0.0068, (0, -0.0022, -0.180), "PrintDark")
    m.marker("Page", (0, -0.0022, -0.190))
    save(m, "sawmill_hall_calendar")


if __name__ == "__main__":
    write_materials()
    for made, function in MAKERS.items():
        if not ONLY or made in ONLY:
            print("MAKING", made, flush=True)
            function()
    print("SAWMILL_HALL_OK")
