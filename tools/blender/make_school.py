"""The school's computer room: the house and the furniture. The computers, the map and what lies about
are in make_school_things.py.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_school.py

Only some of them:  set ONLY=school_door,school_window  before the command.

Fallåsskolan, 1962. It was the geography room until 2001 and it has not quite stopped. The front
faces -Y. Things that stand have their origin at the bottom centre, things on a wall have it on the
wall with the room at -Y. school_trim.glb and school_corridor.glb are written in room coordinates,
those of tools/godot/build_school.gd, through at(x, y, z). Also writes its own materials to
game/materials/. There are sixteen computers in here: what stands on every table is kept small, and
every PC, screen, chair and lamp of one kind is the same mesh.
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
os.environ["ONLY"] = "nothing"      # these build when they are loaded. Only their helpers are wanted.
import kit  # noqa: E402
import make_sawmill as saw  # noqa: E402
from make_clinic import at, lever, rod, rounded, scuffs, upright  # noqa: E402
from make_sawmill import grid, hang, socket  # noqa: E402
os.environ["ONLY"] = _only

ONLY = [n for n in _only.split(",") if n]
OUT = kit.out_dir(sys.argv)
HOME = Matrix.Identity(4)
X0, X1, Z0, Z1, HIGH = -4.5, 4.5, -3.3, 3.3, 2.85

# name: (colour, metallic, roughness, shader, its parameters)
OWN = {
    "SchoolPaint": ("#CFCBBB", 0.0, 0.42, "surface", {"dust": 0.2, "rough_var": 0.2}),
    "SchoolDoor": ("#7E8F86", 0.0, 0.55, "surface", {"dust": 0.05, "rough_var": 0.06}),
    "SchoolDoorEdge": ("#B3BDB2", 0.0, 0.6, "surface", {"dust": 0.05, "speckle": 0.15}),
    "SchoolLaminate": ("#B6B5AA", 0.0, 0.4, "surface", {"dust": 0.08, "speckle": 0.10, "rough_var": 0.3}),
    "SchoolBirch": ("#BF9C6B", 0.0, 0.42, "wood", {"grain": "#94713F", "varnish": 0.8}),
    "SchoolBirchWorn": ("#CBB48B", 0.0, 0.62, "wood", {"grain": "#A88D60"}),
    "SchoolOak": ("#8C6B45", 0.0, 0.5, "wood", {"grain": "#5E4328", "varnish": 0.6}),
    "SchoolTube": ("#6E7577", 0.35, 0.42, "surface", {"dust": 0.15, "rough_var": 0.25}),
    "SchoolBlue": ("#4D6478", 0.0, 0.5, "surface", {"dust": 0.05, "rough_var": 0.3}),
    "SchoolCloth": ("#5B4A3F", 0.0, 0.95, "surface", {"dust": 0.08, "speckle": 0.4, "grain_depth": 0.0002, "grain_scale": 800.0}),
    "SchoolBoard": ("#2F4A3E", 0.0, 0.72, "surface", {"dust": 0.0, "speckle": 0.05, "rough_var": 0.1}),
    "SchoolAlu": ("#A3A5A2", 0.6, 0.42, "surface", {"dust": 0.2, "rough_var": 0.2}),
    "SchoolDuct": ("#8F9089", 0.4, 0.5, "surface", {"dust": 0.3, "rough_var": 0.3}),
    "SchoolCase": ("#B7B09C", 0.0, 0.58, "surface", {"dust": 0.25, "grain_depth": 0.00006}),
    "SchoolCaseDark": ("#2A2C2F", 0.0, 0.5, "surface", {"dust": 0.35, "grain_depth": 0.00005}),
    "SchoolSteel": ("#8B948F", 0.0, 0.45, "surface", {"dust": 0.2, "rough_var": 0.2}),
    "SchoolLampWhite": ("#C9C6B9", 0.0, 0.5, "surface", {"dust": 0.1}),
    "SchoolBagRed": ("#7E3A32", 0.0, 0.85, "surface", {"dust": 0.12, "speckle": 0.2, "grain_depth": 0.00015, "grain_scale": 900.0}),
    "SchoolBagGrey": ("#3C4248", 0.0, 0.85, "surface", {"dust": 0.12, "speckle": 0.2, "grain_depth": 0.00015, "grain_scale": 900.0}),
    "SchoolJacketGreen": ("#5D7359", 0.0, 0.8, "surface", {"dust": 0.02, "speckle": 0.12}),
    "SchoolJacketBlue": ("#3B4F6B", 0.0, 0.8, "surface", {"dust": 0.02, "speckle": 0.12}),
    "SchoolJacketPink": ("#A36A73", 0.0, 0.8, "surface", {"dust": 0.02, "speckle": 0.12}),
    "SchoolCanvas": ("#D2C8AC", 0.0, 0.85, "surface", {"dust": 0.05, "speckle": 0.12}),
    "SchoolSea": ("#A9C0C2", 0.0, 0.7, "surface", {"dust": 0.0, "speckle": 0.06}),
    "SchoolCork": ("#9A7550", 0.0, 0.95, "surface", {"dust": 0.05, "speckle": 0.6}),
    "SchoolGlue": ("#C9BC8C", 0.0, 0.2, "surface", {"dust": 0.0}),
    "SchoolStone": ("#6B6761", 0.0, 0.9, "surface", {"dust": 0.2, "speckle": 0.5, "grain_depth": 0.001, "grain_scale": 120.0}),
}
for _name, (_colour, _metal, _rough, _shader, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _metal, _rough, 0.0, 1.0)
kit.MATERIALS.update({
    "SchoolCurtain": ("#9A7B45", 0.0, 0.95, 0.0, 1.0),
    "SchoolPane": ("#B4C2C4", 0.0, 0.05, 0.0, 0.08),
    "SchoolWired": ("#B4C2C4", 0.0, 0.1, 0.0, 0.14),
    "SchoolTubeGlow": ("#EFF0DE", 0.0, 0.4, 2.6, 1.0),
    "SchoolTubeGlowOld": ("#F0E6CC", 0.0, 0.4, 2.0, 1.0),
    "SchoolBoardWiped": ("#384F45", 0.0, 0.80, 0.0, 1.0),
    "SaucerBlue": ("#7F98A2", 0.0, 0.3, 0.0, 1.0),
    # the map: five colours are enough for any map, and this one was printed in five
    "MapA": ("#CDA06A", 0.0, 0.8, 0.0, 1.0), "MapB": ("#B9BE82", 0.0, 0.8, 0.0, 1.0), "MapC": ("#C58A7A", 0.0, 0.8, 0.0, 1.0),
    "MapD": ("#D9C67E", 0.0, 0.8, 0.0, 1.0), "MapE": ("#A894A0", 0.0, 0.8, 0.0, 1.0), "MapNone": ("#CFC7AE", 0.0, 0.8, 0.0, 1.0),
    "MapLine": ("#54483C", 0.0, 0.8, 0.0, 1.0),
    "StoneRose": ("#A67F78", 0.0, 0.7, 0.0, 1.0), "StoneOre": ("#3A3636", 0.5, 0.45, 0.0, 1.0), "StoneQuartz": ("#D2CEC4", 0.0, 0.3, 0.0, 1.0),
})


def write_materials():
    def rgb(h):
        return "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))

    def write(name, shader, params):
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
        lines += ["shader_parameter/%s = %s" % (k, rgb(v) if isinstance(v, str) else repr(float(v))) for k, v in params.items()]
        with open(os.path.join(saw.MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
    for name, (colour, metal, rough, shader, extra) in OWN.items():
        params = {"base": colour, "roughness": rough} if shader == "wood" else {"albedo": colour, "roughness": rough, "metallic": metal}
        params.update(extra)
        write(name, shader, params)
    write("SchoolWall", "school_wall", {})
    write("SchoolCorridorWall", "school_wall", {"dado": "#B39A5E", "corridor": 1.0})
    write("SchoolFloor", "school_floor", {})
    write("SchoolCorridorFloor", "school_floor", {"stone": 1.0})
    write("SchoolCeiling", "school_ceiling", {})
    write("SchoolCurtain", "school_curtain", {})
    write("SchoolPane", "clinic_glass", {"tint": "#A9B6B4", "clear": 0.03, "shine": 0.10, "smears": 0.05})


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


# ------------------------------------------------------------------------ the house
def school_trim():
    m = kit.Model("SchoolTrim")
    b = m.root
    paint = "SchoolPaint"

    def along_x(x0, x1, y0, y1, z, look, thick=0.014):
        """A strip on a wall that runs along x. look: +1 when the wall faces +z."""
        b.box((x1 - x0, thick, y1 - y0), at((x0 + x1) / 2, (y0 + y1) / 2, z + look * thick / 2), paint, bevel=0.003)

    def along_z(z0, z1, y0, y1, x, look, thick=0.014):
        b.box((thick, z1 - z0, y1 - y0), at(x + look * thick / 2, (y0 + y1) / 2, (z0 + z1) / 2), paint, bevel=0.003)
    # Skirting, in the lengths it came in.
    for x0, x1 in ((X0, -3.62), (-2.58, 0.72), (0.723, X1)):
        along_x(x0, x1, 0, 0.09, Z0, 1)
    for x0, x1 in ((X0, -0.9), (-0.897, 2.7), (2.703, X1)):
        along_x(x0, x1, 0, 0.09, Z1, -1)
    along_z(Z0, Z1, 0, 0.09, X0, 1)
    along_z(Z0, Z1, 0, 0.09, X1, -1)
    # Round the door: x -3.55 .. -2.65, y to 2.06.
    for x, side in ((-3.55, 1), (-2.65, -1)):
        upright(b, (0.018, 0.12, 2.06), at(x + side * 0.009, 1.03, Z0 - 0.055), paint, bevel=0.002)
        along_x(min(x, x - side * 0.065), max(x, x - side * 0.065), 0, 2.125, Z0, 1, thick=0.016)
    b.box((0.90, 0.12, 0.018), at(-3.10, 2.051, Z0 - 0.055), paint, bevel=0.002)
    along_x(-3.615, -2.585, 2.06, 2.125, Z0, 1, thick=0.0165)
    b.box((0.90, 0.13, 0.016), at(-3.10, 0.008, Z0 - 0.055), "SchoolOak", bevel=0.004)

    # 2001: a white duct along the back wall, with room for ten cables and no more.
    white = "TrunkWhite"
    b.box((0.045, 5.30, 0.085), at(X1 - 0.0225, 0.62, 0.61), white, bevel=0.003)
    for z in (-1.1, 0.42, 1.94):
        b.box((0.0465, 0.0012, 0.0865), at(X1 - 0.0225, 0.62, z), "PaperShade", bevel=0.0)
    b.box((0.050, 0.075, 0.62), at(X1 - 0.0255, 0.95, -2.00), white, bevel=0.003)
    # 2005: more cables. They were tied to the outside of the duct, and on up to the cabinet.
    rng = random.Random(5)
    for k, (first, mat) in enumerate(((2.45, "CoilBlue"), (1.95, "FibreYellow"), (1.42, "CoilBlue"), (3.20, "CoilGrey"), (3.20, "CoilBlue"))):
        depth = X1 - 0.052 - 0.005 * (k % 2)
        pts = [at(depth, 0.560 + 0.006 * k, first)]
        if k > 2:       # two of them come from the old desk, by the floor duct and along the pipes
            pts = [at(-0.52 + 0.012 * k, 0.012, 3.10), at(-0.50 + 0.012 * k, 0.10, 3.240), at(0.3, 0.198 + 0.006 * k, 3.246), at(2.2, 0.200 + 0.006 * k, 3.246), at(4.2, 0.200 + 0.006 * k, 3.240),
                   at(4.40, 0.23, 3.215), at(4.435, 0.52, 3.205)] + pts[1:]
        z = first - 0.15
        while z > -1.75:
            pts.append(at(depth, 0.562 + 0.005 * k + rng.uniform(-0.010, 0.002), z))
            z -= 0.26
        pts += [at(X1 - 0.057, y, -1.948 - 0.009 * k) for y in (0.64, 0.95, 1.235)]
        b.tube(pts, 0.0028, mat, segs=5, step=0.09)
    for z in (1.88, 1.31, 0.66, 0.05, -0.52, -1.20, -1.71):
        b.box((0.052, 0.0045, 0.100), at(X1 - 0.0265, 0.613, z), "CandleWhite", rot=(rng.uniform(-4, 4), 0, 0), bevel=0.0008)
        b.box((0.010, 0.0035, 0.0016), at(X1 - 0.060, 0.60, z), "CandleWhite", rot=(0, rng.uniform(-20, 40), 10), bevel=0.0)
    # Ducts in aluminium over the floor, from under the windows to the rows. Shoes have polished them.
    for x, bend in ((-2.10, 0.0), (-0.52, 0.4), (1.08, -0.3)):
        long = Z1 - 0.02 - 2.56
        b.xform = Matrix.Translation(at(x, 0, 2.56 + long / 2)) @ Matrix.Rotation(math.radians(90 + bend), 4, "Z")
        for w, h in ((0.120, 0.004), (0.090, 0.010), (0.052, 0.015)):
            b.box((long, w, h), (0, 0, h / 2), "SchoolDuct", bevel=0.0015)
        for dx in (-long * 0.42, 0.0, long * 0.4):
            b.cyl(0.0038, 0.0008, (dx, 0.052, 0.0040), "ScrewZinc", segs=8)
        b.xform = HOME
    # The cable for the last PC in the first row goes over the floor, under tape that shoes have been at.
    tape = [(-2.02, -1.16), (-2.05, -1.9), (-2.12, -2.6), (-2.16, -3.24)]
    for (ax, az), (bx, bz) in zip(tape[:-1], tape[1:]):
        a, c = Vector(at(ax, 0, az)), Vector(at(bx, 0, bz))
        turn, long = math.degrees(math.atan2((c - a).y, (c - a).x)), (c - a).length
        b.box((long + 0.02, 0.050, 0.0012), tuple((a + c) / 2 + Vector((0, 0, 0.0016))), "SilverTape", rot=(0, 0, turn), bevel=0.0)
        b.box((long, 0.0075, 0.0050), tuple((a + c) / 2 + Vector((0, 0, 0.0020))), "SilverTape", rot=(0, 0, turn), bevel=0.002)
    pts = [at(-2.165, 0.004, -3.262), at(-2.17, 0.06, -3.281), at(-2.12, 0.105, -3.290)]
    x = -1.7
    while x < 4.3:
        pts.append(at(x, 0.101 + rng.uniform(-0.004, 0.003), -3.2905))
        x += 0.42
    pts += [at(4.36, 0.106, -3.286), at(4.455, 0.16, -3.05), at(4.488, 0.60, -2.60), at(4.488, 1.10, -2.46), at(4.480, 1.235, -2.44)]
    b.tube(pts, 0.0028, "CoilGrey", segs=5, step=0.12)
    for k in range(13):
        b.box((0.012, 0.009, 0.007), at(-1.9 + 0.47 * k + rng.uniform(-0.05, 0.05), 0.101, -3.295), "CandleWhite", bevel=0.001)

    # The heating: two pipes along the floor and up in the corner. The boiler is heard in them.
    for k in range(2):
        rod(b, [at(X1 - 0.035, 0.115 + 0.055 * k, 3.262), at(2.0, 0.115 + 0.055 * k, 3.262), at(X0 + 0.9, 0.115 + 0.055 * k, 3.262)], 0.013, paint, bend=0.02, segs=10)
        rod(b, [at(X1 - 0.035 - 0.06 * k, 0.0, 3.262), at(X1 - 0.035 - 0.06 * k, HIGH, 3.262)], 0.017, paint, segs=10)
    for x in (-3.0, -1.35, 1.35, 3.6):
        b.box((0.016, 0.030, 0.085), at(x, 0.143, 3.283), paint, bevel=0.002)
    # Mains, on the outside of the walls since 1962 and again since 2001.
    for x, z, yaw, y, plug in ((-2.30, Z0, 0, 0.32, None), (0.35, Z0, 0, 0.32, None), (X0, 2.62, 90, 0.32, "BlackPlastic"), (X0, -1.95, 90, 0.32, None), (X1, -2.64, -90, 1.05, None), (X1, -2.72, -90, 1.05, None), (X1, -2.80, -90, 1.05, None)):
        socket(b, x, y, z, yaw, plug)
    # Light switches by the door: one for the lamps by the board, one for those at the back.
    b.xform = Matrix.Translation(at(-2.45, 1.10, Z0))
    b.box((0.074, 0.022, 0.144), (0, -0.011, 0), "SocketIvory", bevel=0.004, segs=2)
    for z in (-0.034, 0.034):
        b.box((0.044, 0.007, 0.050), (0, -0.0235, z), "KeyLight", rot=(5 if z < 0 else -5, 0, 0), bevel=0.0015)
    b.xform = HOME
    # The bell over the door, and the loudspeaker nobody has the other end of.
    b.lathe([(0.0, 0.040), (0.045, 0.038), (0.062, 0.026), (0.066, 0.004), (0.060, 0.0)], "SchoolSteel", loc=at(-3.10, 2.42, Z0 + 0.012), rot=(90, 0, 0), segs=28)
    b.box((0.050, 0.030, 0.075), at(-2.98, 2.375, Z0 + 0.015), "SocketIvory", bevel=0.004)
    b.box((0.26, 0.10, 0.19), at(-2.35, 2.55, Z0 + 0.05), "SchoolOak", bevel=0.004)
    b.box((0.22, 0.004, 0.15), at(-2.35, 2.55, Z0 + 0.101), "SchoolCloth", bevel=0.001)
    save(m, "school_trim")


def school_window():
    """2.0 x 1.5 m in a wall of 0.32: a wide pane, and a narrow one that opens. The sill is a board."""
    m = kit.Model("SchoolWindow")
    b = m.root
    w, h, y, f, paint = 2.0, 1.5, 0.20, 0.055, "SchoolPaint"
    b.box((w + 0.12, 0.27, 0.030), (0, 0.095, -0.006), "SchoolOak", bevel=0.005, segs=2)
    for x in (-w / 2 + f / 2, 0.42, w / 2 - f / 2):
        upright(b, (f, 0.07, h), (x, y, h / 2), paint, bevel=0.003)
    for z in (f / 2 + 0.006, h - f / 2):
        b.box((w, 0.07, f), (0, y, z), paint, bevel=0.003)
    glass = m.part("Pane", weighted=False)
    for i, (lo, hi) in enumerate(((-w / 2 + f, 0.42 - f / 2), (0.42 + f / 2, w / 2 - f))):
        zl, zh, s = f + 0.008, h - f - 0.003, 0.042
        for x in (lo + s / 2, hi - s / 2):
            upright(b, (s, 0.045, zh - zl), (x, y - 0.014, (zl + zh) / 2), paint, bevel=0.004)
        for z in (zl + s / 2, zh - s / 2):
            b.box((hi - lo - 2 * s + 0.004, 0.045, s), ((lo + hi) / 2, y - 0.014, z), paint, bevel=0.004)
        glass.quad(hi - lo - 2 * s, zh - zl - 2 * s, ((lo + hi) / 2, y - 0.014, (zl + zh) / 2), "SchoolPane")
        if i:
            b.box((0.022, 0.008, 0.06), (lo + s / 2, y - 0.040, 0.62), "HandleAlu", bevel=0.002)
            b.box((0.014, 0.013, 0.12), (lo + s / 2, y - 0.054, 0.585), "HandleAlu", bevel=0.004, segs=2)
    for x in (-w / 2 + 0.005, w / 2 - 0.005):
        upright(b, (0.010, 0.17, h), (x, 0.085, h / 2), paint, bevel=0.001)
    b.box((w, 0.17, 0.010), (0, 0.085, h - 0.005), paint, bevel=0.001)
    save(m, "school_window")


def curtain(name, wide, cloth, folds, seed, loose=False):
    """Thick cloth from the days of the film projector. `cloth` metres of it are gathered in `wide`."""
    m = kit.Model("SchoolCurtain")
    rng = random.Random(seed)
    long, nx, ny = 1.86, folds * 8, 7
    phase = [rng.uniform(-0.5, 0.5) for _ in range(folds + 1)]
    size = [rng.uniform(0.75, 1.2) for _ in range(folds + 1)]
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rows = []
    for j in range(ny + 1):
        t, row = j / ny, []
        for i in range(nx + 1):
            u = i / nx
            k = min(folds - 1, int(u * folds))
            deep = (0.030 + 0.022 * t) * size[k]
            a = 2 * math.pi * (u * folds) + phase[k] * t
            x = (u - 0.5) * wide * (1.0 + 0.05 * t) + 0.012 * math.sin(2 * a) * t
            z = -long * t + 0.006 * math.sin(a) * t
            if loose:       # three hooks are gone at one end
                sag = max(0.0, 1.0 - u / 0.36)
                z -= 0.17 * sag ** 1.4 * (1 - 0.55 * t)
                deep *= 1 + 0.8 * sag
            row.append((tmp.verts.new((x, -0.045 + deep * math.sin(a), z)), u * cloth, long - long * t))
        rows.append(row)
    for a, c in zip(rows[:-1], rows[1:]):
        for i in range(nx):
            q = (a[i], c[i], c[i + 1], a[i + 1])
            face = tmp.faces.new([p[0] for p in q])
            for loop, p in zip(face.loops, q):
                loop[uv].uv = (p[1], p[2])
    m.root._merge(tmp, "SchoolCurtain", (0, 0, 0), (0, 0, 0))
    save(m, name)


def school_curtain_wide():
    curtain("school_curtain_wide", 1.00, 1.55, 8, 3)


def school_curtain_gathered():
    curtain("school_curtain_gathered", 0.40, 1.55, 7, 9)


def school_curtain_loose():
    curtain("school_curtain_loose", 1.06, 1.55, 8, 14, loose=True)


def school_curtain_rail():
    m = kit.Model("SchoolCurtainRail")
    b = m.root
    b.box((8.55, 0.028, 0.022), (0, -0.045, 0.012), "SchoolAlu", bevel=0.003)
    for k in range(8):
        b.box((0.022, 0.050, 0.030), (-4.1 + 1.17 * k, -0.025, 0.014), "SchoolAlu", bevel=0.003)
    save(m, "school_curtain_rail")


def school_door():
    """Origin at the hinges, on the floor: the leaf goes to +X. 0.90 wide, glass with wire in it."""
    m = kit.Model("SchoolDoor")
    b = m.root
    w, h, t = 0.886, 2.030, 0.042
    gx0, gx1, gz0, gz1 = 0.17, 0.72, 1.02, 1.80
    for x0, x1, z0, z1 in ((0.004, gx0, 0.012, h), (gx1, w, 0.012, h), (gx0, gx1, 0.012, gz0), (gx0, gx1, gz1, h)):
        b.box((x1 - x0, t, z1 - z0), ((x0 + x1) / 2, 0, (z0 + z1) / 2), "SchoolDoor", bevel=0.0012)
    for side in (-1, 1):
        for x0, x1, z0, z1 in ((gx0 - 0.02, gx0 + 0.008, gz0 - 0.02, gz1 + 0.02), (gx1 - 0.008, gx1 + 0.02, gz0 - 0.02, gz1 + 0.02), (gx0, gx1, gz0 - 0.02, gz0 + 0.008), (gx0, gx1, gz1 - 0.008, gz1 + 0.02)):
            b.box((x1 - x0, 0.010, z1 - z0), ((x0 + x1) / 2, side * (t / 2 + 0.004), (z0 + z1) / 2), "SchoolOak", bevel=0.002)
        # Where fifteen thousand hands and bags have been.
        b.box((w - 0.06, 0.0012, 0.24), (w / 2, side * (t / 2 + 0.0006), 0.150), "KickSteel", bevel=0.0)
        b.box((0.034, 0.0006, 0.30), (w - 0.020, side * (t / 2 + 0.0003), 1.20), "SchoolDoorEdge", bevel=0.0)
    hx = w - 0.065
    lever(b, hx, 1.05, -t / 2, -1)
    b.xform = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((-2 * hx, 0, 0))
    lever(b, hx, 1.05, -t / 2, 1)
    b.xform = HOME
    glass = m.part("Pane", weighted=False)
    glass.quad(gx1 - gx0, gz1 - gz0, ((gx0 + gx1) / 2, 0, (gz0 + gz1) / 2), "SchoolWired")
    wire = m.part("Wires", weighted=False)
    for k in range(1, 22):
        wire.box((0.0007, 0.0007, gz1 - gz0), (gx0 + 0.025 * k, 0.001, (gz0 + gz1) / 2), "ScrewZinc", bevel=0.0)
    for k in range(1, 31):
        wire.box((gx1 - gx0, 0.0007, 0.0007), ((gx0 + gx1) / 2, 0.001, gz0 + 0.025 * k), "ScrewZinc", bevel=0.0)
    # The lock was changed in 2005, and the old hole is filled.
    b.cyl(0.014, 0.006, (hx, -t / 2, 0.955), "BrassPin", rot=(90, 0, 0), segs=18, bevel=0.001)
    b.cyl(0.011, 0.0012, (hx, -t / 2, 1.215), "SchoolDoorEdge", rot=(90, 0, 0), segs=14)
    for z in (0.22, 1.80):
        b.cyl(0.0075, 0.10, (0.0, -t / 2 - 0.003, z), "HandleAlu", segs=12, bevel=0.001)
    m.marker("Label_Room", (0.445, -t / 2 - 0.0012, 1.905))
    save(m, "school_door")


def school_corridor():
    """What is seen of it through the glass: hooks, jackets, shoes, and a bench. Room coordinates."""
    m = kit.Model("SchoolCorridor")
    b = m.root
    far = -5.70
    rng = random.Random(8)
    b.box((8.0, 0.022, 0.12), at(-3.0, 1.45, far + 0.011), "SchoolOak", bevel=0.003)
    b.box((8.0, 0.30, 0.028), at(-3.0, 1.72, far + 0.15), "SchoolOak", bevel=0.003)
    b.box((8.0, 0.34, 0.034), at(-3.0, 0.42, far + 0.19), "SchoolBirch", bevel=0.005)
    for k in range(6):
        b.box((0.034, 0.30, 0.42), at(-6.7 + 1.48 * k, 0.21, far + 0.17), "SchoolTube", bevel=0.003)
    coats = ["SchoolJacketGreen", "SchoolJacketBlue", "SchoolJacketPink", "SchoolBagGrey", "SchoolBagRed", "SchoolJacketBlue"]
    x, k = -6.6, 0
    while x < 0.7:
        b.box((0.012, 0.060, 0.012), at(x, 1.45, far + 0.045), "ScrewZinc", bevel=0.002)
        b.box((0.012, 0.012, 0.050), at(x, 1.47, far + 0.072), "ScrewZinc", bevel=0.002)
        if rng.random() < 0.52:
            px, py, pz = at(x, 1.46, far + 0.05)
            hang(b, px, py, pz, rng.uniform(0.62, 0.86), 0.06, rng.uniform(0.15, 0.21), 0.075, rng.randint(4, 6), coats[k % len(coats)], seed=k + 3)
            k += 1
        x += rng.choice((0.17, 0.17, 0.34))
    for k in range(9):      # what was thrown up on the shelf, and the shoes under the bench
        x = -6.4 + 0.83 * k + rng.uniform(-0.2, 0.2)
        rounded(b, (rng.uniform(0.18, 0.28), 0.18, rng.uniform(0.08, 0.16)), at(x, 1.80, far + 0.16), coats[(k + 2) % 5], rot=(0, 0, rng.uniform(-30, 30)), r=0.05, crown=0.02, steps=2, cells=2)
        for d in (0.0, 0.10):
            rounded(b, (0.085, 0.25, 0.085), at(x + 0.25 + d, 0.043, far + 0.22 + rng.uniform(-0.03, 0.05)), ["RubberBlack", "SchoolBagRed", "SchoolCanvas"][k % 3], rot=(0, 0, rng.uniform(-25, 25)), r=0.035, steps=2, cells=2)
    b.box((0.62, 0.05, 0.62), at(1.9, 1.35, far + 0.025), "ExtinguisherRed", bevel=0.006)       # the hose
    save(m, "school_corridor")


def school_lamp():
    """1.27 m, two tubes over a white grid. Origin where it is screwed to the ceiling."""
    m = kit.Model("SchoolLamp")
    b = m.root
    white = "SchoolLampWhite"
    b.box((1.27, 0.19, 0.030), (0, 0, -0.015), white, bevel=0.003)
    for s in (-1, 1):
        b.box((1.27, 0.004, 0.075), (0, s * 0.112, -0.052), white, rot=(s * -14, 0, 0), bevel=0.001)
        b.box((0.012, 0.225, 0.078), (s * 0.635, 0, -0.050), white, bevel=0.002)
    for k in range(21):
        b.box((0.0016, 0.215, 0.030), (-0.60 + 0.06 * k, 0, -0.078), white, bevel=0.0)
    b.box((1.26, 0.002, 0.030), (0, 0, -0.078), white, bevel=0.0)
    for name, y, mat in (("GlowA", -0.052, "SchoolTubeGlow"), ("GlowB", 0.052, "SchoolTubeGlowOld")):
        m.part(name, weighted=False).cyl(0.013, 1.20, (-0.60, y, -0.048), mat, rot=(0, 90, 0), segs=8)
    save(m, "school_lamp")


# ------------------------------------------------------------------------ furniture
def school_table():
    """2001: two places, 1.6 x 0.75, 0.72 high, with a steel duct behind the screens. Sockets in it:
    Mouth_1 and Mouth_2 for the network, Mains and MainsB for power. The duct is at +Y."""
    m = kit.Model("SchoolTable")
    b = m.root
    w, d, h = 1.596, 0.75, 0.72
    b.box((w, d, 0.024), (0, 0, h - 0.012), "SchoolLaminate", bevel=0.0015)
    for x in (-1, 1):
        b.box((0.0025, d, 0.0245), (x * w / 2, 0, h - 0.012), "BeechWorn", bevel=0.0008)
        for y in (-0.31, 0.31):
            rod(b, [(x * 0.74, y, 0.012), (x * 0.74, y, h - 0.026)], 0.016, "SchoolTube", segs=10)
            b.cyl(0.020, 0.014, (x * 0.74, y, 0), "RubberBlack", segs=10, bevel=0.003)
        b.box((0.022, 0.60, 0.030), (x * 0.74, 0, h - 0.040), "SchoolTube", bevel=0.002)
    b.box((w, 0.0025, 0.0245), (0, -d / 2, h - 0.012), "BeechWorn", bevel=0.0008)
    b.box((w - 0.16, 0.018, 0.318), (0, 0.335, h - 0.181), "SchoolLaminate", bevel=0.002)
    b.box((w - 0.10, 0.060, 0.105), (0, 0.345, h + 0.053), "SchoolAlu", bevel=0.003)
    for k, x in enumerate((-0.40, 0.40)):
        # Two power sockets and one for the network, in a black frame, for each place.
        b.box((0.215, 0.004, 0.070), (x, 0.3135, h + 0.053), "PanelBlack", bevel=0.0015)
        for dx in (-0.070, -0.012):
            b.lathe([(0.0225, 0.0), (0.0195, 0.0010), (0.0185, 0.0004), (0, 0.0004)], "StripWhite", loc=(x + dx, 0.3112, h + 0.053), rot=(90, 0, 0), segs=16, side="up")
            for s in (-0.0095, 0.0095):
                b.cyl(0.0026, 0.0007, (x + dx + s, 0.3110, h + 0.053), "PortCavity", rot=(90, 0, 0), segs=8)
        b.box((0.030, 0.0045, 0.040), (x + 0.066, 0.3130, h + 0.053), "StripWhite", bevel=0.001)
        b.quad(0.0117, 0.0100, (x + 0.066, 0.3106, h + 0.050), "PortCavity")
        b.box((0.0088, 0.0012, 0.0008), (x + 0.066, 0.3104, h + 0.0465), "Gold", bevel=0.0)
        m.marker("Mouth_%d" % (k + 1), (x + 0.066, 0.3105, h + 0.050))
        m.marker("Mains_%d" % (k + 1), (x - 0.070, 0.3105, h + 0.053))
        m.marker("MainsB_%d" % (k + 1), (x - 0.012, 0.3105, h + 0.053))
    rng = random.Random(3)      # chewing gum under it, for those who look
    for _ in range(9):
        b.lathe([(0, -0.006), (0.006, -0.005), (0.010, -0.001), (0.010, 0.0)], ["CurlerPink", "GloveWhite", "TowelTeal"][rng.randrange(3)], loc=(rng.uniform(-0.6, 0.6), rng.uniform(-0.35, -0.1), h - 0.024), segs=7, side="down")
    save(m, "school_table")


def school_desk_old():
    """A pupils' desk for two, 1.40 x 0.64 and 0.74 high, with twenty years of pupils cut into it."""
    m = kit.Model("SchoolDeskOld")
    b = m.root
    w, d, h = 1.40, 0.64, 0.74
    b.box((w, d, 0.026), (0, 0, h - 0.013), "SchoolBirch", bevel=0.004, segs=2)
    for x in (-1, 1):
        rod(b, [(x * 0.60, -0.30, 0.018), (x * 0.60, 0.27, 0.018)], 0.015, "SchoolBlue", segs=10)
        rod(b, [(x * 0.60, 0.0, 0.018), (x * 0.60, 0.02, h - 0.028)], 0.018, "SchoolBlue", segs=10)
        b.box((0.030, 0.48, 0.026), (x * 0.60, 0, h - 0.040), "SchoolBlue", bevel=0.003)
        for y in (-0.30, 0.27):
            b.cyl(0.019, 0.024, (x * 0.60, y, 0), "RubberBlack", segs=10, bevel=0.004)
    b.box((1.20, 0.02, 0.05), (0, 0.01, 0.34), "SchoolBlue", bevel=0.003)
    b.box((1.24, 0.40, 0.006), (0, 0.02, h - 0.13), "SchoolBirch", bevel=0.001)
    for x in (-0.62, 0.0, 0.62):
        b.box((0.006, 0.40, 0.10), (x, 0.02, h - 0.08), "SchoolBirch", bevel=0.001)
    was, kit.TEXT_STEPS = kit.TEXT_STEPS, 1
    for text, size, x, y, turn in (("HATAR GLOSOR", 0.026, -0.16, -0.255, 4), ("MIA + J", 0.032, 0.47, -0.10, -12), ("8B -94", 0.028, -0.58, -0.10, 9), ("ÄR DET FREDAG", 0.018, 0.23, -0.275, -2)):
        b.text(text, size, (x, y, h + 0.0006), "PlugBeech", rot=(-90, 0, turn))
    kit.TEXT_STEPS = was
    save(m, "school_desk_old")


def school_table_single():
    """One place, 0.78 x 0.70: from the needlework room. It is 0.69 high, three less than the others."""
    m = kit.Model("SchoolTableSingle")
    b = m.root
    w, d, h = 0.78, 0.70, 0.69
    b.box((w, d, 0.030), (0, 0, h - 0.015), "DeskTop", bevel=0.004, segs=2)
    for x in (-1, 1):
        for y in (-1, 1):
            upright(b, (0.042, 0.042, h - 0.03), (x * 0.345, y * 0.305, (h - 0.03) / 2), "SchoolOak", bevel=0.003)
        b.box((0.022, 0.57, 0.09), (x * 0.345, 0, h - 0.075), "SchoolOak", bevel=0.002)
        b.box((0.65, 0.022, 0.09), (0, x * 0.305, h - 0.075), "SchoolOak", bevel=0.002)
    for k in range(9):       # a needle's holes, and a hot iron
        b.cyl(0.0016, 0.0003, (-0.30 + 0.031 * k, -0.30 + 0.002 * (k % 3), h), "PlugBeech", segs=6)
    b.box((0.10, 0.16, 0.0004), (0.27, -0.22, h + 0.0001), "TapeOld", rot=(0, 0, 24), bevel=0.0)
    save(m, "school_table_single")


def school_bench():
    """The long bench under the map, 2.74 x 0.72 and 0.76 high. The ninth form made it in the craft room."""
    m = kit.Model("SchoolBench")
    b = m.root
    w, h = 2.74, 0.76
    for k, y in enumerate((-0.24, 0.0, 0.24)):
        b.box((w - 0.006 * (k == 1), 0.238, 0.036), (0.002 * k, y, h - 0.018), "SchoolOak", bevel=0.004, segs=2)
    for x in (-1.24, -0.31, 1.22):
        for y in (-0.29, 0.29):
            upright(b, (0.07, 0.07, h - 0.036), (x, y, (h - 0.036) / 2), "SchoolBirch", bevel=0.004)
        b.box((0.045, 0.52, 0.09), (x, 0, h - 0.085), "SchoolBirch", bevel=0.003)
        b.box((0.045, 0.52, 0.07), (x, 0, 0.14), "SchoolBirch", bevel=0.003)
    b.box((2.5, 0.030, 0.09), (0, 0.295, h - 0.085), "SchoolBirch", bevel=0.003)
    b.box((2.5, 0.045, 0.07), (0, 0.0, 0.21), "SchoolBirch", bevel=0.003)
    save(m, "school_bench")


def chair(name, seat_mat, back_mat):
    """Bent tube and pressed birch, 0.45 to the seat. They stack, and look it."""
    m = kit.Model("SchoolChair")
    b = m.root
    for s in (-1, 1):
        rod(b, [(s * 0.215, -0.215, 0.012), (s * 0.170, -0.170, 0.425), (s * 0.170, 0.160, 0.415), (s * 0.170, 0.225, 0.79)], 0.011, "SchoolTube", bend=0.05, segs=8)
        rod(b, [(s * 0.170, 0.045, 0.418), (s * 0.215, 0.235, 0.012)], 0.011, "SchoolTube", segs=8)
        for x, y in ((0.215, -0.215), (0.215, 0.235)):
            b.cyl(0.0150, 0.026, (s * x, y, 0), "RubberBlack", segs=8, bevel=0.003)
    rod(b, [(-0.170, 0.02, 0.412), (0.170, 0.02, 0.412)], 0.010, "SchoolTube", segs=8)

    def shell(rows, mat):
        """A sheet of ply 9 mm thick: rows of points from side to side."""
        middle = len(rows[0]) // 2
        under = []
        for k, row in enumerate(rows):
            p, q = Vector(rows[max(0, k - 1)][middle]), Vector(rows[min(len(rows) - 1, k + 1)][middle])
            along = (q - p).normalized()
            n = Vector((0, -along.z, along.y)) * 0.009
            under.append([tuple(Vector(v) - n) for v in row])
        grid(b, rows, mat, both=True)
        grid(b, under, mat, both=True)
        edge = [r[0] for r in rows] + rows[-1][1:] + [r[-1] for r in rows[:-1]][::-1] + rows[0][1:-1][::-1]
        lower = [r[0] for r in under] + under[-1][1:] + [r[-1] for r in under[:-1]][::-1] + under[0][1:-1][::-1]
        grid(b, [edge + edge[:1], lower + lower[:1]], "SchoolBirchWorn", both=True)
    across = [-1.0, -0.72, -0.36, 0.0, 0.36, 0.72, 1.0]
    shell([[(x * w, y, z + 0.010 * x * x - 0.004) for x in across] for y, z, w in
           ((-0.225, 0.428, 0.150), (-0.212, 0.443, 0.185), (-0.17, 0.449, 0.200), (-0.05, 0.442, 0.200), (0.08, 0.436, 0.195), (0.155, 0.438, 0.180), (0.185, 0.446, 0.140))], seat_mat)
    shell([[(x * w, y - 0.022 * x * x + 0.004, z) for x in across] for y, z, w in
           ((0.176, 0.615, 0.150), (0.183, 0.632, 0.186), (0.196, 0.70, 0.196), (0.208, 0.762, 0.190), (0.216, 0.790, 0.160))], back_mat)
    save(m, name)


def school_chair():
    chair("school_chair", "SchoolBirch", "SchoolBirch")


def school_chair_blue():
    chair("school_chair_blue", "SchoolBlue", "SchoolBirch")


def swivel(name, seat, lean):
    m = kit.Model("SchoolSwivel")
    b = m.root
    for k in range(5):
        a = math.radians(72 * k + 11)
        c, s = math.cos(a), math.sin(a)
        b.box((0.27, 0.042, 0.028), (0.140 * c, 0.140 * s, 0.082), "BlackPlastic", rot=(0, 7, math.degrees(a)), bevel=0.006)
        b.cyl(0.024, 0.040, (0.262 * c - 0.02 * s, 0.262 * s + 0.02 * c, 0.024), "RubberBlack", rot=(90, 0, math.degrees(a) + 40 * k), segs=10, bevel=0.004)
    b.cyl(0.026, max(0.05, seat - 0.24), (0, 0, 0.085), "BlackPlastic", segs=12)
    b.cyl(0.014, seat - 0.13, (0, 0, 0.09), "Chrome", segs=10)
    b.box((0.17, 0.20, 0.030), (0, 0, seat - 0.062), "BlackPlastic", bevel=0.005)
    rounded(b, (0.43, 0.42, 0.062), (0, -0.01, seat - 0.024), "SchoolCloth", r=0.028, crown=0.010, sag=0.010, steps=2, cells=3)
    rod(b, [(0, 0.08, seat - 0.065), (0, 0.235, seat - 0.055), (0.006, 0.250 + lean, seat + 0.30)], 0.013, "BlackPlastic", bend=0.05, segs=8)
    rounded(b, (0.38, 0.050, 0.25), (0.008, 0.215 + lean, seat + 0.29), "SchoolCloth", rot=(-7, 2, 0), r=0.022, steps=2, cells=3)
    save(m, name)


def school_swivel():
    swivel("school_swivel", 0.47, 0.01)


def school_swivel_low():
    """The gas has gone out of it. Whoever comes last gets it."""
    swivel("school_swivel_low", 0.345, 0.035)


def school_teacher_desk():
    m = kit.Model("SchoolTeacherDesk")
    b = m.root
    w, d, h = 1.45, 0.72, 0.74
    b.box((w, d, 0.028), (0, 0, h - 0.014), "SchoolBirch", bevel=0.004, segs=2)
    b.box((w - 0.08, 0.018, 0.46), (0, -0.31, h - 0.26), "SchoolBirch", bevel=0.002)      # what the class sees
    scuffs(b, 6, 26, -0.6, 0.6, 0.25, 0.45, -0.3192)
    for x in (-1, 1):
        upright(b, (0.030, d - 0.10, h - 0.028), (x * 0.685, 0, (h - 0.028) / 2), "SchoolBirch", bevel=0.003)
    b.box((0.40, 0.54, 0.56), (0.46, 0.03, h - 0.31), "SchoolBirch", bevel=0.002)
    for k in range(4):
        z, out = h - 0.095 - 0.135 * k, 0.03 if k == 2 else 0.0
        b.box((0.38, 0.014, 0.125), (0.46, 0.306 + out, z), "SchoolBirchWorn", bevel=0.002)
        if out:       # one that is not pushed in
            b.box((0.350, 0.060, 0.095), (0.46, 0.304, z - 0.008), "SchoolBirch", bevel=0.001)
        b.box((0.09, 0.016, 0.012), (0.46, 0.320 + out, z + 0.02), "SchoolOak", bevel=0.003)
    b.cyl(0.007, 0.003, (0.62, 0.314, h - 0.075), "BrassPin", rot=(-90, 0, 0), segs=12)
    save(m, "school_teacher_desk")


def school_overhead():
    """The overhead projector on its cart. The bulb is new; the fan is from 1983."""
    m = kit.Model("SchoolOverhead")
    b = m.root
    for x in (-0.23, 0.23):
        for y in (-0.21, 0.21):
            rod(b, [(x, y, 0.05), (x, y, 0.70)], 0.011, "SchoolTube", segs=8)
            b.cyl(0.026, 0.020, (x - 0.010, y, 0.027), "RubberBlack", rot=(0, 90, 25 if x > 0 else -40), segs=12, bevel=0.003)
    for z in (0.20, 0.70):
        b.box((0.52, 0.48, 0.018), (0, 0, z), "SchoolOak", bevel=0.003)
    b.box((0.33, 0.36, 0.24), (0, 0, 0.831), "SchoolSteel", bevel=0.008, segs=2)
    b.box((0.29, 0.29, 0.006), (0, 0, 0.953), "BlackPlastic", bevel=0.001)
    b.quad(0.262, 0.262, (0, 0, 0.9565), "SpitGlass", rot=(-90, 0, 0))
    for k in range(9):
        b.box((0.10, 0.002, 0.006), (-0.08, -0.181, 0.76 + 0.014 * k), "PortCavity", bevel=0.0)
    b.box((0.028, 0.012, 0.018), (0.12, -0.184, 0.80), "KeyStop", bevel=0.002)
    rod(b, [(0.140, 0.165, 0.93), (0.140, 0.165, 1.36)], 0.010, "SchoolAlu", segs=8)
    b.box((0.036, 0.22, 0.030), (0.112, 0.070, 1.330), "BlackPlastic", rot=(0, 0, -16), bevel=0.004)
    b.box((0.10, 0.10, 0.06), (0.075, -0.030, 1.325), "BlackPlastic", bevel=0.006)
    b.cyl(0.040, 0.030, (0.075, -0.030, 1.268), "BlackPlastic", segs=18, bevel=0.003)
    b.box((0.105, 0.006, 0.100), (0.075, -0.045, 1.390), "MirrorEdge", rot=(-45, 0, 0), bevel=0.001)
    # A film with a drawing, not put straight, and the box with the rest of them.
    b.box((0.21, 0.297, 0.0004), (0.02, 0.01, 0.9572), "ClearPlastic", rot=(0, 0, 9), bevel=0.0)
    b.box((0.26, 0.33, 0.07), (-0.05, 0.02, 0.246), "Greyboard", rot=(0, 0, -7), bevel=0.003)
    for k in range(5):
        b.cyl(0.0055, 0.13, (0.14 + 0.014 * k, -0.02 + 0.01 * (k % 2), 0.215), ["PrintRed", "PenBlue", "LeafGreen", "PrintDark", "PenBlue"][k], rot=(90, 0, 8 * k), segs=8)
    save(m, "school_overhead")


def school_chalkboard():
    """Three boards, 4.0 m opened. The left wing stands out a little from the wall. Origin at the lower edge."""
    m = kit.Model("SchoolChalkboard")
    b = m.root
    for x, w, turn, y in ((0.0, 2.0, 0.0, -0.030), (-1.505, 1.0, 5.0, -0.074), (1.503, 1.0, 0.0, -0.030)):
        b.xform = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        b.box((w - 0.03, 0.014, 1.17), (0, 0, 0.60), "SchoolBoard", bevel=0.0)
        for z in (0.012, 1.188):
            b.box((w, 0.028, 0.024), (0, 0, z), "SchoolAlu", bevel=0.003)
        for s in (-1, 1):
            b.box((0.020, 0.0282, 1.19), (s * (w / 2 - 0.010), 0, 0.60), "SchoolAlu", bevel=0.003)
        b.xform = HOME
    b.box((2.0, 0.075, 0.012), (0, -0.075, -0.010), "SchoolAlu", bevel=0.003)
    rng = random.Random(2)
    for k in range(7):
        mat = {2: "KeyBack", 4: "CurlerPink"}.get(k, "CandleWhite")
        b.cyl(0.0052, rng.uniform(0.02, 0.07), (-0.75 + 0.21 * k + rng.uniform(-0.06, 0.06), -0.085, 0.0015), mat, rot=(0, 90, rng.uniform(-20, 20)), segs=7)
    b.box((0.13, 0.055, 0.030), (0.72, -0.076, 0.024), "SchoolOak", rot=(0, 0, 6), bevel=0.003)
    b.box((0.13, 0.055, 0.014), (0.72, -0.076, 0.003), "MopGrey", rot=(0, 0, 6), bevel=0.002)
    # What the sponge has left: long streaks that lie close together and end where the arm did, so that no patch has an edge.
    for x, z, w, rows, turn in ((-0.45, 0.42, 0.72, 9, 7), (0.30, 0.30, 0.55, 7, -5), (-0.1, 0.72, 0.5, 6, 3)):
        for k in range(rows):
            up = (k - (rows - 1) / 2) * 0.027
            side = 1.0 - abs(up) * 2.2
            b.box((w * side * rng.uniform(0.62, 1.12), 0.0002, rng.uniform(0.004, 0.015)), (x + rng.uniform(-0.09, 0.09), -0.0372, z + up + rng.uniform(-0.005, 0.005)),
                  "SchoolBoardWiped", rot=(0, turn + rng.uniform(-2.5, 2.5), 0), bevel=0.0)
    m.marker("Chalk_Middle", (0, -0.0380, 0.60))
    m.marker("Chalk_Right", (1.503, -0.0380, 0.60))
    # The roller over it, for the film screen and for maps.
    b.cyl(0.036, 2.05, (-1.02, -0.085, 1.44), "SchoolCanvas", rot=(0, 90, 0), segs=16)
    b.box((2.10, 0.018, 0.026), (0, -0.050, 1.405), "SchoolOak", bevel=0.003)
    for s in (-1, 1):
        b.box((0.024, 0.12, 0.10), (s * 1.045, -0.060, 1.445), "SchoolSteel", bevel=0.004)
    rod(b, [(0.35, -0.052, 1.39), (0.355, -0.055, 1.10)], 0.0016, "CordWhite", segs=5)
    b.lathe([(0, 0), (0.012, 0.004), (0.012, 0.022), (0.004, 0.034), (0, 0.034)], "SchoolOak", loc=(0.355, -0.055, 1.07), segs=10)
    save(m, "school_chalkboard")


MAKERS = [school_trim, school_window, school_curtain_wide, school_curtain_gathered, school_curtain_loose, school_curtain_rail, school_door, school_corridor, school_lamp,
          school_table, school_desk_old, school_table_single, school_bench, school_chair, school_chair_blue, school_swivel, school_swivel_low, school_teacher_desk,
          school_overhead, school_chalkboard]


def make(makers):
    for function in makers:
        if not ONLY or function.__name__ in ONLY:
            print("MAKING", function.__name__, flush=True)
            function()


if __name__ == "__main__":
    write_materials()
    make(MAKERS)
    print("SCHOOL_MODELS_OK")
