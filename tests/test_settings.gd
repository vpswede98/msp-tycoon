extends "res://tests/case.gd"
## The player's settings file: the graphics level, the sharpness that comes with it, and files from
## before there was one.

const FOLDER := "user://test_settings"

var _was: String = ""


func _with_file(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_was = GameSettings.path
	GameSettings.path = FOLDER + "/settings_%d.cfg" % OS.get_process_id()
	if text == "":
		DirAccess.remove_absolute(GameSettings.path)
		return
	var file: FileAccess = FileAccess.open(GameSettings.path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _done() -> void:
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = _was
	GameSettings.reset_to_defaults()


func test_without_a_file_somebody_is_new() -> void:
	_with_file("")
	GameSettings.load_settings()
	check(GameSettings.is_new, "nobody has played here before")
	equal(GameSettings.graphics_preset, "High", "the level until one is picked")
	equal(GameSettings.sharpness, 1.0, "at full size")
	GameSettings.save_settings()
	GameSettings.load_settings()
	check(not GameSettings.is_new, "and now somebody has")
	_done()


func test_a_file_from_version_2_keeps_its_level() -> void:
	for level: String in GameSettings.PRESETS:
		_with_file("[file]\nversion=2\n[settings]\ngraphics_preset=\"%s\"\nmouse_sensitivity=1.5\nvolume=0.3\nfullscreen=true\nguidance=false\n" % level)
		GameSettings.load_settings()
		check(not GameSettings.is_new, level + ": somebody has played here")
		equal(GameSettings.graphics_preset, level, "the level")
		equal(GameSettings.sharpness, GraphicsPresets.sharpness_of(level), level + ": the sharpness that belongs to it")
		equal([GameSettings.mouse_sensitivity, GameSettings.volume, GameSettings.fullscreen, GameSettings.guidance], [1.5, 0.3, true, false], level + ": the rest")
		_done()


func test_the_players_own_sharpness_is_kept() -> void:
	_with_file("")
	GameSettings.load_settings()
	GameSettings.choose_preset("Low")
	equal(GameSettings.sharpness, GraphicsPresets.sharpness_of("Low"), "a level brings its own")
	GameSettings.sharpness = 1.0
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	equal([GameSettings.graphics_preset, GameSettings.sharpness], ["Low", 1.0], "Low at full size, as the player wanted it")
	GameSettings.choose_preset("High")
	equal(GameSettings.sharpness, 1.0, "High is at full size")
	_done()


func test_a_damaged_file_does_no_harm() -> void:
	_with_file("[file]\nversion=3\n[settings]\ngraphics_preset=\"Low\"\nsharpness=0.01\n")
	GameSettings.load_settings()
	equal(GameSettings.sharpness, 0.5, "the nearest there is")
	_done()
	_with_file("[file]\nversion=3\n[settings]\ngraphics_preset=\"Best\"\nsharpness=7\n")
	GameSettings.load_settings()
	equal([GameSettings.graphics_preset, GameSettings.sharpness], ["High", 1.0], "no such level")
	_done()


func test_high_and_ultra_are_at_full_size() -> void:
	for level: String in ["High", "Ultra"]:
		equal(GraphicsPresets.sharpness_of(level), 1.0, level)
	for level: String in GraphicsPresets.NAMES:
		check(GraphicsPresets.SHARPNESS.has(GraphicsPresets.sharpness_of(level)), level + ": it can be chosen in the menu")
	for size: float in GraphicsPresets.SHARPNESS:
		check(GraphicsPresets.describe_sharpness(size) != "", "%s is explained" % size)


func test_lamps_by_level() -> void:
	var was: int = LampShadows.level
	var room := Node.new()
	for lamp_name: String in ["TubeLight1", "DoorLampLight", "ArmLampLight"]:
		var lamp := OmniLight3D.new()
		lamp.name = lamp_name
		lamp.shadow_enabled = lamp_name != "ArmLampLight"
		room.add_child(lamp)
	# Down and up again, twice: what the scene says is not forgotten.
	for level: int in [2, 0, 1, 2, 0, 3]:
		LampShadows.level = level
		LampShadows.apply(room)
		equal(room.get_children().map(func(lamp: Light3D) -> bool: return lamp.shadow_enabled), [true, level >= 2, false], "level %d" % level)
	room.free()
	LampShadows.level = was
