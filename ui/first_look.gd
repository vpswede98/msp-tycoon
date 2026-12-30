class_name FirstLook
extends Control
## The first time something new is on the screen: the rest goes dark, the new thing stays
## lit, and a slip of paper beside it says what it is for. A click or a key takes it away.
## While it is up nothing else hears the mouse or the keyboard.

signal closed

const Paper := preload("res://ui/paper_theme.gd")

const WIDTH := 520.0
const GAP := 34.0
const DARK := Color(0.02, 0.02, 0.02, 0.62)
## A click that was already on its way does not count as having read it.
const TOO_SOON_MS := 600

var is_open: bool = false

var _about: Control
var _slip: PanelContainer
var _title: Label
var _text: Label
var _foot: Label
var _opened_at: int = 0
var _tween: Tween


func _init() -> void:
	theme = Paper.make()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_slip = PanelContainer.new()
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Paper.PAPER
	style.border_color = Paper.MARKER_BLACK
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_offset = Vector2(4, 5)
	style.shadow_size = 1
	_slip.add_theme_stylebox_override("panel", style)
	add_child(_slip)
	var column := VBoxContainer.new()
	_slip.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = "Title"
	_text = Label.new()
	_foot = Label.new()
	_foot.theme_type_variation = "HandSmall"
	_foot.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	for label: Label in [_title, _text, _foot]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true  # its height is worked out in _layout()
		column.add_child(label)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)


## `about` is the thing on the screen that this is about. It has to stay where it is until
## the slip has been read.
func open(about: Control, title: String, text: String, go_on: String) -> void:
	_about = about
	_title.text = title
	_text.text = text
	_foot.text = go_on
	is_open = true
	visible = true
	_opened_at = Time.get_ticks_msec()
	_layout()
	if _tween != null:
		_tween.kill()
	modulate.a = 0.0
	_slip.scale = Vector2(1.05, 1.05)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.14)
	_tween.tween_property(_slip, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


func slip_rect() -> Rect2:
	return Rect2(_slip.position, _slip.size)


func lit_rect() -> Rect2:
	return Rect2(_about.position, _about.size).grow(10.0 * _unit()) if is_instance_valid(_about) else Rect2()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _opened_at < TOO_SOON_MS:
		return
	var button := event as InputEventMouseButton
	var key := event as InputEventKey
	if (button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT) \
			or (key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]):
		close()


func _unit() -> float:
	return minf(size.y, size.x * 9.0 / 16.0) / 1080.0


## Beside the thing when it is at an edge, above it when it lies along the bottom.
func _layout() -> void:
	if not is_open or not is_instance_valid(_about):
		return
	var u: float = _unit()
	var width: float = WIDTH * u
	for pair: Array in [[_title, 30.0], [_text, 23.0], [_foot, 26.0]]:
		var label: Label = pair[0]
		var px: int = maxi(13, roundi(float(pair[1]) * u))
		label.add_theme_font_size_override("font_size", px)
		# Measured here: a wrapped label only learns its height a frame later.
		var font: Font = label.get_theme_font("font")
		var high: float = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
		var rows: float = maxf(1.0, roundf(high / font.get_height(px)))
		label.custom_minimum_size = Vector2(width, ceilf(high + float(label.get_theme_constant("line_spacing")) * (rows - 1.0)) + 4.0)
	(_slip.get_child(0) as VBoxContainer).add_theme_constant_override("separation", roundi(12.0 * u))
	var style: StyleBoxFlat = _slip.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = 26.0 * u
	style.content_margin_right = 26.0 * u
	style.content_margin_top = 18.0 * u
	style.content_margin_bottom = 18.0 * u
	_slip.size = _slip.get_combined_minimum_size()
	var lit: Rect2 = lit_rect()
	var at := Vector2(lit.end.x + GAP * u, lit.position.y)
	if at.x + _slip.size.x > size.x - 20.0 * u:
		at = Vector2(lit.get_center().x - _slip.size.x * 0.5, lit.position.y - GAP * u - _slip.size.y)
	at.x = clampf(at.x, 20.0 * u, maxf(20.0 * u, size.x - _slip.size.x - 20.0 * u))
	at.y = clampf(at.y, 20.0 * u, maxf(20.0 * u, size.y - _slip.size.y - 20.0 * u))
	_slip.position = at.round()
	_slip.pivot_offset = _slip.size * 0.5
	queue_redraw()


func _draw() -> void:
	if not is_open:
		return
	var u: float = _unit()
	var lit: Rect2 = lit_rect()
	draw_rect(Rect2(0, 0, size.x, lit.position.y), DARK)
	draw_rect(Rect2(0, lit.end.y, size.x, size.y - lit.end.y), DARK)
	draw_rect(Rect2(0, lit.position.y, lit.position.x, lit.size.y), DARK)
	draw_rect(Rect2(lit.end.x, lit.position.y, size.x - lit.end.x, lit.size.y), DARK)
	# A marker line round it, drawn by hand: the corners do not quite meet.
	var a: Vector2 = lit.position
	var b: Vector2 = lit.end
	var wide: float = 3.0 * u
	draw_polyline(PackedVector2Array([a + Vector2(-3, 2) * u, Vector2(b.x + 2 * u, a.y - 2 * u), Vector2(b.x - u, b.y + 2 * u),
			Vector2(a.x + u, b.y - u), a + Vector2(u, -5 * u)]), Paper.PAPER, wide, true)
	# And a line from it to the slip.
	var slip: Rect2 = slip_rect()
	if slip.position.x >= b.x:
		var y: float = clampf(a.y + 40.0 * u, slip.position.y + 12.0 * u, slip.end.y - 12.0 * u)
		draw_line(Vector2(b.x, y), Vector2(slip.position.x, y + 3.0 * u), Paper.PAPER, wide, true)
	elif slip.end.y <= a.y:
		draw_line(Vector2(slip.get_center().x, slip.end.y), Vector2(slip.get_center().x + 3.0 * u, a.y), Paper.PAPER, wide, true)
