"""Jocke's car trailer, the one the generator came on. Exports one model.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_trailer.py

trailer.glb   A single-axle box trailer from the late 1980s, 2.00 x 1.14 m inside, 1.58 m over
              the wheels, 3.18 m with the drawbar. The tailgate is at the front of the model (-Y)
              and the coupling points to +Y. It stands level on its nose wheel, not hitched to
              anything. Origin on the ground, in the middle of the load floor.
              Objects: Trailer, Tailgate (hinged at its lower edge), Plank_1, Plank_2 (what the
              generator rolls down, made lying as they do on the way here: flat, beside it),
              Straps (over the generator), StrapsLoose (rolled up in the front corner).
              Markers: Load (where the generator stands, already turned: its wheels toward the
              tailgate), Tailgate_Pivot, RampTop, RampFoot, Ramp_1, Ramp_2 (where the planks
              lie when they are out).

He looks after what matters: tyres, bearings, lights. The rest is as it has become. One board is
new, one mudguard has met a gatepost, and the left latch of the tailgate is a piece of rope.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "TrailerBoards": ("#776F61", 0.0, 0.88, 0.0, 1.0),
    "TrailerBoardsWet": ("#574F43", 0.0, 0.80, 0.0, 1.0),
    "TrailerBoardNew": ("#98805A", 0.0, 0.78, 0.0, 1.0),
    "DoorZinc": ("#8B8F8E", 0.7, 0.5, 0.0, 1.0),
    "GenFrame": ("#232524", 0.2, 0.5, 0.0, 1.0),
    "GenRust": ("#573524", 0.1, 0.9, 0.0, 1.0),
    "TrailerMud": ("#5E5444", 0.0, 0.95, 0.0, 1.0),
    "TrailerRope": ("#4F6B7A", 0.0, 0.9, 0.0, 1.0),
    "TrailerLampRed": ("#7A1C16", 0.0, 0.25, 0.0, 1.0),
    "TrailerLampAmber": ("#B5641C", 0.0, 0.25, 0.0, 1.0),
    "TrailerRetroRed": ("#A3231B", 0.0, 0.3, 0.0, 1.0),
    "TrailerRetroWhite": ("#D5D3C8", 0.0, 0.4, 0.0, 1.0),
    "TrailerRetroAmber": ("#C4731E", 0.0, 0.3, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)
MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "materials"))

FLOOR = 0.500           # top of the load floor
HX, HY = 0.570, 1.000   # half the inside
WALL = 0.350
AXLE_Y, WHEEL_X, WHEEL_R = -0.090, 0.712, 0.285
LOAD_Y = -0.140


def write_materials():
    """What throws light back where it came from: reflectors and the number plate."""
    for name, back in (("TrailerRetroRed", 9.0), ("TrailerRetroWhite", 2.2), ("TrailerRetroAmber", 7.0)):
        colour, _metallic, rough, _emission, _alpha = kit.MATERIALS[name]
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                               '[ext_resource type="Shader" path="res://game/materials/shaders/retro.gdshader" id="1"]', "",
                               "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")',
                               "shader_parameter/albedo = Color(%.4f, %.4f, %.4f, 1)" % rgb,
                               "shader_parameter/roughness = %r" % rough, "shader_parameter/back = %r" % back]) + "\n")


    for name, grain, knots in (("TrailerBoards", "#4C453A", 0.9), ("TrailerBoardsWet", "#353028", 0.8), ("TrailerBoardNew", "#6E5736", 0.5)):
        colour, _metallic, rough, _emission, _alpha = kit.MATERIALS[name]
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/wood.gdshader" id="1"]', "", "[resource]",
                 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
        for key, value in (("base", colour), ("grain", grain)):
            lines.append("shader_parameter/%s = Color(%.4f, %.4f, %.4f, 1)" % ((key,) + tuple(int(value[i:i + 2], 16) / 255.0 for i in (1, 3, 5))))
        lines += ["shader_parameter/roughness = %r" % rough, "shader_parameter/knots = %r" % knots]
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


def beam(part, a, b, w, h, mat, bevel=0.003):
    """A straight steel bar from a to b, w across and h high."""
    a, b = Vector(a), Vector(b)
    y = (b - a).normalized()
    x = y.cross(Vector((0, 0, 1)))
    x = Vector((1, 0, 0)) if x.length < 1e-4 else x.normalized()
    z = x.cross(y)
    old = part.xform
    part.xform = old @ Matrix.Translation((a + b) / 2) @ Matrix((x, y, z)).transposed().to_4x4()
    part.box((w, (b - a).length, h), (0, 0, 0), mat, bevel=bevel)
    part.xform = old


def make():
    m = kit.Model("Trailer")
    g = m.root
    rng = m.rng

    # --- Frame: two long beams, cross bars, a drawbar with a V, all hot-dip galvanised once.
    for x in (-0.40, 0.40):
        g.box((0.045, 2.02, 0.080), (x, 0, FLOOR - 0.060), "DoorZinc", bevel=0.004)
    for y in (-0.985, -0.45, 0.30, 0.985):
        g.box((1.16, 0.045, 0.050), (0, y, FLOOR - 0.043), "DoorZinc", bevel=0.003)
    beam(g, (0, 0.28, 0.395), (0, 2.02, 0.405), 0.060, 0.060, "DoorZinc")
    for sx in (-1, 1):
        beam(g, (sx * 0.40, 0.90, 0.395), (sx * 0.035, 1.62, 0.400), 0.045, 0.060, "DoorZinc")
    # Coupling: a pressed head with its handle, greasy inside.
    g.box((0.075, 0.200, 0.060), (0, 2.045, 0.448), "GenFrame", bevel=0.014, segs=2)
    g.cyl(0.043, 0.060, (0, 2.130, 0.405), "GenFrame", segs=18, bevel=0.010)
    g.box((0.034, 0.170, 0.018), (0, 2.020, 0.498), "FaluRed", rot=(12, 0, 0), bevel=0.005)
    g.cyl(0.030, 0.004, (0, 2.130, 0.4035), "PortCavity", segs=16)
    # The lead for the lights, wound twice round the drawbar, with its plug.
    g.tube([(0.034, 1.10, 0.385), (0.045, 1.35, 0.375), (0.050, 1.60, 0.40), (0.0, 1.66, 0.445), (-0.045, 1.70, 0.40), (0.0, 1.73, 0.360),
            (0.046, 1.76, 0.40), (0.0, 1.80, 0.444), (-0.045, 1.84, 0.41), (-0.052, 1.88, 0.33), (-0.050, 1.89, 0.27)], 0.0055, "RubberBlack", segs=8, step=0.03)
    g.cyl(0.021, 0.060, (-0.050, 1.89, 0.212), "BlackPlastic", segs=14, bevel=0.004)
    # Nose wheel in its clamp, wound down.
    g.cyl(0.024, 0.520, (0.075, 1.500, 0.235), "DoorZinc", segs=14)
    g.box((0.060, 0.050, 0.070), (0.055, 1.500, 0.405), "GenFrame", bevel=0.006)
    g.tube([(0.075, 1.500, 0.755), (0.075, 1.500, 0.785), (0.120, 1.460, 0.790), (0.120, 1.460, 0.850)], 0.007, "DoorZinc", segs=8, smooth=False)
    for dx in (-0.032, 0.032):
        g.box((0.005, 0.036, 0.190), (0.075 + dx, 1.500 - 0.012, 0.165), "DoorZinc", rot=(8, 0, 0), bevel=0.001)
    g.box((0.070, 0.040, 0.006), (0.075, 1.500, 0.250), "DoorZinc", bevel=0.001)
    g.lathe([(0, -0.020), (0.060, -0.020), (0.080, -0.024), (0.095, -0.018), (0.095, 0.018), (0.080, 0.024), (0.060, 0.020), (0, 0.020)], "RubberBlack",
            loc=(0.075, 1.475, 0.095), rot=(0, 90, 0), segs=22)

    # --- Axle, wheels, mudguards.
    g.cyl(0.030, 1.26, (-0.63, AXLE_Y, WHEEL_R), "GenFrame", rot=(0, 90, 0), segs=12)
    for sx in (-1, 1):
        beam(g, (sx * 0.42, AXLE_Y + 0.30, 0.41), (sx * 0.42, AXLE_Y, WHEEL_R + 0.01), 0.050, 0.060, "GenFrame")
        turned = (0, 90 * sx, 0)
        g.lathe([(0.178, -0.058), (0.196, -0.070), (0.240, -0.078), (WHEEL_R - 0.014, -0.070), (WHEEL_R, -0.056), (WHEEL_R, 0.056),
                 (WHEEL_R - 0.014, 0.070), (0.240, 0.078), (0.196, 0.070), (0.178, 0.058)], "TyreRubber", loc=(sx * WHEEL_X, AXLE_Y, WHEEL_R), rot=turned, segs=36)
        for ring in (-0.022, 0.022):   # two grooves are what is seen of the tread
            g.lathe([(WHEEL_R + 0.0006, ring - 0.004), (WHEEL_R + 0.0006, ring + 0.004)], "PortCavity", loc=(sx * WHEEL_X, AXLE_Y, WHEEL_R), rot=turned, segs=36)
        g.lathe([(0, 0.020), (0.052, 0.020), (0.070, 0.036), (0.120, 0.030), (0.150, 0.012), (0.164, 0.030), (0.176, 0.054), (0.184, 0.058), (0.180, 0.040), (0.180, -0.05)],
                "RimSteel" if sx > 0 else "GenRust", loc=(sx * WHEEL_X, AXLE_Y, WHEEL_R), rot=turned, segs=28)
        g.cyl(0.030, 0.030, (sx * (WHEEL_X + 0.018), AXLE_Y, WHEEL_R), "GenFrame", rot=turned, segs=16, bevel=0.006)
        for i in range(4):
            a = math.radians(45 + 90 * i + 8 * sx)
            g.cyl(0.010, 0.014, (sx * (WHEEL_X + 0.032), AXLE_Y + 0.050 * math.cos(a), WHEEL_R + 0.050 * math.sin(a)), "ScrewZinc", rot=turned, segs=6)
        # Mudguard: bent sheet in seven flats. The one on his right has met a gatepost.
        r = WHEEL_R + 0.052
        last = None
        for i in range(8):
            a = math.radians(6 + 24 * i)
            dent = -0.030 if sx < 0 and i == 5 else 0.0
            point = (AXLE_Y + (r + dent) * math.cos(a), WHEEL_R + (r + dent) * math.sin(a))
            if last is not None:
                x0, x1 = sx * 0.612, sx * 0.795
                tuck = 0.022 * sx if sx < 0 and i in (5, 6) else 0.0
                y0, z0, y1, z1 = *last, *point
                quad = [(x0, y0, z0), (x1 - tuck, y0, z0), (x1 - tuck, y1, z1), (x0, y1, z1)]
                under = [(q[0], q[1] + (AXLE_Y - q[1]) * 0.008, q[2] + (WHEEL_R - q[2]) * 0.008) for q in quad]
                # the corners run the other way round on the other side
                g.poly(quad if sx > 0 else quad[::-1], "TrailerMud" if i >= 6 else "DoorZinc")
                g.poly(under[::-1] if sx > 0 else under, "TrailerMud")
                lip = [(x1 - tuck, y0, z0), (x1 - tuck, y0 + (AXLE_Y - y0) * 0.06, z0 + (WHEEL_R - z0) * 0.06),
                       (x1 - tuck, y1 + (AXLE_Y - y1) * 0.06, z1 + (WHEEL_R - z1) * 0.06), (x1 - tuck, y1, z1)]
                g.poly(lip, "GenRust" if sx < 0 and i == 5 else "DoorZinc")
                g.poly(lip[::-1], "GenRust" if sx < 0 and i == 5 else "DoorZinc")
            last = point
        for dy in (-0.24, 0.24):
            g.box((0.120, 0.030, 0.006), (sx * 0.640, AXLE_Y + dy, WHEEL_R + 0.236), "DoorZinc", bevel=0.001)

    # --- Floor and sides. Boards of three widths, grey from standing out, one of them new.
    for i in range(8):
        w = 0.1425
        g.box((w - 0.004, 2.0, 0.018), (-HX + w * (i + 0.5), 0, FLOOR - 0.009 - 0.0015 * (i % 3 == 1)), "TrailerBoardsWet", bevel=0.002)
    heights = ((0.000, 0.118), (0.121, 0.116), (0.240, 0.110))
    for sx in (-1, 1):
        for n, (z, h) in enumerate(heights):
            new = sx > 0 and n == 1
            g.box((0.022, 2.03, h), (sx * (HX + 0.012), 0.0, FLOOR + z + h / 2), "TrailerBoardNew" if new else ("TrailerBoardsWet" if n == 0 else "TrailerBoards"),
                  rot=(0.12 * (n - 1), 0, 0), bevel=0.003)
        for y in (-0.93, -0.02, 0.93):
            g.box((0.006, 0.045, 0.440), (sx * (HX + 0.026), y, FLOOR + 0.130), "DoorZinc", bevel=0.001)
            for z, h in heights:
                for dz in (-0.028, 0.028):
                    g.cyl(0.0075, 0.005, (sx * (HX + 0.029), y, FLOOR + z + h / 2 + dz), "ScrewZinc", rot=(0, 90 * sx, 0), segs=8)
        g.box((0.034, 2.03, 0.012), (sx * (HX + 0.012), 0, FLOOR + WALL + 0.004), "DoorZinc", bevel=0.002)   # steel along the top edge
        for y in (LOAD_Y - 0.20, LOAD_Y + 0.22, 0.80):     # lashing eyes, bolted through the floor
            g.lathe([(0.014, -0.0035), (0.0175, 0.0), (0.014, 0.0035), (0.0105, 0.0), (0.014, -0.0035)], "ScrewZinc", loc=(sx * 0.535, y, FLOOR + 0.017), rot=(90, 0, 0), segs=14)
            g.box((0.030, 0.045, 0.004), (sx * 0.535, y, FLOOR + 0.002), "ScrewZinc", bevel=0.001)
    for n, (z, h) in enumerate(heights):
        g.box((1.14, 0.022, h), (0, HY + 0.012, FLOOR + z + h / 2), "TrailerBoards" if n else "TrailerBoardsWet", bevel=0.003)
    g.box((1.17, 0.034, 0.012), (0, HY + 0.012, FLOOR + WALL + 0.004), "DoorZinc", bevel=0.002)
    for sx in (-1, 1):
        g.box((0.045, 0.006, 0.440), (sx * 0.40, HY + 0.026, FLOOR + 0.130), "DoorZinc", bevel=0.001)
        g.box((0.060, 0.050, 0.350), (sx * (HX + 0.012), HY + 0.008, FLOOR + 0.175), "DoorZinc", bevel=0.003)
        g.box((0.050, 0.036, 0.350), (sx * (HX + 0.014), -HY + 0.004, FLOOR + 0.175), "DoorZinc", bevel=0.003)
        g.cyl(0.026, 0.006, (sx * 0.50, HY + 0.023, FLOOR + 0.060), "TrailerRetroWhite", rot=(-90, 0, 0), segs=18)   # white to the front
        for y in (-0.62, 0.52):         # amber along the sides
            g.box((0.006, 0.080, 0.032), (sx * (HX + 0.026), y, FLOOR + 0.058), "BlackPlastic", bevel=0.002)
            g.box((0.004, 0.072, 0.025), (sx * (HX + 0.030), y, FLOOR + 0.058), "TrailerRetroAmber", bevel=0.001)
    # Rust: where stones hit the front beam, and at the welds of the drawbar.
    for x, w in ((-0.31, 0.090), (0.12, 0.050), (0.44, 0.120)):
        g.box((w, 0.0010, 0.020 + 0.010 * rng.random()), (x, HY + 0.0083, FLOOR - 0.050), "GenRust", bevel=0.0)
    for y in (0.34, 1.585):
        g.box((0.0625, 0.050, 0.0625), (0, y, 0.397), "GenRust", bevel=0.003)
    # Last year's leaves and gravel along the front wall.
    for i in range(9):
        g.box((rng.uniform(0.025, 0.055), rng.uniform(0.02, 0.04), 0.0025), (rng.uniform(-0.52, 0.10), HY - rng.uniform(0.02, 0.09), FLOOR + 0.002 + 0.001 * i),
              "GenRust" if i % 3 else "TrailerMud", rot=(rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(0, 180)), bevel=0.0)

    # --- The back: a beam with lights on it, outside the tailgate, and the number.
    for sx in (-1, 1):
        g.box((0.190, 0.030, 0.050), (sx * 0.690, -HY - 0.004, FLOOR - 0.043), "DoorZinc", bevel=0.003)
        g.box((0.180, 0.044, 0.096), (sx * 0.690, -HY - 0.040, FLOOR - 0.040), "BlackPlastic", bevel=0.006)
        for k, (mat, w) in enumerate((("TrailerLampAmber", 0.052), ("TrailerLampRed", 0.062), ("TrailerLampRed", 0.050))):
            x = sx * (0.690 + (0.056 - 0.058 * k))
            g.box((w - 0.006, 0.014, 0.082), (x, -HY - 0.066, FLOOR - 0.040), mat, bevel=0.004, segs=2)
        # The triangles that say it is a trailer, points up.
        t = [(-0.075, 0.0), (0.075, 0.0), (0.0, 0.130)]
        frame = [(x * 1.13, z * 1.13 - 0.0065) for x, z in t]
        cx, cy, cz = sx * 0.690, -HY - 0.046, FLOOR - 0.245
        g.poly([(cx + x, cy, cz + z) for x, z in frame], "BlackPlastic")
        g.poly([(cx + x, cy + 0.004, cz + z) for x, z in reversed(frame)], "BlackPlastic")
        inner = [(x * 0.52, z * 0.52 + 0.021) for x, z in t]
        for i in range(3):
            j = (i + 1) % 3
            g.poly([(cx + t[i][0], cy - 0.002, cz + t[i][1]), (cx + t[j][0], cy - 0.002, cz + t[j][1]), (cx + inner[j][0], cy - 0.002, cz + inner[j][1]),
                    (cx + inner[i][0], cy - 0.002, cz + inner[i][1])], "TrailerRetroRed")
        g.box((0.020, 0.004, 0.060), (cx, cy + 0.006, cz + 0.140), "DoorZinc", bevel=0.0)
    # The plate hangs under the beam to the left, a little bent, on the bracket somebody made.
    px, pz = -0.235, FLOOR - 0.150
    g.xform = Matrix.Translation((px, -HY - 0.022, pz)) @ kit._matrix((0, 0, 0), (-6, 1.4, 0))
    g.box((0.430, 0.003, 0.100), (0, 0.003, 0), "DoorZinc", bevel=0.0)
    g.box((0.420, 0.002, 0.092), (0, 0, 0), "TrailerRetroWhite", bevel=0.0)
    g.text("KXB 417", 0.086, (0, -0.0016, 0), "PrintDark", bold=True)
    g.xform = Matrix.Identity(4)
    for x in (-0.36, -0.11):
        g.box((0.020, 0.004, 0.070), (x, -HY - 0.012, FLOOR - 0.092), "DoorZinc", bevel=0.0)

    # --- Tailgate, hinged at the floor. Shut here.
    hinge = Vector((0, -HY - 0.014, FLOOR - 0.004))
    gate = m.part("Tailgate")
    for n, (z, h) in enumerate(heights):
        gate.box((1.086, 0.022, h), (0, -HY - 0.008, FLOOR + z + h / 2 + 0.002), "TrailerBoards" if n != 1 else "TrailerBoardsWet", bevel=0.003)
    gate.box((1.090, 0.032, 0.012), (0, -HY - 0.008, FLOOR + WALL + 0.004), "DoorZinc", bevel=0.002)
    for x in (-0.42, 0.42):
        gate.box((0.045, 0.006, 0.335), (x, -HY - 0.022, FLOOR + 0.176), "DoorZinc", bevel=0.001)
        gate.cyl(0.010, 0.060, (x - 0.030, hinge.y - 0.008, hinge.z), "ScrewZinc", rot=(0, 90, 0), segs=10)
        for z, h in heights:
            gate.cyl(0.0075, 0.005, (x, -HY - 0.025, FLOOR + z + h / 2), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # One latch as delivered. On the other side he drilled a hole and tied a knot.
    gate.box((0.030, 0.014, 0.090), (0.505, -HY - 0.026, FLOOR + 0.270), "ScrewZinc", bevel=0.003)
    gate.box((0.060, 0.010, 0.018), (0.518, -HY - 0.036, FLOOR + 0.285), "FaluRed", bevel=0.003)
    gate.tube([(-0.490, -HY - 0.020, FLOOR + 0.290), (-0.500, -HY - 0.034, FLOOR + 0.286), (-0.520, -HY - 0.036, FLOOR + 0.262), (-0.510, -HY - 0.030, FLOOR + 0.215), (-0.516, -HY - 0.027, FLOOR + 0.160)],
              0.0055, "TrailerRope", segs=7, step=0.012)
    gate.box((0.026, 0.022, 0.022), (-0.498, -HY - 0.034, FLOOR + 0.288), "TrailerRope", rot=(0, 30, 0), bevel=0.007)
    g.tube([(-0.604, -HY - 0.010, FLOOR + 0.300), (-0.600, -HY - 0.026, FLOOR + 0.292), (-0.584, -HY - 0.022, FLOOR + 0.240), (-0.592, -HY - 0.020, FLOOR + 0.170)], 0.0055, "TrailerRope", segs=7, step=0.012)
    m.marker("Tailgate_Pivot", tuple(hinge))

    # --- Two planks from a scaffold. They lie along the generator on the way.
    length, thick = 1.560, 0.036
    drop = math.asin((FLOOR + 0.006) / length)
    for n, sx in ((1, -1), (2, 1)):
        plank = m.part("Plank_%d" % n)
        cx, cy = sx * 0.450, 0.110 - 0.050 * n
        plank.box((0.205, length, thick), (cx, cy, FLOOR + thick / 2 + 0.001), "TrailerBoardsWet" if n == 1 else "TrailerBoards", bevel=0.004)
        for y in (-0.62, -0.47, -0.32, -0.17, -0.02, 0.13, 0.28, 0.43, 0.58):    # battens, so that boots and wheels hold
            plank.box((0.190 - 0.010 * rng.random(), 0.024, 0.009), (cx, cy + y + rng.uniform(-0.012, 0.012), FLOOR + thick + 0.005), "GenRust" if y > 0.5 else "TrailerBoardNew",
                      rot=(0, 0, rng.uniform(-2.5, 2.5)), bevel=0.001)
        plank.box((0.150, 0.090, 0.004), (cx, cy + length / 2 - 0.030, FLOOR + thick + 0.003), "DoorZinc", bevel=0.001)
        m.marker("Plank_Pivot_%d" % n, (cx, cy + length / 2, FLOOR + 0.001))
        # out: the upper end on the edge of the floor, the lower on the ground
        m.marker("Ramp_%d" % n, (sx * 0.280, -HY + 0.030, FLOOR + 0.002), rot=(math.degrees(drop), 0, 0))
    m.marker("RampTop", (0, -HY + 0.030, FLOOR + 0.040))
    m.marker("RampFoot", (0, -HY + 0.030 - math.cos(drop) * length, 0.0))

    # --- Straps: over the top of the generator's frame, down to the eyes in the floor.
    top = FLOOR + 0.627
    straps = m.part("Straps", weighted=False)
    for n, dy in enumerate((-0.200, 0.220)):
        y = LOAD_Y + dy
        for sx in (-1, 1):
            a, b = Vector((sx * 0.252, y, top)), Vector((sx * 0.533, y, FLOOR + 0.030))
            along = (b - a).normalized()
            side = Vector((0, 1, 0)) * 0.0175
            out = side.normalized().cross(along) * 0.0012
            for face in (1, -1):
                quad = [a - side + out * face, a + side + out * face, b + side + out * face, b - side + out * face]
                straps.poly(quad if face > 0 else quad[::-1], "StrapWeb")
            straps.box((0.030, 0.040, 0.010), tuple(b + Vector((0, 0, 0.004))), "ScrewZinc", rot=(0, math.degrees(math.atan2(along.x, along.z)) + 90, 0), bevel=0.003)
        straps.box((0.508, 0.035, 0.0024), (0, y, top + 0.0006), "StrapWeb", bevel=0.0)
        # the ratchet, and the end that is left over, tied in once
        k = -1 if n == 0 else 1
        a, b = Vector((k * 0.252, y, top)), Vector((k * 0.533, y, FLOOR + 0.030))
        mid = a.lerp(b, 0.42)
        lean = math.degrees(math.atan2((b - a).x, -(b - a).z))
        straps.box((0.026, 0.050, 0.110), tuple(mid + Vector((k * 0.012, 0, 0))), "DoorZinc", rot=(0, -lean, 0), bevel=0.004)
        straps.box((0.012, 0.058, 0.060), tuple(mid + Vector((k * 0.030, 0, 0.028))), "GenFrame", rot=(0, -lean + 10 * k, 0), bevel=0.003)
        end = a.lerp(b, 0.60) + Vector((k * 0.010, 0, 0))
        straps.box((0.003, 0.034, 0.210), (end.x + k * 0.030, y + 0.010, end.z - 0.060), "StrapWeb", rot=(5, -4 * k, 0), bevel=0.0)
    loose = m.part("StrapsLoose", weighted=False)
    for x, y, r, lift, tilt in ((0.300, 0.880, 0.062, 0.0, 0), (0.395, 0.780, 0.055, 0.002, 4)):
        loose.xform = Matrix.Translation((x, y, FLOOR + lift)) @ kit._matrix((0, 0, 0), (tilt, 0, 30 * tilt))
        for i in range(5):
            rr = r - i * 0.010
            loose.lathe([(rr, 0.0), (rr, 0.035), (rr - 0.006, 0.0345 - 0.002 * (i % 2)), (rr - 0.006, 0.0), (rr, 0.0)], "StrapWeb", segs=20)
        loose.box((0.110, 0.050, 0.026), (r + 0.040, 0.010, 0.013), "DoorZinc", rot=(0, 0, 12), bevel=0.004)
        loose.box((0.090, 0.003, 0.034), (0.030, -r - 0.004, 0.018), "StrapWeb", rot=(0, 0, 8), bevel=0.0)
    m.marker("Load", (0, LOAD_Y, FLOOR), rot=(0, 0, -90))

    every = [v.co for p in m.parts for v in p.bm.verts]
    print("TRAILER x=%.3f..%.3f y=%.3f..%.3f z=%.4f..%.3f ramp foot y=%.3f slope %.1f deg" % (
        min(v.x for v in every), max(v.x for v in every), min(v.y for v in every), max(v.y for v in every), min(v.z for v in every), max(v.z for v in every),
        -HY + 0.030 - math.cos(drop) * length, math.degrees(drop)))
    m.export(os.path.join(OUT, "trailer.glb"))


write_materials()
make()
