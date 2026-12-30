"""Agneta Broman, 47, who looks after Fallåsskolan, and a pupil, 12, at a computer. Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_school_people.py

agneta.glb  Stands, the big ring of keys in her right hand, a thumb already on the next one. Origin on the
            floor between her shoes. The keys are a part of their own, Keys, with their pivot in her hand.
pupil.glb   Sits, cheek in one hand and the mouse in the other. Origin on the floor under the middle of a
            seat 0.45 high, at a table 0.72 high whose edge is 0.27 in front of it. Hangs in it as Zeb does.

Both face -Y, their left is +X. What says who Agneta is: the big ring of keys, and the trousers
with a pocket for everything. What does not fit: a necklace of wooden beads in the wrong order, made by
somebody in the first form, that she has not taken off since. Built as make_people_2.py builds the others.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_people_2.py builds its four when it is loaded. Only what it builds with is wanted.
_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, Face, Person, body_ring, cap_of_hair, chip, flap, hand, loft, prism, shoe, side_quad, skull_at, slab, upper_arm, vee  # noqa: E402
from make_friend import at, on_quad, orient, outline, oval, ring  # noqa: E402
kit.Model.export = _export

SCHOOL = {
    "AgnetaSkin": ("#C2937A", 0.62, SKIN),
    "AgnetaSkinRed": ("#B98670", 0.62, SKIN),
    "AgnetaLips": ("#9A5F54", 0.6, SKIN),
    "AgnetaHair": ("#7A5636", 0.92, HAIR),
    "AgnetaHairGrey": ("#94836E", 0.92, HAIR),
    "AgnetaFleece": ("#3F5A52", 0.98, CLOTH),
    "AgnetaFleeceDark": ("#2C413B", 0.98, CLOTH),
    "AgnetaShirt": ("#B08A3E", 0.92, CLOTH),
    "AgnetaTrousers": ("#4A4B4C", 0.9, CLOTH),
    "AgnetaTrousersPatch": ("#333435", 0.92, CLOTH),
    "AgnetaShoe": ("#5A4A3D", 0.75, PLAIN),
    "AgnetaSole": ("#B5AC97", 0.85, PLAIN),
    "AgnetaSteel": ("#8C8D8A", 0.4, {"dust": 0.0, "metallic": 0.8}),
    "AgnetaBrass": ("#9A7B3F", 0.45, {"dust": 0.0, "metallic": 0.7}),
    "BeadRed": ("#A8423A", 0.55, PLAIN), "BeadBlue": ("#4A6E96", 0.55, PLAIN), "BeadYellow": ("#C9A23C", 0.55, PLAIN), "BeadWood": ("#C09A66", 0.7, PLAIN),
    "PupilSkin": ("#D2A58C", 0.62, SKIN),
    "PupilSkinRed": ("#C28B78", 0.62, SKIN),
    "PupilHair": ("#B59B66", 0.92, HAIR),
    "PupilHairDark": ("#98804F", 0.92, HAIR),
    "PupilTop": ("#8C4148", 0.95, CLOTH),
    "PupilTopDark": ("#6C3036", 0.95, CLOTH),
    "PupilStripe": ("#C7BCA2", 0.92, CLOTH),
    "PupilJeans": ("#5A6E88", 0.92, CLOTH),
    "PupilJeansWorn": ("#8494A3", 0.92, CLOTH),
    "PupilShoe": ("#C6C1B4", 0.8, PLAIN),
    "PupilShoeSole": ("#8F8B80", 0.85, PLAIN),
    "PupilBand": ("#3E8A84", 0.8, PLAIN),
}
for _name, (_colour, _rough, _extra) in SCHOOL.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"


def write_materials():
    make_people_2.PEOPLE = SCHOOL
    make_people_2.write_materials()


SOLE = [(0.076, 0.0), (0.078, 0.028), (-0.040, 0.022), (-0.172, 0.026), (-0.186, 0.012), (-0.166, 0.0)]
UPPER = [(0.072, 0.024), (0.062, 0.088), (0.010, 0.096), (-0.040, 0.092), (-0.110, 0.060), (-0.166, 0.048), (-0.180, 0.024)]


def agneta():
    m = Person("Agneta")
    legs = m.piece("Legs", (0, 0, 0.0))
    hips = (0.078, 0.128, (0.150, -0.086), (0.188, 0.006), (0.152, 0.108), 0.078, 0.146)
    loft(legs, [body_ring(0.770, [v if not isinstance(v, tuple) else (v[0] * 0.97, v[1]) for v in hips]), body_ring(0.890, hips), body_ring(0.935, hips)], "AgnetaTrousers", (None, "AgnetaTrousers"))
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.096, 0.004, 9.0), ("R", -1.0, -0.150, -0.058, -21.0)):       # the weight is on her left leg
        hip, knee, ankle = Vector((sx * 0.086, 0.006, 0.870)), Vector((sx * 0.100 - (0.018 if sx < 0 else 0), fy * 0.6 - 0.016, 0.480)), Vector((fx, fy + 0.014, 0.100))
        d = (ankle - knee).normalized()
        prism(legs, hip, knee, (0.092, 0.094), (0.072, 0.074), "AgnetaTrousers", extend=(0.0, 0.006), phase=0.5)
        prism(legs, knee + Vector((0, 0.002, 0.012)), ankle + d * 0.012, (0.071, 0.073), (0.068, 0.076), "AgnetaTrousers", phase=0.5, caps=(None, DARK))
        # patches on the knees: half of the work is under something
        slab(legs, kit._matrix((knee.x, knee.y - 0.066, knee.z - 0.010), (4, 0, 0)), [(-0.085, 0.040, 0.007, 0, 0.004), (0.070, 0.044, 0.007, 0, 0)], "AgnetaTrousersPatch", ("AgnetaTrousersPatch", "AgnetaTrousersPatch"))
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, SOLE, UPPER, 0.044, "AgnetaShoe", "AgnetaSole", 0.0)
    # the pocket on her left thigh, with a torch and a screwdriver; one hanging pocket on her right, full
    slab(legs, kit._matrix((0.178, -0.010, 0.690), (2, 4, 4)), [(-0.085, 0.012, 0.050, 0, 0), (0.075, 0.014, 0.052, 0, 0)], "AgnetaTrousersPatch", ("AgnetaTrousersPatch", "AgnetaTrousersPatch"))
    prism(legs, (0.182, -0.034, 0.735), (0.186, -0.036, 0.812), (0.0125, 0.0125), (0.0150, 0.0150), "AgnetaFleeceDark", caps=(None, "AgnetaSteel"))
    prism(legs, (0.183, 0.012, 0.735), (0.188, 0.014, 0.826), (0.0090, 0.0090), (0.0105, 0.0105), "BeadRed", caps=(None, "BeadRed"))
    slab(legs, kit._matrix((-0.128, -0.104, 0.800), (-4, -3, -18)), [(-0.082, 0.050, 0.016, 0, 0.004), (0.060, 0.056, 0.012, 0, 0)], "AgnetaTrousersPatch", ("AgnetaTrousersPatch", "AgnetaTrousersPatch"))

    torso = m.piece("Torso", (0.0, 0.006, 0.925))
    rows = [
        (0.865, (0.086, 0.146, (0.162, -0.098), (0.198, 0.004), (0.160, 0.112), 0.080, 0.150), 0.000, 0.02),
        (0.950, (0.082, 0.140, (0.156, -0.096), (0.190, 0.004), (0.154, 0.108), 0.078, 0.140), 0.000, 0.01),
        (1.070, (0.074, 0.128, (0.136, -0.086), (0.160, 0.002), (0.138, 0.094), 0.072, 0.118), 0.000, 0.0),
        (1.225, (0.084, 0.162, (0.142, -0.098), (0.164, 0.006), (0.144, 0.096), 0.074, 0.126), 0.002, -0.01),
        (1.320, (0.066, 0.118, (0.134, -0.072), (0.164, 0.008), (0.148, 0.092), 0.078, 0.124), 0.002, -0.02),
        (1.385, (0.050, 0.084, (0.104, -0.054), (0.138, 0.012), (0.122, 0.078), 0.066, 0.106), 0.000, -0.02),
        (1.420, (0.042, 0.068, (0.062, -0.048), (0.074, 0.010), (0.064, 0.058), 0.038, 0.078), -0.004, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, s: "AgnetaFleeceDark" if band == 0 or (band in (3, 4, 5) and s in (2, 3, 7, 8)) else "AgnetaFleece", (DARK, "AgnetaFleeceDark"))
    # a waistcoat of fleece, open from the breast up; the shirt under it, and the zip
    vee(torso, tr, [(6, 0.040), (5, 0.046), (4, 0.040), (3, 0.55)], "AgnetaShirt", lift=0.004)
    for band in range(0, 3):
        a, b, c, d = side_quad(tr, band, 0)
        o = Vector((0, -0.003, 0))
        torso.poly([a.lerp(b, 0.47) + o, a.lerp(b, 0.53) + o, d.lerp(c, 0.53) + o, d.lerp(c, 0.47) + o], "AgnetaSteel")
    # the collar stands on one side and has folded on the other
    flap(torso, [Vector(p) for p in ((0.036, -0.086, 1.360), (0.056, -0.056, 1.408), (0.078, -0.012, 1.462), (0.060, -0.074, 1.446))], 0.008, "AgnetaFleeceDark")
    flap(torso, [Vector(p) for p in ((-0.034, -0.090, 1.358), (-0.058, -0.056, 1.412), (-0.108, -0.056, 1.398), (-0.082, -0.112, 1.346))], 0.008, "AgnetaFleeceDark")
    # the school's own badge, sewn on by herself, not quite level
    chip(torso, on_quad(*side_quad(tr, 3, 1), 0.52, 0.50, spin=5.0), 0.052, 0.036, 0.003, "PupilStripe")
    chip(torso, on_quad(*side_quad(tr, 3, 1), 0.52, 0.50, spin=5.0), 0.036, 0.008, 0.0045, "AgnetaFleeceDark")
    neck = Vector((0.0, -0.028, 1.474))
    prism(torso, (0, -0.004, 1.390), neck + Vector((0, -0.004, 0.030)), (0.052, 0.051), (0.049, 0.050), "AgnetaSkin")
    # the beads
    rng = random.Random(1)
    for k in range(11):
        t = math.pi * (k + 0.5) / 11
        p = Vector((0.066 * math.cos(t), -0.030 - 0.078 * math.sin(t) ** 0.8, 1.424 - 0.074 * math.sin(t) ** 2))
        r = 0.0105 if k % 4 else 0.0085
        slab(torso, Matrix.Translation(p), [(-r * 0.7, r, r, 0, 0), (r * 0.7, r, r, 0, 0)], ["BeadRed", "BeadYellow", "BeadWood", "BeadBlue", "BeadBlue", "BeadRed", "BeadWood"][rng.randrange(7)], ("BeadWood", "BeadWood"))

    pose = {
        # the left hand hangs with the thumb in a pocket, the right holds the ring out in front of her
        "L": ((0.262, 0.056, 1.092), (0.198, -0.040, 0.892), (-0.30, -0.42, -1.0), (1.0, -0.3, -0.2), (0.1, -1, 0), (30.0, 34.0)),
        "R": ((-0.236, 0.020, 1.082), (-0.118, -0.196, 1.092), (0.42, -1.0, 0.16), (-0.62, -0.30, 0.55), (0, -0.2, 1), (58.0, 62.0)),
    }
    grip = None
    for name, sx in (("L", 1.0), ("R", -1.0)):
        elbow, wrist, fingers, back, thumb, curl = pose[name]
        shoulder = Vector((sx * 0.154, 0.010, 1.346 - sx * 0.004))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.066, 0.056, "AgnetaShirt")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        # sleeves pushed up to below the elbow
        prism(fore, elbow - along * 0.004, elbow + along * 0.076, (0.056, 0.054), (0.051, 0.048), "AgnetaShirt", side=(0, 0, 1), phase=0.5, caps=("AgnetaShirt", "AgnetaShirt"))
        t = orient(along, (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)).to_3x3()
        rows_f = [(0.040, 0.043, 0.039), (0.120, 0.041, 0.036), ((wrist - elbow).length + 0.004, 0.0240, 0.0275)]
        loft(fore, [[elbow + along * z + t @ Vector((x, y, 0)) for x, y in oval(6, a, b, 0.5)] for z, a, b in rows_f], "AgnetaSkin", ("AgnetaSkin", None))
        if sx > 0:      # her watch, inside out: she reads it with her hands full
            prism(fore, wrist - along * 0.040, wrist - along * 0.022, (0.029, 0.031), (0.028, 0.030), "AgnetaFleeceDark", side=(0, 0, 1), phase=0.5, caps=("AgnetaFleeceDark", "AgnetaFleeceDark"))
        frame = hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "AgnetaSkin", wide=1.0, long=1.04, thick=1.12, curl=curl, knuckle="AgnetaSkinRed")
        if sx < 0:
            grip = at(frame, (0.004, -0.030, 0.066))
    # The ring: 9 cm across, and more keys than doors, of which she needs four.
    keys = m.piece("Keys", tuple(grip))
    keys.xform = Matrix.Translation(grip) @ kit._matrix((0, 0, -0.040), (0, 8, 40))
    path = [(0.044 * math.cos(t), 0.0, 0.044 * math.sin(t)) for t in [2 * math.pi * q / 10 for q in range(11)]]
    for a, b in zip(path[:-1], path[1:]):
        prism(keys, a, b, (0.0022, 0.0022), (0.0022, 0.0022), "AgnetaSteel", n=3)
    rng = random.Random(31)
    for k in range(12):
        t = math.radians(-90 + (k - 5.5) * 13.5)
        x, z = 0.044 * math.cos(t), 0.044 * math.sin(t)
        frame = Matrix.Translation((x, 0, z)) @ kit._matrix((0, 0, 0), (rng.uniform(-20, 20), -(math.degrees(t) + 90) * 0.55 + rng.uniform(-7, 7), rng.uniform(-60, 60)))
        long = rng.uniform(0.040, 0.066)
        metal = "AgnetaBrass" if rng.random() < 0.6 else "AgnetaSteel"
        slab(keys, frame, [(-0.022, 0.0095, 0.0016, 0, 0), (0.001, 0.0095, 0.0016, 0, 0)], metal, (metal, metal))
        for flip in (1, -1):
            blade = [frame @ Vector(p) for p in ((-0.0036, 0, -0.021), (-0.0032, 0, -0.022 - long * 0.62), (0.0040, 0, -0.020 - long * 0.62), (0.0036, 0, -0.021))]
            keys.poly([p + frame.to_3x3() @ Vector((0, -0.0010 * flip, 0)) for p in blade[::flip]], metal)
    # a tag that says what the smallest one opens
    slab(keys, kit._matrix((0.026, 0.004, -0.076), (6, -18, 30)), [(-0.022, 0.012, 0.002, 0, 0), (0.018, 0.012, 0.002, 0, 0)], "BeadYellow", ("BeadYellow", "BeadYellow"))
    keys.xform = Matrix.Identity(4)

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.102, 0.014, 2.0, -3.0, 6.0)
    face = Face(head, skull, [
        (-0.112, (0.020, 0.066, (0.036, -0.048), (0.046, 0.000), (0.042, 0.034), 0.024, 0.048)),
        (-0.080, (0.030, 0.083, (0.056, -0.052), (0.068, 0.002), (0.060, 0.050), 0.032, 0.070)),
        (-0.026, (0.030, 0.086, (0.070, -0.054), (0.077, 0.008), (0.069, 0.062), 0.036, 0.084)),
        (0.012, (0.036, 0.083, (0.063, -0.058), (0.075, 0.010), (0.069, 0.066), 0.038, 0.088)),
        (0.062, (0.036, 0.077, (0.056, -0.052), (0.071, 0.010), (0.064, 0.064), 0.036, 0.086)),
        (0.100, (0.026, 0.046, (0.042, -0.032), (0.054, 0.010), (0.048, 0.048), 0.028, 0.062)),
    ], lambda band, s: "AgnetaSkinRed" if band == 1 and s in (1, 9) else "AgnetaSkin")
    face.nose((0.001, 0.003, 0.018), (0.001, 0.030, -0.026), (0.016, 0.0, -0.034), (-0.015, 0.0, -0.034), "AgnetaSkin", "AgnetaSkinRed")
    for sx in (1, -1):
        face.put(0.0150, 0.0080, sx * 0.0290, 0.0080, DARK)
        face.put(0.0250, 0.0040, sx * 0.0295, 0.0145, "AgnetaSkin", spin=sx * -9, out=0.0045)
        face.put(0.0290, 0.0060, sx * 0.0310, 0.0300 + (0.0030 if sx > 0 else 0.0), "AgnetaHair", spin=sx * -4, out=0.0030)
        face.line(0.0022, 0.0230, sx * 0.0350, -0.0420, "AgnetaSkinRed", spin=sx * 18, out=0.0022)
        slab(head, kit._matrix((sx * 0.0785, 0.014, -0.008), (-8, 0, sx * 14)), [(-0.024, 0.004, 0.010, 0, 0), (0.020, 0.006, 0.013, 0, 0)], "AgnetaSkinRed", ("AgnetaSkinRed", None))
    # a mouth that is on its way to a joke, higher on one side
    face.put(0.0360, 0.0080, 0.001, -0.0570, "AgnetaLips", spin=-5)
    face.line(0.0380, 0.0018, 0.001, -0.0560, DARK, spin=-5)
    # thick hair with a fringe she cuts herself, tied behind with a pencil through it
    cut = outline(0.036, 0.090, (0.066, -0.060), (0.082, 0.010), (0.076, 0.072), 0.044, 0.100)
    hair = cap_of_hair(head, cut, (0.050, 0.030, 0.010, -0.016, -0.070, -0.084, -0.084, -0.066, 0.004, 0.044),
                       [ring(cut, 0.084, grow=1.05, shift=(0, 0.004), tilt=0.04), ring(cut, 0.128, grow=0.70, shift=(0.004, 0.012), tilt=0.08)],
                       lambda band, s: "AgnetaHairGrey" if s in (1, 8) and band == 1 else "AgnetaHair", "AgnetaHair")
    head.xform = skull
    tail = [(0.030, 0.086, 0.020, 0.014), (0.004, 0.106, 0.034, 0.026), (-0.060, 0.120, 0.036, 0.026), (-0.130, 0.112, 0.028, 0.020), (-0.176, 0.098, 0.012, 0.010)]
    loft(head, [[Vector((x + 0.003 * k, y + yy, z + 0.4 * yy)) for x, yy in oval(6, a, b)] for k, (z, y, a, b) in enumerate(tail)][::-1],
         lambda band, s: "AgnetaHairGrey" if s == 2 and band == 1 else "AgnetaHair", ("AgnetaHair", "AgnetaHair"))
    prism(head, (0.004, 0.098, 0.022), (0.004, 0.108, 0.004), (0.030, 0.024), (0.032, 0.026), "BeadBlue", n=6)
    prism(head, (-0.078, 0.104, 0.030), (0.074, 0.092, -0.002), (0.0038, 0.0038), (0.0034, 0.0034), "BeadYellow", n=4, caps=("BeadRed", "BeadWood"))
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.088, 0.009)), (0, -0.16, 1.22), 1.700, "agneta.glb")


def pupil():
    m = Person("Pupil")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.064, 0.104, (0.116, -0.066), (0.142, 0.000), (0.118, 0.082), 0.058, 0.102)
    loft(seat, [body_ring(0.4485, hips, dy=0.000), body_ring(0.565, hips, dy=0.004)], "PupilJeans")
    # one foot under her on the chair's bar, one hooked round its leg
    for sx, knee, ankle, yaw, pitch, floor in ((1.0, (0.112, -0.340, 0.515), (0.128, -0.300, 0.096), 14.0, 0.0, 0.0), (-1.0, (-0.128, -0.330, 0.512), (-0.168, -0.110, 0.150), -26.0, 30.0, 0.078)):
        hip, knee, ankle = Vector((sx * 0.070, -0.010, 0.515)), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.066, 0.062), (0.052, 0.050), extend=(0.026, 0.012), blunt=(0.026, 0.72),
              mat=lambda band, s: "PupilJeansWorn" if band == 1 and s in (0, 1, 2) else "PupilJeans", caps=(None, "PupilJeansWorn"))
        d = (ankle - knee).normalized()
        prism(seat, knee + Vector((0, 0.008, -0.006)), ankle + d * 0.018, (0.049, 0.049), (0.050, 0.056), "PupilJeans", phase=0.5, caps=("PupilJeans", DARK))
        shoe(seat, ankle.x, ankle.y, yaw, [(y * 0.92, z) for y, z in SOLE], [(y * 0.92, z * 0.92) for y, z in UPPER], 0.040, "PupilShoe", "PupilShoeSole", floor, pitch)
    torso = m.piece("Torso", (0, 0.020, 0.520))
    rows = [
        (0.500, (0.066, 0.108, (0.120, -0.070), (0.148, 0.000), (0.120, 0.086), 0.060, 0.106), 0.008, 0.0),
        (0.580, (0.066, 0.104, (0.118, -0.070), (0.142, 0.000), (0.118, 0.084), 0.060, 0.104), 0.012, 0.01),
        (0.690, (0.062, 0.098, (0.112, -0.066), (0.132, 0.000), (0.112, 0.080), 0.058, 0.102), 0.006, 0.03),
        (0.800, (0.060, 0.094, (0.114, -0.062), (0.138, 0.002), (0.120, 0.082), 0.062, 0.106), -0.030, 0.05),
        (0.880, (0.050, 0.078, (0.110, -0.050), (0.142, 0.006), (0.120, 0.080), 0.064, 0.104), -0.074, 0.06),
        (0.930, (0.038, 0.058, (0.078, -0.040), (0.108, 0.008), (0.088, 0.064), 0.050, 0.086), -0.106, 0.05),
        (0.958, (0.032, 0.050, (0.050, -0.036), (0.060, 0.004), (0.050, 0.042), 0.030, 0.058), -0.126, 0.0),
    ]
    tr = [body_ring(z, shape, dx=0.022 * max(0, (z - 0.6) / 0.36), dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, s: "PupilTopDark" if band == 0 else ("PupilStripe" if band == 3 else "PupilTop"), (DARK, "PupilTopDark"))
    neck = Vector((0.026, -0.176, 1.022))
    prism(torso, (0.022, -0.120, 0.930), neck + Vector((0.002, -0.010, 0.024)), (0.040, 0.040), (0.037, 0.038), "PupilSkin")
    # table 0.72: her left elbow stands on it and the head rests in the hand; the right hand has the mouse
    pose = {
        "L": ((0.190, -0.330, 0.762), (0.112, -0.262, 0.968), (-0.28, 0.20, 1.0), (0.75, -0.9, 0.1), (-0.5, -0.6, 0.6), (30.0, 40.0)),
        "R": ((-0.208, -0.230, 0.742), (-0.176, -0.420, 0.757), (0.05, -1.0, -0.10), (-0.10, 0.10, 1.0), (1, 0, 0), (14.0, 24.0)),
    }
    for name, sx in (("L", 1.0), ("R", -1.0)):
        elbow, wrist, fingers, back, thumb, curl = pose[name]
        shoulder = Vector((sx * 0.128 + 0.018, -0.074, 0.880 + sx * 0.010))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.050, 0.042, "PupilTop")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow - along * 0.010, wrist - along * 0.040, (0.042, 0.042), (0.036, 0.035), "PupilTop", side=(1, 0, 0) if abs(along.z) < 0.9 else (0, 1, 0), extend=(0.010, 0.0), caps=("PupilTop", "PupilTopDark"))
        prism(fore, wrist - along * 0.046, wrist + along * 0.004, (0.0215, 0.0235), (0.0195, 0.0220), "PupilSkin", side=(1, 0, 0) if abs(along.z) < 0.9 else (0, 1, 0))
        if sx < 0:
            prism(fore, wrist - along * 0.034, wrist - along * 0.022, (0.025, 0.027), (0.024, 0.026), "PupilBand", side=(1, 0, 0), caps=("PupilBand", "PupilBand"))
        hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "PupilSkin", wide=0.80, long=0.86, thick=0.86, curl=curl, knuckle="PupilSkinRed")

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.092, 0.024, 8.0, 13.0, 5.0)
    face = Face(head, skull, [
        (-0.100, (0.014, 0.068, (0.026, -0.050), (0.034, -0.004), (0.031, 0.030), 0.018, 0.040)),
        (-0.072, (0.024, 0.079, (0.046, -0.050), (0.058, 0.002), (0.052, 0.046), 0.028, 0.062)),
        (-0.024, (0.028, 0.080, (0.064, -0.052), (0.070, 0.008), (0.063, 0.060), 0.034, 0.080)),
        (0.012, (0.034, 0.080, (0.060, -0.056), (0.070, 0.010), (0.065, 0.064), 0.036, 0.086)),
        (0.062, (0.034, 0.074, (0.054, -0.050), (0.067, 0.010), (0.060, 0.062), 0.034, 0.084)),
        (0.098, (0.026, 0.044, (0.040, -0.030), (0.050, 0.010), (0.045, 0.046), 0.026, 0.060)),
    ], lambda band, s: "PupilSkinRed" if band == 1 and s in (1, 9) else "PupilSkin")
    face.nose((0.000, 0.002, 0.010), (0.000, 0.022, -0.022), (0.011, 0.0, -0.028), (-0.011, 0.0, -0.028), "PupilSkin", "PupilSkinRed")
    for sx in (1, -1):
        face.put(0.0155, 0.0085, sx * 0.0270, 0.0010, DARK)
        face.put(0.0240, 0.0035, sx * 0.0285, 0.0210, "PupilHairDark", spin=sx * 3, out=0.0025)
        slab(head, kit._matrix((sx * 0.0720, 0.014, -0.008), (-8, 0, sx * 14)), [(-0.021, 0.004, 0.009, 0, 0), (0.018, 0.005, 0.012, 0, 0)], "PupilSkinRed", ("PupilSkinRed", None))
    face.put(0.0260, 0.0070, 0.0, -0.0500, "PupilSkinRed", spin=2)
    face.line(0.0270, 0.0016, 0.0, -0.0495, DARK, spin=2)
    # fair hair to the shoulders, a parting that is not in the middle, tucked behind the ear on the right
    cut = outline(0.034, 0.084, (0.062, -0.058), (0.077, 0.010), (0.072, 0.070), 0.042, 0.096)
    cap_of_hair(head, cut, (0.062, 0.040, 0.020, -0.040, -0.086, -0.092, -0.092, -0.076, 0.012, 0.050),
                [ring(cut, 0.080, grow=1.04, shift=(0, 0.004), tilt=0.05), ring(cut, 0.122, grow=0.68, shift=(-0.010, 0.012), tilt=0.08)], lambda band, s: "PupilHairDark" if s in (4, 6) else "PupilHair", "PupilHair")
    head.xform = skull
    loft(head, [[Vector(p) for p in row] for row in (
        ((-0.070, 0.026, -0.060), (-0.040, 0.088, -0.060), (0.040, 0.090, -0.060), (0.082, 0.020, -0.060), (0.060, 0.040, -0.070), (-0.050, 0.044, -0.070)),
        ((-0.078, 0.036, -0.120), (-0.042, 0.092, -0.124), (0.040, 0.096, -0.124), (0.088, 0.016, -0.116), (0.062, 0.044, -0.120), (-0.054, 0.050, -0.120)),
        ((-0.070, 0.040, -0.190), (-0.036, 0.084, -0.206), (0.036, 0.088, -0.200), (0.082, 0.022, -0.176), (0.058, 0.050, -0.180), (-0.050, 0.052, -0.190)))][::-1],
         lambda band, s: "PupilHairDark" if s in (1, 4) else "PupilHair", ("PupilHairDark", None))
    # a slide that was a present
    slab(head, kit._matrix((-0.064, -0.030, 0.040), (0, -14, 20)), [(-0.004, 0.007, 0.020, 0, 0), (0.004, 0.006, 0.018, 0, 0)], "PupilBand", ("PupilBand", "PupilBand"))
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.14, 0.80), 1.220, "pupil.glb")


write_materials()
agneta()
pupil()
print("SCHOOL_PEOPLE_OK")
