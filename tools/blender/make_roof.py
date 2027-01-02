"""The roof of Gittan's house on Storgatan, the town round it, and what holds the radio dishes. A Saturday in January 2009.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_roof.py        (ONLY=roof_town,roof_things: only those. FAST=1: without the light)

roof_town.glb           Everything from the pavement to the wood: see roof_town.py. Town, SnowTown, TownTrees, TownWood,
                        TownWindows (every lit pane knows when it is lit), TownSmoke, SnowSkaters (they move in their shader),
                        TownShade (only for the shadow it throws on our roof).
roof_house.glb          Our own roof: Tin (black sheet metal with standing seams, the gutters, the snow guard), SnowOwn, SnowDeck, SnowLumps.
roof_things.glb         Bridge, Rail, Line (the wire the rope hangs on), Chimney, Hatch, HatchGlow, Ladder, Aerial, Leavings, and the snow on them.
roof_holder.glb         What goes on the chimney: Band1 with its arm and the pipe, Band2 with its arm. Markers in build_roof.gd.
roof_sight.glb          The notch on the upper edge of a dish, in the dish's own frame, the two bolts BoltSide and BoltUp, and the Saddle they press on.
roof_holder_garage.glb  An arm for a wall: the plate at z 0, the pipe 0.24 out. Origin in the axis of the pipe, level with the dish.
roof_hook.glb           The hook that slides on the line. Origin where the line goes through it.

Metres. The deck of the bridge is y 0, x runs along the ridge, +z is over the street (south-west), the ground is at y -9.64.
Names that begin with Snow are what a later month does not have. The colours and the light are in the corners: roof_town.py.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Euler, Matrix, Vector  # noqa: E402

import kit  # noqa: E402
from outside_kit import C, Mesh, add, cross, lerp, mix, noise, save, shade, step, sub, unit  # noqa: E402
from roof_town import Baker, Lit, build_town  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [w for w in os.environ.get("ONLY", "").split(",") if w]
FAST = bool(os.environ.get("FAST"))

C.update({name: kit.srgb(value) for name, value in {
    "tin_black": "#1E2022", "tin_worn": "#5A5C5B", "tin_rust": "#5E3522", "galv": "#8D9294", "galv_old": "#6F7473", "iron": "#2A2B2C", "rust": "#6B3D26",
    "pine_new": "#B8935C", "pine_grey": "#77706299"[:7], "mortar": "#9B968A", "soot": "#2A2523", "lime": "#B9B2A4", "beer": "#3A1D0B", "label": "#B4A98C", "label_red": "#8A4A3A",
    "alu": "#9EA3A5", "tar": "#121213", "bucket": "#3C4A40", "feather": "#191A1D", "hood": "#4A4D52", "rubber2": "#18191A", "steel": "#A4A8A8", "line_steel": "#8A8E8E",
}.items()})
MATTE, TIN, GALV, WOOD, BRICK, MORTAR, RUBBER, GLOW, GLASS = range(9)

RIDGE = -0.14
FALL = 0.70
X0, X1, EAVE = -9.30, 10.30, 4.62
WING_X, WING_HALF, WING_END = 6.5, 3.80, 11.20
CHIM = (-6.05, -5.35, 0.02, 0.87)
DECK = (-7.40, 4.70, -0.66, -0.06)
HATCH = (2.55, -1.14)
LADDER = 3.55
MAST = (-6.32, -0.12)
BANDS = (0.60, 0.94)
PATCH = (3.92, 3.22)
SLIDE = (-5.35, -2.75, -2.35)      # x from, x to, and how far up the snow has gone


def main_y(z):
    return RIDGE - FALL * abs(z)


def wing_y(x):
    return -0.66 - FALL * abs(x - WING_X)


def tin_y(x, z):
    if z > 0 and abs(x - WING_X) <= WING_HALF + 0.05 and z <= WING_END:
        return max(main_y(z) if z <= EAVE + 0.02 else -99, wing_y(x))
    return main_y(z)


def soft_y(x, z):
    """The same, but the snow lies as a soft hollow in the valley."""
    if z > 0.3 and abs(x - WING_X) <= WING_HALF + 0.05:
        a, b = (main_y(z) if z <= EAVE + 0.4 else -99), wing_y(x)
        k = 0.45
        h = max(k - abs(a - b), 0.0) / k
        return max(a, b) + h * h * k * 0.25
    return main_y(z)


# ---------------------------------------------------------------- shapes with a kind


class Near(Lit):
    """Things one stands beside. The first number of UV is what it is made of (whole) and how rough (the rest)."""

    def __init__(self, name, seed):
        super().__init__(name, seed)
        self.kind, self.rough = MATTE, 0.8
        self.turn = Matrix.Identity(4)

    def of(self, kind, rough):
        self.kind, self.rough = kind, rough
        return self

    def face(self, points, colour, hold=0.0, grass=None, smooth=False):
        pts = [tuple(self.turn @ Vector(p)) for p in points]
        super().face(pts, colour, hold, self.kind + min(0.95, self.rough), smooth)

    def grid(self, rows, colour, smooth=True):
        code = self.kind + min(0.95, self.rough)
        rows = [[tuple(self.turn @ Vector(p)) for p in row] for row in rows]

        def info(j, i):
            c = colour(j, i)
            return c[0], (c[1] if c[1] else code), c[2]
        super().grid(rows, info, smooth)

    def block(self, centre, size, colour, rot=(0, 0, 0), bevel=0.004, hold=0.0, vary=0.0):
        """A box whose edges catch the light."""
        spin = Matrix.Translation(Vector(centre)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
        h = [s / 2 for s in size]
        b = min(bevel, min(h) * 0.7)

        def p(sx, sy, sz, ax):
            q = [sx * h[0], sy * h[1], sz * h[2]]
            for i in range(3):
                if i != ax:
                    q[i] -= math.copysign(b, q[i])
            return tuple(spin @ Vector(q))
        tone = shade(colour, 1.0 + (self.r(-vary, vary) if vary else 0.0))
        for ax in range(3):
            o1, o2 = (ax + 1) % 3, (ax + 2) % 3
            for s in (1, -1):
                quad = []
                for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    sg = [0, 0, 0]
                    sg[ax], sg[o1], sg[o2] = s, a, c
                    quad.append(p(*sg, ax))
                self.face(quad if s > 0 else quad[::-1], tone, hold if ax == 1 and s > 0 else 0.0)
        if b <= 0:
            return
        edge = shade(tone, 1.12)
        for ax in range(3):
            o1, o2 = (ax + 1) % 3, (ax + 2) % 3
            for s1, s2 in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
                def sg(a):
                    q = [0, 0, 0]
                    q[ax], q[o1], q[o2] = a, s1, s2
                    return q
                quad = [p(*sg(-1), o1), p(*sg(1), o1), p(*sg(1), o2), p(*sg(-1), o2)]
                self.face(quad if s1 * s2 < 0 else quad[::-1], edge, hold * 0.6)
        for sx in (1, -1):
            for sy in (1, -1):
                for sz in (1, -1):
                    tri = [p(sx, sy, sz, 0), p(sx, sy, sz, 1), p(sx, sy, sz, 2)]
                    self.face(tri if sx * sy * sz > 0 else tri[::-1], edge)

    def pipe(self, points, radius, colour, sides=8, hold=0.0, caps=True, bend=0.0):
        """A tube through points. With `bend` the corners are rounded."""
        pts = [Vector(p) for p in points]
        if bend and len(pts) > 2:
            out = [pts[0]]
            for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:]):
                da, dc = (a - b), (c - b)
                r = min(bend, da.length * 0.45, dc.length * 0.45)
                p0, p2 = b + da.normalized() * r, b + dc.normalized() * r
                out += [p0.lerp(b, t).lerp(b.lerp(p2, t), t) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
            pts = out + [pts[-1]]
        rows = []
        tangent = (pts[1] - pts[0]).normalized()
        side = tangent.orthogonal().normalized()
        for i, q in enumerate(pts):
            now = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = (side - now * side.dot(now)).normalized()
            up = now.cross(side)
            rows.append([tuple(q + radius * (math.cos(2 * math.pi * k / sides) * side + math.sin(2 * math.pi * k / sides) * up)) for k in range(sides + 1)])
        self.grid(rows[::-1], lambda j, i: (colour, 0.0, hold))
        if caps:
            self.face([p for p in rows[0][:-1]][::-1], colour)
            self.face([p for p in rows[-1][:-1]], colour)

    def turn_round(self, profile, at, axis, colour, sides=10, hold=0.0):
        """A lathe shape: (radius, along) from `at` along `axis`. `colour` may be a list, one for each ring."""
        d = Vector(axis).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        rows = [[tuple(Vector(at) + d * t + r * (math.cos(2 * math.pi * k / sides) * u + math.sin(2 * math.pi * k / sides) * v)) for k in range(sides + 1)] for r, t in profile]
        many = isinstance(colour, list)
        self.grid(rows[::-1], lambda j, i: ((colour[len(rows) - 1 - j] if many else colour), 0.0, hold))

    def hexbolt(self, at, axis, wide=0.013, high=0.008, colour=None, washer=True):
        colour = colour or C["steel"]
        d = Vector(axis).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        if washer:
            self.turn_round([(0.0, 0.0), (wide * 0.95, 0.0), (wide * 0.95, 0.0018), (0.0, 0.0018)], at, axis, shade(colour, 0.85), 12)
        ring = [Vector(at) + d * 0.0018 + wide * 0.58 * (math.cos(math.pi / 3 * k) * u + math.sin(math.pi / 3 * k) * v) for k in range(6)]
        for k in range(6):
            a, b = ring[k], ring[(k + 1) % 6]
            self.face([tuple(a), tuple(b), tuple(b + d * high), tuple(a + d * high)], colour)
        self.face([tuple(q + d * high) for q in ring], shade(colour, 1.1))


# ---------------------------------------------------------------- the tin


def cut_hole(m, first, more):
    """What would lie across the hatch goes."""
    def inside(f):
        x, z = (sum(m.verts[v][k] for v in f) / len(f) for k in (0, 2))
        return abs(x - HATCH[0]) < 0.31 + more and abs(z - HATCH[1]) < 0.287 + more
    keep = [i for i in range(first, len(m.faces)) if not inside(m.faces[i])]
    for name in ("faces", "paint", "smooth"):
        old = getattr(m, name)
        setattr(m, name, old[:first] + [old[i] for i in keep])


def tin():
    m = Near("Tin", 1).of(TIN, 0.42)
    black = C["tin_black"]

    def slope(rows_at, across, down, seams, y_of):
        """Sheets 0.60 wide. Every one has a dent of its own: tin is never flat."""
        rows = []
        for t in down:
            rows.append([rows_at(u, t) for u in across])

        def paint(j, i):
            u, t = across[i], down[j]
            rust = step(0.62, 0.82, noise(u * 1.9, t * 0.8, 15)) * 0.55 + 0.5 * step(0.78, 0.95, noise(u * 7.0, t * 0.9, 16))
            worn = step(0.55, 0.9, noise(u * 0.8, t * 2.4, 17)) * 0.35
            return mix(mix(black, C["tin_worn"], worn), C["tin_rust"], min(0.7, rust)), 0.0, 0.0
        last = len(rows) - 1
        m.grid(rows[::-1], lambda j, i: paint(last - j, i))

    def dent(u, t):
        k = (u - X0) / 0.60
        in_sheet = abs((k % 1.0) - 0.5) * 2
        return 0.006 * (noise(math.floor(k) * 3.7, t * 1.6, 18) - 0.5) * (1 - in_sheet ** 2) * 2
    xs = sorted([X0 + 0.15 * k for k in range(int(round((X1 - X0) / 0.15)) + 1) if min(abs(X0 + 0.15 * k - HATCH[0] - e) for e in (-0.31, 0.31)) > 0.03] + [HATCH[0] - 0.31, HATCH[0] + 0.31])
    ts = [0.0, 0.10] + [0.45 + 0.46 * k for k in range(10)]
    ts[-1] = EAVE
    for side in (1, -1):
        order = xs if side > 0 else xs[::-1]
        down = ts if side > 0 else sorted([t for t in ts if abs(t - 0.91) > 0.1 and abs(t - 1.37) > 0.1] + [-HATCH[1] - 0.287, -HATCH[1] + 0.287])
        first = len(m.faces)
        slope(lambda u, t, side=side: (u, main_y(t) + dent(u, t * side), side * t), order, down, None, None)
        if side < 0:
            cut_hole(m, first, 0.0)
    zs = [0.60 + 0.15 * k for k in range(int((WING_END - 0.60) / 0.15) + 1)] + [WING_END]
    for side in (1, -1):
        order = zs if side < 0 else zs[::-1]
        slope(lambda u, t, side=side: (WING_X + side * t, wing_y(WING_X + t) + dent(u, t + 3), u), order, [0.0, 0.1] + [0.42 + 0.42 * k for k in range(8)] + [WING_HALF], None, None)

    def rib(a, b, high=0.032, thick=0.007):
        """A standing seam: the edges of two sheets, folded over each other."""
        d = unit(sub(b, a))
        n = Vector(unit((0, 1, 0)))
        s = Vector(d).cross(n).normalized() * thick
        up = s.normalized().cross(Vector(d)) * high
        a, b = Vector(a), Vector(b)
        tone = shade(black, m.r(1.0, 1.7))
        cut = mix(tone, C["tin_worn"], 0.35)
        q = [a - s, a - s + up, a + s + up, a + s]
        r = [b - s, b - s + up, b + s + up, b + s]
        for i, col in ((0, tone), (1, cut), (2, tone)):
            m.face([tuple(q[i]), tuple(q[i + 1]), tuple(r[i + 1]), tuple(r[i])], col)
        m.face([tuple(p) for p in r[::-1]], cut)
    n = int(round((X1 - X0) / 0.60))
    for k in range(n + 1):
        x = X0 + (X1 - X0) * k / n
        for side in (1, -1):
            far = EAVE
            if side > 0 and abs(x - WING_X) < WING_HALF:
                far = min(EAVE, 0.743 + abs(x - WING_X))
            if side < 0 and abs(x - HATCH[0]) < 0.36:
                rib((x, main_y(0.04), -0.04), (x, main_y(0.80), -0.80))
                rib((x, main_y(1.48), -1.48), (x, main_y(far), -far))
                continue
            rib((x, main_y(0.04), side * 0.04), (x, main_y(far), side * far))
        # The sheets are not as long as the roof: a flat fold across, never on the same height as the neighbour's.
        if k < n:
            for side in (1, -1):
                z = 1.55 + (0.42 if k % 2 else 0.0) + 0.05 * m.r(-1, 1)
                for t in (z, z + 1.75):
                    if t < EAVE - 0.2 and not (side > 0 and abs(x + 0.3 - WING_X) < WING_HALF and t > 0.70 + abs(x + 0.3 - WING_X)):
                        m.face([(x + 0.01, main_y(t) + 0.008, side * t), (x + 0.59, main_y(t) + 0.008, side * t), (x + 0.59, main_y(t + 0.03) + 0.007, side * (t + 0.03)), (x + 0.01, main_y(t + 0.03) + 0.007, side * (t + 0.03))][::1 if side < 0 else -1],
                               shade(black, 1.5))
    z = 0.9
    while z < WING_END:
        for side in (1, -1):
            from_t = 0.04
            to_t = WING_HALF if z > EAVE else max(0.05, min(WING_HALF, z - 0.743))
            rib((WING_X + side * from_t, wing_y(WING_X + from_t), z), (WING_X + side * to_t, wing_y(WING_X + to_t), z))
        z += 0.60
    # Caps on the ridges, in pieces that overlap.
    x = X0
    while x < X1:
        long = min(1.9, X1 - x)
        m.pipe([(x, RIDGE + 0.012, 0), (x + long + 0.02, RIDGE + 0.012, 0)], 0.045, shade(black, m.r(1.1, 1.6)), 8)
        x += long
    m.pipe([(WING_X, wing_y(WING_X) + 0.012, 0.75), (WING_X, wing_y(WING_X) + 0.012, WING_END)], 0.045, shade(black, 1.3), 8)
    # Gutters, half round, on hooks. The one on the yard's side is where somebody's bottle lies.
    def gutter(a, b, out):
        a, b, o = Vector(a), Vector(b), Vector(out)
        rows = []
        for r, col in ((0.068, 1.0), (0.062, 0.7)):
            row_set = [[tuple(q + o * (r * math.cos(t)) + Vector((0, -r * math.sin(t), 0))) for q in (a, b)] for t in [math.pi * k / 7 for k in range(8)]]
            m.of(GALV, 0.5).grid(row_set if r > 0.065 else row_set[::-1], lambda j, i, col=col: (shade(C["galv_old"], col * (0.85 + 0.2 * noise(j, i, 5))), 0.0, 0.0))
            rows.append(row_set)
        for j in (0, 7):
            m.face([rows[0][j][0], rows[0][j][1], rows[1][j][1], rows[1][j][0]], C["galv"])
        long = (b - a).length
        for k in range(int(long / 0.9) + 1):
            q = a.lerp(b, min(1.0, k * 0.9 / long))
            m.pipe([tuple(q + o * 0.075 + Vector((0, 0.005, 0))), tuple(q - o * 0.085 + Vector((0, 0.03, 0)))], 0.006, C["galv"], 4)
    gy = main_y(EAVE) - 0.055
    gutter((X0 - 0.05, gy + 0.02, -EAVE - 0.045), (X1 + 0.05, gy - 0.02, -EAVE - 0.045), (0, 0, -1))
    gutter((X0 - 0.05, gy, EAVE + 0.045), (WING_X - WING_HALF, gy, EAVE + 0.045), (0, 0, 1))
    wy = wing_y(WING_X + WING_HALF) - 0.055
    gutter((WING_X - WING_HALF - 0.045, wy, EAVE), (WING_X - WING_HALF - 0.045, wy - 0.02, WING_END), (-1, 0, 0))
    # The snow guard over the pavement: two pipes that keep it all from coming down on somebody's head.
    m.of(GALV, 0.45)
    zg = 3.95
    for k, off in enumerate((0.10, 0.22)):
        m.pipe([(X0 + 0.3, main_y(zg) + off, zg + off * 0.5), (WING_X - WING_HALF - 0.55, main_y(zg) + off, zg + off * 0.5)], 0.014, C["galv"], 6)
    x = X0 + 0.6
    while x < WING_X - WING_HALF - 0.5:
        m.block((x, main_y(zg) + 0.12, zg + 0.05), (0.006, 0.30, 0.05), C["galv"], rot=(-25, 0, 0), bevel=0.0)
        x += 1.2
    # A vent, with its hat, that has not been straight for years.
    m.of(TIN, 0.5)
    vx, vz = 0.35, -2.55
    m.turn_round([(0.075, 0.0), (0.075, 0.42)], (vx, main_y(vz) - 0.05, vz), (0.05, 1, -0.06), shade(C["tin_worn"], 0.7), 12)
    m.turn_round([(0.0, 0.60), (0.13, 0.50), (0.135, 0.485), (0.0, 0.485)][::-1], (vx, main_y(vz) - 0.05, vz), (0.05, 1, -0.06), shade(C["tin_worn"], 0.8), 12)
    # Where Jocke has been: a new piece over the old seam in the valley, tarred round the edges, and a brick on it until it has set.
    px, pz = PATCH
    m.of(RUBBER, 0.35)
    a, b = Vector((1, FALL, 0)).normalized(), Vector((0, -FALL, 1)).normalized()
    for (u0, u1), (v0, v1), lift, col in (((-0.42, 0.16), (-0.30, 0.34), 0.052, C["tar"]), ((-0.36, 0.11), (-0.24, 0.28), 0.056, shade(C["tin_worn"], 0.55))):
        m.face([(px + u, main_y(pz + v) + lift, pz + v) for u, v in ((u0, v1), (u1 - 0.05, v1), (u1, v0), (u0 + 0.03, v0))], col)
    m.of(BRICK, 0.85).block((px - 0.14, main_y(pz + 0.02) + 0.10, pz + 0.02), (0.25, 0.062, 0.12), kit.srgb("#7E4A38"), rot=(35, 14, 0), bevel=0.004)
    # What can be seen of the walls from up here: only the wing's, and the top of our own gable.
    m.of(MATTE, 0.9)
    wall = kit.srgb("#A8936A")
    foot = -9.64
    for (xa, za), (xb, zb), top in (((-9.0, 4.20), (3.0, 4.20), -3.16), ((3.0, 4.20), (3.0, 10.90), -3.16), ((3.0, 10.90), (10.0, 10.90), -3.16), ((10.0, 10.9), (10.0, -4.2), -3.16), ((10.0, -4.2), (-9.0, -4.2), -3.16), ((-9.0, -4.2), (-9.0, 4.2), -3.16)):
        nu, nv = max(2, int(math.hypot(xb - xa, zb - za) / 1.1)), 6
        m.grid([[(lerp(xa, xb, i / nu), lerp(foot, top, j / nv), lerp(za, zb, i / nu)) for i in range(nu + 1)] for j in range(nv + 1)],
               lambda j, i: (shade(wall, (0.72 + 0.28 * step(0, 2, j)) * (0.9 + 0.2 * noise(i * 0.8 + xa, j * 0.5, 31))), 0.0, 0.0), smooth=False)
    # Gittan's windows on this side of the shop, and the stairs' own.
    for z, y in ((6.4, -7.4), (8.9, -7.4), (6.4, -4.7), (8.9, -4.7)):
        m.of(MATTE, 0.7)
        for (z0, z1, y0, y1, out) in ((-0.62, 0.62, 0.66, 0.78, 0.05), (-0.62, -0.50, -0.70, 0.66, 0.04), (0.50, 0.62, -0.70, 0.66, 0.04), (-0.66, 0.66, -0.80, -0.70, 0.08), (-0.03, 0.03, -0.70, 0.66, 0.045)):
            m.face([(3.0 - out, y + y0, z + z0), (3.0 - out, y + y0, z + z1), (3.0 - out, y + y1, z + z1), (3.0 - out, y + y1, z + z0)], C["r_trim"])
        m.of(GLASS, 0.08).face([(2.985, y - 0.70, z - 0.50), (2.985, y - 0.70, z + 0.50), (2.985, y + 0.66, z + 0.50), (2.985, y + 0.66, z - 0.50)], C["r_glass"])
    m.of(MATTE, 0.9)
    for x in (-9.0, 10.0):
        m.face([(x, -3.16, -4.2), (x, -3.16, 4.2), (x, RIDGE - 0.06, 0)], wall)
    m.face([(3.0, -3.16, 10.9), (10.0, -3.16, 10.9), (WING_X, wing_y(WING_X) - 0.06, 10.9)], wall)
    return m


# ---------------------------------------------------------------- the snow on it


def boots():
    """Where each of Jocke's feet came down. He has size 46."""
    rng = random.Random(46)
    out = []

    def walk(points, stride=0.46, wide=0.13):
        side = 1
        for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
            long = math.hypot(bx - ax, bz - az)
            ux, uz = (bx - ax) / long, (bz - az) / long
            t = rng.uniform(0.0, 0.1)
            while t < long:
                off = side * wide + rng.uniform(-0.03, 0.03)
                out.append((ax + ux * t - uz * off, az + uz * t + ux * off, ux, uz))
                side = -side
                t += stride * rng.uniform(0.8, 1.15)
    walk([(-4.95, 0.10), (-5.02, 0.62)], 0.24, 0.09)                # to look at the chimney
    walk([(LADDER - 0.42, 0.25), (LADDER - 0.40, 2.7)], 0.38, 0.05)   # beside the ladder and not on it
    walk([(LADDER + 0.38, 1.6), (PATCH[0] - 0.15, 2.65)], 0.30, 0.08)
    walk([(-6.9, 0.18), (-7.6, 0.24)], 0.36, 0.09)                  # out to where he saw the garage
    out += [(-7.72, 0.17, -1.0, 0.1), (-7.70, 0.40, -1.0, 0.25)]
    return out


BOOTS = boots()


def boot_at(x, z, prints=None):
    deep = 0.0
    for px, pz, ux, uz in prints or BOOTS:
        dx, dz = x - px, z - pz
        if abs(dx) > 0.3 or abs(dz) > 0.3:
            continue
        along, across = (dx * ux + dz * uz) / 0.165, (dx * uz - dz * ux) / (0.062 if dx * ux + dz * uz > 0 else 0.050)
        deep = max(deep, 1.0 - step(0.8, 1.3, math.hypot(along, across)))
    return deep


def snow_deep(x, z):
    """How thick it lies, in metres straight up. Below nought there is none."""
    y = 0.21 + 0.07 * (noise(x * 0.45, z * 0.45, 91) - 0.5) + 0.035 * (noise(x * 1.7, z * 1.7, 92) - 0.5) + 0.012 * (noise(x * 5.5, z * 5.5, 93) - 0.5)
    k = (x - X0) / 0.60
    if z < EAVE and not (z > 0.6 and abs(x - WING_X) < z - 0.743 + 0.1):
        y += 0.014 * math.exp(-(((k + 0.5) % 1.0 - 0.5) * 0.6 / 0.07) ** 2)     # the seams show through
    # The wind takes it off the ridge and puts it down in the lee.
    y -= 0.10 * math.exp(-(z / 0.22) ** 2)
    if -0.3 < z < 3 and abs(x - WING_X) < 0.5 and z > 0.9:
        y -= 0.06 * math.exp(-((x - WING_X) / 0.2) ** 2)
    if z >= 3 and abs(x - WING_X) < 0.6:
        y -= 0.07 * math.exp(-((x - WING_X) / 0.2) ** 2)
    # The chimney: a hollow on the windward side, a tail on the other.
    cx, cz = (CHIM[0] + CHIM[1]) / 2, (CHIM[2] + CHIM[3]) / 2
    dx, dz = max(abs(x - cx) - 0.35, 0), max(abs(z - cz) - 0.425, 0)
    d = math.hypot(dx, dz)
    if d < 0.6 and z > -0.02:
        y -= 0.20 * math.exp(-(d / 0.09) ** 2) - 0.05 * math.exp(-((d - 0.28) / 0.12) ** 2)
    # What he shovelled off the bridge lies below it, in lumps.
    if DECK[0] - 0.2 < x < DECK[1] + 0.3 and z < 0.02:
        on = step(DECK[0] - 0.25, DECK[0] + 0.1, x) * (1 - step(DECK[1], DECK[1] + 0.3, x))
        y = lerp(y, 0.12 + 0.05 * noise(x * 2.0, z * 3.0, 94), on * step(-0.95, -0.55, z) * (1 - step(-0.06, -0.01, z)))
        bank = math.exp(-((z + 1.18 + 0.18 * (noise(x * 0.8, 2, 95) - 0.5)) / 0.26) ** 2)
        y += on * bank * (0.04 + 0.24 * noise(x * 2.6, z * 2.6, 96) * noise(x * 0.7 + 3, 1.0, 97))
        y += on * step(-2.6, -1.4, z) * (1 - step(-1.4, -1.2, z)) * 0.05 * (noise(x * 4.0, z * 1.2, 98) - 0.5)
    # One piece has let go and taken the gutter's snow with it.
    a, b, up = SLIDE
    edge = min(x - a, b - x) + 0.16 * (noise(x * 1.3, z * 2.1, 99) - 0.5)
    top = up + 0.34 * (noise(x * 1.9, 4.0, 90) - 0.5) - z
    inside = min(edge, top)
    if z < 0:
        y = lerp(y + 0.03 * step(-0.4, 0.0, inside), -0.06, step(0.0, 0.055, inside))
    # Round the hatch, and where the lid has been laid down.
    hx, hz = max(abs(x - HATCH[0]) - 0.42, 0), max(abs(z - HATCH[1]) - 0.40, 0)
    y = lerp(-0.05, y, step(0.02, 0.24, math.hypot(hx, hz)))
    lx, lz = max(abs(x - 3.48) - 0.40, 0), max(abs(z - HATCH[1]) - 0.34, 0)
    y = lerp(0.01, y, step(0.0, 0.20, math.hypot(lx, lz)))
    # The ladder, and the patch in the valley.
    if z > 0:
        rail = 1 - step(0.26, 0.44, abs(x - LADDER) + 0.05 * (noise(z * 3, 1, 89) - 0.5))
        y = lerp(y, 0.035 + 0.03 * noise(x * 5, z * 5, 88), rail * (1 - step(3.0, 3.35, z)))
        e = math.hypot((x - PATCH[0] + 0.08) / 0.74, (z - PATCH[1]) / 0.62) + 0.14 * (noise(x * 2.4, z * 2.4, 87) - 0.5)
        y = lerp(-0.08, y, step(0.86, 1.0, e))
        y += 0.10 * math.exp(-((e - 1.16) / 0.12) ** 2) * noise(x * 3, z * 3, 86)
    deep = boot_at(x, z)
    if deep > 0:
        y = lerp(y, max(0.03, y - 0.15), deep)
    return y


def lines(lo, hi, wide, fine=()):
    """Numbers from lo to hi `wide` apart, closer in each (from, to, apart) of `fine`, and close at both ends, where the edge is round."""
    out, x = [], lo
    marks = sorted({lo, lo + 0.03, lo + 0.08, lo + 0.16, hi - 0.16, hi - 0.08, hi - 0.03, hi})
    while x < hi - 0.02:
        gap = wide
        for a, b, g in fine:
            if a - wide < x < b:
                gap = min(gap, g)
        out.append(x)
        x += gap
    out = [v for v in out if all(abs(v - k) > 0.035 for k in marks)] + marks
    return sorted(out)


def snow_sheet(name, seed):
    m = Near(name, seed).of(MATTE, 0.95)
    snow = C["snow"]

    def patch(xs, zs, edge, y_of, flip=False):
        """edge(x, z): how far in from where the roof ends."""
        rows = []
        for z in zs:
            row = []
            for x in xs:
                e = edge(x, z)
                deep = snow_deep(x, z)
                rounded = math.sqrt(max(0.0, 1 - (1 - min(1.0, max(0.0, e) / 0.16)) ** 2))
                row.append((x, y_of(x, z) + (deep * rounded if deep > 0 else deep) - 0.015, z))
            rows.append(row)
        if not flip:
            rows = rows[::-1]
        first = len(m.faces)
        m.grid(rows, lambda j, i: (snow, 0.0, 1.0))
        cut_hole(m, first, 0.02)
    near_x = [(-7.9, -6.6, 0.075), (-6.5, -4.5, 0.055), (SLIDE[1] - 0.25, SLIDE[1] + 0.2, 0.06), (1.7, 4.7, 0.06)]
    xs = lines(X0 - 0.06, X1 + 0.06, 0.17, near_x)
    out = EAVE + 0.06
    patch(xs, lines(-out, 0.0, 0.17, [(-2.75, -2.0, 0.07), (-1.75, 0.0, 0.075)])[:-3] + [0.0], lambda x, z: min(z + out, x - X0 + 0.06, X1 + 0.06 - x), lambda x, z: main_y(z))
    west = WING_X - WING_HALF - 0.06

    def edge(x, z):
        if x <= west:
            return min(out - z, x - X0 + 0.06)
        return min(X1 + 0.06 - x, WING_END + 0.06 - z, x - west if z > out else 9.0)
    zs = [0.0] + lines(0.0, out, 0.17, [(0.0, 1.3, 0.075), (2.2, 4.1, 0.075)])[3:]
    patch(xs, zs, edge, soft_y)
    patch(lines(west, X1 + 0.06, 0.19), lines(out - 0.16, WING_END + 0.06, 0.22)[3:], edge, soft_y)
    # In the gutter, except where it was torn along.
    for a, b in ((X0, SLIDE[0] + 0.1), (SLIDE[1] - 0.15, X1)):
        n = int((b - a) / 0.3)
        gy = main_y(EAVE) - 0.055
        rows = [[(lerp(a, b, i / n), gy + 0.02 + h + 0.03 * noise(i * 0.8, j, 7), -EAVE - 0.045 - w) for i in range(n + 1)] for j, (w, h) in enumerate(((-0.06, 0.02), (0.0, 0.06), (0.05, 0.035), (0.068, -0.01)))]
        m.grid(rows[::-1], lambda j, i: (snow, 0.0, 1.0))
    # A tongue that did not come all the way.
    n = 9
    gy = main_y(EAVE)
    rows = []
    for j, (w, h) in enumerate(((0.75, 0.0), (0.60, 0.10), (0.35, 0.16), (0.12, 0.15), (-0.02, 0.11), (-0.10, 0.02), (-0.10, -0.05))):
        rows.append([(SLIDE[1] - 0.95 + 0.9 * i / n, main_y(EAVE - w) + (h * (0.7 + 0.6 * noise(i * 0.7, j, 3)) * math.sin(math.pi * (0.06 + 0.88 * i / n))), -(EAVE - w)) for i in range(n + 1)])
    m.grid(rows[::-1][::-1], lambda j, i: (snow, 0.0, 1.0))
    return m


def lump(m, at, size, rng):
    """A clod: eight corners pushed about, cut once more."""
    axes = [(1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1)]
    top, low = (0, 1, 0), (0, -0.6, 0)
    far = {}

    def corner(d):
        key = tuple(round(c, 2) for c in d)
        if key not in far:
            far[key] = size * rng.uniform(0.72, 1.2)
        u = unit(d)
        return (at[0] + u[0] * far[key], at[1] + u[1] * far[key] * 0.75, at[2] + u[2] * far[key])
    for i in range(4):
        a, b = axes[i], axes[(i + 1) % 4]
        for tip, turn in ((top, 1), (low, -1)):
            ab, at_, bt = add(a, b), add(a, tip), add(b, tip)
            for tri in ((a, ab, at_), (ab, b, bt), (at_, ab, bt), (at_, bt, tip)):
                pts = [corner(d) for d in tri]
                m.face(pts[::-1] if turn > 0 else pts, C["snow"], 1.0)


def snow_lumps():
    m = Near("SnowLumps", 5).of(MATTE, 0.95)
    rng = random.Random(17)
    for _ in range(74):
        x = rng.uniform(DECK[0] + 0.2, 4.4)
        z = -rng.triangular(0.95, 4.2, 1.35)
        if abs(x - HATCH[0]) < 0.55 and z > -1.75 or 3.0 < x < 4.0 and z > -1.6 or (SLIDE[0] < x < SLIDE[1] and z < SLIDE[2]) or snow_deep(x, z) < 0.05:
            continue
        lump(m, (x, main_y(z) + snow_deep(x, z) + 0.005, z), rng.uniform(0.022, 0.075) * (1.3 if z > -1.8 else 0.8), rng)
    for _ in range(12):
        x, z = rng.uniform(-4.9, -3.0), -rng.uniform(4.05, 4.5)
        lump(m, (x, main_y(z) + 0.02, z), rng.uniform(0.02, 0.05), rng)
    for _ in range(16):
        x, z = PATCH[0] + rng.uniform(-0.8, 0.5), PATCH[1] + rng.uniform(-0.55, 0.75)
        lump(m, (x, tin_y(x, z) + max(0.0, snow_deep(x, z)) + 0.01, z), rng.uniform(0.018, 0.05), rng)
    return m


def snow_deck():
    """What the shovel left between the bars, and the soles that have pressed it down."""
    m = Near("SnowDeck", 6).of(MATTE, 0.9)
    rng = random.Random(3)
    prints = []
    for x0, x1, way in ((2.3, -6.6, -1), (-6.4, 2.2, 1)):
        x, side = x0, 1
        while (x - x1) * way < 0:
            prints.append((x, -0.36 + side * 0.11 + rng.uniform(-0.04, 0.04) + 0.05 * way, way, rng.uniform(-0.15, 0.15)))
            side = -side
            x += way * rng.uniform(0.48, 0.62)
    xs = lines(DECK[0], DECK[1], 0.085)
    zs = [DECK[2] + 0.005 + 0.059 * k for k in range(11)]

    def high(x, z):
        side = max(math.exp(-((z - DECK[2]) / 0.09) ** 2), math.exp(-((z - DECK[3]) / 0.07) ** 2))
        y = -0.028 + 0.030 * (noise(x * 1.1, z * 2.0, 71) - 0.42) + 0.014 * (noise(x * 6, z * 6, 72) - 0.5) + 0.030 * side * noise(x * 1.4, z, 73)
        y += 0.045 * (step(4.1, 4.65, x) + 1 - step(DECK[0] + 0.05, DECK[0] + 0.9, x)) * noise(x * 3, z * 3, 74)      # nobody has gone right to the ends
        return y + 0.010 * boot_at(x, z, prints)       # trodden snow stays when the rest is swept
    m.grid([[(x, min(high(x, z), 0.055), z) for x in xs] for z in zs][::-1], lambda j, i: (mix(C["snow"], C["r_road"], 0.25), 0.0, 1.0))
    return m


# ---------------------------------------------------------------- what stands on it


def bridge():
    m = Near("Bridge", 11).of(GALV, 0.42)
    x0, x1, z0, z1 = DECK
    pieces = 6
    long = (x1 - x0) / pieces
    for k in range(pieces):
        a, b = x0 + long * k + 0.006, x0 + long * (k + 1) - 0.006
        old = k in (1, 2, 5)
        tone = C["galv_old"] if old else C["galv"]
        tilt = m.r(-0.003, 0.003)
        for i in range(18):
            z = z0 + 0.010 + (z1 - z0 - 0.020) * i / 17
            t = shade(tone, m.r(0.88, 1.1))
            w, h = (0.0022, 0.028) if i not in (0, 17) else (0.0035, 0.034)
            top = tilt * (1 if i % 2 else 0.6)
            m.face([(a, top, z + w), (b, top, z + w), (b, top, z - w), (a, top, z - w)], shade(t, 1.15), 0.3)
            for s in (1, -1):
                q = [(a, top - h, z + s * w), (b, top - h, z + s * w), (b, top, z + s * w), (a, top, z + s * w)]
                m.face(q if s > 0 else q[::-1], shade(t, 0.75))
        n = int(long / 0.10)
        for i in range(n + 1):
            x = lerp(a + 0.003, b - 0.003, i / n)
            m.face([(x - 0.003, -0.002 + tilt, z1 - 0.01), (x + 0.003, -0.002 + tilt, z1 - 0.01), (x + 0.003, -0.002 + tilt, z0 + 0.01), (x - 0.003, -0.002 + tilt, z0 + 0.01)][::-1][::-1], shade(tone, 0.95), 0.3)
        # Two irons under each piece, down to a foot that is folded over a seam.
        for x in (a + 0.28, b - 0.28):
            m.block((x, -0.052, (z0 + z1) / 2), (0.040, 0.030, z1 - z0 + 0.06), shade(tone, 0.8), bevel=0.003)
            m.block((x, (main_y(z0) - 0.05) / 2 - 0.01, z0 + 0.02), (0.034, -main_y(z0) - 0.03, 0.006), shade(tone, 0.8), bevel=0.0)
            m.block((x, main_y(z0) + 0.030, z0 + 0.02), (0.09, 0.05, 0.11), shade(tone, 0.7), rot=(-35, 0, 0), bevel=0.004)
    return m


RAIL_Z = DECK[2] - 0.045
POSTS = [-7.36, -5.86, -4.36, -2.86, -1.36, 0.14, 2.02, 3.10, 4.66]


def rail():
    m, snow = Near("Rail", 12).of(GALV, 0.40), Near("SnowRail", 13).of(MATTE, 0.95)
    rng = random.Random(4)
    for k, x in enumerate(POSTS):
        lean = {3: 0.030, 6: -0.012}.get(k, rng.uniform(-0.006, 0.006))
        m.pipe([(x, -0.42, RAIL_Z), (x, 0.0, RAIL_Z), (x + lean, 1.0, RAIL_Z - abs(lean) * 0.6)], 0.0168, C["galv_old"] if k in (1, 2, 5) else C["galv"], 9)
        m.block((x, -0.035, RAIL_Z + 0.020), (0.07, 0.05, 0.012), C["galv_old"], bevel=0.003)
        for y in (0.5, 1.0):
            m.of(GALV, 0.55).block((x + lean * y, y, RAIL_Z - abs(lean) * 0.6 * y), (0.052, 0.046, 0.046), shade(C["galv_old"], 0.9), bevel=0.006)
            m.of(GALV, 0.40)
    for a, b in ((0, 6), (7, 8)):
        for y, r in ((1.0, 0.0168), (0.5, 0.0135)):
            for i in range(a, b):
                la, lb = ({3: 0.030, 6: -0.012}.get(q, 0.0) * y for q in (i, i + 1))
                sag = 0.012 if i == 2 else 0.0
                p, q = (POSTS[i] + la, y, RAIL_Z - abs(la) * 0.6), (POSTS[i + 1] + lb, y, RAIL_Z - abs(lb) * 0.6)
                m.pipe([p, (lerp(p[0], q[0], 0.5), y - sag, RAIL_Z - sag), q], r, shade(C["galv"], rng.uniform(0.85, 1.05)), 9, caps=False)
                # Snow lies on the pipe where nobody has had a hand.
                if y == 1.0 and i in (1, 2, 4, 7):
                    at = p[0] + rng.uniform(0.05, 0.25)
                    while at < q[0] - 0.12:
                        end = min(q[0] - 0.04, at + rng.uniform(0.08, 0.55))
                        n = max(5, int((end - at) / 0.035))
                        rows = []
                        for w, h in ((-0.0165, 0.002), (-0.018, 0.016), (-0.010, 0.030), (0.002, 0.035), (0.013, 0.024), (0.0165, 0.002)):
                            rows.append([(lerp(at, end, t / n) + 0.01 * noise(t * 3.1, w * 90, 42), y + 0.004 + h * (0.25 + 1.25 * noise(t * 0.55 + at * 9, w * 20, 41)) * math.sqrt(max(0.0, 1 - (2 * t / n - 1) ** 4)), RAIL_Z + w * (0.8 + 0.35 * noise(t * 0.8, at, 43))) for t in range(n + 1)])
                        snow.grid(rows[::-1], lambda j, i: (C["snow"], 0.0, 1.0))
                        at = end + rng.choice((0.02, 0.05, 0.16, 0.34))
    # Round the west end, so that the bridge stops where the pipe does.
    x = DECK[0] + 0.02
    for y, r in ((1.0, 0.0168), (0.5, 0.0135)):
        m.pipe([(POSTS[0], y, RAIL_Z), (x, y, RAIL_Z + 0.06), (x, y, -0.05)], r, C["galv"], 9, bend=0.08)
    m.pipe([(x, 0.0, -0.05), (x, 1.02, -0.05)], 0.0168, C["galv"], 9)
    # A chain across the other end, with a hook.
    a, b = Vector((4.66, 0.97, RAIL_Z)), Vector((4.66, 0.97, -0.05))
    m.pipe([(4.66, -0.05, -0.05), (4.66, 1.0, -0.05)], 0.0168, C["galv_old"], 9)
    for i in range(22):
        t = (i + 0.5) / 22
        c = a.lerp(b, t) + Vector((0, -0.16 * 4 * t * (1 - t), 0))
        m.block(tuple(c), (0.006 if i % 2 else 0.018, 0.018 if i % 2 else 0.006, 0.030), C["galv_old"], rot=(math.degrees(math.atan(0.16 * 4 * (1 - 2 * t) / 0.64)), 0, 0), bevel=0.0)
    return m, snow


LINE_Y, LINE_Z = 0.16, -0.032


def line():
    """The wire along the ridge that whoever works up here is hooked to."""
    m = Near("Line", 14).of(GALV, 0.35)
    ends = (DECK[0] + 0.12, 4.52)
    posts = [ends[0], -5.18, -2.9, -0.55, 1.75, 3.2, ends[1]]
    for x in posts:
        m.block((x, -0.02, LINE_Z), (0.05, 0.05, 0.05), C["galv_old"], bevel=0.005)
        m.pipe([(x, 0.0, LINE_Z), (x, LINE_Y - 0.014, LINE_Z)], 0.0070, C["galv"], 7)
        m.pipe([tuple(Vector((x, LINE_Y, LINE_Z)) + 0.016 * Vector((0, math.cos(t), math.sin(t)))) for t in [2 * math.pi * k / 10 for k in range(11)]], 0.0048, C["galv"], 5, caps=False)
    m.pipe([(ends[0], LINE_Y, LINE_Z), (ends[1], LINE_Y, LINE_Z)], 0.0040, C["line_steel"], 6)
    # A turnbuckle at one end.
    m.pipe([(ends[1] - 0.30, LINE_Y, LINE_Z), (ends[1] - 0.12, LINE_Y, LINE_Z)], 0.0095, C["steel"], 6)
    return m


def chimney():
    m = Near("Chimney", 15).of(BRICK, 0.9)
    snow = Near("SnowChimney", 16).of(MATTE, 0.95)
    rng = random.Random(1912)
    x0, x1, z0, z1 = CHIM
    course, joint = 0.0745, 0.012
    red = [kit.srgb(h) for h in ("#7E4433", "#8A4C38", "#743C2E", "#91553F", "#6A372B", "#82483A", "#9A6248")]
    top = 1.02

    def wall(a, b, out, y0, y1, first):
        """One side: a -> b, bricks standing out of the mortar, each by its own."""
        a, b, o = Vector(a), Vector(b), Vector(out)
        long = (b - a).length
        d = (b - a) / long
        m.of(MORTAR, 0.95).face([tuple(a + Vector((0, y0, 0))), tuple(b + Vector((0, y0, 0))), tuple(b + Vector((0, y1, 0))), tuple(a + Vector((0, y1, 0)))], shade(C["mortar"], 0.72))
        n = int(round((y1 - y0) / course))
        for j in range(n):
            y = y0 + course * j
            u = 0.0
            wide = 0.250 if (j + first) % 2 else 0.120
            while u < long - 0.02:
                w = min(wide, long - u)
                if long - u - w < 0.06:
                    w = long - u
                wide = 0.250
                gone = rng.random() < 0.045
                proud = -0.010 if gone else rng.uniform(0.004, 0.010)
                tone = mix(rng.choice(red), C["soot"], min(0.75, 0.10 + 0.55 * step(0.35, 1.0, y + rng.uniform(-0.2, 0.2))))
                if rng.random() < 0.12:
                    tone = mix(tone, C["lime"], rng.uniform(0.2, 0.5))
                if gone:
                    tone = mix(kit.srgb("#A8644A"), C["lime"], 0.15)
                u0, u1 = u + (joint / 2 if u > 0 else 0.0), u + w - (joint / 2 if u + w < long - 0.001 else 0.0)
                v0, v1 = y + joint / 2, y + course - joint / 2
                e = 0.004

                def q(uu, vv, out_by):
                    return tuple(a + d * uu + Vector((0, vv, 0)) + o * out_by)
                j0, j1 = rng.uniform(-0.002, 0.002), rng.uniform(-0.002, 0.002)
                front = [q(u0 + e, v0 + e + j0, proud), q(u1 - e, v0 + e + j1, proud), q(u1 - e, v1 - e + j1, proud), q(u0 + e, v1 - e + j0, proud)]
                back = [q(u0, v0, -0.001), q(u1, v0, -0.001), q(u1, v1, -0.001), q(u0, v1, -0.001)]
                m.of(BRICK, 0.88).face(front, [shade(tone, rng.uniform(0.9, 1.1)) for _ in range(4)], 0.10)
                for i in range(4):
                    k = (i + 1) % 4
                    m.face([back[i], back[k], front[k], front[i]], shade(tone, 0.85), 0.5 if i == 2 else 0.0)
                u += w
    def sides(grow, y0, y1, first):
        a0, a1, b0, b1 = x0 - grow, x1 + grow, z0 - grow, z1 + grow
        wall((a1, 0, b0), (a0, 0, b0), (0, 0, -1), y0, y1, first)
        wall((a0, 0, b0), (a0, 0, b1), (-1, 0, 0), y0, y1, first + 1)
        wall((a0, 0, b1), (a1, 0, b1), (0, 0, 1), y0, y1, first)
        wall((a1, 0, b1), (a1, 0, b0), (1, 0, 0), y0, y1, first + 1)
    sides(0.0, top - course * 25, top, 0)      # down past the tin
    sides(0.028, top, top + course, 1)
    sides(0.052, top + course, top + 2 * course, 0)
    g = 0.052
    for (ya, ga), (yb, gb) in (((top, 0.0), (top, 0.028)), ((top + course, 0.028), (top + course, g))):
        for p, q, r, s in (((x0, z0), (x1, z0), (-1, -1), (1, -1)), ((x1, z0), (x1, z1), (1, -1), (1, 1)), ((x1, z1), (x0, z1), (1, 1), (-1, 1)), ((x0, z1), (x0, z0), (-1, 1), (-1, -1))):
            m.of(BRICK, 0.9).face([(p[0] + r[0] * ga, ya, p[1] + r[1] * ga), (q[0] + s[0] * ga, ya, q[1] + s[1] * ga), (q[0] + s[0] * gb, yb, q[1] + s[1] * gb), (p[0] + r[0] * gb, yb, p[1] + r[1] * gb)], shade(red[2], 0.6))
    # The mortar on top. It has split from the flue out to one corner, and that corner has gone.
    base = top + 2 * course
    gx0, gx1, gz0, gz1 = x0 - g - 0.012, x1 + g + 0.012, z0 - g - 0.012, z1 + g + 0.012
    nx, nz = 46, 55
    flue = ((x0 + x1) / 2, (z0 + z1) / 2, 0.16, 0.235)
    crack = [(flue[0] + 0.13, flue[1] - 0.20), (flue[0] + 0.19, flue[1] - 0.28), (flue[0] + 0.24, flue[1] - 0.31), (flue[0] + 0.30, flue[1] - 0.42), (flue[0] + 0.42, flue[1] - 0.50)]
    crack2 = [(flue[0] - 0.16, flue[1] + 0.05), (flue[0] - 0.24, flue[1] + 0.10), (flue[0] - 0.32, flue[1] + 0.08), (flue[0] - 0.44, flue[1] + 0.13)]

    def near_line(x, z, pts):
        best = 9.0
        for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
            dx, dz = bx - ax, bz - az
            t = max(0, min(1, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
            best = min(best, math.hypot(x - ax - dx * t, z - az - dz * t))
        return best

    def crown(x, z):
        """(height over the bricks, colour)"""
        e = min(x - gx0, gx1 - x, z - gz0, gz1 - z)
        hole = max(abs(x - flue[0]) - flue[2], abs(z - flue[1]) - flue[3])
        y = 0.030 + 0.050 * min(1.0, e / 0.20) + 0.010 * (noise(x * 14, z * 14, 61) - 0.5)
        tone = shade(C["mortar"], 0.75 + 0.35 * noise(x * 9, z * 9, 62))
        corner = (gx1 - x) + (z - gz0) + 0.09 * (noise(x * 17, z * 17, 63) - 0.5) + 0.05 * (noise(x * 47, z * 47, 65) - 0.5)
        if corner < 0.20:
            # A brick and a half lie bare, with the old joint between them.
            joint = 1 - step(0.004, 0.013, abs((z - gz0) - 0.125 + 0.006 * (noise(x * 30, 1.0, 66) - 0.5)))
            bare = shade(red[3] if z - gz0 < 0.125 else red[1], 0.55 + 0.6 * noise(x * 31, z * 31, 67))
            return 0.004 + 0.010 * noise(x * 20, z * 20, 64) - 0.006 * joint, mix(mix(bare, C["lime"], 0.22), shade(C["mortar"], 0.6), joint)
        if corner < 0.225:
            tone = shade(tone, 0.72)
        d, d2 = near_line(x, z, crack), near_line(x, z, crack2)
        if hole < 0.0:
            return -0.62, shade(C["soot"], 0.12)
        # Dirt has gathered along them, and round the flue it is still black.
        tone = mix(tone, C["soot"], 0.55 * (1 - step(0.004, 0.030, min(d, d2 + 0.008) + 0.012 * noise(x * 40, z * 40, 68))))
        return y, mix(tone, C["soot"], 0.75 * (1 - step(0.01, 0.075, hole + 0.03 * noise(x * 13, z * 13, 69))))
    xs = [lerp(gx0, gx1, i / nx) for i in range(nx + 1)]
    zs = [lerp(gz0, gz1, i / nz) for i in range(nz + 1)]
    m.of(MORTAR, 0.95).grid([[(x, base + crown(x, z)[0], z) for x in xs] for z in zs][::-1], lambda j, i: (crown(xs[i], zs[nz - j])[1], 0.0, 0.25))

    def lies(x, z):
        """How high the crown is as it was made, between its corners."""
        u, w = (x - gx0) / (gx1 - gx0) * nx, (z - gz0) / (gz1 - gz0) * nz
        i, j = min(nx - 1, max(0, int(u))), min(nz - 1, max(0, int(w)))
        h = [crown(xs[a], zs[b])[0] for b in (j, j + 1) for a in (i, i + 1)]
        return max(lerp(lerp(h[0], h[1], u - i), lerp(h[2], h[3], u - i), w - j), 0.5 * (h[0] + h[3]), 0.5 * (h[1] + h[2])) if max(h) - min(h) > 0.012 else lerp(lerp(h[0], h[1], u - i), lerp(h[2], h[3], u - i), w - j)
    for line_, wide in ((crack, 0.0085), (crack2, 0.0042)):
        # It wanders, and is widest where the frost got in first.
        pts = []
        for (ax, az), (bx, bz) in zip(line_[:-1], line_[1:]):
            n = max(3, int(math.hypot(bx - ax, bz - az) / 0.012))
            pts += [(lerp(ax, bx, k / n), lerp(az, bz, k / n)) for k in range(n)]
        pts.append(line_[-1])
        left, right = [], []
        for i, (x, z) in enumerate(pts):
            (px, pz), (qx, qz) = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
            long = math.hypot(qx - px, qz - pz) or 1.0
            sx, sz = -(qz - pz) / long, (qx - px) / long
            off = 0.016 * (noise(i * 0.55, wide * 900, 55) - 0.5)
            half = wide * (0.35 + 1.1 * noise(i * 0.8, wide * 500, 56)) * (0.45 + 0.55 * math.sin(math.pi * min(1.0, 0.15 + i / len(pts))))
            for side_, out_ in ((left, half), (right, -half)):
                cx_, cz_ = x + sx * (off + out_), z + sz * (off + out_)
                if min(cx_ - gx0, gx1 - cx_, cz_ - gz0, gz1 - cz_) < 0:
                    cx_, cz_ = min(gx1, max(gx0, cx_)), min(gz1, max(gz0, cz_))
                side_.append((cx_, base + lies(cx_, cz_) + 0.0024, cz_))
        for i in range(len(pts) - 1):
            quad = [left[i], left[i + 1], right[i + 1], right[i]]
            if cross(sub(quad[1], quad[0]), sub(quad[2], quad[0]))[1] < 0:
                quad = quad[::-1]
            m.face(quad, shade(C["soot"], 0.10))
    for ring in ([(x, gz0) for x in xs], [(gx1, z) for z in zs], [(x, gz1) for x in xs[::-1]], [(gx0, z) for z in zs[::-1]]):
        rows = [[(x, base - 0.004, z) for x, z in ring], [(x, base + crown(x, z)[0], z) for x, z in ring]]
        m.grid(rows[::-1], lambda j, i: (shade(C["mortar"], 0.8), 0.0, 0.0), smooth=False)

    def lies(x, z):
        hole = max(abs(x - flue[0]) - flue[2], abs(z - flue[1]) - flue[3])
        e = min(x - gx0, gx1 - x, z - gz0, gz1 - z)
        d = 0.085 * step(0.015, 0.10, hole) * math.sqrt(max(0.0, 1 - (1 - min(1.0, e / 0.07)) ** 2)) * (0.6 + 0.7 * noise(x * 4, z * 4, 65)) * (0.35 + 0.65 * step(-0.25, 0.25, x - z - flue[0] + flue[1] + 0.1))
        # It has blown clean where the corner is gone and along the crack.
        gone = (gx1 - x) + (z - gz0) + 0.10 * (noise(x * 9, z * 9, 66) - 0.5)
        bare = min(step(0.40, 0.62, gone), step(0.03, 0.12, near_line(x, z, crack) + 0.05 * (noise(x * 11, z * 11, 67) - 0.5)), step(0.0, 0.05, near_line(x, z, crack2)) * 0.6 + 0.4)
        return d * bare - 0.012 - 0.03 * (1 - bare)
    first_snow = len(snow.faces)
    snow.grid([[(x, base + max(crown(x, z)[0], -0.03) + lies(x, z), z) for x in xs] for z in zs][::-1], lambda j, i: (C["snow"], 0.0, 1.0))
    keep = []
    for i in range(first_snow, len(snow.faces)):
        x, z = (sum(snow.verts[v][k] for v in snow.faces[i]) / len(snow.faces[i]) for k in (0, 2))
        if max(abs(x - flue[0]) - flue[2], abs(z - flue[1]) - flue[3]) > 0.012:
            keep.append(i)
    snow.faces, snow.paint, snow.smooth = [snow.faces[i] for i in keep], [snow.paint[i] for i in keep], [snow.smooth[i] for i in keep]
    # Tin round the foot of it, dressed up against the bricks.
    m.of(TIN, 0.5)
    for (xa, za), (xb, zb), (ox, oz) in (((x1, z0), (x0, z0), (0, -1)), ((x0, z0), (x0, z1), (-1, 0)), ((x0, z1), (x1, z1), (0, 1)), ((x1, z1), (x1, z0), (1, 0))):
        def q(x, z, up, out):
            return (x + ox * out, tin_y(x, z) + up, z + oz * out)
        m.face([q(xa, za, 0.004, 0.10), q(xb, zb, 0.004, 0.10), q(xb, zb, 0.16, 0.014), q(xa, za, 0.16, 0.014)], shade(C["tin_worn"], 0.45))
    return m, snow


def hatch():
    m, glow, snow = Near("Hatch", 17).of(WOOD, 0.85), Near("HatchGlow", 18).of(GLOW, 0.9), Near("SnowHatch", 19).of(MATTE, 0.95)
    hx, hz = HATCH
    tilt = math.atan(FALL)
    # u along the ridge, v down the slope, n out of it.
    frame = Matrix.Translation((hx, main_y(hz), hz)) @ Matrix(((1, 0, 0, 0), (0, math.cos(tilt), -math.sin(tilt), 0), (0, -math.sin(tilt), -math.cos(tilt), 0), (0, 0, 0, 1)))
    # columns: x -> u, y -> n, z -> v
    frame = Matrix.Translation((hx, main_y(hz), hz)) @ Matrix(((1, 0, 0, 0), (0, math.cos(tilt), -math.sin(tilt), 0), (0, -math.sin(tilt), -math.cos(tilt), 0), (0, 0, 0, 1))).inverted().transposed()
    m.turn = frame
    w, d, t, h = 0.62, 0.70, 0.034, 0.17
    grey = C["pine_grey"]
    for s in (1, -1):
        m.block((s * (w / 2 + t / 2), h / 2 - 0.05, 0), (t, h + 0.1, d + 2 * t), shade(grey, m.r(0.85, 1.1)), bevel=0.005, hold=0.5)
        m.block((0, h / 2 - 0.05, s * (d / 2 + t / 2)), (w, h + 0.1, t), shade(grey, m.r(0.85, 1.1)) if s > 0 else C["pine_new"], bevel=0.005, hold=0.5)
    # Tin folded up against the frame, and the hasp.
    m.of(TIN, 0.5)
    for s in (1, -1):
        m.face([(s * (w / 2 + t + 0.004), 0.10, -d / 2 - t), (s * (w / 2 + t + 0.004), 0.10, d / 2 + t), (s * (w / 2 + t + 0.07), 0.006, d / 2 + t + 0.05), (s * (w / 2 + t + 0.07), 0.006, -d / 2 - t - 0.05)], shade(C["tin_worn"], 0.5))
    m.of(GALV, 0.5).block((-0.18, h - 0.02, d / 2 + t + 0.006), (0.034, 0.09, 0.005), C["galv_old"], bevel=0.001)
    m.turn = Matrix.Identity(4)
    # Down into the attic: old boards, and the bulb somewhere below that is always on.
    def low(u, v, y):
        q = frame @ Vector((u, 0.02, v))
        return (q.x, q.y if y is None else y, q.z)
    floor = -2.75
    for (ua, va), (ub, vb) in (((-w / 2, d / 2), (w / 2, d / 2)), ((w / 2, d / 2), (w / 2, -d / 2)), ((w / 2, -d / 2), (-w / 2, -d / 2)), ((-w / 2, -d / 2), (-w / 2, d / 2))):
        rows = []
        for f in (0.0, 0.12, 0.3, 0.55, 1.0):
            a, b = low(ua, va, None), low(ub, vb, None)
            grow = 1.0 + 0.9 * max(0.0, f - 0.15)
            rows.append([(hx + (lerp(a[0], b[0], i / 6) - hx) * grow, lerp(lerp(a[1], b[1], i / 6), floor, f), lerp(a[2], b[2], i / 6)) for i in range(7)])
        warm = kit.srgb("#C98A4A")
        glow.grid(rows[::-1], lambda j, i: (shade(warm, (0.60, 0.46, 0.28, 0.16, 0.10)[j] * (0.75 + 0.4 * noise(i * 2.0 + ua * 9, j * 0.3, 33))), 0.0, 0.0), smooth=False)
    a, b = low(-w / 2, d / 2, floor), low(w / 2, -d / 2, floor)
    n = 9
    glow.grid([[(lerp(a[0] - 0.3, b[0] + 0.3, i / n), floor, lerp(a[2], b[2], j / 5)) for i in range(n + 1)] for j in range(6)][::-1], lambda j, i: (shade(kit.srgb("#A87A48"), (0.50 if i % 2 else 0.36) * (0.55 + 0.45 * math.sin(math.pi * (j + 0.5) / 6))), 0.0, 0.0), smooth=False)
    # The ladder one comes up on. Its last rung is level with the frame.
    for s in (1, -1):
        glow.block((hx - 0.02 + s * 0.20, (floor - 0.42) / 2, hz + 0.05), (0.030, -floor - 0.40, 0.055), shade(kit.srgb("#B98A56"), 0.30), rot=(-7, 0, 0), bevel=0.003)
        m.of(WOOD, 0.7).block((hx - 0.02 + s * 0.20, -0.52, hz + 0.228), (0.030, 0.46, 0.055), C["pine_new"], rot=(-7, 0, 0), bevel=0.003)
    for k in range(8):
        y = -0.66 - 0.28 * k
        glow.block((hx - 0.02, y, hz + 0.05 + 0.1228 * (y + 1.585) + 0.045), (0.37, 0.026, 0.040), shade(kit.srgb("#B98A56"), lerp(0.22, 0.6, k / 7)), rot=(-7, 0, 0), bevel=0.003)
    # The lid lies beside it, tin side up, with a rope handle.
    lid = Matrix.Translation((3.47, main_y(hz) + 0.065, hz)) @ Matrix.Rotation(-tilt, 4, "X") @ Matrix.Rotation(math.radians(4), 4, "Y") @ Matrix.Rotation(math.radians(2.5), 4, "Z")
    m.turn = lid
    m.of(TIN, 0.45).block((0, 0.020, 0), (0.76, 0.006, 0.84), shade(C["tin_worn"], 0.55), bevel=0.002)
    for s in (1, -1):
        m.block((s * 0.379, 0.0, 0), (0.004, 0.046, 0.84), shade(C["tin_worn"], 0.45), bevel=0.0)
        m.block((0, 0.0, s * 0.419), (0.76, 0.046, 0.004), shade(C["tin_worn"], 0.45), bevel=0.0)
    m.of(WOOD, 0.85).block((0, -0.006, 0), (0.74, 0.040, 0.82), C["pine_grey"], bevel=0.002)
    m.of(MATTE, 0.95).pipe([(-0.10, 0.02, 0.425), (-0.09, 0.028, 0.47), (0.0, 0.026, 0.50), (0.09, 0.028, 0.47), (0.10, 0.02, 0.425)], 0.006, C["rope"], 6, bend=0.03)
    snow.turn = lid
    rows = [[(lerp(-0.37, 0.12, i / 8), 0.022 + 0.055 * math.sin(math.pi * i / 8) ** 0.6 * math.sin(math.pi * j / 9) ** 0.6 * (0.6 + 0.8 * noise(i * 0.6, j * 0.6, 12)) - 0.004, lerp(-0.41, 0.20 + 0.1 * math.sin(i), j / 9)) for i in range(9)] for j in range(10)]
    snow.grid(rows[::-1], lambda j, i: (C["snow"], 0.0, 1.0))
    snow.turn = Matrix.Identity(4)
    m.turn = Matrix.Identity(4)
    # He hung his mittens to dry on the corner of the frame. One has been dropped.
    return m, glow, snow


def ladder():
    m, snow = Near("Ladder", 20).of(GALV, 0.38), Near("SnowLadder", 21).of(MATTE, 0.95)
    tilt = math.atan(FALL)
    long = 4.05
    d = Vector((0, -math.sin(tilt), math.cos(tilt)))
    n = Vector((0, math.cos(tilt), math.sin(tilt)))
    foot = Vector((LADDER, main_y(0.02), 0.02)) + n * 0.085
    spin = Matrix.Translation(foot) @ Matrix(((1, 0, 0), (0, n.y, d.y), (0, n.z, d.z))).to_4x4()
    m.turn = spin @ Matrix.Rotation(math.radians(0.8), 4, "Y")
    for s in (1, -1):
        m.block((s * 0.185, 0, long / 2), (0.024, 0.062, long), C["alu"], bevel=0.004)
        # Hooks over the ridge, bent from flat iron.
        m.block((s * 0.185, -0.005, -0.10), (0.008, 0.040, 0.34), C["iron"], bevel=0.002)
        m.of(RUBBER, 0.8).block((s * 0.185, 0.0, long + 0.012), (0.034, 0.07, 0.04), C["rubber2"], bevel=0.006)
        m.of(GALV, 0.38)
    for k in range(14):
        z = 0.20 + 0.285 * k
        m.pipe([(-0.185, 0, z), (0.185, 0, z)], 0.0145, shade(C["alu"], m.r(0.9, 1.08)), 8, caps=False, hold=0.3)
    m.turn = Matrix.Identity(4)
    m.block((LADDER, main_y(0.30) + 0.135, -0.335), (0.41, 0.05, 0.008), C["iron"], rot=(35, 0, 0), bevel=0.002)
    for s in (1, -1):
        m.block((LADDER + s * 0.185, main_y(0.30) + 0.165, -0.24), (0.008, 0.22, 0.04), C["iron"], rot=(55, 0, 0), bevel=0.002)
    # A pot of tar hangs from a rung, with the brush frozen in it.
    at = foot + d * 2.62 + n * 0.02
    m.of(TIN, 0.55).turn_round([(0.0, 0.0), (0.082, 0.0), (0.086, 0.01), (0.088, 0.16), (0.091, 0.165), (0.080, 0.165), (0.078, 0.13)], (at.x + 0.05, at.y - 0.23, at.z + 0.115), (0, 1, 0), C["bucket"], 14)
    m.of(RUBBER, 0.25).turn_round([(0.0, 0.132), (0.080, 0.130)], (at.x + 0.05, at.y - 0.23, at.z + 0.115), (0, 1, 0), C["tar"], 14)
    m.of(GALV, 0.5).pipe([(at.x + 0.05 + 0.088 * math.cos(t), at.y - 0.075 + 0.105 * math.sin(t), at.z + 0.115 - 0.06 * math.sin(t)) for t in [math.pi * k / 9 for k in range(10)]], 0.0022, C["galv"], 4)
    m.of(WOOD, 0.7).block((at.x + 0.085, at.y - 0.02, at.z + 0.10), (0.022, 0.27, 0.012), C["pine_new"], rot=(10, 20, -14), bevel=0.003)
    return m, snow


def aerial():
    """It has not been plugged in since the digital switch-over. One arm has gone, one hangs, and a jackdaw has it."""
    m = Near("Aerial", 22).of(GALV, 0.55)
    ax, az = -8.72, -1.02
    y0 = main_y(az)
    m.pipe([(ax, y0 - 0.1, az), (ax + 0.035, 1.92, az - 0.03)], 0.0170, C["galv_old"], 8)
    m.of(TIN, 0.5).turn_round([(0.10, 0.0), (0.05, 0.10), (0.022, 0.16)], (ax, y0 - 0.02, az), (0, 1, 0), shade(C["tin_worn"], 0.6), 10)
    m.of(GALV, 0.55)
    for tx, tz in ((ax + 0.9, az + 0.85), (ax + 0.55, az - 1.5), (ax - 0.45, az - 1.2)):
        m.pipe([(ax + 0.02, 1.05, az - 0.015), (tx, main_y(tz) + 0.05, tz)], 0.0016, C["galv_old"], 3, caps=False)
    turn = math.radians(38)
    way, side = Vector((-math.cos(turn), 0.0, -math.sin(turn))), Vector((math.sin(turn), 0.0, -math.cos(turn)))
    hub = Vector((ax + 0.032, 1.80, az - 0.028))
    a, b = hub - way * 0.42 + Vector((0, 0.035, 0)), hub + way * 0.98 + Vector((0, -0.050, 0))
    m.pipe([tuple(a), tuple(b)], 0.0100, C["alu"], 6)
    m.block(tuple(hub), (0.05, 0.06, 0.05), C["galv_old"], rot=(0, 38, 0), bevel=0.006)
    for k, (t, half) in enumerate(((0.02, 0.56), (0.19, 0.0), (0.30, 0.42), (0.42, 0.41), (0.54, 0.40), (0.66, 0.39), (0.78, 0.38), (0.89, 0.37), (0.99, 0.36))):
        c = a.lerp(b, t)
        if k == 1:      # the folded dipole, with its box
            for up in (0.020, -0.020):
                m.pipe([tuple(c - side * 0.47 + Vector((0, up, 0))), tuple(c + side * 0.47 + Vector((0, up, 0)))], 0.0045, C["alu"], 5)
            m.of(RUBBER, 0.7).block(tuple(c + Vector((0, -0.045, 0))), (0.07, 0.06, 0.07), shade(C["rubber2"], 1.4), rot=(0, 38, 0), bevel=0.006)
            m.pipe([tuple(c + Vector((0, -0.075, 0))), tuple(c + Vector((0.02, -0.34, 0.03))), tuple(hub + Vector((0.03, -0.62, 0.0))), tuple(hub + Vector((0.026, -0.95, 0.01))), tuple(hub + Vector((0.07, -1.18, 0.05)))], 0.0032, shade(C["label"], 0.6), 5, bend=0.1)
            m.of(GALV, 0.55)
            continue
        for s in (1, -1):
            if k == 4 and s > 0:
                continue                       # this one lies in somebody's garden
            end = c + side * half * s
            if k == 6 and s < 0:
                mid = c + side * half * 0.45 * s
                m.pipe([tuple(c), tuple(mid), tuple(mid + side * 0.04 * s + Vector((0, -0.19, 0)))], 0.0042, C["alu"], 5)
                continue
            m.pipe([tuple(c), tuple(end + Vector((0, 0.012 * math.sin(k * 2.0 + s), 0)))], 0.0042, shade(C["alu"], m.r(0.85, 1.05)), 5)
    # The jackdaw, feathers up against the cold.
    m.of(MATTE, 0.75)
    at = a.lerp(b, 0.72) + Vector((0, 0.012, 0))
    f = (way * 0.3 + side * 0.95).normalized()
    up = Vector((0, 1, 0))
    r = f.cross(up)
    rings = [(-0.150, 0.075, 0.012, 0.006), (-0.075, 0.082, 0.030, 0.022), (-0.03, 0.085, 0.052, 0.050), (0.015, 0.100, 0.060, 0.062), (0.050, 0.135, 0.050, 0.055), (0.060, 0.178, 0.034, 0.036), (0.066, 0.205, 0.032, 0.034), (0.066, 0.228, 0.020, 0.020), (0.064, 0.238, 0.002, 0.002)]
    rows = []
    for along, high, wide, deep in rings:
        lean = 0.0 if high < 0.12 else 1.0
        e1, e2 = r, (up if lean == 0 else f)
        rows.append([tuple(at + f * along + up * high + e1 * wide * math.cos(t) + e2 * deep * math.sin(t)) for t in [2 * math.pi * k / 8 for k in range(9)]])
    m.grid(rows, lambda j, i: (C["feather"] if j < 5 or j > 6 else C["hood"], 0.0, 0.0), smooth=False)
    beak = at + f * 0.095 + up * 0.203
    m.face([tuple(beak + r * 0.010), tuple(beak - r * 0.010), tuple(beak + f * 0.030 - up * 0.006)], shade(C["feather"], 0.8))
    m.face([tuple(beak - up * 0.012), tuple(beak + r * 0.010), tuple(beak + f * 0.030 - up * 0.006)], shade(C["feather"], 0.8))
    m.face([tuple(beak - r * 0.010), tuple(beak - up * 0.012), tuple(beak + f * 0.030 - up * 0.006)], shade(C["feather"], 0.8))
    for s in (1, -1):
        m.pipe([tuple(at + r * 0.018 * s + up * 0.050), tuple(at + r * 0.018 * s)], 0.0035, C["feather"], 4)
    return m


def leavings():
    """A bottle from another year. It has rolled into the gutter and stopped with its neck over the edge."""
    m = Near("Leavings", 23).of(GLASS, 0.12)
    gy = main_y(EAVE) - 0.055
    at, axis = Vector((-4.30, gy - 0.026, -EAVE - 0.034)), Vector((0.80, 0.33, -0.50))
    brown = C["beer"]
    m.turn_round([(0.0, 0.004), (0.026, 0.0), (0.030, 0.006), (0.030, 0.130), (0.027, 0.148), (0.0155, 0.180), (0.0130, 0.215), (0.0135, 0.222), (0.0150, 0.224), (0.0150, 0.232), (0.0100, 0.233), (0.0, 0.200)], tuple(at), tuple(axis), brown, 12)
    # What the sun has left of the label.
    d = axis.normalized()
    u = d.cross(Vector((0, 1, 0))).normalized()
    v = u.cross(d)
    m.of(MATTE, 0.9)
    for t0, t1, lo, hi, tone in ((0.2, 2.6, 0.045, 0.105, C["label"]), (0.35, 2.3, 0.066, 0.082, C["label_red"])):
        r = 0.0305 if tone is C["label"] else 0.0308
        rows = [[tuple(at + d * a + r * (math.cos(lerp(t0, t1, k / 7)) * u + math.sin(lerp(t0, t1, k / 7)) * v)) for k in range(8)] for a in (lo, hi)]
        m.grid(rows, lambda j, i, tone=tone: (shade(tone, 0.85 + 0.2 * noise(i * 1.7, j, 9)), 0.0, 0.0))
    # Leaves and grit round it that have become earth.
    for _ in range(16):
        x = -4.35 + m.r(-0.75, 0.7)
        q = Vector((x, gy - 0.052, -EAVE - 0.045 + m.r(-0.03, 0.03)))
        a, s = m.r(0, 6.28), m.r(0.015, 0.032)
        m.face([tuple(q + Vector((s * math.cos(a + k * 1.57) * (1.6 if k % 2 else 1), m.r(0, 0.012), s * math.sin(a + k * 1.57)))) for k in range(4)], shade(kit.srgb("#4A3422"), m.r(0.6, 1.3)))
    return m


# ---------------------------------------------------------------- what the player puts there


def strap(m, y, grow=0.012):
    """A steel band round the chimney, 40 mm, with a row of holes and a bolt that draws it tight."""
    x0, x1, z0, z1 = CHIM
    r = 0.02
    pts = []
    for cx, cz, a0 in ((x1, z1, 0), (x0, z1, 90), (x0, z0, 180), (x1, z0, 270)):
        for k in range(4):
            a = math.radians(a0 + 30 * k)
            pts.append((cx - math.copysign(r, cx - (x0 + x1) / 2) + (r + grow) * math.cos(a), cz - math.copysign(r, cz - (z0 + z1) / 2) + (r + grow) * math.sin(a)))
    pts.append(pts[0])
    h = 0.020
    m.of(GALV, 0.34)
    m.grid([[(x, y + h, z) for x, z in pts], [(x, y - h, z) for x, z in pts]], lambda j, i: (C["steel"], 0.0, 0.0), smooth=False)
    inner = [((x - (x0 + x1) / 2) * 0.994 + (x0 + x1) / 2, (z - (z0 + z1) / 2) * 0.995 + (z0 + z1) / 2) for x, z in pts]
    for e in (h, -h):
        rows = [[(x, y + e, z) for x, z in pts], [(x, y + e, z) for x, z in inner]]
        m.grid(rows if e < 0 else rows[::-1], lambda j, i: (shade(C["steel"], 1.1), 0.0, 0.0), smooth=False)
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
        long = math.hypot(bx - ax, bz - az)
        if long < 0.1:
            continue
        nx, nz = (bz - az) / long, -(bx - ax) / long
        for k in range(int(long / 0.05)):
            t = (k + 0.5) * 0.05 / long
            x, z = lerp(ax, bx, t) + nx * 0.0006, lerp(az, bz, t) + nz * 0.0006
            ux, uz = (bx - ax) / long, (bz - az) / long
            m.of(MATTE, 0.9).face([(x + ux * 0.0045 * math.cos(q), y + 0.0045 * math.sin(q), z + uz * 0.0045 * math.cos(q)) for q in [math.pi / 3 * i for i in range(6)]][::-1], C["soot"])
    m.of(GALV, 0.34)
    # The lock, on the side that looks at whoever stands on the bridge.
    lx, lz = x1 - 0.17, z0 - grow
    for s in (1, -1):
        m.block((lx + s * 0.024, y, lz - 0.018), (0.005, 0.040, 0.036), C["steel"], bevel=0.001)
    m.pipe([(lx - 0.052, y, lz - 0.022), (lx + 0.046, y, lz - 0.022)], 0.0045, C["galv"], 7)
    m.hexbolt((lx + 0.0265, y, lz - 0.022), (1, 0, 0), 0.016, 0.009)
    m.hexbolt((lx - 0.0265, y, lz - 0.022), (-1, 0, 0), 0.016, 0.007)


def holder():
    parts = []
    mx, mz = MAST
    for k, y in enumerate(BANDS):
        m = Near("Band%d" % (2 - k), 30 + k)
        strap(m, y)
        x0, z0 = CHIM[0] - 0.013, CHIM[2]
        m.block((x0 - 0.003, y, z0 + 0.085), (0.006, 0.12, 0.13), C["galv"], bevel=0.002)
        for dy in (0.042, -0.042):
            m.hexbolt((x0 - 0.006, y + dy, z0 + 0.125), (-1, 0, 0), 0.013, 0.007)
        a, b = Vector((x0 - 0.004, y, z0 + 0.070)), Vector((mx + 0.024, y, mz + 0.012))
        d = (b - a)
        yaw = math.degrees(math.atan2(-d.z, d.x))
        m.block(tuple((a + b) / 2), (d.length, 0.032, 0.026), C["galv"], rot=(0, yaw, 0), bevel=0.003)
        # The collar round the pipe.
        for dy in (0.011, -0.011):
            m.pipe([(mx + 0.036 * math.cos(t) * 0.8, y + dy, mz + 0.030 * math.sin(t)) for t in [2 * math.pi * i / 12 for i in range(13)]], 0.0035, C["steel"], 5, caps=False)
        m.block((mx + 0.026, y, mz + 0.012), (0.008, 0.050, 0.070), C["galv"], rot=(0, yaw, 0), bevel=0.002)
        for s in (1, -1):
            m.hexbolt((mx + 0.031, y, mz + 0.012 + s * 0.026), (1, 0, 0.2), 0.012, 0.006)
        if k == 1:     # the pipe comes with the upper one, which goes on first
            m.of(GALV, 0.36).pipe([(mx, 0.42, mz), (mx, 1.512, mz)], 0.0212, C["galv"], 16)
            m.of(RUBBER, 0.7).turn_round([(0.0, 0.030), (0.012, 0.028), (0.0225, 0.018), (0.0225, 0.0)][::-1], (mx, 1.496, mz), (0, 1, 0), C["rubber2"], 14)
        parts.append(m)
    return parts


def sight():
    """In the frame of radio_dish.glb as the game has it: it looks toward +z, up is y, the pipe is the y axis."""
    s = Near("Sight", 34).of(RUBBER, 0.6)
    top, z = 0.1525, 0.112
    s.block((0, top - 0.004, z), (0.050, 0.024, 0.044), C["rubber2"], bevel=0.002)
    for e in (1, -1):
        inner, outer = 0.0045 * e, 0.0195 * e
        low, high = top + 0.008, top + 0.028
        front = [(inner, low + 0.002, z + 0.004), (outer, low, z + 0.004), (outer, high, z + 0.004), (inner + 0.0085 * e, high, z + 0.004)]
        back = [(x, y, z - 0.004) for x, y, _z in front]
        s.face(front if e > 0 else front[::-1], C["rubber2"])
        s.face(back[::-1] if e > 0 else back, C["rubber2"])
        for i in range(4):
            k = (i + 1) % 4
            q = [front[i], front[k], back[k], back[i]]
            s.face(q[::-1] if e > 0 else q, shade(C["rubber2"], 1.3))
    # A dab of white paint on both sides of the notch: black on a dark wood cannot be seen.
    s.of(MATTE, 0.8)
    for e in (1, -1):
        s.face([(e * x, y, z - 0.0044) for x, y in ((0.0078, top + 0.0140), (0.0145, top + 0.0265), (0.0128, top + 0.0272), (0.0060, top + 0.0145))][::-1 if e > 0 else 1], C["r_trim"])
    side, up = Near("BoltSide", 35).of(GALV, 0.3), Near("BoltUp", 36).of(GALV, 0.3)
    # Behind the pipe, where two hands and a spanner get at it. The plate's own bolts are the small ones beside them.
    side.hexbolt((0, 0, 0), (0, 0, -1), 0.0155, 0.010)
    side.pipe([(0, 0, 0.0), (0, 0, 0.030)], 0.0052, C["galv"], 8)
    up.hexbolt((0, 0, 0), (1, 0, 0), 0.0155, 0.010)
    up.pipe([(0, 0, 0), (-0.024, 0, 0)], 0.0052, C["galv"], 8)
    # What the bolts press on: a saddle across the back of the pipe, bent out at the ends, and a strap down its side with a slot in it.
    saddle = Near("Saddle", 37).of(GALV, 0.34)
    saddle.block((0, 0.026, -0.0265), (0.058, 0.034, 0.006), C["steel"], bevel=0.0015)
    for e in (1, -1):
        saddle.block((e * 0.0335, 0.026, -0.0165), (0.005, 0.034, 0.026), C["steel"], bevel=0.001)
    saddle.block((0.0575, 0.0, 0.034), (0.005, 0.060, 0.030), C["steel"], bevel=0.0015)
    saddle.of(MATTE, 0.9).block((0.0602, 0.0, 0.034), (0.0008, 0.044, 0.0085), C["soot"], bevel=0.0)
    return [s, side, up, saddle]


def holder_garage():
    m = Near("HolderGarage", 40).of(GALV, 0.38)
    out = 0.24
    for y in (-0.30, 0.0):
        m.block((0, y - 0.06, -out + 0.003), (0.10, 0.12, 0.006), C["galv"], bevel=0.002)
        for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            m.hexbolt((sx * 0.034, y - 0.06 + sy * 0.042, -out + 0.006), (0, 0, 1), 0.012, 0.006)
        m.block((0, y - 0.06, -out / 2 - 0.012), (0.026, 0.030, out - 0.03), C["galv"], bevel=0.003)
        m.pipe([(0.030 * math.cos(t), y - 0.06, 0.032 * math.sin(t)) for t in [2 * math.pi * i / 12 for i in range(13)]], 0.0040, C["steel"], 5, caps=False)
    m.pipe([(0, -0.46, 0), (0, 0.24, 0)], 0.0212, C["galv"], 16)
    m.of(RUBBER, 0.7).turn_round([(0.0, 0.030), (0.012, 0.028), (0.0225, 0.018), (0.0225, 0.0)][::-1], (0, 0.225, 0), (0, 1, 0), C["rubber2"], 14)
    return [m]


def hook():
    m = Near("Hook", 41).of(GALV, 0.28)
    ring = [(0.0, 0.012), (0.016, 0.006), (0.022, -0.012), (0.024, -0.060), (0.012, -0.088), (-0.004, -0.090), (-0.018, -0.076), (-0.022, -0.012), (-0.016, 0.006), (0.0, 0.012)]
    m.pipe([(0, y - 0.004, x) for x, y in ring], 0.0052, C["steel"], 7, caps=False)
    m.of(GALV, 0.4).pipe([(0, -0.024, 0.0232), (0, -0.052, 0.0240)], 0.0082, C["galv_old"], 10)
    return [m]


# ---------------------------------------------------------------- all of it


def wanted(name):
    return not ONLY or name in ONLY


def out(name, parts, root):
    save(parts, root, os.path.join(OUT, name + ".glb"))


tin_mesh = tin()
town = town_yaw = None
if wanted("roof_town") or not FAST and (wanted("roof_house") or wanted("roof_things")):
    town, town_yaw = build_town()
    print("GARAGE_YAW %.2f" % town_yaw)
if town is not None:
    walls = [town.body, town.wood]
    if not FAST:
        baker = Baker(walls + [tin_mesh])
        baker.lamps = town.lamps
        if wanted("roof_town"):
            for m in (town.body, town.snow, town.trees):
                m.bake(baker)
            # Outlines at the edge of the world: they see half the sky, and no lamp.
            quick = Baker([town.wood])
            quick.sky = lambda p, n: 0.62
            town.wood.bake(quick)
    if wanted("roof_town"):
        shade_mesh = Mesh("TownShade", 7)
        for m in (town.body, town.snow, town.trees):
            for f in m.faces:
                pts = [m.verts[i] for i in f]
                x, z = (sum(q[k] for q in pts) / len(pts) for k in (0, 2))
                if z > 14 and max(q[1] for q in pts) > -4.2 and -90 < x < 12 and z < 260 and x > 12 - 0.62 * z:
                    shade_mesh.face(pts, C["r_grey"])
        out("roof_town", [(shade_mesh, "RoofTown"), (town.body, "RoofTown"), (town.snow, "RoofTown"), (town.trees, "RoofTown"), (town.wood, "RoofTown"), (town.lit, "RoofWindows"), (town.smoke, "RoofSmoke"), (town.skaters, "RoofSkaters")], "RoofTown")

near_parts = {}
if wanted("roof_house"):
    near_parts["roof_house"] = [(tin_mesh, "RoofNear"), (snow_sheet("SnowOwn", 2), "RoofSnow"), (snow_deck(), "RoofSnow"), (snow_lumps(), "RoofSnow")]
if wanted("roof_things"):
    rail_, rail_snow = rail()
    chimney_, chimney_snow = chimney()
    hatch_, hatch_glow, hatch_snow = hatch()
    ladder_, _none = ladder()
    near_parts["roof_things"] = [(bridge(), "RoofNear"), (rail_, "RoofNear"), (rail_snow, "RoofSnow"), (line(), "RoofNear"), (chimney_, "RoofNear"), (chimney_snow, "RoofSnow"), (hatch_, "RoofNear"), (hatch_glow, "RoofNear"),
                                 (hatch_snow, "RoofSnow"), (ladder_, "RoofNear"), (aerial(), "RoofNear"), (leavings(), "RoofNear")]
if near_parts and not FAST:
    everything = [(tin_mesh, "")] + [q for parts in near_parts.values() for q in parts if q[0] is not tin_mesh and q[0].name != "SnowDeck"]
    under = {}
    for snowy in (True, False):
        # The tin is there without the snow too, and then nothing lies on it: only snow is shaded by snow.
        sky = Baker(walls + [m for m, mat in everything if snowy or mat != "RoofSnow"])
        under[snowy] = Baker(walls)
        under[snowy].lamps = town.lamps
        under[snowy].sun = []  # so near at hand the game's own shadows do that
        under[snowy].sky = sky.sky
    for parts in near_parts.values():
        for m, mat in parts:
            m.bake(under[mat == "RoofSnow"])
            # TownShade throws the shadows of the town over them.
            m.light = [[(sky_, -1.0, lamp) for sky_, _need, lamp in corner] for corner in m.light]
for name, parts in near_parts.items():
    out(name, parts, "".join(w.capitalize() for w in name.split("_")))
for name, make in (("roof_holder", holder), ("roof_sight", sight), ("roof_holder_garage", holder_garage), ("roof_hook", hook)):
    if wanted(name):
        out(name, [(m, "RoofNear") for m in make()], "".join(w.capitalize() for w in name.split("_")))
