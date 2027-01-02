"""What we have with us to Sippbacken on the twenty-eighth: the cable, the ladder, the drill, and the sockets the new cables end in.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_home_day_things.py

home_reel.glb          A hundred metres of grey network cable on a reel of chipboard. It stands on its rims, its axle along X.
                       Markers: Loose (where the cable leaves it, +Z the way it goes), Label (what somebody wrote on the side).
home_cables.glb        What there is when nobody measured: four short cables, each in its own ring, with a strip of hook tape round it.
home_ladder.glb        Three treads of aluminium and a rail to hold on to, open. One stands on the side toward -Y. Markers: Foot, Top.
home_ladder_shut.glb   The same one folded, as it is carried and as it leans against the wall.
home_drill.glb         The firm's hammer drill, with paint on it from somebody's house. The bit points toward -Y. Marker: Grip, Tip.
home_end.glb           A socket on a wall, one of those the new cables end in. Port_01, Label (a strip for the pen).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

OUT = kit.out_dir(sys.argv)
kit.MATERIALS.update({
    "ReelBoard": ("#9A7A50", 0.0, 0.9, 0.0, 1.0),
    "ReelEdge": ("#7C6040", 0.0, 0.95, 0.0, 1.0),
    "ReelCable": ("#9DA2A4", 0.0, 0.55, 0.0, 1.0),
    "ReelCableDark": ("#7F8587", 0.0, 0.6, 0.0, 1.0),
    "ReelPaper": ("#D9D3C0", 0.0, 0.9, 0.0, 1.0),
    "ShortYellow": ("#C9A227", 0.0, 0.5, 0.0, 1.0),
    "ShortBlue": ("#2F5D9A", 0.0, 0.5, 0.0, 1.0),
    "HookTape": ("#26282A", 0.0, 0.95, 0.0, 1.0),
    "LadderAlu": ("#A6ABAC", 0.85, 0.38, 0.0, 1.0),
    "LadderWorn": ("#83898A", 0.8, 0.5, 0.0, 1.0),
    "LadderFoot": ("#1E1F20", 0.0, 0.8, 0.0, 1.0),
    "LadderTape": ("#B5482C", 0.0, 0.7, 0.0, 1.0),
    "DrillBlue": ("#3F6B5C", 0.0, 0.5, 0.0, 1.0),
    "DrillBlack": ("#202223", 0.0, 0.7, 0.0, 1.0),
    "DrillSteel": ("#8D9192", 0.9, 0.32, 0.0, 1.0),
    "DrillPaint": ("#D8D3C4", 0.0, 0.8, 0.0, 1.0),
    "EndIvory": ("#D6D2C4", 0.0, 0.42, 0.0, 1.0),
})


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def ring(b, radius, wire, at, turns, mat, seed, flat=0.0):
    """A cable in a ring, as a hand has wound it: no turn is quite like the last."""
    rng = random.Random(seed)
    points = []
    for i in range(turns * 14 + 1):
        a = 2 * math.pi * i / 14
        r = radius * (1.0 + rng.uniform(-0.035, 0.035))
        points.append((at[0] + r * math.cos(a), at[1] + r * (1.0 - flat) * math.sin(a), at[2] + wire + (i // 14) * wire * 1.5 + rng.uniform(0, wire * 0.8)))
    b.tube(points, wire, mat, segs=6, step=0.02)


def reel():
    m = kit.Model("HomeReel")
    b = m.root
    rim, hub, wide = 0.150, 0.055, 0.170
    turn = (0, 90, 0)
    for side in (-1, 1):
        x = side * wide / 2 - (0.009 if side > 0 else 0.0)
        b.cyl(rim, 0.009, (x, 0, rim), "ReelBoard", rot=turn, segs=30, bevel=0.0015)
        b.cyl(0.021, 0.0125, (x - 0.0018, 0, rim), "ReelEdge", rot=turn, segs=14)
        for k in range(3):      # the nails that hold it together
            a = 2 * math.pi * (k + 0.2) / 3
            b.cyl(0.0035, 0.0112, (x - 0.0011, 0.080 * math.cos(a), rim + 0.080 * math.sin(a)), "DrillSteel", rot=turn, segs=8)
    # What is wound on it is full of small hills: rows that were not laid side by side.
    rng = random.Random(28)
    rows = 13
    for i in range(rows):
        x = -wide / 2 + 0.014 + (wide - 0.034) * (i + 0.5) / rows
        r = 0.112 + rng.uniform(-0.004, 0.006)
        b.cyl(r, (wide - 0.034) / rows * 1.02, (x - (wide - 0.034) / rows / 2, 0, rim), "ReelCable" if i % 3 else "ReelCableDark", rot=turn, segs=26, bevel=0.0026)
    b.cyl(hub, wide - 0.012, (-wide / 2 + 0.003, 0, rim), "ReelBoard", rot=turn, segs=16)
    out = [(0.024, -0.060, rim + 0.098), (0.022, -0.112, rim + 0.040), (0.018, -0.128, rim - 0.030), (0.010, -0.136, rim - 0.090), (-0.004, -0.160, 0.012), (-0.030, -0.205, 0.004), (-0.072, -0.226, 0.004)]
    b.tube(out, 0.0029, "ReelCable", segs=8, step=0.012)
    b.box((0.0008, 0.110, 0.062), (wide / 2 + 0.0004, 0.004, rim + 0.076), "ReelPaper", rot=(4, 0, 0), bevel=0.0)
    m.marker("Label", (wide / 2 + 0.0012, 0.004, rim + 0.076), rot=(4, 0, 90))
    m.marker("Loose", (0.024, -0.112, rim), rot=(90, 0, 0))
    save(m, "home_reel")


def cables():
    m = kit.Model("HomeCables")
    b = m.root
    for at, size, mat, seed, turns in (((0.0, 0.0, 0.0), 0.075, "ReelCable", 3, 4), ((0.118, 0.050, 0.0), 0.062, "ShortYellow", 5, 3), ((0.052, -0.030, 0.026), 0.070, "ShortBlue", 8, 3), ((-0.060, 0.088, 0.0), 0.055, "ReelCableDark", 12, 2)):
        ring(b, size, 0.0028, at, turns, mat, seed, 0.12)
        b.box((0.020, 0.022, 0.026), (at[0] + size * 0.97, at[1], at[2] + 0.012), "HookTape", rot=(0, 4, seed * 7), bevel=0.002)
        for k in (0, 1):        # the two plugs of it
            b.box((0.0115, 0.022, 0.0085), (at[0] - size * 0.5 + 0.030 * k, at[1] - size * 0.80, at[2] + 0.016 + 0.004 * k), "StickerWhite", rot=(6, 0, 20 + 50 * k), bevel=0.001)
    save(m, "home_cables")


STEPS = 3
RISE = 0.235


def ladder(name, spread, back):
    """spread: how far out the feet are at the front and back, in metres."""
    m = kit.Model(name)
    b = m.root
    high = RISE * STEPS
    top = 1.180

    def front(z):
        return -spread * (1.0 - z / top)

    for side in (-1, 1):
        x0, x1 = side * 0.215, side * 0.175
        lean = math.degrees(math.atan2(spread, top))
        tilt = math.degrees(math.atan2(0.040, top)) * side
        long = math.hypot(top, spread)
        b.box((0.024, 0.056, long), ((x0 + x1) / 2, front(top / 2), top / 2 + 0.010), "LadderAlu", rot=(-lean, -tilt, 0), bevel=0.003)
        b.box((0.034, 0.066, 0.050), (x0, front(0.0), 0.026), "LadderFoot", bevel=0.005)
        # The back frame is thinner, and is only leaned on.
        blong = math.hypot(high, back)
        b.box((0.018, 0.030, blong), (side * 0.198, back * 0.5 + 0.028, high / 2), "LadderWorn", rot=(math.degrees(math.atan2(back, high)), 0, 0), bevel=0.002)
        b.box((0.026, 0.040, 0.036), (side * 0.198, back + 0.028, 0.020), "LadderFoot", bevel=0.004)
    for i in range(STEPS):
        z = RISE * (i + 1)
        deep = 0.085 if i < STEPS - 1 else 0.200
        y = front(z) + (0.0 if i < STEPS - 1 else 0.070)
        wide = 0.400 - 0.080 * z / top
        b.box((wide, deep, 0.026), (0, y, z - 0.013), "LadderAlu", bevel=0.003)
        for k in range(5 if i == STEPS - 1 else 3):       # the grooves a boot has polished
            b.box((wide - 0.050, 0.007, 0.0016), (0.004 * (k % 2), y - deep / 2 + 0.018 + 0.024 * k, z + 0.0004), "LadderWorn", bevel=0.0)
    b.box((0.366, 0.018, 0.022), (0, back * 0.72 + 0.026, high * 0.28), "LadderWorn", bevel=0.002)
    b.tube([(-0.176, front(top), top), (-0.170, front(top) + 0.004, top + 0.040), (-0.120, front(top) + 0.006, top + 0.066), (0.120, front(top) + 0.006, top + 0.066), (0.170, front(top) + 0.004, top + 0.040), (0.176, front(top), top)], 0.0125, "LadderAlu", segs=10)
    # Red tape on one rail: ours, and not the neighbour's.
    b.box((0.0275, 0.0595, 0.042), (0.1885, front(0.80), 0.80), "LadderTape", rot=(-math.degrees(math.atan2(spread, top)), -2, 0), bevel=0.001)
    m.marker("Foot", (0, front(0.0) - 0.010, 0.0))
    m.marker("Top", (0, front(high) - 0.010, high))
    save(m, name[0].lower() + "".join("_" + c.lower() if c.isupper() else c for c in name[1:]))


def drill():
    m = kit.Model("HomeDrill")
    b = m.root
    b.box((0.074, 0.190, 0.078), (0, 0.020, 0.205), "DrillBlue", bevel=0.014, segs=3)
    b.box((0.066, 0.060, 0.070), (0, 0.138, 0.202), "DrillBlack", bevel=0.012, segs=2)
    for i in range(4):
        b.box((0.068, 0.0035, 0.044), (0, 0.128 + 0.009 * i, 0.204), "PortCavity", bevel=0.0)
    b.lathe([(0.033, 0.0), (0.033, 0.018), (0.026, 0.030), (0.0255, 0.060), (0.021, 0.074), (0.012, 0.080), (0, 0.080)], "DrillBlack", loc=(0, -0.074, 0.212), rot=(90, 0, 0), segs=20)
    b.cyl(0.0052, 0.150, (0, -0.152, 0.212), "DrillSteel", rot=(90, 0, 0), segs=10)
    b.cyl(0.0062, 0.014, (0, -0.296, 0.212), "DrillSteel", rot=(90, 0, 0), segs=8)
    # The handle, with the trigger in front of it.
    b.box((0.042, 0.052, 0.150), (0, 0.092, 0.110), "DrillBlack", rot=(-12, 0, 0), bevel=0.012, segs=3)
    b.box((0.018, 0.018, 0.040), (0, 0.054, 0.150), "LadderTape", rot=(-10, 0, 0), bevel=0.004)
    b.box((0.050, 0.070, 0.022), (0, 0.112, 0.034), "DrillBlack", rot=(-6, 0, 0), bevel=0.006)
    # The other hand's handle, and the depth stop somebody has bent.
    b.cyl(0.0150, 0.120, (0, -0.052, 0.052), "DrillBlack", segs=14, bevel=0.004)
    b.tube([(0.034, 0.010, 0.232), (0.036, -0.120, 0.234), (0.031, -0.226, 0.229)], 0.0028, "DrillSteel", segs=6, step=0.03)
    b.tube([(0, 0.128, 0.030), (0.004, 0.160, 0.012), (0.030, 0.230, 0.006), (0.090, 0.262, 0.006), (0.140, 0.226, 0.006), (0.132, 0.150, 0.006), (0.070, 0.118, 0.007), (0.040, 0.170, 0.012)], 0.0042, "DrillBlack", segs=6, step=0.02)
    for x, y, z, w, h in ((0.0374, 0.036, 0.222, 0.018, 0.010), (0.0374, -0.020, 0.190, 0.007, 0.005), (0.0374, 0.060, 0.186, 0.010, 0.004)):
        b.box((0.0006, w, h), (x, y, z), "DrillPaint", rot=(8, 0, 0), bevel=0.0)
    m.marker("Grip", (0, 0.092, 0.120))
    m.marker("Tip", (0, -0.310, 0.212))
    save(m, "home_drill")


def end():
    m = kit.Model("HomeEnd")
    b = m.root
    w, h, deep = 0.046, 0.066, 0.028
    front, z = -deep, -0.0110
    b.box((w, 0.008, h), (0, -0.004, 0), "EndIvory", bevel=0.0015)
    lo, hi = -0.0135, 0.0135
    inner = w - 0.002
    for a, c in ((-inner / 2, lo), (hi, inner / 2)):
        b.box((c - a, deep - 0.009, h - 0.002), ((a + c) / 2, front + (deep - 0.009) / 2, 0), "EndIvory", bevel=0.0)
    kit.socket_frame(b, [0.0], [z], front, "EndIvory", lo, hi, -h / 2 + 0.001, h / 2 - 0.001, deep - 0.009)
    kit.rj45_socket(m, b, 1, 0.0, z, front, tab_up=False)
    b.box((0.038, 0.0005, 0.0150), (0, front - 0.0004, 0.0195), "ReelPaper", rot=(0, 1.2, 0), bevel=0.0)
    m.marker("Label", (0, front - 0.0010, 0.0195), rot=(0, 1.2, 0))
    save(m, "home_end")


if __name__ == "__main__":
    reel()
    cables()
    ladder("HomeLadder", 0.330, 0.330)
    ladder("HomeLadderShut", 0.030, 0.012)
    drill()
    end()
