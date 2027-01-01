class_name OwnPayLine
extends HBoxContainer
## The line at the foot of the cash book where the player decides about their own pay. Two boxes are drawn after it, and one of them has a tick in it. It shows what the host
## says, and asks.

signal asked(wants: bool)

const Paper := preload("res://ui/paper_theme.gd")
const BOX := 26.0
const RULE_ROOM := 10.0

var _what: Label
var _how: Label
var _boxes: Dictionary[String, Button] = {}
var _answer: String = ""


func _init() -> void:
	add_theme_constant_override("separation", 26)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(text)
	_what = Label.new()
	_what.theme_type_variation = "Hand"
	text.add_child(_what)
	_how = Label.new()
	_how.theme_type_variation = "Small"
	text.add_child(_how)
	for answer: String in [OwnPay.YES, OwnPay.NO]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for box: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			button.add_theme_stylebox_override(box, StyleBoxEmpty.new())
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: asked.emit(answer == OwnPay.YES))
		button.draw.connect(_draw_box.bind(button, answer))
		add_child(button)
		_boxes[answer] = button


## `pay` is firm.spring.pay in the state, or {} when there is no such line in the book.
func show_pay(pay: Dictionary) -> void:
	visible = not pay.is_empty()
	if pay.is_empty():
		return
	_answer = str(pay["answer"])
	_what.text = str(pay["line"])
	_how.text = str(pay["how"])
	for answer: String in _boxes:
		var button: Button = _boxes[answer]
		button.set_meta("text", str(pay[answer]))
		button.custom_minimum_size = Vector2(BOX + 12.0 + Paper.hand_font().get_string_size(str(pay[answer]), HORIZONTAL_ALIGNMENT_LEFT, -1, Paper.SIZE_HAND).x + 6.0, 44.0)
		button.queue_redraw()


## The box of "yes" or "no".
func box(answer: String) -> Button:
	return _boxes[answer]


func _draw_box(button: Button, answer: String) -> void:
	var at := Vector2(1.0, (button.size.y - BOX) * 0.5)
	var is_near: bool = button.is_hovered() or button.has_focus()
	Pen.box(button, Rect2(at, Vector2(BOX, BOX)), Pen.GRAPHITE, 2.6 if is_near else 1.4, 60 + answer.length())
	if answer == _answer:
		Pen.tick(button, at + Vector2(3.0, 2.0), BOX + 2.0, Pen.INK_BLUE, 3.4)
	var line: Vector2 = Vector2(BOX + 12.0, button.size.y * 0.5 + float(Paper.SIZE_HAND) * 0.34)
	button.draw_string(Paper.hand_font(), line, str(button.get_meta("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, Paper.SIZE_HAND, Paper.MARKER_BLACK)


## A rule over it, so that it is not one of the lines of the book.
func _draw() -> void:
	draw_line(Vector2(0, 0), Vector2(size.x, 0), Paper.PENCIL, 1.0)
