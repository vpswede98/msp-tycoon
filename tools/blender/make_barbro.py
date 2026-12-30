"""Barbro Lind, 71, and what she has with her. Exports four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_barbro.py

barbro.glb             Stands, bent a little forward. Origin on the floor between her boots.
barbro_trolley.glb     The tartan shopping trolley. Origin on the floor under the middle of the bag; the handle is behind it (+Y).
barbro_laptop.glb      Her grandson's old computer without its lid. Keys face -Y, Port_01 on the left side (-X). Origin under the middle.
barbro_laptop_lid.glb  The lid with the part Screen, with the same origin.

Faces -Y, her left is +X. What says who she is: the clear plastic rain hood over hair that has been set, though it rains no more, and
the light coat with every button one hole wrong, so that one side hangs lower. She is as small as Micke's crates with a crate on top.
The trolley has carried more than it was made for: one wheel comes from a pram.

Built as make_people_2.py builds the others, with the same parts and markers.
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
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Face, Person, body_ring, cap_of_hair, flap, hand, loft, lump, prism, shoe, side_quad, skull_at, upper_arm  # noqa: E402
from make_friend import at, on_quad, outline, oval, ring  # noqa: E402
import make_people_2  # noqa: E402
kit.Model.export = _export

BARBRO = {
    "BarbroSkin": ("#CFA594", 0.64, SKIN),
    "BarbroSkinRed": ("#BE8676", 0.62, SKIN),          # cheeks, nose and knuckles: she has walked from the bus
    "BarbroLips": ("#A8564F", 0.55, SKIN),
    "BarbroHair": ("#CBC7BE", 0.9, HAIR),
    "BarbroHairShade": ("#A5A099", 0.92, HAIR),
    "BarbroBrow": ("#9A948A", 0.9, HAIR),
    "BarbroCoat": ("#BCAE8E", 0.82, CLOTH),
    "BarbroCoatShade": ("#94876B", 0.86, CLOTH),
    "BarbroCoatInside": ("#5A5140", 0.9, CLOTH),
    "BarbroButton": ("#4A3524", 0.4, PLAIN),
    "BarbroScarf": ("#5E6F8C", 0.8, CLOTH),
    "BarbroSkirt": ("#4C4A52", 0.95, WOOL),
    "BarbroTights": ("#8A7566", 0.85, CLOTH),
    "BarbroBoot": ("#3A3230", 0.6, {"dust": 0.2, "rough_var": 0.3}),
    "TrolleyRed": ("#7E2F2C", 0.88, CLOTH),
    "TrolleyGreen": ("#2F4638", 0.88, CLOTH),
    "TrolleyCream": ("#C8BC9C", 0.88, CLOTH),
    "TrolleyTube": ("#8E908C", 0.4, {"dust": 0.15, "metallic": 0.7}),
    "TrolleyRubber": ("#2A2928", 0.85, {"dust": 0.3}),
    "TrolleyPram": ("#D8D3C4", 0.6, {"dust": 0.25}),
    "GrandsonGrey": ("#7C7F80", 0.5, {"dust": 0.1, "speckle": 0.15}),
    "GrandsonDark": ("#3A3C3E", 0.55, {"dust": 0.1}),
}
for _name, (_colour, _rough, _extra) in BARBRO.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
kit.MATERIALS["BarbroPlastic"] = ("#DDE4E4", 0.0, 0.12, 0.0, 0.22)
OUT = kit.out_dir(sys.argv)
DARK = "PeopleDark"
HOME = Matrix.Identity(4)


def write_materials():
    make_people_2.PEOPLE = BARBRO
    make_people_2.write_materials()
    with open(os.path.join(make_people_2.MATERIAL_OUT, "BarbroPlastic.tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("""[gd_resource type="StandardMaterial3D" format=3]

[resource]
resource_name = "BarbroPlastic"
transparency = 1
cull_mode = 2
albedo_color = Color(0.86, 0.89, 0.89, 0.2)
roughness = 0.14
metallic_specular = 0.6
""")


def barbro():
    m = Person("Barbro")
    legs = m.piece("Legs", (0, 0, 0))
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.080, 0.012, 14.0), ("R", -1.0, -0.074, -0.010, -9.0)):
        ankle = Vector((fx, fy + 0.012, 0.150))
        prism(legs, (sx * 0.070, 0.012, 0.420), ankle, (0.050, 0.054), (0.037, 0.043), "BarbroTights", phase=0.5)
        foot = m.piece("Shoe" + name, (fx, fy, 0))
        # short boots with a zip, and a cuff that stands off
        prism(foot, (fx, fy + 0.014, 0.050), (fx, fy + 0.014, 0.176), (0.046, 0.050), (0.053, 0.056), "BarbroBoot", phase=0.5, caps=(None, DARK))
        shoe(foot, fx, fy, yaw,
             [(0.066, 0.0), (0.066, 0.030), (0.012, 0.024), (-0.070, 0.014), (-0.164, 0.014), (-0.168, 0.0)],
             [(0.062, 0.026), (0.056, 0.092), (0.012, 0.100), (-0.046, 0.084), (-0.104, 0.058), (-0.152, 0.044), (-0.164, 0.012)],
             0.041, "BarbroBoot", DARK, 0.0)
    skirt = [
        (0.355, (0.078, 0.140, (0.142, -0.096), (0.172, 0.004), (0.142, 0.110), 0.076, 0.146), 0.006, 0.010),
        (0.640, (0.066, 0.118, (0.120, -0.078), (0.150, 0.004), (0.120, 0.090), 0.064, 0.122), 0.002, 0.0),
        (0.850, (0.050, 0.080, (0.086, -0.056), (0.104, 0.002), (0.086, 0.062), 0.046, 0.080), 0.000, 0.0),
    ]
    loft(legs, [body_ring(z, s, dy=dy, roll=roll) for z, s, dy, roll in skirt], "BarbroSkirt", caps=(DARK, None))

    waist = Vector((0, 0.010, 0.850))
    torso = m.piece("Torso", waist)
    # the coat widens to the hem; from the waist up she leans over whatever she is looking at
    rows = [
        (0.462, (0.090, 0.186, (0.176, -0.128), (0.214, 0.004), (0.172, 0.138), 0.086, 0.186), 0.004, 0.024),
        (0.640, (0.086, 0.170, (0.164, -0.114), (0.200, 0.004), (0.160, 0.124), 0.082, 0.166), 0.002, 0.014),
        (0.850, (0.078, 0.142, (0.146, -0.092), (0.176, 0.004), (0.142, 0.104), 0.076, 0.136), -0.004, 0.004),
        (1.010, (0.078, 0.142, (0.142, -0.090), (0.170, 0.006), (0.142, 0.104), 0.078, 0.140), -0.026, 0.0),
        (1.120, (0.072, 0.130, (0.140, -0.080), (0.172, 0.010), (0.146, 0.108), 0.080, 0.146), -0.046, -0.006),
        (1.205, (0.052, 0.092, (0.108, -0.056), (0.150, 0.014), (0.122, 0.094), 0.066, 0.126), -0.064, -0.012),
        (1.256, (0.040, 0.066, (0.064, -0.044), (0.078, 0.010), (0.068, 0.062), 0.042, 0.086), -0.078, 0.0),
    ]
    tr = [body_ring(z, s, dy=dy, roll=roll) for z, s, dy, roll in rows]
    loft(torso, tr, lambda band, side: "BarbroCoat", caps=("BarbroCoatInside", None))
    # The front edge, and buttons in the holes above their own: her left side hangs a hand's breadth lower at the hem and stands up at the neck.
    edge = []
    for band in range(6):
        a, b, c, d = side_quad(tr, band, 0)
        u, v = 0.5 - 0.020 / (b - a).length, 0.5 - 0.020 / (c - d).length
        n = Vector((0, -0.0050, 0))
        torso.poly([a.lerp(b, u) + n, a.lerp(b, 0.985) + n, d.lerp(c, 0.985) + n, d.lerp(c, v) + n], "BarbroCoat")
        torso.poly([a.lerp(b, u - 0.02) + n * 0.4, a.lerp(b, u) + n, d.lerp(c, v) + n, d.lerp(c, v - 0.02) + n * 0.4], "BarbroCoatShade")
        edge.append((a.lerp(b, u) + n, a.lerp(b, 0.985) + n))
    low = Vector((0, 0.002, -0.046))
    right, left = edge[0]
    corner = tr[0][2] + Vector((0.004, -0.004, 0))
    loft(torso, [[right, left, corner], [right + low, left + low * 0.92, corner + low * 0.35]], "BarbroCoat", caps=(None, "BarbroCoatInside"))
    for band, v, dx in ((1, 0.30, 0.062), (2, 0.12, 0.050), (2, 0.86, 0.040), (3, 0.78, 0.030), (4, 0.70, 0.018)):
        spot = on_quad(*side_quad(tr, band, 0), 0.5 + dx, v)
        loft(torso, [[spot @ Vector((x, -0.004, z)) for x, z in oval(6, 0.0145, 0.0145)], [spot @ Vector((x, -0.0125, z)) for x, z in oval(6, 0.0130, 0.0130)]], "BarbroButton", (None, "BarbroButton"))
        # the cloth is pulled aslant from each of them
        torso.poly([spot @ Vector(p) for p in ((-0.062, -0.0050, -0.016), (-0.014, -0.0060, -0.003), (-0.014, -0.0060, 0.003))], "BarbroCoatShade")
    # and one hole at the top with nothing in it
    spot = on_quad(*side_quad(tr, 5, 0), 0.62, 0.30)
    torso.poly([spot @ Vector(p) for p in ((-0.012, -0.0070, -0.002), (0.012, -0.0070, -0.002), (0.012, -0.0070, 0.002), (-0.012, -0.0070, 0.002))], DARK)
    # pockets, one flap tucked in
    for side, u, tall in ((1, 0.55, 0.046), (9, 0.45, 0.016)):
        spot = on_quad(*side_quad(tr, 1, side), u, 0.55, spin=4 if side == 1 else -3)
        loft(torso, [[spot @ Vector((x, 0.003, z)) for x, z in ((-0.052, -tall), (0.052, -tall), (0.054, 0), (-0.054, 0))],
                     [spot @ Vector((x, -0.007, z)) for x, z in ((-0.050, -tall), (0.050, -tall), (0.052, 0), (-0.052, 0))]], "BarbroCoatShade", (None, "BarbroCoat"))

    neck = Vector((0.0, -0.104, 1.322))
    prism(torso, (0, -0.074, 1.236), neck + Vector((0, -0.006, 0.026)), (0.047, 0.047), (0.043, 0.045), "BarbroSkin")
    # a scarf round the neck, tucked in, and the collar over it: one point flat, the other standing
    loft(torso, [ring(outline(0.036, 0.066, (0.058, -0.046), (0.068, 0.006), (0.060, 0.052), 0.038, 0.074), 1.238, shift=(0, -0.076)),
                 ring(outline(0.034, 0.066, (0.056, -0.046), (0.064, 0.004), (0.054, 0.046), 0.034, 0.062), 1.288, shift=(0, -0.090), tilt=0.10)], "BarbroScarf", caps=(None, "BarbroScarf"))
    flap(torso, [(0.004, -0.146, 1.262), (0.056, -0.118, 1.286), (0.092, -0.112, 1.244), (0.052, -0.160, 1.190)], 0.007, "BarbroCoat")
    flap(torso, [(-0.004, -0.146, 1.250), (-0.054, -0.120, 1.272), (-0.088, -0.110, 1.236), (-0.044, -0.158, 1.178)], 0.007, "BarbroCoat")

    # her left hand on the handle of the trolley, the right one closed over the front of the coat
    for name, sx, elbow, wrist, fingers, back, thumb, curl in (
            ("L", 1.0, (0.246, 0.050, 0.972), (0.306, -0.112, 0.900), (0.10, -0.92, -0.36), (0.25, -0.34, 0.90), (-1, -0.2, -0.3), (58.0, 74.0)),
            ("R", -1.0, (-0.226, -0.030, 0.952), (-0.074, -0.222, 0.978), (0.93, -0.22, 0.20), (-0.26, -0.90, 0.10), (0.2, -0.2, 1), (34.0, 58.0))):
        shoulder = Vector((sx * 0.150, -0.036, 1.162 + sx * -0.005))
        elbow, wrist = Vector(elbow), Vector(wrist)
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.062, 0.055, "BarbroCoat")
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        prism(fore, elbow, wrist - along * 0.030, (0.054, 0.052), (0.049, 0.046), "BarbroCoat", side=(0, 0, 1), extend=(0.020, 0.0), caps=("BarbroCoat", "BarbroCoatInside"))
        prism(fore, wrist - along * 0.080, wrist - along * 0.056, (0.0535, 0.0505), (0.0525, 0.0495), "BarbroCoatShade", side=(0, 0, 1))
        hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "BarbroSkin", wide=0.86, long=0.90, thick=0.96, curl=curl, knuckle="BarbroSkinRed", spread=0.85)

    head = m.piece("Head", neck)
    skull = skull_at(neck, 0.100, 0.022, 2.0, 2.0, 4.0)
    face = Face(head, skull, [
        (-0.108, (0.018, 0.066, (0.036, -0.046), (0.045, -0.002), (0.042, 0.032), 0.024, 0.046)),
        (-0.078, (0.026, 0.080, (0.054, -0.050), (0.066, 0.004), (0.058, 0.048), 0.032, 0.066)),
        (-0.026, (0.028, 0.083, (0.066, -0.052), (0.077, 0.008), (0.068, 0.060), 0.034, 0.082)),
        (0.006, (0.032, 0.085, (0.069, -0.056), (0.079, 0.010), (0.070, 0.066), 0.036, 0.088)),
        (0.050, (0.034, 0.081, (0.058, -0.054), (0.073, 0.010), (0.066, 0.066), 0.036, 0.088)),
        (0.088, (0.028, 0.056, (0.044, -0.038), (0.056, 0.010), (0.050, 0.052), 0.030, 0.068)),
    ], lambda band, s: "BarbroSkinRed" if band == 1 and s in (1, 9) else "BarbroSkin")
    face.nose((0.000, 0.003, 0.012), (0.002, 0.030, -0.028), (0.013, 0.0, -0.034), (-0.012, 0.0, -0.034), "BarbroSkin", "BarbroSkinRed")
    for sx, up in ((1, 0.0), (-1, -0.002)):
        face.put(0.0150, 0.0085, sx * 0.0280, 0.0030, DARK)
        face.put(0.0230, 0.0062, sx * 0.0290, 0.0100 + up, "BarbroSkin", spin=sx * -8, out=0.0042)
        face.put(0.0200, 0.0040, sx * 0.0280, -0.0055, "BarbroSkinRed", spin=sx * 4, out=0.0020)
        face.put(0.0240, 0.0036, sx * 0.0290, 0.0275 - up, "BarbroBrow", spin=sx * -7)
        face.line(0.0028, 0.0190, sx * 0.0235, -0.0500, "BarbroSkinRed", spin=sx * 24, out=0.0012)
    face.put(0.0300, 0.0062, 0.001, -0.0600, "BarbroLips", spin=-2)
    face.line(0.0350, 0.0018, 0.001, -0.0590, DARK, spin=-2)
    for sx in (-1, 1):       # the corners go up a little by themselves
        face.line(0.0080, 0.0018, sx * 0.0195, -0.0572 - 0.0006 * sx, DARK, spin=sx * 34)
    # Hair that somebody has set: rolls in rows from the forehead back. Now she does it herself, and behind one ear it did not hold.
    shape = [(-0.010, -0.086), (0.010, -0.086), (0.054, -0.070), (0.0840, 0.000), (0.078, 0.066), (0.040, 0.096), (-0.040, 0.096), (-0.078, 0.066), (-0.0840, 0.000), (-0.054, -0.070)]
    cap_of_hair(head, shape, (0.062, 0.062, 0.018, -0.034, -0.066, -0.074, -0.074, -0.066, -0.034, 0.018),
                [ring(shape, 0.070, grow=1.10, shift=(0, 0.004)), ring(shape, 0.112, grow=0.66, shift=(0, 0.010))], "BarbroHair", "BarbroHair")
    head.xform = HOME
    roll = 0
    for z, grow, spots in ((0.072, 1.10, (-0.075, -0.040, 0.0, 0.040, 0.075)), (0.030, 1.10, (-0.094, 0.095)), (-0.018, 1.08, (-0.092, 0.093))):
        for x in spots:
            y = -0.088 + 0.070 * (abs(x) / 0.078) ** 2 if z > 0.05 else (-0.028 if z > 0 else 0.012)
            turn = kit._matrix((x, y, z + 0.005 * math.sin(roll * 2.3)), (12 * math.sin(roll), 20 * math.cos(roll * 1.7), -math.degrees(math.atan2(x, 0.09))))
            lump(head, skull @ turn, 0.026 + 0.003 * (roll % 3), "BarbroHair" if roll % 4 else "BarbroHairShade")
            roll += 1
    lump(head, skull @ kit._matrix((-0.074, 0.056, -0.066), (30, 20, 0)), 0.020, "BarbroHairShade")
    # The rain hood: folded like a fan the rest of the year, so it stands in pleats, and is tied under the chin.
    front, back = [], []
    pleats = 13
    for i in range(pleats):
        a = math.radians(-128.0 + 256.0 * i / (pleats - 1))
        out = 1.0 + (0.045 if i % 2 else -0.012)
        x, z = math.sin(a) * 0.112 * out, math.cos(a) * 0.118 * out + 0.018
        front.append(skull @ Vector((x, -0.060 - 0.022 * max(math.cos(a), 0.0), z)))
        back.append(skull @ Vector((x * 0.93, 0.074, z * 0.90 - 0.004)))
    end = skull @ Vector((0, 0.122, 0.010))
    for i in range(pleats - 1):
        head.poly([front[i], front[i + 1], back[i + 1], back[i]], "BarbroPlastic")
        head.poly([back[i], back[i + 1], end], "BarbroPlastic")
    knot = skull @ Vector((0.006, -0.066, -0.126))
    for p in (front[0], front[-1]):
        prism(head, p, knot, (0.0035, 0.0022), (0.0035, 0.0022), "TrolleyCream", n=4)
    for x, z in ((0.030, -0.018), (-0.026, -0.024)):
        prism(head, knot, knot + Vector((x, -0.010, z)), (0.0045, 0.0025), (0.0060, 0.0022), "TrolleyCream", n=4, caps=(None, "TrolleyCream"))
    eyes = at(skull, (0.0, -0.088, 0.005))
    m.finish(eyes, (0, -0.20, 1.04), 1.560, "barbro.glb")


def trolley():
    m = kit.Model("BarbroTrolley")
    b = m.root
    w, d, z0, z1 = 0.330, 0.240, 0.165, 0.720
    # the frame, bent from one tube, with the grip across the top
    for sx in (-1, 1):
        b.tube([(sx * 0.130, 0.140, 0.085), (sx * 0.130, 0.146, 0.560), (sx * 0.128, 0.168, 0.800), (sx * 0.122, 0.206, 0.870)], 0.0085, "TrolleyTube", segs=8, step=0.05)
        b.tube([(sx * 0.120, 0.120, 0.150), (sx * 0.120, -0.105, 0.150), (sx * 0.116, -0.118, 0.012)], 0.0075, "TrolleyTube", segs=8, step=0.04)
        b.cyl(0.013, 0.014, (sx * 0.116, -0.118, 0.0), "TrolleyRubber", segs=10)
    b.tube([(-0.122, 0.206, 0.870), (0.122, 0.206, 0.870)], 0.0085, "TrolleyTube", segs=8, smooth=False)
    b.tube([(-0.088, 0.206, 0.870), (0.088, 0.206, 0.870)], 0.0145, "TrolleyRubber", segs=10, smooth=False)
    b.tube([(-0.190, 0.140, 0.085), (0.196, 0.140, 0.085)], 0.0055, "TrolleyTube", segs=8, smooth=False)
    # Two wheels, and only one of them came with it.
    b.lathe([(0, -0.013), (0.066, -0.013), (0.080, -0.010), (0.085, 0.0), (0.080, 0.010), (0.066, 0.013), (0, 0.013)], "TrolleyRubber", loc=(-0.172, 0.140, 0.085), rot=(0, 90, 0), segs=22)
    b.lathe([(0, -0.0145), (0.052, -0.0145), (0.052, 0.0145), (0, 0.0145)], "TrolleyRed", loc=(-0.172, 0.140, 0.085), rot=(0, 90, 0), segs=16)
    b.lathe([(0.066, -0.009), (0.078, -0.011), (0.0850, 0.0), (0.078, 0.011), (0.066, 0.009), (0.066, -0.009)], "TrolleyPram", loc=(0.180, 0.140, 0.085), rot=(0, 90, 0), segs=26)
    b.cyl(0.015, 0.030, (0.165, 0.140, 0.085), "TrolleyTube", rot=(0, 90, 0), segs=12, bevel=0.002)
    for k in range(9):
        a = math.radians(40 * k + 7)
        b.tube([(0.180, 0.140 + 0.012 * math.cos(a), 0.085 + 0.012 * math.sin(a)), (0.180, 0.140 + 0.068 * math.cos(a), 0.085 + 0.068 * math.sin(a))], 0.0018, "TrolleyTube", segs=5, smooth=False)
    # the bag: fuller at the bottom, a dent on one side, the lid not quite closed over what is in it
    def round_box(z, hw, hd, dx=0.0, dy=0.0, cut=0.030):
        return [Vector((x + dx, y + dy, z)) for x, y in ((-hw + cut, -hd), (hw - cut, -hd), (hw, -hd + cut), (hw, hd - cut), (hw - cut, hd), (-hw + cut, hd), (-hw, hd - cut), (-hw, -hd + cut))]
    rings = [round_box(z0, 0.150, 0.108), round_box(z0 + 0.05, w / 2 + 0.004, d / 2 + 0.002), round_box(0.420, w / 2 - 0.004, d / 2 - 0.006, 0.004), round_box(z1, w / 2 - 0.010, d / 2 - 0.004, -0.004)]
    loft(b, rings, "TrolleyRed", caps=(DARK, DARK))
    for band in range(3):
        for side in (0, 1, 2, 4, 6, 7):
            p, q, r, s = side_quad(rings, band, side)
            n = (q - p).cross(s - p).normalized() * 0.0012
            marks = ((0.10, 0.24, "TrolleyGreen"), (0.30, 0.325, "TrolleyCream"), (0.60, 0.74, "TrolleyGreen"), (0.80, 0.825, "TrolleyCream")) if side in (0, 2, 4, 6) else ((0.3, 0.6, "TrolleyGreen"),)
            for u0, u1, mat in marks:
                b.poly([p.lerp(q, u0) + n, p.lerp(q, u1) + n, s.lerp(r, u1) + n, s.lerp(r, u0) + n], mat)
    for z, tall, mat in ((0.262, 0.034, "TrolleyGreen"), (0.312, 0.006, "TrolleyCream"), (0.402, 0.034, "TrolleyGreen"), (0.452, 0.006, "TrolleyCream"), (0.542, 0.034, "TrolleyGreen"), (0.592, 0.006, "TrolleyCream"), (0.668, 0.030, "TrolleyGreen")):
        def cut(h):
            for lo, hi in zip(rings[:-1], rings[1:]):
                if lo[0].z <= h <= hi[0].z:
                    return [i.lerp(j, (h - lo[0].z) / (hi[0].z - lo[0].z)) for i, j in zip(lo, hi)]
        lower, upper = cut(z), cut(z + tall)
        middle = Vector((0, 0, 0))
        grow = lambda v: Vector((v.x * 1.012, v.y * 1.016, v.z))  # noqa: E731
        loft(b, [[grow(v) for v in lower], [grow(v) for v in upper]], mat)
    b.xform = kit._matrix((0.0, 0.116, z1 + 0.004), (5.0, 2.0, 0))
    lid = [[Vector((x, y - 0.122, z)) for x, y in ((-0.168, -0.132), (0.168, -0.132), (0.170, 0.122), (-0.170, 0.122))] for z in (0.0,)]
    lid = [[v + Vector((0, 0, -0.050)) if v.y < -0.2 else v for v in lid[0]], [v * 1.0 + Vector((0, 0, 0.016)) for v in lid[0]], [Vector((v.x * 0.90, (v.y + 0.122) * 0.88 - 0.122, 0.026)) for v in lid[0]]]
    loft(b, lid, "TrolleyRed", caps=(None, "TrolleyRed"))
    b.box((0.034, 0.006, 0.070), (0.010, -0.2590, -0.030), "TrolleyRubber", bevel=0.002)
    b.box((0.026, 0.008, 0.018), (0.010, -0.2600, -0.052), "TrolleyTube", bevel=0.002)
    b.xform = HOME
    # an umbrella down the side of it, just in case
    b.tube([(-0.180, 0.030, 0.240), (-0.176, 0.050, 0.700)], 0.015, "GittanBlouse", segs=8, smooth=False)
    b.tube([(-0.176, 0.050, 0.700), (-0.175, 0.055, 0.790), (-0.175, 0.040, 0.822), (-0.175, 0.014, 0.818), (-0.175, 0.010, 0.796)], 0.0075, "BarbroButton", segs=8, step=0.02)
    m.export(os.path.join(OUT, "barbro_trolley.glb"))


HINGE = kit._matrix((0, 0.128, 0.036), (-17, 0, 0))


def laptop():
    """Thick and grey, from about 2002, and heavier than it looks. He was eleven when he put the sticker on it."""
    m = kit.Model("BarbroLaptop")
    b = m.root
    w, d = 0.324, 0.268
    lift, h, seg, py = 0.004, 0.038, 0.018, 0.070
    grey, deck = "GrandsonGrey", "GrandsonDark"
    b.box((w - seg, d, h - lift), (seg / 2, 0, (h + lift) / 2), grey, bevel=0.004, segs=2)
    b.box((seg + 0.004, d / 2 + py - 0.010, h - lift), (-w / 2 + seg / 2 + 0.002, (-d / 2 + py - 0.010) / 2, (h + lift) / 2), grey, bevel=0.0034, segs=2)
    b.box((seg + 0.004, d / 2 - py - 0.010, h - lift), (-w / 2 + seg / 2 + 0.002, (d / 2 + py + 0.010) / 2, (h + lift) / 2), grey, bevel=0.0034, segs=2)
    b.xform = kit._matrix((-w / 2 + 0.0006, py, 0), (0, 0, -90))
    kit.socket_frame(b, [0.0], [0.0190], 0.0, grey, -0.0125, 0.0125, lift + 0.001, h - 0.001, seg)
    kit.rj45_socket(m, b, 1, 0.0, 0.0190, 0.0, tab_up=False)
    b.box((0.0138, 0.0006, 0.0062), (0.034, -0.0003, 0.0180), "BareZinc", bevel=0.0)
    b.box((0.0120, 0.0006, 0.0044), (0.034, -0.0005, 0.0180), "PortCavity", bevel=0.0)
    b.box((0.0540, 0.0008, 0.0050), (0.086, -0.0002, 0.0140), "PortCavity", bevel=0.0)      # the slot for a card
    for i in range(7):
        b.box((0.0032, 0.0006, 0.0150), (0.130 + i * 0.0062, -0.0002, 0.0210), "PortCavity", bevel=0.0)
    b.xform = HOME
    for x, y in ((-0.136, -0.108), (0.137, -0.110), (-0.138, 0.106), (0.136, 0.108)):
        b.cyl(0.0085, lift + 0.001, (x, y, 0), "RubberBlack", segs=12)
    b.box((0.0010, 0.128, 0.0110), (w / 2 + 0.0002, -0.020, 0.0180), deck, bevel=0.0004)      # the CD drawer
    b.box((w - 0.014, d - 0.018, 0.0012), (0, -0.003, h), deck, bevel=0.0005)
    b.box((0.284, 0.102, 0.0010), (0, 0.036, h + 0.0004), "PortCavity", bevel=0.0)
    for r, (y, count, shift) in enumerate(((0.0790, 15, 0.0), (0.0600, 14, 0.006), (0.0410, 14, 0.010), (0.0220, 13, 0.018))):
        for c in range(count):
            step = (0.268 - shift) / (count - 1)
            b.box((step - 0.0018, 0.0165, 0.0030), (-0.134 + shift * 0.5 + c * step, y, h + 0.0022), grey if (r, c) in ((1, 2), (2, 1), (2, 2), (2, 3)) else "BlackPlastic", bevel=0.0008)
    x = -0.134
    for kw in (0.026, 0.019, 0.019, 0.019, 0.108, 0.019, 0.019, 0.019, 0.020):
        b.box((kw - 0.0018, 0.0165, 0.0030), (x + kw / 2 - 0.009, 0.0030, h + 0.0022), "BlackPlastic", bevel=0.0008)
        x += kw
    b.box((0.0640, 0.0440, 0.0010), (0.0, -0.0640, h + 0.0004), grey, bevel=0.0004)
    for sx in (-1, 1):
        b.box((0.0300, 0.0130, 0.0022), (sx * 0.0160, -0.0960, h + 0.0008), grey, bevel=0.0009)
    b.cyl(0.0065, 0.0020, (0.132, 0.1130, h), grey, segs=16, bevel=0.0005)
    # the sticker, with one corner picked at
    import marks
    b.xform = marks.flat((0.104, -0.076, h + 0.0009), 11)
    b.cyl(0.0270, 0.0001, (0, 0.0001, 0), "TeamBlue", rot=(90, 0, 0), segs=28)
    b.cyl(0.0190, 0.00005, (0, 0.00000, 0), "StickerWhite", rot=(90, 0, 0), segs=24)
    five = [(0.0068 * math.sin(math.radians(72 * i)), -0.0003, 0.0068 * math.cos(math.radians(72 * i))) for i in range(5)]
    b.poly(five[::-1], "PrintDark")
    for i in range(5):
        a = math.radians(72 * i)
        side, out = Vector((math.cos(a), 0, -math.sin(a))), Vector((math.sin(a), 0, math.cos(a)))
        points = [out * 0.0145 - side * 0.0040, out * 0.0145 + side * 0.0040, out * 0.0186 + side * 0.0030, out * 0.0186 - side * 0.0030]
        b.poly([p + Vector((0, -0.0003, 0)) for p in points], "PrintDark")
    b.text("VRÅNGBO IF", 0.0046, (0, -0.0004, -0.0232), "StickerWhite", bold=True)
    b.xform = HOME
    m.marker("Cable_Power", (0.118, d / 2 + 0.001, 0.018))
    m.export(os.path.join(OUT, "barbro_laptop.glb"))


def lid():
    m = kit.Model("BarbroLaptopLid")
    b = m.root
    for x in (-0.118, 0.066):
        b.cyl(0.0080, 0.052, (x, 0.124, 0.037), "GrandsonGrey", rot=(0, 90, 0), segs=12)
    b.xform = HINGE
    b.box((0.324, 0.012, 0.256), (0, 0.006, 0.128), "GrandsonGrey", bevel=0.0036, segs=2)
    b.box((0.312, 0.0010, 0.244), (0, -0.0003, 0.128), "GrandsonDark", bevel=0.0004)
    b.text("NORDIA", 0.0068, (0, -0.0012, 0.0130), "PrintLight")
    s = m.part("Screen", weighted=False)
    s.xform = HINGE
    s.quad(0.2840, 0.2130, (0, -0.0014, 0.1320), "ScreenGlass")
    b.xform = HINGE @ kit._matrix((0, 0.0122, 0), (0, 0, 180))
    b.box((0.090, 0.0001, 0.030), (-0.060, 0.00005, 0.176), "StickerWhite", rot=(0, -5, 0), bevel=0.0)
    b.text("robin", 0.0170, (-0.060, -0.0002, 0.176), "PenBlue", rot=(0, -5, 0))
    b.xform = HOME
    m.export(os.path.join(OUT, "barbro_laptop_lid.glb"))


if __name__ == "__main__":
    write_materials()
    barbro()
    trolley()
    laptop()
    lid()
