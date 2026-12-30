"""Small things the player handles. Exports rj45_plug.glb, clipboard.glb, ping_marker.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_small_things.py

rj45_plug.glb  Object Rj45Plug. The origin is the centre of the tip that enters a socket.
               The plug runs toward -Y, out of a socket that faces -Y. Latch on +Z. The
               boot's material is CableBoot, so the game can colour it like its cable.
               Marker: Cable_Out, where the cable leaves the boot.
clipboard.glb  Objects Clipboard, Paper (A4 quad, UV 0..1, faces up, read from -Y).
               Origin at the bottom centre. Marker: Paper_Centre.
ping_marker.glb  A bent-wire tag holder for the bench. Objects PingMarker, Card (quad,
               UV 0..1, faces -Y). Origin at the base. Marker: Card_Centre.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.MATERIALS.update({
    "CableBoot": ("#8A8F93", 0.0, 0.6, 0.0, 1.0),
    "Hardboard": ("#6B4A2E", 0.0, 0.75, 0.0, 1.0),
    "Paper": ("#EFE8D6", 0.0, 0.85, 0.0, 1.0),
    "WireSteel": ("#7E8184", 0.9, 0.4, 0.0, 1.0),
})
OUT = kit.out_dir(sys.argv)

# ---- RJ45 plug ----
m = kit.Model("Rj45Plug")
plug = m.root
LENGTH, WIDTH, HEIGHT = 0.0215, 0.0116, 0.0080
plug.box((WIDTH, LENGTH, HEIGHT), (0, -LENGTH / 2, 0), "ClearPlastic", bevel=0.0006)
# Eight contacts on the side away from the latch.
for i in range(8):
    plug.box((0.0006, 0.0060, 0.0008), (-0.00357 + i * 0.00102, -0.0034, -HEIGHT / 2 + 0.0002), "Gold", bevel=0.0)
# Latch: rises from the tip toward the back.
plug.box((0.0060, 0.0030, 0.0012), (0, -0.0020, HEIGHT / 2 + 0.0004), "ClearPlastic", bevel=0.0002)
plug.box((0.0042, 0.0150, 0.0008), (0, -0.0105, HEIGHT / 2 + 0.0019), "ClearPlastic", rot=(9, 0, 0), bevel=0.0002)
# The cable's pairs seen through the plastic.
plug.box((0.0080, 0.0120, 0.0030), (0, -0.0140, 0.0002), "CableBoot", bevel=0.0008)
# Strain-relief boot: a square collar, then a taper down to the cable.
plug.box((WIDTH + 0.0010, 0.0070, HEIGHT + 0.0010), (0, -LENGTH - 0.0030, 0), "CableBoot", bevel=0.0012)
plug.box((0.0050, 0.0090, 0.0022), (0, -LENGTH - 0.0010, HEIGHT / 2 + 0.0026), "CableBoot", rot=(8, 0, 0), bevel=0.0008)
plug.lathe([(0.0050, 0.0), (0.0048, 0.004), (0.0034, 0.016), (0.0030, 0.019), (0, 0.019)], "CableBoot",
           loc=(0, -LENGTH - 0.0060, 0), rot=(90, 0, 0), segs=12)
m.marker("Cable_Out", (0, -LENGTH - 0.0250, 0))
m.export(os.path.join(OUT, "rj45_plug.glb"))

# ---- Clipboard ----
m = kit.Model("Clipboard")
board = m.root
BW, BL, BT = 0.229, 0.325, 0.003
board.box((BW, BL, BT), (0, 0, BT / 2), "Hardboard", bevel=0.0012)
# A few sheets under the top one, not squared up.
board.box((0.210, 0.297, 0.0006), (0.0015, -0.0105, BT + 0.0003), "StickerWhite", rot=(0, 0, 0.7), bevel=0.0)
board.box((0.210, 0.297, 0.0005), (-0.001, -0.0095, BT + 0.00085), "StickerWhite", rot=(0, 0, -0.4), bevel=0.0)
paper = m.part("Paper", weighted=False)
paper.quad(0.210, 0.297, (0, -0.010, BT + 0.0013), "Paper", rot=(-90, 0, 0))
m.marker("Paper_Centre", (0, -0.010, BT + 0.0013))
# Steel clip at the top edge: base plate, sprung jaw, lifting tab.
clip_y = BL / 2 - 0.016
board.box((0.105, 0.026, 0.0012), (0, clip_y, BT + 0.0006), "BareZinc", bevel=0.0004)
board.box((0.100, 0.030, 0.0012), (0, clip_y - 0.012, BT + 0.0062), "BareZinc", rot=(-14, 0, 0), bevel=0.0004)
board.cyl(0.0042, 0.104, (-0.052, clip_y + 0.004, BT + 0.0052), "BareZinc", rot=(0, 90, 0), segs=10)
board.box((0.030, 0.014, 0.0012), (0, clip_y + 0.014, BT + 0.0105), "BareZinc", rot=(24, 0, 0), bevel=0.0004)
for x in (-0.040, 0.040):
    board.cyl(0.0028, 0.0008, (x, clip_y + 0.006, BT + 0.0012), "ScrewZinc", segs=8)
# Hanging hole.
board.cyl(0.0035, 0.0003, (0, BL / 2 - 0.006, BT + 0.00005), "PortCavity", segs=10)
m.export(os.path.join(OUT, "clipboard.glb"))

# ---- Ping marker ----
m = kit.Model("PingMarker")
tag = m.root
tag.lathe([(0, 0), (0.019, 0), (0.020, 0.001), (0.020, 0.0035), (0.018, 0.005), (0, 0.005)], "WireSteel", segs=20)
tag.cyl(0.0011, 0.050, (0, 0, 0.004), "WireSteel", segs=6)
# The wire is bent into a flat coil that grips the card.
for dz, half in ((0.0, 0.007), (0.0035, 0.009), (0.0070, 0.007)):
    tag.cyl(0.0011, half * 2, (-half, 0.0008, 0.054 + dz), "WireSteel", rot=(0, 90, 0), segs=6)
tag.cyl(0.0011, 0.0070, (0.007, 0.0008, 0.054), "WireSteel", segs=6)
tag.cyl(0.0011, 0.0070, (-0.009, 0.0008, 0.0575), "WireSteel", segs=6)
CARD = 0.042
card_z = 0.052 + CARD / 2
tag.box((CARD, 0.0006, CARD), (0, 0, card_z), "Paper", rot=(0, 0, 0), bevel=0.0)
card = m.part("Card", weighted=False)
card.quad(CARD, CARD, (0, -0.0004, card_z), "Paper")
m.marker("Card_Centre", (0, -0.0004, card_z))
m.export(os.path.join(OUT, "ping_marker.glb"))
