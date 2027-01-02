"""The club's hut on the slope above the race track. Exports track_hut.glb and track_hut_door.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_track_hut.py

track_hut.glb       Outside (boards, roof, step), Shell (its inner walls, floor and ceiling), Inside (all that is in it), Panes
track_hut_door.glb  Leaf, with its hinge at nought and the leaf toward -x
In the room's own coordinates: metres, x east, y up, z south. Its door looks at the track, which is north.

They built it themselves in 1978, out of what the pit's owner had left. What is in it is what nobody wanted at home.
On the wall straight in front of the door: the fire extinguisher, a shelf where the telephone comes in, and Lasse's list.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import kit  # noqa: E402
import track_kit  # noqa: E402,F401  (its colours)
import track_plan as T  # noqa: E402
from outside_kit import C, Mesh, add, mix, shade  # noqa: E402
from track_kit import save  # noqa: E402

OUT = kit.out_dir(sys.argv)
F = T.HUT_FLOOR
X0, X1 = T.HUT[0] - T.HUT_SIZE[0] / 2, T.HUT[0] + T.HUT_SIZE[0] / 2
Z0, Z1 = T.HUT[1] - T.HUT_SIZE[1] / 2, T.HUT[1] + T.HUT_SIZE[1] / 2
W = 0.12                                          # how thick a wall is
IX0, IX1, IZ0, IZ1 = X0 + W, X1 - W, Z0 + W, Z1 - W
HIGH = 2.28                                       # from the floor to the ceiling
DOOR = (-54.65, -53.80, 0.0, 2.00)                # x from, x to, y from, y to above the floor
WINDOW = (-57.62, -56.18, 0.98, 1.86)             # in the wall toward the track
GABLE = (25.42, 26.34, 1.02, 1.82)                # z from, z to: toward the evening sun
HOLE = (27.52, 0.34)                              # z and height: the hole for the cable, in the east wall
EAVE, GABLE_OUT, PITCH = 0.36, 0.28, math.tan(math.radians(21))

for _name, _value in {"falu": "#7A2E22", "falu_dark": "#5A2119", "white_paint": "#C2BEB0", "felt": "#2C2B2A", "door_green": "#3F5344", "inner": "#B9A681", "inner_low": "#8E7C5C", "floor_paint": "#6B5A45",
                      "ceiling": "#BDB7A6", "extinguisher": "#9A2018", "black": "#161616", "paper": "#D9D4C4", "steel": "#A9ABAA", "brass": "#B08D45", "silver": "#B7B8B4", "cloth": "#5E6B4C", "masonite": "#7B5B3C", "orange": "#B4531E",
                      "blue_box": "#2F4A63", "cork": "#94714A", "ink": "#23262E"}.items():
    C.setdefault(_name, kit.srgb(_value))


def bar(m, lo, hi, colour, along="y", rough=0.0, only="", low=1.0, jitter=0.0, wood=True):
    """A box from its lowest to its highest corner. `along` is the way the grain goes. `only`: which of -x +x -y +y -z +z, all when it is left out.
    What is not wood says in its second number how rough it is, and over 1 it is metal."""
    seed = m.rng.uniform(0, 9)
    tone = shade(colour, 1 + m.rng.uniform(-jitter, jitter))
    axis = "xyz".index(along)
    for a, side in ((0, "-x"), (0, "+x"), (1, "-y"), (1, "+y"), (2, "-z"), (2, "+z")):
        if (a, side) not in ((0, "-x"), (0, "+x"), (1, "-y"), (1, "+y"), (2, "-z"), (2, "+z")) or (only and side not in only.split()):
            continue
        v = hi[a] if side[0] == "+" else lo[a]
        b, c = (a + 1) % 3, (a + 2) % 3
        corners = []
        for p, q in ((lo[b], lo[c]), (hi[b], lo[c]), (hi[b], hi[c]), (lo[b], hi[c])):
            at = [0.0, 0.0, 0.0]
            at[a], at[b], at[c] = v, p, q
            corners.append(tuple(at))
        if side[0] == "-":
            corners.reverse()
        first = len(m.verts)
        m.verts.extend(corners)
        m.faces.append(tuple(range(first, first + 4)))
        paint = []
        for at in corners:
            shown = shade(tone, low if at[1] < (lo[1] + hi[1]) / 2 else 1.0)
            if wood:
                across = [at[i] for i in range(3) if i != axis and i != a] or [at[(axis + 1) % 3]]
                paint.append((shown, 20.0 + math.fmod(across[0] + seed, 3.0), at[axis] + seed))
            else:
                paint.append((shown, 0.0, rough))
        m.paint.append(paint)
        m.smooth.append(False)


def lathe(m, at, rings, colour, rough=0.5, sides=14, lean=(0, 0)):
    """rings: (height, radius) from below. `colour` may be one for each ring."""
    many = isinstance(colour[0], tuple)
    rows = [[(at[0] + r * math.cos(2 * math.pi * k / sides) + lean[0] * y, at[1] + y, at[2] + r * math.sin(2 * math.pi * k / sides) + lean[1] * y) for k in range(sides + 1)] for y, r in rings]
    m.grid(rows[::-1], lambda j, i: (colour[len(rings) - 1 - j] if many else colour, 0.0, rough))


def tilted(at, yaw):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return lambda u, v, w=0.0: (at[0] + u * c + w * s, at[1] + v, at[2] - u * s + w * c)


# ---------------------------------------------------------------- outside

def holes_of(wall):
    return {"N": [DOOR, WINDOW], "W": [GABLE]}.get(wall, [])


def boards(m):
    """Broad boards on end with a lath over each joint, painted red as often as somebody has had paint left over. The north side is the one that is seen, so it is the one that is painted."""
    rng = m.rng
    pitch = 0.172
    ridge = lambda z: F + HIGH + 0.05 + (T.HUT_SIZE[1] / 2 - abs(z - T.HUT[1])) * PITCH  # noqa: E731
    for wall, a0, a1 in (("N", X0, X1), ("S", X0, X1), ("W", Z0, Z1), ("E", Z0, Z1)):
        red = {"N": C["falu"], "S": mix(C["falu"], C["red_old"], 0.75), "W": mix(C["falu"], C["red_old"], 0.25), "E": mix(C["falu"], C["red_old"], 0.45)}[wall]
        n = round((a1 - a0) / pitch)
        for k in range(n):
            for lath in (False, True):
                if lath:
                    middle = a0 + (k + 1) * (a1 - a0) / n
                    if k == n - 1:
                        continue
                    p, q = middle - 0.024 + rng.uniform(-0.003, 0.003), middle + 0.024
                else:
                    p, q = a0 + k * (a1 - a0) / n, a0 + (k + 1) * (a1 - a0) / n
                pieces, beside = [(F - 0.30 + rng.uniform(-0.012, 0.012), None)], []
                for h in holes_of(wall):
                    if q > h[0] + 0.004 and p < h[1] - 0.004:
                        if p < h[0] < q or p < h[1] < q:
                            # The board is sawn out round the hole: what is over and under it goes on
                            cut = (h[0], q) if p < h[0] else (p, h[1])
                            beside += [(*cut, F + h[3], None)] + ([(*cut, pieces[0][0], F + h[2])] if h[2] > 0 else [])
                            p, q = (p, h[0]) if p < h[0] else (h[1], q)
                            continue
                        pieces = [(pieces[0][0], F + h[2]), (F + h[3], None)] if h[2] > 0 else [(F + h[3], None)]
                out = 0.022 if lath else 0.0
                tone = shade(red, rng.uniform(0.80, 1.14))
                worn = mix(tone, C["wood_old"], rng.uniform(0.15, 0.6))
                for p, q, low, high in [(p, q, *piece) for piece in pieces] + beside:
                    tops = [F + HIGH + 0.02] * 2 if high is None else [high] * 2
                    if high is None and wall in "WE":
                        tops = [ridge(p), ridge(q)]
                    seed, g = rng.uniform(0, 9), 20.0
                    foot = low < F
                    def face(pts, u0, u1):
                        first = len(m.verts)
                        m.verts.extend(pts)
                        m.faces.append((first, first + 1, first + 2, first + 3))
                        colours = [worn if foot else tone] * 2 + [tone] * 2
                        m.paint.append([(c, g + u, y[1] + seed) for c, u, y in zip(colours, (u0, u1, u1, u0), pts)])
                        m.smooth.append(False)
                    def at(along, y, off):
                        return {"N": (along, y, Z0 - off), "S": (along, y, Z1 + off), "W": (X0 - off, y, along), "E": (X1 + off, y, along)}[wall]
                    face([at(p, low, out), at(q, low, out), at(q, tops[1], out), at(p, tops[0], out)], 0.0, q - p)
                    if lath:
                        face([at(p, low, 0), at(p, low, out), at(p, tops[0], out), at(p, tops[0], 0)], 0.0, out)
                        face([at(q, low, out), at(q, low, 0), at(q, tops[1], 0), at(q, tops[1], out)], 0.0, out)
    # Corners, white. A child has been along them with a stick.
    for x, sx in ((X0, -1), (X1, 1)):
        for z, sz in ((Z0, -1), (Z1, 1)):
            lo = (min(x + sx * 0.03, x - sx * 0.10), F - 0.31, min(z + sz * 0.03, z + sz * 0.052))
            hi = (max(x + sx * 0.03, x - sx * 0.10), F + HIGH + 0.02, max(z + sz * 0.03, z + sz * 0.052))
            bar(m, lo, hi, C["white_paint"], low=0.62, jitter=0.1)
            lo = (min(x + sx * 0.03, x + sx * 0.052), F - 0.31, min(z + sz * 0.052, z - sz * 0.10))
            hi = (max(x + sx * 0.03, x + sx * 0.052), F + HIGH + 0.02, max(z + sz * 0.052, z - sz * 0.10))
            bar(m, lo, hi, C["white_paint"], low=0.62, jitter=0.1)
    # What it stands on: blocks, with dark between them.
    bar(m, (X0 + 0.05, F - 0.75, Z0 + 0.05), (X1 - 0.05, F - 0.28, Z1 - 0.05), (0.012, 0.011, 0.010), only="-x +x -z +z")
    for x in (X0 + 0.14, (X0 + X1) / 2 - 0.2, X1 - 0.14):
        for z in (Z0 + 0.12, Z1 - 0.12):
            bar(m, (x - 0.10, F - 0.85, z - 0.10), (x + 0.10, F - 0.27, z + 0.10), shade(C["concrete"], rng.uniform(0.75, 1)), wood=False, low=0.6)


def casings(m):
    white = C["white_paint"]
    def round_hole(h, wall, wide, sill):
        for p, q, y0, y1 in ((h[0] - wide, h[0], h[2] - (0 if h[2] <= 0 else wide), h[3] + wide), (h[1], h[1] + wide, h[2] - (0 if h[2] <= 0 else wide), h[3] + wide), (h[0], h[1], h[3], h[3] + wide)):
            lo, hi = ((p, F + y0, Z0 - 0.050), (q, F + y1, Z0 - 0.022)) if wall == "N" else ((X0 - 0.050, F + y0, p), (X0 - 0.022, F + y1, q))
            bar(m, lo, hi, white, along="y" if y1 - y0 > 0.5 else ("x" if wall == "N" else "z"), low=0.8, jitter=0.08)
        if sill:
            lo, hi = ((h[0] - wide, F + h[2] - 0.03, Z0 - 0.095), (h[1] + wide, F + h[2], Z0 + 0.03)) if wall == "N" else ((X0 - 0.095, F + h[2] - 0.03, h[0] - wide), (X0 + 0.03, F + h[2], h[1] + wide))
            bar(m, lo, hi, shade(white, 0.86), along="x" if wall == "N" else "z")
        # The sides of the hole, through the wall
        for p, q, y0, y1 in ((h[0] - 0.012, h[0] + 0.022, h[2], h[3]), (h[1] - 0.022, h[1] + 0.012, h[2], h[3]), (h[0], h[1], h[3] - 0.022, h[3] + 0.012)) + (((h[0], h[1], h[2] - 0.012, h[2] + 0.022),) if sill else ()):
            lo, hi = ((p, F + y0, Z0 - 0.022), (q, F + y1, IZ0 + 0.004)) if wall == "N" else ((X0 - 0.022, F + y0, p), (IX0 + 0.004, F + y1, q))
            bar(m, lo, hi, shade(white, 0.9), along="y" if y1 - y0 > 0.5 else "x")
    round_hole(WINDOW, "N", 0.085, True)
    round_hole(GABLE, "W", 0.085, True)
    round_hole(DOOR, "N", 0.085, False)
    # Bars: the window toward the track is one that slides out of the way of nobody, in three lights. The other is from a caravan.
    for x in (WINDOW[0] + 0.48, WINDOW[0] + 0.96):
        bar(m, (x - 0.018, F + WINDOW[2] + 0.02, Z0 + 0.030), (x + 0.018, F + WINDOW[3] - 0.02, Z0 + 0.062), white)
    for y in (WINDOW[2] + 0.022, WINDOW[3] - 0.056):
        bar(m, (WINDOW[0] + 0.02, F + y, Z0 + 0.028), (WINDOW[1] - 0.02, F + y + 0.034, Z0 + 0.064), white, along="x")
    bar(m, (X0 + 0.030, F + GABLE[2] + 0.02, (GABLE[0] + GABLE[1]) / 2 - 0.018), (X0 + 0.062, F + GABLE[3] - 0.02, (GABLE[0] + GABLE[1]) / 2 + 0.018), white)
    for y in (GABLE[2] + 0.022, GABLE[3] - 0.056):
        bar(m, (X0 + 0.028, F + y, GABLE[0] + 0.02), (X0 + 0.064, F + y + 0.034, GABLE[1] - 0.02), white, along="z")
    # The threshold, worn hollow in the middle by boots
    for k in range(6):
        t0, t1 = k / 6, (k + 1) / 6
        x = lambda t: DOOR[0] + (DOOR[1] - DOOR[0]) * t  # noqa: E731
        bar(m, (x(t0), F - 0.05, Z0 - 0.045), (x(t1), F + 0.020 - 0.012 * math.sin(math.pi * (t0 + t1) / 2), IZ0 + 0.01), mix(C["wood"], C["log"], 0.4 + 0.3 * math.sin(math.pi * (t0 + t1) / 2)), along="x")


def roof(m):
    """Felt, nailed with laths. The last strip toward the north is newer than the others and has not gone grey."""
    rng = m.rng
    middle, half, base = T.HUT[1], T.HUT_SIZE[1] / 2 + EAVE, F + HIGH + 0.06
    a, b = X0 - GABLE_OUT, X1 + GABLE_OUT
    rise = half * PITCH
    top = base + rise - EAVE * PITCH
    for s in (-1, 1):
        n = 7
        for k in range(n):
            p, q = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
            tone = shade(C["felt"], rng.uniform(0.8, 1.35) if not (s < 0 and k == 2) else 0.62)
            rows = []
            for t in (0.0, 0.33, 0.66, 1.0):
                sag = -0.018 * math.sin(math.pi * t) * rng.uniform(0.4, 1.2)
                rows.append([(x, top - rise * t + sag + 0.012, middle + s * half * t) for x in (p, q)])
            m.grid(rows if s > 0 else [r[::-1] for r in rows], lambda j, i, tone=tone: (mix(tone, C["moss"], 0.35 * max(0.0, j / 3 - 0.3) if s > 0 else 0.10 * j / 3), 0.0, 0.0), smooth=False)
            if k:
                r = 0.018
                m.face([(p - r, top + 0.034, middle), (p + r, top + 0.034, middle), (p + r, top - rise + 0.034, middle + s * half), (p - r, top - rise + 0.034, middle + s * half)][::s], shade(C["felt"], 1.5))
                for e in (-r, r):
                    m.face([(p + e, top + 0.034, middle), (p + e, top - rise + 0.034, middle + s * half), (p + e, top - rise, middle + s * half), (p + e, top, middle)], shade(C["felt"], 0.8))
        # The underside of what sticks out, boards along it, and the board at its edge
        m.face([(a, top - rise - 0.03, middle + s * half), (b, top - rise - 0.03, middle + s * half), (b, top - 0.03 - rise * (1 - EAVE / half), middle + s * (half - EAVE)), (a, top - 0.03 - rise * (1 - EAVE / half), middle + s * (half - EAVE))], shade(C["wood_old"], 0.55))
        z = middle + s * half
        bar(m, (a, top - rise - 0.10, min(z, z + s * 0.022)), (b, top - rise + 0.030, max(z, z + s * 0.022)), C["white_paint"], along="x", low=0.8, jitter=0.08)
        # Gables: a white board along each edge
        for x, o in ((a, -1), (b, 1)):
            pts = lambda off, x=x, o=o: [(x + o * off, top + 0.03, middle), (x + o * off, top - 0.11, middle), (x + o * off, top - rise - 0.11, z), (x + o * off, top - rise + 0.03, z)]  # noqa: E731
            m.face(pts(0.022), shade(C["white_paint"], rng.uniform(0.85, 1.0)))
            u, d = pts(0.0), pts(0.022)
            m.face([u[0], d[0], d[3], u[3]], shade(C["white_paint"], 0.8))
            m.face([u[1], d[1], d[2], u[2]], shade(C["white_paint"], 0.5))
            # And the soffit out to it
            inner = x - o * GABLE_OUT
            m.face([(x, top - 0.03, middle), (inner, top - 0.03, middle), (inner, top - rise - 0.03, z), (x, top - rise - 0.03, z)], shade(C["wood_old"], 0.5))


def around(m):
    """The step, the scraper, a snow shovel nobody has put away, and what hangs on the wall."""
    rng = m.rng
    middle = (DOOR[0] + DOOR[1]) / 2
    # A pallet on two blocks: the step. One of its boards is newer.
    y = F - 0.17
    for x in (middle - 0.52, middle + 0.44):
        bar(m, (x, y - 0.40, Z0 - 0.66), (x + 0.19, y - 0.022, Z0 - 0.10), shade(C["concrete"], rng.uniform(0.7, 0.95)), wood=False, low=0.6)
    for k in range(6):
        z = Z0 - 0.095 - k * 0.112
        bar(m, (middle - 0.60 + rng.uniform(-0.012, 0.012), y - 0.022, z - 0.098), (middle + 0.60 + rng.uniform(-0.012, 0.012), y, z), C["log"] if k == 2 else shade(C["wood_old"], rng.uniform(0.75, 1.0)), along="x")
    # A board to paint a name on, over the door
    bar(m, (middle - 0.56, F + 2.125, Z0 - 0.066), (middle + 0.56, F + 2.275, Z0 - 0.046), shade(C["white_paint"], 1.08), along="x", low=0.88)
    # A lamp beside the door, in a cage. The moths of thirty summers are in it.
    x, y, z = DOOR[1] + 0.30, F + 1.86, Z0 - 0.022
    bar(m, (x - 0.05, y - 0.06, z - 0.035), (x + 0.05, y + 0.06, z), C["black"], wood=False)
    lathe(m, (x, y - 0.16, z - 0.09), [(0, 0.012), (0.02, 0.042), (0.10, 0.050), (0.14, 0.040)], shade(C["white_paint"], 0.8), sides=10)
    lathe(m, (x, y - 0.02, z - 0.09), [(0, 0.056), (0.03, 0.050), (0.05, 0.02)], C["black"], sides=10)
    # The horn that they call out the starts with, up on the gable toward the depot, and its wire along the eaves
    h = (X1 + 0.06, F + 2.12, Z0 + 0.62)
    bar(m, (h[0] - 0.06, h[1] - 0.10, h[2] - 0.03), (h[0] + 0.04, h[1] + 0.10, h[2] + 0.03), shade(C["steel"], 0.5), wood=False)
    rows = [[(h[0] + 0.04 + d, h[1] - 0.10 * d + r * math.sin(2 * math.pi * k / 14), h[2] - 0.25 * d + r * math.cos(2 * math.pi * k / 14)) for k in range(15)] for d, r in ((0.0, 0.035), (0.10, 0.042), (0.20, 0.075), (0.30, 0.150), (0.305, 0.152))]
    m.grid(rows, lambda j, i: (shade(C["white_paint"], 0.72), 0.0, 0.0))
    m.stick((h[0] + 0.05, h[1], h[2]), (h[0] + 0.22, h[1] - 0.02, h[2] - 0.05), 0.030, 0.012, shade(C["steel"], 0.4), 8)
    # A water butt at the corner, a barrow's wheel, two pallets on end behind the hut, and firewood that is for the barrel
    bx, bz = X1 + 0.42, Z1 - 0.35
    g = T.one(bx, bz)
    lathe(m, (bx, g - 0.04, bz), [(0, 0.26), (0.30, 0.31), (0.78, 0.28), (0.80, 0.295), (0.82, 0.27), (0.70, 0.25)], [shade(C["blue_box"], k) for k in (0.6, 1.0, 1.1, 1.2, 1.1, 0.12)], sides=16)
    m.face([(bx + 0.25 * math.cos(k * math.pi / 8), g + 0.62, bz + 0.25 * math.sin(k * math.pi / 8)) for k in range(16)], (0.02, 0.022, 0.024))
    for n, (px, lean) in enumerate(((X0 + 1.1, 0.16), (X0 + 1.22, 0.22))):
        for k in range(7):
            x0 = px + k * 0.165
            g = T.one(px + 0.6, Z1 + 0.3)
            p = lambda u, v, w, x0=x0, g=g, n=n, lean=lean: (x0 + u, g - 0.03 + v, Z1 + 0.06 + n * 0.17 + lean * (1.2 - v) / 1.2 + w)  # noqa: E731
            tone = shade(C["wood_old"], rng.uniform(0.7, 1.1))
            m.face([p(0, 0, 0), p(0.10, 0, 0), p(0.10, 1.2, 0), p(0, 1.2, 0)], [shade(tone, 0.6)] * 2 + [tone] * 2)
        for v in (0.08, 0.60, 1.12):
            m.face([(px, g - 0.03 + v + e, Z1 + 0.09 + n * 0.17 + lean * (1.2 - v) / 1.2) if left else (px + 1.09, g - 0.03 + v + e, Z1 + 0.09 + n * 0.17 + lean * (1.2 - v) / 1.2) for left, e in ((True, -0.05), (False, -0.05), (False, 0.05), (True, 0.05))], shade(C["wood_old"], 0.6))
    # The shovel
    sx, sz = DOOR[0] - 0.36, Z0 - 0.02
    g = T.one(sx, sz - 0.2)
    m.stick((sx, g + 0.34, sz - 0.17), (sx - 0.03, g + 1.52, sz - 0.045), 0.016, 0.015, C["log"], 6)
    m.stick((sx - 0.09, g + 1.52, sz - 0.05), (sx + 0.03, g + 1.53, sz - 0.05), 0.014, 0.014, C["log"], 6)
    m.face([(sx - 0.20, g + 0.02, sz - 0.24), (sx + 0.24, g + 0.03, sz - 0.24), (sx + 0.22, g + 0.44, sz - 0.15), (sx - 0.18, g + 0.43, sz - 0.15)], [shade(C["orange"], 0.8)] * 2 + [C["orange"]] * 2)


# ---------------------------------------------------------------- inside

def shell(m):
    """Pine board on the walls, varnished once, darker as high as people lean. A lino floor that was a kitchen's."""
    rng = m.rng
    top = F + HIGH
    def wall(name, a0, a1, holes):
        n = round((a1 - a0) / 0.118)
        for k in range(n):
            p, q = a0 + (a1 - a0) * k / n, a0 + (a1 - a0) * (k + 1) / n
            cuts = [(F, top)]
            for h in holes:
                if (p + q) / 2 > h[0] and (p + q) / 2 < h[1]:
                    cuts = ([(F, F + h[2])] if h[2] > 0 else []) + [(F + h[3], top)]
            tone, seed = shade(C["inner"], rng.uniform(0.84, 1.12)), rng.uniform(0, 9)
            for y0, y1 in cuts:
                marks = [y0] + [y for y in (F + 0.10, F + 0.95, F + 1.35) if y0 < y < y1] + [y1]
                for lo, hi in zip(marks[:-1], marks[1:]):
                    at = lambda along, y, off=0.0: {"N": (along, y, IZ0 + off), "S": (along, y, IZ1 - off), "W": (IX0 + off, y, along), "E": (IX1 - off, y, along)}[name]  # noqa: E731
                    def seen(y, edge):
                        dirt = 0.55 if y <= F + 0.001 else (0.78 if y < F + 1.0 else 1.0)
                        near = min(1.0, 0.55 + 0.9 * min(along - a0, a1 - along) / 0.5) if edge else 1.0
                        return shade(mix(C["inner_low"], tone, dirt), 0.85 + 0.15 * near)
                    along = (p + q) / 2
                    pts = [at(p + 0.003, lo), at(q - 0.003, lo), at(q - 0.003, hi), at(p + 0.003, hi)]
                    first = len(m.verts)
                    m.verts.extend(pts)
                    m.faces.append((first, first + 1, first + 2, first + 3))
                    m.paint.append([(seen(y[1], True), 20.0 + u, y[1] + seed) for u, y in zip((0.0, q - p, q - p, 0.0), pts)])
                    m.smooth.append(False)
                    # What is dark between two boards
                    m.face([at(q - 0.003, lo, -0.004), at(q + 0.003, lo, -0.004), at(q + 0.003, hi, -0.004), at(q - 0.003, hi, -0.004)], shade(C["inner_low"], 0.22), hold=0.9)
    # Wide holes end between two boards: the casing covers the rest.
    wall("N", IX0, IX1, [DOOR, WINDOW])
    wall("S", IX0, IX1, [])
    wall("W", IZ0, IZ1, [GABLE])
    wall("E", IZ0, IZ1, [])
    # Casings inside
    white = shade(C["white_paint"], 0.95)
    for h, name in ((DOOR, "N"), (WINDOW, "N"), (GABLE, "W")):
        w = 0.075
        for p, q, y0, y1 in ((h[0] - w, h[0] + 0.004, h[2], h[3] + w), (h[1] - 0.004, h[1] + w, h[2], h[3] + w), (h[0], h[1], h[3] - 0.004, h[3] + w)):
            lo, hi = ((p, F + y0, IZ0), (q, F + y1, IZ0 + 0.018)) if name == "N" else ((IX0, F + y0, p), (IX0 + 0.018, F + y1, q))
            bar(m, lo, hi, white, along="y" if y1 - y0 > 0.5 else ("x" if name == "N" else "z"))
        if h[2] > 0:
            lo, hi = ((h[0] - w, F + h[2] - 0.028, IZ0 - 0.05), (h[1] + w, F + h[2] + 0.002, IZ0 + 0.10)) if name == "N" else ((IX0 - 0.05, F + h[2] - 0.028, h[0] - w), (IX0 + 0.10, F + h[2] + 0.002, h[1] + w))
            bar(m, lo, hi, white, along="x" if name == "N" else "z")
    # The floor: squares of lino, brown and beige, worn through where the door opens and by the table
    s, seen = 0.332, 0
    for i in range(math.ceil((IX1 - IX0) / s)):
        for j in range(math.ceil((IZ1 - IZ0) / s)):
            x0, z0 = IX0 + i * s, IZ0 + j * s
            x1, z1 = min(x0 + s, IX1), min(z0 + s, IZ1)
            tone = shade(C["floor_paint"] if (i + j) % 2 else mix(C["floor_paint"], C["inner"], 0.55), rng.uniform(0.86, 1.08))
            def floor(x, z):
                worn = max(math.exp(-((x + 54.2) ** 2 + (z - 24.6) ** 2) / 0.5), 0.7 * math.exp(-((x + 56.9) ** 2 / 1.4 + (z - 25.25) ** 2 / 0.10)))
                by_wall = min(1.0, 0.45 + min(x - IX0, IX1 - x, z - IZ0, IZ1 - z) / 0.35)
                return shade(mix(tone, C["masonite"], 0.75 * worn), by_wall)
            pts = [(x0, F, z1), (x1, F, z1), (x1, F, z0), (x0, F, z0)]
            m.face(pts, [floor(p[0], p[2]) for p in pts], hold=0.55)
    # The ceiling: fibre boards with laths, and the brown ring from the winter when the felt had come off
    n = 5
    for i in range(n):
        for j in range(3):
            x0, x1 = IX0 + (IX1 - IX0) * i / n, IX0 + (IX1 - IX0) * (i + 1) / n
            z0, z1 = IZ0 + (IZ1 - IZ0) * j / 3, IZ0 + (IZ1 - IZ0) * (j + 1) / 3
            m.face([(x0, top, z0), (x1, top, z0), (x1, top, z1), (x0, top, z1)], shade(C["ceiling"], rng.uniform(0.93, 1.03)), hold=0.95)
    for i in range(1, n):
        x = IX0 + (IX1 - IX0) * i / n
        bar(m, (x - 0.018, top - 0.010, IZ0), (x + 0.018, top, IZ1), shade(C["ceiling"], 0.86), along="z")
    for j in (1, 2):
        z = IZ0 + (IZ1 - IZ0) * j / 3
        bar(m, (IX0, top - 0.009, z - 0.018), (IX1, top, z + 0.018), shade(C["ceiling"], 0.86), along="x")
    wet = (-57.9, 27.1)
    ring = lambda r, wob: [(wet[0] + r * (1 + wob * math.sin(3 * a + 1)) * math.cos(a), top - 0.001, wet[1] + 0.8 * r * (1 + wob * math.cos(2 * a)) * math.sin(a)) for a in (2 * math.pi * k / 20 for k in range(21))]  # noqa: E731
    clean = shade(C["ceiling"], 0.98)
    tones = [clean, mix(clean, C["masonite"], 0.20), mix(clean, C["masonite"], 0.55), clean]
    m.grid([ring(r, 0.12) for r in (0.03, 0.34, 0.42, 0.45)], lambda j, i: (tones[j], 0.0, 0.95))


def table(m):
    """A door on two trestles, under the window. An oilcloth is nailed round its edge."""
    x0, x1, z0, z1, y = -57.86, -56.02, IZ0 + 0.06, IZ0 + 0.80, F + 0.735
    bar(m, (x0, y - 0.034, z0), (x1, y - 0.002, z1), C["inner_low"], along="x")
    n = 18
    for i in range(n):
        for j in range(8):
            a0, a1, b0, b1 = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n, z0 + (z1 - z0) * j / 8, z0 + (z1 - z0) * (j + 1) / 8
            tone = [C["white_paint"], mix(C["white_paint"], C["old_red"], 0.5), C["old_red"]][(i % 2) + (j % 2)]
            m.face([(a0, y, b1), (a1, y, b1), (a1, y, b0), (a0, y, b0)], shade(tone, 0.80), hold=0.28)
            if j == 7:
                m.face([(a0, y - 0.05, b1 + 0.004), (a1, y - 0.05, b1 + 0.004), (a1, y, b1), (a0, y, b1)], shade(tone, 0.55), hold=0.3)
    for x in (x0 + 0.22, x1 - 0.22):
        for z in (z0 + 0.06, z1 - 0.06):
            for s in (-1, 1):
                m.stick((x + s * 0.13, F, z), (x + s * 0.02, y - 0.034, z), 0.018, 0.018, C["log"], 4, 0.8)
        m.stick((x, y - 0.06, z0 + 0.03), (x, y - 0.06, z1 - 0.03), 0.030, 0.030, C["log"], 4, 0.8)
    # The rings of cups that have stood there
    for x, z, r in ((-57.10, IZ0 + 0.62, 0.040), (-57.03, IZ0 + 0.60, 0.038), (-56.42, IZ0 + 0.30, 0.041), (-57.62, IZ0 + 0.44, 0.039)):
        rows = [[(x + q * math.cos(2 * math.pi * k / 20), y + 0.0006, z + q * math.sin(2 * math.pi * k / 20)) for k in range(16)] for q in (r - 0.003, r)]
        m.grid(rows, lambda j, i: (shade(C["masonite"], 0.7), 0.0, 0.4))


def bench(m):
    """Along the west wall and round the corner: what was a pew in a mission house in Kungsgården."""
    seat, tone = F + 0.45, mix(C["masonite"], C["inner_low"], 0.4)
    bar(m, (IX0 + 0.02, seat - 0.032, IZ1 - 0.42), (IX0 + 2.46, seat, IZ1 - 0.04), tone, along="x", jitter=0.05)
    bar(m, (IX0 + 0.02, seat + 0.16, IZ1 - 0.045), (IX0 + 2.46, seat + 0.42, IZ1 - 0.020), tone, along="x")
    for x in (IX0 + 0.05, IX0 + 1.22, IX0 + 2.40):
        bar(m, (x, F, IZ1 - 0.40), (x + 0.035, seat - 0.032, IZ1 - 0.06), shade(tone, 0.9), low=0.7)
        bar(m, (x, seat, IZ1 - 0.10), (x + 0.035, seat + 0.46, IZ1 - 0.02), shade(tone, 0.95))
    # Two cushions, crocheted by somebody's mother, and one that is only foam
    for x, c, w in ((IX0 + 0.46, C["cloth"], 0.40), (IX0 + 0.98, C["orange"], 0.38), (IX0 + 1.88, C["rope"], 0.42)):
        rows = [[(x + w / 2 * u * (1 if v < 0.99 else 0.86), seat + h, IZ1 - 0.23 + 0.17 * s * (1 if v < 0.99 else 0.84)) for u, s in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))] for v, h in ((0, 0.0), (0.5, 0.026), (1.0, 0.045))]
        m.grid(rows[::-1], lambda j, i, c=c: (shade(c, 1.0 - 0.18 * j), 0.0, 1.0), smooth=False)
        m.face(rows[-1][:4][::-1], shade(c, 1.05), hold=0.99)


def wall_with_router(m):
    """Straight ahead when one comes in, on the south wall: the extinguisher to the left, the shelf, the list to the right."""
    z = IZ1
    # The shelf, on two iron brackets. It was made for a radio.
    bar(m, (-54.56, F + 1.222, z - 0.215), (-53.86, F + 1.240, z - 0.004), C["inner_low"], along="x")
    for x in (-54.46, -53.97):
        bar(m, (x, F + 1.05, z - 0.006), (x + 0.018, F + 1.222, z - 0.002), shade(C["steel"], 0.6), wood=False, rough=1.45)
        bar(m, (x, F + 1.216, z - 0.17), (x + 0.018, F + 1.222, z - 0.004), shade(C["steel"], 0.6), wood=False, rough=1.45)
        m.face([(x + 0.009, F + 1.075, z - 0.006), (x + 0.009, F + 1.063, z - 0.006), (x + 0.009, F + 1.205, z - 0.150), (x + 0.009, F + 1.217, z - 0.150)], shade(C["steel"], 0.6), hold=1.45)
    # The extinguisher: six kilos of powder, on a hook. The card on it has room for more years than have been written there.
    x, y = -53.50, F + 0.78
    red = C["extinguisher"]
    lathe(m, (x, y, z - 0.092), [(0.0, 0.050), (0.012, 0.070), (0.03, 0.076), (0.36, 0.076), (0.40, 0.066), (0.425, 0.040), (0.435, 0.022)], [shade(red, 0.35), shade(red, 0.5), red, red, red, red, shade(C["black"], 1.2)], 0.24, 20)
    lathe(m, (x, y + 0.43, z - 0.092), [(0, 0.020), (0.03, 0.020), (0.035, 0.016), (0.06, 0.016)], C["brass"], 1.35, 12)
    m.stick((x - 0.02, y + 0.478, z - 0.092), (x + 0.105, y + 0.515, z - 0.092), 0.010, 0.008, C["black"], 6, 0.5)
    m.stick((x - 0.01, y + 0.462, z - 0.092), (x + 0.100, y + 0.470, z - 0.092), 0.009, 0.007, C["black"], 6, 0.5)
    hose = [(x - 0.02, y + 0.455, z - 0.092), (x - 0.075, y + 0.445, z - 0.10), (x - 0.105, y + 0.36, z - 0.105), (x - 0.100, y + 0.20, z - 0.108), (x - 0.092, y + 0.06, z - 0.105)]
    m.path(hose, 0.010, C["black"], 7)
    m.stick(hose[-1], add(hose[-1], (0.004, -0.09, 0.0)), 0.011, 0.018, C["black"], 8, 0.5)
    lathe(m, (x, y + 0.13, z - 0.092), [(0, 0.0766), (0.15, 0.0766)], C["paper"], 0.5, 20)
    for k, w in enumerate((0.046, 0.060, 0.052, 0.058, 0.030)):
        yy = y + 0.255 - k * 0.022
        lines = [[(x + 0.0772 * math.sin(a), v, z - 0.092 - 0.0772 * math.cos(a)) for a in (t * w / 0.0772 for t in (-1, -0.5, 0, 0.5, 1))] for v in (yy, yy + (0.012 if k == 0 else 0.005))]
        m.grid(lines, lambda j, i, k=k: (red if k == 0 else C["ink"], 0.0, 0.5))
    bar(m, (x - 0.03, y + 0.30, z - 0.02), (x + 0.03, y + 0.44, z - 0.001), C["black"], wood=False, rough=0.5)
    card = tilted((x + 0.052, y + 0.40, z - 0.175), 4)
    m.face([card(-0.028, -0.13), card(0.028, -0.13), card(0.028, 0), card(-0.028, 0)], shade(C["paper"], 0.9), hold=0.9)
    m.stick((x + 0.010, y + 0.47, z - 0.105), (x + 0.050, y + 0.398, z - 0.175), 0.0012, 0.0012, C["rope"], 4, 0.9)
    # Its sign: white on red, up where smoke hides it
    bar(m, (x - 0.075, F + 1.62, z - 0.004), (x + 0.075, F + 1.77, z - 0.001), red, wood=False, rough=0.4)
    lathe(m, (x - 0.012, F + 1.645, z - 0.006), [(0, 0.020), (0.070, 0.020), (0.085, 0.008), (0.098, 0.008)], C["white_paint"], 0.5, 4)
    # Lasse's list hangs on a cork board of its own. The words are put there by the builder. A pen on a string, which was the bank's.
    bar(m, (-55.30, F + 1.16, z - 0.012), (-54.78, F + 1.76, z - 0.002), C["cork"], wood=False, rough=0.98)
    for a, b, c, d in ((-55.32, -54.76, 1.14, 1.165), (-55.32, -54.76, 1.755, 1.78), (-55.32, -55.295, 1.14, 1.78), (-54.785, -54.76, 1.14, 1.78)):
        bar(m, (a, F + c, z - 0.018), (b, F + d, z - 0.002), C["inner_low"], along="x" if b - a > 0.1 else "y")
    page = tilted((-55.045, F + 1.475, z - 0.0135), 180)
    m.face([page(-0.148, -0.21), page(0.148, -0.21), page(0.150, 0.207), page(-0.150, 0.21)], C["paper"], hold=0.9)
    for x, y, c in ((-55.180, 1.668, "old_red"), (-54.912, 1.664, "blue_box")):
        lathe(m, (x, F + y, z - 0.020), [(0, 0.001), (0.002, 0.007), (0.010, 0.007), (0.012, 0.001)], C[c], 0.35, 8)
    note = tilted((-54.850, F + 1.245, z - 0.0145), 186)
    m.face([note(-0.045, -0.03), note(0.045, -0.03), note(0.045, 0.035), note(-0.045, 0.035)], mix(C["paper"], C["cloth"], 0.2), hold=0.9)
    m.path([(-54.80, F + 1.15, z - 0.02), (-54.795, F + 1.02, z - 0.022), (-54.790, F + 0.93, z - 0.02)], 0.0012, C["steel"], 4)
    m.stick((-54.790, F + 0.93, z - 0.02), (-54.787, F + 0.80, z - 0.018), 0.0045, 0.0040, C["blue_box"], 7, 0.3)


def cups_and_pictures(m):
    """What the club has won, on a shelf over the pew: fewer cups than the shelf was made for, and pictures of cars that no longer exist."""
    z, rng = IZ1, m.rng
    y = F + 1.52
    bar(m, (IX0 + 0.16, y - 0.020, z - 0.19), (IX0 + 2.30, y, z - 0.004), C["inner_low"], along="x")
    for x in (IX0 + 0.34, IX0 + 2.08):
        bar(m, (x, y - 0.13, z - 0.03), (x + 0.03, y - 0.020, z - 0.004), C["inner_low"])
        bar(m, (x, y - 0.05, z - 0.16), (x + 0.03, y - 0.020, z - 0.004), C["inner_low"], along="z")
    for x, h, metal, handles in ((0.36, 0.30, "silver", True), (0.60, 0.17, "brass", False), (0.79, 0.21, "silver", True), (1.42, 0.15, "brass", True), (1.58, 0.38, "brass", True)):
        x = IX0 + x
        d = z - 0.095 - rng.uniform(0, 0.02)
        k = h / 0.30
        bar(m, (x - 0.045 * k ** 0.5, y, d - 0.045 * k ** 0.5), (x + 0.045 * k ** 0.5, y + 0.05 * k, d + 0.045 * k ** 0.5), C["black"] if metal == "silver" else C["masonite"], wood=False, rough=0.3)
        c = C[metal]
        lathe(m, (x, y + 0.05 * k, d), [(0.0, 0.034 * k), (0.012 * k, 0.030 * k), (0.030 * k, 0.010 * k), (0.090 * k, 0.009 * k), (0.110 * k, 0.026 * k), (0.170 * k, 0.050 * k), (0.250 * k, 0.056 * k), (0.254 * k, 0.050 * k), (0.180 * k, 0.040 * k)], [c] * 7 + [shade(c, 0.6), shade(c, 0.15)], 1.25, 14)
        if handles:
            for s in (-1, 1):
                pts = [(x + s * u * k, y + v * k, d) for u, v in ((0.048, 0.285), (0.078, 0.280), (0.086, 0.235), (0.066, 0.190), (0.040, 0.180))]
                m.path(pts, 0.0045 * k, c, 5)
        m.face([(x - 0.030 * k, y + 0.012 * k, d - 0.0455 * k ** 0.5), (x + 0.030 * k, y + 0.012 * k, d - 0.0455 * k ** 0.5), (x + 0.030 * k, y + 0.036 * k, d - 0.0455 * k ** 0.5), (x - 0.030 * k, y + 0.036 * k, d - 0.0455 * k ** 0.5)], shade(C["brass"], 1.1), hold=1.3)
    # A helmet from the sixties, and the lid of a gear box with 1981 painted on it
    x, d = IX0 + 1.98, z - 0.10
    lathe(m, (x, y, d), [(0.0, 0.092), (0.05, 0.104), (0.10, 0.102), (0.15, 0.080), (0.18, 0.045), (0.19, 0.005)], [C["black"], C["white_paint"], C["white_paint"], C["old_red"], C["white_paint"], C["white_paint"]], 0.22, 16)
    # Pictures. Cars as one remembers them, from the side, in the mud. No two frames alike, and one has slid down in its frame.
    for n, (x, h, w, t, frame, paint) in enumerate(((0.52, 1.98, 0.30, 0.21, "black", "old_red"), (0.93, 2.02, 0.21, 0.27, "inner_low", "blue_box"), (1.32, 1.95, 0.27, 0.20, "brass", "ochre"), (1.75, 2.00, 0.24, 0.18, "black", "white_paint"))):
        x, yy, lean = IX0 + x, F + h, (0.6, -1.5, 0.2, 2.6)[n]
        a = math.radians(lean)
        p = lambda u, v, w0=0.0, x=x, yy=yy, a=a: (x - (u * math.cos(a) - v * math.sin(a)), yy + u * math.sin(a) + v * math.cos(a), z - 0.012 - w0)  # noqa: E731
        q = lambda pts, c, up=0.0, r=0.35: m.face([p(u, v, up) for u, v in pts], c, hold=r)  # noqa: E731
        q([(-w / 2, -t / 2), (w / 2, -t / 2), (w / 2, t / 2), (-w / 2, t / 2)], C[frame], 0.0)
        for s in (-1, 1):
            m.face([p(s * w / 2, -t / 2, 0), p(s * w / 2, t / 2, 0), p(s * w / 2, t / 2, -0.011), p(s * w / 2, -t / 2, -0.011)], shade(C[frame], 0.6), hold=0.4)
        m.face([p(-w / 2, -t / 2, 0), p(w / 2, -t / 2, 0), p(w / 2, -t / 2, -0.011), p(-w / 2, -t / 2, -0.011)], shade(C[frame], 0.5), hold=0.4)
        k = 0.012
        iw, it = w / 2 - k, t / 2 - k
        faded = 0.25 + 0.12 * n
        sky, mud, wood = mix(C["haze"] if "haze" in C else (0.55, 0.60, 0.60), C["paper"], faded), mix(C["sand"], C["paper"], faded * 0.7), mix(C["spruce"], C["paper"], faded * 0.7)
        q([(-iw, -it), (iw, -it), (iw, -it * 0.15), (-iw, -it * 0.05)], mud, 0.0006)
        q([(-iw, -it * 0.05), (iw, -it * 0.15), (iw, it * 0.5), (-iw * 0.3, it * 0.35), (-iw, it * 0.55)], wood, 0.0006)
        q([(-iw, it * 0.55), (-iw * 0.3, it * 0.35), (iw, it * 0.5), (iw, it), (-iw, it)], sky, 0.0006)
        s, tone = min(iw, it * 1.3) * 0.80, mix(C[paint], C["paper"], faded * 0.6)
        q([(-s, -0.30 * s), (s, -0.34 * s), (s * 0.98, 0.0), (0.46 * s, 0.07 * s), (0.20 * s, 0.38 * s), (-0.52 * s, 0.38 * s), (-0.80 * s, 0.05 * s), (-s, 0.02 * s)], tone, 0.0012)
        q([(0.36 * s, 0.07 * s), (0.15 * s, 0.32 * s), (-0.12 * s, 0.32 * s), (-0.12 * s, 0.07 * s)], shade(wood, 0.5), 0.0018)
        q([(-0.18 * s, 0.07 * s), (-0.18 * s, 0.32 * s), (-0.48 * s, 0.32 * s), (-0.68 * s, 0.07 * s)], shade(wood, 0.5), 0.0018)
        for u in (-0.58, 0.60):
            q([(s * (u + 0.19 * math.cos(b * math.pi / 5)), s * (-0.32 + 0.19 * math.sin(b * math.pi / 5))) for b in range(10)], C["black"], 0.0020)
        q([(-0.30 * s, -0.20 * s), (0.06 * s, -0.20 * s), (0.06 * s, 0.03 * s), (-0.30 * s, 0.03 * s)], C["paper"], 0.0018)


def map_of_the_track(m):
    """On the east wall: the track as somebody drew it for the insurance, on the back of a wallpaper. The third corner has got a cross for each time."""
    x, y, z, w, h = IX1 - 0.004, F + 1.50, 25.55, 1.10, 0.74
    p = lambda u, v, up=0.0: (x - up, y + v, z + u)  # noqa: E731
    m.face([p(-w / 2, -h / 2), p(w / 2, -h / 2 + 0.01), p(w / 2, h / 2), p(-w / 2, h / 2 - 0.006)], C["paper"], hold=0.92)
    for u, v in ((-w / 2 + 0.03, h / 2 - 0.03), (w / 2 - 0.03, h / 2 - 0.03), (-w / 2 + 0.03, -h / 2 + 0.03)):
        m.face([p(u + 0.024 * a - 0.012 * b, v + 0.012 * a + 0.014 * b, 0.0015) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], shade(C["paper"], 0.80), hold=0.35)
    # North is up on it. Whoever looks at an east wall has north to the left, so the paper is turned as papers are: it is the track as it is, drawn.
    scale = 0.0062
    line = [((float(q[0]) + 7.0) * scale, -(float(q[1]) + 38.0) * scale) for q in T.TRACK.at[::6]]
    line.append(line[0])
    def pen(points, wide, colour, up=0.001):
        for (a, b), (c, d) in zip(points[:-1], points[1:]):
            n = math.hypot(c - a, d - b) or 1
            ox, oy = -(d - b) / n * wide / 2, (c - a) / n * wide / 2
            m.face([p(a + ox, b + oy, up), p(c + ox, d + oy, up), p(c - ox, d - oy, up), p(a - ox, b - oy, up)], colour, hold=0.8)
    for off in (-T.WIDE, T.WIDE):
        edge = []
        for s in range(0, int(T.TRACK.long), 4):
            ex, ez = T.TRACK.place(float(s), off)
            edge.append(((float(ex[0]) + 7.0) * scale, -(float(ez[0]) + 38.0) * scale))
        pen(edge + edge[:1], 0.004, C["ink"])
    pen([(7.0 * scale, -(-10.0 + 38.0) * scale), (7.0 * scale, -(-20.0 + 38.0) * scale)], 0.006, C["old_red"])
    for k, (a, b) in enumerate(((40.0, -20.5), (42.6, -18.6), (37.4, -17.8), (44.0, -22.6), (39.2, -15.6))):
        u, v, r = (a + 7.0) * scale, -(b + 38.0) * scale, 0.010 + 0.002 * (k % 3)
        pen([(u - r, v - r), (u + r, v + r)], 0.0035, C["old_red"], 0.0016)
        pen([(u - r, v + r), (u + r, v - r)], 0.0035, C["old_red"], 0.0016)
    ditch = [((float(q[0]) + 7.0) * scale, -(float(q[1]) + 38.0) * scale) for q in T.DITCH.at[20:-20:10]]
    pen([q for q in ditch if abs(q[0]) < w / 2 - 0.04], 0.005, C["blue_box"])


def corners(m):
    """What stands in the corners: flags, cones, a box of number plates, tins, a drum for the lime, the heater."""
    rng = m.rng
    # Three flags rolled round their sticks, in the north-west corner
    for k, (x, z, lean, c) in enumerate(((IX0 + 0.10, IZ0 + 0.12, 0.05, "white_paint"), (IX0 + 0.17, IZ0 + 0.09, 0.02, "old_red"), (IX0 + 0.09, IZ0 + 0.20, 0.08, "ochre"))):
        a, b = (x + lean, F, z + lean * 0.5), (x - 0.03, F + 1.45 - 0.08 * k, z - 0.04)
        m.stick(a, b, 0.011, 0.011, C["log"], 6, 0.7)
        rows = []
        for t, r in ((0.48, 0.018), (0.56, 0.036), (0.74, 0.044), (0.92, 0.036), (0.97, 0.015)):
            rows.append([add(mix(a, b, t), (r * (1 + 0.25 * math.sin(5 * g + t * 9)) * math.cos(g), 0, r * (1 + 0.25 * math.sin(5 * g + t * 9)) * math.sin(g))) for g in (2 * math.pi * i / 12 for i in range(13))])
        m.grid(rows[::-1], lambda j, i, c=c, k=k: (shade(C["black"] if k == 0 and (i // 2 + j) % 2 else C[c], 1.0), 0.0, 0.95), smooth=False)
    # Cones, five in each other, and the one that was driven over
    x, z = IX0 + 0.30, IZ0 + 0.62
    for k in range(4):
        y = F + k * 0.055
        bar(m, (x - 0.15, y, z - 0.15), (x + 0.15, y + 0.018, z + 0.15), shade(C["orange"], 0.7), wood=False, rough=0.7)
    lathe(m, (x, F + 0.18, z), [(0, 0.105), (0.14, 0.078), (0.145, 0.078), (0.24, 0.058), (0.245, 0.058), (0.42, 0.024), (0.42, 0.001)], [C["orange"], C["orange"], C["white_paint"], C["white_paint"], C["orange"], C["orange"], C["black"]], 0.7, 14)
    # A crate with the number plates: painted plywood, on end like records in a shop
    x0, x1, z0, z1 = IX1 - 0.40, IX1 - 0.03, 26.36, 26.92
    for lo, hi, g in (((x0, F, z0), (x1, F + 0.30, z0 + 0.014), "x"), ((x0, F, z1 - 0.014), (x1, F + 0.30, z1), "x"), ((x0, F, z0), (x0 + 0.014, F + 0.30, z1), "z"), ((x1 - 0.014, F, z0), (x1, F + 0.30, z1), "z"), ((x0, F, z0), (x1, F + 0.012, z1), "x")):
        bar(m, lo, hi, C["inner_low"], along=g, jitter=0.1)
    for k in range(9):
        z = z0 + 0.05 + k * 0.052
        lean = rng.uniform(0.01, 0.05)
        c = C[("white_paint", "white_paint", "ochre", "white_paint", "old_red", "white_paint", "white_paint", "blue_box", "white_paint")[k]]
        up = rng.uniform(0.33, 0.39)
        for s in (0, 0.006):
            m.face([(x0 + 0.03, F + 0.02, z + s), (x1 - 0.03, F + 0.02, z + s), (x1 - 0.03, F + up, z + lean + s), (x0 + 0.03, F + up, z + lean + s)], shade(c, rng.uniform(0.75, 1.0)), hold=0.6)
        m.face([(x0 + 0.03, F + up, z + lean), (x1 - 0.03, F + up, z + lean), (x1 - 0.03, F + up, z + lean + 0.006), (x0 + 0.03, F + up, z + lean + 0.006)], C["log"], hold=0.7)
    # Coats' hooks by the door: nails in a board. A yellow vest, and a cap
    bar(m, (IX1 - 0.022, F + 1.62, 24.30), (IX1 - 0.001, F + 1.70, 25.86 - 0.95), C["inner_low"], along="z")
    for z in (24.38, 24.52, 24.68, 24.82):
        m.stick((IX1 - 0.02, F + 1.655, z), (IX1 - 0.075, F + 1.675, z), 0.003, 0.003, C["steel"], 5, 1.4)
    vest = mix(C["ochre"], (0.75, 0.60, 0.03), 0.8)
    rows = []
    for v, w, d in ((0.0, 0.03, 0.055), (-0.05, 0.13, 0.060), (-0.12, 0.19, 0.055), (-0.35, 0.21, 0.075), (-0.62, 0.24, 0.070)):
        rows.append([(IX1 - 0.018 - d * (0.45 + 0.55 * math.cos(4.2 * t + v * 4)) * (1 if abs(t) < 0.95 else 0.4), F + 1.665 + v, 24.68 + w * t) for t in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)])
    m.grid(rows, lambda j, i: (shade(C["steel"] if j == 3 else vest, 0.85 + 0.2 * ((i * 7 + j) % 3) / 2), 0.0, 0.9), smooth=False)
    lathe(m, (IX1 - 0.085, F + 1.60, 24.38), [(0, 0.080), (0.05, 0.085), (0.09, 0.062), (0.11, 0.01)], C["cloth"], 0.95, 12)


def panes(m):
    for pts in ([(WINDOW[0] + 0.02, F + WINDOW[2] + 0.02, Z0 + 0.046), (WINDOW[1] - 0.02, F + WINDOW[2] + 0.02, Z0 + 0.046), (WINDOW[1] - 0.02, F + WINDOW[3] - 0.02, Z0 + 0.046), (WINDOW[0] + 0.02, F + WINDOW[3] - 0.02, Z0 + 0.046)],
                [(X0 + 0.046, F + GABLE[2] + 0.02, GABLE[1] - 0.02), (X0 + 0.046, F + GABLE[2] + 0.02, GABLE[0] + 0.02), (X0 + 0.046, F + GABLE[3] - 0.02, GABLE[0] + 0.02), (X0 + 0.046, F + GABLE[3] - 0.02, GABLE[1] - 0.02)]):
        m.face(pts, C["glass"])


def leaf(m):
    """Boards on end, with two across and one from corner to corner on the inside. The hinge is at nought."""
    rng = m.rng
    wide, high = DOOR[1] - DOOR[0] - 0.012, DOOR[3] - 0.032
    n = 6
    for k in range(n):
        p, q = -0.006 - wide * (k + 1) / n, -0.006 - wide * k / n
        bar(m, (p + 0.002, 0.026, -0.014), (q - 0.002, 0.026 + high, 0.014), C["door_green"], low=0.86, jitter=0.07)
    for y in (0.24, 1.62):
        bar(m, (-wide + 0.02, y, 0.014), (-0.03, y + 0.13, 0.036), shade(C["door_green"], 0.9), along="x")
    a, b = (-wide + 0.06, 0.40), (-0.08, 1.60)
    d = 0.06
    m.face([(a[0] - d, a[1], 0.030), (a[0] + d, a[1], 0.030), (b[0] + d, b[1], 0.030), (b[0] - d, b[1], 0.030)], shade(C["door_green"], 0.84))
    for s in (-1, 1):
        m.face([(a[0] + s * d, a[1], 0.014), (a[0] + s * d, a[1], 0.030), (b[0] + s * d, b[1], 0.030), (b[0] + s * d, b[1], 0.014)], shade(C["door_green"], 0.6))
    iron = C["black"]
    for y in (0.30, 1.68):
        bar(m, (-0.40, y, 0.036), (0.0, y + 0.035, 0.041), iron, wood=False, rough=0.6)
        m.stick((0.004, y - 0.02, 0.030), (0.004, y + 0.055, 0.030), 0.009, 0.009, iron, 6, 0.6)
    # The handle, and the hasp for the padlock that has a number everybody knows
    for s in (-1, 1):
        x, z = -wide + 0.065, s * 0.016
        bar(m, (x - 0.02, 0.94, min(z, z + s * 0.006)), (x + 0.02, 1.10, max(z, z + s * 0.006)), shade(C["steel"], 0.8), wood=False, rough=1.4)
        m.stick((x, 1.04, z), (x, 1.04, z + s * 0.045), 0.008, 0.008, C["steel"], 8, 1.3)
        m.stick((x - 0.004, 1.04, z + s * 0.045), (x + 0.115, 1.035, z + s * 0.045), 0.009, 0.007, C["steel"], 8, 1.3)
    bar(m, (-wide + 0.004, 1.24, -0.020), (-wide + 0.11, 1.275, -0.014), shade(C["steel"], 0.7), wood=False, rough=1.5)


if __name__ == "__main__":
    out, inner, things, glass, door = Mesh("Outside", 201), Mesh("Shell", 202), Mesh("Inside", 203), Mesh("Panes", 204), Mesh("Leaf", 205)
    for make in (boards, casings, roof, around):
        make(out)
    shell(inner)
    for make in (table, bench, wall_with_router, cups_and_pictures, map_of_the_track, corners):
        make(things)
    panes(glass)
    leaf(door)
    save([(out, "TrackPosts"), (inner, "TrackHut"), (things, "TrackHut"), (glass, "TrackPane")], "TrackHutModel", os.path.join(OUT, "track_hut.glb"))
    save([(door, "TrackHutDoor")], "TrackHutDoor", os.path.join(OUT, "track_hut_door.glb"))
