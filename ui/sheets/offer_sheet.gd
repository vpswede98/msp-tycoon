class_name OfferSheet
extends "res://ui/sheets/loose_sheet.gd"
## The offer to the clinic. To the left the letter as Eva gets it, typed on the firm's paper, with two boxes
## to cross for how she pays afterwards. To the right a page from a squared pad that stays in the garage:
## what we take along, what that costs us and what is left. The player's drawing lies under it.
##
## The sheet asks, and the host decides. Prices come from data/shop.json, words from data/offer.json.

signal send_requested(contract: String, brings: Array)
## The player wants to see their drawing of the clinic.
signal sketch_requested

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const WORDS_PATH := "res://data/offer.json"
const SHOP_PATH := "res://data/shop.json"

const SIZE := Vector2(1420, 846)
const LETTER := Rect2(0, 6, 800, 832)
const PAD := Rect2(836, 70, 574, 768)
## What can be brought along: the key in data/offer.json and what is sent to the host.
const BRINGS: Array = [["nothing", []], ["r5", ["r5_attic"]], ["r8", ["r8"]], ["r8_s24v", ["r8", "s24v"]]]
const PAYS: PackedStringArray = ["month", "visit"]

var _words: Dictionary = {}
var _prices: Dictionary = {}
var _board: Board
var _letter: VBoxContainer
var _pad: VBoxContainer
var _pays: Dictionary[String, Choice] = {}
var _things: Dictionary[String, Choice] = {}
var _pay_problem: Label
var _bring_problem: Label
var _left: Label
var _send: Button
var _pen: Label
var _problem: Label
var _drawing: Button
var _contract: String = ""
var _bring: String = ""
var _is_sent: bool = false


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_papers)
	content.add_child(_board)
	# The drawing sticks out from under the pad. It is drawn by the board, and this is where to click.
	_drawing = make_button("", "note")
	_drawing.position = Vector2(PAD.position.x + 270.0, 8.0)
	_drawing.pressed.connect(func() -> void:
		if not is_double_click():
			sketch_requested.emit())
	_board.add_child(_drawing)
	_letter = _column(Rect2(LETTER.position + Vector2(84, 34), LETTER.size - Vector2(140, 60)), 8)
	_pad = _column(Rect2(PAD.position + Vector2(34, 30), PAD.size - Vector2(64, 42)), 4)


func _column(area: Rect2, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.position = area.position
	column.size = area.size
	column.add_theme_constant_override("separation", gap)
	_board.add_child(column)
	return column


## Show the offer and open the sheet. `state` is the host's state: "firm" with "name", "day" and "clinic"
## ("contract" and "brings" once it is sent, and "mails", where Eva's answer has the day), and "devices",
## where router5 tells whether the old router is free.
func show_offer(state: Dictionary) -> void:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH)) as Dictionary
		for item: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string(SHOP_PATH)) as Dictionary)["items"] as Array:
			_prices[str(item["id"])] = int(item["price"])
	var firm: Dictionary = state.get("firm", {}) as Dictionary
	var clinic: Dictionary = firm.get("clinic", {}) as Dictionary
	_is_sent = str(clinic.get("contract", "")) != ""
	if _is_sent:
		_contract = str(clinic["contract"])
		for one: Array in BRINGS:
			if one[1] == clinic.get("brings", []):
				_bring = str(one[0])
	_build(firm, clinic, _has_old_router(state))
	_first_focus = _pays[PAYS[0]] if not _is_sent else _drawing
	_show_choices()
	_board.queue_redraw()
	refit()
	open_sheet()


## The host's answer: {"ok", "text", "field"}. A no stands beside what it is about.
func show_result(reply: Dictionary) -> void:
	var text: String = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
	var field: String = str(reply.get("field", ""))
	_pay_problem.text = text if field == "contract" else ""
	_bring_problem.text = text if field == "brings" else ""
	_problem.text = text if not field in ["contract", "brings"] else ""


## The one from the attic can come along as long as nothing else has been done with it.
func _has_old_router(state: Dictionary) -> bool:
	var router: Dictionary = (state.get("devices", {}) as Dictionary).get("router5", {}) as Dictionary
	return not router.is_empty() and str(router.get("model", "")) != "r5"


func _build(firm: Dictionary, clinic: Dictionary, has_old: bool) -> void:
	for column: VBoxContainer in [_letter, _pad]:
		for child: Node in column.get_children():
			column.remove_child(child)
			child.queue_free()
	_drawing.text = str(page_words("offer")["drawing"])
	var typed := SystemFont.new()
	typed.font_names = PackedStringArray(["Times New Roman", "Georgia"])
	typed.font_weight = 700
	var name_line: Label = make_text(str(firm.get("name", "")), "Title")
	name_line.add_theme_font_override("font", typed)
	name_line.add_theme_font_size_override("font_size", 36)
	_letter.add_child(name_line)
	var under := HBoxContainer.new()
	_letter.add_child(under)
	under.add_child(make_text("Sandviken", "Small"))
	var date := Label.new()
	date.theme_type_variation = "Small"
	date.text = str(Dates.date_of(_sent_day(firm, clinic), firm)["text"])
	under.add_child(date)
	_gap(_letter, 14)
	var heading: Label = make_text(_word("heading"), "Heading")
	heading.add_theme_font_override("font", typed)
	heading.add_theme_font_size_override("font_size", 30)
	_letter.add_child(heading)
	_letter.add_child(make_text(_word("to")))
	_gap(_letter, 8)
	_letter.add_child(make_text(_word("job")))
	_letter.add_child(make_text(_word("price")))
	_gap(_letter, 8)
	var after: Label = make_text(_word("after_heading"), "Heading")
	after.add_theme_font_override("font", typed)
	_letter.add_child(after)
	_pay_problem = make_text("", "Problem")
	_pay_problem.custom_minimum_size.y = 28.0
	for pay: String in PAYS:
		_pays[pay] = Choice.new(_word(pay), _word(pay + "_about"), "", false, LETTER.size.x - 140.0)
		_pays[pay].pressed.connect(_on_pay.bind(pay))
		_letter.add_child(_pays[pay])
	_letter.add_child(_pay_problem)
	# Signed with the pen that also makes the crosses.
	var signed: Label = _by_hand(str(firm.get("name", "")), 32)
	signed.add_theme_color_override("font_color", Pen.INK_BLUE)
	_letter.add_child(signed)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_letter.add_child(space)
	_problem = make_text("", "Problem")
	_letter.add_child(_problem)
	_pen = make_text(_word("sent", {"date": str(Dates.date_of(_sent_day(firm, clinic), firm)["text"])}), "Hand")
	_pen.visible = _is_sent
	_letter.add_child(_pen)
	_send = make_button(_word("send"), "letter")
	_send.size_flags_horizontal = Control.SIZE_SHRINK_END
	_send.visible = not _is_sent
	_send.pressed.connect(_on_send)
	_letter.add_child(_send)

	_pad.add_child(_by_hand(_word("bring_heading"), 32))
	_pad.add_child(_by_hand(_word("bring_small"), 22))
	_bring_problem = make_text("", "Problem")
	_bring_problem.custom_minimum_size.y = 28.0
	_pad.add_child(_bring_problem)
	for one: Array in BRINGS:
		var key: String = str(one[0])
		var cost: int = _cost_of(one[1] as Array)
		var choice := Choice.new(_word(key), _word(key + "_about"), _word("cost", {"amount": Paper.kr(cost)}) if cost > 0 else _word("free"), true, PAD.size.x - 64.0)
		choice.pressed.connect(_on_bring.bind(key))
		if key == "r5" and not has_old and not _is_sent:
			choice.shut(_word("r5_in_use"))
			if _bring == key:
				_bring = ""
		_things[key] = choice
		_pad.add_child(choice)
	var rest := Control.new()
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pad.add_child(rest)
	_left = _by_hand("", 24)
	_pad.add_child(_left)
	_pad.add_child(_by_hand(_word("later"), 20))


func _by_hand(text: String, font_size: int) -> Label:
	var label: Label = make_text(text, "Hand")
	label.add_theme_font_override("font", Pen.hand("pen"))
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _gap(column: VBoxContainer, high: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = high
	column.add_child(gap)


func _sent_day(firm: Dictionary, clinic: Dictionary) -> int:
	if _is_sent:
		for mail: Dictionary in clinic.get("mails", []) as Array:
			if str(mail["id"]).begins_with("eva_yes"):
				return int(mail["day"])
	return int(firm.get("day", 0))


func _cost_of(items: Array) -> int:
	var sum: int = 0
	for item: Variant in items:
		sum += int(_prices.get(str(item), 0))
	return sum


func _on_pay(pay: String) -> void:
	_contract = pay
	_pay_problem.text = ""
	_show_choices()


func _on_bring(key: String) -> void:
	_bring = key
	_bring_problem.text = ""
	_show_choices()


func _show_choices() -> void:
	for pay: String in _pays:
		_pays[pay].set_choice(_contract == pay, _is_sent)
	var cost: int = 0
	for one: Array in BRINGS:
		_things[str(one[0])].set_choice(_bring == str(one[0]), _is_sent)
		if _bring == str(one[0]):
			cost = _cost_of(one[1] as Array)
	_left.text = _word("left", {"left": Paper.kr(int(OutWork.value(OutWork.CLINIC, "job")) - cost)}) if _bring != "" else ""


func _on_send() -> void:
	if is_double_click() or _is_sent:
		return
	_problem.text = ""
	# Both are said at once, so that nobody is sent back twice.
	_pay_problem.text = _word("no_after") if _contract == "" else ""
	_bring_problem.text = _word("no_bring") if _bring == "" else ""
	if _contract == "":
		_pays[PAYS[0]].grab_focus()
	elif _bring == "":
		_things["nothing"].grab_focus()
	else:
		for one: Array in BRINGS:
			if _bring == str(one[0]):
				send_requested.emit(_contract, (one[1] as Array).duplicate())


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


func _draw_papers() -> void:
	# The folded drawing, under the pad.
	var fold := PackedVector2Array([Vector2(PAD.position.x + 236, 4), Vector2(PAD.end.x - 26, 0), Vector2(PAD.end.x - 20, 130), Vector2(PAD.position.x + 242, 130)])
	_board.draw_colored_polygon(PackedVector2Array([fold[0] + Vector2(5, 5), fold[1] + Vector2(5, 5), fold[2], fold[3]]), Paper.SHADOW)
	_board.draw_colored_polygon(fold, Color("f1ede1"))
	_board.draw_polyline(fold, Paper.PENCIL, 1.0, true)
	Pen.box(_board, Rect2(PAD.end.x - 92.0, 16, 38, 26), Pen.GRAPHITE, 1.8, 4)
	Pen.line(_board, PackedVector2Array([Vector2(PAD.end.x - 74.0, 42), Vector2(PAD.end.x - 78.0, 72)]), Pen.GRAPHITE, 1.8, 6)
	_draw_pad()
	_draw_letter()


func _draw_letter() -> void:
	var white := Color("fbf9f1")
	_board.draw_rect(Rect2(LETTER.position + Vector2(5, 6), LETTER.size), Paper.SHADOW)
	_board.draw_rect(LETTER, white)
	_board.draw_rect(LETTER, Paper.PENCIL, false, 1.0)
	var middle: float = LETTER.get_center().y
	for off: float in [-134.0, -92.0, 92.0, 134.0]:
		var hole := Vector2(LETTER.position.x + 28.0, middle + off)
		_board.draw_circle(hole, 8.5, Color("5f6867"), true, -1.0, true)
		_board.draw_arc(hole, 8.5, PI * 0.9, PI * 1.9, 14, Paper.PENCIL, 1.5, true)


## Squared paper torn off a glued block: rests of the glue along the top.
func _draw_pad() -> void:
	var edge: PackedVector2Array = Pen.torn(PAD.position, Vector2(PAD.end.x, PAD.position.y + 2.0), 2.5, 9)
	var sheet: PackedVector2Array = edge.duplicate()
	sheet.append_array(PackedVector2Array([PAD.end, Vector2(PAD.position.x, PAD.end.y - 2.0)]))
	_board.draw_rect(Rect2(PAD.position + Vector2(5, 7), PAD.size), Paper.SHADOW)
	_board.draw_colored_polygon(sheet, Color("f6f3e8"))
	var square := Color("d3dbd8")
	var at: float = 19.0
	while at < PAD.size.x:
		_board.draw_line(PAD.position + Vector2(at, 5), Vector2(PAD.position.x + at, PAD.end.y - 2.0), square, 1.0)
		at += 19.0
	at = 19.0
	while at < PAD.size.y:
		_board.draw_line(PAD.position + Vector2(1, at), Vector2(PAD.end.x - 1.0, PAD.position.y + at), square, 1.0)
		at += 19.0
	_board.draw_polyline(edge, Color("a5493a"), 3.0, true)
	sheet.append(sheet[0])
	_board.draw_polyline(sheet, Paper.PENCIL, 1.0, true)


## A box to cross, printed on the letter or drawn on the pad, with what it is and a line about it.
class Choice:
	extends Button

	const ChoicePaper := preload("res://ui/paper_theme.gd")
	const ChoicePen := preload("res://ui/pen.gd")
	const INDENT := 42.0
	const BOX := 22.0

	var chosen: bool = false
	var _title: String
	var _about: PackedStringArray
	var _cost: String
	var _hand: bool
	var _closed: bool = false       # it cannot be chosen, and _about says why

	func _init(title: String, about: String, cost: String, by_hand: bool, wide: float) -> void:
		_title = title
		_cost = cost
		_hand = by_hand
		_about = _wrap(about, wide - INDENT - (12.0 if by_hand else 0.0))
		text = title
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for ink: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ink, Color(0, 0, 0, 0))
		clip_text = true
		custom_minimum_size = Vector2(wide, 40.0 + 24.0 * float(_about.size()) + (6.0 if by_hand else 10.0))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			change.connect(queue_redraw)

	func _wrap(about: String, wide: float) -> PackedStringArray:
		if _hand:
			return ChoicePen.broken(about, 21, wide, "pen")
		var out := PackedStringArray([""])
		for word: String in about.split(" "):
			var longer: String = (out[-1] + " " + word).strip_edges()
			if ChoicePaper.ui_font().get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > wide:
				out.append(word)
			else:
				out[-1] = longer
		return out

	func set_choice(is_chosen: bool, is_sent: bool) -> void:
		chosen = is_chosen
		disabled = is_sent or _closed
		focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		queue_redraw()

	func shut(why: String) -> void:
		_closed = true
		_about = _wrap(why, custom_minimum_size.x - INDENT - 12.0)

	func _draw() -> void:
		var ink: Color = Color("8f8b81") if _closed else (ChoicePen.GRAPHITE if _hand else ChoicePaper.MARKER_BLACK)
		var square := Rect2(3, 9, BOX, BOX)
		var wide: float
		if _hand:
			ChoicePen.box(self, square, ink, 2.0, hash(_title))
			ChoicePen.write(self, Vector2(INDENT, 30), _title, 25, ink, "pen")
			wide = ChoicePen.width_of(_title, 25, "pen")
			ChoicePen.write(self, Vector2(size.x - 12.0 - ChoicePen.width_of(_cost, 25, "pen"), 30), _cost, 25, ink, "pen")
			for i: int in _about.size():
				ChoicePen.write(self, Vector2(INDENT, 55.0 + 24.0 * float(i)), _about[i], 21, ink, "pen")
		else:
			var font: Font = ChoicePaper.ui_font()
			draw_rect(square, ink, false, 1.5)
			draw_string(font, Vector2(INDENT, 27), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
			wide = font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			for i: int in _about.size():
				draw_string(font, Vector2(INDENT, 52.0 + 24.0 * float(i)), _about[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ChoicePaper.PENCIL)
		if chosen:
			ChoicePen.cross(self, square.get_center() + Vector2(1, -1), 13.0, ChoicePen.INK_BLUE if not _hand else ink, 3.4, hash(_title) + 1)
		if not disabled and (has_focus() or is_hovered()):
			ChoicePen.line(self, PackedVector2Array([Vector2(INDENT - 2.0, 35), Vector2(INDENT + wide + 6.0, 34)]), ink, 2.6, 12)
