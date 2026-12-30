"""Jocke, the friend who knows networks, sitting at the kitchen table. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_friend.py

friend.glb   Root object: Friend (no mesh of its own). Front faces -Y. The origin is on the
             floor under the centre of the chair seat. He sits on a seat 0.45 high (the
             chair is another model) with his hands on a keyboard at about y = -0.44, key
             tops 0.745, on a table whose edge is at y = -0.27 and whose top is at 0.72.
             He is a fat man: the belly stops short of the table edge and he reaches
             forward to the keys.

The style is the one fixed in docs/ART_DIRECTION.md under "Characters": a crude figure of
few, flat facets, the way people were built for games in the late 1990s. Nothing is round
and nothing is smoothed. There are no textures: the face and the clothes are separate
facets and small blocks, each in one flat colour. Every shape is written out by hand as
outlines (a list of corners), so each corner can be moved.

There is no skeleton. He is moved by turning four separate objects round their own
origins:
  Body       legs, boots, hips, jacket, upper arms, neck. Does not move.
  Head       origin at the base of the skull. Turn it to look round.
  ForearmL   his left (+X) forearm and hand, origin at the elbow.
  ForearmR   his right (-X) forearm and hand, origin at the elbow.
Markers: Eyes (between the eyes), Speech (above the hat).

His left is +X, because he faces -Y.
"""
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "FriendSkin": ("#C9967A", 0.0, 0.62, 0.0, 1.0),
    "FriendBeard": ("#5A4230", 0.0, 0.9, 0.0, 1.0),
    "FriendHat": ("#23272E", 0.0, 0.95, 0.0, 1.0),
    "FriendHatFold": ("#2D323A", 0.0, 0.95, 0.0, 1.0),
    "FriendJacket": ("#2F4638", 0.0, 0.88, 0.0, 1.0),
    "FriendJacketTrim": ("#1F2E26", 0.0, 0.8, 0.0, 1.0),
    "FriendFleece": ("#673F36", 0.0, 0.95, 0.0, 1.0),
    "FriendPatch": ("#D9D4C2", 0.0, 0.8, 0.0, 1.0),
    "FriendPatchPrint": ("#1C232B", 0.0, 0.8, 0.0, 1.0),
    "FriendJeans": ("#3C4A60", 0.0, 0.85, 0.0, 1.0),
    "FriendJeansWorn": ("#5C6A7C", 0.0, 0.9, 0.0, 1.0),
    "FriendBoot": ("#3A2C20", 0.0, 0.7, 0.0, 1.0),
    "FriendBootScuff": ("#5A4C3E", 0.0, 0.85, 0.0, 1.0),
    "FriendBootSole": ("#17140F", 0.0, 0.9, 0.0, 1.0),
    "FriendGlasses": ("#1A1A1C", 0.6, 0.35, 0.0, 1.0),
    "FriendLens": ("#B9CBD6", 0.0, 0.08, 0.0, 0.22),
    "FriendEye": ("#1E1A17", 0.0, 0.3, 0.0, 1.0),
})

OUT = kit.out_dir(sys.argv)

# ---------------------------------------------------------------------------
# Parts that turn round their own origin. kit builds every object at the model origin, so
# the mesh is shifted back by the pivot and the object is put at the pivot instead.
# Every face is flat: no smoothing anywhere on a person.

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

def make_friend():
    m = kit.Model("Friend")
    body = m.part("Body", weighted=False)
    head = m.part("Head", weighted=False)
    arm_l = m.part("ForearmL", weighted=False)
    arm_r = m.part("ForearmR", weighted=False)

    # --- Legs. Heavy thighs. His right leg (-X) is forward with the knee out; the left
    # knee is kept in by the table leg (it stands at x 0.25 to 0.30, y -0.31 to -0.36) and
    # that foot is pulled back onto its toes, in front of the chair's front leg. Both
    # knees stay under the table's apron, whose lower edge is at 0.594. Thigh and shin are
    # two stiff bars that meet at a blunt knee.
    hip_r, hip_l = Vector((-0.125, 0.030, 0.578)), Vector((0.130, 0.030, 0.578))
    knee_r, knee_l = Vector((-0.245, -0.385, 0.497)), Vector((0.138, -0.372, 0.495))
    ankle_r, ankle_l = Vector((-0.262, -0.480, 0.1125)), Vector((0.148, -0.318, 0.172))
    # hips and backside: wider than the seat, spreading over its edges
    seat = outline(0.150, 0.150, (0.262, -0.085), (0.290, 0.030), (0.236, 0.130), 0.110, 0.160)
    loft(body, [ring(seat, 0.4485, grow=0.95), ring(seat, 0.560)], "FriendJeans")
    for hip, knee, ankle, wide, bone in ((hip_r, knee_r, ankle_r, 0.158, 0.104), (hip_l, knee_l, ankle_l, 0.152, 0.092)):
        prism(body, hip, knee, (wide, 0.128), (bone, 0.080), extend=(0.0, 0.060), blunt=(0.036, 0.66),
              mat=lambda band, side: "FriendJeansWorn" if band == 1 and side in (0, 1, 2) else "FriendJeans",
              caps=("FriendJeans", "FriendJeansWorn"))
        low = ankle + (knee - ankle).normalized() * 0.088
        prism(body, knee + Vector((0, 0.014, -0.020)), low, (0.082, 0.080), (0.054, 0.054), "FriendJeans",
              phase=0.5)

    def boot(ankle, pitch, yaw, scuffed):
        """A work boot from three side outlines: full in the middle, pinched at both sides."""
        old = body.xform
        body.xform = old @ kit._matrix(tuple(ankle), (pitch, 0, yaw))
        body.box((0.116, 0.300, 0.030), (0, -0.068, -0.0975), "FriendBootSole", bevel=0.0)
        side = [(0.078, -0.0825), (0.070, 0.092), (-0.052, 0.092), (-0.062, 0.004),
                (-0.168, -0.030), (-0.212, -0.054), (-0.212, -0.0825)]
        rings = []
        for x, grow, drop in ((-0.056, 0.90, 0.010), (0.0, 1.0, 0.0), (0.056, 0.90, 0.010)):
            rings.append([Vector((x, (y + 0.068) * grow - 0.068, -0.0825 + (z + 0.0825) * (1.0 - drop * 4.0)))
                          for y, z in side])
        # the toe is scuffed pale, more on the side he drags: sides 4 and 5 are the toe cap
        loft(body, rings, lambda band, side: "FriendBootScuff" if side == 4 or (side == 5 and band == scuffed) else "FriendBoot",
             caps=("FriendBoot", "FriendBoot"))
        # padded collar, and the trouser leg stuffed into it
        loft(body, [ring(oval(6, 0.070, 0.074), 0.082, shift=(0, 0.008)),
                    ring(oval(6, 0.075, 0.079), 0.104, shift=(0, 0.008))], "FriendBootSole")
        body.xform = old

    boot(ankle_r, 0.0, -11.0, 1)
    boot(ankle_l, 18.0, 3.0, 0)

    # --- Torso. A big man leaning a little toward the screen, his right shoulder lower.
    # Eight outlines from the hem to the top of the collar. The jacket does not close over
    # the belly, so the front panel is the fleece under it, widest where he is.
    torso = kit._matrix((0.0, 0.050, 0.455), (3.0, -2.6, 3.0))
    body.xform = torso
    shapes = [
        (0.000, outline(0.118, 0.176, (0.226, -0.112), (0.286, 0.000), (0.222, 0.096), 0.090, 0.110, off=0.016), {}),
        (0.066, outline(0.142, 0.272, (0.252, -0.172), (0.312, 0.000), (0.240, 0.110), 0.100, 0.124, off=0.020), {}),
        (0.205, outline(0.150, 0.294, (0.256, -0.184), (0.306, 0.004), (0.236, 0.124), 0.100, 0.142, off=0.018), {"roll": 0.03}),
        (0.330, outline(0.118, 0.240, (0.228, -0.146), (0.278, 0.010), (0.216, 0.130), 0.092, 0.152, off=0.012), {}),
        (0.428, outline(0.084, 0.178, (0.212, -0.100), (0.258, 0.014), (0.202, 0.124), 0.090, 0.150, off=0.006), {}),
        (0.500, outline(0.060, 0.118, (0.190, -0.058), (0.238, 0.018), (0.182, 0.108), 0.080, 0.134), {}),
        (0.548, outline(0.050, 0.082, (0.100, -0.056), (0.118, 0.014), (0.096, 0.076), 0.050, 0.096), {}),
        (0.590, outline(0.046, 0.090, (0.104, -0.062), (0.124, 0.014), (0.102, 0.082), 0.052, 0.104), {"tilt": 0.14, "roll": -0.10}),
    ]
    tr = [ring(shape, z, **how) for z, shape, how in shapes]

    def jacket(band, side):
        if side == 0:
            return "FriendFleece"
        # two-tone workwear: dark yoke and collar, dark knitted hem
        if band == 0 and side in (4, 5, 6):
            return "FriendFleece"       # the jacket has ridden up at the back, as it does when he sits
        return "FriendJacketTrim" if band >= 5 or band == 0 else "FriendJacket"

    loft(body, tr, jacket, caps=("FriendJacket", "FriendJacketTrim"))

    def panel(band, side):
        k = (side + 1) % 10
        return tr[band][side], tr[band][k], tr[band + 1][k], tr[band + 1][side]

    # chest patch from the supplier, on the fleece, on his left: a pale label with the two
    # trunks of the Tallnet mark and a bar for the word. Sewn on a little crooked.
    spot = on_quad(*panel(3, 0), 0.71, 0.60, spin=-4.0, lift=0.0015)
    body.xform = torso @ spot
    body.box((0.058, 0.004, 0.030), (0, 0, 0), "FriendPatch", bevel=0.0)
    for x, tall in ((-0.0195, 0.015), (-0.0135, 0.019)):
        body.box((0.0034, 0.0044, tall), (x, -0.0004, -0.009 + tall / 2), "FriendPatchPrint", bevel=0.0)
    body.box((0.026, 0.0044, 0.0052), (0.0085, -0.0004, -0.0064), "FriendPatchPrint", bevel=0.0)
    # slanted pocket openings low on the belly, his left one pulled open
    for side, u, v, wide, spin in ((1, 0.60, 0.80, 0.015, 17.0), (9, 0.44, 0.62, 0.011, -14.0)):
        body.xform = torso @ on_quad(*panel(1, side), u, v, spin=spin)
        body.box((wide, 0.010, 0.094), (0, 0, 0), "FriendJacketTrim", bevel=0.0)
    # the hood, never used, lying in a lump on his upper back
    body.xform = torso
    loft(body, [[Vector(c) for c in ((-0.128, 0.120, 0.438), (0.136, 0.120, 0.446), (0.130, 0.190, 0.462), (-0.122, 0.186, 0.452))],
                [Vector(c) for c in ((-0.078, 0.080, 0.566), (0.084, 0.080, 0.570), (0.080, 0.150, 0.560), (-0.074, 0.146, 0.554))]],
         "FriendJacket")

    # neck, up into the head
    neck_pivot = at(torso, (0.0, 0.004, 0.612))
    body.xform = Matrix.Identity(4)
    prism(body, at(torso, (0, 0.006, 0.53)), neck_pivot + Vector((0, -0.004, 0.030)), (0.080, 0.076), (0.074, 0.072),
          "FriendSkin")

    # --- Arms. Heavy upper arms belong to the body; forearms turn at the elbows.
    shoulder_l, shoulder_r = at(torso, (0.226, 0.0, 0.468)), at(torso, (-0.226, 0.0, 0.468))
    elbow_l, elbow_r = Vector((0.352, -0.095, 0.812)), Vector((-0.342, -0.080, 0.800))
    wrist_l, wrist_r = Vector((0.118, -0.352, 0.816)), Vector((-0.128, -0.334, 0.813))
    for shoulder, elbow in ((shoulder_l, elbow_l), (shoulder_r, elbow_r)):
        prism(body, shoulder, elbow, (0.094, 0.100), (0.082, 0.084), "FriendJacket", side=(0, 1, 0),
              extend=(0.012, 0.074))

    def forearm(part, elbow, wrist, sign, reach, lifted, turn, droop):
        """sign is +1 for his left hand. The hand is a mitten: one tapering block, palm
        down, bent at the knuckles onto the keys, and a block for the thumb. `lifted`
        raises the hand that is on its way to the next key, `turn` points the hand in
        toward the middle of the keyboard and `droop` lets the knuckles sag."""
        part.pivot = tuple(elbow)
        along = (wrist - elbow).normalized()
        prism(part, elbow, wrist - along * 0.034, (0.070, 0.072), (0.058, 0.058), "FriendJacket", side=(0, 0, 1),
              extend=(0.020, 0.0))
        prism(part, wrist - along * 0.048, wrist - along * 0.012, (0.066, 0.066), (0.062, 0.062), "FriendJacketTrim",
              side=(0, 0, 1))                                           # knitted cuff
        fwd = Vector((-sign * turn, -1.0, 0.0)).normalized()     # the way the hand points, level
        inner = Vector((-sign, 0.0, 0.0)) - fwd * fwd.dot(Vector((-sign, 0.0, 0.0)))   # toward the thumb
        inner.normalize()
        up = Vector((0, 0, 1))
        frame = Matrix.Translation(wrist) @ Matrix((inner, up, fwd)).transposed().to_4x4()
        key_top = 0.745
        tip = key_top + 0.0045 + lifted + 0.010 - wrist.z      # centre of the fingertips
        slab(part, frame, [(-0.040, 0.034, 0.024, 0.0, 0.000),
                           (0.030, 0.049, 0.022, 0.002, -0.004),
                           (0.088 * reach, 0.052, 0.017, 0.004, -0.020 - droop),
                           (0.140 * reach, 0.043, 0.010, 0.006, tip)], "FriendSkin")
        # thumb: beside the hand, pointing forward and in, its tip near the space bar
        t_root = wrist + fwd * 0.028 + inner * 0.040 + up * (-0.012)
        t_tip = wrist + fwd * 0.098 + inner * 0.066 + up * (key_top + 0.016 + lifted - wrist.z)
        prism(part, t_root, t_tip, (0.019, 0.017), (0.013, 0.011), "FriendSkin", n=4, side=inner, phase=0.5,
              extend=(0.012, 0.0))

    forearm(arm_l, elbow_l, wrist_l, 1.0, 1.0, 0.007, 0.10, 0.0)
    forearm(arm_r, elbow_r, wrist_r, -1.0, 0.92, 0.0, 0.34, 0.010)

    # --- Head. A wide face with the weight in the jowls, tilted a little and turned a
    # touch to his right.
    head.pivot = tuple(neck_pivot)
    skull = Matrix.Translation(neck_pivot + Vector((0.0, -0.016, 0.106))) @ kit._matrix((0, 0, 0), (5.0, 4.0, -7.0))
    head.xform = skull
    face = [
        (-0.118, outline(0.044, 0.060, (0.072, -0.032), (0.084, 0.018), (0.070, 0.058), 0.036, 0.074)),
        (-0.086, outline(0.052, 0.090, (0.086, -0.056), (0.100, 0.010), (0.082, 0.064), 0.040, 0.084)),
        (-0.030, outline(0.050, 0.097, (0.080, -0.064), (0.097, 0.010), (0.082, 0.070), 0.040, 0.092)),
        (0.032, outline(0.046, 0.094, (0.064, -0.068), (0.087, 0.010), (0.078, 0.070), 0.040, 0.094)),
        (0.078, outline(0.038, 0.068, (0.056, -0.046), (0.076, 0.010), (0.066, 0.064), 0.034, 0.084)),
    ]
    loft(head, [ring(shape, z) for z, shape in face], "FriendSkin")
    # nose: one wedge, broken once and set a little to his left
    solid(head, [(c, "FriendSkin") for c in (
        [(0.000, -0.092, 0.026), (0.003, -0.127, -0.022), (-0.017, -0.094, -0.028)],
        [(0.000, -0.092, 0.026), (0.019, -0.094, -0.028), (0.003, -0.127, -0.022)],
        [(0.003, -0.127, -0.022), (0.019, -0.094, -0.028), (-0.017, -0.094, -0.028)],
        [(0.000, -0.092, 0.026), (-0.017, -0.094, -0.028), (0.019, -0.094, -0.028)])])
    # ears: two blocks, his left one sticking out more
    head.box((0.016, 0.024, 0.052), (0.0960, 0.014, -0.004), "FriendSkin", rot=(-8, 0, 16), bevel=0.0)
    head.box((0.016, 0.024, 0.050), (-0.0950, 0.014, -0.006), "FriendSkin", rot=(-8, 0, -9), bevel=0.0)
    # beard and hair in one mass: under the chin, round the jaw, up past the ears as
    # sideburns and across the back of the head, where it shows under the hat
    jaw = outline(0.054, 0.105, (0.089, -0.071), (0.1055, 0.006), (0.089, 0.072), 0.044, 0.099)
    loft(head, [ring(jaw, -0.130, grow=0.74, shift=(0.006, -0.004), roll=-0.06),
                ring(jaw, -0.098, grow=0.98, shift=(0.002, -0.002)),
                ring(jaw, -0.006, tilt=0.42),
                ring(jaw, 0.016, tilt=0.42, grow=0.90)], "FriendBeard")
    # moustache in two halves that do not match, and a straight mouth under it
    head.box((0.030, 0.012, 0.013), (0.0145, -0.1040, -0.0400), "FriendBeard", rot=(6, -15, -5), bevel=0.0)
    head.box((0.031, 0.012, 0.012), (-0.0150, -0.1040, -0.0415), "FriendBeard", rot=(6, 19, 5), bevel=0.0)
    head.box((0.030, 0.006, 0.0045), (0.001, -0.1055, -0.0640), "FriendBootSole", rot=(4, 2, 0), bevel=0.0)
    # brows: his left one sits higher, the way it does on someone reading a screen
    head.box((0.034, 0.010, 0.008), (0.0350, -0.0920, 0.0405), "FriendBeard", rot=(8, -5, 6), bevel=0.0)
    head.box((0.034, 0.010, 0.008), (-0.0340, -0.0925, 0.0365), "FriendBeard", rot=(8, 3, -3), bevel=0.0)
    # eyes: dark blocks behind the glasses
    head.box((0.015, 0.006, 0.0090), (0.0335, -0.0945, 0.0155), "FriendEye", bevel=0.0)
    head.box((0.014, 0.006, 0.0070), (-0.0340, -0.0945, 0.0138), "FriendEye", bevel=0.0)   # the tired one
    # glasses: square steel frames from the petrol station rack, sitting a little crooked,
    # the arms bent out because his head is wider than they were made for
    spec = skull @ kit._matrix((0.001, -0.1120, 0.0150), (0, -3.0, 0))
    head.xform = spec
    for sx in (-1.0, 1.0):
        cx = sx * 0.0375
        outer = [(cx - 0.0265, -0.0150), (cx + 0.0265, -0.0150), (cx + 0.0285, 0.0170), (cx - 0.0285, 0.0170)]
        inner = [(cx - 0.0225, -0.0112), (cx + 0.0225, -0.0112), (cx + 0.0245, 0.0132), (cx - 0.0245, 0.0132)]
        for k in range(4):
            j = (k + 1) % 4
            rim = [(outer[k][0], 0.0, outer[k][1]), (outer[j][0], 0.0, outer[j][1]),
                   (inner[j][0], 0.0, inner[j][1]), (inner[k][0], 0.0, inner[k][1])]
            head.poly(rim, "FriendGlasses")                     # a flat rim, seen from the front
            head.poly(list(reversed(rim)), "FriendGlasses")     # and from behind
        head.poly([(x, 0.0, z) for x, z in inner], "FriendLens")
        # arm, from the corner of the frame back to the ear
        a = Vector((sx * 0.0660, 0.0020, 0.0125))
        b = Vector((sx * 0.0965, 0.1250, 0.0170))
        prism(head, a, b, (0.0026, 0.0026), (0.0026, 0.0026), "FriendGlasses", n=4, side=(0, 0, 1), phase=0.5)
    head.box((0.024, 0.0030, 0.0040), (0, 0.0018, 0.0090), "FriendGlasses", bevel=0.0)   # bridge
    # the hat, pushed back so the forehead shows, with a turned-up fold and a slack top
    hat = skull @ kit._matrix((0, 0.006, 0.031), (-23.0, 0, 3.0))
    head.xform = hat
    knit = [ring(oval(8, 0.1040, 0.1150), 0.006),
            ring(oval(8, 0.1030, 0.1140), 0.060, roll=0.03),
            ring(oval(8, 0.0920, 0.1030), 0.062, roll=0.03),
            ring(oval(8, 0.0790, 0.0880), 0.108, shift=(0.002, 0.006)),
            ring(oval(8, 0.0500, 0.0560), 0.140, shift=(0.006, 0.030), tilt=-0.2),
            ring(oval(8, 0.0200, 0.0220), 0.150, shift=(0.010, 0.060), tilt=-0.5)]
    loft(head, knit, lambda band, side: "FriendHatFold" if band == 0 else "FriendHat")
    # a woven label on the fold: the hat came free with a cable order
    head.xform = hat @ on_quad(knit[0][4], knit[0][5], knit[1][5], knit[1][4], 0.62, 0.46, spin=3.0)
    head.box((0.024, 0.004, 0.013), (0, 0, 0), "FriendPatch", bevel=0.0)
    head.xform = Matrix.Identity(4)

    eyes = at(skull, (0.0, -0.0945, 0.0160))
    m.marker("Eyes", tuple(eyes))
    # The game hangs his speech on this marker. It stays where it has always been, whatever
    # is done to the hat.
    hat_top = at(skull @ kit._matrix((0, 0.010, 0.012), (-20.0, 0, 3.0)), (0.006, 0.030, 0.134))
    m.marker("Speech", (hat_top.x, hat_top.y, hat_top.z + 0.12))

    # --- Checks, printed so a bad edit shows up at once.
    parts = (body, head, arm_l, arm_r)
    through = sum(1 for part in parts for v in part.bm.verts if v.co.y < -0.27 and 0.66 < v.co.z < 0.72)
    top = max(v.co.z for part in parts for v in part.bm.verts)
    low = min(v.co.z for part in parts for v in part.bm.verts)
    tips = [v.co.z for part in (arm_l, arm_r) for v in part.bm.verts if v.co.y < -0.40]
    tris = sum(len(f.verts) - 2 for part in parts for f in part.bm.faces)
    wide = max(abs(v.co.x) for v in body.bm.verts if 0.45 < v.co.z < 0.62 and v.co.y > -0.1)
    # the chair's spindles lean back from y = 0.167 at the seat; his back must stay in front
    behind = max(v.co.y - (0.167 + (v.co.z - 0.45) * 0.178) for v in body.bm.verts if 0.46 < v.co.z < 0.87)
    r3 = lambda v: tuple(round(c, 4) for c in v)  # noqa: E731
    print("FRIEND tris=%d top=%.3f lowest=%.4f lowest_finger=%.4f verts_in_table=%d hips_halfwidth=%.3f "
          "through_chair_back=%.4f" % (tris, top, low, min(tips) if tips else -1, through, wide, behind))
    print("FRIEND neck=%s elbowL=%s elbowR=%s eyes=%s speech=%s" % (
        r3(neck_pivot), r3(elbow_l), r3(elbow_r), r3(eyes), r3((hat_top.x, hat_top.y, hat_top.z + 0.12))))
    m.export(os.path.join(OUT, "friend.glb"))


make_friend()
