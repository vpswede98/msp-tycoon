extends "res://tests/start_smoke.gd"
## Pictures of the start screen, how long it takes until it can be used, and how many pictures a second it has.
## Everything lies in a folder of the test's own.
##
##   godot --audio-driver Dummy --path . --script res://tests/walk_start_screen.gd -- <folder> 3440x1440 <level, or "High"> [short]

const LEVELS: PackedStringArray = ["Low", "Medium", "High", "Ultra"]


func _run(level: String) -> void:
	var is_short: bool = OS.get_cmdline_user_args().has("short")
	GameSettings.graphics_preset = level
	GameSettings.sharpness = GraphicsPresets.sharpness_of(level)
	GameSettings.save_settings()
	if not is_short:
		var cold: int = Time.get_ticks_msec()
		await _open_start()
		print("     the very first time: %d ms from the engine's own start, %d ms of it for this screen" % [Time.get_ticks_msec(), Time.get_ticks_msec() - cold])
		await wait(2.5)
		await snap("nothing_saved")
		await _close_start()
	_copy_save("v10_november", Playthroughs.old_save)
	Playthroughs.rename(Playthroughs.FIRST, "Lindqvist & Co")
	await wait(1.1)
	for one: Array in [["v5_online", "Trying cables"], ["v7_july", "Åsa & Söner i Sandviken, den andra omgången"], ["v8_september", "Before the sawmill"]]:
		Playthroughs.put_down(save_of(str(one[0])), str(one[1]))
		await wait(1.1)
	Playthroughs.opened(Playthroughs.FIRST)
	await wait(0.2)

	print("== how long it takes")
	var from: int = Time.get_ticks_msec()
	var scene: Node = (load(START) as PackedScene).instantiate()
	var read: int = Time.get_ticks_msec()
	root.add_child(scene)
	current_scene = scene
	var put_up: int = Time.get_ticks_msec()
	await until(func() -> bool: return page() != null and page().visible, 10.0)
	var usable: int = Time.get_ticks_msec()
	print("     read %d ms, put up %d ms, the page after %d ms" % [read - from, put_up - read, usable - from])
	check("it can be used within three seconds", usable - from < 3000, "%d ms" % (usable - from))
	await wait(0.12)
	await snap("lamp_going_on")
	await wait(2.5)
	await snap("start")
	await _paper_holds("when it has come")
	await _rate(level)
	for what: String in ["list", "new", "settings", "quit"]:
		page().point_at(what)
		await wait(0.9)
		if not is_short or what == "settings":
			await snap("points_at_" + what)
	page().point_at("continue")
	if is_short:
		_finish()
		return
	print("== with the mouse on the things themselves")
	var bench: StartBench = start().get("_bench") as StartBench
	for what: String in ["continue", "list", "new", "settings", "quit"]:
		var at: Vector2 = bench.camera.unproject_position(bench._middle_of(what))
		var is_free: bool = not page().paper_rect().has_point(at) and Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(at)
		check("%s is seen beside the page, at %s" % [what, at.round()], is_free)
		if is_free:
			await _hover(at)
			check("the mouse on it points at its line", page().pointed_at() == what, page().pointed_at())
	await wait(0.5)
	await click_line("My playthroughs")
	await wait(0.8)
	await snap("list")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await click_line("Settings")
	await wait(0.8)
	await snap("settings")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await click_line("New playthrough")
	await wait(0.8)
	await snap("new")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	print("== into a playthrough, by its binder")
	var there: Vector2 = bench.camera.unproject_position(bench._middle_of("continue"))
	await mouse(there)
	await wait(0.6)
	await snap("going_in")
	check("a click on the binder opens it", await _in_the_game() and GarageGame.save_path == Playthroughs.old_save, GarageGame.save_path)
	_finish()


func _finish() -> void:
	print("START passed=%d failed=%d" % [passed, failed])
	if current_scene != null:
		current_scene.queue_free()
	await wait(0.3)
	_empty(home)
	quit(1 if failed > 0 else 0)


func _hover(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await wait(0.3)


## Without a limit, so that it says what the card can do. Another window may be open at the same time.
func _rate(level: String) -> void:
	var before_sync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	var before_limit: int = Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await wait(0.5)
	var frames: int = Engine.get_frames_drawn()
	var from: int = Time.get_ticks_usec()
	await wait(3.0)
	print("     %s at %dx%d: %.0f pictures a second" % [level, window_size.x, window_size.y, float(Engine.get_frames_drawn() - frames) / (float(Time.get_ticks_usec() - from) / 1000000.0)])
	Engine.max_fps = before_limit
	DisplayServer.window_set_vsync_mode(before_sync)
