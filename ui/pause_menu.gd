class_name PauseMenu
extends "res://ui/sheets/sheet.gd"
## The pause menu. Settings are read from and written to GameSettings at once. The game
## listens for the signals and does the rest: applying a graphics preset to its own
## environment, turning the mouse, saving, starting over, quitting.
##
## Resume, Esc and Close all emit resume_requested and close the sheet. Start over closes
## it too, after the player has said yes once.

const Settings := preload("res://game/settings/game_settings.gd")
const Presets := preload("res://game/settings/graphics_presets.gd")

signal resume_requested
signal start_over_requested
## The player pressed "Save now". Answer with set_saved_text().
signal save_requested
signal quit_requested
## The player chose a preset. It is already saved. Apply it with GraphicsPresets.apply().
## The same is sent when only the sharpness was changed.
signal graphics_changed(preset: String)
## The player moved the slider. It is already saved.
signal sensitivity_changed(value: float)
## The player turned "Show where to click" on or off. It is already saved.
signal guidance_changed(on: bool)

## Every control in the game: the key, then what it does.
const CONTROLS: Array = [
	["W A S D", "Walk"],
	["Mouse", "Look around"],
	["Left click", "Use what you look at"],
	["Right click", "Put back what you are holding"],
	["Hold right click", "Look closer"],
	["Left Ctrl or C", "Crouch"],
	["F1", "Ask Jocke again"],
	["Tab", "See your drawing"],
	["Esc", "Stand up, close a sheet, open this menu"],
]

## Only away from the garage is there a drawing to look at.
var _drawing_row: Array[Control] = []
## The keys of the place the player is in, last in the list.
var _keys: GridContainer
var _own_rows: Array[Control] = []
var _resume: Button
var _preset_buttons: Dictionary = {}
var _preset_marks: Dictionary = {}
var _preset_line: Label
var _sharp_buttons: Dictionary[float, Button] = {}
var _sharp_line: Label
var _rate_buttons: Dictionary[String, Button] = {}
var _rate_line: Label
## Pictures a second the screen shows. 0 asks the display when the menu is opened.
var screen_rate: float = 0.0
var _sensitivity: HSlider
var _sensitivity_value: Label
var _volume: HSlider
var _volume_value: Label
var _fullscreen: CheckBox
var _guidance: CheckBox
var _settings: VBoxContainer
var _main_buttons: HBoxContainer
var _confirm: PanelContainer
var _keep_button: Button
var _filling: bool = false
var _save: Button
var _saved_line: Label


func _init() -> void:
	super()
	sheet_size = Vector2(1120, 540)
	tilt_degrees = 0.8
	set_title("Paused")

	_resume = make_button("Resume", "arrow")
	_resume.pressed.connect(_on_resume)
	content.add_child(_resume)
	_first_focus = _resume
	content.add_child(HSeparator.new())

	# Settings on the left, the list of controls on the right.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	content.add_child(columns)
	_settings = VBoxContainer.new()
	_settings.add_theme_constant_override("separation", 10)
	_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings.size_flags_stretch_ratio = 1.35
	columns.add_child(_settings)
	columns.add_child(VSeparator.new())
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(controls)

	_settings.add_child(make_heading("Graphics"))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 10)
	_settings.add_child(presets)
	var group := ButtonGroup.new()
	for preset: String in Settings.PRESETS:
		var button: Button = make_button(preset, "tick")
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_preset.bind(preset))
		presets.add_child(button)
		_preset_buttons[preset] = button
		_preset_marks[preset] = button.get_node("Mark")
	_preset_line = make_text("", "Small")
	_settings.add_child(_preset_line)

	_settings.add_child(make_heading("Sharpness"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 10)
	_settings.add_child(sizes)
	var size_group := ButtonGroup.new()
	for sharpness: float in Presets.SHARPNESS:
		var button: Button = make_button(Presets.SHARPNESS[sharpness], "tick")
		button.toggle_mode = true
		button.button_group = size_group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_sharpness.bind(sharpness))
		sizes.add_child(button)
		_sharp_buttons[sharpness] = button
	_sharp_line = make_text("", "Small")
	_settings.add_child(_sharp_line)

	_settings.add_child(make_heading("Frame rate"))
	var rates := HBoxContainer.new()
	rates.add_theme_constant_override("separation", 10)
	_settings.add_child(rates)
	var rate_group := ButtonGroup.new()
	for limit: String in Settings.FRAME_LIMITS:
		# What the numbers are depends on the screen, so they are written when the menu opens.
		var button: Button = make_button("No limit", "tick")
		button.toggle_mode = true
		button.button_group = rate_group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_frame_limit.bind(limit))
		rates.add_child(button)
		_rate_buttons[limit] = button
	_rate_line = make_text("", "Small")
	_settings.add_child(_rate_line)

	var sensitivity_row: Array = _slider_row("Mouse sensitivity", Settings.SENSITIVITY_MIN, Settings.SENSITIVITY_MAX, 0.05)
	_sensitivity = sensitivity_row[0] as HSlider
	_sensitivity_value = sensitivity_row[1] as Label
	_sensitivity.value_changed.connect(_on_sensitivity)
	var volume_row: Array = _slider_row("Volume", 0.0, 1.0, 0.05)
	_volume = volume_row[0] as HSlider
	_volume_value = volume_row[1] as Label
	_volume.value_changed.connect(_on_volume)

	_fullscreen = CheckBox.new()
	_fullscreen.toggled.connect(_on_fullscreen)
	_settings.add_child(_fullscreen)
	_guidance = CheckBox.new()
	_guidance.tooltip_text = "Shows marks in the room and on the screens for the step you are on."
	_guidance.toggled.connect(_on_guidance)
	_settings.add_child(_guidance)

	controls.add_child(make_heading("Controls"))
	var keys := GridContainer.new()
	keys.name = "ControlsList"
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 18)
	keys.add_theme_constant_override("v_separation", 9)
	controls.add_child(keys)
	_keys = keys
	for entry: Array in CONTROLS:
		var row: Array[Control] = _add_key(entry)
		if str(entry[0]) == "Tab":
			_drawing_row = row
	set_has_drawing(false)
	# Saving sits under the controls: the button, and under it when it was last done.
	controls.add_child(HSeparator.new())
	_save = make_button("Save now", "tick")
	_save.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_save.pressed.connect(func() -> void: save_requested.emit())
	controls.add_child(_save)
	_saved_line = make_text("", "Small")
	_saved_line.visible = false
	controls.add_child(_saved_line)
	content.add_child(HSeparator.new())

	_main_buttons = HBoxContainer.new()
	_main_buttons.add_theme_constant_override("separation", 12)
	content.add_child(_main_buttons)
	var start_over: Button = make_button("Start over", "cable")
	start_over.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_over.pressed.connect(_ask_start_over)
	_main_buttons.add_child(start_over)
	var quit: Button = make_button("Quit to desktop", "close")
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void: quit_requested.emit())
	_main_buttons.add_child(quit)

	_confirm = PanelContainer.new()
	_confirm.theme_type_variation = "Field"
	_confirm.visible = false
	content.add_child(_confirm)
	var ask := VBoxContainer.new()
	ask.add_theme_constant_override("separation", 10)
	_confirm.add_child(ask)
	ask.add_child(make_text("Start again from the first evening? The saved game is thrown away too."))
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 12)
	ask.add_child(answers)
	var yes: Button = make_button("Start over", "tick")
	yes.pressed.connect(_on_start_over_confirmed)
	answers.add_child(yes)
	_keep_button = make_button("Keep it", "cross")
	_keep_button.pressed.connect(_hide_confirm)
	answers.add_child(_keep_button)


## The line under "Save now": when the game was last saved, or why it could not be.
## Empty takes the line away.
func set_saved_text(text: String) -> void:
	_saved_line.text = text
	_saved_line.visible = text != ""
	refit()


## True where the player has a drawing of the place, so that Tab does something.
func _add_key(entry: Array) -> Array[Control]:
	var key := Label.new()
	key.text = str(entry[0])
	key.theme_type_variation = "Mono"
	key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_keys.add_child(key)
	var does: Label = make_text(str(entry[1]))
	does.custom_minimum_size.x = 170.0
	_keys.add_child(does)
	return [key, does]


## [[key, what it does]] for what can be done only where the player is.
func set_own_keys(entries: Array) -> void:
	for part: Control in _own_rows:
		part.queue_free()
	_own_rows.clear()
	for entry: Array in entries:
		_own_rows.append_array(_add_key(entry))


func set_has_drawing(on: bool) -> void:
	for part: Control in _drawing_row:
		part.visible = on


## Open the menu showing the current settings.
func open_menu() -> void:
	_fill()
	_hide_confirm()
	refit()
	open_sheet()


func open_sheet() -> void:
	if not is_open:
		_fill()
		_set_confirm_visible(false)
	super()


func _fill() -> void:
	_filling = true
	_mark_preset(Settings.graphics_preset)
	_mark_sharpness(Settings.sharpness)
	_mark_frame_limit(Settings.frame_limit)
	_sensitivity.value = Settings.mouse_sensitivity
	_volume.value = Settings.volume
	_fullscreen.button_pressed = Settings.fullscreen
	_guidance.button_pressed = Settings.guidance
	_filling = false
	_write_values()


func _write_values() -> void:
	_sensitivity_value.text = "%.2f x" % _sensitivity.value
	_volume_value.text = "off" if _volume.value <= 0.001 else "%d %%" % roundi(_volume.value * 100.0)
	_fullscreen.text = "Fullscreen: on" if _fullscreen.button_pressed else "Fullscreen: off"
	_guidance.text = "Show where to click: on" if _guidance.button_pressed else "Show where to click: off"


func _mark_preset(preset: String) -> void:
	for preset_name: String in _preset_buttons:
		var chosen: bool = preset_name == preset
		(_preset_buttons[preset_name] as Button).set_pressed_no_signal(chosen)
		(_preset_marks[preset_name] as Control).visible = chosen
	_preset_line.text = "In use: %s. %s" % [preset, Presets.describe(preset)]


func _mark_sharpness(sharpness: float) -> void:
	for size: float in _sharp_buttons:
		var chosen: bool = is_equal_approx(size, sharpness)
		_sharp_buttons[size].set_pressed_no_signal(chosen)
		(_sharp_buttons[size].get_node("Mark") as Control).visible = chosen
	_sharp_line.text = "In use: %s. %s" % [Presets.SHARPNESS[Presets.nearest_sharpness(sharpness)], Presets.describe_sharpness(sharpness)]


## A screen at 60 has nothing between 60 and all it shows, so only different numbers are offered.
func _mark_frame_limit(limit: String) -> void:
	var shows: float = screen_rate
	if shows <= 0.0:
		shows = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	var all: int = roundi(shows) if shows > 0.0 else 60
	var even: int = Settings.frames_of("even", shows)
	var numbers: Dictionary[String, int] = {"even": even, "60": 60, "screen": all}
	var offered: Dictionary[String, bool] = {"even": true, "60": even > 60, "screen": all > even, "none": true}
	var chosen: String = limit if offered[limit] else "even"
	for key: String in _rate_buttons:
		var button: Button = _rate_buttons[key]
		if numbers.has(key):
			button.text = str(numbers[key])
		button.visible = offered[key]
		button.set_pressed_no_signal(key == chosen)
		(button.get_node("Mark") as Control).visible = key == chosen
	match chosen:
		"even":
			_rate_line.text = "In use: %d frames a second. Your screen can show %d, but this is easier on the graphics card." % [even, all] if even < all \
					else "In use: %d frames a second, as many as your screen can show." % even
		"60":
			_rate_line.text = "In use: 60 frames a second. The least work for the graphics card."
		"screen":
			_rate_line.text = "In use: %d frames a second, all your screen can show. More work for the graphics card." % all
		"none":
			_rate_line.text = "In use: no limit. The graphics card runs flat out, and the picture can tear."


func _slider_row(label_text: String, low: float, high: float, step: float) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_settings.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 190.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(200, 28)
	slider.tooltip_text = label_text
	row.add_child(slider)
	var value := Label.new()
	value.theme_type_variation = "Mono"
	value.custom_minimum_size.x = 86.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return [slider, value]


func _on_resume() -> void:
	resume_requested.emit()
	close_sheet()


func _on_preset(preset: String) -> void:
	_mark_preset(preset)
	var its_own: float = Presets.sharpness_of(preset)
	_mark_sharpness(its_own)
	if preset == Settings.graphics_preset and is_equal_approx(its_own, Settings.sharpness):
		return
	Settings.choose_preset(preset)
	Settings.save_settings()
	graphics_changed.emit(preset)


func _on_sharpness(sharpness: float) -> void:
	_mark_sharpness(sharpness)
	if is_equal_approx(sharpness, Settings.sharpness):
		return
	Settings.sharpness = sharpness
	Settings.save_settings()
	graphics_changed.emit(Settings.graphics_preset)


func _on_frame_limit(limit: String) -> void:
	_mark_frame_limit(limit)
	if limit == Settings.frame_limit:
		return
	Settings.frame_limit = limit
	Settings.save_settings()
	Settings.apply_frame_rate()


func _on_sensitivity(value: float) -> void:
	_write_values()
	if _filling:
		return
	Settings.mouse_sensitivity = value
	Settings.save_settings()
	sensitivity_changed.emit(value)


func _on_volume(value: float) -> void:
	_write_values()
	if _filling:
		return
	Settings.volume = value
	Settings.save_settings()
	Settings.apply_audio_and_window()


func _on_fullscreen(on: bool) -> void:
	_write_values()
	if _filling:
		return
	Settings.fullscreen = on
	Settings.save_settings()
	Settings.apply_audio_and_window()


func _on_guidance(on: bool) -> void:
	_write_values()
	if _filling:
		return
	Settings.guidance = on
	Settings.save_settings()
	guidance_changed.emit(on)


func _ask_start_over() -> void:
	_set_confirm_visible(true)
	if _keep_button.is_inside_tree():
		_keep_button.grab_focus()
	refit()


func _hide_confirm() -> void:
	var was_asking: bool = _confirm.visible
	_set_confirm_visible(false)
	if was_asking and is_open and _resume.is_inside_tree():
		_resume.grab_focus()
	refit()


func _set_confirm_visible(asking: bool) -> void:
	_confirm.visible = asking
	_main_buttons.visible = not asking


func _on_start_over_confirmed() -> void:
	_set_confirm_visible(false)
	start_over_requested.emit()
	close_sheet()


## Esc backs out of the question first. Otherwise it resumes.
func _cancel() -> void:
	if _confirm.visible:
		_hide_confirm()
		return
	_on_resume()
