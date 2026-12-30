class_name JobsSheet
extends "res://ui/sheets/sheet.gd"
## The job list from the clipboard on the bench, read close up. Handwritten. A finished
## job gets a tick in its box and a line through its title. Each stretch of work has its
## own page. The newest page is on top, and the older ones can be turned to at the
## bottom corners.

const TURN_TIME := 0.12

var _pages: Array = []
var _page: int = 0
var _heading: Label
var _list: VBoxContainer
var _window: ScrollContainer  ## the list, which rolls only when the screen is too low for all of it
var _foot: HBoxContainer
var _back: PageCorner
var _forward: PageCorner
var _page_word: Label
var _turn: Tween


func _init() -> void:
	super()
	sheet_size = Vector2(760, 470)
	tilt_degrees = -1.1
	set_title("Jobs")
	_title.theme_type_variation = "Hand"

	_heading = make_text("", "HandSmall")
	_heading.visible = false
	content.add_child(_heading)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 14)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_window = ScrollContainer.new()
	_window.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_window)
	_window.add_child(_list)

	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 12)
	content.add_child(_foot)
	_back = PageCorner.new(false)
	_back.pressed.connect(func() -> void: _turn_to(_page - 1))
	_foot.add_child(_back)
	_page_word = Label.new()
	_page_word.theme_type_variation = "Small"
	_page_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_page_word)
	_forward = PageCorner.new(true)
	_forward.pressed.connect(func() -> void: _turn_to(_page + 1))
	_foot.add_child(_forward)


## Show the clipboard and open the sheet. `pages` is a list, oldest first, of
## {"heading", "jobs": [{"title", "detail"}], "done": [true or false for each job]}.
## It opens on the newest page. Called again while it is open, it stays on the page the
## player has turned to.
func show_jobs(pages: Array) -> void:
	var same_book: bool = is_open and pages.size() == _pages.size()
	_pages = pages.duplicate(true)
	_page = clampi(_page if same_book else _pages.size() - 1, 0, maxi(_pages.size() - 1, 0))
	_show_page()
	refit()
	open_sheet()
	_settle()


## New lines only know how tall they are once they have their width. The paper is
## measured again when they do.
func _settle() -> void:
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			return
		_layout()


## The page corners stay on the screen however long the list is.
func _layout() -> void:
	if _window != null and size.y > 0.0:
		var list: float = _list.get_combined_minimum_size().y
		_window.custom_minimum_size.y = 0.0
		var rest: float = _margin.get_combined_minimum_size().y
		_window.custom_minimum_size.y = minf(list, maxf(size.y - 50.0 - rest, 120.0))
	super()


## The page on show, counted from 0 for the oldest.
func current_page() -> int:
	return _page


func _turn_to(page: int) -> void:
	if page < 0 or page >= _pages.size() or page == _page:
		return
	_page = page
	_window.scroll_vertical = 0
	_show_page()
	refit()
	_settle()
	# The new page comes down from the clip.
	if not is_inside_tree():
		return
	if _turn != null and _turn.is_valid():
		_turn.kill()
	_list.pivot_offset = Vector2(_list.size.x * 0.5, 0.0)
	_list.scale = Vector2(1.0, 0.82)
	_turn = create_tween()
	_turn.tween_property(_list, "scale", Vector2.ONE, TURN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var stay: Button = _back if _back.visible else _forward
	if stay.visible:
		stay.grab_focus()


func _show_page() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var page: Dictionary = (_pages[_page] as Dictionary) if _page < _pages.size() else {}
	_heading.text = str(page.get("heading", ""))
	_heading.visible = _heading.text != ""
	var jobs: Array = page.get("jobs", []) as Array
	var done: Array = page.get("done", []) as Array
	for index: int in jobs.size():
		_list.add_child(_job_row(index, jobs[index] as Dictionary, index < done.size() and bool(done[index])))
	if jobs.is_empty():
		_list.add_child(make_text("Nothing on the list.", "HandSmall"))

	_foot.visible = _pages.size() > 1
	_back.visible = _page > 0
	_back.text = "Back to page %d" % _page
	_forward.visible = _page < _pages.size() - 1
	_forward.text = "On to page %d" % (_page + 2)
	_page_word.text = "Page %d of %d" % [_page + 1, _pages.size()]


func _job_row(index: int, job: Dictionary, finished: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var box := TickBox.new()
	box.finished = finished
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(box)

	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title := StruckLabel.new()
	title.text = "%d. %s" % [index + 1, str(job.get("title", ""))]
	title.theme_type_variation = "Hand"
	title.struck = finished
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 200.0
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(title)
	text.add_child(top)
	var detail: Label = make_text(str(job.get("detail", "")))
	# Its real width from the start, so its height is right from the start.
	detail.custom_minimum_size.x = sheet_size.x - 60.0 - 54.0
	text.add_child(detail)
	var state := Label.new()
	state.theme_type_variation = "Small"
	state.text = "Done" if finished else "Not done yet"
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(state)
	return row


## The bottom corner of the page, lifted by a thumb: press it to turn the page. The one
## on the left turns back to an older page, the one on the right on to a newer one.
class PageCorner:
	extends Button

	const CornerPaper := preload("res://ui/paper_theme.gd")

	var forward: bool = true

	func _init(turns_forward: bool = true) -> void:
		forward = turns_forward
		alignment = HORIZONTAL_ALIGNMENT_RIGHT if forward else HORIZONTAL_ALIGNMENT_LEFT
		for state: String in ["normal", "hover", "pressed"]:
			var room: StyleBoxFlat = CornerPaper.flat(CornerPaper.PAPER_LIGHT, CornerPaper.PAPER, Vector4i(0, 0, 0, 0), 10.0, 9.0,
					state != "normal")
			if state == "pressed":
				room.bg_color = CornerPaper.PAPER_SHADE
			if forward:
				room.content_margin_right = 46.0
			else:
				room.content_margin_left = 46.0
			add_theme_stylebox_override(state, room)

	func _draw() -> void:
		# The corner curls up: the fold, the underside of the paper, and the edge it left.
		var fold: float = 30.0
		var low: float = size.y - 3.0
		var corner := Vector2(size.x - 4.0, low) if forward else Vector2(4.0, low)
		var along := Vector2(-fold, 0) if forward else Vector2(fold, 0)
		var up := Vector2(0, -fold)
		var tip: Vector2 = corner + along * 0.92 + up * 0.9
		draw_colored_polygon(PackedVector2Array([corner + along, tip, corner + up]), CornerPaper.PAPER_DARK)
		draw_polyline(PackedVector2Array([corner + along, tip, corner + up, corner + along]), CornerPaper.MARKER_BLACK, 2.0, true)
		draw_polyline(PackedVector2Array([corner + along - along.normalized() * 14.0, corner + along]), CornerPaper.MARKER_BLACK, 2.0, true)
		draw_polyline(PackedVector2Array([corner + up + Vector2(0, -12.0), corner + up]), CornerPaper.MARKER_BLACK, 2.0, true)


## A box drawn by hand, with a tick in it when the job is done.
class TickBox:
	extends Control

	const BoxPaper := preload("res://ui/paper_theme.gd")
	const BoxIcon := preload("res://ui/marker_icon.gd")

	var finished: bool = false:
		set(value):
			finished = value
			queue_redraw()
	## Started but not finished: one pen stroke across the box.
	var half: bool = false:
		set(value):
			half = value
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(38, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var corners := PackedVector2Array([Vector2(3, 9), Vector2(33, 7), Vector2(34, 38), Vector2(4, 39), Vector2(3, 9)])
		draw_polyline(corners, BoxPaper.MARKER_BLACK, 2.0, true)
		if half and not finished:
			draw_polyline(PackedVector2Array([Vector2(7, 34), Vector2(17, 25), Vector2(30, 11)]), BoxPaper.MARKER_BLACK, 3.0, true)
		if finished:
			for stroke: PackedVector2Array in BoxIcon.strokes_for("tick"):
				var line := PackedVector2Array()
				for point: Vector2 in stroke:
					line.append(Vector2(1, -4) + point * 44.0)
				draw_polyline(line, BoxPaper.TICK_GREEN, 3.5, true)


## Handwriting with a pen line through it.
class StruckLabel:
	extends Label

	const LinePaper := preload("res://ui/paper_theme.gd")

	var struck: bool = false:
		set(value):
			struck = value
			queue_redraw()

	func _draw() -> void:
		if not struck:
			return
		var lines: int = maxi(get_line_count(), 1)
		var step: float = size.y / float(lines)
		for line: int in lines:
			var y: float = step * (float(line) + 0.56)
			# One line is struck as far as its words go, a wrapped one right across.
			var written: float = get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					get_theme_font_size("font_size")).x
			var width: float = minf(size.x, written if lines == 1 else size.x)
			var points := PackedVector2Array([Vector2(34, y + 1.5), Vector2(34 + (width - 34) * 0.35, y - 1.5),
					Vector2(width * 0.7, y + 1.0), Vector2(width + 6.0, y - 1.0)])
			draw_polyline(points, LinePaper.MARKER_BLACK, 2.0, true)
