"""What the family keeps along the long right wall of the garage.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_family_wall.py

Wall things have their origin on the wall, room toward -Y. The others stand on the floor.
tool_board.glb    A hardboard sheet with every tool drawn round in marker. Most of them went to
                  whoever needed them last. Origin at the centre.
garden_hose.glb   Hose over a bracket of two bent bars, coiled by somebody with cold hands.
                  Hose and Bracket are separate objects: the hose goes out in May.
                  Origin where the bracket is screwed on.
carpet_strip.glb  Hall carpet nailed up at the height of a car door. Origin at the centre.
cupboard_rail.glb The rail and wall plugs left behind by a cupboard. Origin at the centre.
child_bike.glb    A bicycle somebody grew out of, on its side stand's stump, front tyre flat.
                  Leans on the wall. Origin at the floor, mid wheelbase. Front toward +X.
window_sash.glb   A window frame, half scraped, waiting for paint. Origin at the floor, centre.
leaf_rake.glb     Standing on its handle. Origin at the floor.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "Hardboard": ("#6B4A2E", 0.0, 0.75, 0.0, 1.0),
    "HardboardWorn": ("#7D5C3C", 0.0, 0.85, 0.0, 1.0),
    "HardboardGrease": ("#5C3F28", 0.0, 0.55, 0.0, 1.0),
    "OutlineChalk": ("#C9C2AC", 0.0, 0.85, 0.0, 1.0),
    "SawSteel": ("#7F8380", 0.8, 0.5, 0.0, 1.0),
    "RustBrown": ("#5E3D29", 0.2, 0.9, 0.0, 1.0),
    "HoseGreen": ("#40573C", 0.0, 0.6, 0.0, 1.0),
    "HoseBrass": ("#A28546", 0.8, 0.5, 0.0, 1.0),
    "CarpetBrown": ("#5D4431", 0.0, 1.0, 0.0, 1.0),
    "CarpetWorn": ("#6B523D", 0.0, 1.0, 0.0, 1.0),
    "CarPaintRub": ("#8B8D8C", 0.1, 0.6, 0.0, 1.0),
    "BikeBlue": ("#425A6C", 0.1, 0.55, 0.0, 1.0),
    "BikeChrome": ("#8E908C", 0.8, 0.5, 0.0, 1.0),
    "BikeMudguard": ("#B4B0A2", 0.1, 0.6, 0.0, 1.0),
    "BikeRubber": ("#2B2A28", 0.0, 0.95, 0.0, 1.0),
    "SaddleBrown": ("#4A3628", 0.0, 0.7, 0.0, 1.0),
    "SaddleFoam": ("#B39A5E", 0.0, 0.95, 0.0, 1.0),
    "SashPaint": ("#CBC6B6", 0.0, 0.7, 0.0, 1.0),
    "SashBare": ("#B08F62", 0.0, 0.85, 0.0, 1.0),
    "SashGrey": ("#8C8271", 0.0, 0.95, 0.0, 1.0),
    "ShaftWood": ("#A98B5C", 0.0, 0.7, 0.0, 1.0),
    "RakeSteel": ("#6E6B62", 0.6, 0.65, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)


def rod(part, a, b, radius, mat, segs=8):
    """A round bar from point a to point b."""
    dx, dy, dz = (q - p for p, q in zip(a, b))
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    part.cyl(radius, length, a, mat, segs=segs,
             rot=(0, math.degrees(math.atan2(math.hypot(dx, dy), dz)), math.degrees(math.atan2(dy, dx))))


def drawn_round(part, points, y, mat="OutlineChalk", closed=True, width=0.0045):
    """A marker line through (x, z) points, lying on the board."""
    pairs = list(zip(points, points[1:] + points[:1])) if closed else list(zip(points[:-1], points[1:]))
    for (ax, az), (bx, bz) in pairs:
        length = math.hypot(bx - ax, bz - az)
        part.box((length + width * 0.7, 0.0006, width), ((ax + bx) / 2, y, (az + bz) / 2), mat,
                 rot=(0, -math.degrees(math.atan2(bz - az, bx - ax)), 0), bevel=0.0)


def moved(points, x, z, turn=0.0, scale=1.0):
    c, s = math.cos(math.radians(turn)) * scale, math.sin(math.radians(turn)) * scale
    return [(x + px * c - pz * s, z + px * s + pz * c) for px, pz in points]


def nail(part, x, z, y, length=0.032):
    rod(part, (x, y, z), (x + 0.002, y - length, z + 0.006), 0.0017, "RustBrown", segs=6)


def tool_board():
    m = kit.Model("ToolBoard")
    b = m.root
    w, h, t = 0.78, 0.56, 0.005
    for z in (-0.19, 0.17):  # two battens keep it off the wall
        b.box((0.70, 0.018, 0.040), (0.01, -0.009, z), "Pine")
    face = -0.018 - t
    b.box((w, t, h), (0, -0.018 - t / 2, 0), "Hardboard", bevel=0.0008)
    # A corner that got wet and broke off when the board was carried in.
    b.poly([(w / 2 + 0.001, face - 0.0005, -h / 2 - 0.001), (w / 2 + 0.001, face - 0.0005, -h / 2 + 0.075),
            (w / 2 - 0.05, face - 0.0005, -h / 2 - 0.001)], "HardboardWorn")
    for x, z in ((-0.36, 0.25), (0.355, 0.245), (-0.355, -0.245), (0.05, 0.255)):
        b.cyl(0.0045, 0.0015, (x, face, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # Handled for thirty years where the hammer hung.
    b.poly(kit_ring(0.052, 0.080, -0.255, -0.025, face - 0.0003), "HardboardGrease")
    line = face - 0.0006
    hammer = [(-0.013, -0.15), (0.013, -0.15), (0.011, 0.085), (0.052, 0.088), (0.055, 0.118), (-0.018, 0.120), (-0.062, 0.108), (-0.060, 0.098), (-0.011, 0.085)]
    drawn_round(b, moved(hammer, -0.26, 0.055, 3.0), line)
    spanner = [(-0.010, -0.11), (0.010, -0.11), (0.012, 0.055), (0.033, 0.075), (0.030, 0.108), (0.012, 0.092), (0.004, 0.092), (-0.006, 0.112), (-0.030, 0.098), (-0.026, 0.070), (-0.012, 0.055)]
    drawn_round(b, moved(spanner, 0.200, 0.095, -4.0), line)
    pliers = [(-0.030, -0.085), (-0.018, -0.088), (0.0, 0.0), (0.018, -0.088), (0.030, -0.083), (0.014, 0.020), (0.010, 0.062), (0.0, 0.070), (-0.010, 0.062), (-0.014, 0.020)]
    drawn_round(b, moved(pliers, 0.315, 0.085, 6.0), line)
    for i, x in enumerate((0.208, 0.258, 0.318)):  # three chisels, one more than there ever was room for
        k = (0.95, 0.85, 0.72)[i]
        drawn_round(b, moved([(-0.011, -0.02), (0.011, -0.02), (0.009, 0.065), (-0.009, 0.065)], x, -0.115 - 0.004 * i, 0, k), line)
        drawn_round(b, moved([(-0.007, -0.105), (0.007, -0.105), (0.006, -0.02), (-0.006, -0.02)], x, -0.115 - 0.004 * i, 0, k), line)
    for x, z in ((-0.283, 0.150), (-0.225, 0.152), (0.175, 0.150), (0.222, 0.147), (0.302, 0.095), (0.330, 0.098)):
        nail(b, x, z, face)
    # Still here: the saw nobody borrows because it is blunt, and the square.
    saw = [(-0.20, 0.052), (0.225, 0.020), (0.225, -0.018), (-0.20, -0.058)]
    drawn_round(b, moved([(-0.330, 0.060), (-0.20, 0.068), (0.238, 0.034), (0.240, -0.028), (-0.20, -0.070), (-0.325, -0.058)], -0.080, -0.196, 1.0, 0.86), line)
    pts = moved(saw, -0.070, -0.200, -2.5, 0.86)
    b.poly([(x, face - 0.010, z) for x, z in pts], "SawSteel")
    b.poly([(x, face - 0.0088, z) for x, z in reversed(pts)], "SawSteel")
    drawn_round(b, [pts[3], pts[2]], face - 0.0106, "RustBrown", closed=False, width=0.006)
    hx, hz = moved([(-0.262, 0.0)], -0.070, -0.200, -2.5, 0.86)[0]
    for size, loc, turn in (((0.024, 0.020, 0.105), (hx - 0.030, hz), -14), ((0.085, 0.020, 0.024), (hx + 0.010, hz + 0.045), 6), ((0.085, 0.020, 0.024), (hx + 0.012, hz - 0.045), -10), ((0.026, 0.020, 0.095), (hx + 0.045, hz), 0)):
        b.box(size, (loc[0], face - 0.011, loc[1]), "Beech", rot=(0, turn, 0), bevel=0.005, segs=2)
    nail(b, hx + 0.005, hz + 0.024, face, 0.040)
    b.box((0.022, 0.012, 0.200), (-0.115, face - 0.008, 0.125), "Beech", rot=(0, 2.0, 0), bevel=0.002)
    b.box((0.190, 0.0016, 0.030), (-0.018, face - 0.008, 0.212), "SawSteel", rot=(0, 2.0, 0), bevel=0.0004)
    nail(b, -0.040, 0.192, face)
    m.export(os.path.join(OUT, "tool_board.glb"))


def kit_ring(rx, rz, x, z, y, n=14):
    return [(x + rx * math.cos(2 * math.pi * i / n) * (1 + 0.12 * math.sin(3.1 * i)), y, z + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]


def flake(rx, rz, x, z, y, seed, n=15):
    """The edge of old paint: broken along the grain, never round."""
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        bite = 0.62 + 0.38 * abs(math.sin(seed * 7.3 + i * 2.39)) ** 0.6
        out.append((x + rx * bite * max(-1.0, min(1.0, 1.35 * math.cos(a))), y, z + rz * (0.70 + 0.30 * abs(math.sin(seed + i * 1.71))) * math.sin(a)))
    return out


def garden_hose():
    m = kit.Model("GardenHose")
    br = m.part("Bracket")
    br.box((0.155, 0.022, 0.075), (0.004, -0.011, 0.0), "SashGrey", rot=(0, 3, 0), bevel=0.003)
    for x in (-0.050, 0.052):
        br.tube([(x, -0.020, 0.008), (x, -0.075, 0.004), (x * 1.05, -0.118, 0.010), (x * 1.08, -0.128, 0.045)], 0.0055, "RustBrown", segs=8)
    for x in (-0.066, 0.004):
        br.cyl(0.0045, 0.002, (x, -0.022, 0.018), "ScrewZinc", rot=(90, 0, 0), segs=8)
    h = m.part("Hose")
    # One long hose, seven turns. Every turn hangs as it fell, the last one far too low.
    turns = [(0.165, 0.42, 0.000, 0.030), (0.150, 0.37, 0.012, 0.046), (0.182, 0.45, -0.010, 0.060), (0.158, 0.40, 0.016, 0.074),
             (0.174, 0.36, -0.014, 0.089), (0.146, 0.44, 0.006, 0.103), (0.190, 0.56, -0.022, 0.110)]
    points = [(-0.120, -0.035, -0.62), (-0.150, -0.028, -0.47), (-0.165, -0.026, -0.25)]
    for i, (half, drop, off, deep) in enumerate(turns):
        top = 0.022 + 0.006 * (i % 3)
        for a in range(10):
            ang = math.pi * (1.0 - a / 5.0)  # over the bracket from left to right, then back underneath
            cx = off + half * math.cos(ang)
            up = math.sin(ang)
            cz = top - (1 - up) * 0.115 if up > 0 else top - 0.115 + up * (drop - 0.115)
            points.append((cx, -deep - 0.0014 * a, cz))
    points += [(-0.185, -0.118, -0.16), (-0.120, -0.124, -0.02), (0.02, -0.128, 0.052), (0.125, -0.126, -0.05), (0.150, -0.110, -0.30), (0.142, -0.095, -0.52)]
    h.tube(points, 0.0088, "HoseGreen", segs=8, step=0.022)
    x, y, z = points[-1]
    h.cyl(0.0115, 0.052, (x, y, z - 0.046), "HoseBrass", rot=(0, 3, 0), segs=10, bevel=0.002)
    h.cyl(0.0135, 0.012, (x, y, z - 0.012), "BikeChrome", segs=10)
    x, y, z = points[0]
    h.cyl(0.0135, 0.030, (x, y, z - 0.026), "FibreYellow", segs=10, bevel=0.002)
    m.export(os.path.join(OUT, "garden_hose.glb"))


def carpet_strip():
    m = kit.Model("CarpetStrip")
    c = m.root
    # Two pieces, because that is what was left of the hall. The right one has let go at its end.
    c.xform = kit._matrix((-0.23, 0, 0.004), (0, -0.6, 0))
    kit.sheet(c, 0.80, 0.175, lambda u, v: 0.011 + 0.003 * math.sin(u * 19) * (1 - v) + 0.002 * math.sin(u * 7 + 2), "CarpetBrown", nx=22, ny=4)
    c.xform = kit._matrix((0.405, 0, -0.010), (0, 1.4, 0))
    kit.sheet(c, 0.46, 0.190, lambda u, v: 0.010 + 0.075 * max(0.0, u - 0.62) ** 1.4 * (1.6 - v) + 0.002 * math.sin(u * 13), "CarpetBrown", nx=18, ny=4)
    c.xform = kit._matrix((0, 0, 0), (0, 0, 0))
    # Worn pale where the door has met it, with the car's paint left in it.
    for x, z, w, h in ((-0.12, 0.022, 0.21, 0.036), (-0.03, 0.006, 0.10, 0.020), (0.33, 0.018, 0.13, 0.026)):
        c.poly(flake(w / 2, h / 2, x, z, -0.0168, 9 * x + 4), "CarpetWorn")
    for x, z, w in ((-0.13, 0.026, 0.060), (-0.085, 0.017, 0.035), (0.335, 0.021, 0.042)):
        c.box((w, 0.0006, 0.004), (x, -0.0174, z), "CarPaintRub", rot=(0, 4, 0), bevel=0.0)
    for x, z in ((-0.61, 0.070), (-0.60, -0.066), (-0.41, 0.074), (-0.17, 0.076), (-0.20, -0.064), (0.06, 0.070), (0.14, -0.062), (0.215, 0.072), (0.40, 0.066)):
        c.cyl(0.0065, 0.0018, (x, -0.0150, z), "RustBrown", rot=(90, 0, 0), segs=8)
    m.export(os.path.join(OUT, "carpet_strip.glb"))


def cupboard_rail():
    m = kit.Model("CupboardRail")
    r = m.root
    r.box((0.405, 0.016, 0.044), (-0.012, -0.008, 0.215), "SashGrey", rot=(0, -0.7, 0), bevel=0.0015)
    for x in (-0.165, 0.120):
        r.cyl(0.0046, 0.0015, (x, -0.016, 0.216), "RustBrown", rot=(90, 0, 0), segs=8)
    for x, z in ((-0.192, -0.235), (0.181, -0.229), (0.196, 0.262)):
        r.cyl(0.0062, 0.0012, (x, 0, z), "WallHole", rot=(90, 0, 0), segs=10)
        if z < -0.23:  # one plug came half out with its screw
            r.cyl(0.0048, 0.010, (x, 0, z), "WallPlug", rot=(82, 0, 6), segs=8)
    m.export(os.path.join(OUT, "cupboard_rail.glb"))


def child_bike():
    m = kit.Model("ChildBike")
    b = m.root
    # The whole bicycle leans back (+Y) until the handlebar and the saddle meet the wall.
    lean = kit._matrix((0, 0, 0), (-9.0, 0, 0))
    b.xform = lean
    R, WB = 0.200, 0.350   # tyre radius, half the wheelbase
    FLAT = 0.022

    def wheel(x, z, flat):
        first = len(b.bm.verts)
        b.lathe([(R - 0.038, -0.010), (R - 0.030, -0.017), (R - 0.012, -0.018), (R, -0.008), (R, 0.008), (R - 0.012, 0.018), (R - 0.030, 0.017), (R - 0.038, 0.010)],
                "BikeRubber", loc=(x, 0, z), rot=(90, 0, 0), segs=36)
        b.bm.verts.ensure_lookup_table()
        if flat:  # it lies out over the floor under the rim
            back = lean.inverted()
            for v in b.bm.verts[first:]:
                p = back @ v.co
                if p.z < 0.012:
                    p.y *= 1.0 + 26.0 * min(0.022, 0.012 - p.z)
                    p.z = max(p.z, 0.001)
                    v.co = lean @ p
        b.lathe([(R - 0.050, -0.011), (R - 0.036, -0.013), (R - 0.036, 0.013), (R - 0.050, 0.011), (R - 0.050, -0.011)], "BikeChrome", loc=(x, 0, z), rot=(90, 0, 0), segs=36)
        b.cyl(0.016, 0.060, (x, 0.030, z), "BikeChrome", rot=(90, 0, 0), segs=10)
        for i in range(16):
            a = 2 * math.pi * i / 16 + 0.1
            off = a + (0.42 if i % 2 else -0.42)
            side = 0.018 if i % 4 < 2 else -0.018
            rod(b, (x + 0.014 * math.cos(off), side, z + 0.014 * math.sin(off)), (x + (R - 0.046) * math.cos(a), 0, z + (R - 0.046) * math.sin(a)), 0.0011, "BikeChrome", segs=4)

    def guard(x, z, start, end):
        r = R + 0.014
        pts = [(x + r * math.cos(math.radians(start + (end - start) * i / 12)), z + r * math.sin(math.radians(start + (end - start) * i / 12))) for i in range(13)]
        for p, q in zip(pts[:-1], pts[1:]):
            length = math.hypot(q[0] - p[0], q[1] - p[1])
            b.box((length + 0.004, 0.046, 0.0022), ((p[0] + q[0]) / 2, 0, (p[1] + q[1]) / 2), "BikeMudguard",
                  rot=(0, -math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])), 0), bevel=0.0006)

    fz = R - FLAT
    wheel(-WB, R, False)
    wheel(WB, fz, True)
    guard(-WB, R, 30, 195)
    guard(WB, fz, 20, 150)
    crank = (-0.045, 0, 0.190)
    seat = (-0.130, 0, 0.430)
    head_low, head_top = (0.245, 0, 0.415), (0.222, 0, 0.500)
    # Low step-through frame: one thick tube down, one thin beside it.
    b.tube([head_low, (0.14, 0, 0.29), (0.03, 0, 0.205), crank], 0.0160, "BikeBlue", segs=10)
    b.tube([(0.226, 0, 0.480), (0.12, 0, 0.365), (0.0, 0, 0.305), (-0.095, 0, 0.330)], 0.0105, "BikeBlue", segs=8)
    rod(b, crank, seat, 0.0135, "BikeBlue", segs=10)
    rod(b, head_low, head_top, 0.0190, "BikeBlue", segs=12)
    for s in (-1, 1):
        rod(b, (crank[0], s * 0.020, crank[2]), (-WB, s * 0.036, R), 0.0072, "BikeBlue")
        rod(b, (seat[0], s * 0.012, 0.400), (-WB, s * 0.036, R), 0.0062, "BikeBlue")
        b.tube([(0.250, s * 0.026, 0.405), (0.268, s * 0.032, 0.32), (WB, s * 0.034, fz)], 0.0080, "BikeBlue", segs=8)
    b.box((0.052, 0.070, 0.016), (0.250, 0, 0.408), "BikeBlue", rot=(0, 15, 0), bevel=0.004)
    # Rust where the paint has gone: the bottom bracket and under the head.
    b.cyl(0.0235, 0.060, (crank[0], 0.030, crank[2]), "RustBrown", rot=(90, 0, 0), segs=12)
    rod(b, (0.2515, 0, 0.392), head_low, 0.0196, "RustBrown", segs=12)
    # Saddle, split along one side so the foam looks out.
    rod(b, seat, (-0.146, 0, 0.490), 0.0100, "BikeChrome", segs=10)
    b.box((0.115, 0.118, 0.040), (-0.195, 0, 0.508), "SaddleBrown", rot=(0, 5, 0), bevel=0.018, segs=3)
    b.box((0.130, 0.046, 0.030), (-0.095, 0, 0.506), "SaddleBrown", rot=(0, 3, 0), bevel=0.013, segs=3)
    b.box((0.070, 0.006, 0.010), (-0.200, -0.0575, 0.512), "SaddleFoam", rot=(0, 7, 0), bevel=0.002)
    # Handlebar, turned in by the wall. One grip is gone.
    b.xform = lean @ kit._matrix((0.222, 0, 0), (0, 0, 24.0))
    rod(b, (0, 0, 0.495), (-0.010, 0, 0.560), 0.0105, "BikeChrome", segs=10)
    b.tube([(-0.075, -0.205, 0.640), (-0.020, -0.175, 0.645), (0.010, -0.090, 0.590), (0.0, 0, 0.562), (0.010, 0.080, 0.590), (-0.020, 0.150, 0.645), (-0.070, 0.175, 0.640)], 0.0088, "BikeChrome", segs=10)
    b.tube([(-0.100, -0.216, 0.638), (-0.045, -0.192, 0.643), (-0.020, -0.176, 0.645)], 0.0140, "BikeMudguard", segs=10)
    b.lathe([(0, 0), (0.024, 0), (0.026, 0.006), (0.020, 0.018), (0.008, 0.024), (0, 0.025)], "BikeChrome", loc=(0.012, -0.100, 0.603), segs=14)
    b.xform = lean
    # Chain guard, cranks and pedals.
    b.box((0.330, 0.006, 0.062), (-0.190, -0.040, 0.200), "BikeMudguard", rot=(0, 2, 0), bevel=0.002)
    b.lathe([(0, 0), (0.060, 0), (0.060, 0.006), (0, 0.006)], "BikeMudguard", loc=(crank[0], -0.037, crank[2]), rot=(90, 0, 0), segs=20)
    for s, dx, dz in ((-1, 0.095, 0.040), (1, -0.095, -0.040)):
        rod(b, (crank[0], s * 0.026, crank[2]), (crank[0] + dx, s * 0.055, crank[2] + dz), 0.0062, "BikeChrome")
        b.box((0.075, 0.062, 0.020), (crank[0] + dx, s * 0.090, crank[2] + dz), "RubberBlack", rot=(0, 12 * s, 0), bevel=0.004)
    # Carrier over the back wheel, bent by somebody who got a lift.
    for s in (-1, 1):
        b.tube([(-0.165, s * 0.018, 0.405), (-0.26, s * 0.045, 0.436), (-0.47, s * 0.045, 0.424 - 0.010 * s)], 0.0036, "BikeChrome", segs=6)
        rod(b, (-0.455, s * 0.045, 0.424), (-WB, s * 0.040, R), 0.0032, "BikeChrome", segs=6)
    for x in (-0.28, -0.37, -0.455):
        rod(b, (x, -0.045, 0.434), (x, 0.045, 0.428), 0.0030, "BikeChrome", segs=6)
    b.lathe([(0, 0), (0.020, 0), (0.020, 0.005), (0.010, 0.012), (0, 0.013)], "PrintRed", loc=(-0.545, 0, 0.290), rot=(0, -65, 0), segs=12)
    m.export(os.path.join(OUT, "child_bike.glb"))


def window_sash():
    m = kit.Model("WindowSash")
    s = m.root
    w, h, d, r = 0.56, 0.88, 0.040, 0.052
    # Scraped down to the wood on one side and along the bottom. Then it was winter.
    s.box((r, d, h), (-w / 2 + r / 2, 0, h / 2), "SashBare", bevel=0.003)
    s.box((r, d, h), (w / 2 - r / 2, 0, h / 2), "SashPaint", bevel=0.003)
    s.box((w - 2 * r, d - 0.002, r + 0.014), (0, 0, (r + 0.014) / 2), "SashGrey", bevel=0.002)
    s.box((w - 2 * r, d - 0.002, r), (0, 0, h - r / 2), "SashPaint", bevel=0.002)
    s.box((w - 2 * r, d - 0.012, 0.024), (0, 0, 0.545), "SashPaint", bevel=0.002)
    f = -d / 2
    # Paint that is still holding on, and paint that is not.
    for n, (x, z, a, b_, mat) in enumerate(((-0.262, 0.76, 0.015, 0.105, "SashPaint"), (-0.240, 0.56, 0.008, 0.055, "SashPaint"), (-0.266, 0.31, 0.007, 0.080, "SashPaint"),
            (0.247, 0.15, 0.018, 0.135, "SashBare"), (0.262, 0.38, 0.010, 0.070, "SashBare"), (0.240, 0.52, 0.006, 0.045, "SashGrey"),
            (0.10, 0.036, 0.090, 0.012, "SashPaint"), (-0.11, 0.024, 0.050, 0.009, "SashPaint"), (-0.08, 0.853, 0.060, 0.010, "SashGrey"))):
        s.poly(flake(a, b_, x, z, f - 0.0004, n + 1), mat)
    s.box((w - 2 * r, 0.003, 0.545 - 0.012 - r - 0.014), (0, 0.004, (0.533 + r + 0.014) / 2), "WindowGlass", bevel=0.0)
    s.box((w - 2 * r, 0.003, h - r - 0.557), (0, 0.004, (h - r + 0.557) / 2), "WindowGlass", bevel=0.0)
    for size, loc, turn in (((0.024, 0.0005, 0.44), (-0.219, 0.0015, 0.30), 0.6), ((0.42, 0.0005, 0.024), (0.0, 0.0012, 0.078), -0.5), ((0.024, 0.0005, 0.30), (0.217, 0.0015, 0.235), -1.0)):
        s.box(size, loc, "MaskingTape", rot=(0, turn, 0), bevel=0.0)
    for z in (0.17, 0.74):  # hinges
        s.box((0.010, 0.012, 0.075), (w / 2 + 0.003, f + 0.006, z), "RustBrown", bevel=0.001)
    m.export(os.path.join(OUT, "window_sash.glb"))


def leaf_rake():
    m = kit.Model("LeafRake")
    k = m.root
    k.cyl(0.0125, 1.34, (0, 0, 0), "ShaftWood", segs=10, bevel=0.003)
    k.cyl(0.0155, 0.090, (0, 0, 1.290), "RakeSteel", segs=10)
    for i in range(17):
        a = math.radians(-31 + 62 * i / 16 + (3.5 if i == 4 else 0) - (5 if i == 13 else 0))
        if i == 11:  # lost under the neighbour's hedge
            continue
        tip = 0.43 - 0.02 * abs(i - 8) / 8
        p = [(0.006 * math.sin(a), 0, 1.365), (tip * 0.5 * math.sin(a), -0.004, 1.365 + tip * 0.5 * math.cos(a)), (tip * math.sin(a), -0.010, 1.365 + tip * math.cos(a)),
             (tip * 1.04 * math.sin(a), -0.045, 1.365 + tip * 1.03 * math.cos(a))]
        k.tube(p, 0.0021, "RakeSteel", segs=5, step=0.04, smooth=False)
    arc = [(0.235 * math.sin(math.radians(x)), -0.004, 1.365 + 0.235 * math.cos(math.radians(x))) for x in range(-32, 33, 8)]
    k.tube(arc, 0.0032, "RakeSteel", segs=6, step=0.02)
    # Last year's leaves, still in it.
    for x, z, turn in ((0.040, 1.655, 20), (0.062, 1.668, 75), (-0.105, 1.610, 130)):
        k.box((0.050, 0.0015, 0.030), (x, -0.008, z), "RustBrown", rot=(20, turn, 0), bevel=0.0005)
    m.export(os.path.join(OUT, "leaf_rake.glb"))


tool_board()
garden_hose()
carpet_strip()
cupboard_rail()
child_bike()
window_sash()
leaf_rake()
