"""The gear of Kvarnbackens Tandvård that the network goes through. Exports ten models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_clinic_gear.py

router_w4.glb      Tallnet W4 from 2006, 186 x 122 x 32 mm and two antennas. The side with
                   the sockets faces -Y, as on router5.glb: power, reset, INTERNET (Port_01,
                   blue surround), LAN 1 to 4 (Port_02..Port_05). Origin at the bottom centre.
                   Objects: RouterW4, Led_01..05, Act_01..05, Led_Power, Front_Radio.
                   Markers: the ports, Cable_Power, Label_Tape (on the lid, read from -Y).
card_machine.glb   Kvitta K2, 92 x 196 x 72 mm: keys, a display, a printer with its roll. The
                   keys face -Y and up. The network socket is at the back.
                   Objects: CardMachine, DisplayGlass, Led_01, Act_01.
                   Markers: Port_01, Cable_Power, Display (in the frame of the print, centre),
                   Paper (where a receipt comes out).
receipt.glb        What it prints, 57 mm wide, hanging out of the slot. Origin: the slot.
wall_panel.glb     Where the wall sockets end in the cupboard: a small steel panel on a bracket,
                   eight places, five of them used. Origin on the wall, centre. Faces -Y.
                   Objects: WallPanel, Led_.. (dark, a panel has no lights).
                   Markers: Port_01..Port_05, Label_Strip (left end of the paper strip).
wall_socket_1.glb  One data socket each, 82 mm square, on the wall, put up in 1998 and painted
 .. _5.glb         round since. Origin on the wall, centre. Faces -Y. The marker is Port_06 for
                   socket 1 up to Port_10 for socket 5, so that one DeviceView can hold the
                   panel and all the sockets: c1..c5, then r1..r5.
xray_pc.glb        The X-ray computer: the DH-05A's case with the front its maker, Corvane, put
                   on it. Same rear and markers as pc_tower_b.glb. More markers: Label_Address,
                   Label_Maker (in the frame of the print, top left).
"""
import math
import os
import sys

from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
kit.TEXT_STEPS = 4
HOME = Matrix.Identity(4)
TURNED = kit._matrix((0, 0, 0), (0, 0, 180))
JACK_W, JACK_H = 0.0117, 0.0105


def drop_lights(m):
    """Sockets in a wall have no lights: only the notch corners, in the colour of the jack."""
    for part in m.parts:
        if part.name.startswith(("Led_", "Act_")):
            part.mats = ["PortCavity"] * max(1, len(part.mats))
            part.name = part.name.replace("Led_", "NotchL_").replace("Act_", "NotchR_")


# --------------------------------------------------------------------- Tallnet W4
def router_w4():
    m = kit.Model("RouterW4")
    b = m.root
    w, d, h, foot = 0.186, 0.122, 0.026, 0.003
    front, fascia = -d / 2, 0.012
    body = "TallnetOld"
    port_z = foot + 0.0118
    wan_x = -0.0300
    lan_x = (0.0040, 0.0190, 0.0340, 0.0490)
    edge = JACK_W / 2 + 0.0015

    b.box((w, d - fascia, h), (0, fascia / 2, foot + h / 2), body, bevel=0.0015)
    for x, y in ((-0.074, -0.043), (0.075, -0.044), (-0.073, 0.044), (0.074, 0.043)):
        b.cyl(0.006, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)
    b.box((w - 0.004, d - 0.004, 0.0012), (0, 0, foot + h + 0.0004), "PortCavity", bevel=0.0)
    # The lid is crowned: two slabs, the upper one smaller, as moulded lids were that year.
    b.box((w + 0.003, d + 0.003, 0.0040), (0, 0, foot + h + 0.0029), body, bevel=0.0019, segs=2)
    b.box((w - 0.030, d - 0.026, 0.0026), (0, 0.003, foot + h + 0.0055), body, bevel=0.0012, segs=2)
    top = foot + h + 0.0068

    wan_lo, wan_hi = wan_x - edge, wan_x + edge
    lan_lo, lan_hi = lan_x[0] - edge, lan_x[-1] + edge
    for lo, hi in ((-w / 2, wan_lo), (wan_hi, lan_lo), (lan_hi, w / 2)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), body, bevel=0.0)
    kit.socket_frame(b, [wan_x], [port_z], front, body, wan_lo, wan_hi, foot, foot + h, fascia)
    kit.socket_frame(b, list(lan_x), [port_z], front, body, lan_lo, lan_hi, foot, foot + h, fascia)
    kit.rj45_socket(m, b, 1, wan_x, port_z, front, tab_up=False)
    for i, x in enumerate(lan_x):
        kit.rj45_socket(m, b, i + 2, x, port_z, front, tab_up=False)
        b.text(str(i + 1), 0.0050, (x, front - 0.0003, foot + 0.0218), "PrintLight", bold=True)
    rim = 0.0014
    for dz in (-1, 1):
        b.box((JACK_W + 2 * rim, 0.0008, rim), (wan_x, front - 0.0002, port_z + dz * (JACK_H / 2 + rim / 2)), "ConnBlue", bevel=0.0003)
    for dx in (-1, 1):
        b.box((rim, 0.0008, JACK_H), (wan_x + dx * (JACK_W / 2 + rim / 2), front - 0.0002, port_z), "ConnBlue", bevel=0.0003)
    b.text("INTERNET", 0.0043, (wan_x, front - 0.0003, foot + 0.0222), "PrintLight", bold=True)
    b.text("LAN", 0.0027, (lan_x[0] - 0.0095, front - 0.0003, foot + 0.0218), "PrintLight")

    jack_x, jack_z = -0.066, foot + 0.0118
    b.cyl(0.0052, 0.0006, (jack_x, front + 0.0001, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.cyl(0.0044, 0.016, (jack_x, front - 0.0002, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (jack_x, front - 0.0160, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jack_x, front - 0.0255, jack_z))
    b.text("12V DC", 0.0024, (jack_x, front - 0.0003, foot + 0.0218), "PrintLight")
    b.cyl(0.0013, 0.0003, (-0.0510, front - 0.00005, foot + 0.0095), "PortCavity", rot=(90, 0, 0), segs=8)
    b.text("RESET", 0.0020, (-0.0510, front - 0.0003, foot + 0.0140), "PrintLight")

    # Two antennas on swivels at the corners. Nobody has touched them since they were pushed in
    # under the leaves of the plant, so they point where they were pushed.
    for x, lean, back, length in ((-0.0835, -13.0, 4.0, 0.118), (0.0790, 21.0, -7.0, 0.118)):
        b.cyl(0.0052, 0.010, (x, front + 0.001, foot + 0.017), "BlackPlastic", rot=(90, 0, 0), segs=12, bevel=0.0006)
        b.cyl(0.0060, 0.009, (x, front - 0.0145, foot + 0.0128), "BlackPlastic", segs=12, bevel=0.001)
        b.lathe([(0, 0), (0.0050, 0), (0.0052, 0.010), (0.0048, 0.030), (0.0040, length - 0.004), (0.0026, length), (0, length + 0.0006)],
                "BlackPlastic", loc=(x, front - 0.0145, foot + 0.018), rot=(back, lean, 0), segs=12)

    # The other long side: the lights.
    b.xform = TURNED
    b.box((0.120, 0.0008, 0.0090), (-0.014, front - 0.0002, foot + 0.0150), "ScreenBezel", bevel=0.0004)
    for name, x, label in (("Led_Power", -0.062, "PWR"), ("Front_Radio", -0.042, "RADIO"), ("Front_Wan", -0.018, "INTERNET"),
                           ("Front_1", 0.006, "1"), ("Front_2", 0.018, "2"), ("Front_3", 0.030, "3"), ("Front_4", 0.042, "4")):
        led = m.part(name, weighted=False)
        led.xform = TURNED
        led.box((0.0044, 0.0012, 0.0020), (x, front - 0.0008, foot + 0.0150), "LedOff", bevel=0.0)
        b.text(label, 0.0021, (x, front - 0.0003, foot + 0.0070), "PrintLight")
    b.text("tallnet", 0.0072, (0.069, front - 0.0003, foot + 0.0155), "PrintLight", bold=True)
    b.text("W4  54 Mbit", 0.0022, (0.069, front - 0.0003, foot + 0.0070), "PrintLight")
    b.xform = HOME

    # On the lid: the wordmark toward the lights, slots, and Viktor's tape across the middle.
    b.text("tallnet W4", 0.0088, (0.036, 0.040, top + 0.0002), "PrintLight", rot=(-90, 0, 180), bold=True)
    for i in range(12):
        b.box((0.0016, 0.020, 0.0003), (-0.066 + i * 0.0050, 0.036, top), "PortCavity", bevel=0.0)
    b.box((0.138, 0.024, 0.0002), (0.003, -0.014, top + 0.0002), "MaskingTape", rot=(0, 0, -2.2), bevel=0.0)
    m.marker("Label_Tape", (0.003, -0.014, top + 0.0005), rot=(-90, 0, -2.2))
    m.export(os.path.join(OUT, "router_w4.glb"))


# ------------------------------------------------------------------- card machine
def card_machine():
    m = kit.Model("CardMachine")
    b = m.root
    body, dark = "KvittaGrey", "KvittaDark"
    slope = 13.0
    # A wedge: low at the keys, high at the printer.
    b.box((0.088, 0.186, 0.022), (0, 0, 0.0135), dark, bevel=0.004, segs=2)
    for x, y in ((-0.034, -0.080), (0.034, -0.080), (-0.034, 0.080), (0.034, 0.080)):
        b.cyl(0.006, 0.003, (x, y, 0), "RubberBlack", segs=10)
    face = kit._matrix((0, -0.034, 0.0335), (slope, 0, 0))
    b.xform = face
    b.box((0.090, 0.126, 0.024), (0, 0, 0), body, bevel=0.005, segs=2)
    # Keys: three wide and four down, then the row that decides: stop, back, OK.
    legends = ("1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#")
    for i, legend in enumerate(legends):
        x, y = -0.024 + (i % 3) * 0.019, 0.004 - (i // 3) * 0.0125
        b.box((0.0150, 0.0092, 0.0050), (x, y, 0.0130), "KeyLight", bevel=0.0014, segs=2)
        b.text(legend, 0.0056, (x, y, 0.0157), "PrintDark", rot=(-90, 0, 0), bold=True)
    for z, mat, word in ((0.004, "KeyStop", "STOP"), (-0.0085, "KeyBack", "<"), (-0.021, "KeyOk", "OK")):
        b.box((0.0165, 0.0092, 0.0050), (0.0345, z, 0.0130), mat, bevel=0.0014, segs=2)
        b.text(word, 0.0040 if word != "STOP" else 0.0034, (0.0345, z, 0.0157), "PrintLight" if word != "<" else "PrintDark", rot=(-90, 0, 0), bold=True)
    b.box((0.0165, 0.0092, 0.0050), (0.0345, -0.0335, 0.0130), "KeyLight", bevel=0.0014, segs=2)
    b.text("MENY", 0.0032, (0.0345, -0.0335, 0.0157), "PrintDark", rot=(-90, 0, 0), bold=True)
    # The display, sunk in a dark frame.
    b.box((0.074, 0.034, 0.0020), (0, 0.0345, 0.0120), dark, bevel=0.0008)
    glass = m.part("DisplayGlass", weighted=False)
    glass.xform = face
    glass.box((0.0640, 0.0250, 0.0006), (0, 0.0345, 0.0131), "KvittaLcd", bevel=0.0)
    m.marker("Display", (0, 0.0345, 0.0137), rot=(-90, 0, 0), xform=face)
    b.text("kvitta", 0.0066, (-0.0225, 0.0565, 0.0123), "PrintDark", rot=(-90, 0, 0), bold=True)
    # The mark under the name: the torn edge of a receipt.
    for i in range(9):
        b.poly([(-0.0345 + i * 0.0027, 0.0520, 0.0122), (-0.03315 + i * 0.0027, 0.0504, 0.0122), (-0.0318 + i * 0.0027, 0.0520, 0.0122)], "KeyOk")
    b.text("K2", 0.0048, (0.0320, 0.0565, 0.0123), "PrintDark", rot=(-90, 0, 0))
    # The slot for the chip, at the short end toward whoever pays.
    b.box((0.058, 0.0012, 0.0024), (0, -0.0630, -0.0030), "PortCavity", bevel=0.0)
    b.xform = HOME
    # The swipe slot down the right side.
    b.box((0.0100, 0.150, 0.030), (0.0510, -0.004, 0.036), body, bevel=0.003, segs=2)
    b.box((0.0018, 0.152, 0.018), (0.0468, -0.004, 0.0448), "PortCavity", bevel=0.0)

    # The printer: a lid over the roll, and the toothed edge the paper is torn against.
    b.box((0.086, 0.066, 0.044), (0, 0.060, 0.044), body, bevel=0.007, segs=3)
    b.box((0.074, 0.050, 0.004), (0, 0.064, 0.0665), body, bevel=0.0018, segs=2)
    b.box((0.0620, 0.0028, 0.0030), (0, 0.0365, 0.0664), "PortCavity", bevel=0.0)
    b.box((0.0620, 0.0010, 0.0020), (0, 0.0346, 0.0668), "BareZinc", bevel=0.0)
    m.marker("Paper", (0, 0.0365, 0.0672))
    b.box((0.012, 0.008, 0.003), (0.0345, 0.0860, 0.0668), dark, bevel=0.001)  # what opens the lid
    # A sticker from the card company with the number to ring.
    b.box((0.050, 0.0220, 0.0002), (-0.004, 0.0660, 0.0687), "StickerWhite", rot=(0, 0, 2.0), bevel=0.0)
    b.text("KORTCENTRAL", 0.0046, (-0.004, 0.0705, 0.0690), "PrintDark", rot=(-90, 0, 2.0), bold=True)
    b.text("Kundtj\u00e4nst 08-465 004 30", 0.0030, (-0.004, 0.0640, 0.0690), "PrintDark", rot=(-90, 0, 2.0))
    b.text("ID 4471 0926", 0.0030, (-0.004, 0.0590, 0.0690), "PrintDark", rot=(-90, 0, 2.0))

    # The back: network and power.
    b.xform = TURNED
    back = -0.0945
    b.box((0.066, 0.004, 0.024), (0, back + 0.0035, 0.0150), dark, bevel=0.0008)
    kit.socket_frame(b, [-0.012], [0.0150], back, dark, -0.0215, -0.0025, 0.0060, 0.0240, 0.012)
    kit.rj45_socket(m, b, 1, -0.012, 0.0150, back, tab_up=False)
    b.cyl(0.0050, 0.0040, (0.016, back + 0.0025, 0.0140), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.cyl(0.0042, 0.0150, (0.016, back - 0.0010, 0.0140), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    m.marker("Cable_Power", (0.016, back - 0.0160, 0.0140), xform=TURNED)
    b.xform = HOME
    m.export(os.path.join(OUT, "card_machine.glb"))


def receipt():
    m = kit.Model("Receipt")
    b = m.root
    # It comes up out of the slot, leans back over the lid and curls the way it lay on the roll.
    steps, w = 14, 0.057
    path = []
    y, z, angle = 0.0, 0.0, 86.0
    for i in range(steps + 1):
        path.append((y, z))
        y -= 0.0068 * math.cos(math.radians(angle))
        z += 0.0068 * math.sin(math.radians(angle))
        angle -= 2.0 + i * 0.75
    for (y0, z0), (y1, z1) in zip(path[:-1], path[1:]):
        b.poly([(-w / 2, y0, z0), (w / 2, y0, z0), (w / 2, y1, z1), (-w / 2, y1, z1)], "CopyPaper")
        b.poly([(w / 2, y0 + 0.0001, z0), (-w / 2, y0 + 0.0001, z0), (-w / 2, y1 + 0.0001, z1), (w / 2, y1 + 0.0001, z1)], "PaperShade")
    lines = ("", "KVARNBACKENS TANDV\u00c5RD", "", "KONTAKT MED", "KORTCENTRAL", "", "OK", "", "INGET BELOPP", "SPARA KVITTOT", "")
    for i, line in enumerate(lines):
        if not line:
            continue
        # The top line of print is the one that came out first: it is furthest from the slot.
        k = steps - 2 - i
        (y0, z0), (y1, z1) = path[k], path[k + 1]
        tilt = math.degrees(math.atan2(y0 - y1, z1 - z0))
        b.text(line, 0.0052 if line in ("OK", "KORTCENTRAL", "KONTAKT MED") else 0.0036, (0, (y0 + y1) / 2 - 0.0004, (z0 + z1) / 2), "PrintDark", rot=(tilt, 0, 0))
    m.export(os.path.join(OUT, "receipt.glb"))


# --------------------------------------------------------------- panel and sockets
def wall_panel():
    m = kit.Model("WallPanel")
    b = m.root
    steel = "PanelBlack"
    w, h, front, plate = 0.254, 0.0445, -0.082, 0.0125
    xs = [-0.0830 + i * 0.0190 for i in range(8)]
    z = -0.002
    # A bracket of folded sheet: two sides out from the wall, with feet and a screw in each.
    for side in (-1, 1):
        x = side * (w / 2 - 0.0275)
        b.box((0.0015, -front - plate, h - 0.004), (x, (front + plate) / 2, 0), "BareZinc", bevel=0.0004)
        b.box((0.0200, 0.0015, h - 0.004), (x + side * 0.0100, -0.0008, 0), "BareZinc", bevel=0.0004)
        for dz, mat in ((0.0110, "ScrewZinc"), (-0.0110, "ScrewZinc")):
            if side == 1 and dz < 0:
                continue  # three were enough
            b.cyl(0.0040, 0.0018, (x + side * 0.0110, -0.0014, dz), mat, rot=(90, 0, 0), segs=10, bevel=0.0006)
            b.box((0.0060, 0.0004, 0.0010), (x + side * 0.0110, -0.0034, dz), "PortCavity", rot=(0, 25 + 70 * dz * side * 90, 0), bevel=0.0)
        if side == 1:
            b.cyl(0.0024, 0.0002, (x + 0.0110, -0.0015, -0.0110), "PortCavity", rot=(90, 0, 0), segs=8)
    # The plate, with eight places. Five have a socket. The others were never opened.
    lo, hi = xs[0] - 0.0095, xs[4] + 0.0095
    for a, c in ((-w / 2, lo), (hi, w / 2)):
        b.box((c - a, plate, h), ((a + c) / 2, front + plate / 2, 0), steel, bevel=0.0)
    kit.socket_frame(b, xs[:5], [z], front, steel, lo, hi, -h / 2, h / 2, plate)
    for i in range(5):
        kit.rj45_socket(m, b, i + 1, xs[i], z, front, tab_up=False)
        # Behind: the jack's body, a cable on it, bent up. The pairs were stripped too far on one.
        b.box((0.0165, 0.018, 0.0200), (xs[i], front + plate + 0.009, z), "StickerWhite", bevel=0.001)
        b.cyl(0.0026, 0.010, (xs[i], front + plate + 0.0262, z + 0.004), "CableOldGrey", rot=(-90, 0, 0), segs=8)
    for i in range(5, 8):
        b.box((0.0150, 0.0010, 0.0170), (xs[i], front - 0.0003, z), steel, bevel=0.0004)
        b.box((0.0060, 0.0004, 0.0012), (xs[i], front - 0.0009, z - 0.0060), "PortCavity", bevel=0.0)
    drop_lights(m)
    for i, x in enumerate(xs):
        b.text(str(i + 1), 0.0064, (x, front - 0.0003, h / 2 - 0.0062), "PrintLight", bold=True)
    for x in (-w / 2 + 0.0090, w / 2 - 0.0090):
        b.box((0.0062, 0.0004, 0.0110), (x, front - 0.0001, 0.0), "PortCavity", bevel=0.001)
    # A paper strip under the sockets, where somebody has written by hand since.
    b.box((0.100, 0.0003, 0.0088), (xs[2], front - 0.0002, -h / 2 + 0.0052), "PaperEdge", rot=(0, 0.6, 0), bevel=0.0)
    m.marker("Label_Strip", (xs[2], front - 0.0006, -h / 2 + 0.0052), rot=(0, 0.6, 0))

    # The five cables go up together, tied twice, into the trunking on the wall.
    top = 0.265
    gather = ((-0.006, 0.004), (0.0, 0.0065), (0.0065, 0.003), (-0.003, -0.002), (0.0035, -0.003))
    for i in range(5):
        gx, gy = gather[i]
        y0 = front + plate + 0.034
        b.tube([(xs[i], y0, z + 0.004), (xs[i], y0 + 0.008, z + 0.006), (xs[i] * 0.72 - 0.010, y0 + 0.016, z + 0.030 + 0.004 * i),
                (-0.045 + gx + xs[i] * 0.10, -0.022 + gy, 0.085), (-0.045 + gx, -0.0135 + gy, 0.135), (-0.045 + gx, -0.0125 + gy, 0.200),
                (-0.045 + gx * 0.8, -0.0125 + gy * 0.8, top)], 0.0026, "CableOldGrey", segs=7, step=0.010, lead="PanelCable%d" % (i + 1), ends=("the panel", "the trunking"))
    for tz, r, tail in ((0.128, 0.0108, 0.016), (0.196, 0.0100, 0.026)):
        b.lathe([(r, -0.0013), (r + 0.0011, -0.0013), (r + 0.0011, 0.0013), (r, 0.0013), (r, -0.0013)], "StickerWhite",
                loc=(-0.0445, -0.0120, tz), rot=(6, -4, 0), segs=12, scale=(1.0, 0.92, 1.0))
        b.box((tail, 0.0010, 0.0024), (-0.0445 + 0.008 + tail / 2, -0.0225, tz), "StickerWhite", rot=(0, 0, -34), bevel=0.0)
    m.export(os.path.join(OUT, "wall_panel.glb"))


def wall_socket(number, tilt, trunk, label):
    """trunk: "down" to the skirting, or "up" to the ceiling, with its length."""
    m = kit.Model("WallSocket%d" % number)
    b = m.root
    b.xform = kit._matrix((0, 0, 0), (0, tilt, 0))
    s, deep = 0.082, 0.034
    b.box((s, 0.012, s), (0, -0.006, 0), "SocketIvory", bevel=0.002)
    b.box((s - 0.003, 0.0012, s - 0.003), (0, -0.0124, 0), "PaperShade", bevel=0.0)
    front = -deep
    z = -0.0120
    w = s - 0.002
    lo, hi = -0.0145, 0.0145
    for a, c in ((-w / 2, lo), (hi, w / 2)):
        b.box((c - a, deep - 0.013, w), ((a + c) / 2, front + (deep - 0.013) / 2, 0), "SocketIvory", bevel=0.0)
    kit.socket_frame(b, [0.0], [z], front, "SocketIvory", lo, hi, -w / 2, w / 2, deep - 0.013)
    # A soft edge all round, so the front is not a sharp square.
    for side in (-1, 1):
        b.box((0.003, 0.0016, w), (side * (w / 2 - 0.0016), front - 0.0001, 0), "SocketIvory", bevel=0.0007)
        b.box((w, 0.0016, 0.003), (0, front - 0.0001, side * (w / 2 - 0.0016)), "SocketIvory", bevel=0.0007)
    kit.rj45_socket(m, b, number + 5, 0.0, z, front, tab_up=False)
    drop_lights(m)
    b.box((0.0190, 0.0012, 0.0014), (0, front - 0.0003, z + 0.0088), "PaperShade", bevel=0.0003)
    # The number, punched in tape, stuck on over whatever stood in the window before.
    b.box((0.046, 0.0006, 0.0135), (0, front - 0.0001, 0.0215), "PaperEdge", bevel=0.0002)
    b.box((label, 0.0005, 0.0125), (0.0015 * ((number % 3) - 1), front - 0.0006, 0.0216), "LabelTape", rot=(0, (-1.5, 2.4, 0.4, -3.2, 1.1)[number - 1], 0), bevel=0.0002)
    b.text(str(number), 0.0125, (0.0015 * ((number % 3) - 1), front - 0.0010, 0.0217), "StickerWhite", rot=(0, (-1.5, 2.4, 0.4, -3.2, 1.1)[number - 1], 0), bold=True)
    for side, turn in ((-1, 30 + 47 * number), (1, 12 + 71 * number)):
        b.cyl(0.0030, 0.0008, (side * 0.0310, front + 0.0001, -0.0300 * side), "ScrewZinc", rot=(90, 0, 0), segs=10)
        b.box((0.0046, 0.0003, 0.0008), (side * 0.0310, front - 0.0009, -0.0300 * side), "PortCavity", rot=(0, turn, 0), bevel=0.0)
    b.xform = HOME
    way, length = trunk
    sign = -1 if way == "down" else 1
    b.box((0.0165, 0.0105, length), (0.004, -0.0053, sign * (s / 2 + length / 2 - 0.002)), "TrunkWhite", bevel=0.0012)
    # Paint has filled the gap between the trunking and the wall, more on one side.
    b.box((0.0190, 0.0012, length), (0.0052, -0.0006, sign * (s / 2 + length / 2 - 0.002)), "TrunkWhite", bevel=0.0005)
    if number in (3, 4):
        # Shoes and a vacuum cleaner have been here.
        for i, (dx, dz, wide) in enumerate(((-0.024, -0.034, 0.015), (0.010, -0.0375, 0.022), (0.028, -0.029, 0.009))):
            b.box((wide, 0.0002, 0.0011 + 0.0006 * i), (dx, front - 0.0010, dz), "ScuffGrey", rot=(0, 5 - 6 * i, 0), bevel=0.0)
    m.export(os.path.join(OUT, "wall_socket_%d.glb" % number))


# --------------------------------------------------------------- the X-ray computer
def xray_pc():
    """The case, rear and markers of make_pc_tower.py's older tower, with another front over it."""
    source = open(os.path.join(HERE, "make_pc_tower.py"), encoding="utf-8").read()
    source = source[:source.index('\nbuild("a"')]
    space = {"__file__": os.path.join(HERE, "make_pc_tower.py"), "__name__": "pc_tower"}
    exec(compile(source, "make_pc_tower.py", "exec"), space)
    plain_export = kit.Model.export

    def with_front(m, _path):
        kit.Model.export = plain_export
        m.name = "XrayPc"
        m.root.name = "XrayPc"
        m.parts = [p for p in m.parts if p.name not in ("Led_Power", "Led_Hdd")]
        b = m.root
        w, h, foot, fy = 0.193, 0.426, 0.008, space["FY"] - 0.016
        mid = foot + h / 2 - 0.002
        b.box((w, 0.016, h), (0, fy + 0.008, mid), "CorvaneWhite", bevel=0.005, segs=2)
        # A panel of petrol blue down one side, with the maker's name up along it.
        b.box((0.044, 0.0030, h - 0.030), (-0.0665, fy - 0.0008, mid), "CorvaneBlue", bevel=0.0012)
        b.text("corvane", 0.0210, (-0.0665, fy - 0.0026, mid + 0.070), "PrintLight", rot=(0, -90, 0), bold=True)
        b.text("IMAGING", 0.0066, (-0.0530, fy - 0.0026, mid + 0.0420), "PrintLight", rot=(0, -90, 0))
        # The mark: a ray that is bent on its way through.
        for x, z, turn, long in ((-0.0665, mid - 0.070, 0.0, 0.040), (-0.0605, mid - 0.1075, -20.0, 0.036)):
            b.box((0.0030, 0.0004, long), (x, fy - 0.0025, z), "PrintLight", rot=(0, turn, 0), bevel=0.0)
        b.text("CX-2", 0.0120, (0.0260, fy - 0.0004, mid + 0.182), "PrintDark", bold=True)
        b.text("IMAGE STATION", 0.0052, (0.0260, fy - 0.0004, mid + 0.170), "PrintDark")
        # A door over the drives, that is never opened, with its finger grip.
        b.box((0.118, 0.0014, 0.108), (0.0250, fy - 0.0004, mid + 0.098), "PortCavity", bevel=0.0)
        b.box((0.116, 0.0040, 0.106), (0.0250, fy - 0.0014, mid + 0.098), "CorvaneWhite", bevel=0.0012)
        b.box((0.028, 0.0012, 0.0060), (0.0250, fy - 0.0032, mid + 0.0505), "CasePlasticDark", bevel=0.0004)
        b.cyl(0.0105, 0.0030, (0.0620, fy + 0.0005, mid + 0.016), "SilverPlastic", rot=(90, 0, 0), segs=20, bevel=0.0008)
        for name, x in (("Led_Power", 0.0380), ("Led_Hdd", 0.0260)):
            led = m.part(name, weighted=False)
            led.box((0.0060, 0.0020, 0.0026), (x, fy - 0.0006, mid + 0.016), "LedOff", bevel=0.0)
        for i in range(8):
            b.box((0.104, 0.0005, 0.0030), (0.0250, fy - 0.0001, foot + 0.030 + i * 0.0078), "PortCavity", bevel=0.0)
        # The maker's sticker, yellow, square and stuck on in the factory. It is level.
        # Not the yellow of the notes: this one is dull and has a black edge.
        lx, lz = 0.0250, foot + 0.1360
        b.box((0.106, 0.0003, 0.040), (lx, fy - 0.0001, lz), "PrintDark", bevel=0.0)
        b.box((0.1035, 0.0004, 0.0375), (lx, fy - 0.0002, lz), "WarnYellow", bevel=0.0)
        b.text("DO NOT INSTALL UPDATES", 0.0066, (lx, fy - 0.0007, lz + 0.0092), "PrintDark", bold=True)
        b.text("WARRANTY VOID", 0.0066, (lx, fy - 0.0007, lz + 0.0005), "PrintDark", bold=True)
        b.text("Corvane Imaging   Service +44 20 7946 0155", 0.0029, (lx, fy - 0.0007, lz - 0.0110), "PrintDark")
        # And the installer's, on the slope of the case where nobody reads it: the address.
        ax, az = 0.0270, foot + 0.1820
        b.box((0.084, 0.0003, 0.0280), (ax, fy - 0.0001, az), "StickerWhite", rot=(0, 1.6, 0), bevel=0.0)
        m.marker("Label_Address", (ax - 0.0385, fy - 0.0006, az + 0.0110), rot=(0, 1.6, 0))
        m.export(os.path.join(OUT, "xray_pc.glb"))

    kit.Model.export = with_front
    space["build"]("b", "xray_pc.glb")


router_w4()
card_machine()
receipt()
wall_panel()
wall_socket(1, 0.8, ("up", 1.330), 0.022)
wall_socket(2, -1.2, ("down", 0.165), 0.022)
wall_socket(3, 2.1, ("down", 0.165), 0.030)
wall_socket(4, -0.5, ("down", 0.165), 0.022)
wall_socket(5, 0.4, ("down", 0.165), 0.018)
xray_pc()
