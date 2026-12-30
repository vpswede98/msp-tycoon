"""Tallnet R3, a router from 2003: 188 x 132 x 34 mm, the grey-beige of the PCs it was sold with, and a dark lid.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_router_r3.py

router_r3.glb  Origin at the bottom centre, under the feet. The side with the sockets faces -Y. The sockets are where
               the R5 and the R8 have theirs, so that an R8 can stand in its place with the cables in: INTERNET is
               Port_01, LAN 1 to 4 are Port_02 to Port_05. Cable_Power is where the lead goes in.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
HOME = kit._matrix((0, 0, 0), (0, 0, 0))
TURNED = kit._matrix((0, 0, 0), (0, 0, 180))
JACK_W, JACK_H = 0.0117, 0.0105
BODY, LID, INK = "CasePlastic", "TallnetOld", "PrintDark"


def router_r3():
    m = kit.Model("RouterR3")
    b = m.root
    front, foot, fascia = -0.070, 0.003, 0.012
    port_z, wan_x, lan_x = foot + 0.0125, -0.036, (0.0, 0.0155, 0.031, 0.0465)
    edge = JACK_W / 2 + 0.0019
    lo_x, hi_x, back, h = -0.100, 0.088, 0.062, 0.027
    mid, y = (lo_x + hi_x) / 2, front - 0.0003
    b.box((hi_x - lo_x, back - front - fascia, h), (mid, (front + fascia + back) / 2, foot + h / 2), BODY, bevel=0.003, segs=2)
    for px, py in ((-0.084, -0.052), (0.073, -0.052), (-0.084, 0.046), (0.072, 0.045)):
        b.cyl(0.006, foot + 0.0005, (px, py, 0), "RubberBlack", segs=10)
    # A lid that stands out like a roof, with a dip where a thumb is meant to go.
    b.box((hi_x - lo_x - 0.004, back - front - 0.004, 0.0012), (mid, (front + back) / 2, foot + h + 0.0004), "PortCavity", bevel=0.0)
    b.box((hi_x - lo_x + 0.006, back - front + 0.004, 0.0055), (mid, (front + back) / 2, foot + h + 0.0037), LID, bevel=0.0025, segs=2)
    top = foot + h + 0.0065
    wan_lo, wan_hi, lan_lo, lan_hi = wan_x - edge, wan_x + edge, lan_x[0] - edge, lan_x[-1] + edge
    for lo, hi in ((lo_x, wan_lo), (wan_hi, lan_lo), (lan_hi, hi_x)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), BODY, bevel=0.0)
    kit.socket_frame(b, [wan_x], [port_z], front, BODY, wan_lo, wan_hi, foot, foot + h, fascia)
    kit.socket_frame(b, list(lan_x), [port_z], front, BODY, lan_lo, lan_hi, foot, foot + h, fascia)
    kit.rj45_socket(m, b, 1, wan_x, port_z, front, tab_up=False)
    b.text("INTERNET", 0.0044, (wan_x, y, foot + 0.0235), INK, bold=True)
    for i, x in enumerate(lan_x):
        kit.rj45_socket(m, b, i + 2, x, port_z, front, tab_up=False)
        b.text("LAN %d" % (i + 1), 0.0042, (x, y, foot + 0.0235), INK, bold=True)
    b.box((0.0008, 0.0002, 0.0190), ((wan_hi + lan_lo) / 2, front - 0.0001, foot + 0.0135), INK, bevel=0.0)
    jack_x, jack_z = -0.083, foot + 0.0125
    b.cyl(0.0052, 0.0006, (jack_x, front + 0.0001, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=12)
    b.cyl(0.0044, 0.016, (jack_x, front - 0.0002, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (jack_x, front - 0.0160, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jack_x, front - 0.0255, jack_z))
    b.text("9V AC", 0.0028, (jack_x, y, foot + 0.0235), INK)
    b.cyl(0.0013, 0.0003, (-0.0635, front - 0.00005, foot + 0.0105), "PortCavity", rot=(90, 0, 0), segs=8)
    b.text("RESET", 0.0021, (-0.0635, y, foot + 0.0160), INK)
    lx, lz = 0.0705, foot + 0.0140
    b.box((0.0270, 0.0002, 0.0190), (lx, front - 0.0001, lz), "StickerWhite", rot=(0, 1.8, 0), bevel=0.0)
    for text, size, dz in (("tallnet R3", 0.0032, 0.0052), ("9V AC  0,8A", 0.0020, 0.0012), ("S/N T3 0310 7741", 0.0018, -0.0020)):
        b.text(text, size, (lx - 0.0118, y, lz + dz), INK, rot=(0, 1.8, 0), align="LEFT", bold=size > 0.003)
    marks.barcode(b, lx - 0.0118, lz - 0.0065, 0.0030, INK, y, seed=17, bars=15, unit=0.00036)
    # The lights are on the other long side, under a smoked strip.
    b.xform = TURNED
    turned_front = -back
    b.box((0.104, 0.0008, 0.0084), (-0.020, turned_front - 0.0002, foot + 0.0165), "ScreenBezel", bevel=0.0004)
    for name, x, label in (("Led_Power", -0.060, "PWR"), ("Front_Wan", -0.040, "INTERNET"), ("Front_1", -0.016, "1"), ("Front_2", -0.003, "2"), ("Front_3", 0.010, "3"), ("Front_4", 0.023, "4")):
        led = m.part(name, weighted=False)
        led.xform = TURNED
        led.box((0.0040, 0.0012, 0.0026), (x, turned_front - 0.0008, foot + 0.0165), "LedOff", bevel=0.0)
        b.text(label, 0.0022, (x, turned_front - 0.0003, foot + 0.0090), INK)
    b.text("tallnet", 0.0074, (0.062, turned_front - 0.0003, foot + 0.0155), INK, bold=True)
    b.xform = HOME
    for i in range(9):
        b.box((0.0020, 0.050 - 0.004 * abs(i - 4), 0.0003), (-0.062 + i * 0.0070, 0.004, top), "PortCavity", bevel=0.0)
    b.text("tallnet", 0.0105, (0.048, 0.040, top + 0.0002), "PrintLight", rot=(-90, 0, 180), bold=True)
    m.export(os.path.join(OUT, "router_r3.glb"))


router_r3()
print("R3_OK")
