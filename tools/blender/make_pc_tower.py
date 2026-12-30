"""Datorhallen white-box mid-towers from a local shop. Exports pc_tower.glb (DH-07B, beige,
DVD and floppy) and pc_tower_b.glb (DH-05A, older and greyer, one CD drive, two blank bays).
Both have the same size, rear, object names and marker names.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_pc_tower.py

Front faces -Y, the rear with the connectors faces +Y. Origin at the bottom centre,
under the feet. The network port is on the motherboard, so it lies on its side as on
a real tower.
Objects: PcTower, Led_Power, Led_Hdd (front), Led_01 and Act_01 (network port).
Markers: Port_01, Cable_Power, Cable_Vga, Cable_Kbd, Cable_Mouse (all at the rear). The older one also has a card
with a socket for a printer: Cable_Printer.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from mathutils import Matrix  # noqa: E402

W, D, H = 0.185, 0.440, 0.420
FOOT = 0.008
BEZEL = 0.022
REAR = 0.0175  # depth of the rear plate zone, so sockets can be set into it
FY = -D / 2
TOP = FOOT + H

kit.MATERIALS["CaseGreyBeige"] = ("#8F8A7C", 0.0, 0.62, 0.0, 1.0)


def build(variant, filename):
    """variant "a" is the DH-07B, "b" the older DH-05A. Only the front differs."""
    m = kit.Model("PcTower")
    body = m.root
    front_mat = "CasePlastic" if variant == "a" else "CaseGreyBeige"

    # Steel shell, plastic front bezel, feet.
    body.box((W, D - BEZEL - REAR + 0.002, H), (0, (BEZEL - REAR) / 2 + 0.001, FOOT + H / 2), "CaseBeigeSteel", bevel=0.001)
    body.box((W + 0.004, BEZEL, H + 0.002), (0, FY + BEZEL / 2, FOOT + H / 2), front_mat, bevel=0.004, segs=2)
    for x, y in ((-0.068, -0.175), (0.069, -0.176), (-0.068, 0.172), (0.068, 0.174)):
        body.cyl(0.014, FOOT + 0.001, (x, y, 0), "BlackPlastic", segs=14)
    # The side panel is a separate sheet: a seam near the front and two thumbscrews at the back.
    for side in (-1, 1):
        body.box((0.0006, 0.0015, H - 0.02), (side * (W / 2 + 0.0001), FY + BEZEL + 0.004, FOOT + H / 2), "PortCavity", bevel=0.0)

    # ---- Front ----
    def bay(z, width, height, face_mat):
        body.box((width + 0.004, 0.0006, height + 0.0035), (0, FY - 0.0002, z), "PortCavity", bevel=0.0)
        body.box((width, 0.003, height), (0, FY - 0.0014, z), face_mat, bevel=0.0006)

    if variant == "a":
        dvd_z = TOP - 0.035
        bay(dvd_z, 0.146, 0.0395, "DriveFace")
        body.box((0.140, 0.0004, 0.0007), (0, FY - 0.003, dvd_z + 0.0045), "CasePlasticDark", bevel=0.0)
        body.box((0.140, 0.0004, 0.0007), (0, FY - 0.003, dvd_z - 0.0075), "CasePlasticDark", bevel=0.0)
        body.box((0.013, 0.0012, 0.004), (0.054, FY - 0.0034, dvd_z - 0.0135), "CasePlasticDark", bevel=0.0004)
        body.box((0.004, 0.0006, 0.0018), (0.034, FY - 0.0031, dvd_z - 0.0135), "LedOff", bevel=0.0)
        body.cyl(0.0006, 0.0004, (0.044, FY - 0.0029, dvd_z - 0.0135), "PortCavity", rot=(90, 0, 0), segs=8)
        body.text("DVD\u00b1RW", 0.0032, (-0.052, FY - 0.0031, dvd_z - 0.0135), "PrintDark")

        bay(dvd_z - 0.0445, 0.146, 0.0395, "CasePlastic")

        floppy_z = dvd_z - 0.0445 - 0.040
        bay(floppy_z, 0.1015, 0.0254, "DriveFace")
        body.box((0.092, 0.0004, 0.0042), (0, FY - 0.003, floppy_z + 0.0045), "PortCavity", bevel=0.0)
        body.box((0.011, 0.0018, 0.0062), (0.036, FY - 0.0034, floppy_z - 0.0068), "CasePlasticDark", bevel=0.0005)
        body.box((0.004, 0.0006, 0.002), (-0.040, FY - 0.0031, floppy_z - 0.0085), "LedOff", bevel=0.0)

        # Buttons, lights and the shop's badge. Not on one line: the badge went on by hand.
        btn_z = FOOT + 0.238
        body.cyl(0.0105, 0.0008, (0.046, FY - 0.0001, btn_z), "CasePlasticDark", rot=(90, 0, 0), segs=20)
        body.cyl(0.009, 0.003, (0.046, FY, btn_z), "SilverPlastic", rot=(90, 0, 0), segs=20, bevel=0.0008)
        body.cyl(0.0035, 0.0018, (0.046, FY, btn_z - 0.022), "CasePlasticDark", rot=(90, 0, 0), segs=12)
        for name, z in (("Led_Power", btn_z + 0.004), ("Led_Hdd", btn_z - 0.006)):
            led = m.part(name, weighted=False)
            led.box((0.0055, 0.002, 0.0025), (0.021, FY - 0.0006, z), "LedOff", bevel=0.0)
        body.box((0.036, 0.0004, 0.0145), (-0.047, FY - 0.0002, btn_z - 0.002), "StickerWhite", rot=(0, 1.8, 0), bevel=0.0)
        body.text("Datorhallen", 0.0046, (-0.047, FY - 0.0006, btn_z + 0.0008), "PrintDark", rot=(0, 1.8, 0), bold=True)
        body.text("070-174 06 43", 0.0025, (-0.047, FY - 0.0006, btn_z - 0.0052), "PrintDark", rot=(0, 1.8, 0))
        body.text("DH-07B", 0.0048, (0.058, FY - 0.0004, FOOT + 0.150), "PrintDark")

        # Intake slots at the bottom.
        for i in range(9):
            body.box((0.112, 0.0005, 0.0032), (0, FY - 0.0001, FOOT + 0.040 + i * 0.0082), "PortCavity", bevel=0.0)
    else:
        dvd_z = TOP - 0.035
        bay(dvd_z, 0.146, 0.0395, "CasePlasticDark")
        body.box((0.132, 0.0004, 0.0125), (0, FY - 0.003, dvd_z + 0.0060), "CasePlastic", bevel=0.0)
        body.box((0.016, 0.0012, 0.0045), (0.050, FY - 0.0034, dvd_z - 0.0125), "CasePlastic", bevel=0.0004)
        body.box((0.004, 0.0006, 0.0018), (-0.056, FY - 0.0031, dvd_z - 0.0125), "LedOff", bevel=0.0)
        body.cyl(0.0019, 0.0006, (-0.040, FY - 0.0029, dvd_z - 0.0125), "PortCavity", rot=(90, 0, 0), segs=8)
        body.cyl(0.0040, 0.0020, (0.022, FY - 0.0030, dvd_z - 0.0125), "CasePlastic", rot=(90, 0, 0), segs=12)
        body.text("CD-ROM 52x", 0.0030, (-0.010, FY - 0.0031, dvd_z - 0.0125), "PrintLight")
        # Two blank bays. The lower cover never sat straight.
        bay(dvd_z - 0.0445, 0.146, 0.0395, "CaseGreyBeige")
        bay(dvd_z - 0.0890, 0.146, 0.0395, "CaseGreyBeige")
        body.box((0.146, 0.003, 0.0395), (0.0006, FY - 0.0019, dvd_z - 0.0890), "CaseGreyBeige", rot=(0, 0.5, 0), bevel=0.0006)

        # A rectangular power button in the middle, reset beside it, lights in a row above.
        btn_z = FOOT + 0.205
        body.box((0.034, 0.0008, 0.020), (0, FY - 0.0001, btn_z), "CasePlasticDark", bevel=0.0)
        body.box((0.030, 0.003, 0.016), (0, FY - 0.0015, btn_z), "SilverPlastic", bevel=0.0012)
        body.cyl(0.0030, 0.0016, (-0.032, FY, btn_z - 0.004), "CasePlasticDark", rot=(90, 0, 0), segs=12)
        for name, x in (("Led_Power", -0.008), ("Led_Hdd", 0.008)):
            led = m.part(name, weighted=False)
            led.box((0.0060, 0.002, 0.0024), (x, FY - 0.0006, btn_z + 0.020), "LedOff", bevel=0.0)
        # The shop's older badge, silver, and a service sticker from the one time it went back.
        body.box((0.030, 0.0005, 0.030), (0.058, FY - 0.0002, FOOT + 0.268), "SilverPlastic", rot=(0, -2.5, 0), bevel=0.0)
        body.text("Dator", 0.0052, (0.058, FY - 0.0007, FOOT + 0.2725), "PrintDark", rot=(0, -2.5, 0), bold=True)
        body.text("hallen", 0.0052, (0.058, FY - 0.0007, FOOT + 0.2655), "PrintDark", rot=(0, -2.5, 0), bold=True)
        body.text("Sandviken", 0.0026, (0.058, FY - 0.0007, FOOT + 0.2585), "PrintDark", rot=(0, -2.5, 0))
        body.box((0.044, 0.0004, 0.016), (-0.050, FY - 0.0002, FOOT + 0.150), "StickerWhite", rot=(0, 4.0, 0), bevel=0.0)
        body.text("SERVICE 2006-03", 0.0030, (-0.050, FY - 0.0006, FOOT + 0.1525), "PrintDark", rot=(0, 4.0, 0))
        body.text("070-174 06 43", 0.0026, (-0.050, FY - 0.0006, FOOT + 0.1470), "PrintDark", rot=(0, 4.0, 0))
        body.text("DH-05A", 0.0048, (-0.058, FY - 0.0004, FOOT + 0.238), "PrintDark")

        # Intake: two columns of short upright slots.
        for col in (-0.030, 0.030):
            for i in range(7):
                body.box((0.0032, 0.0005, 0.070), (col - 0.021 + i * 0.007, FY - 0.0001, FOOT + 0.070), "PortCavity", bevel=0.0)

    # ---- Rear ----
    # Everything below is written as if we look at the rear and it faced -Y, then turned around.
    R180 = Matrix.Rotation(math.pi, 4, "Z")
    body.xform = R180
    RY = FY - 0.0015  # outer surface of the rear plate
    PX = W / 2 - 0.002
    PZ0, PZ1 = FOOT + 0.002, TOP - 0.002


    def plate(x0, x1, z0, z1, mat="BareZinc"):
        body.box((x1 - x0, REAR, z1 - z0), ((x0 + x1) / 2, RY + REAR / 2, (z0 + z1) / 2), mat, bevel=0.0)


    def jack(x, z, radius, mat, name=None):
        body.cyl(radius, 0.002, (x, RY, z), mat, rot=(90, 0, 0), segs=14)
        body.cyl(radius * 0.68, 0.0004, (x, RY - 0.002, z), "PortCavity", rot=(90, 0, 0), segs=12)
        if name:
            m.marker(name, (x, RY - 0.002, z), xform=R180)


    # Steel rim of the shell around the rear plate.
    body.box((W, REAR, 0.002), (0, FY + REAR / 2, TOP - 0.001), "CaseBeigeSteel", bevel=0.0)
    body.box((W, REAR, 0.002), (0, FY + REAR / 2, FOOT + 0.001), "CaseBeigeSteel", bevel=0.0)
    for side in (-1, 1):
        body.box((0.002, REAR, H), (side * (W / 2 - 0.001), FY + REAR / 2, FOOT + H / 2), "CaseBeigeSteel", bevel=0.0)

    # I/O shield: 44 mm wide, 158 mm tall, on the left when you look at the rear.
    SX0, SX1 = -0.082, -0.038
    SZ0, SZ1 = FOOT + 0.170, FOOT + 0.328
    plate(-PX, SX0, PZ0, PZ1)
    plate(SX1, PX, PZ0, PZ1)
    plate(SX0, SX1, SZ1, PZ1)
    plate(SX0, SX1, PZ0, SZ0)

    # Network port: one opening, turned on its side, with solid shield around it.
    lan_x, lan_z = -0.0705, FOOT + 0.244
    half_x, half_z = 0.0075, 0.0085  # footprint of the turned socket block
    plate(SX0, SX1, lan_z + half_z, SZ1, "PortShield")
    plate(SX0, SX1, SZ0, lan_z - half_z, "PortShield")
    plate(SX0, lan_x - half_x, lan_z - half_z, lan_z + half_z, "PortShield")
    plate(lan_x + half_x, SX1, lan_z - half_z, lan_z + half_z, "PortShield")
    turn = (Matrix.Translation((lan_x, RY, lan_z)) @ Matrix.Rotation(math.radians(90), 4, "Y")
            @ Matrix.Translation((-lan_x, -RY, -lan_z)))
    body.xform = R180 @ turn
    kit.socket_frame(body, [lan_x], [lan_z], RY, "PortShield",
                     lan_x - half_z, lan_x + half_z, lan_z - half_x, lan_z + half_x, REAR)
    kit.rj45_socket(m, body, 1, lan_x, lan_z, RY, tab_up=True)
    body.xform = R180

    # Two USB ports beside it.
    for x in (-0.0555, -0.0465):
        body.box((0.0068, 0.0006, 0.0142), (x, RY - 0.0002, lan_z), "BareZinc", bevel=0.0)
        body.box((0.0050, 0.0006, 0.0124), (x, RY - 0.0005, lan_z), "PortCavity", bevel=0.0)
        body.box((0.0018, 0.0006, 0.0110), (x + 0.0012, RY - 0.0007, lan_z), "StickerWhite", bevel=0.0)

    # PS/2: keyboard purple, mouse green.
    ps2_z = SZ1 - 0.013
    jack(-0.0695, ps2_z, 0.0066, "ConnPurple", "Cable_Kbd")
    jack(-0.0510, ps2_z, 0.0066, "ConnGreen", "Cable_Mouse")

    # VGA and serial, standing on end.
    dsub_z = FOOT + 0.284
    for x, mat in ((-0.0695, "ConnBlue"), (-0.0505, "BlackPlastic")):
        body.box((0.0135, 0.0050, 0.0312), (x, RY - 0.0025, dsub_z), "BareZinc", bevel=0.001)
        body.box((0.0090, 0.0052, 0.0190), (x, RY - 0.0027, dsub_z), mat, bevel=0.0008)
        for dz in (-0.0125, 0.0125):
            body.cyl(0.0024, 0.0058, (x, RY, dsub_z + dz), "BareZinc", rot=(90, 0, 0), segs=6)
    m.marker("Cable_Vga", (-0.0695, RY - 0.005, dsub_z), xform=R180)

    # Audio: pink, green, blue.
    for x, mat in ((-0.0725, "ConnPink"), (-0.0600, "ConnGreen"), (-0.0475, "ConnBlue")):
        jack(x, FOOT + 0.196, 0.0040, mat)


    def fan(x, z, radius):
        body.cyl(radius, 0.0004, (x, RY, z), "PortCavity", rot=(90, 0, 0), segs=28)
        for angle in (0, 60, 120):
            body.box((radius * 2, 0.0008, 0.0016), (x, RY - 0.0008, z), "BareZinc", rot=(0, angle, 0), bevel=0.0)
        for r in (radius * 0.99, radius * 0.66):
            body.lathe([(r - 0.0009, 0.0), (r + 0.0009, 0.0), (r + 0.0009, 0.0009), (r - 0.0009, 0.0009), (r - 0.0009, 0.0)],
                       "BareZinc", loc=(x, RY - 0.0004, z), rot=(90, 0, 0), segs=28)
        body.cyl(radius * 0.30, 0.0012, (x, RY, z), "BareZinc", rot=(90, 0, 0), segs=16)


    # Power supply at the top: its own plate, fan, inlet and switch.
    psu_z = TOP - 0.047
    body.box((0.150, 0.0008, 0.084), (0, RY - 0.0003, psu_z), "PortShield", bevel=0.0)
    fan(-0.030, psu_z + 0.002, 0.036)
    body.box((0.0300, 0.0020, 0.0240), (0.050, RY - 0.001, psu_z - 0.014), "BlackPlastic", bevel=0.0008)
    body.box((0.0230, 0.0006, 0.0170), (0.050, RY - 0.0021, psu_z - 0.014), "PortCavity", bevel=0.0)
    body.box((0.0140, 0.0030, 0.0100), (0.050, RY - 0.0015, psu_z + 0.018), "BlackPlastic", bevel=0.0008)
    body.box((0.0100, 0.0012, 0.0070), (0.050, RY - 0.0034, psu_z + 0.0185), "PrintDark", rot=(6, 0, 0), bevel=0.0004)
    m.marker("Cable_Power", (0.050, RY - 0.002, psu_z - 0.014), xform=R180)
    for x, z in ((-0.070, psu_z + 0.037), (0.070, psu_z + 0.037), (-0.070, psu_z - 0.037), (0.070, psu_z - 0.037)):
        body.cyl(0.0028, 0.0010, (x, RY - 0.0007, z), "ScrewZinc", rot=(90, 0, 0), segs=8)

    # Case fan beside the shield, and seven slot covers below it.
    fan(0.036, FOOT + 0.262, 0.040)
    for i in range(7):
        z = FOOT + 0.152 - i * 0.02032
        body.box((0.108, 0.0008, 0.0185), (-0.027, RY - 0.0001, z), "PortCavity", bevel=0.0)
        body.box((0.106, 0.0010, 0.0165), (-0.027, RY - 0.0004, z), "PortShield", bevel=0.0004)
        body.cyl(0.0026, 0.0012, (0.033, RY - 0.0004, z + 0.004), "ScrewZinc", rot=(90, 0, 0), segs=8)
    if variant == "b":
        # A card with a printer socket, from when printers had those.
        z = FOOT + 0.152 - 3 * 0.02032
        body.box((0.106, 0.0012, 0.0165), (-0.027, RY - 0.0007, z), "BareZinc", bevel=0.0004)
        body.box((0.0530, 0.0046, 0.0125), (-0.036, RY - 0.0030, z), "BareZinc", bevel=0.001)
        body.box((0.0400, 0.0050, 0.0086), (-0.036, RY - 0.0032, z), "ConnPink", bevel=0.0008)
        for dx in (-0.0235, 0.0235):
            body.cyl(0.0024, 0.0058, (-0.036 + dx, RY - 0.0006, z), "BareZinc", rot=(90, 0, 0), segs=6)
        m.marker("Cable_Printer", (-0.036, RY - 0.0058, z), xform=R180)
    # Thumbscrews that hold the side panels.
    for x in (-PX + 0.004, PX - 0.004):
        for z in (FOOT + 0.060, TOP - 0.110):
            body.cyl(0.0036, 0.004, (x, RY, z), "ScrewZinc", rot=(90, 0, 0), segs=10, bevel=0.0006)

    body.xform = Matrix.Identity(4)
    m.export(os.path.join(kit.out_dir(sys.argv), filename))


build("a", "pc_tower.glb")
build("b", "pc_tower_b.glb")
