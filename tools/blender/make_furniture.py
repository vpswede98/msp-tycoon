"""Furniture and family things for the rest of the garage.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_furniture.py

side_table.glb   An old kitchen table, 1.10 x 0.70 x 0.72, laminate top, cutlery drawer.
                 Origin at the floor, centre. Front (drawer) faces -Y.
wall_shelf.glb   Pine board 0.60 x 0.20 on two steel brackets. Origin on the wall at the
                 back centre of the board's top surface (z = 0). The room is -Y.
kicksled.glb     A spark, standing. Front toward -Y. Origin at the floor, centre.
snow_shovel.glb  Standing upright, blade down. Origin at the blade tip.
skis.glb         Old wooden cross-country skis and bamboo poles, standing upright.
                 Origin at the floor, centre.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "LaminateGrey": ("#B4B1A2", 0.0, 0.35, 0.0, 1.0),
    "LaminateEdge": ("#5E5A50", 0.0, 0.5, 0.0, 1.0),
    "PineVarnished": ("#B88A4C", 0.0, 0.4, 0.0, 1.0),
    "BracketWhite": ("#CFCCC0", 0.3, 0.45, 0.0, 1.0),
    "SpringSteel": ("#4C4F52", 0.9, 0.4, 0.0, 1.0),
    "SparkWood": ("#A8763E", 0.0, 0.45, 0.0, 1.0),
    "SparkSteel": ("#3A3D40", 0.8, 0.45, 0.0, 1.0),
    "Aluminium": ("#B9BCBE", 0.9, 0.42, 0.0, 1.0),
    "ShaftWood": ("#C4A26A", 0.0, 0.55, 0.0, 1.0),
    "SkiTop": ("#7A2E22", 0.0, 0.4, 0.0, 1.0),
    "SkiBase": ("#2A1D14", 0.0, 0.6, 0.0, 1.0),
    "SkiStripe": ("#D9D3BE", 0.0, 0.45, 0.0, 1.0),
    "Bamboo": ("#C2A462", 0.0, 0.45, 0.0, 1.0),
    "Leather": ("#4B3323", 0.0, 0.7, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)


def rod(part, a, b, radius, mat, segs=8):
    """A round bar from point a to point b."""
    dx, dy, dz = (q - p for p, q in zip(a, b))
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    yaw = math.degrees(math.atan2(dy, dx))
    pitch = math.degrees(math.atan2(math.hypot(dx, dy), dz))
    part.cyl(radius, length, a, mat, rot=(0, pitch, yaw), segs=segs)


def bar(part, a, b, width, thick, mat, bevel=0.001):
    """A flat bar from a to b. Width is across (X when the bar runs in the YZ plane)."""
    dx, dy, dz = (q - p for p, q in zip(a, b))
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    mid = tuple((p + q) / 2 for p, q in zip(a, b))
    yaw = math.degrees(math.atan2(dy, dx))
    pitch = math.degrees(math.atan2(math.hypot(dx, dy), dz))
    part.box((thick, width, length), mid, mat, rot=(0, pitch, yaw), bevel=bevel)


# ---- Kitchen table ----
m = kit.Model("SideTable")
t = m.root
TW, TD, TH = 1.10, 0.70, 0.72
t.box((TW, TD, 0.026), (0, 0, TH - 0.013), "LaminateGrey", bevel=0.002)
t.box((TW + 0.002, TD + 0.002, 0.018), (0, 0, TH - 0.014), "LaminateEdge", bevel=0.001)
LX, LY = TW / 2 - 0.075, TD / 2 - 0.070
for sx in (-1, 1):
    for sy in (-1, 1):
        short = 0.004 if (sx, sy) == (-1, 1) else 0.0  # one leg has lost its glide
        t.box((0.048, 0.048, TH - 0.026 - short), (sx * LX, sy * LY, (TH - 0.026 + short) / 2), "PineVarnished", bevel=0.004, segs=2)
        if not short:
            t.cyl(0.012, 0.004, (sx * LX, sy * LY, 0), "BlackPlastic", segs=10)
apron_z = TH - 0.026 - 0.050
for sy in (-1, 1):
    t.box((2 * LX - 0.048, 0.020, 0.100), (0, sy * LY, apron_z), "PineVarnished", bevel=0.0015)
for sx in (-1, 1):
    t.box((0.020, 2 * LY - 0.048, 0.100), (sx * LX, 0, apron_z), "PineVarnished", bevel=0.0015)
# Cutlery drawer in the front apron, pushed in a little crooked.
t.box((0.380, 0.004, 0.074), (-0.14, -LY - 0.0105, apron_z - 0.002), "PortCavity", bevel=0.0)
t.box((0.374, 0.018, 0.068), (-0.14, -LY - 0.013, apron_z - 0.002), "PineVarnished", rot=(0, 0, 0.9), bevel=0.002)
t.lathe([(0, 0), (0.008, 0), (0.007, 0.010), (0.014, 0.016), (0.012, 0.024), (0, 0.026)], "PineVarnished",
        loc=(-0.14, -LY - 0.022, apron_z - 0.002), rot=(90, 0, 0), segs=14)
m.marker("Top_Centre", (0, 0, TH))
m.export(os.path.join(OUT, "side_table.glb"))

# ---- Wall shelf ----
m = kit.Model("WallShelf")
s = m.root
s.box((0.60, 0.20, 0.018), (0, -0.100, -0.009), "Pine", bevel=0.0015)
for x in (-0.212, 0.188):  # not measured, just put up
    s.box((0.026, 0.003, 0.150), (x, -0.0015, -0.018 - 0.075), "BracketWhite", bevel=0.0006)
    s.box((0.026, 0.175, 0.003), (x, -0.0875, -0.0195), "BracketWhite", bevel=0.0006)
    bar(s, (x, -0.006, -0.150), (x, -0.150, -0.021), 0.014, 0.003, "BracketWhite", bevel=0.0005)
    for z in (-0.045, -0.140):
        s.cyl(0.0035, 0.0012, (x, -0.003, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
m.marker("Top_Centre", (0, -0.100, 0))
m.export(os.path.join(OUT, "wall_shelf.glb"))

# ---- Kick-sled ----
m = kit.Model("Kicksled")
k = m.root
HALF = 0.205  # half the track width
for side in (-1, 1):
    x = side * HALF
    # Runner: long flat steel, turned up at the front.
    k.box((0.007, 1.72, 0.022), (x, 0.10, 0.011), "SparkSteel", bevel=0.001)
    bar(k, (x, -0.760, 0.011), (x, -0.900, 0.060), 0.022, 0.007, "SparkSteel")
    bar(k, (x, -0.895, 0.055), (x, -0.960, 0.150), 0.022, 0.007, "SparkSteel")
    # Foot plates behind the seat.
    k.box((0.050, 0.26, 0.004), (x, 0.42, 0.024), "RubberBlack", bevel=0.001)
    # Upright from the runner to the handle, leaning back a little, and the front seat leg.
    bar(k, (x, 0.06, 0.022), (x * 0.98, 0.16, 0.900), 0.034, 0.022, "SparkWood", bevel=0.003)
    bar(k, (x, -0.26, 0.022), (x * 0.98, -0.22, 0.430), 0.030, 0.022, "SparkWood", bevel=0.003)
    # Seat rail and a steel stay from the runner front up to the seat.
    bar(k, (x * 0.98, -0.25, 0.425), (x * 0.98, 0.115, 0.455), 0.030, 0.022, "SparkWood", bevel=0.003)
    rod(k, (x, -0.62, 0.022), (x * 0.98, -0.24, 0.400), 0.005, "SparkSteel", segs=6)
# Seat slats, not quite evenly spaced.
for i, y in enumerate((-0.225, -0.150, -0.078, -0.004, 0.068)):
    k.box((2 * HALF + 0.03, 0.058, 0.014), (0, y, 0.447 + (y + 0.225) * 0.082), "SparkWood", bevel=0.003)
# Cross bars and the handle.
k.box((2 * HALF, 0.026, 0.020), (0, -0.245, 0.250), "SparkWood", bevel=0.003)
k.box((2 * HALF, 0.020, 0.050), (0, 0.128, 0.640), "SparkWood", bevel=0.003)
k.cyl(0.015, 2 * HALF + 0.09, (-HALF - 0.045, 0.162, 0.905), "SparkWood", rot=(0, 90, 0), segs=12, bevel=0.003)
m.export(os.path.join(OUT, "kicksled.glb"))

# ---- Snow shovel ----
m = kit.Model("SnowShovel")
sh = m.root
# Blade: three aluminium strips forming a shallow scoop, each with a steel wear edge.
for x, y, yaw in ((-0.1655, -0.0206, 14), (0.0, 0.0, 0), (0.1655, -0.0206, -14)):
    sh.box((0.171, 0.0025, 0.400), (x, y, 0.205), "Aluminium", rot=(0, 0, yaw), bevel=0.0006)
    sh.box((0.171, 0.005, 0.022), (x, y, 0.011), "SparkSteel", rot=(0, 0, yaw), bevel=0.001)
# Two pressed ribs up the middle strip.
for x in (-0.045, 0.045):
    sh.box((0.012, 0.006, 0.30), (x, 0.003, 0.20), "Aluminium", bevel=0.002)
# Socket and shaft.
sh.cyl(0.021, 0.20, (0, 0.016, 0.30), "Aluminium", segs=12)
for z in (0.34, 0.45):
    sh.cyl(0.004, 0.0015, (0, -0.005, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
sh.cyl(0.0165, 0.98, (0, 0.016, 0.44), "ShaftWood", segs=12)
# D-grip.
top = 1.42
sh.cyl(0.019, 0.075, (0, 0.016, top - 0.02), "BlackPlastic", segs=12)
bar(sh, (0, 0.016, top + 0.050), (-0.060, 0.016, top + 0.105), 0.022, 0.012, "BlackPlastic", bevel=0.003)
bar(sh, (0, 0.016, top + 0.050), (0.060, 0.016, top + 0.105), 0.022, 0.012, "BlackPlastic", bevel=0.003)
sh.cyl(0.014, 0.150, (-0.075, 0.016, top + 0.118), "BlackPlastic", rot=(0, 90, 0), segs=12, bevel=0.003)
m.export(os.path.join(OUT, "snow_shovel.glb"))

# ---- Skis and poles ----
m = kit.Model("Skis")
sk = m.root
for x, yaw, lean in ((-0.034, 2.0, 0.0), (0.030, -3.5, 0.012)):
    # Body, base down against the other ski, tip curling away at the top.
    sk.box((0.052, 0.014, 1.80), (x, lean, 0.90), "SkiTop", rot=(0, 0, yaw), bevel=0.003)
    sk.box((0.050, 0.004, 1.79), (x, lean + 0.0075, 0.90), "SkiBase", rot=(0, 0, yaw), bevel=0.001)
    sk.box((0.012, 0.0006, 1.50), (x, lean - 0.0072, 0.95), "SkiStripe", rot=(0, 0, yaw), bevel=0.0)
    bar(sk, (x, lean, 1.795), (x, lean - 0.035, 1.91), 0.046, 0.012, "SkiTop", bevel=0.003)
    bar(sk, (x, lean - 0.032, 1.90), (x, lean - 0.085, 1.975), 0.036, 0.010, "SkiTop", bevel=0.003)
    # Binding: toe plate with three pins and a wire bail.
    sk.box((0.075, 0.004, 0.060), (x, lean - 0.009, 0.84), "Aluminium", rot=(0, 0, yaw), bevel=0.001)
    sk.box((0.070, 0.016, 0.004), (x, lean - 0.016, 0.872), "Aluminium", rot=(0, 0, yaw), bevel=0.001)
    sk.box((0.060, 0.020, 0.003), (x, lean - 0.020, 0.845), "SpringSteel", rot=(18, 0, yaw), bevel=0.0008)
    sk.box((0.046, 0.003, 0.090), (x, lean - 0.0085, 0.74), "RubberBlack", rot=(0, 0, yaw), bevel=0.0008)
for x, tilt in ((-0.115, 1.2), (0.105, -2.0)):
    sk.cyl(0.0075, 1.40, (x, 0.004, 0.02), "Bamboo", rot=(0, tilt, 0), segs=8)
    for z in (0.35, 0.72, 1.06):  # bamboo nodes
        sk.cyl(0.0086, 0.004, (x + math.sin(math.radians(tilt)) * z, 0.004, z + 0.02), "Bamboo", rot=(0, tilt, 0), segs=8)
    sk.lathe([(0, 0), (0.004, 0.0), (0.006, 0.02), (0, 0.02)], "SpringSteel", loc=(x, 0.004, 0.0), segs=6)
    sk.lathe([(0.050, 0.0), (0.056, 0.003), (0.050, 0.006), (0.044, 0.003), (0.050, 0.0)], "Bamboo",
             loc=(x + math.sin(math.radians(tilt)) * 0.10, 0.004, 0.105), rot=(0, tilt, 0), segs=14)
    for a in (0, 90):
        sk.box((0.100, 0.006, 0.0015), (x + math.sin(math.radians(tilt)) * 0.10, 0.004, 0.108), "Leather", rot=(0, tilt, a), bevel=0.0)
    hx = x + math.sin(math.radians(tilt)) * 1.36
    sk.cyl(0.0095, 0.13, (x + math.sin(math.radians(tilt)) * 1.27, 0.004, 1.29), "Leather", rot=(0, tilt, 0), segs=8)
    sk.box((0.014, 0.002, 0.16), (hx + 0.012, 0.004, 1.34), "Leather", rot=(0, 14, 0), bevel=0.0)
m.export(os.path.join(OUT, "skis.glb"))
