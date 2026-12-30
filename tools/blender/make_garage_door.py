"""The garage door, seen from inside: spruce boards on a welded steel frame, from 1978.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_garage_door.py

garage_door.glb  Up-and-over door for an opening 2.40 x 2.00.
                 Objects: GarageDoor (side frames, springs, tracks), Leaf (what swings up:
                 game/devices/garage_door.gd turns it, so nothing on it may hang loose).
                 Origin at the floor, centre of the inner face. The room is -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "DoorBoards": ("#B0A896", 0.0, 0.8, 0.0, 1.0),
    "DoorBoardsDark": ("#9A9180", 0.0, 0.85, 0.0, 1.0),
    "DoorBoardNew": ("#BFA67C", 0.0, 0.75, 0.0, 1.0),
    "DoorFrame": ("#8C938C", 0.15, 0.55, 0.0, 1.0),
    "DoorZinc": ("#8B8F8E", 0.7, 0.5, 0.0, 1.0),
    "SpringSteel": ("#4C4F52", 0.8, 0.45, 0.0, 1.0),
    "Scratch": ("#4A4238", 0.0, 0.9, 0.0, 1.0),
    "BumperRub": ("#716B5E", 0.0, 0.8, 0.0, 1.0),
    "Webbing": ("#4C5A4A", 0.0, 0.9, 0.0, 1.0),
    "GenRust": ("#573524", 0.1, 0.9, 0.0, 1.0),
})
DW, DH = 2.40, 2.00
W, H, FOOT = DW - 0.04, DH - 0.02, 0.008
FACE = 0.030  # the boards begin here; the frame stands on their room side

m = kit.Model("GarageDoor")
d = m.root
leaf = m.part("Leaf")
rng = m.rng


def screw(part, x, y, z, r=0.005):
    part.cyl(r, 0.0025, (x, y, z), "ScrewZinc", rot=(90, 0, 0), segs=6)


def stroke(points, x, z, size, lean=0.0):
    """A line scratched into the boards with a nail. points: (across, up) in letter heights."""
    for (ax, az), (bx, bz) in zip(points[:-1], points[1:]):
        ax, bx = ax + az * lean, bx + bz * lean
        length = math.hypot(bx - ax, bz - az) * size
        # Seen from the room, right is -X in the model.
        cx, cz = x + (ax + bx) / 2 * size, z + (az + bz) / 2 * size
        turn = math.degrees(math.atan2(bz - az, bx - ax))
        leaf.box((length + 0.0015, 0.0006, rng.uniform(0.0016, 0.0026)), (cx, FACE - 0.0002, cz), "Scratch", rot=(0, -turn, 0), bevel=0.0)


# ---- Boards. Tongue and groove, every one a little different, and one that was changed.
x, i = -W / 2 + 0.004, 0
while x < W / 2 - 0.02:
    w = min(rng.uniform(0.090, 0.099), W / 2 - 0.004 - x)
    mat = "DoorBoardsDark" if rng.random() < 0.36 else "DoorBoards"
    if i == 17:
        mat = "DoorBoardNew"  # put in after somebody reversed
    low = FOOT + 0.030 + rng.uniform(0.0, 0.007)
    leaf.box((w - 0.0022, 0.018, H - 0.030), (x + w / 2, FACE + 0.009 + rng.uniform(0.0, 0.0022), low + (H - 0.030) / 2 - 0.004), mat, bevel=0.0045)
    for z in (0.415, 0.985, 1.560):
        if rng.random() < 0.8:
            screw(leaf, x + w / 2 + rng.uniform(-0.012, 0.012), -0.0005 if abs(z - 0.985) < 0.1 else 0.0065, z + rng.uniform(-0.006, 0.006), 0.0045)
    x += w
    i += 1
leaf.box((W - 0.01, 0.003, H - 0.03), (0, FACE + 0.022, FOOT + H / 2), "PortCavity", bevel=0.0)  # what is seen in the gaps

# ---- The frame: angle iron all the way round, two light rails and a heavier one for the lock.
for z, up in ((FOOT + 0.022, 1), (FOOT + H - 0.022, -1)):
    leaf.box((W, 0.004, 0.044), (0, FACE - 0.003, z), "DoorFrame", bevel=0.001)
    leaf.box((W, 0.030, 0.004), (0, FACE - 0.015, z - up * 0.020), "DoorFrame", bevel=0.001)
for side in (-1, 1):
    leaf.box((0.044, 0.004, H), (side * (W / 2 - 0.022), FACE - 0.0035, FOOT + H / 2), "DoorFrame", bevel=0.001)
    leaf.box((0.004, 0.030, H), (side * (W / 2 - 0.002), FACE - 0.015, FOOT + H / 2), "DoorFrame", bevel=0.001)
for z, h, deep in ((0.415, 0.040, 0.022), (0.985, 0.060, 0.029), (1.560, 0.040, 0.022)):
    leaf.box((W - 0.012, 0.004, h), (0, FACE - deep + 0.002, z), "DoorFrame", bevel=0.001)
    for s in (-1, 1):
        leaf.box((W - 0.012, deep, 0.004), (0, FACE - deep / 2, z + s * (h / 2 - 0.002)), "DoorFrame", bevel=0.0008)


def brace(ax, az, bx, bz):
    length = math.hypot(bx - ax, bz - az)
    leaf.box((length, 0.004, 0.030), ((ax + bx) / 2, FACE - 0.005, (az + bz) / 2), "DoorFrame",
             rot=(0, -math.degrees(math.atan2(bz - az, bx - ax)), 0), bevel=0.001)
    for px, pz in ((ax, az), (bx, bz)):  # a gusset welded in, not very straight
        leaf.box((0.085, 0.004, 0.070), (px, FACE - 0.0075, pz), "DoorFrame", rot=(0, rng.uniform(-7, 7), 0), bevel=0.001)


brace(-W / 2 + 0.07, 0.07, -0.10, 0.94)
brace(W / 2 - 0.07, 0.07, 0.10, 0.94)
brace(-W / 2 + 0.07, 1.91, -0.10, 1.03)
brace(W / 2 - 0.07, 1.91, 0.10, 1.03)
# Road salt has been at the lowest steel.
for x, w in ((-1.09, 0.13), (-0.62, 0.07), (0.31, 0.16), (0.88, 0.09), (1.12, 0.08)):
    leaf.box((w, 0.0045, rng.uniform(0.012, 0.024)), (x, FACE - 0.0031, FOOT + 0.012), "GenRust", rot=(0, rng.uniform(-2, 2), 0), bevel=0.0015)

# ---- The rubber along the bottom: worn, and torn where the shovel always goes in.
x = -W / 2
while x < W / 2 - 0.01:
    w = min(rng.uniform(0.10, 0.20), W / 2 - x)
    torn = 0.40 < x + w / 2 < 0.58
    if not torn:
        high = rng.uniform(0.017, 0.024)
        leaf.box((w + 0.001, 0.010, high), (x + w / 2, FACE - 0.004 + rng.uniform(-0.002, 0.002), 0.004 + high / 2), "RubberBlack", rot=(0, rng.uniform(-0.6, 0.6), 0), bevel=0.003)
    x += w
leaf.box((0.13, 0.007, 0.016), (0.40, FACE - 0.012, 0.012), "RubberBlack", rot=(0, 6, -11), bevel=0.002)

# ---- The lock: a plate, a handle on a square pin, a cylinder, and two bars out to the sides.
Z = 0.985
PLATE = FACE - 0.029
leaf.box((0.100, 0.004, 0.170), (0.0, PLATE - 0.003, Z), "DoorZinc", rot=(0, 0.8, 0), bevel=0.0012)
for sx, sz in ((-1, 1), (1, 1), (1, -1)):  # the fourth is lost
    screw(leaf, sx * 0.040, PLATE - 0.005, Z + sz * 0.074)
leaf.cyl(0.024, 0.006, (0, PLATE - 0.005, Z + 0.018), "DoorZinc", rot=(90, 0, 0), segs=16, bevel=0.0015)
leaf.cyl(0.010, 0.036, (0, PLATE - 0.009, Z + 0.018), "DoorZinc", rot=(90, 0, 0), segs=10)
leaf.box((0.135, 0.016, 0.021), (0.006, PLATE - 0.050, Z + 0.019), "BlackPlastic", rot=(0, 11, 0), bevel=0.007, segs=3)
leaf.cyl(0.011, 0.010, (0.002, PLATE - 0.005, Z - 0.045), "BareZinc", rot=(90, 0, 0), segs=14, bevel=0.001)
leaf.box((0.0022, 0.001, 0.010), (0.002, PLATE - 0.0155, Z - 0.045), "PortCavity", bevel=0.0)
for side in (-1, 1):
    y = PLATE - 0.010
    a, b = (side * 0.022, y, Z + 0.018 - side * 0.011), (side * (W / 2 - 0.020), y, Z + 0.003)
    leaf.tube([a, b], 0.0055, "DoorZinc", segs=6, smooth=False)
    for px in (0.38, 0.80):  # guides
        gx = side * (px + rng.uniform(-0.02, 0.02))
        leaf.box((0.018, 0.018, 0.034), (gx, PLATE - 0.008, Z + 0.006), "DoorZinc", bevel=0.001)
    leaf.box((0.090, 0.014, 0.036), (side * (W / 2 - 0.055), PLATE - 0.008, Z + 0.003), "DoorZinc", bevel=0.0015)
    d.box((0.012, 0.030, 0.075), (side * (DW / 2 + 0.004), 0.002, Z + 0.003), "DoorZinc", bevel=0.001)
# Two holes left by the lock that was here before.
for hx, hz in ((0.021, 1.105), (0.024, 1.176)):
    leaf.cyl(0.0065, 0.0012, (hx, FACE - 0.0002, hz), "PortCavity", rot=(90, 0, 0), segs=9)
# A strap to pull it down by, screwed on at both ends.
path = [(-0.17, 0.012), (-0.13, -0.020), (-0.05, -0.043), (0.03, -0.040), (0.08, -0.014), (0.105, 0.012)]
for (ax, ay), (bx, by) in zip(path[:-1], path[1:]):
    leaf.box((math.hypot(bx - ax, by - ay) + 0.003, 0.003, 0.032), ((ax + bx) / 2 - 0.05, (ay + by) / 2, 0.415), "Webbing",
             rot=(0, 0, math.degrees(math.atan2(by - ay, bx - ax))), bevel=0.0008)
for px in (-0.225, 0.052):
    screw(leaf, px, 0.0085, 0.415, 0.008)

# ---- Marks. The coldest mornings, scratched in long ago and dark by now, by whoever had to start the car.
MINUS = [[(0.0, 0.45), (0.45, 0.48)]]
DIGITS = {
    "3": [[(0.0, 0.92), (0.45, 1.0), (0.18, 0.55), (0.50, 0.30), (0.25, 0.0), (0.0, 0.10)]],
    "1": [[(0.05, 0.75), (0.25, 1.0), (0.24, 0.0)]],
    "8": [[(0.42, 0.85), (0.15, 1.0), (0.02, 0.75), (0.45, 0.25), (0.22, 0.0), (0.0, 0.22), (0.42, 0.85)]],
    "7": [[(0.0, 0.95), (0.50, 1.0), (0.15, 0.0)]],
    "4": [[(0.35, 1.0), (0.0, 0.35), (0.50, 0.38)], [(0.38, 0.65), (0.34, 0.0)]],
    "2": [[(0.0, 0.80), (0.25, 1.0), (0.45, 0.75), (0.0, 0.02), (0.50, 0.05)]],
    "5": [[(0.45, 1.0), (0.08, 0.95), (0.05, 0.55), (0.45, 0.45), (0.35, 0.02), (0.0, 0.08)]],
    "/": [[(0.0, -0.05), (0.35, 1.05)]], "-": MINUS, " ": [],
}


def scratched(text, x, z, size, lean):
    for sign in text:
        for line in DIGITS[sign]:
            stroke(line, x, z + rng.uniform(-0.06, 0.06) * size, size * rng.uniform(0.92, 1.08), lean)
        x += size * (0.62 if sign != "1" else 0.42)


scratched("-31  8/1 87", -0.02, 1.375, 0.036, 0.12)
scratched("-34  12/1 87", -0.035, 1.305, 0.040, 0.05)
scratched("-28  3/2 85", 0.01, 1.445, 0.030, 0.20)
# A bumper, twice, in the old days.
for x, z, w, h, turn in ((-0.32, 0.535, 0.26, 0.012, -1.5), (-0.29, 0.556, 0.16, 0.007, 1.0), (0.42, 0.520, 0.17, 0.010, 1.8)):
    leaf.box((w, 0.0006, h), (x, FACE - 0.0002, z), "BumperRub", rot=(0, turn, 0), bevel=0.0)

# ---- What is fixed to the wall: side frames, springs, arms and the tracks under the ceiling.
for side in (-1, 1):
    x = side * (DW / 2 + 0.030)
    d.box((0.060, 0.005, DH + 0.06), (x, 0.0425, (DH + 0.06) / 2), "DoorFrame", bevel=0.001)
    d.box((0.005, 0.050, DH + 0.06), (x - side * 0.0275, 0.020, (DH + 0.06) / 2), "DoorFrame", bevel=0.001)
    d.box((0.005, 0.050, DH + 0.06), (x + side * 0.0275, 0.020, (DH + 0.06) / 2), "DoorFrame", bevel=0.001)
    for z in (0.10, 1.02, 1.93):  # lugs into the blocks, each packed out with what was at hand
        d.box((0.050, 0.004, 0.045), (x + side * 0.050, 0.036, z), "DoorFrame", bevel=0.001)
        d.cyl(0.008, 0.006, (x + side * 0.058, 0.034, z), "ScrewZinc", rot=(90, 0, 0), segs=6)
    # The spring: a real coil, with an eye at each end, a chain above and a hook below.
    sx, sy = x - side * 0.002, -0.022
    lo, hi = 0.58 + 0.02 * side, 1.20 + 0.015 * side
    turns = 34
    coil = [(sx + 0.0165 * math.cos(k * math.pi / 4), sy + 0.0165 * math.sin(k * math.pi / 4), lo + (hi - lo) * k / (turns * 8)) for k in range(turns * 8 + 1)]
    d.tube(coil, 0.0036, "SpringSteel", segs=4, smooth=False)
    d.tube([(sx, sy, lo + 0.01), (sx, sy, 0.36), (sx, sy + 0.022, 0.34)], 0.0045, "DoorZinc", segs=6, smooth=False)
    d.box((0.030, 0.045, 0.030), (sx, 0.008, 0.33), "DoorFrame", bevel=0.001)
    z = hi
    for k in range(9):
        wide, flat = (0.011, 0.004) if k % 2 else (0.004, 0.011)
        d.box((wide, flat, 0.026), (sx + rng.uniform(-0.001, 0.001), sy, z + 0.010), "DoorZinc", bevel=0.0015)
        z += 0.021
    # The arm it pulls in, on a bolt that has been greased too much.
    d.box((0.005, 0.034, 0.80), (x - side * 0.036, -0.012, 1.44), "DoorZinc", rot=(0, side * 0.6, 0), bevel=0.001)
    d.cyl(0.013, 0.014, (x - side * 0.043 if side > 0 else x + 0.029, -0.012, 1.06), "ScrewZinc", rot=(0, 90, 0), segs=6)
    d.cyl(0.013, 0.014, (x - side * 0.043 if side > 0 else x + 0.029, -0.012, 1.82), "ScrewZinc", rot=(0, 90, 0), segs=6)
    # The track: an open channel, a stop at its end, and an iron up to the ceiling.
    tx = x - side * 0.010
    d.box((0.004, 0.72, 0.040), (tx + side * 0.020, -0.340, DH + 0.020), "DoorZinc", bevel=0.0008)
    for dz in (0.002, 0.038):
        d.box((0.040, 0.72, 0.004), (tx, -0.340, DH + dz), "DoorZinc", bevel=0.0008)
    d.box((0.038, 0.006, 0.060), (tx, -0.698, DH + 0.030), "DoorZinc", bevel=0.001)
    hang = 2.40 - (DH + 0.040)
    d.box((0.024, 0.004, hang), (tx + side * 0.012, -0.610 - 0.03 * side, DH + 0.040 + hang / 2), "DoorZinc", rot=(rng.uniform(-3, 3), 0, 0), bevel=0.0008)
    leaf.cyl(0.015, 0.022, (side * (W / 2 + 0.002) if side > 0 else -W / 2 - 0.024, 0.006, FOOT + H - 0.022), "BlackPlastic", rot=(0, 90, 0), segs=12, bevel=0.002)
d.box((DW + 0.12, 0.005, 0.060), (0, 0.0425, DH + 0.030), "DoorFrame", bevel=0.001)
d.box((DW + 0.12, 0.050, 0.005), (0, 0.020, DH + 0.0025), "DoorFrame", bevel=0.001)
d.box((DW + 0.12, 0.050, 0.005), (0, 0.020, DH + 0.0575), "DoorFrame", bevel=0.001)
m.marker("Handle", (0.006, PLATE - 0.058, Z + 0.019))
m.export(os.path.join(kit.out_dir(sys.argv), "garage_door.glb"))
