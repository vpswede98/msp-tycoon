class_name RoomWalker
extends RefCounted
## Somebody who walks about in a place while the player does: they stop for whoever stands in front of them, go round when that takes too long, and open the doors
## on their way. Whoever uses it says where to.

signal arrived

const STOPS_AT := 0.80             ## metres to somebody in front of them
const IN_FRONT := 0.35
const PATIENCE := 1.2              ## seconds, and then they go round
const OPENS_AT := 1.15             ## metres from a door
const IN_THE_DOOR := 0.45
const STOOD_STILL := 0.25          ## metres that somebody may have moved and still be gone round the same way
const TOO_NEAR := 0.36

var person: ClinicPeople
var _paths: RoomPaths
var _room: Node3D
var _others: Callable              ## gives those who may be in the way, as Array[Vector3]
var _doors: Dictionary[String, Vector3]
var _to: Vector3 = Vector3.INF
var _ends: float = NAN
var _shut: Array[String] = []      ## doors on the way that they have not come to
var _waited: float = 0.0
var _held: bool = false
var _goes_round: Array[Vector3] = []   ## those that the way they are on now leads round


## `doors` is where the middle of each door is that they may open, by the name that room.set_door() knows.
func _init(who: ClinicPeople, room: Node3D, paths: RoomPaths, doors: Dictionary[String, Vector3], others: Callable) -> void:
	person = who
	_room = room
	_paths = paths
	_doors = doors
	_others = others
	person.gait().arrived.connect(_on_there)


func go(to: Vector3, ends: float = NAN) -> void:
	_to = to
	_ends = ends
	_waited = 0.0
	_set_out([] as Array[Vector3])


func _set_out(round_these: Array[Vector3]) -> bool:
	var points: PackedVector3Array = _paths.way(person.global_position, _to, round_these)
	if points.is_empty():
		return false
	_goes_round = round_these
	_shut.clear()
	var from: Vector3 = person.global_position
	for point: Vector3 in points:
		for which: String in _doors:
			if not _shut.has(which) and Geometry3D.get_closest_point_to_segment(_doors[which], from, point).distance_to(_doors[which]) < IN_THE_DOOR:
				_shut.append(which)
		from = point
	person.gait().go(points, _ends)
	return true


func is_walking() -> bool:
	return _to != Vector3.INF


func stop() -> void:
	_to = Vector3.INF
	person.gait().stop()


## Somebody talks to them: they stand still until that is over.
func hold(on: bool) -> void:
	_held = on


func _on_there() -> void:
	_to = Vector3.INF
	arrived.emit()


## The way they are on leads past this one, who has not moved since it was looked for.
func _is_gone_round(at: Vector3, far: float) -> bool:
	return far > TOO_NEAR and _goes_round.any(func(there: Vector3) -> bool: return there.distance_to(at) < STOOD_STILL)


func process(delta: float) -> void:
	if not is_walking():
		return
	var gait: Gait = person.gait()
	if not gait.is_walking():
		# There was no way when it was asked for: the floor has not been looked at yet, or somebody stood in the door.
		_waited += delta
		if _waited > PATIENCE:
			_waited = 0.0
			_set_out([] as Array[Vector3])
		return
	var here: Vector3 = person.global_position
	for which: String in _shut.duplicate():
		if _doors[which].distance_to(here) < OPENS_AT:
			_shut.erase(which)
			if not bool(_room.call("is_door_open", which)):
				_room.call("set_door", which, true)
	var near: Array[Vector3] = []
	var is_shut_in: bool = false
	for at: Vector3 in _others.call(person) as Array[Vector3]:
		var to: Vector3 = (at - here) * Vector3(1, 0, 1)
		if to.length() < STOPS_AT:
			near.append(at)
			is_shut_in = is_shut_in or (gait.ahead().dot(to.normalized()) > IN_FRONT and not _is_gone_round(at, to.length()))
	gait.waits = _held or is_shut_in
	_waited = _waited + delta if is_shut_in and not _held else 0.0
	if _waited > PATIENCE:
		_waited = 0.0
		_set_out(near)
