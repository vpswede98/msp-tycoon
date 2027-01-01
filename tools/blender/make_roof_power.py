"""The little box that gives an antenna on a roof its power. One stands in our office and one in the garage.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_roof_power.py

radio_power.glb    Tallnet L5's power box, 50 x 98 x 30 mm, the same as the two in the carton from Gävle.
                   Origin at the bottom centre. The side with the network socket faces -Y (Port_01), and the
                   cable to the antenna goes in at the other end, +Y (Port_02).
                   Objects: RadioPower, Led_01, Act_01, Led_02, Act_02, Led_Power, Led_Link (the two hear each other).
                   Markers: Port_01, Port_02, Tab_01, Tab_02, Cable_Power (on the +X side, by the back).
"""
import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit
from mathutils import Matrix

OUT = kit.out_dir(sys.argv)
HOME = Matrix.Identity(4)
TURNED = Matrix.Rotation(math.pi, 4, "Z")
JACK_W = 0.0117


def radio_power():
    m = kit.Model("RadioPower")
    b = m.root
    w, d, h, foot, face = 0.050, 0.098, 0.0295, 0.0008, 0.014
    front = -d / 2
    port_z = foot + 0.0110
    b.box((w, d - 2 * face, h), (0, 0, foot + h / 2), "BlackPlastic", bevel=0.0022, segs=2)
    for x in (-0.018, 0.018):
        for y in (-0.036, 0.036):
            b.cyl(0.0038, foot + 0.0004, (x, y, 0), "RubberBlack", segs=10)
    for index, turn, word in ((1, HOME, "LAN"), (2, TURNED, "RADIO")):
        b.xform = turn
        edge = JACK_W / 2 + 0.0022
        for lo, hi in ((-w / 2, -edge), (edge, w / 2)):
            b.box((hi - lo, face, h), ((lo + hi) / 2, front + face / 2, foot + h / 2), "BlackPlastic", bevel=0.0009)
        kit.socket_frame(b, [0.0], [port_z], front, "BlackPlastic", -edge, edge, foot, foot + h, face)
        kit.rj45_socket(m, b, index, 0.0, port_z, front, tab_up=False)
        b.text(word, 0.0040, (0, front - 0.0003, foot + 0.0245), "PrintLight", bold=True)
    # On the top the same label as on those in the carton, and the two lamps in front of it.
    top = foot + h
    b.xform = Matrix.Translation((0, 0.012, top + 0.0001)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    b.box((0.038, 0.0003, 0.046), (0, 0, 0), "StickerWhite", bevel=0.0)
    b.text("tallnet L5", 0.0066, (0, -0.0003, 0.0145), "PrintDark", bold=True)
    b.text("48V to radio", 0.0046, (0, -0.0003, 0.0060), "PrintDark")
    b.poly([(-0.0150, -0.0003, -0.0050), (0.0090, -0.0003, -0.0050), (0.0090, -0.0003, -0.0026), (-0.0150, -0.0003, -0.0026)], "PrintRed")
    b.poly([(0.0090, -0.0003, -0.0074), (0.0155, -0.0003, -0.0038), (0.0090, -0.0003, -0.0002)], "PrintRed")
    b.text("Not for a computer", 0.0030, (0, -0.0003, -0.0150), "PrintDark")
    b.xform = Matrix.Translation((0, -0.026, top + 0.0001)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    for name, x, word in (("Led_Power", -0.0105, "PWR"), ("Led_Link", 0.0105, "LINK")):
        lamp = m.part(name, weighted=False)
        lamp.xform = b.xform
        lamp.cyl(0.0024, 0.0016, (x, -0.0003, 0.0035), "LedOff", rot=(90, 0, 0), segs=14, bevel=0.0004)
        b.text(word, 0.0034, (x, -0.0002, -0.0045), "PrintLight", bold=True)
    b.xform = HOME
    # The lead goes in at the side, near the back.
    b.cyl(0.0040, 0.0060, (w / 2 + 0.0020, 0.030, foot + 0.0110), "BlackPlastic", rot=(0, 90, 0), segs=12, bevel=0.0008)
    m.marker("Cable_Power", (w / 2 + 0.0045, 0.030, foot + 0.0110), rot=(0, 90, 0))
    m.export(os.path.join(OUT, "radio_power.glb"))


radio_power()
print("ROOF_POWER_OK")
