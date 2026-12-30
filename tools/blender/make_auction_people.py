"""The people at the auction in Gävle, November 2008. Exports thirteen people and one sack truck.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_auction_people.py        (ONLY=auction_po before it: only that one)

auction_majvor.glb   Majvor Strand, the auctioneer, 64. A quilted waistcoat that a feed merchant gave away, rubber boots, a skirt. The hammer is the
                     leg of a chair, and she strikes it on a piece of the same chair in her other hand. What does not fit: the blouse with a bow.
auction_clerk.glb    Sits at a table, edge 0.27 in front of him and top at 0.72. A handball club's jacket. What does not fit: a tie, because
                     Majvor thinks that whoever takes people's money wears one. Chair (a folding one) and Pad are parts of their own.
auction_jacket.glb   The man in the blue jacket. The print on his back has been worn off and shows as paler cloth. Clogs. Keys on a strap (a part of its own).
                     What does not fit: two wristwatches on the arm he bids with, both from boxes he bought by the kilo.
auction_harbour.glb  Ann-Christine, tall, a waterproof with the zip down, a folding rule in the pocket, the catalogue folded lengthwise in the hand
                     she bids with. What does not fit: lipstick, put on without a mirror.
auction_po.glb       P-O, whose firm it was. The only one without a coat, and in his slippers: he has gone to work as he always does. A shirt that somebody
                     else has ironed, a pass on a string (Pass) and the mug (Mug).
auction_crowd_1..8   Three shapes, eight people: 1 to 3 a broad man, 4 to 6 a tall thin one, 7 and 8 a short one with wide hips.
auction_sack_truck.glb  The blue jacket's own. Origin on the floor between the wheels, handles towards +Y.

All face -Y, their left is +X, origin on the floor between the shoes, or under the middle of a seat 0.45 high. Built as make_people_2.py builds the others,
with the same parts and markers. The crowd have only their right arm in parts of its own: the left one belongs to Torso. More markers: HammerHead, BlockTop,
PenTip, MugIn. Everybody is mostly seen as a dark shape against a row of windows, so what tells them apart is in the outline first.
"""
import builtins
import io
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# The other scripts build theirs and write materials when they are loaded. Only what they build with is wanted.
_export, _open = kit.Model.export, builtins.open
kit.Model.export = lambda self, path: None
builtins.open = lambda file, mode="r", *a, **k: io.StringIO() if "w" in mode else _open(file, mode, *a, **k)
try:
    import make_people_2  # noqa: E402
    from make_people_2 import CLOTH, HAIR, PLAIN, SKIN, WOOL, Face, Person, body_ring, cap_of_hair, chip, flap, hand, loft, lump, prism, shoe, side_quad, skull_at, slab, vee  # noqa: E402
    from make_applicants import SOLE, UPPER, head, wide  # noqa: E402
    from make_friend import at, on_quad, orient, outline, oval, ring  # noqa: E402
finally:
    kit.Model.export, builtins.open = _export, _open

STEEL = {"dust": 0.0, "metallic": 0.8}
RUBBER = {"dust": 0.15, "rough_var": 0.3}
WOOD = {"dust": 0.0, "speckle": 0.2, "rough_var": 0.3}
COLOURS = {
    # what several of them share
    "AuctionPaper": ("#D9D3C2", 0.9, PLAIN), "AuctionInk": ("#4A4742", 0.9, PLAIN), "AuctionSteel": ("#8C8D8A", 0.4, STEEL), "AuctionSticker": ("#D8C25C", 0.8, PLAIN),
    "AuctionStickerRed": ("#A5382C", 0.8, PLAIN), "AuctionShoe": ("#37302A", 0.7, RUBBER), "AuctionShoeBrown": ("#54402F", 0.7, RUBBER),
    "AuctionSkin": ("#C99C84", 0.63, SKIN), "AuctionSkinRed": ("#B98471", 0.63, SKIN), "AuctionLips": ("#99614F", 0.6, SKIN),
    "AuctionGrey": ("#98938A", 0.92, HAIR), "AuctionBrown": ("#4C3A2C", 0.9, HAIR),
    "MajvorSkin": ("#C08B72", 0.64, SKIN), "MajvorSkinRed": ("#AD7059", 0.64, SKIN), "MajvorLips": ("#91584C", 0.6, SKIN), "MajvorHair": ("#C6C2B7", 0.9, HAIR), "MajvorHairLow": ("#A9A498", 0.92, HAIR),
    "MajvorQuilt": ("#5F5B3B", 0.86, CLOTH), "MajvorQuiltDark": ("#46432B", 0.9, CLOTH), "MajvorPatch": ("#C3B68F", 0.8, PLAIN), "MajvorBlouse": ("#C4B4A8", 0.72, CLOTH),
    "MajvorBlouseDark": ("#A6968B", 0.76, CLOTH), "MajvorSkirt": ("#6B5C52", 0.96, WOOL), "MajvorTights": ("#3C3834", 0.92, CLOTH), "MajvorBoot": ("#35493B", 0.45, RUBBER),
    "MajvorBootSole": ("#8B846F", 0.8, RUBBER), "MajvorPearl": ("#DAD6CB", 0.25, PLAIN), "MajvorCord": ("#6E2F2B", 0.8, PLAIN), "MajvorWood": ("#5A3A26", 0.5, WOOD),
    "MajvorSawn": ("#C4A06C", 0.8, WOOD), "MajvorBlock": ("#6A4630", 0.55, WOOD),
    "ClerkSkin": ("#D6AE97", 0.62, SKIN), "ClerkSkinRed": ("#C88F79", 0.62, SKIN), "ClerkLips": ("#B07060", 0.6, SKIN), "ClerkHair": ("#7A4B2B", 0.9, HAIR), "ClerkHairDark": ("#633A20", 0.92, HAIR),
    "ClerkJacket": ("#2F4A40", 0.6, CLOTH), "ClerkJacketDark": ("#223830", 0.66, CLOTH), "ClerkStripe": ("#C5BCA2", 0.7, CLOTH), "ClerkShirt": ("#CCCAC0", 0.86, CLOTH), "ClerkTie": ("#6A2F2C", 0.7, CLOTH),
    "ClerkJeans": ("#47546A", 0.9, CLOTH), "ClerkJeansWorn": ("#6B7889", 0.92, CLOTH), "ClerkShoe": ("#A39C8B", 0.85, RUBBER), "ClerkPencil": ("#A4642F", 0.6, PLAIN),
    "JacketSkin": ("#C08870", 0.62, SKIN), "JacketSkinRed": ("#AE705B", 0.62, SKIN), "JacketLips": ("#955A4C", 0.6, SKIN), "JacketHair": ("#8D877C", 0.92, HAIR),
    "JacketBlue": ("#33577F", 0.92, CLOTH), "JacketBlueDark": ("#26425F", 0.93, CLOTH), "JacketGhost": ("#6284A6", 0.92, CLOTH), "JacketJumper": ("#7D7466", 0.97, WOOL),
    "JacketTrousers": ("#4C4840", 0.93, CLOTH), "JacketTrousersWorn": ("#6F695C", 0.94, CLOTH), "JacketClog": ("#2B2825", 0.6, RUBBER), "JacketClogWood": ("#A98A60", 0.75, WOOD),
    "JacketStrap": ("#7B4B2C", 0.75, PLAIN), "JacketGold": ("#A8894A", 0.35, STEEL), "JacketBrass": ("#9A7B3F", 0.45, STEEL),
    "HarbourSkin": ("#CB987C", 0.62, SKIN), "HarbourSkinRed": ("#BA7C64", 0.62, SKIN), "HarbourLips": ("#9A3D38", 0.45, SKIN), "HarbourHair": ("#A98F62", 0.92, HAIR), "HarbourHairDark": ("#84704D", 0.92, HAIR),
    "HarbourCoat": ("#B4602C", 0.55, CLOTH), "HarbourCoatDark": ("#8B4720", 0.6, CLOTH), "HarbourBand": ("#A9ABA5", 0.4, PLAIN), "HarbourJumper": ("#2C3645", 0.97, WOOL), "HarbourJumperPale": ("#465262", 0.97, WOOL),
    "HarbourTrousers": ("#383A3E", 0.92, CLOTH), "HarbourBoot": ("#3E4F57", 0.5, RUBBER), "HarbourBootSole": ("#C6C1B2", 0.8, RUBBER), "HarbourPatch": ("#2A2826", 0.8, PLAIN), "HarbourRule": ("#C39A5C", 0.7, WOOD),
    "PoSkin": ("#C9A08C", 0.64, SKIN), "PoSkinRed": ("#B5836F", 0.64, SKIN), "PoLips": ("#A06F60", 0.62, SKIN), "PoHair": ("#8E897F", 0.92, HAIR), "PoHairDark": ("#6E695F", 0.92, HAIR),
    "PoShirt": ("#AFBEC8", 0.84, CLOTH), "PoShirtCrease": ("#8397A5", 0.84, CLOTH), "PoTrousers": ("#5A544C", 0.92, CLOTH), "PoTrousersCrease": ("#736C61", 0.92, CLOTH), "PoBelt": ("#33261D", 0.6, PLAIN),
    "PoSlipper": ("#7A5644", 0.97, WOOL), "PoSlipperDark": ("#4E372C", 0.95, WOOL), "PoSock": ("#4B4F55", 0.95, WOOL), "PoString": ("#7A2F2C", 0.75, PLAIN), "PoPass": ("#D6D4CC", 0.35, PLAIN),
    "PoMug": ("#D9D5C9", 0.28, PLAIN), "PoMugPrint": ("#8C2F27", 0.4, PLAIN), "PoCoffee": ("#2A1A11", 0.2, PLAIN),
    # the crowd: coat, its darker second, trousers, hat
    "Crowd1Coat": ("#8B826E", 0.9, CLOTH), "Crowd1CoatDark": ("#6B6352", 0.92, CLOTH), "Crowd1Trousers": ("#3E3F42", 0.92, CLOTH), "Crowd1Hat": ("#5C4B3A", 0.96, WOOL),
    "Crowd2Coat": ("#35373C", 0.95, WOOL), "Crowd2CoatDark": ("#26282C", 0.95, WOOL), "Crowd2Trousers": ("#4A4640", 0.92, CLOTH), "Crowd2Scarf": ("#7E6A4C", 0.97, WOOL),
    "Crowd3Coat": ("#5A5044", 0.93, CLOTH), "Crowd3CoatDark": ("#433B32", 0.93, CLOTH), "Crowd3Trousers": ("#47525A", 0.93, CLOTH), "Crowd3Hat": ("#2F3B52", 0.93, CLOTH), "Crowd3Band": ("#A9ABA5", 0.45, PLAIN),
    "Crowd4Coat": ("#53563F", 0.93, CLOTH), "Crowd4CoatDark": ("#3F4230", 0.93, CLOTH), "Crowd4Trousers": ("#34383F", 0.92, CLOTH), "Crowd4Hat": ("#77797A", 0.95, CLOTH), "Crowd4Bag": ("#3F6062", 0.85, CLOTH), "Crowd4BagDark": ("#2D4647", 0.88, CLOTH),
    "Crowd5Coat": ("#647683", 0.85, CLOTH), "Crowd5CoatDark": ("#4B5A65", 0.88, CLOTH), "Crowd5Trousers": ("#575046", 0.93, CLOTH), "Crowd5Hat": ("#A08D5E", 0.97, WOOL), "Crowd5HatDark": ("#4B4236", 0.97, WOOL),
    "Crowd6Coat": ("#7C5B3E", 0.8, CLOTH), "Crowd6CoatDark": ("#5E432C", 0.85, CLOTH), "Crowd6Trousers": ("#3A3C44", 0.9, CLOTH), "Crowd6Shirt": ("#B9BDBB", 0.88, CLOTH),
    "Crowd7Coat": ("#6A3B3B", 0.7, CLOTH), "Crowd7CoatDark": ("#512B2C", 0.75, CLOTH), "Crowd7Trousers": ("#3B3A3C", 0.92, CLOTH), "Crowd7Pot": ("#A2694A", 0.85, PLAIN), "Crowd7Hair": ("#6B5C4C", 0.92, HAIR), "Crowd7Leaf": ("#41583A", 0.45, PLAIN), "Crowd7LeafPale": ("#5E7550", 0.5, PLAIN), "Crowd7Earth": ("#2E2620", 0.95, PLAIN),
    "Crowd8Coat": ("#9A7D55", 0.95, WOOL), "Crowd8CoatDark": ("#79603F", 0.95, WOOL), "Crowd8Trousers": ("#46403E", 0.92, CLOTH), "Crowd8Hat": ("#BDB49E", 0.98, WOOL), "Crowd8Hair": ("#5E3B2A", 0.92, HAIR), "Crowd8Bag": ("#3F3A36", 0.8, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
DARK = "PeopleDark"
UP = Vector((0, 0, 1))


def write_materials():
    make_people_2.PEOPLE = COLOURS
    make_people_2.write_materials()


# ---------------------------------------------------------------------------
# What more than one of them is put together from

def pull(rings, *moves):
    """An outline is written once and mirrored. Nobody is: each move is (ring, corner, x, y, z) for one corner that has gone its own way.
    Corners: 0 1 the front from their right, 2 3 4 their left, 5 6 the back, 7 8 9 their right."""
    for r, c, x, y, z in moves:
        rings[r][c] = rings[r][c] + Vector((x, y, z))
    return rings


def bodied(rows, *moves):
    return pull([body_ring(row[0], row[1], dy=row[2] if len(row) > 2 else 0.0, roll=row[3] if len(row) > 3 else 0.0) for row in rows], *moves)


def patch(part, rings, band, side, across, up, mat, lift=0.003):
    """A flat piece of another colour on one panel; `across` and `up` are from where to where on it, 0 to 1."""
    a, b, c, d = side_quad(rings, band, side)
    middle = sum(rings[band], Vector()) / len(rings[band])
    spots = []
    for u, v in ((across[0], up[0]), (across[1], up[0]), (across[1], up[1]), (across[0], up[1])):
        p = a.lerp(b, u).lerp(d.lerp(c, u), v)
        spots.append(p + Vector((p.x - middle.x, p.y - middle.y, 0)).normalized() * lift)
    part.poly(spots, mat)


def line_down(part, rings, bands, across, mat, side=0, lift=0.0035):
    for band in bands:
        patch(part, rings, band, side, across, (0.0, 1.0), mat, lift)


def collar_up(part, low, high, sides, mat, inside, thick=0.010):
    """A collar that stands: `low` and `high` are rings of the body, and only `sides` of them are there."""
    for s in sides:
        k = (s + 1) % len(low)
        a, b, c, d = low[s], low[k], high[k], high[s]
        middle = (low[0] + low[5]) / 2
        inn = lambda p: p + (Vector((middle.x, middle.y, p.z)) - p).normalized() * thick  # noqa: E731
        part.poly([a, b, c, d], mat)
        part.poly([inn(d), inn(c), inn(b), inn(a)], inside)
        part.poly([d, c, inn(c), inn(d)], mat)


def fringe(part, shape, sides, lines, mat, grow=1.02):
    """Hair, or what shows of it, that only goes some of the way round. `lines` is (lower, upper) for each corner from the first side to the last."""
    n = len(shape)
    points = []
    for k, (low, high) in zip(range(sides[0], sides[-1] + 2), lines):
        x, y = shape[k % n]
        points.append((Vector((x * grow * 0.93, y * grow * 0.93, low)), Vector((x * grow * 1.04, y * grow * 1.04, low + (high - low) * 0.60)), Vector((x * grow * 0.985, y * grow * 0.985, high))))
    for (a, m, b), (c, o, d) in zip(points[:-1], points[1:]):
        part.poly([a, c, o, m], mat)
        part.poly([m, o, d, b], mat)


def crown(part, fx, fy, mat):
    """The top of a head that has no hair and no hat to be the top of it."""
    top = wide((0.026, 0.046, (0.042, -0.032), (0.054, 0.010), (0.048, 0.048), 0.028, 0.062), fx, fy)
    loft(part, [ring(outline(*top), 0.100), ring(outline(*top), 0.115, grow=0.62, shift=(0.002, 0.006))], mat, (None, mat))


def sleeved(m, name, shoulder, elbow, wrist, fingers, back, thumb, curl, cloth, cuff, skin, red, size=1.0, big=1.0, plain=False):
    """An arm for one of the five. `plain`: the hand is mostly in a pocket or under something, and is only a block and a thumb."""
    sx = 1.0 if name == "L" else -1.0
    shoulder, elbow, wrist = Vector(shoulder), Vector(elbow), Vector(wrist)
    upper, fore, part = m.piece("UpperArm" + name, shoulder), m.piece("Forearm" + name, elbow), None
    along = (wrist - elbow).normalized()
    sleeve(upper, fore, shoulder, elbow, wrist - along * 0.030, sx, 0.068 * size, 0.057 * size, cloth, cuff)
    side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
    prism(fore, wrist - along * 0.056, wrist - along * 0.016, (0.0485 * size, 0.0465 * size), (0.0450 * size, 0.0435 * size), cuff, side=side, phase=0.5, caps=(cuff, DARK))
    prism(fore, wrist - along * 0.030, wrist + along * 0.004, (0.0260 * big, 0.0285 * big), (0.0240 * big, 0.0275 * big), skin, side=side, phase=0.5)
    part = m.piece("Hand" + name, wrist)
    if plain:
        return mitt(m, part, name, wrist, fingers, back, thumb, skin, big, curl[0] + curl[1] * 0.5)
    return hand(m, part, name, wrist, fingers, back, thumb, skin, wide=big, long=1.02 * big, thick=1.10 * big, curl=curl, knuckle=red)


def visor(part, y, z, half, long, mat, droop=0.012, off=0.0):
    """The peak of a cap: five corners, a little thick, bent down at the ends."""
    top = [Vector(p) for p in ((-half, y + 0.018, z - droop), (half, y + 0.018, z - droop), (half * 0.78 + off, y - long * 0.72, z - droop * 0.9), (off, y - long, z), (-half * 0.80 + off, y - long * 0.70, z - droop * 0.8))]
    loft(part, [[p - Vector((0, 0, 0.007)) for p in top], top], mat, (mat, mat))


def flat_shoe(part, x, y, yaw, mat, grow=1.0, half=0.046, toe=0.036):
    """What the crowd have on their feet: one shape with six corners from the side."""
    part.xform = Matrix.Translation((x, y, 0.0)) @ kit._matrix((0, 0, 0), (0, 0, yaw))
    side = [(0.074, 0.0), (0.066, 0.092), (-0.034, 0.094), (-0.120, 0.060), (-0.178, toe), (-0.184, 0.0)]
    loft(part, [[Vector((sx * half * (0.86 if i in (0, 1, 4, 5) else 1.0), py * grow, pz)) for i, (py, pz) in enumerate(side)] for sx in (-1, 1)], mat, (mat, mat))
    part.xform = Matrix.Identity(4)


def frame_of(wrist, fingers, back, thumb):
    fingers, back = Vector(fingers).normalized(), Vector(back)
    back = (back - fingers * back.dot(fingers)).normalized()
    across = back.cross(fingers)
    if across.dot(Vector(thumb)) < 0.0:
        across = -across
    return Matrix.Translation(wrist) @ Matrix((across, back, fingers)).transposed().to_4x4()


def mitt(m, part, name, wrist, fingers, back, thumb, skin, big=1.0, curl=30.0):
    """A crowd's hand: one block bent at the knuckles, and one for the thumb. Markers only for an arm that moves."""
    wrist = Vector(wrist)
    frame = frame_of(wrist, fingers, back, thumb)
    turn = Matrix.Rotation(kit.math.radians(curl), 4, "X")
    knuckles = frame @ Matrix.Translation((0, 0, 0.084 * big)) @ turn
    square = lambda f, w, h, z=0.0, slant=0.0: [f @ Vector((x * w * big, y * h * big, z * big + x * slant * big)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]  # noqa: E731
    loft(part, [square(frame, 0.024, 0.018, -0.034), square(frame, 0.041, 0.018, 0.050), square(knuckles, 0.041, 0.015, 0.0, 0.006), square(knuckles, 0.030, 0.009, 0.078, 0.010)], skin, (None, skin))
    prism(part, frame @ Vector((0.026 * big, -0.006, 0.026 * big)), frame @ Vector((0.058 * big, -0.020 * big, 0.084 * big)), (0.0140 * big, 0.0125 * big), (0.0100 * big, 0.0090 * big), skin, n=4, phase=0.5, caps=(None, skin))
    if name:
        m.marker("Fingers" + name, tuple(wrist + frame.to_3x3() @ Vector((0, 0, 0.1))))
        m.marker("Back" + name, tuple(wrist + frame.to_3x3() @ Vector((0, 0.1, 0))))
    return frame


def sleeve(upper, fore, shoulder, elbow, wrist, sign, top, low, mat, cuff, out=0.0, stripe=None):
    """An arm in cloth. `stripe` is ((facet above the elbow, facet below it), colour)."""
    shoulder, elbow, wrist = Vector(shoulder), Vector(elbow), Vector(wrist)
    pick = (lambda band, s: stripe[1] if s == stripe[0][0] else mat) if stripe else mat
    lower = (lambda band, s: stripe[1] if s == stripe[0][1] else mat) if stripe else mat
    down, away = (elbow - shoulder).normalized(), Vector((sign, 0.0, 0.0))
    rings = []
    # It begins inside the body and bends over the shoulder, and is closed: with the hand up there is still a shoulder
    for centre, way, r in ((shoulder - away * top * 0.80 + Vector((0, 0, top * 0.02)), away * 0.88 + down * 0.30, top * 0.76), (shoulder + down * top * 0.30 + away * 0.002, away * 0.22 + down * 0.95, top),
                           (elbow + down * low * 0.40, down, low * 0.84)):
        turn = orient(way, (0, 1, 0)).to_3x3()
        rings.append([centre + turn @ Vector((x, y, 0.0)) for x, y in oval(6, r, r * 0.95, 0.0)])
    loft(upper, rings, pick, (mat, mat))
    along = (wrist - elbow).normalized()
    side = (0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0)
    prism(fore, elbow, wrist - along * (0.020 - out), (low, low * 0.96), (low * 0.80, low * 0.76), lower, side=side, phase=0.5, extend=(low * 0.30, 0.0), caps=(mat, cuff))


def trousers(m, s, feet, size, cloth, worn, shoe_mat, sole_mat, foot=1.0):
    """As legs() in make_applicants.py, for those whose jacket does not hide where the legs begin, and with knees that are closed when they bend."""
    part = m.piece("Legs", (0, 0, 0))
    hips = wide((0.078, 0.128, (0.150, -0.086), (0.188, 0.006), (0.152, 0.108), 0.078, 0.146), size, size)
    loft(part, [body_ring(z * s, wide(hips, a, b)) for z, a, b in ((0.785, 0.66, 0.56), (0.858, 0.95, 0.80), (0.935, 1.0, 1.0))], cloth, (None, cloth))
    for name, sx, fx, fy, yaw in feet:
        hip, knee, ankle = Vector((sx * 0.084 * size, 0.006, 0.870 * s)), Vector((sx * 0.086 * size + 0.25 * (fx - sx * 0.09), fy * 0.6 - 0.018, 0.480 * s)), Vector((fx, fy + 0.014, 0.100))
        d = (ankle - knee).normalized()
        prism(part, hip, knee, (0.095 * size, 0.099 * size), (0.070 * size, 0.072 * size), cloth, extend=(0.020, 0.020), phase=0.5, caps=(None, cloth))
        prism(part, knee - d * 0.024, ankle + d * 0.012, (0.0655 * size, 0.0675 * size), (0.066 * size, 0.074 * size),
              lambda band, side: worn if side in (3, 4) else cloth, phase=0.5, caps=(cloth, DARK))
        if shoe_mat:
            shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, [(y * foot, z) for y, z in SOLE], [(y * foot, z) for y, z in UPPER], 0.044 * foot, shoe_mat, sole_mat, 0.0)
    return part


def sheet(part, frame, w, h, ink=True, thick=0.004):
    """Four stapled pages. X across, Z up, printed on -Y, and on the other side the front page: the name in a bar, a bad photograph and the date."""
    slab(part, frame @ kit._matrix((0, 0, 0), (0, 0, 0)), [(-h / 2, w / 2, thick / 2, 0, 0), (h / 2, w / 2, thick / 2, 0, 0)], "AuctionPaper", ("AuctionPaper", "AuctionPaper"))
    if ink:
        for x, z, a, b in ((-0.03 * w / 0.21, 0.36, 0.62, 0.05), (0.0, 0.10, 0.80, 0.16), (-0.02, -0.22, 0.74, 0.22)):
            part.poly([frame @ Vector((x + sx * a * w / 2, -thick / 2 - 0.0008, (z + sz * b / 2) * h)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "AuctionInk")
        for x, z, a, b, mat in ((0.0, 0.37, 0.86, 0.12, "AuctionInk"), (0.006, -0.02, 0.70, 0.40, "AuctionGrey"), (-0.016, -0.34, 0.50, 0.06, "AuctionInk")):
            part.poly([frame @ Vector((x + sx * a * w / 2, thick / 2 + 0.0008, (z + sz * b / 2) * h)) for sx, sz in ((1, -1), (-1, -1), (-1, 1), (1, 1))], mat)


def back_in_place(m):
    m.parts[-1].xform = Matrix.Identity(4)


# ---------------------------------------------------------------------------
# Majvor. A metre and a half and a bit, square, planted. Has sold cows in the rain, and a bankrupt's chairs are not worse.

def wellington(m, name, fx, fy, yaw, top):
    part = m.piece("Shoe" + name, (fx, fy, 0.0))
    shoe(part, fx, fy, yaw, [(y * 0.92, z) for y, z in SOLE], [(y * 0.92, z) for y, z in UPPER], 0.044, "MajvorBoot", "MajvorBootSole", 0.0)
    low, high = Vector((fx, fy + 0.012, 0.072)), Vector((fx * 0.94, fy + 0.010, top))
    prism(part, low, high, (0.043, 0.050), (0.058, 0.060), "MajvorBoot", phase=0.5)
    d = (high - low).normalized()
    prism(part, high - d * 0.020, high + d * 0.006, (0.061, 0.063), (0.061, 0.063), "MajvorBootSole", phase=0.5, caps=(None, DARK))


def majvor():
    m = Person("AuctionMajvor")
    part = m.piece("Legs", (0, 0, 0))
    skirt = bodied([
        (0.420, (0.092, 0.150, (0.166, -0.110), (0.204, 0.004), (0.166, 0.122), 0.090, 0.160), 0.004, 0.020),
        (0.660, (0.086, 0.138, (0.150, -0.098), (0.182, 0.004), (0.150, 0.108), 0.082, 0.140)),
        (0.850, (0.062, 0.102, (0.110, -0.070), (0.132, 0.002), (0.110, 0.078), 0.060, 0.102)),
    ], (0, 1, 0.006, -0.014, 0.0), (0, 7, -0.010, 0.012, -0.006), (0, 8, -0.008, 0.0, -0.010))
    loft(part, skirt, "MajvorSkirt", (DARK, None))
    for name, sx, fx, fy, yaw, top in (("L", 1.0, 0.104, -0.020, 13.0, 0.330), ("R", -1.0, -0.112, 0.016, -17.0, 0.322)):
        prism(part, (sx * 0.082, 0.004, 0.520), (fx * 0.95, fy + 0.010, 0.290), (0.050, 0.052), (0.042, 0.045), "MajvorTights", phase=0.5)
        wellington(m, name, fx, fy, yaw, top)

    torso = m.piece("Torso", (0.0, 0.004, 0.850))
    # The quilting is not drawn on: each roll of it stands out, and is in the outline
    rows = []
    quilt = ((0.728, 0.184, 0.140), (0.808, 0.180, 0.142), (0.888, 0.176, 0.143), (0.968, 0.176, 0.146), (1.048, 0.176, 0.142))
    for i, (z, side, deep) in enumerate(quilt):
        shape = lambda x, y: (0.086, y, (x * 0.84, -y * 0.72), (x, 0.004), (x * 0.83, y * 0.76), 0.080, y * 0.94)  # noqa: E731
        rows.append((z, shape(side, deep), 0.0, 0.012 if i == 0 else 0.0))
        if i < len(quilt) - 1:
            _, side_up, deep_up = quilt[i + 1]
            rows.append((z + 0.030, shape((side + side_up) / 2 + 0.017, (deep + deep_up) / 2 + 0.015), 0.0, 0.0))
    rows += [
        (1.150, (0.072, 0.124, (0.142, -0.082), (0.172, 0.008), (0.150, 0.100), 0.080, 0.128), 0.000, 0.0),
        (1.218, (0.052, 0.086, (0.104, -0.058), (0.134, 0.012), (0.120, 0.082), 0.068, 0.112), -0.004, 0.012),
        (1.254, (0.046, 0.072, (0.066, -0.050), (0.078, 0.010), (0.068, 0.062), 0.042, 0.082), -0.012, 0.0),
    ]
    tr = bodied(rows, (0, 9, -0.006, -0.008, -0.012), (1, 2, 0.006, -0.006, 0.0), (3, 8, -0.008, 0.0, 0.004), (5, 7, -0.004, 0.006, 0.0))
    loft(torso, tr, lambda band, s: "MajvorQuiltDark" if band in (0, 2, 4, 6) else "MajvorQuilt", (DARK, "MajvorBlouse"))
    line_down(torso, tr, range(0, 8), (0.46, 0.56), "MajvorQuiltDark")
    vee(torso, tr, [(10, 0.042), (9, 0.046), (8, 0.036), (8, 0.62)], "MajvorBlouse", lift=0.004)
    # the feed merchant's patch, and two pockets, the catalogue in one of them
    spot = on_quad(*side_quad(tr, 8, 1), 0.40, 0.30, spin=3.0)
    chip(torso, spot, 0.052, 0.034, 0.003, "MajvorPatch")
    chip(torso, spot @ Matrix.Translation((-0.002, 0, 0.004)), 0.034, 0.008, 0.004, "MajvorBoot")
    chip(torso, spot @ Matrix.Translation((0.004, 0, -0.008)), 0.024, 0.005, 0.004, "MajvorBoot")
    pocket = on_quad(*side_quad(tr, 2, 9), 0.52, 0.30, spin=-3.0)
    chip(torso, pocket @ kit._matrix((0.004, -0.010, 0.072), (0, 7, 0)), 0.080, 0.120, 0.006, "AuctionPaper")
    chip(torso, pocket, 0.104, 0.086, 0.016, "MajvorQuilt")
    # the bow: tied this morning in front of the mirror in the hall, one loop larger, one end longer
    for sx, w, dz in ((1.0, 0.026, 0.004), (-1.0, 0.021, -0.004)):
        slab(torso, kit._matrix((sx * 0.004, -0.094, 1.226 + dz), (0, sx * 96, sx * -14)), [(0.0, 0.009, 0.006, 0, 0), (0.030, w, 0.013, 0, 0), (0.062, w * 0.92, 0.010, 0, 0.002)], "MajvorBlouse", (None, "MajvorBlouseDark"))
    chip(torso, kit._matrix((0.002, -0.103, 1.227), (0, 0, 0)), 0.020, 0.022, 0.008, "MajvorBlouseDark")
    flap(torso, [(0.004, -0.104, 1.218), (0.024, -0.102, 1.214), (0.046, -0.143, 1.106), (0.020, -0.146, 1.092)], 0.005, "MajvorBlouse")
    flap(torso, [(-0.022, -0.102, 1.214), (-0.002, -0.104, 1.218), (-0.010, -0.139, 1.136), (-0.034, -0.137, 1.146)], 0.005, "MajvorBlouseDark")
    # reading glasses on a cord
    for sx in (1.0, -1.0):
        path = [Vector((sx * 0.056, -0.068, 1.262)), Vector((sx * 0.066, -0.126, 1.160)), Vector((sx * 0.040, -0.166, 1.066))]
        for a, b in zip(path[:-1], path[1:]):
            prism(torso, a, b, (0.0032, 0.0032), (0.0032, 0.0032), "MajvorCord", n=3, extend=(0.002, 0.002))
        glass = kit._matrix((sx * 0.027 - 0.003, -0.172, 1.052 - sx * 0.003), (4, sx * 5, 0))
        for size, out, mat in ((1.0, 0.0, "MajvorBoot"), (0.74, 0.0015, "PoPass")):
            torso.poly([glass @ Vector((x * size, -out, z * size)) for x, z in ((-0.018, -0.013), (0.018, -0.013), (0.024, 0.002), (0.019, 0.013), (-0.019, 0.013), (-0.024, 0.002))], mat)
    neck = Vector((0.0, -0.030, 1.302))
    prism(torso, (0, -0.012, 1.226), neck + Vector((0, -0.004, 0.030)), (0.052, 0.050), (0.049, 0.050), "MajvorSkinRed")

    # Left: a piece of the seat lies in the palm. Right: the leg, by its thin end, up
    f = sleeved(m, "L", (0.150, 0.008, 1.172), (0.262, -0.016, 0.974), (0.120, -0.178, 0.968), (-0.52, -0.84, 0.10), (0.02, -0.10, -1.0), (0.8, -0.5, 0), (4, 12),
            "MajvorBlouse", "MajvorBlouseDark", "MajvorSkin", "MajvorSkinRed", 0.98, 1.0, plain=True)
    part = m.parts[-1]
    block = f @ kit._matrix((0.0, -0.034, 0.074), (0, 8, 0))
    slab(part, block @ kit._matrix((0, 0, 0), (0, 0, 0)), [(-0.070, 0.050, 0.017, 0.004, 0), (0.066, 0.056, 0.017, -0.004, 0)], lambda band, s: "MajvorBlock" if s in (0, 2) else "MajvorSawn", ("MajvorSawn", "MajvorSawn"))
    m.marker("BlockTop", tuple(block @ Vector((0.0, -0.017, 0.004))))
    f = sleeved(m, "R", (-0.152, 0.008, 1.170), (-0.268, 0.012, 0.972), (-0.196, -0.180, 1.024), (0.10, -1.0, 0.16), (-1.0, -0.06, 0.05), (0, 0.2, 1), (74, 78),
            "MajvorBlouse", "MajvorBlouseDark", "MajvorSkin", "MajvorSkinRed", 0.98, 1.02)
    part = m.parts[-1]
    leg = f @ kit._matrix((0.0, -0.030, 0.078), (0, 90, 0))       # its Z goes out past the thumb
    part.xform = leg
    turned = [(-0.070, 0.010), (-0.052, 0.0125), (0.048, 0.0135), (0.066, 0.021), (0.080, 0.014), (0.098, 0.017)]
    loft(part, [[Vector((x, y, z)) for x, y in oval(6, r, r)] for z, r in turned], "MajvorWood", ("MajvorSawn", None))
    slab(part, Matrix.Identity(4), [(0.092, 0.018, 0.018, 0, 0), (0.104, 0.024, 0.024, 0, 0), (0.196, 0.024, 0.023, 0.001, 0)], "MajvorWood", ("MajvorWood", "MajvorSawn"))
    part.xform = Matrix.Identity(4)
    m.marker("HammerHead", tuple(leg @ Vector((0.0, 0.0, 0.156))))
    m.marker("HammerFace", tuple(leg @ Vector((0.024, 0.0, 0.156))))

    h, skull, face = head(m, neck, (-3.0, 2.0, 5.0), "MajvorSkin", "MajvorSkinRed", "MajvorLips", "MajvorHairLow", (1.03, 0.98), 1.06, 0.0070, (0.0390, -0.0560, 1.5))
    face.nose((0.000, 0.003, 0.012), (-0.002, 0.029, -0.026), (0.016, 0.0, -0.034), (-0.016, 0.0, -0.033), "MajvorSkin", "MajvorSkinRed")
    for sx in (1, -1):
        face.put(0.0270, 0.0060, sx * 0.0305, 0.0140, "MajvorSkin", spin=sx * -9, out=0.0045)           # lids, from looking into the sun over a paddock
        face.line(0.0026, 0.0240, sx * 0.0300, -0.0470, "MajvorSkinRed", spin=sx * 14, out=0.0024)
        face.line(0.0140, 0.0018, sx * 0.0490, 0.0040, "MajvorSkinRed", spin=sx * -16, out=0.0024)
        chip(h, kit._matrix((sx * 0.0845, 0.006, -0.034), (0, 0, sx * 80)), 0.010, 0.010, 0.006, "MajvorPearl")
    # White, thick, cut short by her sister and brushed back with water. One tuft in front has not listened
    cut = outline(0.040, 0.088, (0.068, -0.060), (0.082, 0.010), (0.076, 0.072), 0.044, 0.098)
    top = [ring(cut, 0.0, grow=1.05, shift=(0, 0.008)), ring(cut, 0.106, grow=0.90, shift=(0.004, 0.010), tilt=-0.08), ring(cut, 0.128, grow=0.50, shift=(0.012, 0.012), tilt=-0.02)]
    for i, z in enumerate((0.092, 0.086, 0.064, 0.044, 0.020, 0.004, 0.000, 0.014, 0.040, 0.072)):
        top[0][i].z = z
    pull(top, (0, 2, 0.006, 0.0, 0.0), (0, 3, 0.008, 0.0, 0.0), (0, 8, -0.004, 0.004, 0.010), (1, 1, 0.006, -0.006, 0.008), (1, 2, 0.006, 0.004, -0.004), (1, 9, 0.004, 0.006, -0.010), (1, 5, 0.004, 0.006, -0.004), (0, 6, 0.0, 0.008, -0.004))
    cap_of_hair(h, cut, (0.074, 0.062, 0.030, -0.010, -0.050, -0.066, -0.070, -0.052, -0.012, 0.040), top, lambda band, s: "MajvorHairLow" if (band == 0 and s in (2, 3, 4, 6, 8)) or (band, s) in ((1, 4), (1, 9)) else "MajvorHair", "MajvorHair")
    prism(h, (0.020, -0.070, 0.090), (0.046, -0.096, 0.128), (0.024, 0.014), (0.009, 0.006), "MajvorHair", n=4, phase=0.5, side=(1, 0, 0), caps=(None, "MajvorHair"))
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.086, 0.008)), (0, -0.17, 1.06), 1.560, "auction_majvor.glb")


# ---------------------------------------------------------------------------
# The clerk. Twenty-two, long, folded in behind a table that is too low for him. A head of hair that is seen before he is.

def clerk():
    m = Person("AuctionClerk")
    seat = m.piece("Seat", (0, 0, 0))
    hips = (0.078, 0.126, (0.140, -0.080), (0.168, 0.000), (0.138, 0.096), 0.068, 0.120)
    loft(seat, [body_ring(0.4485, hips, dy=0.004), body_ring(0.590, hips, dy=0.018)], "ClerkJeans")
    for sx, knee, ankle, yaw in ((1.0, (0.128, -0.470, 0.545), (0.150, -0.640, 0.100), 14.0), (-1.0, (-0.150, -0.455, 0.555), (-0.128, -0.290, 0.100), -10.0)):
        hip, knee, ankle = Vector((sx * 0.082, -0.005, 0.535)), Vector(knee), Vector(ankle)
        prism(seat, hip, knee, (0.078, 0.074), (0.062, 0.058), extend=(0.0, 0.022), blunt=(0.026, 0.70), mat=lambda band, s: "ClerkJeansWorn" if band == 1 and s in (0, 1, 2) else "ClerkJeans", caps=(None, "ClerkJeansWorn"))
        d = (ankle - knee).normalized()
        prism(seat, knee + Vector((0, 0.010, -0.008)), ankle + d * 0.014, (0.057, 0.057), (0.060, 0.066), "ClerkJeans", phase=0.5, caps=(None, DARK))
        shoe(seat, ankle.x, ankle.y - 0.012, yaw, [(y * 1.10, z) for y, z in SOLE], [(y * 1.10, z) for y, z in UPPER], 0.048, lambda band, s: "ClerkJacket" if s == 3 else "ClerkShoe", "ClerkShirt", 0.0)
    torso = m.piece("Torso", (0, 0.024, 0.540))
    tr = bodied([
        (0.500, (0.080, 0.128, (0.142, -0.084), (0.172, 0.000), (0.142, 0.100), 0.070, 0.124), 0.014),
        (0.555, (0.082, 0.134, (0.146, -0.088), (0.176, 0.000), (0.146, 0.102), 0.072, 0.126), 0.018),
        (0.715, (0.076, 0.118, (0.132, -0.080), (0.154, 0.000), (0.130, 0.092), 0.068, 0.116), 0.030),
        (0.860, (0.076, 0.118, (0.138, -0.078), (0.164, 0.002), (0.142, 0.096), 0.074, 0.122), 0.022, 0.015),
        (0.975, (0.064, 0.100, (0.138, -0.060), (0.178, 0.006), (0.150, 0.096), 0.080, 0.126), -0.002, 0.020),
        (1.042, (0.048, 0.074, (0.100, -0.046), (0.138, 0.010), (0.112, 0.078), 0.064, 0.106), -0.024, 0.020),
        (1.076, (0.040, 0.062, (0.060, -0.044), (0.072, 0.004), (0.062, 0.052), 0.038, 0.074), -0.038),
    ], (2, 2, 0.006, -0.010, 0.0), (3, 9, -0.008, 0.0, 0.0), (4, 8, -0.006, 0.0, -0.008), (1, 1, 0.0, -0.010, 0.004))
    loft(torso, tr, lambda band, s: "ClerkJacketDark" if band in (0, 5) else "ClerkJacket", (None, "ClerkJacketDark"))
    # the club's stripe across his shoulders, and what is left of its badge
    for side, across in ((5, (0.0, 1.0)), (4, (0.0, 1.0)), (6, (0.0, 1.0))):
        patch(torso, tr, 3, side, across, (0.42, 0.62), "ClerkStripe")
    chip(torso, on_quad(*side_quad(tr, 3, 1), 0.44, 0.40, spin=2.0), 0.040, 0.044, 0.003, "ClerkStripe")
    # zip half down, a white shirt, and a tie of the kind that hangs in a rubber band. It has slid
    vee(torso, tr, [(6, 0.036), (5, 0.046), (4, 0.052), (3, 0.034), (3, 0.62)], "ClerkShirt", lift=0.004)
    flap(torso, [(0.004, -0.102, 1.074), (0.046, -0.084, 1.084), (0.062, -0.098, 1.050), (0.036, -0.124, 1.012)], 0.006, "ClerkShirt")
    flap(torso, [(-0.006, -0.102, 1.074), (-0.048, -0.084, 1.084), (-0.066, -0.094, 1.054), (-0.040, -0.120, 1.024)], 0.006, "ClerkShirt")
    slab(torso, kit._matrix((0.004, -0.108, 1.046), (172, 4, 0)), [(-0.014, 0.015, 0.008, 0, 0), (0.012, 0.010, 0.007, 0, 0), (0.090, 0.018, 0.005, 0.0, -0.014), (0.232, 0.027, 0.005, 0.006, -0.010), (0.256, 0.004, 0.004, 0.006, -0.008)], "ClerkTie", ("ClerkTie", "ClerkTie"))
    collar_up(torso, pull([ring(outline(0.050, 0.070, (0.070, -0.052), (0.086, 0.006), (0.072, 0.062), 0.044, 0.088), 1.056, shift=(0, -0.034))], (0, 0, 0, 0, 0))[0],
              ring(outline(0.056, 0.074, (0.078, -0.054), (0.090, 0.004), (0.076, 0.064), 0.046, 0.090), 1.112, shift=(0, -0.044), tilt=0.10), range(1, 9), "ClerkJacketDark", "ClerkStripe")
    neck = Vector((0.002, -0.074, 1.156))
    prism(torso, (0, -0.040, 1.050), neck + Vector((0, -0.008, 0.028)), (0.045, 0.045), (0.043, 0.044), "ClerkSkin")

    shoulder, elbow, wrist = Vector((0.162, 0.004, 0.992)), Vector((0.268, -0.076, 0.782)), Vector((0.166, -0.322, 0.762))
    for name, sx in (("L", 1.0), ("R", -1.0)):
        if sx < 0:
            shoulder, elbow, wrist = Vector((-0.162, 0.004, 0.986)), Vector((-0.276, -0.070, 0.778)), Vector((-0.180, -0.306, 0.776))
        sleeve(m.piece("UpperArm" + name, shoulder), m.piece("Forearm" + name, elbow), shoulder, elbow, wrist, sx, 0.062, 0.050, "ClerkJacket", DARK, stripe=((1, 4) if sx > 0 else (1, 1), "ClerkStripe"))
        fore = m.parts[-1]
        along = (wrist - elbow).normalized()
        prism(fore, wrist - along * 0.046, wrist + along * 0.004, (0.028, 0.026), (0.024, 0.027), "ClerkSkin", side=(0, 0, 1), phase=0.5)
        part = m.piece("Hand" + name, wrist)
        if sx > 0:
            hand(m, part, "L", wrist, (-0.34, -1.0, -0.16), (0.10, -0.12, 1.0), (-1, 0, 0), "ClerkSkin", wide=0.96, long=1.10, thick=0.96, curl=(14.0, 16.0))
            continue
        f = hand(m, part, "R", wrist, (0.42, -1.0, -0.18), (-0.62, -0.16, 0.76), (0.5, 0, 1), "ClerkSkin", wide=0.96, long=1.02, thick=1.0, curl=(40.0, 56.0), spread=0.80, thumb_curl=14.0)
        point = Vector((-0.150, -0.440, 0.7330))
        fork = f @ Vector((0.046, 0.012, 0.044))
        d = (fork - point).normalized()
        prism(part, point + d * 0.012, point + d * 0.150, (0.0042, 0.0042), (0.0042, 0.0042), "JacketBlueDark", n=4)
        prism(part, point, point + d * 0.012, (0.0010, 0.0010), (0.0040, 0.0040), "AuctionSteel", n=4)
        m.marker("PenTip", tuple(point))

    h, skull, face = head(m, neck, (9.0, -3.0, -4.0), "ClerkSkin", "ClerkSkinRed", "ClerkLips", "ClerkHairDark", (0.95, 1.0), 0.90, 0.0090, (0.0340, -0.0600, 2.0))
    face.nose((0.001, 0.003, 0.020), (0.003, 0.030, -0.028), (0.013, 0.0, -0.035), (-0.013, 0.0, -0.035), "ClerkSkin", "ClerkSkinRed")
    for x, z in ((0.046, -0.040), (-0.040, -0.070), (0.020, -0.094)):       # not grown out of everything yet
        face.line(0.0048, 0.0044, x, z, "ClerkLips", spin=45, out=0.0024)
    cut = outline(0.040, 0.092, (0.072, -0.060), (0.088, 0.010), (0.082, 0.076), 0.048, 0.104)
    wavy = lambda grow, wave, dz, z, y: [Vector((px * (grow + (wave if i % 2 else -wave)), py * (grow + (wave if i % 2 else -wave)) + y, z + (dz if i % 2 else -dz))) for i, (px, py) in enumerate(cut)]  # noqa: E731
    cap_of_hair(h, cut, (0.062, 0.058, 0.024, -0.050, -0.086, -0.096, -0.092, -0.080, -0.044, 0.026),
                [wavy(1.30, 0.06, 0.010, 0.020, 0.014), wavy(1.42, -0.06, 0.012, 0.086, 0.010), wavy(1.12, 0.07, -0.008, 0.150, 0.006), wavy(0.52, -0.05, 0.006, 0.182, 0.004)],
                lambda band, s: "ClerkHairDark" if band == 0 or (band + s) % 5 == 0 else "ClerkHair", "ClerkHair")
    h.xform = skull
    for x, y, z, r, turn in ((-0.034, -0.096, 0.100, 0.044, 20), (0.046, -0.090, 0.108, 0.042, 95), (-0.118, 0.010, 0.036, 0.048, 60), (0.124, 0.024, 0.060, 0.046, 10), (0.060, 0.116, 0.020, 0.050, 130), (-0.066, 0.110, 0.066, 0.052, 75)):
        lump(h, kit._matrix((x, y, z), (turn * 0.5, turn, turn * 0.7)), r, "ClerkHair")
    prism(h, (-0.084, -0.090, -0.010), (-0.096, 0.050, 0.014), (0.0042, 0.0042), (0.0042, 0.0042), "ClerkPencil", n=4, caps=("AuctionInk", "AuctionStickerRed"))
    h.xform = Matrix.Identity(4)

    # what he writes on, and the chair the auctioneer's car has room for
    pad = m.part("Pad")
    pad.xform = kit._matrix((-0.128, -0.446, 0.7260), (0, 0, 9))
    pad.box((0.150, 0.210, 0.012), (0, 0, 0), "AuctionPaper", bevel=0.0)
    pad.box((0.152, 0.030, 0.0135), (0, -0.092, 0), "PoString", bevel=0.0)
    for y, w in ((-0.050, 0.100), (-0.026, 0.120), (0.0, 0.112), (0.026, 0.060)):
        pad.box((w, 0.0016, 0.0006), ((w - 0.126) / 2, y, 0.0062), "AuctionInk", bevel=0.0)
    chair = m.part("Chair")
    for sx in (-1, 1):
        chair.tube([(sx * 0.200, 0.250, 0.012), (sx * 0.200, 0.020, 0.420), (sx * 0.200, -0.180, 0.440)], 0.0110, "JacketTrousersWorn", segs=6, step=0.08, smooth=False)
        chair.tube([(sx * 0.180, -0.225, 0.012), (sx * 0.180, 0.190, 0.500), (sx * 0.180, 0.262, 0.800)], 0.0110, "JacketTrousersWorn", segs=6, step=0.08, smooth=False)
        for y in (0.250, -0.225):
            chair.box((0.030, 0.034, 0.022), (sx * (0.200 if y > 0 else 0.180), y, 0.011), DARK, bevel=0.002)
    chair.box((0.390, 0.370, 0.018), (0, -0.010, 0.4390), "MajvorBlock", rot=(-1.5, 0, 0), bevel=0.003)
    chair.box((0.374, 0.016, 0.130), (0, 0.246, 0.742), "MajvorBlock", rot=(-13.5, 0, 0), bevel=0.003)
    chair.box((0.374, 0.014, 0.022), (0, -0.196, 0.100), "JacketTrousersWorn", bevel=0.002)
    m.finish(at(skull, (0.0, -0.086, 0.008)), (0, -0.16, 0.90), 1.440, "auction_clerk.glb")


# ---------------------------------------------------------------------------
# The man in the blue jacket. As wide as a door with the jacket on, bald, no neck. One hand on his own sack truck, because it is always
# time to load.

def jacket():
    m = Person("AuctionJacket")
    trousers(m, 0.99, (("L", 1.0, 0.150, -0.022, 16.0), ("R", -1.0, -0.146, 0.018, -19.0)), 1.14, "JacketTrousers", "JacketTrousersWorn", "JacketClog", "JacketClogWood", 1.06)
    torso = m.piece("Torso", (0.0, 0.006, 0.945))
    tr = bodied([
        (0.822, (0.124, 0.186, (0.220, -0.134), (0.252, 0.002), (0.212, 0.142), 0.106, 0.184), 0.000, 0.014),
        (0.866, (0.124, 0.206, (0.222, -0.146), (0.250, 0.002), (0.212, 0.142), 0.106, 0.182), 0.000, 0.012),
        (1.040, (0.122, 0.232, (0.218, -0.156), (0.244, 0.004), (0.206, 0.136), 0.104, 0.170), 0.000, 0.0),
        (1.262, (0.108, 0.186, (0.206, -0.122), (0.240, 0.008), (0.206, 0.126), 0.102, 0.162), 0.006, 0.008),
        (1.380, (0.080, 0.128, (0.186, -0.086), (0.236, 0.010), (0.206, 0.120), 0.102, 0.162), 0.004, 0.010),
        (1.450, (0.062, 0.098, (0.138, -0.064), (0.186, 0.014), (0.166, 0.110), 0.090, 0.148), -0.002, 0.010),
        (1.488, (0.054, 0.084, (0.084, -0.058), (0.102, 0.010), (0.092, 0.080), 0.054, 0.108), -0.014),
    ], (0, 2, 0.014, -0.010, -0.010), (0, 9, 0.006, 0.004, 0.012), (1, 1, 0.012, -0.008, 0.0), (2, 0, -0.010, -0.006, -0.010), (3, 7, -0.010, 0.006, 0.0), (0, 6, -0.004, 0.012, 0.008))
    loft(torso, tr, lambda band, s: "JacketBlueDark" if band == 0 or (band == 5 and s not in (0, 5)) else "JacketBlue", (DARK, "JacketBlueDark"))
    # it is done up with one stud, over the belly: open above and below
    vee(torso, tr, [(6, 0.048), (5, 0.056), (4, 0.062), (3, 0.044), (3, 0.80)], "JacketJumper", lift=0.004)
    line_down(torso, tr, (1, 2), (0.44, 0.50), "JacketBlueDark")
    a, b, c, d = side_quad(tr, 0, 0)
    o = Vector((0, -0.004, 0))
    torso.poly([a.lerp(b, 0.30) + o, a.lerp(b, 0.66) + o, d.lerp(c, 0.47) + o], "JacketJumper")
    chip(torso, on_quad(*side_quad(tr, 2, 0), 0.47, 0.16), 0.016, 0.016, 0.005, "AuctionSteel")
    # The print on the back went in the wash, years ago. Where it was the cloth has not faded as much: some of a long word, some of a telephone number
    for band, across, up in ((3, (0.02, 0.17), (0.22, 0.66)), (3, (0.23, 0.33), (0.22, 0.66)), (3, (0.52, 0.68), (0.30, 0.66)), (3, (0.76, 0.98), (0.22, 0.58)),
                             (2, (0.10, 0.30), (0.80, 0.91)), (2, (0.36, 0.62), (0.80, 0.91)), (2, (0.80, 0.88), (0.82, 0.91))):
        patch(torso, tr, band, 5, across, up, "JacketGhost", 0.0025)
    patch(torso, tr, 3, 4, (0.30, 0.62), (0.22, 0.60), "JacketGhost", 0.0025)
    patch(torso, tr, 3, 6, (0.36, 0.80), (0.26, 0.66), "JacketGhost", 0.0025)
    # breast pockets: one with its flap torn off, one with the catalogue folded small
    spot = on_quad(*side_quad(tr, 3, 1), 0.42, 0.20, spin=-4.0)
    chip(torso, spot @ kit._matrix((0.006, 0, 0.052), (0, 8, 0)), 0.060, 0.070, 0.008, "AuctionPaper")
    chip(torso, spot, 0.092, 0.092, 0.010, "JacketBlueDark")
    chip(torso, on_quad(*side_quad(tr, 3, 9), 0.55, 0.22, spin=3.0), 0.092, 0.090, 0.006, "JacketBlueDark")
    for side, u, v in ((1, 0.60, 0.40), (9, 0.42, 0.36)):
        chip(torso, on_quad(*side_quad(tr, 1, side), u, v, spin=-6.0 if side == 1 else 5.0), 0.128, 0.120, 0.018 if side == 1 else 0.010, "JacketBlueDark")
    # the collar has turned up on one side by itself
    flap(torso, [(0.010, -0.100, 1.480), (0.070, -0.070, 1.500), (0.116, -0.088, 1.452), (0.074, -0.142, 1.396)], 0.009, "JacketBlueDark")
    flap(torso, [(-0.016, -0.100, 1.482), (-0.064, -0.082, 1.540), (-0.112, -0.040, 1.516), (-0.098, -0.110, 1.424)], 0.009, "JacketBlueDark")
    low = ring(outline(0.050, 0.080, (0.084, -0.056), (0.102, 0.010), (0.092, 0.080), 0.054, 0.108), 1.470, shift=(0, -0.012))
    collar_up(torso, low, ring(outline(0.054, 0.084, (0.090, -0.058), (0.106, 0.008), (0.094, 0.080), 0.056, 0.110), 1.528, shift=(0, -0.018), tilt=0.10), range(3, 8), "JacketBlueDark", "JacketBlue")
    neck = Vector((0.0, -0.046, 1.536))
    prism(torso, (0, -0.012, 1.450), neck + Vector((0, -0.004, 0.034)), (0.074, 0.072), (0.071, 0.072), "JacketSkinRed")

    # The left hand lies on the grip of the truck. The right one is the one that buys: two watches on it, both going
    sleeved(m, "L", (0.222, 0.012, 1.392), (0.398, 0.128, 1.188), (0.432, -0.112, 1.146), (0.02, -1.0, -0.20), (0.05, -0.16, 1.0), (-1, 0, 0), (26, 40), "JacketBlue", "JacketBlueDark", "JacketSkin", "JacketSkinRed", 1.26, 1.20, plain=True)
    shoulder, elbow, wrist = Vector((-0.222, 0.012, 1.386)), Vector((-0.330, 0.050, 1.108)), Vector((-0.318, -0.078, 0.862))
    sleeved(m, "R", shoulder, elbow, wrist, (0.10, -0.24, -1.0), (-1.0, -0.14, 0.0), (0, -1, 0), (26, 36), "JacketBlue", "JacketBlueDark", "JacketSkin", "JacketSkinRed", 1.26, 1.20)
    fore = m.parts[-2]
    along = (wrist - elbow).normalized()
    for back, mat, wide_ in ((0.016, "JacketGold", 0.0085), (-0.006, "AuctionSteel", 0.0110)):
        prism(fore, wrist - along * (back + wide_), wrist - along * (back - wide_), (0.0345, 0.0375), (0.0340, 0.0370), "JacketStrap" if mat == "JacketGold" else mat, side=(0, 1, 0), phase=0.5)
        spin = orient(along, (0, 1, 0)).to_3x3()
        face_at = wrist - along * back + spin @ Vector((0, 0.0345 * (1 if (spin @ Vector((0, 1, 0))).x < 0 else -1), 0))
        out = (face_at - (wrist - along * back)).normalized()
        dial = Matrix.Translation(face_at) @ orient(out, along)
        slab(fore, dial, [(-0.004, 0.015, 0.014, 0, 0), (0.006, 0.013, 0.012, 0, 0)], mat, (None, "PoPass"))

    # a strap from the belt with everything on it: eleven firms' keys, and he could not say which
    hook = Vector((0.222, -0.112, 0.838))
    prism(torso, hook + Vector((-0.004, 0.012, 0.060)), hook + Vector((0, 0, 0.010)), (0.0130, 0.0030), (0.0130, 0.0030), "JacketStrap", n=4, phase=0.5, side=(0.8, -0.6, 0))
    keys = m.piece("Keys", hook)
    prism(keys, hook + Vector((0, 0, 0.012)), hook + Vector((0.004, -0.004, -0.120)), (0.0130, 0.0030), (0.0125, 0.0030), "JacketStrap", n=4, phase=0.5, side=(0.8, -0.6, 0))
    prism(keys, hook + Vector((0.004, -0.004, -0.112)), hook + Vector((0.004, -0.004, -0.128)), (0.020, 0.005), (0.020, 0.005), "AuctionSteel", n=4, phase=0.5, side=(0.8, -0.6, 0), caps=("AuctionSteel", "AuctionSteel"))
    for turn, long, mat, twist in ((-34, 0.066, "JacketBrass", 10), (-16, 0.082, "AuctionSteel", 50), (3, 0.070, "JacketBrass", -20), (19, 0.090, "AuctionSteel", 28), (37, 0.062, "AuctionSteel", -40)):
        key = Matrix.Translation(hook + Vector((0.004, -0.004, -0.128))) @ kit._matrix((0, 0, 0), (180, turn, 40 + twist))
        for corners in (((-0.0105, 0.0), (0.0105, 0.0), (0.0095, 0.028), (-0.0095, 0.028)), ((-0.0042, 0.028), (0.0042, 0.028), (0.0040, long), (-0.0030, long - 0.004))):
            keys.poly([key @ Vector((x, 0, z)) for x, z in corners], mat)
            keys.poly([key @ Vector((x, 0, z)) for x, z in corners[::-1]], mat)

    h, skull, face = head(m, neck, (2.0, 2.0, 7.0), "JacketSkin", "JacketSkinRed", "JacketLips", "JacketHair", (1.13, 1.05), 1.14, 0.0078, (0.0380, -0.0610, 2.5))
    face.nose((0.001, 0.004, 0.012), (0.003, 0.034, -0.024), (0.021, 0.0, -0.034), (-0.020, 0.0, -0.035), "JacketSkinRed", "JacketSkinRed")
    for sx in (1, -1):
        # a moustache in two halves that were not cut on the same day
        slab(h, kit._matrix((sx * 0.004, face.front(-0.046) - 0.004, -0.0425), (8, sx * (112 if sx > 0 else 104), sx * -10)), [(0.0, 0.0095, 0.0110, 0, 0), (0.026, 0.0110, 0.0095, 0, 0), (0.046 if sx > 0 else 0.040, 0.0040, 0.0050, 0, 0)], "JacketHair", ("JacketHair", "JacketHair"))
        face.put(0.0260, 0.0055, sx * 0.0310, -0.0045, "JacketSkin", spin=sx * 8, out=0.0040)
    # a second chin, and the fold in the neck that is seen from behind
    slab(h, kit._matrix((0, -0.050, -0.096), (0, 0, 0)), [(-0.036, 0.036, 0.012, 0, 0.022), (-0.018, 0.058, 0.026, 0, 0.012), (0.008, 0.050, 0.020, 0, 0.004)], "JacketSkinRed", ("JacketSkinRed", None))
    slab(h, kit._matrix((0.002, 0.070, -0.074), (0, 0, 0)), [(-0.026, 0.050, 0.020, 0, 0), (-0.004, 0.062, 0.032, 0, 0), (0.018, 0.052, 0.022, 0, 0)], "JacketSkinRed", (None, "JacketSkinRed"))
    cut = outline(0.040 * 1.13, 0.088 * 1.05, (0.066 * 1.13, -0.060 * 1.05), (0.077 * 1.13, 0.010), (0.071 * 1.13, 0.070 * 1.05), 0.040 * 1.13, 0.092 * 1.05)
    h.xform = skull
    fringe(h, cut, range(3, 8), ((0.004, 0.030), (-0.052, 0.034), (-0.060, 0.030), (-0.060, 0.028), (-0.052, 0.036), (0.002, 0.028)), "JacketHair", 1.015)
    crown(h, 1.13, 1.05, "JacketSkin")
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.092, 0.008)), (0, -0.21, 1.24), 1.760, "auction_jacket.glb")


def sack_truck():
    """An object and not a person: true to size, with bevels. Green once, then grey, then somebody else's."""
    m = kit.Model("AuctionSackTruck")
    part = m.root
    frame, worn = "TruckPaint", "AuctionSteel"
    for sx in (-1, 1):
        part.tube([(sx * 0.165, -0.020, 0.035), (sx * 0.165, -0.020, 1.040), (sx * 0.168, 0.020, 1.098), (sx * 0.170, 0.150, 1.106)], 0.0135, frame, segs=6, step=0.30)
        part.tube([(sx * 0.170, 0.036, 1.1035), (sx * 0.170, 0.156, 1.1065)], 0.0165, "MajvorBoot" if sx > 0 else "PeopleDark", segs=6, step=0.30, ends=("PeopleDark", "PeopleDark"))
        part.box((0.012, 0.150, 0.060), (sx * 0.190, 0.040, 0.135), frame, bevel=0.002)
        part.cyl(0.130, 0.052, (sx * 0.232, 0.090, 0.130), "PeopleDark", rot=(0, 90, 0), segs=14, bevel=0.008)
        part.cyl(0.066, 0.058, (sx * 0.232, 0.090, 0.130), "TruckRim", rot=(0, 90, 0), segs=10, bevel=0.003)
        part.cyl(0.016, 0.076, (sx * 0.236, 0.090, 0.130), worn, rot=(0, 90, 0), segs=8)
    part.cyl(0.009, 0.42, (0, 0.090, 0.130), worn, rot=(0, 90, 0), segs=8)
    for z, bow in ((0.300, 0.018), (0.620, 0.020), (0.930, 0.016)):
        part.tube([(-0.165, -0.020, z), (0.0, -0.020 + bow, z - 0.004), (0.165, -0.020, z + 0.003)], 0.0095, frame, segs=5, step=0.12)
    part.box((0.030, 0.006, 0.980), (0.004, -0.010, 0.530), frame, bevel=0.001)
    # the plate has been bent up at one corner by something that weighed more than it said
    part.box((0.440, 0.215, 0.006), (0.0, -0.128, 0.010), worn, rot=(0.8, 0.6, 0), bevel=0.0015)
    part.box((0.440, 0.006, 0.120), (0.0, -0.024, 0.066), frame, bevel=0.0015)
    # a rubber cord wound round the top, and the tape on a crack in the weld
    part.tube([(-0.160, -0.040, 0.900), (-0.060, -0.044, 0.870), (0.070, -0.040, 0.885), (0.165, -0.040, 0.930), (0.176, 0.000, 0.925), (0.060, 0.006, 0.900), (-0.080, 0.004, 0.905), (-0.176, -0.010, 0.955), (-0.150, -0.042, 0.985)], 0.0055, "MajvorCord", segs=4, step=0.10)
    part.cyl(0.0165, 0.070, (-0.165, -0.020, 0.760), "AuctionPaper", segs=8, bevel=0.001)
    m.marker("Grip", (-0.170, 0.096, 1.105))
    m.export(os.path.join(make_people_2.OUT, "auction_sack_truck.glb"))


kit.MATERIALS["TruckPaint"] = ("#5E6A57", 0.0, 0.55, 0.0, 1.0)
kit.MATERIALS["TruckRim"] = ("#9B8C6A", 0.0, 0.6, 0.0, 1.0)
COLOURS["TruckPaint"] = ("#5E6A57", 0.55, {"dust": 0.3, "speckle": 0.35, "rough_var": 0.35})
COLOURS["TruckRim"] = ("#9B8C6A", 0.6, {"dust": 0.35, "speckle": 0.3, "rough_var": 0.3})


# ---------------------------------------------------------------------------
# Ann-Christine from the harbour. The tallest of those who bid, long jacket hanging open, hood on her back, hair that has been in the wind
# since the boat.

def harbour():
    m = Person("AuctionHarbour")
    s = 1.065
    trousers(m, s, (("L", 1.0, 0.112, -0.030, 10.0), ("R", -1.0, -0.094, 0.024, -8.0)), 0.97, "HarbourTrousers", "HarbourTrousers", "HarbourBoot", "HarbourBootSole", 1.02)
    patch_on = m.parts[-2]
    patch_on.xform = Matrix.Translation((0.112, -0.030, 0)) @ kit._matrix((0.006, -0.130, 0.0585), (26, 0, 14))
    patch_on.poly([(-0.020, -0.016, 0), (0.016, -0.018, 0), (0.021, 0.012, 0), (-0.012, 0.018, 0)], "HarbourPatch")       # mended for a bicycle
    patch_on.xform = Matrix.Identity(4)
    torso = m.piece("Torso", (0.0, 0.006, 1.000))
    tr = bodied([
        (0.780, (0.104, 0.154, (0.182, -0.128), (0.224, 0.002), (0.184, 0.132), 0.094, 0.170), 0.000, 0.016),
        (0.856, (0.100, 0.150, (0.174, -0.122), (0.212, 0.002), (0.176, 0.126), 0.090, 0.160), 0.000, 0.010),
        (0.900, (0.098, 0.146, (0.170, -0.118), (0.206, 0.002), (0.172, 0.122), 0.088, 0.156), 0.000, 0.008),
        (1.090, (0.090, 0.136, (0.156, -0.104), (0.184, 0.004), (0.156, 0.110), 0.080, 0.140), 0.002),
        (1.310, (0.088, 0.142, (0.160, -0.100), (0.190, 0.006), (0.164, 0.108), 0.084, 0.140), 0.002, -0.006),
        (1.424, (0.068, 0.110, (0.150, -0.074), (0.196, 0.010), (0.168, 0.102), 0.086, 0.138), 0.000, -0.014),
        (1.498, (0.050, 0.080, (0.108, -0.054), (0.148, 0.012), (0.130, 0.086), 0.070, 0.116), -0.004, -0.014),
        (1.532, (0.042, 0.066, (0.062, -0.048), (0.076, 0.010), (0.066, 0.060), 0.040, 0.082), -0.010),
    ], (0, 2, 0.030, -0.020, 0.0), (1, 2, 0.018, -0.012, 0.0), (0, 9, -0.010, -0.034, 0.010), (0, 4, 0.008, 0.012, -0.012), (0, 7, 0.0, 0.010, 0.010), (3, 8, -0.006, 0.0, 0.0))

    def cloth(band, side):
        if side == 0:
            return "HarbourTrousers" if band < 2 else "HarbourJumper"
        return "HarbourBand" if band == 1 else "HarbourCoatDark" if band >= 5 and side in (3, 4, 5, 6, 7) else "HarbourCoat"
    loft(torso, tr, cloth, (DARK, "HarbourJumper"))
    # the jumper's hem, and one row of white in it
    patch(torso, tr, 2, 0, (0.0, 1.0), (0.02, 0.24), "HarbourJumperPale")
    # The two edges, turned out. The zip has not been done up since October
    for corner, sx, out in ((1, 1.0, 0.040), (0, -1.0, 0.030)):
        rings = []
        for r, more in ((0, 1.25), (2, 1.1), (3, 0.9), (4, 0.8), (6, 0.45)):
            p = tr[r][corner]
            rings.append([p + Vector((sx * 0.030, 0.010, 0)), p + Vector((-sx * 0.006, -out * 0.35 * more, 0)), p + Vector((sx * 0.022 * more, -out * more, 0))])
        loft(torso, rings, lambda band, s: "HarbourCoatDark" if s == 0 else "HarbourCoat", ("HarbourCoatDark", None))
    # the harbour's name in small, and pockets that have carried shackles
    for x, z, w in ((0.004, 0.010, 0.052), (-0.006, -0.006, 0.032)):
        chip(torso, on_quad(*side_quad(tr, 4, 1), 0.52, 0.36, spin=-3.0) @ Matrix.Translation((x, 0, z)), w, 0.009, 0.002, "HarbourBand")
    pocket = on_quad(*side_quad(tr, 2, 1), 0.56, 0.22, spin=-5.0)
    slab(torso, pocket @ kit._matrix((-0.020, -0.012, 0.086), (0, -7, 0)), [(-0.110, 0.0170, 0.0085, 0, 0), (0.090, 0.0170, 0.0085, 0, 0)], "HarbourRule", (None, "HarbourRule"))
    for z in (0.045, 0.100):
        chip(torso, pocket @ kit._matrix((-0.020, -0.0205, z + 0.026), (0, -7, 0)), 0.034, 0.003, 0.0015, "AuctionInk")
    chip(torso, pocket, 0.120, 0.124, 0.022, "HarbourCoatDark")
    chip(torso, on_quad(*side_quad(tr, 2, 9), 0.46, 0.20, spin=4.0), 0.116, 0.124, 0.012, "HarbourCoatDark")
    # roll-neck, high collar, and the hood behind with last week's rain dried in it
    loft(torso, [ring(outline(0.034, 0.066, (0.056, -0.046), (0.066, 0.006), (0.058, 0.050), 0.036, 0.070), 1.506, shift=(0, -0.012)),
                 ring(outline(0.034, 0.064, (0.054, -0.046), (0.064, 0.004), (0.056, 0.048), 0.034, 0.066), 1.584, shift=(0, -0.020), tilt=0.10)], "HarbourJumper", (None, "HarbourJumper"))
    low = ring(outline(0.050, 0.068, (0.078, -0.054), (0.092, 0.010), (0.084, 0.076), 0.052, 0.096), 1.510, shift=(0, -0.006))
    high = ring(outline(0.070, 0.078, (0.096, -0.062), (0.106, 0.008), (0.092, 0.080), 0.054, 0.104), 1.590, shift=(0.004, -0.010), tilt=0.06, roll=-0.10)
    collar_up(torso, low, high, range(2, 9), "HarbourCoat", "HarbourCoatDark")
    hood = [[Vector(c) for c in ((-0.120, 0.080, 1.498), (0.124, 0.080, 1.490), (0.112, 0.176, 1.400), (0.010, 0.204, 1.338), (-0.098, 0.178, 1.404))],
            [Vector(c) for c in ((-0.110, 0.092, 1.566), (0.112, 0.094, 1.562), (0.108, 0.214, 1.480), (0.006, 0.244, 1.420), (-0.094, 0.210, 1.490))],
            [Vector(c) for c in ((-0.074, 0.106, 1.560), (0.074, 0.108, 1.556), (0.070, 0.178, 1.512), (0.004, 0.196, 1.484), (-0.060, 0.176, 1.516))]]
    loft(torso, hood, lambda band, s: "HarbourCoatDark" if band == 1 else "HarbourCoat", ("HarbourCoatDark", DARK))
    neck = Vector((0.0, -0.030, 1.606))
    prism(torso, (0, -0.014, 1.530), neck + Vector((0, -0.004, 0.030)), (0.047, 0.047), (0.045, 0.047), "HarbourSkin")

    # the left hand has found a pocket; the right one has the catalogue, folded lengthwise as on a wheelhouse chart table
    sleeved(m, "L", (0.176, 0.008, 1.442), (0.292, 0.088, 1.182), (0.226, -0.076, 0.984), (-0.10, -0.36, -1.0), (1.0, -0.30, 0.0), (0, -1, 0), (20, 20), "HarbourCoat", "HarbourCoatDark", "HarbourSkin", "HarbourSkinRed", 1.08, 0.98, plain=True)
    shoulder, elbow, wrist = Vector((-0.176, 0.008, 1.450)), Vector((-0.262, 0.040, 1.166)), Vector((-0.268, -0.078, 0.922))
    f = sleeved(m, "R", shoulder, elbow, wrist, (0.04, -0.22, -1.0), (-1.0, -0.10, 0.0), (0, -1, 0), (52, 62), "HarbourCoat", "HarbourCoatDark", "HarbourSkin", "HarbourSkinRed", 1.08, 1.0)
    fore = m.parts[-2]
    along = (wrist - elbow).normalized()
    prism(fore, elbow + along * 0.070, elbow + along * 0.108, (0.0580, 0.0560), (0.0560, 0.0540), "HarbourBand", side=(0, 0, 1) if abs(along.z) < 0.9 else (0, 1, 0), phase=0.5)
    sheet(m.parts[-1], f @ kit._matrix((0.004, -0.030, 0.150), (-4, 5, 0)), 0.105, 0.297, thick=0.010)

    h, skull, face = head(m, neck, (-1.0, 2.0, -6.0), "HarbourSkin", "HarbourSkinRed", "HarbourLips", "HarbourHairDark", (0.98, 1.02), 0.98, 0.0080, (0.0390, -0.0590, 3.0))
    face.line(0.0240, 0.0070, 0.005, -0.0645, "HarbourLips", spin=3.0, out=0.0030)           # a little outside, below
    face.nose((0.000, 0.004, 0.018), (0.002, 0.033, -0.026), (0.013, 0.0, -0.034), (-0.013, 0.0, -0.034), "HarbourSkin", "HarbourSkinRed")
    for sx in (1, -1):
        face.line(0.0150, 0.0018, sx * 0.0500, 0.0010, "HarbourSkinRed", spin=sx * -14, out=0.0024)
        face.line(0.0150, 0.0018, sx * 0.0490, 0.0080, "HarbourSkinRed", spin=sx * 10, out=0.0024)
    cut = outline(0.038, 0.092, (0.070, -0.060), (0.085, 0.010), (0.079, 0.074), 0.044, 0.102)
    hair = [ring(cut, 0.070, grow=1.07, shift=(-0.004, 0.004), tilt=0.06), ring(cut, 0.118, grow=0.88, shift=(-0.010, 0.010), tilt=0.10), ring(cut, 0.136, grow=0.46, shift=(-0.016, 0.014), tilt=0.10)]
    pull(hair, (0, 2, 0.010, -0.004, 0.012), (1, 0, -0.012, -0.012, 0.012), (1, 9, -0.010, -0.004, 0.006), (0, 7, -0.008, 0.008, 0.0))
    cap_of_hair(h, cut, (0.048, 0.064, 0.026, -0.012, -0.056, -0.076, -0.076, -0.060, -0.030, 0.012), hair, lambda band, s: "HarbourHairDark" if (band, s) in ((0, 4), (0, 6), (1, 3), (1, 8)) else "HarbourHair", "HarbourHair")
    # tied in the neck, short and stiff with salt; two strands that the wind has taken out
    prism(h, (0.004, 0.092, -0.026), (0.016, 0.142, -0.036), (0.030, 0.026), (0.024, 0.022), "HarbourCoatDark", n=5, side=(1, 0, 0))
    prism(h, (0.012, 0.128, -0.034), (0.034, 0.206, -0.084), (0.027, 0.024), (0.046, 0.026), "HarbourHair", n=5, side=(1, 0, 0), blunt=(0.030, 0.55), caps=(None, "HarbourHairDark"))
    prism(h, (0.066, -0.066, 0.040), (0.092, -0.058, -0.076), (0.011, 0.006), (0.005, 0.004), "HarbourHair", n=4, side=(1, 0, 0), caps=("HarbourHair", "HarbourHair"))
    prism(h, (-0.052, -0.080, 0.058), (-0.088, -0.074, -0.022), (0.013, 0.006), (0.004, 0.003), "HarbourHairDark", n=4, side=(1, 0, 0), caps=("HarbourHair", "HarbourHair"))
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.090, 0.008)), (0, -0.17, 1.30), 1.850, "auction_harbour.glb")


# ---------------------------------------------------------------------------
# P-O. The only one in the building who has hung his coat up. His back has given in between the shoulders, the head goes first.

def slipper(m, name, fx, fy, yaw):
    part = m.piece("Shoe" + name, (fx, fy, 0.0))
    shoe(part, fx, fy, yaw, [(0.082, 0.0), (0.084, 0.018), (-0.170, 0.020), (-0.188, 0.012), (-0.172, 0.0)], [(-0.012, 0.018), (-0.004, 0.086), (-0.052, 0.090), (-0.130, 0.066), (-0.176, 0.050), (-0.184, 0.018)],
         0.050, lambda band, s: "PoSlipperDark" if s == 1 else "PoSlipper", "PoSlipperDark", 0.0)
    part.xform = Matrix.Translation((fx, fy, 0)) @ kit._matrix((0, 0, 0), (0, 0, yaw))
    slab(part, Matrix.Identity(4), [(0.018, 0.034, 0.048, 0, 0.016), (0.080, 0.036, 0.046, 0, 0.012), (0.140, 0.038, 0.044, 0, 0.018)], "PoSock", (None, None))
    part.xform = Matrix.Identity(4)


def printed_round(part, words, size, centre, r, angle, mat):
    """Words round a mug, a letter at a time: each is flat and turned its own way. kit.text bends whole words, and cuts them into ten times as many pieces."""
    curve = kit.bpy.data.curves.new("measure", "FONT")
    curve.size = size
    obj = kit.bpy.data.objects.new("measure", curve)
    kit.bpy.context.scene.collection.objects.link(obj)

    def long(text):
        curve.body = "|" + text + "|"        # a space at the end has no width of its own
        kit.bpy.context.view_layer.update()
        return obj.dimensions.x
    empty, whole = long(""), long(words) - long("")
    steps, kit.TEXT_STEPS = kit.TEXT_STEPS, 2
    for k, letter in enumerate(words):
        middle = (long(words[:k]) + long(words[:k + 1])) / 2 - empty - whole / 2
        a = kit.math.radians(angle) + middle / r
        part.text(letter, size, tuple(centre + Vector((kit.math.cos(a) * r, kit.math.sin(a) * r, 0))), mat, rot=(0, 0, kit.math.degrees(a) + 90.0))
    kit.TEXT_STEPS = steps
    kit.bpy.data.objects.remove(obj)


def po():
    m = Person("AuctionPO")
    s = 1.0
    part = trousers(m, s, (("L", 1.0, 0.098, -0.034, 14.0), ("R", -1.0, -0.092, 0.014, -6.0)), 0.96, "PoTrousers", "PoTrousers", None, None)
    part.poly([(0.158, -0.074, 0.905), (0.186, -0.012, 0.905), (0.1835, -0.012, 0.885), (0.1555, -0.074, 0.885)], DARK)
    slipper(m, "L", 0.098, -0.034, 14.0)
    slipper(m, "R", -0.092, 0.014, -6.0)
    for sx, fx, fy in ((1.0, 0.098, -0.034), (-1.0, -0.092, 0.014)):        # the crease is hers too
        x, y = sx * 0.0826 + 0.25 * (fx - sx * 0.09), fy * 0.6 - 0.018
        part.poly([(sx * 0.080 - 0.004, -0.092, 0.800), (sx * 0.080 + 0.004, -0.092, 0.800), (x + 0.004, y - 0.0725, 0.480), (x - 0.004, y - 0.0725, 0.480)], "PoTrousersCrease")
        part.poly([(x - 0.004, y - 0.0725, 0.480), (x + 0.004, y - 0.0725, 0.480), (fx + 0.004, fy - 0.0625, 0.120), (fx - 0.004, fy - 0.0625, 0.120)][::-1], "PoTrousersCrease")
    torso = m.piece("Torso", (0.0, 0.006, 0.935))
    rows = [
        (0.898, (0.078, 0.128, (0.146, -0.088), (0.178, 0.004), (0.148, 0.106), 0.076, 0.140), 0.000),
        (0.934, (0.078, 0.128, (0.146, -0.088), (0.177, 0.004), (0.147, 0.106), 0.076, 0.140), 0.000),
        (0.968, (0.082, 0.156, (0.154, -0.106), (0.182, 0.004), (0.150, 0.108), 0.078, 0.142), 0.000),
        (1.110, (0.080, 0.152, (0.148, -0.102), (0.174, 0.004), (0.146, 0.110), 0.078, 0.144), 0.006),
        (1.270, (0.076, 0.124, (0.142, -0.084), (0.174, 0.008), (0.152, 0.118), 0.084, 0.156), 0.010, 0.010),
        (1.372, (0.060, 0.092, (0.132, -0.060), (0.178, 0.012), (0.158, 0.114), 0.086, 0.154), -0.010, 0.014),
        (1.432, (0.046, 0.072, (0.096, -0.046), (0.136, 0.012), (0.124, 0.094), 0.070, 0.130), -0.034, 0.014),
        (1.462, (0.040, 0.062, (0.060, -0.044), (0.074, 0.008), (0.064, 0.056), 0.040, 0.082), -0.054),
    ]
    tr = bodied(rows, (2, 1, 0.004, -0.010, -0.010), (2, 8, -0.010, 0.0, -0.010), (3, 2, 0.006, -0.004, 0.0), (4, 7, -0.006, 0.006, 0.0), (2, 6, 0.0, 0.010, -0.006))
    loft(torso, tr, lambda band, side: "PoBelt" if band == 0 else "PoShirt", (None, "PoShirt"))
    chip(torso, on_quad(*side_quad(tr, 0, 0), 0.50, 0.5), 0.036, 0.030, 0.005, "AuctionSteel")
    line_down(torso, tr, range(2, 7), (0.46, 0.54), "PoShirtCrease")
    for band, v in ((2, 0.62), (3, 0.30), (3, 0.90), (4, 0.64)):
        chip(torso, on_quad(*side_quad(tr, band, 0), 0.50, v), 0.009, 0.009, 0.004, "PoPass")
    # Folded in a drawer until this morning: the two creases down his back and the one across are sharp
    for side, u in ((5, 0.06), (5, 0.90)):
        line_down(torso, tr, (2, 3, 4), (u, u + 0.045), "PoShirtCrease", side)
    patch(torso, tr, 3, 5, (0.0, 1.0), (0.54, 0.585), "PoShirtCrease")
    patch(torso, tr, 5, 5, (0.0, 1.0), (0.0, 0.10), "PoShirtCrease")
    # a breast pocket with a pen in it, clipped where it always is
    spot = on_quad(*side_quad(tr, 4, 1), 0.40, 0.26, spin=-3.0)
    chip(torso, spot @ kit._matrix((0.014, 0, 0.040), (0, 4, 0)), 0.007, 0.036, 0.007, "JacketBlueDark")
    chip(torso, spot, 0.070, 0.074, 0.004, "PoShirtCrease")
    flap(torso, [(0.004, -0.124, 1.458), (0.050, -0.104, 1.472), (0.066, -0.112, 1.438), (0.030, -0.140, 1.402)], 0.006, "PoShirt")
    flap(torso, [(-0.006, -0.124, 1.458), (-0.050, -0.104, 1.472), (-0.068, -0.110, 1.440), (-0.036, -0.138, 1.396)], 0.006, "PoShirt")
    # The string round his neck: the door it opens has been standing open since Thursday
    front = lambda z: min(v.y for v in [a.lerp(b, (z - lo) / (hi - lo)) for (lo, a), (hi, b) in zip([(r[0], t[0]) for r, t in zip(rows[:-1], tr[:-1])], [(r[0], t[0]) for r, t in zip(rows[1:], tr[1:])]) if lo <= z <= hi])  # noqa: E731
    clip = Vector((0.010, front(1.120) - 0.012, 1.120))
    for sx in (1.0, -1.0):
        path = [Vector((sx * 0.062, -0.080, 1.476)), Vector((sx * 0.056, front(1.37) - 0.012, 1.370)), Vector((sx * 0.034 + 0.004, front(1.25) - 0.008, 1.250)), clip]
        for a, b in zip(path[:-1], path[1:]):
            torso.poly([a + Vector((-0.0065, 0, 0)), b + Vector((-0.0065, 0, 0)), b + Vector((0.0065, 0, 0)), a + Vector((0.0065, 0, 0))], "PoString")
    pass_ = m.piece("Pass", clip)
    slab(pass_, Matrix.Translation(clip + Vector((0, -0.003, -0.056))), [(-0.043, 0.0275, 0.0014, 0, 0), (0.043, 0.0275, 0.0014, 0, 0)], "PoPass", ("PoPass", "PoPass"))
    slab(pass_, Matrix.Translation(clip + Vector((0, -0.003, -0.006))), [(-0.010, 0.006, 0.003, 0, 0), (0.010, 0.006, 0.003, 0, 0)], "AuctionSteel", ("AuctionSteel", "AuctionSteel"))
    for x, z, w, h_, mat in ((-0.010, -0.050, 0.026, 0.032, "PoShirtCrease"), (-0.010, -0.044, 0.010, 0.014, "PoSkin"), (0.0, -0.078, 0.042, 0.004, "AuctionInk"), (-0.004, -0.086, 0.032, 0.003, "AuctionInk")):
        chip(pass_, Matrix.Translation(clip + Vector((x, -0.0044 - (0.0004 if mat == "PoSkin" else 0.0), z))), w, h_, 0.0004, mat, sink=0.0002)
    neck = Vector((0.0, -0.092, 1.516))
    prism(torso, (0, -0.052, 1.434), neck + Vector((0, -0.010, 0.028)), (0.048, 0.047), (0.045, 0.047), "PoSkin")

    # One hand in the pocket. The other has the mug, held in to the chest
    sleeved(m, "L", (0.160, 0.008, 1.384), (0.264, 0.092, 1.146), (0.170, -0.040, 0.916), (-0.34, -0.14, -1.0), (1.0, -0.20, -0.3), (0, -1, 0), (10, 10), "PoShirt", "PoShirtCrease", "PoSkin", "PoSkinRed", 0.94, 0.86, plain=True)
    f = sleeved(m, "R", (-0.160, 0.008, 1.378), (-0.252, 0.028, 1.128), (-0.124, -0.196, 1.150), (0.62, -0.78, 0.06), (-0.70, -0.62, 0.0), (0, 0, 1), (60, 66), "PoShirt", "PoShirtCrease", "PoSkin", "PoSkinRed", 0.94, 0.96)
    # The mug is a thing and not a person: true to size, and it can be read. Its ear is in his fingers
    ear = f @ Vector((0.002, -0.030, 0.082))
    mug = m.part("Mug")
    centre = ear + Vector((0.052, -0.040, -0.006))
    mug.pivot = tuple(ear)
    turn = kit.math.degrees(kit.math.atan2(ear.y - centre.y, ear.x - centre.x))
    mug.lathe([(0.0, 0.0), (0.0345, 0.0), (0.0385, 0.004), (0.0405, 0.030), (0.0410, 0.092), (0.0400, 0.0945), (0.0378, 0.092), (0.0372, 0.060), (0.0, 0.058)], "PoMug", loc=tuple(centre - Vector((0, 0, 0.048))), segs=18)
    mug.cyl(0.0374, 0.002, tuple(centre + Vector((0, 0, 0.022))), "PoCoffee", segs=14)
    c, sn = kit.math.cos(kit.math.radians(turn)), kit.math.sin(kit.math.radians(turn))
    mug.tube([tuple(centre + Vector((c * r, sn * r, z))) for r, z in ((0.038, 0.030), (0.058, 0.026), (0.066, 0.004), (0.058, -0.018), (0.038, -0.024))], 0.0052, "PoMug", segs=6, step=0.014)
    for words, size, z in (("Världens", 0.0170, 0.022), ("bästa", 0.0170, 0.004), ("chef", 0.0235, -0.019)):
        # The side that is seen. The other one lies against his shirt
        printed_round(mug, words, size, centre + Vector((0, 0, z)), 0.0415, turn + 90.0, "PoMugPrint")
    m.marker("MugIn", tuple(centre + Vector((0, 0, 0.026))))

    h, skull, face = head(m, neck, (8.0, 3.0, 4.0), "PoSkin", "PoSkinRed", "PoLips", "PoHairDark", (0.97, 1.0), 0.95, 0.0072, (0.0360, -0.0590, -2.0))
    face.nose((0.000, 0.003, 0.018), (-0.001, 0.030, -0.030), (0.014, 0.0, -0.036), (-0.014, 0.0, -0.036), "PoSkin", "PoSkinRed")
    for sx in (1, -1):
        face.put(0.0260, 0.0060, sx * 0.0305, 0.0140, "PoSkin", spin=sx * -12, out=0.0045)
        face.line(0.0230, 0.0030, sx * 0.0300, -0.0045, "PoSkinRed", spin=sx * 8, out=0.0024)        # has not slept
        face.line(0.0026, 0.0260, sx * 0.0270, -0.0460, "PoSkinRed", spin=sx * 16, out=0.0024)
    # The hair has gone back a long way over the temples. He has combed it with water, and it is the same parting as on the pass
    cut = outline(0.036, 0.086, (0.066, -0.058), (0.080, 0.012), (0.074, 0.072), 0.042, 0.098)
    top = [ring(cut, 0.0, grow=1.02, shift=(0, 0.006)), ring(cut, 0.094, grow=0.88, shift=(-0.002, 0.012), tilt=-0.10), ring(cut, 0.118, grow=0.52, shift=(-0.006, 0.016), tilt=-0.10)]
    for i, z in enumerate((0.088, 0.088, 0.084, 0.056, 0.034, 0.022, 0.022, 0.030, 0.050, 0.080)):
        top[0][i].z = z
    pull(top, (0, 2, -0.014, 0.024, 0.0), (0, 9, 0.010, 0.020, 0.0), (1, 2, -0.006, 0.010, 0.0), (1, 6, -0.006, 0.0, -0.006))
    cap_of_hair(h, cut, (0.082, 0.082, 0.074, 0.020, -0.044, -0.066, -0.066, -0.048, 0.016, 0.070), top, lambda band, s: "PoHairDark" if band == 0 and s in (3, 4, 5, 7) else "PoHair", "PoHair")
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.088, 0.008)), (0, -0.17, 1.22), 1.735, "auction_po.glb")


# ---------------------------------------------------------------------------
# The crowd

BROAD = {
    "hem": (0.106, 0.172, (0.194, -0.122), (0.230, 0.004), (0.192, 0.134), 0.098, 0.172), "leg": 1.08, "arm": 1.10, "hand": 1.10, "face": (1.05, 1.0), "neck": (0.0, -0.036, 1.516), "shoulder": (0.188, 0.012, 1.386), "throat": 0.060, "hips": 0.945,
    "rows": [(0.960, (0.102, 0.190, (0.190, -0.130), (0.218, 0.004), (0.182, 0.124), 0.092, 0.154), 0.0, 0.0), (1.200, (0.096, 0.178, (0.180, -0.116), (0.206, 0.006), (0.176, 0.114), 0.090, 0.148), 0.002, 0.0),
             (1.370, (0.074, 0.124, (0.166, -0.080), (0.208, 0.010), (0.182, 0.110), 0.092, 0.148), 0.002, 0.0), (1.440, (0.054, 0.088, (0.118, -0.058), (0.160, 0.014), (0.142, 0.094), 0.078, 0.128), -0.004, 0.0),
             (1.476, (0.046, 0.074, (0.072, -0.052), (0.088, 0.010), (0.078, 0.068), 0.046, 0.092), -0.012, 0.0)]}
THIN = {
    "hem": (0.086, 0.130, (0.154, -0.092), (0.188, 0.002), (0.154, 0.108), 0.080, 0.136), "leg": 0.90, "arm": 0.96, "hand": 1.04, "face": (0.94, 1.0), "neck": (0.0, -0.066, 1.640), "shoulder": (0.170, 0.006, 1.476), "throat": 0.045, "hips": 1.020,
    "rows": [(1.060, (0.080, 0.124, (0.144, -0.086), (0.172, 0.002), (0.144, 0.100), 0.076, 0.126), 0.0, 0.0), (1.300, (0.078, 0.122, (0.146, -0.080), (0.176, 0.006), (0.150, 0.104), 0.080, 0.136), 0.008, 0.0),
             (1.460, (0.062, 0.096, (0.140, -0.060), (0.186, 0.010), (0.162, 0.104), 0.086, 0.142), -0.002, 0.0), (1.530, (0.046, 0.072, (0.100, -0.048), (0.142, 0.012), (0.126, 0.088), 0.072, 0.124), -0.020, 0.0),
             (1.566, (0.038, 0.060, (0.060, -0.044), (0.072, 0.008), (0.064, 0.054), 0.038, 0.080), -0.036, 0.0)]}
SHORT = {
    "hem": (0.106, 0.180, (0.198, -0.128), (0.238, 0.006), (0.200, 0.144), 0.102, 0.186), "leg": 0.96, "arm": 0.92, "hand": 0.92, "face": (0.98, 0.97), "neck": (0.0, -0.038, 1.424), "shoulder": (0.146, 0.010, 1.262), "throat": 0.046, "hips": 0.900,
    "rows": [(0.860, (0.098, 0.168, (0.184, -0.116), (0.218, 0.006), (0.182, 0.130), 0.094, 0.166), 0.0, 0.0), (1.060, (0.080, 0.138, (0.150, -0.096), (0.174, 0.004), (0.150, 0.104), 0.078, 0.134), 0.0, 0.0),
             (1.210, (0.080, 0.148, (0.144, -0.094), (0.168, 0.006), (0.144, 0.098), 0.076, 0.130), 0.002, 0.0), (1.296, (0.062, 0.104, (0.130, -0.068), (0.164, 0.010), (0.144, 0.092), 0.076, 0.124), 0.0, 0.0),
             (1.348, (0.046, 0.074, (0.092, -0.050), (0.124, 0.012), (0.108, 0.078), 0.062, 0.106), -0.006, 0.0), (1.378, (0.040, 0.064, (0.058, -0.044), (0.070, 0.008), (0.060, 0.056), 0.038, 0.076), -0.012, 0.0)]}


class Bystander:
    """One of the three shapes made `tall` and `broad` as somebody in particular. Everything in it that has a place is given afterwards in metres."""

    def __init__(self, number, shape, tall, broad, hem, feet, held, moves=(), skin="AuctionSkin", red="AuctionSkinRed", shoes="AuctionShoe", foot=1.0, hem_grow=1.0, eyes=0.0076,
                 weight=(0.0, 0.0), knees=(0.0, 0.0), ears=True):
        """`weight` is (how far the hips have gone over to their left, how much the shoulders fall the other way), `knees` how far each is bent forward."""
        self.m = Person("AuctionCrowd%d" % number)
        self.number, self.shape, self.tall, self.broad = number, shape, tall, broad
        self.coat, self.dark, self.trousers = "Crowd%dCoat" % number, "Crowd%dCoatDark" % number, "Crowd%dTrousers" % number
        self.skin, self.red, self.ears = skin, red, ears
        over, fall = weight
        grown = lambda v, g=1.0: wide(v, broad * g, broad * g)  # noqa: E731
        part = self.m.piece("Legs", (0, 0, 0))
        size, hips = shape["leg"] * broad, shape["hips"] * tall
        if hem > 0.62:
            loft(part, [body_ring(z, wide((0.078, 0.120, (0.142, -0.080), (0.170, 0.006), (0.142, 0.100), 0.074, 0.130), size * k, size * k), dx=over) for z, k in ((hips - 0.150, 0.78), (hips - 0.050, 0.98))], self.trousers, (None, self.trousers))
        for name, sx, fx, fy, yaw in feet:
            knee, ankle = Vector((sx * 0.086 * size + 0.25 * (fx - sx * 0.09), fy * 0.6 - 0.018 - knees[0 if sx > 0 else 1], hips * 0.52)), Vector((fx, fy + 0.012, 0.082))
            if hem > 0.45:
                prism(part, (sx * 0.084 * size + over, 0.004, hips - 0.050), knee + Vector((over * 0.45, 0, 0)), (0.090 * size, 0.092 * size), (0.071 * size, 0.074 * size), self.trousers, extend=(0.0, 0.020), phase=0.5, caps=(None, self.trousers))
            prism(part, knee + Vector((over * 0.45, 0, 0)), ankle, (0.0655 * size, 0.0670 * size), (0.064 * size, 0.070 * size), self.trousers, phase=0.5, extend=(0.024, 0.0), caps=(self.trousers, DARK))
            flat_shoe(self.m.piece("Shoe" + name, (fx, fy, 0)), fx, fy, yaw, shoes, foot)
        self.torso = self.m.piece("Torso", (0.0, 0.004, hips))
        rows = [(hem, grown(shape["hem"], hem_grow), 0.0, 0.010)] + [(z * tall, grown(v), dy, roll) for z, v, dy, roll in shape["rows"] if z * tall > hem + 0.05]
        self.rings = bodied(rows, *moves)
        for (z, *_), points in zip(rows, self.rings):
            up = min(1.0, max(0.0, (z - hips) / (0.46 * tall)))
            for k, v in enumerate(points):
                points[k] = v + Vector((over * (1.0 - up), 0.0, -fall * up * v.x))
        self.fall = fall
        loft(self.torso, self.rings, self.coat, (DARK, self.dark))
        neck = shape["neck"]
        self.neck = Vector((neck[0], neck[1], neck[2] * tall))
        thick = shape["throat"] * broad
        prism(self.torso, self.neck + Vector((0, 0.024, -0.090)), self.neck + Vector((0, -0.004, 0.030)), (thick, thick), (thick * 0.95, thick * 0.97), red)
        self._head(held, eyes)

    def _head(self, held, eyes):
        h = self.head = self.m.piece("Head", self.neck)
        fx, fy = self.shape["face"]
        self.skull = skull_at(self.neck, 0.102, 0.014, *held)
        rows = [(-0.110, (0.022, 0.068, (0.038, -0.049), (0.047, 0.000), (0.042, 0.034), 0.026, 0.048)), (-0.076, (0.031, 0.083, (0.058, -0.052), (0.069, 0.002), (0.060, 0.050), 0.032, 0.070)),
                (-0.010, (0.032, 0.085, (0.068, -0.056), (0.077, 0.008), (0.070, 0.064), 0.037, 0.086)), (0.060, (0.036, 0.077, (0.056, -0.052), (0.071, 0.010), (0.064, 0.064), 0.036, 0.086)),
                (0.100, (0.026, 0.046, (0.042, -0.032), (0.054, 0.010), (0.048, 0.048), 0.028, 0.062))]
        self.face = Face(h, self.skull, [(z, wide(v, fx, fy)) for z, v in rows], lambda band, s: self.red if band == 1 and s in (1, 9) else self.skin)
        off = 0.4 * (self.number % 3) - 0.4
        self.face.nose((0.001, 0.003, 0.014), (0.002 * off, 0.028 + 0.004 * off, -0.026), (0.014, 0.0, -0.033), (-0.015, 0.0, -0.032), self.skin, self.red)
        for sx in (1, -1):
            self.face.line(0.0155, eyes, sx * 0.0290 * fx, 0.0075, DARK, out=0.0018)
            self.face.line(0.0290, 0.0058, sx * 0.0310 * fx, 0.0285 + (0.003 if sx * off > 0 else 0.0), "AuctionBrown" if self.number in (4, 6) else "AuctionGrey", spin=sx * (6 * off - 3), out=0.0024)
            if self.ears:
                slab(h, kit._matrix((sx * 0.0785 * fx, 0.014, -0.008), (-8, 0, sx * 16)), [(-0.024, 0.004, 0.010, 0, 0), (0.021, 0.006, 0.014, 0, 0)], self.red, (None, self.red))
        self.face.line(0.0360, 0.0050, 0.001, -0.0580, "AuctionLips", spin=2.5 * off, out=0.0020)
        self.cut = [(x * fx, y * fy) for x, y in outline(0.038, 0.090, (0.068, -0.060), (0.083, 0.010), (0.077, 0.072), 0.043, 0.099)]
        h.xform = self.skull

    def arms(self, left, right, cuff=None, glove=None, stripe=None):
        """Each is (elbow, wrist, fingers, back, thumb, how bent the hand is) or None for that hand: it is in a pocket."""
        sx_, sy_, sz_ = self.shape["shoulder"]
        a = self.shape["arm"] * self.broad
        skin = glove or self.skin
        frames = []
        for name, sx, (elbow, wrist, pose) in (("L", 1.0, left), ("R", -1.0, right)):
            shoulder = Vector((sx * sx_ * self.broad, sy_, sz_ * self.tall + sx * 0.003 - self.fall * sx * sx_ * self.broad))
            elbow, wrist = Vector(elbow), Vector(wrist)
            parts = [self.torso] * 3 if sx > 0 else [self.m.piece("UpperArmR", shoulder), self.m.piece("ForearmR", elbow), self.m.piece("HandR", wrist)]
            sleeve(parts[0], parts[1], shoulder, elbow, wrist, sx, 0.070 * a, 0.056 * a, self.coat, cuff or self.dark, stripe=stripe)
            if pose is None:
                frames.append(None)
                continue
            fingers, back, thumb, bent = pose
            frames.append(mitt(self.m, parts[2], "" if sx > 0 else "R", wrist, fingers, back, thumb, skin, self.shape["hand"], bent))
            print("CROWD arm %d%s upper=%.3f fore=%.3f" % (self.number, name, (elbow - shoulder).length, (wrist - elbow).length))
        self.hand_r = self.m.parts[-1]
        return frames

    def done(self, over=0.012):
        self.head.xform = Matrix.Identity(4)
        top = self.neck.z + 0.102 + 0.115 + over
        self.m.finish(at(self.skull, (0.0, -0.086, 0.008)), (0, -0.17, self.neck.z - 0.260), top, "auction_crowd_%d.glb" % self.number)


def crowd_1():
    """Did the wiring in half the town and has nothing to do on Saturdays. Hands behind his back, because he has promised at home not to buy."""
    c = Bystander(1, BROAD, 0.970, 0.98, 0.700, (("L", 1.0, 0.118, -0.036, 20.0), ("R", -1.0, -0.106, 0.020, -14.0)), (-4.0, -2.0, 6.0), hem_grow=1.04,
                  moves=((0, 2, 0.012, -0.008, 0.0), (0, 7, -0.012, 0.014, -0.012), (1, 1, 0.0, -0.012, 0.0), (2, 8, -0.006, 0.0, -0.006)), shoes="AuctionShoeBrown", weight=(0.010, 0.02), knees=(0.0, 0.025))
    line_down(c.torso, c.rings, (0, 1, 2), (0.42, 0.50), c.dark)
    collar_up(c.torso, c.rings[-1], ring(outline(0.052, 0.082, (0.082, -0.056), (0.096, 0.008), (0.086, 0.074), 0.050, 0.098), 1.486, shift=(0, -0.018), tilt=0.12), range(1, 9), c.dark, c.coat)
    # The pleat, and the drawstring that has been pulled at from one side
    line_down(c.torso, c.rings, (0, 1), (0.47, 0.53), c.dark, side=5)
    _, r = c.arms(((0.262, 0.118, 1.112), (0.062, 0.206, 0.962), ((-1.0, 0.10, -0.14), (0.0, 1.0, 0.1), (0, 0, 1), 34)),
                  ((-0.264, 0.110, 1.106), (-0.066, 0.226, 0.978), ((0.92, 0.10, -0.40), (0.06, 1.0, 0.1), (0, 0.1, 1), 62)))
    roll = r @ Vector((0.0, -0.026, 0.080))
    prism(c.hand_r, roll + Vector((-0.024, 0.012, -0.090)), roll + Vector((0.050, 0.004, 0.190)), (0.016, 0.014), (0.019, 0.017), "AuctionPaper", n=5, caps=("AuctionPaper", "AuctionInk"))
    # a flat cap, and grey hair that needs cutting under it
    h, cut = c.head, c.cut
    fringe(h, cut, range(2, 8), ((0.0, 0.050), (-0.024, 0.052), (-0.050, 0.054), (-0.056, 0.054), (-0.058, 0.054), (-0.048, 0.054), (-0.018, 0.052)), "AuctionGrey")
    crown = [ring(cut, 0.046, grow=1.06, tilt=0.03), ring(cut, 0.082, grow=1.25, shift=(0.004, -0.008), tilt=-0.02), ring(cut, 0.116, grow=0.86, shift=(0.006, -0.012), tilt=0.18)]
    pull(crown, (1, 2, 0.010, 0.0, -0.010), (1, 7, -0.006, 0.010, -0.006))
    loft(h, crown, "Crowd1Hat", (DARK, "Crowd1Hat"))
    visor(h, -0.088, 0.060, 0.066, 0.052, "Crowd1Hat", off=0.006)
    c.done(0.020)


def crowd_2():
    """Has the paint shop on the corner and needs a shelf. Reads the whole catalogue, at the length of his arms, because the glasses are in the car."""
    c = Bystander(2, BROAD, 1.0, 0.95, 0.470, (("L", 1.0, 0.092, -0.014, 9.0), ("R", -1.0, -0.104, 0.010, -16.0)), (15.0, 2.0, -3.0), hem_grow=0.98,
                  moves=((0, 6, -0.004, 0.012, 0.010), (0, 3, 0.010, 0.0, -0.010), (2, 2, 0.006, -0.006, 0.0)), weight=(-0.012, -0.03), knees=(0.03, 0.0))
    line_down(c.torso, c.rings, (0, 1, 2), (0.56, 0.62), c.dark)
    a, b, cc, d = side_quad(c.rings, 0, 5)
    o = Vector((0, 0.003, 0))
    c.torso.poly([a.lerp(b, 0.44) + o, a.lerp(b, 0.56) + o, d.lerp(cc, 0.50) + o], DARK)            # the slit
    for sx in (1, -1):
        flap(c.torso, [Vector(p) for p in ((sx * 0.010, -0.092, 1.462), (sx * 0.060, -0.070, 1.488), (sx * 0.112, -0.090, 1.436), (sx * (0.050 if sx > 0 else 0.044), -0.176, 1.270))], 0.008, c.dark)
    loft(c.torso, [ring(outline(0.040, 0.076, (0.066, -0.054), (0.080, 0.006), (0.070, 0.062), 0.042, 0.084), 1.462, shift=(0, -0.018)), ring(outline(0.040, 0.086, (0.070, -0.060), (0.082, 0.004), (0.070, 0.062), 0.042, 0.082), 1.524, shift=(0, -0.026), tilt=0.10)],
         "Crowd2Scarf", (None, "Crowd2Scarf"))
    _, r = c.arms(((0.248, -0.128, 1.166), (0.104, -0.344, 1.196), ((-0.26, -0.96, 0.20), (0.80, -0.20, -0.30), (0, 0, 1), 40)),
                  ((-0.248, -0.134, 1.160), (-0.098, -0.350, 1.208), ((0.30, -0.95, 0.20), (-0.80, -0.20, -0.30), (0, 0, 1), 40)), cuff="Crowd2Scarf")
    sheet(c.hand_r, kit._matrix((0.006, -0.478, 1.290), (-38, 3, 0)) @ kit._matrix((0, 0, 0), (0, 0, 180)), 0.210, 0.290)
    h, cut = c.head, c.cut
    fringe(h, cut, range(2, 8), ((0.012, 0.040), (-0.020, 0.046), (-0.060, 0.050), (-0.070, 0.048), (-0.070, 0.046), (-0.060, 0.052), (-0.026, 0.044)), "AuctionGrey", 0.99)
    crown(h, 1.05, 1.0, c.skin)
    c.done(0.0)


def crowd_3():
    """Drives a digger for the municipality on weekdays. Arms folded since a quarter to nine. He is here for lot 14 and lot 14 is gone."""
    c = Bystander(3, BROAD, 1.025, 1.05, 0.830, (("L", 1.0, 0.168, -0.020, 22.0), ("R", -1.0, -0.160, 0.012, -18.0)), (-2.0, 3.0, 9.0),
                  moves=((0, 9, -0.010, -0.014, 0.010), (1, 0, -0.006, -0.012, 0.0), (0, 4, 0.010, 0.012, -0.010), (2, 3, 0.010, 0.0, 0.006)), foot=1.08, weight=(-0.006, 0.0))
    rows = c.rings
    for s in range(10):
        patch(c.torso, rows, 1, s, (0.0, 1.0), (0.10, 0.28), "Crowd3Band", 0.0035)
    for s in (4, 6):
        patch(c.torso, rows, 2, s, (0.30, 0.62), (0.0, 1.0), "Crowd3Band", 0.0035)
    collar_up(c.torso, rows[-1], ring(outline(0.054, 0.084, (0.086, -0.058), (0.100, 0.008), (0.090, 0.076), 0.052, 0.102), 1.566, shift=(0, -0.020), tilt=0.06), range(1, 9), c.dark, c.dark)
    c.arms(((0.268, -0.122, 1.146), (0.004, -0.250, 1.108), ((-1.0, 0.30, 0.02), (0.0, -0.74, -0.66), (0, -1, 0.6), 30)),
           ((-0.264, -0.130, 1.156), (0.000, -0.282, 1.176), ((1.0, 0.30, -0.10), (0.10, -0.74, 0.66), (0, -0.6, 1), 34)))
    h, cut = c.head, c.cut
    fringe(h, cut, range(3, 7), ((-0.010, 0.052), (-0.050, 0.054), (-0.058, 0.054), (-0.058, 0.054), (-0.048, 0.054)), "AuctionBrown", 1.01)
    dome = [ring(cut, 0.042, grow=1.06), ring(cut, 0.092, grow=1.08, shift=(0, 0.002), tilt=-0.06), ring(cut, 0.136, grow=0.66, shift=(0.002, 0.004), tilt=-0.04)]
    pull(dome, (1, 0, 0.0, 0.0, 0.010), (1, 1, 0.0, 0.0, 0.012))
    loft(h, dome, "Crowd3Hat", (DARK, "Crowd3Hat"))
    visor(h, -0.092, 0.056, 0.058, 0.074, "Crowd3Hat", 0.016, off=-0.008)
    c.face.put(0.0340, 0.0300, 0.001, 0.0700, "Crowd3Band", spin=2, out=0.0200)
    c.done(0.030)


def crowd_4():
    """Nineteen. Has four hundred kronor and has read about racks. The hood stays up indoors."""
    c = Bystander(4, THIN, 0.965, 0.98, 0.860, (("L", 1.0, 0.074, -0.052, 4.0), ("R", -1.0, -0.092, 0.030, -24.0)), (7.0, -4.0, -6.0),
                  moves=((0, 1, 0.004, -0.010, -0.010), (0, 8, -0.012, 0.0, 0.012), (2, 6, 0.0, 0.010, 0.0)), shoes="ClerkShoe", foot=1.06, weight=(0.020, 0.05), knees=(0.0, 0.055), ears=False)
    rows = c.rings
    line_down(c.torso, rows, (0, 1, 2), (0.46, 0.53), c.dark)
    # the bag, on one shoulder as it should be, and so full that it has no shape
    bag = c.torso
    slab(bag, kit._matrix((-0.040, 0.176, 1.205), (4, 6, 0)), [(-0.215, 0.118, 0.052, 0, 0), (-0.130, 0.142, 0.090, 0.004, 0.010), (0.090, 0.132, 0.078, -0.004, 0.004), (0.196, 0.074, 0.036, -0.012, -0.012)], "Crowd4Bag", ("Crowd4BagDark", "Crowd4BagDark"))
    slab(bag, kit._matrix((-0.036, 0.258, 1.120), (4, 6, 0)), [(-0.090, 0.096, 0.022, 0, 0), (0.060, 0.088, 0.018, 0, 0)], "Crowd4BagDark", ("Crowd4BagDark", "Crowd4BagDark"))
    strap = [Vector(p) for p in ((-0.112, 0.132, 1.386), (-0.128, 0.050, 1.470), (-0.120, -0.052, 1.432), (-0.112, -0.112, 1.300), (-0.150, -0.050, 1.090))]
    for a, b in zip(strap[:-1], strap[1:]):
        prism(bag, a, b, (0.021, 0.005), (0.021, 0.005), "Crowd4BagDark", n=4, phase=0.5, side=(1, 0, 0), extend=(0.004, 0.004))
    c.arms(((0.268, 0.054, 1.156), (0.130, -0.062, 0.968), None), ((-0.282, -0.012, 1.166), (-0.146, -0.152, 1.330), ((0.42, 0.10, 0.90), (-0.40, -0.90, 0.10), (0.9, 0, -0.4), 60)), cuff="Crowd4Hat")
    # hood
    h = c.head
    shape = [(-0.056, -0.076), (0.056, -0.076), (0.094, -0.048), (0.106, 0.016), (0.092, 0.084), (0.040, 0.118), (-0.040, 0.118), (-0.092, 0.084), (-0.106, 0.016), (-0.094, -0.048)]
    # The jacket's own, grey inside, with a seam over the top. It comes up out of the collar, has too much cloth behind, and ends in a corner that hangs backward
    hood = [ring(shape, -0.212, grow=0.98, shift=(0.002, 0.030), tilt=-0.06), ring(shape, -0.120, grow=0.95, shift=(0.002, 0.020), tilt=0.10), ring(shape, -0.026, grow=1.05, shift=(0, 0.010), tilt=0.12),
            ring(shape, 0.056, grow=0.99, shift=(0, 0.002), tilt=-0.04), ring(shape, 0.112, grow=0.68, shift=(0.002, 0.014), tilt=-0.22), ring(shape, 0.100, grow=0.22, shift=(0.012, 0.104), tilt=-0.10)]
    pull(hood, (1, 5, 0.0, 0.016, 0.012), (1, 6, 0.0, 0.010, 0.004), (1, 7, 0.010, -0.008, 0.0), (1, 3, -0.008, 0.0, 0.006), (2, 4, 0.006, 0.014, -0.014), (2, 7, -0.002, 0.016, 0.014), (2, 6, 0.0, 0.026, -0.008), (2, 5, 0.0, 0.018, 0.0),
         (3, 5, 0.0, 0.018, 0.0), (3, 8, -0.006, 0.0, 0.008), (3, 0, 0.0, -0.018, -0.004), (3, 1, 0.0, -0.022, 0.002), (1, 0, 0.010, -0.006, 0.0), (1, 1, -0.006, -0.006, 0.0))
    for i, (a, b) in enumerate(zip(hood[:-1], hood[1:])):          # not closed: his face is in it
        for j in range(10):
            k = (j + 1) % 10
            if j == 0 and 0 < i < 3:
                continue
            h.poly([a[j], a[k], b[k], b[j]], c.coat)
            if i in (1, 2) and j in (1, 2, 8, 9):
                h.poly([p * 0.97 for p in (b[j], b[k], a[k], a[j])], "Crowd4Hat")
        if i > 0:
            up = [(p + q) / 2 + Vector((0, 0.002, 0.0015)) for p, q in ((a[5], a[6]), (b[5], b[6]))]
            h.poly([up[0] + Vector((0.003, 0, 0)), up[0] - Vector((0.003, 0, 0)), up[1] - Vector((0.003, 0, 0)), up[1] + Vector((0.003, 0, 0))], c.dark)
    # the edge round his face, which has been washed grey
    for i, j, side in ((1, 1, 1), (2, 1, 1), (1, 0, -1), (2, 0, -1)):
        a, b = hood[i][j], hood[i + 1][j]
        out = Vector((side * 0.012, -0.001, 0.0))
        corners = [a + Vector((0, -0.002, 0)), a + out + Vector((0, 0.002, 0)), b + out + Vector((0, 0.002, 0)), b + Vector((0, -0.002, 0))]
        h.poly(corners if side > 0 else corners[::-1], "Crowd4Hat")
    h.poly(hood[-1], c.coat)
    prism(h, (-0.052, -0.084, 0.050), (0.030, -0.092, 0.064), (0.020, 0.010), (0.012, 0.008), "AuctionBrown", n=4, side=(0, 0, 1), phase=0.5, caps=("AuctionBrown", "AuctionBrown"))
    c.done(0.022)


def crowd_5():
    """Was a teacher of physics. Goes to all of them, for the company. The hat is from a ski race in 1987."""
    c = Bystander(5, THIN, 1.020, 0.97, 0.900, (("L", 1.0, 0.088, -0.008, 12.0), ("R", -1.0, -0.084, -0.016, -10.0)), (4.0, 5.0, 8.0),
                  moves=((0, 2, 0.008, -0.010, 0.0), (0, 7, -0.006, 0.008, -0.014), (3, 5, 0.004, 0.012, 0.0), (3, 6, -0.004, 0.014, 0.0)), shoes="AuctionShoeBrown", foot=1.04, weight=(-0.014, 0.03), knees=(0.03, 0.0))
    rows = c.rings
    line_down(c.torso, rows, range(0, 4), (0.47, 0.53), c.dark)
    # The yoke, and the club's name in a row of nothing
    for s in (3, 4, 5, 6, 7):
        patch(c.torso, rows, 1, s, (0.0, 1.0), (0.93, 1.0), c.dark, 0.003)
    patch(c.torso, rows, 1, 5, (0.16, 0.50), (0.74, 0.80), "Crowd8Hat", 0.003)
    patch(c.torso, rows, 1, 5, (0.58, 0.82), (0.74, 0.80), "Crowd8Hat", 0.003)
    for s, across, up in ((1, (0.30, 0.95), (0.40, 0.48)), (9, (0.05, 0.70), (0.62, 0.70))):
        patch(c.torso, rows, 0, s, across, up, c.dark, 0.003)
    c.arms(((0.226, 0.074, 1.222), (0.150, -0.050, 0.990), None), ((-0.246, 0.070, 1.232), (-0.150, -0.050, 1.034), ((0.62, 0.22, -0.74), (-0.6, -0.7, 0.0), (0.4, -0.7, 0.4), 10)))
    # a scarf with both ends inside, long neck out of it
    loft(c.torso, [ring(outline(0.036, 0.074, (0.062, -0.052), (0.074, 0.006), (0.064, 0.058), 0.040, 0.082), 1.578, shift=(0, -0.040)), ring(outline(0.036, 0.076, (0.062, -0.054), (0.072, 0.004), (0.062, 0.054), 0.038, 0.074), 1.634, shift=(0, -0.052), tilt=0.10)],
         "Crowd8Hat", (None, "Crowd8Hat"))
    h, cut = c.head, c.cut
    fringe(h, cut, range(2, 8), ((0.006, 0.040), (-0.016, 0.040), (-0.044, 0.040), (-0.052, 0.040), (-0.052, 0.040), (-0.042, 0.040), (-0.010, 0.040)), "AuctionGrey", 1.0)
    knit = [ring(cut, 0.030, grow=1.10, tilt=0.10), ring(cut, 0.072, grow=1.12, tilt=0.10), ring(cut, 0.122, grow=0.92, shift=(0.004, 0.012), tilt=0.12), ring(cut, 0.160, grow=0.34, shift=(0.014, 0.034), tilt=0.10)]
    loft(h, knit, lambda band, s: "Crowd5HatDark" if band == 0 else "Crowd5Hat", (DARK, "Crowd5Hat"))
    c.done(0.050)


def crowd_6():
    """Buys for somebody else, who is on the telephone. Has been told a price and is hearing another one now."""
    c = Bystander(6, THIN, 0.990, 1.04, 0.940, (("L", 1.0, 0.120, -0.060, 26.0), ("R", -1.0, -0.088, 0.020, -4.0)), (3.0, -7.0, 10.0),
                  moves=((0, 0, -0.004, -0.010, 0.012), (1, 3, 0.010, 0.0, 0.0), (2, 7, -0.008, 0.006, 0.0)), weight=(-0.024, -0.06), knees=(0.05, 0.0))
    rows = c.rings
    for s in range(10):
        patch(c.torso, rows, 0, s, (0.0, 1.0), (0.0, 0.42), c.dark, 0.003)
    vee(c.torso, rows, [(5, 0.034), (4, 0.040), (3, 0.034), (3, 0.55)], "Crowd6Shirt", lift=0.004)
    for sx in (1, -1):
        flap(c.torso, [Vector(p) for p in ((sx * 0.008, -0.106, 1.548), (sx * 0.056, -0.080, 1.568), (sx * 0.092, -0.096, 1.518), (sx * (0.052 if sx > 0 else 0.044), -0.134, 1.452))], 0.007, c.dark)
    _, r = c.arms(((0.248, 0.066, 1.214), (0.238, -0.006, 0.968), ((-0.04, -0.20, -1.0), (1.0, 0.06, 0.0), (0, -1, 0), 40)), ((-0.350, -0.152, 1.390), (-0.152, -0.072, 1.606), ((0.10, 0.10, 1.0), (-1.0, -0.10, 0.10), (0, 1, 0), 26)))
    sheet(c.torso, kit._matrix((0.222, -0.040, 0.752), (7, 4, 98)), 0.105, 0.290)
    slab(c.hand_r, r @ kit._matrix((-0.012, -0.030, 0.074), (-4, 16, 0)), [(-0.066, 0.023, 0.008, 0, 0), (0.060, 0.023, 0.008, 0, 0)], "ZebLaptopDark", ("ZebLaptopDark", "ZebLaptopDark"))
    h, cut = c.head, c.cut
    hair = [ring(cut, 0.074, grow=1.06, shift=(0, 0.004), tilt=0.04), ring(cut, 0.116, grow=0.88, shift=(0.004, 0.006), tilt=0.06), ring(cut, 0.130, grow=0.42, shift=(0.010, 0.010), tilt=0.04)]
    pull(hair, (0, 1, 0.006, -0.010, 0.006), (1, 0, 0.0, -0.010, -0.004))
    cap_of_hair(h, cut, (0.052, 0.060, 0.030, -0.004, -0.050, -0.066, -0.066, -0.052, -0.006, 0.034), hair, "AuctionBrown", "AuctionBrown")
    c.done(0.020)


def crowd_7():
    """Bought lot 9 for twenty kronor an hour ago: the rubber plant from the reception. It cannot be put down, somebody would step on it."""
    c = Bystander(7, SHORT, 1.0, 0.98, 0.520, (("L", 1.0, 0.084, -0.022, 8.0), ("R", -1.0, -0.096, 0.024, -18.0)), (-3.0, -8.0, -10.0),
                  moves=((0, 1, 0.006, -0.010, 0.0), (0, 8, -0.012, 0.0, 0.010), (1, 4, 0.010, 0.006, 0.0)), foot=0.92, weight=(0.022, 0.05), knees=(0.0, 0.05))
    rows = c.rings
    # quilted, as two winters ago: the seams go round
    for band, up in ((0, 0.40), (0, 0.80), (1, 0.38), (1, 0.84), (2, 0.60)):
        for s in range(3, 8):
            patch(c.torso, rows, band, s, (0.0, 1.0), (up, up + 0.045), c.dark, 0.003)
    line_down(c.torso, rows, range(0, 4), (0.44, 0.50), c.dark)
    collar_up(c.torso, rows[-1], ring(outline(0.056, 0.076, (0.084, -0.054), (0.096, 0.008), (0.086, 0.074), 0.050, 0.094), 1.446, shift=(0, -0.016), tilt=0.08), range(1, 9), c.coat, c.dark)
    c.arms(((0.246, -0.092, 1.052), (0.150, -0.226, 1.032), ((-0.46, -0.88, 0.12), (0.88, -0.46, 0.0), (0, 0, 1), 34)), ((-0.244, -0.070, 1.030), (-0.082, -0.218, 0.956), ((1.0, -0.16, 0.12), (0.10, -0.10, -1.0), (0, -1, 0), 14)))
    pot = Vector((0.046, -0.246, 0.988))
    prism(c.torso, pot, pot + Vector((0, 0, 0.128)), (0.058, 0.058), (0.078, 0.078), "Crowd7Pot", n=7, side=(1, 0, 0), caps=("Crowd7Pot", "Crowd7Earth"))
    c.torso.poly([pot + Vector(p) for p in ((-0.030, -0.0735, 0.050), (0.018, -0.0735, 0.050), (0.018, -0.0765, 0.086), (-0.030, -0.0765, 0.086))], "AuctionSticker")
    c.torso.poly([pot + Vector(p) for p in ((-0.028, -0.0755, 0.060), (0.016, -0.0780, 0.072), (0.016, -0.0785, 0.080), (-0.028, -0.0760, 0.068))], "AuctionStickerRed")
    stem = [pot + Vector(p) for p in ((0.0, 0.0, 0.12), (0.034, 0.014, 0.310), (0.084, 0.020, 0.500), (0.100, 0.030, 0.640))]
    for a, b in zip(stem[:-1], stem[1:]):
        prism(c.torso, a, b, (0.0075, 0.0075), (0.0060, 0.0060), "AuctionShoeBrown", n=3)
    # broad leaves, dull with dust, and the lowest ones gone: each is (where on the stem, which way, how long, how it is turned round itself)
    for (x, y, z), way, long, turned, mat in (((0.016, 0.006, 0.200), (-0.92, -0.25, 0.30), 0.170, 20, "Crowd7Leaf"), ((0.026, 0.010, 0.255), (0.95, 0.10, 0.25), 0.190, -25, "Crowd7Leaf"), ((0.045, 0.016, 0.350), (-0.80, 0.20, 0.55), 0.180, 35, "Crowd7LeafPale"),
                                              ((0.062, 0.018, 0.410), (0.85, -0.25, 0.42), 0.205, 10, "Crowd7Leaf"), ((0.078, 0.020, 0.480), (-0.55, -0.35, 0.72), 0.170, -30, "Crowd7Leaf"), ((0.088, 0.022, 0.550), (0.80, 0.30, 0.62), 0.165, 30, "Crowd7LeafPale"),
                                              ((0.100, 0.030, 0.635), (0.10, 0.10, 1.0), 0.130, 5, "Crowd7Leaf")):
        base = pot + Vector((x, y, z))
        way = Vector(way).normalized()
        across = Matrix.Rotation(kit.math.radians(turned), 3, way) @ way.cross(Vector((0, 1, 0))).normalized()
        half = long * 0.30
        leaf = [base + way * 0.016, base + way * long * 0.42 - across * half, base + way * long * 0.80 - across * half * 0.66 - UP * 0.010, base + way * long - UP * 0.028, base + way * long * 0.78 + across * half * 0.72 - UP * 0.012, base + way * long * 0.40 + across * half]
        for corners in (leaf[:4], [leaf[0]] + leaf[3:]):
            c.torso.poly(corners, mat)
            c.torso.poly(corners[::-1], mat)
    h, cut = c.head, c.cut
    hair = [ring(cut, 0.072, grow=1.05, shift=(0, 0.004), tilt=0.06), ring(cut, 0.114, grow=0.82, shift=(0, 0.010), tilt=0.08)]
    cap_of_hair(h, cut, (0.054, 0.062, 0.030, -0.008, -0.052, -0.064, -0.064, -0.050, -0.004, 0.034), hair, "Crowd7Hair", "Crowd7Hair")
    prism(h, (-0.006, 0.090, 0.050), (-0.012, 0.142, 0.046), (0.022, 0.022), (0.026, 0.024), "Crowd7Coat", n=5, side=(1, 0, 0))
    prism(h, (-0.012, 0.128, 0.048), (-0.034, 0.170, -0.096), (0.028, 0.026), (0.034, 0.024), "Crowd7Hair", n=5, side=(1, 0, 0), blunt=(0.050, 0.35), caps=(None, "Crowd7Hair"))
    c.done(0.012)


def crowd_8():
    """Keeps the books of three clubs and wants a printer. Reads with the paper against her nose and will not ask."""
    c = Bystander(8, SHORT, 0.945, 1.07, 0.640, (("L", 1.0, 0.100, 0.014, 24.0), ("R", -1.0, -0.086, -0.028, -6.0)), (10.0, 4.0, 7.0), hem_grow=0.96,
                  moves=((0, 2, 0.006, -0.012, -0.008), (0, 7, -0.010, 0.008, 0.012), (1, 9, -0.008, -0.004, 0.0)), shoes="AuctionShoeBrown", foot=0.90, eyes=0.0060, weight=(0.014, -0.03), knees=(0.0, 0.03), ears=False)
    rows = c.rings
    line_down(c.torso, rows, range(0, 4), (0.48, 0.54), c.dark)
    for band, v in ((0, 0.70), (1, 0.35), (2, 0.30)):          # toggles, one of them a button from something else
        chip(c.torso, on_quad(*side_quad(rows, band, 0), 0.50, v, spin=4.0), 0.052 if band != 1 else 0.018, 0.011 if band != 1 else 0.018, 0.009, "AuctionShoeBrown")
    # hood on the back, bag across from the right shoulder to the left hip
    hood = [[Vector(v) for v in ((-0.108, 0.076, 1.262), (0.104, 0.076, 1.268), (0.100, 0.150, 1.176), (-0.004, 0.176, 1.120), (-0.104, 0.146, 1.168))],
            [Vector(v) for v in ((-0.092, 0.084, 1.318), (0.090, 0.084, 1.322), (0.092, 0.184, 1.248), (-0.002, 0.216, 1.196), (-0.096, 0.180, 1.240))]]
    loft(c.torso, hood, c.coat, (c.dark, c.dark))
    slab(c.torso, kit._matrix((0.274, 0.036, 0.760), (0, -5, 82)), [(-0.105, 0.140, 0.045, 0, 0), (0.105, 0.128, 0.036, 0, 0)], "Crowd8Bag", ("Crowd8Bag", "Crowd8Bag"))
    strap = [Vector(p) for p in ((0.262, -0.050, 0.860), (0.130, -0.166, 1.070), (-0.040, -0.150, 1.230), (-0.092, -0.050, 1.300), (-0.050, 0.110, 1.262), (0.110, 0.158, 1.080), (0.262, 0.110, 0.860))]
    for a, b in zip(strap[:-1], strap[1:]):
        prism(c.torso, a, b, (0.012, 0.004), (0.012, 0.004), "Crowd8Bag", n=4, phase=0.5, side=(0, 0, 1), extend=(0.004, 0.004))
    _, r = c.arms(((0.254, -0.040, 0.986), (0.106, -0.196, 1.092), ((-0.30, -0.70, 0.66), (0.86, -0.50, -0.10), (0, 0.4, 1), 44)), ((-0.252, -0.058, 0.984), (-0.104, -0.226, 1.112), ((0.24, -0.70, 0.70), (-0.86, -0.50, -0.10), (0, 0.4, 1), 44)), glove="Crowd2Scarf")
    sheet(c.hand_r, kit._matrix((0.006, -0.312, 1.262), (-20, -4, 0)) @ kit._matrix((0, 0, 0), (0, 0, 180)), 0.210, 0.200)
    h, cut = c.head, c.cut
    fringe(h, cut, range(2, 8), ((-0.040, 0.030), (-0.074, 0.030), (-0.084, 0.030), (-0.088, 0.030), (-0.092, 0.030), (-0.080, 0.030), (-0.060, 0.030)), "Crowd8Hair", 1.08)
    knit = [ring(cut, 0.026, grow=1.14, tilt=0.06), ring(cut, 0.068, grow=1.17, tilt=0.06), ring(cut, 0.126, grow=0.98, shift=(0, 0.008), tilt=0.10), ring(cut, 0.164, grow=0.46, shift=(-0.004, 0.018), tilt=0.10)]
    loft(h, knit, lambda band, s: "Crowd8Hat" if band else "Crowd8CoatDark", (DARK, "Crowd8Hat"))
    lump(h, kit._matrix((-0.008, 0.022, 0.198), (20, 15, 10)), 0.052, "Crowd8CoatDark")
    c.done(0.090)


MAKE = {"auction_majvor": majvor, "auction_clerk": clerk, "auction_jacket": jacket, "auction_harbour": harbour, "auction_po": po, "auction_sack_truck": sack_truck}
MAKE.update({"auction_crowd_%d" % (i + 1): made for i, made in enumerate((crowd_1, crowd_2, crowd_3, crowd_4, crowd_5, crowd_6, crowd_7, crowd_8))})
write_materials()
for _file, _make in MAKE.items():
    if os.environ.get("ONLY", _file) == _file:
        _make()
print("AUCTION_PEOPLE_OK")
