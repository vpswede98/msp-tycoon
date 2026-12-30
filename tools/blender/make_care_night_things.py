"""The two things the night at the clinic turns on, beside Marja-Leena's own. Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_care_night_things.py      (ONLY=grave_candle: only that one)

grave_candle.glb   A grave light, 58 mm across and 130 high. Frosted plastic as thin as a yoghurt pot, stearin in it,
                   a brass-coloured tin lid with holes. Parts Body, Lid, Wax and Flame: the flame is shown only when it burns.
                   Marker FlameAt. Origin under its middle. The same one stands sixty times in the churchyard.
keyboard_note.glb  A sheet of a small squared pad, A6, folded once and opened again, one corner curled. It lies face up on the
                   keys, its top edge toward +Y. Marker Text_Top at the first line. The words are written by the game.
"""
import math
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
IN_REPO = os.path.exists(os.path.join(HERE, "kit.py"))
sys.path.insert(0, HERE if IN_REPO else os.environ["MSP_KIT_DIR"])

import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402

import kit  # noqa: E402

OUT = os.environ.get("MSP_OUT_DIR") or (kit.out_dir(sys.argv) if IN_REPO else os.path.join(HERE, "..", "models"))
for _name, _value in {"CandleLid": ("#A88F55", 0.8, 0.4, 0.0, 1.0), "CandleShell": ("#E4DFD2", 0.0, 0.3, 0.0, 0.62), "CandleFlame": ("#FFB45E", 0.0, 0.5, 5.0, 1.0),
                      "NoteSquares": ("#B7BFC0", 0.0, 0.85, 0.0, 1.0)}.items():
    kit.MATERIALS.setdefault(_name, _value)


def grave_candle():
    m = kit.Model("GraveCandle")
    body = m.part("Body")
    # A pressed pot: a foot, five shallow ribs, a waist where the lid grips. One side is a little dented from the bag.
    profile = [(0.0, 0.0030), (0.0200, 0.0030), (0.0225, 0.0), (0.0262, 0.0), (0.0275, 0.0025), (0.0270, 0.0120)]
    for k in range(4):
        z = 0.016 + k * 0.0165
        profile += [(0.0270, z), (0.0284, z + 0.0050), (0.0284, z + 0.0085), (0.0270, z + 0.0135)]
    # up to the stearin it is as good as white; above it the flame is seen through the plastic
    body.lathe(profile, "CandleWhite", segs=24)
    body.lathe([(0.0270, 0.0790), (0.0282, 0.0840), (0.0282, 0.0930), (0.0268, 0.1000), (0.0252, 0.1040), (0.0252, 0.1120)], "CandleShell", segs=24)
    for v in body.bm.verts:
        a = math.atan2(v.co.y, v.co.x) - 2.3
        push = max(0.0, math.cos(a)) ** 6 * math.exp(-((v.co.z - 0.066) / 0.022) ** 2) * 0.0016
        v.co.x -= math.cos(a + 2.3) * push
        v.co.y -= math.sin(a + 2.3) * push
    # a label without a word on it: a pale band, put on crooked, with the shop's price on top
    body.paper(0.050, 0.026, (0.004, -0.0287, 0.058), "StickerWhite", rot=(0, 2.0, 7), bend=0.0287)
    body.paper(0.030, 0.0028, (0.0065, -0.02895, 0.0640), "FormGreen", rot=(0, 2.0, 12), bend=0.0290)
    body.paper(0.036, 0.0016, (0.0040, -0.02895, 0.0565), "PrintDark", rot=(0, 2.0, 7), bend=0.0290)
    body.paper(0.028, 0.0016, (0.0030, -0.02895, 0.0525), "PrintDark", rot=(0, 2.0, 5), bend=0.0290)
    body.paper(0.017, 0.0105, (-0.0170, -0.0235, 0.0840), "KopparboOrange", rot=(0, -9.0, -36), bend=0.0290)

    # the wax: burnt down a finger's width, higher along the edge, the wick bent over
    wax = m.part("Wax")
    wax.lathe([(0.0262, 0.0785), (0.0262, 0.0875), (0.0246, 0.0890), (0.0205, 0.0835), (0.0110, 0.0815), (0.0, 0.0812)], "CandleWhite", segs=20, side="up")
    wax.tube([(0.0, 0.0, 0.0805), (0.0004, 0.0, 0.0860), (0.0016, 0.0006, 0.0905)], 0.0009, "PrintDark", segs=5, step=0.004)

    # The lid: pressed tin with a rolled edge, a step, and holes for the smoke. Soot round two of them.
    lid = m.part("Lid")
    lid.xform = kit._matrix((0.0003, 0, 0.1070), (0.8, -1.2, 14))
    lid.lathe([(0.0258, 0.0035), (0.0276, 0.0), (0.0290, 0.0010), (0.0290, 0.0030), (0.0276, 0.0045), (0.0274, 0.0110), (0.0264, 0.0125), (0.0215, 0.0135), (0.0204, 0.0190),
               (0.0188, 0.0206), (0.0120, 0.0218), (0.0060, 0.0222), (0.0, 0.0223)], "CandleLid", segs=24)
    lid.lathe([(0.0268, 0.0040), (0.0256, 0.0115), (0.0206, 0.0125), (0.0194, 0.0185), (0.0, 0.0212)], "CandleLid", segs=16, side="in")
    for k in range(8):       # in the step, looking out: the light comes through these
        a = math.radians(45 * k + 8)
        lid.cyl(0.0021, 0.0004, (0.0207 * math.cos(a), 0.0207 * math.sin(a), 0.0163), "PortCavity", rot=(0, 79, math.degrees(a)), segs=6)
    for k in range(5):
        a = math.radians(72 * k + 20)
        lid.cyl(0.0019, 0.0003, (0.0095 * math.cos(a), 0.0095 * math.sin(a), 0.02195), "PortCavity", rot=(0, 4.5, math.degrees(a)), segs=6)
    # an ear to lift it by when it is hot, bent up by somebody with gloves on
    lid.box((0.0090, 0.0050, 0.0005), (0.0322, 0.0, 0.0026), "CandleLid", rot=(0, -24, 0), bevel=0.0001)

    flame = m.part("Flame")
    flame.lathe([(0.0, 0.0), (0.0021, 0.0022), (0.0030, 0.0056), (0.0025, 0.0095), (0.0012, 0.0135), (0.0, 0.0172)], "CandleFlame", loc=(0.0012, 0.0004, 0.0862), rot=(0, 3, 0), segs=8)
    m.marker("FlameAt", (0.0012, 0.0004, 0.0930))
    m.export(os.path.join(OUT, "grave_candle.glb"))


def keyboard_note():
    m = kit.Model("KeyboardNote")
    w, h, nx, ny = 0.148, 0.105, 24, 18

    def height(u, v):
        """How it lies: a fold straight across, never quite flat again, and the lower right corner curled up."""
        x, y = (u - 0.5) * w, (v - 0.5) * h
        fold = 0.0100 * math.exp(-abs(x) / 0.034) * (1.0 + 0.25 * y / h)
        belly = 0.0010 * math.sin(3.1 * u + 0.6) * math.sin(2.6 * v + 0.3)
        d = max(0.0, (x + -y * 1.15) - 0.094) / 0.045
        return 0.0006 + fold + max(0.0, belly) + 0.018 * d ** 1.7

    def sheet(part, lift, mat, up):
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        rows = [[tmp.verts.new(((i / nx - 0.5) * w, (j / ny - 0.5) * h, height(i / nx, j / ny) + lift)) for i in range(nx + 1)] for j in range(ny + 1)]
        for j in range(ny):
            for i in range(nx):
                at = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if not up:
                    at.reverse()
                face = tmp.faces.new([rows[b][a] for a, b in at])
                for loop, (a, b) in zip(face.loops, at):
                    loop[uv].uv = (a / nx, b / ny)
        part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))
    sheet(m.root, 0.0002, "Paper", True)
    sheet(m.root, 0.0, "Paper", False)
    # five millimetre squares, printed so faintly that one sees them only up close
    squares = m.part("Squares", weighted=False)

    def line(points, along_x):
        half = 0.00011
        for (u0, v0), (u1, v1) in zip(points[:-1], points[1:]):
            du, dv = (0.0, half / h) if along_x else (half / w, 0.0)
            quad = [(u0 - du, v0 - dv), (u1 - du, v1 - dv), (u1 + du, v1 + dv), (u0 + du, v0 + dv)] if along_x else [(u0 - du, v0), (u0 + du, v0), (u1 + du, v1), (u1 - du, v1)]
            squares.poly([Vector(((u - 0.5) * w, (v - 0.5) * h, facet(u, v) + 0.00032)) for u, v in quad], "NoteSquares")

    def facet(u, v):
        """Height on the sheet as it is built, so that a line never goes under it."""
        i, j = min(nx - 1, max(0, int(u * nx))), min(ny - 1, max(0, int(v * ny)))
        s, t = u * nx - i, v * ny - j
        return (height(i / nx, j / ny) * (1 - s) + height((i + 1) / nx, j / ny) * s) * (1 - t) + (height(i / nx, (j + 1) / ny) * (1 - s) + height((i + 1) / nx, (j + 1) / ny) * s) * t
    for k in range(1, 21):
        v = (k * 0.005 + 0.0012) / h
        if v < 0.985:
            line([(i / nx, v) for i in range(nx + 1)], True)
    for k in range(1, 30):
        u = (k * 0.005 - 0.0016) / w
        if u < 0.99:
            line([(u, j / ny) for j in range(ny + 1)], False)
    # the top was torn off a block: a strip of the glue is left
    m.root.box((0.060, 0.0012, 0.0008), (-0.036, h / 2 - 0.0002, height(0.25, 1.0) + 0.0002), "PencilRed", rot=(0, -2, 0), bevel=0.0)
    m.marker("Text_Top", (-0.062, 0.036, height(0.08, 0.84) + 0.0006))
    m.export(os.path.join(OUT, "keyboard_note.glb"))


only = os.environ.get("ONLY", "").split(",")
for name, make in (("grave_candle", grave_candle), ("keyboard_note", keyboard_note)):
    if only == [""] or name in only:
        make()
print("CARE_NIGHT_THINGS_OK")
