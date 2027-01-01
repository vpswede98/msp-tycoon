class_name RotaSheet
extends "res://ui/sheets/loose_sheet.gd"
## The paper with the seven days as it hangs in the office, and beside it a leaf with everybody who could have the phone at night: what each says, and what it costs. The name
## under the mouse stands on the paper in pencil until it is chosen. The host decides whether it can be.

signal chosen(who: String)

const SIZE := Vector2(1204, 836)
const PAPER_AT := Rect2(20, 28, 548, 775)
const LEAF_AT := Vector2(620, 40)
const WIDE := 560.0
const WHITE := Color("ebe8df")
const LEAF := Color("efe6c9")
const NAME_SIZE := 30

## who -> the button. For the tests.
var buttons: Dictionary = {}

var _board: Board
var _drawing: PhoneDrawing
var _leaf: PanelContainer
var _rows: VBoxContainer
var _result: Label
var _problem: Label


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_shadows)
	content.add_child(_board)
	_leaf = PanelContainer.new()
	_leaf.add_theme_stylebox_override("panel", Paper.flat(LEAF, Color(Paper.PENCIL, 0.35), Vector4i(1, 1, 1, 1), 24.0, 16.0))
	_leaf.position = LEAF_AT
	_leaf.custom_minimum_size.x = WIDE
	_leaf.resized.connect(_board.queue_redraw)
	_board.add_child(_leaf)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_leaf.add_child(column)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 9)
	column.add_child(_rows)
	_result = make_text("")
	column.add_child(_result)
	_problem = make_text("", "Problem")
	column.add_child(_problem)


func _draw_shadows() -> void:
	_board.draw_set_transform(PAPER_AT.position + Vector2(7, 10), deg_to_rad(0.5))
	_board.draw_rect(Rect2(Vector2.ZERO, PAPER_AT.size), Color(0, 0, 0, 0.30))
	_board.draw_set_transform(Vector2.ZERO)
	_board.draw_rect(Rect2(_leaf.position + Vector2(5, 7), _leaf.size), Color(0, 0, 0, 0.28))


## `its` is the paper as the state has it: see PhoneRota.snapshot().
func show_rota(its: Dictionary) -> void:
	if _drawing != null:
		_drawing.queue_free()
	_drawing = PhoneDrawing.of("rota", PhoneDrawing.ROTA, its.duplicate(), WHITE)
	_drawing.scale = Vector2.ONE * PAPER_AT.size.y / _drawing.size.y
	_drawing.position = PAPER_AT.position
	_drawing.rotation = deg_to_rad(0.5)
	_board.add_child(_drawing)
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	buttons.clear()
	var words: Dictionary = PhoneWeek.words()["rota"]
	for one: Dictionary in its["options"]:
		if _rows.get_child_count() > 0:
			_rows.add_child(HSeparator.new())
		_rows.add_child(_row(one, words, not bool(its["asks"]) and str(its["now"]) == str(one["id"])))
	_tell("", "")
	_first_focus = null        # nobody chooses a name who only wants to put the paper away
	refit()


func _row(one: Dictionary, words: Dictionary, has_it: bool) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	row.add_child(top)
	var called := Label.new()
	called.text = str(one["name"])
	called.add_theme_font_override("font", Pen.hand("pen"))
	called.add_theme_font_size_override("font_size", NAME_SIZE)
	called.add_theme_color_override("font_color", Pen.INK_BLACK)
	called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(called)
	if has_it:
		var now := Label.new()
		now.text = str(words["now"])
		top.add_child(now)
	elif bool(one["can"]):
		var who: String = str(one["id"])
		var button: Button = make_button(str(one["calls"])) if str(one["calls"]) != "" else make_button(str(words["choose"]), "tick")
		button.pressed.connect(func() -> void:
			if not is_double_click():
				chosen.emit(who))
		button.mouse_entered.connect(_pencil.bind(str(one["writes"])))
		button.focus_entered.connect(_pencil.bind(str(one["writes"])))
		button.mouse_exited.connect(_pencil.bind(""))
		button.focus_exited.connect(_pencil.bind(""))
		top.add_child(button)
		buttons[who] = button
	if str(one["says"]) != "":
		row.add_child(make_text(str(one["says"])))
	row.add_child(make_text(str(one["cost"])))
	return row


func _pencil(written: String) -> void:
	if is_instance_valid(_drawing):
		_drawing.words["pencil"] = written
		_drawing.queue_redraw()


func _tell(result: String, problem: String) -> void:
	_result.text = result
	_result.visible = result != ""
	_problem.text = problem
	_problem.visible = problem != ""


func show_result(reply: Dictionary) -> void:
	var text: String = str(reply.get("text", ""))
	if bool(reply.get("ok", false)):
		_tell(text, "")
	else:
		_tell("", text)
	refit()
