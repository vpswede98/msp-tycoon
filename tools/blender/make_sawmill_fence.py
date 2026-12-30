"""What ends the sawmill's yard: assets/models/sawmill_fence.glb, in the coordinates of build_sawmill.gd.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_fence.py

A fence of slabs, the outermost cut of a log with the bark still on. Nobody buys those, so a sawmill has any
number of them. It goes from one corner of the saw house round the yard to the other, with a gate where the wheel
tracks come in from the road. Where it goes is in tools/sawmill_yard.json, which the scene's builder reads as well.
The saw house's door is here too: it hangs open, with a hook in the wall.
"""
import json
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
# The ground, the colours and the shapes of the yard itself, without making the yard again.
with open(os.path.join(HERE, "make_sawmill_outside.py"), encoding="utf-8") as source:
    exec(compile(source.read().split("\nline = Mesh(")[0], source.name, "exec"))

OUT = os.path.join(kit.out_dir(sys.argv), "sawmill_fence.glb")
with open(os.path.join(HERE, "..", "sawmill_yard.json"), encoding="utf-8") as plan:
    PLAN = json.load(plan)


def rail(m, a, b, high, wide, thick, colour, bark):
    """One slab from a to b (x, y, z), its bark along the upper edge."""
    dx, dz = b[0] - a[0], b[2] - a[2]
    long = math.hypot(dx, dz)
    nx, nz = -dz / long * thick / 2, dx / long * thick / 2

    def at(p, up, side):
        return (p[0] + nx * side, p[1] + up, p[2] + nz * side)
    h = wide / 2
    for side in (-1, 1):
        q = [at(a, -h, side), at(b, -h, side), at(b, h * 0.45, side), at(a, h * 0.45, side)]
        r = [at(a, h * 0.45, side), at(b, h * 0.45, side), at(b, h, side * 0.4), at(a, h, side * 0.4)]
        m.face(q if side > 0 else q[::-1], colour)
        m.face(r if side > 0 else r[::-1], bark, 0.4)
    m.face([at(a, h, 0.4), at(b, h, 0.4), at(b, h, -0.4), at(a, h, -0.4)], bark, 0.7)
    for p, turn in ((a, 1), (b, -1)):
        q = [at(p, -h, 1), at(p, h, 0.4), at(p, h, -0.4), at(p, -h, -1)]
        m.face(q[::turn], shade(C["log_end"], 0.75))


def fence(m, points, seed):
    rng = random.Random(seed)
    posts = []
    for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
        long = math.hypot(bx - ax, bz - az)
        n = max(1, round(long / 2.5))
        for i in range(n):
            t = (i + (rng.uniform(-0.10, 0.10) if i else 0)) / n
            posts.append((ax + (bx - ax) * t + rng.uniform(-0.05, 0.05), az + (bz - az) * t + rng.uniform(-0.05, 0.05)))
    posts.append(tuple(points[-1]))
    for x, z in posts:
        y, tall = height(x, z), rng.uniform(1.12, 1.34)
        lean = (rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07))
        m.stick((x, y - 0.15, z), (x + lean[0], y + tall, z + lean[1]), rng.uniform(0.050, 0.064), 0.045, shade(C["pole"], rng.uniform(0.75, 1.1)), 7)
        m.face([(x + lean[0] + 0.045 * math.cos(k * math.pi / 3.5), y + tall, z + lean[1] + 0.045 * math.sin(k * math.pi / 3.5)) for k in range(7)][::-1], shade(C["log_end"], 0.6), 0.6)
        for _ in range(rng.randint(2, 5)):
            tuft(m, x + rng.uniform(-0.25, 0.25), y, z + rng.uniform(-0.25, 0.25), rng.uniform(0.15, 0.45), rng, blades=5)
    for (ax, az), (bx, bz) in zip(posts[:-1], posts[1:]):
        long = math.hypot(bx - ax, bz - az)
        dx, dz = (bx - ax) / long, (bz - az) / long
        side = 0.07                          # nailed on the outside or the inside, as the post stood
        for level in (0.34, 0.68, 1.02):
            tone = shade(mix(C["board_grey"], C["board"], rng.uniform(0, 0.35)), rng.uniform(0.62, 0.95))
            bark = shade(C["pine_bark"], rng.uniform(0.7, 1.2))
            low, high = rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05)
            if rng.random() < 0.05:
                high = -level + 0.10         # its nail has rusted through at that end
            over = rng.uniform(0.08, 0.28)
            a = (ax - dx * over - dz * side, height(ax, az) + level + low, az - dz * over + dx * side)
            b = (bx + dx * over * 0.6 - dz * side, height(bx, bz) + level + high, bz + dz * over * 0.6 + dx * side)
            rail(m, a, b, level, rng.uniform(0.11, 0.17), 0.032, tone, bark)
        for _ in range(int(long * 1.6)):
            t = rng.random()
            x, z = ax + (bx - ax) * t, az + (bz - az) * t
            tuft(m, x + rng.uniform(-0.2, 0.2), height(x, z), z + rng.uniform(-0.2, 0.2), rng.uniform(0.12, 0.42), rng, blades=5)


def gate(m, a, b):
    """Shut behind the car, because of the neighbour's sheep. Tube, and once it was green."""
    y = max(height(*a), height(*b))
    for x, z in (a, b):
        m.box((x, y + 0.60, z), (0.17, 1.5, 0.17), shade(C["pole"], 0.8), yaw=8, foot=0.7)
    long = math.hypot(b[0] - a[0], b[1] - a[1])

    def at(t, up):
        t = 0.04 + 0.92 * t
        return (a[0] + (b[0] - a[0]) * t, y + up - 0.05 * t, a[1] + (b[1] - a[1]) * t)
    green, rust = C["green_box"], C["rust"]
    for up in (0.16, 0.40, 0.64, 0.88, 1.12):
        m.path([at(0, up), at(0.5, up), at(1, up)], 0.021, green if up != 0.40 else mix(green, rust, 0.6), 7)
    for t in (0, 0.5, 1):
        m.path([at(t, 0.16), at(t, 1.12)], 0.021, green, 7)
    m.path([at(0, 0.16), at(0.5, 1.12)], 0.016, mix(green, rust, 0.4), 6)
    # The chain it is shut with, round the post.
    m.path([at(1, 0.88), add(at(1.045, 0.80), (0, 0, 0.12)), add(at(1.08, 0.86), (0, 0, 0.02)), add(at(1.045, 0.84), (0, 0, -0.12)), at(1, 0.88)], 0.012, C["zinc"], 5)


def open_door(m):
    """The saw house's door, turned right round against the wall. It is hooked there from May to the first snow, or longer.
    It hangs on the left, since the sweep's ladder is on the wall to the right."""
    rng = random.Random(9)
    x, z = 35.18, -46.70
    # What the yard sees is its inside, and nobody paints that. In the red of the wall behind it the door could not be told
    # from the wall: it looked like a pane with the wall showing through.
    old = mix(C["wood_old"], C["board"], 0.42)

    def upright(u, v, w):
        return (x + w, u, z + v)

    def level(u, v, w):
        return (x + u, -w, z + v)
    at = -1.056
    for i in range(6):
        w = 0.176 + (0.010, -0.014, 0.006, 0.012, -0.018, 0.004)[i]
        tone = shade(old, rng.uniform(0.80, 1.06))
        timber.board(m, upright, (0.02 + rng.uniform(-0.006, 0.006), 2.16 + rng.uniform(-0.004, 0.004)), (-0.013, 0.013), (at, at + w - 0.005), tone, shade(tone, 0.8), rng)
        at += w
    # The red has only come round the edges.
    for side in (-1.0585, 0.0005):
        m.box((x + side, 1.09, z - 0.004), (0.004, 2.13, 0.018), C["red_old"])
    # Three ledges and a brace up from the hinges, nailed through and bent over. They are newer than the boards, and lighter.
    fresh = shade(mix(C["board"], C["wood_old"], 0.35), 0.92)
    for y in (0.35, 1.10, 1.85):
        timber.board(m, level, (-1.030, -0.030), (0.0135, 0.0415), (-y - 0.075, -y + 0.075), shade(fresh, rng.uniform(0.88, 1.04)), C["log_end"], rng)
    for low, high in ((0.428, 1.022), (1.178, 1.772)):
        ax, bx = x - 0.12, x - 0.94
        turn = math.atan2(high - low - 0.10, bx - ax)
        c, s = math.cos(turn), math.sin(turn)
        long = math.hypot(bx - ax, high - low - 0.10)
        mx, my = (ax + bx) / 2, (low + high) / 2
        timber.board(m, lambda u, v, w: (mx + c * u + s * w, my + s * u - c * w, z + v), (-long / 2, long / 2), (0.0135, 0.0385), (-0.048, 0.048), shade(fresh, 0.90), C["log_end"], rng)
    for y in (0.35, 1.10, 1.85):
        for k in range(6):
            m.box((x - 0.97 + 0.176 * k, y + 0.03 * (1 if k % 2 else -1), z + 0.0425), (0.016, 0.005, 0.003), C["loader_dark"])
    for y in (0.35, 1.85):
        m.path([(x + 0.03, y - 0.05, z + 0.02), (x + 0.03, y + 0.05, z + 0.02)], 0.014, C["loader_dark"], 6)
    # A handle he has cut out of a piece of birch, dark where the hand goes.
    m.box((x - 0.97, 1.10, z + 0.062), (0.032, 0.19, 0.030), shade(C["pine_bark"], 0.8))
    m.path([(x - 1.02, 1.50, z + 0.02), (x - 1.10, 1.48, z + 0.03), (x - 1.13, 1.50, z - 0.02)], 0.005, C["zinc"], 5)


mesh = Mesh("Fence", 12)
fence(mesh, PLAN["fence"], 71)
fence(mesh, PLAN["fence_west"], 72)
gate(mesh, PLAN["fence_west"][-1], PLAN["fence"][0])
open_door(mesh)
# Beside the saw house the wood comes close, and what stands nearest is no flat shape against the sky.
for i, (x, z, tall, wide) in enumerate(((40.6, -46.6, 13.5, 2.5), (43.0, -43.2, 16.0, 2.9), (41.6, -50.8, 15.0, 2.7), (44.6, -48.4, 17.0, 3.0), (43.4, -39.4, 14.0, 2.6),
                                        (39.9, -54.6, 14.5, 2.6), (-12.6, -46.4, 15.0, 2.7), (-8.0, -48.6, 13.5, 2.5))):
    x, z = off_the_fence(x, z, wide)
    spruce(mesh, x, height(x, z), z, tall, wide, 90 + i, thin=0.85, lean=0.01 * (i % 3 - 1), snow=0.3, near=True)
save([(mesh, "Outside")], "SawmillFence", OUT)
print("SAWMILL_FENCE_OK")
