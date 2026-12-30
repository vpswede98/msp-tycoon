class_name LabelSheet
extends "res://ui/sheets/loose_sheet.gd"
## The label in the clinic's cupboard. The inside of the cupboard's door, with the list of wall sockets that has hung there
## since 1998, and in front of it the label maker from the bag. What is typed comes out on tape and is stuck up beside the list.
## Its keys work with the mouse, and the computer's own keyboard types on it as well. The host decides what can be printed.

signal label_requested(name: String, phone: String)

const SIZE := Vector2(1070, 700)
const DOOR := Rect2(4, 8, 1058, 684)
const LIST := Rect2(92, 62, 336, 470)
const TAPE_AT := Vector2(492, 52)
const TAPE_WIDE := 500.0
const MAKER := Rect2(496, 286, 490, 384)
const NOTE := Rect2(128, 552, 264, 116)   ## what is to stand on the label, on a yellow note under the list
const NOTE_LEAN := 1.6            ## degrees
const NOTE_EDGE := 16.0
const SCREEN := Rect2(34, 44, 422, 88)
const KEY := Vector2(38, 34)
const ROWS: PackedStringArray = ["1234567890-", "QWERTYUIOPÅ", "ASDFGHJKLÖÄ", "ZXCVBNM.&+/"]
const BOARD := Color("8a6a45")
const PINE := Color("b48c58")
const SHELL := Color("4d5a5e")
const LCD := Color("a9b59a")
const LCD_INK := Color("20261c")
const LABEL := Color("eee7d2")

var _board: Board
var _words: Dictionary = {}
var _state: Dictionary = {}
var _fields: Dictionary = {}  # "name", "phone" -> LineEdit
var _typing: LineEdit         # the one that the keys type in
var _print: Button
var _strip: PanelContainer
var _said: Label
var _keys: Dictionary = {}    # letter, "space" or "back" -> Rect2 on the board
var _down: String = ""
var _over: String = ""
var _up: float = 1.0          # how much of the tape has been pressed on to the door
var _tape_tween: Tween
var _started: bool = false
var _bold: SystemFont
var _list_lines: Array = []


func _init() -> void:
	super()
	_words = page_words("label")
	sheet_size = SIZE + Vector2(16, 0)
	_bold = SystemFont.new()
	_bold.font_names = PackedStringArray(["Arial", "Verdana"])
	_bold.font_weight = 700
	_list_lines = ((OutWork.read_file("res://data/place_prompts.json")["papers"] as Dictionary)["socket_list"] as Dictionary)["lines"]
	_board = Board.new(SIZE)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_door)
	_board.gui_input.connect(_on_board)
	_board.mouse_exited.connect(func() -> void: _point_at(""))
	content.add_child(_board)
	_place_keys()
	var most: int = int(Care.value("label")["max"])
	for key: String in ["name", "phone"]:
		var edit := LineEdit.new()
		edit.max_length = most
		edit.keep_editing_on_text_submit = true
		edit.context_menu_enabled = false
		edit.position = MAKER.position + SCREEN.position + Vector2(74, 6 + (0 if key == "name" else 40))
		edit.size = Vector2(SCREEN.size.x - 80.0, 36)
		edit.add_theme_font_override("font", Paper.mono_font())
		edit.add_theme_font_size_override("font_size", 19)
		for colour: String in ["font_color", "caret_color", "font_selected_color"]:
			edit.add_theme_color_override(colour, LCD_INK)
		edit.add_theme_color_override("selection_color", Color(LCD_INK, 0.28))
		for box: String in ["normal", "focus", "read_only"]:
			edit.add_theme_stylebox_override(box, StyleBoxEmpty.new())
		edit.focus_entered.connect(func() -> void:
			_typing = edit
			_board.queue_redraw())
		edit.text_changed.connect(func(_text: String) -> void: _say("", false))
		edit.text_change_rejected.connect(func(_rest: String) -> void: _say(_word("full", {"max": most}), true))
		_board.add_child(edit)
		_fields[key] = edit
	(_fields["name"] as LineEdit).text_submitted.connect(func(_text: String) -> void: _go_to("phone"))
	(_fields["phone"] as LineEdit).text_submitted.connect(func(_text: String) -> void: _on_print())
	_typing = _fields["name"]
	_print = Button.new()
	_print.text = _word("print")
	_print.position = MAKER.position + Vector2(306, 318)
	_print.size = Vector2(150, 40)
	_print.add_theme_font_override("font", _bold)
	for look: Array in [["normal", "c8893a"], ["hover", "d99a48"], ["pressed", "a56d29"]]:
		var face: StyleBoxFlat = Paper.flat(Color(str(look[1])), Color("262d30"), Vector4i(0, 0, 0, 3), 8.0, 4.0)
		face.set_corner_radius_all(5)
		_print.add_theme_stylebox_override(look[0], face)
	_print.pressed.connect(_on_print)
	_board.add_child(_print)
	_strip = PanelContainer.new()
	_strip.theme_type_variation = "Strip"
	_strip.add_theme_stylebox_override("panel", Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(3, 0, 0, 0), 12.0, 7.0))
	_strip.position = Vector2(TAPE_AT.x, 160)
	_strip.custom_minimum_size.x = TAPE_WIDE
	_strip.visible = false
	_board.add_child(_strip)
	_said = make_text("")
	_strip.add_child(_said)
	_first_focus = _fields["name"]


## Take the label maker out. `state` is the host's: in firm.care "label", {"name", "phone", "day"} or {}, and "phone", the firm's number.
func show_label(state: Dictionary) -> void:
	_state = state
	if not is_open:
		_say("", false)
		_up = 1.0
		var there: Dictionary = _label()
		# What was being typed when it was put away is still on its screen.
		if not _started and not there.is_empty():
			for key: String in _fields:
				(_fields[key] as LineEdit).text = str(there[key])
		_started = true
		_first_focus = _fields["phone" if (_fields["name"] as LineEdit).text != "" and (_fields["phone"] as LineEdit).text == "" else "name"]
	_board.queue_redraw()
	refit()
	if not is_open:
		open_sheet()
		var edit: LineEdit = _first_focus as LineEdit
		edit.caret_column = edit.text.length()


## The host's answer: {"ok", "text", "field", "right"}. Give the new state with show_label() first.
func show_result(reply: Dictionary) -> void:
	if not bool(reply.get("ok", false)):
		_say(str(reply.get("text", "")), true)
		if _fields.has(str(reply.get("field", ""))):
			_go_to(str(reply["field"]))
		return
	if bool(reply.get("right", false)):
		_say(_word("up"), false)
	else:
		_say(_word("wrong", {"typed": (_fields["phone"] as LineEdit).text.strip_edges(), "phone": str(_care().get("phone", ""))}), true)
		_go_to("phone")
	if _tape_tween != null:
		_tape_tween.kill()
	if is_inside_tree():
		_up = 0.0
		_tape_tween = create_tween()
		_tape_tween.tween_method(func(much: float) -> void:
			_up = much
			_board.queue_redraw(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## What is said to the player now, or "".
func said() -> String:
	return _said.text if _strip.visible else ""


func field(key: String) -> LineEdit:
	return _fields[key]


## Where a key is, in the sheet's own units: a letter, "space", "back" or "print".
func place_of(key: String) -> Vector2:
	if key == "print":
		return _print.get_global_rect().get_center()
	return _board.get_global_transform() * (_keys[key] as Rect2).get_center()


func _care() -> Dictionary:
	return (_state.get("firm", {}) as Dictionary).get("care", {}) as Dictionary


func _label() -> Dictionary:
	return _care().get("label", {}) as Dictionary


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


func _say(text: String, problem: bool) -> void:
	_strip.visible = text != ""
	_said.text = text
	_said.theme_type_variation = "Problem" if problem else ""
	_strip.reset_size()


func _go_to(key: String) -> void:
	var edit: LineEdit = _fields[key]
	edit.grab_focus()
	edit.caret_column = edit.text.length()


func _on_print() -> void:
	if not is_double_click():
		label_requested.emit((_fields["name"] as LineEdit).text.strip_edges(), (_fields["phone"] as LineEdit).text.strip_edges())


# ---------------------------------------------------------------------------
# The keys

func _place_keys() -> void:
	for row: int in ROWS.size():
		for column: int in ROWS[row].length():
			_keys[ROWS[row][column]] = Rect2(MAKER.position + Vector2(36.0 + 38.4 * column, 148.0 + 40.0 * row), KEY - Vector2(4, 0))
	_keys["space"] = Rect2(MAKER.position + Vector2(74.4, 318), Vector2(148, 34))
	_keys["back"] = Rect2(MAKER.position + Vector2(228, 318), Vector2(62, 34))


func _key_at(at: Vector2) -> String:
	for key: String in _keys:
		if (_keys[key] as Rect2).has_point(at):
			return key
	return ""


func _point_at(key: String) -> void:
	if key != _over:
		_over = key
		_board.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if key != "" else Control.CURSOR_ARROW
		_board.queue_redraw()


func _on_board(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point_at(_key_at((event as InputEventMouseMotion).position))
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_down = _key_at(click.position) if click.pressed else ""
	if _down != "":
		_type(_down)
	_board.accept_event()
	_board.queue_redraw()


func _type(key: String) -> void:
	_typing.grab_focus()
	if key == "back":
		if _typing.has_selection():
			_typing.delete_text(_typing.get_selection_from_column(), _typing.get_selection_to_column())
			_typing.deselect()
		elif _typing.caret_column > 0:
			_typing.delete_char_at_caret()
	else:
		_typing.insert_text_at_caret(" " if key == "space" else key)
		if _typing.text.length() < _typing.max_length:
			_say("", false)
		return
	_say("", false)


# ---------------------------------------------------------------------------
# Drawing

func _draw_door() -> void:
	_draw_wood()
	_draw_list()
	_draw_note()
	_draw_tape()
	_draw_maker()


## Hardboard on a frame of pine. The inside was never painted.
func _draw_wood() -> void:
	_board.draw_rect(Rect2(DOOR.position + Vector2(5, 7), DOOR.size), Paper.SHADOW)
	_board.draw_rect(DOOR, BOARD)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1998
	for i: int in 900:
		var at := Vector2(rng.randf_range(DOOR.position.x + 60.0, DOOR.end.x - 60.0), rng.randf_range(DOOR.position.y + 4.0, DOOR.end.y - 6.0))
		_board.draw_line(at, at + Vector2(rng.randf_range(2, 9), rng.randf_range(-2, 2)), Color(0.24, 0.15, 0.07, rng.randf_range(0.05, 0.17)), 1.0)
	for left: bool in [true, false]:
		var post := Rect2(DOOR.position.x if left else DOOR.end.x - 52.0, DOOR.position.y, 52, DOOR.size.y)
		_board.draw_rect(post, PINE)
		for i: int in 9:
			var x: float = post.position.x + 4.0 + 5.6 * i + rng.randf_range(-1.5, 1.5)
			_board.draw_polyline(Pen.curve(PackedVector2Array([Vector2(x, post.position.y), Vector2(x + rng.randf_range(-4, 4), post.position.y + 330.0),
					Vector2(x, post.end.y)]), 40 + i, 1.4), Color(0.36, 0.21, 0.09, rng.randf_range(0.14, 0.34)), 1.2, true)
		var edge: float = post.end.x if left else post.position.x
		_board.draw_line(Vector2(edge, post.position.y), Vector2(edge, post.end.y), Color(0.15, 0.09, 0.04, 0.75), 2.0)
		var knot := Vector2(post.position.x + (17.0 if left else 34.0), 446.0 if left else 188.0)
		# A branch cut across: narrow on one side, and wide with a dark heart on the other.
		_board.draw_set_transform(knot, 0.12 if left else -0.2, Vector2(0.62, 1.5) if left else Vector2(1.0, 1.35))
		_board.draw_circle(Vector2(0.6, -0.8), 2.4 if left else 4.6, Color(0.24, 0.12, 0.05, 0.75))
		for ring: int in 2 if left else 4:
			_board.draw_arc(Vector2(0.5 * ring, -0.4 * ring), 4.6 + 2.7 * ring, 0.3 * ring, TAU * (0.98 - 0.07 * ring) + 0.3 * ring, 22, Color(0.30, 0.16, 0.07, 0.55 - 0.11 * ring), 1.2, true)
		_board.draw_set_transform(Vector2.ZERO)
	# Four holes where another list hung before this one, and an old strip of glue.
	for hole: Vector2 in [Vector2(520, 34), Vector2(806, 31)]:
		_board.draw_circle(hole, 2.2, Color(0.12, 0.07, 0.03, 0.8))


## The list of 1998 on its two drawing pins. The lower corner has curled.
func _draw_list() -> void:
	_board.draw_set_transform(LIST.position, deg_to_rad(-0.9))
	var paper := PackedVector2Array([Vector2.ZERO, Vector2(LIST.size.x, 0), Vector2(LIST.size.x, LIST.size.y - 30.0), Vector2(LIST.size.x - 30.0, LIST.size.y), Vector2(0, LIST.size.y)])
	var shade := PackedVector2Array()
	for at: Vector2 in paper:
		shade.append(at + Vector2(3, 5))
	_board.draw_colored_polygon(shade, Paper.SHADOW)
	_board.draw_colored_polygon(paper, Color("e2d8bb"))
	_board.draw_colored_polygon(PackedVector2Array([paper[2], paper[3], Vector2(LIST.size.x - 34.0, LIST.size.y - 33.0)]), Color("f0e8d2"))
	_board.draw_line(Vector2(0, 236), Vector2(LIST.size.x, 233), Color(0.4, 0.33, 0.2, 0.25), 1.5)
	for pin: Vector2 in [Vector2(20, 14), Vector2(LIST.size.x - 22.0, 17)]:
		_board.draw_circle(pin + Vector2(1, 2), 6.5, Color(0, 0, 0, 0.3))
		_board.draw_circle(pin, 6.0, Color("b9a56c"))
		_board.draw_circle(pin + Vector2(-1.8, -1.8), 1.8, Color("e9dcae"))
	var type: Font = Paper.typewriter_font()
	var y: float = 58.0
	_board.draw_string(type, Vector2(24, y), _word("list_head"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("33302a"))
	_board.draw_line(Vector2(24, y + 6.0), Vector2(24.0 + type.get_string_size(_word("list_head"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, y + 6.0), Color("33302a"), 1.5)
	y += 44.0
	for line: String in _list_lines:
		if line == "":
			y += 14.0
			continue
		var number: String = line.get_slice(":", 0) if line.contains(":") else ""
		if number == "":
			# Added by somebody with a pen, afterwards.
			Pen.write(_board, Vector2(60, y + 30.0), line, 27, Pen.INK_BLUE, "pen")
			continue
		_board.draw_string(type, Vector2(24, y), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("33302a"))
		for part: String in line.get_slice(":", 1).strip_edges().split(", "):
			_board.draw_string(type, Vector2(56, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("33302a"))
			y += 22.0
		y += 12.0
	_board.draw_set_transform(Vector2.ZERO)


## Our own name and number, as they should stand on the label.
func note_lines() -> PackedStringArray:
	return PackedStringArray([str((_state.get("firm", {}) as Dictionary).get("name", "")), str(_care().get("phone", ""))])


## The largest letters, up to 30, with which this line has room on the note.
static func note_letters(line: String) -> int:
	var letters: int = 30
	while letters > 10 and Pen.width_of(line, letters, "pen") > NOTE.size.x - NOTE_EDGE * 2.0:
		letters -= 1
	return letters


func _draw_note() -> void:
	_board.draw_set_transform(NOTE.position, deg_to_rad(NOTE_LEAN))
	_board.draw_rect(Rect2(Vector2(3, 5), NOTE.size), Paper.SHADOW)
	_board.draw_rect(Rect2(Vector2.ZERO, NOTE.size), Color("e9d877"))
	_board.draw_rect(Rect2(0, 0, NOTE.size.x, 13), Color("d6c45f"))
	var y: float = 52.0
	for line: String in note_lines():
		Pen.write(_board, Vector2(NOTE_EDGE, y), line, note_letters(line), Pen.INK_BLUE, "pen")
		y += 40.0
	_board.draw_set_transform(Vector2.ZERO)


func _draw_tape() -> void:
	var label: Dictionary = _label()
	if label.is_empty():
		return
	_board.draw_set_transform(TAPE_AT, deg_to_rad(0.7))
	var lines: Array = [str(label["name"]), str(label["phone"])]
	var letters: int = 34
	var wide: float = 0.0
	while true:
		wide = 0.0
		for line: String in lines:
			wide = maxf(wide, _bold.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x)
		if wide <= TAPE_WIDE - 36.0 or letters <= 14:
			break
		letters -= 1
	var full: float = wide + 36.0
	var tape := Rect2(0, 0, full * _up, 92)
	if tape.size.x > 1.0:
		_board.draw_rect(Rect2(Vector2(1.5, 2.5), tape.size), Color(0.05, 0.03, 0.01, 0.45))
		_board.draw_rect(tape, LABEL)
		_board.draw_line(Vector2(0, 1), Vector2(tape.size.x, 1), Color(1, 1, 1, 0.5), 1.5)
		_board.draw_rect(tape, Color(0.25, 0.2, 0.1, 0.5), false, 1.0)
		if _up > 0.98:
			_board.draw_string(_bold, Vector2(18, 40), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Paper.MARKER_BLACK)
			_board.draw_string(_bold, Vector2(18, 78), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Paper.MARKER_BLACK)
	_board.draw_set_transform(Vector2.ZERO)


## The label maker from the bag. It has no name on it any more, the letters have been worn off.
func _draw_maker() -> void:
	var at: Vector2 = MAKER.position
	_shape(Rect2(at + Vector2(6, 9), MAKER.size), 26.0, Paper.SHADOW)
	# The mouth where the tape comes out, at the top.
	_board.draw_rect(Rect2(at + Vector2(74, -9), Vector2(118, 16)), Color("343d40"))
	_board.draw_rect(Rect2(at + Vector2(84, -14), Vector2(98, 9)), LABEL)
	_shape(MAKER, 26.0, Color("2f383b"))
	_shape(Rect2(at + Vector2(2, 2), MAKER.size - Vector2(4, 7)), 24.0, SHELL)
	_board.draw_line(at + Vector2(28, 4), at + Vector2(MAKER.size.x - 28.0, 4), Color(1, 1, 1, 0.22), 2.0)
	for scratch: Array in [[Vector2(300, 16), Vector2(352, 26)], [Vector2(318, 14), Vector2(341, 20)], [Vector2(12, 250), Vector2(20, 296)]]:
		_board.draw_line(at + scratch[0], at + scratch[1], Color(1, 1, 1, 0.16), 1.0, true)
	# The screen.
	var screen := Rect2(at + SCREEN.position, SCREEN.size)
	_board.draw_rect(screen.grow(9.0), Color("262d30"))
	_board.draw_rect(screen, LCD)
	_board.draw_rect(Rect2(screen.position, Vector2(screen.size.x, 5)), Color(0, 0, 0, 0.16))
	for key: String in ["name", "phone"]:
		var y: float = screen.position.y + (31.0 if key == "name" else 71.0)
		var here: bool = _typing == _fields[key]
		if here:
			_board.draw_rect(Rect2(screen.position.x + 4.0, y - 24.0, 66, 32), Color(LCD_INK, 0.85))
		_board.draw_string(Paper.ui_font(), Vector2(screen.position.x + 11.0, y - 1.0), _word(key), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LCD if here else LCD_INK)
	_board.draw_line(screen.position + Vector2(6, 44), screen.position + Vector2(screen.size.x - 6.0, 44), Color(LCD_INK, 0.25), 1.0)
	for key: String in _keys:
		_draw_key(key)


func _draw_key(key: String) -> void:
	var rect: Rect2 = _keys[key]
	var pressed: bool = _down == key
	if not pressed:
		_shape(Rect2(rect.position + Vector2(0, 3), rect.size), 5.0, Color("262d30"))
	rect.position.y += 2.0 if pressed else 0.0
	_shape(rect, 5.0, Color("d9d6cb") if _over == key else Color("c4c2b8"))
	var text: String = _word(key) if key.length() > 1 else key
	var letters: int = 15 if key.length() > 1 else 18
	var wide: float = _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	# The keys that are used most have lost some of their ink.
	_board.draw_string(_bold, Vector2(rect.get_center().x - wide * 0.5, rect.get_center().y + 6.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters,
			Color(Paper.MARKER_BLACK, 0.55 if "AE0".contains(key) else 0.9))


func _shape(rect: Rect2, corner: float, colour: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(int(corner))
	_board.draw_style_box(style, rect)
