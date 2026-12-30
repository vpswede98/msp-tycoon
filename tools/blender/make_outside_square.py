"""What is seen from the premises: the pavement, the small square, the house across it, and Gittan's window.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_outside_square.py

outside_square.glb  In the coordinates of tools/godot/build_office.gd: the street wall is at z = 3.40 and
                    out is +z, the floor in there is y = 0 and the pavement 0.16 lower. Objects:
                    SquareGround, Square (the house across, the lamp, the bench), OwnFront (this house from
                    outside, with the wing where Gittan has her shop: it throws shadows), Leaves (from
                    May), GittanWindow and SquareWindows (what is behind lit panes), SquareLampGlass.
bicycle.glb         A woman's bicycle from the seventies, 1.75 long, standing. Front toward +x, origin
                    on the ground under the middle. It leans when it is put against something.

Nobody walks out there. See outside_kit.py for how the colours, the grass and the snow are stored.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from outside_kit import (C, Mesh, add, bare_tree, far_house, leaf, lerp, mix, noise, save, shade, step, tree_line, tuft,  # noqa: E402
                         window_out)

OUT = kit.out_dir(sys.argv)
C.update({name: kit.srgb(value) for name, value in {
    "plaster_own": "#A8936A", "plaster_across": "#8F9187", "plaster_right": "#7E5A48", "plinth": "#5C5A55", "slab": "#85827A", "slab_new": "#959287",
    "teak": "#4F2F1D", "awning": "#6B3A30", "blind": "#8E8876", "cobble": "#6A6862", "frame_green": "#2E4238",
    "brass": "#8A6F3C", "saddle": "#1F1D1C", "seam": "#8E8676", "basket": "#8A6B42", "chrome": "#8F9498",
}.items()})

PAVE = -0.16
KERB = 6.30
ACROSS = 19.0     # the front of the house opposite
WING = 3.0        # Gittan's wall, that looks along the pavement


# --------------------------------------------------------------------------- ground
def ground():
    m = Mesh("SquareGround", 18)
    # Under everything, so that no crack shows the sky.
    m.face([(-60, -0.62, 70), (60, -0.62, 70), (60, -0.62, 3.6), (-60, -0.62, 3.6)], shade(C["asphalt"], 0.5))
    # The pavement: slabs of half a metre, laid by the town in 1964, and relaid where the cable went down.
    m.face([(-26, PAVE - 0.012, KERB), (WING, PAVE - 0.012, KERB), (WING, PAVE - 0.012, 3.55), (-26, PAVE - 0.012, 3.55)], shade(C["soil"], 0.8), 0.25)
    z, k = 3.74, 0
    while z < KERB - 0.1:
        x = WING - 0.02 - (0.25 if k % 2 else 0.0)
        while x > -14.0:
            relaid = -3.2 < x < -2.1
            tone = shade(C["slab_new" if relaid else "slab"], m.r(0.80, 1.12) * (0.82 + 0.18 * step(3.7, 4.4, z)))
            sink = m.r(-0.006, 0.003)
            tilt = m.r(-0.004, 0.004)
            w = 0.494
            feet = 0.5 + 0.5 * noise(x * 0.4, z * 1.3, 3)
            m.face([(x - w, PAVE + sink, z + w), (x, PAVE + sink + tilt, z + w), (x, PAVE + sink + tilt, z), (x - w, PAVE + sink, z)], tone, 0.10 + 0.22 * feet * step(3.7, 4.3, 7.9 - z))
            x -= 0.5
        z += 0.5
        k += 1
    for zed, top in ((KERB, PAVE + 0.004), (13.9, PAVE + 0.010)):
        x = -30.0
        while x < 34.0:
            long = m.r(0.90, 1.04)
            m.box((x + long / 2, top - 0.10, zed + m.r(-0.008, 0.008)), (long - 0.010, 0.20, 0.13), shade(C["stone"], m.r(0.8, 1.1)), yaw=m.r(-0.5, 0.5), hold=0.3)
            x += long
    xs = [-44, -30, -22, -16, -12, -9, -6.5, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6.5, 9, 12, 16, 22, 30, 44]
    zs = [13.84, 13.5, 12.6, 11.4, 10.1, 8.8, 7.6, 6.8, 6.36]

    def road(j, i):
        x, z = xs[i], zs[j]
        tone = 0.80 + 0.30 * noise(x * 0.5, z * 0.8, 5)
        wheel = math.exp(-((abs(z - 10.1) - 1.6) / 0.35) ** 2)
        edge = 1 - step(0.0, 0.9, min(z - 6.36, 13.84 - z))
        return shade(C["asphalt"], tone * (1 - 0.12 * wheel)), 0.0, 0.10 + 0.70 * edge - 0.08 * wheel
    m.grid([[(x, PAVE - 0.13 + 0.07 * (1 - ((z - 10.1) / 3.7) ** 2), z) for x in xs] for z in zs], road)
    # The square is not much of one: gravel, a strip of grass, and slabs to the doors.
    zs2 = [26, 21, 19.4, 18.6, 17.6, 16.6, 15.6, 14.6, 13.98]

    def yard(j, i):
        x, z = xs[i], zs2[j]
        lawn = step(-9.5, -8.0, x) * (1 - step(-1.5, -0.2, x)) * step(14.3, 14.9, z) * (1 - step(17.2, 17.8, z))
        colour = mix(shade(C["gravel"], 0.75 + 0.3 * noise(x, z, 8)), shade(C["grass"], 0.8 + 0.3 * noise(x * 2, z * 2, 9)), lawn)
        return colour, lawn, 0.35 + 0.3 * noise(x * 0.4, z * 0.6, 10) + 0.12 * lawn
    m.grid([[(x, PAVE + 0.012 + 0.03 * noise(x * 0.4, z * 0.4, 7), z) for x in xs] for z in zs2], yard)
    # Weeds along the wall, where nobody treads.
    for _ in range(34):
        x = m.r(-3.4, 2.9)
        if 0.8 < x < 2.0:
            continue
        tuft(m, x, PAVE, 3.78 + abs(m.rng.gauss(0, 0.035)), m.r(0.04, 0.13), m.rng, blades=4, wide=0.006)
    return m


# ---------------------------------------------------------------------- this house, from outside
def own_front():
    m = Mesh("OwnFront", 7)
    wall, plinth = C["plaster_own"], C["plinth"]
    # It begins inside the thickness of the window frame, and round the window it stands out 3 mm from the papered wall of
    # the room, which ends at x -1.85 and 0.55, y 0.72 and 2.42. In the very same plane the two took turns in being seen.
    z0, z1 = 3.600, 3.72

    def slab(x0, x1, y0, y1, colour, near=z0, far=z1, hold=0.0):
        m.box(((x0 + x1) / 2, (y0 + y1) / 2, (near + far) / 2), (x1 - x0, y1 - y0, far - near), colour, foot=0.92, bottom=True, hold=hold)
    # Round the window, x -1.85 .. 0.55, y 0.72 .. 2.42, and the door, x 0.93 .. 1.87.
    slab(-9.0, -1.847, 0.34, 6.4, wall)
    slab(-1.847, 0.547, 0.34, 0.723, wall)
    slab(-1.847, 0.547, 2.417, 6.4, wall)
    slab(0.547, 0.92, 0.34, 6.4, wall)
    slab(0.92, 1.88, 2.44, 6.4, wall)
    slab(1.88, WING + 0.2, 0.34, 6.4, wall)
    slab(-9.0, 0.92, -0.30, 0.34, plinth, far=z1 + 0.025)
    slab(1.88, WING + 0.2, -0.30, 0.34, plinth, far=z1 + 0.025)
    # A sill of sheet metal under the pane, the step to the door and the scraper beside it.
    m.box((-0.65, 0.722, 3.735), (2.46, 0.012, 0.21), C["tin"], lean=(0, 0), hold=0.35, bottom=True)
    m.box((1.40, -0.105, 3.90), (1.30, 0.13, 0.42), C["stone"], yaw=0.6, foot=0.8, hold=0.2)
    # The wing: her half goes on round the corner, and looks at our door from the side.
    end, high = 10.4, 6.4
    a, b, low, top = 6.15, 8.05, 0.62, 2.28      # her window, z and y
    d0, d1, dtop = 4.45, 5.35, 2.08              # and her door

    def side(za, zb, ya, yb, colour, dark=1.0):
        m.face([(WING, ya, za), (WING, ya, zb), (WING, yb, zb), (WING, yb, za)], [shade(colour, 0.90 * dark)] * 2 + [shade(colour, dark)] * 2)
    for za, zb, ya, yb in ((3.6, d0, 0.34, high), (d0, d1, dtop, high), (d1, a, 0.34, high), (a, b, 0.34, low), (a, b, top, high), (b, end, 0.34, high)):
        side(za, zb, ya, yb, wall, 0.96)
    for za, zb in ((3.6, d0), (d1, end)):
        side(za, zb, -0.30, 0.34, plinth)
    m.face([(WING, -0.3, end), (WING + 7, -0.3, end), (WING + 7, high, end), (WING, high, end)], shade(wall, 0.85))
    for y in (2.90, 6.15):
        m.box((WING - 0.02, y, (3.6 + end) / 2), (0.07, 0.09, end - 3.6), shade(C["white"], 0.75), bottom=True, hold=0.2)
    # Reveals, frame and sill of her window. What is behind it is GittanWindow.
    white = C["white"]
    # They stand out 4 mm from the plaster.
    for z in (a, b):
        m.box((WING + 0.068, (low + top) / 2, z), (0.144, top - low, 0.05), shade(white, 0.85))
    for y in (low, top):
        m.box((WING + 0.068, y, (a + b) / 2), (0.144, 0.05, b - a), shade(white, 0.85), bottom=True)
    m.box((WING + 0.05, (low + top) / 2, a + 1.27), (0.05, top - low, 0.045), white)
    m.box((WING - 0.045, low - 0.035, (a + b) / 2), (0.13, 0.03, b - a + 0.16), C["tin"], hold=0.4, bottom=True)
    # Her door, green once, with a pane, and a mat of rope.
    m.box((WING + 0.10, (dtop - 0.16) / 2, (d0 + d1) / 2), (0.05, dtop + 0.16, d1 - d0), C["frame_green"], foot=0.8)
    m.box((WING + 0.07, 1.42, (d0 + d1) / 2), (0.02, 0.90, 0.52), C["glass"])
    m.box((WING + 0.06, 0.95, d0 + 0.12), (0.03, 0.14, 0.04), C["brass"], bottom=True)
    m.box((WING - 0.20, -0.10, (d0 + d1) / 2), (0.42, 0.13, 1.15), C["stone"], foot=0.8, hold=0.25)
    m.box((WING - 0.62, PAVE + 0.012, (d0 + d1) / 2 + 0.05), (0.40, 0.025, 0.70), C["rope"], yaw=4)
    # Windows over it, the pipe from the roof, and her pot with what the winter left.
    for z in (4.9, 7.1, 9.2):
        window_out(m, WING - 0.02, 4.35, z, 1.00, 1.30, (-1, 0))
    m.path([(WING - 0.06, 6.3, 5.78), (WING - 0.06, 0.12, 5.76), (WING - 0.17, -0.02, 5.75)], 0.042, C["zinc"], 7)
    foot = PAVE - 0.095      # past the kerb, where the street lies lower than the pavement
    m.stick((WING - 0.30, foot, 8.52), (WING - 0.30, foot + 0.34, 8.52), 0.15, 0.20, C["tile_red"], 10)
    for _ in range(26):
        tuft(m, WING - 0.30 + m.r(-0.12, 0.12), foot + 0.34, 8.52 + m.r(-0.12, 0.12), m.r(0.10, 0.30), m.rng, blades=3, wide=0.007)
    return m


def gittan_window():
    """Yarn, on shelves, with the lamp on. Colours here are light, not paint."""
    m = Mesh("GittanWindow", 58)
    a, b, low, top, back = 6.17, 8.03, 0.64, 2.26, WING + 0.62
    glow = (0.50, 0.33, 0.17)

    def light(y, z):
        return shade(glow, 0.35 + 0.75 * math.exp(-((y - 2.15) ** 2 + (z - 7.35) ** 2) / 0.9))
    ys = [low + (top - low) * i / 8 for i in range(9)]
    zs = [a + (b - a) * i / 10 for i in range(11)]
    m.grid([[(back, y, z) for z in zs] for y in ys], lambda j, i: (light(ys[j], zs[i]), 0.0, 0.0))
    for z in (a, b):
        m.face([(WING + 0.13, low, z), (back, low, z), (back, top, z), (WING + 0.13, top, z)], [light(low, z), light(low, z), light(top, z), light(top, z)])
    m.face([(WING + 0.13, low, a), (back, low, a), (back, low, b), (WING + 0.13, low, b)], shade(glow, 0.55))
    m.face([(WING + 0.13, top, a), (back, top, a), (back, top, b), (WING + 0.13, top, b)], shade(glow, 0.30))
    yarn = [kit.srgb(h) for h in ("#D0A032", "#D0A032", "#8E3B2C", "#3F6A66", "#C9B99A", "#6E3142", "#7C7F82", "#9C6A35", "#4B5A74")]
    for shelf, (y, deep) in enumerate(((1.92, 0.22), (1.53, 0.22), (1.13, 0.24))):
        m.box((back - deep / 2, y, (a + b) / 2 + 0.01), (deep, 0.025, b - a - 0.06), shade(glow, 0.45), bottom=True)
        z = a + 0.09
        while z < b - 0.10:
            if m.rng.random() < 0.10:      # sold
                z += m.r(0.12, 0.24)
                continue
            tone = m.rng.choice(yarn)
            for _ in range(m.rng.randint(1, 3)):
                if z > b - 0.10:
                    break
                r = m.r(0.043, 0.056)
                lit = 0.45 + 0.9 * math.exp(-((y - 2.0) ** 2 + (z - 7.35) ** 2) / 0.8)
                high = m.rng.choice((1, 2, 2, 3))
                for k in range(high):
                    cy = y + 0.013 + r + k * r * 1.75
                    m.stick((back - deep + 0.02, cy, z + m.r(-0.006, 0.006)), (back - 0.02, cy, z), r, r * 0.92, shade(tone, 1.15 * lit * m.r(0.85, 1.1)), 9)
                    m.face([(back - deep + 0.021, cy + r * 0.95 * math.sin(t), z + r * 0.95 * math.cos(t)) for t in [0.785 * q for q in range(8)]], shade(tone, 0.8 * lit))
                z += r * 2.15
            z += m.r(0.0, 0.05)
    # In the window itself: a jumper on a wooden torso, a basket, and the needles in a jar.
    jumper = kit.srgb("#5E6E52")
    for y0, y1, r0, r1, tone in ((0.80, 1.02, 0.17, 0.19, jumper), (1.02, 1.30, 0.19, 0.20, jumper), (1.30, 1.42, 0.20, 0.09, kit.srgb("#B0A07A")), (1.42, 1.50, 0.055, 0.05, kit.srgb("#8A6A44"))):
        m.stick((WING + 0.33, y0, 6.52), (WING + 0.33, y1, 6.52), r0, r1, shade(tone, 0.75), 10)
    m.stick((WING + 0.32, low + 0.01, 7.72), (WING + 0.32, low + 0.20, 7.72), 0.15, 0.19, kit.srgb("#7A5A32"), 11)
    for i in range(9):
        m.stick((WING + 0.32 + m.r(-0.1, 0.1), low + 0.18, 7.72 + m.r(-0.12, 0.12)), (WING + 0.32 + m.r(-0.1, 0.1), low + 0.27 + m.r(0, 0.05), 7.72 + m.r(-0.12, 0.12)), 0.05, 0.045, yarn[(i * 4) % 9], 7)
    return m


# ------------------------------------------------------------------- across the square
def across(m, lit):
    x0, x1, eave = -10.5, 11.5, 6.55
    wall, plinth = C["plaster_across"], C["plinth"]
    z = ACROSS
    xs = [lerp(x0, x1, i / 22) for i in range(23)]
    ys = [0.30, 1.0, 2.0, 3.0, 3.35, 4.4, 5.6, eave]

    def paint(j, i):
        x, y = xs[i], ys[j]
        # Rain has run from the sills, and under the eave the plaster is as new.
        streak = 0.82 + 0.24 * noise(x * 1.7, y * 0.25, 31) + 0.05 * step(5.4, 6.4, y) - 0.10 * (1 - step(0.3, 1.0, y))
        return shade(wall, streak), 0.0, 0.0
    m.grid([[(x, y, z) for x in xs] for y in ys], paint, smooth=False)
    m.box(((x0 + x1) / 2, 0.06, z - 0.03), (x1 - x0 + 0.06, 0.50, 0.12), plinth, foot=0.7)
    m.box(((x0 + x1) / 2, 3.18, z - 0.03), (x1 - x0, 0.10, 0.09), shade(wall, 1.12), hold=0.2, bottom=True)
    m.box(((x0 + x1) / 2, eave + 0.04, z - 0.18), (x1 - x0 + 0.5, 0.16, 0.42), shade(C["white"], 0.75), bottom=True, hold=0.2)
    m.stick((x0 - 0.3, eave + 0.02, z - 0.42), (x1 + 0.3, eave - 0.05, z - 0.42), 0.065, 0.065, C["zinc"], 7)
    rows = []
    for j in range(5):
        f = j / 4
        rows.append([(lerp(x0 - 0.25, x1 + 0.25, i / 26), eave + 0.12 + 2.3 * f + 0.02 * noise(i, j, 41), z - 0.40 + 3.6 * f) for i in range(27)])
    m.grid(rows, lambda j, i: (shade(C["tile_red"], 0.62 + 0.35 * noise(i * 1.3, j * 2, 42)), 0.0, 0.55 + 0.25 * noise(i * 0.4, j, 43)), smooth=False)
    m.face([(x0, 0.0, z), (x0, 0.0, z + 7.2), (x0, eave, z + 7.2), (x0, eave + 2.35, z + 3.6), (x0, eave, z)], shade(wall, 0.78))
    for x, w in ((-6.4, 0.75), (4.9, 1.05)):
        m.box((x, eave + 2.3, z + 2.6), (w, 1.5, 0.6), C["brick"], foot=0.9, hold=0.4)
    for x in (x0 + 0.22, 3.55, x1 - 0.20):
        m.path([(x, eave - 0.05, z - 0.40), (x, eave - 0.45, z - 0.10), (x, 0.18, z - 0.10), (x + 0.05, 0.02, z - 0.24)], 0.05, C["zinc"], 6)

    # Upstairs, seven windows of three widths. Somebody is home behind one, and the television is on.
    for x, w in ((-9.2, 1.0), (-7.1, 1.45), (-4.7, 1.45), (-2.2, 1.0), (0.35, 1.45), (2.45, 0.65), (5.0, 1.45), (7.4, 1.45), (9.9, 1.0)):
        on = x in (-4.7, 7.4)
        window_out(m, x, 4.55, z, w, 1.30, (0, -1), cross_bar=False, lit=on)
        if on:
            warm = (0.46, 0.27, 0.12) if x < 0 else (0.13, 0.20, 0.30)
            hx, hy = w / 2, 0.65
            lit.grid([[(x - hx + 2 * hx * i / 6, 4.55 - hy + 2 * hy * j / 4, z - 0.012) for i in range(7)] for j in range(5)],
                     lambda j, i, warm=warm: (shade(warm, 0.55 + 0.30 * j / 4 + 0.25 * math.exp(-((i - 2.2) / 1.6) ** 2)), 0.0, 0.0))
            for u0, u1 in ((-hx, -hx + 0.20), (hx - 0.26, hx)):
                lit.face([(x + u0, 3.90, z - 0.020), (x + u1, 3.90, z - 0.020), (x + u1, 5.20, z - 0.020), (x + u0, 5.20, z - 0.020)], shade(warm, 0.40))
    # Flower boxes on one of them, and a rug over another.
    m.box((0.35, 3.78, z - 0.20), (1.30, 0.18, 0.22), C["wood_old"], bottom=True)
    for _ in range(40):
        tuft(m, 0.35 + m.r(-0.6, 0.6), 3.86, z - 0.20 + m.r(-0.07, 0.07), m.r(0.10, 0.26), m.rng, blades=3, wide=0.012)
    # The street floor. A closed shop with its awning in, a door to the stairs, and a window with the blind down.
    for x, w in ((-6.9, 3.1), (-2.75, 2.2)):
        m.box((x, 1.62, z - 0.02), (w, 1.75, 0.05), C["glass"])
        m.box((x, 0.70, z - 0.07), (w + 0.16, 0.05, 0.16), C["tin"], bottom=True, hold=0.4)
        for u in (-w / 2, w / 2, w * 0.16):
            m.box((x + u, 1.62, z - 0.05), (0.075, 1.80, 0.06), C["teak"])
        for y in (0.745, 2.515):
            m.box((x, y, z - 0.05), (w + 0.07, 0.075, 0.06), C["teak"], bottom=True)
        # Something pale in there: a counter, and boxes nobody has fetched.
        m.box((x - w * 0.15, 1.00, z - 0.047), (w * 0.45, 0.46, 0.002), shade(C["curtain"], 0.22))
        m.box((x + w * 0.33, 1.15, z - 0.047), (w * 0.12, 0.74, 0.002), shade(C["curtain"], 0.15))
    m.box((-6.9, 2.72, z - 0.13), (3.4, 0.20, 0.24), C["awning"], bottom=True, hold=0.3)
    m.stick((-8.55, 2.72, z - 0.25), (-5.25, 2.71, z - 0.25), 0.075, 0.075, shade(C["awning"], 0.8), 7)
    m.box((-0.45, 1.16, z - 0.03), (1.05, 2.10, 0.06), C["teak"], foot=0.8)
    m.box((-0.45, 1.55, z - 0.07), (0.60, 1.00, 0.02), C["glass"])
    m.box((-0.45, 0.02, z - 0.35), (1.50, 0.26, 0.70), C["stone"], foot=0.7, hold=0.3)
    m.box((0.32, 1.60, z - 0.04), (0.20, 0.30, 0.06), C["zinc"], bottom=True)
    m.box((2.00, 1.62, z - 0.02), (2.0, 1.50, 0.05), shade(C["blind"], 0.55))
    for k in range(9):
        m.box((2.00, 0.95 + 0.165 * k, z - 0.047), (1.96, 0.012, 0.004), shade(C["blind"], 0.35))
    window_out(m, 2.00, 1.62, z - 0.02, 2.0, 1.50, (0, -1), cross_bar=False, lit=True)
    window_out(m, 5.6, 1.62, z, 1.45, 1.50, (0, -1), cross_bar=False)
    window_out(m, 8.5, 1.62, z, 1.45, 1.50, (0, -1), cross_bar=False)
    # The houses on both sides, further back or lower, so that the evening sun has a gap to come through.
    m.box((18.5, 3.6, z + 5.0), (13.0, 7.6, 9.0), C["plaster_right"], foot=0.85, hold=0.6)
    for x in (13.4, 15.6, 17.8):
        for y in (1.9, 4.9):
            window_out(m, x, y, z + 0.48, 1.0, 1.35, (0, -1))
    far_house(m, -19.5, 30.0, 6, 9.5, 7.5, "wood")
    far_house(m, -29.0, 24.0, -12, 10.0, 7.0, "red")
    tree_line(m, (0.0, 3.0), -0.3, [(38 + 3.1 * k + 1.3 * math.sin(k * 2.3), 48 + 9 * noise(k, 0.5, 71), 9 + 6 * noise(k, 3.5, 72), "spruce" if k % 4 else "pine") for k in range(15)], 9)


def square():
    m, lit, glass, leaves = Mesh("Square", 64), Mesh("SquareWindows", 65), Mesh("SquareLampGlass", 66), Mesh("Leaves", 67)
    across(m, lit)
    # The lamp on our side. It leans, since a lorry in 1994.
    m.stick((-3.05, PAVE - 0.1, 5.95), (-3.00, 4.45, 5.99), 0.062, 0.042, shade(C["frame_green"], 0.9), 8)
    m.stick((-3.05, PAVE - 0.05, 5.95), (-3.05, PAVE + 0.55, 5.95), 0.095, 0.085, shade(C["frame_green"], 0.8), 8)
    m.path([(-3.00, 4.42, 5.99), (-3.00, 4.72, 6.12), (-3.00, 4.80, 6.50)], 0.026, shade(C["frame_green"], 0.9), 6)
    m.stick((-3.00, 4.83, 6.66), (-3.00, 4.68, 6.66), 0.06, 0.24, C["frame_green"], 12)
    glass.stick((-3.00, 4.68, 6.66), (-3.00, 4.56, 6.66), 0.15, 0.09, (1, 1, 1), 12)
    glass.face([(-3.00 + 0.09 * math.cos(t), 4.56, 6.66 + 0.09 * math.sin(t)) for t in [0.5236 * q for q in range(12)]], (1, 1, 1))
    # A bin on its post, with yesterday's bag, and the sign that says what day not to park.
    m.stick((-1.95, PAVE, 6.05), (-1.95, 0.92, 6.05), 0.028, 0.028, C["zinc"], 6)
    m.stick((-1.95, 0.28, 5.88), (-1.94, 0.80, 5.87), 0.135, 0.155, C["bin"], 10)
    m.stick((-1.94, 0.76, 5.87), (-1.94, 0.83, 5.87), 0.165, 0.162, shade(C["white"], 0.75), 10)
    m.stick((-4.75, PAVE - 0.1, 6.15), (-4.72, 2.35, 6.15), 0.03, 0.03, C["zinc"], 6)
    m.box((-4.72, 2.15, 6.12), (0.42, 0.42, 0.015), kit.srgb("#3A5478"), yaw=-8, bottom=True)
    m.box((-4.72, 1.80, 6.12), (0.40, 0.20, 0.015), C["white"], yaw=-8, bottom=True)
    # The tree on the grass, the bench under it, and a box for the grit that is never empty.
    bare_tree(m, (-5.2, PAVE - 0.05, 16.0), (0.05, 1.0, 0.02), 1.75, 0.13, 5, 11, least=0.010)
    rng = random.Random(23)
    centres = [(-5.2, 4.7, 16.0, 1.7), (-6.4, 4.2, 15.6, 1.2), (-3.9, 4.4, 16.3, 1.25), (-5.0, 5.9, 16.2, 1.2), (-5.7, 3.5, 16.9, 1.0), (-4.4, 3.6, 15.2, 0.9)]
    for _ in range(2600):
        cx, cy, cz, r = rng.choice(centres)
        a, u, far = rng.uniform(0, 6.283), rng.uniform(-1, 1), r * rng.uniform(0.35, 1.0) ** 0.5
        s = math.sqrt(1 - u * u)
        p = (cx + far * s * math.cos(a), cy + far * u * 0.85, cz + far * s * math.sin(a))
        leaf(leaves, p, rng.uniform(0.07, 0.13), rng, 0.55 + 0.6 * (u * 0.5 + 0.5))
    for z, y in ((15.10, 0.28), (15.22, 0.29), (15.34, 0.28), (15.46, 0.55)):
        m.box((-2.7, y, z), (1.75, 0.035 if y < 0.5 else 0.11, 0.10 if y < 0.5 else 0.03), C["wood_old"], yaw=1.5, bottom=True, hold=0.4)
    m.box((-2.7, 0.68, 15.49), (1.75, 0.11, 0.03), C["wood_old"], yaw=1.5, bottom=True, hold=0.4)
    for x in (-3.4, -2.0):
        m.box((x, 0.08, 15.28), (0.07, 0.42, 0.40), C["stone"], foot=0.7)
        m.box((x, 0.45, 15.50), (0.05, 0.60, 0.05), C["zinc"])
    m.box((-0.6, 0.16, 14.55), (0.95, 0.60, 0.60), shade(C["ochre"], 0.95), yaw=-5, foot=0.7)
    m.box((-0.6, 0.49, 14.55), (1.00, 0.07, 0.66), shade(C["ochre"], 1.1), yaw=-5, bottom=True, hold=0.6)
    save([(ground(), "Outside"), (m, "Outside"), (own_front(), "Outside"), (leaves, "Outside"), (gittan_window(), "OutsideLit"), (lit, "OutsideLit"), (glass, "OutsideLamp")],
         "OutsideSquare", os.path.join(OUT, "outside_square.glb"))


# --------------------------------------------------------------------------- the bicycle
def bicycle():
    m = Mesh("Bicycle", 5)
    green, chrome, black = C["frame_green"], C["chrome"], C["rubber"]
    r, back, front = 0.340, -0.535, 0.560

    def wheel(x, turn=0.0):
        c, s = math.cos(turn), math.sin(turn)

        def at(a, rad, z=0.0):
            return (x + rad * math.cos(a) * c + z * s, 0.0 + r + 0.012 + rad * math.sin(a), rad * math.cos(a) * -s + z * c)
        ring = [at(6.2832 * k / 32, r) for k in range(33)]
        m.path(ring, 0.0175, black, 6)
        m.path([at(6.2832 * k / 32, r - 0.022) for k in range(33)], 0.0075, chrome, 4)
        for k in range(20):
            a = 6.2832 * k / 20
            m.stick(at(a + 0.25 * (-1) ** k, 0.018, 0.03 * (-1) ** (k // 2)), at(a, r - 0.022), 0.0014, 0.0014, chrome, 3)
        m.stick(at(0, 0, -0.045), at(0, 0, 0.045), 0.020, 0.020, chrome, 8)
        # The mudguard: paint, with a stay on each side.
        lo, hi = (0.35, 3.05) if x > 0 else (-0.15, 3.35)
        rows = [[at(lerp(lo, hi, k / 16), r + 0.040 + (0.010 if abs(z) < 0.01 else 0.0), z) for z in (-0.026, 0.0, 0.026)] for k in range(17)]
        m.grid(rows, lambda j, i: (shade(green, 1.0 if i == 1 else 0.8), 0.0, 0.3))
        for z in (-0.03, 0.03):
            m.stick(at(0, 0.0, z * 1.5), at(hi - 0.1, r + 0.040, z * 0.8), 0.003, 0.003, chrome, 3)
    wheel(back)
    wheel(front, -0.22)
    hub = r + 0.012
    crank, seat, head_low, head = (-0.065, 0.285, 0.0), (-0.235, 0.745, 0.0), (0.405, 0.640, 0.0), (0.355, 0.850, 0.0)
    m.path([head_low, (0.10, 0.36, 0.0), crank], 0.0165, green, 8)
    m.path([add(head, (0.012, -0.05, 0)), (0.14, 0.50, 0.0), (-0.145, 0.455, 0.0)], 0.0140, green, 8)
    m.stick(crank, seat, 0.0155, 0.0145, green, 8)
    m.stick(head_low, head, 0.0190, 0.0190, green, 8)
    for z in (-0.050, 0.050):
        m.stick(add(crank, (0, 0, z * 0.5)), (back, hub, z), 0.0095, 0.008, green, 6)
        m.stick(add(seat, (0.01, -0.06, z * 0.3)), (back, hub, z), 0.0075, 0.007, green, 6)
        m.path([add(head_low, (0.01, -0.02, z * 0.7)), (0.455, 0.52, z), (front, hub, z)], 0.0105, green, 6)
    # Saddle on two springs, worn to the leather, with a plastic bag over it since the autumn.
    m.stick(seat, (-0.262, 0.868, 0.0), 0.0120, 0.0120, chrome, 7)
    # The wire that carries it: from the springs through the clamp on the post and up into the nose.
    for z in (-1, 1):
        m.path([(-0.330, 0.848, 0.0385 * z), (-0.262, 0.858, 0.014 * z), (-0.155, 0.898, 0.006 * z)], 0.0045, chrome, 5)
    # Seen from above through the window, so it needs a skirt, a round back and a light seam: a flat brown sheet looked like torn paper.
    rows = []
    for x, wide, top, skirt in ((-0.415, 0.030, 0.915, 0.012), (-0.405, 0.072, 0.924, 0.030), (-0.375, 0.098, 0.934, 0.046), (-0.330, 0.096, 0.934, 0.050),
                                (-0.280, 0.070, 0.928, 0.048), (-0.230, 0.040, 0.922, 0.044), (-0.170, 0.025, 0.918, 0.040), (-0.125, 0.019, 0.912, 0.032), (-0.112, 0.008, 0.902, 0.014)):
        rows.append([(x, top - 0.012 - skirt, -wide * 0.90), (x, top - 0.012, -wide), (x, top - 0.004, -wide * 0.86), (x, top, -wide * 0.35), (x, top, wide * 0.35),
                     (x, top - 0.004, wide * 0.86), (x, top - 0.012, wide), (x, top - 0.012 - skirt, wide * 0.90)])
    m.grid(rows, lambda j, i: (C["seam"] if i in (1, 5) else C["saddle"], 0.0, 0.45))
    for z in (-0.055, 0.055):
        m.stick((-0.362, 0.899, z), (-0.330, 0.845, z * 0.7), 0.012, 0.012, chrome, 6)
    # Handlebars turned to the left, as the front wheel is. Grips, a bell, and the lamp.
    stem = (0.335, 0.980, 0.0)
    m.stick(head, stem, 0.0110, 0.0110, chrome, 7)
    m.stick(add(head, (0.0, -0.004, 0.0)), add(head, (-0.003, 0.020, 0.0)), 0.0215, 0.0112, chrome, 8)
    for z in (-1, 1):
        lead = 0.045 * z
        m.path([stem, (0.370 + lead, 1.030, 0.130 * z), (0.330 + lead, 1.060, 0.235 * z), (0.200 + lead, 1.045, 0.285 * z)], 0.0110, chrome, 7)
        m.stick((0.235 + lead, 1.050, 0.275 * z), (0.115 + lead, 1.030, 0.300 * z), 0.0165, 0.0165, black, 7)
    m.stick((0.400, 1.046, 0.170), (0.400, 1.081, 0.170), 0.026, 0.020, chrome, 9)
    # The lamp sits on the mudguard, before the basket, and looks where the wheel does.
    m.stick((0.728, 0.690, 0.037), (0.735, 0.730, 0.039), 0.008, 0.008, chrome, 5)
    m.stick((0.705, 0.738, 0.033), (0.775, 0.742, 0.048), 0.026, 0.033, black, 9)
    # Wicker in front, and a rack behind with its spring clip.
    for k in range(5):
        y = 0.80 + 0.055 * k
        w = 0.115 + 0.011 * k
        cx, cz = 0.590, 0.015
        ring = [(cx + 0.72 * w * math.cos(a) * (1.15 if abs(math.cos(a)) > 0.7 else 1.0), y, cz + 1.28 * w * math.sin(a)) for a in [6.2832 * q / 16 for q in range(17)]]
        m.path(ring, 0.0085 if k < 4 else 0.013, C["basket"], 4)
    for q in range(16):
        a = 6.2832 * q / 16
        m.stick((0.590 + 0.083 * math.cos(a), 0.80, 0.015 + 0.147 * math.sin(a)), (0.590 + 0.115 * math.cos(a), 1.02, 0.015 + 0.204 * math.sin(a)), 0.005, 0.005, shade(C["basket"], 0.8), 3)
    m.face([(0.590 + 0.083 * math.cos(6.2832 * q / 16), 0.802, 0.015 + 0.147 * math.sin(6.2832 * q / 16)) for q in range(16)], shade(C["basket"], 0.6))
    # It hangs from the handlebars by two wires, and a third holds it off the frame.
    m.stick((0.367, 1.000, 0.052), (0.468, 1.018, 0.052), 0.0045, 0.0045, chrome, 4)
    m.stick((0.331, 1.000, -0.052), (0.472, 1.018, -0.052), 0.0045, 0.0045, chrome, 4)
    m.stick((0.385, 0.725, 0.0), (0.512, 0.802, 0.010), 0.0060, 0.0060, chrome, 4)
    for z in (-0.055, 0.0, 0.055):
        m.stick((-0.290, 0.735, z), (-0.690, 0.742, z), 0.0050, 0.0050, chrome, 4)
    for x in (-0.31, -0.50, -0.685):
        m.stick((x, 0.738, -0.058), (x, 0.738, 0.058), 0.0050, 0.0050, chrome, 4)
    for z in (-0.056, 0.056):
        m.stick((-0.600, 0.738, z), (back, hub, z), 0.0045, 0.0045, chrome, 4)
    m.box((-0.755, 0.560, 0.0), (0.020, 0.055, 0.045), kit.srgb("#7A1F18"), bottom=True)
    # The chain in its case, cranks, pedals, and a lock round the back wheel.
    m.grid([[(crank[0] + 0.10, 0.285, 0.050), (back - 0.045, hub, 0.050)], [(crank[0] + 0.055, 0.385, 0.052), (back, hub + 0.055, 0.052)]], lambda j, i: (shade(green, 0.9), 0.0, 0.0), smooth=False)
    m.stick((crank[0], crank[1], 0.050), (crank[0], crank[1], 0.060), 0.100, 0.100, shade(green, 0.9), 14)
    m.face([(crank[0] + 0.1 * math.cos(6.2832 * q / 14), crank[1] + 0.1 * math.sin(6.2832 * q / 14), 0.060) for q in range(14)], shade(green, 0.95))
    m.stick((crank[0], crank[1], -0.034), (crank[0], crank[1], 0.034), 0.0215, 0.0215, green, 10)
    m.stick((crank[0], crank[1], -0.080), (crank[0], crank[1], 0.080), 0.0085, 0.0085, chrome, 6)
    for z, way in ((0.075, 1), (-0.075, -1)):
        px, py = crank[0] + 0.150 * way, crank[1] - 0.075 * way
        m.stick((crank[0], crank[1], z), (px, py, z * 1.1), 0.009, 0.008, chrome, 5)
        m.box((px, py, z * 1.1 + 0.055 * way), (0.085, 0.022, 0.085), black, yaw=4, bottom=True)
    m.path([(back + 0.02, hub + 0.20, -0.055), (back - 0.03, hub + 0.23, -0.06), (back - 0.05, hub + 0.20, 0.0), (back - 0.03, hub + 0.17, 0.055), (back + 0.02, hub + 0.20, 0.05)], 0.0065, black, 5)
    # The stand is up: it leans on the house.
    m.stick((-0.165, 0.297, -0.036), (-0.47, 0.215, -0.055), 0.0070, 0.0070, chrome, 5)
    save([(m, "Outside")], "Bicycle", os.path.join(OUT, "bicycle.glb"))


square()
bicycle()
