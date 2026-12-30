"""The paper of stage (b): the page from the local paper and the firm's invoices. Exports
four models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_firm_papers.py

advert.glb        A page torn out of Jäderbladet's small ads, 178 x 246 mm, with a ring in
                  pen round one of them. Lies flat, read from -Y. Object: Advert.
                  Markers, each the top left corner of an ad's text: Ad_Server, Ad_Freezer,
                  Ad_Shovel, Ad_Sled, Ad_Choir. tools/godot/build_garage.gd sets the text
                  from data/advert.json.
invoice_pad.glb   A pad of printed invoice forms in sets of three: white, yellow, pink. The
                  first sets are used and the near right corner has curled. A5, lying flat.
                  Object: InvoicePad.
invoice_copy.glb  The yellow copy of one of those forms, on a nail in the wall. Origin at
                  the nail, on the wall, facing -Y. Object: InvoiceCopy.
                  Markers for what is written on it: Text_Firm, Text_Number, Text_Customer,
                  Text_Line, Text_Sum, Text_Paid.
invoice_copy_more.glb  The same without the nail, for the copies pushed on over the first.
                  Object: InvoiceCopyMore. The same markers.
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
INK = "NewsInk"
A5_W, A5_H = 0.148, 0.210


def advert():
    m = kit.Model("Advert")
    b = m.root
    page = marks.flat((0, 0, 0.0010))
    b.xform = page
    # Torn against the edge of a table along the top and left, freehand along the rest.
    edge = [(-0.0880, 0.1225), (-0.0610, 0.1212), (-0.0300, 0.1230), (0.0050, 0.1218), (0.0420, 0.1228), (0.0700, 0.1205), (0.0885, 0.1216),
            (0.0872, 0.0900), (0.0890, 0.0610), (0.0868, 0.0330), (0.0884, 0.0040), (0.0858, -0.0260), (0.0880, -0.0540), (0.0850, -0.0800),
            (0.0790, -0.0935), (0.0640, -0.0985), (0.0505, -0.0940), (0.0370, -0.1025), (0.0190, -0.1090), (0.0040, -0.1070), (-0.0150, -0.1165),
            (-0.0340, -0.1190), (-0.0520, -0.1162), (-0.0700, -0.1225), (-0.0868, -0.1200), (-0.0862, -0.0800), (-0.0878, -0.0350), (-0.0866, 0.0200),
            (-0.0882, 0.0700)]
    # The torn fibres show pale outside the print.
    b.poly([(x * 1.012, 0.0003, z * 1.010) for x, z in reversed(edge)], "Paper")
    b.poly([(x, 0.0, z) for x, z in reversed(edge)], "Newsprint")
    y = -0.0002
    b.text("Jäderbladet", 0.0088, (-0.0820, y, 0.1140), INK, align="LEFT", bold=True)
    b.text("14", 0.0070, (0.0810, y, 0.1140), INK, align="RIGHT")
    b.box((0.1640, 0.00005, 0.0004), (0, y, 0.1078), INK, bevel=0.0)
    b.box((0.1640, 0.00005, 0.0108), (0, y, 0.1005), INK, bevel=0.0)
    b.text("KÖP & SÄLJ", 0.0085, (0, y - 0.0001, 0.1003), "Newsprint", bold=True)
    b.box((0.0003, 0.00005, 0.1880), (0.0010, y, -0.0005), INK, bevel=0.0)
    left, right = -0.0800, 0.0055
    for name, x, z in (("Ad_Server", left, 0.0900), ("Ad_Freezer", left, -0.0310), ("Ad_Choir", left, -0.0830),
                       ("Ad_Shovel", right, 0.0900), ("Ad_Sled", right, 0.0290)):
        m.marker(name, (x, -0.0005, z), xform=page)
    for x, z, w in ((-0.0405, -0.0255, 0.0780), (-0.0405, -0.0780, 0.0780), (0.0435, 0.0345, 0.0750), (0.0435, -0.0220, 0.0750)):
        b.box((w, 0.00005, 0.0004), (x, y, z), INK, bevel=0.0)
    # The bottom right is a picture ad that somebody cut through: a bed, half of it.
    b.box((0.0740, 0.00005, 0.0520), (0.0438, y, -0.0520), "NewsGrey", bevel=0.0)
    b.box((0.0620, 0.00005, 0.0140), (0.0438, y - 0.0001, -0.0600), "Newsprint", bevel=0.0)
    b.box((0.0040, 0.00005, 0.0330), (0.0150, y - 0.00015, -0.0560), INK, bevel=0.0)
    b.box((0.0170, 0.00005, 0.0070), (0.0262, y - 0.00015, -0.0500), "Paper", rot=(0, -4, 0), bevel=0.0)
    b.text("SOV GOTT", 0.0088, (0.0438, y - 0.0002, -0.0345), "Newsprint", bold=True)
    # The ring: one and a half turns with a ballpoint that skipped.
    cx, cz, rx, rz = -0.0415, 0.0360, 0.0425, 0.0610
    steps = 76
    last = None
    for i in range(steps + 1):
        t = i / steps
        a = math.radians(118 - 520 * t)
        grow = 1.0 + 0.075 * t + 0.030 * math.sin(a * 2 + 0.7) + 0.018 * math.sin(a * 3 + 5 * t)
        p = (cx + rx * grow * math.cos(a) - 0.0020 * t, cz + 0.0030 * t + rz * grow * math.sin(a))
        if last and i not in (31, 32, 58):
            ln = math.dist(p, last)
            b.box((ln * 1.08, 0.00005, 0.00075), ((p[0] + last[0]) / 2, y - 0.0003, (p[1] + last[1]) / 2), "PenBlue",
                  rot=(0, -math.degrees(math.atan2(p[1] - last[1], p[0] - last[0])), 0), bevel=0.0)
        last = p
    # Folded once to go in a pocket: the crease.
    b.box((0.1735, 0.00005, 0.0005), (0, y - 0.00005, -0.0010), "NewsGrey", bevel=0.0)
    b.xform = HOME
    m.export(os.path.join(OUT, "advert.glb"))


def form(b, m, y, copy, markers):
    """The printed form in the part's frame, centre of the sheet at the origin, facing -Y."""
    green = "FormGreen"
    hw, hh = A5_W / 2, A5_H / 2
    b.text("FAKTURA", 0.0112, (hw - 0.009, y, hh - 0.0150), green, align="RIGHT", bold=True)
    if copy:
        b.text("KOPIA", 0.0056, (hw - 0.009, y, hh - 0.0245), "PrintRed", align="RIGHT", bold=True)
    for x, z, w, name in ((-0.034, hh - 0.0300, 0.062, "Från"), (-0.034, hh - 0.0560, 0.062, "Till"), (0.0345, hh - 0.0400, 0.061, "Nr"),
                          (0.0345, hh - 0.0560, 0.061, "Datum")):
        b.box((w, 0.00005, 0.0003), (x, y, z), green, bevel=0.0)
        b.text(name, 0.0032, (x - w / 2, y, z - 0.0030), green, align="LEFT")
    top, bottom = hh - 0.0680, -hh + 0.0440
    for z, line in ((top, 0.0006), (top - 0.0075, 0.0003), (bottom, 0.0006)):
        b.box((0.1300, 0.00005, line), (0, y, z), green, bevel=0.0)
    z = top - 0.0075
    while z - 0.0085 > bottom + 0.002:
        z -= 0.0085
        b.box((0.1300, 0.00005, 0.00018), (0, y, z), green, bevel=0.0)
    for x in (-0.0650, 0.0320, 0.0650):
        b.box((0.0003, 0.00005, top - bottom), (x, y, (top + bottom) / 2), green, bevel=0.0)
    b.text("Avser", 0.0036, (-0.0625, y, top - 0.0038), green, align="LEFT")
    b.text("Kronor", 0.0036, (0.0625, y, top - 0.0038), green, align="RIGHT")
    b.box((0.0330, 0.00005, 0.0105), (0.0485, y, bottom - 0.0100), green, bevel=0.0)
    b.box((0.0318, 0.00005, 0.0093), (0.0485, y - 0.00005, bottom - 0.0100), "CarbonYellow" if copy else "Paper", bevel=0.0)
    b.text("Att betala", 0.0042, (0.0290, y, bottom - 0.0100), green, align="RIGHT", bold=True)
    b.text("Faktura i 3 ex.  Nr 210", 0.0026, (-0.0650, y, -hh + 0.0080), green, align="LEFT")
    if markers:
        for name, x, mz in (("Text_Firm", -0.0640, hh - 0.0200), ("Text_Customer", -0.0640, hh - 0.0460), ("Text_Number", 0.0120, hh - 0.0310),
                            ("Text_Date", 0.0120, hh - 0.0470), ("Text_Line", -0.0620, top - 0.0095), ("Text_Sum", 0.0620, bottom - 0.0062),
                            ("Text_Paid", -0.0100, -0.0300)):
            m.marker(name, (x, y - 0.0006, mz), xform=b.xform)


def invoice_pad():
    m = kit.Model("InvoicePad")
    b = m.root
    b.box((A5_W + 0.001, A5_H + 0.001, 0.0012), (0, 0, 0.0006), "Greyboard", bevel=0.0003)
    # Sets of three, not squared up any more. The colours show along the edges.
    z = 0.0012
    jog = (0.0004, -0.0003, 0.0007, 0.0000, -0.0006, 0.0003, 0.0009, -0.0002, 0.0005)
    colours = ("CarbonPink", "CarbonYellow", "Paper")
    for i in range(9):
        t = 0.00105
        b.box((A5_W - 0.0010, A5_H - 0.0010, t), (jog[i] * 0.8, -abs(jog[(i + 4) % 9]), z + t / 2), colours[i % 3], bevel=0.0)
        z += t
    # The top sheet has been leant on: its near right corner stands up.
    b.xform = marks.flat((0, 0, z + 0.0002))

    def lift(u, v):
        t = max(0.0, min(1.0, (u - v - 0.45) / 0.55))
        return 0.0001 + 0.0135 * t * t
    for back_by, mat, k in ((0.0, "CarbonYellow", 0.55), (0.0006, "Paper", 1.0)):
        kit.sheet(b, A5_W - 0.001, A5_H - 0.001, lambda u, v, k=k, o=back_by: lift(u, v) * k + o, mat, nx=8, ny=10)
    form(b, m, -0.00095, False, False)
    b.xform = HOME
    # Cloth tape over the glued edge, and what is left of the sets that are gone.
    b.box((A5_W + 0.002, 0.0190, 0.0003), (0, A5_H / 2 - 0.0090, z + 0.0013), "FormGreen", bevel=0.0)
    b.box((A5_W + 0.002, 0.0004, z + 0.0012), (0, A5_H / 2 + 0.0006, (z + 0.0012) / 2), "FormGreen", bevel=0.0)
    for x, w, yy in ((-0.052, 0.040, 0.0030), (-0.012, 0.036, 0.0046), (0.030, 0.046, 0.0022), (0.064, 0.018, 0.0052)):
        b.box((w, yy, 0.0003), (x, A5_H / 2 - 0.0185 - yy / 2, z + 0.0012), "CarbonPink", bevel=0.0)
    # The sheet of carbon paper lies under the first set and sticks out at the side.
    b.box((0.0600, 0.1900, 0.0002), (-0.0490, -0.0060, z - 0.0021), "CalendarBlue", rot=(0, 0, 2.2), bevel=0.0)
    m.export(os.path.join(OUT, "invoice_pad.glb"))


def invoice_copy(first=True):
    m = kit.Model("InvoiceCopy" if first else "InvoiceCopyMore")
    b = m.root
    # Pushed onto the nail through the middle of the top edge. It hangs, and the foot stands off.
    drop = A5_H / 2 - 0.010
    b.xform = kit._matrix((0, 0, -drop), (0, 0, 0))

    def lift(u, v):
        t = 1.0 - v
        if first:
            return 0.0010 + 0.0035 * t + 0.0090 * max(0.0, (0.30 - v) / 0.30) ** 2 * (0.4 + 0.6 * u)
        # The later ones have one under them, and curl at the other corner.
        return 0.0010 + 0.0035 * t + 0.0090 * max(0.0, (0.30 - v) / 0.30) ** 2 * (1.0 - 0.35 * u)
    kit.sheet(b, A5_W, A5_H, lift, "CarbonYellow", nx=6, ny=12)
    b.xform = kit._matrix((0, -0.0011, -drop), (-0.96, 0, 0)) @ kit._matrix((0, -0.00175, 0), (0, 0, 0))
    form(b, m, -0.0011, True, True)
    b.xform = HOME
    if first:
        b.cyl(0.0016, 0.034, (0, 0.006, -0.0030), "BareZinc", rot=(82, 0, 0), segs=8)
        b.cyl(0.0034, 0.0010, (0, -0.0275, 0.0018), "BareZinc", rot=(82, 0, 0), segs=10)
    m.export(os.path.join(OUT, "invoice_copy.glb" if first else "invoice_copy_more.glb"))


advert()
invoice_pad()
invoice_copy()
invoice_copy(False)
print("FIRM_PAPERS_DONE")
