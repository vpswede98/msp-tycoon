"""What sits on the ends of the leads behind a computer, and what a cable goes through a wall in. Exports ten models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_lead_plugs.py

vga_plug.glb           The screen's lead: a blue band, a black hood and two thumbscrews. Wide along X.
ps2_plug_keyboard.glb  The round plug of a keyboard, purple as its socket is.
ps2_plug_mouse.glb     The same for a mouse, green.
printer_plug.glb       The wide plug with 25 pins of an old printer lead, beige. Wide along X.
        Each has its origin in the middle of the face that meets the socket and runs toward -Y, as rj45_plug.glb. Cable_Out is
        where the lead leaves it.
cable_grommet.glb      A rubber ring in a hole in thin sheet steel, seen from both sides. Origin: middle of the sheet.
cable_grommet_top.glb  The same through a 30 mm table top, and wider. Origin: middle of the top.
cable_gland.glb        A black gland screwed to a wall, for one cable. Origin: on the wall, middle.
cable_gland_two.glb    A plate on a wall with two of them, side by side along X.
cable_rosette.glb      The white one that is snapped round a cable where it goes through a wall indoors.
cable_floor_ring.glb   A ring in a floor. Origin: on the floor.
        Bore_RRR_DDD is the marker in the middle of a hole, with its +Z out of it: RRR is the radius that is free in it and DDD how
        far it goes to each side, both in tenths of a millimetre. A cable passes a wall at one of these, and nowhere else.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS["PrinterLeadBeige"] = ("#A59E8B", 0.0, 0.6, 0.0, 1.0)
OUT = kit.out_dir(sys.argv)
FACE = (90, 0, 0)      # a turned shape along -Y


def save(m, name):
    m.export(os.path.join(OUT, name + ".glb"))


def relief(b, y, radius, thin, length, mat):
    """The bendy piece where a lead leaves its plug: ribs that get thinner."""
    profile = [(0, 0)]
    ribs = 5
    for i in range(ribs):
        t = i / ribs
        r = radius + (thin - radius) * t
        z = length * t
        profile += [(r, z), (r, z + length / ribs * 0.62), (r * 0.80, z + length / ribs * 0.70), (r * 0.80, z + length / ribs * 0.96)]
    profile += [(thin, length), (0, length)]
    b.lathe(profile, mat, loc=(0, y, 0), rot=FACE, segs=12)


def d_plug(name, wide, high, shell, hood_mat, band_mat, thin):
    """A plug with screws, for a socket in the shape of a D."""
    m = kit.Model(name)
    b = m.root
    b.box((wide, 0.0022, high), (0, -0.0011, 0), "BareZinc", bevel=0.0005)
    b.box((shell, 0.0060, high * 0.62), (0, 0.0020, 0), "BareZinc", bevel=0.0010)
    if band_mat:
        b.box((wide * 0.96, 0.0045, high * 0.96), (0, -0.0044, 0), band_mat, bevel=0.0010)
    b.box((wide * 0.94, 0.0200, high), (0, -0.0155, 0), hood_mat, bevel=0.0022, segs=2)
    # The hood narrows toward the lead, in two steps as they are moulded.
    b.box((wide * 0.62, 0.0070, high * 0.92), (0, -0.0280, 0), hood_mat, bevel=0.0026, segs=2)
    for i in range(3):
        b.box((wide * 0.50, 0.0010, high + 0.0008), (0, -0.0110 - 0.0032 * i, 0), hood_mat, bevel=0.0003)
    for side in (-1, 1):
        x = side * (wide / 2 - 0.0036)
        b.cyl(0.0031, 0.0110, (x, -0.0245, 0), hood_mat, rot=FACE, segs=10, bevel=0.0006)
        b.box((0.0044, 0.0008, 0.0008), (x, -0.0357, 0), "PortCavity", bevel=0.0)
    relief(b, -0.0310, 0.0052, thin, 0.0170, hood_mat)
    m.marker("Cable_Out", (0, -0.0475, 0))
    return m


def ps2_plug(name, ring):
    m = kit.Model(name)
    b = m.root
    b.cyl(0.0046, 0.0050, (0, 0.0040, 0), "BareZinc", rot=FACE, segs=16)
    b.lathe([(0, 0), (0.0062, 0), (0.0064, 0.0010), (0.0064, 0.0140), (0.0056, 0.0170), (0, 0.0170)], ring, rot=FACE, segs=18)
    # Flat on top, with an arrow: it goes in one way only.
    b.box((0.0060, 0.0110, 0.0020), (0, -0.0080, 0.0058), ring, bevel=0.0005)
    b.poly([(-0.0014, -0.0070, 0.00685), (0.0014, -0.0070, 0.00685), (0.0, -0.0038, 0.00685)], "StickerWhite")
    relief(b, -0.0165, 0.0042, 0.0026, 0.0150, "PrinterLeadBeige")
    m.marker("Cable_Out", (0, -0.0310, 0))
    return m


def bore(m, radius, deep, loc=(0, 0, 0), rot=(0, 0, 0)):
    m.marker("Bore_%03d_%03d" % (round(radius * 10000), round(deep * 10000)), loc, rot=rot)


def grommet(name, radius, thick):
    """A ring with a lip on each side. Inside it is dark: what lies behind is not seen past the cable."""
    m = kit.Model(name)
    b = m.root
    half = thick / 2
    lip = radius + 0.0048
    for side in (-1, 1):
        y = side * half
        turn = FACE if side < 0 else (-90, 0, 0)
        b.lathe([(radius, 0.0002), (radius, 0.0022), (radius + 0.0012, 0.0032), (lip - 0.0010, 0.0026), (lip, 0.0010), (lip, 0.0)], "RubberBlack", loc=(0, y, 0), rot=turn, segs=24)
        b.lathe([(0, 0.0004), (radius + 0.0002, 0.0004)], "PortCavity", loc=(0, y, 0), rot=turn, segs=20, side="up")
    bore(m, radius, half + 0.012)
    return m


def gland(name, at):
    m = kit.Model(name)
    b = m.root
    if len(at) > 1:
        wide = 0.050 + 0.034 * (len(at) - 1)
        b.box((wide, 0.0040, 0.046), (0, -0.0020, 0), "BlackPlastic", bevel=0.0014, segs=2)
        for side in (-1, 1):
            b.cyl(0.0030, 0.0016, (side * (wide / 2 - 0.0055), -0.0036, 0.0165 * side), "ScrewZinc", rot=FACE, segs=8)
    for x in at:
        y = -0.0040 if len(at) > 1 else 0.0
        # A nut with six sides, and a cap that is screwed down on the rubber round the cable.
        b.lathe([(0, 0), (0.0138, 0), (0.0142, 0.0008), (0.0142, 0.0052), (0.0134, 0.0062), (0, 0.0062)], "BlackPlastic", loc=(x, y, 0), rot=FACE, segs=6)
        b.lathe([(0.0062, 0.0062), (0.0116, 0.0062), (0.0116, 0.0130), (0.0098, 0.0160), (0.0070, 0.0172), (0.0062, 0.0164)], "BlackPlastic", loc=(x, y, 0), rot=FACE, segs=20)
        b.lathe([(0, 0.0156), (0.0064, 0.0156)], "PortCavity", loc=(x, y, 0), rot=FACE, segs=16, side="up")
        for k in range(10):
            a = math.tau * k / 10
            b.box((0.0016, 0.0052, 0.0010), (x + 0.0116 * math.cos(a), y - 0.0100, 0.0116 * math.sin(a)), "BlackPlastic", rot=(0, -math.degrees(a) + 90, 0), bevel=0.0)
        bore(m, 0.0062, 0.030, (x, y - 0.0100, 0))
    return m


def rosette():
    m = kit.Model("CableRosette")
    b = m.root
    b.lathe([(0.0045, 0.0062), (0.0075, 0.0064), (0.0160, 0.0036), (0.0190, 0.0012), (0.0190, 0.0)], "StripWhite", rot=FACE, segs=28)
    b.lathe([(0, 0.0056), (0.0048, 0.0056)], "PortCavity", rot=FACE, segs=16, side="up")
    # It is in two halves.
    b.box((0.0380, 0.0002, 0.0004), (0, -0.0012, 0), "PortCavity", bevel=0.0)
    bore(m, 0.0045, 0.030, (0, -0.0030, 0))
    return m


def floor_ring():
    m = kit.Model("CableFloorRing")
    b = m.root
    b.lathe([(0.0090, 0.0002), (0.0090, 0.0030), (0.0105, 0.0042), (0.0190, 0.0030), (0.0205, 0.0)], "SawIron" if "SawIron" in kit.MATERIALS else "BareZinc", segs=24)
    b.lathe([(0, 0.0006), (0.0092, 0.0006)], "PortCavity", segs=18, side="up")
    bore(m, 0.0090, 0.030, (0, 0, 0), rot=(-90, 0, 0))
    return m


save(d_plug("VgaPlug", 0.0310, 0.0150, 0.0170, "BlackPlastic", "ConnBlue", 0.0038), "vga_plug")
save(d_plug("PrinterPlug", 0.0530, 0.0165, 0.0385, "PrinterLeadBeige", None, 0.0047), "printer_plug")
save(ps2_plug("Ps2PlugKeyboard", "ConnPurple"), "ps2_plug_keyboard")
save(ps2_plug("Ps2PlugMouse", "ConnGreen"), "ps2_plug_mouse")
save(grommet("CableGrommet", 0.0085, 0.0040), "cable_grommet")
save(grommet("CableGrommetTop", 0.0150, 0.0300), "cable_grommet_top")
save(gland("CableGland", [0.0]), "cable_gland")
save(gland("CableGlandTwo", [-0.017, 0.017]), "cable_gland_two")
save(rosette(), "cable_rosette")
save(floor_ring(), "cable_floor_ring")
print("LEAD_PLUGS_OK")
