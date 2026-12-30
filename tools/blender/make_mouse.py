"""Two-button optical wheel mouse and a shop mouse mat. Exports mouse.glb and mousepad.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_mouse.py

The user sits at -Y. The buttons and the cable are at +Y. Origins at the bottom centre.
Mouse: 62 x 115 x 37 mm, high at the palm, flat over the buttons, with a slight waist. Objects: Mouse. Markers: Cable_Out (front tip).
Mat: 220 x 180 x 3 mm, a giveaway from Datorhallen. Objects: Mousepad.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

import bmesh  # noqa: E402

RX, RY = 0.031, 0.0575
SKIRT = 0.010
SEGS, RINGS = 40, 9


def outline(theta):
    """The footprint: an oval with a slight waist, a little narrower at the buttons."""
    ex, ey = math.cos(theta), math.sin(theta)
    y = RY * ey
    waist = 1.0 - 0.085 * math.exp(-((y - 0.004) / 0.020) ** 2)
    return RX * ex * waist * (1.0 - 0.05 * ey), y


def peak(y):
    """Shell height above the skirt along the middle: high at the palm, low at the buttons."""
    def smooth(a, b, v):
        t = min(max((v - a) / (b - a), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    return 0.0275 - 0.0105 * smooth(-0.022, 0.050, y) - 0.0045 * smooth(-0.022, -0.0575, y)


def shell_point(theta, t):
    ox, oy = outline(theta)
    x, y = ox * t, oy * t
    return x, y, SKIRT + peak(y) * (1.0 - t ** 2.4) ** 0.55


def top_z(x, y):
    """Height of the shell above the desk at (x, y)."""
    theta = math.atan2(y / RY, x / RX) if (x or y) else 0.0
    for _ in range(4):  # the waist bends the outline a little, so home in on the angle
        ox, oy = outline(theta)
        theta += math.atan2(y, x) - math.atan2(oy, ox) if (x or y) else 0.0
    ox, oy = outline(theta)
    edge = math.hypot(ox, oy)
    t = min(math.hypot(x, y) / edge, 1.0) if edge > 0 else 0.0
    return SKIRT + peak(y) * (1.0 - t ** 2.4) ** 0.55


def surface(part, mat, rows):
    """Build a surface from rows of points (each row a closed loop, or one point)."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rings = [[tmp.verts.new(p) for p in row] for row in rows]
    for a, b in zip(rings[:-1], rings[1:]):
        n = max(len(a), len(b))
        for j in range(n):
            k = (j + 1) % n
            if len(a) == 1:
                tmp.faces.new((a[0], b[j], b[k]))
            elif len(b) == 1:
                tmp.faces.new((a[j], b[0], a[k]))
            else:
                tmp.faces.new((a[j], b[j], b[k], a[k]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


m = kit.Model("Mouse")
mouse = m.root
angles = [2 * math.pi * j / SEGS for j in range(SEGS)]

# Dark lower band, light shell on top.
rim = [outline(a) for a in angles]
surface(mouse, "CasePlasticDark", [
    [(0.0, 0.0, 0.0005)],
    [(x * 0.95, y * 0.95, 0.0005) for x, y in rim],
    [(x, y, 0.003) for x, y in rim],
    [(x, y, SKIRT) for x, y in rim],
])
ts = [1.0 - (1.0 - i / RINGS) ** 1.6 for i in range(RINGS, 0, -1)]
surface(mouse, "CasePlastic", [[shell_point(a, t) for a in angles] for t in ts] + [[(0.0, 0.0, SKIRT + peak(0.0))]])


def seam(points):
    """A thin dark line laid on the shell through a list of (x, y) points."""
    for (x0, y0), (x1, y1) in zip(points[:-1], points[1:]):
        a = (x0, y0, top_z(x0, y0))
        b = (x1, y1, top_z(x1, y1))
        mid = [(p + q) / 2 for p, q in zip(a, b)]
        dx, dy, dz = (q - p for p, q in zip(a, b))
        flat = math.hypot(dx, dy)
        length = math.sqrt(flat * flat + dz * dz)
        yaw = math.degrees(math.atan2(dy, dx))
        pitch = -math.degrees(math.atan2(dz, flat))
        mouse.box((length * 1.15, 0.0006, 0.0008), (mid[0], mid[1], mid[2] + 0.0001), "CasePlasticDark",
                  rot=(0, pitch, yaw), bevel=0.0)


# Seam between the two buttons, and the seam that separates them from the palm rest.
seam([(0.0, 0.006 + i * 0.0048) for i in range(11)])
seam([(-0.0235 + i * 0.0047, 0.006 - 0.004 * math.cos(i / 10 * math.pi * 2) + 0.004) for i in range(11)])

# Wheel, standing up out of a dark slot.
WHEEL_Y = 0.030
mouse.box((0.0095, 0.024, 0.004), (0, WHEEL_Y, top_z(0, WHEEL_Y) - 0.0012), "BlackPlastic", bevel=0.001)
mouse.cyl(0.0115, 0.0068, (-0.0034, WHEEL_Y, top_z(0, WHEEL_Y) - 0.0068), "RubberBlack", rot=(0, 90, 0),
          segs=20, bevel=0.0015)

# Cable strain relief at the front.
mouse.cyl(0.0032, 0.010, (0, RY - 0.004, 0.0075), "BlackPlastic", rot=(-90, 0, 0), segs=10)
m.marker("Cable_Out", (0.0, RY + 0.006, 0.0075))
m.export(os.path.join(kit.out_dir(sys.argv), "mouse.glb"))

# The mat.
p = kit.Model("Mousepad")
pad = p.root
pad.box((0.220, 0.180, 0.002), (0, 0, 0.001), "RubberBlack", bevel=0.0008)
pad.box((0.2185, 0.1785, 0.001), (0, 0, 0.0025), "PadBlue", bevel=0.0004)
pad.text("Datorhallen", 0.027, (-0.012, -0.046, 0.00312), "StickerWhite", rot=(-90, 0, 0), bold=True)
pad.text("Sandviken   070-174 06 43", 0.0085, (-0.012, -0.068, 0.00312), "StickerWhite", rot=(-90, 0, 0))
pad.box((0.150, 0.0012, 0.0001), (-0.012, -0.0595, 0.00308), "StickerWhite", bevel=0.0)
p.export(os.path.join(kit.out_dir(sys.argv), "mousepad.glb"))
