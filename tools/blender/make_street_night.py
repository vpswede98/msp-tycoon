"""The street outside the bedroom in the night to 21 March 2009, when the stadsnat moves its cable.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_street_night.py

bedroom_blinds.glb  The venetian blind in the bedroom window, placed where the window is. Objects: Slats, let down to a hand above the plant, and Stack, the same
                    one pulled up. One cord has always been shorter than the other.
mini_digger.glb     A digger for narrow gates, a little over a tonne. Front faces -Y, origin on the ground between the tracks. Marker Beacon: the lamp that turns.
street_hole.glb     The hole they stand in, with what came up out of it, the duct, the boards and what they have with them. Origin at street level in the middle of
                    the hole. Objects: Pit (nearly everything), BarrierA and BarrierB, HoleLampGlass, Flask, CupSteel. Markers: HoleLamp, Splice, Cup.
street_man.glb      The man in the hole. He is talked to from two metres, and is made like everybody in the game: see "Characters" in docs/ART_DIRECTION.md.
street_mate.glb     The one who holds the fibre. Both stand straight with their arms down, front to -Y. The parts are those of make_lineman.py, and game/places/street_man.gd
                    puts them on each other.
"""
import math
import os
import random
import sys

from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
from make_friend import loft, oval, outline, prism, ring  # noqa: E402
kit.Model.export = _export

OUT = kit.out_dir(sys.argv)
CLOTH = {"dust": 0.0, "speckle": 0.24, "rough_var": 0.1, "grain_depth": 0.00015, "grain_scale": 1200.0}
PLAIN = {"dust": 0.0}
MUDDY = {"dust": 0.45, "speckle": 0.3, "rough_var": 0.25}
OWN = {
    "NightSlat": ("#C9C2AE", 0.42, {"dust": 0.35}),
    "NightCord": ("#D8D3C4", 0.9, PLAIN),
    "DigPaint": ("#C98A1C", 0.5, MUDDY),
    "DigDark": ("#24262A", 0.6, MUDDY),
    "DigTrack": ("#191817", 0.92, MUDDY),
    "DigSteel": ("#6D6A64", 0.45, {"dust": 0.3, "metallic": 0.7}),
    "DigRod": ("#B9BCBE", 0.2, {"dust": 0.0, "metallic": 1.0}),
    "DigSeat": ("#2A2522", 0.75, PLAIN),
    "DigWhite": ("#CFCBBF", 0.6, PLAIN),
    "HoleSoil": ("#3B2D21", 0.97, {"dust": 0.0, "speckle": 0.4, "rough_var": 0.2, "grain_depth": 0.0012, "grain_scale": 90.0}),
    "HoleGravel": ("#6E675C", 0.95, {"dust": 0.0, "speckle": 0.6, "grain_depth": 0.0016, "grain_scale": 60.0}),
    "HoleTar": ("#1D1E20", 0.9, {"dust": 0.1, "speckle": 0.3}),
    "HoleDuct": ("#C95A1E", 0.5, {"dust": 0.35}),
    "HolePipe": ("#3F4A44", 0.8, {"dust": 0.4}),
    "HoleBoard": ("#8C744E", 0.85, {"dust": 0.2, "speckle": 0.2}),
    "HoleRed": ("#A8281E", 0.55, {"dust": 0.2}),
    "HoleWhite": ("#D6D2C6", 0.55, {"dust": 0.25}),
    "HoleBlue": ("#27496A", 0.55, {"dust": 0.2}),
    "HoleLampBody": ("#C7A02A", 0.5, {"dust": 0.2}),
    "HoleSteel": ("#8C8E8F", 0.4, {"dust": 0.2, "metallic": 0.7}),
    "HoleFlask": ("#5E6D62", 0.35, {"dust": 0.1, "metallic": 0.4}),
    "StreetSkin": ("#B98A72", 0.62, {"dust": 0.0, "rough_var": 0.2}),
    "StreetSkinCold": ("#B5675A", 0.62, PLAIN),
    "StreetYellow": ("#C6A81E", 0.8, CLOTH),
    "StreetYellowOld": ("#A98F2B", 0.85, CLOTH),
    "StreetNavy": ("#222A38", 0.88, CLOTH),
    "StreetBand": ("#CDD0CB", 0.35, PLAIN),
    "StreetGlove": ("#5B4A35", 0.85, CLOTH),
    "StreetBoot": ("#26211C", 0.75, PLAIN),
    "StreetHat": ("#3C3029", 0.95, CLOTH),
    "StreetHatWool": ("#7A2D28", 0.95, CLOTH),
    "StreetHair": ("#6F675C", 0.95, CLOTH),
    "StreetDark": ("#1E1A18", 0.5, PLAIN),
}
for _name, (_colour, _rough, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def write_materials():
    folder = os.path.normpath(os.path.join(HERE, "..", "..", "game", "materials"))
    for name, (colour, rough, extra) in OWN.items():
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        params = {"roughness": rough, "metallic": 0.0}
        params.update(extra)
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "", '[ext_resource type="Shader" path="res://game/materials/shaders/surface.gdshader" id="1"]', "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")', "shader_parameter/albedo = Color(%.4f, %.4f, %.4f, 1)" % rgb]
        lines += ["shader_parameter/%s = %r" % (k, float(v)) for k, v in params.items()]
        with open(os.path.join(folder, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


# ---------------------------------------------------------------- the blind

def blinds():
    m = kit.Model("BedroomBlinds")
    x, half, top, low, count, wide = -0.006, 0.462, 1.040, 0.430, 14, 0.050
    down = m.part("Slats", weighted=False)
    down.box((0.045, 2 * half + 0.01, 0.030), (x, 0, top + 0.020), "NightSlat", bevel=0.003)
    rng = random.Random(7)
    for i in range(count):
        f = (i + 0.6) / count
        z = top - (top - low) * f
        roll = 1.6 * f  # it hangs lower on the side of the plant
        tilt = 7.0 + rng.uniform(-1.2, 1.2)
        if i == 9:
            # Somebody has looked out between two of them with two fingers, many times.
            down.box((wide, half * 1.10, 0.0011), (x, 0.205, z - 0.002), "NightSlat", (roll + 3.1, tilt, 0), bevel=0.0)
            down.box((wide, half * 0.92, 0.0011), (x, -0.255, z - 0.004), "NightSlat", (roll - 3.6, tilt, 0), bevel=0.0)
            continue
        down.box((wide, 2 * half, 0.0011), (x, 0, z), "NightSlat", (roll + rng.uniform(-0.12, 0.12), tilt, 0), bevel=0.0)
    down.box((0.046, 2 * half, 0.016), (x, 0, low - 0.022), "NightSlat", (1.6, 0, 0), bevel=0.003)
    for y in (-0.33, 0.33):
        for dx in (-0.024, 0.024):
            down.tube([(x + dx, y, top + 0.006), (x + dx, y, low - 0.015 + 0.028 * y)], 0.0007, "NightCord", segs=4, smooth=False)
    down.tube([(x - 0.030, -0.425, top), (x - 0.034, -0.428, 0.70), (x - 0.033, -0.424, 0.40)], 0.0012, "NightCord", segs=5)
    down.lathe([(0, 0), (0.007, 0.004), (0.008, 0.016), (0, 0.024)], "NightCord", (x - 0.033, -0.424, 0.377), segs=8)
    up = m.part("Stack", weighted=False)
    up.box((0.045, 2 * half + 0.01, 0.030), (x, 0, top + 0.020), "NightSlat", bevel=0.003)
    for i in range(count):
        up.box((wide, 2 * half, 0.0011), (x, 0, top - 0.004 - 0.0052 * i), "NightSlat", (0.25 + rng.uniform(-0.15, 0.15), 1.0, 0), bevel=0.0)
    up.box((0.046, 2 * half, 0.016), (x, 0, top - 0.090), "NightSlat", (0.5, 0, 0), bevel=0.003)
    up.tube([(x - 0.030, -0.425, top), (x - 0.036, -0.430, 0.62), (x - 0.034, -0.424, 0.24)], 0.0012, "NightCord", segs=5)
    m.export(os.path.join(OUT, "bedroom_blinds.glb"))


# ---------------------------------------------------------------- the digger

def digger():
    m = kit.Model("MiniDigger")
    b = m.part("Digger")

    def side(profile, x0, x1, mat):
        """A plate cut along a line seen from the side: (y, z) round it."""
        a, c = [(x0, y, z) for y, z in profile], [(x1, y, z) for y, z in profile]
        turn = sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(profile, profile[1:] + profile[:1]))
        if (turn > 0) != (x1 > x0):
            a, c = a[::-1], c[::-1]
        n = len(a)
        b.poly(a[::-1], mat)
        b.poly(c, mat)
        for i in range(n):
            j = (i + 1) % n
            b.poly([a[i], a[j], c[j], c[i]], mat)

    def ram(p, q, r):
        p, q = Vector(p), Vector(q)
        k = p.lerp(q, 0.55)
        b.tube([p, k], r, "DigDark", segs=10, smooth=False)
        b.tube([k, q], r * 0.5, "DigRod", segs=8, smooth=False)

    for s in (-1, 1):
        x = s * 0.40
        track = [(-0.62, 0.17), (-0.55, 0.05), (-0.46, 0.0), (0.46, 0.0), (0.55, 0.05), (0.62, 0.17), (0.56, 0.29), (0.46, 0.34), (-0.46, 0.34), (-0.56, 0.29)]
        side(track, x - 0.10, x + 0.10, "DigTrack")
        # The lugs of the rubber, all the way round.
        for i in range(17):
            b.box((0.205, 0.030, 0.016), (x, -0.44 + 0.055 * i, -0.001 + 0.340 * 0), "DigTrack", bevel=0.002)
            b.box((0.205, 0.030, 0.016), (x, -0.44 + 0.055 * i, 0.346), "DigTrack", bevel=0.002)
        for y, r in ((-0.44, 0.115), (0.44, 0.125), (-0.15, 0.06), (0.15, 0.06)):
            b.cyl(r, 0.012, (x + s * 0.100, y, 0.17 if r > 0.1 else 0.10), "DigDark", (0, 90 * s, 0), segs=14)
            b.cyl(r * 0.4, 0.022, (x + s * 0.100, y, 0.17 if r > 0.1 else 0.10), "DigSteel", (0, 90 * s, 0), segs=8)
        side([(-0.36, 0.13), (0.34, 0.13), (0.34, 0.20), (-0.36, 0.20)], x + s * 0.098, x + s * 0.108, "DigPaint")
    b.box((0.62, 0.50, 0.14), (0, 0, 0.30), "DigDark", bevel=0.01)
    b.cyl(0.26, 0.06, (0, 0, 0.37), "DigSteel", segs=20)
    # The blade at the back, let down to stand on.
    b.box((0.98, 0.035, 0.24), (0, 0.80, 0.13), "DigPaint", (8, 0, 0), bevel=0.004)
    for s in (-1, 1):
        b.box((0.06, 0.34, 0.06), (s * 0.24, 0.64, 0.20), "DigPaint", (10, 0, 0), bevel=0.004)
    # The house, turned a little: the engine under its hood, the seat, the levers and the bar over it.
    side([(-0.40, 0.44), (0.50, 0.44), (0.58, 0.54), (0.58, 0.78), (0.44, 0.98), (0.16, 1.00), (0.10, 0.62), (-0.40, 0.56)], -0.44, 0.44, "DigPaint")
    b.box((0.885, 0.70, 0.045), (0, 0.10, 0.455), "DigDark", bevel=0.004)
    for i in range(6):
        b.box((0.004, 0.20, 0.013), (0.442, 0.40, 0.62 + 0.030 * i), "DigDark", bevel=0.0)
        b.box((0.36, 0.010, 0.016), (0, 0.583, 0.58 + 0.034 * i), "DigDark", bevel=0.0)
    b.box((0.46, 0.40, 0.09), (0, -0.02, 0.77), "DigSeat", bevel=0.03, segs=2)
    b.box((0.44, 0.09, 0.42), (0, 0.19, 1.02), "DigSeat", (-10, 0, 0), bevel=0.03, segs=2)
    b.box((0.20, 0.26, 0.28), (0, -0.02, 0.62), "DigDark", bevel=0.01)
    for s in (-1, 1):
        b.box((0.09, 0.26, 0.20), (s * 0.31, -0.08, 0.72), "DigDark", bevel=0.01)
        b.tube([(s * 0.31, -0.16, 0.82), (s * 0.30, -0.20, 0.98)], 0.010, "DigSteel", segs=6, smooth=False)
        b.lathe([(0, 0), (0.021, 0.006), (0.024, 0.030), (0.014, 0.052), (0, 0.056)], "DigDark", (s * 0.30, -0.202, 0.975), segs=10)
        b.tube([(s * 0.36, 0.50, 0.95), (s * 0.36, 0.50, 1.86), (s * 0.34, 0.42, 1.98), (s * 0.34, -0.30, 2.00)], 0.022, "DigDark", segs=8)
        b.tube([(s * 0.13, -0.28, 0.58), (s * 0.13, -0.32, 0.86)], 0.009, "DigSteel", segs=6, smooth=False)
    b.box((0.80, 0.92, 0.035), (0, 0.08, 2.035), "DigPaint", (1.5, 0, 0), bevel=0.012, segs=2)
    b.tube([(-0.20, 0.42, 0.98), (-0.20, 0.42, 1.22), (-0.20, 0.46, 1.30)], 0.024, "DigSteel", segs=8)
    # The lamp that turns, on the roof. Its glass and its light are the game's.
    b.cyl(0.066, 0.040, (0.26, 0.30, 2.055), "DigDark", segs=14)
    m.marker("Beacon", (0.26, 0.30, 2.150))
    # Swing post, boom, stick and the narrow bucket, resting on the heap in front of it.
    b.box((0.16, 0.20, 0.34), (0, -0.52, 0.52), "DigDark", bevel=0.012)
    side([(-0.50, 0.44), (-0.62, 0.46), (-0.80, 1.02), (-1.04, 1.42), (-1.46, 1.62), (-1.50, 1.54), (-1.12, 1.30), (-0.94, 0.98)], -0.055, 0.055, "DigPaint")
    side([(-1.30, 1.74), (-1.40, 1.76), (-1.62, 1.40), (-1.74, 0.72), (-1.64, 0.70), (-1.50, 1.30)], -0.045, 0.045, "DigPaint")
    side([(-1.60, 0.76), (-1.80, 0.74), (-1.90, 0.52), (-1.84, 0.34), (-1.62, 0.28), (-1.50, 0.36), (-1.66, 0.44), (-1.68, 0.58)], -0.15, 0.15, "DigSteel")
    for k in range(3):
        b.box((0.034, 0.09, 0.020), (-0.115 + 0.115 * k, -1.475, 0.385), "DigSteel", (32, 0, 0), bevel=0.003)
    ram((0, -0.62, 0.56), (0, -1.02, 1.24), 0.036)
    ram((0, -0.98, 1.50), (0, -1.34, 1.72), 0.030)
    ram((0, -1.55, 1.52), (0, -1.76, 0.84), 0.026)
    for s in (-1, 1):
        b.tube([(s * 0.03, -0.56, 0.66), (s * 0.075, -0.86, 1.16), (s * 0.072, -1.12, 1.50), (s * 0.06, -1.40, 1.72)], 0.009, "DigTrack", segs=6)
    b.text("14", 0.12, (0.4415, 0.31, 0.86), "DigWhite", (90, 0, 90), bold=True)
    b.text("GRÄVAR-TOMTE", 0.058, (0.4415, 0.20, 0.545), "DigWhite", (90, 0, 90), bold=True)
    b.text("14", 0.12, (-0.4415, 0.31, 0.86), "DigWhite", (90, 0, -90), bold=True)
    b.text("GRÄVAR-TOMTE", 0.058, (-0.4415, 0.20, 0.545), "DigWhite", (90, 0, -90), bold=True)
    m.export(os.path.join(OUT, "mini_digger.glb"))


# ---------------------------------------------------------------- the hole

WIDE, LONG, DEEP = 0.95, 0.62, 1.05   # half, half and all of it: the same numbers are in game/places/street_night.gd


def hole():
    m = kit.Model("StreetHole")
    p = m.part("Pit", weighted=False)
    rng = random.Random(21)

    def edge(k, n=28):
        """Where the asphalt is broken, round the hole."""
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        r = 1.0 / max(abs(c) / WIDE, abs(s) / LONG)
        return Vector((c * r, s * r, 0))
    n = 28
    wobble = [rng.uniform(-0.035, 0.030) for _ in range(n)]
    rings = []
    for grow, z, rough in ((1.10, 0.012, 0.03), (1.0, 0.014, 0.0), (0.985, -0.085, 0.01), (0.94, -0.10, 0.03), (0.90, -0.45, 0.05), (0.84, -0.80, 0.05), (0.74, -DEEP, 0.04)):
        row = []
        for k in range(n):
            q = edge(k)
            d = q.normalized() * (wobble[k] if z > -0.2 else rng.uniform(-rough, rough))
            row.append((q.x * grow + d.x, q.y * grow + d.y, z + (rng.uniform(-0.03, 0.03) if z < -0.3 else 0.0)))
        rings.append(row)
    mats = ["HoleTar", "HoleTar", "HoleGravel", "HoleSoil", "HoleSoil", "HoleSoil"]
    for i in range(len(rings) - 1):
        for k in range(n):
            j = (k + 1) % n
            p.poly([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], mats[i])
    p.poly(rings[-1], "HoleSoil")
    # Across the bottom: the old water pipe, and the orange duct on its way over to the other side of it.
    p.tube([(-1.05, 0.16, -0.86), (1.05, 0.10, -0.84)], 0.075, "HolePipe", segs=12, smooth=False)
    p.tube([(-1.0, -0.22, -0.72), (-0.70, -0.20, -0.74), (-0.52, -0.10, -0.62), (-0.40, 0.02, -0.52)], 0.022, "HoleDuct", segs=8)
    p.tube([(1.0, -0.20, -0.74), (0.74, -0.18, -0.74), (0.60, -0.06, -0.60), (0.52, 0.06, -0.50)], 0.022, "HoleDuct", segs=8)
    # What came up, on the side toward the houses across the street, and some of it already down in the gutter.
    def heap(cx, cy, rx, ry, high, seed, mat):
        h = random.Random(seed)
        rows = []
        for j in range(5):
            f = j / 5
            rows.append([(cx + math.cos(2 * math.pi * k / 13) * rx * (1 - f) * h.uniform(0.86, 1.12), cy + math.sin(2 * math.pi * k / 13) * ry * (1 - f) * h.uniform(0.86, 1.12),
                          -0.03 + high * (1 - (1 - f) ** 1.7) * h.uniform(0.92, 1.06)) for k in range(13)])
        for a, c in zip(rows[:-1], rows[1:]):
            for k in range(13):
                j = (k + 1) % 13
                p.poly([a[k], a[j], c[j]], mat)
                p.poly([a[k], c[j], c[k]], mat)
        for k in range(13):
            p.poly([rows[-1][k], rows[-1][(k + 1) % 13], (cx, cy, high)], mat)
    heap(0.15, 1.52, 1.30, 0.66, 0.58, 4, "HoleSoil")
    heap(1.35, 1.40, 0.62, 0.50, 0.34, 9, "HoleGravel")
    for k in range(26):
        x, y = rng.uniform(-1.5, 2.1), rng.uniform(0.85, 2.2)
        p.box([rng.uniform(0.03, 0.11) for _ in range(3)], (x, y, rng.uniform(0.0, 0.03)), "HoleSoil" if k % 3 else "HoleTar", [rng.uniform(0, 90) for _ in range(3)], bevel=0.0)
    for x, y, a in ((-1.42, 0.72, 14), (-1.36, 0.60, 61), (-1.50, 0.50, 33)):
        p.box((0.42, 0.26, 0.055), (x, y, 0.05), "HoleTar", (rng.uniform(-14, 14), rng.uniform(-9, 9), a), bevel=0.0)
    # A board to kneel on, and the spade in the heap.
    p.box((0.24, 1.30, 0.045), (-1.18, -0.10, 0.022), "HoleBoard", (0, 0, 4), bevel=0.003)
    p.tube([(0.62, 1.20, 0.30), (0.78, 1.02, 1.20)], 0.017, "HoleBoard", segs=8, smooth=False)
    p.box((0.13, 0.030, 0.030), (0.784, 1.014, 1.22), "HoleBoard", (0, 0, 10), bevel=0.006)
    p.box((0.20, 0.012, 0.26), (0.592, 1.232, 0.20), "HoleSteel", (11, 0, 9), bevel=0.002)
    # Two barriers toward where the cars come from, on feet that never stand level. Each has its origin under its own middle: the game puts them out.
    for name, yaw, lean in (("BarrierA", 82, 2.0), ("BarrierB", 95, -1.5)):
        q = m.part(name, weighted=False)
        turn = kit._matrix((0, 0, 0), (0, lean, yaw))
        q.xform = turn
        for s in (-0.62, 0.62):
            q.box((0.035, 0.035, 0.98), (s, 0, 0.50), "HoleSteel", bevel=0.003)
            q.box((0.09, 0.42, 0.05), (s, 0, 0.025), "DigDark", bevel=0.006)
        for i in range(6):
            q.box((0.232, 0.020, 0.20), (-0.58 + 0.232 * i, -0.028, 0.90), "HoleRed" if i % 2 else "HoleLampBody", bevel=0.0)
    for x, y in ((2.02, -0.98), (-1.66, -0.96)):
        p.box((0.28, 0.28, 0.022), (x, y, 0.011), "HoleRed", (0, 0, 20 * x), bevel=0.004)
        p.lathe([(0.105, 0.02), (0.088, 0.14), (0.070, 0.26)], "HoleRed", (x, y, 0), segs=14)
        p.lathe([(0.0885, 0.14), (0.0705, 0.26)], "HoleWhite", (x, y, 0.001), segs=14)
        p.lathe([(0.070, 0.26), (0.036, 0.48), (0.028, 0.50), (0, 0.50)], "HoleRed", (x, y, 0), segs=14)
    # What they have with them: a blue box to sit on, the flask and two cups on it, the splicing case under half an umbrella of plastic.
    p.box((0.62, 0.36, 0.34), (-1.62, -0.42, 0.17), "HoleBlue", (0, 0, 76), bevel=0.012, segs=2)
    p.box((0.66, 0.39, 0.035), (-1.62, -0.42, 0.355), "HoleBlue", (0, 0, 76), bevel=0.010, segs=2)
    cup = m.part("CupSteel", weighted=False)
    cup.pivot = (-1.70, -0.27, 0.3725)
    cup.lathe([(0, 0), (0.030, 0), (0.037, 0.070), (0.034, 0.070), (0.028, 0.006), (0, 0.006)], "HoleWhite", (-1.70, -0.27, 0.3725), segs=18)
    cup.lathe([(0, 0.0), (0.0315, 0.0)], "StreetDark", (-1.70, -0.27, 0.3725 + 0.050), segs=18)
    flask = m.part("Flask", weighted=False)
    flask.cyl(0.050, 0.225, (-1.575, -0.545, 0.3725), "HoleFlask", segs=20, bevel=0.010)
    flask.cyl(0.043, 0.020, (-1.575, -0.545, 0.5975), "DigDark", segs=18)
    # The cap that is the cup, with the dent it got under the digger.
    for i in range(18):
        a, c = 2 * math.pi * i / 18, 2 * math.pi * (i + 1) / 18

        def r(t):
            return 0.045 - 0.013 * math.exp(-((t - 3.9) / 0.42) ** 2)
        lo = [(math.cos(t) * r(t) - 1.575, math.sin(t) * r(t) - 0.545, 0.6175) for t in (a, c)]
        hi = [(math.cos(t) * r(t) * 0.92 - 1.575, math.sin(t) * r(t) * 0.92 - 0.545, 0.6775 - (0.045 - r(t)) * 0.8) for t in (a, c)]
        flask.poly([lo[0], lo[1], hi[1], hi[0]], "HoleFlask")
        flask.poly([hi[0], hi[1], (-1.575, -0.545, 0.6790)], "HoleFlask")
    p.box((0.40, 0.30, 0.16), (1.24, -0.62, 0.08), "DigDark", (0, 0, -14), bevel=0.012, segs=2)
    p.box((0.40, 0.022, 0.26), (1.205, -0.475, 0.285), "DigDark", (-14, 0, -14), bevel=0.008)
    p.box((0.13, 0.075, 0.012), (1.235, -0.635, 0.166), "HoleSteel", (0, 0, -14), bevel=0.002)
    m.marker("Splice", (1.235, -0.640, 0.20))
    # The lamp stands on the edge of the hole on its own frame and looks down.
    p.tube([(0.46, 0.60, 0.02), (0.44, 0.64, 0.36), (0.72, 0.66, 0.36), (0.74, 0.62, 0.02)], 0.011, "HoleLampBody", segs=8, smooth=False)
    p.box((0.25, 0.075, 0.17), (0.585, 0.635, 0.36), "HoleLampBody", (42, 0, 4), bevel=0.010, segs=2)
    glass = m.part("HoleLampGlass", weighted=False)
    glass.box((0.205, 0.004, 0.125), (0.587, 0.608, 0.336), "HoleWhite", (42, 0, 4), bevel=0.0)
    m.marker("HoleLamp", (0.588, 0.575, 0.310))
    p.tube([(0.60, 0.69, 0.40), (0.95, 0.98, 0.05), (1.7, 0.62, 0.02), (2.4, 0.55, 0.0), (3.0, 0.35, 0.02)], 0.006, "DigTrack", segs=6)
    m.marker("Cup", (-1.70, -0.27, 0.3725))
    m.export(os.path.join(OUT, "street_hole.glb"))


# ---------------------------------------------------------------- the two men

def man(name, path, wide, tall, jacket, face_wide, hat):
    m = kit.Model(name)
    m.part(name, weighted=False)

    def piece(part_name, pivot):
        part = m.part(part_name, weighted=False)
        part.pivot = tuple(pivot)
        return part
    t = tall - 1.80   # what the back is longer
    hips = piece("Pelvis", (0, 0, 0.93))
    seat = outline(0.085 * wide, 0.110 * wide, (0.150 * wide, -0.070), (0.178 * wide, 0.005), (0.142 * wide, 0.090), 0.070 * wide, 0.118)
    loft(hips, [ring(seat, 0.80, grow=0.84), ring(seat, 0.90), ring(seat, 1.02, grow=0.98)], "StreetNavy")
    body = piece("Torso", (0, 0, 1.02))
    shape = outline(0.092 * wide, 0.138 * wide, (0.172 * wide, -0.094 * wide), (0.208 * wide, 0.005), (0.168 * wide, 0.108), 0.086 * wide, 0.138)
    rows = [(0.90, 1.02), (1.00, 1.03), (1.055, 1.04), (1.20 + t * 0.5, 1.06), (1.255 + t * 0.5, 1.06), (1.40 + t, 1.02), (1.485 + t, 0.86), (1.545 + t, 0.50)]
    colours = [jacket, "StreetBand", jacket, "StreetBand", "StreetNavy", "StreetNavy", "StreetNavy"]
    loft(body, [ring(shape, z, grow=g, shift=(0, -0.007 * i)) for i, (z, g) in enumerate(rows)], lambda band, side: colours[band])
    prism(body, (0, -0.030, 1.49 + t), (0, -0.052, 1.60 + t), (0.076, 0.074), (0.070, 0.068), "StreetNavy")   # the collar is up
    # The zip, a bulge in one pocket and the name of the firm on his back.
    body.box((0.012, 0.010, 0.36), (0.006, -0.152 * wide - 0.004, 1.12), "StreetDark", bevel=0.0)
    body.box((0.10, 0.030, 0.085), (0.095 * wide, -0.140 * wide - 0.010, 0.955), jacket, bevel=0.0)
    head = piece("Head", (0, -0.045, 1.585 + t))
    face = outline(0.040, 0.105, (0.074 * face_wide, -0.070), (0.082 * face_wide, 0.005), (0.066 * face_wide, 0.070), 0.036, 0.092)
    loft(head, [ring(face, 1.565 + t, grow=0.74, shift=(0, -0.058)), ring(face, 1.622 + t, grow=1.0, shift=(0, -0.054)), ring(face, 1.720 + t, grow=1.02, shift=(0, -0.045)),
                ring(face, 1.770 + t, grow=0.95, shift=(0, -0.040))], "StreetSkin")
    prism(head, (0, -0.150, 1.718 + t), (0, -0.186, 1.660 + t), (0.013, 0.013), (0.024, 0.019), "StreetSkinCold", n=4)
    for s in (-1, 1):
        head.box((0.020, 0.012, 0.010), (s * 0.033, -0.150, 1.716 + t), "StreetDark", bevel=0.0)
        head.box((0.036, 0.014, 0.010), (s * 0.034, -0.153, 1.737 + t), "StreetHair", (0, -s * 9, 0), bevel=0.0)
    if hat == "flaps":
        # A winter hat with its flaps down, and what grows round the mouth of somebody who is fifty-five.
        cap = [(x, y) for x, y in oval(8, 0.108 * face_wide, 0.128)]
        loft(head, [ring(cap, 1.740 + t, grow=1.03, shift=(0, -0.038), tilt=0.08), ring(cap, 1.800 + t, grow=1.06, shift=(0, -0.036), tilt=0.06), ring(cap, 1.862 + t, grow=0.72, shift=(0, -0.030))], "StreetHat")
        head.box((0.140, 0.030, 0.062), (0, -0.166, 1.782 + t), "StreetHair", (-10, 0, 0), bevel=0.0)
        for s in (-1, 1):
            head.box((0.020, 0.105, 0.140), (s * 0.094 * face_wide, -0.020, 1.690 + t), "StreetHat", (0, s * 6, 0), bevel=0.0)
        loft(head, [ring(face, 1.552 + t, grow=0.66, shift=(0, -0.070)), ring(face, 1.600 + t, grow=0.98, shift=(0, -0.066)), ring(face, 1.640 + t, grow=1.035, shift=(0, -0.057))], "StreetHair")
        head.box((0.070, 0.018, 0.018), (0.002, -0.166, 1.650 + t), "StreetHair", (0, 2, 0), bevel=0.0)
        head.box((0.040, 0.012, 0.008), (0.002, -0.170, 1.630 + t), "StreetDark", bevel=0.0)
    else:
        # A knitted hat pulled down as far as it goes, and a lamp on a strap over it.
        cap = [(x, y) for x, y in oval(8, 0.098 * face_wide, 0.118)]
        loft(head, [ring(cap, 1.742 + t, grow=1.02, shift=(0, -0.040), tilt=0.10), ring(cap, 1.775 + t, grow=1.06, shift=(0, -0.038), tilt=0.08), ring(cap, 1.850 + t, grow=0.84, shift=(0, -0.030)),
                    ring(cap, 1.885 + t, grow=0.36, shift=(0, -0.022))], "StreetHatWool")
        head.box((0.050, 0.030, 0.034), (0, -0.172, 1.792 + t), "StreetDark", bevel=0.0)
        head.box((0.046, 0.012, 0.011), (0.003, -0.156, 1.630 + t), "StreetDark", bevel=0.0)
        m.marker("Lamp", (0, -0.192, 1.792 + t))
    for side, s in (("L", 1.0), ("R", -1.0)):
        shoulder, elbow, wrist = Vector((s * 0.220 * wide, 0.0, 1.450 + t)), Vector((s * 0.242 * wide, 0.0, 1.150 + t)), Vector((s * 0.242 * wide, 0.0, 0.900 + t))
        arm = piece("UpperArm" + side, shoulder)
        prism(arm, shoulder + Vector((0, 0, -0.045)), elbow, (0.080, 0.086), (0.066, 0.070), jacket, side=(0, 1, 0), extend=(0.0, 0.02))
        prism(arm, shoulder + Vector((0, 0, 0.022)), shoulder + Vector((0, 0, -0.045)), (0.034, 0.052), (0.080, 0.086), "StreetNavy", side=(0, 1, 0))
        fore = piece("Forearm" + side, elbow)
        prism(fore, elbow, wrist, (0.070, 0.072), (0.058, 0.060), jacket, side=(0, 1, 0), extend=(0.03, 0.0))
        prism(fore, wrist + Vector((0, 0, 0.115)), wrist + Vector((0, 0, 0.070)), (0.067, 0.069), (0.065, 0.067), "StreetBand", side=(0, 1, 0))
        prism(fore, wrist, wrist + Vector((0, -0.010, -0.105)), (0.056, 0.038), (0.060, 0.036), "StreetGlove", side=(0, 1, 0), n=6)
        prism(fore, wrist + Vector((0, -0.012, -0.095)), wrist + Vector((-s * 0.030, -0.018, -0.175)), (0.058, 0.034), (0.044, 0.024), "StreetGlove", side=(0, 1, 0), n=6)
        prism(fore, wrist + Vector((-s * 0.01, -0.035, -0.030)), wrist + Vector((-s * 0.020, -0.084, -0.095)), (0.022, 0.020), (0.018, 0.016), "StreetGlove", n=4)
        m.marker("Hand" + side, tuple(wrist + Vector((-s * 0.012, -0.045, -0.115))))
        hip, knee, ankle = Vector((s * 0.098 * wide, 0.005, 0.905)), Vector((s * 0.108 * wide, -0.005, 0.505)), Vector((s * 0.108 * wide, 0.015, 0.110))
        thigh = piece("Thigh" + side, hip)
        prism(thigh, hip, knee, (0.098 * wide, 0.102), (0.074, 0.078), "StreetNavy", side=(1, 0, 0), extend=(0.04, 0.03))
        shin = piece("Shin" + side, knee)
        prism(shin, knee, ankle, (0.078, 0.082), (0.066, 0.074), "StreetNavy", side=(1, 0, 0), extend=(0.03, 0.0))
        prism(shin, ankle + Vector((0, 0, 0.195)), ankle + Vector((0, 0, 0.150)), (0.073, 0.080), (0.072, 0.079), "StreetBand", side=(1, 0, 0))
        prism(shin, ankle + Vector((0, 0, 0.055)), ankle + Vector((0, 0.005, -0.075)), (0.066, 0.074), (0.068, 0.080), "StreetBoot")
        shin.box((0.120, 0.310, 0.088), (s * 0.110 * wide, -0.055, 0.044), "StreetBoot", bevel=0.0)
    print("%s tris=%d" % (name, sum(len(f.verts) - 2 for q in m.parts for f in q.bm.faces)))
    m.export(os.path.join(OUT, path))


write_materials()
blinds()
digger()
hole()
man("StreetMan", "street_man.glb", 1.20, 1.79, "StreetYellowOld", 1.12, "flaps")
man("StreetMate", "street_mate.glb", 0.94, 1.86, "StreetYellow", 0.94, "wool")
