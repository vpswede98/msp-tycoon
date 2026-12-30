class_name FirmNameSheet
extends "res://ui/sheets/sheet.gd"
## The owner's copy of the firm's registration. Three lines were filled in by hand in
## January and the fourth, the name, was not. The name goes in one character to a box, so
## the form itself shows how much room there is. Two words can also be drawn.
##
## The sheet only asks. The two lists and the form's text come from data/firm_names.json.

signal name_chosen(name: String)

const EXTRA_LETTERS := "åäöéüÅÄÖÉÜ"
const SIGNS := " -&.'"
const PEN_BLUE := Color("2a4275")

var _data: Dictionary = {}
var _words: Dictionary = {}
var _least: int = 2
var _most: int = 24
var _form_head: Label
var _form_line: Label
var _rows: VBoxContainer
var _name_caption: Label
var _count: Label
var _boxes: LetterBoxes
var _status: Label
var _draw_button: Button
var _write: Button
var _last_drawn: String = ""
var _luck := RandomNumberGenerator.new()


func _init() -> void:
	super()
	sheet_size = Vector2(880, 400)
	_luck.randomize()

	var form := Form.new()
	content.add_child(form)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	form.add_child(lines)
	_form_head = make_heading("")
	lines.add_child(_form_head)
	_form_line = make_text("", "Small")
	lines.add_child(_form_line)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	lines.add_child(_rows)

	var over := HBoxContainer.new()
	lines.add_child(over)
	_name_caption = make_text("", "Small")
	_name_caption.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	over.add_child(_name_caption)
	_count = Label.new()
	_count.theme_type_variation = "Small"
	over.add_child(_count)
	_boxes = LetterBoxes.new()
	_boxes.text_changed.connect(_on_typed)
	_boxes.text_submitted.connect(func(_text: String) -> void: _on_write())
	_boxes.refused.connect(func(sign_text: String) -> void: _say(_word("sign", {"sign": sign_text}), true))
	_boxes.filled.connect(func() -> void: _say(_word("full", {"max": _most}), true))
	lines.add_child(_boxes)
	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 52.0
	lines.add_child(_status)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	content.add_child(foot)
	_write = make_button("", "tick")
	_write.pressed.connect(_on_write)
	foot.add_child(_write)
	_draw_button = make_button("")
	_draw_button.pressed.connect(_on_draw)
	foot.add_child(_draw_button)
	_first_focus = _boxes


## Show the form and open the sheet. `words` is the parsed data/firm_names.json, `current`
## the firm's name, "" before it has one.
func show_form(words: Dictionary, current: String) -> void:
	_data = words
	_words = words.get("words", {}) as Dictionary
	_least = int(_words.get("min", 2))
	_most = int(_words.get("max", 24))
	set_title(_word("title", {}))
	_form_head.text = _word("form", {})
	_form_line.text = _word("form_line", {})
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry: Variant in _words.get("rows", []) as Array:
		_add_row(entry as Array)
	_name_caption.text = "%s   %s" % [_word("name_number", {}), _word("name", {})]
	_draw_button.text = _word("draw", {})
	_write.text = _word("write", {})
	_boxes.count = _most
	_boxes.write(current)
	_show_count()
	_say_rule()
	refit()
	open_sheet()
	_boxes.caret_column = _boxes.text.length()


## The host's answer: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	var text: String = str(reply.get("text", ""))
	if bool(reply.get("ok", false)):
		_say(text if text != "" else _word("written", {"name": _boxes.text.strip_edges()}), false)
	else:
		_say(text, true)
		_boxes.grab_focus()
	refit()


## A line that was filled in by hand in January.
func _add_row(row: Array) -> void:
	var line := FormRow.new()
	line.custom_minimum_size.y = 40.0
	line.add_theme_constant_override("separation", 14)
	_rows.add_child(line)
	var caption := Label.new()
	caption.text = "%s   %s" % [str(row[0]), str(row[1])]
	caption.theme_type_variation = "Small"
	caption.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	caption.custom_minimum_size.x = 268.0
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(caption)
	# The pen came down where it came down.
	var indent := Control.new()
	indent.custom_minimum_size.x = [2.0, 13.0, 6.0, 9.0][_rows.get_child_count() % 4]
	line.add_child(indent)
	var pen := Label.new()
	pen.text = str(row[2])
	pen.theme_type_variation = "Hand"
	pen.add_theme_font_size_override("font_size", 27)
	pen.add_theme_color_override("font_color", PEN_BLUE)
	pen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(pen)


func _on_typed(_text: String) -> void:
	_show_count()
	_say_rule()


## Two words from the lists, never the name that is already in the boxes.
func _on_draw() -> void:
	var first: Array = _data.get("first", []) as Array
	var second: Array = _data.get("second", []) as Array
	var hat := PackedStringArray()
	for one: Variant in first:
		for other: Variant in second:
			var pair: String = "%s %s" % [str(one), str(other)]
			if pair != _last_drawn and pair != _boxes.text.strip_edges() and pair.length() <= _most:
				hat.append(pair)
	if hat.is_empty():
		return
	_last_drawn = hat[_luck.randi_range(0, hat.size() - 1)]
	_boxes.write(_last_drawn)
	_show_count()
	_say_rule()
	_boxes.grab_focus()


func _on_write() -> void:
	var name_text: String = _boxes.text.strip_edges()
	var letter: bool = false
	for i: int in name_text.length():
		letter = letter or LetterBoxes.is_letter(name_text[i])
	if name_text.length() < _least:
		_say(_word("short", {"min": _least}), true)
		_boxes.grab_focus()
	elif not letter:
		_say(_word("no_letter", {}), true)
		_boxes.grab_focus()
	else:
		name_chosen.emit(name_text)


func _show_count() -> void:
	_count.text = _word("count", {"count": _boxes.text.strip_edges().length(), "max": _most})


func _say_rule() -> void:
	_say(_word("rule", {"min": _least, "max": _most}), false)


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String, values: Dictionary) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


## The printed form: a pale sheet, and the corner that was bent in a jacket pocket.
class Form:
	extends MarginContainer

	const FormPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		add_theme_constant_override("margin_left", 24)
		add_theme_constant_override("margin_right", 24)
		add_theme_constant_override("margin_top", 18)
		add_theme_constant_override("margin_bottom", 10)

	func _draw() -> void:
		var bend: float = 34.0
		var outline := PackedVector2Array([Vector2.ZERO, Vector2(size.x - bend, 0), Vector2(size.x, bend * 0.8), size, Vector2(0, size.y)])
		draw_colored_polygon(outline, FormPaper.PAPER_LIGHT)
		outline.append(Vector2.ZERO)
		draw_polyline(outline, FormPaper.MARKER_BLACK, 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - bend, 0), Vector2(size.x, bend * 0.8), Vector2(size.x - bend + 5.0, bend * 0.86)]), FormPaper.PAPER_DARK)
		draw_polyline(PackedVector2Array([Vector2(size.x - bend, 0), Vector2(size.x - bend + 5.0, bend * 0.86), Vector2(size.x, bend * 0.8)]), FormPaper.PENCIL, 1.0, true)


class FormRow:
	extends HBoxContainer

	const RowPaper := preload("res://ui/paper_theme.gd")

	func _draw() -> void:
		draw_line(Vector2(0, 0.5), Vector2(size.x, 0.5), RowPaper.PENCIL, 1.0)
		draw_line(Vector2(0, size.y + 0.5), Vector2(size.x, size.y + 0.5), RowPaper.PENCIL, 1.0)
		draw_line(Vector2(256.5, 0), Vector2(256.5, size.y), RowPaper.PENCIL, 1.0)


## The boxes for the name. It is a text field with its own picture: what is typed is
## written by hand, one character in each box.
class LetterBoxes:
	extends LineEdit

	const BoxPaper := preload("res://ui/paper_theme.gd")

	## A character was typed that does not go on the form.
	signal refused(sign_text: String)
	## There was no box left for what was typed.
	signal filled

	var count: int = 24:
		set(value):
			count = value
			queue_redraw()
	## The characters it takes besides letters and digits, and the pen it is written with.
	var signs: String = SIGNS
	var ink: Color = PEN_BLUE
	var _kept: String = ""
	var _blink: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(600, 50)
		selecting_enabled = false
		context_menu_enabled = false
		keep_editing_on_text_submit = true
		var none := StyleBoxEmpty.new()
		for state: String in ["normal", "focus", "read_only"]:
			add_theme_stylebox_override(state, none)
		for part: String in ["font_color", "caret_color", "font_placeholder_color", "font_uneditable_color"]:
			add_theme_color_override(part, Color(0, 0, 0, 0))
		text_changed.connect(_clean)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	static func is_letter(c: String) -> bool:
		return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or EXTRA_LETTERS.contains(c)

	## Put a name in the boxes, without reporting it as typed.
	func write(name_text: String) -> void:
		text = name_text.left(count)
		_kept = text
		caret_column = text.length()
		_blink = 0.0
		queue_redraw()

	func _clean(typed: String) -> void:
		var good: String = ""
		var bad: String = ""
		var caret: int = caret_column
		for i: int in typed.length():
			var c: String = typed[i]
			if is_letter(c) or (c >= "0" and c <= "9") or signs.contains(c):
				good += c
			else:
				bad = c
				if i < caret_column:
					caret -= 1
		var full: bool = good.length() > count
		if full:
			# A key pressed when every box is full changes nothing. A pasted name is cut.
			if _kept.length() == count:
				good = _kept
				caret -= 1
			else:
				good = good.left(count)
		if good != typed:
			text = good
			caret_column = clampi(caret, 0, good.length())
		_kept = good
		_blink = 0.0
		queue_redraw()
		# After whoever listens for typing has cleared the line below the boxes.
		if full:
			filled.emit.call_deferred()
		elif bad != "":
			refused.emit.call_deferred(bad)

	func _process(delta: float) -> void:
		if has_focus():
			_blink = fmod(_blink + delta, 1.0)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			# The field's own idea of where a click lands does not know about the boxes.
			set_deferred("caret_column", clampi(floori(button.position.x / _step() + 0.35), 0, text.length()))
			_blink = 0.0

	func _step() -> float:
		return floorf((size.x - 1.0) / float(count))

	func _draw() -> void:
		var step: float = _step()
		var high: float = size.y - 6.0
		var wide: float = step * float(count)
		var font: Font = BoxPaper.hand_font()
		draw_rect(Rect2(0, 2, wide, high), Color("fffdf6"), true)
		for i: int in count + 1:
			var x: float = step * float(i) + 0.5
			draw_line(Vector2(x, 2), Vector2(x, 2 + high), BoxPaper.PENCIL, 1.0)
		draw_rect(Rect2(0, 2, wide, high), BoxPaper.MARKER_BLACK, false, 3.0 if has_focus() else 1.5)
		for i: int in mini(text.length(), count):
			var c: String = text[i]
			# Nobody writes every letter on the same line.
			var lift: float = 1.6 * sin(float(i) * 2.3 + float(c.unicode_at(0)))
			var width: float = font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			draw_string(font, Vector2(step * float(i) + (step - width) * 0.5, 35.0 + lift), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
		if has_focus() and _blink < 0.55:
			var at: float = clampf(step * float(caret_column) + 4.0, 4.0, wide - 4.0)
			draw_line(Vector2(at, 9), Vector2(at, high - 5.0), BoxPaper.MARKER_BLACK, 2.0)
