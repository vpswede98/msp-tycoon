"""What make_track.py builds with: grids of ground that know everything about each point, and trees with normals of their own.

What a corner says: the colour (as its square root, like outside_kit.py) and in its fourth number how much sky it sees.
  On the ground   UV.x above nought is grass and below nought is mud. UV.y is how long snow stays, and from 2 on it is old snow, dirtier toward 3.
                  UV2 is (across, along) where something has driven, and 90 across elsewhere.
  On what grows   UV.x is how much the wind moves it.
  On water        UV is (how deep, whether it runs).
"""
import math
import random

import bpy
import numpy as np

import kit
from outside_kit import C, add, cross, sub, unit

for _name, _value in {"sand": "#8B7A60", "sand_pale": "#A08D6E", "wet": "#5B4C3A", "mud": "#3D3126", "dry": "#7C7250", "moss": "#4A4A2B", "litter": "#4B3B2A", "boulder": "#77736B", "bark_pine": "#6A5444",
                      "bark_red": "#925E38", "pine": "#3E4C33", "pine_in": "#1D2418", "birch_twig": "#4A3530", "tyre": "#1E1D1C", "old_white": "#B9B4A4", "old_red": "#8A3A2C", "rope_blue": "#3E688C", "rust": "#5E3A26",
                      "concrete": "#8D8A80"}.items():
    C.setdefault(_name, kit.srgb(_value))


class Field:
    """Grids of ground. Everything about a point is known before it is made, also which way it looks."""

    def __init__(self, name):
        self.name, self.parts, self.count = name, [], 0

    def grid(self, x, y, z, normal, info):
        """x, y, z are rows of points; info is (colour n*4, uv n*2, uv2 n*2), one for each point."""
        rows, wide = x.shape
        first = self.count
        k = np.arange(rows * wide).reshape(rows, wide) + first
        quads = np.stack([k[:-1, :-1], k[1:, :-1], k[1:, 1:], k[:-1, 1:]], axis=-1).reshape(-1, 4)
        # All of it looks up. A ribbon that turns still winds the same way, so one square in the middle tells.
        flat = np.stack([x.ravel(), z.ravel()], 1)
        a, b, c = (flat[quads[len(quads) // 2, i] - first] for i in (0, 1, 2))
        if (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) > 0:
            quads = quads[:, ::-1]
        self.parts.append((np.stack([x.ravel(), y.ravel(), z.ravel()], 1), normal.reshape(-1, 3), *info, quads))
        self.count += rows * wide

    def build(self, material):
        p, n, colour, uv, uv2 = (np.concatenate([part[i] for part in self.parts]) for i in range(5))
        quads = np.concatenate([part[5] for part in self.parts])
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1).tolist(), [], quads.tolist())
        corners = quads.ravel()
        for name, data in (("UVMap", uv), ("UV2", uv2)):
            layer = mesh.uv_layers.new(name=name)
            layer.data.foreach_set("uv", np.stack([data[corners, 0], 1.0 - data[corners, 1]], 1).ravel())
        paint = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        c = colour[corners].copy()
        c[:, :3] = np.sqrt(np.clip(c[:, :3], 0, 2) / 2)
        paint.data.foreach_set("color", c.ravel())
        mesh.color_attributes.active_color = paint
        mesh.polygons.foreach_set("use_smooth", np.ones(len(quads), dtype=bool))
        mesh.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).tolist())
        return _finish(self.name, mesh, material)


class Tree:
    """Flat pieces with a colour in each corner, and normals of their own: a tree is lit like something round, not like its needles."""

    def __init__(self, name, seed):
        self.name, self.rng = name, random.Random(seed)
        self.p, self.n, self.c, self.u, self.f = [], [], [], [], []

    def face(self, points, normals, colours, sway=0.0):
        first = len(self.p)
        self.p += points
        self.n += normals if isinstance(normals, list) else [normals] * len(points)
        self.c += [tuple(c) + (1.0,) * (4 - len(c)) for c in (colours if isinstance(colours, list) else [colours] * len(points))]
        self.u += [sway if isinstance(sway, (int, float)) else sway[i] for i in range(len(points))]
        self.f.append(tuple(range(first, first + len(points))))

    def stick(self, a, b, ra, rb, low, high, sides=5):
        d = unit(sub(b, a))
        u = unit(cross(d, (0.31, 0.12, 0.94) if abs(d[2]) < 0.9 else (1, 0, 0)))
        v = cross(d, u)
        ring = [add(tuple(c * math.cos(2 * math.pi * k / sides) for c in u), v, math.sin(2 * math.pi * k / sides)) for k in range(sides)]
        for k in range(sides):
            q, r = ring[k], ring[(k + 1) % sides]
            self.face([add(a, q, ra), add(a, r, ra), add(b, r, rb), add(b, q, rb)], [q, r, r, q], [low, low, high, high])

    def build(self, material):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([(x, -z, y) for x, y, z in self.p], [], self.f)
        uv = mesh.uv_layers.new(name="UVMap")
        paint = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for i, loop in enumerate(mesh.loops):
            c = self.c[loop.vertex_index]
            uv.data[i].uv = (self.u[loop.vertex_index], 1.0)
            paint.data[i].color = tuple(math.sqrt(min(max(q, 0.0), 2.0) / 2.0) for q in c[:3]) + (c[3],)
        mesh.color_attributes.active_color = paint
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        mesh.normals_split_custom_set_from_vertices([(x, -z, y) for x, y, z in (unit(n) for n in self.n)])
        return _finish(self.name, mesh, material)


def _finish(name, mesh, material):
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    print("  %s: %d triangles" % (name, len(mesh.loop_triangles)))
    return obj


def save(parts, name, path):
    """parts: [(Field, Tree or Mesh, material name)]. All of them under one empty at the origin."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for part, material_name in parts:
        material = bpy.data.materials.get(material_name) or bpy.data.materials.new(material_name)
        part.build(material).parent = root
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE")
    print("MODEL_EXPORT_OK name=%s path=%s" % (name, path))
