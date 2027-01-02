"""What the models of the packing room at Barometerboden have in common (make_baro_*.py).

One material for all of them: `BaroThings`. Its colours are written into the corners of the model, as the eye counts them, and the
fourth number says what the thing is made of: see game/materials/shaders/barometerboden_things.gdshader. So a thing is one draw,
however many colours it has. Dials have a material of their own, `BaroDial`.

Lagerlund's handwriting is here as well: capitals in one stroke, as somebody writes who has filled in labels for thirty years.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.TEXT_STEPS = 2
OUT = kit.out_dir(sys.argv)
CARD, SATIN, GLOSS, WOOD, POLISHED, BRASS, IRON, TINTED = range(8)
STATION, REGULATOR, CUCKOO, KITCHEN, SHIP, ELECTRIC, PAINTED, MANTEL, PAPER, TALL, GLASS, DAMP = range(12)

# name: (colour, what it is made of)
COLOURS = {
    # wood
    "Walnut": ("#5B3A22", POLISHED), "WalnutDark": ("#41281A", POLISHED), "Oak": ("#7D5A33", POLISHED), "Birch": ("#A8824F", POLISHED), "Carved": ("#38241A", WOOD),
    "Pine": ("#A98556", WOOD), "PineOld": ("#8A6B45", WOOD), "PineGrey": ("#7C6C55", WOOD), "BenchWood": ("#8E6A42", WOOD), "BenchWorn": ("#A78558", WOOD), "Hardboard": ("#6E4F33", WOOD),
    "Mahogany": ("#5A2C1B", POLISHED), "BlackWood": ("#1E1916", POLISHED),
    # metal
    "Brass": ("#B8924A", BRASS), "BrassOld": ("#8C6E3C", BRASS), "Copper": ("#9A5E3C", BRASS), "Iron": ("#34363A", IRON), "Steel": ("#9EA2A3", IRON), "SteelDark": ("#5C6063", IRON),
    "CastBlack": ("#1C1E1F", SATIN), "CastGreen": ("#27352D", SATIN),
    # paint, plastic, enamel
    "Tint": ("#FFFFFF", TINTED), "White": ("#D9D6CB", GLOSS), "Cream": ("#D8CDAF", GLOSS), "Ink": ("#161514", GLOSS), "HandBlack": ("#141414", SATIN), "HandBlue": ("#1C2B4A", IRON), "HandRed": ("#B22A1C", SATIN),
    "Bone": ("#C9BD9E", SATIN), "MoraPaint": ("#8496A0", SATIN), "MoraDark": ("#5E6F7A", SATIN), "MoraGold": ("#A98C4E", BRASS), "WallPaint": ("#7A7357", SATIN), "FramePaint": ("#C9BF9F", SATIN), "FrameWorn": ("#B5A884", SATIN),
    "LampGreen": ("#2F4A3C", GLOSS), "LampWhite": ("#E4DFD0", GLOSS), "Beige": ("#BDB49A", SATIN), "BeigeOld": ("#ADA283", SATIN), "PlasticGrey": ("#8B8B85", SATIN), "PlasticDark": ("#35363A", SATIN), "Black": ("#121212", SATIN),
    "Rubber": ("#1A1A1B", SATIN), "RadiatorCream": ("#CFC8B2", SATIN), "RedPaint": ("#8E2F23", SATIN), "GreenBox": ("#4C5B46", SATIN),
    # paper, card, cloth
    "Card": ("#A5814F", CARD), "CardPale": ("#B99A68", CARD), "CardDark": ("#876540", CARD), "CardGrey": ("#8F8872", CARD), "CardWhite": ("#CFC9B6", CARD), "CardGreen": ("#7D8568", CARD), "Kraft": ("#A67C48", CARD), "KraftDark": ("#8B6539", CARD),
    "Paper": ("#DAD6C8", CARD), "PaperOld": ("#CFC3A2", CARD), "Label": ("#D9D2BA", CARD), "Tape": ("#B4935A", SATIN), "String": ("#C8B48A", CARD), "Pencil": ("#3A3836", CARD), "PenBlue": ("#2A3657", CARD), "PenRed": ("#A3342A", CARD), "PrintDark": ("#25231F", CARD),
    "WoodWool": ("#CDB27C", CARD), "WoodWoolDark": ("#A98C57", CARD), "Gilt": ("#C9A253", BRASS), "GiltBack": ("#6B5327", SATIN), "Cloth": ("#8C8674", CARD), "ClothDark": ("#6B675B", CARD), "Curtain": ("#5B4634", CARD), "CurtainDark": ("#48372A", CARD),
    "CoatWool": ("#4A4B4C", CARD), "ScarfRed": ("#7C3029", CARD), "Coir": ("#6C5434", CARD), "Dust": ("#A39D90", CARD), "DustThin": ("#A79F88", SATIN), "Dark": ("#0C0B0A", CARD),
}
MATS = {}


def r(x, y, z):
    """A place in the room, as tools/godot/build_barometerboden.gd counts, in Blender's directions."""
    return (x, -z, y)


# ---------------------------------------------------------------- one material

def _build(part, parent, plain=kit.Part.build):
    # The kit asks for every colour by name, also for those that end up in the corners.
    for name, (code, _) in COLOURS.items():
        kit.MATERIALS.setdefault(name, (code, 0.0, 0.6, 0.0, 1.0))
    for style in range(12):
        kit.MATERIALS.setdefault("Dial_%d" % style, ("#D8D2C0", 0.0, 0.6, 0.0, 1.0))
    obj = plain(part, parent)
    pivot = getattr(part, "pivot", None)
    if pivot is not None:
        obj.data.transform(Matrix.Translation(-Vector(pivot)))
        obj.location = pivot
    mesh = obj.data
    names = [m.name.split(".")[0] for m in mesh.materials]
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mesh.color_attributes.active_color = layer
    kept = []
    where = {}
    for i, name in enumerate(names):
        shown = "BaroDial" if name.startswith("Dial_") else ("BaroThings" if name in COLOURS else name)
        if shown not in kept:
            kept.append(shown)
        where[i] = kept.index(shown)
    said = {}
    for i, name in enumerate(names):
        if name in COLOURS:
            code, kind = COLOURS[name]
            said[i] = tuple(int(code[k:k + 2], 16) / 255.0 for k in (1, 3, 5)) + ((kind + 0.5) / 8.0,)
        elif name.startswith("Dial_"):
            said[i] = (int(name[5:]) * 8.0 / 255.0, 0.0, 0.0, 1.0)
        else:
            said[i] = (1.0, 1.0, 1.0, 1.0)
    slots = [0] * len(mesh.polygons)
    mesh.polygons.foreach_get("material_index", slots)
    paint = [0.0] * (len(mesh.loops) * 4)
    for poly, slot in zip(mesh.polygons, slots):
        for loop in poly.loop_indices:
            paint[loop * 4:loop * 4 + 4] = said[slot]
    layer.data.foreach_set("color", paint)
    mesh.materials.clear()
    for name in kept:
        mesh.materials.append(kit._material(name))
    mesh.polygons.foreach_set("material_index", [where[s] for s in slots])
    mesh.update()
    return obj


kit.Part.build = _build
for extra in ("BaroThings", "BaroDial", "BaroPane", "BaroDialPane"):
    kit.MATERIALS.setdefault(extra, ("#B0A890", 0.0, 0.6, 0.0, 1.0))


def save(m, file):
    """As kit.Model.export, with the colours in the corners."""
    root = m.parts[0].build(None)
    if m.leads:
        import json
        root["leads"] = json.dumps(m.leads, separators=(",", ":"))
    made = {}
    for part in m.parts[1:]:
        # `under` is a part that takes this one with it when it moves.
        above = getattr(part, "under", None)
        obj = part.build(made.get(above, root))
        made[part] = obj
        if above is not None:
            obj.location = Vector(getattr(part, "pivot", (0, 0, 0))) - Vector(above.pivot)
    for name, loc, rot in m.markers:
        empty = bpy.data.objects.new(name, None)
        empty.parent = root
        empty.location = loc
        empty.rotation_euler = tuple(math.radians(a) for a in rot)
        bpy.context.scene.collection.objects.link(empty)
    path = os.path.join(OUT, file + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_extras=bool(m.leads), export_vertex_color="ACTIVE")
    tris = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            tris += len(obj.data.loop_triangles)
    print("MODEL_EXPORT_OK name=%s tris=%d objects=%d markers=%d path=%s" % (file, tris, len(m.parts), len(m.markers), path))


def moving(m, name, pivot, under=None):
    """A part that turns round `pivot`, and goes along when `under` moves."""
    part = m.part(name, weighted=False)
    part.pivot = pivot
    part.under = under
    return part


# ---------------------------------------------------------------- shapes

def turned(rot):
    return kit._matrix((0, 0, 0), rot)


def extrude(part, outline, y0, y1, mat, side=None, loc=(0, 0, 0), rot=(0, 0, 0), smooth_under=30.0):
    """A board sawn to an outline of (x, z), anticlockwise seen from the front. y0 is its front."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    front = [tmp.verts.new((x, y0, z)) for x, z in outline]
    back = [tmp.verts.new((x, y1, z)) for x, z in outline]
    faces = [tmp.faces.new(front), tmp.faces.new(list(reversed(back)))]
    long_x = max(p[0] for p in outline) - min(p[0] for p in outline) > max(p[1] for p in outline) - min(p[1] for p in outline)
    for f in faces:
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = (c.x, c.z) if long_x else (c.z, c.x)
    part._merge(tmp, mat, loc, rot)
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    n = len(outline)
    run = 0.0
    for i in range(n):
        (ax, az), (bx, bz) = outline[i], outline[(i + 1) % n]
        step = math.hypot(bx - ax, bz - az)
        vs = [tmp.verts.new(c) for c in ((ax, y0, az), (ax, y1, az), (bx, y1, bz), (bx, y0, bz))]
        f = tmp.faces.new(vs)
        for loop, c in zip(f.loops, ((run, 0), (run, y1 - y0), (run + step, y1 - y0), (run + step, 0))):
            loop[uv].uv = c
        run += step
    bmesh.ops.remove_doubles(tmp, verts=tmp.verts, dist=1e-6)
    part._merge(tmp, side or mat, loc, rot)


def rounded(w, h, radius, steps=5, power=1.0, cx=0.0, cz=0.0):
    """The outline of a rectangle with round corners."""
    out = []
    for sx, sz, a0 in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        for i in range(steps + 1):
            a = math.radians(a0 + 90 * i / steps)
            out.append((cx + sx * (w / 2 - radius) + radius * math.cos(a), cz + sz * (h / 2 - radius) + radius * math.sin(a)))
    return out


def dial(part, radius, style, loc=(0, 0, 0), segs=40, rot=(0, 0, 0)):
    """A round dial that looks to the front, with its picture from corner to corner."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    ring = [tmp.verts.new((radius * math.cos(math.tau * i / segs), 0.0, radius * math.sin(math.tau * i / segs))) for i in range(segs)]
    face = tmp.faces.new(ring)
    if face.normal.y > 0 or (face.normal_update() or face.normal.y > 0):
        face.normal_flip()
    for loop in face.loops:
        c = loop.vert.co
        loop[uv].uv = (0.5 + c.x / radius * 0.5, 0.5 + c.z / radius * 0.5)
    part._merge(tmp, "Dial_%d" % style, loc, rot)


def flat(part, outline, y, mat, loc=(0, 0, 0), rot=(0, 0, 0)):
    """One flat face that looks to the front. The points may come either way round."""
    area = sum(outline[i][0] * outline[(i + 1) % len(outline)][1] - outline[(i + 1) % len(outline)][0] * outline[i][1] for i in range(len(outline)))
    pts = list(outline) if area > 0 else list(reversed(outline))
    part.poly([(x, y, z) for x, z in pts], mat, loc, rot)


def ring_disc(cx, cz, radius, segs=14):
    return [(cx + radius * math.cos(math.tau * i / segs), cz + radius * math.sin(math.tau * i / segs)) for i in range(segs)]


def pointer(part, kind, length, wide, y, mat, tail=0.0):
    """One hand that points at twelve."""
    w = wide / 2
    if kind == "bar":
        flat(part, [(-w, -tail), (w, -tail), (w * 0.72, length), (-w * 0.72, length)], y, mat)
    elif kind == "sword":
        flat(part, [(-w * 0.45, -tail), (w * 0.45, -tail), (w, length * 0.62), (0, length), (-w, length * 0.62)], y, mat)
    elif kind == "spade":
        flat(part, [(-w * 0.30, -tail), (w * 0.30, -tail), (w * 0.24, length * 0.60), (-w * 0.24, length * 0.60)], y, mat)
        flat(part, [(0, length * 0.56), (w * 0.9, length * 0.66), (w * 0.75, length * 0.76), (w * 0.18, length * 0.80), (0, length), (-w * 0.18, length * 0.80), (-w * 0.75, length * 0.76), (-w * 0.9, length * 0.66)], y - 0.0002, mat)
    elif kind == "ring":
        flat(part, [(-w * 0.35, -tail), (w * 0.35, -tail), (w * 0.28, length * 0.70), (-w * 0.28, length * 0.70)], y, mat)
        n = 12
        for i in range(n):
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            c = length * 0.70 + w
            flat(part, [(w * k * math.sin(t), c + w * k * math.cos(t)) for k, t in ((1, a), (1, b), (0.5, b), (0.5, a))], y, mat)
        flat(part, [(-w * 0.28, length * 0.70 + 1.9 * w), (w * 0.28, length * 0.70 + 1.9 * w), (0, length)], y, mat)
    elif kind == "thin":
        flat(part, [(-w, -tail), (w, -tail), (w * 0.5, length), (-w * 0.5, length)], y, mat)
        if tail:
            flat(part, ring_disc(0, -tail * 0.78, wide * 2.2, 10), y - 0.0002, mat)
    flat(part, ring_disc(0, 0, max(wide * 0.72, 0.0032), 12), y - 0.0003, mat)


# ---------------------------------------------------------------- how Lagerlund writes

_O = [(0.30, 1.0), (0.08, 0.80), (0.02, 0.45), (0.12, 0.10), (0.34, 0.0), (0.56, 0.16), (0.62, 0.52), (0.52, 0.86), (0.30, 1.0)]
LETTERS = {
    "A": [[(0.0, 0.0), (0.33, 1.0), (0.64, 0.0)], [(0.10, 0.34), (0.58, 0.36)]],
    "B": [[(0.06, 0.0), (0.06, 1.0), (0.42, 0.96), (0.50, 0.76), (0.40, 0.56), (0.08, 0.53)], [(0.40, 0.54), (0.58, 0.32), (0.46, 0.06), (0.02, 0.0)]],
    "C": [[(0.60, 0.84), (0.40, 1.0), (0.14, 0.84), (0.03, 0.46), (0.16, 0.10), (0.42, 0.0), (0.62, 0.14)]],
    "D": [[(0.06, 0.0), (0.06, 1.0), (0.38, 0.92), (0.60, 0.55), (0.42, 0.10), (0.02, 0.0)]],
    "E": [[(0.52, 1.0), (0.06, 0.98), (0.06, 0.0), (0.54, 0.02)], [(0.06, 0.52), (0.42, 0.54)]],
    "F": [[(0.54, 1.0), (0.06, 0.98), (0.06, 0.0)], [(0.06, 0.52), (0.42, 0.54)]],
    "G": [[(0.60, 0.84), (0.40, 1.0), (0.14, 0.84), (0.03, 0.46), (0.16, 0.08), (0.46, 0.0), (0.62, 0.14), (0.62, 0.42), (0.38, 0.42)]],
    "H": [[(0.06, 1.0), (0.06, 0.0)], [(0.58, 1.0), (0.58, 0.0)], [(0.06, 0.50), (0.58, 0.54)]],
    "I": [[(0.12, 1.0), (0.12, 0.0)]],
    "J": [[(0.46, 1.0), (0.46, 0.20), (0.30, 0.0), (0.04, 0.14)]],
    "K": [[(0.06, 1.0), (0.06, 0.0)], [(0.56, 1.0), (0.08, 0.46), (0.60, 0.0)]],
    "L": [[(0.06, 1.0), (0.06, 0.0), (0.52, 0.03)]],
    "M": [[(0.04, 0.0), (0.10, 1.0), (0.40, 0.34), (0.70, 1.0), (0.78, 0.0)]],
    "N": [[(0.06, 0.0), (0.06, 1.0), (0.58, 0.0), (0.60, 1.0)]],
    "O": [_O], "0": [_O],
    "P": [[(0.06, 0.0), (0.06, 1.0), (0.44, 0.96), (0.56, 0.74), (0.42, 0.50), (0.08, 0.46)]],
    "Q": [_O, [(0.38, 0.22), (0.68, -0.08)]],
    "R": [[(0.06, 0.0), (0.06, 1.0), (0.44, 0.96), (0.54, 0.76), (0.42, 0.54), (0.08, 0.50), (0.60, 0.0)]],
    "S": [[(0.54, 0.88), (0.32, 1.0), (0.08, 0.84), (0.14, 0.60), (0.46, 0.44), (0.54, 0.18), (0.30, 0.0), (0.02, 0.12)]],
    "T": [[(0.0, 0.98), (0.62, 1.0)], [(0.30, 0.98), (0.30, 0.0)]],
    "U": [[(0.06, 1.0), (0.06, 0.24), (0.28, 0.0), (0.54, 0.20), (0.58, 1.0)]],
    "V": [[(0.0, 1.0), (0.30, 0.0), (0.62, 1.0)]],
    "W": [[(0.0, 1.0), (0.20, 0.0), (0.42, 0.72), (0.62, 0.0), (0.84, 1.0)]],
    "X": [[(0.02, 1.0), (0.58, 0.0)], [(0.58, 1.0), (0.0, 0.0)]],
    "Y": [[(0.0, 1.0), (0.28, 0.48), (0.58, 1.0)], [(0.28, 0.48), (0.26, 0.0)]],
    "Z": [[(0.04, 1.0), (0.56, 1.0), (0.02, 0.02), (0.60, 0.0)]],
    "1": [[(0.06, 0.72), (0.28, 1.0), (0.28, 0.0)]],
    "2": [[(0.04, 0.78), (0.26, 1.0), (0.52, 0.80), (0.44, 0.50), (0.02, 0.0), (0.58, 0.04)]],
    "3": [[(0.06, 0.92), (0.34, 1.0), (0.50, 0.78), (0.24, 0.54), (0.54, 0.34), (0.40, 0.04), (0.02, 0.06)]],
    "4": [[(0.38, 1.0), (0.02, 0.34), (0.60, 0.36)], [(0.44, 0.62), (0.42, 0.0)]],
    "5": [[(0.52, 1.0), (0.12, 0.98), (0.08, 0.58), (0.40, 0.58), (0.54, 0.32), (0.38, 0.02), (0.02, 0.06)]],
    "6": [[(0.46, 1.0), (0.12, 0.60), (0.06, 0.20), (0.30, 0.0), (0.54, 0.20), (0.40, 0.46), (0.10, 0.34)]],
    "7": [[(0.02, 0.98), (0.58, 1.0), (0.22, 0.0)], [(0.16, 0.50), (0.50, 0.54)]],
    "8": [[(0.46, 0.86), (0.26, 1.0), (0.10, 0.80), (0.46, 0.34), (0.30, 0.0), (0.06, 0.20), (0.40, 0.66), (0.46, 0.86)]],
    "9": [[(0.52, 0.72), (0.28, 0.54), (0.06, 0.74), (0.26, 1.0), (0.52, 0.80), (0.46, 0.30), (0.24, 0.0)]],
    "-": [[(0.06, 0.46), (0.40, 0.48)]], ".": [[(0.06, 0.0), (0.12, 0.05)]], ",": [[(0.12, 0.08), (0.02, -0.16)]], ":": [[(0.08, 0.14), (0.12, 0.18)], [(0.08, 0.62), (0.12, 0.66)]],
    "/": [[(0.0, -0.08), (0.46, 1.05)]], "=": [[(0.04, 0.34), (0.46, 0.36)], [(0.04, 0.62), (0.46, 0.64)]], "+": [[(0.04, 0.48), (0.50, 0.50)], [(0.27, 0.24), (0.27, 0.74)]],
}
LETTERS["Å"] = LETTERS["A"] + [[(0.33, 1.08), (0.24, 1.17), (0.33, 1.27), (0.42, 1.17), (0.33, 1.08)]]
LETTERS["Ä"] = LETTERS["A"] + [[(0.14, 1.12), (0.18, 1.18)], [(0.48, 1.12), (0.52, 1.18)]]
LETTERS["Ö"] = LETTERS["O"] + [[(0.16, 1.12), (0.20, 1.18)], [(0.44, 1.12), (0.48, 1.18)]]


def written_width(words, size):
    return sum((0.36 if ch == " " else max(p[0] for s in LETTERS[ch] for p in s) + 0.17) for ch in words) * size


def write(part, words, size, loc, mat="Pencil", rot=(0, 0, 0), wide=0.11, align="CENTER", seed=0, slant=0.10):
    """Words in his hand, on something that looks to the front: capitals `size` high, with a pen `wide` of that."""
    rng = random.Random("%s%d" % (words, seed))
    x = {"CENTER": -written_width(words, size) / 2, "LEFT": 0.0, "RIGHT": -written_width(words, size)}[align]
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    half = size * wide / 2
    for ch in words:
        if ch == " ":
            x += 0.36 * size
            continue
        lift, grow, lean = rng.uniform(-0.03, 0.03), rng.uniform(0.94, 1.05), slant + rng.uniform(-0.04, 0.04)
        for stroke in LETTERS[ch]:
            pts = [Vector((x + (px + pz * lean) * size * grow + rng.uniform(-0.012, 0.012) * size, (pz * grow + lift + rng.uniform(-0.012, 0.012)) * size)) for px, pz in stroke]
            for i, p in enumerate(pts):
                ahead = (pts[min(i + 1, len(pts) - 1)] - p)
                behind = (p - pts[max(i - 1, 0)])
                way = (ahead.normalized() if ahead.length > 1e-9 else Vector((0, 0))) + (behind.normalized() if behind.length > 1e-9 else Vector((0, 0)))
                way = way.normalized() if way.length > 1e-6 else Vector((1, 0))
                side = Vector((-way.y, way.x)) * half
                here = (tmp.verts.new((p.x + side.x, 0, p.y + side.y)), tmp.verts.new((p.x - side.x, 0, p.y - side.y)))
                if i:
                    tmp.faces.new((last[1], here[1], here[0], last[0]))
                last = here
        x += (max(p[0] for s in LETTERS[ch] for p in s) + 0.17) * size
    tmp.normal_update()
    turn = [f for f in tmp.faces if f.normal.y > 0]
    if turn:
        bmesh.ops.reverse_faces(tmp, faces=turn)
    part._merge(tmp, mat, loc, rot)


def words(part, text, size, loc, mat="PrintDark", rot=(0, 0, 0), bold=False, align="CENTER"):
    part.text(text, size, loc, mat, rot=rot, bold=bold, align=align)


def sag(a, b, down, n=10):
    """A line that hangs between two places."""
    a, b = Vector(a), Vector(b)
    return [tuple(a.lerp(b, i / n) - Vector((0, 0, 4 * down * (i / n) * (1 - i / n)))) for i in range(n + 1)]


def chain(part, x, y, z0, z1, mat="BrassOld", link=0.011):
    """A thin chain, as a flat row of links: from two steps away it is that."""
    n = max(2, int((z0 - z1) / link))
    for i in range(n):
        z = z0 + (z1 - z0) * (i + 0.5) / n
        part.box((0.0052 if i % 2 else 0.0018, 0.0018 if i % 2 else 0.0052, link * 0.86), (x, y, z), mat, bevel=0.0)


def run(makers):
    only = [n for n in os.environ.get("ONLY", "").split(",") if n]
    for maker in makers:
        if not only or maker.__name__ in only:
            maker()
