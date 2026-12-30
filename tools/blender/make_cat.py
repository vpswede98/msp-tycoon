"""The cat in the sawmill's shed, and the hand that strokes it. Exports two models.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_cat.py

barn_cat.glb       A farm cat of fourteen, lying with her forelegs out and her tail round her. Origin on what she lies on, under
                   her middle. She faces -Y, and her left is +X.
own_hand_pet.glb   The player's right hand, flat, the palm down. Origin: under the fingers' roots, where it touches. The fingers point
                   to +Y and the arm goes back and down, so long that nobody sees where it ends.

The rules under "Characters" in docs/ART_DIRECTION.md hold for her as well: flat facets, one colour on each, stiff pieces that turn round
their own origins. She is striped by the facets themselves. The tip of her right ear is gone and there is a slit in what is left
of it, her left forepaw is white, and she is thin over the back and wide below, as old cats are.

Pieces, each with its origin where it turns:
  Rear, Chest           meet under the middle of the back. Chest carries the head and the forelegs
  Head, EarL, EarR      the neck's root and the ears' roots
  EyeL, EyeR            at the lower lid: made flat, they are shut. Under each is a dark line in the head
  PawL, PawR            the elbows
  Tail1..Tail4          one after the other from the root
Markers: PetHead, PetNeck, PetBack, PetRump along what is stroked, and Mouth.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2 as people  # noqa: E402
from make_people_2 import SKIN, Person, hand, loft, prism  # noqa: E402
import make_own_hands as own  # noqa: E402
kit.Model.export = _export
from make_friend import on_quad, solid  # noqa: E402

FUR = {"dust": 0.0, "speckle": 0.34, "grain_depth": 0.0003, "grain_scale": 620.0}
CAT = {
    "CatFur": ("#927D5E", 0.92, FUR),
    "CatFurLight": ("#A8967C", 0.92, FUR),
    "CatStripe": ("#524335", 0.92, FUR),
    "CatBack": ("#443830", 0.92, FUR),
    "CatWhite": ("#C6BEAC", 0.92, FUR),
    "CatEarInside": ("#8A6759", 0.85, SKIN),
    "CatNose": ("#7C4D43", 0.6, SKIN),
    "CatEye": ("#8C9140", 0.25, {"dust": 0.0}),
    "CatDark": ("#17120E", 0.5, {"dust": 0.0}),
    "CatWhisker": ("#D2CBB9", 0.8, {"dust": 0.0}),
}
for _name, (_colour, _rough, _extra) in CAT.items():
    kit.MATERIALS[_name] = (_colour, 0.0, _rough, 0.0, 1.0)
people.PEOPLE = CAT
people.write_materials()


def cut(y, z, wide, up, down, belly=0.80, top=0.42, lean=0.0):
    """A slice across her, ten corners, from the spine round by her left. `z` is where she is widest."""
    left = [(top * wide, z + up * 0.86), (wide * 0.90, z + up * 0.42), (wide, z - down * 0.20), (wide * belly, z - down * 0.86)]
    points = [(0.0, z + up)] + left + [(0.0, z - down)] + [(-x, zz) for x, zz in reversed(left)]
    return [Vector((x + lean, y, zz)) for x, zz in points]


def striped(bands, under=("CatFurLight",), white=()):
    """The spine is dark, the sides change from band to band, the belly is lighter."""
    def pick(band, side):
        if side in (4, 5):
            return "CatWhite" if band in white else under[0]
        if side in (0, 9):
            return "CatBack"
        if side in (3, 6):
            return "CatFurLight" if bands[band] == "CatFur" else "CatFur"
        return bands[band]
    return pick


def cat():
    m = Person("BarnCat")
    F, S, L = "CatFur", "CatStripe", "CatFurLight"
    # Behind: thin over the spine, and the thighs folded beside it.
    rear = m.piece("Rear", (0, 0.030, 0.050))
    rings = [cut(-0.030, 0.070, 0.076, 0.070, 0.066, 0.92), cut(0.015, 0.072, 0.082, 0.073, 0.069, 0.94), cut(0.058, 0.074, 0.086, 0.081, 0.071, 0.96, 0.36), cut(0.098, 0.076, 0.085, 0.084, 0.073, 0.96, 0.34),
             cut(0.138, 0.072, 0.074, 0.076, 0.069, 0.92), cut(0.172, 0.063, 0.052, 0.056, 0.058, 0.90), cut(0.196, 0.055, 0.026, 0.030, 0.034, 0.9)]
    loft(rear, rings, striped([F, S, F, S, F, S]), (None, F))
    for s in (1, -1):
        # A thigh: a flat egg against the side, and the foot that sticks out under it.
        def egg(x, k, dz=0.0):
            shape = [(-0.012, 0.022), (0.020, 0.006), (0.075, 0.004), (0.122, 0.018), (0.140, 0.055), (0.122, 0.096), (0.082, 0.118), (0.038, 0.102), (0.002, 0.066)]
            cy, cz = 0.068, 0.056
            return [Vector((s * x, cy + (y - cy) * k, cz + (z - cz) * k + dz)) for y, z in shape]
        rows = [egg(0.060, 1.0), egg(0.094, 0.94), egg(0.106, 0.62, -0.004)]
        loft(rear, rows if s < 0 else [list(reversed(r)) for r in rows], lambda band, side, s=s: (S if side in (2, 5, 7) else F) if band == 0 else (S if side in (5,) else F), (None, F if s > 0 else L))
        prism(rear, (s * 0.088, 0.060, 0.013), (s * 0.090, -0.022 - 0.012 * (s > 0), 0.012), (0.017, 0.013), (0.0165, 0.012), L, 6, extend=(0.0, 0.0), blunt=(0.013, 0.62), caps=(None, L))

    chest = m.piece("Chest", (0, 0.030, 0.050))
    rings = [cut(0.045, 0.070, 0.074, 0.068, 0.064, 0.9), cut(0.000, 0.070, 0.077, 0.071, 0.066, 0.92), cut(-0.042, 0.072, 0.076, 0.072, 0.068, 0.90), cut(-0.082, 0.076, 0.073, 0.074, 0.071, 0.86),
             cut(-0.118, 0.080, 0.062, 0.066, 0.068, 0.84), cut(-0.146, 0.082, 0.042, 0.046, 0.052, 0.8)]
    loft(chest, rings, striped([F, S, F, S, F], white=(2, 3, 4)), (None, "CatWhite"))

    # A foreleg from the elbow, the paw a blunt block with two dark lines for toes.
    for name, s, start, end, mat, paw in (("PawL", 1, (0.050, -0.098, 0.034), (0.044, -0.200, 0.017), F, "CatWhite"), ("PawR", -1, (-0.050, -0.100, 0.034), (-0.036, -0.176, 0.017), F, L)):
        part = m.piece(name, start)
        start, end = Vector(start), Vector(end)
        prism(part, start + Vector((0, 0.030, 0.008)), start.lerp(end, 0.36), (0.026, 0.027), (0.019, 0.020), S, 6, caps=(None, None))
        prism(part, start.lerp(end, 0.30), start.lerp(end, 0.86), (0.0195, 0.0190), (0.0160, 0.0150), mat, 6, caps=(None, None))
        prism(part, start.lerp(end, 0.80), end + Vector((0, -0.010, 0)), (0.0195, 0.0160), (0.0200, 0.0145), paw, 6, blunt=(0.012, 0.62), caps=(paw, paw))
        for dx in (-0.0065, 0.0065):
            part.box((0.0014, 0.010, 0.0075), end + Vector((dx, -0.0175, 0.0055)), "CatDark", rot=(38, 0, 0), bevel=0.0)

    # The neck and the head in one piece. A narrow skull, the cheeks low, the nose long and straight.
    head = m.piece("Head", (0, -0.122, 0.112))
    neck = [cut(-0.070, 0.086, 0.068, 0.062, 0.058, 0.86), cut(-0.112, 0.106, 0.060, 0.060, 0.062, 0.84), cut(-0.140, 0.128, 0.051, 0.052, 0.058, 0.82), cut(-0.164, 0.148, 0.041, 0.041, 0.046, 0.8)]
    loft(head, neck, striped([F, S, F], ("CatWhite",)), (None, None))
    o = Vector((0, -0.196, 0.160))

    def slice_(y, hw, brow, cheek, top, chin, bridge=0.4):
        half = [(bridge * hw, top), (brow, top * 0.45), (cheek, -0.010), (cheek * 0.66, -chin * 0.85)]
        points = [(0.0, top * 1.03)] + half + [(0.0, -chin)] + [(-x, z) for x, z in reversed(half)]
        return [o + Vector((x, y, z)) for x, z in points]
    skull = [slice_(0.050, 0.024, 0.026, 0.024, 0.024, 0.020), slice_(0.028, 0.040, 0.041, 0.041, 0.039, 0.030, 0.5), slice_(0.000, 0.042, 0.042, 0.046, 0.041, 0.034, 0.5),
             slice_(-0.024, 0.034, 0.034, 0.039, 0.030, 0.033, 0.42), slice_(-0.042, 0.022, 0.018, 0.025, 0.011, 0.030, 0.42), slice_(-0.056, 0.014, 0.010, 0.016, 0.000, 0.026, 0.5)]

    def face(band, side):
        if side in (4, 5):
            return "CatWhite"
        if side in (3, 6):
            return ("CatFur", "CatStripe", "CatFur", "CatFurLight", "CatWhite")[band]
        if side in (0, 9):
            return ("CatBack", "CatStripe", "CatFur", "CatFurLight", "CatFurLight")[band]
        return ("CatStripe", "CatFur", "CatStripe", "CatFur", "CatFurLight")[band]
    loft(head, skull, face, ("CatFur", "CatWhite"))
    # Nose: a small wedge. The mouth: two lines under it.
    tip = o + Vector((0, -0.0575, -0.0045))
    solid(head, [([tip + Vector(v) for v in f], "CatNose") for f in (((-0.0065, 0, 0.004), (0.0065, 0, 0.004), (0, -0.0028, -0.0035)), ((-0.0065, 0, 0.004), (0, 0.006, 0.0085), (0.0065, 0, 0.004)), ((-0.0065, 0, 0.004), (0, -0.0028, -0.0035), (0, 0.004, -0.0035)), ((0.0065, 0, 0.004), (0, 0.004, -0.0035), (0, -0.0028, -0.0035)), ((-0.0065, 0, 0.004), (0, 0.004, -0.0035), (0, 0.006, 0.0085)), ((0.0065, 0, 0.004), (0, 0.006, 0.0085), (0, 0.004, -0.0035)))])
    for s in (-1, 1):
        head.box((0.0085, 0.0012, 0.0012), tip + Vector((s * 0.0040, 0.0008, -0.0115)), "CatDark", rot=(0, s * 28, 0), bevel=0.0)

    # Eyes: on the slope between brow and cheek, oblique. They are not large.
    for name, s in (("EyeL", 1), ("EyeR", -1)):
        a, b_, c, d = skull[3][2 if s > 0 else 8], skull[3][1 if s > 0 else 9], skull[4][1 if s > 0 else 9], skull[4][2 if s > 0 else 8]
        quad = (c, b_, a, d) if s > 0 else (b_, c, d, a)
        # A frame on the face of the head where the eye is, looking out of it.
        middle = (a + b_ + c + d) / 4
        out = (b_ - d).cross(a - c)
        out = out.normalized() if out.y < 0 else -out.normalized()
        across = Vector((1, 0, 0)) - out * out.x
        across.normalize()
        up = out.cross(across) if out.cross(across).z > 0 else across.cross(out)
        frame = Matrix((across, -out, up)).transposed().to_4x4()
        frame = Matrix.Translation(middle + Vector((s * 0.0015, 0, 0.0)) + out * 0.0008) @ frame @ Matrix.Rotation(math.radians(-14 * s), 4, "Y")
        lid = [(-0.0085, 0.0), (0.0, -0.0014), (0.0085, 0.0), (0.0, 0.0014)]
        head.poly([frame @ Vector((x, -0.0004, z)) for x, z in lid], "CatDark")
        eye = m.piece(name, frame @ Vector((0, 0, 0)))
        rim = [(-0.0082, 0.0), (-0.0040, -0.0036), (0.0040, -0.0036), (0.0082, 0.0004), (0.0038, 0.0048), (-0.0038, 0.0046)]
        eye.poly([frame @ Vector((x * 1.14, -0.0006, z * 1.2)) for x, z in rim], "CatDark")
        eye.poly([frame @ Vector((x, -0.0011, z)) for x, z in rim], "CatEye")
        eye.poly([frame @ Vector((x, -0.0015, z)) for x, z in ((-0.0015, 0.0), (0.0, -0.0036), (0.0015, 0.0), (0.0, 0.0044))], "CatDark")
        del quad
    # Whiskers, and on her right side two of them are broken.
    for s, longs in ((1, (0.055, 0.060, 0.050)), (-1, (0.022, 0.058, 0.018))):
        for k, long in enumerate(longs):
            p = o + Vector((s * 0.0125, -0.050, -0.008 - 0.005 * k))
            q = p + Vector((s * long, 0.012 + 0.004 * k, 0.010 - 0.014 * k))
            for w in (0.0007, -0.0007):
                head.poly([p + Vector((0, 0, w)), p - Vector((0, 0, w)), q], "CatWhisker")

    # Ears: thick at the root, which goes down into the skull, fur all round, and a hollow in the side that looks forward.
    for name, s in (("EarL", 1), ("EarR", -1)):
        ear = m.piece(name, o + Vector((s * 0.027, 0.012, 0.028)))

        def p(x, y, z, s=s):
            return o + Vector((s * x, y, z))
        inner, outer, back, point = p(0.007, -0.007, 0.032), p(0.046, -0.003, 0.006), p(0.031, 0.034, 0.012), p(0.039, 0.013, 0.074)
        if s > 0:
            front, rest = [inner, outer, point], [([outer, back, point], S), ([back, inner, point], F)]
        else:
            # What is left after a fight: the point is gone, and there is a slit down from where it was.
            t1, slit, t2, tb = outer.lerp(point, 0.60), p(0.031, 0.003, 0.038), inner.lerp(point, 0.70), back.lerp(point, 0.60)
            front = [inner, outer, t1, slit, t2]
            rest = [([outer, back, tb, t1], S), ([back, inner, t2, tb], F), ([t1, tb, slit], "CatBack"), ([tb, t2, slit], "CatBack")]
        middle = sum(front, Vector()) / len(front)
        rim = [v.lerp(middle, 0.30) for v in front]
        deep = middle + Vector((-s * 0.001, 0.009, -0.004))
        n = len(front)
        solid(ear, rest + [([inner, outer, back], F)] + [([front[k], front[(k + 1) % n], rim[(k + 1) % n], rim[k]], L) for k in range(n)]
              + [([rim[k], rim[(k + 1) % n], deep], "CatEarInside") for k in range(n)])

    # The tail lies round her left side, bent once where a door has had it.
    line = [Vector(p) for p in ((0.012, 0.186, 0.050), (0.066, 0.208, 0.024), (0.118, 0.172, 0.019), (0.144, 0.108, 0.018), (0.140, 0.042, 0.017))]
    size = (0.0185, 0.0170, 0.0160, 0.0150, 0.0100)
    for k in range(4):
        part = m.piece("Tail%d" % (k + 1), line[k])
        half = line[k].lerp(line[k + 1], 0.55)
        prism(part, line[k], half, (size[k], size[k]), (size[k], size[k]), F, 6, extend=(0.007, 0.0), caps=(F, None))
        prism(part, half, line[k + 1], (size[k], size[k]), (size[k + 1], size[k + 1]), "CatBack" if k == 3 else S, 6, extend=(0.0, 0.005), blunt=(0.012, 0.5) if k == 3 else None, caps=(None, "CatBack" if k == 3 else S))
    m.marker("PetHead", (0, -0.186, 0.202))
    m.marker("PetNeck", (0, -0.110, 0.166))
    m.marker("PetBack", (0, 0.010, 0.146))
    m.marker("PetRump", (0, 0.120, 0.160))
    m.marker("Mouth", tuple(o + Vector((0, -0.060, -0.015))))
    every = [v.co for p in m.parts for v in p.bm.verts]
    print("CAT tris=%d long=%.3f high=%.3f" % (sum(len(f.verts) - 2 for p in m.parts for f in p.bm.faces), max(v.y for v in every) - min(v.y for v in every), max(v.z for v in every)))
    m.export(os.path.join(people.OUT, "barn_cat.glb"))


def petting_hand():
    m = kit.Model("Own_Hand_Pet")
    p = m.part("Hand", weighted=False)
    wrist = Vector((0.0, -0.085, 0.030))
    own.grip(m, p, "R", wrist, Vector((0.02, 1.0, -0.17)), (0.0, 0.17, 1.0), (-1, 0, 0), "OwnSkin", wide=1.11, long=1.02, thick=1.05, curl=(13.0, 16.0), spread=1.05, knuckle="OwnKnuckle", thumb_curl=3.0)
    own.sleeve(m.part("Sleeve", weighted=False), wrist, wrist + Vector((0.10, -0.66, 0.16)), own.WRIST, 1, far=1.6)
    m.export(os.path.join(people.OUT, "own_hand_pet.glb"))


cat()
petting_hand()
print("CAT_OK")
