class_name NotePage
extends "res://ui/sheets/sheet.gd"
## One paper that is read and answered: a paper from the hooks, the note for the window, somebody's letter. It has the words, what
## happens if nobody does anything, and what can be done with it. The sheet only shows and asks.

signal chosen(id: String)

const INK_BLUE := Color("2b437c")   ## the pen of ui/pen.gd
const WIDE := 860.0
const HAND_SIZE := 25
const MOST := 560.0     ## higher than this the words scroll
const SPEAKER := 128.0  ## the room for a name beside what somebody says on the telephone

var _scroll: ScrollContainer
var _lines: VBoxContainer
var _ways: VBoxContainer
var _problem: Label
var _double: bool = false
var _spoke_last: String = ""


func _init() -> void:
	super()
	sheet_size = Vector2(WIDE, 300)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(_scroll)
	_lines = VBoxContainer.new()
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines.add_theme_constant_override("separation", 10)
	_scroll.add_child(_lines)
	content.add_child(HSeparator.new())
	_ways = VBoxContainer.new()
	_ways.add_theme_constant_override("separation", 8)
	content.add_child(_ways)
	_problem = make_text("", "Problem")
	_problem.visible = false
	content.add_child(_problem)


## `page` is {"title", "lines": [what stands on it, or {"who", "text"} for what somebody says], "hand": true when it is written by hand, "small": what stands first in small letters,
## "waits": what happens if it waits, "foot": what is to be known before choosing, "buttons": [{"id", "text", "icon", "problem": why not now, "small": what it leads to, under the button}],
## "must": true when it cannot be put away without an answer}.
func show_page(page: Dictionary) -> void:
	var was_open: bool = is_open
	set_title(str(page["title"]))
	_close_button.visible = not bool(page.get("must", false))
	for list: Node in [_lines, _ways]:
		for child: Node in list.get_children():
			list.remove_child(child)
			child.queue_free()
	if str(page.get("small", "")) != "":
		_lines.add_child(make_text(str(page["small"]), "Small"))
	_spoke_last = ""
	for line: Variant in page.get("lines", []) as Array:
		if line is Dictionary:
			_lines.add_child(_spoken(line as Dictionary))
			continue
		var text: Label = make_text(str(line), "Hand" if bool(page.get("hand", false)) else "")
		if bool(page.get("hand", false)):
			text.add_theme_font_size_override("font_size", HAND_SIZE)
		_lines.add_child(text)
	if str(page.get("waits", "")) != "":
		var waits: Label = make_text(str(page["waits"]), "Hand")
		waits.add_theme_font_size_override("font_size", HAND_SIZE)
		waits.add_theme_color_override("font_color", Paper.FAULT_RED.darkened(0.25))
		_lines.add_child(waits)
	if str(page.get("foot", "")) != "":
		_ways.add_child(make_text(str(page["foot"]), ""))
	_first_focus = null
	# Side by side as far as there is room. One that says why it cannot be pressed has a row of its own.
	var row: HFlowContainer = null
	for one: Dictionary in page.get("buttons", []) as Array:
		if str(one.get("small", "")) != "":
			_ways.add_child(_way(one))
			_ways.add_child(make_text(str(one["small"])))
			row = null
			continue
		if str(one.get("problem", "")) != "":
			_ways.add_child(_way(one))
			row = null
			continue
		if row == null:
			row = HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 12)
			row.add_theme_constant_override("v_separation", 8)
			_ways.add_child(row)
		row.add_child(_way(one))
	_problem.visible = false
	refit()
	open_sheet()
	if not was_open:
		_scroll.scroll_vertical = 0
	_fit_words()


## Who says it stands in front of it, once for as long as the same one goes on. What the player says is in blue, as on Zeb's drawing.
func _spoken(line: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var who: String = str(line["who"])
	var is_you: bool = bool(line.get("you", false))
	var name: Label = make_text(who if who != _spoke_last else "", "Hand")
	name.add_theme_font_size_override("font_size", HAND_SIZE)
	name.add_theme_color_override("font_color", INK_BLUE if is_you else Paper.MARKER_BLACK)
	name.size_flags_horizontal = Control.SIZE_FILL
	name.custom_minimum_size.x = SPEAKER
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(name)
	var text: Label = make_text(str(line["text"]), "")
	text.size_flags_vertical = Control.SIZE_SHRINK_END
	if is_you:
		text.add_theme_color_override("font_color", INK_BLUE)
	row.add_child(text)
	_spoke_last = who
	return row


func _way(one: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var button: Button = make_button(str(one["text"]), str(one.get("icon", "")))
	row.add_child(button)
	var why: String = str(one.get("problem", ""))
	button.disabled = why != ""
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	button.pressed.connect(func() -> void:
		if not is_double_click():
			chosen.emit(str(one["id"])))
	if why != "":
		var text: Label = make_text(why, "Small")
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
	elif _first_focus == null:
		_first_focus = button
	return row


## The host said no.
func show_result(reply: Dictionary) -> void:
	_problem.text = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
	_problem.visible = _problem.text != ""
	refit()


## Wrapped words know their height a frame after their width, and a sheet that is on its way in keeps the size it had.
func _fit_words() -> void:
	for i: int in 3:
		if not is_inside_tree():
			return
		_scroll.custom_minimum_size.y = _words_height()
		_layout()
		await get_tree().process_frame
	while is_inside_tree() and is_open and _tween != null and _tween.is_valid() and _tween.is_running():
		await get_tree().process_frame
	_scroll.custom_minimum_size.y = _words_height()
	_layout()


## As high as the words are, but never so high that what is under them does not get room on the screen.
func _words_height() -> float:
	var under: float = _margin.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	return minf(_lines.get_combined_minimum_size().y, clampf(size.y - 60.0 - under, 120.0, MOST))
