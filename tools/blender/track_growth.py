"""One of each of what there are many of at the race track: trees, stumps, tyres, stones, straws. make_track.py says where they stand.

Each is drawn hundreds of times, so each is as few triangles as it can be and still have its own outline against the sky. y 0 is the ground.
"""
import math
import random

from outside_kit import C, add, mix, shade, sub, unit
from track_kit import Tree
from track_plan import lerp


def step(lo, hi, x):
    t = max(0.0, min(1.0, (x - lo) / (hi - lo)))
    return t * t * (3 - 2 * t)


def fir(name, seed, high, wide, whorls, arms, bare=0.07, twigs=True, ragged=0.24):
    """A Norway spruce that stands among others: whorls of boughs that hang, longest a little way up, some of them gone."""
    t, rng = Tree(name, seed), random.Random(seed)
    bark = C["bark"]
    t.stick((0, -0.4, 0), (0, high * 0.55, 0), 0.016 * high, 0.009 * high, shade(bark, 0.8), bark, 5)
    rows = 5
    for i in range(rows):
        # The dark in the middle, which keeps the sky from shining through
        a, b = bare + (0.94 - bare) * i / rows, bare + (0.94 - bare) * (i + 1) / rows
        ra, rb = wide * (1 - a) ** 0.85 * 0.42, wide * (1 - b) ** 0.85 * 0.42
        for k in range(6):
            q, r = 2 * math.pi * k / 6, 2 * math.pi * (k + 1) / 6
            t.face([(ra * math.cos(q), high * a, ra * math.sin(q)), (ra * math.cos(r), high * a, ra * math.sin(r)), (rb * math.cos(r), high * b, rb * math.sin(r)), (rb * math.cos(q), high * b, rb * math.sin(q))],
                   [(math.cos(q), 0.3, math.sin(q)), (math.cos(r), 0.3, math.sin(r)), (math.cos(r), 0.3, math.sin(r)), (math.cos(q), 0.3, math.sin(q))], C["spruce_in"] + (0.45,))
    turn = rng.uniform(0, 6)
    for i in range(whorls):
        v = min(max(bare + (0.985 - bare) * max(0.0, (i + rng.uniform(-0.25, 0.25)) / whorls) ** 0.92, bare), 0.985)
        reach = wide * (1 - v) ** 0.80 * (0.78 + 0.22 * min(1.0, (v - bare) / 0.10)) + 0.10
        count = max(4, int(round(arms * (0.55 + 0.45 * (1 - v)))))
        turn += 2.4
        for k in range(count):
            if rng.random() < 0.07:
                continue
            a = turn + 2 * math.pi * (k + rng.uniform(-0.3, 0.3)) / count
            long = reach * rng.uniform(1 - ragged, 1 + ragged * 0.6)
            out, side = (math.cos(a), 0, math.sin(a)), (-math.sin(a), 0, math.cos(a))
            fall = lerp(0.52, -0.25, step(0.45, 0.98, v)) * rng.uniform(0.75, 1.25)
            y = high * v
            half = long * rng.uniform(0.20, 0.30)
            root = (out[0] * long * 0.10, y + 0.06 * long, out[2] * long * 0.10)
            knee = add(add((0, y, 0), out, long * 0.58), (0, 1, 0), -long * fall * 0.42)
            tip = add(add((0, y, 0), out, long), (0, 1, 0), -long * fall * 0.88)
            left, right = add(add(knee, side, half), (0, 1, 0), -half * 0.55), add(add(knee, side, -half), (0, 1, 0), -half * 0.55)
            tone = shade(mix(C["spruce"], C["leaf"], 0.16), rng.uniform(0.80, 1.30))
            dark = mix(C["spruce_in"], tone, 0.30)
            up = (out[0] * 0.75, 0.75, out[2] * 0.75)
            t.face([root, left, tip], [up, add(up, side, 0.5), up], [dark + (0.5,), shade(tone, 0.86) + (0.8,), shade(tone, 1.22) + (1.0,)], [0.0, 0.5, 1.0])
            t.face([root, tip, right], [up, up, add(up, side, -0.5)], [dark + (0.5,), shade(tone, 1.22) + (1.0,), shade(tone, 0.86) + (0.8,)], [0.0, 1.0, 0.5])
            if twigs and long > 0.7:
                # What hangs from the bough, dark against the light
                for s in (-1, 1):
                    q = mix(knee, tip, rng.uniform(0.1, 0.7))
                    e = add(q, side, s * half * 0.5)
                    t.face([add(q, out, -0.12 * long), add(e, out, 0.10 * long), add(e, (0, -1, 0), long * rng.uniform(0.16, 0.30))], up, [dark + (0.6,), shade(tone, 0.7) + (0.7,), shade(tone, 0.55) + (0.6,)], 0.7)
    t.stick((0, high * 0.95, 0), (0.03, high * 1.03, 0), 0.02, 0.006, C["spruce"], C["spruce"], 3)
    return t


def pine(name, seed, high, crown, clumps, tufts=20, spikes=6):
    """A pine that has stood with others: a long bare trunk that turns red at the top, and a crown that is flat where the wind gets at it."""
    t, rng = Tree(name, seed), random.Random(seed)
    lean = (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))

    def at(v):
        k = 0.025 * high * v * v
        return (lean[0] * high * v + k * math.sin(v * 3.1 + seed), high * v, lean[1] * high * v + k * math.cos(v * 2.3 + seed))

    def bark(v):
        return mix(C["bark_pine"], C["bark_red"], step(0.30, 0.58, v))
    marks = [-0.03, 0.10, 0.28, 0.46, 0.64, 0.80, 0.93]
    for a, b in zip(marks[:-1], marks[1:]):
        t.stick(at(a), at(b), 0.0135 * high * (1 - 0.80 * max(a, 0)), 0.0135 * high * (1 - 0.80 * b), shade(bark(a), 0.9), bark(b), 6)
    for _ in range(4):
        # Dead ones, lower down
        a, p = rng.uniform(0, 6.28), at(rng.uniform(0.34, 0.58))
        t.stick(p, add(p, (math.cos(a), rng.uniform(-0.1, 0.25), math.sin(a)), rng.uniform(0.5, 1.4)), 0.025, 0.008, C["bark"], C["bark"], 3)
    for i in range(clumps):
        v = lerp(0.56, 1.0, ((i + 0.6) / clumps) ** 0.8)
        a = i * 2.4 + rng.uniform(-0.5, 0.5)
        distance = crown * math.sin(math.pi * min(1.0, 0.22 + 0.78 * (1.02 - v) / 0.46)) * rng.uniform(0.40, 0.85)
        base = at(min(v, 0.95) - 0.05)
        c = add(base, (math.cos(a) * distance, high * 0.045 + 0.30 * distance, math.sin(a) * distance))
        t.stick(base, c, 0.050, 0.016, C["bark_red"], shade(C["bark_red"], 0.7), 3)
        brushes(t, rng, c, crown * rng.uniform(0.46, 0.68), tufts, spikes)
    return t


def brushes(t, rng, c, r, tufts, spikes):
    """The end of a pine's bough: a dark heart, and round it needles in brushes that all want upward. The sky is seen between them."""
    tone = mix(shade(C["pine"], rng.uniform(1.0, 1.4)), C["leaf"], 0.18)
    dark = mix(C["pine_in"], tone, 0.30)
    heart = [(math.cos(k * 1.571 + r) * r * 0.50, -0.04 * r, math.sin(k * 1.571 + r) * r * 0.50) for k in range(4)]
    for k in range(4):
        p, q = add(c, heart[k]), add(c, heart[(k + 1) % 4])
        n = unit(add(heart[k], heart[(k + 1) % 4]))
        t.face([add(c, (0, r * 0.34, 0)), p, q], [(0, 1, 0), add(n, (0, 0.6, 0)), add(n, (0, 0.6, 0))], [shade(tone, 0.75) + (0.8,), dark + (0.7,), dark + (0.7,)], [0.3, 0.5, 0.5])
        t.face([add(c, (0, -r * 0.22, 0)), q, p], [(0, -0.6, 0), n, n], [dark + (0.5,), dark + (0.6,), dark + (0.6,)], [0.3, 0.5, 0.5])
    for k in range(tufts):
        up = lerp(-0.30, 0.98, ((k + 0.5) / tufts))
        q = k * 2.4 + rng.uniform(-0.3, 0.3)
        flat = math.sqrt(max(0.0, 1 - up * up))
        out = (math.cos(q) * flat, up, math.sin(q) * flat)
        root = add(c, (out[0] * r * 0.42, out[1] * r * 0.30, out[2] * r * 0.42))
        ahead = unit((out[0], out[1] * 0.55 + 0.28, out[2]))
        side = unit((-out[2], rng.uniform(-0.35, 0.35), out[0]) if flat > 0.1 else (1, 0, rng.uniform(-0.5, 0.5)))
        light = shade(tone, (0.72 + 0.42 * max(0.0, up)) * rng.uniform(0.9, 1.12))
        look = unit((out[0], out[1] + 0.65, out[2]))
        long = r * rng.uniform(0.46, 0.74)
        for s in range(spikes):
            e = (s - (spikes - 1) / 2) / max(1, (spikes - 1) / 2)
            tip = add(root, unit(add(ahead, side, e * 0.85)), long * (1.0 - 0.24 * abs(e)) * rng.uniform(0.85, 1.12))
            low, wide = add(root, side, e * r * 0.13), r * (0.20 / spikes + 0.012)
            across = unit(sub(side, (0, 0.4 * e, 0)))
            mid = mix(low, tip, 0.40)
            t.face([low, add(mid, across, wide), tip, add(mid, across, -wide)], look, [shade(dark, 1.1) + (0.7,), shade(light, 0.9) + (0.9,), shade(light, 1.22), shade(light, 0.9) + (0.9,)], [0.4, 0.7, 1.0, 0.7])


def birch(name, seed, high, limbs, stems=1):
    """A birch in April: no leaves yet, and the twigs are a brown haze round the white."""
    t, rng = Tree(name, seed), random.Random(seed)
    twig = C["birch_twig"]
    for stem in range(stems):
        turn = stem * 2.6 + 0.5
        lean = (0.0 if stems == 1 else 0.14) + rng.uniform(0.0, 0.05)
        tall = high * (1 - 0.14 * stem)

        def at(v, turn=turn, lean=lean, tall=tall):
            return (math.cos(turn) * lean * tall * v + 0.02 * tall * math.sin(v * 5 + turn), tall * v, math.sin(turn) * lean * tall * v + 0.02 * tall * math.cos(v * 4 + turn))
        thick = 0.011 * tall
        for a, b, c1, c2 in ((-0.03, 0.07, "bark", "birch"), (0.07, 0.35, "birch", "birch"), (0.35, 0.65, "birch", "birch"), (0.65, 0.97, "birch", "birch_twig")):
            t.stick(at(a), at(b), thick * (1 - max(a, 0) * 0.9), thick * (1 - b * 0.9), C[c1], C[c2], 5)
        for _ in range(int(tall)):
            # The black marks where a branch was
            v, a = rng.uniform(0.08, 0.6), rng.uniform(0, 6.28)
            p, r = at(v), thick * (1 - v * 0.9) * 1.01
            q0, q1 = [(p[0] + r * math.cos(a + e), p[1], p[2] + r * math.sin(a + e)) for e in (-0.6, 0.6)]
            t.face([q0, q1, add(q1, (0, 0.05, 0)), add(q0, (0, 0.05, 0))], (math.cos(a), 0, math.sin(a)), shade(C["bark"], 0.5))
        for i in range(limbs):
            v = lerp(0.26, 0.95, (i + rng.uniform(0, 0.8)) / limbs)
            a = i * 2.4 + rng.uniform(-0.5, 0.5)
            long = tall * 0.30 * (1.12 - v) * rng.uniform(0.7, 1.15) + 0.25
            p, out = at(v), (math.cos(a), 0, math.sin(a))
            mid = add(add(p, out, long * 0.5), (0, 1, 0), long * 0.55)
            end = add(add(p, out, long * 0.95), (0, 1, 0), long * 0.70)
            t.stick(p, mid, 0.022, 0.011, mix(C["birch"], twig, 0.6), twig, 3)
            t.stick(mid, end, 0.011, 0.004, twig, twig, 3)
            for _k in range(8):
                f = rng.uniform(0.25, 1.0)
                q = mix(p, mid, f * 2) if f < 0.5 else mix(mid, end, f * 2 - 1)
                b, l2 = a + rng.uniform(-1.3, 1.3), long * rng.uniform(0.25, 0.50)
                e = add(add(q, (math.cos(b), 0, math.sin(b)), l2 * 0.6), (0, 1, 0), l2 * rng.uniform(-0.25, 0.75))
                side, look = (-math.sin(b) * 0.012, 0.006, math.cos(b) * 0.012), (math.cos(b) * 0.5, 0.8, math.sin(b) * 0.5)
                t.face([add(q, side), add(q, side, -1.0), e], look, shade(twig, rng.uniform(0.8, 1.4)), [0.2, 0.2, 1.0])
                w = add(e, (rng.uniform(-0.1, 0.1), -l2 * rng.uniform(0.2, 0.55), rng.uniform(-0.1, 0.1)))
                t.face([e, add(e, (0.016, 0, 0.012)), w], look, shade(twig, rng.uniform(0.8, 1.3)), [0.9, 0.9, 1.2])
    return t


def stump(name, seed):
    t, rng = Tree(name, seed), random.Random(seed)
    n, r, h = 9, 0.17, 0.30
    ring = [(2 * math.pi * k / n, r * rng.uniform(0.88, 1.12)) for k in range(n)]
    for k in range(n):
        (a, ra), (b, rb) = ring[k], ring[(k + 1) % n]
        root = 1.35 if k % 3 else 1.75
        na, nb = (math.cos(a), 0.2, math.sin(a)), (math.cos(b), 0.2, math.sin(b))
        t.face([(ra * root * na[0], -0.12, ra * root * na[2]), (rb * root * nb[0], -0.12, rb * root * nb[2]), (rb * nb[0], h, rb * nb[2]), (ra * na[0], h, ra * na[2])], [na, nb, nb, na],
               [shade(C["bark"], 0.7), shade(C["bark"], 0.7), C["bark_pine"], C["bark_pine"]])
        t.face([(0, h + 0.01, 0), (ra * na[0], h, ra * na[2]), (rb * nb[0], h, rb * nb[2])], (0, 1, 0), [shade(C["log"], 0.75), shade(C["log"], 0.62), shade(C["log"], 0.62)])
    return t


def twiggy(name, seed, high, count):
    """What comes up where they have felled: birch, sallow and raspberry, a metre high and bare."""
    t, rng = Tree(name, seed), random.Random(seed)
    for _ in range(count):
        a, lean = rng.uniform(0, 6.28), rng.uniform(0.05, 0.40)
        p, l1 = (rng.uniform(-0.12, 0.12), -0.05, rng.uniform(-0.12, 0.12)), high * rng.uniform(0.5, 1.0)
        tip = add(p, (math.cos(a) * lean * l1, l1, math.sin(a) * lean * l1))
        side = (-math.sin(a) * 0.007, 0, math.cos(a) * 0.007)
        tone = shade(mix(C["birch_twig"], C["bark"], rng.random()), rng.uniform(0.9, 1.5))
        t.face([add(p, side), add(p, side, -1.0), tip], (math.cos(a) * 0.4, 0.9, math.sin(a) * 0.4), tone, [0, 0, 1.0])
        for _k in range(3):
            q, b = mix(p, tip, rng.uniform(0.35, 0.85)), a + rng.uniform(-1.6, 1.6)
            e = add(q, (math.cos(b) * 0.22 * high, 0.30 * high * rng.uniform(0.5, 1), math.sin(b) * 0.22 * high))
            t.face([add(q, side, 0.7), add(q, side, -0.7), e], (0, 1, 0), tone, [0.4, 0.4, 1.0])
    return t


def far(height_of):
    """The wood behind the wood: outlines, turned to the pit, two deep. Spruces with a pine that stands up out of them here and there. In the west it is a long way off, behind what they have felled."""
    t, rng = Tree("Far", 77), random.Random(77)
    for row, count in ((1, 250), (0, 330)):
        for k in range(count):
            a = 2 * math.pi * (k + rng.uniform(-0.6, 0.6)) / count
            west = math.cos(a) < -0.80
            d = rng.uniform(0.0, 9.0) + 11.0 * row + (172.0 if west else 118.0 + 24 * abs(math.cos(a)))
            x, z = math.cos(a) * d - 5, math.sin(a) * d - 16
            y, high = height_of(x, z) - 1.0, rng.uniform(11, 19) * (0.8 if west else 1.0) * (1.10 if row else 1.0)
            side, face = (-math.sin(a), 0, math.cos(a)), (-math.cos(a) * 0.8, 0.6, -math.sin(a) * 0.8)
            tone = shade(mix(C["spruce"], C["pine"], rng.uniform(0, 0.6)), rng.uniform(0.62, 0.92) * (0.9 if row else 1.0))
            low = shade(tone, 0.72)

            def at(u, h, x=x, y=y, z=z, side=side):
                return (x + side[0] * u, y + h, z + side[2] * u)
            if rng.random() < 0.22:
                # A pine: a trunk, and a crown in lumps
                top = high * rng.uniform(1.0, 1.18)
                t.face([at(-0.20, 0), at(0.20, 0), at(0.10, top * 0.95), at(-0.10, top * 0.95)], face, shade(C["bark_red"], 0.7))
                for i in range(6):
                    # Flat above, ragged at the ends, and the lowest boughs the longest
                    v = (i + rng.uniform(0.0, 0.6)) / 6
                    u, h, r = rng.uniform(-1.0, 1.0) * (1.3 - 0.9 * v), top * lerp(0.60, 0.97, v), rng.uniform(1.1, 1.9) * (1.15 - 0.45 * v)
                    ring = [(-1.0, 0.02), (-0.62, -0.22), (-0.20, -0.12), (0.25, -0.30), (0.60, -0.10), (1.0, 0.06), (0.66, 0.16), (0.48, 0.42), (0.20, 0.36), (-0.06, 0.58), (-0.36, 0.34), (-0.60, 0.40), (-0.70, 0.12)]
                    flip = rng.choice((-1, 1))
                    ring = [(flip * p * r * rng.uniform(0.88, 1.12), q * r * rng.uniform(0.8, 1.2)) for p, q in ring]
                    for j in range(len(ring)):
                        p, q = ring[j], ring[(j + 1) % len(ring)]
                        t.face([at(u, h + 0.05 * r), at(u + p[0], h + p[1]), at(u + q[0], h + q[1])], face, [tone] + [shade(tone, 1.0 + 0.45 * w[1] / r) for w in (p, q)])
            else:
                wide, levels = high * rng.uniform(0.12, 0.19), 7
                # What is behind the boughs, so that no sky comes through
                t.face([at(-wide * 0.62, 0), at(wide * 0.62, 0), at(0, high)], face, [low, low, tone])
                for s in (-1, 1):
                    for i in range(levels):
                        v = high * (0.06 + 0.88 * (i + rng.uniform(-0.25, 0.25)) / levels)
                        r = wide * (1 - v / high) ** 0.85 * rng.uniform(0.75, 1.25) + 0.12
                        t.face([at(0, v + 0.5 * r), at(s * r, v - 0.28 * r), at(s * r * 0.55, v + 0.25 * r), at(0, v + 1.7 * r + 0.3)], face, [low, tone, tone, tone])
            # Young ones round its foot, so that the sky ends in tips there too
            t.face([at(-3.4, -1), at(3.4, -1), at(3.1, high * 0.08), at(-3.1, high * 0.08)], face, shade(C["spruce_in"], 1.4))
            for k in range(6):
                u, w, up = -2.8 + 1.12 * k + rng.uniform(-0.4, 0.4), rng.uniform(0.8, 1.3), high * rng.uniform(0.14, 0.36)
                t.face([at(u - w, high * 0.02), at(u + w, high * 0.02), at(u + rng.uniform(-0.15, 0.15), up)], face, [shade(C["spruce_in"], 1.4)] * 2 + [low])
    return t


KINDS = ["FirTall", "FirThin", "FirWide", "PineTall", "PineOld", "Birch", "BirchTwo", "FirSmall", "Stump", "Twiggy", "FarFir", "FarPine"]


def trees():
    return [fir("FirTall", 11, 15.5, 2.5, 17, 9), fir("FirThin", 12, 12.5, 1.75, 16, 8, ragged=0.34), fir("FirWide", 13, 10.0, 2.7, 15, 11, bare=0.03), pine("PineTall", 14, 17.0, 2.4, 12), pine("PineOld", 15, 13.5, 3.2, 14, 22),
            birch("Birch", 16, 11.0, 15), birch("BirchTwo", 17, 8.0, 10, 2), fir("FirSmall", 18, 2.4, 0.85, 9, 8, bare=0.02, twigs=False), stump("Stump", 19), twiggy("Twiggy", 20, 1.3, 11),
            fir("FarFir", 21, 14.0, 2.3, 11, 7, twigs=False), pine("FarPine", 22, 16.0, 2.6, 8, 9, 3)]


# ---------------------------------------------------------------- small things

def tyre(name, r, wide, lug=0.0, seed=1):
    """Worn out, lying on its side. `lug` is how high the ribs of a tractor's are. UV.x is where somebody has painted it: 1 on what one sees from outside."""
    t, n = Tree(name, seed), 18
    #  radius, height over the ground, how light, how much paint
    ring = [(r * 0.60, 0.22, 0.55, 0.0), (r * 0.66, 0.02, 0.8, 0.0), (r * 0.94, 0.05, 1.0, 0.6), (r, 0.24, 1.15, 1.0), (r, 0.76, 1.25, 1.0), (r * 0.94, 0.95, 1.45, 1.0), (r * 0.66, 0.98, 1.35, 0.7), (r * 0.60, 0.80, 0.6, 0.0)]
    turn = [2 * math.pi * k / n for k in range(n + 1)]
    for (ra, ya, la, pa), (rb, yb, lb, pb) in zip(ring[:-1], ring[1:]):
        nr = unit(((yb - ya) * wide, ra - rb, 0))
        for a, b in zip(turn[:-1], turn[1:]):
            na, nb = ((nr[0] * math.cos(q), nr[1], nr[0] * math.sin(q)) for q in (a, b))
            low, high = shade(C["tyre"], la), shade(C["tyre"], lb)
            t.face([(rb * math.cos(a), yb * wide, rb * math.sin(a)), (rb * math.cos(b), yb * wide, rb * math.sin(b)), (ra * math.cos(b), ya * wide, ra * math.sin(b)), (ra * math.cos(a), ya * wide, ra * math.sin(a))],
                   [na, nb, nb, na], [high, high, low, low], [pb, pb, pa, pa])
    for a, b in zip(turn[:-1], turn[1:]):
        q, s = r * 0.60, r * 0.80
        t.face([(q * math.cos(a), 0.22 * wide, q * math.sin(a)), (q * math.cos(b), 0.22 * wide, q * math.sin(b)), (s * math.cos(b), 0.5 * wide, s * math.sin(b)), (s * math.cos(a), 0.5 * wide, s * math.sin(a))], (0, 1, 0), shade(C["tyre"], 0.35) + (0.4,))
    if lug:
        half = wide / 2
        for k in range(16):
            a = 2 * math.pi * k / 16
            for s in (-1, 1):
                y1, e, out = half + s * half * 0.86, a + 0.24, (math.cos(a), 0, math.sin(a))
                c = [((r + h) * math.cos(q), y, (r + h) * math.sin(q)) for h, q, y in ((0, a, half), (lug, a + 0.03, half), (lug, e + 0.03, y1), (0, e, y1), (0, a + 0.13, half), (lug, a + 0.10, half), (lug, e + 0.10, y1), (0, e + 0.13, y1))]
                for f in ((1, 5, 6, 2), (0, 1, 2, 3), (5, 4, 7, 6), (2, 6, 7, 3)):
                    t.face([c[i] for i in f], out, shade(C["tyre"], 1.2), 1.0)
    return t


def stone(name, seed, flat):
    """Rounded by the ice, with one side that has come off."""
    t, rng = Tree(name, seed), random.Random(seed)
    rows, n, pts = 5, 8, []
    for i in range(rows + 1):
        v, ring = math.pi * i / rows, []
        for k in range(n):
            u = 2 * math.pi * k / n
            r = 0.5 * (1 + 0.16 * math.sin(3 * u + seed) * math.sin(v) + rng.uniform(-0.05, 0.05))
            x, y, z = r * math.sin(v) * math.cos(u), r * flat * math.cos(v) + 0.5 * flat - 0.10, r * math.sin(v) * math.sin(u) * 0.78
            cut = max(0.0, x * 0.8 + y * 0.6 - 0.36)
            ring.append((x - cut * 0.8, y - cut * 0.6, z))
        pts.append(ring)
    for i in range(rows):
        for k in range(n):
            q = [pts[i + 1][k], pts[i + 1][(k + 1) % n], pts[i][(k + 1) % n], pts[i][k]]
            t.face(q, [sub(p, (0, 0.5 * flat - 0.1, 0)) for p in q], [shade(C["boulder"], (0.62 + 0.55 * max(0.0, min(1.0, p[1] / flat + 0.25))) * rng.uniform(0.94, 1.06)) for p in q])
    return t


def straws(name, seed, high, count, wide, tone="straw"):
    t, rng = Tree(name, seed), random.Random(seed)
    for _ in range(count):
        a, d = rng.uniform(0, 6.28), rng.uniform(0, 0.16)
        x, z, b = d * math.cos(a), d * math.sin(a), a + rng.uniform(-0.8, 0.8)
        lean, h = rng.uniform(0.2, 1.0) * high, high * rng.uniform(0.45, 1.05)
        side = (-math.sin(b) * wide, 0, math.cos(b) * wide)
        colour = shade(mix(C[tone], C["dry"], rng.random()), rng.uniform(0.75, 1.35))
        knee, tip = (x + math.cos(b) * lean * 0.35, h * 0.7, z + math.sin(b) * lean * 0.35), (x + math.cos(b) * lean, h * rng.uniform(0.6, 1.0), z + math.sin(b) * lean)
        foot = shade(colour, 0.6)
        t.face([add((x, -0.03, z), side), add((x, -0.03, z), side, -1.0), add(knee, side, -0.8), add(knee, side, 0.8)], (0, 1, 0), [foot, foot, colour, colour], [0, 0, 0.5, 0.5])
        t.face([add(knee, side, 0.8), add(knee, side, -0.8), tip], (0, 1, 0), [colour, colour, shade(colour, 1.2)], [0.5, 0.5, 1.0])
    return t


def mat(name, seed):
    """A tussock that the snow has lain on all winter: the straws go out from the middle and along the ground, more of them one way than the other."""
    t, rng = Tree(name, seed), random.Random(seed)
    for k in range(30):
        b = 0.6 + rng.gauss(0, 1.15)
        d, long, h = rng.uniform(0.0, 0.13), rng.uniform(0.18, 0.42), rng.uniform(0.035, 0.105)
        root = (d * math.cos(k * 2.4), 0.0, d * math.sin(k * 2.4))
        wide = rng.uniform(0.006, 0.011)
        side = (-math.sin(b) * wide, 0, math.cos(b) * wide)
        colour = shade(mix(C["straw"], C["dry"], rng.random()), rng.uniform(0.80, 1.40))
        foot = shade(colour, 0.55)
        knee = (root[0] + math.cos(b) * long * 0.38, h, root[2] + math.sin(b) * long * 0.38)
        turn = b + rng.uniform(-0.5, 0.5)
        tip = (knee[0] + math.cos(turn) * long * 0.62, rng.uniform(0.004, 0.030), knee[2] + math.sin(turn) * long * 0.62)
        t.face([add(add(root, (0, -0.03, 0)), side), add(add(root, (0, -0.03, 0)), side, -1.0), add(knee, side, -0.9), add(knee, side, 0.9)], (0, 1, 0), [foot, foot, colour, colour], [0, 0, 0.2, 0.2])
        t.face([add(knee, side, 0.9), add(knee, side, -0.9), tip], (0, 1, 0), [colour, colour, shade(colour, 1.15)], [0.2, 0.2, 0.3])
    return t


BITS = ["Tyre", "TyreFat", "TyreTractor", "StoneA", "StoneB", "StoneC", "StrawShort", "StrawLong", "Heather", "StrawMat"]


def bits():
    return [tyre("Tyre", 0.29, 0.175), tyre("TyreFat", 0.32, 0.215, seed=2), tyre("TyreTractor", 0.62, 0.36, 0.035, 3), stone("StoneA", 31, 0.62), stone("StoneB", 32, 0.80), stone("StoneC", 33, 0.46),
            straws("StrawShort", 41, 0.20, 12, 0.006), straws("StrawLong", 42, 0.52, 15, 0.0065), straws("Heather", 43, 0.24, 15, 0.011, "moss"), mat("StrawMat", 44)]
