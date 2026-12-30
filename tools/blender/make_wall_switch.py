"""The switch for the ceiling light, on the wall beside the garage door, with its pipe.
Exports wall_switch.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_wall_switch.py

wall_switch.glb  A switch from the 1970s in a box on the wall, as they are where nobody
                 wanted to cut into the blocks. A neon lamp behind a slot in the rocker is
                 lit while the light is off, so that it is found in the dark. The pipe goes
                 up the wall and along the ceiling to the end of the tube fitting: it is made
                 for this room, see CEILING and FITTING.
                 Origin: the middle of the box, on the wall. The room is -Y.
                 Objects: WallSwitch, Rocker, Neon. Marker: Pivot (what the rocker turns on).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "NeonGlow": ("#FF7A34", 0.0, 0.4, 2.5, 1.0),
})
OUT = kit.out_dir(sys.argv)

CEILING = 1.30            # from the switch up to the ceiling
FITTING = (-0.235, -4.928)  # where the pipe meets the fitting: across, and out into the room
PIPE = 0.008              # 16 mm pipe
OFF = PIPE + 0.0015       # its middle, from the wall

m = kit.Model("WallSwitch")
s = m.root
SIZE, DEEP = 0.068, 0.030
s.box((SIZE, 0.010, SIZE), (0, -0.005, 0), "StripWhite", bevel=0.002)
s.box((SIZE - 0.004, DEEP - 0.008, SIZE - 0.004), (0, -0.008 - (DEEP - 0.008) / 2, 0), "StripWhite", bevel=0.005, segs=3)
# The well the rocker sits in, and the two screws. One was lost and came from another box.
s.box((0.036, 0.002, 0.044), (0, -DEEP - 0.0002, 0), "PortCavity", bevel=0.0)
for z, mat, turn in ((0.0275, "ScrewZinc", 20), (-0.0275, "BlackPlastic", -48)):
    s.cyl(0.0030, 0.0014, (0, -DEEP + 0.0002, z), mat, rot=(90, 0, 0), segs=10)
    s.box((0.0046, 0.0004, 0.0008), (0, -DEEP - 0.0013, z), "PortCavity", rot=(0, turn, 0), bevel=0.0)
# The gland the pipe goes into.
s.cyl(0.0115, 0.014, (0, -OFF - 0.003, SIZE / 2 - 0.003), "StripWhite", segs=14, bevel=0.002)

rocker = m.part("Rocker")
for sign in (-1, 1):  # two flat halves that meet at the pivot
    rocker.box((0.0335, 0.009, 0.0212), (0, -DEEP - 0.0020, sign * 0.0103), "KeyLight", rot=(sign * 5.0, 0, 0), bevel=0.0012, segs=2)
neon = m.part("Neon", weighted=False)
neon.box((0.0090, 0.0016, 0.0032), (0.0, -DEEP - 0.0068, -0.0125), "NeonGlow", rot=(-5.0, 0, 0), bevel=0.0005)
m.marker("Pivot", (0, -DEEP + 0.002, 0))


def bend(corner, a, b, radius=0.045, steps=6):
    """Points round a corner of a pipe. a and b are unit vectors into and out of the corner."""
    out = []
    for i in range(steps + 1):
        t = math.pi / 2 * i / steps
        out.append(tuple(corner[k] - a[k] * radius * (1 - math.sin(t)) + b[k] * radius * (1 - math.cos(t)) for k in range(3)))
    return out


top = CEILING - OFF
path = [(0, -OFF, SIZE / 2)]
path += bend((0, -OFF, top), (0, 0, 1), (0, -1, 0))
path += bend((0, FITTING[1], top), (0, -1, 0), (-1, 0, 0))
path.append((FITTING[0], FITTING[1], top))
s.tube(path, PIPE, "ConduitWhite", segs=10, smooth=False)
# Clips where whoever did it felt like putting one, and a sleeve where two lengths meet.
for z in (0.16, 0.61, 1.13):
    s.box((0.024, 0.006, 0.013), (0, -0.003, z), "FixtureWhite", bevel=0.001)
    s.box((0.0205, 0.0195, 0.011), (0, -0.0098, z), "FixtureWhite", bevel=0.005, segs=2)
for y in (-0.21, -0.93, -1.72, -2.40, -3.31, -4.02, -4.74):
    s.box((0.024, 0.013, 0.006), (0, y, CEILING - 0.003), "FixtureWhite", bevel=0.001)
    s.box((0.0205, 0.011, 0.0195), (0, y, CEILING - 0.0098), "FixtureWhite", bevel=0.005, segs=2)
s.tube([(0, -2.93, top), (0, -2.99, top)], PIPE + 0.0014, "ConduitWhite", segs=10, smooth=False)
m.export(os.path.join(OUT, "wall_switch.glb"))
