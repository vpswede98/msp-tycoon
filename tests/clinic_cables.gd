extends "res://tests/walk_clinic.gd"
## Everything at the dentist's that can be pulled out by mouse can be put back by mouse, from both ends,
## and nothing is used through a wall or a shut door.
##
##   godot --headless --path . --script res://tests/clinic_cables.gd -- <folder> 1920x1080 cables <save made at the clinic>
##
## Only places a person can walk to are stood on, and everything is done with real clicks.

const CELL := 0.2
## The openings between the rooms, by hand from the drawing and not from the game:
## [axis of the wall, where it is, from, to, how high, the door in it].
const OPENINGS: Array[Array] = [
	["z", -0.05, 0.80, 2.00, 2.5, ""], ["x", 0.75, -1.87, -1.03, 2.08, "treatment"], ["z", -2.45, 1.05, 1.75, 2.0, "cupboard"],
]

var _floor: Array[Vector2] = []
var _stands: Dictionary[String, Array] = {}   ## port -> [where to stand, crouching, the thing to look at]


func _run() -> void:
	OutWork.forced = 1
	await wait(0.2)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var host := GameHost.new(7)
	check("the save loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[3])) as Dictionary)))
	# A save from before the wireless box was wired to the wall gets the two cables it lacks.
	for pair: Array in [["k_switch/10", "k_panel/c4"], ["k_panel/r4", "k_air/wan"]]:
		host.submit(ConnectCableCommand.new(pair[0], pair[1]))
	SaveFile.write(host.to_save(), SAVE)
	await start_game()
	await until(func() -> bool: return places().at == "clinic" and play() != null, 15.0)
	await wait(1.5)
	player = game.get_node("Player") as Player
	for open: bool in [false, true]:
		for which: String in ["treatment", "cupboard"]:
			play().room.call("set_door", which, open, true)
		await wait(0.4)
		await _through_walls(open)
	await _find_stands()
	await _pull_and_put_back()
	print("CLINIC_CABLES passed=%d failed=%d" % [passed, failed])
	await stop_game()
	clean_up()
	quit(1 if failed > 0 else 0)


func _items() -> Array[Interactable]:
	var out: Array[Interactable] = []
	for node: Node in get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.is_visible_in_tree() and play().room.is_ancestor_of(item):
			out.append(item)
	return out


## Every place on a grid a body can get to from the front door.
func _on_foot() -> Array[Vector2]:
	var shape: CollisionShape3D = player.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.exclude = [player.get_rid()]
	ask.collision_mask = player.collision_mask
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var high: float = shape.global_position.y - player.global_position.y + 0.03
	var seen: Dictionary[Vector2i, bool] = {}
	var out: Array[Vector2] = []
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	while not todo.is_empty() and out.size() < 1200:
		var cell: Vector2i = todo.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		var at: Vector2 = Vector2(1.45, 2.6) + Vector2(cell) * CELL
		ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, high, at.y))
		if not space.intersect_shape(ask, 1).is_empty():
			continue
		out.append(at)
		for next: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(cell + next)
	return out


## Does the straight line from an eye to a thing go through a wall, or through a door that is shut?
func _is_blocked(eye: Vector3, thing: Vector3, item: Interactable, open: bool) -> bool:
	for hole: Array in OPENINGS:
		var axis: int = 2 if hole[0] == "z" else 0
		var wall: float = hole[1]
		# What hangs on the wall or in the frame itself belongs to both sides.
		if (eye[axis] - wall) * (thing[axis] - wall) >= 0.0 or absf(thing[axis] - wall) < 0.09:
			continue
		var at: Vector3 = eye.lerp(thing, (wall - eye[axis]) / (thing[axis] - eye[axis]))
		var along: float = at.x if axis == 2 else at.z
		# The wall between the reception and the treatment room is only as long as the building.
		if axis == 0 and at.z > 0.0:
			continue
		if axis == 2 and wall < -1.0 and at.x < 0.80:
			continue
		# A hand's breadth at the edges is left to the frames.
		if along < float(hole[2]) - 0.05 or along > float(hole[3]) + 0.05 or at.y > float(hole[4]) + 0.05:
			return true
		if not open and hole[5] != "" and not (item.kind == "door" and item.target == hole[5]):
			return true
	return false


func _through_walls(open: bool) -> void:
	_floor = _on_foot() if open else _floor
	if not open:
		# The rooms behind the doors are stood in as well: somebody may shut them from inside.
		for which: String in ["treatment", "cupboard"]:
			play().room.call("set_door", which, true, true)
		await wait(0.3)
		_floor = _on_foot()
		for which: String in ["treatment", "cupboard"]:
			play().room.call("set_door", which, false, true)
		await wait(0.3)
	var camera: Camera3D = player.camera()
	player.set_physics_process(false)
	var tried: int = 0
	var bad: Dictionary[String, String] = {}
	for item: Interactable in _items():
		for eye_high: float in [1.62, 0.95]:
			for at: Vector2 in _floor:
				var from := Vector3(at.x, eye_high, at.y)
				# Nobody stands where a shut door is.
				if not open and (absf(at.y + 2.45) < 0.25 or (absf(at.x - 0.75) < 0.25 and at.y < 0.0)):
					continue
				if from.distance_to(item.global_position) > item.reach + 0.6 or from.distance_to(item.global_position) < 0.3:
					continue
				# Not only its middle: the edge of a door is as good to click.
				var side: Vector3 = (item.global_position - from).cross(Vector3.UP).normalized() * item.radius * 0.8
				for off: Vector3 in [Vector3.ZERO, side, -side]:
					var to: Vector3 = item.global_position + off
					# With its middle in plain sight the look may go a little beside it.
					if not _is_blocked(from, to, item, open) or not _is_blocked(from, item.global_position, item, open):
						continue
					tried += 1
					camera.global_transform = Transform3D(Basis.looking_at(to - from), from)
					if game.call("_look_target") == item:
						bad[item.kind + " " + item.target] = "from %.2f, %.2f" % [at.x, at.y]
	player.set_physics_process(true)
	print("        doors %s: %d places, %d looks through a wall" % ["open" if open else "shut", _floor.size(), tried])
	check("nothing is used through a wall, doors " + ("open" if open else "shut"), bad.is_empty() and tried > 500, str(bad))


func _find_stands() -> void:
	var camera: Camera3D = player.camera()
	player.set_physics_process(false)
	for item: Interactable in _items():
		if item.kind != "port":
			continue
		for down: bool in [false, true]:
			var best: float = INF
			for at: Vector2 in _floor:
				var from := Vector3(at.x, 0.95 if down else 1.62, at.y)
				var far: float = from.distance_to(item.global_position)
				if far >= best or far > item.reach or far < 0.35 or _stands.has(item.target) and bool(_stands[item.target][1]) != down:
					continue
				camera.global_transform = Transform3D(Basis.looking_at(item.global_position - from), from)
				if game.call("_look_target") == item:
					best = far
					_stands[item.target] = [Vector3(at.x, 0, at.y), down, item]
	player.set_physics_process(true)
	for port: String in ["k_rec/eth0", "k_xray/eth0"]:
		print("        %s from %s" % [port, _stands.get(port, ["nowhere"])])


func _aim(port: String) -> bool:
	if not _stands.has(port):
		print("        nobody can point at ", port)
		return false
	var stand: Array = _stands[port]
	if player.is_crouching() != bool(stand[1]):
		player.toggle_crouch()
		await wait(0.7)
	await look(stand[0] as Vector3, (stand[2] as Node3D).global_position)
	var seen: Interactable = game.call("_look_target") as Interactable
	var right: bool = seen != null and seen.kind == "port" and seen.target == port
	if not right:
		print("        %s is looked at from %s, eye %s, at %s, and it is %s" % [port, stand[0], player.camera().global_position, (stand[2] as Node3D).global_position, seen.target if seen != null else "nothing"])
	return right


func _pairs() -> Array[String]:
	var out: Array[String] = []
	for cable: Dictionary in (game.get("_state") as Dictionary)["cables"]:
		var ends: Array = [str(cable["a"]), str(cable["b"])]
		ends.sort()
		if str(ends[0]).begins_with("k_") and not str(ends).contains("k_air/air"):
			out.append(" ".join(ends))
	out.sort()
	return out


func _pull_and_put_back() -> void:
	var before: Array[String] = _pairs()
	print("        ", before)
	for pair: String in before:
		var ends: PackedStringArray = pair.split(" ")
		for turn: int in 2:
			var pulled: String = ends[turn]
			var other: String = ends[1 - turn]
			if not await _aim(pulled):
				check("%s can be reached" % pulled, false)
				continue
			var said: String = prompt()
			await click_world()
			await wait(0.1)
			check("%s comes out: %s" % [pulled, said], game.get("_held") != null and not _pairs().has(pair) and said != "")
			await click_world(MOUSE_BUTTON_RIGHT)
			await wait(0.1)
			check("and is put away", game.get("_held") == null)
			# A new one, begun at the end that was not pulled the first time and at the other the second.
			var ok: bool = await _aim(other)
			var first: String = prompt()
			await click_world()
			await wait(0.1)
			ok = ok and game.get("_held") != null and await _aim(pulled)
			var second: String = prompt()
			await click_world()
			await wait(0.1)
			check("a new one from %s to %s: %s / %s" % [other, pulled, first, second], ok and _pairs() == before and first != "" and second != "", str(_pairs()))
			if _pairs() != before:
				return
	# And every socket that is free takes a cable, and gives it back.
	var used: String = " ".join(before)
	for port: String in _all_ports():
		if used.contains(port):
			continue
		var ok: bool = await _aim(port)
		var said: String = prompt()
		await click_world()
		await wait(0.05)
		ok = ok and game.get("_held") != null
		await click_world()
		await wait(0.05)
		check("%s takes a cable: %s" % [port, said], ok and game.get("_held") == null and said != "", "stand " + str(_stands.get(port, [])))


func _all_ports() -> Array[String]:
	var out: Array[String] = []
	for item: Interactable in _items():
		if item.kind == "port" and not out.has(item.target):
			out.append(item.target)
	return out
