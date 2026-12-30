"""Lumera C170: a beige 17 inch CRT monitor. Exports crt_monitor.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_crt_monitor.py

Front faces -Y. Origin at the bottom centre of the foot.
Objects: CrtMonitor, Screen (quad, 0.325 x 0.244, UV 0..1), Led_Power.
Markers: Screen_Centre, Cable_Vga, Cable_Power (both at the back).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Matrix  # noqa: E402

SW, SH = 0.325, 0.244          # visible picture
SIDE, TOPB, BOTB = 0.036, 0.032, 0.058
FW, FH = SW + 2 * SIDE, SH + TOPB + BOTB   # 0.397 x 0.334
BASE_Z = 0.052                 # underside of the housing
FRONT = -0.205
RIM = 0.034                    # depth of the front frame
BOX = 0.085                    # depth of the straight part behind it
DEPTH = 0.415

m = kit.Model("CrtMonitor")
body = m.root
screen_z = BASE_Z + BOTB + SH / 2

# Front frame round the tube, built from four pieces so the screen sits back.
y = FRONT + RIM / 2
body.box((FW, RIM, TOPB), (0, y, BASE_Z + FH - TOPB / 2), "CasePlastic", bevel=0.004, segs=2)
body.box((FW, RIM, BOTB), (0, y, BASE_Z + BOTB / 2), "CasePlastic", bevel=0.004, segs=2)
for side in (-1, 1):
    body.box((SIDE, RIM, SH + 0.004), (side * (SW / 2 + SIDE / 2), y, screen_z), "CasePlastic", bevel=0.004, segs=2)
# Dark inner lip, then the glass.
for side in (-1, 1):
    body.box((0.004, 0.010, SH), (side * (SW / 2 - 0.002), FRONT + 0.011, screen_z), "BlackPlastic", bevel=0.0)
    body.box((SW, 0.010, 0.004), (0, FRONT + 0.011, screen_z + side * (SH / 2 - 0.002)), "BlackPlastic", bevel=0.0)
screen = m.part("Screen", weighted=False)
screen.quad(SW, SH, (0, FRONT + 0.007, screen_z), "ScreenGlass")
m.marker("Screen_Centre", (0, FRONT + 0.007, screen_z))

# Straight housing behind the frame.
body.box((FW - 0.004, BOX, FH - 0.004), (0, FRONT + RIM + BOX / 2 - 0.002, BASE_Z + FH / 2), "CasePlastic", bevel=0.006, segs=2)

# The tapering back: a four-sided lathe turned so its flat sides line up with the housing.
taper_y = FRONT + RIM + BOX - 0.004
length = DEPTH - (RIM + BOX) + 0.004
r2 = math.sqrt(2.0)
body.xform = (Matrix.Translation((0, taper_y, BASE_Z + FH / 2 - 0.006))
              @ Matrix.Rotation(math.radians(-90), 4, "X")
              @ Matrix.Diagonal((FW - 0.012, FH - 0.016, 1.0, 1.0))
              @ Matrix.Rotation(math.radians(45), 4, "Z"))
body.lathe([(0, 0), (0.5 * r2, 0), (0.455 * r2, length * 0.22), (0.34 * r2, length * 0.72), (0.29 * r2, length * 0.96),
            (0.27 * r2, length), (0, length)], "CasePlastic", segs=4)
body.xform = Matrix.Identity(4)
back_y = taper_y + length
# Vent slots along the top of the taper, and a rating label on the back.
for i in range(9):
    along = (0.030 + i * 0.016) / length
    # They lie in the plastic, which falls in two slopes: the same numbers as the lathe above.
    (s0, h0), (s1, h1) = ((0.0, 0.5), (0.22, 0.455)) if along < 0.22 else ((0.22, 0.455), (0.72, 0.34)) if along < 0.72 else ((0.72, 0.34), (0.96, 0.29))
    half = (h0 + (h1 - h0) * (along - s0) / (s1 - s0)) * (FH - 0.016)
    fall = math.degrees(math.atan2((h1 - h0) * (FH - 0.016), (s1 - s0) * length))
    body.box((0.20 - i * 0.008, 0.005, 0.0012), (0, taper_y + along * length, BASE_Z + FH / 2 - 0.006 + half), "PortCavity", rot=(fall, 0, 0), bevel=0.0)
body.box((0.070, 0.0004, 0.045), (0.0, back_y + 0.0002, BASE_Z + FH / 2 + 0.01), "StickerWhite", bevel=0.0)
body.text("LUMERA C170", 0.0045, (0.0, back_y + 0.0005, BASE_Z + FH / 2 + 0.022), "PrintDark", rot=(0, 0, 180))
body.text("230 V ~ 50 Hz 1.2 A", 0.0030, (0.0, back_y + 0.0005, BASE_Z + FH / 2 + 0.012), "PrintDark", rot=(0, 0, 180))
# Connectors at the back, low.
conn_z = BASE_Z + FH / 2 - 0.060
body.box((0.030, 0.004, 0.022), (0.045, back_y + 0.001, conn_z), "BlackPlastic", bevel=0.0006)
body.box((0.022, 0.004, 0.012), (-0.045, back_y + 0.001, conn_z), "BlackPlastic", bevel=0.0006)
m.marker("Cable_Power", (0.045, back_y + 0.003, conn_z))
m.marker("Cable_Vga", (-0.045, back_y + 0.003, conn_z))

# Controls under the screen: four small buttons, a power button and its light.
btn_z = BASE_Z + 0.020
for i in range(4):
    body.box((0.011, 0.003, 0.0055), (0.030 + i * 0.019, FRONT - 0.0008, btn_z), "CasePlasticDark", bevel=0.0008)
body.cyl(0.0085, 0.003, (0.143, FRONT, btn_z + 0.001), "CasePlasticDark", rot=(90, 0, 0), segs=18, bevel=0.0008)
led = m.part("Led_Power", weighted=False)
led.box((0.0060, 0.002, 0.0026), (0.120, FRONT - 0.0005, btn_z + 0.001), "LedOff", bevel=0.0)
body.text("LUMERA", 0.0085, (-0.105, FRONT - 0.0004, BASE_Z + 0.034), "PrintDark", bold=True)
body.text("C170", 0.0040, (0.160, FRONT - 0.0004, BASE_Z + FH - 0.016), "PrintDark")

# Tilt-and-swivel foot.
body.lathe([(0, 0), (0.128, 0), (0.132, 0.004), (0.126, 0.012), (0.085, 0.022), (0, 0.022)], "CasePlastic",
           loc=(0, -0.045, 0), scale=(1.0, 0.86, 1.0), segs=32)
body.lathe([(0.092, 0.020), (0.098, 0.034), (0.090, 0.058), (0, 0.058)], "CasePlasticDark", loc=(0, -0.045, 0),
           scale=(1.0, 0.86, 1.0), segs=28)

m.export(os.path.join(kit.out_dir(sys.argv), "crt_monitor.glb"))
