"""What was carried out to the gravel pit for the spring race. The cars are in make_race_cars.py. Exports eleven models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_race_things.py      (ONLY=race_caravan,race_drum: only those)

The front looks to -Y, and the origin is on the ground in the middle, unless it says something else. A marker's -Y is the way that what
is put there looks (its +Z in Godot).

race_caravan.glb   A Skogsbo 440 from 1974, cream with brown and orange. The door is in the front. The drawbar is to +X.
                   Parts: Door (hinged on its left, turn round Y in Godot, minus is outward), Window (hung at its top, stands ajar). Markers: LampAt (under the lamp in the ceiling), LaptopSpot (on the
                   table), SwitchSpot (on the board over the back of the bench, looks to the door), PowerSpot (the block on the floor under it), CableIn_1..4 (under the
                   window that is ajar, on the outside), CableIn_1i..4i (the same, inside), CableRail_1..4 (from there to the board), SeatMicke, StandInside, StandDoor.
race_kiosk.glb     A party tent, three metres by two, that stands as a kiosk. One goes in at the back on the right side.
                   Parts: Hatch (the flap over the opening, hinged at its upper edge), Lid (of the sausage pan), TinLid (of the money tin). Markers: SwitchSpot, CardSpot,
                   CashSpot, CableIn (at the ground, in the back left corner), CableUp_1, CableUp_2 (along the leg of the table), PowerSpot, StandLasse, StandCustomer.
race_horsebox.glb  A trailer for two horses. The ramp is down, to -Y, and a sheet hangs inside. The projector stands behind the sheet.
                   Parts: Sheet, DoorSide (hinged at its front edge, on the right side), Lens. Markers: Port_01 is not here, the computer is: ComputerSpot,
                   CableIn (at the sill of the side door), PowerSpot, StandScreen, StandSideDoor.
race_finish_a.glb  The pole with the lamp of the light beam, and a bar for the start lamp. Marker LampHang: the origin of start_lamp.glb. Beam.
race_finish_b.glb  The other pole, with the eye and the chequered flag. Parts: Flag. Marker: Beam.
                   In both the beam goes out along -Y, half a metre over the ground.
race_time_box.glb  A bench of planks with the box that writes the time. Front to -Y: that is where one reads it.
                   Parts: Digits (the display), Strip (the paper), Led_01, Act_01, LampClear, LampBroken (`glow`). Markers: Port_01, Tab_01,
                   Cable_Power, SwitchSpot (beside it under the same roof), Cable_Sensor, Paper.
race_drum.glb      A drum for a hundred metres of outdoor cable. The origin is on the ground, the handle is up. Parts: Reel (turns round X), Cable (on it: scale its Y and Z
                   from 1, full, to 0.34, empty). Markers: Handle, Cable_Out (where it leaves the drum, at the bottom towards -Y), Label.
race_plank.glb     Two of Rolf's planks with cleats under them, 3.6 metres along Y. Markers: Cable_A, Cable_B (the cable lies along the left edge, under two staples).
race_ramp.glb      Three metres of ramp for the wheels to climb, with a slot for cables along X. Markers: Cable_A, Cable_B, Cable_C (the middle).
race_megaphone.glb The origin is the grip, the horn looks to -Y.
race_bits.glb      A crate, a can and a chair, as parts Crate, Can, Chair, each with its origin on the ground: put them where they are needed.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import race_kit  # noqa: E402
from race_kit import HOME, blot, both, brush, face, grid, holed, moving, rough, round_rect, run, sag, save, sheets  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

lerp = lambda a, b, t: a + (b - a) * t  # noqa: E731
MODELS = []


def model(function):
    MODELS.append(function)
    return function


def bar(p, a, b, r, mat, segs=6):
    p.tube([a, b], r, mat, segs=segs, smooth=False)


def bent(p, pts, r, mat, segs=6, step=0.08):
    p.tube(pts, r, mat, segs=segs, step=step)


def wheel(p, at, r, wide, rim="RimWhite", out=1, axis="x"):
    old = p.xform
    turn = Matrix.Rotation(math.radians(90 * out), 4, "Y") if axis == "x" else Matrix.Rotation(math.radians(90 * out), 4, "X")
    p.xform = old @ Matrix.Translation(at) @ turn
    h, i = wide / 2, r * 0.60
    p.lathe([(i, -h), (r * 0.9, -h), (r, -h * 0.7), (r, h * 0.7), (r * 0.9, h), (i, h * 0.95)], "Tyre", segs=20)
    p.lathe([(i, h * 0.9), (i * 0.94, h * 0.5), (i * 0.6, h * 0.62), (i * 0.3, h * 0.66), (0, h * 0.86)], rim, segs=16, side="up")
    if r > 0.2:     # what a rim of steel has: a cap with a dent in it, four nuts, and slots where the brake is cooled
        p.lathe([(i * 0.30, h * 0.70), (i * 0.27, h * 0.98), (i * 0.18, h * 1.06), (0, h * 1.02)], "Alu", segs=10, side="up")
        for k in range(8):
            a = math.tau * k / 8 + at[0] * 3
            u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            lift = Vector((0, 0, h * 0.60 + 0.002))
            face(p, [u * (i * 0.68) + v * -0.013 + lift, u * (i * 0.68) + v * 0.013 + lift, u * (i * 0.86) + v * 0.016 + lift - Vector((0, 0, h * 0.045)), u * (i * 0.86) + v * -0.016 + lift - Vector((0, 0, h * 0.045))], "Dark", (0, 0, 1))
    p.xform = old


def curtain(p, a, b, top, low, mat="CurtainBrown", fold=0.030, waves=6, away=(0, 1, 0), tied=0.0):
    """Cloth on a rail from a to b (x, y). `tied`: how far it is drawn in at half its height."""
    a, b, off = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0)), Vector(away)
    rows = []
    n = waves * 2
    for z, pull, deep in ((top, 0.0, 0.5), (lerp(top, low, 0.12), 0.03, 0.9), (lerp(top, low, 0.55), tied, 1.0), (low, tied * 0.7, 1.15)):
        rows.append([tuple(a.lerp(b, (i / n) * (1 - pull)) + off * (fold * deep * (1 if i % 2 else -1) * (0.7 + 0.5 * math.sin(i * 2.3))) + Vector((0, 0, z + (0.006 * math.sin(i * 1.7) if z == low else 0)))) for i in range(n + 1)])
    colour = lambda j, i: mat if i % 2 else {"CurtainBrown": "CurtainFold"}.get(mat, mat)  # noqa: E731
    grid(p, rows, colour, away)
    grid(p, [[tuple(Vector(q) - off * 0.003) for q in row] for row in rows], colour, -off)


# ------------------------------------------------------------------------ the caravan
@model
def race_caravan():
    m = kit.Model("RaceCaravan")
    b, W = m.root, 1.025
    b.sharp = 30.0
    FL = 0.46
    # From the side, seen from the door: front end to the right.
    outline = [(2.06, 0.38), (2.15, 0.52), (2.165, 1.12), (2.03, 1.74), (1.90, 2.02), (1.70, 2.20), (1.40, 2.30), (0.2, 2.335), (-1.45, 2.30), (-1.78, 2.23), (-2.00, 2.06), (-2.12, 1.76), (-2.15, 1.16), (-2.15, 0.52), (-2.06, 0.38)]
    arch = [(0.40, 0.379)] + [(0.40 * math.cos(math.radians(k)), 0.42 + 0.40 * math.sin(math.radians(k))) for k in (15, 40, 65, 90, 115, 140, 165)] + [(-0.40, 0.379)]
    low = outline[:1] + outline[1:14] + outline[14:]
    side = low + [(-0.40, 0.38)] + arch[::-1][1:-1] + [(0.40, 0.38)]
    door = (-1.16, -0.56, 0.455, 2.08)
    window = (0.50, 1.42, 1.18, 1.86)
    far = (0.35, 1.45, 1.18, 1.86)
    hole = lambda r: round_rect(r[0], r[1], r[2], r[3], 0.055, 2)  # noqa: E731
    inset = 0.035
    squeeze = lambda u, v: (u * (1 - inset / 2.15), 1.36 + (v - 1.36) * (1 - inset / 0.98))  # noqa: E731
    for sy, holes in ((-1, [hole(door), hole(window)]), (1, [hole(far)])):
        put = lambda u, v, sy=sy: (squeeze(u, v)[0], sy * W, squeeze(u, v)[1]) if (abs(u) > 1.6 or v > 2.1 or v < 0.5) else (u, sy * W, v)  # noqa: E731
        holed(b, side, holes, put, "Shell", (0, sy, 0))
        # the bands, brown over orange, cut off where the door and the windows are
        for z0, z1, mat in ((0.98, 1.075, "BandBrown"), (0.905, 0.965, "BandOrange")):
            spans = [(-2.10, -1.175), (-0.545, 2.105)] if sy < 0 else [(-2.10, 2.105)]
            for u0, u1 in spans:
                face(b, [(u0, sy * (W + 0.0015), z0), (u1, sy * (W + 0.0015), z0), (u1, sy * (W + 0.0015), z1), (u0, sy * (W + 0.0015), z1)], mat, (0, sy, 0))
        # Hammered sheet: seams a hand and a half apart, and a strip of aluminium round the edge.
        for z in (0.62, 0.76, 2.12):
            for u0, u1 in ([(-2.05, -1.19), (-0.53, 2.05)] if sy < 0 else [(-2.05, 2.05)]):
                if z < 0.83 and u1 > 0.4:
                    pieces = [(u0, -0.42), (0.42, u1)]
                elif z > 2:
                    pieces = [(max(u0, -1.85), min(u1, 1.70))]
                else:
                    pieces = [(u0, u1)]
                for p0, p1 in pieces:
                    b.box((p1 - p0, 0.004, 0.010), ((p0 + p1) / 2, sy * (W + 0.001), z), "ShellLow", bevel=0.0)
        rim = [(squeeze(u, v)[0], sy * (W - 0.004), squeeze(u, v)[1]) for u, v in outline]
        b.tube(rim, 0.015, "Alu", segs=6, smooth=False)
        for a, d in zip(arch[:-1], arch[1:]):
            face(b, [(a[0], sy * W, a[1]), (d[0], sy * W, d[1]), (d[0], sy * (W - 0.28), d[1]), (a[0], sy * (W - 0.28), a[1])], "Undercoat", (-(a[0] + d[0]), 0, 0.42 - (a[1] + d[1]) / 2 + 0.01))
        face(b, [(u, sy * (W - 0.28), v) for u, v in arch], "Dark", (0, sy, 0))
        wheel(b, (0.0, sy * (W - 0.13), 0.31), 0.31, 0.16, "RimWhite", out=-sy, axis="y")
        for x in (-1.85, 1.75):         # legs at the corners, on a piece of board each
            bar(b, (x, sy * 0.86, 0.38), (x + 0.10 * (1 if x < 0 else -1), sy * 0.90, 0.06), 0.016, "SteelDark")
            b.box((0.24, 0.17, 0.045), (x + 0.10 * (1 if x < 0 else -1), sy * 0.90, 0.022), "SpruceGrey", rot=(0, 0, 12 * x), bevel=0.0)
    # round the ends and over the roof. The two end windows are holes in it.
    ys = [-W, -W + 0.05, -0.62, 0.62, W - 0.05, W]
    strip = []
    for u, v in outline:
        q = squeeze(u, v)
        strip.append([(q[0], -W, q[1]), (u, -W + 0.05, v), (u, -0.62, v), (u, 0.62, v), (u, W - 0.05, v), (q[0], W, q[1])])
    ends = lambda j, i: None if i == 2 and j in (2, 11) else ("BandBrown" if False else "Shell")  # noqa: E731
    grid(b, strip, ends, lambda q: Vector((q.x, 0, (q.z - 1.35) * 1.6)))
    for (u0, v0), (u1, v1), s in ((outline[2], outline[3], 1), (outline[12], outline[11], -1)):
        frame = lambda y, t: (lerp(u0, u1, t) + s * 0.006, y, lerp(v0, v1, t))  # noqa: E731
        for y0, y1, t0, t1 in ((-0.64, 0.64, -0.04, 0.02), (-0.64, 0.64, 0.98, 1.04), (-0.64, -0.60, 0, 1), (0.60, 0.64, 0, 1), (-0.015, 0.015, 0, 1)):
            face(b, [frame(y0, t0), frame(y1, t0), frame(y1, t1), frame(y0, t1)], "Alu", (s, 0, 0.2))
        both(b, [frame(-0.62, 0.0), frame(0.62, 0.0), frame(0.62, 1.0), frame(-0.62, 1.0)], "RacePane", (s, 0, 0.2))
        for zz, mat in ((1.0275, "BandBrown"), (0.935, "BandOrange")):
            b.box((0.003, 1.93, 0.095 if mat == "BandBrown" else 0.060), (s * (2.161 if s > 0 else 2.151), 0, zz), mat, bevel=0.0)
    face(b, [(-2.06, -W, 0.38), (2.06, -W, 0.38), (2.06, W, 0.38), (-2.06, W, 0.38)], "Undercoat", (0, 0, -1))
    b.box((0.42, 0.52, 0.10), (0.35, 0.05, 2.375), "ShellLow", bevel=0.02)       # the hatch in the roof
    b.cyl(0.045, 0.09, (-1.30, 0.55, 2.30), "Alu", segs=10)
    # frames round the openings
    for (x0, x1, z0, z1), sy in ((door, -1), (window, -1), (far, 1)):
        for lo, hi in (((x0 - 0.025, z0 - 0.02), (x0, z1 + 0.02)), ((x1, z0 - 0.02), (x1 + 0.025, z1 + 0.02)), ((x0, z1), (x1, z1 + 0.025)), ((x0, z0 - 0.025), (x1, z0))):
            b.box((hi[0] - lo[0], 0.016, hi[1] - lo[1]), ((lo[0] + hi[0]) / 2, sy * (W + 0.004), (lo[1] + hi[1]) / 2), "Alu", bevel=0.0)
        for (xa, za), (xb, zb) in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            face(b, [(xa, sy * W, za), (xb, sy * W, zb), (xb, sy * (W - 0.04), zb), (xa, sy * (W - 0.04), za)], "Alu", ((x0 + x1) / 2 - (xa + xb) / 2, 0, (z0 + z1) / 2 - (za + zb) / 2))
    b.box((0.80, 0.045, 0.030), (-0.86, -W - 0.022, 2.150), "Alu", rot=(-18, 0, 0), bevel=0.0)       # over the door, so that it drips beside it
    # the glass that is shut
    x0, x1, z0, z1 = far
    both(b, [(x0, W - 0.01, z0), (x1, W - 0.01, z0), (x1, W - 0.01, z1), (x0, W - 0.01, z1)], "RacePane", (0, 1, 0))
    # the drawbar with its gas box, its wheel and its handbrake
    for sy in (-1, 1):
        bar(b, (2.05, sy * 0.52, 0.40), (3.05, sy * 0.045, 0.42), 0.032, "FrameGrey", 4)
    b.box((0.24, 0.10, 0.09), (3.12, 0, 0.43), "SteelDark", bevel=0.012)
    b.box((0.12, 0.075, 0.075), (3.28, 0, 0.45), "Steel", bevel=0.02)
    bar(b, (2.93, 0.0, 0.46), (2.80, 0.0, 0.74), 0.011, "SteelDark")
    bar(b, (2.86, 0.11, 0.86), (2.86, 0.11, 0.16), 0.022, "Steel")
    wheel(b, (2.86, 0.11, 0.11), 0.11, 0.05, "SteelDark", axis="y")
    b.box((0.20, 0.028, 0.020), (2.80, 0.11, 0.87), "Black", bevel=0.0)
    b.box((0.46, 0.92, 0.46), (2.42, 0, 0.665), "ShellLow", bevel=0.03, segs=2)
    b.box((0.02, 0.10, 0.030), (2.66, 0, 0.78), "Alu", bevel=0.0)
    # what is on the outside of it: a make, a mended corner, and what it is for today
    b.text("Skogsbo", 0.135, (1.72, -W - 0.003, 0.80), "BandBrown", bold=True)
    b.text("440", 0.075, (2.00, -W - 0.003, 0.665), "BandOrange", bold=True)
    b.box((0.30, 0.003, 0.050), (-1.86, -W - 0.003, 0.70), "TapeSilver", rot=(0, 38, 0), bevel=0.0)
    b.box((0.26, 0.003, 0.050), (-1.90, -W - 0.004, 0.62), "TapeSilver", rot=(0, 31, 0), bevel=0.0)
    old = b.xform
    b.xform = Matrix.Translation((-0.11, -W - 0.012, 1.56)) @ Matrix.Rotation(math.radians(-2.5), 4, "Y")
    b.box((0.60, 0.014, 0.21), (0, 0, 0), "SpruceNew", bevel=0.002)
    brush(b, "TIDEN", 0.115, lambda u, v: (u, -0.0085, v - 0.057), "BrushRed", (0, -1, 0), wide=0.19, seed=3, piece=0.03)
    for x in (-0.27, 0.27):
        b.box((0.014, 0.004, 0.014), (x, -0.0085, 0.07 * (1 if x > 0 else -1)), "SteelDark", bevel=0.0)
    b.xform = old
    for sy in (-1, 1):
        b.box((0.025, 0.09, 0.19), (-2.150, sy * 0.80, 0.72), "LampRed", bevel=0.006)
        b.box((0.026, 0.09, 0.06), (-2.151, sy * 0.80, 0.855), "LampAmber", bevel=0.004)
    b.box((0.010, 0.50, 0.11), (-2.165, 0.0, 0.62), "PlasticWhite", bevel=0.0)
    old = b.xform
    b.xform = Matrix.Translation((-2.1705, 0.0, 0.62)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
    b.text("BKT 317", 0.095, (0, 0, 0), "Ink", bold=True)
    b.xform = old
    # The step is a crate for bottles, upside down.
    crate(b, (-0.86, -W - 0.29, 0.0), 4, up=False)

    # ---- inside, as far as one sees from the door
    room = moving(m, "Inside", clean=True)
    room.sharp = 30.0
    I = W - 0.040
    back = -1.20            # a wall with a curtain: the beds are behind it
    inner = [(2.10, FL), (2.115, 1.12), (1.985, 1.74), (1.86, 1.99), (1.67, 2.16), (1.39, 2.255), (0.2, 2.285), (back, 2.26), (back, FL)]
    # Sheets of 1.22 with a strip over each joint. No two were cut from the same tree.
    joints = (-0.31, 0.91)
    sheets(room, inner, [hole((door[0], door[1], FL + 0.005, door[3])), hole(window)], lambda u, v: (u, -I, v), joints, ("Veneer", "VeneerPale", "VeneerWarm"), (0, 1, 0))
    sheets(room, inner, [hole(far)], lambda u, v: (u, I, v), joints, ("VeneerWarm", "Veneer", "VeneerPale"), (0, -1, 0))
    for sy in (-1, 1):
        for x, z0, z1 in ((joints[0], FL, 2.268), (joints[1], FL, window[2] - 0.027), (joints[1], window[3] + 0.027, 2.258)):
            room.box((0.024, 0.004, z1 - z0), (x, sy * (I - 0.002), (z0 + z1) / 2), "VeneerDark", bevel=0.0)
    # Beside the door: the switch of the lamp, and hooks. The dog's lead has hung there since it was a caravan for holidays.
    room.box((0.075, 0.012, 0.075), (-0.445, -I + 0.006, 1.50), "PlasticWhite", bevel=0.003)
    room.box((0.022, 0.010, 0.034), (-0.445, -I + 0.014, 1.50), "HoxCream", rot=(7, 0, 0), bevel=0.0)
    room.box((0.34, 0.014, 0.055), (0.13, -I + 0.007, 1.82), "VeneerDark", bevel=0.003)
    for x in (0.01, 0.13, 0.25):
        bent(room, [(x, -I + 0.012, 1.825), (x, -I + 0.050, 1.812), (x, -I + 0.055, 1.838)], 0.004, "Alu", 5, 0.012)
    bent(room, [(0.012, -I + 0.046, 1.820), (0.046, -I + 0.030, 1.66), (0.030, -I + 0.022, 1.52), (0.000, -I + 0.022, 1.50), (-0.024, -I + 0.022, 1.54), (-0.012, -I + 0.030, 1.68), (0.006, -I + 0.046, 1.820)], 0.005, "SeatRed", 5, 0.03)
    rows = [[(u, y, v) for y in (-I, -0.62, 0.62, I)] for u, v in inner[:-1]]
    grid(room, rows, lambda j, i: None if (j == 1 and i == 1) else ("Veneer" if j < 2 else "CeilingCream"), lambda q: Vector((-q.x + 0.4, 0, 1.3 - q.z)))
    for x0, x1, wide in ((back, -0.425, I), (-0.425, 0.425, I - 0.20), (0.425, 2.10, I)):        # it gives way for the wheels
        face(room, [(x0, -wide, FL), (x1, -wide, FL), (x1, wide, FL), (x0, wide, FL)], "Lino", (0, 0, 1))
    for k in range(9):      # worn squares
        for j in range(3):
            if (k + j) % 2:
                x, y = -1.05 + 0.105 * k, -0.90 + 0.42 * j
                y0 = max(y, -I + 0.20) if x > -0.53 else y
                face(room, [(x, y0, FL + 0.001), (x + 0.10, y0, FL + 0.001), (x + 0.10, y + 0.40, FL + 0.001), (x, y + 0.40, FL + 0.001)], "LinoDark", (0, 0, 1))
    face(room, [(back, -I, FL), (back, I, FL), (back, I, 2.26), (back, -I, 2.26)], "VeneerDark", (1, 0, 0))
    curtain(room, (back + 0.05, -0.36), (back + 0.05, 0.42), 2.12, FL + 0.05, "CurtainOrange", waves=6, away=(1, 0, 0))
    bar(room, (back + 0.05, -0.42, 2.13), (back + 0.05, 0.48, 2.13), 0.008, "Alu", 5)
    # the kitchen, straight across from the door
    room.box((0.73, 0.46, 0.84), (-0.795, I - 0.23, FL + 0.42), "VeneerDark", bevel=0.004)
    room.box((0.83, 0.49, 0.028), (-0.76, I - 0.24, FL + 0.855), "HoxCream", bevel=0.006)
    for k, x in enumerate((-0.96, -0.56)):
        room.box((0.36, 0.014, 0.60), (x, I - 0.466, FL + 0.36), "Veneer", bevel=0.004)
        room.box((0.09, 0.016, 0.016), (x + (0.10 if k == 0 else -0.10), I - 0.482, FL + 0.60), "Alu", bevel=0.0)
        room.box((0.36, 0.014, 0.11), (x, I - 0.466, FL + 0.75), "Veneer", bevel=0.004)
    room.box((0.40, 0.33, 0.012), (-0.58, I - 0.24, FL + 0.873), "SteelDark", bevel=0.0)
    for x in (-0.68, -0.48):
        room.lathe([(0.055, 0), (0.06, 0.012), (0.045, 0.014), (0.03, 0.006)], "Black", loc=(x, I - 0.24, FL + 0.879), segs=12)
    room.lathe([(0, 0), (0.068, 0), (0.072, 0.02), (0.062, 0.12), (0.040, 0.16), (0.043, 0.165), (0.02, 0.18), (0, 0.185)], "EnamelBlue", loc=(-0.68, I - 0.25, FL + 0.894), segs=14)
    bent(room, [(-0.745, I - 0.25, FL + 0.92), (-0.795, I - 0.25, FL + 0.99), (-0.800, I - 0.25, FL + 1.045)], 0.011, "EnamelBlue", 6, 0.03)
    bent(room, [(-0.625, I - 0.25, FL + 1.03), (-0.575, I - 0.25, FL + 1.01), (-0.61, I - 0.25, FL + 0.93)], 0.006, "Black", 5, 0.03)
    room.box((0.30, 0.30, 0.012), (-0.97, I - 0.24, FL + 0.872), "Steel", bevel=0.0)
    room.box((0.24, 0.24, 0.004), (-0.97, I - 0.24, FL + 0.879), "SteelDark", bevel=0.0)
    bent(room, [(-0.97, I - 0.07, FL + 0.87), (-0.97, I - 0.07, FL + 1.03), (-0.97, I - 0.20, FL + 1.04), (-0.97, I - 0.22, FL + 1.00)], 0.009, "Chrome", 6, 0.03)
    for k, (x, mat) in enumerate(((-1.10, "Enamel"), (-1.03, "TinGreen"), (-0.42, "CoffeeRed"))):
        room.lathe([(0, 0), (0.030, 0), (0.036, 0.075), (0.033, 0.075), (0.028, 0.008), (0, 0.008)], mat, loc=(x + 0.0, I - 0.09 - 0.012 * k, FL + 0.870), segs=12)
    room.box((0.80, 0.26, 0.34), (-0.76, I - 0.13, 2.03), "Veneer", bevel=0.004)
    for x in (-0.96, -0.56):
        room.box((0.375, 0.012, 0.30), (x, I - 0.265, 2.03), "VeneerDark", bevel=0.003)
        room.box((0.05, 0.014, 0.014), (x, I - 0.276, 1.905), "Alu", bevel=0.0)
    room.box((0.80, 0.010, 0.36), (-0.76, I - 0.006, 1.55), "HoxCream", bevel=0.0)
    for x, y0, words, mat in ((-0.98, 1.60, "DISKA", "Paper"), (-0.62, 1.57, "", "PaperOld")):
        room.box((0.15, 0.002, 0.11), (x, I - 0.013, y0), mat, rot=(0, 5 if words else -3, 0), bevel=0.0)
        if words:
            brush(room, words, 0.032, lambda u, v, x=x, y0=y0: (x + u, I - 0.0155, y0 - 0.014 + v + u * 0.08), "PenRed", (0, -1, 0), wide=0.12, seed=5, piece=0.012)
        else:
            for k, word in enumerate(("MJÖLK", "KAFFE", "GASOL")):
                brush(room, word, 0.020, lambda u, v, k=k, x=x, y0=y0: (x - 0.058 + u, I - 0.0155, y0 + 0.021 - 0.031 * k + v - u * 0.052), "PenBlue", (0, -1, 0), wide=0.12, seed=k, piece=0.009, align="LEFT")
            room.box((0.078, 0.001, 0.0022), (x - 0.022, I - 0.0165, y0 - 0.002), "PenBlue", rot=(0, -4, 0), bevel=0.0)       # they have coffee
    # Two benches and the table between them. The first one has its back to the door, and a board along the top of that.
    bx = -0.27
    for x, turn in ((bx, 1), (1.86, -1)):
        room.box((0.46, 2 * I - (0.42 if turn > 0 else 0.02), 0.36), (x + turn * 0.25, 0, FL + 0.18), "VeneerDark", bevel=0.004)
        for y, wide in ((-0.49, 0.96), (0.49, 0.94)):
            room.box((0.48, wide, 0.11), (x + turn * 0.26, y, FL + 0.415), "PlushRust", rot=(0, 0, 0.8 * turn), bevel=0.025, segs=2)
            room.box((0.11, wide, 0.38), (x + turn * 0.085, y, FL + 0.65), "PlushRust" if y < 0 else "PlushDark", rot=(0, -6 * turn, 0), bevel=0.025, segs=2)
            for dy in (-0.24, 0.0, 0.24):
                room.box((0.486, 0.05, 0.004), (x + turn * 0.26, y + dy, FL + 0.470), "PlushSand", rot=(0, 0, 0.8 * turn), bevel=0.0)
    room.box((0.030, 2 * I - 0.42, 0.40), (bx - 0.005, 0, FL + 0.20), "Veneer", bevel=0.0)
    room.box((0.030, 2 * I - 0.02, 0.54), (bx - 0.005, 0, FL + 0.65), "Veneer", bevel=0.0)
    # over each wheel a box of painted iron, which one sees a corner of beside the bench
    for sy in (-1, 1):
        y0, y1, top_, w_ = sy * (I - 0.20), sy * (I + 0.030), FL + 0.375, 0.425
        face(room, [(-w_, y0, FL), (w_, y0, FL), (w_, y0, top_), (-w_, y0, top_)], "HoxCream", (0, -sy, 0))
        face(room, [(-w_, y0, FL), (-w_, y1, FL), (-w_, y1, top_), (-w_, y0, top_)], "HoxCream", (-1, 0, 0))
        face(room, [(-w_, y0, top_), (w_, y0, top_), (w_, y1, top_), (-w_, y1, top_)], "HoxCream", (0, 0, 1))
        a, c, d = w_ - 0.004, y0 + sy * 0.004, top_ - 0.004
        face(b, [(-a, c, 0.36), (a, c, 0.36), (a, c, d), (-a, c, d)], "Undercoat", (0, sy, 0))
        face(b, [(-a, c, d), (a, c, d), (a, y1, d), (-a, y1, d)], "Undercoat", (0, 0, -1))
        for s in (-1, 1):
            face(b, [(s * a, c, 0.36), (s * a, y1, 0.36), (s * a, y1, d), (s * a, c, d)], "Undercoat", (-s, 0, 0))
    room.box((0.235, 1.10, 0.022), (bx - 0.03, -I + 0.56, FL + 0.935), "SpruceNew", rot=(0, 0, 0.6), bevel=0.003)       # the board is from this week
    for y in (-0.72, -0.10):
        room.box((0.10, 0.025, 0.10), (bx - 0.065, y, FL + 0.875), "SteelDark", bevel=0.0)
    table = FL + 0.70
    room.box((0.74, 1.02, 0.030), (0.78, 0.34, table), "TableTop", bevel=0.008)
    room.box((0.745, 1.025, 0.016), (0.78, 0.34, table), "Alu", bevel=0.0)
    bar(room, (0.80, -0.02, FL), (0.80, -0.02, table - 0.02), 0.024, "Alu", 8)
    bar(room, (0.80, 0.66, FL), (0.80, 0.66, table - 0.02), 0.024, "Alu", 8)
    # On it: the lists on a board with a clip, Lasse's stopwatch as well, and a mug that has been there since Friday.
    top = table + 0.0155
    room.box((0.24, 0.33, 0.004), (0.96, 0.60, top + 0.002), "Ply", rot=(0, 0, 72), bevel=0.0)
    room.box((0.21, 0.297, 0.003), (0.96, 0.60, top + 0.0055), "Paper", rot=(0, 0, 71), bevel=0.0)
    for k in range(8):
        a = math.radians(71)
        at = Vector((0.96, 0.60, top + 0.0075)) + Vector((-math.sin(a), math.cos(a), 0)) * (0.11 - 0.028 * k)
        room.box((0.15 - 0.02 * ((k * 5) % 3), 0.004, 0.0004), tuple(at), "PenBlue" if k % 3 else "Pencil", rot=(0, 0, 71), bevel=0.0)
    room.lathe([(0, 0), (0.036, 0), (0.040, 0.085), (0.037, 0.085), (0.033, 0.01), (0, 0.01)], "Enamel", loc=(0.56, 0.42, top), segs=14)
    room.lathe([(0.040, 0), (0.043, 0), (0.043, 0.0004), (0.040, 0.0004), (0.040, 0)], "Cake", loc=(0.68, 0.51, top + 0.0004), segs=18)
    for k, (x, y, turn) in enumerate(((0.62, 0.70, 10), (0.70, 0.74, 48))):
        room.box((0.15, 0.007, 0.007), (x, y, top + 0.004), "BrushYellow" if k else "PenRed", rot=(0, 0, turn), bevel=0.0)
    # curtains at each window, and the rails
    for x0, x1, y, s in ((window[0], window[1], -I + 0.078, 1), (far[0], far[1], I - 0.05, -1)):
        bar(room, (x0 - 0.10, y, 1.93), (x1 + 0.10, y, 1.93), 0.007, "Alu", 5)
        curtain(room, (x0 - 0.08, y), (x0 + 0.20, y), 1.92, 1.12, waves=4, away=(0, s, 0), tied=0.25)
        curtain(room, (x1 + 0.08, y), (x1 - 0.22, y), 1.92, 1.13, waves=4, away=(0, s, 0), tied=0.20)
    bar(room, (1.945, -0.74, 1.80), (1.945, 0.74, 1.80), 0.007, "Alu", 5)
    curtain(room, (1.94, -0.72), (1.94, -0.36), 1.79, 1.10, waves=4, away=(-1, 0, 0), tied=0.2)
    curtain(room, (1.94, 0.72), (1.94, 0.30), 1.79, 1.10, waves=4, away=(-1, 0, 0), tied=0.15)
    # a lamp in the ceiling, a calendar that stopped, and a string of flags nobody took down
    room.lathe([(0.0, -0.055), (0.07, -0.050), (0.105, -0.015), (0.11, 0.0)], "BulbWarm", loc=(0.55, 0.1, 2.275), segs=16, side="down")
    room.lathe([(0.11, 0.0), (0.125, -0.004), (0.125, 0.012)], "Alu", loc=(0.55, 0.1, 2.268), segs=16)
    for k in range(11):
        x = -0.15 + 0.16 * k
        z = 2.03 - 0.10 * math.sin(math.pi * (k % 5.5) / 5.5)
        both(room, [(x, I - 0.012, z), (x + 0.11, I - 0.012, z - 0.004), (x + 0.055, I - 0.014, z - 0.12)], ("BandOrange", "CurtainOrange", "PlushSand", "EnamelBlue")[(k * 3) % 4], (0, -1, 0))
    room.box((0.24, 0.003, 0.33), (0.10, I - 0.004, 1.52), "PaperOld", rot=(0, 1.5, 0), bevel=0.0)
    room.box((0.20, 0.003, 0.15), (0.10, I - 0.006, 1.60), "EnamelBlue", rot=(0, 1.5, 0), bevel=0.0)
    kit_words(room, "JULI 1998", 0.030, (0.10, I - 0.0075, 1.49), "Ink")

    # ---- what moves
    x0, x1, z0, z1 = door
    d = moving(m, "Door", (x0 + 0.006, -W, 0.0))
    w, zc = x1 - x0 - 0.014, (z0 + z1) / 2
    d.box((w, 0.030, z1 - z0 - 0.014), ((x0 + x1) / 2, -W + 0.004, zc), "Shell", bevel=0.006)
    d.box((w - 0.03, 0.004, z1 - z0 - 0.05), ((x0 + x1) / 2, -W + 0.021, zc), "Veneer", bevel=0.0)
    for za, zb, mat in ((0.98, 1.075, "BandBrown"), (0.905, 0.965, "BandOrange")):
        d.box((w, 0.002, zb - za), ((x0 + x1) / 2, -W - 0.0118, (za + zb) / 2), mat, bevel=0.0)
    d.box((0.34, 0.034, 0.44), ((x0 + x1) / 2, -W + 0.004, 1.68), "Alu", bevel=0.0)
    d.box((0.29, 0.037, 0.39), ((x0 + x1) / 2, -W + 0.004, 1.68), "HoxCream", bevel=0.0)       # the pane is milk white
    d.box((0.10, 0.030, 0.030), (x1 - 0.075, -W - 0.024, 1.26), "Chrome", bevel=0.006)
    d.box((0.10, 0.028, 0.026), (x1 - 0.075, -W + 0.036, 1.26), "Black", bevel=0.0)
    x0, x1, z0, z1 = window
    g = moving(m, "Window", (0, -W - 0.004, z1))
    both(g, [(x0 + 0.02, -W - 0.006, z0 + 0.02), (x1 - 0.02, -W - 0.006, z0 + 0.02), (x1 - 0.02, -W - 0.006, z1 - 0.02), (x0 + 0.02, -W - 0.006, z1 - 0.02)], "RacePane", (0, -1, 0))
    for lo, hi in (((x0 + 0.002, z0), (x0 + 0.03, z1)), ((x1 - 0.03, z0), (x1 - 0.002, z1)), ((x0, z1 - 0.028), (x1, z1)), ((x0, z0), (x1, z0 + 0.028))):
        g.box((hi[0] - lo[0], 0.014, hi[1] - lo[1]), ((lo[0] + hi[0]) / 2, -W - 0.006, (lo[1] + hi[1]) / 2), "Alu", bevel=0.0)
    for s in (0.03, 0.97):          # the stay that holds it out
        bar(b, (lerp(x0, x1, s), -W + 0.01, z0 + 0.16), (lerp(x0, x1, s), -W - 0.105, z0 + 0.06), 0.006, "Alu", 5)
    # ---- where things go
    m.marker("LampAt", (0.55, 0.1, 2.16))
    m.marker("SwitchSpot", (bx - 0.035, -0.52, FL + 0.947), rot=(0, 0, -93))
    m.marker("PowerSpot", (bx - 0.13, -0.80, FL), rot=(0, 0, 90))
    m.marker("LaptopSpot", (0.66, 0.05, top), rot=(0, 0, -84))
    for k in range(4):
        x, z = 0.545 + 0.055 * k, z0 + 0.008
        m.marker("CableIn_%d" % (k + 1), (x, -W - 0.018, z), rot=(0, 0, 0))
        m.marker("CableIn_%di" % (k + 1), (x, -I + 0.014, z + 0.004), rot=(0, 0, 180))
        m.marker("CableRail_%d" % (k + 1), (bx + 0.07 + 0.012 * k, -I + 0.022, FL + 0.952), rot=(0, 0, 180))
    m.marker("SeatMicke", (bx + 0.27, 0.10, FL + 0.47), rot=(0, 0, 90))
    m.marker("StandInside", (-0.78, -0.35, FL), rot=(0, 0, 90))
    m.marker("StandDoor", (-0.86, -W - 0.80, 0.0), rot=(0, 0, 180))
    save(m, "race_caravan")


def kit_words(p, text, size, loc, mat, rot=(0, 0, 0)):
    p.text(text, size, loc, mat, rot=rot)


def crate(p, at, turn=0, up=True, mat="CoffeeRed"):
    """A crate for bottles, 40 by 30 by 26."""
    old = p.xform
    p.xform = old @ Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    if not up:
        p.xform = p.xform @ Matrix.Translation((0, 0, 0.26)) @ Matrix.Rotation(math.pi, 4, "X")
    for s in (-1, 1):
        for size, loc in (((0.40, 0.014, 0.10), (0, s * 0.143, 0.05)), ((0.40, 0.014, 0.05), (0, s * 0.143, 0.235)), ((0.014, 0.30, 0.10), (s * 0.193, 0, 0.05)), ((0.014, 0.30, 0.05), (s * 0.193, 0, 0.235))):
            p.box(size, loc, mat, bevel=0.0)
        for x in (-0.185, 0.0, 0.185):
            p.box((0.030, 0.012, 0.14), (x, s * 0.143, 0.16), mat, bevel=0.0)
        p.box((0.012, 0.030, 0.14), (s * 0.193, 0.0, 0.16), mat, bevel=0.0)
        p.box((0.012, 0.06, 0.14), (s * 0.193, 0.12, 0.16), mat, bevel=0.0)
        p.box((0.012, 0.06, 0.14), (s * 0.193, -0.12, 0.16), mat, bevel=0.0)
    for k in range(6):
        p.box((0.38, 0.018, 0.010), (0, -0.12 + 0.048 * k, 0.008), mat, bevel=0.0)
    for k in range(5):
        p.box((0.018, 0.28, 0.010), (-0.14 + 0.07 * k, 0, 0.010), mat, bevel=0.0)
    p.xform = old


# ------------------------------------------------------------------------ the kiosk
@model
def race_kiosk():
    m = kit.Model("RaceKiosk")
    b = m.root
    b.sharp = 30.0
    X, Y, H, R = 1.5, 1.0, 2.02, 2.62
    rng = random.Random(5)
    pole = lambda a, c: bar(b, a, c, 0.017, "Zinc", 6)  # noqa: E731
    for sx in (-1, 1):
        for sy in (-1, 1):
            pole((sx * X, sy * Y, 0), (sx * X, sy * Y, H))
            b.box((0.10, 0.10, 0.006), (sx * X, sy * Y, 0.003), "Steel", rot=(0, 0, 20 * sx), bevel=0.0)
        pole((sx * X, -Y, H), (sx * X, Y, H))
        pole((sx * X, -Y, H), (sx * X, 0, R))
        pole((sx * X, Y, H), (sx * X, 0, R))
    for y, z in ((-Y, H), (Y, H), (0, R)):
        pole((-X, y, z), (X, y, z))
    pole((0, -Y, H), (0, 0, R))
    pole((0, Y, H), (0, 0, R))
    # The roof: cloth that sags between the poles, striped, with a scalloped edge.
    n = 12
    for sy in (-1, 1):
        rows = []
        for j in range(6):
            t = j / 5
            row = []
            for i in range(n + 1):
                x = lerp(-X - 0.06, X + 0.06, i / n)
                span = abs(math.sin(math.pi * 2 * i / n)) if n else 0
                drop = -0.045 * math.sin(math.pi * t) * span - 0.012 * rough(x, t, sy, 3)
                row.append((x, sy * lerp(0, Y + 0.07, t), lerp(R + 0.022, H + 0.012, t) + drop))
            rows.append(row)
        grid(b, rows, lambda j, i: "CanvasStripe" if i % 2 else "CanvasPlain", (0, sy, 2))
        hem = []
        for i in range(n * 2 + 1):
            x = lerp(-X - 0.06, X + 0.06, i / (n * 2))
            hem.append((x, sy * (Y + 0.075 + 0.012 * math.sin(i * 1.9)), H + 0.012 - (0.20 if i % 2 else 0.15)))
        top = [(lerp(-X - 0.06, X + 0.06, i / (n * 2)), sy * (Y + 0.07), H + 0.012) for i in range(n * 2 + 1)]
        grid(b, [top, hem], lambda j, i: "CanvasStripe" if (i // 2) % 2 else "CanvasPlain", (0, sy, 0))
    # The gables and the walls. The cloth is a little too long, and lies on the ground.
    def wall(a, c, seed, open_=None):
        a, c = Vector(a), Vector(c)
        k = 10
        side = Vector((c.y - a.y, a.x - c.x, 0)).normalized()
        rows = []
        for z in (H + 0.02, 1.62, 1.10, 0.55, 0.12, 0.012):
            row = []
            for i in range(k + 1):
                p = a.lerp(c, i / k)
                wave = 0.028 * math.sin(i * 2.4 + seed) * (1 - z / H) + 0.020 * rough(i * 0.6, z, seed, 1.7)
                if z < 0.05:
                    wave += 0.05
                lifted = 0.055 if seed == 3.0 and i in (8, 9) and z < 0.05 else 0.0       # where the cable comes in under it
                row.append(tuple(p + side * wave + Vector((0, 0, z + lifted + (0.01 * rough(i, seed) if z < 0.05 else 0)))))
            rows.append(row)
        grid(b, rows, lambda j, i: None if open_ and open_(j, i, k) else "CanvasPlain", side)
    wall((-X, Y, 0), (-X, -Y, 0), 1.0)
    wall((X, -Y, 0), (X, Y, 0), 2.0)
    wall((0.42, Y, 0), (-X, Y, 0), 3.0)                                             # the back, on the left. The rest is the way in
    wall((-X, -Y, 0), (X, -Y, 0), 4.0, lambda j, i, k: 1 <= i <= k - 2 and j < 2)         # the front, with the opening over the table
    for sx in (-1, 1):
        both(b, [(sx * X, -Y, H), (sx * X, Y, H), (sx * X, 0, R)], "CanvasPlain", (sx, 0, 0))
    bundle = [[(0.42 + r * math.cos(a) + 0.02, Y + r * math.sin(a), z) for a in [math.tau * k / 8 for k in range(8)]] for z, r in ((H, 0.05), (1.5, 0.085), (1.05, 0.045), (0.6, 0.09), (0.02, 0.12))]
    grid(b, bundle, "CanvasPlain", lambda q: Vector((q.x - 0.44, q.y - Y, 0)), close=True)      # what is drawn aside
    b.tube([(0.44 + 0.055 * math.cos(math.tau * k / 8), Y + 0.055 * math.sin(math.tau * k / 8), 1.05) for k in range(9)], 0.007, "WoolRed", segs=5, smooth=False)
    # ropes and pegs
    for sx in (-1, 1):
        for sy in (-1, 1):
            foot = (sx * (X + 0.72), sy * (Y + 0.62), 0.03)
            b.tube(sag((sx * X, sy * Y, H - 0.02), foot, 0.03, 4), 0.0045, "BandOrange", segs=4, smooth=False)
            bar(b, (foot[0], foot[1], -0.05), (foot[0] + sx * 0.06, foot[1] + sy * 0.05, 0.12), 0.007, "Steel", 5)
    # ---- the table with its cloth of brown oil paper
    T = 0.90
    b.box((2.56, 0.66, 0.024), (-0.05, -0.60, T), "Ply", bevel=0.002)
    for x in (-1.10, 1.02):
        for s in (-1, 1):
            bar(b, (x - 0.02, -0.60 - 0.05 * s, T - 0.03), (x + 0.03 * s, -0.60 + 0.27 * s, 0.0), 0.014, "SpruceGrey", 4)
            bar(b, (x + 0.34, -0.60 - 0.05 * s, T - 0.03), (x + 0.34 + 0.03 * s, -0.60 + 0.27 * s, 0.0), 0.014, "SpruceGrey", 4)
        b.box((0.42, 0.07, 0.045), (x + 0.16, -0.60, T - 0.034), "SpruceGrey", bevel=0.0)
    top = T + 0.0125
    b.box((1.62, 0.665, 0.002), (0.40, -0.60, top + 0.001), "CoffeeRed", rot=(0, 0, 0.5), bevel=0.0)       # oilcloth from somebody's kitchen
    for x in (-0.30, 0.06, 0.42, 0.78, 1.10):
        b.box((0.020, 0.667, 0.0024), (x, -0.60, top + 0.001), "Enamel", rot=(0, 0, 0.5), bevel=0.0)
    top += 0.0025
    # two flasks with a pump, and a tower of paper mugs
    for x, y, mat in ((0.86, -0.50, "CoffeeRed"), (1.03, -0.44, "Steel")):
        b.lathe([(0, 0), (0.075, 0), (0.080, 0.02), (0.080, 0.26), (0.070, 0.29), (0.072, 0.33), (0.055, 0.35), (0, 0.352)], mat, loc=(x, y, top), segs=16)
        b.box((0.035, 0.12, 0.030), (x, y - 0.07, top + 0.315), "Black", bevel=0.006)
        b.box((0.012, 0.012, 0.03), (x, y - 0.122, top + 0.29), "Black", bevel=0.0)
        b.lathe([(0.0, 0.0), (0.026, 0.0), (0.028, 0.012), (0, 0.014)], "Black", loc=(x, y, top + 0.35), segs=10)
    for k in range(3):
        x, y, z = (1.16, -0.62, 0) if k < 2 else (1.09, -0.70, 0)
        b.lathe([(0.026, 0), (0.036, 0.09 + 0.09 * (k == 0)), (0.039, 0.095 + 0.09 * (k == 0)), (0.030, 0.095 + 0.09 * (k == 0))], "Paper", loc=(x + 0.082 * (k == 1), y, top + z), segs=12)
    # the sausages, in a pan on a ring with its own bottle of gas
    px, py = 0.42, -0.55
    b.lathe([(0.10, 0), (0.13, 0.0), (0.13, 0.05), (0.10, 0.06)], "SteelDark", loc=(px, py, top), segs=12)
    b.lathe([(0, 0.06), (0.150, 0.06), (0.158, 0.075), (0.158, 0.18), (0.150, 0.18), (0.148, 0.15), (0, 0.15)], "Steel", loc=(px, py, top), segs=22)
    b.lathe([(0, 0.151), (0.148, 0.151)], "Water", loc=(px, py, top), segs=16, side="up")
    for k in range(7):
        a = rng.uniform(0, 3.1)
        at = Vector((px + 0.06 * math.sin(k * 2.4), py + 0.060 * math.cos(k * 1.7), top + 0.156 + 0.006 * (k % 2)))
        w = Vector((math.cos(a), math.sin(a), 0)) * 0.065
        bent(b, [at - w, at - w * 0.4 + Vector((0, 0, 0.008)), at + w * 0.4 + Vector((0, 0, 0.008)), at + w], 0.013, "Sausage", 6, 0.05)
    b.cyl(0.11, 0.36, (0.55, -0.42, 0.0), "Orange2", segs=16, bevel=0.03)
    b.cyl(0.035, 0.06, (0.55, -0.42, 0.36), "Steel", segs=8)
    bent(b, [(0.55, -0.42, 0.40), (0.62, -0.30, 0.52), (0.54, -0.24, 0.80), (0.44, -0.40, T + 0.04)], 0.007, "OrangeDark", 5, 0.08)
    lid = moving(m, "Lid", (px - 0.158, py, top + 0.182))
    lid.lathe([(0.160, 0.0), (0.158, 0.012), (0.09, 0.035), (0.02, 0.040), (0.018, 0.055), (0.026, 0.070), (0, 0.074)], "Steel", loc=(px, py, top + 0.182), segs=20)
    # rolls in a bag, and the two bottles everybody presses too hard
    bag = [[(0.10 + (r + 0.02 * math.sin(k * 3 + z * 40)) * math.cos(math.tau * k / 9) * 1.35, -0.42 + r * math.sin(math.tau * k / 9), top + z) for k in range(9)] for z, r in ((0.0, 0.10), (0.05, 0.125), (0.13, 0.12), (0.18, 0.10), (0.21, 0.115))]
    grid(b, bag, "Paper", lambda q: Vector((q.x - 0.1, q.y + 0.42, 0.01)), close=True)
    for k in range(5):
        b.lathe([(0, 0), (0.040, 0.006), (0.044, 0.022), (0.030, 0.040), (0, 0.045)], "Bread", loc=(0.05 + 0.05 * (k % 3), -0.45 + 0.055 * (k // 3), top + 0.155 + 0.012 * (k % 2)), rot=(20 * k, 15, 0), segs=9)
    for x, y, mat, lean in ((0.20, -0.77, "Mustard", 0), (0.275, -0.735, "Ketchup", 3)):
        b.lathe([(0, 0), (0.030, 0), (0.032, 0.01), (0.032, 0.13), (0.022, 0.15), (0.016, 0.152), (0.004, 0.19), (0, 0.19)], mat, loc=(x, y, top), rot=(lean, 0, 0), segs=12)
    # Lasse's own corner: the tin, the cake, and what it costs
    cx, cy = -0.46, -0.60
    b.box((0.30, 0.21, 0.004), (cx, cy, top + 0.004), "Steel", rot=(0, 0, 7), bevel=0.0)
    turn = Matrix.Translation((cx, cy, top + 0.006)) @ Matrix.Rotation(math.radians(7), 4, "Z")
    old = b.xform
    b.xform = turn
    for i in range(5):
        for j in range(3):
            if (i, j) in ((4, 0), (4, 1), (3, 0), (4, 2)):       # four have gone, and nobody has paid for the first
                continue
            b.box((0.052, 0.058, 0.030), (-0.112 + 0.056 * i, -0.062 + 0.062 * j, 0.016), "Cake", bevel=0.0)
            b.box((0.052, 0.058, 0.007), (-0.112 + 0.056 * i, -0.062 + 0.062 * j, 0.0345), "CakeTop", bevel=0.0)
            for k in range(3):
                b.box((0.010, 0.003, 0.001), (-0.125 + 0.056 * i + 0.011 * k, -0.07 + 0.062 * j + 0.012 * ((k * 2 + i) % 3), 0.0386), "Coconut", rot=(0, 0, 50 * k + 20 * i), bevel=0.0)
    b.xform = old
    tx, ty = -0.80, -0.80       # at the front, so that it does not hide the switch in the corner from whoever comes in
    b.box((0.26, 0.19, 0.085), (tx, ty, top + 0.0425), "TinGreen", rot=(0, 0, -6), bevel=0.006)
    tin = moving(m, "TinLid", (tx - 0.02, ty - 0.097, top + 0.086))       # it opens away from him
    tin.box((0.264, 0.194, 0.020), (tx, ty, top + 0.096), "TinGreen", rot=(0, 0, -6), bevel=0.005)
    tin.box((0.09, 0.012, 0.012), (tx, ty, top + 0.113), "Steel", rot=(0, 0, -6), bevel=0.0)
    tin.box((0.11, 0.05, 0.0012), (tx - 0.05, ty - 0.055, top + 0.1068), "MaskTape" if "MaskTape" in race_kit.COLOURS else "TapeMask", rot=(0, 0, -8), bevel=0.0)
    old = tin.xform
    tin.xform = Matrix.Translation((tx - 0.05, ty - 0.055, top + 0.1078)) @ Matrix.Rotation(math.radians(-8), 4, "Z")
    brush(tin, "LASSE", 0.022, lambda u, v: (u, v - 0.011, 0), "Ink", (0, 0, 1), wide=0.13, seed=2, piece=0.01)
    tin.xform = old
    # The price list: the side of a carton, on the pole by the opening. The coffee has gone up.
    old = b.xform
    b.xform = Matrix.Translation((1.21, -Y - 0.075, 1.36)) @ Matrix.Rotation(math.radians(3), 4, "Y") @ Matrix.Rotation(math.radians(-4), 4, "X")
    b.box((0.42, 0.005, 0.50), (0, 0, 0), "Card", bevel=0.0)
    on = lambda x, z: (lambda u, v: (x + u, -0.0032, z + v))  # noqa: E731
    for k, (what, cost) in enumerate((("KAFFE", "5"), ("KORV", "15"), ("KAKA", "10"), ("VARMT VATTEN", "0"))):
        size = 0.062 if k < 3 else 0.033
        brush(b, what, size, on(-0.185, 0.135 - 0.105 * k), "Ink", (0, -1, 0), wide=0.15, seed=k, align="LEFT", piece=size * 0.3)
        brush(b, cost, size, on(0.175, 0.135 - 0.105 * k), "Ink", (0, -1, 0), wide=0.15, seed=k + 9, align="RIGHT", piece=size * 0.3)
    face(b, [(0.115, -0.0045, 0.155), (0.19, -0.0045, 0.175), (0.19, -0.0045, 0.185), (0.115, -0.0045, 0.165)], "PenRed", (0, -1, 0))
    brush(b, "8", 0.055, on(0.187, 0.196), "PenRed", (0, -1, 0), wide=0.15, seed=4, align="RIGHT", piece=0.016)
    b.xform = old
    for z in (1.60, 1.10):
        b.box((0.06, 0.02, 0.018), (1.36, -Y - 0.05, z), "TapeSilver", rot=(0, 0, 0), bevel=0.0)
    # behind it: a crate to sit on, water, a box of rolls
    crate(b, (-1.00, 0.44, 0), 14)
    b.box((0.36, 0.26, 0.012), (-1.00, 0.44, 0.268), "PlushSand", rot=(0, 0, 11), bevel=0.0)
    b.box((0.23, 0.23, 0.34), (1.22, -0.18, 0.17), "PlasticWhite", rot=(0, 0, 8), bevel=0.03)
    b.cyl(0.028, 0.03, (1.25, -0.20, 0.34), "EnamelBlue", segs=10)
    b.box((0.50, 0.34, 0.30), (1.26, 0.26, 0.15), "Card", rot=(0, 0, 86), bevel=0.003)
    b.box((0.50, 0.06, 0.001), (1.26, 0.26, 0.3008), "TapeBrown", rot=(0, 0, 86), bevel=0.0)
    old = b.xform
    b.xform = Matrix.Translation((1.26, 0.26, 0.15)) @ Matrix.Rotation(math.radians(266), 4, "Z")
    brush(b, "LUNDINS", 0.07, lambda u, v: (u, -0.1712, v - 0.02), "BrushBlue", (0, -1, 0), wide=0.16, seed=1, piece=0.03)
    b.xform = old
    # the flap over the opening, held up by two sticks
    x0, x1 = -X + 0.30, X - 0.30
    hatch = moving(m, "Hatch", (0, -Y - 0.05, H - 0.06))
    rows = []
    for j in range(5):
        t = j / 4
        rows.append([(lerp(x0, x1, i / 12), -Y - 0.05 - 0.92 * t, H - 0.06 + 0.10 * t - 0.055 * math.sin(math.pi * t) * abs(math.sin(math.pi * i / 6)) - (0.03 if j == 4 and i % 2 else 0)) for i in range(13)])
    grid(hatch, rows, lambda j, i: "CanvasStripe" if i % 2 else "CanvasPlain", (0, 0, 1))
    for x in (x0 + 0.02, x1 - 0.02):
        bar(hatch, (x, -Y - 0.95, H + 0.02), (x + 0.02, -Y - 0.90, 0.0), 0.012, "SpruceGrey", 5)
    m.marker("SwitchSpot", (-1.13, -0.56, T + 0.0125), rot=(0, 0, 172))
    m.marker("CardSpot", (-0.20, -0.62, top), rot=(0, 0, 176))
    m.marker("CashSpot", (tx, ty, top + 0.09), rot=(0, 0, 0))
    m.marker("PowerSpot", (-1.00, -0.16, 0.0), rot=(0, 0, 75))
    m.marker("CableIn", (-1.22, Y + 0.10, 0.006), rot=(0, 0, 180))
    m.marker("CableUp_1", (-1.382, -0.24, 0.006), rot=(0, 0, 0))
    m.marker("CableUp_2", (-1.382, -0.27, T - 0.05), rot=(0, 0, 0))
    m.marker("StandLasse", (-0.35, 0.18, 0.0), rot=(0, 0, 0))
    m.marker("StandCustomer", (0.10, -1.75, 0.0), rot=(0, 0, 180))
    save(m, "race_kiosk")


# ------------------------------------------------------------------------ the big screen
@model
def race_horsebox():
    m = kit.Model("RaceHorsebox")
    b = m.root
    b.sharp = 32.0
    X, Y0, Y1, F, H = 0.83, -1.50, 1.42, 0.44, 2.22
    door = (0.40, 1.02, F, 1.95)        # y from, to, and z
    # The sides: green boards below, cream above, a rail between them. The front bends in.
    arch = lambda y: [(y + 0.36 * math.cos(math.radians(k)), 0.36 + 0.34 * math.sin(math.radians(k))) for k in (0, 30, 60, 90, 120, 150, 180)]  # noqa: E731
    for sx in (-1, 1):
        for z0, z1, mat, inside in ((F - 0.06, 1.34, "HoxGreen", "Ply"), (1.34, H - 0.13, "HoxCream", "HoxCream")):
            outline = [(Y0, z0), (Y1, z0), (Y1, z1), (Y0, z1)]
            cut = [] if sx < 0 else [[(door[0], max(z0, door[2]) if z0 < 1 else z0), (door[1], max(z0, door[2]) if z0 < 1 else z0), (door[1], min(z1, door[3])), (door[0], min(z1, door[3]))]]
            pieces = [outline]
            if cut:
                lo, hi = cut[0][0][1], cut[0][2][1]
                pieces = [[(Y0, z0), (door[0], z0), (door[0], z1), (Y0, z1)], [(door[1], z0), (Y1, z0), (Y1, z1), (door[1], z1)]]
                if hi < z1 - 0.01:
                    pieces.append([(door[0], hi), (door[1], hi), (door[1], z1), (door[0], z1)])
                if lo > z0 + 0.01:
                    pieces.append([(door[0], z0), (door[1], z0), (door[1], lo), (door[0], lo)])
            for piece in pieces:
                face(b, [(sx * X, y, z) for y, z in piece], mat, (sx, 0, 0))
                face(b, [(sx * (X - 0.03), y, z) for y, z in piece], inside, (-sx, 0, 0))
        for z in ((0.62, 0.86, 1.10) if sx < 0 else ()):
            b.box((0.006, Y1 - Y0 - 0.02, 0.012), (sx * (X + 0.002), (Y0 + Y1) / 2, z), "HoxGreen", bevel=0.0)
        spans = [(Y0, Y1)] if sx < 0 else [(Y0, door[0]), (door[1], Y1)]
        for y0, y1 in spans:
            b.box((0.020, y1 - y0, 0.050), (sx * (X + 0.008), (y0 + y1) / 2, 1.34), "Alu", bevel=0.004)
        b.box((0.055, 0.055, H - F - 0.05), (sx * (X - 0.02), Y0 + 0.02, (H + F) / 2 - 0.04), "Alu", bevel=0.006)
        # the wing over the two wheels
        for y in (-0.52, 0.20):
            wheel(b, (sx * (X + 0.13), y, 0.29), 0.29, 0.16, "RimWhite" if y < 0 or sx > 0 else "RimRust", out=sx)
        path = [(-0.94, 0.40), (-0.86, 0.60), (-0.66, 0.655), (0.34, 0.655), (0.54, 0.60), (0.62, 0.40)]
        grid(b, [[(sx * X, y, z) for y, z in path], [(sx * (X + 0.235), y, z) for y, z in path], [(sx * (X + 0.235), y, z - 0.035) for y, z in path]], "Black", lambda q: Vector((sx * 0.3, 0, 1)))
        b.box((0.012, 0.13, 0.10), (sx * (X + 0.02), Y0 + 0.10, 0.52), "LampRed", bevel=0.004)
        old = b.xform
        b.xform = Matrix.Translation((sx * (X + 0.003), -0.35 if sx < 0 else -0.62, 1.60)) @ Matrix.Rotation(math.radians(90 * sx), 4, "Z")
        b.text("HÄSTTRANSPORT", 0.13, (0, -0.002, 0), "HoxGreen", bold=True)
        b.xform = old
    # The nose, rounded, with a window that has been painted over from the inside since the horse did not like it.
    nose = [(-X, Y1), (-X + 0.05, Y1 + 0.16), (-X + 0.22, Y1 + 0.27), (0, Y1 + 0.31), (X - 0.22, Y1 + 0.27), (X - 0.05, Y1 + 0.16), (X, Y1)]
    for z0, z1, mat, inside in ((F - 0.06, 1.34, "HoxGreen", "Ply"), (1.34, H - 0.13, "HoxCream", "HoxCream")):
        grid(b, [[(x, y, z) for x, y in nose] for z in (z0, z1)], mat, (0, 1, 0))
        grid(b, [[(x * 0.96, y - 0.03, z) for x, y in nose] for z in (z0, z1)], inside, (0, -1, 0))
    b.box((0.86, 0.02, 0.34), (0, Y1 + 0.305, 1.68), "Black", bevel=0.01)
    b.box((0.80, 0.02, 0.28), (0, Y1 + 0.310, 1.68), "BandBrown", bevel=0.008)
    # the roof, of plastic, with ribs and what falls from birches
    rows = []
    for y, drop, inn in ((Y0 - 0.06, 0.03, 0.0), (Y0 + 0.05, 0.0, 0.0), (0.0, -0.012, 0.0), (Y1 - 0.02, 0.0, 0.0), (Y1 + 0.20, 0.06, 0.10), (Y1 + 0.33, 0.16, 0.26)):
        rows.append([(s * (X + 0.02 - inn) * w, y, H - drop + h) for s, w, h in ((-1, 1, -0.16), (-1, 0.97, -0.05), (-1, 0.80, 0.03), (-1, 0.35, 0.055), (1, 0.35, 0.055), (1, 0.80, 0.03), (1, 0.97, -0.05), (1, 1, -0.16))])
    grid(b, rows, lambda j, i: "Algae" if (i == 2 and j in (1, 2)) else "HoxCream", lambda q: Vector((q.x * 0.4, 0, 1)))
    grid(b, [[(x * 0.97, y, z - 0.025) for x, y, z in row] for row in rows], "HoxCream", lambda q: Vector((-q.x * 0.4, 0, -1)))
    face(b, [rows[0][i] for i in range(8)], "Dark", (0, 1, 0))
    for y in (-0.9, -0.1, 0.7):
        b.box((1.36, 0.045, 0.016), (0, y, H + 0.052), "HoxCream", bevel=0.005)
    # the floor: rubber, and straw that nobody swept out
    b.box((2 * X, Y1 - Y0 + 0.2, 0.06), (0, (Y0 + Y1) / 2 + 0.1, F - 0.03), "Undercoat", bevel=0.0)
    b.box((2 * X - 0.08, Y1 - Y0 + 0.08, 0.012), (0, (Y0 + Y1) / 2 + 0.05, F + 0.006), "Mat", bevel=0.0)
    rng = random.Random(9)
    straw = moving(m, "Straw", clean=True)
    for k in range(90):
        x, y = rng.uniform(-0.75, 0.75), rng.choice((rng.uniform(-1.45, -0.9), rng.uniform(-1.45, 1.4)))
        if abs(x) < 0.4 and rng.random() < 0.6:
            x = math.copysign(0.75 - abs(x) * 0.4, x)
        a, long = rng.uniform(0, 3.14), rng.uniform(0.07, 0.20)
        w = Vector((math.cos(a), math.sin(a), 0)) * long / 2
        o = Vector((-math.sin(a), math.cos(a), 0)) * 0.0022
        c, lift = Vector((x, y, F + 0.0145 + 0.0002 * k % 0.01)), Vector((0, 0, rng.uniform(0, 0.018)))
        face(straw, [c - w - o, c + w - o + lift, c + w + o + lift, c - w + o], rng.choice(("Straw", "StrawDark")), (0, 0, 1))
    # the ramp, down, with cleats and a mat that has come loose in a corner
    ramp = Matrix.Translation((0, Y0 - 0.01, F - 0.01)) @ Matrix.Rotation(math.radians(14.5), 4, "X")
    b.xform = ramp
    L = 1.68
    b.box((1.60, L, 0.045), (0, -L / 2, 0.0), "Ply", bevel=0.004)
    b.box((1.63, 0.045, 0.055), (0, -L + 0.01, 0.0), "Alu", bevel=0.004)
    for s in (-1, 1):
        b.box((0.035, L, 0.055), (s * 0.80, -L / 2, 0.0), "Alu", bevel=0.004)
    b.box((1.46, L - 0.10, 0.008), (0, -L / 2, 0.026), "Mat", bevel=0.0)
    for k in range(7):
        b.box((1.44, 0.035, 0.020), (0.004 * math.sin(k * 3), -0.18 - 0.215 * k, 0.038), "SpruceWet", rot=(0, 0, 0.5 * math.sin(k * 2)), bevel=0.0)
    b.xform = HOME
    for s in (-1, 1):       # gas springs, long tired
        bar(b, (s * 0.82, Y0 + 0.02, 1.30), (s * 0.82, Y0 - 0.55, 0.36), 0.012, "Black", 6)
        bar(b, (s * 0.82, Y0 - 0.28, 0.85), (s * 0.82, Y0 - 0.62, 0.30), 0.007, "Steel", 6)
    # the drawbar, a wheel under it, chocks
    for s in (-1, 1):
        bar(b, (s * 0.50, Y1 + 0.10, 0.38), (s * 0.04, Y1 + 1.20, 0.42), 0.030, "FrameGrey", 4)
    b.box((0.10, 0.30, 0.09), (0, Y1 + 1.28, 0.44), "SteelDark", bevel=0.012)
    bar(b, (0.10, Y1 + 0.98, 0.86), (0.10, Y1 + 0.98, 0.15), 0.022, "Steel")
    wheel(b, (0.10, Y1 + 0.98, 0.11), 0.11, 0.05, "SteelDark")
    for sx in (-1, 1):
        b.box((0.12, 0.20, 0.12), (sx * (X + 0.13), 0.20 + 0.36, 0.055), "SpruceGrey", rot=(35, 0, 8), bevel=0.0)
    # Somebody's name over the ring where the halter hangs.
    old = b.xform
    b.xform = Matrix.Translation((-X + 0.031, -1.22, 1.52)) @ Matrix.Rotation(math.radians(90), 4, "Z")
    b.box((0.26, 0.002, 0.060), (0, 0, 0), "TapeMask", rot=(0, 2, 0), bevel=0.0)
    brush(b, "VILMA", 0.034, lambda u, v: (u, -0.0018, v - 0.017), "Ink", (0, -1, 0), wide=0.14, seed=1, piece=0.012)
    b.lathe([(0.022, 0), (0.030, 0), (0.030, 0.006), (0.022, 0.006), (0.022, 0)], "Steel", loc=(0, -0.012, -0.075), rot=(90, 0, 0), segs=12)
    b.tube([(0, -0.012, -0.10), (-0.05, -0.016, -0.24), (0.03, -0.018, -0.36), (0.05, -0.016, -0.22), (0.005, -0.012, -0.10)], 0.009, "WoolRed", segs=5, step=0.05)
    b.xform = old
    # ---- the sheet, on a line with pegs
    y = -1.02
    line = sag((-X + 0.03, y, 1.99), (X - 0.03, y, 2.00), 0.012, 8)
    b.tube(line, 0.0035, "FlagWhite", segs=4, smooth=False)
    s = moving(m, "Sheet", (0, y, 1.985), clean=True)
    w, h, nx, nz = 1.46, 1.30, 16, 8
    for back in (0.0,):
        import bmesh
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        rows = []
        for j in range(nz + 1):
            v = j / nz
            row = []
            for i in range(nx + 1):
                u = i / nx
                hang = 0.016 * abs(math.sin(math.pi * u * 4)) * v ** 3
                row.append((tmp.verts.new(((u - 0.5) * w * (1 - 0.012 * math.sin(math.pi * v)), y + 0.012 * math.sin(u * 9 + v * 2) * (1.1 - v) + 0.006 * math.sin(v * 7), 1.985 - h * (1 - v) - hang + 0.004)), u, v))
            rows.append(row)
        for j in range(nz):
            for i in range(nx):
                q = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
                f = tmp.faces.new([p[0] for p in q])
                for loop, p in zip(f.loops, q):
                    loop[uv].uv = (p[1], p[2])
        s._merge(tmp, "RaceSheet", (0, 0, 0), (0, 0, 0))
    for k, x in enumerate((-0.71, -0.37, -0.01, 0.36, 0.70)):
        s.box((0.012, 0.020, 0.060), (x, y, 1.985), ("SpruceNew", "BrushBlue", "SpruceNew", "BrushRed", "SpruceNew")[k], rot=(0, 5 * math.sin(k * 2), 0), bevel=0.0)
    bar(s, (-0.72, y + 0.012, 1.985 - h + 0.015), (0.72, y + 0.012, 1.985 - h + 0.012), 0.012, "SpruceGrey", 5)      # a broomstick in the hem
    # ---- the projector on two crates, in front of it all the way in
    crate(b, (-0.10, 1.12, F + 0.012), 3, mat="EnamelBlue")
    crate(b, (-0.12, 1.14, F + 0.272), -4)
    z = F + 0.532
    b.box((0.44, 0.34, 0.018), (-0.10, 1.12, z + 0.009), "Ply", rot=(0, 0, 2), bevel=0.0)
    z += 0.018
    b.box((0.10, 0.07, 0.022), (-0.10, 1.01, z + 0.011), "BookPad" if "BookPad" in race_kit.COLOURS else "PenRed", bevel=0.0)       # what lifts its front
    old = b.xform
    b.xform = Matrix.Translation((-0.10, 1.11, z + 0.018)) @ Matrix.Rotation(math.radians(-5.5), 4, "X")
    b.box((0.31, 0.25, 0.085), (0, 0, 0.045), "CaseGrey", bevel=0.012)
    b.box((0.29, 0.004, 0.050), (0, -0.126, 0.045), "PlasticDark", bevel=0.0)
    b.lathe([(0.036, 0), (0.038, 0.030), (0.030, 0.032), (0.028, 0.012)], "PlasticDark", loc=(-0.08, -0.125, 0.045), rot=(90, 0, 0), segs=16)
    for k in range(8):
        b.box((0.002, 0.15, 0.040), (0.1555, 0.0, 0.045), "PlasticDark", bevel=0.0) if k == 0 else b.box((0.0024, 0.006, 0.042), (0.1560, -0.07 + 0.020 * k, 0.045), "CaseGrey", bevel=0.0)
    b.box((0.06, 0.035, 0.003), (0.08, 0.05, 0.088), "PlasticDark", bevel=0.0)
    b.text("synvida", 0.016, (-0.03, 0.02, 0.0882), "Ink", rot=(-90, 0, 0))
    lens_at = b.xform @ Vector((-0.08, -0.140, 0.045))
    lens = moving(m, "Lens", tuple(lens_at), clean=True)
    lens.xform = b.xform
    lens.lathe([(0, 0.006), (0.018, 0.004), (0.029, 0.0)], "LampClear", loc=(-0.08, -0.138, 0.045), rot=(90, 0, 0), segs=14, side="up")
    b.xform = old
    # ---- the side door, which stands open
    dd = moving(m, "DoorSide", (X, door[1], 0.0))
    mid, wide = (door[0] + door[1]) / 2, door[1] - door[0] - 0.012
    dd.box((0.030, wide, 1.34 - door[2]), (X - 0.013, mid, (1.34 + door[2]) / 2), "HoxGreen", bevel=0.004)
    dd.box((0.030, wide, door[3] - 1.34 - 0.006), (X - 0.013, mid, (1.34 + door[3]) / 2), "HoxCream", bevel=0.004)
    dd.box((0.036, wide, 0.050), (X - 0.011, mid, 1.34), "Alu", bevel=0.0)
    dd.box((0.030, 0.12, 0.030), (X + 0.016, door[0] + 0.09, 1.20), "Black", bevel=0.006)
    m.marker("ComputerSpot", (0.44, 1.21, F + 0.012), rot=(0, 0, -102))
    m.marker("ProjectorIn", (-0.02, 1.24, z + 0.05), rot=(0, 0, 180))
    m.marker("CableIn", (X + 0.02, 0.98, F + 0.022), rot=(0, 0, 90))
    m.marker("PowerSpot", (0.30, 0.62, F + 0.013), rot=(0, 0, 20))
    m.marker("StandScreen", (0.2, -4.6, 0.0), rot=(0, 0, 180))
    m.marker("StandSideDoor", (X + 0.62, 0.70, 0.0), rot=(0, 0, 90))
    save(m, "race_horsebox")


# ------------------------------------------------------------------------ the finish line
def foot_of_iron(b, seed):
    """A rim filled with concrete, with a pipe in it. Micke has made eleven of these for the club."""
    b.lathe([(0.0, 0.115), (0.150, 0.118), (0.165, 0.150), (0.178, 0.165), (0.190, 0.160), (0.190, 0.135), (0.165, 0.115), (0.160, 0.055), (0.188, 0.030), (0.192, 0.004), (0.178, 0.0)], "Rust", loc=(0, 0, 0), segs=20)
    b.lathe([(0.0, 0.121), (0.152, 0.121)], "PrimerGrey", segs=14, side="up")
    rng = random.Random(seed)
    for k in range(4):
        a = math.tau * k / 4 + rng.uniform(-0.2, 0.2)
        b.box((0.085, 0.008, 0.085), (0.058 * math.cos(a), 0.058 * math.sin(a), 0.15), "SteelDark", rot=(0, 0, math.degrees(a)), bevel=0.0)


def painted_pole(b, high, seed):
    """Red and white by hand. No two of the bands are as wide as each other."""
    rng = random.Random(seed)
    z, k = 0.12, 0
    while z < high:
        step = min(rng.uniform(0.17, 0.25), high - z)
        rows = []
        for t, off in ((0, 1), (1, 1)):
            rows.append([(0.024 * math.cos(math.tau * i / 10), 0.024 * math.sin(math.tau * i / 10), z + step * t + (0.006 * math.sin(i * 2 + z * 9) if 0 < z + step * t < high - 0.01 else 0)) for i in range(10)])
        grid(b, rows, "PoleRed" if k % 2 else "PaintedWood", lambda q: Vector((q.x, q.y, 0)), close=True)
        z += step
        k += 1
    b.lathe([(0.024, high), (0.022, high + 0.006), (0, high + 0.008)], "Black", segs=10, side="up")


def eye_box(b, m, lit):
    """A round eye in a housing of cast metal, on a clamp. It looks along -Y."""
    z = 0.50
    b.box((0.052, 0.075, 0.050), (0, 0.0, z), "SteelDark", bevel=0.005)
    b.box((0.10, 0.14, 0.12), (0, -0.085, z), "CaseGreen", bevel=0.012, segs=2)
    b.lathe([(0.030, 0), (0.044, 0), (0.048, 0.075), (0.043, 0.075), (0.036, 0.01)], "Black", loc=(0, -0.150, z), rot=(90, 0, 0), segs=16)
    b.box((0.13, 0.17, 0.008), (0, -0.115, z + 0.068), "Zinc", rot=(6, 0, 0), bevel=0.0)       # a bit of tin against the rain
    eye = moving(m, "Eye", (0, -0.155, z))
    eye.lathe([(0, 0.004), (0.026, 0.002), (0.036, 0)], "LampClear" if lit else "LampRed", loc=(0, -0.158, z), rot=(90, 0, 0), segs=14, side="up")
    m.marker("Beam", (0, -0.23, z))
    # the lead goes down the pole under four turns of tape
    b.tube([(0.02, -0.03, z - 0.055), (0.030, -0.012, z - 0.12), (0.029, 0.0, 0.30), (0.030, 0.004, 0.17), (0.10, 0.05, 0.126), (0.19, 0.09, 0.15), (0.235, 0.11, 0.06), (0.30, 0.13, 0.006)], 0.0045, "Black", segs=5, step=0.05)
    for zz in (0.38, 0.26):
        b.cyl(0.0265, 0.035, (0, 0, zz), "TapeSilver", segs=10)
    m.marker("LeadOut", (0.30, 0.13, 0.006), rot=(0, 0, 90))


@model
def race_finish_a():
    m = kit.Model("RaceFinishA")
    b = m.root
    foot_of_iron(b, 1)
    painted_pole(b, 2.62, 4)
    eye_box(b, m, True)
    # The arm for the start lamp: a piece of bed frame, welded. The lamp faces along the track, to +X.
    bar(b, (0, 0.03, 2.46), (0, -0.70, 2.46), 0.014, "Rust", 4)
    bar(b, (0, -0.02, 2.12), (0, -0.33, 2.45), 0.011, "Rust", 4)
    for y in (-0.70 + 0.03, -0.70 + 0.60):
        b.tube([(0, y, 2.446), (0.0, y, 2.425), (0.012, y, 2.412), (0.020, y, 2.425)], 0.0035, "Steel", segs=5, smooth=False)
    m.marker("LampHang", (0.006, -0.385, 2.412 - 0.406), rot=(0, 0, 90))
    # and for those who do not see the lamp: the word, on a board
    old = b.xform
    b.xform = Matrix.Translation((0.03, -0.36, 1.66)) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Rotation(math.radians(1.5), 4, "Y")
    b.box((0.62, 0.016, 0.28), (0, 0, 0), "SpruceNew", bevel=0.002)
    b.box((0.60, 0.004, 0.25), (0.0, -0.0085, 0), "PaintedWood", bevel=0.0)
    brush(b, "MÅL", 0.165, lambda u, v: (u, -0.0110, v - 0.085), "BrushBlack", (0, -1, 0), wide=0.20, seed=8, piece=0.04, runs=1)
    # on the back it was written later, when somebody had asked
    brush(b, "MÅL", 0.130, lambda u, v: (-u - 0.03, 0.0090, v - 0.060), "BrushBlack", (0, 1, 0), wide=0.17, seed=3, piece=0.04)
    b.xform = old
    for y in (-0.10, -0.62):
        bar(b, (0.022, y, 1.80), (0.004, y, 2.45), 0.003, "Steel", 4)
    save(m, "race_finish_a")


@model
def race_finish_b():
    m = kit.Model("RaceFinishB")
    b = m.root
    foot_of_iron(b, 2)
    painted_pole(b, 2.30, 7)
    eye_box(b, m, False)
    # the flag that Bengan's sister sewed out of two sheets, and one square is too long
    f = moving(m, "Flag", (0, 0, 2.22), clean=True)
    nx, nz, w, h = 8, 6, 0.80, 0.60
    pts = [[(0.026 + w * i / nx * (0.97 - 0.05 * j / nz), 0.055 * math.sin(i * 0.95 + j * 0.35) * (i / nx), 2.22 - h * j / nz - 0.12 * (i / nx) ** 1.6) for i in range(nx + 1)] for j in range(nz + 1)]
    grid(f, pts, lambda j, i: "FlagBlack" if (i + j) % 2 else "FlagWhite", (0, -1, 0))
    grid(f, [[(x, y + 0.0012, z) for x, y, z in row] for row in pts], lambda j, i: "FlagBlack" if (i + j) % 2 else "FlagWhite", (0, 1, 0))
    for z in (2.19, 1.92, 1.65):
        b.lathe([(0.026, 0), (0.030, 0.006), (0.026, 0.012)], "TapeBlack", loc=(0, 0, z), segs=8)
    save(m, "race_finish_b")


@model
def race_time_box():
    m = kit.Model("RaceTimeBox")
    b = m.root
    b.sharp = 30.0
    # The bench is knocked together from what lay by the hut: 50 by 100 and boards, with a bit of roof.
    W, D, T = 1.06, 0.50, 0.80
    for sx in (-1, 1):
        for sy in (-1, 1):
            high = T - 0.02 if sy < 0 else 2.06
            b.box((0.045, 0.070, high), (sx * (W / 2 - 0.05), sy * (D / 2 - 0.05), high / 2), "SpruceGrey" if sx + sy else "Spruce", rot=(0, 0.6 * sx, 0), bevel=0.003)
        b.box((0.022, D - 0.03, 0.095), (sx * (W / 2 - 0.018), 0, T - 0.075), "Spruce", bevel=0.002)
        b.box((0.022, D - 0.03, 0.095), (sx * (W / 2 - 0.018), 0, 0.22), "SpruceGrey", rot=(2 * sx, 0, 0), bevel=0.002)
        bar(b, (sx * (W / 2 - 0.05), D / 2 - 0.05, 1.52), (sx * (W / 2 - 0.05), -D / 2 - 0.06, 2.00), 0.016, "SpruceGrey", 4)
    for k in range(4):
        b.box((W + 0.03 * math.sin(k * 5), 0.118, 0.022), (0.006 * math.cos(k * 3), -D / 2 + 0.065 + 0.124 * k, T - 0.011), ("Spruce", "SpruceNew", "Spruce", "SpruceGrey")[k], rot=(0, 0, 0.3 * math.sin(k * 4)), bevel=0.002)
    b.box((W - 0.12, 0.022, 0.095), (0, D / 2 - 0.02, 0.62), "SpruceGrey", rot=(0, 1.2, 0), bevel=0.002)
    # corrugated plastic over it, high enough to stand under, with a stone so that it stays
    n = 28
    rows = [[(lerp(-W / 2 - 0.10, W / 2 + 0.10, i / n), y, z + 0.010 * math.cos(math.pi * i)) for i in range(n + 1)] for y, z in ((D / 2 + 0.12, 2.110), (-D / 2 - 0.16, 2.010))]
    grid(b, rows, "GuardGrey" if "GuardGrey" in race_kit.COLOURS else "PlasticWhite", (0, 0, 1))
    grid(b, [[(x, y, z - 0.003) for x, y, z in row] for row in rows], "Plastic", (0, 0, -1))
    b.lathe([(0, 0), (0.07, 0.0), (0.095, 0.035), (0.075, 0.075), (0, 0.09)], "PrimerGrey", loc=(-0.31, 0.16, 2.106), rot=(7, 0, 0), segs=7, scale=(1, 0.75, 1))
    # ---- the box: Målvakt TM-2, from the days when a ski club had one
    x, y = -0.235, 0.02
    old = b.xform
    b.xform = Matrix.Translation((x, y, T)) @ Matrix.Rotation(math.radians(3), 4, "Z")
    w, d, h = 0.36, 0.27, 0.115
    for fx in (-1, 1):
        for fy in (-1, 1):
            b.cyl(0.012, 0.010, (fx * (w / 2 - 0.03), fy * (d / 2 - 0.03), 0), "Rubber", segs=8)
    base = Matrix(b.xform)
    b.xform = base @ Matrix.Translation((0, 0, 0.010))
    profile = [(-d / 2, 0.0), (d / 2, 0.0), (d / 2, h), (0.02, h), (-d / 2, 0.052)]
    for sx in (-1, 1):
        face(b, [(sx * w / 2, yy, zz) for yy, zz in profile], "CaseGreen", (sx, 0, 0))
    for (ya, za), (yb, zb), mat, out in ((profile[0], profile[1], "CaseGreen", (0, 0, -1)), (profile[1], profile[2], "CaseGreen", (0, 1, 0)), (profile[2], profile[3], "CaseGreen", (0, 0, 1)), (profile[3], profile[4], "CaseGrey", (0, -0.4, 1)), (profile[4], profile[0], "CaseGreen", (0, -1, 0))):
        face(b, [(-w / 2, ya, za), (w / 2, ya, za), (w / 2, yb, zb), (-w / 2, yb, zb)], mat, out)
    for sx in (-1, 1):
        b.box((0.012, d + 0.008, 0.012), (sx * (w / 2 + 0.001), 0, 0.006), "Black", bevel=0.0)
    # the sloping face, drawn flat and laid on it
    slope = math.atan2(h - 0.052, d / 2 + 0.02)
    panel = b.xform @ Matrix.Translation((0, (-d / 2 + 0.02) / 2, (h + 0.052) / 2)) @ Matrix.Rotation(slope - math.pi / 2, 4, "X")
    b.xform = panel
    b.box((0.200, 0.004, 0.066), (-0.062, -0.001, 0.022), "Black", bevel=0.0)
    digits = moving(m, "Digits", clean=True)
    digits.xform = panel
    digits.pivot = (0, 0, 0)
    digits.quad(0.186, 0.052, (-0.062, -0.0036, 0.022), "GlassLcd")
    m.marker("DigitsAt", (-0.062, -0.0046, 0.022), xform=panel)
    b.text("målvakt", 0.017, (0.105, -0.0012, 0.044), "BrushBlack", bold=True)
    b.text("tm-2", 0.012, (0.142, -0.0012, 0.026), "BrushBlack")
    for k, (bx, mat) in enumerate(((-0.140, "CoffeeRed"), (-0.095, "PlasticDark"), (-0.050, "PlasticDark"), (-0.005, "PlasticDark"))):
        b.box((0.026, 0.010, 0.018), (bx, -0.004, -0.045), mat, bevel=0.003)
    for name, lx, mat in (("LampClear", 0.075, "LedGreen"), ("LampBroken", 0.115, "LedRed")):
        lamp = moving(m, name, tuple(panel @ Vector((lx, -0.004, -0.008))))
        lamp.xform = panel
        lamp.lathe([(0.006, 0), (0.006, 0.006), (0.003, 0.010), (0, 0.010)], mat, loc=(lx, -0.001, -0.008), rot=(90, 0, 0), segs=8)
        b.text("fri" if name == "LampClear" else "bruten", 0.010, (lx, -0.0012, -0.026), "BrushBlack")
    b.xform = base @ Matrix.Translation((0, 0, 0.010))
    # the slot on its top, and a yard of paper with this morning's trials on it
    b.box((0.085, 0.014, 0.003), (0.085, 0.045, h + 0.001), "Dark", bevel=0.0)
    strip = moving(m, "Strip", tuple(b.xform @ Vector((0.085, 0.045, h))), clean=True)
    strip.xform = b.xform
    curl = [(0.045, h), (0.043, h + 0.05), (0.032, h + 0.095), (0.008, h + 0.115), (-0.030, h + 0.100), (-0.055, h + 0.055)]
    grid(strip, [[(0.085 + s * 0.029, yy, zz) for s in (-1, 1)] for yy, zz in curl], "Paper", (0, -1, 0.3))
    grid(strip, [[(0.085 + s * 0.029, yy + 0.0006, zz - 0.0006) for s in (-1, 1)] for yy, zz in curl], "PaperOld", (0, 1, -0.3))
    for k in range(5):
        t = 0.2 + k * 0.17
        i = min(int(t * 5), 4)
        f = t * 5 - i
        yy, zz = lerp(curl[i][0], curl[i + 1][0], f), lerp(curl[i][1], curl[i + 1][1], f)
        way = Vector((0, curl[i + 1][0] - curl[i][0], curl[i + 1][1] - curl[i][1])).normalized() * 0.0022
        out = Vector((1, 0, 0)).cross(way).normalized() * 0.0007
        out = out if out.y < 0 or out.z > 0 else -out
        c = Vector((0.085, yy, zz)) + out
        face(strip, [c + Vector((-0.020, 0, 0)) - way, c + Vector((0.018 - 0.006 * (k % 2), 0, 0)) - way, c + Vector((0.018 - 0.006 * (k % 2), 0, 0)) + way, c + Vector((-0.020, 0, 0)) + way], "Ink", (0, -1, 0.3))
    m.marker("Paper", tuple(b.xform @ Vector((0.085, -0.02, h + 0.10))))
    # the back, where the cables are. The socket was put in later, by somebody with a file.
    turned = b.xform @ Matrix.Translation((0, d / 2, 0)) @ Matrix.Rotation(math.pi, 4, "Z")
    b.xform = turned
    b.box((0.050, 0.006, 0.040), (0.10, -0.003, 0.055), "Zinc", bevel=0.0)
    b.box((0.020, 0.014, 0.019), (0.10, -0.012, 0.052), "Black", bevel=0.0)
    kit.rj45_socket(m, b, 1, 0.10, 0.052, -0.0195, False, lamp_z=0.052 + 0.0128)
    kit_words(b, "NÄT", 0.010, (0.10, -0.0195, 0.0925), "PrintLightInk" if "PrintLightInk" in race_kit.COLOURS else "Paper")
    for name, bx in (("SENSOR", 0.02), ("12 V", -0.06)):
        b.lathe([(0.0, 0.012), (0.004, 0.012), (0.004, 0.004), (0.011, 0.012), (0.013, 0.0)], "Steel", loc=(bx, 0, 0.048), rot=(90, 0, 0), segs=12)
        kit_words(b, name, 0.010, (bx, -0.0008, 0.073), "Paper")
    m.marker("Cable_Sensor", tuple(turned @ Vector((0.02, -0.012, 0.048))), rot=(0, 0, 183))
    m.marker("Cable_Power", tuple(turned @ Vector((-0.06, -0.012, 0.048))), rot=(0, 0, 183))
    b.xform = old
    # a car battery under it, and a pencil on a string
    b.box((0.24, 0.17, 0.19), (-0.30, 0.05, 0.095), "PlasticDark", rot=(0, 0, 6), bevel=0.006)
    for dx, mat in ((-0.08, "BrushRed"), (0.08, "SteelDark")):
        b.cyl(0.010, 0.018, (-0.30 + dx, 0.05 + dx * 0.1, 0.19), "Steel", segs=8)
        b.tube([(-0.30 + dx, 0.05 + dx * 0.1, 0.205), (-0.29 + dx * 0.7, 0.12, 0.34), (-0.22 + dx * 0.2, 0.20, 0.60), (-0.18 + dx * 0.1, 0.215, T + 0.02), (-0.178 + dx * 0.04, 0.200, T + 0.055), (-0.177, 0.170, T + 0.058)], 0.0032, mat, segs=5, step=0.05)
    b.tube([(-0.50, -D / 2 + 0.02, T - 0.03), (-0.49, -D / 2 - 0.02, T - 0.16), (-0.48, -D / 2 - 0.015, T - 0.24)], 0.0015, "FlagWhite", segs=4, step=0.05)
    b.box((0.007, 0.007, 0.12), (-0.478, -D / 2 - 0.014, T - 0.30), "BrushYellow", rot=(3, 5, 0), bevel=0.0)
    m.marker("SwitchSpot", (0.29, 0.02, T), rot=(0, 0, -6))
    m.marker("StandReader", (-0.1, -0.85, 0), rot=(0, 0, 180))
    save(m, "race_time_box")


# ------------------------------------------------------------------------ what is carried
@model
def race_drum():
    m = kit.Model("RaceDrum")
    b = m.root
    axle, half, R = 0.205, 0.120, 0.178
    # two bent tubes, a crossbar with a handle, and feet that go down in the mud
    for sx in (-1, 1):
        x = sx * (half + 0.030)
        b.tube([(x, -0.165, 0.012), (x, -0.135, 0.055), (x, -0.030, 0.395), (x, 0.030, 0.395), (x, 0.135, 0.055), (x, 0.165, 0.012)], 0.0095, "Orange2", segs=7, smooth=False)
        b.box((0.006, 0.075, 0.050), (x - sx * 0.004, 0, axle), "OrangeDark", bevel=0.0)
        bar(b, (x, -0.083, axle), (x, 0.083, axle), 0.0075, "Orange2", 6)
    for y in (-0.150, 0.150):
        bar(b, (-half - 0.030, y, 0.030), (half + 0.030, y, 0.030), 0.0085, "Orange2", 6)
    bar(b, (-half - 0.030, 0, 0.392), (half + 0.030, 0, 0.392), 0.0095, "Orange2", 7)
    b.tube([(-0.062, 0, 0.392), (0.062, 0, 0.392)], 0.0165, "Rubber", segs=9, smooth=False)
    bar(b, (-half - 0.048, 0, axle), (half + 0.050, 0, axle), 0.007, "Steel", 7)
    reel = moving(m, "Reel", (0, 0, axle))
    reel.sharp = 35
    for sx in (-1, 1):
        at = sx * (half + 0.004)
        turn = (0, 90, 0)
        reel.lathe([(0.012, -0.006), (R, -0.006), (R + 0.002, 0.0), (R, 0.006), (0.012, 0.006), (0.012, -0.006)], "Ply", loc=(at, 0, axle), rot=turn, segs=26)
        for k in range(2):      # holes to see how much is left, and to put the end through
            a = math.pi * k
            for face_x in (-1, 1):
                c = (at + face_x * 0.0066, 0.118 * math.cos(a), axle + 0.118 * math.sin(a))
                face(reel, [(c[0], c[1] + 0.017 * math.cos(q), c[2] + 0.017 * math.sin(q)) for q in [math.tau * i / 9 for i in range(9)]], "Dark", (face_x, 0, 0))
    reel.lathe([(0.050, -half), (0.050, half)], "Card", loc=(0, 0, axle), rot=(0, 90, 0), segs=16)
    # the crank, on the right side
    x = half + 0.043
    reel.box((0.006, 0.022, 0.150), (x, 0, axle + 0.060), "Steel", bevel=0.0)
    reel.cyl(0.013, 0.075, (x, 0, axle + 0.124), "Black", rot=(0, 90, 0), segs=9, bevel=0.004)
    # what is printed on the side: who made the cable, and what the player needs to know
    old = reel.xform
    for sx in (-1, 1):
        reel.xform = Matrix.Translation((sx * (half + 0.0108), 0, axle)) @ Matrix.Rotation(math.radians(90 * sx), 4, "Z")
        reel.text("KOPPARBO", 0.030, (0, -0.0004, 0.070), "KopOrange" if "KopOrange" in race_kit.COLOURS else "OrangeDark", bold=True)
        reel.text("ute 100 m", 0.026, (0, -0.0004, -0.080), "Ink")
        reel.text("cat5e", 0.017, (0, -0.0004, -0.112), "Ink")
    reel.xform = old
    cable = moving(m, "Cable", (0, 0, axle), under=reel, clean=True)
    cable.sharp = 60
    n, full = 13, 0.150
    prof = [(0.046, -half + 0.0025), (full * 0.985, -half + 0.0025)]
    for k in range(n):
        x0 = -half + 0.0025 + (2 * half - 0.005) * k / n
        w = (2 * half - 0.005) / n
        lump = full + 0.0022 * math.sin(k * 2.7) + 0.0014 * math.sin(k * 5.1)
        prof += [(lump - 0.0050, x0 + 0.0001), (lump - 0.0008, x0 + w * 0.25), (lump, x0 + w * 0.5), (lump - 0.0008, x0 + w * 0.75)]
    prof += [(full * 0.985, half - 0.0025), (0.046, half - 0.0025)]
    cable.lathe(prof, "CableBlackLight", loc=(0, 0, axle), rot=(0, 90, 0), segs=20)
    m.marker("Handle", (0, 0, 0.392))
    m.marker("Cable_Out", (0.0, -0.150, 0.055))
    m.marker("Label", (half + 0.012, 0, axle), rot=(0, 0, 90))
    save(m, "race_drum")


@model
def race_plank():
    m = kit.Model("RacePlank")
    b = m.root
    b.sharp = 30
    L = 3.60
    for k, (x, wide, mat, turn, off) in enumerate(((-0.128, 0.225, "Spruce", 0.25, 0.0), (0.118, 0.215, "SpruceGrey", -0.35, 0.07))):
        # A plank that has lain across a sawhorse for a year is not straight.
        rows, n = [], 9
        for j in range(n + 1):
            t = j / n
            y = lerp(-L / 2, L / 2, t) + off
            z = 0.045 + 0.018 * (4 * t * (1 - t)) * (1 if k else 0.6)
            dx = math.radians(turn) * y
            rows.append([(x + dx - wide / 2, y, z), (x + dx - wide / 2, y, z + 0.050), (x + dx + wide / 2, y, z + 0.050), (x + dx + wide / 2, y, z)])
        grid(b, rows, mat, lambda q, x=x: Vector((q.x - x if abs(q.x - x) > 0.09 else 0, 0, 1 if q.z > 0.082 else -1)) if abs(q.x - x) < 0.095 else Vector((q.x - x, 0, 0)), close=True)
        for row, way in ((rows[0], -1), (rows[-1], 1)):
            face(b, row, "BoardEnd", (0, way, 0))
        for j in (2, 5, 7):     # nails, and where a knot fell out
            c = Vector(rows[j][1]) + Vector((wide * (0.3 + 0.1 * j % 0.5), 0.05, 0.0006))
            face(b, [c + Vector((0.008 * math.cos(q), 0.008 * math.sin(q), 0)) for q in [math.tau * i / 6 for i in range(6)]], "SteelDark" if j != 5 else "Dark", (0, 0, 1))
    for y, turn in ((-1.45, 2), (0.05, -3), (1.50, 1)):
        b.box((0.52, 0.095, 0.045), (0, y, 0.0225 + 0.012 * (abs(y) < 0.5)), "SpruceNew", rot=(0, 0, turn), bevel=0.002)
    # his mark, in red chalk as at the saw, and the year that he says once
    brush(b, "ROLF", 0.12, lambda u, v: (-0.128 + v - 0.06, -1.18 - u, 0.1056 + 0.0002), "PenRed", (0, 0, 1), wide=0.14, seed=6, piece=0.04)
    for y in (-0.80, 0.85):     # two staples of bent fence wire, which hold a cable to the edge
        b.tube([(-0.252, y, 0.103), (-0.272, y, 0.118), (-0.286, y, 0.096), (-0.272, y, 0.078), (-0.25, y, 0.080)], 0.0025, "Steel", segs=5, smooth=False)
    m.marker("Cable_A", (-0.268, -L / 2 - 0.05, 0.095), rot=(0, 0, 0))
    m.marker("Cable_B", (-0.268, L / 2 + 0.05, 0.095), rot=(0, 0, 180))
    save(m, "race_plank")


@model
def race_ramp():
    m = kit.Model("RaceRamp")
    b = m.root
    b.sharp = 30
    # Two wedges with a hand's breadth between them, each of six boards on four pieces cut askew.
    wide, run_, high, slot = 3.0, 0.62, 0.115, 0.055
    lean = math.atan2(high, run_)
    for s in (-1, 1):
        for k in range(6):
            y0 = slot + (run_ / 6) * k
            z = high - (k + 0.5) * high / 6
            b.box((wide + 0.05 * math.sin(k * 3 + s), run_ / 6 + 0.001, 0.028), (0.02 * math.cos(k * 5 + s), s * (y0 + run_ / 12), z + 0.004), ("Spruce", "SpruceGrey", "SpruceNew", "SpruceWet")[(k * 3 + s) % 4], rot=(-s * math.degrees(lean), 0, 0.25 * math.sin(k * 7 + s)), bevel=0.002)
        for x in (-1.42, -0.55, 0.40, 1.42):
            face(b, [(x, s * slot, 0), (x, s * (slot + run_), 0), (x, s * slot, high - 0.02)], "SpruceNew", (x, 0, 0))
            face(b, [(x - 0.045 * (1 if x > 0 else -1), s * slot, 0), (x - 0.045 * (1 if x > 0 else -1), s * (slot + run_), 0), (x - 0.045 * (1 if x > 0 else -1), s * slot, high - 0.02)], "SpruceNew", (-x, 0, 0))
        b.box((wide, 0.020, high - 0.012), (0, s * (slot + 0.008), (high - 0.012) / 2), "Spruce", bevel=0.0)
    b.box((0.34, 0.010, 0.020), (1.20, -slot - run_ + 0.10, 0.052), "TapeSilver", rot=(10, 0, 1), bevel=0.0)
    m.marker("Cable_A", (-wide / 2 - 0.10, 0, 0.006), rot=(0, 0, -90))
    m.marker("Cable_B", (wide / 2 + 0.10, 0, 0.006), rot=(0, 0, 90))
    m.marker("Cable_C", (0, 0, 0.006))
    save(m, "race_ramp")


@model
def race_megaphone():
    m = kit.Model("RaceMegaphone")
    b = m.root
    b.sharp = 35
    z = 0.090
    front = (90, 0, 0)
    b.lathe([(0.020, -0.045), (0.034, -0.040), (0.038, 0.0), (0.043, 0.040), (0.060, 0.100), (0.086, 0.150), (0.108, 0.178), (0.113, 0.180), (0.113, 0.186), (0.105, 0.184), (0.080, 0.150), (0.052, 0.098), (0.030, 0.045), (0, 0.045)], "PlasticWhite", loc=(0, 0, z), rot=front, segs=22)
    b.lathe([(0.1135, 0.176), (0.1165, 0.180), (0.1165, 0.187), (0.110, 0.189)], "Orange2", loc=(0, 0, z), rot=front, segs=22)
    b.lathe([(0, 0.050), (0.018, 0.055), (0.020, 0.090), (0.012, 0.105), (0, 0.106)], "PlasticWhite", loc=(0, 0, z), rot=front, segs=12)
    b.lathe([(0.0, -0.075), (0.028, -0.072), (0.034, -0.060), (0.034, -0.040), (0, -0.038)], "Orange2", loc=(0, 0, z), rot=front, segs=16)
    b.cyl(0.024, 0.0012, (0, 0.0752, z), "Dark", rot=(-90, 0, 0), segs=12)
    b.box((0.030, 0.036, 0.115), (0, 0.004, 0.0), "Orange2", rot=(-10, 0, 0), bevel=0.008, segs=2)
    b.box((0.012, 0.012, 0.030), (0, -0.018, 0.030), "Black", rot=(-10, 0, 0), bevel=0.003)
    b.tube([(0, 0.060, z + 0.020), (0, 0.085, 0.02), (0.02, 0.080, -0.10), (0.035, 0.030, -0.145), (0.012, 0.018, -0.060)], 0.004, "Black", segs=5, step=0.04)
    # The swimming hall has been looking for it since last summer.
    for k in range(6):
        a0, a1 = math.radians(-34 + 11.4 * k), math.radians(-34 + 11.4 * (k + 1))
        ring = lambda a, y, r: (r * math.sin(a), -y, z + r * math.cos(a))  # noqa: E731
        face(b, [ring(a0, 0.055, 0.0485), ring(a1, 0.055, 0.0485), ring(a1, 0.090, 0.0590), ring(a0, 0.090, 0.0590)], "TapeMask", (0, 0, 1))
    brush(b, "SIMHALLEN", 0.0105, lambda u, v: ((0.0545 + v * 0.3) * math.sin(u / 0.055), -0.067 - v, z + (0.0530 + v * 0.3) * math.cos(u / 0.055) + 0.0010), "Ink", (0, 0, 1), wide=0.14, seed=2, piece=0.004)
    m.marker("Mouth", (0, 0.078, z), rot=(0, 0, 180))
    save(m, "race_megaphone")


@model
def race_bits():
    m = kit.Model("RaceBits")
    crate(m.root, (0, 0, 0), 0)
    m.root.name = "Crate"
    can = moving(m, "Can")
    can.box((0.34, 0.16, 0.44), (0, 0, 0.22), "CaseGreen", bevel=0.02, segs=2)
    can.box((0.002, 0.20, 0.03), (0, 0, 0.22), "CaseGreen", bevel=0.0)
    for s in (-1, 1):
        for a in (34, -34):
            can.box((0.30, 0.004, 0.018), (0, s * 0.0815, 0.21), "CaseGreen", rot=(0, a, 0), bevel=0.0)
    can.tube([(-0.09, 0, 0.44), (-0.08, 0, 0.478), (0.05, 0, 0.478), (0.06, 0, 0.44)], 0.011, "CaseGreen", segs=6, smooth=False)
    can.cyl(0.024, 0.05, (0.125, 0, 0.425), "Black", rot=(0, 20, 0), segs=10)
    can.box((0.12, 0.002, 0.045), (0.05, -0.083, 0.33), "TapeMask", rot=(0, 3, 0), bevel=0.0)
    brush(can, "DIESEL", 0.022, lambda u, v: (0.05 + u, -0.0845, 0.319 + v), "Ink", (0, -1, 0), wide=0.14, seed=1, piece=0.01)
    chair = moving(m, "Chair")
    for s in (-1, 1):
        x = s * 0.25
        bar(chair, (x, -0.24, 0.012), (x, 0.22, 0.44), 0.010, "Alu", 6)
        bar(chair, (x, 0.25, 0.012), (x, -0.22, 0.42), 0.010, "Alu", 6)
        bar(chair, (x, 0.16, 0.38), (x, 0.32, 0.86), 0.010, "Alu", 6)
        bar(chair, (x, 0.24, 0.62), (x, -0.22, 0.62), 0.010, "Alu", 6)
        bar(chair, (x, -0.21, 0.62), (x, -0.21, 0.42), 0.009, "Alu", 6)
        chair.box((0.035, 0.36, 0.014), (x, -0.02, 0.638), "SpruceGrey", bevel=0.004)
    for y in (-0.24, 0.25):
        bar(chair, (-0.25, y, 0.014), (0.25, y, 0.014), 0.009, "Alu", 6)
    seat = [[(x, y, z - 0.035 * math.cos(x * 6.2)) for x in (-0.25, -0.12, 0, 0.12, 0.25)] for y, z in ((-0.22, 0.43), (-0.02, 0.405), (0.17, 0.40))]
    back = [[(x, y + 0.03 * math.cos(x * 6.2), z) for x in (-0.25, -0.12, 0, 0.12, 0.25)] for y, z in ((0.19, 0.50), (0.25, 0.68), (0.31, 0.85))]
    for rows, out in ((seat, (0, 0, 1)), (back, (0, -1, 0.3))):
        colour = lambda j, i: "CurtainOrange" if i % 2 else "PlushRust"  # noqa: E731
        grid(chair, rows, colour, out)
        o = Vector(out).normalized() * 0.003
        grid(chair, [[tuple(Vector(p) - o) for p in row] for row in rows], colour, -o)
    save(m, "race_bits")


if __name__ == "__main__":
    run(MODELS)
