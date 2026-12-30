"""Paper in the garage for stage (a), and the roll of tape on the shelf. Exports ten models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_papers.py

Things that lie down have their origin at the bottom centre and are read from the -Y
side. Things on a wall have their origin on the wall and face -Y.

leaflet.glb        Gästrike Stadsnät's leaflet: an A4 folded in three, 99 x 210 mm, lying
                   with the cover sprung open. Object: Leaflet.
price_list.glb     Datorhallen's price list: three A4 sheets stapled at the top left, the
                   top right corner dog-eared. Object: PriceList. Marker: Text_Items.
cash_book.glb      An A5 cash book with a cloth spine that has seen other years, and the
                   shop's pen on it. Object: CashBook. Marker: Label_Year.
micke_mail.glb     One printed A4 that was folded once to go in a jacket pocket, with the
                   ring of a mug. Object: MickeMail. Marker: Text_Top.
isp_envelope.glb   The window envelope it comes in at the office, lying face up. Object:
                   IspEnvelope. Marker: Text_Address (top left of the address).
isp_letter.glb     One A4 held to a wall by two strips of masking tape. It was folded in
                   three and the bottom has come away from the wall.
                   Origin: centre of the sheet, on the wall. Object: IspLetter.
                   Markers: Text_Body, Text_Values, Text_Foot.
wall_calendar.glb  A give-away calendar from Lövbackens Däck (invented), with the page left
                   blank under the names of the days. Origin: the nail it hangs on, at the
                   wall. Object: WallCalendar. Marker: Page (top centre of the page).
calendar_type.glb  The words and numbers that are printed on it. Object: CalendarType, with
                   one object per word. Never placed in the room as it is.
tape_roll.glb      The roll of masking tape every label here was torn from. Lying flat.
                   Object: TapeRoll.
store_shelf.glb    A second, rougher wall shelf: a chipboard offcut 520 x 185 mm on two
                   zinc angle brackets. Origin on the wall at the back centre of the top
                   face, as wall_shelf.glb. Object: StoreShelf.

Text markers are in the frame of the print: -Y out of the paper, X along the line, Z up
the page, at the top centre of the column the text is set in. A Label3D takes the
marker's transform as it is. Long text is set by tools/godot/build_garage.gd with
system fonts, as handwriting is, so no font is baked into a model.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
HOME = kit._matrix((0, 0, 0), (0, 0, 0))
A4_W, A4_H = 0.210, 0.297
INK = "PrintDark"
sheet = kit.sheet


def arc(part, x, z, r_in, r_out, a0, a1, mat, y=-0.0003, steps=18, y_at=None):
    """Part of a flat ring, from angle a0 to a1 in degrees. y_at(x, z) follows a sloping sheet."""
    for i in range(steps):
        t0 = math.radians(a0 + (a1 - a0) * i / steps)
        t1 = math.radians(a0 + (a1 - a0) * (i + 1) / steps)
        corners = []
        for radius, t in ((r_in, t0), (r_out, t0), (r_out, t1), (r_in, t1)):
            px, pz = x + radius * math.cos(t), z + radius * math.sin(t)
            corners.append((px, y_at(px, pz) if y_at else y, pz))
        part.poly(corners, mat)


def dashes(part, x0, x1, z, mat, y=-0.0003, dash=0.004, gap=0.0025):
    x = x0
    while x + dash <= x1:
        part.box((dash, 0.00005, 0.0004), (x + dash / 2, y, z), mat, bevel=0.0)
        x += dash + gap


# ----------------------------------------------------------------------- leaflet
def leaflet():
    m = kit.Model("Leaflet")
    b = m.root
    w, h, t = 0.099, 0.210, 0.00022
    green = "StadsnatGreen"
    paper = "PaperGloss"

    # Back panel on the table. The flap with the order slip is folded in over it, and the
    # cover over that. Glossy paper does not stay shut.
    b.xform = marks.flat((0, 0, 0.0002))
    b.box((w, t, h), (0, t / 2, 0), paper, bevel=0.0)
    b.xform = kit._matrix((w / 2, 0, 0.0005), (-90, 1.0, 0))
    b.box((w - 0.002, t, h), (-(w - 0.002) / 2, t / 2, 0), paper, bevel=0.0)
    dashes(b, -w + 0.006, -0.004, -0.030, INK)
    b.text("TALONG", 0.0036, (-w + 0.008, -0.0003, -0.039), INK, align="LEFT", bold=True)
    b.text("Porto betalt", 0.0030, (-0.008, -0.0003, -0.039), INK, align="RIGHT")
    for z in (-0.054, -0.066, -0.078):
        b.box((0.0048, 0.00005, 0.0048), (-w + 0.0105, -0.0003, z), INK, bevel=0.0)
        b.box((0.0038, 0.00005, 0.0038), (-w + 0.0105, -0.00035, z), paper, bevel=0.0)
    for z, name in ((-0.054, "Bas"), (-0.066, "Villa"), (-0.078, "Företag")):
        b.text(name, 0.0040, (-w + 0.017, -0.0003, z), INK, align="LEFT")

    b.xform = HOME
    b.box((t, h, 0.0030), (-w / 2, 0, 0.0017), paper, bevel=0.0)
    b.xform = kit._matrix((-w / 2, 0, 0.0031), (-90, -9.0, 0))
    b.box((w, t, h), (w / 2, t / 2, 0), paper, bevel=0.0)
    band = 0.050
    b.box((w, 0.00005, band), (w / 2, -0.00012, h / 2 - band / 2), green, bevel=0.0)
    marks.stadsnat(b, 0.011, h / 2 - band / 2 - 0.001, 0.0086, paper, -0.0004)
    b.text("Fiber", 0.0250, (0.010, -0.0003, 0.026), green, align="LEFT", bold=True)
    b.text("ända hem.", 0.0138, (0.0105, -0.0003, 0.006), green, align="LEFT", bold=True)
    b.text("Kommunens eget nät.", 0.0049, (0.0105, -0.0003, -0.014), INK, align="LEFT")
    b.text("Nu grävs det på din gata.", 0.0049, (0.0105, -0.0003, -0.0215), INK, align="LEFT")
    # Three bars for three speeds, the only picture the municipality paid for.
    for i, (bar, name) in enumerate(((0.020, "Bas"), (0.046, "Villa"), (0.070, "Företag"))):
        z = -0.044 - i * 0.0125
        b.box((bar, 0.00005, 0.0052), (0.0105 + bar / 2, -0.0003, z), green, bevel=0.0)
        b.text(name, 0.0038, (0.0105 + bar + 0.003, -0.0003, z), INK, align="LEFT")
    b.box((w - 0.021, 0.00005, 0.0004), (w / 2, -0.0003, -0.084), INK, bevel=0.0)
    b.text("Beställ med talongen.", 0.0040, (0.0105, -0.0003, -0.0915), INK, align="LEFT", bold=True)
    b.xform = HOME
    m.export(os.path.join(OUT, "leaflet.glb"))


# -------------------------------------------------------------------- price list
def price_list():
    m = kit.Model("PriceList")
    b = m.root
    sx, sz = -0.089, 0.131  # the staple
    # Two sheets under the top one, swung a little round the staple.
    for layer, turn in ((0.0002, 1.1), (0.0005, -0.6)):
        b.xform = marks.flat((0, 0, layer)) @ kit._matrix((sx, 0, sz), (0, turn, 0))
        b.box((A4_W, 0.0002, A4_H), (-sx, 0.0001, -sz), "CopyPaper", bevel=0.0)
    page = marks.flat((0, 0, 0.0009))
    b.xform = page
    hw, hh, ear = A4_W / 2, A4_H / 2, 0.031
    b.poly([(-hw, 0, -hh), (hw, 0, -hh), (hw, 0, hh - ear), (hw - ear, 0, hh), (-hw, 0, hh)], "CopyPaper")
    # It is a photocopy: the shop's copier leaves a grey edge down one side. And it was
    # punched for a binder, four holes the Swedish way, 21, 70 and 21 mm apart.
    b.box((0.0042, 0.00005, A4_H - 0.006), (-hw + 0.0031, -0.00012, -0.001), "PaperShade", bevel=0.0)
    b.box((0.0007, 0.00005, A4_H - 0.050), (-hw + 0.0082, -0.00012, 0.012), "PaperShade", bevel=0.0)
    for z in (-0.056, -0.035, 0.035, 0.056):
        b.cyl(0.0028, 0.00005, (-hw + 0.0125, -0.0002, z + 0.0012), "Beech", rot=(90, 0, 0), segs=12)
    # The dog-ear: the corner folded forward, showing the blank back of the sheet.
    b.poly([(hw - ear, -0.0002, hh), (hw - ear + 0.002, -0.0034, hh - ear + 0.002), (hw, -0.0002, hh - ear)], "PaperShade")
    b.box((0.0118, 0.0007, 0.0007), (sx, -0.0003, sz), "BareZinc", rot=(0, 43, 0), bevel=0.0002)

    marks.datorhallen(b, -0.012, 0.112, 0.0185, INK, -0.0003)
    b.text("Prislista nätverk", 0.0074, (-0.085, -0.0003, 0.0800), INK, align="LEFT", bold=True)
    b.text("vintern 2008", 0.0056, (0.085, -0.0003, 0.0800), INK, align="RIGHT")
    b.box((0.170, 0.00005, 0.0007), (0, -0.0003, 0.0735), INK, bevel=0.0)
    b.text("Artikel", 0.0040, (-0.085, -0.0003, 0.0685), INK, align="LEFT")
    b.text("Pris inkl. moms", 0.0040, (0.085, -0.0003, 0.0685), INK, align="RIGHT")
    m.marker("Text_Items", (0, -0.0005, 0.0630), xform=page)
    b.box((0.170, 0.00005, 0.0004), (0, -0.0003, -0.0200), INK, bevel=0.0)
    b.text("Beställ per telefon  " + marks.SHOP_PHONE, 0.0052, (-0.085, -0.0003, -0.0290), INK, align="LEFT", bold=True)
    b.text("Vi kör ut nästa dag i Sandviken med omnejd.", 0.0040, (-0.085, -0.0003, -0.0375), INK, align="LEFT")
    b.text("14 dagars öppet köp på oanvända varor.", 0.0040, (-0.085, -0.0003, -0.0440), INK, align="LEFT")
    b.text("Sida 1 av 3", 0.0032, (0.085, -0.0003, -0.1370), INK, align="RIGHT")
    b.xform = HOME
    m.export(os.path.join(OUT, "price_list.glb"))


# --------------------------------------------------------------------- cash book
def cash_book():
    m = kit.Model("CashBook")
    b = m.root
    w, h = 0.150, 0.215
    board, block = 0.0020, 0.0088
    cloth, worn = "BookCloth", "BookClothWorn"
    hinge_x = -w / 2 + 0.004

    b.box((w, h, board), (0, 0, board / 2), "BookBlack", bevel=0.0006)
    b.box((w - 0.0075, h - 0.006, block), (0.0018, 0, board + block / 2), "PaperEdge", bevel=0.0)
    # Spine: cloth over a rounded back, rubbed pale at both ends and along the joint.
    spine_h = board * 2 + block + 0.0004
    b.box((0.0085, h + 0.0004, spine_h), (-w / 2 + 0.0030, 0, spine_h / 2), cloth, bevel=0.0032, segs=2)
    for y, length, z in ((-h / 2 + 0.006, 0.014, 0.0090), (-h / 2 + 0.018, 0.008, 0.0048), (h / 2 - 0.008, 0.017, 0.0072),
                         (h / 2 - 0.031, 0.006, 0.0105), (0.012, 0.022, 0.0118)):
        b.box((0.0010, length, 0.0036), (-w / 2 - 0.0010, y, z), worn, bevel=0.0004)

    # The top board lifts a little at the fore-edge, as a book does that has been opened a lot.
    cover = kit._matrix((hinge_x, 0, board + block), (0, -0.9, 0))
    b.xform = cover
    cw = w - 0.004
    b.box((cw, h, board), (cw / 2, 0, board / 2), "BookBlack", bevel=0.0006)
    top = board + 0.00005
    b.box((0.021, h + 0.0002, 0.0003), (0.0105, 0, top + 0.00005), cloth, bevel=0.0)
    b.box((0.0016, 0.060, 0.0003), (0.0200, -0.036, top + 0.00015), worn, bevel=0.0)
    b.box((0.0012, 0.026, 0.0003), (0.0203, 0.061, top + 0.00015), worn, bevel=0.0)
    # Cloth corners, and the one that has gone through to the board.
    c = 0.024
    b.xform = cover @ kit._matrix((0, 0, top + 0.0001), (-90, 0, 0))
    for sign, greyboard in ((1, False), (-1, True)):
        zc = sign * h / 2
        b.poly([(cw, 0, zc), (cw - c, 0, zc), (cw, 0, zc - sign * c)][::sign], cloth)
        if greyboard:
            g = 0.0075
            b.poly([(cw, -0.0001, zc), (cw - g, -0.0001, zc), (cw, -0.0001, zc - sign * g * 0.8)][::sign], "Greyboard")
    # Printed label, and a line for the year.
    lx, lz = cw / 2 + 0.010, 0.040
    b.box((0.086, 0.0002, 0.050), (lx, -0.0001, lz), "Paper", bevel=0.0)
    for inset, line in ((0.0030, 0.0007), (0.0046, 0.0003)):
        for dz in (-1, 1):
            b.box((0.086 - 2 * inset, 0.00005, line), (lx, -0.0004, lz + dz * (0.025 - inset)), INK, bevel=0.0)
        for dx in (-1, 1):
            b.box((line, 0.00005, 0.050 - 2 * inset), (lx + dx * (0.043 - inset), -0.0004, lz), INK, bevel=0.0)
    b.text("KASSABOK", 0.0092, (lx, -0.0004, lz + 0.0085), INK, bold=True)
    b.box((0.052, 0.00005, 0.0003), (lx, -0.0004, lz - 0.0125), INK, bevel=0.0)
    m.marker("Label_Year", (lx, -0.0007, lz - 0.0065), xform=b.xform)

    # The pen came with the mouse mat.
    r = 0.0038
    b.xform = cover @ kit._matrix((cw / 2 + 0.018, -0.052, top + r + 0.0002), (0, 0, -27))
    b.cyl(r, 0.094, (-0.050, 0, 0), "PenWhite", rot=(0, 90, 0), segs=12)
    b.lathe([(r, 0.0), (r * 0.92, 0.010), (0.0013, 0.021), (0.0006, 0.0245), (0, 0.0245)], "PadBlue", loc=(0.044, 0, 0),
            rot=(0, 90, 0), segs=12)
    b.cyl(r + 0.0003, 0.012, (-0.062, 0, 0), "PadBlue", rot=(0, 90, 0), segs=12, bevel=0.0008)
    b.cyl(r * 0.78, 0.0050, (-0.0668, 0, 0), "PadBlue", rot=(0, 90, 0), segs=10, bevel=0.0008)
    b.box((0.034, 0.0030, 0.0010), (-0.039, 0, r + 0.0011), "PadBlue", bevel=0.0004)
    b.box((0.0040, 0.0030, 0.0020), (-0.054, 0, r + 0.0006), "PadBlue", bevel=0.0004)
    b.text("Datorhallen", 0.0031, (0.012, -r * 0.74, r * 0.74), "PadBlue", rot=(-45, 0, 0), bold=True)
    b.xform = HOME
    m.export(os.path.join(OUT, "cash_book.glb"))


# -------------------------------------------------------------------- Micke's mail
def micke_mail():
    m = kit.Model("MickeMail")
    b = m.root
    ridge, edge = 0.0026, 0.0004
    slope = (ridge - edge) / (A4_H / 2)

    def lift(u, v):
        tent = edge + (ridge - edge) * (1.0 - abs(2.0 * v - 1.0))
        t = max(0.0, min(1.0, (u - v - 0.52) / 0.48))  # the near right corner has curled
        return tent + 0.0075 * t * t

    b.xform = marks.flat()
    sheet(b, A4_W, A4_H, lift, "Paper", nx=6, ny=8)
    b.box((A4_W - 0.001, 0.00005, 0.0005), (0, -ridge - 0.00005, 0), "PaperShade", bevel=0.0)

    def low(x, z):  # the lower half slopes down from the fold toward the reader
        return -(ridge + slope * z) - 0.00012

    # A mug stood on it twice. The second time it was moved before it had dried.
    arc(b, -0.046, -0.086, 0.0352, 0.0381, 20, 318, "CoffeeStain", y_at=low, steps=30)
    arc(b, -0.021, -0.079, 0.0356, 0.0372, 196, 262, "CoffeeStain", y_at=low, steps=8)
    b.lathe([(0, 0), (0.0026, 0), (0, 0.00005)], "CoffeeStain", loc=(0.010, low(0.010, -0.102), -0.102), rot=(90, 0, 0),
            segs=8, scale=(1.0, 0.7, 1.0))

    # The printed half. The page header is what the mail program put there.
    upper = marks.flat() @ kit._matrix((0, -ridge, 0), (-math.degrees(math.atan(slope)), 0, 0))
    b.xform = upper
    b.box((0.172, 0.00005, 0.0004), (0, -0.0003, 0.1300), INK, bevel=0.0)
    b.text("Sida 1 av 1", 0.0028, (0.086, -0.0003, 0.1335), INK, align="RIGHT")
    m.marker("Text_Top", (0, -0.0005, 0.1255), xform=upper)
    b.xform = HOME
    m.export(os.path.join(OUT, "micke_mail.glb"))


# -------------------------------------------------------------------- ISP letter
def isp_letter():
    m = kit.Model("IspLetter")
    b = m.root
    green = "StadsnatGreen"

    def lift(u, v):
        t = max(0.0, min(1.0, (0.34 - v) / 0.34))
        return 0.0006 + (0.004 + 0.011 * u) * t * t

    sheet(b, A4_W, A4_H, lift, "Paper", nx=6, ny=10)
    # It came folded in three. The top fold still shows.
    b.box((A4_W - 0.001, 0.00005, 0.0005), (0, -0.00065, 0.0495), "PaperShade", bevel=0.0)
    marks.stadsnat(b, -0.086, 0.1235, 0.0084, green, -0.0009)
    b.text("Kundtjänst  08-465 004 60", 0.0031, (0.086, -0.0009, 0.1275), INK, align="RIGHT")
    b.text("Box 14, 811 21 Sandviken", 0.0031, (0.086, -0.0009, 0.1225), INK, align="RIGHT")
    b.box((0.172, 0.00005, 0.0006), (0, -0.0009, 0.1090), green, bevel=0.0)
    m.marker("Text_Body", (0, -0.0011, 0.1010))
    m.marker("Text_Values", (0, -0.0011, 0.0370))
    m.marker("Text_Foot", (0, -0.0011, 0.0020))
    # Two strips of masking tape, torn off with the teeth and put on one at a time.
    for x, z, turn, length in ((-0.084, 0.1445, 11.0, 0.050), (0.080, 0.1400, -19.0, 0.043)):
        b.box((length, 0.0004, 0.019), (x, -0.0009, z), "MaskingTape", rot=(0, turn, 0), bevel=0.0)
    m.export(os.path.join(OUT, "isp_letter.glb"))


# ------------------------------------------------------- the envelope it comes in
def isp_envelope():
    """A window envelope, C5, as it falls through a door: face up, one corner bent by the flap of the letter box."""
    m = kit.Model("IspEnvelope")
    b = m.root
    w, h = 0.229, 0.162
    b.xform = marks.flat((0, 0, 0.0006))

    def lift(u, v):
        t = max(0.0, min(1.0, (u + v - 1.55) / 0.45))
        return 0.0007 + 0.0016 * math.sin(math.pi * u) + 0.010 * t * t

    sheet(b, w, h, lift, "Paper", nx=10, ny=8)
    marks.stadsnat(b, -0.098, 0.0600, 0.0074, "StadsnatGreen", -0.0028)
    # The window, with what can be seen of the letter behind it.
    b.box((0.090, 0.00005, 0.036), (-0.052, -0.0026, -0.006), "PaperShade", bevel=0.0)
    b.box((0.088, 0.00005, 0.034), (-0.052, -0.0027, -0.006), "PaperGloss", bevel=0.0)
    m.marker("Text_Address", (-0.092, -0.0030, 0.0065))
    # Paid by the bulk, so there is a printed square where the stamp would be.
    b.box((0.028, 0.00005, 0.022), (0.092, -0.0026, 0.0590), INK, bevel=0.0)
    b.box((0.0268, 0.00005, 0.0208), (0.092, -0.0027, 0.0590), "Paper", bevel=0.0)
    b.text("PORTO", 0.0042, (0.092, -0.0029, 0.0635), INK, bold=True)
    b.text("BETALT", 0.0042, (0.092, -0.0029, 0.0575), INK, bold=True)
    b.xform = HOME
    m.export(os.path.join(OUT, "isp_envelope.glb"))


# ----------------------------------------------------------------- wall calendar
def wall_calendar():
    m = kit.Model("WallCalendar")
    b = m.root
    cw, ch, hole = 0.300, 0.440, 0.012
    card_top = hole
    blue = "CalendarBlue"
    light = "Paper"

    b.box((cw, 0.0015, ch), (0, -0.00125, card_top - ch / 2), "CalendarCard", bevel=0.0004)
    b.cyl(0.0032, 0.0002, (0, -0.0021, 0), "PortCavity", rot=(90, 0, 0), segs=12)
    b.cyl(0.0012, 0.013, (0, 0.001, 0.0008), "BareZinc", rot=(82, 0, 0), segs=6)
    b.cyl(0.0026, 0.0008, (0, -0.0119, 0.0026), "BareZinc", rot=(82, 0, 0), segs=8)

    # The workshop's panel.
    head = 0.104
    y = -0.0022
    b.box((cw, 0.0002, head), (0, y + 0.0001, card_top - head / 2), blue, bevel=0.0)
    marks.tyre(b, -0.107, -0.043, 0.027, light, y - 0.0002)
    b.text("LÖVBACKENS", 0.0178, (-0.070, y - 0.0002, -0.0270), light, align="LEFT", bold=True)
    b.text("DÄCK & FÄLG", 0.0118, (-0.070, y - 0.0002, -0.0465), light, align="LEFT", bold=True)
    b.box((0.205, 0.00005, 0.0006), (0.0325, y - 0.0002, -0.0570), light, bevel=0.0)
    b.text("Skifte   Balansering   Däckhotell", 0.0060, (-0.070, y - 0.0002, -0.0655), light, align="LEFT")
    b.text("Sandviken   070-174 06 87", 0.0060, (-0.070, y - 0.0002, -0.0765), light, align="LEFT")

    # The month pad hangs from a tin strip. The sheets have dried and stand off at the bottom.
    pw, ph, pt = 0.264, 0.302, 0.0032
    pad_top = card_top - head - 0.008
    pad = kit._matrix((0, y, pad_top), (-1.4, 0, 0))
    b.xform = pad
    b.box((pw, pt, ph), (0, -pt / 2, -ph / 2), "PaperEdge", bevel=0.0)
    b.box((pw + 0.002, pt + 0.0012, 0.011), (0, -pt / 2, -0.0045), "BareZinc", bevel=0.0006)
    f = -pt - 0.00005
    b.box((pw, 0.00005, ph - 0.010), (0, f, -ph / 2 - 0.005), light, bevel=0.0)
    f -= 0.0002

    # Only what is the same on every page. game/devices/wall_calendar.gd prints the month,
    # with the type in calendar_type.glb.
    for i, day in enumerate(("Må", "Ti", "On", "To", "Fr", "Lö", "Sö")):
        b.text(day, 0.0066, (-0.078 + i * 0.0318, f, -0.0570), "PrintRed" if i == 6 else INK)
    b.text("v.", 0.0052, (-0.116, f, -0.0570), INK)
    b.box((pw - 0.016, 0.00005, 0.0008), (0, f, -0.0645), INK, bevel=0.0)
    m.marker("Page", (0, f, 0), xform=pad)
    b.xform = HOME
    m.export(os.path.join(OUT, "wall_calendar.glb"))


MONTHS = ("JANUARI", "FEBRUARI", "MARS", "APRIL", "MAJ", "JUNI", "JULI", "AUGUSTI", "SEPTEMBER", "OKTOBER", "NOVEMBER", "DECEMBER")
HOLIDAYS = {"Nyarsdagen": "Nyårsdagen", "Trettondedagen": "Trettondedag jul", "Langfredagen": "Långfredagen", "Paskdagen": "Påskdagen",
            "Annandagpask": "Annandag påsk", "Forstamaj": "Första maj", "Himmelsfard": "Kristi himmelsf.", "Pingstdagen": "Pingstdagen",
            "Nationaldagen": "Nationaldagen", "Midsommar": "Midsommardag", "Allahelgon": "Alla helgons dag", "Juldagen": "Juldagen",
            "Annandagjul": "Annandag jul"}
# What the workshop has to say, by season. Two lines each.
SEASONS = {"Winter": ("Boka däckskiftet i tid.", "Sommardäck på från 1 april."), "Spring": ("Dubbdäcken av i tid.", "Vi tar emot gamla däck."),
           "Summer": ("Stängt vecka 29 och 30.", "Kör försiktigt."), "Autumn": ("Boka däckskiftet i tid.", "Vinterdäck på till 1 december."),
           "December": ("Öppet mellandagarna.", "God jul önskar Lennart.")}


def calendar_type():
    """Every word and number a page of the calendar can need, each as an object of its own."""
    m = kit.Model("CalendarType")
    # Three scraps that only carry the colours, so that the game finds them.
    for i, mat in enumerate((INK, "PrintRed", "PaperShade")):
        m.root.box((0.001, 0.001, 0.001), (i * 0.002, 0, 0), mat, bevel=0.0)

    def piece(name, body, size, align="CENTER", bold=False):
        m.part(name).text(body, size, (0, 0, 0), INK, align=align, bold=bold)
    for i, name in enumerate(MONTHS):
        piece("Month_%d" % (i + 1), name, 0.0178, "LEFT", True)
        piece("Next_%d" % (i + 1), name, 0.0082, "LEFT", True)
    for year in range(2008, 2021):
        piece("Year_%d" % year, str(year), 0.0178, "RIGHT")
    for day in range(1, 32):
        piece("Day_%d" % day, str(day), 0.0128, bold=True)
        piece("Small_%d" % day, str(day), 0.0060)
    for week in range(1, 54):
        piece("Week_%d" % week, str(week), 0.0052)
    for name, body in HOLIDAYS.items():
        piece("Holiday_" + name, body, 0.0030)
    for name, lines in SEASONS.items():
        for i, body in enumerate(lines):
            piece("Season_%s_%d" % (name, i + 1), body, 0.0046, "LEFT")
    m.part("Line").box((0.248, 0.00005, 0.0003), (0, 0, 0), INK, bevel=0.0)
    m.export(os.path.join(OUT, "calendar_type.glb"))


# --------------------------------------------------------------------- tape roll
def tape_roll():
    m = kit.Model("TapeRoll")
    b = m.root
    width = 0.024
    b.lathe([(0.0380, 0.0), (0.0455, 0.0), (0.0455, width), (0.0380, width), (0.0380, 0.0)], "MaskingTape", segs=32)
    b.lathe([(0.0365, 0.0003), (0.0381, 0.0003), (0.0381, width - 0.0003), (0.0365, width - 0.0003), (0.0365, 0.0003)],
            "Cardboard", segs=32)
    # The loose end, folded back on itself so it can be found again.
    b.box((0.016, 0.0006, width - 0.0006), (0.0372, -0.0290, width / 2), "MaskingTape", rot=(0, 0, 52), bevel=0.0)
    m.export(os.path.join(OUT, "tape_roll.glb"))


# ------------------------------------------------------------------- store shelf
def store_shelf():
    m = kit.Model("StoreShelf")
    b = m.root
    # An offcut of the chipboard the bench shelf was cut from, on two zinc angle brackets
    # from the same bag as the screws. Origin on the wall, back centre of the top face.
    w, d, t = 0.520, 0.185, 0.016
    b.box((w, d, t), (0, -d / 2, -t / 2), "Chipboard", bevel=0.0008)
    for x, lean in ((-0.172, 0.0), (0.196, 1.2)):
        b.box((0.024, 0.0022, 0.126), (x, -0.0011, -t - 0.063), "BareZinc", rot=(0, lean, 0), bevel=0.0005)
        b.box((0.024, 0.150, 0.0022), (x, -0.075, -t - 0.0011), "BareZinc", bevel=0.0005)
        b.poly([(x, -0.003, -t - 0.050), (x, -0.003, -t - 0.003), (x, -0.050, -t - 0.003)], "BareZinc")
        b.poly([(x, -0.050, -t - 0.003), (x, -0.003, -t - 0.003), (x, -0.003, -t - 0.050)], "BareZinc")
        for z in (-0.034, -0.104):
            b.cyl(0.0034, 0.0012, (x + 0.001, -0.0022, -t + z), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # The saw wandered at one end.
    b.box((0.0005, d - 0.004, t - 0.002), (w / 2 + 0.0001, -d / 2, -t / 2), "CardboardDark", bevel=0.0)
    m.export(os.path.join(OUT, "store_shelf.glb"))


leaflet()
store_shelf()
price_list()
cash_book()
micke_mail()
isp_letter()
isp_envelope()
wall_calendar()
calendar_type()
tape_roll()
print("PAPERS_DONE")
