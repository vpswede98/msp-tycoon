"""The owner's bedroom: the bed and what lies on it, the bedside table, the window, and what is left on
chairs and floor. Exports bedroom_*.glb and writes the materials they need to game/materials/.

Run from the project root:
blender -b --factory-startup --python tools/blender/make_bedroom.py [-- <out folder> [<one model>]]

It is seen once, at twenty past two in the night, by the display of a phone. So the folds of the duvet,
the lamp, the glass and the book beside the phone get the work, and the wardrobe gets six boards.

The duvet thrown aside and the jacket are let fall in here as cloth, and kept as they lie. Every
origin is where tools/godot/build_bedroom.gd puts the model.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

kit.TEXT_STEPS = 4
CLOTH = {"dust": 0.0, "speckle": 0.16, "rough_var": 0.05, "grain_depth": 0.00010, "grain_scale": 1500.0}
WOOL = {"dust": 0.0, "speckle": 0.32, "grain_depth": 0.00025, "grain_scale": 700.0}
PLAIN = {"dust": 0.05}
# name: (colour, roughness, extra parameters for surface.gdshader)
OWN = {
    "BedLinen": ("#B9B8AE", 0.95, CLOTH),
    "BedTicking": ("#C6C2B4", 0.95, CLOTH),
    "BedFleece": ("#5A4640", 0.97, WOOL),
    "BedFleeceTrim": ("#2E2A2A", 0.9, CLOTH),
    "BedSock": ("#77766F", 0.97, WOOL),
    "BedShade": ("#B7A078", 0.92, {"dust": 0.35, "speckle": 0.30, "grain_depth": 0.0002, "grain_scale": 900.0}),
    "BedShadeTape": ("#8A6E45", 0.9, WOOL),
    "BedLampFoot": ("#7A3F22", 0.28, {"dust": 0.25, "rough_var": 0.25}),
    "BedBrass": ("#A98A4E", 0.4, {"dust": 0.15, "metallic": 0.8, "rough_var": 0.3}),
    "BedClock": ("#2A2523", 0.45, {"dust": 0.45, "grain_depth": 0.00005}),
    "BedClockPane": ("#120807", 0.18, PLAIN),
    "BedClockSegment": ("#2B1210", 0.35, PLAIN),
    "BedBookCover": ("#33515C", 0.45, {"dust": 0.0, "rough_var": 0.2}),
    "BedBookPages": ("#CFC5A8", 0.95, {"dust": 0.0, "speckle": 0.1}),
    "BedBookLabel": ("#DAD5C6", 0.6, PLAIN),
    "BedRamBoard": ("#1F5A3C", 0.45, PLAIN),
    "BedCurtain": ("#A7A08A", 0.95, CLOTH),
    "BedBlind": ("#8E8A7C", 0.8, PLAIN),
    "BedTrim": ("#B9B3A2", 0.5, {"dust": 0.3, "rough_var": 0.15}),
    "BedRadiator": ("#BDB9AD", 0.42, {"dust": 0.4, "rough_var": 0.15}),
    "BedWardrobe": ("#A59C86", 0.55, {"dust": 0.2, "rough_var": 0.15}),
    "BedSlipper": ("#4A3B31", 0.95, WOOL),
    "BedDisk": ("#8D8F90", 0.42, {"dust": 0.3, "metallic": 0.6, "rough_var": 0.25}),
}
for _name, (_colour, _rough, _extra) in OWN.items():
    kit.MATERIALS[_name] = (_colour, _extra.get("metallic", 0.0), _rough, 0.0, 1.0)
# These have materials of their own in game/materials/, written by hand.
kit.MATERIALS.update({
    "PineVarnished": ("#B88A4C", 0.0, 0.4, 0.0, 1.0),
    "Hardboard": ("#6B4A2E", 0.0, 0.75, 0.0, 1.0),
    "BedStripes": ("#A9AFB2", 0.0, 0.95, 0.0, 1.0),
    "BedRug": ("#8A7D6A", 0.0, 0.97, 0.0, 1.0),
    "BedGlass": ("#DDE6E6", 0.0, 0.05, 0.0, 0.16),
    "BedWater": ("#C9D6D6", 0.0, 0.03, 0.0, 0.20),
})

MATERIAL_OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "materials"))
OUT = kit.out_dir(sys.argv)
ONLY = sys.argv[sys.argv.index("--") + 2] if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 2 else ""


def write_materials():
    for name, (colour, rough, extra) in OWN.items():
        rgb = tuple(int(colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        params = {"roughness": rough, "metallic": 0.0}
        params.update(extra)
        lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
                 '[ext_resource type="Shader" path="res://game/materials/shaders/surface.gdshader" id="1"]', "",
                 "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")',
                 "shader_parameter/albedo = Color(%.4f, %.4f, %.4f, 1)" % rgb]
        lines += ["shader_parameter/%s = %r" % (k, float(v)) for k, v in params.items()]
        with open(os.path.join(MATERIAL_OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")


def save(model, name):
    model.export(os.path.join(OUT, name + ".glb"))


def surface(part, nx, ny, at, mat, both=False):
    """A sheet of nx by ny pieces. at(u, v) gives (point, uv)."""
    tmp = bmesh.new()
    uv = tmp.loops.layers.uv.new("UVMap")
    rows = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            point, tex = at(i / nx, j / ny)
            row.append((tmp.verts.new(point), tex))
        rows.append(row)
    for j in range(ny):
        for i in range(nx):
            q = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
            face = tmp.faces.new([k[0] for k in q])
            for loop, k in zip(face.loops, q):
                loop[uv].uv = k[1]
    if both:
        back = tmp.copy()
        bmesh.ops.reverse_faces(back, faces=back.faces[:])
        part._merge(back, mat, (0, 0, 0), (0, 0, 0))
    part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def smooth_step(low, high, x):
    t = max(0.0, min(1.0, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------
# Cloth

def collider(name, size, loc, rot=(0, 0, 0), round_=False):
    if round_:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1.0, location=loc)
    else:
        bpy.ops.mesh.primitive_cube_add(size=2.0, location=loc)
    obj = bpy.context.object
    obj.name = "solid_" + name
    obj.scale = [s / 2 for s in size]
    obj.rotation_euler = [math.radians(a) for a in rot]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.modifiers.new("Collision", "COLLISION")
    obj.collision.thickness_outer = 0.008
    obj.collision.cloth_friction = 80.0      # with less the duvet slides off the bed


def fall(grid, frames, thick, mats, stiff=6.0, bend=0.6, mass=0.35, seed=1, keep=0.5, rough=0.0, gust=0.0, soft=1):
    """Lets a grid of points fall as cloth on every collider. grid is (nx, ny, at), and at(u, v) gives
    (point, uv), or None outside the outline. Returns a bmesh of it as it lies, with its thickness."""
    nx, ny, at = grid
    rng = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    points = {}
    for j in range(ny + 1):
        for i in range(nx + 1):
            p = at(i / nx, j / ny)
            if p is not None:
                points[(i, j)] = (Vector(p[0]) + Vector((0, 0, rough * rng.uniform(-1, 1))), p[1])
    made = {}
    for j in range(ny):
        for i in range(nx):
            keys = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            if any(k not in points for k in keys):
                continue
            for k in keys:
                if k not in made:
                    made[k] = bm.verts.new(points[k][0])
            face = bm.faces.new([made[k] for k in keys])
            face.smooth = True
            for loop, k in zip(face.loops, keys):
                loop[uv].uv = points[k][1]
    mesh = bpy.data.meshes.new("cloth")
    bm.to_mesh(mesh)
    bm.free()
    scene = bpy.context.scene
    obj = bpy.data.objects.new("cloth", mesh)
    scene.collection.objects.link(obj)
    cloth = obj.modifiers.new("Cloth", "CLOTH")
    s = cloth.settings
    s.quality = 7
    s.mass = mass
    s.tension_stiffness = stiff
    s.compression_stiffness = stiff
    s.shear_stiffness = stiff * 0.5
    s.bending_stiffness = bend
    s.tension_damping = 8
    s.compression_damping = 8
    s.air_damping = 2.0
    c = cloth.collision_settings
    c.use_collision = True
    c.collision_quality = 4
    c.distance_min = 0.007
    c.use_self_collision = True
    c.self_distance_min = max(0.007, thick * 0.5)
    c.self_friction = 12
    cloth.point_cache.frame_start = 1
    cloth.point_cache.frame_end = frames
    if gust > 0.0:
        bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 0, 1))
        field = bpy.context.object
        field.name = "solid_gust"
        field.field.strength = gust
        field.field.size = 0.35
        field.field.seed = seed
    scene.frame_start = 1
    scene.frame_end = frames
    for frame in range(1, frames + 1):
        scene.frame_set(frame)
    lying = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    flat = bpy.data.objects.new("lying", lying)
    scene.collection.objects.link(flat)
    lying.materials.clear()
    for mat in mats:
        lying.materials.append(kit._material(mat))
    mod = flat.modifiers.new("Smooth", "SMOOTH")
    mod.factor = 0.5
    mod.iterations = soft
    mod = flat.modifiers.new("Subsurf", "SUBSURF")
    mod.levels = 1
    mod = flat.modifiers.new("Solid", "SOLIDIFY")
    mod.thickness = thick
    mod.offset = 1.0
    mod.use_rim = True
    mod.material_offset = 1
    if keep < 1.0:
        mod = flat.modifiers.new("Less", "DECIMATE")
        mod.ratio = keep
    bpy.context.view_layer.update()
    done = bpy.data.meshes.new_from_object(flat.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    out = bmesh.new()
    out.from_mesh(done)
    zs = [v.co.z for v in out.verts]
    print("CLOTH z %.3f to %.3f, tris %d" % (min(zs), max(zs), sum(len(f.verts) - 2 for f in out.faces)))
    for old in list(bpy.data.objects):
        if old.name.startswith(("cloth", "lying", "solid_")):
            bpy.data.objects.remove(old)
    return out


def take_in(part, bm, mats):
    """Puts a finished bmesh with two materials into a part."""
    ids = [part._mat_index(m) for m in mats]
    for face in bm.faces:
        face.material_index = ids[min(face.material_index, len(ids) - 1)]
        face.smooth = True
    mesh = bpy.data.meshes.new("tmp")
    bm.to_mesh(mesh)
    bm.free()
    part.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


# ---------------------------------------------------------------------------
# The bed. Blender's +Y is toward the pillow. The mattress top is 0.50 over the floor.

def make_bed():
    m = kit.Model("BedroomBed")
    p = m.root
    w, l = 1.05, 2.02
    for x in (-1, 1):
        p.box((0.028, l - 0.04, 0.14), (x * (w / 2 - 0.014), 0, 0.29), "PineVarnished", bevel=0.004, segs=2)
    for y, h in ((l / 2, 0.80), (-l / 2, 0.47)):
        for x in (-1, 1):
            p.box((0.055, 0.055, h), (x * (w / 2 - 0.028), y, h / 2), "PineVarnished", bevel=0.007, segs=2)
        p.box((w - 0.1, 0.022, 0.13), (0, y, h - 0.09), "PineVarnished", bevel=0.005, segs=2)
        if y > 0:
            p.box((w - 0.1, 0.020, 0.10), (0, y, h - 0.27), "PineVarnished", bevel=0.005, segs=2)
    p.box((w - 0.075, l - 0.09, 0.17), (0, 0, 0.412), "BedTicking", bevel=0.045, segs=4)

    # The sheet: tucked in, and drawn into flat folds from where somebody lies.
    def sheet(u, v):
        x = (u - 0.5) * (w - 0.055)
        y = (v - 0.5) * (l - 0.075)
        edge = min(u, 1 - u) * (w - 0.055)
        z = 0.503 - 0.055 * max(0.0, 1 - edge / 0.05) ** 2.2
        fold = noise.noise(Vector((x * 6.5 + y * 1.8, y * 2.7 - x * 1.4, 0.4))) * 0.5 + noise.noise(Vector((x * 14 + y * 5, y * 6 - x * 3, 2.0))) * 0.5
        dip = math.exp(-((x + 0.02) / 0.24) ** 2 - ((y - 0.15) / 0.75) ** 2)
        return (x, y, z + 0.007 * (1.0 - abs(fold) * 2.6) * (0.35 + dip) - 0.012 * dip), (x, y)
    surface(p, 60, 110, sheet, "BedLinen")
    save(m, "bedroom_bed")


def make_pillow():
    m = kit.Model("BedroomPillow")
    w, h = 0.66, 0.50
    for side in (1, -1):
        def at(u, v, side=side):
            a, b = u * 2 - 1, v * 2 - 1
            if side < 0:
                a = -a
            full = max(0.0, 1 - abs(a) ** 3.2) ** 0.55 * max(0.0, 1 - abs(b) ** 3.0) ** 0.55
            x = a * w / 2 * (1 - 0.05 * (1 - abs(b)) * abs(a))
            y = b * h / 2 * (1 - 0.06 * (1 - abs(a)) * abs(b))
            dent = math.exp(-((a - 0.35) / 0.42) ** 2 - ((b - 0.05) / 0.55) ** 2)
            crease = noise.noise(Vector((a * 3.0, b * 3.0, 1.7))) * 0.5 + noise.noise(Vector((a * 9 + b * 3, b * 8, 4.0))) * 0.25
            z = 0.055 + full * (0.075 * (1 - 0.55 * dent) + 0.013 * crease) if side > 0 else 0.055 - 0.05 * full ** 0.7
            return (x, y, max(z, 0.002)), (x, y)
        surface(m.root, 48, 48, at, "BedStripes")
    save(m, "bedroom_pillow")


def bed_to_fall_on():
    collider("bed", (0.99, 1.98, 0.40), (0, 0, -0.20))
    collider("wall", (0.2, 2.6, 2.0), (-0.64, 0, 0))
    collider("foot", (1.05, 0.05, 0.5), (0, -1.01, -0.28))


def make_duvet_over():
    """Over somebody who lies on the right side with bent knees. Its origin is on the mattress. This one is
    shaped by hand: its edge is half a metre from the eyes, and let fall it slid off the bed."""
    m = kit.Model("BedroomDuvetOver")
    edge, bend = 0.475, 0.055       # where the mattress ends, and how softly the duvet goes over it
    wide = 1.34
    # Where, how long and wide, how high, turned how much: hip, thighs, shins, feet, the arm in front.
    body = (((-0.10, 0.14), (0.20, 0.34), 0.200, 6), ((0.06, -0.12), (0.34, 0.15), 0.165, -24), ((0.12, -0.42), (0.13, 0.34), 0.115, 20),
            ((-0.08, -0.52), (0.13, 0.34), 0.100, 8), ((-0.04, -0.80), (0.15, 0.14), 0.125, 0), ((-0.12, 0.42), (0.20, 0.17), 0.110, 0),
            ((0.18, 0.34), (0.20, 0.10), 0.070, 16))

    def lies(x, y):
        total = 0.0
        for (cx, cy), (rx, ry), high, turn in body:
            c, k = math.cos(math.radians(turn)), math.sin(math.radians(turn))
            dx, dy = x - cx, y - cy
            q = ((dx * c + dy * k) / rx) ** 2 + ((dy * c - dx * k) / ry) ** 2
            total += (high * math.exp(-q)) ** 3
        return total ** (1 / 3) * (1 - smooth_step(0.28, edge, x))

    def folds(x, y):
        # Long ones, drawn from the hip out to the edge and down to the feet, and a few short across.
        warp = noise.noise(Vector((x * 1.7, y * 1.7, 3.0))) * 0.16
        away = math.atan2(y - 0.20 + warp, x + 0.62)
        far = math.hypot(x + 0.62, y - 0.20)
        long_ = (0.5 + 0.5 * math.sin(away * 19.0 + warp * 14.0)) ** 2.4 * smooth_step(0.10, 0.55, far)
        across = max(0.0, noise.noise(Vector((x * 3.4 - y * 2.0, y * 3.0 + x * 1.2, 8.0)))) ** 1.3
        return 0.030 * long_ + 0.045 * across

    def shape(u, v, top):
        s = u * wide
        head = 0.47 + 0.15 * u + 0.018 * math.sin(u * 8.0)
        y = head - v * (head + 0.955)
        puff = 1 - (1 - min(1.0, min(s, wide - s, v * 1.45, (1 - v) * 1.45) / 0.060)) ** 2
        off = 0.004 + (0.042 * math.sqrt(max(0.0, puff)) if top else 0.0)
        x = -0.500 + s
        fold = folds(min(x, edge + 0.10), y) * puff
        over = x - edge
        quarter = bend * math.pi / 2
        if over <= 0:
            return (x, y, lies(x, y) + fold + off), (s, -y)
        if over < quarter:
            a = over / bend
            r = bend + off + fold
            return (edge + r * math.sin(a), y, -bend + r * math.cos(a)), (s, -y)
        down = over - quarter
        hang = smooth_step(0.0, 0.30, down)
        sway = 0.020 * hang * math.sin(y * 17.0 + 1.6 * math.sin(y * 5.0))
        return (edge + bend + off + fold * (1 - 0.5 * hang) + sway - 0.010 * hang, y + 0.02 * hang * math.sin(y * 9.0), -bend - down), (s, -y)
    surface(m.root, 110, 130, lambda u, v: shape(1 - u, v, True), "BedStripes")
    surface(m.root, 56, 64, lambda u, v: shape(u, v, False), "BedLinen")
    save(m, "bedroom_duvet_over")


def make_duvet_aside():
    """Thrown toward the wall and the foot by somebody in a hurry."""
    m = kit.Model("BedroomDuvetAside")
    bed_to_fall_on()

    def at(u, v):
        # It turns over on itself along a slanting line.
        s, y = u * 1.38, 0.30 - v * 1.50
        line = 0.60 + 0.28 * v
        lift = 0.05 + 0.03 * math.sin(v * 7 + 1)
        if s <= line:
            x, z = -0.50 + s, lift
        elif s <= line + 0.22:
            a = (s - line) / 0.22 * math.pi
            x, z = -0.50 + line + 0.07 * math.sin(a), lift + 0.07 * (1 - math.cos(a))
        else:
            x, z = -0.50 + line - (s - line - 0.22), lift + 0.14 + 0.05 * math.sin((s + v) * 13)
        return (max(x, -0.53), y - 0.10 * u + 0.03 * math.sin(s * 11), z), (s, v * 1.50)
    mats = ("BedStripes", "BedLinen")
    take_in(m.root, fall((60, 66, at), 64, 0.028, mats, stiff=5.0, bend=1.2, mass=0.45, seed=9, keep=0.45, rough=0.002, gust=5.0, soft=5), mats)
    save(m, "bedroom_duvet_aside")


# ---------------------------------------------------------------------------
# Beside it

def make_table():
    m = kit.Model("BedroomTable")
    p = m.root
    for x in (-1, 1):
        p.box((0.018, 0.34, 0.50), (x * 0.196, 0, 0.25), "PineVarnished", bevel=0.003, segs=2)
    p.box((0.43, 0.375, 0.020), (0, 0, 0.51), "PineVarnished", bevel=0.005, segs=3)
    p.box((0.38, 0.33, 0.014), (0, 0, 0.16), "PineVarnished", bevel=0.002)
    p.box((0.38, 0.010, 0.48), (0, 0.165, 0.25), "Hardboard", bevel=0.0)
    p.box((0.38, 0.32, 0.012), (0, 0, 0.355), "PineVarnished", bevel=0.0)
    # The drawer never quite shuts.
    p.box((0.366, 0.018, 0.125), (0, -0.195, 0.430), "PineVarnished", bevel=0.004, segs=2)
    p.box((0.34, 0.20, 0.09), (0, -0.09, 0.425), "Hardboard", bevel=0.0)
    p.lathe([(0, 0), (0.007, 0), (0.006, 0.010), (0.013, 0.018), (0.012, 0.025), (0, 0.028)], "BedBrass", (0, -0.204, 0.43), (90, 0, 0), segs=16)
    # What has been read, below.
    for i, (dx, turn, mat) in enumerate(((0.0, 3, "PaperGloss"), (0.012, -5, "PrintRed"), (-0.006, 8, "CopyPaper"))):
        p.box((0.21, 0.28, 0.005), (0.02 + dx, -0.01, 0.170 + i * 0.0053), mat, (0, 0, turn), bevel=0.0)
    save(m, "bedroom_table")


def make_lamp():
    """Somebody's lamp from 1974: glazed foot, a pleated shade that has been knocked and never put right."""
    m = kit.Model("BedroomLamp")
    p = m.root
    p.lathe([(0, 0.0), (0.050, 0.0), (0.053, 0.004), (0.050, 0.010), (0.036, 0.018), (0.040, 0.036), (0.051, 0.062), (0.050, 0.088),
             (0.035, 0.115), (0.018, 0.132), (0.014, 0.146), (0.016, 0.150), (0, 0.151)], "BedLampFoot", segs=36)
    p.cyl(0.009, 0.05, (0, 0, 0.150), "BedBrass", segs=14)
    p.cyl(0.015, 0.045, (0, 0, 0.182), "BlackPlastic", segs=16, bevel=0.002)
    p.lathe([(0, 0.227), (0.012, 0.227), (0.020, 0.245), (0.026, 0.268), (0.022, 0.290), (0, 0.300)], "FixtureWhite", segs=20)
    shade = m.part("Shade")
    shade.xform = Matrix.Translation((0.004, 0, 0.245)) @ Matrix.Rotation(math.radians(6.5), 4, "X") @ Matrix.Rotation(math.radians(-3), 4, "Y")
    pleats = 46
    for inside in (False, True):
        def at(u, v, inside=inside):
            a = 2 * math.pi * u * (-1 if inside else 1)
            r = 0.098 - 0.040 * v - 0.006 * math.sin(math.pi * v) + 0.0017 * math.cos(a * pleats) * (1 - 0.3 * v) - (0.0008 if inside else 0)
            return (r * math.cos(a), r * math.sin(a), -0.075 + 0.150 * v), (u * 0.5, v * 0.15)
        surface(shade, pleats * 4, 8, at, "BedShade")
    for z, r in ((-0.075, 0.0995), (0.075, 0.0600)):
        shade.lathe([(r - 0.0025, z - 0.005), (r + 0.0012, z - 0.005), (r + 0.0012, z + 0.005), (r - 0.0025, z + 0.005), (r - 0.0025, z - 0.005)],
                    "BedShadeTape", segs=48)
    for i in range(3):
        a = 2 * math.pi * i / 3
        shade.tube([(0.016 * math.cos(a), 0.016 * math.sin(a), 0.0), (0.057 * math.cos(a), 0.057 * math.sin(a), 0.070)], 0.0012, "BedBrass", segs=6, smooth=False)
    # The lead goes over the back edge, down between the table and the wall, and to the socket beside the table.
    p.tube([(0.03, 0.040, 0.008), (0.055, 0.062, 0.004), (0.074, 0.0785, 0.0040), (0.080, 0.0852, -0.022), (0.079, 0.0853, -0.20), (0.100, 0.0850, -0.390), (0.128, 0.0762, -0.430),
            (0.190, 0.0745, -0.470), (0.285, 0.066, -0.460), (0.320, 0.062, -0.395), (0.320, 0.062, -0.318)], 0.0028, "CordWhite",
           lead="LampLead", ends=("the foot of the lamp", "its plug"))
    p.box((0.082, 0.009, 0.082), (0.320, 0.0900, -0.300), "CordWhite", (0, 1.5, 0), bevel=0.003, segs=2)
    p.cyl(0.0185, 0.034, (0.320, 0.0860, -0.300), "CordWhite", rot=(90, 0, 0), segs=20, bevel=0.004)
    p.box((0.020, 0.052, 0.016), (0.056, 0.064, 0.008), "BlackPlastic", (0, 0, -38), bevel=0.004, segs=2)
    save(m, "bedroom_lamp")


def make_clock():
    m = kit.Model("BedroomClock")
    p = m.root
    p.box((0.172, 0.092, 0.050), (0, 0, 0.029), "BedClock", bevel=0.005, segs=3)
    p.box((0.176, 0.096, 0.005), (0, 0, 0.0545), "Hardboard", bevel=0.0015)
    p.box((0.150, 0.004, 0.036), (0, -0.0462, 0.029), "BedClockPane", bevel=0.001)
    # Four figures that are out. Close to one sees them anyway.
    seg = [(0, 0.0085, 0), (0, 0, 0), (0, -0.0085, 0), (-0.0055, 0.0043, 1), (0.0055, 0.0043, 1), (-0.0055, -0.0043, 1), (0.0055, -0.0043, 1)]
    for x in (-0.040, -0.022, 0.006, 0.024):
        for dx, dz, up in seg:
            p.box((0.0016 if up else 0.008, 0.0006, 0.0068 if up else 0.0016), (x + dx, -0.0484, 0.029 + dz), "BedClockSegment", bevel=0.0)
    for dz in (-0.004, 0.004):
        p.box((0.0017, 0.0006, 0.0017), (-0.008, -0.0484, 0.029 + dz), "BedClockSegment", bevel=0.0)
    p.text("88   92   96   100   104   108", 0.0042, (0.004, -0.0487, 0.0145), "PrintLight")
    p.box((0.060, 0.022, 0.006), (0.0, -0.012, 0.059), "CasePlasticDark", bevel=0.002, segs=2)
    for x in (-0.062, -0.048, 0.050, 0.064):
        p.box((0.009, 0.013, 0.004), (x, -0.014, 0.058), "CasePlasticDark", bevel=0.001)
    for i in range(9):
        p.box((0.036, 0.0022, 0.0012), (0.050, 0.010 + i * 0.0038, 0.0571), "BlackPlastic", bevel=0.0)
    p.cyl(0.011, 0.007, (0.086, 0.012, 0.030), "CasePlasticDark", rot=(0, 90, 0), segs=20, bevel=0.001)
    save(m, "bedroom_clock")


def make_book():
    """Borrowed: how networks work, 700 pages. A memory module keeps the place. The glass stands on it."""
    m = kit.Model("BedroomBook")
    p = m.root
    w, d, t = 0.168, 0.235, 0.038
    p.box((w - 0.004, d - 0.006, t - 0.003), (0.0015, 0, t / 2), "BedBookPages", bevel=0.0015)
    for z in (0.0008, t - 0.0004):
        p.box((w, d, 0.0013), (0, 0, z), "BedBookCover", bevel=0.0004)
    p.box((0.0016, d, t - 0.001), (w / 2, 0, t / 2), "BedBookCover", bevel=0.0005)
    top = t + 0.0005
    up = (-90, 0, 0)
    p.text("Nätverksteknik", 0.0175, (0.0, 0.072, top), "PrintLight", up, bold=True)
    p.text("Från kabel till paket", 0.0085, (0.0, 0.052, top), "PrintLight", up)
    p.box((w - 0.03, 0.0008, 0.0002), (0, 0.040, top), "PrintLight", bevel=0.0)
    p.box((0.050, 0.020, 0.0003), (0.045, -0.098, top), "BedBookLabel", (0, 0, 1.6), bevel=0.0)
    p.text("Sandvikens folkbibliotek", 0.0036, (0.045, -0.094, top + 0.0003), "PrintDark", (-90, 0, 1.6))
    for i in range(16):
        p.box((0.0007 + 0.0006 * (i * 7 % 3), 0.007, 0.0002), (0.026 + i * 0.0024, -0.102, top + 0.0002), "PrintDark", bevel=0.0)
    # The module sticks out toward whoever lies in the bed.
    ram = m.part("Module")
    ram.xform = Matrix.Translation((-w / 2 + 0.012, -0.030, t * 0.63)) @ Matrix.Rotation(math.radians(8), 4, "Z") @ Matrix.Rotation(math.radians(3), 4, "Y")
    ram.box((0.066, 0.031, 0.0013), (-0.012, 0, 0), "BedRamBoard", bevel=0.0002)
    for k in range(3):
        for z in (0.0012, -0.0012):
            ram.box((0.0105, 0.012, 0.0012), (-0.037 + k * 0.014, 0.004, z), "BlackPlastic", bevel=0.0002)
    for k in range(22):
        ram.box((0.0012, 0.0030, 0.0015), (-0.0435 + k * 0.0021, -0.0138, 0), "Gold", bevel=0.0)
    pen = m.part("Pen")
    pen.xform = Matrix.Translation((-0.028, -0.060, top + 0.0040)) @ Matrix.Rotation(math.radians(24), 4, "Z")
    pen.cyl(0.0038, 0.118, (-0.06, 0, 0), "PenBlue", (0, 90, 0), segs=6)
    pen.cyl(0.0030, 0.012, (0.058, 0, 0), "PenWhite", (0, 90, 0), segs=10)
    save(m, "bedroom_book")


def make_glass():
    m = kit.Model("BedroomGlass")
    m.root.lathe([(0, 0.0), (0.0255, 0.0), (0.0270, 0.003), (0.0330, 0.104), (0.0328, 0.106), (0.0318, 0.105), (0.0262, 0.008), (0, 0.0070)], "BedGlass", segs=40)
    water = m.part("Water")
    water.lathe([(0.0265, 0.010), (0.0287, 0.050), (0, 0.0500)], "BedWater", segs=40)
    save(m, "bedroom_glass")


# ---------------------------------------------------------------------------
# The window: 1.00 by 1.10, its sill at the origin's height. The room is toward -X.

def make_window():
    m = kit.Model("BedroomWindow")
    p = m.root
    for y in (-0.525, 0.525):
        p.box((0.018, 0.075, 1.23), (-0.009, y, 0.55), "BedTrim", bevel=0.003, segs=2)
    p.box((0.018, 1.125, 0.075), (-0.009, 0, 1.135), "BedTrim", bevel=0.003, segs=2)
    p.box((0.185, 1.16, 0.022), (-0.012, 0, -0.011), "BedTrim", bevel=0.004, segs=3)
    x = 0.075
    for y in (-0.475, 0.475):
        p.box((0.045, 0.05, 1.10), (x, y, 0.55), "BedTrim", bevel=0.004)
    p.box((0.045, 0.046, 1.10), (x, 0.0, 0.55), "BedTrim", bevel=0.004)
    for z in (0.027, 1.073):
        p.box((0.045, 1.0, 0.054), (x, 0, z), "BedTrim", bevel=0.004)
    p.box((0.012, 0.016, 0.11), (x - 0.034, 0.0, 0.50), "BedBrass", bevel=0.003, segs=2)
    # The blind, drawn down a little and stuck there, askew.
    p.box((0.002, 0.93, 0.20), (0.040, 0, 1.000), "BedBlind", (0.7, 0, 0), bevel=0.0)
    p.cyl(0.006, 0.93, (0.040, -0.465, 0.894), "BedTrim", (-90.7, 0, 0), segs=10)
    p.cyl(0.019, 0.95, (0.040, -0.475, 1.085), "BedBlind", (-90, 0, 0), segs=16)
    p.tube([(0.036, 0.06, 0.90), (0.034, 0.061, 0.82), (0.034, 0.060, 0.74)], 0.0012, "CordWhite", segs=5)
    p.lathe([(0, 0), (0.006, 0.003), (0.007, 0.012), (0, 0.018)], "BedTrim", (0.034, 0.060, 0.722), segs=10)
    # The curtains, on a rod far enough out for them to hang in front of the sill. The one toward the bed is drawn half, the other has been pushed away.
    p.cyl(0.009, 1.46, (-0.150, -0.73, 1.225), "BedBrass", (-90, 0, 0), segs=12)
    for y in (-0.74, 0.74):
        p.lathe([(0, -0.012), (0.015, -0.006), (0.015, 0.006), (0, 0.012)], "BedBrass", (-0.150, y, 1.225), (90, 0, 0), segs=14)
    for y in (-0.62, 0.62):
        p.box((0.150, 0.014, 0.02), (-0.078, y, 1.225), "BedBrass", bevel=0.002)
    for name, y0, y1, folds, seed in (("CurtainBed", 0.68, 0.34, 7, 3.0), ("CurtainDoor", -0.42, -0.69, 8, 8.0)):
        def at(u, v, y0=y0, y1=y1, folds=folds, seed=seed):
            wander = noise.noise(Vector((u * 3.1, v * 1.3, seed))) * 0.35
            deep = (0.014 + 0.012 * v) * (0.75 + 0.5 * noise.noise(Vector((u * 5, 0.0, seed + 5))))
            a = 2 * math.pi * folds * (u + wander * 0.10 * v)
            y = y0 + (y1 - y0) * (u + 0.05 * (v - 0.2) * (u - 0.5)) + 0.008 * math.sin(a * 2) * v
            return (-0.153 + deep * math.sin(a) + 0.006 * math.sin(v * 5 + u * 2) * v, y,
                    1.245 - 1.36 * v - 0.012 * noise.noise(Vector((u * 4, 9.0, seed))) * v), (u * 0.75, v * 1.36)
        surface(m.part(name), folds * 14, 30, at, "BedCurtain", both=True)
    # On the sill: disks that came out of other people's computers, and the screwdriver that did it.
    for i, (y, turn) in enumerate(((-0.27, 4), (-0.264, -7), (-0.278, 11))):
        z = 0.0135 + i * 0.0268
        p.box((0.101, 0.146, 0.0255), (-0.045, y, z), "BedDisk", (0, 0, turn), bevel=0.0015)
        p.box((0.080, 0.075, 0.0004), (-0.045, y + 0.012, z + 0.0130), "StickerWhite", (0, 0, turn), bevel=0.0)
    p.cyl(0.0125, 0.085, (-0.060, -0.36, 0.0945), "PrintRed", (90, 0, -14), segs=8, bevel=0.003)
    p.cyl(0.0028, 0.10, (-0.080, -0.443, 0.0945), "BareZinc", (90, 0, -14), segs=8)
    # And a pelargonium that has been given water by whoever remembered.
    pot = m.part("Plant", weighted=False)
    pot.lathe([(0, 0.0), (0.040, 0.0), (0.052, 0.085), (0.056, 0.085), (0.056, 0.100), (0.049, 0.100), (0.047, 0.088), (0, 0.086)], "BedLampFoot", (-0.040, 0.21, 0.0), segs=28)
    rng = random.Random(5)
    foot = Vector((-0.040, 0.21, 0.085))
    for k in range(6):
        a = k * 1.05 + 0.4
        lean = 0.05 + 0.06 * rng.random()
        tip = foot + Vector((lean * math.cos(a) * 0.6, lean * math.sin(a) * 1.3, 0.13 + 0.15 * rng.random()))
        pot.tube([tuple(foot), tuple(foot.lerp(tip, 0.5) + Vector((0, 0, 0.02))), tuple(tip)], 0.0030, "FormGreen", segs=6, step=0.02)
        for n in range(3):
            at_ = foot.lerp(tip, 0.55 + 0.22 * n) + Vector((rng.uniform(-0.03, 0.03), rng.uniform(-0.045, 0.045), 0.012))
            r = rng.uniform(0.020, 0.036)
            tilt = Matrix.Translation(at_) @ Matrix.Rotation(rng.uniform(-0.7, 0.7), 4, "X") @ Matrix.Rotation(rng.uniform(-0.7, 0.7), 4, "Y")
            rim = []
            for q in range(11):
                b = 2 * math.pi * (q + 0.5) / 11 * 0.94
                rr = r * (0.9 + 0.1 * math.cos(q * 2.5))
                rim.append(tilt @ Vector((rr * math.cos(b), rr * math.sin(b), 0.007 + 0.004 * (q % 2))))
            for q in range(10):
                tri = [tuple(at_), tuple(rim[q]), tuple(rim[q + 1])]
                pot.poly(tri, "FormGreen")
                pot.poly(list(reversed(tri)), "FormGreen")
    save(m, "bedroom_window")


def sock(p, base, turn, long_):
    """Hung over the top of the radiator: the leg behind, the foot in front."""
    path = [(0.040, 0, -0.10 * long_), (0.034, 0, 0.0), (0.012, 0, 0.022), (-0.012, 0, 0.022), (-0.038, 0, 0.0), (-0.044, 0.002, -0.10), (-0.046, 0.012, -0.155),
            (-0.048, 0.045, -0.185), (-0.047, 0.085, -0.192)]
    wide = (0.040, 0.041, 0.042, 0.042, 0.042, 0.043, 0.046, 0.042, 0.026)
    flat = (0.004, 0.005, 0.006, 0.006, 0.006, 0.006, 0.007, 0.008, 0.005)
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rings = []
    for i, c in enumerate(path):
        down = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
        side = Vector((0, 1, 0)) if abs(down.y) < 0.6 else Vector((0, 0, 1))
        side = (side - down * side.dot(down)).normalized()
        out = down.cross(side)
        rings.append([tmp.verts.new(Vector(c) + side * wide[i] * math.cos(2 * math.pi * k / 14) + out * flat[i] * math.sin(2 * math.pi * k / 14)) for k in range(14)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(14):
            n = (k + 1) % 14
            tmp.faces.new((a[k], a[n], b[n], b[k]))
    tmp.faces.new(list(reversed(rings[0])))
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    p._merge(tmp, "BedSock", base, (turn, 0, 0))


def make_radiator():
    """Under the window, 0.92 long and 0.55 high, its origin in the middle of the lower edge."""
    m = kit.Model("BedroomRadiator")
    p = m.root
    p.box((0.030, 0.92, 0.55), (0.0, 0, 0.275), "BedRadiator", bevel=0.006, segs=2)
    for i in range(22):
        p.box((0.012, 0.022, 0.47), (-0.0175, -0.42 + i * 0.04, 0.275), "BedRadiator", bevel=0.0055, segs=2)
    p.box((0.060, 0.93, 0.010), (0.006, 0, 0.553), "BedRadiator", bevel=0.003)
    for y in (-0.50, 0.46):
        p.cyl(0.0075, 0.175, (0.012, y, -0.16), "BedRadiator", segs=12)
    p.cyl(0.0075, 0.05, (0.012, -0.50, 0.015), "BedBrass", (-90, 0, 0), segs=12)
    p.cyl(0.019, 0.055, (0.012, -0.505, 0.015), "BedTrim", (90, 0, 0), segs=18, bevel=0.004)
    sock(p, (0.006, 0.16, 0.560), 0, 1.0)
    sock(p, (0.004, 0.035, 0.560), 5, 0.4)
    save(m, "bedroom_radiator")


def make_trim():
    """Skirting, the strip under the ceiling, the door, a socket and what is left of a poster."""
    m = kit.Model("BedroomTrim")
    p = m.root
    x, y = 1.35, 1.75       # y is Blender's: +1.75 is behind the pillow
    for size, loc in (((2.70, 0.014, 0.070), (0, y - 0.007, 0.035)), ((0.014, 3.5, 0.070), (x - 0.007, 0, 0.035)), ((0.014, 3.5, 0.070), (-x + 0.007, 0, 0.035)),
                      ((1.18, 0.014, 0.070), (-0.76, -y + 0.007, 0.035)), ((0.55, 0.014, 0.070), (1.07, -y + 0.007, 0.035)),
                      ((2.70, 0.018, 0.034), (0, y - 0.009, 2.383)), ((2.70, 0.018, 0.034), (0, -y + 0.009, 2.383)),
                      ((0.018, 3.5, 0.034), (x - 0.009, 0, 2.383)), ((0.018, 3.5, 0.034), (-x + 0.009, 0, 2.383))):
        p.box(size, loc, "BedTrim", bevel=0.004, segs=2)
    # The door to the rest of the house.
    p.box((0.80, 0.030, 2.02), (0.35, -y + 0.012, 1.02), "BedTrim", bevel=0.003)
    for z, h in ((0.52, 0.72), (1.50, 0.84)):
        p.box((0.56, 0.006, h), (0.35, -y + 0.029, z), "BedTrim", bevel=0.003, segs=2)
    p.box((0.020, 0.045, 0.020), (0.015, -y + 0.045, 1.02), "BedBrass", bevel=0.004)
    p.box((0.115, 0.016, 0.018), (0.060, -y + 0.070, 1.02), "BedBrass", bevel=0.005, segs=3)
    for dx in (-0.435, 0.435):
        p.box((0.07, 0.034, 2.09), (0.35 + dx, -y + 0.017, 1.045), "BedTrim", bevel=0.003)
    p.box((0.94, 0.034, 0.07), (0.35, -y + 0.017, 2.085), "BedTrim", bevel=0.003)
    # A socket behind the table.
    p.box((0.082, 0.010, 0.082), (0.36, y - 0.005, 0.24), "BedTrim", bevel=0.003, segs=2)
    p.cyl(0.021, 0.0015, (0.36, y - 0.0098, 0.24), "CasePlasticDark", (90, 0, 0), segs=24)
    # A poster hung to the right of the window for fifteen years. Two corners of its tape stayed.
    for yy, zz, turn in ((-0.90, 1.875, 40), (-1.30, 1.872, -48)):
        p.box((0.0006, 0.042, 0.016), (x - 0.0006, yy, zz), "MaskingTape", (turn, 0, 0), bevel=0.0)
    save(m, "bedroom_trim")


# ---------------------------------------------------------------------------
# Taken off and left

def shirt_at(place, body, sleeve, long_):
    """The outline of a shirt or a jacket laid flat: a body and two arms."""
    span = body + sleeve * 2

    def at(u, v):
        s, t = (u - 0.5) * span, v * long_
        if abs(s) > body / 2 and t > 0.17 + 0.10 * (abs(s) - body / 2):
            return None
        if t < 0.035 and abs(s) < 0.075:
            return None
        return place(s, t), (s, t)
    return at


def slipper(s):
    ring = [2 * math.pi * q / 28 for q in range(28)]
    tmp = bmesh.new()
    tmp.loops.layers.uv.new("UVMap")
    rings = [[tmp.verts.new((0.135 * k * math.cos(a), (0.047 + 0.006 * math.cos(a)) * k * math.sin(a), z)) for a in ring] for z, k in ((0.0, 0.96), (0.012, 1.0), (0.016, 0.97))]
    for a, b in zip(rings[:-1], rings[1:]):
        for q in range(28):
            n = (q + 1) % 28
            tmp.faces.new((a[q], a[n], b[n], b[q]))
    tmp.faces.new(list(reversed(rings[0])))
    tmp.faces.new(rings[-1])
    s._merge(tmp, "BedSlipper", (0, 0, 0), (0, 0, 0))

    # The upper: half an egg over the toes, open toward the heel.
    def at(u, v):
        t = 1 - u
        xx = 0.002 + 0.128 * t
        half = 0.051 * math.sqrt(max(0.0, 1 - (max(0.0, xx - 0.035) / 0.102) ** 2))
        high = 0.050 * (1 - t) ** 0.5 * (1 - 0.25 * t) + 0.010
        return (xx, half * math.cos(math.pi * v), 0.010 + high * math.sin(math.pi * v)), (xx, v * 0.1)
    surface(s, 10, 14, at, "BedSlipper", both=True)


def make_floor_things():
    """The origin is on the floor beside the bed. The rug and two slippers."""
    m = kit.Model("BedroomFloorThings")

    def rug(u, v):
        x, y = (u - 0.5) * 0.68, (v - 0.5) * 1.75
        # It has slid, and stands up in one long fold.
        bump = 0.030 * math.exp(-(((y - 0.30) - 0.35 * x) / 0.045) ** 2) * (0.5 + 0.5 * u)
        return (x + 0.30 + 0.05 * y, y, 0.007 + bump + 0.002 * noise.noise(Vector((x * 6, y * 6, 0)))), (x, y)
    surface(m.part("Rug"), 24, 70, rug, "BedRug")

    for sx, sy, turn_, over in ((0.10, 0.20, 72, False), (0.27, 0.02, 118, True)):
        s = m.part("Slipper" + ("B" if over else "A"))
        s.xform = Matrix.Translation((sx, sy, 0.072 if over else 0.012)) @ Matrix.Rotation(math.radians(turn_), 4, "Z") @ Matrix.Rotation(math.radians(166 if over else 0), 4, "X")
        slipper(s)
    save(m, "bedroom_floor_things")


def make_fleece():
    """The one worn in the garage, over the back of the kitchen chair (its origin is the chair's)."""
    m = kit.Model("BedroomFleece")
    collider("rail", (0.40, 0.030, 0.10), (0, 0.185, 0.815))
    collider("slats", (0.36, 0.022, 0.40), (0, 0.175, 0.62))
    collider("seat", (0.42, 0.40, 0.03), (0, 0, 0.445))
    collider("ground", (4, 4, 0.2), (0, 0, -0.1))

    def over(s, t):
        y = t - 0.30
        return s * 0.92 + 0.035, 0.185 - y * 0.86, 0.905 - 0.22 * max(0.0, abs(y) - 0.02) + 0.012 * math.sin(s * 24)
    mats = ("BedFleeceTrim", "BedFleece")
    take_in(m.root, fall((66, 44, shirt_at(over, 0.56, 0.42, 0.68)), 80, 0.005, mats, stiff=7, bend=0.35, mass=0.35, seed=6, keep=0.6, rough=0.003, gust=1.0), mats)
    save(m, "bedroom_fleece")


def make_wardrobe():
    m = kit.Model("BedroomWardrobe")
    p = m.root
    p.box((0.90, 0.56, 2.00), (0, -0.015, 1.03), "BedWardrobe", bevel=0.003)
    for sx, turn in ((-1, 0.0), (1, -5.0)):
        q = m.part("Door%s" % ("L" if sx < 0 else "R"))
        q.xform = Matrix.Translation((sx * 0.449, 0.268, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        q.box((0.445, 0.018, 1.93), (-sx * 0.2225, 0.009, 1.04), "BedWardrobe", bevel=0.003, segs=2)
        q.cyl(0.013, 0.022, (-sx * 0.405, 0.018, 1.06), "BedBrass", (-90, 0, 0), segs=16, bevel=0.003)
    # What did not fit inside.
    p.box((0.42, 0.34, 0.24), (-0.18, 0.02, 2.15), "Cardboard", (0, 0, 7), bevel=0.003)
    save(m, "bedroom_wardrobe")


write_materials()
for name, make in (("bed", make_bed), ("pillow", make_pillow), ("duvet_over", make_duvet_over), ("duvet_aside", make_duvet_aside),
                   ("table", make_table), ("lamp", make_lamp), ("clock", make_clock), ("book", make_book), ("glass", make_glass),
                   ("window", make_window), ("radiator", make_radiator), ("trim", make_trim), ("floor_things", make_floor_things),
                   ("fleece", make_fleece), ("wardrobe", make_wardrobe)):
    if ONLY in ("", name):
        make()
