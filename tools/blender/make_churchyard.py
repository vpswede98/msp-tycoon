"""The churchyard at dawn after the first snow. Exports five models, all in the room's own coordinates.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_churchyard.py      (ONLY=churchyard_gate: only that one)

churchyard_ground.glb   Snow 4 to 7 cm deep, the gravel path, the side path, one line of footprints, the road.
churchyard_wall.glb     Granite fieldstone round three sides. One stone has fallen out at x -4.3 and lies below.
churchyard_gate.glb     Two granite posts and two wrought-iron leaves, LeafL and LeafR, each with its origin at the hinge.
                        The left stands open 78 degrees, the right 11: it is stuck in the snow.
churchyard_stones.glb   Thirty stones by name (A1 to D6, B6 is Reijo's) and nine low ones behind. Each is a part with its origin
                        on the ground under it, with its snow as a part of its own (A1_Snow) and a marker A1_Text.
churchyard_trees.glb    Three limes inside, two birches and five spruces outside, and the wood.

Metres, x right, y up, the gate at z 0, the road toward +z and the graves toward -z. Ground, wall and trees carry their
colours in the corners (outside_kit.py), material Outside. The gate and the stones are for close up: kit.py, bevels.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
IN_REPO = os.path.exists(os.path.join(HERE, "kit.py"))
sys.path.insert(0, HERE if IN_REPO else os.environ["MSP_KIT_DIR"])

import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import kit  # noqa: E402
from outside_kit import C, Mesh, bare_tree, lerp, mix, noise, save, shade, spread, spruce, step, to_line, tree_line, tuft  # noqa: E402

OUT = os.environ.get("MSP_OUT_DIR") or (kit.out_dir(sys.argv) if IN_REPO else os.path.join(HERE, "..", "models"))
os.makedirs(OUT, exist_ok=True)
for _name, _value in {"GraveBlack": ("#2B2C2E", 0.0, 0.35, 0.0, 1.0), "GraveIron": ("#26272A", 0.6, 0.6, 0.0, 1.0), "GraveWarm": ("#7D7168", 0.0, 0.8, 0.0, 1.0), "GraveSnow": ("#C3CFDB", 0.0, 0.9, 0.0, 1.0),
                      "GraveGranite": ("#7B7974", 0.0, 0.8, 0.0, 1.0), "GraveGilt": ("#9C8146", 0.7, 0.45, 0.0, 1.0), "GraveRust": ("#5E3D2C", 0.1, 0.85, 0.0, 1.0)}.items():
    kit.MATERIALS.setdefault(_name, _value)

# ---------------------------------------------------------------- the plan

PATH = [(0.0, 3.4), (0.0, -4.0), (0.35, -8.0), (0.9, -13.0), (1.0, -16.5)]
SIDE = [(0.30, -7.4), (-3.4, -7.35), (-7.4, -7.5)]
TO_REIJO = [(0.55, -3.35), (1.15, -3.72), (1.80, -3.90), (2.45, -3.98), (2.95, -4.05)]
POST = 1.05

# name: (kind, x, z, yaw, wide, high, material, what is its own)
STONES = {
    "A1": ("slab", -6.1, -2.50, 3, 0.66, 0.74, "StoneGrey", {"top": "flat"}),
    "A2": ("round", -4.7, -2.75, -2, 0.50, 0.78, "GraveGranite", {}),
    "A3": ("rough", -3.2, -2.45, 1, 0.62, 0.70, "GraveWarm", {"seed": 3}),
    "A4": ("low", -1.9, -2.70, 4, 0.50, 0.25, "GraveGranite", {}),
    "A5": ("round", 1.8, -2.60, -3, 0.56, 0.86, "StoneGrey", {"kerb": 1.5}),
    "A6": ("iron", 3.1, -2.40, 6, 0.62, 1.12, "GraveIron", {}),
    "A7": ("slab", 4.5, -2.85, 0, 0.60, 0.92, "GraveBlack", {"top": "shoulders", "cross": 1}),
    "A8": ("rough", 6.3, -2.50, -4, 0.70, 0.62, "StoneGrey", {"seed": 8}),
    "B1": ("rough", -6.6, -4.90, 2, 0.58, 0.82, "GraveGranite", {"seed": 11}),
    "B2": ("slab", -5.2, -5.15, -3, 0.78, 0.64, "GraveWarm", {"top": "slope"}),
    "B3": ("iron", -3.9, -4.80, -7, 0.56, 0.98, "GraveIron", {"bent": 5.0}),
    "B4": ("round", -2.4, -5.05, 2, 0.52, 0.72, "GraveBlack", {"cross": 1}),
    "B5": ("slab", 1.7, -5.10, 3, 0.58, 0.80, "GraveGranite", {"top": "flat"}),
    "B6": ("low", 3.0, -4.90, -4, 0.54, 0.27, "StoneGrey", {}),
    "B7": ("round", 4.4, -5.20, 1, 0.48, 0.80, "GraveWarm", {}),
    "B8": ("slab", 6.0, -4.85, -2, 0.92, 0.70, "StoneGrey", {"top": "shoulders", "kerb": 1.7}),
    "C1": ("slab", -6.3, -9.50, 0, 0.56, 0.98, "GraveBlack", {"top": "slope", "cross": -1}),
    "C2": ("round", -4.9, -9.25, 4, 0.58, 0.70, "GraveGranite", {}),
    "C3": ("rough", -3.3, -9.60, -2, 0.66, 0.76, "StoneGrey", {"seed": 19}),
    "C4": ("stake", -2.1, -9.30, 9, 0.12, 0.46, "GraveIron", {}),
    "C5": ("slab", 2.3, -9.40, -2, 0.64, 0.84, "GraveWarm", {"top": "shoulders"}),
    "C6": ("rough", 3.9, -9.65, 3, 0.56, 0.60, "GraveGranite", {"seed": 23}),
    "C7": ("round", 5.4, -9.30, -5, 0.54, 0.88, "StoneGrey", {"cross": 1}),
    "C8": ("slab", 6.7, -9.55, 1, 0.70, 0.66, "GraveGranite", {"top": "flat"}),
    "D1": ("rough", -5.6, -12.10, 2, 0.72, 0.68, "GraveWarm", {"seed": 29}),
    "D2": ("slab", -4.0, -11.80, -3, 0.60, 0.86, "StoneGrey", {"top": "slope"}),
    "D3": ("round", -2.3, -12.20, 1, 0.50, 0.76, "GraveGranite", {}),
    "D4": ("slab", 2.6, -11.90, 5, 0.84, 0.72, "GraveBlack", {"top": "flat", "cross": -1}),
    "D5": ("rough", 4.2, -12.20, -4, 0.52, 0.86, "GraveGranite", {"seed": 31, "lean": 7.0}),
    "D6": ("slab", 5.8, -11.85, 0, 0.58, 0.78, "GraveWarm", {"top": "shoulders"}),
    # behind, where the oldest are, and nobody has put them in rows
    "E1": ("low", -9.3, -15.4, 8, 0.56, 0.28, "StoneGrey", {}), "E2": ("low", -4.6, -16.9, -6, 0.48, 0.24, "GraveGranite", {}), "E3": ("low", -1.7, -15.2, 3, 0.52, 0.26, "GraveWarm", {}),
    "E4": ("low", 3.4, -16.2, -9, 0.50, 0.27, "GraveGranite", {}), "E5": ("low", 7.6, -17.8, 5, 0.58, 0.25, "StoneGrey", {}), "E6": ("low", -7.4, -20.1, 11, 0.50, 0.27, "GraveWarm", {}),
    "E7": ("low", 0.4, -20.8, -4, 0.54, 0.24, "StoneGrey", {}), "E8": ("low", 5.1, -22.3, 7, 0.46, 0.26, "GraveGranite", {}), "E9": ("low", -3.2, -23.6, -12, 0.55, 0.28, "GraveGranite", {}),
}
LIMES = [(-8.6, -6.0), (8.9, -3.4), (8.2, -14.0)]
# x, z, height, reach, seed, thin, lean, snow
SPRUCES = [(-16.6, -3.6, 8.6, 2.0, 141, 0.93, 0.008, 0.22), (-17.4, -15.2, 11.2, 2.4, 142, 0.92, -0.006, 0.17), (16.7, -8.8, 10.1, 2.2, 143, 0.94, 0.005, 0.20),
           (17.9, -20.6, 7.4, 1.8, 144, 0.90, -0.012, 0.26), (-6.2, -28.9, 10.4, 2.3, 145, 0.93, 0.004, 0.19)]
BIRCHES = [(16.2, 1.6, 151), (4.6, -28.3, 152)]

# where each foot came down, going there; she stood still at the end
PRINTS = []
_walked, _side = 0.0, 1
_rng = random.Random(77)
for (_ax, _az), (_bx, _bz) in zip(TO_REIJO[:-1], TO_REIJO[1:]):
    _long = math.hypot(_bx - _ax, _bz - _az)
    while _walked < _long:
        _t = _walked / _long
        _ux, _uz = (_bx - _ax) / _long, (_bz - _az) / _long
        _off = _side * 0.075 + _rng.uniform(-0.015, 0.015)
        PRINTS.append((lerp(_ax, _bx, _t) - _uz * _off, lerp(_az, _bz, _t) + _ux * _off, _ux + _uz * _side * 0.12, _uz - _ux * _side * 0.12))
        _side = -_side
        _walked += _rng.uniform(0.44, 0.56)
    _walked -= _long
PRINTS += [(2.87, -4.13, 0.05, -1.0), (3.06, -4.10, 0.16, -0.98)]


def print_at(x, z):
    """How deep a shoe has gone down here, 0 to 1."""
    deep = 0.0
    for px, pz, ux, uz in PRINTS:
        dx, dz = x - px, z - pz
        if abs(dx) > 0.25 or abs(dz) > 0.25:
            continue
        along, across = (dx * ux + dz * uz) / 0.150, (dx * uz - dz * ux) / (0.056 if dx * ux + dz * uz > 0 else 0.046)
        deep = max(deep, 1.0 - step(0.75, 1.25, math.hypot(along, across)))
    return deep


def on_path(x, z):
    """1 on the gravel, 0 beside it."""
    edge = 0.10 * noise(z * 1.7 + x, 3.3, 5) - 0.05
    a = 1.0 - step(0.62, 0.92, to_line(PATH, x, z)[0] + edge)
    b = 1.0 - step(0.36, 0.62, to_line(SIDE, x, z)[0] + edge)
    # in front of the gate it widens: they turn the cars there
    c = (1.0 - step(1.6, 2.7, abs(x) - 0.5 * max(0.0, z - 1.0))) * step(0.7, 1.4, z)
    return max(a, b * 0.85, c)


def ground_y(x, z):
    y = 0.055 + 0.040 * (noise(x * 0.31, z * 0.31, 1) - 0.5) + 0.022 * (noise(x * 1.1, z * 1.1, 2) - 0.5) + 0.010 * (noise(x * 3.3, z * 3.3, 3) - 0.5)
    way = on_path(x, z)
    y = lerp(y, 0.008 + 0.014 * noise(x * 2.3, z * 2.3, 4), way)
    # snow lies against what stands up: the wall, the stones, the trees; and the shut leaf of the gate has a bank before it
    if abs(x) > 1.2 and z > -0.9:
        y += 0.060 * math.exp(-((abs(z) - 0.30) / 0.22) ** 2) * (0.5 + noise(x * 0.9, 1.0, 6)) * (1.0 - step(13.6, 14.6, abs(x)))
    if z < 0.4:
        y += 0.060 * math.exp(-((abs(abs(x) - 14.0) - 0.30) / 0.24) ** 2) * (0.5 + noise(z * 0.9, 2.0, 6))
    for _kind, sx, sz, *_rest in STONES.values():
        d = math.hypot(x - sx, z - sz)
        if d < 1.0:
            y += 0.028 * math.exp(-(d / 0.42) ** 2)
    for tx, tz in LIMES:
        y += 0.09 * math.exp(-(math.hypot(x - tx, z - tz) / 0.55) ** 2)
    y += 0.055 * math.exp(-((x - 0.52) / 0.34) ** 2 - ((z + 0.20) / 0.16) ** 2)
    y -= 0.054 * print_at(x, z)
    # the road is lower, with a ditch before it and a ploughed edge
    y -= 0.10 * math.exp(-((z - 4.3) / 0.45) ** 2) * step(2.4, 3.6, abs(x))
    y = lerp(y, -0.02, step(4.7, 5.3, z) * (1 - step(10.2, 10.8, z)))
    y += 0.13 * (0.5 + noise(x * 0.8, 7.0, 8)) * math.exp(-((z - 5.0) / 0.26) ** 2) * step(2.4, 3.2, abs(x))
    # outside the wall it falls off a little, and rises toward the wood
    y += 0.9 * step(29.0, 46.0, math.hypot(x, z + 10.0))
    return y


def ground_colour(x, z):
    tone = 0.80 + 0.30 * noise(x * 0.7, z * 0.7, 11) + 0.20 * noise(x * 4.0, z * 4.0, 12)
    colour, grass, hold = shade(mix(C["grass"], C["straw"], 0.35 * noise(x * 0.5, z * 0.5, 14)), tone), 1.0, 0.62 + 0.25 * noise(x * 0.4, z * 0.4, 13)
    way = on_path(x, z)
    if way > 0.0:
        # Snow in the hollows of the gravel, more in the middle where nobody walks beside anybody
        d = to_line(PATH, x, z)[0]
        worn = math.exp(-((d - 0.34) / 0.22) ** 2)
        bare = 0.17 - 0.24 * worn + 0.16 * (noise(x * 2.2, z * 1.3, 15) - 0.45)
        colour, grass, hold = mix(colour, shade(C["gravel"], 0.75 + 0.45 * noise(x * 6, z * 6, 16)), way), grass * (1 - way), lerp(hold, max(0.0, bare), step(0.35, 0.80, way))
    if z > 4.6:
        road = step(4.9, 5.3, z) * (1 - step(10.2, 10.7, z))
        ruts = max(math.exp(-((z - r) / 0.34) ** 2) for r in (6.1, 7.5, 8.3, 9.7))
        colour, grass, hold = mix(colour, shade(C["asphalt"], tone), road), grass * (1 - road), lerp(hold, 0.30 - 0.40 * ruts, road)
        hold = max(0.0, hold)
    for tx, tz, _high, reach, *_rest in SPRUCES:
        on = 1 - step(reach * 0.4, reach * 1.1, math.hypot(x - tx, z - tz))
        colour, hold = shade(mix(colour, C["needles"], on), 1 - 0.45 * on), hold * (1 - 0.8 * on)
    foot = print_at(x, z)
    # pressed down, and not trodden through: the snow stays in the print
    colour, hold = mix(colour, C["soil"], 0.7 * foot), lerp(hold, max(hold, 0.75), step(0.0, 0.5, foot))
    around = sum(ground_y(x + dx, z + dz) for dx, dz in ((0.14, 0), (-0.14, 0), (0, 0.14), (0, -0.14))) / 4
    sky = max(0.45, min(1.0, 0.95 + 7.0 * (ground_y(x, z) - around))) * (1 - 0.30 * foot)
    if abs(z) < 1.0 and 1.0 < abs(x) < 14.4:
        sky *= 1 - 0.28 * (1 - step(0.25, 0.9, abs(z)))
    if abs(abs(x) - 14.0) < 1.0 and z < 0:
        sky *= 1 - 0.28 * (1 - step(0.25, 0.9, abs(abs(x) - 14.0)))
    for _kind, sx, sz, *_rest in STONES.values():
        sky *= 1 - 0.25 * math.exp(-(math.hypot(x - sx, z - sz) / 0.36) ** 2)
    return colour + (sky,), grass, hold


def lines(lo, hi, near_lo, near_hi, fine, first, grow, extra):
    """Close together where people walk, closer still in `extra` (from, to, step), and further apart away from it."""
    out = set(spread(lo, near_lo, near_lo, first, grow)) | set(spread(near_hi, hi, near_hi, first, grow))
    n = int(round((near_hi - near_lo) / fine))
    out |= {near_lo + fine * i for i in range(n + 1)}
    a, b, small = extra
    out = {v for v in out if not a - 0.03 < v < b + 0.03} | {a + small * i for i in range(int(round((b - a) / small)) + 1)}
    return sorted(out)


def ground():
    xs = lines(-46.0, 46.0, -7.8, 7.8, 0.24, 0.28, 1.17, (-1.26, 3.24, 0.045))
    zs = lines(-48.0, 15.0, -13.4, 5.4, 0.15, 0.28, 1.17, (-4.32, -3.24, 0.036))
    m = Mesh("Ground", 301)
    rows = [[(x, ground_y(x, z), z) for x in xs] for z in zs]
    m.grid(rows, lambda j, i: ground_colour(xs[i], zs[j]))
    t = Mesh("Straws", 302)
    rng = random.Random(303)
    # Straws that the mower did not get at: along the wall, round the stones, in the ditch
    for _ in range(170):
        side = rng.choice((-1, 1))
        x, z = side * rng.uniform(1.4, 13.4), rng.choice((-1, 1)) * rng.uniform(0.34, 0.62)
        tuft(t, x, ground_y(x, z), z, rng.uniform(0.09, 0.24), rng, "straw", rng.randint(3, 7), 0.004)
    for name, (kind, sx, sz, *_rest) in STONES.items():
        for _ in range(rng.randint(1, 5) if kind != "stake" else 7):
            x, z = sx + rng.uniform(-0.36, 0.36), sz + rng.choice((-1, 1)) * rng.uniform(0.13, 0.24)
            if name != "B6" or z < sz:
                tuft(t, x, ground_y(x, z), z, rng.uniform(0.07, 0.15), rng, "straw", rng.randint(2, 5), 0.0035)
    for _ in range(120):
        x, z = rng.choice((-1, 1)) * rng.uniform(3.0, 16.0), rng.uniform(3.7, 4.6)
        tuft(t, x, ground_y(x, z), z, rng.uniform(0.18, 0.46), rng, "straw", rng.randint(4, 8), 0.005)
    # leaves of the limes, the last to fall, on top of the snow
    for _ in range(210):
        tx, tz = LIMES[rng.randrange(3)]
        a, d = rng.uniform(0, 6.283), 0.5 + abs(rng.gauss(0, 1.9))
        x, z = tx + d * math.cos(a), tz + d * math.sin(a)
        if abs(x) > 13.4 or z > -0.5:
            continue
        s, turn, y = rng.uniform(0.022, 0.040), rng.uniform(0, 6.283), ground_y(x, z) + 0.006
        pts = [(x + s * k * math.cos(turn + q), y + rng.uniform(0.0, 0.012), z + s * k * math.sin(turn + q)) for k, q in ((1.2, 0.0), (0.9, 1.2), (0.8, 2.5), (0.8, 3.8), (0.9, 5.0))]
        t.face(pts[::-1], shade((0.16, 0.088, 0.034), rng.uniform(0.5, 1.2)))
    save([(m, "Outside"), (t, "Outside")], "ChurchyardGround", os.path.join(OUT, "churchyard_ground.glb"))


# ---------------------------------------------------------------- the wall

def fieldstone(m, centre, half, yaw, rng, colour, fine=True, roll=0.0, hold=0.55, round_=0.42):
    """A stone out of the ground: something between a box and an egg, with flat places. `fine` has three points along an edge, not two."""
    cuts = (-1.0, 0.0, 1.0) if fine else (-1.0, 1.0)
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    at = {}
    for a in cuts:
        for b in cuts:
            for d in cuts:
                if fine and a == b == d == 0.0:
                    continue
                long = math.sqrt(a * a + b * b + d * d)
                k = lerp(1.0, 1.0 / long, round_ if fine else 0.18) * rng.uniform(0.93, 1.06)
                x, y, z = a * k * half[0], b * k * half[1], d * k * half[2]
                x, y = x * cr - y * sr, x * sr + y * cr
                at[(a, b, d)] = (centre[0] + c * x + s * z, centre[1] + y, centre[2] - s * x + c * z)

    def tint(p):
        """Darker below, where the frost and the moss are, and between the stones."""
        t = (p[1] - centre[1]) / half[1]
        return shade(colour, 0.80 + 0.20 * t) + (0.72 + 0.28 * max(0.0, min(1.0, 0.5 + 0.5 * t)),)
    n = len(cuts) - 1
    for axis in range(3):
        for sign in (-1.0, 1.0):
            u, v = [q for q in range(3) if q != axis]
            for i in range(n):
                for j in range(n):
                    quad = []
                    for p, q in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        key = [0.0, 0.0, 0.0]
                        key[axis], key[u], key[v] = sign, cuts[p], cuts[q]
                        quad.append(at[tuple(key)])
                    if (sign > 0) == (axis == 1):
                        quad.reverse()
                    m.face(quad, [tint(p) for p in quad], hold)


GRANITE = [shade(kit.srgb(h), 1.0) for h in ("#6F6D69", "#7D7A74", "#625F5C", "#86796D", "#74706E", "#5A5B5C", "#8B8882")]
FALLEN = (-4.30, 0.40)


def wall_run(m, cap, a, b, seed, fine_to=99.0, thick=0.55, high=0.85):
    """Dry stone in three courses, big ones below. `fine_to`: further along than this the stones are plain."""
    rng = random.Random(seed)
    long = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uz = (b[0] - a[0]) / long, (b[1] - a[1]) / long
    yaw = math.degrees(math.atan2(-uz, ux))
    place = lambda s, w: (a[0] + ux * s - uz * w, a[1] + uz * s + ux * w)  # noqa: E731
    along_x = abs(ux) > 0.5
    # what is seen in the cracks: earth, and black
    core = shade(C["soil"], 0.45)
    x, z = place(long / 2, 0)
    m.box((x, 0.27, z), (long, 0.54, thick * 0.62), core, yaw=yaw)
    missing = []
    level = [(0.00, 0.335), (0.300, 0.590), (0.560, high - 0.02)]
    for course, (y0, y1) in enumerate(level):
        s = rng.uniform(-0.12, 0.0)
        while s < long - 0.05:
            wide = rng.uniform(*((0.38, 0.66), (0.28, 0.52), (0.30, 0.58))[course])
            if long - s - wide < 0.20:
                wide = long - s + 0.02
            mid = s + wide / 2
            x, z = place(mid, 0.0)
            if course == 2 and along_x and abs(x - FALLEN[0]) < wide / 2 + 0.02 and not missing:
                missing.append((s, s + wide))
                s += wide
                continue
            top = y1 + rng.uniform(-0.035, 0.030)
            colour = shade(rng.choice(GRANITE), rng.uniform(0.80, 1.12))
            fine = mid < fine_to
            if not fine and course == 2:
                wide += 0.02
            # now and then two small ones where a big one did not fit
            if fine and wide > 0.48 and rng.random() < 0.28:
                half = (top - y0) / 2
                for k, yy in enumerate((y0 + half * 0.5, y0 + half * 1.5)):
                    fieldstone(m, (x, yy, z), (wide * 0.52, half * 0.56, thick * rng.uniform(0.47, 0.52)), yaw + rng.uniform(-3, 3), rng, shade(colour, rng.uniform(0.85, 1.1)), True, rng.uniform(-3, 3), hold=0.3)
            else:
                fieldstone(m, (x, (y0 + top) / 2, z), (wide * 0.53, (top - y0) * 0.54, thick * rng.uniform(0.47, 0.54)), yaw + rng.uniform(-4, 4), rng, colour, fine, rng.uniform(-4, 4), hold=0.7 if course == 2 else 0.3)
            s += wide
    # the snow on it: thick in the middle, nothing at the edges, broken off here and there
    gap = missing[0] if missing else None
    pieces = [(0.0, long, False)] if gap is None else [(0.0, gap[0] + 0.03, False), (gap[0] + 0.04, gap[1] - 0.04, True), (gap[1] - 0.03, long, False)]
    for s0, s1, low in pieces:
        if not low:
            x, z = place((s0 + s1) / 2, 0)
            m.box((x, 0.63, z), (s1 - s0 - 0.12, 0.20, thick * 0.60), core, yaw=yaw)
        count = max(4, int((s1 - s0) / (0.16 if fine_to > 1 else 0.4)))
        rows = []
        for i in range(count + 1):
            s = lerp(s0, s1, i / count)
            x, z = place(s, 0)
            lump = noise(s * 1.7, seed * 0.37, 21)
            end = 0.35 + 0.65 * min(1.0, min(i, count - i) / 1.5)
            deep = (0.030 + 0.050 * lump + 0.018 * noise(s * 6.0, 2.0, 22)) * end
            base = 0.575 if low else high - 0.045 + 0.03 * noise(s * 2.4, 5.0, 23)
            row = []
            for w, up, under in ((-0.52, 0.0, 0.035), (-0.47, 0.62, 0.0), (-0.24, 0.95, 0.0), (0.05, 1.05, 0.0), (0.29, 0.90, 0.0), (0.46, 0.55, 0.0), (0.51, 0.0, 0.035)):
                w = (w + 0.05 * (noise(s * 2.2 + w * 9, 1.0, 24) - 0.5)) * (0.80 if low else 1.0)
                px, pz = place(s, w * thick)
                row.append((px, base + deep * up - under * (0.4 + lump), pz))
            rows.append(row)
        cap.grid(rows if (ux + uz) > 0 else rows[::-1], lambda j, i: (C["snow"] + (0.92 if 0 < i < 6 else 0.70,), 0.0, 1.1))
        for end in (rows[0], rows[-1]):
            cap.face(end, shade(C["snow"], 0.95), 1.1)


def wall():
    near, far, cap = Mesh("Wall", 311), Mesh("WallSides", 312), Mesh("WallSnow", 313)
    wall_run(near, cap, (-14.0, 0.0), (-1.14, 0.0), 411)
    wall_run(near, cap, (1.14, 0.0), (14.0, 0.0), 412)
    for x, seed in ((-14.0, 413), (14.0, 414)):
        wall_run(far, cap, (x, -0.05), (x, -13.0), seed, fine_to=8.0)
        wall_run(far, cap, (x, -13.0), (x, -26.0), seed + 10, fine_to=0.0)
    # The one that fell. It has lain there since before the snow: it wears a cap too.
    rng = random.Random(415)
    x, z = FALLEN[0] + 0.16, FALLEN[1] + 0.26
    fieldstone(near, (x, ground_y(x, z) + 0.075, z), (0.235, 0.130, 0.200), 31, rng, GRANITE[3], True, 14, hold=0.0)
    y = ground_y(x, z)
    rows = []
    for k, (r, h) in enumerate(((1.0, 0.145), (0.86, 0.196), (0.48, 0.232), (0.02, 0.238))):
        rows.append([(x + r * 0.205 * math.cos(q * math.pi / 5) * rng.uniform(0.94, 1.06), y + h + 0.03 * math.cos(q * math.pi / 5 + 0.4) * r, z + r * 0.170 * math.sin(q * math.pi / 5) * rng.uniform(0.94, 1.06)) for q in range(10)])
        rows[-1].append(rows[-1][0])
    cap.grid(rows, lambda j, i: (C["snow"] + (0.9,), 0.0, 1.1))
    save([(near, "Outside"), (far, "Outside"), (cap, "Outside")], "ChurchyardWall", os.path.join(OUT, "churchyard_wall.glb"))


# ---------------------------------------------------------------- parts that turn or stand by themselves

_build = kit.Part.build


def _build_at(self, parent):
    """A part with `place` keeps its own origin there: a leaf at its hinge, a stone on the ground."""
    obj = _build(self, parent)
    if getattr(self, "place", None) is not None:
        obj.matrix_local = self.place
    return obj


kit.Part.build = _build_at


def room(x, y, z, yaw=0.0, lean=0.0):
    """A place in the room as Blender has it. Yaw turns as in Godot. `lean` tips it to its own left."""
    return kit._matrix((x, -z, y), (0, 0, yaw)) @ kit._matrix((0, 0, 0), (0, lean, 0))


def solid(part, shape, front, back, mat, bevel=0.008, rough=0.0, rng=None, segs=2, back_mat=None):
    """A plate cut to `shape`, a list of (x, z) that runs anticlockwise seen from the front. From y=front to y=back, front being the smaller."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    face = tmp.faces.new([tmp.verts.new((x, front, z)) for x, z in shape])
    out = bmesh.ops.extrude_face_region(tmp, geom=[face])
    for v in out["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.y = back
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    edges = [e for e in tmp.edges if e.calc_face_angle(0.0) > 0.6]
    if bevel:
        bmesh.ops.bevel(tmp, geom=edges, offset=bevel, offset_type="OFFSET", segments=segs, profile=0.5, affect="EDGES")
    if rough:
        for v in tmp.verts:
            v.co += Vector((rng.uniform(-rough, rough), rng.uniform(-rough, rough), rng.uniform(-rough, rough)))
    uv = tmp.loops.layers.uv.active
    for f in tmp.faces:
        n = f.normal
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = (c.x, c.z) if abs(n.y) > 0.6 else ((c.y, c.z) if abs(n.x) > 0.6 else (c.x, c.y))
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def snow_on(part, top, front, back, rng, deep=0.034, seed=0):
    """Snow along a top edge. `top` is (x, z) from left to right; it is thinnest at the ends and where the edge is steep."""
    dense = []
    for (x0, z0), (x1, z1) in zip(top[:-1], top[1:]):
        n = max(1, int(math.hypot(x1 - x0, z1 - z0) / 0.035))
        dense += [(lerp(x0, x1, i / n), lerp(z0, z1, i / n)) for i in range(n)]
    dense.append(top[-1])
    rows, last = [], len(dense) - 1
    for i, (x, z) in enumerate(dense):
        (xa, za), (xb, zb) = dense[max(i - 1, 0)], dense[min(i + 1, last)]
        steep = abs(zb - za) / max(1e-5, math.hypot(xb - xa, zb - za))
        end = min(1.0, min(i, last - i) / 2.5)
        h = deep * (0.30 + 0.70 * end) * (0.72 + 0.56 * noise(x * 9.0 + seed, seed * 1.7, 31)) * (1.0 - 0.65 * steep)
        middle, half = (front + back) / 2, (back - front) / 2
        row = []
        for w, up in ((-0.99, -0.10), (-1.02, 0.35), (-0.78, 0.80), (-0.10, 1.02), (0.66, 0.84), (1.02, 0.38), (0.99, -0.10)):
            w *= 1.0 + 0.07 * (noise(x * 14 + w * 3, seed, 32) - 0.5)
            row.append(Vector((x, middle + half * w, z + h * up)))
        rows.append(row)
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    verts = [[tmp.verts.new(p) for p in row] for row in rows]
    for a, b in zip(verts[:-1], verts[1:]):
        for j in range(6):
            tmp.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
        tmp.faces.new((a[6], b[6], b[0], a[0]))
    tmp.faces.new(verts[0])
    tmp.faces.new(verts[-1][::-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    part._merge(tmp, "GraveSnow", (0, 0, 0), (0, 0, 0))


# ---------------------------------------------------------------- the gate

def leaf(m, name, sign, angle):
    """Forged by the smith in the village: a frame of flat bar, square bars with drawn points, a row of rings, a brace. Its width goes toward `sign`."""
    wide, foot = 0.92, 0.075
    p = m.part(name)
    y0 = 0.012
    p.place = room(-sign * 0.955, y0, 0.0, angle)
    top = lambda x: 0.985 + 0.105 * math.cos(x / wide * math.pi / 2) ** 1.4 if x < wide else 0.985  # noqa: E731
    X = lambda x: sign * x  # noqa: E731
    iron = "GraveIron"
    # stiles: the hinge side is the heavier
    p.box((0.034, 0.034, 1.150), (X(0.020), 0, foot - 0.03 + 0.575), iron, bevel=0.003)
    p.cyl(0.024, 0.020, (X(0.020), 0, foot + 1.120), iron, segs=12, bevel=0.004)
    p.lathe([(0.0, 0.0), (0.021, 0.006), (0.024, 0.020), (0.018, 0.036), (0.0, 0.043)], iron, (X(0.020), 0, foot + 1.138), segs=12)
    p.box((0.026, 0.016, 0.925), (X(wide - 0.013), 0, foot + 0.4625), iron, bevel=0.002)
    for z in (foot + 0.010, foot + 0.215, foot + 0.800):
        p.box((wide - 0.034, 0.010, 0.030), (X(0.034 + (wide - 0.034) / 2), 0, z), iron, bevel=0.0015)
    # the top bar comes down in a curve toward the middle of the gate
    points = [(X(0.036 + (wide - 0.050) * i / 12), 0.0, foot - 0.09 + top(0.036 + (wide - 0.050) * i / 12)) for i in range(13)]
    for a, b in zip(points[:-1], points[1:]):
        a, b = Vector(a), Vector(b)
        d = b - a
        p.box((d.length + 0.004, 0.012, 0.028), tuple((a + b) / 2), iron, rot=(0, -math.degrees(math.atan2(d.z, d.x)), 0), bevel=0.0012)
    # upright bars: six long ones, with short ones between them below. The fourth has been hit by something, long ago.
    for k in range(7):
        x = 0.034 + (wide - 0.060) * (k + 0.5) / 7
        high = foot - 0.09 + top(x) + 0.095 + (0.012 if k % 2 else 0.0)
        bend = 1.6 if k == 3 else 0.0
        p.box((0.013, 0.013, high - foot - 0.010), (X(x), 0.0, (high + foot) / 2), iron, rot=(bend * 0.8, bend * sign, 0), bevel=0.001)
        tip = (X(x) + (0.5 * (high - foot) * math.sin(math.radians(bend * sign))), -0.5 * (high - foot) * math.sin(math.radians(bend * 0.8)), high - 0.008)
        p.lathe([(0.0065, 0.0), (0.0135, 0.022), (0.0100, 0.040), (0.0, 0.086)], iron, tip, (0, 0, 45), segs=4)
        if k < 6:
            x2 = x + (wide - 0.060) / 14
            p.box((0.010, 0.010, 0.300), (X(x2), 0.0, foot + 0.150), iron, bevel=0.001)
            p.lathe([(0.0050, 0.0), (0.0105, 0.014), (0.0, 0.050)], iron, (X(x2), 0, foot + 0.298), (0, 0, 45), segs=4)
            # a ring in each gap under the top rail. One has rusted away, on the right leaf
            if not (sign < 0 and k == 4):
                ring_at, r = Vector((X(x2), 0, foot + 0.740)), 0.0455
                p.tube([ring_at + Vector((r * math.cos(q * math.pi / 8), 0, r * math.sin(q * math.pi / 8))) for q in range(17)], 0.0048, iron, segs=5, smooth=False)
    # the brace, from the foot of the hinge side up; and the rust that has run from its rivet
    a, b = Vector((X(0.040), 0.011, foot + 0.225)), Vector((X(wide - 0.030), 0.011, foot + 0.790))
    d = b - a
    p.box((d.length, 0.007, 0.022), tuple((a + b) / 2), iron, rot=(0, -math.degrees(math.atan2(d.z, d.x)), 0), bevel=0.001)
    for q in (a, b):
        p.cyl(0.008, 0.005, (q.x, q.y + 0.003, q.z), iron, rot=(-90, 0, 0), segs=8, bevel=0.002)
    p.box((0.0268, 0.0168, 0.050), (X(wide - 0.013), 0, foot + 0.040), "GraveRust", bevel=0.002)
    p.box((0.0348, 0.0348, 0.070), (X(0.020), 0, foot + 0.010), "GraveRust", bevel=0.003)
    # hinges: an eye round the pin that sits in the post
    for z in (foot + 0.170, foot + 0.900):
        p.cyl(0.025, 0.050, (X(0.0), 0, z - 0.025), iron, segs=14, bevel=0.003)
        p.box((0.150, 0.008, 0.036), (X(0.085), -0.021, z), iron, bevel=0.0015)
    if sign > 0:        # the latch, worn bright by hands, on the leaf people use
        p.box((0.155, 0.012, 0.018), (X(wide + 0.010), -0.016, foot + 0.560), "GraveIron", bevel=0.003)
        p.cyl(0.0075, 0.060, (X(wide - 0.060), -0.022, foot + 0.560), iron, rot=(90, 0, 0), segs=8, bevel=0.002)
        p.lathe([(0.0, -0.016), (0.012, -0.011), (0.016, 0.0), (0.012, 0.011), (0.0, 0.016)], "ScrewZinc", (X(wide - 0.060), -0.090, foot + 0.560), (90, 0, 0), segs=12)
    else:               # and what it falls into, with the bolt that goes into the ground
        p.box((0.030, 0.020, 0.050), (X(wide + 0.008), -0.012, foot + 0.560), iron, bevel=0.002)
        p.cyl(0.0080, 0.420, (X(wide - 0.040), 0.018, 0.0), iron, segs=8)
        p.box((0.030, 0.026, 0.020), (X(wide - 0.036), 0.012, foot + 0.215), iron, bevel=0.002)
    snow = m.part(name + "_Snow")
    snow.place = p.place
    rng = random.Random(500 + int(sign))
    edge = [(q[0], q[2] + 0.013) for q in points]
    snow_on(snow, edge if sign > 0 else edge[::-1], -0.008, 0.008, rng, 0.013, 2 + sign)
    for z, skip in ((foot + 0.230, 1), (foot + 0.815, 4)):
        for k in range(7):
            if k == skip or (k + int(sign)) % 4 == 0:
                continue
            x0 = 0.034 + (wide - 0.060) * (k + 0.5) / 7 + 0.010
            span = sorted((X(x0), X(min(x0 + (wide - 0.060) / 7 - 0.020, wide - 0.030))))
            snow_on(snow, [(span[0], z), (span[1], z)], -0.0055, 0.0055, rng, 0.011, k)


def gate():
    m = kit.Model("ChurchyardGate")
    for side, name in ((-1, "PostL"), (1, "PostR")):
        rng = random.Random(520 + side)
        p = m.part(name)
        x = side * (POST + 0.035)
        p.place = room(x, 0.0, 0.0, 1.5 * side, 0.8 * side)
        # split granite: straight where the wedges went, not quite straight between them
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        rings = []
        for k, z in enumerate((-0.30, 0.12, 0.42, 0.74, 1.05, 1.300)):
            hx, hy = 0.122 - 0.004 * k * 0.5, 0.135 - 0.004 * k * 0.5
            rings.append([tmp.verts.new((sx * hx + rng.uniform(-0.006, 0.006), sy * hy + rng.uniform(-0.006, 0.006), z + rng.uniform(-0.01, 0.01) * (k < 5)))
                          for sx, sy in ((-1, -1), (0, -1.03), (1, -1), (1.03, 0), (1, 1), (0, 1.03), (-1, 1), (-1.03, 0))])
        for a, b in zip(rings[:-1], rings[1:]):
            for j in range(8):
                tmp.faces.new((a[j], a[(j + 1) % 8], b[(j + 1) % 8], b[j]))
        middle = tmp.verts.new((0.006, 0.0, 1.352))
        for j in range(8):
            tmp.faces.new((rings[-1][j], rings[-1][(j + 1) % 8], middle))
        corners = [e for e in tmp.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.7]
        bmesh.ops.bevel(tmp, geom=corners, offset=0.012, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES")
        uv = tmp.loops.layers.uv.active
        for f in tmp.faces:
            for loop in f.loops:
                c = loop.vert.co
                loop[uv].uv = (c.x if abs(f.normal.y) > 0.6 else c.y, c.z)
        p._merge(tmp, "GraveGranite", (0, 0, 0), (0, 0, 0))
        # the pins, leaded in, and the rust under them
        for z in (0.075 + 0.182, 0.075 + 0.912):
            p.cyl(0.011, 0.085, (-side * 0.130, 0.0, z - 0.040), "GraveIron", segs=10, bevel=0.002)
            p.box((0.050, 0.020, 0.018), (-side * 0.122, 0.0, z - 0.038), "GraveIron", bevel=0.002)
            p.box((0.004, 0.044, 0.044), (-side * 0.1215, 0.0, z - 0.038), "BareZinc", bevel=0.001)
            p.box((0.004, 0.016, 0.110), (-side * 0.1212, 0.002, z - 0.110), "GraveRust", bevel=0.001)
        snow = m.part(name + "_Snow")
        snow.place = p.place
        rows = []
        for r, z in ((1.0, 1.296), (1.01, 1.318), (0.80, 1.366), (0.42, 1.398)):
            rows.append([Vector((r * 0.118 * math.copysign(abs(math.cos(q)) ** 0.55, math.cos(q)) + 0.004, r * 0.130 * math.copysign(abs(math.sin(q)) ** 0.55, math.sin(q)), z + 0.012 * noise(q * 2, side, 33) + 0.010 * math.cos(q + side) * r))
                         for q in [2 * math.pi * (i + 0.5) / 16 for i in range(16)]])
        for a, b in zip(rows[:-1], rows[1:]):
            for j in range(16):
                snow.poly([a[j], a[(j + 1) % 16], b[(j + 1) % 16], b[j]], "GraveSnow")
        snow.poly(rows[-1], "GraveSnow")
        bmesh.ops.remove_doubles(snow.bm, verts=snow.bm.verts[:], dist=0.0001)
    leaf(m, "LeafL", 1.0, 78.0)
    leaf(m, "LeafR", -1.0, -11.0)
    m.export(os.path.join(OUT, "churchyard_gate.glb"))


# ---------------------------------------------------------------- the stones

def smooth_top(kind, w, h):
    """The upper edge from left to right, as (x, z)."""
    a = w / 2
    if kind == "flat":
        return [(-a, h - 0.012), (-a * 0.5, h), (a * 0.5, h), (a, h - 0.012)]
    if kind == "slope":
        return [(-a, h - 0.10), (-a * 0.45, h - 0.036), (a * 0.10, h - 0.004), (a * 0.62, h), (a, h - 0.024)]
    if kind == "shoulders":
        return [(-a, h - 0.13), (-a * 0.80, h - 0.125), (-a * 0.70, h - 0.085), (-a * 0.42, h - 0.026), (0.0, h), (a * 0.42, h - 0.026), (a * 0.70, h - 0.085), (a * 0.80, h - 0.125), (a, h - 0.13)]
    return [(-a * math.cos(q), h - a + a * math.sin(q)) for q in [math.pi * i / 14 for i in range(15)]]


def carved_cross(p, x, z, y, size, mat):
    p.box((size * 0.13, 0.0024, size), (x, y, z), mat, bevel=0.0)
    p.box((size * 0.62, 0.0024, size * 0.13), (x, y - 0.0001, z + size * 0.18), mat, bevel=0.0)


def grave(m, name, kind, x, z, yaw, w, h, mat, own):
    rng = random.Random(name)
    seed = own.get("seed", ord(name[0]) * 3 + int(name[1:]) * 7)
    p, snow = m.part(name), m.part(name + "_Snow")
    y = ground_y(x, z) - 0.028
    p.place = snow.place = room(x, y, z, yaw + 0.0, own.get("lean", 0.0) or rng.uniform(-1.3, 1.3))
    text = (0.0, -0.10, 0.5)
    if kind in ("slab", "round"):
        deep = rng.uniform(0.115, 0.155) if kind == "round" else rng.uniform(0.130, 0.180)
        foot = 0.150
        # the plinth, a coarser piece of the same rock, wider than the stone and sunk
        p.box((w + 0.16, deep + 0.15, 0.20), (rng.uniform(-0.01, 0.01), 0.0, 0.050), mat if mat != "GraveBlack" else "StoneGrey", bevel=0.010, segs=2)
        edge = [(px, pz) for px, pz in smooth_top("round" if kind == "round" else own["top"], w, h - foot)]
        edge = [(px, pz + foot) for px, pz in edge]
        shape = [(-w / 2, foot - 0.004), (w / 2, foot - 0.004)] + edge[::-1]
        solid(p, shape, -deep / 2, deep / 2, mat, bevel=0.007 if mat == "GraveBlack" else 0.011)
        # a border cut a hand's breadth in, or a polished field, or nothing
        front = -deep / 2
        if mat != "GraveBlack":
            inset = [(px * 0.86, foot + 0.055 + (pz - foot) * 0.84) for px, pz in edge]
            field = [(-w * 0.43, foot + 0.060), (w * 0.43, foot + 0.060)] + inset[::-1]
            p.poly([(px, front - 0.0012, pz) for px, pz in field], "StoneGrey" if mat == "GraveGranite" else "GraveGranite")
        gilt = "GraveGilt" if mat == "GraveBlack" else "PrintDark"
        if own.get("cross"):
            carved_cross(p, own["cross"] * w * 0.27, foot + (h - foot) * 0.66, front - 0.0022, 0.150, gilt)
        snow_on(snow, edge if kind == "slab" else edge[2:-2], -deep / 2, deep / 2, rng, rng.uniform(0.028, 0.044), seed)
        for s in (-1, 1):       # on the ledge of the plinth, blown to one side
            if s == 1 or rng.random() < 0.6:
                yy = s * (deep / 2 + 0.036)
                snow_on(snow, [(-w * 0.5 - 0.05, foot), (rng.uniform(0.0, 0.2) * w, foot), (w * 0.5 + 0.05, foot)], yy - 0.030, yy + 0.030, rng, 0.022, seed + 5)
        text = (0.0, front - 0.004, foot + (h - foot) * 0.58)
    elif kind == "rough":
        # a boulder that somebody chose, with the front hewn flat
        n, levels = 10, 6
        skew = 0.16 * (noise(seed, 0.5, 40) - 0.5) * 2
        rows = []
        for k in range(levels):
            t = k / (levels - 1)
            belly = (1.04, 1.06, 1.00, 0.95, 0.82, 0.56)[k]
            row = []
            for i in range(n):
                q = 2 * math.pi * i / n
                r = 0.84 + 0.40 * noise(math.cos(q) * 1.9 + seed, math.sin(q) * 1.9 + t * 2.6, 41)
                square = max(abs(math.cos(q)), abs(math.sin(q))) ** -0.7
                px = w / 2 * belly * r * square * math.cos(q) + skew * w * t
                py = 0.175 * belly * r * square * math.sin(q)
                py = max(py, -0.105 + 0.02 * t + 0.006 * noise(px * 14, t * 9, 42))
                row.append((px, py, -0.05 + (h + 0.05) * t * (0.90 + 0.12 * noise(px * 6 + seed, 1.0, 43)) - 0.10 * (px / w) ** 2 * t * 4 * 0.5))
            rows.append(row)
        middle = Vector((sum(q[0] for q in rows[-1]) / n, sum(q[1] for q in rows[-1]) / n, max(q[2] for q in rows[-1]) + 0.012))
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        verts = [[tmp.verts.new(q) for q in row] for row in rows]
        for a, b in zip(verts[:-1], verts[1:]):
            for j in range(n):
                tmp.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
        top = tmp.verts.new(middle)
        for j in range(n):
            tmp.faces.new((verts[-1][j], verts[-1][(j + 1) % n], top))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        bmesh.ops.split_edges(tmp, edges=[e for e in tmp.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > 0.30])      # it was split, so the faces are flat
        uv = tmp.loops.layers.uv.active
        for f in tmp.faces:
            f.normal_update()
            for loop in f.loops:
                c = loop.vert.co
                loop[uv].uv = (c.x, c.z) if abs(f.normal.y) > 0.6 else (c.y, c.z)
        p._merge(tmp, mat, (0, 0, 0), (0, 0, 0))
        # its hat: the two upper rings again, a little outside, and up over the middle
        hat = bmesh.new()
        hat.loops.layers.uv.new("UVMap")
        thick = rng.uniform(0.030, 0.045)
        c = middle
        rings = []
        for base, grow, up in ((rows[-2], 1.01, 0.52), (rows[-1], 1.06, 0.55 * thick), (rows[-1], 0.72, 1.05 * thick)):
            if up == 0.52:      # the lower edge lies between the two rings
                ring = [Vector(a).lerp(Vector(b), 0.62 + 0.30 * noise(i * 0.9, seed, 44)) for i, (a, b) in enumerate(zip(rows[-2], rows[-1]))]
                ring = [Vector((c.x + (v.x - c.x) * grow, c.y + (v.y - c.y) * grow, v.z)) for v in ring]
            else:
                ring = [Vector((c.x + (v[0] - c.x) * grow, c.y + (v[1] - c.y) * grow, v[2] + up)) for v in base]
            rings.append([hat.verts.new(v) for v in ring])
        for a, b in zip(rings[:-1], rings[1:]):
            for j in range(n):
                hat.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
        peak = hat.verts.new((c.x, c.y, c.z + thick * 1.05))
        for j in range(n):
            hat.faces.new((rings[-1][j], rings[-1][(j + 1) % n], peak))
        snow._merge(hat, "GraveSnow", (0, 0, 0), (0, 0, 0))
        text = (0.0, -0.112, h * 0.52)
    elif kind == "low":
        # a pillow of stone, its face leaning back so that it can be read from above
        d = 0.36
        side = [(-d / 2, -0.05), (d / 2, -0.05), (d / 2, h), (d / 2 - 0.05, h + 0.004), (-d / 2 + 0.020, h * 0.52), (-d / 2, h * 0.46)]
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        a = [tmp.verts.new((-w / 2, q, r)) for q, r in side]
        b = [tmp.verts.new((w / 2, q, r)) for q, r in side]
        tmp.faces.new(a)
        tmp.faces.new(b[::-1])
        for j in range(6):
            k = (j + 1) % 6
            tmp.faces.new((a[j], b[j], b[k], a[k]))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        bmesh.ops.bevel(tmp, geom=[e for e in tmp.edges if e.calc_face_angle(0.0) > 0.25], offset=0.010, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES")
        uv = tmp.loops.layers.uv.active
        for f in tmp.faces:
            for loop in f.loops:
                c = loop.vert.co
                loop[uv].uv = (c.x, c.y + c.z)
        p._merge(tmp, mat, (0, 0, 0), (0, 0, 0))
        slope = math.degrees(math.atan2(h * 0.48 + 0.004, d - 0.07))
        middle = Vector((0.0, -d / 2 + 0.020 + (d - 0.07) / 2, h * 0.76 + 0.002))
        lift = Vector((0, -math.sin(math.radians(slope)), math.cos(math.radians(slope)))) * 0.0016
        # The polished field with a line round it. Somebody has wiped the snow off Reijo's; on the others it lies half over.
        ux, uy = w * 0.42, (d - 0.07) / 2 * 0.94
        tilt = kit._matrix(tuple(middle + lift), (slope, 0, 0))
        p.poly([tilt @ Vector(q) for q in ((-ux, -uy, 0), (ux, -uy, 0), (ux, uy, 0), (-ux, uy, 0))], "GraveBlack" if name == "B6" else ("StoneGrey" if mat != "StoneGrey" else "GraveGranite"))
        back = [(-w / 2 + 0.01, h), (w * 0.1, h + 0.002), (w / 2 - 0.01, h)]
        snow_on(snow, back, d / 2 - (0.075 if name == "B6" else 0.115), d / 2 + 0.002, rng, 0.034, seed)
        if name != "B6":
            # slid down the face, and stopped
            u0, u1 = (-0.46, rng.uniform(0.05, 0.40)) if rng.random() < 0.5 else (rng.uniform(-0.40, -0.05), 0.46)
            count = 9
            rows = []
            for i in range(count + 1):
                px = w * lerp(u0, u1, i / count)
                end = min(1.0, min(i, count - i) / 2)
                reach = 0.16 * (0.5 + 0.8 * noise(px * 11, seed, 45)) * (0.35 + 0.65 * end)
                hi = 0.018 * (0.35 + 0.65 * end)
                rows.append([tilt @ Vector((px, uy + 0.03 - s * (reach + 0.03), t * hi - 0.001)) for s, t in ((0.0, 1.0), (0.45, 1.05), (0.85, 0.75), (1.0, 0.0))])
            for a, b in zip(rows[:-1], rows[1:]):
                for j in range(3):
                    snow.poly([a[j + 1], b[j + 1], b[j], a[j]], "GraveSnow")
            bmesh.ops.remove_doubles(snow.bm, verts=snow.bm.verts[:], dist=0.0001)
        text = tuple(middle + lift * 2)
        m.marker(name + "_Text", tuple(p.place @ Vector(text)), tuple(math.degrees(a) for a in (p.place.to_3x3() @ kit._matrix((0, 0, 0), (slope - 90, 0, 0)).to_3x3()).to_euler("XYZ")))
        return
    elif kind == "iron":
        # cast at the works: a cross with open ends and a ring, on a stone with a hole in it. Painted black, many times
        lean = own.get("bent", 0.0)
        p.box((0.34, 0.30, 0.24), (0, 0, 0.040), "StoneGrey", bevel=0.022, segs=2, rot=(0, 0, 4))
        p.xform = kit._matrix((0, 0, 0.150), (0, lean, 0))
        arm = h - 0.150 - w / 2
        p.box((0.046, 0.022, h - 0.150), (0, 0, (h - 0.150) / 2), mat, bevel=0.004)
        p.box((w, 0.022, 0.046), (0, 0, arm), mat, bevel=0.004)
        p.box((0.026, 0.030, h - 0.190), (0, 0, (h - 0.150) / 2), mat, bevel=0.004)
        p.box((w - 0.040, 0.030, 0.026), (0, 0, arm), mat, bevel=0.004)
        for cx, cz in ((-w / 2, arm), (w / 2, arm), (0.0, h - 0.150)):       # three lobes at each end
            dx, dz = (math.copysign(1, cx), 0) if cx else (0, 1)
            for u, v in ((0.026, 0.0), (0.0, 0.030), (0.0, -0.030)):
                p.cyl(0.024, 0.024, (cx + dx * u + dz * v, 0.012, cz + dz * u + dx * v), mat, rot=(90, 0, 0), segs=12, bevel=0.004)
        r = w * 0.235
        p.tube([(r * math.cos(q * math.pi / 12), 0, arm + r * math.sin(q * math.pi / 12)) for q in range(25)], 0.0085, mat, segs=6, smooth=False)
        p.lathe([(0.0, 0.0), (0.060, 0.0), (0.064, 0.004), (0.060, 0.009), (0.0, 0.009)], mat, (0, -0.010, arm - 0.235), (90, 0, 0), segs=20, scale=(1.55, 1.0, 1.0))
        p.box((0.060, 0.026, 0.050), (0, 0, 0.018), "GraveRust", bevel=0.004)
        p.box((0.013, 0.003, 0.090), (0.012, -0.0170, 0.090), "GraveRust", bevel=0.001)
        text = (0.0, -0.022, arm - 0.235)
        snow.xform = p.xform
        for s in (-1, 1):
            snow_on(snow, sorted([(s * 0.030, arm + 0.023), (s * (w / 2 - 0.004), arm + 0.023)]), -0.014, 0.014, rng, 0.022, seed + s)
        snow_on(snow, [(-0.022, h - 0.150 + 0.049), (0.022, h - 0.150 + 0.049)], -0.011, 0.011, rng, 0.020, seed)
        snow.xform = Matrix.Identity(4)
        yy = 0.150 + 0.010
        snow_on(snow, [(-0.150, yy), (-0.03, yy)], -0.110, 0.120, rng, 0.026, seed + 3)
        snow_on(snow, [(0.034, yy), (0.150, yy)], -0.120, 0.100, rng, 0.022, seed + 4)
        text = tuple(p.xform @ Vector(text))
        p.xform = Matrix.Identity(4)
    else:
        # nobody paid for a stone: the parish's own peg, with a number
        p.xform = kit._matrix((0, 0, 0), (-3, 4, 0))
        p.cyl(0.0085, h - 0.05, (0, 0, -0.05), mat, segs=8)
        p.box((0.020, 0.014, 0.090), (0, 0, 0.030), "GraveRust", bevel=0.002)
        p.lathe([(0.0, 0.0), (0.052, 0.0), (0.056, 0.003), (0.056, 0.006), (0.050, 0.008), (0.0, 0.008)], mat, (0, -0.004, h - 0.075), (68, 0, 0), segs=24, scale=(1.18, 0.86, 1.0))
        p.lathe([(0.0, 0.0), (0.044, 0.0), (0.0, 0.0008)], "EnamelWhite", (0, -0.0124, h - 0.0717), (68, 0, 0), segs=24, scale=(1.18, 0.86, 1.0), side="up")
        text = tuple(p.xform @ Vector((0.0, -0.0136, h - 0.0712)))
        snow.xform = p.xform
        snow_on(snow, [(-0.040, h - 0.046), (0.0, h - 0.029), (0.040, h - 0.046)], -0.004, 0.016, rng, 0.017, seed)
        p.xform = snow.xform = Matrix.Identity(4)
    if own.get("kerb"):
        # a low frame of cut stone round the grave, a hand high, half of it under the snow
        long, half, t = own["kerb"], w / 2 + 0.16, 0.085
        for size, at in (((t, long, 0.15), (-half, -long / 2 - 0.10, 0.025)), ((t, long * 0.98, 0.15), (half, -long / 2 - 0.10, 0.018)), ((half * 2 + t, t, 0.15), (0.0, -long - 0.10, 0.022))):
            p.box(size, at, mat if mat != "GraveBlack" else "StoneGrey", bevel=0.008, segs=2, rot=(0, 0, rng.uniform(-0.4, 0.4)))
        for x0 in (-half, half):
            old = snow.xform
            snow.xform = kit._matrix((x0, -0.12, 0.0), (0, 0, -90))
            snow_on(snow, [(0.0, 0.100), (long * 0.5, 0.098), (long * 0.96, 0.100)], -t * 0.46, t * 0.46, rng, 0.026, seed + x0)
            snow.xform = old
        snow_on(snow, [(-half, 0.097), (half * 0.2, 0.097), (half, 0.097)], -long - 0.10 - t * 0.46, -long - 0.10 + t * 0.46, rng, 0.024, seed + 9)
    m.marker(name + "_Text", tuple(p.place @ Vector(text)), tuple(math.degrees(a) for a in (p.place.to_3x3() @ (kit._matrix((0, 0, 0), (-22, 0, 0)) if kind == "stake" else Matrix.Identity(4)).to_3x3()).to_euler("XYZ")))


def stones():
    m = kit.Model("ChurchyardStones")
    for name, (kind, x, z, yaw, w, h, mat, own) in STONES.items():
        grave(m, name, kind, x, z, yaw, w, h, mat, own)
    m.export(os.path.join(OUT, "churchyard_stones.glb"))


# ---------------------------------------------------------------- the trees

class Birch(Mesh):
    """White where it is thick, dark and thin at the ends, with black scars on the stem."""

    def stick(self, a, b, ra, rb, colour, sides=5, hold=0.0):
        super().stick(a, b, ra, rb, C["birch"] if ra > 0.028 else C["twig"], sides, hold)
        if ra > 0.05:
            for _ in range(5):
                t, q = self.r(0.05, 0.95), self.r(0, 6.283)
                c = [lerp(p, s, t) for p, s in zip(a, b)]
                r, wide, high = lerp(ra, rb, t) * 1.03, self.r(0.25, 0.55), self.r(0.012, 0.05)
                self.face([(c[0] + r * math.cos(q + u), c[1] + v, c[2] + r * math.sin(q + u)) for u, v in ((-wide, 0.0), (0.0, -high), (wide, 0.0), (0.0, high * 0.7))], shade(C["bark"], 0.5))


def trees():
    near = Mesh("Limes", 321)
    for (x, z), seed, long, lean in zip(LIMES, (171, 172, 173), (2.15, 1.95, 2.3), ((0.06, 1, 0.03), (-0.05, 1, 0.06), (0.03, 1, -0.05))):
        y = ground_y(x, z)
        # an old stem: wide at the root, and cut back once, so the crown begins low
        near.stick((x, y - 0.1, z), (x + lean[0] * 0.4, y + 0.34, z + lean[2] * 0.4), 0.36, 0.23, C["bark"], 9, 0.5)
        for k in range(6):
            q = k * 1.05 + seed
            near.stick((x + 0.46 * math.cos(q), y - 0.05, z + 0.46 * math.sin(q)), (x + 0.12 * math.cos(q), y + 0.30, z + 0.12 * math.sin(q)), 0.07, 0.10, C["bark"], 5, 0.6)
        bare_tree(near, (x + lean[0] * 0.3, y + 0.25, z + lean[2] * 0.3), lean, long, 0.225, 6, seed, bend=0.30, least=0.0055)
    birches = Birch("Birches", 322)
    for x, z, seed in BIRCHES:
        bare_tree(birches, (x, ground_y(x, z) - 0.1, z), (0.04, 1, 0.02), 2.6, 0.15, 5, seed, bend=0.18, least=0.006)
    dark = Mesh("Spruces", 323)
    for x, z, high, reach, seed, thin, lean, snow in SPRUCES:
        spruce(dark, x, ground_y(x, z), z, high, reach, seed, thin, lean, snow)
    wood = Mesh("Wood", 324)
    rng = random.Random(325)
    spots, a = [], -196.0
    while a < 16.0:
        # thin toward the village on the right, where a gap lets the light in
        if not -58.0 < a < -46.0 or rng.random() < 0.25:
            spots.append((a, rng.uniform(37.0, 47.0), rng.uniform(8.0, 15.5), rng.choices(("spruce", "pine", "birch"), (6, 2, 2))[0]))
        a += rng.uniform(1.0, 3.1)
    tree_line(wood, (0.0, -6.0), 0.6, sorted(spots, key=lambda s: -s[1]), 326)
    save([(near, "Outside"), (birches, "Outside"), (dark, "Outside"), (wood, "Outside")], "ChurchyardTrees", os.path.join(OUT, "churchyard_trees.glb"))


only = os.environ.get("ONLY", "").split(",")
for made, make in (("churchyard_ground", ground), ("churchyard_wall", wall), ("churchyard_gate", gate), ("churchyard_stones", stones), ("churchyard_trees", trees)):
    if only == [""] or made in only:
        make()
print("CHURCHYARD_OK")
