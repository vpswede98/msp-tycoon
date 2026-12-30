"""Full-size Swedish ISO keyboard, two-tone beige, no legends. Exports keyboard.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_keyboard.py

The user sits at -Y. Origin at the bottom centre of the base.
Layout is 22.5 key units wide (1 unit = 19.05 mm): 15 for the main block, 3 for the
navigation keys, 4 for the number pad, with quarter-unit gaps. The Enter key is the
ISO L shape and the left Shift is short, as on Swedish keyboards.
Objects: Keyboard. Markers: Cable_Out (back centre, where the cable leaves).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS["LedGreenLit"] = ("#4FE06A", 0.0, 0.4, 2.5, 1.0)

U = 0.01905
GAP = 0.0026
BASE_W, BASE_D, BASE_H = 0.450, 0.158, 0.018
BASE_Y = 0.0125  # the base reaches further back than forward of the keys
X_LEFT = -22.5 * U / 2
ROW_Y = {"F": 0.058, 1: 0.033, 2: 0.014, 3: -0.005, 4: -0.024, 5: -0.043}
KEY_H = 0.0085
LIGHT, DARK = "KeyLight", "CasePlasticDark"

m = kit.Model("Keyboard")
kb = m.root

# Base, a raised bar behind the function keys, rubber feet.
kb.box((BASE_W, BASE_D, BASE_H), (0, BASE_Y, BASE_H / 2), "CasePlastic", bevel=0.004, segs=2)
kb.box((BASE_W - 0.012, 0.016, 0.007), (0, BASE_Y + BASE_D / 2 - 0.012, BASE_H + 0.0025), "CasePlastic", bevel=0.003, segs=2)
for x, y in ((-0.200, -0.050), (0.201, -0.051), (-0.199, 0.074), (0.200, 0.075)):
    kb.cyl(0.006, 0.0012, (x, y + 0.0, -0.0008), "RubberBlack", segs=10)


def key(xu, row, wu=1.0, mat=LIGHT, hu=1.0):
    """A key whose left edge is xu units from the left. hu=2 reaches down into the next row."""
    x = X_LEFT + (xu + wu / 2) * U
    y = ROW_Y[row] - (hu - 1) * U / 2
    kb.box((wu * U - GAP, hu * U - GAP, KEY_H), (x, y, BASE_H + KEY_H / 2 - 0.0015), mat, bevel=0.0018)


# Function row.
key(0, "F", mat=DARK)
for start in (2.0, 6.5, 11.0):
    for i in range(4):
        key(start + i, "F", mat=DARK)

# Main block.
for i in range(13):
    key(i, 1)
key(13, 1, 2.0, DARK)                       # Backspace
key(0, 2, 1.5, DARK)                        # Tab
for i in range(12):
    key(1.5 + i, 2)
key(13.5, 2, 1.5, DARK)                     # Enter, upper part
key(13.75, 2, 1.25, DARK, hu=2.0)           # Enter, lower part (ISO)
key(0, 3, 1.75, DARK)                       # Caps Lock
for i in range(12):
    key(1.75 + i, 3)
key(0, 4, 1.25, DARK)                       # short left Shift
for i in range(11):
    key(1.25 + i, 4)
key(12.25, 4, 2.75, DARK)                   # right Shift
x = 0.0
for w, mat in ((1.25, DARK), (1.25, DARK), (1.25, DARK), (6.25, LIGHT), (1.25, DARK), (1.25, DARK), (1.25, DARK), (1.25, DARK)):
    key(x, 5, w, mat)
    x += w

# Navigation keys and arrows.
NAV = 15.25
for row in ("F", 1, 2):
    for i in range(3):
        key(NAV + i, row, mat=DARK)
key(NAV + 1, 4, mat=DARK)
for i in range(3):
    key(NAV + i, 5, mat=DARK)

# Number pad.
PAD = 18.5
for i in range(4):
    key(PAD + i, 1, mat=DARK)
for row in (2, 3, 4):
    for i in range(3):
        key(PAD + i, row)
key(PAD + 3, 2, mat=DARK, hu=2.0)           # +
key(PAD + 3, 4, mat=DARK, hu=2.0)           # Enter
key(PAD, 5, 2.0)                            # 0
key(PAD + 2, 5)                             # ,

# Lock lights above the number pad. Num Lock is on.
for i, mat in enumerate(("LedGreenLit", "LedOff", "LedOff")):
    kb.box((0.004, 0.002, 0.0008), (X_LEFT + (PAD + 0.9 + i * 1.1) * U, ROW_Y["F"] + 0.002, BASE_H + 0.0002), mat, bevel=0.0)

m.marker("Cable_Out", (0.0, BASE_Y + BASE_D / 2, 0.011))
m.export(os.path.join(kit.out_dir(sys.argv), "keyboard.glb"))
