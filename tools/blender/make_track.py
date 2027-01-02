"""The race track in the old gravel pit, Saturday 18 April 2009. Exports five models and tools/track_plan.json.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_track.py            (ONLY=track_woods,track_plan: only those)

track_ground.glb   The pit, the slope and what the woods stand on, in pieces (Ground_11 ..), with the track, the ditch and the road as ribbons of their own
                   (Track, Ditch, Road), because ruts need more points than a floor does. And the old snow behind the hut (Heap).
track_water.glb    What stands in the ruts (Pools) and runs in the ditch (Brook).
track_woods.glb    One of each tree, and Far, the wood behind the wood. The builder stands them where the plan says.
track_bits.glb     One of each: tyres, stones, straws.
track_fence.glb    The rope and its stakes, the pipe under the crossing with its stones, the benches, the barrels, the screen that was left here in 1983.
The hut is make_track_hut.py. The numbers are in track_plan.py, what is built with in track_kit.py, what grows in track_growth.py.
All in the room's own coordinates: metres, x east, y up, z south.
"""
import json
import math
import os
import random
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402

import kit  # noqa: E402
import mill_timber as mill  # noqa: E402
import track_growth as growth  # noqa: E402
import track_plan as T  # noqa: E402
from outside_kit import C, Mesh, add, mix, shade, sub, unit  # noqa: E402
from track_growth import BITS, KINDS  # noqa: E402
from track_kit import Field, save  # noqa: E402
from track_plan import lerp, noise, step  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in os.environ.get("ONLY", "").split(",") if n]
PLAN = os.path.normpath(os.path.join(HERE, "..", "track_plan.json"))
HEAP = (-57.5, 31.6)
DEPOT = (8.5, 8.0, 11.5, 8.0)        # x, z and half its size: where the cars stand
# Where people have walked: from the hut down, from the caravan over the ditch, from the kiosk over the ditch, to the horse box, behind the hut.
WALKED = [T.Line(p) for p in ([(-54.4, 22.8), (-50, 17), (-38, 9), (-24, 5.5), (-10, 4.5), (6, 9)], [(25, 4), (17, 1.0), (13.5, -2.6), (12.4, -6.8), (4, -8.2), (-1, -8.0)], [(-17, 2), (-12, -1.5), (-9.4, -7.6), (-1, -8.1)],
                              [(27, 8.5), (35, 11.5), (41, 12.5)], [(-55.6, 23), (-60.6, 25.5), (-63.4, 29.0)])]


# ---------------------------------------------------------------- what the ground is like

def wooded(x, z):
    """1 where the wood has the ground, 0 in the pit."""
    d, h = T.outside_foot(x, z), T.wall_high(x, z)
    on_top = step(0.0, 2.5, d - 0.62 * h) * step(0.3, 1.0, h) * step(12.0, 2.0, T.ar(z))
    return np.maximum(on_top, step(34.0, 41.0, z + 4.0 * (noise(T.ar(x) * 0.09, 1.0, 91) - 0.5)))


def cover(x, z):
    """(colour with sky, uv) for places on the ground."""
    n1, n2, n3 = noise(x * 0.21, z * 0.21, 101), noise(x * 0.75, z * 0.75, 102), noise(x * 2.6, z * 2.6, 103)

    def ink(name):
        return np.repeat(np.array(C[name])[None], len(x), 0)

    def wash(a, b, t):
        return a + (b - a) * np.asarray(t)[:, None]
    colour = wash(ink("sand"), ink("wet"), np.clip(0.25 + 0.7 * n1, 0, 1))
    d, h = T.outside_foot(x, z), T.wall_high(x, z)
    face = step(0.0, 1.6, d) * step(1.2, 3.0, h) * step(9.0, -2.0, z)
    colour = wash(colour, ink("sand_pale"), face * (0.35 + 0.5 * n1))
    wood = wooded(x, z)
    off_t, s_t = T.TRACK.beside(x, z)
    off_d, off_r = np.abs(T.DITCH.beside(x, z)[0]), np.abs(T.ROAD.beside(x, z)[0])
    by_pipe = step(3.4, 2.6, np.abs(x - T.CROSS_X))
    grass = step(0.40, 0.66, T.fbm(x * 0.075, z * 0.075, 105) + 0.16 * (n2 - 0.5) + 0.34 * step(8, 20, z) + 0.12 * step(-26, -34, z)) * (1 - face) * (1 - 0.9 * wood)
    # Along the ditch it is never mown, and never trodden but where one gets over.
    grass = np.maximum(grass, 0.85 * step(3.4, 2.3, off_d) * step(0.75, 1.35, off_d))
    trodden = np.zeros(len(x))
    for path in WALKED:
        trodden = np.maximum(trodden, 1 - step(0.35, 1.15, np.abs(path.beside(x, z)[0]) + 0.5 * (n2 - 0.5)))
    stood = 1 - step(0.6, 1.15, np.hypot((x - DEPOT[0]) / DEPOT[2], (z - DEPOT[1]) / DEPOT[3]) + 0.22 * (n2 - 0.5))
    people = 1 - step(0.4, 1.0, np.abs(z + 1.6) / 2.4 + step(20, 17, x) + step(42, 46, x))
    people = np.maximum(people, 1 - step(0.55, 1.1, np.hypot((x + 17) / 7.0, (z - 0.6) / 4.0) + 0.2 * (n2 - 0.5)))
    driven = 1 - step(4.7, 5.9, np.abs(off_t) + 0.7 * (n2 - 0.5))
    road = 1 - step(1.3, 2.4, off_r + 0.5 * (n2 - 0.5))
    grass = grass * (1 - 0.86 * trodden) * (1 - 0.95 * stood) * (1 - 0.75 * people) * (1 - driven) * (1 - 0.92 * road)
    bed = (1 - step(0.5, 1.1, off_d)) * (1 - by_pipe)
    mud = np.maximum.reduce([driven * (0.50 + 0.40 * T.TRACK.of(T.CORNER, s_t) + 0.35 * (n1 - 0.5)), stood * (0.55 + 0.4 * (n1 - 0.3)), road * (0.62 + 0.3 * (n2 - 0.5)), trodden * 0.42, people * 0.36, bed * 0.95])
    colour = wash(colour, ink("mud"), np.clip(mud * 0.9, 0, 1))
    colour = wash(colour, wash(ink("litter"), ink("moss"), step(0.45, 0.75, n2 * 0.6 + n1 * 0.4)), wood)
    colour = wash(colour, wash(ink("straw"), ink("dry"), n1), grass * 0.92)
    # What sees less of the sky
    sky = 1.0 - 0.42 * (1 - step(0.3, 1.5, off_d)) * (1 - by_pipe) - 0.20 * step(-0.5, 2.5, d) * step(7.0, 2.0, d) * step(2, 5, h) - 0.34 * wood
    near_hut = np.hypot(np.maximum(np.abs(x - T.HUT[0]) - T.HUT_SIZE[0] / 2 + 0.1, 0), np.maximum(np.abs(z - T.HUT[1]) - T.HUT_SIZE[1] / 2 + 0.1, 0))
    sky = sky * (1 - 0.55 * np.exp(-(near_hut / 0.45) ** 2))
    colour = colour * (0.86 + 0.28 * n3)[:, None]
    hold = np.maximum.reduce([0.28 * wood + 0.30 * wood * step(20, 40, z) + 0.40 * step(38, 48, z) * step(0.35, 0.75, n1), 1 - step(0.7, 1.3, np.hypot((x - HEAP[0]) / 6.2, (z - HEAP[1]) / 3.4))])
    return np.concatenate([colour, np.clip(sky, 0.25, 1)[:, None]], 1), np.stack([np.where(mud > grass, -np.clip(mud, 0, 1), grass), np.clip(hold, 0, 1) * (1 - driven)], 1)


def lines(parts):
    """[(from, to, how far apart)] after each other. An apart of two numbers grows from the first to the second."""
    out = [parts[0][0]]
    for a, b, gap in parts:
        first, last = gap if isinstance(gap, tuple) else (gap, gap)
        count = max(1, int(round(2 * abs(b - a) / (first + last))))
        t, k = np.linspace(0, 1, count + 1)[1:], last / first
        out += list(a + (b - a) * (t if abs(k - 1) < 0.01 else (np.power(k, t) - 1) / (k - 1)))
    return np.array(out)


def beside(n):
    return np.stack([np.full(n, 90.0), np.zeros(n)], 1)


def ground():
    xs = lines([(-190, -100, (16, 2.2)), (-100, -68, (2.0, 1.5)), (-68, 54, 1.15), (54, 82, (1.4, 1.7)), (82, 190, (2.4, 18))])
    zs = lines([(-190, -98, (18, 2.2)), (-98, -64, 1.45), (-64, -9.0, 1.7), (-9.0, 36, 1.12), (36, 60, (1.3, 2.4)), (60, 170, (3, 18))])
    xx, zz = np.meshgrid(xs, zs)
    x, z = xx.ravel(), zz.ravel()
    y, normal = T.pit(x, z), T.normals(T.pit, x, z, 0.5)
    colour, uv = cover(x, z)
    # Under the ribbons it goes down out of the way.
    off_t, off_d, (off_r, s_r) = np.abs(T.TRACK.beside(x, z)[0]), np.abs(T.DITCH.beside(x, z)[0]), T.ROAD.beside(x, z)
    y = y - 0.55 * (1 - step(4.4, 4.9, off_t)) - 1.45 * (1 - step(1.55, 1.7, off_d)) - 0.34 * (1 - step(1.7, 2.0, np.abs(off_r))) * (s_r > 10.5)
    parts = []
    cut_x, cut_z = ([0] + [int(np.searchsorted(line, v)) for v in at] + [len(line) - 1] for line, at in ((xs, (-60, -20, 20, 56)), (zs, (-62, -9, 34))))
    for j in range(len(cut_z) - 1):
        for i in range(len(cut_x) - 1):
            rows, cols = np.arange(cut_z[j], cut_z[j + 1] + 1), np.arange(cut_x[i], cut_x[i + 1] + 1)
            flat, shape = (rows[:, None] * len(xs) + cols[None]).ravel(), (len(rows), len(cols))
            f = Field("Ground_%d%d" % (j + 1, i + 1))
            f.grid(x[flat].reshape(shape), y[flat].reshape(shape), z[flat].reshape(shape), normal[flat], (colour[flat], uv[flat], beside(len(flat))))
            parts.append((f, "TrackGround"))

    def on_track(v):
        line = float(T.TRACK.of(T.RACING, v)[0])
        middle = [line + o for o in (-1.55, -1.18, -0.94, -0.76, -0.58, -0.30, 0.0, 0.30, 0.58, 0.76, 0.94, 1.18, 1.55)]
        return [-T.RIBBON, -6.15, -5.6, -5.15, -4.7] + list(np.linspace(-4.7, middle[0], 5)[1:-1]) + middle + list(np.linspace(middle[-1], 4.7, 5)[1:-1]) + [4.7, 5.15, 5.6, 6.15, T.RIBBON]

    def road_too(a, b):
        o, t = T.ROAD.beside(a, b)
        return T.road_cut(o, t) * (np.abs(o) < 3.2)

    def ribbon(name, line, s, across, cut, dip, material, others=()):
        """Rows across a line. `across` gives the places of each row. Its edges dip under the ground beside it."""
        off = np.array([across(v) for v in s])
        along = np.repeat(np.asarray(s)[:, None], off.shape[1], 1)
        px, pz = line.place(along.ravel(), off.ravel())

        def height(a, b):
            o, t = line.beside(a, b)
            return T.pit(a, b) + cut(o, t, a) + sum(other(a, b) for other in others)
        look = T.normals(height, px, pz, 0.10)
        tint, wh = cover(px, pz)
        h = height(px, pz) - np.where(np.abs(off.ravel()) > dip, 0.16, 0.0)
        f = Field(name)
        f.grid(px.reshape(off.shape), h.reshape(off.shape), pz.reshape(off.shape), look, (tint, wh, np.stack([off.ravel(), along.ravel()], 1)))
        parts.append((f, material))
    ribbon("Track", T.TRACK, np.linspace(0, T.TRACK.long, int(T.TRACK.long / 0.72) + 1), on_track, lambda o, t, a: T.track_cut(o, t), 6.3, "TrackGround", (road_too,))
    # The ditch has its rows close together where it ends at the crossing.
    s0 = float(T.DITCH.beside(T.CROSS_X, T.PIPE_Z)[1][0])
    ditch_s = lines([(0, s0 - 6, 0.85), (s0 - 6, s0 - 4.4, 0.4), (s0 - 4.4, s0 - 2.8, 0.16), (s0 - 2.8, s0 + 2.8, 0.7), (s0 + 2.8, s0 + 4.4, 0.16), (s0 + 4.4, s0 + 6, 0.4), (s0 + 6, T.DITCH.long, 0.85)])
    half = [0.15, 0.38, 0.6, 0.85, 1.1, 1.35, 1.6, 1.95, 2.35, 2.75, 3.0]
    ribbon("Ditch", T.DITCH, ditch_s, lambda v: [-w for w in half[::-1]] + half, lambda o, t, a: T.ditch_cut(o, a), 2.85, "TrackDitch", (road_too,))
    half = [0.3, 0.56, 0.78, 1.0, 1.25, 1.6, 2.1, 2.6, 3.15, 3.4]
    ribbon("Road", T.ROAD, lines([(9.4, 60, 0.8), (60, T.ROAD.long, (1.0, 2.6))]), lambda v: [-w for w in half[::-1]] + [0.0] + half, lambda o, t, a: T.road_cut(o, t), 3.2, "TrackGround")
    parts.append((heap(), "TrackGround"))
    save(parts, "TrackGround", os.path.join(OUT, "track_ground.glb"))


def heap_high(a, b):
    r = np.hypot((a - HEAP[0]) / 5.3, (b - HEAP[1]) / 2.7) + 0.30 * (noise(a * 0.55, b * 0.55, 121) - 0.5) + 0.10 * (noise(a * 1.9, b * 1.9, 122) - 0.5)
    return 1.95 * np.clip(1 - r ** 1.7, -0.2, 1) * (0.72 + 0.5 * noise(a * 0.42, b * 0.6, 123)) + 0.12 * (noise(a * 2.6, b * 2.6, 124) - 0.5) + 0.20 * np.clip(1 - r, 0, 1) ** 0.5 * np.clip(noise(a * 1.7 + b * 0.8, b * 1.9 - a * 0.6, 126) - 0.52, 0, 1) * 2.6


def heap():
    """What the plough pushed up behind the hut all winter, and what has slid off the roof. By now it is mostly ice with gravel on it."""
    u, v = np.meshgrid(np.linspace(-1, 1, 73), np.linspace(-1, 1, 45))
    x, z = (HEAP[0] + 6.0 * u).ravel(), (HEAP[1] + 3.3 * v).ravel()

    def height(a, b):
        return T.pit(a, b) + heap_high(a, b)
    tint, _uv = cover(x, z)
    tint[:, 3] = 0.95
    dirty = np.clip(0.44 + 1.1 * (noise(x * 0.8, z * 0.8, 125) - 0.4), 0, 1)
    f = Field("Heap")
    f.grid(x.reshape(u.shape), height(x, z).reshape(u.shape), z.reshape(u.shape), T.normals(height, x, z, 0.12), (tint, np.stack([np.zeros(len(x)), 2.0 + dirty], 1), beside(len(x))))
    return f


# ---------------------------------------------------------------- water

def pools():
    """[(x, z, half its length, half its width, turn, level)] of what stands in the ruts, found where it would stand."""
    rng, found = random.Random(909), []

    def stands(line, s, off, half, wide, over):
        x, z = (float(q[0]) for q in line.place(s, off))
        way = line.way[int(s / line.pace) % len(line.at)]
        along = np.linspace(-half * 0.7, half * 0.7, 7)
        found.append((x, z, half, wide, math.atan2(way[1], way[0]), float(np.mean(T.ground(x + way[0] * along, z + way[1] * along))) + over))
    for s in np.arange(4, T.TRACK.long, 6.5):
        s = float(s) + rng.uniform(-2.0, 2.0)
        corner = float(T.TRACK.of(T.CORNER, s)[0])
        if rng.random() < 0.42 + 0.45 * corner:
            stands(T.TRACK, s, float(T.TRACK.of(T.RACING, s)[0]) + rng.choice((-1, 1)) * 0.74, rng.uniform(0.9, 2.4), rng.uniform(0.34, 0.52), 0.045 + 0.05 * corner)
    for s, side, half in ((13.4, -1, 1.5), (16.2, 1, 1.9), (22.0, -1, 1.2), (30.5, 1, 1.6), (41.0, -1, 2.2), (55.0, 1, 1.6), (71.0, 1, 1.8)):
        stands(T.ROAD, s, side * 0.78, half, 0.42, 0.040)
    return found


def lay(f, px, pz, level, deep, shape, runs):
    n = len(px)
    y = np.broadcast_to(np.where(deep > -0.02, level, np.asarray(level) - 0.03), (n,)).copy()
    f.grid(px.reshape(shape), y.reshape(shape), pz.reshape(shape), np.tile([0.0, 1.0, 0.0], (n, 1)), (np.ones((n, 4)) * 0.5, np.stack([deep, np.full(n, runs)], 1), np.zeros((n, 2))))


def water():
    f = Field("Pools")
    for x, z, half, wide, turn, level in pools():
        u, v = np.meshgrid(np.linspace(-1, 1, max(7, int(half * 9))), np.linspace(-1, 1, 8))
        a, b = u.ravel() * half, v.ravel() * wide
        px, pz = x + a * math.cos(turn) - b * math.sin(turn), z + a * math.sin(turn) + b * math.cos(turn)
        rim = np.maximum(np.abs(u.ravel()), np.abs(v.ravel()))
        lay(f, px, pz, level, np.where(rim > 0.999, -0.05, level - T.ground(px, pz)), u.shape, 0.0)
    brook = Field("Brook")
    ss, vv = np.meshgrid(np.arange(0, T.DITCH.long, 0.9), np.linspace(-0.95, 0.95, 8), indexing="ij")
    px, pz = T.DITCH.place(ss.ravel(), vv.ravel())
    off = T.DITCH.beside(px, pz)[0]
    level = T.WATER + 0.0016 * (px - T.CROSS_X)          # it runs west, and falls a hand's breadth on the way
    # Under the crossing it goes on through the pipe, narrower.
    bed = np.where(np.abs(px - T.CROSS_X) < 4.3, -0.56 - 0.235 + 0.6 * (np.abs(off) / 0.27) ** 2, T.pit(px, pz) + T.ditch_cut(off, px))
    lay(brook, px, pz, level, level - bed, ss.shape, 1.0)
    save([(f, "TrackWater"), (brook, "TrackWater")], "TrackWater", os.path.join(OUT, "track_water.glb"))


def woods():
    save([(t, "TrackWood") for t in growth.trees() + [growth.far(lambda x, z: T.one(min(max(x, -185), 185), min(max(z, -185), 165)))]], "TrackWoods", os.path.join(OUT, "track_woods.glb"))


def bits():
    save([(p, "TrackTyre" if p.name.startswith("Tyre") else "TrackWood") for p in growth.bits()], "TrackBits", os.path.join(OUT, "track_bits.glb"))


# ---------------------------------------------------------------- where they stand

class Stand:
    """Places that are taken, and how near something else may come."""

    def __init__(self):
        self.taken = {}

    def free(self, x, z, gap):
        i, j = int(x // 4), int(z // 4)
        return all((px - x) ** 2 + (pz - z) ** 2 >= gap * gap for a in (-1, 0, 1) for b in (-1, 0, 1) for px, pz in self.taken.get((i + a, j + b), ()))

    def take(self, x, z):
        self.taken.setdefault((int(x // 4), int(z // 4)), []).append((x, z))


# Those that somebody stands close to: round the hut, where the road comes in, at the ends of the ditch; and what has come up by itself in the infield.
BY_HAND = [("PineOld", -64.6, 24.4, 1.0), ("Birch", -61.2, 36.2, 1.0), ("FirWide", -50.0, 34.8, 1.05), ("PineTall", -46.8, 31.6, 0.95), ("BirchTwo", -42.0, 27.4, 1.0), ("FirSmall", -44.6, 26.4, 1.0), ("FirSmall", -48.4, 30.2, 0.7),
           ("PineTall", -30.0, 32.6, 1.0), ("FirThin", -26.8, 33.8, 1.0), ("Birch", -14.0, 31.2, 0.9), ("PineOld", 2.5, 32.4, 1.05), ("FirSmall", 0.4, 29.8, 1.25), ("BirchTwo", 19.6, 28.8, 1.1), ("FirWide", 36.5, 31.6, 1.1),
           ("PineTall", 41.5, 32.6, 1.0), ("Birch", 54.4, 17.2, 1.0), ("FirSmall", 56.2, 14.4, 1.1), ("BirchTwo", 60.8, 11.0, 0.9), ("PineOld", 57.5, 33.8, 1.0), ("FirSmall", 51.2, 30.0, 1.5), ("BirchTwo", -73.0, 8.8, 0.8),
           ("Birch", -77.4, 13.4, 1.05), ("FirSmall", -70.6, 11.8, 1.2), ("PineTall", -78.5, 24.0, 1.0), ("BirchTwo", -30.5, -41.8, 0.55), ("BirchTwo", -27.9, -40.4, 0.42), ("FirSmall", -34.0, -44.6, 1.2), ("Birch", 28.4, -44.8, 0.45),
           ("BirchTwo", 25.6, -43.0, 0.5), ("FirSmall", -52.4, -38.8, 0.9), ("PineTall", -55.8, -49.6, 0.30), ("PineTall", 41.0, -52.2, 0.26),
           # the pines for seed that they left when they felled in the west
           ("PineTall", -97, -9, 1.05), ("PineTall", -109, -24, 1.0), ("PineTall", -118, 4, 1.1), ("PineTall", -126, -14, 0.95), ("PineTall", -101, 15, 1.0), ("PineTall", -134, -38, 1.0), ("PineTall", -140, 12, 1.0), ("PineTall", -112, -44, 0.9)]


def plan_trees(rng, dice):
    rows, stand = [], Stand()

    def put(kind, x, z, size):
        stand.take(x, z)
        rows.append([KINDS.index(kind), x, z, rng.uniform(0, 360), size, rng.uniform(0.86, 1.14)])
    for entry in BY_HAND:
        put(*entry)
    xs, zs = dice.uniform(-128, 128, 9000), dice.uniform(-122, 82, 9000)
    for x, z, w, d, h, r in zip(xs, zs, wooded(xs, zs), T.outside_foot(xs, zs), T.wall_high(xs, zs), np.abs(T.ROAD.beside(xs, zs)[0])):
        if w < 0.72 or r < 4.6 or math.hypot(x - T.HUT[0], z - T.HUT[1]) < 8.5 or (x < -84 and z < 30):
            continue
        south = z > 30
        deep = z - 36 if south else d - 0.62 * h
        if deep > (36 if south else 17) or not stand.free(x, z, (2.5 if deep < 5 else 3.3) if south else (2.3 if deep < 4 else 3.4)):
            continue
        k = rng.random()
        if deep > 13 if south else (z < -50 or x > 90):
            put("FarFir" if k < 0.62 else "FarPine", x, z, rng.uniform(0.72, 1.12))
        else:
            put(next(kind for most, kind in ((0.22, "FirTall"), (0.40, "FirThin"), (0.52, "FirWide"), (0.74, "PineTall"), (0.84, "PineOld"), (0.94, "Birch"), (1.01, "FirSmall")) if k < most), x, z, rng.uniform(0.74, 1.12))
    # Along the top of the edge light comes in from the side, so it is small and dense there.
    for _ in range(230):
        x, z = (rng.uniform(-60, 74), rng.uniform(-104, -68)) if rng.random() < 0.62 else (rng.uniform(72, 94), rng.uniform(-70, -8))
        over = float((T.outside_foot(x, z) - 0.62 * T.wall_high(x, z))[0])
        if 0.0 < over < 5.5 and stand.free(x, z, 1.3):
            put(rng.choice(("FirSmall", "FirSmall", "BirchTwo", "Twiggy")), x, z, rng.uniform(0.6, 1.5))
    for _ in range(120):
        x, z = rng.uniform(-128, -87.5), rng.uniform(-52, 26)
        if stand.free(x, z, 1.5):
            put(rng.choice(("Stump", "Twiggy", "Twiggy", "FirSmall")), x, z, rng.uniform(0.7, 1.3))
    for _ in range(30):
        x, z = rng.uniform(-60, 48), rng.uniform(31.5, 37)
        if stand.free(x, z, 1.6) and abs(float(T.ROAD.beside(x, z)[0][0])) > 4 and math.hypot(x - HEAP[0], z - HEAP[1]) > 6:
            put("Twiggy", x, z, rng.uniform(0.6, 1.1))
    # And on the heaps in the middle of the track, where nobody has driven since the pit was closed.
    for x, z, n in ((-27, -39, 9), (-37, -48, 8), (27, -43, 8), (-51, -36, 6), (41, -50, 6), (3, -29, 5), (-6, -36, 4)):
        for _ in range(n):
            px, pz = x + rng.gauss(0, 3.4), z + rng.gauss(0, 2.1)
            if abs(float(T.TRACK.beside(px, pz)[0][0])) > 8.0 and stand.free(px, pz, 1.1):
                put(rng.choice(("Twiggy", "Twiggy", "Twiggy", "BirchTwo", "FirSmall")), px, pz, rng.uniform(0.5, 1.25))
    return rows


def plan_small(rng, dice):
    rows = []

    def drop(kind, x, z, size, sink=0.0, tone=None, tilt=0.0, up=0.0):
        rows.append([BITS.index(kind), float(x), float(z), up - sink, rng.uniform(0, 360), size, rng.uniform(0.85, 1.15) if tone is None else tone, tilt])
    # Tyres mark the inside of the corners. A shade of 2 or 3 is paint: white, or red.
    for i, s in enumerate(np.arange(0, T.TRACK.long, 2.15)):
        if float(T.TRACK.of(T.CORNER, s)[0]) < 0.42 or rng.random() < 0.10:
            continue
        inner = math.copysign(1.0, float(T.TRACK.of(T.TRACK.bend, s)[0]))
        x, z = (float(q[0]) for q in T.TRACK.place(s + rng.uniform(-0.25, 0.25), inner * (5.55 + rng.uniform(-0.16, 0.22))))
        if rng.random() < 0.13:
            drop("TyreTractor", x, z, rng.uniform(0.9, 1.05), sink=0.03, tone=1.0, tilt=rng.uniform(0, 5))
            continue
        for level in range(2 if rng.random() < 0.55 else 1):
            drop("Tyre" if rng.random() < 0.6 else "TyreFat", x + rng.uniform(-0.03, 0.03), z + rng.uniform(-0.03, 0.03), rng.uniform(0.94, 1.06), sink=0.025, up=level * 0.180,
                 tone=2 + i % 2 if level == 0 or rng.random() < 0.8 else 1.0, tilt=rng.uniform(0, 4))
    # The outside of the third corner has a wall of them, but for where somebody has gone through before.
    for i, s in enumerate(np.arange(T.TRACK.long - 47, T.TRACK.long - 4, 0.66)):
        if T.TRACK.long - 24.5 < s < T.TRACK.long - 15.5:
            continue
        x, z = (float(q[0]) for q in T.TRACK.place(s, -6.15 - 0.10 * math.sin(i * 0.7)))
        for level in range(1 + (i * 7 % 5 < 3) + (i * 5 % 7 < 2)):
            drop("TyreFat" if (i + level) % 3 else "Tyre", x + rng.uniform(-0.05, 0.05), z + rng.uniform(-0.05, 0.05), rng.uniform(0.95, 1.05), sink=0.03, up=level * 0.195, tone=2 if (i // 4) % 2 and level == 0 else rng.uniform(0.9, 1.2), tilt=rng.uniform(0, 5))
    # They mark the way in, and one was left in the ditch.
    for x, z, kind, paint, sink in ((3.5, -7.6, "TyreTractor", 2, 0.04), (10.6, -7.9, "TyreTractor", 2, 0.04), (3.1, -1.9, "TyreFat", 3, 0.03), (10.9, -1.7, "TyreFat", 3, 0.03), (-36.4, -4.7, "Tyre", 1.0, 0.10)):
        drop(kind, x, z, 1.0, sink=sink, tone=paint, tilt=18 if sink > 0.05 else 2)
    # Stones: under the walls most of them, and the big ones roll the furthest.
    for _ in range(430):
        a = rng.random()
        if a < 0.72:
            x, z = rng.uniform(-88, 76), rng.uniform(-88, 2)
            d, h = float(T.outside_foot(x, z)[0]), float(T.wall_high(x, z)[0])
            if not (-3.5 < d < 0.6 * h and h > 1.0):
                continue
            size = rng.uniform(0.18, 0.55) + (0.9 * rng.random() ** 3 if d < 1.5 else 0)
        elif a < 0.86:
            x, z = (float(q[0]) for q in T.DITCH.place(rng.uniform(0, T.DITCH.long), rng.uniform(-1.9, 2.2)))
            size = rng.uniform(0.14, 0.40)
            if abs(x - T.CROSS_X) < 5:
                continue
        else:
            x, z, size = rng.uniform(-62, 50), rng.uniform(-60, 34), rng.uniform(0.14, 0.42)
        if abs(float(T.TRACK.beside(x, z)[0][0])) < 5.4 + size or abs(float(T.ROAD.beside(x, z)[0][0])) < 2.6 or (-14 < x < 46 and -9 < z < 26 and rng.random() < 0.8) or (-24 < x < -9 and -2 < z < 10) or (20 < x < 50 and 1 < z < 19):
            continue
        drop(rng.choice(("StoneA", "StoneB", "StoneC")), x, z, size, sink=0.12 * size)
    # Straws: along the ditch, up the slope, in the infield. Where nobody walks.
    n, ditch = 15000, 2600
    xs, zs = dice.uniform(-84, 74, n), dice.uniform(-62, 40, n)
    a = T.DITCH.place(dice.uniform(0, T.DITCH.long, ditch), 0)
    xs[:ditch], zs[:ditch] = a[0] + dice.normal(0, 0.5, ditch), a[1] + np.where(dice.random(ditch) < 0.5, -1, 1) * dice.uniform(1.15, 2.6, ditch)
    hut = (np.abs(xs - T.HUT[0]) < 3.3) & (np.abs(zs - T.HUT[1]) < 2.3)
    keep = (cover(xs, zs)[1][:, 0] > 0.42) & (np.abs(T.TRACK.beside(xs, zs)[0]) > 5.7) & ~hut & (dice.random(n) < np.where(np.arange(n) < ditch, 1.0, 0.26))
    for x, z, near in zip(xs[keep], zs[keep], np.abs(T.DITCH.beside(xs, zs)[0])[keep]):
        drop("StrawLong" if rng.random() < (0.55 if near < 3.0 else 0.25) else "StrawShort", x, z, rng.uniform(0.7, 1.35))
    # Tussocks where one walks past at arm's length: up the slope to the hut, and on this side of the ditch. They stand in companies.
    n, slope = 9000, 6200
    xs, zs = np.where(np.arange(n) < slope, dice.uniform(-76, -24, n), dice.uniform(-24, 52, n)), np.where(np.arange(n) < slope, dice.uniform(-2, 33, n), dice.uniform(-3, 29, n))
    hut = (np.abs(xs - T.HUT[0]) < 3.4) & (np.abs(zs - T.HUT[1]) < 2.4)
    keep = (cover(xs, zs)[1][:, 0] > 0.45) & ~hut & (np.hypot((xs - HEAP[0]) / 6.4, (zs - HEAP[1]) / 3.6) > 1) & (np.abs(T.DITCH.beside(xs, zs)[0]) > 1.2) & (np.abs(T.TRACK.beside(xs, zs)[0]) > 5.7) & (dice.random(n) < np.clip(2.6 * (noise(xs * 0.55, zs * 0.55, 141) - 0.36), 0.05, 1))
    for x, z in zip(xs[keep], zs[keep]):
        drop("StrawMat", x, z, rng.uniform(0.7, 1.5), sink=0.0)
    xs, zs = dice.uniform(-82, 70, 900), dice.uniform(33, 47, 900)
    keep = (wooded(xs, zs) > 0.5) & (np.abs(T.ROAD.beside(xs, zs)[0]) > 3.2)
    for x, z in list(zip(xs[keep], zs[keep]))[:420]:
        drop("Heather", x, z, rng.uniform(0.7, 1.4))
    return rows


def underfoot():
    """What one walks on, a letter for each square metre: gravel, mud, straw (last year's grass), wood, puddle (or the ditch), old snow. For the sound of a step."""
    xs, zs = np.arange(-90, 80) + 0.5, np.arange(-90, 45) + 0.5
    xx, zz = np.meshgrid(xs, zs)
    x, z = xx.ravel(), zz.ravel()
    uv = cover(x, z)[1]
    kind = np.where(uv[:, 0] > 0.45, "s", np.where(uv[:, 0] < -0.42, "m", "g"))
    kind = np.where(wooded(x, z) > 0.5, "w", kind)
    kind = np.where((np.abs(T.DITCH.beside(x, z)[0]) < 0.75) & (np.abs(x - T.CROSS_X) > 3.6), "p", kind)
    for px, pz, half, _wide, _turn, _level in pools():
        kind = np.where(np.hypot(x - px, z - pz) < 0.5 * half, "p", kind)
    kind = np.where(np.hypot((x - HEAP[0]) / 5.0, (z - HEAP[1]) / 2.6) < 1, "o", kind)
    return {"from": [-90, -90], "rows": ["".join(row) for row in kind.reshape(xx.shape)]}


def plan():
    """Everything there are many of, and the lines and places the room needs.
    A tree is [kind, x, y, z, turn, size, shade]. A small thing is [kind, x, y, z, turn, size, shade, tilt]."""
    rng, dice = random.Random(4242), np.random.default_rng(99)
    trees, small = plan_trees(rng, dice), plan_small(rng, dice)
    for table in (trees, small):
        for row, y in zip(table, T.ground([r[1] for r in table], [r[2] for r in table])):
            if table is small:
                y += row.pop(3)
            row.insert(2, float(y))
    rounded = [[[r[0]] + [round(float(v), 3) for v in r[1:]] for r in table] for table in (trees, small)]

    def along(line, xz):
        return [[round(float(v), 3) for v in (x, y, z)] for (x, z), y in zip(xz, T.ground(xz[:, 0], xz[:, 1]))]
    s = np.arange(0, T.TRACK.long, 3.0)
    out = {"kinds": KINDS, "bits": BITS, "trees": rounded[0], "small": rounded[1], "track": along(T.TRACK, T.TRACK.at[::4]), "racing": along(T.TRACK, np.stack(T.TRACK.place(s, T.TRACK.of(T.RACING, s)), 1)),
           "ditch": along(T.DITCH, T.DITCH.at[::6]), "road": along(T.ROAD, T.ROAD.at[::6]), "long": round(T.TRACK.long, 3), "pipe": [[x, y, round(T.PIPE_Z, 3)] for x, y in T.PIPE], "pipe_inner": T.PIPE_INNER,
           "foot": T.FOOT, "underfoot": underfoot(), "hut": [T.HUT[0], T.HUT_FLOOR, T.HUT[1]], "hut_size": T.HUT_SIZE, "fence": fence_lines()}
    with open(PLAN, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, separators=(",", ":"))
    print("PLAN_OK %d trees, %d small things, track %.1f m" % (len(trees), len(small), T.TRACK.long))


# ---------------------------------------------------------------- the rope, and what else people have put here

def fence_lines():
    """The rope's stakes, as lines of [x, z]. The first two run along the track, with a gap where the cars go in and out. The other two are on the near side of the ditch."""
    rng, near, s = random.Random(61), [[]], T.TRACK.long - 57.0
    while s < T.TRACK.long + 86.0:
        x, z = (round(float(q[0]), 3) for q in T.TRACK.place(s, -6.85 + rng.uniform(-0.12, 0.12)))
        if s < 0.8 * T.TRACK.long and z < -38.5 or s > T.TRACK.long * 0.8 and x > 63.0:
            s += 2.0
            continue
        if 3.6 < x < 10.4 and z > -12:
            if near[-1]:
                near.append([])
        else:
            near[-1].append([x, z])
        s += rng.uniform(3.7, 4.6)
    near[0].append([10.45, -8.55])
    near[1].insert(0, [3.55, -8.5])
    # At both ends it goes on to where the gravel comes down.
    near[0][:0] = [[74.6, -41.0], [70.9, -41.6], [67.4, -41.2]]
    near[-1] += [[-83.2, -35.6], [-87.4, -35.0]]
    for x, end in ((-6.8, 1.0), (20.0, 45.5)):
        run = []
        while x < end:
            along = float(T.DITCH.beside(x, np.interp(x, T.DITCH.at[:, 0], T.DITCH.at[:, 1]))[1][0])
            run.append([round(float(q[0]), 3) for q in T.DITCH.place(along, 2.65 + rng.uniform(-0.1, 0.1))])
            x += rng.uniform(3.6, 4.5)
        near.append(run)
    # And one over the road, where the wood begins: whoever comes by car has paid Lasse there.
    near.append([[57.6, 19.6], [58.5, 22.7], [59.3, 26.6], [60.2, 30.4]])
    return near


def rope(m, corner, torn, gate, down):
    """The rope on its stakes. Two pieces of it can change, and are models of their own: the one by the crossing (`gate` up, `down` when it is let down),
    and the one that a car goes through (`corner` as it was, `torn` afterwards)."""
    rng, blue = random.Random(72), C["rope_blue"]
    faded = shade(mix(blue, C["old_white"], 0.35), 1.1)
    ends = {}

    def stake(to, x, z, h, lean):
        y = T.one(x, z)
        to.stick((x, y - 0.1, z), (x + lean[0], y + h, z + lean[1]), 0.030, 0.026, shade(C["pole"], rng.uniform(0.9, 1.5)) if rng.random() < 0.7 else shade(C["birch"], 0.85), 6)
        to.face([(x + lean[0] + 0.026 * math.cos(k * 1.047), y + h, z + lean[1] + 0.026 * math.sin(k * 1.047)) for k in range(6)][::-1], shade(C["log"], 0.9))
        tie = (x + lean[0] * 0.86, y + h * 0.86, z + lean[1] * 0.86)
        for k in range(2):
            to.stick(add(tie, (0, -0.012 + 0.018 * k, 0)), add(tie, (0, 0.002 + 0.018 * k, 0)), 0.036, 0.036, blue, 6)
        return tie

    def strip(to, p, d, wide=0.020, long=0.24, colour="old_white"):
        k = rng.uniform(-0.09, 0.09)
        out = (-d[2] * k, -long, d[0] * k)
        to.face([add(p, d, -wide), add(p, d, wide), add(add(p, d, wide * 1.3), out), add(add(p, d, -wide * 0.9), out, 0.92)], shade(C[colour], rng.uniform(0.8, 1.1)), grass=3.0)

    def span(to, a, b, colour, hang, chance):
        d = unit(sub(b, a))
        for t in range(6):
            p, q = (add(mix(a, b, u / 6), (0, -4 * hang * u / 6 * (1 - u / 6), 0)) for u in (t, t + 1))
            to.stick(p, q, 0.006, 0.006, colour, 4)
        # Strips of old curtain and sheet, so that nobody walks into it. More of them by the corner.
        for t in (0.22, 0.5, 0.78):
            if rng.random() < chance:
                strip(to, add(mix(a, b, t), (0, -4 * hang * t * (1 - t), 0)), d, 0.020, rng.uniform(0.16, 0.30), rng.choice(("old_white", "old_white", "old_red")))

    def along_ground(to, points, colour, r=0.007):
        """A rope that lies where it fell."""
        laid = [(x, T.one(x, z) + r + 0.012, z) for x, z in points]
        for a, b in zip(laid[:-1], laid[1:]):
            to.stick(a, b, r, r, colour, 4)

    for line_no, run in enumerate(fence_lines()):
        ties = []
        for x, z in run:
            goes = line_no == 0 and 10.6 < x < 19.0
            ties.append(stake(corner if goes else m, x, z, rng.uniform(0.98, 1.10), (rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07))))
        for i, (a, b) in enumerate(zip(ties[:-1], ties[1:])):
            goes = line_no == 0 and b[0] < 19.6
            span(corner if goes else m, a, b, faded if i % 3 else blue, 0.05 + 0.022 * math.dist(a, b) * rng.uniform(0.6, 1.8), 0.6 if line_no in (0, 3) else 0.34)
        if line_no == 0:
            ends["east"], ends["whole"] = ties[-1], ties[-4]
            gone = run[-3:-1]
        elif line_no == 1:
            ends["west"] = ties[0]
    # The way in for the cars: a rope with more strips than the others, and a board that says why.
    a, b = ends["west"], ends["east"]
    span(gate, a, b, blue, 0.16, 1.0)
    d = unit(sub(b, a))
    for t in (0.10, 0.34, 0.66, 0.90):
        strip(gate, add(mix(a, b, t), (0, -0.64 * t * (1 - t), 0)), d, 0.024, rng.uniform(0.20, 0.32), "old_red" if t in (0.34, 0.90) else "old_white")
    middle = add(mix(a, b, 0.5), (0, -0.16, 0))
    for s in (-1, 1):
        gate.stick(add(middle, d, s * 0.20), add(add(middle, d, s * 0.20), (0, -0.05, 0)), 0.003, 0.003, blue, 4)
    mill.board(gate, lambda u, v, w: add(add(middle, d, u), (0, v - 0.27, w)), (-0.31, 0.31), (0.0, 0.22), (-0.008, 0.008), shade(C["old_white"], 1.05), C["log"], rng)
    # Let down it hangs along its stake and lies in rings at the foot of it, with the board against the stake.
    foot = (a[0] - 0.02, a[2] + 0.10)
    down.stick(a, (foot[0], T.one(*foot) + 0.02, foot[1]), 0.006, 0.006, blue, 4)
    rings = [(foot[0] - 0.24 + (0.20 + 0.03 * math.sin(k * 0.9)) * math.cos(k * 0.55), foot[1] + 0.12 + (0.17 + 0.03 * math.cos(k * 0.7)) * math.sin(k * 0.55)) for k in range(34)]
    along_ground(down, [foot] + rings + [(foot[0] + 0.22, foot[1] + 0.32), (foot[0] + 0.40, foot[1] + 0.26)], blue)
    for k in (3, 9, 15, 22, 29):
        p = rings[k]
        y = T.one(*p) + 0.022
        turn = rng.uniform(0, 6.28)
        u, v = (0.11 * math.cos(turn), 0.11 * math.sin(turn)), (-0.022 * math.sin(turn), 0.022 * math.cos(turn))
        down.face([(p[0] + v[0], y, p[1] + v[1]), (p[0] - v[0], y, p[1] - v[1]), (p[0] + u[0] - v[0], y - 0.006, p[1] + u[1] - v[1]), (p[0] + u[0] + v[0], y - 0.006, p[1] + u[1] + v[1])], shade(C["old_red" if k in (9, 29) else "old_white"], 0.9))
    y = T.one(a[0] + 0.05, a[2] + 0.12)
    mill.board(down, lambda u, v, w: (a[0] - 0.04 + v * 0.10 + w, y - 0.01 + v * 0.99, a[2] + 0.10 + u + v * 0.05), (-0.02, 0.20), (0.0, 0.62), (0.040, 0.056), shade(C["old_white"], 1.0), C["log"], rng)
    # What is left when a car has been through: the end hangs from the stake that stood, two stakes lie, and the rope has gone with the car as far as it could.
    b = ends["whole"]
    y = T.one(b[0] - 0.12, b[2])
    torn.stick(b, (b[0] - 0.12, y + 0.02, b[2] + 0.05), 0.006, 0.006, blue, 4)
    along_ground(torn, [(b[0] - 0.12 - 0.36 * k, b[2] + 0.05 + 0.10 * k + 0.22 * math.sin(k * 1.1)) for k in range(9)], faded)
    for (x, z), (dx, dz) in zip(gone, ((0.62, 0.78), (-0.35, 0.94))):
        torn.stick((x, T.one(x, z) + 0.05, z), (x + dx, T.one(x + dx, z + dz) + 0.045, z + dz), 0.030, 0.026, shade(C["pole"], 1.2), 6)
        torn.face([(x + 0.12 * math.cos(q), T.one(x, z) + 0.014, z + 0.10 * math.sin(q)) for q in (k * math.pi / 4 for k in range(8))][::-1], shade(C["wet"], 0.5))


def concrete(m):
    """The pipe under the crossing. It has stuck out half a metre at both ends since somebody measured with his feet."""
    (x0, y0), (x1, y1) = T.PIPE
    z, n = T.PIPE_Z, 20
    ring = [(math.cos(2 * math.pi * k / n), math.sin(2 * math.pi * k / n)) for k in range(n + 1)]

    def tube(r, a, b, colour_a, colour_b, inward):
        rows = [[(x, lerp(y0, y1, (x - x0) / (x1 - x0)) + r * c, z + r * s) for c, s in ring] for x in (a, b)]
        tones = (colour_b, colour_a) if inward else (colour_a, colour_b)
        m.grid(rows[::-1] if inward else rows, lambda j, i: (tones[j], 0.0, 0.0))
    stained, wet = shade(C["concrete"], 0.85), shade(C["concrete"], 0.5)
    for a, b in ((x0, x0 + 1.6), (x1 - 1.6, x1)):
        tube(T.PIPE_OUTER, a, b, stained, stained, False)
    # Inside it is lightest at both ends.
    marks, light = [x0, x0 + 0.7, x0 + 2.2, x1 - 2.2, x1 - 0.7, x1], [1.0, 0.55, 0.16, 0.16, 0.55, 1.0]
    for i in range(5):
        tube(T.PIPE_INNER, marks[i], marks[i + 1], shade(wet, light[i]) + (light[i],), shade(wet, light[i + 1]) + (light[i + 1],), True)
    for (x, y), s in ((T.PIPE[0], -1), (T.PIPE[1], 1)):
        for (c, q), (c2, q2) in zip(ring[:-1], ring[1:]):
            pts = [(x, y + r * a, z + r * b) for r, a, b in ((T.PIPE_INNER, c, q), (T.PIPE_OUTER, c, q), (T.PIPE_OUTER, c2, q2), (T.PIPE_INNER, c2, q2))]
            m.face(pts if s < 0 else pts[::-1], shade(C["concrete"], 1.05 if c > -0.3 else 0.7))
    # Stones laid round the ends, so that the bank stays where it is.
    rng = random.Random(75)
    for side in (-1, 1):
        for dz, dy, size in ((-0.62, -0.70, 0.36), (0.60, -0.72, 0.38), (-0.56, -0.38, 0.32), (0.58, -0.40, 0.30), (-0.92, -0.44, 0.30), (0.95, -0.46, 0.33), (-0.30, -0.12, 0.28), (0.04, -0.10, 0.32), (0.38, -0.13, 0.27), (-0.68, -0.12, 0.26), (0.72, -0.14, 0.28)):
            rock(m, (T.CROSS_X + side * (3.72 - 0.30 * (dy + 0.7) + rng.uniform(-0.05, 0.05)), dy, z + dz), (size * rng.uniform(0.52, 0.80), size * rng.uniform(0.30, 0.52), size * rng.uniform(0.56, 0.84)), rng)


def rock(m, centre, half, rng):
    """Out of the pit: rounded below, split above, leaning on its neighbour, no two the same."""
    n, turn = rng.choice((6, 7, 9)), rng.uniform(0, 6)
    tone = shade(mix(C["boulder"], C["wet"], rng.uniform(0.05, 0.50)), rng.uniform(0.70, 1.10))
    lean, tilt, corners = (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), rng.uniform(0, 6), [rng.uniform(0.80, 1.16) for _ in range(9)]

    def at(k, v, r):
        a = turn + 2 * math.pi * k / n
        r *= corners[k] * rng.uniform(0.95, 1.05)
        return (centre[0] + half[0] * (r * math.cos(a) + lean[0] * v), centre[1] + half[1] * v * (1 + 0.38 * math.cos(a - tilt) * max(v, 0.0)), centre[2] + half[2] * (r * math.sin(a) + lean[1] * v))
    rows = [[at(k, v, r) for k in range(n)] for v, r in ((-1.0, 0.50), (-0.5, 0.95), (0.30, 1.0), (0.80, 0.80), (1.0, 0.52))]
    for row in rows:
        row.append(row[0])
    m.grid(rows[::-1], lambda j, i: (shade(tone, 1.1 - 0.16 * j), 0.0, 0.0), smooth=False)
    m.face(rows[-1][:-1][::-1], shade(tone, 1.12))


BENCHES = [(30.5, 1.2, 4, 3.4, "block"), (36.0, 0.8, -7, 2.7, "block"), (-23.6, 2.4, 58, 2.4, "block"), (-59.4, 22.6, 0, 1.6, "log")]
BARRELS = [(-13.6, 2.9, "old_white", "bag"), (43.6, 1.6, "rust", "ash"), (-51.2, 22.9, "old_red", "bag")]
SCREEN = (-47.0, -43.5, 28)


def benches(m):
    """Planks over what there was: blocks, and two ends of a log."""
    rng = random.Random(76)
    for x, z, yaw, long, legs in BENCHES:
        a, y = math.radians(yaw), T.one(x, z)

        def p(u, v, w, x=x, y=y, z=z, c=math.cos(a), s=math.sin(a)):
            return (x + c * u + s * w, y + v, z - s * u + c * w)
        for at in (-long * 0.36, long * 0.38):
            q = p(at, 0, 0)
            if legs == "block":
                m.box((q[0], q[1] + 0.19, q[2]), (0.20, 0.42, 0.40), shade(C["concrete"], rng.uniform(0.8, 1.0)), yaw=yaw + rng.uniform(-6, 6), foot=0.7)
            else:
                m.stick((q[0], q[1] - 0.05, q[2]), (q[0], q[1] + 0.40, q[2]), 0.15, 0.145, C["bark_pine"], 9)
        for w in (-0.115, 0.115):
            o = rng.uniform(-0.12, 0.12)
            mill.board(m, p, (-long / 2 + o, long / 2 + o), (0.40, 0.445), (w - 0.105, w + 0.105), shade(C["wood"], rng.uniform(0.8, 1.05)), shade(C["log"], 0.7), rng)


def barrels(m):
    """Oil drums, painted once. Two for what people throw away, and one that somebody makes a fire in."""
    rng = random.Random(77)
    for x, z, tone, top in BARRELS:
        y, r, h, n = T.one(x, z), 0.292, 0.87, 18
        round_ = [(math.cos(2 * math.pi * k / n), math.sin(2 * math.pi * k / n)) for k in range(n + 1)]
        rings = [(0.0, r), (0.012, r + 0.006), (0.03, r), (0.28, r), (0.30, r + 0.012), (0.32, r), (0.56, r), (0.58, r + 0.012), (0.60, r), (h - 0.02, r), (h, r + 0.008), (h, r - 0.012), (h - 0.30, r - 0.014)][::-1]
        spots = [[rng.random() for _ in range(n)] for _ in rings]

        def tint(j, i, tone=tone, spots=spots, rings=rings):
            v = rings[j][0]
            old = 1.1 * spots[j][i % n] ** 3 + (0.55 if v < 0.05 or v > h - 0.03 else 0.0) + (0.5 if tone == "rust" and v > 0.5 else 0.0)
            return (shade(mix(C[tone], C["rust"], min(1.0, old)), 0.35 if j < 1 else 1.0), 0.0, 0.0)
        m.grid([[(x + q * c, y + v - 0.02, z + q * s) for c, s in round_] for v, q in rings], tint)
        m.face([(x + (r - 0.015) * c, y + h - 0.30, z + (r - 0.015) * s) for c, s in round_[:-1]][::-1], shade(C["soil"], 0.5) if top == "ash" else (0.012, 0.012, 0.012))
        if top == "bag":
            # The bag's mouth, turned out over the edge, and what is in it: paper cups
            rows = [[(x + q * (1 + 0.03 * math.sin(k * 3.1)) * c, y + v + 0.02 * math.sin(k * 2.2), z + q * (1 + 0.03 * math.sin(k * 3.1)) * s) for k, (c, s) in enumerate(round_)] for v, q in ((h - 0.22, r + 0.02), (h - 0.02, r + 0.018), (h + 0.012, r), (h - 0.05, r - 0.03), (h - 0.26, r - 0.05))]
            for row in rows:
                row[-1] = row[0]
            m.grid(rows[::-1], lambda j, i: ((0.022, 0.024, 0.026), 0.0, 0.0))
            for _ in range(9):
                a, d = rng.uniform(0, 6.28), rng.uniform(0, 0.17)
                p = (x + d * math.cos(a), y + h - 0.25 + rng.uniform(0, 0.06), z + d * math.sin(a))
                m.stick(p, add(p, (rng.uniform(-0.07, 0.07), rng.uniform(0.02, 0.08), rng.uniform(-0.07, 0.07))), 0.027, 0.036, shade(C["old_white"], rng.uniform(0.7, 1.05)), 8)
        else:
            for _ in range(7):
                a = rng.uniform(0, 6.28)
                p = (x + 0.12 * math.cos(a), y + h - 0.28, z + 0.12 * math.sin(a))
                m.stick(p, add(p, (rng.uniform(-0.14, 0.14), rng.uniform(0.18, 0.40), rng.uniform(-0.14, 0.14))), 0.022, 0.018, shade(C["bark"], rng.uniform(0.3, 1.0)), 5)


def sorting_screen(m):
    """What they shook the gravel through. It was too heavy to take along when the pit was closed, and has rusted where it stood."""
    x, z, yaw = SCREEN
    y, c, s, rng = T.one(x, z), math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), random.Random(78)

    def p(u, v, w):
        return (x + u * c + w * s, y + v, z - u * s + w * c)

    def rust():
        return shade(C["rust"], rng.uniform(0.75, 1.35))

    def beam(p0, p1, r=0.055, sides=4):
        m.stick(p(*p0), p(*p1), r, r, rust(), sides)
    top, low = 3.3, 1.15
    for w in (-1.1, 1.1):
        for a, b, r in (((-1.9, -0.2), (-1.9, top), 0.075), ((1.9, -0.3), (1.9, low), 0.075), ((-1.9, 0.5), (1.9, low - 0.1), 0.055), ((-1.9, top), (2.4, low - 0.15), 0.085), ((-1.9, 1.6), (0.1, top - 1.08), 0.055)):
            beam((*a, w), (*b, w), r)
    for t in np.linspace(0, 1, 12):
        u, v = lerp(-1.9, 2.4, t), lerp(top, low - 0.15, t)
        beam((u, v, -1.1), (u, v, 1.1), 0.020)
    for w in np.linspace(-1.05, 1.05, 24):
        if rng.random() < 0.86:
            beam((-1.9, top + 0.03, w), (2.4, low - 0.12, w), 0.008, 3)
    # The hopper on top, with one side gone
    for w0, w1, u0, u1 in ((-1.1, 1.1, -2.7, -2.7), (-1.1, -1.1, -2.7, -1.5), (1.1, 1.1, -1.5, -2.7)):
        m.face([p(u0 * 0.93, top - 0.1, w0 * 0.8), p(u1 * 0.93, top - 0.1, w1 * 0.8), p(u1, top + 0.85, w1 * 1.15), p(u0, top + 0.85, w0 * 1.15)], [rust(), rust(), rust(), rust()])
    # And the heap that was under it when they went home
    n = 12
    edge = [(0.3 + 1.5 * (1 + 0.14 * math.sin(3 * e + 1)) * math.cos(e), -0.05, 1.5 * (1 + 0.14 * math.sin(3 * e + 1)) * math.sin(e)) for e in (2 * math.pi * k / n for k in range(n + 1))]
    for a, b in zip(edge[:-1], edge[1:]):
        m.face([p(0.2, 0.82, 0.05), p(*b), p(*a)], [C["sand_pale"], shade(C["sand"], 0.8), shade(C["sand"], 0.8)], smooth=True)


def fence():
    m, corner, torn, gate, down, pipe, left = (Mesh(name, seed) for name, seed in (("Rope", 71), ("RopeCorner", 81), ("RopeTorn", 82), ("GateRope", 83), ("GateRopeDown", 84), ("Pipe", 73), ("Left", 74)))
    rope(m, corner, torn, gate, down)
    concrete(pipe)
    for make in (benches, barrels, sorting_screen):
        make(left)
    save([(part, "TrackPosts") for part in (m, corner, torn, gate, down, pipe, left)], "TrackFence", os.path.join(OUT, "track_fence.glb"))


if __name__ == "__main__":
    for _name, _make in {"track_ground": ground, "track_water": water, "track_woods": woods, "track_bits": bits, "track_fence": fence, "track_plan": plan}.items():
        if not ONLY or _name in ONLY:
            _make()
