"""What make_outside.py builds with: coloured faces, noise, trees, hedges and windows.

Unlike the other models these are written in the room's own coordinates (metres, x right, y up,
z toward the garage door), so a number is the same number as in tools/godot/build_garage.gd.

There are no pictures on anything. Each corner carries a colour, and two numbers in its UV:
  u  how much of it is living grass, 0 to 1. It turns green in April.
  v  how long snow stays on it, 0 (never any) to 1.2 (a ploughed heap, still there in April).
A leaf has 4 in u. Its v is when it opens and when it falls, 0 to 1, by itself: see leaf().
A colour may have a fourth number: how much of the sky that place sees (1 is all of it).
game/materials/shaders/outside.gdshader does the rest. It draws both sides of every face.
"""
import json
import math
import os
import random

import bpy

import kit

# ---------------------------------------------------------------- numbers


def lerp(a, b, t):
    return a + (b - a) * t


def step(lo, hi, x):
    t = max(0.0, min(1.0, (x - lo) / (hi - lo)))
    return t * t * (3 - 2 * t)


def _hash(i, j, seed):
    n = (i * 374761393 + j * 668265263 + seed * 1442695040) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def noise(x, y, seed=0):
    i, j = math.floor(x), math.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return lerp(lerp(_hash(i, j, seed), _hash(i + 1, j, seed), u),
                lerp(_hash(i, j + 1, seed), _hash(i + 1, j + 1, seed), u), v)


def to_line(points, x, z):
    """Distance from (x, z) to a line of points, and how far along it the nearest place is."""
    best, along, walked = 1e9, 0.0, 0.0
    for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
        dx, dz = bx - ax, bz - az
        length = math.hypot(dx, dz)
        t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / (length * length)))
        d = math.hypot(x - ax - dx * t, z - az - dz * t)
        if d < best:
            best, along = d, walked + t * length
        walked += length
    return best, along


def spread(lo, hi, near, first, grow):
    """Numbers from lo to hi, close together round `near` and further apart away from it."""
    out, x, d = [near], near, first
    while x > lo:
        x -= d
        d *= grow
        out.append(max(x, lo))
    x, d = near, first
    while x < hi:
        x += d
        d *= grow
        out.append(min(x, hi))
    return sorted(set(out))


def shade(colour, k):
    return tuple(c * k for c in colour)


def mix(a, b, t):
    return tuple(lerp(p, q, t) for p, q in zip(a, b))


def add(a, b, k=1.0):
    return tuple(p + q * k for p, q in zip(a, b))


def sub(a, b):
    return tuple(p - q for p, q in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    length = math.sqrt(sum(c * c for c in a)) or 1.0
    return tuple(c / length for c in a)


C = {name: kit.srgb(value) for name, value in {
    "grass": "#6A6446", "straw": "#8A7F5C", "soil": "#3E3629", "gravel": "#77736A", "grit": "#5C5A54",
    "asphalt": "#46474A", "needles": "#3A3024", "snow": "#C3CFDB",
    "spruce": "#2C3D2B", "spruce_in": "#141C14", "bark": "#3B332B", "birch": "#A9A69B", "twig": "#3A302A",
    "hedge": "#2F3D27", "hedge_in": "#141A11", "far": "#1D2A22",
    "red": "#6E2A22", "red_old": "#5C3A31", "white": "#C6C3B6", "tin": "#5B6064", "tile": "#3B3431", "tile_red": "#7C5142", "brick": "#6B4336",
    "glass": "#10151A", "curtain": "#6C6A62", "door": "#3D4A3C", "stone": "#7A7871", "zinc": "#80858A",
    "wood": "#7C7263", "wood_old": "#66625A", "log": "#A88B62", "log_dark": "#4A3B2C", "pole": "#4A4640",
    "leaf": "#4E6A33", "leaf_light": "#6D8443",
    "ochre": "#8D7E58", "brown": "#43342A", "cover": "#56645A", "cover_dark": "#38423C", "rubber": "#161616",
    "bin": "#26402F", "post": "#59544B", "box": "#3C5261", "rope": "#8E836A",
}.items()}


# ---------------------------------------------------------------- a mesh of coloured faces


class Mesh:
    def __init__(self, name, seed):
        self.name = name
        self.rng = random.Random(seed)
        self.verts, self.faces, self.paint, self.smooth = [], [], [], []

    def r(self, lo, hi):
        return self.rng.uniform(lo, hi)

    def face(self, points, colour, hold=0.0, grass=0.0, smooth=False):
        """`colour` may be one for each corner, and so may `hold`."""
        first = len(self.verts)
        self.verts.extend(points)
        self.faces.append(tuple(range(first, first + len(points))))
        many = isinstance(colour[0], tuple)
        holds = hold if isinstance(hold, (tuple, list)) else [hold] * len(points)
        self.paint.append([(colour[i] if many else colour, grass, holds[i]) for i in range(len(points))])
        self.smooth.append(smooth)

    def grid(self, rows, colour, smooth=True):
        """rows[j][i] are points. colour(j, i) gives (colour, grass, hold)."""
        first, wide = len(self.verts), len(rows[0])
        for row in rows:
            self.verts.extend(row)
        info = [[colour(j, i) for i in range(wide)] for j in range(len(rows))]
        for j in range(len(rows) - 1):
            for i in range(wide - 1):
                at = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
                self.faces.append(tuple(first + a * wide + b for a, b in at))
                self.paint.append([info[a][b] for a, b in at])
                self.smooth.append(smooth)

    def box(self, centre, size, colour, yaw=0.0, lean=(0.0, 0.0), hold=0.0, foot=1.0, bottom=False):
        """`lean` moves the top along x and z. `foot` darkens the lower corners."""
        cx, cy, cz = centre
        hx, hy, hz = (s / 2 for s in size)
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

        def p(x, y, z):
            x, z = x * hx, z * hz
            up = (y + 1) / 2
            return (cx + c * x + s * z + lean[0] * up, cy + y * hy, cz - s * x + c * z + lean[1] * up)
        low, high = shade(colour, foot), colour
        for a, b in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1))):
            self.face([p(a[0], -1, a[1]), p(b[0], -1, b[1]), p(b[0], 1, b[1]), p(a[0], 1, a[1])],
                      [low, low, high, high])
        self.face([p(-1, 1, 1), p(1, 1, 1), p(1, 1, -1), p(-1, 1, -1)], colour, hold)
        if bottom:
            self.face([p(-1, -1, -1), p(1, -1, -1), p(1, -1, 1), p(-1, -1, 1)], low)

    def stick(self, a, b, ra, rb, colour, sides=5, hold=0.0):
        """A round, tapering stick, open at the ends."""
        d = unit(sub(b, a))
        u = unit(cross(d, (0.31, 0.12, 0.94) if abs(d[2]) < 0.9 else (1, 0, 0)))
        v = cross(d, u)
        ring = [(math.cos(2 * math.pi * k / sides), math.sin(2 * math.pi * k / sides)) for k in range(sides + 1)]
        rows = [[add(add(p, u, r * c), v, r * s) for c, s in ring] for p, r in ((b, rb), (a, ra))]
        self.grid(rows, lambda j, i: (colour, 0.0, hold))

    def path(self, points, radius, colour, sides=5):
        for a, b in zip(points[:-1], points[1:]):
            self.stick(a, b, radius, radius, colour, sides)

    def build(self, material):
        mesh = bpy.data.meshes.new(self.name)
        # Room (x, y, z) to Blender (x, -z, y). The exporter turns it back.
        mesh.from_pydata([(x, -z, y) for x, y, z in self.verts], [], self.faces)
        uv = mesh.uv_layers.new(name="UVMap")
        colours = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        i = 0
        for paint in self.paint:
            for colour, grass, hold in paint:
                uv.data[i].uv = (grass, 1.0 - hold)
                # Eight bits are too few for dark colours: the square root of half of it is stored.
                colours.data[i].color = tuple(math.sqrt(min(c, 2.0) / 2.0) for c in colour[:3]) + (colour[3] if len(colour) > 3 else 1.0,)
                i += 1
        mesh.color_attributes.active_color = colours
        for polygon, smooth in zip(mesh.polygons, self.smooth):
            polygon.use_smooth = smooth
        mesh.materials.append(material)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        print("  %s: %d triangles" % (self.name, len(mesh.loop_triangles)))
        return obj


def save(parts, name, path, leads=()):
    """parts: [(Mesh, material name)]. All of them under one empty at the origin. `leads`: the cables in it, as kit.py writes them."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = bpy.data.objects.new(name, None)
    if leads:
        root["leads"] = json.dumps(list(leads), separators=(",", ":"))
    bpy.context.scene.collection.objects.link(root)
    for part, material_name in parts:
        material = bpy.data.materials.get(material_name) or bpy.data.materials.new(material_name)
        part.build(material).parent = root
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_vertex_color="ACTIVE", export_extras=bool(leads))
    print("MODEL_EXPORT_OK", os.path.basename(path))


# ---------------------------------------------------------------- what grows


def sprays(m, rng, base, p1, p2, p3, out, side, length, green, inner, hold):
    """A bough somebody can stand beside: a back that carries the snow, and sprays that leave it to both sides and hang.
    The snow lies on the back and thins out along the sprays, so that the tips stay green and the dark shows between them."""
    def along(t):
        return mix(base, p1, t / 0.5) if t < 0.5 else (mix(p1, p2, (t - 0.5) / 0.32) if t < 0.82 else mix(p2, p3, (t - 0.82) / 0.18))
    back = 0.013 + 0.009 * length
    ribs = [add(along(t), (0, 1, 0), 0.012) for t in (0.0, 0.5, 0.82, 1.0)]
    for i, (w0, w1) in enumerate(((0.8, 1.0), (1.0, 0.7), (0.7, 0.0))):
        a, b = ribs[i], ribs[i + 1]
        for s in (-1, 1):
            low = ((0, 1, 0), -0.45 * back)
            points = [a, b] + ([add(add(b, side, s * back * w1), *low)] if w1 else []) + [add(add(a, side, s * back * w0), *low)]
            m.face(points, [green] * len(points), [hold, hold] + ([hold * 0.8] if w1 else []) + [hold * 0.8])
    count = max(3, int(round(length * 4.0)))
    for s in (-1, 1):
        for k in range(count):
            t = min(0.97, 0.16 + 0.80 * (k + rng.uniform(0.1, 0.9)) / count)
            root = along(t)
            # The longest are a third of the way out. At the tip they are no more than a hand.
            far = length * (0.10 + 0.25 * math.sin(math.pi * min(1.0, 0.22 + 0.80 * t))) * rng.uniform(0.75, 1.2)
            ahead = rng.uniform(0.45, 0.85)
            way = unit(add(tuple(s * c for c in side), out, ahead))
            fall = rng.uniform(0.25, 0.60)
            half = far * rng.uniform(0.13, 0.19)
            across = (-way[2], 0, way[0])
            middle = add(add(root, way, far * 0.55), (0, 1, 0), -far * fall * 0.30)
            tip = add(add(root, way, far), (0, 1, 0), -far * fall)
            tone = shade(green, rng.uniform(0.80, 1.22))
            left, right = add(add(middle, across, half), (0, 1, 0), -half * 0.5), add(add(middle, across, -half), (0, 1, 0), -half * 0.5)
            dark = mix(inner, tone, 0.5)
            bare = -rng.uniform(0.15, 0.75)  # below nought no snow stays: where it crosses is where the snow ends
            m.face([root, left, tip], [dark, tone, shade(tone, 1.15)], [hold, bare * 0.5, bare])
            m.face([root, tip, right], [dark, shade(tone, 1.15), tone], [hold, bare, bare * 0.5])


def spruce(m, x, y, z, height, wide, seed, thin=1.0, lean=0.0, snow=0.55, near=False):
    """A Norway spruce: whorls of branches that rise a little, then hang, with twigs under them.

    `wide` is how far the lowest branches reach. `thin` below 1 leaves branches out. `near` is for one the player can
    stand beside: its lower boughs are made of sprays and not of sheets."""
    rng = random.Random(seed)
    fine = random.Random(seed + 5000)
    top = (x + lean * height, y + height, z + lean * 0.4 * height)

    def spine(t):
        return (lerp(x, top[0], t * t), y + height * t, lerp(z, top[2], t * t))
    m.stick((x, y - 0.1, z), spine(0.55), 0.035 * height ** 0.8, 0.018 * height ** 0.8, C["bark"], 6)
    m.stick(spine(0.55), spine(1.0), 0.018 * height ** 0.8, 0.004, C["bark"], 4)
    # What keeps the sky from shining through the middle: a ragged dark core.
    rows = []
    for k in range(9):
        t = 0.10 + 0.80 * k / 8
        reach = wide * (1 - t) ** 0.9 * (0.52 if k % 2 else 0.36)
        c = spine(t)
        rows.append([(c[0] + reach * math.cos(a * math.pi / 4 + k) * rng.uniform(0.8, 1.15), c[1],
                      c[2] + reach * math.sin(a * math.pi / 4 + k) * rng.uniform(0.8, 1.15)) for a in range(8)])
        rows[-1].append(rows[-1][0])
    m.grid(rows[::-1], lambda j, i: (C["spruce_in"], 0.0, 0.0), smooth=False)
    t = 0.05 + rng.uniform(0.0, 0.03)
    turn = rng.uniform(0, 6)
    while t < 0.985:
        base = spine(t)
        reach = wide * (1 - t) ** 0.82
        count = max(5, int(round((6 + 6 * (1 - t)) * rng.uniform(0.8, 1.1))))
        turn += 0.9
        for k in range(count):
            if rng.random() > thin:
                continue
            a = turn + 2 * math.pi * (k + rng.uniform(-0.32, 0.32)) / count
            length = reach * rng.uniform(0.66, 1.12) + 0.05
            out = (math.cos(a), 0, math.sin(a))
            side = (-out[2], 0, out[0])
            hang = lerp(0.62, -0.30, step(0.40, 0.97, t)) * rng.uniform(0.7, 1.3)
            y0 = rng.uniform(-0.05, 0.05)
            p1 = add(add(base, out, length * 0.50), (0, 1, 0), y0 - length * (hang * 0.30 - 0.03))
            p2 = add(add(base, out, length * 0.82), (0, 1, 0), y0 - length * hang * 0.78)
            p3 = add(add(base, out, length), (0, 1, 0), y0 - length * hang * 0.90)
            w1, w2 = length * rng.uniform(0.13, 0.21), length * rng.uniform(0.08, 0.14)
            green = shade(C["spruce"], rng.uniform(0.72, 1.18))
            inner = mix(C["spruce_in"], green, 0.35)
            hold = snow * rng.uniform(0.5, 1.15)
            if near and height * t < 4.6:
                sprays(m, fine, base, p1, p2, p3, out, side, length, green, inner, max(0.30, hold))
                continue
            for s in (-1, 1):
                e1 = add(add(p1, side, s * w1), (0, 1, 0), -w1 * 0.55)
                e2 = add(add(p2, side, s * w2), (0, 1, 0), -w2 * 0.75)
                for points, colours in (([base, p1, e1], [inner, green, inner]), ([p1, p2, e2, e1], [green, green, green, inner]),
                                        ([p2, p3, e2], green)):
                    if near:
                        bare = -rng.uniform(0.2, 0.5)
                        m.face(points, colours, [bare if at in (e1, e2) else hold for at in points])
                        continue
                    m.face(points, colours, hold)
                # Twigs hang from the edge like a fringe.
                for _ in range(2):
                    q = mix(e1, e2, rng.uniform(0.05, 0.95))
                    drop = length * rng.uniform(0.08, 0.26) + 0.03
                    m.face([add(q, out, -0.045 * length), add(q, out, 0.045 * length),
                            add(q, (rng.uniform(-0.02, 0.02), -drop, rng.uniform(-0.02, 0.02)))], shade(green, 0.75))
        t += rng.uniform(0.75, 1.25) * lerp(0.155, 0.095, t) * rng.choice((0.6, 1.0, 1.35)) / height ** 0.8
    m.stick(top, add(top, (0.01, 0.22, 0)), 0.012, 0.004, C["spruce"], 3)


def leaf(m, p, size, rng, light):
    """One leaf, or for a tree further off a handful of them. It is there from the middle of May until October:
    outside.gdshader draws the ones whose number is below how far the leaves have come."""
    turn = rng.uniform(0, 6.283)
    d1 = (math.cos(turn) * size, rng.uniform(-0.5, 0.2) * size, math.sin(turn) * size)
    d2 = (-math.sin(turn) * size * 0.8, rng.uniform(-0.6, 0.6) * size, math.cos(turn) * size * 0.8)
    tone = shade(mix(C["leaf"], C["leaf_light"], rng.random() ** 2), light)
    m.face([add(p, d1), add(p, d2), add(p, d1, -1.0), add(p, d2, -1.0)], tone, hold=rng.uniform(0.02, 0.98), grass=4.0)


def bare_tree(m, at, direction, length, radius, depth, seed, bend=0.35, least=0.007, leaves=0, leaf_size=0.05):
    """An old fruit tree: every branch forks into two or three, unevenly. `leaves` is how many sit on a twig."""
    rng = random.Random(seed)
    own = random.Random(seed + 500)   # so that the branches stay the ones they were

    def grow(a, d, length, radius, depth):
        mid = add(a, d, length * 0.5)
        d2 = unit((d[0] + rng.uniform(-bend, bend) * 0.6, d[1] + rng.uniform(-0.05, 0.25), d[2] + rng.uniform(-bend, bend) * 0.6))
        b = add(mid, d2, length * 0.5)
        sides = 6 if radius > 0.04 else (4 if radius > 0.015 else 3)
        m.stick(a, mid, radius, radius * 0.86, C["bark"], sides, 0.5)
        m.stick(mid, b, radius * 0.86, radius * 0.70, C["bark"], sides, 0.5)
        if depth <= 1:
            for _ in range(leaves):
                p = mix(a, b, own.uniform(0.15, 1.1))
                off = [own.gauss(0, 0.05 + leaf_size * 0.8) for _ in range(3)]
                leaf(m, add(p, off), leaf_size * own.uniform(0.7, 1.3), own, own.uniform(0.6, 1.15))
        if depth == 0:
            return
        for k in range(3 if rng.random() < 0.55 else 2):
            tilt = rng.uniform(0.45, 1.05)
            a2 = rng.uniform(0, 2 * math.pi)
            u = unit(cross(d2, (0.2, 1.0, 0.3)))
            v = cross(d2, u)
            nd = unit(add(add(add(d2, u, math.cos(a2) * tilt), v, math.sin(a2) * tilt), (0, 1, 0), 0.22))
            grow(b if k else mid, nd, length * rng.uniform(0.62, 0.86), max(radius * rng.uniform(0.5, 0.7), least), depth - 1)
    grow(at, unit(direction), length, radius, depth)


def hedge(m, points, height, thick, seed, dense=60, snow=0.5, near=0):
    """A spruce hedge, cut now and then by eye. A lumpy core with sprays of twigs standing out of it.
    near: so many more sprays a metre on the side to the right of the line, for a hedge seen close. There the core
    is green as well, or it would be a black wall between the twigs."""
    rng = random.Random(seed)
    for (ax, ay, az), (bx, by, bz) in zip(points[:-1], points[1:]):
        length = math.hypot(bx - ax, bz - az)
        dx, dz = (bx - ax) / length, (bz - az) / length
        nx, nz = -dz, dx
        count = max(2, int(length / 0.45))

        def profile(s):
            h = height * (0.90 + 0.22 * noise(s * 0.9 + ax, 3.1, seed)) - 0.10 * height * noise(s * 2.7, 7.7, seed)
            w = thick * (0.84 + 0.34 * noise(s * 1.3 + ax, 9.4, seed))
            return h, w

        def place(s, u, v):
            h, w = profile(min(max(s, 0.0), length))
            return (ax + dx * s + nx * u * w, lerp(ay, by, s / length) + v * h, az + dz * s + nz * u * w)
        rows = []
        for i in range(count + 1):
            ring = []
            for u, v in ((-0.42, 0.0), (-0.50, 0.45), (-0.40, 0.86), (0.0, 0.97), (0.40, 0.88), (0.50, 0.45), (0.42, 0.0)):
                j = 1 + rng.uniform(-0.10, 0.08)
                ring.append(place(length * i / count, u * 0.86 * j, v * 0.94 * j))
            rows.append(ring)
        m.grid(rows, lambda j, i: ((shade(C["hedge"], 1.05) if near and i < 2 else C["hedge_in"]) if i in (0, 1, 5, 6) else shade(C["hedge"], 0.6), 0.0, snow if i in (2, 3, 4) else 0.0), smooth=False)
        for end in (rows[0], rows[-1]):
            m.face(end, C["hedge_in"])
        for _ in range(int(4.4 * dense * length)):
            s = rng.uniform(-0.05, length + 0.05)
            kind = rng.random()
            at_end = rng.random() < 0.9 / length
            if kind < 0.60:  # on a side
                u, v = rng.choice((-0.5, 0.5)) * rng.uniform(0.9, 1.0), rng.uniform(0.05, 0.92)
            else:  # on the top
                u, v = rng.uniform(-0.45, 0.45), rng.uniform(0.93, 1.0)
            if at_end:
                s, u, v = rng.choice((-0.03, length + 0.03)), rng.uniform(-0.48, 0.48), rng.uniform(0.05, 1.0)
            root = place(s, u * 0.90, v * 0.96)
            out = unit((nx * u * 1.6 + dx * rng.uniform(-0.6, 0.6), 0.25 + 1.6 * max(0, v - 0.6) + rng.uniform(-0.2, 0.4),
                        nz * u * 1.6 + dz * rng.uniform(-0.6, 0.6)))
            if at_end:
                out = unit((dx * (1 if s > 0 else -1) + rng.uniform(-0.6, 0.6), rng.uniform(0.1, 0.8), dz * (1 if s > 0 else -1) + rng.uniform(-0.6, 0.6)))
            size = rng.uniform(0.10, 0.23)
            side = unit(cross(out, (rng.uniform(-1, 1), rng.uniform(-0.4, 1), rng.uniform(-1, 1))))
            green = shade(C["hedge"], rng.uniform(0.7, 1.25) * (0.5 + 0.55 * v))
            m.face([add(root, side, -size * 0.12), add(root, side, size * 0.12), add(add(root, out, size * 0.42), side, size * 0.17),
                    add(root, out, size), add(add(root, out, size * 0.36), side, -size * 0.19)],
                   [shade(green, 0.5), shade(green, 0.5), green, green, green], snow * rng.uniform(0.3, 1.0))
        for _ in range(int(near * length)):
            s, v = rng.uniform(0.0, length), rng.uniform(0.04, 0.95)
            root = place(s, -0.43 * rng.uniform(0.92, 1.04), v * 0.96)
            out = unit((-nx * 0.7 + dx * rng.uniform(-0.8, 0.8), rng.uniform(-0.15, 0.75), -nz * 0.7 + dz * rng.uniform(-0.8, 0.8)))
            side = unit(cross(out, (rng.uniform(-0.4, 0.4) - nx, rng.uniform(-0.3, 0.3), rng.uniform(-0.4, 0.4) - nz)))
            size = rng.uniform(0.10, 0.21)
            green = shade(C["hedge"], rng.uniform(1.3, 2.9) * (0.70 + 0.40 * v))
            m.face([add(root, side, -size * 0.10), add(root, side, size * 0.10), add(add(root, out, size * 0.42), side, size * 0.18),
                    add(root, out, size), add(add(root, out, size * 0.36), side, -size * 0.20)],
                   [shade(green, 0.55), shade(green, 0.55), green, shade(green, 1.15), green], snow * rng.uniform(0.2, 0.7))


def tuft(m, x, y, z, height, rng, colour="straw", blades=6, wide=0.010, lawn=False):
    """Last year's grass, that nobody could reach with the mower."""
    for _ in range(blades):
        a = rng.uniform(0, 6.283)
        lean = rng.uniform(0.15, 0.6) * height
        h = height * rng.uniform(0.55, 1.1)
        w = wide
        fx, fz = x + rng.uniform(-0.06, 0.06), z + rng.uniform(-0.06, 0.06)
        tone = shade(C[colour], rng.uniform(0.6, 1.1))
        m.face([(fx - w * math.sin(a), y - 0.03, fz + w * math.cos(a)), (fx + w * math.sin(a), y - 0.03, fz - w * math.cos(a)),
                (fx + lean * math.cos(a), y + h, fz + lean * math.sin(a))], [shade(tone, 0.8), shade(tone, 0.8), shade(tone, 1.25)], 0.0, 2.0 if lawn else 0.35)


def tree_line(m, centre, ground, spots, seed):
    """The wood behind the houses: outlines, turned toward whoever looks.

    spots: [(angle in degrees, distance, height, kind)]. 0 degrees is -x and 90 is +z."""
    rng = random.Random(seed)
    for angle, distance, height, kind in spots:
        a = math.radians(angle)
        x, z = centre[0] - math.cos(a) * distance, centre[1] + math.sin(a) * distance
        y = ground - 0.3
        side = (math.sin(a), 0, math.cos(a))
        tone = shade(C["far"], rng.uniform(0.75, 1.2))
        tilt = rng.uniform(-0.02, 0.02)

        def at(u, v):
            return (x + side[0] * (u + tilt * v), y + v, z + side[2] * (u + tilt * v))
        if kind == "spruce":
            wide = height * rng.uniform(0.15, 0.22)
            levels = rng.randint(7, 10)
            m.face([at(-0.12, 0), at(0.12, 0), at(0.12, height * 0.14), at(-0.12, height * 0.14)], C["bark"])
            for s in (-1, 1):
                points = []
                for k in range(levels):
                    v = height * (0.06 + 0.86 * (k + rng.uniform(-0.2, 0.2)) / levels)
                    reach = wide * (1 - v / height) ** 0.8 * rng.uniform(0.75, 1.2)
                    points += [(reach, v), (reach * rng.uniform(0.42, 0.62), v + height * 0.055)]
                points = [(0.0, points[0][1] - 0.1)] + points + [(0.0, height)]
                for (u0, v0), (u1, v1) in zip(points[:-1], points[1:]):
                    if v1 > v0:
                        m.face([at(0, v0), at(s * u0, v0), at(s * u1, v1), at(0, v1)], tone)
        elif kind == "pine":
            bend = rng.uniform(-0.4, 0.4)
            m.face([at(-0.16, 0), at(0.16, 0), at(0.09 + bend, height * 0.86), at(-0.09 + bend, height * 0.86)], shade(C["bark"], 1.2))
            for _ in range(6):
                v = height * rng.uniform(0.62, 0.95)
                u, rx, ry = bend + rng.uniform(-0.12, 0.12) * height, height * rng.uniform(0.07, 0.13), height * rng.uniform(0.03, 0.055)
                m.face([at(u + rx * math.cos(k * 0.785) * rng.uniform(0.7, 1.15), v + ry * math.sin(k * 0.785) * rng.uniform(0.7, 1.2))
                        for k in range(8)], shade(tone, rng.uniform(0.85, 1.1)))
        else:  # a birch, bare
            m.face([at(-0.10, 0), at(0.10, 0), at(0.03, height * 0.9), at(-0.03, height * 0.9)], C["birch"])
            for _ in range(26):
                v = height * rng.uniform(0.25, 0.86)
                u = rng.choice((-1, 1)) * height * rng.uniform(0.08, 0.20) * (1.15 - v / height)
                rise = height * rng.uniform(0.07, 0.20)
                m.face([at(0, v - 0.05), at(0, v + 0.05), at(u, v + rise)], C["twig"])
                m.face([at(u * 0.45, v + rise * 0.4), at(u * 0.5, v + rise * 0.52), at(u * 1.05, v + rise * rng.uniform(1.1, 1.7))], C["twig"])


# ---------------------------------------------------------------- parts of houses


def window_out(m, x, y, z, wide, high, face, cross_bar=True, lit=False):
    """A window in a wall. `face` is the way out: (1, 0) for +x, (0, -1) for -z, and so on."""
    fx, fz = face
    sx, sz = -fz, fx  # along the wall

    def slab(u0, u1, v0, v1, d0, d1, colour, hold=0.0):
        u, d = (u0 + u1) / 2, (d0 + d1) / 2
        size = (abs(sx) * (u1 - u0) + abs(fx) * (d1 - d0), v1 - v0, abs(sz) * (u1 - u0) + abs(fz) * (d1 - d0))
        m.box((x + sx * u + fx * d, y + (v0 + v1) / 2, z + sz * u + fz * d), size, colour, hold=hold, bottom=True)
    w, h, t = wide / 2, high / 2, 0.10
    if not lit:
        slab(-w, w, -h, h, 0.0, 0.010, C["glass"])
        # Curtains, and a short one along the top. They are paler than the room behind them.
        for u0, u1 in ((-w, -w + 0.22 * wide), (w - 0.17 * wide, w)):
            slab(u0, u1, -h, h, 0.010, 0.014, shade(C["curtain"], 0.40))
        slab(-w, w, h - 0.16 * high, h, 0.010, 0.016, shade(C["curtain"], 0.45))
    white = C["white"]
    slab(-w - t, w + t, h, h + t * 1.15, 0.0, 0.055, white, 0.4)
    slab(-w - t, -w, -h, h, 0.0, 0.045, white)
    slab(w, w + t, -h, h, 0.0, 0.045, white)
    slab(-w - t - 0.03, w + t + 0.03, -h - t, -h, 0.0, 0.075, shade(white, 0.92), 0.5)
    # The casements: a post, and a bar a third of the way down.
    slab(-0.035, 0.035, -h, h, 0.012, 0.035, shade(white, 0.95))
    if cross_bar:
        slab(-w, w, h * 0.30 - 0.018, h * 0.30 + 0.018, 0.012, 0.030, shade(white, 0.9))


def far_house(m, x, z, yaw, wide, deep, wall):
    """One of the houses behind. Walls, a roof with snow, a chimney, dark windows."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def p(u, v, w):
        return (x + c * u + s * w, v, z - s * u + c * w)
    a, b, eave, ridge = wide / 2, deep / 2, 3.1, 5.3
    colour = C[wall]
    for w in (b, -b):
        m.face([p(-a, 0, w), p(a, 0, w), p(a, eave, w), p(-a, eave, w)], colour)
    for u in (a, -a):
        m.face([p(u, 0, b), p(u, 0, -b), p(u, eave, -b), p(u, ridge, 0), p(u, eave, b)], shade(colour, 0.9))
    for w in (1, -1):
        m.face([p(-a - 0.4, eave - 0.3, w * (b + 0.5)), p(a + 0.4, eave - 0.3, w * (b + 0.5)), p(a + 0.4, ridge + 0.1, 0), p(-a - 0.4, ridge + 0.1, 0)],
               C["tile"], 0.75)
    m.box(p(a * 0.3, ridge + 0.2, 0.3), (0.6, 1.3, 0.6), C["brick"], yaw=yaw, hold=0.5)
    for w in (b + 0.02, -b - 0.02):
        for u in (-a * 0.6, 0.05 * a, a * 0.62):
            m.face([p(u - 0.7, 1.2, w), p(u + 0.7, 1.2, w), p(u + 0.7, 2.5, w), p(u - 0.7, 2.5, w)], shade(C["white"], 0.8))
            m.face([p(u - 0.6, 1.3, w * 1.004), p(u + 0.6, 1.3, w * 1.004), p(u + 0.6, 2.4, w * 1.004), p(u - 0.6, 2.4, w * 1.004)], C["glass"])
