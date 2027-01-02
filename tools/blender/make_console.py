"""What the second-hand switch in our office needs round it.

blender -b --factory-startup --python tools/blender/make_console.py

till_socket.glb   One wall socket in the hairdresser's style, on its own, with a strip that says KASSA: the till had it. Origin on the wall, the
                  front faces -Y. Marker Socket: in the middle of its face.
flat_plug.glb     An RJ45 without a boot, on a cable that is flat. Origin as rj45_plug.glb: the middle of the front of it, and it runs toward -Y.
serial_plug.glb   The other end: nine holes and two thumbscrews, moulded in the colour of the cable. Wide along X.
                  Cable_Out is where the cable leaves each of them.
console_coil.glb  What is left of the cable while nobody uses it: five turns, held by the twist of wire it came with. It lies on Z = 0, and its last
                  turn ends in Cable_Out, on the side that faces -X.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "ConsoleBlue": ("#6FA3BF", 0.0, 0.50, 0.0, 1.0),       # as the cable: ConsolePlay.BLUE is the same colour
    "ConsoleBlueDark": ("#4F7F99", 0.0, 0.55, 0.0, 1.0),
    "WireBrown": ("#6E4A30", 0.0, 0.6, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)
FACE = (90, 0, 0)
WIDE, THICK = 0.0062, 0.0021                                 # the cable: FlatCable has the same


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def till_socket():
    m = kit.Model("TillSocket")
    b = m.root
    b.box((0.082, 0.010, 0.082), (0, -0.005, 0), "SocketIvory", bevel=0.002, segs=2)
    b.lathe([(0.0195, 0.0), (0.0222, 0.0), (0.0222, 0.0022), (0.0195, 0.0022), (0.0195, 0.0)], "SocketIvory", loc=(0, -0.0102, 0), rot=FACE, segs=24)
    b.cyl(0.0195, 0.0004, (0, -0.0102, 0), "SocketDark", rot=FACE, segs=24)
    for dx in (-0.0095, 0.0095):
        b.cyl(0.0027, 0.0003, (dx, -0.0106, 0), "PortCavity", rot=FACE, segs=10)
    for dz in (-0.0172, 0.0172):
        b.box((0.0045, 0.0012, 0.0032), (0, -0.0108, dz), "BareZinc", bevel=0.0)
    # Two screws, one of them from another box. The strip was put on by hand, and one end of it lets go.
    for dz, mat in ((-0.0310, "ScrewZinc"), (0.0312, "BrassPin")):
        b.cyl(0.0030, 0.0008, (0, -0.0098, dz), mat, rot=FACE, segs=12)
        b.box((0.0044, 0.0003, 0.0007), (0, -0.0107, dz), "PortCavity", rot=(0, 24 if dz > 0 else -61, 0), bevel=0.0)
    b.box((0.047, 0.0004, 0.0110), (0.002, -0.0004, 0.0500), "LabelTape", rot=(0, -1.6, 0), bevel=0.0)
    b.text("KASSA", 0.0082, (0.002, -0.0008, 0.0500), "StickerWhite", rot=(0, -1.6, 0), bold=True)
    m.marker("Socket", (0, -0.0102, 0))
    save(m, "till_socket")


def flat_plug():
    m = kit.Model("FlatPlug")
    b = m.root
    long, wide, high = 0.0215, 0.0116, 0.0080
    b.box((wide, long, high), (0, -long / 2, 0), "ClearPlastic", bevel=0.0006)
    for i in range(8):
        b.box((0.0006, 0.0060, 0.0008), (-0.00357 + i * 0.00102, -0.0034, -high / 2 + 0.0002), "Gold", bevel=0.0)
    b.box((0.0060, 0.0030, 0.0012), (0, -0.0020, high / 2 + 0.0004), "ClearPlastic", bevel=0.0002)
    b.box((0.0042, 0.0165, 0.0008), (0, -0.0112, high / 2 + 0.0020), "ClearPlastic", rot=(10, 0, 0), bevel=0.0002)
    # The cable goes in as it is, and is pinched where the plastic is thicker. Eight colours in a row seen through it.
    b.box((WIDE, 0.0160, THICK), (0, -0.0170, 0), "ConsoleBlue", bevel=0.0005)
    b.box((WIDE + 0.0016, 0.0030, 0.0014), (0, -0.0165, 0.0018), "ClearPlastic", bevel=0.0003)
    for i, mat in enumerate(("StickerWhite", "PortCavity", "PrintRed", "ConnGreen", "KeyBack", "ConnBlue", "WireBrown", "ScuffGrey")):
        b.box((0.0007, 0.0070, 0.0009), (-0.00357 + i * 0.00102, -0.0072, -0.0004), mat, bevel=0.0)
    m.marker("Cable_Out", (0, -0.0248, 0))
    save(m, "flat_plug")


def serial_plug():
    m = kit.Model("SerialPlug")
    b = m.root
    wide, high = 0.0310, 0.0150
    b.box((wide, 0.0022, high - 0.0020), (0, -0.0011, 0), "BareZinc", bevel=0.0005)
    b.box((0.0170, 0.0060, 0.0084), (0, 0.0020, 0), "BareZinc", bevel=0.0016)
    b.box((0.0154, 0.0004, 0.0068), (0, 0.0051, 0), "PortCavity", bevel=0.0)
    for row, count, z in ((0, 5, 0.0014), (1, 4, -0.0014)):
        for i in range(count):
            b.cyl(0.0006, 0.0003, ((i - (count - 1) / 2) * 0.00277, 0.0055, z), "Gold", rot=FACE, segs=8)
    # Moulded in one piece: square at the socket, narrower where the cable goes in, and a flat field with a word on each side.
    b.box((wide - 0.0010, 0.0190, high), (0, -0.0116, 0), "ConsoleBlue", bevel=0.0020, segs=2)
    b.box((0.0200, 0.0110, high - 0.0022), (0, -0.0250, 0), "ConsoleBlue", bevel=0.0026, segs=2)
    b.box((WIDE + 0.0044, 0.0080, THICK + 0.0036), (0, -0.0330, 0), "ConsoleBlue", bevel=0.0010)
    b.box((0.0190, 0.0100, 0.0003), (0, -0.0116, high / 2), "ConsoleBlueDark", bevel=0.0)
    b.text("CONSOLE", 0.0032, (0, -0.0116, high / 2 + 0.0002), "StickerWhite", rot=(-90, 0, 0), bold=True)
    for side in (-1, 1):
        x = side * (wide / 2 - 0.0033)
        b.cyl(0.0014, 0.0060, (x, 0.0040, 0), "BareZinc", rot=FACE, segs=8)
        b.cyl(0.0034, 0.0120, (x, -0.0195, 0), "ConsoleBlueDark", rot=FACE, segs=12, bevel=0.0006)
        b.box((0.0050, 0.0008, 0.0009), (x, -0.0317, 0), "PortCavity", rot=(0, 35 * side + 20, 0), bevel=0.0)
    m.marker("Cable_Out", (0, -0.0368, 0))
    save(m, "serial_plug")


def flat_run(b, path, mat):
    """The cable along a path that lies: a flat band with four sides, its wide side up."""
    rings = []
    for i, (x, y, z) in enumerate(path):
        ax, ay, _ = path[max(i - 1, 0)]
        bx, by, _ = path[min(i + 1, len(path) - 1)]
        long = math.hypot(bx - ax, by - ay) or 1.0
        nx, ny = -(by - ay) / long * WIDE / 2, (bx - ax) / long * WIDE / 2
        rings.append([(x + nx, y + ny, z), (x + nx, y + ny, z + THICK), (x - nx, y - ny, z + THICK), (x - nx, y - ny, z)])
    for a, c in zip(rings[:-1], rings[1:]):
        for k in range(4):
            j = (k + 1) % 4
            b.poly([a[k], c[k], c[j], a[j]], mat)
    b.poly(rings[0], mat)
    b.poly(rings[-1][::-1], mat)


def console_coil():
    """Wound round a hand and pressed flat, so no turn is where the one under it is."""
    m = kit.Model("ConsoleCoil")
    b = m.root
    turns = ((0.058, 0.044, 0.000, 0.000), (0.061, 0.045, 0.003, -0.002), (0.056, 0.047, -0.003, 0.002), (0.060, 0.042, 0.002, 0.003), (0.057, 0.046, -0.002, -0.001))
    steps = 44
    path = []
    for t, (rx, ry, ox, oy) in enumerate(turns):
        nx, ny, px, py = turns[min(t + 1, len(turns) - 1)]
        for k in range(steps):
            share = k / steps
            a = math.pi + math.tau * share
            mix = lambda p, q: p + (q - p) * share  # noqa: E731
            path.append((mix(ox, px) + mix(rx, nx) * math.cos(a), mix(oy, py) + mix(ry, ny) * math.sin(a), 0.0004 + (t + share) * (THICK + 0.0002)))
    flat_run(b, path, "ConsoleBlue")
    # The twist of black wire round all five.
    top = 0.0004 + 5 * (THICK + 0.0002)
    b.tube([(0.0400, 0.004, 0.0010), (0.0480, 0.004, top + 0.0016), (0.0640, 0.004, top + 0.0012), (0.0710, 0.004, 0.0020), (0.0640, 0.004, 0.0006), (0.0460, 0.004, 0.0006), (0.0400, 0.004, 0.0010)],
           0.0011, "RubberBlack", segs=6)
    b.tube([(0.0480, 0.004, top + 0.0016), (0.0440, 0.012, top + 0.0060), (0.0380, 0.016, top + 0.0040)], 0.0009, "RubberBlack", segs=6)
    b.tube([(0.0490, 0.004, top + 0.0016), (0.0500, -0.006, top + 0.0066), (0.0470, -0.013, top + 0.0070)], 0.0009, "RubberBlack", segs=6)
    m.marker("Cable_Out", (path[-1][0], path[-1][1], path[-1][2]))
    save(m, "console_coil")


till_socket()
flat_plug()
serial_plug()
console_coil()
print("CONSOLE_OK")
