"""Two of the folkrace club, 18 April 2009. Exports race_lasse.glb and race_bengan.glb.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_race_people.py        (ONLY=race_lasse before it: only that one)

race_lasse.glb   The treasurer, 61. Shoulders that slope and a belly that does not: a pear. A skiing jacket from 1987 and over it his wife's apron, since
                 there are sausages. *His:* the telephone he took the times with last year, on a cord round his neck. He trusts paper more, so there is a
                 block in the apron and a pencil behind his ear. What does not fit: the apron. It is made for somebody a head shorter.
race_bengan.glb  47, who has rolled in the third corner two years running. Short, broad and bow-legged. A driver's overall, tape round one knee, a
                 plaster over one eye and a nose that has been straighter. *His:* the collar of foam round his neck, which he has had on all day, and
                 his helmet, hung from the belt by its strap, with one side scraped white. What does not fit: a wristwatch for a diver.

They move as two from the auction do, and so have the same parts, pivots and markers (game/friend/auction_people.gd):
  Lasse as P-O:               Torso, Legs, Head, ShoeL/R, UpperArm/Forearm/Hand L and R, Pass (hangs: the telephone), Mug (in the right hand), MugIn
  Bengan as the blue jacket:  the same, and Keys (hangs: the helmet)
Both face -Y, their left is +X, origin on the floor between the shoes.
"""
import builtins
import io
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

# make_auction_people.py builds its own and writes materials when it is loaded. Only what it builds with is wanted.
_export, _open, _only = kit.Model.export, builtins.open, os.environ.get("ONLY")
kit.Model.export = lambda self, path: None
builtins.open = lambda file, mode="r", *a, **k: io.StringIO() if "w" in mode else _open(file, mode, *a, **k)
os.environ["ONLY"] = "nobody"
try:
    import make_people_2  # noqa: E402
    from make_auction_people import RUBBER, STEEL, bodied, line_down, patch, pull, sleeved, trousers  # noqa: E402
    from make_people_2 import CLOTH, DARK, HAIR, PLAIN, SKIN, WOOL, Person, cap_of_hair, chip, flap, loft, prism, shoe, side_quad, slab, vee  # noqa: E402
    from make_applicants import SOLE, UPPER, head, wide  # noqa: E402
    from make_friend import at, on_quad, orient, outline, oval, ring  # noqa: E402
finally:
    kit.Model.export, builtins.open = _export, _open
    if _only is None:
        del os.environ["ONLY"]
    else:
        os.environ["ONLY"] = _only

COLOURS = {
    "LasseSkin": ("#CD9F87", 0.63, SKIN), "LasseSkinRed": ("#BA806B", 0.63, SKIN), "LasseLips": ("#A06B5B", 0.6, SKIN), "LasseHair": ("#A49A86", 0.92, HAIR), "LasseHairDark": ("#857B68", 0.92, HAIR),
    "LasseJacket": ("#4F6A73", 0.6, CLOTH), "LasseJacketDark": ("#3A5059", 0.66, CLOTH), "LasseYoke": ("#B49A72", 0.62, CLOTH), "LasseJumper": ("#6B4A3A", 0.97, WOOL),
    "LasseApron": ("#C0A79A", 0.9, CLOTH), "LasseApronHem": ("#96655C", 0.9, CLOTH), "LasseApronStain": ("#A58A74", 0.92, CLOTH), "LasseTrousers": ("#5B4E40", 0.94, CLOTH), "LasseTrousersWorn": ("#786957", 0.95, CLOTH),
    "LasseShoe": ("#4A3728", 0.65, RUBBER), "LasseSole": ("#2B2622", 0.8, RUBBER), "LasseCord": ("#2E3A5A", 0.8, PLAIN), "LassePhone": ("#24272B", 0.4, PLAIN), "LassePhoneGlass": ("#7F9384", 0.25, PLAIN),
    "LassePhoneKey": ("#A9ABA6", 0.5, PLAIN), "LassePaper": ("#D9D3C2", 0.9, PLAIN), "LasseInk": ("#4A4F66", 0.9, PLAIN), "LassePencil": ("#A8402E", 0.6, PLAIN), "LasseGlasses": ("#4A3A2C", 0.35, PLAIN), "LasseLens": ("#C3CBC8", 0.2, PLAIN),
    "LasseMug": ("#7C5636", 0.3, PLAIN), "LasseMugRim": ("#4C3421", 0.3, PLAIN), "LasseCoffee": ("#2A1A11", 0.2, PLAIN), "LasseZip": ("#A6A8A4", 0.4, STEEL),
    "BenganSkin": ("#B98067", 0.63, SKIN), "BenganSkinRed": ("#A56751", 0.63, SKIN), "BenganLips": ("#8C5344", 0.6, SKIN), "BenganStubble": ("#8E6A58", 0.8, SKIN), "BenganHair": ("#3B2C22", 0.92, HAIR), "BenganHairDark": ("#2B2019", 0.93, HAIR),
    "BenganSuit": ("#7A3A30", 0.9, CLOTH), "BenganSuitDark": ("#592A24", 0.92, CLOTH), "BenganSuitWorn": ("#97594B", 0.92, CLOTH), "BenganTee": ("#A9A79D", 0.92, CLOTH), "BenganBelt": ("#4A4335", 0.8, PLAIN), "BenganPatch": ("#C2B79A", 0.85, PLAIN),
    "BenganFoam": ("#BDB4A0", 0.97, WOOL), "BenganFoamDirty": ("#988D78", 0.97, WOOL), "BenganTape": ("#8F9291", 0.45, PLAIN), "BenganPlaster": ("#D3B394", 0.8, PLAIN),
    "BenganBoot": ("#2F2B28", 0.6, RUBBER), "BenganSole": ("#6C6455", 0.85, RUBBER), "BenganHelmet": ("#B58E33", 0.35, PLAIN), "BenganScrape": ("#C9C5B8", 0.8, PLAIN), "BenganVisor": ("#23282B", 0.3, PLAIN), "BenganStrap": ("#26282C", 0.8, PLAIN),
    "BenganSteel": ("#8C8D8A", 0.4, STEEL), "BenganDial": ("#C46B2A", 0.4, PLAIN),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def write_materials():
    make_people_2.PEOPLE = COLOURS
    make_people_2.write_materials()


def boots(m, feet, mat, sole, grow=1.0, half=0.044):
    for name, _sx, fx, fy, yaw in feet:
        shoe(m.piece("Shoe" + name, (fx, fy, 0.0)), fx, fy, yaw, [(y * grow, z) for y, z in SOLE], [(y * grow, z) for y, z in UPPER], half * grow, mat, sole, 0.0)


def front_at(rings, z):
    """How far forward the middle of the front is at a height, on a body from bodied()."""
    middle = [(r[0] + r[1]) / 2 for r in rings]
    for a, b in zip(middle[:-1], middle[1:]):
        if a.z <= z <= b.z:
            return a.lerp(b, (z - a.z) / (b.z - a.z)).y
    return middle[-1].y


# ---------------------------------------------------------------------------
# Lasse. Counts it twice. Has baked for everybody, and does not get to take what is over home with him.

def lasse():
    m = Person("RaceLasse")
    s = 0.97
    feet = (("L", 1.0, 0.108, -0.028, 20.0), ("R", -1.0, -0.100, 0.016, -12.0))
    trousers(m, s, feet, 1.0, "LasseTrousers", "LasseTrousersWorn", None, None)
    boots(m, feet, "LasseShoe", "LasseSole", 0.98)

    torso = m.piece("Torso", (0.0, 0.006, 0.905))
    tr = bodied([
        (0.806, (0.084, 0.150, (0.160, -0.104), (0.198, 0.002), (0.162, 0.118), 0.084, 0.156), 0.000, 0.010),
        (0.850, (0.086, 0.172, (0.168, -0.118), (0.202, 0.002), (0.164, 0.118), 0.084, 0.154), 0.000, 0.006),
        (0.990, (0.092, 0.204, (0.178, -0.138), (0.206, 0.004), (0.166, 0.114), 0.084, 0.150), 0.000, 0.0),
        (1.140, (0.086, 0.178, (0.162, -0.116), (0.188, 0.006), (0.158, 0.114), 0.082, 0.150), 0.004, 0.0),
        (1.256, (0.072, 0.122, (0.140, -0.082), (0.172, 0.010), (0.152, 0.116), 0.084, 0.154), 0.008, -0.010),
        (1.344, (0.056, 0.090, (0.124, -0.058), (0.168, 0.012), (0.150, 0.108), 0.084, 0.148), -0.010, -0.016),
        (1.400, (0.046, 0.072, (0.092, -0.046), (0.130, 0.012), (0.118, 0.090), 0.068, 0.124), -0.030, -0.014),
        (1.430, (0.040, 0.062, (0.058, -0.044), (0.072, 0.008), (0.062, 0.056), 0.040, 0.082), -0.050),
    ], (0, 2, 0.010, -0.004, 0.010), (0, 6, -0.006, 0.012, -0.010), (0, 8, -0.008, 0.0, -0.006), (1, 7, -0.008, 0.008, 0.0), (3, 8, 0.008, 0.0, 0.006), (4, 3, -0.006, 0.004, 0.0))
    # What was new in 1987: sand over the shoulders, and petrol for the rest of it
    loft(torso, tr, lambda band, side: "LasseJacketDark" if band == 0 else "LasseYoke" if band in (4, 5) else "LasseJacket", (DARK, "LasseJacketDark"))
    line_down(torso, tr, range(2, 6), (0.485, 0.515), "LasseZip")
    for side in (1, 9):                     # a dark edge where the two colours meet
        patch(torso, tr, 3, side, (0.0, 1.0), (0.92, 1.0), "LasseJacketDark", 0.002)
    patch(torso, tr, 3, 0, (0.0, 1.0), (0.92, 1.0), "LasseJacketDark", 0.002)
    patch(torso, tr, 3, 5, (0.0, 1.0), (0.92, 1.0), "LasseJacketDark", 0.002)
    # the pass from a ski lift, still on its wire in the zip of the breast pocket
    spot = on_quad(*side_quad(tr, 3, 1), 0.40, 0.52, spin=-12.0)
    chip(torso, spot, 0.030, 0.044, 0.004, "LassePaper")
    chip(torso, spot @ kit._matrix((0, -0.0044, 0.008), (0, 0, 0)), 0.020, 0.010, 0.0006, "LasseApronHem", sink=0.0002)

    # The apron. It was tied behind by somebody who could not see it.
    top = [Vector((p.x * 1.020, p.y * 1.020, p.z)) for p in tr[2]]
    tie = [[p + Vector((0, 0, dz)) for p in top] for dz in (-0.012, 0.014)]
    loft(torso, tie, "LasseApronHem", (None, None))
    low = {9: (-0.178, -0.098, 0.622), 0: (-0.088, -0.176, 0.604), 1: (0.092, -0.180, 0.598), 2: (0.186, -0.104, 0.610)}
    for k in (9, 0, 1):
        n = (k + 1) % 10
        a, b, c, d = Vector(low[k]), Vector(low[n]), top[n], top[k]
        hem_a, hem_b = a.lerp(d, 0.13), b.lerp(c, 0.13)
        for corners, mat in (([a, b, hem_b, hem_a], "LasseApronHem"), ([hem_a, hem_b, c, d], "LasseApron")):
            torso.poly(corners, mat)
            torso.poly([p + Vector((0, 0.003, 0)) for p in corners[::-1]], mat)
    front = (Vector(low[0]), Vector(low[1]), top[1], top[0])
    pocket = on_quad(*front, 0.52, 0.66, spin=1.5)
    # The block, with the last six on it, and slips from the card machine. He has written them down as well.
    chip(torso, pocket @ kit._matrix((-0.018, 0.0, 0.058), (0, -5, 0)), 0.074, 0.070, 0.010, "LassePaper", sink=0.001)
    for z, w in ((0.082, 0.050), (0.070, 0.036), (0.058, 0.046)):
        chip(torso, pocket @ kit._matrix((-0.020, -0.0102, z), (0, -5, 0)), w, 0.0032, 0.0006, "LasseInk", sink=0.0002)
    chip(torso, pocket @ kit._matrix((0.040, 0.0, 0.050), (0, 9, 0)), 0.034, 0.070, 0.006, "LassePaper", sink=0.001)
    chip(torso, pocket, 0.150, 0.095, 0.014, "LasseApronHem", sink=0.001)
    chip(torso, on_quad(*front, 0.24, 0.40, spin=-20.0), 0.046, 0.060, 0.0008, "LasseApronStain", sink=0.0002)           # mustard, from the first heat
    # the bow behind, and its two ends
    back = (top[5] + top[6]) / 2
    for turn, long, w in ((68, 0.090, 0.024), (-60, 0.075, 0.026), (160, 0.150, 0.013), (-168, 0.120, 0.013)):
        frame = Matrix.Translation(back + Vector((0.006, 0.006, 0.0))) @ kit._matrix((0, 0, 0), (0, turn, 180))
        chip(torso, frame @ Matrix.Translation((0, 0, long / 2)), w, long, 0.005, "LasseApronHem", sink=0.0)

    # a polo collar of wool, one point in and one out
    flap(torso, [(0.004, -0.116, 1.426), (0.048, -0.096, 1.440), (0.064, -0.104, 1.406), (0.028, -0.132, 1.372)], 0.006, "LasseJumper")
    flap(torso, [(-0.006, -0.116, 1.426), (-0.048, -0.096, 1.440), (-0.056, -0.098, 1.416), (-0.026, -0.124, 1.388)], 0.006, "LasseJumper")
    neck = Vector((0.0, -0.084, 1.484))
    prism(torso, (0, -0.046, 1.402), neck + Vector((0, -0.010, 0.028)), (0.052, 0.050), (0.049, 0.050), "LasseSkin")

    # The telephone hangs from the cord it came with, on the belly. It took the times last year, and two people won.
    clip = Vector((0.046, front_at(tr, 1.000) - 0.022, 1.098))
    for sx in (1.0, -1.0):
        path = [Vector((sx * 0.060, -0.074, 1.446)), Vector((sx * 0.052 + 0.004, front_at(tr, 1.340) - 0.010, 1.340)), Vector((sx * 0.034 + 0.022, front_at(tr, 1.230) - 0.014, 1.230)), clip]
        for a, b in zip(path[:-1], path[1:]):
            torso.poly([a + Vector((-0.0045, 0, 0)), b + Vector((-0.0045, 0, 0)), b + Vector((0.0045, 0, 0)), a + Vector((0.0045, 0, 0))], "LasseCord")
    phone = m.piece("Pass", clip)
    prism(phone, clip + Vector((0, 0, 0.004)), clip + Vector((0, 0, -0.022)), (0.0040, 0.0020), (0.0040, 0.0020), "LasseCord", n=4, phase=0.5)
    slab(phone, Matrix.Translation(clip + Vector((0, 0, -0.070))), [(-0.052, 0.021, 0.0075, 0, 0), (-0.040, 0.0235, 0.0085, 0, 0), (0.050, 0.0225, 0.0085, 0, 0)], "LassePhone", ("LassePhone", "LassePhone"))
    face_of = lambda x, z: Matrix.Translation(clip + Vector((x, -0.0085, z)))  # noqa: E731
    chip(phone, face_of(0.0, -0.045), 0.032, 0.030, 0.0008, "LassePhoneGlass", sink=0.0004)
    for row in range(3):
        for col in (-1, 0, 1):
            chip(phone, face_of(col * 0.0115, -0.074 - 0.0125 * row), 0.0088, 0.0072, 0.0012, "LassePhoneKey", sink=0.0004)

    # One hand in the pocket of the jacket. The other has the mug
    sleeved(m, "L", (0.150, 0.006, 1.340), (0.262, 0.086, 1.104), (0.188, -0.050, 0.900), (-0.34, -0.14, -1.0), (1.0, -0.20, -0.3), (0, -1, 0), (10, 10), "LasseJacket", "LasseJacketDark", "LasseSkin", "LasseSkinRed", 0.96, 0.88, plain=True)
    f = sleeved(m, "R", (-0.150, 0.006, 1.346), (-0.266, 0.030, 1.104), (-0.142, -0.206, 1.120), (0.62, -0.78, 0.06), (-0.70, -0.62, 0.0), (0, 0, 1), (60, 66), "LasseJacket", "LasseJacketDark", "LasseSkin", "LasseSkinRed", 0.96, 0.98)
    ear = f @ Vector((0.002, -0.030, 0.082))
    mug = m.part("Mug")
    centre = ear + Vector((0.052, -0.040, -0.004))
    mug.pivot = tuple(ear)
    turn = kit.math.atan2(ear.y - centre.y, ear.x - centre.x)
    # Thrown at an evening class, and heavier on one side
    mug.lathe([(0.0, 0.0), (0.0360, 0.0), (0.0400, 0.006), (0.0430, 0.034), (0.0410, 0.070)], "LasseMug", loc=tuple(centre - Vector((0, 0, 0.044))), segs=14)
    mug.lathe([(0.0410, 0.070), (0.0420, 0.084), (0.0395, 0.086), (0.0375, 0.080), (0.0370, 0.056), (0.0, 0.055)], "LasseMugRim", loc=tuple(centre - Vector((0, 0, 0.044))), segs=14)
    mug.cyl(0.0372, 0.002, tuple(centre + Vector((0, 0, 0.018))), "LasseCoffee", segs=14)
    c, sn = kit.math.cos(turn), kit.math.sin(turn)
    mug.tube([tuple(centre + Vector((c * r, sn * r, z))) for r, z in ((0.038, 0.028), (0.060, 0.024), (0.067, 0.002), (0.058, -0.018), (0.040, -0.024))], 0.0062, "LasseMug", segs=6, step=0.014)
    m.marker("MugIn", tuple(centre + Vector((0, 0, 0.022))))

    h, skull, face = head(m, neck, (8.0, -2.0, 4.0), "LasseSkin", "LasseSkinRed", "LasseLips", "LasseHairDark", (1.04, 1.0), 1.12, 0.0068, (0.0340, -0.0590, 1.5))
    face.nose((0.000, 0.003, 0.014), (0.001, 0.032, -0.026), (0.018, 0.0, -0.035), (-0.018, 0.0, -0.034), "LasseSkin", "LasseSkinRed")
    # a second chin. It rests on the wool when he counts
    slab(h, kit._matrix((0, -0.048, -0.098), (0, 0, 0)), [(-0.020, 0.030, 0.012, 0, 0.016), (-0.004, 0.050, 0.024, 0, 0.008), (0.014, 0.044, 0.018, 0, 0.002)], "LasseSkinRed", ("LasseSkinRed", None))
    # The glasses are up on his forehead, and he will look for them
    for sx in (1, -1):
        face.put(0.0360, 0.0220, sx * 0.0215, 0.0560 + sx * 0.0015, "LasseGlasses", spin=sx * -3, out=0.0075)
        face.line(0.0290, 0.0155, sx * 0.0215, 0.0560 + sx * 0.0015, "LasseLens", spin=sx * -3, out=0.0082)
    face.put(0.0100, 0.0040, 0.0, 0.0590, "LasseGlasses", out=0.0070)
    for sx in (1, -1):
        prism(h, (sx * 0.052, -0.070, 0.058), (sx * 0.084, 0.020, 0.040), (0.0022, 0.0030), (0.0022, 0.0030), "LasseGlasses", n=4, phase=0.5)
    # a pencil behind the right ear, sharpened with a knife
    prism(h, (-0.0880, -0.052, 0.012), (-0.0905, 0.066, 0.030), (0.0042, 0.0042), (0.0042, 0.0042), "LassePencil", n=5, caps=("LassePaper", "LassePaper"))
    # All of it is still there. He combs it to the side and it stays.
    cut = outline(0.038, 0.086, (0.068, -0.058), (0.082, 0.012), (0.076, 0.072), 0.042, 0.098)
    top_ = [ring(cut, 0.0, grow=1.03, shift=(0, 0.005)), ring(cut, 0.104, grow=0.99, shift=(-0.004, 0.006), tilt=-0.06, roll=0.10), ring(cut, 0.136, grow=0.62, shift=(-0.010, 0.012), tilt=-0.08, roll=0.12)]
    for i, z in enumerate((0.092, 0.094, 0.090, 0.056, 0.026, 0.002, 0.002, 0.022, 0.052, 0.088)):
        top_[0][i].z = z
    pull(top_, (1, 0, -0.004, -0.010, 0.004), (1, 1, 0.004, 0.002, -0.004), (1, 9, -0.006, -0.008, 0.0), (0, 4, 0.004, 0.006, -0.004), (2, 3, -0.014, 0.0, 0.0))
    cap_of_hair(h, cut, (0.080, 0.080, 0.074, 0.020, -0.040, -0.062, -0.062, -0.044, 0.020, 0.074), top_, lambda band, side: "LasseHairDark" if band == 0 and side in (3, 4, 6, 7) or band == 2 and side == 2 else "LasseHair", "LasseHair")
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.088, 0.008)), (0, -0.21, 1.20), 1.722, "race_lasse.glb")


# ---------------------------------------------------------------------------
# Bengan. The third corner, last year and the year before that. He would do it again, if somebody got it on film.

def bengan():
    m = Person("RaceBengan")
    s = 0.95
    feet = (("L", 1.0, 0.146, -0.026, 24.0), ("R", -1.0, -0.140, 0.020, -20.0))
    legs = trousers(m, s, feet, 1.0, "BenganSuit", "BenganSuitWorn", None, None)
    boots(m, feet, "BenganBoot", "BenganSole", 1.02, 0.046)
    # tape round the left leg under the knee, where the overall gave way before he did
    _, sx, fx, fy, _yaw = feet[0]
    knee, ankle = Vector((sx * 0.086 + 0.25 * (fx - sx * 0.09), fy * 0.6 - 0.018, 0.480 * s)), Vector((fx, fy + 0.014, 0.100))
    for a, b, r in ((0.07, 0.17, 0.0690), (0.15, 0.25, 0.0705)):
        prism(legs, knee.lerp(ankle, a), knee.lerp(ankle, b), (r, r + 0.0025), (r, r + 0.0030), "BenganTape", phase=0.5)

    torso = m.piece("Torso", (0.0, 0.006, 0.890))
    tr = bodied([
        (0.846, (0.086, 0.140, (0.160, -0.098), (0.194, 0.002), (0.162, 0.116), 0.084, 0.152), 0.000, 0.008),
        (0.892, (0.084, 0.140, (0.160, -0.098), (0.193, 0.002), (0.160, 0.114), 0.082, 0.151)),
        (0.926, (0.084, 0.142, (0.160, -0.100), (0.193, 0.002), (0.160, 0.112), 0.082, 0.149)),
        (0.985, (0.094, 0.168, (0.174, -0.118), (0.202, 0.004), (0.168, 0.114), 0.084, 0.146), 0.000, 0.004),
        (1.150, (0.098, 0.160, (0.186, -0.108), (0.218, 0.006), (0.184, 0.118), 0.092, 0.152), 0.002, 0.006),
        (1.300, (0.080, 0.124, (0.178, -0.084), (0.226, 0.010), (0.196, 0.116), 0.096, 0.154), 0.002, 0.012),
        (1.366, (0.058, 0.092, (0.128, -0.060), (0.176, 0.014), (0.156, 0.100), 0.084, 0.136), -0.004, 0.012),
        (1.400, (0.048, 0.078, (0.076, -0.054), (0.092, 0.010), (0.082, 0.070), 0.048, 0.096), -0.014),
    ], (3, 1, 0.010, -0.006, -0.010), (3, 8, -0.008, 0.0, 0.010), (3, 5, 0.004, 0.012, -0.012), (4, 7, -0.008, 0.006, 0.0), (5, 2, 0.006, -0.004, -0.006))
    loft(torso, tr, lambda band, side: "BenganBelt" if band == 1 else "BenganSuitDark" if band == 6 else "BenganSuit", (DARK, "BenganSuitDark"))
    # The zip is down to where the belly begins. It is only April, but he has been walking.
    vee(torso, tr, [(7, 0.036), (6, 0.046), (5, 0.050), (4, 0.036), (4, 0.62)], "BenganTee", lift=0.004)
    line_down(torso, tr, (3, 2), (0.47, 0.53), "BenganSuitDark")
    a, b, c, d = side_quad(tr, 4, 0)
    for u0, u1 in ((0.140, 0.215), (0.785, 0.860)):         # its two edges, folded out
        torso.poly([a.lerp(b, 0.5 + (u0 - 0.5) * 0.60) + Vector((0, -0.006, 0)), a.lerp(b, 0.5 + (u1 - 0.5) * 0.60) + Vector((0, -0.006, 0)), d.lerp(c, u1) + Vector((0, -0.006, 0)), d.lerp(c, u0) + Vector((0, -0.006, 0))], "BenganSuitDark")
    chip(torso, on_quad(*side_quad(tr, 1, 0), 0.50, 0.5), 0.046, 0.036, 0.007, "BenganSteel")
    # a cloth badge from a race that he did finish, and the dust of the one that he did not, all over his back
    spot = on_quad(*side_quad(tr, 4, 1), 0.46, 0.62, spin=6.0)
    chip(torso, spot, 0.062, 0.050, 0.003, "BenganPatch")
    chip(torso, spot @ kit._matrix((0.004, -0.0032, -0.006), (0, 0, 0)), 0.044, 0.012, 0.0006, "BenganSuitDark", sink=0.0002)
    patch(torso, tr, 4, 5, (0.10, 0.86), (0.18, 0.70), "BenganSuitWorn", 0.0025)
    patch(torso, tr, 4, 6, (0.12, 0.60), (0.30, 0.84), "BenganSuitWorn", 0.0025)
    patch(torso, tr, 3, 5, (0.30, 0.95), (0.40, 0.92), "BenganSuitWorn", 0.0025)

    # The collar: foam in a stocking, closed behind with tape since the hook went. The chin lies on it.
    neck = Vector((0.0, -0.046, 1.450))
    foam = [(0.056, 0.098, (0.092, -0.066), (0.112, 0.006), (0.096, 0.080), 0.056, 0.104), (0.060, 0.104, (0.098, -0.070), (0.119, 0.006), (0.102, 0.085), 0.060, 0.110), (0.052, 0.092, (0.086, -0.062), (0.105, 0.006), (0.090, 0.074), 0.052, 0.098)]
    round_ = pull([ring(outline(*foam[0]), 1.384, shift=(0, -0.026)), ring(outline(*foam[1]), 1.420, shift=(0, -0.030), tilt=0.06), ring(outline(*foam[2]), 1.452, shift=(0, -0.032), tilt=0.12)],
                  (1, 0, -0.004, -0.006, 0.0), (2, 2, 0.004, -0.004, -0.008), (1, 8, -0.006, 0.0, 0.006))
    loft(torso, round_, lambda band, side: "BenganTape" if side == 5 else "BenganFoamDirty" if band == 0 or side == 0 else "BenganFoam", ("BenganFoamDirty", "BenganFoam"))
    prism(torso, (0, -0.016, 1.372), neck + Vector((0, -0.004, 0.030)), (0.064, 0.062), (0.061, 0.062), "BenganSkinRed")

    # Two arms that hang a little out from him, as they do on whoever has carried engines
    sleeved(m, "L", (0.206, 0.012, 1.314), (0.306, 0.054, 1.058), (0.292, -0.058, 0.828), (-0.10, -0.26, -1.0), (1.0, -0.14, 0.0), (0, -1, 0), (24, 34), "BenganSuit", "BenganSuitDark", "BenganSkin", "BenganSkinRed", 1.10, 1.14)
    shoulder, elbow, wrist = Vector((-0.206, 0.012, 1.306)), Vector((-0.300, 0.048, 1.050)), Vector((-0.288, -0.068, 0.822))
    sleeved(m, "R", shoulder, elbow, wrist, (0.10, -0.24, -1.0), (-1.0, -0.14, 0.0), (0, -1, 0), (30, 40), "BenganSuit", "BenganSuitDark", "BenganSkin", "BenganSkinRed", 1.10, 1.14)
    # A diver's watch, good to two hundred metres. He does not swim.
    fore = m.parts[-2]
    along = (wrist - elbow).normalized()
    prism(fore, wrist - along * 0.012, wrist + along * 0.006, (0.0330, 0.0360), (0.0325, 0.0355), "BenganStrap", side=(0, 1, 0), phase=0.5)
    spin = orient(along, (0, 1, 0)).to_3x3()
    out = spin @ Vector((0, 1, 0))
    out = out if out.x < 0 else -out
    slab(fore, Matrix.Translation(wrist - along * 0.003 + out * 0.0335) @ orient(out, along), [(-0.004, 0.019, 0.018, 0, 0), (0.009, 0.017, 0.016, 0, 0)], "BenganSteel", (None, "BenganDial"))

    # The helmet hangs upside down from the back of the belt, by its own strap. One side of it has met the third corner.
    hook = Vector((0.108, 0.148, 0.912))
    slab(torso, Matrix.Translation(hook + Vector((0, -0.004, 0.0))), [(-0.020, 0.012, 0.006, 0, 0), (0.020, 0.012, 0.006, 0, 0)], "BenganSteel", ("BenganSteel", "BenganSteel"))
    helmet = m.piece("Keys", hook)
    middle = hook + Vector((0.016, 0.152, -0.190))
    # crown down, the opening up and turned a little towards his back
    frame = Matrix.Translation(middle) @ kit._matrix((0, 0, 0), (168, 6, 24))
    rows = [(-0.108, 0.098, 0.118, 0.004), (-0.030, 0.121, 0.143, 0.0), (0.046, 0.120, 0.141, 0.002), (0.102, 0.088, 0.104, 0.006), (0.130, 0.040, 0.048, 0.008)]
    shell = [[frame @ Vector((x, y + dy, z)) for x, y in oval(8, rx, ry)] for z, rx, ry, dy in rows]
    inside = [[frame @ Vector((x * 0.86, y * 0.86 + 0.004, z)) for x, y in oval(8, 0.098, 0.118)] for z in (-0.108, -0.020)]
    loft(helmet, shell, lambda band, side: "BenganVisor" if band == 1 and side in (4, 5, 6) else "BenganScrape" if (band, side) in ((1, 0), (2, 0), (2, 7), (3, 1), (3, 0)) else "BenganTape" if (band, side) == (2, 3) else "BenganHelmet", (None, "BenganHelmet"))
    for k in range(8):                      # the rim, and down into it
        n = (k + 1) % 8
        helmet.poly([shell[0][n], shell[0][k], inside[0][k], inside[0][n]], "BenganStrap")
        helmet.poly([inside[0][n], inside[0][k], inside[1][k], inside[1][n]], DARK)
    helmet.poly(inside[1][::-1], DARK)
    for sx in (1, -1):
        prism(helmet, hook + Vector((0, 0.004, 0.006)), frame @ Vector((sx * 0.090, -0.020, -0.100)), (0.0090, 0.0022), (0.0090, 0.0022), "BenganStrap", n=4, phase=0.5)

    h, skull, face = head(m, neck, (2.0, -3.0, 7.0), "BenganSkin", "BenganSkinRed", "BenganLips", "BenganHairDark", (1.03, 1.0), 1.08, 0.0074, (0.0400, -0.0590, 4.0))
    # It has been broken towards his left, and then a little back again
    face.nose((-0.002, 0.004, 0.014), (0.009, 0.033, -0.022), (0.024, 0.0, -0.034), (-0.015, 0.0, -0.035), "BenganSkinRed", "BenganSkinRed")
    face.put(0.0340, 0.0110, -0.0240, 0.0470, "BenganPlaster", spin=17, out=0.0042)
    face.line(0.0660, 0.0032, 0.002, 0.0610, "BenganSkinRed", spin=2, out=0.0024)            # where the helmet sat
    # not shaved since Thursday
    jaw = [(-0.1135, (0.022, 0.068, (0.038, -0.049), (0.047, 0.000), (0.042, 0.034), 0.026, 0.048)), (-0.0790, (0.031, 0.083, (0.057, -0.052), (0.068, 0.002), (0.060, 0.050), 0.032, 0.070)),
           (-0.0670, (0.031, 0.0835, (0.0595, -0.0525), (0.0695, 0.003), (0.062, 0.052), 0.033, 0.073))]
    loft(h, [ring(wide_ring(shape, 1.03 * 1.08), z, grow=1.022) for z, shape in jaw], "BenganStubble", ("BenganStubble", None))
    # Flat where the helmet has been, and on end where it has not
    cut = outline(0.038, 0.084, (0.066, -0.058), (0.080, 0.012), (0.074, 0.070), 0.040, 0.095)
    top = [ring(cut, 0.0, grow=1.06, shift=(0, 0.004)), ring(cut, 0.096, grow=1.01, shift=(0.002, 0.006), tilt=0.05), ring(cut, 0.120, grow=0.60, shift=(0.004, 0.010), tilt=0.05)]
    for i, z in enumerate((0.084, 0.080, 0.074, 0.044, 0.006, -0.018, -0.018, 0.002, 0.040, 0.078)):
        top[0][i].z = z
    pull(top, (0, 3, 0.016, 0.004, 0.010), (0, 8, -0.022, 0.004, 0.014), (1, 7, -0.012, 0.014, 0.018), (1, 5, 0.004, 0.012, 0.010), (1, 1, 0.0, -0.014, 0.006), (0, 6, 0.0, 0.014, -0.004))
    cap_of_hair(h, cut, (0.070, 0.068, 0.056, 0.012, -0.046, -0.072, -0.072, -0.050, 0.010, 0.060), top, lambda band, side: "BenganHairDark" if band == 0 or side in (2, 7) else "BenganHair", "BenganHair")
    h.xform = Matrix.Identity(4)
    m.finish(at(skull, (0.0, -0.090, 0.008)), (0, -0.18, 1.16), 1.676, "race_bengan.glb")


def wide_ring(shape, x):
    """The outline of a jaw as head() makes it for somebody with this much of one."""
    return outline(*wide(shape, x, 1.0))


MAKE = {"race_lasse": lasse, "race_bengan": bengan}
write_materials()
for _file, _make in MAKE.items():
    if (os.environ.get("ONLY") or _file) == _file:
        _make()
print("RACE_PEOPLE_OK")
