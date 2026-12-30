"""What is seen from the school's computer room: the yard, the wing with the gym, the goal and the wood.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_outside_school.py

outside_school.glb  In the coordinates of tools/godot/build_school.gd: the window wall ends at z = 3.62 and
                    out is +z, the floor in there is y = 0 and the asphalt 0.62 lower. Objects:
                    SchoolYardGround, SchoolYard (the wing, the goal, the rack, the fence, the trees),
                    SchoolWing (the wing's own windows are painted dark in it) and Leaves (from May).

It is a lesson: nobody is out there. What they left when the bell rang is. See outside_kit.py for how the
colours, the grass and the snow are stored.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from outside_kit import C, Mesh, add, bare_tree, far_house, mix, noise, save, shade, step, tree_line  # noqa: E402

OUT = kit.out_dir(sys.argv)
C.update({name: kit.srgb(value) for name, value in {
    "brick_yellow": "#A98F5E", "brick_dark": "#8A7248", "concrete": "#8B8980", "frame": "#B9B5A4", "leaf": "#4E6A33", "leaf_light": "#7A9148", "paint_white": "#B9B7AC", "paint_yellow": "#B39A45",
    "goal": "#A8A9A5", "ball": "#B4552E", "bike_a": "#7A2F2B", "bike_b": "#2F4C66", "bike_c": "#4A4E50", "jacket": "#A36A73", "roof": "#54524C", "tyre": "#1B1B1B", "hoop": "#A5442E",
}.items()})
YARD = -0.62


def ground():
    m = Mesh("SchoolYardGround", 31)
    m.face([(-90, YARD - 0.35, 130), (90, YARD - 0.35, 130), (90, YARD - 0.35, 3.6), (-90, YARD - 0.35, 3.6)], shade(C["grass"], 0.6), 0.5, 0.8)
    xs = [-60, -44, -34, -27, -22, -18, -15, -12.5, -10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10, 12.5, 15, 18, 22, 27, 34, 44, 60]
    zs = [100, 78, 62, 50, 42, 36, 32, 29, 27, 26.4, 24, 21.5, 19, 16.5, 14, 12, 10, 8.4, 7, 5.6, 4.6, 3.6]

    def yard(j, i):
        """Asphalt to z 26, laid over twice; then grass that is mostly a football ground."""
        x, z = xs[i], zs[j]
        n = noise(x * 0.35, z * 0.4, 6)
        if z > 26.2:
            worn = step(9.0, 3.0, abs(x + 6.0)) * step(60, 34, z) * step(26.0, 31.0, z)
            return mix(shade(C["grass"], 0.75 + 0.5 * n), shade(C["gravel"], 0.9 + 0.2 * n), worn * 0.7), 1.0 - 0.75 * worn, 0.45
        tone = 0.92 + 0.34 * n
        return mix(shade(C["asphalt"], tone), shade(C["gravel"], 0.7), 0.25 * noise(x * 0.9, z * 0.9, 9)), 0.0, 0.10 + 0.45 * step(8.0, 3.6, z)
    m.grid([[(x, YARD - 0.05 * noise(x * 0.3, z * 0.3, 4) - (0.10 if z > 26.2 else 0.0) + 0.02 * max(0, z - 50), z) for x in xs] for z in zs], yard)
    # Where a pipe was dug up: a long patch, blacker.
    m.face([(-3.6, YARD + 0.004, 24.5), (-2.3, YARD + 0.004, 24.6), (-1.2, YARD + 0.004, 4.2), (-2.4, YARD + 0.004, 4.2)], shade(C["asphalt"], 0.72), 0.1)
    y = YARD + 0.012

    def stripe(ax, az, bx, bz, wide, colour):
        d = math.hypot(bx - ax, bz - az)
        nx, nz = -(bz - az) / d * wide / 2, (bx - ax) / d * wide / 2
        count = max(1, int(d / 0.35))
        for k in range(count):          # feet have taken most of it in places
            if m.rng.random() < 0.14:
                continue
            t0, t1 = k / count, (k + 1) / count
            p, q = (ax + (bx - ax) * t0, az + (bz - az) * t0), (ax + (bx - ax) * t1, az + (bz - az) * t1)
            m.face([(p[0] + nx, y, p[1] + nz), (q[0] + nx, y, q[1] + nz), (q[0] - nx, y, q[1] - nz), (p[0] - nx, y, p[1] - nz)], shade(colour, m.r(0.6, 1.0)), 0.05)
    # Four squares for the game with the ball, and a hopscotch somebody has painted one box too many on.
    for a in (0.0, 1.9, 3.8):
        stripe(2.2, 9.6 + a, 6.0, 9.7 + a, 0.07, C["paint_white"])
        stripe(2.2 + a, 9.6, 2.2 + a, 13.4, 0.07, C["paint_white"])
    for k in range(9):
        x0 = -6.4 + (0.0 if k % 3 else -0.25)
        z = 7.6 + 0.48 * k
        for a, b in (((x0, z), (x0 + 0.5, z)), ((x0, z), (x0, z + 0.48)), ((x0 + 0.5, z), (x0 + 0.5, z + 0.48))):
            stripe(a[0], a[1], b[0], b[1], 0.05, C["paint_yellow"])
    return m


def bike(m, x, z, colour, lean, seed):
    """Seen from fifteen metres: two wheels, a frame, a saddle, and handlebars turned the way they were left."""
    rng = random.Random(seed)
    turn = rng.uniform(-0.5, 0.5)

    def p(a, h, side=0.0):
        return (x + side + lean * h, YARD + h, z + a)
    for a, twist in ((-0.52, 0.0), (0.52, turn)):
        ring = [p(a + 0.31 * math.cos(t) * math.cos(twist), 0.33 + 0.31 * math.sin(t), 0.31 * math.cos(t) * math.sin(twist)) for t in [0.5236 * q for q in range(13)]]
        m.path(ring, 0.020, C["tyre"], 4)
    for a, b in ((p(-0.52, 0.33), p(-0.14, 0.32)), (p(-0.14, 0.32), p(-0.22, 0.78)), (p(-0.22, 0.72), p(0.36, 0.76)), (p(-0.14, 0.32), p(0.36, 0.72)), (p(-0.52, 0.33), p(-0.21, 0.68)), (p(0.52, 0.33), p(0.36, 0.92))):
        m.stick(a, b, 0.017, 0.017, colour, 5)
    m.stick(p(0.36, 0.95, -0.26), p(0.36 + 0.3 * turn, 0.95, 0.26), 0.012, 0.012, C["zinc"], 4)
    m.box(p(-0.24, 0.83), (0.13, 0.06, 0.24), C["tyre"])


def things():
    m = Mesh("SchoolYard", 44)
    # The rack: a low rail with hoops, most of the bicycles in it and one beside it.
    m.stick((7.2, YARD + 0.38, 16.6), (14.6, YARD + 0.38, 16.9), 0.022, 0.022, C["zinc"], 5)
    for k in range(13):
        x = 7.4 + 0.58 * k
        m.path([(x, YARD, 16.6), (x, YARD + 0.38, 16.65), (x + 0.16, YARD + 0.38, 16.65), (x + 0.16, YARD, 16.6)], 0.011, C["zinc"], 4)
    for k, (x, colour) in enumerate(((7.55, "bike_a"), (8.7, "bike_c"), (9.25, "bike_b"), (10.5, "bike_c"), (11.0, "bike_a"), (12.75, "bike_b"))):
        bike(m, x, 16.15 + 0.06 * (k % 3), C[colour], (0.10, -0.06, 0.14, 0.05, -0.12, 0.09)[k], k)
    # The goal without a net, and the bench with a jacket that somebody will ask for in June.
    for a, b in (((-11.0, YARD - 0.1, 33.0), (-11.0, YARD + 2.0, 33.0)), ((-6.0, YARD - 0.1, 33.4), (-6.0, YARD + 2.0, 33.4)), ((-11.0, YARD + 2.0, 33.0), (-6.0, YARD + 2.0, 33.4)),
                 ((-11.0, YARD + 2.0, 33.0), (-11.1, YARD, 34.6)), ((-6.0, YARD + 2.0, 33.4), (-6.1, YARD, 35.0))):
        m.stick(a, b, 0.05, 0.05, C["goal"], 6)
    for z in (6.75, 6.90, 7.05):
        m.box((0.55, YARD + 0.45, z), (1.8, 0.04, 0.11), C["wood_old"], yaw=2, bottom=True, hold=0.3)
    for x in (-0.15, 1.25):
        m.box((x, YARD + 0.21, 6.9), (0.10, 0.43, 0.36), C["concrete"], foot=0.6)
    m.box((1.05, YARD + 0.52, 6.92), (0.42, 0.10, 0.34), C["jacket"], yaw=24)
    m.box((1.24, YARD + 0.36, 7.08), (0.11, 0.30, 0.09), C["jacket"], yaw=24, lean=(-0.05, 0.02))
    # The ball that rolled, a post with a hoop, and the flagpole. The flag is only up on some days.
    for k in range(6):
        a0, a1 = math.pi * k / 6 - math.pi / 2, math.pi * (k + 1) / 6 - math.pi / 2
        m.stick((3.9, YARD + 0.12 + 0.11 * math.sin(a0), 8.3), (3.9, YARD + 0.12 + 0.11 * math.sin(a1), 8.3), 0.11 * math.cos(a0) + 0.001, 0.11 * math.cos(a1) + 0.001, shade(C["ball"], 0.75 + 0.08 * k), 10)
    m.stick((-10.2, YARD, 14.0), (-10.2, 2.7, 14.0), 0.06, 0.06, C["goal"], 7)
    m.box((-10.0, 2.65, 14.0), (0.05, 0.9, 1.25), C["paint_white"], bottom=True)
    ring = [(-9.68 + 0.23 * math.cos(t), 2.35, 14.0 + 0.23 * math.sin(t)) for t in [0.5236 * q for q in range(13)]]
    m.path(ring, 0.014, C["hoop"], 4)
    m.stick((13.0, YARD, 24.0), (13.0, 7.6, 24.0), 0.055, 0.030, C["paint_white"], 7)
    m.stick((13.0, 7.6, 24.0), (13.0, 7.75, 24.0), 0.07, 0.02, C["paint_yellow"], 7)
    # A fence along the far side, with the place where everybody climbs over.
    x = -34.0
    while x < 40.0:
        dent = 0.35 if 1.0 < x < 5.0 else 0.0
        m.stick((x, YARD - 0.2, 61.0), (x + dent * 0.4, YARD + 1.5 - dent, 61.0), 0.05, 0.05, C["zinc"], 4)
        m.stick((x, YARD + 1.45 - dent, 61.0), (x + 2.6, YARD + 1.45 - (0.35 if 1.0 < x + 2.6 < 5.0 else 0.0), 61.0), 0.03, 0.03, C["zinc"], 4)
        m.stick((x, YARD + 0.75, 61.0), (x + 2.6, YARD + 0.75, 61.0), 0.02, 0.02, C["zinc"], 3)
        x += 2.6
    far_house(m, -23.0, 78.0, -8, 11.0, 7.5, "red")
    far_house(m, 4.0, 84.0, 5, 10.0, 7.0, "wood")
    far_house(m, 21.0, 80.0, 12, 12.0, 7.5, "red")
    tree_line(m, (0.0, 3.0), -0.3, [(-46 + 3.4 * k + 1.3 * math.sin(k * 2.3), 100 + 9 * noise(k, 0.5, 71), 13 + 8 * noise(k, 3.5, 72), "spruce" if k % 4 else "pine") for k in range(34)], 9)
    return m


def wing():
    """The gym and the dining hall, at a right angle on the right-hand side: yellow brick, 1962, flat roof."""
    m = Mesh("SchoolWing", 45)
    x, z0, z1, high = 17.0, 4.0, 47.0, 4.3
    rows = [[(x, y, z) for z in [z0 + (z1 - z0) * i / 26 for i in range(27)]] for y in (high, 2.6, 0.9, YARD)]
    m.grid(rows, lambda j, i: (shade(C["brick_yellow"], (0.86 + 0.22 * noise(i * 0.9, j * 2.2, 12)) * (0.72 if j == 3 else 1.0)), 0.0, 0.0), smooth=False)
    k = 0
    while YARD + 0.09 * k < high:      # courses of brick, a few of them darker
        y = YARD + 0.09 * k
        if m.rng.random() < 0.5:
            a = m.r(z0, z1 - 6)
            b = a + m.r(2, 9)
            m.face([(x - 0.004, y, a), (x - 0.004, y, b), (x - 0.004, y + 0.055, b), (x - 0.004, y + 0.055, a)], shade(C["brick_dark"], m.r(0.8, 1.1)))
        k += 1
    m.box((x + 6.0, high + 0.16, (z0 + z1) / 2), (12.6, 0.36, z1 - z0 + 0.6), C["roof"], hold=0.6, bottom=True)
    m.box((x + 4.0, high + 0.9, 30.0), (3.0, 1.3, 3.4), C["tin"], hold=0.5)
    z = 6.2
    while z < 44.0:
        gym = z > 25
        y0, y1, wide = (1.9, 3.7, 2.3) if gym else (0.35, 2.25, 1.9)
        m.box((x - 0.02, (y0 + y1) / 2, z), (0.10, y1 - y0 + 0.14, wide + 0.14), C["frame"], bottom=True)
        panes = 3 if gym else 2
        for q in range(panes):
            a = z - wide / 2 + wide * (q + 0.03) / panes
            b = z - wide / 2 + wide * (q + 0.97) / panes
            sky = shade(mix(C["glass"], C["haze"] if "haze" in C else C["zinc"], 0.18 + 0.2 * m.rng.random()), 0.9)
            m.face([(x - 0.075, y0, a), (x - 0.075, y0, b), (x - 0.075, y1, b), (x - 0.075, y1, a)], [sky, sky, shade(sky, 1.7), shade(sky, 1.7)])
            if not gym and m.rng.random() < 0.45:       # curtains, and paper birds stuck on the glass
                m.face([(x - 0.080, y0, a), (x - 0.080, y0, a + 0.22), (x - 0.080, y1, a + 0.26), (x - 0.080, y1, a)], shade(C["ochre"], m.r(0.6, 0.9)))
        z += 3.3 if gym else 2.75
    m.box((x - 0.05, 0.46, 24.0), (0.12, 2.15, 1.7), shade(C["door"], 1.1), bottom=True)
    m.box((x - 0.55, YARD + 0.08, 24.0), (1.3, 0.16, 2.4), C["concrete"], hold=0.3)
    m.box((x - 0.8, 1.85, 24.0), (1.7, 0.12, 2.6), C["tin"], hold=0.5, bottom=True)
    # A drainpipe, and what a wet winter has done below it.
    m.stick((x - 0.08, high, 25.6), (x - 0.08, YARD, 25.6), 0.05, 0.05, C["tin"], 6)
    m.face([(x - 0.008, YARD, 25.1), (x - 0.008, YARD, 26.2), (x - 0.008, 0.5, 25.75), (x - 0.008, 0.5, 25.45)], shade(C["brick_dark"], 0.6))
    # This house from outside, on both sides of the room and over it: it throws the shadow by the wall.
    for x0, x1, y0, y1 in ((-19.0, -4.7, YARD, 4.4), (4.7, 11.0, YARD, 4.4), (-4.7, 4.7, 3.0, 4.4)):
        m.box(((x0 + x1) / 2, (y0 + y1) / 2, 0.6), (x1 - x0, y1 - y0, 6.0), C["brick_yellow"], bottom=True)
    return m


def trees(m):
    """Three birches by the grass and one on the asphalt in a square of earth. Leaves are their own object."""
    leaves = Mesh("Leaves", 67)
    rng = random.Random(9)
    own = random.Random(23)      # which leaves come first and fall last: outside.gdshader reads it. The trees stay as they were
    for n, (x, z, high, wide) in enumerate(((-3.6, 19.5, 7.6, 1.8), (-13.0, 27.4, 9.5, 2.1), (3.4, 28.6, 8.8, 2.0), (6.6, 29.8, 7.4, 1.7), (-19.0, 25.0, 8.0, 1.9))):
        m.stick((x, YARD - 0.1, z), (x + 0.12, YARD + high * 0.5, z), 0.13, 0.09, C["birch"], 7)
        m.stick((x + 0.12, YARD + high * 0.5, z), (x + 0.05, YARD + high, z), 0.09, 0.02, C["birch"], 5)
        for k in range(5):
            y = YARD + rng.uniform(0.3, high * 0.45)
            m.box((x + 0.03, y, z - 0.112), (0.12, 0.035, 0.03), C["tyre"], yaw=rng.uniform(-20, 20))
        for k in range(9):
            t = 0.36 + 0.06 * k
            a = 2.4 * k + n
            reach = wide * (1.05 - t) * 1.1
            bare_tree(m, (x + 0.1, YARD + high * t, z), (math.cos(a), 0.7, math.sin(a)), reach, 0.030, 1, n * 20 + k, least=0.008)
        for _ in range(900):
            t = rng.random() ** 0.8
            r = wide * (0.35 + 0.85 * math.sin(math.pi * min(1, 0.12 + 0.80 * t))) * rng.uniform(0.4, 1.0) ** 0.6
            a = rng.uniform(0, 6.283)
            p = (x + r * math.cos(a), YARD + high * (0.32 + 0.70 * t) - 0.25 * r, z + r * math.sin(a))
            size, turn = rng.uniform(0.09, 0.17), rng.uniform(0, 6.283)
            d1, d2 = (math.cos(turn) * size, rng.uniform(-0.8, 0.0) * size, math.sin(turn) * size), (-math.sin(turn) * size * 0.8, rng.uniform(-0.8, 0.3) * size, math.cos(turn) * size * 0.8)
            tone = shade(mix(C["leaf"], C["leaf_light"], rng.random()), 0.62 + 0.5 * t + 0.18 * math.cos(a))
            leaves.face([add(p, d1), add(p, d2), add(p, d1, -1.0), add(p, d2, -1.0)], tone, hold=own.uniform(0.02, 0.98), grass=4.0)
    return leaves


if __name__ == "__main__":
    yard = things()
    grown = trees(yard)
    save([(ground(), "Outside"), (yard, "Outside"), (wing(), "Outside"), (grown, "Outside")], "OutsideSchool", os.path.join(OUT, "outside_school.glb"))
