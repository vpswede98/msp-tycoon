"""Sippbacken: the network of today, and the office of four square metres.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_office.py

Only some of them:  set ONLY=sipp_office_desk  before the command.

The front faces -Y. sipp_trunks and sipp_dead_cable are written in room coordinates, through at(x, y, z).

Markers: sipp_panel8 (Port_01..08, Label_Strip), sipp_outlet_1..8 (Port_09..16: the same device as the panel), sipp_printer (Port_01, Cable_Power),
sipp_office_shelf (Back_1..6: the spines), sipp_office_things (Tray_1, Tray_2), sipp_schedule (Text), sipp_dead_cable (End_Office, End_Lift).
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, at, cloth, fillet, oval_face, paper_on, rounded, save, scuffs, upright  # noqa: E402
import kit  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "PrinterGrey": ("#B4B3AA", 0.0, 0.5, 0.0, 1.0),
    "PrinterDark": ("#4B4E50", 0.0, 0.5, 0.0, 1.0),
    "PrinterLcd": ("#8FA07C", 0.0, 0.25, 0.3, 1.0),
    "BinderBlue": ("#33475F", 0.0, 0.5, 0.0, 1.0),
    "BinderRed": ("#7F2F29", 0.0, 0.5, 0.0, 1.0),
    "BinderGreen": ("#3F5B48", 0.0, 0.5, 0.0, 1.0),
    "BinderGrey": ("#77797A", 0.0, 0.5, 0.0, 1.0),
    "BinderBlack": ("#232426", 0.0, 0.5, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


def drop_lights(m):
    """A socket in a wall or in a printer of this kind has no lamps."""
    m.parts = [p for p in m.parts if not p.name.startswith(("Led_", "Act_"))]


# ------------------------------------------------------------------------ the network of today
@model
def sipp_panel8():
    """The eight sockets' other ends, on the office's wall under the desk. Origin on the wall, in the middle. From 1996, when the office was built."""
    m = kit.Model("SippPanel8")
    b = m.root
    w, h, front, plate = 0.254, 0.0445, -0.082, 0.0125
    xs = [-0.0830 + i * 0.0190 for i in range(8)]
    z = -0.002
    for side in (-1, 1):
        x = side * (w / 2 - 0.0275)
        b.box((0.0015, -front - plate, h - 0.004), (x, (front + plate) / 2, 0), "BareZinc", bevel=0.0004)
        b.box((0.0200, 0.0015, h - 0.004), (x + side * 0.0100, -0.0008, 0), "BareZinc", bevel=0.0004)
        for dz in (0.0110, -0.0110):
            b.cyl(0.0040, 0.0018, (x + side * 0.0110, -0.0014, dz), "ScrewZinc", rot=(90, 0, 0), segs=10, bevel=0.0006)
    lo, hi = xs[0] - 0.0095, xs[7] + 0.0095
    for a, c in ((-w / 2, lo), (hi, w / 2)):
        b.box((c - a, plate, h), ((a + c) / 2, front + plate / 2, 0), "PanelBlack", bevel=0.0)
    kit.socket_frame(b, xs, [z], front, "PanelBlack", lo, hi, -h / 2, h / 2, plate)
    gather = ((-0.0072, 0.0), (-0.0045, -0.0056), (-0.0045, 0.0056), (0.0, 0.0), (0.0016, -0.0070), (0.0016, 0.0070), (0.0065, -0.0031), (0.0065, 0.0031))    # one in the middle and seven round it, in the order they come
    for i in range(8):
        kit.rj45_socket(m, b, i + 1, xs[i], z, front, tab_up=False)
        b.box((0.0165, 0.018, 0.0200), (xs[i], front + plate + 0.009, z), "StickerWhite", bevel=0.001)
        b.text(str(i + 1), 0.0064, (xs[i], front - 0.0003, h / 2 - 0.0062), "PrintLight", bold=True)
        gx, gy = gather[i]
        y0 = front + plate + 0.034
        b.tube([(xs[i], y0 - 0.006, z + 0.004), (xs[i], y0 + 0.006, z + 0.006), (xs[i] * 0.72 - 0.010, y0 + 0.014, z + 0.030 + 0.003 * i),
                (-0.045 + gx + xs[i] * 0.08, -0.022 + gy * 0.8, 0.088), (-0.045 + gx, -0.0135 + gy, 0.135), (-0.045 + gx * 0.9, -0.0130 + gy * 0.9, 0.205)],
               0.0026, "CableOldGrey", segs=6, step=0.014, lead="PanelCable%d" % (i + 1), ends=("the panel", "the trunking"))
    b.box((0.020, 0.0010, 0.0026), (-0.0247, -0.0276, 0.128), "StickerWhite", rot=(0, 0, -34), bevel=0.0)
    b.lathe([(0.0125, -0.0013), (0.0136, -0.0013), (0.0136, 0.0013), (0.0125, 0.0013), (0.0125, -0.0013)], "StickerWhite", loc=(-0.0450, -0.0142, 0.128), rot=(6, -4, 0), segs=12)
    # The trunking they go up in. It goes on to the ceiling in sipp_trunks.
    b.box((0.042, 0.026, 0.030), (-0.045, -0.013, 0.205), "TrunkWhite", bevel=0.001)
    drop_lights(m)
    b.box((0.146, 0.0003, 0.0088), ((xs[0] + xs[7]) / 2, front - 0.0002, -h / 2 + 0.0052), "PaperEdge", rot=(0, -0.4, 0), bevel=0.0)
    m.marker("Label_Strip", ((xs[0] + xs[7]) / 2, front - 0.0006, -h / 2 + 0.0052), rot=(0, -0.4, 0))
    save(m, "sipp_panel8")


def outlet(number, tilt, up, seed):
    """One of the eight, on its wall. up: how long the trunking over it is that belongs to this model."""
    m = kit.Model("SippOutlet%d" % number)
    b = m.root
    b.xform = kit._matrix((0, 0, 0), (0, tilt, 0))
    s, deep = 0.082, 0.034
    front, z, w = -deep, -0.0120, s - 0.002
    b.box((s, 0.012, s), (0, -0.006, 0), "SocketIvory", bevel=0.002)
    lo, hi = -0.0145, 0.0145
    for a, c in ((-w / 2, lo), (hi, w / 2)):
        b.box((c - a, deep - 0.013, w), ((a + c) / 2, front + (deep - 0.013) / 2, 0), "SocketIvory", bevel=0.0)
    kit.socket_frame(b, [0.0], [z], front, "SocketIvory", lo, hi, -w / 2, w / 2, deep - 0.013)
    for side in (-1, 1):
        b.box((0.003, 0.0016, w), (side * (w / 2 - 0.0016), front - 0.0001, 0), "SocketIvory", bevel=0.0007)
        b.box((w, 0.0016, 0.003), (0, front - 0.0001, side * (w / 2 - 0.0016)), "SocketIvory", bevel=0.0007)
    kit.rj45_socket(m, b, number + 8, 0.0, z, front, tab_up=False)
    drop_lights(m)
    rng = random.Random(seed)
    lean = rng.uniform(-3, 3)
    b.box((0.034, 0.0005, 0.0150), (0.001, front - 0.0006, 0.0215), "LabelTape", rot=(0, lean, 0), bevel=0.0002)
    b.text(str(number), 0.0130, (0.001, front - 0.0010, 0.0216), "StickerWhite", rot=(0, lean, 0), bold=True)
    for side in (-1, 1):
        b.cyl(0.0030, 0.0008, (side * 0.0310, front + 0.0001, -0.0300 * side), "ScrewZinc", rot=(90, 0, 0), segs=10)
        b.box((0.0046, 0.0003, 0.0008), (side * 0.0310, front - 0.0009, -0.0300 * side), "PortCavity", rot=(0, rng.uniform(0, 180), 0), bevel=0.0)
    b.xform = HOME
    if up:
        b.box((0.0165, 0.0105, up), (0.004, -0.0053, s / 2 + up / 2 - 0.002), "TrunkWhite", bevel=0.0012)
        b.box((0.0190, 0.0012, up), (0.0052, -0.0006, s / 2 + up / 2 - 0.002), "TrunkWhite", bevel=0.0005)
    save(m, "sipp_outlet_%d" % number)


# Number, tilt, the length of its own trunking. The scene says where: 1 and 2 office, 3 to 5 day room, 6 kitchen, 7 hall, 8 the corridor's end.
for _n, _tilt, _up in ((1, 0.8, 0.0), (2, -1.6, 0.0), (3, 0.4, 2.07), (4, 2.6, 2.07), (5, -0.7, 2.07), (6, 1.2, 1.30), (7, -2.2, 2.00), (8, 0.6, 1.95)):
    MAKERS["sipp_outlet_%d" % _n] = (lambda n=_n, t=_tilt, u=_up: outlet(n, t, u, 40 + n))


@model
def sipp_trunks():
    """White plastic trunking from 1996, up under the ceiling and along it. Whoever did it was good at it, until the last evening."""
    m = kit.Model("SippTrunks")
    b = m.root

    def along_z(x, look, y, z0, z1, wide=0.017, deep=0.0105):
        b.box((deep, abs(z1 - z0), wide), at(x + look * deep / 2, y, (z0 + z1) / 2), "TrunkWhite", bevel=0.0012)

    def along_x(z, look, y, x0, x1, wide=0.017, deep=0.0105):
        b.box((abs(x1 - x0), deep, wide), at((x0 + x1) / 2, y, z + look * deep / 2), "TrunkWhite", bevel=0.0012)

    def up_x(x, z, look, y0, y1, wide=0.017, deep=0.0105):
        b.box((wide, deep, y1 - y0), at(x, (y0 + y1) / 2, z + look * deep / 2), "TrunkWhite", bevel=0.0012)
    # Office: from the panel up the concrete to the ceiling, along it to the west wall and out through that.
    up_x(1.315, 0.05, 1, 0.560, 2.455, 0.042, 0.026)
    along_x(0.05, 1, 2.442, 1.20, 1.336, 0.030, 0.026)
    # Its two sockets, over the desk.
    along_x(0.05, 1, 1.030, 1.336, 2.780)
    # Neck: along the beam to the other side, and then the kitchen's wall to the door of the day room.
    along_x(0.05, 1, 2.442, -1.10, 1.10, 0.030, 0.026)
    along_z(-1.10, 1, 2.442, 0.05, 5.775, 0.030, 0.026)
    # Day room: in through the wall over the radio, then round both ways.
    along_z(-1.20, -1, 2.455, 3.10, 6.40, 0.022, 0.016)
    along_x(3.10, 1, 2.455, -4.962, -1.20, 0.022, 0.016)
    along_x(6.40, -1, 2.455, -3.00, -1.20, 0.022, 0.016)
    along_z(-3.00, -1, 2.455, 6.38, 8.10, 0.022, 0.016)
    along_x(8.10, -1, 2.455, -7.20, -3.00, 0.022, 0.016)
    along_z(-7.20, 1, 2.455, 5.648, 8.10, 0.022, 0.016)
    # The corridor's: along the ceiling's corner on the left, fourteen metres, in pieces of two, and one that was cut short.
    joints = [-0.25, -2.24, -4.22, -6.23, -8.22, -10.21, -12.20, -13.05, -13.995]
    for i, (a, c) in enumerate(zip(joints[:-1], joints[1:])):
        along_z(-1.10, 1, 2.386 - (0.004 if i == 6 else 0.0), a - 0.0006, c + 0.0006)
    # Kitchen
    along_x(0.10, 1, 2.470, -1.62, -1.20)
    save(m, "sipp_trunks")


@model
def sipp_dead_cable():
    """The telephone cable that goes nowhere. It comes out of a pipe cast into the concrete between the office and the lift room, and is cut on both sides."""
    m = kit.Model("SippDeadCable")
    b = m.root
    x, y = 1.62, 2.13
    for z, turn in ((0.05, (90, 0, 0)), (-0.25, (-90, 0, 0))):
        # The pipe's rim, a ring of filler round it that somebody meant to paint, and the dark in it.
        b.lathe([(0.0125, 0.0), (0.0125, 0.0045), (0.0155, 0.0045), (0.0165, 0.0)], "BareZinc", loc=at(x, y, z), rot=turn, segs=20, side="up")
        b.lathe([(0.0165, 0.0008), (0.029, 0.0012), (0.036, 0.0002)], "Putty", loc=at(x, y, z), rot=turn, segs=14, side="up", scale=(1.15, 0.92, 1))
        b.cyl(0.0124, 0.0006, at(x, y, z), "PortCavity", rot=turn, segs=20)
    # Office: it hangs down over the shelf's end, its colours fanned out. Lift room: a coil on a nail, painted with the wall.
    points = [at(x + 0.003, y - 0.004, 0.049), at(x + 0.004, y - 0.004, 0.066), at(x + 0.010, y - 0.022, 0.086), at(x + 0.016, y - 0.090, 0.078), at(x + 0.010, y - 0.150, 0.066), at(x + 0.022, y - 0.215, 0.080)]
    b.tube(points, 0.0033, "CableOldGrey", segs=8, step=0.012)
    end = Vector(points[-1])
    b.cyl(0.0052, 0.024, tuple(end + Vector((-0.001, 0, -0.018))), "PrintDark", segs=10, bevel=0.001, rot=(-8, 6, 0))
    for i, mat in enumerate(("CordWhite", "SippPenRed", "ConnBlue", "WarnYellow")):
        b.tube([tuple(end + Vector((0.002 * (i - 1.5), 0, -0.014))), tuple(end + Vector((0.004 * (i - 1.5), -0.002 * i, -0.028))),
                tuple(end + Vector((0.007 * (i - 1.5), 0.003 * (i % 2), -0.036 - 0.003 * (i % 3))))], 0.0007, mat, segs=5, step=0.006)
    coil = [at(x, y - 0.004, -0.249), at(x + 0.002, y - 0.006, -0.268), at(x + 0.030, y - 0.040, -0.262)]
    for i in range(30):
        a = 2 * math.pi * i / 12 + 0.9
        coil.append(at(x + 0.055 + 0.050 * math.cos(a), y - 0.115 + 0.056 * math.sin(a), -0.2560 - 0.0030 * (i / 12) - 0.002 * (i % 3)))
    b.tube(coil, 0.0033, "SippTrim", segs=7, step=0.016)
    b.cyl(0.0022, 0.022, at(x + 0.055, y - 0.066, -0.2495), "BareZinc", rot=(-80, 0, 0), segs=8)
    m.marker("End_Office", at(x + 0.022, y - 0.240, 0.082))
    m.marker("End_Lift", at(x + 0.055, y - 0.115, -0.262))
    save(m, "sipp_dead_cable")


# ------------------------------------------------------------------------ the office
@model
def sipp_office_desk():
    """1.60 m of worktop on a chest of drawers and two legs. The chest is on the right."""
    m = kit.Model("SippOfficeDesk")
    b = m.root
    w, d, top, t = 1.60, 0.70, 0.73, 0.028
    b.box((w, d, t), (0, 0, top - t / 2), "SippBeech", bevel=0.003, segs=2)
    # Where the arms have lain, and a ring from a pot that somebody was sure was cold.
    rounded(b, (0.62, 0.035, 0.012), (0.10, -d / 2 + 0.012, top - 0.0052), "SippBeechWorn", r=0.006)
    b.lathe([(0.052, 0.0002), (0.057, 0.0004), (0.060, 0.0002)], "SippBeechWorn", loc=(-0.10, 0.02, top), segs=30, side="up")
    # The chest: three drawers, of which the middle one has another front since 2003.
    cx, cw, ch, cd = w / 2 - 0.235, 0.42, 0.62, 0.62
    b.box((cw, cd, ch), (cx, 0.02, 0.045 + ch / 2), "SippBeechPale", bevel=0.002)
    b.box((cw - 0.03, cd - 0.05, 0.046), (cx, 0.03, 0.023), "PlinthDark", bevel=0.001)
    z = 0.052
    for dh, mat in ((0.290, "SippBeech"), (0.160, "BeechPale"), (0.142, "SippBeech")):
        b.box((cw - 0.006, 0.018, dh - 0.004), (cx, -cd / 2 + 0.012, z + dh / 2), mat, bevel=0.002)
        y = -cd / 2
        b.tube(fillet([(cx - 0.055, y + 0.004, z + dh - 0.045), (cx - 0.055, y - 0.022, z + dh - 0.045), (cx + 0.055, y - 0.022, z + dh - 0.045), (cx + 0.055, y + 0.004, z + dh - 0.045)], 0.012),
               0.0040, "SippSteel", segs=8, smooth=False)
        z += dh
    b.cyl(0.0075, 0.004, (cx + 0.16, -cd / 2 + 0.003, 0.60), "Chrome", rot=(90, 0, 0), segs=14)
    # Legs, a rail along the back, and the hole for the leads.
    for y in (-d / 2 + 0.05, d / 2 - 0.05):
        upright(b, (0.045, 0.045, top - t), (-w / 2 + 0.0225, y, (top - t) / 2), "SippBeechPale", bevel=0.003)
    b.box((w - 0.52, 0.018, 0.10), (-0.21, d / 2 - 0.105, top - t - 0.052), "SippBeechPale", bevel=0.002)
    b.lathe([(0.024, 0.0), (0.030, 0.0), (0.030, 0.003), (0.024, 0.003), (0.024, -0.029)], "PrintDark", loc=(-0.42, d / 2 - 0.055, top), segs=20, side="up")
    scuffs(b, 8, 9, cx - 0.18, cx + 0.18, 0.06, 0.20, -cd / 2 + 0.0025)
    save(m, "sipp_office_desk")


@model
def sipp_office_things():
    """On the desk, between two people who never meet: DAG and NATT, the diary, hand cream. Origin on the desk's top, in its middle."""
    m = kit.Model("SippOfficeThings")
    b = m.root
    # Two letter trays of wire, one on the other. The night's is fuller.
    for i, z in enumerate((0.0, 0.092)):
        x, y = -0.640, 0.130
        for sx in (-0.118, 0.118):
            for sy in (-0.155, 0.155):
                b.cyl(0.0030, 0.090, (x + sx, y + sy, z), "SippSteel", segs=6)
        for yy in (-0.155, 0.155):
            b.box((0.238, 0.004, 0.004), (x, y + yy, z + 0.030), "SippSteel", bevel=0.0)
            b.box((0.238, 0.004, 0.004), (x, y + yy, z + 0.008), "SippSteel", bevel=0.0)
        for xx in (-0.118, 0.118):
            b.box((0.004, 0.310, 0.004), (x + xx, y, z + 0.030), "SippSteel", bevel=0.0)
        b.box((0.230, 0.304, 0.002), (x, y, z + 0.007), "SippSteel", bevel=0.0)
        rng = random.Random(4 + i)
        for k in range(4 + 5 * i):
            b.box((0.208, 0.292, 0.0014), (x + rng.uniform(-0.006, 0.006), y + rng.uniform(-0.006, 0.004), z + 0.0092 + k * 0.0016),
                  "CarbonYellow" if k % 4 == 1 else "CopyPaper", rot=(0, 0, rng.uniform(-3, 3)), bevel=0.0)
        b.box((0.090, 0.0006, 0.022), (x, y - 0.158, z + 0.021), "StickerWhite", rot=(0, -1.0 + 3 * i, 0), bevel=0.0)
        m.marker("Tray_%d" % (i + 1), (x, y - 0.1586, z + 0.021), rot=(0, -1.0 + 3 * i, 0))
    # The diary of 2009, still thin on the left side. A pencil lies in it.
    b.xform = Matrix.Translation((-0.330, -0.120, 0)) @ Matrix.Rotation(math.radians(9), 4, "Z")
    b.box((0.300, 0.212, 0.004), (0, 0, 0.002), "BinderRed", bevel=0.001)
    for side, thick in ((-1, 0.004), (1, 0.013)):
        b.box((0.145, 0.204, thick), (side * 0.0735, 0, 0.004 + thick / 2), "Paper", bevel=0.0012)
        for k in range(7):
            b.box((0.128, 0.0004, 0.0002), (side * 0.0735, 0.078 - k * 0.024, 0.0042 + thick), "PaperShade", bevel=0.0)
    b.cyl(0.0034, 0.150, (-0.060, -0.055, 0.0205), "PencilRed", rot=(0, 90, 24), segs=6)
    b.xform = HOME
    # A mug of pens, one of them from the chemist's. Hand cream. A pair of glasses nobody has asked for since autumn.
    b.lathe([(0, 0), (0.036, 0), (0.038, 0.004), (0.038, 0.088), (0.034, 0.090), (0.033, 0.010), (0, 0.008)], "MugStone", loc=(0.690, 0.170, 0), segs=20)
    for i, mat in enumerate(("PenWhite", "PenBlue", "SippPenRed", "BlackPlastic", "PenWhite")):
        a = 1.3 * i
        b.cyl(0.0042, 0.140, (0.690 + 0.016 * math.cos(a), 0.170 + 0.016 * math.sin(a), 0.010), mat, rot=(9 * math.sin(a), 10 * math.cos(a), 0), segs=8)
    b.lathe([(0, 0), (0.017, 0), (0.017, 0.018), (0.020, 0.022), (0.021, 0.090), (0.002, 0.118)], "PenWhite", loc=(0.600, 0.215, 0), segs=16, scale=(1.2, 0.7, 1))
    b.lathe([(0, 0), (0.0174, 0), (0.0174, 0.019)], "SippAnemone", loc=(0.600, 0.215, 0.0), segs=16, scale=(1.2, 0.7, 1))
    for x in (-0.032, 0.032):
        b.lathe([(0.0205, -0.0012), (0.0235, -0.0012), (0.0235, 0.0012), (0.0205, 0.0012), (0.0205, -0.0012)], "ShopTeak", loc=(0.690 + x, -0.060, 0.020), rot=(74, 0, 0), segs=16)
        b.tube([(0.690 + x * 1.65, -0.057, 0.024), (0.690 + x * 1.7, 0.015, 0.018), (0.690 + x * 1.5, 0.055, 0.003)], 0.0018, "ShopTeak", segs=6, step=0.03)
    b.box((0.020, 0.003, 0.003), (0.690, -0.062, 0.027), "ShopTeak", bevel=0.0)
    # The staff of 1994 in the garden. Two of them still work here.
    b.xform = Matrix.Translation((0.480, 0.262, 0.0)) @ Matrix.Rotation(math.radians(-14), 4, "Z") @ Matrix.Rotation(math.radians(-12), 4, "X")
    b.box((0.170, 0.012, 0.128), (0, 0, 0.064), "SippBeechWorn", bevel=0.002)
    b.box((0.146, 0.0006, 0.104), (0, -0.0064, 0.064), "SippPhotoPale", bevel=0.0)
    b.box((0.146, 0.0006, 0.036), (0, -0.0067, 0.030), "SippPhotoMid", bevel=0.0)
    for i in range(7):
        x = -0.058 + i * 0.0190
        oval_face(b, x, 0.074 - 0.004 * (i % 2), 0.0055, 0.0065, -0.0076, "FriendSkinPrint", 8)
        b.box((0.014, 0.0004, 0.034), (x, -0.0072, 0.050 - 0.004 * (i % 2)), ("StickerWhite", "SippTowelBlue", "StickerWhite", "SippPhotoDark")[i % 4], bevel=0.0)
    b.xform = HOME
    save(m, "sipp_office_things")


@model
def sipp_office_shelf():
    """A shelf on the concrete, with the binders. It holds since somebody borrowed a real drill. Origin on the wall, at its underside."""
    m = kit.Model("SippOfficeShelf")
    b = m.root
    w, d = 1.24, 0.29
    b.box((w, d, 0.022), (0, -d / 2, 0.011), "SippBeechPale", bevel=0.002)
    for x in (-w / 2 + 0.14, w / 2 - 0.14):
        b.box((0.020, 0.004, 0.200), (x, -0.002, -0.100), "SippTrim", bevel=0.001)
        b.box((0.020, d - 0.04, 0.004), (x, -d / 2 + 0.02, -0.002), "SippTrim", bevel=0.001)
        b.tube([(x, -0.004, -0.160), (x, -d + 0.07, -0.004)], 0.004, "SippTrim", segs=6, smooth=False)
    x = -w / 2 + 0.050
    spines = (("BinderBlue", 0.075, 0), ("BinderBlue", 0.075, 0), ("BinderRed", 0.075, 0), ("BinderGrey", 0.050, 0), ("BinderGreen", 0.075, 0), ("BinderBlack", 0.075, 7.0))
    for i, (mat, wide, lean) in enumerate(spines):
        b.xform = Matrix.Translation((x + wide / 2, 0, 0.022)) @ Matrix.Rotation(math.radians(lean), 4, "Y")
        y = -d + 0.010 + (0.012, 0.0, 0.022, 0.006, 0.014, 0.004)[i]
        b.box((wide, 0.272, 0.315), (0, y + 0.136, 0.1575 + abs(lean) * 0.0008), mat, bevel=0.002)
        b.box((wide - 0.016, 0.0006, 0.190), (0, y - 0.0002, 0.200), "StickerWhite" if i != 5 else "PaperOld", bevel=0.0)
        b.lathe([(0.0080, 0.0), (0.0120, 0.0), (0.0120, 0.0014), (0.0080, 0.0014)], "Chrome", loc=(0, y, 0.060), rot=(90, 0, 0), segs=14, side="up")
        b.cyl(0.0080, 0.0004, (0, y - 0.0001, 0.060), "PortCavity", rot=(90, 0, 0), segs=14)
        m.marker("Back_%d" % (i + 1), (0, y - 0.0008, 0.200), xform=b.xform)
        x += wide + (0.003, 0.002, 0.016, 0.003, 0.004, 0)[i]
        b.xform = HOME
    # The first-aid tin, a cactus that lives on what is left in cups, and a stack of forms.
    b.box((0.200, 0.140, 0.070), (0.260, -0.150, 0.057), "EnamelWhite", rot=(0, 0, 4), bevel=0.006, segs=2)
    for size in ((0.034, 0.011), (0.011, 0.034)):
        b.box((size[0], 0.0008, size[1]), (0.265, -0.2212, 0.057), "FormGreen", rot=(0, 0, 4), bevel=0.0)
    b.lathe([(0, 0), (0.032, 0), (0.040, 0.056), (0.036, 0.058), (0.034, 0.048), (0, 0.047)], "PotTerra", loc=(0.440, -0.170, 0.022), segs=16)
    b.lathe([(0, 0), (0.020, 0.004), (0.026, 0.030), (0.024, 0.062), (0.012, 0.082), (0, 0.086)], "LeafDark", loc=(0.440, -0.170, 0.066), segs=9)
    b.lathe([(0, 0), (0.010, 0.004), (0.013, 0.016), (0.006, 0.030), (0, 0.032)], "LeafGreen", loc=(0.460, -0.172, 0.108), rot=(0, 46, 0), segs=8)
    for k in range(5):
        b.box((0.212, 0.150, 0.0065), (0.262, -0.150, 0.0955 + 0.0068 * k), ("CopyPaper", "CarbonYellow")[k % 2], rot=(0, 0, 4 + (k * 37 % 9) - 4), bevel=0.0008)
    save(m, "sipp_office_shelf")


@model
def sipp_printer_table():
    """A low cabinet from one of the rooms, whose owner no longer needed it. Under the pane, with the printer on it."""
    m = kit.Model("SippPrinterTable")
    b = m.root
    w, d, h = 0.50, 0.44, 0.60
    b.box((w, d, 0.020), (0, 0, h - 0.010), "ShopTeak", bevel=0.004)
    for x in (-w / 2 + 0.018, w / 2 - 0.018):
        b.box((0.018, d - 0.03, h - 0.14), (x, 0.005, 0.12 + (h - 0.14) / 2), "ShopTeak", bevel=0.002)
        for y in (-d / 2 + 0.05, d / 2 - 0.05):
            b.lathe([(0.009, 0), (0.017, 0.12), (0.017, 0.125), (0, 0.125)], "ShopTeak", loc=(x * 0.94, y, 0), segs=12)
    b.box((w - 0.04, 0.010, h - 0.14), (0, d / 2 - 0.02, 0.12 + (h - 0.14) / 2), "MirrorBack", bevel=0.0)
    b.box((w - 0.04, d - 0.04, 0.016), (0, 0.004, 0.128), "ShopTeak", bevel=0.002)
    b.box((w - 0.04, d - 0.05, 0.014), (0, 0.004, 0.350), "ShopTeak", bevel=0.002)
    # Paper below, and what waits to be shredded above.
    for k, (x, mat) in enumerate(((-0.10, "CopyPaper"), (-0.10, "CopyPaper"), (0.12, "CoverBlue"))):
        b.box((0.212, 0.298, 0.050), (x, -0.02, 0.162 + 0.051 * (k if k < 2 else 0)), mat, rot=(0, 0, 2 - 3 * k), bevel=0.002)
    rng = random.Random(12)
    for k in range(9):
        b.box((0.210, 0.296, 0.0032), (-0.03 + rng.uniform(-0.02, 0.02), -0.02, 0.3590 + 0.0034 * k), "CopyPaper", rot=(0, 0, rng.uniform(-9, 9)), bevel=0.0)
    save(m, "sipp_printer_table")


@model
def sipp_printer():
    """The printer: a small laser one, whose lid is worn where the night staff put their cups. Its network socket is behind, low."""
    m = kit.Model("SippPrinter")
    b = m.root
    w, d, h = 0.390, 0.370, 0.250
    grey, dark = "PrinterGrey", "PrinterDark"
    b.box((w, d, 0.075), (0, 0, 0.0455), grey, bevel=0.006, segs=2)
    b.box((w - 0.004, d - 0.022, h - 0.095), (0, 0.010, 0.085 + (h - 0.095) / 2), grey, bevel=0.012, segs=2)
    b.box((w - 0.040, 0.010, 0.052), (0, -d / 2 - 0.001, 0.045), dark, bevel=0.003)
    b.box((0.120, 0.012, 0.014), (0, -d / 2 - 0.004, 0.060), "PortCavity", bevel=0.002)
    # The way out for the paper, on top, with a sheet nobody has fetched.
    b.box((w - 0.110, 0.215, 0.004), (-0.020, 0.010, h - 0.0065), dark, rot=(-7, 0, 0), bevel=0.001)
    b.box((w - 0.110, 0.008, 0.030), (-0.020, 0.121, h + 0.002), dark, bevel=0.002)
    b.box((0.210, 0.200, 0.0006), (-0.022, 0.006, h + 0.0005), "CopyPaper", rot=(-6, 0, 1.6), bevel=0.0)
    b.box((0.060, 0.120, 0.006), (w / 2 - 0.045, -0.040, h - 0.0075), dark, rot=(-4, 0, 0), bevel=0.002)
    b.box((0.044, 0.016, 0.002), (w / 2 - 0.045, 0.000, h - 0.0010), "PrinterLcd", rot=(-4, 0, 0), bevel=0.0)
    for i in range(3):
        b.cyl(0.0052, 0.003, (w / 2 - 0.058 + 0.013 * i, -0.050, h - 0.0065), ("KeyOk", "PrintLight", "KeyStop")[i], segs=12, bevel=0.0006)
    b.text("skriva", 0.018, (-w / 2 + 0.055, -d / 2 + 0.0205, h - 0.045), dark, bold=True)
    b.text("L 220", 0.0085, (w / 2 - 0.045, -d / 2 + 0.0205, h - 0.045), dark)
    for x in (-w / 2 + 0.03, w / 2 - 0.03):
        for y in (-d / 2 + 0.03, d / 2 - 0.03):
            b.cyl(0.010, 0.0085, (x, y, 0), "RubberBlack", segs=10)
    # Behind: the socket for the network, on its left there, and the one for the mains.
    back = d / 2
    b.xform = Matrix.Rotation(math.radians(180), 4, "Z")
    kit.socket_frame(b, [0.120], [0.048], -back - 0.0006, dark, 0.100, 0.140, 0.030, 0.070, 0.006)
    kit.rj45_socket(m, b, 1, 0.120, 0.048, -back - 0.0006, tab_up=True)
    b.box((0.030, 0.004, 0.024), (-0.120, -back - 0.0006, 0.046), "PortCavity", bevel=0.001)
    m.marker("Cable_Power", (-0.120, -back - 0.0030, 0.046), xform=b.xform)
    b.xform = HOME
    m.marker("Label", (0.02, -d / 2 + 0.0205, 0.165))
    save(m, "sipp_printer")


@model
def sipp_key_cabinet():
    """A grey steel cabinet for keys, with its own key always in it. Origin on the wall, in the middle."""
    m = kit.Model("SippKeyCabinet")
    b = m.root
    w, h, d = 0.300, 0.400, 0.070
    b.box((w, d - 0.012, h), (0, -(d - 0.012) / 2, 0), "CabinetSteel", bevel=0.003)
    b.box((w - 0.004, 0.012, h - 0.004), (0, -d + 0.006, 0), "CabinetSteel", bevel=0.003, segs=2)
    b.cyl(0.0100, 0.0040, (w / 2 - 0.030, -d, 0.0), "Chrome", rot=(90, 0, 0), segs=16)
    b.box((0.0016, 0.0200, 0.0080), (w / 2 - 0.030, -d - 0.012, 0.0), "BrassPin", bevel=0.0004)
    b.lathe([(0.0060, -0.0008), (0.0095, -0.0008), (0.0095, 0.0008), (0.0060, 0.0008), (0.0060, -0.0008)], "BrassPin", loc=(w / 2 - 0.030, -d - 0.028, 0.0), rot=(0, 90, 0), segs=14)
    b.tube([(w / 2 - 0.030, -d - 0.036, -0.002), (w / 2 - 0.034, -d - 0.030, -0.030), (w / 2 - 0.030, -d - 0.022, -0.060)], 0.0012, "SippRibbon", segs=5, step=0.02)
    oval_face(b, w / 2 - 0.030, -0.074, 0.013, 0.013, -d - 0.022, "SippBeech", 14)
    b.box((0.120, 0.0005, 0.034), (-0.030, -d - 0.0003, 0.130), "StickerWhite", rot=(0, 1.2, 0), bevel=0.0)
    m.marker("Label", (-0.030, -d - 0.0008, 0.130), rot=(0, 1.2, 0))
    save(m, "sipp_key_cabinet")


@model
def sipp_schedule():
    """The staff list for two weeks, in coloured squares. The empty ones are what the manager sees at night. Origin on the wall, in the middle."""
    m = kit.Model("SippSchedule")
    b = m.root
    keep = paper_on(b, 0.420, 0.297, 0, 0, 0, "CopyPaper", 0.8, 0.002)
    y = -0.0030
    colours = ("TeamYellow", "SippTowelBlue", "SippTowelYellow", "CardMint", "CrochetRust")
    rng = random.Random(9)
    for row in range(11):
        z = 0.085 - row * 0.0185
        b.box((0.058, 0.0001, 0.0016), (-0.168, y, z), "SippInk", bevel=0.0)
        for day in range(14):
            gap = (row, day) in ((3, 5), (3, 6), (7, 11), (7, 12), (9, 4))
            if rng.random() < 0.34 and not gap:
                continue
            b.box((0.0170, 0.0001, 0.0130), (-0.124 + day * 0.0236, y, z), "SippPenRed" if gap else colours[row % 5], bevel=0.0)
            if gap:
                b.box((0.0140, 0.0001, 0.0100), (-0.124 + day * 0.0236, y - 0.0002, z), "CopyPaper", bevel=0.0)
    for x, z in ((-0.202, 0.140), (0.201, 0.139), (-0.203, -0.139), (0.200, -0.141)):
        b.lathe([(0, 0.0035), (0.0040, 0.0025), (0.0052, 0)], "PrintRed" if x > 0.2005 else "BrassPin", loc=(x, -0.0028, z), rot=(90, 0, 0), segs=12)
    m.marker("Text", (0, y - 0.0006, 0.122), xform=b.xform)
    b.xform = keep
    save(m, "sipp_schedule")


@model
def sipp_cardigan():
    """The manager's cardigan over the back of the only chair. In the office chair's own coordinates."""
    m = kit.Model("SippCardigan")
    b = m.root
    c = m.part("Cloth", weighted=False)
    cloth(c, -0.215, 0.215, 0.560, 0.945, 0.292, "SippAnemone", 3, 0.010, 5, flare=0.06, rows=5)
    cloth(c, -0.205, 0.205, 0.700, 0.948, 0.196, "SippAnemone", 3, 0.007, 6, flare=0.05, rows=4)
    rounded(b, (0.420, 0.105, 0.030), (0, 0.244, 0.945), "SippAnemone", r=0.014, crown=0.006)
    save(m, "sipp_cardigan")


if __name__ == "__main__":
    house.run(MAKERS)
