"""The five lots of the evening at Dygnsdata AB, numbers 21 to 25.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_auction_lots.py
ONLY=k24,radio_dish does only those. The materials are written by make_auction.py.

k24.glb                Tallnet K24, 1U, 440 x 285 x 44 mm. A switch one types commands to, from 2002, dearer than the S24V.
                       Its front stands where the S24V has it (y = -0.100) and every Port_NN, Led_NN, Act_NN and Label_Tape is
                       where make_switch.py has it, so that the same game code drives it. It is deeper backwards.
                       Objects: K24, Led_NN and Act_NN (per port), Led_Power, Led_Sys, Led_Mode, Button (MODE, on the front).
                       Markers: Port_01..Port_24, Port_Console and Tab_Console (an RJ45 on the back), Cable_Power (back),
                       Label_Tape (top), Label_Front, Label_Back, Label_Port_Console.
radio_dish.glb         Tallnet L5, one end of a radio link: a flat plate 31 x 31 cm on a clamp for a mast. The origin is in the
                       axis of the mast (standing, up is Z) level with the middle of the plate, and it looks toward -Y.
                       Markers: Port_01 (an RJ45 that looks down, behind a lid of rubber), Tab_01, Look (from the middle of the
                       plate the way it points).
radio_dish_dent.glb    The other one, that has been dropped on a corner.
radio_cables.glb       Two rings of black cable for outdoors with a plug at each end. Origin on the table.
charger_box.glb        A carton of forty chargers. PowerBox_1 and PowerBox_2 are the two that belong to the plates.
rack_server_empty.glb  Bergfors R4, 2U, 440 x 87 x 640 mm. The origin is at the front edge in the middle, on what it stands on.
                       Bay_1..Bay_4 (upper left, upper right, lower left, lower right) come out along -Y. Led_Power is dark.
coffee_machine.glb     Kvart 6, an office machine that grinds. Lamp glows. Markers: Cup (where one stands), Steam.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import make_sawmill as saw  # noqa: E402
import marks  # noqa: E402
from make_auction import HOME, make, save  # noqa: E402
from make_clinic import rod, rounded  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

JACK_W, JACK_H = 0.0117, 0.0105
INK, WHITE = "PrintDark", "PrintLight"
kit.MATERIALS.update({
    "KvartLcd": ("#A9C46A", 0.0, 0.3, 0.85, 1.0),      # the only thing in the house that is switched on
    "LampWarm": ("#FF7A33", 0.0, 0.4, 2.2, 1.0),
    "BeanBrown": ("#2C1A10", 0.0, 0.45, 0.0, 1.0),
})
MAKERS = []


def model(function):
    MAKERS.append(function)
    return function


def facing(part, corners, toward, mat):
    """A flat face that looks in the direction `toward`."""
    a, b, c = (Vector(p) for p in corners[:3])
    part.poly(corners if (b - a).cross(c - a).dot(Vector(toward)) >= 0.0 else corners[::-1], mat)


def light(m, name, x, z, front, w=0.0036, h=0.0020):
    m.part(name, weighted=False).box((w, 0.0012, h), (x, front - 0.0003, z), "LedOff", bevel=0.0)


def scratch(part, points, width, mat="BareZinc"):
    """A scratch through paint: thin at both ends. Points lie on the surface, z up."""
    last = len(points) - 2
    for i, (a, b) in enumerate(zip(points[:-1], points[1:])):
        dx, dy = b[0] - a[0], b[1] - a[1]
        part.box((math.hypot(dx, dy) + 0.0002, width * (0.45 if i in (0, last) else 1.0), 0.00006), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, a[2]), mat,
                 rot=(0, 0, math.degrees(math.atan2(dy, dx))), bevel=0.0)


# ------------------------------------------------------------------------ 21
@model
def k24():
    m = kit.Model("K24")
    b = m.root
    # make_switch.py's numbers for the front.
    w, h, foot, fascia, pitch, deep = 0.440, 0.0444, 0.003, 0.012, 0.014, 0.285
    front, back = -0.100, -0.100 + deep
    steel, plate = "RackSteel", "HandleAlu"
    row_z = (foot + 0.02775, foot + 0.01325)
    lamp_z = (foot + 0.0417, foot + 0.0349)
    x0 = -0.150 + 0.0023 + JACK_W / 2
    columns = [x0 + col * pitch + (0.008 if col >= 6 else 0.0) for col in range(12)]
    blocks = (columns[:6], columns[6:])
    edge = JACK_W / 2 + 0.0023
    # The case, with a hole behind for the console. Behind the front it is one box, in front of the back plate.
    b.box((w, deep - fascia - 0.012, h), (0, front + fascia + (deep - fascia - 0.012) / 2, foot + h / 2), steel, bevel=0.0008)
    for x, y in ((-0.190, -0.072), (0.191, -0.071), (-0.190, 0.160), (0.189, 0.161)):
        b.cyl(0.008, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)
    for lo, hi in ((-w / 2, blocks[0][0] - edge), (blocks[0][-1] + edge, blocks[1][0] - edge), (blocks[1][-1] + edge, w / 2)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), steel, bevel=0.0)
    for block in blocks:
        kit.socket_frame(b, block, row_z, front, steel, block[0] - edge, block[-1] + edge, foot, foot + h, fascia)
    for col, x in enumerate(columns):
        for row in range(2):
            number = col * 2 + row + 1
            kit.rj45_socket(m, b, number, x, row_z[row], front, tab_up=(row == 0), lamp_z=lamp_z[row])
            point = -0.0009 if row == 0 else 0.0009  # up for the upper port, down for the lower
            facing(b, [(x - 0.0009, front - 0.0003, lamp_z[row] + point), (x + 0.0009, front - 0.0003, lamp_z[row] + point), (x, front - 0.0003, lamp_z[row] - point)], (0, -1, 0), WHITE)
            b.text(str(number), 0.0034, (x, front - 0.0003, foot + h - 0.0056 if row == 0 else foot + 0.0040), WHITE)
    # What it cost more for: a strip of brushed aluminium along the foot of the front, bent round both corners.
    b.box((0.0668, 0.0022, h - 0.0010), (-0.1862, front - 0.0009, foot + h / 2), plate, bevel=0.0006)
    y = front - 0.0023
    b.text("tallnet", 0.0110, (-0.2145, y, foot + 0.0318), INK, align="LEFT", bold=True)
    b.box((0.0560, 0.0002, 0.0005), (-0.1865, y + 0.0001, foot + 0.0240), "PrintRed", bevel=0.0)
    b.text("K24", 0.0112, (-0.2145, y, foot + 0.0150), INK, align="LEFT", bold=True)
    b.text("24 x 10/100", 0.0032, (-0.1590, y, foot + 0.0182), INK, align="RIGHT")
    b.text("command line", 0.0032, (-0.1590, y, foot + 0.0128), INK, align="RIGHT")
    m.marker("Label_Front", (-0.1862, y, foot + 0.0062))
    # Right of the ports: three lights and a button in a plate of the same metal.
    b.box((0.0520, 0.0022, h - 0.0010), (0.0650, front - 0.0009, foot + h / 2), plate, bevel=0.0006)
    for name, label, z in (("Led_Power", "PWR", foot + 0.0350), ("Led_Sys", "SYS", foot + 0.0262), ("Led_Mode", "PORT", foot + 0.0174)):
        b.cyl(0.0030, 0.0004, (0.0465, front - 0.0019, z), "BlackPlastic", rot=(90, 0, 0), segs=14)
        light(m, name, 0.0465, z, front - 0.0021, w=0.0034, h=0.0034)
        b.text(label, 0.0036, (0.0510, y, z), INK, align="LEFT", bold=True)
    b.lathe([(0.0062, 0), (0.0082, 0), (0.0080, 0.0012), (0.0062, 0.0012)], "ScrewZinc", (0.0775, front - 0.0019, foot + 0.0262), rot=(90, 0, 0), segs=22)
    button = m.part("Button", weighted=False)
    button.cyl(0.0058, 0.0032, (0.0775, front - 0.0012, foot + 0.0262), "AdapterGrey", rot=(90, 0, 0), segs=20, bevel=0.0008)
    b.text("MODE", 0.0036, (0.0775, y, foot + 0.0386), INK, bold=True)
    b.text("hold to reset", 0.0024, (0.0775, y, foot + 0.0128), INK)
    # A lid over the place for a module nobody ordered, with two screws for fingers.
    b.box((0.108, 0.0016, 0.0330), (0.1555, front - 0.0006, foot + h / 2), "RackSteelNew", bevel=0.0006)
    for x in (0.1068, 0.2042):
        b.cyl(0.0042, 0.0060, (x, front - 0.0012, foot + h / 2), "ScrewZinc", rot=(90, 0, 0), segs=14, bevel=0.0008)
        b.box((0.0066, 0.0003, 0.0010), (x, front - 0.0073, foot + h / 2), "PortCavity", rot=(0, 31 if x < 0.15 else -12, 0), bevel=0.0)
    b.text("MODULE", 0.0030, (0.1555, front - 0.0016, foot + 0.0340), WHITE)
    for i in range(11):
        b.box((0.0052, 0.0003, 0.0022), (0.1230 + 0.0065 * i, front - 0.0015, foot + 0.0150), "PortCavity", bevel=0.0)
    # The ears it was screwed up with, and the paint the screws took with them.
    for side in (-1, 1):
        x = side * (w / 2 + 0.0106)
        b.box((0.0213, 0.002, h), (x, front + 0.001, foot + h / 2), steel, bevel=0.0005)
        b.box((0.002, 0.034, h), (side * (w / 2 + 0.001), front + 0.018, foot + h / 2), steel, bevel=0.0004)
        for dy, dz in ((0.012, 0.012), (0.012, 0.033), (0.027, 0.022)):
            b.cyl(0.0030, 0.0012, (side * (w / 2 + 0.002), front + dy, foot + dz), "ScrewZinc", rot=(0, side * 90, 0), segs=10)
        for z in (0.00635, 0.03810):
            b.cyl(0.0052, 0.0002, (x + side * 0.002, front - 0.0001, foot + z), "BareZinc", rot=(90, 0, 0), segs=12)
            b.cyl(0.0034, 0.0003, (x + side * 0.002, front - 0.0002, foot + z), "PortCavity", rot=(90, 0, 0), segs=12)
        for i in range(17):         # slots for air along the sides
            b.box((0.0003, 0.0030, 0.024), (side * (w / 2 + 0.00005), -0.030 + i * 0.0092, foot + h / 2), "PortCavity", bevel=0.0)

    # The back. x runs the other way for somebody who stands there; TURNED does that.
    turned = Matrix.Translation((0, back - 0.0, 0)) @ Matrix.Rotation(math.pi, 4, "Z")
    b.xform = turned
    cx, cz = 0.060, foot + 0.0200           # the console, seen from behind to the right of the middle
    kit.socket_frame(b, [cx], [cz], 0.0, steel, cx - 0.012, cx + 0.012, foot, foot + h, 0.012)
    for lo, hi in ((-w / 2, cx - 0.012), (cx + 0.012, w / 2)):
        b.box((hi - lo, 0.012, h), ((lo + hi) / 2, 0.006, foot + h / 2), steel, bevel=0.0)
    b.cavity((JACK_W, 0.0115, JACK_H), (cx, 0.00575, cz), "PortCavity")
    b.box((0.0088, 0.008, 0.0006), (cx, 0.006, cz - JACK_H / 2 + 0.0012), "Gold", bevel=0.0)
    for side in (-1, 1):
        b.box((0.00275, 0.003, 0.0021), (cx + side * 0.004475, 0.0016, cz + JACK_H / 2 - 0.00105), "BlackPlastic", bevel=0.0)
    for size, x, z in (((0.0260, 0.0008), cx, cz + 0.0097), ((0.0260, 0.0008), cx, cz - 0.0097), ((0.0008, 0.0202), cx - 0.0130, cz), ((0.0008, 0.0202), cx + 0.0130, cz)):
        b.box((size[0], 0.0003, size[1]), (x, -0.0001, z), "KeyBack", bevel=0.0)          # a frame of yellow round it, so that nobody plugs a network in there
    b.text("CONSOLE", 0.0056, (cx, -0.0003, cz + 0.0142), "KeyBack", bold=True)
    b.text("9600 8N1", 0.0034, (cx, -0.0003, cz - 0.0136), WHITE)
    m.marker("Port_Console", (cx, 0.0, cz - 0.00105), xform=turned)
    m.marker("Tab_Console", (cx, 0.0, cz + JACK_H / 2 - 0.00105), xform=turned)
    m.marker("Label_Port_Console", (cx, -0.0004, cz + 0.0142), xform=turned)
    # Mains, two fans behind bent wire, the type label. No address is printed anywhere on it.
    jx, jz = -0.170, foot + h / 2
    b.box((0.031, 0.002, 0.024), (jx, -0.0005, jz), "BlackPlastic", bevel=0.0005)
    b.box((0.0245, 0.0004, 0.0165), (jx, -0.0015, jz), "PortCavity", bevel=0.0)
    for dx, dz in ((-0.007, -0.002), (0.0, 0.002), (0.007, -0.002)):
        b.box((0.0020, 0.0012, 0.0055), (jx + dx, -0.0020, jz + dz), "ScrewZinc", bevel=0.0)
    m.marker("Cable_Power", (jx, -0.0016, jz), xform=turned)
    for fx in (0.118, 0.164):
        b.cyl(0.0186, 0.0004, (fx, 0.0, jz), "PortCavity", rot=(90, 0, 0), segs=26)
        for r in (0.006, 0.0115, 0.017):
            b.tube([(fx + r * math.cos(k * math.pi / 9), -0.0022, jz + r * math.sin(k * math.pi / 9)) for k in range(19)], 0.0007, "ScrewZinc", segs=4, smooth=False)
        for k in range(2):
            a = math.radians(45 + 90 * k)
            b.tube([(fx - 0.020 * math.cos(a), -0.0014, jz - 0.020 * math.sin(a)), (fx + 0.020 * math.cos(a), -0.0014, jz + 0.020 * math.sin(a))], 0.0007, "ScrewZinc", segs=4, smooth=False)
        b.cyl(0.0050, 0.0010, (fx, -0.0004, jz), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.box((0.0780, 0.0003, 0.0290), (-0.088, -0.0001, foot + 0.0212), "StickerWhite", bevel=0.0)
    for k, line in enumerate(("tallnet K24   24 x 10/100", "S/N TK 0211 0483     rev. C", "100-240V~  50/60Hz  0,8A", "made in Sweden")):
        b.text(line, 0.0036, (-0.1240, -0.0004, foot + 0.0308 - 0.0062 * k), INK, align="LEFT", bold=(k == 0))
    marks.barcode(b, -0.0700, foot + 0.0128, 0.0062, INK, -0.0003, seed=5, bars=13, unit=0.0005)
    m.marker("Label_Back", (-0.088, -0.0004, foot + 0.0212), xform=turned)
    b.cyl(0.0030, 0.0030, (-0.2060, 0.0, foot + 0.0080), "BrassPin", rot=(90, 0, 0), segs=6)       # earth
    b.xform = HOME

    # The top: tape for a name, what the firm stuck on everything it owned, a square where something flat stood on it.
    top = foot + h
    b.box((w + 0.0004, 0.0006, 0.0003), (0, front + fascia + 0.0030, top), "PortCavity", bevel=0.0)
    b.box((0.084, 0.019, 0.0002), (-0.118, -0.058, top + 0.0001), "MaskingTape", rot=(0, 0, 2.5), bevel=0.0)
    m.marker("Label_Tape", (-0.118, -0.058, top + 0.0004), rot=(0, 0, 2.5))
    b.xform = kit._matrix((0.168, -0.060, top + 0.0001), (-90, 0, 4.0))
    b.box((0.050, 0.0002, 0.022), (0, 0, 0), "CalendarBlue", bevel=0.0)
    b.text("DYGNSDATA AB", 0.0046, (0, -0.0003, 0.0052), WHITE, bold=True)
    b.box((0.044, 0.0002, 0.0100), (0, -0.0002, -0.0042), "StickerWhite", bevel=0.0)
    b.text("0017", 0.0080, (-0.0100, -0.0004, -0.0042), INK, bold=True)
    marks.barcode(b, 0.0030, -0.0042, 0.0070, INK, -0.0004, seed=2, bars=9, unit=0.0005)
    b.xform = HOME
    b.box((0.232, 0.182, 0.00005), (0.020, 0.075, top + 0.00002), "RackSteelNew", rot=(0, 0, 1.5), bevel=0.0)
    scratch(b, [(-0.030, -0.075, top + 0.00005), (0.004, -0.071, top + 0.00005), (0.046, -0.073, top + 0.00005), (0.080, -0.0705, top + 0.00005)], 0.0006)
    scratch(b, [(-0.180, 0.120, top + 0.00005), (-0.171, 0.098, top + 0.00005), (-0.166, 0.071, top + 0.00005)], 0.0005)
    scratch(b, [(0.186, 0.030, top + 0.00005), (0.192, 0.062, top + 0.00005), (0.191, 0.085, top + 0.00005)], 0.0005)
    save(m, "k24")


# ------------------------------------------------------------------------ 22
def dish(name, dented):
    m = kit.Model("RadioDishDent" if dented else "RadioDish")
    b = m.root
    half, r, rim_y, back_y = 0.1525, 0.030, -0.128, -0.096
    skin, metal = "FibreGrey", "AucGalv"

    def spot(u, v):
        """A square with round corners."""
        x, z = u * half, v * half
        qx, qz = max(-(half - r), min(half - r, x)), max(-(half - r), min(half - r, z))
        dx, dz = x - qx, z - qz
        far = math.hypot(dx, dz)
        if dx and dz and far > r:
            dx, dz = dx * r / far, dz * r / far
        return qx + dx, qz + dz

    def dent(x, z):
        if not dented:
            return 0.0
        d = math.hypot(x + 0.092, (z + 0.075) * 1.25)
        return 0.017 * max(0.0, 1 - d / 0.062) ** 1.4 - 0.002 * math.exp(-((d - 0.072) / 0.012) ** 2)
    steps = [-1, -0.94, -0.84, -0.68, -0.5, -0.3, -0.1, 0.1, 0.3, 0.5, 0.68, 0.84, 0.94, 1]
    rows = []
    for v in steps:
        row = []
        for u in steps:
            x, z = spot(u, v)
            e = max(abs(u), abs(v))
            y = rim_y - 0.005 * (1 - u ** 4) * (1 - v ** 4) - (0.006 if e < 0.99 else 0.0) + dent(x, z)
            row.append((x, y, z))
        rows.append(row)
    saw.grid(b, rows, skin)
    ring = rows[0] + [r_[-1] for r_ in rows[1:]] + rows[-1][::-1][1:] + [r_[0] for r_ in rows[::-1][1:]]
    middle = [(x, rim_y + 0.004, z) for x, y, z in ring]
    behind = [(x * 0.965, back_y, z * 0.965) for x, y, z in ring]
    saw.grid(b, [ring, middle, behind], skin)
    b.poly([p for p in behind[:-1]][::-1], "FibreGreyDark")
    # A seam round it where the lid is glued on, and the name low on the front.
    b.text("tallnet", 0.0190, (0.050 if dented else -0.128, rim_y - 0.0091, -0.118), "PhoneDark", align="LEFT", bold=True)
    b.text("L5", 0.0150, (0.128, rim_y - 0.0088, 0.120), "PhoneDark", align="RIGHT", bold=True)
    # Behind: ribs in the cast plate, the box with the works, and the type label with an arrow that says what is up.
    for k in range(5):
        b.box((0.26, 0.007, 0.004), (0, back_y + 0.0035, -0.10 + 0.05 * k), "FibreGreyDark", bevel=0.0)
        b.box((0.004, 0.007, 0.26), (-0.10 + 0.05 * k, back_y + 0.0035, 0), "FibreGreyDark", bevel=0.0)
    rounded(b, (0.150, 0.034, 0.190), (0, back_y + 0.017, -0.030), skin, r=0.008, steps=2, cells=1)
    # Seen from behind, x runs the other way.
    b.xform = Matrix.Translation((0, back_y + 0.0342, 0)) @ Matrix.Rotation(math.pi, 4, "Z")
    b.box((0.062, 0.0003, 0.040), (0.040, -0.0001, -0.092), "StickerWhite", bevel=0.0)
    for k, line in enumerate(("tallnet L5   5 GHz", "power: 48V by cable only", "S/N TL 0409 00%d" % (62 if dented else 61))):
        b.text(line, 0.0042, (0.012, -0.0004, -0.079 - 0.0075 * k), INK, align="LEFT", bold=(k == 0))
    b.text("UP", 0.0090, (-0.052, -0.0003, 0.040), "PhoneDark", bold=True)
    b.poly([(-0.058, -0.0003, 0.047), (-0.046, -0.0003, 0.047), (-0.052, -0.0003, 0.057)], "PhoneDark")
    b.xform = HOME
    # The socket looks down at the lower edge of the box: a gland of black plastic with a lid of rubber on a strap.
    zz = -0.125
    down = Matrix.Translation((0, back_y + 0.017, zz)) @ Matrix.Rotation(math.radians(90), 4, "X")       # its -Y is down
    b.xform = down
    b.lathe([(0.0090, 0.0), (0.0135, 0.0), (0.0135, 0.014), (0.0115, 0.016), (0.0090, 0.016), (0.0090, 0.0)], "BlackPlastic", loc=(0, 0.016, 0), rot=(90, 0, 0), segs=20)
    b.box((0.0185, 0.0015, 0.0185), (0, 0.0105, 0), "BlackPlastic", bevel=0.0)
    b.cavity((JACK_W, 0.010, JACK_H), (0, 0.0145, 0), "PortCavity")
    b.box((JACK_W, 0.0002, JACK_H), (0, 0.0096, 0), "PortCavity", bevel=0.0)
    b.box((0.0088, 0.0006, 0.0010), (0, 0.0092, -0.0036), "Gold", bevel=0.0)
    m.marker("Port_01", (0, 0.0090, 0), xform=down)
    m.marker("Tab_01", (0, 0.0090, 0.0048), xform=down)
    b.xform = HOME
    b.tube([(0.013, back_y + 0.017, zz - 0.010), (0.024, back_y + 0.020, zz - 0.012), (0.034, back_y + 0.024, zz - 0.022)], 0.0016, "RubberBlack", segs=6)
    b.cyl(0.0125, 0.010, (0.040, back_y + 0.026, zz - 0.034), "RubberBlack", rot=(28, 20, 0), segs=16, bevel=0.003)
    # The bracket: an L that tilts, with degrees cut into it, and two irons round the mast (45 mm).
    for s in (-1, 1):
        b.box((0.004, 0.092, 0.070), (s * 0.044, back_y + 0.076, 0.030), metal, bevel=0.001)
        b.cyl(0.0075, 0.006, (s * 0.046, back_y + 0.056, 0.030), "ScrewZinc", rot=(0, 90 * s, 0), segs=6)
        b.cyl(0.0050, 0.012, (s * 0.046, back_y + 0.056, 0.030), "BareZinc", rot=(0, 90 * s, 0), segs=10)
        b.cyl(0.0060, 0.005, (s * 0.046, back_y + 0.090, 0.050), "ScrewZinc", rot=(0, 90 * s, 0), segs=6)
        for k in range(7):
            b.box((0.0004, 0.0010, 0.008 if k % 3 == 0 else 0.005), (s * 0.0462, back_y + 0.070 + 0.0045 * k, 0.061 - 0.0010 * abs(k - 3)), "PrintDark", rot=((k - 3) * -8, 0, 0), bevel=0.0)
    b.box((0.092, 0.004, 0.070), (0, back_y + 0.036, 0.030), metal, bevel=0.001)
    b.box((0.110, 0.005, 0.086), (0, -0.028, 0.030), metal, bevel=0.001)
    for s in (-1, 1):       # teeth that hold on to the pipe
        b.box((0.030, 0.016, 0.004), (0, -0.0220, 0.030 + s * 0.030), metal, bevel=0.0)
        z = 0.030 + s * 0.024
        rod(b, [(-0.0300, -0.036, z), (-0.0300, 0.000, z), (-0.0212, 0.0212, z), (0.0, 0.0300, z), (0.0212, 0.0212, z), (0.0300, 0.000, z), (0.0300, -0.036, z)], 0.0036, "BareZinc", bend=0.012, segs=8)
        for q in (-1, 1):
            b.cyl(0.0068, 0.0055, (q * 0.030, -0.0305, z), "ScrewZinc", rot=(90, 0, 0), segs=6)
    if not dented:       # a bit of the old mast's paint is still in the clamp of one
        b.box((0.012, 0.003, 0.010), (0.004, -0.0135, 0.061), "FaluRed", bevel=0.001)
    m.marker("Look", (0, rim_y - 0.02, 0))
    save(m, name)


@model
def radio_dish():
    dish("radio_dish", False)


@model
def radio_dish_dent():
    dish("radio_dish_dent", True)


def plug_end(b, tip, way, mat="ClearPlastic"):
    """An RJ45 plug on the end of a lead that points along `way`, flat on a table."""
    a = math.degrees(math.atan2(way[1], way[0]))
    b.xform = kit._matrix(tip, (0, 0, a - 90))
    b.box((0.0115, 0.0215, 0.0082), (0, 0.0108, 0), mat, bevel=0.0008)
    b.box((0.0062, 0.0170, 0.0012), (0, 0.0100, 0.0062), mat, rot=(9, 0, 0), bevel=0.0)
    b.box((0.0090, 0.0060, 0.0005), (0, 0.0190, -0.0040), "Gold", bevel=0.0)
    b.xform = HOME


@model
def radio_cables():
    m = kit.Model("RadioCables")
    b = m.root
    rng = random.Random(9)
    for cx, cy, r, loops, z0 in ((-0.085, 0.01, 0.112, 7, 0.0040), (0.098, -0.035, 0.098, 5, 0.0040)):
        points = []
        per = 22
        for k in range(loops * per):
            a = 2 * math.pi * k / per
            layer, side = k // per % 3, k // per // 3
            rr = r + 0.0075 * (layer - 1) + 0.0035 * math.sin(3 * a + loops) + rng.uniform(-0.0008, 0.0008)
            points.append((cx + rr * math.cos(a), cy + rr * math.sin(a) * 0.94, z0 + 0.0068 * side + 0.0050 * (layer == 1) + 0.0012 * math.sin(2 * a + side)))
        # The inner end goes over the ring and out, the outer one lies beside it.
        s = 1 if cx < 0 else -1
        start = [(cx + 0.020 * s, cy - 0.045, 0.0032), (cx + 0.055 * s, cy - 0.030, 0.0060), (cx + r * 0.86, cy - 0.03, 0.012)] if cx < 0 else [(cx - 0.03, cy + 0.02, 0.0032), (cx + 0.02, cy + 0.045, 0.006), (cx + r * 0.80, cy + 0.030, 0.010)]
        last = points[-1]
        end = [(last[0] + 0.004, last[1] + 0.05, 0.010), (cx + r * 0.75, cy + r * 1.15, 0.0034), (cx + 0.01, cy + r * 1.42, 0.0032)]
        b.tube(start + points + end, 0.0031, "RubberBlack", segs=6, step=0.03)
        plug_end(b, start[0], (start[0][0] - start[1][0], start[0][1] - start[1][1]))
        plug_end(b, end[-1], (end[-1][0] - end[-2][0], end[-1][1] - end[-2][1]))
        for a in (0.9, 3.6):        # tape round it in two places
            x, y = cx + r * math.cos(a), cy + r * 0.94 * math.sin(a)
            high = 0.012 + 0.0068 * ((loops - 1) // 3)
            b.box((0.030, 0.020, high), (x, y, high / 2), "AdapterGrey" if cx < 0 else "PrintRed", rot=(0, 0, math.degrees(a)), bevel=0.003, segs=2)
    save(m, "radio_cables")


# ------------------------------------------------------------------------ 23
def power_box(p, at, rot):
    """What gives the plate on the roof its power: network in, network and 48 volts out."""
    p.xform = kit._matrix(at, rot)
    p.box((0.092, 0.050, 0.030), (0, 0, 0), "BlackPlastic", bevel=0.003, segs=2)
    p.xform = p.xform @ Matrix.Translation((0, 0, 0.0152)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    p.box((0.074, 0.0003, 0.036), (0, 0, 0), "StickerWhite", bevel=0.0)
    p.text("tallnet L5", 0.0100, (0, -0.0003, 0.0085), INK, bold=True)
    p.text("48V to radio", 0.0068, (0, -0.0003, -0.0015), INK)
    p.poly([(-0.030, -0.0003, -0.0125), (0.020, -0.0003, -0.0125), (0.020, -0.0003, -0.0095), (-0.030, -0.0003, -0.0095)], "PrintRed")
    p.poly([(0.020, -0.0003, -0.0155), (0.030, -0.0003, -0.0110), (0.020, -0.0003, -0.0065)], "PrintRed")
    p.xform = kit._matrix(at, rot)
    for x, side in ((0.0462, 1), (-0.0462, -1)):
        p.box((0.0006, 0.0125, 0.0110), (x, 0.004, -0.002), "PortCavity", bevel=0.0)
    p.xform = HOME


@model
def charger_box():
    m = kit.Model("ChargerBox")
    b = m.root
    w, d, h, t = 0.44, 0.32, 0.21, 0.004
    for s in (-1, 1):
        b.box((w, t, h), (0, s * (d / 2 - t / 2), h / 2), "Cardboard", bevel=0.0)
        b.box((t, d - 2 * t, h), (s * (w / 2 - t / 2), 0, h / 2), "Cardboard", bevel=0.0)
    # Flaps: two hang out, one is folded in under the things, one is torn off.
    b.xform = kit._matrix((0, -d / 2, h), (146, 0, 0))
    b.box((w - 0.004, t, 0.155), (0, 0, 0.0775), "Cardboard", bevel=0.0)
    b.text("LADDARE M.M.", 0.040, (-0.03, t / 2 + 0.0005, 0.088), INK, rot=(180, 0, 0), bold=True)      # on the flap, so that it is read when it is open
    b.xform = kit._matrix((w / 2, 0, h), (0, 131, 0))
    b.box((t, d - 0.006, 0.155), (0, 0, 0.0775), "Cardboard", bevel=0.0)
    b.xform = HOME
    b.box((w - 0.006, 0.0055, 0.004), (0, d / 2 - t / 2, h + 0.001), "CardboardDark", bevel=0.0)
    b.box((w - 2 * t, d - 2 * t, 0.002), (0, 0, 0.062), "BlackPlastic", bevel=0.0)
    rng = random.Random(40)
    kinds = (("BlackPlastic", "BlackPlastic"), ("AdapterGrey", "BlackPlastic"), ("CasePlastic", "FibreGrey"), ("PhoneGrey", "PhoneGrey"), ("AucDark", "AucDark"), ("StripWhite", "CordWhite"))
    boxes = []

    def lead(start, mat, turns, high):
        """The lead of a charger, wound twice round nothing and stuffed down."""
        x, y, z = start
        a = rng.uniform(0, 6.28)
        r = rng.uniform(0.028, 0.050)
        cx, cy = max(-0.15, min(0.15, x + rng.uniform(-0.05, 0.05))), max(-0.095, min(0.095, y + rng.uniform(-0.05, 0.05)))
        points = [start]
        for k in range(turns * 8):
            q = a + 2 * math.pi * k / 8
            points.append((cx + r * math.cos(q) * 1.15, cy + r * math.sin(q), high + 0.006 * math.sin(2 * q + a) + 0.0022 * (k // 8)))
        points.append((cx + 0.02, cy - 0.02, high - 0.03))
        b.tube(points, rng.choice((0.0016, 0.0021, 0.0024)), mat, segs=5, step=0.03)
    # Three layers. Only the uppermost has its leads in the light; what is under it is only cases.
    spots = [(-0.17 + 0.068 * i + rng.uniform(-0.012, 0.012), -0.115 + 0.076 * j + rng.uniform(-0.010, 0.010), layer) for layer in range(2) for j in range(4) for i in range(6)]
    rng.shuffle(spots)
    for k, (x, y, layer) in enumerate(spots[:38]):
        mat, cord = kinds[rng.randrange(len(kinds))]
        z = 0.092 + 0.052 * layer + rng.uniform(-0.010, 0.012)
        size = rng.choice(((0.048, 0.066, 0.036), (0.042, 0.052, 0.040), (0.056, 0.082, 0.032), (0.038, 0.074, 0.026), (0.050, 0.050, 0.044)))
        rot = (rng.uniform(-35, 35), rng.uniform(-35, 35), rng.uniform(0, 180))
        x, y = max(-0.170, min(0.170, x)), max(-0.112, min(0.112, y))
        b.xform = kit._matrix((x, y, z), rot)
        b.box(size, (0, 0, 0), mat, bevel=0.005)
        if layer:
            if k % 3:        # two pins and a label
                for s in (-1, 1):
                    b.cyl(0.0021, 0.018, (s * 0.0093, size[1] * 0.18, size[2] / 2), "ScrewZinc", segs=7)
                    b.cyl(0.0026, 0.009, (s * 0.0093, size[1] * 0.18, size[2] / 2), "BlackPlastic", segs=7)
            else:
                b.box((size[0] * 0.72, size[1] * 0.62, 0.0003), (0, 0, size[2] / 2), "SilverPlastic" if k % 2 else "StickerWhite", bevel=0.0)
                for q in range(4):
                    b.box((size[0] * (0.55 - 0.1 * (q % 2)), 0.0016, 0.0001), (0, size[1] * (0.18 - 0.11 * q), size[2] / 2 + 0.0002), INK, bevel=0.0)
        b.xform = HOME
        if layer and len(boxes) < 13:
            boxes.append(k)
            lead((x, y, z), cord, 1 + k % 2, 0.176 + 0.014 * rng.random())
    # Three that hang over the edge, with their plugs.
    for x, y, fall, mat in ((-0.12, -0.150, 0.13, "BlackPlastic"), (0.06, -0.152, 0.075, "CordWhite"), (0.206, 0.05, 0.10, "AucDark")):
        if y < -0.1:
            points = [(x + 0.03, y + 0.09, 0.180), (x, y + 0.03, 0.212), *[(x + 0.004 * k, -d / 2 - 0.010 - 0.69 * drop, h - drop) for k, drop in enumerate((0.012, 0.028 + fall * 0.3, 0.028 + fall * 0.65, 0.028 + fall))]]      # over the flap
        else:
            points = [(x - 0.09, y - 0.03, 0.180), (x - 0.02, y, 0.214), (w / 2 + 0.040, y + 0.01, h - 0.030), (w / 2 + 0.060, y + 0.015, h - 0.10), (w / 2 + 0.052, y + 0.02, h - 0.04 - fall)]
        b.tube(points, 0.0021, mat, segs=6, step=0.02)
        tip = points[-1]
        b.cyl(0.0048, 0.024, (tip[0], tip[1], tip[2] - 0.022), "BlackPlastic", segs=10, bevel=0.001)
        b.cyl(0.0027, 0.0095, (tip[0], tip[1], tip[2] - 0.031), "ScrewZinc", segs=10)
    # The two that matter lie among the others, one with its face up and one half under.
    one, two = m.part("PowerBox_1"), m.part("PowerBox_2")
    power_box(one, (-0.075, -0.035, 0.193), (9, -7, 17))
    power_box(two, (0.095, 0.040, 0.186), (-16, 13, -38))
    one.tube([(-0.031, -0.020, 0.198), (0.010, 0.004, 0.206), (0.030, 0.050, 0.200), (0.000, 0.085, 0.185)], 0.0026, "BlackPlastic", segs=6, step=0.02)
    save(m, "charger_box")


# ------------------------------------------------------------------------ 24
@model
def rack_server_empty():
    m = kit.Model("RackServerEmpty")
    b = m.root
    w, h, deep = 0.440, 0.0865, 0.640
    shell, face, ink = "ServerShell", "AucRack", "PrintLight"
    bw, bh = 0.1085, 0.0375                              # a hole for a disk in its tray
    bx, bz = (-0.1440, -0.0320), (0.0585, 0.0195)         # middles of the holes: columns, rows
    # The case in four sheets, because the bays are holes that go in.
    b.box((w, deep - 0.002, 0.0012), (0, deep / 2 + 0.002, 0.0008), shell, bevel=0.0)
    b.box((w, deep - 0.030, 0.0012), (0, deep / 2 + 0.016, h - 0.0008), shell, bevel=0.0005)
    b.box((w, 0.030, 0.0012), (0, 0.016, h - 0.0010), shell, bevel=0.0)
    for s in (-1, 1):
        b.box((0.0012, deep - 0.002, h - 0.001), (s * (w / 2 - 0.0006), deep / 2 + 0.002, h / 2), shell, bevel=0.0)
        b.box((0.0006, deep - 0.09, 0.010), (s * (w / 2 + 0.0003), deep / 2, h * 0.52), "AucGalv", bevel=0.0)       # the rail's other half
    b.box((w, 0.0012, h - 0.001), (0, deep, h / 2), shell, bevel=0.0)
    # Its face: everything that is not a bay.
    xs = [-w / 2, bx[0] - bw / 2, bx[0] + bw / 2, bx[1] - bw / 2, bx[1] + bw / 2, w / 2]
    zs = [0.0005, bz[1] - bh / 2, bz[1] + bh / 2, bz[0] - bh / 2, bz[0] + bh / 2, h - 0.0005]
    for i in range(5):
        for j in range(5):
            if i in (1, 3) and j in (1, 3):
                continue
            if xs[i + 1] - xs[i] > 1e-4 and zs[j + 1] - zs[j] > 1e-4:
                b.box((xs[i + 1] - xs[i], 0.010, zs[j + 1] - zs[j]), ((xs[i] + xs[i + 1]) / 2, 0.005, (zs[j] + zs[j + 1]) / 2), face, bevel=0.0)
    for n, (cx, cz) in enumerate(((bx[0], bz[0]), (bx[1], bz[0]), (bx[0], bz[1]), (bx[1], bz[1]))):
        b.cavity((bw, 0.190, bh), (cx, 0.095, cz), "ServerCage")
        for s in (-1, 1):
            b.box((0.003, 0.17, 0.002), (cx + s * (bw / 2 - 0.0015), 0.095, cz - 0.010), "BareZinc", bevel=0.0)
        b.box((0.040, 0.002, 0.0060), (cx - 0.02, 0.187, cz), "ConnGreen", bevel=0.0)                 # the socket nobody sits in
        b.box((0.034, 0.003, 0.0034), (cx - 0.02, 0.1855, cz), "PortCavity", bevel=0.0)
        # The tray: a face with a grid, a lever that has a red catch, and behind it three rails round nothing.
        t = m.part("Bay_%d" % (n + 1))
        t.box((bw - 0.0012, 0.004, bh - 0.0012), (cx, -0.0015, cz), "ServerBezel", bevel=0.0012)
        for r in range(4):
            for q in range(9):
                t.box((0.0056, 0.0003, 0.0040), (cx - 0.0330 + 0.0074 * q, -0.0036, cz - 0.0090 + 0.0060 * r), "PortCavity", bevel=0.0)
        t.box((0.0700, 0.0060, 0.0065), (cx - 0.0060, -0.0068, cz + bh / 2 - 0.0060), "ServerBlank", bevel=0.0015)
        t.box((0.0110, 0.0075, 0.0110), (cx + 0.0360, -0.0060, cz + bh / 2 - 0.0082), "ServerTouch", bevel=0.0015)
        t.text(str(n), 0.0070, (cx + 0.0450, -0.0037, cz - 0.0105), INK, bold=True)
        for z, q in ((cz - 0.0060, 0), (cz + 0.0015, 1)):
            t.box((0.0026, 0.0010, 0.0026), (cx + 0.0450, -0.0038, z + 0.004), "LedOff", bevel=0.0)
        for s in (-1, 1):
            t.box((0.0012, 0.150, 0.0230), (cx + s * (bw / 2 - 0.0036), 0.0755, cz - 0.0020), "BareZinc", bevel=0.0)
            for y in (0.030, 0.090, 0.130):
                t.cyl(0.0022, 0.0004, (cx + s * (bw / 2 - 0.0042), y, cz - 0.0070), "PortCavity", rot=(0, -90 * s, 0), segs=8)
        t.box((bw - 0.0084, 0.0012, 0.0230), (cx, 0.1505, cz - 0.0020), "BareZinc", bevel=0.0)
        t.box((bw - 0.0084, 0.0140, 0.0010), (cx, 0.0070, cz - 0.0135), "BareZinc", bevel=0.0)
    # To the right: a slot for discs, the button, lights that are out, and the maker's hill with water.
    b.box((0.132, 0.0020, 0.0140), (0.1200, -0.0004, 0.0690), "ServerBlank", bevel=0.0006)
    b.box((0.126, 0.0004, 0.0010), (0.1200, -0.0016, 0.0660), "PortCavity", bevel=0.0)
    b.box((0.0090, 0.0010, 0.0032), (0.1760, -0.0018, 0.0720), "ServerBezel", bevel=0.0)
    b.cyl(0.0068, 0.0026, (0.0640, 0.0, 0.0420), "ServerBezel", rot=(90, 0, 0), segs=20, bevel=0.0008)
    light(m, "Led_Power", 0.0640, 0.0530, 0.0, w=0.0030, h=0.0024)
    light(m, "Led_Disk", 0.0730, 0.0530, 0.0, w=0.0030, h=0.0024)
    marks.bergfors(b, 0.0960, 0.0440, 0.0110, ink, -0.0004)
    b.text("R4", 0.0100, (0.1860, -0.0003, 0.0420), ink, align="RIGHT", bold=True)
    for r in range(3):
        for q in range(19):
            b.box((0.0044, 0.0003, 0.0046), (0.0600 + 0.0066 * q + 0.0033 * (r % 2), -0.0001, 0.0110 + 0.0068 * r), "PortCavity", bevel=0.0)
    # Ears with a handle each, and the screws still in one of them.
    for s in (-1, 1):
        x = s * (w / 2 + 0.0110)
        b.box((0.0230, 0.0030, h - 0.001), (x, 0.0015, h / 2), face, bevel=0.0006)
        rod(b, [(x, 0.000, 0.0165), (x, -0.030, 0.0165), (x, -0.030, h - 0.0165), (x, 0.000, h - 0.0165)], 0.0042, "HandleAlu", bend=0.010, segs=10)
        for z in (0.0065, h - 0.0065):
            if s < 0:
                b.cyl(0.0045, 0.0032, (x + 0.004 * s, -0.0002, z), "ScrewZinc", rot=(90, 0, 0), segs=12)
            else:
                b.cyl(0.0034, 0.0003, (x + 0.004 * s, -0.0002, z), "PortCavity", rot=(90, 0, 0), segs=12)
    # On the lid: the maker's drawing of what is where, and the firm's own number.
    b.xform = kit._matrix((-0.02, 0.36, h + 0.0001), (-90, 0, 0))
    b.box((0.180, 0.0002, 0.110), (0, 0, 0), "SilverPlastic", bevel=0.0)
    for x, z, q, r in ((-0.045, 0.012, 0.060, 0.050), (0.040, 0.022, 0.070, 0.030), (0.040, -0.024, 0.070, 0.040), (-0.045, -0.036, 0.060, 0.016)):
        for k in range(2):
            b.box((q, 0.0001, 0.0008), (x, -0.0002, z + (k - 0.5) * r), INK, bevel=0.0)
            b.box((0.0008, 0.0001, r), (x + (k - 0.5) * q, -0.0002, z), INK, bevel=0.0)
    b.xform = kit._matrix((0.165, 0.050, h + 0.0001), (-90, 0, -5))
    b.box((0.050, 0.0002, 0.022), (0, 0, 0), "CalendarBlue", bevel=0.0)
    b.text("DYGNSDATA AB", 0.0046, (0, -0.0003, 0.0052), ink, bold=True)
    b.box((0.044, 0.0002, 0.0100), (0, -0.0002, -0.0042), "StickerWhite", bevel=0.0)
    b.text("0004", 0.0080, (-0.0100, -0.0004, -0.0042), INK, bold=True)
    b.xform = HOME
    save(m, "rack_server_empty")


# ------------------------------------------------------------------------ 25
@model
def coffee_machine():
    m = kit.Model("CoffeeMachine")
    b = m.root
    w, d, h = 0.330, 0.440, 0.520
    dark, front = "AucDark", -d / 2
    # The body is a C: a foot with the grid, a back, and the head that hangs over the cup.
    rounded(b, (w, d, 0.060), (0, 0, 0.036), dark, r=0.012, steps=2, cells=1)
    rounded(b, (w, 0.285, 0.300), (0, 0.0775, 0.205), dark, r=0.010, steps=2, cells=1)
    rounded(b, (w, d - 0.030, 0.185), (0, 0.015, h - 0.0925), dark, r=0.016, steps=3, cells=1)
    for x, y in ((-0.13, -0.18), (0.13, -0.18), (-0.13, 0.18), (0.13, 0.18)):
        b.cyl(0.016, 0.010, (x, y, 0), "RubberBlack", segs=12)
    # The plate in front, cream when it was new, slopes toward whoever pushes the buttons.
    f = front + 0.030
    b.xform = kit._matrix((0, f - 0.001, h - 0.093), (-7, 0, 0))
    b.box((w - 0.026, 0.010, 0.150), (0, -0.004, 0), "MakerCream", bevel=0.004, segs=2)
    y = -0.0093
    b.text("kvart", 0.026, (-0.133, y, 0.053), "MakerBrown", align="LEFT", bold=True)
    b.text("6", 0.026, (-0.050, y, 0.053), "PrintRed", align="LEFT", bold=True)
    b.box((0.082, 0.002, 0.028), (0.090, y + 0.0004, 0.050), "KvartLcd", bevel=0.001)
    b.text("KLAR", 0.0125, (0.090, y - 0.0008, 0.050), "PrintDark", bold=True)
    names = ("kaffe", "stark", "mugg", "kanna", "mjölk", "vatten")
    for k in range(6):
        x, z = -0.105 + 0.105 * (k % 3), 0.006 - 0.040 * (k // 3)
        worn = k == 0
        b.box((0.078, 0.0060, 0.0240), (x, y - 0.0010, z), "PhoneGrey" if not worn else "MugStone", bevel=0.003, segs=2)
        if not worn:                                      # the first has no letters left
            b.text(names[k], 0.0098, (x, y - 0.0044, z), "PrintDark")
    # "Hold it in" on tape, over the button that needs it.
    b.box((0.074, 0.0003, 0.0120), (-0.105, y - 0.0002, 0.0265), "MaskingTape", rot=(0, 1.5, 0), bevel=0.0)
    b.text("håll in länge", 0.0092, (-0.105, y - 0.0006, 0.0262), "PenBlue", rot=(0, 1.5, 0))
    b.xform = HOME
    lamp = m.part("Lamp", weighted=False)
    lamp.xform = kit._matrix((0, f - 0.001, h - 0.093), (-7, 0, 0))
    lamp.box((0.0090, 0.0026, 0.0060), (0.0300, y - 0.0004, 0.050), "LampWarm", bevel=0.001)
    # The spout with its two holes, brown with what has dried on it, and the grid under it.
    b.box((0.090, 0.070, 0.050), (0, front + 0.085, h - 0.205), "BlackPlastic", bevel=0.008, segs=2)
    for s in (-1, 1):
        b.cyl(0.0085, 0.022, (s * 0.021, front + 0.080, h - 0.250), "BlackPlastic", segs=14, bevel=0.002)
        b.cyl(0.0050, 0.0006, (s * 0.021, front + 0.080, h - 0.2504), "BeanBrown", segs=10)
    b.box((0.210, 0.130, 0.0030), (0, front + 0.078, 0.0665), "PortCavity", bevel=0.0)
    for k in range(17):
        b.box((0.0040, 0.126, 0.0040), (-0.096 + 0.012 * k, front + 0.078, 0.0690), "HandleAlu", bevel=0.0008)
    for k in range(2):
        b.box((0.206, 0.0040, 0.0036), (0, front + 0.030 + 0.096 * k, 0.0680), "HandleAlu", bevel=0.0)
    for x, yy, r in ((0.030, 0.075, 0.010), (-0.022, 0.082, 0.007), (0.012, 0.100, 0.004)):
        b.cyl(r, 0.0004, (x, front + yy, 0.0711), "Coffee", segs=12)
    # Splashes on the back wall behind the cup.
    rng = random.Random(33)
    for _ in range(12):
        b.cyl(rng.uniform(0.0008, 0.0024), 0.0002, (rng.uniform(-0.06, 0.06), -0.0652, rng.uniform(0.09, 0.19)), "BeanBrown", rot=(90, 0, 0), segs=7)
    # On top: the beans in a box of smoky plastic, the lid ajar, and a warm place for cups with a pile of brown ones.
    b.box((0.150, 0.180, 0.070), (-0.070, 0.090, h + 0.034), "PotGlass", bevel=0.006, segs=2)
    b.box((0.138, 0.168, 0.030), (-0.070, 0.090, h + 0.016), "BeanBrown", bevel=0.004)
    for _ in range(60):
        b.lathe([(0, -0.0050), (0.0034, -0.002), (0.0034, 0.002), (0, 0.0050)], "BeanBrown" if rng.random() < 0.6 else "MakerBrown", loc=(-0.070 + rng.uniform(-0.062, 0.062), 0.090 + rng.uniform(-0.077, 0.077), h + 0.033 + rng.uniform(0, 0.003)), rot=(90, rng.uniform(0, 90), rng.uniform(0, 180)), segs=6)
    b.box((0.156, 0.186, 0.008), (-0.066, 0.094, h + 0.074), dark, rot=(0, 2.5, 4), bevel=0.003)
    for k in range(9):
        b.lathe([(0.0225, 0.0), (0.0345, 0.066), (0.0360, 0.068), (0.0350, 0.070), (0.0335, 0.067), (0.0215, 0.002)], "PlateBrown", loc=(0.092 + 0.0006 * k, 0.050, h + 0.002 + 0.0085 * k), segs=20)
    b.lathe([(0, 0.0), (0.0225, 0.0)], "PlateBrown", loc=(0.092, 0.050, h + 0.002), segs=20, side="up")
    # The drawer for the grounds is not quite shut, and the lead goes out behind.
    b.box((0.150, 0.012, 0.100), (0.0, -0.0730, 0.130), dark, bevel=0.003)
    b.box((0.050, 0.010, 0.012), (0.0, -0.0820, 0.150), "PhoneGrey", bevel=0.003)
    b.tube([(0.10, d / 2 - 0.004, 0.050), (0.105, d / 2 + 0.018, 0.040), (0.118, d / 2 + 0.022, 0.010), (0.150, d / 2 + 0.016, 0.0042), (0.230, d / 2 + 0.010, 0.0042)], 0.0040, "RubberBlack", segs=7, step=0.02)
    m.marker("Cup", (0, front + 0.078, 0.0710))
    m.marker("Steam", (0, front + 0.080, 0.150))
    save(m, "coffee_machine")


if __name__ == "__main__":
    make(MAKERS)
    print("AUCTION_LOTS_OK")
