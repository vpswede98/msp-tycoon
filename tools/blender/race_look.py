"""Several models in one picture, for whoever builds them. It has nothing to do with the game.

blender -b --factory-startup --python tools/blender/race_look.py -- <out.jpg> <columns> <name>[:azimuth[:elevation[:zoom]]] ...
The colours are read from the corners of the models, as race_things.gdshader does.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out, columns, names = args[0], int(args[1]), args[2:]
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models")
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
engines = [e.identifier for e in type(scene.render).bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
scene.eevee.taa_render_samples = 16
scene.render.resolution_x, scene.render.resolution_y = 900, 640
scene.render.image_settings.file_format = "PNG"
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.47, 0.52, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
scene.world = world
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.data.angle = 3.6, 0.03
sun.rotation_euler = (math.radians(52), 0, math.radians(-38))
scene.collection.objects.link(sun)
bpy.ops.mesh.primitive_plane_add(size=60)
floor = bpy.context.object
mat = bpy.data.materials.new("floor")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.20, 0.16, 0.12, 1)
floor.data.materials.append(mat)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens, cam.data.clip_start = 50, 0.01
scene.collection.objects.link(cam)
scene.camera = cam
loaded = {}
shots = []


def dress(objs):
    for obj in objs:
        if obj.type != "MESH":
            continue
        for slot in obj.material_slots:
            m = slot.material
            if m is None or not m.name.startswith("RaceThings") or m.get("dressed"):
                continue
            m["dressed"] = True
            tree = m.node_tree
            bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
            attr = tree.nodes.new("ShaderNodeVertexColor")
            attr.layer_name = obj.data.color_attributes[0].name
            power = tree.nodes.new("ShaderNodeGamma")
            power.inputs[1].default_value = 2.2
            tree.links.new(attr.outputs[0], power.inputs[0])
            tree.links.new(power.outputs[0], bsdf.inputs["Base Color"])
            bsdf.inputs["Roughness"].default_value = 0.5


for i, entry in enumerate(names):
    bits = entry.split(":")
    name = bits[0]
    if name not in loaded:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(here, name + ".glb"))
        loaded[name] = [o for o in bpy.data.objects if o not in before]
        dress(loaded[name])
    for other, objs in loaded.items():
        for o in objs:
            o.hide_render = other != name
    bpy.context.view_layer.update()
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in loaded[name]:
        if o.type == "MESH":
            for corner in o.bound_box:
                p = o.matrix_world @ Vector(corner)
                lo, hi = Vector(map(min, lo, p)), Vector(map(max, hi, p))
    a = math.radians(float(bits[1]) if len(bits) > 1 else 35)
    e = math.radians(float(bits[2]) if len(bits) > 2 else 14)
    zoom = float(bits[3]) if len(bits) > 3 else 1.0
    middle = (lo + hi) / 2
    if len(bits) > 4:
        middle = Vector([float(v) for v in bits[4].split(",")])
    far = (hi - lo).length / 2 * 2.55 / zoom
    cam.location = middle + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * far
    cam.rotation_euler = (middle - cam.location).to_track_quat("-Z", "Y").to_euler()
    path = out + ".%d.png" % i
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    shots.append(path)

# put together without another program
import numpy as np  # noqa: E402
w, h = 900, 640
rows = -(-len(shots) // columns)
sheet = np.zeros((rows * h, columns * w, 4), dtype=np.float32)
for i, path in enumerate(shots):
    img = bpy.data.images.load(path)
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    r, c = i // columns, i % columns
    sheet[(rows - 1 - r) * h:(rows - r) * h, c * w:(c + 1) * w] = px.reshape(h, w, 4)
    os.remove(path)
img = bpy.data.images.new("sheet", columns * w, rows * h)
img.pixels.foreach_set(sheet.ravel())
img.filepath_raw = out
img.file_format = "JPEG"
img.save()
print("LOOK_OK", out, len(shots))
