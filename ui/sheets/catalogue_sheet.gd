class_name CatalogueSheet
extends "res://ui/sheets/loose_sheet.gd"
## The catalogue from the auction in Gävle: four stapled pages. Opened, it shows what is sold and what has been found out about it, and turned over it is
## the player's own page: five lines and a pen, where the highest price for each lot is written, or a line drawn through it.
##
## On the evening Jocke comes with it he wants an answer, and that is given at the bottom of it. The sheet only asks.

signal answered(yes: bool)
signal limit_requested(lot: String, kr: int)
signal read_the_fee
signal turned
signal written(with_what: String)      ## "price", "line" or "rubbed": for the sound of it

const Page := preload("res://ui/catalogue_page.gd")
const SIZE := Vector2(1180, 806)
const BACK := Rect2(295, 0, 590, 806)
const ROWS_AT := 196.0
const ROW := 100.0
const NAME_AT := 74.0
const PRICE := Rect2(344, -34, 132, 46)
const READ_AFTER := 2.5          ## seconds with the front in sight, and what stands at the top of it has been read
const NAME_SIZE := 29
const PRICE_SIZE := 34

var side: String = "open"         ## or "back"
var _state: Dictionary = {}
var _its: Dictionary = {}
var _words: Dictionary = {}
var _board: Board
var _front: CataloguePage
var _lots: CataloguePage
var _turn: Button
var _answers: Dictionary[String, Button] = {}
var _fields: Dictionary[String, LineEdit] = {}
var _lines: Dictionary[String, Button] = {}
var _problem: String = ""
var _problem_lot: String = ""
var _seen_for: float = 0.0
var _filling: bool = false


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE + Vector2(0, 60))
	_board.draw.connect(_draw_paper)
	content.add_child(_board)
	_front = Page.new(CataloguePage.Leaf.FRONT)
	_lots = Page.new(CataloguePage.Leaf.LOTS)
	_lots.position = Vector2(590, 0)
	_board.add_child(_front)
	_board.add_child(_lots)
	var over := Board.new(SIZE + Vector2(0, 60))
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over.bind(over))
	_board.add_child(over)
	_board.set_meta("over", over)
	for key: String in ["yes", "no"]:
		_answers[key] = _pen_button(func() -> void: _on_answer(key == "yes"))
	_turn = _pen_button(func() -> void: turn_over())
	for id: String in Auction.lot_ids():
		_make_field(id)
	_header.get_parent().remove_child(_header)
	_board.add_child(_header)
	_header.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_header.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## Something that is written with the pen and can be clicked. What it looks like is drawn by _draw_over().
func _pen_button(on_press: Callable) -> Button:
	var button := Button.new()
	bare(button)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(on_press)
	for change: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		change.connect(_redraw)
	_board.add_child(button)
	return button


func _make_field(id: String) -> void:
	var edit := LineEdit.new()
	edit.max_length = str(int(Auction.value("most"))).length() + 1
	edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edit.context_menu_enabled = false
	edit.keep_editing_on_text_submit = false
	edit.caret_blink = true
	edit.add_theme_font_override("font", Pen.hand("pen"))
	edit.add_theme_font_size_override("font_size", PRICE_SIZE)
	for colour: String in ["font_color", "caret_color", "font_uneditable_color"]:
		edit.add_theme_color_override(colour, Pen.INK_BLUE)
	for box: String in ["normal", "focus", "read_only"]:
		edit.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	edit.focus_entered.connect(func() -> void:
		if edit.editable:
			edit.select_all()
		_redraw())
	edit.focus_exited.connect(func() -> void: _take_price(id))
	edit.text_changed.connect(func(typed: String) -> void: _keep_digits(id, typed))
	edit.text_submitted.connect(func(_text: String) -> void: _go_on_from(id))
	_board.add_child(edit)
	_fields[id] = edit
	_lines[id] = _pen_button(func() -> void: _on_line(id))


# ---------------------------------------------------------------------------

## Show it as it is now and open the sheet. `which` is "open" or "back". `state` is the host's.
func show_catalogue(state: Dictionary, which: String = "open") -> void:
	_words = Auction.words()
	side = which
	_seen_for = 0.0
	_problem = ""
	_take(state)
	_first_focus = null
	if side == "back":
		for id: String in _fields:
			if _fields[id].editable and int(_lot(id)["limit"]) == Auction.RUBBED_OUT:
				_first_focus = _fields[id]
				break
	open_sheet()


## The state has changed while it lies open.
func refresh(state: Dictionary) -> void:
	if is_open:
		_take(state)


func _take(state: Dictionary) -> void:
	_state = state
	_its = (state["firm"] as Dictionary)["auction"]
	_front.show_page(_its)
	_lots.show_page(_its)
	_filling = true
	for id: String in _fields:
		var limit: int = int(_lot(id)["limit"])
		if not _fields[id].has_focus():
			_fields[id].text = Paper.number(limit) if limit > 0 else ""
		_fields[id].editable = _can_write(id) and limit != 0
		_fields[id].focus_mode = Control.FOCUS_ALL if _fields[id].editable else Control.FOCUS_NONE
		_fields[id].mouse_filter = Control.MOUSE_FILTER_STOP if _fields[id].editable else Control.MOUSE_FILTER_IGNORE
	_filling = false
	_lay_out()


func _lot(id: String) -> Dictionary:
	for lot: Dictionary in _its["lots"] as Array:
		if str(lot["id"]) == id:
			return lot
	return {}


## Not once the lot is up, and not after it.
func _can_write(id: String) -> bool:
	return str(_its["state"]) in [Auction.GOING, Auction.LOOKING, Auction.SELLING] and str(_its["lot"]) != id and (_lot(id)["sold"] as Dictionary).is_empty()


func _can_turn() -> bool:
	return str(_its["state"]) != Auction.TOLD


func _lay_out() -> void:
	var opened: bool = side == "open"
	_front.visible = opened
	_lots.visible = opened
	var asked: bool = opened and str(_its["state"]) == Auction.TOLD
	var at: float = 640.0
	for key: String in _answers:
		_answers[key].visible = asked
		_place(_answers[key], str(_words["answer"][key]), Vector2(at, 736.0), NAME_SIZE)
		at += _answers[key].size.x + 34.0
	_turn.visible = _can_turn()
	var turn_word: String = str(_words["play"]["turn" if opened else "turn_back"])
	_place(_turn, turn_word, Vector2(1134.0 - Pen.width_of(turn_word, 26, "pen"), 776.0) if opened else Vector2(BACK.position.x + 46.0, 776.0), 26)
	for i: int in _fields.size():
		var id: String = _fields.keys()[i]
		var y: float = ROWS_AT + ROW * float(i)
		_fields[id].visible = not opened
		_fields[id].position = BACK.position + PRICE.position + Vector2(0, y)
		_fields[id].size = PRICE.size
		_lines[id].visible = not opened and _can_write(id)
		_place(_lines[id], _line_word(id), BACK.position + Vector2(PRICE.position.x, y + 40.0), 20)
	_header.offset_left = -14.0 if opened else -14.0 - BACK.position.x
	_header.offset_right = _header.offset_left
	_header.offset_top = 14.0
	_redraw()


func _line_word(id: String) -> String:
	return str(_words["play"]["rub_line" if int(_lot(id)["limit"]) == 0 else "draw_line"])


func _place(button: Button, text: String, at: Vector2, letters: int) -> void:
	button.set_meta("text", text)
	button.set_meta("at", at)
	button.set_meta("letters", letters)
	button.position = at - Vector2(10, float(letters) * 0.95)
	button.size = Vector2(Pen.width_of(text, letters, "pen") + 20.0, float(letters) * 1.5)


func _redraw() -> void:
	_board.queue_redraw()
	(_board.get_meta("over") as Control).queue_redraw()


## True for a while after the front has come up, so that a glance is no reading.
func _process(delta: float) -> void:
	if not is_open or covered or side != "open" or _its.is_empty() or bool(_its["knows_fee"]):
		return
	_seen_for += delta
	if _seen_for >= READ_AFTER:
		_seen_for = -INF
		read_the_fee.emit()


func turn_over() -> void:
	_take_all()
	side = "back" if side == "open" else "open"
	_problem = ""
	turned.emit()
	_take(_state)


# ---------------------------------------------------------------------------
# The pen

func _on_answer(yes: bool) -> void:
	if is_double_click() or not is_open:
		return
	close_sheet()
	answered.emit(yes)


func _on_line(id: String) -> void:
	_problem = ""
	var has_line: bool = int(_lot(id)["limit"]) == 0
	_fields[id].text = ""
	written.emit("rubbed" if has_line else "line")
	limit_requested.emit(id, Auction.RUBBED_OUT if has_line else 0)


## Only digits get onto the paper, and a gap between the thousands comes by itself.
func _keep_digits(id: String, typed: String) -> void:
	if _filling:
		return
	var digits: String = ""
	for letter: String in typed:
		if letter >= "0" and letter <= "9":
			digits += letter
	digits = digits.left(str(int(Auction.value("most"))).length())
	if digits != typed:
		_filling = true
		_fields[id].text = digits
		_fields[id].caret_column = digits.length()
		_filling = false
	_redraw()


func _digits(id: String) -> String:
	return _fields[id].text.replace("\u00a0", "").replace(" ", "")


func _take_price(id: String) -> void:
	if _filling or _its.is_empty() or not _can_write(id) or int(_lot(id)["limit"]) == 0:
		return
	var typed: String = _digits(id)
	var kr: int = Auction.RUBBED_OUT if typed == "" or int(typed) == 0 else int(typed)
	if kr == int(_lot(id)["limit"]):
		_fields[id].text = Paper.number(kr) if kr > 0 else ""
		_redraw()
		return
	_problem = ""
	written.emit("price" if kr > 0 else "rubbed")
	limit_requested.emit(id, kr)


func _take_all() -> void:
	for id: String in _fields:
		if _fields[id].has_focus():
			_fields[id].release_focus()


## Enter: on to the next line that can be written on.
func _go_on_from(id: String) -> void:
	var ids: Array = _fields.keys()
	for i: int in range(ids.find(id) + 1, ids.size()):
		if _fields[ids[i]].editable:
			_fields[ids[i]].grab_focus()
			_fields[ids[i]].edit()
			return
	_fields[id].release_focus()


## The host's answer to a price: {"ok", "text"}.
func show_result(lot: String, reply: Dictionary) -> void:
	_problem = "" if bool(reply["ok"]) else str(reply.get("text", ""))
	_problem_lot = lot
	_redraw()


func close_sheet() -> void:
	_take_all()
	super()


# ---------------------------------------------------------------------------
# Drawing

func _draw_paper() -> void:
	if _its.is_empty():
		return
	if side == "open":
		# The other pages lie under it, not quite edge to edge.
		_board.draw_rect(Rect2(9, 10, SIZE.x, SIZE.y), Paper.SHADOW)
		_board.draw_rect(Rect2(3, 4, SIZE.x + 1.0, SIZE.y), Color("d9d4c5"))
		return
	var page: Rect2 = BACK
	_board.draw_rect(Rect2(page.position + Vector2(9, 10), page.size), Paper.SHADOW)
	_board.draw_rect(Rect2(page.position + Vector2(-3, 4), page.size), Color("d9d4c5"))
	_board.draw_rect(page, CataloguePage.PAGE)
	CataloguePage.draw_through(_board, page.position, _its)


func _draw_over(over: Control) -> void:
	if _its.is_empty():
		return
	if side == "open":
		_draw_fold(over)
	else:
		_draw_back(over)
	for button: Button in _answers.values() + [_turn] + _lines.values():
		if button.visible:
			_draw_button(over, button)


func _draw_fold(over: Control) -> void:
	var x: float = SIZE.x * 0.5
	for i: int in 10:
		var out: float = float(i) * 2.0
		over.draw_line(Vector2(x + out, 0), Vector2(x + out, SIZE.y), Color(0, 0, 0, 0.10 * (1.0 - float(i) / 10.0)), 2.0)
	over.draw_line(Vector2(x, 0), Vector2(x, SIZE.y), Color(0, 0, 0, 0.28), 1.0)
	for y: float in [214.0, 590.0]:
		over.draw_line(Vector2(x + 0.5, y), Vector2(x + 1.0, y + 26.0), Color("8f9294"), 2.6, true)
		over.draw_line(Vector2(x - 0.6, y + 1.0), Vector2(x - 0.2, y + 25.0), Color("d8dbdc"), 0.9, true)
	over.draw_rect(Rect2(0, 0, SIZE.x, SIZE.y), Color(Paper.PENCIL, 0.7), false, 1.0)


## A thing to click that is written on the paper: a line under it, and a heavier one under what the mouse is on.
func _draw_button(over: Control, button: Button) -> void:
	var at: Vector2 = button.get_meta("at")
	var letters: int = int(button.get_meta("letters"))
	var text: String = str(button.get_meta("text"))
	var is_answer: bool = _answers.values().has(button)
	var ink: Color = Pen.INK_BLUE if is_answer else Pen.GRAPHITE
	var wide: float = Pen.width_of(text, letters, "pen")
	var on_it: bool = button.is_hovered() or button.has_focus()
	Pen.write(over, at, text, letters, ink, "pen")
	if is_answer:
		Pen.box(over, Rect2(at.x - 12.0, at.y - float(letters) - 1.0, wide + 26.0, float(letters) * 1.55), ink, 2.8 if on_it else 1.3, 700 + text.length())
	else:
		Pen.line(over, PackedVector2Array([at + Vector2(-2, 7), at + Vector2(wide + 4.0, 5.5)]), ink, 2.6 if on_it else 1.0, 720 + text.length())


func _draw_back(over: Control) -> void:
	var ink: Color = Pen.INK_BLUE
	var left: float = BACK.position.x + 46.0
	Pen.write(over, Vector2(left, 84), str(_words["catalogue"]["note_title"]), 36, ink, "pen")
	Pen.line(over, PackedVector2Array([Vector2(left - 2.0, 97), Vector2(left + Pen.width_of(str(_words["catalogue"]["note_title"]), 36, "pen") + 10.0, 94)]), ink, 2.0, 11)
	for i: int in _fields.size():
		_draw_row(over, _fields.keys()[i], ROWS_AT + ROW * float(i), left)
	if _problem != "":
		var rows: PackedStringArray = Pen.broken(_problem, 22, 480.0, "pen")
		for i: int in rows.size():
			Pen.write(over, Vector2(left, 716.0 - 25.0 * float(rows.size() - 1 - i)), rows[i], 22, Pen.RED_PEN, "pen")
	else:
		Pen.write(over, Vector2(left, 716.0), str(_words["play"]["account"]).format({"kr": Paper.kr(int(_state["firm"]["money"]))}), 24, ink, "pen")
	over.draw_rect(BACK, Color(Paper.PENCIL, 0.7), false, 1.0)
	for y: float in [214.0, 590.0]:
		over.draw_line(BACK.position + Vector2(1.5, y), BACK.position + Vector2(2.0, y + 26.0), Color("8f9294"), 2.4, true)


func _draw_row(over: Control, id: String, y: float, left: float) -> void:
	var lot: Dictionary = _lot(id)
	var ink: Color = Pen.INK_BLUE
	var limit: int = int(lot["limit"])
	var sold: Dictionary = lot["sold"]
	Pen.write(over, Vector2(left, y), id, NAME_SIZE, ink, "pen")
	Pen.write(over, Vector2(BACK.position.x + NAME_AT + 24.0, y), str(lot["short"]).trim_prefix("the "), NAME_SIZE, ink, "pen")
	var price := Rect2(BACK.position + PRICE.position + Vector2(0, y), PRICE.size)
	if limit == 0:
		Pen.strike(over, Rect2(left, y - 24.0, 420.0, 30.0), ink, 2.6, 300 + int(id))
	else:
		if _fields[id].has_focus():
			over.draw_rect(Rect2(price.position + Vector2(-4, 4), Vector2(price.size.x + 8.0, 42.0)), Color(1.0, 0.98, 0.86, 0.75))
		Pen.line(over, PackedVector2Array([Vector2(price.position.x - 2.0, y + 13.0), Vector2(price.end.x + 2.0, y + 12.0)]), Pen.GRAPHITE, 1.2, 330 + int(id), 0.6)
		if _digits(id) != "":
			Pen.write(over, Vector2(price.end.x + 9.0, y), "kr", 24, ink, "pen")
	if limit > 0 and bool(lot["past"]):
		Pen.strike(over, Rect2(price.end.x - Pen.width_of(_fields[id].text, PRICE_SIZE, "pen"), y - 26.0, Pen.width_of(_fields[id].text, PRICE_SIZE, "pen"), 34.0), ink, 2.6, 360 + int(id))
	if not sold.is_empty():
		Pen.write(over, Vector2(BACK.position.x + NAME_AT + 26.0, y + 34.0), str(_words["play"]["went"][str(sold["to"])]).format({"kr": Paper.kr(int(sold["kr"]))}), 24, Pen.RED_PEN if str(sold["to"]) == Auction.YOU else Pen.GRAPHITE, "pen")
	elif limit > 0 and int(lot["with_fee"]) > 0:
		Pen.write(over, Vector2(BACK.position.x + NAME_AT + 26.0, y + 32.0), str(_words["catalogue"]["note_too_much" if int(lot["with_fee"]) > int(_state["firm"]["money"]) else "note_with_fee"]).format({"kr": Paper.number(int(lot["with_fee"]))}), 22, Pen.GRAPHITE, "pen")


## For a test, and for whoever writes in it with keys.
func field(id: String) -> LineEdit:
	return _fields[id]


func line_button(id: String) -> Button:
	return _lines[id]


func answer_button(yes: bool) -> Button:
	return _answers["yes" if yes else "no"]


func turn_button() -> Button:
	return _turn
