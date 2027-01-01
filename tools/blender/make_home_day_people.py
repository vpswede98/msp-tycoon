"""The two who are at Sippbacken on the twenty-eighth and were not there on the nineteenth.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_home_day_people.py

sipp_nephew.glb     Elsa Rönn's real nephew, about fifty: he drove here to say hello and is still in his outdoor jacket, with the telephone out. A knitted scarf that
                    she made, far too long. What does not fit: one blue mitten sticks up out of his pocket. The other one is on her hand.
sipp_polishman.glb  He who polishes the floor: short, broad, ear protection round his neck, a cloth on his shoulder, sleeves rolled up.
                    What does not fit: he has taken off his shoes, and stands in socks with a reindeer on them on a floor that he has just done.

Origin on the floor between the shoes. Both face -Y, their left is +X. Built from the parts of make_people_2.py and make_applicants.py.
"""
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402,F401
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Person, body_ring, cap_of_hair, chip, flap, loft, prism, slab, vee  # noqa: E402
from make_friend import at, orient, outline, ring  # noqa: E402
from make_applicants import DARK, arm, head, legs  # noqa: E402
from make_sippbacken_people import bare_arm, piece_named  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "NephSkin": ("#CDA28C", 0.62, SKIN), "NephSkinRed": ("#BD8871", 0.62, SKIN), "NephLips": ("#A2685C", 0.6, SKIN), "NephHair": ("#6E5B45", 0.9, HAIR), "NephHairGrey": ("#8D857A", 0.9, HAIR),
    "NephJacket": ("#2F4F57", 0.8, CLOTH), "NephJacketDark": ("#24393F", 0.85, CLOTH), "NephJeans": ("#4A5970", 0.93, CLOTH), "NephShoe": ("#5A4632", 0.75, PLAIN), "NephSole": ("#2B2622", 0.85, PLAIN),
    "NephScarf": ("#A8703A", 0.98, WOOL), "NephScarfPale": ("#D3C3A0", 0.98, WOOL), "NephMitten": ("#3E6FA6", 0.98, WOOL), "NephPhone": ("#1D1F22", 0.3, PLAIN), "NephScreen": ("#8FB0BE", 0.2, PLAIN),
    "PolSkin": ("#B98A70", 0.62, SKIN), "PolSkinRed": ("#A67258", 0.62, SKIN), "PolLips": ("#8E5648", 0.6, SKIN), "PolHair": ("#2E2A28", 0.9, HAIR), "PolBeard": ("#55504C", 0.92, HAIR),
    "PolShirt": ("#7C8A6A", 0.9, CLOTH), "PolShirtDark": ("#64704F", 0.92, CLOTH), "PolTrousers": ("#3D3F44", 0.93, CLOTH), "PolSock": ("#9C3B34", 0.98, WOOL), "PolSockPale": ("#DCD4C2", 0.98, WOOL),
    "PolCloth": ("#D9C67E", 0.97, WOOL), "PolMuff": ("#C75B2A", 0.55, PLAIN), "PolMuffBand": ("#26282A", 0.6, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def nephew():
    m = Person("SippNephew")
    s = 1.03
    legs(m, s, (("L", 1.0, 0.104, -0.060, 17.0), ("R", -1.0, -0.092, 0.030, -5.0)), 0.95, "NephJeans", "NephJeans", "NephShoe", "NephSole", 1.06)
    torso = m.piece("Torso", (0.0, 0.004, 0.955))
    rows = [        # an outdoor jacket is wide at the bottom, and he has a stomach to go in it
        (0.830, (0.104, 0.158, (0.182, -0.116), (0.214, 0.000), (0.180, 0.122), 0.090, 0.156), 0.000, 0.0),
        (0.900, (0.108, 0.164, (0.186, -0.120), (0.216, 0.000), (0.182, 0.124), 0.090, 0.156), -0.002, 0.0),
        (1.080, (0.106, 0.170, (0.180, -0.122), (0.208, 0.002), (0.176, 0.118), 0.086, 0.146), -0.006, 0.0),
        (1.270, (0.090, 0.154, (0.172, -0.104), (0.204, 0.008), (0.176, 0.110), 0.086, 0.142), -0.004, 0.02),
        (1.370, (0.070, 0.114, (0.154, -0.076), (0.194, 0.012), (0.170, 0.104), 0.086, 0.138), -0.010, 0.02),
        (1.430, (0.054, 0.088, (0.110, -0.058), (0.146, 0.016), (0.128, 0.088), 0.072, 0.118), -0.016, 0.01),
        (1.466, (0.048, 0.076, (0.070, -0.054), (0.082, 0.012), (0.074, 0.066), 0.044, 0.086), -0.022, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "NephJacketDark" if band == 0 or (band == 3 and side in (3, 6)) else "NephJacket", (DARK, "NephJacketDark"))
    slab(torso, kit._matrix((0.004, -0.170, 1.080), (-2, 0, 0)), [(-0.200, 0.007, 0.004, 0, 0), (0.200, 0.007, 0.004, 0, 0)], "NephJacketDark", ("NephJacketDark", "NephJacketDark"))
    for sx in (1, -1):
        chip(torso, kit._matrix((sx * 0.128, -0.132, 0.985), (-3, 0, sx * 28)), 0.090, 0.024, 0.006, "NephJacketDark")
    slab(torso, kit._matrix((-0.136, -0.138, 1.020), (-6, 10, -30)), [(-0.030, 0.026, 0.011, 0, 0), (0.030, 0.027, 0.012, 0, 0), (0.054, 0.016, 0.009, 0, 0)], "NephMitten", (None, "NephMitten"))
    # her scarf: twice round, and still down to the stomach
    neck = Vector((0.0, -0.052, 1.522))
    prism(torso, (0, -0.026, 1.436), neck + Vector((0, -0.004, 0.030)), (0.054, 0.053), (0.050, 0.052), "NephSkin")
    for k, (z, r, mat) in enumerate(((1.452, 0.092, "NephScarf"), (1.482, 0.082, "NephScarfPale"))):
        prism(torso, (0, -0.032 - 0.004 * k, z - 0.018), (0.002, -0.036, z + 0.018), (r, r * 0.92), (r * 0.94, r * 0.86), mat, n=8, caps=(mat, mat))
    for i, y in enumerate((-0.104, -0.128, -0.152, -0.170, -0.177, -0.181, -0.184)):      # over the chest and out over the stomach
        slab(torso, kit._matrix((0.046 + 0.003 * i, y, 1.420 - 0.052 * i), (-24 if i < 3 else -7, 0, 4)), [(-0.028, 0.031, 0.008, 0, 0), (0.028, 0.030, 0.008, 0, 0)], "NephScarf" if i % 2 else "NephScarfPale", (None, None) if i < 6 else ("NephScarf", None))
    # left hand in the air a little, as those do who are about to explain something
    arm(m, "L", (0.178, 0.006, 1.392), (0.262, 0.030, 1.126), (0.206, -0.150, 0.986), (-0.20, -0.90, 0.10), (0.92, -0.20, 0.10), (0, 0, 1), (22, 30), "NephJacket", "NephJacketDark", "NephSkin", "NephSkinRed", 1.08, 1.04)
    # the telephone, held where he can read it without his glasses
    wrist = Vector((-0.112, -0.300, 1.120))
    f = arm(m, "R", (-0.178, 0.006, 1.390), (-0.258, -0.028, 1.120), wrist, (0.30, -0.72, 0.52), (-0.50, -0.40, -0.68), (0.4, -0.4, 0.8), (46, 40), "NephJacket", "NephJacketDark", "NephSkin", "NephSkinRed", 1.08, 1.04)
    fist = piece_named(m, "HandR")
    hold = wrist + Vector((0.046, -0.070, 0.060))
    frame = Matrix.Translation(hold) @ orient((0.12, 0.38, 0.92), (0, -1, 0))
    slab(fist, frame, [(-0.052, 0.0235, 0.006, 0, 0), (0.052, 0.0235, 0.006, 0, 0)], "NephPhone", ("NephPhone", "NephPhone"))
    slab(fist, frame @ kit._matrix((0, 0.0066, 0.016), (0, 0, 0)), [(-0.020, 0.018, 0.0010, 0, 0), (0.024, 0.018, 0.0010, 0, 0)], "NephScreen", ("NephScreen", "NephScreen"))
    slab(fist, frame @ kit._matrix((0, -0.0066, 0.016), (0, 0, 0)), [(-0.020, 0.018, 0.0010, 0, 0), (0.024, 0.018, 0.0010, 0, 0)], "NephScreen", ("NephScreen", "NephScreen"))
    h, skull, face = head(m, neck, (4.0, -3.0, -8.0), "NephSkin", "NephSkinRed", "NephLips", "NephHair", (1.0, 1.01), 1.04, 0.0080, (0.0350, -0.0590, 4))
    face.nose((0.001, 0.004, 0.018), (0.001, 0.034, -0.022), (0.015, 0.0, -0.034), (-0.015, 0.0, -0.034), "NephSkin", "NephSkinRed")
    for sx in (1, -1):
        face.put(0.0270, 0.0070, sx * 0.0305, 0.0290, "NephHair", spin=sx * -5, out=0.0040)
        face.line(0.0210, 0.0018, sx * 0.0300, -0.0045, "NephSkinRed", spin=sx * 8, out=0.0024)
    # what is left of it has been combed forward
    cut = outline(0.037, 0.091, (0.067, -0.060), (0.081, 0.010), (0.075, 0.072), 0.044, 0.098)
    cap_of_hair(h, cut, (0.094, 0.098, 0.050, 0.000, -0.040, -0.058, -0.058, -0.040, 0.004, 0.052),
                [ring(cut, 0.100, grow=0.98, shift=(0, 0.008), tilt=0.10), ring(cut, 0.116, grow=0.66, shift=(0.004, 0.016), tilt=0.10)],
                lambda band, side: "NephHairGrey" if band == 0 and side in (3, 7, 2) else "NephHair", "NephHair")
    m.finish(at(skull, (0.0, -0.088, 0.008)), (0, -0.22, 1.24), 1.750, "sipp_nephew.glb")


def polishman():
    m = Person("SippPolishman")
    s = 0.945
    leg = legs(m, s, (("L", 1.0, 0.112, -0.020, 15.0), ("R", -1.0, -0.112, -0.006, -14.0)), 1.04, "PolTrousers", "PolTrousers", "PolSock", "PolSock", 0.98)
    for x, y, yaw in ((0.112, -0.020, 15.0), (-0.112, -0.006, -14.0)):     # what is knitted on them
        slab(leg, Matrix.Translation((x, y, 0)) @ kit._matrix((0, 0, 0), (0, 0, yaw)) @ kit._matrix((0, -0.090, 0.0655), (68, 0, 0)), [(-0.020, 0.020, 0.002, 0, 0), (0.020, 0.016, 0.002, 0, 0)], "PolSockPale", ("PolSockPale", "PolSockPale"))
    torso = m.piece("Torso", (0.0, 0.004, 0.880))
    rows = [
        (0.800, (0.102, 0.156, (0.186, -0.112), (0.216, 0.002), (0.182, 0.120), 0.088, 0.152), 0.000, 0.0),
        (0.850, (0.106, 0.164, (0.190, -0.118), (0.220, 0.002), (0.184, 0.122), 0.088, 0.152), -0.002, 0.0),
        (1.000, (0.108, 0.178, (0.186, -0.126), (0.214, 0.002), (0.178, 0.116), 0.084, 0.142), -0.010, 0.0),
        (1.170, (0.094, 0.158, (0.182, -0.104), (0.214, 0.008), (0.186, 0.112), 0.088, 0.142), -0.004, -0.01),
        (1.270, (0.074, 0.116, (0.166, -0.074), (0.208, 0.012), (0.182, 0.104), 0.090, 0.140), -0.004, -0.02),
        (1.326, (0.056, 0.088, (0.116, -0.056), (0.154, 0.016), (0.134, 0.088), 0.074, 0.118), -0.008, -0.01),
        (1.360, (0.048, 0.074, (0.072, -0.052), (0.084, 0.012), (0.076, 0.066), 0.046, 0.086), -0.012, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "PolTrousers" if band == 0 else "PolShirtDark" if band == 3 and side in (2, 7) else "PolShirt", (DARK, "PolShirtDark"))
    vee(torso, tr, [(6, 0.030), (5, 0.034), (4, 0.012)], "PolSkin", lift=0.003)
    for sx in (1, -1):
        flap(torso, [Vector(p) for p in ((sx * 0.004, -0.084, 1.366), (sx * 0.050, -0.062, 1.384), (sx * 0.066, -0.092, 1.334), (sx * 0.026, -0.116, 1.304))], 0.007, "PolShirtDark")
    # the cloth, over the left shoulder
    for y, tilt, z in ((-0.106, -14, 1.240), (0.118, 12, 1.228)):
        slab(torso, kit._matrix((0.128, y, z), (tilt, -4, 0)), [(-0.082, 0.050, 0.005, 0.006, 0), (0.080, 0.044, 0.006, 0, 0)], "PolCloth", ("PolCloth", None))
    slab(torso, kit._matrix((0.128, 0.004, 1.336), (0, 14, 0)), [(-0.006, 0.046, 0.098, 0, 0), (0.008, 0.044, 0.092, 0, 0)], "PolCloth", ("PolCloth", "PolCloth"))
    neck = Vector((0.0, -0.040, 1.412))
    prism(torso, (0, -0.014, 1.330), neck + Vector((0, -0.004, 0.030)), (0.060, 0.059), (0.056, 0.057), "PolSkin")
    # what he has on his ears when it runs, round his neck now
    for sx in (1, -1):
        slab(torso, kit._matrix((sx * 0.078, -0.100, 1.362), (-18, sx * 18, sx * 34)), [(-0.034, 0.028, 0.017, 0, 0), (0.034, 0.028, 0.017, 0, 0)], "PolMuff", ("PolMuff", "PolMuff"))
        prism(torso, (sx * 0.084, -0.070, 1.384), (sx * 0.058, 0.066, 1.412), (0.010, 0.0045), (0.010, 0.0045), "PolMuffBand", n=4, phase=0.5, extend=(0.004, 0.006))
    prism(torso, (0.060, 0.066, 1.412), (-0.060, 0.066, 1.412), (0.010, 0.0045), (0.010, 0.0045), "PolMuffBand", n=4, phase=0.5, extend=(0.004, 0.004), side=(0, 0, 1))
    # one hand on the hip, the other as it lies on the handle of the machine
    bare_arm(m, "L", (0.192, 0.010, 1.288), (0.318, 0.074, 1.090), (0.212, -0.070, 0.968), (-0.70, -0.50, -0.42), (0.30, -0.80, 0.50), (0, 0, 1), (30, 44), "PolShirt", "PolShirtDark", "PolSkin", "PolSkinRed", 1.08, 1.12)
    bare_arm(m, "R", (-0.192, 0.010, 1.286), (-0.268, -0.030, 1.040), (-0.222, -0.244, 1.004), (0.10, -0.96, -0.10), (-0.30, -0.10, 0.94), (0.8, -0.3, 0), (44, 52), "PolShirt", "PolShirtDark", "PolSkin", "PolSkinRed", 1.08, 1.12)
    h, skull, face = head(m, neck, (0.0, 3.0, 6.0), "PolSkin", "PolSkinRed", "PolLips", "PolHair", (1.03, 0.98), 1.12, 0.0080, (0.0370, -0.0590, -4))
    face.nose((0.001, 0.005, 0.016), (0.001, 0.037, -0.022), (0.018, 0.0, -0.034), (-0.018, 0.0, -0.034), "PolSkin", "PolSkinRed")
    face.line(0.0560, 0.0110, 0.0, -0.0440, "PolBeard", out=0.0060)      # a moustache that has been there since the army
    for sx in (1, -1):
        face.put(0.0140, 0.0200, sx * 0.0290, -0.0560, "PolBeard", spin=sx * -14, out=0.0050)
        face.put(0.0320, 0.0100, sx * 0.0310, 0.0285, "PolHair", spin=sx * 4, out=0.0050)
    cut = outline(0.039, 0.093, (0.069, -0.060), (0.083, 0.010), (0.077, 0.072), 0.045, 0.098)
    cap_of_hair(h, cut, (0.066, 0.066, 0.050, 0.004, -0.036, -0.056, -0.056, -0.036, 0.004, 0.050),
                [ring(cut, 0.086, grow=1.02, shift=(0, 0.004), tilt=0.02), ring(cut, 0.112, grow=0.76, shift=(0, 0.006), tilt=0.02)],
                lambda band, side: "PolBeard" if band == 0 and side in (3, 7) else "PolHair", "PolHair")
    m.finish(at(skull, (0.0, -0.088, 0.008)), (0, -0.20, 1.16), 1.635, "sipp_polishman.glb")


nephew()
polishman()
