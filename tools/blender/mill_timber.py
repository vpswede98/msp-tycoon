"""What is made of wood in the sawmill's yard, whole from every side: stacks of boards, heaps of logs, firewood.

Used by make_sawmill_outside.py. The player walks right up to all of it.
Points are room coordinates, as in outside_kit.py. Here the two numbers in a corner's UV are a place in metres:
  10 + across, up      the end of a board or a log, counted from its heart
  20 + across, along   the side of a board
  30 + around, along   bark
timber() in game/materials/shaders/outside_body.gdshaderinc draws the grain from them.
"""
import math
import random

from outside_kit import C, add, mix, shade

END, GRAIN, BARK = 10.0, 20.0, 30.0


def put(m, points, places, colour):
    """A face with a place in the wood at each corner."""
    m.face(points, colour)
    m.paint[-1] = [(c, u, v) for (c, _g, _h), (u, v) in zip(m.paint[-1], places)]


def board(m, p, u, v, w, colour, end, rng, sides=True, ends=True):
    """A length of sawn wood along u. u, v and w are pairs: from, to."""
    (u0, u1), (v0, v1), (w0, w1) = u, v, w
    seed = rng.uniform(0.0, 12.0)
    a, b = GRAIN + rng.uniform(-3, 3), v1 - v0
    c = w1 - w0
    foot = shade(colour, 0.80)
    put(m, [p(u0, v1, w1), p(u1, v1, w1), p(u1, v1, w0), p(u0, v1, w0)], [(a, seed + u0), (a, seed + u1), (a + c, seed + u1), (a + c, seed + u0)], colour)
    put(m, [p(u0, v0, w0), p(u1, v0, w0), p(u1, v0, w1), p(u0, v0, w1)], [(a, seed + u0), (a, seed + u1), (a + c, seed + u1), (a + c, seed + u0)], foot)
    if sides:
        put(m, [p(u0, v0, w1), p(u1, v0, w1), p(u1, v1, w1), p(u0, v1, w1)], [(a - b, seed + u0), (a - b, seed + u1), (a, seed + u1), (a, seed + u0)], colour)
        put(m, [p(u1, v0, w0), p(u0, v0, w0), p(u0, v1, w0), p(u1, v1, w0)], [(a + c + b, seed + u1), (a + c + b, seed + u0), (a + c, seed + u0), (a + c, seed + u1)], colour)
    if ends:
        # The heart of the log it was cut from: in the board for one out of four, else above or below it.
        hw, hv = rng.uniform(-0.05, 0.05), rng.choice((-1, 1)) * rng.uniform(0.01, 0.12)
        mw, mv = (w0 + w1) / 2 + hw, (v0 + v1) / 2 + hv
        for at, s in ((u0, 1), (u1, -1)):
            tone = shade(end, rng.uniform(0.74, 1.10))
            q = [(w0, v0), (w1, v0), (w1, v1), (w0, v1)]
            q = q if s > 0 else q[::-1]
            put(m, [p(at, y, z) for z, y in q], [(END + z - mw, y - mv) for z, y in q], tone)


def tin(m, p, u, w, top, colour, rust, rng, tilt=0.04, twist=0.0):
    """A corrugated roofing sheet that lies loose. Its waves run along w."""
    (u0, u1), (w0, w1) = u, w
    n = max(8, int((u1 - u0) / 0.05))
    n += n % 2
    rows = []
    for j in range(4):
        t = j / 3
        z = w0 + (w1 - w0) * t
        # The ends of a long sheet hang a little.
        hang = -0.05 * max(0.0, abs(t - 0.5) * 2 - 0.5) ** 2
        rows.append([p(u0 + (u1 - u0) * i / n + twist * (t - 0.5), top + 0.016 * (i % 2) + tilt * (t - 0.5) + hang, z) for i in range(n + 1)])
    spots = [[rng.random() ** 2 for _ in range(n + 1)] for _ in rows]
    m.grid(rows[::-1], lambda j, i: (mix(shade(C[colour], 0.86 + 0.16 * (i % 2)), C["rust"], min(1.0, rust * (0.4 + spots[j][i]) + (0.35 if j in (0, 3) else 0.0))), 0.0, 0.3), smooth=False)


def tarp(m, p, top, solids, colour, seed):
    """A tarpaulin over a stack. It hangs clear of the boards all round, in soft folds, and a rope goes over it.

    `solids` is what it covers. What it must hang outside of is measured from them. Returns its outline for check()."""
    rng = random.Random(seed)
    drop = 0.58
    under = [q for q in solids if q[1][1] > top - drop - 0.12]
    a = max(max(abs(q[0][0]), abs(q[0][1])) for q in under)
    b = max(max(abs(q[2][0]), abs(q[2][1])) for q in under)
    # Once round it, seen from above: a place on the edge, which way is out, how far along.
    ring, r = [], 0.05
    for su, sw, from_deg in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(4):
            t = math.radians(from_deg + 30 * k)
            ring.append((su * a, sw * b, math.cos(t), math.sin(t)))
        n = 7 if from_deg in (90, 270) else 21
        nu, nw = [(-a, b), (-a, -b), (a, -b), (a, b)][from_deg // 90]
        ou, ow = [(0, 1), (-1, 0), (0, -1), (1, 0)][from_deg // 90]
        for k in range(1, n):
            ring.append((su * a + (nu - su * a) * k / n, sw * b + (nw - sw * b) * k / n, ou, ow))
    far, last, along = 0.0, None, []
    for u, w, ou, ow in ring:
        here = (u + ou * r, w + ow * r)
        far += math.dist(here, last) if last else 0.0
        along.append(far)
        last = here
    turn = 2 * math.pi / (far + math.dist(last, (ring[0][0] + ring[0][2] * r, ring[0][1] + ring[0][3] * r)))
    levels = [(0.0, 0.0), (0.030, 0.75), (0.12, 1.0), (0.28, 1.0), (0.44, 1.0), (drop, 1.0)]
    rows, outline = [], []
    for down, out in levels:
        row = []
        for (u, w, ou, ow), s in zip(ring, along):
            fold = 0.5 + 0.5 * math.sin(turn * s * 17 + 0.8 * math.sin(turn * s * 5))
            d = r * out + down * (0.05 + 0.13 * fold)
            hem = 0.035 * math.sin(turn * s * 4 + 1.0) if down == drop else 0.0
            row.append((u + ou * d, top + 0.014 - down + hem, w + ow * d))
        outline.append(row)
        rows.append(row)
    flat = []
    for k in (0.72, 0.36):
        flat.append([(u * k, top + 0.020 + 0.010 * math.sin(u * 4 + w * 3), w * k) for u, w, _ou, _ow in ring])
    rows = flat[::-1] + rows
    closed = [[p(*q) for q in row + row[:1]] for row in rows]

    def tone(j, i):
        s = turn * along[i % len(ring)]
        fold = 0.5 + 0.5 * math.sin(s * 17 + 0.8 * math.sin(s * 5))
        base = mix(C[colour], C["dust"], 0.42 if j < 2 else (0.25 if j < 4 else 0.08))
        k = 0.95 if j < 3 else 0.72 + 0.36 * fold
        return shade(base, k), 0.0, 0.3
    m.grid(closed, tone)
    m.face([p(*q) for q in rows[0]], tone(0, 0)[0], 0.3)
    # Two ropes over it, tied to the bearers.
    for u in (-a * 0.52, a * 0.48):
        o = b + r + 0.075
        m.path([p(u - 0.03, 0.16, o), p(u, top - drop, o + 0.030), p(u, top - 0.25, o + 0.008), p(u, top - 0.05, b + r + 0.030), p(u + 0.01, top + 0.030, b * 0.96), p(u + 0.02, top + 0.040, 0.0),
                p(u + 0.02, top + 0.030, -b * 0.96), p(u + 0.03, top - 0.05, -b - r - 0.030), p(u + 0.03, top - 0.25, -o - 0.008), p(u + 0.03, top - drop, -o - 0.030), p(u + 0.05, 0.16, -o)], 0.008, C["rope"], 6)
    return outline


def stack(m, p, long, wide, layers, thick, seed, tone, cover=""):
    """Sawn boards laid to dry: bearers, and between the layers laths across. Nothing is ever put on it quite straight."""
    rng = random.Random(seed)
    solids = []
    lath, count = 0.024, max(3, int(round(wide / 0.155)))
    end = mix(C["log_end"], C[tone], 0.35)
    across = lambda u, v, w: p(w, v, -u)  # noqa: E731  what lies across the stack is written along its own length
    for u in (-long * 0.36, 0.01, long * 0.36):
        reach = (-wide / 2 - rng.uniform(0.03, 0.12), wide / 2 + rng.uniform(0.03, 0.12))
        solids.append(((u - 0.075, u + 0.075), (-0.14, 0.17), reach))
        board(m, across, reach, (-0.14, 0.17), (u - 0.075, u + 0.075), shade(C["board_grey"], rng.uniform(0.6, 0.8)), shade(C["board_grey"], 0.7), rng)
    v = 0.17
    slide = 0.0
    laths = [-0.46 * long, -0.23 * long, 0.0, 0.23 * long, 0.46 * long]
    for k in range(layers):
        slide = max(-0.03, min(0.03, slide + rng.uniform(-0.012, 0.012)))
        base = shade(C[tone], rng.uniform(0.88, 1.08))
        step = wide / count
        for i in range(count):
            w0 = -wide / 2 + step * i + slide + 0.003 + rng.uniform(0, 0.002)
            out = 0.02 if cover == "tarp" and k > layers * 0.4 else 0.06
            u0, u1 = -long / 2 + rng.uniform(-out, 0.04), long / 2 + rng.uniform(-0.04, out)
            if rng.random() < 0.035 and (cover != "tarp" or k < layers * 0.4):
                u1 += rng.uniform(0.08, 0.22)
            solids.append(((u0, u1), (v, v + thick), (w0, w0 + step - 0.008)))
            board(m, p, (u0, u1), (v, v + thick), (w0, w0 + step - 0.008), shade(base, rng.uniform(0.88, 1.10)), end, rng)
        v += thick
        if k < layers - 1:
            for u in laths:
                at = u + rng.uniform(-0.025, 0.025)
                tone_l = shade(C["board_new"], rng.uniform(0.75, 1.0))
                l0, l1 = -wide / 2 - rng.uniform(-0.005, 0.05), wide / 2 + rng.uniform(-0.005, 0.05)
                solids.append(((at - 0.022, at + 0.022), (v, v + lath), (l0, l1)))
                for a, b, s in ((l1, l0, 1), (l0, l1, -1)):
                    m.face([p(at + 0.022 * s, v, a), p(at + 0.022 * s, v, b), p(at + 0.022 * s, v + lath, b), p(at + 0.022 * s, v + lath, a)], shade(tone_l, 0.75))
                    m.face([p(at - 0.022 * s, v, a), p(at + 0.022 * s, v, a), p(at + 0.022 * s, v + lath, a), p(at - 0.022 * s, v + lath, a)], tone_l)
            v += lath
    # Inside it is dark: nobody sees through a stack, only a little way in between the layers.
    a, b, low = long / 2 - 0.42, wide / 2 - 0.30, 0.16
    dark = tuple(C["gap"]) + (0.35,)
    for (x0, z0), (x1, z1) in (((-a, b), (a, b)), ((a, b), (a, -b)), ((a, -b), (-a, -b)), ((-a, -b), (-a, b))):
        m.face([p(x0, low, z0), p(x1, low, z1), p(x1, v - 0.004, z1), p(x0, v - 0.004, z0)], dark)
    check_boxes(solids, "stack %d" % seed)
    return v, solids


def log(m, p, u, v, r, front, back, bark, end, rng, sides=12):
    """A log along w, sawn off at both ends. Thinner at the back, as it was higher up in the tree."""
    turn, bent = rng.uniform(0, 6.28), 0.0
    ring = [(math.cos(turn + 2 * math.pi * k / sides) * (0.98 + 0.02 * math.sin(3 * k + turn)), math.sin(turn + 2 * math.pi * k / sides)) for k in range(sides)]
    stops = [(front, r, 0.0), ((front + back) / 2, r * 0.95, bent), (back, r * 0.90, 0.0)]
    seed, tone = rng.uniform(-5, 5), shade(C[bark], rng.uniform(0.85, 1.25))
    naked = rng.random() < 0.18
    for (w0, r0, b0), (w1, r1, b1) in zip(stops[:-1], stops[1:]):
        for k in range(sides):
            (a0, c0), (a1, c1) = ring[k], ring[(k + 1) % sides]
            s0, s1 = r * 2 * math.pi * k / sides, r * 2 * math.pi * (k + 1) / sides
            bare = naked and k % 5 < 2
            kind = GRAIN if bare else BARK
            put(m, [p(u + b0 + a0 * r0, v + c0 * r0, w0), p(u + b1 + a0 * r1, v + c0 * r1, w1), p(u + b1 + a1 * r1, v + c1 * r1, w1), p(u + b0 + a1 * r0, v + c1 * r0, w0)],
                [(kind + s0, seed + w0), (kind + s0, seed + w1), (kind + s1, seed + w1), (kind + s1, seed + w0)], shade(C["log_heart"], 1.1) if bare else shade(tone, rng.uniform(0.9, 1.08)))
    hx, hy = rng.uniform(-0.12, 0.12) * r, rng.uniform(-0.12, 0.12) * r
    for w, rr, way in ((front, r, 1), (back, r * 0.90, -1)):
        q = ring if way > 0 else ring[::-1]
        k = 0.925
        put(m, [p(u + a * rr * k, v + c * rr * k, w) for a, c in q], [(END + a * rr * k - hx, c * rr * k - hy) for a, c in q], shade(end, rng.uniform(0.80, 1.08)))
        for i in range(sides):
            (a0, c0), (a1, c1) = q[i], q[(i + 1) % sides]
            m.face([p(u + a0 * rr, v + c0 * rr, w), p(u + a1 * rr, v + c1 * rr, w), p(u + a1 * rr * k, v + c1 * rr * k, w), p(u + a0 * rr * k, v + c0 * rr * k, w)], shade(tone, 0.55))


def logs(m, p, long, count, seed, bark):
    """Round timber in a heap. Each one lies in the hollow between two others, and touches them without going into them."""
    rng = random.Random(seed)
    row, x, laid = [], -count * 0.150, []
    for _ in range(count):
        r = rng.uniform(0.120, 0.165)
        x += r
        row.append((x, r - 0.02, r))
        x += r + 0.004
    first = row
    for level in range(6):
        laid += row
        up = []
        for (xa, ya, ra), (xb, yb, rb) in zip(row[:-1], row[1:]):
            d = math.hypot(xb - xa, yb - ya)
            r = rng.uniform(0.112, 0.160)
            while r > 0.085:
                la, lb = ra + r + 0.002, rb + r + 0.002
                if d < la + lb - 0.05:
                    t = (la * la - lb * lb + d * d) / (2 * d)
                    h = math.sqrt(max(0.0, la * la - t * t))
                    ex, ey = (xb - xa) / d, (yb - ya) / d
                    new = (xa + ex * t - ey * h, ya + ey * t + ex * h, r)
                    if all(math.hypot(new[0] - u, new[1] - v) >= r + q + 0.001 for u, v, q in laid + up):
                        up.append(new)
                        break
                r -= 0.004
        drop = rng.choice((0, 0, 1)) if level < 4 else 2
        row = up[drop:len(up) - rng.choice((0, 1))]
        if len(row) < 3:
            break
    for u, v, r in laid:
        j = rng.uniform(-0.22, 0.22)
        log(m, p, u, v, r, long / 2 + j, -long / 2 + j + rng.uniform(-0.1, 0.1), bark, C["log_end"], rng)
    # Stakes that keep it from rolling, at both ends of the logs.
    stakes = []
    for side in (-1, 1):
        edge = first[0][0] - first[0][2] - 0.079 if side < 0 else first[-1][0] + first[-1][2] + 0.079
        for w in (long * 0.36, -long * 0.30):
            r1 = 0.062
            a, b = p(edge, -0.2, w), p(edge + 0.03 * side, 1.35, w)
            stakes.append((edge, -0.2, edge + 0.03 * side, 1.35, 0.075))
            m.stick(a, b, 0.075, r1, C["pine_bark"], 8)
            ring = [add(b, (r1 * math.cos(k * math.pi / 4), 0.0, -r1 * math.sin(k * math.pi / 4))) for k in range(8)]
            put(m, ring, [(END + r1 * math.cos(k * math.pi / 4), r1 * math.sin(k * math.pi / 4)) for k in range(8)], C["log_end"])
    check_logs(laid, stakes, "logs %d" % seed)


def firewood(m, p, long, deep, high, seed):
    """Split birch between two posts, two lengths deep: quarter rounds, halves and triangles, with the bark on the round side."""
    rng = random.Random(seed)
    across = lambda u, v, w: p(w, v, -u)  # noqa: E731
    posts, pieces = [], []
    for w in (-deep * 0.32, deep * 0.32):
        board(m, p, (-long / 2 - 0.15, long / 2 + 0.15), (-0.12, 0.07), (w - 0.05, w + 0.05), shade(C["board_grey"], 0.7), shade(C["board_grey"], 0.7), rng)
    for s in (-1, 1):
        for w in (-deep * 0.30, deep * 0.30):
            at = s * (long / 2 + 0.050)
            posts.append((at - 0.035, at + 0.035))
            board(m, across, (-w - 0.035, -w + 0.035), (0.07, high + 0.05), (at - 0.035, at + 0.035), C["board_grey"], C["board_grey"], rng)
    bark, wood = shade(mix(C["white"], C["pine_bark"], 0.62), 0.62), mix(C["log_end"], C["white"], 0.12)
    dark = tuple(C["gap"]) + (0.30,)
    for s in (-1, 1):
        v = 0.074
        while v < high - 0.07:
            tall = min(rng.uniform(0.085, 0.120), high - v)
            u = -long / 2 + rng.uniform(0.0, 0.02)
            while u < long / 2 - 0.07:
                wide = min(rng.uniform(0.100, 0.165), long / 2 - u)
                kind = rng.random()

                def cell(x, y):
                    return (u + 0.0025 + (wide - 0.005) * x, v + 0.0015 + (tall - 0.004) * y)
                arc = [(math.sin(k * math.pi / 10), math.cos(k * math.pi / 10)) for k in range(6)]     # from up to right
                if kind < 0.50:
                    # A quarter lies on one flat side with its back to the left or the right, or on its back.
                    flip, turn = rng.random() < 0.5, rng.random() < 0.55
                    made = [([(0, 0)] + arc[::-1], set(range(1, 6)))]
                    if turn:
                        made = [([(x, 1 - y) for x, y in made[0][0]][::-1], set(range(0, 5)))]
                    if flip:
                        q, skin = made[0]
                        n = len(q)
                        made = [([(1 - x, y) for x, y in q][::-1], {(n - 2 - k) % n for k in skin})]
                elif kind < 0.68:
                    half = [(math.cos(k * math.pi / 8) * 0.5 + 0.5, math.sin(k * math.pi / 8)) for k in range(9)]
                    made = [(half, set(range(0, 8)))]
                    if kind < 0.60:      # on its side, or with the flat side up
                        half = [(1 - y, x) for x, y in half] if kind < 0.55 else [(1 - x, 1 - y) for x, y in half]
                        made = [(half, set(range(0, 8)))]
                else:
                    k = rng.uniform(0.35, 0.65)
                    # Two wedges side by side, one of them upside down.
                    made = [([(0, 0), (k + 0.32, 0), (k - 0.33, 1), (0, 1)], {3}), ([(k + 0.36, 0), (1, 0), (1, 1), (k - 0.29, 1)], {1})]
                    if wide < 0.125 or rng.random() < 0.4:
                        made = [([(0, 0), (1, 0), (k, 1)], {rng.choice((1, 2))})]
                for q, skin in made:
                    q = [cell(x, y) for x, y in q]
                    pieces.append((s, q))
                    face = s * (deep / 2 + rng.uniform(-0.030, 0.018))
                    back = s * 0.012
                    hx, hy = q[0] if len(q) == 7 else (sum(x for x, _ in q) / len(q), min(y for _, y in q))
                    tone = shade(wood, rng.uniform(0.66, 1.0))
                    order = list(range(len(q)))
                    shown = order if s > 0 else order[::-1]
                    put(m, [p(q[k][0], q[k][1], face) for k in shown], [(END + q[k][0] - hx, q[k][1] - hy) for k in shown], tone)
                    for k in order:
                        (x0, y0), (x1, y1) = q[k], q[(k + 1) % len(q)]
                        l = math.hypot(x1 - x0, y1 - y0)
                        side = bark if k in skin else shade(tone, 0.85)
                        near, deep_in = shade(side, 0.75), shade(side, 0.10) + (0.25,)
                        ends = [p(x1, y1, face), p(x0, y0, face), p(x0, y0, back), p(x1, y1, back)]
                        put(m, ends if s > 0 else ends[::-1], [(GRAIN + l, face), (GRAIN, face), (GRAIN, back), (GRAIN + l, back)] if s > 0 else [(GRAIN + l, back), (GRAIN, back), (GRAIN, face), (GRAIN + l, face)],
                            [near + (0.8,), near + (0.8,), deep_in, deep_in] if s > 0 else [deep_in, deep_in, near + (0.8,), near + (0.8,)])
                u += wide
            v += tall
        # Behind them it is dark, a hand in: what is seen between two pieces is never the grass on the other side.
        w = s * (deep / 2 - 0.10)
        m.face([p(-long / 2, 0.075, w), p(long / 2, 0.075, w), p(long / 2, high - 0.01, w), p(-long / 2, high - 0.01, w)], dark)
    check_pieces(pieces, posts, "firewood %d" % seed)
    return high


# ---------------------------------------------------------------- nothing goes through anything else


def wrong(text):
    raise SystemExit("TIMBER_WRONG " + text)


def check_boxes(solids, name):
    """Boards, laths and bearers of one stack. They may touch."""
    order = sorted(solids, key=lambda q: q[1][0])
    for i, a in enumerate(order):
        for b in order[i + 1:]:
            if b[1][0] >= a[1][1] - 0.0005:
                break
            if all(min(a[k][1], b[k][1]) - max(a[k][0], b[k][0]) > 0.0005 for k in range(3)):
                wrong("%s: %s goes into %s" % (name, a, b))
    print("  TIMBER_OK %s: %d boards and laths" % (name, len(solids)))


def check_logs(laid, stakes, name):
    for i, (xa, ya, ra) in enumerate(laid):
        for xb, yb, rb in laid[i + 1:]:
            if math.hypot(xa - xb, ya - yb) < ra + rb - 0.0005:
                wrong("%s: two logs at %.2f %.2f" % (name, xa, ya))
        for x0, y0, x1, y1, r in stakes:
            for k in range(32):
                t = k / 31
                if math.hypot(x0 + (x1 - x0) * t - xa, y0 + (y1 - y0) * t - ya) < r + ra:
                    wrong("%s: a stake in the log at %.2f %.2f" % (name, xa, ya))
    print("  TIMBER_OK %s: %d logs" % (name, len(laid)))


def apart(a, b):
    """Whether some line lies between two outlines that bend only outwards."""
    for q in (a, b):
        for (x0, y0), (x1, y1) in zip(q, q[1:] + q[:1]):
            nx, ny = y1 - y0, x0 - x1
            l = math.hypot(nx, ny)
            if l < 1e-6:
                continue
            pa, pb = [(x * nx + y * ny) / l for x, y in a], [(x * nx + y * ny) / l for x, y in b]
            if max(pa) <= min(pb) + 0.0003 or max(pb) <= min(pa) + 0.0003:
                return True
    return False


def check_pieces(pieces, posts, name):
    for i, (s, a) in enumerate(pieces):
        for t, b in pieces[i + 1:]:
            if s == t and not apart(a, b):
                wrong("%s: two pieces at %.2f %.2f" % ((name,) + a[0]))
        for low, high in posts:
            if max(x for x, _ in a) > low and min(x for x, _ in a) < high:
                wrong("%s: a piece in a post at %.2f" % (name, a[0][0]))
    print("  TIMBER_OK %s: %d pieces" % (name, len(pieces)))


def check_tarp(outline, solids, name):
    """Every corner of every board under it lies inside it, with a gap, at the height where it is."""
    def nearest(row, u, w):
        best, inside = 1e9, False
        for (u0, _a, w0), (u1, _b, w1) in zip(row, row[1:] + row[:1]):
            du, dw = u1 - u0, w1 - w0
            t = max(0.0, min(1.0, ((u - u0) * du + (w - w0) * dw) / max(1e-12, du * du + dw * dw)))
            best = min(best, math.hypot(u0 + du * t - u, w0 + dw * t - w))
            if (w0 > w) != (w1 > w) and u < u0 + du * (w - w0) / dw:
                inside = not inside
        return best if inside else -best
    least = 1e9
    for upper, lower in zip(outline[1:-1], outline[2:]):
        high, low = max(q[1] for q in upper), min(q[1] for q in lower)
        for us, vs, ws in solids:
            if vs[1] > low and vs[0] < high:
                for u in us:
                    for w in ws:
                        least = min(least, nearest(upper, u, w), nearest(lower, u, w))
    if least < 0.015:
        wrong("%s: a board is %.3f from the tarpaulin" % (name, least))
    print("  TIMBER_OK %s: the tarpaulin hangs %.0f mm or more outside the boards" % (name, least * 1000))
