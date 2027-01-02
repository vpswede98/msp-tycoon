"""The four people of Sippbacken: the manager, the night nurse, the electrician and the woman in E1.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_people.py

sipp_manager.glb      About 55 and always on her way: caught in a step, sleeves pushed up, the keys on a yellow band already in her hand.
                      A roll of tape is round her wrist, because she puts up papers. What does not fit: a son's running shoes.
sipp_nurse.glb        Tall and heavy, her shift ended an hour ago: the winter coat is on, the indoor clogs too. Both hands round a mug.
                      What does not fit: a cycle helmet hangs on her arm. It is January.
sipp_electrician.glb  Ninety, lean, large hands and ears, leaning back with his arms on the arms of his own chair. A shirt buttoned to the top,
                      a tester in the pocket, spectacles mended with copper wire. What does not fit: the blanket somebody crocheted for him.
sipp_aunt.glb         Small and dressed for a visit: pearls, a brooch, the handbag on her arm, one hand held out to her nephew.
                      What does not fit: a blue mitten on the other hand, and it is not hers. A note in the hall asks for it.

Standing: origin on the floor between the shoes. Sitting: on the floor under the seat's marker in sipp_armchair, whose arms and back he is made for.
All face -Y, their left is +X. Built from the parts of make_people_2.py and make_applicants.py.
"""
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Person, body_ring, cap_of_hair, chip, flap, hand, loft, prism, shoe, side_quad, slab, upper_arm, vee  # noqa: E402
from make_friend import at, on_quad, orient, outline, ring  # noqa: E402
from make_applicants import DARK, SOLE, UPPER, arm, head, legs, wide  # noqa: E402
kit.Model.export = _export

STEEL = {"dust": 0.0, "metallic": 0.8}
COLOURS = {
    "BossSkin": ("#CFA189", 0.62, SKIN), "BossSkinRed": ("#BF8B75", 0.62, SKIN), "BossLips": ("#A05C52", 0.6, SKIN),
    "BossHair": ("#8F8A80", 0.9, HAIR), "BossHairDark": ("#5F574E", 0.9, HAIR),
    "BossCardigan": ("#8C4F38", 0.96, WOOL), "BossCardiganDark": ("#6F3D2C", 0.96, WOOL), "BossBlouse": ("#C8C2AC", 0.88, CLOTH),
    "BossTrousers": ("#3B4450", 0.92, CLOTH), "BossShoe": ("#C9CAC2", 0.75, PLAIN), "BossStripe": ("#4F8A4B", 0.7, PLAIN), "BossSole": ("#8F9088", 0.85, PLAIN),
    "BossBand": ("#D0A02E", 0.8, CLOTH), "BossSteel": ("#92938F", 0.4, STEEL), "BossTape": ("#C9B184", 0.75, PLAIN), "BossPaper": ("#E2DDCC", 0.9, PLAIN),
    "NightSkin": ("#C79A80", 0.63, SKIN), "NightSkinRed": ("#B5836B", 0.63, SKIN), "NightLips": ("#985A50", 0.6, SKIN), "NightShade": ("#9C7463", 0.66, SKIN),
    "NightHair": ("#4A3021", 0.88, HAIR), "NightBand": ("#A7485A", 0.85, CLOTH),
    "NightTunic": ("#D4D7D2", 0.86, CLOTH), "NightEdge": ("#4E7391", 0.86, CLOTH), "NightTrousers": ("#B9BFBC", 0.92, CLOTH),
    "NightCoat": ("#4C5A47", 0.9, CLOTH), "NightCoatDark": ("#3A4637", 0.92, CLOTH), "NightFur": ("#A8977C", 0.98, WOOL),
    "NightSock": ("#A9A294", 0.97, WOOL), "NightSockRed": ("#9A3F38", 0.97, WOOL), "NightClog": ("#3C5D86", 0.8, PLAIN),
    "NightHelmet": ("#C7552F", 0.45, PLAIN), "NightHelmetWhite": ("#D9D6CB", 0.5, PLAIN), "NightStrap": ("#2B2C2C", 0.85, PLAIN), "NightMug": ("#D8CDB2", 0.35, PLAIN),
    "OldSkin": ("#C69C87", 0.62, SKIN), "OldSkinRed": ("#B78772", 0.62, SKIN), "OldLips": ("#A8796C", 0.62, SKIN), "OldHair": ("#D5D2C8", 0.92, HAIR),
    "OldShirt": ("#B9C3C9", 0.88, CLOTH), "OldCardigan": ("#5A6063", 0.96, WOOL), "OldCardiganDark": ("#464B4E", 0.96, WOOL), "OldTrousers": ("#57503F", 0.93, CLOTH),
    "OldSlipper": ("#6B3B34", 0.95, CLOTH), "OldSlipperSole": ("#2B2724", 0.85, PLAIN), "OldSteel": ("#8D8E8B", 0.35, STEEL), "OldCopper": ("#B06A3C", 0.35, STEEL), "OldLens": ("#B9C2C2", 0.15, PLAIN),
    "OldTester": ("#C98A2B", 0.35, PLAIN), "OldButton": ("#2F2B27", 0.5, PLAIN),
    "RugOrange": ("#C46A2F", 0.98, WOOL), "RugBrown": ("#5D4030", 0.98, WOOL), "RugGreen": ("#7E8F4B", 0.98, WOOL), "RugCream": ("#D8CDB0", 0.98, WOOL),
    "AuntSkin": ("#DBB5A2", 0.62, SKIN), "AuntSkinRed": ("#CD9C8A", 0.62, SKIN), "AuntLips": ("#B0524E", 0.55, SKIN), "AuntHair": ("#DDD9D0", 0.92, HAIR), "AuntHairShade": ("#C3BEB6", 0.92, HAIR),
    "AuntDress": ("#5B3A56", 0.88, CLOTH), "AuntDressDark": ("#482D45", 0.88, CLOTH), "AuntCardigan": ("#C9B9AE", 0.96, WOOL), "AuntCardiganDark": ("#AD9C91", 0.96, WOOL),
    "AuntStocking": ("#B58F78", 0.7, CLOTH), "AuntShoe": ("#39302E", 0.4, PLAIN), "AuntBag": ("#2F2A2B", 0.35, PLAIN), "AuntGold": ("#B8923F", 0.35, STEEL),
    "AuntPearl": ("#E6E0D2", 0.25, PLAIN), "AuntMitten": ("#3E6FA6", 0.98, WOOL), "AuntMittenEdge": ("#D9DCDA", 0.98, WOOL),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def piece_named(m, name):
    return [p for p in m.parts if p.name == name][0]


def bare_arm(m, name, shoulder, elbow, wrist, fingers, back, thumb, curl, cloth, cuff, skin, red, size=1.0, big=1.0):
    """An arm with the sleeve pushed up over the elbow. It has slid down again on one side, as it always does: `cuff` is the bunched wool."""
    sx = 1.0 if name == "L" else -1.0
    shoulder, elbow, wrist = Vector(shoulder), Vector(elbow), Vector(wrist)
    upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.066 * size, 0.057 * size, cloth)
    fore = m.piece("Forearm" + name, elbow)
    along = (wrist - elbow).normalized()
    side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
    down = 0.075 if sx > 0 else 0.045
    prism(fore, elbow - along * 0.004, elbow + along * down, (0.058 * size, 0.056 * size), (0.054 * size, 0.052 * size), cuff, side=side, phase=0.5, extend=(0.008, 0), caps=(cuff, DARK))
    prism(fore, elbow + along * (down - 0.02), wrist + along * 0.004, (0.040 * big, 0.038 * big), (0.0245 * big, 0.0275 * big), skin, side=side, phase=0.5)
    return hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, skin, wide=big, long=1.02 * big, thick=1.10 * big, curl=curl, knuckle=red)


def manager():
    m = Person("SippManager")
    s = 0.985
    leg = legs(m, s, (("L", 1.0, 0.082, -0.150, 5.0), ("R", -1.0, -0.092, 0.120, -11.0)), 0.92, "BossTrousers", "BossTrousers", "BossShoe", "BossSole", 1.12)
    for x, y, yaw in ((0.082, -0.150, 5.0), (-0.092, 0.120, -11.0)):        # the stripe on each side of a running shoe
        for sx in (1, -1):
            slab(leg, Matrix.Translation((x, y, 0)) @ kit._matrix((0, 0, 0), (0, 0, yaw)) @ kit._matrix((sx * 0.0520, -0.022, 0.056), (0, 0, 0)) @ kit._matrix((0, 0, 0), (28, 0, 0)),
                 [(-0.028, 0.0045, 0.008, 0, 0), (0.028, 0.0045, 0.008, -sx * 0.012, 0)], "BossStripe", ("BossStripe", "BossStripe"))
    torso = m.piece("Torso", (0.0, 0.0, 0.915))
    rows = [     # leaning into the step
        (0.795, (0.090, 0.140, (0.164, -0.102), (0.192, 0.002), (0.164, 0.118), 0.084, 0.154), 0.004, 0.02),
        (0.850, (0.092, 0.144, (0.166, -0.104), (0.192, 0.002), (0.164, 0.118), 0.084, 0.154), 0.002, 0.02),
        (1.020, (0.080, 0.130, (0.146, -0.094), (0.170, 0.002), (0.148, 0.104), 0.076, 0.136), -0.008, 0.01),
        (1.200, (0.082, 0.144, (0.144, -0.100), (0.166, 0.006), (0.144, 0.100), 0.074, 0.128), -0.022, 0.0),
        (1.300, (0.062, 0.104, (0.132, -0.072), (0.162, 0.008), (0.144, 0.094), 0.076, 0.126), -0.034, -0.01),
        (1.360, (0.048, 0.078, (0.098, -0.054), (0.128, 0.012), (0.114, 0.078), 0.064, 0.108), -0.044, -0.01),
        (1.394, (0.042, 0.068, (0.062, -0.048), (0.074, 0.010), (0.064, 0.058), 0.040, 0.078), -0.052, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "BossBlouse" if side == 0 and band > 0 else "BossCardiganDark" if band == 0 else "BossCardigan", (DARK, "BossBlouse"))
    # the cardigan is open, one side further than the other
    for sx, gap in ((1, 0.012), (-1, -0.004)):
        edge = [tr[k][1 if sx > 0 else 0] + Vector((sx * gap, -0.004, 0)) for k in (0, 2, 4, 5)]
        for a, b in zip(edge[:-1], edge[1:]):
            prism(torso, a, b, (0.017, 0.009), (0.016, 0.009), "BossCardiganDark", n=4, phase=0.5, extend=(0.003, 0.003), caps=("BossCardiganDark", "BossCardiganDark"))
    neck = Vector((0.0, -0.088, 1.446))
    prism(torso, (0, -0.056, 1.360), neck + Vector((0, -0.004, 0.030)), (0.047, 0.046), (0.043, 0.045), "BossSkin")
    for sx in (1, -1):
        flap(torso, [Vector(p) for p in ((sx * 0.006, -0.122, 1.390), (sx * 0.050, -0.098, 1.412), (sx * 0.066, -0.124, 1.356), (sx * 0.032, -0.156, 1.326 - (0.006 if sx > 0 else 0)))], 0.006, "BossBlouse")
    # left: papers against her side, and the tape
    f = bare_arm(m, "L", (0.144, -0.024, 1.322), (0.236, 0.040, 1.092), (0.196, -0.122, 0.958), (-0.42, -0.66, -0.52), (0.84, -0.42, 0.16), (0, -0.4, 1), (34, 40),
                 "BossCardigan", "BossCardiganDark", "BossSkin", "BossSkinRed", 0.90, 0.92)
    papers = piece_named(m, "HandL")
    for k, (mat, turn) in enumerate((("BossPaper", 0), ("BossTape", 3), ("BossPaper", -4))):
        slab(papers, f @ kit._matrix((0.006, -0.042 - 0.007 * k, 0.050), (0, turn, 12)), [(-0.110, 0.148, 0.003, 0, 0), (0.108, 0.148, 0.003, 0, 0)], mat, (mat, mat))
    along = (Vector((0.196, -0.122, 0.958)) - Vector((0.236, 0.040, 1.092))).normalized()
    w = Vector((0.196, -0.122, 0.958)) - along * 0.052
    prism(piece_named(m, "ForearmL"), w - along * 0.012, w + along * 0.012, (0.050, 0.050), (0.050, 0.050), "BossTape", n=8, side=(0, 0, 1), caps=("BossTape", "BossTape"))
    # right: the key for the next door is already found
    wrist = Vector((-0.092, -0.292, 1.120))
    f = bare_arm(m, "R", (-0.144, -0.026, 1.326), (-0.252, -0.050, 1.090), wrist, (0.36, -0.90, 0.16), (-0.62, -0.10, 0.72), (0.3, -0.2, 1), (58, 64),
                 "BossCardigan", "BossCardiganDark", "BossSkin", "BossSkinRed", 0.90, 0.92)
    fist = piece_named(m, "HandR")
    hold = f @ Vector((0.036, -0.020, 0.088))
    out = (f.to_3x3() @ Vector((0.55, -0.10, 0.85))).normalized()
    slab(fist, Matrix.Translation(hold) @ orient(out, (0, 0, 1)),
         [(-0.004, 0.012, 0.0024, 0, 0), (0.016, 0.012, 0.0024, 0, 0), (0.018, 0.004, 0.0018, 0, 0), (0.060, 0.004, 0.0018, 0, 0)], "BossSteel", ("BossSteel", "BossSteel"))
    for x, z, turn in ((0.010, -0.050, 8), (-0.012, -0.046, -14), (0.000, -0.058, 26)):     # the others hang under her hand
        slab(fist, Matrix.Translation(hold + Vector((x, 0.004, z))) @ kit._matrix((0, 0, 0), (0, turn, turn * 2)), [(-0.030, 0.0035, 0.002, 0, 0), (0.010, 0.0035, 0.002, 0, 0), (0.012, 0.011, 0.002, 0, 0), (0.030, 0.011, 0.002, 0, 0)], "BossSteel", ("BossSteel", "BossSteel"))
    # the band: from both sides of her neck to the hand
    for sx in (1, -1):
        top = Vector((sx * 0.058, -0.092, 1.398))
        low = Vector((sx * 0.044, -0.172, 1.262))
        for a, b in ((Vector((sx * 0.046, -0.010, 1.412)), top), (top, low), (low, hold + Vector((sx * 0.006, 0.010, 0.006)))):
            prism(torso, a, b, (0.0095, 0.0024), (0.0095, 0.0024), "BossBand", n=4, side=(1, 0, 0), phase=0.5, extend=(0.002, 0.003))
    h, skull, face = head(m, neck, (5.0, -2.0, -14.0), "BossSkin", "BossSkinRed", "BossLips", "BossHairDark", (0.94, 0.97), 0.88, 0.0082, (0.0330, -0.0575, 2))
    face.nose((0.001, 0.004, 0.018), (0.001, 0.030, -0.020), (0.012, 0.0, -0.032), (-0.012, 0.0, -0.032), "BossSkin", "BossSkinRed")
    for sx in (1, -1):
        face.line(0.0190, 0.0018, sx * 0.0300, -0.0050, "BossSkinRed", spin=sx * 10, out=0.0024)
        face.line(0.0018, 0.0180, sx * 0.0245, -0.0480, "BossSkinRed", spin=sx * -10, out=0.0024)
    # cut short so that it needs no time, and it stands up where she runs her hand through it
    cut = outline(0.036, 0.090, (0.066, -0.060), (0.079, 0.010), (0.073, 0.072), 0.042, 0.098)
    tuft = lambda points, out, up: [p + Vector((p.x * out, p.y * out, up)) * (1.0 if i % 2 else -0.45) for i, p in enumerate(points)]  # noqa: E731
    cap_of_hair(h, cut, (0.052, 0.076, 0.034, -0.026, -0.050, -0.074, -0.074, -0.048, -0.022, 0.028),
                [tuft(ring(cut, 0.074, grow=1.04, shift=(0.002, 0.004), tilt=0.06), 0.05, 0.008), tuft(ring(cut, 0.112, grow=0.80, shift=(-0.006, 0.006), tilt=0.12, roll=0.10), 0.12, 0.012), ring(cut, 0.118, grow=0.36, shift=(-0.010, 0.016), tilt=0.10)],
                lambda band, side: "BossHairDark" if (band, side) in ((0, 4), (0, 5), (0, 6), (1, 5), (1, 2), (2, 7)) else "BossHair", "BossHair")
    h.xform = skull
    for x, y, z, lean, turn in ((-0.030, -0.074, 0.098, -34, 24), (0.012, -0.066, 0.110, -20, -10), (-0.012, 0.030, 0.120, 26, 40)):
        slab(h, kit._matrix((x, y, z), (lean, 0, turn)), [(-0.020, 0.017, 0.009, 0, 0), (0.026, 0.004, 0.003, 0.004, 0)], "BossHair", (None, "BossHair"))
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.086, 0.008)), (0, -0.22, 1.18), 1.690, "sipp_manager.glb")


def nurse():
    m = Person("SippNurse")
    s = 1.03
    part = legs(m, s, (("L", 1.0, 0.118, 0.018, 14.0), ("R", -1.0, -0.096, -0.034, -5.0)), 1.10, "NightTrousers", "NightTrousers", "NightClog", "NightClog", 1.04)
    for x, y, mat in ((0.118, 0.032, "NightSock"), (-0.096, -0.020, "NightSock")):      # thick socks, one rolled lower than the other
        prism(part, (x, y, 0.070), (x, y + 0.002, 0.150 + (0.020 if x < 0 else 0)), (0.052, 0.058), (0.049, 0.054), mat, phase=0.5)
        prism(part, (x, y, 0.118), (x, y + 0.001, 0.132), (0.0535, 0.0590), (0.0530, 0.0585), "NightSockRed", phase=0.5)
    torso = m.piece("Torso", (0.0, 0.010, 0.950))
    rows = [     # the weight is on her left leg, and the shoulders have come forward since midnight
        (0.690, (0.112, 0.166, (0.204, -0.120), (0.244, 0.002), (0.204, 0.134), 0.100, 0.166), 0.010, 0.03),
        (0.880, (0.110, 0.170, (0.200, -0.122), (0.236, 0.002), (0.198, 0.132), 0.096, 0.164), 0.008, 0.03),
        (1.060, (0.104, 0.170, (0.186, -0.120), (0.214, 0.002), (0.182, 0.124), 0.090, 0.152), 0.006, 0.02),
        (1.270, (0.102, 0.180, (0.180, -0.124), (0.206, 0.006), (0.176, 0.120), 0.088, 0.150), 0.002, 0.0),
        (1.385, (0.076, 0.130, (0.160, -0.086), (0.196, 0.010), (0.174, 0.114), 0.088, 0.146), -0.008, -0.01),
        (1.452, (0.056, 0.092, (0.114, -0.060), (0.150, 0.014), (0.134, 0.090), 0.074, 0.120), -0.020, -0.01),
        (1.488, (0.048, 0.076, (0.070, -0.052), (0.084, 0.010), (0.074, 0.064), 0.046, 0.086), -0.030, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "NightTunic" if side == 0 else "NightCoatDark" if band == 0 else "NightCoat", (DARK, "NightTunic"))
    # the coat hangs open: two edges of their own, and the zip on one of them
    for sx, gap in ((1, 0.030), (-1, 0.006)):
        k = 1 if sx > 0 else 0
        edge = [tr[i][k] + Vector((sx * gap * (1.0 if i < 4 else 0.3), -0.012, 0)) for i in (0, 1, 2, 3, 4, 5)]
        for a, b in zip(edge[:-1], edge[1:]):
            prism(torso, a, b, (0.030, 0.016), (0.030, 0.016), "NightCoatDark", n=4, phase=0.5, extend=(0.004, 0.004), caps=("NightCoatDark", "NightCoatDark"))
    prism(torso, tr[0][1] + Vector((0.002, -0.026, 0.02)), tr[3][1] + Vector((0.002, -0.026, 0)), (0.004, 0.003), (0.004, 0.003), "BossSteel", n=4)
    # the tunic: a blue edge at the neck, a pocket with everything in it, a watch that hangs upside down
    vee(torso, tr, [(6, 0.044), (5, 0.046), (4, 0.030), (4, 0.72)], "NightSkin", lift=0.004)
    for sx in (1, -1):
        a = (tr[6][0] + tr[6][1]) / 2 + Vector((sx * 0.046, -0.006, 0))
        b = (tr[4][0] + tr[4][1]) / 2 + Vector((sx * 0.004, -0.008, -0.030))
        prism(torso, a, b, (0.008, 0.004), (0.008, 0.004), "NightEdge", n=4, phase=0.5, extend=(0.002, 0.004))
    pocket = on_quad(*side_quad(tr, 3, 0), 0.76, 0.18, spin=1.0)
    chip(torso, pocket, 0.066, 0.070, 0.007, "NightEdge")
    chip(torso, pocket @ Matrix.Translation((-0.014, 0, 0.040)), 0.007, 0.030, 0.007, "NightSockRed")
    chip(torso, pocket @ Matrix.Translation((0.008, 0, 0.036)), 0.007, 0.024, 0.007, "NightStrap")
    # the hood on her back, with its fur
    loft(torso, [[Vector(p) for p in row] for row in (
        ((-0.126, 0.004, 1.420), (0.0, 0.042, 1.410), (0.126, 0.004, 1.420), (0.112, 0.142, 1.320), (0.0, 0.180, 1.262), (-0.112, 0.142, 1.320)),
        ((-0.110, -0.040, 1.500), (0.0, 0.046, 1.500), (0.106, -0.036, 1.490), (0.118, 0.128, 1.448), (0.0, 0.182, 1.410), (-0.118, 0.124, 1.454)))],
         "NightCoat", ("NightCoatDark", "NightCoatDark"))
    rim = [Vector(p) for p in ((-0.112, -0.052, 1.498), (-0.122, 0.128, 1.462), (0.0, 0.188, 1.420), (0.122, 0.132, 1.456), (0.108, -0.048, 1.488))]
    for a, b in zip(rim[:-1], rim[1:]):
        prism(torso, a, b, (0.026, 0.024), (0.028, 0.026), "NightFur", n=5, extend=(0.006, 0.006), caps=("NightFur", "NightFur"))
    neck = Vector((0.0, -0.068, 1.536))
    prism(torso, (0, -0.036, 1.450), neck + Vector((0, -0.004, 0.030)), (0.056, 0.055), (0.052, 0.054), "NightSkin")
    # both hands round the mug
    mug = Vector((-0.006, -0.330, 1.176))
    arm(m, "L", (0.178, 0.000, 1.400), (0.268, -0.026, 1.140), (0.094, -0.252, 1.166), (-0.74, -0.66, 0.06), (0.62, -0.74, 0.20), (0, 0, 1), (34, 40), "NightCoat", "NightCoatDark", "NightSkin", "NightSkinRed", 1.18, 1.06)
    arm(m, "R", (-0.180, 0.000, 1.394), (-0.276, -0.030, 1.128), (-0.106, -0.254, 1.158), (0.74, -0.66, 0.06), (-0.62, -0.74, 0.20), (0, 0, 1), (34, 40), "NightCoat", "NightCoatDark", "NightSkin", "NightSkinRed", 1.18, 1.06)
    cup = piece_named(m, "HandL")
    prism(cup, mug + Vector((0, 0, -0.045)), mug + Vector((0, 0, 0.058)), (0.036, 0.036), (0.041, 0.041), "NightMug", n=8, caps=("NightMug", DARK))
    # the helmet hangs by its strap in the crook of her arm
    fore = piece_named(m, "ForearmL")
    on = Vector((0.212, -0.100, 1.150))
    c = on + Vector((0.026, -0.036, -0.272))
    for dy in (-0.060, 0.052):
        prism(fore, on + Vector((0.004, dy * 0.4, 0.074)), c + Vector((0.0, dy, 0.052)), (0.007, 0.0022), (0.007, 0.0022), "NightStrap", n=4, side=(0, 1, 0), extend=(0.002, 0.002))
    prism(fore, on + Vector((0.004, -0.026, 0.074)), on + Vector((0.004, 0.022, 0.074)), (0.007, 0.0022), (0.007, 0.0022), "NightStrap", n=4, side=(1, 0, 0), extend=(0.002, 0.002))
    tip = Matrix.Translation(c) @ kit._matrix((0, 0, 0), (12, 168, 16))
    shell = [[tip @ Vector((x * g, y * g, z)) for x, y in ((-0.052, -0.132), (0.052, -0.132), (0.090, -0.050), (0.090, 0.060), (0.050, 0.128), (-0.050, 0.128), (-0.090, 0.060), (-0.090, -0.050))] for g, z in ((1.0, -0.050), (1.03, -0.020), (0.90, 0.046), (0.50, 0.088))]
    loft(fore, shell, lambda band, side: "NightHelmetWhite" if side in (0, 4) and band > 0 else "NightHelmet", ("NightStrap", "NightHelmetWhite"))
    h, skull, face = head(m, neck, (9.0, 4.0, 6.0), "NightSkin", "NightSkinRed", "NightLips", "NightHair", (1.05, 1.00), 1.06, 0.0056, (0.0340, -0.0590, 0))
    face.nose((0.001, 0.002, 0.012), (0.001, 0.026, -0.022), (0.016, 0.0, -0.032), (-0.016, 0.0, -0.032), "NightSkin", "NightSkinRed")
    for sx in (1, -1):      # ten hours of lamplight under each eye
        face.put(0.0230, 0.0050, sx * 0.0290, 0.0130, "NightSkin", spin=sx * -7, out=0.0042)
        face.line(0.0210, 0.0050, sx * 0.0290, -0.0035, "NightShade", spin=sx * 8, out=0.0024)
    cut = outline(0.040, 0.094, (0.070, -0.061), (0.085, 0.010), (0.079, 0.074), 0.046, 0.102)
    cap_of_hair(h, cut, (0.066, 0.056, 0.022, -0.024, -0.050, -0.066, -0.066, -0.050, -0.018, 0.034),
                [ring(cut, 0.082, grow=1.02, shift=(0, 0.004), tilt=0.04), ring(cut, 0.122, grow=0.74, shift=(0, 0.010), tilt=0.06)], "NightHair", "NightHair")
    h.xform = skull     # the knot has slid down to one side; a wisp has given up
    prism(h, (0.018, 0.066, 0.100), (0.034, 0.092, 0.122), (0.030, 0.030), (0.030, 0.030), "NightBand", n=6)
    prism(h, (0.030, 0.086, 0.116), (0.058, 0.132, 0.150), (0.036, 0.040), (0.048, 0.044), "NightHair", n=6, blunt=(0.022, 0.55), caps=("NightHair", "NightHair"))
    slab(h, kit._matrix((-0.074, -0.066, 0.000), (6, 0, 34)), [(-0.076, 0.004, 0.004, 0.004, -0.006), (0.046, 0.010, 0.005, 0, 0)], "NightHair", ("NightHair", None))
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.090, 0.008)), (0, -0.30, 1.24), 1.790, "sipp_nurse.glb")


def electrician():
    m = Person("SippElectrician")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.088, 0.120, (0.150, -0.080), (0.180, 0.010), (0.150, 0.100), 0.078, 0.128)
    loft(seat, [body_ring(0.462, hips, dy=0.110), body_ring(0.560, wide(hips, 0.92, 0.92), dy=0.112)], "OldTrousers")
    for sx, knee, ankle, yaw in ((1, (0.112, -0.372, 0.520), (0.120, -0.436, 0.088), 10.0), (-1, (-0.106, -0.366, 0.516), (-0.128, -0.366, 0.088), -14.0)):
        hip, knee, ankle = Vector((sx * 0.084, 0.080, 0.545)), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.080, 0.076), (0.058, 0.056), "OldTrousers", extend=(0.0, 0.026), blunt=(0.022, 0.68), caps=(None, "OldTrousers"))
        d = (ankle - knee).normalized()
        prism(seat, knee + Vector((0, 0.010, -0.008)), ankle - d * 0.030, (0.054, 0.054), (0.056, 0.062), "OldTrousers", phase=0.5, caps=(None, DARK))
        prism(seat, ankle - d * 0.060, ankle + d * 0.020, (0.036, 0.040), (0.036, 0.044), "OldCardiganDark", n=5, phase=0.5)
        shoe(seat, ankle.x, ankle.y, yaw, [(y * 1.10, z * 0.8) for y, z in SOLE], [(0.066, 0.018), (0.058, 0.064), (-0.010, 0.070), (-0.060, 0.084), (-0.140, 0.062), (-0.190, 0.040), (-0.196, 0.018)], 0.047, "OldSlipper", "OldSlipperSole", 0.0)
    # the blanket: stripes across, over the knees and down, longer on one side
    lay = [(0.030, 0.634), (-0.090, 0.622), (-0.190, 0.612), (-0.290, 0.602), (-0.384, 0.592), (-0.448, 0.540), (-0.474, 0.450), (-0.486, 0.360), (-0.490, 0.285)]
    rows = []
    for i, (y, z) in enumerate(lay):
        side = max(0.0, 0.085 - 0.004 * i) if i < 5 else 0.020
        fall = 0.0 if i < 5 else 0.030
        rows.append([Vector(p) for p in ((-0.206, y + fall + 0.010, z - side), (0.212, y + fall, z - side - (0.012 if i > 5 else 0)), (0.216, y + fall - 0.010, z - side + 0.010 - (0.012 if i > 5 else 0)), (0.112, y - 0.012, z + 0.012), (0.004, y - 0.004, z - 0.006), (-0.108, y - 0.014, z + 0.010), (-0.210, y + fall - 0.004, z - side + 0.010))])
    stripes = ("RugBrown", "RugOrange", "RugCream", "RugGreen", "RugBrown", "RugOrange", "RugCream", "RugGreen")
    loft(seat, rows, lambda band, side: stripes[band], ("RugBrown", "RugGreen"))

    torso = m.piece("Torso", (0.0, 0.120, 0.540))
    rows = [
        (0.500, (0.088, 0.118, (0.150, -0.080), (0.182, 0.008), (0.150, 0.098), 0.078, 0.126), 0.114, 0.0),
        (0.640, (0.080, 0.116, (0.142, -0.080), (0.172, 0.006), (0.144, 0.096), 0.074, 0.122), 0.118, 0.01),
        (0.800, (0.076, 0.108, (0.138, -0.076), (0.166, 0.006), (0.142, 0.096), 0.076, 0.124), 0.134, 0.01),
        (0.900, (0.062, 0.088, (0.132, -0.062), (0.170, 0.008), (0.148, 0.092), 0.078, 0.124), 0.140, 0.02),
        (0.962, (0.046, 0.066, (0.100, -0.046), (0.136, 0.010), (0.120, 0.076), 0.064, 0.104), 0.134, 0.02),
        (0.992, (0.038, 0.056, (0.056, -0.042), (0.068, 0.008), (0.060, 0.050), 0.036, 0.070), 0.122, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "OldCardiganDark" if band == 0 else "OldCardigan", (None, "OldShirt"))
    vee(torso, tr, [(5, 0.036), (4, 0.034), (3, 0.026), (3, 0.62)], "OldShirt", lift=0.004)
    for sx in (1, -1):      # the collar is buttoned, and has become too wide for him
        flap(torso, [Vector(p) for p in ((sx * 0.003, 0.056, 0.990), (sx * 0.044, 0.078, 1.016), (sx * 0.056, 0.054, 0.980), (sx * 0.022, 0.032, 0.948))], 0.006, "OldShirt")
    chip(torso, on_quad(*side_quad(tr, 4, 0), 0.50, 0.86), 0.010, 0.010, 0.006, "OldButton")
    for band, up, off in ((2, 0.72, 0.52), (2, 0.18, 0.50), (1, 0.62, 0.52), (1, 0.10, 0.50)):
        chip(torso, on_quad(*side_quad(tr, band, 0), off, up), 0.014, 0.014, 0.005, "OldButton")
    pocket = on_quad(*side_quad(tr, 2, 1), 0.46, 0.52, spin=-1.0)       # the tester with its lamp in the handle, ready
    chip(torso, pocket, 0.072, 0.072, 0.007, "OldCardiganDark")
    chip(torso, pocket @ Matrix.Translation((-0.012, 0, 0.052)), 0.014, 0.050, 0.010, "OldTester")
    chip(torso, pocket @ Matrix.Translation((-0.012, 0, 0.081)), 0.009, 0.010, 0.008, "OldSteel")
    neck = Vector((0.0, 0.094, 1.046))
    prism(torso, (0, 0.122, 0.966), neck + Vector((0, -0.002, 0.030)), (0.043, 0.044), (0.039, 0.043), "OldSkin")
    arm(m, "L", (0.158, 0.146, 0.916), (0.298, 0.110, 0.640), (0.328, -0.128, 0.622), (0.02, -1.0, -0.16), (0.06, -0.10, 1.0), (-1, 0, 0), (34, 44), "OldCardigan", "OldCardiganDark", "OldSkin", "OldSkinRed", 0.86, 1.12)
    arm(m, "R", (-0.158, 0.146, 0.912), (-0.296, 0.114, 0.640), (-0.322, -0.108, 0.622), (-0.02, -1.0, -0.10), (-0.06, -0.10, 1.0), (1, 0, 0), (26, 36), "OldCardigan", "OldCardiganDark", "OldSkin", "OldSkinRed", 0.86, 1.12)
    h, skull, face = head(m, neck, (2.0, 0.0, -9.0), "OldSkin", "OldSkinRed", "OldLips", "OldHair", (0.93, 0.99), 0.92, 0.0070, (0.0360, -0.0610, -1))
    face.nose((0.001, 0.004, 0.016), (0.002, 0.036, -0.026), (0.017, 0.0, -0.037), (-0.016, 0.0, -0.037), "OldSkin", "OldSkinRed")
    for sx in (1, -1):
        slab(h, kit._matrix((sx * 0.0800, 0.018, -0.014), (-10, 0, sx * 22)), [(-0.036, 0.005, 0.012, 0, 0), (-0.004, 0.007, 0.016, 0, 0.002), (0.028, 0.008, 0.019, 0, 0.004)], "OldSkin", ("OldSkinRed", "OldSkin"))
        face.put(0.0280, 0.0090, sx * 0.0315, 0.0325, "OldHair", spin=sx * -6, out=0.0070)
        face.line(0.0020, 0.0260, sx * 0.0270, -0.0480, "OldSkinRed", spin=sx * -12, out=0.0024)
    # what is left of his hair goes round the back from ear to ear
    cut = outline(0.036, 0.088, (0.064, -0.050), (0.080, 0.014), (0.074, 0.070), 0.042, 0.096)
    cap_of_hair(h, cut, (0.050, 0.050, 0.047, 0.012, -0.040, -0.066, -0.066, -0.036, 0.016, 0.047), [ring(cut, 0.054, grow=1.0, shift=(0, 0.004), tilt=0.02)], "OldHair", "OldSkin")
    dome = outline(0.024, 0.044, (0.040, -0.030), (0.050, 0.010), (0.045, 0.046), 0.026, 0.060)     # the skull goes on above, and shines
    loft(h, [ring(dome, 0.096), ring(dome, 0.112, grow=0.66, shift=(0, 0.004))], "OldSkin", (None, "OldSkin"))
    # steel spectacles; one arm was steel once
    h.xform = skull
    for sx in (1, -1):
        cx, z0, w, t = sx * 0.0310, 0.0040, 0.0215, 0.0135
        corners = [(-w, -t * 0.6), (-w * 0.6, -t), (w * 0.6, -t), (w, -t * 0.6), (w, t), (-w, t)]
        ringed = [Vector((cx + x, -0.1010, z0 + z)) for x, z in corners]
        inner = [Vector((cx + x * 0.86, -0.1010, z0 + z * 0.80)) for x, z in corners]
        for k in range(6):
            j = (k + 1) % 6
            h.poly([ringed[k], ringed[j], inner[j], inner[k]], "OldSteel")
        a, b = Vector((sx * 0.0520, -0.0995, 0.0120)), Vector((sx * 0.0830, 0.0160, 0.0160))
        prism(h, a, b, (0.0024, 0.0024), (0.0024, 0.0024), "OldCopper" if sx < 0 else "OldSteel", n=4)
        if sx < 0:
            prism(h, a + Vector((0.002, -0.003, -0.006)), a + Vector((0.000, 0.004, 0.007)), (0.0042, 0.0042), (0.0042, 0.0042), "OldCopper", n=5, caps=("OldCopper", "OldCopper"))
    chip(h, kit._matrix((0.0, -0.1005, 0.0095), (0, 0, 0)), 0.018, 0.0030, 0.002, "OldSteel")
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.100, 0.008)), (0, 0.02, 0.82), 1.290, "sipp_electrician.glb")


def aunt():
    m = Person("SippAunt")
    part = m.piece("Legs", (0, 0, 0))
    hips = wide((0.078, 0.128, (0.150, -0.086), (0.188, 0.006), (0.152, 0.108), 0.078, 0.146), 1.02, 1.0)
    # the skirt: full, and it moves a little to one side because she has just turned round
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.072, 0.020, 12.0), ("R", -1.0, -0.078, -0.052, -4.0)):
        knee, ankle = Vector((sx * 0.080, fy * 0.5 - 0.004, 0.470)), Vector((fx, fy + 0.014, 0.080))
        prism(part, knee, ankle, (0.054, 0.056), (0.032, 0.036), "AuntStocking", phase=0.5)
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, [(0.060, 0.0), (0.060, 0.026), (0.020, 0.026), (0.010, 0.008), (-0.080, 0.006), (-0.146, 0.010), (-0.140, 0.0)],
             [(0.058, 0.022), (0.054, 0.070), (0.020, 0.066), (-0.040, 0.046), (-0.100, 0.044), (-0.140, 0.030), (-0.146, 0.010)], 0.036, "AuntShoe", "AuntShoe", 0.0)
    skirt = [body_ring(z, wide(hips, g, g), dy=dy, dx=dx, roll=roll) for z, g, dy, dx, roll in ((0.300, 1.16, 0.004, 0.012, 0.03), (0.330, 1.18, 0.004, 0.012, 0.03), (0.560, 1.12, 0.002, 0.004, 0.0), (0.815, 0.96, 0.0, 0.0, 0.0), (0.905, 0.72, 0.0, 0.0, 0.0))]
    loft(part, skirt, lambda band, side: "AuntDressDark" if band == 0 or side in (1, 9) else "AuntDress", (DARK, "AuntDress"))
    torso = m.piece("Torso", (0.0, 0.006, 0.850))
    rows = [     # a little bent, and very upright about it
        (0.790, (0.092, 0.144, (0.170, -0.104), (0.202, 0.002), (0.168, 0.116), 0.086, 0.156), 0.004, 0.0),
        (0.940, (0.080, 0.132, (0.146, -0.096), (0.168, 0.002), (0.144, 0.104), 0.076, 0.134), 0.004, 0.0),
        (1.080, (0.082, 0.152, (0.142, -0.106), (0.162, 0.006), (0.142, 0.104), 0.076, 0.136), -0.008, 0.0),
        (1.180, (0.060, 0.104, (0.128, -0.070), (0.154, 0.010), (0.138, 0.104), 0.074, 0.142), -0.024, 0.02),
        (1.238, (0.046, 0.076, (0.092, -0.052), (0.120, 0.014), (0.108, 0.086), 0.062, 0.120), -0.040, 0.02),
        (1.268, (0.040, 0.064, (0.058, -0.046), (0.070, 0.010), (0.060, 0.058), 0.038, 0.082), -0.054, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "AuntDress" if side == 0 else "AuntCardiganDark" if band == 0 else "AuntCardigan", (DARK, "AuntDress"))
    for sx in (1, -1):      # the cardigan hangs open, held by one button at the top
        k = 1 if sx > 0 else 0
        edge = [tr[i][k] + Vector((0, -0.004, 0)) for i in (0, 2, 3, 4)]
        for a, b in zip(edge[:-1], edge[1:]):
            prism(torso, a, b, (0.013, 0.008), (0.013, 0.008), "AuntCardiganDark", n=4, phase=0.5, extend=(0.002, 0.002), caps=("AuntCardiganDark", "AuntCardiganDark"))
    neck = Vector((0.0, -0.092, 1.310))
    prism(torso, (0, -0.058, 1.230), neck + Vector((0, -0.004, 0.028)), (0.044, 0.043), (0.040, 0.043), "AuntSkin")
    # pearls, and the brooch she has had on since breakfast
    for k in range(7):
        a = (k - 3) / 3.0
        p = Vector((a * 0.050, -0.146 + 0.030 * a * a, 1.222 + 0.036 * a * a))
        slab(torso, Matrix.Translation(p), [(-0.0062, 0.0040, 0.0040, 0, 0), (0.0, 0.0072, 0.0072, 0, 0), (0.0062, 0.0040, 0.0040, 0, 0)], "AuntPearl", ("AuntPearl", "AuntPearl"))
    chip(torso, on_quad(*side_quad(tr, 2, 1), 0.36, 0.62, spin=12.0), 0.030, 0.022, 0.008, "AuntGold")
    # her right hand is for him who has come at last
    arm(m, "R", (-0.136, -0.010, 1.196), (-0.216, -0.086, 0.990), (-0.150, -0.282, 1.030), (0.16, -1.0, 0.10), (-0.20, -0.06, -1.0), (-1, -0.1, 0.2), (10, 18), "AuntCardigan", "AuntCardiganDark", "AuntSkin", "AuntSkinRed", 0.84, 0.86)
    # the left has the bag, and somebody's mitten
    wrist = Vector((0.092, -0.188, 1.000))
    f = arm(m, "L", (0.136, -0.010, 1.192), (0.216, 0.004, 0.968), wrist, (-0.86, -0.42, 0.10), (0.26, -0.80, 0.54), (0, 0.1, 1), (30, 30), "AuntCardigan", "AuntCardiganDark", "AuntMitten", "AuntMitten", 0.84, 0.98)
    along = (wrist - Vector((0.216, 0.004, 0.968))).normalized()
    prism(piece_named(m, "ForearmL"), wrist - along * 0.030, wrist + along * 0.006, (0.040, 0.042), (0.038, 0.041), "AuntMittenEdge", side=(0, 0, 1), phase=0.5, caps=("AuntMittenEdge", "AuntMittenEdge"))
    fore = piece_named(m, "ForearmL")
    on = Vector((0.172, -0.064, 0.984))
    c = on + Vector((0.022, -0.010, -0.250))
    turn = Matrix.Translation(c) @ kit._matrix((0, 0, 0), (0, 0, 52))
    for y in (-0.026, 0.026):
        for x in (1, -1):
            prism(fore, on + Vector((0, y * 0.5, 0.050)), turn @ Vector((x * 0.062, y, 0.072)), (0.005, 0.004), (0.005, 0.004), "AuntBag", n=4, extend=(0.003, 0.002))
    loft(fore, [[turn @ Vector((x * w, y * d, z)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in ((-0.082, 0.122, 0.046), (-0.070, 0.128, 0.052), (0.030, 0.108, 0.042), (0.076, 0.092, 0.018))], "AuntBag", ("AuntBag", "AuntBag"))
    prism(fore, turn @ Vector((-0.094, 0, 0.078)), turn @ Vector((0.094, 0, 0.078)), (0.007, 0.020), (0.007, 0.020), "AuntGold", n=4, side=(0, 0, 1), phase=0.5, caps=("AuntGold", "AuntGold"))
    slab(fore, turn @ Matrix.Translation((0, 0, 0.090)), [(-0.006, 0.012, 0.006, 0, 0), (0.008, 0.007, 0.004, 0, 0)], "AuntGold", ("AuntGold", "AuntGold"))
    h, skull, face = head(m, neck, (-7.0, 6.0, 0.0), "AuntSkin", "AuntSkinRed", "AuntLips", "AuntHairShade", (0.94, 0.95), 0.92, 0.0088, (0.0370, -0.0560, 3))
    face.nose((0.001, 0.002, 0.012), (0.001, 0.025, -0.022), (0.012, 0.0, -0.030), (-0.012, 0.0, -0.030), "AuntSkin", "AuntSkinRed")
    for sx in (1, -1):
        face.line(0.0240, 0.0110, sx * 0.0400, -0.0280, "AuntSkinRed", spin=sx * 14, out=0.0022)
        face.line(0.0200, 0.0018, sx * 0.0300, -0.0045, "AuntSkinRed", spin=sx * 12, out=0.0026)
    # white, set in two waves from a side parting, and turned in under the ears
    lift = lambda points, by: [p + Vector((0, 0, by if i in (0, 1) else by * 0.45 if i in (2, 9) else 0.0)) for i, p in enumerate(points)]  # noqa: E731
    cut = outline(0.038, 0.090, (0.068, -0.060), (0.082, 0.010), (0.076, 0.072), 0.046, 0.098)
    cap_of_hair(h, cut, (0.050, 0.064, 0.030, -0.040, -0.064, -0.074, -0.074, -0.062, -0.044, 0.024),
                [lift(ring(cut, 0.016, grow=1.14, shift=(0, 0.006), tilt=0.02), 0.052), lift(ring(cut, 0.054, grow=1.05, shift=(0.002, 0.004), tilt=0.03), 0.030), ring(cut, 0.092, grow=1.09, shift=(0.004, 0.006), tilt=0.03), ring(cut, 0.128, grow=0.72, shift=(0.010, 0.008), tilt=0.05)],
                lambda band, side: "AuntHairShade" if band in (1, 3) and side not in (1,) else "AuntHair", "AuntHair")
    m.finish(at(skull, (0.0, -0.084, 0.008)), (0, -0.20, 1.04), 1.545, "sipp_aunt.glb")


make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
manager()
nurse()
electrician()
aunt()
print("SIPPBACKEN_PEOPLE_OK")
