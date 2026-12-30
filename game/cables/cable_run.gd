@tool
class_name CableRun
extends MeshInstance3D
## A cable drawn as a round tube through a list of points (local space, metres).
## The curve is smooth, so a few points are enough: where it leaves, where it rests,
## where it arrives.

@export var points: PackedVector3Array = PackedVector3Array():
	set(value):
		points = value
		_rebuild()
@export var radius: float = 0.003:
	set(value):
		radius = value
		_rebuild()
@export var colour: Color = Color(0.1, 0.1, 0.1):
	set(value):
		colour = value
		_rebuild()
@export var cable_roughness: float = 0.55

const SIDES := 7
const STEP := 0.012


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if points.size() < 2:
		mesh = null
		return
	var path: PackedVector3Array = smooth_path(points, STEP)
	mesh = build_tube(path, radius, SIDES)
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = cable_roughness
	material_override = material


## Catmull-Rom through the points, sampled about every `step` metres.
static func smooth_path(control: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var count: int = control.size()
	for i: int in count - 1:
		var p0: Vector3 = control[maxi(i - 1, 0)]
		var p1: Vector3 = control[i]
		var p2: Vector3 = control[i + 1]
		var p3: Vector3 = control[mini(i + 2, count - 1)]
		var pieces: int = maxi(2, ceili(p1.distance_to(p2) / step))
		for j: int in pieces:
			var t: float = float(j) / float(pieces)
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(control[count - 1])
	return out


## A tube along a path, with frames carried from one ring to the next so it never twists.
static func build_tube(path: PackedVector3Array, tube_radius: float, sides: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var tangent: Vector3 = (path[1] - path[0]).normalized()
	var side: Vector3 = tangent.cross(Vector3.UP)
	if side.length() < 0.01:
		side = tangent.cross(Vector3.RIGHT)
	side = side.normalized()
	for i: int in path.size():
		var next_tangent: Vector3 = tangent
		if i < path.size() - 1:
			next_tangent = (path[i + 1] - path[maxi(i - 1, 0)]).normalized()
		var axis: Vector3 = tangent.cross(next_tangent)
		if axis.length() > 0.00001:
			side = side.rotated(axis.normalized(), tangent.angle_to(next_tangent))
		tangent = next_tangent
		var up: Vector3 = tangent.cross(side).normalized()
		for s: int in sides:
			var angle: float = TAU * float(s) / float(sides)
			var normal: Vector3 = side * cos(angle) + up * sin(angle)
			vertices.append(path[i] + normal * tube_radius)
			normals.append(normal)
	for i: int in path.size() - 1:
		for s: int in sides:
			var a: int = i * sides + s
			var b: int = i * sides + (s + 1) % sides
			var c: int = a + sides
			var d: int = b + sides
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return tube
