"""The family's estate car, 4.6 m, from the end of the eighties, as it stands in the sawmill's yard.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_car.py

OPEN_BOOT=1 writes sawmill_car_open.glb instead: the same car with its tailgate up and room in the back, for the yard
behind the auction.

Front faces -Y, the origin is on the ground in the middle of the car. The sides have holes for the wheels and for the
windows, and one looks in through the glass: seats, wheel, dashboard, and in the back what belongs to the firm.
Also writes its materials, for game/materials/shaders/car_paint.gdshader and car_glass.gdshader.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

PLATE = "NJR 482"       # three letters and three figures, black on white, as they were before there was a blue edge on them

# name: (colour, metallic, roughness, shine, dust, dirt)
OWN = {
    "CarPaint": ("#516C80", 0.0, 0.34, 0.85, 0.16, 0.75),
    "CarTrim": ("#1F2021", 0.0, 0.62, 0.30, 0.22, 0.55),
    "CarBlack": ("#0B0B0B", 0.0, 0.95, 0.0, 0.0, 0.0),
    "CarTyre": ("#232221", 0.0, 0.90, 0.0, 0.20, 0.9),
    "CarSteel": ("#8E9291", 0.3, 0.42, 0.6, 0.15, 0.6),
    "CarLens": ("#C8CDCB", 0.0, 0.10, 1.0, 0.10, 0.2),
    "CarRed": ("#7E1B16", 0.0, 0.16, 0.9, 0.10, 0.2),
    "CarAmber": ("#B5661C", 0.0, 0.16, 0.9, 0.10, 0.2),
    "CarPlate": ("#D6D6CF", 0.0, 0.40, 0.3, 0.05, 0.4),
    "CarLetters": ("#141414", 0.0, 0.50, 0.2, 0.0, 0.0),
    "CarMirror": ("#7F8C93", 0.0, 0.05, 2.2, 0.0, 0.0),
    "CarSeat": ("#4B4640", 0.0, 0.95, 0.0, 0.0, 0.0),
    "CarSeatStripe": ("#6A5B47", 0.0, 0.95, 0.0, 0.0, 0.0),
    "CarInside": ("#2A2826", 0.0, 0.80, 0.0, 0.0, 0.0),
    "CarRoofCloth": ("#77736A", 0.0, 0.95, 0.0, 0.0, 0.0),
    "CarOrange": ("#C05F2A", 0.0, 0.55, 0.1, 0.0, 0.0),
    "CarCarton": ("#8F6B45", 0.0, 0.92, 0.0, 0.0, 0.0),
    "CarPaper": ("#C9C6BA", 0.0, 0.90, 0.0, 0.0, 0.0),
}
for name, (colour, metal, rough, *_rest) in OWN.items():
    kit.MATERIALS[name] = (colour, metal, rough, 0.0, 1.0)
for name in ("CarGlass", "CarScreen"):
    kit.MATERIALS[name] = ("#1C2426", 0.0, 0.05, 0.0, 0.4)


def write_materials():
    folder = os.path.join(HERE, "..", "..", "game", "materials")

    def write(name, shader, values):
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "", '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")'] + ["shader_parameter/%s = %s" % pair for pair in values]
        with open(os.path.join(folder, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
    for name, (colour, metal, rough, shine, dust, dirt) in OWN.items():
        rgb = "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        write(name, "car_paint", [("albedo", rgb), ("roughness", rough), ("metallic", metal), ("shine", shine), ("dust", dust), ("dirt", dirt)])
    write("CarGlass", "car_glass", [("swept", "0.0")])
    write("CarScreen", "car_glass", [("swept", "1.0")])


OPEN = os.environ.get("OPEN_BOOT") == "1"
kit.TEXT_STEPS = 3
m = kit.Model("SawmillCarOpen" if OPEN else "SawmillCar")
b = m.root


def face(points, mat, out):
    """Seen from the side `out` points to, whichever way the corners were written."""
    pts = [Vector(p) for p in points]
    keep = [p for i, p in enumerate(pts) if (p - pts[i - 1]).length > 1e-4]
    if len(keep) < 3:
        return
    n = Vector()
    for i in range(len(keep)):
        n += (keep[i] - keep[0]).cross(keep[(i + 1) % len(keep)] - keep[0])
    if n.length < 1e-8:
        return
    b.poly(keep if n.dot(Vector(out)) > 0 else keep[::-1], mat)


def both(points, mat, out):
    face(points, mat, out)
    face(points, mat, -Vector(out))


# ------------------------------------------------------------- the lower body
FRONT, REAR = -2.27, 2.27                       # the painted ends. The bumpers stand out from them
AXLES = (-1.42, 1.34)
ARCH, HUB = 0.372, 0.315
SILL, BELT = 0.235, 0.905


def arch(y):
    """How high the lower edge of the side is there."""
    for a in AXLES:
        if abs(y - a) < ARCH:
            return max(SILL, 0.30 + math.sqrt(ARCH ** 2 - (y - a) ** 2))
    if y < -1.95:
        return SILL + 0.10 * min(1, (-1.95 - y) / 0.3)
    if y > 1.90:
        return SILL + 0.13 * min(1, (y - 1.90) / 0.36)
    return SILL


def belt(y):
    """The upper edge: falling over the bonnet, level along the windows."""
    if y < -1.05:
        return BELT - 0.115 * ((-1.05 - y) / 1.22) ** 1.25
    return BELT


def half(y, z):
    """Half the width there: a crease below the handles, tucked in above and below, and the corners drawn in."""
    w = 0.855
    if y < -1.9:
        w -= 0.055 * ((-1.9 - y) / 0.37) ** 2
    if y > 1.95:
        w -= 0.045 * ((y - 1.95) / 0.32) ** 2
    if z < 0.50:
        return w * (0.955 + 0.045 * (z - SILL) / (0.50 - SILL))
    if z < 0.62:
        return w
    return w * (1.0 - 0.050 * (z - 0.62) / (BELT - 0.62))


stations = {FRONT, REAR, -2.18, -2.05, -1.05, -0.4, 0.3, 2.02, 2.17}
for a in AXLES:
    stations |= {a + ARCH * math.sin(math.radians(k * 11.25)) for k in range(-8, 9)}
stations = sorted(stations)
for s in (-1, 1):
    for y0, y1 in zip(stations[:-1], stations[1:]):
        levels = [SILL, 0.50, 0.62, 2.0]
        for z0, z1 in zip(levels[:-1], levels[1:]):
            low0, low1 = max(z0, arch(y0 + 1e-6)), max(z0, arch(y1 - 1e-6))
            up0, up1 = min(z1, belt(y0)), min(z1, belt(y1))
            low0, low1 = min(low0, up0), min(low1, up1)
            face([(s * half(y0, low0), y0, low0), (s * half(y1, low1), y1, low1), (s * half(y1, up1), y1, up1), (s * half(y0, up0), y0, up0)], "CarPaint", (s, 0, 0))
    # The edge round the wheel is folded, and behind it is black.
    for a in AXLES:
        ring = [a + (ARCH - 0.002) * math.sin(math.radians(k * 11.25)) for k in range(-8, 9)]
        b.tube([(s * (half(y, arch(y)) - 0.004), y, arch(y) + 0.004) for y in ring], 0.011, "CarPaint", segs=6, smooth=False)
        wide = ARCH + 0.03
        rim = [(a + wide * math.sin(math.radians(k * 15)), 0.30 + wide * math.cos(math.radians(k * 15))) for k in range(-6, 7)]
        rim = [(rim[0][0], 0.16)] + rim + [(rim[-1][0], 0.16)]
        for (ya, za), (yb, zb) in zip(rim[:-1], rim[1:]):
            face([(s * 0.835, ya, za), (s * 0.835, yb, zb), (s * 0.55, yb, zb), (s * 0.55, ya, za)], "CarBlack", (0, a - (ya + yb) / 2, 0.30 - (za + zb) / 2))
        face([(s * 0.55, y, z) for y, z in rim], "CarBlack", (s, 0, 0))
        b.box((0.17, 0.012, 0.16), (s * 0.745, a + 0.405, 0.225), "CarTrim", rot=(6, 0, 0), bevel=0.003)       # mud flap
    # Doors: what is left of the gap between two sheets, and a black strip where other people's doors hit.
    for y in (-0.93, 0.13, 1.03):
        low, high = (SILL + 0.03, BELT) if y < 1 else (0.70, BELT)
        for z0, z1 in ((low, 0.50), (0.50, 0.62), (0.62, high)):
            if z1 > z0:
                face([(s * (half(y, z0) + 0.0012), y - 0.0035, z0), (s * (half(y, z0) + 0.0012), y + 0.0035, z0), (s * (half(y, z1) + 0.0012), y + 0.0035, z1), (s * (half(y, z1) + 0.0012), y - 0.0035, z1)], "CarBlack", (s, 0, 0))
    face([(s * (half(0, 0.272) + 0.0012), -0.93, 0.268), (s * (half(0, 0.272) + 0.0012), 0.96, 0.268), (s * (half(0, 0.278) + 0.0012), 0.96, 0.275), (s * (half(0, 0.278) + 0.0012), -0.93, 0.275)], "CarBlack", (s, 0, 0))
    for y0, y1 in ((-0.915, 0.115), (0.145, 0.935), (1.735, 2.13), (-2.10, -1.815)):
        b.box((0.020, y1 - y0, 0.050), (s * (half((y0 + y1) / 2, 0.56) + 0.004), (y0 + y1) / 2, 0.555), "CarTrim", bevel=0.007)
    for y in (0.005, 0.905):
        b.box((0.006, 0.175, 0.052), (s * (half(y, 0.80) + 0.0), y, 0.80), "CarBlack", bevel=0.002)
        b.box((0.016, 0.155, 0.022), (s * (half(y, 0.81) + 0.014), y, 0.808), "CarTrim", bevel=0.005)
    b.cyl(0.009, 0.004, (s * (half(-0.12, 0.80) + 0.0), -0.115, 0.795), "CarSteel", rot=(0, 90 * s, 0), segs=10)
# Filler, on the right behind.
face([(half(1.9, z) + 0.0015, y, z) for y, z in ((1.83, 0.71), (1.98, 0.71), (1.98, 0.85), (1.83, 0.85))], "CarBlack", (1, 0, 0))
face([(half(1.9, z) + 0.0025, y, z) for y, z in ((1.837, 0.717), (1.973, 0.717), (1.973, 0.843), (1.837, 0.843))], "CarPaint", (1, 0, 0))

# The floor, so that no light comes up through it, and what hangs under it.
face([(-0.80, FRONT + 0.02, 0.26), (0.80, FRONT + 0.02, 0.26), (0.80, REAR - 0.02, 0.26), (-0.80, REAR - 0.02, 0.26)], "CarBlack", (0, 0, -1))
b.tube([(-0.30, -0.6, 0.215), (-0.32, 0.9, 0.215), (-0.46, 1.75, 0.23), (-0.46, 2.33, 0.235)], 0.024, "CarSteel", segs=8)
b.box((0.32, 0.55, 0.13), (-0.42, 1.95, 0.25), "CarTrim", bevel=0.03)

# ------------------------------------------------------------- the bonnet, falling forwards, with a flat raised middle
rows = []
for y in (-1.02, -1.40, -1.80, -2.10, -2.22, FRONT):
    z, w = belt(y), half(y, belt(y))
    rows.append([(-w, y, z), (-w + 0.045, y, z + 0.022), (-0.36, y, z + 0.036), (-0.345, y, z + 0.043), (0.345, y, z + 0.043), (0.36, y, z + 0.036), (w - 0.045, y, z + 0.022), (w, y, z)])
rows[-1] = [(x, y, z - (0.010 if abs(x) > 0.5 else 0.024)) for x, y, z in rows[-1]]
for r0, r1 in zip(rows[:-1], rows[1:]):
    for i in range(7):
        face([r0[i], r0[i + 1], r1[i + 1], r1[i]], "CarPaint", (0, -0.1, 1))
for s in (-1, 1):       # the gap along the bonnet
    for r0, r1 in zip(rows[:-2], rows[1:-1]):
        i = 1 if s < 0 else 6
        p, q = Vector(r0[i]) + Vector((0, 0, 0.0015)), Vector(r1[i]) + Vector((0, 0, 0.0015))
        face([p, q, q + Vector((-s * 0.006, 0, 0.0003)), p + Vector((-s * 0.006, 0, 0.0003))], "CarBlack", (0, 0, 1))
# Black grille where the wipers lie.
face([(-0.76, -1.085, 0.963), (0.76, -1.085, 0.963), (0.74, -0.985, 0.955), (-0.74, -0.985, 0.955)], "CarTrim", (0, 0, 1))
face([(-0.76, -1.085, 0.963), (0.76, -1.085, 0.963), (0.76, -1.085, 0.915), (-0.76, -1.085, 0.915)], "CarTrim", (0, -1, 0))
for s in (-1, 1):
    face([(s * 0.76, -1.085, 0.963), (s * 0.74, -0.985, 0.955), (s * 0.74, -0.985, 0.90), (s * 0.76, -1.085, 0.90)], "CarTrim", (s, 0, 0))
for i in range(14):
    b.box((0.034, 0.060, 0.004), (-0.60 + 0.092 * i, -1.045, 0.965), "CarBlack", bevel=0.0)
for x in (-0.44, 0.16):
    b.cyl(0.013, 0.022, (x, -1.03, 0.962), "CarTrim", segs=8)
    b.tube([(x, -1.03, 0.982), (x + 0.24, -1.005, 0.992), (x + 0.47, -0.985, 0.985)], 0.0055, "CarTrim", segs=5, smooth=False)
    b.box((0.46, 0.010, 0.016), (x + 0.33, -0.978, 0.985), "CarBlack", rot=(0, 1, 2), bevel=0.0)

# ------------------------------------------------------------- the front
Y = FRONT
w = half(Y, 0.5)
face([(-w, Y, 0.33), (w, Y, 0.33), (w, Y, 0.60), (-w, Y, 0.60)], "CarPaint", (0, -1, 0))
top = belt(Y)
face([(-w * 0.96, Y, 0.60), (w * 0.96, Y, 0.60), (w * 0.96, Y, top), (0.36, Y, top + 0.026), (0.345, Y, top + 0.028), (-0.345, Y, top + 0.028), (-0.36, Y, top + 0.026), (-w * 0.96, Y, top)], "CarPaint", (0, -1, 0))
b.box((0.76, 0.030, 0.170), (0, Y - 0.008, 0.695), "CarBlack", bevel=0.004)
for i in range(19):
    b.box((0.008, 0.020, 0.158), (-0.351 + 0.039 * i, Y - 0.022, 0.695), "CarTrim", bevel=0.0)
for z in (0.610, 0.780):
    b.box((0.79, 0.030, 0.014), (0, Y - 0.020, z), "CarSteel", bevel=0.004)
for s in (-1, 1):
    b.box((0.285, 0.030, 0.165), (s * 0.535, Y - 0.006, 0.695), "CarTrim", bevel=0.006)
    # The bowl behind the glass is bright, and the glass has ribs moulded in it.
    b.box((0.258, 0.020, 0.140), (s * 0.535, Y - 0.018, 0.695), "CarLens", bevel=0.008, segs=2)
    b.cyl(0.050, 0.002, (s * 0.515, Y - 0.0285, 0.695), "CarSteel", rot=(90, 0, 0), segs=20)
    for i in range(9):
        b.box((0.0025, 0.003, 0.128), (s * (0.427 + 0.027 * i), Y - 0.029, 0.695), "CarSteel", bevel=0.0)
    b.box((0.110, 0.070, 0.140), (s * 0.735, Y + 0.018, 0.695), "CarAmber", bevel=0.010)


def bumper(y, way, z, wide=0.845):
    """A black bar with the ends bent back round the corners, and a harder strip along the middle of it."""
    path = [(-wide, y - way * 0.46), (-wide, y - way * 0.13), (-wide + 0.10, y - way * 0.015), (wide - 0.10, y - way * 0.015), (wide, y - way * 0.13), (wide, y - way * 0.46)]
    if way > 0:
        out = lambda p, k: (p[0], p[1])  # noqa: E731
    profile = [(0.0, -0.080), (0.055, -0.080), (0.075, -0.045), (0.075, 0.045), (0.060, 0.078), (0.0, 0.080)]
    normals = [(-1, 0), (-1, way * 0.35), (-0.45, way), (0.45, way), (1, way * 0.35), (1, 0)]
    rings = [[(px + nx * d, py + ny * d, z + h) for d, h in profile] for (px, py), (nx, ny) in zip(path, normals)]
    for r0, r1 in zip(rings[:-1], rings[1:]):
        middle = (Vector(r0[2]) + Vector(r1[3])) / 2 - (Vector(r0[0]) + Vector(r1[5])) / 2
        for i, tip in ((0, (0, 0, -1)), (1, middle + Vector((0, 0, -0.04))), (2, middle), (3, middle + Vector((0, 0, 0.03))), (4, (0, 0, 1))):
            face([r0[i], r1[i], r1[i + 1], r0[i + 1]], "CarTrim", tip)
    for ring in (rings[0], rings[-1]):
        face(ring, "CarTrim", (0, -way, 0))
    b.box((1.36, 0.012, 0.026), (0, y + way * 0.060, z + 0.012), "CarSteel", bevel=0.003)


bumper(FRONT, -1, 0.455)
bumper(REAR, 1, 0.470)
b.box((1.30, 0.05, 0.13), (0, FRONT + 0.03, 0.31), "CarTrim", bevel=0.01)       # under the bumper
b.box((1.10, 0.05, 0.10), (0, REAR - 0.05, 0.35), "CarTrim", bevel=0.01)


def plate(y, z, way):
    b.box((0.520, 0.010, 0.112), (0, y, z), "CarPlate", bevel=0.003)
    turn = (0, 0, 0) if way < 0 else (0, 0, 180)
    for word, x in ((PLATE[:3], -0.116), (PLATE[4:], 0.116)):
        b.text(word, 0.112, (x * -way, y + way * 0.0056, z - 0.001), "CarLetters", rot=turn, bold=True)
        b.text(word, 0.112, (x * -way + 0.0022, y + way * 0.0057, z - 0.0022), "CarLetters", rot=turn, bold=True)
    for s in (-1, 1):
        b.cyl(0.006, 0.003, (s * 0.243, y + way * 0.005, z), "CarSteel", rot=(90 * -way, 0, 0), segs=6)


b.box((0.55, 0.03, 0.13), (0, FRONT - 0.082, 0.432), "CarTrim", bevel=0.004)
plate(FRONT - 0.102, 0.432, -1)

# ------------------------------------------------------------- the cabin
ROOF = 1.375        # where the sides meet the roof


def pane(y, z, s, inn=0.0):
    """A place on the side of the cabin. It leans in upwards."""
    return (s * (0.798 - 0.150 * (z - BELT) / (ROOF - BELT) - inn), y, z)


SCREEN_LOW, SCREEN_HIGH = -1.00, -0.38
BACK_LOW, BACK_HIGH = 2.215, 1.985
# The tailgate turns on hinges at the back edge of the roof. Shut, this is nothing.
LIFTED = Matrix.Translation((0, BACK_HIGH, ROOF)) @ Matrix.Rotation(math.radians(96), 4, "X") @ Matrix.Translation((0, -BACK_HIGH, -ROOF)) if OPEN else Matrix.Identity(4)
slope = lambda z, low, high: low + (high - low) * (z - BELT) / (ROOF - BELT)  # noqa: E731
LOW, HIGH = 0.935, 1.335            # the edges of the side windows
windows = [
    [(slope(LOW, SCREEN_LOW, SCREEN_HIGH) + 0.115, LOW), (0.085, LOW), (0.070, HIGH), (slope(HIGH, SCREEN_LOW, SCREEN_HIGH) + 0.090, HIGH)],
    [(0.180, LOW), (0.985, LOW), (0.915, HIGH), (0.165, HIGH)],
    [(1.090, LOW), (slope(LOW, BACK_LOW, BACK_HIGH) - 0.125, LOW), (slope(HIGH, BACK_LOW, BACK_HIGH) - 0.115, HIGH), (1.020, HIGH)],
]
for s in (-1, 1):
    out = (s, 0, 0.3)
    # Below and above the windows, and the pillars between them.
    corner = lambda z: (slope(z, SCREEN_LOW, SCREEN_HIGH), slope(z, BACK_LOW, BACK_HIGH))  # noqa: E731
    for z0, z1 in ((BELT, LOW), (HIGH, ROOF)):
        face([pane(corner(z0)[0], z0, s), pane(corner(z0)[1], z0, s), pane(corner(z1)[1], z1, s), pane(corner(z1)[0], z1, s)], "CarPaint", out)
    # The sill of the windows, out to the side of the car.
    face([(s * half(0, BELT), -1.02, BELT), (s * half(0, BELT), 1.95, BELT), pane(1.95, BELT + 0.004, s), pane(-1.02, BELT + 0.004, s)], "CarTrim", (0, 0, 1))
    face([(s * half(0, BELT), 1.95, BELT), (s * half(REAR, BELT), REAR, BELT), pane(BACK_LOW, BELT + 0.004, s), pane(1.95, BELT + 0.004, s)], "CarPaint", (0, 0, 1))
    edges = [(corner(LOW)[0], corner(HIGH)[0])] + [(e[1][0], e[2][0]) for e in windows]
    nexts = [(e[0][0], e[3][0]) for e in windows] + [(corner(LOW)[1], corner(HIGH)[1])]
    for i, ((a0, a1), (c0, c1)) in enumerate(zip(edges, nexts)):
        mat = "CarPaint" if i in (0, 3) else "CarTrim"
        face([pane(a0, LOW, s), pane(c0, LOW, s), pane(c1, HIGH, s), pane(a1, HIGH, s)], mat, out)
        face([pane(a0, LOW, s, 0.03), pane(c0, LOW, s, 0.03), pane(c1, HIGH, s, 0.03), pane(a1, HIGH, s, 0.03)], "CarRoofCloth", (-s, 0, 0))
    for quad in windows:
        face([pane(y, z, s, 0.010) for y, z in quad], "CarGlass", out)
        # Rubber round the glass, with a depth to it.
        for (y0, z0), (y1, z1) in zip(quad, quad[1:] + quad[:1]):
            my, mz = sum(p[0] for p in quad) / 4, sum(p[1] for p in quad) / 4
            face([pane(y0, z0, s, -0.001), pane(y1, z1, s, -0.001), pane(y1, z1, s, 0.030), pane(y0, z0, s, 0.030)], "CarTrim", (0, my - (y0 + y1) / 2, mz - (z0 + z1) / 2))
    # Rain gutter, and the rail of the roof rack.
    b.tube([pane(slope(BELT + 0.03, SCREEN_LOW, SCREEN_HIGH), BELT + 0.03, s, -0.002), pane(SCREEN_HIGH, ROOF + 0.004, s, -0.004), pane(BACK_HIGH, ROOF + 0.004, s, -0.004)], 0.008, "CarTrim", segs=6, smooth=False)
    b.tube([(s * 0.555, -0.10, ROOF + 0.075), (s * 0.555, 1.80, ROOF + 0.075)], 0.012, "CarTrim", segs=8, smooth=False)
    for y in (-0.08, 0.55, 1.18, 1.78):
        b.box((0.022, 0.050, 0.055), (s * 0.555, y, ROOF + 0.048), "CarTrim", bevel=0.004)
    # Mirrors: a housing that is deeper in the middle, and the glass looks back.
    old = b.xform
    b.xform = Matrix.Translation((s * 0.905, -0.755, 0.985)) @ Matrix.Rotation(math.radians(-8 * s), 4, "Z")
    back = [(-0.088, 0.045, -0.052), (0.088, 0.045, -0.052), (0.092, 0.045, 0.040), (0.070, 0.045, 0.060), (-0.075, 0.045, 0.060), (-0.092, 0.045, 0.036)]
    front = [(x * 0.62, -0.035, z * 0.60) for x, y, z in back]
    for i in range(6):
        j = (i + 1) % 6
        face([back[i], back[j], front[j], front[i]], "CarTrim", ((back[i][0] + back[j][0]) / 2, -0.03, (back[i][2] + back[j][2]) / 2))
    face(front, "CarTrim", (0, -1, 0))
    face(back, "CarTrim", (0, 1, 0))
    face([(x * 0.90, 0.0462, z * 0.87) for x, y, z in back], "CarMirror", (0, 1, 0))
    b.xform = old
    b.box((0.085, 0.060, 0.030), (s * 0.812, -0.775, 0.950), "CarTrim", rot=(0, -14 * s, 0), bevel=0.006)

# The windscreen and the window behind, in black rubber, and the roof with a little rise in it.
for (low, high, mat, way) in ((SCREEN_LOW, SCREEN_HIGH, "CarScreen", -1), (BACK_LOW, BACK_HIGH, "CarGlass", 1)):
    def at(u, z, d=0.0):
        """u is -1 to 1 across."""
        x = u * (0.798 - 0.150 * (z - BELT) / (ROOF - BELT))
        return (x, slope(z, low, high) + way * d, z + d * 0.4)
    z0, z1 = BELT + 0.012, ROOF - 0.012
    y_out = (0, way, 0.5)
    b.xform = LIFTED if way > 0 else Matrix.Identity(4)
    face([at(-0.945, z0 + 0.028), at(0.945, z0 + 0.028), at(0.930, z1 - 0.022), at(-0.930, z1 - 0.022)], mat, y_out)
    ring_out = [at(-1, BELT), at(1, BELT), at(1, ROOF), at(-1, ROOF)]
    ring_in = [at(-0.945, z0 + 0.028, 0.002), at(0.945, z0 + 0.028, 0.002), at(0.930, z1 - 0.022, 0.002), at(-0.930, z1 - 0.022, 0.002)]
    ring_mid = [tuple(p[k] + (q[k] - p[k]) * 0.45 for k in range(3)) for p, q in zip(ring_out, ring_in)]
    for i in range(4):
        j = (i + 1) % 4
        face([ring_out[i], ring_out[j], ring_mid[j], ring_mid[i]], "CarPaint", y_out)
        face([ring_mid[i], ring_mid[j], ring_in[j], ring_in[i]], "CarTrim", y_out)
        face([ring_out[i], ring_out[j], ring_in[j], ring_in[i]], "CarRoofCloth", (0, -way, 0))
b.xform = Matrix.Identity(4)
rows = []
for y, rise in ((SCREEN_HIGH, 0.0), (SCREEN_HIGH + 0.10, 0.018), (0.45, 0.032), (1.30, 0.028), (BACK_HIGH - 0.08, 0.016), (BACK_HIGH, 0.0)):
    e = 0.648
    rows.append([(-e, y, ROOF), (-e + 0.055, y, ROOF + 0.018 + rise * 0.5), (-0.30, y, ROOF + 0.022 + rise), (0.30, y, ROOF + 0.022 + rise), (e - 0.055, y, ROOF + 0.018 + rise * 0.5), (e, y, ROOF)])
rows[0] = [(x, y, ROOF) for x, y, z in rows[0]]
rows[-1] = [(x, y, ROOF) for x, y, z in rows[-1]]
for r0, r1 in zip(rows[:-1], rows[1:]):
    for i in range(5):
        face([r0[i], r0[i + 1], r1[i + 1], r1[i]], "CarPaint", (0, 0, 1))
face([(-0.64, SCREEN_HIGH, ROOF - 0.01), (0.64, SCREEN_HIGH, ROOF - 0.01), (0.64, BACK_HIGH, ROOF - 0.01), (-0.64, BACK_HIGH, ROOF - 0.01)], "CarRoofCloth", (0, 0, -1))
b.box((0.020, 0.034, 0.016), (0.456, -0.372, 1.380), "CarTrim", bevel=0.004)
b.tube([(0.456, -0.375, 1.380), (0.45, 0.10, 1.80)], 0.0022, "CarTrim", segs=5, smooth=False)      # aerial

# ------------------------------------------------------------- the back
Y = REAR
w = half(Y, 0.55)
face([(-w * 0.97, Y, 0.36), (w * 0.97, Y, 0.36), (w, Y, 0.62), (-w, Y, 0.62)], "CarPaint", (0, 1, 0))
if OPEN:
    # The corners stay where they are with their lamps. What is between them goes up, and has a lining.
    GATE, up = 0.612, half(Y, BELT)
    for s in (-1, 1):
        face([(s * GATE, Y, 0.62), (s * w, Y, 0.62), (s * up, Y, BELT), (s * GATE, Y, BELT)], "CarPaint", (0, 1, 0))
        face([(s * GATE, Y, BELT), (s * up, Y, BELT), (s * 0.798, BACK_LOW, BELT + 0.004), (s * GATE, BACK_LOW, BELT + 0.004)], "CarPaint", (0, 0, 1))
        face([(s * GATE, Y, 0.62), (s * GATE, Y, BELT), (s * GATE, 2.17, BELT), (s * GATE, 2.17, 0.62)], "CarPaint", (-s, 0, 0))
        face([(s * GATE, 2.17, 0.62), (s * GATE, 2.17, BELT), (s * 0.78, 2.17, BELT), (s * 0.78, 2.17, 0.62)], "CarInside", (0, -1, 0))
        b.tube([(s * 0.600, 2.12, 1.02), (s * 0.585, 2.30, 1.27), (s * 0.570, 2.47, 1.50)], 0.0085, "CarTrim", segs=8, smooth=False)      # gas struts
        b.tube([(s * 0.578, 2.38, 1.38), (s * 0.565, 2.53, 1.625)], 0.0050, "CarSteel", segs=8, smooth=False)
    b.box((1.22, 0.16, 0.030), (0, 2.20, 0.612), "CarTrim", bevel=0.006)      # the worn edge things are pulled over
    b.xform = LIFTED
    face([(-GATE, Y, 0.62), (GATE, Y, 0.62), (GATE, Y, BELT), (-GATE, Y, BELT)], "CarPaint", (0, 1, 0))
    face([(-GATE, Y, BELT), (GATE, Y, BELT), (GATE, BACK_LOW, BELT + 0.004), (-GATE, BACK_LOW, BELT + 0.004)], "CarPaint", (0, 0, 1))
    b.box((2 * GATE - 0.02, 0.030, 0.300), (0, Y - 0.030, 0.775), "CarInside", bevel=0.008)
    b.box((2 * GATE, 0.050, 0.012), (0, Y - 0.020, 0.624), "CarPaint", bevel=0.002)
    b.box((0.14, 0.012, 0.030), (0.28, Y - 0.048, 0.660), "CarBlack", bevel=0.003)      # to pull it down by
    b.xform = Matrix.Identity(4)
else:
    face([(-w, Y, 0.62), (w, Y, 0.62), (half(Y, BELT), Y, BELT), (-half(Y, BELT), Y, BELT)], "CarPaint", (0, 1, 0))
    face([(-half(Y, BELT), Y, BELT), (half(Y, BELT), Y, BELT), (0.798, BACK_LOW, BELT + 0.004), (-0.798, BACK_LOW, BELT + 0.004)], "CarPaint", (0, 0, 1))
for s in (-1, 1):
    for z, high, mat in ((0.640, 0.075, "CarRed"), (0.712, 0.060, "CarLens"), (0.773, 0.055, "CarAmber"), (0.843, 0.078, "CarRed")):
        b.box((0.135, 0.060, high), (s * 0.705, Y - 0.006, z), mat, bevel=0.006)
    b.box((0.150, 0.050, 0.300), (s * 0.705, Y - 0.010, 0.742), "CarTrim", bevel=0.006)
    b.box((0.006, 0.003, 0.52), (s * 0.615, Y + 0.0005, 0.64), "CarBlack", bevel=0.0)
b.xform = LIFTED
b.box((1.20, 0.006, 0.150), (0, Y + 0.001, 0.700), "CarTrim", bevel=0.002)
plate(Y + 0.012, 0.690, 1)
b.box((0.46, 0.045, 0.030), (0, Y + 0.016, 0.790), "CarTrim", bevel=0.007)       # the lamp over the plate, which is the handle too
b.cyl(0.010, 0.006, (0.30, Y, 0.835), "CarSteel", rot=(-90, 0, 0), segs=10)
b.cyl(0.016, 0.026, (0, Y - 0.02, 0.905), "CarTrim", segs=10)
b.tube([(0, Y - 0.018, 0.925), (-0.20, 2.222, 0.945), (-0.40, 2.215, 0.965)], 0.0055, "CarTrim", segs=5, smooth=False)
b.box((0.36, 0.010, 0.014), (-0.30, 2.205, 0.970), "CarBlack", rot=(0, 3, 0), bevel=0.0)
b.xform = Matrix.Identity(4)
b.tube([(0, 2.10, 0.33), (0, 2.42, 0.33), (0, 2.46, 0.36), (0, 2.46, 0.41)], 0.016, "CarTrim", segs=8, smooth=False)       # towbar
b.sphere(0.025, (0, 2.46, 0.43), "CarSteel") if hasattr(b, "sphere") else b.lathe([(0, -0.025), (0.018, -0.018), (0.025, 0), (0.018, 0.018), (0, 0.025)], "CarSteel", loc=(0, 2.46, 0.43), segs=10)

# ------------------------------------------------------------- wheels
for y in AXLES:
    for s in (-1, 1):
        old = b.xform
        b.xform = Matrix.Translation((s * 0.742, y, HUB - 0.010)) @ Matrix.Rotation(math.radians(90 * s), 4, "Y") @ Matrix.Rotation(y * 3 + s, 4, "Z")
        r, h = HUB, 0.092
        b.lathe([(0.190, -h * 0.8), (0.205, -h), (0.265, -h * 1.04), (r - 0.018, -h * 0.90), (r - 0.003, -h * 0.68), (r, 0), (r - 0.003, h * 0.68), (r - 0.018, h * 0.90), (0.265, h * 1.04), (0.205, h), (0.190, h * 0.8)], "CarTyre", segs=40)
        for z in (-0.040, -0.013, 0.013, 0.040):          # tread: the ribs between four grooves
            b.lathe([(r - 0.002, z - 0.010), (r + 0.0045, z - 0.008), (r + 0.0045, z + 0.008), (r - 0.002, z + 0.010)], "CarTyre", segs=40)
        # Steel rim with a row of holes, and a plain cap in the middle.
        b.lathe([(0.194, h * 0.92), (0.186, h * 0.98), (0.180, h * 0.78), (0.172, h * 0.42), (0.150, h * 0.34), (0.120, h * 0.52), (0.078, h * 0.58), (0.0, h * 0.58)], "CarSteel", segs=32, side="up")
        for k in range(12):
            a = 2 * math.pi * k / 12
            b.cyl(0.0125, 0.0012, (0.138 * math.cos(a), 0.138 * math.sin(a), h * 0.455), "CarBlack", segs=8)
        b.lathe([(0.066, h * 0.56), (0.064, h * 0.76), (0.052, h * 0.86), (0, h * 0.90)], "CarTrim", segs=20, side="up")
        b.xform = old

# ------------------------------------------------------------- inside
FLOOR = 0.36
face([(-0.80, -0.95, FLOOR), (0.80, -0.95, FLOOR), (0.80, 1.05, FLOOR), (-0.80, 1.05, FLOOR)], "CarInside", (0, 0, 1))
for s in (-1, 1):
    face([(s * 0.785, -1.0, FLOOR), (s * 0.785, 2.2, FLOOR), (s * 0.775, 2.2, BELT + 0.02), (s * 0.775, -1.0, BELT + 0.02)], "CarInside", (-s, 0, 0))
b.box((1.54, 0.36, 0.30), (0, -0.83, 0.760), "CarInside", bevel=0.03)
b.box((0.40, 0.24, 0.075), (-0.36, -0.74, 0.935), "CarInside", bevel=0.02)       # over the instruments
b.box((0.25, 0.10, 0.20), (0.02, -0.655, 0.780), "CarTrim", bevel=0.008)
b.box((0.18, 0.006, 0.048), (0.02, -0.603, 0.815), "CarBlack", bevel=0.001)      # the radio
b.box((0.24, 0.80, 0.16), (0, -0.20, 0.44), "CarInside", bevel=0.02)
b.tube([(0, -0.42, 0.50), (0, -0.40, 0.66)], 0.008, "CarTrim", segs=6, smooth=False)
b.box((0.042, 0.042, 0.055), (0, -0.40, 0.68), "CarTrim", bevel=0.012)
# The wheel, on the left. It faces the driver, and its column goes down into the dashboard.
old = b.xform
b.xform = Matrix.Translation((-0.36, -0.545, 0.885)) @ Matrix.Rotation(math.radians(-62), 4, "X")
b.tube([(0.185 * math.cos(math.radians(k * 15)), 0.185 * math.sin(math.radians(k * 15)), 0) for k in range(25)], 0.013, "CarTrim", segs=6, smooth=False)
b.box((0.35, 0.050, 0.018), (0, 0.0, -0.012), "CarTrim", bevel=0.005)
b.box((0.050, 0.17, 0.018), (0, 0.09, -0.012), "CarTrim", bevel=0.005)
b.box((0.130, 0.095, 0.035), (0, -0.01, -0.005), "CarTrim", bevel=0.012)
b.cyl(0.03, 0.30, (0, 0, -0.31), "CarInside", segs=10)
b.xform = old


def seat(x, y, wide, heads):
    b.box((wide, 0.50, 0.15), (x, y, 0.545), "CarSeat", rot=(6, 0, 0), bevel=0.04)
    b.box((wide, 0.13, 0.60), (x, y + 0.285, 0.845), "CarSeat", rot=(-15, 0, 0), bevel=0.045)
    b.box((wide * 0.62, 0.012, 0.50), (x, y + 0.2155, 0.845), "CarSeatStripe", rot=(-15, 0, 0), bevel=0.004)
    for hx in heads:
        b.box((0.24, 0.085, 0.155), (x + hx, y + 0.395, 1.215), "CarSeat", rot=(-12, 0, 0), bevel=0.030)
        for s in (-1, 1):
            b.tube([(x + hx + s * 0.06, y + 0.375, 1.10), (x + hx + s * 0.06, y + 0.390, 1.18)], 0.005, "CarSteel", segs=5, smooth=False)


seat(-0.37, -0.15, 0.50, (0,))
seat(0.37, -0.11, 0.50, (0,))
seat(0.0, 0.72, 1.36, (-0.40, 0.40))
for x, y, wide in ((-0.37, -0.15, 0.36), (0.37, -0.11, 0.36), (0.0, 0.72, 1.30)):       # what they stand on
    b.box((wide, 0.42, 0.14), (x, y, FLOOR + 0.065), "CarInside", bevel=0.01)
# The boot: a carpet, a carton, a coil of orange cable, and a road atlas on the dashboard.
b.box((1.50, 1.12, 0.05), (0, 1.62, 0.600), "CarInside", bevel=0.01)
if not OPEN:        # that day it stayed at home, to make room
    b.box((0.42, 0.34, 0.26), (-0.38, 1.50, 0.757), "CarCarton", rot=(0, 0, 9), bevel=0.004)
    b.box((0.42, 0.045, 0.001), (-0.38, 1.50, 0.8878), "CarPaper", rot=(0, 0, 9), bevel=0.0)
for k, r in enumerate((0.165, 0.152, 0.163, 0.156)):
    b.tube([(0.36 + r * math.cos(math.radians(i * 20 + k * 7)), 1.62 + r * math.sin(math.radians(i * 20 + k * 7)), 0.636 + 0.016 * k + 0.004 * math.sin(i)) for i in range(19)], 0.0095, "CarOrange", segs=6, smooth=False)
b.box((0.22, 0.30, 0.012), (0.42, -0.84, 0.918), "CarPaper", rot=(3, 0, 14), bevel=0.002)
b.box((0.18, 0.05, 0.008), (0.0, -0.44, 1.290), "CarTrim", rot=(74, 0, 0), bevel=0.003)       # mirror
b.tube([(0, -0.440, 1.300), (0, -0.474, 1.303)], 0.005, "CarTrim", segs=6, smooth=False)

write_materials()
m.export(os.path.join(kit.out_dir(sys.argv), "sawmill_car_open.glb" if OPEN else "sawmill_car.glb"))
