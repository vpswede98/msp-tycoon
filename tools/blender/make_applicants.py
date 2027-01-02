"""The four who answer the note in the window: Malin Ek, 22, Kent-Ove Sjölund, 58, Dragan Ilić, 41, and Marita Åkerlund, 54.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_applicants.py

malin.glb     Thin, in a hooded top that was her brother's, headphones round her neck and the telephone in her hand.
              Black hair with green left at the ends. What does not fit: one lace is white and one is orange.
kent_ove.glb  Broad, a work jacket with the old firm's name cut off the back, a tool bag that goes where he goes.
              Reading glasses pushed up on a cap. What does not fit: a hand-knitted pink muffler, from his granddaughter.
dragan.glb    A leather jacket for the night, a tie because it is an interview, and a folder with papers held to his chest.
              What does not fit: a small red mitten sticks up out of his pocket.
marita.glb    Small and quick, a quilted waistcoat over a blouse with the sleeves turned up, a pen behind her ear, a hand on her hip.
              What does not fit: a lorry's ignition key on a red tag hangs from her pocket. The lorry is sold. Nobody asked for the key.

All stand with the origin on the floor between the shoes, face -Y, their left is +X. Built as make_school_people.py builds Agneta.

malin_sitting.glb, kent_ove_sitting.glb, dragan_sitting.glb, marita_sitting.glb
              The same four on a chair 0.45 high, with the origin on the floor under the middle of the seat. The telephone and the folder are not in
              their hands: they lie on the table, and are in make_applicant_things.py. Kent-Ove's bag stands on the floor by his right foot.
"""
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Face, Person, body_ring, cap_of_hair, chip, flap, hand, loft, prism, shoe, side_quad, skull_at, slab, upper_arm, vee  # noqa: E402
from make_friend import at, on_quad, orient, outline, oval, ring  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "MalinSkin": ("#D6AE98", 0.62, SKIN), "MalinSkinRed": ("#C79582", 0.62, SKIN), "MalinLips": ("#8E4C50", 0.55, SKIN),
    "MalinHair": ("#2A2726", 0.88, HAIR), "MalinHairGreen": ("#4F7A5A", 0.9, HAIR),
    "MalinHood": ("#5B4A5E", 0.96, CLOTH), "MalinHoodDark": ("#443748", 0.96, CLOTH), "MalinPrint": ("#C9BFA6", 0.85, PLAIN),
    "MalinJeans": ("#34383F", 0.92, CLOTH), "MalinJeansWorn": ("#555B63", 0.92, CLOTH),
    "MalinShoe": ("#3A3937", 0.85, PLAIN), "MalinSole": ("#C9C4B6", 0.85, PLAIN), "MalinLace": ("#D06A2A", 0.85, PLAIN),
    "MalinPhones": ("#262728", 0.5, PLAIN), "MalinPhone": ("#6F7577", 0.4, PLAIN),
    "KentSkin": ("#C4917A", 0.64, SKIN), "KentSkinRed": ("#B67A66", 0.64, SKIN), "KentLips": ("#9C6455", 0.64, SKIN),
    "KentHair": ("#9A968C", 0.92, HAIR), "KentJacket": ("#3F566B", 0.93, CLOTH), "KentJacketDark": ("#2E4051", 0.93, CLOTH), "KentShirt": ("#A49B84", 0.92, CLOTH),
    "KentTrousers": ("#4B463D", 0.93, CLOTH), "KentShoe": ("#38302A", 0.7, PLAIN), "KentSole": ("#25231F", 0.85, PLAIN),
    "KentMuffler": ("#C38A93", 0.98, WOOL), "KentCap": ("#5F6350", 0.95, CLOTH), "KentBag": ("#6A4A30", 0.75, PLAIN), "KentSteel": ("#8C8D8A", 0.4, {"dust": 0.0, "metallic": 0.8}),
    "KentYellow": ("#C99A33", 0.6, PLAIN),
    "DraganSkin": ("#BE8E72", 0.62, SKIN), "DraganSkinRed": ("#AF7C64", 0.62, SKIN), "DraganBeard": ("#7D6354", 0.85, SKIN), "DraganLips": ("#9A6455", 0.62, SKIN),
    "DraganHair": ("#33291F", 0.88, HAIR), "DraganHairGrey": ("#7B746A", 0.88, HAIR),
    "DraganLeather": ("#3B2E27", 0.52, {"dust": 0.1, "rough_var": 0.3}), "DraganLeatherDark": ("#2B211C", 0.55, PLAIN),
    "DraganShirt": ("#C9CCC6", 0.88, CLOTH), "DraganTie": ("#6B2F33", 0.8, CLOTH), "DraganTrousers": ("#3E4147", 0.92, CLOTH),
    "DraganShoe": ("#262220", 0.45, PLAIN), "DraganFolder": ("#8A9A6B", 0.8, PLAIN), "DraganPaper": ("#E4DECB", 0.9, PLAIN), "DraganMitten": ("#B03A32", 0.97, WOOL),
    "MaritaSkin": ("#D3A68C", 0.63, SKIN), "MaritaSkinRed": ("#C2907A", 0.63, SKIN), "MaritaLips": ("#9A5A50", 0.6, SKIN), "MaritaHair": ("#7C4634", 0.9, HAIR), "MaritaHairGrey": ("#9C8C80", 0.9, HAIR),
    "MaritaVest": ("#466260", 0.9, CLOTH), "MaritaVestDark": ("#364C4B", 0.92, CLOTH), "MaritaBlouse": ("#B9AFA2", 0.9, CLOTH), "MaritaBlouseDark": ("#9C9184", 0.92, CLOTH),
    "MaritaTrousers": ("#3D3A40", 0.92, CLOTH), "MaritaShoe": ("#4A3429", 0.6, PLAIN), "MaritaSole": ("#2A2622", 0.85, PLAIN),
    "MaritaPen": ("#3C5F86", 0.45, PLAIN), "MaritaTag": ("#A83B30", 0.7, PLAIN), "MaritaSteel": ("#90918E", 0.4, {"dust": 0.0, "metallic": 0.8}), "MaritaPaper": ("#DAD5C6", 0.9, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"
SOLE = [(0.076, 0.0), (0.078, 0.028), (-0.040, 0.022), (-0.172, 0.026), (-0.186, 0.012), (-0.166, 0.0)]
UPPER = [(0.072, 0.024), (0.062, 0.088), (0.010, 0.096), (-0.040, 0.092), (-0.110, 0.060), (-0.166, 0.048), (-0.180, 0.024)]


def wide(shape, x, y):
    """An outline made broader and deeper."""
    return tuple((v[0] * x, v[1] * y) if isinstance(v, tuple) else v * (y if i < 2 or i == 6 else x) for i, v in enumerate(shape))


def legs(m, s, feet, size, cloth, worn, shoe_mat, sole_mat, foot=1.0):
    """`s` is how tall they are against Agneta, `size` how thick their legs are against hers."""
    part = m.piece("Legs", (0, 0, 0))
    hips = wide((0.078, 0.128, (0.150, -0.086), (0.188, 0.006), (0.152, 0.108), 0.078, 0.146), size, size)
    loft(part, [body_ring(z * s, hips) for z in (0.770, 0.890, 0.935)], cloth, (None, cloth))
    for name, sx, fx, fy, yaw in feet:
        hip, knee, ankle = Vector((sx * 0.084 * size, 0.006, 0.870 * s)), Vector((sx * 0.086 * size + 0.25 * (fx - sx * 0.09), fy * 0.6 - 0.018, 0.480 * s)), Vector((fx, fy + 0.014, 0.100))
        d = (ankle - knee).normalized()
        prism(part, hip, knee, (0.092 * size, 0.094 * size), (0.070 * size, 0.072 * size), cloth, extend=(0.0, 0.006), phase=0.5)
        prism(part, knee + Vector((0, 0.002, 0.012)), ankle + d * 0.012, (0.069 * size, 0.071 * size), (0.066 * size, 0.074 * size),
              lambda band, side: worn if side in (3, 4) else cloth, phase=0.5, caps=(None, DARK))
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, [(y * foot, z) for y, z in SOLE], [(y * foot, z) for y, z in UPPER], 0.044 * foot, shoe_mat, sole_mat, 0.0)
    return part


def arm(m, name, shoulder, elbow, wrist, fingers, back, thumb, curl, cloth, cuff, skin, red, size=1.0, big=1.0):
    sx = 1.0 if name == "L" else -1.0
    shoulder, elbow, wrist = Vector(shoulder), Vector(elbow), Vector(wrist)
    upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.066 * size, 0.056 * size, cloth)
    fore = m.piece("Forearm" + name, elbow)
    along = (wrist - elbow).normalized()
    side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
    prism(fore, elbow - along * 0.004, wrist - along * 0.034, (0.056 * size, 0.054 * size), (0.044 * size, 0.042 * size), cloth, side=side, phase=0.5, extend=(0.008, 0), caps=(cloth, cuff))
    prism(fore, wrist - along * 0.052, wrist - along * 0.016, (0.0465 * size, 0.0445 * size), (0.0440 * size, 0.0425 * size), cuff, side=side, phase=0.5, caps=(cuff, DARK))
    prism(fore, wrist - along * 0.030, wrist + along * 0.004, (0.0260 * big, 0.0285 * big), (0.0240 * big, 0.0275 * big), skin, side=side, phase=0.5)
    return hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, skin, wide=big, long=1.02 * big, thick=1.10 * big, curl=curl, knuckle=red)


def head(m, neck, held, skin, red, lips, brow, scale=(1.0, 1.0), jaw=None, eye=0.0080, mouth=(0.0360, -0.0570, -3)):
    """The head from outlines, eyes, brows, ears and a mouth. Gives (piece, skull, face)."""
    part = m.piece("Head", neck)
    skull = skull_at(neck, 0.102, 0.014, *held)
    rows = [
        (-0.112, (0.022, 0.068, (0.038, -0.049), (0.047, 0.000), (0.042, 0.034), 0.026, 0.048)),
        (-0.080, (0.031, 0.083, (0.057, -0.052), (0.068, 0.002), (0.060, 0.050), 0.032, 0.070)),
        (-0.026, (0.030, 0.085, (0.069, -0.054), (0.076, 0.008), (0.069, 0.062), 0.036, 0.084)),
        (0.012, (0.036, 0.083, (0.063, -0.058), (0.075, 0.010), (0.069, 0.066), 0.038, 0.088)),
        (0.062, (0.036, 0.077, (0.056, -0.052), (0.071, 0.010), (0.064, 0.064), 0.036, 0.086)),
        (0.100, (0.026, 0.046, (0.042, -0.032), (0.054, 0.010), (0.048, 0.048), 0.028, 0.062)),
    ]
    face = Face(part, skull, [(z, wide(shape, scale[0] * (1.0 if jaw is None or z > -0.05 else jaw), scale[1])) for z, shape in rows],
                lambda band, s: red if band == 1 and s in (1, 9) else skin)
    for sx in (1, -1):
        face.put(0.0155, eye, sx * 0.0290, 0.0075, DARK)
        face.put(0.0285, 0.0062, sx * 0.0310, 0.0290 + (0.0025 if sx > 0 else 0.0), brow, spin=sx * -4, out=0.0030)
        slab(part, kit._matrix((sx * 0.0780 * scale[0], 0.014, -0.008), (-8, 0, sx * 14)), [(-0.024, 0.004, 0.010, 0, 0), (0.020, 0.006, 0.013, 0, 0)], red, (red, None))
    w, z, spin = mouth
    face.put(w, 0.0075, 0.001, z, lips, spin=spin)
    face.line(w + 0.001, 0.0018, 0.001, z + 0.001, DARK, spin=spin)
    return part, skull, face


def down(m, by, floor=0.4490):
    """What was built standing is let down to where it sits. A hem that would go through the seat lies on it."""
    for part in m.parts:
        for v in part.bm.verts:
            v.co.z = max(floor, v.co.z - by)
        if hasattr(part, "pivot"):
            part.pivot = (part.pivot[0], part.pivot[1], part.pivot[2] - by)


def seat(m, size, sides, cloth, worn, shoe_mat, sole_mat, foot=1.0):
    """Hips on a seat 0.45 high, pressed a centimetre into it, thighs, shins and shoes. `sides` is [name, side, knee, (foot x, y), yaw]."""
    part = m.piece("Seat", (0, 0, 0))
    hips = wide((0.090, 0.132, (0.162, -0.090), (0.196, 0.006), (0.160, 0.110), 0.080, 0.142), size, size)
    loft(part, [body_ring(z, hips) for z in (0.4485, 0.545, 0.600)], lambda band, side: worn if band == 0 and side in (3, 4, 5, 6) else cloth, (None, cloth))
    for name, sx, knee, (fx, fy), yaw in sides:
        hip, knee, ankle = Vector((sx * 0.092 * size, -0.010, 0.4400 + 0.096 * size)), Vector(knee), Vector((fx, fy + 0.014, 0.100))
        prism(part, hip, knee, (0.100 * size, 0.092 * size), (0.076 * size, 0.074 * size), cloth, extend=(0.0, 0.028), blunt=(0.026, 0.70), caps=(None, worn))
        prism(part, knee + Vector((0, 0.010, -0.008)), ankle, (0.070 * size, 0.070 * size), (0.066 * size, 0.074 * size), cloth, phase=0.5, caps=(None, DARK))
        shoe(part, fx, fy, yaw, [(y * foot, z) for y, z in SOLE], [(y * foot, z) for y, z in UPPER], 0.044 * foot, shoe_mat, sole_mat, 0.0)
    return part


def malin_laces(part, shoes):
    """One of each."""
    for x, y, yaw, mat in shoes:
        for k in range(3):
            slab(part, Matrix.Translation((x, y, 0)) @ kit._matrix((0, 0, 0), (0, 0, yaw)) @ kit._matrix((0, -0.030 - 0.026 * k, 0.095 - 0.013 * k), (62, 0, 0)), [(-0.004, 0.021, 0.004, 0, 0), (0.004, 0.021, 0.004, 0, 0)], mat, (mat, mat))


def malin_arms(m):
    arm(m, "L", (0.138, 0.006, 1.312), (0.218, 0.052, 1.066), (0.112, -0.128, 0.944), (-0.70, -0.60, -0.20), (0.30, -0.70, 0.60), (0, 0, 1), (26, 30), "MalinHood", "MalinHoodDark", "MalinSkin", "MalinSkinRed", 0.86, 0.88)
    f = arm(m, "R", (-0.138, 0.006, 1.318), (-0.222, -0.010, 1.074), (-0.106, -0.214, 1.082), (0.34, -0.80, 0.52), (-0.66, -0.40, -0.50), (0.2, -0.1, 1), (44, 52), "MalinHood", "MalinHoodDark", "MalinSkin", "MalinSkinRed", 0.86, 0.88)
    slab(m.parts[-1] if m.parts[-1].name == "HandR" else [p for p in m.parts if p.name == "HandR"][0], f @ kit._matrix((0.004, -0.028, 0.076), (0, 0, 4)), [(-0.046, 0.022, 0.007, 0, 0), (0.050, 0.022, 0.007, 0, 0)], "MalinPhone", ("MalinPhone", "MalinPhone"))


def malin(sits=False):
    m = Person("MalinSitting" if sits else "Malin")
    s = 0.985
    if not sits:
        malin_laces(legs(m, s, (("L", 1.0, 0.074, 0.010, 4.0), ("R", -1.0, -0.128, -0.036, -30.0)), 0.80, "MalinJeans", "MalinJeansWorn", "MalinShoe", "MalinSole", 0.93),
                    ((0.074, 0.010, 4.0, "MalinPrint"), (-0.128, -0.036, -30.0, "MalinLace")))
    torso = m.piece("Torso", (0.0, 0.006, 0.915))
    rows = [
        (0.800, (0.090, 0.138, (0.164, -0.100), (0.196, 0.002), (0.164, 0.110), 0.080, 0.142), 0.000, 0.03),
        (0.850, (0.094, 0.146, (0.172, -0.104), (0.204, 0.002), (0.170, 0.114), 0.082, 0.146), 0.000, 0.03),
        (1.010, (0.080, 0.130, (0.150, -0.092), (0.178, 0.002), (0.150, 0.100), 0.074, 0.126), 0.004, 0.02),
        (1.190, (0.080, 0.132, (0.142, -0.092), (0.166, 0.006), (0.144, 0.098), 0.074, 0.128), 0.010, 0.0),
        (1.290, (0.064, 0.104, (0.130, -0.070), (0.158, 0.008), (0.142, 0.092), 0.076, 0.126), 0.004, -0.02),
        (1.350, (0.050, 0.080, (0.098, -0.054), (0.128, 0.012), (0.114, 0.078), 0.064, 0.108), -0.006, -0.02),
        (1.385, (0.044, 0.070, (0.064, -0.048), (0.076, 0.010), (0.066, 0.060), 0.040, 0.080), -0.014, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "MalinHoodDark" if band == 0 else "MalinHood", (DARK, "MalinHoodDark"))
    # the pouch in front, and a print that has been washed for years
    slab(torso, kit._matrix((0.0, -0.126, 0.930), (-4, 0, 0)), [(-0.075, 0.120, 0.016, 0, 0.006), (0.070, 0.086, 0.014, 0, 0)], "MalinHoodDark", ("MalinHoodDark", "MalinHoodDark"))
    chip(torso, on_quad(*side_quad(tr, 3, 0), 0.50, 0.44, spin=-2.0), 0.100, 0.018, 0.003, "MalinPrint")
    chip(torso, on_quad(*side_quad(tr, 2, 0), 0.46, 0.88, spin=-2.0), 0.064, 0.014, 0.003, "MalinPrint")
    neck = Vector((0.0, -0.044, 1.438))
    prism(torso, (0, -0.016, 1.350), neck + Vector((0, -0.004, 0.030)), (0.044, 0.043), (0.041, 0.042), "MalinSkin")
    # the hood lies on her back, and stands up round the neck
    loft(torso, [[Vector(p) for p in row] for row in (
        ((-0.112, 0.020, 1.340), (0.0, 0.052, 1.330), (0.112, 0.020, 1.340), (0.094, 0.130, 1.260), (0.0, 0.158, 1.210), (-0.094, 0.130, 1.260)),
        ((-0.096, -0.016, 1.412), (0.0, 0.050, 1.416), (0.092, -0.014, 1.404), (0.098, 0.126, 1.360), (0.0, 0.170, 1.330), (-0.100, 0.122, 1.366)))],
         "MalinHood", ("MalinHoodDark", "MalinHoodDark"))
    for sx, low in ((1, 1.205), (-1, 1.170)):
        prism(torso, (sx * 0.036, -0.092, 1.362), (sx * 0.044, -0.150, low), (0.0040, 0.0040), (0.0040, 0.0040), "MalinPrint", n=4, caps=(None, "MalinPrint"))
    # headphones round the neck, always
    for sx in (1, -1):
        prism(torso, (sx * 0.050, -0.092, 1.408), (sx * 0.074, -0.106, 1.398), (0.036, 0.032), (0.034, 0.030), "MalinPhones", n=6, caps=("MalinPhones", "MalinPhones"))
        prism(torso, (sx * 0.074, -0.080, 1.420), (sx * 0.050, 0.044, 1.436), (0.0055, 0.0055), (0.0055, 0.0055), "MalinPhones", n=4)
    prism(torso, (0.050, 0.044, 1.436), (-0.050, 0.044, 1.436), (0.0055, 0.0055), (0.0055, 0.0055), "MalinPhones", n=4, extend=(0.004, 0.004))
    if not sits:
        malin_arms(m)
    h, skull, face = head(m, neck, (4.0, 5.0, -8.0), "MalinSkin", "MalinSkinRed", "MalinLips", "MalinHair", (0.93, 0.96), 0.90, 0.0095, (0.0300, -0.0560, 2))
    face.nose((0.001, 0.002, 0.012), (0.001, 0.022, -0.024), (0.012, 0.0, -0.031), (-0.012, 0.0, -0.031), "MalinSkin", "MalinSkinRed")
    # short on one side and long on the other: she cut it herself, and stopped
    cut = outline(0.034, 0.088, (0.064, -0.059), (0.078, 0.010), (0.072, 0.070), 0.042, 0.096)
    cap_of_hair(h, cut, (0.034, 0.052, 0.024, -0.030, -0.070, -0.084, -0.084, -0.076, -0.056, 0.004),
                [ring(cut, 0.082, grow=1.05, shift=(0, 0.004), tilt=0.05), ring(cut, 0.124, grow=0.70, shift=(-0.010, 0.012), tilt=0.10)], "MalinHair", "MalinHair")
    h.xform = skull
    loft(h, [[Vector(p) for p in row] for row in (
        ((-0.078, -0.050, 0.020), (-0.086, 0.010, 0.020), (-0.070, 0.070, 0.010), (-0.058, 0.060, 0.010), (-0.070, 0.006, 0.020), (-0.060, -0.056, 0.020)),
        ((-0.084, -0.052, -0.060), (-0.092, 0.010, -0.066), (-0.074, 0.076, -0.076), (-0.058, 0.064, -0.076), (-0.076, 0.006, -0.066), (-0.066, -0.054, -0.060)),
        ((-0.078, -0.058, -0.120), (-0.088, 0.004, -0.134), (-0.070, 0.068, -0.140), (-0.058, 0.058, -0.140), (-0.074, 0.002, -0.134), (-0.064, -0.056, -0.120)))][::-1],
         lambda band, side: "MalinHairGreen" if band == 0 else "MalinHair", ("MalinHairGreen", None))
    h.xform = Matrix.Identity(4)
    if not sits:
        m.finish(at(skull, (0.0, -0.084, 0.008)), (0, -0.16, 1.18), 1.665, "malin.glb")
        return
    # On the front of the chair, one foot under it, hands between her knees: she can be up and gone in a second.
    by = 0.365
    down(m, by)
    malin_laces(seat(m, 0.80, (("L", 1.0, (0.118, -0.392, 0.498), (0.142, -0.430), 9.0), ("R", -1.0, (-0.088, -0.398, 0.480), (-0.070, -0.196), -12.0)), "MalinJeans", "MalinJeansWorn", "MalinShoe", "MalinSole", 0.93),
                ((0.142, -0.430, 9.0, "MalinPrint"), (-0.070, -0.196, -12.0, "MalinLace")))
    arm(m, "L", (0.138, 0.006, 0.947), (0.204, 0.000, 0.694), (0.074, -0.182, 0.622), (-0.42, -0.86, -0.16), (0.24, -0.20, 1.0), (-0.6, 0.4, 0.2), (18, 30), "MalinHood", "MalinHoodDark", "MalinSkin", "MalinSkinRed", 0.86, 0.88)
    arm(m, "R", (-0.138, 0.006, 0.953), (-0.212, -0.012, 0.702), (-0.060, -0.182, 0.650), (0.50, -0.82, -0.14), (-0.22, -0.18, 1.0), (0.6, 0.4, 0.2), (22, 34), "MalinHood", "MalinHoodDark", "MalinSkin", "MalinSkinRed", 0.86, 0.88)
    m.finish(at(skull, (0.0, -0.084, 0.008)) - Vector((0, 0, by)), (0, -0.16, 1.18 - by), 1.665 - by, "malin_sitting.glb")


def kent_bag(bag, c):
    """A tool bag, `c` over the floor by as much as it is lifted."""
    for y in (-0.090, 0.066):
        prism(bag, c + Vector((0, y * 0.55, 0.756)), c + Vector((0, y, 0.560)), (0.0075, 0.0060), (0.0085, 0.0060), "KentBag", n=4)
    prism(bag, c + Vector((0, -0.054, 0.757)), c + Vector((0, 0.040, 0.757)), (0.010, 0.010), (0.010, 0.010), "KentBag", n=5, side=(1, 0, 0), extend=(0.004, 0.004), caps=("KentBag", "KentBag"))
    loft(bag, [[c + Vector((x * w, y * d - 0.010, z)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in ((0.330, 0.072, 0.180), (0.352, 0.080, 0.192), (0.500, 0.074, 0.186), (0.566, 0.030, 0.176))], "KentBag", ("KentBag", "KentBag"))
    slab(bag, Matrix.Translation(c + Vector((-0.076, -0.010, 0.500))) @ kit._matrix((0, 0, 0), (0, 14, 0)), [(-0.022, 0.004, 0.022, 0, 0), (0.022, 0.004, 0.022, 0, 0)], "KentSteel", ("KentSteel", "KentSteel"))
    prism(bag, c + Vector((0.010, -0.110, 0.540)), c + Vector((0.016, -0.140, 0.622)), (0.011, 0.011), (0.013, 0.013), "KentYellow", n=6, caps=(None, "KentYellow"))


def kent_ove(sits=False):
    m = Person("KentOveSitting" if sits else "KentOve")
    s = 1.04
    if not sits:
        legs(m, s, (("L", 1.0, 0.124, 0.004, 12.0), ("R", -1.0, -0.126, -0.006, -10.0)), 1.12, "KentTrousers", "KentTrousers", "KentShoe", "KentSole", 1.08)
    torso = m.piece("Torso", (0.0, 0.006, 0.965))
    rows = [
        (0.850, (0.108, 0.178, (0.196, -0.128), (0.226, 0.002), (0.188, 0.126), 0.092, 0.158), 0.000, 0.0),
        (0.900, (0.108, 0.196, (0.200, -0.136), (0.228, 0.002), (0.190, 0.126), 0.092, 0.156), 0.000, 0.0),
        (1.060, (0.106, 0.216, (0.196, -0.142), (0.220, 0.004), (0.182, 0.122), 0.088, 0.150), 0.000, 0.0),
        (1.280, (0.096, 0.172, (0.182, -0.112), (0.212, 0.008), (0.182, 0.114), 0.088, 0.146), 0.006, 0.01),
        (1.390, (0.072, 0.120, (0.164, -0.078), (0.206, 0.010), (0.180, 0.106), 0.088, 0.142), 0.004, 0.01),
        (1.455, (0.054, 0.088, (0.118, -0.058), (0.156, 0.014), (0.138, 0.090), 0.074, 0.120), -0.002, 0.0),
        (1.490, (0.048, 0.076, (0.072, -0.052), (0.086, 0.010), (0.076, 0.066), 0.046, 0.088), -0.010, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "KentJacketDark" if band == 0 or (band >= 4 and side in (1, 2, 8, 9, 3, 7)) else "KentJacket", (DARK, "KentJacketDark"))
    # open at the top, and the row of press studs
    vee(torso, tr, [(6, 0.040), (5, 0.044), (4, 0.032), (4, 0.55)], "KentShirt", lift=0.004)
    for band, up in ((1, 0.3), (2, 0.15), (2, 0.60)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.56, up), 0.013, 0.013, 0.004, "KentSteel")
    # breast pocket: a folding rule and two pens
    pocket = on_quad(*side_quad(tr, 3, 1), 0.50, 0.30, spin=2.0)
    chip(torso, pocket, 0.088, 0.086, 0.010, "KentJacketDark")
    for x, w, high, mat in ((-0.022, 0.018, 0.070, "KentYellow"), (0.010, 0.008, 0.062, "KentSteel"), (0.026, 0.008, 0.056, "KentCap")):
        chip(torso, pocket @ Matrix.Translation((x, 0, 0.030)), w, high, 0.008, mat)
    # where a badge has been: the cloth is darker there
    chip(torso, on_quad(*side_quad(tr, 3, 8), 0.46, 0.40, spin=-1.0), 0.078, 0.030, 0.0025, "KentJacketDark")
    neck = Vector((0.0, -0.040, 1.548))
    prism(torso, (0, -0.012, 1.460), neck + Vector((0, -0.004, 0.030)), (0.062, 0.060), (0.058, 0.060), "KentSkin")
    # the muffler: once round, and one end down
    wool = [ring(outline(0.052, 0.088, (0.082, -0.062), (0.098, 0.004), (0.086, 0.076), 0.050, 0.094), 1.462 + z, grow=g, shift=(0, -0.010), tilt=0.12) for z, g in ((0.0, 0.92), (0.018, 1.06), (0.042, 1.04), (0.056, 0.88))]
    loft(torso, wool, "KentMuffler", ("KentMuffler", "KentMuffler"))
    slab(torso, kit._matrix((0.046, -0.142, 1.372), (-12, 0, 5)), [(-0.118, 0.034, 0.009, 0.008, 0.0), (0.0, 0.031, 0.011, 0, 0), (0.095, 0.026, 0.013, -0.006, 0.016)], "KentMuffler", ("KentMuffler", "KentMuffler"))
    if not sits:
        arm(m, "L", (0.188, 0.010, 1.412), (0.290, 0.044, 1.142), (0.258, -0.066, 0.908), (-0.10, -0.22, -1.0), (1.0, -0.2, -0.1), (0, -1, 0), (22, 30), "KentJacket", "KentJacketDark", "KentSkin", "KentSkinRed", 1.16, 1.14)
        arm(m, "R", (-0.188, 0.010, 1.408), (-0.276, 0.040, 1.130), (-0.276, -0.012, 0.866), (0.02, -0.06, -1.0), (-1.0, -0.1, 0.0), (0, -1, 0), (62, 80), "KentJacket", "KentJacketDark", "KentSkin", "KentSkinRed", 1.16, 1.14)
        # the bag hangs in his right hand, and goes with it
        kent_bag([p for p in m.parts if p.name == "HandR"][0], Vector((-0.282, -0.012, 0.0)))
    h, skull, face = head(m, neck, (3.0, -2.0, 4.0), "KentSkin", "KentSkinRed", "KentLips", "KentHair", (1.08, 1.04), 1.10, 0.0070, (0.0400, -0.0640, 0))
    face.nose((0.001, 0.003, 0.014), (0.001, 0.034, -0.026), (0.021, 0.0, -0.036), (-0.020, 0.0, -0.036), "KentSkin", "KentSkinRed")
    # moustache, clipped straight
    face.put(0.0560, 0.0150, 0.001, -0.0470, "KentHair", spin=1, out=0.0070)
    for sx in (1, -1):
        face.put(0.0260, 0.0045, sx * 0.0300, 0.0150, "KentSkin", spin=sx * -8, out=0.0045)
        face.line(0.0240, 0.0020, sx * 0.0310, -0.0070, "KentSkinRed", spin=sx * 10, out=0.0024)
    cut = outline(0.040, 0.094, (0.072, -0.062), (0.088, 0.010), (0.082, 0.074), 0.048, 0.100)
    cap_of_hair(h, cut, (0.050, 0.050, 0.030, -0.010, -0.050, -0.064, -0.064, -0.046, -0.004, 0.030), [ring(cut, 0.060, grow=1.01, shift=(0, 0.004))], "KentHair", "KentHair")
    h.xform = skull
    lid = outline(0.044, 0.100, (0.078, -0.068), (0.095, 0.010), (0.088, 0.080), 0.050, 0.108)
    loft(h, [ring(lid, z, grow=g, shift=(0, 0.004), tilt=0.05) for z, g in ((0.044, 0.99), (0.066, 1.03), (0.104, 0.98), (0.130, 0.66))], "KentCap", ("KentCap", "KentCap"))
    slab(h, kit._matrix((0, -0.118, 0.046), (80, 0, 0)), [(-0.028, 0.050, 0.004, 0, 0), (0.026, 0.066, 0.004, 0, 0)], "KentCap", ("KentCap", "KentCap"))
    # the glasses are up there, and he will look for them
    for sx in (1, -1):
        chip(h, kit._matrix((sx * 0.033, -0.106, 0.086), (-14, 0, 0)), 0.046, 0.026, 0.004, "KentSteel")
        chip(h, kit._matrix((sx * 0.033, -0.107, 0.086), (-14, 0, 0)), 0.038, 0.018, 0.0052, "KentJacketDark")
        prism(h, (sx * 0.056, -0.102, 0.090), (sx * 0.094, 0.010, 0.082), (0.0028, 0.0028), (0.0028, 0.0028), "KentSteel", n=3)
    h.xform = Matrix.Identity(4)
    if not sits:
        m.finish(at(skull, (0.0, -0.090, 0.008)), (0, -0.22, 1.24), 1.790, "kent_ove.glb")
        return
    # All the way back in the chair, both feet on the floor and a hand on each knee, as in a waiting room.
    by = 0.400
    down(m, by)
    low = seat(m, 1.12, (("L", 1.0, (0.186, -0.408, 0.520), (0.204, -0.418), 13.0), ("R", -1.0, (-0.172, -0.404, 0.520), (-0.184, -0.396), -10.0)), "KentTrousers", "KentTrousers", "KentShoe", "KentSole", 1.08)
    kent_bag(low, Vector((-0.412, -0.150, -0.330)))
    arm(m, "L", (0.188, 0.010, 1.012), (0.282, -0.050, 0.746), (0.192, -0.276, 0.662), (-0.14, -0.96, -0.26), (0.12, -0.26, 0.96), (-1, 0, 0), (20, 34), "KentJacket", "KentJacketDark", "KentSkin", "KentSkinRed", 1.16, 1.14)
    arm(m, "R", (-0.188, 0.010, 1.008), (-0.276, -0.036, 0.738), (-0.176, -0.262, 0.664), (0.20, -0.94, -0.28), (-0.12, -0.28, 0.95), (1, 0, 0), (26, 38), "KentJacket", "KentJacketDark", "KentSkin", "KentSkinRed", 1.16, 1.14)
    m.finish(at(skull, (0.0, -0.090, 0.008)) - Vector((0, 0, by)), (0, -0.22, 1.24 - by), 1.790 - by, "kent_ove_sitting.glb")


def dragan(sits=False):
    m = Person("DraganSitting" if sits else "Dragan")
    s = 1.05
    if not sits:
        legs(m, s, (("L", 1.0, 0.098, -0.030, 13.0), ("R", -1.0, -0.106, 0.010, -7.0)), 0.96, "DraganTrousers", "DraganTrousers", "DraganShoe", "DraganShoe", 1.04)
    torso = m.piece("Torso", (0.0, 0.006, 0.975))
    rows = [
        (0.915, (0.086, 0.136, (0.158, -0.098), (0.188, 0.002), (0.160, 0.110), 0.078, 0.140), 0.000, 0.0),
        (0.960, (0.090, 0.144, (0.166, -0.102), (0.196, 0.002), (0.166, 0.112), 0.080, 0.142), 0.000, 0.0),
        (1.120, (0.084, 0.144, (0.160, -0.100), (0.188, 0.004), (0.158, 0.104), 0.076, 0.130), 0.000, 0.0),
        (1.300, (0.084, 0.144, (0.168, -0.098), (0.198, 0.008), (0.170, 0.106), 0.082, 0.136), 0.004, 0.01),
        (1.400, (0.066, 0.108, (0.154, -0.072), (0.192, 0.010), (0.168, 0.100), 0.084, 0.134), 0.002, 0.01),
        (1.462, (0.050, 0.082, (0.110, -0.054), (0.146, 0.014), (0.128, 0.084), 0.070, 0.114), -0.002, 0.0),
        (1.496, (0.044, 0.070, (0.066, -0.050), (0.078, 0.010), (0.070, 0.062), 0.042, 0.082), -0.008, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "DraganLeatherDark" if band == 0 or (band == 2 and side in (2, 7)) else "DraganLeather", (DARK, "DraganShirt"))
    vee(torso, tr, [(6, 0.044), (5, 0.050), (4, 0.052), (3, 0.040), (2, 0.55)], "DraganShirt", lift=0.004)
    for sx in (1, -1):      # lapels
        flap(torso, [Vector(p) for p in ((sx * 0.048, -0.086, 1.470), (sx * 0.092, -0.070, 1.452), (sx * 0.098, -0.110, 1.340), (sx * 0.030, -0.146, 1.250))], 0.007, "DraganLeatherDark")
        flap(torso, [Vector(p) for p in ((sx * 0.006, -0.084, 1.500), (sx * 0.052, -0.060, 1.522), (sx * 0.062, -0.086, 1.474), (sx * 0.026, -0.112, 1.446))], 0.006, "DraganShirt")
    # the tie, tied once, long ago, and pulled over his head since
    slab(torso, kit._matrix((0.002, -0.106, 1.462), (-16, 0, 3)), [(-0.020, 0.012, 0.009, 0, 0), (0.016, 0.019, 0.011, 0, 0)], "DraganTie", ("DraganTie", "DraganTie"))
    slab(torso, kit._matrix((0.006, -0.144, 1.352), (-13, 0, 2)), [(-0.105, 0.028, 0.004, 0.004, 0.0), (0.095, 0.014, 0.005, 0, 0.004)], "DraganTie", ("DraganTie", "DraganTie"))
    # what his son forgot in the car
    slab(torso, kit._matrix((-0.166, -0.092, 1.046), (-8, -14, -38)), [(-0.030, 0.026, 0.010, 0, 0), (0.024, 0.024, 0.010, 0, 0), (0.046, 0.014, 0.007, 0, 0)], "DraganMitten", (None, "DraganMitten"))
    chip(torso, kit._matrix((-0.162, -0.100, 1.004), (-4, 0, -36)), 0.092, 0.070, 0.008, "DraganLeatherDark")
    neck = Vector((0.0, -0.034, 1.556))
    prism(torso, (0, -0.010, 1.466), neck + Vector((0, -0.004, 0.030)), (0.055, 0.054), (0.051, 0.053), "DraganSkin")
    if not sits:
        arm(m, "L", (0.176, 0.010, 1.424), (0.256, -0.002, 1.150), (0.090, -0.206, 1.140), (-0.98, -0.20, 0.10), (0.16, -1.0, 0.10), (0, 0, 1), (14, 20), "DraganLeather", "DraganLeatherDark", "DraganSkin", "DraganSkinRed", 1.04, 1.06)
        folder = [p for p in m.parts if p.name == "HandL"][0]
        slab(folder, kit._matrix((0.004, -0.182, 1.170), (0, -5, 2)), [(-0.156, 0.112, 0.006, 0, 0), (0.156, 0.112, 0.006, 0, 0)], "DraganFolder", ("DraganFolder", "DraganFolder"))
        slab(folder, kit._matrix((-0.004, -0.180, 1.188), (0, -3, 2)), [(-0.150, 0.104, 0.003, 0, 0), (0.150, 0.104, 0.003, 0, 0)], "DraganPaper", ("DraganPaper", "DraganPaper"))
        arm(m, "R", (-0.176, 0.010, 1.420), (-0.250, 0.052, 1.156), (-0.226, -0.044, 0.918), (0.06, -0.24, -1.0), (-1.0, -0.2, 0.0), (0, -1, 0), (24, 34), "DraganLeather", "DraganLeatherDark", "DraganSkin", "DraganSkinRed", 1.04, 1.06)
    h, skull, face = head(m, neck, (0.0, 2.0, 3.0), "DraganSkin", "DraganSkinRed", "DraganLips", "DraganHair", (1.0, 1.02), 1.06, 0.0080, (0.0360, -0.0600, 1))
    face.nose((0.001, 0.005, 0.018), (0.001, 0.036, -0.022), (0.016, 0.0, -0.034), (-0.016, 0.0, -0.034), "DraganSkin", "DraganSkinRed")
    # he shaved this morning, and it is evening
    face.line(0.0640, 0.0200, 0.0, -0.0860, "DraganBeard", out=0.0020)
    face.line(0.0480, 0.0090, 0.0, -0.0450, "DraganBeard", out=0.0020)
    for sx in (1, -1):
        face.put(0.0310, 0.0085, sx * 0.0310, 0.0290, "DraganHair", spin=sx * 3, out=0.0042)
        face.line(0.0230, 0.0020, sx * 0.0300, -0.0040, "DraganSkinRed", spin=sx * 6, out=0.0024)
    cut = outline(0.038, 0.092, (0.067, -0.060), (0.081, 0.010), (0.075, 0.072), 0.044, 0.098)
    cap_of_hair(h, cut, (0.072, 0.074, 0.058, 0.004, -0.040, -0.062, -0.062, -0.038, 0.008, 0.060),
                [ring(cut, 0.090, grow=1.03, shift=(0, 0.004), tilt=0.02), ring(cut, 0.122, grow=0.74, shift=(0.006, 0.008), tilt=0.04)],
                lambda band, side: "DraganHairGrey" if band == 0 and side in (3, 7) else "DraganHair", "DraganHair")
    if not sits:
        m.finish(at(skull, (0.0, -0.088, 0.008)), (0, -0.20, 1.26), 1.785, "dragan.glb")
        return
    # Straight in the back and not leaning on it: he has sat in front of offices before.
    by = 0.398
    down(m, by)
    seat(m, 0.96, (("L", 1.0, (0.122, -0.412, 0.520), (0.126, -0.400), 7.0), ("R", -1.0, (-0.126, -0.408, 0.520), (-0.134, -0.420), -9.0)), "DraganTrousers", "DraganTrousers", "DraganShoe", "DraganShoe", 1.04)
    arm(m, "L", (0.176, 0.010, 1.026), (0.258, 0.004, 0.752), (0.118, -0.204, 0.660), (-0.34, -0.92, -0.18), (0.20, -0.20, 0.96), (-0.8, 0.3, 0.2), (18, 28), "DraganLeather", "DraganLeatherDark", "DraganSkin", "DraganSkinRed", 1.04, 1.06)
    arm(m, "R", (-0.176, 0.010, 1.022), (-0.254, 0.006, 0.748), (-0.134, -0.212, 0.656), (0.28, -0.94, -0.20), (-0.18, -0.20, 0.96), (0.8, 0.3, 0.2), (20, 30), "DraganLeather", "DraganLeatherDark", "DraganSkin", "DraganSkinRed", 1.04, 1.06)
    m.finish(at(skull, (0.0, -0.088, 0.008)) - Vector((0, 0, by)), (0, -0.20, 1.26 - by), 1.785 - by, "dragan_sitting.glb")


def marita(sits=False):
    m = Person("MaritaSitting" if sits else "Marita")
    s = 0.965
    if not sits:
        legs(m, s, (("L", 1.0, 0.088, -0.034, 8.0), ("R", -1.0, -0.104, 0.022, -20.0)), 0.97, "MaritaTrousers", "MaritaTrousers", "MaritaShoe", "MaritaSole", 0.92)
    torso = m.piece("Torso", (0.0, 0.006, 0.895))
    rows = [
        (0.806, (0.096, 0.146, (0.166, -0.110), (0.192, 0.002), (0.162, 0.118), 0.086, 0.152), 0.000, 0.02),
        (0.842, (0.098, 0.150, (0.168, -0.112), (0.194, 0.002), (0.164, 0.118), 0.086, 0.152), 0.000, 0.02),
        (1.000, (0.088, 0.146, (0.158, -0.104), (0.180, 0.002), (0.154, 0.106), 0.078, 0.134), 0.002, 0.01),
        (1.160, (0.088, 0.156, (0.152, -0.108), (0.172, 0.006), (0.148, 0.102), 0.076, 0.130), 0.004, 0.0),
        (1.262, (0.066, 0.112, (0.138, -0.076), (0.166, 0.008), (0.148, 0.096), 0.078, 0.128), 0.002, 0.0),
        (1.322, (0.050, 0.082, (0.102, -0.056), (0.132, 0.012), (0.118, 0.080), 0.066, 0.110), -0.004, 0.0),
        (1.356, (0.044, 0.070, (0.064, -0.048), (0.076, 0.010), (0.066, 0.060), 0.040, 0.080), -0.010, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    # the waistcoat is quilted: every other band is a little darker, and it does not reach the shoulders' ends
    loft(torso, tr, lambda band, side: "MaritaVestDark" if band in (0, 3) else "MaritaBlouse" if band == 5 else "MaritaVest", (DARK, "MaritaBlouse"))
    for z, low, high in ((0.920, 1, 2), (1.080, 2, 3)):      # the seams between the quilts
        t = (z - rows[low][0]) / (rows[high][0] - rows[low][0])
        seam = [a.lerp(b, t) for a, b in zip([Vector(p) for p in tr[low]], [Vector(p) for p in tr[high]])]
        middle = sum(seam, Vector()) / len(seam)
        loft(torso, [[middle + (p - middle) * g + Vector((0, 0, dz)) for p in seam] for g, dz in ((0.99, -0.007), (1.012, 0.0), (0.99, 0.007))], "MaritaVestDark", (None, None))
    vee(torso, tr, [(6, 0.040), (5, 0.042), (4, 0.034), (4, 0.55)], "MaritaBlouse", lift=0.004)
    for sx in (1, -1):      # the collar lies outside the waistcoat, one side flatter than the other
        flap(torso, [Vector(p) for p in ((sx * 0.006, -0.082, 1.352), (sx * 0.052, -0.058, 1.376), (sx * 0.070, -0.088, 1.316), (sx * 0.034, -0.122 - (0.006 if sx > 0 else 0.0), 1.286))], 0.006, "MaritaBlouseDark")
    # a pocket with folded lists, and a key from a lorry somebody else has now
    pocket = on_quad(*side_quad(tr, 1, 1), 0.50, 0.44, spin=-2.0)
    chip(torso, pocket, 0.092, 0.080, 0.008, "MaritaVestDark")
    chip(torso, pocket @ Matrix.Translation((0.012, 0, 0.042)), 0.056, 0.040, 0.006, "MaritaPaper")
    hang = pocket @ Vector((-0.032, -0.012, 0.020))
    prism(torso, hang + Vector((0, 0, 0.026)), hang + Vector((0.002, -0.006, -0.020)), (0.0032, 0.0032), (0.0032, 0.0032), "MaritaSteel", n=4)
    slab(torso, Matrix.Translation(hang + Vector((0.003, -0.008, -0.050))) @ kit._matrix((0, 0, 0), (-6, 7, 24)), [(-0.034, 0.013, 0.003, 0, 0), (0.030, 0.013, 0.003, 0, 0)], "MaritaTag", ("MaritaTag", "MaritaTag"))
    slab(torso, Matrix.Translation(hang + Vector((-0.012, -0.006, -0.042))) @ kit._matrix((0, 0, 0), (-4, -16, 10)), [(-0.036, 0.005, 0.002, 0, 0), (0.010, 0.005, 0.002, 0, 0), (0.014, 0.011, 0.003, 0, 0), (0.030, 0.011, 0.003, 0, 0)], "MaritaSteel", ("MaritaSteel", "MaritaSteel"))
    neck = Vector((0.0, -0.038, 1.410))
    prism(torso, (0, -0.012, 1.326), neck + Vector((0, -0.004, 0.030)), (0.048, 0.047), (0.045, 0.046), "MaritaSkin")
    if not sits:
        arm(m, "L", (0.146, 0.008, 1.284), (0.232, 0.030, 1.050), (0.206, -0.076, 0.838), (-0.06, -0.26, -1.0), (1.0, -0.2, -0.1), (0, -1, 0), (22, 32), "MaritaBlouse", "MaritaBlouseDark", "MaritaSkin", "MaritaSkinRed", 0.92, 0.92)
        # the other one is on her hip: she has a yard to run
        arm(m, "R", (-0.146, 0.008, 1.286), (-0.322, 0.066, 1.098), (-0.216, -0.040, 0.944), (0.50, -0.66, -0.52), (-0.80, -0.50, 0.10), (0.1, 0.4, 0.9), (20, 28), "MaritaBlouse", "MaritaBlouseDark", "MaritaSkin", "MaritaSkinRed", 0.92, 0.92)
    h, skull, face = head(m, neck, (-2.0, -3.0, -6.0), "MaritaSkin", "MaritaSkinRed", "MaritaLips", "MaritaHair", (0.97, 0.98), 0.98, 0.0078, (0.0350, -0.0580, -2))
    face.nose((0.001, 0.003, 0.016), (0.001, 0.027, -0.022), (0.014, 0.0, -0.031), (-0.014, 0.0, -0.031), "MaritaSkin", "MaritaSkinRed")
    for sx in (1, -1):
        face.line(0.0210, 0.0018, sx * 0.0300, -0.0050, "MaritaSkinRed", spin=sx * 8, out=0.0024)
        face.line(0.0018, 0.0200, sx * 0.0260, -0.0470, "MaritaSkinRed", spin=sx * -8, out=0.0024)
    # coloured at home, blown dry at five in the morning, and grey along the parting
    cut = outline(0.040, 0.094, (0.070, -0.062), (0.086, 0.010), (0.080, 0.076), 0.048, 0.104)
    cap_of_hair(h, cut, (0.050, 0.066, 0.034, -0.050, -0.092, -0.098, -0.098, -0.088, -0.020, 0.036),
                [ring(cut, 0.078, grow=1.09, shift=(0.004, 0.006), tilt=0.04), ring(cut, 0.128, grow=0.86, shift=(0.010, 0.010), tilt=0.06), ring(cut, 0.142, grow=0.50, shift=(0.010, 0.012), tilt=0.06)],
                lambda band, side: "MaritaHairGrey" if side == 1 and band == 1 else "MaritaHair", "MaritaHair")
    h.xform = skull
    prism(h, (0.082, -0.062, 0.012), (0.093, 0.050, 0.020), (0.0042, 0.0042), (0.0042, 0.0042), "MaritaPen", n=6, caps=("MaritaSteel", "MaritaPen"))
    h.xform = Matrix.Identity(4)
    if not sits:
        m.finish(at(skull, (0.0, -0.084, 0.008)), (0, -0.18, 1.14), 1.630, "marita.glb")
        return
    # Her feet crossed, and her hands folded in her lap for as long as she can keep them there.
    by = 0.338
    down(m, by)
    seat(m, 0.97, (("L", 1.0, (0.098, -0.392, 0.504), (0.040, -0.392), -14.0), ("R", -1.0, (-0.104, -0.388, 0.504), (-0.060, -0.330), 10.0)), "MaritaTrousers", "MaritaTrousers", "MaritaShoe", "MaritaSole", 0.92)
    arm(m, "L", (0.146, 0.008, 0.946), (0.224, -0.012, 0.709), (0.082, -0.190, 0.654), (-0.66, -0.74, -0.06), (0.16, -0.24, 0.96), (-0.6, 0.5, 0.3), (22, 32), "MaritaBlouse", "MaritaBlouseDark", "MaritaSkin", "MaritaSkinRed", 0.92, 0.92)
    arm(m, "R", (-0.146, 0.008, 0.948), (-0.228, -0.004, 0.712), (-0.076, -0.184, 0.678), (0.70, -0.70, -0.08), (-0.14, -0.22, 0.97), (0.6, 0.5, 0.3), (24, 34), "MaritaBlouse", "MaritaBlouseDark", "MaritaSkin", "MaritaSkinRed", 0.92, 0.92)
    m.finish(at(skull, (0.0, -0.084, 0.008)) - Vector((0, 0, by)), (0, -0.18, 1.14 - by), 1.630 - by, "marita_sitting.glb")


make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
for on_a_chair in (False, True):
    malin(on_a_chair)
    kent_ove(on_a_chair)
    dragan(on_a_chair)
    marita(on_a_chair)
print("APPLICANTS_OK")
