"""The network gear of stage (a), "Online". Exports five models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_online_gear.py

fibre_box.glb      Gästrike Stadsnät's wall box, 160 x 200 x 40 mm, with its conduit.
                   Origin: centre of the back face, on the wall. The room is -Y.
                   The network socket sits in a bay under the cover and points out and
                   25 degrees down, so a cable hangs from it and it can still be seen.
                   Objects: FibreBox, Led_01, Act_01, Led_Power, Led_Fibre.
                   Markers: Port_01 (LAN), Cable_Power (under the bay).
router5.glb        Tallnet R5 / R5G, 200 x 140 x 36 mm, dark plastic. No wireless.
                   Origin at the bottom centre, under the feet.
                   The side with the sockets faces -Y, as on every model here. On the
                   real thing that is the back: it is the side that is turned to the room.
                   Left to right: power, reset, INTERNET (Port_01, blue surround, set
                   apart), LAN 1 to 4 (Port_02..Port_05), the type label.
                   The lights are on the other long side (+Y).
                   Objects: Router5, Led_01..05, Act_01..05, Led_Power, Front_Wan,
                   Front_1..Front_4.
                   Markers: Port_01..Port_05, Cable_Power, Label_Model (on the type
                   label, where the game writes R5 or R5G).
switch8.glb        Tallnet S8, 160 x 100 x 28 mm, steel, eight ports in one row.
                   Origin at the bottom centre. Objects: Switch8, Led_NN, Act_NN,
                   Led_Power. Markers: Port_01..Port_08, Cable_Power (rear).
power_adapter_a.glb  A heavy black plug-in transformer. Origin: centre of the face that
power_adapter_b.glb  meets the socket; the body is on -Y. A lighter grey one.
                   Object: PowerAdapter. Marker: Cable_Out (where the lead leaves).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
import marks  # noqa: E402

OUT = kit.out_dir(sys.argv)
HOME = kit._matrix((0, 0, 0), (0, 0, 0))
TURNED = kit._matrix((0, 0, 0), (0, 0, 180))
JACK_W, JACK_H = 0.0117, 0.0105


# --------------------------------------------------------------------- fibre box
def fibre_box():
    m = kit.Model("FibreBox")
    b = m.root
    w, h, d = 0.160, 0.200, 0.040
    bay, bay_d = 0.032, 0.018
    front = -d
    cover_lo = -h / 2 + bay

    # Wall plate, cover in two halves with a seam, and the shallow bay for the customer's cable.
    b.box((w + 0.006, 0.004, h + 0.006), (0.0, -0.002, 0.0), "FibreGreyDark", bevel=0.0015)
    seam = 0.018
    b.box((w, d - 0.003, h / 2 - seam - 0.0004), (0, -0.003 - (d - 0.003) / 2, (h / 2 + seam) / 2 + 0.0002),
          "FibreGrey", bevel=0.005, segs=2)
    b.box((w, d - 0.003, seam - cover_lo - 0.0004), (0, -0.003 - (d - 0.003) / 2, (seam + cover_lo) / 2 - 0.0002),
          "FibreGrey", bevel=0.005, segs=2)
    b.box((w - 0.003, d - 0.006, 0.004), (0, -0.003 - (d - 0.006) / 2, seam), "FibreGreyDark", bevel=0.0)
    b.box((w - 0.004, bay_d - 0.003, bay + 0.006), (0, -0.003 - (bay_d - 0.003) / 2, -h / 2 + bay / 2 + 0.003),
          "FibreGreyDark", bevel=0.002)

    # The socket block, turned 25 degrees down.
    b.xform = kit._matrix((0.031, -0.024, -h / 2 + 0.016), (25, 0, 0))
    kit.socket_frame(b, [0.0], [0.0], 0.0, "FibreGreyDark", -0.0125, 0.0125, -0.0105, 0.0105, 0.014)
    b.box((0.025, 0.004, 0.021), (0, 0.016, 0), "FibreGreyDark", bevel=0.0)
    kit.rj45_socket(m, b, 1, 0.0, 0.0, 0.0, tab_up=False)
    b.xform = HOME
    b.text("LAN", 0.0042, (0.031, front - 0.0003, cover_lo + 0.0075), "PrintDark", bold=True)
    b.box((0.0006, 0.0002, 0.0030), (0.031, front - 0.0002, cover_lo + 0.0030), "PrintDark", bevel=0.0)

    # The network's mark, and two lights with their names.
    marks.stadsnat(b, -0.062, 0.060, 0.0098, "StadsnatGreen", front - 0.0003)
    for name, x, label in (("Led_Power", -0.056, "PWR"), ("Led_Fibre", -0.036, "FIBER")):
        led = m.part(name, weighted=False)
        led.box((0.0050, 0.002, 0.0022), (x, front - 0.0004, cover_lo + 0.0145), "LedOff", bevel=0.0)
        b.text(label, 0.0026, (x, front - 0.0003, cover_lo + 0.0095), "PrintDark")

    # A field of slots moulded into the lower half, over the part that gets warm.
    for i in range(7):
        b.box((0.034 - (0.006 if i in (0, 6) else 0.0), 0.0006, 0.0017), (0.036, front + 0.0001, -0.006 - i * 0.0048),
              "FibreGreyDark", bevel=0.0)

    # The installer's connection label, put on by thumb, and the seal over the seam.
    b.box((0.050, 0.0002, 0.017), (0.040, front - 0.0001, 0.046), "StickerWhite", rot=(0, 2.2, 0), bevel=0.0)
    b.text("GS 26-01187", 0.0031, (0.0402, front - 0.0003, 0.0498), "PrintDark", rot=(0, 2.2, 0))
    marks.barcode(b, 0.0205, 0.0430, 0.0052, "PrintDark", front - 0.0003, seed=5, bars=16)
    b.box((0.011, 0.0002, 0.030), (0.063, front - 0.0001, seam + 0.001), "FaluRed", rot=(0, -3.0, 0), bevel=0.0)
    b.text("PLOMBERAD", 0.0030, (0.0632, front - 0.0003, seam + 0.001), "StickerWhite", rot=(0, 87.0, 0))
    b.cyl(0.0032, 0.0008, (-0.066, front - 0.0001, seam - 0.036), "FibreGreyDark", rot=(90, 0, 0), segs=10)

    # Fibre in at the top: gland, a short bare run of yellow fibre, then the conduit up the
    # wall and through it. The installer had two clips and used them where the drill reached.
    cx, cy = 0.049, -0.0095
    b.cyl(0.0062, 0.009, (0.036, -0.021, h / 2 - 0.001), "FibreGreyDark", segs=12, bevel=0.001)
    b.tube([(0.036, -0.021, h / 2 + 0.004), (0.036, -0.0205, h / 2 + 0.014), (0.045, -0.013, h / 2 + 0.030),
            (cx, cy, h / 2 + 0.043), (cx, cy, h / 2 + 0.052)], 0.0013, "FibreYellow", segs=6, step=0.004, lead="FibreIn", ends=("the gland", "the conduit"))
    top = h / 2 + 0.285
    b.tube([(cx, cy, h / 2 + 0.044), (cx, cy, h / 2 + 0.120)], 0.008, "ConduitWhite", segs=14, smooth=False)
    b.tube([(cx, cy, h / 2 + 0.120), (cx, cy, top - 0.050), (cx, cy, top - 0.022), (cx, cy + 0.006, top - 0.004),
            (cx, cy + 0.020, top + 0.004), (cx, cy + 0.045, top + 0.005)], 0.008, "ConduitWhite", segs=14, step=0.006)
    b.cyl(0.0066, 0.0006, (cx, cy, h / 2 + 0.0437), "PortCavity", segs=14)
    for z, tilt in ((h / 2 + 0.094, 3.0), (h / 2 + 0.212, -2.0)):
        b.box((0.040, 0.0022, 0.011), (cx, -0.0011, z), "FibreGrey", rot=(0, tilt, 0), bevel=0.0008)
        b.box((0.0205, 0.0185, 0.011), (cx, -0.0094, z), "FibreGrey", rot=(0, tilt, 0), bevel=0.004, segs=2)
        for side in (-1, 1):
            b.cyl(0.0026, 0.0009, (cx + side * 0.0155, -0.0022, z - side * 0.0008), "ScrewZinc", rot=(90, 0, 0), segs=8)
    # Sealant round the hole, pressed in with a finger.
    b.lathe([(0.0075, 0.0), (0.0185, 0.0), (0.0170, 0.0045), (0.0095, 0.0070)], "Putty",
            loc=(cx + 0.001, 0.0, top + 0.004), rot=(90, 0, 0), segs=12, scale=(1.12, 0.86, 1.0))

    # Power: a barrel plug up into the underside of the bay.
    px = -0.052
    b.cyl(0.0043, 0.017, (px, -0.011, -h / 2 - 0.0165), "BlackPlastic", segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (px, -0.011, -h / 2 - 0.0260), "BlackPlastic", segs=8)
    m.marker("Cable_Power", (px, -0.011, -h / 2 - 0.0255))
    m.export(os.path.join(OUT, "fibre_box.glb"))


# ---------------------------------------------------------------------- router 5
def router5():
    m = kit.Model("Router5")
    b = m.root
    w, d, h = 0.200, 0.140, 0.032
    foot = 0.003
    front = -d / 2
    fascia = 0.012
    plastic = "TallnetPlastic"
    port_z = foot + 0.0125
    wan_x = -0.036
    lan_x = (0.0, 0.0155, 0.031, 0.0465)
    edge = JACK_W / 2 + 0.004

    b.box((w, d - fascia, h), (0, fascia / 2, foot + h / 2), plastic, bevel=0.0015)
    for x, y in ((-0.082, -0.050), (0.083, -0.051), (-0.081, 0.052), (0.082, 0.050)):
        b.cyl(0.006, foot + 0.0005, (x, y, 0), "RubberBlack", segs=12)
    # The lid is a separate moulding with a shadow gap under it.
    b.box((w - 0.004, d - 0.004, 0.0012), (0, 0, foot + h + 0.0004), "PortCavity", bevel=0.0)
    b.box((w + 0.003, d + 0.003, 0.0042), (0, 0, foot + h + 0.0030), plastic, bevel=0.0022, segs=2)
    top = foot + h + 0.0051

    # Socket side: solid panel, then one frame for INTERNET and one for the four LAN sockets.
    wan_lo, wan_hi = wan_x - edge, wan_x + edge
    lan_lo, lan_hi = lan_x[0] - edge, lan_x[-1] + edge
    for lo, hi in ((-w / 2, wan_lo), (wan_hi, lan_lo), (lan_hi, w / 2)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), plastic, bevel=0.0)
    kit.socket_frame(b, [wan_x], [port_z], front, plastic, wan_lo, wan_hi, foot, foot + h, fascia)
    kit.socket_frame(b, list(lan_x), [port_z], front, plastic, lan_lo, lan_hi, foot, foot + h, fascia)
    kit.rj45_socket(m, b, 1, wan_x, port_z, front, tab_up=False)
    for i, x in enumerate(lan_x):
        kit.rj45_socket(m, b, i + 2, x, port_z, front, tab_up=False)
        b.text(str(i + 1), 0.0054, (x, front - 0.0003, foot + 0.0245), "PrintLight", bold=True)
    # The internet socket has a blue surround, so nobody plugs the house into it.
    rim = 0.0021
    for dz in (-1, 1):
        b.box((JACK_W + 2 * rim, 0.0008, rim), (wan_x, front - 0.0002, port_z + dz * (JACK_H / 2 + rim / 2)), "ConnBlue",
              bevel=0.0003)
    for dx in (-1, 1):
        b.box((rim, 0.0008, JACK_H), (wan_x + dx * (JACK_W / 2 + rim / 2), front - 0.0002, port_z), "ConnBlue", bevel=0.0003)
    b.text("INTERNET", 0.0046, (wan_x, front - 0.0003, foot + 0.0262), "PrintLight", bold=True)
    mid = (lan_x[0] + lan_x[-1]) / 2
    b.box((lan_x[-1] - lan_x[0] + 0.011, 0.0002, 0.0005), (mid, front - 0.0002, foot + 0.0292), "PrintLight", bevel=0.0)
    b.text("LAN", 0.0026, (lan_x[0] - 0.0115, front - 0.0003, foot + 0.0240), "PrintLight")

    # Power and reset, at the end away from the sockets.
    jack_x, jack_z = -0.083, foot + 0.0125
    b.cyl(0.0052, 0.0006, (jack_x, front + 0.0001, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.cyl(0.0044, 0.016, (jack_x, front - 0.0002, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (jack_x, front - 0.0160, jack_z), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jack_x, front - 0.0255, jack_z))
    b.text("12V DC", 0.0026, (jack_x, front - 0.0003, foot + 0.0240), "PrintLight")
    b.cyl(0.0013, 0.0003, (-0.0635, front - 0.00005, foot + 0.0105), "PortCavity", rot=(90, 0, 0), segs=8)
    b.text("RESET", 0.0021, (-0.0635, front - 0.0003, foot + 0.0160), "PrintLight")

    # The type label. The model name is written by the game at Label_Model.
    lx, lz = 0.0780, foot + 0.0158
    b.box((0.036, 0.0002, 0.021), (lx, front - 0.0001, lz), "SilverPlastic", rot=(0, 1.4, 0), bevel=0.0)
    b.text("tallnet", 0.0037, (lx - 0.0155, front - 0.0003, lz + 0.0058), "PrintDark", rot=(0, 1.4, 0), align="LEFT", bold=True)
    m.marker("Label_Model", (lx + 0.0090, front - 0.0005, lz + 0.0054), rot=(0, 1.4, 0))
    b.text("12V DC  1,0A", 0.0019, (lx - 0.0155, front - 0.0003, lz - 0.0006), "PrintDark", rot=(0, 1.4, 0), align="LEFT")
    b.text("S/N T5 0801 3312", 0.0016, (lx - 0.0155, front - 0.0003, lz - 0.0036), "PrintDark", rot=(0, 1.4, 0), align="LEFT")
    marks.barcode(b, lx - 0.0155, lz - 0.0072, 0.0030, "PrintDark", front - 0.0003, seed=9, bars=18, unit=0.00035)

    # The other long side: a glossy strip with the lights, and the wordmark.
    b.xform = TURNED
    b.box((0.118, 0.0008, 0.0096), (-0.022, front - 0.0002, foot + 0.0190), "ScreenBezel", bevel=0.0004)
    lights = (("Led_Power", -0.068, "PWR"), ("Front_Wan", -0.046, "INTERNET"), ("Front_1", -0.018, "1"),
              ("Front_2", -0.004, "2"), ("Front_3", 0.010, "3"), ("Front_4", 0.024, "4"))
    for name, x, label in lights:
        led = m.part(name, weighted=False)
        led.xform = TURNED
        led.box((0.0046, 0.0012, 0.0020), (x, front - 0.0008, foot + 0.0190), "LedOff", bevel=0.0)
        b.text(label, 0.0022, (x, front - 0.0003, foot + 0.0105), "PrintLight")
    b.text("tallnet", 0.0078, (0.070, front - 0.0003, foot + 0.0195), "PrintLight", bold=True)
    b.text("BROADBAND ROUTER", 0.0019, (0.070, front - 0.0003, foot + 0.0105), "PrintLight")
    b.xform = HOME

    # Lid: two fields of slots, cut by someone who stopped where the board ends, and the
    # wordmark pressed in so it reads from the side with the lights.
    for i in range(11):
        b.box((0.0017, 0.034, 0.0003), (-0.074 + i * 0.0052, 0.012, top), "PortCavity", bevel=0.0)
    for i in range(7):
        b.box((0.0017, 0.022, 0.0003), (0.046 + i * 0.0052, 0.018, top), "PortCavity", bevel=0.0)
    b.text("tallnet", 0.0110, (0.058, 0.044, top + 0.0002), "PrintLight", rot=(-90, 0, 180), bold=True)
    m.export(os.path.join(OUT, "router5.glb"))


# ---------------------------------------------------------------------- switch 8
def switch8():
    m = kit.Model("Switch8")
    b = m.root
    w, d, h = 0.160, 0.100, 0.0265
    foot = 0.002
    front = -d / 2
    fascia = 0.012
    steel = "RackSteelNew"
    port_z = foot + 0.0105
    xs = [-0.0335 + i * 0.0142 for i in range(8)]
    edge = JACK_W / 2 + 0.0025

    b.box((w, d - fascia, h), (0, fascia / 2, foot + h / 2), steel, bevel=0.0008)
    for x, y in ((-0.066, -0.034), (0.067, -0.035), (-0.065, 0.037), (0.066, 0.036)):
        b.cyl(0.005, foot + 0.0004, (x, y, 0), "RubberBlack", segs=10)
    lo_x, hi_x = xs[0] - edge, xs[-1] + edge
    for lo, hi in ((-w / 2, lo_x), (hi_x, w / 2)):
        b.box((hi - lo, fascia, h), ((lo + hi) / 2, front + fascia / 2, foot + h / 2), steel, bevel=0.0)
    kit.socket_frame(b, xs, [port_z], front, steel, lo_x, hi_x, foot, foot + h, fascia)
    for i, x in enumerate(xs):
        kit.rj45_socket(m, b, i + 1, x, port_z, front, tab_up=False)
        b.text(str(i + 1), 0.0046, (x, front - 0.0003, foot + 0.0220), "PrintLight", bold=True)

    b.text("tallnet", 0.0056, (-0.0610, front - 0.0003, foot + 0.0190), "PrintLight", bold=True)
    b.text("S8", 0.0044, (-0.0720, front - 0.0003, foot + 0.0115), "PrintLight")
    b.text("10/100", 0.0024, (-0.0585, front - 0.0003, foot + 0.0115), "PrintLight")
    b.text("PWR", 0.0020, (-0.0600, front - 0.0003, foot + 0.0050), "PrintLight")
    power = m.part("Led_Power", weighted=False)
    power.box((0.0040, 0.002, 0.0020), (-0.0715, front - 0.0004, foot + 0.0050), "LedOff", bevel=0.0)

    # Slots in both ends, and the fold of the lid showing along the top edge.
    for side in (-1, 1):
        for i in range(6):
            b.box((0.0003, 0.0022, 0.012), (side * (w / 2 + 0.00005), -0.010 + i * 0.0058, foot + h / 2 + 0.001),
                  "PortCavity", bevel=0.0)
    b.box((w + 0.0006, d - fascia - 0.004, 0.0006), (0, fascia / 2, foot + h - 0.0052), "PortCavity", bevel=0.0)

    # Rear: power in, and the rating print.
    b.xform = TURNED
    jx, jz = -0.052, foot + 0.0125
    b.cyl(0.0050, 0.0006, (jx, front + 0.0001, jz), "BlackPlastic", rot=(90, 0, 0), segs=14)
    b.cyl(0.0042, 0.015, (jx, front - 0.0002, jz), "BlackPlastic", rot=(90, 0, 0), segs=10, bevel=0.0008)
    b.cyl(0.0026, 0.009, (jx, front - 0.0150, jz), "BlackPlastic", rot=(90, 0, 0), segs=8)
    m.marker("Cable_Power", (jx, front - 0.0235, jz), xform=TURNED)
    b.text("7.5V DC  1A", 0.0024, (jx + 0.022, front - 0.0003, jz), "PrintLight", align="LEFT")
    b.text("tallnet S8   S/N T8 0712 0496", 0.0019, (0.030, front - 0.0003, foot + 0.0070), "PrintLight")
    b.xform = HOME
    m.export(os.path.join(OUT, "switch8.glb"))


# ---------------------------------------------------------------- power adapters
def power_adapter(variant):
    m = kit.Model("PowerAdapter")
    b = m.root
    if variant == "a":
        # A transformer: heavy, square, hangs a little out of the socket.
        w, d, h, mat, drop = 0.047, 0.041, 0.066, "BlackPlastic", -0.011
        b.cyl(0.0176, 0.005, (0, -0.0002, 0), mat, rot=(90, 0, 0), segs=20)
        b.box((w, d, h), (0, -0.005 - d / 2, drop), mat, bevel=0.005, segs=2)
        b.box((0.034, 0.0002, 0.026), (0.0008, -0.005 - d - 0.0001, drop + 0.008), "StickerWhite", rot=(0, -1.5, 0), bevel=0.0)
        b.text("12V DC  1,0A", 0.0031, (0.0008, -0.005 - d - 0.0003, drop + 0.0135), "PrintDark", rot=(0, -1.5, 0))
        b.text("230V~ 50Hz", 0.0026, (0.0008, -0.005 - d - 0.0003, drop + 0.0080), "PrintDark", rot=(0, -1.5, 0))
        marks.barcode(b, -0.0115, drop + 0.0010, 0.0045, "PrintDark", -0.005 - d - 0.0003, seed=2, bars=13)
        out = (0.011, -0.005 - d / 2, drop - h / 2)
    else:
        w, d, h, mat, drop = 0.036, 0.027, 0.058, "AdapterGrey", -0.006
        b.cyl(0.0176, 0.004, (0, -0.0002, 0), mat, rot=(90, 0, 0), segs=20)
        b.box((w, d, h), (0, -0.004 - d / 2, drop), mat, bevel=0.006, segs=2)
        b.box((0.026, 0.0002, 0.018), (-0.0005, -0.004 - d - 0.0001, drop - 0.004), "SilverPlastic", rot=(0, 2.0, 0), bevel=0.0)
        b.text("12V DC  0,5A", 0.0024, (-0.0005, -0.004 - d - 0.0003, drop - 0.0015), "PrintDark", rot=(0, 2.0, 0))
        b.text("230V~ 50Hz", 0.0020, (-0.0005, -0.004 - d - 0.0003, drop - 0.0065), "PrintDark", rot=(0, 2.0, 0))
        out = (-0.006, -0.004 - d / 2, drop - h / 2)
    b.cyl(0.0040, 0.008, (out[0], out[1], out[2] - 0.0075), mat, segs=10)
    b.cyl(0.0026, 0.007, (out[0], out[1], out[2] - 0.0140), mat, segs=8)
    m.marker("Cable_Out", (out[0], out[1], out[2] - 0.0135))
    m.export(os.path.join(OUT, "power_adapter_%s.glb" % variant))


fibre_box()
router5()
switch8()
power_adapter("a")
power_adapter("b")
print("ONLINE_GEAR_DONE")
