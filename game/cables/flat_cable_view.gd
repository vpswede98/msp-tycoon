class_name FlatCableView
extends CableView
## The flat blue cable of the second-hand switch: a network plug without a boot at end 0, nine holes and two screws at end 1. It is held, hangs and
## lies as every other cable. While nobody uses it, it is wound up beside the switch, and only goes there and back.

const PLUGS: PackedStringArray = ["res://assets/models/flat_plug.glb", "res://assets/models/serial_plug.glb"]
const BLUE := Color("6fa3bf")       ## as the plugs: tools/blender/make_console.py has the same, and the two measures
const WIDE := 0.0062
const THICK := 0.0021

## The points it goes through from end 0 to end 1 while it is wound up, in the world, or nothing.
var lies: PackedVector3Array = PackedVector3Array():
	set(value):
		lies = value
		_dirty = true


## The points it lies through after end 0 before it hangs or falls to the other end, in the world, or nothing.
var goes_by: PackedVector3Array = PackedVector3Array():
	set(value):
		goes_by = value
		_dirty = true


func _init() -> void:
	colour = BLUE
	radius = THICK * 0.5 + 0.0006


func _make_plugs() -> void:
	for scene: String in PLUGS:
		var plug: Node3D = (load(scene) as PackedScene).instantiate() as Node3D
		plug.top_level = true
		add_child(plug)
		_plugs.append(plug)


## The plug at an end, for what is to be clicked.
func plug(end: int) -> Node3D:
	return _plugs[end] if end < _plugs.size() else null


## The one with the screws meets the edge of its socket, and does not go in behind it.
func _depth(end: int) -> float:
	return SEAT_DEPTH if end == 0 else 0.0


func _points() -> PackedVector3Array:
	if not lies.is_empty():
		return lies
	if goes_by.size() < 2:
		return super()
	var out := PackedVector3Array([_exit(0)])
	out.append_array(goes_by)
	var last: Vector3 = goes_by[-1]
	var b: Vector3 = _exit(1)
	var length: float = last.distance_to(b) * (1.0 + maxf(_slack, 0.0)) + 0.10
	out.append_array(CableMath.hang(last, (last - goes_by[-2]).normalized(), b, _plugs[1].global_basis.z, length, radius).slice(1))
	return out


func _mesh_along(run: PackedVector3Array) -> ArrayMesh:
	return band(run)


## A band along a path. Where it lies its wide side is up, and where it falls it keeps the way it had.
static func band(run: PackedVector3Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var side := Vector3.ZERO
	for i: int in run.size():
		var way: Vector3 = (run[mini(i + 1, run.size() - 1)] - run[maxi(i - 1, 0)]).normalized()
		var level: Vector3 = way.cross(Vector3.UP)
		if side == Vector3.ZERO:
			side = level.normalized() if level.length() > 0.05 else Vector3.RIGHT
		# It turns over a hand's breadth, not from one piece to the next. The nearer it is to falling straight, the less it cares.
		var wanted: Vector3 = side if level.length() < 0.05 else level.normalized() * signf(level.dot(side) if absf(level.dot(side)) > 0.0001 else 1.0)
		side = side.lerp(wanted, 0.25 * level.length())
		side = (side - way * side.dot(way)).normalized()
		var up: Vector3 = side.cross(way).normalized()
		var half: Vector3 = side * WIDE * 0.5
		var thin: Vector3 = up * THICK * 0.5
		var corners: Array[Vector3] = [run[i] + half + thin, run[i] - half + thin, run[i] - half - thin, run[i] + half - thin]
		var faces: Array[Vector3] = [up, -side, -up, side]
		for k: int in 4:
			vertices.append(corners[k])
			vertices.append(corners[(k + 1) % 4])
			normals.append(faces[k])
			normals.append(faces[k])
	for i: int in run.size() - 1:
		for k: int in 4:
			var a: int = i * 8 + k * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 8, a + 1, a + 9, a + 8]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
