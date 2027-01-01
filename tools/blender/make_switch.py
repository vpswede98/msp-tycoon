"""Tallnet S24: a 24-port unmanaged 1U switch, bought used. Exports switch.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_switch.py

Front faces -Y. Origin at the bottom centre, under the rubber feet.
Ports are numbered like a real switch: odd on top, even below, left to right.
Objects: Switch, Led_NN and Act_NN (per port), Led_Power. Markers: Port_NN, Label_Tape.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

W, D, H = 0.440, 0.200, 0.0444
FOOT = 0.003
FRONT = -D / 2
FASCIA = 0.012
PITCH = 0.014
ROW_Z = (FOOT + 0.02775, FOOT + 0.01325)  # top row, bottom row
LAMP_Z = (FOOT + 0.0420, FOOT + 0.0349)  # the lights of both rows, over the top one: the upper lights belong to the upper ports

m = kit.Model("Switch")
body = m.root

# Chassis behind the front panel, and four rubber feet that are not quite in a rectangle.
body.box((W, D - FASCIA, H), (0, FASCIA / 2, FOOT + H / 2), "RackSteel", bevel=0.0008)
for x, y in ((-0.195, -0.070), (0.196, -0.071), (-0.194, 0.078), (0.195, 0.076)):
    body.cyl(0.007, FOOT + 0.0005, (x, y, 0), "RubberBlack", segs=12)

# Two blocks of six columns.
columns = []
x0 = -0.150 + 0.0023 + 0.0117 / 2
for col in range(12):
    columns.append(x0 + col * PITCH + (0.008 if col >= 6 else 0.0))
blocks = (columns[:6], columns[6:])
edge = 0.0117 / 2 + 0.0023
solid = [(-W / 2, blocks[0][0] - edge), (blocks[0][-1] + edge, blocks[1][0] - edge), (blocks[1][-1] + edge, W / 2)]
for lo, hi in solid:
    body.box((hi - lo, FASCIA, H), ((lo + hi) / 2, FRONT + FASCIA / 2, FOOT + H / 2), "RackSteel", bevel=0.0)
for block in blocks:
    kit.socket_frame(body, block, ROW_Z, FRONT, "RackSteel",
                     block[0] - edge, block[-1] + edge, FOOT, FOOT + H, FASCIA)

for col, x in enumerate(columns):
    for row in range(2):
        number = col * 2 + row + 1
        kit.rj45_socket(m, body, number, x, ROW_Z[row], FRONT, tab_up=(row == 0), lamp_z=LAMP_Z[row])
        point = -0.0009 if row == 0 else 0.0009  # up for the upper port, down for the lower
        body.poly([(x - 0.0009, FRONT - 0.0003, LAMP_Z[row] + point), (x + 0.0009, FRONT - 0.0003, LAMP_Z[row] + point),
                   (x, FRONT - 0.0003, LAMP_Z[row] - point)][::-1 if row else 1], "PrintLight")
        label_z = FOOT + H - 0.0056 if row == 0 else FOOT + 0.0040
        body.text(str(number), 0.0034, (x, FRONT - 0.0003, label_z), "PrintLight")

# Left of the ports: wordmark, model, power light.
body.text("tallnet", 0.0085, (-0.186, FRONT - 0.0003, FOOT + 0.0300), "PrintLight", bold=True)
body.text("S24", 0.0048, (-0.203, FRONT - 0.0003, FOOT + 0.0190), "PrintLight")
body.text("10/100", 0.0030, (-0.181, FRONT - 0.0003, FOOT + 0.0190), "PrintLight")
body.text("PWR", 0.0026, (-0.193, FRONT - 0.0003, FOOT + 0.0090), "PrintLight")
power = m.part("Led_Power", weighted=False)
power.box((0.0042, 0.002, 0.0022), (-0.2045, FRONT - 0.0004, FOOT + 0.0090), "LedOff", bevel=0.0)

# Right of the ports: vent slots.
for i in range(16):
    body.box((0.0022, 0.0004, 0.020), (0.070 + i * 0.0061, FRONT - 0.0001, FOOT + 0.0225), "PortCavity", bevel=0.0)

# Rack ears with two fixing holes each. They were never used in a rack here.
for side in (-1, 1):
    x = side * (W / 2 + 0.0106)
    body.box((0.0213, 0.002, H), (x, FRONT + 0.001, FOOT + H / 2), "RackSteel", bevel=0.0005)
    body.box((0.002, 0.030, H), (side * (W / 2 + 0.001), FRONT + 0.016, FOOT + H / 2), "RackSteel", bevel=0.0004)
    for z in (0.00635, 0.03810):
        body.cyl(0.0035, 0.0003, (x + side * 0.002, FRONT - 0.00005, FOOT + z), "PortCavity", rot=(90, 0, 0), segs=12)

# Back: power inlet. Top: the old owner's inventory sticker, put on by hand, and tape for a new label.
body.box((0.030, 0.002, 0.022), (0.170, D / 2, FOOT + H / 2), "BlackPlastic", bevel=0.0005)
top = FOOT + H
body.box((0.040, 0.017, 0.0002), (0.168, -0.062, top + 0.0001), "StickerWhite", rot=(0, 0, -3.5), bevel=0.0)
body.text("STV 04417", 0.0034, (0.1685, -0.0655, top + 0.0003), "PrintDark", rot=(-90, 0, -3.5))
for i, w in enumerate((0.0008, 0.0004, 0.0012, 0.0004, 0.0008, 0.0012, 0.0004, 0.0008, 0.0004, 0.0012, 0.0008, 0.0004)):
    body.box((w, 0.0055, 0.00005), (0.1535 + i * 0.0026, -0.0575, top + 0.00025), "PrintDark", rot=(0, 0, -3.5), bevel=0.0)
body.box((0.078, 0.019, 0.0002), (-0.118, -0.058, top + 0.0001), "MaskingTape", rot=(0, 0, 2.5), bevel=0.0)
m.marker("Label_Tape", (-0.118, -0.058, top + 0.0004), rot=(0, 0, 2.5))

m.export(os.path.join(kit.out_dir(sys.argv), "switch.glb"))
