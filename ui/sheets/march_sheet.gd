class_name MarchSheet
extends "res://ui/sheets/sheet.gd"
## The line about the alarm centre, taken out by itself: the number it says, how it is in each home, and the ways to send a change out, each with what it takes. Under
## them is what the homes say, and the line why it was changed. The player types the number, and nobody corrects it. It shows what the state says and sends what was chosen.

signal rolled(way: String, sites: Array, numbers: Array, who: String)
signal why_written(text: String)
signal trace_wanted(result: Dictionary)
signal whole_wanted

const FIELD_WIDE := 208.0
const NAME_WIDE := 150.0

var first: LineEdit
var second: LineEdit
var why: LineEdit
var on: String = ""                    ## the home that is chosen
var buttons: Dictionary = {}           ## what each button does -> the button. For the tests

var _words: Dictionary = {}
var _its: Dictionary = {}
var _called: Dictionary = {}           ## who -> what they are called
var _paper_was: Array = []
var _homes: VBoxContainer
var _by_hand: VBoxContainer
var _by_paper: VBoxContainer
var _said: VBoxContainer
var _why_box: VBoxContainer
var _whys: HFlowContainer
var _why_about: Label
var _problem: Label
var _late: Label
var _done: Label
var _hand_title: Label
var _paper_title: Label
var _group: ButtonGroup


func _init() -> void:
	super()
	sheet_size = Vector2(1080, 640)
	_words = March.words("sheet")
	set_title(str(_words["title"]))
	add_header_button(str(_words["whole"]), "").pressed.connect(func() -> void: whole_wanted.emit())
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.add_child(_plain(str(_words["line"]).format({"n": Standard.LINES.find("alarm") + 1})))
	first = _field()
	line.add_child(first)
	line.add_child(_plain(str(_words["and"])))
	second = _field()
	second.placeholder_text = str(_words["empty"])
	line.add_child(second)
	content.add_child(line)
	_problem = make_text("", "Problem")
	content.add_child(_problem)
	_homes = _column(6)
	content.add_child(_homes)
	content.add_child(HSeparator.new())
	_late = make_text(str(_words["late"]))
	content.add_child(_late)
	_done = make_text(str(_words["done"]))
	content.add_child(_done)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 36)
	content.add_child(both)
	for part: Array in [["by_hand", "_by_hand", "_hand_title"], ["on_paper", "_by_paper", "_paper_title"]]:
		var side: VBoxContainer = _column(8)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title: Label = make_text(str(_words[part[0]]), "Small")
		side.add_child(title)
		set(str(part[2]), title)
		var rows: VBoxContainer = _column(8)
		side.add_child(rows)
		set(str(part[1]), rows)
		both.add_child(side)
	_said = _column(6)
	content.add_child(_said)
	_why_box = _column(8)
	_why_box.add_child(HSeparator.new())
	_why_about = make_text("")
	_why_box.add_child(_why_about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	why = LineEdit.new()
	why.max_length = int(March.value("why_most"))
	why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why.text_submitted.connect(func(_text: String) -> void: _write_why())
	row.add_child(why)
	var write: Button = make_button(str(_words["write"]), "tick")
	write.pressed.connect(_write_why)
	row.add_child(write)
	_why_box.add_child(row)
	_whys = HFlowContainer.new()
	_whys.add_theme_constant_override("h_separation", 10)
	_why_box.add_child(_whys)
	content.add_child(_why_box)
	buttons["write"] = write


func _plain(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _column(apart: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", apart)
	return column


func _field() -> LineEdit:
	var field := LineEdit.new()
	field.custom_minimum_size.x = FIELD_WIDE
	field.max_length = 15
	field.text_changed.connect(func(_text: String) -> void:
		_problem.text = ""
		_show_ways())
	return field


## `its` is the state's march, and `called` what those who can go are called.
func show_march(its: Dictionary, called: Dictionary, is_taken_out: bool = false) -> void:
	_its = its
	_called = called
	var paper: Array = its["paper"]
	if is_taken_out:
		_problem.text = ""
		_clear(_said)
	if is_taken_out or paper != _paper_was:
		_paper_was = paper.duplicate()
		first.text = str(paper[0]) if not paper.is_empty() else ""
		second.text = str(paper[1]) if paper.size() > 1 else ""
	var homes: Array = its["homes"]
	if homes.all(func(home: Dictionary) -> bool: return str(home["id"]) != on):
		var off: Array = homes.filter(func(home: Dictionary) -> bool: return bool(home["off"]))
		on = str((off[0] if not off.is_empty() else homes[0])["id"]) if not homes.is_empty() else ""
	_show_homes()
	_show_ways()
	_show_why()
	refit()


func _clear(box: Node) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func numbers() -> Array:
	return [first.text.strip_edges(), second.text.strip_edges()].filter(func(text: String) -> bool: return text != "")


func _home() -> Dictionary:
	for home: Dictionary in _its["homes"]:
		if str(home["id"]) == on:
			return home
	return {}


# ---------------------------------------------------------------------------
# The homes

func _show_homes() -> void:
	_clear(_homes)
	_group = ButtonGroup.new()
	for home: Dictionary in _its["homes"]:
		var id: String = home["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_of := CheckBox.new()
		name_of.text = str(home["name"])
		name_of.button_group = _group
		name_of.button_pressed = id == on
		name_of.custom_minimum_size.x = NAME_WIDE
		name_of.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		name_of.pressed.connect(func() -> void:
			on = id
			_problem.text = ""
			_show_ways()
			refit())
		row.add_child(name_of)
		buttons["home_" + id] = name_of
		var mark := StateMark.new()
		mark.is_off = bool(home["off"])
		mark.is_open = bool(home["trying"])
		row.add_child(mark)
		var texts: Array = [_first_large(str(_words["trying" if bool(home["trying"]) else "beeps" if bool(home["off"]) else "quiet"])) + "."]
		if str(home["on_the_way"]) != "":
			texts = [_first_large(str(_words["going"]).format({"who": _who(str(home["on_the_way"])), "until": home["until"]})) + "."]
		texts.append(str(_words["lets_in"]).format({"numbers": " and ".join(PackedStringArray(home["lets_in"]))}) if not (home["lets_in"] as Array).is_empty() else str(_words["lets_in_nobody"]))
		var about: VBoxContainer = _column(2)
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		about.add_child(make_text(" ".join(PackedStringArray(texts))))
		if str(home["log"]) != "":
			about.add_child(make_text(str(home["log"]), "Mono"))
		row.add_child(about)
		if not (home["why"] as Dictionary).is_empty():
			var far: Button = make_button(str(_words["how_far"]), "")
			far.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			far.pressed.connect(func() -> void: trace_wanted.emit(home["why"]))
			row.add_child(far)
			buttons["why_" + id] = far
		_homes.add_child(row)


static func _first_large(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


func _who(id: String) -> String:
	return str(_called.get(id, id))


# ---------------------------------------------------------------------------
# The ways

func _show_ways() -> void:
	for box: Node in [_by_hand, _by_paper]:
		_clear(box)
	for key: String in ["player", "ours", "zeb", "all", "one_first", "rest", "wait"]:
		buttons.erase(key)
	var late: bool = _its["late"]
	var jobs: bool = not (_its["jobs"] as Array).is_empty()
	var home: Dictionary = _home()
	if _its.is_empty() or home.is_empty():
		return
	var done: bool = _is_done()
	_late.visible = late and not done
	_done.visible = done
	var can_go: bool = str(home["on_the_way"]) == "" and not bool(home["trying"]) and not (_its["can_go"] as Dictionary).is_empty() and not _has_it(home)
	_hand_title.visible = not late and not done and can_go
	_paper_title.visible = not late and not done and not jobs
	if done:
		return
	var place: String = home["name"]
	var minutes: Dictionary = March.value("minutes")
	if jobs:
		_way(_by_paper if can_go and not late else _by_hand, "wait", str(_words["wait"]).format({"until": _next()}), "", func() -> void: rolled.emit(MarchRoll.WAIT, [], [], ""))
	if late:
		return
	if can_go:
		for who: String in _its["can_go"]:
			var key: String = who if who in ["player", "zeb"] else "ours"
			_way(_by_hand, key, str(_words[key]).format({"who": _who(who), "place": place}), _long(int(_its["can_go"][who])), func() -> void: rolled.emit(MarchRoll.HAND, [on], numbers(), who))
	if jobs:
		return
	if str(_its["way"]) == MarchRoll.ONE_FIRST and _its["paper"] == numbers():
		_way(_by_paper, "rest", str(_words["rest"]), _long(int(minutes["rest"])), func() -> void: rolled.emit(MarchRoll.REST, [], [], ""))
	var homes: Array = _its["homes"]
	if homes.size() > 1 and not _has_it(home):
		_way(_by_paper, "one_first", str(_words["one_first"]).format({"place": place}), str(_words["then"]).format({"time": _long(int(minutes["office"])), "more": _long(int(minutes["answer"]))}), func() -> void: rolled.emit(MarchRoll.ONE_FIRST, [on], numbers(), ""))
	_way(_by_paper, "all", str(_words["all"]).format({"count": homes.size()}), _long(int(minutes["office"])), func() -> void:
		rolled.emit(MarchRoll.ALL, homes.map(func(one: Dictionary) -> String: return str(one["id"])), numbers(), ""))


## It is quiet there, and the router lets in what is typed and nobody else.
func _has_it(home: Dictionary) -> bool:
	return not bool(home["off"]) and (home["lets_in"] as Array).size() == numbers().size() and numbers().all(func(number: String) -> bool: return (home["lets_in"] as Array).has(number))


## It is quiet everywhere, and every router has what the line says. Whoever types something else can send that out too.
func _is_done() -> bool:
	return _its["paper"] == numbers() and (_its["jobs"] as Array).is_empty() and (_its["homes"] as Array).all(_has_it)


func _next() -> String:
	var times: Array = (_its["homes"] as Array).map(func(home: Dictionary) -> String: return str(home["until"])).filter(func(until: String) -> bool: return until != "")
	times.sort()
	return str(times[0]) if not times.is_empty() else ""


func _long(minutes: int) -> String:
	return str((_words["minutes"] as Dictionary).get(str(minutes), "%d min" % minutes))


func _way(box: VBoxContainer, key: String, text: String, takes: String, does: Callable) -> void:
	var button: Button = make_button(text)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(func() -> void:
		if not is_double_click():
			does.call())
	box.add_child(button)
	buttons[key] = button
	if takes != "":
		var under := MarginContainer.new()
		under.add_theme_constant_override("margin_left", 14)
		under.add_theme_constant_override("margin_bottom", 6)
		under.add_child(make_text(_first_large(takes) + ".", "Small"))
		box.add_child(under)


## What came of it: what the homes say, or what was wrong with what was typed.
func show_result(reply: Dictionary) -> void:
	_clear(_said)
	_problem.text = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
	for one: Dictionary in reply.get("says", []) as Array:
		_said.add_child(make_text(str(one["text"]), "Hand"))
	refit()


# ---------------------------------------------------------------------------
# Why

func _show_why() -> void:
	_why_box.visible = bool(_its["needs_why"])
	if not _why_box.visible:
		why.text = ""
		return
	var last: Dictionary = (_its["notes"] as Array)[-1]
	var line: String = last["line"]
	_why_about.text = str(_words["why"]).format({"version": last["version"], "n": Standard.LINES.find(line) + 1})
	_clear(_whys)
	for text: String in (_words["whys"] as Dictionary).get(line, _words["whys"]["other"]) as Array:
		var filled: String = text.format({"date": _its["change_date"]})
		var button: Button = make_button(filled)
		button.pressed.connect(func() -> void:
			why.text = filled
			why.grab_focus())
		_whys.add_child(button)


func _write_why() -> void:
	if not is_double_click():
		why_written.emit(why.text)


## A tick where it is quiet, a cross where it beeps, and a line where nobody knows yet. The words beside it say the same.
class StateMark:
	extends Control

	const Pen := preload("res://ui/pen.gd")
	var is_off: bool = false
	var is_open: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(26, 26)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	func _draw() -> void:
		if is_open:
			Pen.line(self, PackedVector2Array([Vector2(4, 15), Vector2(20, 14)]), Color("7d776a"), 2.6, 3)
		elif is_off:
			Pen.cross(self, Vector2(12, 14), 8.0, Pen.RED_PEN, 3.0, 4)
		else:
			Pen.tick(self, Vector2(3, 5), 18.0, Color("2f5b3c"), 3.0)
