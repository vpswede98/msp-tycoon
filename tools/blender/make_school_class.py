"""The class in the computer room of Fallåsskolan: six pupils of twelve and thirteen, and their teacher. The seventh is in
make_school_people.py. Exports seven models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_school_class.py            all of them
ONLY=moa,ali blender -b ... --python tools/blender/make_school_class.py             only these

Everybody sits as pupil.glb does: origin on the floor under the middle of a seat 0.45 high, the table's edge 0.27 in front.
What each of them is known by from across the room, and what does not fit:

pupil_moa.glb     Black hair she has dyed herself, over one eye. Leans back with her hands in her lap. One pink sock.
pupil_linus.glb   The smallest, under a red fringe cut round a bowl. Leans in and talks. The jersey is his brother's and ends at his thighs.
pupil_sara.glb    A grey-blue headscarf, straight as a rule, both hands on the keyboard. A big black watch that is a man's.
pupil_josef.glb   The hood is up and he lies on his arms. A pencil behind the hood, that he has forgotten.
pupil_erik.glb    Large for his age, short hair, the shirt of the football club with number 4. A plaster on his chin.
pupil_ali.glb     Thin, all curls and glasses. A knitted jumper with a hem that has come undone, in a colour nobody else would take.
school_teacher.glb  Stands. Tall, a long grey cardigan, reading glasses on a string and another pair in her hair, the list of whose turn it is
                  held against her.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Face, Person, body_ring, cap_of_hair, chip, flap, hand, loft, lump, prism, shoe, side_quad, skull_at, slab, upper_arm  # noqa: E402
from make_friend import at, on_quad, outline, ring  # noqa: E402
kit.Model.export = _export

CLASS = {
    "MoaSkin": ("#DDB9A6", 0.62, SKIN), "MoaSkinRed": ("#C99C8C", 0.62, SKIN),
    "MoaHair": ("#26232A", 0.86, HAIR), "MoaHairOld": ("#6B4F3C", 0.92, HAIR),
    "MoaTop": ("#35343A", 0.94, CLOTH), "MoaTopStripe": ("#8A8790", 0.94, CLOTH),
    "MoaJeans": ("#3B3F4B", 0.92, CLOTH), "MoaJeansWorn": ("#5A5F6D", 0.92, CLOTH), "MoaPink": ("#C4708A", 0.9, CLOTH),
    "LinusSkin": ("#DDB59C", 0.62, SKIN), "LinusSkinRed": ("#CC8F76", 0.62, SKIN),
    "LinusHair": ("#A9592F", 0.92, HAIR), "LinusHairDark": ("#8B4624", 0.92, HAIR),
    "LinusTop": ("#4F6B8A", 0.95, CLOTH), "LinusTopStripe": ("#C9B25C", 0.95, CLOTH),
    "LinusTrousers": ("#7A7258", 0.92, CLOTH), "LinusTrousersWorn": ("#97907A", 0.92, CLOTH),
    "SaraSkin": ("#C0906F", 0.62, SKIN), "SaraSkinRed": ("#AB7A5E", 0.62, SKIN),
    "SaraScarf": ("#6F8798", 0.9, CLOTH), "SaraScarfDark": ("#566C7C", 0.9, CLOTH),
    "SaraTop": ("#7F4F66", 0.94, CLOTH), "SaraTopDark": ("#623B4E", 0.94, CLOTH),
    "SaraJeans": ("#44536B", 0.92, CLOTH), "SaraJeansWorn": ("#64748B", 0.92, CLOTH),
    "JosefSkin": ("#7C5440", 0.62, SKIN), "JosefSkinRed": ("#8C6350", 0.62, SKIN),
    "JosefHood": ("#5F7046", 0.95, CLOTH), "JosefHoodDark": ("#465334", 0.95, CLOTH),
    "JosefTrousers": ("#3E3E42", 0.92, CLOTH), "JosefTrousersWorn": ("#57575C", 0.92, CLOTH),
    "ErikSkin": ("#DCAE96", 0.62, SKIN), "ErikSkinRed": ("#CB8C78", 0.62, SKIN),
    "ErikHair": ("#A58D5C", 0.92, HAIR), "ErikShirt": ("#B9A03C", 0.86, CLOTH), "ErikShirtDark": ("#2F5A4C", 0.86, CLOTH),
    "ErikTrousers": ("#2E3A48", 0.86, CLOTH), "ErikPlaster": ("#CDA98A", 0.8, PLAIN),
    "AliSkin": ("#B78A68", 0.62, SKIN), "AliSkinRed": ("#A2755A", 0.62, SKIN), "AliHair": ("#2E2520", 0.94, HAIR),
    "AliJumper": ("#B5643C", 0.98, WOOL), "AliJumperDark": ("#8F4B2C", 0.98, WOOL),
    "AliTrousers": ("#6B5B4A", 0.92, CLOTH), "AliTrousersWorn": ("#84745F", 0.92, CLOTH), "AliFrame": ("#2B2A2C", 0.4, PLAIN), "AliLens": ("#C7CFD0", 0.3, PLAIN),
    "ClassShoe": ("#C6C1B4", 0.8, PLAIN), "ClassShoeDark": ("#3A393B", 0.8, PLAIN), "ClassShoeRed": ("#93413A", 0.8, PLAIN), "ClassSole": ("#8F8B80", 0.85, PLAIN),
    "TeacherSkin": ("#CDA58F", 0.64, SKIN), "TeacherSkinRed": ("#BB8A76", 0.64, SKIN), "TeacherLips": ("#9E5E54", 0.6, SKIN),
    "TeacherHair": ("#8F8778", 0.9, HAIR), "TeacherHairLight": ("#B7B0A1", 0.9, HAIR),
    "TeacherWool": ("#7C7F80", 0.97, WOOL), "TeacherWoolDark": ("#5E6162", 0.97, WOOL), "TeacherBlouse": ("#A8553F", 0.88, CLOTH),
    "TeacherSkirt": ("#3F3A44", 0.95, CLOTH), "TeacherTights": ("#4B4247", 0.9, CLOTH), "TeacherShoe": ("#58392B", 0.6, PLAIN), "TeacherSole": ("#2C2622", 0.8, PLAIN),
    "TeacherPaper": ("#DDD8C8", 0.9, PLAIN), "TeacherBoard": ("#7B5C3C", 0.7, PLAIN), "TeacherCord": ("#A23F35", 0.8, PLAIN), "TeacherFrame": ("#4A2E22", 0.4, PLAIN),
}
for _name, (_colour, _rough, _extra) in CLASS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"
SOLE = [(0.070, 0.0), (0.072, 0.028), (-0.037, 0.022), (-0.158, 0.026), (-0.171, 0.012), (-0.153, 0.0)]
UPPER = [(0.066, 0.024), (0.057, 0.081), (0.009, 0.088), (-0.037, 0.085), (-0.101, 0.055), (-0.153, 0.044), (-0.166, 0.024)]


def write_materials():
    make_people_2.PEOPLE = CLASS
    make_people_2.write_materials()


# Knee, ankle, which way the foot points, how far its heel is off the floor: (x is the leg's own side).
LEGS = {
    "flat": (((0.110, -0.345, 0.515), (0.118, -0.310, 0.096), 10.0, 0.0, 0.0), ((-0.112, -0.340, 0.515), (-0.126, -0.330, 0.096), -8.0, 0.0, 0.0)),
    "out": (((0.120, -0.350, 0.500), (0.118, -0.560, 0.105), 12.0, -16.0, 0.010), ((-0.110, -0.350, 0.505), (-0.060, -0.500, 0.100), -6.0, -10.0, 0.006)),
    "hooked": (((0.128, -0.330, 0.512), (0.168, -0.110, 0.150), 26.0, 30.0, 0.078), ((-0.112, -0.340, 0.515), (-0.132, -0.290, 0.096), -14.0, 0.0, 0.0)),
    "wide": (((0.170, -0.320, 0.512), (0.200, -0.300, 0.096), 24.0, 0.0, 0.0), ((-0.176, -0.320, 0.512), (-0.190, -0.260, 0.096), -30.0, 0.0, 0.0)),
}


def sits(name, who, w, h, lean, top, trousers, shoes, legs, table=0.72, side=0.0, long_hem=0.0, bulk=1.0):
    """The part of somebody who sits, up to the neck: (model, torso's rings, neck, shoulders, a function for the arms)."""
    m = Person(name)
    seat = m.piece("Seat", (0, 0, 0))
    wide = lambda shape, k: tuple((v[0] * k, v[1] * (0.5 + 0.5 * k) * bulk) if isinstance(v, tuple) else v * (k if i in (0, 5) else (0.5 + 0.5 * k) * bulk) for i, v in enumerate(shape))  # noqa: E731
    hips = wide((0.064, 0.104, (0.116, -0.066), (0.142, 0.000), (0.118, 0.082), 0.058, 0.102), w)
    loft(seat, [body_ring(0.4485, hips), body_ring(0.565, hips, dy=0.004)], trousers)
    thick = 0.90 + 0.10 * w * bulk
    for sx, (knee, ankle, yaw, pitch, floor) in zip((1.0, -1.0), LEGS[legs]):
        hip, knee, ankle = Vector((sx * 0.070 * w, -0.010, 0.515)), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.066 * thick, 0.062 * thick), (0.052 * thick, 0.050 * thick), extend=(0.026, 0.012), blunt=(0.026, 0.72),
              mat=lambda band, s: trousers + "Worn" if band == 1 and s in (0, 1, 2) and trousers + "Worn" in CLASS else trousers, caps=(None, trousers))
        d = (ankle - knee).normalized()
        prism(seat, knee + Vector((0, 0.008, -0.006)), ankle + d * 0.018, (0.049 * thick, 0.049 * thick), (0.048, 0.054), trousers, phase=0.5, caps=(trousers, DARK))
        shoe(seat, ankle.x, ankle.y, yaw, SOLE, UPPER, 0.039, shoes, "ClassSole", floor, pitch)
    torso = m.piece("Torso", (0, 0.020, 0.520))
    rows = []
    for z, shape in (
        (0.500 - long_hem, (0.066, 0.108, (0.120, -0.070), (0.148, 0.000), (0.120, 0.086), 0.060, 0.106)),
        (0.580, (0.066, 0.104, (0.118, -0.070), (0.142, 0.000), (0.118, 0.084), 0.060, 0.104)),
        (0.690, (0.062, 0.098, (0.112, -0.066), (0.132, 0.000), (0.112, 0.080), 0.058, 0.102)),
        (0.800, (0.060, 0.094, (0.114, -0.062), (0.138, 0.002), (0.120, 0.082), 0.062, 0.106)),
        (0.880, (0.050, 0.078, (0.110, -0.050), (0.142, 0.006), (0.120, 0.080), 0.064, 0.104)),
        (0.930, (0.038, 0.058, (0.078, -0.040), (0.108, 0.008), (0.088, 0.064), 0.050, 0.086)),
        (0.958, (0.032, 0.050, (0.050, -0.036), (0.060, 0.004), (0.050, 0.042), 0.030, 0.058)),
    ):
        up = max(0.0, (z - 0.60) / 0.36)
        k = w if z < 0.95 else 0.5 + 0.5 * w
        rows.append((0.5 + (z - 0.5) * h if z > 0.5 else z, wide(shape, k), 0.010 - lean * up ** 1.4, side * up))
    tr = [body_ring(z, shape, dx=dx, dy=dy, roll=side * 0.6 * (1.0 if 0.6 < z < 0.95 else 0.0)) for z, shape, dy, dx in rows]
    loft(torso, tr, top, (DARK, top(5, 0)))
    neck = Vector((side * 1.12, 0.010 - lean * 1.42, 0.5 + 0.522 * h - abs(lean) * 0.08))
    prism(torso, (side, 0.010 - lean * 0.96, 0.5 + 0.430 * h), neck + Vector((0, -0.006, 0.024)), (0.040 * (0.7 + 0.3 * bulk), 0.040 * (0.7 + 0.3 * bulk)), (0.037, 0.038), who + "Skin")

    def arms(pose, sleeve, cuff, bare=False, big=1.0):
        for name_of, sx in (("L", 1.0), ("R", -1.0)):
            elbow, wrist, fingers, back, thumb, curl = pose[name_of]
            shoulder = Vector((sx * 0.128 * w + side, 0.006 - lean * 0.70, 0.5 + 0.380 * h + sx * side * 0.4))
            elbow, wrist = Vector(elbow) + Vector((0, 0, table - 0.72)) * (1 if elbow[2] > 0.70 else 0), Vector(wrist) + Vector((0, 0, table - 0.72)) * (1 if wrist[2] > 0.70 else 0)
            part = m.piece("UpperArm" + name_of, shoulder)
            if bare:
                upper_arm(part, shoulder, elbow, sx, 0.054 * thick, 0.050 * thick, sleeve, cut=((elbow - shoulder).length * 0.62, who + "Skin", 0.034 * thick, DARK))
            else:
                upper_arm(part, shoulder, elbow, sx, 0.050 * thick, 0.042 * thick, sleeve)
            fore = m.piece("Forearm" + name_of, elbow)
            along = (wrist - elbow).normalized()
            across = (1, 0, 0) if abs(along.x) < 0.8 else (0, 1, 0)
            if bare:
                prism(fore, elbow - along * 0.010, wrist + along * 0.004, (0.036 * thick, 0.036 * thick), (0.0205, 0.0230), who + "Skin", side=across, caps=(who + "Skin", None))
            else:
                prism(fore, elbow - along * 0.010, wrist - along * 0.030, (0.042 * thick, 0.042 * thick), (0.034, 0.034), sleeve, side=across, extend=(0.010, 0.0), caps=(sleeve, cuff))
                prism(fore, wrist - along * 0.040, wrist + along * 0.004, (0.0215, 0.0235), (0.0195, 0.0220), who + "Skin", side=across)
            hand(m, m.piece("Hand" + name_of, wrist), name_of, wrist, fingers, back, thumb, who + "Skin", wide=0.80 * big, long=0.86 * big, thick=0.86 * big, curl=curl, knuckle=who + "SkinRed")
            print("ARM %s%s %.3f %.3f" % (name, name_of, (elbow - shoulder).length, (wrist - elbow).length))
    return m, torso, tr, neck, arms


HEAD = [
    (-0.100, (0.014, 0.068, (0.026, -0.050), (0.034, -0.004), (0.031, 0.030), 0.018, 0.040)),
    (-0.072, (0.024, 0.079, (0.046, -0.050), (0.058, 0.002), (0.052, 0.046), 0.028, 0.062)),
    (-0.024, (0.028, 0.080, (0.064, -0.052), (0.070, 0.008), (0.063, 0.060), 0.034, 0.080)),
    (0.012, (0.034, 0.080, (0.060, -0.056), (0.070, 0.010), (0.065, 0.064), 0.036, 0.086)),
    (0.062, (0.034, 0.074, (0.054, -0.050), (0.067, 0.010), (0.060, 0.062), 0.034, 0.084)),
    (0.098, (0.026, 0.044, (0.040, -0.030), (0.050, 0.010), (0.045, 0.046), 0.026, 0.060)),
]


def head_of(m, who, neck, jaw=1.0, long=1.0, roll=0.0, ears=True, brow=0.0035, brows=None, nose=1.0, mouth=0.0260, mouth_spin=2.0, wide=1.0):
    """The bare head: (the part, its place, the face). `jaw` is the width of the lower half."""
    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.092 * long, 0.020, 6.0, roll, 0.0)
    rows = []
    for z, shape in HEAD:
        k = (jaw if z < -0.03 else 1.0) * wide
        rows.append((z * long, tuple((v[0] * k, v[1]) if isinstance(v, tuple) else (v * k if i in (0, 5) else v) for i, v in enumerate(shape))))
    face = Face(head, skull, rows, lambda band, s: who + "SkinRed" if band == 1 and s in (1, 9) else who + "Skin")
    face.nose((0.000, 0.002, 0.010), (0.001, 0.022 * nose, -0.022), (0.011 * nose, 0.0, -0.028 * nose), (-0.011 * nose, 0.0, -0.028 * nose), who + "Skin", who + "SkinRed")
    for sx in (1, -1):
        if brows:
            face.put(0.0250, brow, sx * 0.0285, 0.0210, brows, spin=sx * 3, out=0.0025)
        if ears:
            slab(head, kit._matrix((sx * 0.0720 * wide, 0.014, -0.008), (-8, 0, sx * 14)), [(-0.021, 0.004, 0.009, 0, 0), (0.018, 0.005, 0.012, 0, 0)], who + "SkinRed", (who + "SkinRed", None))
    face.put(mouth, 0.0068, 0.0, -0.0500 * long, who + "SkinRed", spin=mouth_spin)
    face.line(mouth + 0.001, 0.0016, 0.0, -0.0495 * long, DARK, spin=mouth_spin)
    return head, skull, face


def eyes(face, size=0.0155, tall=0.0085, x=0.0270):
    for sx in (1, -1):
        face.put(size, tall, sx * x, 0.0010, DARK)


CUT = outline(0.034, 0.084, (0.062, -0.058), (0.077, 0.010), (0.072, 0.070), 0.042, 0.096)
ON_KEYS = {
    "L": ((0.196, -0.215, 0.752), (0.080, -0.400, 0.768), (-0.20, -1.0, -0.12), (0.05, -0.12, 1.0), (-1, 0, 0), (26.0, 34.0)),
    "R": ((-0.200, -0.205, 0.750), (-0.086, -0.392, 0.768), (0.16, -1.0, -0.12), (-0.05, -0.12, 1.0), (1, 0, 0), (22.0, 30.0)),
}
IN_LAP = {
    "L": ((0.212, -0.010, 0.655), (0.052, -0.186, 0.604), (-1.0, -0.42, -0.10), (0.05, -0.55, 0.9), (0.2, -0.6, 1), (22.0, 30.0)),
    "R": ((-0.216, -0.016, 0.655), (-0.040, -0.206, 0.632), (1.0, -0.30, -0.16), (-0.05, -0.55, 0.9), (-0.2, -0.6, 1), (18.0, 26.0)),
}
FOLDED = {
    "L": ((0.236, -0.330, 0.762), (0.040, -0.402, 0.766), (-1.0, -0.24, -0.02), (0.0, -0.2, 1.0), (0, -1, 0.2), (12.0, 20.0)),
    "R": ((-0.240, -0.340, 0.762), (-0.046, -0.368, 0.806), (1.0, 0.10, -0.10), (0.0, -0.2, 1.0), (0, -1, 0.2), (14.0, 24.0)),
}
MOUSE = {
    "L": ((0.226, -0.250, 0.752), (0.046, -0.352, 0.758), (-1.0, -0.36, -0.03), (0.0, -0.1, 1.0), (0, -1, 0.2), (14.0, 22.0)),
    "R": ((-0.232, -0.240, 0.748), (-0.186, -0.430, 0.758), (0.05, -1.0, -0.10), (-0.10, 0.10, 1.0), (1, 0, 0), (14.0, 24.0)),
}
ON_KNEES = {
    "L": ((0.226, -0.090, 0.690), (0.128, -0.262, 0.612), (-0.20, -1.0, -0.30), (0.25, -0.25, 1.0), (-1, 0, 0), (26.0, 34.0)),
    "R": ((-0.216, -0.030, 0.680), (-0.120, -0.212, 0.612), (0.30, -1.0, -0.24), (-0.25, -0.25, 1.0), (1, 0, 0), (22.0, 30.0)),
}


def moa():
    m, torso, tr, neck, arms = sits("Moa", "Moa", 0.90, 1.04, -0.035, lambda band, s: "MoaTopStripe" if band in (2, 4) and s not in (0,) else "MoaTop", "MoaJeans", "ClassShoeDark", "out", side=-0.010)
    arms(IN_LAP, "MoaTop", "MoaTopStripe")
    seat = next(p for p in m.parts if p.name == "Seat")
    ankle = Vector((0.118, -0.555, 0.112))
    prism(seat, ankle + Vector((0, 0.030, 0.062)), ankle + Vector((0, 0.002, 0.0)), (0.052, 0.054), (0.050, 0.052), "MoaPink", phase=0.5)
    head, skull, face = head_of(m, "Moa", neck, jaw=0.94, roll=5.0, ears=False, mouth=0.0230, mouth_spin=-3)
    eyes(face, 0.0175, 0.0095)
    face.line(0.0215, 0.0024, 0.0270, 0.0068, DARK, spin=4)
    face.put(0.0055, 0.0055, -0.0125, -0.0610, "ClassShoe", out=0.0040)      # the stud under her lip that is a magnet
    # her own colour grows out at the parting
    cap_of_hair(head, CUT, (-0.012, 0.030, 0.034, -0.070, -0.106, -0.112, -0.112, -0.106, -0.090, -0.040),
                [ring(CUT, 0.080, grow=1.06, shift=(0, 0.002), tilt=0.05), ring(CUT, 0.124, grow=0.70, shift=(0.014, 0.010), tilt=0.08)],
                lambda band, s: "MoaHairOld" if band == 1 and s in (1, 2) else "MoaHair", "MoaHairOld")
    head.xform = skull
    flap(head, [Vector(p) for p in ((-0.066, -0.066, 0.052), (0.028, -0.090, 0.050), (0.006, -0.094, 0.006), (-0.060, -0.074, -0.044))], 0.010, "MoaHair")
    for sx, low in ((1, -0.150), (-1, -0.168)):
        slab(head, kit._matrix((sx * 0.070, -0.010, -0.070), (4, 0, sx * -10)), [(low + 0.070, 0.006, 0.014, 0, -0.010), (0.060, 0.010, 0.030, 0, 0)], "MoaHair", ("MoaHair", None))
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.084, 0.002)), (-0.01, -0.12, 0.82), neck.z + 0.215, "pupil_moa.glb")


def linus():
    m, torso, tr, neck, arms = sits("Linus", "Linus", 0.88, 0.90, 0.070, lambda band, s: "LinusTopStripe" if band in (1, 3) else "LinusTop", "LinusTrousers", "ClassShoeRed", "hooked", long_hem=0.0, bulk=0.96)
    # the shirt goes on over his thighs
    hem = [body_ring(z, (0.080, 0.150 + d, (0.140, -0.110 - d), (0.160, 0.000), (0.128, 0.086), 0.062, 0.108)) for z, d in ((0.560, 0.045), (0.625, 0.0))]
    loft(torso, hem, "LinusTop", (DARK, "LinusTop"))
    arms(ON_KNEES, "LinusTop", "LinusTopStripe", bare=True)
    chip(torso, on_quad(*side_quad(tr, 3, 0), 0.50, 0.50), 0.050, 0.044, 0.003, "LinusTop")
    head, skull, face = head_of(m, "Linus", neck, jaw=1.06, long=0.97, roll=-4.0, brows="LinusHairDark", nose=0.82, mouth=0.0330, mouth_spin=4)
    eyes(face)
    for x, z in ((0.016, -0.020), (-0.021, -0.017), (0.030, -0.026), (-0.034, -0.027), (-0.012, -0.028)):
        face.line(0.0042, 0.0036, x, z, "LinusSkinRed", out=0.0026)
    cap_of_hair(head, CUT, (0.036, 0.038, 0.030, -0.010, -0.036, -0.044, -0.044, -0.036, -0.012, 0.028),
                [ring(CUT, 0.070, grow=1.10, shift=(0, 0.004), tilt=0.04), ring(CUT, 0.120, grow=0.74, shift=(0.004, 0.010), tilt=0.08)],
                lambda band, s: "LinusHairDark" if (band + s) % 4 == 1 else "LinusHair", "LinusHair")
    head.xform = skull
    slab(head, kit._matrix((0.012, 0.074, 0.118), (-34, 14, 0)), [(-0.020, 0.016, 0.010, 0, 0), (0.028, 0.004, 0.003, 0, 0)], "LinusHair", (None, "LinusHairDark"))
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.14, 0.76), neck.z + 0.215, "pupil_linus.glb")


def sara():
    m, torso, tr, neck, arms = sits("Sara", "Sara", 0.96, 1.06, 0.022, lambda band, s: "SaraTopDark" if band == 0 or s == 0 and band in (1, 2, 3) else "SaraTop", "SaraJeans", "ClassShoe", "flat")
    arms(ON_KEYS, "SaraTop", "SaraTopDark")
    fore = next(p for p in m.parts if p.name == "ForearmL")
    e, w = (Vector(v) for v in ON_KEYS["L"][:2])
    d = (w - e).normalized()
    prism(fore, w - d * 0.044, w - d * 0.012, (0.027, 0.029), (0.026, 0.028), "ClassShoeDark", side=(1, 0, 0), caps=("ClassShoeDark", "ClassShoeDark"))
    slab(fore, Matrix.Translation(w - d * 0.028 + Vector((0, 0, 0.029))), [(-0.006, 0.017, 0.017, 0, 0), (0.005, 0.016, 0.016, 0, 0)], "ClassShoeDark", (None, "ClassShoe"))
    head, skull, face = head_of(m, "Sara", neck, jaw=0.96, ears=False, brows="PeopleDark", brow=0.0048, nose=1.12, mouth=0.0240, mouth_spin=0)
    eyes(face, 0.0165, 0.0090)
    cap_of_hair(head, CUT, (0.050, 0.050, 0.004, -0.086, -0.104, -0.104, -0.104, -0.104, -0.086, 0.004),
                [ring(CUT, 0.082, grow=1.09, shift=(0, 0.006), tilt=0.05), ring(CUT, 0.128, grow=0.74, shift=(0, 0.016), tilt=0.08)],
                lambda band, s: "SaraScarfDark" if s in (3, 6) else "SaraScarf", "SaraScarf")
    head.xform = skull
    # close under the chin, and the end of it over her shoulder
    loft(head, [[Vector((x, y, z)) for x, y in outline(0.030 * k, f, (0.058 * k, -0.046), (0.072 * k, 0.012), (0.060 * k, 0.056), 0.034 * k, 0.074)]
                for z, k, f in ((-0.070, 1.02, 0.060), (-0.104, 1.0, 0.066), (-0.150, 1.16, 0.050))][::-1], lambda band, s: "SaraScarfDark" if band == 0 else "SaraScarf", ("SaraScarfDark", None))
    head.xform = Matrix.Identity(4)
    front = [Vector(p) for p in ((-0.050, -0.078, neck.z - 0.030), (0.064, -0.072, neck.z - 0.020), (0.092, -0.084, neck.z - 0.150), (0.004, -0.106, neck.z - 0.200))]
    flap(torso, front, 0.012, "SaraScarf")
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.14, 0.82), neck.z + 0.220, "pupil_sara.glb")


def josef():
    m, torso, tr, neck, arms = sits("Josef", "Josef", 1.04, 0.98, 0.215, lambda band, s: "JosefHoodDark" if band == 0 or s in (3, 6) and band < 4 else "JosefHood", "JosefTrousers", "ClassShoeDark", "wide")
    arms(FOLDED, "JosefHood", "JosefHoodDark")
    head, skull, face = head_of(m, "Josef", neck, jaw=1.02, ears=False, brows="PeopleDark", brow=0.0050, nose=1.05, roll=-9.0, mouth=0.0280, mouth_spin=-2)
    eyes(face, 0.0165, 0.0060)
    cap_of_hair(head, CUT, (0.066, 0.066, -0.040, -0.110, -0.116, -0.116, -0.116, -0.116, -0.110, -0.040),
                [ring(CUT, 0.084, grow=1.18, shift=(0, 0.004), tilt=0.03), ring(CUT, 0.140, grow=0.80, shift=(0, 0.034), tilt=0.12)],
                lambda band, s: "JosefHoodDark" if s in (4, 5) and band == 1 else "JosefHood", "JosefHood")
    head.xform = skull
    # the hood stands out round his face, and falls down on his shoulders
    rim = [Vector(p) for p in ((-0.046, -0.086, 0.084), (0.046, -0.086, 0.084), (0.076, -0.070, 0.020), (0.068, -0.064, -0.070), (0.026, -0.058, -0.108), (-0.026, -0.058, -0.108), (-0.068, -0.064, -0.070), (-0.076, -0.070, 0.020))]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        prism(head, a, b, (0.011, 0.013), (0.011, 0.013), "JosefHoodDark", n=4, extend=(0.004, 0.004))
    loft(head, [[Vector((x, y, z)) for x, y in outline(0.036 * k, f, (0.070 * k, -0.046), (0.086 * k, 0.016), (0.074 * k, 0.074), 0.040 * k, 0.100 + b)]
                for z, k, f, b in ((-0.066, 1.02, 0.050, 0.0), (-0.130, 1.06, 0.050, 0.018), (-0.166, 1.0, 0.040, 0.010))][::-1], "JosefHood", ("JosefHoodDark", None))
    prism(head, (0.086, -0.050, 0.000), (0.092, 0.110, 0.052), (0.0040, 0.0040), (0.0040, 0.0040), "ErikShirt", n=5, caps=("TeacherPaper", "ErikShirt"))
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.20, 0.80), neck.z + 0.225, "pupil_josef.glb")


def erik():
    m, torso, tr, neck, arms = sits("Erik", "Erik", 1.22, 1.08, 0.040, lambda band, s: "ErikShirtDark" if s in (2, 7) or band == 5 else "ErikShirt", "ErikTrousers", "ClassShoe", "wide", table=0.76, bulk=1.18)
    arms(MOUSE, "ErikShirt", "ErikShirtDark", bare=True, big=1.14)
    # number 4, on his back where one sees it, and a badge with nothing on it that can be read
    quad = side_quad(tr, 3, 5)
    back = on_quad(*quad, 0.5, 0.30)
    for x, z, w, t in ((0.018, 0.022, 0.016, 0.110), (-0.022, 0.046, 0.014, 0.062), (-0.002, 0.012, 0.070, 0.015)):
        chip(torso, back @ Matrix.Translation((x, 0, z - 0.02)), w, t, 0.004, "ErikShirtDark")
    chip(torso, on_quad(*side_quad(tr, 3, 1), 0.45, 0.55, spin=2.0), 0.034, 0.040, 0.003, "ErikShirtDark")
    head, skull, face = head_of(m, "Erik", neck, jaw=1.20, long=1.05, wide=1.06, brows="ErikHair", brow=0.0050, nose=1.20, mouth=0.0340, mouth_spin=-1, roll=2.0)
    eyes(face, 0.0150, 0.0075, 0.0280)
    face.put(0.0240, 0.0110, 0.0140, -0.0800, "ErikPlaster", spin=16, out=0.0030)
    cap_of_hair(head, [(x * 1.05, y) for x, y in CUT], (0.064, 0.064, 0.050, 0.012, -0.040, -0.052, -0.052, -0.040, 0.012, 0.050),
                [ring([(x * 1.04, y) for x, y in CUT], 0.086, grow=1.00, shift=(0, 0.002), tilt=0.02), ring(CUT, 0.116, grow=0.80, shift=(0, 0.004), tilt=0.02)], "ErikHair", "ErikHair")
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.16, 0.86), neck.z + 0.215, "pupil_erik.glb")


def ali():
    m, torso, tr, neck, arms = sits("Ali", "Ali", 0.90, 1.12, 0.055, lambda band, s: "AliJumperDark" if band in (0, 5) or band == 3 and s % 2 == 0 else "AliJumper", "AliTrousers", "ClassShoe", "flat", table=0.76, bulk=0.90, side=0.012)
    arms(ON_KNEES, "AliJumper", "AliJumperDark")
    # a thread from the hem
    prism(torso, (0.128, -0.050, 0.520), (0.142, -0.070, 0.440), (0.0022, 0.0022), (0.0022, 0.0022), "AliJumper", n=3)
    prism(torso, (0.142, -0.070, 0.441), (0.128, -0.098, 0.404), (0.0022, 0.0022), (0.0022, 0.0022), "AliJumper", n=3)
    head, skull, face = head_of(m, "Ali", neck, jaw=0.92, long=1.04, brows="AliHair", brow=0.0055, nose=1.25, mouth=0.0270, mouth_spin=3, roll=-3.0)
    for sx in (1, -1):
        face.put(0.0400, 0.0300, sx * 0.0270, 0.0000, "AliFrame", out=0.0040)
        face.put(0.0330, 0.0230, sx * 0.0270, 0.0000, "AliLens", out=0.0052)
        face.put(0.0145, 0.0085, sx * 0.0265, 0.0000, DARK, out=0.0066)
        head.xform = skull
        prism(head, (sx * 0.046, -0.082, 0.004), (sx * 0.076, 0.010, 0.006), (0.0024, 0.0030), (0.0024, 0.0030), "AliFrame", n=4)
        head.xform = Matrix.Identity(4)
    face.put(0.0150, 0.0040, 0.0, 0.0030, "AliFrame", out=0.0060)
    head.xform = skull
    cap_of_hair(head, CUT, (0.050, 0.050, 0.030, -0.020, -0.070, -0.080, -0.080, -0.070, -0.020, 0.030),
                [ring(CUT, 0.080, grow=1.12, shift=(0, 0.004), tilt=0.03), ring(CUT, 0.132, grow=0.84, shift=(0.004, 0.010), tilt=0.05)], "AliHair", "AliHair")
    head.xform = skull
    for k, (x, y, z, r) in enumerate(((-0.040, -0.074, 0.078, 0.028), (0.014, -0.082, 0.088, 0.030), (0.056, -0.050, 0.080, 0.028), (0.080, 0.012, 0.060, 0.030), (-0.082, 0.004, 0.066, 0.031),
                                     (0.030, -0.020, 0.140, 0.034), (-0.030, 0.012, 0.142, 0.036), (0.040, 0.070, 0.112, 0.036), (-0.050, 0.076, 0.098, 0.034), (0.000, 0.106, 0.050, 0.034), (0.066, 0.076, 0.020, 0.030), (-0.070, 0.070, 0.010, 0.030))):
        lump(head, kit._matrix((x, y, z), (k * 37, k * 53, k * 71)), r, "AliHair")
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.084, 0.002)), (0, -0.14, 0.86), neck.z + 0.240, "pupil_ali.glb")


def teacher():
    m = Person("Teacher")
    legs = m.piece("Legs", (0, 0, 0.0))
    sole = [(y * 1.02, z * (1.7 if y > 0 else 1.0)) for y, z in SOLE]
    upper = [(0.066, 0.040), (0.058, 0.074), (0.020, 0.066), (-0.040, 0.050), (-0.106, 0.046), (-0.156, 0.040), (-0.168, 0.024)]
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.112, -0.050, 16.0), ("R", -1.0, -0.078, 0.020, -8.0)):
        prism(legs, (sx * 0.074, 0.0, 0.60), (fx, fy + 0.012, 0.075), (0.056, 0.060), (0.034, 0.038), "TeacherTights", phase=0.5)
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, sole, upper, 0.036, "TeacherShoe", "TeacherSole", 0.0)
    skirt = [
        (0.450, (0.110, 0.176, (0.186, -0.116), (0.216, 0.010), (0.180, 0.140), 0.100, 0.176)),
        (0.700, (0.090, 0.148, (0.166, -0.096), (0.194, 0.006), (0.160, 0.122), 0.086, 0.156)),
        (0.900, (0.074, 0.124, (0.142, -0.080), (0.166, 0.004), (0.142, 0.104), 0.074, 0.134)),
        (1.000, (0.066, 0.110, (0.118, -0.072), (0.138, 0.002), (0.120, 0.086), 0.066, 0.112)),
    ]
    loft(legs, [body_ring(z, shape, dx=0.010) for z, shape in skirt], "TeacherSkirt", (DARK, "TeacherSkirt"))

    torso = m.piece("Torso", (0.0, 0.006, 0.980))
    rows = [       # a long cardigan, to the thighs
        (0.720, (0.092, 0.162, (0.176, -0.108), (0.206, 0.006), (0.172, 0.134), 0.092, 0.170), 0.000),
        (0.900, (0.080, 0.138, (0.154, -0.092), (0.178, 0.004), (0.152, 0.114), 0.082, 0.146), 0.000),
        (1.060, (0.070, 0.118, (0.128, -0.080), (0.148, 0.002), (0.128, 0.092), 0.070, 0.120), -0.002),
        (1.220, (0.076, 0.134, (0.136, -0.086), (0.158, 0.006), (0.138, 0.092), 0.072, 0.122), -0.008),
        (1.340, (0.060, 0.106, (0.128, -0.064), (0.162, 0.010), (0.142, 0.090), 0.076, 0.122), -0.016),
        (1.405, (0.046, 0.078, (0.098, -0.050), (0.132, 0.012), (0.116, 0.076), 0.064, 0.104), -0.022),
        (1.440, (0.040, 0.062, (0.058, -0.046), (0.070, 0.008), (0.060, 0.054), 0.036, 0.072), -0.030),
    ]
    tr = [body_ring(z, shape, dy=dy) for z, shape, dy in rows]
    loft(torso, tr, lambda band, s: "TeacherBlouse" if s == 0 and band > 0 else "TeacherSkirt" if s == 0 else "TeacherWoolDark" if band == 0 and s in (3, 7) else "TeacherWool", (DARK, "TeacherBlouse"))
    # the edges of the cardigan that hang open, one lower than the other
    for sx, low in ((1, 0.700), (-1, 0.672)):
        edge = [tr[k][1 if sx > 0 else 0] for k in range(6)]
        for a, b in zip(edge[:-1], edge[1:]):
            prism(torso, a if a.z > 0.75 else Vector((a.x, a.y, low)), b, (0.016, 0.008), (0.016, 0.008), "TeacherWoolDark", n=4, phase=0.5, caps=("TeacherWoolDark", None))
    slab(torso, kit._matrix((-0.166, -0.066, 0.845), (0, 0, -52)), [(-0.070, 0.050, 0.008, 0, 0), (0.050, 0.052, 0.012, 0, -0.004)], "TeacherWoolDark", ("TeacherWoolDark", DARK))
    neck = Vector((0.0, -0.052, 1.500))
    prism(torso, (0, -0.030, 1.410), neck + Vector((0, -0.006, 0.030)), (0.046, 0.046), (0.043, 0.044), "TeacherSkin")
    flap(torso, [Vector(p) for p in ((0.012, -0.112, 1.390), (0.052, -0.082, 1.440), (0.070, -0.070, 1.400), (0.050, -0.112, 1.352))], 0.006, "TeacherBlouse")
    flap(torso, [Vector(p) for p in ((-0.012, -0.112, 1.390), (-0.046, -0.120, 1.350), (-0.070, -0.074, 1.402), (-0.050, -0.082, 1.442))], 0.006, "TeacherBlouse")
    # reading glasses on a string
    drop = [Vector((0.058, -0.076, 1.440)), Vector((0.052, -0.146, 1.330)), Vector((0.010, -0.162, 1.236))]
    for sx in (1, -1):
        line = [Vector((p.x * sx, p.y, p.z)) for p in drop]
        for a, b in zip(line[:-1], line[1:]):
            prism(torso, a, b, (0.0026, 0.0026), (0.0026, 0.0026), "TeacherCord", n=3)
        slab(torso, kit._matrix((sx * 0.024, -0.164, 1.222), (6, 0, 0)), [(-0.013, 0.018, 0.0025, 0, 0), (0.012, 0.021, 0.0025, 0, 0)], "TeacherFrame", ("TeacherFrame", "TeacherFrame"))

    pose = {
        # a board with the list held to her side, and a pencil in the hand that is asked to wait
        "L": ((0.250, 0.030, 1.110), (0.120, -0.166, 1.050), (-0.90, -0.30, 0.10), (0.30, -1.0, 0.10), (0.1, -0.2, 1), (36.0, 40.0)),
        "R": ((-0.232, 0.060, 1.100), (-0.190, -0.128, 0.960), (0.20, -1.0, -0.20), (-1.0, -0.1, 0.30), (0.2, -0.2, 1), (44.0, 50.0)),
    }
    for name, sx in (("L", 1.0), ("R", -1.0)):
        elbow, wrist, fingers, back, thumb, curl = pose[name]
        shoulder = Vector((sx * 0.150, -0.008, 1.366))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.060, 0.050, "TeacherWool")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow - along * 0.006, wrist - along * 0.030, (0.050, 0.048), (0.042, 0.042), "TeacherWool", side=(0, 0, 1), phase=0.5, caps=("TeacherWool", "TeacherWoolDark"))
        prism(fore, wrist - along * 0.044, wrist + along * 0.004, (0.0225, 0.0250), (0.0205, 0.0235), "TeacherSkin", side=(0, 0, 1), phase=0.5)
        held = m.piece("Hand" + name, wrist)
        frame = hand(m, held, name, wrist, fingers, back, thumb, "TeacherSkin", wide=0.90, long=1.00, thick=0.95, curl=curl, knuckle="TeacherSkinRed")
        if sx > 0:
            board = Matrix.Translation(Vector((0.046, -0.176, 1.150))) @ kit._matrix((0, 0, 0), (10, 0, 14))
            slab(held, board, [(-0.155, 0.112, 0.003, 0, 0), (0.160, 0.112, 0.003, 0, 0)], "TeacherBoard", ("TeacherBoard", "TeacherBoard"))
            slab(held, board @ Matrix.Translation((0.002, -0.005, -0.006)), [(-0.146, 0.103, 0.0012, 0, 0), (0.146, 0.103, 0.0012, 0, 0)], "TeacherPaper", ("TeacherPaper", "TeacherPaper"))
            for k, wide in enumerate((0.130, 0.156, 0.148, 0.160, 0.120)):       # whose turn it is, from too far off to read
                slab(held, board @ Matrix.Translation(((wide - 0.176) * 0.5, -0.0066, 0.094 - 0.040 * k - (0.012 if k else 0.0))), [(-0.0035, wide * 0.5, 0.0004, 0, 0), (0.0035, wide * 0.5, 0.0004, 0, 0)], "TeacherSkirt")
            slab(held, board @ Matrix.Translation((0, -0.006, 0.146)), [(-0.012, 0.040, 0.006, 0, 0), (0.014, 0.034, 0.005, 0, 0)], "TeacherFrame", ("TeacherFrame", "TeacherFrame"))
        else:
            grip = at(frame, (0.010, -0.030, 0.060))
            prism(held, grip + Vector((-0.012, 0.030, -0.060)), grip + Vector((0.012, -0.034, 0.096)), (0.0042, 0.0042), (0.0042, 0.0042), "TeacherCord", n=5, caps=("PeopleDark", "TeacherPaper"))

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.104, 0.016, 2.0, 4.0, 0.0)
    face = Face(head, skull, [
        (-0.118, (0.016, 0.062, (0.030, -0.046), (0.040, 0.000), (0.037, 0.034), 0.022, 0.046)),
        (-0.086, (0.026, 0.080, (0.050, -0.050), (0.062, 0.002), (0.055, 0.050), 0.030, 0.068)),
        (-0.026, (0.028, 0.084, (0.066, -0.052), (0.073, 0.008), (0.066, 0.062), 0.034, 0.084)),
        (0.014, (0.034, 0.081, (0.060, -0.056), (0.072, 0.010), (0.066, 0.066), 0.036, 0.088)),
        (0.070, (0.034, 0.074, (0.052, -0.050), (0.067, 0.010), (0.060, 0.064), 0.034, 0.086)),
        (0.108, (0.024, 0.044, (0.040, -0.030), (0.050, 0.010), (0.044, 0.048), 0.026, 0.062)),
    ], lambda band, s: "TeacherSkinRed" if band == 1 and s in (1, 9) else "TeacherSkin")
    face.nose((0.000, 0.003, 0.018), (0.000, 0.034, -0.024), (0.013, 0.0, -0.034), (-0.013, 0.0, -0.034), "TeacherSkin", "TeacherSkinRed")
    for sx in (1, -1):
        face.put(0.0145, 0.0070, sx * 0.0275, 0.0080, DARK)
        face.put(0.0260, 0.0045, sx * 0.0290, 0.0145, "TeacherSkin", spin=sx * -7, out=0.0045)
        face.put(0.0290, 0.0045, sx * 0.0300, 0.0320 + (0.004 if sx < 0 else 0.0), "TeacherHair", spin=sx * 6, out=0.0030)
        face.line(0.0024, 0.0260, sx * 0.0320, -0.0440, "TeacherSkinRed", spin=sx * 14, out=0.0022)
    face.put(0.0320, 0.0070, 0.0, -0.0620, "TeacherLips", spin=0)
    face.line(0.0340, 0.0018, 0.0, -0.0610, DARK, spin=0)
    cut = outline(0.036, 0.090, (0.066, -0.060), (0.082, 0.010), (0.076, 0.072), 0.044, 0.100)
    cap_of_hair(head, cut, (0.066, 0.060, 0.012, -0.074, -0.094, -0.096, -0.096, -0.094, -0.078, 0.004),
                [ring(cut, 0.030, grow=1.12, shift=(0, 0.006), tilt=0.02), ring(cut, 0.090, grow=1.06, shift=(0, 0.006), tilt=0.04), ring(cut, 0.134, grow=0.70, shift=(-0.006, 0.012), tilt=0.08)],
                lambda band, s: "TeacherHairLight" if s in (1, 9) or (s == 5 and band == 1) else "TeacherHair", "TeacherHairLight")
    head.xform = skull
    # the other pair, that she looks for
    for sx in (1, -1):
        slab(head, kit._matrix((sx * 0.030, -0.056, 0.128), (-52, 0, 0)), [(-0.015, 0.021, 0.003, 0, 0), (0.014, 0.024, 0.003, 0, 0)], "TeacherFrame", ("TeacherFrame", "TeacherFrame"))
        prism(head, (sx * 0.052, -0.050, 0.120), (sx * 0.084, 0.030, 0.070), (0.0026, 0.0032), (0.0026, 0.0032), "TeacherFrame", n=4)
    head.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.086, 0.009)), (0, -0.16, 1.24), 1.745, "school_teacher.glb")


write_materials()
only = [name for name in os.environ.get("ONLY", "").split(",") if name]
for make in (moa, linus, sara, josef, erik, ali, teacher):
    if not only or make.__name__ in only:
        make()
print("SCHOOL_CLASS_OK")
