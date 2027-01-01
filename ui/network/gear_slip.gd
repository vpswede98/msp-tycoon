class_name GearSlip
extends Slip
## What can be done with one thing on the sheet: its name, and what the hand would otherwise need a key or a tool for. Also for a cable, for words and
## for a ring, and for the paper itself.

signal name_wanted(key: String, text: String)
signal asked(key: String, what: String)       ## one of the buttons: see DOES

const DOES: Dictionary = {
	"open": ["Set it up", "note"], "type": ["Type to it", "pen"], "serve": ["What it answers to", "tick"], "names": ["Its name server", "note"], "gives": ["The addresses it gives", "table"], "own": ["Its own addresses", "table"], "ospf": ["What it tells other routers", "letter"], "lists": ["Its access lists", "note"], "tree": ["Rings and double cables", "ring"], "cable": ["Cable from here", "cable"], "ping": ["Ping from here", "letter"],
	"copy": ["Copy", "pages"], "remove": ["Remove", "scissors"], "pull": ["Pull it out", "scissors"], "paste": ["Put the copy here", "pages"],
	"words": ["Write here", "pen"], "all": ["See all of it", "ring"],
}

var key: String = ""
var _name: LineEdit
var _long: TextEdit
var _line: Label
var _problem: Label
var _buttons: VBoxContainer
var _was: String = ""


func _init() -> void:
	super(" ")
	name = "Gear"
	visible = false
	custom_minimum_size.x = 320.0
	_name = LineEdit.new()
	_name.name = "Name"
	_name.max_length = 20
	_name.add_theme_font_override("font", Paper.ui_font())
	_name.text_submitted.connect(func(_text: String) -> void: keep())
	body.add_child(_name)
	_long = TextEdit.new()
	_long.name = "Words"
	_long.custom_minimum_size = Vector2(320, 120)
	_long.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_long.add_theme_stylebox_override("normal", Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	_long.add_theme_stylebox_override("focus", Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(2, 2, 2, 3), 7.0, 4.0))
	_long.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_long.add_theme_color_override("caret_color", Paper.MARKER_BLACK)
	_long.add_theme_color_override("selection_color", Color(Paper.SNOW_DUSK, 0.35))
	body.add_child(_long)
	var keep_it: Button = Slip.button("Keep", "tick")
	keep_it.name = "Keep"
	keep_it.pressed.connect(keep)
	body.add_child(keep_it)
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	_line = Slip.words("", "Small")
	body.add_child(_line)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 4)
	body.add_child(_buttons)


## `what` has "title", "name" (left out when it has none), "long": it is several lines, "line", and "does": keys of DOES.
func show_thing(its_key: String, what: Dictionary) -> void:
	key = its_key
	set_title(str(what["title"]))
	_was = str(what.get("name", ""))
	var is_long: bool = bool(what.get("long", false))
	_name.visible = what.has("name") and not is_long
	_long.visible = what.has("name") and is_long
	(body.get_node("Keep") as Button).visible = what.has("name")
	_name.text = _was
	_long.text = _was
	_line.text = str(what.get("line", ""))
	_line.visible = _line.text != ""
	show_problem("")
	for old: Node in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for does: String in what.get("does", []):
		var button: Button = Slip.button(str(DOES[does][0]), str(DOES[does][1]))
		button.name = does.capitalize()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func() -> void: asked.emit(key, does))
		_buttons.add_child(button)
	visible = true
	if is_long:
		_long.grab_focus.call_deferred()
		_long.set_caret_column.call_deferred(_was.length())
	elif _name.visible and _buttons.get_child_count() == 0:
		_name.grab_focus.call_deferred()
	elif _buttons.get_child_count() > 0:
		(_buttons.get_child(0) as Button).grab_focus.call_deferred()


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""


func typed() -> String:
	return (_long.text if _long.visible else _name.text).strip_edges()


func keep() -> void:
	if typed() == _was and _was != "":
		put_away()
		return
	name_wanted.emit(key, typed())
