"""The last part of stage (c): what the shop sends, the wall shelf, and two papers.
Exports six models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_move.py

server_shelf.glb    A shelf of folded galvanised steel, 400 x 595 mm, on two welded brackets
                    for 40 kg. It stands 45 mm off the wall, so that leads can go down behind
                    it. On it lies a piece of the blanket the server came in, and a bit of stud
                    where the server has no foot. Origin on the wall, back centre of the top
                    of the sheet, facing -Y. Object: ServerShelf.
                    Marker: Server (where the server stands).
shelf_box.glb       The same shelf in its flat pack, 440 x 700 x 75 mm, standing on its short
                    side. Origin at the bottom centre. Object: ShelfBox. Marker: Label_Order.
parts_box.glb       The shop's small box, 210 x 160 x 95 mm. Object: PartsBox.
                    Marker: Label_Order.
parts_envelope.glb  A padded envelope, 235 x 175 mm, lying flat. Object: PartsEnvelope.
                    Marker: Label_Order.
tyre_note.glb       A sheet from a writing pad, A5 on its side. It lies on the sidewall of a
                    tyre and hangs over the shoulder at the bottom. Origin: the middle of the
                    top edge, on the rubber. Read from -Y. Object: TyreNote.
                    Markers: Line_1 .. Line_5, one for each line of writing.
letter.glb          An opened C6 envelope with the letter back in it, leaning backwards.
                    Origin: the foot, where it stands. Object: Letter.
                    Marker: Text_Address (top left of the address).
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
INK = "PrintDark"
kit.MATERIALS.setdefault("DoorSteel", ("#A9ADAA", 0.6, 0.5, 0.0, 1.0))  # as in make_furniture.py

# The server's feet, from make_server.py. The one at the front right is gone.
FOOT_X, FOOT_Y, FOOT_H = 0.085, 0.250, 0.025


# ------------------------------------------------------------------- the shelf
def bracket(b, x, lean):
    """One welded bracket: a flat iron on the wall, an arm of square tube, and a strut."""
    steel = "BareZinc"
    top = -0.0022
    arm_h, arm_w = 0.026, 0.022
    b.xform = kit._matrix((x, 0, 0), (0, lean, 0))
    b.box((0.032, 0.005, 0.395), (0, -0.0025, top - 0.197), steel, bevel=0.0010)
    b.box((arm_w, 0.590, arm_h), (0, -0.005 - 0.295, top - arm_h / 2), steel, bevel=0.0016)
    b.box((arm_w - 0.004, 0.0012, arm_h - 0.004), (0, -0.5956, top - arm_h / 2), "PortCavity", bevel=0.0)
    # The strut. It meets the arm short of the middle: that is where the drawing had it.
    a, z1, z2 = 0.232, top - arm_h + 0.002, top - 0.352
    length = math.hypot(a, z1 - z2)
    b.box((0.018, length, 0.008), (0, -0.004 - a / 2, (z1 + z2) / 2), steel,
          rot=(-math.degrees(math.atan2(z1 - z2, a)), 0, 0), bevel=0.0010)
    # Weld, laid on in a hurry: beads, not a line.
    for i, (dx, r) in enumerate(((-0.0075, 0.0030), (-0.0020, 0.0036), (0.0040, 0.0029), (0.0085, 0.0024))):
        b.lathe([(0, 0), (r, 0.0004), (r * 0.7, r * 0.6), (0, r * 0.75)], "ScrewZinc", (dx, -0.004 - a + 0.004 * (i % 2), z1 - 0.0005),
                rot=(180, 0, 0), segs=7)
        b.lathe([(0, 0), (r, 0.0004), (r * 0.7, r * 0.6), (0, r * 0.75)], "ScrewZinc", (dx * 0.9, -0.005, top - arm_h - 0.0006 - 0.001 * (i % 2)),
                rot=(180, 0, 0), segs=7)


def wall_screw(b, x, z, turn, plug_out=0.0):
    """A hexagon head screw with a washer, in a plug that did not always go all the way in."""
    y = -0.005
    b.cyl(0.0088, 0.0014, (x, y, z), "ScrewZinc", rot=(90, 0, 0), segs=16)
    b.cyl(0.0058, 0.0046, (x, y - 0.0014, z), "ScrewZinc", rot=(90, turn, 0), segs=6, bevel=0.0006)
    if plug_out > 0.0:
        b.cyl(0.0074, plug_out, (x + 0.0205, 0, z + 0.004), "WallPlug", rot=(90, 0, 0), segs=10)


def server_shelf():
    m = kit.Model("ServerShelf")
    b = m.root
    w, d, off, t = 0.400, 0.595, 0.045, 0.002
    lip = 0.030
    sheet = "DoorSteel"
    mid = -off - d / 2
    b.box((w, d, t), (0, mid, -t / 2), sheet, bevel=0.0006)
    # Folded down on all four sides, and the front turned in once more so nobody cuts a hand.
    for side in (-1, 1):
        b.box((t, d - 0.002, lip), (side * (w - t) / 2, mid, -lip / 2), sheet, bevel=0.0007)
    b.box((w - 0.001, 0.0044, lip), (0, -off - d + 0.0022, -lip / 2), sheet, bevel=0.0018, segs=2)
    b.box((w - 0.001, t, lip * 0.8), (0, -off - t / 2, -lip * 0.4), sheet, bevel=0.0007)
    # Three pressed ribs stiffen the sheet. The blanket covers most of them.
    for x in (-0.150, 0.152):
        b.box((0.016, d - 0.110, 0.0028), (x, mid, 0.0006), sheet, bevel=0.0013)
    # A row of slots along each long edge, for hooks nobody has bought.
    for i in range(9):
        for side in (-1, 1):
            b.box((0.0060, 0.0260, 0.0003), (side * 0.183, -off - 0.070 - i * 0.057, 0.0001), "PortCavity", bevel=0.0)
    for x, lean in ((-0.128, 0.5), (0.131, -0.3)):
        bracket(b, x, lean)
        for y in (-0.110, -0.560):  # bolts through sheet and arm
            b.cyl(0.0062, 0.0020, (0, y, 0.0), "ScrewZinc", segs=12, bevel=0.0008)
    b.xform = HOME
    # Four screws in each. One plug was drilled for twice: the first hole met a joint.
    for x, z, turn in ((-0.128, -0.045, 12), (-0.1278, -0.110, 28), (-0.1275, -0.215, 41), (-0.1265, -0.376, 3), (0.131, -0.046, 25), (0.1308, -0.111, 8), (0.1305, -0.217, 55), (0.1295, -0.377, 33)):
        wall_screw(b, x, z, turn)
    b.cyl(0.0052, 0.0006, (0.164, 0.0, -0.079), "WallHole", rot=(90, 0, 0), segs=12)
    b.lathe([(0.0032, 0), (0.0052, 0), (0.0052, 0.0034), (0.0032, 0.0034), (0.0032, 0)], "WallPlug", (0.164, 0.0, -0.079), rot=(90, 0, 0), segs=12)
    # The pencil line the holes were marked on. The spirit level was right, the drill was not.
    for x0, x1 in ((-0.205, -0.148), (-0.098, 0.020), (0.052, 0.114), (0.149, 0.196)):
        b.box((x1 - x0, 0.0002, 0.0007), ((x0 + x1) / 2, -0.0001, -0.0455), "Greyboard", rot=(0, 0.8, 0), bevel=0.0)
    # What it carries, on a sticker on the front.
    f = -off - d
    b.box((0.074, 0.0003, 0.019), (0.121, f - 0.0001, -0.0150), "StickerWhite", rot=(0, 1.1, 0), bevel=0.0)
    b.text("MAX 40 KG", 0.0098, (0.121, f - 0.0005, -0.0150), INK, rot=(0, 1.1, 0), bold=True)

    # A piece of the removal blanket, folded double, against the hum. Cut with the wrong scissors.
    felt = 0.0042
    sy = -0.356  # the middle of the server
    edge = [(-0.116, 0.268), (-0.060, 0.274), (0.010, 0.266), (0.070, 0.271), (0.119, 0.263), (0.122, 0.120), (0.117, 0.010), (0.121, -0.130),
            (0.116, -0.262), (0.060, -0.270), (0.004, -0.263), (-0.055, -0.271), (-0.121, -0.266), (-0.117, -0.140), (-0.122, 0.020), (-0.118, 0.150)]
    n = len(edge)
    b.poly([(x, sy + y, felt) for x, y in reversed(edge)], "BlanketGrey")
    for i in range(n):
        (x0, y0), (x1, y1) = edge[i], edge[(i + 1) % n]
        b.poly([(x1, sy + y1, felt), (x0, sy + y0, felt), (x0 * 1.012, sy + y0 * 1.006, 0.0003), (x1 * 1.012, sy + y1 * 1.006, 0.0003)], "BlanketGrey")
    b.box((0.232, 0.0026, 0.0012), (0, sy - 0.226, felt + 0.0003), "BlanketSeam", rot=(0, 0, 0.7), bevel=0.0005)
    # 25 mm of stud in place of the foot that is gone.
    b.box((0.060, 0.045, FOOT_H - 0.0008), (FOOT_X + 0.003, sy - FOOT_Y + 0.004, felt + FOOT_H / 2 - 0.0008), "Pine", rot=(0, 0, 7), bevel=0.0012)
    m.marker("Server", (0, sy, felt - 0.0010))
    m.export(os.path.join(OUT, "server_shelf.glb"))


# ----------------------------------------------------------- the shop's parcels
def delivery_label(b, m, at, w=0.105, h=0.068, part_of="Kolli 1 av 1"):
    b.xform = at
    b.box((w, 0.0002, h), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    marks.datorhallen(b, 0.0, 0.0195, 0.0105, INK, -0.0003)
    b.box((w - 0.010, 0.00005, 0.0005), (0, -0.0003, 0.0050), INK, bevel=0.0)
    b.text("LEVERANS", 0.0048, (-w / 2 + 0.006, -0.0003, -0.0015), INK, align="LEFT", bold=True)
    b.text(part_of, 0.0036, (w / 2 - 0.006, -0.0003, -0.0015), INK, align="RIGHT")
    b.text("Order nr", 0.0040, (-w / 2 + 0.006, -0.0003, -0.0190), INK, align="LEFT")
    b.box((0.058, 0.00005, 0.0004), (0.014, -0.0003, -0.0225), INK, bevel=0.0)
    m.marker("Label_Order", (0.014, -0.0006, -0.0165), xform=at)
    b.xform = HOME


def shelf_box():
    m = kit.Model("ShelfBox")
    b = m.root
    w, d, h = 0.440, 0.075, 0.700
    f = -d / 2
    b.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.0030)
    # The lid is glued down one long side and the glue shows as a dark line.
    b.box((0.0014, 0.0003, h - 0.012), (w / 2 - 0.028, f - 0.00005, h / 2), "CardboardDark", bevel=0.0)
    for side in (-1, 1):
        b.box((0.0004, 0.0016, h - 0.014), (side * (w / 2 + 0.00005), 0.004, h / 2), "CardboardDark", bevel=0.0)
    # Two turns of the shop's tape round the pack, neither of them straight.
    for z, lean in ((0.575, 1.4), (0.118, -2.3)):
        rise = math.tan(math.radians(lean)) * w / 2
        b.box((w + 0.0012, 0.0005, 0.048), (0, f - 0.0003, z), "ShopTape", rot=(0, lean, 0), bevel=0.0)
        b.box((w + 0.0012, 0.0005, 0.048), (0, -f + 0.0003, z), "ShopTape", rot=(0, lean, 0), bevel=0.0)
        for side in (-1, 1):
            b.box((0.0005, d + 0.001, 0.048), (side * (w / 2 + 0.0003), 0, z - side * rise), "ShopTape", bevel=0.0)
        for x in ((-0.135, -0.012, 0.112) if z > 0.3 else (-0.160, -0.036, 0.088)):
            rz = z - math.tan(math.radians(lean)) * x
            b.text("Datorhallen", 0.0125, (x, f - 0.0007, rz + 0.006), "PadBlue", rot=(0, lean, 0), bold=True)
            b.text(marks.SHOP_PHONE, 0.0058, (x + 0.004, f - 0.0007, rz - 0.0085), "PadBlue", rot=(0, lean, 0))
    # The maker printed what is in it, in one colour: the shelf from the side, and a weight.
    y = f - 0.0002
    ox, oz = -0.150, 0.330
    line = INK
    b.box((0.0050, 0.00005, 0.150), (ox, y, oz), line, bevel=0.0)
    b.box((0.1650, 0.00005, 0.0060), (ox + 0.0800, y, oz + 0.060), line, bevel=0.0)
    b.box((0.0980, 0.00005, 0.0045), (ox + 0.0360, y, oz + 0.018), line, rot=(0, -49, 0), bevel=0.0)
    b.box((0.0620, 0.00005, 0.0560), (ox + 0.0900, y, oz + 0.0935), line, bevel=0.0)
    b.box((0.0550, 0.00005, 0.0490), (ox + 0.0900, y - 0.0001, oz + 0.0935), "Cardboard", bevel=0.0)
    b.text("40", 0.0300, (ox + 0.0900, y - 0.0002, oz + 0.0985), line, bold=True)
    b.text("kg", 0.0140, (ox + 0.0900, y - 0.0002, oz + 0.0780), line)
    b.text("VÄGGHYLLA", 0.0235, (0.010, y, 0.300), line, align="LEFT", bold=True)
    b.text("Djup 60 cm. Galvad.", 0.0125, (0.0105, y, 0.2740), line, align="LEFT")
    b.text("8 skruv och plugg ingår.", 0.0125, (0.0105, y, 0.2560), line, align="LEFT")
    delivery_label(b, m, kit._matrix((0.098, f - 0.0004, 0.455), (0, -3.5, 0)))
    # It has stood on a wet floor and been dropped on one corner.
    for x, width, height in ((-0.150, 0.120, 0.012), (-0.060, 0.090, 0.007), (0.060, 0.130, 0.015), (0.170, 0.070, 0.009)):
        b.box((width, 0.0003, height), (x, f - 0.0001, height / 2 + 0.0015), "CardboardDark", bevel=0.0)
    b.poly([(w / 2 - 0.042, f - 0.0003, h - 0.0015), (w / 2 - 0.0015, f - 0.0003, h - 0.047), (w / 2 - 0.0015, f - 0.0003, h - 0.0015)], "CardboardDark")
    b.xform = HOME
    m.export(os.path.join(OUT, "shelf_box.glb"))


def parts_box():
    m = kit.Model("PartsBox")
    b = m.root
    w, d, h = 0.210, 0.160, 0.095
    top = h
    b.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.0025)
    b.box((w - 0.008, 0.003, 0.0003), (0, 0.002, top + 0.00005), "CardboardDark", bevel=0.0)
    b.box((w + 0.0014, 0.048, 0.0005), (0, -0.004, top + 0.00035), "ShopTape", rot=(0, 0, 2.1), bevel=0.0)
    for side, drop in ((-1, 0.049), (1, 0.034)):
        b.box((0.0005, 0.048, drop), (side * (w / 2 + 0.00035), -0.004 + side * 0.0038, top - drop / 2), "ShopTape", bevel=0.0)
    for x in (-0.050, 0.068):
        b.text("Datorhallen", 0.0125, (x, 0.002 + x * 0.037, top + 0.0008), "PadBlue", rot=(-90, 0, 2.1), bold=True)
        b.text(marks.SHOP_PHONE, 0.0058, (x + 0.004, -0.0125 + x * 0.037, top + 0.0008), "PadBlue", rot=(-90, 0, 2.1))
    delivery_label(b, m, kit._matrix((-0.040, -0.0400, top + 0.0011), (-90, 0, 6.0)), part_of="Kolli 1 av 1")
    # The shop's own red sticker: disks do not like being dropped.
    b.xform = kit._matrix((0.038, -d / 2 - 0.0002, 0.050), (0, 2.6, 0))
    b.box((0.098, 0.0002, 0.036), (0, 0.0001, 0), "PrintRed", bevel=0.0)
    b.text("ÖMTÅLIGT", 0.0135, (0, -0.0003, 0.0060), "StickerWhite", bold=True)
    b.text("Hårddiskar. Får ej tappas.", 0.0056, (0, -0.0003, -0.0095), "StickerWhite")
    b.xform = HOME
    b.box((0.0004, 0.052, 0.013), (-w / 2 - 0.00005, -0.030, 0.0080), "CardboardDark", bevel=0.0)
    b.box((0.070, 0.0004, 0.008), (-0.050, -d / 2 - 0.00005, 0.0055), "CardboardDark", bevel=0.0)
    m.export(os.path.join(OUT, "parts_box.glb"))


def parts_envelope():
    m = kit.Model("PartsEnvelope")
    b = m.root
    w, h = 0.235, 0.175
    page = marks.flat((0, 0, 0.0004))
    b.xform = page

    # Bubble wrap inside: fat in the middle where the memory is, flat at the seams.
    def lift(u, v):
        edge = min(u, 1 - u, v * 0.9, (1 - v) * 0.8) * 5.0
        k = max(0.0, min(1.0, edge))
        k = k * k * (3 - 2 * k)
        # A little lumpy, but flat where the driver's label was rubbed on.
        lump = 0.0030 * math.sin(u * 7.0 + 0.6) * math.sin(v * 6.0 + 1.1) * max(0.0, min(1.0, (u - 0.62) * 6.0))
        return 0.0016 + k * (0.0112 + lump)
    kit.sheet(b, w, h, lift, "KraftPaper", nx=16, ny=12, back=False)
    b.box((w, 0.0016, h), (0, -0.0008, 0), "KraftPaper", bevel=0.0)

    def on(u, v, more=0.0006):
        return -(lift(u, v) + more)
    # The flap, folded over and closed with one strip of the shop's tape.
    b.box((w - 0.006, 0.0006, 0.0012), (0, on(0.5, 0.80, 0.0002), (0.80 - 0.5) * h), "CardboardDark", bevel=0.0)
    b.box((0.092, 0.0005, 0.048), (0.030, -0.0125, 0.0530), "ShopTape", rot=(-10.5, 4.0, 0), bevel=0.0)
    b.text("Datorhallen", 0.0125, (0.028, -0.0118, 0.0590), "PadBlue", rot=(-10.5, 4.0, 0), bold=True)
    delivery_label(b, m, page @ kit._matrix((-0.030, on(0.36, 0.42, 0.0007), -0.0140), (0, -4.0, 0)))
    b.xform = HOME
    m.export(os.path.join(OUT, "parts_envelope.glb"))


# ------------------------------------------------------------------ the papers
def tyre_note():
    m = kit.Model("TyreNote")
    b = m.root
    w, h = 0.210, 0.148
    # Down the page as it lies: over the hollow of the rim, up on the crown of the sidewall,
    # then over the shoulder. Pairs of (out along the page, height).
    shape = [(0.0, 0.0010), (0.026, 0.0002), (0.056, 0.0022), (0.082, 0.0040), (0.102, 0.0036), (0.118, -0.0010), (0.130, -0.0092), (0.139, -0.0205), (0.1440, -0.0310)]
    path = [0.0]
    for (a0, z0), (a1, z1) in zip(shape[:-1], shape[1:]):
        path.append(path[-1] + math.hypot(a1 - a0, z1 - z0))
    scale = h / path[-1]

    def at(s):
        """The point at s metres down the page, and how steeply it goes down there."""
        s = max(0.0, min(h, s)) / scale
        for i in range(len(path) - 1):
            if s <= path[i + 1] or i == len(path) - 2:
                t = (s - path[i]) / (path[i + 1] - path[i])
                (a0, z0), (a1, z1) = shape[i], shape[i + 1]
                return a0 + (a1 - a0) * t, z0 + (z1 - z0) * t, math.atan2(z0 - z1, a1 - a0)
    rows, cols = 22, 8
    uneven = (0.0016, 0.0006, 0.0, 0.0002, 0.0, 0.0, 0.0004, 0.0012, 0.0030)
    points = []
    for j in range(rows + 1):
        a, z, _ = at(h * j / rows)
        low = (j / rows) ** 3
        points.append([((i / cols - 0.5) * w, -a, z + uneven[i] * (0.4 + low)) for i in range(cols + 1)])
    for j in range(rows):
        for i in range(cols):
            c = [points[j + 1][i], points[j + 1][i + 1], points[j][i + 1], points[j][i]]
            b.poly(c, "Paper")
    # Faint lines, and the ragged top where it was torn off the pad.
    for k in range(1, 14):
        s = 0.016 + k * 0.0095
        if s < h - 0.004:
            a, z, slope = at(s)
            b.box((w - 0.004, 0.0004, 0.00005), (0, -a, z + 0.0007), "PaperShade", rot=(math.degrees(slope), 0, 0), bevel=0.0)
    for i in range(19):
        x = -w / 2 + 0.006 + i * 0.011
        b.box((0.0062, 0.0014 + 0.0012 * ((i * 7) % 4), 0.0002), (x, 0.0006, 0.0014), "Paper", bevel=0.0)
    for x, turn, length in ((-0.090, 24, 0.052), (0.086, -31, 0.044)):
        b.box((length, 0.019, 0.0004), (x, -0.004, 0.0026), "MaskingTape", rot=(0, 0, turn), bevel=0.0)
    for i, s in enumerate((0.0260, 0.0500, 0.0740, 0.0975, 0.1270)):
        a, z, slope = at(s)
        lift = 0.0014
        m.marker("Line_%d" % (i + 1), (-0.090 if i < 4 else 0.050, -a - lift * math.sin(slope), z + lift * math.cos(slope)),
                 (-90 + math.degrees(slope), 0, 0))
    m.export(os.path.join(OUT, "tyre_note.glb"))


def letter():
    m = kit.Model("Letter")
    b = m.root
    w, h = 0.162, 0.114
    lean = kit._matrix((0, 0, 0.0002), (-21.0, 0, 0))
    b.xform = lean
    paper = "PaperGloss"
    # The envelope, slit along the top with a knife, and the letter put back in, not all the way.
    b.box((w, 0.0010, h), (0, 0.0010, h / 2), paper, bevel=0.0003)
    b.box((w, 0.0006, h - 0.003), (0, 0.0030, (h - 0.003) / 2), "PaperShade", bevel=0.0)
    b.box((0.148, 0.0012, 0.100), (-0.003, 0.0020, h - 0.036), "Paper", rot=(0, 1.8, 0), bevel=0.0)
    for x, dz in ((-0.062, 0.0009), (-0.030, 0.0015), (0.012, 0.0007), (0.050, 0.0013)):
        b.box((0.024, 0.0006, 0.0018), (x, 0.0007, h + dz * 0.4), paper, rot=(0, 2.5 - dz * 3000 % 5, 0), bevel=0.0)
    y = 0.0002
    # The stamp: a winter evening that belongs to nobody. Perforated all round.
    sx, sz, sw, sh = w / 2 - 0.0215, h - 0.0225, 0.0225, 0.0280
    b.box((sw, 0.0001, sh), (sx, y, sz), "StickerWhite", rot=(0, -1.6, 0), bevel=0.0)
    turn = kit._matrix((sx, y - 0.0001, sz), (0, -1.6, 0))
    b.xform = lean @ turn
    step = 0.00205
    for k in range(int(sw / step) + 1):
        for side in (-1, 1):
            b.cyl(0.00058, 0.00004, (-sw / 2 + k * step + 0.0004, 0.0, side * sh / 2), paper, rot=(90, 0, 0), segs=8)
    for k in range(int(sh / step) + 1):
        for side in (-1, 1):
            b.cyl(0.00058, 0.00004, (side * sw / 2, 0.0, -sh / 2 + k * step + 0.0003), paper, rot=(90, 0, 0), segs=8)
    iw, ih = sw - 0.0042, sh - 0.0088
    b.box((iw, 0.00004, ih), (0, -0.00002, 0.0022), "StampSky", bevel=0.0)
    b.poly([(-iw / 2, -0.0001, 0.0022 - ih / 2), (iw / 2, -0.0001, 0.0022 - ih / 2), (iw / 2, -0.0001, -0.0012), (0.0030, -0.0001, -0.0024), (-iw / 2, -0.0001, 0.0002)], "Paper")
    b.cyl(0.0021, 0.00004, (0.0042, -0.0001, 0.0076), "TeamYellow", rot=(90, 0, 0), segs=16)
    for tx, tz, th in ((-0.0056, -0.0028, 0.0110), (-0.0022, -0.0040, 0.0082), (0.0064, -0.0036, 0.0058)):
        b.poly([(tx - th * 0.23, -0.00015, tz), (tx + th * 0.23, -0.00015, tz), (tx, -0.00015, tz + th)], "StadsnatGreen")
    b.box((0.0046, 0.00004, 0.0028), (0.0020, -0.00016, -0.0035), "StampRust", bevel=0.0)
    b.poly([(-0.0008, -0.0002, -0.0022), (0.0048, -0.0002, -0.0022), (0.0020, -0.0002, -0.0002)], "PrintDark")
    b.text("SVERIGE", 0.0026, (-iw / 2, -0.0001, -0.0104), INK, align="LEFT", bold=True)
    b.text("BREV", 0.0026, (iw / 2, -0.0001, -0.0104), INK, align="RIGHT")
    b.xform = lean
    # Cancelled by a machine: a round mark beside the stamp and waves over it.
    cx, cz = sx - 0.0330, sz + 0.0010
    for r in (0.0098, 0.0058):
        b.lathe([(r - 0.00022, 0), (r + 0.00022, 0), (r + 0.00022, 0.00004), (r - 0.00022, 0.00004), (r - 0.00022, 0)], "NewsInk", (cx, y, cz), rot=(90, 0, 0), segs=28)
    b.text("SANDVIKEN", 0.0024, (cx, y - 0.0001, cz + 0.0002), "NewsInk")
    for k in range(5):
        last = None
        for i in range(27):
            x = cx + 0.0118 + i * 0.0016
            z = cz + 0.0076 - k * 0.0038 + 0.0009 * math.sin(i * 0.85)
            if last and x < w / 2 - 0.001:
                ln = math.hypot(x - last[0], z - last[1])
                b.box((ln * 1.06, 0.00004, 0.00036), ((x + last[0]) / 2, y - 0.0004, (z + last[1]) / 2), "NewsInk",
                      rot=(0, -math.degrees(math.atan2(z - last[1], x - last[0])), 0), bevel=0.0)
            last = (x, z)
    m.marker("Text_Address", (-0.030, y - 0.0006, 0.0560), xform=lean)
    b.xform = HOME
    m.export(os.path.join(OUT, "letter.glb"))


server_shelf()
shelf_box()
parts_box()
parts_envelope()
tyre_note()
letter()
print("MOVE_DONE")
