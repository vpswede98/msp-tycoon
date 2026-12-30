"""The workbench: a leftover beech kitchen worktop on a frame of 45x95 studs. Exports workbench.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_workbench.py

The front faces -Y. Origin on the floor under the centre of the worktop. The top is at
z = 0.900. Built the way one person builds it in an evening: rails screwed to the
outside of the legs, a chipboard shelf, one brace on the back, and a beer mat under the
leg that came out short.
Objects: Workbench. No markers.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

TOP_Z = 0.900
TOP = (2.00, 0.62, 0.038)
STUD_T, STUD_W = 0.045, 0.095
LEG_X, LEG_Y, RAIL_Y = 0.93, 0.215, 0.285
LEG_LEN = TOP_Z - TOP[2]
RAIL_Z = LEG_LEN - STUD_W / 2
LOW_Z, LOW_H = 0.25, 0.070
SHORT = 0.0015

m = kit.Model("Workbench")
b = m.root

# Worktop with the rounded edge kitchen worktops have.
b.box(TOP, (0, 0, TOP_Z - TOP[2] / 2), "Beech", bevel=0.006, segs=3)

# Legs. The front right one is short.
for sx in (-1, 1):
    for sy in (-1, 1):
        cut = SHORT if (sx, sy) == (1, -1) else 0.0
        b.box((STUD_T, STUD_W, LEG_LEN - cut), (sx * LEG_X, sy * LEG_Y, cut + (LEG_LEN - cut) / 2), "Pine", bevel=0.002)
b.box((0.093, 0.093, SHORT), (LEG_X + 0.005, -LEG_Y - 0.007, SHORT / 2), "BeerMat", rot=(0, 0, 13), bevel=0.0)

# Long rails on the outside of the legs, top and bottom. Side rails between the legs.
for sy in (-1, 1):
    b.box((1.95, STUD_T, STUD_W), (0.002 * sy, sy * RAIL_Y, RAIL_Z), "Pine", bevel=0.002)
    b.box((1.95, STUD_T, LOW_H), (-0.003 * sy, sy * RAIL_Y, LOW_Z), "Pine", bevel=0.002)
side_len = 2 * (LEG_Y - STUD_W / 2)
for sx in (-1, 1):
    b.box((STUD_T, side_len, STUD_W), (sx * LEG_X, 0, RAIL_Z), "Pine", bevel=0.002)
    b.box((STUD_T, side_len, LOW_H), (sx * LEG_X, 0, LOW_Z), "Pine", bevel=0.002)

# Chipboard shelf resting on the lower rails.
b.box((1.81, 0.55, 0.016), (0, 0, LOW_Z + LOW_H / 2 + 0.008), "Chipboard", bevel=0.0008)

# One diagonal brace on the back, from a thinner board.
b.box((1.02, 0.022, STUD_W), (-0.44, RAIL_Y + STUD_T / 2 + 0.011, 0.535), "Pine", rot=(0, -33, 0), bevel=0.0015)

# Screw heads at the front joints. Nobody measured where they went.
front = -(RAIL_Y + STUD_T / 2)
for sx in (-1, 1):
    for z, spread in ((RAIL_Z, 0.026), (LOW_Z, 0.018)):
        for dz in (-spread, spread):
            jx = (m.rng.random() - 0.5) * 0.012
            jz = (m.rng.random() - 0.5) * 0.008
            b.cyl(0.0042, 0.0012, (sx * LEG_X + jx, front + 0.0002, z + dz + jz), "ScrewZinc", rot=(90, 0, 0), segs=10)
# Three more through the top rail into the worktop cleats, unevenly spaced.
for x in (-0.47, 0.06, 0.52):
    b.cyl(0.0042, 0.0012, (x + (m.rng.random() - 0.5) * 0.03, front + 0.0002, RAIL_Z + 0.02), "ScrewZinc", rot=(90, 0, 0), segs=10)

m.export(os.path.join(kit.out_dir(sys.argv), "workbench.glb"))
