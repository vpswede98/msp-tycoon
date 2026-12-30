"""The yard of the sawmill: assets/models/sawmill_yard.glb, in the coordinates of build_sawmill.gd.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_outside.py

Seen from four places: beside the car, with a neighbour's house on the other side of the road, the office's window (toward -z), the shed's gable at x 14 where the post
box hangs, and the door of the saw house at x 35.8, z -47, from where the hut is seen again. Nothing
stands within 11 m in front of the window: the evening sun comes in low over the yard.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mathutils import Vector  # noqa: E402

import kit  # noqa: E402
import mill_hall_plan as hall  # noqa: E402
import mill_shed_plan as barn  # noqa: E402
import mill_timber as timber  # noqa: E402
from outside_kit import C, Mesh, add, bare_tree, cross, mix, noise, save, shade, spread, spruce, step, to_line, tuft, unit, window_out  # noqa: E402

OUT = os.path.join(kit.out_dir(sys.argv), "sawmill_yard.glb")
GROUND = -0.55
C.update({name: kit.srgb(value) for name, value in {
    "dust": "#A98C5E", "dust_new": "#C7A871", "mud": "#4F4536", "board": "#B4935F", "board_new": "#CBAA74", "board_grey": "#8B8473",
    "gap": "#1B1610", "log_end": "#BC9862", "log_heart": "#94703F", "pine_bark": "#5E4433", "loader": "#A5782C", "loader_dark": "#33322F",
    "hut": "#8E8B74", "hut_dark": "#5F5C4C", "roof_tin": "#6A6C69", "rust": "#6B4029", "oil": "#3D4A45", "black": "#131313",
    "neighbour": "#B08A48", "green_box": "#35523F", "car": "#5E7484", "car_dark": "#232425", "car_glass": "#2C363B", "lamp": "#C9CCC6", "tail": "#7C1F19", "plate": "#CFCEC4",
    "tarp": "#4A6A5E", "rope": "#B7A888", "block": "#94876E",
}.items()})

# The gravel road past the sawmill, and the wheel tracks in from it.
ROAD = [(-60.0, 19.0), (-14.0, 22.4), (12.0, 24.2), (90.0, 26.0)]
TRACK = [(1.6, 23.0), (-1.2, 16.0), (-4.5, 5.0), (-5.5, -5.0), (0.0, -10.6), (9.0, -11.5), (10.8, -20.0), (8.0, -32.0), (14.0, -41.0), (35.8, -44.5)]
# Where people walk, between the office and the saw house: past the shed's corner, past the heap, and between the planks to the steps.
FEET = [(-0.8, 1.6), (2.6, 3.0), (6.4, 0.6), (10.6, -8.0), (12.4, -14.0), (12.7, -22.6), (17.5, -28.5), (25.0, -31.6), (30.1, -34.4), (31.6, -38.2), (33.6, -42.0), (35.7, -44.6), (35.8, -45.9)]
# Where somebody stands or something is built, the ground is flat: middle x, z and how far each way.
FLAT = ((1.6, -1.4, 5.0, 3.4), (20, -18, 7.6, 5.4), (23, -52, 16.0, 6.2), (12.6, -18, 2.4, 3.2), (35.8, -45.8, 2.4, 2.4), (10.8, -28.0, 3.6, 4.0))


def height(x, z):
    """The ground, rutted where the loader goes."""
    far = max(0.0, math.hypot(x - 14, z + 24) - 42)
    y = GROUND - 0.02 + 0.10 * (noise(x * 0.35, z * 0.35, 2) - 0.6) + 0.03 * (noise(x * 1.7, z * 1.7, 3) - 0.5) + 0.018 * far
    d, _ = to_line(TRACK, x, z)
    y += 0.03 * math.exp(-(d / 0.5) ** 2) - 0.075 * math.exp(-((d - 0.95) / 0.24) ** 2)
    for cx, cz, rx, rz in FLAT:
        inside = 1 - step(0.85, 1.15, max(abs(x - cx) / rx, abs(z - cz) / rz))
        y = y * (1 - inside) + (GROUND - 0.03) * inside
    return y


def ground_colour(x, z):
    """What it is made of there: (colour, how much of it is grass, how long snow stays)."""
    d, _ = to_line(TRACK, x, z)
    a, b = noise(x * 0.5, z * 0.5, 7), noise(x * 2.1, z * 2.1, 8)
    near_saw = math.exp(-max(0.0, math.hypot(x - 19, z + 43) - 4) / 9.0)
    c = mix(C["gravel"], C["dust"], min(1.0, 0.25 + 0.55 * a + 0.8 * near_saw))
    c = mix(c, C["mud"], (1 - step(0.9, 1.7, d)) * (0.35 + 0.5 * b))
    grass = step(20, 30, math.hypot((x - 12) * 0.72, z + 22) + 5 * (a - 0.5)) * step(1.6, 2.6, d)
    r, _ = to_line(ROAD, x, z)
    road = 1 - step(1.7, 2.5, r + 0.5 * (b - 0.5))
    c, grass = mix(c, shade(C["gravel"], 0.92), road), grass * (1 - road)
    return shade(mix(c, C["grass"], grass), 0.85 + 0.35 * b), grass * 0.8, 0.5


def ground_lines():
    """Where the ground is cut into faces: across, and away."""
    return spread(-46, 74, 4, 0.55, 1.055), spread(-78, 48, -14, 0.55, 1.05)[::-1]


def lies(x, z):
    """How high the ground's own faces are there. They are wide, so that height() can be some centimetres above or below them."""
    xs, zs = ground_lines()
    i = max(k for k in range(len(xs) - 1) if xs[k] <= x)
    j = max(k for k in range(len(zs) - 1) if (zs[k] - z) * (zs[0] - zs[-1]) >= 0)
    u, v = (x - xs[i]) / (xs[i + 1] - xs[i]), (z - zs[j]) / (zs[j + 1] - zs[j])
    y00, y10, y01, y11 = height(xs[i], zs[j]), height(xs[i + 1], zs[j]), height(xs[i], zs[j + 1]), height(xs[i + 1], zs[j + 1])
    # Either way the four corners are cut in two, the higher of them.
    one = y00 + (y10 - y00) * u + (y11 - y10) * v if u >= v else y00 + (y01 - y00) * v + (y11 - y01) * u
    two = y00 + (y10 - y00) * u + (y01 - y00) * v if u + v <= 1 else y11 + (y01 - y11) * (1 - u) + (y10 - y11) * (1 - v)
    return max(one, two)


def lying(x, z, a, long):
    """A frame for something straight that lies on the ground, half as long as `long`: it rests on what is highest under it."""
    c, s = math.cos(a), math.sin(a)
    under = [(u, lies(x + c * u, z + s * u)) for u in [long * k / 4 for k in range(-4, 5)]]
    slope = (under[-1][1] - under[0][1]) / (2 * long)
    y = max(h - slope * u for u, h in under)
    return lambda u, v, w: (x + c * u - s * w, y + slope * u + v, z + s * u + c * w)


def ground(m):
    xs, zs = ground_lines()
    m.grid([[(x, height(x, z), z) for x in xs] for z in zs], lambda j, i: ground_colour(xs[i], zs[j]))
    # Splinters, bark and bits of board, trodden in.
    rng = random.Random(5)
    for _ in range(420):
        x, z = rng.uniform(-16, 34), rng.uniform(-44, -5)
        if 14 < x < 26 and -22 < z < -14:
            continue
        a, l, w = rng.uniform(0, 3.14), rng.uniform(0.05, 0.45), rng.uniform(0.015, 0.04)
        kind = rng.choice(("board", "pine_bark", "pine_bark", "dust_new", "board_grey"))
        tone = shade(C[kind], rng.uniform(0.6, 1.1))
        # An old grey one was so plain and so pale that it looked like a strip of glass on the sand, or a slab on its
        # end. Wood has a grain, and what has lain here for years is darker than the sand.
        if kind == "board_grey":
            tone = shade(mix(C["board_grey"], C["pine_bark"], 0.6), 0.72)
        # The larger ones have a thickness and stick up at one end. The rest is chips.
        if l > 0.17:
            # On the ground itself: where it had sunk to its upper side, only a tint in the sand was left of it.
            thick, sunk = rng.uniform(0.016, 0.026), rng.uniform(-0.006, 0.0)
            timber.board(m, lying(x, z, a, l), (-l, l), (sunk, sunk + thick), (-w, w), tone, shade(tone, 0.8), random.Random(int(l * 1e6)))
            continue
        c, s, y = math.cos(a), math.sin(a), lies(x, z) + 0.008
        l, w = l * 0.55, w * 0.8
        m.face([(x - c * l - s * w, y, z - s * l + c * w), (x + c * l * 0.8 - s * w, y, z + s * l * 0.8 + c * w), (x + c * l + s * w, y + 0.006, z + s * l - c * w), (x - c * l * 0.7 + s * w, y + 0.006, z - s * l * 0.7 - c * w)], tone)


def trodden(m):
    """The path of the lad with the order list, forty times a day: a foot or two wide, dark where the dust has been carried off, and with a
    pale edge of what was kicked aside. It is laid on the ground's own faces, which are wider apart than the path is broad."""
    line, walked = [], 0.0
    for (ax, az), (bx, bz) in zip(FEET[:-1], FEET[1:]):
        long = math.hypot(bx - ax, bz - az)
        n = max(1, round(long / 0.45))
        for k in range(n):
            t = k / n
            line.append((ax + (bx - ax) * t, az + (bz - az) * t))
    line.append(FEET[-1])
    for _ in range(6):      # nobody turns on a point
        line = [line[0]] + [((a[0] + 2 * b[0] + c[0]) / 4, (a[1] + 2 * b[1] + c[1]) / 4) for a, b, c in zip(line, line[1:], line[2:])] + [line[-1]]
    across, rows, tones = (-1.0, -0.72, -0.40, 0.0, 0.40, 0.72, 1.0), [], []
    for k, (x, z) in enumerate(line):
        (px, pz), (qx, qz) = line[max(k - 1, 0)], line[min(k + 1, len(line) - 1)]
        long = math.hypot(qx - px, qz - pz)
        nx, nz = -(qz - pz) / long, (qx - px) / long
        sway = 0.16 * (noise(k * 0.21, 3.0, 11) - 0.5)
        half = 0.46 + 0.22 * (noise(k * 0.37, 9.0, 12) - 0.5)
        ends = min(1.0, k / 4.0, (len(line) - 1 - k) / 2.0 + 0.4)
        row, tone = [], []
        for a in across:
            gx, gz = x + nx * (a * half + sway), z + nz * (a * half + sway)
            row.append((gx, lies(gx, gz) + 0.010, gz))
            base, grass, snow = ground_colour(gx, gz)
            # Some steps are deeper than others, and in places the wind and the loader have laid the dust back over it.
            covered = step(0.30, 0.62, noise(k * 0.16, 5.0, 14))
            worn = (1 - step(0.15, 0.98, abs(a))) * ends * (0.26 + 0.46 * noise(k * 0.9, a * 1.6, 13)) * (0.55 + 0.45 * covered)
            kicked = math.exp(-((abs(a) - 0.72) / 0.16) ** 2) * ends * 0.45 * noise(k * 0.7, a * 3.0, 15)
            tone.append((mix(mix(base, shade(C["mud"], 1.05), worn), C["dust_new"], kicked), grass * (1 - worn), snow * (1 - 0.7 * worn)))
        rows.append(row)
        tones.append(tone)
    m.grid(rows, lambda j, i: tones[j][i])


def frame(x, y, z, yaw):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return lambda u, v, w: (x + c * u + s * w, y + v, z - s * u + c * w)


def stack(m, x, z, yaw, long, wide, layers, thick, seed, tone, cover=""):
    """A stack of boards, and what lies on it: "tin" is old roofing sheets, "tarp" a tarpaulin, with whatever was at hand on top."""
    y = height(x, z) + 0.02
    p = frame(x, y, z, yaw)
    top, solids = timber.stack(m, p, long, wide, layers, thick, seed, tone, cover)
    rng = random.Random(seed + 100)
    if cover == "tin":
        for u in (-0.33, 0.02, 0.36):
            timber.board(m, lambda u_, v_, w_: p(w_, v_, -u_), (-wide / 2 - 0.05, wide / 2 + 0.05), (top, top + 0.045), (u * long - 0.04, u * long + 0.04), C["board_grey"], C["board_grey"], rng)
        third = long / 3
        for i in (0, 2, 1):
            u = -long / 2 + third * i
            timber.tin(m, p, (u - 0.10, u + third + 0.10), (-wide / 2 - rng.uniform(0.16, 0.30), wide / 2 + rng.uniform(0.16, 0.30)), top + 0.048 + (0.022 if i == 1 else 0.0), "roof_tin", 0.75 if i == 1 else 0.25, rng, twist=rng.uniform(-0.07, 0.07))
        lid = top + 0.085
    elif cover == "tarp":
        outline = timber.tarp(m, p, top, solids, "tarp", seed)
        timber.check_tarp(outline, solids, "stack %d" % seed)
        lid = top + 0.030
    if cover:
        # What holds it down: a tyre, half a concrete block, a slab with the bark on.
        up = tuple(a - b for a, b in zip(p(0, 1, 0), p(0, 0, 0)))
        tyre(m, p(-long * 0.24, lid + 0.10, 0.12), up, 0.31, 0.19, "black")
        if cover == "tarp":
            timber.board(m, p, (-long * 0.02, long * 0.47), (lid + 0.012, lid + 0.062), (-0.34, -0.19), C["board_grey"], C["board_grey"], rng)
            return
        m.box(p(long * 0.33, lid + 0.075, -0.18), (0.39, 0.19, 0.19), C["block"], yaw=yaw + 17, foot=0.8, bottom=True)
        m.box(p(long * 0.05, lid + 0.075, 0.30), (0.39, 0.19, 0.19), shade(C["block"], 0.85), yaw=yaw - 8, foot=0.8, bottom=True)


def logs(m, x, z, yaw, long, count, seed, bark):
    timber.logs(m, frame(x, height(x, z), z, yaw), long, count, seed, bark)


def firewood(m, x, z, yaw, long, deep, high, seed):
    p = frame(x, height(x, z) + 0.05, z, yaw)
    timber.firewood(m, p, long, deep, high, seed)
    rng = random.Random(seed)
    timber.tin(m, p, (-long / 2 - 0.15, 0.10), (-deep / 2 - 0.14, deep / 2 + 0.16), high + 0.055, "roof_tin", 0.7, rng)
    timber.tin(m, p, (-0.05, long / 2 + 0.18), (-deep / 2 - 0.10, deep / 2 + 0.18), high + 0.078, "roof_tin", 0.3, rng, twist=0.05)
    m.box(p(0.02, high + 0.20, 0.05), (0.39, 0.19, 0.19), C["block"], yaw=yaw + 60, foot=0.8, bottom=True)


def boarded(m, a, b, low, high, colour, seed, roof=None, even=1.0):
    """A wall of boards with laths over the joints, from a to b (x, z). Walking from a to b with the
    house on the right hand side as seen on a map with z down, its face is on the line itself. `even` is how much the
    boards differ in tone: a wall that has been painted differs less."""
    rng = random.Random(seed)
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    dx, dz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
    top = roof or (lambda t: high)

    def p(t, y, deep):
        return (a[0] + dx * t + dz * deep, y, a[1] + dz * t - dx * deep)
    t, back = 0.0, 0.022
    while t < length - 0.02:
        w = min(rng.uniform(0.165, 0.205), length - t)
        tone = shade(colour, 1 + (rng.uniform(0.80, 1.14) - 1) * even)
        foot = shade(mix(tone, C["dust"], 0.45), 0.8)
        lo = low + rng.uniform(-0.015, 0.02)
        mid = lo + 0.55
        a0, k = timber.GRAIN + rng.uniform(-3, 3), rng.uniform(0, 6)
        timber.put(m, [p(t, lo, back), p(t + w, lo, back), p(t + w, mid, back), p(t, mid, back)], [(a0, k + lo), (a0 + w, k + lo), (a0 + w, k + mid), (a0, k + mid)], [foot, foot, tone, tone])
        timber.put(m, [p(t, mid, back), p(t + w, mid, back), p(t + w, top(t + w), back), p(t, top(t), back)], [(a0, k + mid), (a0 + w, k + mid), (a0 + w, k + top(t + w)), (a0, k + top(t))], tone)
        if t > 0.05:
            q, lath = 0.022, shade(colour, 1 + (rng.uniform(0.74, 1.08) - 1) * even)
            m.face([p(t - q, lo, 0), p(t + q, lo, 0), p(t + q, top(t), 0), p(t - q, top(t), 0)], [shade(lath, 0.7), shade(lath, 0.7), lath, lath])
            for e in (-q, q):
                m.face([p(t + e, lo, back), p(t + e, lo, 0), p(t + e, top(t), 0), p(t + e, top(t), back)], shade(lath, 0.6))
        t += w


def tyre(m, at, axis, radius, wide, hub="loader_dark"):
    d = unit(axis)
    u = unit(cross(d, (0.1, 1.0, 0.2)))
    v = cross(d, u)
    n = 18
    ring = [(math.cos(2 * math.pi * k / n), math.sin(2 * math.pi * k / n)) for k in range(n + 1)]

    def p(w, r, c, s):
        return add(add(add(at, d, w * wide), u, radius * r * c), v, radius * r * s)
    profile = ((-0.5, 0.55), (-0.5, 0.92), (-0.36, 1.0), (0.36, 1.0), (0.5, 0.92), (0.5, 0.55))
    m.grid([[p(w, r, c, s) for c, s in ring] for w, r in profile], lambda j, i: (shade(C["rubber"], 1.6 if j in (2, 3) and i % 2 else 1.1), 0.0, 0.0), smooth=False)
    for side in (-1, 1):
        m.face([p(0.42 * side, 0.56, c, s) for c, s in ring[:-1]], C[hub])
        m.face([p(0.45 * side, 0.20, c, s) for c, s in ring[:-1]], shade(C[hub], 0.6))


def shed_back(m, low):
    """Toward the lumber track. Laths have come off the joints here, and what shows between the boards is a hole. The inside is
    made by make_sawmill_shed_inside.py."""
    rng = random.Random(13)
    red, z, eave = C["red"], barn.BACK, barn.EAVE
    for x0, x1, lath in barn.back_boards():
        tone = shade(red, rng.uniform(0.80, 1.14))
        foot = shade(mix(tone, C["dust"], 0.45), 0.8)
        lo = low + rng.uniform(-0.015, 0.02)
        a0, k = timber.GRAIN + rng.uniform(-3, 3), rng.uniform(0, 6)
        for y0, y1, colours in ((lo, lo + 0.55, [foot, foot, tone, tone]), (lo + 0.55, eave, tone)):
            timber.put(m, [(x1, y0, z + 0.022), (x0, y0, z + 0.022), (x0, y1, z + 0.022), (x1, y1, z + 0.022)], [(a0 + x1 - x0, k + y0), (a0, k + y0), (a0, k + y1), (a0 + x1 - x0, k + y1)], colours)
        if lath and x1 < barn.EAST - 0.05:
            tone, q, x = shade(red, rng.uniform(0.74, 1.08)), 0.022, x1 + 0.002
            m.face([(x + q, lo, z), (x - q, lo, z), (x - q, eave, z), (x + q, eave, z)], [shade(tone, 0.7), shade(tone, 0.7), tone, tone])
            for e in (-q, q):
                m.face([(x + e, lo, z + 0.022), (x + e, lo, z), (x + e, eave, z), (x + e, eave, z + 0.022)], shade(tone, 0.6))


def shed_leaf():
    """The sliding door as the yard sees it. Origin: its lower corner toward the gable, on the middle of its thickness."""
    m = Mesh("ShedLeaf", 9)
    rng = random.Random(29)
    wide, foot, top = barn.LEAF
    high, z = top - foot, 0.024
    x = 0.0
    while x < wide - 0.02:
        w = min(rng.uniform(0.165, 0.205), wide - x)
        # Its lower edge has been wet every winter, and somebody has mended it with a board that was never painted.
        new = 1.60 < x < 1.78
        tone = shade(C["board_grey"] if new else C["red"], rng.uniform(0.82, 1.12))
        low = shade(mix(tone, C["dust"], 0.5), 0.75)
        lo, a0, k = rng.uniform(0.0, 0.025), timber.GRAIN + rng.uniform(-3, 3), rng.uniform(0, 6)
        for y0, y1, colours in ((lo, 0.5, [low, low, tone, tone]), (0.5, high, tone)):
            timber.put(m, [(x, y0, z), (x + w - 0.004, y0, z), (x + w - 0.004, y1, z), (x, y1, z)], [(a0, k + y0), (a0 + w, k + y0), (a0 + w, k + y1), (a0, k + y1)], colours)
        x += w
    for side in (0.0, wide):
        m.face([(side, 0, -0.022), (side, 0, z), (side, high, z), (side, high, -0.022)], shade(C["wood_old"], 0.6))
    m.face([(0, high, -0.022), (0, high, z), (wide, high, z), (wide, high, -0.022)], shade(C["wood_old"], 0.6))
    # Two flat irons with a wheel each, that go in the rail, and a handle that is a bent bar.
    iron = shade(C["rust"], 0.75)
    for x in (0.42, wide - 0.38):
        m.box((x, high - 0.13, z + 0.008), (0.055, 0.50, 0.012), iron, bottom=True)
        m.box((x, high + 0.10, z + 0.020), (0.045, 0.12, 0.012), iron, bottom=True)
        for y in (high - 0.32, high - 0.12):
            m.box((x, y, z + 0.018), (0.024, 0.024, 0.012), shade(C["wood_old"], 0.5))
        rim = [(x + 0.045 * math.cos(math.pi * k / 6), high + 0.145 + 0.045 * math.sin(math.pi * k / 6), z + 0.036) for k in range(12)]
        m.face(rim, shade(iron, 1.2))
    m.path([(0.20, 1.02, z), (0.20, 1.03, z + 0.055), (0.20, 1.27, z + 0.060), (0.20, 1.28, z)], 0.009, shade(C["wood_old"], 0.75), 6)
    m.face([(0.12, 0.92, z + 0.001), (0.30, 0.94, z + 0.001), (0.29, 1.36, z + 0.001), (0.13, 1.33, z + 0.001)], shade(mix(C["red"], C["wood_old"], 0.6), 0.75))
    return m


def shed(m):
    red = C["red"]
    x0, x1, z0, z1, eave, ridge = 14.0, 26.0, -22.0, -14.0, 2.45, 4.35
    low, mid = GROUND - 0.05, (z0 + z1) / 2
    boarded(m, (x0, z0), (x0, z1), low, eave, red, 11, lambda t: eave + (ridge - eave) * (1 - abs(t / 4.0 - 1)))
    a, b, top = barn.DOOR
    boarded(m, (x0, z1), (a, z1), low, eave, red, 12)
    boarded(m, (a, z1), (b, z1), top, eave, red, 15)
    boarded(m, (b, z1), (x1, z1), low, eave, red, 16)
    shed_back(m, low)
    # Round the door: a frame nobody painted, the rail it hangs in, a stone to step on and what stops it at each end.
    old = shade(C["wood_old"], 0.85)
    for x in (a, b):
        m.box((x, (low + top) / 2, z1 - 0.01), (0.11, top - low, 0.07), old, foot=0.6)
    m.box(((a + b) / 2, top + 0.05, z1 - 0.01), (b - a + 0.24, 0.11, 0.07), old, bottom=True)
    r0, r1, ry = barn.RAIL
    m.box(((r0 + r1) / 2, ry + 0.045, z1 + 0.030), (r1 - r0 + 0.10, 0.15, 0.05), shade(C["wood_old"], 0.7), bottom=True)
    m.box(((r0 + r1) / 2, ry + 0.030, z1 + 0.121), (r1 - r0, 0.060, 0.008), shade(C["rust"], 0.8), bottom=True)
    for x in (r0 + 0.02, r1 - 0.02):
        m.box((x, ry + 0.04, z1 + 0.090), (0.03, 0.16, 0.08), shade(C["rust"], 0.6), bottom=True)
    for i, (x, wide) in enumerate(((a + 0.42, 0.74), (a + 1.24, 0.80), (a + 2.03, 0.70))):
        m.box((x, GROUND - 0.035, z1 + 0.30 + 0.03 * (i % 2)), (wide, 0.075, 0.46 - 0.05 * (i % 2)), shade(C["stone"], (0.80, 0.92, 0.86)[i]), yaw=(2, -3, 1)[i], foot=0.7)
    boarded(m, (x1, z1), (x1, z0), low, eave, shade(red, 0.9), 14, lambda t: eave + (ridge - eave) * (1 - abs(t / 4.0 - 1)))
    for side in (-1, 1):
        ez, ey = mid + side * 4.55, eave - 0.24
        rows = []
        for i in range(37):
            x, k = x0 - 0.45 + (x1 - x0 + 0.9) * i / 36, 0.018 * (i % 2)
            rows.append([(x, ridge + 0.06 + k, mid), (x, ey + k, ez)])
        m.grid(rows if side > 0 else rows[::-1], lambda j, i: (shade(C["roof_tin"] if j % 11 else C["rust"], 0.9 + 0.12 * (j % 3)), 0.0, 0.8), smooth=False)
        # Barge boards, white once.
        a, b = (x0 - 0.44, ridge - 0.02, mid), (x0 - 0.44, ey - 0.02, ez)
        m.face([add(a, (0, -0.17, 0)), add(b, (0, -0.17, 0)), b, a], shade(C["white"], 0.72))
        m.face([(x0 - 0.44, ridge, mid), (x0 - 0.44, ey, ez), (x0, ey + 0.02, ez), (x0, ridge + 0.02, mid)], shade(C["wood"], 0.5))
        m.box((x0 - 0.012, (low + eave) / 2, mid + side * 3.93), (0.026, eave - low, 0.14), shade(C["white"], 0.7), foot=0.6)
    # A hatch high up, and last year's grass along the foot.
    m.box((x0 - 0.014, 2.75, mid), (0.03, 0.80, 0.90), shade(red, 0.75))
    for y in (2.50, 3.0):
        m.box((x0 - 0.034, y, mid), (0.02, 0.10, 0.86), shade(red, 0.9))
    rng = random.Random(3)
    for _ in range(60):
        z = rng.uniform(z0, z1)
        if not -18.6 < z < -17.2:
            tuft(m, x0 - rng.uniform(0.03, 0.30), GROUND - 0.03, z, rng.uniform(0.12, 0.5), rng, blades=5, wide=0.006)
    # Leaning on it: slabs, and a tyre.
    for i in range(7):
        m.box((x0 - 0.30 + 0.02 * (i % 3), GROUND + 0.85 + 0.05 * (i % 2), -20.0 - 0.16 * i), (0.035, 1.75 + 0.1 * (i % 2), 0.15), shade(C["board_grey"], 0.8 + 0.08 * (i % 4)), lean=(0.24, rng.uniform(-0.1, 0.1)))
    tyre(m, (x0 - 0.20, GROUND + 0.36, -15.9), (1, 0.28, 0), 0.40, 0.20)


def saw_house_walls(m):
    """What the yard sees of the walls. There is a hall behind them, so what is open is a hole. The inside is made by make_sawmill_hall.py."""
    red = C["red_old"]
    x0, x1, z1, z0, eave, ridge = hall.WEST, hall.EAST, hall.FRONT, hall.BACK, hall.EAVE, hall.RIDGE
    low, deep = GROUND - 0.05, z1 - z0
    a, b, top = hall.OPENING
    boarded(m, (x0, z1), (a, z1), low, eave, red, 21)
    boarded(m, (a, z1), (b, z1), top, eave, red, 26)
    x, seed = b, 27
    for wx, wy, wide, high in hall.WINDOWS:
        boarded(m, (x, z1), (wx - wide / 2, z1), low, eave, red, seed)
        boarded(m, (wx - wide / 2, z1), (wx + wide / 2, z1), low, wy - high / 2, red, seed + 1)
        boarded(m, (wx - wide / 2, z1), (wx + wide / 2, z1), wy + high / 2, eave, red, seed + 2)
        window_out(m, wx, wy, z1 + 0.01, wide, high, (0, 1), True, lit=True)
        x, seed = wx + wide / 2, seed + 3
    boarded(m, (x, z1), (35.25, z1), low, eave, red, seed)
    boarded(m, (36.35, z1), (x1, z1), low, eave, red, 22)
    m.box((35.8, (2.20 + eave) / 2, z1 - 0.02), (1.10, eave - 2.20, 0.03), red)
    m.box((35.8, (GROUND + 0.0) / 2, z1 + 0.02), (1.14, -GROUND, 0.06), C["stone"])
    slope = lambda t: eave + (ridge - eave) * (1 - abs(2 * t / deep - 1))  # noqa: E731
    boarded(m, (x0, z0), (x0, z1), low, eave, red, 23, slope)
    boarded(m, (x1 + 0.022, z1), (x1 + 0.022, z0), low, eave, red, 24, slope)
    # Toward the wood there are no laths over the joints. Nobody has ever seen that side.
    rng = random.Random(25)
    for u0, u1, v0, v1 in hall.back_boards():
        tone = shade(red, rng.uniform(0.75, 1.0))
        m.face([(u1, v0, z0), (u0, v0, z0), (u0, v1, z0), (u1, v1, z0)], [shade(tone, 0.7), shade(tone, 0.7), tone, tone])
    # Round the mouth where the logs go in.
    for x in (a, b):
        m.box((x, (GROUND + top) / 2, z1 + 0.05), (0.18, top - GROUND + 0.10, 0.10), shade(C["wood_old"], 0.8))
    m.box(((a + b) / 2, top + 0.08, z1 + 0.05), (b - a + 0.34, 0.24, 0.12), shade(C["wood_old"], 0.8), bottom=True)
    # A ledge of concrete that the wheels go over, and the edge is worn.
    m.box(((a + b) / 2, (GROUND + hall.FLOOR) / 2 - 0.04, z1 + 0.02), (b - a, 0.13, 0.30), shade(C["stone"], 0.85), foot=0.8)


def log_table(m):
    """Where the loader puts the logs down, along the wall. From here they are rolled in to the saw, on the beams that go on inside."""
    left, right = 14.05, 16.65
    for x in (left, right):
        m.box((x, GROUND + 0.93, -44.92), (0.12, 0.16, 3.66), C["oil"], bottom=True)
        for z in (-46.2, -44.8, -43.3):
            m.box((x, GROUND + 0.33, z), (0.14, 1.00, 0.14), shade(C["oil"], 0.85), foot=0.7)  # down into the sand
        m.box((x, GROUND + 1.16, -43.12), (0.09, 0.34, 0.09), shade(C["oil"], 0.8))
    for z in (-46.2, -43.3):
        m.box(((left + right) / 2, GROUND + 0.40, z), (right - left, 0.10, 0.08), shade(C["oil"], 0.75), bottom=True)
    p = frame((left + right) / 2, GROUND + 1.01, 0.0, 90)
    at = -43.38
    for r, slid in ((0.165, 0.10), (0.135, -0.14), (0.150, 0.03), (0.125, 0.22), (0.170, -0.05)):
        at -= r
        timber.log(m, p, -at, r - 0.004, r, 1.98 + slid, -1.92 + slid, "pine_bark", C["log_end"], random.Random(int(r * 1000)), sides=14)
        at -= r + (0.02 if r > 0.13 else 0.26)


def saw_house(m):
    x0, x1, z1, z0, eave, ridge = hall.WEST, hall.EAST, hall.FRONT, hall.BACK, hall.EAVE, hall.RIDGE
    mid = (z0 + z1) / 2
    saw_house_walls(m)
    log_table(m)
    for side in (-1, 1):
        rows = []
        for i in range(61):
            k = 0.02 * (i % 2) - 0.10 * math.sin(math.pi * i / 60) - 0.05 * noise(i * 0.2, 1.0, 5)
            x = x0 - 0.5 + (x1 - x0 + 1.0) * i / 60
            rows.append([(x, ridge + 0.05 + k, mid), (x, eave - 0.22 + k, mid + side * 5.75)])
        m.grid(rows if side > 0 else rows[::-1], lambda j, i: (shade(mix(C["roof_tin"], C["rust"], 0.8 * noise(j * 0.35, 4.0, 9)), 0.8 + 0.1 * (j % 3)), 0.0, 0.8), smooth=False)
    for i, high in enumerate((0.37, 0.19)):
        m.box((35.8 - 0.03 * i, GROUND + high / 2 - 0.03, z1 + 0.24 + 0.34 * i), (1.5 + 0.16 * i, high + 0.06, 0.46), C["stone"], foot=0.7)
    blower(m, z1)
    sawdust(m)


def duct(m, points, radius, rims):
    """A pipe of sheet metal through a list of points, in one piece round the bends. `rims` are how far along it one
    length is riveted to the next."""
    n, rings, walked = 14, [], [0.0]
    for a, b in zip(points[:-1], points[1:]):
        walked.append(walked[-1] + math.dist(a, b))

    def ring(at, way, r):
        d = unit(way)
        u = unit(cross((0.0, 0.35, 1.0) if abs(d[1]) > 0.8 else (0.0, 1.0, 0.0), d))
        v = cross(d, u)
        return [add(add(at, u, r * math.cos(2 * math.pi * k / n)), v, r * math.sin(2 * math.pi * k / n)) for k in range(n + 1)]
    ways = []
    for i in range(len(points)):
        before = unit(tuple(b - a for a, b in zip(points[max(i - 1, 0)], points[max(i, 1)])))
        after = unit(tuple(b - a for a, b in zip(points[min(i, len(points) - 2)], points[min(i + 1, len(points) - 1)])))
        ways.append(add(before, after))
    rings = [ring(p, w, radius) for p, w in zip(points, ways)]
    zinc = C["zinc"]
    m.grid(rings[::-1], lambda j, i: (shade(zinc, 0.90 + 0.12 * noise(j * 1.7, 3.0, 8)), 3.0, 0.0))
    # Its inside, where one looks up into the end of it.
    end, way = points[-1], unit(ways[-1])
    m.grid([ring(end, way, radius - 0.004), ring(add(end, way, -0.30), way, radius - 0.004)][::-1], lambda j, i: (shade(zinc, 0.12 if j == 0 else 0.45), 3.0, 0.0))
    m.face([add(q, way, -0.30) for q in ring(end, way, radius)[:-1]], shade(zinc, 0.06), 0.0, 3.0)
    for at in rims:
        i = max(k for k in range(len(walked)) if walked[k] <= at)
        i = min(i, len(points) - 2)
        t = (at - walked[i]) / (walked[i + 1] - walked[i])
        here = tuple(p + (q - p) * t for p, q in zip(points[i], points[i + 1]))
        d = unit(tuple(q - p for p, q in zip(points[i], points[i + 1])))
        m.grid([ring(add(here, d, k), d, radius + r) for k, r in ((-0.022, 0.001), (-0.018, 0.017), (0.018, 0.017), (0.022, 0.001))][::-1], lambda j, i: (shade(zinc, 0.80), 3.0, 0.0), smooth=False)


def blower(m, wall):
    """The pipe the sawdust is blown out through: out of the wall, up, over two trestles, and down over the heap."""
    x, y = hall.PIPE
    points = [(x, y, wall - 0.10), (x, y, wall + 0.42), (x + 0.02, y + 0.06, wall + 0.62), (x + 0.05, y + 0.20, wall + 0.80), (x + 0.10, y + 0.42, wall + 1.02), (x + 0.14, y + 0.55, wall + 1.22), (x + 0.18, y + 0.62, wall + 1.48),
              (25.50, 4.12, wall + 5.72), (25.545, 4.09, wall + 5.96), (25.57, 3.99, wall + 6.15), (25.585, 3.84, wall + 6.28), (25.59, 3.55, wall + 6.36)]
    duct(m, points, 0.17, (0.46, 1.62, 2.75, 3.9, 5.05, 5.98, 6.72))
    # A sheet of tin round the hole in the wall, and what has leaked out there has run down the boards.
    m.box((x, y, wall + 0.012), (0.52, 0.52, 0.012), shade(C["zinc"], 0.7), bottom=True)
    for z in (wall + 2.20, wall + 4.40):
        t = (z - (wall + 1.48)) / 4.24
        px, py = 24.68 + 0.82 * t, 3.82 + 0.30 * t
        for side in (-1, 1):
            m.stick((px + side * 0.55, height(px, z) - 0.12, z), (px + side * 0.12, py + 0.10, z), 0.060, 0.045, C["pole"], 8)
        for high, half in ((1.15, 0.42), (py - 0.215, 0.24)):
            m.box((px, high, z + 0.062), (half * 2, 0.095, 0.030), C["board_grey"], bottom=True)
        # An iron band over the pipe holds it down.
        band = [(px + 0.182 * math.cos(math.radians(a)), py + 0.182 * math.sin(math.radians(a)), z + 0.03) for a in range(-10, 191, 20)]
        m.path(band, 0.009, C["rust"], 4)


def dust_high(x, z):
    """How high the sawdust lies there over the ground. It slides at one angle, so it is cones, and what the loader
    has taken from the front stands steeper."""
    high = 0.0
    for cx, cz, top, lean in ((25.60, -40.36, 2.62, 0.70), (26.75, -39.35, 1.55, 0.72), (24.10, -38.95, 1.05, 0.55)):
        dx, dz = x - cx, z - cz
        turn, d = math.atan2(dz, dx), math.sqrt(dx * dx + dz * dz + 0.06)
        slid = 1.0 + 0.07 * math.sin(3 * turn + cx) + 0.05 * math.sin(5 * turn + 2 * cx) + 0.16 * (noise(turn * 3 + 9, d * 0.7, 4) - 0.5)
        a = (top - lean * d * slid) / 0.22
        high = max(high, 0.22 * (math.log1p(math.exp(min(a, 40.0))))) if a < 40 else max(high, top - lean * d * slid)
    # Three bites out of it with the bucket, and what fell down after them.
    for cx, cz, r in ((25.35, -36.80, 1.15), (26.55, -36.60, 1.05)):
        d = math.hypot(x - cx, (z - cz) * 0.8)
        if d < r + 1.6:
            high = min(high, max(0.05 + 0.10 * noise(x * 2, z * 2, 5), (d - r) * 1.5 + 0.10))
    return high - 0.055 + 0.035 * (noise(x * 1.9, z * 1.9, 14) - 0.5)


def sawdust(m):
    """What the pipe has blown out since they last drove any of it away. It ends as a thin layer, not with an edge."""
    xs = spread(20.6, 31.4, 25.6, 0.17, 1.035)
    zs = spread(-45.0, -35.6, -39.6, 0.17, 1.035)[::-1]
    ground = [C["dust_new"], C["dust"]]

    def colour(j, i):
        x, z = xs[i], zs[j]
        h = dust_high(x, z)
        fresh = math.exp(-(((x - 25.6) ** 2 + (z + 40.36) ** 2) / 2.4))
        old = mix(shade(ground[0], 0.92), shade(C["dust"], 0.98), min(1.0, 0.25 + 0.7 * noise(x * 0.9, z * 0.9, 6)))
        tone = mix(old, shade(ground[0], 1.10), fresh)
        # Darker streaks where wetter dust has come, and toward the edge the ground is seen through it.
        tone = shade(tone, 0.94 + 0.12 * noise(math.atan2(z + 40.36, x - 25.6) * 5, math.hypot(x - 25.6, z + 40.36) * 0.6, 12))
        under, grass, hold = ground_colour(x, z)
        thick = step(-0.05, 0.13, h + 0.05 * (noise(x * 3.1, z * 3.1, 15) - 0.5))
        return (mix(under, tone, thick), grass * (1 - thick), 0.4)
    m.grid([[(x, height(x, z) + dust_high(x, z), z) for x in xs] for z in zs], colour)


def hut(m):
    """The outside of the office itself, seen from the shed and from the saw house, and walked past every time."""
    x0, x1, z0, z1, low, high = -1.74, 5.04, -3.04, 0.24, -0.16, 2.42
    paint = C["hut"]

    def wall(a, b, seed, lo=low, hi=high):
        boarded(m, a, b, lo, hi, paint, seed, even=0.28)
    wall((x1, z0), (2.94, z0), 41)
    wall((1.26, z0), (x0, z0), 42)
    wall((2.94, z0), (1.26, z0), 43, low, 0.94)
    wall((2.94, z0), (1.26, z0), 44, 2.06, high)
    wall((x0, z0), (x0, z1), 45)
    wall((x1, z1), (x1, z0), 46)
    wall((-0.33, z1), (x1, z1), 47)
    wall((x0, z1), (-1.27, z1), 48)
    wall((-1.27, z1), (-0.33, z1), 49, 2.04, high)
    white, dark = shade(C["white"], 0.8), C["hut_dark"]
    # Round the window and round the door, and a board on each side of the corners.
    for x in (1.26, 2.94):
        m.box((x, 1.50, z0 - 0.012), (0.09, 1.24, 0.03), white)
    for y in (0.93, 2.07):
        m.box((2.10, y, z0 - 0.014), (1.77, 0.09, 0.034), white, bottom=True)
    for x in (-1.285, -0.315):
        m.box((x, 0.99, z1 + 0.010), (0.085, 2.10, 0.032), white)
    m.box((-0.80, 2.075, z1 + 0.012), (1.09, 0.095, 0.036), white, bottom=True)
    for x, way in ((x0, 1), (x1, -1)):
        for z, out in ((z0, -1), (z1, 1)):
            m.box((x + way * 0.045, (low + high) / 2, z + out * 0.006), (0.105, high - low + 0.03, 0.026), shade(paint, 0.86), bottom=True)
            m.box((x - way * 0.006, (low + high) / 2, z - out * 0.045), (0.026, high - low + 0.03, 0.105), shade(paint, 0.82), bottom=True)
    # The roof, a board along its edge, and tin over that.
    wide, deep, x, z = x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2
    m.box((x, high + 0.05, z), (wide + 0.32, 0.10, deep + 0.36), dark, hold=0.9, bottom=True)
    for side in (-1, 1):
        m.box((x, high + 0.035, z + side * (deep / 2 + 0.19)), (wide + 0.38, 0.135, 0.022), shade(white, 0.86), bottom=True)
        m.box((x + side * (wide / 2 + 0.17), high + 0.035, z), (0.022, 0.135, deep + 0.36), shade(white, 0.86), bottom=True)
        m.box((x, high + 0.106, z + side * (deep / 2 + 0.165)), (wide + 0.40, 0.012, 0.09), C["zinc"], hold=0.9, bottom=True)
    # What it stands on: two beams along, and blocks of concrete under them, put there with a level and a lot of patience.
    rng = random.Random(9)
    m.face([(x0, low, z0), (x1, low, z0), (x1, low, z1), (x0, low, z1)], shade(C["wood_old"], 0.35))
    for z in (z0 + 0.25, z1 - 0.25):
        m.box((x, low - 0.055, z), (wide - 0.10, 0.11, 0.09), shade(C["wood_old"], 0.75), bottom=True)
        for x_ in (-1.4, 0.4, 2.3, 4.7):
            for k, y in enumerate((GROUND + 0.075, GROUND + 0.235)):
                m.box((x_ + rng.uniform(-0.02, 0.02), y - 0.055 + 0.03 * k, z + rng.uniform(-0.015, 0.015)), (0.39, 0.185, 0.19), shade(C["stone"], rng.uniform(0.85, 1.05)), yaw=rng.uniform(-4, 4), foot=0.75, bottom=True)
    hut_steps(m, z1)


def hut_steps(m, wall):
    """Two steps he has nailed together himself, up to the door: a landing and one tread, on legs that go down into the sand."""
    rng = random.Random(77)
    grey, new = C["board_grey"], C["board"] if "board" in C else mix(C["board_grey"], C["log_end"], 0.6)
    p = lambda u, v, w: (u, v, w)  # noqa: E731
    left, right = -1.445, -0.155

    def tread(z, top, wide, colour, slid=0.0):
        timber.board(m, p, (left - 0.02 + slid, right + 0.02 + slid * 0.5), (top - 0.032, top), (z, z + wide), colour, shade(colour, 0.8), rng)
        for x in (left + 0.05, (left + right) / 2, right - 0.05):
            for dz in (0.03, wide - 0.03):
                m.box((x + rng.uniform(-0.006, 0.006), top + 0.0005, z + dz), (0.009, 0.002, 0.009), C["rust"])
    z = wall + 0.008
    for i in range(7):
        # One of them broke, and the new one has not had time to go grey.
        tread(z, -0.160 + rng.uniform(-0.002, 0.002), 0.138, new if i == 4 else shade(grey, rng.uniform(0.86, 1.08)), rng.uniform(-0.014, 0.014))
        z += 0.147
    edge = z
    for i in range(4):
        tread(z + 0.004, -0.355 + rng.uniform(-0.002, 0.002), 0.128, shade(grey, rng.uniform(0.84, 1.02)), rng.uniform(-0.014, 0.014))
        z += 0.137
    for x in (left + 0.025, (left + right) / 2, right - 0.025):
        timber.board(m, lambda u, v, w, x=x: (x + w, v, u), (wall + 0.012, edge - 0.012), (-0.332, -0.194), (-0.0225, 0.0225), shade(grey, 0.82), grey, rng)
        timber.board(m, lambda u, v, w, x=x: (x + w, v, u), (edge - 0.05, z - 0.014), (-0.50, -0.389), (-0.0225, 0.0225), shade(grey, 0.80), grey, rng)
    for x in (left + 0.082, right - 0.082):
        for at, top in ((wall + 0.10, -0.194), (edge - 0.09, -0.194), (z - 0.075, -0.389)):
            timber.board(m, lambda u, v, w, x=x, at=at: (x + v, u, at + w), (GROUND - 0.08, top), (-0.034, 0.034), (-0.034, 0.034), shade(grey, 0.74), grey, rng)


def neighbour(m, lit):
    """The house on the other side of the road: a kitchen, a porch and a lamp beside the door, all toward the road.

    What is lit in it is by itself, because one evening it is dark."""
    x0, x1, z0, z1, eave, ridge = -9.6, -0.8, 28.0, 35.0, 2.7, 5.6
    low, mid = height(-5, 28) - 0.25, (z0 + z1) / 2
    ochre, white = C["neighbour"], C["white"]
    boarded(m, (x1, z0), (x0, z0), low, eave, ochre, 31)
    for x in (x0, x1):
        m.face([(x, low, z0), (x, low, z1), (x, eave, z1), (x, ridge, mid), (x, eave, z0)], shade(ochre, 0.85))
    m.face([(x0, low, z1), (x1, low, z1), (x1, eave, z1), (x0, eave, z1)], shade(ochre, 0.7))
    for side in (-1, 1):
        m.face([(x0 - 0.4, ridge + 0.05, mid), (x1 + 0.4, ridge + 0.05, mid), (x1 + 0.4, eave - 0.28, mid + side * 3.95), (x0 - 0.4, eave - 0.28, mid + side * 3.95)], C["tile"], 0.7)
    m.box((-6.4, ridge + 0.3, mid + 0.4), (0.7, 1.2, 0.7), C["brick"], hold=0.5)
    for x in (x0, x1):
        m.box((x, (low + eave) / 2, z0 - 0.015), (0.16, eave - low, 0.04), white)
    for x, wide in ((-7.6, 1.5), (-2.4, 1.2)):
        y = 1.35
        window_out(m, x, y, z0 - 0.015, wide, 1.15, (0, -1), True, lit=True)
        w, h = wide / 2, 1.15 / 2
        wall = C["curtain"] if x > -5 else (0.62, 0.50, 0.33)
        lit.face([(x - w, y - h, z0 - 0.02), (x + w, y - h, z0 - 0.02), (x + w, y + h, z0 - 0.02), (x - w, y + h, z0 - 0.02)], [shade(wall, 0.42), shade(wall, 0.42), shade(wall, 0.75), shade(wall, 0.75)])
        # Curtains, and a lamp that hangs over the kitchen table.
        for a, b in ((-w, -w + 0.20 * wide), (w - 0.16 * wide, w)):
            lit.face([(x + a, y - h, z0 - 0.024), (x + b, y - h, z0 - 0.024), (x + b, y + h, z0 - 0.024), (x + a, y + h, z0 - 0.024)], shade(C["curtain"], 0.55))
        if x < -5:
            lit.box((x + 0.1, y + 0.16, z0 - 0.026), (0.34, 0.13, 0.004), (1.0, 0.80, 0.46))
    # The porch: a roof on two posts, a door in green, and the lamp.
    m.box((-4.9, 0.55, z0 - 0.02), (0.95, 2.05, 0.06), C["oil"])
    m.box((-4.9, 2.10, z0 - 0.75), (2.0, 0.10, 1.6), C["tile"], hold=0.7, bottom=True)
    for x in (-5.75, -4.05):
        m.box((x, 0.75, z0 - 1.42), (0.10, 2.7, 0.10), white)
    m.box((-4.9, low + 0.42, z0 - 0.75), (2.0, 0.20, 1.5), C["stone"])
    lit.box((-4.22, 1.55, z0 - 0.10), (0.15, 0.20, 0.13), (1.0, 0.82, 0.52), bottom=True)
    # Mail boxes at the road: theirs, and Rolf's.
    m.box((-1.6, height(-1.6, 20.4) + 0.55, 20.4), (0.06, 1.1, 0.06), C["pole"])
    for x, colour in ((-1.82, "roof_tin"), (-1.38, "green_box")):
        m.box((x, height(-1.6, 20.4) + 1.18, 20.4), (0.34, 0.30, 0.22), C[colour])


LEADS = []  # the way of the black cable, written into the model: tests/cable_clear.gd follows it


def lead(name, first, last):
    LEADS.append({"name": name, "radius": 0.0042, "part": "", "ends": [first, last], "path": []})


def bent(points, step=0.03):
    """A cable is stiff: it goes round a corner and has none. The same curve as game/cables/cable_run.gd draws."""
    out = []
    for i in range(len(points) - 1):
        p = [Vector(points[max(0, min(len(points) - 1, i + k))]) for k in (-1, 0, 1, 2)]
        far = (p[2] - p[1]).length
        pieces = max(1, math.ceil(far / step)) if far < 0.4 else 6
        for j in range(pieces):
            t = j / pieces
            out.append(tuple(0.5 * (2 * p[1] + (p[2] - p[0]) * t + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * t * t + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * t ** 3)))
    return out + [tuple(points[-1])]


def cable(m, wire):
    """The black cable to the saw house. It goes where there was something to hang it on."""
    def run(points, sides=4):
        wire.path(points, 0.0042, C["black"], sides)
        LEADS[-1]["path"] += [[round(x, 4), round(-z, 4), round(y, 4)] for x, y, z in points]

    def span(a, b, sag, n=9):
        run([(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n - sag * 4 * i / n * (1 - i / n), a[2] + (b[2] - a[2]) * i / n) for i in range(n + 1)])
    poles = [(9.2, 3.35, -8.2), (7.4, 3.5, -29.0), (6.6, 3.6, -44.6)]
    for x, y, z in poles:
        m.stick((x, height(x, z) - 0.1, z), (x + 0.05, y + 0.25, z), 0.085, 0.065, C["pole"], 8)
    # Past the side of each pole, on a hook in it. Not through the wood.
    hooks = [(x - 0.105, y, z) for x, y, z in poles]
    for (x, y, z), hook in zip(poles, hooks):
        # The cable lies on top of it: half a hook and half a cable under its middle.
        m.stick((x, y + 0.010, z), (hook[0] - 0.012, y - 0.0125, z), 0.007, 0.007, C["pole"], 5)
    lead("YardCableNear", "the wall of the office", "the post box")
    run([(5.020, 1.945, -2.56), (5.040, 1.945, -2.56), (5.054, 1.941, -2.562), (5.066, 1.930, -2.575), (5.072, 1.922, -2.600), (5.074, 1.925, -2.640), (5.070, 1.960, -2.730), (5.065, 2.10, -2.95)])
    span((5.065, 2.10, -2.95), hooks[0], 0.35)
    # Slack enough to pass under the barge board of the shed's roof. It ends where the next piece begins, or there is a gap at the corner.
    span(hooks[0], (13.985, 2.19, -14.3), 0.47)
    # Down to the post box on the gable, and up again on its other side.
    run(bent([(13.985, 2.19, -14.3), (13.985, 2.18, -16.9), (13.985, 2.17, -17.20), (13.985, 2.135, -17.325), (13.985, 2.03, -17.385), (13.985, 1.85, -17.405), (13.985, 1.62, -17.412), (13.985, 1.50, -17.430),
              (13.985, 1.38, -17.483), (13.985, 1.30, -17.527), (13.985, 1.20, -17.572), (13.985, 1.147, -17.603), (13.985, 1.117, -17.650), (13.985, 1.1035, -17.710)]), 7)
    lead("YardCableFar", "the post box", "the wall of the saw house")
    run(bent([(13.985, 1.112, -18.36), (13.985, 1.135, -18.415), (13.985, 1.20, -18.455), (13.985, 1.40, -18.525), (13.985, 1.60, -18.570), (13.985, 1.85, -18.590), (13.985, 2.04, -18.605), (13.985, 2.145, -18.665), (13.985, 2.178, -18.79),
              (13.985, 2.182, -19.1), (13.985, 2.19, -21.7)]), 7)
    span((13.985, 2.19, -21.7), hooks[1], 0.45)
    span(hooks[1], hooks[2], 0.70)
    span(hooks[2], (8.55, 3.30, -46.72), 0.10, 4)
    run([(8.55 + 26.2 * i / 18, 3.30 - 0.035 * (i % 2), -46.735) for i in range(11)] + [(24.10, 3.390, -46.735), (24.90, 3.392, -46.735)]  # over the lamp by the door
        + [(8.55 + 26.2 * i / 18, 3.30 - 0.035 * (i % 2), -46.735) for i in range(12, 19)] + [(36.9, 3.24, -46.735), (37.61, 3.22, -46.735), (37.655, 3.17, -46.760), (37.655, 3.08, -46.84), (37.664, 2.42, -47.385), (37.663, 2.375, -47.413), (37.656, 2.355, -47.420), (37.642, 2.350, -47.420), (37.622, 2.35, -47.42)])


def outside(wire, lit, wood_near, wood_far):
    m = Mesh("Yard", 3)
    ground(m)
    trodden(m)
    hut(m)
    neighbour(m, lit)
    shed(m)
    saw_house(m)
    cable(m, wire)
    # Timber. The new ones nearest the saw, the ones nobody came for nearest the office.
    stack(wood_near, -3.6, -15.6, 4, 5.1, 1.25, 24, 0.050, 1, "board_grey", "tin")
    stack(wood_near, 3.1, -17.0, -3, 4.6, 1.20, 19, 0.050, 2, "board", "tarp")
    stack(wood_near, -9.8, -17.2, 9, 4.8, 1.20, 28, 0.032, 3, "board")
    stack(wood_far, -2.2, -22.8, 1, 5.4, 1.25, 26, 0.050, 4, "board_new")
    stack(wood_far, 2.6, -26.2, -5, 4.2, 1.20, 11, 0.075, 5, "board_new")
    stack(wood_far, -9.0, -25.5, 3, 5.0, 1.20, 25, 0.050, 6, "board", "tin")
    stack(wood_far, 30.0, -38.0, 86, 5.0, 1.20, 20, 0.050, 7, "board_new")
    stack(wood_far, 32.4, -30.0, 82, 4.7, 1.20, 27, 0.032, 8, "board", "tarp")
    logs(wood_far, -4.5, -35.0, 8, 4.6, 17, 15, "pine_bark")
    logs(wood_far, 1.9, -38.5, 3, 4.3, 11, 16, "pine_bark")
    # Firewood, by the road on the other side of the hut.
    firewood(wood_near, -6.6, 7.4, 20, 2.6, 0.80, 1.15, 9)
    firewood(wood_near, 8.4, 7.4, -8, 2.4, 0.80, 1.30, 10)
    rng = random.Random(31)
    for _ in range(240):
        x, z = rng.uniform(-16, 32), rng.uniform(-42, 9)
        d, _along = to_line(TRACK, x, z)
        if d < 1.7 or (-2.2 < x < 5.4 and -4 < z < 1.6) or (11 < x < 26 and -22.5 < z < -13.5):
            continue
        tuft(m, x, height(x, z), z, rng.uniform(0.08, 0.32), rng, blades=5)
    return m


def pine_far(m, x, z, h, rng):
    """A tall pine at the edge of the wood, turned toward the yard: a bare trunk, and a crown in heavy tufts."""
    dx, dz = x - 14.0, z + 24.0
    n = math.hypot(dx, dz)
    sx, sz = -dz / n, dx / n
    lean = rng.uniform(-0.03, 0.03)

    def at(u, v, near=0.0):
        return (x + sx * (u + lean * v) - dx / n * near, GROUND - 0.1 + v, z + sz * (u + lean * v) - dz / n * near)
    r = 0.10 + 0.006 * h
    m.face([at(-r, 0), at(r, 0), at(r * 0.8, h * 0.55), at(-r * 0.8, h * 0.55)], shade(C["pine_bark"], 0.8))
    m.face([at(-r * 0.8, h * 0.55), at(r * 0.8, h * 0.55), at(r * 0.3, h * 0.93), at(-r * 0.3, h * 0.93)], shade(C["log_heart"], 0.8))
    for k in range(8):
        t = k / 7
        v = h * (0.55 + 0.39 * t) + rng.uniform(-0.3, 0.3)
        reach = h * 0.130 * (1.0 - 0.62 * t) * rng.uniform(0.75, 1.15)
        u = (1 if k % 2 else -1) * reach * rng.uniform(0.25, 0.70)
        tall = reach * rng.uniform(0.42, 0.60)
        # The bough that carries it, and three tufts to each: dark below, and lighter where the needles see the sky.
        m.face([at(0, v - tall * 1.1, 0.02), at(0, v - tall * 0.8, 0.02), at(u, v + 0.05, 0.02), at(u, v - 0.05, 0.02)], shade(C["log_heart"], 0.55))
        for q in range(3):
            du, dv = reach * (0.55 * (q - 1) + rng.uniform(-0.12, 0.12)), tall * (0.45 if q == 1 else rng.uniform(-0.25, 0.15))
            size = 0.62 if q != 1 else 0.74
            tone = shade(mix(C["far"], C["spruce"], rng.uniform(0.2, 0.9)), rng.uniform(0.95, 1.25))
            ring, tones = [], []
            for i in range(13):
                a = 2 * math.pi * i / 13 + 0.2 * k
                j = (1.12 if i % 2 else 0.86) * rng.uniform(0.88, 1.12) * (0.66 if math.sin(a) < -0.25 else 1.0)
                ring.append(at(u + du + reach * size * math.cos(a) * j, v + dv + tall * size * 1.25 * math.sin(a) * j, 0.05 * k + 0.04 * q))
                tones.append(shade(tone, 0.95 + 0.62 * math.sin(a)))
            m.face(ring, tones)


def spruce_far(m, x, z, h, rng):
    """A spruce at the edge of the wood, turned toward the yard. Boughs one above the other, each darker in under the next,
    so that it is a tree and not something cut out of cardboard."""
    dx, dz = x - 14.0, z + 24.0
    n = math.hypot(dx, dz)
    sx, sz = -dz / n, dx / n
    lean, wide = rng.uniform(-0.015, 0.015), h * rng.uniform(0.135, 0.185)

    def at(u, v, near=0.0):
        return (x + sx * (u + lean * v) - dx / n * near, GROUND - 0.4 + v, z + sz * (u + lean * v) - dz / n * near)
    tone = shade(mix(C["far"], C["spruce"], rng.uniform(0.1, 0.9)), rng.uniform(0.85, 1.20))
    m.face([at(-0.14, 0), at(0.14, 0), at(0.10, h * 0.3), at(-0.10, h * 0.3)], C["bark"])
    v, k = h * rng.uniform(0.05, 0.13), 0
    while v < h * 0.955:
        reach = wide * (1 - v / h) ** 0.86
        tall = 0.50 + reach * 0.60
        for side in (-1, 1):
            r = reach * rng.uniform(0.72, 1.16)
            drop = r * rng.uniform(0.16, 0.34)
            lift = v + rng.uniform(-0.12, 0.12)
            near = 0.012 * k
            light, dark = shade(tone, rng.uniform(1.25, 1.75)), shade(tone, 0.38)
            # From the trunk out along the upper edge, round the tip, and back in jags where the twigs hang.
            pts = [(0, lift + tall), (r * 0.45, lift + tall * 0.42), (r, lift - drop), (r * 0.80, lift - drop * 0.86), (r * 0.68, lift - drop - r * 0.09), (r * 0.50, lift - drop * 0.45), (r * 0.34, lift - drop * 0.5 - r * 0.09), (0, lift - 0.04)]
            m.face([at(side * u, w, near) for u, w in pts], [shade(tone, 0.95), light, light, shade(tone, 0.9), dark, shade(tone, 0.6), dark, dark])
        v += (0.34 + reach * 0.44) * rng.uniform(0.85, 1.15)
        k += 1
    m.face([at(-0.10, h * 0.93, 0.3), at(0.10, h * 0.93, 0.3), at(0, h, 0.3)], shade(tone, 1.3))


def birch_far(m, x, z, h, rng):
    """A birch at the edge of the wood. Its foot is black and rough, and the white begins above that: white all the way
    down it looked like a pole that hung in front of the dark."""
    dx, dz = x - 14.0, z + 24.0
    n = math.hypot(dx, dz)
    sx, sz = -dz / n, dx / n
    lean = rng.uniform(-0.03, 0.03)

    def at(u, v, near=0.0):
        return (x + sx * (u + lean * v) - dx / n * near, GROUND - 0.4 + v, z + sz * (u + lean * v) - dz / n * near)
    white, rough = shade(C["birch"], rng.uniform(0.50, 0.66)), shade(C["bark"], 0.9)
    stops = [(0.0, 0.26, rough), (0.9, 0.17, rough), (h * 0.16, 0.135, mix(white, rough, 0.45)), (h * 0.30, 0.12, white), (h * 0.62, 0.075, white), (h * 0.92, 0.02, mix(white, C["twig"], 0.6))]
    for (v0, r0, c0), (v1, r1, c1) in zip(stops[:-1], stops[1:]):
        m.face([at(-r0, v0), at(r0, v0), at(r1, v1), at(-r1, v1)], [shade(c0, 0.8), c0, c1, shade(c1, 0.8)])
    for _ in range(9):
        v, w = h * rng.uniform(0.10, 0.60), rng.uniform(0.04, 0.10)
        u = rng.uniform(-0.05, 0.05)
        m.face([at(u - w, v, 0.02), at(u + w, v + 0.02, 0.02), at(u + w * 0.6, v + 0.09, 0.02), at(u - w * 0.8, v + 0.07, 0.02)], rough)
    for _ in range(26):
        v = h * rng.uniform(0.30, 0.88)
        s = rng.choice((-1, 1))
        u, up = s * h * rng.uniform(0.05, 0.14) * (1.15 - v / h), h * rng.uniform(0.04, 0.10)
        m.face([at(-0.02, v, 0.01), at(0.02, v, 0.01), at(u, v + up, 0.01)], C["twig"])


def young(m, x, z, h, rng, tone):
    """A young spruce where the wood is dense: only its outline, lighter toward the top where the light comes down."""
    dx, dz = x - 14.0, z + 24.0
    n = math.hypot(dx, dz)
    sx, sz = -dz / n, dx / n

    def at(u, v):
        return (x + sx * u, GROUND - 0.6 + v, z + sz * u)
    wide, levels = h * rng.uniform(0.20, 0.28), 6 if h < 8.0 else 10
    lit = lambda v: shade(tone, 0.55 + 0.75 * v / h)  # noqa: E731
    for s in (-1, 1):
        points = [(wide * 0.8, 0.0)]
        for k in range(levels):
            v = h * (0.05 + 0.88 * (k + rng.uniform(0.0, 0.25)) / levels)
            reach = wide * (1 - v / h) ** 0.85 * rng.uniform(0.80, 1.15)
            points += [(reach, v), (reach * rng.uniform(0.36, 0.56), v + h * 0.45 / levels)]
        points.append((0.0, h))
        for (u0, v0), (u1, v1) in zip(points[:-1], points[1:]):
            if v1 > v0:
                q = [at(0, v0), at(s * u0, v0), at(s * u1, v1), at(0, v1)]
                c = [lit(v0), lit(v0), lit(v1), lit(v1)]
                m.face(q if s > 0 else q[::-1], c if s > 0 else c[::-1])


with open(os.path.join(HERE, "..", "sawmill_yard.json"), encoding="utf-8") as _plan:
    FENCES = [line for key, line in json.load(_plan).items() if key.startswith("fence")]


def off_the_fence(x, z, wide):
    """Moved straight out until its branches hang clear of the fence. A spruce went through the rails."""
    for line in FENCES:
        for (ax, az), (bx, bz) in zip(line[:-1], line[1:]):
            t = max(0.0, min(1.0, ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2)))
            px, pz = ax + (bx - ax) * t, az + (bz - az) * t
            d, need = math.hypot(x - px, z - pz), wide * 1.12 + 0.35
            if 0.01 < d < need:
                x, z = px + (x - px) / d * need, pz + (z - pz) / d * need
    return x, z


def behind_the_car(angle):
    """The road goes by there with a house on its other side, and the flat trees stand behind that."""
    return 24.0 * max(0.0, min(1.0, (math.sin(math.radians(angle)) - 0.45) * 4.0))


def wood():
    m = Mesh("Wood", 9)
    rng = random.Random(44)
    for i, (x, z, h, w) in enumerate(((-15.0, -33.0, 15.0, 2.6), (-18.5, -24.0, 17.0, 3.0), (-13.5, -44.0, 16.0, 2.8), (3.5, -58.0, 17.5, 3.0), (-16.5, 9.5, 14.0, 2.6), (-7.5, 16.0, 15.0, 2.8), (6.5, 14.5, 13.0, 2.5), (41.0, -36.0, 15.0, 2.7), (-11.5, 14.5, 15.0, 2.7), (-6.5, 20.5, 17.0, 3.0), (3.6, 19.0, 16.0, 2.9), (10.5, 17.0, 14.0, 2.6), (15.5, 11.5, 13.0, 2.5))):
        x, z = off_the_fence(x, z, w)
        spruce(m, x, height(x, z), z, h, w, 60 + i, thin=0.85, lean=rng.uniform(-0.02, 0.02), snow=0.3, near=True)
    for i, (x, z, h) in enumerate(((-12.0, -37.5, 2.6), (1.5, 12.0, 2.4), (33.0, -22.0, 2.3))):
        bare_tree(m, (x, height(x, z) - 0.1, z), (0.05, 1, 0.03), h, 0.10, 4, 80 + i, bend=0.25, leaves=12, leaf_size=0.10)
    # 0 degrees is -x, 90 is +z. The window looks toward 270.
    spots, angle = [], 0.0
    while angle < 360:
        for ring in range(3):
            far = 40 + 5 * ring + rng.uniform(-2.5, 2.5) + behind_the_car(angle)
            spots.append((angle + rng.uniform(-1.2, 1.2), far, rng.uniform(12, 19), rng.choice(("spruce", "spruce", "spruce", "pine", "pine", "birch"))))
        angle += rng.uniform(1.7, 3.0)
    # Not in the hall behind the saw house's wall, nor with branches through its roof.
    for i, (angle, far, h, kind) in enumerate(spots):
        while hall.WEST - 3.5 < 14.0 - math.cos(math.radians(angle)) * far < hall.EAST + 3.5 and hall.BACK - 3.5 < -24.0 + math.sin(math.radians(angle)) * far < hall.FRONT:
            far += 0.5
        spots[i] = (angle, far, h, kind)
    pines = [spot for spot in spots if spot[3] == "pine"]
    spots = [spot for spot in spots if spot[3] != "pine"]
    for angle, far, h, _kind in pines:
        pine_far(m, 14.0 - math.cos(math.radians(angle)) * far, -24.0 + math.sin(math.radians(angle)) * far, h, rng)
    spruces = [spot for spot in spots if spot[3] == "spruce"]
    spots = [spot for spot in spots if spot[3] != "spruce"]
    for angle, far, h, _kind in spruces:
        spruce_far(m, 14.0 - math.cos(math.radians(angle)) * far, -24.0 + math.sin(math.radians(angle)) * far, h, rng)
    # A birch wants light: it stands out in front of the others. Further in, only white bits of it were seen between
    # their branches, or an upper half without a foot.
    leaf = random.Random(7)
    for angle, far, h, _kind in spots:
        near = min(far, 38.0 + leaf.uniform(-0.6, 0.9) + behind_the_car(angle))
        x, z = 14.0 - math.cos(math.radians(angle)) * near, -24.0 + math.sin(math.radians(angle)) * near
        if hall.WEST - 3.5 < x < hall.EAST + 3.5 and hall.BACK - 3.5 < z < hall.FRONT:
            continue
        # Behind the spruces beside the saw house only bits of it would be seen, like scraps of paper in the branches.
        if x > 37.0 and z < -34.0:
            continue
        x, z = off_the_fence(x, z, 0.8)
        birch_far(m, x, z, h, leaf)
    # Between the trunks it is dark: young spruce as far in as anybody can see.
    last = None
    for i in range(181):
        a = math.radians(i * 2)
        far, h = 51.5 + rng.uniform(-1, 1) + behind_the_car(i * 2), rng.uniform(5.0, 7.0)
        here = (14.0 - math.cos(a) * far, -24.0 + math.sin(a) * far, h)
        if i in (0, 180):
            here = (14.0 - 51.5, -24.0, 6.0)
        if last:
            m.face([(last[0], GROUND - 1, last[1]), (here[0], GROUND - 1, here[1]), (here[0], here[2], here[1]), (last[0], last[2], last[1])], shade(C["far"], 0.30))  # as dark as it is in there, or the gaps look like holes
        last = here
    # Its upper edge is made of tops. A straight one was a black hill against the sky.
    few = random.Random(45)
    for i in range(300):
        angle = i * 1.2 + few.uniform(-0.4, 0.4)
        a, far = math.radians(angle), 50.2 + few.uniform(-0.8, 0.8) + behind_the_car(angle)
        young(m, 14.0 - math.cos(a) * far, -24.0 + math.sin(a) * far, few.uniform(8.5, 13.5), few, shade(mix(C["far"], C["spruce"], few.uniform(0.0, 0.5)), few.uniform(0.62, 0.85)))
    # And undergrowth right behind the first row. Without it one looks through to the haze thirty metres further in, and
    # the gaps between the branches are as pale as holes.
    last = None
    for i in range(241):
        a = math.radians(i * 1.5)
        far, h = 43.4 + (0.5 if i % 2 else -0.5) + behind_the_car(i * 1.5), rng.uniform(3.0, 4.2) if i % 2 else rng.uniform(1.8, 2.8)
        if i in (0, 240):
            far, h = 42.9, 2.8
        here = (14.0 - math.cos(a) * far, -24.0 + math.sin(a) * far, h)
        if last:
            m.face([(last[0], GROUND - 1, last[1]), (here[0], GROUND - 1, here[1]), (here[0], here[2], here[1]), (last[0], last[2], last[1])], shade(C["far"], 0.45))
        last = here
    for i in range(330):
        angle = i * 360 / 330 + few.uniform(-0.35, 0.35)
        a, far = math.radians(angle), 42.6 + few.uniform(-0.6, 0.6) + behind_the_car(angle)
        x, z = 14.0 - math.cos(a) * far, -24.0 + math.sin(a) * far
        if hall.WEST - 2.0 < x < hall.EAST + 2.0 and hall.BACK - 2.0 < z < hall.FRONT:
            continue
        young(m, x, z, few.uniform(3.2, 7.2), few, shade(mix(C["far"], C["spruce"], few.uniform(0.1, 0.7)), few.uniform(0.75, 1.05)))
    return m


line = Mesh("Wire", 5)  # by itself: something as thin as this throws no shadow, only dots of one
lit_panes = Mesh("NeighbourPanes", 6)
timber_near, timber_far = Mesh("TimberNear", 7), Mesh("TimberFar", 8)  # by themselves, so that the one behind you is not drawn
save([(outside(line, lit_panes, timber_near, timber_far), "Outside"), (timber_near, "Outside"), (timber_far, "Outside"), (lit_panes, "OutsideLit"), (line, "Outside"), (wood(), "Outside")], "SawmillYard", OUT, LEADS)
save([(shed_leaf(), "Outside")], "SawmillShedLeaf", os.path.join(kit.out_dir(sys.argv), "sawmill_shed_leaf.glb"))
print("SAWMILL_YARD_OK")
