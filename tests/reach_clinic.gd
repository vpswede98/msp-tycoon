extends "res://tests/play_through.gd"
## Can everything at the dentist's be clicked from somewhere a person can walk to?
##
##   godot --headless --path . --script res://tests/reach_clinic.gd -- <folder> 1920x1080 reach <save made at the clinic>
##
## It walks nowhere: the floor is searched for the places that can be reached on foot, and from each of them
## every thing is looked at, standing and crouching. A thing nobody can point at fails.

const STEP := 0.22
const START := Vector2(1.45, 2.6)


func _run() -> void:
	OutWork.forced = 1
	await wait(0.2)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var host := GameHost.new(7)
	check("the save loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[3])) as Dictionary)))
	SaveFile.write(host.to_save(), SAVE)
	await start_game()
	await until(func() -> bool: return str((game.get("_places") as Places).at) == "clinic", 10.0)
	check("a save made at the clinic opens at the clinic", str((game.get("_places") as Places).at) == "clinic")
	((game.get("_places") as Places).play().room as Node).call("set_door", "treatment", true)
	((game.get("_places") as Places).play().room as Node).call("set_door", "cupboard", true)
	await wait(1.5)
	var floor_at: Array[Vector2] = _on_foot()
	print("        %d places to stand" % floor_at.size())
	var camera: Camera3D = player.camera()
	player.set_physics_process(false)
	var best: Dictionary[String, String] = {}
	var all: Array[Interactable] = []
	for node: Node in get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.is_visible_in_tree() and (game.get("_places") as Places).play().room.is_ancestor_of(item):
			all.append(item)
	for item: Interactable in all:
		var name_of: String = item.kind + " " + item.target
		for eye: float in [1.62, 1.0]:
			for at: Vector2 in floor_at:
				var from := Vector3(at.x, eye, at.y)
				if best.has(name_of) or from.distance_to(item.global_position) > 2.2 or from.distance_to(item.global_position) < 0.35:
					continue
				camera.global_transform = Transform3D(Basis.looking_at(item.global_position - from), from)
				if game.call("_look_target") == item:
					best[name_of] = "%s from %.2f, %.2f" % ["standing" if eye > 1.2 else "crouching", at.x, at.y]
	for item: Interactable in all:
		var name_of: String = item.kind + " " + item.target
		check("%s: %s" % [name_of, best.get(name_of, "")], best.has(name_of), str(item.global_position))
	print("REACH_CLINIC passed=%d failed=%d" % [passed, failed])
	await stop_game()
	clean_up()
	quit(1 if failed > 0 else 0)


## Every place on a grid that a body can get to from the front door.
func _on_foot() -> Array[Vector2]:
	var shape: CollisionShape3D = player.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape.shape
	ask.exclude = [player.get_rid()]
	ask.collision_mask = player.collision_mask
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var seen: Dictionary[Vector2i, bool] = {}
	var out: Array[Vector2] = []
	var todo: Array[Vector2i] = [Vector2i.ZERO]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		var at: Vector2 = START + Vector2(cell) * STEP
		ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, shape.global_position.y - player.global_position.y + 0.03, at.y))
		if not space.intersect_shape(ask, 1).is_empty():
			continue
		out.append(at)
		if out.size() > 900:
			break
		for next: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(cell + next)
	return out
