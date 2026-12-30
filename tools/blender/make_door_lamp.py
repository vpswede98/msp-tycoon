"""The lamp by the garage door, over the place where parcels are left. Exports door_lamp.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_door_lamp.py

door_lamp.glb  A cellar lamp: a porcelain holder on the wall with a screwed-on opal globe,
               and its pipe up to the ceiling. Origin: the middle of the holder, on the
               wall. The room is -Y. Object: DoorLamp. Marker: Light, in the globe.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

CEILING = 0.45   # from the middle of the holder up to the ceiling
PIPE = 0.008
OFF = PIPE + 0.0015
GLOBE, OUT = 0.056, 0.104

m = kit.Model("DoorLamp")
b = m.root
# Porcelain: a wide foot on the wall, a waist, and the collar the glass is screwed into.
b.lathe([(0.0, 0.0), (0.050, 0.0), (0.0525, 0.004), (0.0520, 0.018), (0.046, 0.026), (0.0415, 0.032),
         (0.0415, 0.044), (0.0450, 0.047), (0.0450, 0.056), (0.0420, 0.058), (0.036, 0.058), (0.0, 0.056)],
        "FixtureWhite", loc=(0, 0, 0), rot=(90, 0, 0), segs=32)
for turn in (28, 208):
    x, z = 0.0405 * math.cos(math.radians(turn)), 0.0405 * math.sin(math.radians(turn))
    b.cyl(0.0032, 0.0016, (x, -0.0290, z), "ScrewZinc", rot=(90, 0, 0), segs=10)
glass = [(0.034, 0.056)]
for i in range(1, 15):
    a = math.radians(-52 + (90 + 52) * i / 14)
    glass.append((GLOBE * math.cos(a) if i < 14 else 0.0, OUT + GLOBE * 0.98 * math.sin(a)))
b.lathe(glass, "OpalGlow", loc=(0, 0, 0), rot=(90, 0, 0), segs=32)
b.cyl(0.0110, 0.016, (0, -OFF - 0.002, 0.054), "FixtureWhite", segs=14, bevel=0.002)
b.tube([(0, -OFF, 0.055), (0, -OFF, CEILING)], PIPE, "ConduitWhite", segs=10, smooth=False)
for z in (0.13, 0.37):
    b.box((0.024, 0.006, 0.013), (0, -0.003, z), "FixtureWhite", bevel=0.001)
    b.box((0.0205, 0.0195, 0.011), (0, -0.0098, z), "FixtureWhite", bevel=0.005, segs=2)
m.marker("Light", (0, -OUT, 0))
m.export(os.path.join(kit.out_dir(sys.argv), "door_lamp.glb"))
