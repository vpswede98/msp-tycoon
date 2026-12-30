"""The firm's first premises: the empty half of Gittan's house, a hairdresser's for 31 years.
Exports about twenty models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_office.py

Only some of them:  set ONLY=wash_sink,drying_hood  before the command.

A room still dressed for another trade. The front faces -Y. Things that stand have their origin at
the bottom centre, things on a wall have it on the wall, with the room at -Y. office_trim.glb,
window_paper.glb and firm_coils.glb are written in room coordinates, those of
tools/godot/build_office.gd, through at(x, y, z).

The network gear, the PC's insides, the monitor and the papers are the ones used elsewhere.

Markers: office_window (Sign, on the outside of the glass), mirror_back_a, _b and _c (Label), salon_counter
(Till, where the till stood), hook_board (Hook_1..4, Label_4), back_shelf (Label_Tin), door_desk (Hole, where the
handle was: the cables go down through it), pc_patched (those of make_pc_tower.py, and Label_Tape).
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402

# make_clinic.py makes its models when it is read. Here only its helpers are wanted.
ONLY = [n for n in os.environ.get("ONLY", "").split(",") if n]
os.environ["ONLY"] = "none"
from make_clinic import at, letters, lever, rod, rounded, save, screw, scuffs, upright  # noqa: E402

kit.TEXT_STEPS = 3
for ink_name, ink_colour in (("LakeSky", "#8FA3A6"), ("LakeGlow", "#D9A878"), ("LakeFar", "#6B7F83"), ("LakeSpruce", "#263633"), ("LakeWater", "#5D7478"),
                             ("LakeShore", "#4B4433"), ("LakeBoat", "#7A5334")):
    kit.MATERIALS.setdefault(ink_name, (ink_colour, 0.0, 0.55, 0.0, 1.0))
kit.MATERIALS.setdefault("Hardboard", ("#6B4A2E", 0.0, 0.75, 0.0, 1.0))
HOME = Matrix.Identity(4)
MAKERS = {}

# The room, as in build_office.gd. Four places along the left wall, by the door first.
PLACES = (1.95, 0.80, -0.38, -1.52)


def model(function):
    MAKERS[function.__name__] = function
    return function


def on_wall(x, y, z, yaw):
    """The frame of something on a wall, at a point of the room. yaw as in Godot."""
    return Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")


def surface(part, rows, mat, closed=False, both=False, out=None):
    """A skin over rows of points. closed: each row is a ring. out: a point the faces look away from."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    verts = [[tmp.verts.new(p) for p in row] for row in rows]
    wide = len(rows[0])
    for a, b in zip(verts[:-1], verts[1:]):
        for i in range(wide if closed else wide - 1):
            k = (i + 1) % wide
            tmp.faces.new((a[i], a[k], b[k], b[i]))
    tmp.normal_update()
    if out is not None:
        score = sum(f.calc_area() * f.normal.dot(f.calc_center_median() - Vector(out)) for f in tmp.faces)
        if score < 0:
            bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
    for face in tmp.faces:
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x + loop.vert.co.y, loop.vert.co.z)
    if both:
        other = tmp.copy()
        bmesh.ops.reverse_faces(other, faces=other.faces[:])
        part._merge(other, mat, (0, 0, 0), (0, 0, 0))
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def ring(w, d, z, cx=0.0, cy=0.0, square=3.0, count=48, dip=0.0):
    """A soft rectangle at height z. dip lowers the middle of its front."""
    out = []
    for i in range(count):
        a = 2 * math.pi * i / count
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** (2 / square), c) * w / 2
        y = math.copysign(abs(s) ** (2 / square), s) * d / 2
        low = dip * max(0.0, 1 - (x / (w * 0.30)) ** 2) ** 1.5 if y < 0 else 0.0
        out.append((cx + x, cy + y, z - low))
    return out


def schuko(b, x=0.0, z=0.0, mat="StripWhite"):
    """The face of one wall socket, type F, in a frame that is there already."""
    b.lathe([(0.0195, 0.0), (0.0222, 0.0), (0.0222, 0.0022), (0.0195, 0.0022), (0.0195, 0.0)], mat, loc=(x, -0.0102, z), rot=(90, 0, 0), segs=24)
    b.cyl(0.0195, 0.0004, (x, -0.0102, z), "SocketDark", rot=(90, 0, 0), segs=24)
    for dx in (-0.0095, 0.0095):
        b.cyl(0.0027, 0.0003, (x + dx, -0.0106, z), "PortCavity", rot=(90, 0, 0), segs=10)
    for dz in (-0.0172, 0.0172):
        b.box((0.0045, 0.0012, 0.0032), (x, -0.0108, z + dz), "BareZinc", bevel=0.0)


# ------------------------------------------------------------------------ the house
@model
def office_trim():
    m = kit.Model("OfficeTrim")
    b = m.root
    white = "SalonTrim"

    def skirting(p0, p1, face, high=0.115, thick=0.016):
        (x0, z0), (x1, z1) = p0, p1
        cx, cz = (x0 + x1) / 2 + face[0] * thick / 2, (z0 + z1) / 2 + face[1] * thick / 2
        length = max(abs(x1 - x0), abs(z1 - z0))
        flat = abs(x1 - x0) > abs(z1 - z0)
        b.box((length, thick, high) if flat else (thick, length, high), at(cx, high / 2, cz), white, bevel=0.005)
        b.box((length, thick + 0.004, 0.012) if flat else (thick + 0.004, length, 0.012), at(cx, 0.006, cz), "ScuffGrey", bevel=0.003)
    for p0, p1, face in (((-2.1, 3.4), (-2.1, 0.62), (1, 0)), ((-2.1, 0.617), (-2.1, -3.4), (1, 0)), ((-2.1, -3.4), (0.55, -3.4), (0, 1)),
                         ((0.553, -3.4), (2.1, -3.4), (0, 1)), ((2.1, -3.4), (2.1, -2.52), (-1, 0)), ((2.1, -1.56), (2.1, 3.4), (-1, 0)),
                         ((-2.1, 3.4), (0.86, 3.4), (0, -1)), ((1.94, 3.4), (2.1, 3.4), (0, -1))):
        skirting(p0, p1, face)
    # Where the skirting is missing there was a door to Gittan's half. A plank fills the gap, from another house.
    b.box((0.012, 0.955, 0.095), at(2.094, 0.0475, -2.04), "WhitePaintWood", rot=(0, 0, 0.5), bevel=0.002)

    # A moulding under the ceiling, in four pieces. The corner by the sink opened when the pipes froze in 1987.
    for size, where, turn in (((0.055, 6.80, 0.055), (-2.0725, 2.8725, 0.0), 0.0), ((0.055, 6.80, 0.055), (2.0725, 2.8725, 0.0), 0.0),
                              ((4.13, 0.055, 0.055), (0.012, 2.8700, -3.3725), 0.12), ((4.20, 0.055, 0.055), (0.0, 2.8725, 3.3725), 0.0)):
        b.box(size, at(*where), white, rot=(0, turn, 0), bevel=0.021, segs=3)

    # Round the window and the door: boards of teak, from the shop front. Sun has taken the varnish off the lowest ones.
    for x, y, w, h in ((-1.895, 1.60, 0.070, 1.80), (0.595, 1.60, 0.070, 1.80), (0.900, 1.245, 0.080, 2.49), (1.900, 1.245, 0.080, 2.49)):
        upright(b, (w, 0.014, h), at(x, y, 3.393), "ShopTeak", bevel=0.003)
    b.box((2.560, 0.014, 0.070), at(-0.650, 2.465, 3.393), "ShopTeak", bevel=0.003)
    b.box((1.080, 0.0142, 0.070), at(1.400, 2.465, 3.393), "ShopTeak", bevel=0.003)

    # Sockets. The hairdresser had two at every place, at the height of the hand. A few have been used more than others.
    for i, (x, y, z, yaw, count) in enumerate(((-2.1, 0.985, PLACES[0] - 0.40, 90, 2), (-2.1, 0.990, PLACES[1] - 0.41, 90, 2), (-2.1, 0.982, PLACES[2] - 0.40, 90, 2),
                                               (-2.1, 0.988, PLACES[3] - 0.37, 90, 2), (-2.1, 0.215, 2.86, 90, 1), (2.1, 1.130, 1.015, -90, 2),
                                               (2.1, 0.215, -0.52, -90, 1), (0.12, 0.975, -3.4, 0, 2))):
        b.xform = on_wall(x, y, z, yaw)
        for k in range(count):
            dx = (k - (count - 1) / 2) * 0.074
            b.box((0.076 if count > 1 else 0.082, 0.010, 0.082), (dx, -0.005, 0), "StripWhite" if i != 2 else "SocketIvory", bevel=0.002, segs=2)
            schuko(b, dx, 0.0, "StripWhite" if i != 2 else "SocketIvory")
            m.marker("Socket_%d%d" % (i + 1, k + 1), tuple(b.xform @ Vector((dx, -0.0102, 0.0))))
        if i in (1, 2):
            # Where the plug of the dryer was put in without looking, for 31 years.
            for k in range(7):
                b.box((0.010 + 0.004 * (k % 3), 0.0002, 0.0014), (-0.037 + 0.011 * k, -0.0102, -0.030 + 0.007 * (k % 4)), "ScuffGrey", rot=(0, 24 - 13 * k, 0), bevel=0.0)
        b.xform = HOME
    # The lead of the hood's old place, painted over along the skirting.
    b.box((0.010, 1.35, 0.010), at(2.079, 0.121, -1.20 + 0.33), white, bevel=0.002)

    # By the door: two switches in one frame. The lower one is for a sign that is not there any more.
    b.xform = on_wall(2.1, 1.08, 3.12, -90)
    b.box((0.082, 0.009, 0.156), (0, -0.0045, 0), "StripWhite", bevel=0.003, segs=2)
    for z, tilt in ((0.037, 3.0), (-0.037, -3.0)):
        b.box((0.0585, 0.0010, 0.0585), (0, -0.0092, z), "PaperShade", bevel=0.0)
        b.box((0.0570, 0.0050, 0.0570), (0, -0.0105, z), "KeyLight", rot=(tilt, 0, 0), bevel=0.0012)
    b.box((0.044, 0.0003, 0.011), (0.002, -0.0134, -0.050), "LabelTape", rot=(0, 1.8, 0), bevel=0.0)
    b.text("SKYLT", 0.0085, (0.002, -0.0137, -0.050), "StickerWhite", rot=(0, 1.8, 0), bold=True)
    b.xform = HOME

    # Ceiling roses: four, and lamps under two of them. From the others hangs a cord with a terminal block and tape.
    for i, z in enumerate(PLACES):
        if i in (1, 3):
            continue
        x = -1.42 + (0.03 if i else -0.01)
        b.lathe([(0.046, 0), (0.046, -0.008), (0.034, -0.020), (0.008, -0.026)], "StripWhite", loc=at(x, 2.9, z), segs=28)
        end = 2.70 if i else 2.79
        b.tube([at(x, 2.878, z), at(x + 0.004, 2.84, z + 0.006), at(x + (0.022 if i else -0.012), end + 0.03, z - 0.010), at(x + (0.030 if i else -0.026), end, z - 0.012)], 0.0032, "CordWhite", segs=8, step=0.02, lead="RoseCord%d" % i, ends=("the ceiling rose", "the terminal block"))
        b.box((0.020, 0.016, 0.022), at(x + (0.031 if i else -0.027), end - 0.010, z - 0.012), "StickerWhite", rot=(8, 12, 30), bevel=0.003)
        b.box((0.021, 0.017, 0.010), at(x + (0.031 if i else -0.027), end - 0.004, z - 0.012), "BlackPlastic", rot=(8, 12, 30), bevel=0.002)

    # The pipes to the basin come out of the back wall and go along it. The hot one has a towel's thread round the joint.
    for y, off, mat in ((0.300, 0.030, "HandleAlu"), (0.345, 0.030, "HandleAlu")):
        rod(b, [at(-0.62, y, -3.40), at(-0.62, y, -3.40 + off), at(-1.02, y, -3.40 + off)], 0.0075, mat, bend=0.02)
        b.lathe([(0.0080, 0.0), (0.0200, 0.0), (0.0180, 0.006), (0.0080, 0.007)], "HandleAlu", loc=at(-0.62, y, -3.40), rot=(90, 0, 0), segs=18)
    b.cyl(0.011, 0.028, at(-0.80, 0.345, -3.370), "TowelSand", rot=(0, 90, 0), segs=9)

    # Tiles behind the basin: 15 x 15, four high. One was changed, and one has come off.
    rng = random.Random(1977)
    b.box((1.216, 0.0060, 0.608), at(-1.20, 1.074, -3.3970), "Grout", bevel=0.001)
    for i in range(8):
        for k in range(4):
            if (i, k) == (6, 0):
                continue
            x, y = -1.20 + (i - 3.5) * 0.152, 1.074 + (k - 1.5) * 0.152
            b.box((0.1495, 0.0060, 0.1495), at(x, y, -3.3915), "TileNew" if (i, k) == (2, 2) else "TileCream",
                  rot=(rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.3, 0.3)), bevel=0.0018)
    # Lime under the tap, where it has dripped.
    for x, y, w, h in ((-1.235, 0.905, 0.012, 0.150), (-1.222, 0.860, 0.007, 0.090), (-1.249, 0.930, 0.005, 0.070)):
        b.box((w, 0.0003, h), at(x, y, -3.3884), "LimeScale", bevel=0.0)

    # A sill of worn teak in the doorway, the brass strip that kept the hair in, and the groove of the mat well.
    b.box((0.900, 0.340, 0.030), at(1.40, 0.004, 3.56), "ShopTeakBare", bevel=0.006)
    b.box((0.880, 0.045, 0.004), at(1.40, 0.0020, 3.385), "HookBrass", bevel=0.0015)
    for x in (1.02, 1.22, 1.43, 1.61, 1.79):
        b.cyl(0.0035, 0.0010, at(x, 0.0040, 3.385), "ScrewZinc", segs=8)
    # What is left at three of the places: the bracket holes of a shelf, plugged once and then not.
    for i, z in enumerate(PLACES[:3]):
        b.xform = on_wall(-2.1, 0.86, z, 90)
        for dx, dz in ((-0.21, 0.0), (0.21, 0.004), (-0.21, -0.055), (0.21, -0.051)):
            b.cyl(0.0040, 0.0008, (dx, 0, dz), "WallPlug" if (i + int(dx > 0)) % 3 else "WallHole", rot=(90, 0, 0), segs=10)
        b.xform = HOME
    # A valve for air over the counter. The dust on it is hair.
    b.lathe([(0.062, 0), (0.066, 0.006), (0.058, 0.014), (0.045, 0.012), (0.043, 0.004)], "SalonTrim", loc=at(2.1, 2.46, -0.15), rot=(90, 0, -90), segs=28, side="up")
    b.lathe([(0, 0.018), (0.030, 0.017), (0.036, 0.010), (0.034, 0.004)], "HairGrey", loc=at(2.1, 2.46, -0.15), rot=(90, 0, -90), segs=24, side="up")
    b.cyl(0.044, 0.0015, at(2.1, 2.46, -0.15), "PortCavity", rot=(90, 0, -90), segs=24)
    save(m, "office_trim")


@model
def office_window():
    """One pane, 2.4 x 1.7 m, in a frame of teak. The wall is 0.30 thick, the pane stands 0.20 out in it."""
    m = kit.Model("OfficeWindow")
    b = m.root
    w, h, f, y = 2.40, 1.70, 0.062, 0.200
    b.box((w + 0.06, 0.245, 0.028), (0, 0.092, 0.010), "ShopTeak", bevel=0.006, segs=2)
    # The front of the sill, where the paper's sun and the cat's claws have been.
    b.box((1.55, 0.060, 0.0006), (0.30, -0.0010, 0.0242), "ShopTeakBare", rot=(0, 0, 0.7), bevel=0.0)
    for x in (-w / 2 + f / 2, w / 2 - f / 2):
        upright(b, (f, 0.070, h - 0.024), (x, y, h / 2 + 0.012), "ShopTeak", bevel=0.004)
    b.box((w, 0.070, f), (0, y, h - f / 2), "ShopTeak", bevel=0.004)
    b.box((w - 0.004, 0.072, f), (0, y, 0.024 + f / 2), "ShopTeakBare", bevel=0.004)
    inner = w / 2 - f
    for x in (-inner + 0.006, inner - 0.006):
        upright(b, (0.012, 0.012, h - 2 * f - 0.024), (x, y - 0.011, h / 2 + 0.012), "ShopTeak", bevel=0.003)
    b.box((2 * inner, 0.012, 0.012), (0, y - 0.011, h - f - 0.006), "ShopTeak", bevel=0.003)
    b.box((2 * inner, 0.012, 0.012), (0, y - 0.011, 0.024 + f + 0.006), "ShopTeakBare", bevel=0.003)
    pane = m.part("Pane", weighted=False)
    pane.box((2 * inner, 0.006, h - 2 * f - 0.024), (0, y, h / 2 + 0.012), "ShopPane", bevel=0.0)
    # A rail for half a curtain, in brass, with one ring too many.
    # It sits between the sides of the opening, in front of the frame.
    rail = w / 2
    rod(b, [(-rail, 0.120, 1.000), (rail, 0.120, 0.996)], 0.0055, "HookBrass", segs=10)
    for x in (-rail, rail):
        b.cyl(0.013, 0.008, (x - math.copysign(0.004, x) - 0.004, 0.120, 0.998), "HookBrass", rot=(0, 90, 0), segs=14)
    for x, turn in ((-0.985, 8), (-0.968, -5), (0.42, 14)):
        b.lathe([(0.0085, -0.0012), (0.0110, -0.0012), (0.0110, 0.0012), (0.0085, 0.0012), (0.0085, -0.0012)], "HookBrass", loc=(x, 0.120, 0.9935), rot=(0, 90, turn), segs=18)
    # Flies on the sill, and a ring from a flower pot that stood there every summer.
    for x, yy in ((0.71, 0.075), (0.74, 0.108), (-0.33, 0.120), (0.93, 0.060)):
        b.box((0.0065, 0.0040, 0.0030), (x, yy, 0.0258), "FlySpeck", rot=(0, 0, 400 * x), bevel=0.001)
    b.lathe([(0.066, 0), (0.071, 0), (0.071, 0.0003), (0.066, 0.0003)], "ShopTeakBare", loc=(-0.72, 0.085, 0.0240), segs=36)
    m.marker("Sign", (0.0, y + 0.0036, 1.02), rot=(0, 0, 180))
    save(m, "office_window")


def paper_bump(seed):
    rng = random.Random(seed)
    waves = [(rng.uniform(1.0, 3.2), rng.uniform(1.0, 5.0), rng.uniform(0, 6.3), rng.uniform(0.0008, 0.0030)) for _ in range(5)]
    return lambda u, v: 0.004 + sum(a * (1 + math.sin(6.28 * (p * u + q * v) + o)) for p, q, o, a in waves)


@model
def window_paper():
    """Brown paper off a roll, put up from inside on the last day. Written in room coordinates.

    Object Paper is the paper, WindowPaper the tape. What stays when it comes down is window_paper_rests.
    """
    m = kit.Model("WindowPaper")
    b = m.root
    paper = m.part("Paper", weighted=False)
    # From the left as seen from inside, that is from +x. Middle x, how wide, bottom, top, lean, how far in.
    lengths = ((0.150, 0.74, 0.800, 2.352, 0.7, 0.000, 1), (-0.505, 0.75, 0.772, 2.361, -0.9, 0.005, 2), (-1.130, 0.75, 0.835, 2.349, 0.5, 0.010, 3), (-1.590, 0.42, 0.780, 2.300, -1.6, 0.015, 4))
    for x, wide, low, top, lean, near, seed in lengths:
        bump = paper_bump(seed)
        curl = {3: 0.075, 1: 0.030}.get(seed, 0.008)

        def lift(u, v, bump=bump, curl=curl, seed=seed):
            away = curl * max(0.0, 1 - v / 0.13) ** 2 * (0.4 + 0.6 * u)
            if seed == 4:
                # The tape in the corner let go, and the corner came with it.
                away += 0.17 * max(0.0, (u - 0.45) + (v - 0.86) * 2.4) ** 1.5
            return bump(u, v) + away
        paper.xform = on_wall(x, (low + top) / 2, 3.578 - near, 180) @ Matrix.Rotation(math.radians(lean), 4, "Y")
        kit.sheet(paper, wide, top - low, lift, "BrownPaper", nx=16, ny=30, back=False)
    paper.xform = HOME
    # Tape, torn with the teeth, more of it where it had come loose before.
    rng = random.Random(31)
    for x, y, turn, long in ((0.47, 2.330, 8, 0.10), (0.16, 2.352, -4, 0.07), (-0.13, 2.350, 87, 0.11), (-0.17, 1.72, 84, 0.13), (-0.14, 1.06, 95, 0.09), (-0.52, 2.358, 3, 0.12),
                             (-0.80, 2.350, 82, 0.10), (-0.82, 1.55, 93, 0.16), (-0.79, 1.40, 99, 0.12), (-1.15, 2.345, -7, 0.08), (-1.44, 2.300, 88, 0.09), (-1.46, 1.28, 85, 0.12),
                             (0.485, 1.60, 91, 0.08), (0.480, 0.98, 80, 0.10), (-1.770, 1.75, 94, 0.09), (-1.765, 0.93, 86, 0.11), (0.10, 0.822, 5, 0.09), (-0.60, 0.800, -6, 0.10)):
        b.box((long, 0.0003, 0.0240), at(x, y, 3.545 - rng.uniform(0.0, 0.003)), "PackingTape" if rng.random() < 0.7 else "MaskingTape", rot=(0, turn, 0), bevel=0.0)
    save(m, "window_paper")


@model
def window_paper_rests():
    """After it has come down: tape that held better than the paper, and the paper itself, rolled up by the door."""
    m = kit.Model("WindowPaperRests")
    b = m.root
    # On the front of the frame, which is at 3.565. The torn edge hangs in over the glass.
    for i, (x, y, turn, w, h) in enumerate(((0.440, 2.374, 8, 0.10, 0.024), (-0.52, 2.373, 3, 0.12, 0.024), (0.503, 1.60, 91, 0.08, 0.024), (-1.803, 0.93, -94, 0.11, 0.024))):
        b.box((w, 0.0003, h), at(x, y, 3.5640), "PackingTape", rot=(0, turn, 0), bevel=0.0)
        b.poly([(-w * 0.45, 0, -0.026), (-w * 0.1, 0, -0.041), (w * 0.05, 0, -0.022), (w * 0.38, 0, -0.050), (w * 0.47, 0, 0.004), (-w * 0.47, 0, 0.004)], "KraftPaper",
               loc=at(x, y, 3.5644), rot=(0, turn, 0))
    # The roll, in the corner. It is loose, and has begun to open at the top.
    b.xform = Matrix.Translation(at(2.005, 0.0, 3.262)) @ Matrix.Rotation(math.radians(5.5), 4, "X") @ Matrix.Rotation(math.radians(3.0), 4, "Y")
    rows = []
    for k in range(9):
        z = 0.002 + 0.76 * k / 8
        row = []
        for i in range(66):
            a = 2 * math.pi * i / 22
            r = 0.030 + 0.0075 * i / 22 + 0.004 * math.sin(3 * a + k * 0.7) + 0.012 * (k / 8) ** 3 * i / 66
            row.append((r * math.cos(a), r * math.sin(a), z + 0.010 * math.sin(a * 0.31 + k)))
        rows.append(row)
    surface(b, rows, "KraftPaper", both=True)
    b.box((0.070, 0.0004, 0.024), (0.0, -0.0560, 0.41), "PackingTape", rot=(0, 9, 0), bevel=0.0)
    b.xform = HOME
    save(m, "window_paper_rests")


# What the razor blade left of the last two letters, as (across, up, length, turn): bits of a stem, of a bow and of a leg.
GLUED = ((-0.0405, -0.069, 0.013, 90), (-0.0300, -0.0245, 0.009, 4), (-0.0110, -0.072, 0.008, 58), (0.0120, -0.034, 0.016, 90), (0.0360, -0.0500, 0.007, -12))


@model
def office_door():
    """The door to the street, 0.86 x 2.06, hinges at x = 0 and the leaf along -x. With the light over it.

    Objects: OfficeDoor, Pane, OpenCard (turns round its own hook), and Glass over the door.
    """
    m = kit.Model("OfficeDoor")
    b = m.root
    w, h, t, y = 0.850, 2.060, 0.045, 0.150
    x0, x1, mid = -0.020, -0.020 - w, -0.020 - w / 2
    foot = 0.022
    side, low, top = 0.115, 0.300, 0.115
    for x in (x0 - side / 2, x1 + side / 2):
        upright(b, (side, t, h), (x, y, foot + h / 2), "ShopTeak", bevel=0.004)
    b.box((w - 2 * side, t, low), (mid, y, foot + low / 2), "ShopTeak", bevel=0.002)
    b.box((w - 2 * side, t, top), (mid, y, foot + h - top / 2), "ShopTeak", bevel=0.002)
    gx, gz0, gz1 = w / 2 - side, foot + low, foot + h - top
    for x in (mid - gx + 0.006, mid + gx - 0.006):
        upright(b, (0.012, 0.012, gz1 - gz0), (x, y - 0.014, (gz0 + gz1) / 2), "ShopTeak", bevel=0.003)
    for z in (gz0 + 0.006, gz1 - 0.006):
        b.box((2 * gx, 0.012, 0.012), (mid, y - 0.014, z), "ShopTeak", bevel=0.003)
    pane = m.part("Pane", weighted=False)
    pane.box((2 * gx, 0.006, gz1 - gz0), (mid, y, (gz0 + gz1) / 2), "ShopPane", bevel=0.0)
    # Kicked, wiped and kicked. The plate is brass and only as wide as a shoe.
    b.box((0.560, 0.0012, 0.150), (mid + 0.02, y - t / 2 - 0.0006, foot + 0.105), "HookBrass", bevel=0.0004)
    for x in (-0.25, -0.02, 0.26):
        screw(b, mid + 0.02 + x, y - t / 2 - 0.0012, foot + 0.170, 30 + 210 * x, 0.003)
    scuffs(b, 8, 18, mid - 0.24, mid + 0.27, 0.05, 0.19, y - t / 2 - 0.0014, "PrintDark")
    # The way in for letters, seen from behind, and a lock that was changed once: the old hole has a lid.
    b.box((0.270, 0.0016, 0.062), (mid - 0.01, y - t / 2 - 0.0008, 0.272), "HandleAlu", bevel=0.0006)
    b.box((0.245, 0.0040, 0.040), (mid - 0.01, y - t / 2 - 0.0028, 0.270), "HandleAlu", rot=(4, 0, 0), bevel=0.0012)
    front = y - t / 2
    lever(b, x1 + 0.052, 1.050, front, 1, "HookBrass")
    b.cyl(0.0140, 0.010, (x1 + 0.052, front, 1.205), "HandleAlu", rot=(90, 0, 0), segs=18, bevel=0.002)
    b.box((0.010, 0.012, 0.024), (x1 + 0.052, front - 0.015, 1.205), "HandleAlu", rot=(0, 24, 0), bevel=0.003)
    b.cyl(0.0155, 0.002, (x1 + 0.056, front, 1.290), "BareZinc", rot=(90, 0, 0), segs=18, bevel=0.0006)
    b.box((0.230, 0.045, 0.058), (x0 - 0.185, front - 0.022, foot + h - 0.052), "HandleAlu", bevel=0.004, segs=2)
    rod(b, [(x0 - 0.135, front - 0.050, foot + h - 0.020), (x0 - 0.325, front - 0.115, foot + h - 0.016)], 0.006, "HandleAlu")
    rod(b, [(x0 - 0.325, front - 0.115, foot + h - 0.016), (x0 - 0.185, front - 0.010, foot + h + 0.040)], 0.005, "HandleAlu")
    for z in (0.27, 1.05, 1.86):
        b.cyl(0.0075, 0.085, (x0 + 0.006, front - 0.004, z), "HookBrass", segs=12, bevel=0.001)

    # The frame, and the narrow pane over the door.
    for x in (0.004, x1 - 0.024):
        upright(b, (0.048, 0.090, 2.420), (x + (0.020 if x > -0.1 else -0.020), y + 0.004, 1.210), "ShopTeak", bevel=0.003)
    for z in (2.112, 2.398):
        b.box((w + 0.040, 0.090, 0.045), (mid, y + 0.004, z), "ShopTeak", bevel=0.003)
    over = m.part("Glass", weighted=False)
    over.box((w + 0.036, 0.006, 0.244), (mid, y, 2.255), "ShopPane", bevel=0.0)

    # On the outside of the pane: letters somebody has scraped at with a razor blade, and given up. We read them from behind.
    b.xform = Matrix.Translation((mid + 0.004, y + 0.0034, 1.640)) @ Matrix.Rotation(math.pi, 4, "Z")
    for text, size, x, z in (("DAM", 0.072, -0.150, 0.045), ("&", 0.050, 0.018, 0.030), ("HE", 0.072, -0.150, -0.050)):
        b.text(text, size, (x, 0, z), "LetterWhite", align="LEFT", bold=True)
    # The glue of the two that are gone still holds the dust, so the pane remembers the whole word.
    b.text("HERR", 0.072, (-0.150, 0.0003, -0.050), "GlueFilm", align="LEFT", bold=True)
    for x, z, sx, turn in GLUED:
        b.box((sx, 0.0002, 0.0042), (x, 0, z), "LetterWhite", rot=(0, turn, 0), bevel=0.0)
    b.xform = HOME

    # The card on its hook. From here it says what the street does not see.
    b.cyl(0.013, 0.006, (mid, y - 0.0030, 1.455), "FootPlastic", rot=(90, 0, 0), segs=16, bevel=0.002)
    card = m.part("OpenCard", weighted=False)
    card.box((0.210, 0.0016, 0.105), (0, 0, -0.105), "PaperOld", rot=(0, 0.0, 0), bevel=0.0004)
    for s in (-1, 1):
        card.tube([(0, 0, 0), (s * 0.085, 0, -0.054)], 0.0008, "PrintDark", segs=5, smooth=False)
        card.box((0.190, 0.0002, 0.0014), (0, s * 0.0010, -0.063), "CounterSalmon", bevel=0.0)
        card.box((0.190, 0.0002, 0.0014), (0, s * 0.0010, -0.147), "CounterSalmon", bevel=0.0)
    card.text("\u00d6PPET", 0.044, (0, -0.0011, -0.105), "PrintDark", bold=True)
    card.text("ST\u00c4NGT", 0.044, (0, 0.0011, -0.105), "PrintDark", rot=(0, 0, 180), bold=True)
    m.marker("Card", (mid, y - 0.0110, 1.455))
    save(m, "office_door")


# ------------------------------------------------------------------ the other trade
def mirror(name, seed, wide, high, label, turn):
    """One of the four, seen from behind, standing on its edge. The fourth went with the hairdresser."""
    m = kit.Model("MirrorBack")
    b = m.root
    rng = random.Random(seed)
    unit = [(0.0, 0.0), (0.968, 0.0)]
    b.xform = Matrix.Translation((0, 0, high / 2 + 0.018)) @ Matrix.Rotation(math.radians(turn), 4, "Y")
    b.lathe(unit, "MirrorBack", loc=(0, -0.0125, 0), rot=(90, 0, 0), segs=56, scale=(wide / 2 - 0.018, high / 2 - 0.018, 1.0), side="up")
    # The frame goes round the edge. It was gilt, and is white where it has been dusted.
    rows = []
    for off, y in ((-0.020, -0.0120), (-0.018, -0.0170), (-0.002, -0.0180), (0.005, -0.0120), (0.007, 0.0), (0.003, 0.0120), (-0.004, 0.0160)):
        rows.append([((wide / 2 + off) * math.cos(a), y, (high / 2 + off) * math.sin(a)) for a in [2 * math.pi * i / 64 for i in range(64)]])
    surface(b, rows, "MirrorGilt", closed=True, out=(0, 0.02, 0))
    # The clips that hold the board, bent over by hand, and one that broke.
    for i in range(9):
        a = 2 * math.pi * (i + rng.uniform(-0.18, 0.18)) / 9
        if i == 4:
            continue
        x, z = (wide / 2 - 0.036) * math.cos(a), (high / 2 - 0.036) * math.sin(a)
        b.box((0.034, 0.0014, 0.011), (x, -0.0150, z), "BareZinc", rot=(0, -math.degrees(math.atan2(z / high, x / wide)) + rng.uniform(-9, 9), 0), bevel=0.0004)
    # Four plates for the screws, and the wire somebody did not trust them without.
    for sx, sz in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        x, z = sx * wide * 0.27, sz * high * 0.29
        b.box((0.024, 0.0018, 0.050), (x, -0.0145, z), "BareZinc", rot=(0, rng.uniform(-4, 4), 0), bevel=0.0006)
        b.cyl(0.0040, 0.0006, (x, -0.0152, z + 0.012), "PortCavity", rot=(90, 0, 0), segs=12)
        b.cyl(0.0028, 0.0012, (x, -0.0152, z - 0.010), "ScrewZinc", rot=(90, 0, 0), segs=10)
    left, right = (-wide * 0.27, -0.0175, high * 0.265), (wide * 0.27, -0.0175, high * 0.265)
    b.tube([left, (-wide * 0.10, -0.0190, high * 0.225), (wide * 0.08, -0.0195, high * 0.212 + rng.uniform(-0.01, 0.01)), right], 0.0011, "BareZinc", segs=6)
    for x in (left, right):
        for k in range(4):
            b.cyl(0.0024, 0.0030, (x[0] - math.copysign(0.008 + 0.004 * k, x[0]), -0.0178, x[2] - 0.003 * k), "BareZinc", rot=(0, 90, 0), segs=6)
    # Damp has drawn a map on the board, and a paper label tells the size.
    for i in range(3):
        cx, cz, r = rng.uniform(-0.10, 0.10), -high * rng.uniform(0.05, 0.36), rng.uniform(0.020, 0.055)
        pts = [(cx + r * rng.uniform(0.7, 1.3) * math.cos(a), -0.0129 - 0.0001 * i, cz + r * 0.7 * rng.uniform(0.7, 1.3) * math.sin(a)) for a in [6.283 * k / 14 for k in range(14)]]
        b.poly(pts, "Hardboard")
    lx, lz = rng.uniform(-0.05, 0.03), rng.uniform(-0.02, 0.05)
    lean = rng.uniform(-3, 3)
    b.box((0.092, 0.0003, 0.056), (lx, -0.0131, lz), "PaperOld", rot=(0, lean, 0), bevel=0.0)
    b.text("SPEGEL oval, slipad kant", 0.0062, (lx, -0.0135, lz + 0.016), "PrintDark", rot=(0, lean, 0))
    b.text(label, 0.0100, (lx, -0.0135, lz + 0.001), "PrintDark", rot=(0, lean, 0), bold=True)
    b.box((0.070, 0.0002, 0.0008), (lx, -0.0135, lz - 0.013), "PrintDark", rot=(0, lean, 0), bevel=0.0)
    m.marker("Label", (0.02, -0.0136, high * 0.12), rot=(0, 0, 0), xform=b.xform)
    b.xform = HOME
    save(m, name)


@model
def mirror_back_a():
    mirror("mirror_back_a", 3, 0.56, 0.86, "56 x 86", 1.5)


@model
def mirror_back_b():
    mirror("mirror_back_b", 14, 0.56, 0.86, "56 x 86", 178.0)


@model
def mirror_back_c():
    mirror("mirror_back_c", 27, 0.52, 0.80, "52 x 80", -4.0)


@model
def mirror_towels():
    """What they stand on, so that the edge is not chipped: three towels, folded by three different people."""
    m = kit.Model("MirrorTowels")
    b = m.root
    for x, y, w, d, h, turn, mat in ((-0.43, 0.0, 0.44, 0.20, 0.020, 3, "TowelRose"), (0.02, 0.03, 0.38, 0.24, 0.026, -8, "TowelSand"), (0.45, -0.01, 0.42, 0.17, 0.017, 2, "TowelRose")):
        rounded(b, (w, d, h), (x, y, h / 2), mat, rot=(0, 0, turn), r=h * 0.48, crown=0.003)
        rounded(b, (w * 0.96, d * 0.55, h * 0.7), (x + 0.008, y - d * 0.20, h * 1.05), mat, rot=(0, 0, turn + 2.5), r=h * 0.32, crown=0.002)
    save(m, "mirror_towels")


@model
def leftovers():
    """What a last sweeping misses. In room coordinates: hair along the skirting, a curler, pins, a comb, a card."""
    m = kit.Model("Leftovers")
    b = m.root
    rng = random.Random(311)
    # Hair goes where the draught takes it: to the corners, and behind what stands.
    for cx, cz, wide, deep, many in ((-2.045, -2.10, 0.030, 0.40, 26), (-2.050, -0.95, 0.025, 0.16, 12), (-0.86, -3.345, 0.12, 0.030, 16), (2.045, -1.18, 0.030, 0.10, 9), (-2.045, 1.30, 0.022, 0.20, 10), (2.050, 0.30, 0.025, 0.12, 9), (-1.62, 3.345, 0.18, 0.025, 8)):
        shade_of = rng.choice(("HairGrey", "HairBrown", "HairGrey"))
        for _ in range(many):
            x, z = cx + rng.gauss(0, wide * 0.5), cz + rng.gauss(0, deep * 0.5)
            x, z = max(-2.078, min(2.078, x)), max(-3.378, min(3.378, z))
            a, bow = rng.uniform(0, 6.283), rng.uniform(-0.014, 0.014)
            long = rng.uniform(0.012, 0.034)
            c, s = math.cos(a) * long / 2, math.sin(a) * long / 2
            b.tube([at(x - c, 0.0012, z - s), at(x + bow * s * 20, rng.uniform(0.002, 0.007), z - bow * c * 20), at(x + c, 0.0012, z + s)], 0.0006, shade_of, segs=3, step=0.01)
    # A curler that rolled under the basin's cabinet as far as it could, and one in front of the mirrors.
    for x, z, turn, mat, r in ((-0.865, -2.985, 28, "CurlerPink", 0.0095), (1.44, -2.71, 113, "CurlerGreen", 0.0120)):
        b.xform = Matrix.Translation(at(x, r * 1.12, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "Y")
        b.lathe([(r * 0.8, -0.030), (r, -0.030), (r, 0.030), (r * 0.8, 0.030), (r * 0.8, -0.030)], mat, segs=14)
        for k in range(7):
            q = 6.283 * k / 7
            b.box((0.0016, 0.0016, 0.052), (r * 1.10 * math.cos(q), r * 1.10 * math.sin(q), 0), mat, bevel=0.0)
        b.xform = HOME
    for x, z, a in ((-1.62, 0.36, 40), (-1.71, 0.41, 115), (-1.13, -1.98, 170), (-0.42, 1.12, 75), (1.31, 0.33, 20)):
        b.xform = Matrix.Translation(at(x, 0.0012, z)) @ Matrix.Rotation(math.radians(a), 4, "Z")
        b.tube([(-0.024, 0.0022, 0), (0.0, 0.0030, 0), (0.024, 0.0010, 0), (0.026, -0.0012, 0), (0.024, -0.0024, 0), (-0.020, -0.0016, 0)], 0.0006, "BlackPlastic", segs=4, step=0.01)
        b.xform = HOME
    # A comb behind the radiator's pipe end.
    b.xform = Matrix.Translation(at(-1.93, 0.0020, -0.80)) @ Matrix.Rotation(math.radians(64), 4, "Z")
    b.box((0.165, 0.0085, 0.0030), (0, 0.010, 0), "CombBlack", bevel=0.001)
    for k in range(38):
        if k in (11, 12, 29):
            continue
        b.box((0.0021, 0.0170, 0.0018), (-0.078 + 0.0041 * k, -0.002, 0), "CombBlack", bevel=0.0)
    b.xform = HOME
    # The telephone's socket over the counter, with nothing in it since the first of April, and its pencilled number gone.
    b.xform = on_wall(2.1, 1.31, 1.47, -90)
    b.box((0.062, 0.026, 0.062), (0, -0.013, 0), "SocketIvory", bevel=0.005, segs=2)
    for x, z in ((-0.012, 0.008), (0.012, 0.008), (0.0, -0.010), (-0.013, -0.012), (0.013, -0.012)):
        b.box((0.0024, 0.0004, 0.0085), (x, -0.0262, z), "PortCavity", bevel=0.0)
    b.box((0.012, 0.010, 0.30), (0.012, -0.005, -0.181), "SalonTrim", bevel=0.002)
    b.xform = HOME
    save(m, "leftovers")


@model
def wash_sink():
    """A basin to wash hair in, on its cabinet: rose, 1977, with a dip in the front for the neck. 0.52 x 0.60, 0.93 high."""
    m = kit.Model("WashSink")
    b = m.root
    cy = -0.330
    rose = "BasinRose"
    rows = [ring(0.40, 0.44, 0.700, cy=cy + 0.01), ring(0.47, 0.54, 0.775, cy=cy), ring(0.515, 0.590, 0.870, cy=cy, dip=0.040), ring(0.525, 0.600, 0.905, cy=cy, dip=0.055),
            ring(0.520, 0.594, 0.922, cy=cy, dip=0.060), ring(0.505, 0.578, 0.930, cy=cy, dip=0.062), ring(0.470, 0.500, 0.930, cy=cy - 0.018, dip=0.062),
            ring(0.450, 0.478, 0.922, cy=cy - 0.018, dip=0.060), ring(0.420, 0.440, 0.880, cy=cy - 0.016, dip=0.040), ring(0.350, 0.360, 0.800, cy=cy - 0.010, dip=0.010, square=2.6),
            ring(0.220, 0.230, 0.762, cy=cy, square=2.2), ring(0.050, 0.050, 0.752, cy=cy, square=2.0)]
    surface(b, rows[:6], rose, closed=True, out=(0, cy, 0.85))
    # Inside it the faces look the other way.
    tmp = [list(r) for r in rows[5:]]
    surface(b, tmp, rose, closed=True)
    b.cyl(0.026, 0.003, (0, cy, 0.7515), "Chrome", segs=20, bevel=0.001)
    for i in range(5):
        a = 6.283 * i / 5
        b.cyl(0.0035, 0.0005, (0.012 * math.cos(a), cy + 0.012 * math.sin(a), 0.7545), "PortCavity", segs=8)
    # The rubber for the neck. It has gone sticky and somebody has put talcum on it.
    pts = []
    for i in range(13):
        u = i / 12 * 2 - 1
        x = u * 0.150
        pts.append((x, cy - 0.283 + 0.014 * u * u, 0.934 - 0.062 * max(0.0, 1 - (x / 0.156) ** 2) ** 1.5))
    b.tube(pts, 0.0150, "RubberBlack", segs=10, step=0.02)
    b.tube([(p[0] * 0.72, p[1] - 0.004, p[2] + 0.0052) for p in pts[2:-2]], 0.0105, "ScuffGrey", segs=8, step=0.02)
    # The mixer at the back, the hose and its rose in the hook.
    b.box((0.150, 0.046, 0.034), (0, -0.070, 0.946), "Chrome", bevel=0.010, segs=3)
    for x, mat in ((-0.094, "KeyStop"), (0.094, "CoilBlue")):
        b.lathe([(0, 0.044), (0.014, 0.043), (0.021, 0.034), (0.020, 0.010), (0.011, 0.0)], "Chrome", loc=(x, -0.070, 0.946), rot=(0, math.copysign(90, x), 0), segs=12)
        b.cyl(0.0065, 0.0008, (x + math.copysign(0.0440, x), -0.070, 0.946), mat, rot=(0, 90, 0), segs=12)
    rod(b, [(0.030, -0.070, 0.955), (0.030, -0.070, 1.035), (0.032, -0.150, 1.052), (0.032, -0.182, 1.028)], 0.0080, "Chrome", bend=0.035, segs=12)
    b.cyl(0.012, 0.030, (-0.046, -0.070, 0.958), "Chrome", segs=14, bevel=0.002)
    b.tube([(-0.046, -0.070, 0.975), (-0.050, -0.066, 1.040), (-0.110, -0.075, 1.085), (-0.178, -0.120, 1.010), (-0.205, -0.170, 0.952), (-0.180, -0.230, 0.905), (-0.150, -0.260, 0.850)], 0.0068, "HoseGrey", segs=10, step=0.015)
    b.lathe([(0.0085, 0.0), (0.011, 0.030), (0.013, 0.075), (0.026, 0.096), (0.028, 0.108), (0, 0.110)], "BlackPlastic", loc=(-0.150, -0.260, 0.862), rot=(148, 26, 0), segs=18)
    # The cabinet, not from the same year. The door is a little open: the magnet let go.
    b.box((0.400, 0.400, 0.640), (0, -0.230, 0.380), "CounterTop", bevel=0.003)
    b.box((0.370, 0.360, 0.060), (0, -0.215, 0.030), "PlinthDark", bevel=0.002)
    b.box((0.396, 0.0180, 0.600), (0.0055, -0.4430, 0.380), "CounterSalmon", rot=(0, 0, 2.2), bevel=0.002)
    b.cyl(0.0050, 0.018, (0.165, -0.460, 0.590), "HandleAlu", rot=(90, 0, 0), segs=10)
    b.lathe([(0, 0.018), (0.012, 0.017), (0.014, 0.010), (0.007, 0.0)], "HandleAlu", loc=(0.165, -0.472, 0.590), rot=(90, 0, 0), segs=16)
    scuffs(b, 5, 14, -0.17, 0.17, 0.09, 0.24, -0.4530, "ScuffGrey")
    # Water has been behind the laminate at the foot of it.
    for x, w, h in ((-0.150, 0.070, 0.030), (-0.060, 0.120, 0.018), (0.110, 0.060, 0.024)):
        b.box((w, 0.0006, h), (x, -0.4525 - 0.0384 * x, 0.082 + h / 2), "Chipboard", rot=(0, 0, 2.2), bevel=0.0002)
    b.tube([(0.14, -0.030, 0.330), (0.10, -0.050, 0.440), (0.060, -0.075, 0.560)], 0.010, "HandleAlu", segs=10)
    save(m, "wash_sink")


@model
def drying_hood():
    """On its stand, and nobody wants it. The origin is on the floor under the middle of the hood; it opens 1.35 up.

    The stand is behind it and to the right, clear of whoever sits there. Object HoodTop is the hood itself.
    """
    m = kit.Model("DryingHood")
    b = m.root
    px, py = 0.330, 0.170
    for i in range(5):
        a = math.radians(72 * i + 20)
        c, s = math.cos(a), math.sin(a)
        b.xform = Matrix.Translation((px, py, 0)) @ Matrix.Rotation(a, 4, "Z")
        rounded(b, (0.260, 0.034, 0.022), (0.140, 0, 0.074), "Chrome", rot=(0, 6, 0), r=0.009, steps=2)
        b.xform = Matrix.Translation((px + 0.255 * c, py + 0.255 * s, 0)) @ Matrix.Rotation(a + 1.1 * i, 4, "Z")
        b.cyl(0.024, 0.018, (0.008, 0.009, 0.024), "BlackPlastic", rot=(90, 0, 0), segs=18, bevel=0.003)
        b.cyl(0.006, 0.040, (0, 0, 0.026), "HandleAlu", segs=10)
        # Hair has wound itself round the wheels for 31 years.
        b.cyl(0.0105, 0.012, (0.008, 0.021, 0.024), ("HairGrey", "HairBrown")[i % 2], rot=(90, 0, 0), segs=9)
        b.xform = HOME
    b.cyl(0.027, 0.060, (px, py, 0.060), "BlackPlastic", segs=18, bevel=0.004)
    b.cyl(0.0165, 0.900, (px, py, 0.100), "Chrome", segs=18)
    b.cyl(0.0125, 0.560, (px, py, 0.990), "Chrome", segs=16)
    b.cyl(0.0215, 0.055, (px, py, 0.965), "BlackPlastic", segs=18, bevel=0.004)
    b.cyl(0.0070, 0.032, (px + 0.018, py, 0.992), "BlackPlastic", rot=(0, 90, 0), segs=10)
    b.lathe([(0, 0.020), (0.015, 0.018), (0.018, 0.008), (0.010, 0)], "BlackPlastic", loc=(px + 0.046, py, 0.992), rot=(0, 90, 0), segs=7)
    t = m.part("HoodTop")
    lean = kit._matrix((0, 0, 1.350), (5, 0, 0))
    t.xform = lean
    egg = (0.94, 1.12, 1.0)
    inside = (0.85, 1.12, 1.0)  # room for the works between the mesh and the shell
    shell = [(0.176, 0.050), (0.180, 0.060), (0.181, 0.130), (0.174, 0.200), (0.152, 0.262), (0.112, 0.306), (0.060, 0.328), (0.0, 0.334)]
    t.lathe(shell, "HoodCream", segs=48, scale=egg)
    t.lathe([(0.183, 0.052), (0.187, 0.058), (0.187, 0.070), (0.182, 0.076)], "CounterSalmon", segs=48, scale=egg)
    t.lathe([(0.1660, 0.054), (0.1660, 0.180), (0.120, 0.262), (0.0, 0.285)], "HoodMesh", segs=40, scale=inside, side="in")
    for k in range(6):
        t.lathe([(0.1600 - 0.003 * k, 0.075 + 0.020 * k), (0.1640 - 0.003 * k, 0.077 + 0.020 * k), (0.1640 - 0.003 * k, 0.0785 + 0.020 * k)], "PortCavity", segs=40, scale=inside, side="in")
    visor = m.part("HoodVisor", weighted=False)
    visor.xform = lean
    visor.lathe([(0.176, -0.020), (0.180, 0.0), (0.178, 0.052)], "HoodSmoke", segs=40, scale=egg)
    # The side with the knobs: heat 1 to 3, and minutes to 60. The hand that did it is worn into the print.
    t.xform = lean @ Matrix.Translation((0.158, 0.02, 0.145)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    rounded(t, (0.150, 0.040, 0.130), (0, -0.009, 0), "HoodCream", r=0.018, steps=3)  # and none of it down where the head is
    for x, z, r, seed in ((-0.034, 0.012, 0.0190, 1), (0.034, 0.012, 0.0165, 2)):
        t.cyl(r, 0.014, (x, -0.028, z), "BlackPlastic", rot=(90, 0, 0), segs=20, bevel=0.003)
        t.box((0.0028, 0.0010, r * 0.9), (x, -0.0425, z + r * 0.4), "StickerWhite", rot=(0, 40 * seed, 0), bevel=0.0)
        for k in range(7 if seed == 1 else 3):
            a = math.radians(-120 + (40 if seed == 1 else 90) * k)
            t.box((0.0018, 0.0003, 0.0045), (x + (r + 0.006) * math.sin(a), -0.0292, z + (r + 0.006) * math.cos(a)), "PrintDark", rot=(0, math.degrees(a), 0), bevel=0.0)
    t.text("MINUTER", 0.0070, (-0.034, -0.0294, -0.022), "PrintDark")
    t.text("V\u00c4RME", 0.0070, (0.034, -0.0294, -0.022), "PrintDark")
    # The lamp that says it is on, a part of its own so that it can be lit.
    t.cyl(0.0056, 0.0010, (0.0, -0.0288, -0.044), "BlackPlastic", rot=(90, 0, 0), segs=14)
    pilot = m.part("HoodPilot")
    pilot.xform = t.xform
    pilot.cyl(0.0040, 0.0024, (0.0, -0.0298, -0.044), "PrintRed", rot=(90, 0, 0), segs=12, bevel=0.0006)
    t.xform = HOME
    # The arm from the stand, and the lead tied up with a curler's elastic.
    rod(t, [(px, py, 1.530), (px, py, 1.565), (0.205, 0.075, 1.580), (0.165, 0.050, 1.550)], 0.0125, "Chrome", bend=0.03, segs=12)
    # Unplugged it hangs there. Plugged in, office_room.gd shows a lead to the socket instead of this part.
    lead = m.part("HoodLead")
    lead.tube([(px, py + 0.020, 1.300), (px + 0.026, py + 0.030, 1.10), (px + 0.034, py + 0.020, 0.80), (px + 0.026, py + 0.026, 0.62), (px + 0.036, py + 0.038, 0.525), (px + 0.036, py + 0.018, 0.500), (px + 0.031, py - 0.002, 0.525), (px + 0.026, py - 0.004, 0.62), (px + 0.050, py + 0.022, 0.70)], 0.0038, "BlackPlastic", segs=8, lead="HoodLeadUp", ends=("the stand", "itself"))
    lead.tube([(px + 0.050, py + 0.022, 0.70), (px + 0.058, py + 0.014, 0.56), (px + 0.044, py - 0.010, 0.44), (px + 0.060, py + 0.014, 0.36)], 0.0038, "BlackPlastic", segs=8, lead="HoodLeadDown", ends=("itself", "its plug"))
    lead.cyl(0.017, 0.030, (px + 0.060, py + 0.014, 0.330), "BlackPlastic", segs=16, bevel=0.003)
    lead.lathe([(0.030, -0.003), (0.034, 0), (0.030, 0.003)], "CurlerPink", loc=(px + 0.043, py + 0.010, 0.635), rot=(20, 0, 0), segs=16)
    m.marker("Lead", (px, py + 0.020, 1.300))
    m.marker("Glow", (0, 0, 1.560))
    save(m, "drying_hood")


@model
def hood_chair():
    """To sit in under the hood: rust-red vinyl on a bent tube, low, 1977. The seat is 0.44 up. Tape on the one crack."""
    m = kit.Model("HoodChair")
    b = m.root
    for s in (-1, 1):
        x = s * 0.285
        rod(b, [(x, 0.110, 0.013), (x, -0.250, 0.013), (x, -0.262, 0.580), (x, 0.190, 0.600), (x, 0.205, 0.335)], 0.0125, "TubeGrey", bend=0.06, segs=12)
        rounded(b, (0.050, 0.330, 0.028), (x, -0.060, 0.612), "VinylBlackWorn" if s < 0 else "VinylBlack", rot=(1.5, 0, 0), r=0.013)
        b.cyl(0.016, 0.006, (x, -0.20, 0.0), "BlackPlastic", segs=12)
    # One tube, bent: along the floor on both sides and across behind.
    rod(b, [(-0.285, 0.100, 0.013), (-0.285, 0.262, 0.013), (0.285, 0.262, 0.013), (0.285, 0.100, 0.013)], 0.0125, "TubeGrey", bend=0.05, segs=12)
    # What carries the seat, before and behind, and what goes through the back.
    for y, z in ((-0.256, 0.350), (0.205, 0.341), (0.195, 0.598)):
        rod(b, [(-0.285, y, z), (0.285, y, z)], 0.0105, "TubeGrey")
    rounded(b, (0.525, 0.520, 0.105), (0, -0.015, 0.402), "VinylRust", rot=(2, 0, 0), r=0.042, crown=0.016, sag=0.030)
    rounded(b, (0.505, 0.100, 0.440), (0, 0.235, 0.660), "VinylRust", rot=(-13, 0, 0), r=0.044)
    # Buttons in the back, one gone, and the seam along the seat.
    for x, z in ((-0.130, 0.735), (0.0, 0.732), (0.130, 0.735), (-0.065, 0.610), (0.065, 0.612)):
        if (x, z) == (0.130, 0.735):
            b.cyl(0.005, 0.001, (x, 0.1838 + (z - 0.66) * 0.23, z), "PortCavity", rot=(77, 0, 0), segs=10)
            continue
        b.lathe([(0, 0.004), (0.008, 0.003), (0.011, 0)], "VinylRustWorn", loc=(x, 0.1839 + (z - 0.66) * 0.23, z), rot=(77, 0, 0), segs=12)
    b.box((0.130, 0.050, 0.0006), (-0.115, -0.105, 0.4475), "SilverTape", rot=(4, -4, 24), bevel=0.0)
    b.box((0.090, 0.050, 0.0006), (-0.085, -0.085, 0.4470), "SilverTape", rot=(4, -4, -38), bevel=0.0)
    save(m, "hood_chair")


@model
def salon_chair():
    """The one that was left: a chair that goes up and down with a pedal. It goes down by itself. Seat 0.47 up."""
    m = kit.Model("SalonChair")
    b = m.root
    b.lathe([(0, 0.040), (0.055, 0.040), (0.090, 0.034), (0.200, 0.022), (0.262, 0.016), (0.285, 0.008), (0.287, 0.0)], "Chrome", segs=56)
    b.lathe([(0.2865, 0.0005), (0.292, 0.0005), (0.292, 0.0060), (0.2850, 0.0085)], "RubberBlack", segs=56)
    b.cyl(0.040, 0.200, (0, 0, 0.036), "Chrome", segs=26, bevel=0.002)
    b.cyl(0.031, 0.120, (0, 0, 0.230), "BareZinc", segs=24)
    b.lathe([(0.033, 0), (0.044, 0.002), (0.044, 0.018), (0.033, 0.020)], "RubberBlack", loc=(0, 0, 0.224), segs=24)
    # The pedal is on the right, where her foot was. Rubber worn through to the steel.
    rod(b, [(0.030, 0.015, 0.090), (0.150, 0.110, 0.100), (0.255, 0.180, 0.120)], 0.0085, "Chrome", bend=0.03)
    rounded(b, (0.080, 0.044, 0.020), (0.275, 0.194, 0.124), "RubberBlack", rot=(0, 0, 36), r=0.008)
    b.box((0.034, 0.022, 0.0008), (0.279, 0.196, 0.1345), "BareZinc", rot=(0, 0, 36), bevel=0.0003)
    b.box((0.240, 0.260, 0.026), (0, 0.0, 0.358), "BlackPlastic", bevel=0.004)
    rounded(b, (0.500, 0.480, 0.110), (0, -0.010, 0.424), "VinylBlack", r=0.044, crown=0.012, sag=0.026)
    rounded(b, (0.480, 0.075, 0.330), (0, 0.245, 0.640), "VinylBlack", rot=(-9, 0, 0), r=0.034)
    for s in (-1, 1):
        x = s * 0.272
        rod(b, [(x, 0.215, 0.395), (x, 0.225, 0.645), (x, -0.170, 0.655), (x, -0.190, 0.395)], 0.0110, "Chrome", bend=0.05, segs=12)
        rounded(b, (0.052, 0.300, 0.026), (x, 0.005, 0.668), "VinylBlackWorn" if s > 0 else "VinylBlack", rot=(1.4, 0, 0), r=0.012)
        rod(b, [(x, 0.215, 0.397), (0.10 * s, 0.10, 0.372)], 0.0090, "Chrome")
        rod(b, [(x, -0.190, 0.397), (0.10 * s, -0.09, 0.372)], 0.0090, "Chrome")
        rod(b, [(0.145 * s, -0.150, 0.372), (0.150 * s, -0.330, 0.330), (0.150 * s, -0.405, 0.170)], 0.0090, "Chrome", bend=0.06)
    # The rest for the feet. It says nothing, but it did: the print is gone in the shape of two soles.
    b.box((0.350, 0.120, 0.012), (0, -0.425, 0.165), "Chrome", rot=(17, 0, 0), bevel=0.004)
    for i in range(7):
        b.box((0.300, 0.0060, 0.0030), (0, -0.473 + 0.0155 * i, 0.1585 + 0.0047 * i), "RubberBlack", rot=(17, 0, 0), bevel=0.001)
    save(m, "salon_chair")


@model
def salon_counter():
    """Where they paid. 1.15 x 0.50, 0.94 high. The laminate is paler where the till stood for 17 years."""
    m = kit.Model("SalonCounter")
    b = m.root
    w, d, h = 1.150, 0.480, 0.940
    b.box((w - 0.05, d - 0.05, 0.080), (0, 0.010, 0.040), "PlinthDark", bevel=0.002)
    b.box((w - 0.020, d - 0.030, h - 0.108), (0, 0.005, 0.080 + (h - 0.108) / 2), "CounterTop", bevel=0.003)
    # Three fronts. The one in the middle has been off, and went back a hair lower.
    for x, wide, low in ((-0.372, 0.374, 0.0), (0.003, 0.370, -0.0035), (0.376, 0.370, 0.0)):
        b.box((wide, 0.018, h - 0.120), (x, -d / 2 + 0.008, 0.084 + (h - 0.120) / 2 + low), "CounterSalmon", bevel=0.0018)
    b.box((w, d, 0.030), (0, 0, h - 0.015), "CounterTop", bevel=0.002)
    b.box((w + 0.006, 0.008, 0.032), (0, -d / 2 - 0.002, h - 0.015), "EdgeTeal", bevel=0.003)
    for s in (-1, 1):
        b.box((0.008, d + 0.002, 0.032), (s * (w / 2 + 0.001), 0, h - 0.015), "EdgeTeal", bevel=0.003)
    # The edge has come off at the corner where bags are put down.
    b.box((0.090, 0.0090, 0.0335), (-w / 2 + 0.052, -d / 2 - 0.0022, h - 0.015), "Chipboard", bevel=0.001)
    b.box((0.088, 0.0070, 0.030), (-w / 2 + 0.052, -d / 2 - 0.0085, h - 0.024), "EdgeTeal", rot=(-17, 3, 0), bevel=0.002)
    # The till: paler, with a brown line round it, four feet, the hole for the lead, and a rubber mat for coins.
    tx, ty, tw, td = 0.240, 0.018, 0.405, 0.390
    b.box((tw + 0.007, td + 0.007, 0.0004), (tx, ty, h + 0.0001), "CounterGrime", rot=(0, 0, 1.2), bevel=0.0)
    b.box((tw, td, 0.0005), (tx, ty, h + 0.0002), "CounterGhost", rot=(0, 0, 1.2), bevel=0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.lathe([(0.0085, 0), (0.0125, 0), (0.0125, 0.0002), (0.0085, 0.0002)], "CounterGrime", loc=(tx + sx * (tw / 2 - 0.035), ty + sy * (td / 2 - 0.035), h + 0.0005), segs=18)
    b.cyl(0.0190, 0.0006, (tx + 0.095, ty + 0.205, h + 0.0003), "PortCavity", segs=22)
    b.lathe([(0.0190, 0), (0.0245, 0), (0.0240, 0.0024), (0.0190, 0.0026)], "BlackPlastic", loc=(tx + 0.095, ty + 0.205, h), segs=22)
    m.marker("Till", (tx, ty, h + 0.001))
    rounded(b, (0.170, 0.145, 0.0090), (tx - 0.020, ty - 0.120 - 0.028, h + 0.0045), "RubberBlack", rot=(0, 0, -7), r=0.004)
    for i in range(7):
        b.box((0.150, 0.0022, 0.0022), (tx - 0.020 + 0.0025 * i - 0.007, ty - 0.148 + (i - 3) * 0.018, h + 0.0095), "PlinthDark", rot=(0, 0, -7), bevel=0.0006)
    # Marks of pens, rings of the same cup in the same place, and a mirror clip nobody missed.
    rng = random.Random(9)
    for i in range(5):
        x, y = -0.250 + rng.uniform(-0.03, 0.03), 0.050 + rng.uniform(-0.03, 0.03)
        b.lathe([(0.0345, 0), (0.0365, 0), (0.0365, 0.0001), (0.0345, 0.0001)], "CoffeeStain", loc=(x, y, h + 0.0001 + 0.00005 * i), segs=30)
    for i in range(9):
        b.box((rng.uniform(0.02, 0.07), 0.0008, 0.0002), (rng.uniform(-0.48, 0.0), rng.uniform(-0.20, 0.16), h + 0.0002), "PenBlue" if i % 3 else "ScuffGrey", rot=(0, 0, rng.uniform(-60, 60)), bevel=0.0)
    # The end that faces the door: bags, umbrellas and children. A sticker was here, and somebody lost patience with it.
    side = w / 2 - 0.0098
    b.xform = Matrix.Translation((side, 0.005, 0)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    scuffs(b, 52, 34, -0.20, 0.20, 0.10, 0.42, -0.0012, "ScuffGrey")
    b.box((0.090, 0.0003, 0.062), (0.060, -0.0004, 0.700), "CounterGrime", rot=(0, 3, 0), bevel=0.0)
    for x, z, sx, sz, turn in ((0.035, 0.712, 0.030, 0.026, 20), (0.088, 0.690, 0.022, 0.030, -14), (0.062, 0.680, 0.026, 0.012, 40)):
        b.box((sx, 0.0004, sz), (x, -0.0008, z), "PaperOld", rot=(0, turn, 0), bevel=0.0)
    for z, turn in ((0.770, 15), (0.150, 80)):
        screw(b, -0.195, -0.0004, z, turn, 0.004, "HookBrass")
        screw(b, 0.200, -0.0004, z - 0.003, turn + 50, 0.004, "HookBrass")
    b.box((0.440, 0.0004, 0.0120), (0, -0.0004, 0.0905), "CounterGrime", rot=(0, 0.2, 0), bevel=0.0)
    b.xform = HOME
    # A drawer with a lock on the side she stood, pushed in crooked.
    b.box((0.330, 0.018, 0.120), (0.374, -d / 2 - 0.0085, h - 0.105), "CounterSalmon", rot=(0, 0.5, 0.8), bevel=0.002)
    b.cyl(0.0095, 0.004, (0.374, -d / 2 - 0.0175, h - 0.080), "HandleAlu", rot=(90, 0, 0), segs=16, bevel=0.001)
    b.box((0.0016, 0.0006, 0.0080), (0.374, -d / 2 - 0.0218, h - 0.080), "PortCavity", rot=(0, 35, 0), bevel=0.0)
    b.box((0.100, 0.014, 0.010), (0.374, -d / 2 - 0.0240, h - 0.120), "HandleAlu", bevel=0.004)
    scuffs(b, 41, 26, -0.52, 0.52, 0.09, 0.30, -d / 2 - 0.0012, "ScuffGrey")
    save(m, "salon_counter")


@model
def price_board():
    """Black felt with grooves and white letters to press in. Some went to other words, and some to the floor."""
    m = kit.Model("PriceBoard")
    b = m.root
    w, h = 0.460, 0.620
    b.box((w, 0.010, h), (0, -0.006, 0), "FeltBoard", bevel=0.001)
    for i in range(46):
        b.box((w - 0.030, 0.0012, 0.0014), (0, -0.0114, -h / 2 + 0.024 + i * 0.0127), "PortCavity", bevel=0.0)
    for s in (-1, 1):
        upright(b, (0.016, 0.020, h + 0.012), (s * w / 2, -0.010, 0), "HandleAlu", bevel=0.002)
        b.box((w + 0.012, 0.0202, 0.016), (0, -0.010, s * h / 2), "HandleAlu", bevel=0.002)
    y = -0.0126
    rng = random.Random(1991)

    def row(z, left, right, size=0.0215):
        for text, x, align in ((left, -w / 2 + 0.030, 1), (right, w / 2 - 0.030, -1)):
            step = size * 0.74
            for i, letter in enumerate(text if align > 0 else text[::-1]):
                if letter in " _":
                    continue
                b.text(letter, size, (x + align * (i + 0.5) * step, y, z + rng.uniform(-0.0006, 0.0006)), "LetterWhite", rot=(0, rng.uniform(-2.2, 2.2), 0), bold=True)
    row(0.262, "PRISER", "", 0.032)
    for i, (left, right) in enumerate((("KLIPPNING DAM", "340"), ("KLIPPN_NG HERR", "260"), ("L_GG & F\u00d6N", "210"), ("PERMANENT", "7_0"), ("SLINGOR", "FR_GA"), ("LUGG", "60"))):
        row(0.196 - 0.050 * i, left, right)
    row(-0.150, "PENSION\u00c4RER", "", 0.0215)
    row(-0.186, "TISD_G F\u00d6RE 12", "", 0.0215)
    # Three have fallen, and lie in the bottom of the frame.
    for x, letter, turn in ((-0.150, "I", 78), (0.035, "A", 160), (0.122, "\u00c4", -65)):
        b.text(letter, 0.0215, (x, y - 0.002, -h / 2 + 0.019), "LetterWhite", rot=(0, turn, 0), bold=True)
    save(m, "price_board")


@model
def hook_board():
    """Four hooks for four customers. Each has its number, so that nobody went home in the wrong coat."""
    m = kit.Model("HookBoard")
    b = m.root
    b.box((0.920, 0.018, 0.120), (0, -0.009, 0), "ShopTeak", bevel=0.004)
    for x, turn in ((-0.425, 10), (0.420, 70)):
        screw(b, x, -0.0180, 0.002, turn, 0.0045, "HookBrass")
    xs = (-0.335, -0.112, 0.118, 0.330)
    for i, x in enumerate(xs):
        lean = (0, 0, 9, 0)[i]
        b.xform = Matrix.Translation((x, -0.018, -0.012)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
        b.box((0.030, 0.003, 0.074), (0, -0.0015, 0), "HookBrass", bevel=0.001)
        rod(b, [(0, -0.002, 0.016), (0, -0.040, 0.012), (0, -0.078, 0.040), (0, -0.082, 0.060)], 0.0048, "HookBrass", bend=0.024, segs=10)
        rod(b, [(0, -0.002, -0.020), (0, -0.026, -0.036), (0, -0.040, -0.018)], 0.0045, "HookBrass", bend=0.018, segs=10)
        for p in ((0, -0.082, 0.060), (0, -0.040, -0.018)):
            b.lathe([(0, 0.0075), (0.0053, 0.0053), (0.0075, 0), (0.0053, -0.0053), (0, -0.0075)], "HookBrass", loc=p, segs=12)
        m.marker("Hook_%d" % (i + 1), (0, -0.060, 0.028), xform=b.xform)
        b.xform = HOME
        if i < 3:
            b.cyl(0.0140, 0.0022, (x, -0.018, 0.0415), "EnamelWhite", rot=(90, 0, 0), segs=26, bevel=0.0008)
            b.text(str(i + 1), 0.0190, (x, -0.0205, 0.0415), "CoilBlue", rot=(0, (2, -3, 0)[i], 0), bold=True)
        else:
            # Number four fell off and was swept up. This is the replacement.
            b.box((0.030, 0.0004, 0.024), (x + 0.002, -0.0182, 0.0410), "PlasterPatch", rot=(0, -5, 0), bevel=0.0)
            m.marker("Label_4", (x + 0.002, -0.0188, 0.0410), rot=(0, -5, 0))
    save(m, "hook_board")


@model
def cape():
    """What customers had over their shoulders. It hung on hook 3 on the last day too. Origin at the hook."""
    m = kit.Model("Cape")
    b = m.root
    rows = []
    across, down = 40, 22
    for j in range(down + 1):
        v = j / down
        wide = 0.035 + 0.185 * min(1.0, v * 1.7) ** 0.7
        row = []
        for i in range(across + 1):
            u = i / across * 2 - 1
            fold = math.sin(u * 13.0 + 0.6 * math.sin(v * 3.0)) * 0.6 + 0.4 * math.sin(u * 22.0 + 1.3 + v)
            deep = 0.010 + 0.024 * min(1.0, v * 2.2)
            x = u * wide + 0.018 * v * v + 0.010 * math.sin(v * 5 + u)
            y = -0.030 - deep * fold - 0.020 * (1 - u * u)
            z = -0.86 * v - 0.030 * u * u * (1 - v) + 0.018 * math.sin(u * 5.0 + 0.7) * v
            row.append((x, min(y, 0.018), z))
        rows.append(row)
    surface(b, rows, "CapeCloth", both=True)
    surface(b, [[(p[0], p[1] - 0.0012, p[2]) for p in rows[k]] for k in (down - 1, down)], "CapeTrim", both=True)
    # The band for the neck, with its press stud open.
    b.tube([(-0.055, -0.030, -0.060), (-0.030, -0.036, -0.014), (0.0, -0.030, 0.008), (0.028, -0.036, -0.016), (0.062, -0.048, -0.082)], 0.0095, "CapeTrim", segs=8)
    b.cyl(0.0050, 0.003, (0.060, -0.056, -0.076), "HookBrass", rot=(90, 0, 0), segs=12)
    save(m, "cape")


@model
def place_shelf():
    """The only place that still has its shelf, with a jar of blue water nobody has poured out, and the combs in it."""
    m = kit.Model("PlaceShelf")
    b = m.root
    glass = m.part("ShelfPane", weighted=False)
    glass.box((0.520, 0.145, 0.008), (0, -0.086, 0.004), "ShelfGlass", bevel=0.0012)
    for x in (-0.200, 0.205):
        rod(b, [(x, 0, -0.020), (x, -0.012, -0.006), (x, -0.120, -0.004)], 0.0048, "Chrome", bend=0.01)
        b.cyl(0.0110, 0.004, (x, 0, -0.020), "Chrome", rot=(90, 0, 0), segs=16, bevel=0.001)
    jx, jy = 0.130, -0.080
    jar = m.part("Jar", weighted=False)
    jar.lathe([(0.0360, 0.0), (0.0385, 0.004), (0.0385, 0.100), (0.0350, 0.106)], "ShelfGlass", loc=(jx, jy, 0.008), segs=28)
    jar.lathe([(0.0, 0.074), (0.0365, 0.074), (0.0365, 0.004), (0.0, 0.004)], "CombBlue", loc=(jx, jy, 0.009), segs=28, side="out")
    for dx, turn, high, mat in ((-0.008, -9, 0.175, "CombBlack"), (0.010, 12, 0.185, "ShampooAmber")):
        b.box((0.0050, 0.0022, high), (jx + dx - 0.009, jy, 0.012 + high / 2), mat, rot=(0, turn, 0), bevel=0.001)
        for k in range(26):
            t = k / 25
            c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
            u, v = 0.0085, -high / 2 + 0.018 + t * (high * 0.80)
            b.box((0.0150, 0.0012, 0.0022), (jx + dx - 0.009 + c * u + s * v, jy, 0.012 + high / 2 - s * u + c * v), mat, rot=(0, turn, 0), bevel=0.0)
    # A round brush, lying, and pins.
    b.cyl(0.0085, 0.115, (-0.215, -0.078, 0.0305), "ShopTeak", rot=(0, 90, 8), segs=12, bevel=0.003)
    b.cyl(0.0135, 0.095, (-0.100, -0.062, 0.0305), "BareZinc", rot=(0, 90, 8), segs=16)
    for i in range(9):
        for k in range(12):
            a = 6.283 * (k + 0.5 * (i % 2)) / 12
            x = -0.096 + 0.0100 * i
            y, z = -0.0617 + 0.0014 * i + 0.0175 * math.cos(a), 0.0305 + 0.0175 * math.sin(a)
            b.box((0.0016, 0.0010, 0.0090), (x, y, z), "CombBlack", rot=(math.degrees(a) - 90, 0, 8), bevel=0.0)
    rng = random.Random(4)
    for _ in range(6):
        b.box((0.046, 0.0014, 0.0010), (rng.uniform(-0.03, 0.06), rng.uniform(-0.13, -0.04), 0.0086), "HairBrown", rot=(0, 0, rng.uniform(-70, 70)), bevel=0.0)
    save(m, "place_shelf")


@model
def back_shelf():
    """High on the back wall: what she did not carry away. 1.10 x 0.26."""
    m = kit.Model("BackShelf")
    b = m.root
    b.box((1.100, 0.260, 0.018), (0, -0.131, -0.009), "WhitePaintWood", rot=(0, 0.35, 0), bevel=0.002)
    for x in (-0.410, 0.395):
        b.box((0.022, 0.0030, 0.190), (x, -0.0015, -0.112), "BareZinc", bevel=0.0008)
        b.box((0.022, 0.210, 0.0030), (x, -0.105, -0.0200), "BareZinc", bevel=0.0008)
        b.box((0.004, 0.226, 0.006), (x, -0.090, -0.104), "BareZinc", rot=(-44, 0, 0), bevel=0.001)
    # Towels: folded in three while she cared, and one on top that was used on the last day.
    z = 0.0
    for i, (mat, h, turn, w) in enumerate((("TowelTeal", 0.036, 1, 0.300), ("TowelRose", 0.032, -2, 0.294), ("TowelRose", 0.034, 2.5, 0.302), ("TowelSand", 0.030, -4, 0.288))):
        rounded(b, (w, 0.215, h), (-0.365, -0.128, z + h / 2), mat, rot=(0, 0, turn), r=h * 0.47, crown=0.004)
        rounded(b, (w - 0.012, 0.010, h * 0.42), (-0.365, -0.238, z + h * 0.52), mat, rot=(0, 0, turn), r=h * 0.2)
        z += h - 0.002
    rounded(b, (0.250, 0.180, 0.042), (-0.345, -0.150, z + 0.014), "TowelRose", rot=(5, 7, 21), r=0.020, crown=0.018)
    # Shampoo in cans of five litres, one nearly empty, and a pump that has dripped.
    for x, y, w, d, h, turn, mat, cap in ((-0.080, -0.125, 0.150, 0.120, 0.265, 9, "ShampooGreen", "StickerWhite"), (0.090, -0.150, 0.145, 0.118, 0.255, -14, "ShampooAmber", "BlackPlastic")):
        b.xform = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        rounded(b, (w, d, h * 0.86), (0, 0, h * 0.43), mat, r=0.022, crown=0.012)
        b.cyl(0.019, 0.022, (w * 0.24, 0, h * 0.86 - 0.004), mat, segs=18)
        b.cyl(0.0225, 0.020, (w * 0.24, 0, h * 0.86 + 0.010), cap, segs=18, bevel=0.003)
        rod(b, [(-w * 0.34, 0, h * 0.84), (-w * 0.30, 0, h * 0.94), (0.0, 0, h * 0.94), (0.006, 0, h * 0.85)], 0.0085, mat, bend=0.02)
        b.box((w * 0.74, 0.0006, h * 0.38), (0, -d / 2 - 0.0002, h * 0.40), "PaperOld", bevel=0.0)
        b.text("SCHAMPO" if turn > 0 else "BALSAM", 0.0190, (0, -d / 2 - 0.0008, h * 0.50), "PrintDark", bold=True)
        b.text("5 liter" if turn > 0 else "5 liter   sk\u00f6ljs ur", 0.0085, (0, -d / 2 - 0.0008, h * 0.40), "PrintDark")
        b.box((w * 0.60, 0.0003, 0.0012), (0, -d / 2 - 0.0008, h * 0.33), "PrintDark", bevel=0.0)
        b.xform = HOME
    # Curlers in a biscuit tin with the lid under it.
    tx, ty = 0.360, -0.130
    b.cyl(0.112, 0.012, (tx, ty, 0.0), "CrateBlue", segs=40, bevel=0.003)
    b.lathe([(0, 0.013), (0.104, 0.013), (0.106, 0.015), (0.106, 0.092), (0.1035, 0.093)], "CrateBlue", loc=(tx, ty, 0), segs=40)
    b.lathe([(0.1030, 0.092), (0.1030, 0.020), (0, 0.020)], "BareZinc", loc=(tx, ty, 0), segs=40, side="in")
    b.lathe([(0.1064, 0.030), (0.1066, 0.031), (0.1066, 0.036), (0.1064, 0.037)], "HookBrass", loc=(tx, ty, 0), segs=40)
    b.paper(0.090, 0.034, (tx, ty - 0.1069, 0.062), "MaskingTape", rot=(0, 1.8, 0), bend=0.1069)
    m.marker("Label_Tin", (tx, ty, 0.062))
    rng = random.Random(12)
    for i in range(26):
        a, r = rng.uniform(0, 6.283), 0.074 * math.sqrt(rng.random())
        size = rng.choice((0.0095, 0.0120, 0.0145))
        mat = {0.0095: "CurlerPink", 0.0120: "CurlerGreen", 0.0145: "CurlerYellow"}[size]
        spin = kit._matrix((tx + r * math.cos(a), ty + r * math.sin(a), 0.058 + 0.050 * (i / 26.0)), (rng.uniform(60, 120), 0, rng.uniform(0, 180)))
        b.xform = spin
        b.lathe([(size * 0.8, -0.030), (size, -0.030), (size, 0.030), (size * 0.8, 0.030), (size * 0.8, -0.030)], mat, segs=12)
        for k in range(6):
            q = 6.283 * k / 6
            b.box((0.0016, 0.0016, 0.052), (size * 1.10 * math.cos(q), size * 1.10 * math.sin(q), 0), mat, bevel=0.0)
        b.xform = HOME
    save(m, "back_shelf")


@model
def broom():
    """In the corner by the basin, put there after the last floor. Origin at the foot, leaning back on the wall."""
    m = kit.Model("Broom")
    b = m.root
    top = Vector((0.050, 0.235, 1.350))
    low = Vector((0.0, 0.0, 0.085))
    rod(b, [tuple(low), tuple(top)], 0.0115, "PineOld", segs=12)
    b.xform = Matrix.Translation((0, 0, 0)) @ Matrix.Rotation(math.radians(9), 4, "Z") @ Matrix.Rotation(math.radians(-9), 4, "X")
    b.box((0.380, 0.050, 0.032), (0, 0, 0.082), "ShopTeak", bevel=0.010, segs=3)
    rng = random.Random(77)
    for i in range(44):
        for k in range(3):
            x = -0.180 + 0.360 * i / 43
            splay = (x / 0.18) * 13 + rng.uniform(-3, 3)
            b.box((0.0085, 0.0095, 0.066), (x * 1.045, (k - 1) * 0.014 + rng.uniform(-0.002, 0.002), 0.036), "BristleTan" if rng.random() < 0.7 else "HairBrown", rot=((k - 1) * -8, splay, 0), bevel=0.0)
    # The last haircut is still in it.
    for i in range(16):
        x = rng.uniform(-0.17, 0.17)
        pts = [(x + rng.uniform(-0.02, 0.02), rng.uniform(-0.035, 0.030), 0.006 + rng.uniform(0, 0.030)) for _ in range(4)]
        b.tube(pts, 0.0011, ("HairGrey", "HairBrown", "HairGrey")[i % 3], segs=4, step=0.02)
    b.xform = HOME
    # The pan, stood on its edge against the wall.
    b.xform = Matrix.Translation((-0.250, 0.120, 0.0)) @ Matrix.Rotation(math.radians(-14), 4, "Z") @ Matrix.Rotation(math.radians(-14), 4, "X")
    b.box((0.250, 0.0030, 0.220), (0, 0, 0.112), "CrateRed", bevel=0.001)
    for s in (-1, 1):
        b.box((0.0030, 0.050, 0.205), (s * 0.1240, -0.024, 0.104), "CrateRed", bevel=0.001)
    b.box((0.250, 0.060, 0.0030), (0, -0.029, 0.2205), "CrateRed", bevel=0.001)
    rounded(b, (0.030, 0.018, 0.130), (0, -0.030, 0.283), "CrateRed", r=0.008)
    b.xform = HOME
    save(m, "broom")


def globe(name, lit, cord, lean):
    """Opal glass on a cord. Origin at the ceiling. Object Globe is the glass."""
    m = kit.Model("GlobeLamp")
    b = m.root
    b.lathe([(0.0, -0.036), (0.012, -0.036), (0.046, -0.026), (0.052, -0.006), (0.052, 0.0)], "HookBrass", segs=32)
    b.cyl(0.0033, cord, (0, 0, -cord - 0.030), "CordWhite", segs=10)
    drop = -cord - 0.030
    b.xform = Matrix.Translation((0, 0, drop)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
    b.lathe([(0.0040, 0.006), (0.014, 0.0), (0.020, -0.030), (0.047, -0.040), (0.050, -0.052), (0.050, -0.066), (0.047, -0.068)], "HookBrass", segs=32)
    for k in range(3):
        a = 2.094 * k + 0.4
        b.cyl(0.0032, 0.014, (0.050 * math.cos(a), 0.050 * math.sin(a), -0.059), "HookBrass", rot=(0, 90, math.degrees(a)), segs=8, bevel=0.001)
    g = m.part("Globe", weighted=False)
    g.xform = b.xform
    r = 0.120
    neck = math.asin(0.044 / r)
    g.lathe([(r * math.sin(a), -0.172 + r * math.cos(a)) for a in [neck + (math.pi - neck) * i / 22 for i in range(22)]] + [(0.0, -0.172 - r)], "OpalLit" if lit else "OpalDead", segs=44)
    g.lathe([(0.0445, -0.060), (0.0438, -0.172 + r * math.cos(neck) + 0.001)], "OpalLit" if lit else "OpalDead", segs=36)
    if not lit:
        # What gathers in the bottom of a globe that nobody takes down. It shows through as a shadow.
        g.lathe([(r * 1.0008 * math.sin(a), -0.172 + r * 1.0008 * math.cos(a)) for a in [math.pi - 0.36 + 0.36 * i / 5 for i in range(5)]] + [(0.0, -0.172 - r * 1.0008)], "DustGrey", segs=17, scale=(1.0, 0.8, 1.0))
    m.marker("Light", (0, 0, -0.172), xform=b.xform)
    save(m, name)


@model
def globe_lamp():
    globe("globe_lamp", True, 0.300, 0.0)


@model
def globe_lamp_dead():
    globe("globe_lamp_dead", False, 0.262, 3.5)


# ------------------------------------------------------------------------ the firm
@model
def door_desk():
    """A door on two trestles. 2.04 x 0.80, 0.735 high. The hole after its handle is where the cables go.

    It lay in Gittan's attic. It is blue on this side, with the lock still in it.
    The trestles are parts of their own, TrestleA and TrestleB, because the player puts them up. The door is Leaf.
    """
    m = kit.Model("DoorDesk")
    b = m.part("Leaf")
    w, d, t, top = 2.040, 0.800, 0.040, 0.735
    b.box((w, d, t - 0.004), (0, 0, top - t / 2 - 0.002), "DoorBlueUnder", bevel=0.003)
    b.box((w - 0.002, d - 0.002, 0.004), (0, 0, top - 0.002), "DoorBlue", bevel=0.0015)
    # Paint gone from the edge that was pushed, and where elbows will be.
    rng = random.Random(1958)
    for i in range(22):
        x = rng.gauss(0.0, 0.42) if i < 14 else rng.uniform(-0.98, 0.98)
        x = max(-0.99, min(0.99, x))
        y = -d / 2 + rng.uniform(0.002, 0.010)
        r = rng.uniform(0.006, 0.026)
        b.poly([(x + r * 1.8 * rng.uniform(0.6, 1.2) * math.cos(a), y + 0.45 * r * rng.uniform(0.6, 1.2) * math.sin(a) if y + 0.45 * r * math.sin(a) > -d / 2 + 0.002 else -d / 2 + 0.002, top + 0.00015) for a in [6.283 * k / 9 for k in range(9)]], "DoorBlueUnder")
    # The handle's hole, its plate still screwed on, and the keyhole. The lock's front is in the edge.
    hx, hy = 0.030, d / 2 - 0.062
    b.box((0.205, 0.042, 0.0022), (hx + 0.028, hy, top + 0.0011), "HookBrass", bevel=0.0009)
    b.cyl(0.0125, 0.0006, (hx, hy, top + 0.0018), "PortCavity", segs=20)
    b.lathe([(0.0125, 0), (0.0165, 0), (0.0155, 0.0026), (0.0125, 0.0028)], "HookBrass", loc=(hx, hy, top + 0.0018), segs=20)
    b.cyl(0.0035, 0.0006, (hx + 0.072, hy, top + 0.0018), "PortCavity", segs=12)
    b.box((0.0100, 0.0030, 0.0006), (hx + 0.079, hy, top + 0.0021), "PortCavity", bevel=0.0)
    for dx in (-0.062, 0.118):
        b.cyl(0.0032, 0.0008, (hx + dx, hy, top + 0.0020), "ScrewZinc", segs=10)
    b.box((0.160, 0.0020, 0.022), (hx + 0.03, d / 2 + 0.0004, top - t / 2), "HookBrass", bevel=0.0006)
    m.marker("Hole", (hx, hy, top))
    # It goes all the way through: what comes up in it is what the desk runs on.
    b.cyl(0.0125, 0.0006, (hx, hy, top - t - 0.0004), "PortCavity", segs=20)
    m.marker("Bore_125_280", (hx, hy, top - t / 2 + 0.002), rot=(-90, 0, 0))
    # Three hinges' worth of cut-outs along the other edge, one with the hinge left.
    for i, x in enumerate((-0.780, 0.010, 0.800)):
        b.box((0.090, 0.0016, 0.026), (x, -d / 2 - 0.0002, top - t / 2 + 0.004), "Pine" if i else "BareZinc", bevel=0.0004)
        for dx in (-0.030, 0.0, 0.030):
            b.cyl(0.0030, 0.0008, (x + dx, -d / 2 - 0.0008, top - t / 2 + 0.004), "PortCavity" if i else "ScrewZinc", rot=(90, 0, 0), segs=8)
    # The toilet's heart was cut from a different door. This one had a sign: the glue is left.
    b.box((0.120, 0.060, 0.0003), (0.640, 0.030, top + 0.0001), "DoorBlueUnder", rot=(0, 0, 88), bevel=0.0)

    # The trestles. One is older, and one was made by eye.
    for x, turn, mat, spread, wide in ((-0.700, 2.5, "PineOld", 0.205, 0.700), (0.715, -3.5, "Pine", 0.190, 0.740)):
        b = m.part("TrestleA" if x < 0 else "TrestleB")
        b.xform = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        high = top - t
        b.box((0.070, wide, 0.045), (0, 0, high - 0.0225), mat, bevel=0.003)
        for sx in (-1, 1):
            for sy in (-1, 1):
                foot = Vector((sx * spread, sy * (wide / 2 - 0.030), 0.004))
                head = Vector((sx * 0.044, sy * (wide / 2 - 0.085), high - 0.012))
                way = head - foot
                yaw = way.to_track_quat("Z", "X").to_euler()
                b.box((0.022, 0.045, way.length), tuple((foot + head) / 2), mat, rot=tuple(math.degrees(a) for a in yaw), bevel=0.002)
                b.cyl(0.0040, 0.0015, (sx * 0.0555, sy * (wide / 2 - 0.080), high - 0.045), "ScrewZinc", rot=(0, sx * 90, 0), segs=8)
        for sx in (-1, 1):
            at_height = 0.215
            f = at_height / high
            b.box((0.016, wide - 0.020, 0.045), (sx * (spread + (0.044 - spread) * f) + sx * 0.018, 0, at_height), mat, rot=(0, sx * -13, 0), bevel=0.002)
        b.xform = HOME
    save(m, "door_desk")


@model
def office_calendar():
    """What Årsunda Båt & Motor (invented) gives its customers at Christmas: a boat somebody has pulled up for the evening.
    The month pad is the tyre workshop's, from the same printer. Origin at the nail. Marker: Page."""
    m = kit.Model("OfficeCalendar")
    b = m.root
    cw, ch, top = 0.300, 0.545, 0.012
    b.box((cw, 0.0015, ch), (0, -0.00125, top - ch / 2), "CalendarCard", bevel=0.0004)
    b.cyl(0.0032, 0.0002, (0, -0.0021, 0), "PortCavity", rot=(90, 0, 0), segs=12)
    b.cyl(0.0012, 0.013, (0, 0.001, 0.0008), "BareZinc", rot=(82, 0, 0), segs=6)
    b.cyl(0.0026, 0.0008, (0, -0.0119, 0.0026), "BareZinc", rot=(82, 0, 0), segs=8)
    # The picture, printed in five colours that do not quite meet. 0.276 x 0.158.
    x0, x1, z1, z0 = -0.138, 0.138, -0.012, -0.170
    layer = [-0.0021]

    def ink(points, mat):
        layer[0] -= 0.00006
        b.poly([(x0 + u * (x1 - x0), layer[0], z0 + v * (z1 - z0)) for u, v in points], mat)

    def skyline(seed, low, high, step):
        rng, u, out = random.Random(seed), 0.0, []
        while u < 1.0:
            wide = step * rng.uniform(0.7, 1.4)
            peak = rng.uniform(low, high)
            out.append((u, peak - 0.055, wide, peak))
            u += wide
        return out

    ink([(0, 0), (1, 0), (1, 1), (0, 1)], "LakeSky")
    ink([(0, 0.44), (1, 0.44), (1, 0.70), (0.55, 0.735), (0, 0.69)], "LakeGlow")
    ink([(0, 0.44), (1, 0.44), (1, 0.565), (0.80, 0.585), (0.62, 0.550), (0.38, 0.570), (0.16, 0.600), (0, 0.580)], "LakeFar")
    # The spruces on the point, one by one.
    for u, foot, wide, peak in skyline(1977, 0.60, 0.76, 0.034):
        if u < 0.36:
            fall = 1.0 - u * 1.1
            ink([(u, 0.44), (u + wide, 0.44), (u + wide * 0.62, 0.44 + (peak - 0.44) * fall * 0.5), (u + wide * 0.5, 0.44 + (peak - 0.44) * fall * 1.25), (u + wide * 0.38, 0.44 + (peak - 0.44) * fall * 0.5)], "LakeSpruce")
    ink([(0, 0.415), (0.42, 0.440), (0.42, 0.455), (0, 0.47)], "LakeSpruce")
    ink([(0, 0), (1, 0), (1, 0.44), (0, 0.44)], "LakeWater")
    for u, v, wide in ((0.52, 0.395, 0.34), (0.60, 0.350, 0.22), (0.47, 0.310, 0.30), (0.66, 0.268, 0.25), (0.05, 0.360, 0.13)):
        ink([(u, v), (u + wide, v + 0.004), (u + wide * 0.96, v + 0.014), (u + 0.02, v + 0.011)], "LakeGlow")
    ink([(0, 0), (1, 0), (1, 0.095), (0.74, 0.150), (0.42, 0.120), (0.16, 0.190), (0, 0.170)], "LakeShore")
    # The boat, half up on the shore, with the motor tipped up at the stern and a rope to nothing.
    ink([(0.300, 0.215), (0.370, 0.110), (0.730, 0.128), (0.845, 0.330), (0.780, 0.290), (0.560, 0.240), (0.400, 0.235)], "LakeBoat")
    ink([(0.300, 0.215), (0.400, 0.235), (0.560, 0.240), (0.780, 0.290), (0.845, 0.330), (0.838, 0.352), (0.770, 0.312), (0.555, 0.263), (0.395, 0.258), (0.296, 0.238)], "LakeGlow")
    ink([(0.330, 0.172), (0.350, 0.142), (0.752, 0.160), (0.775, 0.200)], "PrintRed")
    ink([(0.470, 0.262), (0.490, 0.262), (0.520, 0.246), (0.500, 0.244)], "LakeSpruce")
    ink([(0.285, 0.240), (0.318, 0.246), (0.312, 0.345), (0.262, 0.360), (0.244, 0.318), (0.282, 0.300)], "LakeSpruce")
    ink([(0.262, 0.360), (0.312, 0.345), (0.309, 0.325), (0.254, 0.341)], "PrintRed")
    ink([(0.244, 0.318), (0.262, 0.311), (0.222, 0.190), (0.206, 0.196)], "LakeSpruce")
    ink([(0.835, 0.322), (0.905, 0.180), (0.990, 0.140), (0.990, 0.146), (0.909, 0.188), (0.841, 0.330)], "LakeBoat")
    y = -0.0021
    b.text("ÅRSUNDA BÅT & MOTOR", 0.0148, (-0.138, y, -0.1870), "LakeSpruce", align="LEFT", bold=True)
    b.text("Motorer  Vinterförvaring  Begagnat     070-174 06 19", 0.0058, (-0.138, y, -0.2010), "PrintDark", align="LEFT")
    # The pad, as on every calendar from that printer.
    pw, ph, pt = 0.264, 0.302, 0.0032
    pad = kit._matrix((0, -0.0022, top - 0.225), (-1.2, 0, 0))
    b.xform = pad
    b.box((pw, pt, ph), (0, -pt / 2, -ph / 2), "PaperEdge", bevel=0.0)
    b.box((pw + 0.002, pt + 0.0012, 0.011), (0, -pt / 2, -0.0045), "BareZinc", bevel=0.0006)
    f = -pt - 0.00005
    b.box((pw, 0.00005, ph - 0.010), (0, f, -ph / 2 - 0.005), "Paper", bevel=0.0)
    f -= 0.0002
    for i, day in enumerate(("Må", "Ti", "On", "To", "Fr", "Lö", "Sö")):
        b.text(day, 0.0066, (-0.078 + i * 0.0318, f, -0.0570), "PrintRed" if i == 6 else "PrintDark")
    b.text("v.", 0.0052, (-0.116, f, -0.0570), "PrintDark")
    b.box((pw - 0.016, 0.00005, 0.0008), (0, f, -0.0645), "PrintDark", bevel=0.0)
    # Where the tyre workshop writes about tyres: what this one wants to say.
    b.text("Upptagning från", 0.0052, (-0.120, f, -0.2560), "PrintDark", align="LEFT")
    b.text("1 oktober. Boka tid.", 0.0052, (-0.120, f, -0.2640), "PrintDark", align="LEFT")
    m.marker("Page", (0, f, 0), xform=pad)
    b.xform = HOME
    save(m, "office_calendar")


@model
def firm_coils():
    """Two cables, wound round a hand and hung up: on hook 2. And the key, the only one, on hook 1. Origin at the hook board."""
    m = kit.Model("FirmCoils")
    b = m.root
    rng = random.Random(8)
    for x0, mat, r, turns, y0 in ((-0.112, "CoilBlue", 0.082, 7, -0.075), (-0.104, "CoilGrey", 0.096, 5, -0.050)):
        pts = []
        for i in range(turns * 14 + 1):
            a = 6.283 * i / 14
            rr = r * (1 + 0.05 * math.sin(a * 0.37 + x0 * 40)) + rng.uniform(-0.0015, 0.0015)
            pts.append((x0 + rr * 0.80 * math.sin(a), y0 + 0.012 * math.sin(i * 0.61), 0.012 - rr * 1.12 + rr * 1.12 * math.cos(a)))
        b.tube(pts, 0.0028, mat, segs=6, step=0.05)
        b.lathe([(0.013, -0.006), (0.0155, -0.006), (0.0155, 0.006), (0.013, 0.006), (0.013, -0.006)], "SilverTape", loc=(x0 - r * 0.78, y0, -r * 1.05), rot=(4, 0, 0), segs=14)
    x = -0.335
    b.lathe([(0.0125, -0.0009), (0.0145, -0.0009), (0.0145, 0.0009), (0.0125, 0.0009), (0.0125, -0.0009)], "BareZinc", loc=(x, -0.058, -0.0040), rot=(90, 30, 0), segs=22)
    b.box((0.0100, 0.0022, 0.040), (x + 0.004, -0.056, -0.0370), "HookBrass", rot=(0, 6, 0), bevel=0.0006)
    b.cyl(0.0125, 0.0024, (x + 0.002, -0.0548, -0.0200), "HookBrass", rot=(90, 0, 0), segs=18)
    # Gittan has tied a tag to it in yellow yarn, that looks orange.
    b.tube([(x - 0.006, -0.058, -0.017), (x - 0.013, -0.060, -0.034), (x - 0.016, -0.058, -0.050)], 0.0011, "KopparboOrange", segs=5)
    b.box((0.026, 0.0008, 0.044), (x - 0.018, -0.0575, -0.0720), "PaperOld", rot=(0, 9, 0), bevel=0.0002)
    m.marker("Label_Key", (x - 0.018, -0.0584, -0.0720), rot=(0, 9, 0))
    save(m, "firm_coils")


@model
def pc_patched():
    """What was left of four others: the case and rear of make_pc_tower.py's older tower, with other people's drives in it."""
    source = open(os.path.join(HERE, "make_pc_tower.py"), encoding="utf-8").read()
    source = source[:source.index('\nbuild("a"')]
    space = {"__file__": os.path.join(HERE, "make_pc_tower.py"), "__name__": "pc_tower"}
    exec(compile(source, "make_pc_tower.py", "exec"), space)
    plain_export = kit.Model.export

    def with_drives(m, _path):
        kit.Model.export = plain_export
        m.name = m.root.name = "PcPatched"
        b = m.root
        b.xform = HOME
        fy, foot, top = space["FY"], space["FOOT"], space["TOP"]
        z = top - 0.035 - 0.0445
        # A black drive in a beige case, and under it a hole with a card over it.
        b.box((0.1480, 0.0060, 0.0410), (0, fy - 0.0024, z), "ScreenBezel", bevel=0.0010)
        b.box((0.1300, 0.0004, 0.0120), (0, fy - 0.0056, z + 0.0060), "BlackPlastic", bevel=0.0)
        b.box((0.0150, 0.0012, 0.0045), (0.050, fy - 0.0058, z - 0.0125), "SilverPlastic", bevel=0.0004)
        b.text("DVD", 0.0042, (-0.050, fy - 0.0056, z - 0.0125), "PrintLight", bold=True)
        z -= 0.0445
        b.box((0.1500, 0.0008, 0.0440), (0.001, fy - 0.0040, z), "Cardboard", rot=(0, 0.9, 0), bevel=0.0)
        for x, turn in ((-0.066, 84), (0.068, 97)):
            b.box((0.0520, 0.0003, 0.0180), (x, fy - 0.0046, z), "SilverTape", rot=(0, turn, 0), bevel=0.0)
        # One side is from a white case. It is held by two screws of three.
        side = space["W"] / 2
        b.box((0.0030, 0.360, top - foot - 0.024), (-side - 0.0014, 0.0, (top + foot) / 2), "CorvaneWhite", bevel=0.0008)
        b.box((0.0840, 0.0003, 0.0240), (0.004, fy - 0.0004, foot + 0.300 if foot + 0.300 < z - 0.03 else z - 0.040), "MaskingTape", rot=(0, -1.8, 0), bevel=0.0)
        m.marker("Label_Tape", (0.004, fy - 0.0010, foot + 0.300 if foot + 0.300 < z - 0.03 else z - 0.040), rot=(0, -1.8, 0))
        m.export(os.path.join(os.path.dirname(os.path.abspath(_path)), "pc_patched.glb"))

    kit.Model.export = with_drives
    space["build"]("b", "pc_patched.glb")


for made, function in MAKERS.items():
    if not ONLY or made in ONLY:
        print("MAKING", made, flush=True)
        function()
print("OFFICE_MODELS_OK")
