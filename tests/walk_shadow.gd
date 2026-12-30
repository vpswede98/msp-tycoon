extends "res://tests/walk_mill.gd"
## The player's own shadow, seen from the player's own eyes.
##
##   godot --path . --script res://tests/walk_shadow.gd -- <folder for pictures> 1920x1080 ladder|yard [save]
##
## ladder   up each of the three ladders at the sawmill, looking at the wall, over the shoulder and down
## yard     standing, walking and crouching under the open sky


func _run() -> void:
	OutWork.forced = 1
	MillWork.forced = 1
	await wait(0.3)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_ready_out_there(args[3] if args.size() > 3 else "")
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	check("at the sawmill", await until(func() -> bool: return places().at == "mill" and not bool(game.get("_day_busy")), 20.0))
	await wait(1.0)
	await call("_" + mode)
	print("WALK_SHADOW %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func own() -> OwnShadow:
	return player.find_children("*", "OwnShadow", false, false)[0] as OwnShadow


func faces(yaw: float, pitch: float) -> void:
	player.set("_yaw", yaw)
	player.set("_pitch", pitch)
	await wait(0.7)


func _ladder() -> void:
	for id: String in ["hut", "shed", "sawhouse"]:
		var ladder: Dictionary = MillGlassPlay.LADDERS[id]
		var out: Vector3 = ladder["out"]
		var at_wall: float = atan2(out.x, out.z)
		await look(FOOT[id], ladder["foot"])
		glass().call("_climb", id)
		await wait(0.9)
		for high: float in [0.5, float(ladder["highest"]) * 0.6, float(ladder["highest"])]:
			player.set("_climbed", high)
			for view: Array in [["wall", 0.0, 0.0], ["left", 0.7, -0.2], ["right", -0.7, -0.2], ["down", 0.4, -1.1]]:
				await faces(at_wall + float(view[1]), view[2])
				await snap("%s_%.1f_%s" % [id, high, view[0]])
		player.stop_climbing()
		await wait(0.3)


func _yard() -> void:
	var sun: DirectionalLight3D = null
	for node: Node in play().room.find_children("*", "DirectionalLight3D", true, false):
		if (node as DirectionalLight3D).is_visible_in_tree() and (node as DirectionalLight3D).shadow_enabled:
			sun = node as DirectionalLight3D
	check("there is a sun", sun != null)
	var way: Vector3 = -sun.global_basis.z
	var along: float = atan2(-way.x, -way.z)
	player.global_position = Vector3(20, 0, -30)
	await faces(along, -0.6)
	await snap("stands")
	await faces(along + 0.8, -0.6)
	await snap("stands_turned")
	await faces(along, -0.6)
	key(KEY_W, true)
	for i: int in 6:
		await wait(0.13)
		await snap("walks_%d" % i)
	key(KEY_W, false)
	await wait(0.5)
	await snap("stopped")
	player.toggle_crouch()
	await wait(0.8)
	await snap("crouches")
	player.toggle_crouch()
	await wait(0.8)
