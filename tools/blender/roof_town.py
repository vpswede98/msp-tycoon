"""The town round the roof on Storgatan, for make_roof.py. Nobody walks in it: it is seen from one roof, 9.64 m over the pavement.

Everything is written in the coordinates of tools/godot/build_roof.gd: metres, x along Storgatan, y up from the deck of the
roof bridge, +z over the street. The window of the office looks south-west, so +z is south-west: the sun goes down over the
street, and -x is north-west. The numbers of the square are those of make_outside_square.py, 0.48 further out and 9.48 down.

The light of the town is worked out here and not in the game. Each corner carries
  colour     as in outside_kit.py. Its fourth number is how much of the sky that place sees
  UV         how much it shines when wet, and how long snow stays (as in outside_kit.py)
  UV2        how high the sun has to stand to reach it, and how much the street lamps give it
game/materials/shaders/roof_town.gdshader puts them together. So a shadow climbs up a wall as the sun goes down, for next to nothing.
"""
import math
import random

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import kit
from outside_kit import C, Mesh, add, bare_tree, cross, lerp, mix, noise, shade, spruce, step, sub, unit

GROUND = -9.64
EYE = (-5.7, 1.6, -0.3)
AIM_TURN = 15.0          # degrees from -x toward +z: where the garage is
AIM_FAR = 480.0
SUN_TURN = 78.0          # the sun half way down, the same way counted
AIM = (-math.cos(math.radians(AIM_TURN)), 0.0, math.sin(math.radians(AIM_TURN)))
GARAGE = (EYE[0] + AIM[0] * AIM_FAR, -2.6, EYE[2] + AIM[2] * AIM_FAR)
CHURCH = (-182.0, 114.0)
RINK = (-69.0, -21.5)

C.update({name: kit.srgb(value) for name, value in {
    "r_red": "#7A2C22", "r_ochre": "#B08A4C", "r_yellow": "#C2A86C", "r_white": "#B9B5A8", "r_grey": "#8E9089", "r_green": "#7C8672", "r_pink": "#B08C78",
    "r_brown": "#5A4434", "r_brick": "#7A4634", "r_brick_dark": "#5C3A2E", "r_concrete": "#8F8C84", "r_trim": "#CBC8BC",
    "t_tile": "#7C4632", "t_tile_old": "#5F3C30", "t_tin": "#26282A", "t_tin_green": "#4E6A5C", "t_grey": "#5B5C5C",
    "r_road": "#8C929A", "r_yard": "#5C5444", "r_copper": "#5F8573", "r_glass": "#0D1319", "r_frost": "#A7B0BA",
}.items()})

WALLS = {"r": "r_red", "o": "r_ochre", "y": "r_yellow", "h": "r_white", "g": "r_grey", "n": "r_green", "p": "r_pink", "b": "r_brown", "k": "r_brick", "d": "r_brick_dark", "c": "r_concrete"}


def turned(x, z):
    """How far to the left of -x a place lies as seen from the roof, in degrees, and how far away."""
    dx, dz = x - EYE[0], z - EYE[2]
    return math.degrees(math.atan2(dz, -dx)), math.hypot(dx, dz)


def ground_at(x, z):
    """Flat round the square. Toward the garage the town climbs a hill, and the wood stands on top of it."""
    a, far = turned(x, z)
    west = math.exp(-(((a - 8.0 + 180) % 360 - 180) / 46.0) ** 2)
    north = math.exp(-(((a + 75.0 + 180) % 360 - 180) / 50.0) ** 2)
    up = west * (7.0 * step(190, AIM_FAR, far) + 9.0 * step(AIM_FAR, 760, far)) + north * 9.0 * step(170, 620, far)
    return GROUND + up + 0.5 * step(80, 200, far) * (noise(x * 0.012, z * 0.012, 5) - 0.5)


def in_the_way(x, z, top, wide=0.0):
    """Whether something would hide the garage from the dish."""
    a, far = turned(x, z)
    if far > AIM_FAR - 12 or abs(a - AIM_TURN) > 1.3 + math.degrees(math.atan2(wide, far)):
        return False
    return top > lerp(EYE[1] - 0.2, GARAGE[1] + 2.0, far / AIM_FAR) - 0.4


# ---------------------------------------------------------------- the light


class Baker:
    """What stands in the way of the sun, of the open sky, and of the street lamps."""

    def __init__(self, meshes):
        verts, faces = [], []
        for m in meshes:
            first = len(verts)
            verts.extend(Vector(v) for v in m.verts)
            faces.extend(tuple(first + i for i in f) for f in m.faces)
        self.tree = BVHTree.FromPolygons(verts, faces)
        self.lamps = []
        self.known = {}
        a = math.radians(SUN_TURN)
        flat = Vector((-math.cos(a), 0, math.sin(a)))
        self.sun = [(e, (flat * math.cos(math.radians(e)) + Vector((0, math.sin(math.radians(e)), 0)))) for e in (5.0, 4.4, 3.8, 3.3, 2.8, 2.4, 2.0, 1.6, 1.2, 0.8, 0.4, 0.0, -0.5)]
        self.dome = []
        for up, count, weight in ((0.94, 3, 1.5), (0.70, 6, 1.0), (0.38, 6, 0.6), (0.12, 5, 0.3)):
            for k in range(count):
                t = 2 * math.pi * (k + 0.37 * up * 7) / count
                r = math.sqrt(1 - up * up)
                self.dome.append((Vector((r * math.cos(t), up, r * math.sin(t))), weight))

    def sky(self, p, n):
        seen = whole = 0.0
        for d, weight in self.dome:
            c = n.dot(d)
            if c <= 0.02:
                continue
            whole += weight * c
            if self.tree.ray_cast(p, d, 55.0)[0] is None:
                seen += weight * c
        return seen / whole if whole > 0 else 0.0

    def at(self, point, normal):
        key = tuple(round(c, 2) for c in point) + tuple(round(c, 1) for c in normal)
        if key in self.known:
            return self.known[key]
        n = Vector(normal)
        p = Vector(point) + n * 0.06
        sky = self.sky(p, n)
        if sky < 0.02:
            other = Vector(point) - n * 0.06
            back = self.sky(other, -n)
            if back > sky:
                sky, n, p = back, -n, other
        need = -1.0
        if self.sun and n.dot(self.sun[4][1]) > -0.1:
            for e, d in self.sun:
                if self.tree.ray_cast(p, d, 900.0)[0] is not None:
                    need = e + 0.25
                    break
        lit = 0.0
        for lx, ly, lz, strength in self.lamps:
            dx, dy, dz = lx - p.x, ly - p.y, lz - p.z
            far2 = dx * dx + dy * dy + dz * dz
            if far2 > 900.0:
                continue
            far = math.sqrt(far2)
            d = Vector((dx / far, dy / far, dz / far))
            c = n.dot(d)
            if c > 0 and self.tree.ray_cast(p, d, far - 0.5)[0] is None:
                lit += strength * c * 16.0 / (far2 + 6.0)
        self.known[key] = (sky, need, lit)
        return self.known[key]


class Lit(Mesh):
    """A mesh that knows its light. The third number of UV2 is spent on nothing: glTF has two."""

    def bake(self, baker, flat_sky=None):
        self.light = []
        open_ground, least = getattr(self, "open_ground", ()), getattr(self, "least", 0.0)
        for index, f in enumerate(self.faces):
            pts = [self.verts[i] for i in f]
            n = (0.0, 0.0, 0.0)
            for k in range(1, len(pts) - 1):
                n = add(n, cross(sub(pts[k], pts[0]), sub(pts[k + 1], pts[0])))
            n = unit(n)
            seen = [baker.at(p, n) for p in pts]
            if abs(n[1]) > 0.3 and least > 0:
                seen = [(max(sky, least), need, lamp) for sky, need, lamp in seen]
            if any(a <= index < b for a, b in open_ground):
                # Corners of the ground that happen to lie under a house would smear its dark out over the yard.
                seen = [(max(sky, 0.62), need, lamp) for sky, need, lamp in seen]
            self.light.append(seen)

    def build(self, material):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([(x, -z, y) for x, y, z in self.verts], [], self.faces)
        uv, uv2 = mesh.uv_layers.new(name="UVMap"), mesh.uv_layers.new(name="Light")
        colours = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        uvs, uvs2, cols = [], [], []
        light = getattr(self, "light", None)
        for j, paint in enumerate(self.paint):
            for k, (colour, grass, hold) in enumerate(paint):
                sky, need, lit = light[j][k] if light else (1.0, -1.0, 0.0)
                uvs += [grass, 1.0 - hold]
                uvs2 += [(need + 2.0) / 10.0, 1.0 - math.sqrt(min(lit, 4.0) / 4.0)]
                own = colour[3] if len(colour) > 3 else 1.0
                cols += [math.sqrt(min(max(c, 0.0), 2.0) / 2.0) for c in colour[:3]] + [own * sky]
        uv.data.foreach_set("uv", uvs)
        uv2.data.foreach_set("uv", uvs2)
        colours.data.foreach_set("color", cols)
        mesh.color_attributes.active_color = colours
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        mesh.materials.append(material)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        print("  %s: %d triangles" % (self.name, len(mesh.loop_triangles)))
        return obj


# ---------------------------------------------------------------- houses

WARM = [(0.95, 0.52, 0.20), (0.90, 0.56, 0.26), (1.0, 0.60, 0.30), (0.80, 0.40, 0.13), (0.95, 0.66, 0.40)]
COLD = (0.62, 0.74, 0.66)
BLUE = (0.20, 0.34, 0.62)
STAR = (1.35, 0.36, 0.09)


class Town:
    def __init__(self):
        self.rng = random.Random(1890)
        self.body, self.snow = Lit("Town", 1), Lit("SnowTown", 2)
        self.lit, self.smoke = Mesh("TownWindows", 3), Mesh("TownSmoke", 4)
        self.trees, self.wood = Lit("TownTrees", 5), Lit("TownWood", 6)
        self.skaters = Mesh("SnowSkaters", 8)
        self.lamps, self.pipes, self.placed = [], [], []

    # -- one window. `order` is when somebody turns the lamp on, 0 to 1. Above 1.5 it stays dark.
    def window(self, p, u, y, w, h, out, level, order=None, colour=None, star=False, candles=False, kind=0.0, trim="r_trim", bars=True):
        rng = self.rng
        m = self.body

        def w_at(d):
            return out + math.copysign(d, out)

        def q(u0, u1, v0, v1, d):
            return [p(u0, v0, w_at(d)), p(u1, v0, w_at(d)), p(u1, v1, w_at(d)), p(u0, v1, w_at(d))][::1 if out > 0 else -1]
        t = 0.10 if level < 2 else 0.08
        if level == 0:
            for u0, u1, v0, v1, d in ((-w / 2 - t, w / 2 + t, h / 2, h / 2 + t * 1.2, 0.05), (-w / 2 - t, -w / 2, -h / 2, h / 2, 0.045), (w / 2, w / 2 + t, -h / 2, h / 2, 0.045),
                                      (-w / 2 - t - 0.03, w / 2 + t + 0.03, -h / 2 - t, -h / 2, 0.07)):
                m.face(q(u + u0, u + u1, y + v0, y + v1, d), C[trim])
            m.face([p(u - w / 2 - t, y - h / 2, w_at(0.0)), p(u + w / 2 + t, y - h / 2, w_at(0.0)), p(u + w / 2 + t, y - h / 2, w_at(0.09)), p(u - w / 2 - t, y - h / 2, w_at(0.09))][::-1 if out > 0 else 1], C[trim], 0.6)
            deep = rng.uniform(0.03, 0.10)
            a, b = u - w / 2 - t * rng.uniform(0.2, 1.0), u + w / 2 + t * rng.uniform(0.2, 1.0)
            low, high_ = y - h / 2 + 0.005, y - h / 2 + deep
            self.snow.face([p(a, low, w_at(0.10)), p(b, low, w_at(0.10)), p(b, high_, w_at(0.045)), p(a, high_, w_at(0.045))][::1 if out > 0 else -1], C["snow"], 1.0)
        elif level == 1:
            m.face(q(u - w / 2 - t, u + w / 2 + t, y - h / 2 - t, y + h / 2 + t, 0.03), C[trim])
        if order is None:
            order = 2.0
        glass = [q(u - w / 2, u + w / 2, y - h / 2, y + h / 2, 0.04)]
        colour = colour or rng.choice(WARM)
        rows = 1 if level > 0 else 3
        for pts in glass:
            a, b, c, d = pts
            for j in range(rows):
                lo, hi = j / rows, (j + 1) / rows
                quad = [mix(a, d, lo), mix(b, c, lo), mix(b, c, hi), mix(a, d, hi)]
                # Brighter toward the top, where the lamp hangs. The sill is dark.
                k0, k1 = 0.45 + 0.65 * lo, 0.45 + 0.65 * hi
                self.lit.face(quad, [shade(colour, k0), shade(colour, k0), shade(colour, k1), shade(colour, k1)], kind, order)
        if level == 0:
            if bars:
                m.face(q(u - 0.028, u + 0.028, y - h / 2, y + h / 2, 0.055), C[trim])
                m.face(q(u - w / 2, u + w / 2, y + h * 0.18 - 0.02, y + h * 0.18 + 0.02, 0.052), C[trim])
            if order < 1.5 and not star:
                for s in (-1, 1):    # curtains, a little darker than the room behind them
                    c0 = w * rng.uniform(0.13, 0.22)
                    a0, a1 = sorted((u + s * w / 2, u + s * (w / 2 - c0)))
                    self.lit.face(q(a0, a1, y - h / 2, y + h / 2, 0.044), shade(colour, 0.40), kind, order)
        if star and level < 2:       # the paper star that hangs there until Knut, with a lamp in it
            r = 0.27 if level == 0 else 0.30
            pts = []
            for k in range(14):
                a = math.pi * k / 7
                rr = r if k % 2 == 0 else r * 0.46
                pts.append((u + rr * math.sin(a), y + 0.06 * h + rr * math.cos(a)))
            for k in range(14):
                (u0, v0), (u1, v1) = pts[k], pts[(k + 1) % 14]
                self.lit.face([p(u, y + 0.06 * h, w_at(0.085)), p(u0, v0, w_at(0.060)), p(u1, v1, w_at(0.060))], [shade(STAR, 1.5), shade(STAR, 0.55), shade(STAR, 0.55)], 6.0, max(0.02, order - 0.25))
        if candles and level < 2:    # the electric candlestick: seven flames in a triangle
            for k in range(7):
                cu, cv = u + (k - 3) * 0.075, y - h / 2 + 0.16 + 0.058 * (3 - abs(k - 3))
                r = 0.018 if level == 0 else 0.034
                self.lit.face(q(cu - r, cu + r, cv - r * 1.6, cv + r * 1.6, 0.050), (2.0, 1.15, 0.45), 6.0, max(0.01, order - 0.35))

    def order(self, chance=0.55):
        """Kitchens first, then one room after another. It is Saturday."""
        if self.rng.random() > chance:
            return 2.0
        return min(0.98, max(0.14, self.rng.gauss(0.62, 0.17)))

    def chimney(self, at, wide, deep, high, yaw, level, colour="r_brick", smoke=0.0, metal=False):
        x, y, z = at
        m = self.body
        if metal:
            m.stick((x, y, z), (x, y + high, z), wide / 2, wide / 2, C["t_tin"], 7)
        else:
            m.box((x, y + high / 2, z), (wide, high, deep), shade(C[colour], self.rng.uniform(0.85, 1.1)), yaw=yaw, foot=0.9)
            m.box((x, y + high + 0.05, z), (wide + 0.14, 0.12, deep + 0.14), shade(C[colour], 0.8), yaw=yaw, bottom=True)
            if smoke <= 0.0:
                self.snow.box((x, y + high + 0.18, z), (wide + 0.10, 0.16, deep + 0.10), C["snow"], yaw=yaw, hold=1.0, lean=(0.02, 0.0))
        if smoke > 0.0:
            self.pipes.append((x, y + high + 0.1, z, smoke))

    def roof_snow(self, p, a, b, eave, rise, over, hip, thick, seed, level):
        """A quilt on each slope, round at the eave, uneven, with a dip over the ridge."""
        n = max(2, int(2 * a / (1.6 if level == 0 else 2.6 if level == 1 else 5.0)))
        slope = rise / b
        for side in (1, -1):
            rows = []
            for s, k in ((1.0, -0.05), (1.012, 0.55), (0.985, 0.97), (0.70, 1.0), (0.35, 1.0), (0.0, 0.86)):
                if level == 2 and s in (0.985, 0.35):
                    continue
                row = []
                for i in range(n + 1):
                    u = -1 + 2 * i / n
                    w = s * (b + over)
                    y = eave + rise - slope * w
                    half = (a + over) - (hip * (1 - w / (b + over)) * a if hip else 0.0)
                    t = thick * (0.78 + 0.5 * noise(u * a * 0.35 + seed, w * 0.4 * side, 61)) * k
                    row.append(p(u * half * (1.0 + (0.004 if k < 1 else 0)), y + t + 0.02, side * w))
                rows.append(row)
            if side > 0:
                rows = [r[::-1] for r in rows]
            self.snow.grid(rows[::-1], lambda j, i: (C["snow"], 0.0, 1.0))
            if not hip and level < 2:     # the ends, so that it is a quilt and not a sheet
                for i in (0, n):
                    edge = [r[i] for r in rows]
                    low = [add(q, (0, 1, 0), -thick * 0.95) for q in edge[2:]]
                    for q0, q1, l0, l1 in zip(edge[2:-1], edge[3:], low[:-1], low[1:]):
                        self.snow.face([l0, l1, q1, q0], C["snow"], 1.0)
        if hip:
            for side in (1, -1):
                rows = []
                for s, k in ((1.0, 0.0), (1.012, 0.6), (0.97, 1.0), (0.5, 1.0), (0.02, 0.9)):
                    row = []
                    for v in (-1, -0.5, 0, 0.5, 1):
                        reach = (a + over) - hip * a * (1 - s)
                        row.append(p(side * reach, eave + rise - slope * s * (b + over) + thick * k + 0.02, v * s * (b + over)))
                    rows.append(row)
                self.snow.grid(rows if side > 0 else [r[::-1] for r in rows], lambda j, i: (C["snow"], 0.0, 1.0))

    def house(self, x, z, yaw, wide, deep, eave, rise, wall, roof="t_tile", level=None, cols=None, storeys=None, hip=0.0, chimneys=((0.3, 0.12),), smoke=0.0,
              lit=0.55, plinth=0.5, over=0.42, thick=None, shop=False, dormer=(), base=None, stars=0.12, candle=0.22, warm=None, gable=True, high_window=1.35):
        rng = self.rng
        far = turned(x, z)[1]
        if level is None:
            level = 0 if far < 62 else (1 if far < 175 else 2)
        y0 = ground_at(x, z) if base is None else base
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        if in_the_way(x, z, y0 + eave + rise, wide / 2):
            print("   in the way of the dish: house at %.0f %.0f, %.1f too high" % (x, z, y0 + eave + rise - lerp(EYE[1] - 0.6, GARAGE[1] + 1.6, far / AIM_FAR)))

        def p(u, v, w):
            return (x + c * u + s * w, y0 + v, z - s * u + c * w)
        a, b = wide / 2, deep / 2
        self.placed.append((x, z, math.hypot(a, b)))
        m = self.body
        colour = C[wall] if isinstance(wall, str) else wall
        cell = (2.4, 1.7) if level == 0 else ((3.6, 2.2) if level == 1 else (20.0, 20.0))
        nu, nw, nv = max(1, int(round(wide / cell[0]))), max(1, int(round(deep / cell[0]))), max(1, int(round(eave / cell[1])))
        streak = rng.randint(0, 900)

        def paint(j, i):
            return shade(colour, (0.88 + 0.12 * step(0, 2, j)) * (0.92 + 0.16 * noise(i * 0.9 + streak, j * 0.4, 31))), 0.0, 0.0
        for side in (1, -1):
            rows = [[p(side * (-a + wide * i / nu), eave * j / nv, side * b) for i in range(nu + 1)] for j in range(nv + 1)]
            m.grid(rows, paint, smooth=False)
            rows = [[p(side * a, eave * j / nv, side * (b - deep * i / nw)) for i in range(nw + 1)] for j in range(nv + 1)]
            m.grid(rows, paint, smooth=False)
            if not hip:
                tri = [p(side * a, eave, side * b), p(side * a, eave, -side * b), p(side * a, eave + rise, 0)]
                m.face(tri, shade(colour, 0.97))
        if plinth and level < 2:
            m.box(p(0, plinth / 2 - 0.1, 0), (wide + 0.10, plinth + 0.2, deep + 0.10), C["stone"], yaw=yaw, foot=0.8, hold=0.2)
        # The roof under the snow, with its edge.
        slope = rise / b
        rc = C[roof]
        for side in (1, -1):
            w1, y1 = b + over, eave - slope * over
            half0 = a + over - (hip * a if hip else 0.0)
            quad = [p(-side * (a + over), y1, side * w1), p(side * (a + over), y1, side * w1), p(side * half0, eave + rise, 0), p(-side * half0, eave + rise, 0)]
            if level < 2:
                parts = max(2, int(wide / 3.0))
                rows = [[mix(mix(quad[0], quad[1], i / parts), mix(quad[3], quad[2], i / parts), j / 3) for i in range(parts + 1)] for j in range(4)]
                m.grid(rows, lambda j, i: (shade(rc, 0.85 + 0.3 * noise(i * 1.3 + streak, j * 1.7, 77)), 0.7, 0.0), smooth=False)
            else:
                m.face(quad, rc, 0.0, 0.7)
            if hip:
                m.face([p(side * (a + over), y1, side * w1), p(side * (a + over), y1, -side * w1), p(side * half0, eave + rise, 0)], shade(rc, 0.95), 0.0, 0.7)
            if level < 2:    # fascia, and boards along the gable
                m.face([p(-side * (a + over), y1 - 0.20, side * w1), p(side * (a + over), y1 - 0.20, side * w1), p(side * (a + over), y1 + 0.02, side * w1), p(-side * (a + over), y1 + 0.02, side * w1)], shade(C["r_trim"], 0.85))
                m.face([p(-side * (a + over), y1 - 0.18, side * w1), p(-side * (a + over), y1 - 0.18, side * b), p(side * (a + over), y1 - 0.18, side * b), p(side * (a + over), y1 - 0.18, side * w1)], shade(C["r_trim"], 0.45))
                if not hip:
                    for e in (1, -1):
                        m.face([p(e * (a + over), y1 - 0.20, side * w1), p(e * (a + over), eave + rise - 0.22, 0), p(e * (a + over), eave + rise + 0.03, 0), p(e * (a + over), y1 + 0.03, side * w1)], shade(C["r_trim"], 0.9))
        if level == 0:
            for side in (1, -1):
                w1, y1 = b + over + 0.05, eave - slope * over - 0.06
                m.stick(p(-a - over, y1 + 0.02, side * w1), p(a + over, y1 - 0.04, side * w1), 0.065, 0.065, shade(rc, 0.6), 6)
                e = side * (a - 0.10)
                m.stick(p(e, y1 - 0.08, side * w1), p(e, y1 - 0.42, side * (b + 0.08)), 0.040, 0.040, C["zinc"], 6)
                m.stick(p(e, y1 - 0.42, side * (b + 0.08)), p(e, 0.35, side * (b + 0.08)), 0.040, 0.040, C["zinc"], 6)
        self.roof_snow(p, a, b, eave, rise, over, hip, thick or rng.uniform(0.20, 0.32), streak, level)
        # Windows. Each house has its own, and somebody is home in half of them.
        storeys = storeys or max(1, int(eave / 2.9))
        cols = cols or max(2, int(wide / 2.7))
        warm = warm or rng.choice(WARM)
        lift = (eave - plinth) / storeys
        for f in range(storeys):
            y = plinth + lift * f + lift * 0.52
            for side in (1, -1):
                for i in range(cols):
                    u = -a + wide * (i + 0.5) / cols + rng.uniform(-0.12, 0.12)
                    if shop and f == 0 and side > 0:
                        continue
                    if rng.random() < 0.05:
                        continue
                    if side < 0 and level == 2 and rng.random() < 0.5:
                        continue
                    o = self.order(lit)
                    star, candles = o < 1.5 and rng.random() < stars, o < 1.5 and rng.random() < candle
                    tv = o < 1.5 and rng.random() < 0.06
                    self.window(p, u, y, rng.choice((0.95, 1.05, 1.05, 1.35)), min(high_window, lift * 0.55), side * b, level, o, BLUE if tv else (warm if rng.random() < 0.7 else None), star, candles, kind=1.0 if tv else 0.0)
            if gable:
                for side in (1, -1):
                    for v in ((-0.45, 0.45) if deep > 7 else (0.1,)):
                        if rng.random() < 0.25:
                            continue

                        def g(u, yy, w):
                            return p(w, yy, -math.copysign(1, w) * u)
                        self.window(g, v * b, y, 0.95, min(high_window, lift * 0.55), side * a, level, self.order(lit * 0.7), warm)
        if gable and not hip and rise > 2.0:
            for side in (1, -1):
                def g(u, yy, w):
                    return p(w, yy, -math.copysign(1, w) * u)
                self.window(g, 0.0, eave + rise * 0.34, 0.85, 0.95, side * a, level, self.order(lit * 0.6), warm)
        if shop:
            n = max(2, int(wide / 4))
            for i in range(n):
                u = -a + wide * (i + 0.5) / n
                self.window(p, u, plinth + lift * 0.46, wide / n * 0.72, lift * 0.62, b, min(level, 1), 0.42 + 0.03 * i if shop == "open" else 2.0, COLD, kind=2.0, trim="r_brown", bars=False)
        elif level < 2:     # a door, with a lamp over it
            u = -a + wide * (int(cols / 2) + 0.02) / cols
            m.face([p(u - 0.5, plinth * 0.6, b + 0.05), p(u + 0.5, plinth * 0.6, b + 0.05), p(u + 0.5, plinth * 0.6 + 2.1, b + 0.05), p(u - 0.5, plinth * 0.6 + 2.1, b + 0.05)], shade(C["door"], rng.uniform(0.6, 1.3)))
            m.box(p(u, plinth * 0.3 - 0.05, b + 0.55), (1.5, plinth * 0.6, 1.1), C["stone"], yaw=yaw, hold=0.8)
            self.lit.box(p(u, plinth * 0.6 + 2.35, b + 0.14), (0.16, 0.20, 0.16), (1.4, 0.85, 0.42), yaw=yaw, hold=0.0)
            for fi in range(5):
                self.lit.paint[-1 - fi] = [(col, 0.58, 0.0) for col, _g, _h in self.lit.paint[-1 - fi]]
        for du in dormer:
            u, w, h = du * a, 1.5, 1.35
            z0 = b * 0.62
            yb = eave + rise - slope * z0
            front = [p(u - w / 2, yb, z0), p(u + w / 2, yb, z0), p(u + w / 2, yb + h, z0), p(u, yb + h + 0.55, z0), p(u - w / 2, yb + h, z0)]
            m.face(front, colour)
            back = (rise - (yb + h - eave)) / -slope
            zb = b * (1 - (yb + h - eave) / rise)
            for e in (1, -1):
                m.face([p(u + e * w / 2, yb, z0), p(u + e * w / 2, yb + h, zb), p(u + e * w / 2, yb + h, z0)], shade(colour, 0.85))
                zt = b * (1 - (yb + h + 0.55 - eave) / rise)
                for mesh, up, col in ((m, 0.0, rc), (self.snow, 0.20, C["snow"])):
                    mesh.face([p(u + e * (w / 2 + 0.15), yb + h - 0.08 + up, z0 + 0.2), p(u + e * (w / 2 + 0.15), yb + h - 0.08 + up, zb), p(u, yb + h + 0.57 + up, zt), p(u, yb + h + 0.57 + up, z0 + 0.2)], col, 1.0 if up else 0.0)
            self.window(p, u, yb + h * 0.5, 0.85, 0.95, z0 + 0.0, level, self.order(0.6), warm)
        for k, (cu, cw) in enumerate(chimneys):
            top = eave + rise - slope * abs(cw) * b
            self.chimney(p(cu * a, top - 0.5, cw * b), rng.uniform(0.55, 0.9), rng.uniform(0.5, 0.7), 1.5 + slope * abs(cw) * b * 0.8, yaw, level, colour="r_brick" if rng.random() < 0.75 else "r_white",
                         smoke=smoke if k == 0 else 0.0)
            if level == 0:      # every roof here has a ladder and a bridge for the sweep
                for e in (-0.19, 0.19):
                    m.stick(p(cu * a + 0.9 + e, eave - slope * 0.1 + 0.34, b + 0.1), p(cu * a + 0.9 + e, eave + rise + 0.30, 0.05), 0.02, 0.02, C["t_tin"], 4)
                for r in range(int(b / 0.32)):
                    w = b - 0.32 * r
                    m.stick(p(cu * a + 0.71, eave + rise - slope * w + 0.32, w), p(cu * a + 1.09, eave + rise - slope * w + 0.32, w), 0.015, 0.015, C["t_tin"], 3)
        return p

    KINDS = {   # deep, eave, rise, walls to choose from, roofs to choose from
        "w": (7.6, 3.4, 2.7, "rroyghbn", ("t_tile", "t_tile", "t_tile_old", "t_tin")),
        "W": (8.6, 5.9, 2.9, "oyrghnp", ("t_tile", "t_tin", "t_tile_old")),
        "p": (9.6, 6.6, 3.0, "ypghnc", ("t_tile", "t_tin", "t_tile_old")),
        "P": (11.0, 9.4, 3.1, "yphck", ("t_tile_old", "t_tin", "t_tin_green")),
        "k": (10.5, 8.6, 2.0, "khcyd", ("t_tile_old", "t_grey")),
        "v": (8.2, 2.9, 1.9, "kbdhyr", ("t_tile_old", "t_grey", "t_tile")),
        "s": (5.0, 2.5, 1.4, "rrb", ("t_tile_old", "t_tin")),
    }

    def put(self, kind, x, z, yaw, wide, wall=None, **more):
        deep, eave, rise, walls, roofs = self.KINDS[kind]
        rng = self.rng
        keep = dict(eave=eave + rng.uniform(-0.25, 0.35), rise=rise * rng.uniform(0.9, 1.12), roof=rng.choice(roofs))
        keep["chimneys"] = ((rng.choice((-0.35, 0.05, 0.4)), rng.uniform(-0.15, 0.15)),) if kind != "s" else ()
        if kind in "Pk" or wide > 16:
            keep["chimneys"] = ((-0.45, 0.05), (0.5, -0.08))
        if kind in "WpP" and rng.random() < 0.3:
            keep["hip"] = 0.32
        if kind in "wW" and wide > 10 and rng.random() < 0.45 and turned(x, z)[1] < 175:
            keep["dormer"] = (0.0,)
        if kind == "s":
            keep.update(lit=0.0, gable=False, plinth=0.15, cols=1)
        keep["smoke"] = rng.uniform(0.6, 1.0) if kind in "wWv" and rng.random() < 0.20 else 0.0
        keep.update(more)
        return self.house(x, z, yaw, wide, keep.pop("deep", deep) * rng.uniform(0.95, 1.05), wall=WALLS[wall or rng.choice(walls)], **keep)

    def row(self, start, way, back, spec):
        """Houses along a street. `start` is the corner, `way` the direction one walks, `back` how far the fronts stand from the line
        (they look toward it). spec: "w12r W14 . s6 |9": kind, width and colour; a yard with a tree; so many metres of nothing."""
        x, z = start
        ux, uz = way
        for word in spec.split():
            if word == ".":
                self.tree(x + ux * 3.5 - uz * -back * 0.0 + self.rng.uniform(-1, 1), z + uz * 3.5, back, way)
                x, z = x + ux * 7.0, z + uz * 7.0
                continue
            kind = word[0]
            digits = "".join(ch for ch in word[1:] if ch.isdigit())
            wide = float(digits)
            if kind == "|":
                x, z = x + ux * wide, z + uz * wide
                continue
            wall = word[1 + len(digits):] or None
            deep = self.KINDS[kind][0]
            nx, nz = -uz, ux                        # to the right hand of the way
            side = math.copysign(1, back)
            off = back + side * (deep / 2 + self.rng.uniform(-0.3, 1.2))
            cx, cz = x + ux * wide / 2 + nx * off, z + uz * wide / 2 + nz * off
            yaw = math.degrees(math.atan2(-side * nx, -side * nz))
            _deep, eave, rise = self.KINDS[kind][:3]
            turn = yaw + self.rng.uniform(-1.0, 1.0)
            if not in_the_way(cx, cz, ground_at(cx, cz) + eave + rise + 0.9, wide / 2 + 1.0):       # there is a garden instead
                self.put(kind, cx, cz, turn, wide - 0.6, wall)
            x, z = x + ux * wide, z + uz * wide
            if self.rng.random() < 0.6 and kind in "wWv":
                x, z = x + ux * 3.0, z + uz * 3.0

    # ---------------------------------------------------------------- what grows

    def is_free(self, x, z, r):
        return all(math.hypot(x - hx, z - hz) > hr + r for hx, hz, hr in self.placed)

    def tree(self, x, z, back=0.0, way=(1, 0)):
        nx, nz = -way[1], way[0]
        x, z = x + nx * back * 1.8, z + nz * back * 1.8
        if self.is_free(x, z, 1.0):
            self.birch(x, z, self.rng.uniform(7, 11)) if self.rng.random() < 0.55 else self.fir(x, z, self.rng.uniform(6, 11))

    def birch(self, x, z, height, seed=None, depth=None):
        """Bare, and white with rime on every twig."""
        y = ground_at(x, z)
        far = turned(x, z)[1]
        if in_the_way(x, z, y + height, 2.0):
            return
        seed = seed or self.rng.randint(1, 9999)
        depth = depth or (4 if far < 60 else (3 if far < 150 else 2))
        first = len(self.trees.paint)
        bare_tree(self.trees, (x, y - 0.1, z), (self.rng.uniform(-0.06, 0.06), 1.0, self.rng.uniform(-0.06, 0.06)), height * 0.30, 0.016 * height, depth, seed, bend=0.30,
                  least=0.012 if far < 60 else 0.03)
        for i in range(first, len(self.trees.paint)):
            points = [self.trees.verts[k] for k in self.trees.faces[i]]
            up = (sum(q[1] for q in points) / len(points) - y) / height
            tone = mix(C["bark"], C["r_frost"], 0.18 + 0.72 * step(0.25, 0.8, up))
            self.trees.paint[i] = [(tone, 0.0, 0.0) for _ in self.trees.paint[i]]

    def fir(self, x, z, height, wide=None):
        """A spruce from a distance: ragged skirts, one over the other, with the snow on them."""
        rng = self.rng
        y = ground_at(x, z)
        if in_the_way(x, z, y + height, 1.5):
            return
        far = turned(x, z)[1]
        wide = wide or height * rng.uniform(0.17, 0.24)
        if far < 48:
            spruce(self.trees, x, y, z, height, wide * 1.05, rng.randint(1, 9999), thin=0.86, lean=rng.uniform(-0.015, 0.015), snow=0.78)
            return
        sides = 11 if far < 80 else (8 if far < 200 else 6)
        skirts = int(5 + height * 0.45) if far < 200 else 5
        m = self.trees
        m.stick((x, y - 0.1, z), (x, y + height * 0.2, z), 0.02 * height, 0.015 * height, C["bark"], 5)
        tone = shade(C["spruce"], rng.uniform(0.75, 1.1))
        for k in range(skirts):
            t0 = 0.06 + 0.90 * k / skirts
            t1 = min(1.0, t0 + 1.75 / skirts)
            r = wide * (1 - t0) ** 0.85
            turn = rng.uniform(0, 6)
            tip = (x + rng.uniform(-0.05, 0.05), y + height * t1, z)
            ring = []
            for i in range(sides * 2):
                a = turn + math.pi * i / sides
                rr = r * (rng.uniform(0.85, 1.15) if i % 2 == 0 else rng.uniform(0.50, 0.66))
                ring.append((x + rr * math.cos(a), y + height * t0 - (0.10 * r if i % 2 == 0 else -0.06 * r) * 1.6, z + rr * math.sin(a)))
            for i in range(sides * 2):
                p, q = ring[i], ring[(i + 1) % (sides * 2)]
                # The snow lies out on the boughs. Under the next ones it is dark.
                hold = rng.uniform(0.30, 0.62)
                m.face([q, p, tip], [shade(tone, 0.9), shade(tone, 0.9), shade(tone, 0.35)], [hold, hold, -0.45])

    def hedge_row(self, x0, z0, x1, z1, high=1.2):
        y0, y1 = ground_at(x0, z0), ground_at(x1, z1)
        n = max(2, int(math.hypot(x1 - x0, z1 - z0) / 1.5))
        ux, uz = (x1 - x0), (z1 - z0)
        long = math.hypot(ux, uz)
        nx, nz = -uz / long * 0.4, ux / long * 0.4
        for mesh, lift, colour, hold in ((self.trees, 0.0, C["hedge_in"], 0.0), (self.snow, 0.14, C["snow"], 1.0)):
            rows = []
            for k, v in ((-1.0, 0.0), (-1.0, 0.9), (0.0, 1.0), (1.0, 0.9), (1.0, 0.0)):
                if lift and v == 0.0:
                    v = 0.82
                rows.append([(lerp(x0, x1, i / n) + nx * k, lerp(y0, y1, i / n) + v * high * (0.85 + 0.3 * noise(i * 0.7, x0, 8)) + lift * (v > 0.85), lerp(z0, z1, i / n) + nz * k) for i in range(n + 1)])
            mesh.grid(rows, lambda j, i: (colour, 0.0, hold))

    def path(self, points, wide=0.75, joins=()):
        """Shovelled by hand: a trench with a low bank on each side, not quite straight. Gone with the snow. Where two meet there is no bank."""
        line = []
        ends = [points[0]] + list(points) + [points[-1]]
        for a, b, c, d in zip(ends[:-3], ends[1:-2], ends[2:-1], ends[3:]):
            n = max(3, int(math.hypot(c[0] - b[0], c[1] - b[1]) / 0.36))
            for k in range(n):      # nobody turns a corner with a ruler
                t = k / n
                line.append(tuple(0.5 * (2 * b[i] + (c[i] - a[i]) * t + (2 * a[i] - 5 * b[i] + 4 * c[i] - d[i]) * t * t + (3 * b[i] - a[i] - 3 * c[i] + d[i]) * t ** 3) for i in (0, 1)))
        line.append(points[-1])
        across = ((-1.15, 0.0), (-0.85, 0.09), (-0.58, 0.12), (-0.44, 0.02), (0.0, 0.015), (0.44, 0.02), (0.58, 0.12), (0.85, 0.09), (1.15, 0.0))
        rows = []
        for i, (x, z) in enumerate(line):
            (x0, z0), (x1, z1) = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]
            long = math.hypot(x1 - x0, z1 - z0)
            nx, nz = -(z1 - z0) / long, (x1 - x0) / long
            off = 0.22 * (noise(x * 0.7, z * 0.7, 23) - 0.5) + 0.07 * (noise(x * 2.9, z * 2.9, 25) - 0.5)
            row = []
            for k, h in across:
                u = k * wide * 1.25 + off
                px, pz = x + nx * u, z + nz * u
                if h > 0.05:
                    h *= min([1.0] + [step(0.45, 1.5, math.hypot(px - jx, pz - jz)) for jx, jz in joins])
                    h *= 0.45 + 0.85 * noise(px * 1.1, pz * 1.1, 24) + 0.35 * noise(px * 3.7, pz * 3.7, 26)
                row.append((px, ground_at(px, pz) + 0.035 + h, pz))
            rows.append(row[::-1])
        packed = shade(mix(C["snow"], C["r_road"], 0.8), 0.78)
        first = len(self.snow.faces)
        self.snow.grid(rows, lambda j, i: (packed if 3 <= i <= 5 else C["snow"], 0.0, 1.0))
        self.snow.open_ground.append((first, len(self.snow.faces)))

    def steps(self, points):
        """Where somebody has gone across in deep snow, one foot after the other."""
        rng = self.rng
        side = 1
        first = len(self.snow.faces)
        for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
            long = math.hypot(bx - ax, bz - az)
            ux, uz = (bx - ax) / long, (bz - az) / long
            t = 0.0
            while t < long:
                x, z = ax + ux * t - uz * side * 0.14 + rng.uniform(-0.05, 0.05), az + uz * t + ux * side * 0.14 + rng.uniform(-0.05, 0.05)
                y = ground_at(x, z) + 0.045
                a, b = 0.19, 0.075
                self.snow.face([(x + ux * a - uz * b, y, z + uz * a + ux * b), (x + ux * a + uz * b, y, z + uz * a - ux * b), (x - ux * a + uz * b, y, z - uz * a - ux * b), (x - ux * a - uz * b, y, z - uz * a + ux * b)],
                               shade(C["snow"], rng.uniform(0.36, 0.55)), 1.0)
                side = -side
                t += rng.uniform(0.50, 0.70)
        self.snow.open_ground.append((first, len(self.snow.faces)))

    def lantern(self, x, z, order):
        """Snowballs in a heap with a candle in the middle. The children have made it."""
        rng = self.rng
        y = ground_at(x, z) + 0.05
        for level, (count, r) in enumerate(((9, 0.34), (7, 0.25), (5, 0.16), (1, 0.0))):
            for k in range(count):
                a = 2 * math.pi * (k + 0.5 * (level % 2)) / count + rng.uniform(-0.05, 0.05)
                c = (x + r * math.cos(a), y + 0.09 + 0.145 * level, z + r * math.sin(a))
                s = rng.uniform(0.105, 0.120)
                for sx in (1, -1):
                    for sy in (1, -1):
                        for sz in (1, -1):
                            tri = [(c[0] + sx * s, c[1], c[2]), (c[0], c[1] + sy * s, c[2]), (c[0], c[1], c[2] + sz * s)]
                            self.snow.face(tri if sx * sy * sz > 0 else tri[::-1], C["snow"], 1.0)
        for k in range(8):
            a, b = math.pi / 4 * k, math.pi / 4 * (k + 1)
            self.lit.face([(x + 0.30 * math.cos(b), y, z + 0.30 * math.sin(b)), (x + 0.30 * math.cos(a), y, z + 0.30 * math.sin(a)), (x, y + 0.50, z)], [(1.5, 0.62, 0.16), (1.5, 0.62, 0.16), (2.0, 1.1, 0.40)], 5.0, order)
        self.lamps.append((x, y + 0.7, z, 0.07))

    def fence(self, x0, z0, x1, z1, high=1.15, colour="r_red", rails=1):
        """Laths on two rails, with a post every other metre and snow on what is wide enough to hold it."""
        rng, m = self.rng, self.body
        long = math.hypot(x1 - x0, z1 - z0)
        ux, uz = (x1 - x0) / long, (z1 - z0) / long
        yaw = math.degrees(math.atan2(-uz, ux))
        nx, nz = -uz, ux

        def g(t):
            return ground_at(x0 + ux * t, z0 + uz * t)
        t, lean = 0.0, 0.0
        while t < long:
            lean = 0.8 * lean + rng.uniform(-0.012, 0.012)
            if rng.random() > 0.03:          # one is always missing
                h, w = high * rng.uniform(0.95, 1.03), 0.085
                y = g(t)
                a, b = (x0 + ux * t + nx * 0.03, z0 + uz * t + nz * 0.03), (x0 + ux * (t + w) + nx * 0.03, z0 + uz * (t + w) + nz * 0.03)
                tone = shade(C[colour], rng.uniform(0.75, 1.1))
                m.face([(a[0], y + 0.05, a[1]), (b[0], y + 0.05, b[1]), (b[0] + ux * lean, y + h - 0.05, b[1] + uz * lean), ((a[0] + b[0]) / 2 + ux * lean, y + h, (a[1] + b[1]) / 2 + uz * lean), (a[0] + ux * lean, y + h - 0.05, a[1] + uz * lean)], tone)
            t += 0.135
        for y in (0.28, high - 0.25):
            mid = (x0 + ux * long / 2, g(long / 2) + y, z0 + uz * long / 2)
            m.box(mid, (long, 0.07, 0.035), shade(C[colour], 0.7), yaw=yaw)
            self.snow.box((mid[0], mid[1] + 0.055, mid[2]), (long, 0.05, 0.06), C["snow"], yaw=yaw, hold=1.0)
        n = max(1, int(round(long / 2.1)))
        for k in range(n + 1):
            t = long * k / n
            at = (x0 + ux * t - nx * 0.05, g(t) + high / 2 + 0.02, z0 + uz * t - nz * 0.05)
            m.box(at, (0.10, high + 0.1, 0.10), shade(C[colour], 0.65), yaw=yaw)
            h = rng.uniform(0.09, 0.17)
            self.snow.box((at[0], at[1] + high / 2 + 0.05 + h / 2, at[2]), (0.135, h, 0.135), C["snow"], yaw=yaw, hold=1.0)

    def lamp(self, x, z, arm, high=6.2, strength=1.0, order=0.66, post=True):
        """A street lamp. `arm` is which way it hangs out over the street."""
        y = ground_at(x, z)
        ax, az = arm
        head = (x + ax * 1.3, y + high, z + az * 1.3)
        if post:
            self.body.stick((x, y, z), (x, y + high, z), 0.075, 0.05, C["zinc"], 6)
            self.body.stick((x, y + high, z), add(head, (0, 0.10, 0)), 0.035, 0.03, C["zinc"], 5)
            self.body.box(add(head, (0, 0.12, 0)), (0.62 if ax else 0.30, 0.12, 0.62 if az else 0.30), C["t_grey"], hold=0.9)
        w = 0.24 if turned(x, z)[1] < 120 else 0.34
        self.lit.box(add(head, (0, 0.02, 0)), (w, 0.10, w), (2.0, 0.98, 0.32), hold=3.0, bottom=True)
        for i in range(6):
            self.lit.paint[-1 - i] = [(col, order, 3.0) for col, _g, _h in self.lit.paint[-1 - i]]
        self.lamps.append((head[0], head[1] - 0.15, head[2], strength))

    # ---------------------------------------------------------------- the map

    def square(self):
        """What the window of the office looks at, from above: the house across, the tree, the bench, the box of grit."""
        m, z0, base = self.body, 19.48, GROUND + 0.16
        wide, deep, eave, rise = 22.0, 7.2, 6.55, 2.35
        x = 0.5

        def p(u, v, w):
            return (x - u, base + v, z0 + deep / 2 - w)
        b = deep / 2
        self.placed.append((x, z0 + b, 11.6))
        wall, tile = kit.srgb("#8F9187"), C["t_tile"]
        for side in (1, -1):
            for n, half, w in ((9, wide / 2, b), (3, b, wide / 2)):
                rows = []
                for j in range(5):
                    row = []
                    for i in range(n + 1):
                        u = side * (-half + 2 * half * i / n)
                        row.append(p(u, eave * j / 4, side * w) if n == 9 else p(side * w, eave * j / 4, -u))
                    rows.append(row)
                m.grid(rows, lambda j, i: (shade(wall, 0.86 + 0.2 * noise(i * 1.7, j * 0.5, 31)), 0.0, 0.0), smooth=False)
            m.face([p(side * wide / 2, eave, side * b), p(side * wide / 2, eave, -side * b), p(side * wide / 2, eave + rise, 0)], shade(wall, 0.95))
        for w, y, h, out in ((b, 0.05, 0.55, 0.05), (b, 3.18, 0.10, 0.07), (b, eave + 0.02, 0.16, 0.22)):
            m.box(p(0, y + h / 2 - 0.05, w), (wide + 0.1, h, out * 2), shade(wall, 1.12) if y > 1 else C["stone"], yaw=180, bottom=True, hold=0.4)
        slope, over = rise / b, 0.42
        for side in (1, -1):
            quad = [p(-side * (wide / 2 + 0.25), eave - slope * over, side * (b + over)), p(side * (wide / 2 + 0.25), eave - slope * over, side * (b + over)), p(side * (wide / 2 + 0.25), eave + rise, 0), p(-side * (wide / 2 + 0.25), eave + rise, 0)]
            rows = [[mix(mix(quad[0], quad[1], i / 26), mix(quad[3], quad[2], i / 26), j / 6) for i in range(27)] for j in range(7)]
            m.grid(rows, lambda j, i: (shade(tile, 0.62 + 0.45 * noise(i * 1.3, j * 2, 42)), 0.7, 0.0), smooth=False)
            m.stick(quad[0], quad[1], 0.07, 0.07, C["zinc"], 6)
        self.roof_snow(p, wide / 2, b, eave, rise, over, 0.0, 0.27, 40, 0)
        for cu, w, smoke in ((6.9, 0.75, 0.9), (-4.4, 1.05, 0.0)):
            self.chimney(p(cu, eave + rise - 0.6, 0.9), w, 0.6, 1.75, 180, 0, smoke=smoke)
            for e in (-0.19, 0.19):
                m.stick(p(cu - 1.3 + e, eave - 0.1, b + 0.1), p(cu - 1.3 + e, eave + rise + 0.32, 0.05), 0.02, 0.02, C["t_tin"], 4)
            for r in range(11):
                w = b - 0.33 * r
                m.stick(p(cu - 1.49, eave + rise - slope * w + 0.34, w), p(cu - 1.11, eave + rise - slope * w + 0.34, w), 0.015, 0.015, C["t_tin"], 3)
        # Upstairs, as in make_outside_square.py: somebody at home behind one, and the television behind another.
        for wx, w in ((-9.2, 1.0), (-7.1, 1.45), (-4.7, 1.45), (-2.2, 1.0), (0.35, 1.45), (2.45, 0.65), (5.0, 1.45), (7.4, 1.45), (9.9, 1.0)):
            order = {-4.7: 0.10, 7.4: 0.30, 0.35: 0.52, -9.2: 0.71}.get(wx, 2.0)
            self.window(p, x - wx, 4.55, w, 1.30, b, 0, order, BLUE if wx == 7.4 else WARM[0], star=wx == 0.35, candles=wx in (-4.7, -9.2), kind=1.0 if wx == 7.4 else 0.0, bars=True)
        for wx, w in ((-6.9, 3.1), (-2.75, 2.2)):
            self.window(p, x - wx, 1.62, w, 1.75, b, 1, 2.0, trim="r_brown")
        for wx in (5.6, 8.5):
            self.window(p, x - wx, 1.62, 1.45, 1.50, b, 0, 0.47 if wx == 8.5 else 2.0, WARM[2], candles=wx == 8.5)
        for k in range(8):
            self.window(p, x - (-9.0 + 2.6 * k), 4.55, 1.05, 1.3, -b, 1, self.order(0.4))
        m.face([p(0.95 - 0.52, 0.1, b + 0.06), p(0.95 + 0.52, 0.1, b + 0.06), p(0.95 + 0.52, 2.2, b + 0.06), p(0.95 - 0.52, 2.2, b + 0.06)], kit.srgb("#4F2F1D"))
        m.box(p(6.9 + 0.5, 2.72, b + 0.13), (3.4, 0.20, 0.24), kit.srgb("#6B3A30"), bottom=True, hold=0.6)
        # The square. One line of footprints goes from the door to the bench and on: somebody has a dog.
        self.birch(-5.2, 16.5, 8.5, seed=11, depth=5)
        for dz, y in ((0.0, 0.42), (0.13, 0.43), (0.26, 0.42), (0.40, 0.72)):
            m.box((-2.7, GROUND + 0.02 + y, 15.62 + dz), (1.75, 0.04, 0.11), C["wood_old"], yaw=1.5, bottom=True)
        self.snow.box((-2.7, GROUND + 0.54, 15.76), (1.70, 0.16, 0.40), C["snow"], yaw=1.5, hold=1.0, lean=(0.03, 0.02))
        for bx in (-3.4, -2.0):
            m.box((bx, GROUND + 0.22, 15.76), (0.07, 0.42, 0.40), C["stone"])
        m.box((-0.6, GROUND + 0.34, 15.03), (0.95, 0.60, 0.60), C["ochre"], yaw=-5)
        self.snow.box((-0.6, GROUND + 0.71, 15.03), (0.98, 0.15, 0.62), C["snow"], yaw=-5, hold=1.0, lean=(0.0, 0.04))

    def car(self, x, z, yaw, colour, fresh=False):
        """An estate that has stood there since yesterday. The windscreen has been scraped."""
        m, y = self.body, GROUND + 0.02
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

        def p(u, v, w):
            return (x + c * u + s * w, y + v, z - s * u + c * w)
        side = [(-2.32, 0.42), (-2.34, 0.78), (-2.20, 0.96), (-0.95, 1.0), (2.25, 0.98), (2.33, 0.80), (2.33, 0.42)]
        cabin = [(-0.98, 0.99), (-0.38, 1.40), (1.85, 1.42), (2.22, 0.98)]
        half, top = 0.86, 0.66
        for e in (1, -1):
            m.face([p(u, v, e * half) for u, v in side], shade(colour, 0.9), 0.0, 1.0)
            pts = [p(cabin[0][0], cabin[0][1], e * (half - 0.05)), p(cabin[1][0], cabin[1][1], e * top), p(cabin[2][0], cabin[2][1], e * top), p(cabin[3][0], cabin[3][1], e * (half - 0.05))]
            m.face(pts, C["glass"], 0.0, 1.0)
            for u in (0.42, 1.38):
                m.face([p(u - 0.04, 0.99, e * (half - 0.040)), p(u + 0.04, 0.99, e * (half - 0.040)), p(u + 0.04, 1.40, e * (top + 0.012)), p(u - 0.04, 1.40, e * (top + 0.012))], colour)
            for u in (-1.42, 1.32):
                m.stick(p(u, 0.31, e * (half - 0.18)), p(u, 0.31, e * (half + 0.012)), 0.31, 0.31, C["rubber"], 12)
                m.face([p(u + 0.30 * math.cos(k * 0.5236), 0.31 + 0.30 * math.sin(k * 0.5236), e * (half + 0.014)) for k in range(12)], shade(C["rubber"], 1.6))
                m.face([p(u + 0.17 * math.cos(k * 0.785), 0.31 + 0.17 * math.sin(k * 0.785), e * (half + 0.018)) for k in range(8)], C["zinc"])
            m.box(p(-0.72, 1.02, e * (half + 0.09)), (0.12, 0.13, 0.16), shade(colour, 0.7), yaw=yaw)
        ring = side
        for (u0, v0), (u1, v1) in zip(ring[:-1], ring[1:]):
            m.face([p(u0, v0, -half), p(u0, v0, half), p(u1, v1, half), p(u1, v1, -half)], shade(colour, 1.0), 0.0, 1.0)
        for k, (q0, q1) in enumerate(zip(cabin[:-1], cabin[1:])):
            w0, w1 = (half - 0.05 if q0[1] < 1.1 else top), (half - 0.05 if q1[1] < 1.1 else top)
            m.face([p(*q0, -w0), p(*q0, w0), p(*q1, w1), p(*q1, -w1)], C["glass"] if k != 1 else colour, 0.0, 1.0)
        for e in (1, -1):
            m.box(p(-2.33, 0.68, e * 0.62), (0.05, 0.16, 0.30), C["r_trim"], yaw=yaw)
            m.box(p(2.33, 0.78, e * 0.70), (0.04, 0.30, 0.18), kit.srgb("#7A1F18"), yaw=yaw)
        def quilt(outline, lift, crown):
            cx, cz = sum(q[0] for q in outline) / len(outline), sum(q[2] for q in outline) / len(outline)
            cy = sum(q[1] for q in outline) / len(outline)
            n = len(outline)
            for i in range(n):
                a0, a1 = outline[i], outline[(i + 1) % n]
                b0, b1 = [mix(add(q, (0, lift, 0)), (cx, cy + lift, cz), 0.12) for q in (a0, a1)]
                self.snow.face([a0, a1, b1, b0], C["snow"], 1.0)
                self.snow.face([b0, b1, (cx, cy + crown, cz)], C["snow"], 1.0)
        quilt([p(-0.36, 1.41, 0.64), p(0.7, 1.43, 0.66), p(1.86, 1.43, 0.64), p(1.86, 1.43, -0.64), p(0.7, 1.43, -0.66), p(-0.36, 1.41, -0.64)][::-1], 0.13, 0.17)
        quilt([p(-2.18, 0.97, 0.74), p(-1.15, 1.01, 0.78), p(-1.15, 1.01, -0.70), p(-2.18, 0.97, -0.74)][::-1], 0.10, 0.13)

    def streets(self):
        """Packed snow with the wheels in it, heaps where the plough has been, and pavements somebody has shovelled."""
        m = self.body

        def road(points, wide, name, fine=2.4, heaps=True, walk=1.8, last=1e9):
            total = 0.0
            line = [points[0]]
            for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
                n = max(1, int(math.hypot(bx - ax, bz - az) / (fine if turned((ax + bx) / 2, (az + bz) / 2)[1] < 160 else fine * 2.5)))
                line += [(lerp(ax, bx, k / n), lerp(az, bz, k / n)) for k in range(1, n + 1)]
            h = wide / 2
            across = [-h - walk - 0.8, -h - walk, -h - 0.55, -h - 0.15, -h + 0.45, -h * 0.60, -h * 0.42, -h * 0.22, 0.0, h * 0.22, h * 0.42, h * 0.60, h - 0.45, h + 0.15, h + 0.55, h + walk, h + walk + 0.8]
            rows, info = [], []
            for i, (x, z) in enumerate(line):
                x0, z0 = line[max(0, i - 1)]
                x1, z1 = line[min(len(line) - 1, i + 1)]
                long = math.hypot(x1 - x0, z1 - z0)
                nx, nz = -(z1 - z0) / long, (x1 - x0) / long
                row = []
                for u in across:
                    a = abs(u)
                    y = 0.05
                    if a < h:
                        y = 0.03 - 0.028 * (math.exp(-((a - h * 0.42) / 0.22) ** 2)) + 0.012 * noise(x * 0.6 + u, z * 0.6, 3)
                    if heaps and h - 0.2 < a < h + 0.3:
                        y = 0.32 + 0.55 * noise(x * 0.31 + 7 * math.copysign(1, u), z * 0.31, 9) * noise(x * 0.09, z * 0.09, 12)
                    if a >= h + walk + 0.7:
                        y = 0.14
                    px, pz = x + nx * u, z + nz * u
                    row.append((px, ground_at(px, pz) + y + 0.02, pz))
                rows.append(row)
            worn = C["r_road"]

            def paint(j, i):
                a, u = abs(across[i]), across[i]
                x, z = line[j]
                if a < h - 0.3:
                    wheel = math.exp(-((a - h * 0.42) / 0.30) ** 2)
                    return shade(worn, 0.92 - 0.26 * wheel + 0.14 * noise(x * 0.5 + u, z * 0.5, 4)), 0.98, 0.0
                if a < h + 0.4:
                    return mix(C["snow"], worn, 0.18 + 0.2 * noise(x, z + u, 6)), 0.3, 1.0
                return mix(C["snow"], worn, 0.45), 0.6, 0.35
            m.grid([r[::-1] for r in rows][::1], lambda j, i: paint(j, len(across) - 1 - i))
        # Storgatan, seen all the way from the hill in the west to the works in the east.
        road([(170, 10.6), (60, 10.6), (20, 10.6), (-20, 10.6), (-60, 10.6), (-120, 11.5), (-185, 15), (-250, 24), (-330, 44), (-420, 74), (-470, 96)], 7.4, "Storgatan", fine=1.8)
        road([(-33, -160), (-33, -50), (-33, 4.0)], 6.4, "Kyrkogatan norr")
        road([(-41, 17), (-41, 60), (-44, 130), (-50, 230)], 6.4, "Kyrkogatan")
        road([(150, -50), (40, -50), (-30, -50), (-110, -51), (-200, -48), (-300, -40)], 6.6, "Skolgatan")
        road([(120, -108), (0, -108), (-110, -109), (-210, -104)], 6.0, "Norra")
        road([(56, 17), (56, 70), (58, 150)], 6.0, "Badhusgatan")
        road([(150, 78), (56, 78), (-41, 78), (-110, 82), (-165, 92)], 6.2, "Soedra")
        road([(-120, 7), (-120, -51), (-122, -109)], 5.6, "Smala")
        road([(-122, 17), (-124, 82)], 5.6, "Smala soeder")
        road([(-250, 20), (-262, -30), (-300, -90)], 5.6, "Backen")
        road([(-250, 28), (-268, 90), (-300, 150)], 5.6, "Backen soeder", heaps=False)
        road([(-330, 48), (-350, 110), (-400, 170)], 5.4, "Uppe", heaps=False)
        road([(-420, 78), (-440, 122), (-452, 140), (-470, 170)], 5.0, "Hans gata", fine=3.0, heaps=False)
        # The square itself: gravel under the snow, and trodden ways across it.
        xs = [-16 + 1.05 * k for k in range(31)]
        zs = [14.9 + 0.66 * k for k in range(8)]

        def trodden(x, z):
            a = abs((z - 15.0) - 0.55 * (x + 1.0)) / 1.14
            b = abs((z - 17.4) + 0.05 * (x - 4))
            return max(math.exp(-(a / 0.35) ** 2), 0.8 * math.exp(-(b / 0.5) ** 2))
        m.grid([[(x, GROUND + 0.16 + 0.16 * (0.6 + 0.6 * noise(x * 0.6, z * 0.6, 14)) * (1 - 0.8 * trodden(x, z)), z) for x in xs] for z in zs][::-1],
               lambda j, i: (mix(C["snow"], C["r_road"], 0.55 * trodden(xs[i], zs[7 - j])), 0.0, 0.85 - 0.75 * trodden(xs[i], zs[7 - j])))

    def ground(self):
        """The land under it all, in rings round the roof."""
        m = self.body
        radii = [6, 14, 22, 30, 40, 52, 66, 84, 105, 130, 160, 195, 235, 280, 330, 390, 460, 540, 640, 780]
        n = 72
        rows = []
        for r in radii:
            rows.append([])
            for k in range(n + 1):
                a = math.radians(360 * k / n)
                x, z = EYE[0] - r * math.cos(a), EYE[2] + r * math.sin(a)
                rows[-1].append((x, ground_at(x, z) + 0.05 * noise(x * 0.2, z * 0.2, 21) - 0.02, z))

        def paint(j, i):
            x, _y, z = rows[j][i]
            return mix(C["r_yard"], C["grass"], noise(x * 0.05, z * 0.05, 17)), 0.2, 0.9
        first = len(m.faces)
        m.grid(rows, paint)
        m.open_ground = [(first, len(m.faces))]

    def houses(self):
        """Street by street. Wooden houses from before the works grew, plaster from when it did, and brick from the sixties."""
        # Storgatan, our side: the neighbour in the west, low, so that the street is seen past it. A gateway, then Kyrkogatan.
        self.house(-18.0, -0.6, 0.6, 11.4, 7.6, 3.5, 2.5, C["r_red"], roof="t_tile_old", level=0, cols=4, smoke=0.8, chimneys=((0.18, 0.05),), dormer=(), stars=0.4, candle=0.5, lit=0.75)
        self.house(-9.5 - 12.0, -17.0, 91, 7.0, 4.6, 2.4, 1.5, C["r_red"], roof="t_tin", level=0, cols=1, chimneys=(), lit=0.0, gable=False, plinth=0.1)
        self.row((-38.5, 6.0), (-1, 0), 1.0, "p14h w12r . W13o w10g s6 | 2 P15y w11r . W12p w13b . v12k w11r . v12 v11 . v13".replace("| 2", "|2"))
        self.house(17.2, -0.2, 0, 13.4, 9.2, 6.5, 3.0, C["r_yellow"], roof="t_tin", level=0, cols=5, chimneys=((-0.55, 0.1), (0.4, -0.1)), smoke=0.7)
        self.row((25.5, 6.0), (1, 0), -1.0, "W13g p15p |7 P16h p14c . k22k |4 k24c")
        # The square side.
        self.square()
        self.house(18.6, 25.0, 180, 13.0, 9.0, 7.0, 2.4, C["r_brick"], roof="t_tin", level=0, cols=5, hip=0.4, chimneys=((0.5, 0.1),))
        self.house(-20.0, 30.8, 172, 9.5, 7.5, 3.1, 2.3, C["r_ochre"], roof="t_tile", level=0, cols=3, smoke=1.0, chimneys=((0.3, 0.05),), stars=0.5, lit=0.9)
        self.house(-29.8, 25.6, 187, 9.0, 7.0, 3.1, 2.3, C["r_red"], roof="t_tile", level=0, cols=3, chimneys=((-0.3, 0.05),), candle=0.6, lit=0.8)
        self.row((26.5, 15.2), (1, 0), 3.0, "W12y w11r . |8 p15g W13o . w11 w12")
        self.row((-46.5, 15.6), (-1, 0), -3.0, "p14y w11r w12h . W12g w11b |8 w12o w11r . w12g w11y . w12r |6 v13 v12 . v12 v13 . v11")
        # Behind us: the yards, with the sheds that every house has.
        self.house(4.5, -19.5, 2, 9.5, 5.0, 2.7, 1.6, C["r_red"], roof="t_tile_old", level=0, cols=2, chimneys=(), lit=0.0, gable=False, plinth=0.1)
        self.house(-5.2, -24.0, 88, 8.0, 4.4, 2.5, 1.4, C["r_red"], roof="t_tin", level=0, cols=2, chimneys=(), lit=0.0, gable=False, plinth=0.1)
        self.house(19.5, -21.0, 271, 7.5, 4.8, 2.6, 1.5, C["r_brown"], roof="t_tile_old", level=0, cols=2, chimneys=(), lit=0.0, gable=False, plinth=0.1)
        # Skolgatan, both sides, and Norra behind it.
        self.row((-29.0, -45.8), (1, 0), 1.5, "w12r W13y . w11g p14o w12r . W13h w11 |5 p14 w12")
        self.row((-29.0, -54.4), (1, 0), -1.5, "p14g w12o . w11r W13p w12y . w12b p15h |6 w12 W12 .")
        self.row((-37.0, -45.8), (-1, 0), -1.5, "w12g w11r . W12h w12o . w11 |8 w12 v12 . v12 v13 . v12 v12")
        self.row((-37.0, -54.8), (-1, 0), 1.5, "W12p w12r w11y . w12 w12 |8 v12 . v13 v12 v12 . v13")
        self.row((-28.0, -103.5), (1, 0), 1.5, "w12 w11 . w12 W12 w11 . w12 |5 k24 k22")
        self.row((-28.0, -112.5), (1, 0), -1.5, "w12 . v12 v12 v13 . v12 v12 . v13 v12")
        self.row((-38.0, -104.0), (-1, 0), -1.5, "w12 w11 . w12 w12 . |8 v12 v13 . v12 v12")
        self.row((-38.0, -113.5), (-1, 0), 1.5, "v12 v12 . v13 v12 . |8 v12 v12 . v13")
        # Soedra: lower, so that the sun gets in under it.
        self.row((-46.0, 74.5), (-1, 0), 1.5, "w12r w11y . w12g w11r w12h . w11")
        self.row((-46.0, 82.0), (-1, 0), -1.5, "w12 w12 . w11 w12 . w12 w11")
        self.row((-35.0, 74.0), (1, 0), -1.5, "w12o w11r . W12y w12g w11 . w12r")
        self.row((-35.0, 82.0), (1, 0), 1.5, "w12 . w11 w12 w12 . w11 w12")
        self.row((62.0, 74.0), (1, 0), -1.5, "w12 w12 . W12 w11 . w12")
        self.row((62.0, 82.5), (1, 0), 1.5, "k22k k24h .")
        self.row((-45.5, 22.0), (0, 1), -4.0, "|14 w11h w12r . w11y")
        self.row((-36.5, 34.0), (0, 1), 4.0, "w11g w12o .")
        self.row((-116.5, -8.0), (0, -1), 1.5, "w11 w12 . w11")
        self.row((-125.0, 24.0), (0, 1), -1.5, "w11r w12y . w11")
        # Up the hill: villas from the seventies, and among the last of them the garage.
        self.row((-253.0, 32.0), (-0.2, 1.0), -2.0, "v12 v12 . v13 v12 . v12")
        self.row((-264.0, 30.0), (-0.2, 1.0), 2.5, "v12 . v13 v12 . v12")
        self.row((-256.0, 12.0), (-0.25, -1.0), 2.0, "v12 v13 . v12 v12")
        self.row((-268.0, 10.0), (-0.25, -1.0), -2.5, "v13 . v12 v12 . v12")
        self.row((-333.0, 54.0), (-0.32, 1.0), -2.0, "v12 . v12 v13 . v12")
        self.row((-345.0, 52.0), (-0.32, 1.0), 2.5, "v13 v12 . v12 v12")
        self.row((-340.0, 38.0), (-0.95, 0.31), 2.5, "v12 . v13 v12 . v12")
        self.row((-348.0, 62.0), (-0.95, 0.31), -3.0, "v12 v12 . v12")
        self.row((-404.0, 62.0), (-0.95, 0.31), 2.5, "v12 v13 . v12")

    def garage(self):
        """Where it all began: a villa from 1974, the garage beside it, and the street lamp that comes in through its window."""
        gx, gy, gz = GARAGE
        yaw = math.degrees(math.atan2(-AIM[0], -AIM[2])) + 9.0      # the door looks almost at us
        base = ground_at(gx, gz)
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

        def p(u, v, w):
            return (gx + c * u + s * (w - 3.2), base + v, gz - s * u + c * (w - 3.2))
        m = self.body
        self.placed.append((gx, gz, 6.0))
        for side, w in ((1, 3.0), (-1, -3.0)):
            m.face([p(-side * 1.95, 0, w), p(side * 1.95, 0, w), p(side * 1.95, 2.6, w), p(-side * 1.95, 2.6, w)], C["r_white"])
            m.face([p(side * 1.95, 0, side * 3.0), p(side * 1.95, 0, -side * 3.0), p(side * 1.95, 2.6, -side * 3.0), p(side * 1.95, 2.6, side * 3.0)], shade(C["r_white"], 0.95))
        m.box(p(0, 2.70, 0), (4.4, 0.18, 6.6), C["t_grey"], yaw=yaw, bottom=True)
        self.snow.box(p(0, 2.95, 0), (4.4, 0.34, 6.6), C["snow"], yaw=yaw, hold=1.0)
        m.face([p(-1.25, 0.02, 3.03), p(1.25, 0.02, 3.03), p(1.25, 2.12, 3.03), p(-1.25, 2.12, 3.03)], kit.srgb("#8E2B22"))
        for k in range(4):
            m.face([p(-1.25, 0.40 + 0.5 * k, 3.05), p(1.25, 0.40 + 0.5 * k, 3.05), p(1.25, 0.44 + 0.5 * k, 3.05), p(-1.25, 0.44 + 0.5 * k, 3.05)], shade(kit.srgb("#8E2B22"), 0.5))
        side = p(-7.6, 0, -1.0)
        self.house(side[0], side[2], yaw, 11.0, 8.0, 2.8, 1.7, C["r_brick"], roof="t_tile_old", level=1, cols=4, chimneys=((0.2, 0.0),), smoke=0.8, base=base, lit=0.9, candle=0.9)
        lamp = p(4.6, 0, 6.5)
        self.lamp(lamp[0], lamp[2], (0.0, -1.0), strength=1.6, order=0.60)
        return yaw

    def church(self):
        """Whitewashed, with a tower that is as old as the works and a spire of green copper."""
        x, z = CHURCH
        y = ground_at(x, z)
        yaw = 24.0
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

        def p(u, v, w):
            return (x + c * u + s * w, y + v, z - s * u + c * w)
        m, white = self.body, C["r_white"]
        self.placed.append((x, z, 24.0))
        half = 3.7
        levels = [0, 3, 6, 9, 12, 15, 18, 20.5]
        for k in range(4):
            a = math.pi / 2 * k

            def side(u, v, w, a=a):
                return p(-13 + math.cos(a) * u + math.sin(a) * w, v, -math.sin(a) * u + math.cos(a) * w)
            m.grid([[side(-half + 2 * half * i / 3, v, half) for i in range(4)] for v in levels], lambda j, i: (shade(white, 0.92 + 0.14 * noise(j * 1.3, i + k * 5, 50)), 0.0, 0.0), smooth=False)
            for v0, h, w in ((17.6, 2.4, 1.1), (11.5, 1.5, 0.7)):      # the sound holes, and a window
                arch = [(-w / 2, v0 - h / 2), (w / 2, v0 - h / 2), (w / 2, v0 + h / 4), (w * 0.3, v0 + h * 0.42), (0, v0 + h / 2), (-w * 0.3, v0 + h * 0.42), (-w / 2, v0 + h / 4)]
                m.face([side(u, v, half + 0.05) for u, v in arch], C["r_brown"])
            m.face([side(1.25 * math.cos(t), 14.6 + 1.25 * math.sin(t), half + 0.06) for t in [0.3927 * q for q in range(16)]], C["glass"])
            for hand, long in ((math.radians(62), 0.72), (math.radians(118), 1.05)):       # five minutes to three
                du, dv = math.cos(hand), math.sin(hand)
                m.face([side(-dv * 0.07, 14.6 + du * 0.07, half + 0.09), side(du * long, 14.6 + dv * long, half + 0.09), side(dv * 0.07, 14.6 - du * 0.07, half + 0.09)], C["ochre"])
            m.face([side(-half - 0.25, 20.4, half + 0.25), side(half + 0.25, 20.4, half + 0.25), side(half + 0.25, 20.9, half + 0.25), side(-half - 0.25, 20.9, half + 0.25)], shade(white, 0.9))
        # The hood: it swells, draws in to a lantern, and ends in a point with a ball and a cock on it.
        rows = []
        for r, v in ((4.35, 20.8), (4.0, 21.9), (3.1, 23.6), (1.9, 25.0), (1.35, 25.8), (1.30, 28.2), (1.65, 28.4), (1.25, 29.4), (0.55, 31.6), (0.22, 35.0), (0.05, 38.0)):
            rows.append([p(-13 + r * math.cos(math.pi / 4 * i + math.pi / 8), v, r * math.sin(math.pi / 4 * i + math.pi / 8)) for i in range(9)])
        m.grid(rows[::-1], lambda j, i: (shade(C["r_copper"], 0.8 + 0.35 * noise(j * 1.1, i * 2.0, 52)), 0.4, 0.16 + 0.16 * noise(i * 1.3, j * 0.7, 53)), smooth=False)
        m.stick(p(-13, 38, 0), p(-13, 39.6, 0), 0.06, 0.04, C["ochre"], 5)
        m.stick(p(-13, 38.2, 0), p(-13, 38.7, 0), 0.26, 0.26, C["ochre"], 8)
        m.box(p(-13.1, 39.7, 0), (0.9, 0.5, 0.06), C["ochre"], yaw=yaw, bottom=True)
        # The nave.
        self.house(p(4, 0, 0)[0], p(4, 0, 0)[2], yaw, 27.0, 12.5, 8.2, 6.4, C["r_white"], roof="t_tin", level=1, cols=5, storeys=1, chimneys=(), lit=1.0, warm=WARM[1], gable=False, high_window=3.6, stars=0.0, candle=0.0, over=0.3, base=y)
        for dx, dz, h in ((-30, 6, 13), (-24, 24, 12), (6, 24, 14), (24, 16, 12), (28, -10, 13), (-8, -22, 11), (14, -24, 12), (-34, -14, 14)):
            self.birch(x + dx, z + dz, h, depth=3)
        for k in range(26):
            wx, wz = p(-27 + 2.2 * k, 0, 17.0)[0], p(-27 + 2.2 * k, 0, 17.0)[2]
            m.box((wx, ground_at(wx, wz) + 0.5, wz), (2.2, 1.0, 0.5), shade(C["stone"], self.rng.uniform(0.8, 1.1)), yaw=yaw)
            self.snow.box((wx, ground_at(wx, wz) + 1.10, wz), (2.2, 0.2, 0.56), C["snow"], yaw=yaw, hold=1.0)

    def works(self):
        """The works in the east: saw-tooth roofs, a chimney of brick that can be seen from everywhere, and steam."""
        m = self.body
        for k, (x, z) in enumerate(((210, -30), (210, -6), (212, 20))):
            for j in range(5):
                x0 = x + 11 * j
                y = ground_at(x0, z)
                m.box((x0 + 5.5, y + 4.5, z), (11, 9, 23), shade(C["r_brick_dark"], 0.9 + 0.05 * j), foot=0.85)
                m.face([(x0, y + 9, z + 11.5), (x0 + 11, y + 9, z + 11.5), (x0, y + 13, z + 11.5)], C["r_brick_dark"])
                m.face([(x0, y + 9, z - 11.5), (x0, y + 13, z - 11.5), (x0 + 11, y + 9, z - 11.5)], C["r_brick_dark"])
                self.snow.face([(x0, y + 13.1, z + 11.6), (x0 + 11, y + 9.1, z + 11.6), (x0 + 11, y + 9.1, z - 11.6), (x0, y + 13.1, z - 11.6)], C["snow"], 1.0)
                for q in range(4):
                    a, b = z - 10 + 5.2 * q, z - 10 + 5.2 * q + 4.4
                    self.lit.face([(x0 - 0.05, y + 9.5, a), (x0 - 0.05, y + 9.5, b), (x0 - 0.05, y + 12.6, b), (x0 - 0.05, y + 12.6, a)], shade((0.70, 0.74, 0.52), 0.55), 2.0, 0.36 + 0.02 * (k * 4 + q) if (k + j + q) % 3 else 2.0)
        x, z = 236.0, -52.0
        y = ground_at(x, z)
        rows = [[(x + lerp(2.6, 1.5, v / 52) * math.cos(math.pi / 6 * i), y + v, z + lerp(2.6, 1.5, v / 52) * math.sin(math.pi / 6 * i)) for i in range(13)] for v in (0, 9, 18, 27, 36, 45, 50, 52)]
        m.grid(rows[::-1], lambda j, i: (shade(C["r_brick"], 0.9 + 0.2 * noise(i, j * 2.0, 71)), 0.0, 0.0))
        for v in (50.4, 45.0):
            m.stick((x, y + v, z), (x, y + v + 0.6, z), 1.95, 1.95, C["r_concrete"], 12)
        self.pipes.append((x, y + 52, z, 5.5))
        # The water tower stands on its height in the north, like a mushroom of concrete.
        x, z = -118.0, -330.0
        y = ground_at(x, z)
        rows = [[(x + r * math.cos(math.pi / 8 * i), y + v, z + r * math.sin(math.pi / 8 * i)) for i in range(17)] for r, v in ((2.6, 0), (2.4, 14), (3.0, 21), (9.5, 27.5), (11.0, 29.0), (11.0, 31.0), (9.0, 32.4), (0.1, 33.4))]
        m.grid(rows[::-1], lambda j, i: (shade(C["r_concrete"], 0.95 + 0.1 * noise(i, j, 72)), 0.0, 0.6 if j < 2 else 0.0))
        self.lit.box((x, y + 34.4, z), (0.5, 0.6, 0.5), (1.6, 0.08, 0.04), hold=0.0, bottom=True)
        for i in range(6):
            self.lit.paint[-1 - i] = [(col, 0.55, 0.0) for col, _g, _h in self.lit.paint[-1 - i]]
        self.placed.append((-118.0, -330.0, 14.0))

    def rink(self):
        """The ice behind Storgatan that the caretaker of the school waters at night. Somebody is always there until the lamps go out."""
        m, rng = self.body, self.rng
        cx, cz = RINK
        a, b, r = 17.5, 8.6, 4.0
        y = ground_at(cx, cz) + 0.10
        for k in range(-2, 3):
            self.placed.append((cx + k * 8.5, cz, 12.0))
        ring = []
        for sx, sz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for k in range(6):
                t = math.radians(start + 18 * k)
                ring.append((cx + sx * (a - r) + r * math.cos(t), cz + sz * (b - r) + r * math.sin(t)))
        # Under the ice is a gravel pitch.
        m.face([(x, y - 0.03, z) for x, z in ring[::-1]], shade(C["r_yard"], 1.1))
        ice = kit.srgb("#9DB0BA")
        nx, nz = 14, 7
        first = len(self.snow.faces)
        for i in range(nx):
            for j in range(nz):
                quad = []
                for u, v in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)):
                    px, pz = -a + 2 * a * u / nx, -b + 2 * b * v / nz
                    ex, ez = max(0.0, abs(px) - (a - r)), max(0.0, abs(pz) - (b - r))
                    d = math.hypot(ex, ez)
                    if d > r:
                        px, pz = math.copysign(a - r + ex * r / d, px), math.copysign(b - r + ez * r / d, pz)
                    quad.append((cx + px, y, cz + pz))
                # Scraped in long strokes, with the shavings left between them.
                self.snow.face(quad, shade(mix(ice, C["snow"], 0.42 * noise(i * 0.6, j * 2.3, 57)), 0.92), 1.0, 0.8)
        self.snow.open_ground.append((first, len(self.snow.faces)))
        for (x0, z0), (x1, z1) in zip(ring, ring[1:] + ring[:1]):
            n = max(1, int(math.hypot(x1 - x0, z1 - z0) / 2.4))
            for k in range(n):
                p0, p1 = (lerp(x0, x1, k / n), lerp(z0, z1, k / n)), (lerp(x0, x1, (k + 1) / n), lerp(z0, z1, (k + 1) / n))
                old = shade(C["r_white"], rng.uniform(0.85, 1.08))
                for lo, hi, col in ((-0.05, 0.22, kit.srgb("#B08A2E")), (0.22, 1.08, old), (1.08, 1.17, kit.srgb("#27406B"))):
                    m.face([(p0[0], y + lo, p0[1]), (p1[0], y + lo, p1[1]), (p1[0], y + hi, p1[1]), (p0[0], y + hi, p0[1])], col)
                # What has been pushed over the boards.
                def away(p):
                    # Straight out from the boards, so that one piece goes on where the last ended.
                    ex, ez = p[0] - cx - max(-(a - r), min(a - r, p[0] - cx)), p[1] - cz - max(-(b - r), min(b - r, p[1] - cz))
                    d = math.hypot(ex, ez) or 1.0
                    return ex / d, ez / d
                (ax_, az_), (bx_, bz_) = away(p0), away(p1)
                h0, h1 = 0.45 + 0.75 * noise(p0[0] * 0.3, p0[1] * 0.3, 58), 0.45 + 0.75 * noise(p1[0] * 0.3, p1[1] * 0.3, 58)
                for (da, ha), (db, hb) in (((0.08, 0.86), (0.7, 1.0)), ((0.7, 1.0), (1.5, 0.55)), ((1.5, 0.55), (2.5, 0.0))):
                    self.snow.face([(p0[0] + ax_ * db, y - 0.08 + h0 * hb, p0[1] + az_ * db), (p1[0] + bx_ * db, y - 0.08 + h1 * hb, p1[1] + bz_ * db), (p1[0] + bx_ * da, y - 0.08 + h1 * ha, p1[1] + bz_ * da), (p0[0] + ax_ * da, y - 0.08 + h0 * ha, p0[1] + az_ * da)],
                                   C["snow"], 1.0)
        for e in (1, -1):               # the goals
            gx = cx + e * (a - 3.4)
            red = kit.srgb("#8E2418")
            for dz in (-0.9, 0.9):
                m.stick((gx, y, cz + dz), (gx, y + 1.2, cz + dz), 0.05, 0.05, red, 5)
                m.stick((gx, y + 1.2, cz + dz), (gx + e * 0.9, y, cz + dz), 0.03, 0.03, red, 4)
            m.stick((gx, y + 1.2, cz - 0.9), (gx, y + 1.2, cz + 0.9), 0.05, 0.05, red, 5)
        for sx in (1, -1):
            for sz in (1, -1):
                x, z = cx + sx * (a * 0.62), cz + sz * (b + 1.3)
                m.stick((x, y, z), (x, y + 8.4, z), 0.11, 0.07, C["zinc"], 6)
                for d in (-0.45, 0.45):
                    head = (x + d, y + 8.3, z - sz * 0.35)
                    m.box(add(head, (0, 0.17, 0)), (0.55, 0.14, 0.45), C["t_grey"], hold=0.9)
                    self.lit.face([(head[0] - 0.24, head[1] - 0.10, head[2] - sz * 0.20), (head[0] + 0.24, head[1] - 0.10, head[2] - sz * 0.20), (head[0] + 0.24, head[1] + 0.13, head[2] + sz * 0.12), (head[0] - 0.24, head[1] + 0.13, head[2] + sz * 0.12)], (1.0, 1.0, 1.0), 4.0, 0.50)
                    self.lit.box(add(head, (0, 0.04, 0)), (0.42, 0.14, 0.36), (1.0, 1.0, 1.0), hold=4.0, bottom=True)
                    for q in range(6):
                        self.lit.paint[-1 - q] = [(col, 0.50, 4.0) for col, _g, _h in self.lit.paint[-1 - q]]
                self.lamps.append((x, y + 8.0, z - sz * 0.5, 3.0))
        # The hut where one ties the skates, with an iron stove.
        self.house(cx + a + 5.2, cz - 1.5, 84, 6.0, 3.6, 2.4, 0.9, C["r_red"], roof="t_tin", level=1, cols=2, chimneys=((0.4, 0.1),), smoke=0.5, lit=1.0, plinth=0.1, gable=False, stars=0.0, candle=0.0)
        self.players()

    def players(self):
        """Six of them, crude as everybody is. The first number of UV is which part it is and whose: roof_skaters.gdshader."""
        m = self.skaters
        cx, cz = RINK
        y = ground_at(cx, cz) + 0.10
        jackets = ("#8E2A20", "#24406E", "#B58A2A", "#3E4A40", "#7A2F4A", "#1F2A33")
        hats = ("#C9C2AE", "#8E2A20", "#24406E", "#1B1C1E", "#C9C2AE", "#B58A2A")
        for who, size in enumerate((0.95, 0.88, 0.78, 1.18, 0.90, 0.72)):
            coat, hat = kit.srgb(jackets[who]), kit.srgb(hats[who])
            trouser, skin, black = kit.srgb("#23262B"), kit.srgb("#C08B6E"), kit.srgb("#141414")

            def shape(rings, colour, part, sides=6):
                """rings: (x, y, z, how wide, how deep)."""
                rows = [[(cx + size * (px + w * math.cos(2 * math.pi * k / sides)), y + size * py, cz + size * (pz + d * math.sin(2 * math.pi * k / sides))) for k in range(sides + 1)] for px, py, pz, w, d in rings]
                m.grid(rows[::-1], lambda j, i: (colour, who * 10.0 + part, 0.0), smooth=False)
            for s, part in ((-1, 1), (1, 2)):
                shape([(s * 0.10, 0.02, 0.02, 0.04, 0.15), (s * 0.10, 0.12, 0.0, 0.05, 0.12)], black, part)
                shape([(s * 0.10, 0.10, 0.0, 0.055, 0.065), (s * 0.10, 0.45, 0.05, 0.07, 0.08), (s * 0.09, 0.84, 0.0, 0.10, 0.11)], trouser, part)
                shape([(s * 0.22, 1.27, 0.20, 0.06, 0.06), (s * 0.24, 1.02, 0.34, 0.055, 0.055), (s * 0.08, 0.92, 0.52, 0.045, 0.045)], coat, 0, 5)
                shape([(s * 0.08, 0.93, 0.50, 0.05, 0.05), (s * 0.06, 0.89, 0.58, 0.045, 0.045)], black, 0, 5)
            shape([(0, 0.76, 0.0, 0.17, 0.13), (0, 1.02, 0.07, 0.19, 0.14), (0, 1.28, 0.17, 0.21, 0.13), (0, 1.36, 0.21, 0.08, 0.07)], coat, 0, 8)
            shape([(0, 1.35, 0.23, 0.06, 0.06), (0, 1.42, 0.26, 0.09, 0.10), (0, 1.52, 0.27, 0.09, 0.10)], skin, 0, 7)
            shape([(0, 1.49, 0.26, 0.105, 0.115), (0, 1.60, 0.255, 0.085, 0.09), (0, 1.66, 0.25, 0.02, 0.02)], hat, 0, 7)
            shape([(0.02, 0.96, 0.46, 0.014, 0.014), (0.20, 0.06, 1.05, 0.014, 0.014)], kit.srgb("#B08A54"), 0, 4)
            shape([(0.20, 0.09, 1.05, 0.012, 0.03), (0.42, 0.05, 1.12, 0.012, 0.03)], black, 0, 4)

        self.sledge()

    def sledge(self):
        """Somebody on a kick-sled, home from the shop with a bag on the seat. Number six; the shader takes them along Storgatan."""
        m = self.skaters
        cx, cz = RINK
        y = ground_at(cx, cz) + 0.10
        wood, iron, coat, trouser = kit.srgb("#A9793F"), kit.srgb("#24272A"), kit.srgb("#4A5A3C"), kit.srgb("#2B2723")
        skin, wool, bag = kit.srgb("#C08B6E"), kit.srgb("#A23B2A"), kit.srgb("#B9A27C")

        def stick(a, b, r, colour, part=0, sides=5):
            rows = []
            for q in (a, b):
                rows.append([(cx + q[0] + r * math.cos(2 * math.pi * k / sides), y + q[1] + (0 if abs(b[1] - a[1]) > 0.1 else r * math.sin(2 * math.pi * k / sides)),
                              cz + q[2] + (r * math.sin(2 * math.pi * k / sides) if abs(b[1] - a[1]) > 0.1 else 0)) for k in range(sides + 1)])
            if abs(b[0] - a[0]) > 0.1:
                rows = [[(cx + q[0], y + q[1] + r * math.cos(2 * math.pi * k / sides), cz + q[2] + r * math.sin(2 * math.pi * k / sides)) for k in range(sides + 1)] for q in (a, b)]
            m.grid(rows, lambda j, i: (colour, 60.0 + part, 0.0), smooth=False)

        def body(rings, colour, part=0, sides=7):
            rows = [[(cx + px + w * math.cos(2 * math.pi * k / sides), y + py, cz + pz + d * math.sin(2 * math.pi * k / sides)) for k in range(sides + 1)] for px, py, pz, w, d in rings]
            m.grid(rows[::-1], lambda j, i: (colour, 60.0 + part, 0.0), smooth=False)
        for s in (-1, 1):
            stick((s * 0.19, 0.03, -0.75), (s * 0.19, 0.03, 1.05), 0.018, iron)
            stick((s * 0.19, 0.03, 1.05), (s * 0.16, 0.22, 1.28), 0.016, iron)
            stick((s * 0.19, 0.03, 0.22), (s * 0.20, 0.96, 0.04), 0.022, wood)
            stick((s * 0.19, 0.03, 0.82), (s * 0.17, 0.42, 0.70), 0.020, wood)
        stick((-0.30, 0.95, 0.04), (0.30, 0.95, 0.04), 0.022, wood)
        body([(0, 0.40, 0.42, 0.24, 0.30), (0, 0.44, 0.42, 0.24, 0.30), (0, 0.445, 0.42, 0.01, 0.01)], wood, 0, 4)
        body([(0.02, 0.44, 0.42, 0.15, 0.12), (0.02, 0.80, 0.42, 0.17, 0.13), (0.02, 0.76, 0.42, 0.02, 0.02)], bag, 0, 4)
        # One foot on the runner, and the other kicks.
        for s, part in ((-1, 0), (1, 2)):
            x = s * (0.19 if part == 0 else 0.10)
            body([(x, 0.06, -0.36, 0.05, 0.14), (x, 0.16, -0.40, 0.05, 0.09)], iron, part)
            body([(x, 0.14, -0.40, 0.055, 0.065), (x * 0.8, 0.48, -0.30, 0.07, 0.08), (s * 0.09, 0.88, -0.36, 0.10, 0.11)], trouser, part)
            body([(s * 0.22, 1.32, -0.18, 0.065, 0.065), (s * 0.27, 1.10, -0.10, 0.055, 0.055), (s * 0.25, 0.98, 0.02, 0.05, 0.05)], coat, 0, 5)
        body([(0, 0.70, -0.37, 0.20, 0.17), (0, 1.02, -0.32, 0.19, 0.15), (0, 1.34, -0.20, 0.21, 0.13), (0, 1.42, -0.16, 0.08, 0.08)], coat, 0, 8)
        body([(0, 1.36, -0.15, 0.11, 0.11), (0, 1.44, -0.14, 0.10, 0.10)], wool)
        body([(0, 1.42, -0.13, 0.08, 0.09), (0, 1.58, -0.12, 0.09, 0.10)], skin)
        body([(0, 1.54, -0.13, 0.105, 0.115), (0, 1.66, -0.135, 0.08, 0.09), (0, 1.72, -0.14, 0.02, 0.02)], wool)

    def lights(self):
        for x, z, arm, order in ((-2.52, 6.47, (0, 1), 0.655), (-31.0, 15.6, (0, -1), 0.66), (-29.6, -3.0, (-1, 0), 0.665), (26.0, 6.2, (0, 1), 0.65), (58.0, 15.4, (0, -1), 0.65), (94.0, 6.2, (0, 1), 0.65), (130, 15.4, (0, -1), 0.65),
                                 (-64.0, 6.4, (0, 1), 0.668), (-97.0, 16.0, (0, -1), 0.672), (-130.0, 8.0, (0, 1), 0.676), (-164.0, 19.6, (0, -1), 0.68), (-198.0, 11.4, (0, 1), 0.684), (-233.0, 26.8, (0, -1), 0.688),
                                 (-268.0, 23.5, (0, 1), 0.692), (-303.0, 43.6, (0, -1), 0.696), (-338.0, 41.0, (0, 1), 0.70), (-374.0, 64.0, (0, -1), 0.704), (-408.0, 65.0, (0, 1), 0.708),
                                 (-37.0, 46.0, (-1, 0), 0.67), (-46.0, 78.0, (1, 0), 0.67), (-40.0, 112.0, (-1, 0), 0.67), (-29.4, -36.0, (-1, 0), 0.66), (-36.6, -72.0, (1, 0), 0.66),
                                 (-8.0, -46.2, (0, -1), 0.66), (24.0, -53.8, (0, 1), 0.66), (60.0, -46.2, (0, -1), 0.66), (-62.0, -54.2, (0, 1), 0.66), (-98.0, -46.8, (0, -1), 0.66), (-150.0, -53.4, (0, 1), 0.67), (-190.0, -44.5, (0, -1), 0.67),
                                 (-10.0, -104.6, (0, -1), 0.67), (34.0, -111.4, (0, 1), 0.67), (-70.0, -105.0, (0, -1), 0.67), (-124.0, -80.0, (1, 0), 0.67),
                                 (-84.0, 77.4, (0, 1), 0.68), (-126.0, 86.0, (0, -1), 0.68), (-8.0, 82.0, (0, -1), 0.67), (30.0, 74.4, (0, 1), 0.67), (-254.0, 62.0, (-1, 0), 0.69), (-272.0, 104.0, (1, 0), 0.69), (-256.0, -30.0, (-1, 0), 0.69), (-280.0, -64.0, (1, 0), 0.69),
                                 (-338.0, 84.0, (-1, 0), 0.70), (-362.0, 124.0, (1, 0), 0.70), (-436.0, 108.0, (-1, 0), 0.71), (59.6, 42.0, (-1, 0), 0.66), (-120.0, 48.0, (-1, 0), 0.67), (-198.0, 96.0, (0, 1), 0.68)):
            self.lamp(x, z, arm, order=order)

    def plants(self):
        rng = self.rng
        # Close by, each of them on purpose.
        for x, z, h in ((-10.8, -9.5, 8.2), (11.5, -15.0, 9.5), (-26.0, -11.0, 8.0), (-1.0, -33.5, 9.0), (-13.5, -31.0, 10.0), (-15.8, 24.5, 8.6), (-35.5, 30.0, 9.8), (27.0, -14.0, 9.0), (12.5, -36.0, 8.4)):
            self.birch(x, z, h)
        for x, z, h in ((-14.5, -13.2, 6.8), (1.8, -29.5, 10.5), (-25.0, 36.0, 9.5), (-13.8, 38.5, 12.0), (21.0, -31.0, 8.0), (-37.5, -14.0, 9.0), (5.5, 32.5, 11.0), (12.8, 36.0, 9.0), (-6.5, 34.5, 10.0)):
            self.fir(x, z, h)
        self.fence(-24.5, 20.0, -18.9, 20.35)
        self.fence(-17.6, 20.42, -14.6, 20.6)
        self.fence(-14.6, 20.6, -14.2, 34.0)
        self.fence(-11.8, -5.0, -11.8, -20.0, 1.5, "r_brown")
        self.fence(-28.6, -6.0, -28.6, -24.0, 1.0, "r_white")
        # What people have done in it since it fell.
        self.path([(-18.4, 26.6), (-18.0, 23.0), (-18.25, 20.2), (-18.3, 17.2)])
        self.path([(-1.2, -4.9), (-1.6, -9.0), (0.2, -13.5), (3.4, -16.2)], joins=[(-1.6, -9.0), (-1.7, -9.9)])
        self.path([(-1.6, -9.0), (-3.2, -15.0), (-3.1, -21.5)], 0.6, joins=[(-1.6, -9.0), (-1.7, -9.9)])
        self.path([(-17.0, -4.8), (-18.0, -9.5), (-20.6, -12.8)], 0.7)
        self.path([(11.5, -5.2), (13.0, -12.5), (16.4, -19.0)], 0.65)
        self.steps([(-3.4, -12.6), (-7.0, -14.8), (-9.9, -19.5), (-9.4, -28.0), (-7.0, -41.5)])
        self.steps([(4.2, -22.4), (6.5, -27.0), (5.0, -34.0)])
        self.steps([(-14.9, 27.4), (-10.0, 25.8), (-8.8, 21.0)])
        self.lantern(-17.1, 25.3, 0.52)
        self.lantern(-12.9, -8.4, 0.57)
        self.lantern(8.6, -11.8, 0.62)
        # The frame for beating carpets that stands in every yard, and a ladder hung along the shed.
        for a in (-0.95, 0.95):
            self.body.stick((-6.4 + a, GROUND, -10.4), (-6.4 + a, GROUND + 1.75, -10.4), 0.035, 0.035, shade(C["r_green"], 0.35), 6)
        for y, dz in ((1.72, 0.0), (1.30, 0.28), (1.30, -0.28)):
            self.body.stick((-7.45, GROUND + y, -10.4 + dz), (-5.35, GROUND + y, -10.4 + dz), 0.028, 0.028, shade(C["r_green"], 0.35), 6)
            self.snow.box((-6.4, GROUND + y + 0.055, -10.4 + dz), (1.9, 0.06, 0.05), C["snow"], hold=1.0)
        # Gardens further off: where there is room between the houses.
        put = 0
        for _ in range(3200):
            if put > 330:
                break
            a, far = rng.uniform(-180, 180), 40 + 420 * rng.random() ** 0.8
            x, z = EYE[0] - far * math.cos(math.radians(a)), EYE[2] + far * math.sin(math.radians(a))
            on_road = any(abs(z - s) < 8.5 for s in (-50, -108, 78)) or 5.5 < z < 20 or -47 < x < -28 or 52 < x < 60 or -127 < x < -114
            if x < -170:
                on_road = -12 < z - lerp(15, 90, max(0, (-170 - x) / 300)) < 12
            if on_road or not self.is_free(x, z, 2.0) or (x > 190 and abs(z) < 70):
                continue
            if rng.random() < 0.52:
                self.birch(x, z, rng.uniform(6, 12))
            else:
                self.fir(x, z, rng.uniform(5, 14))
            put += 1

    def forest(self):
        """The wood round the town: nearer in some places than in others, over low hills, and never with an even top."""
        rng = self.rng
        m = self.wood

        def edge(b, ring):
            """How far away it begins that way, and how high the land is there."""
            toward = math.exp(-(((b - AIM_TURN + 180) % 360 - 180) / 42.0) ** 2)       # the town goes on, that way
            far = (330, 520, 700)[ring] * (1.0 + 0.55 * (noise(b * 0.035 + 40, ring * 7, 81) - 0.42) + 0.10 * (noise(b * 0.21, ring, 84) - 0.5))
            far = max(far, (610, 660, 740)[ring] * toward)
            if b < -95 or b > 150:                 # the works and the water tower stand there
                far = max(far, 360)
            return far

        def rise(b, ring):
            return (0.0, 3.0, 9.0)[ring] + (3.0, 13.0, 26.0)[ring] * noise(b * 0.028 + 11, ring * 5, 83)
        for ring in range(3):
            tall = (13.0, 15.0, 16.0)[ring]
            deg = (0.40, 0.27, 0.21)[ring]
            prev = None
            b = -180.0
            while b < 180.0:
                far = edge(b, ring)
                south = math.exp(-(((b - 82) / 15.0) ** 2))         # where the sun goes down it is lower
                x, z = EYE[0] - far * math.cos(math.radians(b)), EYE[2] + far * math.sin(math.radians(b))
                y = ground_at(x, z) + rise(b, ring) * (1 - 0.72 * south)
                gap = ring == 0 and noise(b * 0.06 + 3, 9.0, 85) < 0.40        # fields come through
                side = (math.sin(math.radians(b)), 0, math.cos(math.radians(b)))
                h = tall * (0.62 + 0.30 * noise(b * 0.35, ring * 3, 82)) * (1 - 0.35 * south)
                now = (x, y, z, h)
                tone = shade(C["far"], rng.uniform(0.75, 1.15))
                if prev is not None and not gap:
                    # The dark that fills it, and in front of that the tips, one beside the other.
                    foot, mid = prev[1] - 14, 0.60
                    m.face([(prev[0], foot, prev[2]), (x, y - 14, z), (x, y + h * mid, z), (prev[0], prev[1] + prev[3] * mid, prev[2])], [shade(C["far"], 0.8)] * 2 + [mix(C["far"], C["r_frost"], 0.10)] * 2)
                    for _ in range(2):
                        t = rng.random()
                        px, py, pz = lerp(prev[0], x, t), lerp(prev[1], y, t), lerp(prev[2], z, t)
                        hh = lerp(prev[3], h, t) * rng.choice((0.80, 0.92, 1.0, 1.08, 1.32))
                        wide = hh * rng.uniform(0.10, 0.17)
                        pale = rng.uniform(0.10, 0.45)
                        low = hh * 0.30
                        m.face([(px - side[0] * wide, py + low, pz - side[2] * wide), (px + side[0] * wide, py + low, pz + side[2] * wide), (px + side[0] * wide * 0.34, py + hh * 0.74, pz + side[2] * wide * 0.34),
                                (px, py + hh, pz), (px - side[0] * wide * 0.34, py + hh * 0.74, pz - side[2] * wide * 0.34)],
                               [mix(tone, C["r_frost"], pale * 0.4)] * 2 + [mix(tone, C["r_frost"], pale)] * 3)
                prev = now
                b += deg * rng.uniform(0.7, 1.3)
        # Out on the fields: barns nobody has painted, birches by a ditch, and a fence that only shows as dots.
        for a, far, turn in ((-28, 236, 20), (-52, 262, 75), (-71, 248, 10), (52, 262, 40), (61, 300, 100), (99, 214, 15), (112, 262, 70), (38, 330, 25), (-96, 300, 50)):
            x, z = EYE[0] - far * math.cos(math.radians(a)), EYE[2] + far * math.sin(math.radians(a))
            if self.is_free(x, z, 9):
                self.house(x, z, turn, rng.uniform(7, 11), 5.4, 2.7, 2.0, shade(C["r_brown"], rng.uniform(0.8, 1.2)), roof="t_tin", level=2, cols=1, chimneys=(), lit=0.0, plinth=0, gable=False)
        for (x0, z0), (x1, z1) in (((-60, 235), (-190, 205)), ((-110, -185), (-240, -230)), ((40, -170), (-60, -205)), ((60, 190), (20, 290)), ((-215, 160), (-250, 260))):
            n = int(math.hypot(x1 - x0, z1 - z0) / 7)
            for k in range(n):
                x, z = lerp(x0, x1, k / n) + rng.uniform(-1.5, 1.5), lerp(z0, z1, k / n) + rng.uniform(-1.5, 1.5)
                if rng.random() < 0.42 and self.is_free(x, z, 3):
                    self.birch(x, z, rng.uniform(5, 11))
                elif rng.random() < 0.7:
                    m.box((x, ground_at(x, z) + 0.6, z), (0.16, 1.5, 0.16), C["bark"])

    def smokes(self):
        """Ribbons that turn round their own axis to whoever looks. The one furthest off is drawn first."""
        m = self.smoke
        rng = random.Random(8)
        self.pipes.sort(key=lambda q: -turned(q[0], q[2])[1])
        for x, y, z, strength in self.pipes:
            big = strength > 2
            high = rng.uniform(24, 38) * (2.6 if big else 1.0)
            wide = (0.5 if not big else 3.0), high * (0.13 if not big else 0.16)
            seed = rng.random()
            n = 14
            rows = []
            for j in range(n + 1):
                t = j / n
                # Straight up, until it reaches the air that lies like a lid on the town. There it leans a little toward the north-east.
                lean = high * 0.10 * t ** 3.2
                rows.append((x + 0.2 * lean, y + high * t, z - lean, lerp(wide[0], wide[1], t ** 0.75), t))
            for a, b in zip(rows[:-1], rows[1:]):
                pts = [(a[0], a[1], a[2]), (a[0], a[1], a[2]), (b[0], b[1], b[2]), (b[0], b[1], b[2])]
                m.faces.append(tuple(range(len(m.verts), len(m.verts) + 4)))
                m.verts.extend(pts)
                k = min(1.0, strength if not big else 1.0)
                # The width goes in the colour, and it is stored as a root: see outside_kit.py.
                m.paint.append([((a[3] / 10, seed, k), 0.0, a[4]), ((a[3] / 10, seed, k), 1.0, a[4]), ((b[3] / 10, seed, k), 1.0, b[4]), ((b[3] / 10, seed, k), 0.0, b[4])])
                m.smooth.append(False)


def build_town():
    town = Town()
    town.snow.open_ground, town.snow.least = [], 0.66
    town.ground()
    town.streets()
    town.houses()
    yaw = town.garage()
    town.church()
    town.works()
    town.rink()
    town.car(-9.5, 13.35, 181.5, kit.srgb("#5E2A26"))
    town.lights()
    town.plants()
    town.forest()
    town.smokes()
    return town, yaw
