class_name Gait
extends RefCounted
## How somebody who is put together of stiff parts walks from one place to another: two legs that swing from the hips, the shoes that go with them, and a body that
## goes up and down a little. Both legs are one piece in the models, so they are parted here once. Only for those who wear trousers.
##
## ClinicPeople moves it along and asks it for the legs after everything else has got its place. It decides nothing about where they go.

signal arrived

const STEP := 0.46                 ## metres from one foot to the other
const SWING := 0.267               ## radians a leg goes to each side: as much as makes a foot stay where it is on the floor
const LIFT := 0.045
const BOB := 0.016
const STARTS_IN := 0.30            ## seconds until they are at full speed, and as long to stop
const TURNS := 5.5                 ## how fast they turn towards where they go
const HIPS_FROM := 0.70            ## of how high the hips are: what lies above this is not a part of one leg

var speed: float = 1.0             ## metres in a second
## Somebody is in the way: they stand still until nobody is.
var waits: bool = false

var _who: ClinicPeople
var _legs: Dictionary[String, Node3D] = {}
var _shoes: Dictionary[String, Transform3D] = {}
var _hip: Dictionary[String, Vector3] = {}
var _rest_angle: Dictionary[String, float] = {}
var _points := PackedVector3Array()
var _next: int = 0
var _ends: float = NAN             ## how they stand when they are there, round the upright, or NAN
var _walked: float = 0.0
var _going: float = 0.0


func _init(who: ClinicPeople) -> void:
	_who = who
	var whole := who._parts["Legs"] as MeshInstance3D
	var high: float = whole.mesh.get_aabb().end.y
	for side: String in ClinicPeople.SIDES:
		var shoe: Node3D = who._parts["Shoe" + side]
		_shoes[side] = shoe.transform
		_hip[side] = Vector3(shoe.position.x * 0.8, high * 0.95, 0.0)
		_rest_angle[side] = atan2(shoe.position.z - _hip[side].z, _hip[side].y)
		var leg := MeshInstance3D.new()
		leg.name = "Leg" + side
		leg.mesh = _part_of(whole.mesh, side, high)
		leg.layers = whole.layers
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		whole.add_child(leg)
		_legs[side] = leg
	whole.mesh = _part_of(whole.mesh, "", high)


## Those of its triangles that belong to one leg, or with "" to neither of them. All of its colours are there, so that they keep their numbers.
static func _part_of(mesh: Mesh, side: String, high: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
		var some := PackedInt32Array()
		for i: int in range(0, corners.size(), 3):
			var a: Vector3 = points[corners[i]]
			var b: Vector3 = points[corners[i + 1]]
			var c: Vector3 = points[corners[i + 2]]
			var whose: String = "" if minf(a.y, minf(b.y, c.y)) > high * HIPS_FROM else "L" if a.x + b.x + c.x > 0.0 else "R"
			if whose == side:
				some.append_array([corners[i], corners[i + 1], corners[i + 2]])
		if some.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = some
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(surface))
	return out


func is_walking() -> bool:
	return not _points.is_empty()


## Along these points on the floor, in the world, and then turned so that they face `ends`, round the upright in radians, or as they came with NAN.
func go(points: PackedVector3Array, ends: float = NAN) -> void:
	_points = points
	_next = 0
	_ends = ends
	waits = false


## They stop where they are.
func stop() -> void:
	_points = PackedVector3Array()
	_ends = NAN


## Where they are on their way to, or where they are.
func goal() -> Vector3:
	return _points[-1] if not _points.is_empty() else _who.global_position


## What is right in front of them, for whoever looks out for them.
func ahead() -> Vector3:
	return (_points[mini(_next, _points.size() - 1)] - _who.global_position).normalized() if is_walking() else Vector3.ZERO


func process(delta: float) -> void:
	var walks: bool = is_walking() and not waits
	_going = move_toward(_going, 1.0 if walks else 0.0, delta / STARTS_IN)
	if is_walking():
		var left: float = speed * _going * delta
		while left > 0.0 and is_walking():
			var to: Vector3 = _points[_next] - _who.global_position
			to.y = 0.0
			var far: float = to.length()
			if far > 0.002:
				_turn(atan2(to.x, to.z), delta)
			var now: float = minf(left, far)
			_who.global_position += to.normalized() * now
			_walked += now
			left -= now
			if far - now > 0.002:
				break
			_next += 1
			if _next >= _points.size():
				_points = PackedVector3Array()
				arrived.emit()
				break
	elif not is_nan(_ends):
		_turn(_ends, delta)
		if absf(wrapf(_ends - _who.global_rotation.y, -PI, PI)) < 0.02:
			_ends = NAN


func _turn(to: float, delta: float) -> void:
	_who.global_rotation.y = lerp_angle(_who.global_rotation.y, to, clampf(delta * TURNS, 0.0, 1.0))


## How much the body has gone down, for ClinicPeople: it is lowest when both feet are on the floor.
func sinks() -> float:
	return BOB * _going * absf(sin(_walked / STEP * PI))


## The legs and the shoes, after the rest of them has been put in its place. Every other step is the same.
func pose() -> void:
	for side: String in _legs:
		var turn: float = _walked / STEP * PI + (0.0 if side == "L" else PI)
		var angle: float = (sin(turn) * SWING - _rest_angle[side]) * _going
		var up: float = maxf(cos(turn), 0.0) * LIFT * _going
		var swing := Basis(Vector3.RIGHT, -angle)
		var hip: Vector3 = _hip[side]
		_legs[side].transform = Transform3D(swing, hip - swing * hip + Vector3(0, up, 0))
		var shoe: Transform3D = _shoes[side]
		var foot: Vector3 = hip + swing * (shoe.origin - hip)
		# The shoe stays flat on the floor while it carries, and points down behind.
		foot.y = up + maxf(0.0, -sin(turn)) * 0.02 * _going
		_who._parts["Shoe" + side].transform = Transform3D(Basis(Vector3.RIGHT, maxf(0.0, -sin(turn)) * 0.35 * _going) * shoe.basis, foot)
