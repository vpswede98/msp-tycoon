"""What is round the rooms of Dygnsdata AB: the yard behind the house, the street in front of it, and somebody's trailer.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_outside_auction.py

auction_yard.glb     In the coordinates of tools/godot/build_auction.gd: the wall to the yard ends at z = 3.80, the floor
                     inside is y = 0 and the asphalt 0.17 lower. Objects: AuctionYardGround (AucAsphalt),
                     AuctionFacade (AucBrick) and AuctionYard: the dock, the fence, the skip, the houses, the birches.
auction_street.glb   North of the windows: grass, a pavement, a road, the joiner's works across it, and the town behind.
auction_trailer.glb  The trailer of whoever bought the chairs. Origin on the ground under the middle of the bed, the
                     drawbar at -Y. Marker: Bed, on its floor. Its materials are written by make_auction.py.
See outside_kit.py for how the colours, the grass and the snow are stored.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from outside_kit import C, Mesh, add, bare_tree, far_house, mix, noise, save, shade, step, tree_line, tuft, window_out  # noqa: E402

OUT = kit.out_dir(sys.argv)
C.update({name: kit.srgb(value) for name, value in {
    "concrete": "#8B8980", "plinth": "#7B776C", "brick_old": "#5E4032", "sheet": "#7D857F", "sheet_brown": "#4C3A30", "rolldoor": "#8F9489", "frame": "#B9B5A4",
    "skip": "#3F5646", "skip_rust": "#6E452C", "carpet": "#4C5A5E", "board": "#A48F6C", "paint_white": "#B9B7AC", "paint_yellow": "#B39A45", "tyre": "#1B1B1B",
    "roof": "#4B4946", "plaster": "#A79E88", "plaster_low": "#77705F", "sign_blue": "#36536B", "pallet": "#857660", "paper_blue": "#5B7D93", "timber": "#9A8259",
}.items()})
G = -0.17


def wide(colour, sky):
    """A colour that also says how much of the sky its place sees."""
    return tuple(colour[:3]) + (sky,)


# ------------------------------------------------------------------------ the yard
def ground():
    m = Mesh("AuctionYardGround", 5)
    xs = [-26, -20, -15, -11, -8, -6, -4.5, -3.2, -2, -1, 0, 1, 2, 2.8, 3.3, 3.76, 4.22, 4.8, 5.6, 7, 9, 12, 16, 21, 27]
    zs = [44, 34, 26, 20, 16.5, 14.4, 13, 11.5, 10, 8.6, 7.4, 6.4, 5.6, 5.0, 4.6, 4.3, 4.05, 3.78]
    m.grid([[(x, G - 0.030 * noise(x * 0.35, z * 0.35, 4) + (0.012 if z < 5 else 0.0), z) for x in xs] for z in zs],
           lambda j, i: (wide((0.2, 0.2, 0.2), 0.55 + 0.45 * step(3.6, 7.5, zs[j])), 0.0, 0.4))
    return m


def facade():
    """Our own house from behind. One hole, for the door; the dock belongs to the neighbour, who sells refrigerators."""
    m = Mesh("AuctionFacade", 6)
    z, top = 3.80, 3.55
    xs = [-14.0, -11, -8.5, -6.5, -5, -3.6, -2.6, -1.4, 0, 1.2, 2.3, 3.30, 4.22, 5.0, 5.7, 8.7, 9.6, 11, 13, 15.5]
    ys = [G + 0.16, 0.73, 2.06, 2.55, top]

    def hole(x0, x1, y0, y1):
        if x0 >= 3.29 and x1 <= 4.23 and y1 <= 2.07:
            return True
        return x0 >= 5.69 and x1 <= 8.71 and y0 >= 0.72 and y1 <= 2.56
    for y0, y1 in zip(ys[:-1], ys[1:]):
        for x0, x1 in zip(xs[:-1], xs[1:]):
            if not hole(x0, x1, y0, y1):
                m.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [wide(C["brick"], 0.80 + 0.2 * step(3.4, 2.6, y)) for y in (y0, y0, y1, y1)])
    return m


def house_things(m):
    z, top = 3.80, 3.55
    # The foot of concrete, with the door's hole in it; the edge of the roof in brown tin, and gutters.
    for x0, x1 in ((-14.0, 3.30), (4.22, 15.5)):
        m.box(((x0 + x1) / 2, G + 0.06, z + 0.01), (x1 - x0, 0.28, 0.06), C["plinth"], foot=0.6)
    m.box((0.75, top + 0.16, z - 0.1), (29.6, 0.36, 0.55), C["sheet_brown"], bottom=True, hold=0.6)
    m.box((0.75, top + 1.2, 0.5), (29.5, 2.0, 7.9), shade(C["roof"], 0.8), hold=0.9)
    m.box((0.75, top + 0.02, z + 0.21), (29.6, 0.09, 0.11), shade(C["sheet_brown"], 1.2), bottom=True, hold=0.3)
    for x in (-6.9, 2.62, 11.4):
        m.stick((x, top, z + 0.19), (x, top - 0.25, z + 0.07), 0.045, 0.045, C["sheet_brown"], 7)
        m.stick((x, top - 0.25, z + 0.07), (x, G + 0.22, z + 0.07), 0.045, 0.045, C["sheet_brown"], 7)
        m.stick((x, G + 0.22, z + 0.07), (x, G + 0.10, z + 0.19), 0.045, 0.045, C["sheet_brown"], 7)
        for y in (0.6, 2.2):
            m.box((x, y, z + 0.06), (0.13, 0.03, 0.12), C["zinc"])
    # Over the door a bit of bent tin on two irons, and the lamp under it. Beside it what doors like that collect.
    m.face([(3.10, 2.42, z), (4.42, 2.42, z), (4.42, 2.27, z + 0.66), (3.10, 2.27, z + 0.66)], C["sheet"], 0.5)
    m.face([(3.10, 2.27, z + 0.66), (4.42, 2.27, z + 0.66), (4.42, 2.21, z + 0.66), (3.10, 2.21, z + 0.66)], shade(C["sheet"], 0.8))
    for x in (3.16, 4.36):
        m.stick((x, 2.10, z), (x, 2.27, z + 0.60), 0.014, 0.014, C["zinc"], 5)
    m.box((3.76, 2.21, z + 0.10), (0.26, 0.13, 0.13), C["frame"], bottom=True)
    m.box((4.56, 0.82, z + 0.05), (0.16, 0.24, 0.10), C["zinc"], bottom=True)                              # for cigarettes
    m.box((4.95, 1.25, z + 0.09), (0.42, 0.58, 0.18), shade(C["zinc"], 0.9), bottom=True, hold=0.2)        # the meter
    m.box((3.76, G + 0.03, z + 0.42), (1.10, 0.055, 0.62), C["zinc"], hold=0.12)                           # a grating to scrape off boots on
    for k in range(9):
        m.face([(3.24 + 0.13 * k - 0.010, G + 0.0585, z + 0.13), (3.24 + 0.13 * k + 0.010, G + 0.0585, z + 0.13), (3.24 + 0.13 * k + 0.010, G + 0.0585, z + 0.71), (3.24 + 0.13 * k - 0.010, G + 0.0585, z + 0.71)], shade(C["tyre"], 0.7))
    # High narrow windows west of the door: the toilet, and the neighbour's store.
    for x, w in ((1.55, 0.6), (-8.0, 1.6), (-10.6, 1.6)):
        window_out(m, x, 2.62, z, w, 0.46, (0, 1), cross_bar=False)
    # A lane of leaves against the wall and a bucket with sand for the ice.
    m.box((2.15, G + 0.17, z + 0.30), (0.34, 0.34, 0.30), C["paint_yellow"], yaw=8, foot=0.7, hold=0.2)
    m.box((2.15, G + 0.36, z + 0.30), (0.38, 0.05, 0.34), shade(C["paint_yellow"], 0.8), yaw=8, hold=0.5)
    m.stick((2.44, G, z + 0.55), (2.47, 1.12, z + 0.06), 0.014, 0.014, C["wood"], 5)                       # a shovel, leaning
    m.box((2.436, G + 0.17, z + 0.54), (0.24, 0.34, 0.03), C["zinc"], yaw=6, lean=(0.005, -0.10))


def dock(m):
    """The neighbour's: a table of concrete at the height of a lorry, rubber blocks on its edge, a door that rolls up."""
    z0, z1, h = 3.80, 5.45, G + 0.90
    m.box((7.4, (G + h) / 2, (z0 + z1) / 2), (4.6, h - G, z1 - z0), C["concrete"], foot=0.62, hold=0.45)
    m.box((7.4, h + 0.005, z1 - 0.03), (4.62, 0.10, 0.08), C["zinc"])
    for x in (5.7, 6.6, 8.2, 9.1):
        m.box((x, h - 0.20, z1 + 0.05), (0.18, 0.34, 0.10), C["tyre"])
    for k in range(9):           # yellow and black along the edge, most of it driven off
        if k not in (2, 5, 6):
            m.box((5.35 + 0.51 * k, h - 0.055, z1 + 0.013), (0.26, 0.10, 0.02), shade(C["paint_yellow"], 0.7 + 0.06 * (k % 3)))
    # The rolling door, with a dent, and black rubber round it.
    x0, x1, y0, y1 = 5.7, 8.7, 0.73, 2.55
    for k in range(12):
        a, b = y0 + (y1 - y0) * k / 12, y0 + (y1 - y0) * (k + 1) / 12
        dent = 0.05 if k in (2, 3) else 0.0
        for q in range(6):
            p0, p1 = x0 + 0.5 * q, x0 + 0.5 * (q + 1)
            inn = -0.10 + (dent if q in (1, 2) else 0.0) * -1
            tone = shade(C["rolldoor"], 0.86 + 0.14 * noise(q * 0.9, k * 0.7, 3))
            m.face([(p0, a, z0 + inn), (p1, a, z0 + inn), (p1, b - 0.012, z0 + inn - 0.016), (p0, b - 0.012, z0 + inn - 0.016)], [shade(tone, 0.8), shade(tone, 0.8), tone, tone])
    m.box((7.2, y1 + 0.13, z0 + 0.16), (3.3, 0.26, 0.40), C["tyre"], bottom=True, hold=0.3)
    for x in (x0 - 0.06, x1 + 0.06):
        m.box((x, (y0 + y1) / 2, z0 + 0.08), (0.22, y1 - y0, 0.26), C["tyre"])
    # Steps up to it on our side, with a rail.
    for k in range(4):
        m.box((4.88 - 0.0 - 0.27 * (3 - k) + 0.12, G + 0.11 + 0.225 * k / 1.0, 4.55), (0.27, 0.22 + 0.45 * k * 0.999, 1.0), C["concrete"], foot=0.7, hold=0.3)
    for z in (4.12, 5.02):
        m.stick((4.12, G, z), (4.12, G + 0.95, z), 0.020, 0.020, C["paint_yellow"], 6)
        m.stick((4.12, G + 0.95, z), (5.10, h + 0.95, z), 0.020, 0.020, C["paint_yellow"], 6)
        m.stick((5.10, h, z), (5.10, h + 0.95, z), 0.020, 0.020, C["paint_yellow"], 6)
    # On it: two pallets, a roll of plastic, a pallet jack with its handle up.
    for k in range(3):
        m.box((9.15, h + 0.08 + 0.150 * k, 4.6), (0.80, 0.13, 1.20), shade(C["pallet"], 0.8 + 0.12 * k), yaw=3 * k - 4, hold=0.35, foot=0.6)
    m.stick((5.75, h, 4.15), (5.85, h + 1.1, 3.98), 0.11, 0.11, shade(C["glass"], 5.0), 9)
    m.box((8.35, h + 0.08, 4.72), (0.54, 0.05, 1.10), C["skip_rust"], yaw=12)
    m.stick((8.22, h + 0.10, 5.24), (8.12, h + 1.18, 5.34), 0.018, 0.018, C["skip_rust"], 6)


def skip(m):
    """A skip with what nobody bid for: partitions, carpet, a chair with three legs."""
    cx, cz, yaw = -7.4, 9.4, 9
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def p(u, y, v):
        return (cx + c * u + s * v, G + y, cz - s * u + c * v)
    lo, hi = [(-1.7, -0.85), (1.7, -0.85), (1.7, 0.85), (-1.7, 0.85)], [(-2.1, -0.92), (2.1, -0.92), (2.1, 0.92), (-2.1, 0.92)]
    for k in range(4):
        n = (k + 1) % 4
        a, b, d, e = p(lo[k][0], 0.12, lo[k][1]), p(lo[n][0], 0.12, lo[n][1]), p(hi[n][0], 1.45, hi[n][1]), p(hi[k][0], 1.45, hi[k][1])
        for q in range(4):
            t0, t1 = q / 4, (q + 1) / 4
            f = lambda t, h: tuple(mix(mix(a, b, t), mix(e, d, t), h))  # noqa: E731
            tone = mix(C["skip"], C["skip_rust"], 0.55 * noise(q * 1.3 + k, k * 2.1, 8))
            m.face([f(t0, 0), f(t1, 0), f(t1, 1), f(t0, 1)], [shade(tone, 0.55), shade(tone, 0.55), tone, tone])
        m.stick(e, d, 0.05, 0.05, shade(C["skip"], 1.1), 5, hold=0.3)
        m.stick(mix(a, e, 0.5), mix(b, d, 0.5), 0.035, 0.035, C["skip"], 4)
    for u in (-1.0, 0.0, 1.0):
        for v in (-1, 1):
            m.stick(p(u * 0.95, 0.12, v * 0.86), p(u * 1.1, 1.45, v * 0.94), 0.035, 0.035, shade(C["skip"], 0.9), 4)
    m.face([p(-1.98, 1.08, -0.86), p(-1.98, 1.02, 0.86), p(1.98, 0.92, 0.86), p(1.98, 1.12, -0.86)], shade(C["soil"], 0.7), 0.5)
    m.box(p(-0.6, 1.40, 0.1), (1.6, 0.07, 1.2), C["board"], yaw=20, lean=(0.0, 0.0), hold=0.4, bottom=True)
    m.box(p(0.8, 1.55, -0.2), (0.07, 1.1, 1.5), C["carpet"], yaw=-14, lean=(0.45, 0.1), hold=0.1, bottom=True)
    for k in range(3):
        m.stick(p(-1.5 + 0.2 * k, 1.18 + 0.10 * k, -0.7), p(0.4 + 0.25 * k, 1.62 + 0.08 * k, 0.75), 0.09, 0.09, shade(C["carpet"], 0.8 + 0.15 * k), 8, hold=0.2)
    m.path([p(1.35, 1.10, 0.3), p(1.45, 1.85, 0.25), p(1.62, 1.95, -0.1), p(1.66, 1.20, -0.2)], 0.014, C["zinc"], 5)
    m.box(p(1.50, 1.92, 0.08), (0.42, 0.06, 0.42), C["carpet"], yaw=31, hold=0.3, bottom=True)


def beyond(m):
    """Fence, gate, posts for engine heaters, a lamp, the house across, and the wood."""
    def fence(ax, az, bx, bz, missing=()):
        d = math.hypot(bx - ax, bz - az)
        count = max(1, round(d / 2.5))
        for k in range(count + 1):
            t = k / count
            x, z = ax + (bx - ax) * t, az + (bz - az) * t
            m.stick((x, G - 0.1, z), (x + m.r(-0.03, 0.03), G + 1.95, z), 0.030, 0.030, C["zinc"], 5, hold=0.0)
            if k < count and k not in missing:
                x1, z1 = ax + (bx - ax) * (k + 1) / count, az + (bz - az) * (k + 1) / count
                for y, r in ((1.90, 0.018), (0.95, 0.006), (0.08, 0.006)):
                    m.stick((x, G + y, z), (x1, G + y, z1), r, r, C["zinc"], 4)
                for q in range(17):       # the mesh, as far as an eye sees one: slanting wires both ways
                    u, v = q / 17, (q + 1) / 17
                    for lean in (-1, 1):
                        a, b = (u, v + 0.35) if lean > 0 else (u + 0.35, v)
                        a, b = min(a, 1.0), min(b, 1.0)
                        m.stick((x + (x1 - x) * a, G + 0.10, z + (z1 - z) * a), (x + (x1 - x) * b, G + 1.88, z + (z1 - z) * b), 0.0028, 0.0028, shade(C["zinc"], 0.8), 3)
    fence(-13.0, 13.6, 0.6, 13.6)
    fence(6.6, 13.6, 14.0, 13.6)
    fence(14.0, 13.6, 14.0, 4.0)
    # The gate stands open and will not shut: its foot has dug itself into the ground.
    for ax, az, bx, bz in ((0.6, 13.6, -1.55, 15.4), (6.6, 13.6, 8.6, 15.7)):
        for y in (0.22, 1.10, 1.85):
            m.stick((ax, G + y, az), (bx, G + y - 0.05, bz), 0.022, 0.022, C["zinc"], 5)
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            m.stick((ax + (bx - ax) * t, G + 0.22, az + (bz - az) * t), (ax + (bx - ax) * t, G + 1.83, az + (bz - az) * t), 0.012, 0.012, C["zinc"], 4)
    # Posts for engine heaters along the fence: four of them, one bent.
    for k, x in enumerate((-10.5, -7.9, -5.3, -2.7)):
        lean = 0.12 if k == 2 else 0.0
        m.stick((x, G, 13.0), (x + lean, G + 0.95, 13.0), 0.035, 0.035, C["zinc"], 6)
        m.box((x + lean, G + 1.05, 12.98), (0.20, 0.30, 0.13), shade(C["sheet"], 0.9 + 0.1 * (k % 2)), hold=0.3)
        m.face([(x + lean - 0.06, G + 0.98, 12.913), (x + lean + 0.06, G + 0.98, 12.913), (x + lean + 0.06, G + 1.10, 12.913), (x + lean - 0.06, G + 1.10, 12.913)][::-1], C["tyre"])
    # A lamp on a wooden pole with its lead.
    m.stick((9.6, G, 14.3), (9.55, 6.6, 14.3), 0.11, 0.075, C["pole"], 7)
    m.path([(9.55, 6.3, 14.3), (9.2, 6.75, 13.7), (8.8, 6.85, 13.1)], 0.025, C["zinc"], 5)
    m.box((8.7, 6.80, 12.95), (0.24, 0.12, 0.55), C["zinc"], yaw=30, bottom=True)
    # Two bins and a stack of pallets by the wall in the west.
    for x, tone, yaw in ((-5.05, "bin", 4), (-5.75, "sign_blue", -7)):
        m.box((x, G + 0.56, 4.32), (0.58, 0.92, 0.70), C[tone], yaw=yaw, foot=0.75)
        m.box((x, G + 1.05, 4.34), (0.62, 0.07, 0.76), shade(C[tone], 1.15), yaw=yaw, hold=0.4)
        m.stick((x - 0.24, G + 0.10, 4.02), (x + 0.24, G + 0.10, 4.02), 0.10, 0.10, C["tyre"], 8)
    # The wing in the west: the same brick, a row of windows, one of them lit by nobody.
    x = -13.0
    m.grid([[(x, y, z) for z in [3.8 + 0.98 * i for i in range(11)]] for y in (4.6, 3.0, 1.2, G)],
           lambda j, i: (shade(C["brick"], (0.74 + 0.30 * noise(i * 0.8, j * 1.9, 2)) * (0.72 if j == 3 else 1.0)), 0.0, 0.0), smooth=False)
    for k in range(50):
        y = G + 0.0948 * k
        if y < 4.5 and m.rng.random() < 0.6:
            a = m.r(3.9, 9.0)
            m.face([(x + 0.004, y, a + m.r(1.5, 4.0)), (x + 0.004, y, a), (x + 0.004, y + 0.050, a), (x + 0.004, y + 0.050, a + 2.0)], shade(C["brick_old"], m.r(0.8, 1.2)))
    m.box((x - 5.0, 4.75, 8.7), (10.6, 0.4, 10.4), C["sheet_brown"], hold=0.6, bottom=True)
    for z in (5.6, 8.0, 10.4, 12.4):
        window_out(m, x, 1.9, z, 1.5, 1.25, (1, 0))
    # Across the road behind the gate: a hall in green tin with a yard of its own.
    x0, x1, z, top = -16.0, 21.0, 31.0, 6.2
    n = 46
    m.grid([[(x0 + (x1 - x0) * i / n, y, z + (0.10 if i % 2 else 0.0)) for i in range(n + 1)] for y in (top, 3.4, 1.0, G - 0.5)],
           lambda j, i: (shade(C["cover"], (0.95 if i % 2 else 0.80) * (0.85 + 0.25 * noise(i * 0.3, j * 1.0, 12)) * (0.75 if j == 3 else 1.0)), 0.0, 0.0), smooth=False)
    m.box(((x0 + x1) / 2, top + 0.2, z + 7), (x1 - x0 + 0.6, 0.5, 14.6), C["sheet"], hold=0.6, bottom=True)
    for x in (-9.0, 1.2, 12.0):
        m.box((x, 1.75, z - 0.08), (3.8, 4.1, 0.16), shade(C["frame"], 0.9 if x < 5 else 0.75), bottom=True)
        for k in range(8):
            m.face([(x - 1.85, G + 0.06 + 0.5 * k, z - 0.165), (x - 1.85, G + 0.09 + 0.5 * k, z - 0.165), (x + 1.85, G + 0.09 + 0.5 * k, z - 0.165), (x + 1.85, G + 0.06 + 0.5 * k, z - 0.165)], shade(C["zinc"], 0.6))
    m.box((6.4, 1.0, z - 0.1), (1.1, 2.2, 0.2), C["sign_blue"], bottom=True)
    m.box((-3.6, 4.9, z - 0.10), (5.6, 0.95, 0.10), C["paint_white"], bottom=True, hold=0.1)
    # Snow heap or gravel heap, whichever season it is, and grass along the fence.
    for x in range(-12, 15):
        if not 0 < x < 7:
            for _ in range(3):
                tuft(m, x + m.r(-0.5, 0.5), G, 13.6 + m.r(-0.15, 0.25), m.r(0.18, 0.42), m.rng, blades=6)
    trees(m, ((-10.6, 16.6, 9.5, 2.1), (-3.8, 17.4, 8.0, 1.9), (11.6, 17.2, 9.0, 2.2), (16.8, 9.0, 8.4, 1.8)), 40)
    far_house(m, 31.0, 22.0, -70, 11.0, 8.0, "ochre")
    tree_line(m, (0.0, 0.0), -0.3, [(22 + 4.6 * k + 1.3 * math.sin(k * 2.3), 74 + 9 * noise(k, 0.5, 71), 12 + 7 * noise(k, 3.5, 72), "spruce" if k % 4 else "pine") for k in range(30)], 9)


def trees(m, spots, seed):
    """Birches in November: white below, thin and brown-violet above."""
    rng = random.Random(seed)
    for n, (x, z, high, reach_all) in enumerate(spots):
        sway = rng.uniform(-0.25, 0.25)
        m.stick((x, G - 0.1, z), (x + sway * 0.5, G + high * 0.5, z), 0.13, 0.085, C["birch"], 7)
        m.stick((x + sway * 0.5, G + high * 0.5, z), (x + sway, G + high, z), 0.085, 0.015, C["birch"], 5)
        for _ in range(8):
            y = rng.uniform(0.2, high * 0.5)
            a = rng.uniform(0, 6.28)
            m.box((x + sway * y / high + 0.10 * math.cos(a), G + y, z + 0.10 * math.sin(a)), (0.09, 0.035, 0.05), C["tyre"], yaw=-math.degrees(a) + 90)
        for k in range(15):
            t = 0.30 + 0.045 * k
            a = 2.4 * k + n + rng.uniform(-0.3, 0.3)
            reach = reach_all * (1.12 - t) * rng.uniform(0.85, 1.2)
            bare_tree(m, (x + sway * t, G + high * t, z), (math.cos(a), 0.85, math.sin(a)), reach, 0.030, 2, seed + n * 20 + k, bend=0.45, least=0.006)


def yard():
    m = Mesh("AuctionYard", 44)
    house_things(m)
    dock(m)
    skip(m)
    beyond(m)
    return m


# ------------------------------------------------------------------------ the street
def street():
    m = Mesh("AuctionStreet", 52)
    xs = [-60, -42, -30, -22, -16, -12, -9, -6.5, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6.5, 9, 12, 16, 22, 30, 42, 60]
    zs = [-70, -48, -34, -26, -20.2, -20.0, -17, -13.6, -10.2, -10.0, -8.6, -8.4, -6.6, -5.0, -3.8]

    def land(j, i):
        x, z = xs[i], zs[j]
        n = noise(x * 0.4, z * 0.4, 6)
        if -20.1 < z < -10.1:
            return shade(C["asphalt"], 0.72 + 0.4 * n), 0.0, 0.16 + 0.3 * step(-13.0, -10.4, z)
        if -10.1 < z < -8.5:
            return shade(C["gravel"], 0.70 + 0.3 * n), 0.0, 0.40
        if z > -8.5:
            return mix(shade(C["grass"], 0.7 + 0.6 * n), C["soil"], 0.45 * noise(x * 1.1, z * 1.3, 14)), 0.8, 0.62
        return shade(C["asphalt"], 0.8 + 0.4 * n), 0.0, 0.30
    m.grid([[(x, G - 0.10 - (0.0 if z < -10.1 and z > -20.1 else -0.08) - 0.03 * noise(x * 0.3, z * 0.3, 4), z) for x in xs] for z in zs], land)
    for x in range(-40, 44, 2):          # the kerb, in lengths
        m.box((x + 1.0, G - 0.07, -10.1), (1.97, 0.12, 0.13), shade(C["stone"], m.r(0.8, 1.05)), hold=0.12)
    for k in range(-12, 14):             # and the middle of the road
        if m.rng.random() < 0.85:
            m.face([(k * 4.0, G - 0.118, -15.06), (k * 4.0 + 1.6, G - 0.118, -15.06), (k * 4.0 + 1.6, G - 0.118, -15.16), (k * 4.0, G - 0.118, -15.16)][::-1], shade(C["paint_white"], m.r(0.5, 0.85)))
    # The joiner's works across the street: plaster above brick from 1962, a saw-tooth roof, windows with small panes.
    z, x0, x1, top = -24.5, -24.0, 9.0, 4.9
    n = 22
    m.grid([[(x1 + (x0 - x1) * i / n, y, z) for i in range(n + 1)][::-1] for y in (top, 3.4, 1.15, 1.1, G - 0.2)],
           lambda j, i: (shade(C["plaster"] if j < 3 else C["brick"], (0.84 + 0.26 * noise(i * 0.7, j * 1.9, 21)) * (0.70 if j == 4 else 1.0)), 0.0, 0.0), smooth=False)
    for k in range(5):
        a = x0 + (x1 - x0) * k / 5
        b = a + (x1 - x0) / 5
        m.face([(a, top, z), (b, top, z), (b, top + 1.7, z)], shade(C["plaster"], 0.86))
        m.face([(a, top, z - 0.02), (b, top + 1.7, z - 0.02), (b, top + 1.7, z - 16), (a, top, z - 16)], C["roof"], 0.7)
        m.face([(a, top, z + 0.01), (b, top + 1.7, z + 0.01), (b, top + 1.84, z + 0.01), (a, top + 0.14, z + 0.01)], C["sheet"], 0.5)
    for k, x in enumerate((-21.6, -17.9, -14.2, -10.5, -6.8, -3.1, 0.6)):
        m.box((x, 2.45, z + 0.02), (2.5, 1.9, 0.12), shade(C["frame"], 0.7), bottom=True)
        lit = k in (4, 5)
        for q in range(5):
            for r in range(3):
                a, b = x - 1.20 + 0.482 * q + 0.02, x - 1.20 + 0.482 * (q + 1) - 0.02
                y0, y1 = 1.54 + 0.61 * r, 1.54 + 0.61 * (r + 1) - 0.04
                tone = mix(C["glass"], C["zinc"], 0.10 + 0.35 * m.rng.random())
                if lit:       # a tube is on in there; somebody saws on a Saturday too
                    tone = mix(tone, (0.62, 0.60, 0.44), 0.55 if r == 2 else 0.35)
                m.face([(a, y0, z + 0.085), (b, y0, z + 0.085), (b, y1, z + 0.085), (a, y1, z + 0.085)], [tone, tone, shade(tone, 1.35), shade(tone, 1.35)])
    m.box((5.6, 1.45, z + 0.03), (3.4, 3.4, 0.14), C["wood_old"], bottom=True)
    for k in range(12):
        m.face([(3.95 + 0.283 * k, -0.2, z + 0.103), (3.965 + 0.283 * k, -0.2, z + 0.103), (3.965 + 0.283 * k, 3.1, z + 0.103), (3.95 + 0.283 * k, 3.1, z + 0.103)], C["tyre"])
    m.box((-6.8, 4.15, z + 0.06), (6.4, 0.72, 0.10), C["sheet_brown"], bottom=True, hold=0.1)
    # Boards under a tarpaulin beside it, and a drying shed.
    for k in range(6):
        m.box((13.4, G + 0.18 + 0.27 * k, -25.5), (4.8, 0.22, 1.25), shade(C["timber"], 0.75 + 0.07 * k), foot=0.7)
    m.box((13.3, G + 1.86, -25.5), (5.0, 0.16, 1.42), C["paper_blue"], hold=0.7, foot=0.7)
    far_house(m, 25.0, -33.0, 8, 12.0, 8.0, "red_old")
    # A row of flats behind, from the years when everybody was to have one, and the water tower of another town than ours.
    for cx, cz, w, floors in ((-34.0, -58.0, 26.0, 4), (4.0, -66.0, 34.0, 4), (43.0, -60.0, 24.0, 3)):
        hh = 2.8 * floors + 0.6
        m.box((cx, G + hh / 2, cz), (w, hh, 10.0), shade(C["plaster"], 0.92), foot=0.8)
        m.box((cx, G + hh + 0.15, cz), (w + 0.6, 0.3, 10.8), C["roof"], hold=0.7)
        for f in range(floors):
            for q in range(int(w / 3.1)):
                x = cx - w / 2 + 1.7 + 3.1 * q
                y = G + 1.7 + 2.8 * f
                tone = mix(C["glass"], C["zinc"], 0.15 + 0.2 * m.rng.random())
                if m.rng.random() < 0.09:
                    tone = (0.55, 0.42, 0.20)
                m.face([(x - 0.75, y - 0.62, cz + 5.03), (x + 0.75, y - 0.62, cz + 5.03), (x + 0.75, y + 0.62, cz + 5.03), (x - 0.75, y + 0.62, cz + 5.03)], tone)
                if q % 3 == 1:
                    m.box((x, y - 0.75, cz + 5.7), (2.7, 0.95, 1.3), shade(C["sheet"], 0.9 + 0.12 * (f % 2)), bottom=True, hold=0.2)
    # Lamp posts, a sign, a box for sand and a bus stop with nobody at it.
    for x in (-19.0, 6.4, 31.0):
        m.stick((x, G - 0.1, -9.1), (x, 6.9, -9.1), 0.070, 0.050, C["zinc"], 7)
        m.path([(x, 6.8, -9.1), (x, 7.35, -9.6), (x, 7.45, -11.0)], 0.030, C["zinc"], 5)
        m.box((x, 7.42, -11.3), (0.28, 0.13, 0.70), C["zinc"], bottom=True, hold=0.2)
    m.stick((-7.2, G, -9.0), (-7.2, 2.6, -9.0), 0.030, 0.030, C["zinc"], 6)
    m.box((-7.2, 2.42, -8.98), (0.44, 0.52, 0.03), C["sign_blue"], bottom=True)
    m.box((-7.2, 2.46, -8.96), (0.30, 0.20, 0.02), C["paint_white"], bottom=True)
    m.box((-7.2, 1.55, -8.98), (0.26, 0.42, 0.03), C["paint_white"], bottom=True)
    m.box((-9.3, G + 0.28, -9.0), (1.5, 0.05, 0.36), C["wood_old"], hold=0.3, bottom=True)
    for x in (-9.9, -8.7):
        m.box((x, G + 0.13, -9.0), (0.07, 0.26, 0.32), C["zinc"])
    # What grows under the windows: cotoneaster that has lost its leaves, cut square, with a hole where people take the short way.
    rng = random.Random(3)
    for k in range(150):
        x = -4.6 + 9.6 * k / 150
        if 1.3 < x < 2.1:
            continue
        for _ in range(5):
            bx, bz = x + rng.uniform(-0.08, 0.08), -4.55 + rng.uniform(-0.30, 0.30)
            tip = (bx + rng.uniform(-0.16, 0.16), G + rng.uniform(0.50, 0.90), bz + rng.uniform(-0.14, 0.14))
            m.stick((bx, G - 0.02, bz), tip, 0.0065, 0.0025, shade(C["twig"], rng.uniform(0.7, 1.4)), 3)
            if rng.random() < 0.25:          # and red berries, for the waxwings
                m.box(add(tip, (0, -0.03, 0)), (0.016, 0.016, 0.016), kit.srgb("#8E2B22"))
    trees(m, ((-12.4, -7.4, 9.6, 2.2), (-1.9, -7.2, 8.8, 2.0), (4.4, -7.5, 9.8, 2.3), (13.8, -7.0, 9.0, 2.0)), 11)
    tree_line(m, (0.0, 0.0), -0.3, [(-158 + 4.6 * k + 1.3 * math.sin(k * 2.3), 88 + 9 * noise(k, 0.5, 31), 15 + 7 * noise(k, 3.5, 32), "spruce" if k % 4 else "pine") for k in range(30)], 19)
    return m


# ------------------------------------------------------------------------ the trailer
def trailer():
    import make_auction  # noqa: F401  its materials
    from make_clinic import rod
    kit.TEXT_STEPS = 2
    m = kit.Model("AuctionTrailer")
    b = m.root
    w, d, floor = 1.50, 2.90, 0.56
    b.box((w, d, 0.018), (0, 0, floor - 0.009), "Hardboard", bevel=0.0)
    for s in (-1, 1):
        b.box((0.045, d, 0.075), (s * (w / 2 - 0.02), 0, floor - 0.055), "AucGalv", bevel=0.003)
        b.box((0.020, d, 0.30), (s * (w / 2 + 0.002), 0, floor + 0.15), "AucGalv", bevel=0.003)
        for z in (0.10, 0.20):
            b.box((0.026, d - 0.02, 0.010), (s * (w / 2 + 0.004), 0, floor + z), "AucGalv", bevel=0.003)
        b.box((w, 0.020, 0.30) if s < 0 else (w, 0.020, 0.075), (0, s * (d / 2 + 0.002), floor + 0.15 if s < 0 else floor - 0.055), "AucGalv", bevel=0.003)
    # The tail is down: it hangs from its hinges.
    b.box((w - 0.02, 0.020, 0.30), (0, d / 2 + 0.022, floor - 0.26), "AucGalv", rot=(4, 0, 0), bevel=0.003)
    for x in (-0.5, 0.0, 0.5):
        b.cyl(0.010, 0.10, (x - 0.05, d / 2 + 0.018, floor - 0.105), "BareZinc", rot=(0, 90, 0), segs=8)
    # The cage: frames of pipe with a mesh of 10 cm squares, 80 cm high. Its tail end lies on the bed's left side.
    low, high = floor + 0.30, floor + 1.10
    for s in (-1, 1):
        x = s * (w / 2 + 0.004)
        rod(b, [(x, -d / 2, low), (x, -d / 2, high), (x, d / 2, high), (x, d / 2, low)], 0.0125, "AucGalv", bend=0.05, segs=7)
        for y in (-0.72, 0.0, 0.72):
            rod(b, [(x, y, low), (x, y, high)], 0.0110, "AucGalv", segs=6)
        for k in range(1, 28):
            y = -d / 2 + d * k / 28
            b.box((0.0032, 0.0032, high - low), (x, y, (low + high) / 2), "AucGalv", bevel=0.0)
        for k in range(8):
            b.box((0.0032, d, 0.0032), (x + 0.003, 0, low + 0.10 * k + 0.02), "AucGalv", bevel=0.0)
    rod(b, [(-w / 2, -d / 2, low), (-w / 2, -d / 2, high), (w / 2, -d / 2, high), (w / 2, -d / 2, low)], 0.0125, "AucGalv", bend=0.05, segs=7)
    for k in range(1, 15):
        b.box((0.0032, 0.0032, high - low), (-w / 2 + w * k / 15, -d / 2, (low + high) / 2), "AucGalv", bevel=0.0)
    for k in range(8):
        b.box((w, 0.0032, 0.0032), (0, -d / 2 - 0.003, low + 0.10 * k + 0.02), "AucGalv", bevel=0.0)
    # The axle a little behind the middle, the wheels outside the bed, and mudguards of plastic.
    ay, r = 0.22, 0.285
    b.box((w + 0.20, 0.060, 0.060), (0, ay, r + 0.02), "AucGalv", bevel=0.004)
    for s in (-1, 1):
        b.xform = kit._matrix((s * (w / 2 + 0.150), ay, r), (0, 90 * s, 0))
        b.lathe([(0.165, -0.070), (0.180, -0.082), (0.250, -0.084), (0.275, -0.072), (r, -0.040), (r, 0.040), (0.275, 0.072), (0.250, 0.084), (0.180, 0.082), (0.165, 0.070)], "TyreRubber", segs=32)
        b.lathe([(0.168, 0.074), (0.160, 0.050), (0.120, 0.030), (0.075, 0.042), (0.050, 0.044), (0.044, 0.070), (0, 0.074)], "RimSteel", segs=24, side="up")
        for k in range(5):
            a = 2 * math.pi * k / 5
            b.cyl(0.0085, 0.014, (0.058 * math.cos(a), 0.058 * math.sin(a), 0.042), "BareZinc", segs=6)
        b.xform = kit._matrix((0, 0, 0), (0, 0, 0))
        arc = [(ay + (r + 0.055) * math.cos(math.radians(q)), r + (r + 0.055) * math.sin(math.radians(q))) for q in range(-5, 191, 13)]
        for (ya, za), (yb, zb) in zip(arc[:-1], arc[1:]):
            my, mz = (ya + yb) / 2, (za + zb) / 2
            b.box((0.205, math.hypot(yb - ya, zb - za) + 0.004, 0.006), (s * (w / 2 + 0.135), my, mz), "AucDark", rot=(math.degrees(math.atan2(zb - za, yb - ya)), 0, 0), bevel=0.0)
        # Lamps at the back, a white one in front, and the plate.
        b.box((0.170, 0.045, 0.085), (s * (w / 2 - 0.10), d / 2 + 0.030, floor - 0.080), "AucDark", bevel=0.004)
        b.box((0.075, 0.010, 0.065), (s * (w / 2 - 0.060), d / 2 + 0.055, floor - 0.080), "PrintRed", bevel=0.003)
        b.box((0.075, 0.010, 0.065), (s * (w / 2 - 0.140), d / 2 + 0.055, floor - 0.080), "KopparboOrange", bevel=0.003)
        b.cyl(0.020, 0.012, (s * (w / 2 + 0.005), -d / 2 - 0.012, floor + 0.05), "PenWhite", rot=(90, 0, 0), segs=14)
    b.box((0.520, 0.006, 0.110), (-0.02, d / 2 + 0.046, floor - 0.40), "PenWhite", rot=(4, 0, 0), bevel=0.002)
    b.text("UGR 617", 0.090, (-0.02, d / 2 + 0.0496, floor - 0.400), "PrintDark", rot=(-4, 0, 180), bold=True)
    # The drawbar, the hand on its end, the small wheel it stands on, and the lead for the lamps wound round it.
    for s in (-1, 1):
        b.tube([(s * 0.42, -d / 2 + 0.40, floor - 0.075), (s * 0.05, -d / 2 - 0.72, floor - 0.075)], 0.028, "AucGalv", segs=8, smooth=False)
    b.box((0.070, 0.62, 0.070), (0, -d / 2 - 0.95, floor - 0.075), "AucGalv", bevel=0.005)
    b.box((0.090, 0.200, 0.085), (0, -d / 2 - 1.31, floor - 0.065), "BlackPlastic", bevel=0.018, segs=2)
    b.box((0.034, 0.180, 0.026), (0, -d / 2 - 1.25, floor - 0.005), "PrintRed", rot=(12, 0, 0), bevel=0.006)
    b.cyl(0.024, 0.60, (0.075, -d / 2 - 0.86, 0.17), "AucGalv", segs=12)
    b.xform = kit._matrix((0.115, -d / 2 - 0.86, 0.105), (0, 90, 0))
    b.lathe([(0, -0.028), (0.085, -0.028), (0.105, -0.018), (0.105, 0.018), (0.085, 0.028), (0, 0.028)], "TyreRubber", segs=20)
    b.xform = kit._matrix((0, 0, 0), (0, 0, 0))
    rod(b, [(0.075, -d / 2 - 0.86, 0.77), (0.075, -d / 2 - 0.86, 0.80), (0.075, -d / 2 - 0.98, 0.80), (0.075, -d / 2 - 0.98, 0.84)], 0.007, "BareZinc", bend=0.01, segs=6)
    coil = [(0.052 * math.cos(q * 0.7), -d / 2 - 0.82 - 0.010 * q, floor - 0.075 + 0.052 * math.sin(q * 0.7)) for q in range(30)]
    b.tube(coil + [(0.06, -d / 2 - 1.16, floor - 0.15), (0.05, -d / 2 - 1.20, floor - 0.20)], 0.0055, "RubberBlack", segs=5, step=0.04)
    b.cyl(0.020, 0.055, (0.05, -d / 2 - 1.20, floor - 0.255), "BlackPlastic", segs=12, bevel=0.004)
    # A strap with its end loose over the front, and what the last load has left.
    b.box((0.035, 0.003, 0.56), (0.31, -d / 2 - 0.018, floor + 0.86), "TeamRed", bevel=0.0)
    b.box((0.035, 0.36, 0.003), (0.31, -d / 2 + 0.17, floor + 0.003), "TeamRed", rot=(0, 0, 9), bevel=0.0)
    rng = random.Random(14)
    for _ in range(9):
        b.box((rng.uniform(0.04, 0.16), rng.uniform(0.008, 0.02), 0.004), (rng.uniform(-0.6, 0.6), rng.uniform(0.7, 1.35), floor + 0.002), "Pine", rot=(0, 0, rng.uniform(0, 180)), bevel=0.0)
    m.marker("Bed", (0, 0, floor))
    m.export(os.path.join(OUT, "auction_trailer.glb"))


if __name__ == "__main__":
    only = [n for n in os.environ.get("ONLY", "").split(",") if n]
    if not only or "auction_yard" in only:
        save([(ground(), "AucAsphalt"), (facade(), "AucBrick"), (yard(), "Outside")], "AuctionYard", os.path.join(OUT, "auction_yard.glb"))
    if not only or "auction_street" in only:
        save([(street(), "Outside")], "AuctionStreet", os.path.join(OUT, "auction_street.glb"))
    if not only or "auction_trailer" in only:
        trailer()
    print("AUCTION_OUTSIDE_OK")
