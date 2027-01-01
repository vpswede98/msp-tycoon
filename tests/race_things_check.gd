extends SceneTree
## The race day's things, gone over as a body meets them. Nobody walks through anything, one gets into the caravan, the kiosk and the horse
## box and out again, every place somebody stands is free, and what moves moves the right way. No game and no window.
##   godot --headless --audio-driver Dummy --path . --script res://tests/race_things_check.gd

const STEP := 0.10
const RADIUS := 0.24
const TALL := 1.70
const WIDE := Rect2(-12.0, -10.0, 26.0, 27.0)
const HOUSES: Array[Array] = [["Caravan", "race_caravan"], ["Kiosk", "race_kiosk"], ["Horsebox", "race_horsebox"], ["Ramp", "race_ramp"], ["Plank", "race_plank"]]
## A place inside, where one has to be able to go: in the thing's own metres.
const INSIDE: Dictionary[String, Vector3] = {"Caravan": Vector3(-0.86, 0, 0.35), "Kiosk": Vector3(0.0, 0, -0.35), "Horsebox": Vector3(0.45, 0, -0.55)}
## Somebody's outside, seen from the thing: a place in the middle of its wall. No body can be there.
const WALLS: Dictionary[String, Array] = {
	"Caravan": [Vector3(0.9, 0, 1.0), Vector3(0.9, 0, -1.0), Vector3(-2.12, 0, 0), Vector3(-1.7, 0, 1.0), Vector3(0.6, 0, 0)], "Kiosk": [Vector3(-1.5, 0, 0), Vector3(0, 0, 1.0), Vector3(-0.6, 0, -1.0), Vector3(1.86, 0, 1.31)],
	"Horsebox": [Vector3(0.83, 0, 0.4), Vector3(-0.83, 0, 0), Vector3(0, 0, 1.02), Vector3(-0.1, 0, -1.2)], "TimeBox": [Vector3(0, 0, 0)], "FinishA": [Vector3(0, 0, 0)], "FinishB": [Vector3(0, 0, 0)], "Drum": [Vector3(0, 0, 0)],
}

var _room: Node3D
var _space: PhysicsDirectSpaceState3D
var _failed: int = 0
var _things: Array = []
var _shape := CapsuleShape3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_room = (load("res://game/places/race_things.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_room)
	for entry: Array in HOUSES:
		_things.append([_at(entry[0]), entry[1]])
	_shape.radius = RADIUS
	_shape.height = TALL
	await _settle()
	_space = _room.get_world_3d().direct_space_state
	var stands: Dictionary[Vector2i, float] = _on_foot(Vector2(-1.0, 3.2))
	print("        %d places to stand" % stands.size())
	for thing: String in INSIDE:
		_check("one gets into the %s" % thing, _reaches(stands, _at(thing).global_transform * INSIDE[thing]), "")
	for thing: String in WALLS:
		for spot: Vector3 in WALLS[thing]:
			var at: Vector3 = _at(thing).global_transform * spot
			_check("no body in the %s at %v" % [thing, spot], not _is_free(Vector2(at.x, at.z), 0.0) and not stands.has(_cell(at)), "")
	for thing: Node in _room.get_node("Things").get_children():
		for mark: Node in thing.find_children("Stand*", "Node3D", true, false):
			var at: Vector3 = (mark as Node3D).global_position
			_check("%s of the %s is free" % [mark.name, thing.name], _is_free(Vector2(at.x, at.z), at.y), str(at))
	# From everywhere one gets to, one gets back to where one began.
	var back: Dictionary[Vector2i, float] = {}
	for thing: String in INSIDE:
		var at: Vector3 = _at(thing).global_transform * INSIDE[thing]
		back = _on_foot(Vector2(at.x, at.z))
		_check("one gets out of the %s again" % thing, back.size() == stands.size(), "%d places from inside, %d from outside" % [back.size(), stands.size()])
	for car: Node in _room.get_node("Cars").get_children():
		var at: Vector3 = (car as Node3D).global_position
		_check("nobody walks through %s" % car.name, not _is_free(Vector2(at.x, at.z), 0.0) and not stands.has(_cell(at)), "")
	# Shut, a door stops one.
	for entry: Array in [["Caravan", "Door"], ["Horsebox", "DoorSide"]]:
		RaceThings.set_open(_at(entry[0]), entry[1], 0.0, _room.get_node("Solid") as StaticBody3D)
	await _settle()
	stands = _on_foot(Vector2(-1.0, 3.2))
	for thing: String in ["Caravan", "Horsebox"]:
		_check("a shut door keeps one out of the %s" % thing, not _reaches(stands, _at(thing).global_transform * INSIDE[thing]), "")
	_check_floors()
	_check_drum()
	await _check_car()
	print("RACE_THINGS_CHECK failed=%d" % _failed)
	quit(1 if _failed > 0 else 0)


func _at(thing: String) -> Node3D:
	return _room.get_node("Things/" + thing) as Node3D


func _check_floors() -> void:
	for entry: Array in [["Caravan", Vector3(-0.86, 0, 0.35), 0.462], ["Caravan", Vector3(-0.86, 0, 1.25), 0.265], ["Horsebox", Vector3(0, 0, 2.32), 0.24], ["Ramp", Vector3(0, 0, 0), 0.12], ["Plank", Vector3(0, 0, 0), 0.108], ["Ramp", Vector3(0, 0, 1.0), 0.0]]:
		var high: float = RaceThings.floor_over(_things, _at(entry[0]).global_transform * (entry[1] as Vector3), 0.0)
		_check("the floor of the %s at %v" % [entry[0], entry[1]], absf(high - float(entry[2])) < 0.03, "%.3f" % high)


func _check_drum() -> void:
	var drum: Node3D = _at("Drum")
	var cable := drum.find_child("Cable", true, false) as Node3D
	var last: float = 2.0
	for out: float in [0.0, 25.0, 50.0, 75.0, 99.0]:
		RaceThings.set_drum(drum, out)
		_check("the drum is thinner at %d m" % out, cable.scale.y < last and cable.scale.y > 0.33, "%.3f" % cable.scale.y)
		last = cable.scale.y
	RaceThings.set_drum(drum, 100.0)
	_check("nothing on an empty drum", not cable.visible, "")
	RaceThings.set_drum(drum, 45.0)
	var reel := drum.find_child("Reel", true, false) as Node3D
	var was: Basis = reel.basis
	RaceThings.turn_drum(drum, 0.1, 45.0)
	_check("the drum turns when cable leaves it", not reel.basis.is_equal_approx(was), "")


func _check_car() -> void:
	var car := RaceCar.new()
	car.number = 3
	_room.add_child(car)
	await process_frame
	var wheel := car.find_child("WheelFL", true, false) as Node3D
	var hub: float = wheel.global_position.y
	# Straight on, twenty metres.
	for i: int in 60:
		car.position.z += 0.2
		await process_frame
	_check("the car knows which way it goes", car.speed > 0.0, "%.1f" % car.speed)
	_check("its wheels stay on the ground", absf(wheel.global_position.y - hub) < 0.02, "%.3f" % (wheel.global_position.y - hub))
	# A bend to its left: the front wheels turn that way, and it leans to the right, out of the bend.
	for i: int in 60:
		car.rotation.y += 0.012
		car.position += car.basis.z * 0.12
		await process_frame
	var points: float = (car.global_basis.inverse() * wheel.global_basis.x).z
	_check("the front wheels point into the bend", points < -0.02, "%.3f" % points)
	var up: Vector3 = car.global_basis.inverse() * (car.find_child("RaceCar", true, false) as Node3D).global_basis.y
	_check("it leans out of the bend", up.x < -0.003, "%.4f" % up.x)
	var long: float = car.start_engine()
	_check("the engine starts, and is heard", long > 2.0 and car.running, "%.1f s" % long)
	car.driven = false
	_check("nobody sits in it", not (car.find_child("Driver", true, false) as Node3D).visible, "")
	car.number = 8
	_check("another car, and only one", car.find_children("RaceCar", "", true, false).size() == 1 and car.find_children("Solid", "", false, false).size() == 1, str(car.get_children()))


func _settle() -> void:
	for i: int in 4:
		await physics_frame


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / STEP), roundi(at.z / STEP))


func _reaches(stands: Dictionary[Vector2i, float], at: Vector3) -> bool:
	for i: int in range(-1, 2):
		for j: int in range(-1, 2):
			if stands.has(_cell(at) + Vector2i(i, j)):
				return true
	return false


## Everywhere a body gets to from here, and how high its feet are.
func _on_foot(from: Vector2) -> Dictionary[Vector2i, float]:
	var got: Dictionary[Vector2i, float] = {}
	var first := Vector2i(roundi(from.x / STEP), roundi(from.y / STEP))
	var next: Array[Vector2i] = [first]
	got[first] = _high(first)
	while not next.is_empty():
		var cell: Vector2i = next.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to: Vector2i = cell + way
			var at := Vector2(to) * STEP
			if got.has(to) or not WIDE.has_point(at):
				continue
			var high: float = _high(to)
			if _is_free(at, high):
				got[to] = high
				next.append(to)
	return got


func _high(cell: Vector2i) -> float:
	return RaceThings.floor_over(_things, Vector3(cell.x * STEP, 0, cell.y * STEP), 0.0)


func _is_free(at: Vector2, feet: float) -> bool:
	var asked := PhysicsShapeQueryParameters3D.new()
	asked.shape = _shape
	asked.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, feet + TALL * 0.5 + 0.03, at.y))
	return _space.intersect_shape(asked, 1).is_empty()


func _check(what: String, good: bool, seen: String) -> void:
	if not good:
		_failed += 1
	if not good or OS.get_cmdline_user_args().has("all"):
		print("%s  %s  %s" % ["ok  " if good else "FAIL", what, seen])
