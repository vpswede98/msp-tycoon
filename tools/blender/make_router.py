"""Tallnet R2: a small two-port router, bought used with the switch. Exports router.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_router.py

Front faces -Y. Origin at the bottom centre, under the rubber feet.
It has two routed Ethernet ports and nothing else: ETH 0 (Port_01) and ETH 1 (Port_02).
Objects: Router, Led_01, Act_01, Led_02, Act_02, Led_Power.
Markers: Port_01, Port_02, Cable_Power (rear), Label_Tape (top).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

W, D, H = 0.250, 0.160, 0.044
FOOT = 0.003
FRONT = -D / 2
FASCIA = 0.012
PORT_Z = FOOT + 0.0205
PORT_X = (0.004, 0.049)  # 45 mm apart, so two fingers fit

m = kit.Model("Router")
body = m.root

body.box((W, D - FASCIA, H), (0, FASCIA / 2, FOOT + H / 2), "RackSteel", bevel=0.0008)
for x, y in ((-0.100, -0.055), (0.101, -0.056), (-0.099, 0.058), (0.100, 0.057)):
    body.cyl(0.007, FOOT + 0.0005, (x, y, 0), "RubberBlack", segs=12)

# Front panel: solid left and right, a frame with two openings between.
edge = 0.0117 / 2 + 0.006
x_lo, x_hi = PORT_X[0] - edge, PORT_X[1] + edge
for lo, hi in ((-W / 2, x_lo), (x_hi, W / 2)):
    body.box((hi - lo, FASCIA, H), ((lo + hi) / 2, FRONT + FASCIA / 2, FOOT + H / 2), "RackSteel", bevel=0.0)
kit.socket_frame(body, list(PORT_X), [PORT_Z], FRONT, "RackSteel", x_lo, x_hi, FOOT, FOOT + H, FASCIA)
for index, x in enumerate(PORT_X):
    kit.rj45_socket(m, body, index + 1, x, PORT_Z, FRONT, tab_up=False)
    body.text("ETH %d" % index, 0.0046, (x, FRONT - 0.0003, FOOT + 0.0345), "PrintLight", bold=True)
# A thin printed bracket joins the two labels, as on the real thing.
body.box((0.070, 0.0002, 0.0005), ((PORT_X[0] + PORT_X[1]) / 2, FRONT - 0.0002, FOOT + 0.0398), "PrintLight", bevel=0.0)

# Left: wordmark, model, power light.
body.text("tallnet", 0.0085, (-0.082, FRONT - 0.0003, FOOT + 0.0300), "PrintLight", bold=True)
body.text("R2", 0.0050, (-0.1005, FRONT - 0.0003, FOOT + 0.0185), "PrintLight")
body.text("ROUTER", 0.0028, (-0.079, FRONT - 0.0003, FOOT + 0.0185), "PrintLight")
body.text("PWR", 0.0026, (-0.0895, FRONT - 0.0003, FOOT + 0.0090), "PrintLight")
power = m.part("Led_Power", weighted=False)
power.box((0.0042, 0.002, 0.0022), (-0.1010, FRONT - 0.0004, FOOT + 0.0090), "LedOff", bevel=0.0)

# Right: vent slots.
for i in range(8):
    body.box((0.0022, 0.0004, 0.020), (0.074 + i * 0.0061, FRONT - 0.0001, FOOT + 0.0220), "PortCavity", bevel=0.0)

# Rear: power inlet only.
body.box((0.030, 0.002, 0.022), (0.085, D / 2, FOOT + H / 2), "BlackPlastic", bevel=0.0005)
body.box((0.022, 0.0006, 0.015), (0.085, D / 2 + 0.0011, FOOT + H / 2), "PortCavity", bevel=0.0)
m.marker("Cable_Power", (0.085, D / 2 + 0.0015, FOOT + H / 2))

# Top: the old owner's sticker and tape for a new label.
top = FOOT + H
body.box((0.040, 0.017, 0.0002), (0.082, 0.040, top + 0.0001), "StickerWhite", rot=(0, 0, 4.0), bevel=0.0)
body.text("STV 04418", 0.0034, (0.082, 0.0365, top + 0.0003), "PrintDark", rot=(-90, 0, 4.0))
for i, w in enumerate((0.0004, 0.0012, 0.0008, 0.0004, 0.0008, 0.0004, 0.0012, 0.0004, 0.0008, 0.0012, 0.0004, 0.0008)):
    body.box((w, 0.0055, 0.00005), (0.0675 + i * 0.0026, 0.0445, top + 0.00025), "PrintDark", rot=(0, 0, 4.0), bevel=0.0)
body.box((0.074, 0.019, 0.0002), (-0.052, -0.046, top + 0.0001), "MaskingTape", rot=(0, 0, -3.0), bevel=0.0)
m.marker("Label_Tape", (-0.052, -0.046, top + 0.0004), rot=(0, 0, -3.0))

m.export(os.path.join(kit.out_dir(sys.argv), "router.glb"))
