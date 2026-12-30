"""What Micke brings: his laptop, and three crates from the club's kiosk to stand it on.
Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_visit.py

laptop.glb       A thick 15-inch laptop from about 2005, open, 336 x 272 x 34 mm closed
                 body. The side with the keys faces -Y: that is where its owner stands.
                 Origin at the bottom centre. Covered in stickers from folkrace teams, all
                 invented. The network socket is on the left side (-X), near the back.
                 Objects: Laptop, Led_01, Act_01, LaptopScreen. Marker: Port_01.
crate_stack.glb  Three drinks crates, 400 x 300 x 275 mm each. The top one is upside down,
                 so that it makes a table 825 mm high. Object: CrateStack.
"""
import math
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
kit.TEXT_STEPS = 3
HOME = Matrix.Identity(4)


def chequers(part, x, z, cell, cols, rows, mat, y=-0.0003):
    for r in range(rows):
        for c in range(cols):
            if (r + c) % 2 == 0:
                part.box((cell, 0.00005, cell), (x + c * cell, y, z + r * cell), mat, bevel=0.0)


def laptop():
    m = kit.Model("Laptop")
    b = m.root
    w, d, h = 0.336, 0.272, 0.034
    deck, lid, dark = "LaptopDeck", "LaptopLid", "PortCavity"
    lift = 0.004
    z0, z1 = lift, h

    # Base, built round the socket in the left side.
    py = 0.082  # where the socket sits along the side
    seg = 0.018
    b.box((w - seg, d, z1 - z0), (seg / 2, 0, (z0 + z1) / 2), lid, bevel=0.0035, segs=2)
    b.box((seg + 0.004, d / 2 + py - 0.010, z1 - z0), (-w / 2 + seg / 2 + 0.002, (-d / 2 + py - 0.010) / 2, (z0 + z1) / 2), lid, bevel=0.0030, segs=2)
    b.box((seg + 0.004, d / 2 - py - 0.010, z1 - z0), (-w / 2 + seg / 2 + 0.002, (d / 2 + py + 0.010) / 2, (z0 + z1) / 2), lid, bevel=0.0030, segs=2)
    b.xform = kit._matrix((-w / 2 + 0.0006, py, 0), (0, 0, -90))
    kit.socket_frame(b, [0.0], [0.0175], 0.0, lid, -0.0125, 0.0125, z0 + 0.001, z1 - 0.001, seg)
    kit.rj45_socket(m, b, 1, 0.0, 0.0175, 0.0, tab_up=False)
    for sx in (0.030, 0.048):  # USB, seen from the side
        b.box((0.0138, 0.0006, 0.0062), (sx, -0.0003, 0.0165), "BareZinc", bevel=0.0)
        b.box((0.0120, 0.0006, 0.0044), (sx, -0.0005, 0.0165), dark, bevel=0.0)
    for i in range(9):  # the hot side
        b.box((0.0030, 0.0006, 0.0130), (-0.060 - i * 0.0062, -0.0002, 0.0180), dark, bevel=0.0)
    b.xform = HOME
    b.box((0.0008, 0.128, 0.0090), (w / 2 + 0.0002, -0.020, 0.0160), "ServerBlank", bevel=0.0003)  # DVD
    b.box((0.0010, 0.010, 0.0030), (w / 2 + 0.0008, -0.050, 0.0160), deck, bevel=0.0003)
    for x, y in ((-0.140, -0.110), (0.141, -0.112), (-0.142, 0.108), (0.140, 0.110)):
        b.cyl(0.0085, lift + 0.001, (x, y, 0), "RubberBlack", segs=12)

    # Deck: keys, one missing, and a touchpad worn shiny.
    top = z1
    b.box((w - 0.012, d - 0.020, 0.0012), (0, -0.004, top), deck, bevel=0.0005)
    b.box((0.296, 0.104, 0.0010), (0, 0.040, top + 0.0004), dark, bevel=0.0)
    pitch = 0.0190
    rows = [(0.0855, 16, 0.0177, 0.0115, 0.0), (0.0700, 15, 0.0177, 0.0165, 0.0), (0.0510, 15, 0.0177, 0.0165, 0.006),
            (0.0320, 15, 0.0177, 0.0165, 0.010), (0.0130, 14, 0.0177, 0.0165, 0.018)]
    for r, (y, count, kw, kd, shift) in enumerate(rows):
        for c in range(count):
            x = -0.142 + shift * 0.5 + c * (0.284 - shift * 0.5) / (count - 1)
            if (r, c) == (3, 11):
                b.box((0.006, 0.006, 0.0012), (x, y, top + 0.0012), "PaperShade", bevel=0.0003)  # the rubber dome under the lost key
                continue
            b.box((min(kw, (0.284 - shift * 0.5) / (count - 1) - 0.0014), kd, 0.0026), (x, y, top + 0.0020), "BlackPlastic", bevel=0.0007)
    x = -0.142
    for kw in (0.0240, 0.0180, 0.0180, 0.0180, 0.0980, 0.0180, 0.0180, 0.0180, 0.0180, 0.0180):
        b.box((kw - 0.0014, 0.0165, 0.0026), (x + kw / 2 - 0.009, -0.0060, top + 0.0020), "BlackPlastic", bevel=0.0007)
        x += kw
    px = -0.020
    b.box((0.0720, 0.0440, 0.0010), (px, -0.0610, top + 0.0004), "ServerBlank", bevel=0.0004)
    for sx in (-1, 1):
        b.box((0.0340, 0.0120, 0.0020), (px + sx * 0.0178, -0.0920, top + 0.0008), "SilverPlastic", bevel=0.0008)
    b.cyl(0.0060, 0.0018, (0.140, 0.1090, top), "SilverPlastic", segs=16, bevel=0.0005)
    for i in range(3):
        b.box((0.0040, 0.0016, 0.0008), (0.090 + i * 0.010, 0.1090, top + 0.0006), "LedOff" if i else "Gold", bevel=0.0)

    # Stickers beside the touchpad, where the hands rub them.
    b.xform = marks.flat((0.108, -0.083, top + 0.0009), 7)
    b.box((0.084, 0.0001, 0.040), (0, 0.00005, 0), "TeamYellow", bevel=0.0)
    chequers(b, -0.038, 0.0155, 0.0048, 17, 1, "PrintDark", -0.0002)
    b.text("VRÅNGBO", 0.0118, (0, -0.0002, 0.0040), "PrintDark", bold=True)
    b.text("FOLKRACE", 0.0082, (0, -0.0002, -0.0095), "PrintDark")
    b.xform = marks.flat((-0.121, -0.088, top + 0.0009), -11)
    b.cyl(0.0190, 0.0001, (0, 0.0001, 0), "StickerWhite", rot=(90, 0, 0), segs=28)
    b.text("44", 0.0235, (0, -0.0002, 0.0010), "TeamRed", bold=True)
    b.xform = HOME

    # Lid, leaning back. In its own frame it stands up from the hinge and faces -Y.
    lw, lh, lt = w, 0.262, 0.0095
    b.cyl(0.0070, 0.060, (-0.128, d / 2 - 0.010, top + 0.001), lid, rot=(0, 90, 0), segs=12)
    b.cyl(0.0070, 0.060, (0.068, d / 2 - 0.010, top + 0.001), lid, rot=(0, 90, 0), segs=12)
    b.xform = kit._matrix((0, d / 2 - 0.010, top + 0.003), (-19, 0, 0))
    b.box((lw, lt, lh), (0, lt / 2, lh / 2), lid, bevel=0.0032, segs=2)
    b.box((lw - 0.008, 0.0010, lh - 0.008), (0, -0.0003, lh / 2), "ScreenBezel", bevel=0.0004)
    sw, sh, sz = 0.3040, 0.2280, 0.1370
    b.box((sw + 0.004, 0.0004, sh + 0.004), (0, -0.0007, sz), "BlackPlastic", bevel=0.0)
    b.text("44", 0.0072, (-0.150, -0.0010, 0.0115), "TeamYellow", bold=True)

    # What is on it: a window with the photos he has kept, and a console.
    s = m.part("LaptopScreen", weighted=False)
    s.xform = b.xform
    s.quad(sw, sh, (0, -0.0011, sz), "LcdDeskGreen")

    def window(cx, cz, ww, wh, title, body):
        s.box((ww, 0.00004, wh), (cx, -0.0012, cz), "LcdGrey", bevel=0.0)
        s.box((ww - 0.0016, 0.00004, 0.0090), (cx, -0.00130, cz + wh / 2 - 0.0053), "LcdTitle", bevel=0.0)
        s.text(title, 0.0056, (cx - ww / 2 + 0.0035, -0.00140, cz + wh / 2 - 0.0053), "LcdText", align="LEFT", bold=True)
        s.box((ww - 0.0030, 0.00004, wh - 0.0130), (cx, -0.00130, cz - 0.0050), body, bevel=0.0)
    s.box((sw, 0.00004, 0.0105), (0, -0.0012, sz - sh / 2 + 0.0052), "LcdGrey", bevel=0.0)
    window(-0.052, sz + 0.026, 0.176, 0.150, "bilder 2007 (412)", "LcdText")
    # Eight small pictures: gravel below, sky above, and a car that is not always level.
    cars = (("TeamRed", 0), ("TeamYellow", -8), ("TeamBlue", 4), ("TeamRed", 24), ("TeamYellow", 178), ("TeamBlue", 0), ("TeamYellow", 9), ("TeamRed", -5))
    for i, (car, lean) in enumerate(cars):
        x, z = -0.117 + (i % 4) * 0.0425, sz + 0.056 - (i // 4) * 0.052 - (0.001 if i == 5 else 0)
        s.box((0.0360, 0.00004, 0.0270), (x, -0.00150, z), "LcdTitle", bevel=0.0)
        s.box((0.0360, 0.00004, 0.0125), (x, -0.00155, z - 0.0072), "PackingTape", bevel=0.0)
        s.box((0.0170, 0.00004, 0.0052), (x + (i % 3 - 1) * 0.004, -0.00160, z - 0.0035), car, rot=(0, lean, 0), bevel=0.0)
        s.box((0.0090, 0.00004, 0.0044), (x + (i % 3 - 1) * 0.004, -0.00160, z - 0.0035 + (0.0045 if abs(lean) < 90 else -0.0045)), car, rot=(0, lean, 0), bevel=0.0)
        s.box((0.0200 - (i * 7 % 5) * 0.002, 0.00004, 0.0014), (x, -0.00150, z - 0.0175), "PrintDark", bevel=0.0)
    window(0.064, sz - 0.044, 0.156, 0.092, "micke@garaget", "LcdBlack")
    for i, line in enumerate(("$ ls forum", "bilder  resultat.pl  trådar.sql", "$ perl resultat.pl", "heat 3: sandin 1, lasse dnf", "$ _")):
        s.text(line, 0.0056, (-0.0105, -0.00145, sz - 0.0190 - i * 0.0095), "LcdText", align="LEFT")

    # Back of the lid: six years of teams, one on top of the other.
    b.xform = b.xform @ kit._matrix((0, lt + 0.0002, 0), (0, 0, 180))

    def sticker(x, z, ww, hh, turn, mat):
        b.xform = back @ kit._matrix((x, 0, z), (0, turn, 0))
        b.box((ww, 0.0001, hh), (0, 0.00005, 0), mat, bevel=0.0)
    back = b.xform.copy()
    sticker(-0.066, 0.186, 0.150, 0.062, -4, "StickerWhite")
    b.box((0.150, 0.00005, 0.0140), (0, -0.0002, -0.0240), "TeamBlue", bevel=0.0)
    b.text("HOLMSVEDENS", 0.0165, (0, -0.0002, 0.0155), "TeamBlue", bold=True)
    b.text("MOTORLAG", 0.0150, (0, -0.0002, -0.0040), "TeamBlue")
    b.text("Gräs, grus och plåt", 0.0070, (0, -0.0004, -0.0242), "StickerWhite")
    sticker(0.088, 0.112, 0.118, 0.078, 6, "TeamYellow")
    chequers(b, -0.0560, 0.0330, 0.0070, 17, 1, "PrintDark", -0.0002)
    chequers(b, -0.0560, -0.0350, 0.0070, 17, 1, "PrintDark", -0.0002)
    b.text("VRÅNGBO MK", 0.0140, (0, -0.0002, 0.0145), "PrintDark", bold=True)
    b.text("folkrace sedan 1974", 0.0082, (0, -0.0002, -0.0010), "PrintDark")
    b.text("sandin  44", 0.0110, (0, -0.0002, -0.0165), "TeamRed", bold=True)
    b.xform = back @ kit._matrix((-0.088, 0, 0.078), (0, 15, 0))
    b.cyl(0.0400, 0.0001, (0, 0.0001, 0), "TeamRed", rot=(90, 0, 0), segs=36)
    b.cyl(0.0345, 0.00005, (0, -0.00005, 0), "StickerWhite", rot=(90, 0, 0), segs=36)
    b.text("BENGANS", 0.0118, (0, -0.0003, 0.0085), "TeamRed", bold=True)
    b.text("SKROT", 0.0150, (0, -0.0003, -0.0075), "TeamRed", bold=True)
    sticker(0.110, 0.214, 0.078, 0.034, -9, "TeamBlue")
    b.text("TEAM LASSE", 0.0098, (0, -0.0002, 0.0050), "StickerWhite", bold=True)
    b.text("bromsar sällan", 0.0066, (0, -0.0002, -0.0085), "StickerWhite")
    # One was picked off again and left its white behind.
    b.xform = back @ kit._matrix((0.006, 0, 0.052), (0, -7, 0))
    b.poly([(-0.024, -0.0001, -0.010), (0.010, -0.0001, -0.013), (0.021, -0.0001, -0.002), (0.013, -0.0001, 0.011), (-0.006, -0.0001, 0.006),
            (-0.019, -0.0001, 0.012)], "PaperShade")
    b.xform = HOME
    m.export(os.path.join(OUT, "laptop.glb"))


def crate(part, base, mat, text, light):
    """One crate standing in the frame base: open at the top, with a slatted bottom."""
    w, d, h, t = 0.400, 0.300, 0.275, 0.007
    part.xform = base
    for sy in (-1, 1):  # long sides: rim, wide panel, foot, and four posts between
        for z, zh, out in ((h - 0.017, 0.034, 0.003), (0.136, 0.108, 0.0), (0.014, 0.028, 0.0015)):
            part.box((w - 0.006 + 2 * out, t, zh), (0, sy * (d / 2 - t / 2 - 0.003 + out), z), mat, bevel=0.0018)
        for x in (-0.190, -0.063, 0.066, 0.190):
            part.box((0.016, t + 0.002, h - 0.030), (x, sy * (d / 2 - t / 2 - 0.0036), h / 2 - 0.004), mat, bevel=0.0014)
    for sx in (-1, 1):  # short sides, with a hand hole
        for z, zh, out in ((h - 0.010, 0.020, 0.003), (h - 0.075, 0.032, 0.0), (0.112, 0.060, 0.0), (0.014, 0.028, 0.0015)):
            part.box((t, d - 0.012, zh), (sx * (w / 2 - t / 2 - 0.003 + out), 0, z), mat, bevel=0.0018)
        for y in (-0.120, -0.060, 0.060, 0.120):
            part.box((t + 0.002, 0.030, h - 0.030), (sx * (w / 2 - t / 2 - 0.0036), y, h / 2 - 0.004), mat, bevel=0.0014)
    for i in range(7):
        part.box((w - 0.016, 0.014, 0.006), (0, -0.126 + i * 0.042, 0.006), mat, bevel=0.001)
    for i in range(9):
        part.box((0.012, d - 0.016, 0.006), (-0.176 + i * 0.044, 0, 0.0062), mat, bevel=0.001)
    if text:
        part.text(text, 0.036, (-0.004, -d / 2 + 0.0020, 0.137), light, bold=True)
        part.text("KIOSKEN", 0.018, (0.116, -d / 2 + 0.0020, 0.100), light)


def crate_stack():
    m = kit.Model("CrateStack")
    b = m.root
    h = 0.275
    crate(b, kit._matrix((0, 0, 0), (0, 0, 0)), "CrateRed", "VRÅNGBO MK", "PaperShade")
    crate(b, kit._matrix((0.004, -0.003, h), (0, 0, 180.9)), "CrateBlue", "", "PaperShade")
    crate(b, kit._matrix((-0.006, 0.005, 3 * h), (180, 0, -1.6)), "CrateRed", "", "PaperShade")
    b.xform = HOME
    # Two bottles nobody took back.
    for x, y in ((0.128, 0.060), (-0.060, -0.075)):
        b.lathe([(0, 0), (0.028, 0), (0.030, 0.004), (0.030, 0.125), (0.013, 0.180), (0.0125, 0.215), (0, 0.215)], "BottleBrown",
                (x, y, h + 0.012), segs=16)
    m.export(os.path.join(OUT, "crate_stack.glb"))


kit.MATERIALS["BottleBrown"] = ("#3A2413", 0.0, 0.18, 0.0, 1.0)
laptop()
crate_stack()
print("VISIT_DONE")
