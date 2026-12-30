"""The sawmill's tractor: a Bruke 52 from the end of the sixties with a front loader and a grab for logs.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_tractor.py

Front faces -Y, the origin is on the ground between the wheels. 3.6 m from the lamps to the drawbar, and the loader
stands out in front of that. The rear wheels are 1.50 m high. Its engine heater is what the socket on the shed is for,
and its lead hangs on the bonnet. Flat shapes, but every one of them is a part that such a tractor has.
Also writes its materials, for game/materials/shaders/worn_paint.gdshader.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

# name: (colour, metallic, roughness, wear, dust, dirt)
OWN = {
    "TracBlue": ("#48626D", 0.0, 0.46, 0.42, 0.55, 0.35),
    "TracCream": ("#B9AC8A", 0.0, 0.5, 0.46, 0.35, 0.75),
    "TracIron": ("#3B3B38", 0.15, 0.62, 0.30, 0.55, 0.45),
    "TracLoader": ("#A4602C", 0.0, 0.52, 0.50, 0.50, 0.35),
    "TracRust": ("#6A4430", 0.0, 0.85, 0.75, 0.25, 0.2),
    "TracTyre": ("#262523", 0.0, 0.92, 0.0, 0.38, 0.85),
    "TracSeat": ("#2B2A29", 0.0, 0.62, 0.0, 0.42, 0.0),
    "TracRod": ("#A9ABA8", 0.35, 0.25, 0.0, 0.1, 0.0),
    "TracLens": ("#D3D3C4", 0.0, 0.12, 0.0, 0.15, 0.0),
    "TracRed": ("#7E211A", 0.0, 0.2, 0.0, 0.2, 0.0),
    "TracAmber": ("#B4671C", 0.0, 0.2, 0.0, 0.2, 0.0),
    "TracBark": ("#6B4E37", 0.0, 0.95, 0.85, 0.3, 0.2),
    "TracEnd": ("#C7A36B", 0.0, 0.85, 0.0, 0.1, 0.1),
    "TracRing": ("#A67B45", 0.0, 0.85, 0.0, 0.1, 0.1),
    "TracFoam": ("#C6A45C", 0.0, 0.8, 0.0, 0.3, 0.0),
    "TracOrange": ("#C05F2A", 0.0, 0.5, 0.0, 0.2, 0.0),
    "TracBlack": ("#121211", 0.0, 0.85, 0.0, 0.25, 0.0),
}
RUST = {"TracBark": "#3C2C20"}      # what comes through on these is something else than rust
for name, (colour, metal, rough, *_rest) in OWN.items():
    kit.MATERIALS[name] = (colour, metal, rough, 0.0, 1.0)


def write_materials():
    folder = os.path.join(HERE, "..", "..", "game", "materials")
    for name, (colour, metal, rough, wear, dust, dirt) in OWN.items():
        rgb = "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/worn_paint.gdshader" id="1"]', "", "[resource]",
                 'resource_name = "%s"' % name, 'shader = ExtResource("1")', "shader_parameter/albedo = " + rgb, "shader_parameter/roughness = %s" % rough,
                 "shader_parameter/metallic = %s" % metal, "shader_parameter/wear = %s" % wear, "shader_parameter/dust = %s" % dust, "shader_parameter/dirt = %s" % dirt]
        if name in RUST:
            lines.append("shader_parameter/rust = Color(%.4f, %.4f, %.4f, 1)" % tuple(int(RUST[name][i:i + 2], 16) / 255.0 for i in (1, 3, 5)))
        with open(os.path.join(folder, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


kit.TEXT_STEPS = 3
m = kit.Model("SawmillTractor")
b = m.root
rng = random.Random(52)


def loft(rings, mat, caps=(True, True)):
    """Flat faces between outlines with the same number of points, each anticlockwise seen from the end of the row."""
    n = len(rings[0])
    # Which way round the points were written does not matter: the faces are turned outwards.
    middle = sum((Vector(q) for ring in rings for q in ring), Vector()) / (n * len(rings))
    a, c = rings[0], rings[1]
    seen = sum((Vector(a[(i + 1) % n]) - Vector(a[i])).cross(Vector(c[i]) - Vector(a[i])).dot((Vector(a[i]) + Vector(c[(i + 1) % n])) / 2 - middle) for i in range(n))
    if seen < 0:
        rings = [ring[::-1] for ring in rings]
    for a, c in zip(rings[:-1], rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            b.poly([a[i], a[j], c[j], c[i]], mat)
    if caps[0]:
        b.poly(rings[0][::-1], mat)
    if caps[1]:
        b.poly(rings[-1], mat)


def bar(p0, p1, wide, high, mat, bevel=0.004):
    """A square tube from one place to another. `high` is across and as near upright as it can be."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    x = d.normalized()
    side = x.cross(Vector((0, 0, 1)))
    side = Vector((1, 0, 0)) if side.length < 1e-4 else side.normalized()
    up = side.cross(x)
    old = b.xform
    b.xform = old @ Matrix((( x.x, side.x, up.x, (p0.x + p1.x) / 2), (x.y, side.y, up.y, (p0.y + p1.y) / 2), (x.z, side.z, up.z, (p0.z + p1.z) / 2), (0, 0, 0, 1)))
    b.box((d.length, wide, high), (0, 0, 0), mat, bevel=bevel)
    b.xform = old


def bolt(at, r=0.011, axis="x", s=1, mat="TracIron"):
    rot = {"x": (0, 90 * s, 0), "y": (90 * s, 0, 0), "z": (0, 0, 0)}[axis]
    b.cyl(r, 0.010, at, mat, rot=rot, segs=6)


def ram(p0, p1, r=0.032, share=0.58):
    """A hydraulic cylinder: the barrel, the bright rod, an eye at each end."""
    p0, p1 = Vector(p0), Vector(p1)
    q = p0.lerp(p1, share)
    b.tube([p0, q], r, "TracIron", segs=10, smooth=False)
    b.tube([q - (p1 - p0).normalized() * 0.02, q + (p1 - p0).normalized() * 0.025], r * 1.18, "TracIron", segs=10, smooth=False)
    b.tube([q, p1], r * 0.52, "TracRod", segs=8, smooth=False)
    for p in (p0, p1):
        b.cyl(r * 0.95, 0.085, (p.x - 0.0425, p.y, p.z), "TracIron", rot=(0, 90, 0), segs=10)


def wheel(x, y, r, wide, rim, lugs, side):
    """`side` is 1 on the right. The tread stands proud of the tyre, and one chevron points the way it rolls."""
    old = b.xform
    b.xform = Matrix.Translation((x, y, r - 0.022)) @ Matrix.Rotation(math.radians(90 * side), 4, "Y")
    h = wide / 2
    tread = r - (0.034 if lugs else 0.012)
    b.lathe([(rim, -h * 0.80), (rim + 0.025, -h * 0.98), ((rim + r) / 2, -h), (tread - 0.05, -h * 0.94), (tread, -h * 0.72), (tread + 0.004, 0), (tread, h * 0.72), (tread - 0.05, h * 0.94), ((rim + r) / 2, h), (rim + 0.025, h * 0.98), (rim, h * 0.80)],
            "TracTyre", segs=36)
    if lugs:
        n = 19
        for k in range(n):
            for s in (-1, 1):
                a0 = 2 * math.pi * (k + (0.5 if s > 0 else 0)) / n
                a1 = a0 - 0.235 * side
                corners = []
                # From the middle of the tread, slanting back and out over the shoulder.
                for z, a, lift, half in ((s * h * -0.06, a0, r, 0.024), (s * h * 0.76, a1, r - 0.004, 0.030), (s * h * 0.985, a1 - 0.03 * side, r - 0.075, 0.032)):
                    ring = []
                    for da, rr in ((-half / r, tread - 0.055), (half / r, tread - 0.055), (half * 0.74 / r, lift), (-half * 0.74 / r, lift)):
                        ring.append((rr * math.cos(a + da), rr * math.sin(a + da), z))
                    corners.append(ring)
                loft(corners if s > 0 else [q[::-1] for q in corners], "TracTyre")
    else:
        for z in (-0.055, 0.0, 0.055):
            b.lathe([(r - 0.014, z - 0.017), (r, z - 0.011), (r, z + 0.011), (r - 0.014, z + 0.017)], "TracTyre", segs=36)
    # The rim, dished inwards, and the disc with holes in it that is bolted to it.
    b.lathe([(rim + 0.012, h * 0.80), (rim + 0.022, h * 0.99), (rim - 0.004, h * 0.92), (rim - 0.018, h * 0.52), (rim - 0.055, h * 0.40), (rim * 0.62, h * 0.18), (rim * 0.40, h * 0.26), (0, h * 0.26)], "TracCream", segs=28, side="up")
    b.lathe([(rim + 0.028, -h * 0.93), (rim - 0.012, -h * 0.90), (rim - 0.03, -h * 0.2), (0, -h * 0.1)], "TracIron", segs=24, side="down")
    hub = rim * 0.30
    b.lathe([(hub, h * 0.24), (hub, h * 0.40), (hub * 0.72, h * 0.62), (0, h * 0.66)], "TracIron", segs=12, side="up")
    count = 8 if lugs else 6
    for k in range(count):
        a = 2 * math.pi * k / count + 0.2
        b.cyl(0.013, 0.020, (rim * 0.50 * math.cos(a), rim * 0.50 * math.sin(a), h * 0.21), "TracIron", segs=6)
        if lugs:
            a += math.pi / count
            b.box((0.080, 0.050, 0.03), (rim * 0.86 * math.cos(a), rim * 0.86 * math.sin(a), h * 0.42), "TracIron", rot=(0, 0, math.degrees(a)), bevel=0.004)
    a = 0.9
    b.cyl(0.005, 0.035, (rim * 0.93 * math.cos(a), rim * 0.93 * math.sin(a), h * 0.5), "TracBlack", segs=6)
    b.xform = old


REAR, FRONT = 0.98, -1.12
# ------------------------------------------------------------- what carries it
b.box((0.30, 0.66, 0.36), (0, -0.62, 0.72), "TracIron", bevel=0.02)             # engine block
b.box((0.24, 0.60, 0.13), (0, -0.62, 0.49), "TracIron", bevel=0.03)             # sump
b.box((0.22, 0.62, 0.12), (0, -0.62, 0.95), "TracIron", bevel=0.012)            # head
b.box((0.36, 0.80, 0.42), (0, 0.10, 0.70), "TracIron", bevel=0.035)             # gearbox
b.lathe([(0, 0), (0.23, 0), (0.23, 0.05), (0.19, 0.07), (0, 0.07)], "TracIron", loc=(0, -0.32, 0.72), rot=(90, 0, 0), segs=14)
b.box((0.42, 0.52, 0.46), (0, 0.98, 0.76), "TracIron", bevel=0.05)              # rear axle housing
for s in (-1, 1):
    b.lathe([(0.17, 0), (0.15, 0.10), (0.095, 0.16), (0.088, 0.40), (0, 0.40)], "TracIron", loc=(s * 0.20, REAR, 0.728), rot=(0, 90 * s, 0), segs=14)
    for k in range(6):
        a = k * math.pi / 3
        bolt((s * 0.300, REAR + 0.13 * math.cos(a), 0.728 + 0.13 * math.sin(a)), 0.012, "x", s)
b.box((0.30, 0.44, 0.10), (0, -1.16, 0.66), "TracIron", bevel=0.012)            # front frame
b.box((0.10, 0.12, 0.22), (0, FRONT, 0.55), "TracIron", bevel=0.01)
bar((-0.56, FRONT, 0.47), (0.56, FRONT, 0.47), 0.085, 0.10, "TracIron", 0.012)
for s in (-1, 1):
    b.cyl(0.036, 0.24, (s * 0.56, FRONT, 0.38), "TracIron", segs=10)
    b.cyl(0.030, 0.10, (s * 0.55, FRONT, 0.45), "TracIron", rot=(0, 90 * s, 0), segs=10)
    b.tube([(s * 0.55, FRONT + 0.02, 0.60), (s * 0.50, FRONT + 0.16, 0.60)], 0.016, "TracIron", segs=6, smooth=False)
    b.tube([(s * 0.50, FRONT + 0.16, 0.60), (s * 0.24, 0.02, 0.86)], 0.014, "TracIron", segs=6, smooth=False)
    b.box((0.10, 0.12, 0.11), (s * 0.215, 0.03, 0.855), "TracIron", bevel=0.010)     # the steering box
    wheel(s * 0.68, FRONT, 0.40, 0.20, 0.225, False, s)
    wheel(s * 0.80, REAR, 0.75, 0.37, 0.41, True, s)

# What hangs on the engine. Left is the injection pump and its pipes, right the exhaust.
b.box((0.09, 0.26, 0.13), (-0.195, -0.70, 0.80), "TracIron", bevel=0.01)
for k in range(4):
    y = -0.80 + 0.066 * k
    b.tube([(-0.195, y, 0.86), (-0.215, y - 0.01, 0.93), (-0.17, -0.84 + 0.145 * k, 0.985), (-0.11, -0.84 + 0.145 * k, 0.975)], 0.0045, "TracRod", segs=5, step=0.04)
b.cyl(0.045, 0.15, (-0.225, -0.42, 0.66), "TracLoader", segs=12, bevel=0.01)
b.cyl(0.052, 0.022, (-0.225, -0.42, 0.81), "TracIron", segs=12)
b.lathe([(0, 0), (0.030, 0), (0.034, 0.05), (0.030, 0.07), (0, 0.07)], "TracLens", loc=(-0.215, -0.93, 0.74), segs=10)
b.box((0.115, 0.050, 0.022), (-0.190, -0.925, 0.815), "TracIron", bevel=0.004)    # the arm that glass sits in
b.cyl(0.062, 0.13, (0.235, -0.90, 0.80), "TracIron", rot=(90, 0, 0), segs=14, bevel=0.012)       # generator
b.lathe([(0.055, 0), (0.055, 0.012), (0.042, 0.018), (0.055, 0.024), (0.055, 0.036), (0, 0.036)], "TracIron", loc=(0.235, -1.00, 0.80), rot=(90, 0, 0), segs=14)
b.tube([(0.235, -1.018, 0.857), (0.02, -1.018, 0.985), (-0.05, -1.018, 0.93), (0.0, -1.018, 0.62), (0.05, -1.018, 0.60), (0.29, -1.018, 0.79), (0.235, -1.018, 0.857)], 0.008, "TracBlack", segs=5, step=0.08)
b.lathe([(0, 0), (0.15, 0), (0.15, 0.01), (0, 0.01)], "TracIron", loc=(0, -1.035, 0.86), rot=(90, 0, 0), segs=6)
b.cyl(0.030, 0.12, (0, -0.93, 0.86), "TracIron", rot=(90, 0, 0), segs=10)         # and its shaft into the engine
b.box((0.075, 0.54, 0.085), (0.17, -0.62, 0.945), "TracRust", bevel=0.012)                        # manifold
# ------------------------------------------------------------- the bonnet


def hood(y, w, low, high):
    return [(w, y, low), (w, y, high - 0.10), (w * 0.93, y, high - 0.035), (w * 0.62, y, high), (-w * 0.62, y, high), (-w * 0.93, y, high - 0.035), (-w, y, high - 0.10), (-w, y, low)]


rings = [hood(0.02, 0.255, 1.04, 1.455), hood(-0.55, 0.245, 1.04, 1.425), hood(-1.06, 0.232, 1.02, 1.385), hood(-1.30, 0.224, 0.80, 1.350), hood(-1.345, 0.205, 0.80, 1.315)]
loft(rings, "TracBlue")
# Side panels in front of the radiator, and a seam where the bonnet opens.
for s in (-1, 1):
    b.box((0.012, 0.27, 0.24), (s * 0.226, -1.18, 0.91), "TracBlue", bevel=0.003)
    b.box((0.004, 0.006, 0.36), (s * 0.2345, -1.058, 1.17), "TracBlack", bevel=0.0)
    for k in range(6):
        b.box((0.007, 0.060, 0.012), (s * (0.2455 - 0.0007 * k), -0.62 - 0.072 * k, 1.17), "TracBlack", rot=(0, 0, 0), bevel=0.0)
        b.box((0.012, 0.060, 0.006), (s * (0.2475 - 0.0007 * k), -0.62 - 0.072 * k, 1.180), "TracBlue", rot=(0, s * 24, 0), bevel=0.0)
    # The stripe along the side, and the name on it.
    bar((s * 0.2570, 0.00, 1.300), (s * 0.2475, -0.54, 1.292), 0.004, 0.066, "TracCream", 0.0)
    b.text("BRUKE 52", 0.074, (s * 0.2550, -0.27, 1.295), "TracBlue", rot=(0, 0, 89.0 * s), bold=True)
    b.cyl(0.013, 0.02, (s * 0.228, -1.12, 1.10), "TracRod", rot=(0, 90 * s, 0), segs=8)
    b.box((0.008, 0.018, 0.07), (s * 0.243, -1.12, 1.085), "TracRod", bevel=0.002)
b.box((0.10, 0.014, 0.03), (0, -0.55, 1.428), "TracIron", bevel=0.002)
# The face: a cream surround, bars, and lamps that look slightly past each other.
F = -1.350
b.box((0.40, 0.012, 0.52), (0, F, 1.045), "TracCream", bevel=0.003)
b.box((0.345, 0.010, 0.395), (0, F - 0.004, 0.995), "TracBlack", bevel=0.0)
for k in range(10):
    z = 0.822 + 0.0375 * k
    if k == 3:   # a log came too near once
        b.box((0.19, 0.012, 0.013), (-0.077, F - 0.011, z), "TracCream", rot=(0, 2, 0), bevel=0.0025)
        b.box((0.16, 0.012, 0.013), (0.094, F - 0.004, z - 0.008), "TracCream", rot=(0, 7, 4), bevel=0.0025)
    else:
        b.box((0.346, 0.012, 0.013), (0, F - 0.011, z), "TracCream", rot=(0, rng.uniform(-0.6, 0.6), 0), bevel=0.0025)
b.box((0.016, 0.014, 0.395), (0, F - 0.013, 0.995), "TracCream", bevel=0.003)
b.box((0.21, 0.010, 0.062), (0, F - 0.009, 1.248), "TracBlue", bevel=0.003)
b.text("BRUKE", 0.050, (0, F - 0.0150, 1.249), "TracCream", bold=True)
for s in (-1, 1):
    b.xform = Matrix.Translation((s * 0.292, -1.275, 1.13)) @ Matrix.Rotation(math.radians(-2 * s), 4, "Z") @ Matrix.Rotation(math.radians(94), 4, "X")
    b.lathe([(0, -0.07), (0.045, -0.06), (0.078, -0.015), (0.086, 0.045), (0.090, 0.055), (0.080, 0.060)], "TracBlue", segs=16)
    b.lathe([(0.080, 0.056), (0.055, 0.068), (0, 0.073)], "TracLens", segs=16, side="up")
    b.xform = Matrix.Identity(4)
    b.box((0.05, 0.035, 0.03), (s * 0.235, -1.265, 1.11), "TracIron", bevel=0.004)
# Exhaust on the right, with a flap that has long been stuck. Air intake on the left.
b.tube([(0.17, -0.42, 0.97), (0.27, -0.42, 1.00), (0.295, -0.42, 1.08), (0.295, -0.42, 1.25)], 0.024, "TracRust", segs=10, step=0.05)
b.cyl(0.052, 0.42, (0.295, -0.42, 1.24), "TracRust", segs=14, bevel=0.022)
b.cyl(0.023, 0.46, (0.295, -0.42, 1.64), "TracRust", segs=10)
b.box((0.055, 0.060, 0.004), (0.295, -0.402, 2.118), "TracRust", rot=(38, 0, 0), bevel=0.0)
b.box((0.066, 0.02, 0.028), (0.275, -0.42, 1.36), "TracIron", bevel=0.003)
b.cyl(0.026, 0.24, (-0.13, -0.42, 1.42), "TracIron", segs=10)
b.lathe([(0.03, 0), (0.066, 0.015), (0.070, 0.07), (0.052, 0.105), (0, 0.115)], "TracIron", loc=(-0.13, -0.42, 1.66), segs=14)
b.cyl(0.030, 0.024, (0.05, -0.90, 1.392), "TracRod", segs=12, bevel=0.004)
b.cyl(0.036, 0.028, (0.02, -0.16, 1.446), "TracIron", segs=12, bevel=0.004)
# The lead of the engine heater, wound round the lamp bracket, with its plug hanging down.
coil = []
for k in range(33):
    a = k * math.pi / 5.5
    coil.append((0.262 + 0.0016 * k * (1 if k % 2 else 0.4), -1.12 + (0.085 + 0.006 * math.sin(k)) * math.sin(a), 1.02 + 0.115 * math.cos(a) - 0.0012 * k))
b.tube([(0.16, -0.95, 0.80), (0.23, -1.0, 1.0)] + coil + [(0.30, -1.08, 0.86), (0.295, -1.06, 0.74)], 0.0055, "TracOrange", segs=5, step=0.03)
b.cyl(0.019, 0.055, (0.295, -1.06, 0.69), "TracBlack", segs=10, bevel=0.004)

# ------------------------------------------------------------- where one sits
b.box((0.46, 0.10, 0.46), (0, 0.07, 1.23), "TracBlue", bevel=0.012)
b.box((0.40, 0.03, 0.17), (0, 0.125, 1.385), "TracIron", rot=(-18, 0, 0), bevel=0.006)
for x, r in ((-0.12, 0.042), (0.0, 0.055), (0.125, 0.042)):
    b.xform = Matrix.Translation((x, 0.1445, 1.392)) @ Matrix.Rotation(math.radians(-108), 4, "X")
    b.lathe([(r, -0.004), (r, 0.006), (r - 0.006, 0.008)], "TracRod", segs=16)
    b.lathe([(r - 0.005, 0.005), (0, 0.006)], "TracLens", segs=16, side="up")
    b.box((0.003, r * 0.7, 0.001), (0, r * 0.25, 0.0075), "TracRed", bevel=0.0)
    b.xform = Matrix.Identity(4)
b.tube([(0, 0.12, 1.28), (0, 0.36, 1.50)], 0.019, "TracIron", segs=8, smooth=False)
b.xform = Matrix.Translation((0, 0.37, 1.51)) @ Matrix.Rotation(math.radians(-42), 4, "X")
b.tube([(0.205 * math.cos(k * math.pi / 12), 0.205 * math.sin(k * math.pi / 12), 0) for k in range(25)], 0.0135, "TracBlack", segs=7, step=0.2)
for k in range(3):
    a = math.pi / 2 + k * 2 * math.pi / 3
    bar((0, 0, -0.01), (0.2 * math.cos(a), 0.2 * math.sin(a), 0), 0.026, 0.006, "TracRod", 0.001)
b.cyl(0.032, 0.024, (0, 0, -0.012), "TracBlack", segs=12, bevel=0.005)
b.xform = Matrix.Identity(4)
b.box((1.02, 0.60, 0.012), (0, 0.32, 0.925), "TracIron", bevel=0.002)            # floor
for y in (0.09, 0.46):                                                          # and what it rests on
    b.box((0.98, 0.05, 0.05), (0, y, 0.895), "TracIron", bevel=0.004)
b.box((0.42, 0.022, 0.31), (0, 0.045, 1.065), "TracBlue", bevel=0.004)          # the wall in front of his feet
for s in (-1, 1):
    b.box((0.090, 0.090, 0.010), (s * 0.470, 0.065, 0.935), "TracIron", bevel=0.002)
for s in (-1, 1):
    for k in range(5):
        b.box((0.28, 0.010, 0.005), (s * 0.35, 0.10 + 0.09 * k, 0.933), "TracIron", bevel=0.0)
    bar((s * 0.42, 0.06, 0.92), (s * 0.42, 0.06, 0.55), 0.034, 0.012, "TracIron")
    bar((s * 0.42, 0.22, 0.92), (s * 0.42, 0.22, 0.55), 0.034, 0.012, "TracIron")
    b.box((0.17, 0.21, 0.014), (s * 0.44, 0.14, 0.55), "TracIron", bevel=0.002)
    bar((s * 0.15, 0.10, 1.09), (s * 0.27, -0.02, 0.985), 0.018, 0.018, "TracIron")
    b.box((0.085, 0.055, 0.012), (s * 0.28, -0.02, 0.99), "TracIron", rot=(35, 0, 0), bevel=0.002)
for x, y, z, lean in ((0.07, 0.36, 1.22, 0.05), (-0.05, 0.30, 1.16, -0.05), (0.20, 0.60, 1.16, 0.06)):
    b.tube([(x, y, 0.90), (x + lean, y + 0.05, z)], 0.008, "TracIron", segs=6, smooth=False)
    b.lathe([(0, -0.020), (0.018, -0.012), (0.021, 0.003), (0.014, 0.018), (0, 0.021)], "TracBlack", loc=(x + lean, y + 0.05, z + 0.012), segs=10)
# The seat: a sheet steel shell on a spring, a cushion that has split, and foam in the split.
bar((0, 0.98, 1.00), (0, 0.70, 1.115), 0.08, 0.016, "TracIron")
b.lathe([(0.045, 0), (0.05, 0.02), (0.040, 0.04), (0.05, 0.06), (0.040, 0.08), (0.045, 0.10)], "TracIron", loc=(0, 0.72, 1.10), segs=10)
b.box((0.47, 0.42, 0.018), (0, 0.72, 1.205), "TracBlue", bevel=0.006)
b.box((0.45, 0.40, 0.075), (0, 0.72, 1.250), "TracSeat", rot=(3, 0, 0), bevel=0.028, segs=2)
b.box((0.45, 0.07, 0.30), (0, 0.935, 1.42), "TracSeat", rot=(-10, 0, 0), bevel=0.028, segs=2)
b.box((0.47, 0.014, 0.33), (0, 0.980, 1.41), "TracBlue", rot=(-10, 0, 0), bevel=0.005)
b.poly([(x, y, 1.2887 + 0.0524 * (y - 0.72)) for x, y in ((-0.16, 0.60), (-0.10, 0.585), (0.02, 0.612), (0.10, 0.60), (0.03, 0.640), (-0.07, 0.628))], "TracFoam")

# Mudguards: a flat top, bent down at the back and in front, with an inner side. Lamps on top.
for s in (-1, 1):
    path = [(0.865 * math.cos(math.radians(a)), 0.728 + 0.865 * math.sin(math.radians(a))) for a in (160, 133, 104, 74, 45, 17)]
    x0, x1 = s * 0.565, s * 0.985
    for (ya, za), (yb, zb) in zip(path[:-1], path[1:]):
        ya, yb = REAR + ya, REAR + yb
        ny, nz = zb - za, yb - ya
        l = math.hypot(ny, nz)
        ny, nz = ny / l * 0.004, nz / l * 0.004
        quad = [(min(x0, x1), ya, za), (max(x0, x1), ya, za), (max(x0, x1), yb, zb), (min(x0, x1), yb, zb)]
        b.poly([(x, y - ny, z + nz) for x, y, z in quad], "TracBlue")
        b.poly([(x, y + ny, z - nz) for x, y, z in quad][::-1], "TracBlue")
        # A rolled edge outside, a sheet inside.
        b.tube([(x1, ya, za - 0.004), (x1, yb, zb - 0.004)], 0.010, "TracBlue", segs=6, smooth=False)
        inner = [(x0, ya, za), (x0, yb, zb), (x0, yb, max(0.98, zb - 0.55)), (x0, ya, max(0.98, za - 0.55))]
        b.poly([(x + 0.003, y, z) for x, y, z in inner][::-1], "TracBlue")
        b.poly([(x - 0.003, y, z) for x, y, z in inner], "TracBlue")
    b.box((0.05, 0.05, 0.05), (s * 0.90, REAR - 0.17, 1.596), "TracIron", bevel=0.006)
    b.cyl(0.032, 0.026, (s * 0.90, REAR - 0.196, 1.608), "TracAmber", rot=(90, 0, 0), segs=12, bevel=0.006)
    b.cyl(0.036, 0.022, (s * 0.86, REAR + 0.660, 1.27), "TracRed", rot=(-60, 0, 0), segs=12, bevel=0.006)
    # Both the frame and the mudguard stand on a plate that is clamped round the axle.
    b.box((0.095, 0.30, 0.022), (s * 0.505, REAR + 0.045, 0.828), "TracIron", bevel=0.004)
    for y in (REAR - 0.075, REAR + 0.105):
        b.tube([(s * 0.505, y, 0.850), (s * 0.505, y, 0.728 - (0.0 if y < REAR else 0.0)), (s * 0.505, REAR + (y - REAR) * 0.55, 0.628), (s * 0.505, REAR + 0.015, 0.612)], 0.009, "TracIron", segs=6, smooth=False)
        b.cyl(0.015, 0.012, (s * 0.505, y, 0.839), "TracIron", segs=6)
    bar((s * 0.505, 1.135, 1.02), (s * 0.568, 1.10, 1.06), 0.10, 0.022, "TracIron")
    bar((s * 0.505, REAR - 0.06, 0.835), (s * 0.565, REAR - 0.10, 1.05), 0.05, 0.016, "TracIron")
# The frame that saves him if it goes over, and a roof somebody has put on it against the rain.
for s in (-1, 1):
    bar((s * 0.505, 1.128, 0.825), (s * 0.505, 1.16, 2.33), 0.060, 0.060, "TracIron", 0.008)
    bar((s * 0.505, 1.16, 2.33), (s * 0.475, 0.10, 2.36), 0.040, 0.040, "TracIron", 0.006)
    bar((s * 0.475, 0.10, 2.36), (s * 0.470, 0.045, 0.93), 0.040, 0.040, "TracIron", 0.006)
    bar((s * 0.505, 1.155, 1.98), (s * 0.502, 0.85, 2.32), 0.026, 0.026, "TracIron", 0.004)
bar((-0.505, 1.16, 2.33), (0.505, 1.16, 2.33), 0.060, 0.060, "TracIron", 0.008)
bar((-0.475, 0.10, 2.36), (0.475, 0.10, 2.36), 0.040, 0.040, "TracIron", 0.006)
bar((-0.505, 1.145, 1.62), (0.505, 1.145, 1.62), 0.040, 0.040, "TracIron", 0.006)
for y, z in ((0.10, 2.391), (1.15, 2.368)):     # battens under the roof
    b.box((1.24, 0.045, 0.026), (0, y, z), "TracBark", bevel=0.003)
n = 24
for up in (True, False):
    for i in range(n):
        xa, xb = -0.64 + 1.28 * i / n, -0.64 + 1.28 * (i + 1) / n
        za, zb = 0.018 * (i % 2), 0.018 * ((i + 1) % 2)
        t = 0.0 if up else -0.0025
        q = [(xa, -0.10, 2.402 + za + t), (xb, -0.10, 2.402 + zb + t), (xb, 1.36, 2.372 + zb + t), (xa, 1.36, 2.372 + za + t)]
        b.poly(q if up else q[::-1], "TracRust" if i < 14 else "TracCream")
b.box((0.022, 0.022, 0.110), (0.36, 0.070, 2.335), "TracIron", bevel=0.002)
b.cyl(0.055, 0.05, (0.36, 0.06, 2.27), "TracIron", rot=(80, 0, 0), segs=14, bevel=0.01)
b.cyl(0.048, 0.006, (0.36, 0.0105, 2.278), "TracLens", rot=(80, 0, 0), segs=14)
# His ear protectors, on a nail in the frame.
b.cyl(0.004, 0.06, (0.525, 1.15, 1.790), "TracIron", rot=(0, 90, 0), segs=6)
b.tube([(0.545, 1.10, 1.66), (0.555, 1.07, 1.76), (0.56, 1.15, 1.80), (0.555, 1.23, 1.76), (0.545, 1.21, 1.66)], 0.007, "TracBlack", segs=6, step=0.03)
for y in (1.09, 1.215):
    b.lathe([(0, 0), (0.036, 0), (0.040, 0.014), (0.030, 0.034), (0, 0.036)], "TracOrange", loc=(0.55, y + (0.0 if y > 1.15 else 0.0), 1.635), rot=(-90 if y > 1.15 else 90, 0, 0), segs=12, scale=(1, 1.3, 1))
# Behind. On top of the axle housing sits the lift, with a shaft through it and an arm on each end. The arms carry the
# lower links by a rod each. The links swing on pins in lugs under the housing, and chains keep them off the wheels.
b.box((0.34, 0.42, 0.13), (0, 0.99, 1.035), "TracIron", bevel=0.02)
for x in (-0.13, 0.13):
    for y in (0.83, 0.99, 1.15):
        bolt((x, y, 1.098), 0.011, "z")
for s in (-1, 1):                                                                # the axle itself, out to the wheel
    b.cyl(0.062, 0.26, (s * 0.685 - 0.13, REAR, 0.728), "TracIron", rot=(0, 90, 0), segs=14)
    b.cyl(0.115, 0.030, (s * 0.768 - 0.015, REAR, 0.728), "TracIron", rot=(0, 90, 0), segs=16, bevel=0.005)
b.cyl(0.027, 0.58, (-0.29, 1.12, 1.045), "TracIron", rot=(0, 90, 0), segs=12)


def chain(p0, p1, sag):
    """Every other link stands on its edge."""
    p0, p1 = Vector(p0), Vector(p1)
    count = max(4, int((p1 - p0).length / 0.030))
    spots = [p0.lerp(p1, k / count) - Vector((0, 0, sag * 4 * (k / count) * (1 - k / count))) for k in range(count + 1)]
    for k, (q0, q1) in enumerate(zip(spots[:-1], spots[1:])):
        d = (q1 - q0).normalized()
        side = d.cross(Vector((0, 0, 1))).normalized()
        side = side if k % 2 else side.cross(d)
        mid, long = (q0 + q1) / 2, (q1 - q0).length / 2 + 0.005
        b.tube([mid - d * long, mid - d * long * 0.5 + side * 0.010, mid + d * long * 0.5 + side * 0.010, mid + d * long,
                mid + d * long * 0.5 - side * 0.010, mid - d * long * 0.5 - side * 0.010, mid - d * long], 0.0038, "TracRust", segs=5, step=0.03)


for s in (-1, 1):
    # The lift arm, and the fork at the end of it.
    b.cyl(0.046, 0.045, (s * 0.262 - 0.0225, 1.12, 1.045), "TracIron", rot=(0, 90, 0), segs=14, bevel=0.006)
    bar((s * 0.262, 1.12, 1.045), (s * 0.290, 1.43, 1.085), 0.028, 0.055, "TracIron", 0.006)
    b.cyl(0.012, 0.075, (s * 0.290 - 0.0375, 1.42, 1.084), "TracRod", rot=(0, 90, 0), segs=8)
    # The lug with its pin, and the link with an eye at each end.
    b.box((0.050, 0.13, 0.17), (s * 0.185, 1.06, 0.505), "TracIron", bevel=0.010)
    b.cyl(0.015, 0.155, (s * 0.235 - 0.0775, 1.06, 0.475), "TracRod", rot=(0, 90, 0), segs=10)
    pin, eye = Vector((s * 0.255, 1.06, 0.475)), Vector((s * 0.370, 1.74, 0.455))
    for q in (pin, eye):
        b.cyl(0.036, 0.042, (q.x - 0.021, q.y, q.z), "TracIron", rot=(0, 90, 0), segs=14, bevel=0.006)
    b.cyl(0.021, 0.050, (eye.x - 0.025, eye.y, eye.z), "TracRod", rot=(0, 90, 0), segs=12)
    b.cyl(0.013, 0.054, (eye.x - 0.027, eye.y, eye.z), "TracBlack", rot=(0, 90, 0), segs=10)
    bar(pin.lerp(eye, 0.04), pin.lerp(eye, 0.96), 0.022, 0.058, "TracIron", 0.004)
    # The rod between them. The right one has a crank, so that the plough can be set level.
    on = pin.lerp(eye, 0.62)
    top = Vector((s * 0.290, 1.42, 1.084))
    side = Vector((s * 0.026, 0, 0))
    b.cyl(0.011, 0.075, (on.x - 0.0375, on.y, on.z), "TracRod", rot=(0, 90, 0), segs=8)
    for t in (-1, 1):
        bar(on + side * t, on.lerp(top, 0.20) + side * t * 0.6, 0.008, 0.032, "TracIron", 0.002)
    b.tube([on.lerp(top, 0.18), top], 0.0125, "TracIron", segs=8, smooth=False)
    b.tube([on.lerp(top, 0.42), on.lerp(top, 0.74)], 0.021, "TracIron", segs=10, smooth=False)
    b.cyl(0.024, 0.034, (top.x - 0.017, top.y, top.z), "TracIron", rot=(0, 90, 0), segs=10)
    if s > 0:
        q = on.lerp(top, 0.74)
        b.tube([q, q + Vector((0.01, 0.085, 0.012)), q + Vector((0.01, 0.092, 0.062))], 0.007, "TracIron", segs=6, smooth=False)
    # From the frame of the drawbar out to the link.
    chain((s * 0.172, 1.16, 0.415), pin.lerp(eye, 0.52) - Vector((s * 0.012, 0, 0.022)), 0.035)
# The drawbar lies in a frame that is bolted up under the housing, on a pin at the front, and can be moved sideways.
for s in (-1, 1):
    b.box((0.022, 0.09, 0.19), (s * 0.150, 1.165, 0.470), "TracIron", bevel=0.004)
    bolt((s * 0.162, 1.165, 0.535), 0.012, "x", s)
b.box((0.345, 0.075, 0.018), (0, 1.165, 0.374), "TracIron", bevel=0.003)
b.box((0.300, 0.030, 0.014), (0, 1.165, 0.424), "TracIron", bevel=0.003)
for k in range(5):
    b.cyl(0.0085, 0.002, (-0.108 + 0.054 * k, 1.165, 0.3635), "TracBlack", segs=8)
b.box((0.13, 0.12, 0.17), (0, 0.80, 0.475), "TracIron", bevel=0.008)
b.cyl(0.016, 0.085, (0, 0.80, 0.360), "TracIron", segs=6)
bar((0, 0.74, 0.399), (0, 1.80, 0.399), 0.085, 0.030, "TracIron", 0.005)
b.box((0.080, 0.17, 0.016), (0, 1.690, 0.468), "TracIron", bevel=0.004)          # the upper jaw
b.box((0.080, 0.035, 0.052), (0, 1.622, 0.440), "TracIron", bevel=0.003)
bolt((0, 1.622, 0.476), 0.012, "z")
b.cyl(0.013, 0.17, (0, 1.735, 0.355), "TracRod", segs=8)
b.cyl(0.020, 0.010, (0, 1.735, 0.476), "TracRod", segs=8)
b.tube([(0, 1.735, 0.520), (0.03, 1.735, 0.548), (0, 1.735, 0.578), (-0.03, 1.735, 0.548), (0, 1.735, 0.520)], 0.005, "TracRod", segs=5, step=0.02)
# The top link, folded up and tied to the frame with baler twine.
for x in (-0.034, 0.034):
    b.box((0.014, 0.085, 0.11), (x, 1.270, 0.925), "TracIron", bevel=0.004)
b.cyl(0.011, 0.110, (-0.055, 1.285, 0.925), "TracRod", rot=(0, 90, 0), segs=8)
low, high = Vector((0, 1.285, 0.925)), Vector((0, 1.262, 1.475))
b.tube([low, low.lerp(high, 0.34)], 0.0125, "TracRod", segs=8, smooth=False)
b.tube([low.lerp(high, 0.26), low.lerp(high, 0.76)], 0.022, "TracIron", segs=10, smooth=False)
b.tube([low.lerp(high, 0.70), high], 0.0125, "TracRod", segs=8, smooth=False)
bar(low.lerp(high, 0.51) - Vector((0.075, 0, 0)), low.lerp(high, 0.51) + Vector((0.075, 0, 0)), 0.012, 0.012, "TracIron", 0.002)
for q in (low, high):
    b.cyl(0.027, 0.040, (q.x - 0.020, q.y, q.z), "TracIron", rot=(0, 90, 0), segs=12)
b.tube([(0.004, 1.262, 1.448), (0.012, 1.215, 1.545), (0.006, 1.172, 1.642), (0.0, 1.125, 1.645), (-0.004, 1.121, 1.600), (-0.008, 1.172, 1.596), (-0.014, 1.222, 1.525), (-0.004, 1.262, 1.448)], 0.0035, "TracOrange", segs=5, step=0.04)
b.lathe([(0, 0), (0.060, 0), (0.060, 0.012), (0.042, 0.020), (0, 0.020)], "TracIron", loc=(0, 1.235, 0.70), rot=(-90, 0, 0), segs=12)
b.cyl(0.026, 0.09, (0, 1.24, 0.70), "TracRod", rot=(-90, 0, 0), segs=8)
b.box((0.15, 0.10, 0.012), (0, 1.29, 0.78), "TracIron", bevel=0.002)
b.box((0.24, 0.17, 0.19), (-0.42, 0.52, 0.84), "TracIron", bevel=0.008)          # battery box, under the floor's edge
b.box((0.30, 0.004, 0.09), (0.30, 1.167, 1.62), "TracCream", bevel=0.0)

# ------------------------------------------------------------- the loader
P = [(0.10, 1.40), (-1.20, 1.50), (-1.80, 1.22), (-2.12, 0.52)]                    # along one arm: y, z
for s in (-1, 1):
    x = s * 0.40
    bar((x, 0.02, 0.62), (x, 0.06, 1.46), 0.07, 0.11, "TracLoader", 0.008)       # the post
    bar((s * 0.17, -0.10, 0.70), (x, -0.02, 0.70), 0.09, 0.09, "TracLoader", 0.006)
    bar((x, -0.02, 0.68), (s * 0.168, -1.22, 0.66), 0.05, 0.07, "TracLoader", 0.006)
    for (ya, za), (yb, zb) in zip(P[:-1], P[1:]):
        d = Vector((0, yb - ya, zb - za)).normalized() * 0.03
        bar((x, ya - d.y, za - d.z), (x, yb + d.y, zb + d.z), 0.062, 0.105, "TracLoader", 0.008)
    for y, z in P[1:3]:
        b.box((0.074, 0.26, 0.09), (x, y, z - 0.03), "TracLoader", rot=(12 if y > -1.5 else 38, 0, 0), bevel=0.006)
    b.cyl(0.030, 0.13, (x - 0.065, 0.07, 1.41), "TracRod", rot=(0, 90, 0), segs=10)
    b.box((0.050, 0.10, 0.080), (x, -0.015, 0.80), "TracLoader", bevel=0.006)    # what the rams are pinned to
    b.box((0.034, 0.085, 0.13), (x, -1.12, 1.415), "TracLoader", bevel=0.006)
    b.box((0.034, 0.085, 0.13), (x, -1.36, 1.500), "TracLoader", bevel=0.006)
    ram((x, -0.04, 0.80), (x, -1.12, 1.38), 0.036, 0.62)
    ram((x, -1.36, 1.55), (x, -2.02, 0.98), 0.028, 0.56)
    bar((x, -2.00, 0.99), (x, -2.15, 0.96), 0.05, 0.05, "TracLoader", 0.004)
    # Hoses, held with cable ties where the clamps have gone.
    for k in (0, 1):
        q = x - s * (0.040 + 0.0 * k)
        b.tube([(s * 0.30, 0.08, 1.05 + 0.03 * k), (q, 0.02, 1.36 + 0.02 * k), (q, -0.30, 1.445 + 0.022 * k), (q, -1.15, 1.51 + 0.022 * k), (q, -1.42, 1.47 + 0.03 * k), (x, -1.44, 1.52)], 0.0085, "TracBlack", segs=5, step=0.09)
    for y in (-0.42, -0.86):
        b.box((0.070, 0.008, 0.115), (x, y, 1.40 - 0.077 * (y - 0.1)), "TracCream" if y < -0.5 else "TracBlack", bevel=0.0)
bar((-0.40, -1.92, 0.955), (0.40, -1.92, 0.955), 0.075, 0.075, "TracLoader", 0.008)
# The grab: a frame, three tines under, two claws over, and what he had in it when he went for coffee.
for z in (0.12, 0.60, 0.98):
    bar((-0.56, -2.17, z), (0.56, -2.17, z), 0.06, 0.07, "TracLoader", 0.006)
for x in (-0.56, -0.36, 0.0, 0.36, 0.56):
    bar((x, -2.17, 0.09), (x, -2.17, 1.01), 0.05, 0.05, "TracLoader", 0.005)
for x in (-0.46, 0.02, 0.46):
    outline = [(-2.14, 0.150), (-2.14, 0.045), (-2.60, 0.030), (-3.02, 0.045), (-3.10, 0.085), (-3.00, 0.082), (-2.60, 0.085), (-2.30, 0.110)]
    loft([[(x - 0.022, y, z) for y, z in outline], [(x + 0.022, y, z) for y, z in outline]], "TracIron")
for x in (-0.24, 0.24):
    outline = [(-2.16, 1.04), (-2.18, 0.93), (-2.52, 0.93), (-2.80, 0.76), (-2.93, 0.40), (-3.00, 0.42), (-2.90, 0.82), (-2.60, 1.04)]
    loft([[(x - 0.017, y, z) for y, z in outline], [(x + 0.017, y, z) for y, z in outline]], "TracLoader")
    bolt((x + 0.017, -2.21, 0.985), 0.018, "x", 1)
bar((-0.24, -2.70, 0.90), (0.24, -2.70, 0.90), 0.05, 0.05, "TracLoader", 0.005)
ram((0, -2.17, 0.62), (0, -2.66, 0.87), 0.028, 0.55)


def held(y, z, r, x0, x1, tilt):
    b.xform = Matrix.Translation((x0, y, z)) @ Matrix.Rotation(math.radians(tilt), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "Y")
    long = x1 - x0
    b.lathe([(r, 0), (r * 0.985, long * 0.3), (r * 0.95, long * 0.7), (r * 0.90, long)], "TracBark", segs=12)
    b.lathe([(r, 0), (r * 0.90, 0.0)], "TracBark", segs=12, side="down")
    b.lathe([(r * 0.90, 0), (r * 0.55, 0), (0, 0)], "TracEnd", segs=12, side="down")
    b.lathe([(r * 0.90, long), (r * 0.80, long), (0, long)], "TracEnd", segs=12, side="up")
    for q in (0.24, 0.48, 0.70):
        b.lathe([(r * q, -0.0012), (r * (q + 0.05), -0.0012)], "TracRing", segs=12, side="down")
        b.lathe([(r * q * 0.9, long + 0.0012), (r * (q + 0.05) * 0.9, long + 0.0012)], "TracRing", segs=12, side="up")
    b.xform = Matrix.Identity(4)


held(-2.385, 0.235, 0.135, -1.35, 1.42, 0.6)
held(-2.675, 0.215, 0.130, -1.18, 1.55, -0.8)
held(-2.538, 0.452, 0.140, -1.45, 1.22, 0.4)

write_materials()
m.export(os.path.join(kit.out_dir(sys.argv), "sawmill_tractor.glb"))
