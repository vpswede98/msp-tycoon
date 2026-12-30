class_name SignSheet
extends "res://ui/sheets/loose_sheet.gd"
## What goes on the shop window. Gittan's daughter has hung up a paper with one box for each letter, and has
## drawn the window over it in chalk as it will look: the firm's name, and under it the line that the player
## writes. It is painted the day after. The host decides whether the line can be painted.

signal sign_requested(text: String)

const Letters := preload("res://ui/sheets/firm_name_sheet.gd")
const SIZE := Vector2(980, 660)
const MOST := 28
const SIGNS := " -&.,':+"
const GLASS := Rect2(70, 62, 840, 280)

var _board: Board
var _boxes: Letters.LetterBoxes
var _count: Label
var _said: Label
var _give: Button
var _words: Dictionary = {}
var _firm_name: String = ""
var _started: bool = false
var _left_out: bool = false      ## more was typed than there is room for
var _brush: SystemFont
var _thin_brush: SystemFont


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	# One brush for the name and a thinner one for the line, held the same way.
	_brush = SystemFont.new()
	_brush.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	_brush.font_italic = true
	_thin_brush = _brush.duplicate() as SystemFont
	_brush.font_weight = 700
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_paper)
	content.add_child(_board)
	_boxes = Letters.LetterBoxes.new()
	_boxes.count = MOST
	_boxes.signs = SIGNS
	_boxes.position = Vector2(70, 424)
	_boxes.size = Vector2(841, 50)
	_boxes.text_changed.connect(_on_typed)
	_boxes.text_submitted.connect(func(_text: String) -> void: _on_give())
	_boxes.refused.connect(func(sign_text: String) -> void: _say(_word("letter", {"sign": sign_text}), true))
	_boxes.filled.connect(_on_full)
	_board.add_child(_boxes)
	_count = Label.new()
	_count.theme_type_variation = "HandSmall"
	_count.position = Vector2(760, 390)
	_count.size = Vector2(150, 30)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_board.add_child(_count)
	_said = make_text("", "Problem")
	_said.position = Vector2(70, 486)
	_said.size = Vector2(840, 60)
	_board.add_child(_said)
	_give = make_button("", "tick")
	_give.position = Vector2(70, 580)
	_give.pressed.connect(_on_give)
	_board.add_child(_give)
	_first_focus = _boxes


## Show the paper and open the sheet. `state` is the host's state: "name" of the firm, and from firm.office
## "sign", the line that was left last, or "", and "sign_day", the day it is painted, or -1.
func show_sign(state: Dictionary) -> void:
	_words = page_words("sign")
	var firm: Dictionary = state.get("firm", {}) as Dictionary
	var office: Dictionary = firm.get("office", {}) as Dictionary
	_firm_name = str(firm.get("name", ""))
	_left_out = _left_out and is_open
	_give.text = _word("give")
	# What is being written stays when the sheet is put away and taken out again.
	if not _started or (not is_open and str(office.get("sign", "")) != ""):
		_started = true
		_boxes.write(str(office.get("sign", "")))
	_show_count()
	if str(office.get("sign", "")) != "" and _boxes.text.strip_edges() == str(office["sign"]):
		_say(_word("painted_tomorrow"), false)
	elif not is_open:
		_say("", false)
	refit()
	open_sheet()
	_boxes.caret_column = _boxes.text.length()


## The host's answer: {"ok", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	if bool(reply.get("ok", false)):
		_say(_word("painted_short", {"max": MOST}) if _left_out else _word("painted_tomorrow"), _left_out)
	else:
		_say(str(reply.get("text", "")), true)
		_boxes.grab_focus()


func _on_typed(_text: String) -> void:
	_show_count()
	_left_out = _left_out and _boxes.text.length() >= MOST
	if not _left_out:
		_say("", false)


func _on_full() -> void:
	_left_out = true
	_say(_word("full", {"max": MOST}), true)


func _on_give() -> void:
	if not is_double_click():
		sign_requested.emit(_boxes.text.strip_edges())


func _show_count() -> void:
	_count.text = _word("count", {"count": _boxes.text.strip_edges().length(), "max": MOST})
	_board.queue_redraw()


func _say(text: String, problem: bool) -> void:
	_said.text = text
	_said.theme_type_variation = "Problem" if problem else "HandSmall"


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


# ---------------------------------------------------------------------------
# Drawing

## Brown paper of the kind that covers the window, a piece torn off the same roll.
func _draw_paper() -> void:
	var edge: PackedVector2Array = Pen.torn(Vector2(6, 22), Vector2(SIZE.x - 8.0, 28), 4.0, 33)
	var paper: PackedVector2Array = edge.duplicate()
	paper.append_array(PackedVector2Array([Vector2(SIZE.x - 4.0, SIZE.y - 12.0), Vector2(2, SIZE.y - 8.0)]))
	var shade := PackedVector2Array()
	for at: Vector2 in paper:
		shade.append(at + Vector2(5, 7))
	_board.draw_colored_polygon(shade, Paper.SHADOW)
	_board.draw_colored_polygon(paper, Color("cdb189"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i: int in 170:
		var at := Vector2(rng.randf_range(12, SIZE.x - 60.0), rng.randf_range(36, SIZE.y - 20.0))
		_board.draw_line(at, at + Vector2(rng.randf_range(10, 44), rng.randf_range(-1, 1)), Color(0.42, 0.29, 0.14, rng.randf_range(0.05, 0.14)), 1.0)
	paper.append(paper[0])
	_board.draw_polyline(paper, Paper.PENCIL, 1.0, true)
	for tape: Array in [[Vector2(62, 24), -8.0], [Vector2(SIZE.x - 66.0, 30), 6.0]]:
		_board.draw_set_transform(tape[0], deg_to_rad(tape[1]))
		_board.draw_rect(Rect2(-46, -15, 92, 30), Color(Paper.TAPE, 0.9))
		_board.draw_rect(Rect2(-46, -15, 92, 30), Color(0.3, 0.25, 0.1, 0.35), false, 1.0)
	_board.draw_set_transform(Vector2.ZERO)
	_draw_window()
	Pen.write(_board, Vector2(70, 412), _word("ask"), 30, Pen.INK_BLACK, "marker")


## The window in felt pen, with the bars where they are, and white paint for the letters.
func _draw_window() -> void:
	_board.draw_rect(GLASS, Color("39464b"))
	for shine: float in [90.0, 124.0, 610.0]:
		_board.draw_colored_polygon(PackedVector2Array([GLASS.position + Vector2(shine + 70.0, 0), GLASS.position + Vector2(shine + 92.0, 0),
				GLASS.position + Vector2(shine - 28.0, GLASS.size.y), GLASS.position + Vector2(shine - 50.0, GLASS.size.y)]), Color(1, 1, 1, 0.045))
	Pen.box(_board, GLASS, Pen.INK_BLACK, 5.0, 21)
	Pen.box(_board, GLASS.grow(9.0), Pen.INK_BLACK, 2.5, 22)
	var white := Color("f3eedd")
	_paint(_brush, _firm_name, GLASS.position.y + 132.0, 74, white)
	var line: String = _boxes.text.strip_edges()
	if line != "":
		_paint(_thin_brush, line, GLASS.position.y + 214.0, 38, white)
	else:
		# Where it will be: the chalk lines she writes between.
		for y: float in [184.0, 222.0]:
			_board.draw_dashed_line(GLASS.position + Vector2(150, y), GLASS.position + Vector2(GLASS.size.x - 150.0, y), Color(white, 0.4), 1.5, 9.0)


func _paint(font: Font, text: String, y: float, largest: int, ink: Color) -> void:
	var letters: int = largest
	var room: float = GLASS.size.x - 70.0
	while letters > 16 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
		letters -= 1
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	_board.draw_string(font, Vector2(GLASS.get_center().x - wide * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
