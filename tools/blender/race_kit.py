"""What the things of the race day have in common (make_race_things.py, make_race_cars.py).

One material for nearly all of them, `RaceThings`: its colours are written into the corners of the model, as the eye counts them,
and the fourth number says what the thing is made of. So a car is one draw, however many colours it has. The two numbers of
the UV are the grain of wood, or else how high over the ground the corner was built and whether mud gets there at all.
See game/materials/shaders/race_things.gdshader. The tent and the sheet have materials of their own, `RaceCanvas` and `RaceSheet`.

Blender's directions: the front looks to -Y, and the ground is at z = 0.
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.geometry import tessellate_polygon

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

_plain_build = kit.Part.build
from baro_kit import LETTERS  # noqa: E402  (it puts its own builder in the kit, which is taken back below)

kit.TEXT_STEPS = 2
OUT = kit.out_dir(sys.argv)
HOME = Matrix.Identity(4)
CLOTH, SATIN, PAINT, WOOD, RUBBER, STEEL, RUSTY, LAMP = range(8)

# name: (colour, what it is made of)
COLOURS = {
    # what every car has
    "Black": ("#191A1A", SATIN), "Dark": ("#0B0B0B", CLOTH), "Tyre": ("#232323", RUBBER), "Rim": ("#9C9F9F", STEEL), "RimWhite": ("#C9C6BA", SATIN), "RimRust": ("#6B4632", RUSTY), "RimGreen": ("#4C6350", SATIN),
    "Cage": ("#B9B7AC", SATIN), "CageBlue": ("#3A5673", SATIN), "CageRust": ("#7C5A48", RUSTY), "Net": ("#5B5D5D", STEEL), "Seat": ("#27282A", SATIN), "SeatRed": ("#7E2B23", CLOTH), "Belt": ("#9C2E22", CLOTH), "BeltBlue": ("#33557A", CLOTH),
    "Steel": ("#A3A6A5", STEEL), "SteelDark": ("#5F6365", STEEL), "Zinc": ("#A9ADAC", STEEL), "Rust": ("#6F4027", RUSTY), "Primer": ("#8A4B36", SATIN), "PrimerGrey": ("#85898A", SATIN), "Undercoat": ("#2A2826", CLOTH), "TowRed": ("#B5301F", SATIN),
    "LampRed": ("#8E1D16", LAMP), "LampAmber": ("#C46B1C", LAMP), "LampClear": ("#D9DBD2", LAMP), "LedGreen": ("#4FE06A", LAMP), "LedRed": ("#E0402C", LAMP), "LedAmber": ("#F2A93B", LAMP), "LcdGlow": ("#A9C27A", LAMP), "BulbWarm": ("#FFD9A0", LAMP),
    "Chrome": ("#B9BCBC", STEEL), "TapeSilver": ("#9B9D9B", SATIN), "TapeBlack": ("#202021", SATIN), "TapeBrown": ("#A67B45", SATIN), "TapeMask": ("#D8C79A", CLOTH), "Visor": ("#23282B", SATIN),
    # the paint of the cars
    "Red": ("#9E2B22", PAINT), "RedDull": ("#8C3A2E", PAINT), "Blue": ("#33567C", PAINT), "BlueLight": ("#6F93A8", PAINT), "White": ("#D2CFC3", PAINT), "Yellow": ("#C99A2E", PAINT), "Green": ("#3E5F48", PAINT), "GreenPale": ("#8FA084", PAINT), "Orange": ("#C2602A", PAINT),
    "Beige": ("#B9A98A", PAINT), "Brown": ("#5F4333", PAINT), "Grey": ("#7F8583", PAINT), "Wine": ("#5E2229", PAINT), "MattBlack": ("#26272A", SATIN),
    # painted with a brush or sprayed from a tin
    "BrushWhite": ("#DAD7CB", SATIN), "BrushBlack": ("#161616", SATIN), "BrushRed": ("#A92A1C", SATIN), "BrushYellow": ("#D2A12B", SATIN), "BrushBlue": ("#27466B", SATIN), "BrushOrange": ("#CB6A2A", SATIN), "BrushGreen": ("#2F5A3C", SATIN),
    # the caravan, the horse box
    "Shell": ("#CFC9B6", SATIN), "ShellLow": ("#C3BBA3", SATIN), "BandBrown": ("#6A4229", SATIN), "BandOrange": ("#B8672D", SATIN), "Alu": ("#B0B2AF", STEEL), "Rubber": ("#1C1C1C", RUBBER), "FrameGrey": ("#6E7374", STEEL), "Algae": ("#8D9379", SATIN),
    "Veneer": ("#9A7146", WOOD), "VeneerWarm": ("#936A43", WOOD), "VeneerPale": ("#A37B50", WOOD), "VeneerDark": ("#6F4C2E", WOOD), "TableTop": ("#A98A5E", WOOD), "CeilingCream": ("#CEC6AF", SATIN), "Lino": ("#77694F", SATIN), "LinoDark": ("#5D503B", SATIN), "PlushRust": ("#8B4A2B", CLOTH), "PlushDark": ("#65341F", CLOTH), "PlushSand": ("#B08D5C", CLOTH),
    "CurtainBrown": ("#5B3B27", CLOTH), "CurtainFold": ("#4A2F1F", CLOTH), "CurtainOrange": ("#B0662F", CLOTH), "HoxCream": ("#C6BFA9", SATIN), "HoxGreen": ("#4B6352", SATIN), "Ply": ("#8C6B47", WOOD), "PlyWet": ("#5F4830", WOOD), "Straw": ("#C6A75E", CLOTH), "StrawDark": ("#9D8145", CLOTH), "Mat": ("#26272A", RUBBER),
    # wood
    "Spruce": ("#B08E5E", WOOD), "SpruceGrey": ("#857660", WOOD), "SpruceNew": ("#C9A56C", WOOD), "SpruceWet": ("#6E573B", WOOD), "BoardEnd": ("#A58253", WOOD), "PaintedWood": ("#CFCBBD", SATIN), "FaluRed": ("#7D2B22", SATIN), "PoleRed": ("#A8321F", SATIN),
    # small things
    "Paper": ("#DAD5C5", CLOTH), "PaperOld": ("#CFC3A2", CLOTH), "Card": ("#A5814F", CLOTH), "Ink": ("#1D1C1A", CLOTH), "PenBlue": ("#26345C", CLOTH), "PenRed": ("#A3301F", CLOTH), "Pencil": ("#4B4945", CLOTH), "Enamel": ("#D5D0C0", SATIN), "EnamelBlue": ("#31506F", SATIN), "TinGreen": ("#3F5B4A", SATIN),
    "Plastic": ("#A4A49C", SATIN), "PlasticDark": ("#35373A", SATIN), "PlasticWhite": ("#D3D1C6", SATIN), "Orange2": ("#C8602A", SATIN), "OrangeDark": ("#9A4520", SATIN), "CableGreen": ("#4F6B45", SATIN), "CableBlack": ("#222324", SATIN), "CableBlackLight": ("#34363A", SATIN), "CaseGrey": ("#8D8E8A", SATIN), "CaseGreen": ("#46563F", SATIN), "GlassLcd": ("#8E9C78", SATIN),
    "CoffeeRed": ("#8B3026", SATIN), "Cake": ("#A8763F", CLOTH), "CakeTop": ("#5B3421", SATIN), "Coconut": ("#D9D4C6", CLOTH), "Sausage": ("#9C4F35", SATIN), "Bread": ("#C79A5B", CLOTH), "Mustard": ("#C9982B", SATIN), "Ketchup": ("#A02B1C", SATIN), "Water": ("#5B5A50", SATIN), "Coin": ("#A98C4E", STEEL),
    "HelmetWhite": ("#CFCDC4", SATIN), "HelmetRed": ("#96281F", SATIN), "HelmetBlue": ("#2F4F73", SATIN), "HelmetBlack": ("#232427", SATIN), "HelmetYellow": ("#C59B32", SATIN), "Overall": ("#3E4B5C", CLOTH), "OverallGreen": ("#46573F", CLOTH), "OverallGrey": ("#5C5E60", CLOTH), "OverallRed": ("#7C2F27", CLOTH), "Glove": ("#2B2622", CLOTH),
    "MudDry": ("#83704F", CLOTH), "MudWet": ("#4F402C", CLOTH), "Skin": ("#B98468", CLOTH), "FlagWhite": ("#D6D3C8", CLOTH), "FlagBlack": ("#1C1C1D", CLOTH), "WoolRed": ("#8A3228", CLOTH), "WoolGrey": ("#7C7A74", CLOTH),
}
# Wood that came as a sheet with varnish on it, not as a board. The shader draws it straighter and quieter.
SHEETS = {"Veneer", "VeneerWarm", "VeneerPale", "VeneerDark", "TableTop"}
# Other names for the same material, with what the corner says to the shader.
ALIAS = {"CanvasPlain": ("RaceCanvas", 0.0), "CanvasStripe": ("RaceCanvas", 1.0)}
OWN = {"RaceCanvas": "#C9C2AC", "RaceSheet": "#D8D6CC", "RacePane": "#8FA0A2"}
for _name, (_code, _kind) in COLOURS.items():
    kit.MATERIALS[_name] = (_code, 0.0, 0.6, 0.0, 1.0)
for _name in ALIAS:
    kit.MATERIALS[_name] = ("#C9C2AC", 0.0, 0.6, 0.0, 1.0)
for _name, _code in OWN.items():
    kit.MATERIALS[_name] = (_code, 0.0, 0.6, 0.0, 0.35 if _name == "RacePane" else 1.0)
kit.MATERIALS["RaceThings"] = ("#B0A890", 0.0, 0.6, 0.0, 1.0)


def _build(part, parent):
    """One material, colours in the corners, and the height over the ground in the UV of all that is not wood."""
    bm = part.bm
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    sharp = math.radians(getattr(part, "sharp", 40.0))
    for edge in bm.edges:
        edge.smooth = not (len(edge.link_faces) == 2 and edge.calc_face_angle(0.0) > sharp)
    keep, kit.math.radians = kit.math.radians, lambda a: math.pi * 2 if a == 50 else keep(a)      # the kit's own limit is another
    try:
        obj = _plain_build(part, parent)
    finally:
        kit.math.radians = keep
    mesh = obj.data
    names = [m.name.split(".")[0] for m in mesh.materials]
    layer = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mesh.color_attributes.active_color = layer
    uv = mesh.uv_layers.active.data
    kept, where, said, kinds = [], {}, {}, {}
    for i, name in enumerate(names):
        shown = "RaceThings" if name in COLOURS else ALIAS.get(name, (name,))[0]
        if shown not in kept:
            kept.append(shown)
        where[i] = kept.index(shown)
        code, kind = COLOURS.get(name, ("#FFFFFF", -1))
        kinds[i] = kind
        said[i] = (ALIAS[name][1], 0.0, 0.0, 1.0) if name in ALIAS else tuple(int(code[k:k + 2], 16) / 255.0 for k in (1, 3, 5)) + ((kind + (0.2 if name in SHEETS else 0.5)) / 8.0 if kind >= 0 else 1.0,)
    muddy = 0.0 if getattr(part, "clean", False) else 1.0
    paint = [0.0] * (len(mesh.loops) * 4)
    slots = [p.material_index for p in mesh.polygons]
    for poly, slot in zip(mesh.polygons, slots):
        for loop in poly.loop_indices:
            paint[loop * 4:loop * 4 + 4] = said[slot]
            if kinds[slot] not in (WOOD, -1):
                uv[loop].uv = (mesh.vertices[mesh.loops[loop].vertex_index].co.z, muddy)
    layer.data.foreach_set("color", paint)
    mesh.materials.clear()
    for name in kept:
        mesh.materials.append(kit._material(name))
    mesh.polygons.foreach_set("material_index", [where[s] for s in slots])
    pivot = getattr(part, "pivot", None)
    if pivot is not None:
        mesh.transform(Matrix.Translation(-Vector(pivot)))
        obj.location = pivot
    mesh.update()
    return obj


kit.Part.build = _build


def moving(m, name, pivot=None, under=None, clean=False):
    """A part that turns or slides, round `pivot`. It goes along with `under`."""
    part = m.part(name, weighted=False)
    part.pivot = pivot if pivot is not None else (0, 0, 0)
    part.under = under
    part.clean = clean
    return part


def save(m, file):
    root = m.parts[0].build(None)
    if m.leads:
        root["leads"] = json.dumps(m.leads, separators=(",", ":"))
    made = {}
    for part in m.parts[1:]:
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


# ---------------------------------------------------------------- shapes

def face(part, points, mat, out):
    """Seen from the side `out` points to, whichever way the corners were written."""
    pts = [Vector(p) for p in points]
    keep = [p for i, p in enumerate(pts) if (p - pts[i - 1]).length > 1e-4]
    if len(keep) < 3:
        return
    n = Vector()
    for i in range(len(keep)):
        n += (keep[i] - keep[0]).cross(keep[(i + 1) % len(keep)] - keep[0])
    if n.length < 1e-8:
        return
    part.poly(keep if n.dot(Vector(out)) > 0 else keep[::-1], mat)


def both(part, points, mat, out=(0.3, 0.5, 0.8)):
    face(part, points, mat, out)
    back = -Vector(out)
    face(part, [Vector(p) + back.normalized() * 0.0003 for p in points], mat, back)


def grid(part, rows, mat, out, close=False):
    """A sheet through rows of points. `mat` may be a function of (row, column). `out` is a direction, or a function of a face's middle."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    by = {}
    verts = [[tmp.verts.new(p) for p in row] for row in rows]
    n = len(rows[0])
    for j in range(len(rows) - 1):
        for i in range(n if close else n - 1):
            k = (i + 1) % n
            name = mat(j, i) if callable(mat) else mat
            if name is None:
                continue
            quad = []
            for v in (verts[j][i], verts[j][k], verts[j + 1][k], verts[j + 1][i]):
                if all((v.co - q.co).length > 1e-5 for q in quad):
                    quad.append(v)
            if len(quad) < 3:
                continue
            try:
                f = tmp.faces.new(quad)
            except ValueError:
                continue
            f.normal_update()
            way = out(f.calc_center_median()) if callable(out) else Vector(out)
            if f.normal.dot(Vector(way)) < 0:
                f.normal_flip()
            for loop in f.loops:
                loop[uv].uv = (loop.vert.co.y, loop.vert.co.z + loop.vert.co.x)
            by.setdefault(name, []).append(f)
    for name, faces in by.items():
        index = part._mat_index(name)
        for f in faces:
            f.material_index = index
            f.smooth = True
    bmesh.ops.transform(tmp, matrix=part.xform, verts=tmp.verts)
    mesh = bpy.data.meshes.new("tmp")
    tmp.to_mesh(mesh)
    tmp.free()
    part.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


def holed(part, outline, holes, place, mat, out):
    """A flat sheet with holes in it. The points are (u, v), and place(u, v) says where they are."""
    loops = [outline] + list(holes)
    flat = [Vector((u, v, 0)) for loop in loops for u, v in loop]
    for tri in tessellate_polygon([[Vector((u, v, 0)) for u, v in loop] for loop in loops]):
        face(part, [place(flat[i].x, flat[i].y) for i in tri], mat, out)


def sheets(part, outline, holes, place, joints, mats, out):
    """The same wall, put up in sheets as it is in the shop: a cut at every u in `joints`, and a material for each piece between them."""
    def cut(points, at, side):
        kept = []
        for i, q in enumerate(points):
            p = points[i - 1]
            dp, dq = (p.x - at) * side, (q.x - at) * side
            if (dp > 0) != (dq > 0) and abs(dp - dq) > 1e-9:
                kept.append(p.lerp(q, dp / (dp - dq)))
            if dq > 0:
                kept.append(q)
        return kept
    loops = [outline] + list(holes)
    flat = [Vector((u, v, 0)) for loop in loops for u, v in loop]
    edges = [min(p.x for p in flat) - 1.0] + list(joints) + [max(p.x for p in flat) + 1.0]
    for tri in tessellate_polygon([[Vector((u, v, 0)) for u, v in loop] for loop in loops]):
        for k, mat in enumerate(mats):
            piece = cut(cut([flat[i] for i in tri], edges[k], 1), edges[k + 1], -1)
            if len(piece) > 2:
                face(part, [place(p.x, p.y) for p in piece], mat, out)


def round_rect(u0, u1, v0, v1, r, steps=3):
    out = []
    for cu, cv, a0 in ((u1 - r, v0 + r, -90), (u1 - r, v1 - r, 0), (u0 + r, v1 - r, 90), (u0 + r, v0 + r, 180)):
        for i in range(steps + 1):
            a = math.radians(a0 + 90 * i / steps)
            out.append((cu + r * math.cos(a), cv + r * math.sin(a)))
    return out


def rough(x, y, z=0.0, scale=1.0):
    return noise.noise(Vector((x * scale, y * scale, z * scale)))


# ---------------------------------------------------------------- what is written by hand

def catmull(pts, piece):
    pts = [Vector(p) for p in pts]
    if len(pts) < 3:
        n = max(1, math.ceil((pts[-1] - pts[0]).length / piece))
        return [pts[0].lerp(pts[-1], i / n) for i in range(n + 1)]
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        n = max(1, math.ceil((p2 - p1).length / piece))
        for j in range(n):
            t = j / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
    return out + [pts[-1]]


def written_width(words, size):
    return sum((0.36 if ch == " " else max(p[0] for s in LETTERS[ch] for p in s) + 0.20) for ch in words) * size


def brush(part, words, size, place, mat, out, wide=0.17, lean=0.0, seed=0, piece=None, align="CENTER", hop=0.03, runs=0):
    """Capitals and figures painted with a brush. place(u, v) says where a point of the writing is; it may lie on something bent.
    `wide`: the brush, of the height. `runs`: so many drops that ran down."""
    rng = random.Random("%s%d" % (words, seed))
    u = {"CENTER": -written_width(words, size) / 2, "LEFT": 0.0, "RIGHT": -written_width(words, size)}[align]
    piece = piece or size * 0.14
    drops = []
    layer = 0.0
    for ch in words:
        if ch == " ":
            u += 0.36 * size
            continue
        lift, grow = rng.uniform(-hop, hop), rng.uniform(1 - hop, 1 + hop)
        tilt = lean + rng.uniform(-hop, hop)
        for stroke in LETTERS[ch]:
            pts = catmull([((u + (px + pz * tilt) * size * grow), (pz * grow + lift) * size, 0) for px, pz in stroke], piece)
            half = size * wide / 2 * rng.uniform(0.92, 1.08)
            layer += 0.00012
            last = None
            for i, p in enumerate(pts):
                way = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
                way = way.normalized() if way.length > 1e-9 else Vector((1, 0, 0))
                if i in (0, len(pts) - 1):      # the brush is put down a little before and lifted a little after
                    p = p + way * half * (0.7 if i else -0.7)
                w = half * (0.86 + 0.28 * rng.random()) * (0.80 if i == len(pts) - 1 else 1.0)
                side = Vector((-way.y, way.x, 0)) * w
                a, b = p + side, p - side
                here = (Vector(place(a.x, a.y)) + Vector(out) * layer, Vector(place(b.x, b.y)) + Vector(out) * layer)
                if last:
                    face(part, [last[0], last[1], here[1], here[0]], mat, out)
                last = here
            low = min(pts, key=lambda q: q.y)
            drops.append((low.x, low.y - half * 0.6))
        u += (max(p[0] for s in LETTERS[ch] for p in s) + 0.20) * size
    for x, y in rng.sample(drops, min(runs, len(drops))):
        long, w = size * rng.uniform(0.10, 0.28), size * 0.016
        face(part, [place(x - w, y + size * 0.03), place(x + w, y + size * 0.03), place(x + w * 0.8, y - long), place(x - w * 0.8, y - long)], mat, out)


def blot(part, w, h, place, mat, out, seed=0, ragged=0.03, nx=4, ny=4):
    """A field painted by hand: straight enough, with an edge that shows the brush."""
    rng = random.Random(seed)
    r = lambda: rng.uniform(-ragged, ragged)  # noqa: E731
    rows = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = (i / nx - 0.5) * w, (j / ny - 0.5) * h
            row.append(place(u + (r() * w if i in (0, nx) else 0), v + (r() * h if j in (0, ny) else 0)))
        rows.append(row)
    grid(part, rows, mat, out)


def sag(a, b, down, n=8):
    a, b = Vector(a), Vector(b)
    return [tuple(a.lerp(b, i / n) - Vector((0, 0, 4 * down * (i / n) * (1 - i / n)))) for i in range(n + 1)]


def run(makers):
    only = [n for n in os.environ.get("ONLY", "").split(",") if n]
    for maker in makers:
        if not only or maker.__name__ in only:
            maker()
