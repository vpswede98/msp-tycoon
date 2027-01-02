"""Sippbacken: the lift room, with the lift's machine, the alarm, the telephone line and Christmas.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sippbacken_lift.py

The front faces -Y.
Markers: sipp_alarm_box (Port_01, Cable_Power, Line, Label), sipp_lift_cabinet (Port_01, Label), sipp_phone_terminal (Line, Label),
sipp_christmas (Label_Tree, Label_Gnomes, Label_Lights, Label_Cloths).
"""
import math
import os
import random
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sippbacken as house  # noqa: E402
from make_sippbacken import HOME, save, scrawl, screw  # noqa: E402
from make_sippbacken_office import drop_lights  # noqa: E402
import kit  # noqa: E402

MAKERS = {}
kit.MATERIALS.update({
    "AlarmGrey": ("#C2C1B8", 0.0, 0.45, 0.0, 1.0),
    "AlarmGlow": ("#5BE06A", 0.0, 0.3, 2.2, 1.0),
    "LiftGrey": ("#7D8784", 0.1, 0.48, 0.0, 1.0),
    "LiftDark": ("#3E4644", 0.1, 0.5, 0.0, 1.0),
    "HoseBlack": ("#1C1C1C", 0.0, 0.6, 0.0, 1.0),
    "OilDark": ("#3B3428", 0.0, 0.25, 0.0, 1.0),
    "PlasticFir": ("#33502F", 0.0, 0.6, 0.0, 1.0),
    "PlasticFirPale": ("#4B6A3F", 0.0, 0.6, 0.0, 1.0),
    "GnomeRed": ("#8F2820", 0.0, 0.95, 0.0, 1.0),
    "GnomeGrey": ("#8B8A86", 0.0, 0.95, 0.0, 1.0),
})


def model(function):
    MAKERS[function.__name__] = function
    return function


@model
def sipp_lift_cabinet():
    """The lift's own cabinet: relays from 1971, and a small new box somebody has put on it that has a network socket. Origin on the wall, at its lower edge."""
    m = kit.Model("SippLiftCabinet")
    b = m.root
    w, h, d = 0.62, 0.92, 0.24
    grey, dark = "LiftGrey", "LiftDark"
    b.box((w, d - 0.020, h), (0, -(d - 0.020) / 2, h / 2), grey, bevel=0.004)
    b.box((w - 0.008, 0.020, h - 0.008), (0, -d + 0.010, h / 2), grey, bevel=0.005, segs=2)
    for z in (0.16, h - 0.16):
        b.cyl(0.006, 0.060, (-w / 2 + 0.004, -d + 0.004, z - 0.030), dark, segs=10)
    b.cyl(0.016, 0.018, (w / 2 - 0.055, -d, h / 2), "BlackPlastic", rot=(90, 0, 0), segs=18, bevel=0.003)
    b.box((0.006, 0.020, 0.040), (w / 2 - 0.055, -d - 0.022, h / 2), "BlackPlastic", bevel=0.002)
    # The maker's plate, a warning, and three lamps with what they mean on tape.
    y = -d - 0.0010
    b.box((0.150, 0.0014, 0.062), (-0.140, -d - 0.0006, h - 0.120), "BareZinc", bevel=0.0006)
    b.text("HISSVERKSTADEN", 0.0125, (-0.140, -d - 0.0016, h - 0.107), "PrintDark", bold=True)
    b.text("NR 2218    1971    450 KG", 0.0078, (-0.140, -d - 0.0016, h - 0.128), "PrintDark")
    b.poly([(0.060, y, h - 0.160), (0.150, y, h - 0.160), (0.105, y, h - 0.082)], "WarnYellow")
    y -= 0.0004
    b.poly([(0.110, y, h - 0.102), (0.096, y, h - 0.130), (0.105, y, h - 0.130)], "PrintDark")
    b.poly([(0.105, y, h - 0.126), (0.099, y, h - 0.152), (0.116, y, h - 0.122)], "PrintDark")
    for i, mat in enumerate(("StartGreenLit", "StartRedGlass", "OpalDead")):
        x = -0.190 + i * 0.055
        b.lathe([(0.013, 0), (0.013, 0.006), (0.010, 0.007)], "Chrome", loc=(x, -d, h - 0.215), rot=(90, 0, 0), segs=16, side="up")
        b.lathe([(0.010, 0.004), (0.008, 0.011), (0, 0.013)], mat, loc=(x, -d, h - 0.215), rot=(90, 0, 0), segs=14, side="up")
        b.box((0.044, 0.0005, 0.010), (x, -d - 0.0004, h - 0.244), "TapeOld", rot=(0, (-2, 1.5, 3)[i], 0), bevel=0.0)
        scrawl(b, x - 0.017, x + 0.016, h - 0.244, -d - 0.0010, "SippPenBlue", 20 + i, 0.003, 0.0007)
    # The new box on its front, with the socket, and what goes in to the lift from it.
    x, z, front = -0.050, 0.235, -d - 0.046
    b.box((0.190, 0.034, 0.112), (x, -d - 0.017, z), "KvittaGrey", bevel=0.003, segs=2)
    kit.socket_frame(b, [x - 0.055], [z - 0.020], front, "KvittaGrey", x - 0.095, x + 0.095, z - 0.056, z + 0.056, 0.012)
    kit.rj45_socket(m, b, 1, x - 0.055, z - 0.020, front, tab_up=True)
    b.text("Hissverkstaden", 0.0105, (x + 0.030, front - 0.0004, z + 0.034), "PrintDark", bold=True)
    b.text("Fj\u00e4rravl\u00e4sning HM-2", 0.0080, (x + 0.030, front - 0.0004, z + 0.020), "PrintDark")
    b.box((0.088, 0.0004, 0.014), (x + 0.040, front - 0.0002, z - 0.030), "StickerWhite", rot=(0, 1.0, 0), bevel=0.0)
    m.marker("Label", (x + 0.040, front - 0.0008, z - 0.030), rot=(0, 1.0, 0))
    b.tube([(x + 0.050, -d - 0.018, z - 0.054), (x + 0.050, -d - 0.022, z - 0.080), (x + 0.075, -d - 0.018, z - 0.115), (x + 0.110, -d - 0.004, z - 0.120), (x + 0.115, -d + 0.012, z - 0.120)], 0.0040, "HoseBlack", segs=8, step=0.012)
    # Steel conduit up to the ceiling.
    for x in (-0.20, -0.165, 0.18):
        b.cyl(0.0095, 0.62, (x, -0.060, h), "BareZinc", segs=10)
        b.cyl(0.0140, 0.016, (x, -0.060, h), "BareZinc", segs=6)
    save(m, "sipp_lift_cabinet")


@model
def sipp_lift_pump():
    """The lift's tank and pump, on rubber feet in a tray. It hums when somebody goes to the laundry."""
    m = kit.Model("SippLiftPump")
    b = m.root
    w, d, h = 0.74, 0.44, 0.62
    grey, dark = "LiftGrey", "LiftDark"
    b.box((w + 0.10, d + 0.08, 0.004), (0, 0, 0.002), dark, bevel=0.001)
    for sx, sy, x, y in ((w + 0.10, 0.004, 0, d / 2 + 0.040), (w + 0.10, 0.004, 0, -d / 2 - 0.040), (0.004, d + 0.08, w / 2 + 0.050, 0), (0.004, d + 0.08, -w / 2 - 0.050, 0)):
        b.box((sx, sy, 0.045), (x, y, 0.0225), dark, bevel=0.001)
    for x in (-w / 2 + 0.07, w / 2 - 0.07):
        for y in (-d / 2 + 0.06, d / 2 - 0.06):
            b.cyl(0.026, 0.055, (x, y, 0.004), "RubberBlack", segs=14, bevel=0.004)
    b.box((w, d, h - 0.10), (0, 0, 0.060 + (h - 0.10) / 2), grey, bevel=0.010, segs=2)
    b.box((w + 0.016, d + 0.016, 0.020), (0, 0, h - 0.034), grey, bevel=0.004)
    for i in range(6):
        b.box((0.30, 0.0016, 0.008), (0.15, -d / 2 - 0.0006, 0.22 + i * 0.028), dark, bevel=0.0)
    # On top: the valve block, the motor's cap, and the thick hose into the wall behind.
    b.box((0.180, 0.150, 0.120), (-0.200, 0.02, h + 0.036), "BareZinc", bevel=0.004)
    for i in range(3):
        b.cyl(0.017, 0.044, (-0.255 + i * 0.055, -0.02, h + 0.096), dark, segs=12, bevel=0.003)
    b.lathe([(0, 0.17), (0.085, 0.165), (0.105, 0.145), (0.110, 0.0)], grey, loc=(0.170, 0.02, h - 0.024), segs=24)
    b.tube([(-0.200, 0.095, h + 0.040), (-0.200, 0.150, h + 0.040), (-0.180, 0.190, h + 0.020), (-0.120, 0.222, h - 0.080), (-0.080, 0.245, h - 0.180), (-0.076, 0.300, h - 0.200)], 0.021, "HoseBlack", segs=12, step=0.03)
    b.cyl(0.028, 0.030, (-0.200, 0.095, h + 0.040), "BareZinc", rot=(-90, 0, 0), segs=6)
    b.lathe([(0.032, 0), (0.032, 0.016), (0.028, 0.018)], "Chrome", loc=(-0.120, -0.055, h + 0.062), rot=(90, 0, 0), segs=20, side="up")
    b.cyl(0.0285, 0.0155, (-0.120, -0.055, h + 0.062), "StickerWhite", rot=(90, 0, 0), segs=20)
    b.box((0.0016, 0.0006, 0.020), (-0.120, -0.0712, h + 0.068), "SippPenRed", rot=(0, 34, 0), bevel=0.0)
    # The service card: one line a year, in many hands.
    b.box((0.110, 0.0010, 0.155), (-0.215, -d / 2 - 0.0008, 0.330), "PaperOld", bevel=0.0)
    for i in range(11):
        scrawl(b, -0.262, -0.232 + 0.057 * ((i * 7 % 5) / 4), 0.392 - i * 0.0118, -d / 2 - 0.0018, "SippPenBlue" if i % 3 else "SippInk", 60 + i, 0.003, 0.0007)
    save(m, "sipp_lift_pump")


@model
def sipp_alarm_box():
    """The alarm box: smoke and doors. It rings out by the telephone. Origin on the wall, in the middle."""
    m = kit.Model("SippAlarmBox")
    b = m.root
    w, h, d = 0.300, 0.260, 0.075
    grey = "AlarmGrey"
    b.box((w, d - 0.014, h), (0, -(d - 0.014) / 2, 0), grey, bevel=0.003)
    b.box((w - 0.004, 0.014, h - 0.004), (0, -d + 0.007, 0), grey, bevel=0.004, segs=2)
    for i, (mat, word) in enumerate((("AlarmGlow", "DRIFT"), ("StartRedGlass", "LARM"), ("OpalDead", "FEL"))):
        b.lathe([(0.0045, 0), (0.0042, 0.0022), (0, 0.0030)], mat, loc=(-0.110, -d, 0.060 - i * 0.026), rot=(90, 0, 0), segs=12, side="up")
        b.text(word, 0.0090, (-0.098, -d - 0.0004, 0.060 - i * 0.026), "PrintDark", align="LEFT", bold=True)
    b.cyl(0.0110, 0.0040, (0.110, -d, 0.060), "Chrome", rot=(90, 0, 0), segs=16)
    b.box((0.0016, 0.0010, 0.0090), (0.110, -d - 0.0042, 0.060), "PortCavity", bevel=0.0)
    b.text("larmsändare", 0.0165, (0.0, -d - 0.0004, 0.100), "FormGreen", bold=True)
    b.box((0.170, 0.0004, 0.052), (0.035, -d - 0.0002, -0.030), "StickerWhite", rot=(0, -0.8, 0), bevel=0.0)
    m.marker("Label", (0.035, -d - 0.0008, -0.030), rot=(0, -0.8, 0))
    # Underneath: the network socket nobody has used, the telephone's, and the mains.
    b.xform = Matrix.Translation((0, -d + 0.034, -h / 2)) @ Matrix.Rotation(math.radians(90), 4, "X")
    kit.rj45_socket(m, b, 1, -0.070, 0.0, -0.0004, tab_up=True)
    b.xform = HOME
    drop_lights(m)
    b.box((0.016, 0.012, 0.010), (0.020, -d + 0.034, -h / 2 - 0.004), "PrintDark", bevel=0.002)
    b.box((0.012, 0.012, 0.010), (0.105, -d + 0.034, -h / 2 - 0.004), "PrintDark", bevel=0.002)
    m.marker("Cable_Line", (0.020, -d + 0.034, -h / 2 - 0.009), rot=(90, 0, 0))
    m.marker("Cable_Power", (0.105, -d + 0.034, -h / 2 - 0.009), rot=(90, 0, 0))
    save(m, "sipp_alarm_box")


@model
def sipp_smoke():
    """A smoke detector. The old alarm box asks them, and none of it has anything to do with the network. Origin at the ceiling."""
    m = kit.Model("SippSmoke")
    b = m.root
    b.lathe([(0, 0.046), (0.024, 0.046), (0.031, 0.043), (0.034, 0.037), (0.034, 0.026), (0.046, 0.020), (0.051, 0.012), (0.051, 0)], "SocketIvory", rot=(180, 0, 0), segs=28, side="up")
    b.lathe([(0.0340, 0.0352), (0.0346, 0.0352), (0.0346, 0.0282), (0.0340, 0.0282)], "PrintDark", rot=(180, 0, 0), segs=28)
    for i in range(6):
        a = math.radians(60 * i + 12)
        b.box((0.0045, 0.0030, 0.0072), (0.0346 * math.cos(a), 0.0346 * math.sin(a), -0.0317), "SocketIvory", rot=(0, 0, 60 * i + 12 + 90), bevel=0.0)
    b.box((0.0034, 0.0034, 0.0030), (0.0410, 0.0, -0.0232), "PrintRed", bevel=0.0006)
    save(m, "sipp_smoke")


@model
def sipp_phone_terminal():
    """Where the telephone line comes in to the house: a grey box from 1971, and the jack beside it. Origin on the wall."""
    m = kit.Model("SippPhoneTerminal")
    b = m.root
    b.box((0.170, 0.070, 0.230), (0, -0.035, 0), "FibreGreyDark", bevel=0.008, segs=2)
    b.box((0.150, 0.004, 0.205), (0, -0.0715, 0), "FibreGreyDark", bevel=0.003)
    b.cyl(0.0065, 0.004, (0, -0.0730, -0.085), "ScrewZinc", rot=(90, 0, 0), segs=12)
    b.box((0.084, 0.0006, 0.028), (0.010, -0.0738, 0.060), "PaperOld", rot=(0, 2.0, 0), bevel=0.0)
    m.marker("Label", (0.010, -0.0746, 0.060), rot=(0, 2.0, 0))
    b.tube([(-0.040, -0.030, 0.112), (-0.040, -0.030, 0.150), (-0.040, -0.014, 0.200), (-0.040, -0.012, 0.420), (-0.040, -0.012, 0.850)], 0.0068, "HoseBlack", segs=8, step=0.05)
    for z in (0.24, 0.52, 0.80):
        b.box((0.030, 0.0024, 0.012), (-0.040, -0.0195, z), "BareZinc", bevel=0.0006)
    # The jack: an old four-pin one, with the plug in it.
    b.box((0.064, 0.024, 0.064), (0.165, -0.012, -0.040), "SocketIvory", bevel=0.004, segs=2)
    b.box((0.042, 0.030, 0.026), (0.165, -0.038, -0.040), "PrintDark", bevel=0.003)
    b.tube([(0.080, -0.030, -0.060), (0.100, -0.018, -0.062), (0.134, -0.012, -0.050)], 0.0028, "CableOldGrey", segs=7, step=0.012)
    m.marker("Cable_Line", (0.165, -0.054, -0.040))
    save(m, "sipp_phone_terminal")


@model
def sipp_net_shelf():
    """The empty shelf at the height of a chest. Until New Year the crib stood on it. Origin on the wall, at its underside."""
    m = kit.Model("SippNetShelf")
    b = m.root
    w, d = 0.92, 0.32
    b.box((w, d, 0.020), (0, -d / 2, 0.010), "ShelfOld", bevel=0.002)
    for x in (-0.33, 0.33):
        b.box((0.022, 0.004, 0.210), (x, -0.002, -0.105), "SippTrim", bevel=0.001)
        b.box((0.022, d - 0.05, 0.004), (x, -d / 2 + 0.02, -0.002), "SippTrim", bevel=0.001)
        b.tube([(x, -0.004, -0.170), (x, -d + 0.09, -0.004)], 0.0042, "SippTrim", segs=6, smooth=False)
        for z in (-0.045, -0.190):
            screw(b, x, -0.004, z, 40, 0.0035)
    # Straw from the stable, a hand's breadth from where the brush stopped.
    rng = random.Random(3)
    for _ in range(26):
        x, y = rng.uniform(-0.40, -0.05), -rng.uniform(0.03, 0.16)
        b.box((rng.uniform(0.012, 0.045), 0.0014, 0.0012), (x, y, 0.0208), "SippStraw", rot=(0, 0, rng.uniform(0, 180)), bevel=0.0)
    save(m, "sipp_net_shelf")


@model
def sipp_christmas():
    """What came down on the thirteenth of January and goes up again in eleven months. A steel shelf, the boxes, a plastic fir, a straw goat, and a gnome
    who has to face the wall. Origin at the foot of the wall, in the middle."""
    m = kit.Model("SippChristmas")
    b = m.root
    w, d, h = 1.00, 0.40, 1.86
    y = -d / 2 - 0.01
    for x in (-w / 2 + 0.015, w / 2 - 0.015):
        for yy in (y - d / 2 + 0.015, y + d / 2 - 0.015):
            b.box((0.028, 0.0022, h), (x, yy + (-0.0129 if yy < y else 0.0129), h / 2), "LiftGrey", bevel=0.0)
            b.box((0.0022, 0.028, h), (x + (0.0129 if x > 0 else -0.0129), yy, h / 2), "LiftGrey", bevel=0.0)
    levels = (0.10, 0.66, 1.18, 1.72)
    for z in levels:
        b.box((w - 0.006, d - 0.004, 0.028), (0, y, z), "LiftGrey", bevel=0.002)
    rng = random.Random(2)

    def carton(x, z, size, mat, turn, word=""):
        b.xform = Matrix.Translation((x, y, z + 0.014)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        b.box(size, (0, 0, size[2] / 2), mat, bevel=0.003)
        b.box((0.050, size[1] + 0.001, 0.0008), (0, 0, size[2] + 0.0002), "PackingTape", bevel=0.0)
        b.box((0.050, 0.0008, 0.070), (0, -size[1] / 2 - 0.0004, size[2] - 0.035), "PackingTape", bevel=0.0)
        if word:
            m.marker(word, (0.0, -size[1] / 2 - 0.0012, size[2] * 0.42), rot=(0, rng.uniform(-3, 3), 0), xform=b.xform)
        b.xform = HOME
    carton(-0.24, levels[0], (0.44, 0.34, 0.36), "Cardboard", 2, "Label_Tree")
    carton(0.25, levels[0], (0.40, 0.32, 0.30), "KraftPaper", -4, "Label_Gnomes")
    carton(-0.29, levels[1], (0.34, 0.32, 0.24), "Cardboard", -3, "Label_Lights")
    carton(-0.27, levels[1] + 0.24, (0.30, 0.26, 0.13), "CardboardDark", 5)
    carton(0.30, levels[2], (0.34, 0.30, 0.22), "KraftPaper", 3, "Label_Cloths")
    # A candlestick of seven arms, from the corridor's window. One of its bulbs is gone, and that is why none of them lit.
    b.xform = Matrix.Translation((0.20, y - 0.02, levels[1] + 0.014))
    b.box((0.40, 0.07, 0.022), (0, 0, 0.011), "FaluRed", bevel=0.003)
    for i in range(7):
        z = 0.05 + (3 - abs(i - 3)) * 0.052
        b.box((0.034, 0.034, z), (-0.180 + 0.060 * i, 0, z / 2 + 0.01), "FaluRed", bevel=0.003)
        b.box((0.062, 0.022, 0.020), (-0.150 + 0.060 * i if i < 6 else 0.150, 0, 0.040 + min(3 - abs(i - 3), 3 - abs(i - 2)) * 0.052 if i < 6 else 0.04), "FaluRed", bevel=0.002)
        b.cyl(0.0085, 0.052, (-0.180 + 0.060 * i, 0, z + 0.008), "CandleWhite", segs=10)
        if i != 4:
            b.lathe([(0.006, 0), (0.009, 0.010), (0.004, 0.026), (0, 0.030)], "OpalDead", loc=(-0.180 + 0.060 * i, 0, z + 0.060), segs=8)
    # The goat of straw, a horn short since 1988, with its red ribbons.
    b.xform = Matrix.Translation((-0.22, y, levels[2] + 0.014)) @ Matrix.Rotation(math.radians(-24), 4, "Z")
    for dx in (-0.10, 0.10):
        for dy in (-0.030, 0.030):
            b.cyl(0.017, 0.19, (dx, dy, 0), "SippStraw", segs=8, rot=(0, -4 if dx > 0 else 4, 0))
            b.lathe([(0.0185, 0), (0.0185, 0.012)], "SippRibbon", loc=(dx, dy, 0.030), segs=8)
    b.cyl(0.050, 0.29, (-0.145, 0, 0.205), "SippStraw", rot=(0, 90, 0), segs=10)
    for x in (-0.08, 0.0, 0.08):
        b.lathe([(0.0518, 0), (0.0518, 0.014)], "SippRibbon", loc=(x, 0, 0.205), rot=(0, 90, 0), segs=10)
    b.cyl(0.032, 0.15, (0.115, 0, 0.215), "SippStraw", rot=(0, 28, 0), segs=9)
    b.cyl(0.027, 0.12, (0.165, 0, 0.345), "SippStraw", rot=(0, 118, 0), segs=9)
    b.tube([(0.170, 0.018, 0.360), (0.140, 0.034, 0.430), (0.060, 0.050, 0.460), (0.000, 0.048, 0.420), (0.010, 0.046, 0.370)], 0.0105, "SippStraw", segs=7, step=0.03)
    b.tube([(0.170, -0.018, 0.360), (0.145, -0.030, 0.420), (0.105, -0.038, 0.440)], 0.0105, "SippStraw", segs=7, step=0.03)
    # The fir: a bundle of wire branches on the top shelf, tied with a dressing gown's belt.
    b.xform = Matrix.Translation((-0.02, y, levels[3] + 0.085)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    for i in range(46):
        a, along = rng.uniform(0, 2 * math.pi), -0.44 + 0.86 * i / 46
        r = 0.075 * (1 - 0.35 * abs(along))
        x, yy = math.cos(a) * r, math.sin(a) * r * 1.3
        blade = [(x * 0.3, yy * 0.3, along), (x + 0.012, yy, along + 0.13), (x * 1.18, yy * 1.18, along + 0.20), (x - 0.012, yy + 0.01, along + 0.13)]
        for points in (blade, blade[::-1]):
            b.poly(points, "PlasticFir" if i % 3 else "PlasticFirPale")
    b.lathe([(0.082, -0.008), (0.088, -0.008), (0.088, 0.008), (0.082, 0.008), (0.082, -0.008)], "SippWine", loc=(0, 0, 0.02), segs=14, scale=(1, 1.3, 1))
    # The gnome stands on the floor beside the shelf, with his face to the wall. He frightened Gunborg.
    b.xform = Matrix.Translation((0.66, y - 0.02, 0))
    b.lathe([(0, 0), (0.088, 0), (0.096, 0.02), (0.082, 0.20), (0.050, 0.32), (0, 0.33)], "GnomeGrey", segs=14)
    b.lathe([(0.062, 0.29), (0.056, 0.36), (0.034, 0.52), (0.010, 0.66), (0, 0.67)], "GnomeRed", segs=12)
    b.lathe([(0, 0), (0.020, 0.004), (0.024, 0.018), (0.014, 0.032), (0, 0.035)], "GnomeGrey", loc=(0.030, 0, 0.655), segs=9)
    b.xform = HOME
    save(m, "sipp_christmas")


if __name__ == "__main__":
    house.run(MAKERS)
