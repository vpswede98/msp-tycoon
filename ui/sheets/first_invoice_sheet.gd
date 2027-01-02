class_name FirstInvoiceSheet
extends "res://ui/sheets/loose_sheet.gd"
## One of our blank invoices on the table, with his pad beside it. The player fills it in with him: who is to pay, for what, the hours, the price and how long they have.
## The sum is worked out as it is written. What does not agree with the pad is said by the host.

signal written(to: String, what: String, hours: int, each: int, days: int)

const SIZE := Vector2(1240, 780)
const PAD_AT := Rect2(20, 70, 430, 606)
const FORM_AT := Rect2(490, 14, 730, 752)
const INNER := 44.0

var _words: Dictionary = {}
var _board: Board
var _pad: BillDrawing
var _to: OptionButton
var _what: LineEdit
var _hours: LineEdit
var _each: LineEdit
var _sum: Label
var _days: Array[Button] = []
var _offers: Array = []
var _write: Button
var _problem: Label
var _fields: Dictionary[String, Control] = {}


func _init() -> void:
	super()
	_words = Bill.words()["bag"]["invoice"]
	sheet_size = SIZE + Vector2(16, 0)
	tilt_degrees = -0.4
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_form)
	content.add_child(_board)
	var labels: Dictionary = _words["labels"]
	var wide: float = FORM_AT.size.x - INNER * 2.0
	_offers = Bill.value("invoice")["offers"]
	_to = OptionButton.new()
	for offer: String in _offers:
		_to.add_item(str(_words["offers"][offer]))
	_to.select(-1)     # nobody is chosen for the player
	_place("to", _to, 104, wide)
	_what = LineEdit.new()
	_what.max_length = 60
	_place("what", _what, 194, wide)
	_hours = _number("hours", 284, 0.0)
	_each = _number("each", 284, 300.0)
	_label(str(labels["sum"]), 374, 0.0)
	_sum = Label.new()
	_sum.add_theme_font_override("font", Pen.hand("player"))
	_sum.add_theme_font_size_override("font_size", 34)
	_sum.add_theme_color_override("font_color", Pen.INK_BLUE)
	_sum.position = FORM_AT.position + Vector2(INNER, 398)
	_sum.size = Vector2(wide, 40)
	_board.add_child(_sum)
	_label(str(labels["days"]), 464, 0.0)
	var group := ButtonGroup.new()
	var at: float = 0.0
	for days: Variant in Bill.value("invoice")["days"]:
		var box := CheckBox.new()
		box.text = str(_words["days"]).format({"days": int(days)})
		box.button_group = group
		box.position = FORM_AT.position + Vector2(INNER + at, 490)
		box.set_meta("days", int(days))
		box.name = "Days_%d" % int(days)
		_board.add_child(box)
		_days.append(box)
		at += 180.0
	_write = make_button(str(_words["button"]), "tick")
	_write.position = FORM_AT.position + Vector2(INNER, 562)
	_write.name = "Write"
	_write.pressed.connect(_on_write)
	_board.add_child(_write)
	_problem = make_text("", "Problem")
	_problem.position = FORM_AT.position + Vector2(INNER, 632)
	_problem.size = Vector2(wide, 90)
	_board.add_child(_problem)
	_first_focus = _to


func _label(text: String, y: float, x: float) -> void:
	var label: Label = make_text(text, "Small")
	label.position = FORM_AT.position + Vector2(INNER + x, y)
	label.size = Vector2(280, 24)
	_board.add_child(label)


func _place(id: String, control: Control, y: float, wide: float, x: float = 0.0) -> void:
	_label(str(_words["labels"][id]), y, x)
	control.name = id.capitalize()
	control.position = FORM_AT.position + Vector2(INNER + x, y + 26)
	control.size = Vector2(wide, 40)
	control.custom_minimum_size = Vector2(wide, 40)
	_board.add_child(control)
	_fields[id] = control


func _number(id: String, y: float, x: float) -> LineEdit:
	var edit := LineEdit.new()
	edit.max_length = 5
	edit.text_changed.connect(func(text: String) -> void:
		var only: String = ""
		for letter: String in text:
			only += letter if letter.is_valid_int() else ""
		if only != text:
			edit.text = only
			edit.caret_column = only.length()
		_work_out())
	_place(id, edit, y, 240.0, x)
	return edit


## `lines` is what stands on his pad. What has been filled in stays when it is opened again.
func show_form(lines: Array) -> void:
	if _pad == null:
		_pad = BillDrawing.drawn("pad", BillDrawing.PAD, {"lines": lines}, Color("e8e2cf"))
		_pad.scale = Vector2.ONE * PAD_AT.size.y / _pad.size.y
		_pad.position = PAD_AT.position
		_pad.rotation = deg_to_rad(-1.6)
		_board.add_child(_pad)
	_problem.text = ""
	_work_out()
	refit()


func _work_out() -> void:
	var sum: int = int(_hours.text) * int(_each.text)
	_sum.text = Paper.kr(sum) if sum > 0 else ""


func _on_write() -> void:
	if is_double_click():
		return
	var days: int = 0
	for box: Button in _days:
		if box.button_pressed:
			days = int(box.get_meta("days"))
	if days == 0 and _to.selected >= 0 and _what.text != "" and _hours.text != "" and _each.text != "":
		_problem.text = str(_words["no_days"])
		return
	written.emit(str(_offers[_to.selected]) if _to.selected >= 0 else "", _what.text, int(_hours.text), int(_each.text), days)


func show_result(reply: Dictionary) -> void:
	_problem.text = str(reply.get("text", ""))
	var field: String = str(reply.get("field", ""))
	if _fields.has(field):
		_fields[field].grab_focus()


func _draw_form() -> void:
	_board.draw_rect(Rect2(PAD_AT.position + Vector2(16, 14), PAD_AT.size), Color(0, 0, 0, 0.24))
	_board.draw_rect(Rect2(FORM_AT.position + Vector2(6, 9), FORM_AT.size), Color(0, 0, 0, 0.28))
	_board.draw_rect(FORM_AT, Color("f0ede2"))
	_board.draw_string(Paper.ui_font(), FORM_AT.position + Vector2(INNER, 60), str(_words["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color("2a2826"))
	_board.draw_string(Paper.ui_font(), FORM_AT.position + Vector2(INNER, 88), str(Bill.value("names")["his_firm"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("2a2826"))
	# Torn off its pad, along the holes.
	for i: int in 60:
		_board.draw_circle(FORM_AT.position + Vector2(8.0 + 12.2 * float(i), 1.0), 2.4, Color(0.12, 0.10, 0.08, 0.5))
