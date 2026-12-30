class_name CallRow
extends Button
## Something the player can say to Zeb, in the player's own hand. A question is in pencil, a suggestion in the coloured one, with a
## small arrow. A line under it shows where the mouse or the keyboard is. What has been asked is ticked, and can be asked again.

const Pen := preload("res://ui/pen.gd")
const ROW := 30.0

var letters: int = 28
var is_wish: bool = false
var is_done: bool = false
var is_plain: bool = false       ## no dash in front of it
var _lines := PackedStringArray()
var _wide: float = 0.0


static func make(words: String, wide: float, wish: bool = false, done: bool = false, size: int = 28) -> CallRow:
	var row := CallRow.new()
	row.text = words
	row.letters = size
	row.is_wish = wish
	row.is_done = done
	row._lines = Pen.broken(words, size, wide - 38.0)
	for line: String in row._lines:
		row._wide = maxf(row._wide, Pen.width_of(line, size))
	row.custom_minimum_size = Vector2(row._wide + 44.0, ROW * float(row._lines.size()) + 6.0)
	return row


func _init() -> void:
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for ink: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(ink, Color(0, 0, 0, 0))
	clip_text = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(queue_redraw)


func _draw() -> void:
	var ink: Color = CallLayout.COLOURED if is_wish else Color("24221f")
	if disabled:
		ink = Color("8c8574")
	if is_done:
		Pen.tick(self, Vector2(3, 6), 18.0, Color(ink, 0.75), 2.2)
	elif is_wish:
		Pen.line(self, PackedVector2Array([Vector2(3, 18), Vector2(22, 17)]), ink, 2.4, 5)
		Pen.line(self, PackedVector2Array([Vector2(15, 11), Vector2(23, 17), Vector2(15, 24)]), ink, 2.2, 6)
	elif not is_plain:
		Pen.line(self, PackedVector2Array([Vector2(6, 18), Vector2(19, 17)]), ink, 2.2, 5)
	for i: int in _lines.size():
		Pen.write(self, Vector2(31, 26.0 + ROW * float(i)), _lines[i], letters, ink)
	if not disabled and (has_focus() or is_hovered()):
		var y: float = 5.0 + ROW * float(_lines.size())
		Pen.line(self, PackedVector2Array([Vector2(31, y), Vector2(35.0 + Pen.width_of(_lines[-1], letters), y - 1.0)]), ink, 2.2, 9)
