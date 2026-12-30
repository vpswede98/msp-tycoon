"""The inside of the red shed in the sawmill's yard, and what forty years have left there.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_sawmill_shed_inside.py

Only some of them:  set ONLY=sawmill_shed_office  before the command.

Written in room coordinates, those of tools/godot/build_sawmill.gd. The measures it shares with the outside of the shed are
in mill_shed_plan.py. What stops the feet is in _shed_solids() in build_sawmill.gd.

There was a horse here until 1971, then a workshop, then for some years the computer. Each of them left when the next one came, and
nobody has thrown anything away. The wall with the computer's table is the one the box in the yard hangs on.

sawmill_shed_shell.glb     boards, posts, beams, rafters, the floor: planks by the table, packed earth in the rest
sawmill_shed_office.glb    the table, the pale place on the wall, the shelf, the nail with the lists. Markers: Sheet_1..5, Label_Tape, Label_Tin
sawmill_shed_calendar.glb  May 2008. Origin at the nail. Markers: Month, Days
sawmill_shed_switch.glb    the lamp's switch. Object: Knob
sawmill_shed_bench.glb     the workbench and what hangs over it
sawmill_shed_moped.glb     a moped under half a tarpaulin
sawmill_shed_horse.glb     the stall, the hay, the collar. Marker: Label_Horse
sawmill_shed_things.glb    a grindstone, windows, a kick sled, tins of paint, a sack
sawmill_shed_leaf_in.glb   the back of the sliding door. Origin as sawmill_shed_leaf.glb
sawmill_shed_lamp.glb      an enamel shade on a lead. Origin where the bulb is
sawmill_shed_bowl.glb      the cat's. Her name is painted on its side in build_sawmill.gd
sawmill_shed_wet.glb       what the roof has let in on the evening after the thunder
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
_only = os.environ.get("ONLY", "")
os.environ["ONLY"] = "nothing"
import kit  # noqa: E402
import bmesh  # noqa: E402
import make_sawmill as mill  # noqa: E402
import make_sawmill_hall as inside  # noqa: E402
from make_clinic import at  # noqa: E402
from make_sawmill import grid  # noqa: E402
from make_sawmill_hall import beam, blade, bx, round_, run, turned  # noqa: E402
import mill_shed_plan as shed  # noqa: E402
import mill_tools as tools  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in _only.split(",") if n]
F = shed.FLOOR
W, E = shed.WEST + 0.045, shed.EAST - 0.045
FRONT, BACK = shed.FRONT - 0.045, shed.BACK + 0.030
MID = shed.MIDDLE

# name: (colour, metallic, roughness, shader, its parameters)
OWN = {
    "BarnBeam": ("#5F5444", 0.0, 0.88, "wood", {"grain": "#3F3629", "knots": 0.9}),
    "BarnPlank": ("#776A54", 0.0, 0.82, "wood", {"grain": "#52472F", "knots": 0.9}),
    "BarnPlankWorn": ("#94815F", 0.0, 0.60, "wood", {"grain": "#6B5838", "knots": 0.6, "varnish": 0.2}),
    "BarnPlankPale": ("#A79470", 0.0, 0.85, "wood", {"grain": "#7F6B47", "knots": 0.8}),
    "BarnPlankClean": ("#93866A", 0.0, 0.62, "wood", {"grain": "#6E6146", "knots": 0.5}),
    "BarnBladeWorn": ("#5F5346", 0.15, 0.80, "surface", {"dust": 0.25, "dust_colour": "#7A4A2A", "rough_var": 0.14, "speckle": 0.45}),
    "BarnBladeBare": ("#7F7B73", 0.45, 0.62, "surface", {"dust": 0.08, "rough_var": 0.12, "speckle": 0.20}),
    "BarnResin": ("#35200F", 0.0, 0.62, "surface", {"dust": 0.10, "rough_var": 0.12}),
    "BarnBench": ("#5B4A35", 0.0, 0.55, "wood", {"grain": "#38301F", "knots": 0.7, "varnish": 0.3}),
    "BarnDark": ("#0B0907", 0.0, 1.0, "surface", {"dust": 0.0}),
    "BarnEarth": ("#4A3F30", 0.0, 1.0, "surface", {"dust": 0.35, "dust_colour": "#75664C", "speckle": 0.55, "grain_depth": 0.0022, "grain_scale": 42.0}),
"BarnHay": ("#8E7B4B", 0.0, 1.0, "sawmill_hay", {}),
    "BarnStrawOld": ("#8F7E50", 0.0, 0.95, "surface", {"dust": 0.0}),
    "BarnStrawGreen": ("#87855A", 0.0, 0.95, "surface", {"dust": 0.0}),
    "ToolForged": ("#3F3B37", 0.35, 0.72, "surface", {"dust": 0.15, "dust_colour": "#6E4A30", "rough_var": 0.16, "speckle": 0.30, "grain_depth": 0.0003, "grain_scale": 260.0}),
    "ToolBare": ("#8B8883", 0.45, 0.60, "surface", {"dust": 0.08, "rough_var": 0.10, "speckle": 0.12}),
    "ToolZinc": ("#777A78", 0.35, 0.66, "surface", {"dust": 0.15, "rough_var": 0.12, "speckle": 0.30, "dust_colour": "#7D5A3C"}),
    "ToolPaint": ("#33506A", 0.0, 0.62, "surface", {"dust": 0.25, "rough_var": 0.18, "speckle": 0.14}),
    "ToolAsh": ("#8F774F", 0.0, 0.58, "wood", {"grain": "#6A5434", "knots": 0.0, "varnish": 0.25}),
    "ToolEarth": ("#4A3B29", 0.0, 0.95, "surface", {"dust": 0.10, "speckle": 0.45}),
    "ToolReflex": ("#C9C8BE", 0.1, 0.45, "surface", {"dust": 0.30}),
    "ToolBark": ("#5A3F2B", 0.0, 0.97, "surface", {"dust": 0.30, "speckle": 0.60, "grain_depth": 0.0060, "grain_scale": 55.0}),
    "ToolCast": ("#6E6D66", 0.25, 0.70, "surface", {"dust": 0.40, "dust_colour": "#7A6748", "rough_var": 0.15, "speckle": 0.22}),
    "ToolTeal": ("#2F6260", 0.0, 0.55, "surface", {"dust": 0.35, "dust_colour": "#A98F66", "rough_var": 0.2, "speckle": 0.14}),
    "ToolCream": ("#C2B48D", 0.0, 0.60, "surface", {"dust": 0.40, "dust_colour": "#7A6748", "rough_var": 0.2, "speckle": 0.18}),
    "ToolResin": ("#241A12", 0.0, 0.55, "surface", {"dust": 0.20, "dust_colour": "#A98F66", "rough_var": 0.15}),
    "ToolBar": ("#56585A", 0.40, 0.62, "surface", {"dust": 0.05, "rough_var": 0.12, "speckle": 0.25}),
    "ToolChain": ("#4B4844", 0.40, 0.62, "surface", {"dust": 0.05, "rough_var": 0.12, "speckle": 0.25}),
    "BarnStraw": ("#B8A568", 0.0, 0.9, "surface", {"dust": 0.0}),
    "BarnTarp": ("#4E5D4A", 0.0, 0.72, "surface", {"dust": 0.55, "dust_colour": "#8A7D63", "rough_var": 0.4, "grain_depth": 0.0002, "grain_scale": 700.0}),
    "BarnMoped": ("#7A3B2A", 0.1, 0.42, "surface", {"dust": 0.45, "rough_var": 0.3, "speckle": 0.15}),
    "BarnMopedCream": ("#C1B48F", 0.0, 0.45, "surface", {"dust": 0.45, "rough_var": 0.3}),
    "BarnChrome": ("#8E8C86", 0.8, 0.42, "surface", {"dust": 0.35, "rough_var": 0.5, "speckle": 0.25}),
    "BarnSaddle": ("#2B2521", 0.0, 0.5, "surface", {"dust": 0.10, "rough_var": 0.3}),
    "BarnTyre": ("#26231F", 0.0, 0.9, "surface", {"dust": 0.5, "speckle": 0.2}),
    "BarnSandstone": ("#8C7B66", 0.0, 0.95, "surface", {"dust": 0.2, "speckle": 0.5, "grain_depth": 0.0004, "grain_scale": 300.0}),
    "BarnLeather": ("#3E2A1C", 0.0, 0.62, "surface", {"dust": 0.35, "speckle": 0.25, "rough_var": 0.4, "grain_depth": 0.0004, "grain_scale": 260.0}),
    "BarnSack": ("#8D7A57", 0.0, 0.97, "surface", {"dust": 0.15, "speckle": 0.5, "grain_depth": 0.0006, "grain_scale": 420.0}),
    "BarnSackDark": ("#6F5F43", 0.0, 0.97, "surface", {"dust": 0.15, "speckle": 0.5, "grain_depth": 0.0006, "grain_scale": 420.0}),
    "BarnSackWet": ("#3E3422", 0.0, 0.55, "surface", {"dust": 0.0, "speckle": 0.4, "grain_depth": 0.0006, "grain_scale": 420.0}),
    "BarnWater": ("#1C1712", 0.0, 0.08, "surface", {"dust": 0.0, "rough_var": 0.02}),
    "BarnFalu": ("#6E2A20", 0.0, 0.85, "surface", {"dust": 0.1, "speckle": 0.2}),
    "BarnZinc": ("#7F837F", 0.6, 0.55, "surface", {"dust": 0.3, "rough_var": 0.4, "speckle": 0.2}),
    "BarnShade": ("#3B4F42", 0.0, 0.32, "surface", {"dust": 0.35, "rough_var": 0.2}),
    "BarnShadeIn": ("#D9D3BE", 0.0, 0.35, "surface", {"dust": 0.05}),
    "BarnEnamel": ("#D5CFBC", 0.0, 0.26, "surface", {"dust": 0.05, "rough_var": 0.15}),
    "BarnEnamelBlue": ("#2D4663", 0.0, 0.30, "surface", {"dust": 0.05}),
    "BarnBakelite": ("#241A14", 0.0, 0.34, "surface", {"dust": 0.15, "rough_var": 0.2}),
    "BarnPaper": ("#CFC5A8", 0.0, 0.9, "surface", {"dust": 0.05, "speckle": 0.12}),
    "BarnPaperOld": ("#BDAE88", 0.0, 0.9, "surface", {"dust": 0.10, "speckle": 0.12}),
    "BarnRing": ("#3D2A1A", 0.0, 0.5, "surface", {"dust": 0.0}),
}
for _name, (_colour, _metal, _rough, _shader, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _metal, _rough, 0.0, 1.0)
kit.MATERIALS.update({"BarnBoards": ("#6A5D49", 0.0, 0.9, 0.0, 1.0), "BarnGlass": ("#9FA79B", 0.0, 0.2, 0.0, 0.30), "BarnBulbGlow": ("#FFD9A0", 0.0, 0.4, 3.0, 1.0)})
WOODS = ("BarnPlank", "BarnBeam", "BarnPlank", "SawPineGrey", "BarnPlankPale", "BarnPlank")
MAKERS = {}


def write_materials():
    own, inside.OWN = inside.OWN, OWN
    inside.write_materials()
    inside.OWN = own
    lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "", '[ext_resource type="Shader" path="res://game/materials/shaders/sawmill_boards.gdshader" id="1"]', "",
             "[resource]", 'resource_name = "BarnBoards"', 'shader = ExtResource("1")', "shader_parameter/wood = Color(0.3900, 0.3250, 0.2350, 1)",
             "shader_parameter/grey = Color(0.3500, 0.3250, 0.2800, 1)", "shader_parameter/dust = Color(0.5200, 0.4600, 0.3600, 1)",
             "shader_parameter/kept_at = Vector2(-18.497, 0.520)", "shader_parameter/kept_size = Vector2(0.213, 0.200)"]
    with open(os.path.join(mill.MATERIAL_OUT, "BarnBoards.tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def model(function):
    MAKERS[function.__name__] = function
    return function


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def nail(b, x, y, z, way):
    """A nail in a wall, slanting up. way: where the room is, as (x, z)."""
    round_(b, (x, y, z), (x + 0.045 * way[0], y + 0.010, z + 0.045 * way[1]), 0.0022, "SawIron", 6)


def straws(b, blades, mat="BarnStraw"):
    """Many stalks in one go, each a bent strip through three points, seen from both sides: [(points, half as wide), ...]"""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    for (p, q, r), w in blades:
        p, q, r = Vector(p), Vector(q), Vector(r)
        side = (r - p).cross(Vector((0, 0, 1)))
        side = side.normalized() * w if side.length > 1e-6 else Vector((w, 0, 0))
        for s in (1, -1):
            a = [tmp.verts.new(v) for v in (p - side * s, p + side * s, q + side * s, q - side * s, r)]
            tmp.faces.new(a[:4])
            tmp.faces.new((a[3], a[2], a[4]))
    b._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def heap_of_hay(b, cx, cz, y, rx, rz, high, seed, room, loose=1.0, hang=None):
    """Hay that has lain for a long time. A closed shape: forkfuls that have settled into each other, with a thick edge, and stalks out
    of all of it, over the edge and round about. room: (x from, x to, z from, z to), what it lies between. hang: the x of an edge it hangs over."""
    rng = random.Random(seed)
    segs, count = 46, 15
    lobes = [(k, rng.uniform(0, 6.28), rng.uniform(0.10, 0.22) / k) for k in (2, 3, 5, 7, 11)]
    forks = [(rng.uniform(-0.75, 0.75) * rx, rng.uniform(-0.75, 0.75) * rz, rng.uniform(0.22, 0.48) * min(rx, rz), rng.uniform(0.10, 0.26)) for _ in range(13)]
    waves = [(rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(0, 6.28), rng.uniform(0.012, 0.030)) for _ in range(5)] + [(rng.uniform(-24, 24), rng.uniform(-24, 24), rng.uniform(0, 6.28), rng.uniform(0.004, 0.010)) for _ in range(5)]
    reach = lambda a: 1.0 + sum(k * math.sin(n * a + ph) for n, ph, k in lobes)  # noqa: E731

    def keep(x, yy, z, near=0.0):
        x, z = min(max(x, room[0] + near), room[1] - near), min(max(z, room[2] + near), room[3] - near)
        # Up in the loft the roof comes down to it: there it lies against the tin and never goes through it.
        return x, min(yy, shed.roof(max(shed.BACK, min(shed.FRONT, z))) - 0.16 - near), z

    def on(t, a):
        """A point of its surface: t is 0 in the middle and 1 at the edge."""
        dx, dz = rx * t * reach(a) * math.cos(a), rz * t * reach(a) * math.sin(a)
        h = high * max(0.0, 1.0 - t ** 2.3) ** 0.62
        h += high * max((k * max(0.0, 1.0 - ((dx - fx) ** 2 + (dz - fz) ** 2) / (r * r)) ** 0.5 for fx, fz, r, k in forks), default=0.0) * min(1.0, 4.0 * (1.0 - t))
        h += sum(k * math.sin(u * dx + v * dz + ph) for u, v, ph, k in waves) * min(1.0, 5.0 * (1.0 - t))
        return keep(cx + dx, y + max(h, 0.0), cz + dz)
    rows = []
    for i in range(count + 1):
        t = (0.05 + 0.95 * (1.0 - (1.0 - i / count) ** 1.5)) if i else 0.05
        rows.append([at(*on(t, 2 * math.pi * (j % segs) / segs)) for j in range(segs + 1)])
    middle = on(0.0, 0.0)
    rows = [[at(*middle)] * (segs + 1)] + rows
    # Its foot, and what is under it: from below, between the planks of the loft, one looks up at hay as well.
    foot = [at(*keep(cx + rx * reach(2 * math.pi * (j % segs) / segs) * math.cos(2 * math.pi * (j % segs) / segs), y - 0.012, cz + rz * reach(2 * math.pi * (j % segs) / segs) * math.sin(2 * math.pi * (j % segs) / segs))) for j in range(segs + 1)]
    grid(b, [rows[0]] + rows[1:] + [foot, [at(*keep(cx, y - 0.012, cz))] * (segs + 1)], "BarnHay")

    def lay(x, yy, z, turn, long, rise, low):
        """A stalk from here. It bows, and its far end drops down on what is under it."""
        mx, mz, ex, ez = x + math.cos(turn) * long * 0.5, z + math.sin(turn) * long * 0.5, x + math.cos(turn) * long, z + math.sin(turn) * long
        def top(px, pz):
            dx, dz = (px - cx) / rx, (pz - cz) / rz
            a = math.atan2(dz, dx)
            t = math.hypot(dx, dz) / reach(a)
            return on(t, a)[1] if t < 1.0 else low
        return [at(*keep(x, yy + 0.002, z, 0.006)), at(*keep(mx, max(top(mx, mz) + 0.004, yy) + long * rise, mz, 0.006)), at(*keep(ex, top(ex, ez) + 0.003 + long * rise * rng.uniform(0.0, 1.5), ez, 0.006))]
    piles = {"BarnStraw": [], "BarnStrawOld": [], "BarnStrawGreen": []}
    area = rx * rz
    for _ in range(int(150 * area * loose + 40)):       # tufts: stalks that came on the same fork
        a, t = rng.uniform(0, 6.28), math.sqrt(rng.random()) * 1.02
        x, yy, z = on(min(t, 0.99), a)
        turn = rng.uniform(0, 6.28)
        mat = rng.choice(("BarnStraw", "BarnStrawOld", "BarnStrawOld", "BarnStraw", "BarnStrawGreen"))
        for _ in range(rng.randint(4, 7)):
            sx, sz = x + rng.gauss(0, 0.030), z + rng.gauss(0, 0.030)
            piles[mat].append((lay(sx, yy, sz, turn + rng.gauss(0, 0.35), rng.uniform(0.09, 0.24), rng.uniform(0.0, 0.16), y + 0.003), rng.uniform(0.0008, 0.0018)))
    for _ in range(int((70 + 130 * (rx + rz)) * loose)):       # and round it, thinner the further from it
        a = rng.uniform(0, 6.28)
        t = 0.93 + abs(rng.gauss(0, 0.20))
        x, z = cx + rx * t * reach(a) * math.cos(a), cz + rz * t * reach(a) * math.sin(a)
        if not (room[0] < x < room[1] and room[2] < z < room[3]):
            continue
        piles[rng.choice(("BarnStraw", "BarnStrawOld"))].append((lay(x, on(t, a)[1] if t < 1.0 else y + 0.002, z, rng.uniform(0, 6.28), rng.uniform(0.07, 0.22), rng.uniform(0.0, 0.05), y + 0.003), rng.uniform(0.0008, 0.0017)))
    if hang:
        x, z0, z1, drop = hang
        for _ in range(int(120 * (z1 - z0))):
            z, l = rng.uniform(z0, z1), rng.uniform(0.05, 0.10) + 0.22 * rng.random() ** 3 * drop
            piles[rng.choice(("BarnStraw", "BarnStrawOld"))].append(([at(x + 0.10, y + 0.03, z), at(x - 0.008, y + 0.004, z + rng.gauss(0, 0.02)), at(x - 0.02 - 0.03 * rng.random(), y - l, z + rng.gauss(0, 0.05))], 0.0014))
    for mat, blades in piles.items():
        if blades:
            straws(b, blades, mat)


def straw(b, x, y, z, rng, long, rise=0.35):
    turn = rng.uniform(0, 6.28)
    l, up = long * rng.uniform(0.5, 1.4), rng.uniform(-0.02, rise) * long
    dx, dz = math.cos(turn) * l, math.sin(turn) * l
    straws(b, [([at(x, y, z), at(x + dx * 0.5 - dz * 0.06, y + up * 0.7 + 0.002, z + dz * 0.5 + dx * 0.06), at(x + dx, y + up, z + dz)], 0.0013)])


def worn_blade(b, x, y, z, r, teeth, start):
    """A circular blade at the end of its days, flat against the wall: teeth filed low and uneven, a few gone, resin burnt on behind them,
    and a bare ring where the collar sat."""
    rng = random.Random(int(r * 1000))
    def p(rr, a, lift=0.0):
        return at(x + rr * math.cos(a), y + rr * math.sin(a), z + 0.0015 + lift)
    gone = {rng.randrange(teeth) for _ in range(3)}
    step, rim = 2 * math.pi / teeth, []
    for k in range(teeth):
        tip = 0.925 if k in gone else 1.0 - rng.uniform(0.0, 0.034)
        for t, rr in ((0.0, tip), (0.09, tip - 0.012), (0.20, 0.915), (0.38, 0.900), (0.60, 0.918), (0.90, tip - 0.022)):
            rim.append((r * min(rr, tip), start + step * (k + t), t))
    n = len(rim)
    for i in range(n):
        (r0, a0, t0), (r1, a1, _) = rim[i], rim[(i + 1) % n]
        a1 += 2 * math.pi if i == n - 1 else 0.0
        for inner, outer in ((0.55, 0.80), (0.25, 0.55), (0.0, 0.25)):
            ring = [p(r * inner, a0), p(r * outer, a0), p(r * outer, a1), p(r * inner, a1)]
            b.poly(ring if inner else ring[1:], "BarnBladeWorn")
        b.poly([p(r * 0.80, a0), p(r0, a0), p(r1, a1), p(r * 0.80, a1)], "BarnBladeWorn")
        b.poly([p(r0, a0), p(r0, a0, -0.003), p(r1, a1, -0.003), p(r1, a1)], "BarnBladeBare" if t0 in (0.0, 0.90) else "BarnBladeWorn")
    # Resin, thickest where the chips were thrown and thinner where it hangs lowest.
    parts, reach = 120, []
    for i in range(parts):
        a = 2 * math.pi * i / parts
        reach.append(max(0.0, 0.5 + 0.5 * math.sin(3 * a + r * 40) + 0.35 * math.sin(11 * a) + rng.uniform(-0.45, 0.35)))
    for i in range(parts):
        a0, a1 = 2 * math.pi * i / parts, 2 * math.pi * (i + 1) / parts
        h0, h1 = reach[i], reach[(i + 1) % parts]
        if h0 > 0.12 and h1 > 0.12:
            b.poly([p(r * (0.885 - 0.115 * h0), a0, 0.0005), p(r * 0.885, a0, 0.0005), p(r * 0.885, a1, 0.0005), p(r * (0.885 - 0.115 * h1), a1, 0.0005)], "BarnResin")
    for i in range(40):
        a0, a1 = 2 * math.pi * i / 40, 2 * math.pi * (i + 1) / 40
        for inner, outer, mat in ((0.017, 0.052, "BarnBladeBare"), (0.052, 0.0555, "BarnResin")):
            b.poly([p(inner, a0, 0.0006), p(outer, a0, 0.0006), p(outer, a1, 0.0006), p(inner, a1, 0.0006)], mat)


# ------------------------------------------------------------------------ the house
@model
def sawmill_shed_shell():
    m = kit.Model("SawmillShedShell")
    b = m.root
    rng = random.Random(41)
    a, c, top = shed.DOOR
    eave = shed.roof(shed.FRONT) + 0.02

    # The front wall round the door, and both gables. Seen from inside.
    def wall(x0, x1, y0, y1):
        b.poly([at(x1, y0, FRONT), at(x0, y0, FRONT), at(x0, y1, FRONT), at(x1, y1, FRONT)], "BarnBoards")
    wall(W, a, F - 0.06, eave)
    wall(a, c, top, eave)
    wall(c, E, F - 0.06, eave)
    gable = [(FRONT, F - 0.06), (FRONT, eave), (MID, shed.roof(MID) + 0.02), (BACK, eave), (BACK, F - 0.06)]
    b.poly([at(W, y, z) for z, y in reversed(gable)], "BarnBoards")
    b.poly([at(E, y, z) for z, y in gable], "BarnBoards")
    for s in (-1, 1):
        z = MID + s * 4.0
        pts = [at(W - 0.03, shed.roof(MID), MID), at(E + 0.03, shed.roof(MID), MID), at(E + 0.03, shed.roof(z), z), at(W - 0.03, shed.roof(z), z)]
        b.poly(pts if s > 0 else pts[::-1], "BarnBoards")
    # The hatch in the gable, where the hay went in: its frame, two boards nailed across, and a bolt.
    for z0, z1, y0, y1 in ((-18.50, -18.43, 2.28, 3.22), (-17.57, -17.50, 2.28, 3.22), (-18.50, -17.50, 3.15, 3.24), (-18.50, -17.50, 2.26, 2.35)):
        bx(b, (W, y0, z0), (W + 0.06, y1, z1), "BarnBeam", 0.004)
    beam(b, (W + 0.035, 2.44, -18.42), (W + 0.035, 3.06, -17.58), 0.10, 0.022, "BarnPlankPale")
    bx(b, (W + 0.02, 2.72, -18.02), (W + 0.05, 2.76, -17.60), "SawRust", 0.002)

    # The back wall, board for board as the outside has it. Where a lath is left there is one more board behind the joint, or it is black.
    for x0, x1, lath in shed.back_boards():
        lo, hi = max(x0, W), min(x1, E)
        if hi - lo < 0.02:
            continue
        b.box((2.42 + 0.56, 0.020, hi - lo), at((lo + hi) / 2, (F - 0.06 + 2.42) / 2, shed.BACK + 0.034), rng.choice(WOODS), rot=(0, 90, 0), bevel=0.0)
        if lath:
            b.poly([at(x1 - 0.004, F, shed.BACK + 0.028), at(x1 + 0.008, F, shed.BACK + 0.028), at(x1 + 0.008, 2.42, shed.BACK + 0.028), at(x1 - 0.004, 2.42, shed.BACK + 0.028)], "BarnDark")

    # Posts, rails and beams. The posts are round on the side the axe never got to.
    old = "BarnBeam"
    for x in (14.12, 16.42, 19.18, 21.60, 23.72, 25.88):
        bx(b, (x - 0.06, F - 0.03, BACK), (x + 0.06, 2.30, BACK + 0.12), old, 0.008)
        bx(b, (x - 0.06, F - 0.03, FRONT - 0.12), (x + 0.06, 2.30, FRONT), old, 0.008)
    for z in (-20.05, -16.15):
        bx(b, (W, F - 0.03, z - 0.06), (W + 0.11, shed.roof(z), z + 0.06), old, 0.008)
        bx(b, (E - 0.11, F - 0.03, z - 0.06), (E, shed.roof(z), z + 0.06), old, 0.008)
    for y in (0.62, 1.62):
        bx(b, (W, y - 0.045, BACK), (E, y + 0.045, BACK + 0.07), "BarnPlank", 0.004)
        bx(b, (E - 0.07, y - 0.045, BACK), (E, y + 0.045, FRONT), "BarnPlank", 0.004)
        for x0, x1 in ((W, a - 0.10), (c + 0.10, E)):
            bx(b, (x0, y - 0.045, FRONT - 0.07), (x1, y + 0.045, FRONT), "BarnPlank", 0.004)
    # By the table the rails were sawn away, for the shelf and the screen.
    for z0, z1 in ((BACK, -19.55), (-17.02, FRONT)):
        for y in (0.62, 1.62):
            bx(b, (W, y - 0.045, z0), (W + 0.07, y + 0.045, z1), "BarnPlank", 0.004)
    for z in (BACK + 0.06, FRONT - 0.06):
        bx(b, (W, 2.26, z - 0.07), (E, 2.40, z + 0.07), old, 0.006)
    # Tie beams, hewn. The one over the table has a row of hooks that something heavy has hung in.
    for x in (16.42, 19.18, 21.60, 23.72):
        beam(b, (x, 2.24, BACK), (x, 2.24, FRONT), 0.15, 0.17, old, 0.014)
        for s in (-1, 1):
            beam(b, (x, 1.72, MID + s * 3.90), (x, 2.16, MID + s * 3.42), 0.09, 0.10, old, 0.006)
    for z in (-19.6, -18.9, -17.2):
        run(b, [(16.42, 2.16, z), (16.42, 2.09, z), (16.45, 2.06, z), (16.48, 2.08, z)], 0.005, "SawRust", 0.02, 6)
    x = 14.75
    while x < 25.9:
        for s in (-1, 1):
            beam(b, (x, shed.roof(shed.FRONT) - 0.07, MID + s * 3.99), (x, shed.roof(MID) - 0.07, MID), 0.075, 0.13, old, 0.004)
        x += 1.19
    bx(b, (W, shed.roof(MID) - 0.15, MID - 0.025), (E, shed.roof(MID) - 0.02, MID + 0.025), old)
    # A loft over the east end: loose planks on the beams, and hay that was too far in to be worth fetching.
    z = BACK + 0.16
    k = 0
    while z < -14.3:
        w = rng.uniform(0.15, 0.22)
        if k not in (9, 10, 21, 30):
            bx(b, (21.52 + 0.05 * (k % 4), 2.33 + 0.006 * (k % 3), z), (25.94, 2.36 + 0.006 * (k % 3), z + w - 0.012), rng.choice(WOODS))
        z += w
        k += 1
    for cx, cz, rx, rz, h, seed in ((24.1, -20.2, 1.55, 1.40, 0.95, 3), (23.0, -18.4, 1.10, 1.30, 0.55, 5), (24.9, -16.6, 0.90, 1.35, 0.60, 8)):
        heap_of_hay(b, cx, cz, 2.372, rx, rz, h, seed, (21.58, E - 0.01, BACK + 0.03, FRONT - 0.02), 0.55, (21.53, cz - 0.9 * rz, cz + 0.8 * rz, 1.0) if seed == 5 else None)

    # The door's posts and lintel from inside, and the sill the horse has worn.
    for x, s in ((a, -1), (c, 1)):
        bx(b, (min(x, x + s * 0.10), F - 0.05, FRONT - 0.09), (max(x, x + s * 0.10), top + 0.02, shed.FRONT - 0.005), old, 0.010)
    bx(b, (a - 0.12, top, FRONT - 0.10), (c + 0.12, top + 0.16, shed.FRONT - 0.005), old, 0.008)
    for x0, x1, y in ((a, a + 0.62, -0.470), (a + 0.62, a + 1.96, -0.486), (a + 1.96, c, -0.473)):
        bx(b, (x0, F - 0.06, shed.FRONT - 0.16), (x1, y, shed.FRONT - 0.01), "BarnPlankWorn", 0.010)

    # The floor. Planks where the table stands, with one that has been put in later. Packed earth in the rest.
    b.poly([at(W, F - 0.045, FRONT), at(16.36, F - 0.045, FRONT), at(16.36, F - 0.045, BACK), at(W, F - 0.045, BACK)], "BarnDark")
    z, k = BACK, 0
    while z < FRONT - 0.02:
        w = min(rng.uniform(0.150, 0.215), FRONT - z)
        split = rng.uniform(14.9, 15.7)
        mats = (rng.choice(WOODS), rng.choice(WOODS))
        if -19.2 < z < -17.4:
            mats = ("BarnPlankWorn", "BarnPlankWorn" if k % 2 else "BarnPlank")
        for x0, x1, mat in ((W, split - 0.002, mats[0]), (split + 0.002, 16.33 + rng.uniform(-0.04, 0.05), mats[1])):
            drop = rng.uniform(0.0, 0.004)
            bx(b, (x0, F - 0.030 - drop, z + 0.0025), (x1, F - drop, z + w - 0.0025), "BarnPlankPale" if k == 17 and x0 > 14.5 else mat, 0.0015)
        z += w
        k += 1
    rows = []
    nx, nz = 26, 21
    for j in range(nz + 1):
        row = []
        for i in range(nx + 1):
            x, z = 16.30 + (E - 16.30) * i / nx, BACK + (FRONT - BACK) * j / nz
            # Lowest where one walks: from the door to the table, and to the bench.
            path = min(abs(x - 17.7) / 0.7, 3.0) if z > -17.5 else min(abs(z + 18.2) / 0.8, 3.0)
            y = F - 0.016 * math.exp(-path * path) + 0.007 * math.sin(3.1 * x + 1.7 * z) + 0.005 * math.sin(7.3 * z - 2.2 * x)
            row.append(at(x, y if 0 < i else F - 0.02, z))
        rows.append(row)
    grid(b, rows[::-1], "BarnEarth")
    # Straws on it, more of them the nearer the stall.
    for _ in range(420):
        x = 16.7 + 9.1 * math.sqrt(rng.random())
        straw(b, x, F + 0.012, rng.uniform(BACK + 0.3, FRONT - 0.3), rng, 0.09, 0.10)
    save(m, "sawmill_shed_shell")


# ------------------------------------------------------------------------ where the computer stood
TABLE = (W + 0.01, 14.80, -19.42, -17.62, 0.24)     # x from, x to, z from, z to, its top


@model
def sawmill_shed_office():
    m = kit.Model("SawmillShedOffice")
    b = m.root
    rng = random.Random(17)
    x0, x1, z0, z1, y = TABLE
    # A table of his own planks on two trestles. The front edge is dark from forearms.
    x, k = x0, 0
    for wide, mat in ((0.17, "BarnPlank"), (0.205, "BarnPlankPale"), (0.185, "BarnPlank"), (0.172, "BarnPlankWorn")):
        bx(b, (x, y - 0.034, z0 + 0.02 * (k % 2)), (x + wide - 0.003, y, z1 - 0.013 * (k % 3)), mat, 0.003)
        x += wide
        k += 1
    for z in (z0 + 0.24, z1 - 0.30):
        for s in (-1, 1):
            beam(b, (14.16, F, z + s * 0.17), (14.20, y - 0.10, z + s * 0.03), 0.06, 0.045, "BarnBeam", 0.003)
            beam(b, (14.72, F, z + s * 0.17), (14.68, y - 0.10, z + s * 0.03), 0.06, 0.045, "BarnBeam", 0.003)
        bx(b, (14.10, y - 0.115, z - 0.035), (14.78, y - 0.034, z + 0.035), "BarnBeam", 0.004)
        bx(b, (14.15, F + 0.18, z - 0.10), (14.73, F + 0.205, z - 0.06), "BarnPlank")

    # What six years of standing there have left. In the dust: the foot of a screen, the case beside it, the keys, and a mug that always stood in one place.
    up = y + 0.0009
    def clean(points, mat="BarnPlankWorn", lift=0.0):
        b.poly([at(px, up + lift, pz) for px, pz in points], mat)
    def patch(cx, cz, w, d, turn, mat="BarnPlankWorn", lift=0.0):
        s, c = math.sin(math.radians(turn)), math.cos(math.radians(turn))
        clean([(cx + c * px - s * pz, cz + s * px + c * pz) for px, pz in ((w / 2, d / 2), (w / 2, -d / 2), (-w / 2, -d / 2), (-w / 2, d / 2))], mat, lift)
    # An even film of dust lies over it, as a lid with holes would. The boards themselves are dusty already, so only the clean places are laid out.
    oval = [(14.30 + 0.105 * math.cos(-t * math.pi / 12), -18.50 + 0.135 * math.sin(-t * math.pi / 12)) for t in range(24)]
    clean(oval, "BarnPlankClean")
    patch(14.29, -18.98, 0.42, 0.19, 1.5, "BarnPlankClean")
    patch(14.61, -18.47, 0.165, 0.45, -2.0, "BarnPlankClean", 0.0002)
    for cx, cz, r, broken in ((14.585, -18.045, 0.040, 0), (14.603, -18.020, 0.040, 7), (14.567, -18.052, 0.040, 13)):
        n = 30
        for t in range(n):
            if broken and (t + broken) % n < 9:
                continue
            p, q = 2 * math.pi * t / n, 2 * math.pi * (t + 1) / n
            clean([(cx + r * math.cos(p), cz + r * math.sin(p)), (cx + (r - 0.0045) * math.cos(p), cz + (r - 0.0045) * math.sin(p)), (cx + (r - 0.0045) * math.cos(q), cz + (r - 0.0045) * math.sin(q)), (cx + r * math.cos(q), cz + r * math.sin(q))], "BarnRing", 0.0004)
    # The wall behind the screen has not seen the sun: that paler square is in the boards themselves (kept_at in BarnBoards).

    # A shelf over it: two brackets of iron, and what nobody took along.
    bx(b, (W, 1.03, -19.36), (W + 0.21, 1.052, -18.10), "BarnPlank", 0.003)
    for z in (-19.18, -18.28):
        bx(b, (W, 0.86, z - 0.014), (W + 0.006, 1.03, z + 0.014), "SawIron")
        beam(b, (W + 0.004, 0.88, z), (W + 0.18, 1.026, z), 0.020, 0.006, "SawIron")
    # A tin of screws, a jar with pencils that are too short, a box for staples, a manual that has got damp and lies open on its face.
    turned(b, (14.14, 1.052, -19.22), (14.14, 1.30, -19.22), [(0, 0), (0.050, 0), (0.050, 0.118), (0.0525, 0.119), (0.0525, 0.137), (0, 0.137)], "SawTinRed", 26)
    # Its label goes nearly all the way round. A corner has come loose and is gone.
    for lo, hi, mat, out in ((1.0790, 1.1450, "BarnPaperOld", 0.0502), (1.0830, 1.0845, "SawTinRed", 0.0503), (1.1395, 1.1410, "SawTinRed", 0.0503)):
        for k in range(34):
            a, c = math.radians(-122 + 7.2 * k), math.radians(-122 + 7.2 * (k + 1))
            loss = [max(0.0, 0.030 * (1 - (k + q) / 4)) if mat == "BarnPaperOld" else 0.0 for q in (0, 1)]
            if mat != "BarnPaperOld" and k < 4:
                continue
            b.poly([at(14.14 + out * math.cos(p), h, -19.22 - out * math.sin(p)) for p, h in ((a, lo), (c, lo), (c, hi - loss[1]), (a, hi - loss[0]))], mat)
    m.marker("Label_Tin", at(14.14, 1.112, -19.22), rot=(0, 0, 90))
    turned(b, (14.17, 1.052, -19.02), (14.17, 1.30, -19.02), [(0, 0), (0.034, 0), (0.036, 0.09), (0.0335, 0.09), (0.032, 0.004), (0, 0.004)], "BarnGlass", 20)
    for k, (dx, dz, tall) in enumerate(((0.010, 0.016, 0.085), (-0.012, 0.006, 0.070), (0.004, -0.016, 0.11))):
        round_(b, (14.17 + dx * 0.4, 1.057, -19.02 + dz * 0.4), (14.17 + dx * 1.7, 1.057 + tall, -19.02 + dz * 1.7), 0.0037, ("SawTinRed", "SawPineOiled", "HallYellow")[k], 6)
    bx(b, (14.10, 1.052, -18.88), (14.17, 1.078, -18.77), "BarnPaperOld", 0.001)
    b.box((0.155, 0.205, 0.006), at(14.15, 1.073, -18.45), "SawBinderGrey", rot=(3, 5, 8), bevel=0.001)
    b.box((0.155, 0.205, 0.006), at(14.155, 1.060, -18.44), "BarnPaperOld", rot=(-2, 2, 11), bevel=0.001)

    # The nail with the lists: five that can be seen, and a thick heap under them. The holes in the corners are torn upward.
    nz, ny = -19.02, 0.90
    nail(b, W, ny + 0.004, nz, (1, 0))
    leans = (-1.5, 1.7, -2.3, 0.9, 3.1)
    for k in range(9, -1, -1):
        lean = leans[k] if k < 5 else rng.uniform(-9, 9)
        out = W + 0.006 + 0.0018 * (9 - k)
        # The lower they lie, the further down they have slid on the nail, so each shows its last line. That line says which day it is from.
        drop = 0.023 * k if k < 5 else 0.094 + 0.002 * k
        turn = Matrix.Translation(at(out, ny - drop, nz)) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(lean), 4, "Y")
        old, b.xform = b.xform, turn
        w, h, curl = 0.210, 0.297, 0.019 - 0.0012 * k
        rows = [[(-w / 2 + w * i / 5, -curl * (t / 6) ** 3 - 0.002 * math.sin(math.pi * i / 5) * (t / 6), 0.022 - h * t / 6) for i in range(6)] for t in range(7)]
        grid(b, rows[::-1], "BarnPaper" if k < 3 else "BarnPaperOld", both=True)
        b.xform = old
        if k < 5:
            m.marker("Sheet_%d" % (k + 1), (0, 0, 0), xform=turn @ Matrix.Translation((0, -0.0034, 0.022)))
            m.marker("Foot_%d" % (k + 1), (0, 0, 0), xform=turn @ Matrix.Translation((0, -curl * 0.88 - 0.0034, 0.022 - h * 0.963)))

    # A kitchen chair with a mended leg, turned from the table as when one gets up.
    old, b.xform = b.xform, Matrix.Translation(at(15.27, F, -18.62)) @ Matrix.Rotation(math.radians(68), 4, "Z")
    seat = 0.445
    b.box((0.40, 0.39, 0.026), (0, 0, seat), "BarnMopedCream", bevel=0.010, segs=2)
    b.box((0.27, 0.24, 0.0015), (0.0, -0.02, seat + 0.0137), "BarnPlankWorn", bevel=0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            foot = Vector((sx * 0.185, sy * 0.180, 0.0))
            head = Vector((sx * 0.150, sy * 0.150, seat - 0.01))
            b.tube([foot, (foot + head) / 2, head], 0.0135, "BarnMopedCream", segs=8, step=0.2)
        b.tube([(sx * 0.170, -0.165, 0.17), (sx * 0.170, 0.165, 0.17)], 0.0085, "BarnMopedCream", segs=6)
        b.tube([(sx * 0.150, 0.165, seat), (sx * 0.160, 0.215, 0.70), (sx * 0.165, 0.250, 0.90)], 0.0125, "BarnMopedCream", segs=8, step=0.06)
    for z, h in ((0.86, 0.070), (0.68, 0.045)):
        b.box((0.33, 0.016, h), (0, 0.246 if z > 0.8 else 0.212, z), "BarnMopedCream", rot=(-9, 0, 0), bevel=0.005)
    b.tube([(0.180, -0.176, 0.06), (0.178, -0.172, 0.13)], 0.0165, "MaskingTape" if "MaskingTape" in kit.MATERIALS else "BarnPaperOld", segs=10)
    b.xform = old

    # How it got its power: a pipe through the wall from the box in the yard, a socket nobody uses now, and the lamp's switch by it.
    bx(b, (W, 0.395, -17.55), (W + 0.036, 0.47, -17.475), "BarnBakelite", 0.006)
    turned(b, (W + 0.034, 0.4325, -17.5125), (W + 0.10, 0.4325, -17.5125), [(0.0275, 0), (0.0285, 0.006), (0.021, 0.005), (0.020, -0.004), (0, -0.004)], "BarnBakelite", 22)
    run(b, [(W - 0.02, 0.53, -17.85), (W + 0.010, 0.53, -17.85), (W + 0.012, 0.53, -17.60), (W + 0.012, 0.50, -17.5125), (W + 0.012, 0.47, -17.5125)], 0.0052, "SawKeyCream", 0.03, 8)
    run(b, [(W + 0.012, 0.53, -17.60), (W + 0.012, 0.53, -17.30), (W + 0.012, 0.56, -17.24), (W + 0.012, 0.70, -17.24)], 0.0052, "SawKeyCream", 0.03, 8)
    for y_, z_ in ((0.53, -17.76), (0.53, -17.40), (0.62, -17.24)):
        bx(b, (W, y_ - 0.009, z_ - 0.009), (W + 0.020, y_ + 0.009, z_ + 0.009), "SawKeyCream", 0.002)
    # From the switch up the wall and out along the beam to the lamp.
    run(b, [(W + 0.012, 0.78, -17.24), (W + 0.012, 2.10, -17.24), (W + 0.03, 2.16, -17.24)], 0.0048, "SawKeyCream", 0.03, 8)
    for y_ in (1.05, 1.42, 1.86):
        bx(b, (W, y_ - 0.007, -17.250), (W + 0.018, y_ + 0.007, -17.230), "SawKeyCream", 0.002)
    m.marker("Lead_Pipe", at(W + 0.03, 2.16, -17.24))
    save(m, "sawmill_shed_office")


@model
def sawmill_shed_switch():
    """An old turning switch of bakelite. Origin on the wall, its middle. The front is -Y. Object Knob turns round its own middle."""
    m = kit.Model("SawmillShedSwitch")
    b = m.root
    b.lathe([(0, 0.0), (0.031, 0.0), (0.0315, 0.008), (0.027, 0.020), (0.015, 0.0235), (0, 0.0235)], "BarnBakelite", rot=(90, 0, 0), segs=30)
    k = m.part("Knob", weighted=False)
    k.pivot = (0, -0.0235, 0)
    k.box((0.0095, 0.013, 0.034), (0, -0.0300, 0), "BarnBakelite", bevel=0.003, segs=2)
    k.box((0.0025, 0.0006, 0.010), (0, -0.0367, 0.010), "SawKeyCream", bevel=0.0)
    save(m, "sawmill_shed_switch")


@model
def sawmill_shed_calendar():
    m = kit.Model("SawmillShedCalendar")
    b = m.root
    # A page a month, given away by somebody who sold chains. The corner has curled in the damp.
    w, h = 0.25, 0.36
    rows = [[(-w / 2 + w * i / 6, -0.0015 - 0.022 * max(0.0, (t / 8 - 0.55)) ** 2 * (1.0 + 1.6 * i / 6), 0.012 - h * t / 8) for i in range(7)] for t in range(9)]
    grid(b, rows[::-1], "BarnPaper", both=True)
    b.box((w, 0.0024, 0.016), (0, -0.0014, 0.005), "SawTinRed", bevel=0.0004)
    b.cyl(0.0026, 0.006, (0, -0.002, 0.004), "BareZinc", rot=(82, 0, 0), segs=8)
    b.poly([(-0.112, -0.0032, -0.105), (0.112, -0.0032, -0.105), (0.112, -0.0032, -0.016), (-0.112, -0.0032, -0.016)], "SawBinderGreen")
    # On it: links of a chain, drawn as plain rings.
    for i in range(5):
        cx = -0.084 + 0.042 * i
        for t in range(14):
            p, q = 2 * math.pi * t / 14, 2 * math.pi * (t + 1) / 14
            sx, sz = (0.028, 0.012) if i % 2 == 0 else (0.018, 0.0045)
            b.poly([(cx + sx * math.cos(p), -0.0035, -0.060 + sz * math.sin(p)), (cx + sx * math.cos(q), -0.0035, -0.060 + sz * math.sin(q)),
                    (cx + (sx - 0.005) * math.cos(q), -0.0035, -0.060 + (sz - 0.004) * math.sin(q)), (cx + (sx - 0.005) * math.cos(p), -0.0035, -0.060 + (sz - 0.004) * math.sin(p))][::-1], "BarnPaperOld")
    m.marker("Month", (0, -0.0036, -0.128))
    m.marker("Days", (0, -0.0040, -0.150))
    save(m, "sawmill_shed_calendar")


# ------------------------------------------------------------------------ the workshop
@model
def sawmill_shed_bench():
    m = kit.Model("SawmillShedBench")
    b = m.root
    rng = random.Random(23)
    x0, x1, z0, z1, y = 17.45, 20.15, BACK + 0.13, -21.20, 0.38
    z = z0
    for wide in (0.19, 0.16, 0.215):
        bx(b, (x0 + rng.uniform(0, 0.03), y - 0.055, z), (x1 - rng.uniform(0, 0.04), y, z + wide - 0.004), "BarnBench", 0.005)
        z += wide
    for x in (x0 + 0.16, 18.95, x1 - 0.14):
        bx(b, (x - 0.045, F, z1 - 0.13), (x + 0.045, y - 0.055, z1 - 0.04), "BarnBeam", 0.005)
        bx(b, (x - 0.045, F, z0), (x + 0.045, y - 0.055, z0 + 0.09), "BarnBeam", 0.005)
        bx(b, (x - 0.03, y - 0.135, z0), (x + 0.03, y - 0.055, z1 - 0.04), "BarnBeam", 0.004)
    bx(b, (x0 + 0.05, F + 0.20, z0 + 0.03), (x1 - 0.05, F + 0.225, z1 - 0.12), "BarnPlank", 0.003)
    # The vice, with a file still in its jaws.
    vx, vz = 17.92, -21.24
    bx(b, (vx - 0.075, y, vz - 0.09), (vx + 0.075, y + 0.028, vz + 0.05), "HallGreenDark", 0.006)
    bx(b, (vx - 0.060, y + 0.028, vz - 0.075), (vx + 0.060, y + 0.135, vz - 0.010), "HallGreenDark", 0.010)
    bx(b, (vx - 0.060, y + 0.040, vz + 0.012), (vx + 0.060, y + 0.135, vz + 0.062), "HallGreenDark", 0.010)
    bx(b, (vx - 0.066, y + 0.120, vz - 0.014), (vx + 0.066, y + 0.142, vz - 0.003), "HallRail", 0.001)
    bx(b, (vx - 0.066, y + 0.120, vz + 0.005), (vx + 0.066, y + 0.142, vz + 0.016), "HallRail", 0.001)
    round_(b, (vx, y + 0.075, vz + 0.05), (vx, y + 0.075, vz + 0.150), 0.014, "SawIron", 12)
    round_(b, (vx - 0.095, y + 0.050, vz + 0.138), (vx + 0.070, y + 0.105, vz + 0.138), 0.0065, "HallRail", 8)
    beam(b, (vx - 0.13, y + 0.136, vz + 0.001), (vx + 0.11, y + 0.140, vz + 0.001), 0.006, 0.020, "SawIron")
    round_(b, (vx + 0.11, y + 0.140, vz + 0.001), (vx + 0.215, y + 0.142, vz + 0.001), 0.0125, "SawPineRubbed", 10, 0.004)
    # What lies on it, as it was put down.
    for x, z_, r, h, mat, lid in ((18.46, -21.66, 0.053, 0.115, "SawTinGold", True), (18.60, -21.71, 0.040, 0.075, "SawTinRed", False), (18.545, -21.55, 0.037, 0.092, "BarnZinc", False), (19.86, -21.62, 0.075, 0.170, "BarnFalu", True)):
        turned(b, (x, y, z_), (x, y + 1, z_), [(0, 0), (r, 0), (r, h), (r - 0.003, h), (r - 0.003, 0.006 if not lid else h - 0.006), (0, 0.006 if not lid else h - 0.006)], mat, 24)
    for k in range(9):         # nails, not back in the tin
        x, z_ = 18.68 + rng.uniform(0, 0.16), -21.52 + rng.uniform(0, 0.14)
        a = rng.uniform(0, 6.28)
        round_(b, (x, y + 0.002, z_), (x + 0.045 * math.cos(a), y + 0.002, z_ + 0.045 * math.sin(a)), 0.0016, "SawRust", 5)
    bx(b, (19.10, y, -21.60), (19.34, y + 0.052, -21.53), "SawPineRubbed", 0.008)      # a plane
    beam(b, (19.165, y + 0.05, -21.565), (19.135, y + 0.125, -21.565), 0.040, 0.010, "HallRail")
    round_(b, (19.29, y + 0.05, -21.565), (19.29, y + 0.09, -21.565), 0.013, "SawPineRubbed", 10, 0.005)
    turned(b, (19.52, y, -21.40), (19.52, y + 1, -21.40), [(0, 0), (0.048, 0), (0.046, 0.028), (0.013, 0.082), (0.004, 0.092), (0.0028, 0.175), (0, 0.175)], "SawIron", 20)     # an oil can
    beam(b, (18.92, y + 0.006, -21.33), (19.22, y + 0.006, -21.27), 0.022, 0.010, "SawRust")
    # Beside it the block where wood is split, and a saw on it that weighs eleven kilos.
    hx, hz = 16.86, -21.55
    old = b.xform
    b.xform = Matrix.Translation(at(hx, F, hz)) @ Matrix.Rotation(math.radians(205), 4, "Z")
    tools.block(b)
    b.xform = Matrix.Translation(at(hx - 0.045, F + 0.3745, hz + 0.01)) @ Matrix.Rotation(math.radians(-9), 4, "Z")
    tools.chain_saw(b)
    b.xform = old
    for k in range(46):         # chips from the axe, and what the saw let go of
        a, t = rng.uniform(-2.6, 0.5), 0.23 + abs(rng.gauss(0, 0.13))
        x, z_ = hx + t * math.cos(a), min(hz - t * math.sin(a), hz + 0.42)
        if z_ > BACK + 0.10:
            b.box((rng.uniform(0.018, 0.050), rng.uniform(0.010, 0.022), 0.005), at(x, F + 0.010, z_), ("SawPineRubbed", "BarnPlankPale", "ToolBark")[k % 3], rot=(rng.uniform(-14, 14), rng.uniform(-14, 14), rng.uniform(0, 180)), bevel=0.0)
    bx(b, (19.25, F + 0.225, -21.78), (19.80, F + 0.46, -21.42), "CrateRed", 0.010)
    bx(b, (19.28, F + 0.40, -21.75), (19.77, F + 0.462, -21.45), "BarnDark")
    for k in range(5):
        a = rng.uniform(0, 3.14)
        x, z_ = 19.42 + 0.07 * k, -21.60 + rng.uniform(-0.07, 0.07)
        beam(b, (x - 0.09 * math.cos(a), F + 0.44, z_ - 0.09 * math.sin(a)), (x + 0.12 * math.cos(a), F + 0.49 + 0.02 * (k % 3), z_ + 0.12 * math.sin(a)), 0.022, 0.012, ("SawRust", "SawIron", "HallRail")[k % 3])

    # On the wall: blades that have been filed until there was nothing more to file. Each hangs where there was a nail, not in a row.
    wall, hung = BACK + 0.085, 0
    for x, y_, r, teeth, start in ((18.02, 1.26, 0.310, 42, 0.05), (18.61, 1.09, 0.225, 42, 0.02), (18.93, 1.42, 0.172, 36, 0.09)):
        worn_blade(b, x, y_, wall + 0.02, r, teeth, start)
        hung += 1
        m.marker("Label_Blade_%d" % hung, at(x + 0.02 * r, y_ - 0.52 * r, wall + 0.0232))
        turned(b, (x, y_, wall + 0.0216), (x, y_, wall + 0.03), [(0.017, 0), (0, 0.0)], "BarnDark", 14)
        nail(b, x, y_ + 0.012, wall - 0.01, (0, 1))
    # A bow saw, an axe with a new handle, and two chains: one in a loop, one that only just reached the nail.
    run(b, [(19.30, 1.10, wall), (19.31, 1.32, wall), (19.42, 1.46, wall), (19.78, 1.46, wall), (19.92, 1.32, wall), (19.95, 1.10, wall)], 0.0105, "HallOrange", 0.06, 10)
    beam(b, (19.29, 1.11, wall), (19.96, 1.11, wall), 0.0012, 0.022, "HallRail")
    nail(b, 19.60, 1.445, wall - 0.03, (0, 1))
    old, b.xform = b.xform, Matrix.Translation(at(17.545, 1.630, BACK + 0.070 + 0.021)) @ Matrix.Rotation(math.radians(1.5), 4, "Y")
    tools.axe(b)
    b.xform = old
    for x, y_ in ((17.512, 1.5985), (17.572, 1.5980)):       # its head rests on two nails in the rail
        round_(b, (x, y_, BACK + 0.05), (x, y_ + 0.005, BACK + 0.128), 0.0028, "SawRust", 7)
    # The chains, link by link.
    def chain(points, link, mat):
        path = []
        for (p, q) in zip(points[:-1], points[1:]):
            p, q = Vector(p), Vector(q)
            n = max(1, round((q - p).length / link))
            path += [p.lerp(q, i / n) for i in range(n)]
        path.append(Vector(points[-1]))
        for i, (p, q) in enumerate(zip(path[:-1], path[1:])):
            d = (q - p).normalized()
            side = d.cross(Vector((0, 0, 1)) if i % 2 else d.cross(Vector((0, 0, 1)))).normalized() * link * 0.30
            over = d * link * 0.16
            ring = [p - over + side, q + over + side, q + over * 2.2, q + over - side, p - over - side, p - over * 2.2, p - over + side]
            b.tube([Vector(at(*v)) for v in ring], link * 0.115, mat, segs=5, step=0.5, smooth=False)
    cx = 20.42
    loop = [(cx + 0.11 * math.sin(2 * math.pi * k / 14) * (1.0 if k < 8 else 1.15), 1.38 - 0.34 * (1 - math.cos(2 * math.pi * k / 14)), wall + 0.05 + 0.012 * math.sin(k)) for k in range(15)]
    chain(loop, 0.036, "SawRust")
    chain([(20.66, 1.44, wall + 0.05), (20.665, 1.10, wall + 0.05), (20.65, 0.70, wall + 0.055), (20.68, 0.42, wall + 0.05)], 0.045, "SawIron")
    run(b, [(20.68, 0.42, wall + 0.05), (20.70, 0.36, wall + 0.05), (20.73, 0.36, wall + 0.05), (20.745, 0.41, wall + 0.05)], 0.008, "SawIron", 0.02, 7)
    for x, y_ in ((cx, 1.385), (20.66, 1.45)):
        round_(b, (x, y_, wall - 0.04), (x, y_ + 0.018, wall + 0.085), 0.006, "SawRust", 8)
    # Shavings that were never swept out from under it.
    for px, qx, w, h, seed in ((17.6, 19.0, 0.16, 0.045, 3), (18.9, 20.2, 0.11, 0.030, 6)):
        inside.bed(b, (px, z0 + 0.05), (qx, z0 + 0.10), F, w, h, seed)
    save(m, "sawmill_shed_bench")


# ------------------------------------------------------------------------ the moped
@model
def sawmill_shed_moped():
    """It ran until 1984. It stands along the front wall with its light toward the stall."""
    m = kit.Model("SawmillShedMoped")
    b = m.root
    z, back, front, y = -14.86, 20.92, 22.02, F + 0.275
    lean = lambda up: z - 0.10 * up  # noqa: E731    it leans on its stand, away from the wall

    def p(x, up, side=0.0):
        return (x, F + up, lean(up) + side)
    for x, flat in ((back, 0.02), (front, 0.028)):
        old, b.xform = b.xform, Matrix.Translation(at(*p(x, 0.275 - flat * 0.4))) @ Matrix.Rotation(math.radians(90 - 5.7), 4, "X")
        b.lathe([(0.225, -0.018), (0.245, -0.028), (0.268, -0.022), (0.277, 0.0), (0.268, 0.022), (0.245, 0.028), (0.225, 0.018)], "BarnTyre", segs=36)
        b.lathe([(0.226, -0.017), (0.212, -0.012), (0.212, 0.012), (0.226, 0.017)], "BarnChrome", segs=36, side="in")
        b.lathe([(0, -0.045), (0.032, -0.045), (0.032, 0.045), (0, 0.045)], "BarnChrome", segs=16)
        for k in range(18):
            a, s = 2 * math.pi * k / 18, (-1 if k % 2 else 1)
            e = a + 0.45 * (1 if k % 4 < 2 else -1)
            b.tube([(0.03 * math.cos(a), 0.03 * math.sin(a), s * 0.030), (0.214 * math.cos(e), 0.214 * math.sin(e), 0)], 0.0011, "BarnChrome", segs=4, step=1)
        b.xform = old
        # The mudguard: a band round the upper half.
        rows = []
        for t in range(13):
            a = math.radians((20 if x == back else 35) + (150 if x == back else 130) * t / 12)
            rows.append([at(*p(x + 0.302 * math.cos(a) * r, 0.275 + 0.302 * math.sin(a) * r, s)) for s, r in ((-0.045, 0.93), (-0.034, 1.0), (0.034, 1.0), (0.045, 0.93))])
        grid(b, rows, "BarnMopedCream", both=True)
    red = "BarnMoped"
    # A frame of pressed tin: thick over the engine, with a tank in it, and up to the neck.
    beam(b, p(21.09, 0.47), p(21.40, 0.40), 0.052, 0.11, red, 0.014)
    beam(b, p(21.36, 0.42), p(21.78, 0.63), 0.058, 0.12, red, 0.016)
    beam(b, p(21.06, 0.45), p(back, 0.275), 0.055, 0.050, red, 0.008)
    beam(b, p(21.36, 0.36), p(back, 0.275), 0.075, 0.026, red, 0.006)
    round_(b, p(21.775, 0.56), p(21.735, 0.84), 0.021, red, 14, 0.003)
    for s in (-0.048, 0.048):
        beam(b, p(21.765, 0.60, s), p(front, 0.275, s), 0.020, 0.034, red, 0.006)
    bx(b, (21.72, F + 0.585, lean(0.6) - 0.055), (21.80, F + 0.615, lean(0.6) + 0.055), red, 0.005)
    # The engine, the pipe it has leaked from, and a pedal.
    bx(b, (21.28, F + 0.225, lean(0.3) - 0.075), (21.50, F + 0.355, lean(0.3) + 0.070), "SawIron", 0.022)
    for k in range(5):
        bx(b, (21.475 + 0.020 * k, F + 0.245, lean(0.3) - 0.048), (21.486 + 0.020 * k, F + 0.350, lean(0.3) + 0.048), "BarnZinc", 0.003)
    run(b, [p(21.50, 0.24, -0.02), p(21.52, 0.15, -0.05), p(21.40, 0.12, -0.08), p(20.86, 0.165, -0.10), p(20.66, 0.18, -0.10)], 0.017, "BarnChrome", 0.06, 10)
    round_(b, p(21.36, 0.235, -0.10), p(21.36, 0.235, 0.10), 0.010, "BarnChrome", 8)
    for s, k in ((-1, -1), (1, 1)):
        beam(b, p(21.36, 0.235, s * 0.10), p(21.36 + k * 0.13, 0.235 + k * 0.04, s * 0.105), 0.010, 0.018, "BarnChrome")
        bx(b, (21.36 + k * 0.13 - 0.045, F + 0.235 + k * 0.04 - 0.012, lean(0.25) + s * 0.150 - 0.04), (21.36 + k * 0.13 + 0.045, F + 0.235 + k * 0.04 + 0.012, lean(0.25) + s * 0.150 + 0.04), "BarnTyre", 0.004)
    # The stand and the rack.
    for s in (-0.09, 0.09):
        beam(b, p(21.24, 0.24, s * 0.5), p(21.20, 0.0, s), 0.016, 0.016, "SawIron")
    for s in (-0.055, 0.0, 0.055):
        round_(b, p(20.66, 0.635, s), p(21.02, 0.625, s), 0.006, "BarnChrome", 7)
    for x in (20.70, 20.97):
        round_(b, p(x, 0.630, -0.062), p(x, 0.630, 0.062), 0.006, "BarnChrome", 7)
    for s in (-0.050, 0.050):
        round_(b, p(20.72, 0.630, s), p(back - 0.01, 0.30, s), 0.006, "BarnChrome", 7)
    # The saddle for one and a half, split along a seam. The cat has worn it smooth and left hair on it.
    old, b.xform = b.xform, Matrix.Translation(at(*p(21.20, 0.665))) @ Matrix.Rotation(math.radians(5.7), 4, "X")
    from make_clinic import rounded
    rounded(b, (0.50, 0.235, 0.085), (0, 0, 0), "BarnSaddle", r=0.034, sag=0.016)
    b.box((0.46, 0.200, 0.020), (0, 0, -0.050), "SawIron", bevel=0.004)
    b.xform = old
    round_(b, p(21.12, 0.50), p(21.12, 0.63), 0.014, "BarnChrome", 10)
    # Handlebars and the lamp, for the shape of the cloth over them.
    run(b, [p(21.62, 0.955, -0.27), p(21.70, 0.955, -0.16), p(21.735, 0.90, -0.04), p(21.735, 0.90, 0.04), p(21.70, 0.955, 0.16), p(21.62, 0.955, 0.27)], 0.011, "BarnChrome", 0.05, 8)
    for s in (-1, 1):
        round_(b, p(21.64, 0.955, s * 0.235), p(21.56, 0.953, s * 0.335), 0.016, "BarnTyre", 10, 0.004)
    # The tarpaulin: over the bars and the front wheel, and pushed back from the saddle by somebody who weighs four kilos.
    rng = random.Random(6)
    ridge = [(21.50, 0.780), (21.56, 0.890), (21.66, 0.968), (21.78, 0.925), (21.95, 0.800), (22.12, 0.640), (22.28, 0.480), (22.38, 0.300)]
    half = [0.13, 0.25, 0.345, 0.30, 0.17, 0.13, 0.12, 0.12]
    foot = [0.52, 0.34, 0.20, 0.13, 0.05, 0.03, 0.02, 0.02]
    rows = []
    for i, (x, up) in enumerate(ridge):
        row = []
        for j, t in enumerate((-1.0, -0.80, -0.56, -0.34, -0.12, 0.12, 0.34, 0.56, 0.80, 1.0)):
            s = 1 if t > 0 else -1
            u = abs(t)
            fold = (0.030 if (i + j) % 2 else -0.022) * min(1.0, max(0.0, (u - 0.3) * 2.2))
            if u < 0.40:
                side, high = half[i] * u / 0.40, up - 0.035 * (u / 0.40) ** 2
            else:
                k = (u - 0.40) / 0.60
                side, high = half[i] + 0.05 * k + fold, (up - 0.035) * (1 - k) + foot[i] * k
            row.append(at(x + 0.02 * math.sin(3 * j + i) * u - (0.05 * u if i == 0 else 0.0), F + high, lean(high) + s * side))
        rows.append(row)
    grid(b, rows, "BarnTarp", both=True)
    # Its loose end lies in rolls behind the saddle's front, and a cord with a loop hangs from an eye.
    for k, (x, up, r) in enumerate(((21.49, 0.745, 0.026), (21.455, 0.722, 0.021))):
        run(b, [p(x + 0.03, up - 0.20, -0.17), p(x + 0.01, up - 0.03, -0.11), p(x, up + 0.01 * k, 0.0), p(x + 0.015, up - 0.04, 0.12), p(x + 0.04, up - 0.24, 0.18)], r, "BarnTarp", 0.05, 7)
    run(b, [p(22.05, 0.10, -0.17), p(22.06, 0.03, -0.20), p(22.14, 0.012, -0.26), p(22.05, 0.012, -0.33), p(21.96, 0.012, -0.27)], 0.004, "BarnSack", 0.04, 6)
    del rng, y
    save(m, "sawmill_shed_moped")


# ------------------------------------------------------------------------ the horse
@model
def sawmill_shed_horse():
    m = kit.Model("SawmillShedHorse")
    b = m.root
    rng = random.Random(37)
    x0, z1 = 23.35, -19.28
    # The stall: a side of thick planks, gnawed along the top where the head has been.
    for x in (x0, 24.72):
        bx(b, (x - 0.075, F - 0.03, z1 - 0.075), (x + 0.075, 1.28 if x < 24 else 1.05, z1 + 0.075), "BarnBeam", 0.016)
    for k, (lo, hi) in enumerate(((F + 0.12, F + 0.36), (F + 0.39, F + 0.66), (F + 0.69, F + 0.95), (F + 0.98, F + 1.21))):
        bx(b, (x0 + 0.02, lo, z1 - 0.030), (24.72, hi, z1 + 0.030), ("BarnPlank", "BarnPlankWorn", "BarnPlank", "BarnPlankWorn")[k], 0.012)
        bx(b, (x0 - 0.030, lo, BACK + 0.12), (x0 + 0.030, hi - (0.02 if k == 3 else 0), z1 - 0.07), ("BarnPlankWorn", "BarnPlank", "BarnPlankWorn", "BarnPlank")[k], 0.012)
    for z in (-20.70, -20.55, -20.43, -20.28, -20.20):        # bites
        round_(b, (x0 - 0.05, F + 1.215, z), (x0 + 0.05, F + 1.205, z), rng.uniform(0.022, 0.040), "BarnPlankPale", 9)
    # The manger, with a bar worn thin by a rope.
    my = 0.22
    bx(b, (25.36, my, BACK + 0.12), (25.40, my + 0.34, -20.10), "BarnPlankWorn", 0.008)
    bx(b, (25.36, my, BACK + 0.12), (E, my + 0.035, -20.10), "BarnPlank", 0.004)
    bx(b, (25.36, my, -20.14), (E, my + 0.34, -20.10), "BarnPlank", 0.006)
    bx(b, (25.60, F, -20.22), (25.70, my, -20.12), "BarnBeam", 0.005)
    heap_of_hay(b, 25.68, -21.05, my + 0.10, 0.30, 0.86, 0.27, 12, (25.41, E - 0.01, BACK + 0.08, -20.15), 1.6, (25.355, -21.6, -20.4, 0.5))
    heap_of_hay(b, 24.42, -21.24, F, 0.86, 0.66, 0.44, 15, (x0 + 0.04, 25.92, BACK + 0.02, z1 - 0.04), 1.5)
    # Her name, painted on a board by somebody who had seen how it is done on boats, and nailed flat on the top plank.
    name_y, face = F + 1.095, z1 + 0.030  # the middle of that plank, and the side of it that is seen
    b.box((0.46, 0.020, 0.115), at(24.03, name_y, face + 0.010), "BarnPlankPale", rot=(0, -1.5, 0), bevel=0.004)
    m.marker("Label_Horse", at(24.03, name_y, face + 0.0215), rot=(0, -1.5, 0))
    for dx in (-0.205, 0.205):
        round_(b, (24.03 + dx, name_y, face + 0.018), (24.03 + dx, name_y, face + 0.024), 0.005, "SawRust", 8)
    # The collar on the post, and the reins that were hung up on the day she was led out.
    cx, cy, cz = x0 - 0.13, 0.93, z1 + 0.02
    round_(b, (x0 - 0.04, cy + 0.30, cz), (x0 - 0.24, cy + 0.33, cz), 0.014, "BarnBeam", 8)
    ring = []
    for k in range(25):
        a = 2 * math.pi * k / 24
        ring.append(at(cx - 0.02 + 0.018 * math.cos(2 * a), cy + 0.285 * math.cos(a) - 0.02, cz + 0.185 * math.sin(a) * (1.0 - 0.20 * math.cos(a))))
    b.tube(ring, 0.046, "BarnLeather", segs=9, step=0.05)
    for s in (-1, 1):       # two curved pieces of wood outside it, with rings
        run(b, [(cx - 0.055, cy - 0.27, cz + s * 0.07), (cx - 0.065, cy - 0.10, cz + s * 0.215), (cx - 0.065, cy + 0.12, cz + s * 0.200), (cx - 0.055, cy + 0.335, cz + s * 0.045)], 0.018, "BarnPlankWorn", 0.12, 8)
        turned(b, (cx - 0.095, cy - 0.02, cz + s * 0.215), (cx - 0.105, cy - 0.02, cz + s * 0.215), [(0.026, 0.0), (0.026, 0.007), (0.018, 0.007), (0.018, 0.0), (0.026, 0.0)], "SawBrass", 18)
    for k in range(4):
        dz = 0.10 + 0.03 * k
        run(b, [(x0 - 0.08, 1.02 - 0.01 * k, z1 - 0.13 - dz), (x0 - 0.10, 0.62 - 0.05 * k, z1 - 0.16 - dz * 1.2), (x0 - 0.095, 0.30 - 0.06 * k, z1 - 0.22 - dz), (x0 - 0.10, 0.62 - 0.05 * k, z1 - 0.30 - dz), (x0 - 0.075, 1.00, z1 - 0.32 - dz)], 0.0055, "BarnLeather", 0.14, 6)
    round_(b, (x0 - 0.02, 1.03, z1 - 0.33), (x0 - 0.15, 1.06, z1 - 0.33), 0.012, "SawRust", 8)
    # A fork, leaning with its points in the wood.
    beam(b, (22.98, F, -21.30), (23.24, 1.14, -21.62), 0.030, 0.030, "BarnPlankWorn", 0.010)
    for s in (-0.07, 0.0, 0.07):
        run(b, [(23.24, 1.14, -21.62), (23.255 + 0.02 * abs(s) * 10, 1.22, -21.63 + s), (23.33, 1.50, -21.69 + s)], 0.0050, "SawIron", 0.05, 6)
    save(m, "sawmill_shed_horse")


# ------------------------------------------------------------------------ and the rest
@model
def sawmill_shed_things():
    m = kit.Model("SawmillShedThings")
    b = m.root
    rng = random.Random(53)
    # A grindstone in a frame, worn oval, over a trough with rust in it.
    gx, gz = 24.15, -15.05
    for s in (-1, 1):
        beam(b, (gx - 0.40, 0.12, gz + s * 0.13), (gx + 0.40, 0.10, gz + s * 0.13), 0.060, 0.080, "BarnBeam", 0.008)
        for dx in (-0.34, 0.33):
            beam(b, (gx + dx, 0.09, gz + s * 0.13), (gx + dx * 1.22, F, gz + s * 0.21), 0.055, 0.060, "BarnBeam", 0.006)
    old, b.xform = b.xform, Matrix.Translation(at(gx, 0.175, gz)) @ Matrix.Rotation(math.radians(90), 4, "X")
    b.lathe([(0, -0.040), (0.26, -0.040), (0.272, -0.030), (0.268, 0.004), (0.274, 0.032), (0.262, 0.040), (0, 0.040)], "BarnSandstone", segs=30, scale=(1.0, 0.955, 1.0))
    b.xform = old
    round_(b, (gx, 0.175, gz - 0.27), (gx, 0.175, gz + 0.20), 0.013, "SawRust", 10)
    beam(b, (gx, 0.175, gz - 0.255), (gx + 0.13, 0.055, gz - 0.255), 0.014, 0.030, "SawRust")
    round_(b, (gx + 0.13, 0.055, gz - 0.26), (gx + 0.13, 0.055, gz - 0.37), 0.015, "BarnPlankWorn", 10, 0.004)
    for lo, hi in (((gx - 0.25, -0.17, gz - 0.09), (gx + 0.25, -0.15, gz + 0.09)), ((gx - 0.25, -0.17, gz - 0.09), (gx + 0.25, -0.02, gz - 0.07)), ((gx - 0.25, -0.17, gz + 0.07), (gx + 0.25, -0.02, gz + 0.09)), ((gx - 0.27, -0.17, gz - 0.09), (gx - 0.25, -0.02, gz + 0.09)), ((gx + 0.25, -0.17, gz - 0.09), (gx + 0.27, -0.02, gz + 0.09))):
        bx(b, lo, hi, "BarnPlank", 0.002)
    # Windows from the house across the road, stacked against the gable. The panes are whole in two of them.
    for k, (z, h, w) in enumerate(((-17.35, 1.22, 0.86), (-17.30, 1.22, 0.86), (-17.46, 0.98, 0.72))):
        foot, head = 25.52 - 0.075 * k, 25.86 - 0.075 * k
        a, c = Vector((foot, F, z)), Vector((head, F + h * 0.965, z + 0.02 * k))
        side = Vector((0, 0, w / 2))
        for q in (-1, 1):
            beam(b, tuple(a + side * q), tuple(c + side * q), 0.045, 0.036, "BarnMopedCream", 0.003)
        for t in (0.02, 0.36, 0.68, 0.985):
            mid = a.lerp(c, t)
            beam(b, tuple(mid - side), tuple(mid + side), 0.030, 0.045 if t in (0.02, 0.985) else 0.022, "BarnMopedCream", 0.002)
        if k != 1:
            pane = m.part("BarnGlass%d" % k, weighted=False)
            pane.poly([at(*(a.lerp(c, 0.36 if k == 2 else 0.03) - side * 0.95)), at(*(a.lerp(c, 0.36 if k == 2 else 0.03) + side * 0.95)), at(*(a.lerp(c, 0.98) + side * 0.95)), at(*(a.lerp(c, 0.98) - side * 0.95))][::-1], "BarnGlass")
    # A kick sled, for the milk and the post, hung up by its seat.
    sx, sz = E - 0.12, -15.30
    for s in (-0.19, 0.19):
        run(b, [(sx, -0.40, sz + s), (sx, 0.30, sz + s), (sx, 1.42, sz + s), (sx - 0.05, 1.60, sz + s), (sx - 0.17, 1.66, sz + s)], 0.0085, "SawRust", 0.12, 7)
        beam(b, (sx, 0.10, sz + s), (sx - 0.52, 0.02, sz + s), 0.024, 0.024, "BarnPlankWorn", 0.004)
        beam(b, (sx, 0.72, sz + s), (sx - 0.30, 0.66, sz + s), 0.024, 0.022, "BarnPlankWorn", 0.004)
        beam(b, (sx - 0.29, 0.66, sz + s), (sx - 0.27, 0.05, sz + s), 0.022, 0.022, "BarnPlankWorn", 0.004)
    round_(b, (sx - 0.52, 0.02, sz - 0.27), (sx - 0.52, 0.02, sz + 0.27), 0.014, "BarnPlankWorn", 10, 0.003)
    for k in range(5):
        bx(b, (sx - 0.30 + 0.010 * (k % 2), 0.13 + 0.115 * k, sz - 0.20), (sx - 0.275 + 0.010 * (k % 2), 0.20 + 0.115 * k, sz + 0.20), "BarnFalu" if k != 3 else "BarnPlankPale", 0.004)
    # Red paint: two tins, one with a stick grown fast in it, and a board it has been tried on.
    for x, z, r, h, lean in ((21.02, -21.55, 0.140, 0.30, 0), (21.38, -21.66, 0.095, 0.20, 0)):
        turned(b, (x, F, z), (x, F + 1, z), [(0, 0), (r, 0), (r, h * 0.48), (r + 0.004, h * 0.5), (r, h * 0.52), (r, h), (r - 0.004, h), (r - 0.004, h - 0.05), (0, h - 0.05)], "BarnZinc", 30)
        for k in range(5):
            a = rng.uniform(-0.6, 2.4)
            d = h * rng.uniform(0.18, 0.62)
            q = [(x + (r + 0.0055) * math.cos(a + t), z + (r + 0.0055) * math.sin(a + t)) for t in (-0.07, 0.07)]
            b.poly([at(q[0][0], F + h, q[0][1]), at(q[1][0], F + h, q[1][1]), at((q[0][0] + q[1][0]) / 2, F + h - d, (q[0][1] + q[1][1]) / 2)][::-1], "BarnFalu")
        turned(b, (x, F + h - 0.049, z), (x, F + h, z), [(r - 0.005, 0), (0, 0)], "BarnFalu", 24, "up")
    beam(b, (21.00, F + 0.16, -21.52), (21.12, F + 0.62, -21.67), 0.030, 0.012, "BarnPlankPale")
    beam(b, (21.62, F, -21.52), (21.70, 1.05, -21.86), 0.020, 0.150, "BarnPlankPale", 0.002, roll=math.radians(90))
    # A sack of shavings that has settled into a bed, in the sun from between the boards.
    sack_x, sack_z = 20.55, -17.98
    rows, segs = [], 18
    lumps = [1.0 + 0.05 * math.sin(2.1 * j + 0.6) + 0.045 * math.sin(3.7 * j) for j in range(segs)]
    for r, h in ((0.90, 0.0), (1.02, 0.035), (1.04, 0.080), (0.97, 0.125), (0.82, 0.155), (0.60, 0.145), (0.34, 0.118), (0.0, 0.112)):
        rows.append([at(sack_x + 0.44 * r * lumps[j % segs] * math.cos(2 * math.pi * (j % segs) / segs), F + h * (1.0 + 0.10 * math.sin(4 * (j % segs) + 9 * h)), sack_z + 0.30 * r * lumps[(j + 4) % segs] * math.sin(2 * math.pi * (j % segs) / segs)) for j in range(segs + 1)])
    grid(b, rows[::-1], "BarnSack")
    for k in range(4):         # its mouth, tied with twine
        a = 0.35 * k - 0.5
        b.poly([at(sack_x + 0.42, F + 0.075, sack_z + 0.02 * a), at(sack_x + 0.60, F + 0.05 + 0.025 * (k % 2), sack_z + 0.13 * a), at(sack_x + 0.59, F + 0.02, sack_z + 0.13 * (a + 0.35)), at(sack_x + 0.42, F + 0.05, sack_z + 0.05 * (a + 0.35))], "BarnSackDark")
        b.poly([at(sack_x + 0.42, F + 0.05, sack_z + 0.05 * (a + 0.35)), at(sack_x + 0.59, F + 0.02, sack_z + 0.13 * (a + 0.35)), at(sack_x + 0.60, F + 0.05 + 0.025 * (k % 2), sack_z + 0.13 * a), at(sack_x + 0.42, F + 0.075, sack_z + 0.02 * a)], "BarnSackDark")
    # Snow sticks in the corner, and a shovel that is waiting for them.
    for k, (x, z, long, r, tx, tz) in enumerate(((14.262, -21.660, 1.86, 0.0150, 14.158, -21.845), (14.330, -21.640, 1.71, 0.0135, 14.215, -21.850), (14.240, -21.590, 1.94, 0.0160, 14.150, -21.750),
                                                 (14.392, -21.668, 1.64, 0.0140, 14.272, -21.852), (14.318, -21.560, 1.55, 0.0135, 14.186, -21.790))):
        way = Vector((tx - x, 1.16, tz - z)).normalized() * long
        tools.stick(b, at(x, F + 0.002, z), at(x + way.x, F + way.y, z + way.z), r, 11 + k, k in (1, 3))
    # It leans on the rail, and both corners of the blade are on the floor, the way it was put away in April.
    lean = 11.0
    old, b.xform = b.xform, Matrix.Identity(4)
    turn = Matrix.Rotation(math.radians(6.0), 4, "Z") @ Matrix.Rotation(math.radians(-lean), 4, "X")
    probe = kit.Model("Probe").root
    low = min((turn @ p).z for p in tools.shovel(probe))
    up = F + 0.0015 - low
    s = (0.62 - up) / math.cos(math.radians(lean))
    back = turn @ Vector((0, 0, s))
    b.xform = Matrix.Translation((14.93 - back.x, -(BACK + 0.070 + 0.0175) - back.y, up)) @ turn
    tools.shovel(b)
    b.xform = old
    save(m, "sawmill_shed_things")


@model
def sawmill_shed_leaf_in():
    """What is seen of the door from inside: the backs of the boards, a brace shaped as a Z, and light round it."""
    m = kit.Model("SawmillShedLeafIn")
    b = m.root
    wide, foot, top = shed.LEAF
    high, rng, x = top - foot, random.Random(29), 0.0
    while x < wide - 0.02:
        w = min(rng.uniform(0.165, 0.205), wide - x)
        b.box((high - 0.03, 0.020, w - 0.004), at(x + w / 2, high / 2 + 0.012, 0.012), rng.choice(WOODS), rot=(0, 90, 0), bevel=0.0)
        x += w
    for y in (0.34, high - 0.36):
        bx(b, (0.05, y - 0.07, -0.030), (wide - 0.06, y + 0.07, 0.002), "BarnBeam", 0.005)
    beam(b, (0.16, 0.44, -0.014), (wide - 0.18, high - 0.46, -0.014), 0.030, 0.12, "BarnBeam", 0.004)
    run(b, [(0.19, 1.05, 0.0), (0.19, 1.06, -0.075), (0.19, 1.24, -0.080), (0.19, 1.25, 0.0)], 0.010, "SawRust", 0.02, 8)
    save(m, "sawmill_shed_leaf_in")


@model
def sawmill_shed_lamp():
    m = kit.Model("SawmillShedLamp")
    b = m.root
    b.lathe([(0.020, 0.105), (0.034, 0.088), (0.040, 0.060), (0.095, 0.032), (0.158, -0.020), (0.163, -0.024)], "BarnShade", segs=32)
    b.lathe([(0.161, -0.0235), (0.155, -0.018), (0.092, 0.029), (0.036, 0.055), (0, 0.058)], "BarnShadeIn", segs=32, side="in")
    b.cyl(0.0155, 0.05, (0, 0, 0.020), "BarnBakelite", segs=16)
    b.cyl(0.018, 0.045, (0, 0, 0.098), "BarnBakelite", segs=16, bevel=0.004)
    g = m.part("BulbGlow", weighted=False)
    g.lathe([(0, -0.034), (0.013, -0.031), (0.024, -0.020), (0.0285, -0.004), (0.024, 0.012), (0.014, 0.026)], "BarnBulbGlow", segs=20)
    m.marker("Lead_Top", (0, 0, 0.1420))     # where the lead goes into the cap: just under its top
    save(m, "sawmill_shed_lamp")


@model
def sawmill_shed_bowl():
    """An enamel bowl with a chipped edge that somebody has painted a name on. Origin on the floor under it. A little dry food is left."""
    m = kit.Model("SawmillShedBowl")
    b = m.root
    # Wider below than above, so that nobody can tip it. The side leans in, and is read from above.
    b.lathe([(0, 0.001), (0.094, 0.001), (0.097, 0.004), (0.0795, 0.050), (0.0770, 0.0535)], "BarnEnamel", segs=40)
    b.lathe([(0.0770, 0.0535), (0.0735, 0.0520), (0.066, 0.018), (0.052, 0.010), (0, 0.009)], "BarnEnamel", segs=40, side="in")
    b.lathe([(0.0802, 0.0490), (0.0793, 0.0530), (0.0765, 0.0548), (0.0738, 0.0530)], "BarnEnamelBlue", segs=40)
    rng = random.Random(3)
    for k in range(17):
        a, r = rng.uniform(1.2, 4.4), 0.012 + 0.036 * math.sqrt(rng.random())
        b.box((0.0095, 0.0075, 0.005), (r * math.cos(a), r * math.sin(a), 0.0125 + 0.004 * (k % 3 == 0)), "SawLeather", rot=(rng.uniform(-30, 30), 0, rng.uniform(0, 180)), bevel=0.0012)
    b.box((0.010, 0.0012, 0.006), (0.0560, -0.0690, 0.040), "BarnDark", rot=(-21, 0, 39), bevel=0.0004)
    save(m, "sawmill_shed_bowl")


@model
def sawmill_shed_wet():
    """The roof lets it in over the sack, so nobody lies there tonight."""
    m = kit.Model("SawmillShedWet")
    b = m.root
    cx, cz, segs = 20.47, -18.03, 14
    lumps = [1.0 + 0.16 * math.sin(2.3 * j + 1.0) for j in range(segs)]
    rows = [[at(cx + 0.20 * r * lumps[j % segs] * math.cos(2 * math.pi * (j % segs) / segs), F + h, cz + 0.155 * r * lumps[(j + 3) % segs] * math.sin(2 * math.pi * (j % segs) / segs)) for j in range(segs + 1)] for r, h in ((1.0, 0.132), (0.62, 0.142), (0.0, 0.1235))]
    grid(b, rows[::-1], "BarnSackWet")
    for x, z, rx, rz in ((20.13, -17.59, 0.24, 0.13), (19.85, -17.46, 0.11, 0.07)):
        b.poly([at(x + rx * lumps[j] * math.cos(-2 * math.pi * j / segs), F + 0.0105, z + rz * lumps[(j + 5) % segs] * math.sin(-2 * math.pi * j / segs)) for j in range(segs)], "BarnWater")
    save(m, "sawmill_shed_wet")


if __name__ == "__main__":
    write_materials()
    for made, function in MAKERS.items():
        if not ONLY or made in ONLY:
            print("MAKING", made, flush=True)
            function()
    print("SAWMILL_SHED_OK")
