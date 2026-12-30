"""Render a quick check picture of an exported model.

blender -b --factory-startup --python tools/blender/preview.py -- <model.glb> <out.png> [azimuth] [elevation] [zoom]

Azimuth 0 looks at the front (-Y side). This is only for checking shapes. The real
look is judged in Godot.
"""
import math
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
glb, out = args[0], args[1]
azimuth = math.radians(float(args[2])) if len(args) > 2 else math.radians(25)
elevation = math.radians(float(args[3])) if len(args) > 3 else math.radians(20)
zoom = float(args[4]) if len(args) > 4 else 1.0

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)

lo = Vector((1e9, 1e9, 1e9))
hi = Vector((-1e9, -1e9, -1e9))
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
centre = (lo + hi) / 2
radius = (hi - lo).length / 2

cam_data = bpy.data.cameras.new("cam")
cam_data.lens = 70
cam_data.clip_start = 0.01
cam = bpy.data.objects.new("cam", cam_data)
bpy.context.scene.collection.objects.link(cam)
dist = radius * 4.4 / zoom
cam.location = centre + Vector((math.sin(azimuth) * math.cos(elevation) * dist,
                                -math.cos(azimuth) * math.cos(elevation) * dist,
                                math.sin(elevation) * dist))
cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
bpy.context.scene.camera = cam

for name, energy, pos in (("key", 4.0, (-1.5, -2.0, 2.5)), ("fill", 1.5, (2.5, -1.0, 1.0))):
    light_data = bpy.data.lights.new(name, "SUN")
    light_data.energy = energy
    light = bpy.data.objects.new(name, light_data)
    light.rotation_euler = (Vector((0, 0, 0)) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(light)

world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.37, 0.4, 1.0)
bpy.context.scene.world = world

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in type(scene.render).bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
scene.render.resolution_x = 1280
scene.render.resolution_y = 800
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("PREVIEW_OK", out)
