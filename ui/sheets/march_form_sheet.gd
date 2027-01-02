class_name MarchFormSheet
extends "res://ui/sheets/loose_sheet.gd"
## The form from Zeb's school as it lies on the desk. On the first Monday whoever looks after him puts their name on it, and each of those who can has a slip beside the
## form with what it means. A week later it is signed for the first week. The host decides whether it can be.

signal chosen(who: String)

const SIZE := Vector2(1130, 800)
const FORM_AT := Rect2(20, 26, 530, 750)
const SLIPS_AT := Vector2(600, 150)
const WIDE := 500.0
const WHITE := Color("e9e8e3")

var _board: Board
var _drawing: MarchDrawing
var _slips: Array[Control] = []
var _problem: Label
## who -> the button. For the tests.
var buttons: Dictionary = {}


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(func() -> void:
		_board.draw_set_transform(FORM_AT.position + Vector2(7, 11), deg_to_rad(-0.6))
		_board.draw_rect(Rect2(Vector2.ZERO, FORM_AT.size), Color(0, 0, 0, 0.30))
		_board.draw_set_transform(Vector2.ZERO))
	content.add_child(_board)
	_problem = make_text("", "Problem")
	_board.add_child(_problem)


## `its` is the state's march. `hired` is what the one who is employed is called, or "", and `wants` what stands on each slip: {"who": [button, what it means]}.
func show_form(its: Dictionary, written: Dictionary, choices: Array) -> void:
	if _drawing != null:
		_drawing.queue_free()
	_drawing = MarchDrawing.of("form", MarchDrawing.FORM, written, WHITE)
	_drawing.scale = Vector2.ONE * FORM_AT.size.y / _drawing.size.y
	_drawing.position = FORM_AT.position
	_drawing.rotation = deg_to_rad(-0.6)
	_board.add_child(_drawing)
	for slip: Control in _slips:
		slip.queue_free()
	_slips.clear()
	buttons.clear()
	_problem.text = ""
	var y: float = SLIPS_AT.y
	var lean: float = 0.7
	for choice: Dictionary in choices if bool(its["to_sign"]) else []:
		var slip := PanelContainer.new()
		slip.add_theme_stylebox_override("panel", Paper.flat(Paper.PAPER_LIGHT, Color(Paper.PENCIL, 0.35), Vector4i(1, 1, 1, 1), 24.0, 20.0))
		slip.position = Vector2(SLIPS_AT.x + (12.0 if lean < 0.0 else 0.0), y)
		slip.custom_minimum_size.x = WIDE
		slip.size.x = WIDE
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 12)
		slip.add_child(column)
		if str(choice["means"]) != "":
			column.add_child(make_text(str(choice["means"])))
		var button: Button = make_button(str(choice["text"]), "tick")
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(func() -> void:
			if not is_double_click():
				chosen.emit(str(choice["who"])))
		column.add_child(button)
		buttons[str(choice["who"])] = button
		_board.add_child(slip)
		_slips.append(slip)
		y += 176.0
		lean = -lean
	_problem.position = Vector2(SLIPS_AT.x + 6.0, y)
	_problem.size.x = WIDE
	_first_focus = buttons.values()[0] if not buttons.is_empty() else null
	refit()


func show_result(reply: Dictionary) -> void:
	_problem.text = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
