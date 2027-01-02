extends "res://tests/case.gd"
## The graphics card must be allowed to rest. A played build held an RTX 4070 Ti at 99 % while the player stood
## still in the garage: a picture at 3440x1440 takes some 8 ms on it, and the game asked for one every time the
## 164 Hz screen could show one. These tests hold what stops that: the frame limit, and screens that are not
## drawn when nothing on them happens. How long a picture takes is measured with tests/performance.gd.

const FOLDER := "user://test_gpu_budget"
## What a screen shows a second, and how many pictures the game then draws unless the player asks otherwise.
const SCREENS: Dictionary = {30.0: 30, 60.0: 60, 59.94: 60, 75.0: 75, 100.0: 100, 120.0: 60, 144.0: 72, 164.0: 82,
		164.9: 83, 165.0: 83, 200.0: 67, 240.0: 60, 360.0: 60, -1.0: 60}

var _was: String = ""


func _with_file(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_was = GameSettings.path
	GameSettings.path = FOLDER + "/settings_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(GameSettings.path)
	if text != "":
		var file: FileAccess = FileAccess.open(GameSettings.path, FileAccess.WRITE)
		file.store_string(text)
		file.close()


func _done() -> void:
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = _was
	GameSettings.reset_to_defaults()


func test_a_quiet_room_is_not_drawn_as_fast_as_the_screen_goes() -> void:
	equal(GameSettings.DEFAULT_FRAME_LIMIT, "even", "nobody has to find the setting")
	for shows: float in SCREENS:
		var frames: int = GameSettings.frames_of("even", shows)
		equal(frames, SCREENS[shows], "a screen at %s" % shows)
		check(frames < 120, "a screen at %s: never 120 or more" % shows)
		if shows >= 120.0:
			check(frames <= ceili(shows / 2.0), "a screen at %s: half of it at the most" % shows)
	equal(GameSettings.frames_of("60", 164.0), 60, "sixty")
	equal([GameSettings.frames_of("screen", 164.0), GameSettings.frames_of("none", 164.0)], [0, 0], "no limit of the game's own")


func test_the_players_file_from_before_gets_the_limit() -> void:
	# As the file of the build that was played.
	_with_file("[file]\nversion=3\n[settings]\ngraphics_preset=\"High\"\nsharpness=1.0\nmouse_sensitivity=1.0\nvolume=0.8\nfullscreen=true\nguidance=true\n")
	GameSettings.frame_limit = "none"
	GameSettings.load_settings()
	equal([GameSettings.graphics_preset, GameSettings.sharpness, GameSettings.fullscreen, GameSettings.frame_limit], ["High", 1.0, true, "even"],
			"all as it was, and the limit on")
	_done()
	for old: String in ["[file]\nversion=2\n[settings]\ngraphics_preset=\"Ultra\"\nfullscreen=true\n", "[settings]\ngraphics_preset=\"Low\"\n"]:
		_with_file(old)
		GameSettings.load_settings()
		equal(GameSettings.frame_limit, "even", "an older file")
		_done()


func test_the_chosen_limit_is_kept() -> void:
	_with_file("")
	for limit: String in GameSettings.FRAME_LIMITS:
		GameSettings.load_settings()
		GameSettings.frame_limit = limit
		GameSettings.choose_preset("Medium")  # a level does not touch it
		GameSettings.save_settings()
		GameSettings.reset_to_defaults()
		GameSettings.load_settings()
		equal(GameSettings.frame_limit, limit, "read again")
	var file := ConfigFile.new()
	file.load(GameSettings.path)
	equal(file.get_value("file", "version"), 4, "the file says it has the line")
	_done()
	_with_file("[file]\nversion=4\n[settings]\nframe_limit=\"1000\"\n")
	GameSettings.load_settings()
	equal(GameSettings.frame_limit, "even", "a damaged line does no harm")
	_done()


func test_the_menu_offers_what_the_screen_can_do() -> void:
	var menu := PauseMenu.new()
	var offered: Callable = func() -> Array:
		return (menu.settings._rate_buttons.values() as Array).filter(func(button: Button) -> bool: return button.visible).map(func(button: Button) -> String: return button.text)
	var ticked: Callable = func() -> Array:
		return GameSettings.FRAME_LIMITS.duplicate() if menu.settings._rate_buttons.is_empty() else (menu.settings._rate_buttons.values() as Array) \
				.filter(func(button: Button) -> bool: return button.button_pressed).map(func(button: Button) -> String: return button.text)
	for turn: Array in [[164.0, "even", ["60", "82", "164", "No limit"], "82"], [164.0, "screen", ["60", "82", "164", "No limit"], "164"],
			[60.0, "screen", ["60", "No limit"], "60"], [120.0, "60", ["60", "120", "No limit"], "60"], [75.0, "even", ["60", "75", "No limit"], "75"]]:
		menu.settings.screen_rate = turn[0]
		menu.settings._mark_frame_limit(turn[1])
		equal(offered.call(), turn[2], "a screen at %s: the choices" % turn[0])
		equal(ticked.call(), [turn[3]], "a screen at %s with %s: the one in use" % [turn[0], turn[1]])
		check(menu.settings._rate_line.text.begins_with("In use: "), "and it is said in words")
	menu.free()


func test_a_quiet_screen_is_not_drawn_every_frame() -> void:
	var monitor := MonitorScreen.new()
	var glass := MeshInstance3D.new()
	glass.name = "Screen"
	glass.mesh = QuadMesh.new()
	monitor.add_child(glass)
	# The tests run before the tree does, so it is made ready by hand.
	monitor.usable = false
	monitor._ready()
	var view := monitor._viewport
	equal(view.render_target_update_mode, SubViewport.UPDATE_ONCE, "drawn once when it is put up")
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	monitor._process(0.016)
	equal(view.render_target_update_mode, SubViewport.UPDATE_DISABLED, "and not again while nothing happens")
	monitor.draw_again()
	equal(view.render_target_update_mode, SubViewport.UPDATE_ONCE, "a change draws it")
	monitor.use()  # what the player's mouse and keys do
	equal(view.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "every frame while somebody types")
	monitor.draw_again()
	equal(view.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "a change meanwhile does not stop that")
	monitor._process(MonitorScreen.IN_USE + 0.1)
	equal(view.render_target_update_mode, SubViewport.UPDATE_ONCE, "and then it rests")
	monitor.free()
