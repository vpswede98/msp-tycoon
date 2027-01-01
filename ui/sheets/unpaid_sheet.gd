class_name UnpaidSheet
extends "res://ui/sheets/loose_sheet.gd"
## The paper from the hook, held up: who has not paid, for what, and under that what can be done about it. Each way stands with what it costs. None of them is marked as
## better than another. What has been done is written on the paper as it is done.

signal chosen(way: String)

const SIZE := Vector2(1040, 720)
const PAPER := Rect2(20, 10, 1000, 696)
const LEFT := 62.0
const WIDE := 880.0

var _board: Board
var _heading: Label
var _lines: Label
var _rows: VBoxContainer
var _problem: Label
var _sure: String = ""          ## the way that has been chosen once, and is asked about before it is done
var _its: Dictionary = {}


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	tilt_degrees = 0.5
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_paper)
	content.add_child(_board)
	_heading = _hand(Rect2(LEFT, 42, WIDE, 44), 36, Pen.INK_BLACK, "pen")
	_lines = _hand(Rect2(LEFT, 96, WIDE, 170), 27, Pen.INK_BLUE, "player")
	_rows = VBoxContainer.new()
	_rows.position = Vector2(LEFT, 292)
	_rows.size = Vector2(WIDE, 340)
	_rows.add_theme_constant_override("separation", 9)
	_board.add_child(_rows)
	_problem = make_text("")
	_problem.position = Vector2(LEFT, 640)
	_problem.size = Vector2(WIDE, 56)
	_board.add_child(_problem)


func _hand(where: Rect2, high: int, ink: Color, whose: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", Pen.hand(whose))
	label.add_theme_font_size_override("font_size", high)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("line_spacing", -4)
	label.position = where.position
	label.size = where.size
	_board.add_child(label)
	return label


## `its` is firm.spring.bill in the state.
func show_paper(its: Dictionary) -> void:
	_its = its
	_heading.text = str(its["paper"]["heading"])
	_lines.text = "\n".join(PackedStringArray(its["paper"]["lines"]))
	_sure = ""
	_problem.text = ""
	_fill()


func _fill() -> void:
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_first_focus = null
	for way: Dictionary in _its["ways"]:
		_rows.add_child(_row(way))
	refit()


func _row(way: Dictionary) -> Control:
	var id: String = str(way["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var button: Button = make_button(str(way["name"]) if _sure != id else str(Bill.words()["ways"][id]["sure"]).format({"sum": Paper.kr(int(_its["sum"]))}))
	button.name = "Way_" + id
	button.custom_minimum_size = Vector2(372, 0)
	button.disabled = str(way["why"]) != ""
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_choose.bind(id))
	row.add_child(button)
	var cost: Label = make_text(str(way["why"]) if button.disabled else str(way["cost"]))
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.custom_minimum_size = Vector2(460, 0)
	row.add_child(cost)
	if _first_focus == null and not button.disabled:
		_first_focus = button
	return row


func show_result(text: String) -> void:
	_problem.text = text


## What cannot be taken back is asked about once more, on the same button.
func _choose(id: String) -> void:
	if is_double_click():
		return
	if (Bill.words()["ways"][id] as Dictionary).has("sure") and _sure != id:
		_sure = id
		_fill()
		return
	chosen.emit(id)


func _draw_paper() -> void:
	var at: Rect2 = PAPER
	_board.draw_rect(Rect2(at.position + Vector2(6, 9), at.size), Color(0, 0, 0, 0.28))
	_board.draw_rect(at, Color("e9e5d6"))
	var line := Color(0.42, 0.55, 0.68, 0.22)
	for i: int in 31:
		_board.draw_rect(Rect2(at.position.x + 16.0 + 32.0 * float(i), at.position.y, 1.2, at.size.y), line)
	for i: int in 26:
		_board.draw_rect(Rect2(at.position.x, at.position.y + 20.0 + 32.0 * float(i), at.size.x, 1.2), line)
	_board.draw_circle(at.position + Vector2(at.size.x * 0.5, 17), 9.0, Color(0.10, 0.08, 0.06, 0.6))
	Pen.line(_board, PackedVector2Array([Vector2(LEFT, 278), Vector2(LEFT + WIDE - 30, 274)]), Pen.INK_BLACK, 2.0, 23)
