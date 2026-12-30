"""What the network at the sawmill goes through, and the machines on it. Exports twelve models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_gear.py

sawmill_printer.glb    Skriva N24, a needle printer for delivery notes, 440 x 320 x 140 mm. Front faces -Y.
                       An ordinary printer lead is in its right side (+X): it is not in the network.
                       Markers: Lead_Out, Cable_Power.
sawmill_scale.glb      What the weighbridge says. Markers: Display, Cable_Power, Cable_Line.
sawmill_wallbox.glb    A steel box on the wall, 480 x 420 x 200, its door standing open. Origin: wall,
                       bottom centre. The switch stands on its floor. Markers: Label_Door, Mains.
sawmill_bag.glb        A plastic bag from the shop with Rolf's old switch in it, hanging from its handles. Origin: where
                       the hand holds it. sawmill_bag_down.glb is the same bag put down. Origin: under it.
sawmill_drum.glb       150 m of black cable on a drum of boards, 380 x 260. Origin: floor.
sawmill_converter.glb  Tallnet MC1, light to copper, 94 x 70 x 26 mm on the wall. Port_01 is copper and Port_02 is fibre. Cable_Power.
sawmill_fibre_plug.glb What is on the end of the yellow fibre: a blue plug as wide as a finger nail. Cable_Out.
sawmill_halfway.glb    The post box on the shed: power for the loader's engine heater, and the cable
                       passing through with a spare loop (object PostLoop, with its nail and ties under it). Origin: wall, bottom centre.
sawmill_pc_cabinet.glb The saw's own computer cupboard. Origin: wall, bottom centre. Marker: Label_Plate.
sawmill_strips.glb     The curtain of plastic strips toward the saw. Origin: floor, middle. Curtain1..7, by themselves.
sawmill_saw_things.glb What else is inside the saw house's door. Origin (36.2, SAW_FLOOR, -48.1). Label_Ears.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_only = os.environ.get("ONLY", "")
os.environ["ONLY"] = "nothing"
import kit  # noqa: E402
from make_clinic import rod, rounded, screw, scuffs, upright  # noqa: E402
import make_sawmill as saw  # noqa: E402
from make_sawmill import ear_defenders, grid, heap, ridge  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in _only.split(",") if n]
HOME = Matrix.Identity(4)
JACK_W, JACK_H = 0.0117, 0.0105
kit.MATERIALS.update({
    "SkrivaBeige": ("#B5AE9A", 0.0, 0.58, 0.0, 1.0),
    "SkrivaDark": ("#6C675B", 0.0, 0.55, 0.0, 1.0),
    "SkrivaLid": ("#3A352D", 0.0, 0.2, 0.0, 0.72),
    "StripPvc": ("#D9C48C", 0.0, 0.35, 0.0, 0.62),
    "StripPvcScuffed": ("#CDBB90", 0.0, 0.7, 0.0, 0.80),
    "ScaleRed": ("#2A0D0A", 0.0, 0.2, 0.0, 1.0),
    "BagPlastic": ("#D9D8D0", 0.0, 0.34, 0.0, 1.0),
    "BagPrint": ("#4E7F8C", 0.0, 0.40, 0.0, 1.0),
})


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def no_lights(m):
    """Sockets in a wall have no lights: the parts stay, in the colour of the jack."""
    for part in m.parts:
        if part.name.startswith(("Led_", "Act_")):
            part.mats = ["PortCavity"] * max(1, len(part.mats))
            part.name = part.name.replace("Led_", "NotchL_").replace("Act_", "NotchR_")


def sawmill_printer():
    m = kit.Model("SawmillPrinter")
    b = m.root
    body, dark = "SkrivaBeige", "SkrivaDark"
    w, d = 0.440, 0.300
    # Low in front, high behind, and a trough in the middle where the paper comes up.
    b.box((w, d, 0.062), (0, 0, 0.037), body, bevel=0.006, segs=2)
    for x in (-w / 2 + 0.028, w / 2 - 0.028):
        b.box((0.056, d - 0.010, 0.070), (x, 0.004, 0.100), body, bevel=0.010, segs=2)
    b.box((w - 0.110, 0.080, 0.052), (0, -d / 2 + 0.046, 0.092), body, rot=(-14, 0, 0), bevel=0.006, segs=2)
    b.box((w - 0.112, 0.060, 0.060), (0, d / 2 - 0.036, 0.096), body, bevel=0.006, segs=2)
    b.box((w - 0.112, 0.130, 0.004), (0, 0.018, 0.071), "PortCavity", bevel=0.0)
    for x in (-0.19, 0.19):
        for y in (-0.12, 0.12):
            b.cyl(0.010, 0.007, (x, y, 0), "RubberBlack", segs=12)
    # The platen, the rail and the head with its ribbon.
    b.cyl(0.018, w - 0.118, (-(w - 0.118) / 2, 0.026, 0.098), "RubberBlack", rot=(0, 90, 0), segs=20)
    b.cyl(0.005, w - 0.118, (-(w - 0.118) / 2, -0.012, 0.092), "Chrome", rot=(0, 90, 0), segs=10)
    b.box((0.050, 0.044, 0.032), (-0.092, -0.014, 0.101), dark, bevel=0.003)
    b.box((0.110, 0.010, 0.014), (-0.092, 0.002, 0.112), "BlackPlastic", bevel=0.002)
    # The knob the paper is turned with. The scale on it has been worn off.
    b.lathe([(0, 0.022), (0.017, 0.022), (0.019, 0.019), (0.019, 0.003), (0.006, 0.0)], dark, loc=(-w / 2 - 0.002, 0.026, 0.098), rot=(0, -90, 0), segs=20)
    for i in range(12):
        a = math.pi * i / 6
        b.box((0.016, 0.0030, 0.0022), (-w / 2 - 0.012, 0.026 + 0.0192 * math.cos(a), 0.098 + 0.0192 * math.sin(a)), dark, rot=(math.degrees(a), 0, 0), bevel=0.0)
    # The lid is smoked plastic and lies beside its hinge: it has not been shut since it cracked.
    lid = m.part("Lid", weighted=False)
    lid.box((w - 0.124, 0.110, 0.003), (0.0, 0.098, 0.168), "SkrivaLid", rot=(62, 0, 0), bevel=0.0008)
    # Paper up out of it: one note half printed, folded over backward.
    rows = []
    for k, (y, z) in enumerate(((0.050, 0.100), (0.040, 0.135), (0.012, 0.172), (-0.030, 0.186), (-0.082, 0.170), (-0.128, 0.132), (-0.168, 0.094), (-0.205, 0.058), (-0.232, 0.018))):
        rows.append([(x, y - 0.006 * math.sin(3 * x + k) - (0.0 if k < 5 else 0.004 * k * abs(x)), z + 0.002 * math.cos(9 * x)) for x in (-0.140, -0.07, 0.0, 0.07, 0.140)])
    # It stops at the front edge of the table and hangs over it.
    paper = m.part("Notes", weighted=False)
    grid(paper, rows, "CopyPaper", both=True)
    rng = random.Random(5)
    for k in range(6):
        t = 0.30 + 0.085 * k
        j = int(t * 8)
        u = t * 8 - j
        y0, z0 = rows[j][2][1] * (1 - u) + rows[j + 1][2][1] * u, rows[j][2][2] * (1 - u) + rows[j + 1][2][2] * u
        slope = math.degrees(math.atan2(rows[j + 1][2][2] - rows[j][2][2], rows[j][2][1] - rows[j + 1][2][1]))
        x = -0.110
        for _ in range(rng.randint(2, 4)):
            wide = rng.uniform(0.02, 0.06)
            paper.box((wide, 0.0035, 0.0003), (x + wide / 2, y0, z0 + 0.0022), "NewsGrey", rot=(slope, 0, 0), bevel=0.0)
            x += wide + 0.012
    for s in (-1, 1):
        for k in range(17):
            t = k / 17 * 7.99
            j, u = int(t), t - int(t)
            p, q = rows[j][2], rows[j + 1][2]
            slope = math.degrees(math.atan2(q[2] - p[2], p[1] - q[1]))
            paper.box((0.0045, 0.0045, 0.0003), (s * 0.133, p[1] * (1 - u) + q[1] * u - 0.0015, p[2] * (1 - u) + q[2] * u + 0.0016), "SkrivaDark", rot=(slope, 0, 0), bevel=0.0)
    # Buttons and lights in front, its name.
    b.box((0.150, 0.0010, 0.022), (0.110, -d / 2 - 0.0003, 0.044), dark, bevel=0.0005)
    for i, (x, name) in enumerate(((0.055, "MATA"), (0.090, "RIV"), (0.125, "LINJE"))):
        b.box((0.024, 0.004, 0.009), (x, -d / 2 - 0.0022, 0.047), "SkrivaBeige" if i != 1 else "SawKeyCream", bevel=0.001)
        b.text(name, 0.0052, (x, -d / 2 - 0.0010, 0.0375), "PrintLight")
    led = m.part("Led_Power", weighted=False)
    led.box((0.004, 0.002, 0.004), (0.158, -d / 2 - 0.0012, 0.048), "LedOff", bevel=0.0)
    b.text("skriva", 0.0190, (-0.140, -d / 2 - 0.0004, 0.045), "PrintDark", bold=True)
    b.text("N24", 0.0100, (-0.083, -d / 2 - 0.0004, 0.042), "PrintDark")
    # Its right side: the wide socket such printers had, and the plug of the lead in it with its two clips.
    b.xform = Matrix.Translation((w / 2, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    b.box((0.096, 0.0024, 0.032), (0.045, -0.0010, 0.034), "BareZinc", bevel=0.0006)
    b.box((0.066, 0.034, 0.017), (0.045, -0.0180, 0.034), "SkrivaBeige", bevel=0.003, segs=2)
    b.box((0.024, 0.016, 0.014), (0.045, -0.0420, 0.034), "SkrivaBeige", bevel=0.003, segs=2)
    for x in (0.006, 0.084):
        b.box((0.0022, 0.022, 0.016), (x, -0.0120, 0.034), "ScrewZinc", bevel=0.0004)
    m.marker("Lead_Out", (0.045, -0.0490, 0.034), xform=b.xform)
    b.xform = HOME
    m.marker("Cable_Power", (0.150, d / 2 + 0.004, 0.034), rot=(0, 0, 180))
    b.box((0.030, 0.012, 0.024), (0.150, d / 2, 0.034), "BlackPlastic", bevel=0.002)
    save(m, "sawmill_printer")


def sawmill_scale():
    m = kit.Model("SawmillScale")
    b = m.root
    b.box((0.230, 0.092, 0.150), (0, 0, 0.083), "SawSteel", rot=(8, 0, 0), bevel=0.005, segs=2)
    for x in (-0.09, 0.09):
        b.box((0.022, 0.095, 0.012), (x, 0.004, 0.006), "RubberBlack", bevel=0.002)
    b.xform = kit._matrix((0, 0, 0.083), (8, 0, 0))
    b.box((0.190, 0.003, 0.056), (0, -0.046, 0.030), "SawSteelDark", bevel=0.001)
    b.box((0.176, 0.002, 0.044), (0, -0.0474, 0.030), "ScaleRed", bevel=0.0004)
    m.marker("Display", (0.0, -0.0490, 0.030), xform=b.xform)
    b.text("JÄMTVÅG", 0.0125, (-0.052, -0.0466, -0.018), "PrintLight", bold=True)
    b.text("V40   40 000 kg", 0.0074, (-0.052, -0.0466, -0.034), "PrintLight")
    for i, name in enumerate(("0", "T", "UT")):
        b.cyl(0.0095, 0.006, (0.022 + 0.032 * i, -0.0455, -0.024), "SawKeyCream" if i else "SawEnamelRed", rot=(90, 0, 0), segs=16, bevel=0.0015)
        b.text(name, 0.0078, (0.022 + 0.032 * i, -0.0520, -0.024), "PrintDark", bold=True)
    b.box((0.110, 0.0003, 0.013), (-0.040, -0.0463, 0.066), "WarnYellow", bevel=0.0)
    b.text("KALIBR. 06-09", 0.0072, (-0.040, -0.0469, 0.066), "PrintDark")
    b.xform = HOME
    m.marker("Cable_Power", (0.070, 0.048, 0.040), rot=(0, 0, 180))
    m.marker("Cable_Line", (-0.060, 0.050, 0.045), rot=(0, 0, 180))
    for x, z, r in ((0.070, 0.040, 0.008), (-0.060, 0.045, 0.011)):
        b.cyl(r, 0.018, (x, 0.052, z), "BlackPlastic", rot=(90, 0, 0), segs=12, bevel=0.001)
    save(m, "sawmill_scale")


def sawmill_wallbox():
    """The door is open because it no longer shuts: the cables are in the way. He bought it full of fuses."""
    m = kit.Model("SawmillWallbox")
    b = m.root
    w, h, d, t = 0.480, 0.420, 0.200, 0.0016
    mat, inside = "SawSteel", "SawSteelInside"
    b.box((w - 0.004, 0.002, h - 0.004), (0, -0.0015, h / 2), inside, bevel=0.0)
    # The side towards the hole in the wall has a slot cut with tin snips, for every cable that did not fit the glands.
    # It begins at the front edge, so the lip is gone there too.
    high, back = 0.250, -0.030
    for x in (-w / 2, w / 2):
        s = 1 if x > 0 else -1
        whole = [(0.0, -d, 0.0, h)]
        for y0, y1, z0, z1 in whole if s > 0 else [(0.0, -d, high, h), (0.0, back, 0.0, high)]:
            size = (abs(y1 - y0), z1 - z0)
            b.box((t, size[0], size[1]), (x - s * t / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, bevel=0.0)
            b.box((t * 0.5, size[0] - 0.001, size[1] - 0.001), (x - s * (t + 0.0005), (y0 + y1) / 2, (z0 + z1) / 2), inside, bevel=0.0)
        if s < 0:
            # The flap that was left is bent out, and the edge towards the room has tape on it.
            b.box((0.024, 0.118, t), (x - 0.011, -0.104, high + 0.004), mat, rot=(0, 24, 0), bevel=0.0)
            b.box((0.0052, 0.010, high - 0.030), (x + 0.0008, back - 0.001, high / 2), "MaskingTape", rot=(1.0, 0, 0), bevel=0.0008)
        lip = 0.0 if s > 0 else high
        b.box((0.014, t, h - lip), (x - s * 0.007, -d + t / 2, (h + lip) / 2), mat, bevel=0.0004)
    for z in (0, h):
        s = 1 if z > 0 else -1
        # The snips took the front corner of the floor as well.
        for x0, x1, deep in ((-w / 2, w / 2, d),) if z > 0 else ((-w / 2, -w / 2 + 0.085, d - 0.030), (-w / 2 + 0.085, w / 2, d)):
            b.box((x1 - x0, deep, t), ((x0 + x1) / 2, -deep / 2, z - s * t / 2), mat, bevel=0.0)
            b.box((x1 - x0 - 0.002, deep - 0.004, t * 0.5), ((x0 + x1) / 2, -deep / 2 + 0.001, z - s * (t + 0.0005)), inside, bevel=0.0)
        gone = 0.0 if z > 0 else 0.110
        b.box((w - gone, t, 0.014), (gone / 2, -d + t / 2, z - s * 0.007), mat, bevel=0.0004)
    # The board the fuses sat on, with their holes, and the rail that is left.
    b.box((w - 0.070, 0.004, h - 0.110), (0, -0.012, h / 2 + 0.030), "SawPly", bevel=0.001)
    b.box((w - 0.110, 0.008, 0.034), (0, -0.018, h - 0.105), "BareZinc", bevel=0.001)
    for i in range(9):
        if i not in (3, 6):
            b.cyl(0.0035, 0.0006, (-0.150 + 0.0375 * i, -0.0141, h - 0.200 + 0.006 * (i % 2)), "PortCavity", rot=(90, 0, 0), segs=8)
    b.box((0.066, 0.0005, 0.030), (0.120, -0.0145, h - 0.215), "PaperOld", rot=(0, 2, 0), bevel=0.0)
    # Glands in the bottom: three used, one open.
    for i, x in enumerate((-0.170, -0.110, 0.150, 0.195)):
        b.lathe([(0.014, 0.010), (0.016, 0.004), (0.016, 0.0), (0.013, -0.012), (0.009, -0.016)], "BlackPlastic", loc=(x, -0.110, 0.0), segs=16)
    for x in (-0.170, 0.195):
        b.cyl(0.0088, 0.0004, (x, -0.110, 0.0102), "PortCavity", segs=16)
        b.cyl(0.0088, 0.0004, (x, -0.110, -0.0166), "PortCavity", segs=16)
        m.marker("Bore_088_180_%d" % len(m.markers), (x, -0.110, -0.003), rot=(-90, 0, 0))
    # The door hangs on the right and stands well past square.
    b.xform = Matrix.Translation((w / 2 + 0.002, -d, 0)) @ Matrix.Rotation(math.radians(112), 4, "Z")
    # Local: the leaf goes toward -X from the hinge, its outside is -Y.
    b.box((w, t * 1.2, h), (-w / 2, 0, h / 2), mat, bevel=0.0005)
    for x, sx, z, sz in ((-0.006, 0.010, h / 2, h), (-w + 0.006, 0.010, h / 2, h), (-w / 2, w, 0.006, 0.010), (-w / 2, w, h - 0.006, 0.010)):
        b.box((sx, 0.014, sz), (x, 0.007, z), mat, bevel=0.0004)
        b.box((sx * 0.9 if sx < sz else sx - 0.02, 0.005, sz * 0.9 if sz < sx else sz - 0.02), (x + (0.0), 0.0155, z), "RubberBlack", bevel=0.001)
    b.cyl(0.013, 0.010, (-w + 0.040, -0.0005, h / 2), "BlackPlastic", rot=(90, 0, 0), segs=18, bevel=0.001)
    b.box((0.009, 0.026, 0.052), (-w + 0.040, 0.010, h / 2), "BareZinc", rot=(0, 18, 0), bevel=0.001)
    b.box((0.190, 0.0004, 0.120), (-w / 2 + 0.010, 0.0014, 0.262), "PaperOld", rot=(0, -1.5, 0), bevel=0.0)
    m.marker("Label_Door", (-w / 2 + 0.010, 0.0021, 0.262), rot=(0, -1.5, 180), xform=b.xform)
    # A warning from its former life on the outside.
    b.poly([(-w / 2 - 0.045, -0.0016, 0.28), (-w / 2 + 0.045, -0.0016, 0.28), (-w / 2, -0.0016, 0.358)], "WarnYellow")
    b.xform = HOME
    for z in (0.06, h - 0.06):
        b.cyl(0.0050, 0.040, (w / 2 + 0.002, -d - 0.001, z - 0.020), "BareZinc", segs=10)
    # The mains it runs on: a socket under it, with the tap of an old lamp screwed beside it.
    b.xform = Matrix.Translation((0.12, 0, -0.24))
    b.box((0.066, 0.030, 0.066), (0, -0.015, 0), "StripWhite", bevel=0.004, segs=2)
    b.lathe([(0.0270, -0.0005), (0.0285, 0.0012), (0.0265, 0.0020), (0.0225, 0.0010), (0.0205, -0.0085), (0, -0.0085)], "StripWhite", loc=(0, -0.0300, 0), rot=(90, 0, 0), segs=24, side="up")
    b.xform = HOME
    m.marker("Mains", (0.12, -0.0240, -0.24))
    rod(b, [(0.12, -0.007, -0.275), (0.12, -0.007, -0.60), (0.13, -0.007, -0.64), (0.62, -0.007, -0.66)], 0.0040, "StripWhite", bend=0.02, segs=6)
    save(m, "sawmill_wallbox")


def sawmill_converter():
    m = kit.Model("TallnetMC1")
    b = m.root
    w, h, d = 0.070, 0.094, 0.026
    b.box((w, d - 0.002, h - 0.014), (0, -(d - 0.002) / 2, h / 2 + 0.007), "TallnetPlastic", bevel=0.003, segs=2)
    # The sockets are at the bottom edge, looking out into the room like everything else on this wall.
    front = -d
    z = 0.024
    lo, hi = 0.012 - 0.0085, 0.012 + 0.0085
    for a, c in ((-w / 2, lo), (hi, w / 2)):
        b.box((c - a, 0.014, 0.022), ((a + c) / 2, front + 0.007, z), "TallnetPlastic", bevel=0.0)
    kit.socket_frame(b, [0.012], [z], front, "TallnetPlastic", lo, hi, z - 0.011, z + 0.011, 0.014)
    kit.rj45_socket(m, b, 1, 0.012, z, front, tab_up=False)
    b.text("LAN", 0.0040, (0.027, front - 0.0003, z), "PrintLight", bold=True)
    b.text("tallnet", 0.0098, (0, front - 0.0003, 0.078), "PrintLight", bold=True)
    b.text("MC1   ljus / koppar", 0.0040, (0, front - 0.0003, 0.066), "PrintLight")
    for name, x in (("Led_Power", -0.020), ("Front_Fibre", 0.0)):
        led = m.part(name, weighted=False)
        led.box((0.0036, 0.0012, 0.0020), (x, front - 0.0004, 0.052), "LedOff", bevel=0.0)
    b.text("PWR", 0.0032, (-0.020, front - 0.0003, 0.047), "PrintLight")
    b.text("FIBER", 0.0032, (0.0, front - 0.0003, 0.047), "PrintLight")
    # The fibre goes in beside the copper: a blue socket with a hole of 9 by 7.
    b.box((0.0150, 0.0030, 0.0130), (-0.016, front + 0.0004, z), "ConnBlue", bevel=0.0006)
    b.box((0.0098, 0.0008, 0.0078), (-0.016, front - 0.0012, z), "PortCavity", bevel=0.0)
    b.text("FIBER", 0.0036, (-0.016, front - 0.0003, z - 0.0125), "PrintLight", bold=True)
    m.marker("Port_02", (-0.016, front - 0.0012, z))
    m.marker("Cable_Power", (-0.030, -0.010, 0.012), rot=(90, 0, 0))
    save(m, "sawmill_converter")


def sawmill_fibre_plug():
    """As rj45_plug.glb: its mouth end at the origin, the cable away along the marker's own +Z."""
    m = kit.Model("SawmillFibrePlug")
    b = m.root
    b.box((0.0090, 0.022, 0.0074), (0, -0.011, 0), "ConnBlue", bevel=0.0008)
    b.box((0.0050, 0.004, 0.0050), (0, 0.001, 0), "StickerWhite", bevel=0.0004)
    b.box((0.0060, 0.016, 0.0012), (0, -0.012, 0.0046), "ConnBlue", rot=(5, 0, 0), bevel=0.0003)
    b.lathe([(0, 0.0), (0.0032, 0.0), (0.0030, 0.008), (0.0021, 0.022), (0, 0.022)], "ConnBlue", loc=(0, -0.022, 0), rot=(90, 0, 0), segs=12)
    m.marker("Cable_Out", (0, -0.044, 0), rot=(90, 0, 0))
    save(m, "sawmill_fibre_plug")


def sawmill_halfway():
    m = kit.Model("SawmillHalfway")
    b = m.root
    w, h, d = 0.400, 0.440, 0.195
    old = "SawPineGrey"
    # A box of boards with a lid of tin, made by the same man as everything else. Its front is off.
    b.box((w, 0.022, h), (0, -0.011, h / 2), old, bevel=0.002)
    for x in (-w / 2 + 0.011, w / 2 - 0.011):
        upright(b, (0.022, d, h), (x, -d / 2, h / 2), old, bevel=0.002)
    b.box((w, d, 0.022), (0, -d / 2, 0.011), old, bevel=0.002)
    # Drilled for the cable, once from each side and a little too large.
    for s, z in ((-1, 0.362), (1, 0.375)):
        kit.drilled(m, b, (s * (w / 2 - 0.011), -0.0325, z), "x", radius=0.0075)
    b.box((w + 0.090, d + 0.080, 0.0020), (0, -d / 2 - 0.015, h + 0.022), "DoorZinc", rot=(9, 0, 0), bevel=0.0005)
    b.box((w + 0.090, 0.0020, 0.024), (0, -d - 0.054, h - 0.007), "DoorZinc", rot=(9, 0, 0), bevel=0.0005)
    b.box((w, d, 0.018), (0, -d / 2, h - 0.006), old, rot=(9, 0, 0), bevel=0.002)
    # Its lid in front hangs on one hinge down along the wall.
    b.box((0.022, 0.400, 0.330), (-w / 2 - 0.050, -0.036, -0.075), old, rot=(0, 13, 90), bevel=0.002)
    # The heater's socket, grey, with a sprung cover, and the lead that goes to where the loader stands.
    b.box((0.082, 0.048, 0.095), (0.120, -0.046, 0.115), "FibreGrey", bevel=0.005, segs=2)
    # Its cover hangs down on its spring, since something was plugged in.
    b.box((0.066, 0.0060, 0.052), (0.120, -0.0745, 0.044), "FibreGreyDark", rot=(-4, 0, 0), bevel=0.0025, segs=2)
    b.lathe([(0.0195, 0.0), (0.0235, 0.0), (0.0230, 0.0022), (0.0195, 0.0022), (0.0195, 0.0)], "FibreGreyDark", loc=(0.120, -0.0700, 0.118), rot=(90, 0, 0), segs=24)
    b.cyl(0.0195, 0.0004, (0.120, -0.0700, 0.118), "PortCavity", rot=(90, 0, 0), segs=24)
    m.marker("Socket_1", (0.120, -0.0704, 0.118))
    b.box((0.082, 0.048, 0.095), (0.035, -0.046, 0.115), "FibreGrey", bevel=0.005, segs=2)
    b.cyl(0.019, 0.032, (0.035, -0.070, 0.115), "SawOrange", rot=(90, 0, 0), segs=16, bevel=0.003)
    b.tube([(0.035, -0.100, 0.112), (0.034, -0.135, 0.107), (0.032, -0.160, 0.080), (0.030, -0.188, 0.054), (0.028, -0.210, 0.038), (0.026, -0.225, 0.020), (0.025, -0.231, 0.000),
            (0.0245, -0.2335, -0.024), (0.0235, -0.230, -0.055), (0.022, -0.215, -0.110), (0.020, -0.185, -0.190), (0.018, -0.145, -0.300), (0.015, -0.105, -0.460), (0.012, -0.075, -0.700), (0.007, -0.068, -0.950), (-0.004, -0.084, -1.120), (-0.020, -0.112, -1.212),
            # It lies on the sand, which is 1.30 under the box, and its end is lifted by the connector it goes into.
            (-0.044, -0.153, -1.266), (-0.076, -0.210, -1.2900), (-0.112, -0.285, -1.2942), (-0.146, -0.400, -1.2942), (-0.186, -0.560, -1.2942), (-0.222, -0.710, -1.2942), (-0.238, -0.780, -1.2925), (-0.248, -0.822, -1.2888), (-0.2560, -0.8550, -1.2866)],
           0.0052, "SawOrange", segs=8, step=0.02, lead="HeaterLead", ends=("its plug", "its connector on the ground"))
    # The connector for the loader's engine, in rubber, pulled out and left where it fell.
    out = dict(loc=(-0.2553, -0.8521, -1.2866), rot=(90, 0, -13.6))
    b.lathe([(0, 0.0), (0.0066, 0.0), (0.0078, 0.0015), (0.0086, 0.0200), (0.0122, 0.0260), (0.0130, 0.0285), (0.0130, 0.0560), (0.0120, 0.0575), (0.0098, 0.0575), (0.0096, 0.0480)], "BlackPlastic", segs=20, **out)
    b.lathe([(0.0097, 0.0482), (0, 0.0482)], "PortCavity", segs=20, side="up", **out)
    b.box((0.170, 0.0005, 0.050), (0.012, -0.0226, 0.195), "PaperOld", rot=(0, 1, 0), bevel=0.0)
    m.marker("Label_Heater", (0.012, -0.0232, 0.195))
    # The mains comes in from inside the shed.
    rod(b, [(0.120, -0.030, 0.165), (0.120, -0.030, 0.270), (0.130, -0.024, 0.300), (0.150, 0.01, 0.305)], 0.0055, "FibreGreyDark", bend=0.02, segs=8)
    # The cable to the saw house: in on the left, a loop that somebody was wise enough to leave, out on the right.
    loop = m.part("PostLoop", weighted=False)
    points = [(-w / 2 - 0.16, -0.012, 0.395), (-w / 2 - 0.035, -0.0290, 0.366), (-w / 2 + 0.011, -0.0325, 0.362), (-0.150, -0.036, 0.345)]
    cx, cz, r = -0.078, 0.300, 0.082
    for k in range(3 * 12 + 1):
        a = 2.45 - 2 * math.pi * k / 12
        rr = r + 0.004 * math.sin(k * 0.9)
        points.append((cx + rr * math.cos(a), -0.040 - 0.0062 * (k / 12) - 0.003 * math.sin(k), cz + rr * math.sin(a) - 0.010 * (1 - math.sin(a))))
    points += [(0.060, -0.058, 0.362), (0.150, -0.038, 0.373), (w / 2 - 0.011, -0.0325, 0.375), (w / 2 + 0.035, -0.0290, 0.377), (w / 2 + 0.055, -0.0220, 0.380), (w / 2 + 0.090, -0.0150, 0.3835)]
    loop.tube(points, 0.0036, "BlackPlastic", segs=8, lead="PostLoop", ends=("the cable along the wall", "the cable along the wall"))
    # The nail it hangs on. It goes with the loop: a bare nail there looks like a bit of the cable.
    # By themselves, in a part called Tape: they hold the cable, and tests/cable_clear.gd lets such a part touch it.
    tape = m.part("TapeLoop", weighted=False)
    tape.build = lambda _root, build=tape.build: build(bpy.data.objects["PostLoop"])     # under the loop, so that both go when it is cut
    tape.cyl(0.0024, 0.080, (cx + 0.003, 0.0, cz + 0.066), "SawIron", rot=(80, 0, 0), segs=6)
    for a in (0.3, 3.6):
        tape.tube([(cx + 0.082 * math.cos(a) + 0.008 * math.cos(q), -0.050 + 0.014 * math.sin(q), cz - 0.010 + 0.082 * math.sin(a) + 0.008 * math.cos(q) * math.sin(a)) for q in [i * math.pi / 5 for i in range(11)]], 0.0012, "SawIron", segs=5)
    save(m, "sawmill_halfway")


def sawmill_bag(hanging):
    """White plastic gone thin over the corners of what is in it. The handles are pulled long by the weight."""
    m = kit.Model("SawmillBag")
    b = m.root
    rng = random.Random(8 if hanging else 9)
    n, rows = 40, 15
    high = 0.285 if hanging else 0.150
    hx, hy = (0.098, 0.036) if hanging else (0.112, 0.074)
    grid_points = []
    for j in range(rows + 1):
        t = j / rows                       # 0 at the bottom
        z = high * t
        # The switch stands on edge in the bottom: a box down there, and cloth above it.
        square = max(0.0, 1.0 - t / (0.55 if hanging else 0.42))
        width = hx * (1.0 - 0.10 * t) if hanging else hx * (1.0 - 0.42 * t ** 1.5)
        thick = hy * (1.0 - 0.72 * t) if hanging else hy * (1.0 - 0.55 * t)
        if j == 0:
            width, thick = width * 0.93, thick * 0.80
        row = []
        for i in range(n):
            a = 2 * math.pi * i / n
            power = 2.2 + 5.0 * square
            c, s_ = math.cos(a), math.sin(a)
            r = (abs(c) ** power + abs(s_) ** power) ** (-1.0 / power)
            fold = (1.0 - square) * (0.13 * math.sin(a * 5 + 2.1 * t + 0.6) + 0.07 * math.sin(a * 11 - 3.0 * t)) + 0.018 * math.sin(a * 17 + 9 * t)
            row.append((width * r * c * (1 + fold * 0.35), thick * r * s_ * (1 + fold * 1.6), z + 0.010 * t * math.sin(a * 3 + 1.0) + rng.uniform(-0.0012, 0.0012)))
        grid_points.append(row)
    down = -(high + 0.150) if hanging else 0.0
    for j in range(rows):
        for i in range(n):
            q = [grid_points[j][i], grid_points[j][(i + 1) % n], grid_points[j + 1][(i + 1) % n], grid_points[j + 1][i]]
            b.poly([(x, y, z + down) for x, y, z in q], "BagPlastic")
    b.poly([(x, y, z + down) for x, y, z in reversed(grid_points[0])], "BagPlastic")
    top = high + down
    if hanging:
        # Four strands that meet in the hand.
        for x in (-0.062, 0.062):
            for y in (-0.007, 0.007):
                b.tube([(x, y, top - 0.012), (x * 0.80, y, top + 0.050), (x * 0.30, y * 0.8, top + 0.125), (0.0, y * 0.5, top + 0.150)], 0.0042, "BagPlastic", segs=6)
    else:
        for x, lean in ((-0.045, -0.050), (0.040, 0.066)):
            b.tube([(x - 0.020, -0.012, top - 0.010), (x + lean * 0.4, -0.030, top + 0.040), (x + lean, -0.050, top + 0.020), (x + lean * 0.8 + 0.020, -0.046, top - 0.016)], 0.0040, "BagPlastic", segs=6)
    # The name of the shop, printed long ago and rubbed half away.
    for y, rot in ((-1, 0), (1, 180)):
        front = max(abs(p[1]) for p in grid_points[7]) + 0.0016
        b.box((0.082, 0.0004, 0.020), (0, y * front, down + high * 0.47), "BagPrint", bevel=0.0)
        b.box((0.060, 0.0004, 0.0045), (0.004, y * front, down + high * 0.47 - 0.020), "BagPrint", bevel=0.0)
    if not hanging:
        # It lies on the desk, and stays there when the bag is lifted.
        heap(m.part("Drift", weighted=False), 0.10, -0.085, 0, 0.10, 0.07, 0.012, 77)
    save(m, "sawmill_bag" if hanging else "sawmill_bag_down")


def sawmill_drum():
    m = kit.Model("SawmillDrum")
    b = m.root
    r, wide = 0.190, 0.250
    for side in (-1, 1):
        x = side * (wide / 2 - 0.009)
        b.cyl(r, 0.018, (x, 0, r), "SawPly", rot=(0, 90, 0), segs=40, bevel=0.0015)
        for k in range(3):
            a = 2 * math.pi * k / 3 + 0.4
            b.cyl(0.0045, 0.004, (x + side * 0.010, 0.085 * math.cos(a), r + 0.085 * math.sin(a)), "ScrewZinc", rot=(0, 90, 0), segs=6)
        b.cyl(0.021, 0.0008, (x + side * 0.0093, 0, r), "PortCavity", rot=(0, 90, 0), segs=20)
    b.cyl(0.075, wide - 0.036, (0, 0, r), "SawPly", rot=(0, 90, 0), segs=24)
    # Two layers can be seen, wound by a machine, and the last turns by whoever measured it.
    rng = random.Random(150)
    inner = wide / 2 - 0.022
    turns = 20
    for k in range(turns):
        x = -inner + (2 * inner) * k / (turns - 1)
        radius = 0.150 + (0.0085 if 3 < k < 15 else 0.0) + rng.uniform(-0.0012, 0.0012)
        b.tube([(x + 0.004 * math.sin(a + k), radius * math.cos(a), r + radius * math.sin(a)) for a in [2 * math.pi * i / 24 for i in range(25)]], 0.0055, "BlackPlastic", segs=5, smooth=False)
    b.tube([(0.06, -0.158, r), (0.064, -0.176, r - 0.09), (0.072, -0.205, 0.030), (0.10, -0.27, 0.0060), (0.19, -0.30, 0.0060)], 0.0050, "BlackPlastic", segs=8, lead="DrumEnd", ends=("the drum", "cut off"))
    b.box((0.0004, 0.120, 0.070), (wide / 2 + 0.0004, 0.030, r + 0.105), "PaperOld", rot=(12, 0, 0), bevel=0.0)
    m.marker("Label", (wide / 2 + 0.0008, 0.030, r + 0.105), rot=(0, 12, 90))
    save(m, "sawmill_drum")


def sawmill_pc_cabinet():
    """The saw's own computer, in a cupboard from the canteen of a closed ironworks, with a hood of planks."""
    m = kit.Model("SawmillPcCabinet")
    b = m.root
    w, d, h, t = 0.62, 0.52, 0.965, 0.0018
    mat, inside = "SawSteel", "SawSteelDark"
    for x in (-w / 2, w / 2):
        s = 1 if x > 0 else -1
        b.box((t, d, h), (x - s * t / 2, -d / 2, h / 2), mat, bevel=0.0005)
        b.box((t, d - 0.006, h - 0.006), (x - s * t * 1.5, -d / 2 + 0.002, h / 2), inside, bevel=0.0)
        b.box((0.022, t, h), (x - s * 0.011, -d + t / 2, h / 2), mat, bevel=0.0005)
    b.box((w, 0.0015, h), (0, -0.0008, h / 2), inside, bevel=0.0)
    b.box((w, d, 0.050), (0, -d / 2, 0.025), mat, bevel=0.002)
    b.box((w + 0.020, d + 0.030, 0.030), (0, -d / 2 - 0.012, h), "SawPineOiled", bevel=0.005, segs=2)
    b.box((w - 0.05, 0.090, 0.0010), (0, -d + 0.012, h + 0.0154), "SawPineRubbed", bevel=0.0)
    # The door stands open against the wall beside it, with a brick at its foot so that it stays.
    b.xform = Matrix.Translation((-w / 2, -d, 0)) @ Matrix.Rotation(math.radians(-104), 4, "Z")
    b.box((w - 0.004, t, h - 0.070), (w / 2, 0, 0.055 + (h - 0.070) / 2), mat, bevel=0.0005)
    for z in (0.75, 0.79, 0.83):
        b.box((0.24, 0.0016, 0.010), (w / 2, 0.0012, z), "PortCavity", bevel=0.0)
        b.box((0.24, 0.0016, 0.010), (w / 2, -0.0012, z), "PortCavity", bevel=0.0)
    b.box((0.10, 0.0006, 0.14), (0.24, 0.0014, 0.52), "PaperOld", rot=(0, 3, 0), bevel=0.0)
    b.xform = HOME
    # The hood: two sides and a sloping roof, so that what falls slides off.
    for x in (-w / 2 + 0.012, w / 2 - 0.012):
        b.poly([(x, -0.40, h + 0.016), (x, 0.0, h + 0.016), (x, 0.0, h + 0.640), (x, -0.30, h + 0.560), (x, -0.40, h + 0.470)] if x > 0 else [(x, -0.40, h + 0.470), (x, -0.30, h + 0.560), (x, 0.0, h + 0.640), (x, 0.0, h + 0.016), (x, -0.40, h + 0.016)], "SawPly")
        b.poly([(x - 0.010 * (1 if x > 0 else -1), y, z) for y, z in ([(-0.40, h + 0.470), (-0.30, h + 0.560), (0.0, h + 0.640), (0.0, h + 0.016), (-0.40, h + 0.016)] if x > 0 else [(-0.40, h + 0.016), (0.0, h + 0.016), (0.0, h + 0.640), (-0.30, h + 0.560), (-0.40, h + 0.470)])], "SawPly")
        for (y0, z0), (y1, z1) in (((-0.40, 0.016), (-0.40, 0.470)), ((-0.40, 0.470), (-0.30, 0.560))):
            length = math.hypot(y1 - y0, z1 - z0)
            b.box((0.012, 0.0022, length), (x - 0.005 * (1 if x > 0 else -1), (y0 + y1) / 2, h + (z0 + z1) / 2), "SawEnd", rot=(-math.degrees(math.atan2(y1 - y0, z1 - z0)), 0, 0), bevel=0.0)
    b.box((w + 0.036, 0.345, 0.018), (0, -0.166, h + 0.604), "SawPineOld", rot=(14.9, 0, 0), bevel=0.003)
    b.box((w + 0.030, 0.012, 0.050), (0, -0.330, h + 0.545), "SawPineOld", rot=(0, 0.6, 0), bevel=0.002)
    b.box((0.300, 0.0016, 0.036), (0.0, -0.3370, h + 0.546), "LabelTape", rot=(0, 0.6, 0), bevel=0.0005)
    m.marker("Label_Plate", (0.0, -0.3385, h + 0.546), rot=(0, 0.6, 0))
    b.box((w - 0.02, 0.004, 0.62), (0, -0.003, h + 0.316), "SawPly", bevel=0.0)
    # Emergency stop, on its own yellow box: it does stop the saw, and has been hit.
    b.box((0.078, 0.062, 0.078), (w / 2 + 0.041, -0.330, 0.800), "WarnYellow", bevel=0.004, segs=2)
    b.lathe([(0, 0.040), (0.014, 0.039), (0.020, 0.033), (0.020, 0.024), (0.010, 0.020), (0.010, 0.0)], "SawEnamelRed", loc=(w / 2 + 0.041, -0.361, 0.800), rot=(90, 0, 0), segs=22)
    rod(b, [(w / 2 + 0.041, -0.320, 0.840), (w / 2 + 0.041, -0.320, 0.98), (w / 2 + 0.041, -0.02, 1.02), (w / 2 + 0.041, -0.012, 1.86)], 0.0060, "StripWhite", bend=0.03, segs=8)
    # It ends in a box on the wall, so that nobody takes it for the black cable to the office.
    b.box((0.082, 0.040, 0.082), (w / 2 + 0.041, -0.020, 1.90), "StripWhite", bevel=0.005, segs=2)
    for s in (-1, 1):
        b.cyl(0.0032, 0.0016, (w / 2 + 0.041 + s * 0.030, -0.0400, 1.90 + s * 0.030), "SawIron", rot=(90, 0, 0), segs=8)
    scuffs(b, 3, 12, -w / 2 + 0.03, w / 2 - 0.03, 0.005, 0.045, -d - 0.0006)
    # Its power: two sockets inside at the back. What is plugged in there, and the holes the leads go through, are put in
    # by tools/godot/build_sawmill.gd.
    b.box((0.140, 0.030, 0.070), (0.215, -0.0165, 0.300), "StripWhite", bevel=0.004, segs=2)
    for i, x in enumerate((0.182, 0.248)):
        b.lathe([(0.0195, 0.0), (0.0225, 0.0), (0.0222, 0.0020), (0.0195, 0.0020), (0.0195, 0.0)], "StripWhite", loc=(x, -0.0315, 0.300), rot=(90, 0, 0), segs=24)
        b.cyl(0.0195, 0.0004, (x, -0.0315, 0.300), "SocketDark", rot=(90, 0, 0), segs=24)
        m.marker("Socket_%d" % (i + 1), (x, -0.0317, 0.300))
    save(m, "sawmill_pc_cabinet")


def sawmill_strips():
    """Seven strips of plastic toward the saw. Two are cloudy from logs, one is torn off at knee height."""
    m = kit.Model("SawmillStrips")
    b = m.root
    w, h = 1.50, 2.22
    b.box((w + 0.06, 0.045, 0.060), (0, 0.010, h), "SawPineOld", bevel=0.003)
    b.box((w, 0.004, 0.040), (0, -0.016, h - 0.004), "BareZinc", bevel=0.001)
    rng = random.Random(14)
    pitch = w / 7
    for i in range(7):
        x = -w / 2 + pitch * (i + 0.5)
        curtain = m.part("Curtain%d" % (i + 1), weighted=False)     # each by itself: sawmill_room.gd bends them
        wide = pitch + 0.045
        bottom = 0.025 + rng.uniform(0.0, 0.03) if i != 4 else 0.62
        bow = rng.uniform(-0.035, 0.035)
        curl = rng.uniform(0.010, 0.022) * (1 if i % 2 else -1)
        rows = []
        for k in range(21):
            t = k / 20
            z = h - 0.02 - (h - 0.02 - bottom) * t
            jag = 0.05 * math.sin(3.0) if False else 0.0
            rows.append([(x + (u - 0.5) * wide + 0.010 * math.sin(2 * t + i) * t, (0.008 if i % 2 else -0.006) + bow * t * t + curl * (4 * (u - 0.5) ** 2) * (0.4 + 0.6 * t),
                          z + jag + (0.045 * math.sin(7 * u + 1) if (i == 4 and k == 20) else 0.0)) for u in (0, 0.2, 0.4, 0.6, 0.8, 1.0)])
        grid(curtain, rows[::-1], "StripPvcScuffed" if i in (2, 3, 5) else "StripPvc", both=False)
        b.cyl(0.0050, 0.0020, (x - 0.05, -0.018, h - 0.004), "ScrewZinc", rot=(90, 0, 0), segs=8)
        b.cyl(0.0050, 0.0020, (x + 0.05, -0.018, h - 0.006), "ScrewZinc", rot=(90, 0, 0), segs=8)
    save(m, "sawmill_strips")


def sawmill_saw_things():
    m = kit.Model("SawmillSawThings")
    b = m.root

    def at(x, y, z):
        """Room coordinates to this model's: the origin is at (36.2, SAW_FLOOR, -48.1)."""
        return (x - 36.2, -(z + 48.1), y + 0.40)
    # Ear defenders on nails to the right of the door as one comes in, with the sign over them.
    for k, (x, y, mat, tape, lean) in enumerate(((36.62, 1.10, "SawOrange", "SilverTape", 6), (36.86, 1.07, "SawTinGold", None, -11), (37.12, 1.12, "SawOrange", None, 3))):
        px, py, pz = at(x, y, -47.0)
        ear_defenders(b, Matrix.Translation((px, py - 0.052, pz)) @ Matrix.Rotation(math.radians(180 + lean), 4, "Z") @ Matrix.Rotation(math.radians(lean * 0.6), 4, "Y"), mat, tape=tape)
        b.cyl(0.0028, 0.085, (px, py + 0.004, pz - 0.003), "SawIron", rot=(94, 0, 0), segs=6)
    px, py, pz = at(36.86, 1.42, -47.0)
    b.box((0.46, 0.012, 0.23), (px, py - 0.007, pz), "SawPly", rot=(0, 1.0, 0), bevel=0.002)
    m.marker("Label_Ears", (px, py - 0.0138, pz), rot=(0, 1.0, 180))
    # The scraper everybody uses and the push stick nobody does, in the corner by the curtain.
    px, py, pz = at(35.12, -0.40, -49.02)
    b.tube([(px, py, 0.02), (px + 0.06, py + 0.07, 1.50)], 0.0145, "SawPineOld", segs=10, smooth=False)
    b.box((0.42, 0.006, 0.10), (px + 0.02, py - 0.010, 0.055), "SawIron", rot=(12, 0, 30), bevel=0.001)
    # Heaps, where the scraper has left them: against the curtain's foot and the far wall, and under the cupboard's edge.
    ridge(b, at(35.02, 0, -49.12)[:2], at(35.02, 0, -47.1)[:2], 0, 0.20, 0.16, 51)
    ridge(b, at(35.10, 0, -49.20)[:2], at(36.75, 0, -49.20)[:2], 0, 0.22, 0.13, 52)
    heap(b, *at(35.12, 0, -49.05)[:2], 0, 0.46, 0.38, 0.34, 53)
    ridge(b, at(37.38, 0, -49.18)[:2], at(37.38, 0, -48.42)[:2], 0, 0.20, 0.19, 54)
    ridge(b, at(36.50, 0, -47.01)[:2], at(37.36, 0, -47.01)[:2], 0, 0.12, 0.08, 55)
    # A ledge with what a man empties out of his pockets.
    x, y, z = at(37.33, 0.62, -48.82)
    b.box((0.13, 0.52, 0.024), (x, y, z), "SawPineOld", bevel=0.003)
    b.lathe([(0, 0.0), (0.040, 0.0), (0.040, 0.128), (0.0415, 0.130), (0.038, 0.130), (0.036, 0.004), (0, 0.004)], "SawEnamelBlue", loc=(x, y + 0.12, z + 0.012), segs=22)
    rounded(b, (0.085, 0.120, 0.034), (x + 0.004, y - 0.08, z + 0.029), "SawTinRed", rot=(0, 0, 14), r=0.006)
    b.box((0.020, 0.16, 0.006), (x - 0.03, y - 0.19, z + 0.015), "SawPine", rot=(0, 0, 24), bevel=0.001)
    save(m, "sawmill_saw_things")


ALL = {
    "sawmill_printer": sawmill_printer, "sawmill_scale": sawmill_scale, "sawmill_wallbox": sawmill_wallbox,
    "sawmill_bag": lambda: sawmill_bag(True), "sawmill_bag_down": lambda: sawmill_bag(False), "sawmill_drum": sawmill_drum,
    "sawmill_converter": sawmill_converter, "sawmill_fibre_plug": sawmill_fibre_plug, "sawmill_halfway": sawmill_halfway,
    "sawmill_pc_cabinet": sawmill_pc_cabinet, "sawmill_strips": sawmill_strips, "sawmill_saw_things": sawmill_saw_things,
}
for made, function in ALL.items():
    if not ONLY or made in ONLY:
        print("MAKING", made, flush=True)
        function()
print("SAWMILL_GEAR_OK")
