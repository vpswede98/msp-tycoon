"""What lies on the bench on the start screen. Exports start_binder.glb, start_binder_new.glb, start_radio.glb, start_pad.glb, start_sign.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_start_things.py

start_binder.glb      A lever-arch binder for A4, used. The origin is under the middle of it, and the back with the finger hole faces the front (-Y).
                      The material StartBinderBack gets another colour for each in the scene. Marker: Tape, the middle of the strip that is written on.
start_binder_new.glb  The same kind, bought last week: nothing in it, the printed card still white, the lever sheet loose inside.
start_radio.glb       A small mains radio for a workshop, with two knobs. Object KnobRight turns by itself (its axis is Y).
start_pad.glb         A squared pad with a network half drawn on it, and a pencil. Origin at the bottom centre, read from -Y.
start_sign.glb        The first sign: a planed board painted white, with two screws. Marker: Letters, the left end of the line the letters stand on.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "StartBinderBack": ("#2E3B47", 0.0, 0.62, 0.0, 1.0),
    "StartBinderSide": ("#7D7F7C", 0.0, 0.85, 0.0, 1.0),
    "StartBinderEdge": ("#8E9290", 0.85, 0.42, 0.0, 1.0),
    "StartCard": ("#D8D2C0", 0.0, 0.85, 0.0, 1.0),
    "StartRadioShell": ("#3A3D3B", 0.0, 0.55, 0.0, 1.0),
    "StartRadioFront": ("#A8A595", 0.1, 0.5, 0.0, 1.0),
    "StartRadioDial": ("#E9D7A4", 0.0, 0.35, 0.55, 1.0),
    "StartPaint": ("#D3CEC0", 0.0, 0.6, 0.0, 1.0),
    "StartPaintThin": ("#B9AC90", 0.0, 0.75, 0.0, 1.0),
    "StartPencil": ("#B7862B", 0.0, 0.45, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)
WIDE, DEEP, HIGH = 0.078, 0.286, 0.318
BOARD = 0.0026


def binder(name, file, sheets, worn):
    m = kit.Model(name)
    b = m.root
    y0 = -DEEP / 2
    # Two covers and the back. The covers stand a little open: there is a lever in it.
    for side in (-1, 1):
        b.box((BOARD, DEEP - 0.004, HIGH), (side * (WIDE / 2 - BOARD / 2), 0.002, HIGH / 2), "StartBinderSide", rot=(0, 0, side * -0.5), bevel=0.0008)
        # Thin steel along the bottom edge, where it is pushed in and out of a shelf.
        b.box((BOARD + 0.0012, DEEP * 0.82, 0.0050), (side * (WIDE / 2 - BOARD / 2), 0.012, 0.0023), "StartBinderEdge", rot=(0, 0, side * -0.5), bevel=0.0004)
        # The cloth of the back goes round the corner and a bit along the side.
        b.box((0.0008, 0.030, HIGH - 0.0012), (side * (WIDE / 2 + 0.0002), y0 + 0.0168, HIGH / 2), "StartBinderBack", bevel=0.0)
    b.box((WIDE, BOARD, HIGH), (0, y0 + BOARD / 2, HIGH / 2), "StartBinderBack", bevel=0.0011, segs=2)
    # The finger hole with its ring.
    b.lathe([(0.0098, 0.0), (0.0098, 0.0016), (0.0112, 0.0022), (0.0132, 0.0012), (0.0136, 0.0)], "StartBinderEdge", loc=(0, y0 + 0.0002, 0.058), rot=(90, 0, 0), segs=28)
    b.cyl(0.0099, 0.0006, (0, y0 + 0.0001, 0.058), "PortCavity", rot=(90, 0, 0), segs=28)
    # The printed card on the back, with lines nobody has filled in.
    if worn:
        b.box((0.056, 0.0006, 0.150), (0.0006, y0 - 0.0001, 0.198), "StartCard", rot=(0, 0.5, 0), bevel=0.0)
        b.box((0.012, 0.0007, 0.004), (0.0225, y0 - 0.0003, 0.1245), "Greyboard", rot=(0, 24, 0), bevel=0.0)
    else:
        b.box((0.056, 0.0006, 0.190), (0, y0 - 0.0001, 0.190), "StickerWhite", bevel=0.0)
        for z in (0.115, 0.128):
            b.box((0.046, 0.0002, 0.0006), (0, y0 - 0.0005, z), "PrintLight", bevel=0.0)
    for z in (0.105, 0.271):
        b.cyl(0.0022, 0.0008, (0.031, y0 + 0.0001, z), "StartBinderEdge", rot=(90, 0, 0), segs=10)
    # What is in it, not squared up.
    room = WIDE - 2 * BOARD - 0.004
    left = -room / 2
    for i, (thick, mat, dz, dy) in enumerate(sheets):
        b.box((thick, 0.210, 0.297), (left + thick / 2, 0.018 + dy, 0.008 + 0.297 / 2 + dz), mat, rot=(0, 0, 0.3 * (-1) ** i), bevel=0.0004)
        left += thick + 0.0007
    # Two arches of the mechanism, seen from above.
    for y in (-0.052, 0.028):
        b.tube([(-0.024, y0 + 0.030, HIGH / 2 + y), (-0.014, y0 + 0.052, HIGH / 2 + y), (0.010, y0 + 0.054, HIGH / 2 + y), (0.024, y0 + 0.030, HIGH / 2 + y)], 0.0016, "StartBinderEdge", segs=6)
    m.marker("Tape", (0, y0 - 0.0012, 0.200))
    m.export(os.path.join(OUT, file))


binder("StartBinder", "start_binder.glb", [(0.014, "CopyPaper", 0.0, 0.0), (0.0012, "StadsnatGreen", 0.001, 0.007), (0.011, "Paper", -0.001, 0.002),
                                            (0.0010, "PrintRed", 0.0015, 0.007), (0.019, "CopyPaper", 0.0, -0.001), (0.004, "CarbonYellow", -0.002, 0.004)], True)
binder("StartBinderNew", "start_binder_new.glb", [(0.0016, "CopyPaper", 0.0, 0.0)], False)

# ---- The radio ----
m = kit.Model("StartRadio")
r = m.root
W, D, H = 0.232, 0.074, 0.138
r.box((W, D, H), (0, 0, H / 2 + 0.004), "StartRadioShell", bevel=0.007, segs=3)
face = -D / 2
r.box((W - 0.016, 0.0030, H - 0.018), (0, face - 0.0004, H / 2 + 0.004), "StartRadioFront", bevel=0.0012)
# Slots in front of the speaker. One is bent: something fell against it.
for i in range(11):
    z = 0.027 + i * 0.0084
    r.box((0.104, 0.0012, 0.0030), (-0.048, face - 0.0019, z), "PortCavity", rot=(0, 0.0 if i != 6 else 0.9, 0), bevel=0.0)
# The dial: a lit window, numbers, and the needle a little beside a station.
r.box((0.086, 0.0016, 0.034), (0.060, face - 0.0018, 0.106), "StartRadioShell", bevel=0.0006)
r.box((0.080, 0.0010, 0.028), (0.060, face - 0.0024, 0.106), "StartRadioDial", bevel=0.0)
kit.TEXT_STEPS = 4
for i, number in enumerate(("88", "92", "96", "100", "104", "108")):
    x = 0.027 + i * 0.0132
    r.text(number, 0.0056, (x, face - 0.0031, 0.1125), "PrintDark")
    r.box((0.0004, 0.0002, 0.0040), (x, face - 0.0030, 0.1050), "PrintDark", bevel=0.0)
for i in range(26):
    r.box((0.0003, 0.0002, 0.0022), (0.027 + i * 0.00264, face - 0.0030, 0.1040), "PrintDark", bevel=0.0)
r.box((0.0010, 0.0004, 0.0250), (0.0468, face - 0.0033, 0.1060), "PrintRed", bevel=0.0)
r.text("SOLVIK", 0.0088, (0.0415, face - 0.0021, 0.0790), "PrintDark", bold=True)
r.text("FM  AM", 0.0046, (0.0850, face - 0.0021, 0.0790), "PrintDark")
# Two knobs. The left one has lost its cap and has a turn of tape instead.
for name, x, mat in (("KnobLeft", 0.037, "StartRadioShell"), ("KnobRight", 0.085, "StartRadioShell")):
    k = m.part(name)
    k.lathe([(0, 0), (0.0165, 0), (0.0168, 0.002), (0.0150, 0.0140), (0.0135, 0.0152), (0, 0.0152)], mat, loc=(x, face - 0.0018, 0.045), rot=(90, 0, 0), segs=26)
    for a in range(0, 360, 20):
        t = math.radians(a)
        k.box((0.0011, 0.0110, 0.0011), (x + 0.0160 * math.cos(t), face - 0.0095, 0.045 + 0.0160 * math.sin(t)), mat, rot=(0, -a, 0), bevel=0.0)
    if name == "KnobLeft":
        k.cyl(0.0137, 0.0008, (x, face - 0.0166, 0.045), "MaskingTape", rot=(90, 0, 0), segs=26)
        k.box((0.0012, 0.0004, 0.0100), (x + 0.004, face - 0.0176, 0.0510), "PrintDark", rot=(0, 38, 0), bevel=0.0)
    else:
        k.box((0.0014, 0.0004, 0.0090), (x - 0.0052, face - 0.0171, 0.0500), "PrintLight", rot=(0, -46, 0), bevel=0.0)
for x in (0.026, 0.096):
    r.text("volume" if x < 0.05 else "tuning", 0.0042, (0.037 if x < 0.05 else 0.085, face - 0.0021, 0.0215), "PrintDark")
# Handle on top, folded to the back, and the rod, pulled out and a little bent.
r.tube([(-0.090, 0.004, H + 0.003), (-0.090, 0.010, H + 0.017), (-0.078, 0.014, H + 0.024), (0.078, 0.014, H + 0.024), (0.090, 0.010, H + 0.017), (0.090, 0.004, H + 0.003)], 0.0042, "StartRadioShell", segs=8)
r.cyl(0.0048, 0.010, (0.098, 0.022, H + 0.002), "StartBinderEdge", segs=12)
r.tube([(0.098, 0.022, H + 0.010), (0.112, 0.026, H + 0.085), (0.123, 0.028, H + 0.150)], 0.0021, "StartBinderEdge", segs=8, smooth=False)
r.tube([(0.123, 0.028, H + 0.150), (0.139, 0.030, H + 0.222), (0.146, 0.030, H + 0.268)], 0.0014, "StartBinderEdge", segs=8, smooth=False)
r.cyl(0.0026, 0.005, (0.146, 0.030, H + 0.266), "StartBinderEdge", rot=(0, 9, 0), segs=10)
# Paint from the time the ceiling was done.
r.cyl(0.0024, 0.0003, (-0.094, -0.012, H + 0.0040), "PaintDrip", segs=9)
r.cyl(0.0014, 0.0003, (-0.083, 0.009, H + 0.0040), "PaintDrip", segs=8)
r.cyl(0.0010, 0.0003, (-0.099, 0.012, H + 0.0040), "PaintDrip", segs=8)
for x in (-0.09, 0.09):
    for y in (-0.024, 0.024):
        r.cyl(0.007, 0.0045, (x, y, 0), "RubberBlack", segs=12)
m.export(os.path.join(OUT, "start_radio.glb"))

# ---- The squared pad ----
m = kit.Model("StartPad")
p = m.root
PW, PL, PT = 0.210, 0.297, 0.0085
p.box((PW, PL, PT), (0, 0, PT / 2), "CopyPaper", bevel=0.0006)
p.box((PW + 0.0008, 0.030, PT + 0.0008), (0, PL / 2 - 0.0148, PT / 2 + 0.0001), "CalendarBlue", bevel=0.0006)
p.box((PW + 0.0006, PL + 0.0006, 0.0014), (0, 0, 0.0007), "Greyboard", bevel=0.0004)
top = PT + 0.0002
for i in range(1, 42):
    p.box((0.00034, PL - 0.032, 0.0001), (-PW / 2 + i * 0.005, -0.0150, top), "NoteSquares", bevel=0.0)
for i in range(1, 53):
    p.box((PW, 0.00034, 0.0001), (0, -PL / 2 + i * 0.005, top), "NoteSquares", bevel=0.0)
ink = top + 0.0002


def line(points, wide=0.0009):
    for (ax, ay), (bx, by) in zip(points[:-1], points[1:]):
        long = math.hypot(bx - ax, by - ay)
        p.box((long + wide * 0.7, wide, 0.0001), ((ax + bx) / 2, (ay + by) / 2, ink), "PenBlue", rot=(0, 0, math.degrees(math.atan2(by - ay, bx - ax))), bevel=0.0)


def ring(x, y, w, h, wobble=0.0):
    line([(x - w / 2, y - h / 2), (x + w / 2 + wobble, y - h / 2 + 0.0006), (x + w / 2, y + h / 2), (x - w / 2 - 0.0007, y + h / 2 - wobble), (x - w / 2 + 0.0003, y - h / 2 - 0.0012)])


# A router, a switch and three machines. The third is only begun.
circle = [(0.004 + 0.017 * math.cos(a * math.pi / 9), 0.073 + 0.0165 * math.sin(a * math.pi / 9)) for a in range(19)]
line(circle)
line([(-0.005, 0.073), (0.013, 0.0735)])
line([(0.004, 0.064), (0.0045, 0.082)])
line([(0.004, 0.0560), (0.0052, 0.0300)])
ring(0.004, 0.0215, 0.062, 0.0165, 0.0010)
line([(-0.018, 0.0220), (-0.004, 0.0222)])
line([(0.012, 0.0208), (0.026, 0.0214)])
line([(-0.016, 0.0130), (-0.055, -0.0240)])
line([(0.005, 0.0130), (0.004, -0.0270)])
line([(0.024, 0.0132), (0.061, -0.0215)])
ring(-0.057, -0.0350, 0.032, 0.0215, -0.0008)
ring(0.004, -0.0385, 0.031, 0.0220, 0.0012)
line([(0.048, -0.0465), (0.0475, -0.0235), (0.079, -0.0228)])
for x, y in ((-0.057, -0.0540), (0.004, -0.0580)):
    line([(x - 0.013, y), (x - 0.006, y + 0.0004), (x + 0.001, y - 0.0003), (x + 0.012, y + 0.0003)], 0.0007)
# The pencil lies where it was put down.
a = -34.0
pencil = m.part("Pencil")
pencil.xform = kit._matrix((0.052, -0.092, PT + 0.0040), (0, 90, a))
pencil.lathe([(0, -0.072), (0.0008, -0.070), (0.0036, -0.054), (0.0036, 0.066), (0, 0.066)], "StartPencil", segs=6)
pencil.lathe([(0.0009, -0.0702), (0.0037, -0.0545)], "Pine", segs=12)
pencil.lathe([(0, -0.0735), (0.0009, -0.0700)], "PrintDark", segs=8)
pencil.cyl(0.0038, 0.007, (0, 0, 0.064), "PencilRed", segs=12)
m.export(os.path.join(OUT, "start_pad.glb"))

# ---- The sign ----
m = kit.Model("StartSign")
s = m.root
SW, SH, ST = 0.800, 0.172, 0.021
s.box((SW, ST, SH), (0, -ST / 2, 0), "StartPaint", bevel=0.0028, segs=2)
# The brush missed the lower edge at one end, and a knot has come through.
s.box((0.120, 0.0004, 0.011), (-0.336, -ST - 0.0001, -0.0765), "StartPaintThin", rot=(0, 1.4, 0), bevel=0.0)
s.box((0.050, 0.0004, 0.006), (-0.252, -ST - 0.0001, -0.0800), "StartPaintThin", rot=(0, -2.0, 0), bevel=0.0)
s.cyl(0.0085, 0.0003, (0.258, -ST, 0.0640), "StartPaintThin", rot=(90, 0, 0), segs=14)
s.cyl(0.0048, 0.0004, (0.2590, -ST, 0.0632), "StartCard", rot=(90, 0, 0), segs=12)
for x, z, turn in ((-0.380, 0.004, 20), (0.381, -0.003, 74)):
    s.lathe([(0, 0), (0.0058, 0), (0.0052, 0.0014), (0.003, 0.0022), (0, 0.0023)], "ScrewZinc", loc=(x, -ST, z), rot=(90, 0, 0), segs=16)
    for more in (0, 90):
        s.box((0.0060, 0.0004, 0.0010), (x, -ST - 0.0024, z), "PortCavity", rot=(0, turn + more, 0), bevel=0.0)
# Pencil lines to put the letters on, and nobody rubbed them out.
for z in (-0.0450, 0.0520):
    s.box((0.72, 0.0002, 0.0007), (0.002, -ST - 0.0001, z), "PrintLight", rot=(0, 0.12, 0), bevel=0.0)
m.marker("Letters", (-0.352, -ST - 0.0004, -0.0450))
m.export(os.path.join(OUT, "start_sign.glb"))
