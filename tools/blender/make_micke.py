"""Micke, the welder who rents the first machine, standing in the garage. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_micke.py

micke.glb    Root object: Micke (no mesh of its own). Front faces -Y. The origin is on the
             floor between his feet. Also writes his cloth and skin materials to
             game/friend/materials/, from the one table below.

The style is the one fixed in docs/ART_DIRECTION.md under "Characters", and the shapes are
written out by hand the same way as in make_friend.py: few flat facets, no smoothing, no
textures. He is Jocke's opposite: narrow, very tall, with sharp elbows and knees, clothes
that end too early at the wrists and ankles, and a neck that puts his head in front of him.

There is no skeleton. These objects turn round their own origins, and
game/friend/visitor_view.gd puts them together again:
  BootL, BootR            stand still. Origin at the heel, on the floor (he taps one toe).
  LegL, LegR              thigh, shin and sock. Origin at the ankle, so both legs can lean
                          sideways together and carry the hips.
  Torso                   hips, jacket, neck, stopwatch. Origin at the waist.
  Head                    origin at the base of the skull.
  UpperArmL, UpperArmR    origin at the shoulder.
  ForearmL, ForearmR      forearm, and on the left the hand too. Origin at the elbow.
  HandR                   the hand on the stopwatch, origin at the wrist.
Markers: Eyes (between the eyes), Speech (above the hair).

His left is +X, because he faces -Y.
"""
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# name: (colour, roughness, extra parameters for surface.gdshader)
CLOTH = {"dust": 0.0, "speckle": 0.28, "rough_var": 0.1, "grain_depth": 0.00015, "grain_scale": 1200.0}
WOOL = {"dust": 0.0, "speckle": 0.32, "grain_depth": 0.00025, "grain_scale": 700.0}
SUEDE = {"dust": 0.0, "speckle": 0.20, "rough_var": 0.25, "grain_depth": 0.00018, "grain_scale": 600.0}
SKIN = {"dust": 0.0, "rough_var": 0.2}
LEATHER = {"dust": 0.15, "rough_var": 0.3}
PLAIN = {"dust": 0.0}
MICKE = {
    "MickeSkin": ("#CFA189", 0.62, SKIN),
    "MickeSkinCold": ("#B9705E", 0.62, SKIN),        # ears, nose, knuckles: eleven below outside
    "MickeSkinMark": ("#BF8A76", 0.62, SKIN),        # where the helmet's band presses
    "MickeHair": ("#A08655", 0.9, WOOL),
    "MickeSuede": ("#8E6F4B", 0.92, SUEDE),
    "MickeSuedeDark": ("#5E4832", 0.9, SUEDE),
    "MickeBurn": ("#33291F", 0.95, SUEDE),
    "MickeWool": ("#A39B89", 0.95, WOOL),
    "MickeTrousers": ("#414C5B", 0.88, CLOTH),
    "MickeTrousersWorn": ("#596473", 0.92, CLOTH),
    "MickeBoot": ("#2B2622", 0.7, LEATHER),
    "MickeSole": ("#15130F", 0.9, PLAIN),
    "MickeToeSteel": ("#8C8D8A", 0.42, {"dust": 0.2, "rough_var": 0.3, "metallic": 0.8}),
    "MickeCord": ("#83382D", 0.85, PLAIN),
    "MickeWatch": ("#26272A", 0.45, PLAIN),
    "MickeWatchFace": ("#D6D1BF", 0.35, PLAIN),
    "MickeEye": ("#1E1A17", 0.35, PLAIN),
}
for _name, (_colour, _rough, _extra) in MICKE.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)

OUT = kit.out_dir(sys.argv)
MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "friend", "materials"))


def write_materials():
    """The same .tres files tools/godot/make_materials.py writes for everything else."""
    os.makedirs(MATERIAL_OUT, exist_ok=True)
    for name, (colour, rough, extra) in MICKE.items():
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
# Building blocks, the same as in make_friend.py. kit builds every object at the model
# origin, so a turning part's mesh is shifted back by its pivot.

_kit_build = kit.Part.build


def _build_flat_with_pivot(self, parent):
    pivot = getattr(self, "pivot", None)
    if pivot is not None:
        bmesh.ops.translate(self.bm, vec=-Vector(pivot), verts=self.bm.verts)
    for face in self.bm.faces:
        face.smooth = False
    obj = _kit_build(self, parent)
    if pivot is not None:
        obj.location = Vector(pivot)
    return obj


kit.Part.build = _build_flat_with_pivot


# ---------------------------------------------------------------------------
# Faceted shapes

def orient(direction, side):
    """A rotation whose Z is `direction` and whose X is as close to `side` as it can be."""
    z = Vector(direction).normalized()
    x = Vector(side) - z * Vector(side).dot(z)
    if x.length < 1e-6:
        x = z.orthogonal()
    x.normalize()
    y = z.cross(x)
    return Matrix((x, y, z)).transposed().to_4x4()


def at(matrix, point):
    return matrix @ Vector(point)


def solid(part, polys):
    """A closed shape from a list of (corners, material). Faces are turned outward, cut
    into triangles here (so the game gets the same diagonals as the preview) and left flat."""
    tmp = bmesh.new()
    cache = {}
    names = []
    for corners, mat in polys:
        verts = []
        for p in corners:
            p = Vector(p)
            key = (round(p.x, 6), round(p.y, 6), round(p.z, 6))
            if key not in cache:
                cache[key] = tmp.verts.new(p)
            if cache[key] not in verts:
                verts.append(cache[key])
        if len(verts) < 3:
            continue
        try:
            face = tmp.faces.new(verts)
        except ValueError:
            continue
        if mat not in names:
            names.append(mat)
        face.material_index = names.index(mat)
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    bmesh.ops.triangulate(tmp, faces=tmp.faces[:])
    for i, name in enumerate(names):
        sub = bmesh.new()
        sub.loops.layers.uv.new("UVMap")
        for face in tmp.faces:
            if face.material_index == i:
                sub.faces.new([sub.verts.new(v.co) for v in face.verts])
        part._merge(sub, name, (0, 0, 0), (0, 0, 0))
    tmp.free()


def loft(part, rings, mat, caps=None):
    """Skin a row of outlines (each the same number of corners, in the same order) and close
    both ends. `mat` is a name, or a function of (band, side) for patches of other colours."""
    pick = mat if callable(mat) else (lambda band, side: mat)
    n = len(rings[0])
    polys = []
    for i, (a, b) in enumerate(zip(rings[:-1], rings[1:])):
        for j in range(n):
            k = (j + 1) % n
            polys.append(([a[j], a[k], b[k], b[j]], pick(i, j)))
    first, last = caps or (pick(0, 0), pick(len(rings) - 2, 0))
    polys.append((list(reversed(rings[0])), first))
    polys.append((list(rings[-1]), last))
    solid(part, polys)


def outline(fx, f, c1, side, c3, bx, b, off=0.0):
    """Ten corners round a body or a head, seen from above. The front is a flat panel 2 fx
    wide at depth f, then a front corner, the side, a back corner and a flat back 2 bx wide
    at depth b. Side 0 is the front panel, 1 to 4 his left, 5 the back, 6 to 9 his right.
    `off` moves the front panel toward his left, for a jacket that hangs open unevenly."""
    return [(off - fx, -f), (off + fx, -f), c1, side, c3, (bx, b), (-bx, b),
            (-c3[0], c3[1]), (-side[0], side[1]), (-c1[0], c1[1])]


def oval(n, rx, ry, phase=0.5):
    return [(rx * math.cos(2 * math.pi * (k + phase) / n), ry * math.sin(2 * math.pi * (k + phase) / n))
            for k in range(n)]


def ring(shape, z, shift=(0.0, 0.0), tilt=0.0, roll=0.0, grow=1.0):
    """Stand a flat outline at height z. `tilt` lifts the back, `roll` lifts his left."""
    return [Vector((x * grow + shift[0], y * grow + shift[1], z + tilt * y + roll * x)) for x, y in shape]


def prism(part, a, b, ra, rb, mat, n=6, side=(1, 0, 0), phase=0.0, extend=(0.0, 0.0), caps=None, blunt=None):
    """A stiff limb: n flat sides from a to b. ra and rb are (across, deep) half sizes.
    `blunt` is (length, shrink): the far end is cut back to a smaller face, for a knee."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    turn = orient(d, side).to_3x3()
    rings = []
    for centre, r in ((a - d * extend[0], ra), (b + d * extend[1], rb)):
        rings.append([centre + turn @ Vector((x, y, 0.0)) for x, y in oval(n, r[0], r[1], phase)])
    if blunt is not None:
        centre = b + d * (extend[1] + blunt[0])
        rings.append([centre + turn @ Vector((x, y, 0.0)) for x, y in oval(n, rb[0] * blunt[1], rb[1] * blunt[1], phase)])
    loft(part, rings, mat, caps)


def slab(part, frame, rings, mat, caps=None):
    """A tapering block. Each ring is (along, half width, half height, across, up) in `frame`,
    whose X is across, Y is up and Z is along."""
    out = []
    for along, hw, hh, dx, dy in rings:
        out.append([frame @ Vector((dx + sx * hw, dy + sy * hh, along))
                    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    loft(part, out, mat, caps)


def on_quad(p00, p10, p11, p01, u, v, spin=0.0, lift=0.0):
    """A frame lying on a four-cornered face, for kit boxes: X runs along the bottom edge,
    Z up the face and Y into it. u and v are 0..1 across and up the face."""
    p00, p10, p11, p01 = Vector(p00), Vector(p10), Vector(p11), Vector(p01)
    pos = (p00.lerp(p10, u)).lerp(p01.lerp(p11, u), v)
    x = (p10 - p00).lerp(p11 - p01, v).normalized()
    up = (p01 - p00).lerp(p11 - p10, u)
    inward = up.cross(x).normalized()          # box -Y faces out of the face
    z = x.cross(inward).normalized()
    frame = Matrix((x, inward, z)).transposed().to_4x4()
    return Matrix.Translation(pos - inward * lift) @ frame @ Matrix.Rotation(math.radians(spin), 4, "Y")


# ---------------------------------------------------------------------------

def make_micke():
    m = kit.Model("Micke")

    def part(name, pivot):
        p = m.part(name, weighted=False)
        p.pivot = tuple(pivot)
        return p

    # --- Legs. He stands on his right leg (-X), knee locked. The left one is out in front,
    # bent and turned out: the foot he taps. The trousers were bought by the waist, so they
    # stop above the ankle and the thick socks do the rest.
    ankle_r, ankle_l = Vector((-0.088, 0.030, 0.112)), Vector((0.142, -0.098, 0.112))
    knee_r, knee_l = Vector((-0.104, 0.004, 0.545)), Vector((0.140, -0.118, 0.535))
    hip_r, hip_l = Vector((-0.086, 0.020, 0.985)), Vector((0.066, 0.016, 0.975))
    for name, ankle, knee, hip, yaw, short in (("R", ankle_r, knee_r, hip_r, -9.0, 0.105), ("L", ankle_l, knee_l, hip_l, 24.0, 0.135)):
        leg = part("Leg" + name, ankle)
        # thigh: thin, straight, ending in a square knee with the pocket worn pale
        prism(leg, hip, knee, (0.074, 0.080), (0.054, 0.058), extend=(0.0, 0.040), blunt=(0.026, 0.70),
              mat=lambda band, side: "MickeTrousersWorn" if band == 1 and side in (3, 4, 5) else "MickeTrousers",
              caps=("MickeTrousers", "MickeTrousers"))
        up = (knee - ankle).normalized()
        hem = ankle + up * short
        prism(leg, knee + Vector((0, 0.012, -0.012)), hem, (0.056, 0.057), (0.052, 0.055), "MickeTrousers", phase=0.5)
        prism(leg, hem + up * 0.030, ankle - up * 0.030, (0.036, 0.038), (0.041, 0.044), "MickeWool", phase=0.5)
        # knee pocket for a pad, sewn on; the pad itself is long gone
        turn = Matrix.Rotation(math.radians(yaw * 0.5), 4, "Z")
        leg.xform = Matrix.Translation(knee + Vector((0, -0.004, 0.0))) @ turn
        slab(leg, kit._matrix((0.002, -0.050, 0.006), (-3, 0, 2)),
             [(-0.076, 0.029, 0.006, 0, 0.004), (-0.020, 0.036, 0.011, 0, -0.002), (0.066, 0.034, 0.005, 0, 0.003)], "MickeTrousersWorn")
        leg.xform = Matrix.Identity(4)

        # boot: a safety boot, the leather gone from one toe so the steel shows
        boot = part("Boot" + name, (ankle.x - 0.078 * math.sin(math.radians(yaw)), ankle.y + 0.078 * math.cos(math.radians(yaw)), 0.0))
        boot.xform = kit._matrix((ankle.x, ankle.y, 0.0), (0, 0, yaw))
        boot.box((0.098, 0.305, 0.028), (0, -0.075, 0.014), "MickeSole", bevel=0.0)
        side = [(0.070, 0.028), (0.064, 0.165), (-0.046, 0.170), (-0.058, 0.098),
                (-0.160, 0.082), (-0.214, 0.060), (-0.214, 0.028)]
        rings = [[Vector((x, (y + 0.07) * grow - 0.07, 0.028 + (z - 0.028) * high)) for y, z in side]
                 for x, grow, high in ((-0.048, 0.90, 0.95), (0.0, 1.0, 1.0), (0.048, 0.90, 0.95))]
        bare = {"L": ((0, 4), (0, 5), (1, 5)), "R": ((1, 5),)}[name]
        loft(boot, rings, lambda band, side, bare=bare: "MickeToeSteel" if (band, side) in bare else "MickeBoot",
             caps=("MickeBoot", "MickeBoot"))

    # --- Torso. Narrow all the way up. The back is curved from years under cars and door
    # frames: the hips are forward, the shoulders come round and the neck starts ahead of them.
    waist = Vector((-0.012, 0.018, 1.030))
    torso = part("Torso", waist)
    hips = outline(0.060, 0.090, (0.112, -0.062), (0.142, 0.000), (0.112, 0.070), 0.055, 0.092)
    loft(torso, [ring(hips, 0.925, shift=(-0.010, 0.018), grow=0.90), ring(hips, 1.060, shift=(-0.012, 0.012), grow=0.94)], "MickeTrousers")

    # a welder's jacket in split hide, too short for him
    shapes = [
        (1.020, outline(0.070, 0.112, (0.128, -0.074), (0.160, 0.000), (0.126, 0.080), 0.060, 0.108), (-0.014, 0.012), 0.020),
        (1.075, outline(0.066, 0.106, (0.120, -0.070), (0.151, 0.000), (0.120, 0.078), 0.060, 0.104), (-0.013, 0.010), 0.012),
        (1.200, outline(0.066, 0.106, (0.122, -0.070), (0.152, 0.002), (0.124, 0.084), 0.062, 0.112), (-0.008, 0.008), 0.0),
        (1.360, outline(0.074, 0.112, (0.138, -0.072), (0.170, 0.004), (0.142, 0.094), 0.070, 0.126), (-0.004, 0.000), -0.015),
        (1.490, outline(0.066, 0.098, (0.146, -0.058), (0.184, 0.008), (0.152, 0.092), 0.078, 0.126), (0.000, -0.018), -0.030),
        (1.568, outline(0.044, 0.068, (0.112, -0.044), (0.146, 0.010), (0.118, 0.074), 0.062, 0.098), (0.002, -0.034), -0.040),
        (1.602, outline(0.036, 0.060, (0.062, -0.040), (0.076, 0.004), (0.064, 0.048), 0.034, 0.068), (0.004, -0.050), -0.040),
        (1.636, outline(0.044, 0.068, (0.072, -0.044), (0.086, 0.004), (0.072, 0.054), 0.038, 0.076), (0.004, -0.058), 0.080),
    ]
    tr = [ring([(x * 0.92, y) for x, y in shape], z, shift=shift, roll=roll) for z, shape, shift, roll in shapes]

    def jacket(band, side):
        if band == 6 or band == 0:
            return "MickeSuedeDark"                    # collar and hem, black from hands
        return "MickeSuede"

    loft(torso, tr, jacket, caps=("MickeSuedeDark", "MickeSuedeDark"))

    def panel(band, side):
        k = (side + 1) % 10
        return tr[band][side], tr[band][k], tr[band + 1][k], tr[band + 1][side]

    # the flap over the studs, off centre, and the holes the sparks made
    for band, u, wide in ((1, 0.70, 0.030), (2, 0.71, 0.030), (3, 0.70, 0.030)):
        a, b, c, d = panel(band, 0)
        lift = Vector((0, -0.0025, 0))
        w = wide / (b - a).length
        torso.poly([a.lerp(b, u - w / 2) + lift, a.lerp(b, u + w / 2) + lift, d.lerp(c, u + w / 2) + lift, d.lerp(c, u - w / 2) + lift],
                   "MickeSuedeDark")
    for band, side, u, v, size, spin in ((1, 0, 0.24, 0.62, 0.016, 20.0), (1, 0, 0.42, 0.30, 0.011, 50.0),
                                         (2, 9, 0.60, 0.22, 0.014, 10.0), (1, 9, 0.40, 0.70, 0.010, 35.0)):
        a, b, c, d = panel(band, side)
        torso.xform = on_quad(a, b, c, d, u, v, spin=spin, lift=0.0030)
        s = size / 2
        torso.poly([(-s, 0, -s * 0.8), (s * 1.2, 0, -s), (s * 0.7, 0, s), (-s * 0.9, 0, s * 0.7)], "MickeBurn")
    torso.xform = Matrix.Identity(4)
    # one welding glove pushed into the back pocket on his right, the fingers hanging out
    slab(torso, Matrix.Translation((-0.108, 0.104, 1.035)) @ kit._matrix((0, 0, 0), (172, 6, 24)),
         [(-0.030, 0.034, 0.012, 0, 0), (0.060, 0.046, 0.016, 0, 0), (0.160, 0.040, 0.010, 0.010, -0.012)], "MickeWool")

    # neck: long, coming forward, out of the wool collar of his jumper
    neck_pivot = Vector((0.004, -0.072, 1.712))
    prism(torso, (0.003, -0.046, 1.600), (0.004, -0.061, 1.668), (0.066, 0.062), (0.060, 0.056), "MickeWool", phase=0.5)
    prism(torso, (0.003, -0.050, 1.640), neck_pivot + Vector((0, 0.002, 0.030)), (0.047, 0.047), (0.046, 0.046), "MickeSkin")
    solid(torso, [(c, "MickeSkin") for c in (            # the Adam's apple
        [(-0.012, -0.096, 1.690), (0.012, -0.096, 1.690), (0.002, -0.118, 1.700)],
        [(0.012, -0.100, 1.722), (-0.012, -0.100, 1.722), (0.002, -0.118, 1.700)],
        [(-0.012, -0.100, 1.722), (-0.012, -0.096, 1.690), (0.002, -0.118, 1.700)],
        [(0.012, -0.096, 1.690), (0.012, -0.100, 1.722), (0.002, -0.118, 1.700)])])

    # The stopwatch from the race days, on a cord round his neck. He times 22 heats with it.
    watch = Vector((0.006, -0.140, 1.345))
    for sx in (-1.0, 1.0):
        prism(torso, (0.004 + sx * 0.052, -0.118, 1.612), watch + Vector((sx * 0.004, 0.004, 0.040)), (0.0045, 0.0045), (0.0045, 0.0045), "MickeCord", n=3)
    dial = [Vector((x, y, 0.0)) for x, y in oval(8, 0.034, 0.034)]
    face = Matrix.Translation(watch) @ kit._matrix((0, 0, 0), (92, 0, 0)) @ kit._matrix((0, 0, 0), (0, 0, 7))
    loft(torso, [[face @ (p * 0.92 + Vector((0, 0, -0.010))) for p in dial], [face @ (p + Vector((0, 0, 0.010))) for p in dial]],
         "MickeWatch")
    torso.poly([tuple(face @ (p * 0.76 + Vector((0, 0, 0.0106)))) for p in dial], "MickeWatchFace")
    torso.xform = face
    torso.poly([(-0.0018, -0.004, 0.0114), (0.0018, -0.004, 0.0114), (0.0140, 0.0170, 0.0114), (0.0110, 0.0185, 0.0114)], "MickeWatch")
    torso.box((0.011, 0.014, 0.009), (0, 0.037, 0.0), "MickeToeSteel", bevel=0.0)
    torso.xform = Matrix.Identity(4)

    # --- Arms. Long and thin with sharp elbows. The right hand holds the bottom of the
    # stopwatch, the left hangs. Both sleeves end a hand's width before the wrists do.
    shoulder_l, shoulder_r = Vector((0.158, -0.018, 1.500)), Vector((-0.152, -0.018, 1.511))
    elbow_l, elbow_r = Vector((0.216, 0.036, 1.195)), Vector((-0.246, 0.030, 1.226))
    wrist_l, wrist_r = Vector((0.236, -0.058, 0.932)), Vector((-0.108, -0.196, 1.252))

    def arm(name, shoulder, elbow, wrist, fwd, back, thumb, curl):
        upper = part("UpperArm" + name, shoulder)
        # the top is cut off sloping, so the shoulder falls from the neck and has no corner
        down = (elbow - shoulder).normalized()
        turn = orient(down, (0, 1, 0)).to_3x3()
        out = -1.0 if name == "R" else 1.0
        rings = []
        for along, rx, ry, slope in ((-0.034, 0.040, 0.034, 0.75), (0.030, 0.060, 0.055, 0.35), (None, 0.050, 0.047, 0.0), ("tip", 0.027, 0.026, 0.0)):
            centre = elbow + down * 0.026 if along is None else elbow + down * 0.052 if along == "tip" else shoulder + down * along
            points = [centre + turn @ Vector((x, y, 0.0)) for x, y in oval(6, rx, ry, 0.0)]
            rings.append([p - Vector((0, 0, (p.x - centre.x) * out * slope)) for p in points])
        loft(upper, rings, "MickeSuede")
        fore = part("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        cuff = wrist - along * 0.085
        prism(fore, elbow, cuff, (0.047, 0.048), (0.044, 0.044), extend=(0.022, 0.0), phase=0.5,
              mat="MickeSuede", caps=("MickeSuede", "MickeSuedeDark"))
        prism(fore, cuff - along * 0.026, cuff + along * 0.004, (0.048, 0.048), (0.048, 0.048), "MickeSuedeDark", phase=0.5)
        prism(fore, cuff - along * 0.01, wrist - along * 0.018, (0.034, 0.034), (0.031, 0.031), "MickeWool", phase=0.5)
        # hand: one block bent once at the knuckles, one block for the thumb
        fwd = Vector(fwd).normalized()
        back = Vector(back)
        back = (back - fwd * back.dot(fwd)).normalized()
        across = back.cross(fwd)
        if across.dot(Vector(thumb)) < 0.0:
            across = -across
        frame = Matrix.Translation(wrist) @ Matrix((across, back, fwd)).transposed().to_4x4()
        hand = part("HandR", wrist) if name == "R" else fore     # the right one lets go of the watch
        slab(hand, frame, [(-0.050, 0.022, 0.021, 0, 0), (0.022, 0.040, 0.019, 0.002, 0.002), (0.096, 0.043, 0.016, 0.0, 0.0),
                           (0.178, 0.033, 0.010, -0.002, -curl)], "MickeSkin", caps=("MickeSkin", "MickeSkinCold"))
        root = frame @ Vector((0.030, -0.004, 0.012))
        tip = frame @ Vector((0.060, -0.018 - curl * 0.3, 0.094))
        prism(hand, root, tip, (0.017, 0.016), (0.012, 0.011), "MickeSkin", n=4, side=across, phase=0.5, extend=(0.012, 0.0))

    arm("L", shoulder_l, elbow_l, wrist_l, (0.02, -0.22, -1.0), (0.9, -0.35, 0.0), (0, -1, 0), 0.048)
    arm("R", shoulder_r, elbow_r, wrist_r, (0.92, 0.20, 0.30), (-0.2, -1.0, 0.1), (0, 0, 1), 0.026)

    # --- Head. Long and narrow, pushed forward, a little large for the body.
    head = part("Head", neck_pivot)
    skull = Matrix.Translation(neck_pivot + Vector((0.0, -0.022, 0.112))) @ kit._matrix((0, 0, 0), (3.0, -4.0, 5.0))
    head.xform = skull
    face_rings = [
        (-0.128, outline(0.018, 0.078, (0.034, -0.054), (0.044, -0.006), (0.038, 0.030), 0.022, 0.044)),
        (-0.088, outline(0.026, 0.091, (0.050, -0.056), (0.062, 0.004), (0.054, 0.048), 0.030, 0.066)),
        (-0.030, outline(0.024, 0.088, (0.058, -0.054), (0.071, 0.010), (0.064, 0.064), 0.034, 0.086)),
        (0.006, outline(0.032, 0.089, (0.066, -0.056), (0.077, 0.010), (0.070, 0.070), 0.038, 0.092)),
        (0.046, outline(0.036, 0.092, (0.062, -0.058), (0.078, 0.010), (0.070, 0.070), 0.040, 0.096)),
        (0.106, outline(0.030, 0.066, (0.050, -0.042), (0.064, 0.010), (0.056, 0.058), 0.032, 0.076)),
    ]
    loft(head, [ring(shape, z) for z, shape in face_rings], "MickeSkin")
    # nose: long, bent a little to his right, red at the end
    ridge, tip = (0.001, -0.088, 0.030), (-0.004, -0.134, -0.030)
    left, right = (0.015, -0.086, -0.036), (-0.018, -0.086, -0.036)
    solid(head, [([ridge, tip, left], "MickeSkin"), ([ridge, right, tip], "MickeSkin"),
                 ([tip, right, left], "MickeSkinCold"), ([ridge, left, right], "MickeSkin")])
    # ears: large, red, one further out than the other
    head.box((0.012, 0.034, 0.064), (0.0830, 0.016, -0.010), "MickeSkinCold", rot=(-10, 6, 24), bevel=0.0)
    head.box((0.012, 0.034, 0.060), (-0.0815, 0.016, -0.012), "MickeSkinCold", rot=(-10, -4, -16), bevel=0.0)
    # eyes close together; brows low and one of them up, as on someone waiting for an answer
    head.box((0.014, 0.008, 0.0100), (0.0265, -0.0890, 0.0100), "MickeEye", bevel=0.0)
    head.box((0.013, 0.008, 0.0085), (-0.0270, -0.0890, 0.0090), "MickeEye", bevel=0.0)
    head.box((0.032, 0.012, 0.0075), (0.0290, -0.0900, 0.0330), "MickeHair", rot=(4, -9, 6), bevel=0.0)
    head.box((0.032, 0.012, 0.0075), (-0.0290, -0.0900, 0.0265), "MickeHair", rot=(4, 5, -6), bevel=0.0)
    # a straight mouth, not quite level, and the tuft on the chin he did not finish shaving
    head.poly([(-0.018, -0.0925, -0.0673), (0.012, -0.0925, -0.0699), (0.012, -0.0922, -0.0654), (-0.018, -0.0922, -0.0628)], "MickeEye")
    a, b, c, d = (-0.012, -0.0850, -0.092), (0.014, -0.0850, -0.090), (0.003, -0.0890, -0.137), (0.001, -0.050, -0.120)
    solid(head, [([a, b, c], "MickeHair"), ([b, d, c], "MickeHair"), ([d, a, c], "MickeHair"), ([a, d, b], "MickeHair")])
    # the red line the welding helmet's band leaves across his forehead
    head.poly([(-0.034, -0.0908, 0.0540), (0.034, -0.0908, 0.0560), (0.034, -0.0880, 0.0596), (-0.034, -0.0882, 0.0590)], "MickeSkinMark")
    # hair: short in front, pressed flat by the helmet; left alone at the back since the autumn
    cut = outline(0.040, 0.092, (0.064, -0.058), (0.083, 0.010), (0.077, 0.074), 0.044, 0.104)
    cap = [ring(cut, 0.046, tilt=-0.34), ring(cut, 0.086, tilt=-0.16, grow=1.03, shift=(0.0, 0.002)),
           ring(cut, 0.128, tilt=0.02, grow=0.80, shift=(0.003, 0.004), roll=0.08)]
    # a hairline is not the edge of a cap: up at the temples, one side longer than the other
    for corner, z in ((0, 0.014), (1, 0.002), (2, 0.016), (9, 0.008), (3, -0.034), (8, -0.026)):
        cap[0][corner].z += z
    loft(head, cap, "MickeHair")
    slab(head, Matrix.Translation((0, 0.092, 0.040)) @ kit._matrix((0, 0, 0), (176, 0, 0)),
         [(-0.020, 0.052, 0.014, 0, 0.0), (0.070, 0.062, 0.018, 0.0, 0.004), (0.150, 0.056, 0.016, 0.004, 0.000), (0.196, 0.040, 0.006, 0.010, -0.022)],
         "MickeHair")
    # and the tuft that stands up where the band sat
    solid(head, [(c, "MickeHair") for c in (
        [(-0.026, 0.050, 0.120), (0.022, 0.044, 0.122), (0.014, 0.096, 0.160)],
        [(0.022, 0.044, 0.122), (0.010, 0.092, 0.110), (0.014, 0.096, 0.160)],
        [(0.010, 0.092, 0.110), (-0.026, 0.050, 0.120), (0.014, 0.096, 0.160)],
        [(-0.026, 0.050, 0.120), (0.010, 0.092, 0.110), (0.022, 0.044, 0.122)])])
    head.xform = Matrix.Identity(4)

    eyes = at(skull, (0.0, -0.090, 0.010))
    m.marker("Eyes", tuple(eyes))
    m.marker("Speech", (eyes.x, eyes.y + 0.06, eyes.z + 0.27))

    # --- Checks, printed so a bad edit shows up at once.
    every = [v.co for p in m.parts for v in p.bm.verts]
    tris = sum(len(f.verts) - 2 for p in m.parts for f in p.bm.faces)
    print("MICKE tris=%d x=%.3f..%.3f y=%.3f..%.3f z=%.4f..%.3f eyes=%.3f" % (
        tris, min(v.x for v in every), max(v.x for v in every), min(v.y for v in every), max(v.y for v in every),
        min(v.z for v in every), max(v.z for v in every), eyes.z))
    m.export(os.path.join(OUT, "micke.glb"))


write_materials()
make_micke()
