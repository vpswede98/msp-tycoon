"""The man who owns the sawmill, 61. Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_people.py

sawmill_owner.glb          Stands, a thumb in his braces. Origin on the floor between his boots.
He has more than one hand at the end of each arm, and rolf_view.gd shows one of them: HandL and HandR as they are when
he says nothing, Open with the fingers out, and Point with one finger.

sawmill_owner_sitting.glb  Sits, hands on his thighs. Origin on the floor under the middle of a seat
                           0.45 high, as Birgitta's.

Faces -Y, his left is +X. What says who he is: the ear defenders never come off, and the cup on his
right has been pushed up behind the ear so that he can hear what is said to him. Heavy, short in the
neck, hands like tools. Sawdust lies on his shoulders and in what hair there is.

Built as make_people_2.py builds the others, with the same parts and markers: Legs or Seat, ShoeL,
ShoeR, Torso, Head, UpperArm, Forearm and Hand with L or R; Eyes, ClickSpot, NameTag, FingersL/R, BackL/R.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_people_2.py builds its four when it is loaded. Only what it builds with is wanted.
_export = kit.Model.export
kit.Model.export = lambda self, path: None
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, Face, Person, body_ring, cap_of_hair, chip, flap, hand, loft, prism, shoe, side_quad, skull_at, slab, upper_arm, vee  # noqa: E402
from make_friend import at, on_quad, orient, outline, oval, ring  # noqa: E402
kit.Model.export = _export

LEATHER = {"dust": 0.3, "speckle": 0.25, "rough_var": 0.3}
OWNER = {
    "OwnerSkin": ("#BD8468", 0.62, SKIN),
    "OwnerSkinRed": ("#AC6A55", 0.6, SKIN),             # nose, cheeks, ears, knuckles: out of doors since he was fifteen
    "OwnerLips": ("#8F5547", 0.6, SKIN),
    "OwnerHair": ("#8D8880", 0.92, HAIR),
    "OwnerHairDust": ("#B7A07A", 0.95, HAIR),
    "OwnerBrow": ("#6F6A62", 0.92, HAIR),
    "OwnerShirt": ("#7C7460", 0.92, CLOTH),
    "OwnerShirtDark": ("#5D5747", 0.92, CLOTH),
    "OwnerShirtDust": ("#AB9770", 0.96, CLOTH),
    "OwnerVest": ("#B9B5A6", 0.9, CLOTH),               # the undershirt at his neck
    "OwnerTrousers": ("#53667A", 0.9, CLOTH),
    "OwnerTrousersWorn": ("#7E8C98", 0.92, CLOTH),
    "OwnerBraces": ("#7A2E24", 0.8, CLOTH),
    "OwnerSteel": ("#8C8D8A", 0.4, {"dust": 0.0, "metallic": 0.8}),
    "OwnerCup": ("#BF5F28", 0.5, {"dust": 0.25, "rough_var": 0.3}),
    "OwnerCupDark": ("#262422", 0.7, PLAIN),
    "OwnerBoot": ("#4F3A29", 0.65, LEATHER),
    "OwnerSole": ("#2B2724", 0.85, PLAIN),
    "OwnerWood": ("#C9A870", 0.75, PLAIN),
}
for _name, (_colour, _rough, _extra) in OWNER.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"
import make_people_2  # noqa: E402


def write_materials():
    make_people_2.PEOPLE = OWNER
    make_people_2.write_materials()


def braces(torso, rings, first, last):
    """Two straps up the front, crossed by nothing, and two up the back. Buttoned to the trousers."""
    for side, u0, u1 in ((1, 0.10, 0.34), (9, 0.90, 0.66), (4, 0.86, 0.66), (6, 0.14, 0.34)):
        for band in range(first, last):
            a, b, c, d = side_quad(rings, band, side)
            n = (b - a).cross(d - a).normalized() * 0.0035
            if n.dot((a + b) / 2 - Vector((0, 0, (a.z + b.z) / 2))) < 0:
                n = -n
            quad = [a.lerp(b, u0) + n, a.lerp(b, u1) + n, d.lerp(c, u1) + n, d.lerp(c, u0) + n]
            if u0 > u1:
                quad = [quad[1], quad[0], quad[3], quad[2]]
            torso.poly(quad, "OwnerBraces")
    for side in (1, 9):
        chip(torso, on_quad(*side_quad(rings, first, side), 0.22 if side == 1 else 0.78, 0.22), 0.030, 0.034, 0.007, "OwnerSteel")


def other_hands(m, name, wrist, fingers, back, thumb):
    """The same hand held otherwise, in the same place."""
    hand(m, m.piece("Hand%sOpen" % name, wrist), name + "Open", wrist, fingers, back, thumb, "OwnerSkin", wide=1.20, long=1.10, thick=1.30, curl=(7.0, 12.0), spread=1.45, knuckle="OwnerSkinRed")
    part = m.piece("Hand%sPoint" % name, wrist)
    frame = hand(m, part, name + "Point", wrist, fingers, back, thumb, "OwnerSkin", wide=1.20, long=1.0, thick=1.42, curl=(96.0, 88.0), spread=0.8, knuckle="OwnerSkinRed")
    # the finger beside the thumb, as thick as another man's thumb, and never quite straight
    a, b, c = (frame @ Vector(p) for p in ((0.030, 0.004, 0.070), (0.031, 0.006, 0.126), (0.029, -0.002, 0.168)))
    prism(part, a, b, (0.0145, 0.0140), (0.0130, 0.0125), "OwnerSkin", n=6, side=tuple(frame.to_3x3() @ Vector((1, 0, 0))), phase=0.5, extend=(0.010, 0.002))
    prism(part, b, c, (0.0128, 0.0122), (0.0095, 0.0085), "OwnerSkin", n=6, side=tuple(frame.to_3x3() @ Vector((1, 0, 0))), phase=0.5, caps=(None, "OwnerSkinRed"))


def body(m, lift, arms, turn, more=False):
    """Everything above the hips. `lift` moves it from standing height."""
    up = Vector((0, 0, lift))
    torso = m.piece("Torso", Vector((0, 0.010, 0.950)) + up)
    rows = [
        (0.900, (0.082, 0.150, (0.158, -0.098), (0.194, 0.006), (0.158, 0.110), 0.080, 0.140), 0.000, 0.00),
        (0.985, (0.090, 0.206, (0.174, -0.136), (0.206, 0.004), (0.166, 0.112), 0.082, 0.140), 0.000, 0.00),
        (1.090, (0.092, 0.216, (0.178, -0.142), (0.208, 0.004), (0.170, 0.114), 0.084, 0.142), 0.000, 0.01),
        (1.270, (0.094, 0.172, (0.180, -0.112), (0.206, 0.008), (0.178, 0.112), 0.090, 0.148), 0.002, 0.01),
        (1.375, (0.078, 0.132, (0.174, -0.080), (0.206, 0.012), (0.184, 0.108), 0.096, 0.150), 0.000, 0.02),
        (1.440, (0.058, 0.092, (0.130, -0.058), (0.166, 0.014), (0.146, 0.088), 0.080, 0.128), -0.006, 0.02),
        (1.478, (0.046, 0.074, (0.074, -0.052), (0.088, 0.010), (0.076, 0.066), 0.044, 0.090), -0.012, 0.00),
    ]
    tr = [body_ring(z + lift, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]

    def cloth(band, side):
        if band == 4 and side in (2, 3, 7, 8, 6) or band == 5 and side in (2, 7, 8):
            return "OwnerShirtDust"
        return "OwnerShirtDark" if band == 0 else "OwnerShirt"
    loft(torso, tr, cloth, (None, "OwnerShirtDark"))
    vee(torso, tr, [(6, 0.044), (5, 0.040), (5, 0.70)], "OwnerVest")
    # the collar: one point up, one down
    flap(torso, [Vector(p) + up for p in ((0.006, -0.092, 1.474), (0.064, -0.074, 1.488), (0.088, -0.092, 1.446), (0.046, -0.142, 1.396))], 0.007, "OwnerShirtDark")
    flap(torso, [Vector(p) + up for p in ((-0.010, -0.094, 1.476), (-0.064, -0.074, 1.488), (-0.096, -0.082, 1.462), (-0.070, -0.124, 1.420))], 0.007, "OwnerShirtDark")
    # buttons down the front, the one over the belly gone
    for band, v in ((1, 0.15), (3, 0.05), (3, 0.72)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.50, v), 0.011, 0.011, 0.004, "OwnerVest")
    braces(torso, tr, 0, 5)
    # a carpenter's pencil in the breast pocket on his left
    spot = on_quad(*side_quad(tr, 3, 1), 0.66, 0.56, spin=-3.0)
    chip(torso, spot @ kit._matrix((0.012, 0, 0.044), (0, 6, 0)), 0.010, 0.050, 0.007, "OwnerWood")
    chip(torso, spot, 0.074, 0.070, 0.006, "OwnerShirtDark")
    neck = Vector((0.0, -0.034, 1.530)) + up
    prism(torso, Vector((0, -0.006, 1.440)) + up, neck + Vector((0, -0.004, 0.034)), (0.068, 0.066), (0.062, 0.064), "OwnerSkinRed")

    for name, sx in (("L", 1.0), ("R", -1.0)):
        elbow, wrist, fingers, back, thumb, curl = arms[name]
        shoulder = Vector((sx * 0.192, 0.014, 1.392 + sx * 0.004)) + up
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.082, 0.071, "OwnerShirt")
        fore = m.piece("Forearm" + name, elbow)
        # the sleeve goes over the elbow, and is rolled up to just below it, thick as a rope
        along = (wrist - elbow).normalized()
        prism(fore, elbow - along * 0.030, elbow + along * 0.066, (0.066, 0.063), (0.060, 0.057), "OwnerShirt", side=(0, 0, 1), phase=0.5, caps=("OwnerShirt", None))
        prism(fore, elbow + along * 0.054, elbow + along * 0.098, (0.067, 0.063), (0.065, 0.061), "OwnerShirtDark", side=(0, 0, 1), phase=0.5, caps=("OwnerShirtDark", "OwnerShirtDark"))
        t = orient(along, (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)).to_3x3()
        rows_f = [(0.030, 0.050, 0.046), (0.095, 0.054, 0.049), (0.190, 0.042, 0.038), ((wrist - elbow).length + 0.004, 0.031, 0.034)]
        loft(fore, [[elbow + along * z + t @ Vector((x, y, 0)) for x, y in oval(6, a, b, 0.5)] for z, a, b in rows_f],
             lambda band, s: "OwnerSkinRed" if band == 1 and s in (1, 2) else "OwnerSkin", ("OwnerSkin", None))
        hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "OwnerSkin", wide=1.20, long=1.06, thick=1.42, curl=curl, knuckle="OwnerSkinRed")
        if more:
            other_hands(m, name, wrist, fingers, back, thumb)

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.100, 0.022, *turn)
    face = Face(head, skull, [
        (-0.116, (0.034, 0.070, (0.056, -0.044), (0.066, 0.004), (0.058, 0.042), 0.034, 0.060)),
        (-0.084, (0.042, 0.092, (0.074, -0.056), (0.086, 0.004), (0.074, 0.058), 0.038, 0.080)),
        (-0.030, (0.036, 0.094, (0.078, -0.058), (0.086, 0.008), (0.076, 0.066), 0.040, 0.090)),
        (0.014, (0.040, 0.088, (0.068, -0.062), (0.082, 0.010), (0.076, 0.070), 0.040, 0.094)),
        (0.066, (0.040, 0.082, (0.062, -0.056), (0.078, 0.010), (0.070, 0.068), 0.038, 0.090)),
        (0.104, (0.030, 0.052, (0.048, -0.036), (0.060, 0.012), (0.054, 0.052), 0.030, 0.066)),
    ], lambda band, s: "OwnerSkinRed" if band == 1 and s in (1, 9) else "OwnerSkin")
    # a nose that has been broken by a plank, a mouth shut round what he thinks of it
    face.nose((0.002, 0.004, 0.020), (-0.003, 0.036, -0.026), (0.020, 0.0, -0.038), (-0.022, 0.0, -0.036), "OwnerSkinRed")
    for sx in (1, -1):
        face.put(0.0145, 0.0075, sx * 0.0300, 0.0070, DARK)
        face.put(0.0280, 0.0055, sx * 0.0315, 0.0135, "OwnerSkin", spin=sx * -7, out=0.0050)
        face.put(0.0380, 0.0120, sx * 0.0325, 0.0290 + (0.004 if sx > 0 else 0.0), "OwnerBrow", spin=sx * 6 - 3, out=0.0085)
        face.line(0.0034, 0.0340, sx * 0.0385, -0.0440, "OwnerSkinRed", spin=sx * 16, out=0.0024)
    face.put(0.0420, 0.0060, 0.002, -0.0610, "OwnerLips", spin=-3, out=0.0020)
    face.line(0.0440, 0.0020, 0.002, -0.0600, DARK, spin=-3)
    # stubble under it all, and a second chin
    slab(head, kit._matrix((0, -0.050, -0.098), (0, 0, 0)), [(-0.040, 0.034, 0.016, 0, 0.018), (-0.018, 0.046, 0.032, 0, 0.004), (0.008, 0.040, 0.026, 0, 0.0)], "OwnerSkin", ("OwnerSkin", None))
    # big ears. The left one is under the cup
    for sx in (-1, 1):
        slab(head, kit._matrix((sx * 0.090, 0.014, -0.012), (-10, 0, sx * 20)), [(-0.034, 0.005, 0.011, 0, 0), (0.004, 0.008, 0.018, 0, 0), (0.030, 0.007, 0.016, 0, 0)], "OwnerSkinRed", ("OwnerSkinRed", "OwnerSkinRed"))
    # what hair there is goes round the back; the crown is short and full of sawdust
    cut = outline(0.040, 0.090, (0.068, -0.062), (0.087, 0.010), (0.080, 0.074), 0.044, 0.100)
    cap_of_hair(head, cut, (0.074, 0.074, 0.040, 0.012, -0.054, -0.066, -0.066, -0.054, 0.012, 0.046),
                [ring(cut, 0.086, grow=1.02, shift=(0, 0.004), tilt=0.05), ring(cut, 0.124, grow=0.68, shift=(0, 0.012), tilt=0.08)],
                lambda band, s: "OwnerHairDust" if band == 1 and s in (0, 1, 3, 8, 9) else "OwnerHair", "OwnerHairDust")

    # the ear defenders. Their band has slid back; one cup sits on the ear, the other above and behind it
    def cup(frame):
        head.xform = skull @ frame
        loft(head, [ring(oval(8, 0.036, 0.046), -0.004), ring(oval(8, 0.040, 0.050), 0.010)], "OwnerCupDark", ("OwnerCupDark", None))
        loft(head, [ring(oval(8, 0.036, 0.046), 0.010), ring(oval(8, 0.035, 0.044), 0.026), ring(oval(8, 0.021, 0.029), 0.040)], "OwnerCup", (None, "OwnerCup"))
        head.xform = Matrix.Identity(4)
    cup(kit._matrix((0.094, 0.012, -0.010), (0, 86, 0)))
    cup(kit._matrix((-0.089, 0.056, 0.042), (0, -80, -24)))
    path = [Vector(p) for p in ((0.124, 0.014, 0.002), (0.122, 0.018, 0.066), (0.082, 0.026, 0.128), (0.012, 0.038, 0.150), (-0.062, 0.050, 0.136), (-0.106, 0.060, 0.094), (-0.119, 0.066, 0.052))]
    for a, b in zip(path[:-1], path[1:]):
        prism(head, skull @ a, skull @ b, (0.0045, 0.0110), (0.0045, 0.0110), "OwnerCupDark", n=4, side=(1, 0, 0), phase=0.5, extend=(0.002, 0.002))
    return at(skull, (0.0, -0.092, 0.008))


BOOT_SOLE = [(0.086, 0.0), (0.088, 0.030), (-0.040, 0.026), (-0.200, 0.030), (-0.208, 0.014), (-0.190, 0.0), (-0.030, 0.0), (0.010, 0.008), (0.022, 0.0)]
BOOT = [(0.080, 0.026), (0.070, 0.150), (-0.052, 0.156), (-0.072, 0.112), (-0.140, 0.092), (-0.194, 0.066), (-0.200, 0.028)]


def standing():
    m = Person("SawmillOwner")
    legs = m.piece("Legs", (0, 0, 0.0))
    hips = (0.080, 0.140, (0.156, -0.094), (0.196, 0.008), (0.160, 0.116), 0.082, 0.146)
    loft(legs, [body_ring(0.790, [v if not isinstance(v, tuple) else (v[0] * 0.98, v[1]) for v in hips]), body_ring(0.930, hips), body_ring(0.965, hips)],
         lambda band, s: "OwnerTrousersWorn" if band == 1 else "OwnerTrousers", (None, "OwnerTrousers"))
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.150, -0.040, 17.0), ("R", -1.0, -0.136, 0.020, -14.0)):
        hip, knee, ankle = Vector((sx * 0.092, 0.006, 0.900)), Vector((sx * 0.114, fy * 0.6 - 0.018, 0.500)), Vector((fx, fy + 0.016, 0.120))
        d = (ankle - knee).normalized()
        prism(legs, hip, knee, (0.100, 0.100), (0.080, 0.082), "OwnerTrousers", extend=(0.0, 0.006), phase=0.5)
        prism(legs, knee + Vector((0, 0.002, 0.012)), ankle - d * 0.010, (0.079, 0.081), (0.076, 0.084), lambda band, s: "OwnerTrousersWorn" if s in (3, 4) else "OwnerTrousers", phase=0.5, caps=(None, DARK))
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, BOOT_SOLE, BOOT, 0.052, "OwnerBoot", "OwnerSole", 0.0)
    # the folding rule in the pocket on his right thigh
    slab(legs, kit._matrix((-0.186, -0.004, 0.735), (4, 3, 0)), [(-0.090, 0.007, 0.016, 0, 0), (0.090, 0.007, 0.016, 0, 0)], "OwnerWood", ("OwnerWood", "OwnerWood"))
    eyes = body(m, 0.0, {
        # his left thumb behind the strap, the other arm just hangs
        "L": ((0.312, 0.020, 1.116), (0.182, -0.196, 1.196), (-0.86, -0.18, 0.40), (0.35, -0.92, 0.18), (0, 0.1, 1), (46.0, 50.0)),
        "R": ((-0.292, 0.044, 1.100), (-0.290, -0.052, 0.842), (0.06, -0.24, -1.0), (-1.0, -0.10, 0.0), (0, -1, 0), (34.0, 40.0)),
    }, (3.0, 2.0, -6.0), more=True)
    m.finish(eyes, (0, -0.19, 1.28), 1.800, "sawmill_owner.glb")


def sitting():
    m = Person("SawmillOwnerSitting")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.105, 0.150, (0.180, -0.096), (0.224, 0.012), (0.182, 0.118), 0.090, 0.150)
    loft(seat, [body_ring(0.4485, [v if not isinstance(v, tuple) else (v[0] * 0.95, v[1]) for v in hips]), body_ring(0.560, hips), body_ring(0.585, hips)],
         lambda band, s: "OwnerTrousersWorn" if band == 1 else "OwnerTrousers", (None, "OwnerTrousers"))
    knees = {}
    for sx, knee, foot, yaw in ((1.0, (0.236, -0.420, 0.520), (0.262, -0.400), 16.0), (-1.0, (-0.222, -0.410, 0.520), (-0.214, -0.300), -11.0)):
        hip, knee = Vector((sx * 0.106, 0.0, 0.545)), Vector(knee)
        ankle = Vector((foot[0], foot[1] + 0.014, 0.120))
        knees[sx] = knee
        prism(seat, hip, knee, (0.110, 0.098), (0.084, 0.078), "OwnerTrousers", extend=(0.0, 0.034), blunt=(0.030, 0.68), caps=(None, "OwnerTrousersWorn"))
        prism(seat, knee + Vector((0, 0.012, -0.010)), ankle, (0.076, 0.074), (0.074, 0.080), "OwnerTrousers", phase=0.5, caps=(None, DARK))
        shoe(seat, foot[0], foot[1], yaw, BOOT_SOLE, BOOT, 0.052, "OwnerBoot", "OwnerSole", 0.0)
    eyes = body(m, -0.390, {
        "L": ((0.334, -0.060, 0.735), (0.250, -0.270, 0.648), (-0.10, -1.0, -0.20), (0.10, -0.20, 1.0), (-1, 0, 0), (16.0, 26.0)),
        "R": ((-0.340, -0.040, 0.742), (-0.226, -0.238, 0.652), (0.30, -1.0, -0.18), (-0.10, -0.20, 1.0), (1, 0, 0), (22.0, 34.0)),
    }, (2.0, -3.0, 5.0))
    m.finish(eyes, (0, -0.19, 0.89), 1.410, "sawmill_owner_sitting.glb")


write_materials()
standing()
sitting()
print("SAWMILL_PEOPLE_OK")
