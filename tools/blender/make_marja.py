"""Marja-Leena Koskela, 61, who cleans the clinic after closing. Exports four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_marja.py        (ONLY=marja_bag before it: only that one)

marja_standing.glb  Stands, the keys in her right hand. Origin on the floor between her boots.
marja_sitting.glb   Sits, hands in her lap round the keys. Origin on the floor under the middle of a seat 0.45 high.
marja_bag.glb       Her woven plastic bag: four grave candles and the thermos. Origin under its middle.
marja_keys.glb      The ring by itself, for when she has put it down or handed it over. It lies flat, origin under it.

She faces -Y, her left is +X. What says who she is: eleven keys, each with a dab of its own nail polish. What
does not fit: the coat. It was Reijo's. The shoulders drop outside her own, the hem is at mid-shin and the sleeves are
turned up twice, so the lining shows as two pale bands. Built as make_people_2.py builds the others, with the
same parts and markers; Keys is a part of its own with its pivot in her hand.
"""
import builtins
import io
import math
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
IN_REPO = os.path.exists(os.path.join(HERE, "kit.py"))
sys.path.insert(0, HERE if IN_REPO else os.environ["MSP_KIT_DIR"])

from mathutils import Matrix, Vector  # noqa: E402

import kit  # noqa: E402

# make_people_2.py builds its four and writes their materials when it is loaded. Only what it builds with is wanted.
_export, _open = kit.Model.export, builtins.open
kit.Model.export = lambda self, path: None
builtins.open = lambda file, mode="r", *a, **k: io.StringIO() if "w" in mode else _open(file, mode, *a, **k)
try:
    import make_people_2  # noqa: E402
    from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Face, Person, body_ring, cap_of_hair, flap, hand, loft, prism, shoe, side_quad, skull_at, slab, upper_arm  # noqa: E402
    from make_friend import at, on_quad, outline, ring  # noqa: E402
finally:
    kit.Model.export, builtins.open = _export, _open

OUT = os.environ.get("MSP_OUT_DIR") or (kit.out_dir(sys.argv) if IN_REPO else os.path.join(HERE, "..", "models"))
make_people_2.OUT = OUT

MARJA = {
    "MarjaSkin": ("#C99C86", 0.62, SKIN),
    "MarjaCheek": ("#B87F6E", 0.62, SKIN),
    "MarjaLips": ("#9C6257", 0.6, SKIN),
    "MarjaHair": ("#9A948A", 0.92, HAIR),
    "MarjaHairDark": ("#7C766C", 0.92, HAIR),
    "MarjaTrousers": ("#444E58", 0.88, CLOTH),
    "MarjaCoat": ("#625C4B", 0.95, WOOL),          # against a wood before sunrise a darker one is only a hole
    "MarjaCoatDark": ("#3D392E", 0.95, WOOL),
    "MarjaCoatWorn": ("#857B65", 0.95, WOOL),      # the nap is gone along the hem and the seams
    "MarjaCoatLining": ("#8A7F6A", 0.85, CLOTH),
    "MarjaTunic": ("#6C8087", 0.86, CLOTH),       # the cleaning firm's, washed a few hundred times
    "MarjaScarf": ("#7A4B42", 0.95, WOOL),
    "MarjaBoot": ("#2F2A26", 0.7, {"dust": 0.15, "rough_var": 0.3}),
    "MarjaSole": ("#4B453D", 0.85, PLAIN),
    "MarjaKeySteel": ("#8C8D8A", 0.4, {"dust": 0.0, "metallic": 0.8}),
    "MarjaKeyBrass": ("#9A7B3F", 0.45, {"dust": 0.0, "metallic": 0.7}),
}
# What was in the drawer, and what her daughter had left behind.
POLISH = ("#A23A3C", "#C9788F", "#D07B3E", "#C8AE4E", "#4F7F5E", "#3E6F8E", "#5C4A7D", "#D9D2C2", "#6B2F38", "#8FB0B4", "#26262A")
for _k, _colour in enumerate(POLISH):
    MARJA["MarjaPolish%d" % (_k + 1)] = (_colour, 0.25, PLAIN)
for _name, (_colour, _rough, _extra) in MARJA.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
for _name, _value in {"BagWeave": ("#5B6B78", 0.0, 0.5, 0.0, 1.0), "BagWeavePale": ("#B9B4A4", 0.0, 0.5, 0.0, 1.0), "BagWeaveRed": ("#8A443B", 0.0, 0.5, 0.0, 1.0),
                      "BagInside": ("#3A4148", 0.0, 0.8, 0.0, 1.0), "CandleLid": ("#A88F55", 0.8, 0.4, 0.0, 1.0), "ThermosRed": ("#7C332B", 0.0, 0.35, 0.0, 1.0)}.items():
    kit.MATERIALS.setdefault(_name, _value)
DARK = "PeopleDark"
COAT, COAT_DARK, WORN, LINING = "MarjaCoat", "MarjaCoatDark", "MarjaCoatWorn", "MarjaCoatLining"


def write_materials():
    """In the repo the .tres files go where the others are. Outside it, beside the models."""
    if not IN_REPO:
        make_people_2.MATERIAL_OUT = os.path.join(HERE, "..", "materials")
        os.makedirs(make_people_2.MATERIAL_OUT, exist_ok=True)
    make_people_2.PEOPLE = MARJA
    make_people_2.write_materials()


# ---------------------------------------------------------------------------
# The keys. Each is (angle on the ring, turn, twist, length, brass, head), read off a real bunch: the long one is the
# laundry's, the two flat ones are cylinder keys to the same door.
KEYS = ((-158, -14, 24, 0.046, True, 0), (-143, 9, -38, 0.050, True, 0), (-129, -5, 12, 0.066, False, 1), (-117, 12, 52, 0.044, True, 0), (-106, -8, -20, 0.052, False, 0), (-95, 3, 8, 0.050, True, 1),
        (-84, 10, -46, 0.038, False, 0), (-72, -11, 30, 0.054, True, 0), (-60, 6, -12, 0.047, True, 1), (-46, -7, 41, 0.050, False, 0), (-29, 12, -27, 0.043, True, 0))
RING = 0.026


def key_ring(part, base, flat=False, fine=False):
    """The ring hangs from its top at the origin of `base`. `flat`: it lies on a table, facing up, and the keys fan out."""
    part.xform = base
    count = 14 if fine else 7
    steps = [2 * math.pi * q / count for q in range(count + 1)]
    path = [(RING * math.cos(t), 0.0, RING * math.sin(t) - RING) for t in steps]
    for a, b in zip(path[:-1], path[1:]):
        prism(part, a, b, (0.0018, 0.0018), (0.0018, 0.0018), "MarjaKeySteel", n=5 if fine else 3, extend=(0.0004, 0.0004))
    for k, (angle, turn, twist, long, brass, head) in enumerate(KEYS):
        t = math.radians(angle)
        if flat:
            # two or three deep where they cross
            wide = math.radians(-90 + (angle + 93) * 2.05)
            frame = Matrix.Translation((RING * math.cos(wide), -0.0024 * (k % 2) + 0.0010, RING * math.sin(wide) - RING)) @ kit._matrix((0, 0, 0), (1.0, -(math.degrees(wide) + 90) + turn, 0))
        else:
            frame = Matrix.Translation((RING * math.cos(t), 0, RING * math.sin(t) - RING)) @ kit._matrix((0, 0, 0), (turn * 1.2, -(angle + 90) * 0.42 + turn * 0.5, twist))
        metal = "MarjaKeyBrass" if brass else "MarjaKeySteel"
        half = 0.0115 if head else 0.0095
        side = frame.to_3x3() @ Vector((0, 0.0009, 0))
        blade = [frame @ Vector(p) for p in ((-0.0034, 0, -0.020), (-0.0034, 0, -0.018 - long * 0.62), (0.0002, 0, -0.021 - long * 0.62), (0.0040, 0, -0.012 - long * 0.62), (0.0036, 0, -0.020))]
        if fine:
            slab(part, frame, [(-0.021, half * 0.74, 0.0011, 0, 0), (-0.010, half, 0.0011, 0, 0), (0.003, half * 0.55, 0.0011, 0, 0)], metal, (metal, metal))
            loft(part, [[p - side for p in blade], [p + side for p in blade]], metal, (metal, metal))
        else:           # in her hand nobody comes that close: two sides and no edge
            del blade[2]
            bow = [frame @ Vector(p) for p in ((-half * 0.8, 0, -0.021), (half * 0.8, 0, -0.021), (half * 0.7, 0, 0.003), (-half * 0.7, 0, 0.003))]
            for face in (blade, bow):
                part.poly([p - side for p in face], metal)
                part.poly([p + side for p in reversed(face)], metal)
        # the dab, on the side that is up and a little over the edge: she did them in a row at the kitchen table
        dab = [(-half * 0.60, -0.0165), (half * 0.45, -0.0180), (half * 0.66, -0.0090), (-half * 0.30, -0.0065)]
        for s in ((-1,) if flat else (-1, 1)):
            part.poly([frame @ Vector((x, 0.0017 * s, z)) for x, z in (dab if s < 0 else dab[::-1])], "MarjaPolish%d" % (k + 1))
    part.xform = Matrix.Identity(4)


# ---------------------------------------------------------------------------

BOOT_SOLE = [(0.070, 0.0), (0.072, 0.030), (-0.040, 0.022), (-0.160, 0.024), (-0.174, 0.012), (-0.156, 0.0)]
BOOT = [(0.066, 0.022), (0.060, 0.165), (-0.036, 0.170), (-0.044, 0.092), (-0.106, 0.060), (-0.156, 0.048), (-0.168, 0.022)]


def boot(part, x, y, yaw, floor=0.0, pitch=0.0):
    shoe(part, x, y, yaw, BOOT_SOLE, BOOT, 0.042, "MarjaBoot", "MarjaSole", floor, pitch)


def coat_front(part, rings, bands, gap=None):
    """The edge that lies over, with its shadow, and the buttons. A man's coat: his left side is on top."""
    for band in bands:
        a, b, c, d = side_quad(rings, band, 0)
        o = Vector((0, -0.0035, 0))
        part.poly([a.lerp(b, 0.30) + o, a.lerp(b, 0.36) + o, d.lerp(c, 0.36) + o, d.lerp(c, 0.30) + o], COAT_DARK)


def strip(part, rings, band, side, across, up, mat, lift=0.0030):
    """A narrow piece of cloth or a worn line on one panel: `across` and `up` are from where to where on it, 0 to 1."""
    a, b, c, d = side_quad(rings, band, side)
    middle = sum(rings[band], Vector()) / len(rings[band])

    def spot(u, v):
        p = a.lerp(b, u).lerp(d.lerp(c, u), v)
        # away from the middle of her, so that two pieces meet at the corner between two panels
        return p + Vector((p.x - middle.x, p.y - middle.y, 0)).normalized() * lift
    part.poly([spot(across[0], up[0]), spot(across[1], up[0]), spot(across[1], up[1]), spot(across[0], up[1])], mat)


def back_seam(part, rings, bands):
    """Down the middle of the back: the fold in shadow, and the edge beside it rubbed pale by the backs of chairs."""
    for band in bands:
        strip(part, rings, band, 5, (0.475, 0.515), (0.0, 1.0), COAT_DARK)
        strip(part, rings, band, 5, (0.515, 0.550), (0.0, 1.0), WORN)


def hem(part, rings, band, sides, fold):
    """The edge is worn. A hand above it is the line where it was turned up before she let it down."""
    for side in sides:
        for across in (((0.0, 0.45), (0.57, 1.0)) if side == 5 else ((0.0, 1.0),)):       # not over the slit
            strip(part, rings, band, side, across, (0.0, 0.040), WORN)
            strip(part, rings, band, side, across, (fold, fold + 0.022), COAT_DARK)


def button(part, rings, band, u, v):
    spot = on_quad(*side_quad(rings, band, 0), u, v, spin=20.0)
    part.poly([spot @ Vector((0.0125 * math.cos(q * math.pi / 3), -0.0065, 0.0125 * math.sin(q * math.pi / 3))) for q in range(6)], COAT_DARK)


def pocket(part, rings, band, side, u, v, spin, w, h, out):
    spot = on_quad(*side_quad(rings, band, side), u, v, spin=spin)
    slab(part, spot @ kit._matrix((0, 0, 0), (0, 0, 0)), [(-h / 2, w / 2, out, 0, 0), (h / 2, w / 2, out * 0.6, 0, 0)], COAT, (COAT, COAT_DARK))
    slab(part, spot, [(h / 2 - 0.022, w / 2 + 0.006, out * 0.6 + 0.007, 0, 0), (h / 2 + 0.018, w / 2 + 0.004, out * 0.6 + 0.003, 0, 0)], COAT_DARK, (COAT_DARK, COAT_DARK))


def scarf_and_collar(part, drop):
    """`drop` moves it all: (y, z). The collar stands on her left and lies down on her right."""
    o = Vector((0, drop[0], drop[1]))
    # the scarf: one turn, a lump in front where it goes under itself, one end hanging out over the coat
    low = [p + o for p in ring(outline(0.034, 0.090, (0.066, -0.064), (0.084, 0.000), (0.070, 0.060), 0.040, 0.084), 1.250, tilt=0.10)]
    mid = [p + o for p in ring(outline(0.034, 0.098, (0.068, -0.068), (0.080, -0.002), (0.068, 0.054), 0.040, 0.078), 1.292, tilt=0.12, roll=0.06)]
    top = [p + o for p in ring(outline(0.028, 0.074, (0.052, -0.052), (0.060, 0.000), (0.052, 0.044), 0.032, 0.062), 1.326, tilt=0.10, roll=0.10)]
    loft(part, [low, mid, top], "MarjaScarf", (None, "MarjaScarf"))
    slab(part, kit._matrix(tuple(Vector((-0.018, -0.105, 1.262)) + o), (8, 14, 6)), [(-0.030, 0.026, 0.012, 0, 0), (0.030, 0.030, 0.016, 0, 0)], "MarjaScarf", ("MarjaScarf", "MarjaScarf"))
    slab(part, kit._matrix(tuple(Vector((-0.018, -0.114, 1.246)) + o), (172, 5, 0)), [(-0.010, 0.026, 0.008, 0, 0), (0.090, 0.034, 0.006, 0.004, -0.010), (0.132, 0.032, 0.005, 0.006, -0.008)], "MarjaScarf", (None, "MarjaScarf"))
    # collar: up round the back and her left
    up = [Vector(p) + o for p in ((0.052, -0.086, 1.236), (0.094, -0.040, 1.252), (0.098, 0.030, 1.262), (0.050, 0.092, 1.268), (-0.040, 0.096, 1.266), (-0.092, 0.040, 1.258))]
    high = [Vector(p) + o for p in ((0.078, -0.104, 1.322), (0.112, -0.046, 1.352), (0.112, 0.036, 1.354), (0.056, 0.106, 1.346), (-0.046, 0.112, 1.322), (-0.112, 0.050, 1.280))]
    c = Vector((0, 0, 0)) + o
    for k in range(5):
        a, b, p, q = up[k], up[k + 1], high[k + 1], high[k]
        part.poly([a, b, p, q], COAT_DARK)
        t = lambda v: Vector((c.x + (v.x - c.x) * 0.92, c.y + (v.y - c.y) * 0.92, v.z))  # noqa: E731
        part.poly([t(q), t(p), t(b), t(a)], LINING)
        part.poly([q, p, t(p), t(q)], COAT_DARK)
    flap(part, [p + o for p in (Vector((-0.044, -0.092, 1.234)), Vector((-0.090, -0.036, 1.262)), Vector((-0.146, -0.048, 1.222)), Vector((-0.112, -0.116, 1.166)))], 0.009, COAT_DARK)
    # the lapel under it, turned out so that the lining is seen and the tunic behind
    flap(part, [p + o for p in (Vector((0.036, -0.106, 1.236)), Vector((0.076, -0.080, 1.236)), Vector((0.108, -0.106, 1.160)), Vector((0.046, -0.132, 1.096)))], 0.009, COAT_DARK)


def opening(part, rings, bands, lift=0.0030):
    """Where the coat stands open at the breast: the tunic, blue-grey."""
    for band, (u0, u1), (v0, v1) in bands:
        a, b, c, d = side_quad(rings, band, 0)
        o = Vector((0, -lift, 0))
        part.poly([a.lerp(b, u0) + o, a.lerp(b, u1) + o, d.lerp(c, v1) + o, d.lerp(c, v0) + o], "MarjaTunic")


def arms(m, shoulders, pose, grip_local=(0.004, -0.032, 0.066)):
    grip = None
    for name, sx in (("L", 1.0), ("R", -1.0)):
        elbow, wrist, fingers, back, thumb, curl = pose[name]
        shoulder, elbow, wrist = Vector(shoulders[name]), Vector(elbow), Vector(wrist)
        # a sleeve cut for a man: the seam sits low, and it is wide all the way
        upper_arm(m.piece("UpperArm" + name, shoulder), shoulder, elbow, sx, 0.074, 0.062, COAT)
        fore = m.piece("Forearm" + name, elbow)
        along = (wrist - elbow).normalized()
        side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
        prism(fore, elbow, wrist - along * 0.100, (0.062, 0.060), (0.056, 0.054), COAT, side=side, extend=(0.022, 0.0), caps=(COAT, None))
        # turned up twice: two rolls, the second one not quite straight
        prism(fore, wrist - along * 0.112, wrist - along * 0.062, (0.062, 0.060), (0.0635, 0.0615), LINING, side=side, caps=(LINING, LINING))
        skew = Vector((0.004 * sx, 0.0, 0.004))
        prism(fore, wrist - along * 0.066 + skew, wrist - along * 0.024, (0.0575, 0.0555), (0.0585, 0.0560), LINING, side=side, caps=(None, DARK))
        frame = hand(m, m.piece("Hand" + name, wrist), name, wrist, fingers, back, thumb, "MarjaSkin", wide=0.94, long=0.94, thick=1.12, curl=curl, knuckle="MarjaCheek", spread=0.95)
        if sx < 0:
            grip = at(frame, grip_local)
    return grip


def head_of(m, neck, skull):
    head = m.piece("Head", neck)
    face = Face(head, skull, [
        (-0.104, (0.022, 0.062, (0.040, -0.044), (0.048, 0.000), (0.044, 0.036), 0.026, 0.048)),
        (-0.074, (0.032, 0.081, (0.060, -0.050), (0.069, 0.004), (0.060, 0.052), 0.032, 0.068)),
        (-0.024, (0.034, 0.086, (0.076, -0.052), (0.082, 0.008), (0.071, 0.062), 0.036, 0.084)),       # broad cheekbones
        (0.012, (0.036, 0.082, (0.065, -0.058), (0.076, 0.010), (0.070, 0.066), 0.038, 0.088)),
        (0.060, (0.034, 0.075, (0.055, -0.050), (0.070, 0.010), (0.063, 0.062), 0.034, 0.084)),
    ], lambda band, s: "MarjaCheek" if band == 1 and s in (1, 9) else "MarjaSkin")
    face.nose((0.000, 0.003, 0.010), (0.002, 0.026, -0.024), (0.015, 0.0, -0.031), (-0.014, 0.0, -0.031), "MarjaSkin", "MarjaCheek")
    for sx in (1, -1):
        face.put(0.0140 if sx > 0 else 0.0130, 0.0072, sx * 0.0290, 0.0060, DARK)
        face.put(0.0250, 0.0065, sx * 0.0305, 0.0125, "MarjaSkin", spin=sx * -7, out=0.0045)
        face.put(0.0270, 0.0045, sx * 0.0305, 0.0290 + (0.0012 if sx < 0 else 0.0), "MarjaHairDark", out=0.0030)            # level
        face.line(0.0024, 0.0200, sx * 0.0310, -0.0450, "MarjaCheek", spin=sx * 14, out=0.0020)
    face.put(0.0330, 0.0060, 0.001, -0.0570, "MarjaLips", spin=1)
    face.line(0.0350, 0.0018, 0.001, -0.0560, DARK, spin=1)
    # Hair: straight, cut at the jaw with the kitchen scissors, a parting on her right. Combed behind the right ear;
    # on the left it hangs. The line goes round from the front panel, her left first.
    cut = outline(0.034, 0.088, (0.066, -0.058), (0.083, 0.010), (0.078, 0.070), 0.044, 0.100)
    hair = cap_of_hair(head, cut, (0.046, 0.032, -0.052, -0.086, -0.090, -0.092, -0.090, -0.084, 0.010, 0.042),
                [ring(cut, 0.066, grow=1.025, shift=(0, 0.003), tilt=0.04), ring(cut, 0.100, grow=0.90, shift=(-0.002, 0.006), tilt=0.06), ring(cut, 0.121, grow=0.48, shift=(-0.006, 0.010), tilt=0.06)],
                lambda band, s: "MarjaHairDark" if (band, s) in ((0, 4), (0, 7), (2, 9)) else "MarjaHair", "MarjaHair")
    head.xform = skull
    # the parting, and two strands that lie the other way over it
    off = lambda p: p + (p - Vector((0, 0, 0.02))).normalized() * 0.0014  # noqa: E731
    for u0, u1, w0, w1, bands, mat in ((0.10, 0.17, 0.12, 0.20, (1, 2), "MarjaSkin"), (0.46, 0.54, 0.38, 0.44, (0, 1), "MarjaHairDark"), (0.80, 0.86, 0.66, 0.74, (1, 2), "MarjaHairDark")):
        for k in bands:
            (a, b), (c, d) = (hair[k][0], hair[k][1]), (hair[k + 1][0], hair[k + 1][1])
            t0, t1 = (k - bands[0]) / len(bands), (k + 1 - bands[0]) / len(bands)
            mixed = lambda x, y, t: x + (y - x) * t  # noqa: E731
            head.poly([off(a.lerp(b, mixed(u0, w0, t0))), off(a.lerp(b, mixed(u1, w1, t0))), off(c.lerp(d, mixed(u1, w1, t1))), off(c.lerp(d, mixed(u0, w0, t1)))], mat)
    # the lock on her left stands out from the cheek, and is blunt below
    lock = [[Vector(p) for p in ((0.050, -0.074, 0.044), (0.074, -0.044, 0.044), (0.086, 0.030, 0.040), (0.070, 0.020, 0.040), (0.058, -0.040, 0.044))],
            [Vector(p) for p in ((0.066, -0.066, -0.030), (0.090, -0.040, -0.034), (0.098, 0.036, -0.036), (0.078, 0.030, -0.036), (0.070, -0.034, -0.032))],
            [Vector(p) for p in ((0.064, -0.060, -0.084), (0.084, -0.036, -0.090), (0.092, 0.040, -0.096), (0.070, 0.036, -0.094), (0.060, -0.030, -0.086))]]
    loft(head, lock[::-1], lambda band, s: "MarjaHairDark" if s == 2 else "MarjaHair", ("MarjaHairDark", None))
    # the other side goes behind the ear and comes out under it
    back = [[Vector(p) for p in ((-0.074, 0.028, 0.030), (-0.082, 0.040, 0.030), (-0.074, 0.074, 0.030), (-0.050, 0.070, 0.030))],
            [Vector(p) for p in ((-0.074, 0.022, -0.050), (-0.092, 0.040, -0.050), (-0.082, 0.082, -0.050), (-0.052, 0.074, -0.050))],
            [Vector(p) for p in ((-0.064, 0.010, -0.090), (-0.084, 0.026, -0.094), (-0.078, 0.080, -0.098), (-0.050, 0.070, -0.094))]]
    loft(head, back, "MarjaHair", (None, "MarjaHairDark"))
    slab(head, kit._matrix((-0.0810, 0.012, -0.010), (-8, 0, -16)), [(-0.022, 0.005, 0.010, 0, 0), (0.020, 0.007, 0.013, 0, 0)], "MarjaCheek", ("MarjaCheek", "MarjaCheek"))
    head.xform = Matrix.Identity(4)
    return at(skull, (0.0, -0.086, 0.006))


def standing():
    m = Person("MarjaStanding")
    legs = m.piece("Legs", (0, 0, 0))
    for name, sx, fx, fy, yaw in (("L", 1.0, 0.092, 0.010, 11.0), ("R", -1.0, -0.086, -0.022, -7.0)):
        ankle = Vector((fx, fy + 0.014, 0.110))
        prism(legs, (sx * 0.078, 0.006, 0.560), ankle, (0.066, 0.070), (0.033, 0.040), "MarjaTrousers", phase=0.5)
        boot(m.piece("Shoe" + name, (fx, fy, 0)), fx, fy, yaw)
    # The coat below the belt does not turn with her: it comes out from under it in folds, narrower at the top because the
    # belt turns, hangs, and is longer behind
    skirt = [body_ring(z, shape, dy=dy, roll=roll, tilt=tilt) for z, shape, dy, roll, tilt in (
        (0.295, (0.090, 0.176, (0.172, -0.122), (0.216, 0.004), (0.176, 0.128), 0.090, 0.178), 0.006, 0.020, -0.050),
        (0.660, (0.084, 0.158, (0.162, -0.108), (0.200, 0.004), (0.164, 0.118), 0.084, 0.160), 0.002, 0.0, 0.0),
        (0.775, (0.074, 0.136, (0.142, -0.092), (0.170, 0.004), (0.142, 0.100), 0.072, 0.136), 0.000, 0.0, 0.0),
        (0.850, (0.056, 0.100, (0.104, -0.068), (0.124, 0.002), (0.104, 0.076), 0.056, 0.100), 0.000, 0.0, 0.0))]
    loft(legs, skirt, COAT, (DARK, None))
    coat_front(legs, skirt, (0, 1))
    # she carries things in the right one: it hangs, and gapes
    pocket(legs, skirt, 0, 1, 0.55, 0.86, 3.0, 0.108, 0.120, 0.012)
    pocket(legs, skirt, 0, 9, 0.46, 0.78, -7.0, 0.110, 0.130, 0.022)
    # the slit it had for bicycling, and a hem that has been let down and pressed
    a, b, c, d = side_quad(skirt, 0, 5)
    o = Vector((0, 0.003, 0))
    legs.poly([a.lerp(b, 0.46) + o, a.lerp(b, 0.56) + o, d.lerp(c, 0.52) + o], DARK)
    hem(legs, skirt, 0, range(10), 0.17)
    back_seam(legs, skirt, (1,))

    torso = m.piece("Torso", (0.0, 0.0, 0.880))
    rows = [
        (0.790, (0.078, 0.144, (0.150, -0.098), (0.180, 0.004), (0.150, 0.106), 0.076, 0.144), 0.000, 0.022),
        (0.834, (0.078, 0.144, (0.150, -0.098), (0.180, 0.004), (0.150, 0.106), 0.076, 0.144), 0.000, 0.018),
        (0.880, (0.084, 0.162, (0.162, -0.110), (0.196, 0.004), (0.162, 0.116), 0.084, 0.156), 0.000, 0.006),
        (1.100, (0.080, 0.152, (0.150, -0.102), (0.182, 0.006), (0.156, 0.110), 0.082, 0.142), -0.002, 0.0),
        (1.185, (0.066, 0.122, (0.140, -0.080), (0.184, 0.008), (0.156, 0.104), 0.084, 0.138), -0.006, -0.016),
        (1.246, (0.050, 0.086, (0.104, -0.058), (0.142, 0.010), (0.122, 0.082), 0.068, 0.112), -0.010, -0.020),
        (1.276, (0.040, 0.066, (0.064, -0.048), (0.078, 0.006), (0.068, 0.056), 0.040, 0.078), -0.014, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, lambda band, s: COAT_DARK if band == 0 else COAT, (DARK, None))
    coat_front(torso, tr, (1, 2))
    back_seam(torso, tr, (1, 2, 3))
    # the belt has lost its buckle, and is knotted
    spot = on_quad(*side_quad(tr, 0, 0), 0.40, 0.5, spin=6.0)
    slab(torso, spot, [(-0.022, 0.016, 0.010, 0, 0), (0.022, 0.018, 0.012, 0, 0)], COAT_DARK, (COAT_DARK, COAT_DARK))
    slab(torso, spot @ kit._matrix((-0.006, -0.006, -0.012), (176, 12, 0)), [(0.0, 0.014, 0.004, 0, 0), (0.125, 0.018, 0.003, 0, -0.006)], COAT_DARK, (None, COAT_DARK))
    opening(torso, tr, ((3, (0.32, 0.62), (0.08, 0.98)), (4, (0.05, 0.98), (0.0, 1.0))))
    for band, v in ((2, 0.72), (2, 0.10)):
        button(torso, tr, band, 0.52, v)
    scarf_and_collar(torso, (-0.010, 0.0))
    neck = Vector((0.0, -0.040, 1.352))
    prism(torso, (0, -0.016, 1.250), neck + Vector((0, -0.004, 0.026)), (0.050, 0.050), (0.047, 0.049), "MarjaSkin")

    grip = arms(m, {"L": (0.176, 0.008, 1.182), "R": (-0.178, 0.008, 1.176)}, {
        # the left hangs, a little turned in; the right is held in front with the keys, as somebody who is on her way
        "L": ((0.230, 0.046, 0.925), (0.226, -0.044, 0.700), (-0.12, -0.24, -1.0), (1.0, -0.2, -0.1), (-0.1, -1, 0), (22.0, 28.0)),
        "R": ((-0.232, 0.034, 0.930), (-0.150, -0.192, 0.902), (0.40, -1.0, 0.04), (-0.60, -0.26, 0.62), (0.2, -0.2, 1), (60.0, 66.0)),
    })
    key_ring(m.piece("Keys", tuple(grip)), Matrix.Translation(grip) @ kit._matrix((0, 0, 0.004), (0, 6, 28)))
    skull = skull_at(neck, 0.094, 0.016, 3.0, 1.5, -4.0)
    eyes = head_of(m, neck, skull)
    m.finish(eyes, (0, -0.16, 1.06), 1.580, "marja_standing.glb")


def sitting():
    m = Person("MarjaSitting")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.096, 0.140, (0.172, -0.086), (0.206, 0.010), (0.170, 0.108), 0.086, 0.140)
    loft(seat, [body_ring(0.4485, hips), body_ring(0.590, hips, dy=0.004)], COAT)
    # the thighs are under the coat; it falls over the knees and hangs down in front, to mid-shin
    lap = [[Vector(p) for p in row] for row in (
        ((-0.180, 0.000, 0.4490), (0.182, 0.000, 0.4490), (0.194, 0.000, 0.560), (0.120, 0.000, 0.614), (-0.120, 0.000, 0.614), (-0.192, 0.000, 0.560)),
        ((-0.170, -0.300, 0.4520), (0.176, -0.300, 0.4520), (0.186, -0.310, 0.540), (0.110, -0.330, 0.584), (-0.110, -0.326, 0.582), (-0.180, -0.306, 0.540)),
        ((-0.160, -0.352, 0.430), (0.170, -0.358, 0.428), (0.178, -0.420, 0.505), (0.100, -0.430, 0.560), (-0.100, -0.424, 0.558), (-0.170, -0.414, 0.505)))]
    loft(seat, lap[::-1], COAT, (None, None))
    fall = [[Vector(p) for p in row] for row in (
        ((-0.170, -0.414, 0.505), (-0.100, -0.424, 0.558), (0.100, -0.430, 0.560), (0.178, -0.420, 0.505), (0.170, -0.350, 0.428), (-0.160, -0.344, 0.430)),
        ((-0.180, -0.446, 0.330), (-0.074, -0.464, 0.326), (0.060, -0.466, 0.322), (0.186, -0.446, 0.318), (0.180, -0.330, 0.320), (-0.172, -0.326, 0.332)),
        ((-0.186, -0.436, 0.236), (-0.080, -0.458, 0.228), (0.066, -0.460, 0.222), (0.194, -0.434, 0.214), (0.186, -0.310, 0.220), (-0.176, -0.308, 0.236)))]
    loft(seat, fall[::-1], COAT, (DARK, None))
    hem(seat, fall[::-1], 0, range(3), 0.55)
    seat.poly([Vector(p) for p in ((0.004, -0.4690, 0.226), (0.020, -0.4690, 0.225), (0.014, -0.4695, 0.324), (0.004, -0.4695, 0.324))], COAT_DARK)
    seat.poly([Vector(p) for p in ((0.004, -0.4695, 0.324), (0.014, -0.4695, 0.324), (0.012, -0.4340, 0.562), (0.002, -0.4340, 0.562))], COAT_DARK)
    # feet side by side but not in line
    for fx, fy, yaw in ((0.086, -0.390, 8.0), (-0.090, -0.366, -12.0)):
        prism(seat, (fx, -0.372, 0.420), (fx, fy + 0.014, 0.110), (0.060, 0.062), (0.033, 0.040), "MarjaTrousers", phase=0.5)
        boot(seat, fx, fy, yaw)

    torso = m.piece("Torso", (0.0, 0.016, 0.520))
    rows = [
        (0.500, (0.094, 0.150, (0.176, -0.096), (0.214, 0.008), (0.176, 0.114), 0.088, 0.148), 0.000, 0.0),
        (0.620, (0.092, 0.160, (0.170, -0.108), (0.204, 0.006), (0.170, 0.114), 0.086, 0.148), 0.000, 0.0),
        (0.770, (0.084, 0.154, (0.156, -0.104), (0.188, 0.006), (0.160, 0.112), 0.084, 0.146), -0.004, 0.0),
        (0.850, (0.068, 0.126, (0.144, -0.082), (0.188, 0.008), (0.160, 0.106), 0.086, 0.142), -0.012, -0.016),
        (0.911, (0.050, 0.088, (0.104, -0.060), (0.144, 0.010), (0.124, 0.084), 0.070, 0.114), -0.022, -0.020),
        (0.941, (0.040, 0.066, (0.064, -0.048), (0.078, 0.006), (0.068, 0.056), 0.040, 0.078), -0.030, 0.0),
    ]
    tr = [body_ring(z, shape, dy=dy, roll=roll) for z, shape, dy, roll in rows]
    loft(torso, tr, COAT, (COAT_DARK, None))
    coat_front(torso, tr, (0, 1))
    back_seam(torso, tr, (0, 1, 2))
    opening(torso, tr, ((2, (0.32, 0.62), (0.08, 0.98)), (3, (0.05, 0.98), (0.0, 1.0))))
    for band, v in ((1, 0.66), (1, 0.06)):
        button(torso, tr, band, 0.52, v)
    scarf_and_collar(torso, (-0.026, -0.335))
    neck = Vector((0.0, -0.058, 1.001))
    prism(torso, (0, -0.032, 0.915), neck + Vector((0, -0.004, 0.026)), (0.050, 0.050), (0.047, 0.049), "MarjaSkin")

    # the left hand over the right one, which has the keys, in her lap
    grip = arms(m, {"L": (0.180, 0.000, 0.847), "R": (-0.182, 0.000, 0.841)}, {
        "L": ((0.254, -0.016, 0.640), (0.102, -0.214, 0.654), (-0.92, -0.42, -0.10), (0.12, -0.20, 1.0), (0, -1, 0.3), (24.0, 30.0)),
        "R": ((-0.252, -0.022, 0.640), (-0.128, -0.250, 0.648), (0.62, -0.92, 0.02), (-0.36, -0.16, 0.90), (0.6, 0.2, 1), (46.0, 60.0)),
    }, (0.010, -0.022, 0.082))
    # they lie on the cloth between her knees
    keys = m.piece("Keys", tuple(grip))
    key_ring(keys, Matrix.Translation((grip.x, grip.y - 0.004, 0.6060)) @ kit._matrix((0, 0, 0), (-82, 0, 14)), flat=True)
    skull = skull_at(neck, 0.094, 0.018, 6.0, 1.5, 5.0)
    eyes = head_of(m, neck, skull)
    m.finish(eyes, (0, -0.18, 0.76), 1.245, "marja_sitting.glb")


# ---------------------------------------------------------------------------
# Things. These follow the rule for things: bevels and true sizes.

def loose_keys():
    m = kit.Model("MarjaKeys")
    key_ring(m.root, Matrix.Translation((0.0, 0.026, 0.0040)) @ kit._matrix((0, 0, 0), (-90, 0, 0)), flat=True, fine=True)
    m.export(os.path.join(OUT, "marja_keys.glb"))


def bag():
    """A woven plastic bag, 34 x 18 x 30: sold for the laundry room, used for everything. Handles go along the long sides."""
    m = kit.Model("MarjaBag")
    body = m.root
    # seen from above: soft corners, one long side pushed in by the thermos, the other hanging
    shape = [(-0.150, -0.078), (-0.050, -0.086), (0.060, -0.090), (0.148, -0.080), (0.166, -0.052), (0.168, 0.044), (0.150, 0.076), (0.050, 0.084), (-0.060, 0.080), (-0.150, 0.078), (-0.166, 0.050), (-0.166, -0.048)]

    def cut(z, grow, sag=0.0, lean=0.0):
        return [Vector((x * grow + lean, y * grow * (1.0 + sag * (1.0 if y < 0 else -0.4)), z)) for x, y in shape]
    # bands of the weave: blue, a pale one, a thin red, blue
    rows = [(0.000, 0.92, 0.0), (0.012, 1.00, 0.0), (0.070, 1.02, 0.05), (0.082, 1.02, 0.06), (0.120, 1.02, 0.07), (0.132, 1.02, 0.07), (0.180, 1.01, 0.05), (0.236, 0.99, 0.0)]
    tone = ("BagWeave", "BagWeave", "BagWeavePale", "BagWeave", "BagWeaveRed", "BagWeave", "BagWeave")
    rings = [cut(z, g, s, 0.004 * z / 0.2) for z, g, s in rows]
    # the rim is not level: it sinks where nothing holds it up
    rim = [0.004, -0.004, -0.010, 0.002, 0.004, 0.006, 0.004, -0.002, -0.006, 0.004, 0.006, 0.006]
    for p, dz in zip(rings[-1], rim):
        p.z += dz
    for k, (a, b) in enumerate(zip(rings[:-1], rings[1:])):
        for i in range(12):
            j = (i + 1) % 12
            body.poly([a[i], a[j], b[j], b[i]], tone[k])
    body.poly(list(reversed(rings[0])), "BagWeave")
    # strips across: every other one lies on top, so the bands have teeth
    n = 12
    for k, z0, z1 in ((0, 0.072, 0.080), (1, 0.121, 0.131)):
        for i in range(n):
            j = (i + 1) % n
            low, high = rings[2 + 2 * k], rings[3 + 2 * k]
            wide = (low[j] - low[i]).length
            count = max(1, round(wide / 0.026))
            for q in range(count):
                u0, u1 = (q + 0.10) / count, (q + 0.52) / count
                out = Vector(((low[j] - low[i]).y, -(low[j] - low[i]).x, 0)).normalized() * 0.0007
                body.poly([low[i].lerp(low[j], u0) + out, low[i].lerp(low[j], u1) + out, high[i].lerp(high[j], u1) + out, high[i].lerp(high[j], u0) + out], "BagWeave")
    # the hem, folded in, and the inside
    inner = [Vector((p.x * 0.970, p.y * 0.950, p.z - 0.001)) for p in rings[-1]]
    deep = [Vector((p.x * 0.93, p.y * 0.90, 0.100)) for p in inner]
    for a, b, mat in ((rings[-1], inner, "BagWeavePale"), (inner, deep, "BagInside")):
        for i in range(12):
            j = (i + 1) % 12
            body.poly([a[i], a[j], b[j], b[i]], mat)
    body.poly(deep, "BagInside")
    for i in range(12):         # the outside of the hem
        j = (i + 1) % 12
        out = Vector(((rings[-1][j] - rings[-1][i]).y, -(rings[-1][j] - rings[-1][i]).x, 0)).normalized() * 0.0012
        drop = Vector((0, 0, -0.018))
        body.poly([rings[-1][i] + drop + out, rings[-1][j] + drop + out, rings[-1][j] + out, rings[-1][i] + out], "BagWeavePale")
    # Handles: a flat band sewn on. The front one has fallen outward, the back one stands. Both are worn pale and thin in the grip.
    for y, tip, high in ((-0.0965, -0.052, 0.050), (0.0865, 0.006, 0.066)):
        s = -1.0 if y < 0 else 1.0
        path = [Vector(p) for p in ((-0.074, y + s * 0.001, 0.176), (-0.072, y, 0.230), (-0.058, y + tip * 0.45, 0.236 + high * 0.62), (-0.024, y + tip * 0.96, 0.236 + high * 0.96),
                                    (0.020, y + tip, 0.236 + high), (0.060, y + tip * 0.5, 0.236 + high * 0.60), (0.078, y, 0.230), (0.078, y + s * 0.001, 0.176))]
        across = Vector((0, 0, 1))
        rows2 = []
        for i, p in enumerate(path):
            d = (path[min(i + 1, 7)] - path[max(i - 1, 0)]).normalized()
            out = Vector((0, s, 0))
            across = d.cross(out).normalized()
            out = across.cross(d).normalized()
            half = 0.012 if i in (0, 1, 6, 7) else 0.0085
            rows2.append([p - across * half - out * 0.0012, p + across * half - out * 0.0012, p + across * half + out * 0.0016, p - across * half + out * 0.0016])
        for i, (a, b) in enumerate(zip(rows2[:-1], rows2[1:])):
            for k in range(4):
                j = (k + 1) % 4
                body.poly([a[k], b[k], b[j], a[j]] if s > 0 else [a[k], a[j], b[j], b[k]], "BagWeavePale" if i in (2, 3, 4) else "BagWeaveRed")
        for z in (0.184, 0.206):       # stitches
            for x in (-0.074, 0.078):
                body.box((0.016, 0.0016, 0.0016), (x, y + s * 0.0034, z), "BagWeavePale", bevel=0.0)
    # four candles, as they were put down, and the thermos: her own coffee, from before she found out about Birgitta's machine
    lids = m.part("Lids")
    for x, y, top, lean, spin in ((-0.112, -0.034, 0.2440, (4, -5), 10), (-0.048, -0.042, 0.2380, (-3, 2), 35), (-0.092, 0.034, 0.2510, (-7, -4), 60), (-0.026, 0.028, 0.2340, (3, 6), 5)):
        lids.xform = kit._matrix((x, y, top), (lean[0], lean[1], spin))
        lids.lathe([(0.0265, -0.110), (0.0275, -0.106), (0.0275, -0.014)], "CandleWhite", segs=16)
        lids.lathe([(0.0292, -0.014), (0.0296, -0.013), (0.0296, -0.002), (0.0280, 0.000), (0.0225, 0.0012), (0.0215, 0.0062), (0.0195, 0.0076), (0.0, 0.0084)], "CandleLid", segs=16)
        for q in range(6):
            a = q * math.pi / 3
            lids.cyl(0.0024, 0.0004, (0.0135 * math.cos(a), 0.0135 * math.sin(a), 0.0079), "PortCavity", segs=6)
    lids.xform = Matrix.Identity(4)
    flask = m.part("Thermos")
    flask.xform = kit._matrix((0.086, 0.004, 0.008), (3, 5, 0))
    flask.lathe([(0.0, 0.0), (0.036, 0.0), (0.038, 0.003), (0.038, 0.186), (0.034, 0.200), (0.034, 0.206)], "ThermosRed", segs=20)
    flask.lathe([(0.0355, 0.202), (0.0355, 0.256), (0.0335, 0.262), (0.0, 0.263)], "ThermosSteel", segs=20)
    flask.lathe([(0.0362, 0.202), (0.0366, 0.204), (0.0362, 0.207)], "BlackPlastic", segs=20)
    flask.xform = Matrix.Identity(4)
    m.marker("Grip", (0.0, 0.087, 0.300))
    m.export(os.path.join(OUT, "marja_bag.glb"))


write_materials()
only = os.environ.get("ONLY", "").split(",")
for name, make in (("marja_standing", standing), ("marja_sitting", sitting), ("marja_bag", bag), ("marja_keys", loose_keys)):
    if only == [""] or name in only:
        make()
print("MARJA_OK")
