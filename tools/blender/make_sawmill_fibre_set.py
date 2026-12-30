"""What is in the fibre set, for putting up by hand at the sawmill. Exports three models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_fibre_set.py

sawmill_fibre_drum.glb    200 m of yellow fibre on a small ply drum, 300 x 190 mm. Origin: floor. Wound is what is on it,
                          a part of its own that gets thinner. Marker: Out, where the fibre leaves it.
sawmill_fibre_carton.glb  The carton it came in, opened: its flaps, crumpled paper and the lid's label. Origin: floor, middle.
                          Markers: Label, Box_1, Box_2 (a converter lies there on its back), Drum.
sawmill_fibre_closed.glb  The same carton before it is opened: flaps shut and taped, the same label. Origin: floor, middle.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_only = os.environ.get("ONLY", "")
os.environ["ONLY"] = "nothing"
import kit  # noqa: E402
import make_sawmill  # noqa: E402,F401  the sawmill's own materials

OUT = kit.out_dir(sys.argv)
kit.MATERIALS.update({
    "CartonBrown": ("#A2825A", 0.0, 0.92, 0.0, 1.0),
    "CartonInside": ("#B3946B", 0.0, 0.95, 0.0, 1.0),
    "CartonTape": ("#B79F62", 0.0, 0.35, 0.0, 1.0),
})


def drum():
    m = kit.Model("SawmillFibreDrum")
    b = m.root
    r, wide = 0.150, 0.190
    for side in (-1, 1):
        x = side * (wide / 2 - 0.0045)
        b.cyl(r, 0.009, (x, 0, r), "SawPly", rot=(0, 90, 0), segs=40, bevel=0.001)
        for k in range(4):
            a = 2 * math.pi * k / 4 + 0.6 * side
            b.cyl(0.004, 0.003, (x + side * 0.006, 0.062 * math.cos(a), r + 0.062 * math.sin(a)), "ScrewZinc", rot=(0, 90, 0), segs=6)
        b.cyl(0.016, 0.0008, (x + side * 0.0048, 0, r), "PortCavity", rot=(0, 90, 0), segs=20)
    b.cyl(0.050, wide - 0.018, (0.009 - wide / 2, 0, r), "SawPly", rot=(0, 90, 0), segs=24)
    wound = m.part("Wound")
    rng = random.Random(200)
    inner, turns = wide / 2 - 0.0125, 40
    wound.cyl(0.1085, inner * 2, (-inner, 0, r), "FibreYellow", rot=(0, 90, 0), segs=36)
    for k in range(turns):
        x = -inner + 2 * inner * k / (turns - 1)
        radius = 0.110 + (0.0032 if 6 < k < 33 else 0.0) + rng.uniform(-0.0010, 0.0010)
        lean = rng.uniform(0.001, 0.004)
        wound.tube([(x + lean * math.sin(a + k), radius * math.cos(a), r + radius * math.sin(a)) for a in [2 * math.pi * i / 28 for i in range(29)]], 0.0019, "FibreYellow", segs=4, smooth=False)
    # The other plug sits in a slot in the side until it is needed.
    b.box((0.0100, 0.030, 0.0080), (wide / 2 + 0.004, 0.030, r + 0.128), "ConnBlue", rot=(20, 0, 0), bevel=0.0008)
    b.tube([(wide / 2 + 0.004, 0.046, r + 0.122), (wide / 2 + 0.003, 0.070, r + 0.108), (wide / 2 - 0.006, 0.083, r + 0.090)], 0.0016, "FibreYellow", segs=6)
    b.box((0.0004, 0.090, 0.052), (-wide / 2 - 0.0004, -0.012, r + 0.088), "PaperOld", rot=(-6, 0, 0), bevel=0.0)
    m.marker("Label", (-wide / 2 - 0.0008, -0.012, r + 0.088), rot=(0, -6, -90))
    m.marker("Out", (0.03, 0.02, r - 0.108), rot=(180, 0, 0))
    m.export(os.path.join(OUT, "sawmill_fibre_drum.glb"))


def carton():
    m = kit.Model("SawmillFibreCarton")
    b = m.root
    w, d, h, t = 0.400, 0.300, 0.215, 0.004
    b.box((w, d, t), (0, 0, t / 2), "CartonInside", bevel=0.0)
    for side in (-1, 1):
        b.box((w, t, h), (0, side * (d / 2 - t / 2), h / 2), "CartonBrown", bevel=0.0006)
        b.box((t, d - 2 * t, h), (side * (w / 2 - t / 2), 0, h / 2), "CartonBrown", bevel=0.0006)
    # The flaps, each bent as far as somebody in a hurry bent it.
    for side, turn in ((-1, 128.0), (1, 101.0)):
        a = math.radians(turn)
        long = d / 2 - 0.004
        b.box((w - 0.004, long, t), (0, side * (d / 2 + math.sin(a) * long / 2), h + math.cos(a) * long / 2), "CartonBrown", rot=(-side * (turn - 90), 0, 0), bevel=0.0006)
    for side, turn in ((-1, 112.0), (1, 140.0)):
        a = math.radians(turn - 90)
        long = 0.145
        b.box((long, d - 0.010, t), (side * (w / 2 + math.cos(a) * long / 2), 0, h - math.sin(a) * long / 2), "CartonBrown", rot=(0, side * (turn - 90), 0), bevel=0.0006)
    b.box((0.050, 0.004, 0.120), (0.02, -d / 2 - 0.0012, h - 0.058), "CartonTape", bevel=0.0)
    b.box((0.130, 0.0006, 0.080), (-0.095, -d / 2 - 0.0006, 0.115), "PaperOld", bevel=0.0)
    m.marker("Label", (-0.095, -d / 2 - 0.0012, 0.115))
    # Paper to keep it still, already pushed aside.
    rng = random.Random(77)
    for k in range(9):
        x, y = rng.uniform(-0.17, 0.17), rng.uniform(-0.12, 0.12)
        b.box((rng.uniform(0.07, 0.12), rng.uniform(0.05, 0.09), 0.012), (x, y, 0.030 + 0.006 * (k % 3)), "PaperOld", rot=(rng.uniform(-24, 24), rng.uniform(-24, 24), rng.uniform(0, 180)), bevel=0.003)
    m.marker("Box_1", (-0.100, -0.050, 0.062))
    m.marker("Box_2", (-0.095, 0.075, 0.066))
    m.marker("Drum", (0.085, 0.0, 0.018))
    m.export(os.path.join(OUT, "sawmill_fibre_carton.glb"))


def closed():
    m = kit.Model("SawmillFibreClosed")
    b = m.root
    w, d, h, t = 0.400, 0.300, 0.215, 0.004
    b.box((w, d, h), (0, 0, h / 2), "CartonBrown", bevel=0.0025)
    # The two long flaps meet in the middle, not quite level with each other.
    for side in (-1, 1):
        b.box((w - 0.002, d / 2 - 0.0012, t), (0, side * (d / 4 + 0.0003), h + t / 2 + (0.0012 if side > 0 else 0.0)), "CartonBrown", rot=(side * 0.5, 0, 0), bevel=0.0010)
    # One strip of tape over the seam and down the ends, laid by hand.
    b.box((w + 0.003, 0.050, 0.0006), (0, 0.004, h + t + 0.0016), "CartonTape", rot=(0, 0, 0.7), bevel=0.0)
    b.box((0.0006, 0.050, 0.074), (-w / 2 - 0.0006, 0.002, h - 0.032), "CartonTape", bevel=0.0)
    b.box((0.0006, 0.050, 0.061), (w / 2 + 0.0006, 0.006, h - 0.026), "CartonTape", bevel=0.0)
    b.box((0.130, 0.0006, 0.080), (-0.095, -d / 2 - 0.0006, 0.115), "PaperOld", bevel=0.0)
    m.marker("Label", (-0.095, -d / 2 - 0.0012, 0.115))
    m.export(os.path.join(OUT, "sawmill_fibre_closed.glb"))


drum()
carton()
closed()
