extends "res://tests/play_through.gd"
##   godot --path . --script res://tests/zoom_smoke.gd -- <pictures> 1920x1080 <a name> <a save with something in the garage>
##
## Holding the right button looks closer, and a short right click still puts away what is in the hand.


func _right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	event.position = root.get_visible_rect().size * 0.5
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame


func _run() -> void:
	# Any evening will do, as long as nothing has to be read first.
	await stop_game()
	SaveFile.write(JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[3])) as Dictionary, SAVE)
	await start_game()
	player = game.get_node("Player") as Player
	await wait(4.0)
	await until(func() -> bool: return not (game.get("_first_look") as FirstLook).is_open, 1.0)
	await tap(KEY_SPACE, 32)
	await until(func() -> bool: return player.can_look, 20.0)
	var camera: Camera3D = player.camera()
	check("as usual to begin with", is_equal_approx(camera.fov, Player.FOV), str(camera.fov))
	await snap("usual")
	await _right(true)
	await wait(0.8)
	check("closer while it is held", absf(camera.fov - Player.CLOSE_FOV) < 0.5, str(camera.fov))
	await snap("closer")
	await _right(false)
	await wait(0.8)
	check("back when it is let go", is_equal_approx(camera.fov, Player.FOV), str(camera.fov))
	(game.get("_hands") as Hands)._click_port("pc1/eth0")
	await wait(0.4)
	check("a cable is in the hand", game.get("_held") != null)
	await _right(true)
	await wait(0.8)
	check("closer with a cable in the hand", absf(camera.fov - Player.CLOSE_FOV) < 0.5, str(camera.fov))
	await snap("closer_with_cable")
	await _right(false)
	await wait(0.4)
	check("and the cable is still there", game.get("_held") != null)
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.3)
	check("a short click puts it away", game.get("_held") == null)
	await _right(true)
	await wait(0.5)
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("a page that opens ends it", is_equal_approx(camera.fov, Player.FOV) and game.get("_open_sheet") != null, str(camera.fov))
	await _right(false)
	print("ZOOM_SMOKE passed=%d failed=%d" % [passed, failed])
	await stop_game()
	clean_up()
	quit(0 if failed == 0 else 1)
