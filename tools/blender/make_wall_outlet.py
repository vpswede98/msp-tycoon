"""The socket outlet on the back wall, above the end of the power strip, with its pipe. Exports wall_outlet.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_wall_outlet.py

wall_outlet.glb  Three Schuko sockets in a box on the wall, from the same afternoon as the
                 light switch by the door. The pipe comes down from the ceiling.
                 Origin: the middle of the box, on the wall. The room is -Y.
                 Object: WallOutlet. Markers: Socket_1..3, on the face, left to right.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

CEILING = 1.100   # from the middle of the box up to the ceiling
PIPE = 0.008
OFF = PIPE + 0.0015
W, H, DEEP = 0.214, 0.070, 0.036
STEP = 0.066

m = kit.Model("WallOutlet")
b = m.root
b.box((W, 0.010, H), (0, -0.005, 0), "StripWhite", bevel=0.002)
b.box((W - 0.003, DEEP - 0.008, H - 0.003), (0, -0.008 - (DEEP - 0.008) / 2, 0), "StripWhite", bevel=0.005, segs=3)
for i in range(3):
    x = (i - 1) * STEP
    b.lathe([(0.0195, 0.0), (0.0225, 0.0), (0.0222, 0.0020), (0.0195, 0.0020), (0.0195, 0.0)], "StripWhite",
            loc=(x, -DEEP, 0), rot=(90, 0, 0), segs=24)
    b.cyl(0.0195, 0.0004, (x, -DEEP, 0), "SocketDark", rot=(90, 0, 0), segs=24)
    for dx in (-0.0095, 0.0095):
        b.cyl(0.0027, 0.0003, (x + dx, -DEEP - 0.0004, 0), "PortCavity", rot=(90, 0, 0), segs=10)
    for dz in (-0.0172, 0.0172):
        b.box((0.0045, 0.0012, 0.0032), (x, -DEEP - 0.0006, dz), "BareZinc", bevel=0.0)
    m.marker("Socket_%d" % (i + 1), (x, -DEEP - 0.0002, 0))
for x, turn in ((-STEP / 2, 25), (STEP / 2, -61)):
    b.cyl(0.0032, 0.0010, (x, -DEEP + 0.0002, 0.021), "ScrewZinc", rot=(90, 0, 0), segs=10)
    b.box((0.0048, 0.0003, 0.0008), (x, -DEEP - 0.0010, 0.021), "PortCavity", rot=(0, turn, 0), bevel=0.0)
px = -0.071
b.cyl(0.0115, 0.014, (px, -OFF - 0.003, H / 2 - 0.003), "StripWhite", segs=14, bevel=0.002)
b.tube([(px, -OFF, H / 2), (px, -OFF, CEILING)], PIPE, "ConduitWhite", segs=10, smooth=False)
for z in (0.12, 0.55, 1.00):
    b.box((0.024, 0.006, 0.013), (px, -0.003, z), "FixtureWhite", bevel=0.001)
    b.box((0.0205, 0.0195, 0.011), (px, -0.0098, z), "FixtureWhite", bevel=0.005, segs=2)
m.export(os.path.join(kit.out_dir(sys.argv), "wall_outlet.glb"))
