"""What the player has along to the home: a tape measure and a pad.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_measuring.py

measure_case.glb   An open reel with twenty metres of cloth-white tape, as those have who measure houses: a frame of bent steel in chipped orange, a wooden handle, a
                   crank that folds, and a mouth where the tape comes out. Origin: the middle of the handle, which stands upright. The tape leaves towards -Y
                   (forward in the game) at the marker Mouth, with its figures up. The reel is a node of its own, Reel, and turns round X.
measure_ring.glb   The end of the tape: a folded steel ring with a hook. Origin where the tape begins, and the tape goes away from it along +Y.
reporter_pad.glb   A pad of squared paper with a wire along its upper edge and a cover of grey card turned over behind it. Origin: the middle of the page, which
                   looks along -Y, with its top along +Z. The page itself is the material PadPage, so that the game can write on it.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, OUT, PLAIN, WOOL, loft, prism  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "TapeFrame": ("#B4562A", 0.48, PLAIN), "TapeFrameWorn": ("#8C8A84", 0.42, {"dust": 0.0, "metallic": 0.8}), "TapeWood": ("#A8814F", 0.58, PLAIN), "TapeWoodDark": ("#7D5B34", 0.62, PLAIN),
    "TapeBand": ("#E6DFC8", 0.72, PLAIN), "TapeBandEdge": ("#CFC5A6", 0.8, PLAIN), "TapeHub": ("#6D7072", 0.45, {"dust": 0.0, "metallic": 0.7}),
    "PadPage": ("#E9E6D9", 0.92, PLAIN), "PadEdge": ("#DAD5C4", 0.92, PLAIN), "PadCard": ("#8E877A", 0.9, PLAIN), "PadWire": ("#A9ABA8", 0.32, {"dust": 0.0, "metallic": 0.9}),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def save(m, name):
    print("THING", name, sum(len(f.verts) - 2 for p in m.parts for f in p.bm.faces))
    m.export(os.path.join(OUT, name + ".glb"))


def thread(part, points, radius, mat, n=6):
    for a, b in zip(points[:-1], points[1:]):
        prism(part, a, b, (radius, radius), (radius, radius), mat, n=n, extend=(radius * 0.45, radius * 0.45), caps=(mat, mat))


# ---------------------------------------------------------------------------
# The reel. The handle is at the origin, and the drum in front of it (towards -Y).

DRUM = Vector((0.0, -0.092, 0.006))
WOUND = 0.047
WIDE = 0.0085          # half of the tape between its plates


def measure_case():
    m = kit.Model("MeasureCase")
    b = m.root
    # the handle: turned wood on the bar of the frame, darkest where the hand is
    rows = [(-0.054, 0.0098), (-0.047, 0.0122), (-0.030, 0.0132), (-0.010, 0.0122), (0.012, 0.0126), (0.032, 0.0133), (0.048, 0.0120), (0.054, 0.0095)]
    loft(b, [[Vector((r * math.cos(a), r * math.sin(a), z)) for a in [math.tau * k / 10 for k in range(10)]] for z, r in rows],
         lambda band, side: "TapeWoodDark" if band in (2, 3, 4) else "TapeWood", ("TapeWood", "TapeWood"))
    # the frame: a flat bar bent round, up and down from the handle and forward to the axle on both sides of the reel
    for side in (-1.0, 1.0):
        x = side * 0.0128
        path = [Vector((side * 0.004, 0.0, 0.066)), Vector((x, -0.030, 0.067)), Vector((x, -0.070, 0.050)), Vector((x, DRUM.y, DRUM.z)), Vector((x, -0.070, -0.040)),
                Vector((x, -0.030, -0.062)), Vector((side * 0.004, 0.0, -0.062))]
        for i, (p, q) in enumerate(zip(path[:-1], path[1:])):
            prism(b, p, q, (0.0018, 0.0062), (0.0018, 0.0062), "TapeFrameWorn" if i in (2, 3) and side > 0 else "TapeFrame", n=4, phase=math.pi / 4,
                  extend=(0.002, 0.002), caps=("TapeFrame", "TapeFrame"))
        # forward to the mouth
        prism(b, (x, DRUM.y, DRUM.z), (x, -0.150, -0.030), (0.0016, 0.0056), (0.0016, 0.0046), "TapeFrame", n=4, phase=math.pi / 4, extend=(0.0, 0.003), caps=("TapeFrame", "TapeFrame"))
    for z in (0.066, -0.062):
        prism(b, (0, 0, z - 0.004 * (1 if z > 0 else -1)), (0, 0, z + 0.004 * (1 if z > 0 else -1)), (0.0088, 0.0088), (0.0075, 0.0075), "TapeFrameWorn", n=8, caps=("TapeFrameWorn", "TapeFrameWorn"))
    # the mouth: two pins that the tape runs between
    for z in (-0.0262, -0.0338):
        prism(b, (-0.0140, -0.150, z), (0.0140, -0.150, z), (0.0021, 0.0021), (0.0021, 0.0021), "TapeFrameWorn", n=6, caps=("TapeFrameWorn", "TapeFrameWorn"))
    m.marker("Mouth", (0.0, -0.150, -0.030))
    m.marker("Drum", tuple(DRUM))

    r = m.part("Reel")
    turn = lambda x, a, rad: Vector((x, DRUM.y + rad * math.cos(a), DRUM.z + rad * math.sin(a)))  # noqa: E731
    angles = [math.tau * k / 24 for k in range(24)]
    # what is wound on it, a little uneven
    rows = [(-WIDE, 0.012), (-WIDE, WOUND - 0.0015), (-WIDE * 0.55, WOUND), (WIDE * 0.55, WOUND + 0.0004), (WIDE, WOUND - 0.0012), (WIDE, 0.012)]
    loft(r, [[turn(x, a, rad) for a in angles] for x, rad in rows], lambda band, side: "TapeBand" if band == 2 else "TapeBandEdge")
    # three arms on each side hold it
    for side in (-1.0, 1.0):
        for k in range(3):
            a = math.tau * k / 3 + 0.4
            prism(r, turn(side * 0.0098, a, 0.006), turn(side * 0.0098, a, 0.053), (0.0009, 0.0052), (0.0009, 0.0038), "TapeHub", n=4, phase=math.pi / 4, caps=("TapeHub", "TapeHub"))
    prism(r, turn(-0.0185, 0, 0), turn(0.0195, 0, 0), (0.0062, 0.0062), (0.0062, 0.0062), "TapeHub", n=8, caps=("TapeHub", "TapeHub"))
    # the crank, on the side away from the hand, and its knob
    prism(r, turn(-0.0180, 0.4, -0.006), turn(-0.0180, 0.4, 0.040), (0.0012, 0.0050), (0.0012, 0.0042), "TapeFrameWorn", n=4, phase=math.pi / 4, caps=("TapeFrameWorn", "TapeFrameWorn"))
    prism(r, turn(-0.0190, 0.4, 0.036), turn(-0.0420, 0.4, 0.036), (0.0060, 0.0060), (0.0074, 0.0074), "TapeWood", n=8, caps=("TapeWood", "TapeWood"))
    save(m, "measure_case")


def measure_ring():
    m = kit.Model("MeasureRing")
    b = m.root
    # a clamp on the end of the tape, a ring, and the claw that folds out of it
    loft(b, [[Vector((x * 0.0072, y, z)) for x, z in ((-1, -0.0011), (1, -0.0011), (1, 0.0011), (-1, 0.0011))] for y in (0.004, -0.007)], "TapeFrameWorn", ("TapeFrameWorn", "TapeFrameWorn"))
    ring = [Vector((0.0165 * math.sin(a), -0.0215 + 0.0145 * math.cos(a), 0.0)) for a in [math.tau * k / 14 for k in range(15)]]
    thread(b, ring, 0.0014, "TapeFrameWorn", n=5)
    thread(b, [Vector((0.0, -0.008, 0.0)), Vector((0.0, -0.032, 0.0005)), Vector((0.0, -0.0345, 0.0060)), Vector((0.0, -0.0325, 0.0110))], 0.0013, "TapeFrameWorn", n=5)
    save(m, "measure_ring")


# ---------------------------------------------------------------------------
# The pad: 127 x 203, as reporters have them

PAGE = Vector((0.127, 0.203))


def reporter_pad():
    m = kit.Model("ReporterPad")
    b = m.root
    w, h = PAGE / 2

    def plate(half_w, low, high, front, back, mat, face=None, x=0.0):
        a = [(-half_w, low), (half_w, low), (half_w, high), (-half_w, high)]
        loft(b, [[Vector((px + x, back, pz)) for px, pz in a], [Vector((px + x, front, pz)) for px, pz in a]], mat, (mat, face or mat))

    plate(w + 0.0015, -h - 0.0015, h - 0.002, 0.0098, 0.0112, "PadCard")
    # the cover has been turned over the wire and lies behind, a little askew
    plate(w + 0.0012, -h + 0.004, h - 0.002, 0.0114, 0.0126, "PadCard", x=0.0025)
    plate(w - 0.0002, -h + 0.0003, h - 0.0045, 0.0004, 0.0096, "PadEdge")
    p = m.part("Page")
    corners = [(-w, -h), (w, -h), (w, h - 0.0045), (-w, h - 0.0045)]
    p.poly([(x, 0.0, z) for x, z in corners], "PadPage")
    # the wire: eighteen turns through the paper and round behind
    for k in range(18):
        x = -w + 0.0082 + k * (2 * w - 0.0164) / 17
        turns = [Vector((x + 0.0011 * math.sin(a / 2), 0.0056 + 0.0092 * math.cos(a), h - 0.0050 + 0.0092 * math.sin(a))) for a in [math.tau * j / 9 for j in range(10)]]
        thread(b, turns, 0.00075, "PadWire", n=4)
    save(m, "reporter_pad")


measure_case()
measure_ring()
reporter_pad()
