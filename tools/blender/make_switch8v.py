"""The small switch that can be told things. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_switch8v.py

switch8v.glb       Tallnet S8V, 230 x 130 x 40 mm: the S24V's lights, plate and console port on a case for a shelf, eight ports in one row.
                   Its power supply is outside, as the S8's.
                   Objects: Switch8V, Led_NN and Act_NN (per port), Led_Power, Led_Sys, Led_Mode, and three mode lights that stay dark.
                   Markers: Port_01..Port_08, Cable_Power (behind), Label_Tape (on top, for writing).
"""
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_net_gear.py makes its own models when it is loaded. Only its lights, socket and scratches are wanted here.
_export = kit.Model.export
kit.Model.export = lambda self, path: None
from make_net_gear import HOME, INK, JACK_W, PLATE, STEEL, TURNED, WHITE, light, scratch, serial_port  # noqa: E402
kit.Model.export = _export

OUT = kit.out_dir(sys.argv)


def switch8v():
    m = kit.Model("Switch8V")
    b = m.root
    w, d, h, foot, fascia = 0.230, 0.130, 0.0375, 0.0025, 0.012
    front, top = -d / 2, foot + h
    port_z = foot + 0.0122
    xs = [-0.0290 + i * 0.0140 for i in range(8)]
    edge = JACK_W / 2 + 0.0023
    b.box((w, d - fascia, h), (0, fascia / 2, foot + h / 2), STEEL, bevel=0.0008)
    for x, y in ((-0.098, -0.046), (0.099, -0.047), (-0.097, 0.049), (0.098, 0.048)):
        b.cyl(0.0065, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)
    lo_x, hi_x = xs[0] - edge, xs[-1] + edge
    for lo, hi in ((-w / 2, lo_x), (hi_x, w / 2)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), STEEL, bevel=0.0)
    kit.socket_frame(b, xs, [port_z], front, STEEL, lo_x, hi_x, foot, top, fascia)
    for i, x in enumerate(xs):
        kit.rj45_socket(m, b, i + 1, x, port_z, front, tab_up=False)
        b.text(str(i + 1), 0.0044, (x, front - 0.0003, foot + 0.0222), WHITE, bold=True)
    b.box((hi_x - lo_x - 0.0012, 0.0002, 0.0004), ((lo_x + hi_x) / 2, front - 0.0001, foot + 0.0268), WHITE, bevel=0.0)
    # The plate of bare metal, as the big one has it, with two rivets.
    px = -0.0745
    b.box((0.0600, 0.0016, 0.0310), (px, front - 0.0004, foot + h / 2), PLATE, bevel=0.0005)
    y = front - 0.0015
    b.text("tallnet", 0.0098, (px - 0.0255, y, foot + 0.0268), INK, align="LEFT", bold=True)
    b.box((0.0512, 0.0002, 0.0004), (px, y + 0.0001, foot + 0.0204), INK, bevel=0.0)
    b.text("S8V", 0.0074, (px - 0.0255, y, foot + 0.0146), INK, align="LEFT", bold=True)
    b.text("managed switch", 0.0033, (px - 0.0252, y, foot + 0.0078), INK, align="LEFT")
    b.text("8 x 10/100", 0.0033, (px + 0.0256, y, foot + 0.0078), INK, align="RIGHT")
    for x, z in ((px - 0.0278, foot + 0.0322), (px + 0.0278, foot + 0.0054)):
        b.cyl(0.0011, 0.0005, (x, front - 0.0011, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # The lights over the ports, in a dark strip, with their button at the end.
    sx = -0.0310
    b.box((0.0720, 0.0008, 0.0062), (sx + 0.0290, front - 0.0001, foot + 0.0306), "ScreenBezel", bevel=0.0003)
    for i, (name, label) in enumerate((("Led_Power", "PWR"), ("Led_Sys", "SYS"), ("Led_Mode", "LINK"), ("Mode_Speed", "SPD"), ("Mode_Duplex", "DUP"), ("Mode_Vlan", "VLAN"))):
        x = sx + i * 0.0104 + (0.0040 if i >= 2 else 0.0)
        light(m, name, x, foot + 0.0298, front - 0.0004, 0.0034, 0.0017)
        b.text(label, 0.0023, (x, front - 0.0006, foot + 0.0324), WHITE)
    b.lathe([(0.0036, 0), (0.0050, 0), (0.0048, 0.0008), (0.0036, 0.0008)], PLATE, (0.0520, front, foot + 0.0306), rot=(90, 0, 0), segs=16)
    b.cyl(0.0034, 0.0014, (0.0520, front, foot + 0.0306), "AdapterGrey", rot=(90, 0, 0), segs=14, bevel=0.0004)
    serial_port(b, 0.0960, foot + 0.0128, front)
    b.text("CONSOLE", 0.0028, (0.0960, front - 0.0003, foot + 0.0234), WHITE, bold=True)
    b.text("9600 8N1", 0.0022, (0.0960, front - 0.0003, foot + 0.0290), WHITE)
    for side in (-1, 1):        # air, and two holes a side for the bracket that is still in its bag
        for i in range(9):
            b.box((0.0003, 0.0024, 0.018), (side * (w / 2 + 0.00005), -0.016 + i * 0.0068, foot + h / 2), "PortCavity", bevel=0.0)
        for z in (0.011, 0.027):
            b.cyl(0.0019, 0.0002, (side * (w / 2 + 0.00005), -0.044, foot + z), "PortCavity", rot=(0, side * 90, 0), segs=8)
    b.box((w + 0.0004, 0.0006, 0.0003), (0, front + fascia + 0.0030, top), "PortCavity", bevel=0.0)
    for i in range(12):
        b.box((0.0018, 0.030, 0.0003), (0.030 + i * 0.0056, 0.030, top), "PortCavity", bevel=0.0)
    b.box((0.078, 0.018, 0.0002), (-0.058, -0.028, top + 0.0001), "MaskingTape", rot=(0, 0, -1.4), bevel=0.0)
    m.marker("Label_Tape", (-0.058, -0.028, top + 0.0004), rot=(0, 0, -1.4))
    scratch(b, [(0.022, -0.041, top + 0.00005), (0.034, -0.038, top + 0.00005), (0.041, -0.0385, top + 0.00005)], 0.0004)
    # Behind: power in, and the type print.
    b.xform = TURNED
    jx, jz = -0.080, foot + 0.0150
    b.cyl(0.0050, 0.0006, (jx, front + 0.0001, jz), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.cyl(0.0042, 0.015, (jx, front - 0.0002, jz), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0026, 0.009, (jx, front - 0.0150, jz), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jx, front - 0.0235, jz), xform=TURNED)
    b.text("12V DC  1A", 0.0026, (jx + 0.012, front - 0.0003, jz + 0.004), WHITE, align="LEFT")
    b.text("tallnet S8V   S/N TV8 0811 0342", 0.0024, (jx + 0.012, front - 0.0003, jz - 0.003), WHITE, align="LEFT")
    b.xform = HOME
    m.export(os.path.join(OUT, "switch8v.glb"))


switch8v()
