"""What the four who answer the note put down when they sit: on the table, and over the back of the chair.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_applicant_things.py

On the table, origin on the table under the middle, the side towards whoever put it there is -Y:
malin_phone.glb       Her telephone, face up, with a tail of plaited thread she made in a lesson.
kent_handset.glb      The test telephone of a lineman, 29 years old: a yellow handset with a hook for the belt, a curled lead and two clips.
dragan_folder.glb     A green folder with papers a little out of line, and on it the key of the taxi with a wooden tag.
marita_diary.glb      The diary of a haulage firm for a year that is over, thick with lists, held together by a wide rubber band.

Over a chair, origin on the floor under the middle of its seat as with the chairs, made for a back whose top is at 0.85:
malin_coat.glb        A green parka from an army surplus shop, its hood with a worn edge of fur.
kent_coat.glb         An overcoat, brushed, hung as a coat is hung: the shoulders on the corners.
marita_coat.glb       A short checked jacket, hung in one move.
Dragan keeps his on. It is the one he drives in.
"""
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_export = kit.Model.export
kit.Model.export = lambda self, path: None
import make_people_2  # noqa: E402
from make_people_2 import CLOTH, OUT, PLAIN, WOOL, loft, prism, slab  # noqa: E402
kit.Model.export = _export

COLOURS = {
    "ThingPhone": ("#6F7577", 0.42, PLAIN), "ThingPhoneDark": ("#24282A", 0.22, PLAIN), "ThingThread": ("#B0573C", 0.95, WOOL), "ThingThreadBlue": ("#4B6C86", 0.95, WOOL),
    "ThingYellow": ("#C69A2E", 0.52, PLAIN), "ThingBlack": ("#242424", 0.68, PLAIN), "ThingSteel": ("#93938F", 0.38, {"dust": 0.0, "metallic": 0.85}), "ThingRed": ("#A23A2E", 0.62, PLAIN),
    "ThingFolder": ("#8A9A6B", 0.8, PLAIN), "ThingPaper": ("#E4DECB", 0.9, PLAIN), "ThingWood": ("#A07A4C", 0.72, PLAIN),
    "ThingDiary": ("#6A2F33", 0.72, PLAIN), "ThingBand": ("#B98F63", 0.85, PLAIN),
    "CoatParka": ("#5C6146", 0.95, CLOTH), "CoatParkaDark": ("#474B37", 0.95, CLOTH), "CoatFur": ("#A8987E", 0.99, WOOL), "CoatLining": ("#8A5A3A", 0.93, CLOTH),
    "CoatWool": ("#3C4450", 0.96, WOOL), "CoatWoolDark": ("#2C323C", 0.96, WOOL), "CoatSilk": ("#6D6A78", 0.6, PLAIN),
    "CoatCheck": ("#7E4A3C", 0.95, WOOL), "CoatCheckDark": ("#4A3431", 0.95, WOOL), "CoatCheckLight": ("#A98F72", 0.95, WOOL),
}
for _name, (_colour, _rough, _extra) in COLOURS.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)


def save(m, name):
    print("THING", name, sum(len(f.verts) - 2 for p in m.parts for f in p.bm.faces))
    m.export(os.path.join(OUT, name + ".glb"))


def flat(part, frame, wide, deep, z0, z1, mat, top=None, grow=1.0):
    """A plate lying down, its upper edge a little smaller."""
    a = [(-wide / 2, -deep / 2), (wide / 2, -deep / 2), (wide / 2, deep / 2), (-wide / 2, deep / 2)]
    loft(part, [[frame @ Vector((x * g, y * g, z)) for x, y in a] for z, g in ((z0, 1.0), (z1, grow))], mat, (None, top or mat))


def turned(x, y, degrees):
    return Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(degrees), 4, "Z")


def thread(part, points, radius, mat, n=4):
    for a, b in zip(points[:-1], points[1:]):
        prism(part, a, b, (radius, radius), (radius, radius), mat, n=n, extend=(radius * 0.5, radius * 0.5), caps=(mat, mat))


# ---------------------------------------------------------------------------
# On the table

def malin_phone():
    m = kit.Model("MalinPhone")
    b = m.root
    f = turned(0, 0, 8)
    flat(b, f, 0.046, 0.102, 0.000, 0.0125, "ThingPhone", grow=0.95)
    flat(b, f @ Matrix.Translation((0, 0.018, 0)), 0.038, 0.052, 0.0120, 0.0132, "ThingPhoneDark")
    # the keys: a cross and three rows
    flat(b, f @ Matrix.Translation((0, -0.018, 0)), 0.014, 0.011, 0.0120, 0.0136, "ThingPhoneDark")
    for row in range(3):
        for col in range(3):
            flat(b, f @ Matrix.Translation((-0.0125 + 0.0125 * col, -0.0290 - 0.0070 * row, 0)), 0.0100, 0.0046, 0.0120, 0.0132, "ThingPhoneDark")
    # a corner that has met a pavement
    flat(b, f @ Matrix.Translation((0.0195, 0.0470, 0)), 0.007, 0.007, 0.0115, 0.0129, "ThingPaper")
    points = [f @ Vector(p) for p in ((-0.018, 0.050, 0.006), (-0.027, 0.066, 0.004), (-0.021, 0.084, 0.0035), (-0.032, 0.100, 0.0035), (-0.028, 0.116, 0.0035))]
    thread(b, points, 0.0028, "ThingThread")
    thread(b, [p + Vector((0.0036, -0.001, 0)) for p in points[1:]], 0.0024, "ThingThreadBlue")
    save(m, "malin_phone")


def kent_handset():
    m = kit.Model("KentHandset")
    b = m.root
    f = turned(0, 0, 0)

    def cut(x, w, z0, z1):
        return [f @ Vector((x, y * w, z)) for y, z in ((-1.0, z0 + 0.006), (-0.72, z0), (0.72, z0), (1.0, z0 + 0.006), (0.86, z1 - 0.006), (0.55, z1), (-0.55, z1), (-0.86, z1 - 0.006))]
    # it lies on the ear and the mouth, and the grip is a bridge between them
    rows = [cut(-0.112, 0.020, 0.004, 0.030), cut(-0.104, 0.027, 0.000, 0.042), cut(-0.066, 0.027, 0.000, 0.046), cut(-0.050, 0.019, 0.014, 0.048), cut(0.052, 0.019, 0.016, 0.050),
            cut(0.068, 0.026, 0.000, 0.050), cut(0.104, 0.027, 0.000, 0.046), cut(0.114, 0.020, 0.005, 0.034)]
    loft(b, rows, lambda band, side: "ThingYellow", ("ThingYellow", "ThingYellow"))
    # ten keys on the back of the grip, rubbed
    for k in range(10):
        flat(b, f @ Matrix.Translation((-0.036 + 0.018 * (k // 2), -0.008 + 0.016 * (k % 2), 0)), 0.0110, 0.0110, 0.0475, 0.0525, "ThingBlack", grow=0.86)
    flat(b, f @ Matrix.Translation((0.086, 0.0, 0)), 0.018, 0.026, 0.0470, 0.0512, "ThingRed", grow=0.9)
    # the hook for the belt
    thread(b, [f @ Vector(p) for p in ((0.112, 0.0, 0.026), (0.130, 0.0, 0.030), (0.142, 0.006, 0.022), (0.146, 0.010, 0.010), (0.134, 0.012, 0.004))], 0.0024, "ThingSteel")
    # the lead, curled as it wants to, and its two clips
    points = []
    for k in range(37):
        t = k / 36.0
        c = Vector((-0.118 - 0.030 * math.sin(t * 2.4) - 0.03 * t, 0.010 + 0.085 * t, 0.010))
        points.append(c + Vector((0.0, 0.0085 * math.sin(k * 2.05), 0.0075 * math.cos(k * 2.05))))
    thread(b, points, 0.0022, "ThingBlack", n=3)
    end = points[-1]
    for side, mat, way in ((1, "ThingRed", 24.0), (-1, "ThingBlack", -31.0)):
        t = Matrix.Translation(end) @ Matrix.Rotation(math.radians(way), 4, "Z")
        tip = t @ Vector((side * 0.004, 0.034, -0.0065))
        thread(b, [end, tip], 0.0015, "ThingBlack", n=3)
        g = Matrix.Translation((tip.x, tip.y, 0)) @ Matrix.Rotation(math.radians(way), 4, "Z")
        loft(b, [[g @ Vector((x * w, y, z)) for x, z in ((-1, 0.0005), (1, 0.0005), (0.7, h), (-0.7, h))] for y, w, h in ((0.0, 0.0045, 0.009), (0.022, 0.0050, 0.010))], mat, (mat, mat))
        loft(b, [[g @ Vector((x * w, y, z)) for x, z in ((-1, 0.0010), (1, 0.0010), (0.7, h), (-0.7, h))] for y, w, h in ((0.022, 0.0035, 0.007), (0.042, 0.0014, 0.003))], "ThingSteel", ("ThingSteel", "ThingSteel"))
    save(m, "kent_handset")


def dragan_folder():
    m = kit.Model("DraganFolder")
    b = m.root
    flat(b, turned(0, 0, 0), 0.226, 0.312, 0.0000, 0.0016, "ThingFolder")
    for x, y, a, z in ((0.004, -0.004, 0.8, 0.0016), (-0.003, 0.006, -1.4, 0.0028), (0.006, 0.002, 0.3, 0.0040)):
        flat(b, turned(x, y, a), 0.210, 0.297, z, z + 0.0011, "ThingPaper")
    flat(b, turned(-0.002, 0.000, -0.6), 0.224, 0.310, 0.0052, 0.0068, "ThingFolder")
    flat(b, turned(0.084, 0.092, -0.6), 0.046, 0.090, 0.0068, 0.0074, "ThingPaper")
    # the key of the taxi, on a tag of wood that cannot be forgotten in a pocket
    t = turned(-0.040, -0.060, 34)
    flat(b, t, 0.074, 0.030, 0.0068, 0.0150, "ThingWood", grow=0.94)
    ring = [t @ Vector((0.034 + 0.011 * (1 - math.cos(a)), 0.011 * math.sin(a), 0.0110)) for a in [math.tau * k / 9 for k in range(10)]]
    thread(b, ring, 0.0012, "ThingSteel", n=3)
    k = t @ turned(0.062, -0.004, -48)
    flat(b, k, 0.030, 0.026, 0.0070, 0.0125, "ThingBlack", grow=0.9)
    flat(b, k @ Matrix.Translation((0.034, 0.0, 0)), 0.042, 0.0075, 0.0080, 0.0105, "ThingSteel")
    save(m, "dragan_folder")


def marita_diary():
    m = kit.Model("MaritaDiary")
    b = m.root
    flat(b, turned(0, 0, 0), 0.152, 0.214, 0.0000, 0.0030, "ThingDiary")
    flat(b, turned(0.003, 0, 0), 0.141, 0.203, 0.0030, 0.0225, "ThingPaper", grow=0.995)
    flat(b, turned(0, 0, 0.6), 0.152, 0.214, 0.0230, 0.0262, "ThingDiary")
    prism(b, (-0.075, -0.107, 0.0131), (-0.075, 0.107, 0.0131), (0.0060, 0.0131), (0.0060, 0.0131), "ThingDiary", n=6, caps=("ThingDiary", "ThingDiary"))
    # lists that have been put in and never taken out
    for x, y, a, z in ((0.012, 0.010, 3.0, 0.0085), (0.016, -0.014, -4.5, 0.0132), (0.010, 0.020, 7.0, 0.0178)):
        flat(b, turned(x, y, a), 0.144, 0.190, z, z + 0.0007, "ThingPaper")
    # the band goes round all of it
    x = 0.038
    loft(b, [[Vector((x + s * 0.0045 + 0.004 * w, w * 0.1085, z)) for s in (-1, 1)] for w, z in ((-1, 0.0), (-1, 0.0274), (1, 0.0274), (1, 0.0))], "ThingBand")
    save(m, "marita_diary")


# ---------------------------------------------------------------------------
# Over the back of a chair

def hung(m, mat, dark, wide, end, lean, fold, lining=None, seams=True):
    """A coat over a back whose top corners are at x 0.19, y 0.245 and z 0.85. `wide` is half its breadth at the shoulders, `end` how far from the floor
    it ends behind. `lean` lets one side hang lower."""
    b = m.root
    top = 0.872
    # Over the shoulders, down behind the back of the chair, and in front of it as far as the seat.
    rows = []
    for z, w, front, back in ((top, 0.45, 0.236, 0.262), (top - 0.018, 0.80, 0.214, 0.285), (top - 0.060, 1.00, 0.200, 0.300), (top - 0.190, 1.04, 0.188, 0.312), (0.600, 1.00, 0.180, 0.312), (0.500, 1.02, 0.190, 0.316)):
        rows.append(around(z, wide * w, front, back, lean, fold * (top - z) / 0.4))
    loft(b, rows[::-1], lambda band, side: dark if side in (1, 5) and seams else mat, (lining or dark, mat))
    skirt = []
    for z, w, front, back in ((0.500, 1.02, 0.252, 0.316), ((0.5 + end) / 2, 1.07, 0.246, 0.328), (end, 1.12, 0.238, 0.340)):
        skirt.append(around(z, wide * w, front, back, lean, fold * (top - z) / 0.4))
    loft(b, skirt[::-1], lambda band, side: dark if side in (1, 5) and seams else mat, (lining or dark, mat))
    for s in (1, -1):
        shoulder = Vector((s * wide * 0.96, 0.262, top - 0.070 + lean * s * wide))
        elbow = shoulder + Vector((s * 0.034, 0.012, -0.235))
        cuff = elbow + Vector((-s * 0.010 + 0.006, -0.036 if s > 0 else -0.012, -0.235))
        prism(b, shoulder, elbow, (0.044, 0.056), (0.050, 0.052), mat, phase=0.5, extend=(0.020, 0.004), caps=(mat, mat))
        prism(b, elbow, cuff, (0.050, 0.051), (0.045, 0.047), mat, phase=0.5, extend=(0.004, 0.0), caps=(mat, lining or dark))
        prism(b, cuff + Vector((0, 0, 0.040)), cuff + Vector((0, 0, 0.004)), (0.0490, 0.0510), (0.0480, 0.0500), dark, phase=0.5, caps=(dark, lining or dark))
    return rows


def around(z, w, front, back, lean, wave):
    """Eight corners round the back of the chair, the cloth in a fold or two."""
    middle = (front + back) / 2
    pts = [(-w * 0.86, front), (w * 0.86, front), (w, middle), (w * 0.88, back), (w * 0.34, back + 0.020 * wave), (-w * 0.06, back - 0.012 * wave), (-w * 0.46, back + 0.024 * wave), (-w, middle)]
    return [Vector((x, y, z + lean * x)) for x, y in pts]


def malin_coat():
    m = kit.Model("MalinCoat")
    hung(m, "CoatParka", "CoatParkaDark", 0.226, 0.215, 0.050, 1.1, "CoatLining")
    b = m.root
    # the hood hangs behind, open upwards, with what is left of the fur
    hood = [[Vector(p) for p in row] for row in (
        ((-0.060, 0.310, 0.690), (0.066, 0.310, 0.695), (0.082, 0.345, 0.690), (0.040, 0.388, 0.670), (-0.036, 0.390, 0.668), (-0.080, 0.346, 0.684)),
        ((-0.110, 0.292, 0.800), (0.112, 0.292, 0.812), (0.142, 0.345, 0.806), (0.078, 0.410, 0.776), (-0.070, 0.412, 0.770), (-0.140, 0.346, 0.796)),
        ((-0.104, 0.272, 0.880), (0.106, 0.272, 0.894), (0.136, 0.330, 0.884), (0.080, 0.392, 0.842), (-0.074, 0.394, 0.836), (-0.134, 0.330, 0.872)))]
    loft(b, hood, "CoatParka", ("CoatParkaDark", "CoatLining"))
    rim = hood[2] + hood[2][:1]
    for i, (p, q) in enumerate(zip(rim[:-1], rim[1:])):
        r = (0.0170, 0.0145, 0.0185, 0.0150, 0.0175, 0.0140)[i]
        prism(b, p, q, (r, r), (r * 0.94, r * 1.05), "CoatFur", n=5, extend=(0.006, 0.006), caps=("CoatFur", "CoatFur"))
    # the cords in the waist
    for x, z in ((-0.066, 0.44), (0.048, 0.40)):
        prism(b, (x, 0.334, 0.545), (x + 0.012, 0.348, z), (0.0032, 0.0032), (0.0032, 0.0032), "CoatFur", n=4, caps=(None, "CoatFur"))
    save(m, "malin_coat")


def kent_coat():
    m = kit.Model("KentCoat")
    rows = hung(m, "CoatWool", "CoatWoolDark", 0.232, 0.175, 0.004, 0.55, "CoatSilk", seams=False)
    b = m.root
    # the collar, folded down behind, and the slit below
    loft(b, [[Vector((x, y, z)) for x, y in ((-w, 0.236), (w, 0.236), (w * 1.06, 0.296), (-w * 1.06, 0.296))] for z, w in ((0.832, 0.104), (0.868, 0.098), (0.886, 0.088))], "CoatWoolDark", ("CoatWoolDark", "CoatSilk"))
    slab(b, kit._matrix((0.006, 0.344, 0.300), (0, 0, 0)), [(-0.122, 0.0022, 0.006, 0, 0), (0.120, 0.0016, 0.004, 0, -0.012)], "CoatSilk", ("CoatSilk", "CoatSilk"))
    save(m, "kent_coat")


def marita_coat():
    m = kit.Model("MaritaCoat")
    rows = hung(m, "CoatCheck", "CoatCheckDark", 0.214, 0.400, -0.075, 0.9, "CoatCheckLight")
    b = m.root
    # the check: two bands across the back and two down
    for z, h, mat in ((0.735, 0.026, "CoatCheckDark"), (0.700, 0.008, "CoatCheckLight"), (0.560, 0.026, "CoatCheckDark"), (0.525, 0.008, "CoatCheckLight")):
        a, c = around(z + h / 2, 0.2250, 0.180, 0.3145, -0.075, 0.42), around(z - h / 2, 0.2250, 0.180, 0.3155, -0.075, 0.46)
        loft(b, [[p + (p - Vector((0, 0.25, p.z))).normalized() * 0.003 for p in row] for row in (c, a)], mat, (mat, mat))
    loft(b, [[Vector((x, y, z - 0.075 * x)) for x, y in ((-w, 0.232), (w, 0.232), (w * 1.1, 0.300), (-w * 1.1, 0.300))] for z, w in ((0.838, 0.092), (0.884, 0.080))], "CoatCheckDark", ("CoatCheckDark", "CoatCheckLight"))
    save(m, "marita_coat")


make_people_2.PEOPLE = COLOURS
make_people_2.write_materials()
malin_phone()
kent_handset()
dragan_folder()
marita_diary()
malin_coat()
kent_coat()
marita_coat()
print("APPLICANT_THINGS_OK")
