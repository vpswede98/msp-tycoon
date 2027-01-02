"""What the packing room at Barometerboden is joined to the world with: the ADSL box over the skirting board, its telephone line and the
jack in the wall. See tools/blender/baro_kit.py and tools/godot/build_barometerboden.gd.

    blender -b --factory-startup --python tools/blender/make_baro_net.py

baro_router.glb     Tallnet A2, from 2005: 172 x 120 x 34 mm on a shelf of its own. The sockets face -Y: LINE is Port_01, for a telephone
                    plug, and LAN 1 to 4 are Port_02 to Port_05. Cable_Power is where the lead goes in.
baro_line_plug.glb  A telephone plug, narrower than a network plug. Its face is at the origin and it stands out toward -Y.
baro_net_shelf.glb  The bit of floorboard it stands on, over the skirting: 230 x 132 mm, its top at the origin, against the wall at y = 0.
baro_tele_jack.glb  The old Swedish jack with its big plug in it. Cable_Line is where the line leaves the plug.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import baro_kit as bk  # noqa: E402
import kit  # noqa: E402
from baro_kit import extrude, save, words, write  # noqa: E402

FRONT = (90, 0, 0)
kit.MATERIALS.setdefault("BaroLedGreen", ("#6BD37E", 0.0, 0.4, 2.2, 1.0))
bk.COLOURS.update({"BoxGrey": ("#B4B1A4", bk.SATIN), "BoxLid": ("#4A5557", bk.SATIN), "JackWhite": ("#CDC7B4", bk.GLOSS), "JackEdge": ("#B9B29C", bk.GLOSS), "PlugGrey": ("#8F8D84", bk.SATIN), "PlugClear": ("#A9AEAC", bk.GLOSS)})


def baro_router():
    m = kit.Model("BaroRouter")
    b = m.root
    front, back, foot, h, fascia = -0.060, 0.060, 0.004, 0.026, 0.012
    lo, hi, line_x, lan_x = -0.086, 0.086, -0.036, (0.004, 0.0195, 0.035, 0.0505)
    pz = foot + 0.0125
    edge = 0.0117 / 2 + 0.0019
    b.box((hi - lo, back - front - fascia, h), (0, (front + fascia + back) / 2, foot + h / 2), "BoxGrey", bevel=0.003, segs=2)
    for x in (-0.070, 0.070):
        for y in (-0.044, 0.044):
            b.cyl(0.006, foot + 0.0005, (x, y, 0), "Rubber", segs=10)
    l0, l1, a0, a1 = line_x - edge, line_x + edge, lan_x[0] - edge, lan_x[-1] + edge
    for p, q in ((lo, l0), (l1, a0), (a1, hi)):
        b.box((q - p, fascia, h), ((p + q) / 2, front + fascia / 2, foot + h / 2), "BoxGrey", bevel=0.0)
    kit.socket_frame(b, [line_x], [pz], front, "BoxGrey", l0, l1, foot, foot + h, fascia)
    kit.socket_frame(b, list(lan_x), [pz], front, "BoxGrey", a0, a1, foot, foot + h, fascia)
    kit.rj45_socket(m, b, 1, line_x, pz, front, tab_up=False)
    for s in (-1, 1):       # a telephone plug is two millimetres narrower
        b.box((0.0011, 0.012, 0.0105), (line_x + s * 0.0053, front + 0.006, pz), "Black", bevel=0.0)
    y = front - 0.0003
    words(b, "LINE", 0.0044, (line_x, y, foot + 0.0225), "PrintDark", bold=True)
    for i, x in enumerate(lan_x):
        kit.rj45_socket(m, b, i + 2, x, pz, front, tab_up=False)
        words(b, "LAN %d" % (i + 1), 0.0042, (x, y, foot + 0.0225), "PrintDark", bold=True)
    b.cyl(0.0052, 0.0006, (-0.068, front + 0.0001, pz), "Black", rot=FRONT, segs=12)
    b.cyl(0.0044, 0.016, (-0.068, front - 0.0002, pz), "Black", rot=FRONT, segs=10, bevel=0.0008)
    b.cyl(0.0027, 0.010, (-0.068, front - 0.0160, pz), "Black", rot=FRONT, segs=8)
    m.marker("Cable_Power", (-0.068, front - 0.0255, pz))
    words(b, "12V", 0.0034, (-0.068, y, foot + 0.0225), "PrintDark")
    # The lid: a curved roof in dark grey-green, with slits, and his own words on tape.
    roof = [(-0.089, 0.0), (0.089, 0.0), (0.089, 0.0030), (0.060, 0.0062), (0.020, 0.0076), (-0.020, 0.0076), (-0.060, 0.0062), (-0.089, 0.0030)]
    extrude(b, roof, front - 0.002, back + 0.002, "BoxLid", loc=(0, 0, foot + h))
    top = foot + h + 0.0078
    for i in range(8):
        b.box((0.0024, 0.034, 0.0003), (-0.004 + 0.0062 * i - 0.012, 0.026, top - 0.0003 - 0.00002 * i), "Dark", bevel=0.0)
    words(b, "tallnet", 0.0110, (-0.046, 0.026, top - 0.0004), "Label", rot=(-90, 0, 0), bold=True)
    b.box((0.112, 0.018, 0.0004), (0.008, -0.030, top + 0.0002), "Label", rot=(0, 0, 1.6), bevel=0.0)
    write(b, "RÖR EJ. S.L.", 0.0098, (0.008, -0.034, top + 0.0006), "PenBlue", rot=(-90, 0, 1.6), wide=0.13)
    # Four lamps in the front, over nothing.
    for x, name in ((0.068, "Led_Power"), (0.075, "Front_Line")):
        led = m.part(name, weighted=False)
        led.box((0.0036, 0.0012, 0.0024), (x, front - 0.0006, foot + 0.0190), "BaroLedGreen", bevel=0.0)
    words(b, "PWR DSL", 0.0024, (0.0715, y, foot + 0.0140), "PrintDark")
    save(m, "baro_router")


def baro_line_plug():
    m = kit.Model("BaroLinePlug")
    b = m.root
    b.box((0.0094, 0.0200, 0.0066), (0, 0.0010, 0), "PlugClear", bevel=0.0008)
    b.box((0.0034, 0.0150, 0.0010), (0, -0.0040, -0.0044), "PlugClear", rot=(9, 0, 0), bevel=0.0)
    b.box((0.0050, 0.0080, 0.0026), (0, -0.0115, 0), "PlugGrey", bevel=0.0006)
    m.marker("Cable_Out", (0, -0.0150, 0))
    save(m, "baro_line_plug")


def baro_net_shelf():
    """A left-over piece of floorboard on two iron angles. The groove is still in its edge."""
    m = kit.Model("BaroNetShelf")
    b = m.root
    b.box((0.230, 0.110, 0.018), (0, -0.077, -0.009), "PineOld", bevel=0.0025, segs=2)
    b.box((0.230, 0.0010, 0.0050), (0, -0.1322, -0.010), "Dark", bevel=0.0)
    for x, turn in ((-0.078, 0.8), (0.082, -1.2)):
        b.box((0.016, 0.084, 0.0024), (x, -0.066, -0.0192), "Iron", rot=(0, 0, turn), bevel=0.0006)
        b.box((0.016, 0.0024, 0.070), (x, -0.0232, -0.053), "Iron", rot=(0, turn, 0), bevel=0.0006)
        for z in (-0.036, -0.070):
            b.cyl(0.0032, 0.0014, (x, -0.0244, z), "SteelDark", rot=FRONT, segs=8)
    save(m, "baro_net_shelf")


def baro_tele_jack():
    m = kit.Model("BaroTeleJack")
    b = m.root
    b.box((0.066, 0.004, 0.066), (0, -0.002, 0), "JackEdge", bevel=0.0015)
    b.box((0.060, 0.020, 0.060), (0, -0.013, 0), "JackWhite", bevel=0.005, segs=3)
    for z in (-0.023, 0.023):
        b.cyl(0.0032, 0.0016, (0, -0.0228, z), "SteelDark", rot=FRONT, segs=12)
    # The plug is as big as a matchbox: four flat legs and one that says which way round.
    b.box((0.041, 0.024, 0.030), (0.001, -0.035, 0.001), "PlugGrey", rot=(0, 1.5, 0), bevel=0.003, segs=2)
    b.box((0.036, 0.0012, 0.0040), (0.001, -0.0474, 0.007), "Black", rot=(0, 1.5, 0), bevel=0.0)
    b.cyl(0.0042, 0.012, (0.001, -0.036, -0.0255), "PlugGrey", segs=10)
    m.marker("Cable_Line", (0.001, -0.036, -0.0260), (90, 0, 0))
    save(m, "baro_tele_jack")


bk.run([baro_router, baro_line_plug, baro_net_shelf, baro_tele_jack])
