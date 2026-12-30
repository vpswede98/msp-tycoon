"""Does anything on a model hang in the air? Every piece has to touch another one, and so on all the way to the largest.
  blender -b --factory-startup --python tools/blender/check_loose.py -- assets/models/sawmill_tractor.glb [millimetres]
Pieces that are nearer to each other than that (5 mm if nothing is said) count as touching. Exits with 1 if any is loose."""
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
near = float(args[1]) / 1000 if len(args) > 1 else 0.005
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=args[0])
bm = bmesh.new()
for thing in bpy.data.objects:
    if thing.type == "MESH":
        part = bmesh.new()
        part.from_mesh(thing.data)
        part.transform(thing.matrix_world)
        mesh = bpy.data.meshes.new("part")
        part.to_mesh(mesh)
        bm.from_mesh(mesh)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00002)
bm.verts.index_update()
seen, pieces = set(), []
for vert in bm.verts:
    if vert.index in seen:
        continue
    seen.add(vert.index)
    stack, mine = [vert], []
    while stack:
        one = stack.pop()
        mine.append(one)
        for edge in one.link_edges:
            other = edge.other_vert(one)
            if other.index not in seen:
                seen.add(other.index)
                stack.append(other)
    pieces.append(mine)
sets = []
for mine in pieces:
    faces = {face for vert in mine for face in vert.link_faces}
    if not faces:
        continue
    where = {vert: k for k, vert in enumerate(mine)}
    points = [vert.co.copy() for vert in mine]
    low = Vector(min(p[a] for p in points) for a in range(3))
    high = Vector(max(p[a] for p in points) for a in range(3))
    # Along the long edges too, or a rod that lies across another one is missed.
    probes = list(points)
    for edge in {e for vert in mine for e in vert.link_edges}:
        a, b = (v.co for v in edge.verts)
        for k in range(1, int((b - a).length / 0.02) + 1):
            probes.append(a.lerp(b, k * 0.02 / (b - a).length))
    sets.append((BVHTree.FromPolygons(points, [[where[v] for v in f.verts] for f in faces]), probes, low, high))


def touch(a, b):
    if any(a[2][k] - near > b[3][k] or b[2][k] - near > a[3][k] for k in range(3)):
        return False
    if a[0].overlap(b[0]):
        return True
    return any(tree.find_nearest(p, near)[0] is not None for tree, probes in ((a[0], b[1]), (b[0], a[1])) for p in probes)


largest = max(range(len(sets)), key=lambda i: (sets[i][3] - sets[i][2]).length)
held, stack, left = {largest}, [largest], set(range(len(sets))) - {largest}
while stack:
    one = stack.pop()
    for other in [k for k in left if touch(sets[one], sets[k])]:
        left.discard(other)
        held.add(other)
        stack.append(other)


def gap(a, b):
    """How far it is from one piece to another, at most half a metre."""
    found = [tree.find_nearest(p, 0.5)[3] for tree, probes in ((a[0], b[1]), (b[0], a[1])) for p in probes]
    return min((d for d in found if d is not None), default=0.5)


# What hangs together is said once, with how far it is from what holds: a knob on its plate is one thing, not two.
groups, rest = [], set(left)
while rest:
    stack, mine = [rest.pop()], []
    while stack:
        one = stack.pop()
        mine.append(one)
        for other in [k for k in rest if touch(sets[one], sets[k])]:
            rest.discard(other)
            stack.append(other)
    groups.append(mine)
rows = []
for mine in groups:
    low = Vector(min(sets[k][2][a] for k in mine) for a in range(3))
    high = Vector(max(sets[k][3][a] for k in mine) for a in range(3))
    close = [k for k in held if all(sets[k][2][a] - 0.5 < high[a] and sets[k][3][a] + 0.5 > low[a] for a in range(3))]
    rows.append((min((gap(sets[j], sets[k]) for j in mine[:12] for k in close), default=0.5) * 1000, len(mine), low, high))
for away, count, low, high in sorted(rows, key=lambda row: -row[0])[:40]:
    print("LOOSE by %.0f mm at %.3f %.3f %.3f, %.3f x %.3f x %.3f, %d pieces" % (away, *((low + high) / 2), *(high - low), count))
print("CHECK_LOOSE %s: %d pieces, %d loose in %d groups" % (args[0], len(sets), len(left), len(groups)))
sys.exit(1 if left else 0)
