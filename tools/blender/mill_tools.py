"""Hand tools for the shed at the sawmill, each with its own small axes: an axe, a snow shovel, a chain saw, snow sticks, a chopping block.

Measured as the real ones are: an axe head of about a kilo is 17 cm from poll to edge on a handle of 65, a snow shovel's blade is about
45 by 37 cm on 1.3 m, a saw from around 1970 has a body of 36 cm and a bar of 45. make_sawmill_shed_inside.py says where they are.
"""
import math
import random

import bmesh
from mathutils import Matrix, Vector

from make_clinic import rod


def loft(b, rings, mat, caps=(True, True)):
    """A skin over rings of points, one after another. Every ring has as many points as the first."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    made = [[tmp.verts.new(p) for p in ring] for ring in rings]
    n = len(made[0])
    for i, (a, c) in enumerate(zip(made[:-1], made[1:])):
        for j in range(n):
            k = (j + 1) % n
            face = tmp.faces.new((a[j], a[k], c[k], c[j]))
            for loop, (u, v) in zip(face.loops, ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1))):
                loop[uv].uv = (u * 0.02, v * 0.05)
    if caps[0]:
        tmp.faces.new(made[0][::-1])
    if caps[1]:
        tmp.faces.new(made[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    b._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def oval(centre, u, v, ru, rv, n=14, square=1.0):
    """A ring round `centre` in the plane of u and v. square below 1: toward a box with round corners."""
    c, u, v, out = Vector(centre), Vector(u), Vector(v), []
    for k in range(n):
        x, y = math.cos(2 * math.pi * (k + 0.5) / n), math.sin(2 * math.pi * (k + 0.5) / n)
        out.append(c + u * ru * math.copysign(abs(x) ** square, x) + v * rv * math.copysign(abs(y) ** square, y))
    return out


def sheet(b, rows, mat):
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    made = [[tmp.verts.new(p) for p in row] for row in rows]
    for a, c in zip(made[:-1], made[1:]):
        for i in range(len(a) - 1):
            face = tmp.faces.new((a[i], a[i + 1], c[i + 1], c[i]))
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
    b._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


# ------------------------------------------------------------------------ the axe
def axe(b, wood="BarnPlankPale"):
    """Origin in the eye. The edge is toward +x, the handle hangs down, the cheek faces -y. A new handle in an old head."""
    # x, top, foot, half as thick, how far the middle of the edge is before its corners
    shape = [(-0.047, 0.023, -0.025, 0.0125, 0.0), (-0.043, 0.027, -0.029, 0.0150, 0.0), (-0.022, 0.026, -0.030, 0.0165, 0.0), (0.004, 0.025, -0.030, 0.0165, 0.0),
             (0.022, 0.025, -0.031, 0.0150, 0.0), (0.045, 0.028, -0.036, 0.0110, 0.001), (0.070, 0.034, -0.046, 0.0075, 0.003), (0.095, 0.041, -0.057, 0.0045, 0.006), (0.106, 0.044, -0.061, 0.0032, 0.008)]
    ups = (0.0, 0.03, 0.12, 0.3, 0.5, 0.7, 0.88, 0.97, 1.0)

    def ring(x, top, foot, thick, belly):
        side = []
        for t in ups:
            z = foot + (top - foot) * t
            full = 0.80 if t in (0.0, 1.0) else (0.95 if t in (0.03, 0.97) else 1.0)
            side.append((x + belly * (1 - (2 * t - 1) ** 2), thick * full, z))
        return [Vector(p) for p in side] + [Vector((x, -y, z)) for x, y, z in reversed(side)]
    loft(b, [ring(*s) for s in shape], "ToolForged", caps=(True, False))
    # What has been ground is bare, and the lower corner has met a stone.
    loft(b, [ring(*shape[-1]), ring(0.1135, 0.0455, -0.0610, 0.0004, 0.0100)], "ToolBare")
    # The burr where the poll has been used as a hammer.
    for y, z, r in ((0.004, 0.010, 0.0060), (-0.006, -0.006, 0.0075), (0.002, -0.016, 0.0050)):
        b.cyl(r, 0.0016, (-0.0482, y, z), "ToolBare", rot=(0, 90, 0), segs=9, bevel=0.0005)
    rings = []
    for k in range(27):
        s = k / 26
        z = 0.029 - 0.655 * s
        x = -0.010 + 0.016 * math.sin(math.pi * min(1.0, s * 1.10)) - 0.052 * max(0.0, s - 0.62) ** 2 / 0.144 * 0.40
        ru = 0.0185 if s < 0.09 else 0.0205 - 0.0065 * math.sin(math.pi * min(1.0, (s - 0.09) / 0.80)) ** 0.8
        ru += 0.0085 * max(0.0, (s - 0.86) / 0.14) ** 1.5
        rv = 0.0095 if s < 0.09 else 0.0115
        tilt = 0.32 * max(0.0, (s - 0.86) / 0.14)
        rings.append(oval((x, 0, z), (1, 0, -tilt), (0, 1, 0), ru, rv, 14, 0.85))
    loft(b, rings, wood)
    # The wedges: one of wood along the eye, one of iron across it.
    b.box((0.030, 0.0026, 0.004), (-0.010, 0, 0.0300), "BarnBeam", rot=(0, 0, 2), bevel=0.0004)
    b.box((0.0022, 0.0150, 0.005), (-0.002, 0.0005, 0.0305), "ToolBare", rot=(0, 0, 14), bevel=0.0003)


# ------------------------------------------------------------------------ the snow shovel
SHOVEL_LONG = 1.335


def shovel(b, seed=9):
    """Origin at the foot of the shaft's line, which is z. The blade is at the front, -y, and its lower edge at z 0. It returns the
    points of that edge, so that whoever sets it down can see to it that it touches the floor and nothing goes through."""
    rng = random.Random(seed)
    half, high, thick = 0.222, 0.375, 0.0019
    ribs = (-0.54, 0.0, 0.54)
    us = sorted(set([round(-1 + 2 * k / 20, 4) for k in range(21)] + [round(r + d, 4) for r in ribs for d in (-0.075, -0.05, -0.025, 0.025, 0.05, 0.075)] + [-0.985, 0.985]))
    waves = [(rng.uniform(0, 6.28), f, a) for f, a in ((2.3, 0.050), (6.1, 0.030), (15.0, 0.016), (33.0, 0.009))]

    def spot(u, v, lift=0.0):
        z = high * v - 0.052 * max(0.0, (abs(u) - 0.80) / 0.20) ** 2 * v ** 8 + 0.010 * max(0.0, (abs(u) - 0.88) / 0.12) ** 2 * (1 - v) ** 10
        x = u * (half - 0.014 * v)
        y = -0.122 + 0.104 * v - 0.046 * abs(u) ** 2.6 - 0.030 * max(0.0, 0.35 - v) ** 2 / 0.1225
        for r in ribs:
            y -= 0.0068 * math.exp(-((u - r) / 0.042) ** 2) * min(1.0, max(0.0, (v - 0.13) / 0.08)) * min(1.0, max(0.0, (0.93 - v) / 0.08))
        # One corner has been driven into a kerb.
        dent = max(0.0, u - 0.66) / 0.34 * max(0.0, 0.30 - v) / 0.30
        return Vector((x, y - 0.024 * dent * dent - lift, z + 0.012 * dent * dent))

    def bare(u):
        """How far up the paint is gone."""
        return max(0.11, 0.235 + 0.075 * u + sum(a * math.sin(f * u + p) for p, f, a in waves))
    vs = [0.0, 0.05, 0.10] + [None] + [round(0.36 + 0.64 * k / 15, 4) for k in range(16)]

    def column(u, lift):
        edge = bare(u)
        low = [spot(u, edge * t, lift) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        top = [spot(u, edge + (1 - edge) * k / 16, lift) for k in range(1, 17)]
        return low, top
    del vs
    front = [column(u, 0.0) for u in us]
    rear = [column(u, -thick) for u in us]
    sheet(b, [[c[0][i] for c in front] for i in range(5)], "ToolZinc")
    sheet(b, [[c[0][4] for c in front]] + [[c[1][i] for c in front] for i in range(16)], "ToolPaint")
    back = [[*c[0], *c[1]] for c in rear]
    sheet(b, [[c[i] for c in reversed(back)] for i in range(21)], "ToolPaint")
    # The way round between the two: worn below, painted at the sides and along the top.
    whole = [[*c[0], *c[1]] for c in front]
    n = len(us)
    way = [(0, i) for i in range(20, 0, -1)] + [(i, 0) for i in range(n)] + [(n - 1, i) for i in range(1, 21)] + [(i, 20) for i in range(n - 2, -1, -1)]
    rim = [[whole[i][j] for i, j in way], [back[i][j] for i, j in way]]
    sheet(b, [rim[1], rim[0]], "ToolZinc")
    # A strip of steel along the edge, with its rivets, worn thinner to the right.
    rows = [[spot(u, v, 0.0026) for u in us] for v in (0.0, 0.045 + 0.0, 0.088)]
    sheet(b, rows, "ToolBare")
    sheet(b, [[spot(u, 0.088, 0.0026) for u in us], [spot(u, 0.090, 0.0) for u in us]], "ToolBare")
    sheet(b, [[spot(u, 0.0, -thick) for u in us], [spot(u, 0.0, 0.0026) for u in us]], "ToolBare")
    for u in (-0.86, -0.43, 0.01, 0.44, 0.84):
        p = spot(u, 0.055, 0.0026)
        b.lathe([(0.0062, 0), (0.0050, 0.0016), (0.0025, 0.0024), (0, 0.0026)], "ToolBare", loc=tuple(p), rot=(90, 0, 0), segs=10, side="up")
    # Chips in the paint: where it has been thrown on the cart, and round what holds the socket.
    for k in range(34):
        u, v = rng.uniform(-0.93, 0.93), min(0.97, bare(0) + rng.random() ** 2.2 * 0.75 + 0.03)
        if v < bare(u) + 0.02:
            continue
        r, m = rng.uniform(0.0018, 0.0060), rng.randint(5, 7)
        turn, long = rng.uniform(0, 3.14), rng.uniform(1.0, 2.6)
        ring = []
        for j in range(m):
            a, q = 2 * math.pi * j / m, r * rng.uniform(0.65, 1.2)
            dx, dz = q * long * math.cos(a), q * math.sin(a)
            ring.append(spot(u + (dx * math.cos(turn) - dz * math.sin(turn)) / half, v + (dx * math.sin(turn) + dz * math.cos(turn)) / high, 0.0005))
        b.poly(ring, "ToolZinc" if k % 3 else "SawRust")
    # The socket behind it: pressed out of one piece, flat where it is riveted and round where the shaft goes in.
    loft(b, [oval((0, -0.052 + 0.0, 0.205), (1, 0, 0), (0, 1, 0.1), 0.040, 0.0035, 18, 0.7), oval((0, -0.030, 0.275), (1, 0, 0), (0, 1, 0.1), 0.034, 0.0100, 18, 0.8),
             oval((0, -0.010, 0.350), (1, 0, 0), (0, 1, 0), 0.0245, 0.0190, 18, 0.95), oval((0, 0, 0.420), (1, 0, 0), (0, 1, 0), 0.0205, 0.0205, 18), oval((0, 0, 0.500), (1, 0, 0), (0, 1, 0), 0.0195, 0.0195, 18)], "ToolPaint")
    b.lathe([(0.0195, 0.0), (0.0210, 0.001), (0.0210, 0.009), (0.0170, 0.010)], "ToolZinc", loc=(0, 0, 0.494), segs=18)
    for u, v in ((-0.12, 0.70), (0.12, 0.71), (-0.115, 0.87), (0.12, 0.86)):
        b.lathe([(0.0068, 0), (0.0055, 0.0020), (0.0025, 0.0032), (0, 0.0034)], "ToolBare", loc=tuple(spot(u, v)), rot=(90, 0, 0), segs=10, side="up")
    b.lathe([(0.0056, 0), (0.0046, 0.0022), (0, 0.0030)], "SawRust", loc=(0, -0.0196, 0.455), rot=(90, 0, 0), segs=6, side="up")
    # The shaft: ash, a little crooked, thinnest where the lower hand has been.
    rings, top = [], SHOVEL_LONG - 0.105
    for k in range(19):
        s = k / 18
        r = 0.0172 - 0.0022 * math.exp(-((s - 0.42) / 0.17) ** 2)
        rings.append(oval((0.006 * math.sin(3.1 * s) * s, 0.007 * math.sin(math.pi * s), 0.480 + (top - 0.480) * s), (1, 0, 0), (0, 1, 0), r, r * 0.93, 14))
    loft(b, rings, "ToolAsh")
    # The grip: a fork of flat iron with a round of wood between its ends.
    x0 = 0.006 * math.sin(3.1)
    b.lathe([(0.0180, 0.0), (0.0195, 0.002), (0.0190, 0.052), (0.0150, 0.060), (0, 0.062)], "ToolPaint", loc=(x0, 0, top - 0.040), segs=16)
    for s in (-1, 1):
        path = [(x0 + s * dx, 0, top + dz) for dx, dz in ((0.004, 0.012), (0.026, 0.026), (0.049, 0.046), (0.0560, 0.066), (0.0565, 0.105))]
        loft(b, [oval(p, (1, 0, 0.0) if i > 2 else (0.55, 0, -0.83), (0, 1, 0), 0.0024, 0.0115, 10, 0.5) for i, p in enumerate(path)], "ToolPaint")
        b.cyl(0.0058, 0.0040, (x0 + s * 0.0588 - (0.0 if s > 0 else 0.0040), 0, top + 0.093), "SawRust", rot=(0, 90, 0), segs=10, bevel=0.0012)
    b.lathe([(0, 0), (0.0120, 0), (0.0145, 0.006), (0.0158, 0.030), (0.0162, 0.054), (0.0156, 0.080), (0.0145, 0.102), (0.0120, 0.108), (0, 0.108)], "ToolAsh", loc=(x0 - 0.054, 0, top + 0.093), rot=(0, 90, 0), segs=16)
    return [spot(u, 0.0, lift) for u in us for lift in (0.0026, -thick)]


# ------------------------------------------------------------------------ snow sticks
def stick(b, foot, head, r, seed, band=False):
    """A spruce pole with a point, dipped in orange as far as the bucket was deep. The point has been in the ground."""
    rng = random.Random(seed)
    a, c = Vector(foot), Vector(head)
    way = (c - a).normalized()
    u = way.orthogonal().normalized()
    v = way.cross(u)
    long = (c - a).length
    bow = [rng.uniform(-0.007, 0.007) for _ in range(2)]

    def ring(s, k=1.0):
        p = a + way * s + (u * bow[0] + v * bow[1]) * math.sin(math.pi * s / long)
        return oval(p, u, v, r * k * (1.04 - 0.14 * s / long), r * k * (1.0 - 0.12 * s / long), 9)
    dip = long - rng.uniform(0.42, 0.56)
    loft(b, [ring(0.0, 0.16), ring(0.07, 0.62), ring(0.15, 0.98), ring(0.24)], "ToolEarth")
    loft(b, [ring(0.24), ring(long * 0.40), ring(long * 0.55), ring(dip)], ("BarnPlankPale", "BarnPlank", "SawPineGrey")[seed % 3], caps=(False, False))
    # The border of the paint, with a run in it.
    edge = ring(dip, 1.025)
    low = [p - way * (0.006 + 0.012 * abs(math.sin(1.7 * j + seed)) + (0.050 if j == seed % 9 else 0.0)) for j, p in enumerate(edge)]
    loft(b, [low, edge, ring(dip + 0.5 * (long - dip), 1.025), ring(long - 0.006, 1.025), ring(long, 0.85)], "HallOrange", caps=(False, True))
    if band:
        loft(b, [ring(dip + 0.15, 1.05), ring(dip + 0.215, 1.05)], "ToolReflex")


# ------------------------------------------------------------------------ the chain saw
def chain_saw(b, seed=4):
    """Origin on the ground under the body, the bar toward +x on the side of -y. No maker that has ever been.

    It is from before there were brakes for the chain: a hand's width of air between the front handle and the teeth."""
    rng = random.Random(seed)
    cast, paint, cream, black = "ToolCast", "ToolTeal", "ToolCream", "BlackPlastic"

    def slab(x0, x1, y0, y1, z0, z1, mat, square=0.45, crown=0.0, n=20):
        """A cast piece: round in the corners as seen from the side, and a little less at each face."""
        rings = []
        for y, k in ((y0, 0.90), (y0 + 0.006, 0.985), (y0 + 0.014, 1.0), (y1 - 0.014, 1.0), (y1 - 0.006, 0.985), (y1, 0.90)):
            rings.append(oval(((x0 + x1) / 2, y, (z0 + z1) / 2 + crown), (1, 0, 0), (0, 0, 1), (x1 - x0) / 2 * k, (z1 - z0) / 2 * k, n, square))
        loft(b, rings, mat)
    # The body: a crank case, with the two tanks in one casting under it.
    slab(-0.150, 0.095, -0.066, 0.066, 0.004, 0.112, cast, 0.30)
    slab(-0.095, 0.085, -0.060, 0.060, 0.085, 0.178, cast, 0.40)
    for x in (-0.120, 0.060):       # its feet, and a seam where the halves meet
        b.box((0.030, 0.110, 0.010), (x, 0, 0.005), cast, bevel=0.003)
    b.box((0.236, 0.003, 0.100), (-0.028, 0.004, 0.058), "ToolForged", bevel=0.001)
    # The cylinder's fins, seen at the front under the hood.
    for k in range(7):
        b.box((0.012, 0.094, 0.0030), (0.086, 0, 0.122 + 0.0088 * k), cast, bevel=0.0006)
    # The hood: painted, dented over the plug, with gills on the side it breathes through.
    rings = []
    for x, lo, hi, w in ((-0.090, 0.176, 0.226, 0.050), (-0.084, 0.172, 0.236, 0.060), (-0.040, 0.170, 0.247, 0.065), (0.020, 0.170, 0.250, 0.066), (0.070, 0.170, 0.238, 0.064), (0.094, 0.172, 0.222, 0.058), (0.099, 0.176, 0.214, 0.050)):
        rings.append(oval((x, 0, (lo + hi) / 2), (0, 1, 0), (0, 0, 1), w, (hi - lo) / 2, 22, 0.42))
    loft(b, rings, paint)
    for k in range(6):
        b.box((0.0055, 0.0030, 0.036), (0.005 + 0.0135 * k, -0.0655, 0.205), "BarnDark", rot=(0, 14, 0), bevel=0.0008)
    b.box((0.108, 0.0022, 0.0050), (-0.030, -0.0660, 0.1795), cream, bevel=0.0005)
    # The lid of the air filter behind it, with the knob that holds it. Cream, and grey where the glove takes hold.
    rings = []
    for x, lo, hi, w in ((-0.158, 0.130, 0.196, 0.038), (-0.152, 0.120, 0.212, 0.050), (-0.128, 0.116, 0.226, 0.057), (-0.096, 0.114, 0.231, 0.059), (-0.088, 0.116, 0.229, 0.056)):
        rings.append(oval((x, 0, (lo + hi) / 2), (0, 1, 0), (0, 0, 1), w, (hi - lo) / 2, 22, 0.42))
    loft(b, rings, cream)
    b.lathe([(0.0070, 0), (0.0070, 0.006), (0.0150, 0.008), (0.0165, 0.012), (0.0150, 0.0190), (0, 0.0205)], black, loc=(-0.120, 0, 0.2265), segs=7)
    # The silencer in front, burnt brown, with its slots.
    slab(0.092, 0.140, -0.040, 0.040, 0.100, 0.160, "SawRust", 0.35)
    for k in range(4):
        b.box((0.0030, 0.050, 0.0045), (0.1395, 0, 0.114 + 0.0105 * k), "BarnDark", bevel=0.0006)
    # Spikes, to hold it against the log.
    for z in (0.030, 0.052, 0.074):
        loft(b, [oval((0.094, -0.060, z), (0, 1, 0), (0, 0, 1), 0.0022, 0.0105, 8, 0.4), oval((0.121, -0.060, z + 0.005), (0, 1, 0), (0, 0, 1), 0.0016, 0.0022, 8, 0.4)], "ToolBare")
    # The starter on the far side: a dished cover with a wheel of slots, and a grip on a cord.
    b.lathe([(0.082, 0), (0.084, 0.006), (0.080, 0.022), (0.056, 0.032), (0.030, 0.034), (0, 0.034)], paint, loc=(-0.018, 0.064, 0.102), rot=(-90, 0, 0), segs=32)
    for k in range(14):
        a = 2 * math.pi * k / 14
        b.box((0.030, 0.0030, 0.0050), (-0.018 + 0.058 * math.cos(a), 0.0935, 0.102 + 0.058 * math.sin(a)), "BarnDark", rot=(0, -math.degrees(a), 0), bevel=0.0006)
    b.cyl(0.0085, 0.040, (0.052, 0.080, 0.180), black, rot=(0, 90, 20), segs=10, bevel=0.003)
    # Caps for the two tanks: the large one for petrol, the small one for the chain's oil.
    for x, z, r in ((-0.112, 0.056, 0.0215), (0.066, 0.046, 0.0165)):
        b.lathe([(r * 1.12, 0), (r * 1.12, 0.003), (r, 0.004), (r, 0.013), (r * 0.85, 0.015), (0, 0.015)], black, loc=(x, 0.064, z), rot=(-90, 0, 0), segs=18)
        b.box((r * 1.7, 0.008, 0.0055), (x, 0.081, z), black, rot=(0, 25, 0), bevel=0.0015)
    # The plate over the clutch, polished by logs, black with oil round the edge, and its two nuts.
    slab(-0.075, 0.098, -0.097, -0.066, 0.020, 0.112, "ToolResin", 0.38)
    slab(-0.068, 0.092, -0.1005, -0.080, 0.026, 0.106, cast, 0.38)
    for x in (0.028, 0.062):
        b.cyl(0.0078, 0.0080, (x, -0.1010, 0.066), "ToolBare", rot=(90, 0, 0), segs=6, bevel=0.0010)
        b.cyl(0.0040, 0.0130, (x, -0.1010, 0.066), "SawRust", rot=(90, 0, 0), segs=8)
    for x, z, r in ((-0.045, 0.040, 0.0035), (-0.040, 0.094, 0.0035)):
        b.cyl(r, 0.0030, (x, -0.1000, z), "ToolBare", rot=(90, 0, 0), segs=10, bevel=0.0008)
    # The front handle goes all the way round, in rubber that has gone hard.
    rod(b, [(0.052, 0.074, 0.020), (0.046, 0.113, 0.040), (0.030, 0.116, 0.190), (0.018, 0.078, 0.292), (0.018, -0.072, 0.292), (0.032, -0.112, 0.232), (0.046, -0.112, 0.138), (0.050, -0.064, 0.126)], 0.0112, black, bend=0.040, segs=12)
    for p, q in (((0.018, 0.034, 0.292), (0.018, 0.028, 0.292)), ((0.018, -0.028, 0.292), (0.018, -0.034, 0.292))):
        b.tube([p, q], 0.0122, "ToolResin", segs=12, smooth=False)
    # The rear one, with a trigger in it.
    path = [(-0.130, 0, 0.222), (-0.185, 0, 0.232), (-0.250, 0, 0.226), (-0.295, 0, 0.196), (-0.302, 0, 0.150), (-0.285, 0, 0.098), (-0.240, 0, 0.060), (-0.185, 0, 0.040), (-0.130, 0, 0.040)]
    rings = []
    for i, p in enumerate(path):
        d = (Vector(path[min(i + 1, 8)]) - Vector(path[max(i - 1, 0)])).normalized()
        rings.append(oval(p, d.cross(Vector((0, 1, 0))), (0, 1, 0), (0.018, 0.0165, 0.0165, 0.0165, 0.0135, 0.0120, 0.0120, 0.0130, 0.017)[i], (0.020, 0.0155, 0.0150, 0.0150, 0.0145, 0.0150, 0.0160, 0.019, 0.024)[i], 14, 0.8))
    loft(b, rings, black)
    loft(b, [oval((-0.205, 0, 0.216), (1, 0, 0), (0, 1, 0), 0.014, 0.0055, 10, 0.7), oval((-0.200, 0, 0.196), (1, 0, 0), (0, 1, 0), 0.0065, 0.0050, 10, 0.7), oval((-0.190, 0, 0.186), (1, 0, 0), (0, 1, 0), 0.0040, 0.0045, 10, 0.7)], "SawEnamelRed")
    b.box((0.012, 0.004, 0.007), (-0.158, -0.050, 0.205), "SawEnamelRed", bevel=0.001)      # stop
    # The lead to the plug.
    b.tube([(-0.020, 0.030, 0.246), (0.004, 0.030, 0.262), (0.046, 0.026, 0.262), (0.070, 0.020, 0.244)], 0.0040, black, segs=8)
    # The bar: worn blue along the rails, bare where the chain has been, with its wheel in the nose.
    y, zc, r, x0, x1 = -0.0735, 0.066, 0.0370, 0.020, 0.505

    def outline(grow):
        out = []
        for k in range(19):
            a = math.radians(-90 + 10 * k)
            out.append((x1 + (r + grow) * math.cos(a), zc + (r + grow) * math.sin(a)))
        # Toward the body it narrows, as they do.
        return [(x0, zc - (r + grow) * 0.80), (0.150, zc - (r + grow) * 0.97), (0.300, zc - (r + grow) * 1.01)] + out + [(0.300, zc + (r + grow) * 1.01), (0.150, zc + (r + grow) * 0.97), (x0, zc + (r + grow) * 0.80)]
    for grow, thick, mat in ((-0.0045, 0.0026, "ToolBar"), (0.0, 0.0021, "ToolBare")):
        loft(b, [[(px, y - thick, pz) for px, pz in outline(grow)], [(px, y + thick, pz) for px, pz in outline(grow)]], mat)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        b.cyl(0.0024, 0.0008, (x1 + 0.0135 * math.cos(a), y - 0.0025, zc + 0.0135 * math.sin(a)), "ToolForged", rot=(90, 0, 0), segs=8)
    b.box((0.030, 0.0006, 0.0070), (0.140, y - 0.0027, zc), "BarnDark", bevel=0.0)
    # The chain, link by link: a cutter on every fourth, now on one side and now on the other, and a stop before it.
    line = [Vector((px, 0, pz)) for px, pz in outline(0.0030)]
    sag = lambda px: 0.0052 * math.exp(-((px - 0.30) / 0.11) ** 2)  # noqa: E731    it wants tightening, and hangs under the bar
    line = [Vector((p.x, 0, p.z - (sag(p.x) if p.z < zc else 0.0))) for p in line]
    finer = []
    for p, q in zip(line[:-1], line[1:]):
        m = max(1, int((q - p).length / 0.02))
        finer += [p.lerp(q, i / m) for i in range(m)]
    line = [Vector((p.x, 0, p.z - (sag(p.x) if p.z < zc and p.x < x1 else 0.0) * 0.8)) for p in finer] + [line[-1]]
    step, k, carry = 0.0093, 0, 0.0
    old = b.xform
    for p, q in zip(line[:-1], line[1:]):
        long = (q - p).length
        way = (q - p) / long
        s = carry
        while s < long:
            c = p + way * s
            turn = math.atan2(way.z, way.x)
            b.xform = old @ Matrix.Translation((c.x, y, c.z)) @ Matrix.Rotation(-turn, 4, "Y")
            kind, side = k % 4, (1 if (k // 4) % 2 else -1)
            # Out from the bar is -z along this way round it.
            if kind == 1:
                b.box((0.0110, 0.0014, 0.0075), (0, side * 0.0030, -0.0015), "ToolChain", bevel=0.0)
                b.box((0.0090, 0.0046, 0.0013), (-0.0010, side * 0.0015, -0.0062), "ToolBare", rot=(0, 7, 0), bevel=0.0)
                b.box((0.0024, 0.0014, 0.0040), (0.0062, side * 0.0030, -0.0045), "ToolChain", bevel=0.0)
            else:
                for t in ((-1, 1) if k % 2 else (0,)):
                    b.box((0.0118, 0.0013, 0.0066), (0, t * 0.0030, -0.0010), "ToolChain", bevel=0.0)
            if k % 2:
                b.cyl(0.0016, 0.0082, (0.0045, 0.0041, -0.0008), "ToolBare", rot=(90, 0, 0), segs=6)
            k += 1
            s += step
        carry = s - long
    b.xform = old
    # What it has thrown: sawdust in every corner, stuck in the oil.
    for x, yy, z, rx, ry, h in ((0.100, -0.082, 0.066, 0.016, 0.012, 0.008), (0.060, -0.074, 0.114, 0.050, 0.010, 0.007), (-0.030, -0.074, 0.114, 0.045, 0.009, 0.005), (-0.120, -0.050, 0.114, 0.026, 0.014, 0.006), (0.088, 0.030, 0.092, 0.012, 0.030, 0.007), (-0.150, 0.010, 0.058, 0.016, 0.040, 0.006)):
        lump = [[(x + rx * t * math.cos(a) * (0.8 + 0.3 * math.sin(3 * a + 9 * x)), yy + ry * t * math.sin(a), z + h * (1 - t * t)) for a in [2 * math.pi * j / 10 for j in range(11)]] for t in (1.0, 0.7, 0.35, 0.08)]
        sheet(b, lump, "Sawdust")
        b.poly([lump[3][j] for j in range(10)], "Sawdust")
    b.text("KVISTA", 0.0190, (-0.040, -0.0668, 0.2080), cream, bold=True)


# ------------------------------------------------------------------------ the chopping block
def block(b, r=0.205, high=0.37, seed=6):
    """A length of a thick pine. Its bark is off on one side, and thirty years of splitting have been on its top."""
    rng = random.Random(seed)
    segs = 30
    out = [1.0 + 0.045 * math.sin(2 * math.pi * j / segs * 2 + 1.0) + 0.022 * math.sin(2 * math.pi * j / segs * 5) + rng.uniform(-0.012, 0.012) for j in range(segs)]

    def ring(z, k, rough=0.0):
        return [(r * k * out[j] * math.cos(2 * math.pi * j / segs) * (1 + rough * (j % 2)), r * k * out[j] * math.sin(2 * math.pi * j / segs) * (1 + rough * (j % 2)), z + (0.010 * math.sin(2 * math.pi * j / segs + 0.5) if z > 0.2 else 0.0)) for j in range(segs)]
    loft(b, [ring(0.0, 1.10, 0.03), ring(0.05, 1.05, 0.035), ring(0.18, 1.0, 0.035), ring(high - 0.022, 0.99, 0.03)], "ToolBark", caps=(False, False))
    loft(b, [ring(high - 0.022, 0.955), ring(high - 0.005, 0.945), ring(high, 0.915)], "BarnPlankPale", caps=(False, True))
    top = high + 0.0008
    flat = lambda x, yy: (x, yy, top + 0.010 * (yy / r * math.cos(0.5) + x / r * math.sin(0.5)))  # noqa: E731
    # Rings of the years, cracks from the heart, and cuts from the edge of the axe.
    for q in (0.16, 0.30, 0.43, 0.57, 0.70, 0.82):
        for j in range(segs):
            if rng.random() < 0.18:
                continue
            a, c = 2 * math.pi * j / segs, 2 * math.pi * (j + 1) / segs
            pa, pc = out[j] * r * q, out[(j + 1) % segs] * r * q
            b.poly([flat(pa * math.cos(a), pa * math.sin(a)), flat((pa + 0.0018) * math.cos(a), (pa + 0.0018) * math.sin(a)), flat((pc + 0.0018) * math.cos(c), (pc + 0.0018) * math.sin(c)), flat(pc * math.cos(c), pc * math.sin(c))], "BarnPlank")
    for a, long, w in ((0.4, 0.90, 0.0045), (2.3, 0.72, 0.0035), (4.0, 0.88, 0.0050), (5.3, 0.55, 0.0028)):
        p = [flat(r * t * math.cos(a + 0.06 * math.sin(9 * t)) - s * w * t * math.sin(a), r * t * math.sin(a + 0.06 * math.sin(9 * t)) + s * w * t * math.cos(a)) for s, ts in ((-1, (0.03, 0.35, 0.7, 1.0)), (1, (1.0, 0.7, 0.35, 0.03))) for t in [long * q for q in ts]]
        b.poly([(x, yy, z + 0.0004) for x, yy, z in p], "BarnDark")
    for _ in range(26):
        x, yy, a, long = rng.gauss(0.03, 0.055), rng.gauss(-0.03, 0.055), rng.gauss(0.5, 0.45), rng.uniform(0.02, 0.045)
        dx, dy = math.cos(a), math.sin(a)
        b.poly([(px, py, pz + 0.0006) for px, py, pz in (flat(x - dx * long, yy - dy * long), flat(x + dy * 0.0016, yy - dx * 0.0016), flat(x + dx * long, yy + dy * long), flat(x - dy * 0.0016, yy + dx * 0.0016))], "BarnBeam")
