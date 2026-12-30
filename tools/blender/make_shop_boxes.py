"""The boxes Datorhallen leaves inside the garage door. Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_shop_boxes.py

shop_box_router.glb  300 x 220 x 110 mm. Object: ShopBox.
shop_box_switch.glb  240 x 170 x 85 mm, taped by someone else. Object: ShopBox.

Origin at the bottom centre. The side with the maker's label faces -Y.
Brown shipping boxes closed with the shop's own printed tape. The shop writes the order
number on the delivery label by hand.
Markers, both in the frame of their print (-Y out of the surface, X along the line):
  Label_Order  on the delivery label, on the line after "Order nr"
  Label_Model  on the maker's label (router box only: the game writes R5 or R5G there)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
HOME = kit._matrix((0, 0, 0), (0, 0, 0))


def tape_print(part, x0, x1, y, z, yaw, first):
    """The shop's name along a strip of tape lying on top of the box, from x0 to x1."""
    step = 0.118
    x = x0 + first
    while x < x1 - 0.045:
        part.text("Datorhallen", 0.0125, (x, y + 0.006, z), "PadBlue", rot=(-90, 0, yaw), bold=True)
        part.text(marks.SHOP_PHONE, 0.0058, (x + 0.004, y - 0.0085, z), "PadBlue", rot=(-90, 0, yaw))
        x += step


def shop_box(variant):
    router = variant == "router"
    w, d, h = (0.300, 0.220, 0.110) if router else (0.240, 0.170, 0.085)
    m = kit.Model("ShopBox")
    b = m.root
    front = -d / 2
    top = h

    b.box((w, d, h), (0, 0, h / 2), "Cardboard", bevel=0.0025)
    # The flaps meet a little off centre, and the short flaps show as a line on each end.
    seam_y = 0.004 if router else -0.003
    b.box((w - 0.008, 0.003, 0.0003), (0, seam_y, top + 0.00005), "CardboardDark", bevel=0.0)
    for side in (-1, 1):
        b.box((0.0003, d - 0.010, 0.0012), (side * (w / 2 + 0.00005), 0, top - 0.0045), "CardboardDark", bevel=0.0)

    # The shop's tape: one run over the seam and down both ends, put on from the roll in one pull.
    tape_w = 0.048
    tape_y = seam_y + (0.007 if router else -0.005)
    yaw = 1.1 if router else -1.6
    b.box((w + 0.0014, tape_w, 0.0005), (0, tape_y, top + 0.00035), "ShopTape", rot=(0, 0, yaw), bevel=0.0)
    drops = (0.058, 0.041) if router else (0.036, 0.052)
    for side, drop in zip((-1, 1), drops):
        skew = side * 0.5 * w * 0.0192 * (1 if router else -1.45)
        b.box((0.0005, tape_w, drop), (side * (w / 2 + 0.00035), tape_y + skew, top - drop / 2), "ShopTape", bevel=0.0)
    tape_print(b, -w / 2, w / 2, tape_y, top + 0.0008, yaw, 0.052 if router else 0.071)
    if router:
        # The first pull tore off short, so there is a second piece across one corner.
        b.box((0.092, 0.046, 0.0005), (0.096, -0.066, top + 0.00085), "ShopTape", rot=(0, 0, 63), bevel=0.0)
        b.text("Datorhallen", 0.0125, (0.094, -0.070, top + 0.0013), "PadBlue", rot=(-90, 0, 63), bold=True)
    else:
        # This one got tape round the middle as well.
        b.box((0.046, d + 0.0014, 0.0005), (0.058, 0, top + 0.00085), "ShopTape", rot=(0, 0, 2.4), bevel=0.0)
        for side, drop in ((-1, 0.047), (1, 0.030)):
            b.box((0.046, 0.0005, drop), (0.058 - side * 0.0035, side * (d / 2 + 0.00035), top - drop / 2), "ShopTape", bevel=0.0)
        b.text("Datorhallen", 0.0125, (0.0575, 0.046, top + 0.0013), "PadBlue", rot=(-90, 0, 92.4), bold=True)

    # Delivery label on the lid.
    lx, ly, turn = (-0.078, -0.060, -5.0) if router else (-0.052, 0.046, 3.5)
    lw, lh = 0.105, 0.068
    b.xform = kit._matrix((lx, ly, top + 0.0002), (-90, 0, turn))
    b.box((lw, 0.0002, lh), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    marks.datorhallen(b, 0.0, 0.0195, 0.0105, "PrintDark", -0.0003)
    b.box((lw - 0.010, 0.00005, 0.0005), (0, -0.0003, 0.0050), "PrintDark", bevel=0.0)
    b.text("LEVERANS", 0.0048, (-lw / 2 + 0.006, -0.0003, -0.0015), "PrintDark", align="LEFT", bold=True)
    b.text("Kolli 1 av 1", 0.0036, (lw / 2 - 0.006, -0.0003, -0.0015), "PrintDark", align="RIGHT")
    b.text("Order nr", 0.0040, (-lw / 2 + 0.006, -0.0003, -0.0190), "PrintDark", align="LEFT")
    b.box((0.058, 0.00005, 0.0004), (0.014, -0.0003, -0.0225), "PrintDark", bevel=0.0)
    m.marker("Label_Order", (0.014, -0.0006, -0.0165), xform=b.xform)
    b.xform = HOME

    # Maker's label on the long side, where the shop's shelf showed it.
    sx, sz = (0.072, 0.058) if router else (-0.050, 0.046)
    sw, sh = (0.094, 0.042) if router else (0.086, 0.040)
    b.xform = kit._matrix((sx, front - 0.0002, sz), (0, -1.2 if router else 0.8, 0))
    b.box((sw, 0.0002, sh), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    b.text("tallnet", 0.0098, (-sw / 2 + 0.006, -0.0003, 0.0085), "PrintDark", align="LEFT", bold=True)
    if router:
        m.marker("Label_Model", (0.026, -0.0006, 0.0085), xform=b.xform)
        b.text("Broadband Router   1 x Internet   4 x LAN", 0.0027, (-sw / 2 + 0.006, -0.0003, -0.0035), "PrintDark", align="LEFT")
    else:
        b.text("S8", 0.0098, (0.012, -0.0003, 0.0085), "PrintDark", align="LEFT")
        b.text("Switch  8 x 10/100", 0.0027, (-sw / 2 + 0.006, -0.0003, -0.0035), "PrintDark", align="LEFT")
    marks.barcode(b, -sw / 2 + 0.006, -0.0125, 0.0080, "PrintDark", -0.0003, seed=4 if router else 11, bars=20, unit=0.0005)
    b.xform = HOME

    # It stood in the van and then on a wet floor: one scuffed corner, a dark edge at the bottom.
    cx, cy = (w / 2, front) if router else (-w / 2, d / 2)
    sgn_x, sgn_y = (1, -1) if router else (-1, 1)
    b.box((0.030, 0.0004, 0.020), (cx - sgn_x * 0.017, cy + sgn_y * 0.00005, 0.012), "CardboardDark", rot=(0, 9, 0), bevel=0.0)
    b.box((0.0004, 0.036, 0.016), (cx + sgn_x * 0.00005, cy - sgn_y * 0.020, 0.010), "CardboardDark", bevel=0.0)
    for x, width, height in ((-0.060, 0.090, 0.007), (-0.012, 0.050, 0.012), (0.045, 0.070, 0.005)):
        b.box((width, 0.0004, height), (x * w / 0.3, -front + 0.00005, height / 2 + 0.0015), "CardboardDark", bevel=0.0)
    m.export(os.path.join(OUT, "shop_box_%s.glb" % variant))


shop_box("router")
shop_box("switch")
print("SHOP_BOXES_DONE")
