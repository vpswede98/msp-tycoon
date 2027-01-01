class_name StartLine
extends Button
## One of the things to choose on the start screen: a line written with a marker, and what it is about in small print under it. The one that is
## pointed at has an arrow in the margin and a line under it, both drawn by hand.

const Paper := preload("res://ui/paper_theme.gd")
const LETTERS := 44
const MARGIN := 46.0        ## where the arrow is
const UNDER := 7.0          ## from the letters to the line under them

var _big: Label
var _small: Label
var _luck: int = 0


func _init(text_value: String, small_text: String = "") -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	_luck = hash(text_value)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = MARGIN
	lines.add_theme_constant_override("separation", 4)
	add_child(lines)
	_big = Label.new()
	_big.text = text_value
	_big.add_theme_font_override("font", Paper.hand_font())
	_big.add_theme_font_size_override("font_size", LETTERS)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(_big)
	_small = Label.new()
	_small.theme_type_variation = "Small"
	_small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(_small)
	set_small(small_text)
	lines.minimum_size_changed.connect(_fit.bind(lines))
	_fit(lines)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## What it says, for whoever looks for it by name.
func words() -> String:
	return _big.text


func set_small(small_text: String) -> void:
	_small.text = small_text
	_small.visible = small_text != ""


func small() -> String:
	return _small.text


func _fit(lines: VBoxContainer) -> void:
	custom_minimum_size.y = lines.get_combined_minimum_size().y + 4.0


func _draw() -> void:
	if not has_focus():
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = _luck
	var down: float = 2.0 if button_pressed else 0.0
	var middle: float = _big.size.y * 0.56 + down
	_stroke(luck, [Vector2(4, middle + 1), Vector2(18, middle - 1), Vector2(35, middle)], 3.4)
	_stroke(luck, [Vector2(24, middle - 9), Vector2(36, middle), Vector2(25, middle + 10)], 3.4)
	var wide: float = _big.get_theme_font("font").get_string_size(_big.text, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
	var y: float = _big.size.y - UNDER
	var line: Array[Vector2] = []
	for i: int in 7:
		line.append(Vector2(MARGIN - 3.0 + (wide + 10.0) * float(i) / 6.0, y + luck.randf_range(-1.3, 1.3) - 0.5 * float(i)))
	_stroke(luck, line, 2.6)


func _stroke(luck: RandomNumberGenerator, points: Array[Vector2], width: float) -> void:
	var line := PackedVector2Array()
	for point: Vector2 in points:
		line.append(point + Vector2(luck.randf_range(-0.8, 0.8), luck.randf_range(-0.8, 0.8)))
	draw_polyline(line, Paper.MARKER_BLACK, width, true)
	draw_circle(line[0], width * 0.5, Paper.MARKER_BLACK, true, -1.0, true)
	draw_circle(line[-1], width * 0.5, Paper.MARKER_BLACK, true, -1.0, true)
