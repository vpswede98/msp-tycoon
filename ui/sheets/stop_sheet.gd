class_name StopSheet
extends "res://ui/sheets/sheet.gd"
## The owner's own planning note for the hours the server has to be off: what to do, a
## line drawn across the night with the time it is off filled in, now or tonight, and
## whether the customers are told first. When a stop is planned the note says so, and it
## can be called off.
##
## The sheet only asks. The words come from data/stop.json.

## `what` holds "mem2", "disk146" and "network", one or more of them, or only "move". `when` is "now" or "tonight".
## `by_hand` is true for what the player does: everything but the network, and what Jocke does at night.
signal stop_requested(what: Array, when: String, told: bool, by_hand: bool)
signal cancel_requested
signal note_requested(note_id: String)

const Leaflet := preload("res://ui/sheets/isp_sheet.gd")

const NOTE_ID := "upgrade"
## The order things are done and named in.
const ORDER: PackedStringArray = ["mem2", "disk146", "network", "move"]
const SHOP_FILE := "res://data/shop.json"
const PEOPLE_FILE := "res://data/customers.json"
## A customer in one of these states has something running that can be missed.
const ON_IT: PackedStringArray = ["reached", "invoiced", "paid"]
const INSIDE := 800.0

var _words: Dictionary = {}
var _told_to: String = ""   # the names the mail goes to
var _what: Array = []
var _page: SquaredPage
var _lines: VBoxContainer
var _night: NightLine
var _off: Label
var _when_row: HBoxContainer
var _tell_part: HBoxContainer
var _tell_line: Label
var _planned: Label
var _status: Label
var _go: Button
var _cancel_button: Button
var _boxes: Dictionary = {}      # part -> its box on the note
var _planned_when: String = "tonight"
var _when: Dictionary = {}       # "now", "tonight" -> the same
var _tell: Button
var _is_planned: bool = false
var _parts: Dictionary = {}      # part -> its entry in the shop's data
var _people: Dictionary = {}     # the parsed data/customers.json


func _init() -> void:
	super()
	sheet_size = Vector2(930, 420)
	_title.theme_type_variation = "Hand"
	for entry: Variant in _read(SHOP_FILE).get("items", []) as Array:
		_parts[str((entry as Dictionary).get("id", ""))] = entry
	_people = _read(PEOPLE_FILE)
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit("vlan" if _what == ["network"] else NOTE_ID))

	_page = SquaredPage.new()
	content.add_child(_page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_page.add_child(column)
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 0)
	column.add_child(_lines)
	_night = NightLine.new()
	column.add_child(_night)
	_off = make_text("")
	column.add_child(_off)
	column.add_child(_gap(4.0))

	_when_row = HBoxContainer.new()
	_when_row.add_theme_constant_override("separation", 30)
	column.add_child(_when_row)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for key: String in ["now", "tonight"]:
		var box: Button = _pen_box()
		box.button_group = group
		box.toggled.connect(func(_on: bool) -> void: _follow())
		_when_row.add_child(box)
		_when[key] = box
	_tell_part = HBoxContainer.new()
	_tell_part.add_theme_constant_override("separation", 14)
	column.add_child(_tell_part)
	_tell = _pen_box()
	_tell_part.add_child(_tell)
	_tell_line = make_text("", "Small")
	_tell_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tell_part.add_child(_tell_line)
	_planned = make_text("")
	column.add_child(_planned)

	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 14)
	content.add_child(last)
	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	last.add_child(_status)
	_go = make_button("", "tick")
	_go.pressed.connect(_on_go)
	last.add_child(_go)
	_cancel_button = make_button("", "cross")
	_cancel_button.pressed.connect(func() -> void:
		if not is_double_click():
			_say("", false)
			cancel_requested.emit())
	last.add_child(_cancel_button)


## Show the note and open the sheet. `words` is the parsed data/stop.json, `firm` the
## host's "firm", `device` its "devices.server". `what` is what can be done now: the parts
## that have come and are not in yet ("network" is the switch and the router), or ["move"]. It is not read while a stop is planned.
## Call it again when the firm has changed.
func show_stop(words: Dictionary, firm: Dictionary, device: Dictionary, what: Array) -> void:
	_words = words
	var plan: Dictionary = firm.get("stop", {}) as Dictionary
	var was_planned: bool = _is_planned
	_is_planned = not plan.is_empty()
	_planned_when = str(plan.get("when", "tonight"))
	var wanted: Array = _in_order(plan.get("what", []) as Array if _is_planned else what)
	var fresh: bool = not is_open or was_planned != _is_planned or wanted != _what
	_what = wanted
	if fresh:
		_say("", false)
	var hands: bool = str(plan.get("hands", "")) == "open"
	set_title(_word("title_open" if hands else "title_planned" if _is_planned else "title_network" if _what == ["network"] else "title"))
	if fresh or _lines.get_child_count() == 0:
		_fill_lines(device)
	var names: String = _names(_on_it(firm))
	_told_to = names

	for key: String in _when:
		var box: Button = _when[key]
		box.text = _word("tonight_jocke" if key == "tonight" and not _is_by_hand(_what, key) else key)
		if fresh:
			box.set_pressed_no_signal(false)
			box.queue_redraw()
	if fresh:
		_tell.set_pressed_no_signal(false)
		_tell.queue_redraw()
	_tell.text = _word("tell")
	_tell_line.text = _word("tell_one" if _on_it(firm).size() == 1 else "tell_many", {"names": names})
	var open_plan: bool = not _is_planned and not _what.is_empty()
	_when_row.visible = open_plan
	_tell_part.visible = open_plan and names != ""
	_go.visible = open_plan
	_night.visible = not _what.is_empty()
	_planned.visible = _is_planned
	_cancel_button.visible = _is_planned and (hands or str(plan.get("hands", "")) == "")
	_cancel_button.text = _word("cancel_open" if hands else "cancel")
	if _is_planned:
		var told: bool = bool(plan.get("told", false))
		var knows: String = "" if names == "" else _word("planned_told", {"names": names}) if told else _word("planned_quiet")
		_planned.text = (knows + " " + _word(("planned_hands_move" if _what.has("move") else "planned_hands") if hands else "planned_go")).strip_edges()
	_first_focus = null
	if open_plan:
		_first_focus = _boxes[_what[0]] if _what.size() > 1 else _when["now"]
	_follow()
	open_sheet()


## The host's answer to the stop or to calling it off: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))
	refit()


## Who got a mail about this stop and what it says, or "" when there is nobody to tell.
func mail_text(what: Array, when: String) -> String:
	var minutes: int = 0
	for part: Variant in what:
		minutes = maxi(minutes, _minutes_for(str(part)))
	return "" if _told_to == "" else _word("mail_" + when + ("_network" if what.has("network") else ""), {"names": _told_to, "thing": _word("thing_server"),
			"time": _time(minutes), "until": _clock(23 * 60 + minutes)})


## Wrapped lines find their height a frame or two after they get their width.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	if is_open:
		_layout()


func _fill_lines(device: Dictionary) -> void:
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	_boxes.clear()
	if _what.is_empty():
		_lines.add_child(make_text(_word("nothing")))
		return
	var values: Dictionary = {}
	for key: String in ["memory", "disk"]:
		values[key] = _size(key, int((device.get(key, {}) as Dictionary).get("total", 0)))
	for part: Variant in _what:
		var item: Dictionary = _item(str(part))
		# With one thing to do there is nothing to choose, so it has a line and no box.
		if _is_planned or _what.size() == 1:
			var line: Label = make_text(str(item.get("do", "")), "Hand")
			line.add_theme_font_size_override("font_size", 28)
			_lines.add_child(line)
		else:
			var box: Button = _pen_box()
			box.text = str(item.get("do", ""))
			box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.set_pressed_no_signal(true)
			box.toggled.connect(func(_on: bool) -> void: _follow())
			_lines.add_child(box)
			_boxes[part] = box
		if _is_planned:
			continue
		for key: String in (_parts.get(part, {}) as Dictionary).get("gives", {}) as Dictionary:
			values["after"] = _size(key, int(((_parts[part] as Dictionary)["gives"] as Dictionary)[key]))
		var under := MarginContainer.new()
		under.add_theme_constant_override("margin_left", 44 if _boxes.has(part) else 2)
		under.add_theme_constant_override("margin_bottom", 6)
		_lines.add_child(under)
		var about: Label = make_text(Paper.fill(str(item.get("about", "")), values), "Small")
		about.custom_minimum_size.x = INSIDE - 60.0
		under.add_child(about)
	if not _is_planned:
		var why := PackedStringArray()
		if _what != ["network"]:
			why.append(_word("why_move" if _what.has("move") else "why"))
		if _what.has("network"):
			why.append(_word("why_network"))
		_lines.add_child(make_text(" ".join(why)))


## The drawn night and the lines that go with it follow the boxes.
func _follow() -> void:
	var chosen: Array = _chosen()
	var minutes: int = 0
	for part: Variant in chosen:
		minutes = maxi(minutes, _minutes_for(str(part)))
	var when: String = _planned_when if _is_planned else _chosen_time()
	_night.show_off(when if minutes > 0 else "", minutes, _word("axis_now"), _word("axis_off"))
	var text: String = ""
	if minutes > 0:
		var values: Dictionary = {"time": _time(minutes), "until": _clock(23 * 60 + minutes)}
		text = _word("off_from" if when == "tonight" else "off", values)
		if chosen.size() > 1:
			text += " " + _word("together_network" if chosen.has("network") else "together")
	_off.text = text
	_off.visible = not _what.is_empty()
	_go.text = _word("do_it" if when != "tonight" else "stay" if _is_by_hand(chosen, when) else "plan_it")
	if _status.text in [_word("no_work"), _word("no_time")]:
		_say("", false)
	refit()


func _on_go() -> void:
	if is_double_click():
		return
	var what: Array = _chosen()
	var when: String = _chosen_time()
	if what.is_empty() or when == "":
		_say(_word("no_work" if what.is_empty() else "no_time"), true)
		refit()
		return
	_say("", false)
	stop_requested.emit(what, when, _tell.button_pressed and _tell_part.visible, _is_by_hand(what, when))


static func _is_by_hand(what: Array, when: String) -> bool:
	return not what.has("network") and (when == "now" or not what.has("move"))


## What is ticked, or the one thing there is.
func _chosen() -> Array:
	return _what.filter(func(part: Variant) -> bool: return not _boxes.has(part) or (_boxes[part] as Button).button_pressed)


func _chosen_time() -> String:
	for key: String in _when:
		if (_when[key] as Button).button_pressed:
			return key
	return ""


func _in_order(what: Array) -> Array:
	var sorted: Array = []
	for part: String in ORDER:
		if what.has(part):
			sorted.append(part)
	return sorted


## The customers who have something running, in the order they came.
func _on_it(firm: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var customers: Dictionary = firm.get("customers", {}) as Dictionary
	for id: String in customers:
		if ON_IT.has(str((customers.get(id, {}) as Dictionary).get("state", "none"))):
			found.append(id)
	return found


## "Micke, Gittan and Zeb". Where somebody else has the computer, it is their name.
func _names(ids: Array[String]) -> String:
	var called := PackedStringArray()
	for id: String in ids:
		var person: Dictionary = (_people.get("customers", {}) as Dictionary).get(id, {}) as Dictionary
		called.append(str(person.get("tries", person.get("called", id.capitalize()))))
	if called.size() < 2:
		return "".join(called)
	return _word("and", {"first": ", ".join(called.slice(0, -1)), "last": called[-1]})


func _item(part: String) -> Dictionary:
	return (_words.get("items", {}) as Dictionary).get(part, {}) as Dictionary


## How long the server is off for it.
func _minutes_for(part: String) -> int:
	if _item(part).has("minutes"):
		return int(_item(part)["minutes"])
	return int(_people.get("move_minutes", 0)) if part == "move" else int((_parts.get(part, {}) as Dictionary).get("minutes", 0))


func _size(key: String, amount: int) -> String:
	return _word("mb" if key == "memory" else "gb", {"n": Paper.number(amount)})


static func _read(file: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else {}
	return parsed as Dictionary if parsed is Dictionary else {}


func _time(minutes: int) -> String:
	@warning_ignore("integer_division")
	return _word("hours", {"n": minutes / 60}) if minutes % 60 == 0 and minutes > 60 else _word("minutes", {"n": minutes})


func _clock(minute: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d" % [(minute / 60) % 24, minute % 60]


## A box drawn in pen, with the owner's handwriting beside it.
func _pen_box() -> Button:
	var box: Button = Leaflet.SlipBox.new()
	box.add_theme_font_override("font", Paper.hand_font())
	box.add_theme_font_size_override("font_size", 28)
	# Lit from behind it would blot out the squares. A pencil line under it says the same.
	var under: StyleBoxFlat = box.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	under.border_width_bottom = 2
	under.border_color = Paper.PENCIL
	for state: String in ["hover", "hover_pressed"]:
		box.add_theme_stylebox_override(state, under)
	return box


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


## A page torn out of a squared pad: the little squares, and the row of holes along the
## top where it hung on the wire, some of them torn right through.
class SquaredPage:
	extends MarginContainer

	const PadPaper := preload("res://ui/paper_theme.gd")
	const SQUARE := 19.0
	const LINE := Color("dcd9cd")

	func _init() -> void:
		add_theme_constant_override("margin_left", 30)
		add_theme_constant_override("margin_right", 34)
		add_theme_constant_override("margin_top", 34)
		add_theme_constant_override("margin_bottom", 18)

	func _draw() -> void:
		var tear := RandomNumberGenerator.new()
		tear.seed = 23
		var outline := PackedVector2Array([Vector2(size.x, size.y), Vector2(0, size.y), Vector2(0, 6)])
		var x: float = 13.0
		while x < size.x - 12.0:
			# Up over the paper between two holes, then down into the hole that is left.
			outline.append(Vector2(x - 6.0, 5.0 + tear.randf_range(-3.0, 2.0)))
			if tear.randf() < 0.72:
				outline.append(Vector2(x - 4.0, 13.0))
				outline.append(Vector2(x, 16.0))
				outline.append(Vector2(x + 4.0, 13.0))
			outline.append(Vector2(x + 6.0, 4.0 + tear.randf_range(-3.0, 3.0)))
			x += 19.0
		outline.append(Vector2(size.x, 5.0))
		draw_colored_polygon(outline, PadPaper.PAPER_LIGHT)
		x = 8.0
		while x < size.x:
			draw_line(Vector2(x, 24.0), Vector2(x, size.y - 1.0), LINE, 1.0)
			x += SQUARE
		var y: float = 24.0
		while y < size.y:
			draw_line(Vector2(1.0, y), Vector2(size.x - 1.0, y), LINE, 1.0)
			y += SQUARE
		outline.append(outline[0])
		draw_polyline(outline, PadPaper.PENCIL, 1.0, true)


## The night drawn as a line: now at one end, a break, then the hours from 23. The time
## the server is off is filled in with pen strokes.
class NightLine:
	extends Control

	const NightPaper := preload("res://ui/paper_theme.gd")
	const HOUR := 82.0
	const NOW_X := 26.0
	const LATE_X := 26.0 + 82.0 * 4.0
	const Y := 52.0

	var _when: String = ""
	var _minutes: int = 0
	var _now: String = ""
	var _off: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(NOW_X + HOUR * 8.6, 88.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_off(when: String, minutes: int, now_word: String, off_word: String) -> void:
		_when = when
		_minutes = minutes
		_now = now_word
		_off = off_word
		queue_redraw()

	## Where the server is off, from left to right.
	func off_span() -> Rect2:
		if _when == "":
			return Rect2()
		return Rect2(LATE_X if _when == "tonight" else NOW_X, Y - 27.0, HOUR * float(_minutes) / 60.0, 24.0)

	func _draw() -> void:
		var hand: Font = NightPaper.hand_font()
		var ink: Color = NightPaper.MARKER_BLACK
		var broken: float = LATE_X - HOUR * 0.5
		draw_polyline(PackedVector2Array([Vector2(4, Y + 1), Vector2(130, Y - 0.5), Vector2(broken - 9, Y + 0.5)]), ink, 2.0, true)
		draw_polyline(PackedVector2Array([Vector2(broken + 7, Y), Vector2(480, Y + 1.5), Vector2(LATE_X + HOUR * 4.4, Y - 0.5)]), ink, 2.0, true)
		for x: float in [broken - 9.0, broken + 7.0]:
			draw_polyline(PackedVector2Array([Vector2(x + 4, Y - 9), Vector2(x - 4, Y + 10)]), ink, 2.0, true)
		_tick(NOW_X, _now, hand)
		for hour: int in 5:
			_tick(LATE_X + HOUR * float(hour) + [0.0, 1.0, -1.5, 0.5, 2.0][hour], str([23, 0, 1, 2, 3][hour]), hand)
		var off: Rect2 = off_span()
		if off.size.x <= 0.0:
			return
		var pen := RandomNumberGenerator.new()
		pen.seed = 7
		var x: float = off.position.x + 3.0
		while x < off.end.x - 1.0:
			var top: float = off.position.y + pen.randf_range(-2.0, 3.0)
			draw_line(Vector2(x, off.end.y + pen.randf_range(-3.0, 1.0)), Vector2(minf(x + 9.0, off.end.x + 2.0), top), NightPaper.SNOW_DUSK, 2.0, true)
			x += pen.randf_range(4.6, 6.6)
		draw_polyline(PackedVector2Array([off.position + Vector2(0, 24), off.position + Vector2(0.5, 0), off.position + Vector2(off.size.x * 0.5, -1.5),
				Vector2(off.end.x, off.position.y + 0.5), off.end]), ink, 2.0, true)
		draw_string(hand, Vector2(off.end.x + 9.0, off.end.y - 4.0), _off, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)

	func _tick(x: float, text: String, hand: Font) -> void:
		draw_line(Vector2(x, Y - 6.0), Vector2(x + 0.5, Y + 8.0), NightPaper.MARKER_BLACK, 2.0, true)
		var width: float = hand.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(hand, Vector2(x - width * 0.5, Y + 30.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, NightPaper.MARKER_BLACK)
