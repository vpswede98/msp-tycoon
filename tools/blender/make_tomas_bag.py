"""The carrier bag Tomas Hedlund brings his wife's post in.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_tomas_bag.py

tomas_bag.glb  A plastic bag from a food shop, 0.31 wide, standing open on a table with what is in it holding it up. Soft at the top and creased, one handle up and the other
               fallen over the side. The origin is on the table under the middle of it, and its wide side faces -Y. "Post" is what is seen of the envelopes in it, a piece of
               its own, so that the game can lower it as the bag gets empty.
"""
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import PLAIN, loft, slab  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "TomasBag": ("#E4E2D6", 0.42, PLAIN), "TomasBagGreen": ("#3F6B4B", 0.42, PLAIN), "TomasBagInside": ("#B9B8AC", 0.55, PLAIN),
    "TomasPostWhite": ("#E6E2D6", 0.9, PLAIN), "TomasPostBrown": ("#C7A877", 0.9, PLAIN), "TomasPostGrey": ("#C9CBC8", 0.9, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, 0.0, _rough, 0.0, 1.0)

luck = random.Random(58)
WIDE, DEEP = 0.155, 0.075


def round_it(z, grow, soft, shift=(0.0, 0.0), sink=0.0):
    """Sixteen points round the bag at this height. `soft` is how far each has gone its own way."""
    out = []
    for x, y in ((-1, -1), (-0.5, -1.04), (0, -0.98), (0.5, -1.05), (1, -1), (1.05, -0.45), (0.96, 0.0), (1.05, 0.5), (1, 1), (0.5, 1.04), (0, 0.97), (-0.5, 1.05), (-1, 1), (-1.05, 0.5), (-0.95, 0), (-1.04, -0.5)):
        out.append(Vector((x * WIDE * grow + shift[0] + luck.uniform(-soft, soft), y * DEEP * grow + shift[1] + luck.uniform(-soft, soft), z + luck.uniform(-soft, soft) * 0.6 - sink * abs(x))))
    return out


m = kit.Model("TomasBag")
b = m.root
rows = [round_it(0.002, 0.90, 0.002), round_it(0.030, 1.00, 0.004), round_it(0.090, 1.03, 0.007), round_it(0.125, 0.99, 0.008), round_it(0.165, 1.02, 0.008), round_it(0.205, 0.97, 0.010, (0.004, 0.003)),
        round_it(0.238, 1.05, 0.012, (0.006, -0.002), 0.012)]
loft(b, rows, lambda band, side: "TomasBagGreen" if band in (2, 4) else "TomasBag", ("TomasBag", None))
inside = [[p + (Vector((0, 0, p.z)) - p) * 0.035 for p in row] for row in reversed(rows[2:])]
loft(b, [[Vector((p.x, p.y, p.z)) for p in row] for row in [rows[-1]] + inside], "TomasBagInside", (None, "TomasBagInside"))


def handle(points, across):
    """A strip of the same plastic, seen from both sides."""
    across = Vector(across)
    for lift, mat in ((0.0, "TomasBag"), (0.0012, "TomasBag")):
        rows_ = []
        for p, w in points:
            p = Vector(p)
            rows_.append([p - across * w + Vector((0, lift, 0)), p + across * w + Vector((0, lift, 0)), p + across * w + Vector((0, lift + 0.0009, 0)), p - across * w + Vector((0, lift + 0.0009, 0))])
        loft(b, rows_, mat, (mat, mat))


# The one behind stands up, a little to the side. The one in front has fallen over.
handle([((-0.060, 0.078, 0.225), 0.020), ((-0.052, 0.074, 0.275), 0.014), ((-0.018, 0.066, 0.312), 0.012), ((0.024, 0.064, 0.306), 0.012), ((0.054, 0.072, 0.268), 0.014), ((0.062, 0.078, 0.222), 0.020)], (0.86, 0, 0.5))
handle([((-0.056, -0.080, 0.226), 0.020), ((-0.060, -0.104, 0.222), 0.015), ((-0.036, -0.116, 0.176), 0.012), ((0.012, -0.112, 0.158), 0.012), ((0.046, -0.112, 0.182), 0.013), ((0.060, -0.100, 0.224), 0.018)], (0.8, 0.2, 0.55))

post = m.part("Post")
for x, y, z, yaw, lean, w, h, mat in ((-0.028, 0.020, 0.150, 3, -7, 0.110, 0.105, "TomasPostWhite"), (0.020, 0.004, 0.142, -5, 5, 0.108, 0.108, "TomasPostBrown"), (-0.010, -0.016, 0.146, 6, 9, 0.081, 0.110, "TomasPostGrey"),
                                     (0.040, -0.030, 0.134, -9, 12, 0.105, 0.105, "TomasPostWhite")):
    slab(post, kit._matrix((x, y, z), (lean, luck.uniform(-7, 7), yaw)), [(-h, w, 0.0016, 0, 0), (h, w, 0.0016, 0, 0)], mat, (mat, mat))

make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
kit.Model.export(m, os.path.join(kit.out_dir(sys.argv), "tomas_bag.glb"))
print("TOMAS_BAG_OK", Matrix.Identity(4) is not None)
