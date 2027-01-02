class_name PriceSheet
extends "res://ui/sheets/loose_sheet.gd"
## The price for the three homes. To the left the pad from Sippbacken, one page for each thing that costs something: what is known stands there in ink, upright, and what is a
## guess in pencil, leaning, with a question mark before it. To the right the paper that Inger Stavling gets, as it is now. All of it is written on the pad.
##
## The host says what is known, what can be promised and whether the envelope can be shut. The sheet only asks.

signal write_requested(line: String, value: int)
signal offer_requested(ids: Array)
signal put_in                                  ## into the envelope with it
signal turned
signal written(with_what: String)              ## "price", "rubbed" or "tick": for the sound of it

const SIZE := Vector2(1172, 800)
const PAD := Rect2(0, 0, 592, 798)
const LETTER := Rect2(626, 6, 540, 704)
const SQUARE := 26.0
const ROW := 26.0
const WRITTEN := 23
const TITLE := 33
const NUMBER := 32
const LEFT := 62.0
const WIDE := 484.0
const FIRST := 124.0                           ## where the first row of a page stands
const LAST := 742.0                            ## and the last thing that can stand on one
const FIELD_ROOM := 92.0
const ADDED_ROOM := 34.0
const TYPED := Color("2a2826")
const PAPER := Color("eeebdf")
const WHITE := Color("f3f1ea")
const LEANS := 0.30
const FIGURES_AT := {"once": 330.0, "monthly": 408.0}

static var _leaning: FontVariation

var at_page: int = 0
var _pad: Dictionary = {}
var _words: Dictionary = {}
var _our: Dictionary = {}                      ## words for the pages themselves
var _firm_name: String = ""
var _date: String = ""
var _pages: Array[Dictionary] = []
var _board: Board
var _over: Board
var _fields: Dictionary[String, LineEdit] = {}
var _ticks: Array[Button] = []
var _next: Button
var _before: Button
var _put_in: Button
var _problem: String = ""
var _filling: bool = false


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_under)
	content.add_child(_board)
	_over = Board.new(SIZE)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	for line: String in SpringPrice.LINES + SpringPrice.FIGURES:
		_make_field(line)
	for i: int in 12:
		var tick: Button = _pen_button(_on_tick.bind(i))
		tick.visible = false
		_ticks.append(tick)
	_before = _pen_button(func() -> void: turn_to(at_page - 1))
	_next = _pen_button(func() -> void: turn_to(at_page + 1))
	_put_in = make_button("", "tick")
	_put_in.pressed.connect(_on_put_in)
	_board.add_child(_put_in)
	_board.add_child(_over)
	_header.get_parent().remove_child(_header)
	_board.add_child(_header)
	_header.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_header.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_header.offset_right = -16.0
	_header.offset_top = 14.0


func _pen_button(on_press: Callable) -> Button:
	var button := Button.new()
	bare(button)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(on_press)
	for change: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		change.connect(_redraw)
	_board.add_child(button)
	return button


func _make_field(line: String) -> void:
	var edit := LineEdit.new()
	edit.max_length = 6
	edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edit.context_menu_enabled = false
	edit.keep_editing_on_text_submit = false
	edit.caret_blink = true
	edit.add_theme_font_override("font", Pen.hand("pen"))
	edit.add_theme_font_size_override("font_size", NUMBER)
	for colour: String in ["font_color", "caret_color", "font_uneditable_color"]:
		edit.add_theme_color_override(colour, Pen.INK_BLUE)
	for box: String in ["normal", "focus", "read_only"]:
		edit.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	edit.visible = false
	edit.focus_entered.connect(func() -> void:
		edit.select_all()
		_redraw())
	edit.focus_exited.connect(func() -> void: _take_number(line))
	edit.text_changed.connect(func(typed: String) -> void: _keep_digits(line, typed))
	edit.text_submitted.connect(func(_text: String) -> void: _go_on_from(line))
	_board.add_child(edit)
	_fields[line] = edit


# ---------------------------------------------------------------------------

## Show it as it is and open the sheet. `pad` is firm.spring.pad in the state, and `our` the few words that belong to the pages.
func show_price(pad: Dictionary, firm_name: String, date: String, our: Dictionary) -> void:
	var its_own: Dictionary = pad.get("words", {})       # for the pad that is about something else than the homes in the winter
	_words = (SpringPrice.value("pad") as Dictionary).merged(its_own, true)
	_our = our.merged({"letter_head": its_own["letter_head"]}, true) if its_own.has("letter_head") else our
	_firm_name = firm_name
	_date = date
	_problem = ""
	_take(pad)
	at_page = _first_page()
	_lay_out()
	_first_focus = _field_here()
	open_sheet()


## The state has changed while it lies open.
func refresh(pad: Dictionary) -> void:
	if is_open:
		_take(pad)
		at_page = clampi(at_page, 0, _pages.size() - 1)
		_lay_out()


func _take(pad: Dictionary) -> void:
	_pad = pad
	_write_pages()
	_filling = true
	for line: String in _fields:
		if not _fields[line].has_focus():
			var number: int = _number(line)
			_fields[line].text = Paper.number(number) if number >= 0 else ""
	_filling = false


func _number(line: String) -> int:
	if SpringPrice.FIGURES.has(line):
		return int(_pad[line])
	for one: Dictionary in _pad["lines"] as Array:
		if str(one["id"]) == line:
			return int(one["value"])
	return SpringPrice.EMPTY


## Where it was left, or the first page that wants a number.
func _first_page() -> int:
	for i: int in _pages.size():
		var line: String = str(_pages[i].get("field", ""))
		if line != "" and _number(line) == SpringPrice.EMPTY:
			# From the top of what stands about it.
			while i > 0 and str(_pages[i - 1].get("of", "")) == line:
				i -= 1
			return i
	return _pages.size() - 1


## One thing that costs something on each page, and over the edge onto another one when there is much to say about it.
func _write_pages() -> void:
	_pages = []
	for one: Dictionary in _pad["lines"] as Array:
		var line: String = str(one["id"])
		var rows: Array = []
		for how: String in ["known", "guess"]:
			var texts: Array = one[how]
			if texts.is_empty():
				continue
			rows.append({"text": str(_words[how + "_head"]), "how": "head", "first": true})
			for text: String in texts:
				var broken: PackedStringArray = _broken_as(text, how)
				for r: int in broken.size():
					rows.append({"text": broken[r], "how": how, "first": r == 0, "of": broken.size()})
		var page: Dictionary = {"of": line, "title": str(one["name"]), "rows": []}
		var y: float = FIRST
		var foot: float = FIELD_ROOM + (ADDED_ROOM if line != "month" else 0.0)
		for i: int in rows.size():
			var row: Dictionary = rows[i]
			var needs: float = ROW * float(row.get("of", 2) if bool(row["first"]) else 1) + (ROW * 0.6 if row["how"] == "head" and y > FIRST else 0.0)
			if y + needs > LAST - 30.0:
				_pages.append(page)
				page = {"of": line, "title": str(one["name"]), "rows": []}
				y = FIRST
			if row["how"] == "head" and y > FIRST:
				y += ROW * 0.6
			row["y"] = y
			(page["rows"] as Array).append(row)
			y += ROW * (1.15 if row["how"] == "head" else 1.0)
		if y + foot > LAST:
			_pages.append(page)
			page = {"of": line, "title": str(one["name"]), "rows": []}
			y = FIRST
		page["field"] = line
		page["field_at"] = y + 44.0
		_pages.append(page)
	if not (_pad["paper"] as Dictionary).is_empty():
		_pages.append({"of": "paper"})
	if not (_pad["offer"] as Array).is_empty():
		_pages.append({"of": "offer", "title": str(_words["offer_head"])})
	_pages.append({"of": "figures", "title": str(_words["figures_head"]), "field": "once"})


func _broken_as(text: String, how: String) -> PackedStringArray:
	return Pen.broken(text, WRITTEN, WIDE - (26.0 if how == "known" else 40.0), "pen")


func _lay_out() -> void:
	var page: Dictionary = _pages[at_page]
	for line: String in _fields:
		var here: bool = page.get("field", "") == line or page["of"] == "figures" and SpringPrice.FIGURES.has(line)
		_fields[line].visible = here
		if here:
			_fields[line].position = _field_rect(line).position
			_fields[line].size = _field_rect(line).size
	var offers: Array = _pad["offer"] if page["of"] == "offer" else []
	var y: float = FIRST + 14.0
	for i: int in _ticks.size():
		_ticks[i].visible = i < offers.size()
		if i < offers.size():
			var rows: PackedStringArray = _offer_rows(offers[i])
			_ticks[i].set_meta("at", Vector2(LEFT, y))
			_ticks[i].set_meta("text", str(offers[i]["text"]))
			_ticks[i].position = Vector2(LEFT - 10.0, y - 26.0)
			_ticks[i].size = Vector2(WIDE + 14.0, ROW * float(rows.size()) + 14.0)
			y += ROW * float(rows.size()) + 18.0
	_before.visible = at_page > 0
	_next.visible = at_page < _pages.size() - 1
	_place(_before, str(_our["page_before"]), Vector2(LEFT, 778.0))
	var next: String = str(_our["next_page"])
	_place(_next, next, Vector2(PAD.end.x - 40.0 - Pen.width_of(next, WRITTEN, "pen"), 778.0))
	_put_in.text = str(_words["shut"])
	_put_in.reset_size()
	_put_in.position = Vector2(LETTER.position.x + (LETTER.size.x - _put_in.get_combined_minimum_size().x) * 0.5, LETTER.end.y + 28.0)
	_redraw()


func _offer_rows(one: Dictionary) -> PackedStringArray:
	return Pen.broken(str(one["text"]), WRITTEN, WIDE - 44.0, "pen")


func _field_rect(line: String) -> Rect2:
	if SpringPrice.FIGURES.has(line):
		return Rect2(340.0, float(FIGURES_AT[line]) - 36.0, 134, 46)
	var page: Dictionary = _pages[at_page]
	return Rect2(LEFT + 4.0, float(page.get("field_at", FIRST)) - 36.0, 134, 46)


func _place(button: Button, text: String, at: Vector2) -> void:
	button.set_meta("text", text)
	button.set_meta("at", at)
	button.position = at - Vector2(10, 24)
	button.size = Vector2(Pen.width_of(text, WRITTEN, "pen") + 20.0, 36)


func _redraw() -> void:
	_board.queue_redraw()
	_over.queue_redraw()


func turn_to(page: int) -> void:
	_take_all()
	_problem = ""
	at_page = clampi(page, 0, _pages.size() - 1)
	turned.emit()
	_lay_out()
	var field: LineEdit = _field_here()
	if field != null:
		field.grab_focus()
		field.edit()


func _field_here() -> LineEdit:
	var line: String = str(_pages[at_page].get("field", ""))
	return _fields[line] if line != "" else null


# ---------------------------------------------------------------------------
# The pen

func _on_tick(i: int) -> void:
	var offers: Array = _pad["offer"]
	if i >= offers.size():
		return
	var ids: Array = offers.filter(func(one: Dictionary) -> bool: return bool(one["on"])).map(func(one: Dictionary) -> String: return str(one["id"]))
	var id: String = str(offers[i]["id"])
	var was_on: bool = ids.has(id)
	if was_on:
		ids.erase(id)
	else:
		ids.append(id)
	# In the order they stand on the pad, whichever was clicked first.
	var all: Array = offers.map(func(one: Dictionary) -> String: return str(one["id"]))
	ids.sort_custom(func(a: String, b: String) -> bool: return all.find(a) < all.find(b))
	_problem = ""
	written.emit("rubbed" if was_on else "tick")
	offer_requested.emit(ids)


func _on_put_in() -> void:
	if is_double_click() or not is_open:
		return
	_take_all()
	put_in.emit()


func _keep_digits(line: String, typed: String) -> void:
	if _filling:
		return
	var digits: String = ""
	for letter: String in typed:
		if letter >= "0" and letter <= "9":
			digits += letter
	if digits != typed:
		_filling = true
		_fields[line].text = digits
		_fields[line].caret_column = digits.length()
		_filling = false
	_redraw()


func _digits(line: String) -> String:
	return _fields[line].text.replace("\u00a0", "").replace(" ", "")


func _take_number(line: String) -> void:
	if _filling or _pad.is_empty():
		return
	var typed: String = _digits(line)
	var number: int = SpringPrice.EMPTY if typed == "" else int(typed)
	if number == _number(line):
		_filling = true
		_fields[line].text = Paper.number(number) if number >= 0 else ""
		_filling = false
		_redraw()
		return
	_problem = ""
	written.emit("price" if number >= 0 else "rubbed")
	write_requested.emit(line, number)


func _take_all() -> void:
	for line: String in _fields:
		if _fields[line].has_focus():
			_fields[line].release_focus()


## Enter: the number stands there. On the last page it goes on from the one figure to the other.
func _go_on_from(line: String) -> void:
	if line == "once":
		_fields["monthly"].grab_focus()
		_fields["monthly"].edit()
	else:
		_fields[line].release_focus()


## The host's answer to anything that was written or asked for: {"ok", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	_problem = "" if bool(reply["ok"]) else str(reply.get("text", ""))
	if not bool(reply["ok"]) and SpringPrice.FIGURES.has(str(reply.get("field", ""))) and _pages[at_page]["of"] != "figures":
		at_page = _pages.size() - 1
		turned.emit()
		_lay_out()
	_redraw()


func close_sheet() -> void:
	_take_all()
	super()


# ---------------------------------------------------------------------------
# Drawing

static func _pencil() -> FontVariation:
	if _leaning == null:
		_leaning = FontVariation.new()
		_leaning.base_font = Paper.hand_font()
		_leaning.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(LEANS, 1.0), Vector2.ZERO)
	return _leaning


func _draw_under() -> void:
	if _pages.is_empty():
		return
	_draw_letter()
	_board.draw_rect(Rect2(PAD.position + Vector2(8, 10), PAD.size), Paper.SHADOW)
	_board.draw_rect(Rect2(PAD.position + Vector2(3, 3), PAD.size), Color("d6d2c4"))
	_board.draw_rect(PAD, PAPER)
	var line := Color(0.42, 0.55, 0.66, 0.26)
	var x: float = 20.0
	while x < PAD.size.x:
		_board.draw_rect(Rect2(x, 0, 1.0, PAD.size.y), line)
		x += SQUARE
	var y: float = 22.0
	while y < PAD.size.y:
		_board.draw_rect(Rect2(0, y, PAD.size.x, 1.0), line)
		y += SQUARE
	# The wire at the top of it.
	for i: int in 19:
		var hole := Vector2(25.0 + float(i) * 30.0, 21.0)
		_board.draw_circle(hole, 6.0, Color(0.16, 0.15, 0.13, 0.75))
		_board.draw_line(hole + Vector2(-2.5, 1), hole + Vector2(-2.0, -22), Color("8f9294"), 2.6, true)
		_board.draw_line(hole + Vector2(2.5, 1), hole + Vector2(3.0, -22), Color("b9bcbd"), 1.8, true)
	if _pages[at_page]["of"] == "paper":
		_draw_her_paper()


## Typed in her office, and put in under the wire.
func _draw_her_paper() -> void:
	var paper: Dictionary = _pad["paper"]
	_board.draw_set_transform(Vector2(28, 46), deg_to_rad(0.6))
	_board.draw_rect(Rect2(5, 6, 536, 690), Color(0, 0, 0, 0.18))
	_board.draw_rect(Rect2(0, 0, 536, 690), Color("f4f1e7"))
	var font: Font = Paper.typewriter_font()
	var y: float = 52.0
	for row: String in HomePadDrawing._broken(str(paper["head"]), font, 25, 470.0):
		_board.draw_string(font, Vector2(34, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, TYPED)
		y += 31.0
	_board.draw_rect(Rect2(34, y - 14.0, 466, 1.6), TYPED)
	y += 22.0
	var number: int = 0
	for one: Dictionary in paper["lines"] as Array:
		number += 1
		_board.draw_string(font, Vector2(34, y), "%d." % number, HORIZONTAL_ALIGNMENT_LEFT, -1, WRITTEN, TYPED)
		for row: String in HomePadDrawing._broken(str(one["text"]), font, WRITTEN, 432.0):
			_board.draw_string(font, Vector2(70, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, WRITTEN, TYPED)
			y += 28.0
		y += 15.0
	_board.draw_set_transform(Vector2.ZERO)


## Our own paper, as she will read it: printed, with nothing on it that has not been chosen.
func _draw_letter() -> void:
	_board.draw_set_transform(LETTER.position, deg_to_rad(0.5))
	_board.draw_rect(Rect2(Vector2(6, 8), LETTER.size), Paper.SHADOW)
	_board.draw_rect(Rect2(Vector2.ZERO, LETTER.size), WHITE)
	var font: Font = Paper.ui_font()
	var left: float = 40.0
	_board.draw_string(font, Vector2(left, 56), _firm_name, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 25, TYPED)
	_board.draw_string(font, Vector2(left, 88), _date, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, TYPED)
	var y: float = 138.0
	for row: String in HomePadDrawing._broken(str(_our["letter_head"]), font, WRITTEN, 460.0):
		_board.draw_string(font, Vector2(left, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, WRITTEN, TYPED)
		y += 30.0
	y += 14.0
	for one: Dictionary in _pad["offer"] as Array:
		if not bool(one["on"]):
			continue
		_board.draw_rect(Rect2(left + 2.0, y - 9.0, 9.0, 2.0), TYPED)
		for row: String in HomePadDrawing._broken(str(one["text"]), font, 19, 432.0):
			_board.draw_string(font, Vector2(left + 24.0, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, TYPED)
			y += 25.0
		y += 9.0
	y = LETTER.size.y - 92.0
	for line: String in SpringPrice.FIGURES:
		_board.draw_string(font, Vector2(left, y), str(_words[line]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, WRITTEN, TYPED)
		_board.draw_line(Vector2(300, y + 7.0), Vector2(LETTER.size.x - left, y + 7.0), Color(TYPED, 0.5), 1.2)
		if _number(line) >= 0:
			_board.draw_string(font, Vector2(300, y), Paper.kr(_number(line)), HORIZONTAL_ALIGNMENT_RIGHT, LETTER.size.x - left - 300.0, WRITTEN, TYPED)
		y += 44.0
	_board.draw_set_transform(Vector2.ZERO)


func _draw_over() -> void:
	if _pages.is_empty():
		return
	var page: Dictionary = _pages[at_page]
	var ink: Color = Pen.INK_BLUE
	if page.has("title"):
		var title_rows: PackedStringArray = Pen.broken(str(page["title"]), TITLE, WIDE, "pen")
		for i: int in title_rows.size():
			Pen.write(_over, Vector2(LEFT - 8.0, 80.0 + 38.0 * float(i)), title_rows[i], TITLE, ink, "pen")
		var under: float = 90.0 + 38.0 * float(title_rows.size() - 1)
		Pen.line(_over, PackedVector2Array([Vector2(LEFT - 10.0, under), Vector2(LEFT + Pen.width_of(title_rows[-1], TITLE, "pen"), under - 3.0)]), ink, 2.0, 11)
	for row: Dictionary in page.get("rows", []) as Array:
		_draw_row(row)
	match str(page["of"]):
		"offer":
			_draw_offers()
		"figures":
			_draw_added(236.0)
			for line: String in SpringPrice.FIGURES:
				Pen.write(_over, Vector2(LEFT, float(FIGURES_AT[line])), str(_words[line]["name"]), 28, ink, "pen")
				_draw_field(line)
		_:
			if page.has("field"):
				_draw_field(str(page["field"]))
				if str(page["of"]) != "month":
					_draw_added(float(page["field_at"]) + 42.0)
	if _problem != "":
		var rows: PackedStringArray = Pen.broken(_problem, WRITTEN, WIDE, "pen")
		for i: int in rows.size():
			Pen.write(_over, Vector2(LEFT, 742.0 - ROW * float(rows.size() - 1 - i)), rows[i], WRITTEN, Pen.RED_PEN, "pen")
	for button: Button in [_before, _next]:
		if button.visible:
			var at: Vector2 = button.get_meta("at")
			var text: String = str(button.get_meta("text"))
			Pen.write(_over, at, text, WRITTEN, Pen.GRAPHITE, "pen")
			Pen.line(_over, PackedVector2Array([at + Vector2(-2, 7), at + Vector2(Pen.width_of(text, WRITTEN, "pen") + 4.0, 5.5)]), Pen.GRAPHITE, 2.6 if button.is_hovered() or button.has_focus() else 1.0, 720 + text.length())


## What is known has a short line before it, in ink. A guess leans, is in pencil and has a question mark.
func _draw_row(row: Dictionary) -> void:
	var y: float = float(row["y"])
	match str(row["how"]):
		"head":
			Pen.write(_over, Vector2(LEFT, y), str(row["text"]), 25, Pen.INK_BLUE, "pen")
			Pen.line(_over, PackedVector2Array([Vector2(LEFT - 2.0, y + 6.0), Vector2(LEFT + Pen.width_of(str(row["text"]), 25, "pen") + 4.0, y + 5.0)]), Pen.INK_BLUE, 1.2, 40 + str(row["text"]).length())
		"known":
			if bool(row["first"]):
				_over.draw_rect(Rect2(LEFT, y - 8.0, 13.0, 2.4), Pen.INK_BLUE)
			Pen.write(_over, Vector2(LEFT + 24.0, y), str(row["text"]), WRITTEN, Pen.INK_BLUE, "pen")
		"guess":
			if bool(row["first"]):
				_over.draw_string(_pencil(), Vector2(LEFT, y + 1.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Pen.GRAPHITE)
			_over.draw_string(_pencil(), Vector2(LEFT + 26.0, y), str(row["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, WRITTEN, Pen.GRAPHITE)


func _draw_field(line: String) -> void:
	var where: Rect2 = _field_rect(line)
	var ink: Color = Pen.INK_BLUE
	var y: float = where.position.y + 36.0
	if _fields[line].has_focus():
		_over.draw_rect(Rect2(where.position + Vector2(-4, 4), Vector2(where.size.x + 8.0, 42.0)), Color(1.0, 0.98, 0.86, 0.45))
	Pen.line(_over, PackedVector2Array([Vector2(where.position.x - 2.0, y + 12.0), Vector2(where.end.x + 2.0, y + 11.0)]), Pen.GRAPHITE, 1.4, 330 + line.length(), 0.6)
	Pen.write(_over, Vector2(where.end.x + 10.0, y), str(_words[line]["unit"]), 26, ink, "pen")
	if line == "hours" and _number(line) > 0 and _digits(line) == str(_number(line)):
		var sum: String = str(_our["hours_sum"]).format({"each": Paper.number(int(_pad["each_hour"])), "kr": Paper.number(_number(line) * int(_pad["each_hour"]))})
		Pen.write(_over, Vector2(where.end.x + 10.0 + Pen.width_of(str(_words[line]["unit"]) + " ", 26, "pen"), y), sum, 26, ink, "pen")


func _draw_added(y: float) -> void:
	if int(_pad["added"]) >= 0:
		Pen.write(_over, Vector2(LEFT, y), str(_words["added"]).format({"sum": Paper.number(int(_pad["added"]))}), WRITTEN, Pen.INK_BLUE, "pen")


func _draw_offers() -> void:
	var offers: Array = _pad["offer"]
	for i: int in offers.size():
		var at: Vector2 = _ticks[i].get_meta("at")
		var on_it: bool = _ticks[i].is_hovered() or _ticks[i].has_focus()
		Pen.box(_over, Rect2(at.x, at.y - 18.0, 20, 20), Pen.GRAPHITE, 2.4 if on_it else 1.2, 500 + i)
		if bool(offers[i]["on"]):
			Pen.tick(_over, Vector2(at.x + 2.0, at.y - 17.0), 22.0, Pen.INK_BLUE, 3.0)
		var rows: PackedStringArray = _offer_rows(offers[i])
		for r: int in rows.size():
			Pen.write(_over, at + Vector2(36, ROW * float(r)), rows[r], WRITTEN, Pen.INK_BLUE, "pen")


## For a test, and for whoever writes in it with keys.
func field(line: String) -> LineEdit:
	return _fields[line]


func tick_button(id: String) -> Button:
	var offers: Array = _pad["offer"]
	for i: int in offers.size():
		if str(offers[i]["id"]) == id:
			return _ticks[i]
	return null


func next_button() -> Button:
	return _next


func before_button() -> Button:
	return _before


func put_in_button() -> Button:
	return _put_in


func page_of() -> String:
	return str(_pages[at_page]["of"])


func problem() -> String:
	return _problem
