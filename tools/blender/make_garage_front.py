"""The garage seen from the drive, with the family's house beside it. The night the power is out
is the only time anybody stands out there and turns round.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_garage_front.py

garage_front.glb  The gable over the door, the roof, the downpipe, the lamp and the number on the
                  wall, the house to the east with its dark windows, and the low fence along the
                  west side of the drive. Objects: GarageFront, DriveFence (what the torch throws
                  the shadow of). The block walls themselves are the room's own.

Written in room coordinates and placed at the origin, like outside_street.glb. See outside_kit.py.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from outside_kit import C, Mesh, bare_tree, lerp, save, shade, spruce, tuft, window_out  # noqa: E402

OUT = kit.out_dir(sys.argv)
FRONT = 3.20       # the outer face of the block wall
EAVE, RIDGE = 2.52, 3.62
HOUSE_X, HOUSE_Z = 2.02, 1.35


def roof(m, x0, x1, z0, z1, eave, ridge, thick=0.09):
    """A saddle roof whose gable faces the drive. x0 and x1 are the edges of the eaves."""
    mid = (x0 + x1) / 2
    for side, edge in ((-1, x0), (1, x1)):
        top = [(mid, ridge + thick, z1), (mid, ridge + thick, z0), (edge, eave + thick, z0), (edge, eave + thick, z1)]
        under = [(p[0], p[1] - thick, p[2]) for p in top]
        m.face(top, C["tile"], 0.55)
        m.face(under, shade(C["wood_old"], 0.5))
        # Rows of tiles, seen from the side as steps.
        for k in range(1, 9):
            t = k / 9
            x, y = lerp(mid, edge, t), lerp(ridge, eave, t) + thick
            m.face([(x, y + 0.022, z1), (x, y + 0.022, z0), (x + side * 0.03, y - 0.016, z0), (x + side * 0.03, y - 0.016, z1)], shade(C["tile"], 0.6))
        # The bargeboard, white once.
        for z in (z1,):
            m.face([(mid, ridge + thick + 0.03, z + 0.012), (edge, eave + thick + 0.03, z + 0.012), (edge, eave - 0.09, z + 0.012), (mid, ridge - 0.09, z + 0.012)],
                   shade(C["white"], 0.78))


def garage(m):
    # Boards in the gable, standing, over the blocks. They were red before the house was.
    x = -2.0
    while x < 2.0:
        wide = min(m.r(0.118, 0.142), 2.0 - x)
        mid = x + wide / 2
        high = EAVE + (RIDGE - EAVE) * (1 - abs(mid) / 2.0)
        m.box((mid, (2.36 + high) / 2, FRONT + 0.016), (wide - 0.008, high - 2.36, 0.022), shade(C["red_old"], m.r(0.72, 1.05)), foot=0.75, bottom=True)
        x += wide
    m.box((0, 2.345, FRONT + 0.030), (4.02, 0.055, 0.06), shade(C["white"], 0.7), bottom=True)      # the drip board
    # A frame round the door, with the paint gone at the foot.
    for side in (-1, 1):
        m.box((side * 1.255, 1.0, FRONT + 0.012), (0.110, 2.05, 0.026), shade(C["white"], 0.72), foot=0.45)
    m.box((0, 2.075, FRONT + 0.012), (2.62, 0.115, 0.026), shade(C["white"], 0.72), bottom=True)
    roof(m, -2.32, 2.32, -3.6, FRONT + 0.34, EAVE - 0.12, RIDGE + 0.02)
    # Gutter and downpipe on the garden side. The foot was knocked off by the plough.
    m.path([(-2.36, EAVE - 0.08, FRONT + 0.34), (-2.36, EAVE - 0.11, -3.5)], 0.055, C["zinc"], 6)
    m.path([(-2.36, EAVE - 0.10, FRONT + 0.12), (-2.10, EAVE - 0.34, FRONT + 0.075), (-2.05, 1.2, FRONT + 0.07), (-2.05, 0.34, FRONT + 0.07)], 0.036, C["zinc"], 7)
    for y in (0.9, 1.9):
        m.box((-2.05, y, FRONT + 0.05), (0.10, 0.022, 0.09), shade(C["zinc"], 0.7), bottom=True)
    # The lamp over the door's right side: a tin shade on a bent pipe. Out, like all the others.
    m.path([(1.52, 2.17, FRONT), (1.52, 2.24, FRONT + 0.10), (1.52, 2.23, FRONT + 0.19)], 0.011, C["rubber"], 6)
    m.stick((1.52, 2.13, FRONT + 0.19), (1.52, 2.23, FRONT + 0.19), 0.115, 0.032, C["door"], 12)
    m.stick((1.52, 2.085, FRONT + 0.19), (1.52, 2.15, FRONT + 0.19), 0.028, 0.024, shade(C["curtain"], 1.1), 8)
    # Number 14: a plate of enamel, one screw left, so it hangs.
    px, py, pz = 1.54, 1.62, FRONT + 0.012
    m.box((px, py, pz), (0.19, 0.145, 0.010), shade(C["white"], 1.0), bottom=True)
    ink = C["rubber"]
    m.box((px - 0.040, py, pz + 0.006), (0.014, 0.090, 0.004), ink, bottom=True)
    m.box((px + 0.010, py + 0.022, pz + 0.006), (0.013, 0.050, 0.004), ink, bottom=True)
    m.box((px + 0.034, py + 0.001, pz + 0.006), (0.060, 0.013, 0.004), ink, bottom=True)
    m.box((px + 0.045, py, pz + 0.006), (0.014, 0.090, 0.004), ink, bottom=True)


def house(m):
    """The family's: yellow boards from the fifties, asleep. Its corner is a step back from the garage."""
    x0, x1, z1, eave = HOUSE_X, 11.6, HOUSE_Z, 3.35
    m.box(((x0 + x1) / 2, 0.16, z1 - 3.4), (x1 - x0, 0.55, 6.9), shade(C["stone"], 0.7), foot=0.7)
    x = x0
    while x < x1:
        wide = m.r(0.17, 0.21)
        tone = shade(C["ochre"], m.r(0.84, 1.08))
        m.box((x + wide / 2, (0.42 + eave) / 2, z1 + 0.012), (wide - 0.006, eave - 0.42, 0.024), tone, foot=0.8)
        m.box((x, (0.42 + eave) / 2, z1 + 0.034), (0.040, eave - 0.42, 0.022), shade(tone, 0.9), foot=0.8)
        x += wide
    m.box((x0 + 0.03, 1.85, z1 + 0.04), (0.12, 3.0, 0.07), shade(C["white"], 0.75), foot=0.8)
    window_out(m, 4.35, 1.72, z1 + 0.036, 1.30, 1.20, (0, 1))
    window_out(m, 8.70, 1.72, z1 + 0.036, 1.30, 1.20, (0, 1))
    # The front door, two steps up, and a mat nobody took in.
    m.box((6.55, 1.45, z1 + 0.05), (0.98, 2.10, 0.06), C["door"], bottom=True)
    for side in (-1, 1):
        m.box((6.55 + side * 0.55, 1.47, z1 + 0.05), (0.10, 2.16, 0.08), shade(C["white"], 0.75))
    m.box((6.55, 2.58, z1 + 0.05), (1.22, 0.11, 0.08), shade(C["white"], 0.75), bottom=True)
    m.box((6.55, 1.95, z1 + 0.085), (0.34, 0.50, 0.010), C["glass"])
    m.box((6.55, 0.13, z1 + 0.62), (1.70, 0.26, 1.15), shade(C["stone"], 0.85), foot=0.6, hold=0.2)
    m.box((6.55, 0.04, z1 + 1.35), (1.50, 0.14, 0.36), shade(C["stone"], 0.8), foot=0.6, hold=0.2)
    m.box((6.52, 0.268, z1 + 0.40), (0.62, 0.016, 0.40), C["brown"], yaw=4)
    m.path([(5.76, 0.25, z1 + 1.10), (5.76, 1.12, z1 + 1.10), (5.76, 1.18, z1 + 0.05)], 0.016, C["rubber"], 6)
    # The long side of the roof is toward the drive.
    low, top = (eave + 0.02, z1 + 0.52), (6.35, z1 - 3.4)
    m.face([(x0 - 0.45, low[0], low[1]), (x1 + 0.45, low[0], low[1]), (x1 + 0.45, top[0], top[1]), (x0 - 0.45, top[0], top[1])], C["tile_red"], 0.5)
    for k in range(1, 15):
        t = k / 15
        y, z = lerp(low[0], top[0], t), lerp(low[1], top[1], t)
        m.face([(x0 - 0.45, y - 0.012, z + 0.035), (x1 + 0.45, y - 0.012, z + 0.035), (x1 + 0.45, y + 0.026, z), (x0 - 0.45, y + 0.026, z)], shade(C["tile_red"], 0.55))
    m.face([(x0 - 0.45, low[0] - 0.01, low[1]), (x1 + 0.45, low[0] - 0.01, low[1]), (x1 + 0.45, eave - 0.02, z1), (x0 - 0.45, eave - 0.02, z1)], shade(C["white"], 0.45))
    m.path([(x0 - 0.45, low[0] - 0.02, low[1] + 0.05), (x1 + 0.45, low[0] - 0.05, low[1] + 0.05)], 0.06, C["zinc"], 6)
    m.face([(x0 + 0.01, 0.4, z1), (x0 + 0.01, eave, z1), (x0 + 0.01, top[0], top[1]), (x0 + 0.01, 0.4, top[1])], shade(C["ochre"], 0.7))
    m.box((8.1, 6.4, z1 - 3.2), (0.7, 1.4, 0.6), C["brick"], hold=0.4)
    # What lies along the wall: gravel to the kitchen window, and a rose bush in a sack.
    m.face([(x0, -0.03, 3.3), (x1 + 6, -0.03, 3.3), (x1 + 6, 0.02, z1 - 0.1), (x0, 0.02, z1 - 0.1)], shade(C["gravel"], 0.55))
    m.stick((3.0, -0.05, 1.75), (3.05, 0.72, 1.78), 0.20, 0.10, C["rope"], 8)
    m.stick((3.05, 0.70, 1.78), (3.06, 0.86, 1.77), 0.05, 0.13, shade(C["rope"], 0.8), 8)


def fence(m):
    """Along the west side of the drive, knee high: posts and two rails, one of them mended."""
    z, k = 3.75, 0
    posts = []
    while z < 15.0:
        x = -2.30 + m.r(-0.025, 0.025) - 0.45 * max(0.0, z - 13.6)
        posts.append((x, z))
        lean = (m.r(-0.03, 0.03), m.r(-0.02, 0.02))
        m.box((x, 0.32, z), (0.085, 0.84, 0.085), shade(C["wood_old"], m.r(0.75, 1.0)), yaw=m.r(-4, 4), lean=lean, foot=0.6, hold=0.25)
        z += m.r(1.52, 1.66)
        k += 1
    for i, ((ax, az), (bx, bz)) in enumerate(zip(posts[:-1], posts[1:])):
        for y in (0.34, 0.62):
            sag = m.r(-0.02, 0.02)
            new = i == 4 and y > 0.5
            colour = C["log"] if new else shade(C["wood_old"], m.r(0.8, 1.05))
            a, b = (ax + 0.055, y + sag, az - 0.05), (bx + 0.055, y + m.r(-0.02, 0.02), bz + 0.05)
            t = 0.045
            m.face([(a[0], a[1] - t, a[2]), (b[0], b[1] - t, b[2]), (b[0], b[1] + t, b[2]), (a[0], a[1] + t, a[2])], colour)
            m.face([(a[0], a[1] + t, a[2]), (b[0], b[1] + t, b[2]), (b[0] - 0.024, b[1] + t, b[2]), (a[0] - 0.024, a[1] + t, a[2])], shade(colour, 1.15), 0.2)
            m.face([(a[0] - 0.024, a[1] - t, a[2]), (b[0] - 0.024, b[1] - t, b[2]), (b[0] - 0.024, b[1] + t, b[2]), (a[0] - 0.024, a[1] + t, a[2])], shade(colour, 0.8))


def garden_gate(m):
    """Between the drive and the family's front door: low, white, shut, with a hedge to come."""
    white = shade(C["white"], 0.75)
    for z in (2.62, 3.66, 5.02):
        m.box((3.62, 0.50, z), (0.09, 1.14, 0.09), white, foot=0.6, hold=0.2)
        m.box((3.62, 1.09, z), (0.12, 0.04, 0.12), shade(white, 0.9), hold=0.3, bottom=True)
    for z0, z1 in ((1.42, 2.58), (2.68, 3.61), (3.72, 4.97)):
        gate = z0 == 2.68
        for y in (0.30, 0.78):
            m.box((3.62, y, (z0 + z1) / 2), (0.035, 0.07, z1 - z0), white, bottom=True)
        z = z0 + 0.07
        while z < z1 - 0.03:
            m.box((3.585, 0.53 if not gate else 0.56, z), (0.022, 0.84 + m.r(-0.02, 0.02), 0.062), shade(white, m.r(0.9, 1.08)), foot=0.6, bottom=True)
            z += m.r(0.118, 0.134)


m, near = Mesh("GarageFront", 1958), Mesh("DriveFence", 1981)
garage(m)
house(m)
fence(near)
garden_gate(near)
# Behind the roofs, so that they stand against something darker than the sky.
spruce(m, -4.6, 0.0, -9.5, 8.8, 2.0, 71, 0.93)
spruce(m, 1.2, 0.0, -11.5, 10.2, 2.2, 72, 0.92)
bare_tree(m, (6.0, 0.0, -9.0), (0.04, 1.0, -0.05), 1.9, 0.13, 5, 73, least=0.012, leaves=9, leaf_size=0.085)
for _ in range(36):
    z = near.r(3.5, 14.6)
    tuft(near, -2.34 + near.r(-0.08, 0.10) - 0.45 * max(0.0, z - 13.6), -0.04, z, near.r(0.10, 0.28), near.rng, blades=5)
save([(m, "Outside"), (near, "Outside")], "GarageFront", os.path.join(OUT, "garage_front.glb"))
