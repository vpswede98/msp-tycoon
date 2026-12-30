"""What is seen through the window, and past the garage door when it is up.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_outside.py

outside_yard.glb    West of the garage: the garden, the lit footpath, the neighbour's fence,
                    spruces and red house, and the wood behind them.
                    Objects: YardGround, YardThings, NeighbourWindow (what is behind their panes),
                    StreetLightHead (the glass of the lamps), SnowOnSill.
outside_street.glb  South of the garage: the drive, the hedge, the car under its cover, the
                    street and the house across it. Objects: Street, StreetNear, StreetLampGlass, DriveSurface.

Both are written in room coordinates and placed at the origin. See outside_kit.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from outside_kit import (C, Mesh, add, bare_tree, far_house, hedge, leaf, lerp, mix, noise, save, shade, spread, spruce,  # noqa: E402
                         step, to_line, tree_line, tuft, window_out)

OUT = kit.out_dir(sys.argv)

# ---------------------------------------------------------------- west: the ground

FOOTPATH_X = -12.4   # the lit path between the gardens, from the street and north
TRODDEN = [(-1.6, 1.2), (-4.4, 0.3), (-6.6, -1.7), (-8.4, -4.1), (-11.4, -5.0)]
NEIGHBOUR_WALK = [(-13.4, -7.6), (-17.0, -8.1), (-21.0, -9.3), (-23.4, -9.25)]

# x, z, height, reach, seed, thin, lean, snow
SPRUCES = [
    (-16.3, -11.7, 3.3, 1.15, 3, 0.95, 0.004, 0.62),
    (-15.7, -13.6, 2.3, 0.90, 8, 0.90, -0.02, 0.50),
    (-17.9, -3.3, 6.9, 1.75, 12, 0.93, 0.010, 0.58),
    (-16.2, -1.7, 2.9, 1.00, 21, 0.88, 0.030, 0.48),
    (-16.5, 2.3, 3.6, 1.15, 34, 0.94, -0.012, 0.60),
    (-19.6, 7.4, 8.2, 2.00, 41, 0.92, 0.008, 0.55),
    (-22.0, 9.6, 6.1, 1.60, 47, 0.90, -0.010, 0.62),
    (-31.5, -1.6, 9.4, 2.10, 55, 0.94, 0.006, 0.60),
    (-20.5, -19.5, 7.4, 1.80, 58, 0.92, 0.000, 0.60),
]


def from_footpath(x, z):
    return abs(x - FOOTPATH_X - 0.5 * math.sin(z * 0.11))


def yard_height(x, z):
    """Height of the garden, and of what lies on it."""
    y = 0.27 + 0.10 * noise(x * 0.23, z * 0.23, 1) + 0.05 * noise(x * 0.9, z * 0.9, 2) + 0.018 * noise(x * 3.1, z * 3.1, 3)
    # Down to the drive beside the garage, and to the street.
    y = lerp(y, -0.03, step(3.0, 5.0, z) * (1 - step(0.3, 1.5, -2.1 - x)))
    if z < 16.2:
        # The plough has been here: a flat bottom, and a bank on each side of it.
        away = from_footpath(x, z)
        y = lerp(0.20, y, step(0.85, 1.35, away))
        bank = math.exp(-((away - 1.62) / 0.34) ** 2)
        y += bank * (0.16 + 0.26 * noise(z * 0.75, 5.0 if x > FOOTPATH_X else 9.0, 4) + 0.08 * noise(z * 3.0, x * 2.0, 5))
    for line, deep in ((TRODDEN, 0.125), (NEIGHBOUR_WALK, 0.11)):
        d, along = to_line(line, x, z)
        if d < 0.7:
            # Feet do not land in a row.
            foot = 0.6 + 0.8 * noise(along * 2.6, d * 3.0 + along * 0.2, 6)
            y -= deep * foot * (1 - step(0.10, 0.36, d))
            y += 0.035 * math.exp(-((d - 0.48) / 0.12) ** 2)
    return lerp(y, -0.06, step(14.6, 16.2, z))


def yard_colour(x, z):
    """(colour, grass, hold) of the garden."""
    tone = 0.80 + 0.34 * noise(x * 0.7, z * 0.7, 11) + 0.16 * noise(x * 4.0, z * 4.0, 12)
    colour, grass, hold = shade(C["grass"], tone), 1.0, 0.40 + 0.30 * noise(x * 0.28, z * 0.28, 13)
    if noise(x * 0.5, z * 0.5, 14) > 0.62:
        colour, grass = mix(colour, C["straw"], 0.4), 0.6
    if z < 16.2:
        away = from_footpath(x, z)
        on = 1 - step(0.80, 1.15, away)
        gravel = shade(C["grit"], 0.8 + 0.4 * noise(x * 2, z * 1.1, 15))
        # Two strips where the plough and the bicycles have worn it bare.
        worn = math.exp(-((away - 0.38) / 0.16) ** 2)
        colour, grass, hold = mix(colour, gravel, on), grass * (1 - on), lerp(hold, 0.30 - 0.29 * worn, on)
        hold = max(hold, 0.92 * math.exp(-((away - 1.62) / 0.30) ** 2) * (0.75 + 0.4 * noise(z * 0.8, 2.2, 16)))
    for line in (TRODDEN, NEIGHBOUR_WALK):
        d, along = to_line(line, x, z)
        on = 1 - step(0.12, 0.40, d)
        colour, grass, hold = mix(colour, C["soil"], on * 0.7), grass * (1 - on * 0.75), lerp(hold, 0.24 + 0.1 * noise(along * 2, 1, 17), on)
    if z > 16.0:
        on = step(16.0, 16.4, z) * (1 - step(22.2, 22.6, z))
        colour, grass, hold = mix(colour, shade(C["asphalt"], tone), on), grass * (1 - on), lerp(hold, 0.22, on)
    # Bare and brown under the spruces, and shade along the walls.
    for tx, tz, _height, reach, *_rest in SPRUCES:
        on = 1 - step(reach * 0.45, reach * 1.15, math.hypot(x - tx, z - tz))
        colour, grass, hold = shade(mix(colour, C["needles"], on), 1 - 0.55 * on), grass * (1 - on), hold * (1 - 0.65 * on)
    dark = 1 - 0.45 * math.exp(-max(0.0, -2.0 - x) / 0.35)
    if -13.8 < z < -4.2 and x > -24.2:
        dark *= 1 - 0.40 * math.exp(-(x + 24.2) / 0.5)
    # Hollows see less of the sky than what is round them.
    around = sum(yard_height(x + dx, z + dz) for dx, dz in ((0.28, 0), (-0.28, 0), (0, 0.28), (0, -0.28))) / 4
    open_sky = max(0.45, min(1.0, 0.94 + 4.5 * (yard_height(x, z) - around)))
    for tx, tz, _height, reach, *_rest in SPRUCES:
        open_sky *= 1 - 0.45 * (1 - step(reach * 0.3, reach * 1.3, math.hypot(x - tx, z - tz)))
    if -22 < z < 12:
        open_sky *= 1 - 0.22 * (1 - step(0.1, 0.8, abs(x + 14.55)))
    return shade(colour, dark) + (open_sky * (0.6 + 0.4 * dark),), grass, hold


# ---------------------------------------------------------------- west: what stands there


def neighbour(m):
    """A red wooden house from the fifties, where the light is on in the kitchen."""
    x0, x1, z0, z1, foot, eave, ridge = -30.0, -24.0, -13.5, -4.5, 0.72, 3.25, 5.75
    rng = m.rng
    m.box((-27.0, 0.40, -9.0), (5.9, 0.70, 8.9), shade(C["stone"], 0.75), foot=0.6)

    def wall(a, b, top):
        """Boards from a to b (x, z), and a batten over every gap. top(t) is how high it goes."""
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        dx, dz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        nx, nz = dz, -dx  # out of the house

        def p(s, d, y):
            return (a[0] + dx * s + nx * d, y, a[1] + dz * s + nz * d)
        s = 0.0
        while s < length - 0.01:
            e = min(length, s + 0.20 + rng.uniform(-0.012, 0.012))
            tone = shade(C["red"], rng.uniform(0.82, 1.12))
            low = shade(tone, 0.72)
            t0, t1 = top(s / length), top(e / length)
            m.face([p(e, 0, foot), p(s, 0, foot), p(s, 0, t0), p(e, 0, t1)], [low, low, tone, tone])
            bat = shade(tone, rng.uniform(1.0, 1.15))
            l, r, d = e - 0.022, e + 0.022, 0.022
            m.face([p(r, d, foot - 0.03), p(l, d, foot - 0.03), p(l, d, t1), p(r, d, t1)], [shade(bat, 0.75)] * 2 + [bat] * 2)
            for q in (l, r):
                m.face([p(q, d, foot), p(q, 0, foot), p(q, 0, t1), p(q, d, t1)], shade(bat, 0.55))
            s = e

    def gable(t):
        return eave + (ridge - eave) * (1 - abs(2 * t - 1))
    wall((x1, z0), (x1, z1), lambda t: eave)
    wall((x1, z1), (x0, z1), gable)
    wall((x0, z0), (x1, z0), gable)
    white = C["white"]
    for x, z in ((x1, z1), (x1, z0), (x0, z1)):
        m.box((x, (foot + eave) / 2, z), (0.17, eave - foot, 0.17), white, foot=0.75)
    # The roof: tiles under the snow. It hangs out half a metre, and the boards under it are white.
    over, end = 0.55, 0.45
    low = eave - over * (ridge - eave) / 3.0
    def lie(side, f, along):
        """A place on the roof. It has sagged a little between the rafters."""
        i, j = along * 12, f * 7
        wave = 0.045 if 0.1 < f < 0.9 else 0.02
        return (-27.0 + side * (3.0 + over) * (1 - f), lerp(low, ridge, f) + 0.10 + 0.05 * (1 - f) + wave * noise(i * 0.8, j * 0.7, 23),
                lerp(z1 + end, z0 - end, along))
    # On our side every course of tiles shows, or from close to the window it is only a dark sky.
    courses, wide = 13, 40
    for j in range(courses):
        f0, f1 = j / courses, (j + 1) / courses
        for i in range(wide):
            a, b = i / wide, (i + 1) / wide
            tone = shade(C["tile_red"], rng.uniform(0.80, 1.12) * (0.80 + 0.35 * noise(i * 0.3, j * 0.5, 24)))
            if rng.random() < 0.03:
                tone = mix(tone, C["tile"], 0.6)  # one that was changed
            hold = 0.62 + 0.25 * noise(a * 7.2, f0 * 4.2, 25)
            p, q, r, s = lie(1, f0, a), lie(1, f0, b), lie(1, f1, b), lie(1, f1, a)
            up = (0.014, 0.036, 0.0)
            m.face([add(p, up), add(q, up), r, s], [shade(tone, 1.08)] * 2 + [shade(tone, 0.72)] * 2, hold)
            m.face([p, q, add(q, up), add(p, up)], shade(tone, 0.25))
    m.stick((-26.98, ridge + 0.13, z1 + end), (-26.98, ridge + 0.13, z0 - end), 0.085, 0.085, C["tile_red"], 7, 0.5)
    # The sweep's ladder up to the chimney.
    for z in (-6.62, -6.28):
        m.stick(add(lie(1, 0.03, (z1 + end - z) / (9.0 + 2 * end)), (0.03, 0.12, 0)), add(lie(1, 0.98, (z1 + end - z) / (9.0 + 2 * end)), (0.03, 0.12, 0)), 0.02, 0.02, C["zinc"], 4)
    for k in range(11):
        at = add(lie(1, 0.07 + 0.086 * k, 0.24), (0.03, 0.14, 0))
        m.stick((at[0], at[1], -6.64), (at[0], at[1], -6.26), 0.016, 0.016, C["zinc"], 4)
    for side in (1, -1):
        rows = []
        for j in range(8):
            f = j / 7
            wave = 0.045 if 0 < j < 7 else 0.02
            rows.append([(-27.0 + side * (3.0 + over) * (1 - f), lerp(low, ridge, f) + 0.10 + 0.05 * (1 - f) + wave * noise(i * 0.8, j * 0.7, 23),
                          lerp(z1 + end, z0 - end, i / 12)) for i in range(13)])
        if side < 0:
            m.grid(rows, lambda j, i: (shade(C["tile_red"], 0.85 + 0.3 * noise(i, j, 24)), 0.0, 0.62 + 0.25 * noise(i * 0.6, j * 0.6, 25)))
        x = -27.0 + side * (3.0 + over)
        m.box((x, low + 0.05, -9.0), (0.03, 0.17, 9.0 + 2 * end), shade(white, 0.9), bottom=True)
        for z in (z1 + end, z0 - end):
            a, b = (x, low - 0.03, z), (-27.0, ridge - 0.03, z)
            m.face([a, b, add(b, (0, 0.19, 0)), add(a, (0, 0.19, 0))], white)
    # Gutter along our side with one bracket loose, and a downpipe with its two bends.
    gx = -24.0 + over + 0.07
    m.stick((gx, low + 0.05, z0 - end), (gx, low + 0.015, z1 + end), 0.06, 0.06, C["zinc"], 6, 0.3)
    m.path([(gx, low, z1 + 0.05), (gx - 0.10, low - 0.16, z1 + 0.02), (-23.86, low - 0.42, z1 - 0.10), (-23.86, 0.55, z1 - 0.10), (-23.62, 0.42, z1 - 0.10)],
           0.042, C["zinc"])
    m.box((-27.4, 5.95, -7.3), (0.62, 1.25, 0.78), C["brick"], foot=0.8)
    m.box((-27.4, 6.62, -7.3), (0.76, 0.10, 0.92), C["tin"], hold=0.75, bottom=True)
    m.stick((-26.7, 5.7, -11.2), (-26.7, 7.6, -11.15), 0.02, 0.016, C["zinc"], 4)
    for k in range(6):
        half = 0.42 - 0.045 * k
        m.stick((-26.4 - 0.13 * k, 7.45, -11.15 - half), (-26.4 - 0.13 * k, 7.45, -11.15 + half), 0.008, 0.008, C["zinc"], 3)
    m.stick((-26.3, 7.45, -11.15), (-27.3, 7.45, -11.15), 0.012, 0.012, C["zinc"], 3)
    window_out(m, -23.985, 1.90, -7.4, 1.10, 0.90, (1, 0), lit=True)
    window_out(m, -23.985, 1.90, -11.6, 1.45, 1.05, (1, 0))
    window_out(m, -23.985, 2.05, -5.55, 0.62, 0.60, (1, 0), lit=True)
    window_out(m, -27.0, 4.15, -4.485, 0.85, 0.90, (0, 1))
    window_out(m, -28.6, 1.90, -4.485, 1.10, 0.90, (0, 1))
    window_out(m, -25.5, 1.90, -4.485, 1.10, 0.90, (0, 1))
    # The kitchen door, its steps, a rail somebody made of pipe, and a roof on two posts.
    m.box((-23.97, 1.72, -9.25), (0.06, 2.0, 0.92), C["door"], foot=0.8)
    for z in (-9.77, -8.73):
        m.box((-23.96, 1.74, z), (0.08, 2.1, 0.11), white, foot=0.8)
    m.box((-23.96, 2.80, -9.25), (0.09, 0.12, 1.16), white, hold=0.4)
    m.box((-23.93, 2.15, -9.25), (0.02, 0.42, 0.42), C["glass"])
    m.box((-23.45, 3.02, -9.25), (1.05, 0.07, 1.50), C["tin"], hold=0.7, bottom=True)
    for z in (-9.90, -8.60):
        m.stick((-22.98, 0.5, z), (-22.98, 3.0, z), 0.035, 0.035, white, 5)
    for k in range(3):
        m.box((-23.57 + 0.28 * k, 0.60 - 0.16 * k, -9.25), (0.55, 0.16, 1.30 - 0.05 * k), C["stone"], hold=0.38, foot=0.7)
    m.path([(-23.9, 1.55, -8.68), (-22.9, 1.45, -8.66), (-22.86, 0.45, -8.66)], 0.018, C["zinc"], 4)
    # What stands against the wall over there: a ladder on its hooks and a pair of skis.
    for y in (0.96, 1.26):
        m.box((-23.90, y, -11.5), (0.05, 0.05, 3.1), C["wood_old"])
    for k in range(9):
        m.box((-23.90, 1.11, -12.9 + 0.35 * k), (0.03, 0.30, 0.035), C["wood_old"])
    for z, lean in ((-8.42, 0.05), (-8.31, 0.12)):
        m.box((-23.70, 1.45, z), (0.02, 1.9, 0.07), C["ochre"], lean=(-0.20, lean), foot=0.8)


def fence(m, x, z_from, z_to, gate, seed):
    """Boards on two rails. Put up straight thirty years ago."""
    rng = random.Random(seed)

    def ground(z):
        return yard_height(x, z)

    def sway(z):
        return 0.14 * (noise(z * 0.35, 4.4, seed) - 0.5)
    z = z_from
    while z < z_to:
        if gate[0] < z < gate[1]:
            z += 0.1
            continue
        y = ground(z)
        if rng.random() > 0.035:
            high = 1.02 + 0.05 * noise(z * 1.7, 1.0, seed) + rng.uniform(-0.015, 0.015)
            tone = shade(mix(C["red_old"], C["wood_old"], rng.uniform(0.15, 0.75)), rng.uniform(0.75, 1.1))
            w = rng.uniform(0.078, 0.098) / 2
            lx = sway(z) + rng.uniform(-0.01, 0.01)
            lz = rng.uniform(-0.012, 0.012) + (rng.choice((-0.16, 0.13)) if rng.random() < 0.05 else 0)
            low = shade(tone, 0.6)
            front = [(x, y + 0.05, z + w), (x, y + 0.05, z - w), (x + lx, y + high, z + lz - w), (x + lx, y + high + 0.045, z + lz), (x + lx, y + high, z + lz + w)]
            back = [add(q, (-0.022, 0, 0)) for q in front]
            for points in (front, back):
                m.face(points, [low, low, tone, tone, tone])
            for a, b, k, hold in ((2, 3, 1.0, 0.55), (3, 4, 1.0, 0.55), (4, 0, 0.7, 0.0)):
                m.face([front[a], front[b], back[b], back[a]], shade(tone, k), hold)
        z += rng.uniform(0.128, 0.150)
    posts, z = [], z_from
    while z <= z_to + 0.1:
        if not gate[0] - 0.2 < z < gate[1] + 0.2:
            posts.append(z)
        z += rng.uniform(1.75, 2.05)
    posts = sorted(posts + [gate[0] - 0.05, gate[1] + 0.05])
    for p in posts:
        y = ground(p)
        m.box((x - 0.07, y + 0.5, p), (0.085, 1.15, 0.085), C["wood_old"], lean=(sway(p), 0), hold=0.6, foot=0.7)
        tuft(m, x + rng.uniform(-0.1, 0.12), y, p + rng.uniform(-0.1, 0.1), rng.uniform(0.25, 0.5), rng)
    for a, b in zip(posts[:-1], posts[1:]):
        if abs(a - gate[0]) < 0.1 and abs(b - gate[1]) < 0.1:
            continue
        for h in (0.30, 0.80):
            pa = (x - 0.04 + sway(a) * h, ground(a) + h, a)
            pb = (x - 0.04 + sway(b) * h, ground(b) + h + rng.uniform(-0.02, 0.02), b)
            up, back = (0, 0.07, 0), (-0.04, 0.07, 0)
            m.face([pb, pa, add(pa, up), add(pb, up)], shade(C["wood_old"], 0.75))
            m.face([add(pb, up), add(pa, up), add(pa, back), add(pb, back)], C["wood_old"], 0.62)
    for _ in range(40):
        z = rng.uniform(z_from, z_to)
        if not gate[0] < z < gate[1]:
            tuft(m, x + rng.uniform(-0.05, 0.22), ground(z), z, rng.uniform(0.15, 0.42), rng)
    # The gate stands open. The snow took it.
    z, y = gate[0], ground(gate[0])
    for k in range(6):
        u = 0.08 + 0.15 * k
        m.box((x - 0.10 - u * 0.90, y + 0.56 - 0.02 * k, z + u * 0.42), (0.022, 0.92, 0.085),
              shade(mix(C["red_old"], C["wood_old"], 0.4), rng.uniform(0.8, 1.05)), yaw=-65)
    for h in (0.32, 0.86):
        m.box((x - 0.10 - 0.42, y + h - 0.03, z + 0.20), (0.03, 0.07, 1.0), C["wood_old"], yaw=-65, hold=0.5)


def wood_pile(m, x, z0, z1, seed):
    """Birch, split two winters ago, under a roof of old tin."""
    rng = random.Random(seed)
    middle = (z0 + z1) / 2
    y0 = yard_height(x, middle) - 0.02
    top = 1.18
    # What is seen between the logs is dark.
    m.box((x - 0.21, y0 + top / 2, middle), (0.38, top - 0.04, z1 - z0 - 0.06), shade(C["log_dark"], 0.35))
    y, row = y0 + 0.10, 0
    while y < y0 + top - 0.03:
        z = z0 + 0.06 + (0.05 if row % 2 else 0.0)
        while z < z1 - 0.05:
            r = rng.uniform(0.050, 0.082)
            stick_out = rng.uniform(-0.02, 0.05)
            sides = rng.choice((5, 6, 7))
            turn = rng.uniform(0, 6)
            wedge = rng.random() < 0.6  # split logs show a quarter, whole ones a disc
            ring = []
            for k in range(sides):
                a = turn + 2 * math.pi * k / sides
                rr = r * rng.uniform(0.9, 1.08) * (0.62 if wedge and k in (0, 1) else 1.0)
                ring.append((x + stick_out, y + rr * math.sin(a), z - rr * math.cos(a)))
            m.face(ring, shade(C["log"], rng.uniform(0.75, 1.3)))
            bark = shade(C["birch"] if rng.random() < 0.35 else C["log_dark"], 0.6)
            for k in range(sides):
                a, b = ring[k], ring[(k + 1) % sides]
                m.face([b, a, (x - 0.12, a[1], a[2]), (x - 0.12, b[1], b[2])], bark, 0.4)
            z += r * 2 + rng.uniform(0.0, 0.012)
        y += rng.uniform(0.115, 0.135)
        row += 1
    for z in (z0 - 0.04, z1 + 0.04):
        m.box((x - 0.18, y0 + 0.66, z), (0.34, 1.36, 0.045), C["wood_old"], foot=0.7, hold=0.4)
    m.box((x - 0.2, y0 + 0.04, middle), (0.46, 0.09, z1 - z0 + 0.1), C["wood_old"], foot=0.7, hold=0.3)
    # Two sheets of corrugated tin, one shoved over the other, and a stone on each.
    for a, b, lift, turn in ((z0 - 0.22, middle + 0.15, 0.0, 12), (middle - 0.05, z1 + 0.20, 0.025, 40)):
        waves = int((b - a) / 0.05)
        rows = [[(x + 0.16 - 0.72 * j, y0 + 1.36 + lift + 0.15 * j + (0.012 if i % 2 else -0.012), lerp(b, a, i / waves))
                 for i in range(waves + 1)] for j in (0, 1)]
        m.grid(rows, lambda j, i: (shade(C["tin"], 0.8 + 0.3 * noise(i * 0.4, j, 31)), 0.0, 0.66))
        m.box((x - 0.15, y0 + 1.48 + lift, lerp(a, b, 0.42)), (0.20, 0.13, 0.26), C["stone"], yaw=turn, lean=(0.02, 0.03), hold=0.6)


def bird_table(m, x, z):
    y = yard_height(x, z)
    m.box((x, y + 0.62, z), (0.055, 1.30, 0.055), C["wood_old"], lean=(0.03, -0.02), foot=0.7)
    m.box((x + 0.03, y + 1.27, z - 0.02), (0.36, 0.025, 0.42), C["wood"], yaw=12, hold=0.5, bottom=True)
    for dx in (-0.14, 0.14):
        for dz in (-0.17, 0.17):
            m.box((x + 0.03 + dx, y + 1.40, z - 0.02 + dz), (0.025, 0.25, 0.025), C["wood"], yaw=12)
    ridge, low = y + 1.70, y + 1.50
    for s in (-1, 1):
        m.face([(x + 0.03 + s * 0.25, low, z + 0.26), (x + 0.03 + s * 0.25, low, z - 0.29), (x + 0.03, ridge, z - 0.28), (x + 0.03, ridge, z + 0.25)],
               C["red_old"], 0.8)
    for zz in (z + 0.235, z - 0.265):
        m.face([(x + 0.25, low, zz), (x + 0.03, ridge, zz), (x - 0.19, low, zz)], C["red_old"])


def lamp_post(m, glass, x, z):
    """A municipal lamp: a wooden pole, a bent pipe and an enamelled hood. The glass is a part of its own."""
    y = yard_height(x, z)
    m.stick((x, y - 0.1, z), (x + 0.03, 5.05, z + 0.02), 0.095, 0.065, C["pole"], 8)
    m.path([(x + 0.03, 4.35, z), (x + 0.10, 4.72, z), (x + 0.22, 4.78, z)], 0.022, C["zinc"], 6)
    m.box((x + 0.10, 1.55, z), (0.02, 0.30, 0.20), C["zinc"])
    m.box((x + 0.24, 4.72, z), (0.56, 0.09, 0.24), C["zinc"], hold=0.7)
    glass.box((x + 0.24, 4.645, z), (0.46, 0.06, 0.18), (1, 1, 1), bottom=True)


def lit_windows():
    """What is behind the lit panes. The colour is what shines."""
    lit = Mesh("NeighbourWindow", 5)
    warm, deep, dim = kit.srgb("#FFCF8A"), kit.srgb("#C98A48"), kit.srgb("#7A4A24")
    x, y, z = -23.975, 1.90, -7.4

    def at(u, v, d):
        """In the kitchen's window, as we see it: u to the right, v up, d toward us."""
        return (x + d, y + v, z - u)

    def pane(u0, u1, v0, v1, d, colours):
        lit.face([at(u0, v0, d), at(u1, v0, d), at(u1, v1, d), at(u0, v1, d)], colours)

    # The wall inside, brightest round the lamp over the table.
    def light(i, j):
        u, v = lerp(-0.55, 0.55, i / 8), lerp(-0.45, 0.45, j / 6)
        d = math.hypot((u - 0.10) * 1.1, (v - 0.12) * 1.2)
        return shade(mix(warm, deep, min(1, d * 1.7)), max(0.30, 1.0 - 0.95 * d))
    for i in range(8):
        for j in range(6):
            pane(lerp(-0.55, 0.55, i / 8), lerp(-0.55, 0.55, (i + 1) / 8), lerp(-0.45, 0.45, j / 6), lerp(-0.45, 0.45, (j + 1) / 6),
                 0.0, [light(i, j), light(i + 1, j), light(i + 1, j + 1), light(i, j + 1)])
    # A cupboard on the far wall, and the lamp in its shade.
    pane(0.30, 0.55, -0.02, 0.45, 0.001, shade(dim, 0.75))
    pane(0.09, 0.105, 0.24, 0.45, 0.002, shade(dim, 0.3))
    lit.face([at(-0.06, 0.13, 0.002), at(0.26, 0.13, 0.002), at(0.15, 0.25, 0.002), at(0.05, 0.25, 0.002)], [shade(warm, 1.5)] * 2 + [shade(deep, 0.6)] * 2)
    # Curtains with folds, drawn to the sides, and a short one along the top.
    for u0, u1 in ((-0.55, -0.30), (0.36, 0.55)):
        for k, tone in enumerate((0.62, 0.36, 0.55, 0.30, 0.50)):
            c = shade(deep, tone)
            pane(lerp(u0, u1, k / 5), lerp(u0, u1, (k + 1) / 5), -0.45, 0.45, 0.003, [shade(c, 0.6), shade(c, 0.6), c, c])
    for k in range(9):
        pane(lerp(-0.55, 0.55, k / 9), lerp(-0.55, 0.55, (k + 1) / 9), 0.31 - 0.02 * (k % 2), 0.45, 0.004, shade(deep, 0.34 + 0.16 * ((k * 5) % 3)))
    # Two pots on the sill, and somebody's paper star that is still up.
    for u, w, h in ((-0.17, 0.05, 0.09), (0.24, 0.06, 0.07)):
        pane(u - w, u + w, -0.45, -0.45 + h, 0.005, shade(dim, 0.16))
        for k in range(5):
            a = 0.5 + k * 0.53
            lit.face([at(u - 0.012, h - 0.45, 0.005), at(u + 0.012, h - 0.45, 0.005), at(u + 0.13 * math.cos(a), h - 0.45 + 0.16 * math.sin(a), 0.005)],
                     shade(dim, 0.14))
    cu, cv = -0.14, 0.10
    lit.face([at(cu - 0.003, cv + 0.1, 0.006), at(cu + 0.003, cv + 0.1, 0.006), at(cu, 0.45, 0.006)], shade(dim, 0.2))
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.35
        reach = 0.125 if k % 2 else 0.105
        for s, tone in ((-1, 1.25), (1, 0.72)):
            b = a + s * math.pi / 7
            star = shade(kit.srgb("#FF9A3C"), tone)
            lit.face([at(cu, cv, 0.007), at(cu + 0.05 * math.cos(b), cv + 0.05 * math.sin(b), 0.007), at(cu + reach * math.cos(a), cv + reach * math.sin(a), 0.007)],
                     [shade(warm, 1.5), star, star])
    # The hall with its weak bulb, and three more windows far off.
    for wx, wy, wz, w, h, tones in ((x, 2.05, -5.55, 0.31, 0.30, (0.10, 0.20, 0.32, 0.16)), (-40.85, 1.9, 10.3, 0.55, 0.45, (0.45, 0.35, 0.55, 0.60)),
                                    (-41.0, 1.8, 7.5, 0.4, 0.5, (0.22, 0.30, 0.26, 0.30)), (-39.65, 1.9, -20.6, 0.55, 0.5, (0.40, 0.30, 0.45, 0.50))):
        lit.face([(wx, wy - h, wz + w), (wx, wy - h, wz - w), (wx, wy + h, wz - w), (wx, wy + h, wz + w)], [shade(mix(deep, warm, t), t) for t in tones])
    return lit


def the_wood(from_angle, to_angle, near, far, seed, clearing=(999, 999)):
    """Two rows of trees: uneven in height, with gaps in the first. `clearing` is where the road goes through."""
    rng = random.Random(seed)
    spots, a = [], from_angle
    while a < to_angle:
        kind = rng.random()
        clear = noise(a * 0.11, 0.5, seed)
        spots.append((a, near + rng.uniform(0, 8) + 9 * clear, rng.uniform(5.5, 9.5) * (0.65 + 0.6 * clear),
                      "spruce" if kind < 0.66 else ("pine" if kind < 0.84 else "birch")))
        a += rng.uniform(0.9, 2.6)
    a = from_angle - 2
    while a < to_angle + 2:
        spots.append((a, far + rng.uniform(0, 12), rng.uniform(7.0, 11.5) * (0.75 + 0.4 * noise(a * 0.09, 7.5, seed)), "spruce" if rng.random() < 0.8 else "pine"))
        a += rng.uniform(0.7, 1.5)
    return sorted((s for s in spots if not clearing[0] < s[0] < clearing[1]), key=lambda s: -s[1])


def dark_behind(m, centre, distance, from_angle, to_angle, seed, clearing=(999, 999)):
    """Behind all that it is just wood."""
    rows, count = [[], []], int((to_angle - from_angle) / 2)
    for k in range(count + 1):
        turn = lerp(from_angle, to_angle, k / count)
        a = math.radians(turn)
        high = 0.7 if clearing[0] < turn < clearing[1] else 3.2 + 2.4 * noise(k * 0.4, 2.0, seed)
        for j, y in ((0, high), (1, -1.0)):
            rows[j].append((centre[0] - distance * math.cos(a), y, centre[1] + distance * math.sin(a)))
    m.grid(rows, lambda j, i: (C["far"], 0.0, 0.0))


def yard():
    ground, m = Mesh("YardGround", 1969), Mesh("YardThings", 1970)
    # What lies north of the window is never seen from the drive, so it can be left out there.
    north = Mesh("YardNorth", 1971)
    xs = spread(-62.0, -2.0, -4.5, 0.125, 1.045)
    zs = spread(-50.0, 48.0, -2.5, 0.135, 1.035)[::-1]
    points = [[yard_colour(x, z) for x in xs] for z in zs]
    ground.grid([[(x, yard_height(x, z), z) for x in xs] for z in zs], lambda j, i: points[j][i])
    print("  ground %d x %d" % (len(xs), len(zs)))
    for x, z, height, reach, seed, thin, lean, snow in SPRUCES:
        far = math.hypot(x + 2, z + 1.6) > 17.5
        spruce((north if z < 0 else ground) if far else m, x, yard_height(x, z), z, height, reach, seed, thin, lean, snow)
    neighbour(m)
    fence(m, -14.55, -22.0, 12.0, (-8.35, -7.25), 77)
    wood_pile(m, -9.35, -7.6, -5.35, 5)
    bird_table(m, -6.1, -0.35)
    # The apple tree, older than the house. It has been pruned by three owners.
    bare_tree(m, (-7.3, yard_height(-7.3, -3.35) - 0.08, -3.35), (0.10, 1.0, -0.12), 0.85, 0.085, 5, 63, leaves=11, leaf_size=0.040)
    bare_tree(m, (-18.9, yard_height(-18.9, -10.4) - 0.08, -10.4), (-0.1, 1.0, 0.10), 1.0, 0.09, 4, 66, least=0.011, leaves=11, leaf_size=0.085)
    # Currant bushes: a handful of sticks, and from May a round heap of leaves.
    grown = random.Random(467)
    for bx, bz, count in ((-4.6, -6.4, 15), (-5.5, -7.3, 11), (-13.95, 1.4, 12)):
        y = yard_height(bx, bz)
        for _ in range(count):
            a, tilt = m.r(0, 6.28), m.r(0.1, 0.5)
            m.stick((bx + 0.1 * math.cos(a), y - 0.05, bz + 0.1 * math.sin(a)),
                    (bx + tilt * math.cos(a), y + m.r(0.6, 1.0), bz + tilt * math.sin(a)), 0.009, 0.004, C["twig"], 3)
        for _ in range(count * 14):
            a, tilt = grown.uniform(0, 6.28), grown.uniform(0.06, 0.55)
            leaf(m, (bx + tilt * math.cos(a), y + grown.uniform(0.22, 0.95) * (1.1 - 0.35 * tilt), bz + tilt * math.sin(a)), grown.uniform(0.032, 0.055), grown, grown.uniform(0.55, 1.0))
    # What the mower left of last year's grass: thin, dry and short, in patches. It stands in the
    # lawn when the snow has gone. See outside.gdshader.
    for _ in range(1500):
        x, z = m.r(-11.5, -2.4), m.r(-9.0, 3.2)
        thick = noise(x * 0.7, z * 0.7, 14) * 0.65 + noise(x * 2.3, z * 2.3, 15) * 0.35
        if thick > m.r(0.42, 0.72):
            tuft(ground, x, yard_height(x, z), z, m.r(0.025, 0.075), m.rng, blades=3, wide=0.0035, lawn=True)
    lamps = Mesh("StreetLightHead", 2)
    for x, z in ((-11.0, 4.0), (-11.0, -17.5), (-10.6, -39.0)):
        lamp_post(m, lamps, x, z)
    # What is too far off to throw a shadow anybody sees goes with the ground.
    far_house(ground, -46.0, 9.0, 12, 10.0, 7.0, "ochre")
    far_house(north, -44.0, -24.0, -25, 9.0, 7.5, "red")
    far_house(ground, -34.0, 30.0, 40, 11.0, 7.0, "wood")
    wood = the_wood(-86.0, 88.0, 50.0, 66.0, 40, clearing=(74.5, 82.5))
    tree_line(north, (-2.0, -1.6), 0.3, [spot for spot in wood if spot[0] < 0], 4)
    tree_line(ground, (-2.0, -1.6), 0.3, [spot for spot in wood if spot[0] >= 0], 5)
    dark_behind(north, (-2.0, -1.6), 84.0, -92.0, 0.0, 43)
    dark_behind(ground, (-2.0, -1.6), 84.0, 0.0, 90.0, 43, clearing=(74.0, 83.0))
    # Snow on the sill outside, blown in from one side.
    sill = Mesh("SnowOnSill", 6)
    rows = []
    for j in range(6):
        f = 1 - j / 5
        row = []
        for i in range(27):
            z = lerp(-1.08, -2.12, i / 26)
            high = (0.030 + 0.045 * step(-1.5, -2.1, z) + 0.022 * noise(z * 7, f * 2, 51)) * math.sin(math.pi * (0.10 + 0.85 * f)) ** 0.6
            row.append((lerp(-2.055, -1.925, f), 1.236 + high, z))
        rows.append(row)
    sill.grid(rows, lambda j, i: (C["snow"], 0.0, 0.9))
    save([(ground, "Outside"), (north, "Outside"), (m, "Outside"), (lit_windows(), "OutsideLit"), (lamps, "OutsideLamp"), (sill, "Outside")], "OutsideYard", os.path.join(OUT, "outside_yard.glb"))


# ---------------------------------------------------------------- south: the drive and the street


def street_side(x, z):
    """Height of the ground on this side, away from the drive itself."""
    if x < -2.0:
        return yard_height(x, z)
    y = -0.05 + 0.16 * step(3.5, 5.2, x) * (1 - step(14.4, 15.9, z)) + 0.07 * noise(x * 0.6, z * 0.6, 60) * step(3.3, 4.2, x)
    return y - 0.03 * step(15.6, 16.2, z)


def heap(m, x, z, rx, rz, high, yaw, seed, hold=1.12, n=13):
    """What is left where the snow was thrown all winter: old, wet, full of grit."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    rows, info = [], []
    for j in range(n):
        row, line = [], []
        for i in range(n):
            u, v = -1 + 2 * i / (n - 1), 1 - 2 * j / (n - 1)
            d = math.hypot(u, v)
            px, pz = x + c * u * rx + s * v * rz, z - s * u * rx + c * v * rz
            lump = noise(px * 2.1, pz * 2.1, seed) * 0.55 + noise(px * 6.0, pz * 6.0, seed + 1) * 0.25
            h = high * max(0.0, 1 - d ** 1.4) * (0.25 + 1.6 * lump)
            row.append((px, h - 0.09 * step(0.72, 1.0, d) - 0.02 + street_side(px, pz), pz))
            line.append((shade(C["grit"], 0.55 + 0.5 * noise(px * 5, pz * 5, seed + 2)), 0.0, hold * (1.06 - 0.45 * step(0.62, 1.0, d)) + 0.75 * (lump - 0.42)))
        rows.append(row)
        info.append(line)
    m.grid(rows, lambda j, i: info[j][i])


def covered_car(m, x, z, yaw):
    """The family's estate car under a grey cover, tied with a cord that is too short."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def at(u, v, t):
        return (x + c * u + s * t, v, z - s * u + c * t)
    # Along the car: [place, half width, height], from the back to the nose. The cloth hangs in a
    # bow from the edge of the roof to the bonnet, where there is a windscreen under it.
    stations = [(-2.36, 0.72, 0.80), (-2.30, 0.81, 1.02), (-2.02, 0.86, 1.36), (-1.55, 0.88, 1.445), (-0.95, 0.89, 1.47), (-0.35, 0.89, 1.455),
                (0.08, 0.89, 1.435), (0.22, 0.89, 1.36), (0.45, 0.90, 1.165), (0.72, 0.90, 1.005), (0.95, 0.90, 0.945), (1.20, 0.90, 0.955), (1.60, 0.88, 0.925),
                (2.05, 0.85, 0.86), (2.22, 0.81, 0.80), (2.31, 0.75, 0.73), (2.35, 0.71, 0.68)]
    fine = []
    for (a, wa, ha), (b, wb, hb) in zip(stations[:-1], stations[1:]):
        parts = max(1, round((b - a) / 0.065))
        fine += [(lerp(a, b, k / parts), lerp(wa, wb, k / parts), lerp(ha, hb, k / parts)) for k in range(parts)]
    fine.append(stations[-1])
    half_ring = [(1.03, 0.12), (1.03, 0.24), (1.025, 0.36), (1.015, 0.48), (1.0, 0.58), (0.97, 0.68), (0.93, 0.75), (0.88, 0.82), (0.80, 0.90), (0.68, 0.965), (0.45, 0.995), (0.22, 1.005)]
    ring = [(-u, v) for u, v in half_ring] + [(0.0, 1.005)] + half_ring[::-1]
    cords = (-0.66, 1.16)

    def crease(f, sharp=0.7):
        """A fold: round on top, narrow in the bottom. -1 to 1."""
        w = abs(math.sin(f))
        return 2 * w ** sharp - 1

    def drape(t, v, side):
        """How far the cloth stands out from the car."""
        free = step(0.0, 0.62, 0.74 - v)
        down = crease(t * 5.2 + side * 1.3 + 3.4 * noise(t * 0.9, 3.0 + side, 70) + 0.5 * v) * (0.35 + 0.9 * noise(t * 1.3, 7.0 + side, 74))
        # Pulled from the edge of the roof toward the cords.
        pull = crease(t * 3.1 - v * 4.6 * side + 2.0 * noise(t, v * 2, 75)) * 0.4 * step(0.15, 0.6, v) * (1 - step(0.80, 0.98, v))
        out = 0.040 * free * down + 0.022 * pull + (noise(t * 5, v * 5 + side, 71) - 0.5) * 0.016
        for cord in cords:
            out -= 0.045 * free * math.exp(-((t - cord) / 0.10) ** 2)
        return out * step(0.0, 0.16, min(t - fine[0][0], fine[-1][0] - t))

    rows, info = [], []
    for t, half, high in fine:
        row, line = [], []
        for k, (u, v) in enumerate(ring):
            side = 1 if u > 0 else -1
            out = drape(t, v, side)
            top = step(0.80, 0.97, v)
            # Slack across the roof and in the bow before the bonnet.
            bow = math.exp(-((t - 0.55) / 0.30) ** 2)
            lie = (0.012 * crease(t * 7.0 + 2.2 * u + 2.5 * noise(t, u * 2, 76)) * (0.3 + 1.3 * bow) - (0.045 * bow + 0.012) * (1 - u * u)
                   - 0.010 * sum(math.exp(-((t - cord) / 0.07) ** 2) for cord in cords)) * top
            hem = 0.09 * noise(t * 1.4, 1.0 + side, 72) if k in (0, len(ring) - 1) else 0.0
            across = u * half + side * out * (1 - top)
            row.append(at(across, max(0.05, v * high + lie + hem - 0.05), t))
            fold = out / 0.05 * (1 - top) + lie / 0.03 * top
            tone = mix(C["cover_dark"], C["cover"], step(0.05, 0.7, v))
            line.append((shade(tone, max(0.35, 0.95 + 0.55 * fold) * (0.88 + 0.24 * noise(t * 2, k * 0.3, 73))), 3.0, 0.52 if v > 0.95 else 0.0))
        rows.append(row)
        info.append(line)
    m.grid(rows, lambda j, i: info[j][i])
    # The ends hang straight down, in folds of their own, sewn to the rest along the edge.
    for (t, half, high), way in ((fine[0], -1), (fine[-1], 1)):
        rows, info = [], []
        for u, v in half_ring:
            row, line = [], []
            for i in range(33):
                f = lerp(-1, 1, i / 32) * way
                fold = crease(f * u * 6.5 + 2.5 * noise(f * 1.5, way + 2.0, 77) + 0.5 * v) * (0.4 + 0.9 * noise(f * 2.0, 5.0 + way, 78))
                inner = 1 - step(0.80, 1.0, abs(f))
                free = step(0.0, 0.7, 1.0 - v) * inner
                belly = 0.06 * math.sin(math.pi * min(1.0, v)) * inner
                hem = (0.07 * noise(f * 2.2, way + 4.0, 79) * inner + 0.09 * noise(t * 1.4, 1.0 + (1 if f > 0 else -1), 72)) if v == half_ring[0][1] else 0.0
                row.append(at(f * u * half, max(0.05, v * high + hem - 0.05), t + way * (belly + 0.055 * free * fold)))
                line.append((shade(mix(C["cover_dark"], C["cover"], step(0.05, 0.7, v)), max(0.35, 0.92 + 0.50 * fold * inner * (1.1 - v))), 3.0, 0.0))
            rows.append(row)
            info.append(line)
        m.grid(rows, lambda j, i: info[j][i])
    # The wheels show under the hem.
    for t in (-1.35, 1.42):
        for side in (-1, 1):
            m.stick(at(side * 0.70, 0.29, t), at(side * 0.86, 0.29, t), 0.31, 0.31, C["rubber"], 14)
            m.face([at(side * 0.86, 0.29 + 0.31 * math.sin(k * 0.449), t + 0.31 * math.cos(k * 0.449)) for k in range(14)], C["rubber"])
    # The cord: over the roof, and over the bonnet, down to the sills. What was left over hangs.
    for t, tall, drift in ((cords[0], 1.46, 0.05), (cords[1], 0.955, -0.07)):
        over = [(0.905, 0.24), (0.905, 0.42 * tall), (0.90, 0.60 * tall), (0.865, 0.72 * tall), (0.79, 0.84 * tall), (0.62, 0.965 * tall), (0.40, 0.985 * tall), (0.0, 0.985 * tall)]
        whole = over + [(-u, v) for u, v in over[:-1][::-1]]
        m.path([at(u, v - 0.005, t + drift * u) for u, v in whole], 0.010, C["rope"], 4)
    m.path([at(0.91, 0.26, cords[1] - 0.06), at(0.96, 0.17, cords[1] - 0.02), at(0.99, 0.05, cords[1] + 0.05), at(1.08, 0.005, cords[1] + 0.16), at(1.02, 0.005, cords[1] + 0.30)], 0.009, C["rope"], 4)
    m.face([at(-0.8, -0.012, 2.2), at(0.8, -0.012, 2.2), at(0.8, -0.012, -2.2), at(-0.8, -0.012, -2.2)], shade(C["asphalt"], 0.25))


def house_across(m):
    """Yellow wood on a low plinth, 1974, one of nine like it. Everybody is asleep."""
    x0, x1, z0, z1, foot, eave, ridge = -3.0, 8.0, 24.5, 31.5, 0.28, 2.62, 4.25
    rng = m.rng
    m.box((2.5, 0.10, 28.0), (10.9, 0.42, 6.9), shade(C["stone"], 0.7), foot=0.6)
    # Boards lying down, each a little over the next.
    y, o = foot, 0.022
    while y < eave:
        top = min(eave, y + 0.165)
        tone = shade(C["ochre"], rng.uniform(0.88, 1.08) * lerp(0.75, 1.0, step(0, 0.8, y)))
        for a, b, nx, nz in (((x1, z0), (x0, z0), 0, -1), ((x0, z0), (x0, z1), -1, 0), ((x1, z1), (x1, z0), 1, 0)):
            low_a, low_b = (a[0] + nx * o, y, a[1] + nz * o), (b[0] + nx * o, y, b[1] + nz * o)
            m.face([low_a, low_b, (b[0], top, b[1]), (a[0], top, a[1])], [shade(tone, 0.9)] * 2 + [tone] * 2)
            m.face([low_b, low_a, (a[0], y, a[1]), (b[0], y, b[1])], shade(tone, 0.25))
        y = top
    for x in (x0 - 0.01, x1 + 0.01):
        m.face([(x, eave, z0), (x, eave, z1), (x, ridge, 28.0)], C["brown"])
    white = C["white"]
    for x, z in ((x0, z0), (x1, z0), (x0, z1)):
        m.box((x, (foot + eave) / 2, z), (0.15, eave - foot, 0.15), white, foot=0.8)
    over, end = 0.65, 0.55
    low = eave - over * (ridge - eave) / 3.5
    for side in (-1, 1):
        rows = []
        for j in range(7):
            f = j / 6
            rows.append([(lerp(x0 - end, x1 + end, i / 14), lerp(low, ridge, f) + 0.09 + 0.02 * noise(i, j, 80), 28.0 + side * (3.5 + over) * (1 - f)) for i in range(15)])
        m.grid(rows, lambda j, i: (shade(C["tile"], 0.8 + 0.35 * noise(i, j * 2, 81)), 0.0, 0.45 + 0.3 * noise(i * 0.5, j * 0.5, 82)), smooth=False)
        z = 28.0 + side * (3.5 + over)
        m.box((2.5, low + 0.02, z), (11.0 + 2 * end, 0.18, 0.03), shade(white, 0.85), bottom=True)
        for x in (x0 - end, x1 + end):
            m.face([(x, low - 0.07, z), (x, ridge - 0.07, 28.0), (x, ridge + 0.13, 28.0), (x, low + 0.13, z)], shade(white, 0.9))
    front = z0 - over
    m.face([(x0 - end, low - 0.05, front), (x1 + end, low - 0.05, front), (x1 + end, low - 0.05, z0), (x0 - end, low - 0.05, z0)], shade(white, 0.35))
    m.stick((x0 - end, low + 0.03, front - 0.07), (x1 + end, low - 0.01, front - 0.07), 0.055, 0.055, C["zinc"], 6)
    m.path([(x0 + 0.15, low, front - 0.05), (x0 + 0.12, low - 0.3, z0 - 0.08), (x0 + 0.12, 0.25, z0 - 0.08), (x0 + 0.10, 0.12, z0 - 0.28)], 0.038, C["zinc"])
    m.box((4.6, 4.45, 28.3), (0.75, 1.0, 0.62), C["brick"], foot=0.8)
    m.box((4.6, 5.0, 28.3), (0.90, 0.09, 0.76), C["tin"], bottom=True, hold=0.5)
    # The aerial, turned to the mast and blown a little off it.
    m.stick((-0.8, 4.1, 28.0), (-0.76, 5.9, 28.0), 0.02, 0.016, C["zinc"], 4)
    for k in range(7):
        half = 0.44 - 0.04 * k
        px = -0.45 - 0.12 * k
        m.stick((px, 5.78 - half, 28.0), (px + 0.03, 5.78 + half, 28.05), 0.008, 0.008, C["zinc"], 3)
    m.stick((-0.35, 5.78, 28.0), (-1.3, 5.84, 28.0), 0.012, 0.012, C["zinc"], 3)
    for x, y, w, h in ((-1.55, 1.62, 1.05, 1.05), (0.45, 1.72, 0.55, 0.60), (4.55, 1.55, 1.95, 1.20), (6.95, 1.62, 1.05, 1.05)):
        window_out(m, x, y, z0 - 0.026, w, h, (0, -1), cross_bar=False)
    window_out(m, x0 - 0.026, 1.62, 29.4, 1.05, 1.05, (-1, 0), cross_bar=False)
    # The door, its little roof on two posts, a step and a lamp.
    m.box((2.05, 1.32, z0 - 0.03), (0.95, 2.05, 0.06), C["brown"], foot=0.8)
    m.box((2.30, 1.65, z0 - 0.07), (0.16, 0.90, 0.02), C["glass"])
    for x in (1.51, 2.59):
        m.box((x, 1.34, z0 - 0.035), (0.10, 2.12, 0.07), white, foot=0.8)
    m.box((2.05, 2.42, z0 - 0.60), (1.75, 0.08, 1.25), C["tin"], hold=0.5, bottom=True)
    for x in (1.25, 2.85):
        m.box((x, 1.25, z0 - 1.12), (0.085, 2.28, 0.085), white, foot=0.8)
    m.box((2.05, 0.14, z0 - 0.62), (1.80, 0.20, 1.20), C["stone"], foot=0.6, hold=0.3)
    m.box((2.05, 0.03, z0 - 1.38), (1.30, 0.13, 0.34), C["stone"], foot=0.6, hold=0.3)
    m.box((1.20, 1.95, z0 - 0.09), (0.12, 0.22, 0.12), C["zinc"], bottom=True)
    # Along the wall: a bench, and what was a climbing rose.
    m.box((5.3, 0.42, z0 - 0.45), (1.5, 0.05, 0.34), C["wood_old"], yaw=2, hold=0.4)
    for x in (4.7, 5.9):
        m.box((x, 0.20, z0 - 0.45), (0.06, 0.42, 0.30), C["wood_old"], yaw=2)
    for k in range(9):
        a = m.r(-0.5, 0.5)
        m.stick((-2.35 + a * 0.2, 0.0, z0 - 0.15), (-2.35 + a, m.r(0.9, 1.9), z0 - 0.06), 0.012, 0.006, C["twig"], 3)


def surfaces():
    """The asphalt: the drive as the roller left it, and the street with its crown."""
    d = Mesh("DriveSurface", 7)
    rows = []
    for z in ([3.18] + [3.4 + 0.42 * k for k in range(31)])[::-1]:
        left = -2.12 - 0.10 * noise(z * 0.8, 1.0, 90) - 0.7 * step(13.8, 16.0, z)
        right = 3.30 + 0.12 * noise(z * 0.7, 2.0, 91) + 0.8 * step(13.8, 16.0, z)
        row = []
        for i in range(13):
            f = i / 12
            x = lerp(left, right, f)
            row.append((x, -0.021 - 0.030 * (1 - step(0.0, 0.05, min(f, 1 - f))) - 0.012 * step(6, 9, z) * noise(x * 0.8, z * 0.5, 92)
                        - 0.05 * step(14.5, 16.3, z), z))
        rows.append(row)
    d.grid(rows, lambda j, i: (C["asphalt"], 0.0, 0.0))
    xs = [-34, -24, -17, -12, -8, -5, -2.5, 0, 2.5, 5, 8, 12, 17, 24, 34, 46]
    d.grid([[(x, -0.125 + 0.055 * (1 - ((z - 19.4) / 3.1) ** 2), z) for x in xs] for z in (22.46, 22.2, 21.4, 20.4, 19.4, 18.4, 17.4, 16.6, 16.32)],
           lambda j, i: (C["asphalt"], 0.0, 0.0))
    return d


def street_ground(m):
    """Grass on the far side of the drive, and what lies past the street."""
    def paint(x, z):
        tone = 0.75 + 0.4 * noise(x * 0.8, z * 0.8, 61) + 0.15 * noise(x * 4, z * 4, 62)
        colour, grass, hold = shade(C["grass"], tone), 1.0, 0.42 + 0.35 * noise(x * 0.35, z * 0.35, 63)
        edge = 1 - step(0.0, 0.55, x - 3.35)
        colour, grass = mix(colour, C["soil"], edge * 0.7), grass * (1 - 0.6 * edge)
        on = 1 - step(0.45, 1.0, abs(x - 4.25)) if 5.0 < z < 15.4 else 0.0
        return shade(mix(colour, C["needles"], on), 1 - 0.5 * on), grass * (1 - on), hold * (1 - 0.6 * on)

    def far_paint(x, z):
        colour, grass, hold = paint(abs(x) + 9.0, z + abs(x - x // 1))
        walk = 1 - step(0.6, 0.95, abs(x - 2.05)) if z < 24.6 else 0.0
        by_wall = math.exp(-max(0.0, 24.5 - z) / 0.5) if -3.4 < x < 8.4 else 0.0
        return shade(mix(colour, C["gravel"], walk), 1 - 0.5 * by_wall), grass * (1 - walk), hold
    xs = [3.25, 3.5, 3.8, 4.2, 4.7, 5.4, 6.4, 7.8, 9.6, 12, 16, 22, 30, 40]
    zs = ([3.1 + 0.6 * k for k in range(22)] + [16.18])[::-1]
    m.grid([[(x, street_side(x, z), z) for x in xs] for z in zs], lambda j, i: paint(xs[i], zs[j]))
    xs2 = [-52, -40, -30, -22, -16, -12, -9, -7.5, -6, -4.5, -3.4, -2, 0, 1.2, 2.9, 5, 8, 10, 13, 18, 26, 36, 50]
    zs2 = [62, 50, 42, 36, 32, 29.5, 27.5, 26, 24.8, 24.0, 23.4, 22.9, 22.5]
    m.grid([[(x, -0.065 + 0.09 * noise(x * 0.3, z * 0.4, 64) * step(22.6, 23.6, z), z) for x in xs2] for z in zs2],
           lambda j, i: far_paint(xs2[i], zs2[j]))
    # Kerbs, stone by stone. The ones across a drive lie down flat.
    for z, flat in ((16.27, (-3.1, 4.0)), (22.52, (0.8, 3.0))):
        x = -34.0
        while x < 40.0:
            length = m.r(0.88, 1.06)
            top = -0.075 if flat[0] < x < flat[1] else 0.015 + m.r(-0.012, 0.012)
            m.box((x + length / 2, top - 0.10, z + m.r(-0.012, 0.012)), (length - 0.012, 0.20, 0.13), shade(C["stone"], m.r(0.75, 1.1)), yaw=m.r(-0.7, 0.7), hold=0.30)
            x += length


def street():
    # What the torch can throw a shadow of has a mesh of its own.
    m, near, heaps = Mesh("Street", 1974), Mesh("StreetNear", 1975), Mesh("StreetHeaps", 1976)
    street_ground(m)
    house_across(m)
    hedge(m, [(4.25, 0.08, 5.3), (4.18, 0.10, 8.6), (4.32, 0.10, 11.7), (4.22, 0.04, 15.0)], 1.22, 0.85, 15)
    hedge(m, [(-3.25, 0.02, 14.75), (-6.2, 0.04, 14.95), (-10.0, 0.06, 14.85)], 1.28, 0.95, 16)
    hedge(m, [(5.4, 0.05, 15.25), (9.0, 0.06, 15.35), (15.5, 0.05, 15.2)], 1.18, 0.85, 17, dense=36)
    hedge(m, [(9.6, 0.0, 23.7), (9.5, 0.0, 30.5)], 1.5, 0.9, 18, dense=26)
    covered_car(near, 2.28, 10.6, 181.6)
    # Where the snow has been thrown since November. The big one is at the end, as always.
    # They have a mesh of their own, because in May they are gone.
    heap(heaps, -2.70, 7.4, 0.62, 3.6, 0.27, 2, 21, hold=1.03, n=27)
    heap(heaps, -2.95, 12.3, 1.15, 1.9, 0.66, 14, 23, hold=1.14, n=23)
    heap(heaps, -2.55, 4.6, 0.32, 0.55, 0.12, -9, 28, hold=1.1)
    heap(heaps, 3.75, 13.6, 0.65, 1.0, 0.40, -8, 24)
    heap(heaps, 6.4, 16.0, 2.0, 0.42, 0.24, 1, 25, hold=1.0)
    heap(heaps, -5.6, 15.95, 2.4, 0.45, 0.30, -1, 26, hold=1.05)
    heap(heaps, -0.9, 22.75, 1.7, 0.45, 0.30, 2, 27, hold=1.0)
    for _ in range(150):
        z = m.r(3.6, 15.2)
        x = 3.34 + abs(m.rng.gauss(0, 0.22))
        tuft(m, x, street_side(x, z), z, m.r(0.08, 0.26), m.rng, blades=5)
    for _ in range(70):
        z = m.r(4.2, 13.6)
        x = -2.2 - abs(m.rng.gauss(0, 0.2))
        tuft(m, x, yard_height(x, z), z, m.r(0.08, 0.22), m.rng, blades=5)
    # Letterboxes: ours, and the neighbour's on the same post because they were cheaper together.
    px, pz = 3.72, 15.55
    near.box((px, 0.52, pz), (0.075, 1.20, 0.075), C["post"], lean=(-0.05, 0.03), foot=0.7)
    near.box((px - 0.05, 1.03, pz + 0.02), (0.80, 0.045, 0.09), C["post"], yaw=-3)
    for dx, colour, turn, tall in ((-0.21, "box", -1.0, 0.36), (0.22, "white", -8.0, 0.33)):
        cx = px - 0.05 + dx
        near.box((cx, 1.055 + tall / 2, pz + 0.02), (0.31, tall, 0.17), C[colour], yaw=turn, foot=0.8, bottom=True)
        near.box((cx, 1.065 + tall, pz + 0.02), (0.34, 0.025, 0.22), shade(C[colour], 0.8), yaw=turn, hold=0.6, bottom=True)
        near.box((cx, 1.055 + tall * 0.78, pz - 0.068), (0.21, 0.022, 0.006), C["glass"], yaw=turn)
    # The bin, out since yesterday, with its handle to the street.
    bx, bz, turn = 2.72, 14.75, 14
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    near.box((bx, 0.45, bz), (0.50, 0.94, 0.58), C["bin"], yaw=turn, foot=0.65)
    near.box((bx, 0.95, bz), (0.55, 0.06, 0.66), shade(C["bin"], 1.15), yaw=turn, lean=(0.0, 0.02), hold=0.4, bottom=True)
    near.stick((bx - 0.25 * c + 0.36 * s, 0.93, bz + 0.25 * s + 0.36 * c), (bx + 0.25 * c + 0.36 * s, 0.93, bz - 0.25 * s + 0.36 * c), 0.016, 0.016, C["bin"], 5)
    # The lamps on that side, and the two wires between them.
    glass = Mesh("StreetLampGlass", 3)
    for px, pz in ((8.7, 23.1), (-17.5, 23.3)):
        m.stick((px, -0.2, pz), (px + 0.05, 7.3, pz - 0.05), 0.12, 0.08, C["pole"], 7)
        m.box((px, 6.9, pz - 0.03), (0.09, 0.09, 1.1), C["pole"], bottom=True)
        m.path([(px, 5.6, pz), (px, 5.95, pz - 0.5), (px, 6.0, pz - 1.1)], 0.028, C["zinc"], 5)
        m.box((px, 5.97, pz - 1.3), (0.24, 0.09, 0.60), C["zinc"], bottom=True)
        glass.box((px, 5.90, pz - 1.3), (0.18, 0.06, 0.46), (1, 1, 1), bottom=True)
    for dz in (-0.5, 0.45):
        m.path([(lerp(8.7, -17.5, k / 12), 7.0 - 0.75 * (1 - (k / 6 - 1) ** 2), 23.15 + dz) for k in range(13)], 0.010, C["rubber"], 3)
    # Our own pole, in the corner of the garden. The branch comes over the street from the pole with the lamp,
    # and goes on to the lamps along the footpath. Somebody is up here in the night of the power cut
    # (game/devices/lineman.gd), so it stands clear of everything on the drive.
    px, pz = -4.40, 14.10
    ground = yard_height(px, pz)
    print("  our pole stands at %.3f, the lawn before the hedge at %.3f, behind it at %.3f" % (ground, yard_height(-6.6, 13.3), yard_height(-7.5, 15.6)))
    near.stick((px, ground - 0.2, pz), (px + 0.03, 7.32, pz + 0.02), 0.125, 0.085, C["pole"], 8)
    near.box((px + 0.03, 6.90, pz - 0.06), (1.16, 0.09, 0.09), C["pole"], bottom=True)
    near.box((px + 0.01, 2.05, pz - 0.115), (0.16, 0.12, 0.012), C["tin"])  # its number
    for dx, far_z, at_lamp in ((-0.47, 22.65, 3.88), (0.47, 23.60, 4.12)):
        near.stick((px + dx, 6.93, pz - 0.06), (px + dx, 7.02, pz - 0.06), 0.03, 0.022, C["white"], 6)
        for (ax, ay, az), (bx, by, bz), sag in (((px + dx, 7.02, pz - 0.06), (8.7, 7.0, far_z), 0.42), ((px + dx, 7.02, pz - 0.06), (-10.97, 5.02, at_lamp), 0.30)):
            near.path([(lerp(ax, bx, k / 10), lerp(ay, by, k / 10) - sag * (1 - (k / 5 - 1) ** 2), lerp(az, bz, k / 10)) for k in range(11)], 0.009, C["rubber"], 3)
    bare_tree(m, (10.6, -0.1, 25.4), (0.05, 1.0, 0.05), 1.0, 0.09, 4, 91, least=0.012, leaves=11, leaf_size=0.085)
    spruce(m, 13.5, -0.05, 27.5, 7.6, 1.9, 92, 0.93)
    spruce(m, -11.8, -0.05, 31.0, 8.4, 2.0, 93, 0.92)
    spruce(m, -14.9, -0.05, 28.6, 5.2, 1.4, 94, 0.9)
    # A flagpole. They have taken in the pennant for the wind.
    m.stick((-9.0, -0.1, 29.2), (-8.96, 8.3, 29.2), 0.045, 0.028, C["white"], 6)
    # Next door on this side: their gable, and the birch they keep meaning to take down.
    far_house(m, 17.5, 9.5, 0, 8.0, 9.5, "ochre")
    z = 4.85
    while z < 14.2:
        high = 3.1 + 2.2 * (1 - abs(z - 9.5) / 4.75)
        m.box((13.485, high / 2, z), (0.03, high, 0.045), shade(C["ochre"], m.r(0.95, 1.15)), foot=0.7)
        z += m.r(0.27, 0.31)
    window_out(m, 13.47, 1.65, 7.6, 1.25, 1.05, (-1, 0))
    window_out(m, 13.47, 1.65, 11.4, 0.85, 1.05, (-1, 0))
    window_out(m, 13.47, 4.05, 9.5, 0.75, 0.75, (-1, 0), cross_bar=False)
    bare_tree(m, (11.2, 0.0, 6.4), (-0.06, 1.0, 0.04), 1.7, 0.12, 5, 97, least=0.012, leaves=9, leaf_size=0.080)
    far_house(m, 21.5, 29.0, 3, 10.5, 7.0, "brick")
    far_house(m, -26.0, 30.0, -4, 11.0, 7.0, "wood")
    tree_line(m, (0.0, 3.0), 0.0, the_wood(38.0, 182.0, 48.0, 62.0, 44, clearing=(71.5, 78.0)), 9)
    dark_behind(m, (0.0, 3.0), 76.0, 32.0, 186.0, 45, clearing=(71.0, 78.5))
    save([(m, "Outside"), (near, "Outside"), (heaps, "Outside"), (glass, "OutsideLamp"), (surfaces(), "DriveAsphalt")], "OutsideStreet", os.path.join(OUT, "outside_street.glb"))


yard()
street()
