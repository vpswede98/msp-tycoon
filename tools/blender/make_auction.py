"""The rooms of Dygnsdata AB in Gävle, on the Saturday when everything in them has a number on it: the house itself.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_auction.py
ONLY=auction_window,auction_lamp does only those. Also writes the materials to game/materials.

Things fixed to the house are in the room's own coordinates (x right, y up, z toward the yard), as in
tools/godot/build_auction.gd: main room x -4.6..4.6, z -3.5..3.5, height 2.7; the little room with the rack behind the
partition x 4.60..4.72, to x 7.72 and z -3.5..-1.1. Doors have their origin at the bottom and face -Y.

The house is from 1978: stained pine round the windows, a trunking of ivory plastic under them, tiles in a white grid.
What stands in it is in make_auction_things.py, the yard and the street in make_outside_auction.py, and the five lots of
the evening in make_auction_lots.py.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import make_sawmill as saw  # noqa: E402
from make_clinic import at, lever, ribbon, scuffs, upright  # noqa: E402
from mathutils import Matrix  # noqa: E402

OUT = kit.out_dir(sys.argv)
ONLY = [n for n in os.environ.get("ONLY", "").split(",") if n]
kit.TEXT_STEPS = 2
HOME = Matrix.Identity(4)
X0, X1, Z0, Z1, HIGH = -4.6, 4.6, -3.5, 3.5, 2.7
SX0, SX1, SZ1 = 4.72, 7.72, -1.1                   # the little room; its north wall is the same wall
DOOR_Z0, DOOR_Z1, DOOR_TOP = -2.80, -1.95, 2.05    # the hole in the partition
WIN_X0, WIN_Y0, WIN_Y1 = -3.9, 0.85, 2.10
UNITS = (1.2, 1.2, 0.6, 1.2, 1.2, 1.2, 0.6)

OWN = {
    "AucStain": ("#4A3222", 0.0, 0.55, "wood", {"grain": "#2E1D12", "varnish": 0.5}),
    "AucSill": ("#A9A79C", 0.0, 0.42, "surface", {"dust": 0.35, "speckle": 0.12}),
    "AucTrunk": ("#C6C0A9", 0.0, 0.48, "surface", {"dust": 0.25, "rough_var": 0.2}),
    "AucSkirt": ("#5B4636", 0.0, 0.5, "surface", {"dust": 0.3, "rough_var": 0.3}),
    "AucBirch": ("#BFA47A", 0.0, 0.40, "wood", {"grain": "#A3865A", "varnish": 0.5}),
    "AucGrey": ("#A4A69F", 0.0, 0.60, "surface", {"dust": 0.10, "speckle": 0.08, "rough_var": 0.35}),
    "AucEdge": ("#3A3B3B", 0.0, 0.55, "surface", {"dust": 0.15}),
    "AucLeg": ("#6F7475", 0.25, 0.42, "surface", {"dust": 0.25, "rough_var": 0.25}),
    "AucChipEdge": ("#A98C60", 0.0, 0.95, "surface", {"dust": 0.0, "speckle": 0.7}),
    "AucDoor": ("#8B6440", 0.0, 0.62, "wood", {"grain": "#6A4728", "varnish": 0.25}),
    "AucDoorCore": ("#A28661", 0.0, 0.9, "surface", {"speckle": 0.6, "dust": 0.05}),
    "AucSteel": ("#6E7B76", 0.0, 0.66, "surface", {"dust": 0.25, "rough_var": 0.25}),
    "AucSteelEdge": ("#59645F", 0.0, 0.68, "surface", {"dust": 0.2}),
    "AucGalv": ("#8E9291", 0.7, 0.5, "surface", {"dust": 0.25, "rough_var": 0.35}),
    "AucCloth": ("#3D5257", 0.0, 0.95, "surface", {"dust": 0.10, "speckle": 0.35, "grain_depth": 0.0002, "grain_scale": 800.0}),
    "AucClothSun": ("#5C6B6A", 0.0, 0.95, "surface", {"dust": 0.15, "speckle": 0.35, "grain_depth": 0.0002, "grain_scale": 800.0}),
    "AucDark": ("#26282A", 0.0, 0.52, "surface", {"dust": 0.35, "grain_depth": 0.00005}),
    "AucPhone": ("#2D3033", 0.0, 0.45, "surface", {"dust": 0.45, "grain_depth": 0.00004}),
    "AucBoard": ("#D9DAD4", 0.0, 0.18, "surface", {"dust": 0.05, "rough_var": 0.15}),
    "AucGhostInk": ("#C2C8CC", 0.0, 0.25, "surface", {"dust": 0.0}),
    "AucLineTape": ("#25282B", 0.0, 0.5, "surface", {"dust": 0.0}),
    "AucSticker": ("#D3AE2E", 0.0, 0.62, "surface", {"dust": 0.0, "rough_var": 0.05}),
    "AucKitchen": ("#D2D0C5", 0.0, 0.66, "surface", {"dust": 0.12, "rough_var": 0.3}),
    "AucWorktop": ("#6D7671", 0.0, 0.38, "surface", {"dust": 0.15, "speckle": 0.35}),
    "AucFridge": ("#CDCCC4", 0.0, 0.32, "surface", {"dust": 0.10, "grain_depth": 0.00005, "grain_scale": 500.0}),
    "AucSafe": ("#3E4A47", 0.0, 0.50, "surface", {"dust": 0.25, "grain_depth": 0.0001, "grain_scale": 420.0}),
    "AucRack": ("#1E2224", 0.35, 0.48, "surface", {"dust": 0.55}),
    "AucSlat": ("#B9B09A", 0.0, 0.9, "surface", {"dust": 0.10, "speckle": 0.15, "grain_depth": 0.0001, "grain_scale": 900.0}),
    "AucPallet": ("#8F7F67", 0.0, 0.92, "wood", {"grain": "#5F5241", "knots": 0.6}),
    "AucPalletNew": ("#AF9468", 0.0, 0.85, "wood", {"grain": "#8A6F47", "knots": 0.5}),
    "AucFoldTop": ("#B4B3AB", 0.0, 0.5, "surface", {"dust": 0.15, "grain_depth": 0.00012, "grain_scale": 300.0}),
    "AucWaste": ("#4C5A68", 0.0, 0.5, "surface", {"dust": 0.3}),
    "AucBinder": ("#2F4A6A", 0.0, 0.6, "surface", {"dust": 0.15, "speckle": 0.1}),
    "AucBinderRed": ("#7C2F2A", 0.0, 0.6, "surface", {"dust": 0.15, "speckle": 0.1}),
    "AucBark": ("#6B5A45", 0.0, 0.95, "surface", {"dust": 0.1, "speckle": 0.6, "grain_depth": 0.001, "grain_scale": 90.0}),
    "AucYucca": ("#54683F", 0.0, 0.55, "surface", {"dust": 0.45}),
    "AucYuccaDry": ("#9C8455", 0.0, 0.85, "surface", {"dust": 0.2}),
    "AucInsul": ("#4A4B48", 0.0, 0.95, "surface", {"dust": 0.6}),
    "AucLampBox": ("#DCDCD4", 0.0, 0.92, "surface", {"dust": 0.10}),
    "AucRaster": ("#B4B7B7", 0.0, 0.80, "surface", {"dust": 0.20}),
    "AucPlenum": ("#5B5A55", 0.0, 0.95, "surface", {"dust": 0.7, "speckle": 0.3}),
}
for _name, (_colour, _metal, _rough, _shader, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _metal, _rough, 0.0, 1.0)
kit.MATERIALS.update({
    "AucPane": ("#B4C2C4", 0.0, 0.05, 0.0, 0.08),
    "AucFrost": ("#8E9A98", 0.0, 0.6, 0.0, 0.97),
    "AucTubeOn": ("#E9EFE0", 0.0, 0.4, 3.2, 1.0),
    "AucTubeOff": ("#C9CBC2", 0.0, 0.35, 0.0, 1.0),
    "AucCeiling": ("#D0CDC0", 0.0, 0.95, 0.0, 1.0),
})
MAKERS = []


def model(function):
    MAKERS.append(function)
    return function


def write_materials():
    def rgb(h):
        return "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))

    def write(name, shader, params):
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
        lines += ["shader_parameter/%s = %s" % (k, rgb(v) if isinstance(v, str) else repr(float(v))) for k, v in params.items()]
        with open(os.path.join(saw.MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
    for name, (colour, metal, rough, shader, extra) in OWN.items():
        params = {"base": colour, "roughness": rough} if shader == "wood" else {"albedo": colour, "roughness": rough, "metallic": metal}
        params.update(extra)
        write(name, shader, params)
    write("AucWall", "auction_wall", {})
    write("AucServerWall", "auction_wall", {"bare": 1.0, "paint": "#B4B5AE"})
    write("AucFloor", "auction_floor", {})
    write("AucServerFloor", "auction_floor", {"vinyl": 1.0})
    write("AucCeiling", "auction_ceiling", {})
    write("AucAsphalt", "auction_yard", {"wet": 1.0})
    write("AucBrick", "auction_brick", {})
    write("AucPane", "clinic_glass", {"tint": "#A9B6B4", "clear": 0.045, "shine": 0.08, "smears": 0.09})


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def span(p, x0, x1, y0, y1, z0, z1, mat, bevel=0.0015, segs=1):
    """A box from corner to corner, in the room's coordinates."""
    p.box((x1 - x0, z1 - z0, y1 - y0), at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, bevel=bevel, segs=segs)


# ------------------------------------------------------------------------ the wall with the windows
@model
def auction_window():
    """One ribbon of windows, seven frames, three of them to open. Sill, trunking and what has been cut off in it."""
    m = kit.Model("AuctionWindow")
    b, pane = m.root, m.part("Pane", weighted=False)
    out, inn = -3.665, -3.585
    x_end = WIN_X0 + sum(UNITS)
    span(b, WIN_X0, x_end, WIN_Y0, WIN_Y0 + 0.055, out, inn, "AucStain", 0.004)
    span(b, WIN_X0, x_end, WIN_Y1 - 0.055, WIN_Y1, out, inn, "AucStain", 0.004)
    x = WIN_X0
    for i, wide in enumerate(UNITS + (0.0,)):
        half = 0.030 if 0 < i < len(UNITS) else 0.0275
        mid = x if 0 < i < len(UNITS) else (x + 0.0275 if i == 0 else x - 0.0275)
        b.box((WIN_Y1 - WIN_Y0 - 0.11, inn - out, half * 2), at(mid, (WIN_Y0 + WIN_Y1) / 2, (out + inn) / 2), "AucStain", rot=(0, 90, 0), bevel=0.004)
        if not wide:
            break
        a0, a1, c0, c1 = x + (0.030 if i else 0.055), x + wide - (0.030 if i < len(UNITS) - 1 else 0.055), WIN_Y0 + 0.055, WIN_Y1 - 0.055
        if i in (1, 2, 5):       # these open inward, at the side
            f, w = -3.560, 0.052
            span(b, a0, a1, c0, c0 + w, -3.625, f, "AucStain", 0.005)
            span(b, a0, a1, c1 - w, c1, -3.625, f, "AucStain", 0.005)
            for e in (a0 + w / 2, a1 - w / 2):
                b.box((c1 - c0 - 2 * w, f + 3.625, w), at(e, (c0 + c1) / 2, (f - 3.625) / 2), "AucStain", rot=(0, 90, 0), bevel=0.005)
            way = 1 if i != 5 else -1
            hinge, grip = (a0, a1 - w / 2) if way > 0 else (a1, a0 + w / 2)
            b.xform = Matrix.Translation(at(grip, 0, f))
            b.box((0.026, 0.006, 0.066), (0, -0.003, 1.36), "HandleAlu", bevel=0.002)
            b.cyl(0.008, 0.026, (0, -0.004, 1.36), "HandleAlu", rot=(90, 0, 0), segs=12)
            lean = 90 if i != 2 else 58       # one was never quite shut again
            c, s = math.cos(math.radians(lean)), math.sin(math.radians(lean))
            b.box((0.112, 0.012, 0.016), (-0.045 * c * way, -0.030, 1.36 - 0.045 * s), "HandleAlu", rot=(0, -lean * way, 0), bevel=0.004, segs=2)
            b.xform = HOME
            for y in (c0 + 0.16, c1 - 0.16):
                b.cyl(0.007, 0.075, at(hinge + 0.004 * way, y - 0.0375, f + 0.004), "BareZinc", segs=10)
            a0, a1, c0, c1 = a0 + w, a1 - w, c0 + w, c1 - w
        pane.quad(a1 - a0, c1 - c0, at((a0 + a1) / 2, (c0 + c1) / 2, -3.612), "AucPane")
        for y in (c0 + 0.003, c1 - 0.003):      # the black rubber round the glass
            span(b, a0, a1, y - 0.003, y + 0.003, -3.618, -3.606, "RubberBlack", 0)
        x += wide
    # The sill, in three pieces, with rings from pots.
    for s0, s1 in ((-3.93, -1.52), (-1.518, 0.90), (0.902, 3.33)):
        span(b, s0, s1, 0.826, 0.850, -3.60, -3.375, "AucSill", 0.005, 2)
    rng = random.Random(6)
    for px, r in ((-2.62, 0.075), (-2.40, 0.062), (0.35, 0.088)):
        b.lathe([(r - 0.004, 0.0002), (r - 0.003, 0.0004), (r, 0.0004), (r + 0.001, 0.0002)], "WaterRing", loc=at(px, 0.850, -3.47), segs=28, side="up")
    # Trunking, 11 cm high, ivory. One lid is off, and the cables in there end in the air.
    y0, y1, back, front = 0.705, 0.815, Z0, Z0 + 0.052
    span(b, X0, X1, y0, y1, back, back + 0.010, "AucTrunk", 0.001)
    span(b, X0, X1, y0, y0 + 0.006, back, front - 0.004, "AucTrunk", 0.001)
    span(b, X0, X1, y1 - 0.006, y1, back, front - 0.004, "AucTrunk", 0.001)
    for a, e in ((X0, -3.62), (-3.615, -1.95), (-1.945, -0.35), (-0.345, 1.18), (2.31, 3.30), (3.305, X1)):
        span(b, a + 0.001, e - 0.001, y0 + 0.004, y1 - 0.004, front - 0.006, front, "AucTrunk", 0.002)
    span(b, 1.18, 2.31, y0 + 0.050, y0 + 0.054, back + 0.01, front - 0.008, "AucTrunk", 0.0)      # the wall between power and data
    for x in (-3.40, -3.28, -1.12, -1.00, 0.86, 0.98, 2.62, 2.74, 4.02):
        saw.socket(b, x, (y0 + y1) / 2, front, 0)
    for k, x in enumerate((-3.05, -0.78, 0.62, 2.95)):
        b.xform = Matrix.Translation(at(x, (y0 + y1) / 2, front))
        b.box((0.078, 0.012, 0.074), (0, -0.006, 0), "StripWhite", bevel=0.003, segs=2)
        for dx in (-0.016, 0.016):
            b.box((0.0125, 0.0006, 0.0115), (dx, -0.0122, -0.004), "PortCavity", bevel=0.0)
            b.box((0.024, 0.0004, 0.007), (dx, -0.0122, 0.020), "StickerWhite", bevel=0.0)
            b.text("A%d.%d" % (4 + k * 3, 1 if dx < 0 else 2), 0.0050, (dx, -0.0126, 0.020), "PrintDark")
        b.xform = HOME
    for k in range(13):          # grey data cables in the upper half, cut with something blunt
        y, z = y0 + 0.062 + 0.0065 * (k % 6), back + 0.016 + 0.008 * (k // 6) + rng.uniform(0, 0.004)
        end = rng.uniform(1.30, 2.25)
        points = [at(1.18, y, z), at(1.18 + (end - 1.18) * 0.5, y + rng.uniform(-0.004, 0.004), z), at(end, y - 0.002, z + 0.004)]
        if k in (2, 5, 9):       # and pulled out to see where they went
            points += [at(end + 0.05, y - 0.02, front + 0.02), at(end + 0.09, y - 0.13 - 0.05 * (k % 3), front + 0.045), at(end + 0.05, y - 0.24 - 0.03 * k, front + 0.03)]
        b.tube(points, 0.0029, "CableOldGrey" if k % 4 else "FibreGreyDark", segs=6, step=0.03)
        tip = points[-1]
        if k in (2, 5, 9):
            for q, colour in enumerate(("ConnBlue", "KopparboOrange", "ConnGreen", "SignBrown")):
                b.tube([tip, (tip[0] + 0.004 * (q - 1.5), tip[1] - 0.004, tip[2] - 0.014 - 0.003 * (q % 2)), (tip[0] + 0.007 * (q - 1.5), tip[1] - 0.003 * q, tip[2] - 0.024)], 0.0006, colour, segs=4, step=0.02)
    for k in range(4):
        y, z = y0 + 0.018 + 0.009 * (k % 3), back + 0.018 + 0.010 * (k // 3)
        b.tube([at(1.18, y, z), at(1.75, y - 0.003, z + 0.004), at(2.31, y, z)], 0.0042, "CordWhite", segs=6, step=0.05)
    save(m, "auction_window")


@model
def auction_blinds():
    """Vertical blinds, pushed to the sides ten years ago. Three slats stayed where they were and one lies on the sill."""
    m = kit.Model("AuctionBlinds")
    b = m.root
    top, z = 2.155, -3.440
    span(b, WIN_X0 - 0.12, 3.42, top, top + 0.034, z - 0.022, z + 0.022, "AucTrunk", 0.003)
    for x in (-3.7, -2.1, -0.4, 1.3, 3.1):
        b.box((0.024, 0.075, 0.004), at(x, top + 0.036, z - 0.022), "BareZinc", bevel=0.0)
    rng = random.Random(12)

    def slat(x, turn, long=1.27, tilt=0.0):
        half = 0.0635
        rows = []
        for j in range(6):
            t = j / 5
            a = math.radians(turn + 5 * math.sin(t * 3 + x * 9))
            row = []
            for u in (-1, -0.4, 0.4, 1):
                bow = 0.006 * (1 - u * u)
                row.append(at(x + tilt * t + half * u * math.cos(a) - bow * math.sin(a), top - 0.012 - long * t, z + half * u * math.sin(a) + bow * math.cos(a)))
            rows.append(row)
        saw.grid(b, rows, "AucSlat", both=True)
        b.box((0.006, 0.008, 0.014), at(x, top - 0.006, z), "StripWhite", bevel=0.0)
        b.box((0.110, 0.0024, 0.030), at(x + tilt, top + 0.006 - long, z + 0.001), "StripWhite", rot=(0, 0, -turn - 5 * math.sin(3 + x * 9)), bevel=0.0)
    x = WIN_X0 - 0.08
    for _ in range(17):
        slat(x, 82 + rng.uniform(-9, 9))
        x += rng.uniform(0.014, 0.021)
    x = 3.38
    for _ in range(13):
        slat(x, 96 + rng.uniform(-10, 10))
        x -= rng.uniform(0.014, 0.022)
    slat(-1.63, 24)
    slat(-1.49, 31, tilt=0.02)
    slat(1.96, -38)
    rows = [[at(0.92 + 1.2 * t + 0.02 * u, 0.853 + 0.004 * math.sin(t * 7) + 0.002 * (1 + u), -3.47 + 0.057 * u + 0.05 * t) for u in (1, 0.3, -0.3, -1)] for t in [k / 8 for k in range(9)]]
    saw.grid(b, rows, "AucSlat", both=True)
    # The cord, at the left end.
    a = WIN_X0
    b.tube([at(a - 0.10, top, z + 0.02), at(a - 0.105, 1.5, z + 0.022), at(a - 0.10, 0.96, z + 0.03), at(a - 0.085, 0.93, z + 0.03), at(a - 0.075, 0.97, z + 0.028), at(a - 0.08, 1.5, z + 0.02), at(a - 0.085, top, z + 0.02)],
           0.0016, "CordWhite", segs=5, step=0.06)
    save(m, "auction_blinds")


# ------------------------------------------------------------------------ over their heads
@model
def auction_ceiling():
    """The tiles, with the holes for the lamps and for the one that is missing, and what is over them."""
    m = kit.Model("AuctionCeiling")
    c = m.part("Tiles", weighted=False)
    lamps = [(x - 0.6, x + 0.6, z - 0.3, z + 0.3) for x in (-3.0, 0.0, 3.0) for z in (-1.5, 1.5)] + [(4.8, 6.0, -3.0, -2.4)]
    gone = (6.0, 6.6, -2.4, -1.8)
    for x0, x1, z0, z1 in ((X0, X1, Z0, Z1), (SX0, SX1, Z0, SZ1)):
        xs = sorted({x0, x1} | {round(0.6 * k, 4) for k in range(-8, 14) if x0 < 0.6 * k < x1})
        zs = sorted({z0, z1} | {round(0.6 * k, 4) for k in range(-6, 7) if z0 < 0.6 * k < z1})
        for a, e in zip(xs[:-1], xs[1:]):
            start = zs[0]
            for z, zn in zip(zs[:-1], zs[1:]):
                if any(h[0] - 1e-3 < a and e < h[1] + 1e-3 and h[2] - 1e-3 < z and zn < h[3] + 1e-3 for h in lamps + [gone]):
                    if z > start:
                        c.poly([at(a, HIGH, start), at(e, HIGH, start), at(e, HIGH, z), at(a, HIGH, z)], "AucCeiling")
                    start = zn
            if start < zs[-1]:
                c.poly([at(a, HIGH, start), at(e, HIGH, start), at(e, HIGH, zs[-1]), at(a, HIGH, zs[-1])], "AucCeiling")
    b = m.root
    # The angle along the walls.
    for x0, x1, z0, z1 in ((X0, X1, Z0, Z0 + 0.02), (X0, X1, Z1 - 0.02, Z1), (X0, X0 + 0.02, Z0, Z1), (X1 - 0.02, X1, Z0, Z1),
                           (SX0, SX1, Z0, Z0 + 0.02), (SX0, SX1, SZ1 - 0.02, SZ1), (SX0, SX0 + 0.02, Z0, SZ1), (SX1 - 0.02, SX1, Z0, SZ1)):
        span(b, x0, x1, HIGH - 0.003, HIGH, z0, z1, "FixtureWhite", 0.0)
    # The bars round the hole.
    x0, x1, z0, z1 = gone
    for a, e, f, g in ((x0, x1, z0 - 0.012, z0 + 0.012), (x0, x1, z1 - 0.012, z1 + 0.012), (x0 - 0.012, x0 + 0.012, z0, z1), (x1 - 0.012, x1 + 0.012, z0, z1)):
        span(b, a, e, HIGH - 0.001, HIGH + 0.0015, f, g, "FixtureWhite", 0.0)
        if e - a > 0.1:
            span(b, a, e, HIGH, HIGH + 0.036, (f + g) / 2 - 0.001, (f + g) / 2 + 0.001, "FixtureWhite", 0.0)
        else:
            span(b, (a + e) / 2 - 0.001, (a + e) / 2 + 0.001, HIGH, HIGH + 0.036, f, g, "FixtureWhite", 0.0)
    # Up there: a slab, a duct in wool, a cable ladder, and the tile pushed to the side.
    span(b, 4.9, 7.7, 3.18, 3.20, -3.45, -1.15, "AucPlenum", 0.0)
    b.cyl(0.115, 2.7, at(4.95, 3.02, -1.93), "AucInsul", rot=(0, 90, 0), segs=18)
    for x in (5.6, 6.35, 7.1):
        b.lathe([(0.1165, -0.012), (0.1165, 0.012)], "BareZinc", loc=at(x, 3.02, -1.93), rot=(0, 90, 0), segs=18)
    for z in (-2.36, -2.10):
        span(b, 4.9, 7.7, 2.83, 2.87, z - 0.006, z + 0.006, "AucGalv", 0.0)
    for k in range(11):
        span(b, 4.98 + 0.25 * k, 5.01 + 0.25 * k, 2.835, 2.85, -2.36, -2.10, "AucGalv", 0.0)
    b.box((0.59, 0.59, 0.016), at(5.62, HIGH + 0.060, -2.13), "AucCeiling", rot=(0, 5, 9), bevel=0.001)
    for x, z in ((6.02, -2.38), (6.58, -1.83)):
        b.tube([at(x, HIGH + 0.03, z), at(x + 0.01, 3.18, z)], 0.0012, "BareZinc", segs=5, smooth=False)
    # What came down out of it: sixteen cables, cut at the height somebody could reach from a chair.
    rng = random.Random(41)
    kinds = ["CableOldGrey"] * 6 + ["FibreGrey"] * 3 + ["ConnBlue"] * 3 + ["RubberBlack"] * 2 + ["FibreYellow", "CordWhite"]
    for k, mat in enumerate(kinds):
        r = 0.0056 if mat == "RubberBlack" else (0.0014 if mat == "FibreYellow" else 0.0029)
        px, pz = 6.16 + 0.27 * rng.random() + (0.10 if k > 9 else 0.0), -2.28 + 0.36 * rng.random()
        down = rng.choice((1.46, 1.62, 1.74, 1.80, 1.86, 1.93, 2.12)) + rng.uniform(-0.05, 0.05)
        if mat == "FibreYellow":
            down = 1.18
        bow, a = rng.uniform(0.02, 0.11), rng.uniform(0, 6.28)
        points = [at(px - 0.5 - 0.3 * rng.random(), 2.885 + 0.012 * (k % 3), -2.30 + 0.012 * k), at(px - 0.12, 2.895, -2.27 + 0.010 * k), at(px, 2.80, pz),
                  at(px + bow * 0.4 * math.cos(a), 2.80 - 0.45 * (2.80 - down), pz + bow * 0.4 * math.sin(a)), at(px + bow * math.cos(a), down + 0.12, pz + bow * math.sin(a)),
                  at(px + bow * 1.7 * math.cos(a), down, pz + bow * 1.7 * math.sin(a))]
        b.tube(points, r, mat, segs=7, step=0.03)
        if k % 3 == 0 and mat != "RubberBlack":       # flags of tape that once had a number
            b.box((0.020, 0.0006, 0.009), (points[4][0] + 0.011, points[4][1], points[4][2] + 0.04), "MaskingTape", rot=(0, rng.uniform(-25, 25), rng.uniform(-40, 40)), bevel=0.0)
        if mat == "RubberBlack":
            tip = points[-1]
            for q, colour in enumerate(("CordBrown", "ConnBlue", "FormGreen")):
                b.tube([tip, (tip[0] + 0.006 * (q - 1), tip[1] - 0.004, tip[2] - 0.02), (tip[0] + 0.011 * (q - 1), tip[1], tip[2] - 0.034)], 0.0016, colour, segs=5, step=0.02)
    save(m, "auction_ceiling")


@model
def auction_lamp():
    """A lamp for a hole of 120 by 60. Its origin is in the level of the ceiling. The tubes are parts of their own."""
    m = kit.Model("AuctionLamp")
    b = m.root
    for size, loc in (((1.2, 0.022, 0.010), (0, -0.289, 0)), ((1.2, 0.022, 0.010), (0, 0.289, 0)), ((0.022, 0.556, 0.010), (-0.589, 0, 0)), ((0.022, 0.556, 0.010), (0.589, 0, 0))):
        b.box(size, loc, "AucLampBox", bevel=0.002)
    # The white box over the tubes, open downward, and the raster in it: one bar along and eleven across.
    low = [(-0.578, -0.278, 0.0), (0.578, -0.278, 0.0), (0.578, 0.278, 0.0), (-0.578, 0.278, 0.0)]
    top = [(-0.578, -0.200, 0.085), (0.578, -0.200, 0.085), (0.578, 0.200, 0.085), (-0.578, 0.200, 0.085)]
    for k in range(4):
        n = (k + 1) % 4
        b.poly([low[n], low[k], top[k], top[n]], "AucLampBox")
    b.poly(top[::-1], "AucLampBox")
    b.box((1.156, 0.004, 0.034), (0, 0, 0.014), "AucRaster", bevel=0.0)
    for k in range(11):
        b.box((0.003, 0.552, 0.030), (-0.52 + 0.104 * k, 0, 0.014), "AucRaster", bevel=0.0)
    for n, y in ((1, -0.135), (2, 0.135)):
        t = m.part("Tube_%d" % n, weighted=False)
        t.cyl(0.013, 1.10, (-0.55, y, 0.052), "AucTubeOn", rot=(0, 90, 0), segs=12)
        for x in (-0.565, 0.548):
            b.cyl(0.0135, 0.020, (x, y, 0.052), "BareZinc", rot=(0, 90, 0), segs=12)
        for x in (-0.572, 0.572):
            b.box((0.014, 0.034, 0.050), (x, y, 0.056), "StripWhite", bevel=0.002)
    save(m, "auction_lamp")


# ------------------------------------------------------------------------ along the walls
@model
def auction_trim():
    """Skirting, the frame without a door in the partition, the card reader beside it, and the switches."""
    m = kit.Model("AuctionTrim")
    b = m.root

    def low_x(x0, x1, z, look):
        span(b, x0, x1, 0, 0.068, min(z, z + look * 0.012), max(z, z + look * 0.012), "AucSkirt", 0.002)

    def low_z(z0, z1, x, look):
        span(b, min(x, x + look * 0.012), max(x, x + look * 0.012), 0, 0.068, z0, z1, "AucSkirt", 0.002)
    for x0, x1 in ((X0, -1.6), (-1.598, 1.9), (1.902, X1)):
        low_x(x0, x1, Z0, 1)
    for x0, x1 in ((X0, 0.4), (0.402, 3.24), (4.28, X1)):
        low_x(x0, x1, Z1, -1)
    low_z(Z0, 1.09, X0, 1)
    low_z(2.13, Z1, X0, 1)
    low_z(Z0, DOOR_Z0 - 0.07, X1, -1)
    low_z(DOOR_Z1 + 0.07, 2.25, X1, -1)
    b.box((0.012, 1.02, 0.068), at(X1 - 0.052, 0.034, 2.80), "AucSkirt", rot=(9, 0, 5), bevel=0.002)      # a length that has come loose
    low_x(SX0, SX1, Z0, 1)
    low_x(SX0, SX1, SZ1, -1)
    low_z(Z0, SZ1, SX1, -1)
    # The frame in the partition, stained like the windows.
    for z, s in ((DOOR_Z0, 1), (DOOR_Z1, -1)):
        b.box((DOOR_TOP, 0.030, 0.150), at(4.66, DOOR_TOP / 2, z + s * 0.015), "AucStain", rot=(0, 90, 0), bevel=0.003)
        for x in (4.6 - 0.006, 4.72 + 0.006):
            b.box((DOOR_TOP + 0.06, 0.070, 0.012), at(x, (DOOR_TOP + 0.06) / 2, z - s * 0.035), "AucStain", rot=(0, 90, 0), bevel=0.003)
    span(b, 4.585, 4.735, DOOR_TOP - 0.030, DOOR_TOP, DOOR_Z0 + 0.03, DOOR_Z1 - 0.03, "AucStain", 0.003)
    for x in (4.594, 4.726):
        span(b, x - 0.006, x + 0.006, DOOR_TOP, DOOR_TOP + 0.07, DOOR_Z0 - 0.07, DOOR_Z1 + 0.07, "AucStain", 0.003)
    span(b, 4.60, 4.72, 0.0, 0.012, DOOR_Z0 + 0.03, DOOR_Z1 - 0.03, "AucGalv", 0.003)
    for y in (0.24, 1.02, 1.80):       # half a hinge, three times, with the pin still in it
        span(b, 4.612, 4.640, y - 0.045, y + 0.045, DOOR_Z1 - 0.032, DOOR_Z1 - 0.030, "BareZinc", 0.0)
        b.cyl(0.0065, 0.045, at(4.604, y - 0.045, DOOR_Z1 - 0.036), "BareZinc", segs=12)
        b.cyl(0.0040, 0.030, at(4.604, y, DOOR_Z1 - 0.036), "BareZinc", segs=10)
        for dy in (-0.028, 0.0, 0.028):
            b.cyl(0.003, 0.0008, at(4.627, y + dy, DOOR_Z1 - 0.0325), "ScrewZinc", rot=(-90, 0, 0), segs=8)
    span(b, 4.640, 4.676, 0.93, 1.09, DOOR_Z0 + 0.030, DOOR_Z0 + 0.0315, "HandleAlu", 0.0)    # the plate for the bolt
    span(b, 4.650, 4.664, 0.985, 1.035, DOOR_Z0 + 0.0315, DOOR_Z0 + 0.0320, "PortCavity", 0.0)
    # The reader for the cards: nobody is on the other end of it. Its lead goes up to the ceiling in a small trunking.
    span(b, X1 - 0.022, X1, 1.19, 1.31, -3.055, -2.975, "AucDark", 0.006, 2)
    span(b, X1 - 0.0225, X1 - 0.0215, 1.275, 1.281, -3.030, -3.000, "LedOff", 0.0)
    for r in range(4):
        for c in range(3):
            span(b, X1 - 0.0235, X1 - 0.0215, 1.205 + 0.0155 * r, 1.216 + 0.0155 * r, -3.036 + 0.0155 * c, -3.025 + 0.0155 * c, "PhoneGrey", 0.001)
    span(b, X1 - 0.016, X1, 1.31, HIGH, -3.024, -3.006, "AucTrunk", 0.001)
    # Two switches by the stairs, one by the yard and one in the little room.
    for x, y, z, yaw in ((X0, 1.08, 2.30, 90), (X0, 1.08, 2.39, 90), (3.12, 1.08, Z1, 180), (5.0, 1.08, SZ1, 180)):
        b.xform = Matrix.Translation(at(x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        b.box((0.080, 0.009, 0.080), (0, -0.0045, 0), "SocketIvory", bevel=0.003, segs=2)
        b.box((0.056, 0.006, 0.056), (0, -0.0105, 0), "SocketIvory", rot=(5, 0, 0), bevel=0.002)
        b.xform = HOME
    save(m, "auction_trim")


# ------------------------------------------------------------------------ doors
@model
def auction_entrance():
    """The door to the stairs. Glass above, a slot for the post in the wood below. Seen from inside; the frame is part of it."""
    m = kit.Model("AuctionEntrance")
    b = m.root
    half, high = 0.46, 2.06
    for s in (-1, 1):
        upright(b, (0.050, 0.120, high), (s * (half - 0.025), 0.06, high / 2), "AucStain", bevel=0.003)
        upright(b, (0.075, 0.014, high + 0.07), (s * (half + 0.030), -0.007, (high + 0.07) / 2), "AucStain", bevel=0.003)
    b.box((2 * half - 0.1, 0.120, 0.050), (0, 0.06, high - 0.025), "AucStain", bevel=0.003)
    b.box((2 * half + 0.135, 0.014, 0.075), (0, -0.007, high + 0.030), "AucStain", bevel=0.003)
    w, h, f, t = 0.405, 2.0, 0.018, 0.042
    for s in (-1, 1):
        upright(b, (0.105, t, h), (s * (w - 0.0525), f + t / 2, 0.008 + h / 2), "AucDoor", bevel=0.003)
    b.box((2 * w - 0.21, t, 0.125), (0, f + t / 2, 0.008 + h - 0.0625), "AucDoor", bevel=0.003)
    b.box((2 * w - 0.21, t, 0.78), (0, f + t / 2, 0.008 + 0.39), "AucDoor", bevel=0.003)
    for s in (-1, 1):
        b.box((0.012, 0.012, h - 0.905), (s * (w - 0.111), f + 0.008, 0.788 + (h - 0.905) / 2), "AucDoor", bevel=0.002)
    b.box((2 * w - 0.21, 0.012, 0.012), (0, f + 0.008, 0.794), "AucDoor", bevel=0.002)
    pane = m.part("Pane", weighted=False)
    pane.quad(2 * w - 0.21, h - 0.905, (0, f + 0.014, 0.788 + (h - 0.905) / 2), "AucFrost")
    # The slot for the post, seen from inside: a flap that has not closed since October.
    b.box((0.300, 0.006, 0.062), (0.0, f - 0.003, 0.60), "HandleAlu", bevel=0.002)
    b.box((0.250, 0.002, 0.030), (0.0, f - 0.0065, 0.60), "PortCavity", bevel=0.0)
    b.box((0.256, 0.0018, 0.036), (0.0, f - 0.016, 0.606), "HandleAlu", rot=(-34, 0, 0), bevel=0.0)
    lever(b, w - 0.052, 1.02, f, -1)
    b.cyl(0.0165, 0.006, (w - 0.052, f, 1.115), "HandleAlu", rot=(90, 0, 0), segs=16, bevel=0.001)
    b.box((0.030, 0.006, 0.010), (w - 0.052, f - 0.010, 1.115), "HandleAlu", rot=(0, 20, 0), bevel=0.002)
    for z in (0.25, 1.75):
        b.cyl(0.007, 0.09, (-w - 0.002, f - 0.003, z), "BareZinc", segs=10)
    b.box((2 * w - 0.02, 0.0012, 0.16), (0, f - 0.0006, 0.095), "KickSteel", bevel=0.0)
    scuffs(b, 7, 16, -0.33, 0.33, 0.03, 0.42, f - 0.0014)
    b.box((2 * w + 0.03, 0.10, 0.018), (0, 0.055, 0.009), "AucStain", bevel=0.004)
    save(m, "auction_entrance")


@model
def auction_yard_frame():
    """The hole for the steel door: 92 cm wide, origin in its middle on the floor. The wall is 30 cm thick, in is -Y."""
    m = kit.Model("AuctionYardFrame")
    b = m.root
    half, top = 0.46, 2.06
    for s in (-1, 1):
        b.box((0.045, 0.110, top), (s * (half - 0.0225), 0.215, top / 2), "AucSteelEdge", bevel=0.003)
        b.box((0.012, 0.160, top), (s * (half - 0.006), 0.080, top / 2), "AucGrey", bevel=0.001)
        b.box((0.060, 0.010, top + 0.06), (s * (half + 0.024), -0.005, (top + 0.06) / 2), "AucSkirt", bevel=0.002)
    b.box((2 * half - 0.09, 0.110, 0.045), (0, 0.215, top - 0.0225), "AucSteelEdge", bevel=0.003)
    b.box((2 * half - 0.024, 0.160, 0.012), (0, 0.080, top - 0.006), "AucGrey", bevel=0.001)
    b.box((2 * half + 0.108, 0.010, 0.060), (0, -0.005, top + 0.030), "AucSkirt", bevel=0.002)
    # The threshold is ribbed aluminium, worn smooth in the middle.
    b.box((2 * half - 0.09, 0.300, 0.014), (0, 0.150, 0.004), "AucGalv", bevel=0.003)
    for k in range(9):
        b.box((0.24, 0.004, 0.002), (-0.29, 0.03 + 0.027 * k, 0.012), "AucGalv", bevel=0.0)
        b.box((0.20, 0.004, 0.002), (0.31, 0.03 + 0.027 * k, 0.012), "AucGalv", bevel=0.0)
    b.box((0.002, 0.030, 0.16), (half - 0.046, 0.215, 1.02), "HandleAlu", bevel=0.0)
    save(m, "auction_yard_frame")


@model
def auction_yard_leaf():
    """The steel door itself. The origin is at the hinge, on the floor; it runs along +X and its inside faces -Y."""
    m = kit.Model("AuctionYardLeaf")
    b = m.root
    w, h, t = 0.825, 2.005, 0.050
    b.box((w, t, h), (w / 2, 0, 0.012 + h / 2), "AucSteel", bevel=0.002)
    for x in (0.05, w - 0.05):      # the folded edges
        b.box((0.004, 0.0012, h - 0.04), (x, -t / 2 - 0.0002, 0.012 + h / 2), "AucSteelEdge", bevel=0.0)
    for s in (-1, 1):
        b.box((w - 0.03, 0.0014, 0.30), (w / 2, s * (t / 2 + 0.0005), 0.18), "AucGalv", bevel=0.0)
    # A bar across it that opens it from inside, and a long lock.
    b.box((0.60, 0.018, 0.030), (0.44, -t / 2 - 0.055, 1.02), "AucSteelEdge", bevel=0.005, segs=2)
    for x in (0.15, 0.735):
        b.box((0.050, 0.060, 0.110), (x, -t / 2 - 0.030, 1.02), "AucDark", bevel=0.005, segs=2)
    b.box((0.034, 0.004, 0.150), (w - 0.045, t / 2 + 0.002, 1.0), "HandleAlu", bevel=0.001)
    b.cyl(0.013, 0.004, (w - 0.045, t / 2 + 0.004, 0.945), "HandleAlu", rot=(-90, 0, 0), segs=14)
    b.xform = Matrix.Rotation(math.pi, 4, "Z")
    lever(b, -(w - 0.045), 1.02, -t / 2, 1)
    scuffs(b, 18, 26, -w + 0.05, -0.05, 0.05, 0.60, -t / 2 - 0.0016)
    b.xform = HOME
    for z in (0.22, 1.0, 1.80):
        b.cyl(0.009, 0.11, (0.0, t / 2 + 0.004, z), "BareZinc", segs=12)
        b.box((0.055, 0.002, 0.10), (0.030, t / 2 + 0.001, z + 0.055), "BareZinc", bevel=0.0)
    b.box((0.20, 0.045, 0.055), (0.17, -t / 2 - 0.0225, 1.945), "HandleAlu", bevel=0.004, segs=2)       # the closer
    scuffs(b, 17, 20, 0.05, w - 0.05, 0.05, 0.50, -t / 2 - 0.0016)
    for x, z in ((0.22, 0.47), (0.63, 0.41)):       # dents from a trolley
        b.lathe([(0.0, 0.0), (0.012, 0.0006), (0.020, 0.0002)], "AucSteelEdge", loc=(x, -t / 2 - 0.0003, z), rot=(90, 0, 0), segs=14, side="up")
    save(m, "auction_yard_leaf")


@model
def auction_loose_door():
    """Lot 14. The leaf from the little room, 82 by 200, upright: the origin is at its foot and its face is -Y. It is leaned by the builder."""
    m = kit.Model("AuctionLooseDoor")
    b = m.root
    w, h, t = 0.825, 2.0, 0.040
    b.box((h, t, w), (0, 0, h / 2), "AucDoor", rot=(0, 90, 0), bevel=0.002)
    b.box((0.003, t - 0.006, h - 0.01), (-w / 2 - 0.0002, 0, h / 2), "AucDoorCore", bevel=0.0)
    b.box((w - 0.01, 0.0010, 0.22), (0, -t / 2 - 0.0004, 0.14), "KickSteel", bevel=0.0)
    # The handle is off and hangs in a bag from the hole.
    b.box((0.044, 0.0002, 0.176), (w / 2 - 0.055, -t / 2 - 0.0002, 0.985), "AucBirch", bevel=0.0)
    for z, r in ((1.02, 0.011), (0.945, 0.009)):
        b.cyl(r, 0.0008, (w / 2 - 0.055, -t / 2, z), "PortCavity", rot=(90, 0, 0), segs=14)
    b.box((0.090, 0.012, 0.120), (w / 2 - 0.052, -t / 2 - 0.010, 0.90), "ClearPlastic", rot=(0, 3, 0), bevel=0.004)
    b.box((0.010, 0.008, 0.112), (w / 2 - 0.058, -t / 2 - 0.011, 0.892), "HandleAlu", rot=(0, 24, 0), bevel=0.003)
    b.box((0.012, 0.010, 0.030), (w / 2 - 0.036, -t / 2 - 0.011, 0.865), "HandleAlu", rot=(0, -30, 0), bevel=0.003)
    for z in (0.24, 1.02, 1.80):
        b.box((0.028, 0.0016, 0.09), (-w / 2 + 0.014, -t / 2 - 0.0006, z), "BareZinc", bevel=0.0)
        b.cyl(0.0065, 0.043, (-w / 2 - 0.006, -t / 2 - 0.002, z), "BareZinc", segs=12)
    # What was on it: a yellow warning, scraped off as far as somebody had the patience.
    b.box((0.150, 0.0003, 0.105), (0.02, -t / 2 - 0.0002, 1.55), "PaperShade", bevel=0.0)
    b.box((0.060, 0.0004, 0.036), (-0.022, -t / 2 - 0.0003, 1.583), "WarnYellow", rot=(0, 2, 0), bevel=0.0)
    scuffs(b, 3, 14, -0.36, 0.36, 0.26, 0.60, -t / 2 - 0.0004)
    save(m, "auction_loose_door")


@model
def auction_floor_things():
    """What is always left on a floor when the desks go: ends of cable, ties, a coin, screws. In the room's coordinates."""
    m = kit.Model("AuctionFloorThings")
    b = m.root
    rng = random.Random(15)
    # Where two desks stood back to back: the floor box with its lid up, and what comes out of it.
    b.box((0.200, 0.200, 0.006), at(-1.10, 0.003, -0.20), "AucEdge", bevel=0.002)
    b.box((0.160, 0.160, 0.0010), at(-1.10, 0.0062, -0.20), "PortCavity", bevel=0.0)
    b.box((0.160, 0.006, 0.150), at(-1.10, 0.080, -0.288), "AucEdge", rot=(-9, 0, 0), bevel=0.002)
    b.box((0.140, 0.0008, 0.130), at(-1.10, 0.080, -0.2835), "AucClothSun", rot=(-9, 0, 0), bevel=0.0)
    for k, (mat, r) in enumerate((("CableOldGrey", 0.0029), ("CableOldGrey", 0.0029), ("CableOldGrey", 0.0029), ("CordWhite", 0.0042))):
        a = math.radians((25, 70, 130, -20)[k])
        c, s = math.cos(a), math.sin(a)
        long = (0.34, 0.22, 0.47, 0.30)[k]
        b.tube([at(-1.10 + 0.02 * c, 0.002, -0.20 + 0.02 * s), at(-1.10 + 0.05 * c, 0.075, -0.20 + 0.05 * s), at(-1.10 + 0.5 * long * c, 0.052, -0.20 + 0.5 * long * s),
                at(-1.10 + 0.85 * long * c - 0.04 * s, 0.006, -0.20 + 0.85 * long * s + 0.04 * c), at(-1.10 + long * c - 0.10 * s, r, -0.20 + long * s + 0.10 * c)], r, mat, segs=7, step=0.02)
    # Clippings along the wall, under the open trunking.
    for k in range(15):
        x, z = 1.15 + 1.5 * rng.random(), -3.36 + 0.34 * rng.random() ** 1.5
        a, long, bend, r = rng.uniform(0, 6.28), rng.uniform(0.03, 0.14), rng.uniform(-0.03, 0.03), 0.0029
        b.tube([at(x, r, z), at(x + 0.5 * long * math.cos(a) - bend * math.sin(a), r + 0.002, z + 0.5 * long * math.sin(a) + bend * math.cos(a)), at(x + long * math.cos(a), r, z + long * math.sin(a))],
               r, "CableOldGrey" if k % 4 else "ConnBlue", segs=5, step=0.03)
    for k in range(9):       # ties, cut
        x, z = rng.uniform(-2.7, 1.6), rng.uniform(-0.9, 0.7)
        a, q = rng.uniform(0, 6.28), rng.uniform(0.030, 0.055)
        b.tube([at(x + q * math.cos(a + t) * (0.4 + 0.2 * t), 0.0016 + 0.004 * math.sin(t), z + q * math.sin(a + t)) for t in [0.5 * i for i in range(7)]], 0.0012, "BlackPlastic" if k % 3 else "PenWhite", segs=4, step=0.02)
    for x, z in ((1.02, 0.66), (1.36, 0.71), (0.99, -0.12), (-1.33, -0.92), (4.12, 0.62), (6.9, -1.42), (7.05, -2.92), (6.72, -1.55)):
        b.cyl(0.0040, 0.0030, at(x, 0.0, z), "ScrewZinc", segs=8)
        b.cyl(0.0021, 0.014, at(x + 0.004, 0.0040, z), "ScrewZinc", rot=(0, 90, rng.uniform(0, 360)), segs=6)
    # A coin, the cap of a pen, and a sheet with the track of a castor over it.
    b.cyl(0.0125, 0.0018, at(-1.52, 0.0, -0.52), "StampRust", segs=20, bevel=0.0004)
    b.cyl(0.0050, 0.040, at(1.18, 0.005, -0.18), "PenBlue", rot=(0, 90, 40), segs=8)
    b.xform = kit._matrix(at(0.36, 0.0006, -0.62), (0, 0, 34))
    b.box((0.210, 0.297, 0.0005), (0, 0, 0), "CopyPaper", bevel=0.0)
    for k in range(9):
        b.box((0.150 - 0.05 * (k % 3 == 2), 0.0022, 0.0001), (-0.02 - 0.025 * (k % 3 == 2), 0.10 - 0.013 * k, 0.0004), "NewsGrey", bevel=0.0)
    b.box((0.026, 0.300, 0.0001), (0.05, -0.004, 0.0005), "ScuffGrey", rot=(0, 0, -22), bevel=0.0)
    b.xform = HOME
    # The lead from the little room's old switch, that was pulled as far as it went and dropped.
    b.tube([at(4.80, 0.004, -2.14), at(4.66, 0.017, -2.20), at(4.35, 0.004, -2.18), at(4.02, 0.004, -2.36), at(3.70, 0.004, -2.26), at(3.62, 0.004, -2.02), at(3.80, 0.004, -1.90), at(3.93, 0.007, -2.05), at(3.78, 0.010, -2.32), at(3.55, 0.004, -2.44)],
           0.0029, "ConnBlue", segs=7, step=0.03)
    save(m, "auction_floor_things")


def make(makers):
    for function in makers:
        if not ONLY or function.__name__ in ONLY:
            print("MAKING", function.__name__, flush=True)
            function()


if __name__ == "__main__":
    write_materials()
    make(MAKERS)
    print("AUCTION_MODELS_OK")
