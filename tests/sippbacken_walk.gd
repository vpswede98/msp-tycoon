extends SceneTree
## Can a body walk to every room of Sippbacken, does nobody stand in a piece of furniture, and can everything that is measured, read or
## clicked there be pointed at from somewhere one can stand? And is every room there that one sees into, with the doors open and shut?
## No game and no window.
##   godot --headless --audio-driver Dummy --path . --script res://tests/sippbacken_walk.gd

const STEP := 0.10
const RADIUS := 0.24
const SLIM := 0.15       ## somebody who only stands there
const TALL := 1.70
const BACK := 0.4        ## how much further an arm gets over a computer, as in garage_game.gd
const SIGHT := 1 << 20   ## the layer of the walls alone
const EYES: Array[float] = [1.62, 0.95]
## A place on the floor of each room that somebody has to be able to walk to.
const ROOMS: Dictionary[String, Vector2] = {
	"the hall": Vector2(0.4, 4.4), "the corridor's end": Vector2(-0.3, -12.8), "the office": Vector2(2.05, 1.35), "the lift room": Vector2(2.0, -1.40), "the stair hall": Vector2(3.9, 2.7),
	"the kitchen": Vector2(-1.7, 1.5), "the day room": Vector2(-2.1, 5.2), "the far side of the day room": Vector2(-6.2, 6.6), "Elsa's room": Vector2(2.2, -3.6),
}
## Where there is floor for somebody to stand on, the doorways with it.
const INSIDE: Array[Rect2] = [Rect2(-1.3, -14.0, 2.6, 14.0), Rect2(-1.3, 0.0, 4.7, 6.6), Rect2(1.0, -2.4, 2.3, 2.3), Rect2(3.2, 0.0, 2.8, 3.7), Rect2(-5.2, 0.0, 4.2, 3.1), Rect2(-7.2, 3.0, 6.2, 5.1), Rect2(1.0, -5.3, 4.2, 3.0)]
## Where each room lies that the room script leaves out when nobody sees it: from x, to x, from z, to z.
const LIES: Dictionary[String, Array] = {
	"kitchen": [-5.0, -1.4, 0.3, 2.8], "office": [1.4, 3.0, 0.25, 1.85], "lift_room": [1.4, 3.0, -2.1, -0.45], "day": [-7.0, -1.4, 3.3, 6.3], "stairs": [3.5, 5.0, 0.3, 3.4], "room": [1.5, 5.0, -4.9, -2.6],
}

var _space: PhysicsDirectSpaceState3D
var _room: SippbackenRoom
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_room = (load("res://game/places/sippbacken.tscn") as PackedScene).instantiate() as SippbackenRoom
	root.add_child(_room)
	for door: String in SippbackenRoom.DOOR_OPEN:
		_room.set_door(door, door != "entrance", true)      # out of that one is out of the place
	for i: int in 4:
		await physics_frame
	_space = _room.get_world_3d().direct_space_state
	var start: Vector3 = (_room.get_node("Start") as Node3D).global_position
	var stands: Array[Vector2] = _on_foot(Vector2(start.x, start.z))
	print("        %d places to stand, %.0f m2" % [stands.size(), stands.size() * STEP * STEP])
	_check("the start is free", not stands.is_empty(), str(start))
	var out: Array[Vector2] = stands.filter(func(at: Vector2) -> bool: return not INSIDE.any(func(room: Rect2) -> bool: return room.has_point(at)))
	_check("nobody gets into a wall or a shaft", out.is_empty(), "%d places, such as %s" % [out.size(), str(out.slice(0, 4))])
	for name_of: String in ROOMS:
		var near: float = _nearest(stands, ROOMS[name_of])
		_check("one can walk to %s" % name_of, near < 0.25, "nearest %.2f m" % near)
	for place: Node in _room.get_node("Places").get_children():
		if not str(place.name).begins_with("Stand") and str(place.name) != "PlayerStart":
			continue
		var at: Vector3 = (place as Node3D).global_position
		_check("%s is on free floor" % place.name, _is_free(Vector2(at.x, at.z), RADIUS if place.name == &"PlayerStart" else SLIM), "%.2v in %s" % [at, _what(Vector2(at.x, at.z))])
	_reach(stands)
	await _all_there(stands, "open")
	for door: String in SippbackenRoom.DOOR_OPEN:
		_room.set_door(door, false, true)
	await _all_there(stands, "shut")
	print("SIPPBACKEN_WALK failed=%d" % _failed)
	quit(1 if _failed > 0 else 0)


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


## Wherever somebody stands, no room may be left out that they see into, least of all the one they are in.
func _all_there(stands: Array[Vector2], doors: String) -> void:
	var only_walls: StaticBody3D = _only_walls()
	for i: int in 3:
		await physics_frame
	var gone: Dictionary[String, PackedStringArray] = {}
	for at: Vector2 in stands:
		if posmod(roundi(at.x / STEP), 3) != 0 or posmod(roundi(at.y / STEP), 3) != 0:
			continue
		var eye := Vector3(at.x, EYES[0], at.y)
		_room._see(eye)
		for which: String in LIES:
			if not _room._shown[which] and _sees_into(eye, LIES[which]):
				if not gone.has(which):
					gone[which] = PackedStringArray()
				gone[which].append("%.1v" % at)
	only_walls.free()
	var said: PackedStringArray = []
	for which: String in gone:
		var every: int = maxi(gone[which].size() / 16, 1)
		var some: PackedStringArray = []
		for i: int in range(0, gone[which].size(), every):
			some.append(gone[which][i])
		said.append("%s is not there from %d places, such as %s" % [which, gone[which].size(), " ".join(some)])
	_check("no room is missing with the doors %s" % doors, gone.is_empty(), "\n          " + "\n          ".join(said))


## The walls and the doors once more, on a layer of their own, so that furniture is looked past.
func _only_walls() -> StaticBody3D:
	var walls: PackedStringArray = PackedStringArray(_room.get_meta("walls", []))
	var body := StaticBody3D.new()
	body.collision_layer = SIGHT
	for part: Node in _room.get_node("Solid").get_children():
		if part is CollisionShape3D and walls.has(str(part.name)):
			var copy := CollisionShape3D.new()
			copy.shape = (part as CollisionShape3D).shape
			copy.transform = (part as CollisionShape3D).global_transform
			if str(part.name).begins_with("Door_"):         # the frame covers the gap round a leaf
				copy.shape = copy.shape.duplicate() as Shape3D
				(copy.shape as BoxShape3D).size += Vector3(0.06, 0.06, 0)
			body.add_child(copy)
	root.add_child(body)
	return body


func _sees_into(eye: Vector3, lies: Array) -> bool:
	for x: int in 4:
		for z: int in 4:
			for high: float in [0.3, 1.2, 2.0]:
				var to := Vector3(lerpf(lies[0], lies[1], x / 3.0), high, lerpf(lies[2], lies[3], z / 3.0))
				if _space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, SIGHT)).is_empty():
					return true
	return false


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
