class_name GameSettings
extends RefCounted
## The player's settings, kept in user://settings.cfg. The network is not saved in
## milestone 1; only these are.

const DEFAULT_PATH := "user://settings.cfg"
## 1: graphics, mouse, volume, fullscreen. 2: adds guidance. 3: adds sharpness. 4: adds frame_limit.
const FILE_VERSION := 4
const SECTION := "settings"
const PRESETS: PackedStringArray = ["Low", "Medium", "High", "Ultra"]
const DEFAULT_PRESET := "High"
const SENSITIVITY_MIN := 0.2
const SENSITIVITY_MAX := 3.0
## How often a picture is drawn. "even" is the screen's own rate or an even share of it, at least 60, so
## that every picture stays up for the same time. "screen" is all the screen shows, "none" has no limit.
const FRAME_LIMITS: PackedStringArray = ["60", "even", "screen", "none"]  ## as they stand in the menu
const DEFAULT_FRAME_LIMIT := "even"

## Where the file is. Tests point this somewhere else.
static var path: String = DEFAULT_PATH
static var graphics_preset: String = DEFAULT_PRESET
## How large the room is drawn before it is made as large as the screen, one of GraphicsPresets.SHARPNESS.
static var sharpness: float = GraphicsPresets.sharpness_of(DEFAULT_PRESET)
## Nobody has played on this computer before: there is no settings file yet.
static var is_new: bool = false
## 1.0 is the normal turning speed.
static var mouse_sensitivity: float = 1.0
## 0 is silent, 1 is full.
static var volume: float = 0.8
static var fullscreen: bool = false
## Show where to click: marks in the room and on the screens for the current step.
static var guidance: bool = true
## One of FRAME_LIMITS. Without a limit a quiet room is drawn as fast as the card can.
static var frame_limit: String = DEFAULT_FRAME_LIMIT


static func reset_to_defaults() -> void:
	choose_preset(DEFAULT_PRESET)
	mouse_sensitivity = 1.0
	volume = 0.8
	fullscreen = false
	guidance = true
	frame_limit = DEFAULT_FRAME_LIMIT


## A level brings the sharpness that belongs to it. What the player chooses after that is kept.
static func choose_preset(preset: String) -> void:
	graphics_preset = preset
	sharpness = GraphicsPresets.sharpness_of(preset)


## Read the file. Missing or damaged values fall back to the defaults.
static func load_settings() -> void:
	reset_to_defaults()
	var file := ConfigFile.new()
	is_new = not FileAccess.file_exists(path)
	if file.load(path) != OK:
		return
	var preset: String = str(file.get_value(SECTION, "graphics_preset", DEFAULT_PRESET))
	choose_preset(preset if PRESETS.has(preset) else DEFAULT_PRESET)
	mouse_sensitivity = clampf(float(file.get_value(SECTION, "mouse_sensitivity", 1.0)), SENSITIVITY_MIN, SENSITIVITY_MAX)
	volume = clampf(float(file.get_value(SECTION, "volume", 0.8)), 0.0, 1.0)
	fullscreen = bool(file.get_value(SECTION, "fullscreen", false))
	# Files from version 1 have no such line. They get the default: on.
	if int(file.get_value("file", "version", 1)) >= 2:
		guidance = bool(file.get_value(SECTION, "guidance", true))
	# Before version 3 there was only the level's own.
	if int(file.get_value("file", "version", 1)) >= 3:
		sharpness = GraphicsPresets.nearest_sharpness(float(file.get_value(SECTION, "sharpness", sharpness)))
	# Before version 4 there was no limit to choose. They get the default.
	if int(file.get_value("file", "version", 1)) >= 4:
		var limit: String = str(file.get_value(SECTION, "frame_limit", DEFAULT_FRAME_LIMIT))
		frame_limit = limit if FRAME_LIMITS.has(limit) else DEFAULT_FRAME_LIMIT


## Write the file. Returns false if it could not be written.
static func save_settings() -> bool:
	var file := ConfigFile.new()
	file.set_value("file", "version", FILE_VERSION)
	file.set_value(SECTION, "graphics_preset", graphics_preset)
	file.set_value(SECTION, "sharpness", sharpness)
	file.set_value(SECTION, "mouse_sensitivity", mouse_sensitivity)
	file.set_value(SECTION, "volume", volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "guidance", guidance)
	file.set_value(SECTION, "frame_limit", frame_limit)
	var result: int = file.save(path)
	if result != OK:
		push_error("GameSettings: could not write %s (error %d)." % [path, result])
	return result == OK


## The most pictures a second that `limit` allows on a screen that shows `screen_rate` a second.
## 0 is no limit of the game's own. A rate nobody knows, which is -1, is taken for 60.
static func frames_of(limit: String, screen_rate: float) -> int:
	match limit:
		"60":
			return 60
		"screen", "none":
			return 0
	var shows: float = screen_rate if screen_rate > 0.0 else 60.0
	# 164 gives 82 and 144 gives 72. 100 and 75 cannot be shared and stay over 60, so they are as they are.
	return ceili(shows / maxf(1.0, floorf(shows / 60.0 + 0.01)) - 0.01)


## Wait for the screen, and draw no more often than the player's limit. A game played by a script keeps
## what the script chose: it is timed and filmed.
static func apply_frame_rate() -> void:
	if not Pointer.is_real or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if frame_limit == "none" else DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = frames_of(frame_limit, DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))


## Make the sound level, the window and the frame rate match the settings.
static func apply_audio_and_window() -> void:
	var master: int = AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_mute(master, volume <= 0.001)
		AudioServer.set_bus_volume_db(master, linear_to_db(maxf(volume, 0.001)))
	var mode: int = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	apply_frame_rate()
