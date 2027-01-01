"""The rope for the roof, as it hangs on a hook on the wall of our office with the belt that goes with it.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_roof_rope.py

roof_rope.glb    Eleven millimetres thick and white, wound from hand to elbow and tied off with its own end. Behind it a belt of webbing with a
                 ring, and the hook that clips on to the line along the ridge. Origin on the wall, where the screw of the wall hook goes in.
                 It stands out from the wall along -Y, and hangs down along -Z.
                 Objects: RoofRope. Markers: none.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit

OUT = kit.out_dir(sys.argv)
ROPE = 0.0052


def roof_rope():
    m = kit.Model("RoofRope")
    b = m.root
    rng = random.Random(11)
    # A screw hook, a bit bent by what has hung there.
    b.cyl(0.0110, 0.0024, (0, -0.0012, 0), "ScrewZinc", rot=(90, 0, 0), segs=18, bevel=0.0006)
    b.tube([(0, 0, 0), (0, -0.030, -0.001), (0, -0.058, -0.004), (0, -0.074, 0.006), (0, -0.078, 0.024)], 0.0031, "ScrewZinc", segs=8)

    # The belt, over the hook behind the rope: two sides of one loop, one hanging lower.
    def web(corners, wide, thick, mat):
        points = []
        for i in range(len(corners) - 1):
            p = [corners[max(i - 1, 0)], corners[i], corners[i + 1], corners[min(i + 2, len(corners) - 1)]]
            for j in range(5):
                t = j / 5
                points.append(tuple(0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * t + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * t * t + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * t ** 3) for k in range(3)))
        points.append(corners[-1])
        for a, c in zip(points, points[1:]):
            dx, dy, dz = (c[i] - a[i] for i in range(3))
            long = math.sqrt(dx * dx + dy * dy + dz * dz)
            tip = math.degrees(math.atan2(dx, -dz))
            b.box((wide, thick, long + 0.004), tuple((a[i] + c[i]) / 2 for i in range(3)), mat, rot=(math.degrees(math.asin(max(-1, min(1, -dy / long)))) * -1, -tip, 0), bevel=0.0007)
    web([(0.000, -0.012, 0.002), (-0.026, -0.013, -0.060), (-0.044, -0.010, -0.160), (-0.050, -0.008, -0.280), (-0.040, -0.008, -0.400), (-0.018, -0.009, -0.485)], 0.044, 0.0026, "StrapWeb")
    web([(0.004, -0.016, 0.002), (0.030, -0.016, -0.070), (0.046, -0.012, -0.180), (0.048, -0.009, -0.300), (0.036, -0.010, -0.410), (0.010, -0.013, -0.492)], 0.044, 0.0026, "StrapWeb")
    b.box((0.052, 0.0060, 0.034), (0.047, -0.014, -0.265), "RimSteel", rot=(0, 3, 0), bevel=0.0016)
    b.box((0.034, 0.0075, 0.018), (0.047, -0.014, -0.265), "StrapThread", rot=(0, 3, 0), bevel=0.0008)
    ring = [(-0.050 + 0.021 * math.sin(6.283 * i / 16), -0.018, -0.330 + 0.024 * math.cos(6.283 * i / 16)) for i in range(17)]
    b.tube(ring, 0.0026, "RimSteel", segs=8, step=0.01)

    # The rope: nine long turns that never came out as long as each other.
    points = []
    turns, steps = 9, 18
    for i in range(turns * steps + 1):
        a = 6.28318 * i / steps
        turn = i / steps
        low = 0.300 + 0.026 * math.sin(turn * 2.1 + 0.5) + 0.010 * math.sin(turn * 5.3)
        half = low / 2
        wide = 0.052 + 0.009 * math.sin(turn * 1.7) + rng.uniform(-0.0010, 0.0010)
        lean = 0.012 * math.sin(turn * 1.1 + 1.0)
        down = -half + half * math.cos(a)
        y = -0.036 - 0.0033 * (turn % 3) - 0.0050 * (turn // 3) - 0.008 * (0.5 - 0.5 * math.cos(a))
        # Tied off a hand below the hook, so it is narrow there, and opens out again below.
        tight = 0.42 + 0.58 * min(1.0, max(0.0, (-down - 0.125) / 0.085)) ** 0.7
        points.append((wide * math.sin(a) * tight + 0.004 + lean * max(0.0, -down - 0.12) / 0.2, y, down + 0.008))
    b.tube(points, ROPE, "CordWhite", segs=6, step=0.020)
    # Its own end, four turns round all of it, and through at the top.
    around = []
    for i in range(4 * 12 + 1):
        a = 6.28318 * i / 12
        around.append((0.004 + 0.0325 * math.cos(a), -0.047 + 0.0225 * math.sin(a), -0.088 - 0.0108 * i / 12))
    around += [(0.030, -0.060, -0.118), (0.012, -0.076, -0.085), (0.004, -0.074, -0.040), (0.010, -0.083, -0.060), (0.024, -0.086, -0.150), (0.032, -0.083, -0.260), (0.026, -0.078, -0.372)]
    b.tube(around, ROPE, "CordWhite", segs=6, step=0.016)
    # The end goes round in an eye and is taped to itself. The clip hangs in the eye.
    eye = [(0.026, -0.078, -0.360), (0.0225, -0.0780, -0.385), (0.0150, -0.0780, -0.402), (0.0262, -0.0780, -0.418), (0.0372, -0.0780, -0.402), (0.0320, -0.0780, -0.382), (0.0300, -0.0800, -0.350)]
    b.tube(eye, ROPE, "CordWhite", segs=6, step=0.008)
    b.cyl(ROPE * 1.75, 0.030, (0.0280, -0.0790, -0.364), "CrateRed", segs=14, bevel=0.0010)
    clip = [(0.0262 + 0.0145 * math.sin(6.283 * i / 20), -0.0780, -0.440 + 0.036 * math.cos(6.283 * i / 20)) for i in range(21)]
    b.tube(clip, 0.0043, "SinkSteel", segs=8, step=0.01)
    b.cyl(0.0068, 0.024, (0.0405, -0.0780, -0.440), "SinkSteel", segs=14, bevel=0.0008)
    m.export(os.path.join(OUT, "roof_rope.glb"))


roof_rope()
print("ROOF_ROPE_OK")
