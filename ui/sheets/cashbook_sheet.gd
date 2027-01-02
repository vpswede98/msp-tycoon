class_name CashbookSheet
extends "res://ui/sheets/sheet.gd"
## The firm's cash book, kept by hand: one line for everything that came in or went out,
## oldest at the top, and the balance after it. What is owed to Jocke is written in the
## margin, because it is not the firm's money. The margin is only there while something is
## owed. A line that is too long goes on under itself, on the next rule. Read only.

const Dates := preload("res://ui/sheets/calendar_sheet.gd")

const ROW_HEIGHT := 38.0
const ROWS_SHOWN := 12
## Date, what, in, out, balance. The second one takes what is left.
const COLUMNS: PackedFloat32Array = [92.0, 0.0, 112.0, 112.0, 132.0]
const HEADS: PackedStringArray = ["Date", "What", "In", "Out", "Balance"]
const MARGIN_WIDTH := 190.0
const MARGIN_GAP := 18
const PAGE_WIDTH := 1160.0
## The sheet's own margins, left and right together.
const SHEET_MARGINS := 60.0
## Between the writing and the column's rules.
const PAD_LEFT := 8
const PAD_RIGHT := 10
## The second column is never narrower than this.
const TEXT_LEAST := 260.0
## What goes on from the line above starts a little further in.
const HANGING := "   "

var _ledger: Ledger
var _heads_pad: MarginContainer
var _scroll: ScrollContainer
var _margin_note: MarginNote
var _sum_line: Label
var _sum: Label
var _foot_gap: Control
var own_pay: OwnPayLine                  ## only there when somebody pays for it: see OwnPay
var _firm: Dictionary = {}
var _filled_for: float = -1.0


func _init() -> void:
	super()
	sheet_size = Vector2(PAGE_WIDTH, 300)
	tilt_degrees = -0.4
	set_title("Cash book")
	_title.theme_type_variation = "Hand"

	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", MARGIN_GAP)
	content.add_child(spread)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(page)

	var heads := Ledger.new()
	heads.printed = true
	heads.add_child(_row(HEADS, false))
	# When the lines scroll, the heads give up the same width as the scroll bar takes.
	_heads_pad = MarginContainer.new()
	_heads_pad.add_child(heads)
	page.add_child(_heads_pad)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	_ledger = Ledger.new()
	_ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_ledger)

	_margin_note = MarginNote.new()
	_margin_note.custom_minimum_size = Vector2(MARGIN_WIDTH, 120.0)
	spread.add_child(_margin_note)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(foot)
	_sum_line = Label.new()
	_sum_line.theme_type_variation = "Small"
	_sum_line.size_flags_vertical = Control.SIZE_SHRINK_END
	foot.add_child(_sum_line)
	_sum = Label.new()
	_sum.theme_type_variation = "Hand"
	foot.add_child(_sum)
	_foot_gap = Control.new()
	_foot_gap.custom_minimum_size.x = MARGIN_WIDTH
	foot.add_child(_foot_gap)
	own_pay = OwnPayLine.new()
	content.add_child(own_pay)
	resized.connect(_on_resized)


## Show the book as the firm has it and open the sheet. `firm` is the host's "firm":
## "book" is a list of {"day", "text", "amount", "balance"}, oldest first.
func show_book(firm: Dictionary) -> void:
	_firm = firm.duplicate(true)
	var loan: int = int(firm.get("loan", 0))
	_margin_note.owed = Paper.kr(loan) if loan > 0 else ""
	_margin_note.visible = loan > 0
	_foot_gap.visible = loan > 0
	sheet_size.x = PAGE_WIDTH + (MARGIN_WIDTH + MARGIN_GAP if loan > 0 else 0.0)
	_fill()
	_sum_line.text = "In the account on %s" % str(Dates.date_of(int(firm.get("day", 0)), firm)["short"])
	_sum.text = Paper.kr(int(firm.get("money", 0)))
	own_pay.show_pay((firm.get("spring", {}) as Dictionary).get("pay", {}) as Dictionary)
	refit()
	open_sheet()
	_show_newest.call_deferred()


## Write the lines, each broken where its column ends.
func _fill() -> void:
	for child: Node in _ledger.get_children():
		_ledger.remove_child(child)
		child.queue_free()
	_filled_for = _paper_width()
	var room: float = _text_room()
	var book: Array = _firm.get("book", []) as Array
	for entry: Variant in book:
		var line: Dictionary = entry as Dictionary
		var amount: int = int(line.get("amount", 0))
		var date: String = str(Dates.date_of(int(line.get("day", 0)), _firm)["short"])
		var rows: PackedStringArray = rows_of(str(line.get("text", "")), room)
		var struck: bool = _is_crossed_out(line, book)
		# The sums stand where the writing ends.
		for index: int in rows.size():
			var last: bool = index == rows.size() - 1
			_ledger.add_child(_row(PackedStringArray([date if index == 0 else "", rows[index],
					Paper.number(amount) if amount > 0 and last else "", Paper.number(-amount) if amount < 0 and last else "",
					Paper.number(int(line.get("balance", 0))) if last else ""]), true, struck))
	if book.is_empty():
		_ledger.add_child(_row(PackedStringArray(["", "Nothing written yet.", "", "", ""]), true))
	_scroll.custom_minimum_size.y = ROW_HEIGHT * float(clampi(_ledger.get_child_count(), 4, ROWS_SHOWN))
	var scrolls: bool = _ledger.get_child_count() > ROWS_SHOWN
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if scrolls else ScrollContainer.SCROLL_MODE_DISABLED
	_heads_pad.add_theme_constant_override("margin_right", int(_scroll.get_v_scroll_bar().get_combined_minimum_size().x) if scrolls else 0)


## A narrower screen has narrower columns, so the lines are broken again.
func _on_resized() -> void:
	if is_open and not is_equal_approx(_filled_for, _paper_width()):
		_fill()
		refit()
		_show_newest.call_deferred()


func _paper_width() -> float:
	return minf(sheet_size.x, size.x - 40.0) if size.x > 0.0 else sheet_size.x


## How wide a line in the second column can be, with the scroll bar there or not.
func _text_room() -> float:
	var room: float = _paper_width() - SHEET_MARGINS - _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if _margin_note.visible:
		room -= MARGIN_WIDTH + MARGIN_GAP
	for width: float in COLUMNS:
		room -= width + PAD_LEFT + PAD_RIGHT
	return maxf(room, TEXT_LEAST) - 2.0


## A line of the book as it is written in a column of this width.
static func rows_of(text: String, room: float) -> PackedStringArray:
	var hand: Font = Paper.hand_font()
	var rows := PackedStringArray()
	var row: String = ""
	for word: String in text.split(" ", false):
		var longer: String = word if row == "" else row + " " + word
		if row != "" and hand.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, Paper.SIZE_HAND_SMALL).x > room:
			rows.append(row)
			longer = HANGING + word
		row = longer
	rows.append(row)
	return rows


## What is owed to Jocke as it stands in the margin, "" when nothing is.
func owed_text() -> String:
	return _margin_note.owed


## The newest line is the last one. It must be in view when the book opens.
func _show_newest() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## What nobody paid, and was let go later on, has a line through it. See Bill.
static func _is_crossed_out(line: Dictionary, book: Array) -> bool:
	var texts: Dictionary = Bill.words()["book"]
	var his: Dictionary = {"his_name": Bill.value("names")["his_name"]}
	var unpaid: PackedStringArray = str(texts["unpaid"]).format(his).split("{month}")
	var text: String = str(line.get("text", ""))
	if not text.begins_with(unpaid[0]) or not text.ends_with(unpaid[1]):
		return false
	var let_go: String = str(texts["let_go"]).format(his).get_slice("{months_text}", 1).get_slice("{sum}", 0)
	return book.any(func(one: Dictionary) -> bool: return str(one["text"]).begins_with(unpaid[0]) and str(one["text"]).contains(let_go))


## Drawn by hand, so it is never quite level.
static func _cross_out(cell: Label) -> void:
	var wide: float = minf(cell.get_theme_font("font").get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cell.get_theme_font_size("font_size")).x, cell.size.x)
	var high: float = cell.size.y - 13.0
	cell.draw_polyline(PackedVector2Array([Vector2(-3.0, high + 1.5), Vector2(wide * 0.4, high - 1.0), Vector2(wide + 5.0, high - 2.5)]), Paper.MARKER_BLACK, 2.0, true)


func _row(cells: PackedStringArray, by_hand: bool, struck: bool = false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.custom_minimum_size.y = ROW_HEIGHT
	for index: int in cells.size():
		var cell := Label.new()
		cell.text = cells[index]
		cell.clip_text = true
		cell.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cell.size_flags_vertical = Control.SIZE_FILL
		if by_hand:
			cell.theme_type_variation = "HandSmall"
			cell.add_theme_color_override("font_color", Paper.MARKER_BLACK)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if struck and index == 1:
				cell.draw.connect(_cross_out.bind(cell))
		else:
			cell.theme_type_variation = "Small"
		if COLUMNS[index] > 0.0:
			cell.custom_minimum_size.x = COLUMNS[index]
		else:
			cell.custom_minimum_size.x = TEXT_LEAST
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if index >= 2:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# Room between the writing and the column's rule.
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", PAD_LEFT)
		pad.add_theme_constant_override("margin_right", PAD_RIGHT)
		pad.add_theme_constant_override("margin_bottom", 3)
		pad.size_flags_horizontal = cell.size_flags_horizontal
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(cell)
		row.add_child(pad)
	return row


## The ruled page under the lines: a rule under every line and one down between the
## columns, doubled where the money starts.
class Ledger:
	extends VBoxContainer

	const LedgerPaper := preload("res://ui/paper_theme.gd")

	## The row of printed column heads has a heavy rule under it instead.
	var printed: bool = false

	func _init() -> void:
		add_theme_constant_override("separation", 0)
		sort_children.connect(queue_redraw)

	func _draw() -> void:
		var rule: Color = LedgerPaper.PAPER_DARK
		for child: Node in get_children():
			var row := child as Control
			var y: float = row.position.y + row.size.y - 0.5
			if printed:
				draw_line(Vector2(0, y), Vector2(size.x, y), LedgerPaper.MARKER_BLACK, 2.0)
			else:
				draw_line(Vector2(0, y), Vector2(size.x, y), rule, 1.0)
		if get_child_count() == 0:
			return
		var cells: Array[Node] = get_child(0).get_children()
		for index: int in range(1, cells.size()):
			var x: float = (cells[index] as Control).position.x - 0.5
			draw_line(Vector2(x, 0), Vector2(x, size.y), LedgerPaper.PENCIL if index >= 2 else rule, 1.0)
			if index == 2:
				draw_line(Vector2(x - 3.0, 0), Vector2(x - 3.0, size.y), LedgerPaper.PENCIL, 1.0)


## A few words written slanting in the margin, underlined twice.
class MarginNote:
	extends Control

	const NotePaper := preload("res://ui/paper_theme.gd")

	var owed: String = "":
		set(value):
			owed = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owed == "":
			return
		var hand: Font = NotePaper.hand_font()
		draw_set_transform(Vector2(6.0, 54.0), deg_to_rad(-4.0), Vector2.ONE)
		draw_string(hand, Vector2(0, 0), "Owe Jocke", HORIZONTAL_ALIGNMENT_LEFT, -1, NotePaper.SIZE_HAND_SMALL + 2, NotePaper.MARKER_BLACK)
		draw_string(hand, Vector2(4, 36), owed, HORIZONTAL_ALIGNMENT_LEFT, -1, NotePaper.SIZE_HAND, NotePaper.MARKER_BLACK)
		var width: float = hand.get_string_size(owed, HORIZONTAL_ALIGNMENT_LEFT, -1, NotePaper.SIZE_HAND).x
		draw_polyline(PackedVector2Array([Vector2(2, 44), Vector2(width * 0.5, 46), Vector2(width + 10, 43)]), NotePaper.MARKER_BLACK, 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(8, 50), Vector2(width * 0.6, 51), Vector2(width + 4, 49)]), NotePaper.MARKER_BLACK, 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
