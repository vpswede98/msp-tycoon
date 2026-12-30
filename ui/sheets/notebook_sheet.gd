class_name NotebookSheet
extends "res://ui/sheets/loose_sheet.gd"
## Birgitta's notebook, turned round on the desk so that it can be read. She writes down what happens and
## when, in blue ballpoint, one line after the other, with the time in the margin. A new day gets its
## date. It opens where she wrote last, and one can leaf back. Nobody else writes in it.

const SIZE := Vector2(1240, 800)
const PAGE := 600.0
const TOP := 84.0
const RULE := 32.0
const ROWS := 21
const MARGIN := 92.0
const TEXT_WIDE := 474.0
const TEXT := 25
const HAND := "birgitta"

var _board: Board
var _older: Button
var _newer: Button
## The pages, each a list of rows: {"time", "text", "tick", "date"}. An empty row is an empty line.
var _pages: Array[Array] = []
var _at: int = 0            # the left one of the two that are open


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_book)
	content.add_child(_board)
	_older = make_button("", "arrow")
	var back: Control = _older.get_node("Mark") as Control
	back.pivot_offset = back.size / 2.0
	back.scale.x = -1.0
	_older.pressed.connect(_turn.bind(-2))
	_header_buttons.add_child(_older)
	_header_buttons.move_child(_older, 0)
	_newer = make_button("", "arrow")
	_newer.pressed.connect(_turn.bind(2))
	_header_buttons.add_child(_newer)
	_header_buttons.move_child(_newer, 1)


## Show the notebook and open the sheet. `state` is the host's state, and what stands in the book is
## SiteMail.notebook().
func show_notebook(state: Dictionary) -> void:
	var own: Dictionary = page_words("notebook")
	_older.text = str(own["older"])
	_newer.text = str(own["newer"])
	var had: int = _pages.size()
	_paginate(_rows_of(SiteMail.notebook(state)))
	if not is_open or _pages.size() != had:
		@warning_ignore("integer_division")
		_at = (_pages.size() - 1) / 2 * 2
	_show_spread()
	refit()
	open_sheet()


## Everything that can be read now, for tests: the texts of the two open pages.
func text_on_it() -> String:
	var out := PackedStringArray()
	for page: Array in _pages.slice(_at, _at + 2):
		for row: Dictionary in page:
			out.append((str(row.get("time", "")) + " " + str(row.get("text", ""))).strip_edges())
	return "\n".join(out)


func _rows_of(days: Array[Dictionary]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for day: Dictionary in days:
		if not rows.is_empty():
			rows.append({})
		rows.append({"text": str(day["date"]), "date": true})
		for line: Dictionary in day["lines"]:
			if bool(line["tick"]):
				rows.append({"text": str(line["text"]), "time": str(line["time"]), "tick": true})
				continue
			var parts: PackedStringArray = Pen.broken(str(line["text"]), TEXT, TEXT_WIDE, HAND)
			for i: int in parts.size():
				rows.append({"time": str(line["time"]) if i == 0 else "", "text": parts[i], "more": i < parts.size() - 1})
	return rows


func _paginate(rows: Array[Dictionary]) -> void:
	_pages = [[]]
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		# A date is not left alone at the foot of a page, and a sentence is not cut in two.
		var needed: int = 1
		if row.has("date"):
			needed = 3
		while i + needed < rows.size() and bool(rows[i + needed - 1].get("more", false)):
			needed += 1
		if _pages[-1].size() + needed > ROWS:
			_pages.append([])
		if row.is_empty() and _pages[-1].is_empty():
			continue
		_pages[-1].append(row)


func _turn(by: int) -> void:
	_at = clampi(_at + by, 0, _pages.size() - 1)
	_show_spread()
	var next: Button = _newer if by > 0 else _older
	if next.disabled:
		next = _older if by > 0 else _newer
	next.grab_focus()


func _show_spread() -> void:
	for pair: Array in [[_older, _at == 0], [_newer, _at + 2 >= _pages.size()]]:
		var button: Button = pair[0]
		button.disabled = pair[1]
		button.modulate.a = 0.0 if button.disabled else 1.0
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	_first_focus = _older if not _older.disabled else null
	_board.queue_redraw()


# ---------------------------------------------------------------------------
# Drawing

func _draw_book() -> void:
	# The cover is oilcloth, and shows round the pages.
	var cover := Rect2(0, 4, SIZE.x, SIZE.y - 10.0)
	_board.draw_style_box(Paper.flat(Paper.SHADOW, Color(0, 0, 0, 0), Vector4i.ZERO), Rect2(cover.position + Vector2(6, 7), cover.size))
	_board.draw_rect(cover, Color("2b2d30"))
	_board.draw_rect(cover, Color("17181a"), false, 1.5)
	var middle: float = SIZE.x * 0.5
	for side: int in 2:
		# Under the open page lie the edges of the others.
		for under: int in range(4 if side == 1 else 3, -1, -1):
			var step: float = float(under) * 2.0
			var sheet := Rect2(20.0 - step if side == 0 else middle, 14.0 + step * 0.3, PAGE + step, SIZE.y - 30.0)
			_board.draw_rect(sheet, Color("f4efdf") if under == 0 else Color("e2dac4"))
			_board.draw_rect(sheet, Color("b3aa92"), false, 1.0)
		_draw_page(Vector2(20.0 if side == 0 else middle, 14.0), side)
	# Where the pages go down into the back.
	for i: int in 22:
		var dark := Color(0.25, 0.2, 0.12, 0.16 * pow(1.0 - float(i) / 22.0, 2.0))
		_board.draw_rect(Rect2(middle - float(i) * 2.0 - 2.0, 14, 2, SIZE.y - 30.0), dark)
		_board.draw_rect(Rect2(middle + float(i) * 2.0, 14, 2, SIZE.y - 30.0), dark)
	_board.draw_line(Vector2(middle, 14), Vector2(middle, SIZE.y - 16.0), Color("9d937a"), 1.5)
	for y: float in [212.0, 566.0]:
		_board.draw_line(Vector2(middle - 0.5, y), Vector2(middle + 0.5, y + 15.0), Color("8b9094"), 2.5)
	# Her cup stood here once.
	_board.draw_arc(Vector2(1104, 742), 47.0, 2.7, 5.6, 40, Color(0.45, 0.28, 0.12, 0.20), 4.0, true)
	_board.draw_arc(Vector2(1104, 742), 44.0, 3.0, 4.4, 30, Color(0.45, 0.28, 0.12, 0.12), 2.0, true)


func _draw_page(at: Vector2, side: int) -> void:
	for i: int in ROWS + 1:
		var y: float = TOP + RULE * float(i) + 5.0
		_board.draw_line(Vector2(at.x + 1.0, y), Vector2(at.x + PAGE - 1.0, y), Color("b4c6d3"), 1.0)
	_board.draw_line(Vector2(at.x + MARGIN - 12.0, at.y), Vector2(at.x + MARGIN - 12.0, SIZE.y - 17.0), Color("d79a92"), 1.0)
	if _at + side >= _pages.size():
		return
	var ink: Color = Pen.INK_BLUE
	var rows: Array = _pages[_at + side]
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var y: float = TOP + RULE * float(i)
		if row.is_empty():
			continue
		if row.has("date"):
			Pen.write(_board, Vector2(at.x + MARGIN, y), str(row["text"]), TEXT + 1, ink, HAND, 0.4)
			var wide: float = Pen.width_of(str(row["text"]), TEXT + 1, HAND)
			_board.draw_line(Vector2(at.x + MARGIN - 1.0, y + 4.0), Vector2(at.x + MARGIN + wide, y + 3.5), ink, 1.6, true)
			continue
		if str(row.get("time", "")) != "":
			Pen.write(_board, Vector2(at.x + 13.0, y), str(row["time"]), TEXT - 2, ink, HAND, 0.4)
		if row.has("tick"):
			Pen.tick(_board, Vector2(at.x + MARGIN + 1.0, y - 19.0 + float(i % 2)), 19.0, ink, 2.2)
			Pen.write(_board, Vector2(at.x + MARGIN + 30.0, y), str(row["text"]), TEXT, ink, HAND, 0.4)
		else:
			Pen.write(_board, Vector2(at.x + MARGIN, y), str(row["text"]), TEXT, ink, HAND, 0.4)
