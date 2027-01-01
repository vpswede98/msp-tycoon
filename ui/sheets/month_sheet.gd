class_name MonthSheet
extends "res://ui/sheets/sheet.gd"
## The month's page of the cash book: every line that came in or went out, and the sums the
## way they are done by hand. The page that closes the first stretch of the firm's life asks
## under it whether to go on.
##
## The sheet only asks. The words come from data/month.json.

signal go_on_requested

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const Book := preload("res://ui/sheets/cashbook_sheet.gd")

const ROW_HEIGHT := 34.0
const ROWS_SHOWN := 16
## The sheet's own margins and the scroll bar, and the smallest a long line is written.
const MARGINS := 84.0
const LEAST_LETTERS := 16
## Number, what, in, out. The second one takes what is left.
const COLUMNS: PackedFloat32Array = [56.0, 0.0, 112.0, 112.0]

var _words: Dictionary = {}
var _heads: VBoxContainer
var _heads_pad: MarginContainer
var _scroll: ScrollContainer
var _ledger: VBoxContainer
var _sums: VBoxContainer
var _result_word: Label
var _result: Label
var _twice: TwiceUnder
var _once_line: Label
var _counts_line: Label                    ## whether it is one of the three months: see OwnPay
var _ways: HBoxContainer
var _ready_for_more: Label
var _not_yet: Button
var _go_on: Button


func _init() -> void:
	super()
	sheet_size = Vector2(860, 400)
	_title.theme_type_variation = "Hand"

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(page)
	_heads_pad = MarginContainer.new()
	page.add_child(_heads_pad)
	_heads = Book.Ledger.new()
	_heads.set("printed", true)
	_heads_pad.add_child(_heads)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	_ledger = Book.Ledger.new()
	_ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_ledger)
	_sums = VBoxContainer.new()
	page.add_child(_sums)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 18)
	page.add_child(foot)
	_result_word = Label.new()
	_result_word.theme_type_variation = "Hand"
	foot.add_child(_result_word)
	_twice = TwiceUnder.new()
	foot.add_child(_twice)
	_result = Label.new()
	_result.theme_type_variation = "Hand"
	_result.add_theme_font_size_override("font_size", 36)
	_twice.add_child(_result)
	_once_line = make_text("", "Small")
	_once_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.add_child(_once_line)
	_counts_line = make_text("", "HandSmall")
	_counts_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.add_child(_counts_line)

	content.add_child(_space(4.0))
	_ways = HBoxContainer.new()
	_ways.add_theme_constant_override("separation", 12)
	content.add_child(_ways)
	_ready_for_more = make_text("", "Hand")
	_ready_for_more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ways.add_child(_ready_for_more)
	_not_yet = make_button("", "cross")
	_not_yet.pressed.connect(close_sheet)
	_ways.add_child(_not_yet)
	_go_on = make_button("", "tick")
	_go_on.pressed.connect(_on_go_on)
	_ways.add_child(_go_on)


## Show the newest month the firm has closed and open the sheet. `words` is the parsed
## data/month.json, `firm` the host's "firm". With `closing` it asks whether to go on.
## Not yet, and Esc, only put the page away: it asks again the next time.
func show_month(words: Dictionary, firm: Dictionary, closing: bool) -> void:
	_words = words
	var months: Array = firm.get("months", []) as Array
	var month: Dictionary = months[-1] as Dictionary if not months.is_empty() else {}
	var date: Dictionary = Dates.date_of(int(month.get("day", firm.get("day", 0))), firm)
	set_title(_word("title", {"month": date["month_name"], "year": date["year"]}))
	_fill_ledger(month)

	var left: int = int(month.get("in", 0)) - int(month.get("out", 0))
	_result_word.text = _word("left" if left >= 0 else "short")
	_result.text = Paper.kr(absi(left))
	_counts_line.text = str(((firm.get("spring", {}) as Dictionary).get("pay", {}) as Dictionary).get("said", ""))
	_counts_line.visible = _counts_line.text != ""
	_ready_for_more.text = _word("ready")
	_not_yet.text = _word("not_yet")
	_go_on.text = _word("go_on")
	_ways.visible = closing
	_close_button.visible = not closing
	_first_focus = _go_on if closing else null
	refit()
	open_sheet()


## Wrapped lines find their height a frame or two after they get their width.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	if is_open:
		_layout()


func _on_go_on() -> void:
	# The sheet is on its way out after the first press.
	if not is_open:
		return
	close_sheet()
	go_on_requested.emit()


## What came in that month for jobs that are paid once. It is not in the month's sum.
static func paid_once(month: Dictionary) -> int:
	var out: int = 0
	for line: Dictionary in month.get("lines", []):
		if line.has("work") and str(line.get("kind", "")) == "once":
			out += int(line["amount"])
	return out


func _fill_ledger(month: Dictionary) -> void:
	for box: Container in [_heads, _ledger, _sums]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var heads := PackedStringArray()
	for head: Variant in _words.get("heads", ["", "", "", ""]) as Array:
		heads.append(str(head))
	_heads.add_child(_row(heads, "Small"))

	# What comes back every month first, then what was bought or paid once.
	var monthly: Array = []
	var once: Array = []
	var lent: Array = []  # between the player and Jocke
	var all_out: int = 0
	var jobs: int = paid_once(month)
	for entry: Variant in month.get("lines", []) as Array:
		var line: Dictionary = entry as Dictionary
		var kind: String = str(line.get("kind", "out"))
		if kind == "start":
			continue  # it was there before the month began
		if kind == "jocke":
			lent.append(line)
			continue
		all_out -= mini(int(line.get("amount", 0)), 0)
		(monthly if kind in ["in", "out"] else once).append(line)
	var number: int = 0
	# With work that is paid by the hour the month has parts: what comes every month, the hours, and the bills.
	var by_hour: Array = monthly.filter(func(line: Dictionary) -> bool: return str(line.get("kind", "")) == "in" and str(line.get("work", "")) == str(_word("work_by_hour")))
	var parts: Array = [["", monthly]]
	if not by_hour.is_empty():
		parts = [["every_month", monthly.filter(func(line: Dictionary) -> bool: return str(line.get("kind", "")) == "in" and not by_hour.has(line))], ["by_hour", by_hour],
				["bills", monthly.filter(func(line: Dictionary) -> bool: return str(line.get("kind", "")) == "out")]]
	for part: Array in parts:
		if part[0] != "" and not (part[1] as Array).is_empty():
			_ledger.add_child(_row(PackedStringArray(["", _word(part[0]), "", ""]), "Small"))
		for line: Dictionary in part[1]:
			number += 1
			_ledger.add_child(_money_row(str(number), line))
	var sum_in: int = int(month.get("in", 0))
	var sum_out: int = int(month.get("out", 0))
	var sum: Control = _row(PackedStringArray(["", _word("sum"), Paper.number(sum_in), Paper.number(sum_out)]), "HandSmall", true)
	if once.is_empty() and lent.is_empty():
		if monthly.is_empty():
			_ledger.add_child(_row(PackedStringArray(["", _word("nothing"), "", ""]), "HandSmall"))
		_sums.add_child(sum)
	else:
		_ledger.add_child(sum)
		for part: Array in [["once", once], ["lent", lent]]:
			if (part[1] as Array).is_empty():
				continue
			_ledger.add_child(_row(PackedStringArray(["", _word("once_both" if part[0] == "once" and jobs > 0 else part[0]), "", ""]), "Small"))
			for line: Dictionary in part[1]:
				number += 1
				_ledger.add_child(_money_row(str(number), line))
	# What was bought or paid once is not in the sum, and that is said beside it.
	var rest: int = all_out - sum_out
	var said: String = ("once_line_both" if rest > 0 else "once_line_in") if jobs > 0 else "once_line" if rest > 0 else ""
	_once_line.text = _word(said, {"amount": Paper.kr(rest if said != "once_line_in" else jobs), "in": Paper.kr(jobs)}) if said != "" else ""
	_once_line.visible = _once_line.text != ""
	var rows: int = _ledger.get_child_count()
	_scroll.custom_minimum_size.y = ROW_HEIGHT * float(clampi(rows, 4, ROWS_SHOWN))
	var scrolls: bool = rows > ROWS_SHOWN
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if scrolls else ScrollContainer.SCROLL_MODE_DISABLED
	_heads_pad.add_theme_constant_override("margin_right", int(_scroll.get_v_scroll_bar().get_combined_minimum_size().x) if scrolls else 0)
	_scroll.scroll_vertical = 0


func _money_row(number: String, line: Dictionary) -> Control:
	var amount: int = int(line.get("amount", 0))
	# What was free this month is written down all the same, with a nought.
	var out: String = Paper.number(-amount) if amount < 0 or (amount == 0 and str(line.get("kind", "out")) != "in") else ""
	return _row(PackedStringArray([number, str(line.get("text", "")), Paper.number(amount) if amount > 0 else "", out]), "HandSmall")


func _row(cells: PackedStringArray, variation: String, summed: bool = false) -> Control:
	var row: HBoxContainer = SumRow.new() if summed else HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.custom_minimum_size.y = ROW_HEIGHT
	for index: int in mini(cells.size(), COLUMNS.size()):
		var cell := Label.new()
		cell.text = cells[index]
		cell.theme_type_variation = variation
		if variation == "HandSmall":
			cell.add_theme_color_override("font_color", Paper.PENCIL if index == 0 else Paper.MARKER_BLACK)
			if index == 1:
				# A long line is written smaller, as one does, and not cut off.
				var letters: int = Paper.SIZE_HAND_SMALL
				var room: float = sheet_size.x - MARGINS - COLUMNS[0] - COLUMNS[2] - COLUMNS[3] - 18.0 * 4.0
				while letters > LEAST_LETTERS and Paper.hand_font().get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
					letters -= 1
				cell.add_theme_font_size_override("font_size", letters)
		cell.clip_text = true
		cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cell.size_flags_vertical = Control.SIZE_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size.x = COLUMNS[index]
		if COLUMNS[index] <= 0.0:
			cell.custom_minimum_size.x = 260.0
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if index >= 2:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_right", 10)
		pad.add_theme_constant_override("margin_bottom", 3)
		pad.size_flags_horizontal = cell.size_flags_horizontal
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(cell)
		row.add_child(pad)
	return row


func _space(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


## The row with the sums has a line ruled over the money, by hand.
class SumRow:
	extends HBoxContainer

	const RowPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		sort_children.connect(queue_redraw)

	func _draw() -> void:
		var from: float = (get_child(2) as Control).position.x + 12.0
		draw_polyline(PackedVector2Array([Vector2(from, 3.0), Vector2((from + size.x) * 0.5, 1.5), Vector2(size.x - 4.0, 2.5)]), RowPaper.MARKER_BLACK, 2.0, true)


## What is left, underlined twice.
class TwiceUnder:
	extends MarginContainer

	const UnderPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		add_theme_constant_override("margin_left", 8)
		add_theme_constant_override("margin_right", 10)
		add_theme_constant_override("margin_top", 8)
		add_theme_constant_override("margin_bottom", 12)

	func _draw() -> void:
		var y: float = size.y - 11.0
		draw_polyline(PackedVector2Array([Vector2(2, y), Vector2(size.x * 0.5, y + 1.5), Vector2(size.x + 2.0, y - 1.0)]), UnderPaper.MARKER_BLACK, 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(9, y + 6.0), Vector2(size.x * 0.6, y + 6.5), Vector2(size.x - 3.0, y + 5.0)]), UnderPaper.MARKER_BLACK, 2.0, true)
