class_name PhoneListSheet
extends "res://ui/sheets/loose_sheet.gd"
## The mobile phone held up close, with those who can be called now in its display. The line that is marked is the one the green key calls. The mouse, the arrow keys
## and Enter all do.

signal called(id: String)

const SIZE := Vector2(470, 800)
const BODY := Rect2(30, 8, 410, 784)
const GLASS := Rect2(62, 74, 346, 262)
const DOT := 3.45
const ROWS_AT := 4                    ## dots from the top of the display
const ROW := 19                       ## dots for each of them: a name and what it is about
const PAINT := Color("2e4034")
const BARE := Color("8f948a")
const LIT := Color("95a76c")
const INK := Color("20271c")
const KEY := Color("cfd3c2")

var _board: Board
var _rows: Array[Button] = []
var _entries: Array = []
var _on: int = 0
var _call: Button


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	tilt_degrees = 1.1
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_phone)
	content.add_child(_board)
	_call = Button.new()
	bare(_call)
	_call.position = Vector2(66, 372)
	_call.size = Vector2(96, 54)
	_call.tooltip_text = ""
	_call.focus_mode = Control.FOCUS_NONE
	_call.pressed.connect(func() -> void: _choose(_on))
	_board.add_child(_call)
	# The key in the middle goes up and down in the list: its upper half and its lower.
	for way: int in [-1, 1]:
		var key := Button.new()
		bare(key)
		key.position = Vector2(186, 366 + (30 if way == 1 else 0))
		key.size = Vector2(98, 30)
		key.focus_mode = Control.FOCUS_NONE
		key.pressed.connect(func() -> void: _mark(clampi(_on + way, 0, _entries.size() - 1)))
		_board.add_child(key)


## `entries` is [{"id", "name", "about"}], in the order they stand.
func show_list(entries: Array) -> void:
	for row: Button in _rows:
		row.queue_free()
	_rows.clear()
	_entries = entries
	_on = 0
	for i: int in entries.size():
		var row := Button.new()
		bare(row)
		row.position = GLASS.position + Vector2(6, (ROWS_AT + ROW * i) * DOT)
		row.size = Vector2(GLASS.size.x - 12, ROW * DOT)
		row.mouse_entered.connect(_mark.bind(i))
		row.focus_entered.connect(_mark.bind(i))
		row.pressed.connect(_choose.bind(i))
		_board.add_child(row)
		_rows.append(row)
	_first_focus = _rows[0]
	_board.queue_redraw()
	refit()
	open_sheet()


func _mark(row: int) -> void:
	_on = row
	_board.queue_redraw()


func _choose(row: int) -> void:
	if not is_double_click():
		called.emit(str(_entries[row]["id"]))


## Where somebody's line is on the screen, for whoever looks for it.
func row_of(id: String) -> Button:
	for i: int in _entries.size():
		if str(_entries[i]["id"]) == id:
			return _rows[i]
	return null


func _draw_phone() -> void:
	var round_box := StyleBoxFlat.new()
	round_box.corner_radius_top_left = 74
	round_box.corner_radius_top_right = 70
	round_box.corner_radius_bottom_left = 92
	round_box.corner_radius_bottom_right = 96
	round_box.bg_color = Color(0, 0, 0, 0.30)
	_board.draw_style_box(round_box, Rect2(BODY.position + Vector2(8, 11), BODY.size))
	round_box.bg_color = BARE.darkened(0.35)
	_board.draw_style_box(round_box, BODY)
	round_box.bg_color = PAINT
	_board.draw_style_box(round_box, BODY.grow_individual(-5, -4, -7, -6))
	# Where a thumb and a pocket have been, the paint is gone.
	var luck := RandomNumberGenerator.new()
	luck.seed = 130
	for i: int in 46:
		var side: float = BODY.position.x + 8.0 if i % 3 != 0 else BODY.end.x - 11.0
		var at := Vector2(side + luck.randf_range(-3, 4), luck.randf_range(360, 740))
		_board.draw_circle(at, luck.randf_range(1.0, 3.6), Color(BARE, luck.randf_range(0.35, 0.8)))
	for i: int in 9:
		_board.draw_circle(Vector2(196 + (i % 5) * 19, 24 + (i / 5) * 11), 3.4, Color("141a16"))
	_board.draw_string(Paper.ui_font(), Vector2(190, 56), "Lärka 130", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("b9beac"))
	var frame := StyleBoxFlat.new()
	frame.set_corner_radius_all(16)
	frame.bg_color = Color("171c18")
	_board.draw_style_box(frame, GLASS.grow(13))
	_board.draw_rect(GLASS, LIT)
	_board.draw_rect(Rect2(GLASS.position, Vector2(GLASS.size.x, 7)), Color(0, 0, 0, 0.12))
	for i: int in _entries.size():
		var top: int = ROWS_AT + ROW * i
		if i == _on:
			_board.draw_rect(Rect2(GLASS.position + Vector2(6, (top - 1) * DOT), Vector2(GLASS.size.x - 12, (ROW - 1) * DOT)), INK)
		var ink: Color = LIT if i == _on else INK
		_dots(str(_entries[i]["name"]).to_upper(), Vector2i(4, top + 1), ink)
		_dots(str(_entries[i]["about"]).to_upper(), Vector2i(10, top + 9), Color(ink, 0.80))
	_keys()


## Letters of dots, as in the display of the phone on the desk.
func _dots(text: String, at: Vector2i, ink: Color) -> void:
	var x: int = at.x
	for letter: String in text:
		var columns: Array = MobileView.LETTERS.get(letter, [0, 0, 0])
		for bits: int in columns:
			for y: int in 7:
				if bits & (1 << y):
					_board.draw_rect(Rect2(GLASS.position + Vector2(x, at.y + y) * DOT, Vector2(DOT - 0.5, DOT - 0.5)), ink)
			x += 1
		x += 1


func _keys() -> void:
	var cap := StyleBoxFlat.new()
	cap.set_corner_radius_all(20)
	cap.bg_color = Color("4f7a4a")
	_board.draw_style_box(cap, Rect2(66, 372, 96, 46))
	cap.bg_color = Color("8a3b34")
	_board.draw_style_box(cap, Rect2(308, 374, 96, 46))
	cap.bg_color = Color("9da392")
	_board.draw_style_box(cap, Rect2(186, 366, 98, 60))
	# The handset, up on the green one and down on the red one.
	for key: Array in [[Vector2(114, 396), -0.5, Color("e6ead9")], [Vector2(356, 397), 2.3, Color("f0dcd4")]]:
		_board.draw_set_transform(key[0], key[1])
		_board.draw_arc(Vector2(0, 7), 16, PI * 1.15, PI * 1.85, 14, key[2], 5.0, true)
		_board.draw_circle(Vector2(-14, 1), 5.0, key[2])
		_board.draw_circle(Vector2(14, 1), 5.0, key[2])
		_board.draw_set_transform(Vector2.ZERO)
	for way: float in [-1.0, 1.0]:
		_board.draw_colored_polygon(PackedVector2Array([Vector2(226, 396 + way * 8), Vector2(244, 396 + way * 8), Vector2(235, 396 + way * 18)]), Color("2b302a"))
	var names: PackedStringArray = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
	var under: PackedStringArray = ["", "abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz", "", "", ""]
	cap.set_corner_radius_all(22)
	for i: int in names.size():
		@warning_ignore("integer_division")
		var row: int = i / 3
		var at := Vector2(74 + (i % 3) * 112, 452 + row * 72) + Vector2(0, 7.0 if i % 3 == 1 else 0.0)
		cap.bg_color = Color("1c241e")
		_board.draw_style_box(cap, Rect2(at + Vector2(0, 4), Vector2(98, 50)))
		cap.bg_color = KEY.darkened(0.05 * float((i * 5) % 3))
		_board.draw_style_box(cap, Rect2(at, Vector2(98, 48)))
		var is_letter: bool = under[i] != ""
		_board.draw_string(Paper.ui_font(), at + Vector2(20 if is_letter else 40, 35), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("23291f"))
		_board.draw_string(Paper.ui_font(), at + Vector2(44, 34), under[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("4c5347"))
