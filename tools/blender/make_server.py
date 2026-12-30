"""The used server of stage (b), how it is carried, and what it stands on and plugs into.
Exports ten models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_server.py

server.glb         Bergfors G140, a tower server, 220 x 560 x 450 mm on its feet.
                   Front faces -Y. Origin at the bottom centre, under the feet.
                   It has three rubber feet, 25 mm high. The fourth, front right, came off
                   when it was carried out of the office: only the screw stub is left. That
                   corner is what a hockey puck, also 25 mm, goes under.
                   The feet are where the sidewall of a tyre carries them (264 mm from the
                   middle), see tools/godot/build_garage.gd.
                   Objects: Server, PowerLed, DiskLed, DiskLed_2 (front), Led_01, Act_01.
                   Markers: Port_01 and Cable_Power (rear), Screen (the hinge of the
                   pull-out screen, pushed in), Power_Button, Label_Sold (on the asset
                   sticker), Label_Note, Label_Tape.
server_tray.glb    The tray of the pull-out screen. Origin: the hinge, at the front lip. The
                   tray runs back (+Y) into the case. It slides out along -Y.
server_screen.glb  The screen itself, on the same origin. It turns up round X once the tray
                   is out. Objects: ServerScreen, Glass. Marker: Text_Screen.
server_box.glb     The same server in a removal blanket with one strap, standing on the
                   floor. Origin at the bottom centre. Object: ServerBox.
puck.glb           A hockey puck, 76 x 25.4 mm. Object: Puck.
extension_block.glb  White three-way socket on the end of a lead, 190 x 54 x 38 mm. Lies on
                   the floor. Object: ExtensionBlock. Markers: Cable_In, Socket_1..3.
power_plug.glb     A black moulded earthed plug, lead out to the side. Origin: the face
                   that meets the socket, body on -Y. Object: PowerPlug. Marker: Cable_Out.
power_plug_white.glb  The same in white, for the extension lead.
power_plug_brown.glb  The same in brown: the strip's own, and nothing else in the room has one.
hand_lamp.glb      An inspection lamp with a small fluorescent tube, hanging by its hook.
                   Origin: the nail it hangs on, at the wall. Object: HandLamp.
                   Markers: Light (middle of the tube), Cable_Out (bottom of the handle).
iec_plug.glb       The other end of a server's lead. Same origin. Object: IecPlug.
"""
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
kit.TEXT_STEPS = 3
HOME = Matrix.Identity(4)
W, D, H = 0.220, 0.560, 0.450
FOOT = 0.025
FOOT_X, FOOT_Y = 0.085, 0.250
FY = -D / 2
BEZEL = 0.030
REAR = 0.0175
SCREEN_Z, SCREEN_X, SCREEN_W, SCREEN_H = 0.4245, -0.030, 0.128, 0.017


def server():
    m = kit.Model("Server")
    b = m.root
    shell, bezel, cage, dark = "ServerShell", "ServerBezel", "ServerCage", "PortCavity"

    # Sheet steel shell. The side cover is its own sheet, a little proud, with a seam round it.
    mid = (BEZEL - REAR) / 2
    b.box((W - 0.004, D - BEZEL - REAR + 0.002, H - FOOT), (0, mid, FOOT + (H - FOOT) / 2), shell, bevel=0.0012)
    for side in (-1, 1):
        b.box((0.0014, D - BEZEL - 0.034, H - FOOT - 0.030), (side * (W / 2 - 0.0016), mid - 0.004, FOOT + (H - FOOT) / 2 - 0.004),
              shell, bevel=0.0006)
        # A pressed field that stops the sheet from drumming.
        b.box((0.0010, 0.330, 0.250), (side * (W / 2 - 0.0006), 0.020, 0.215), shell, bevel=0.0009)
    # Latch for the right-hand cover: a recessed handle.
    x = W / 2 - 0.0008
    b.box((0.0008, 0.086, 0.028), (x, 0.160, 0.404), dark, bevel=0.0)
    b.box((0.0036, 0.070, 0.013), (x + 0.0006, 0.160, 0.409), "ServerTouch", bevel=0.0012)
    # Scrapes from a door frame, down to the bare metal.
    for y, z, length, turn in ((-0.085, 0.112, 0.074, 4), (-0.072, 0.105, 0.048, 7), (0.205, 0.300, 0.030, -12)):
        b.box((0.0003, length, 0.0011), (W / 2 + 0.0001, y, z), "BareZinc", rot=(turn, 0, 0), bevel=0.0)

    # Feet: three, and the stub of the one that is gone.
    for fx, fy in ((-FOOT_X, -FOOT_Y), (-FOOT_X, FOOT_Y), (FOOT_X, FOOT_Y)):
        b.lathe([(0, 0), (0.0155, 0), (0.0180, 0.0025), (0.0200, FOOT + 0.001), (0, FOOT + 0.001)], "RubberBlack", (fx, fy, 0), segs=18)
    b.cyl(0.0032, 0.007, (FOOT_X, -FOOT_Y, FOOT - 0.006), "BareZinc", segs=10)
    b.cyl(0.0195, 0.0008, (FOOT_X, -FOOT_Y, FOOT - 0.0006), "ServerBlank", segs=18)

    # ---- Front. The bezel is built round the disk cage, which really is a hole. ----
    cz0, cz1, cw = 0.146, 0.268, 0.186
    by = FY + BEZEL / 2
    b.box((W, BEZEL, H - cz1), (0, by, (H + cz1) / 2), bezel, bevel=0.005, segs=2)
    b.box((W, BEZEL, cz0 - FOOT + 0.003), (0, by, (cz0 + FOOT - 0.003) / 2), bezel, bevel=0.005, segs=2)
    side_w = (W - cw) / 2
    for side in (-1, 1):
        b.box((side_w, BEZEL - 0.0015, cz1 - cz0 + 0.012), (side * (W - side_w) / 2, by + 0.00075, (cz0 + cz1) / 2), bezel, bevel=0.0012)
    b.box((cw + 0.002, 0.004, cz1 - cz0 + 0.004), (0, FY + 0.024, (cz0 + cz1) / 2), dark, bevel=0.0)

    # Six carriers. Two hold disks. The rest are blanks, and the last blank never clicked in.
    pitch, fw, fh = 0.0306, 0.0288, 0.1175
    for i in range(6):
        cx = -2.5 * pitch + i * pitch
        cz = (cz0 + cz1) / 2
        disk = i < 2
        out = -0.0032 if i == 5 else 0.0
        fy = FY + 0.0045 + out
        lean = (0, 0.55, 0) if i == 5 else (0, 0, 0)
        b.box((fw, 0.018, fh), (cx, fy + 0.009, cz), cage if disk else "ServerBlank", rot=lean, bevel=0.0010)
        if disk:
            # The lever: hinge at the bottom, catch at the top in the maker's brown.
            b.box((0.0125, 0.0040, 0.084), (cx - 0.0052, fy - 0.0016, cz - 0.0045), "ServerBlank", bevel=0.0012)
            b.box((0.0125, 0.0052, 0.0135), (cx - 0.0052, fy - 0.0022, cz + 0.0445), "ServerTouch", bevel=0.0014)
            for k in range(11):
                b.box((0.0070, 0.0004, 0.0022), (cx + 0.0076, fy - 0.0001, cz - 0.046 + k * 0.0062), dark, bevel=0.0)
            b.box((0.0074, 0.0003, 0.0220), (cx + 0.0076, fy - 0.0002, cz + 0.0330), "StickerWhite", bevel=0.0)
            b.text("73 GB", 0.0044, (cx + 0.0077, fy - 0.0005, cz + 0.0330), "PrintDark", rot=(0, -90, 0), bold=True)
            b.text(str(i), 0.0050, (cx - 0.0052, fy - 0.0050, cz + 0.0444), "PrintLight", bold=True)
            led = m.part("DiskLed" if i == 0 else "DiskLed_2", weighted=False)
            led.box((0.0040, 0.0016, 0.0026), (cx + 0.0076, fy - 0.0004, cz + 0.0505), "LedOff", bevel=0.0)
        else:
            for k in range(8 if i != 3 else 7):
                b.box((0.0170, 0.0004, 0.0034), (cx, fy - 0.0001, cz - 0.034 + k * 0.0092), dark, rot=lean, bevel=0.0)
            b.box((0.0150, 0.0024, 0.0050), (cx, fy - 0.0008, cz + 0.0500), "ServerBlank", rot=lean, bevel=0.0010)

    # Two drive bays: the tape drive the office made its copies on, and a blank.
    def bay(z, mat):
        b.box((0.1525, 0.0006, 0.0425), (-0.018, FY - 0.0001, z), dark, bevel=0.0)
        b.box((0.1485, 0.0032, 0.0395), (-0.018, FY - 0.0014, z), mat, bevel=0.0007)
    tape_z, blank_z = 0.3545, 0.3110
    bay(tape_z, cage)
    b.box((0.0800, 0.0006, 0.0150), (-0.034, FY - 0.0030, tape_z + 0.0060), dark, bevel=0.0)
    b.box((0.0780, 0.0010, 0.0105), (-0.034, FY - 0.0032, tape_z + 0.0082), "ServerBlank", rot=(9, 0, 0), bevel=0.0003)
    b.box((0.0120, 0.0016, 0.0060), (0.036, FY - 0.0036, tape_z + 0.0075), "ServerBlank", bevel=0.0005)
    b.box((0.0036, 0.0008, 0.0020), (0.022, FY - 0.0032, tape_z + 0.0085), "LedOff", bevel=0.0)
    b.text("DAT 36/72", 0.0036, (0.034, FY - 0.0032, tape_z - 0.0125), "PrintLight")
    m.marker("Label_Tape", (-0.046, FY - 0.0042, tape_z - 0.0105))
    b.box((0.0520, 0.0003, 0.0125), (-0.046, FY - 0.0033, tape_z - 0.0105), "MaskingTape", rot=(0, 1.6, 0), bevel=0.0)
    bay(blank_z, bezel)
    b.box((0.0220, 0.0010, 0.0036), (-0.018, FY - 0.0031, blank_z - 0.0150), "CasePlasticDark", bevel=0.0004)

    # Control panel: the slot for the screen, then the power button and its light.
    b.box((SCREEN_W + 0.004, 0.0008, SCREEN_H + 0.0035), (SCREEN_X, FY - 0.0002, SCREEN_Z), dark, bevel=0.0)
    m.marker("Screen", (SCREEN_X, FY - 0.0030, SCREEN_Z))
    px = 0.0760
    b.cyl(0.0125, 0.0010, (px, FY + 0.0002, SCREEN_Z), "CasePlasticDark", rot=(90, 0, 0), segs=24)
    b.cyl(0.0102, 0.0030, (px, FY, SCREEN_Z), "SilverPlastic", rot=(90, 0, 0), segs=24, bevel=0.0010)
    b.box((0.0009, 0.0004, 0.0048), (px, FY - 0.0031, SCREEN_Z + 0.0022), "PrintDark", bevel=0.0)
    m.marker("Power_Button", (px, FY - 0.003, SCREEN_Z))
    led = m.part("PowerLed", weighted=False)
    led.box((0.0062, 0.0016, 0.0026), (px, FY - 0.0005, SCREEN_Z - 0.0190), "LedOff", bevel=0.0)
    # Two USB sockets and the lock for the cage, with the only key still in it.
    for k, uz in enumerate((0.3590, 0.3440)):
        b.box((0.0142, 0.0006, 0.0066), (px + 0.001 * k, FY - 0.0002, uz), "BareZinc", bevel=0.0)
        b.box((0.0122, 0.0006, 0.0048), (px + 0.001 * k, FY - 0.0004, uz), dark, bevel=0.0)
    kx, kz = 0.0795, 0.3080
    b.cyl(0.0068, 0.0024, (kx, FY, kz), "BareZinc", rot=(90, 0, 0), segs=18, bevel=0.0006)
    b.box((0.0016, 0.0130, 0.0050), (kx, FY - 0.0080, kz), "BareZinc", bevel=0.0003)
    b.lathe([(0.0030, 0), (0.0085, 0), (0.0085, 0.0014), (0.0030, 0.0014), (0.0030, 0)], "BareZinc",
            (kx - 0.0007, FY - 0.0215, kz - 0.0010), rot=(0, 90, 0), segs=16)
    b.tube([(kx, FY - 0.0265, kz - 0.001), (kx + 0.001, FY - 0.0270, kz - 0.012), (kx + 0.003, FY - 0.0200, kz - 0.028),
            (kx + 0.0025, FY - 0.0120, kz - 0.037)], 0.0006, "PaperShade", segs=5, step=0.004)
    b.box((0.0240, 0.0006, 0.0380), (kx + 0.0010, FY - 0.0065, kz - 0.0560), "Paper", rot=(7, 4, 0), bevel=0.0002)
    b.text("Nyckel", 0.0055, (kx + 0.0005, FY - 0.0076, kz - 0.0500), "PrintDark", rot=(7, 4, 0))
    b.text("1 av 1", 0.0055, (kx + 0.0010, FY - 0.0065, kz - 0.0590), "PrintDark", rot=(7, 4, 0))

    # Lower front: the name on a plate, and the air intake.
    b.box((0.1120, 0.0010, 0.0210), (-0.036, FY - 0.0003, 0.1235), cage, bevel=0.0004)
    marks.bergfors(b, -0.0850, 0.1235, 0.0098, "PrintLight", FY - 0.0011, light="SilverPlastic")
    b.text("G140", 0.0110, (0.0520, FY - 0.0003, 0.1235), "PrintDark", bold=True)
    for r in range(6):
        for c in range(9):
            if (r, c) in ((5, 0), (5, 8)):
                continue
            b.box((0.0158, 0.0005, 0.0052), (-0.0776 + c * 0.0194, FY - 0.0001, 0.0470 + r * 0.0104), dark, bevel=0.0)
    for c, r in ((2, 1), (3, 1), (6, 3)):  # fluff in the grille
        b.box((0.0100, 0.0008, 0.0034), (-0.0776 + c * 0.0194, FY - 0.0003, 0.0460 + r * 0.0104), "Greyboard", rot=(0, 8, 0), bevel=0.0003)

    # The office's asset sticker, on the side that faces the room, one corner lifted.
    b.xform = kit._matrix((W / 2 + 0.0003, -0.188, 0.352), (0, 1.8, 90))
    b.box((0.074, 0.0002, 0.036), (0, 0.0001, 0), "StickerWhite", bevel=0.0)
    b.text("HAMMARQVISTS", 0.0058, (-0.033, -0.0003, 0.0122), "PrintDark", align="LEFT", bold=True)
    b.text("Redovisning", 0.0046, (-0.033, -0.0003, 0.0057), "PrintDark", align="LEFT")
    b.text("Inv.nr 31", 0.0038, (0.034, -0.0003, 0.0122), "PrintDark", align="RIGHT")
    b.box((0.068, 0.00005, 0.0004), (0, -0.0003, 0.0020), "PrintDark", bevel=0.0)
    marks.barcode(b, -0.033, -0.0085, 0.0110, "PrintDark", seed=7, bars=22, unit=0.00055)
    m.marker("Label_Sold", (0.0060, -0.0006, -0.0060), xform=b.xform)
    b.poly([(0.0375, -0.0004, -0.0085), (0.0375, -0.0004, 0.0000), (0.0290, -0.0030, -0.0125)], "PaperShade")
    b.xform = HOME

    # Somebody at the office got tired of people switching it off.
    b.xform = kit._matrix((0.018, -0.196, H + 0.0002), (-90, 0, -4))
    b.box((0.132, 0.0002, 0.024), (0, 0.0001, 0), "MaskingTape", bevel=0.0)
    m.marker("Label_Note", (0, -0.0005, 0), xform=b.xform)
    b.xform = HOME
    # What is left of the ring under a bucket: it stood in a cleaning cupboard.
    for start, end, r, wide in ((14, 97, 0.0905, 0.0022), (108, 131, 0.0898, 0.0012), (171, 226, 0.0902, 0.0017), (288, 310, 0.0908, 0.0010)):
        steps = max(3, (end - start) // 7)
        for i in range(steps):
            a = math.radians(start + (end - start) * (i + 0.5) / steps)
            b.box((r * math.radians((end - start) / steps) * 1.06, wide * (0.7 + 0.3 * math.sin(i * 1.9)), 0.0001),
                  (0.006 + r * math.cos(a), 0.118 + r * math.sin(a), H + 0.00008), "CasePlasticDark", rot=(0, 0, math.degrees(a) + 90), bevel=0.0)

    # ---- Rear, written as if it faced -Y, then turned round. ----
    R180 = Matrix.Rotation(math.pi, 4, "Z")
    b.xform = R180
    RY = FY
    PX = W / 2 - 0.004
    Z0, Z1 = FOOT + 0.003, H - 0.003

    def plate(x0, x1, z0, z1, mat="BareZinc"):
        b.box((x1 - x0, REAR, z1 - z0), ((x0 + x1) / 2, RY + REAR / 2, (z0 + z1) / 2), mat, bevel=0.0)

    for side in (-1, 1):
        b.box((0.004, REAR + 0.002, H - FOOT), (side * (W / 2 - 0.004), RY + REAR / 2, (H + FOOT) / 2), shell, bevel=0.0008)
    b.box((W - 0.004, REAR + 0.002, 0.004), (0, RY + REAR / 2, H - 0.002), shell, bevel=0.0008)
    b.box((W - 0.004, REAR + 0.002, 0.004), (0, RY + REAR / 2, FOOT + 0.002), shell, bevel=0.0008)

    # Network socket low in the shield, on its side as the board has it.
    SX0, SX1, SZ0, SZ1 = -0.098, -0.052, 0.176, 0.336
    lx, lz = -0.0760, 0.2020
    hx, hz = 0.0095, 0.0095
    plate(-PX, SX0, Z0, Z1)
    plate(SX1, PX, Z0, Z1)
    plate(SX0, SX1, SZ1, Z1)
    plate(SX0, SX1, Z0, SZ0)
    plate(SX0, SX1, lz + hz, SZ1, "PortShield")
    plate(SX0, SX1, SZ0, lz - hz, "PortShield")
    plate(SX0, lx - hx, lz - hz, lz + hz, "PortShield")
    plate(lx + hx, SX1, lz - hz, lz + hz, "PortShield")
    kit.socket_frame(b, [lx], [lz], RY, "PortShield", lx - hx, lx + hx, lz - hz, lz + hz, REAR)
    kit.rj45_socket(m, b, 1, lx, lz, RY, tab_up=True)
    b.text("LAN", 0.0050, (lx + 0.0165, RY - 0.0003, lz), "PrintDark", bold=True)

    def dsub(x, z, mat):
        b.box((0.0135, 0.0050, 0.0312), (x, RY - 0.0025, z), "BareZinc", bevel=0.001)
        b.box((0.0090, 0.0052, 0.0190), (x, RY - 0.0027, z), mat, bevel=0.0008)
        for dz in (-0.0125, 0.0125):
            b.cyl(0.0024, 0.0058, (x, RY, z + dz), "BareZinc", rot=(90, 0, 0), segs=6)
    dsub(-0.0850, 0.2520, "ConnBlue")
    dsub(-0.0650, 0.2520, "BlackPlastic")
    for uz in (0.2235, 0.2325):
        b.box((0.0142, 0.0006, 0.0068), (-0.0850, RY - 0.0002, uz), "BareZinc", bevel=0.0)
        b.box((0.0124, 0.0006, 0.0050), (-0.0850, RY - 0.0004, uz), dark, bevel=0.0)
    for x, mat in ((-0.0850, "ConnPurple"), (-0.0650, "ConnGreen")):
        b.cyl(0.0066, 0.002, (x, RY, 0.2880), mat, rot=(90, 0, 0), segs=14)
        b.cyl(0.0045, 0.0004, (x, RY - 0.002, 0.2880), dark, rot=(90, 0, 0), segs=12)

    def fan(x, z, radius, rings, spokes=4):
        b.cyl(radius, 0.0004, (x, RY - 0.0002, z), dark, rot=(90, 0, 0), segs=32)
        for a in range(spokes):
            b.box((radius * 2, 0.0008, 0.0016), (x, RY - 0.0010, z), "BareZinc", rot=(0, 180 / spokes * a + 22, 0), bevel=0.0)
        for f in rings:
            r = radius * f
            b.lathe([(r - 0.0009, 0), (r + 0.0009, 0), (r + 0.0009, 0.0009), (r - 0.0009, 0.0009), (r - 0.0009, 0)],
                    "BareZinc", (x, RY - 0.0006, z), rot=(90, 0, 0), segs=32)
        b.cyl(radius * 0.26, 0.0012, (x, RY - 0.0004, z), "BareZinc", rot=(90, 0, 0), segs=16)

    # Power supply in a slide-in frame across the top, with a handle, and a plate where a
    # second one could have gone.
    pz = 0.3930
    b.box((0.1180, 0.0012, 0.0860), (-0.0400, RY - 0.0004, pz), "PortShield", bevel=0.0003)
    fan(-0.0620, pz + 0.002, 0.0330, (0.99, 0.66))
    ix, iz = -0.0060, pz - 0.0170
    b.box((0.0300, 0.0020, 0.0240), (ix, RY - 0.0016, iz), "BlackPlastic", bevel=0.0008)
    b.box((0.0230, 0.0006, 0.0170), (ix, RY - 0.0027, iz), dark, bevel=0.0)
    m.marker("Cable_Power", (ix, RY - 0.0028, iz), xform=R180)
    b.tube([(ix - 0.013, RY - 0.001, pz + 0.020), (ix - 0.013, RY - 0.018, pz + 0.020), (ix + 0.013, RY - 0.018, pz + 0.020),
            (ix + 0.013, RY - 0.001, pz + 0.020)], 0.0030, "ServerTouch", segs=8, smooth=False)
    b.box((0.0790, 0.0012, 0.0860), (0.0605, RY - 0.0003, pz), "BareZinc", bevel=0.0003)
    for i in range(4):
        for j in range(5):
            b.cyl(0.0032, 0.0002, (0.0390 + j * 0.0108, RY - 0.0010, pz - 0.010 + i * 0.0135), dark, rot=(90, 0, 0), segs=6)
    for x, z in ((-0.095, pz + 0.0385), (0.0145, pz + 0.0385), (0.0955, pz + 0.0380), (0.0260, pz - 0.0380)):
        b.cyl(0.0030, 0.0012, (x, RY - 0.0012, z), "ScrewZinc", rot=(90, 0, 0), segs=8)
    b.box((0.0340, 0.0002, 0.0200), (0.0650, RY - 0.0011, pz - 0.0300), "StickerWhite", rot=(0, -1.5, 0), bevel=0.0)
    b.text("230 V ~ 50 Hz", 0.0034, (0.0650, RY - 0.0014, pz - 0.0255), "PrintDark", rot=(0, -1.5, 0))
    b.text("420 W", 0.0062, (0.0650, RY - 0.0014, pz - 0.0335), "PrintDark", rot=(0, -1.5, 0), bold=True)

    # A 120 mm case fan, and six slots. One slot has lost its cover and got tape instead.
    fan(0.0330, 0.2680, 0.0580, (0.99, 0.74, 0.48), 3)
    for i in range(6):
        z = 0.1580 - i * 0.02032
        b.box((0.1240, 0.0008, 0.0186), (-0.0300, RY - 0.0001, z), dark, bevel=0.0)
        if i == 3:
            b.box((0.1330, 0.0004, 0.0190), (-0.0290, RY - 0.0007, z + 0.0006), "SilverPlastic", rot=(0, -0.7, 0), bevel=0.0)
        else:
            b.box((0.1210, 0.0010, 0.0166), (-0.0300, RY - 0.0004, z), "PortShield", bevel=0.0004)
        b.cyl(0.0028, 0.0012, (0.0390, RY - 0.0004, z + 0.004), "ScrewZinc", rot=(90, 0, 0), segs=8)
    for x, z in ((PX - 0.006, 0.120), (PX - 0.006, 0.310), (-PX + 0.004, 0.120), (-PX + 0.004, 0.320)):
        b.cyl(0.0040, 0.005, (x, RY, z), "ScrewZinc", rot=(90, 0, 0), segs=10, bevel=0.0007)
    # A cable tie from the office, cut and left.
    b.box((0.0100, 0.0040, 0.0040), (0.0820, RY - 0.0020, 0.1000), "ServerBlank", bevel=0.0008)
    b.tube([(0.0820, RY - 0.003, 0.1000), (0.0890, RY - 0.016, 0.0960), (0.0860, RY - 0.024, 0.0840), (0.0790, RY - 0.019, 0.0770)],
           0.0011, "BlackPlastic", segs=5, step=0.004)
    b.xform = HOME
    m.export(os.path.join(OUT, "server.glb"))


def server_screen():
    """Two files, because two things move: the tray slides out, then the screen turns up."""
    m = kit.Model("ServerTray")
    b = m.root
    b.box((SCREEN_W - 0.006, 0.100, 0.0022), (0, 0.052, -0.0062), "ServerCage", bevel=0.0004)
    for side in (-1, 1):
        b.box((0.0030, 0.100, 0.0070), (side * (SCREEN_W / 2 - 0.0035), 0.052, -0.0040), "BareZinc", bevel=0.0004)
        b.cyl(0.0030, 0.007, (side * (SCREEN_W / 2 - 0.0035) - 0.0035, 0.006, -0.001), "BlackPlastic", rot=(0, 90, 0), segs=10)
    # The flat cable that feeds it.
    b.box((0.022, 0.070, 0.0006), (-0.020, 0.064, -0.0046), "CordWhite", bevel=0.0)
    m.export(os.path.join(OUT, "server_tray.glb"))

    m = kit.Model("ServerScreen")
    b = m.root
    # Pushed in, the screen lies flat and only its front lip shows. The glass is on top.
    b.box((SCREEN_W, 0.066, 0.0085), (0, 0.033, 0.0015), "ServerCage", bevel=0.0012)
    b.box((SCREEN_W, 0.0040, SCREEN_H), (0, 0.0010, 0.0), "ServerBlank", bevel=0.0012)
    b.box((0.034, 0.0022, 0.0052), (0.030, -0.0014, -0.0026), "ServerTouch", bevel=0.0010)
    b.text("PANEL", 0.0042, (-0.044, -0.0012, 0.0002), "PrintLight", bold=True)
    b.xform = marks.flat((0, 0.036, 0.0060))
    b.box((SCREEN_W - 0.014, 0.0008, 0.050), (0, 0.0002, 0), "ScreenBezel", bevel=0.0003)
    glass = m.part("Glass", weighted=False)
    glass.xform = b.xform
    glass.quad(SCREEN_W - 0.022, 0.042, (0, -0.0004, 0), "ScreenGlass")
    m.marker("Text_Screen", (0, -0.0008, 0), xform=b.xform)
    b.xform = HOME
    m.export(os.path.join(OUT, "server_screen.glb"))


def server_box():
    """The server in a removal blanket. Rings of points from the hem to the top, by hand."""
    m = kit.Model("ServerBox")
    b = m.root
    # What shows under the hem: the bottom of the case and its feet.
    b.box((W, D, 0.200), (0, 0, FOOT + 0.100), "ServerShell", bevel=0.003)
    b.box((W, BEZEL, 0.200), (0, FY + 0.012, FOOT + 0.100), "ServerBezel", bevel=0.004)
    for fx, fy in ((-FOOT_X, -FOOT_Y), (-FOOT_X, FOOT_Y), (FOOT_X, FOOT_Y)):
        b.cyl(0.019, FOOT + 0.001, (fx, fy, 0), "RubberBlack", segs=14)
    # The front right foot is gone. The corner stands on a folded corner of the blanket.
    b.box((0.052, 0.060, FOOT + 0.001), (FOOT_X, -FOOT_Y, FOOT / 2), "BlanketSeam", rot=(0, 0, 17), bevel=0.008, segs=2)

    hx, hy, top = W / 2 + 0.013, D / 2 + 0.013, H + 0.012
    strap_x = 0.021
    count = 140
    # Where the cloth gathers: place round the box (0 to 2 pi), how wide, how deep.
    folds = ((0.36, 0.055, 0.024), (0.52, 0.045, 0.030), (0.71, 0.040, 0.014), (2.44, 0.050, 0.022), (2.61, 0.040, 0.031), (2.83, 0.035, 0.012),
             (3.50, 0.060, 0.028), (3.68, 0.035, 0.018), (3.95, 0.050, 0.011), (5.44, 0.045, 0.026), (5.62, 0.055, 0.022), (5.90, 0.030, 0.012),
             (1.22, 0.050, 0.010), (1.74, 0.045, 0.013), (4.33, 0.040, 0.012), (4.85, 0.055, 0.009))

    def hem(t):  # how far up the blanket ends, round the box
        return 0.052 + 0.022 * math.sin(t * 2 + 0.6) + 0.016 * math.sin(t * 5 + 2.0) + 0.040 * max(0.0, math.cos(t - 5.35)) ** 8

    def outline(t, grow):  # a rectangle with soft corners
        c, s = math.cos(t), math.sin(t)
        n = 9.0
        r = (abs(c) ** n + abs(s) ** n) ** (-1.0 / n)
        return (hx + grow) * c * r, (hy + grow) * s * r

    def fold(t, down):  # folds hang from the corners and get deeper toward the hem
        f = 0.0
        for at, width, depth in folds:
            d = (t - at + math.pi) % (2 * math.pi) - math.pi
            f += depth * math.exp(-(d / width) ** 2)
        # Between the gathers it never hangs quite flat, and the creases lean.
        wave = 0.0045 * math.sin(9 * t + 2.6 * down + 1.0) + 0.0035 * math.sin(17 * t - 3.4 * down) + 0.0020 * math.sin(31 * t + 5 * down)
        crease = 0.0030 * math.sin(13 * down + 5 * t) * (1.0 - down)
        return f * (0.22 + 0.78 * down ** 1.2) + wave * (0.35 + 0.65 * down) + crease + 0.004

    def pinch(x, y):  # under the strap the blanket is pulled tight against the case
        return 1.0 - 0.85 * math.exp(-((x - strap_x) / 0.034) ** 2) if abs(y) > hy * 0.8 else 1.0

    # Even steps along the outline, not in angle, so the long sides get points too.
    fine = [2 * math.pi * i / 2000 for i in range(2001)]
    pts = [outline(a, 0) for a in fine]
    length = [0.0]
    for p, q in zip(pts[:-1], pts[1:]):
        length.append(length[-1] + math.dist(p, q))
    angles, j = [], 0
    for i in range(count):
        want = length[-1] * i / count
        while length[j + 1] < want:
            j += 1
        angles.append(fine[j])
    along = [i / count * 2 * math.pi for i in range(count)]

    # Two woven bands run along the hem, as on every removal firm's blankets.
    LEVELS = (0.0, 0.055, 0.095, 0.125, 0.150, 0.24, 0.34, 0.44, 0.54, 0.64, 0.74, 0.83, 0.90, 0.95, 0.985)
    bands = (1, 3)
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rings = []
    for level in LEVELS:
        ring = []
        for a, g in zip(angles, along):
            low = hem(g)
            down = 1.0 - level
            x, y = outline(a, 0)
            grow = (fold(g, down) + 0.010 * down) * pinch(x, y) - 0.010 * max(0.0, (level - 0.9) / 0.1) ** 2
            x, y = outline(a, grow)
            ring.append(tmp.verts.new((x, y, low + (top - low) * level)))
        rings.append(ring)
    for inset, lift in ((0.012, 0.002), (0.040, 0.004), (0.080, 0.003)):
        ring = []
        for a in angles:
            x, y = outline(a, -inset)
            sag = 0.004 * math.sin(x * 40 + 1) * math.sin(y * 17) - 0.006 * math.exp(-((x - strap_x) / 0.03) ** 2)
            ring.append(tmp.verts.new((x, y, top + lift + sag)))
        rings.append(ring)
    band_faces = []
    for r, (lo, hi) in enumerate(zip(rings[:-1], rings[1:])):
        for i in range(count):
            k = (i + 1) % count
            face = tmp.faces.new((lo[i], lo[k], hi[k], hi[i]))
            if r in bands:
                band_faces.append(face)
    tmp.faces.new(rings[-1])
    bmesh.ops.triangulate(tmp, faces=[f for f in tmp.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    if sum(f.normal.z * f.calc_area() for f in tmp.faces) < 0:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
    for f in tmp.faces:
        for loop in f.loops:
            loop[uv].uv = (loop.vert.co.x + loop.vert.co.y, loop.vert.co.z)
    hem_line = [tuple(v.co) for v in rings[0]]
    cloth = BVHTree.FromBMesh(tmp)
    woven = tmp.copy()
    tmp.faces.index_update()
    band_index = {f.index for f in band_faces}
    bmesh.ops.delete(woven, geom=[f for i, f in enumerate(woven.faces) if i not in band_index], context="FACES")
    bmesh.ops.delete(tmp, geom=band_faces, context="FACES_ONLY")
    b._merge(tmp, "BlanketGrey", (0, 0, 0), (0, 0, 0))
    b._merge(woven, "BlanketSeam", (0, 0, 0), (0, 0, 0))
    # The bound edge of the blanket.
    b.tube(hem_line + [hem_line[0]], 0.0032, "BlanketSeam", segs=5, smooth=False)

    # One strap, over the top and down both sides, pulled tight. It lies on the cloth, so it
    # goes where the cloth goes, and the end hangs loose.
    sw, st = 0.034, 0.0022
    sy = hy + 0.0045
    ay, az = hy - 0.055, top - 0.055      # what the path is rounded about
    path = [((ay, FOOT + 0.004 + (az - FOOT - 0.004) * i / 15), (1.0, 0.0)) for i in range(16)]
    path += [((ay, az), (math.cos(math.pi / 2 * i / 7), math.sin(math.pi / 2 * i / 7))) for i in range(1, 7)]
    path += [((ay - 2 * ay * i / 16, az), (0.0, 1.0)) for i in range(17)]
    path = path + [((-py, pz), (-dy, dz)) for (py, pz), (dy, dz) in reversed(path[:22])]
    away = []
    for (py, pz), (dy, dz) in path:
        most = 0.0
        for dx in (-0.6, -0.3, 0.0, 0.3, 0.6):
            hit = cloth.ray_cast(Vector((strap_x + dx * sw, py + dy * 0.3, pz + dz * 0.3)), Vector((0, -dy, -dz)), 0.3)
            if hit[0] is not None:
                most = max(most, 0.3 - hit[3])
        away.append(most if most > 0.0 else 0.0555)
    # A tight band bridges the small hollows.
    held = [max(away[max(0, i - 1):i + 2]) for i in range(len(away))]
    held = [sum(held[max(0, i - 1):i + 2]) / len(held[max(0, i - 1):i + 2]) for i in range(len(held))]
    line = [(py + dy * (h + 0.0008), pz + dz * (h + 0.0008), dy, dz) for ((py, pz), (dy, dz)), h in zip(path, held)]
    front = min(q[0] for q in line if 0.33 < q[1] < 0.42)
    sy = -front - 0.001

    def band(x0, x1, lift, mat):
        web = bmesh.new()
        web.loops.layers.uv.new("UVMap")
        rows = []
        for y, z, dy, dz in line:
            rows.append([web.verts.new((strap_x + x, y + dy * h, z + dz * h)) for x, h in ((x0, 0.0), (x0, lift), (x1, lift), (x1, 0.0))])
        for lo, hi in zip(rows[:-1], rows[1:]):
            for c in range(3):
                web.faces.new((lo[c], lo[c + 1], hi[c + 1], hi[c]))
        bmesh.ops.recalc_face_normals(web, faces=web.faces[:])
        middle = max(web.faces, key=lambda f: f.calc_center_median().z)
        if middle.normal.z < 0:
            bmesh.ops.reverse_faces(web, faces=web.faces[:])
        b._merge(web, mat, (0, 0, 0), (0, 0, 0))

    band(-sw / 2, sw / 2, st, "StrapWeb")
    for x in (-0.0125, 0.0085):   # the two dark threads woven along it
        band(x, x + 0.0040, st + 0.0004, "StrapThread")
    bz = 0.372
    b.box((0.046, 0.0130, 0.058), (strap_x, -sy - 0.0060, bz), "BareZinc", bevel=0.0020)
    b.box((0.034, 0.0070, 0.024), (strap_x, -sy - 0.0135, bz + 0.012), "BlackPlastic", rot=(-14, 0, 0), bevel=0.0018)
    b.cyl(0.0030, 0.050, (strap_x - 0.025, -sy - 0.0090, bz - 0.017), "BareZinc", rot=(0, 90, 0), segs=10)
    # The loose end: a ribbon that hangs, twists a little and turns up at the tip.
    tail = [(0.000, 0.0060, bz - 0.026, 0), (0.002, 0.0150, bz - 0.050, 3), (0.004, 0.0190, bz - 0.090, 8), (0.003, 0.0150, bz - 0.130, 13),
            (0.000, 0.0120, bz - 0.165, 17), (-0.004, 0.0170, bz - 0.192, 22), (-0.007, 0.0290, bz - 0.206, 27)]
    ribbon = bmesh.new()
    ribbon.loops.layers.uv.new("UVMap")
    for face_out in (True, False):
        rows = []
        for x, off, z, twist in tail:
            a = math.radians(twist)
            half = (sw - 0.002) / 2
            back = 0.0 if face_out else 0.0014
            rows.append([ribbon.verts.new((strap_x + x + side * half * math.cos(a), -sy - off + side * half * math.sin(a) + back, z))
                         for side in (-1, 1)])
        for lo, hi in zip(rows[:-1], rows[1:]):
            quad = [hi[0], hi[1], lo[1], lo[0]]
            ribbon.faces.new(quad if face_out else quad[::-1])
    b._merge(ribbon, "StrapWeb", (0, 0, 0), (0, 0, 0))
    m.export(os.path.join(OUT, "server_box.glb"))


def puck():
    m = kit.Model("Puck")
    b = m.root
    r, h = 0.0381, 0.0254
    prof = [(0, 0), (r - 0.0022, 0), (r, 0.0022)]
    for z in (0.0060, 0.0100, 0.0140, 0.0180):  # the ribbed grip round the edge
        prof += [(r, z - 0.0009), (r - 0.0006, z), (r, z + 0.0009)]
    prof += [(r, h - 0.0022), (r - 0.0022, h), (0, h)]
    b.lathe(prof, "RubberBlack", segs=40)
    # Printed once for a club's anniversary. The middle has been worn by ice.
    b.xform = marks.flat((0, 0, h + 0.0001), 0)
    b.lathe([(0.0300, 0), (0.0310, 0), (0.0310, 0.00005), (0.0300, 0.00005), (0.0300, 0)], "PaperShade", rot=(90, 0, 0), segs=36)
    b.text("VRÅNGBO", 0.0088, (0, -0.0001, 0.0065), "PaperShade", bold=True)
    b.text("IK  1987", 0.0070, (-0.001, -0.0001, -0.0060), "PaperShade")
    b.xform = HOME
    m.export(os.path.join(OUT, "puck.glb"))


def extension_block():
    m = kit.Model("ExtensionBlock")
    b = m.root
    l, w, h = 0.190, 0.054, 0.038
    b.box((l, w, h), (0, 0, h / 2), "StripWhite", bevel=0.005, segs=2)
    for i, x in enumerate((-0.058, 0.0, 0.058)):
        b.lathe([(0.0196, h + 0.0002), (0.0212, h + 0.0018), (0.0230, h + 0.0002)], "StripWhite", (x, 0, 0), segs=24, side="up")
        b.lathe([(0, 0), (0.0198, 0)], "SocketDark", (x, 0, h + 0.0003), segs=24, side="up")
        turn = 45
        for side in (-1, 1):
            a = math.radians(turn)
            b.cyl(0.0026, 0.0003, (x + side * 0.0095 * math.cos(a), side * 0.0095 * math.sin(a), h + 0.0003), "PortCavity", segs=10)
            b.box((0.0030, 0.0046, 0.0012), (x + side * 0.0172 * math.sin(a), -side * 0.0172 * math.cos(a), h + 0.0008), "BareZinc",
                  rot=(0, 0, turn), bevel=0.0)
        m.marker("Socket_%d" % (i + 1), (x, 0, h + 0.0008), rot=(-90, 0, 0))
    b.cyl(0.0065, 0.020, (-l / 2 - 0.018, 0, 0.0150), "StripWhite", rot=(0, 90, 0), segs=12, bevel=0.001)
    m.marker("Cable_In", (-l / 2 - 0.017, 0, 0.0150))
    m.export(os.path.join(OUT, "extension_block.glb"))


def plugs():
    for name, mat in (("power_plug", "RubberBlack"), ("power_plug_white", "CordWhite"), ("power_plug_brown", "CordBrown")):
        m = kit.Model("PowerPlug")
        b = m.root
        b.cyl(0.0186, 0.016, (0, 0.0002, 0), mat, rot=(90, 0, 0), segs=20, bevel=0.003)
        b.box((0.024, 0.014, 0.040), (0, -0.0110, -0.012), mat, bevel=0.004, segs=2)
        b.cyl(0.0045, 0.014, (0, -0.0110, -0.046), mat, segs=10)
        for x in (-0.0095, 0.0095):  # the pins, seen when it hangs loose
            b.cyl(0.0024, 0.0190, (x, 0.0188, 0), "BareZinc", rot=(90, 0, 0), segs=12, bevel=0.0010)
        m.marker("Cable_Out", (0, -0.0110, -0.046))
        m.export(os.path.join(OUT, name + ".glb"))
    m = kit.Model("IecPlug")
    b = m.root
    b.box((0.0215, 0.0240, 0.0160), (0, -0.0120, 0), "RubberBlack", bevel=0.0022, segs=2)
    b.box((0.0160, 0.0140, 0.0120), (0, -0.0290, 0), "RubberBlack", bevel=0.0030, segs=2)
    b.cyl(0.0045, 0.020, (0, -0.0340, 0), "RubberBlack", rot=(90, 0, 0), segs=10)
    m.marker("Cable_Out", (0, -0.0530, 0))
    m.export(os.path.join(OUT, "iec_plug.glb"))


def hand_lamp():
    m = kit.Model("HandLamp")
    b = m.root
    b.cyl(0.0016, 0.042, (0, 0.006, -0.0040), "BareZinc", rot=(82, 0, 0), segs=8)
    y = -0.030
    b.tube([(0.004, y + 0.012, -0.034), (0.010, y + 0.010, -0.014), (0.006, y + 0.008, 0.0010), (0.000, y + 0.006, 0.0032), (-0.007, y + 0.006, -0.0020),
            (-0.008, y + 0.007, -0.0120)], 0.0017, "BareZinc", segs=6, step=0.003)
    b.xform = kit._matrix((0, y, 0), (-3.5, 2.0, 24))
    # From the hook down: end cap, tube behind clear plastic, collar, rubber handle.
    b.lathe([(0, -0.030), (0.012, -0.030), (0.0195, -0.038), (0.0195, -0.062), (0.0170, -0.064), (0, -0.064)], "RubberBlack", segs=18)
    b.cyl(0.0072, 0.212, (0, -0.002, -0.272), "LampTube", segs=12)
    b.box((0.029, 0.0015, 0.212), (0, 0.009, -0.166), "FixtureWhite", bevel=0.0004)
    b.lathe([(0.0168, -0.272), (0.0168, -0.063)], "ClearPlastic", segs=20)
    b.lathe([(0, -0.268), (0.0170, -0.268), (0.0205, -0.274), (0.0205, -0.292), (0.0160, -0.300), (0.0145, -0.330), (0.0165, -0.350), (0.0145, -0.372),
             (0.0160, -0.398), (0.0100, -0.410), (0.0055, -0.432), (0, -0.432)], "RubberBlack", segs=18)
    b.box((0.010, 0.0040, 0.0150), (0, -0.0195, -0.283), "FaluRed", bevel=0.0010)
    m.marker("Light", (0, -0.012, -0.166), xform=b.xform)
    m.marker("Cable_Out", (0, 0, -0.431), xform=b.xform)
    b.xform = HOME
    m.export(os.path.join(OUT, "hand_lamp.glb"))


server()
server_screen()
hand_lamp()
server_box()
puck()
extension_block()
plugs()
print("SERVER_DONE")
