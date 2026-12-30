"""The player's own body, for its shadow only. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_own_body.py

own_body.glb  Somebody of 1.74 m in a work jacket, standing straight with the arms hanging. Origin on the floor between the
              shoes. Faces -Y, and the left is +X, as everybody else.

Nobody ever sees it: game/player/own_shadow.gd makes one shape of it that only throws a shadow. What counts is the outline from
every side: the hem and the collar of the jacket, the ears, the heels. The style is the one of our people: see "Characters" in
docs/ART_DIRECTION.md. Each piece turns round its own origin, and own_shadow.gd has the same lengths:
  Hips, Chest (the base of the neck), Head (the same place), and with L or R: Thigh, Shin, Foot, Upper, Lower, Hand.
"""
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2 as people  # noqa: E402
from make_people_2 import body_ring, hand, loft, prism, shoe, upper_arm  # noqa: E402
kit.Model.export = _export

for _name, _colour in (("OwnSkin", "#C4927A"), ("OwnJacket", "#465A70"), ("OwnJacketWorn", "#687C90"), ("OwnJacketDark", "#2C3946")):
    kit.MATERIALS[_name] = (_colour, 0.0, 0.93, 0.0, 1.0)
HIP, NECK, KNEE, ANKLE = 0.92, 1.47, 0.50, 0.08
SHOULDER, ELBOW, WRIST = 1.41, 1.125, 0.863
LEG, ARM = 0.095, 0.200     # from the middle

m = people.Person("Own_Body")
SKIN, JACKET, TROUSERS = "OwnSkin", "OwnJacket", "OwnJacketDark"

hips = m.piece("Hips", (0, 0, HIP))
seat = (0.070, 0.112, (0.128, -0.072), (0.156, 0.004), (0.128, 0.094), 0.066, 0.116)
loft(hips, [body_ring(0.835, seat, dy=0.004), body_ring(0.900, seat), body_ring(1.020, (0.068, 0.104, (0.120, -0.066), (0.146, 0.002), (0.118, 0.084), 0.062, 0.102))],
     TROUSERS, (TROUSERS, TROUSERS))

chest = m.piece("Chest", (0, 0, NECK))
rows = [     # a jacket that hangs open a little at the hem, on a back that has sat at a bench
    (0.862, (0.080, 0.128, (0.146, -0.082), (0.178, 0.004), (0.146, 0.104), 0.074, 0.126), 0.004, 0.012),
    (0.905, (0.078, 0.126, (0.142, -0.080), (0.172, 0.004), (0.142, 0.102), 0.074, 0.124), 0.004, 0.010),
    (1.080, (0.076, 0.116, (0.134, -0.074), (0.160, 0.004), (0.134, 0.096), 0.074, 0.118), 0.004, 0.0),
    (1.240, (0.080, 0.122, (0.146, -0.076), (0.178, 0.006), (0.148, 0.100), 0.080, 0.124), 0.008, 0.0),
    (1.360, (0.070, 0.108, (0.150, -0.062), (0.192, 0.008), (0.156, 0.096), 0.080, 0.122), 0.012, 0.02),
    (1.425, (0.052, 0.080, (0.108, -0.048), (0.148, 0.010), (0.114, 0.080), 0.066, 0.106), 0.010, 0.02),
    (1.462, (0.044, 0.064, (0.068, -0.044), (0.080, 0.006), (0.068, 0.056), 0.040, 0.076), 0.004, 0.0),
    (1.512, (0.046, 0.070, (0.072, -0.046), (0.082, 0.004), (0.070, 0.054), 0.042, 0.072), -0.002, -0.10),     # the collar, up at the back
]
loft(chest, [body_ring(z, s, dy=dy, tilt=tilt) for z, s, dy, tilt in rows], JACKET, (JACKET, JACKET))

head = m.piece("Head", (0, 0, NECK))
prism(head, (0, 0.006, 1.440), (0, -0.006, 1.570), (0.054, 0.056), (0.052, 0.054), SKIN, phase=0.5)
rows = [
    (1.506, (0.022, 0.082, (0.040, -0.062), (0.050, -0.020), (0.044, 0.020), 0.026, 0.034)),
    (1.540, (0.030, 0.092, (0.058, -0.066), (0.068, -0.006), (0.058, 0.054), 0.034, 0.074)),
    (1.604, (0.034, 0.094, (0.066, -0.066), (0.076, 0.000), (0.066, 0.068), 0.040, 0.094)),
    (1.664, (0.038, 0.096, (0.070, -0.068), (0.080, 0.002), (0.072, 0.074), 0.044, 0.102)),
    (1.712, (0.036, 0.088, (0.066, -0.060), (0.078, 0.004), (0.070, 0.070), 0.042, 0.096)),
    (1.742, (0.022, 0.050, (0.040, -0.034), (0.048, 0.006), (0.044, 0.046), 0.026, 0.062)),
]
loft(head, [body_ring(z, s) for z, s in rows], lambda band, s: TROUSERS if band >= 3 else SKIN, (SKIN, TROUSERS))
prism(head, (0, -0.090, 1.612), (0, -0.112, 1.578), (0.008, 0.006), (0.015, 0.010), SKIN, n=4, caps=(None, SKIN))     # the nose
for sx in (1, -1):
    prism(head, (sx * 0.070, 0.002, 1.606), (sx * 0.092, 0.012, 1.612), (0.030, 0.016), (0.026, 0.012), SKIN, n=5, side=(0, 0, 1), caps=(None, SKIN))

for side, sx in (("L", 1), ("R", -1)):
    x = sx * LEG
    prism(m.piece("Thigh" + side, (x, 0, HIP)), (x * 0.94, 0.004, HIP + 0.02), (x, 0, KNEE), (0.080, 0.086), (0.060, 0.062), TROUSERS, n=7, phase=0.5,
          extend=(0.0, 0.010), blunt=(0.034, 0.70), caps=(TROUSERS, TROUSERS))
    shin = m.piece("Shin" + side, (x, 0, KNEE))
    loft(shin, [[Vector((x + px, py + dy, z)) for px, py in people.oval(7, rx, ry, 0.5)] for z, rx, ry, dy in
                ((KNEE + 0.045, 0.040, 0.042, 0.0), (KNEE + 0.010, 0.058, 0.060, 0.0), (KNEE - 0.110, 0.058, 0.064, 0.012), (0.190, 0.056, 0.062, 0.006), (0.058, 0.062, 0.074, 0.0))],
         TROUSERS, (TROUSERS, TROUSERS))
    shoe(m.piece("Foot" + side, (x, 0, ANKLE)), x, 0.0, sx * 7.0,
         [(0.080, 0.0), (0.082, 0.026), (-0.060, 0.022), (-0.186, 0.028), (-0.198, 0.012), (-0.184, 0.0)],
         [(0.074, 0.022), (0.064, 0.112), (0.000, 0.122), (-0.044, 0.108), (-0.122, 0.064), (-0.180, 0.050), (-0.192, 0.024)], 0.048, JACKET, TROUSERS, 0.0)
    a = sx * ARM
    upper_arm(m.piece("Upper" + side, (a, 0, SHOULDER)), Vector((a, 0, SHOULDER)), Vector((a, 0, ELBOW)), sx, 0.068, 0.056, JACKET)
    prism(m.piece("Lower" + side, (a, 0, ELBOW)), (a, 0, ELBOW), (a, 0, WRIST), (0.056, 0.055), (0.046, 0.042), JACKET, n=7, phase=0.5, extend=(0.026, -0.004), caps=(JACKET, JACKET))
    hand(m, m.piece("Hand" + side, (a, 0, WRIST)), side, Vector((a, 0, WRIST)), (0, -0.06, -1.0), (sx, 0, 0), (0, -1, 0), SKIN, wide=1.05, curl=(22.0, 34.0))
m.finish((0, -0.080, 1.62), (0, -0.12, 1.25), 1.742, "own_body.glb")
print("OWN_BODY_OK")
