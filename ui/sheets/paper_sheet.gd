class_name PaperSheet
extends "res://ui/sheets/sheet.gd"
## One page that somebody else wrote: a mail printed at work, a letter from the ISP, a
## note in pen. It is only read. What kind of page it is decides the type it is set in
## and what has happened to the paper since.

const PAGE_WIDTH := 720.0
const TALLEST := 850.0
## Between one paragraph and the next.
const PARAGRAPH_GAP := 7.0
const SENDER := "GÄSTRIKE STADSNÄT"
const KINDS: PackedStringArray = ["print", "typed", "letter", "hand"]

var kind: String = "print"
var _scroll: ScrollContainer
var _page: Page
var _lines: VBoxContainer
var _own: OwnSlip


func _init() -> void:
	super()
	sheet_size = Vector2(PAGE_WIDTH + 60.0, 260)
	tilt_degrees = 0.7
	# A long heading goes on in the next line. It is never cut off.
	_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_scroll)
	_page = Page.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_page)
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 0)
	_page.add_child(_lines)
	_page.lines = _lines
	_lines.sort_children.connect(_page.queue_redraw, CONNECT_DEFERRED)
	_own = OwnSlip.new()
	content.add_child(_own)


## Show a page and open the sheet. `paper` is {"title", "kind": "print", "typed",
## "letter" or "hand", "lines": [..]}, and "close" when its button says something else. Every {name} in a line is replaced by `values[name]`. An empty
## line is a gap between paragraphs. A tab in a line, or a colon and two spaces, sets what
## follows it in a second column in console type, for a list of numbers. A letter
## has the sender's mark at its head. "own" is what we have reckoned ourselves: a slip from our own
## printer under the page, a heading and then rows, where a tab comes before an amount.
func show_paper(paper: Dictionary, values: Dictionary = {}) -> void:
	kind = str(paper.get("kind", "print"))
	if not KINDS.has(kind):
		kind = "print"
	# A street and its number stay together when the heading takes two lines.
	set_title(RegEx.create_from_string(" (?=\\d+$)").sub(Paper.fill(str(paper.get("title", "")), values), "\u00a0"))
	_close_button.text = str(paper.get("close", "Close"))
	# A button with its own words is not a cross.
	(_close_button.get_node("Mark") as Control).visible = not paper.has("close")
	_close_button.theme_type_variation = "" if paper.has("close") else "IconButton"
	_title.theme_type_variation = "Hand" if kind == "hand" else "Title"
	_page.kind = kind
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()

	var variation: String = {"print": "Mono", "typed": "Mono", "letter": "", "hand": "HandSmall"}[kind]
	var font: Font = {"print": Paper.mono_font(), "typed": Paper.typewriter_font(), "letter": Paper.ui_font(), "hand": Paper.hand_font()}[kind]
	var font_size: int = {"print": 18, "typed": 20, "letter": Paper.SIZE_BODY, "hand": Paper.SIZE_HAND_SMALL + 2}[kind]
	var spacing: int = 6 if kind == "hand" else 5
	var text_width: float = PAGE_WIDTH - _page.side * 2.0 - 12.0
	var height: float = _page.top + _page.bottom
	if kind == "letter":
		# The sender's mark and address stand at the head of a letter, as on the one in the room.
		var head := LetterHead.new()
		head.custom_minimum_size = Vector2(text_width, 74.0)
		_lines.add_child(head)
		height += head.custom_minimum_size.y
	for entry: Variant in paper.get("lines", []) as Array:
		var text: String = Paper.fill(str(entry), values)
		if kind == "letter" and text == SENDER:
			continue  # it is in the mark
		if text.strip_edges() == "":
			var gap := Control.new()
			gap.custom_minimum_size.y = float(font_size) * 0.8
			_lines.add_child(gap)
			height += gap.custom_minimum_size.y
			continue
		var line: Control
		var tab: int = text.find("\t")
		var cut: int = 1
		if tab < 0 and text.find(":  ") >= 0:
			# "Gateway:  203.0.113.1" is a pair too. The colon stays with the name.
			tab = text.find(":  ") + 1
			cut = 2
		if tab >= 0:
			line = _pair(text.left(tab), text.substr(tab + cut).strip_edges(), variation, font_size)
			height += float(font_size) + 12.0
		else:
			var label: Label = make_text(text, variation)
			label.add_theme_font_size_override("font_size", font_size)
			label.add_theme_constant_override("line_spacing", spacing)
			if kind == "typed":
				label.add_theme_font_override("font", font)
			if kind == "hand":
				label.add_theme_color_override("font_color", PaperLooks.PEN_BLUE if str(paper.get("pen", "")) == "blue" else Paper.MARKER_BLACK)
			# The page is as wide as it is, so the height of the text is known now and
			# the sheet arrives at its real size.
			label.custom_minimum_size.x = text_width
			var measured: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, text_width, font_size, -1,
					TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_EDGE_SPACES)
			var rows: int = maxi(1, roundi(measured.y / font.get_height(font_size)))
			label.custom_minimum_size.y = measured.y + float(spacing * (rows - 1)) + PARAGRAPH_GAP
			height += label.custom_minimum_size.y
			line = label
		_lines.add_child(line)
	var tallest: float = TALLEST - _own.fill(paper.get("own", []) as Array, PAGE_WIDTH)
	_scroll.custom_minimum_size = Vector2(PAGE_WIDTH, minf(height, tallest))
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if height > tallest else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_vertical = 0
	_first_focus = _scroll if height > tallest else null
	_scroll.focus_mode = Control.FOCUS_ALL if height > tallest else Control.FOCUS_NONE
	refit()
	open_sheet()


func _pair(name_text: String, value_text: String, variation: String, font_size: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = float(font_size) + 12.0
	var name_label := Label.new()
	name_label.text = name_text.strip_edges()
	name_label.theme_type_variation = variation
	name_label.add_theme_font_size_override("font_size", font_size)
	name_label.custom_minimum_size.x = 230.0
	row.add_child(name_label)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_END
	var value_label := Label.new()
	value_label.text = value_text
	value_label.theme_type_variation = "Mono"
	value_label.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(value_label)
	return row


## What Gästrike Stadsnät's paper has printed at the top.
class LetterHead:
	extends Control

	const HeadPaper := preload("res://ui/paper_theme.gd")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		PaperLooks.stadsnat(self, Vector2(0, 27), 21.0, PaperLooks.STADSNAT_GREEN)
		for line: Array in [["Kundtjänst  08-465 004 60", 22.0], ["Box 14, 811 21 Sandviken", 42.0]]:
			draw_string(HeadPaper.ui_font(), Vector2(0, float(line[1])), str(line[0]), HORIZONTAL_ALIGNMENT_RIGHT, size.x, 14, HeadPaper.MARKER_BLACK)
		draw_line(Vector2(0, 59), Vector2(size.x, 59), PaperLooks.STADSNAT_GREEN, 2.0)


## What we have reckoned ourselves, on a strip from our own printer. The amounts stand under each other, and the sum has
## a line over it.
class OwnSlip:
	extends MarginContainer

	const SlipPaper := preload("res://ui/paper_theme.gd")
	const LETTERS := 17
	const ROW := 25.0
	const SIDE := 26

	var _rows: VBoxContainer
	var _sum: Control

	func _init() -> void:
		visible = false
		for edge: String in ["left", "right"]:
			add_theme_constant_override("margin_" + edge, SIDE)
		for edge: String in ["top", "bottom"]:
			add_theme_constant_override("margin_" + edge, 14)
		_rows = VBoxContainer.new()
		_rows.add_theme_constant_override("separation", 0)
		add_child(_rows)
		_rows.sort_children.connect(queue_redraw, CONNECT_DEFERRED)

	## Returns how much room it takes, with the gap over it. 0 without rows.
	func fill(rows: Array, width: float) -> float:
		visible = not rows.is_empty()
		_sum = null
		for child: Node in _rows.get_children():
			_rows.remove_child(child)
			child.queue_free()
		if rows.is_empty():
			return 0.0
		var high: float = 28.0 + 14.0
		for i: int in rows.size():
			var parts: PackedStringArray = str(rows[i]).split("\t")
			var line := HBoxContainer.new()
			var words := _label(parts[0], i == 0)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(words)
			line.custom_minimum_size.y = ROW
			if parts.size() > 1:
				line.add_child(_label(parts[1], false))
				_sum = line  # the last of them
			else:
				words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var room: float = width - SIDE * 2.0
				words.custom_minimum_size.x = room
				var measured: Vector2 = SlipPaper.mono_font().get_multiline_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, room, LETTERS)
				line.custom_minimum_size.y = maxf(ROW, measured.y + 8.0)
			high += line.custom_minimum_size.y
			_rows.add_child(line)
		return high

	func _label(text: String, head: bool) -> Label:
		var label := Label.new()
		label.text = text
		label.theme_type_variation = "Mono"
		label.add_theme_font_size_override("font_size", LETTERS)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if head:
			label.add_theme_color_override("font_color", SlipPaper.SNOW_DUSK)
		return label

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PaperLooks.SLIP, true)
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), SlipPaper.PAPER_DARK, false, 1.0)
		if _sum != null:
			var at: float = _rows.position.y + _sum.position.y
			draw_line(Vector2(size.x - SIDE - 130.0, at), Vector2(size.x - SIDE, at), SlipPaper.PENCIL, 1.5)


## The sheet of paper the lines stand on, with what its kind has been through: a printed
## mail was folded in a pocket and stood under a mug, a letter has its heavy rule.
class Page:
	extends MarginContainer

	const PagePaper := preload("res://ui/paper_theme.gd")

	var side: float = 26.0
	var top: float = 22.0
	var bottom: float = 22.0
	## What is written on the page, one child a paragraph or a gap.
	var lines: VBoxContainer
	var kind: String = "print":
		set(value):
			kind = value
			queue_redraw()

	func _init() -> void:
		add_theme_constant_override("margin_left", int(side))
		add_theme_constant_override("margin_right", int(side))
		add_theme_constant_override("margin_top", int(top))
		add_theme_constant_override("margin_bottom", int(bottom))

	## Near the middle, and in a gap: across the letters it would look like a line through them.
	func _fold() -> float:
		var middle: float = size.y * 0.5
		var best: float = INF
		if lines != null:
			for child: Node in lines.get_children():
				var gap := child as Control
				if gap is Label or gap is HBoxContainer:
					continue
				var at: float = lines.position.y + gap.position.y + gap.size.y * 0.5 - 1.0
				if absf(at - middle) < absf(best - middle):
					best = at
		# A page without gaps is folded under its last line.
		return best if best != INF else minf(size.y - bottom * 0.6, size.y)

	func _draw() -> void:
		if kind == "hand":
			return
		draw_rect(Rect2(Vector2.ZERO, size), PaperLooks.PAPER, true)
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), PagePaper.PAPER_DARK, false, 1.0)
		if kind == "letter":
			# It came folded in three. The upper fold still shows.
			draw_line(Vector2(1, 236.0), Vector2(size.x - 1.0, 234.0), PagePaper.PAPER_SHADE, 2.0, true)
			return
		# Folded once across the middle, not quite level.
		var fold: float = _fold()
		draw_polyline(PackedVector2Array([Vector2(1, fold + 2.0), Vector2(size.x * 0.4, fold), Vector2(size.x - 1, fold - 3.0)]),
				PagePaper.PAPER_DARK, 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(1, fold + 4.0), Vector2(size.x * 0.4, fold + 2.0), Vector2(size.x - 1, fold - 1.0)]),
				PagePaper.PAPER, 1.0, true)
		# A letter that came today has not been under a mug yet.
		if kind == "typed":
			return
		# The mug stood on the corner. The ring is not whole.
		var middle := Vector2(size.x - 84.0, minf(size.y - 70.0, 96.0))
		var ring := PackedVector2Array()
		for i: int in 40:
			var angle: float = -0.6 + TAU * 0.86 * float(i) / 39.0
			ring.append(middle + Vector2(cos(angle), sin(angle)) * (46.0 + 1.2 * sin(angle * 3.0)))
		draw_polyline(ring, PagePaper.TAPE, 3.5, true)
		draw_polyline(ring.slice(4, 22), PagePaper.PAPER_DARK, 1.5, true)
