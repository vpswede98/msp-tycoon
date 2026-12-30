"""Lumera L190S: a 19-inch 5:4 LCD monitor from about 2006. Exports monitor.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_monitor.py

Front faces -Y. Origin at the bottom centre of the foot. The head leans back 5 degrees.
Objects: Monitor, Screen (flat, UV 0 to 1, material ScreenGlass: the game puts the
PC's picture here), Led_Power.
Markers: Cable_Vga, Cable_Power (under the bulge at the back), Screen_Centre.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Matrix  # noqa: E402

SCREEN_W, SCREEN_H = 0.376, 0.301
SIDE, TOP_B, BOTTOM_B = 0.018, 0.018, 0.026
OUT_W = SCREEN_W + 2 * SIDE
OUT_H = SCREEN_H + TOP_B + BOTTOM_B
HEAD_Z = 0.088          # underside of the head above the desk
FRONT = -0.030          # front face of the bezel
FRAME_D = 0.014
SCREEN_Z = HEAD_Z + BOTTOM_B + SCREEN_H / 2

m = kit.Model("Monitor")
body = m.root

pivot = (0.0, 0.0, 0.20)
TILT = (Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(-5), 4, "X")
        @ Matrix.Translation((-pivot[0], -pivot[1], -pivot[2])))
body.xform = TILT

# Bezel: four pieces around the panel, so the panel sits 2 mm back.
fy = FRONT + FRAME_D / 2
body.box((OUT_W, FRAME_D, TOP_B), (0, fy, HEAD_Z + OUT_H - TOP_B / 2), "ScreenBezel", bevel=0.002)
body.box((OUT_W, FRAME_D, BOTTOM_B), (0, fy, HEAD_Z + BOTTOM_B / 2), "ScreenBezel", bevel=0.002)
for side in (-1, 1):
    body.box((SIDE, FRAME_D, SCREEN_H + 0.004), (side * (SCREEN_W / 2 + SIDE / 2), fy, SCREEN_Z), "ScreenBezel", bevel=0.002)
# Silver trim strip under the panel, as on many monitors of the time.
body.box((OUT_W - 0.004, 0.0012, 0.0045), (0, FRONT - 0.0003, HEAD_Z + 0.0035), "SilverPlastic", bevel=0.0004)

# Housing behind the bezel, and the bulge that holds the electronics.
body.box((OUT_W - 0.002, 0.030, OUT_H - 0.002), (0, FRONT + FRAME_D + 0.013, HEAD_Z + OUT_H / 2), "ScreenBezel", bevel=0.005, segs=2)
body.box((0.300, 0.034, 0.215), (0, 0.027, HEAD_Z + OUT_H / 2 + 0.005), "BlackPlastic", bevel=0.012, segs=2)
for i in range(11):
    body.box((0.200, 0.0005, 0.0022), (0, 0.0442, HEAD_Z + OUT_H / 2 + 0.050 + i * 0.0052), "PortCavity", bevel=0.0)
# Rating label on the back, a little crooked.
body.box((0.070, 0.0003, 0.040), (0.060, 0.0442, HEAD_Z + 0.120), "StickerWhite", rot=(0, 1.2, 0), bevel=0.0)

# Panel.
screen = m.part("Screen", weighted=False)
screen.xform = TILT
screen.quad(SCREEN_W, SCREEN_H, (0, FRONT + 0.002, SCREEN_Z), "ScreenGlass")
m.marker("Screen_Centre", (0, FRONT + 0.002, SCREEN_Z), xform=TILT)

# Buttons, power light and printing.
for i in range(4):
    body.box((0.0085, 0.0016, 0.0032), (0.108 + i * 0.0145, FRONT - 0.0006, HEAD_Z + 0.0130), "SilverPlastic", bevel=0.0005)
body.cyl(0.0048, 0.0016, (0.174, FRONT, HEAD_Z + 0.0130), "SilverPlastic", rot=(90, 0, 0), segs=14)
led = m.part("Led_Power", weighted=False)
led.xform = TILT
led.box((0.0045, 0.0014, 0.0018), (0.188, FRONT - 0.0005, HEAD_Z + 0.0130), "LedOff", bevel=0.0)
body.text("LUMERA", 0.0078, (0, FRONT - 0.0003, HEAD_Z + 0.0150), "PrintLight")
body.text("L190S", 0.0040, (0.176, FRONT - 0.0003, HEAD_Z + OUT_H - TOP_B / 2), "PrintLight")
body.text("MENU", 0.0019, (0.108, FRONT - 0.0003, HEAD_Z + 0.0185), "PrintLight")
body.text("AUTO", 0.0019, (0.1515, FRONT - 0.0003, HEAD_Z + 0.0185), "PrintLight")

# Connectors point down under the bulge.
m.marker("Cable_Vga", (-0.055, 0.030, HEAD_Z + OUT_H / 2 - 0.1025), xform=TILT)
m.marker("Cable_Power", (0.050, 0.030, HEAD_Z + OUT_H / 2 - 0.1025), xform=TILT)
body.box((0.034, 0.014, 0.004), (-0.055, 0.030, HEAD_Z + OUT_H / 2 - 0.1035), "ConnBlue", bevel=0.001)
body.box((0.028, 0.018, 0.004), (0.050, 0.030, HEAD_Z + OUT_H / 2 - 0.1035), "PortCavity", bevel=0.001)

# Neck and foot do not tilt.
body.xform = Matrix.Identity(4)
body.box((0.072, 0.026, 0.175), (0, 0.040, 0.0975), "BlackPlastic", rot=(-6, 0, 0), bevel=0.006, segs=2)
body.lathe([(0, 0), (0.106, 0), (0.111, 0.004), (0.104, 0.011), (0.060, 0.015), (0, 0.016)],
           "ScreenBezel", loc=(0, 0.012, 0), scale=(1.0, 0.74, 1.0), segs=40)
body.lathe([(0.030, 0.0145), (0.052, 0.0145), (0.050, 0.019), (0.030, 0.021), (0, 0.021)],
           "BlackPlastic", loc=(0, 0.040, 0), scale=(1.2, 0.6, 1.0), segs=24)

m.export(os.path.join(kit.out_dir(sys.argv), "monitor.glb"))
