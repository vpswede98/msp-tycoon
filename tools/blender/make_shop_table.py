"""The table from Gittan's storeroom: what she measured and cut cloth on before she had yarn only. It comes in four pieces and is put together on the floor.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_shop_table.py

All of it is in the measures of the finished table: 1.30 m wide, 0.68 m deep, 0.76 m high, its front towards -Y (+Z in the game).

shop_table_top.glb     The top with its brass rule along the front edge, a hundred and twenty centimetres of it, and the cleats that the two sides go into under it.
                       Origin: the middle of its underside.
shop_table_side.glb    One of the two sides: two legs, a rail under the top and one above the floor. Origin: the middle of its upper edge.
shop_table_bar.glb     The bar between them, with a bolt and a wing nut at each end. Origin: its middle. The nuts are nodes of their own, NutA and NutB, and turn round X.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

COLOURS = {
    "ShopTop": ("#A98556", 0.50), "ShopTopWorn": ("#B08D5E", 0.56), "ShopTopPale": ("#A27E4F", 0.47), "ShopTopEdge": ("#8A6942", 0.58), "ShopScore": ("#6B4E30", 0.8), "ShopChalk": ("#D8D6D0", 0.95),
    "ShopLeg": ("#8E9A8B", 0.55), "ShopLegWorn": ("#B59A6D", 0.7), "ShopStain": ("#7A5B3A", 0.45), "ShopInk": ("#2B2A28", 0.6),
}
for _name, (_colour, _rough) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, 0.0, _rough, 0.0, 1.0)

OUT = kit.out_dir(sys.argv)
WIDE, DEEP, HIGH, THICK = 1.30, 0.68, 0.76, 0.026
SIDE_AT = 0.515           # from the middle to a side
BAR_AT = 0.300            # above the floor


def save(m, name):
    print("THING", name)
    m.export(os.path.join(OUT, name + ".glb"))


def top():
    m = kit.Model("ShopTableTop")
    b = m.root
    rng = m.rng
    # Five boards glued together. No two of them took the stain alike.
    boards = (0.128, 0.142, 0.131, 0.146, 0.133)
    y = -DEEP / 2
    for i, deep in enumerate(boards):
        b.box((WIDE, deep - 0.0007, THICK), (0, y + deep / 2, THICK / 2), ("ShopTop", "ShopTopWorn", "ShopTopPale", "ShopTopWorn", "ShopTop")[i], bevel=0.0016)
        y += deep
    # The ends, where the grain is, and a lath that somebody screwed on when a board had begun to go.
    for s in (-1, 1):
        b.box((0.0030, DEEP - 0.004, THICK - 0.006), (s * (WIDE / 2 + 0.0004), 0, THICK / 2), "ShopTopEdge", bevel=0.001)
    b.box((0.300, 0.045, 0.012), (0.330, 0.135, -0.006), "Pine", rot=(0, 0, 1.5), bevel=0.002)
    for x in (0.210, 0.330, 0.452):
        b.cyl(0.0038, 0.0012, (x, 0.135, -0.0126), "ScrewZinc", segs=10)
    # Cut into for thirty years, mostly where a right hand comes to an end.
    for _ in range(46):
        x = rng.gauss(0.10, 0.27)
        x = max(-0.60, min(0.60, x))
        at = rng.uniform(-0.25, 0.30)
        long = rng.uniform(0.02, 0.14)
        b.box((long, 0.0007, 0.0002), (x, at, THICK + 0.0001), "ShopScore", rot=(0, 0, rng.uniform(-7, 7) + (90 if rng.random() < 0.25 else 0)), bevel=0.0)
    for _ in range(9):
        b.box((rng.uniform(0.03, 0.11), 0.0021, 0.0002), (rng.uniform(-0.45, 0.5), rng.uniform(-0.2, 0.28), THICK + 0.00014), "ShopChalk", rot=(0, 0, rng.uniform(-60, 60)), bevel=0.0)
    ring = [(0.0405, 0.0), (0.0405, 0.0002), (0.0440, 0.0002), (0.0440, 0.0)]
    b.lathe(ring, "ShopStain", loc=(-0.430, 0.185, THICK + 0.00005), segs=40)
    # The rule: a metre and twenty, let into the front edge. Worn bright in the first half metre, which is where people begin.
    front = -DEEP / 2 + 0.016
    b.box((1.206, 0.024, 0.0018), (0, front, THICK + 0.0006), "HookBrass", bevel=0.0006)
    for i in range(121):
        x = -0.600 + i * 0.010
        long = 0.018 if i % 10 == 0 else 0.013 if i % 5 == 0 else 0.008
        b.box((0.0009, long, 0.0002), (x, front - 0.012 + long / 2, THICK + 0.00155), "ShopInk", bevel=0.0)
        if i % 10 == 0 and 0 < i < 120:
            b.text(str(i), 0.0095, (x + 0.0075, front + 0.0045, THICK + 0.0016), "ShopInk", rot=(-90, 0, 0))
    for x in (-0.592, -0.300, 0.004, 0.300, 0.592):
        b.cyl(0.0026, 0.0006, (x, front + 0.0075, THICK + 0.0016), "BrassPin", segs=10)
    # The cleats under it: two laths for each side, with room for the rail between them.
    for s in (-1, 1):
        for t in (-1, 1):
            b.box((0.020, 0.560, 0.024), (s * SIDE_AT + t * 0.0345, 0.010, -0.012), "Pine", bevel=0.002)
            for d in (-0.22, 0.0, 0.24):
                b.cyl(0.0036, 0.0012, (s * SIDE_AT + t * 0.0345, d, -0.0246), "ScrewZinc", segs=10)
    m.marker("Tape", (-0.470, -DEEP / 2 - 0.0008, THICK / 2))
    save(m, "shop_table_top")


def side():
    m = kit.Model("ShopTableSide")
    b = m.root
    rng = m.rng
    tall = HIGH - THICK
    b.box((0.044, 0.590, 0.070), (0, 0, -0.035), "ShopLeg", bevel=0.003)
    for y in (-0.262, 0.262):
        b.box((0.044, 0.046, tall - 0.002), (0, y, -tall / 2 - 0.001), "ShopLeg", bevel=0.004)
        # Kicked and mopped against: the paint has gone at the foot, and on the corner where the shoes come.
        b.box((0.0446, 0.0466, 0.022), (0, y, -tall + 0.012), "ShopLegWorn", bevel=0.004)
        for x in (-1, 1):
            b.box((0.012, 0.0467, rng.uniform(0.020, 0.075)), (x * 0.0166, y, -tall + 0.030), "ShopLegWorn", bevel=0.003)
        for _ in range(5):
            b.box((0.0010, rng.uniform(0.004, 0.012), rng.uniform(0.006, 0.030)), (rng.choice((-1, 1)) * 0.0219, y + rng.uniform(-0.016, 0.016), -rng.uniform(0.35, tall - 0.08)), "ShopLegWorn", bevel=0.0)
        for z in (-0.020, -0.050):
            b.cyl(0.0040, 0.0010, (0.0222, y, z), "ScrewZinc", rot=(0, 90, 0), segs=10)
    b.box((0.030, 0.490, 0.050), (0, 0, -(HIGH - THICK - BAR_AT)), "ShopLeg", bevel=0.003)
    b.box((0.0306, 0.170, 0.0010), (0, -0.05, -(HIGH - THICK - BAR_AT) + 0.0252), "ShopLegWorn", bevel=0.0)
    save(m, "shop_table_side")


def wing(part, at, s):
    part.xform = Matrix.Translation(at)
    part.cyl(0.0085, 0.008, (0, 0, 0), "BareZinc", rot=(0, 90, 0), segs=14, bevel=0.0008)
    for t in (-1, 1):
        part.box((0.0032, 0.022, 0.015), (s * 0.0035, t * 0.0165, 0.0035 * t), "BareZinc", rot=(t * 14, 0, 0), bevel=0.0014)
    part.xform = Matrix.Identity(4)


def bar():
    m = kit.Model("ShopTableBar")
    b = m.root
    reach = SIDE_AT - 0.015
    b.box((2 * reach, 0.026, 0.060), (0, 0, 0), "ShopLeg", bevel=0.003)
    for x, long, high in ((0.060, 0.230, 0.022), (-0.020, 0.150, 0.013), (0.150, 0.190, 0.010), (0.045, 0.330, 0.006)):      # somebody's feet, for thirty years
        b.box((long, 0.0264, high), (x, 0, 0.0303 - high / 2), "ShopLegWorn", bevel=0.002)
    for s, name in ((-1, "NutA"), (1, "NutB")):
        b.cyl(0.0036, 0.052, (s * (reach + 0.022), 0, 0), "BareZinc", rot=(0, 90, 0), segs=12)
        m.marker(name + "_At", (s * (reach + 0.040), 0, 0))
        nut = m.part(name)
        wing(nut, Vector((0, 0, 0)), s)
    save(m, "shop_table_bar")


top()
side()
bar()
