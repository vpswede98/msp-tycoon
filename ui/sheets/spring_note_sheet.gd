class_name SpringNoteSheet
extends "res://ui/sheets/loose_sheet.gd"
## The note for the window as it lies on the desk, and beside it the player's own sums on the back of an old envelope: what somebody costs, and what it is to go oneself.
## Under each of the two is what can be done about it. The host decides whether it can.

signal chosen(what: String)

const SIZE := Vector2(1120, 720)
const NOTE_AT := Rect2(24, 44, 444, 630)
const SUMS_AT := Rect2(512, 60, 584, 610)
const WRITTEN := 27

var _board: Board
var _drawing: SpringDrawing
var _somebody: Label
var _myself: Label
var _hang: Button
var _skip: Button
var _problem: Label
var _line_at: float = 400.0
var _up_does: String = "hang"            ## what the upper button is for


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_papers)
	content.add_child(_board)
	_somebody = _written(Rect2(SUMS_AT.position + Vector2(40, 34), Vector2(SUMS_AT.size.x - 76, 230)))
	_hang = make_button("", "tick")
	_hang.position = SUMS_AT.position + Vector2(40, 276)
	_hang.pressed.connect(func() -> void: _choose(_up_does))
	_board.add_child(_hang)
	_myself = _written(Rect2(SUMS_AT.position + Vector2(40, 356), Vector2(SUMS_AT.size.x - 76, 120)))
	_skip = make_button("")
	_skip.position = SUMS_AT.position + Vector2(40, 490)
	_skip.pressed.connect(_choose.bind("skip"))
	_board.add_child(_skip)
	_problem = make_text("", "Problem")
	_problem.position = SUMS_AT.position + Vector2(40, 546)
	_problem.size = Vector2(SUMS_AT.size.x - 76, 50)
	_board.add_child(_problem)


func _written(where: Rect2) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", Pen.hand("player"))
	label.add_theme_font_size_override("font_size", WRITTEN)
	label.add_theme_color_override("font_color", Pen.INK_BLUE)
	label.add_theme_constant_override("line_spacing", -2)
	label.position = where.position
	label.size = where.size
	_board.add_child(label)
	return label


## `its` is firm.spring in the state, and `costs` what the host has worked out: {"somebody", "nobody"}.
## `can_wait` is so when those who have come can be told no and the note stays up for somebody else.
func show_note(its: Dictionary, costs: Dictionary, is_up: bool, can_wait: bool = false) -> void:
	var words: Dictionary = SpringJob.words("note")
	if _drawing != null:
		_drawing.queue_free()
	_drawing = SpringDrawing.make("note", SpringDrawing.A5, {"text": str(its["note_text"])}, Color("ece7d6"))
	_drawing.scale = Vector2.ONE * NOTE_AT.size.y / _drawing.size.y
	_drawing.position = NOTE_AT.position + Vector2(10, 0)
	_drawing.rotation = deg_to_rad(-0.9)
	_board.add_child(_drawing)
	_somebody.text = str(costs["somebody"])
	_myself.text = str(costs["nobody"])
	_hang.visible = not is_up or can_wait
	_hang.text = str(words["hang"]) if not is_up else str(words["none_of_them"])
	_up_does = "nobody" if is_up else "hang"
	_skip.text = str(words["take_down" if is_up else "skip"])
	_lay_out()
	_problem.text = ""
	_first_focus = _hang if _hang.visible else _skip
	refit()
	open_sheet()


## The sums take the room they need, the buttons stand right under them, and the line lies between the two ways.
func _lay_out() -> void:
	var x: float = SUMS_AT.position.x + 40.0
	var y: float = SUMS_AT.position.y + 30.0
	for one: Array in [[_somebody, _hang], [_myself, _skip]]:
		var label := one[0] as Label
		var button := one[1] as Button
		var wide: float = SUMS_AT.size.x - 76.0
		var high: float = label.get_theme_font("font").get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, wide, WRITTEN).y
		label.position = Vector2(x, y)
		label.size = Vector2(wide, high)
		y += high + 4.0
		if button.visible:
			button.position = Vector2(x, y)
			y += 50.0
		if label == _somebody:
			_line_at = y + 12.0
			y += 28.0
	_problem.position = Vector2(x, y + 2.0)
	_board.queue_redraw()


func show_result(reply: Dictionary) -> void:
	_problem.text = str(reply.get("text", ""))


func _choose(what: String) -> void:
	if not is_double_click():
		chosen.emit(what)


func _draw_papers() -> void:
	_board.draw_set_transform(NOTE_AT.position + Vector2(16, 9), deg_to_rad(-0.9))
	_board.draw_rect(Rect2(Vector2.ZERO, NOTE_AT.size), Color(0, 0, 0, 0.28))
	_board.draw_set_transform(Vector2.ZERO)
	# The back of an envelope that has been slit open: brown, with its seams.
	var at: Rect2 = SUMS_AT
	var paper: PackedVector2Array = Pen.torn(at.position, Vector2(at.end.x, at.position.y + 5), 5.0, 71)
	paper.append_array(PackedVector2Array([at.end + Vector2(-3, -2), Vector2(at.position.x + 4, at.end.y)]))
	var shade := PackedVector2Array()
	for point: Vector2 in paper:
		shade.append(point + Vector2(5, 8))
	_board.draw_colored_polygon(shade, Color(0, 0, 0, 0.28))
	_board.draw_colored_polygon(paper, Color("dccfae"))
	_board.draw_line(Vector2(at.position.x + 14, at.position.y + 20), Vector2(at.position.x + 15, at.end.y - 8), Color(0.35, 0.26, 0.14, 0.28), 2.0, true)
	Pen.line(_board, PackedVector2Array([Vector2(at.position.x + 40, _line_at), Vector2(at.end.x - 60, _line_at - 4.0)]), Pen.INK_BLUE, 2.2, 17)
