"""The disk that Viktor left. Without its tape it is one of those the shop still sells.

    blender -b --factory-startup --python tools/blender/make_disk.py

usb_disk.glb   A 3.5 inch disk in a case of its own, 116 x 186 x 38 mm, lying down with its lamp towards -Y.
               From 2006: silver sides that were plastic all along, a black lid, and a strip of masking tape on it.
               Objects: UsbDisk, Lamp, Tape. Markers: Label_Tape, Cable_Usb, Cable_Power.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = kit.out_dir(sys.argv)
W, D, H = 0.116, 0.186, 0.038
FOOT = 0.0022

m = kit.Model("UsbDisk")
b = m.root
front, back, top = -D / 2, D / 2, FOOT + H

# Four rubber feet, one of which has gone and left its glue.
for x, y in ((-0.045, -0.078), (0.045, -0.078), (0.045, 0.078)):
    b.cyl(0.0055, FOOT, (x, y, FOOT / 2), "RubberBlack", segs=12)
b.box((W, D - 0.006, H - 0.006), (0, 0, FOOT + H / 2 - 0.001), "SilverPlastic", bevel=0.004, segs=3)
b.box((W - 0.010, D - 0.016, 0.004), (0, 0, top - 0.002), "BlackPlastic", bevel=0.0012, segs=2)
# The ends are lids of their own, with a seam round them.
b.box((W - 0.004, 0.006, H - 0.008), (0, front + 0.002, FOOT + H / 2 - 0.001), "BlackPlastic", bevel=0.0016, segs=2)
b.box((W - 0.004, 0.006, H - 0.008), (0, back - 0.002, FOOT + H / 2 - 0.001), "BlackPlastic", bevel=0.0016, segs=2)
# Slots for the warmth down both sides. Fewer than the disk would have liked.
for side in (-1, 1):
    for i in range(9):
        b.box((0.0004, 0.0100, 0.0022), (side * (W / 2 + 0.0001), -0.056 + i * 0.0140, FOOT + H / 2), "PortCavity", bevel=0.0)
# In front: the lamp, and what the maker called it.
b.text("STACKA 250", 0.0062, (-0.046, front - 0.0012, FOOT + 0.0170), "PrintLight", align="LEFT", bold=True)
b.text("USB 2.0", 0.0036, (-0.046, front - 0.0012, FOOT + 0.0090), "PrintLight", align="LEFT")
lamp = m.part("Lamp", weighted=False)
lamp.box((0.0090, 0.0016, 0.0026), (0.041, front - 0.0008, FOOT + 0.0175), "LedOff", bevel=0.0006)
# Behind: power, USB, and a switch.
z = FOOT + H / 2 - 0.001
b.cyl(0.0050, 0.0016, (-0.036, back + 0.0012, z), "BareZinc", rot=(90, 0, 0), segs=14)
b.cyl(0.0032, 0.0018, (-0.036, back + 0.0014, z), "PortCavity", rot=(90, 0, 0), segs=12)
b.box((0.0120, 0.0016, 0.0110), (0.0, back + 0.0010, z), "BareZinc", bevel=0.0004)
b.box((0.0086, 0.0018, 0.0078), (0.0, back + 0.0012, z), "PortCavity", bevel=0.0)
b.box((0.0150, 0.0014, 0.0100), (0.036, back + 0.0010, z), "BlackPlastic", bevel=0.0006)
b.box((0.0060, 0.0030, 0.0070), (0.0385, back + 0.0014, z), "RubberBlack", rot=(6, 0, 0), bevel=0.0006)
m.marker("Cable_Usb", (0.0, back + 0.0020, z))
m.marker("Cable_Power", (-0.036, back + 0.0020, z))
# Torn off the roll by hand, and stuck on by somebody in a hurry.
tape = m.part("Tape", weighted=False)
tape.box((0.094, 0.0190, 0.0002), (0.002, -0.030, top + 0.0002), "MaskingTape", rot=(0, 0, 2.4), bevel=0.0)
tape.box((0.0070, 0.0180, 0.0002), (-0.0485, -0.0318, top + 0.0007), "MaskingTape", rot=(0, 9, 5.0), bevel=0.0)
m.marker("Label_Tape", (0.002, -0.030, top + 0.0005), rot=(0, 0, 2.4))
m.export(os.path.join(OUT, "usb_disk.glb"))
