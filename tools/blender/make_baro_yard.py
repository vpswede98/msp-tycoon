"""The yard behind Barometerboden at the end of January, seen through the deep window and the door: assets/models/baro_outside.glb.
In room coordinates, with tools/blender/outside_kit.py. The floor of the room is at 0, and the snow lies a hand or two under it.

    blender -b --factory-startup --python tools/blender/make_baro_yard.py
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import outside_kit as wild  # noqa: E402

OUT = kit.out_dir(sys.argv)
C = wild.C
SNOW = C["snow"]
m = wild.Mesh("Outside", 28)
rng = random.Random(28)


def path_from(x, z):
    """How far it is to the shovelled way: from the door to the gate in the house across, with an arm to the shed."""
    return min(wild.to_line([(0.65, 2.8), (0.72, 5.2), (1.6, 9.0), (2.4, 13.0)], x, z)[0], wild.to_line([(0.70, 5.0), (-3.5, 5.6), (-6.2, 4.2)], x, z)[0] + 0.12)


def ground(x, z):
    d = path_from(x, z)
    dug = wild.step(0.95, 0.52, d)
    deep = -0.24 + 0.16 * wild.noise(x * 0.5, z * 0.5, 5) + 0.04 * wild.noise(x * 2.1, z * 2.1, 9)
    heap = 0.20 * math.exp(-((d - 1.05) / 0.28) ** 2)
    low = -0.018 - 0.05 * wild.step(3.6, 6.0, z)
    return (deep + heap) * (1 - dug) + low * dug


xs = [-13, -10.6, -9.4, -8.2, -7.0, -6.0, -5.2, -4.5, -3.9, -3.4, -2.96, -2.4, -1.7, -1.1, -0.7, -0.45, -0.2, 0.0, 0.2, 0.4, 0.65, 0.9, 1.1, 1.3, 1.5, 1.7, 2.0, 2.4, 3.0, 3.8, 5.0, 6.5]
zs = [-9, -7, -5.5, -4.2, -3.2, -2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.3, 2.86, 3.2, 3.6, 4.0, 4.4, 4.8, 5.2, 5.6, 6.0, 6.6, 7.3, 8.1, 9.0, 10.0, 11.2, 12.4, 13.6]
for j in range(len(zs) - 1):
    for i in range(len(xs) - 1):
        x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
        if (x0 + x1) / 2 > -2.96 and (z0 + z1) / 2 < 2.86:
            continue
        pts = [(x0, ground(x0, z1), z1), (x1, ground(x1, z1), z1), (x1, ground(x1, z0), z0), (x0, ground(x0, z0), z0)]
        tint = []
        for px, _, pz in pts:
            d = path_from(px, pz)
            grey = wild.step(0.75, 0.25, d) * 0.22
            tint.append(wild.shade(wild.mix(SNOW, C["grit"], grey), 0.90 + 0.12 * wild.noise(px * 0.7, pz * 0.7, 3)))
        m.face(pts, tint, hold=0.6, smooth=True)
def footprint(x, z, yaw, side):
    """A boot in trodden snow: a sole and a heel, with a little more shade in them."""
    a = math.radians(yaw)
    y = ground(x, z) + 0.0045
    for pts, dark in (([(-0.030, -0.02), (-0.045, -0.10), (-0.032, -0.155), (0.004, -0.172), (0.036, -0.145), (0.046, -0.085), (0.034, -0.02)], 0.70), ([(-0.032, 0.105), (-0.034, 0.045), (0.034, 0.045), (0.032, 0.105), (0.0, 0.125)], 0.62)):
        ring = [(x + px * math.cos(a) + pz * math.sin(a), y, z - px * math.sin(a) + pz * math.cos(a)) for px, pz in pts]
        if sum((ring[i][0] * ring[(i + 1) % len(ring)][2] - ring[(i + 1) % len(ring)][0] * ring[i][2]) for i in range(len(ring))) > 0:
            ring.reverse()
        m.face(ring, wild.shade(SNOW, dark), 0.0)


# Footsteps he has not shovelled over since this morning, out and back.
for k in range(13):
    z = 3.1 + 0.62 * k
    x = 0.66 + 0.095 * (z - 2.8) * (1 if z > 5 else 0.3) + (0.09 if k % 2 else -0.09)
    footprint(x, z, 7 * math.sin(k * 2.3) + (5 if k % 2 else -5), 1)
    if k % 5 != 3:          # and back, with longer steps, since it was cold
        z = 3.3 + 0.71 * k
        if z < 11.2:
            footprint(0.90 + 0.095 * (z - 2.8) * (1 if z > 5 else 0.3) + (0.10 if k % 2 else -0.10), z, 180 + 6 * math.sin(k * 1.7), 1)
# Sand on the way, thrown by hand: thick at the door, and hardly any at the gate.
for k in range(210):
    z = 2.95 + 8.5 * rng.random() ** 2.2
    x = 0.66 + 0.095 * (z - 2.8) * (1 if z > 5 else 0.3) + rng.gauss(0, 0.21)
    s = 0.006 + 0.012 * rng.random()
    y = ground(x, z) + 0.0035
    m.face([(x - s, y, z + s * 0.6), (x + s * 0.8, y, z + s), (x + s, y, z - s * 0.7), (x - s * 0.5, y, z - s)], wild.shade(C["grit"], 0.7 + 0.5 * rng.random()), 0.0)
# Lumps from the shovel along both sides, and the shovel where he always puts it.
for k in range(46):
    z = 3.0 + 0.21 * k + 0.1 * rng.random()
    side = 1 if k % 2 else -1
    x = 0.66 + 0.095 * (z - 2.8) * (1 if z > 5 else 0.3) + side * (0.80 + 0.35 * rng.random())
    if 4.3 < z < 5.9 and side < 0:
        continue
    s = 0.07 + 0.12 * rng.random()
    m.box((x, ground(x, z) + s * 0.25, z), (s * 1.5, s, s * 1.2), wild.shade(SNOW, 0.90 + 0.10 * rng.random()), yaw=90 * rng.random(), lean=(0.3 * rng.random(), 0.25 * rng.random()), hold=0.75, foot=0.8)
m.stick((-0.62, -0.05, 3.62), (-0.86, 1.16, 3.70), 0.016, 0.015, C["wood"], 6)
m.box((-0.60, 0.05, 3.61), (0.44, 0.40, 0.03), C["tin"], lean=(0.0, 0.19), hold=0.0)

# The house across the yard: boards painted yellow ochre in a time with more money, a gate through it to the street, and five windows.
front = 13.6
wall, dark = C["ochre"], wild.shade(C["ochre"], 0.80)
m.face([(-14, -0.4, front), (1.15, -0.4, front), (1.15, 5.7, front), (-14, 5.7, front)][::-1], wall, 0.0)
m.face([(3.75, -0.4, front), (14, -0.4, front), (14, 5.7, front), (3.75, 5.7, front)][::-1], wall, 0.0)
m.face([(1.15, 3.0, front), (3.75, 3.0, front), (3.75, 5.7, front), (1.15, 5.7, front)][::-1], wall, 0.0)
for k in range(94):
    x = -14 + 0.30 * k
    lo = 3.02 if 1.10 < x < 3.80 else -0.3
    m.box((x, (lo + 5.7) / 2, front - 0.015), (0.045, 5.7 - lo, 0.03), wild.shade(wall, 0.90 + 0.12 * wild.noise(k * 0.9, 1.0, 7)))
m.box((0, 0.10, front - 0.06), (28, 0.65, 0.14), C["stone"])
m.box((-6, 3.10, front - 0.04), (14.2, 0.16, 0.08), C["white"])
m.box((9, 3.10, front - 0.04), (10.4, 0.16, 0.08), C["white"])
# The gate: a round-headed way through, with one leaf open and the street's light at its far end.
m.box((2.45, 1.4, front + 2.6), (2.6, 3.4, 0.1), wild.shade(SNOW, 0.75))
for s in (-1, 1):
    m.face([(2.45 + s * 1.3, -0.3, front), (2.45 + s * 1.3, -0.3, front + 2.5), (2.45 + s * 1.3, 3.0, front + 2.5), (2.45 + s * 1.3, 3.0, front)][::s], dark)
    m.box((2.45 + s * 1.38, 1.4, front - 0.05), (0.18, 3.3, 0.12), C["white"])
m.box((2.45, 3.02, front - 0.05), (2.94, 0.20, 0.12), C["white"])
m.box((1.62, 1.35, front - 0.35), (0.07, 2.85, 1.0), C["door"], yaw=24)
for x in (-11.2, -8.6, -6.0, -3.4, -0.8, 5.6, 8.2):
    wild.window_out(m, x, 0.85, front, 1.0, 1.55, (0, -1))
    wild.window_out(m, x, 3.75, front, 1.0, 1.45, (0, -1), lit=x in (-3.4,))
# Its roof: tin under half a metre of snow, and two chimneys.
m.face([(-14.4, 5.6, front - 0.45), (14.4, 5.6, front - 0.45), (14.4, 7.9, front + 3.4), (-14.4, 7.9, front + 3.4)][::-1], SNOW, 0.8)
m.box((0, 5.62, front - 0.42), (28.8, 0.24, 0.16), SNOW, hold=0.9)
for x in (-7.4, 4.4):
    m.box((x, 8.1, front + 2.6), (0.9, 1.7, 0.7), C["brick"])
    m.box((x, 9.0, front + 2.6), (0.98, 0.16, 0.78), SNOW, hold=0.9)

# To the west: a plank fence that leans, the neighbour's red shed, and roofs over it.
for k in range(76):
    z = -9.0 + 0.30 * k
    if z > front:
        break
    high = 1.72 + 0.05 * math.sin(k * 1.9)
    m.box((-10.2 + 0.03 * math.sin(k * 0.7), high / 2 - 0.35, z), (0.03, high, 0.255), wild.shade(C["wood_old"], 0.72 + 0.34 * wild.noise(k * 0.8, 4.0, 2)), lean=(0.03 * math.sin(k * 0.21), 0.0))
    if k % 3 == 0:
        m.box((-10.2, high - 0.31, z + 0.30), (0.13, 0.09 + 0.03 * math.sin(k), 0.92), SNOW, hold=0.9, foot=0.86)
shed = C["red"]
m.box((-7.6, 0.85, 4.3), (2.7, 2.6, 3.2), shed)
for k in range(11):
    m.box((-6.235, 0.85, 2.78 + 0.30 * k), (0.03, 2.55, 0.05), wild.shade(shed, 0.78))
m.box((-6.22, 0.68, 4.4), (0.05, 1.98, 0.96), wild.shade(C["red_old"], 0.9))
for s in (-1, 1):
    m.box((-6.20, 0.70, 4.4 + s * 0.53), (0.05, 2.04, 0.09), C["white"])
m.box((-6.20, 1.73, 4.4), (0.05, 0.09, 1.15), C["white"])
m.face([(-9.2, 2.05, 2.4), (-9.2, 2.05, 6.2), (-6.0, 2.62, 6.2), (-6.0, 2.62, 2.4)], SNOW, 0.9)
m.box((-6.02, 2.52, 4.3), (0.20, 0.22, 3.86), SNOW, hold=0.9, foot=0.8)
# Firewood along it, with a tin sheet on top, and a kick-sled that has stood there since New Year.
for row in range(6):
    for k in range(9):
        z = 0.72 + 0.20 * k + (0.10 if row % 2 else 0)
        m.stick((-7.6, -0.10 + 0.145 * row, z), (-6.98, -0.10 + 0.145 * row, z), 0.078, 0.074, wild.shade(C["log"], 0.75 + 0.45 * rng.random()), 6)
m.box((-7.28, 0.84, 1.55), (0.95, 0.03, 2.1), C["tin"], lean=(0.05, 0.0))
m.box((-7.28, 0.95, 1.55), (0.98, 0.20, 2.0), SNOW, lean=(0.05, 0.0), hold=0.9, foot=0.9)
x, z = -3.75, -1.75
y = ground(x, z)
for s in (-0.19, 0.19):
    m.path([(x - 0.9, y + 0.10, z + s), (x + 0.1, y + 0.06, z + s), (x + 0.75, y + 0.10, z + s), (x + 0.98, y + 0.26, z + s)], 0.011, C["pole"], 4)
    m.stick((x + 0.05, y + 0.06, z + s), (x - 0.20, y + 0.94, z + s), 0.013, 0.012, C["wood"], 5)
m.stick((x - 0.20, y + 0.94, z - 0.25), (x - 0.20, y + 0.94, z + 0.25), 0.016, 0.016, C["wood"], 6)
m.box((x + 0.30, y + 0.44, z), (0.34, 0.03, 0.42), C["wood"])
m.box((x + 0.30, y + 0.50, z), (0.32, 0.10, 0.40), SNOW, hold=0.9, foot=0.9)
# An apple tree with a net bag of fat for the tits, and one apple nobody reached.
tx, tz = -6.4, -2.6
ty = ground(tx, tz)
m.stick((tx, ty - 0.1, tz), (tx + 0.12, ty + 1.25, tz + 0.08), 0.125, 0.095, C["bark"], 7)
wild.bare_tree(m, (tx + 0.12, ty + 1.25, tz + 0.08), (0.25, 1.0, 0.15), 0.95, 0.080, 5, 61, bend=0.55, least=0.007)
wild.bare_tree(m, (tx + 0.10, ty + 1.15, tz + 0.08), (-0.75, 0.8, 0.45), 0.85, 0.062, 4, 62, bend=0.55, least=0.007)
m.stick((tx + 0.62, ty + 1.94, tz + 0.30), (tx + 0.62, ty + 1.70, tz + 0.30), 0.003, 0.003, C["rope"], 4)
m.box((tx + 0.62, ty + 1.64, tz + 0.30), (0.07, 0.10, 0.07), C["straw"], yaw=20)
# Two bins and a rain barrel with a lid of snow, by the corner.
for k, (bx, bz) in enumerate(((-3.55, 2.05), (-3.55, 1.32))):
    by = ground(bx, bz)
    m.box((bx, by + 0.52, bz), (0.60, 1.05, 0.56), wild.shade(C["bin"], 0.9 + 0.2 * k), yaw=3 - 5 * k)
    m.box((bx, by + 1.12, bz), (0.62, 0.16, 0.58), SNOW, yaw=3 - 5 * k, hold=0.9, foot=0.92)
# Over the fence: roofs, a gable, and the light over the sea behind them.
for px, pz, yaw, wide, deep, colour in ((-19, -8, 78, 11, 7, "red"), (-18, 5, 96, 10, 7, "white"), (-24, 16, 100, 12, 8, "ochre"), (-27, -20, 60, 12, 8, "red_old"), (-15, -19, 40, 10, 7, "ochre"), (-33, 2, 88, 12, 8, "white")):
    start = len(m.verts)
    wild.far_house(m, px, pz, yaw, wide, deep, colour)
    m.verts[start:] = [(a, b - 0.4, d) for a, b, d in m.verts[start:]]
m.box((-24, -0.6, 0), (27, 0.2, 60), SNOW)
wild.save([(m, "Outside")], "BaroOutside", os.path.join(OUT, "baro_outside.glb"))
