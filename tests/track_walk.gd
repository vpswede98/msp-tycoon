extends SceneTree
## The race track: can a body walk to every place where somebody stands or works, with the rope down and with it up? Is there anywhere one gets to and cannot leave?
## Does height_at() say what is drawn? Do the light, the door and the ropes do what they should? No game and no window.
##   godot --headless --audio-driver Dummy --path . --script res://tests/track_walk.gd

const STEP := 0.25
const RADIUS := 0.24
const TALL := 1.70
const NEEDED: PackedStringArray = ["CaravanSpot", "KioskSpot", "HorseBoxSpot", "FinishA", "FinishB", "BoxFinish", "Generator", "PlankSpot", "RampSpot", "Rolf", "Lasse", "Bengan", "Zeb", "Micke", "Jocke", "Gittan",
	"PipeEast", "PipeWest", "HutHoleOut", "HutHoleIn", "PlayerStart", "PlayerHut", "PlayerEvening", "StandListRouter", "StandTable"]
const PLACES: Dictionary[String, Vector2] = {
	"the forest road": Vector2(48, 24), "the pipe, east": Vector2(12.2, -4.9), "the pipe, west": Vector2(1.8, -4.9), "the water in the west": Vector2(-40, -3.9), "the water in the east": Vector2(48, -4.3), "the slope": Vector2(-34, 20),
	"behind the hut": Vector2(-54.0, 29.5), "beside the hut": Vector2(-62.0, 26.0), "in the hut": Vector2(-55.5, 26.4), "the shelf with the router": Vector2(-54.3, 27.3), "the pew": Vector2(-57.4, 27.1), "the depot": Vector2(9.0, 9.0),
	"the finish, near side": Vector2(1.5, -6.6), "the far end of the rope": Vector2(43.5, -0.8),
}
const TRACK_PLACES: Dictionary[String, Vector2] = {"the finish line": Vector2(0, -15), "the first corner": Vector2(-70, -34), "the infield": Vector2(-10, -30), "the screen": Vector2(-43.0, -40.5), "the third corner": Vector2(45, -29), "the far wall": Vector2(48, -76), "the grid": Vector2(15, -15.3)}
## Where one gets in: [the place, somewhere outside its door, somewhere inside], in the thing's own metres.
const WAYS_IN: Array[Array] = [["CaravanSpot", Vector2(-0.86, 1.90), Vector2(-0.86, 0.35)], ["HorseBoxSpot", Vector2(1.80, -0.71), Vector2(0.45, -0.55)], ["KioskSpot", Vector2(0.98, -1.80), Vector2(0.0, -0.35)]]
## What stands on each place, by the name of its model's file. The cars have a node of their own.
const THINGS: Dictionary[String, String] = {"CaravanSpot": "race_caravan", "KioskSpot": "race_kiosk", "HorseBoxSpot": "race_horsebox", "FinishA": "race_finish_a", "FinishB": "race_finish_b", "BoxFinish": "race_time_box", "Generator": "generator"}

var _room: TrackRoom
var _space: PhysicsDirectSpaceState3D
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_room = (load("res://game/places/track.tscn") as PackedScene).instantiate() as TrackRoom
	root.add_child(_room)
	_places()
	await _ground()
	_track()
	await _states()
	_room.set_door("hut", true, true)
	_room.set_racing(false)
	await _settle()
	var stands: Dictionary[Vector2i, bool] = _walk("the rope is down")
	for named: Dictionary[String, Vector2] in [PLACES, TRACK_PLACES]:
		for what: String in named:
			_near(stands, what, named[what], 0.6)
	for mark: Node in _room.get_node("Places").get_children():
		if mark is Marker3D and not str(mark.name).begins_with("Car") and not str(mark.name) in ["CaravanSpot", "KioskSpot", "HorseBoxSpot", "Generator"]:
			_near(stands, str(mark.name), Vector2((mark as Marker3D).position.x, (mark as Marker3D).position.z), 1.6)
	_ways_out(stands)
	_reach(stands)
	_things(stands)
	_room.set_racing(true)
	await _settle()
	stands = _walk("the rope is up")
	for what: String in PLACES:
		_near(stands, what, PLACES[what], 0.6)
	var on_it: int = 0
	for at: Vector2i in stands:
		on_it += 1 if _room.from_track(Vector3(at.x * STEP, 0, at.y * STEP)) < 5.0 else 0
	_check("nobody gets onto the track while they race", on_it == 0, "%d places" % on_it)
	_room.set_racing(false)
	_room.set_door("hut", false, true)
	await _settle()
	stands = _walk("the door is shut")
	_check("a shut door keeps people out", _nearest(stands, Vector2(-55.5, 26.4)) > 0.8, "")
	print("TRACK_WALK failed=%d" % _failed)
	quit(1 if _failed > 0 else 0)


## The real things stand there, nobody walks through them, and one gets into those that have a floor or a hatch, and out again.
func _things(stands: Dictionary[Vector2i, bool]) -> void:
	for mark: String in THINGS:
		var whole: Node = _room.spot(mark).get_node_or_null("Model")
		_check("%s has its model" % mark, whole != null and whole.get_child_count() > 1 and whole.get_child(0).scene_file_path.get_file() == THINGS[mark] + ".glb", "")
		_check("%s stops a body" % mark, whole != null and whole.get_node("Body").get_child_count() > 0, "")
	for i: int in 8:
		var place: Marker3D = _room.spot("Car%d" % (i + 1))
		var car := place.get_node_or_null("Model") as RaceCar
		_check("Car%d is car number %d" % [i + 1, i + 1], car != null and car.number == i + 1, "")
		_check("nobody walks through Car%d" % (i + 1), not _free(Vector2(place.position.x, place.position.z)), "")
	for entry: Array in WAYS_IN:
		var place: Transform3D = _room.spot(entry[0] as String).global_transform
		var outside: Vector3 = place * Vector3((entry[1] as Vector2).x, 0, (entry[1] as Vector2).y)
		var inside: Vector3 = place * Vector3((entry[2] as Vector2).x, 0, (entry[2] as Vector2).y)
		_near(stands, "the door of %s" % entry[0], Vector2(outside.x, outside.z), 0.6)
		_check("one gets into %s" % entry[0], _gets_to(outside, inside), "")
	for entry: Array in [["CaravanSpot", Vector3(-0.86, 0.462, 0.35)], ["HorseBoxSpot", Vector3(0.45, 0.455, -0.55)]]:
		var at: Vector3 = _room.spot(entry[0] as String).global_transform * (entry[1] as Vector3)
		_check("in %s one stands on its floor" % entry[0], absf(_room.floor_at(at) - at.y) < 0.03, "%.3f, the floor is at %.3f" % [_room.floor_at(at), at.y])


## With steps of five centimetres: a door is not much wider than whoever goes through it. No further than four metres from where one begins.
func _gets_to(from: Vector3, to: Vector3) -> bool:
	const FINE := 0.05
	var tried: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	var goal := Vector2(to.x - from.x, to.z - from.z)
	var turn: int = 0
	while turn < next.size():
		var step: Vector2i = next[turn]
		turn += 1
		if not _free(Vector2(from.x, from.z) + Vector2(step) * FINE):
			continue
		if (Vector2(step) * FINE).distance_to(goal) < 0.12:
			return true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not tried.has(step + way) and Vector2(step + way).length() * FINE < 4.0:
				tried[step + way] = true
				next.append(step + way)
	return false


func _settle() -> void:
	for i: int in 4:
		await physics_frame
	_space = _room.get_world_3d().direct_space_state


func _places() -> void:
	for mark: String in NEEDED:
		_check("%s is there" % mark, _room.spot(mark) != null, "")
	for i: int in 20:
		_check("Crowd%02d is there" % (i + 1), _room.spot("Crowd%02d" % (i + 1)) != null, "")
	for i: int in 8:
		var car: Marker3D = _room.spot("Car%d" % (i + 1))
		_check("Car%d stands on the track, the way they drive" % (i + 1), car != null and _room.from_track(car.position) < 3.2 and car.basis.z.dot(Vector3(-1, 0, 0)) > 0.98, "")
	# The metres in section 3 of the contract, as the crow flies
	var caravan: Vector3 = _room.spot("CaravanSpot").position
	for entry: Array in [["HutHoleOut", 85.0], ["FinishA", 30.0], ["KioskSpot", 45.0], ["HorseBoxSpot", 20.0]]:
		var far: float = caravan.distance_to(_room.spot(entry[0] as String).position)
		_check("%s is about %d m from the caravan" % [entry[0], int(entry[1])], absf(far - float(entry[1])) < 5.0, "%.1f m" % far)


## What height_at() says against what is drawn: a thousand places thrown over the pit, each looked down at through the triangles.
func _ground() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 19         # the drawn ground alone, not the walls that stand on it
	_room.add_child(body)
	for part: Node in _room.get_node("Ground/Pit").find_children("*", "MeshInstance3D", true, false):
		if str(part.name) == "Heap":
			continue
		var shape := CollisionShape3D.new()
		shape.name = part.name
		var faces := (part as MeshInstance3D).mesh.create_trimesh_shape()
		faces.backface_collision = true
		shape.shape = faces
		body.add_child(shape)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = _room.get_world_3d().direct_space_state
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var worst: float = 0.0
	var where := Vector2.ZERO
	var what: String = ""
	var total: float = 0.0
	var steps: float = 0.0
	var count: int = 0
	for i: int in 1500:
		var x: float = dice.randf_range(-80.0, 68.0)
		var z: float = dice.randf_range(-70.0, 32.0)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z), 1 << 19))
		if hit.is_empty():
			_check("there is ground at %.1f, %.1f" % [x, z], false, "")
			continue
		var off: float = absf((hit["position"] as Vector3).y - _room.height_at(x, z))
		total += off
		count += 1
		if off > worst:
			worst = off
			where = Vector2(x, z)
			what = "%s at %.2f, said %.2f" % [((hit["collider"] as CollisionObject3D).shape_owner_get_owner((hit["collider"] as CollisionObject3D).shape_find_owner(hit["shape"] as int)) as Node).name, (hit["position"] as Vector3).y, _room.height_at(x, z)]
	body.free()
	_check("height_at() is what is drawn", worst < 0.14 and total / count < 0.012, "worst %.3f m at %s (%s), on average %.4f m" % [worst, where, what, total / count])


func _track() -> void:
	_check("a round is between 330 and 420 m", _room.round_length() > 330.0 and _room.round_length() < 420.0, "%.1f m" % _room.round_length())
	_check("it begins at the finish", absf(_room.track_at(0.0).origin.x) < 0.3 and _room.track_at(0.0).origin.z < -12.0, str(_room.track_at(0.0).origin))
	_check("and they drive west there", _room.track_at(0.0).basis.z.x < -0.98, str(_room.track_at(0.0).basis.z))
	var before: Transform3D = _room.track_at(0.0)
	var turn: float = 0.0
	var steep: float = 1.0
	for i: int in range(1, 700):
		var here: Transform3D = _room.track_at(i * 0.5)
		turn = maxf(turn, before.basis.z.angle_to(here.basis.z))
		steep = minf(steep, here.basis.y.y)
		before = here
	_check("nothing jumps on the way round", turn < 0.12, "%.3f in half a metre" % turn)
	_check("no car lies on its side", steep > 0.93, "%.3f" % steep)
	var side: Vector3 = _room.track_at(50.0, 3.0).origin - _room.track_at(50.0).origin
	_check("to the right is the infield", side.z < -2.5, str(side))


func _states() -> void:
	for light: String in TrackRoom.LIGHTS:
		_room.light = light
		_check("the light is %s at once" % light, _room.light == light and not _room.is_light_moving(), _room.light)
	_room.light = "fog"
	var thick: float = _room.environment.fog_density
	var came: Array[String] = []
	_room.light_changed.connect(func(which: String) -> void: came.append(which))
	_room.set_light("day", 0.8)
	await create_timer(0.4).timeout
	var half: float = _room.environment.fog_density
	_check("halfway there is less fog, and there is some", _room.is_light_moving() and half < thick and half > 0.0012, "%.4f -> %.4f" % [thick, half])
	_room.set_light("evening", 0.3)               # and somebody changes their mind on the way
	await create_timer(0.7).timeout
	_check("it comes to the last one that was asked for", came == ["evening"] and not _room.is_light_moving(), str(came))
	_room.set_light("midnight")
	_check("a light that does not exist changes nothing", _room.light == "evening", "")
	var moved: Array[bool] = []
	_room.door_moved.connect(func(_which: String, open: bool) -> void: moved.append(open))
	_room.set_door("hut", true)
	_room.set_door("hut", true)
	await create_timer(1.4).timeout
	var leaf: Node3D = _room.get_node("Doors/hut") as Node3D
	_check("the door opens once, into the hut", moved == [true] and leaf.basis.x.z < -0.9, "%s %s" % [moved, leaf.basis.x])
	for racing: bool in [true, false]:
		_room.set_racing(racing)
		_check("one rope is seen, not both", (_room.find_child("GateRope", true, false) as Node3D).visible == racing and (_room.find_child("GateRopeDown", true, false) as Node3D).visible != racing, "")
	_room.break_rope()
	_check("the torn rope lies there", (_room.find_child("RopeTorn", true, false) as Node3D).visible and not (_room.find_child("RopeCorner", true, false) as Node3D).visible, "")
	_room.break_rope(false)
	var kinds: Dictionary[String, bool] = {}
	for spot: Vector2 in [Vector2(-10, -15), Vector2(-55.5, 26), Vector2(-40, -3.9), Vector2(-57.5, 31.6), Vector2(20, 31), Vector2(-34, 18)]:
		kinds[_room.underfoot_at(spot.x, spot.y)] = true
	_check("the ground is not the same everywhere", kinds.size() >= 5, str(kinds.keys()))
	_check("on the hut's floor one stands on the floor", is_equal_approx(_room.floor_at(Vector3(-55.5, 0, 26)), 3.36), "")
	# The mix: everything it can be asked for, once
	var bank := SoundBank.new()
	root.add_child(bank)
	var mix := TrackMix.new()
	_room.add_child(mix)
	mix.setup(_room, bank)
	mix.set_generator(true)
	var car := Node3D.new()
	_room.add_child(car)
	car.global_transform = _room.track_at(0.0)
	mix.follow_car(car)
	for i: int in 40:
		car.global_transform = _room.track_at(i * 0.4)
		await process_frame
	var said: Dictionary[String, bool] = {}
	for x: int in range(-80, 68, 3):
		for z: int in range(-70, 32, 3):
			said[mix.step_sound(Vector3(x, 0, z))] = true
	_check("steps have at least five sounds", said.size() >= 5, str(said.keys()))
	car.free()
	mix.set_race(true)
	mix.set_race(false)
	mix.set_here(false)
	mix.queue_free()
	bank.queue_free()


# ---------------------------------------------------------------------------
# On foot

func _free(at: Vector2) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = TALL - 0.30
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, _room.floor_at(Vector3(at.x, 0, at.y)) + 0.30 + shape.height * 0.5, at.y))
	return _space.intersect_shape(query, 1).is_empty()


func _walk(state: String) -> Dictionary[Vector2i, bool]:
	print("--- ", state)
	var start: Vector3 = (_room.get_node("Start") as Node3D).position
	var first := Vector2i(roundi(start.x / STEP), roundi(start.z / STEP))
	var stands: Dictionary[Vector2i, bool] = {}
	var tried: Dictionary[Vector2i, Vector2i] = {first: first}
	var next: Array[Vector2i] = [first]
	_check("the start is free", _free(Vector2(first) * STEP), str(start))
	var turn: int = 0
	var slipped: bool = false
	while turn < next.size() and stands.size() < 260000:
		var at: Vector2i = next[turn]
		turn += 1
		if not _free(Vector2(at) * STEP):
			continue
		stands[at] = true
		if state == "the rope is up" and not slipped and _room.from_track(Vector3(at.x * STEP, 0, at.y * STEP)) < 5.0:
			slipped = true
			var way_there: PackedStringArray = []
			var step: Vector2i = at
			while step != first:
				if way_there.size() < 400:
					way_there.append("%.1f,%.1f" % [step.x * STEP, step.y * STEP])
				step = tried[step]
			print("        the way onto the track, from its end: ", "  ".join(way_there.slice(0, 60)))
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not tried.has(at + way):
				tried[at + way] = at
				next.append(at + way)
	var low := Vector2(1e6, 1e6)
	var high := -low
	for at: Vector2i in stands:
		low = low.min(Vector2(at) * STEP)
		high = high.max(Vector2(at) * STEP)
	print("        %d places to stand, %.0f m2, from %s to %s" % [stands.size(), stands.size() * STEP * STEP, low, high])
	_check("nobody walks out of the pit", low.x > -86.0 and high.x < 74.0 and low.y > -84.0 and high.y < 36.0, "")
	return stands


## The ground is followed, not fallen onto, so whoever got down gets up. What could still hold somebody is a pocket between solid things: one that is reached is left the same way.
## What is asked here is that no wall is so steep that a stride takes one up more than a leg is long.
func _ways_out(stands: Dictionary[Vector2i, bool]) -> void:
	var worst: float = 0.0
	var where := Vector2i.ZERO
	for at: Vector2i in stands:
		var here: float = _room.floor_at(Vector3(at.x * STEP, 0, at.y * STEP))
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if stands.has(at + way):
				var up: float = absf(_room.floor_at(Vector3((at.x + way.x) * STEP, 0, (at.y + way.y) * STEP)) - here)
				if up > worst:
					worst = up
					where = at
	# The highest step is the one into the horse box by its side door: 46 cm and what the ground slopes.
	_check("no stride goes up or down more than 56 cm", worst < 0.56, "%.2f m at %s" % [worst, Vector2(where) * STEP])


## Everything that can be pointed at is near enough to somewhere one can stand.
func _reach(stands: Dictionary[Vector2i, bool]) -> void:
	for node: Node in get_nodes_in_group("interactable"):
		var thing := node as Interactable
		if not _room.is_ancestor_of(thing):
			continue
		var at: Vector3 = thing.global_position
		var best: float = 1e6
		for i: int in range(-20, 21):
			for j: int in range(-20, 21):
				var cell := Vector2i(roundi(at.x / STEP) + i, roundi(at.z / STEP) + j)
				if stands.has(cell):
					best = minf(best, at.distance_to(Vector3(cell.x * STEP, _room.floor_at(Vector3(cell.x * STEP, 0, cell.y * STEP)) + 1.62, cell.y * STEP)))
		_check("%s can be reached" % thing.name, best < thing.reach + 0.35, "%.2f m, reach %.2f" % [best, thing.reach])


func _nearest(stands: Dictionary[Vector2i, bool], to: Vector2) -> float:
	var best: float = 1e6
	var middle := Vector2i(roundi(to.x / STEP), roundi(to.y / STEP))
	for i: int in range(-12, 13):
		for j: int in range(-12, 13):
			if stands.has(middle + Vector2i(i, j)):
				best = minf(best, (Vector2(middle + Vector2i(i, j)) * STEP).distance_to(to))
	return best


func _near(stands: Dictionary[Vector2i, bool], what: String, to: Vector2, within: float) -> void:
	var near: float = _nearest(stands, to)
	_check("one can walk to %s" % what, near < within, "nearest %.2f m" % near)


func _check(what: String, good: bool, more: String) -> void:
	if not good:
		_failed += 1
	if not good or OS.get_cmdline_user_args().has("all"):
		print(("ok      " if good else "FAILED  ") + what + ("" if more == "" else "   (" + more + ")"))
