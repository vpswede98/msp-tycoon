"""The owner's mobile phone: a Lärka 130, the cheapest one with a number of its own. Exports mobile.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_mobile.py

105 x 46 x 14 mm, lying on its back. The origin is the middle of its underside, the screen
looks up and the top end is toward -Y (+Z in Godot). It is drawn below with the top end
toward +Y, the way one holds it, and turned round once by TURN.

Objects: MobileBody, and below it
  Paint      the painted shell. UV.x is how much an edge sticks out, UV.y how near a corner is:
             game/devices/mobile_view.gd wears the paint off by them.
  Screen     the display, a quad with UV 0..1.
  KeyPrint   the figures on the keys, KeyWorn the bare 5. Light comes through them.
Markers: Label (on the strip of tape, its top edge toward the keys), Glow (over the display).
"""
import math
import os
import sys

import bmesh
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.TEXT_STEPS = 3
kit.MATERIALS.update({
    "MobilePaint": ("#34434F", 0.25, 0.38, 0.0, 1.0),
    "MobileBack": ("#26282A", 0.0, 0.6, 0.0, 1.0),
    "MobileSeam": ("#0E0F10", 0.0, 0.9, 0.0, 1.0),
    "MobileLens": ("#0C0E10", 0.0, 0.16, 0.0, 1.0),
    "MobileLcd": ("#2A3029", 0.0, 0.2, 0.0, 1.0),
    "MobileKey": ("#8F9394", 0.3, 0.42, 0.0, 1.0),
    "MobileKeyPrint": ("#25292B", 0.0, 0.6, 0.0, 1.0),
    "MobileKeyBare": ("#C9C2A6", 0.0, 0.5, 0.0, 1.0),
    "MobileGreen": ("#2F6B45", 0.0, 0.5, 0.0, 1.0),
    "MobileRed": ("#96382C", 0.0, 0.5, 0.0, 1.0),
    "MobileSilver": ("#A9ADAE", 0.3, 0.45, 0.0, 1.0),
    "MobileScratch": ("#8B9296", 0.0, 0.7, 0.0, 0.2),
    "MaskingTape": ("#D8C79A", 0.0, 0.85, 0.0, 1.0),
})
MM = 0.001
W, L = 46.0, 105.0
FACE = 13.0          # the front of the shell, mm over the bench
KEY_TOP = 14.0
TURN = Matrix.Rotation(math.pi, 4, "Z")
FLAT = (-90, 0, 0)   # lying, read from the bottom end


def outline(inset, steps=9):
    """The shape from above, anticlockwise: rounder at the bottom, both ends a little bowed.

    Every point comes with how near the middle of a corner it is, 0 to 1.
    """
    points = []
    for cx, cy, r, start in ((1, 1, 9.5, 0), (-1, 1, 9.5, 90), (-1, -1, 14.0, 180), (1, -1, 14.0, 270)):
        for i in range(steps + 1):
            a = math.radians(start + 90.0 * i / steps)
            rr = max(r - inset, 1.0)
            x = cx * (W / 2 - r) + rr * math.cos(a)
            y = cy * (L / 2 - 1.2 - r) + rr * math.sin(a)
            points.append((x, y, math.sin(math.pi * i / steps)))
        # the end or the side in between, in four pieces
        for i in range(1, 5):
            points.append(None)
    out = []
    count = len(points)
    for i, p in enumerate(points):
        if p is None:
            j = i
            while points[j] is None:
                j -= 1
            k = i
            while points[k % count] is None:
                k += 1
            a, b = points[j], points[k % count]
            t = (i - j) / (k - j)
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, 0.0)
        # The ends bow out 1.2 mm in the middle.
        x, y, c = p
        bow = 1.2 * (1.0 - min(abs(x) / (W / 2), 1.0) ** 2) * (1 if y > 0 else -1) * min(abs(y) / (L / 2 - 6), 1.0) ** 8
        out.append((x, y + bow, c))
    return out


def shell(part, mat, rings, top, bottom):
    """rings: (inset, height, how much the edge sticks out)."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rows = []
    for inset, z, edge in rings:
        rows.append([(tmp.verts.new((x * MM, y * MM, z * MM)), edge, c) for x, y, c in outline(inset)])

    def face(corners):
        f = tmp.faces.new([v[0] for v in corners])
        for loop, v in zip(f.loops, corners):
            loop[uv].uv = (v[1], 1.0 - v[2])     # glTF turns V over
    for a, b in zip(rows[:-1], rows[1:]):
        for j in range(len(a)):
            k = (j + 1) % len(a)
            face((a[j], a[k], b[k], b[j]))
    if top:
        face(rows[-1])
    if bottom:
        face(list(reversed(rows[0])))
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def slab(part, w, h, r, x, y, lo, hi, mat, bevel=0.35, turn=0.0, steps=5):
    """A flat piece with round corners, its top edge broken. Millimetres."""
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rows = []
    for inset, z in ((0.0, lo), (0.0, hi - bevel), (bevel * 0.35, hi - bevel * 0.3), (bevel, hi)):
        row = []
        for cx, cy, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for i in range(steps + 1):
                a = math.radians(start + 90.0 * i / steps)
                row.append(tmp.verts.new(((cx * (w / 2 - r) + (r - inset) * math.cos(a)) * MM,
                                          (cy * (h / 2 - r) + (r - inset) * math.sin(a)) * MM, z * MM)))
        rows.append(row)
    for a, b in zip(rows[:-1], rows[1:]):
        for j in range(len(a)):
            k = (j + 1) % len(a)
            tmp.faces.new((a[j], a[k], b[k], b[j]))
    tmp.faces.new(rows[-1])
    part._merge(tmp, mat, (x * MM, y * MM, 0), (0, 0, turn))


def flat_poly(part, points, x, y, z, mat, turn=0.0):
    part.poly([(px * MM, py * MM, 0) for px, py in points], mat, (x * MM, y * MM, z * MM), (0, 0, turn))


def write(part, body, size, x, y, z, mat, turn=0.0, **more):
    part.text(body, size * MM, (x * MM, y * MM, z * MM), mat, rot=(-90, 0, turn), **more)


def handset(part, x, y, z, mat, turn):
    """A receiver seen from the side: a bow with two thick ends."""
    up = [(-2.2, -0.75), (-1.0, -0.75), (-0.85, 0.05), (0.85, 0.05), (1.0, -0.75), (2.2, -0.75), (2.2, 0.15),
          (1.5, 0.8), (0.6, 1.0), (-0.6, 1.0), (-1.5, 0.8), (-2.2, 0.15)]
    # Three convex pieces, so nothing depends on how a bent face is cut up.
    for ids in ((0, 1, 2, 10, 11), (2, 3, 7, 8, 9, 10), (3, 4, 5, 6, 7)):
        flat_poly(part, [up[i] for i in ids], x, y, z, mat, turn)


def scratch(part, points, width, z):
    """A hair on the glass, thinner toward both ends."""
    last = len(points) - 1
    for i in range(last):
        (x1, y1), (x2, y2) = points[i], points[i + 1]
        d = math.hypot(x2 - x1, y2 - y1)
        nx, ny = -(y2 - y1) / d, (x2 - x1) / d
        w1 = width * (0.15 + 0.85 * math.sin(math.pi * i / last)) / 2
        w2 = width * (0.15 + 0.85 * math.sin(math.pi * (i + 1) / last)) / 2
        flat_poly(part, [(x1 - nx * w1, y1 - ny * w1), (x2 - nx * w2, y2 - ny * w2),
                         (x2 + nx * w2, y2 + ny * w2), (x1 + nx * w1, y1 + ny * w1)], 0, 0, z, "MobileScratch")


m = kit.Model("MobileBody")
body = m.root
paint = m.part("Paint")
screen = m.part("Screen", weighted=False)
prints = m.part("KeyPrint", weighted=False)
bare = m.part("KeyWorn", weighted=False)
marks = m.part("Scratches", weighted=False)
for part in (body, paint, screen, prints, bare, marks):
    part.xform = TURN

# ---- The shell: a dark back that lies on the bench, the seam, and the painted front ----
shell(body, "MobileBack", [(4.6, 0.0, 0), (2.6, 0.35, 0), (1.1, 1.5, 0), (0.25, 3.6, 0), (0.0, 5.7, 0), (0.25, 5.95, 0)], False, True)
shell(body, "MobileSeam", [(0.55, 5.7, 0), (0.55, 6.5, 0)], False, False)
shell(paint, "MobilePaint", [(0.25, 6.25, 0.25), (0.0, 6.5, 0.35), (0.0, 9.0, 0.45), (0.35, 10.9, 0.75), (1.0, 12.1, 1.0),
                             (1.9, 12.75, 0.95), (3.0, FACE, 0.6), (4.6, FACE, 0.1), (6.5, FACE, 0.0)], True, False)

# ---- The glass, the display in it and the maker's name ----
LENS_Y, LENS_H = 26.5, 33.0
slab(body, 37.0, LENS_H, 4.0, 0, LENS_Y, 12.6, FACE + 0.22, "MobileLens", bevel=0.3, steps=7)
LCD_W, LCD_H, LCD_Y = 30.0, 20.3, 23.4
GLASS = FACE + 0.22
screen.quad(LCD_W * MM, LCD_H * MM, (0, LCD_Y * MM, (GLASS + 0.03) * MM), "MobileLcd", rot=FLAT)
# lärka: a lark on a wire. The two dots over the a are the birds, and one of them is just leaving.
write(body, "larka", 4.3, 0, 37.6, GLASS + 0.03, "MobileSilver", bold=True)
AX = -1.42
flat_poly(body, [(-1.15, 0), (1.25, 0), (1.25, 0.17), (-1.15, 0.17)], AX, 39.35, GLASS + 0.03, "MobileSilver")
for dx, dy, turn in ((-0.55, 0.42, 0), (0.75, 0.78, 28)):
    flat_poly(body, [(-0.45, 0.0), (0.1, -0.26), (0.5, 0.05), (0.1, 0.34)], AX + dx, 39.35 + dy, GLASS + 0.03, "MobileSilver", turn)
# The slot one listens to, up by the top edge.
slab(body, 9.5, 1.5, 0.74, 0, 46.2, 12.7, FACE + 0.04, "MobileSeam", bevel=0.03)

# Pockets with coins and keys in them. Nearly all the same way: it goes in and comes out.
for points, width in (
        ([(-14.5, 13.8), (-9.0, 19.5), (-3.8, 26.2), (0.6, 33.4)], 0.17),
        ([(-12.2, 12.6), (-7.9, 16.6), (-4.6, 20.8)], 0.12),
        ([(2.0, 14.2), (6.8, 19.6), (12.4, 24.9), (17.2, 28.4)], 0.13),
        ([(5.5, 29.6), (8.3, 33.2), (10.4, 37.0)], 0.15),
        ([(13.6, 17.0), (9.2, 18.1), (4.4, 18.3)], 0.12),
        ([(-16.6, 30.0), (-14.4, 33.8), (-12.9, 38.4)], 0.18),
        ([(-1.2, 12.3), (0.4, 14.0), (1.4, 16.2)], 0.16),
        ([(-6.6, 29.0), (-5.2, 31.9), (-4.6, 33.0)], 0.12)):
    scratch(marks, points, width, GLASS + 0.06)

# ---- The keys ----
# Two under the display, the rocker between them, and the two that answer and hang up.
for side in (-1, 1):
    slab(body, 10.6, 4.6, 2.0, side * 13.4, 5.2, 12.6, 13.75, "MobileKey", turn=side * 7)
    flat_poly(prints, [(-1.9, -0.28), (1.9, -0.28), (1.9, 0.28), (-1.9, 0.28)], side * 13.4, 5.2, 13.78, "MobileKeyPrint", side * 7)
    slab(body, 10.6, 5.4, 2.2, side * 13.6, -2.6, 12.6, 13.85, "MobileKey", turn=side * 11)
handset(body, -13.6, -2.7, 13.88, "MobileGreen", -9)
handset(body, 13.6, -2.4, 13.88, "MobileRed", 171 + 20)
slab(body, 13.4, 12.0, 4.2, 0, 1.4, 12.6, 13.35, "MobileSeam", bevel=0.2)
slab(body, 12.2, 10.8, 3.8, 0, 1.4, 12.6, 13.9, "MobileKey", bevel=0.8)
for y, tip in ((4.7, 1), (-1.9, -1)):
    pts = [(-1.3, -0.45 * tip), (1.3, -0.45 * tip), (0, 0.65 * tip)]
    flat_poly(prints, pts if tip > 0 else list(reversed(pts)), 0, y, 13.93, "MobileKeyPrint")

KEYS = (("1", ""), ("2", "abc"), ("3", "def"), ("4", "ghi"), ("5", "jkl"), ("6", "mno"),
        ("7", "pqrs"), ("8", "tuv"), ("9", "wxyz"), ("*", "+"), ("0", ""), ("#", ""))
for n, (figure, letters) in enumerate(KEYS):
    col, row = n % 3 - 1, n // 3
    x = col * 12.7
    y = -11.6 - row * 7.75 + abs(col) * 0.85
    turn = col * 4.0
    slab(body, 11.6, 6.3, 2.3, x, y, 12.6, KEY_TOP, "MobileKey", bevel=0.45, turn=turn)
    if figure == "5":
        # Rubbed through: the silver is gone where the thumb lands, and with it the figure.
        flat_poly(bare, [(-4.3, -0.4), (-3.7, -1.7), (-2.2, -2.3), (-0.4, -2.05), (1.5, -2.5), (3.1, -1.9), (3.7, -0.7),
                         (4.4, 0.3), (3.5, 1.6), (1.9, 2.0), (0.5, 2.45), (-1.4, 2.1), (-3.0, 2.2), (-3.9, 1.0)],
                  x, y, KEY_TOP + 0.02, "MobileKeyBare")
        # What is left of the letters, and the bump one finds it by in the dark.
        write(prints, "l", 2.0, x + 4.55, y - 0.35, KEY_TOP + 0.03, "MobileKeyPrint")
        bare.box((1.7 * MM, 0.5 * MM, 0.3 * MM), (x * MM, (y - 1.9) * MM, (KEY_TOP - 0.02) * MM), "MobileKeyBare", bevel=0.0001)
        continue
    a = math.radians(turn)
    alone = letters == ""
    dx = 0.0 if alone else -2.7
    low = -0.75 if figure == "*" else 0.0
    write(prints, figure, 5.6 if figure == "*" else 4.6, x + dx * math.cos(a), y + dx * math.sin(a) + low, KEY_TOP + 0.03, "MobileKeyPrint", turn=turn, bold=True)
    if letters:
        dx = 1.9
        write(prints, letters, 2.3, x + dx * math.cos(a), y + dx * math.sin(a) - 0.2, KEY_TOP + 0.03, "MobileKeyPrint", turn=turn)

# ---- Whose it is: a strip of masking tape under the keys, torn at both ends ----
TAPE = FACE + 0.13
TX, TY, TT = 0.6, -45.6, 2.4
top = [(13.6, 2.7), (-13.9, 2.7)]
left = [(-13.3, 1.7), (-14.1, 0.6), (-13.5, -0.5), (-13.9, -1.6), (-13.2, -2.5)]
right = [(13.0, -2.5), (13.5, -1.4), (12.9, -0.3), (13.7, 0.8), (13.2, 1.8)]
rim = top + left + right
flat_poly(body, rim, TX, TY, TAPE, "MaskingTape", TT)
for i in range(len(rim)):
    (x1, y1), (x2, y2) = rim[i], rim[(i + 1) % len(rim)]
    body.poly([(x1 * MM, y1 * MM, -0.13 * MM), (x2 * MM, y2 * MM, -0.13 * MM), (x2 * MM, y2 * MM, 0), (x1 * MM, y1 * MM, 0)],
              "MaskingTape", (TX * MM, TY * MM, TAPE * MM), (0, 0, TT))

# ---- The ends: the charger's hole and the plug for the headset below, the button on top ----
body.cavity((8.4 * MM, 3.0 * MM, 2.6 * MM), (-4.0 * MM, (-L / 2 + 1.42) * MM, 8.4 * MM), "MobileSeam")
body.cyl(1.7 * MM, 0.3 * MM, (6.6 * MM, (-L / 2 + 0.25) * MM, 8.4 * MM), "MobileSeam", rot=(90, 0, 0), segs=14)
body.box((9.0 * MM, 1.6 * MM, 2.8 * MM), (0, (L / 2 - 0.55) * MM, 9.2 * MM), "MobileBack", bevel=0.0005, segs=2)
# The volume keys, on the left side: one long rubber.
body.box((1.4 * MM, 15.0 * MM, 2.6 * MM), ((-W / 2 + 0.4) * MM, 20.0 * MM, 9.2 * MM), "MobileBack", bevel=0.0005, segs=2)

m.marker("Label", (-TX * MM, -TY * MM, (TAPE + 0.02) * MM), (0, 0, TT))
m.marker("Glow", (0, -LCD_Y * MM, 0.035))
m.export(os.path.join(kit.out_dir(sys.argv), "mobile.glb"))
