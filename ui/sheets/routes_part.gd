extends VBoxContainer
## The part "Routes" of a router's page: the networks it is on, its line, and the ways somebody has told it of, with a form under them. It is
## opened with a button and stands in the place of the page it was opened from. The sheet around it is router5_sheet.gd, which lends it its
## fields and rows, sends what is asked for and hands over the answer.

signal set_requested(id: int, to: String, mask: String, via: String, distance: int)
signal remove_requested(id: int)
signal back_requested

const Filter := preload("res://ui/address_filter.gd")
const Paper := preload("res://ui/paper_theme.gd")
const NOTE := "static_routes"
const COLUMNS: Dictionary = {"to": 196.0, "mask": 196.0, "via": 196.0, "distance": 96.0, "now": 268.0}
const LINE := 34.0
const LINES_SHOWN := 9

var _sheet: Sheet
var _state: Dictionary = {}
var _room: int = 0
var _editing: int = 0
var _asked_for: String = ""   # what the last request was about, in words
var _fields: Dictionary = {}  # "to", "mask", "via", "distance" -> {"edit", "mark"}
var _scroll: ScrollContainer
var _list: VBoxContainer
var _title: Label
var _full: Label
var _problem: Label
var _go: Button
var _cancel: Button


func _init(sheet: Sheet) -> void:
	_sheet = sheet
	add_theme_constant_override("separation", 6)
	visible = false
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	add_child(top)
	var heading: Label = _sheet.make_heading(_word("routes_head"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var about: Button = _sheet.make_button(_word("about_routes"), "note")
	about.pressed.connect(func() -> void: _sheet.emit_signal("note_requested", NOTE))
	top.add_child(about)
	var back: Button = _sheet.make_button(_word("routes_back"))
	back.name = "Back"
	back.pressed.connect(func() -> void: back_requested.emit())
	top.add_child(back)
	add_child(_sheet.make_text(_word("routes_line")))

	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 0)
	add_child(table)
	var heads: HBoxContainer = _sheet.call("_columns")
	table.add_child(_sheet.call("_in_line", heads, 28.0, Paper.PENCIL) as Control)
	for key: String in COLUMNS:
		heads.add_child(_sheet.call("_cell", _word("route_" + key), float(COLUMNS[key]), "Small") as Control)
	_scroll = _sheet.call("_list_in", table)
	_list = _scroll.get_child(0) as VBoxContainer

	var form_top := HBoxContainer.new()
	form_top.add_theme_constant_override("separation", 8)
	add_child(form_top)
	form_top.add_child(_sheet.call("_pointer_slot", "routes", false) as Control)
	((_sheet.get("_pointers") as Dictionary)["routes"] as Control).position.y = 2.0
	_title = _sheet.make_heading("")
	form_top.add_child(_title)
	var form: HBoxContainer = _sheet.call("_columns")
	add_child(form)
	for key: String in ["to", "mask", "via", "distance"]:
		_fields[key] = _sheet.call("_slim_field", form, _word("route_" + key), "", float(COLUMNS[key]), _send)
		_edit(key).custom_minimum_size.y = 36.0
		_edit(key).name = "Route" + key.capitalize()
		if key != "distance":
			Filter.attach(_edit(key))
	_edit("distance").max_length = 3
	_edit("distance").text_changed.connect(_only_digits)
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	ends.size_flags_vertical = Control.SIZE_SHRINK_END
	form.add_child(ends)
	_cancel = _sheet.call("_add_button", "Cancel", cancel)
	ends.add_child(_cancel)
	_go = _sheet.call("_add_button", "", _send)
	ends.add_child(_go)
	_full = _sheet.make_text("", "Small")
	add_child(_full)
	_problem = _sheet.make_text("", "Problem")
	_problem.visible = false
	add_child(_problem)
	_sheet.call("_watch", _fields, _problem)
	empty()


func _word(key: String, values: Dictionary = {}) -> String:
	return str(_sheet.call("_own", key, values))


func _edit(key: String) -> LineEdit:
	return (_fields[key] as Dictionary)["edit"] as LineEdit


func _only_digits(text: String) -> void:
	var kept: String = ""
	for letter: String in text:
		if letter >= "0" and letter <= "9":
			kept += letter
	if kept != text:
		var at: int = maxi(_edit("distance").caret_column - 1, 0)
		_edit("distance").text = kept
		_edit("distance").caret_column = at


func routes() -> Array:
	return _state.get("routes", []) as Array


func _with(id: int) -> Dictionary:
	for route: Dictionary in routes():
		if int(route["id"]) == id:
			return route
	return {}


## The line of a route, or null. Its buttons are called Edit and Remove.
func row(id: int) -> Control:
	for line: Node in _list.get_children():
		if int(line.get_meta("route_id", 0)) == id:
			return line as Control
	return null


func button(id: int, button_name: String) -> Button:
	var line: Control = row(id)
	return line.find_child(button_name, true, false) as Button if line != null else null


## The field the cursor begins in.
func first_field() -> Control:
	return _edit("to")


func is_changing() -> bool:
	return _editing != 0


# ---------------------------------------------------------------------------
# Showing

## `room` is how many this model holds.
func fill(state: Dictionary, room: int) -> void:
	_state = state
	_room = room
	if _editing != 0 and _with(_editing).is_empty():
		empty()
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held_id: int = int(held.get_meta("rule_id", 0)) if held != null and _list.is_ancestor_of(held) else 0
	var held_name: String = str(held.name) if held_id > 0 else ""
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for net: Dictionary in _state.get("nets", []) as Array:
		var ip: int = Ip.parse(str(net.get("ip", "")))
		var mask: int = Ip.parse(str(net.get("mask", "")))
		if ip >= 0 and mask >= 0:
			_line(0, [Ip.to_text(Ip.network_of(ip, mask)), Ip.to_text(mask), _word("route_itself"), "0", _word("route_own", {"net": str(_sheet.call("_net_name", int(net.get("id", 0))))})])
	var wan: Dictionary = _state.get("wan", {}) as Dictionary
	if str(wan.get("gateway", "")) != "":
		_line(0, ["0.0.0.0", "0.0.0.0", str(wan["gateway"]), "1", _word("route_wan")])
	for route: Dictionary in routes():
		_line(int(route["id"]), [str(route["to"]), str(route["mask"]), str(route["via"]), str(int(route["distance"])), _word("route_now_" + str(route.get("now", "used")))])
	_scroll.custom_minimum_size.y = LINE * float(clampi(_list.get_child_count(), 1, LINES_SHOWN))
	_write_form()
	if held_id > 0 and button(held_id, held_name) != null:
		button(held_id, held_name).grab_focus()


## A line of the list. What the router knows by itself is written in pencil and has no buttons.
func _line(id: int, texts: Array) -> void:
	var cells: HBoxContainer = _sheet.call("_columns")
	var changing: bool = id != 0 and id == _editing
	var line: PanelContainer = _sheet.call("_in_line", cells, LINE, Paper.PAPER_DARK, Paper.PAPER_SHADE if changing else Paper.PAPER_LIGHT)
	line.set_meta("route_id", id)
	var keys: Array = COLUMNS.keys()
	for i: int in keys.size():
		var small: bool = str(keys[i]) == "now"
		var cell: Label = _sheet.call("_cell", ("> " if changing and i == 0 else "") + str(texts[i]), float(COLUMNS[keys[i]]), "Small" if small else "")
		if id == 0:
			cell.add_theme_color_override("font_color", Paper.PENCIL)
		cells.add_child(cell)
	_list.add_child(line)
	if id == 0:
		return
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cells.add_child(gap)
	(_sheet.call("_row_button", cells, id, "Edit", change.bind(id)) as Button).tooltip_text = _word("route_edit_tip", {"to": texts[0]})
	(_sheet.call("_row_button", cells, id, "Remove", _remove.bind(id)) as Button).tooltip_text = _word("route_remove_tip", {"to": texts[0]})
	if (_state.get("nets", []) as Array).size() + 1 + routes().size() > LINES_SHOWN:
		cells.add_child(Control.new())  # so that the bar at the side does not touch the buttons


func _write_form() -> void:
	var is_full: bool = _editing == 0 and routes().size() >= _room
	_title.text = _word("route_change", {"to": str(_with(_editing).get("to", ""))}) if _editing != 0 else _word("route_new")
	_go.text = _word("route_save" if _editing != 0 else "route_add")
	_go.disabled = is_full
	_cancel.visible = _editing != 0
	_full.text = _word("route_full", {"max": _room}) if is_full else _word("route_help")
	for key: String in _fields:
		_edit(key).editable = not is_full


# ---------------------------------------------------------------------------
# What the player does

func empty() -> void:
	_editing = 0
	for key: String in _fields:
		_edit(key).text = "1" if key == "distance" else ""
	_sheet.call("_clear_form", _fields, _problem)
	_write_form()


func change(id: int) -> void:
	empty()
	_sheet.call("_say", "", false)
	_editing = id
	for key: String in _fields:
		_edit(key).text = str(_with(id)[key]) if key != "distance" else str(int(_with(id)[key]))
	fill(_state, _room)
	_focus("to")
	_sheet.refit()


func cancel() -> void:
	empty()
	fill(_state, _room)
	_sheet.call("_say", "Nothing changed.", false)
	_focus("to")
	_sheet.refit()


func _focus(key: String) -> void:
	if _edit(key).is_visible_in_tree():
		_edit(key).grab_focus()
		_edit(key).caret_column = _edit(key).text.length()


func _send() -> void:
	if _go.disabled:
		return
	_sheet.call("_clear_form", _fields, _problem)
	_sheet.call("_say", "", false)
	var typed: Dictionary = {}
	for key: String in _fields:
		typed[key] = _edit(key).text.strip_edges()
	var was: Dictionary = _with(_editing)
	if _editing != 0 and typed.keys().all(func(key: String) -> bool: return typed[key] == (str(int(was[key])) if key == "distance" else str(was[key]))):
		cancel()
		return
	_asked_for = _word("route_changed" if _editing != 0 else "route_added", {"to": typed["to"], "via": typed["via"]})
	# An empty number is none, and the host says which ones there are.
	set_requested.emit(_editing, typed["to"], typed["mask"], typed["via"], int(typed["distance"]))
	_sheet.refit()


func _remove(id: int) -> void:
	if bool(_sheet.call("_same_click")):
		return
	_asked_for = _word("route_gone", {"to": str(_with(id)["to"])})
	remove_requested.emit(id)


## What the host said about the last one that was sent, with `asked` "route", or taken away, with "unroute".
func answer(asked: String, ok: bool, text: String, field: String) -> void:
	if ok:
		if asked == "route":
			empty()
			fill(_state, _room)
			_focus("to")
		_sheet.call("_say", _asked_for, false)
	elif asked == "route":
		_sheet.call("_mark_form", _fields, _problem, field, text)
	else:
		_sheet.call("_say", text, true)
