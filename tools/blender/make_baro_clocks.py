"""The clocks and the barometers at Barometerboden, tools/blender/baro_kit.py.

    blender -b --factory-startup --python tools/blender/make_baro_clocks.py
    ONLY=station,cuckoo blender ...      only these

The origin of everything that hangs is the middle of its dial, on the wall. The front is -Y, and Z is up. HourHand, MinuteHand,
SecondHand, Pendulum and Needle are parts that turn round their own middle, and all hands point at twelve.
A pendulum is as long as its beat asks for (data/shop_clocks.json): 0.75 s is 56 cm, 0.414 s is 17 cm.

Four makers, none of whom has ever existed: Halvtolv (kitchens), Mistlur (ships and barometers), Wennerlöf & Son in Gävle
(regulators), Tannhorst (cuckoos).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import dial, extrude, flat, moving, pointer, ring_disc, rounded, save, words  # noqa: E402

FRONT = (90, 0, 0)      # a lathe whose axis comes out of the wall


def arc(cx, cz, radius, a0, a1, n):
    return [(cx + radius * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + radius * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def bob(part, x, y, z, radius, mat="Brass", thick=0.014):
    """A brass lens on end."""
    part.lathe([(0, -thick / 2), (radius * 0.75, -thick * 0.36), (radius, 0), (radius * 0.75, thick * 0.36), (0, thick / 2)], mat, loc=(x, y, z), rot=FRONT, segs=22)


# ---------------------------------------------------------------- nine kinds, and the tall one

def station():
    """From a platform: cast iron, a white dial with bars instead of figures, and hands one can see from the end of a train."""
    m = kit.Model("BaroClockStation")
    b = m.root
    b.lathe([(0.150, 0), (0.178, 0.002), (0.186, 0.012), (0.186, 0.052), (0.198, 0.060), (0.200, 0.072), (0.196, 0.082), (0.180, 0.088), (0.174, 0.084), (0.172, 0.070)], "CastGreen", rot=FRONT, segs=44)
    for a in (45, 135, 225, 315):
        b.cyl(0.0055, 0.006, (0.1890 * math.cos(math.radians(a)), -0.084, 0.1890 * math.sin(math.radians(a))), "SteelDark", rot=FRONT, segs=8)
    dial(b, 0.1735, bk.STATION, (0, -0.070, 0), 48)
    words(b, "GEFLE C", 0.0195, (0, -0.0706, -0.062), "Ink", bold=True)
    # The eye it was hung in, and the pipe its wires came through.
    b.box((0.030, 0.020, 0.030), (0, -0.030, 0.200), "CastGreen", bevel=0.004)
    b.cyl(0.013, 0.030, (0, -0.030, 0.205), "CastGreen", segs=12)
    pointer(moving(m, "HourHand", (0, 0, 0)), "bar", 0.100, 0.0185, -0.0730, "HandBlack", 0.030)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "bar", 0.150, 0.0125, -0.0760, "HandBlack", 0.036)
    save(m, "baro_clock_station")


def regulator():
    """Walnut, with a door of glass and a pendulum of more than half a metre behind it. Wennerlöf & Son, Gävle."""
    m = kit.Model("BaroClockRegulator")
    b = m.root
    w, top, low, deep = 0.300, 0.215, -0.665, 0.135
    mid, high = (top + low) / 2, top - low
    b.box((w, 0.012, high), (0, -0.006, mid), "WalnutDark", bevel=0.0)
    for s in (-1, 1):
        b.box((0.014, deep, high), (s * (w / 2 - 0.007), -deep / 2, mid), "Walnut", bevel=0.001)
    # The door: two stiles, two rails, a half column on each side.
    y = -deep - 0.009
    for s in (-1, 1):
        b.box((0.026, 0.020, high), (s * (w / 2 - 0.013), y, mid), "Walnut", bevel=0.002)
        b.lathe([(0, 0), (0.0125, 0), (0.0145, 0.010), (0.0105, 0.020), (0.0095, 0.050), (0.0115, 0.32), (0.0095, 0.60), (0.0105, 0.630), (0.0145, 0.640), (0.0125, 0.652), (0, 0.652)], "WalnutDark",
                loc=(s * (w / 2 - 0.010), y - 0.012, mid - 0.326), segs=12)
    b.box((w - 0.05, 0.020, 0.028), (0, y, top - 0.014), "Walnut", bevel=0.002)
    b.box((w - 0.05, 0.020, 0.040), (0, y, low + 0.020), "Walnut", bevel=0.002)
    b.quad(w - 0.050, high - 0.066, (0, y - 0.002, mid + 0.006), "BaroPane")
    # Above: a cornice, a crest with a round head in it, and two turned knobs. Below: a corbel that comes to a point.
    b.box((w + 0.050, deep + 0.050, 0.016), (0, -(deep + 0.050) / 2, top + 0.008), "Walnut", bevel=0.005, segs=2)
    b.box((w + 0.026, deep + 0.030, 0.014), (0, -(deep + 0.030) / 2, top + 0.022), "WalnutDark", bevel=0.004)
    crest = [(-0.135, 0.028)] + arc(-0.135, 0.064, 0.034, -90, 0, 4)[1:] + arc(0, 0.050, 0.070, 168, 12, 10) + arc(0.135, 0.064, 0.034, 180, 270, 4)
    extrude(b, [(x, z + top) for x, z in reversed(crest)], -deep - 0.020, -deep + 0.004, "Walnut")
    b.lathe([(0, 0), (0.026, 0.002), (0.030, 0.007), (0.020, 0.011), (0, 0.013)], "WalnutDark", loc=(0, -deep - 0.018, top + 0.074), rot=FRONT, segs=18)
    for x in (-w / 2 + 0.004, w / 2 - 0.004):
        b.lathe([(0, 0), (0.013, 0), (0.016, 0.010), (0.007, 0.020), (0.012, 0.034), (0.008, 0.050), (0.003, 0.060), (0, 0.062)], "WalnutDark", loc=(x, -deep - 0.004, top + 0.028), segs=12)
    b.box((w + 0.044, deep + 0.046, 0.016), (0, -(deep + 0.046) / 2, low - 0.008), "Walnut", bevel=0.005, segs=2)
    corbel = [(-0.120, low - 0.016), (-0.100, low - 0.050), (-0.050, low - 0.070), (-0.026, low - 0.110), (0, low - 0.128), (0.026, low - 0.110), (0.050, low - 0.070), (0.100, low - 0.050), (0.120, low - 0.016)]
    extrude(b, corbel, -deep * 0.72, -0.002, "Walnut")
    b.lathe([(0, 0), (0.009, 0.004), (0.013, 0.014), (0.006, 0.026), (0, 0.028)], "WalnutDark", loc=(0, -deep * 0.40, low - 0.150), segs=10)
    # The works sit behind the dial, on a bracket.
    b.box((0.110, 0.066, 0.100), (0, -0.045, -0.002), "BrassOld", bevel=0.002)
    dial(b, 0.0935, bk.REGULATOR, (0, -0.0930, 0), 40)
    b.lathe([(0.0925, 0), (0.0925, 0.014), (0.0975, 0.019), (0.1010, 0.012), (0.1010, 0)], "Brass", loc=(0, -0.0820, 0), rot=FRONT, segs=40)
    b.lathe([(0.0425, 0.0), (0.0445, 0.0016), (0.0465, 0.0)], "Brass", loc=(0, -0.0930, 0), rot=FRONT, segs=28)
    for s in (-1, 1):
        b.cyl(0.0042, 0.0006, (s * 0.030, -0.0931, -0.020), "Dark", rot=FRONT, segs=10)
    words(b, "Wennerlöf & Son", 0.0072, (0, -0.0936, 0.024), "Ink")
    words(b, "GÄVLE", 0.0052, (0, -0.0936, 0.0155), "Ink")
    pointer(moving(m, "HourHand", (0, 0, 0)), "ring", 0.056, 0.0125, -0.0960, "HandBlue", 0.012)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "ring", 0.082, 0.0100, -0.0985, "HandBlue", 0.016)
    p = moving(m, "Pendulum", (0, 0, 0.010))
    p.box((0.0095, 0.0040, 0.520), (0, -0.052, -0.265), "BlackWood", bevel=0.001)
    bob(p, 0, -0.054, -0.548, 0.052)
    p.lathe([(0, -0.001), (0.030, -0.0075), (0.034, -0.0070), (0, -0.0085)], "BrassOld", loc=(0, -0.0540, -0.548), rot=(-90, 0, 0), segs=20)
    p.cyl(0.0060, 0.012, (0, -0.054, -0.618), "Brass", segs=10)
    save(m, "baro_clock_regulator")


def _leaf(b, x, z, length, turn, y=-0.128, mat="Carved"):
    """A vine leaf cut with five strokes of a knife."""
    a = math.radians(turn)
    pts = [(0, 0), (0.16, 0.20), (0.42, 0.16), (0.34, 0.36), (0.56, 0.60), (0.24, 0.62), (0.0, 1.0), (-0.24, 0.62), (-0.56, 0.60), (-0.34, 0.36), (-0.42, 0.16), (-0.16, 0.20)]
    out = [(x + length * (px * math.cos(a) + pz * math.sin(a)), z + length * (-px * math.sin(a) + pz * math.cos(a))) for px, pz in pts]
    extrude(b, list(reversed(out)) if sum(out[i][0] * out[(i + 1) % 12][1] - out[(i + 1) % 12][0] * out[i][1] for i in range(12)) < 0 else out, y - 0.010, y + 0.004, mat)


def cuckoo():
    """Tannhorst. A house with a steep roof and five leaves, two cones on chains, and a bird that is let out on the hour."""
    m = kit.Model("BaroClockCuckoo")
    b = m.root
    gable = [(-0.098, -0.120), (0.098, -0.120), (0.098, 0.100), (0, 0.205), (-0.098, 0.100)]
    extrude(b, gable, -0.120, -0.004, "Carved")
    for s in (-1, 1):
        # The roof goes past the walls, with battens that somebody has nailed on one by one.
        long = 0.196
        ang = math.degrees(math.atan2(0.105, 0.098))
        cx, cz = s * 0.066, 0.152
        b.box((long, 0.170, 0.012), (cx, -0.082, cz), "Carved", rot=(0, s * ang, 0), bevel=0.002)
        for k in range(5):
            t = -0.080 + 0.040 * k
            b.box((0.007, 0.174, 0.006), (cx + t * math.cos(math.radians(ang)), -0.083, cz - s * t * math.sin(math.radians(ang)) + 0.0085), "WalnutDark", rot=(0, s * ang, 0), bevel=0.001)
    _leaf(b, 0.0, 0.196, 0.075, 0, -0.166)
    _leaf(b, 0.018, 0.182, 0.092, 58, -0.166)
    _leaf(b, -0.018, 0.182, 0.092, -58, -0.166)
    _leaf(b, 0.070, -0.070, 0.095, 148)
    _leaf(b, -0.070, -0.070, 0.095, -148)
    _leaf(b, 0.0, -0.084, 0.080, 180)
    dial(b, 0.0570, bk.CUCKOO, (0, -0.1262, 0), 32)
    b.lathe([(0.0560, 0), (0.0560, 0.008), (0.0600, 0.010), (0.0640, 0.004), (0.0640, 0)], "WalnutDark", loc=(0, -0.1200, 0), rot=FRONT, segs=32)
    # The hole above the dial, the shutter before it and the bird behind.
    flat(b, [(-0.020, 0.074), (0.020, 0.074), (0.020, 0.112), (0, 0.126), (-0.020, 0.112)], -0.1206, "Dark")
    d = moving(m, "CuckooDoor", (-0.020, -0.1220, 0.095))
    extrude(d, [(-0.020, 0.074), (0.020, 0.074), (0.020, 0.112), (0, 0.126), (-0.020, 0.112)], -0.1245, -0.1215, "Walnut")
    c = moving(m, "Cuckoo", (0, -0.100, 0.092))
    c.lathe([(0, 0), (0.0070, 0.004), (0.0090, 0.014), (0.0060, 0.026), (0.0025, 0.036), (0, 0.037)], "Bone", loc=(0, -0.086, 0.086), rot=(68, 0, 0), segs=8)
    c.lathe([(0, 0), (0.0062, 0.003), (0.0062, 0.009), (0, 0.012)], "Bone", loc=(0, -0.112, 0.094), rot=(40, 0, 0), segs=8)
    c.lathe([(0.0022, 0), (0, 0.009)], "RedPaint", loc=(0, -0.1185, 0.1010), rot=(95, 0, 0), segs=5)
    pointer(moving(m, "HourHand", (0, 0, 0)), "ring", 0.034, 0.0085, -0.1280, "Bone", 0.006)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "ring", 0.050, 0.0070, -0.1295, "Bone", 0.008)
    # Two cones. One has gone further down than the other, as it strikes more than the other goes.
    for x, y, down in ((-0.034, -0.062, -0.760), (0.034, -0.062, -0.560)):
        bk.chain(b, x, y, -0.120, down + 0.120)
        b.cyl(0.0022, 0.020, (x, y, down + 0.100), "BrassOld", segs=6)
        b.lathe([(0, 0), (0.010, 0.006), (0.0165, 0.030), (0.0185, 0.060), (0.0170, 0.090), (0.0090, 0.112), (0, 0.114)], "CastBlack", loc=(x, y, down), segs=12)
        for k in range(5):
            b.lathe([(0.0178 - abs(k - 2.6) * 0.0012, 0), (0.0196 - abs(k - 2.6) * 0.0012, 0.003), (0.0178 - abs(k - 2.6) * 0.0012, 0.006)], "Iron", loc=(x, y, down + 0.022 + 0.016 * k), segs=12)
    for x, end in ((-0.022, -0.430), (0.046, -0.640)):
        bk.chain(b, x, -0.060, -0.120, end)
        b.lathe([(0.0048, 0), (0.0066, 0.0010), (0.0048, 0.0020)], "BrassOld", loc=(x, -0.061, end - 0.006), rot=FRONT, segs=10)
    p = moving(m, "Pendulum", (0, -0.040, -0.020))
    p.box((0.0050, 0.0030, 0.225), (0, -0.040, -0.140), "WalnutDark", bevel=0.0)
    _leaf(p, 0.0, -0.215, 0.062, 180, -0.040, "Carved")
    save(m, "baro_clock_cuckoo")


def enamel():
    """A kitchen in the fifties: enamel on a plate that narrows downward, and an egg timer nobody dares to touch. Halvtolv."""
    m = kit.Model("BaroClockEnamel")
    b = m.root
    out = []
    for i in range(44):
        a = math.tau * i / 44
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** 3.4 + abs(s) ** 3.4) ** (-1 / 3.4)
        z = 0.121 * k * s - 0.016
        out.append((0.107 * k * c * (1.0 - 0.16 * max(0.0, -(z + 0.016)) / 0.121), z))
    inner = [(x * 0.93, (z + 0.016) * 0.93 - 0.016) for x, z in out]
    extrude(b, out, -0.028, -0.004, "Tint")
    n = len(out)
    for i in range(n):
        j = (i + 1) % n
        b.poly([(out[i][0], -0.028, out[i][1]), (out[j][0], -0.028, out[j][1]), (inner[j][0], -0.038, inner[j][1]), (inner[i][0], -0.038, inner[i][1])], "Tint")
    flat(b, inner, -0.038, "Tint")
    dial(b, 0.0810, bk.KITCHEN, (0, -0.0400, 0.010), 40)
    b.lathe([(0.0800, 0), (0.0800, 0.0060), (0.0835, 0.0080), (0.0870, 0.0040), (0.0880, 0)], "Steel", loc=(0, -0.0378, 0.010), rot=FRONT, segs=40)
    words(b, "Halvtolv", 0.0115, (0, -0.0405, 0.040), "Ink")
    # The timer: a small dial of its own with a knob.
    b.lathe([(0, 0.0055), (0.0190, 0.0050), (0.0205, 0)], "White", loc=(0, -0.0380, -0.101), rot=FRONT, segs=22)
    for k in range(12):
        a = math.tau * k / 12
        b.box((0.0010, 0.0004, 0.0034), (0.0152 * math.sin(a), -0.0436, -0.101 + 0.0152 * math.cos(a)), "Ink", rot=(0, math.degrees(a), 0), bevel=0.0)
    b.lathe([(0.0075, 0), (0.0068, 0.0110), (0, 0.0120)], "PlasticGrey", loc=(0, -0.0434, -0.101), rot=FRONT, segs=12)
    b.box((0.0016, 0.0010, 0.0060), (0.0010, -0.0556, -0.0975), "HandRed", rot=(0, 20, 0), bevel=0.0)
    h = moving(m, "HourHand", (0, 0, 0.010))
    pointer(h, "sword", 0.046, 0.0085, -0.0430, "HandBlack", 0.012)
    h2 = moving(m, "MinuteHand", (0, 0, 0.010))
    pointer(h2, "sword", 0.068, 0.0065, -0.0445, "HandBlack", 0.014)
    for part in (h, h2):
        for v in part.bm.verts:
            v.co.z += 0.010
    save(m, "baro_clock_enamel")


def ship():
    """Brass and three screws, off a boat that has been scrapped. Mistlur."""
    m = kit.Model("BaroClockShip")
    b = m.root
    b.lathe([(0.060, 0), (0.0985, 0), (0.0985, 0.005), (0.0950, 0.008), (0.0820, 0.009), (0.0800, 0.014), (0.0800, 0.054), (0.0845, 0.057), (0.0860, 0.063), (0.0835, 0.070), (0.0765, 0.073), (0.0745, 0.069), (0.0740, 0.060)], "Brass", rot=FRONT, segs=40)
    for a in (90, 210, 330):
        x, z = 0.0905 * math.cos(math.radians(a)), 0.0905 * math.sin(math.radians(a))
        b.lathe([(0, 0.0030), (0.0040, 0.0022), (0.0052, 0)], "BrassOld", loc=(x, -0.0075, z), rot=FRONT, segs=10)
        b.box((0.0080, 0.0006, 0.0011), (x, -0.0107, z), "Dark", rot=(0, a * 1.7, 0), bevel=0.0)
    # The rim is hinged on the left, and shut with a screw on the right.
    b.cyl(0.0050, 0.026, (-0.0880, -0.0600, -0.013), "Brass", segs=10)
    b.box((0.012, 0.010, 0.014), (0.0885, -0.0600, 0), "Brass", bevel=0.002)
    b.lathe([(0.0070, 0), (0.0076, 0.003), (0.0070, 0.010), (0, 0.011)], "BrassOld", loc=(0.0920, -0.0640, 0), rot=FRONT, segs=12)
    dial(b, 0.0750, bk.SHIP, (0, -0.0600, 0), 40)
    words(b, "MISTLUR", 0.0066, (0, -0.0605, 0.0170), "Ink", bold=True)
    b.cyl(0.0030, 0.0004, (0, -0.0602, -0.0230), "Dark", rot=FRONT, segs=10)
    pointer(moving(m, "HourHand", (0, 0, 0)), "spade", 0.040, 0.0110, -0.0625, "HandBlack", 0.010)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "spade", 0.062, 0.0090, -0.0640, "HandBlack", 0.012)
    pointer(moving(m, "SecondHand", (0, 0, 0)), "thin", 0.066, 0.0012, -0.0655, "HandBlue", 0.018)
    save(m, "baro_clock_ship")


def electric():
    """Thin, light, from an office. It hums, and its red hand goes round without a step. Halvtolv Elektra."""
    m = kit.Model("BaroClockElectric")
    b = m.root
    b.lathe([(0.112, 0), (0.128, 0.002), (0.135, 0.012), (0.1355, 0.026), (0.1320, 0.037), (0.1250, 0.0405), (0.1215, 0.0370), (0.1205, 0.0300)], "Tint", rot=FRONT, segs=48)
    b.lathe([(0.1195, 0), (0.1210, 0.0022), (0.1230, 0.0022), (0.1240, 0)], "Steel", loc=(0, -0.0355, 0), rot=FRONT, segs=48)
    dial(b, 0.1215, bk.ELECTRIC, (0, -0.0300, 0), 48)
    words(b, "HALVTOLV", 0.0092, (0, -0.0305, 0.040), "Ink")
    words(b, "Elektra", 0.0082, (0, -0.0305, -0.042), "HandRed")
    b.cyl(0.0090, 0.014, (0, -0.0200, -0.1400), "PlasticGrey", segs=12)
    pointer(moving(m, "HourHand", (0, 0, 0)), "bar", 0.066, 0.0100, -0.0325, "HandBlack", 0.016)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "bar", 0.098, 0.0070, -0.0340, "HandBlack", 0.020)
    pointer(moving(m, "SecondHand", (0, 0, 0)), "thin", 0.104, 0.0018, -0.0355, "HandRed", 0.032)
    save(m, "baro_clock_electric")


def weights():
    """A painted wooden dial with nothing round it, two brass weights on cords and a pendulum that hangs free."""
    m = kit.Model("BaroClockWeights")
    b = m.root
    # The board: square below, and a bow over it.
    board = [(-0.094, -0.098), (0.094, -0.098), (0.094, 0.082)] + arc(0, 0.082, 0.072, 0, 180, 12) + [(-0.094, 0.082)]
    extrude(b, board, -0.088, -0.078, "Bone")
    b.box((0.150, 0.066, 0.140), (0, -0.043, -0.006), "PineOld", bevel=0.001)
    b.box((0.162, 0.076, 0.010), (0, -0.040, 0.068), "PineOld", bevel=0.001)
    dial(b, 0.0890, bk.PAINTED, (0, -0.0886, -0.006), 40)
    # What is painted in the bow and in the corners: a spray and four drops, with a full brush.
    for x, z, rad, mat in ((0, 0.122, 0.0120, "RedPaint"), (-0.022, 0.110, 0.0080, "RedPaint"), (0.022, 0.110, 0.0080, "RedPaint"), (-0.080, 0.070, 0.0065, "RedPaint"), (0.080, 0.070, 0.0065, "RedPaint"), (-0.080, -0.084, 0.0065, "RedPaint"), (0.080, -0.084, 0.0065, "RedPaint")):
        flat(b, ring_disc(x, z, rad, 9), -0.0884, mat)
    for x, z, turn in ((-0.040, 0.112, -70), (0.040, 0.112, 70), (-0.012, 0.139, -35), (0.012, 0.139, 35)):
        a = math.radians(turn)
        flat(b, [(x + 0.013 * (px * math.cos(a) + pz * math.sin(a)), z + 0.013 * (-px * math.sin(a) + pz * math.cos(a))) for px, pz in ((0, -1), (0.45, 0), (0, 1), (-0.45, 0))], -0.0885, "GreenBox")
    h = moving(m, "HourHand", (0, 0, -0.006))
    pointer(h, "spade", 0.050, 0.0125, -0.0905, "Brass", 0.010)
    h2 = moving(m, "MinuteHand", (0, 0, -0.006))
    pointer(h2, "spade", 0.074, 0.0105, -0.0920, "Brass", 0.012)
    for part in (h, h2):
        for v in part.bm.verts:
            v.co.z -= 0.006
    for x, down in ((-0.040, -0.560), (0.040, -0.880)):
        b.cyl(0.0011, -0.075 - down - 0.120, (x, -0.046, down + 0.120), "String", segs=5)
        b.lathe([(0, 0), (0.0175, 0), (0.0185, 0.004), (0.0185, 0.108), (0.0175, 0.112), (0, 0.113)], "Brass", loc=(x, -0.046, down), segs=16)
        b.lathe([(0.0032, 0), (0.0048, 0.0010), (0.0032, 0.0020)], "BrassOld", loc=(x, -0.045, down + 0.118), rot=FRONT, segs=8)
    # The loose ends, each with a ring.
    for x, end in ((-0.022, -0.300), (0.056, -0.205)):
        b.cyl(0.0010, -0.075 - end, (x, -0.040, end), "String", segs=5)
        b.lathe([(0.0055, 0), (0.0072, 0.0012), (0.0055, 0.0024)], "BrassOld", loc=(x, -0.0388, end - 0.007), rot=FRONT, segs=10)
    p = moving(m, "Pendulum", (0, -0.024, 0.0))
    p.cyl(0.0013, 0.385, (0, -0.024, -0.390), "BrassOld", segs=6)
    bob(p, 0, -0.024, -0.402, 0.030, "Brass", 0.009)
    save(m, "baro_clock_weights")


def mantel():
    """A mantel clock from the thirties, shaped like a hat, in birch that has been stained to look like something dearer."""
    m = kit.Model("BaroClockMantel")
    b = m.root
    base = -0.120
    half = [(0.205, base + 0.016), (0.205, base + 0.034), (0.186, base + 0.043), (0.160, base + 0.049), (0.134, base + 0.062), (0.112, base + 0.086), (0.098, base + 0.118)]
    dome = [(0.090, 0.020), (0.076, 0.050), (0.056, 0.074), (0.030, 0.089), (0, 0.094)]
    right = half + dome
    outline = [(-x, z) for x, z in reversed(right[:-1])]
    outline = right + outline
    extrude(b, outline, -0.056, 0.050, "Birch", "Mahogany")
    b.box((0.424, 0.128, 0.016), (0, -0.002, base + 0.008), "Mahogany", bevel=0.004, segs=2)
    # A lighter band let into the front along the foot.
    b.box((0.330, 0.0010, 0.004), (0, -0.0564, base + 0.026), "Bone", bevel=0.0)
    dial(b, 0.0620, bk.MANTEL, (0, -0.0580, 0), 36)
    b.lathe([(0.0610, 0), (0.0610, 0.0060), (0.0650, 0.0110), (0.0700, 0.0070), (0.0715, 0)], "Brass", loc=(0, -0.0560, 0), rot=FRONT, segs=36)
    b.cyl(0.0034, 0.0004, (-0.0240, -0.0582, -0.0160), "Dark", rot=FRONT, segs=10)
    b.cyl(0.0034, 0.0004, (0.0240, -0.0582, -0.0160), "Dark", rot=FRONT, segs=10)
    pointer(moving(m, "HourHand", (0, 0, 0)), "sword", 0.034, 0.0080, -0.0602, "HandBlack", 0.008)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "sword", 0.052, 0.0060, -0.0616, "HandBlack", 0.010)
    save(m, "baro_clock_mantel")


def drop():
    """Eight sides and a paper dial: from a school, or a waiting room. The bob goes past a little window under it."""
    m = kit.Model("BaroClockDrop")
    b = m.root
    # The box behind, and the drop with its pointed foot.
    b.lathe([(0, 0), (0.130, 0), (0.130, 0.055)], "WalnutDark", rot=FRONT, segs=8)
    foot = [(-0.076, -0.120), (-0.076, -0.262), (-0.050, -0.300), (0.050, -0.300), (0.076, -0.262), (0.076, -0.120)]
    extrude(b, foot, -0.060, -0.002, "Oak")
    turn = 22.5
    def corner(rad, i):
        a = math.radians(turn + 45 * i)
        return rad * math.cos(a), rad * math.sin(a)
    for i in range(8):
        for (ra, ya), (rb, yb) in zip([(0.1640, -0.052), (0.1640, -0.066), (0.1560, -0.078), (0.1300, -0.074)], [(0.1640, -0.066), (0.1560, -0.078), (0.1300, -0.074), (0.1170, -0.066)]):
            p, q = corner(ra, i), corner(ra, i + 1)
            s, t = corner(rb, i), corner(rb, i + 1)
            b.poly([(p[0], ya, p[1]), (s[0], yb, s[1]), (t[0], yb, t[1]), (q[0], ya, q[1])][::-1], "Oak")
    b.lathe([(0.1640, 0), (0.1640, 0.052)], "WalnutDark", rot=(90, turn, 0), segs=8)
    dial(b, 0.1170, bk.PAPER, (0, -0.0640, 0), 40)
    b.lathe([(0.1130, 0), (0.1130, 0.0070), (0.1165, 0.0105), (0.1215, 0.0070), (0.1230, 0)], "Brass", loc=(0, -0.0640, 0), rot=FRONT, segs=40)
    for s in (-1, 1):
        b.cyl(0.0042, 0.0005, (s * 0.036, -0.0641, -0.026), "Dark", rot=FRONT, segs=10)
    # The window: a frame, dark behind, and the pane.
    x0, x1, z0, z1 = -0.046, 0.046, -0.272, -0.172
    flat(b, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -0.0604, "Dark")
    for x, z, w, h in ((x0, (z0 + z1) / 2, 0.012, z1 - z0 + 0.012), (x1, (z0 + z1) / 2, 0.012, z1 - z0 + 0.012), (0, z0, x1 - x0, 0.012), (0, z1, x1 - x0, 0.012)):
        b.box((w, 0.014, h), (x, -0.066, z), "WalnutDark", bevel=0.002)
    pointer(moving(m, "HourHand", (0, 0, 0)), "spade", 0.066, 0.0150, -0.0670, "HandBlack", 0.012)
    pointer(moving(m, "MinuteHand", (0, 0, 0)), "spade", 0.096, 0.0120, -0.0690, "HandBlack", 0.016)
    p = moving(m, "Pendulum", (0, 0, -0.040))
    p.box((0.0030, 0.0010, 0.060), (0, -0.0612, -0.190), "BrassOld", bevel=0.0)
    p.lathe([(0, 0.0040), (0.0160, 0.0030), (0.0215, 0)], "Brass", loc=(0, -0.0608, -0.222), rot=FRONT, segs=20)
    save(m, "baro_clock_drop")


def belly(z):
    """Half the width of the tall clock at a height: a foot, a waist, a belly and a neck."""
    points = [(0.00, 0.195), (0.10, 0.195), (0.115, 0.180), (0.30, 0.158), (0.46, 0.158), (0.70, 0.180), (0.93, 0.196), (1.14, 0.180), (1.34, 0.138), (1.50, 0.108), (1.60, 0.102), (1.66, 0.112)]
    for (a, wa), (c, wc) in zip(points, points[1:]):
        if z <= c:
            t = (z - a) / (c - a)
            t = t * t * (3 - 2 * t)
            return wa + (wc - wa) * t
    return points[-1][1]


def tall():
    """The tall clock: older than everything else in the room. Pine, painted grey-blue about 1820 and not since. One second to each beat."""
    m = kit.Model("BaroClockTall")
    b = m.root
    zs = [0.10, 0.115, 0.20, 0.30, 0.38, 0.46, 0.54, 0.62, 0.70, 0.78, 0.86, 0.93, 1.00, 1.07, 1.14, 1.21, 1.28, 1.34, 1.40, 1.45, 1.50, 1.55, 1.60, 1.66]
    right = [(belly(z), z) for z in zs]
    outline = right + [(-x, z) for x, z in reversed(right)]
    extrude(b, outline, -0.205, 0.0, "MoraPaint")
    b.box((0.410, 0.232, 0.100), (0, -0.110, 0.050), "MoraDark", bevel=0.006, segs=2)
    b.box((0.396, 0.222, 0.016), (0, -0.109, 0.108), "MoraPaint", bevel=0.004)
    # The door in its belly: a line round it, a hinge, a key, and a round pane before the bob.
    inner = [(belly(z) - 0.034, z) for z in zs if 0.20 <= z <= 1.42]
    door = inner + [(-x, z) for x, z in reversed(inner)]
    extrude(b, door, -0.213, -0.200, "MoraPaint")
    grown = [(belly(z) - 0.030, z) for z in zs if 0.20 <= z <= 1.42]
    grown[0] = (grown[0][0], 0.196)
    grown[-1] = (grown[-1][0], 1.424)
    flat(b, grown + [(-x, z) for x, z in reversed(grown)], -0.2055, "MoraDark")
    window = 0.815
    flat(b, ring_disc(0, window, 0.062, 28), -0.2134, "Dark")
    b.lathe([(0.0600, 0), (0.0620, 0.0080), (0.0690, 0.0100), (0.0750, 0.0060), (0.0770, 0)], "MoraGold", loc=(0, -0.2126, window), rot=FRONT, segs=30)
    b.cyl(0.0100, 0.0020, (-0.118, -0.2130, 0.98), "BrassOld", rot=FRONT, segs=12)
    b.box((0.0026, 0.0010, 0.0090), (-0.118, -0.2155, 0.978), "Dark", bevel=0.0)
    for z in (0.42, 1.22):
        b.box((0.010, 0.006, 0.036), (belly(z) - 0.030, -0.212, z), "Iron", bevel=0.001)
    # The hood: round, on two scrolls, with a crown.
    cz = 1.850
    b.box((0.262, 0.226, 0.018), (0, -0.108, 1.664), "MoraPaint", bevel=0.005)
    head = [(0.200 * math.cos(math.radians(a)), cz + 0.200 * math.sin(math.radians(a))) for a in range(-38, 219, 8)]
    outline = [(-0.118, 1.672), (0.118, 1.672), (0.150, 1.700)] + head + [(-0.150, 1.700)]
    extrude(b, outline, -0.222, 0.0, "MoraPaint")
    b.lathe([(0.1540, 0), (0.1560, 0.018), (0.1680, 0.026), (0.1860, 0.022), (0.1960, 0.008), (0.1980, 0)], "MoraPaint", loc=(0, -0.2215, cz), rot=FRONT, segs=44)
    b.lathe([(0.1480, 0), (0.1500, 0.0140), (0.1560, 0.0160), (0.1580, 0.0100)], "MoraGold", loc=(0, -0.2215, cz), rot=FRONT, segs=44)
    crown = [(-0.105, 2.020), (0.105, 2.020), (0.088, 2.052), (0.052, 2.060), (0.040, 2.092), (0.016, 2.104), (0, 2.138), (-0.016, 2.104), (-0.040, 2.092), (-0.052, 2.060), (-0.088, 2.052)]
    extrude(b, crown, -0.200, -0.176, "MoraPaint")
    b.lathe([(0, 0.004), (0.016, 0.003), (0.020, 0)], "MoraGold", loc=(0, -0.200, 2.062), rot=FRONT, segs=14)
    dial(b, 0.1500, bk.TALL, (0, -0.2235, cz), 48)
    words(b, "Hudiksvall", 0.0150, (0, -0.2240, cz - 0.052), "Ink")
    for s in (-1, 1):
        b.cyl(0.0052, 0.0005, (s * 0.044, -0.2237, cz - 0.022), "Dark", rot=FRONT, segs=10)
    for name, kind, length, wide, y, tail in (("HourHand", "ring", 0.086, 0.0190, -0.2270, 0.018), ("MinuteHand", "ring", 0.128, 0.0150, -0.2295, 0.022)):
        part = moving(m, name, (0, 0, cz))
        pointer(part, kind, length, wide, y, "HandBlack", tail)
        for v in part.bm.verts:
            v.co.z += cz
    p = moving(m, "Pendulum", (0, 0, window + 0.994))
    p.lathe([(0, 0.0036), (0.030, 0.0028), (0.040, 0)], "Brass", loc=(0, -0.2138, window), rot=FRONT, segs=24)
    p.box((0.0050, 0.0008, 0.058), (0, -0.2140, window + 0.040), "BrassOld", bevel=0.0)
    save(m, "baro_clock_tall")


# ---------------------------------------------------------------- what the room is named after

def _glass(b, radius, y, rim, style=bk.GLASS, mat="Brass"):
    dial(b, radius, style, (0, y, 0), 36)
    b.lathe([(radius - 0.002, 0), (radius - 0.002, rim), (radius + 0.004, rim + 0.003), (radius + 0.009, rim * 0.6), (radius + 0.010, 0)], mat, loc=(0, y + 0.0015, 0), rot=FRONT, segs=36)
    if style != bk.GLASS:
        return
    for text, turn in (("STORM", -118), ("REGN", -72), ("OSTADIGT", -18), ("VACKERT", 44), ("TORRT", 104)):
        a = math.radians(turn)
        words(b, text, radius * 0.098, (radius * 0.42 * math.sin(a), y - 0.0005, radius * 0.42 * math.cos(a)), "Ink", rot=(0, turn, 0))


def _needles(m, radius, y):
    n = moving(m, "Needle", (0, 0, 0))
    pointer(n, "thin", radius * 0.84, radius * 0.022, y - 0.0030, "HandBlue", radius * 0.34)
    s = moving(m, "SetHand", (0, 0, 0))
    pointer(s, "thin", radius * 0.80, radius * 0.018, y - 0.0048, "Brass", radius * 0.22)


def aneroid():
    """A round one in brass, for a boat. Mistlur."""
    m = kit.Model("BaroAneroid")
    b = m.root
    b.lathe([(0.055, 0), (0.0830, 0), (0.0830, 0.004), (0.0790, 0.008), (0.0720, 0.010), (0.0720, 0.034), (0.0765, 0.038), (0.0765, 0.043), (0.0700, 0.045), (0.0680, 0.040)], "Brass", rot=FRONT, segs=36)
    b.lathe([(0.0080, 0), (0.0112, 0.0022), (0.0080, 0.0044)], "Brass", loc=(0, -0.004, 0.0890), rot=FRONT, segs=12)
    dial(b, 0.0690, bk.GLASS, (0, -0.0370, 0), 36)
    for text, turn in (("REGN", -72), ("OSTADIGT", -18), ("VACKERT", 44)):
        a = math.radians(turn)
        words(b, text, 0.0070, (0.029 * math.sin(a), -0.0375, 0.029 * math.cos(a)), "Ink", rot=(0, turn, 0))
    words(b, "MISTLUR", 0.0062, (0, -0.0375, -0.0280), "Ink", bold=True)
    b.cyl(0.0040, 0.006, (0, -0.0440, 0), "BrassOld", rot=FRONT, segs=10)
    _needles(m, 0.0690, -0.0370)
    save(m, "baro_aneroid")


def banjo():
    """The long kind: a thermometer in its neck and a dial in its belly. Mahogany."""
    m = kit.Model("BaroBanjo")
    b = m.root
    right = [(0.020, -0.128), (0.060, -0.108), (0.092, -0.066), (0.102, 0.0), (0.092, 0.056), (0.064, 0.098), (0.040, 0.128), (0.032, 0.170), (0.032, 0.330), (0.040, 0.372), (0.058, 0.392), (0.058, 0.408), (0.036, 0.412), (0.022, 0.440), (0.008, 0.468)]
    outline = right + [(-x, z) for x, z in reversed(right)]
    extrude(b, outline, -0.022, -0.002, "Mahogany")
    b.lathe([(0, 0), (0.010, 0.004), (0.013, 0.012), (0, 0.020)], "Mahogany", loc=(0, -0.012, -0.146), segs=10)
    _glass(b, 0.0700, -0.0300, 0.008)
    # The thermometer: a silvered plate, a glass tube and what is in it, at sixteen degrees.
    b.box((0.032, 0.003, 0.176), (0, -0.0232, 0.250), "Bone", bevel=0.001)
    b.cyl(0.0022, 0.150, (0, -0.0262, 0.176), "Steel", segs=6)
    b.cyl(0.0011, 0.078, (0, -0.0286, 0.178), "HandRed", segs=5)
    b.lathe([(0, 0), (0.0045, 0.003), (0.0045, 0.007), (0, 0.010)], "HandRed", loc=(0, -0.0262, 0.170), segs=8)
    for k in range(15):
        b.box((0.006 if k % 5 == 0 else 0.0036, 0.0003, 0.0007), (-0.0095, -0.0249, 0.186 + 0.0095 * k), "Ink", bevel=0.0)
        b.box((0.006 if k % 5 == 0 else 0.0036, 0.0003, 0.0007), (0.0095, -0.0249, 0.186 + 0.0095 * k), "Ink", bevel=0.0)
    _needles(m, 0.0700, -0.0300)
    save(m, "baro_banjo")


def carved():
    """Somebody's wedding present: carved oak round a dial, with a rope cut into the rim."""
    m = kit.Model("BaroCarved")
    b = m.root
    b.lathe([(0, 0), (0.106, 0), (0.112, 0.008), (0.108, 0.020), (0.094, 0.026), (0.080, 0.024)], "Oak", rot=FRONT, segs=36)
    n = 40
    for i in range(n):
        a = math.tau * i / n
        b.box((0.0130, 0.010, 0.0062), (0.1055 * math.cos(a), -0.0210, 0.1055 * math.sin(a)), "WalnutDark", rot=(0, -math.degrees(a) + 38, 0), bevel=0.002)
    top = [(-0.070, 0.092), (0.070, 0.092), (0.058, 0.118), (0.030, 0.124), (0.020, 0.146), (0, 0.158), (-0.020, 0.146), (-0.030, 0.124), (-0.058, 0.118)]
    extrude(b, top, -0.022, -0.002, "Oak")
    extrude(b, [(-x * 0.8, -z + 0.010) for x, z in top], -0.020, -0.002, "Oak")
    for s in (-1, 1):
        b.lathe([(0, 0.004), (0.010, 0.003), (0.013, 0)], "WalnutDark", loc=(s * 0.030, -0.022, 0.110), rot=FRONT, segs=10)
    b.lathe([(0, 0.004), (0.010, 0.003), (0.013, 0)], "WalnutDark", loc=(0, -0.022, 0.134), rot=FRONT, segs=10)
    _glass(b, 0.0740, -0.0280, 0.007)
    _needles(m, 0.0740, -0.0280)
    save(m, "baro_carved")


def hygrometer():
    """The one that says how damp it is. It is never the same twice, and hangs over the coffee machine."""
    m = kit.Model("BaroHygrometer")
    b = m.root
    b.lathe([(0.040, 0), (0.0610, 0), (0.0630, 0.004), (0.0630, 0.020), (0.0590, 0.024), (0.0540, 0.022)], "SteelDark", rot=FRONT, segs=32)
    dial(b, 0.0560, bk.DAMP, (0, -0.0200, 0), 32)
    words(b, "HYGROMETER", 0.0068, (0, -0.0205, -0.0270), "Ink")
    words(b, "%", 0.0140, (0, -0.0205, 0.0170), "Ink", bold=True)
    b.lathe([(0.0055, 0), (0.0080, 0.0016), (0.0055, 0.0032)], "Steel", loc=(0, -0.004, 0.0680), rot=FRONT, segs=10)
    n = moving(m, "Needle", (0, 0, 0))
    pointer(n, "thin", 0.0470, 0.0016, -0.0228, "HandRed", 0.016)
    save(m, "baro_hygrometer")


def shelf_mantel():
    """The shelf two of them stand on: a board on two brackets out of an old staircase. Its top is the origin."""
    m = kit.Model("BaroShelfMantel")
    b = m.root
    b.box((0.98, 0.190, 0.022), (0, -0.095, -0.011), "Walnut", bevel=0.003, segs=2)
    for x in (-0.40, 0.37):
        side = [(0, -0.022), (-0.165, -0.022), (-0.160, -0.040), (-0.110, -0.052), (-0.070, -0.090), (-0.050, -0.150), (-0.020, -0.180), (0, -0.182)]
        # Sawn out of a board that stands on end: the outline lies in y and z.
        b.xform = kit.Matrix.Translation((x, 0, 0)) @ kit.Matrix.Rotation(math.radians(-90), 4, "Z")
        extrude(b, sorted_way([(-p, z) for p, z in side]), -0.012, 0.012, "Walnut")
        b.xform = kit.Matrix.Identity(4)
    save(m, "baro_shelf_mantel")


def sorted_way(pts):
    """The same outline, anticlockwise."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    return pts if area > 0 else pts[::-1]


bk.run([station, regulator, cuckoo, enamel, ship, electric, weights, mantel, drop, tall, aneroid, banjo, carved, hygrometer, shelf_mantel])
