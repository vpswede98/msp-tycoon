"""Sixten Lagerlund, 71, who sells clocks and barometers by post.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sixten.py

sixten.glb          Stands: thin, straight, and with one hand laid over the other. He waits like that while the clocks strike.
sixten_sitting.glb  Sits on the stool in the packing room, whose seat is 0.56 high, with his hands on his knees.

A grey warehouse coat, buttoned, with three pens in a row. A tie, since the shop is open. Spectacles on a cord, on his chest: he only needs them
for labels. A watch on each wrist, a round one of steel and a square one of gold, and his sleeves are turned up so that he sees them both.
What does not fit: a curl of wood wool on his shoulder, which nobody has told him about.

Standing: origin on the floor between the shoes. Sitting: on the floor under the middle of the stool's seat.
He faces -Y and his left is +X. Built from the parts of make_people_2.py and make_applicants.py.
"""
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, Person, body_ring, cap_of_hair, chip, flap, hand, loft, prism, shoe, side_quad, slab, upper_arm, vee  # noqa: E402
from make_friend import at, on_quad, orient, outline, ring  # noqa: E402
from make_applicants import DARK, SOLE, UPPER, down, head, legs, wide  # noqa: E402
kit.Model.export = _export

STEEL = {"dust": 0.0, "metallic": 0.8}
COLOURS = {
    "SixtenSkin": ("#CFA58F", 0.62, SKIN), "SixtenSkinRed": ("#BE8F79", 0.62, SKIN), "SixtenLips": ("#A2766A", 0.62, SKIN),
    "SixtenHair": ("#D9D6CC", 0.92, HAIR), "SixtenHairShade": ("#B9B5AA", 0.92, HAIR),
    "SixtenCoat": ("#7F8480", 0.92, CLOTH), "SixtenCoatDark": ("#666B68", 0.92, CLOTH), "SixtenCoatWorn": ("#959A94", 0.92, CLOTH),
    "SixtenShirt": ("#D3D0C2", 0.88, CLOTH), "SixtenTie": ("#54303A", 0.85, CLOTH), "SixtenTrousers": ("#3C3B3A", 0.92, CLOTH),
    "SixtenShoe": ("#3E2A20", 0.38, PLAIN), "SixtenSole": ("#1F1B18", 0.85, PLAIN), "SixtenButton": ("#33332F", 0.5, PLAIN),
    "SixtenPenBlue": ("#2F4A78", 0.4, PLAIN), "SixtenPenRed": ("#9C3127", 0.4, PLAIN), "SixtenPencil": ("#B98E37", 0.7, PLAIN),
    "SixtenSteel": ("#A3A5A3", 0.30, STEEL), "SixtenGold": ("#B8923F", 0.30, STEEL), "SixtenDial": ("#E4E0D0", 0.45, PLAIN), "SixtenStrap": ("#24211F", 0.7, PLAIN), "SixtenStrapBrown": ("#6B4227", 0.7, PLAIN),
    "SixtenFrame": ("#4A3020", 0.35, PLAIN), "SixtenCord": ("#7E3B2C", 0.8, PLAIN), "SixtenWoodWool": ("#D2B67E", 0.9, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
kit.MATERIALS["SixtenLens"] = ("#B9CBD6", 0.0, 0.16, 0.0, 0.16)
STOOL = 0.560


def watch(part, wrist, along, back, square):
    """On the outside of his wrist, with its dial the way the back of the hand looks. The hands stand at ten to eleven, one a little after the other."""
    along, back = Vector(along).normalized(), Vector(back)
    back = (back - along * back.dot(along)).normalized()
    c = Vector(wrist) - along * 0.036
    strap = "SixtenStrapBrown" if square else "SixtenStrap"
    prism(part, c - along * 0.0095, c + along * 0.0095, (0.0315, 0.0290), (0.0310, 0.0285), strap, n=8, side=back.cross(along), phase=0.5)
    face = Matrix.Translation(c + back * 0.0275) @ orient(back, along)
    metal = "SixtenGold" if square else "SixtenSteel"
    if square:
        slab(part, face, [(-0.004, 0.0165, 0.0195, 0, 0), (0.0085, 0.0150, 0.0180, 0, 0)], metal, (None, metal))
        rim = [(-0.0115, -0.0145), (0.0115, -0.0145), (0.0115, 0.0145), (-0.0115, 0.0145)]
    else:
        from make_friend import oval
        loft(part, [[face @ Vector((x, y, z)) for x, y in oval(8, w, w)] for z, w in ((-0.004, 0.0205), (0.0085, 0.0190))], metal, (None, metal))
        rim = oval(8, 0.0155, 0.0155)
    part.poly([face @ Vector((x, y, 0.0092)) for x, y in rim], "SixtenDial")
    for turn, long, w in ((-38 if square else -32, 0.0085, 0.0016), (62 if square else 55, 0.0118, 0.0011)):
        t = face @ kit._matrix((0, 0, 0.0098), (0, 0, turn))
        part.poly([t @ Vector(p) for p in ((-w, -0.002, 0), (w, -0.002, 0), (w, long, 0), (-w, long, 0))], DARK)


def arm(m, name, shoulder, elbow, wrist, fingers, back, thumb, curl):
    """As in make_applicants.py, but the sleeve is turned up once and ends where the watch begins."""
    sx = 1.0 if name == "L" else -1.0
    size, big = 0.84, 0.98
    shoulder, elbow, wrist = Vector(shoulder), Vector(elbow), Vector(wrist)
    upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.064 * size, 0.055 * size, "SixtenCoat")
    fore = m.piece("Forearm" + name, elbow)
    along = (wrist - elbow).normalized()
    side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
    prism(fore, elbow - along * 0.004, wrist - along * 0.090, (0.055 * size, 0.053 * size), (0.047 * size, 0.045 * size), "SixtenCoat", side=side, phase=0.5, extend=(0.008, 0), caps=("SixtenCoat", None))
    prism(fore, wrist - along * 0.104, wrist - along * 0.064, (0.0500 * size, 0.0480 * size), (0.0510 * size, 0.0490 * size), "SixtenCoatDark", side=side, phase=0.5, caps=("SixtenCoatDark", DARK))
    prism(fore, wrist - along * 0.070, wrist - along * 0.052, (0.0350, 0.0335), (0.0345, 0.0330), "SixtenShirt", side=side, phase=0.5, caps=(None, "SixtenShirt"))
    prism(fore, wrist - along * 0.060, wrist + along * 0.004, (0.0262 * big, 0.0280 * big), (0.0238 * big, 0.0268 * big), "SixtenSkin", side=side, phase=0.5)
    watch(fore, wrist, along, back, name == "R")
    return hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "SixtenSkin", wide=0.90 * big, long=1.08 * big, thick=1.05 * big, curl=curl, knuckle="SixtenSkinRed")


def sixten(sits=False):
    m = Person("SixtenSitting" if sits else "Sixten")
    if not sits:
        legs(m, 1.045, (("L", 1.0, 0.076, 0.004, 9.0), ("R", -1.0, -0.080, 0.012, -11.0)), 0.80, "SixtenTrousers", "SixtenTrousers", "SixtenShoe", "SixtenSole", 1.04)
    torso = m.piece("Torso", (0.0, 0.004, 0.955))
    rows = [     # straight as a plank. The coat is of the same width all the way down, since he is
        (0.560, (0.098, 0.140, (0.168, -0.104), (0.200, 0.002), (0.166, 0.120), 0.084, 0.148), 0.000, 0.0),
        (0.600, (0.096, 0.138, (0.166, -0.102), (0.197, 0.002), (0.164, 0.118), 0.084, 0.146), 0.000, 0.0),
        (0.905, (0.084, 0.124, (0.148, -0.092), (0.174, 0.002), (0.148, 0.108), 0.076, 0.130), 0.000, 0.0),
        (1.075, (0.078, 0.114, (0.138, -0.086), (0.160, 0.004), (0.138, 0.098), 0.070, 0.120), 0.000, 0.0),
        (1.290, (0.080, 0.122, (0.142, -0.090), (0.164, 0.006), (0.146, 0.100), 0.074, 0.126), 0.002, 0.0),
        (1.400, (0.066, 0.098, (0.134, -0.068), (0.166, 0.008), (0.148, 0.096), 0.076, 0.124), 0.000, 0.0),
        (1.458, (0.050, 0.076, (0.102, -0.052), (0.132, 0.012), (0.118, 0.078), 0.064, 0.106), -0.006, 0.0),
        (1.492, (0.040, 0.062, (0.058, -0.044), (0.069, 0.008), (0.060, 0.052), 0.036, 0.072), -0.012, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, side: "SixtenCoatDark" if band == 0 or (band == 1 and side == 5) else "SixtenCoat", (DARK, "SixtenShirt"))
    # shirt and tie, and the coat's own collar folded out on both sides of them
    vee(torso, tr, [(7, 0.034), (6, 0.036), (5, 0.030), (4, 0.022), (4, 0.30)], "SixtenShirt", lift=0.004)
    mid = [(tr[k][0] + tr[k][1]) / 2 for k in range(8)]
    knot = mid[6] + Vector((0.001, -0.010, 0.012))
    slab(torso, Matrix.Translation(knot) @ kit._matrix((0, 0, 0), (-20, 1.5, 0)), [(-0.018, 0.010, 0.007, 0, 0), (0.012, 0.016, 0.008, 0, 0)], "SixtenTie", ("SixtenTie", "SixtenTie"))
    a, b, c = knot + Vector((0, 0.000, -0.014)), mid[5] + Vector((0.002, -0.0075, 0)), mid[4] + Vector((0.004, -0.0065, -0.050))
    for p, q, w0, w1 in ((a, b, 0.011, 0.018), (b, c, 0.018, 0.024)):
        torso.poly([p + Vector((-w0, 0, 0)), q + Vector((-w1, 0, 0)), q + Vector((w1, 0, 0)), p + Vector((w0, 0, 0))], "SixtenTie")
    for sx in (1, -1):
        flap(torso, [Vector(p) for p in ((sx * 0.006, -0.086, 1.478), (sx * 0.044, -0.064, 1.506), (sx * 0.054, -0.088, 1.462), (sx * 0.026, -0.104, 1.438))], 0.006, "SixtenShirt")
        low = mid[4] + Vector((sx * 0.004, -0.006, -0.066))
        flap(torso, [Vector((sx * 0.050, -0.058, 1.490)), Vector((sx * 0.080, -0.056, 1.476)), Vector((sx * 0.092, -0.112, 1.386)), low], 0.007, "SixtenCoatDark")
        torso.poly([Vector((sx * 0.050, 0.050, 1.500)), Vector((sx * 0.082, 0.030, 1.478)), Vector((sx * 0.080, -0.056, 1.476)), Vector((sx * 0.050, -0.058, 1.490))][::sx], "SixtenCoatDark")
    torso.poly([Vector((-0.050, 0.050, 1.500)), Vector((0.050, 0.050, 1.500)), Vector((0.066, 0.092, 1.452)), Vector((-0.066, 0.092, 1.452))][::-1], "SixtenCoatDark")
    # where it is buttoned, from the lapels down. The last button is not done up, so that he can sit
    line = [mid[4] + Vector((0.012, -0.002, -0.066)), mid[3] + Vector((0.012, -0.002, 0)), mid[2] + Vector((0.012, -0.002, 0)), mid[1] + Vector((0.016, -0.002, 0)), mid[0] + Vector((0.022, -0.002, 0))]
    if not sits:
        for p, q in zip(line, line[1:]):
            torso.poly([p + Vector((-0.0022, -0.002, 0)), q + Vector((-0.0022, -0.002, 0)), q + Vector((0.0022, -0.002, 0)), p + Vector((0.0022, -0.002, 0))], "SixtenCoatDark")
    for band, up in ((3, 0.60), (3, 0.06), (2, 0.24)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.50, up), 0.017, 0.017, 0.005, "SixtenButton")
    # the pocket on his chest: three pens in a row, always in this order
    pocket = on_quad(*side_quad(tr, 3, 1), 0.36, 0.72, spin=0.0)
    chip(torso, pocket, 0.082, 0.088, 0.006, "SixtenCoatDark")
    chip(torso, pocket @ Matrix.Translation((0, -0.004, 0.040)), 0.082, 0.007, 0.006, "SixtenCoatWorn")
    for dx, mat, high in ((-0.022, "SixtenPenBlue", 0.034), (-0.004, "SixtenPenRed", 0.034), (0.014, "SixtenPencil", 0.044)):
        chip(torso, pocket @ Matrix.Translation((dx, 0, 0.044 + high / 2)), 0.0095, high, 0.009, mat)
        if mat != "SixtenPencil":
            chip(torso, pocket @ Matrix.Translation((dx, -0.006, 0.030)), 0.0040, 0.032, 0.006, "SixtenSteel")
    if not sits:
        for side, off in ((1, 0.44), (9, 0.56)):       # the two big ones lower down; a rule folded up in the left one
            big = on_quad(*side_quad(tr, 1, side), off, 0.70)
            chip(torso, big, 0.110, 0.140, 0.007, "SixtenCoatDark")
            chip(torso, big @ Matrix.Translation((0, -0.004, 0.066)), 0.112, 0.010, 0.006, "SixtenCoatWorn")
            if side == 1:
                chip(torso, big @ Matrix.Translation((0.026, 0, 0.098)), 0.020, 0.056, 0.010, "SixtenPencil")
        slab(torso, Matrix.Translation((0.0, 0.140, 1.085)), [(-0.017, 0.066, 0.004, 0, 0), (0.017, 0.066, 0.004, 0, 0)], "SixtenCoatDark", ("SixtenCoatDark", "SixtenCoatDark"))
    # the curl on his right shoulder
    curl = [Vector(p) for p in ((-0.150, -0.036, 1.430), (-0.136, -0.056, 1.446), (-0.116, -0.052, 1.462), (-0.112, -0.030, 1.470), (-0.128, -0.018, 1.462))]
    for p, q in zip(curl, curl[1:]):
        slab(torso, Matrix.Translation(p) @ orient(q - p, (0, 0, 1)), [(-0.001, 0.0016, 0.0052, 0, 0), ((q - p).length + 0.001, 0.0016, 0.0052, 0, 0)], "SixtenWoodWool", ("SixtenWoodWool", "SixtenWoodWool"))
    neck = Vector((0.0, -0.034, 1.556))
    prism(torso, (0, -0.012, 1.462), neck + Vector((0, -0.004, 0.030)), (0.044, 0.044), (0.040, 0.043), "SixtenSkin")
    # spectacles on their cord, where they are when there is nothing to read
    low = Vector((-0.004, -0.133, 1.292))
    for sx in (1, -1):
        side = low + Vector((sx * 0.056, 0.012, 0.006))
        top = Vector((sx * 0.054, -0.050, 1.500))
        nape = Vector((sx * 0.048, 0.026, 1.508))
        for p, q in ((Vector((0.0, 0.070, 1.516)), Vector((sx * 0.032, 0.060, 1.514))), (Vector((sx * 0.032, 0.060, 1.514)), nape), (nape, top), (top, Vector((sx * 0.070, -0.116, 1.400))), (Vector((sx * 0.070, -0.116, 1.400)), side)):
            prism(torso, p, q, (0.0026, 0.0026), (0.0026, 0.0026), "SixtenCord", n=4, extend=(0.001, 0.001))
        cx = low.x + sx * 0.0290
        turn = Matrix.Translation((cx, low.y, low.z)) @ kit._matrix((0, 0, 0), (-8, sx * -5, sx * 9))
        corners = [(-0.023, -0.010), (-0.014, -0.017), (0.014, -0.017), (0.023, -0.010), (0.022, 0.013), (-0.022, 0.013)]
        outer, inner = [turn @ Vector((x, -0.001, z)) for x, z in corners], [turn @ Vector((x * 0.80, -0.001, z * 0.76)) for x, z in corners]
        for k in range(6):
            j = (k + 1) % 6
            torso.poly([outer[k], outer[j], inner[j], inner[k]], "SixtenFrame")
        torso.poly(inner, "SixtenLens")
    chip(torso, kit._matrix(tuple(low + Vector((0, -0.001, 0.006))), (0, 0, 0)), 0.016, 0.0045, 0.003, "SixtenFrame")
    if not sits:
        arm(m, "L", (0.158, 0.008, 1.402), (0.252, 0.026, 1.142), (0.092, -0.186, 1.018), (-0.93, -0.22, -0.28), (-0.10, -0.66, 0.74), (0, -0.3, 1), (24, 26))
        arm(m, "R", (-0.158, 0.008, 1.402), (-0.254, 0.030, 1.142), (-0.098, -0.158, 0.998), (0.92, -0.20, -0.32), (0.14, -0.72, 0.66), (0, -0.3, 1), (20, 24))
    # a long narrow head, a long straight nose, and a moustache that he trims on Sundays
    h, skull, face = head(m, neck, (2.0, 0.0, 3.0), "SixtenSkin", "SixtenSkinRed", "SixtenLips", "SixtenHair", (0.90, 1.00), 0.86, 0.0066, (0.0300, -0.0650, 0))
    face.nose((0.001, 0.004, 0.022), (0.001, 0.034, -0.026), (0.0125, 0.0, -0.036), (-0.0125, 0.0, -0.036), "SixtenSkin", "SixtenSkinRed")
    face.put(0.0215, 0.0085, 0.0115, -0.0490, "SixtenHair", spin=-9, out=0.0072)
    face.put(0.0215, 0.0085, -0.0105, -0.0488, "SixtenHair", spin=8, out=0.0072)
    for sx in (1, -1):
        face.put(0.0290, 0.0085, sx * 0.0300, 0.0315, "SixtenHair", spin=sx * -9, out=0.0062)
        face.line(0.0018, 0.0300, sx * 0.0270, -0.0500, "SixtenSkinRed", spin=sx * -9, out=0.0024)
        face.line(0.0190, 0.0018, sx * 0.0290, -0.0050, "SixtenSkinRed", spin=sx * 9, out=0.0026)
    for z in (0.052, 0.064):
        face.line(0.0400, 0.0018, 0.002, z, "SixtenSkinRed", spin=1, out=0.0024)
    # combed straight back with water, from a parting drawn with a rule
    cut = outline(0.034, 0.086, (0.062, -0.058), (0.077, 0.012), (0.071, 0.072), 0.040, 0.098)
    cap_of_hair(h, cut, (0.078, 0.086, 0.040, -0.016, -0.052, -0.070, -0.070, -0.052, -0.016, 0.040),
                [ring(cut, 0.090, grow=1.02, shift=(0.0, 0.006), tilt=0.02), ring(cut, 0.114, grow=0.84, shift=(0.004, 0.012), tilt=0.05), ring(cut, 0.124, grow=0.48, shift=(0.004, 0.018), tilt=0.06)],
                lambda band, side: "SixtenHairShade" if (band, side) in ((0, 4), (0, 5), (0, 6), (1, 2), (2, 2), (0, 2), (0, 8)) else "SixtenHair", "SixtenHair")
    eyes, chest, top = at(skull, (0.0, -0.090, 0.008)), Vector((0, -0.14, 1.26)), 1.800
    if not sits:
        m.finish(eyes, chest, top, "sixten.glb")
        return
    by = 0.246
    down(m, by, STOOL - 0.001)
    part = m.piece("Seat", (0, 0, 0))
    hips = wide((0.090, 0.132, (0.162, -0.090), (0.196, 0.006), (0.160, 0.110), 0.080, 0.142), 0.82, 0.84)
    loft(part, [body_ring(z, hips) for z in (STOOL - 0.0015, 0.655, 0.700)], "SixtenTrousers", (None, "SixtenTrousers"))
    for sx, knee, fx, fy, yaw in ((1.0, (0.104, -0.392, 0.532), 0.100, -0.408, 6.0), (-1.0, (-0.106, -0.398, 0.532), -0.104, -0.402, -8.0)):
        hip, knee, ankle = Vector((sx * 0.076, -0.010, 0.640)), Vector(knee), Vector((fx, fy + 0.014, 0.100))
        prism(part, hip, knee, (0.082, 0.076), (0.062, 0.060), "SixtenTrousers", extend=(0.0, 0.026), blunt=(0.024, 0.70), caps=(None, "SixtenTrousers"))
        prism(part, knee + Vector((0, 0.010, -0.008)), ankle, (0.057, 0.057), (0.054, 0.060), "SixtenTrousers", phase=0.5, caps=(None, DARK))
        shoe(part, fx, fy, yaw, [(y * 1.04, z) for y, z in SOLE], [(y * 1.04, z) for y, z in UPPER], 0.046, "SixtenShoe", "SixtenSole", 0.0)
        # the coat falls open from the last button, one half over each thigh
        top_of = [Vector((sx * x, y, z)) for x, y, z in ((0.018, -0.104, 0.752), (0.150, -0.070, 0.744), (0.176, -0.180, 0.690), (0.168, -0.330, 0.612), (0.150, -0.345, 0.560), (0.030, -0.180, 0.700), (0.052, -0.340, 0.628))]
        a, b, c, d, e, f, g = top_of
        for quad in ((a, f, c, b), (f, g, d, c), (b, c, Vector((sx * 0.182, -0.170, 0.590)), Vector((sx * 0.176, -0.040, 0.590))), (c, d, e, Vector((sx * 0.182, -0.170, 0.590)))):
            part.poly(list(quad) if sx > 0 else list(quad)[::-1], "SixtenCoat")
            part.poly([p - Vector((0, 0, 0.004)) for p in (quad if sx < 0 else quad[::-1])], "SixtenCoatDark")
    arm(m, "L", (0.158, 0.008, 1.156), (0.228, -0.030, 0.896), (0.128, -0.250, 0.716), (-0.10, -0.86, -0.46), (0.10, -0.44, 0.88), (-1, 0, 0), (18, 34))
    arm(m, "R", (-0.158, 0.008, 1.156), (-0.230, -0.026, 0.896), (-0.132, -0.246, 0.718), (0.10, -0.86, -0.46), (-0.10, -0.44, 0.88), (1, 0, 0), (18, 34))
    m.finish(eyes - Vector((0, 0, by)), chest - Vector((0, 0, by)), top - by, "sixten_sitting.glb")


make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
sixten()
sixten(True)
print("SIXTEN_OK")
