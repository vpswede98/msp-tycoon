class_name SettingsPart
extends VBoxContainer
## The player's settings: graphics, frame rate, mouse, volume, window and marks. It stands in the pause menu and on the start screen. What is chosen is
## read from and written to GameSettings at once. Whoever shows it listens for the signals and does the rest.

const Settings := preload("res://game/settings/game_settings.gd")
const Presets := preload("res://game/settings/graphics_presets.gd")

## The player chose a preset. It is already saved. Apply it with GraphicsPresets.apply().
## The same is sent when only the sharpness was changed.
signal graphics_changed(preset: String)
## The player moved the slider. It is already saved.
signal sensitivity_changed(value: float)
## The player turned "Show where to click" on or off. It is already saved.
signal guidance_changed(on: bool)

var _preset_buttons: Dictionary = {}
var _preset_marks: Dictionary = {}
var _preset_line: Label
var _sharp_buttons: Dictionary[float, Button] = {}
var _sharp_line: Label
var _rate_buttons: Dictionary[String, Button] = {}
var _rate_line: Label
## Pictures a second the screen shows. 0 asks the display when the settings are filled in.
var screen_rate: float = 0.0
var _sensitivity: HSlider
var _sensitivity_value: Label
var _volume: HSlider
var _volume_value: Label
var _fullscreen: CheckBox
var _guidance: CheckBox
var _filling: bool = false


## `sheet` is the paper they stand on. It makes the buttons and the lines.
func _init(sheet: Sheet) -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	add_child(sheet.make_heading("Graphics"))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 10)
	add_child(presets)
	var group := ButtonGroup.new()
	for preset: String in Settings.PRESETS:
		var button: Button = sheet.make_button(preset, "tick")
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_preset.bind(preset))
		presets.add_child(button)
		_preset_buttons[preset] = button
		_preset_marks[preset] = button.get_node("Mark")
	_preset_line = sheet.make_text("", "Small")
	add_child(_preset_line)

	add_child(sheet.make_heading("Sharpness"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 10)
	add_child(sizes)
	var size_group := ButtonGroup.new()
	for sharpness: float in Presets.SHARPNESS:
		var button: Button = sheet.make_button(Presets.SHARPNESS[sharpness], "tick")
		button.toggle_mode = true
		button.button_group = size_group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_sharpness.bind(sharpness))
		sizes.add_child(button)
		_sharp_buttons[sharpness] = button
	_sharp_line = sheet.make_text("", "Small")
	add_child(_sharp_line)

	add_child(sheet.make_heading("Frame rate"))
	var rates := HBoxContainer.new()
	rates.add_theme_constant_override("separation", 10)
	add_child(rates)
	var rate_group := ButtonGroup.new()
	for limit: String in Settings.FRAME_LIMITS:
		# What the numbers are depends on the screen, so they are written when the menu opens.
		var button: Button = sheet.make_button("No limit", "tick")
		button.toggle_mode = true
		button.button_group = rate_group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_frame_limit.bind(limit))
		rates.add_child(button)
		_rate_buttons[limit] = button
	_rate_line = sheet.make_text("", "Small")
	add_child(_rate_line)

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
	add_child(_fullscreen)
	_guidance = CheckBox.new()
	_guidance.tooltip_text = "Shows marks in the room and on the screens for the step you are on."
	_guidance.toggled.connect(_on_guidance)
	add_child(_guidance)


## Show what is chosen now.
func fill() -> void:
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
	add_child(row)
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
