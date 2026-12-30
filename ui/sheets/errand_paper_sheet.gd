class_name ErrandPaperSheet
extends "res://ui/sheets/sheet.gd"
## The paper somebody of ours takes along to the school. The player picks the lines, and there is not room for all of them. What to change
## is said with a way and one value, and it is typed in there exactly as it stands here. On the phone only that line is shown.

signal written(lines: Array, way: String, value: String)
signal binder_requested

const Filter := preload("res://ui/address_filter.gd")
const WHAT := "what"

var _words: Dictionary = {}
var _who: String = ""
var _intro: Label
var _count: Label
var _rows: VBoxContainer
var _boxes: Dictionary[String, CheckBox] = {}
var _ways: VBoxContainer
var _way_boxes: Dictionary[String, CheckBox] = {}
var _value_name: Label
var _value: LineEdit
var _says: Label
var _problem: Label
var _binder: Button
var _go: Button
var _room: int = 5
var _on_phone: bool = false
var _keeps: bool = false       # what is ticked is the player's, and is not written over


func _init() -> void:
	super()
	sheet_size = Vector2(1120, 420)
	_words = OutWork.read_file(Staff.PATH)["paper"]
	_intro = make_text("")
	content.add_child(_intro)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	content.add_child(_rows)
	for id: String in Staff.LINES:
		_rows.add_child(_line(id))
	_count = make_text("", "Small")
	content.add_child(_count)
	content.add_child(HSeparator.new())
	_ways = VBoxContainer.new()
	_ways.add_theme_constant_override("separation", 6)
	content.add_child(_ways)
	_ways.add_child(make_heading("What is to be changed"))
	var group := ButtonGroup.new()
	var pairs := GridContainer.new()
	pairs.columns = 2
	pairs.add_theme_constant_override("h_separation", 30)
	_ways.add_child(pairs)
	for id: String in Staff.WAYS:
		var box := CheckBox.new()
		box.text = str(_words["ways"][id]["name"])
		box.button_group = group
		box.toggled.connect(func(on: bool) -> void:
			if on:
				_follow_way(true))
		pairs.add_child(box)
		_way_boxes[id] = box
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_ways.add_child(row)
	_value_name = Label.new()
	_value_name.custom_minimum_size.x = 170.0
	row.add_child(_value_name)
	_value = LineEdit.new()
	_value.custom_minimum_size.x = 220.0
	_value.keep_editing_on_text_submit = true
	_value.text_changed.connect(func(_text: String) -> void: _show_says())
	_value.text_submitted.connect(func(_text: String) -> void: _send())
	Filter.attach(_value)
	row.add_child(_value)
	_says = make_text("", "Hand")
	_says.add_theme_font_size_override("font_size", 22)
	row.add_child(_says)
	_problem = make_text("", "Problem")
	_problem.custom_minimum_size.y = 28.0
	content.add_child(_problem)
	var ends := HBoxContainer.new()
	ends.alignment = BoxContainer.ALIGNMENT_END
	ends.add_theme_constant_override("separation", 12)
	content.add_child(ends)
	_binder = make_button("")
	_binder.pressed.connect(func() -> void:
		if not is_double_click():
			binder_requested.emit())
	ends.add_child(_binder)
	_go = make_button("", "tick")
	_go.pressed.connect(func() -> void:
		if not is_double_click():
			_send())
	ends.add_child(_go)


func _line(id: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var box := CheckBox.new()
	box.text = str(_words["lines"][id]["name"])
	box.custom_minimum_size = Vector2(338, 34)
	box.toggled.connect(func(on: bool) -> void: _on_line(id, on))
	row.add_child(box)
	var text: Label = make_text(str(_words["lines"][id]["text"]).format({"what": "..."}), "Hand")
	text.add_theme_font_size_override("font_size", 21)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.name = "Text"
	row.add_child(text)
	_boxes[id] = box
	return row


## `staff` is firm.staff. With `on_phone` somebody waits at the other end, and only what to change is asked for. `who` goes with this paper when it is not the one who
## is hired: Zeb is nobody's name in data/staff.json.
func show_paper(staff: Dictionary, on_phone: bool = false, who: String = "") -> void:
	var fresh: bool = not is_open or on_phone != _on_phone
	_on_phone = on_phone
	_room = int(staff["room"])
	_who = CareErrand.called(who if who != "" else str(staff["hired"]))
	set_title(_who if on_phone else str(_words["head"]).format({"who": _who}))
	_intro.text = str(_words["on_phone" if on_phone else "intro"]).format({"who": _who, "room": _room})
	var paper: Dictionary = staff["paper"]
	for id: String in _boxes:
		var row: Control = _boxes[id].get_parent() as Control
		row.visible = not on_phone and (staff["can_write"] as Array).has(id)
		(row.get_node("Text") as Label).text = str(_words["lines"][id]["text"]).format({"who": _who, "what": "..."})
		if fresh:
			_boxes[id].set_pressed_no_signal((paper.get("lines", []) as Array).has(id) and row.visible)
	if fresh:
		_problem.text = ""
		for id: String in _way_boxes:
			_way_boxes[id].set_pressed_no_signal(id == str(paper.get("way", "")))
		_value.text = str(paper.get("value", ""))
	_count.visible = not on_phone
	_binder.visible = not on_phone and not (staff["things"] as Array).has("binder")
	var binder: Dictionary = OutWork.read_file(Staff.PATH)["things"]["binder"]
	_binder.text = "%s, %s" % [binder["name"], Paper.kr(int(binder["price"]))]
	_binder.tooltip_text = str(binder["line"])
	_go.text = str(_words["say_it" if on_phone else "give_it"]).format({"who": _who})
	_follow_way(false)
	_show_count()
	refit()
	open_sheet()


func show_result(reply: Dictionary) -> void:
	_problem.text = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
	refit()


func _picked() -> Array:
	return Array(Staff.LINES).filter(func(id: String) -> bool: return _boxes[id].button_pressed)


func _way() -> String:
	for id: String in _way_boxes:
		if _way_boxes[id].button_pressed:
			return id
	return ""


func _on_line(id: String, on: bool) -> void:
	_problem.text = ""
	if on and _picked().size() > _room:
		_boxes[id].set_pressed_no_signal(false)
		_problem.text = str(_words["full"])
	_follow_way(false)
	_show_count()


func _show_count() -> void:
	_count.text = str(_words["count"]).format({"n": _picked().size(), "room": _room})


func _follow_way(emptied: bool) -> void:
	_ways.visible = _on_phone or _boxes[WHAT].button_pressed
	var way: String = _way()
	_value_name.text = str(_words["ways"][way]["field"]) if way != "" else ""
	_value_name.visible = way != ""
	_value.visible = way != ""
	if emptied:
		_value.text = ""
		if _value.is_visible_in_tree():
			_value.grab_focus()
	_show_says()
	refit()


## The line as it is going to stand there.
func _show_says() -> void:
	var way: String = _way()
	var value: String = _value.text.strip_edges()
	var said: String = ""
	if way != "" and value != "":
		var shown: String = StaffErrand.how_long(int(value)) if way == "time" and value.is_valid_int() else value
		said = str(_words["ways"][way]["text"]).format({"value": shown})
	_says.text = said
	(_boxes[WHAT].get_parent().get_node("Text") as Label).text = str(_words["lines"][WHAT]["text"]).format({"what": said if said != "" else "..."})


func _send() -> void:
	var lines: Array = _picked()
	if (_on_phone or lines.has(WHAT)) and _way() == "":
		_problem.text = str(_words["no_way"])
		refit()
		return
	written.emit(lines, _way(), _value.text.strip_edges())
