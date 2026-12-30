extends SceneTree
## The papers on the bench do not catch a click that is meant for the box the step is about.
##   godot --headless --path . --script res://tests/click_smoke.gd

const SAVE := "user://click_smoke.json"

var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# An evening with a switch that has a page of its own. The one before it cannot be clicked. The player's save is left alone.
	GarageGame.save_path = SAVE
	SaveFile.write(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v5_two_networks.json")) as Dictionary, SAVE)
	var game: Node = (load("res://game/garage/garage.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i: int in 30:
		await process_frame
	var by_kind: Dictionary = {}
	for node: Node in get_nodes_in_group("interactable"):
		by_kind[str(node.get("kind"))] = node
	game.set_process(false)
	game.set_physics_process(false)
	var camera: Camera3D = (game.get("_player") as Node).call("camera") as Camera3D
	var aim: Vector3 = (by_kind["switch"] as Node3D).global_position
	camera.global_position = aim + Vector3(0.0, 0.25, 0.7)
	camera.look_at(aim)
	for kind: String in ["trace", "jobs"]:
		var paper: Node3D = by_kind[kind] as Node3D
		var was: Vector3 = paper.global_position
		var above: Node = paper
		while above is Node3D:  # before the first ping the trace is not on the bench at all
			(above as Node3D).visible = true
			above = above.get_parent()
		paper.set("enabled", true)
		paper.set("faces_out", false)
		paper.global_position = camera.global_position.lerp(aim, 0.75)
		for pair: Array in [["", kind], ["switch", "switch"]]:
			game.set("_wanted_device", pair[0])
			var hit: Node = game.call("_look_target") as Node
			var got: String = str(hit.get("kind")) if hit != null else "nothing"
			if got != pair[1]:
				_failed += 1
				print("FAILED %s in front, the step is about '%s': the click goes to %s" % [kind, pair[0], got])
		paper.global_position = was
	game.queue_free()
	await process_frame
	for left: String in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(left):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
	print("CLICK_OK" if _failed == 0 else "CLICK_FAILED %d" % _failed)
	quit(0 if _failed == 0 else 1)
