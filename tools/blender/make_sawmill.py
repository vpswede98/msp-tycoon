"""The sawmill's office: the hut's own parts, the furniture and what has been left there.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill.py

Only some of them:  set ONLY=sawmill_desk,sawmill_finds  before the command.

An office that the saw is slowly taking over. Most of the furniture is his own timber. The front
faces -Y. Things that stand have their origin at the bottom centre, things on a wall have it on the
wall with the room at -Y. sawmill_trim.glb and sawmill_drifts.glb are written in room coordinates,
those of tools/godot/build_sawmill.gd, through at(x, y, z). Also writes its own materials to
game/materials/. The sawdust that lies thin on everything is not here: sawmill_room.gd draws it.

Markers: sawmill_desk_things (Label_Pad, Label_Spike), sawmill_samples (Label_1..5), sawmill_finds
(Label_Head, Label_1..6), sawmill_orders (Label_1..3, Sheet_1..3), sawmill_binders (Label_01..14),
sawmill_airline (Label_Sign), sawmill_fuses (Label_Strip).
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
os.environ["ONLY"] = "nothing"      # make_clinic.py builds when it is loaded. Only its helpers are wanted.
import kit  # noqa: E402
from make_clinic import at, letters, lever, ribbon, rod, rounded, screw, scuffs, upright  # noqa: E402
os.environ["ONLY"] = _only

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in _only.split(",") if n]
MATERIAL_OUT = os.path.normpath(os.path.join(HERE, "..", "..", "game", "materials"))
kit.TEXT_STEPS = 3
HOME = Matrix.Identity(4)
MAKERS = {}

# name: (colour, metallic, roughness, shader, its parameters)
OWN = {
    "SawTrim": ("#8A7250", 0.0, 0.55, "wood", {"grain": "#64503A", "varnish": 0.5}),
    "SawFrame": ("#B9AD8E", 0.0, 0.5, "surface", {"dust": 0.3, "rough_var": 0.2}),
    "SawPine": ("#CBB286", 0.0, 0.78, "wood", {"grain": "#A3845A", "knots": 0.9}),
    "SawPineOld": ("#A18A66", 0.0, 0.7, "wood", {"grain": "#75603F", "knots": 0.8}),
    "SawPineOiled": ("#936F4A", 0.0, 0.42, "wood", {"grain": "#5E452B", "knots": 0.9, "varnish": 0.9}),
    "SawPineRubbed": ("#B08D61", 0.0, 0.34, "wood", {"grain": "#805A31", "knots": 0.3, "varnish": 0.8}),
    "SawPineGrey": ("#7F7565", 0.0, 0.85, "wood", {"grain": "#5A5145", "knots": 0.8}),
    "SawPly": ("#B5A17C", 0.0, 0.7, "wood", {"grain": "#94754A"}),
    "SawBark": ("#4E3A2A", 0.0, 0.95, "surface", {"dust": 0.2, "speckle": 0.5, "grain_depth": 0.0016, "grain_scale": 90.0}),
    "SawEnd": ("#C7A36B", 0.0, 0.85, "surface", {"dust": 0.1, "speckle": 0.35, "grain_depth": 0.0002, "grain_scale": 300.0}),
    "SawRing": ("#A67B45", 0.0, 0.85, "surface", {"dust": 0.1, "speckle": 0.3}),
    "SawSteel": ("#707A72", 0.0, 0.45, "surface", {"dust": 0.25, "rough_var": 0.2}),
    "SawSteelDark": ("#4C5450", 0.0, 0.5, "surface", {"dust": 0.2, "rough_var": 0.2}),
    "SawSteelInside": ("#A9A996", 0.0, 0.55, "surface", {"dust": 0.3, "rough_var": 0.2}),
    "SawIron": ("#4A4643", 0.7, 0.6, "surface", {"dust": 0.1, "rough_var": 0.3, "speckle": 0.2}),
    "SawRust": ("#6B4029", 0.1, 0.9, "surface", {"speckle": 0.45, "dust": 0.05, "grain_depth": 0.0002, "grain_scale": 500.0}),
    "SawFoam": ("#C6A45C", 0.0, 0.8, "surface", {"speckle": 0.25, "dust": 0.2, "grain_depth": 0.0006, "grain_scale": 180.0}),
    "SawPhone": ("#74332B", 0.0, 0.4, "surface", {"dust": 0.05, "rough_var": 0.25, "grain_depth": 0.00004}),
    "SawPhoneDark": ("#4A211D", 0.0, 0.5, "surface", {"dust": 0.05}),
    "SawKeyCream": ("#CFC4A6", 0.0, 0.5, "surface", {"dust": 0.05}),
    "SawOrange": ("#C05F2A", 0.0, 0.5, "surface", {"dust": 0.2, "rough_var": 0.2}),
    "SawOrangeCloth": ("#BE6430", 0.0, 0.9, "surface", {"dust": 0.15, "speckle": 0.25, "grain_depth": 0.0002, "grain_scale": 900.0}),
    "SawReflex": ("#B9BAB0", 0.0, 0.35, "surface", {"dust": 0.1, "speckle": 0.15}),
    "SawOilskin": ("#4B5A43", 0.0, 0.78, "surface", {"dust": 0.45, "rough_var": 0.5, "speckle": 0.3, "grain_depth": 0.0002, "grain_scale": 700.0}),     # the same cloth after fifteen years on a hook in here
    "SawOilcloth": ("#4B5A43", 0.0, 0.45, "surface", {"dust": 0.12, "rough_var": 0.3}),
    "SawWool": ("#6B6256", 0.0, 0.95, "surface", {"speckle": 0.5, "dust": 0.1, "grain_depth": 0.0004, "grain_scale": 450.0}),
    "SawBoot": ("#384236", 0.0, 0.5, "surface", {"dust": 0.35, "rough_var": 0.3}),
    "SawBootSole": ("#8C7B55", 0.0, 0.8, "surface", {"dust": 0.3}),
    "SawLeather": ("#8E6A42", 0.0, 0.8, "surface", {"dust": 0.2, "speckle": 0.25, "rough_var": 0.2, "grain_depth": 0.0002, "grain_scale": 400.0}),
    "SawHose": ("#4C6C85", 0.0, 0.5, "surface", {"dust": 0.2}),
    "SawEnamel": ("#D2CBB4", 0.0, 0.28, "surface", {"dust": 0.1, "rough_var": 0.15}),
    "SawEnamelBlue": ("#2E4560", 0.0, 0.28, "surface", {"dust": 0.1}),
    "SawEnamelRed": ("#8A3428", 0.0, 0.3, "surface", {"dust": 0.1}),
    "SawTowel": ("#A9A48F", 0.0, 0.95, "surface", {"speckle": 0.4, "dust": 0.1, "grain_depth": 0.0005, "grain_scale": 520.0}),
    "SawKitchen": ("#AEB39A", 0.0, 0.45, "surface", {"dust": 0.15, "rough_var": 0.25}),
    "SawKitchenTop": ("#8C8574", 0.0, 0.4, "surface", {"dust": 0.2, "speckle": 0.25, "rough_var": 0.3}),
    "SawTinRed": ("#8E3527", 0.0, 0.4, "surface", {"dust": 0.15, "rough_var": 0.25}),
    "SawTinGold": ("#B08E4B", 0.6, 0.4, "surface", {"dust": 0.15}),
    "SawBinderBlack": ("#2A2A2B", 0.0, 0.6, "surface", {"dust": 0.35, "speckle": 0.15}),
    "SawBinderGreen": ("#40534A", 0.0, 0.65, "surface", {"dust": 0.35, "speckle": 0.15}),
    "SawBinderRed": ("#6E3029", 0.0, 0.65, "surface", {"dust": 0.35, "speckle": 0.15}),
    "SawBinderGrey": ("#77776E", 0.0, 0.7, "surface", {"dust": 0.35, "speckle": 0.35}),
    "SawPorcelain": ("#D8D4C4", 0.0, 0.18, "surface", {"dust": 0.1}),
    "SawBrass": ("#A08040", 0.8, 0.4, "surface", {"dust": 0.1}),
    "SawBoards": ("#6F5B40", 0.0, 0.85, "wood", {"grain": "#483A28", "knots": 0.9}),
}
for _name, (_colour, _metal, _rough, _shader, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _metal, _rough, 0.0, 1.0)
kit.MATERIALS.update({
    "SawPane": ("#B9BBAE", 0.0, 0.1, 0.0, 0.15),
    "Sawdust": ("#C9A66C", 0.0, 1.0, 0.0, 1.0),
    "SawCoverGlow": ("#F6E3B4", 0.0, 0.5, 1.5, 1.0),
    "SawBulbGlow": ("#FFDCA6", 0.0, 0.4, 2.2, 1.0),
})


def write_materials():
    """The same .tres files tools/godot/make_materials.py writes for everything else."""
    def rgb(h):
        return "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))

    def write(name, shader, params):
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
        lines += ["shader_parameter/%s = %s" % (k, rgb(v) if isinstance(v, str) else repr(float(v))) for k, v in params.items()]
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
    for name, (colour, metal, rough, shader, extra) in OWN.items():
        params = {"base": colour, "roughness": rough} if shader == "wood" else {"albedo": colour, "roughness": rough, "metallic": metal}
        params.update(extra)
        write(name, shader, params)
    write("Sawdust", "sawmill_heap", {})
    write("SawPane", "sawmill_pane", {})
    write("SawmillWall", "sawmill_wall", {})
    write("SawmillFloor", "sawmill_floor", {})
    write("SawmillConcrete", "sawmill_floor", {"concrete": 1.0})
    write("SawmillCeiling", "wall_block", {"blocks": 0.0, "paint": "#BEBBAF", "patch_size": 0.0})
    write("SawmillBoards", "sawmill_boards", {})


def model(function):
    MAKERS[function.__name__] = function
    return function


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


# ------------------------------------------------------------------------ helpers
def extrude(part, shape, z0, z1, mat, end=None):
    """A length of moulding: shape is its cross-section (x, y), anticlockwise from above."""
    n = len(shape)
    for i in range(n):
        (ax, ay), (bx, by) = shape[i], shape[(i + 1) % n]
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        far = math.hypot(bx - ax, by - ay)
        points = [(ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)]
        face = tmp.faces.new([tmp.verts.new(p) for p in points])
        for loop, (u, v) in zip(face.loops, ((z0, 0.0), (z0, far), (z1, far), (z1, 0.0))):
            loop[uv].uv = (u + 0.37, v + 0.11 * i)
        part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))
    part.poly([(x, y, z1) for x, y in shape], end or mat)
    part.poly([(x, y, z0) for x, y in reversed(shape)], end or mat)


def grid(part, rows, mat, both=False):
    """A sheet of cloth or a heap through rows of points. It faces the side the rows run anticlockwise on."""
    for turned in ((False, True) if both else (False,)):
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        made = [[tmp.verts.new(p) for p in row] for row in rows]
        for a, b in zip(made[:-1], made[1:]):
            for i in range(len(a) - 1):
                corners = [a[i], a[i + 1], b[i + 1], b[i]]
                # Where the points of a row meet in one, as at the top of a heap, it is a triangle. Skipped, it is a hole.
                kept = []
                for v in corners:
                    if all((v.co - o.co).length > 1e-6 for o in kept):
                        kept.append(v)
                if len(kept) < 3:
                    continue
                corners = kept
                face = tmp.faces.new(reversed(corners) if turned else corners)
                for loop in face.loops:
                    loop[uv].uv = (loop.vert.co.x + loop.vert.co.y, loop.vert.co.z + loop.vert.co.y)
        part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def heap(part, cx, cy, z, rx, ry, high, seed, mat="Sawdust", turn=0.0):
    """Sawdust where it has run together: steep in the middle, thin and ragged at the edge."""
    rng = random.Random(seed)
    segs, rings = 44, 11
    lumps = [(rng.uniform(0, 6.28), rng.randint(2, 5), rng.uniform(0.04, 0.12)) for _ in range(4)]
    rows = []
    for k in range(rings + 1):
        t = max(k / rings, 0.001)   # not quite 0: grid() leaves out what has no width, and every heap had a hole in its top
        row = []
        for j in range(segs + 1):
            a = 2 * math.pi * (j % segs) / segs
            edge = 1.0 + sum(size * math.sin(count * a + phase) for phase, count, size in lumps)
            r = t * edge
            # The top is round, and the ripples are down on its sides: where they met in the middle there was a star.
            top = (1 - math.sqrt(t * t + 0.012)) / (1 - math.sqrt(0.012))
            ripple = 0.10 * math.sin(9 * a + 5 * t + seed) * min(1.0, max(0.0, (t - 0.25) / 0.45)) ** 2
            h = high * max(0.0, top) ** 1.25 * (1 + ripple) - (0.002 if k == rings else 0.0)
            x, y = r * rx * math.cos(a), r * ry * math.sin(a)
            row.append((cx + x * math.cos(turn) - y * math.sin(turn), cy + x * math.sin(turn) + y * math.cos(turn), z + h))
        rows.append(row)
    grid(part, rows[::-1], mat)


def ridge(part, p0, p1, z, wide, high, seed, mat="Sawdust"):
    """The same along the foot of a wall. Half of it stands inside the wall, where nobody sees it."""
    rng = random.Random(seed)
    a, b = Vector((p0[0], p0[1], z)), Vector((p1[0], p1[1], z))
    length = (b - a).length
    d = (b - a).normalized()
    side = Vector((-d.y, d.x, 0))
    count = max(4, int(length / 0.028))
    waves = [(rng.uniform(0, 6.28), rng.uniform(2.0, 11.0), rng.uniform(0.12, 0.34)) for _ in range(4)]
    rows = []
    for i in range(count + 1):
        s = length * i / count
        much = max(0.10, 0.62 + sum(k * math.sin(f * s + ph) for ph, f, k in waves)) * min(1.0, 4.0 * min(s, length - s) / length + 0.12)
        row = []
        for u, h in ((-1.0, -0.05), (-0.62, 0.17), (-0.30, 0.52), (0.0, 0.95), (0.30, 0.52), (0.62, 0.17), (1.0, -0.05)):
            row.append(a + d * s + side * (u * wide * (0.45 + 0.75 * much)) + Vector((0, 0, h * high * much)))
        rows.append(row)
    grid(part, rows, mat)


def hang(part, x, y, top, long, w0, w1, deep, folds, mat, seed=1):
    """A coat on a hook: gathered at the top, and it falls in folds."""
    rng = random.Random(seed)
    phase = rng.uniform(0, 6.28)
    segs = 28
    rows = []
    for k in range(10):
        t = k / 9
        w = w0 + (w1 - w0) * min(1.0, t * 2.2) ** 0.7
        dd = deep * (0.35 + 0.65 * min(1.0, t * 2.0))
        row = []
        for j in range(segs + 1):
            a = 2 * math.pi * (j % segs) / segs
            f = 1 + 0.16 * min(1.0, t * 1.6) * math.sin(folds * a + phase + 0.8 * t)
            row.append((x + w * f * math.cos(a) + 0.012 * math.sin(3 * t + phase), y - deep * 0.9 + dd * f * math.sin(a), top - long * t - 0.012 * math.sin(2 * a + phase) * t))
        rows.append(row)
    grid(part, rows, mat, both=True)
    part.poly([(p[0], p[1], p[2]) for p in rows[0][:-1]], mat)


def sleeve(part, x, side, mat, seed):
    """An empty sleeve in one piece from the shoulder to the cuff. It bends a little forward at the elbow, where the cloth lies in folds."""
    rng = random.Random(seed)
    phase = rng.uniform(0, 6.28)
    #      along x, out from the wall, down, radius
    path = [(0.000, -0.070, -0.120, 0.006), (0.004, -0.088, -0.140, 0.036), (0.008, -0.102, -0.200, 0.047), (0.012, -0.110, -0.300, 0.052), (0.014, -0.116, -0.390, 0.052),
            (0.016, -0.122, -0.425, 0.057), (0.017, -0.124, -0.450, 0.050), (0.017, -0.126, -0.475, 0.056), (0.018, -0.124, -0.520, 0.050), (0.016, -0.118, -0.620, 0.047),
            (0.014, -0.114, -0.690, 0.048), (0.014, -0.114, -0.705, 0.046), (0.014, -0.114, -0.690, 0.041), (0.014, -0.116, -0.600, 0.036)]
    segs = 18
    rows = []
    for k, (dx, y, z, r) in enumerate(path):
        rows.append([(x + side * dx + r * (1 + 0.09 * math.sin(3 * a + phase + 0.5 * k)) * math.cos(a), y + 0.86 * r * (1 + 0.09 * math.sin(3 * a + phase + 0.5 * k)) * math.sin(a),
                      z - 0.010 * math.sin(a + phase) * min(1.0, k / 3)) for a in (2 * math.pi * (j % segs) / segs for j in range(segs + 1))])
    grid(part, rows, mat, both=True)


def socket(b, x, y, z, yaw, plug=None):
    """A Schuko socket on the wall, with or without a plug in it. Room coordinates."""
    b.xform = Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    b.box((0.066, 0.034, 0.066), (0, -0.017, 0), "StripWhite", bevel=0.004, segs=2)
    b.lathe([(0.0270, -0.0005), (0.0285, 0.0012), (0.0265, 0.0020), (0.0225, 0.0010), (0.0205, -0.0085), (0, -0.0085)], "StripWhite", loc=(0, -0.0340, 0), rot=(90, 0, 0), segs=24, side="up")
    for dx in (-0.0095, 0.0095):
        b.cyl(0.0026, 0.0005, (dx, -0.0257, 0), "PortCavity", rot=(90, 0, 0), segs=8)
    if plug:
        b.cyl(0.0185, 0.026, (0, -0.0300, 0), plug, rot=(90, 0, 0), segs=18, bevel=0.003)
        b.cyl(0.0050, 0.016, (0, -0.0470, -0.012), plug, rot=(180, 0, 0), segs=10, bevel=0.001)
    b.xform = HOME


# ------------------------------------------------------------------------ the house
@model
def sawmill_trim():
    m = kit.Model("SawmillTrim")
    b = m.root
    trim, high, west = "SawTrim", 2.32, -2.80

    def flat(x0, x1, y0, y1, z, look, mat=trim, thick=0.008):
        """A strip on a wall that runs along x. look: +1 when the wall faces +z."""
        size = (x1 - x0, thick, y1 - y0)
        if size[2] > size[0]:
            upright(b, size, at((x0 + x1) / 2, (y0 + y1) / 2, z + look * thick / 2), mat, bevel=0.0015)
        else:
            b.box(size, at((x0 + x1) / 2, (y0 + y1) / 2, z + look * thick / 2), mat, bevel=0.0015)

    def side(z0, z1, y0, y1, x, look, mat=trim, thick=0.008):
        """The same on a wall that runs along z. look: +1 when it faces +x."""
        if y1 - y0 > z1 - z0:
            b.box((y1 - y0, z1 - z0, thick), at(x + look * thick / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, rot=(0, 90, 0), bevel=0.0015)
        else:
            b.box((z1 - z0, thick, y1 - y0), at(x + look * thick / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, rot=(0, 0, 90), bevel=0.0015)
    # Skirting and ceiling strips, then one over every joint between the boards. They came 1.2 m wide.
    foot = 0.055
    for x0, x1 in ((0, 1.62), (1.623, 4.80)):
        flat(x0, x1, 0, foot, west, 1)
        flat(x0, x1, 0, foot, 0, -1)
    flat(-1.5, -0.1, 0, foot, west, 1)
    flat(-0.29, -0.1, 0, foot, 0, -1)
    side(west, 0, 0, foot, 4.80, -1)
    side(west, 0, 0, foot, -1.50, 1)
    side(west, -1.33, 0, foot, 0, 1)
    side(west, -1.33, 0, foot, -0.10, -1)
    for x0, x1 in ((0, 4.80), (-1.5, -0.1)):
        flat(x0, x1, high - 0.035, high, west, 1)
        flat(x0, x1, high - 0.035, high, 0, -1)
    for x, look in ((4.80, -1), (-1.50, 1), (0, 1), (-0.10, -1)):
        side(west, 0, high - 0.035, high, x, look)
    for x in (0.55, 3.02, 4.22):
        flat(x - 0.02, x + 0.02, foot, high - 0.035, west, 1)
    for x in (0.02, 1.20, 2.40 + 0.35, 3.94):
        flat(x - 0.02, x + 0.02, foot, high - 0.035, 0, -1)
    side(-1.46, -1.42, foot, high - 0.035, 4.80, -1)
    side(-1.42, -1.38, foot, high - 0.035, -1.50, 1)
    for x in (-0.70,):
        flat(x - 0.02, x + 0.02, foot, high - 0.035, west, 1)

    # The opening between the rooms. The hinges are still there, painted over, and one screw is out.
    for z in (-1.27, -0.25):
        s = 1 if z < -1 else -1
        b.box((2.02, 0.016, 0.116), at(-0.05, 1.01, z + s * 0.008), "SawFrame", rot=(0, 90, 0), bevel=0.002)
        for x, look in ((0, 1), (-0.10, -1)):
            side(min(z, z - s * 0.062), max(z, z - s * 0.062), 0, 2.075, x, look, "SawFrame", 0.012)
    b.box((0.116, 1.02, 0.016), at(-0.05, 2.012, -0.76), "SawFrame", bevel=0.002)
    for x, look in ((0, 1), (-0.10, -1)):
        side(-1.332, -0.188, 2.014, 2.078, x, look, "SawFrame", 0.0125)
    for y in (0.24, 1.72):
        b.box((0.070, 0.0022, 0.090), at(-0.045, y, -0.2672), "SawFrame", bevel=0.0008)
        b.cyl(0.0060, 0.094, at(-0.004, y - 0.047, -0.2735), "SawFrame", segs=12, bevel=0.001)
        for dy in (-0.03, 0.0, 0.03):
            if (y, dy) != (1.72, 0.03):
                b.cyl(0.0038, 0.0010, at(-0.045, y + dy, -0.2682), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # The threshold is worn to a hollow in the middle.
    b.box((0.120, 0.33, 0.017), at(-0.05, 0.0085, -1.10), "SawPineOiled", rot=(0, 0, 0), bevel=0.004)
    b.box((0.120, 0.38, 0.0125), at(-0.05, 0.0062, -0.745), "SawPineRubbed", bevel=0.004)
    b.box((0.120, 0.30, 0.017), at(-0.05, 0.0085, -0.405), "SawPineOiled", bevel=0.004)
    # Round the entrance.
    for x in (-1.25, -0.35):
        s = 1 if x < -1 else -1
        upright(b, (0.014, 0.12, 2.02), at(x + s * 0.007, 1.01, 0.045), "SawFrame", bevel=0.002)
        flat(min(x, x - s * 0.06), max(x, x - s * 0.06), 0, 2.08, 0, -1, "SawFrame", 0.012)
    flat(-1.31, -0.29, 2.018, 2.08, 0, -1, "SawFrame", 0.0125)
    b.box((0.90, 0.12, 0.014), at(-0.80, 2.013, 0.045), "SawFrame", bevel=0.002)
    b.box((0.90, 0.10, 0.018), at(-0.80, 0.009, 0.060), "KickSteel", bevel=0.003)

    # Mains: for the coffee, the printer, and under the strip over the desk.
    socket(b, 1.10, 0.98, 0, 180, "BlackPlastic")
    socket(b, 3.93, 0.30, 0, 180, "BlackPlastic")
    socket(b, 0.20, 0.34, 0, 180, "StripWhite")
    m.marker("Lead_Coffee", at(1.10, 0.9525, -0.047), rot=(90, 0, 0))     # where the lead comes out of the plug, downward
    m.marker("Lead_Printer", at(3.93, 0.2725, -0.047), rot=(90, 0, 0))
    # Surface-mounted wiring, clipped up. It is a site hut: nothing is in the walls.
    for x, z, look in ((1.10, 0, -1), (3.93, 0, -1)):
        y0 = 1.01 if x < 2 else 0.33
        rod(b, [at(x, y0, look * 0.007), at(x, high - 0.06, look * 0.007)], 0.0040, "StripWhite", segs=6)
        for k in range(int((high - y0) / 0.28)):
            b.box((0.014, 0.010, 0.006), at(x, y0 + 0.12 + 0.28 * k, look * 0.006), "StripWhite", bevel=0.001)
    rod(b, [at(0.20, 0.37, -0.007), at(0.20, 1.02, -0.007), at(0.115, 1.06, -0.007), at(0.012, 1.10, -0.012)], 0.0040, "StripWhite", segs=6)
    # The switch by the opening, in a frame that has been touched by hands with resin on them.
    b.xform = Matrix.Translation(at(0, 1.06, -1.40)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    b.box((0.066, 0.030, 0.066), (0, -0.015, 0), "StripWhite", bevel=0.004, segs=2)
    b.box((0.044, 0.006, 0.048), (0, -0.0318, 0), "KeyLight", rot=(4, 0, 0), bevel=0.0015)
    b.box((0.110, 0.0006, 0.130), (0.006, -0.0004, -0.012), "SawPineOld", bevel=0.0)
    b.xform = HOME

    # The hole. Drilled in a hurry for a cable that should only be there over the winter of 2003, and filled
    # with foam that the mice have been at. This is where it runs in.
    b.xform = Matrix.Translation(at(4.80, 1.945, -2.56)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    b.cyl(0.0200, 0.0015, (0.004, 0, 0.002), "PortCavity", rot=(90, 0, 0), segs=14)
    rng = random.Random(4)
    for k in range(11):
        a = -0.9 + k * 0.50 + rng.uniform(-0.12, 0.12)
        if 2.0 < a < 3.0:
            continue
        r = rng.uniform(0.026, 0.034)
        rounded(b, (rng.uniform(0.018, 0.032), rng.uniform(0.012, 0.024), rng.uniform(0.016, 0.028)), (r * math.cos(a), -0.004, r * math.sin(a)), "SawFoam",
                rot=(rng.uniform(-30, 30), rng.uniform(-40, 40), 0), r=0.007, steps=2, cells=1)
    b.xform = HOME
    save(m, "sawmill_trim")


@model
def sawmill_drifts():
    """Where it has run together: along the walls, in corners, under the hole, on the sill."""
    m = kit.Model("SawmillDrifts")
    b = m.root
    # The far end, under the hole: this is where it began.
    heap(b, *at(4.72, 0, -2.60)[:2], 0, 0.36, 0.30, 0.115, 3)
    ridge(b, at(4.79, 0, -2.75)[:2], at(4.79, 0, -1.30)[:2], 0, 0.085, 0.050, 5)
    ridge(b, at(3.15, 0, -2.79)[:2], at(4.79, 0, -2.79)[:2], 0, 0.095, 0.060, 6)
    ridge(b, at(0.02, 0, -2.79)[:2], at(3.10, 0, -2.79)[:2], 0, 0.080, 0.045, 7)
    heap(b, *at(0.03, 0, -2.76)[:2], 0, 0.20, 0.16, 0.060, 8)
    ridge(b, at(0.01, 0, -2.70)[:2], at(0.01, 0, -1.42)[:2], 0, 0.055, 0.026, 9)
    ridge(b, at(2.18, 0, -0.01)[:2], at(2.95, 0, -0.01)[:2], 0, 0.060, 0.034, 10)
    ridge(b, at(3.80, 0, -0.01)[:2], at(4.78, 0, -0.01)[:2], 0, 0.065, 0.040, 11)
    ridge(b, at(0.10, 0, -0.01)[:2], at(1.26, 0, -0.01)[:2], 0, 0.040, 0.020, 12)
    # Behind the opening, in the entrance, what the broom has pushed away and nobody has picked up.
    heap(b, *at(-0.34, 0, -2.56)[:2], 0, 0.23, 0.19, 0.075, 13, turn=0.4)
    ridge(b, at(-1.49, 0, -2.75)[:2], at(-1.49, 0, -1.20)[:2], 0, 0.050, 0.024, 14)
    # The window sill, thickest in the corners, and one lee behind the frame's foot.
    ridge(b, at(1.34, 0, -2.905)[:2], at(2.86, 0, -2.905)[:2], 0.984, 0.030, 0.014, 15)
    heap(b, *at(1.345, 0, -2.88)[:2], 0.984, 0.080, 0.045, 0.022, 16)
    heap(b, *at(2.86, 0, -2.88)[:2], 0.984, 0.110, 0.050, 0.030, 17)
    # On top of the wall box and the shelf.
    heap(b, *at(4.70, 0, -2.24)[:2], 1.7215, 0.075, 0.070, 0.016, 18)
    heap(b, *at(4.66, 0, -0.40)[:2], 1.862, 0.10, 0.09, 0.020, 19)
    # On the desk, behind the screen, where no arm reaches.
    ridge(b, at(2.10, 0, -2.768)[:2], at(3.02, 0, -2.768)[:2], 0.741, 0.028, 0.012, 20)
    ridge(b, at(0.97, 0, -2.768)[:2], at(1.44, 0, -2.768)[:2], 0.741, 0.030, 0.013, 21)
    save(m, "sawmill_drifts")


@model
def sawmill_window():
    """Two casements in a wall of 0.2 m, single panes with a loose inner frame. 1.6 x 1.04 m."""
    m = kit.Model("SawmillWindow")
    b = m.root
    w, h, paint = 1.60, 1.04, "SawFrame"
    y, f = 0.125, 0.045
    # Boards round it on the room's side, and a sill of his own pine, never painted.
    for x in (-w / 2 - 0.030, w / 2 + 0.030):
        upright(b, (0.066, 0.012, h + 0.060), (x, -0.006, h / 2 + 0.030), paint, bevel=0.002)
    b.box((w + 0.126, 0.0122, 0.066), (0, -0.006, h + 0.030), paint, bevel=0.002)
    b.box((w + 0.17, 0.185, 0.028), (0.004, 0.045, -0.010), "SawPineOiled", bevel=0.005, segs=2)
    for x in (-w / 2 + 0.006, w / 2 - 0.006):
        upright(b, (0.012, 0.13, h), (x, 0.062, h / 2), paint, bevel=0.001)
    b.box((w, 0.13, 0.012), (0, 0.062, h - 0.006), paint, bevel=0.001)
    for x in (-w / 2 + f / 2, 0.0, w / 2 - f / 2):
        upright(b, (f if x else 0.056, 0.055, h), (x, y, h / 2), paint, bevel=0.003)
    for z in (f / 2 + 0.004, h - f / 2):
        b.box((w, 0.055, f), (0, y, z), paint, bevel=0.003)
    pane = m.part("Pane", weighted=False)
    s = 0.040
    for i, (lo, hi) in enumerate(((-w / 2 + f, -0.028), (0.028, w / 2 - f))):
        zl, zh = f + 0.006, h - f - 0.002
        for x in (lo + s / 2, hi - s / 2):
            upright(b, (s, 0.036, zh - zl), (x, y - 0.016, (zl + zh) / 2), paint, bevel=0.004)
        for z in (zl + s / 2, zh - s / 2):
            b.box((hi - lo - 2 * s + 0.004, 0.036, s), ((lo + hi) / 2, y - 0.016, z), paint, bevel=0.004)
        pane.quad(hi - lo - 2 * s, zh - zl - 2 * s, ((lo + hi) / 2, y - 0.018, (zl + zh) / 2), "SawPane")
        # The hook that holds it, and the one that has been lost and replaced by a bent nail.
        side = 1 if i == 0 else -1
        hx = hi - s / 2 if side > 0 else lo + s / 2
        if i == 0:
            b.box((0.018, 0.006, 0.050), (hx, y - 0.036, zl + 0.34), "HandleAlu", bevel=0.002)
            b.box((0.012, 0.011, 0.095), (hx, y - 0.046, zl + 0.315), "HandleAlu", bevel=0.003, segs=2)
        else:
            rod(b, [(hx - 0.004, y - 0.030, zl + 0.33), (hx - 0.004, y - 0.052, zl + 0.33), (hx - 0.034, y - 0.056, zl + 0.322)], 0.0019, "SawRust", bend=0.006, segs=6)
    # A dead wasp or two on the sill, and the clothes peg that keeps the curtain that is gone.
    for x, yy, r in ((-0.52, 0.060, 20), (0.31, 0.072, -50)):
        rounded(b, (0.0125, 0.0045, 0.0042), (x, yy, 0.0062), "FlySpeck", rot=(0, 0, r), r=0.002, steps=1, cells=1)
    save(m, "sawmill_window")


@model
def sawmill_door():
    """The hut's door, from the inside. Origin at the hinge, the leaf goes out along +X, the room is at +Y."""
    m = kit.Model("SawmillDoor")
    b = m.root
    w, h, t = 0.868, 1.995, 0.042
    b.xform = Matrix.Translation((w, 0, 0)) @ Matrix.Rotation(math.radians(180), 4, "Z")
    y = -0.021
    # Round the little window: x from the hinge side is w - x here.
    wx0, wx1, wz0, wz1 = 0.254, 0.614, 1.300, 1.760
    for x0, x1, z0, z1 in ((0, wx0, 0.010, h), (wx1, w, 0.010, h), (wx0, wx1, 0.010, wz0), (wx0, wx1, wz1, h)):
        upright(b, (x1 - x0, t, z1 - z0), ((x0 + x1) / 2, y + t / 2, (z0 + z1) / 2), "SawKitchen", bevel=0.0 if x0 == wx0 else 0.002)
    for z in (wz0, wz1):
        b.box((wx1 - wx0 + 0.050, t + 0.020, 0.026), ((wx0 + wx1) / 2, y + t / 2, z), "SawFrame", bevel=0.003)
    for x in (wx0, wx1):
        upright(b, (0.026, t + 0.020, wz1 - wz0), (x, y + t / 2, (wz0 + wz1) / 2), "SawFrame", bevel=0.003)
    pane = m.part("Pane", weighted=False)
    pane.xform = b.xform
    pane.quad(wx1 - wx0, wz1 - wz0, ((wx0 + wx1) / 2, y + t / 2, (wz0 + wz1) / 2), "SawPane")
    # Kicked open for thirty years: a sheet of galvanised steel, and then a second one lower down.
    b.box((w - 0.06, 0.0016, 0.46), (w / 2, y - 0.0008, 0.262), "KickSteel", bevel=0.0006)
    b.box((w - 0.16, 0.0014, 0.20), (w / 2 - 0.02, y - 0.0022, 0.150), "BareZinc", rot=(0, 0.8, 0), bevel=0.0005)
    for x in (0.05, 0.30, 0.56, 0.81):
        for z in (0.052, 0.472):
            screw(b, x, y - 0.0016, z, turn=x * 200)
    scuffs(b, 5, 16, 0.10, 0.76, 0.07, 0.30, y - 0.0031)
    lever(b, 0.062, 1.03, y, 1)
    # Where the shoulder goes: paint rubbed through to the wood.
    b.box((0.17, 0.0005, 0.30), (0.150, y - 0.0002, 1.245), "SawPineOld", rot=(0, 7, 0), bevel=0.0)
    b.box((0.10, 0.0006, 0.16), (0.135, y - 0.0004, 1.250), "SawPineRubbed", rot=(0, -4, 0), bevel=0.0)
    # Hinges.
    for z in (0.24, 1.70):
        b.cyl(0.0070, 0.095, (w + 0.004, y - 0.004, z), "SawIron", segs=12, bevel=0.001)
    b.xform = HOME
    save(m, "sawmill_door")


# -------------------------------------------------------------------- what stands there
@model
def sawmill_desk():
    """Four planks from a pine he felled himself in 1989. The back one still has its bark edge."""
    m = kit.Model("SawmillDesk")
    b = m.root
    top, t = 0.74, 0.045
    y = -0.375
    for i, (wide, x0, x1, mat) in enumerate(((0.200, -1.050, 1.046, "SawPineOiled"), (0.175, -1.044, 1.050, "SawPineOiled"), (0.190, -1.050, 1.041, "SawPineOiled"), (0.170, -1.038, 1.050, "SawPineOiled"))):
        b.box((x1 - x0, wide - 0.003, t), ((x0 + x1) / 2, y + wide / 2, top - t / 2), mat, bevel=0.005 if i else 0.009, segs=2)
        for x, s in ((x0, -1), (x1, 1)):
            b.box((0.0012, wide - 0.014, t - 0.012), (x + s * 0.0003, y + wide / 2, top - t / 2), "SawEnd", bevel=0.0)
        y += wide
    rng = random.Random(9)
    for k in range(14):
        rounded(b, (rng.uniform(0.09, 0.19), 0.020, t * rng.uniform(0.7, 1.0)), (-0.98 + k * 0.148, y - 0.002, top - t / 2 - 0.004), "SawBark", rot=(rng.uniform(-10, 10), 0, rng.uniform(-3, 3)), r=0.008, steps=2, cells=2)
    # Rubbed pale where his arms have lain.
    b.box((0.74, 0.115, 0.0008), (-0.10, -0.300, top + 0.0002), "SawPineRubbed", rot=(0, 0, 0.6), bevel=0.0)
    b.box((0.30, 0.090, 0.0008), (-0.70, -0.285, top + 0.0002), "SawPineRubbed", rot=(0, 0, -1.4), bevel=0.0)
    # Two trestles of studs, the left one with a wedge under it, and a board between them.
    for x in (-0.86, 0.88):
        for yy, lean in ((-0.27, 5), (0.27, -5)):
            upright(b, (0.045, 0.095, 0.62), (x, yy, 0.31), "SawPineOld", bevel=0.003)
        b.box((0.045, 0.66, 0.095), (x, 0, 0.648), "SawPineOld", bevel=0.003)
        b.box((0.045, 0.45, 0.070), (x + 0.046, 0, 0.215), "SawPineOld", bevel=0.003)
        for yy in (-0.27, 0.27):
            for zz in (0.632, 0.662):
                b.cyl(0.0048, 0.0014, (x - 0.0225, yy + 0.02, zz), "ScrewZinc", rot=(0, -90, 0), segs=8)
    b.box((1.74, 0.022, 0.120), (0.01, 0.17, 0.215), "SawPineOld", bevel=0.002)
    b.box((0.075, 0.060, 0.010), (-0.865, -0.29, 0.003), "SawPine", rot=(0, 4, 12), bevel=0.001)
    # A paper bin made of a paint bucket, under the left end.
    b.lathe([(0, 0.004), (0.108, 0.004), (0.112, 0.0), (0.132, 0.27), (0.137, 0.272), (0.137, 0.280), (0.129, 0.280), (0.109, 0.012), (0, 0.012)], "SawEnamel", loc=(-0.58, 0.05, 0), segs=28)
    rng = random.Random(2)
    for k in range(7):
        rounded(b, (0.075, 0.066, 0.058), (-0.58 + rng.uniform(-0.06, 0.06), 0.05 + rng.uniform(-0.06, 0.06), 0.16 + 0.016 * k), "CopyPaper", rot=(rng.uniform(0, 90), rng.uniform(0, 90), rng.uniform(0, 90)), r=0.022, steps=1, cells=2)
    save(m, "sawmill_desk")


@model
def sawmill_offcuts():
    m = kit.Model("SawmillOffcuts")
    b = m.root
    for x, l, r in ((-0.052, 0.36, 2.0), (0.054, 0.31, -3.0)):
        b.box((l, 0.070, 0.045), (x, 0.0, 0.0225), "SawPine", rot=(0, 0, 90 + r), bevel=0.002)
        for s in (-1, 1):
            b.box((0.0010, 0.064, 0.040), (x - s * math.sin(math.radians(r)) * l / 2, s * math.cos(math.radians(r)) * (l / 2 + 0.0002), 0.0225), "SawEnd", rot=(0, 0, 90 + r), bevel=0.0)
    save(m, "sawmill_offcuts")


def pencil(b, a, c, mat="SawTinRed", r=0.0048):
    """A carpenter's pencil: flat, and sharpened with a knife."""
    a, c = Vector(a), Vector(c)
    d = (c - a).normalized()
    b.tube([a, a + d * 0.012], 0.0016, "PrintDark", segs=5, smooth=False)
    b.tube([a + d * 0.008, a + d * 0.024], r * 0.75, "SawPine", segs=6, smooth=False)
    b.tube([a + d * 0.022, c], r, mat, segs=6, smooth=False)


@model
def sawmill_desk_things():
    m = kit.Model("SawmillDeskThings")
    b = m.root
    # The pad he writes orders on, with the corners curling, and the pencil where he dropped it.
    b.xform = kit._matrix((-0.700, -0.170, 0), (0, 0, 7))
    b.box((0.148, 0.210, 0.010), (0, 0, 0.005), "PaperEdge", bevel=0.0008)
    b.box((0.150, 0.026, 0.0112), (0, 0.093, 0.0056), "SawBinderRed", bevel=0.0008)
    sheet = kit._matrix((0, -0.013, 0.0102), (-90, 0, 0))
    old, b.xform = b.xform, b.xform @ sheet
    kit.sheet(b, 0.146, 0.182, lambda u, v: 0.0004 + 0.010 * max(0.0, u - 0.72) ** 1.5 * max(0.0, 0.5 - v) * 9, "NotePaper", back=True)
    b.xform = old
    for k in range(7):
        b.box((0.128, 0.0005, 0.00012), (0, 0.048 - 0.021 * k, 0.01075), "StampSky", bevel=0.0)
    m.marker("Label_Pad", (0, 0.012, 0.0113), rot=(-90, 0, 0), xform=b.xform)
    b.xform = HOME
    pencil(b, (-0.600, -0.262, 0.0050), (-0.553, -0.128, 0.0050))
    # The telephone. The company's third, bought in 1988, in the only colour that was in stock.
    b.xform = kit._matrix((-0.860, 0.120, 0), (0, 0, 21))
    b.box((0.200, 0.215, 0.026), (0, 0, 0.018), "SawPhone", bevel=0.007, segs=2)
    b.box((0.196, 0.120, 0.022), (0, 0.040, 0.038), "SawPhone", rot=(-9, 0, 0), bevel=0.006, segs=2)
    b.box((0.092, 0.110, 0.004), (0.042, -0.042, 0.0325), "SawPhoneDark", bevel=0.001)
    for i in range(12):
        worn = "SawKeyCream" if i not in (1, 4) else "PaperShade"
        b.box((0.0195, 0.0165, 0.0065), (0.042 + (i % 3 - 1) * 0.027, -0.004 - (i // 3) * 0.0245, 0.0370), worn, bevel=0.0016)
        b.text("123456789*0#"[i], 0.0095, (0.042 + (i % 3 - 1) * 0.027, -0.004 - (i // 3) * 0.0245, 0.0404), "PrintDark", rot=(-90, 0, 0))
    # The handset lies across the left side.
    for y in (-0.078, 0.078):
        rounded(b, (0.052, 0.062, 0.034), (-0.062, y, 0.062), "SawPhone", r=0.013)
    b.box((0.034, 0.140, 0.020), (-0.062, 0, 0.076), "SawPhone", bevel=0.007, segs=2)
    b.tube([(-0.062, -0.106, 0.056), (-0.070, -0.140, 0.020)] + [(-0.066 + 0.009 * math.cos(k * 1.7) + 0.004 * k * 0.3, -0.150 - 0.0016 * k + 0.004 * math.sin(k), 0.011 + 0.0065 * math.sin(k * 1.7)) for k in range(46)]
           + [(0.000, -0.170, 0.010), (0.020, -0.112, 0.012)], 0.0021, "SawPhoneDark", segs=5, step=0.006)
    b.xform = HOME
    # Paid ones go on the spike: a nail through an offcut. Eleven years in one pile.
    b.xform = kit._matrix((-0.620, 0.215, 0), (0, 0, -12))
    b.box((0.105, 0.095, 0.028), (0, 0, 0.014), "SawPine", bevel=0.002)
    b.cyl(0.0020, 0.150, (0, 0, 0.026), "SawIron", segs=8)
    b.lathe([(0.0020, 0), (0.0012, 0.006), (0, 0.012)], "SawIron", loc=(0, 0, 0.176), segs=8)
    rng = random.Random(6)
    for k in range(17):
        ww, dd = rng.uniform(0.075, 0.105), rng.uniform(0.10, 0.15)
        b.box((ww, dd, 0.0011), (rng.uniform(-0.012, 0.012), rng.uniform(-0.015, 0.015), 0.034 + 0.0050 * k), rng.choice(("CopyPaper", "PaperShade", "CarbonYellow", "CarbonPink", "NotePaper")),
              rot=(rng.uniform(-4, 4), rng.uniform(-4, 4), rng.uniform(-35, 35)), bevel=0.0)
    m.marker("Label_Spike", (0.004, -0.004, 0.1200), rot=(-90, 0, 0), xform=b.xform)
    b.xform = HOME
    # A calculator whose plus has gone, a folding rule, a tin of pens.
    b.xform = kit._matrix((-0.462, -0.215, 0), (0, 0, -11))
    b.box((0.078, 0.128, 0.015), (0, 0, 0.0085), "BlackPlastic", rot=(3, 0, 0), bevel=0.004, segs=2)
    b.box((0.058, 0.020, 0.0010), (0, 0.040, 0.0178), "KvittaLcd", rot=(3, 0, 0), bevel=0.0)
    for i in range(20):
        c, r = i % 4, i // 4
        if (c, r) != (3, 4):
            b.box((0.0118, 0.0098, 0.0045), (-0.0245 + c * 0.0163, 0.0160 - r * 0.0158, 0.0166), "KeyStop" if (c, r) == (3, 0) else ("SawKeyCream" if c < 3 else "PhoneGrey"), bevel=0.0012)
    b.xform = HOME
    for i, (x, y, a) in enumerate(((0.500, 0.075, 62), (0.560, 0.180, 62), (0.546, 0.150, 14))):
        b.box((0.200, 0.0150, 0.0034), (x - 0.02 * i, y - 0.31, 0.0019 + 0.0036 * i), "BeechPale", rot=(0, 0, a - 35), bevel=0.0006)
        for k in range(19):
            c, s = math.cos(math.radians(a - 35)), math.sin(math.radians(a - 35))
            u = -0.09 + 0.01 * k
            b.box((0.0008, 0.0060 if k % 5 else 0.0110, 0.0001), (x - 0.02 * i + u * c + 0.004 * s, y - 0.31 + u * s - 0.004 * c, 0.0037 + 0.0036 * i), "PrintDark", rot=(0, 0, a - 35), bevel=0.0)
    b.xform = kit._matrix((-0.985, 0.290, 0), (0, 0, 0))
    b.lathe([(0, 0.002), (0.036, 0.002), (0.037, 0), (0.037, 0.098), (0.035, 0.098), (0.035, 0.006), (0, 0.006)], "SawTinGold", segs=24)
    b.lathe([(0.0374, 0.018), (0.0374, 0.080)], "SawTinRed", segs=24)
    for a, l, mat in ((0.3, 0.155, "PenWhite"), (1.9, 0.148, "PencilRed"), (3.4, 0.160, "PadBlue"), (4.6, 0.120, "SawPine")):
        b.tube([(0.012 * math.cos(a), 0.012 * math.sin(a), 0.008), (0.033 * math.cos(a), 0.033 * math.sin(a), l)], 0.0038, mat, segs=7, smooth=False)
    b.xform = HOME
    save(m, "sawmill_desk_things")


@model
def sawmill_cabinet():
    """The printer's table, knocked together: the paper stands under it and is drawn up behind."""
    m = kit.Model("SawmillPrinterTable")
    b = m.root
    w, d, h = 0.80, 0.50, 0.70
    for x in (-w / 2 + 0.030, w / 2 - 0.030):
        for y in (-d / 2 + 0.030, d / 2 - 0.030):
            upright(b, (0.045, 0.045, h - 0.028), (x, y, (h - 0.028) / 2), "SawPineOld", bevel=0.003)
        b.box((0.022, d - 0.02, 0.070), (x, 0, h - 0.064), "SawPineOld", bevel=0.002)
        b.box((0.022, d - 0.02, 0.045), (x, 0, 0.150), "SawPineOld", bevel=0.002)
    for i in range(3):
        b.box((w, 0.150, 0.028), (0.002 * (i - 1), -0.158 + 0.152 * i, h - 0.014), "SawPineOld", bevel=0.003)
        if i < 2:
            b.box((w - 0.05, 0.200, 0.022), (0, -0.115 + 0.212 * i, 0.184), "SawPineOld", bevel=0.002)
    # The carton of paper: folded in a zigzag, with holes down both sides.
    z0 = 0.195
    b.box((0.300, 0.004, 0.200), (0.04, -0.140, z0 + 0.10), "Cardboard", bevel=0.001)
    b.box((0.300, 0.004, 0.260), (0.04, 0.180, z0 + 0.13), "Cardboard", bevel=0.001)
    for x in (-0.110, 0.190):
        b.box((0.004, 0.320, 0.220), (x, 0.02, z0 + 0.11), "Cardboard", bevel=0.001)
    b.box((0.300, 0.110, 0.004), (0.04, -0.190, z0 + 0.176), "Cardboard", rot=(-32, 0, 0), bevel=0.001)
    b.text("FÖLJESEDLAR", 0.030, (0.04, -0.1424, z0 + 0.105), "PrintDark", bold=True)
    b.text("3 x 2000   A5L", 0.017, (0.04, -0.1424, z0 + 0.066), "PrintDark")
    b.box((0.280, 0.300, 0.130), (0.04, 0.02, z0 + 0.070), "PaperEdge", bevel=0.0)
    for k in range(9):
        b.box((0.2808, 0.3008, 0.0006), (0.04, 0.02, z0 + 0.014 + 0.0135 * k), "PaperShade", bevel=0.0)
    web = [(0.02, z0 + 0.136), (0.15, z0 + 0.150), (0.225, z0 + 0.21), (0.262, z0 + 0.33), (0.270, 0.62), (0.268, 0.74), (0.235, 0.800), (0.175, 0.790)]
    points = [(0.04, y, z) for y, z in web]
    ribbon(b, points, [0.280] * len(points), "CopyPaper", (1, 0, 0))
    ribbon(b, list(reversed(points)), [0.280] * len(points), "CopyPaper", (-1, 0, 0))
    # Finished ones that slid off the back of it all.
    save(m, "sawmill_cabinet")


@model
def sawmill_shelf_low():
    """A kitchen cupboard from somebody's kitchen, with the coffee on it."""
    m = kit.Model("SawmillKitchenCupboard")
    b = m.root
    w, d, h = 0.84, 0.40, 0.84
    b.box((w - 0.02, d - 0.03, h - 0.115), (0, 0.010, 0.085 + (h - 0.115) / 2), "SawKitchen", bevel=0.002)
    b.box((w - 0.03, d - 0.08, 0.085), (0, 0.030, 0.0425), "PlinthDark", bevel=0.001)
    b.box((w, d, 0.030), (0, 0, h - 0.015), "SawKitchenTop", bevel=0.004, segs=2)
    b.box((w + 0.001, 0.0020, 0.024), (0, -d / 2 - 0.0004, h - 0.015), "KickSteel", bevel=0.0005)
    y = -d / 2 + 0.012
    for i, (x0, x1, sag) in enumerate(((-w / 2 + 0.014, -0.002, 0.0), (0.002, w / 2 - 0.014, 1.1))):
        b.box((x1 - x0, 0.018, h - 0.135), ((x0 + x1) / 2, y, 0.092 + (h - 0.135) / 2), "SawKitchen", rot=(0, sag, 0), bevel=0.003, segs=2)
        kx = x1 - 0.045 if i == 0 else x0 + 0.045
        if i == 0:
            b.lathe([(0, 0.022), (0.013, 0.020), (0.015, 0.014), (0.007, 0.006), (0.006, 0)], "SawPorcelain", loc=(kx, y - 0.009, 0.62), rot=(90, 0, 0), segs=16, side="up")
        else:   # that knob is gone. A screw and a loop of string do.
            b.cyl(0.0035, 0.012, (kx, y - 0.009, 0.62), "ScrewZinc", rot=(90, 0, 0), segs=8)
            b.tube([(kx, y - 0.017, 0.620), (kx - 0.010, y - 0.020, 0.590), (kx + 0.002, y - 0.018, 0.566), (kx + 0.011, y - 0.020, 0.592), (kx, y - 0.017, 0.620)], 0.0016, "Newsprint", segs=5)
    scuffs(b, 21, 9, -w / 2 + 0.05, w / 2 - 0.05, 0.10, 0.28, y - 0.0094)
    b.box((0.34, 0.20, 0.0006), (0.12, -0.04, h + 0.0002), "CounterGhost", bevel=0.0)
    save(m, "sawmill_shelf_low")


def mug(b, x, y, z, mat, rim, down, turn, r=0.040, h=0.078):
    s = -1 if down else 1
    base = z + (h if down else 0.0)
    profile = [(0, 0.003), (r - 0.004, 0.003), (r - 0.002, 0), (r, 0.004), (r, h - 0.001), (r + 0.0015, h), (r - 0.0015, h), (r - 0.003, 0.006), (0, 0.006)]
    b.lathe([(rr, s * zz) for rr, zz in profile], mat, loc=(x, y, base), segs=26)
    b.lathe([(r + 0.0004, s * (h - 0.006)), (r + 0.0017, s * h), (r - 0.0016, s * h)], rim, loc=(x, y, base), segs=26)
    c, q = math.cos(turn), math.sin(turn)
    rod(b, [(x + (r - 0.002) * c, y + (r - 0.002) * q, base + s * 0.060), (x + (r + 0.028) * c, y + (r + 0.028) * q, base + s * 0.058), (x + (r + 0.026) * c, y + (r + 0.026) * q, base + s * 0.022), (x + (r - 0.002) * c, y + (r - 0.002) * q, base + s * 0.018)], 0.0042, mat, bend=0.012, segs=8)


@model
def sawmill_mugs():
    """They stand upside down here. The one in use has a lid of planed spruce."""
    m = kit.Model("SawmillMugs")
    b = m.root
    b.box((0.220, 0.150, 0.0050), (-0.02, 0.012, 0.0025), "SawTowel", rot=(0, 0, 4), bevel=0.002)
    b.box((0.216, 0.018, 0.0054), (-0.02, -0.030, 0.0027), "SawEnamelRed", rot=(0, 0, 4), bevel=0.0)
    mug(b, -0.082, 0.020, 0.0052, "SawEnamel", "SawEnamelBlue", True, 2.4)
    mug(b, 0.016, 0.040, 0.0052, "SawEnamelRed", "SawEnamel", True, 0.5, r=0.037, h=0.072)
    mug(b, 0.130, -0.052, 0.0, "SawEnamelBlue", "SawEnamel", False, -0.7)
    b.box((0.098, 0.090, 0.010), (0.130, -0.052, 0.0835), "SawPine", rot=(0, 1.5, 24), bevel=0.0015)
    save(m, "sawmill_mugs")


@model
def sawmill_stool():
    """Visitors sit on a piece of the trunk."""
    m = kit.Model("SawmillStool")
    b = m.root
    rng = random.Random(3)
    h, r, segs = 0.40, 0.165, 30
    rough = [rng.uniform(0.965, 1.035) for _ in range(segs)]
    rows = []
    for k in range(13):
        z = h * k / 12
        rows.append([((r * rough[j % segs] * (1 + 0.020 * math.sin(3.1 * k + j * 1.7) + (0.05 if k == 0 else 0))) * math.cos(2 * math.pi * (j % segs) / segs),
                      (r * rough[j % segs] * (1 + 0.020 * math.sin(3.1 * k + j * 1.7) + (0.05 if k == 0 else 0))) * math.sin(2 * math.pi * (j % segs) / segs), z) for j in range(segs + 1)])
    grid(b, rows, "SawBark")
    b.lathe([(0, h + 0.001), (r * 0.965, h + 0.001), (r * 0.985, h - 0.004)], "SawEnd", segs=30)
    for k in range(9):
        q = 0.014 + 0.0158 * k + rng.uniform(-0.002, 0.002)
        b.lathe([(q, h + 0.0014), (q + 0.0022, h + 0.0014)], "SawRing", loc=(0.004, -0.003, 0), segs=26, side="up")
    # A crack from the middle, and a folded blanket for those who stay longer.
    b.box((0.150, 0.0035, 0.0010), (0.078, 0.022, h + 0.0014), "PortCavity", rot=(0, 0, 16), bevel=0.0)
    rounded(b, (0.265, 0.250, 0.020), (-0.006, 0.004, h + 0.012), "SawWool", rot=(0, 1, 18), r=0.009, sag=0.004)
    rounded(b, (0.262, 0.236, 0.018), (-0.002, -0.002, h + 0.029), "SawWool", rot=(1, -1, 23), r=0.008, sag=0.006)
    save(m, "sawmill_stool")


@model
def sawmill_heater():
    """A panel heater from 1979 with his gloves drying on it. Origin on the wall, bottom centre."""
    m = kit.Model("SawmillHeater")
    b = m.root
    w, h = 0.80, 0.40
    b.box((w, 0.052, h), (0, -0.052, h / 2), "FixtureYellowed", bevel=0.008, segs=2)
    for x in (-0.28, 0.28):
        b.box((0.03, 0.028, 0.10), (x, -0.014, 0.24), "BareZinc", bevel=0.001)
    for i in range(25):
        b.box((0.0170, 0.034, 0.0008), (-0.336 + 0.028 * i, -0.052, h + 0.0002), "PortCavity", bevel=0.0)
        b.box((0.0170, 0.0008, 0.0060), (-0.336 + 0.028 * i, -0.0782, 0.045), "PortCavity", bevel=0.0)
    b.lathe([(0, 0.016), (0.014, 0.015), (0.017, 0.0)], "BlackPlastic", loc=(w / 2 - 0.05, -0.078, 0.10), rot=(90, 0, 0), segs=16, side="up")
    # The gloves. Stiff with resin, they have kept the shape of the hands.
    for x, turn, flip in ((-0.17, 8, 1), (0.02, -21, -1)):
        b.xform = kit._matrix((x, -0.050, h + 0.020), (6, 0, turn))
        rounded(b, (0.098, 0.105, 0.030), (0, 0, 0), "SawLeather", r=0.013, crown=0.008)
        rounded(b, (0.112, 0.070, 0.026), (0, 0.078, 0.002), "SawOrangeCloth", r=0.011, crown=0.010)
        for i in range(4):
            rounded(b, (0.023, 0.080, 0.022), (-0.037 + 0.0247 * i, -0.078 - 0.010 * (i in (1, 2)), -0.010 - 0.004 * i * flip * 0.3), "SawLeather", rot=(22 + 5 * i, 0, (i - 1.5) * -5), r=0.0095, steps=2, cells=2)
        rounded(b, (0.026, 0.074, 0.024), (flip * 0.064, -0.014, -0.004), "SawLeather", rot=(10, 0, flip * 38), r=0.010, steps=2, cells=2)
        b.xform = HOME
    save(m, "sawmill_heater")


# ---------------------------------------------------------------------- on the walls
@model
def sawmill_samples():
    """What he saws, in lengths of a hand, screwed up so that people can say 'like that one'."""
    m = kit.Model("SawmillSamples")
    b = m.root
    w, h = 1.20, 0.52
    b.box((w, 0.012, h), (0, -0.006, 0), "SawPly", bevel=0.002)
    for x in (-w / 2 + 0.03, w / 2 - 0.03):
        for z in (-h / 2 + 0.03, h / 2 - 0.03):
            screw(b, x, -0.012, z, turn=x * 90 + z * 50)
    y = -0.012
    # Cross-sections, anticlockwise from above with the back against the board at y.
    def shapes(c):
        def rect(x0, x1, d):
            return [(c + x0, y - d), (c + x1, y - d), (c + x1, y), (c + x0, y)]
        return rect
    top, lens = 0.205, (0.31, 0.33, 0.29, 0.31, 0.27)
    # outer panel with a groove cut for show
    c = -0.455
    extrude(b, [(c - 0.060, y - 0.022), (c - 0.012, y - 0.022), (c - 0.008, y - 0.014), (c + 0.008, y - 0.014), (c + 0.012, y - 0.022), (c + 0.060, y - 0.022), (c + 0.060, y), (c - 0.060, y)], top - lens[0], top, "SawPine", "SawEnd")
    # tongue and groove, with its bead: two pieces, put together
    c = -0.215
    for dx in (-0.048, 0.049):
        x = c + dx
        extrude(b, [(x - 0.0465, y - 0.020), (x + 0.036, y - 0.020), (x + 0.041, y - 0.015), (x + 0.0465, y - 0.020), (x + 0.0465, y - 0.013), (x + 0.054, y - 0.013), (x + 0.054, y - 0.007), (x + 0.0465, y - 0.007), (x + 0.0465, y), (x - 0.0465, y)],
                top - lens[1] + (0.0 if dx < 0 else 0.022), top - (0.012 if dx > 0 else 0.0), "SawPine", "SawEnd")
    # cover strip: three of them, because they are small
    for k, c in enumerate((-0.045, 0.012, 0.071)):
        extrude(b, [(c - 0.0225, y - 0.016), (c - 0.014, y - 0.022), (c + 0.014, y - 0.022), (c + 0.0225, y - 0.016), (c + 0.0225, y), (c - 0.0225, y)], top - lens[2] + 0.012 * k, top - 0.006 * (k == 1), "SawPine" if k != 1 else "SawPineOld", "SawEnd")
    # flooring
    c = 0.225
    extrude(b, [(c - 0.0565, y - 0.028), (c + 0.0565, y - 0.028), (c + 0.0565, y - 0.018), (c + 0.066, y - 0.018), (c + 0.066, y - 0.010), (c + 0.0565, y - 0.010), (c + 0.0565, y), (c - 0.0565, y)], top - lens[3], top, "SawPineOld", "SawEnd")
    # barge board, planed on one side only, and gone grey: it hung outside for a year first
    c = 0.440
    extrude(b, [(c - 0.0725, y - 0.022), (c + 0.0725, y - 0.022), (c + 0.0725, y), (c - 0.0725, y)], top - lens[4], top, "SawPineGrey", "SawEnd")
    for i, x in enumerate((-0.455, -0.215, 0.012, 0.225, 0.440)):
        b.box((0.196 if i != 2 else 0.17, 0.0004, 0.032), (x, y - 0.0003, -0.175 + 0.006 * (i % 2)), "MaskingTape", rot=(0, (1.0, -0.8, 1.6, 0.2, -1.1)[i], 0), bevel=0.0)
        m.marker("Label_%d" % (i + 1), (x, y - 0.0009, -0.175 + 0.006 * (i % 2)))
        if i != 2:
            screw(b, x, y - (0.022, 0.020, 0, 0.028, 0.022)[i] + (0.008 if i == 0 else 0.0), top - 0.05, turn=40 * i)
    save(m, "sawmill_samples")


@model
def sawmill_finds():
    """What the blade has found in the logs since 1983."""
    m = kit.Model("SawmillFinds")
    b = m.root
    w, h = 0.86, 0.34
    b.box((w, 0.026, h), (0, -0.013, 0), "SawPineOld", bevel=0.004)
    for z in (-h / 2, h / 2):
        for k in range(6):
            rounded(b, (0.165, 0.024, 0.022), (-0.345 + 0.139 * k, -0.013, z), "SawBark", rot=(0, (k * 37) % 9 - 4, 0), r=0.007, steps=2, cells=2)
    y = -0.026
    m.marker("Label_Head", (-0.02, y - 0.0008, 0.118))
    spots = []
    # -83: a hook for a gate, that the tree had grown round. Half of it is gone.
    x = -0.350
    rod(b, [(x - 0.010, y - 0.004, 0.055), (x - 0.010, y - 0.010, -0.015), (x + 0.004, y - 0.014, -0.044), (x + 0.026, y - 0.014, -0.036), (x + 0.030, y - 0.014, -0.012)], 0.0058, "SawRust", bend=0.016, segs=8)
    b.lathe([(0.009, -0.004), (0.015, -0.004), (0.016, 0.0), (0.015, 0.004), (0.009, 0.004), (0.009, -0.004)], "SawRust", loc=(x - 0.010, y - 0.007, 0.064), rot=(90, 0, 0), segs=16)
    spots.append(x)
    # -91: barbed wire, twice the same week. Three turns.
    x = -0.205
    for k in range(3):
        r = 0.036 + 0.004 * k
        b.tube([(x + r * math.cos(a * 0.5236) * (1 + 0.05 * math.sin(a + k)), y - 0.004 - 0.003 * k - 0.002 * math.sin(a * 2), 0.010 + r * math.sin(a * 0.5236)) for a in range(13)], 0.0014, "SawRust", segs=5)
        for a in range(4):
            q = a * 1.57 + 0.6 * k
            c, s = math.cos(q), math.sin(q)
            b.tube([(x + (r - 0.008) * c - 0.005 * s, y - 0.007, 0.010 + (r - 0.008) * s + 0.005 * c), (x + (r + 0.008) * c + 0.005 * s, y - 0.007, 0.010 + (r + 0.008) * s - 0.005 * c)], 0.0011, "SawRust", segs=4, smooth=False)
    spots.append(x)
    # -91: an insulator from a fence that was moved in the fifties
    x = -0.066
    b.lathe([(0, 0.050), (0.010, 0.049), (0.013, 0.043), (0.010, 0.037), (0.017, 0.031), (0.018, 0.022), (0.013, 0.017), (0.022, 0.008), (0.022, 0.0), (0, 0.0)], "SawPorcelain", loc=(x, y - 0.018, -0.024), rot=(0, 6, 0), segs=22)
    rod(b, [(x - 0.022, y, -0.004), (x - 0.022, y - 0.036, -0.004), (x + 0.022, y - 0.036, -0.004), (x + 0.022, y, -0.004)], 0.0011, "SawIron", bend=0.012, segs=5)
    spots.append(x)
    # -98: a horseshoe. That one cost him the blade, and a week.
    x = 0.085
    shoe = [(x + 0.050 * math.cos(math.radians(t)) * (1.0 if -40 < t < 220 else 0.92), y - 0.006, 0.008 + 0.056 * math.sin(math.radians(t))) for t in range(-52, 233, 19)]
    for k, r in ((0, 0.0075), (1, 0.0060)):
        b.tube([(px, py - 0.001 * k, pz) for px, py, pz in shoe], r, "SawRust", segs=6)
    b.box((0.0030, 0.020, 0.040), (x + 0.040, y - 0.006, 0.038), "PortShield", rot=(0, -42, 0), bevel=0.0005)      # the cut
    spots.append(x)
    # -04: a bullet for an elk, that missed. -07: one of his own teeth.
    x = 0.228
    b.lathe([(0, 0.0), (0.0055, 0.001), (0.0060, 0.014), (0.0070, 0.020), (0.0046, 0.024), (0.0072, 0.030), (0, 0.032)], "SawBrass", loc=(x, y - 0.007, -0.006), rot=(0, 24, 0), segs=12)
    rod(b, [(x - 0.012, y, 0.004), (x - 0.010, y - 0.015, 0.006), (x + 0.012, y - 0.015, 0.010), (x + 0.014, y, 0.012)], 0.0009, "SawIron", bend=0.005, segs=5)
    spots.append(x)
    x = 0.350
    b.box((0.016, 0.004, 0.044), (x, y - 0.003, 0.004), "SawIron", rot=(0, 12, 0), bevel=0.0010)
    b.box((0.007, 0.006, 0.014), (x + 0.010, y - 0.004, 0.024), "PortShield", rot=(0, 12, 0), bevel=0.0008)
    b.cyl(0.0032, 0.0014, (x - 0.002, y - 0.005, -0.008), "ScrewZinc", rot=(90, 0, 0), segs=8)
    spots.append(x)
    for i, x in enumerate(spots):
        m.marker("Label_%d" % (i + 1), (x + (0.004, -0.006, 0.0, 0.004, -0.002, 0.006)[i], y - 0.0008, -0.096 - (0.0, 0.004, -0.003, 0.002, 0.005, 0.0)[i]))
    save(m, "sawmill_finds")


@model
def sawmill_orders():
    """The order book: three nails. What is sawn hangs in the middle until somebody comes for it."""
    m = kit.Model("SawmillOrders")
    b = m.root
    w, h = 1.05, 0.62
    for i in range(4):
        b.box((w + 0.006 * (i % 2), 0.018, 0.153), (0.004 * (i % 3), -0.009, -h / 2 + 0.0775 + 0.155 * i), "SawPine" if i != 2 else "SawPineOld", bevel=0.003)
    y = -0.018
    rng = random.Random(12)
    for i, (x, count) in enumerate(((-0.34, 4), (0.0, 7), (0.34, 3))):
        b.box((0.23, 0.0004, 0.050), (x, y - 0.0003, 0.262), "MaskingTape", rot=(0, (0.8, -1.2, 1.5)[i], 0), bevel=0.0)
        m.marker("Label_%d" % (i + 1), (x, y - 0.0010, 0.261))
        for k in range(count):
            ww, hh = rng.choice(((0.148, 0.21), (0.148, 0.21), (0.105, 0.148), (0.21, 0.150)))
            if k == count - 1:
                ww, hh = 0.152, 0.212
            lean = rng.uniform(-6, 6) if k < count - 1 else (1.5, -2.0, 0.8)[i]
            mat = "NotePaper" if k == count - 1 else rng.choice(("CopyPaper", "CarbonYellow", "PaperShade", "CarbonPink", "NotePaper"))
            curl = rng.uniform(0.008, 0.022)
            old = b.xform
            b.xform = Matrix.Translation((x, y - 0.0015 - 0.0016 * k, 0.215)) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Translation((0, 0, -hh / 2 + 0.012))
            if k < count - 1:
                kit.sheet(b, ww, hh, lambda u, v, c=curl: c * (1 - v) ** 2 * (0.6 + 0.4 * u), mat, nx=4, ny=6, back=True)
            else:   # the front one hangs nearly flat, so that it can be read
                kit.sheet(b, ww, hh, lambda u, v: 0.026 + 0.004 * (1 - v) ** 3 * u - 0.024 * v ** 3, mat, nx=4, ny=8, back=True)
                m.marker("Sheet_%d" % (i + 1), (0, -0.0296, -0.018), xform=b.xform)
            b.xform = old
        b.cyl(0.0022, 0.060, (x, y + 0.002, 0.215), "SawIron", rot=(82, 0, 0), segs=8)
        b.cyl(0.0050, 0.0016, (x, y - 0.0575, 0.2235), "SawIron", rot=(82, 0, 0), segs=10)
    save(m, "sawmill_orders")


@model
def sawmill_binders():
    """Every year since he took over is a binder. Below them, what does not fit in one."""
    m = kit.Model("SawmillBinders")
    b = m.root
    w, h, d = 0.96, 1.86, 0.30
    for x in (-w / 2 + 0.014, w / 2 - 0.014):
        upright(b, (0.028, d, h), (x, -d / 2, h / 2), "SawPine", bevel=0.003)
    levels = (0.075, 0.500, 0.920, 1.330, 1.846)
    for i, z in enumerate(levels):
        b.box((w - 0.05, d - 0.006, 0.026), (0, -d / 2, z - 0.013), "SawPine" if i != 2 else "SawPineOld", rot=(0, (0.0, 0.25, -0.3, 0.2, 0.0)[i], 0), bevel=0.003)
    b.box((1.55, 0.010, 0.045), (0, -0.006, 0.93), "SawPineOld", rot=(0, -58, 0), bevel=0.002)      # what keeps it from leaning
    mats = ("SawBinderBlack", "SawBinderGreen", "SawBinderBlack", "SawBinderGrey", "SawBinderRed", "SawBinderBlack", "SawBinderGrey", "SawBinderGreen", "SawBinderBlack")
    rng = random.Random(30)

    def binder(number, x, z, lean, pull, mat, wide=0.076):
        b.xform = Matrix.Translation((x, -pull, z)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
        hh = 0.315
        b.box((wide, 0.0035, hh), (0, -0.282, hh / 2), mat, bevel=0.0012)
        for s in (-1, 1):
            b.box((0.0030, 0.280, hh), (s * (wide / 2 - 0.0015), -0.142, hh / 2), mat, bevel=0.0008)
        b.box((wide - 0.014, 0.240, hh - 0.020), (0, -0.145, hh / 2 - 0.006), "PaperEdge", bevel=0.0)
        b.lathe([(0.0085, 0.0016), (0.0125, 0.0018), (0.0130, 0.0)], "BareZinc", loc=(0, -0.2838, 0.052), rot=(90, 0, 0), segs=16, side="up")
        b.cyl(0.0085, 0.0006, (0, -0.2838, 0.052), "PortCavity", rot=(90, 0, 0), segs=14)
        b.box((wide - 0.018, 0.0004, 0.120), (0, -0.2840, 0.205), "PaperOld" if number < 9 else "Paper", rot=(0, rng.uniform(-1, 1), 0), bevel=0.0)
        m.marker("Label_%02d" % number, (0, -0.2846, 0.212), xform=b.xform)
        b.xform = HOME
    # 1994 to 2000 below, 2002 onward above. 2001 is with the accountant.
    x = -w / 2 + 0.072
    for n in range(1, 7):
        binder(n, x, levels[2], (0, 0, 0.6, 0, -0.5, 0)[n - 1], (0.0, 0.004, 0.0, 0.010, 0.002, 0.0)[n - 1], mats[n % 9])
        x += 0.0785
    x = -w / 2 + 0.072
    for n in range(7, 15):
        lean = 0.0 if n < 13 else (7.0, 9.5)[n - 13]
        binder(n, x + (0.030 if n >= 13 else 0.0) + (0.012 if n == 14 else 0.0), levels[3] + 0.001, lean, (0.0, 0.006, 0.0, 0.002, -0.016, 0.004, 0.0, 0.002)[n - 7], mats[(n * 2) % 9])
        x += 0.0785
    # Beside the old ones: catalogues in a leaning pile, a tin of teeth for the blade, an oil can.
    for k in range(7):
        b.box((0.215 + 0.004 * (k % 3), 0.290 - 0.006 * (k % 2), 0.010 + 0.003 * (k % 2)), (0.295 + 0.004 * math.sin(k * 2), -0.155, levels[2] + 0.006 + 0.0125 * k), ("CopyPaper", "SawBinderGreen", "Newsprint", "SawBinderRed", "PaperShade", "SawBinderGrey", "Newsprint")[k], rot=(0, 0, (3, -5, 8, -2, 6, -9, 4)[k]), bevel=0.0008)
    z = levels[1]
    b.box((0.300, 0.235, 0.175), (-0.270, -0.155, z + 0.0875), "Cardboard", rot=(0, 0, 4), bevel=0.003)
    b.box((0.302, 0.050, 0.0006), (-0.270, -0.155, z + 0.1756), "PackingTape", rot=(0, 0, 4), bevel=0.0)
    b.text("SÅGTÄNDER", 0.030, (-0.262, -0.2735, z + 0.100), "PrintDark", rot=(0, 0, 4), bold=True)
    b.lathe([(0, 0.002), (0.052, 0.002), (0.054, 0), (0.054, 0.150), (0.046, 0.162), (0.018, 0.172), (0.016, 0.190), (0, 0.190)], "SawOilcloth", loc=(0.010, -0.170, z), segs=26)
    rod(b, [(0.010, -0.170, z + 0.186), (0.010, -0.176, z + 0.235), (0.030, -0.215, z + 0.290)], 0.0042, "SawTinGold", bend=0.02, segs=8)
    for k, (x, y, r, hh, mat) in enumerate(((0.140, -0.130, 0.047, 0.110, "SawTinRed"), (0.248, -0.185, 0.043, 0.125, "SawTinGold"), (0.356, -0.140, 0.050, 0.090, "SawEnamelBlue"))):
        b.lathe([(0, 0.0), (r, 0.0), (r, hh), (r + 0.0015, hh), (r + 0.0015, hh - 0.012 if k != 1 else hh), (0, hh + 0.001)], mat, loc=(x, y, z), segs=26)
    z = levels[0]
    # The first computer he bought, in its place. It still has the invoice taped to it.
    b.box((0.420, 0.270, 0.150), (-0.215, -0.150, z + 0.076), "CasePlastic", rot=(0, 0, 2), bevel=0.004, segs=2)
    b.box((0.140, 0.004, 0.026), (-0.110, -0.288, z + 0.110), "CasePlasticDark", rot=(0, 0, 2), bevel=0.001)
    b.box((0.100, 0.0004, 0.140), (-0.330, -0.2855, z + 0.076), "PaperOld", rot=(0, -5, 2), bevel=0.0)
    # A blade that is past sharpening leans at the back of the rest.
    for k, (r, x) in enumerate(((0.165, 0.225), )):
        b.xform = kit._matrix((x, -0.115, z + 0.170), (14, 0, 0))
        teeth = 28
        ring = []
        for i in range(teeth):
            a = 2 * math.pi * i / teeth
            ring += [(r * math.cos(a), r * math.sin(a)), ((r - 0.016) * math.cos(a + 0.055), (r - 0.016) * math.sin(a + 0.055))]
        b.poly([(px, -0.0020, pz) for px, pz in ring], "SawIron")
        b.poly([(px, 0.0020, pz) for px, pz in reversed(ring)], "SawIron")
        b.cyl(0.020, 0.0006, (0, -0.0020, 0), "PortCavity", rot=(90, 0, 0), segs=20)
        b.xform = HOME
    save(m, "sawmill_binders")


@model
def sawmill_tin():
    """A coffee tin on a nail under the hole. It was full some time in March."""
    m = kit.Model("SawmillTin")
    b = m.root
    r, h, y = 0.050, 0.128, -0.0560
    z = -h - 0.012
    b.lathe([(0, 0.002), (r - 0.002, 0.002), (r, 0.0), (r, h - 0.003), (r + 0.0018, h), (r - 0.0016, h), (r - 0.0018, 0.02)], "SawTinGold", loc=(0, y, z), segs=30)
    b.lathe([(r + 0.0004, 0.012), (r + 0.0004, h - 0.014)], "SawTinRed", loc=(0, y, z), segs=30)
    b.lathe([(r + 0.0007, 0.030), (r + 0.0007, 0.035)], "SawKeyCream", loc=(0, y, z), segs=30)
    b.lathe([(r + 0.0007, 0.092), (r + 0.0007, 0.095)], "SawKeyCream", loc=(0, y, z), segs=30)
    # The name goes round it, a letter at a time.
    word = "Skogsbrygd"
    for i, letter in enumerate(word):
        a = (i - (len(word) - 1) / 2) * 0.215
        b.text(letter, 0.0195, ((r + 0.0012) * math.sin(a), y - (r + 0.0012) * math.cos(a), z + 0.064), "SawKeyCream", rot=(0, 0, math.degrees(a)), bold=True)
    heap(b, 0.006, y + 0.002, z + h - 0.010, r + 0.002, r, 0.034, 41)
    rod(b, [(-r, y, z + h - 0.008), (-0.030, y + 0.020, z + h + 0.036), (0, y + 0.046, z + h + 0.052), (0.030, y + 0.020, z + h + 0.036), (r, y, z + h - 0.008)], 0.0010, "SawIron", bend=0.02, segs=5)
    b.cyl(0.0018, 0.024, (0, 0.002, z + h + 0.049), "SawIron", rot=(80, 0, 0), segs=6)
    save(m, "sawmill_tin")


# ----------------------------------------------------------------------- the entrance
def ear_cup(b, frame, mat, tape=None):
    old, b.xform = b.xform, frame
    b.lathe([(0, 0.040), (0.022, 0.038), (0.034, 0.028), (0.037, 0.012), (0.036, 0.0)], mat, scale=(0.84, 1.12, 1.0), segs=20)
    b.lathe([(0.037, 0.0), (0.041, -0.006), (0.038, -0.014), (0.022, -0.014), (0.020, -0.004), (0, -0.004)], "BlackPlastic", scale=(0.84, 1.12, 1.0), segs=20)
    if tape:
        b.lathe([(0.0362, 0.010), (0.0382, 0.012), (0.0375, 0.022)], tape, scale=(0.84, 1.12, 1.0), segs=20)
    b.xform = old


def ear_defenders(b, frame, mat, wide=0.150, tape=None):
    """Hanging by the band. frame: the top of the band, the room at -Y."""
    old, b.xform = b.xform, frame
    b.tube([(-wide / 2, 0, -0.150), (-wide / 2 - 0.006, 0, -0.085), (-wide * 0.30, 0, -0.018), (0, 0, 0), (wide * 0.30, 0, -0.018), (wide / 2 + 0.006, 0, -0.085), (wide / 2, 0, -0.150)], 0.0048, "BlackPlastic", segs=6)
    b.xform = old
    for s in (-1, 1):
        ear_cup(b, frame @ kit._matrix((s * (wide / 2 - 0.002), 0, -0.165), (0, s * 90 + s * 4, 0)), mat, tape if s > 0 else None)


@model
def sawmill_pegs():
    """Five hooks in a plank. Origin on the wall, at the plank's middle."""
    m = kit.Model("SawmillPegs")
    b = m.root
    b.box((1.10, 0.022, 0.110), (0, -0.011, 0), "SawPineOld", bevel=0.003)
    hooks = (-0.45, -0.21, 0.03, 0.25, 0.45)
    for x in hooks:
        rod(b, [(x, -0.022, 0.020), (x, -0.030, -0.010), (x, -0.052, -0.030), (x, -0.078, -0.022), (x, -0.084, 0.002)], 0.0042, "SawIron", bend=0.016, segs=8)
    # The oilskin is his, the vest is for whoever comes along out in the yard.
    hang(b, hooks[0], -0.022, -0.012, 0.92, 0.045, 0.185, 0.088, 7, "SawOilskin", 3)
    hang(b, hooks[0] + 0.02, -0.040, 0.004, 0.20, 0.030, 0.090, 0.075, 4, "SawOilskin", 9)
    for side, seed in ((-1, 21), (1, 22)):
        sleeve(b, hooks[0] + side * 0.112, side, "SawOilskin", seed)
    hang(b, hooks[1] + 0.015, -0.026, -0.014, 0.60, 0.030, 0.135, 0.055, 4, "SawOrangeCloth", 5)
    for z in (-0.36, -0.47):
        t = (-0.014 - z) / 0.60
        rows = []
        for zz in (z + 0.024, z - 0.024):
            row = []
            for j in range(15):
                a = math.pi + math.pi * j / 14
                f = 1 + 0.16 * math.sin(4 * a + random.Random(5).uniform(0, 6.28) + 0.8 * t)
                row.append((hooks[1] + 0.015 + 0.139 * f * math.cos(a) + 0.012 * math.sin(3 * t), -0.026 - 0.0495 + 0.060 * f * math.sin(a), zz))
            rows.append(row)
        grid(b, rows[::-1], "SawReflex")
    ear_defenders(b, kit._matrix((hooks[2], -0.060, -0.006), (4, 3, -8)), "SawOrange")
    # The helmet, on its side as it was hung.
    x = hooks[3] + 0.020
    b.xform = kit._matrix((x, -0.125, -0.090), (62, 0, 14))
    b.lathe([(0.112, 0.0), (0.110, 0.030), (0.100, 0.070), (0.075, 0.108), (0.040, 0.128), (0, 0.134)], "SawOrange", scale=(0.92, 1.16, 1.0), segs=28)
    b.lathe([(0.108, 0.0), (0.106, 0.030), (0.096, 0.068), (0.070, 0.104), (0, 0.128)], "SawKeyCream", scale=(0.92, 1.16, 1.0), segs=28, side="in")
    b.lathe([(0.108, -0.001), (0.119, -0.003), (0.120, 0.001), (0.111, 0.004)], "SawOrange", scale=(0.92, 1.18, 1.0), segs=28)
    b.box((0.024, 0.200, 0.010), (0, 0, 0.128), "SawOrange", bevel=0.004, segs=2)
    b.xform = HOME
    # Keys, on a piece of spruce so that nobody takes them home again.
    x = hooks[4]
    b.tube([(x, -0.076, -0.020), (x - 0.012, -0.080, -0.050), (x, -0.078, -0.072), (x + 0.012, -0.080, -0.050), (x, -0.076, -0.020)], 0.0012, "BareZinc", segs=5)
    b.box((0.090, 0.018, 0.034), (x + 0.002, -0.080, -0.118), "SawPine", rot=(0, 87, 0), bevel=0.003)
    for k, a in enumerate((-16, 9, 24)):
        b.xform = kit._matrix((x, -0.090 - 0.003 * k, -0.070), (0, a, 0))
        b.lathe([(0.004, 0), (0.011, 0), (0.011, 0.002), (0.004, 0.002)], "BareZinc", loc=(0, 0, -0.012), rot=(90, 0, 0), segs=14)
        b.box((0.0065, 0.002, 0.034), (0, -0.001, -0.038), "BareZinc", bevel=0.0004)
        b.xform = HOME
    save(m, "sawmill_pegs")


def boot(b, x, y, turn, lean=0.0, folded=False):
    b.xform = kit._matrix((x, y, 0), (0, lean, turn))
    rounded(b, (0.100, 0.275, 0.022), (0, -0.045, 0.012), "SawBootSole", r=0.009)
    rounded(b, (0.098, 0.200, 0.085), (0, -0.078, 0.058), "SawBoot", r=0.038, crown=0.006)
    segs = 20
    rows = []
    for k, (z, rx, ry, dy) in enumerate(((0.020, 0.044, 0.055, 0.045), (0.060, 0.046, 0.066, 0.036), (0.110, 0.047, 0.062, 0.034), (0.150, 0.049, 0.056, 0.040), (0.220, 0.056, 0.062, 0.043), (0.300, 0.061, 0.068, 0.040), (0.335, 0.063, 0.070, 0.038))):
        droop = 0.05 if folded and k > 4 else 0.0
        rows.append([(rx * math.cos(2 * math.pi * j / segs) + droop * (k - 4) * 0.5, dy + ry * math.sin(2 * math.pi * j / segs), z - droop * (k - 4) * 0.7) for j in range(segs + 1)])
    grid(b, rows, "SawBoot", both=True)
    b.lathe([(0.062, -0.008), (0.0655, -0.006), (0.0655, 0.004), (0.061, 0.004)], "SawBootSole", loc=(rows[-1][0][0] - 0.063, 0.038, rows[-1][0][2]), scale=(1.0, 1.11, 1.0), segs=20)
    b.xform = HOME


@model
def sawmill_boots():
    m = kit.Model("SawmillBoots")
    b = m.root
    for x in (-0.36, 0.36):
        b.box((0.045, 0.30, 0.035), (x, 0, 0.0175), "SawPineOld", bevel=0.002)
    for i, y in enumerate((-0.115, -0.038, 0.038, 0.115)):
        b.box((0.84, 0.055, 0.018), (0.003 * i, y, 0.044), "SawPineOld", bevel=0.002)
    b.xform = HOME
    lift = Matrix.Translation((0, 0, 0.053))
    for args in ((-0.29, 0.020, 4), (-0.165, 0.030, -5), (0.055, 0.015, 9, 0, True), (0.205, 0.035, 2)):
        n = len(b.bm.verts)
        boot(b, *args)
        b.bm.verts.ensure_lookup_table()
        bmesh.ops.transform(b.bm, matrix=lift, verts=b.bm.verts[n:])
    save(m, "sawmill_boots")


@model
def sawmill_airline():
    """Compressed air from the saw house. He blows himself clean before he goes home."""
    m = kit.Model("SawmillAirline")
    b = m.root
    b.box((0.12, 0.022, 0.12), (0, -0.011, 0.105), "SawPineOld", bevel=0.002)
    rod(b, [(0, -0.022, 0.110), (0, -0.100, 0.100), (0, -0.118, 0.125)], 0.0060, "SawIron", bend=0.02, segs=8)
    points = []
    rng = random.Random(17)
    for k in range(5 * 14 + 1):
        a = 2 * math.pi * k / 14
        turn = k // 14
        r = 0.142 + 0.010 * math.sin(turn * 2.3) + 0.004 * math.sin(3 * a)
        points.append((r * math.sin(a) * (0.92 + 0.02 * turn), -0.040 - 0.0125 * (k / 14) - 0.004 * math.sin(a * 2 + turn), 0.120 - r - 0.006 + r * math.cos(a) - 0.020 * (1 - math.cos(a)) * (0.4 + 0.2 * turn)))
    points += [(0.10, -0.112, -0.080), (0.150, -0.118, -0.250), (0.130, -0.110, -0.390)]
    b.tube(points, 0.0058, "SawHose", segs=8, step=0.012)
    b.tube([(0.0, -0.034, 0.110), (-0.070, -0.026, 0.060), (-0.150, -0.014, -0.05), (-0.168, -0.010, -0.40), (-0.170, 0.004, -0.60)], 0.0058, "SawHose", segs=8)
    # The pistol, hanging by its hose.
    b.xform = kit._matrix((0.128, -0.108, -0.405), (0, 8, 0))
    b.cyl(0.0075, 0.030, (0, 0, -0.012), "SawBrass", segs=6)
    b.box((0.022, 0.018, 0.095), (0, 0, -0.056), "SawIron", rot=(0, 6, 0), bevel=0.004, segs=2)
    b.box((0.052, 0.020, 0.026), (0.018, 0, -0.112), "SawIron", bevel=0.005, segs=2)
    rod(b, [(0.040, 0, -0.112), (0.095, 0, -0.112), (0.135, 0, -0.124)], 0.0040, "BareZinc", bend=0.03, segs=8)
    b.box((0.006, 0.014, 0.060), (0.022, 0, -0.070), "SawEnamelRed", rot=(0, -8, 0), bevel=0.002)
    b.xform = HOME
    b.box((0.210, 0.0004, 0.148), (0.330, -0.0003, 0.170), "Paper", rot=(0, 2, 0), bevel=0.0)
    for x, z in ((0.234, 0.238), (0.428, 0.236)):
        b.box((0.034, 0.0005, 0.016), (x, -0.0007, z), "TapeOld", rot=(0, 40 if x < 0.3 else -42, 0), bevel=0.0)
    m.marker("Label_Sign", (0.330, -0.0010, 0.168))
    save(m, "sawmill_airline")


@model
def sawmill_fuses():
    """The fuse box. The hut hangs on the same one as the saw's lamps, which is why they sink together."""
    m = kit.Model("SawmillFuses")
    b = m.root
    w, h = 0.34, 0.44
    b.box((w, 0.075, h), (0, -0.0375, 0), "SawSteelDark", bevel=0.004, segs=2)
    b.box((w - 0.03, 0.002, h - 0.03), (0, -0.0755, 0), "SawSteel", bevel=0.001)
    for r, z in enumerate((0.085, -0.050)):
        for i in range(4):
            x = -0.108 + 0.072 * i
            b.lathe([(0, 0.030), (0.016, 0.030), (0.0195, 0.026), (0.0210, 0.010), (0.0255, 0.008), (0.0255, 0.0)], "SawPorcelain", loc=(x, -0.0760, z), rot=(90, 0, 0), segs=22, side="up")
            b.cyl(0.0088, 0.0010, (x, -0.1056, z), "WindowGlass" if (r, i) != (1, 2) else "PortCavity", rot=(90, 0, 0), segs=14)
            b.cyl(0.0030, 0.0008, (x, -0.1058, z), ("SawEnamelRed", "SawEnamelBlue", "SawTinGold", "SawEnamelRed")[(i + r) % 4], rot=(90, 0, 0), segs=10)
        b.box((0.292, 0.0004, 0.026), (0, -0.0768, z - 0.049), "PaperOld", bevel=0.0)
        m.marker("Label_%d" % (r + 1), (0, -0.0774, z - 0.049))
    b.lathe([(0, 0.022), (0.012, 0.022), (0.016, 0.0)], "BlackPlastic", loc=(0.0, -0.0755, 0.165), rot=(90, 0, 0), segs=16, side="up")
    b.box((0.010, 0.020, 0.046), (0.0, -0.092, 0.165), "BlackPlastic", rot=(0, -32, 0), bevel=0.002)
    # Spare ones on top, and a card of wire that must not be there.
    for x in (-0.09, -0.045, 0.02):
        b.lathe([(0, 0.0), (0.0068, 0.0), (0.0068, 0.004), (0.0060, 0.005), (0.0055, 0.034), (0, 0.035)], "SawPorcelain", loc=(x, -0.040, h / 2 + (0.0 if x < 0 else 0.0068)), rot=(0, 0 if x < 0 else 90, 20), segs=12)
    for x in (-0.10, -0.03, 0.05, 0.11):
        rod(b, [(x, -0.030, h / 2), (x, -0.012, h / 2 + 0.05), (x, -0.008, 0.70)], 0.0052, "StripWhite", bend=0.02, segs=6)
    save(m, "sawmill_fuses")


# ----------------------------------------------------------------------------- lamps
@model
def sawmill_ceiling_lamp():
    m = kit.Model("SawmillCeilingLamp")
    b = m.root
    w = 1.28
    b.box((w, 0.150, 0.028), (0, 0, -0.014), "FixtureYellowed", bevel=0.003)
    glow = m.part("CoverGlow", weighted=False)
    segs = 9
    rows = []
    for i in range(9):
        x = (i / 8 - 0.5) * (w - 0.03)
        row = []
        for j in range(segs + 1):
            a = math.pi * j / segs
            row.append((x, 0.066 * math.cos(a), -0.028 - 0.052 * math.sin(a) ** 0.7))
        rows.append(row)
    grid(glow, rows[::-1], "SawCoverGlow")
    for x in (-w / 2 + 0.010, w / 2 - 0.010):
        b.box((0.024, 0.146, 0.062), (x, 0, -0.055), "FixtureYellowed", bevel=0.006, segs=2)
    # What crept in and did not come out again.
    rng = random.Random(77)
    specks = m.part("Flies", weighted=False)
    for k in range(34):
        x = rng.gauss(0.30, 0.16) if k % 3 else rng.uniform(-0.58, 0.58)
        x = max(-0.58, min(0.58, x))
        a = math.radians(90 + rng.gauss(0, 17))
        specks.box((rng.uniform(0.003, 0.009), rng.uniform(0.002, 0.004), 0.0008), (x, 0.0668 * math.cos(a), -0.0285 - 0.0526 * math.sin(a) ** 0.7), "FlySpeck", rot=(90 - math.degrees(a), 0, rng.uniform(0, 180)), bevel=0.0)
    save(m, "sawmill_ceiling_lamp")


@model
def sawmill_bulkhead():
    """A round lamp with a cage over the glass, for places where planks are carried."""
    m = kit.Model("SawmillBulkhead")
    b = m.root
    b.lathe([(0, 0), (0.102, 0), (0.104, -0.006), (0.102, -0.022), (0.086, -0.026), (0, -0.026)], "SawSteelDark", segs=30)
    glow = m.part("BulbGlow", weighted=False)
    glow.lathe([(0.084, -0.024), (0.080, -0.050), (0.058, -0.074), (0.026, -0.084), (0, -0.086)], "SawBulbGlow", segs=26)
    for k in range(3):
        a = k * math.pi / 3
        c, s = math.cos(a), math.sin(a)
        rod(b, [(0.094 * c, 0.094 * s, -0.022), (0.090 * c, 0.090 * s, -0.062), (0.040 * c, 0.040 * s, -0.095), (-0.040 * c, -0.040 * s, -0.095), (-0.090 * c, -0.090 * s, -0.062), (-0.094 * c, -0.094 * s, -0.022)], 0.0024, "SawIron", bend=0.03, segs=6)
    b.tube([(0.089 * math.cos(a * math.pi / 12), 0.089 * math.sin(a * math.pi / 12), -0.060) for a in range(25)], 0.0024, "SawIron", segs=6)
    save(m, "sawmill_bulkhead")


if __name__ == "__main__":
    write_materials()
    for made, function in MAKERS.items():
        if not ONLY or made in ONLY:
            print("MAKING", made, flush=True)
            function()
    print("SAWMILL_MODELS_OK")
