"""The invented marks of stage (a), drawn the same way on every model that carries them.

Everything is drawn in the part's current frame (part.xform), facing -Y, with X to the
right and Z up. A page lying on a table uses the frame from `flat()`.

Gästrike Stadsnät  The invented municipal network. A duct seen end-on with one fibre
                   drawn into its middle, which is also a G. Then the name in two lines.
Lövbackens Däck    The invented tyre workshop that gave away the wall calendar. A tyre.
Bergfors           The invented maker of servers. A hill with water coming down it in steps.
Datorhallen        The shop. Its name, a rule, and the phone number, as on the mouse mat.
"""
import math

import kit

SHOP_PHONE = "070-174 06 43"


def flat(loc=(0.0, 0.0, 0.0), yaw=0.0):
    """The frame of a page lying on a table, read from the -Y side."""
    return kit._matrix(loc, (-90, 0, yaw))


def stadsnat_device(part, x, z, r, mat, y=-0.0003):
    """A duct seen end-on with one fibre drawn into its middle. It also reads as a G.

    (x, z) is the centre of the ring, r its outer radius.
    """
    inner = r * 0.68
    steps = 26
    start, end = math.radians(38), math.radians(360)
    for i in range(steps):
        a1 = start + (end - start) * i / steps
        a2 = start + (end - start) * (i + 1) / steps
        part.poly([(x + inner * math.cos(a1), y, z + inner * math.sin(a1)), (x + r * math.cos(a1), y, z + r * math.sin(a1)),
                   (x + r * math.cos(a2), y, z + r * math.sin(a2)), (x + inner * math.cos(a2), y, z + inner * math.sin(a2))], mat)
    bar = r - inner
    part.box((r * 0.94, 0.00005, bar), (x + r * 0.53, y, z - bar / 2), mat, bevel=0.0)
    part.cyl(bar * 0.86, 0.00005, (x + r * 0.06, y, z - bar / 2), mat, rot=(90, 0, 0), segs=12)


def stadsnat(part, x, z, size, mat, y=-0.0003):
    """Device and two-line wordmark. (x, z) is the left edge at mid height; size is the letter height."""
    r = size * 0.92
    stadsnat_device(part, x + r, z + size * 0.12, r, mat, y)
    part.text("gästrike", size, (x + r * 2.75, y, z + size * 0.62), mat, align="LEFT", bold=True)
    part.text("stadsnät", size, (x + r * 2.75, y, z - size * 0.62), mat, align="LEFT")


def tyre(part, x, z, r, mat, y=-0.0003):
    """A wheel seen from the side: a fat tyre, the rim inside it, five spokes and a hub."""
    for lo, hi, segs in ((0.70, 1.0, 36), (0.52, 0.61, 28)):
        part.lathe([(r * lo, 0), (r * hi, 0), (r * hi, 0.00005), (r * lo, 0.00005), (r * lo, 0)], mat,
                   loc=(x, y, z), rot=(90, 0, 0), segs=segs)
    part.cyl(r * 0.17, 0.00005, (x, y, z), mat, rot=(90, 0, 0), segs=14)
    for i in range(5):
        a = math.radians(72 * i + 18)
        part.box((r * 0.40, 0.00005, r * 0.085), (x + r * 0.34 * math.cos(a), y, z + r * 0.34 * math.sin(a)), mat,
                 rot=(0, -math.degrees(a), 0), bevel=0.0)


def datorhallen(part, x, z, size, mat, y=-0.0003, phone=True):
    """The shop's name centred on (x, z), with the rule and the phone number under it."""
    part.text("Datorhallen", size, (x, y, z), mat, bold=True)
    if phone:
        part.box((size * 5.5, 0.00005, size * 0.045), (x, y, z - size * 0.50), mat, bevel=0.0)
        part.text("Sandviken   " + SHOP_PHONE, size * 0.315, (x, y, z - size * 0.82), mat)


def barcode(part, x, z, height, mat, y=-0.0003, seed=3, bars=14, unit=0.0004):
    """A row of bars of three widths, starting at x and running right."""
    widths = (1, 2, 1, 3, 1, 1, 2, 3, 1, 2, 1, 1, 3, 2, 1, 2, 3, 1)
    at = x
    for i in range(bars):
        w = widths[(i * 5 + seed) % len(widths)] * unit
        part.box((w, 0.00005, height), (at + w / 2, y, z), mat, bevel=0.0)
        at += w + unit * (1 + (i + seed) % 2)
    return at


def bergfors(part, x, z, size, mat, y=-0.0003, model="", light=None):
    """The hill, then the name. (x, z) is the left edge at mid height; size is the letter height."""
    h = size * 1.25
    w = h * 1.45
    lo = z - h * 0.42
    # The hill in one steep slope, with the fall as three steps down the other side.
    part.poly([(x, y, lo), (x + w * 0.44, y, lo), (x + w * 0.44, y, lo + h * 0.92)], mat)
    for x0, top in ((0.50, 0.78), (0.64, 0.50), (0.78, 0.25)):
        part.box((w * 0.105, 0.00005, h * top), (x + w * (x0 + 0.05), y, lo + h * top / 2), light or mat, bevel=0.0)
    part.text("bergfors", size, (x + w * 1.18, y, z), mat, align="LEFT", bold=True)
    if model:
        part.text(model, size * 0.92, (x + w * 1.18 + size * 4.75, y, z), mat, align="LEFT")
