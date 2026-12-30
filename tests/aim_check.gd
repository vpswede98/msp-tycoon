extends Node
## Does what the yellow tags point at answer where it is SEEN, and not only where the code has put its middle?
##
## Runs beside any of the tests that play the game: set AIM_CHECK=1 before one of the walks. Every time the step
## points at something new, points are sown over the visible surface of that thing, as seen from places where
## somebody can stand near it. Each point is looked at, and the game says what would be clicked there. At least
## four out of five have to be the thing itself.
##
## The tags are left out: a click on the tag is something else than a click on the thing.

const POINTS := 60
## An empty place where something is to stand. There is nothing to see there but the tag, and the tag answers.
const PLACES: Array[String] = ["put", "beside"]
const ENOUGH := 0.8
const EYES := 1.62
const RADII: Array[float] = [0.45, 0.7, 1.0, 1.35, 1.7]
const TURNS := 12
## Somebody who goes to the car clicks it from the yard, and nearer than this there is only car.
const ROUND_THE_CAR: Array[float] = [1.35, 1.7, 2.2, 2.8, 3.4, 4.0]
const STEP := 0.15           ## how close the places are that are tried, metres

var play_test: Object                      ## the test that plays, for its check()
var game: Node
var found: Dictionary[String, String] = {}
var _wait: float = 0.0
var _tries: Dictionary[String, int] = {}   ## things that were pointed at, but not to be seen yet
var _rng := RandomNumberGenerator.new()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(game) or not game.is_inside_tree():
		return
	_wait = 0.3
	if int(game.get("_mode")) != GarageGame.Mode.WALK or game.get("_open_sheet") != null or bool(game.get("_day_busy")):
		return
	var places := game.get("_places") as Places
	if places == null or places.is_garage() or places.play() == null:
		return
	for mark: Dictionary in (game.get("_steps") as StepView).marks_now():
		if not mark.has("targets"):
			continue
		var held: String = "with a cable" if game.get("_held") != null else ""
		var key: String = "%s/%s: %s %s %s" % [places.at, game.get("_guide_step"), mark["kind"], ",".join(PackedStringArray(mark["targets"])).left(60), held]
		if (mark["kind"] in PLACES) or int(_tries.get(key, 0)) > 9:
			continue
		if not found.has(key):
			_try(key, mark, places)
			return


func _try(key: String, mark: Dictionary, places: Places) -> void:
	var items: Array[Interactable] = []
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == str(mark["kind"]) and (mark["targets"] as Array).has(item.target) and item.enabled and item.is_visible_in_tree():
			items.append(item)
	if items.is_empty():
		_tries[key] = int(_tries.get(key, 0)) + 1
		if _tries[key] < 4:
			return
		found[key] = "nothing there to click"
		play_test.call("check", "AIM " + key, false, "nothing there to click")
		return
	_rng.seed = 5
	var player := game.get("_player") as Player
	var camera: Camera3D = player.camera()
	var was: Transform3D = camera.global_transform
	var worst: float = 2.0
	var told: String = ""
	var why: String = ""
	for item: Interactable in items.slice(0, 3):
		var own: PackedVector3Array = _faces(_what_is_seen_of(item, places))
		if own.is_empty():
			why = "no picture found for %s" % item.get_path()
			continue
		var wall: TriangleMesh = _all_round(item, places)
		var sown: PackedVector3Array = _sow(own)
		var best: Array[Array] = []        # [eye, seen points], the most first
		for eye: Vector3 in _where_to_stand(item, player, places):
			var shown := PackedVector3Array()
			for point: Vector3 in sown:
				# What is out of reach only says so, wherever it is.
				if eye.distance_to(point) < item.reach - 0.05 and _is_seen(wall, eye, point):
					shown.append(point)
			if shown.size() >= 6:
				best.append([eye, shown])
		best.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as PackedVector3Array).size() > (b[1] as PackedVector3Array).size())
		if best.is_empty():
			why = "not seen from anywhere: %s" % item.get_path()
			continue
		# From where most of it is seen, and from the nearest and the farthest place where half as much is.
		var most: int = (best[0][1] as PackedVector3Array).size()
		var good: Array[Array] = best.filter(func(one: Array) -> bool: return (one[1] as PackedVector3Array).size() * 2 >= most)
		good.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_to(item.global_position) < (b[0] as Vector3).distance_to(item.global_position))
		for one: Array in [best[0], good[0], good[-1]]:
			var hit: int = 0
			var instead: Dictionary[String, int] = {}
			for point: Vector3 in one[1]:
				camera.global_transform = Transform3D(Basis.looking_at(point - (one[0] as Vector3)), one[0])
				var got := game.call("_look_target") as Interactable
				# The sockets of a switch are a part of what is seen of it, and say what they are themselves.
				var is_part: bool = got != null and got.kind == "port" and mark["kind"] in ["look", "router5"] and (mark["targets"] as Array).has(got.target.get_slice("/", 0))
				if is_part or got != null and got.kind == str(mark["kind"]) and (mark["targets"] as Array).has(got.target):
					hit += 1
				else:
					var name_of: String = "nothing" if got == null else got.kind + " " + got.target
					instead[name_of] = int(instead.get(name_of, 0)) + 1
			var part: float = float(hit) / float((one[1] as PackedVector3Array).size())
			if part < worst:
				worst = part
				told = "%d of %d from %s, else %s" % [hit, (one[1] as PackedVector3Array).size(), (one[0] as Vector3).snappedf(0.01), instead]
		_ask_the_neighbours(key, item, mark, best[0][0], wall, camera, places)
	camera.global_transform = was
	if worst > 1.0:
		_tries[key] = int(_tries.get(key, 0)) + 1
		_wait = 1.0
		if _tries[key] == 9:
			print("AIM  ??  %s  %s" % [key, why])
		return
	found[key] = told
	print("AIM %3d%% %s  %s" % [int(worst * 100.0), key, told])
	play_test.call("check", "AIM " + key, worst >= ENOUGH, told)


## A generous area must not take the click from what lies beside it: at most one in five of the points seen of a
## neighbour may be answered by the thing itself.
func _ask_the_neighbours(key: String, item: Interactable, mark: Dictionary, eye: Vector3, wall: TriangleMesh, camera: Camera3D, places: Places) -> void:
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var other := node as Interactable
		if other == item or not other.enabled or not other.is_visible_in_tree() or other.kind in ["put", "beside", "leave", "door"] \
				or other.kind == item.kind and (mark["targets"] as Array).has(other.target) \
				or other.target.get_slice("/", 0) == item.target.get_slice("/", 0) or other.global_position.distance_to(item.global_position) > 1.3:
			continue
		var name_of: String = other.kind + " " + other.target
		if found.has(key + " > " + name_of):
			continue
		var faces: PackedVector3Array = _faces(_what_is_seen_of(other, places))
		if faces.is_empty():
			continue
		var seen: int = 0
		var own: int = 0
		var taken: int = 0
		for point: Vector3 in _sow(faces):
			if eye.distance_to(point) > other.reach - 0.05 or not _is_seen(wall, eye, point):
				continue
			seen += 1
			camera.global_transform = Transform3D(Basis.looking_at(point - eye), eye)
			var got := game.call("_look_target") as Interactable
			own += 1 if got == other else 0
			taken += 1 if got == item else 0
		if seen < 6:
			continue
		found[key + " > " + name_of] = "%d of %d taken" % [taken, seen]
		print("BESIDE %3d%% taken, %3d%% its own  %s > %s" % [taken * 100 / seen, own * 100 / seen, key, name_of])
		play_test.call("check", "BESIDE %s > %s" % [key, name_of], taken * 5 <= seen, "%d of %d taken" % [taken, seen])


## What somebody takes for the thing: what the game says it is, the person, the device, or the model it was put on.
func _what_is_seen_of(item: Interactable, places: Places) -> Array:
	if item.has_meta("seen"):
		return (item.get_meta("seen") as Array).filter(func(node: Variant) -> bool: return is_instance_valid(node))
	var play: PlacePlay = places.play()
	match item.kind:
		"port":
			return [item]
		"person":
			return [play.people[item.target]]
		"pc":
			return [(game.get("_monitors") as Dictionary)[item.target]]
		"loose":
			var cable: Object = play.call("_picture_of", item.target.get_slice("/", 0), item.target.get_slice("/", 1))
			return cable.get("_plugs") if cable != null else []
		"leave":
			var door: Node = play.room.find_child("Door*", true, false)
			for node: Node in play.room.find_children("*", "MeshInstance3D", true, false):
				var there: AABB = (node as MeshInstance3D).global_transform * (node as MeshInstance3D).get_aabb()
				if there.size.length() < 3.0 and there.size.y > 1.6 and there.grow(0.1).has_point(item.global_position):
					door = node
			# In the yard it is the car, which is a model of its own.
			if places.at == "mill":
				door = play.room.find_child("Car", true, false)
			return [door] if door != null else [item]
	var devices: Dictionary = game.get("_devices")
	if devices.has(item.target):
		return [devices[item.target]]
	var node: Node = item.get_parent()
	while node != null and node != play.room:
		var faces: PackedVector3Array = _faces([node])
		if not faces.is_empty():
			var box := AABB(faces[0], Vector3.ZERO)
			for point: Vector3 in faces:
				box = box.expand(point)
			return [node] if box.size.length() < 3.2 and box.grow(0.3).has_point(item.global_position) else []
		node = node.get_parent()
	return []


## What is not glass, or all of it when it is made of nothing else, like the plug of a cable.
func _faces(nodes: Array) -> PackedVector3Array:
	var solid: PackedVector3Array = _faces_of(nodes, false)
	return solid if not solid.is_empty() else _faces_of(nodes, true)


func _faces_of(nodes: Array, glass: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	for top: Node in nodes:
		if top is Interactable:
			# A socket: what is inside the tape round it.
			var at: Transform3D = (top as Node3D).global_transform
			var w: float = 0.0055
			var h: float = 0.0050
			out.append_array(at * PackedVector3Array([Vector3(-w, -h, 0.002), Vector3(w, -h, 0.002), Vector3(w, h, 0.002), Vector3(-w, -h, 0.002), Vector3(w, h, 0.002), Vector3(-w, h, 0.002)]))
			continue
		for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh != null and mesh.mesh != null and mesh.is_visible_in_tree() and (glass or not _is_clear(mesh)):
				out.append_array(mesh.global_transform * mesh.mesh.get_faces())
	return out


## Glass, dust and light are seen through.
func _is_clear(mesh: MeshInstance3D) -> bool:
	var material: BaseMaterial3D = mesh.get_active_material(0) as BaseMaterial3D if mesh.mesh.get_surface_count() > 0 else null
	return material != null and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED


func _all_round(item: Interactable, places: Places) -> TriangleMesh:
	var faces := PackedVector3Array()
	var near: AABB = AABB(item.global_position, Vector3.ZERO).grow(2.6)
	for top: Node in [places.play().room, places.cable_home()]:
		for node: Node in top.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh != null and mesh.is_visible_in_tree() and not _is_clear(mesh) and near.intersects(mesh.global_transform * mesh.get_aabb()):
				faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	var out := TriangleMesh.new()
	out.create_from_faces(faces)
	return out


## Points spread over the surface, more where there is more of it.
func _sow(faces: PackedVector3Array) -> PackedVector3Array:
	var sums := PackedFloat32Array()
	var total: float = 0.0
	for i: int in range(0, faces.size() - 2, 3):
		total += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length()
		sums.append(total)
	var out := PackedVector3Array()
	for k: int in POINTS * 4:
		var i: int = mini(sums.bsearch(_rng.randf() * total), sums.size() - 1) * 3
		var a: float = sqrt(_rng.randf())
		var b: float = _rng.randf()
		out.append(faces[i] * (1.0 - a) + faces[i + 1] * a * (1.0 - b) + faces[i + 2] * a * b)
	return out


func _is_seen(wall: TriangleMesh, eye: Vector3, point: Vector3) -> bool:
	var hit: Dictionary = wall.intersect_segment(eye, eye + (point - eye) * 0.995)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(point) < 0.012


## Round it, where there is room for a body.
func _where_to_stand(item: Interactable, player: Player, places: Places) -> PackedVector3Array:
	var shape: CollisionShape3D = player.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.exclude = [player.get_rid()]
	ask.collision_mask = player.collision_mask
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var room: Node = places.play().room
	var out := PackedVector3Array()
	var in_here: Dictionary[Vector2i, bool] = {}
	if places.at != "mill":
		in_here = _floor_round(player, ask, space)
	for away: float in ROUND_THE_CAR if item.kind == "leave" and places.at == "mill" else RADII:
		for k: int in TURNS:
			var at: Vector3 = item.global_position + Vector3(away, 0, 0).rotated(Vector3.UP, TAU * k / TURNS)
			at.y = 0.0
			if places.at != "mill" and not in_here.has(Vector2i(roundi(at.x / STEP), roundi(at.z / STEP))):
				continue
			if room.has_method("floor_at"):
				at.y = float(room.call("floor_at", at))
			ask.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, shape.global_position.y - player.global_position.y + 0.03, 0))
			if space.intersect_shape(ask, 1).is_empty():
				out.append(at + Vector3(0, EYES, 0))
	return out


## Where somebody can walk to from here without opening anything.
func _floor_round(player: Player, ask: PhysicsShapeQueryParameters3D, space: PhysicsDirectSpaceState3D) -> Dictionary[Vector2i, bool]:
	var lift: float = player.find_children("*", "CollisionShape3D", true, false)[0].global_position.y - player.global_position.y + 0.03
	var start := Vector2i(roundi(player.global_position.x / STEP), roundi(player.global_position.z / STEP))
	var out: Dictionary[Vector2i, bool] = {start: true}
	var next: Array[Vector2i] = [start]
	while not next.is_empty() and out.size() < 1500:
		var cell: Vector2i = next.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to: Vector2i = cell + way
			if out.has(to):
				continue
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(to.x * STEP, lift, to.y * STEP))
			if space.intersect_shape(ask, 1).is_empty():
				out[to] = true
				next.append(to)
	return out
