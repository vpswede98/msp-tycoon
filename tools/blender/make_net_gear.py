"""The gear for two networks, and the parcels it comes in. Exports four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_net_gear.py

switch_v.glb       Tallnet S24V, 1U, 440 x 200 x 44 mm, a switch that can be told things. It
                   takes the place of switch.glb with the cables still in it, so every
                   Port_NN and Label_Tape is where make_switch.py has it, and the top is as
                   high. The rack ears are still in their bag.
                   Objects: SwitchV, Led_NN and Act_NN (per port), Led_Power, Led_Sys,
                   Led_Mode (steady when it runs), and three mode lights that stay dark.
                   Markers: Port_01..Port_24, Label_Tape.
router_r8.glb      Tallnet R8, 240 x 153 x 47 mm, folded steel. It takes the place of
                   router5.glb: Port_01 (INTERNET), Port_02..Port_05 (LAN 1 to 4) and
                   Cable_Power are where make_online_gear.py has them. It grew to the left
                   and backwards, where the shelf has room, so the origin is not its middle.
                   Objects: RouterR8, Led_01..05, Act_01..05, Led_Power, Led_Sys.
                   Markers: the ports, Cable_Power, Label_Tape (on the front, for writing).
net_box_switch.glb  The maker's own carton, 520 x 330 x 105 mm. Object: NetBox.
net_box_router.glb  A used box from the shop, 310 x 240 x 135 mm. Object: NetBox.
                   Marker on both: Label_Order.

The console port is a 9-pin serial one on both: a network cable does not fit in it.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
kit.TEXT_STEPS = 4
HOME = Matrix.Identity(4)
TURNED = kit._matrix((0, 0, 0), (0, 0, 180))
JACK_W, JACK_H = 0.0117, 0.0105
STEEL, PLATE, INK, WHITE = "RackSteelNew", "SilverPlastic", "PrintDark", "PrintLight"


def facing(part, corners, toward, mat):
    """A flat face that looks in the direction `toward`."""
    a, b, c = (Vector(p) for p in corners[:3])
    if (b - a).cross(c - a).dot(Vector(toward)) < 0.0:
        corners = list(reversed(corners))
    part.poly(corners, mat)


def serial_port(part, x, z, front):
    """A 9-pin D-shaped socket with pins (DE-9), 31 x 12.5 mm, with its two hexagon nuts."""
    part.box((0.0308, 0.0008, 0.0125), (x, front - 0.0003, z), "BareZinc", bevel=0.0003)

    def outline(grow):
        wide, narrow, h, cut = 0.0085 + grow, 0.0071 + grow, 0.0042 + grow, 0.0014
        return [(-narrow + cut, -h), (narrow - cut, -h), (narrow, -h + cut), (wide, h - cut), (wide - cut, h),
                (-wide + cut, h), (-wide, h - cut), (-narrow, -h + cut)]
    outer, inner = outline(0.0), outline(-0.0005)
    y0, y1 = front - 0.0007, front - 0.0058
    n = len(outer)
    for i in range(n):
        (ax, az), (bx, bz) = outer[i], outer[(i + 1) % n]
        (cx, cz), (dx, dz) = inner[i], inner[(i + 1) % n]
        out = ((ax + bx) / 2, 0, (az + bz) / 2)
        facing(part, [(x + ax, y0, z + az), (x + bx, y0, z + bz), (x + bx, y1, z + bz), (x + ax, y1, z + az)], out, "BareZinc")
        facing(part, [(x + cx, y0, z + cz), (x + dx, y0, z + dz), (x + dx, y1, z + dz), (x + cx, y1, z + cz)],
               (-out[0], 0, -out[2]), "BareZinc")
        facing(part, [(x + ax, y1, z + az), (x + bx, y1, z + bz), (x + dx, y1, z + dz), (x + cx, y1, z + cz)], (0, -1, 0), "BareZinc")
    facing(part, [(x + cx, y0 - 0.0002, z + cz) for cx, cz in inner], (0, -1, 0), "PortCavity")
    for count, dz in ((5, 0.00142), (4, -0.00142)):
        for i in range(count):
            part.cyl(0.0005, 0.0044, (x + (i - (count - 1) / 2) * 0.00277, y0, z + dz), "Gold", rot=(90, 0, 0), segs=6)
    for side, turn in ((-1, 8), (1, 21)):
        part.cyl(0.0026, 0.0042, (x + side * 0.0125, front - 0.0007, z), "ScrewZinc", rot=(90, turn, 0), segs=6)
        part.cyl(0.0014, 0.0001, (x + side * 0.0125, front - 0.0049, z), "PortCavity", rot=(90, 0, 0), segs=8)


def light(m, name, x, z, front, w=0.0036, h=0.0020):
    led = m.part(name, weighted=False)
    led.box((w, 0.0012, h), (x, front - 0.0003, z), "LedOff", bevel=0.0)


def scratch(part, points, width, mat="BareZinc"):
    """A scratch through paint: thin at both ends. Points lie on the surface, z up."""
    last = len(points) - 2
    for i, (a, b) in enumerate(zip(points[:-1], points[1:])):
        dx, dy = b[0] - a[0], b[1] - a[1]
        w = width * (0.45 if i in (0, last) else 1.0)
        part.box((math.hypot(dx, dy) + 0.0002, w, 0.00006), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, a[2]), mat,
                 rot=(0, 0, math.degrees(math.atan2(dy, dx))), bevel=0.0)


# ---------------------------------------------------------------------- the switch
def switch_v():
    m = kit.Model("SwitchV")
    b = m.root
    # These are make_switch.py's numbers. The cables stay in when the switch is changed.
    w, d, h, foot, fascia, pitch = 0.440, 0.200, 0.0444, 0.003, 0.012, 0.014
    front = -d / 2
    row_z = (foot + 0.02775, foot + 0.01325)
    lamp_z = (foot + 0.0417, foot + 0.0349)
    x0 = -0.150 + 0.0023 + JACK_W / 2
    columns = [x0 + col * pitch + (0.008 if col >= 6 else 0.0) for col in range(12)]
    blocks = (columns[:6], columns[6:])
    edge = JACK_W / 2 + 0.0023

    b.box((w, d - fascia, h), (0, fascia / 2, foot + h / 2), STEEL, bevel=0.0008)
    for x, y in ((-0.190, -0.072), (0.191, -0.071), (-0.190, 0.077), (0.189, 0.078)):
        b.cyl(0.008, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)
    solid = [(-w / 2, blocks[0][0] - edge), (blocks[0][-1] + edge, blocks[1][0] - edge), (blocks[1][-1] + edge, w / 2)]
    for lo, hi in solid:
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), STEEL, bevel=0.0)
    for block in blocks:
        kit.socket_frame(b, block, row_z, front, STEEL, block[0] - edge, block[-1] + edge, foot, foot + h, fascia)
    for col, x in enumerate(columns):
        for row in range(2):
            number = col * 2 + row + 1
            kit.rj45_socket(m, b, number, x, row_z[row], front, tab_up=(row == 0), lamp_z=lamp_z[row])
            point = -0.0009 if row == 0 else 0.0009  # up for the upper port, down for the lower
            facing(b, [(x - 0.0009, front - 0.0003, lamp_z[row] + point), (x + 0.0009, front - 0.0003, lamp_z[row] + point),
                       (x, front - 0.0003, lamp_z[row] - point)], (0, -1, 0), WHITE)
            b.text(str(number), 0.0036, (x, front - 0.0003, foot + h - 0.0056 if row == 0 else foot + 0.0040), WHITE, bold=True)
    # A thin printed frame round each block, which the older ones do not have.
    for block in blocks:
        lo, hi = block[0] - edge + 0.0006, block[-1] + edge - 0.0006
        for z in (foot + 0.0014, foot + h - 0.0008):
            b.box((hi - lo, 0.0002, 0.0004), ((lo + hi) / 2, front - 0.0001, z), WHITE, bevel=0.0)

    # Left: a plate of bare metal with the name on it, riveted on.
    px, pw = -0.1855, 0.0600
    b.box((pw, 0.0016, 0.0372), (px, front - 0.0004, foot + h / 2), PLATE, bevel=0.0005)
    y = front - 0.0015
    b.text("tallnet", 0.0102, (px - 0.0255, y, foot + 0.0312), INK, align="LEFT", bold=True)
    b.box((0.0512, 0.0002, 0.0004), (px, y + 0.0001, foot + 0.0238), INK, bevel=0.0)
    b.text("S24V", 0.0078, (px - 0.0255, y, foot + 0.0170), INK, align="LEFT", bold=True)
    b.text("managed switch", 0.0035, (px - 0.0252, y, foot + 0.0092), INK, align="LEFT")
    b.text("24 x 10/100", 0.0035, (px + 0.0256, y, foot + 0.0092), INK, align="RIGHT")
    for x, z in ((px - 0.0278, foot + 0.0386), (px + 0.0278, foot + 0.0058)):
        b.cyl(0.0011, 0.0005, (x, front - 0.0011, z), "ScrewZinc", rot=(90, 0, 0), segs=8)

    # Right: a dark strip with the lights in a row, the mode button at the end of it, the
    # console port under them, and what was left over for air.
    sx = 0.0410
    b.box((0.0730, 0.0008, 0.0092), (sx + 0.0285, front - 0.0001, foot + 0.0318), "ScreenBezel", bevel=0.0003)
    for i, (name, label) in enumerate((("Led_Power", "PWR"), ("Led_Sys", "SYS"), ("Led_Mode", "LINK"), ("Mode_Speed", "SPD"),
                                       ("Mode_Duplex", "DUP"), ("Mode_Vlan", "VLAN"))):
        x = sx + i * 0.0098 + (0.0040 if i >= 2 else 0.0)
        light(m, name, x, foot + 0.0318, front - 0.0004)
        b.text(label, 0.0026, (x, front - 0.0003, foot + 0.0392), WHITE)
    bx = 0.1155
    b.lathe([(0.0044, 0), (0.0060, 0), (0.0058, 0.0008), (0.0044, 0.0008)], PLATE, (bx, front, foot + 0.0318), rot=(90, 0, 0), segs=18)
    b.cyl(0.0042, 0.0016, (bx, front, foot + 0.0318), "AdapterGrey", rot=(90, 0, 0), segs=16, bevel=0.0005)
    b.text("MODE", 0.0026, (bx, front - 0.0003, foot + 0.0408), WHITE)
    serial_port(b, 0.0535, foot + 0.0138, front)
    b.text("CONSOLE", 0.0030, (0.0725, front - 0.0003, foot + 0.0160), WHITE, align="LEFT", bold=True)
    b.text("9600 8N1", 0.0024, (0.0725, front - 0.0003, foot + 0.0112), WHITE, align="LEFT")
    # Air: rows of round holes, punched. The last column fell where the fold is, so it is short.
    for i in range(14):
        for j in range(5):
            if i == 13 and j in (0, 4):
                continue
            b.cyl(0.0017, 0.0002, (0.1330 + i * 0.0058, front - 0.0001 + 0.0002, foot + 0.0105 + j * 0.0058 + (0.0 if i % 2 else 0.0029) - 0.0014),
                  "PortCavity", rot=(90, 0, 0), segs=6)

    # The sides: three holes a side for the ears nobody will ever screw on, and slots behind them.
    for side in (-1, 1):
        for y0, z in ((-0.078, 0.012), (-0.078, 0.032), (-0.060, 0.022)):
            b.cyl(0.0021, 0.0002, (side * (w / 2 + 0.00005), y0, foot + z), "PortCavity", rot=(0, side * 90, 0), segs=8)
        for i in range(12):
            b.box((0.0003, 0.0026, 0.022), (side * (w / 2 + 0.00005), -0.030 + i * 0.0072, foot + h / 2), "PortCavity", bevel=0.0)
    # The lid is folded over the sides and stops short of the front.
    b.box((w + 0.0004, 0.0006, 0.0003), (0, front + fascia + 0.0030, foot + h), "PortCavity", bevel=0.0)

    top = foot + h
    # The old label's tape, moved across from the old switch. It did not want to stick twice.
    b.box((0.084, 0.019, 0.0002), (-0.118, -0.058, top + 0.0001), "MaskingTape", rot=(0, 0, 2.5), bevel=0.0)
    b.box((0.0085, 0.0188, 0.0002), (-0.0720, -0.0560, top + 0.0010), "MaskingTape", rot=(0, -12, 2.5), bevel=0.0)
    m.marker("Label_Tape", (-0.118, -0.058, top + 0.0004), rot=(0, 0, 2.5))
    # The shop checks what it sells and puts its name on it.
    b.xform = kit._matrix((0.176, -0.066, top + 0.0001), (-90, 0, -6.5))
    b.box((0.044, 0.0002, 0.024), (0, 0, 0), "StickerWhite", bevel=0.0)
    marks.datorhallen(b, 0.0, 0.0050, 0.0056, INK, -0.0003)
    b.text("Garanti 1 år. Spara kvittot.", 0.0026, (0, -0.0003, -0.0072), INK)
    b.xform = HOME
    # Set down on something with a corner, once.
    scratch(b, [(0.118, -0.071, top + 0.00005), (0.126, -0.0685, top + 0.00005), (0.139, -0.0665, top + 0.00005), (0.146, -0.0668, top + 0.00005)], 0.0005)
    scratch(b, [(0.123, -0.0755, top + 0.00005), (0.130, -0.0735, top + 0.00005), (0.1345, -0.0730, top + 0.00005)], 0.0003)
    b.box((0.0034, 0.0005, 0.0011), (0.2166, front - 0.0001, top - 0.0008), "BareZinc", rot=(0, 14, 0), bevel=0.0)

    # Behind: mains in, where the old one had it, and the type print.
    b.xform = TURNED
    jx, jz = -0.170, foot + h / 2
    b.box((0.031, 0.002, 0.024), (jx, front - 0.0005, jz), "BlackPlastic", bevel=0.0005)
    b.box((0.0245, 0.0004, 0.0165), (jx, front - 0.0015, jz), "PortCavity", bevel=0.0)
    for dx, dz in ((-0.007, -0.002), (0.0, 0.002), (0.007, -0.002)):
        b.box((0.0020, 0.0012, 0.0055), (jx + dx, front - 0.0020, jz + dz), "ScrewZinc", bevel=0.0)
    b.text("100-240V~  50/60Hz  0,4A", 0.0028, (jx + 0.022, front - 0.0003, jz + 0.004), WHITE, align="LEFT")
    b.text("tallnet S24V   S/N TV 0803 0117", 0.0028, (jx + 0.022, front - 0.0003, jz - 0.004), WHITE, align="LEFT")
    b.xform = HOME
    m.export(os.path.join(OUT, "switch_v.glb"))


# ---------------------------------------------------------------------- the router
def router_r8():
    m = kit.Model("RouterR8")
    b = m.root
    # These are make_online_gear.py's numbers for the R5.
    front, foot, fascia = -0.070, 0.003, 0.012
    port_z, wan_x = foot + 0.0125, -0.036
    lan_x = (0.0, 0.0155, 0.031, 0.0465)
    edge = JACK_W / 2 + 0.0019
    # Its own.
    lo_x, hi_x, back, h = -0.137, 0.103, 0.083, 0.0440
    w, mid_x = hi_x - lo_x, (lo_x + hi_x) / 2
    top = foot + h

    b.box((w, back - front - fascia, h), (mid_x, (front + fascia + back) / 2, foot + h / 2), STEEL, bevel=0.0009)
    for x, y in ((-0.120, -0.052), (0.087, -0.053), (-0.121, 0.066), (0.086, 0.064)):
        b.cyl(0.0075, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)

    wan_lo, wan_hi = wan_x - edge, wan_x + edge
    lan_lo, lan_hi = lan_x[0] - edge, lan_x[-1] + edge
    for lo, hi in ((lo_x, wan_lo), (wan_hi, lan_lo), (lan_hi, hi_x)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), STEEL, bevel=0.0)
    kit.socket_frame(b, [wan_x], [port_z], front, STEEL, wan_lo, wan_hi, foot, top, fascia)
    kit.socket_frame(b, list(lan_x), [port_z], front, STEEL, lan_lo, lan_hi, foot, top, fascia)
    kit.rj45_socket(m, b, 1, wan_x, port_z, front, tab_up=False)
    text_y = front - 0.0003
    for i, x in enumerate(lan_x):
        kit.rj45_socket(m, b, i + 2, x, port_z, front, tab_up=False)
        # Each socket has its own bracket and its own name: they are not one switch in here.
        b.text("LAN %d" % (i + 1), 0.0046, (x, text_y, foot + 0.0249), WHITE, bold=True)
        b.box((0.0126, 0.0002, 0.0004), (x, front - 0.0001, foot + 0.0214), WHITE, bevel=0.0)
    rim = 0.0021
    for dz in (-1, 1):
        b.box((JACK_W + 2 * rim, 0.0008, rim), (wan_x, front - 0.0002, port_z + dz * (JACK_H / 2 + rim / 2)), "ConnBlue", bevel=0.0003)
    for dx in (-1, 1):
        b.box((rim, 0.0008, JACK_H), (wan_x + dx * (JACK_W / 2 + rim / 2), front - 0.0002, port_z), "ConnBlue", bevel=0.0003)
    b.text("INTERNET", 0.0046, (wan_x, text_y, foot + 0.0243), WHITE, bold=True)

    # Along the top: a plate of bare metal with the name and the lights, as on the S24V.
    plate_lo, plate_hi = -0.049, 0.0985
    pz, ph = foot + 0.0355, 0.0132
    b.box((plate_hi - plate_lo, 0.0016, ph), ((plate_lo + plate_hi) / 2, front - 0.0004, pz), PLATE, bevel=0.0005)
    y = front - 0.0015
    b.text("tallnet", 0.0088, (plate_lo + 0.0045, y, pz + 0.0004), INK, align="LEFT", bold=True)
    b.text("R8", 0.0088, (plate_lo + 0.0345, y, pz), INK, align="LEFT", bold=True)
    b.text("wired router", 0.0036, (plate_lo + 0.0500, y, pz - 0.0018), INK, align="LEFT")
    for name, label, x in (("Led_Power", "PWR", 0.0730), ("Led_Sys", "SYS", 0.0850)):
        light(m, name, x, pz + 0.0018, front - 0.0012, 0.0044, 0.0024)
        b.text(label, 0.0026, (x, y, pz - 0.0030), INK)
    b.cyl(0.0011, 0.0005, (plate_hi - 0.0030, front - 0.0011, pz + 0.0002), "ScrewZinc", rot=(90, 0, 0), segs=8)

    # Under it at the right: the type label, stuck on by a person.
    lx, lz = 0.0785, foot + 0.0142
    b.box((0.0350, 0.0002, 0.0200), (lx, front - 0.0001, lz), "StickerWhite", rot=(0, -1.1, 0), bevel=0.0)
    for text, size, dz in (("tallnet R8", 0.0032, 0.0062), ("12V DC  1,0A", 0.0022, 0.0020), ("S/N T8 0802 0094", 0.0021, -0.0014)):
        b.text(text, size, (lx - 0.0152, text_y, lz + dz), INK, rot=(0, -1.1, 0), align="LEFT", bold=size > 0.003)
    marks.barcode(b, lx - 0.0152, lz - 0.0060, 0.0034, INK, text_y, seed=6, bars=17, unit=0.00038)

    # Left: console, power where the R5 has it, reset.
    serial_port(b, -0.1145, foot + 0.0135, front)
    b.text("CONSOLE", 0.0030, (-0.1145, text_y, foot + 0.0243), WHITE, bold=True)
    jack_x, jack_z = -0.083, foot + 0.0125
    b.lathe([(0.0046, 0), (0.0062, 0), (0.0060, 0.0009), (0.0046, 0.0009)], "ScrewZinc", (jack_x, front, jack_z), rot=(90, 0, 0), segs=14)
    b.cyl(0.0044, 0.016, (jack_x, front - 0.0002, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (jack_x, front - 0.0160, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jack_x, front - 0.0255, jack_z))
    b.text("12V DC", 0.0030, (jack_x, text_y, foot + 0.0243), WHITE)
    b.cyl(0.0013, 0.0003, (-0.0635, front - 0.00005, foot + 0.0125), "PortCavity", rot=(90, 0, 0), segs=8)
    b.text("RESET", 0.0024, (-0.0635, text_y, foot + 0.0180), WHITE)
    # A strip of tape for its name, torn off the same roll as the others.
    b.box((0.0600, 0.0002, 0.0128), (-0.0945, front - 0.0001, foot + 0.0357), "MaskingTape", rot=(0, 1.8, 0), bevel=0.0)
    b.box((0.0016, 0.0002, 0.0088), (-0.1250, front - 0.0001, foot + 0.0356), "MaskingTape", rot=(0, 9, 0), bevel=0.0)
    m.marker("Label_Tape", (-0.0945, front - 0.0006, foot + 0.0357), rot=(0, 1.8, 0))

    # The lid is a folded sheet, held by two screws a side. One is a spare from the bag.
    b.box((w + 0.0004, 0.0006, 0.0003), (mid_x, front + fascia + 0.0030, top), "PortCavity", bevel=0.0)
    for x, side in ((lo_x, -1), (hi_x, 1)):
        for y0, mat in ((-0.040, "ScrewZinc"), (0.064, "ScrewZinc" if side < 0 else "BlackPlastic")):
            b.cyl(0.0030, 0.0011, (x + side * 0.0001, y0, foot + 0.034), mat, rot=(0, side * 90, 0), segs=10, bevel=0.0004)
        for i in range(9):
            b.box((0.0003, 0.0030, 0.018), (x + side * 0.00005, -0.020 + i * 0.0078, foot + 0.0195), "PortCavity", bevel=0.0)
    # Slots in the lid over the warm half, and what the shelf above did to the paint.
    for i in range(12):
        b.box((0.0024, 0.044, 0.0003), (-0.108 + i * 0.0068, 0.030, top), "PortCavity", bevel=0.0)
    scratch(b, [(0.030, -0.050, top + 0.00005), (0.041, -0.0488, top + 0.00005), (0.058, -0.0492, top + 0.00005), (0.066, -0.0505, top + 0.00005)], 0.0005)
    b.box((0.0009, 0.0004, 0.0042), (hi_x - 0.0005, front - 0.0001, foot + 0.0040), "BareZinc", rot=(0, -5, 0), bevel=0.0)
    m.export(os.path.join(OUT, "router_r8.glb"))


# --------------------------------------------------------------------- the parcels
def delivery_label(b, m, at):
    """Datorhallen's delivery label, as on its other parcels."""
    w, h = 0.105, 0.068
    b.xform = at
    b.box((w, 0.0002, h), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    marks.datorhallen(b, 0.0, 0.0195, 0.0105, INK, -0.0003)
    b.box((w - 0.010, 0.00005, 0.0005), (0, -0.0003, 0.0050), INK, bevel=0.0)
    b.text("LEVERANS", 0.0048, (-w / 2 + 0.006, -0.0003, -0.0015), INK, align="LEFT", bold=True)
    b.text("Kolli 1 av 1", 0.0036, (w / 2 - 0.006, -0.0003, -0.0015), INK, align="RIGHT")
    b.text("Order nr", 0.0040, (-w / 2 + 0.006, -0.0003, -0.0190), INK, align="LEFT")
    b.box((0.058, 0.00005, 0.0004), (0.014, -0.0003, -0.0225), INK, bevel=0.0)
    m.marker("Label_Order", (0.014, -0.0006, -0.0165), xform=at)
    b.xform = HOME


def tape_over(b, w, d, h, y, yaw, drops, names):
    """One pull of the shop's tape along the lid and down both ends."""
    rise = math.tan(math.radians(yaw))
    b.box((w / math.cos(math.radians(yaw)) + 0.0014, 0.048, 0.0005), (0, y, h + 0.00035), "ShopTape", rot=(0, 0, yaw), bevel=0.0)
    for side, drop in zip((-1, 1), drops):
        b.box((0.0005, 0.048, drop), (side * (w / 2 + 0.00035), y + side * rise * w / 2, h - drop / 2), "ShopTape", bevel=0.0)
    for x in names:
        b.text("Datorhallen", 0.0125, (x, y + 0.006 + x * rise, h + 0.0008), "PadBlue", rot=(-90, 0, yaw), bold=True)
        b.text(marks.SHOP_PHONE, 0.0058, (x + 0.004, y - 0.0085 + x * rise, h + 0.0008), "PadBlue", rot=(-90, 0, yaw))


def net_box_switch():
    """The maker's carton, sent on as it was: the shop only taped it and put its label on."""
    m = kit.Model("NetBoxSwitch")
    b = m.root
    w, d, h = 0.520, 0.330, 0.105
    front = -d / 2
    b.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.0030)
    b.box((w - 0.008, 0.003, 0.0003), (0, -0.006, h + 0.00005), "CardboardDark", bevel=0.0)
    for side in (-1, 1):
        b.box((0.0003, d - 0.010, 0.0012), (side * (w / 2 + 0.00005), 0, h - 0.0050), "CardboardDark", bevel=0.0)
    tape_over(b, w, d, h, -0.002, -1.3, (0.061, 0.038), (-0.196, -0.078, 0.040, 0.158))
    # Printed in one colour by the maker: name, number and a drawing of the front.
    y = front - 0.0002
    b.text("tallnet", 0.0440, (-0.238, y, 0.0640), INK, align="LEFT", bold=True)
    b.text("S24V", 0.0300, (-0.060, y, 0.0610), INK, align="LEFT")
    b.text("Managed switch   24 x 10/100   19\" 1U", 0.0086, (-0.236, y, 0.0270), INK, align="LEFT")
    dx, dz, dw, dh = 0.146, 0.062, 0.176, 0.0178
    for sz in (-1, 1):
        b.box((dw, 0.00005, 0.0010), (dx, y, dz + sz * dh / 2), INK, bevel=0.0)
    for sx in (-1, 1):
        b.box((0.0010, 0.00005, dh), (dx + sx * dw / 2, y, dz), INK, bevel=0.0)
    for col in range(12):
        for row in (-1, 1):
            b.box((0.0044, 0.00005, 0.0044), (dx - 0.058 + col * 0.0056 + (0.003 if col > 5 else 0), y, dz + row * 0.0032), INK, bevel=0.0)
    b.box((0.0125, 0.00005, 0.0052), (dx + 0.030, y, dz - 0.0022), INK, bevel=0.0)
    b.text("4,1 kg", 0.0086, (dx + dw / 2, y, 0.0270), INK, align="RIGHT")
    delivery_label(b, m, kit._matrix((-0.142, -0.088, h + 0.0004), (-90, 0, 4.0)))
    # Somebody at the shop checked it off with a pen, and it has been carried by one corner.
    b.poly([(w / 2 - 0.060, y - 0.0001, h - 0.0020), (w / 2 - 0.0020, y - 0.0001, h - 0.034), (w / 2 - 0.0020, y - 0.0001, h - 0.0020)], "CardboardDark")
    for x, width, height in ((-0.190, 0.110, 0.011), (-0.090, 0.120, 0.006), (0.040, 0.160, 0.013), (0.190, 0.090, 0.008)):
        b.box((width, 0.0004, height), (x, front - 0.00005, height / 2 + 0.0016), "CardboardDark", bevel=0.0)
    b.box((0.0004, 0.150, 0.010), (w / 2 + 0.00005, -0.060, 0.0066), "CardboardDark", bevel=0.0)
    m.export(os.path.join(OUT, "net_box_switch.glb"))


def net_box_router():
    """A box the shop had left over. What was in it first is crossed out."""
    m = kit.Model("NetBoxRouter")
    b = m.root
    w, d, h = 0.310, 0.240, 0.135
    front = -d / 2
    b.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.0026)
    b.box((w - 0.008, 0.003, 0.0003), (0, 0.003, h + 0.00005), "CardboardDark", bevel=0.0)
    for side in (-1, 1):
        b.box((0.0003, d - 0.010, 0.0012), (side * (w / 2 + 0.00005), 0, h - 0.0045), "CardboardDark", bevel=0.0)
    tape_over(b, w, d, h, 0.010, 2.2, (0.036, 0.055), (-0.083, 0.036))
    # Round the other way as well: the bottom had been opened before.
    b.box((0.048, d + 0.0014, 0.0005), (0.094, 0, h + 0.00085), "ShopTape", rot=(0, 0, -1.9), bevel=0.0)
    for side, drop in ((-1, h - 0.002), (1, 0.050)):
        b.box((0.048, 0.0005, drop), (0.094 + side * 0.0040, side * (d / 2 + 0.00035), h - drop / 2), "ShopTape", bevel=0.0)
    for y0 in (-0.048, 0.072):
        b.text("Datorhallen", 0.0125, (0.0925 + y0 * 0.033, y0, h + 0.0013), "PadBlue", rot=(-90, 0, 88.1), bold=True)
    delivery_label(b, m, kit._matrix((-0.066, -0.066, h + 0.0004), (-90, 0, -7.0)))
    # The maker's label, and under it what the box was made for.
    y = front - 0.0002
    b.text("TANGENTBORD", 0.0150, (-0.136, y, 0.0360), INK, align="LEFT", bold=True)
    b.text("10 st", 0.0110, (-0.136, y, 0.0190), INK, align="LEFT")
    for z, lean in ((0.0385, -3.0), (0.0330, 2.0)):
        b.box((0.138, 0.00005, 0.0021), (-0.070, y - 0.0002, z), "PadBlue", rot=(0, lean, 0), bevel=0.0)
    b.xform = kit._matrix((-0.074, y, 0.0900), (0, 1.6, 0))
    b.box((0.104, 0.0002, 0.044), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    b.text("tallnet", 0.0108, (-0.046, -0.0003, 0.0090), INK, align="LEFT", bold=True)
    b.text("R8", 0.0108, (0.044, -0.0003, 0.0090), INK, align="RIGHT", bold=True)
    b.text("Router   1 x Internet   4 x LAN   Console", 0.0032, (-0.046, -0.0003, -0.0036), INK, align="LEFT")
    marks.barcode(b, -0.046, -0.0132, 0.0080, INK, -0.0003, seed=8, bars=22, unit=0.0005)
    b.xform = HOME
    b.box((0.034, 0.0004, 0.018), (w / 2 - 0.019, front - 0.00005, 0.0110), "CardboardDark", rot=(0, 7, 0), bevel=0.0)
    b.box((0.0004, 0.080, 0.009), (-w / 2 - 0.00005, -0.050, 0.0062), "CardboardDark", bevel=0.0)
    m.export(os.path.join(OUT, "net_box_router.glb"))


switch_v()
router_r8()
net_box_switch()
net_box_router()
print("NET_GEAR_DONE")
