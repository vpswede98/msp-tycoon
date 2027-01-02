extends SceneTree
## The packing room at Barometerboden: can a body walk to every place somebody works at, with the computer there and when it is gone, and can
## everything that is read or clicked be pointed at? Do the clocks strike what they should, do the barometers agree, and are never more than six
## clocks heard one by one? No game and no window.
##   godot --headless --audio-driver Dummy --path . --script res://tests/barometerboden_walk.gd

const STEP := 0.10
const RADIUS := 0.24
const SLIM := 0.15       ## somebody who only stands there
const TALL := 1.70
const BACK := 0.4        ## how much further an arm gets over a computer, as in garage_game.gd
const EYES: Array[float] = [1.62, 0.95]
const ROOMS: Dictionary[String, Vector2] = {
	"the yard": Vector2(0.62, 4.6), "the middle of the room": Vector2(0.6, 0.2), "his side of the table": Vector2(-0.25, -1.2), "the end of the table": Vector2(-0.25, -2.0), "the window": Vector2(-1.85, -0.5),
	"the coffee": Vector2(-1.7, 1.55), "the parcels": Vector2(-0.4, 1.55), "the shelves": Vector2(1.6, -1.2), "the curtain": Vector2(1.35, -2.2),
}
const INSIDE: Array[Rect2] = [Rect2(-2.4, -2.6, 4.8, 4.9), Rect2(0.15, 2.2, 1.0, 0.75), Rect2(-0.5, 2.8, 2.3, 2.7)]

var _space: PhysicsDirectSpaceState3D
var _room: BarometerbodenRoom
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_room = (load("res://game/places/barometerboden.tscn") as PackedScene).instantiate() as BarometerbodenRoom
	root.add_child(_room)
	_room.set_door("yard", true, true)
	for state: String in ["as it is", "the computer gone", "the tall clock in place"]:
		if state != "as it is":
			_room.set_computer(false)
			_room.set_leaf(false, true)
		if state == "the tall clock in place":
			_room.set_tall_clock("in_place")
		for i: int in 4:
			await physics_frame
		_space = _room.get_world_3d().direct_space_state
		await _walk(state)
	_shut_door_is_shut()
	await _clocks()
	_glasses()
	await _sounds()
	print("BAROMETERBODEN_WALK failed=%d" % _failed)
	quit(1 if _failed > 0 else 0)


func _walk(state: String) -> void:
	print("--- ", state)
	var start: Vector3 = (_room.get_node("Start") as Node3D).global_position
	var stands: Array[Vector2] = _on_foot(Vector2(start.x, start.z))
	print("        %d places to stand, %.1f m2" % [stands.size(), stands.size() * STEP * STEP])
	_check("the start is free", not stands.is_empty(), str(start))
	var out: Array[Vector2] = stands.filter(func(at: Vector2) -> bool: return not INSIDE.any(func(room: Rect2) -> bool: return room.has_point(at)))
	_check("nobody gets into a wall", out.is_empty(), "%d places, such as %s" % [out.size(), str(out.slice(0, 4))])
	for name_of: String in ROOMS:
		var near: float = _nearest(stands, ROOMS[name_of])
		_check("one can walk to %s" % name_of, near < 0.25, "nearest %.2f m" % near)
	for place: Node in _room.get_node("Places").get_children():
		if not str(place.name).begins_with("Stand") and not str(place.name).begins_with("Player"):
			continue
		var at: Vector3 = (place as Node3D).global_position
		_check("%s is on free floor" % place.name, _is_free(Vector2(at.x, at.z), RADIUS if str(place.name).begins_with("Player") else SLIM), "%.2v in %s" % [at, _what(Vector2(at.x, at.z))])
	_reach(stands)


func _shut_door_is_shut() -> void:
	_room.set_door("yard", false, true)
	_check("a shut door is not open", not _room.is_door_open("yard"), "")


## A whole hour in a few seconds: each clock that strikes does so once, and as many times as it is o'clock.
func _clocks() -> void:
	var told: Array = _room.clocks()
	_check("thirty-one clocks", told.size() == 31, str(told.size()))
	var kinds: Dictionary[String, bool] = {}
	var wrongs: Dictionary[float, bool] = {}
	for clock: Dictionary in told:
		kinds[clock["kind"]] = true
		wrongs[clock["wrong"]] = true
		_check("%s has hands" % clock["id"], clock["hour"] != null and clock["minute"] != null, "")
		_check("%s swings if it has a pendulum" % clock["id"], clock["pendulum"] == null or BarometerbodenRoom.SWING.has(clock["kind"]), "")
	_check("ten kinds", kinds.size() == 10, str(kinds.keys()))
	_check("hardly two of them agree", wrongs.size() >= 29, str(wrongs.size()))
	var fell: Dictionary[String, int] = {}
	var said: Dictionary[String, int] = {}
	var changes: Array[bool] = []
	_room.struck.connect(func(id: String, _kind: String, count: int) -> void: said[id] = int(said.get(id, 0)) + count)
	_room.stroke_fell.connect(func(clock: Dictionary) -> void: fell[clock["id"]] = int(fell.get(clock["id"], 0)) + 1)
	_room.striking_changed.connect(func(any: bool) -> void: changes.append(any))
	_room.set_clock(12, 55)
	_check("nothing strikes because the time is set", not _room.is_striking() and said.is_empty(), str(said))
	_room.rate = 240.0
	var until: int = Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < until and (_room.seconds < 13.0 * 3600.0 + 600.0 or _room.is_striking()):
		await process_frame
	_room.rate = 1.0
	var should: int = told.filter(func(clock: Dictionary) -> bool: return clock["strikes"]).size()
	_check("every clock that strikes has struck one", said.size() == should and said.values().all(func(n: int) -> bool: return n == 1), "%d of %d: %s" % [said.size(), should, str(said)])
	_check("as many strokes fall as are told", fell == said, str(fell))
	_check("they begin, and they are done", not changes.is_empty() and changes[0] and not changes[-1] and not _room.is_striking(), str(changes))


func _glasses() -> void:
	var turns: Array[float] = []
	for glass: Node in _room.get_node("Barometers").get_children():
		var needle := glass.find_child("Needle", true, false) as Node3D
		_check("%s has a needle" % glass.name, needle != null, "")
		if needle != null and not glass.name.begins_with("Hygro"):
			turns.append(needle.rotation.z)
	_check("eight barometers agree", turns.size() == 8 and turns.max() - turns.min() < 0.08, str(turns))


## Along the wall and back: six are heard at the most, and they are the nearest.
func _sounds() -> void:
	var bank := SoundBank.new()
	root.add_child(bank)
	var ears := Camera3D.new()
	root.add_child(ears)
	ears.make_current()
	var mix := ClockWallMix.new()
	_room.add_child(mix)
	mix.setup(_room, bank)
	var most: int = 0
	var heard: Dictionary[String, bool] = {}
	for spot: Vector3 in [Vector3(-0.4, 1.6, -1.2), Vector3(-1.8, 1.6, 0.8), Vector3(0.6, 1.6, 1.4), Vector3(1.4, 1.6, -1.8)]:
		ears.global_position = spot
		await create_timer(0.9).timeout
		most = maxi(most, mix.heard().size())
		for id: String in mix.heard():
			heard[id] = true
	_check("never more than six one by one", most == ClockWallMix.VOICES, str(most))
	_check("others are heard further on", heard.size() >= 14, str(heard.size()))
	_room.print_sheet()
	_room.set_door("yard", true)
	await create_timer(3.2).timeout
	var paper := _room.get_node("Table/Printer").find_child("Paper", true, false) as Node3D
	_check("the sheet lies in the printer", paper.visible, "")
	mix.set_here(false)
	await create_timer(0.4).timeout
	_check("nothing is heard when nobody is there", mix.heard().is_empty(), str(mix.heard()))


func _reach(stands: Array[Vector2]) -> void:
	var all: Array[Interactable] = []
	for node: Node in get_nodes_in_group("interactable"):
		if _room.is_ancestor_of(node) and (node as Interactable).is_visible_in_tree():
			all.append(node as Interactable)
	var walls: PackedStringArray = PackedStringArray(_room.get_meta("walls", []))
	var solid: CollisionObject3D = _room.get_node("Solid") as CollisionObject3D
	var never: PackedStringArray = []
	for item: Interactable in all:
		var middle: Vector3 = item.global_position
		var got: String = ""
		var instead: Dictionary[String, int] = {}
		for eye: float in EYES:
			for at: Vector2 in stands:
				var from := Vector3(at.x, eye, at.y)
				if got != "" or from.distance_to(middle) > item.reach or from.distance_to(middle) < 0.30 or absf(from.direction_to(middle).y) > 0.98 or _is_hidden(from, middle, walls, solid):
					continue
				var first: Interactable = _first(all, from, from.direction_to(middle))
				if first == item:
					got = "standing" if eye > 1.2 else "crouching"
				elif first != null:
					instead[str(first.name)] = int(instead.get(str(first.name), 0)) + 1
		# The sockets on the back of a computer are felt for: the game reaches over it for those.
		if got == "" and item.kind == "port" and _over_the_back(item, stands):
			continue
		if got == "":
			never.append("%s at %.2v%s" % [_room.get_path_to(item), middle, "" if instead.is_empty() else ", behind %s" % ", ".join(instead.keys())])
	_check("everything can be pointed at: %d things" % all.size(), never.is_empty(), "\n          " + "\n          ".join(never))


func _over_the_back(item: Interactable, stands: Array[Vector2]) -> bool:
	for at: Vector2 in stands:
		for eye: float in EYES:
			var from := Vector3(at.x, eye, at.y)
			if from.distance_to(item.global_position) < item.reach + BACK and item.pick_score(from, from.direction_to(item.global_position), BACK, 0.0, true) >= 0.0:
				return true
	return false


func _first(all: Array[Interactable], from: Vector3, way: Vector3) -> Interactable:
	var best: Interactable = null
	var least: float = INF
	for item: Interactable in all:
		if item.global_position.distance_squared_to(from) > 16.0:
			continue
		var score: float = item.pick_score(from, way)
		if score >= 0.0 and score < least:
			least = score
			best = item
	return best


## Whether a wall or a door is between them. What is on the wall itself is in front of it.
func _is_hidden(from: Vector3, to: Vector3, walls: PackedStringArray, solid: CollisionObject3D) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(from, to - from.direction_to(to) * 0.10)
	var hit: Dictionary = _space.intersect_ray(ask)
	return not hit.is_empty() and hit["collider"] == solid and walls.has(str((solid.shape_owner_get_owner(solid.shape_find_owner(int(hit["shape"]))) as Node).name))


func _query(at: Vector2, radius: float = RADIUS) -> PhysicsShapeQueryParameters3D:
	var body := CapsuleShape3D.new()
	body.radius = radius
	body.height = TALL
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = body
	ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, TALL * 0.5 + 0.03, at.y))
	return ask


func _is_free(at: Vector2, radius: float = RADIUS) -> bool:
	return _space.intersect_shape(_query(at, radius), 1).is_empty()


func _what(at: Vector2) -> String:
	var names: PackedStringArray = []
	for hit: Dictionary in _space.intersect_shape(_query(at), 6):
		var solid := hit["collider"] as CollisionObject3D
		names.append(str((solid.shape_owner_get_owner(solid.shape_find_owner(int(hit["shape"]))) as Node).name))
	return ", ".join(names)


func _nearest(stands: Array[Vector2], to: Vector2) -> float:
	var least: float = INF
	for at: Vector2 in stands:
		least = minf(least, at.distance_to(to))
	return least


## Every place on a grid that a body gets to from there.
func _on_foot(from: Vector2) -> Array[Vector2]:
	var seen: Dictionary[Vector2i, bool] = {}
	var out: Array[Vector2] = []
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	while not todo.is_empty() and out.size() < 12000:
		var cell: Vector2i = todo.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		var at: Vector2 = from + Vector2(cell) * STEP
		if not _is_free(at):
			continue
		out.append(at)
		for next: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(cell + next)
	return out


func _check(what: String, good: bool, more: String) -> void:
	print("%s  %s%s" % ["ok  " if good else "FAIL", what, "" if good else ": " + more])
	if not good:
		_failed += 1
