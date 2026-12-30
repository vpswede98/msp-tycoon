"""The four people the firm meets outside the garage. Exports four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_people_2.py

birgitta.glb   Reception, 62. Sits. Origin on the floor under the centre of the seat (0.45 high).
               The desk's edge is at y = -0.27 and its top at 0.72.
eva.glb        The dentist, 51. Stands. Origin on the floor between her clogs.
zeb.glb        16. Sits, seat 0.45, his laptop on his knees. Origin as Birgitta's.
gittan.glb     Owns the yarn shop, 58. Stands. Origin on the floor between her shoes.

All face -Y, and their left is +X. The style is the one under "Characters" in
docs/ART_DIRECTION.md: outlines written by hand, flat facets, no textures. The building blocks
are the ones in make_friend.py. Also writes their materials to game/materials/.

There is no skeleton. Each object turns round its own origin, and game/friend/clinic_people.gd
(for Gittan game/friend/gittan_view.gd) puts them together again:
  Seat                    what sits still: hips, legs, shoes. Birgitta and Zeb.
  Legs, ShoeL, ShoeR      who stands: the legs lean from the floor, the shoes stay.
  Torso, Head             origin at the hips and at the base of the skull.
  UpperArm, Forearm, Hand with L or R: origin at the shoulder, the elbow and the wrist.
Markers: Eyes, ClickSpot (the middle of the chest), NameTag (above the hair), and for each hand
Fingers and Back with L or R: straight ahead of the wrist along the hand, and straight up from
the back of it. The view turns the hands by them.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_friend.py builds Jocke when it is loaded. Only its building blocks are wanted here.
_export = kit.Model.export
kit.Model.export = lambda self, path: None
from make_friend import at, on_quad, orient, outline, oval, ring, solid  # noqa: E402
kit.Model.export = _export

CLOTH = {"dust": 0.0, "speckle": 0.24, "rough_var": 0.1, "grain_depth": 0.00015, "grain_scale": 1200.0}
WOOL = {"dust": 0.0, "speckle": 0.42, "grain_depth": 0.0004, "grain_scale": 420.0}
HAIR = {"dust": 0.0, "speckle": 0.30, "grain_depth": 0.00025, "grain_scale": 700.0}
SKIN = {"dust": 0.0, "rough_var": 0.2}
WOOD = {"dust": 0.0, "speckle": 0.2, "rough_var": 0.3}
PLAIN = {"dust": 0.0}
# name: (colour, roughness, extra parameters for surface.gdshader)
PEOPLE = {
    "PeopleDark": ("#211D1A", 0.5, PLAIN),              # eyes, mouths, what is inside a sleeve
    "BirgittaSkin": ("#D0A08A", 0.62, SKIN),
    "BirgittaCheek": ("#C48873", 0.62, SKIN),
    "BirgittaHair": ("#A7A297", 0.92, HAIR),
    "BirgittaBlouse": ("#C9C6BB", 0.85, CLOTH),
    "BirgittaHairDark": ("#7F796F", 0.92, HAIR),
    "BirgittaLips": ("#A0605A", 0.55, SKIN),
    "BirgittaBlouseShade": ("#7D7B74", 0.9, CLOTH),
    "BirgittaVest": ("#74434A", 0.95, WOOL),
    "BirgittaVestRib": ("#5C343B", 0.95, WOOL),
    "BirgittaSlacks": ("#3A4048", 0.88, CLOTH),
    "BirgittaSock": ("#8C8A84", 0.95, WOOL),
    "BirgittaSandal": ("#6B4C35", 0.75, WOOD),
    "BirgittaFrame": ("#5E3524", 0.35, PLAIN),
    "BirgittaCord": ("#3B4A44", 0.8, PLAIN),
    "BirgittaMend": ("#D9D4C4", 0.8, PLAIN),
    "EvaSkin": ("#C6957B", 0.6, SKIN),
    "EvaSkinWashed": ("#C08C76", 0.6, SKIN),            # knuckles, from washing them forty times a day
    "EvaLips": ("#A65F54", 0.5, SKIN),
    "EvaHair": ("#3D2E26", 0.8, HAIR),
    "EvaHairGrey": ("#8E877D", 0.85, HAIR),
    "EvaTunic": ("#6F8A86", 0.86, CLOTH),
    "EvaTunicEdge": ("#587370", 0.86, CLOTH),
    "EvaTrousers": ("#C4C1B6", 0.86, CLOTH),
    "EvaMask": ("#A9BCC0", 0.9, CLOTH),
    "EvaClogWood": ("#B08B5E", 0.7, WOOD),
    "EvaClogWhite": ("#CFCABC", 0.5, WOOD),
    "EvaClogBlue": ("#2F4E6B", 0.38, PLAIN),            # what was left in the tin when the boat was done
    "EvaSteel": ("#8C8D8A", 0.35, {"dust": 0.0, "metallic": 0.8}),
    "ZebSkin": ("#D3A78F", 0.6, SKIN),
    "ZebSkinRed": ("#C48D78", 0.6, SKIN),
    "ZebHair": ("#97804F", 0.9, HAIR),
    "ZebCap": ("#70382D", 0.88, CLOTH),
    "ZebCapFront": ("#CBC4B1", 0.85, CLOTH),
    "ZebCapPrint": ("#2F2B28", 0.8, PLAIN),
    "ZebHood": ("#3E4247", 0.92, CLOTH),
    "ZebHoodRib": ("#303338", 0.94, WOOL),
    "ZebHoodInside": ("#1E2023", 0.95, CLOTH),
    "ZebPrint": ("#A9A595", 0.8, PLAIN),
    "ZebJeans": ("#5A6675", 0.88, CLOTH),
    "ZebJeansWorn": ("#7C8894", 0.9, CLOTH),
    "ZebShoe": ("#B3AEA0", 0.8, {"dust": 0.2, "speckle": 0.2}),
    "ZebShoeDark": ("#3B3B3A", 0.8, PLAIN),
    "ZebLaptop": ("#8F9290", 0.45, PLAIN),
    "ZebLaptopDark": ("#2A2C2E", 0.55, PLAIN),
    "GittanSkin": ("#C99C84", 0.64, SKIN),
    "GittanSkinCheek": ("#BD8B76", 0.64, SKIN),
    "GittanHair": ("#A7A49C", 0.88, HAIR),
    "GittanHairLow": ("#8F897F", 0.9, HAIR),  # the strands of the plait that lie underneath
    "GittanHairDark": ("#7A7368", 0.9, HAIR),
    "GittanWool": ("#A19176", 0.97, WOOL),
    "GittanWoolDark": ("#54443A", 0.97, WOOL),
    "GittanWoolInside": ("#2E2520", 0.97, WOOL),
    "GittanLips": ("#A0675A", 0.6, SKIN),
    "GittanWoolGreen": ("#4F6057", 0.97, WOOL),
    "GittanSkirt": ("#58514E", 0.95, WOOL),
    "GittanBlouse": ("#8396A0", 0.86, CLOTH),
    "GittanTights": ("#35322F", 0.9, CLOTH),
    "GittanShoe": ("#4E3526", 0.6, {"dust": 0.1, "rough_var": 0.3}),
    "GittanButton": ("#3E2C20", 0.45, PLAIN),
    "GittanButtonOrange": ("#CE6A25", 0.4, PLAIN),
}
for _name, (_colour, _rough, _extra) in PEOPLE.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
kit.MATERIALS["BirgittaLens"] = ("#B9CBD6", 0.0, 0.16, 0.0, 0.14)
kit.MATERIALS["ZebScreen"] = ("#A9BEC6", 0.0, 0.3, 1.2, 1.0)
kit.MATERIALS["ZebScreenDark"] = ("#33454C", 0.0, 0.3, 0.6, 1.0)

OUT = kit.out_dir(sys.argv)
MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "materials"))
DARK = "PeopleDark"


def write_materials():
    """The same .tres files tools/godot/make_materials.py writes for everything else."""
    for name, (colour, rough, extra) in PEOPLE.items():
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        params = {"roughness": rough, "metallic": 0.0}
        params.update(extra)
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/surface.gdshader" id="1"]', "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")',
                 "shader_parameter/albedo = Color(%.4f, %.4f, %.4f, 1)" % rgb]
        lines += ["shader_parameter/%s = %r" % (k, float(v)) for k, v in params.items()]
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


# ---------------------------------------------------------------------------
# What all four are put together from

def loft(part, rings, mat, caps=(None, None)):
    """As in make_friend.py, but an end is closed only when `caps` names a material for it. Ends that
    are pushed into another shape are left open: nobody sees them, and the budget is small."""
    pick = mat if callable(mat) else (lambda band, side: mat)
    n = len(rings[0])
    polys = []
    for i, (a, b) in enumerate(zip(rings[:-1], rings[1:])):
        for j in range(n):
            k = (j + 1) % n
            polys.append(([a[j], a[k], b[k], b[j]], pick(i, j)))
    if caps[0]:
        polys.append((list(reversed(rings[0])), caps[0]))
    if caps[1]:
        polys.append((list(rings[-1]), caps[1]))
    solid(part, polys)


def prism(part, a, b, ra, rb, mat, n=6, side=(1, 0, 0), phase=0.0, extend=(0.0, 0.0), caps=(None, None), blunt=None):
    """A stiff limb from a to b, as in make_friend.py, with open ends unless `caps` says so."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    turn = orient(d, side).to_3x3()
    rows = [(a - d * extend[0], ra, 1.0), (b + d * extend[1], rb, 1.0)]
    if blunt is not None:
        rows.append((b + d * (extend[1] + blunt[0]), rb, blunt[1]))
    loft(part, [[c + turn @ Vector((x * k, y * k, 0.0)) for x, y in oval(n, r[0], r[1], phase)] for c, r, k in rows], mat, caps)


def slab(part, frame, rings, mat, caps=(None, None)):
    loft(part, [[frame @ Vector((dx + sx * hw, dy + sy * hh, along)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                for along, hw, hh, dx, dy in rings], mat, caps)


def chip(part, frame, w, h, out, mat, sink=0.003):
    """Something small that sits on a surface: a front and four sides, no back. The frame is one of
    on_quad: X along, Z up, -Y out of the surface."""
    back = [(-w / 2, sink, -h / 2), (w / 2, sink, -h / 2), (w / 2, sink, h / 2), (-w / 2, sink, h / 2)]
    loft(part, [[frame @ Vector(p) for p in back], [frame @ Vector((x, -out, z)) for x, _, z in back]], mat, (None, mat))


def flap(part, corners, thick, mat):
    """A piece of cloth lying on something: a collar point."""
    corners = [Vector(c) for c in corners]
    n = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized() * thick
    if n.y > 0.0:
        n = -n
    loft(part, [corners, [c + n for c in corners]], mat, (None, mat))


def vee(part, rings, rows, mat, lift=0.003):
    """The opening at a neck, laid on the front panel. rows are (ring, half width) from the top
    down; the last one is (ring, how far on to the next ring below) where the point is."""
    o = Vector((0, -lift, 0))
    mid = lambda r: (rings[r][0] + rings[r][1]) / 2  # noqa: E731
    points = [(mid(r) + Vector((-w, 0, 0)) + o, mid(r) + Vector((w, 0, 0)) + o) for r, w in rows[:-1]]
    for (a, b), (c, d) in zip(points[:-1], points[1:]):
        part.poly([c, d, b, a], mat)
    r, on = rows[-1]
    a, b = points[-1]
    part.poly([mid(r).lerp(mid(r - 1), on) + o, b, a], mat)


def lump(part, frame, r, mat):
    """A curl: six points, and none of them where a die would have it."""
    a, b, c, d, e, f = [frame @ (Vector(v) * r) for v in ((0.85, 0.35, 0.1), (-0.3, 0.9, 0.0), (-0.85, -0.30, 0.15), (0.35, -0.9, -0.1), (0.1, 0.1, 0.62), (-0.1, 0.0, -0.66))]
    solid(part, [([p, q, t], mat) for t in (e, f) for p, q in ((a, b), (b, c), (c, d), (d, a))])


def cap_of_hair(part, shape, line, rows, mat, top):
    """Hair as one mass. `line` is the height of the hairline at each of the ten corners. It begins
    close to the skin, so it has an edge and not the brim of a hat."""
    edge = ring(shape, 0.0, grow=0.975)
    for i, z in enumerate(line):
        edge[i].z = z
    rings = [edge] + rows
    loft(part, rings, mat, (None, top))
    return rings


class Person(kit.Model):
    def piece(self, name, pivot):
        p = self.part(name, weighted=False)
        p.pivot = tuple(pivot)
        return p

    def finish(self, eyes, chest, top, file_name):
        self.marker("Eyes", tuple(eyes))
        self.marker("ClickSpot", tuple(chest))
        self.marker("NameTag", (eyes[0], eyes[1] + 0.05, top + 0.14))
        every = [v.co for p in self.parts for v in p.bm.verts]
        print("PEOPLE %s tris=%d x=%.3f..%.3f y=%.3f..%.3f z=%.4f..%.3f eyes=%.3f" % (
            self.name, sum(len(f.verts) - 2 for p in self.parts for f in p.bm.faces),
            min(v.x for v in every), max(v.x for v in every), min(v.y for v in every), max(v.y for v in every),
            min(v.z for v in every), max(v.z for v in every), eyes[2]))
        print("PEOPLE parts", {p.name: sum(len(f.verts) - 2 for f in p.bm.faces) for p in self.parts if p.bm.faces})
        self.export(os.path.join(OUT, file_name))


def body_ring(z, shape, dy=0.0, dx=0.0, roll=0.0, tilt=0.0):
    return ring(outline(*shape), z, shift=(dx, dy), roll=roll, tilt=tilt)


def side_quad(rings, band, side):
    k = (side + 1) % len(rings[0])
    return rings[band][side], rings[band][k], rings[band + 1][k], rings[band + 1][side]


# across a hand: a flat palm, a rounder back
SECTION = ((-1.0, -0.25), (-0.72, -1.0), (0.72, -1.0), (1.0, -0.25), (0.70, 0.95), (-0.76, 0.95))


def hand(model, part, side, wrist, fingers, back, thumb, skin, wide=1.0, long=1.0, thick=1.0, curl=(20.0, 30.0),
         spread=1.0, knuckle=None, thumb_curl=0.0):
    """A mitten: palm and fingers in one piece, bent at the knuckles and once more in the middle
    of the fingers, cut slanting because the little finger is the short one. The thumb grows out
    of the ball at its root, not out of the side of a block. `thumb` is roughly where it points."""
    fingers = Vector(fingers).normalized()
    back = Vector(back)
    back = (back - fingers * back.dot(fingers)).normalized()
    across = back.cross(fingers)
    if across.dot(Vector(thumb)) < 0.0:
        across = -across
    frame = Matrix.Translation(wrist) @ Matrix((across, back, fingers)).transposed().to_4x4()
    turn = lambda a: Matrix.Rotation(math.radians(a), 4, "X")  # noqa: E731
    go = lambda z: Matrix.Translation((0, 0, z * long))  # noqa: E731

    def cut(m, w, h, dx=0.0, slant=0.0):
        return [m @ Vector((dx + u * w * wide, v * h * thick, u * slant)) for u, v in SECTION]

    a, b = curl
    knuckles = frame @ go(0.080) @ turn(a * 0.5)
    middle = knuckles @ turn(a * 0.5) @ go(0.040) @ turn(b * 0.5)
    tip = middle @ turn(b * 0.5) @ go(0.030)
    rings = [
        cut(frame @ go(-0.050), 0.0225, 0.0175),
        cut(frame @ go(0.002), 0.0250, 0.0170),
        cut(frame @ go(0.040), 0.0370, 0.0175, 0.001),
        cut(knuckles, 0.0405, 0.0150, 0.0, 0.007),
        cut(middle, 0.0375, 0.0120, 0.001, 0.009),
        cut(tip, 0.0320, 0.0095, 0.003, 0.011),
        cut(tip @ go(0.011), 0.0225, 0.0055, 0.004, 0.010),
    ]
    red = knuckle or skin
    loft(part, rings, lambda band, s: red if band == 3 and s in (3, 4) else skin, (None, skin))
    # the ball of the thumb, sunk into the palm, and the thumb itself
    root = [frame @ Vector((x * wide, y * thick, z * long)) for x, y, z in
            ((0.010, -0.017, 0.052), (0.010, 0.011, 0.054), (0.022, 0.008, 0.000), (0.020, -0.018, 0.002))]
    joint = frame @ Vector((0.043 * wide * spread, -0.008 * thick, 0.046 * long))
    way = (frame.to_3x3() @ Vector((0.34 * spread - 0.012 * thumb_curl, -0.12 - 0.018 * thumb_curl, 1.0))).normalized()
    t = orient(way, across).to_3x3()
    square = lambda c, w, h: [c + t @ Vector((x * w, y * h, 0)) for x, y in ((-1, -1), (-1, 1), (1, 1), (1, -1))]  # noqa: E731
    loft(part, [root, square(joint, 0.0125 * wide, 0.0125 * thick), square(joint + way * 0.026 * long, 0.0125 * wide, 0.0110 * thick),
                square(joint + way * 0.041 * long, 0.0070 * wide, 0.0060 * thick)], skin, (None, skin))
    model.marker("Fingers" + side, tuple(wrist + fingers * 0.1))
    model.marker("Back" + side, tuple(wrist + back * 0.1))
    return frame


def upper_arm(part, shoulder, elbow, sign, top, low, mat, cut=None):
    """The top is cut off sloping, so the shoulder falls from the neck and has no corner. `cut`
    is (how far down, skin, half size, shade inside the sleeve) for a short sleeve with a bare arm coming out of it."""
    down = (elbow - shoulder).normalized()
    turn = orient(down, (0, 1, 0)).to_3x3()
    length = (elbow - shoulder).length
    stop = length if cut is None else cut[0]
    rings = []
    rows = [(-0.036, top * 0.66, top * 0.62, 0.75), (0.026, top, top * 0.94, 0.35), (stop, low, low * 0.95, 0.0)]
    if cut is None:
        rows.append((length + low * 0.62, low * 0.60, low * 0.58, 0.0))
    for along, rx, ry, slope in rows:
        centre = shoulder + down * along
        points = [centre + turn @ Vector((x, y, 0.0)) for x, y in oval(6, rx, ry, 0.0)]
        rings.append([p - Vector((0, 0, (p.x - centre.x) * sign * slope)) for p in points])
    if cut is None:
        loft(part, rings, mat, (None, mat))
    else:
        loft(part, rings, mat, (None, cut[3]))
        half = cut[2]
        prism(part, shoulder + down * (stop - 0.05), elbow, (half * 1.12, half * 1.08), (half * 0.92, half * 0.96), cut[1],
              side=(0, 1, 0), extend=(0.0, 0.012), blunt=(half * 0.5, 0.62), phase=0.5, caps=(None, cut[1]))


def shoe(part, x, y, yaw, sole, upper, half, mat, sole_mat, height, pitch=0.0):
    """A shoe from its side outline, full in the middle and pinched at both sides. Outlines are
    (y, z) with the heel at +y. `mat` may be a function of (band, side)."""
    part.xform = Matrix.Translation((x, y, height)) @ kit._matrix((0, 0, 0), (pitch, 0, yaw))
    for shape, material, w, pinch in ((sole, sole_mat, half + 0.003, 0.95), (upper, mat, half, 0.90)):
        middle = sum(p[0] for p in shape) / len(shape)
        low = min(p[1] for p in shape)
        cuts = ((-w, pinch, pinch), (0.0, 1.0, 1.0), (w, pinch, pinch)) if shape is upper else ((-w, 1.0, 1.0), (w, 1.0, 1.0))
        rings = [[Vector((dx, (py - middle) * grow + middle, (pz - low) * tall + low)) for py, pz in shape] for dx, grow, tall in cuts]
        end = material(0, 0) if callable(material) else material
        loft(part, rings, material, (end, end))
    part.xform = Matrix.Identity(4)


def skull_at(neck, up, ahead, pitch, roll, yaw):
    return Matrix.Translation(neck + Vector((0.0, -ahead, up))) @ kit._matrix((0, 0, 0), (pitch, roll, yaw))


class Face:
    """A head from outlines, and small flat things put on its front panel at (x, z)."""

    def __init__(self, part, skull, rows, mat):
        self.part, self.skull = part, skull
        self.depth = [(z, shape[1]) for z, shape in rows]
        part.xform = skull
        self.rings = [ring(outline(*shape), z) for z, shape in rows]
        loft(part, self.rings, mat, (mat(0, 0) if callable(mat) else mat, None))

    def front(self, z):
        for (za, fa), (zb, fb) in zip(self.depth[:-1], self.depth[1:]):
            if za <= z <= zb:
                return -(fa + (fb - fa) * (z - za) / (zb - za))
        return -self.depth[-1][1]

    def put(self, w, h, x, z, mat, spin=0.0, out=0.0025):
        """A chip on the face, lying along it: brow, eye, mouth. `spin` lifts its right end."""
        lean = math.degrees(math.atan2(self.front(z + 0.004) - self.front(z - 0.004), 0.008))
        frame = self.skull @ Matrix.Translation((x, self.front(z), z)) @ kit._matrix((0, 0, 0), (-lean, 0, 0)) @ kit._matrix((0, 0, 0), (0, -spin, 0))
        old, self.part.xform = self.part.xform, Matrix.Identity(4)
        chip(self.part, frame, w, h, out, mat)
        self.part.xform = old

    def line(self, w, h, x, z, mat, spin=0.0, out=0.0032):
        """The same with no thickness, for a line on something that is there already."""
        lean = math.degrees(math.atan2(self.front(z + 0.004) - self.front(z - 0.004), 0.008))
        frame = Matrix.Translation((x, self.front(z), z)) @ kit._matrix((0, 0, 0), (-lean, 0, 0)) @ kit._matrix((0, 0, 0), (0, -spin, 0))
        self.part.poly([frame @ Vector(c) for c in ((-w / 2, -out, -h / 2), (w / 2, -out, -h / 2), (w / 2, -out, h / 2), (-w / 2, -out, h / 2))], mat)

    def nose(self, top, tip, left, right, mat, under=None):
        """One wedge. Each corner is (x, how far out, z)."""
        a, b, c, d = [Vector((x, self.front(z) - out, z)) for x, out, z in (top, tip, left, right)]
        solid(self.part, [([a, b, c], mat), ([a, d, b], mat), ([b, d, c], under or mat), ([a, c, d], mat)])


# ---------------------------------------------------------------------------
# Birgitta. Small, round and soft, everything about her kept in order. Glasses low on the nose,
# on a cord that broke and was wound together again with white thread.

def make_birgitta():
    m = Person("Birgitta")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.105, 0.150, (0.186, -0.090), (0.222, 0.012), (0.182, 0.112), 0.090, 0.146)
    loft(seat, [body_ring(0.4485, [v if not isinstance(v, tuple) else (v[0] * 0.95, v[1]) for v in hips]), body_ring(0.600, hips)], "BirgittaSlacks")
    # knees together and turned a little to her left, ankles crossed under the chair
    for sx, hip, knee, ankle, yaw in ((-1, (-0.090, 0.0, 0.540), (-0.052, -0.395, 0.500), (0.022, -0.300, 0.085), 16.0),
                                      (1, (0.095, 0.0, 0.540), (0.105, -0.385, 0.502), (0.092, -0.385, 0.085), 9.0)):
        hip, knee, ankle = Vector(hip), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.104, 0.096), (0.070, 0.066), "BirgittaSlacks", extend=(0.0, 0.030), blunt=(0.026, 0.68), caps=(None, "BirgittaSlacks"))
        d = (ankle - knee).normalized()
        prism(seat, knee + Vector((0, 0.012, -0.010)), ankle - d * 0.050, (0.064, 0.062), (0.060, 0.062), "BirgittaSlacks", phase=0.5, caps=(None, "BirgittaSlacks"))
        prism(seat, ankle - d * 0.080, ankle + d * 0.010, (0.042, 0.044), (0.040, 0.046), "BirgittaSock", n=4, phase=0.5)
        # indoor sandals with a cork sole and one broad strap, over thick socks
        shoe(seat, ankle.x, ankle.y, yaw,
             [(0.066, 0.0), (0.066, 0.034), (-0.060, 0.026), (-0.178, 0.024), (-0.182, 0.0)],
             [(0.056, 0.030), (0.046, 0.078), (-0.030, 0.092), (-0.110, 0.062), (-0.168, 0.044), (-0.170, 0.026)],
             0.041, lambda band, s: "BirgittaSandal" if s == 2 else "BirgittaSock", "BirgittaSandal", 0.0)

    pivot = Vector((0, 0.020, 0.530))
    torso = m.piece("Torso", pivot)
    rows = [
        (0.560, (0.104, 0.158, (0.188, -0.100), (0.226, 0.010), (0.186, 0.114), 0.090, 0.148), 0.000, 0.0),
        (0.600, (0.108, 0.166, (0.190, -0.106), (0.226, 0.010), (0.186, 0.114), 0.090, 0.150), 0.000, 0.0),
        (0.690, (0.108, 0.166, (0.176, -0.105), (0.197, 0.011), (0.170, 0.112), 0.086, 0.148), 0.002, 0.0),
        (0.795, (0.104, 0.206, (0.170, -0.122), (0.190, 0.012), (0.164, 0.116), 0.084, 0.154), 0.002, 0.02),
        (0.870, (0.086, 0.174, (0.162, -0.096), (0.188, 0.014), (0.160, 0.118), 0.084, 0.160), -0.002, 0.02),
        (0.945, (0.058, 0.112, (0.136, -0.066), (0.170, 0.016), (0.142, 0.106), 0.076, 0.150), -0.010, 0.02),
        (0.992, (0.044, 0.074, (0.082, -0.050), (0.104, 0.018), (0.086, 0.082), 0.050, 0.112), -0.018, 0.0),
        (1.022, (0.038, 0.062, (0.060, -0.042), (0.070, 0.010), (0.060, 0.060), 0.036, 0.080), -0.026, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll, tilt=-0.42 if z < 0.61 else 0.0) for z, shape, dy, roll in rows]     # it rides up over her lap

    def knit(band, side):
        if band == 0:
            return "BirgittaVestRib"
        if band >= 6 or (band == 5 and side in (2, 3, 7, 8)):
            return "BirgittaBlouse"
        return "BirgittaVest"

    loft(torso, tr, knit, (None, "BirgittaBlouse"))
    vee(torso, tr, [(7, 0.034), (6, 0.040), (5, 0.034), (4, 0.010), (4, 0.16)], "BirgittaBlouse")
    # collar: two points lying down, one of them half under the vest
    flap(torso, [(0.004, -0.092, 1.018), (0.054, -0.072, 1.030), (0.070, -0.082, 0.998), (0.034, -0.126, 0.950)], 0.006, "BirgittaBlouse")
    flap(torso, [(-0.004, -0.092, 1.018), (-0.054, -0.072, 1.030), (-0.066, -0.084, 1.000), (-0.026, -0.122, 0.962)], 0.006, "BirgittaBlouse")
    # her name badge, straight, because she put it on with a ruler
    spot = on_quad(*side_quad(tr, 4, 1), 0.36, 0.20)
    for w, h, out, mat in ((0.050, 0.017, 0.004, "BirgittaMend"), (0.032, 0.004, 0.005, DARK)):
        torso.poly([spot @ Vector(c) for c in ((-w / 2, -out, -h / 2), (w / 2, -out, -h / 2), (w / 2, -out, h / 2), (-w / 2, -out, h / 2))], mat)

    neck = Vector((0.0, -0.034, 1.066))
    prism(torso, (0, -0.016, 1.000), neck + Vector((0, -0.006, 0.026)), (0.054, 0.054), (0.052, 0.054), "BirgittaSkin")

    for name, sx, elbow, wrist in (("L", 1.0, (0.262, -0.052, 0.752), (0.150, -0.252, 0.772)), ("R", -1.0, (-0.268, -0.046, 0.748), (-0.172, -0.254, 0.776))):
        shoulder = Vector((sx * 0.158, 0.014, 0.934 + sx * 0.004))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.068, 0.062, "BirgittaBlouse")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow, wrist - along * 0.050, (0.060, 0.058), (0.050, 0.047), "BirgittaBlouse", side=(0, 0, 1), extend=(0.024, 0.0), caps=("BirgittaBlouse", "BirgittaBlouseShade"))
        prism(fore, wrist - along * 0.054, wrist - along * 0.012, (0.035, 0.030), (0.035, 0.029), "BirgittaBlouse", side=(0, 0, 1), caps=(None, "BirgittaBlouseShade"))
        part = m.piece("Hand" + name, wrist)
        if name == "L":
            hand(m, part, "L", wrist, (-0.30, -1.0, -0.12), (0.10, -0.12, 1.0), (-1, 0, 0), "BirgittaSkin", wide=0.98, long=0.90, thick=1.18, curl=(12.0, 18.0))
        else:
            # the pen lies in the fork of the thumb and leaves the fist between thumb and finger
            f = hand(m, part, "R", wrist, (0.46, -1.0, -0.16), (-0.62, -0.16, 0.76), (0.5, 0, 1), "BirgittaSkin", wide=0.98, long=0.90, thick=1.18, curl=(40.0, 56.0), spread=0.80, thumb_curl=14.0)
            point = Vector((-0.150, -0.378, 0.7335))
            fork = f @ Vector((0.046, 0.012, 0.040))
            d = (fork - point).normalized()
            prism(part, point + d * 0.010, point + d * 0.150, (0.0042, 0.0042), (0.0042, 0.0042), "BirgittaCord", n=4, side=(1, 0, 0))
            prism(part, point, point + d * 0.010, (0.0010, 0.0010), (0.0040, 0.0040), "BirgittaMend", n=4, side=(1, 0, 0))

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.098, 0.020, 7.0, -3.0, 4.0)
    face = Face(head, skull, [
        (-0.108, (0.026, 0.056, (0.046, -0.038), (0.054, 0.006), (0.048, 0.044), 0.030, 0.056)),
        (-0.080, (0.036, 0.084, (0.066, -0.052), (0.076, 0.006), (0.066, 0.056), 0.034, 0.072)),
        (-0.030, (0.040, 0.090, (0.075, -0.056), (0.084, 0.010), (0.074, 0.064), 0.036, 0.084)),
        (0.012, (0.040, 0.086, (0.066, -0.060), (0.080, 0.010), (0.074, 0.068), 0.038, 0.088)),
        (0.070, (0.034, 0.070, (0.054, -0.048), (0.070, 0.010), (0.062, 0.060), 0.032, 0.078)),
    ], lambda band, s: "BirgittaCheek" if band == 1 and s in (1, 9) else "BirgittaSkin")
    face.nose((0.000, 0.002, 0.014), (0.001, 0.027, -0.024), (0.018, 0.0, -0.031), (-0.017, 0.0, -0.031), "BirgittaSkin", "BirgittaCheek")
    # soft under the chin
    slab(head, kit._matrix((0, -0.052, -0.088), (0, 0, 0)), [(-0.034, 0.024, 0.012, 0, 0.014), (-0.018, 0.034, 0.024, 0, 0.004), (0.006, 0.030, 0.022, 0, 0.0)], "BirgittaSkin", ("BirgittaSkin", None))
    for sx, z, w in ((1, 0.0090, 0.0140), (-1, 0.0080, 0.0130)):
        face.put(w, 0.0085, sx * 0.0290, z, DARK)
        face.put(0.0250, 0.0060, sx * 0.0305, z + 0.0068, "BirgittaSkin", spin=sx * -9, out=0.0045)        # heavy lids
        face.put(0.0260, 0.0050, sx * 0.0310, z + 0.0245, "BirgittaHairDark", spin=sx * -8 + 2, out=0.0030)
        slab(head, kit._matrix((sx * 0.082, 0.012, -0.014), (-6, 0, sx * 14)), [(-0.020, 0.005, 0.009, 0, 0), (0.018, 0.007, 0.012, 0, 0)], "BirgittaSkin", ("BirgittaMend", None))
    face.line(0.0300, 0.0070, 0.001, -0.0560, "BirgittaLips", spin=-2, out=0.0022)
    face.line(0.0290, 0.0018, 0.001, -0.0560, DARK, spin=-2)

    # glasses: half as high as they are wide, far down on the nose
    spec = skull @ kit._matrix((0.001, -0.111, -0.0090), (-6, 1.5, 0))
    hinge = []
    head.xform = spec
    for sx in (-1.0, 1.0):
        cx = sx * 0.0300
        outer = [(cx - 0.018, -0.0135), (cx + 0.018, -0.0135), (cx + 0.0255, 0.0005), (cx + 0.0225, 0.0110), (cx - 0.0225, 0.0110), (cx - 0.0255, 0.0005)]
        inner = [(cx + (x - cx) * 0.80, z * 0.74) for x, z in outer]
        for k in range(6):
            j = (k + 1) % 6
            rim = [(outer[k][0], 0.0, outer[k][1]), (outer[j][0], 0.0, outer[j][1]), (inner[j][0], 0.0, inner[j][1]), (inner[k][0], 0.0, inner[k][1])]
            head.poly(rim, "BirgittaFrame")
        head.poly([(x, 0.0, z) for x, z in inner], "BirgittaLens")
        a, b = Vector((sx * 0.0535, 0.001, 0.0080)), Vector((sx * 0.0900, 0.1230, 0.0230))
        prism(head, a, b, (0.0030, 0.0030), (0.0030, 0.0030), "BirgittaFrame", n=3, side=(0, 0, 1), phase=0.5)
        hinge.append(spec @ (a.lerp(b, 0.62)))
    head.xform = Matrix.Identity(4)
    chip(head, spec @ Matrix.Translation((0, 0, 0.005)), 0.018, 0.0036, 0.001, "BirgittaFrame")
    # the cord: down in front of the ear, a slack loop by the jaw, round behind the neck
    for sx, top in zip((-1.0, 1.0), hinge):
        path = [top, top + Vector((sx * 0.012, -0.006, -0.050)), top + Vector((sx * 0.006, 0.004, -0.098)), top + Vector((-sx * 0.006, 0.052, -0.112)), Vector((sx * 0.012, neck.y + 0.078, neck.z + 0.014))]
        for i, (a, b) in enumerate(zip(path[:-1], path[1:])):
            prism(head, a, b, (0.0034, 0.0034), (0.0034, 0.0034), "BirgittaCord", n=3, extend=(0.001, 0.001))
        if sx > 0:
            a, b = path[1], path[2]
            prism(head, a.lerp(b, 0.10), a.lerp(b, 0.62), (0.0068, 0.0068), (0.0060, 0.0060), "BirgittaMend", n=4, side=(1, 0, 0), caps=("BirgittaMend", "BirgittaMend"))
            c = a.lerp(b, 0.40)
            prism(head, c, c + Vector((0.016, -0.006, -0.012)), (0.0026, 0.0026), (0.0018, 0.0018), "BirgittaMend", n=3)

    # hair: set every Friday. One mass, and the curls that have been let out along its edge
    head.xform = skull
    shape = [(-0.034, -0.090), (0.034, -0.090), (0.068, -0.062), (0.086, 0.006), (0.080, 0.068), (0.038, 0.096), (-0.038, 0.096), (-0.080, 0.068), (-0.086, 0.006), (-0.068, -0.062)]
    wavy = lambda grow, wave, dz, z, lift=0.0: [Vector((x * (grow + (wave if i % 2 else -wave)), y * (grow + (wave if i % 2 else -wave)) + 0.006, z + (dz if i % 2 else -dz) + (lift if y < -0.05 else 0.0)))  # noqa: E731
                                                for i, (x, y) in enumerate(shape)]
    cap_of_hair(head, shape, (0.058, 0.054, 0.034, 0.000, -0.062, -0.080, -0.078, -0.060, -0.002, 0.030),
                [wavy(1.17, -0.05, 0.010, 0.046, 0.026), wavy(1.13, 0.05, -0.008, 0.088), wavy(0.76, -0.05, 0.004, 0.122)], "BirgittaHair", "BirgittaHair")
    for x, y, z, r, turn in ((-0.040, -0.074, 0.062, 0.034, 20), (0.012, -0.080, 0.074, 0.033, 75), (0.056, -0.060, 0.052, 0.034, 130),
                             (-0.074, -0.026, 0.026, 0.034, 100), (0.078, -0.010, 0.016, 0.033, 10)):
        lump(head, kit._matrix((x, y, z), (turn * 0.5, turn, turn * 0.7)), r, "BirgittaHair")
    head.xform = Matrix.Identity(4)
    eyes = at(skull, (0.0, -0.088, 0.009))
    m.finish(eyes, (0, -0.19, 0.84), 1.300, "birgitta.glb")


# ---------------------------------------------------------------------------
# Eva. Straight as a rule, lean, quick. Her hands are held up in front of her and touch nothing,
# from thirty years of having just washed them. The two clogs were white. One of them split and
# was painted with what was over from her husband's boat.

def make_eva():
    m = Person("Eva")
    legs = m.piece("Legs", (0, 0, 0.0))
    feet = {"L": (0.104, -0.036, 10.0), "R": (-0.090, 0.012, -7.0)}
    for name, sx in (("L", 1.0), ("R", -1.0)):
        fx, fy, yaw = feet[name]
        hip, knee, ankle = Vector((sx * 0.074, 0.006, 0.900)), Vector((sx * 0.090 + (0.012 if sx > 0 else 0), fy * 0.6 - 0.012, 0.520)), Vector((fx, fy - 0.006, 0.098))  # a quarter of the way along the clog, so that its heel is behind the leg
        d = (ankle - knee).normalized()
        prism(legs, hip, knee, (0.074, 0.078), (0.0660, 0.0690), "EvaTrousers", extend=(0.0, 0.006), phase=0.5)
        prism(legs, knee + Vector((0, 0.002, 0.012)), ankle, (0.0650, 0.0680), (0.062, 0.076), "EvaTrousers", phase=0.5, caps=(None, "BirgittaBlouseShade"))
        prism(legs, ankle - d * 0.030, ankle + d * 0.040, (0.036, 0.042), (0.033, 0.040), "BirgittaBlouse", phase=0.5)
        clog = m.piece("Shoe" + name, (fx, fy, 0.0))
        blue = name == "L"
        wood, top = ("EvaClogWood", "EvaClogBlue") if blue else ("EvaClogWood", "EvaClogWhite")
        # wood under the whole foot with the arch cut out, the leather nailed on in front only
        shoe(clog, fx, fy, yaw,
             [(0.074, 0.0), (0.078, 0.044), (-0.030, 0.034), (-0.176, 0.040), (-0.196, 0.026), (-0.168, 0.0), (-0.075, 0.0), (-0.020, 0.016), (0.016, 0.0)],
             [(-0.028, 0.034), (-0.018, 0.104), (-0.072, 0.108), (-0.146, 0.078), (-0.190, 0.054), (-0.186, 0.034)],
             0.044, (lambda band, s, blue=blue, top=top: "EvaClogWood" if (not blue and s == 4 and band == 1) else top), wood, 0.0)
        # the heel in its sock, and the edge of the leather
        clog.xform = Matrix.Translation((fx, fy, 0)) @ kit._matrix((0, 0, 0), (0, 0, yaw))
        slab(clog, kit._matrix((0, 0, 0), (0, 0, 0)), [(0.036, 0.029, 0.034, 0, 0.032), (0.098, 0.031, 0.034, 0, 0.024)], "BirgittaBlouse")
        clog.xform = Matrix.Identity(4)
    waist = Vector((0.0, 0.0, 0.960))
    torso = m.piece("Torso", waist)
    rows = [
        (0.795, (0.078, 0.126, (0.150, -0.088), (0.196, 0.004), (0.150, 0.104), 0.074, 0.146), 0.000, 0.020),
        (0.905, (0.076, 0.118, (0.144, -0.082), (0.186, 0.004), (0.146, 0.100), 0.072, 0.140), 0.000, 0.012),
        (1.040, (0.062, 0.098, (0.106, -0.068), (0.128, 0.002), (0.110, 0.074), 0.058, 0.096), 0.000, 0.0),
        (1.250, (0.076, 0.148, (0.124, -0.090), (0.146, 0.004), (0.128, 0.084), 0.064, 0.110), 0.002, -0.010),
        (1.345, (0.060, 0.108, (0.120, -0.066), (0.150, 0.006), (0.134, 0.084), 0.070, 0.110), 0.004, -0.020),
        (1.412, (0.044, 0.076, (0.096, -0.050), (0.128, 0.010), (0.112, 0.072), 0.060, 0.096), 0.004, -0.020),
        (1.446, (0.036, 0.058, (0.058, -0.040), (0.070, 0.008), (0.060, 0.050), 0.036, 0.070), 0.002, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, s: "EvaTunicEdge" if band == 5 else "EvaTunic", caps=(DARK, "EvaTunicEdge"))
    # the opening of a dentist's tunic goes down one side, not the middle
    for band in range(0, 5):
        a, b, c, d = side_quad(tr, band, 0)
        o = Vector((0, -0.003, 0))
        torso.poly([a.lerp(b, 0.84) + o, a.lerp(b, 0.96) + o, d.lerp(c, 0.96) + o, d.lerp(c, 0.84) + o], "EvaTunicEdge")
    for band, v in ((4, 0.50), (3, 0.30), (2, 0.42), (1, 0.70)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.90, v, spin=45.0), 0.014, 0.014, 0.006, "EvaTrousers")
    # breast pocket on her right, a probe and a pen in it; two pockets below, one stretched by her keys
    spot = on_quad(*side_quad(tr, 3, 9), 0.50, 0.52, spin=2.0)
    chip(torso, spot @ kit._matrix((-0.012, 0, 0.040), (0, 4, 0)), 0.005, 0.044, 0.005, "EvaSteel")
    chip(torso, spot @ kit._matrix((0.005, 0, 0.034), (0, -3, 0)), 0.008, 0.032, 0.006, "EvaClogBlue")
    chip(torso, spot, 0.056, 0.052, 0.007, "EvaTunicEdge")
    chip(torso, on_quad(*side_quad(tr, 0, 1), 0.52, 0.62, spin=3.0), 0.092, 0.092, 0.012, "EvaTunicEdge")
    chip(torso, on_quad(*side_quad(tr, 0, 9), 0.50, 0.60, spin=-4.0), 0.084, 0.092, 0.006, "EvaTunicEdge")
    neck = Vector((0.0, -0.022, 1.512))
    prism(torso, (0, -0.002, 1.420), neck + Vector((0, -0.004, 0.030)), (0.049, 0.048), (0.046, 0.047), "EvaSkin")
    vee(torso, tr, [(6, 0.034), (5, 0.030), (5, 0.82)], "EvaSkin", lift=0.004)

    for name, sx, elbow, wrist in (("L", 1.0, (0.212, 0.018, 1.118), (0.118, -0.190, 1.196)), ("R", -1.0, (-0.216, 0.026, 1.122), (-0.100, -0.166, 1.156))):
        shoulder = Vector((sx * 0.140, 0.010, 1.376 - sx * 0.003))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.062, 0.064, "EvaTunic", cut=(0.150, "EvaSkin", 0.041, "EvaTunicEdge"))
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        # bare: full below the elbow, and thin where the hand begins
        turn = orient(along, (0, 0, 1)).to_3x3()
        rows_f = [(-0.022, 0.030, 0.028), (0.050, 0.043, 0.038), (0.150, 0.034, 0.030), ((wrist - elbow).length + 0.004, 0.0215, 0.0260)]
        loft(fore, [[elbow + along * z + turn @ Vector((x, y, 0)) for x, y in oval(6, a, b, 0.5)] for z, a, b in rows_f], "EvaSkin", ("EvaSkin", None))
        part = m.piece("Hand" + name, wrist)
        hand(m, part, name, wrist, (-sx * 0.50, -1.0, 0.62), (sx * 1.0, -0.42, 0.12), (0, -0.2, 1), "EvaSkin", wide=0.88, long=1.06, thick=0.90,
             curl=(24.0, 30.0) if name == "L" else (38.0, 34.0), knuckle="EvaSkinWashed", spread=1.05)

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.104, 0.012, 0.0, 3.0, -5.0)
    face = Face(head, skull, [
        (-0.112, (0.014, 0.068, (0.027, -0.050), (0.036, -0.004), (0.033, 0.030), 0.020, 0.042)),
        (-0.080, (0.024, 0.081, (0.044, -0.052), (0.057, 0.002), (0.051, 0.048), 0.028, 0.064)),
        (-0.024, (0.028, 0.084, (0.066, -0.054), (0.073, 0.008), (0.065, 0.062), 0.034, 0.082)),
        (0.012, (0.034, 0.082, (0.061, -0.058), (0.072, 0.010), (0.067, 0.066), 0.036, 0.088)),
        (0.062, (0.034, 0.076, (0.054, -0.052), (0.069, 0.010), (0.062, 0.064), 0.034, 0.086)),
        (0.100, (0.026, 0.044, (0.040, -0.032), (0.052, 0.010), (0.046, 0.048), 0.026, 0.062)),
    ], lambda band, s: "EvaSkinWashed" if band == 1 and s in (1, 9) else "EvaSkin")
    # a straight, high nose; thin dark brows, one of them already asking
    face.nose((0.001, 0.004, 0.022), (0.002, 0.031, -0.024), (0.012, 0.0, -0.031), (-0.011, 0.0, -0.031), "EvaSkin", "EvaSkinWashed")
    for sx, up in ((1, 0.0), (-1, 0.0045)):
        face.put(0.0155, 0.0095, sx * 0.0285, 0.0090, DARK)
        face.line(0.0190, 0.0032, sx * 0.0302, 0.0140, DARK, spin=sx * 9, out=0.0030)                  # lashes
        face.put(0.0290, 0.0042, sx * 0.0305, 0.0320 + up, "EvaHair", spin=sx * 3, out=0.0025)
        slab(head, kit._matrix((sx * 0.0745, 0.014, -0.006), (-8, 0, sx * 12)), [(-0.022, 0.004, 0.009, 0, 0), (0.020, 0.006, 0.013, 0, 0)], "EvaSkin", ("EvaSteel", None))
    face.put(0.0310, 0.0095, -0.001, -0.0565, "EvaLips", spin=3)
    face.line(0.0320, 0.0018, -0.001, -0.0560, DARK, spin=3)
    # the paper mask, pulled down and forgotten under her chin
    mask = [[Vector(p) for p in ((-0.058, -0.040, -0.098), (-0.026, -0.088, -0.112), (0.026, -0.088, -0.112), (0.058, -0.040, -0.098))],
            [Vector(p) for p in ((-0.066, -0.040, -0.076), (-0.036, -0.108, -0.086), (0.034, -0.112, -0.080), (0.066, -0.040, -0.076))],
            [Vector(p) for p in ((-0.052, -0.044, -0.128), (-0.024, -0.090, -0.142), (0.024, -0.092, -0.138), (0.052, -0.044, -0.128))]]
    loft(head, [mask[1], mask[0], mask[2]], "EvaMask", ("EvaMask", "EvaMask"))
    for sx in (-1, 1):
        prism(head, (sx * 0.062, -0.042, -0.084), (sx * 0.080, 0.012, -0.030), (0.0022, 0.0022), (0.0022, 0.0022), "EvaTrousers", n=3)
    # hair drawn back hard, a grey streak from one temple, wound into a knot on the crown
    cut = outline(0.030, 0.083, (0.060, -0.058), (0.077, 0.010), (0.071, 0.070), 0.040, 0.096)
    hair = cap_of_hair(head, cut, (0.066, 0.060, 0.034, 0.006, -0.050, -0.066, -0.066, -0.048, 0.010, 0.040),
                       [ring(cut, 0.082, grow=1.03, shift=(0, 0.006), tilt=0.06), ring(cut, 0.122, grow=0.70, shift=(0, 0.016), tilt=0.10)], "EvaHair", "EvaHair")
    for a, b in zip(hair[:-1], hair[1:]):
        w0, w1 = a[2].lerp(a[3], 0.34), b[2].lerp(b[3], 0.40)
        off = lambda p: p + (p - Vector((0, 0, 0.02))).normalized() * 0.0016  # noqa: E731
        head.poly([off(a[2]), off(w0), off(w1), off(b[2])], "EvaHairGrey")
    knot = kit._matrix((0.006, 0.078, 0.112), (-38, 4, 8))
    head.xform = skull @ knot
    loft(head, [ring(oval(7, 0.034, 0.032), -0.012), ring(oval(7, 0.054, 0.047), 0.010, roll=0.12), ring(oval(7, 0.049, 0.045), 0.034, roll=-0.1), ring(oval(7, 0.022, 0.020), 0.052)],
         lambda band, s: "EvaHairGrey" if s == 2 and band else "EvaHair", (None, "EvaHair"))
    prism(head, (-0.070, -0.030, 0.014), (0.072, 0.032, 0.030), (0.0040, 0.0040), (0.0030, 0.0030), "EvaClogWood", n=3, caps=("EvaClogWood", "EvaClogWood"))       # the pin
    head.xform = Matrix.Identity(4)
    eyes = at(skull, (0.0, -0.086, 0.010))
    m.finish(eyes, (0, -0.13, 1.26), 1.745, "eva.glb")


# ---------------------------------------------------------------------------
# Zeb. Micke's cousin: the same straw hair and the same neck, sixteen years old and folded up over
# a computer. The cap is Micke's from the club and rests on his ears.

def make_zeb():
    m = Person("Zeb")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.072, 0.118, (0.130, -0.075), (0.160, 0.000), (0.130, 0.090), 0.064, 0.112)
    loft(seat, [body_ring(0.4485, hips, dy=0.004), body_ring(0.585, hips, dy=0.026)], "ZebJeans")
    for sx, hip, knee, ankle, yaw, pitch in ((-1, (-0.082, -0.010, 0.530), (-0.138, -0.470, 0.552), (-0.170, -0.520, 0.092), -20.0, 0.0),
                                             (1, (0.082, -0.010, 0.530), (0.112, -0.468, 0.556), (0.096, -0.330, 0.150), 6.0, 27.0)):
        hip, knee, ankle = Vector(hip), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.072, 0.070), (0.062, 0.058), extend=(0.030, 0.014), blunt=(0.030, 0.72),
              mat=lambda band, s: "ZebJeansWorn" if band == 1 and s in (0, 1, 2) else "ZebJeans", caps=(None, "ZebJeansWorn"))
        d = (ankle - knee).normalized()
        # wide legs that swallow the shoe
        prism(seat, knee + Vector((0, 0.010, -0.006)), ankle + d * 0.022, (0.058, 0.058), (0.074, 0.080), "ZebJeans", phase=0.5, caps=("ZebJeans", DARK))
        tilt = kit._matrix((0, 0, 0), (pitch, 0, yaw))
        floor = 0.0 if pitch == 0.0 else 0.056
        shoe(seat, ankle.x, ankle.y, yaw,
             [(0.082, 0.0), (0.084, 0.028), (-0.060, 0.024), (-0.196, 0.030), (-0.206, 0.012), (-0.190, 0.0)],
             [(0.076, 0.024), (0.066, 0.098), (0.004, 0.112), (-0.040, 0.112), (-0.124, 0.064), (-0.188, 0.052), (-0.200, 0.026)],
             0.050, lambda band, s: "ZebShoeDark" if s in (2, 3) else "ZebShoe", "ZebShoe", floor + (0.026 if pitch else 0.0), pitch)
        # laces, untied, and longer on one side
        for x, y, z, rx, long in ((0.018, -0.078, 0.098, 28, 0.070), (-0.026, -0.090, 0.086, 24, 0.050)):
            seat.xform = Matrix.Translation((ankle.x, ankle.y, floor + (0.026 if pitch else 0.0))) @ tilt
            seat.xform = seat.xform @ kit._matrix((x, y, z + 0.005), (rx, 0, 22 if x > 0 else -30))
            seat.poly([(-0.003, -long / 2, 0), (0.003, -long / 2, 0), (0.003, long / 2, 0), (-0.003, long / 2, 0)], "ZebPrint")
            seat.xform = Matrix.Identity(4)

    pivot = Vector((0, 0.030, 0.540))
    torso = m.piece("Torso", pivot)
    rows = [
        (0.500, (0.074, 0.122, (0.134, -0.080), (0.166, 0.000), (0.134, 0.094), 0.066, 0.116), 0.018, 0.0),
        (0.545, (0.078, 0.128, (0.140, -0.084), (0.172, 0.000), (0.140, 0.098), 0.068, 0.122), 0.026, 0.0),
        (0.690, (0.074, 0.112, (0.128, -0.076), (0.152, 0.000), (0.126, 0.088), 0.066, 0.112), 0.044, 0.0),
        (0.820, (0.074, 0.112, (0.134, -0.072), (0.162, 0.002), (0.138, 0.092), 0.072, 0.116), 0.034, 0.02),
        (0.920, (0.062, 0.096, (0.134, -0.056), (0.172, 0.006), (0.144, 0.092), 0.076, 0.120), 0.004, 0.03),
        (0.985, (0.046, 0.070, (0.098, -0.044), (0.134, 0.010), (0.106, 0.076), 0.062, 0.102), -0.030, 0.03),
        (1.020, (0.040, 0.062, (0.062, -0.044), (0.074, 0.004), (0.062, 0.050), 0.036, 0.070), -0.056, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, s: "ZebHoodRib" if band == 0 else "ZebHood")
    # the hood, down: a thick roll round the neck that stands up behind it
    rim = [Vector(p) for p in ((-0.030, -0.128, 1.000), (0.030, -0.130, 1.000), (0.078, -0.100, 1.030), (0.096, -0.030, 1.052), (0.078, 0.036, 1.064), (0.034, 0.062, 1.062), (-0.034, 0.062, 1.060), (-0.078, 0.036, 1.060), (-0.094, -0.030, 1.046), (-0.076, -0.100, 1.026))]
    centre = Vector((0, -0.040, 0.99))
    low = [centre + (p - centre) * 1.14 - Vector((0, 0, 0.066)) for p in rim]
    inside = [centre + (p - centre) * 0.70 - Vector((0, 0, 0.016)) for p in rim]
    loft(torso, [low, rim, inside], lambda band, s: "ZebHoodRib" if band == 1 else "ZebHood", (None, "ZebHoodRib"))
    loft(torso, [[Vector(c) for c in ((-0.100, 0.060, 0.985), (0.104, 0.060, 0.985), (0.082, 0.128, 0.860), (0.006, 0.146, 0.826), (-0.078, 0.128, 0.862))],
                 [Vector(c) for c in ((-0.088, 0.074, 1.028), (0.090, 0.074, 1.030), (0.074, 0.158, 0.930), (0.004, 0.178, 0.884), (-0.070, 0.158, 0.934))]], "ZebHood", (None, "ZebHood"))
    # drawstrings: one has been chewed short
    for x, long in ((0.030, 0.105), (-0.028, 0.050)):
        prism(torso, (x, -0.128, 0.985), (x * 1.3, -0.128 + 0.12 * long, 0.985 - long), (0.0036, 0.0036), (0.0036, 0.0036), "ZebPrint", n=3)
    # what is left of the print
    spot = on_quad(*side_quad(tr, 2, 0), 0.50, 0.64, spin=1.5)
    for x, z, w, h in ((0.012, 0.020, 0.046, 0.012), (0.021, 0.003, 0.028, 0.009), (0.005, -0.012, 0.060, 0.009)):
        chip(torso, spot @ Matrix.Translation((x, 0, z)), w, h, 0.0015, "ZebPrint")
    neck = Vector((0.004, -0.098, 1.088))
    prism(torso, (0.002, -0.046, 0.995), neck + Vector((0, -0.010, 0.026)), (0.044, 0.044), (0.042, 0.043), "ZebSkin")

    # the laptop on his thighs, screen toward him
    base = Matrix.Translation((-0.012, -0.345, 0.6205)) @ kit._matrix((0, 0, 0), (1.0, 0.0, 4.0))
    lap = m.piece("Laptop", tuple(base.translation))
    lap.xform = base
    lap.box((0.318, 0.228, 0.022), (0, 0, 0), "ZebLaptop", bevel=0.0025)
    lap.box((0.272, 0.096, 0.003), (0, -0.046, 0.0112), "ZebLaptopDark", bevel=0.0)
    for k in range(4):      # rows of keys, as four bars
        lap.box((0.262 - 0.006 * (k % 2), 0.0165, 0.003), (0.002 * k - 0.003, -0.082 + k * 0.0215, 0.0136), "ZebShoeDark", bevel=0.0)
    lap.box((0.072, 0.044, 0.0012), (-0.012, 0.062, 0.0114), "ZebPrint", bevel=0.0)
    lid = base @ kit._matrix((0, -0.108, 0.010), (22.0, 0, 0))
    lap.xform = lid
    lap.box((0.318, 0.014, 0.226), (0, 0, 0.116), "ZebLaptop", bevel=0.0025)
    lap.box((0.300, 0.002, 0.206), (0, 0.0072, 0.118), "ZebLaptopDark", bevel=0.0)
    # outside: a sticker from the club, a pale square where another one was, tape on the corner he dropped it on
    lap.box((0.070, 0.0015, 0.046), (0.070, -0.0072, 0.140), "ZebCap", rot=(0, 7, 0), bevel=0.0)
    lap.box((0.050, 0.0020, 0.012), (0.070, -0.0074, 0.142), "ZebCapFront", rot=(0, 7, 0), bevel=0.0)
    lap.box((0.040, 0.0015, 0.040), (-0.052, -0.0071, 0.092), "ZebPrint", rot=(0, -4, 0), bevel=0.0)
    lap.box((0.044, 0.0170, 0.026), (-0.144, 0, 0.220), "ZebLaptopDark", rot=(0, -38, 0), bevel=0.0)
    lap.xform = Matrix.Identity(4)
    screen = m.piece("LaptopScreen", tuple(base.translation))
    screen.xform = lid
    turned = [(0.142, -0.090), (-0.142, -0.090), (-0.142, 0.094), (0.142, 0.094)]
    screen.poly([(x, 0.0090, z + 0.118) for x, z in turned], "ZebScreenDark")
    for x0, x1, z0, z1 in ((0.136, 0.020, 0.012, 0.086), (0.136, 0.060, -0.082, 0.004), (0.010, -0.136, -0.060, 0.086)):
        screen.poly([(x, 0.0096, z + 0.118) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))], "ZebScreen")
    screen.xform = Matrix.Identity(4)
    m.marker("ScreenLight", tuple(lid @ Vector((0, 0.06, 0.12))))

    for name, sx, elbow, wrist in (("L", 1.0, (0.262, -0.020, 0.742), (0.108, -0.216, 0.681)), ("R", -1.0, (-0.258, -0.036, 0.728), (-0.112, -0.234, 0.679))):
        shoulder = Vector((sx * 0.158, 0.004, 0.922 + sx * 0.005))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.060, 0.053, "ZebHood")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        # sleeves that were too long when he got it, pulled down over half the hand
        prism(fore, elbow, wrist - along * 0.024, (0.053, 0.053), (0.050, 0.046), "ZebHood", side=(0, 0, 1), extend=(0.020, 0.0), caps=("ZebHood", None))
        part = m.piece("Hand" + name, wrist)
        fingers = (-sx * 0.16, -1.0, -0.16)
        f = hand(m, part, name, wrist, fingers, (0, -0.10, 1), (-sx, 0, 0), "ZebSkin", wide=0.90, long=1.10, thick=0.92, curl=(16.0 if sx > 0 else 26.0, 34.0), knuckle="ZebSkinRed", spread=1.15)
        slab(part, f, [(-0.046, 0.040, 0.034, 0, 0), (0.020, 0.044, 0.031, 0.002, -0.001), (0.036, 0.043, 0.027, 0.002, -0.001)], "ZebHoodRib", caps=("ZebHoodRib", "ZebHoodInside"))

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.098, 0.040, 25.0, 3.0, -4.0)
    face = Face(head, skull, [
        (-0.122, (0.016, 0.072, (0.030, -0.052), (0.040, -0.006), (0.034, 0.028), 0.020, 0.040)),
        (-0.086, (0.024, 0.086, (0.047, -0.054), (0.059, 0.002), (0.052, 0.046), 0.030, 0.062)),
        (-0.030, (0.026, 0.085, (0.060, -0.054), (0.070, 0.008), (0.063, 0.062), 0.034, 0.082)),
        (0.010, (0.032, 0.085, (0.063, -0.056), (0.075, 0.010), (0.068, 0.068), 0.036, 0.090)),
        (0.070, (0.034, 0.080, (0.056, -0.052), (0.072, 0.010), (0.064, 0.066), 0.036, 0.088)),
    ], "ZebSkin")
    face.nose((0.000, 0.002, 0.020), (0.003, 0.036, -0.028), (0.015, 0.0, -0.036), (-0.014, 0.0, -0.036), "ZebSkin", "ZebSkinRed")
    for sx in (-1, 1):
        face.put(0.0150, 0.0070, sx * 0.0270, 0.0050, DARK)
        face.put(0.0230, 0.0050, sx * 0.0275, 0.0105, "ZebSkin", spin=sx * -6, out=0.0045)
        face.put(0.0280, 0.0055, sx * 0.0290, 0.0250, "ZebHair", spin=sx * 4)
    face.put(0.0240, 0.0060, 0.003, -0.0660, "ZebSkinRed", spin=-5)
    face.line(0.0230, 0.0018, 0.003, -0.0655, DARK, spin=-5)
    face.put(0.0060, 0.0060, 0.019, -0.0860, "ZebSkinRed", spin=45)
    # ears bent out under the edge of the cap
    head.box((0.012, 0.034, 0.054), (0.0830, 0.014, -0.014), "ZebSkinRed", rot=(-8, 26, 26), bevel=0.0)
    head.box((0.012, 0.034, 0.052), (-0.0820, 0.014, -0.016), "ZebSkinRed", rot=(-8, -22, -20), bevel=0.0)
    # hair: hangs out below the cap, over the roots of the ears and down the neck, and has not been cut since June
    cut = outline(0.034, 0.088, (0.066, -0.056), (0.0780, 0.012), (0.074, 0.070), 0.040, 0.098)
    cap_of_hair(head, cut, (0.034, 0.024, -0.016, -0.026, -0.090, -0.106, -0.096, -0.094, -0.020, -0.002), [ring(cut, 0.034, grow=0.95)], "ZebHair", None)
    for a, b, c in (((0.080, 0.050, -0.070), (0.044, 0.094, -0.086), (0.082, 0.098, -0.122)), ((0.034, 0.096, -0.086), (-0.012, 0.096, -0.082), (0.008, 0.124, -0.130)),
                    ((-0.020, 0.096, -0.076), (-0.062, 0.080, -0.074), (-0.054, 0.122, -0.114)), ((-0.056, 0.084, -0.076), (-0.080, 0.036, -0.054), (-0.098, 0.070, -0.106))):
        a, b, c = Vector(a), Vector(b), Vector(c)
        d = (a + b) / 2 * 0.80 + Vector((0, 0, -0.018))
        e = (a + b) / 2 * 1.10 + Vector((0, 0, 0.030))
        solid(head, [([a, b, d], "ZebHair"), ([b, c, d], "ZebHair"), ([c, a, d], "ZebHair"), ([a, e, c], "ZebHair"), ([e, b, c], "ZebHair")])
    # the cap: a grown man's size
    cap = skull @ kit._matrix((0.0, 0.004, 0.030), (-3.0, 3.0, 9.0))
    head.xform = cap
    dome = [ring(oval(8, 0.1000, 0.1090), -0.004), ring(oval(8, 0.0985, 0.1080), 0.046), ring(oval(8, 0.0760, 0.0850), 0.092, shift=(0, 0.004)), ring(oval(8, 0.0220, 0.0250), 0.108, shift=(0, 0.008))]
    for k, drop in ((0, 0.022), (1, 0.030), (2, 0.022), (3, 0.010), (7, 0.010)):
        dome[0][k].z -= drop                  # pulled down behind
    loft(head, dome, lambda band, s: "ZebCapFront" if s == 5 and band < 2 else "ZebCap", caps=(DARK, "ZebCap"))
    # what is left of the name of whoever paid for the caps
    a, b, c, d = side_quad(dome, 0, 5)
    spot = cap @ on_quad(a, b, c, d, 0.50, 0.62)
    head.xform = Matrix.Identity(4)
    for x, z, w, h in ((0.000, 0.008, 0.054, 0.013), (-0.012, -0.010, 0.030, 0.007)):
        chip(head, spot @ Matrix.Translation((x, 0, z)), w, h, 0.0015, "ZebCapPrint")
    head.xform = cap
    brim = [[Vector((x, y, z)) for x, y, z in ((-0.078, -0.064, 0.002), (-0.040, -0.104, 0.007), (0.040, -0.104, 0.007), (0.078, -0.064, 0.002), (0.066, -0.142, -0.010), (0.034, -0.172, -0.010), (-0.034, -0.172, -0.010), (-0.066, -0.142, -0.010))]]
    order = (0, 1, 2, 3, 4, 5, 6, 7)
    brim.append([brim[0][i] + Vector((0, 0, -0.006)) for i in order])
    loft(head, brim, lambda band, s: "ZebCap", caps=("ZebCap", "ZebHoodRib"))
    head.xform = Matrix.Identity(4)
    eyes = at(skull, (0.0, -0.088, 0.006))
    m.finish(eyes, (0, -0.12, 0.86), 1.330, "zeb.glb")


# ---------------------------------------------------------------------------
# Gittan. Tall and square, a teacher before she had the shop, and stands as if the class were not
# quiet yet. She knitted the cardigan herself and ran out of brown buttons.

def make_gittan():
    m = Person("Gittan")
    legs = m.piece("Legs", (0, 0, 0))
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.098, -0.006, 9.0), ("R", -1.0, -0.092, 0.012, -12.0)):
        ankle = Vector((fx, fy + 0.012, 0.080))
        prism(legs, (sx * 0.084, 0.008, 0.400), ankle + Vector((0, 0, -0.020)), (0.054, 0.060), (0.032, 0.038), "GittanTights", phase=0.5)
        foot = m.piece("Shoe" + name, (fx, fy, 0))
        shoe(foot, fx, fy, yaw,
             [(0.070, 0.0), (0.070, 0.030), (0.010, 0.026), (-0.080, 0.014), (-0.186, 0.014), (-0.190, 0.0)],
             [(0.066, 0.026), (0.058, 0.082), (0.016, 0.086), (-0.044, 0.084), (-0.110, 0.056), (-0.172, 0.046), (-0.186, 0.012)],
             0.041, lambda band, s: "GittanTights" if s == 2 else "GittanShoe", DARK, 0.0)
        foot.xform = kit._matrix((fx, fy, 0), (0, 0, yaw)) @ kit._matrix((0, -0.076, 0.0715), (23, 0, 0))
        foot.poly([(-0.020, -0.012, 0.004), (0.020, -0.012, 0.004), (0.020, 0.014, 0.004), (-0.020, 0.014, 0.004)], "GittanButton")
    skirt = [
        (0.335, (0.090, 0.176, (0.166, -0.120), (0.208, 0.004), (0.166, 0.128), 0.084, 0.172), 0.004, 0.012),
        # narrower than the cardigan from the hem of it up, because the cardigan turns and this does not
        (0.750, (0.076, 0.136, (0.136, -0.090), (0.172, 0.004), (0.136, 0.100), 0.072, 0.138), 0.000, 0.0),
        (0.940, (0.056, 0.092, (0.096, -0.062), (0.118, 0.002), (0.096, 0.070), 0.050, 0.092), 0.000, 0.0),
    ]
    sr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in skirt]
    loft(legs, sr, "GittanSkirt", caps=(DARK, None))
    # the fold in front, stitched half the way down
    a, b, c, d = side_quad(sr, 0, 0)
    o, e = Vector((0, -0.012, 0)), Vector((0, -0.002, 0))
    solid(legs, [([a.lerp(b, 0.28) + e, a.lerp(b, 0.46) + o, d.lerp(c, 0.46) + e, d.lerp(c, 0.36) + e], "GittanSkirt"),
                 ([a.lerp(b, 0.46) + o, a.lerp(b, 0.51) + e, d.lerp(c, 0.46) + e], "GittanWoolInside")])

    waist = Vector((0, 0, 0.960))
    torso = m.piece("Torso", waist)
    rows = [
        (0.770, (0.082, 0.146, (0.152, -0.100), (0.194, 0.004), (0.152, 0.114), 0.078, 0.150), 0.002, 0.030),
        (0.812, (0.082, 0.150, (0.154, -0.102), (0.196, 0.004), (0.154, 0.116), 0.078, 0.154), 0.002, 0.026),
        (1.000, (0.075, 0.124, (0.136, -0.085), (0.169, 0.004), (0.137, 0.098), 0.073, 0.129), 0.000, 0.010),
        (1.190, (0.078, 0.134, (0.140, -0.088), (0.168, 0.004), (0.142, 0.096), 0.076, 0.126), 0.000, 0.0),
        (1.280, (0.078, 0.140, (0.144, -0.086), (0.178, 0.006), (0.150, 0.098), 0.080, 0.128), 0.002, 0.0),
        (1.345, (0.066, 0.116, (0.142, -0.070), (0.184, 0.008), (0.152, 0.092), 0.080, 0.124), 0.004, 0.016),
        (1.418, (0.048, 0.080, (0.112, -0.052), (0.156, 0.010), (0.124, 0.076), 0.066, 0.104), 0.006, 0.016),
        (1.452, (0.040, 0.066, (0.066, -0.046), (0.082, 0.008), (0.070, 0.056), 0.042, 0.080), 0.004, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]

    def cardigan(band, side):
        if band == 0 or band == 6:
            return "GittanWoolDark"
        if band == 5:
            return "GittanWoolGreen"
        return "GittanWool"

    loft(torso, tr, cardigan, caps=("GittanWoolDark", None))
    # the pattern of the yoke: teeth of the dark wool down into the pale, no two quite as long
    for side, count in ((0, 3), (1, 2), (2, 3), (3, 2), (4, 2), (5, 4), (6, 2), (7, 2), (8, 3), (9, 2)):
        a, b, c, d = side_quad(tr, 4, side)
        n = (b - a).cross(d - a).normalized() * 0.0022
        for k in range(count):
            u0, u1 = (k + 0.14) / count, (k + 0.86) / count
            low = 0.42 - 0.16 * ((k + side) % 2)
            torso.poly([d.lerp(c, u0) + n, a.lerp(b, (u0 + u1) / 2).lerp(d.lerp(c, (u0 + u1) / 2), low) + n, d.lerp(c, u1) + n], "GittanWoolGreen")
    # the band the buttons sit on, and the neck of the blouse in it
    for band in range(0, 6):
        a, b, c, d = side_quad(tr, band, 0)
        o = Vector((0, -0.0045, 0))
        wide = 0.017
        u0, u1 = 0.5 - wide / (b - a).length, 0.5 + wide / (b - a).length
        v0, v1 = 0.5 - wide / (c - d).length, 0.5 + wide / (c - d).length
        torso.poly([a.lerp(b, u0) + o, a.lerp(b, u1) + o, d.lerp(c, v1) + o, d.lerp(c, v0) + o], "GittanWoolDark")
    for band, v, mat, dx in ((5, 0.46, "GittanButton", 0.0), (4, 0.20, "GittanButtonOrange", 0.03), (2, 0.18, "GittanButton", 0.0), (1, 0.62, "GittanButton", -0.02), (1, 0.12, "GittanButton", 0.0)):
        spot = on_quad(*side_quad(tr, band, 0), 0.5 + dx, v, spin=40.0 * dx)
        if mat == "GittanButton":
            torso.poly([spot @ Vector((x, -0.0070, z)) for x, z in oval(6, 0.0110, 0.0110)], mat)
            continue
        size = 0.0150
        loft(torso, [[spot @ Vector((x, 0.0, z)) for x, z in oval(6, size, size)], [spot @ Vector((x * 0.9, -0.0100, z * 0.9)) for x, z in oval(6, size, size)]], mat, (None, mat))
    # the blouse: a stand round the neck and two points over the wool
    loft(torso, [ring(outline(0.034, 0.062, (0.054, -0.044), (0.066, 0.006), (0.058, 0.050), 0.036, 0.074), 1.436, shift=(0, 0.002)),
                 ring(outline(0.032, 0.058, (0.050, -0.040), (0.058, 0.006), (0.052, 0.046), 0.034, 0.064), 1.476, shift=(0, -0.004), tilt=0.14)], "GittanBlouse")
    flap(torso, [(0.002, -0.070, 1.464), (0.050, -0.054, 1.474), (0.066, -0.062, 1.442), (0.032, -0.098, 1.408)], 0.006, "GittanBlouse")
    flap(torso, [(-0.004, -0.070, 1.464), (-0.050, -0.054, 1.474), (-0.070, -0.060, 1.444), (-0.040, -0.096, 1.400)], 0.006, "GittanBlouse")
    neck = Vector((0.0, -0.016, 1.540))
    prism(torso, (0, 0.000, 1.430), neck + Vector((0, -0.004, 0.030)), (0.048, 0.048), (0.045, 0.047), "GittanSkin")
    # The plait: from behind her neck, over the left shoulder and down. It is not stiff, so it is made as links, each a
    # piece of its own with its origin where it begins; gittan_view.gd hangs them after one another. A link is a
    # strand from the left and one from the right, folded in over the middle, the right one half a step behind.
    path = [Vector(p) for p in ((0.018, 0.078, 1.552), (0.060, 0.074, 1.506), (0.098, 0.044, 1.464), (0.120, -0.006, 1.436), (0.125, -0.058, 1.408), (0.120, -0.102, 1.370),
                                (0.114, -0.130, 1.326), (0.110, -0.147, 1.281), (0.107, -0.157, 1.236), (0.105, -0.163, 1.192))]
    for i, (a, b) in enumerate(zip(path[:-1], path[1:])):
        link = m.piece("Plait%d" % (i + 1), a)
        d = (b - a).normalized()
        # flat against her: out is away from the neck and the chest
        out = Vector((a.x * 0.6, a.y + 0.02, 0.10 if i < 5 else 0.0))
        out = (out - d * out.dot(d)).normalized()
        across = d.cross(out).normalized()
        wide = 0.0300 - 0.0013 * i
        for sx, late in ((1.0, 0.0), (-1.0, 0.5)):
            top = a + across * sx * wide * 0.50 + d * 0.045 * (late - 0.30)
            tip = a - across * sx * wide * 0.16 + d * 0.045 * (late + 0.95) + out * 0.002
            prism(link, top, tip, (wide * 0.78, wide * 0.68), (wide * 0.60, wide * 0.50), "GittanHair" if sx > 0 else "GittanHairLow", n=5, side=out, extend=(0.010, 0.004), caps=("GittanHair", "GittanHair"), blunt=(0.008, 0.55))
        if i == len(path) - 2:
            end = b + d * 0.010
            prism(link, end - d * 0.006, end + d * 0.014, (0.0165, 0.0145), (0.0160, 0.0140), "GittanWoolGreen", n=6, caps=("GittanWoolGreen", "GittanWoolGreen"))
            prism(link, end + d * 0.012, end + d * 0.056 + Vector((0.004, 0.004, 0)), (0.0130, 0.0105), (0.0215, 0.0125), "GittanHair", n=5, caps=(None, "GittanHair"))
    m.marker("PlaitEnd", tuple(path[-1]))

    # arms: folded, each hand round the other elbow
    for name, sx, elbow, wrist, fingers, back, thumb, curl in (
            ("L", 1.0, (0.214, -0.084, 1.138), (-0.022, -0.164, 1.096), (-1.0, 0.26, 0.05), (0.0, -0.74, -0.66), (0, -1, 0.6), (24.0, 40.0)),
            ("R", -1.0, (-0.214, -0.088, 1.146), (0.020, -0.208, 1.168), (1.0, 0.40, -0.06), (0.10, -0.74, 0.66), (0, -0.6, 1), (28.0, 44.0))):
        shoulder = Vector((sx * 0.168, 0.008, 1.374 + sx * 0.004))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.066, 0.056, "GittanWool")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow, wrist - along * 0.062, (0.054, 0.052), (0.045, 0.042), "GittanWool", side=(0, 0, 1), extend=(0.020, 0.0), caps=("GittanWool", "GittanWoolDark"))
        prism(fore, wrist - along * 0.072, wrist - along * 0.010, (0.038, 0.035), (0.0295, 0.0245), "GittanWoolDark", side=(0, 0, 1), caps=(None, "GittanWoolInside"))
        hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "GittanSkin", wide=0.96, long=1.06, thick=1.0, curl=curl, knuckle="GittanSkinCheek", spread=0.85)

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.108, 0.012, -4.0, -2.0, 5.0)
    face = Face(head, skull, [
        (-0.124, (0.017, 0.066, (0.034, -0.046), (0.043, -0.002), (0.042, 0.034), 0.024, 0.046)),
        (-0.092, (0.027, 0.081, (0.050, -0.050), (0.062, 0.004), (0.058, 0.050), 0.032, 0.066)),
        (-0.034, (0.028, 0.084, (0.066, -0.052), (0.076, 0.008), (0.068, 0.062), 0.034, 0.082)),
        (0.004, (0.034, 0.088, (0.073, -0.058), (0.081, 0.010), (0.072, 0.068), 0.036, 0.090)),
        (0.052, (0.036, 0.084, (0.060, -0.056), (0.075, 0.010), (0.068, 0.068), 0.036, 0.092)),
        (0.098, (0.030, 0.056, (0.046, -0.038), (0.058, 0.010), (0.052, 0.054), 0.030, 0.070)),
    ], lambda band, s: "GittanSkinCheek" if band == 1 and s in (1, 9) else "GittanSkin")
    face.nose((0.000, 0.004, 0.018), (-0.002, 0.034, -0.030), (0.012, 0.0, -0.037), (-0.013, 0.0, -0.037), "GittanSkin", "GittanSkinCheek")
    for sx, up in ((1, 0.0), (-1, 0.002)):
        face.put(0.0155, 0.0088, sx * 0.0290, 0.0058, DARK)
        face.put(0.0210, 0.0050, sx * 0.0290, 0.0122 + up * 0.5, "GittanSkin", spin=sx * -6, out=0.0038)
        face.put(0.0280, 0.0038, sx * 0.0300, 0.0295 + up, "GittanHairDark", spin=sx * 5, out=0.0025)
        face.line(0.0030, 0.0170, sx * 0.0215, -0.0540, "GittanSkinCheek", spin=sx * 18, out=0.0012)
    face.put(0.0330, 0.0070, 0.000, -0.0690, "GittanLips", spin=1.5)
    face.line(0.0360, 0.0019, 0.000, -0.0680, DARK, spin=1.5)
    # hair: parted in the middle, combed down in two wings over the tops of the ears, and back
    shape = [(-0.010, -0.092), (0.010, -0.092), (0.056, -0.074), (0.0900, 0.000), (0.082, 0.070), (0.042, 0.102), (-0.042, 0.102), (-0.082, 0.070), (-0.0900, 0.000), (-0.056, -0.074)]
    wide = [ring(shape, 0.0, grow=1.07, shift=(0, 0.002)), ring(shape, 0.104, grow=0.84, shift=(0, 0.008)), ring(shape, 0.126, grow=0.38, shift=(0, 0.016))]
    for i, z in enumerate((0.086, 0.086, 0.050, 0.012, -0.010, -0.030, -0.030, -0.010, 0.012, 0.050)):
        wide[0][i].z = z
    for k in (0, 1):           # the parting is a furrow
        wide[1][k].z -= 0.003
        wide[1][k].y += 0.012
    cap_of_hair(head, shape, (0.070, 0.070, 0.016, -0.046, -0.080, -0.092, -0.092, -0.080, -0.042, 0.020), wide, "GittanHair", "GittanHair")
    # where the plait begins
    slab(head, kit._matrix((0.016, 0.090, -0.050), (180, 0, 0)), [(-0.040, 0.044, 0.018, 0, 0.004), (0.020, 0.040, 0.024, -0.004, 0.0), (0.062, 0.030, 0.018, -0.012, 0.010)], "GittanHair", (None, "GittanHair"))
    head.xform = Matrix.Identity(4)
    eyes = at(skull, (0.0, -0.090, 0.008))
    m.finish(eyes, (0, -0.14, 1.24), 1.770, "gittan.glb")


write_materials()
for made in (make_birgitta, make_eva, make_zeb, make_gittan):  # ONLY=gittan before the command: only her
    if made.__name__.removeprefix("make_") in (os.environ.get("ONLY") or "birgitta,eva,zeb,gittan").split(","):
        made()
