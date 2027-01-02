extends "res://ui/sheets/sheet.gd"
## The desk with how we do it: the paper, and a drawing of each home, one on top of the other with their names on the edge. Beside them lies a
## note with how it stands, and under them what is said about it. It shows what the state says and sends on what was chosen.

signal written(lines: Dictionary)          ## the paper is written out
signal went(place: String, by: String)     ## somebody goes there, or home again
signal why_wanted(result: Dictionary)
signal thing_opened(id: String)            ## the router or the switch, when the player is there
signal pulled(from: String, to: String)    ## a cable on the drawing
signal sounded(sound: String, volume_db: float)
signal hang_wanted                          ## the paper goes up on the wall
signal help_wanted                          ## F1

const Pen := preload("res://ui/pen.gd")
const StandardPaper := preload("res://ui/sheets/standard_paper.gd")
const PAPER_TAB := "paper"
const EDGE := 8.0
const GAP := 10.0
const TABS := 44.0
const COLUMN := 404.0
const WIDE_COLUMN := 560.0
const STRIP := 168.0                      ## three lines of print, and air under them

var pace: float = 1.0:
	set(value):
		pace = value
		paper.pace = value
		drawing.pace = value
		strip.pace = value

var paper: StandardPaper
var drawing: CallPaper
var strip: CallStrip
var tabs: Dictionary = {}                  ## "paper" and the homes -> their tab
var shown: String = PAPER_TAB
var buttons: Dictionary = {}               ## what the buttons on the note do -> the button. For the tests

var _words: Dictionary = {}
var _how: Dictionary = {}                  ## the state's "standard"
var _table: Control
var _note: PanelContainer
var _on_note: VBoxContainer
var _lies: String = ""                     ## the home whose drawing lies there, so that only what is new on it is drawn by hand
var _telling: String = ""                  ## the home that is told about now
var _asked: String = ""                    ## the thing that was asked about last
var _said: String = ""                     ## what the strip shows now, as one word
var _wrong: String = ""                    ## why the last thing could not be done


func _init() -> void:
	super()
	_words = JSON.parse_string(FileAccess.get_file_as_string(Standard.PATH)) as Dictionary
	_paper.self_modulate.a = 0.0
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.visible = false
	(_header.get_parent().get_child(1) as Control).visible = false
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, 0)
	_table = Control.new()
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_table)
	paper = StandardPaper.new()
	paper.words = _words["sheet"]
	paper.chosen.connect(func(_line: String, _by: String) -> void:
		_wrong = ""
		_show_note()
		_show_strip())
	drawing = CallPaper.new()
	drawing.layout.words = {"drawing": (CallSheet.words()["drawing"] as Dictionary).duplicate(), "short": {}}
	drawing.clicked.connect(_on_clicked)
	drawing.pulled.connect(_on_pulled)
	for one: Control in [paper, drawing]:
		_table.add_child(one)
		one.connect("sounded", func(sound: String, db: float) -> void: sounded.emit(sound, db))
	strip = CallStrip.new()
	strip.is_wide = true
	_table.add_child(strip)
	var down: Button = make_button("Close", "close")
	strip.add_buttons(make_button("Go on", "arrow"), down)
	strip.put_down_wanted.connect(close_sheet)
	strip.all_said.connect(_on_all_said)
	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", Paper.flat(Paper.PAPER, Paper.PENCIL, Vector4i(1, 1, 1, 1), 22.0, 20.0))
	_table.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_note.add_child(scroll)
	_on_note = VBoxContainer.new()
	_on_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_on_note.add_theme_constant_override("separation", 9)
	scroll.add_child(_on_note)
	_on_note.minimum_size_changed.connect(_fit_note)
	_first_focus = paper


## Whoever comes to a home has its drawing before them, and so has whoever takes the papers out there again (`is_taken_out`). After that they
## can turn to the others.
func show_how(how: Dictionary, is_taken_out: bool = false) -> void:
	var is_new: bool = _how.is_empty()
	var was_at: String = str(_how.get("at", ""))
	var before: int = int(_how.get("version", 0))
	_how = how
	if tabs.is_empty():
		_make_tabs()
	if is_new or int(how["version"]) != before:
		paper.show_lines(how["lines"], how["paper"])
	paper.stamp = _say("paper", {"version": how["version"]}) if int(how["version"]) > 0 else ""
	if str(how["at"]) != "" and (is_taken_out or str(how["at"]) != was_at):
		if shown != str(how["at"]):
			_asked = ""
			_wrong = ""
		shown = str(how["at"])
	elif is_taken_out and (_telling == "" or _can_be_hung()):
		# On the desk the paper itself lies on top. What is done next is done there.
		shown = PAPER_TAB
		_asked = ""
		_wrong = ""
		_telling = ""
	if paper.locked != _is_away():
		paper.locked = _is_away()
		paper.queue_redraw()
	_show_all()


func _say(key: String, values: Dictionary = {}) -> String:
	var own: Dictionary = StandardDay.value("room")["alone"] if bool(_story().get("alone", false)) else {}
	return str(own.get(key, _words["sheet"].get(key, ""))).format({"who": _how.get("called", "")}.merged(values))


## The day it is written on, or {} when the paper is only tried.
func _story() -> Dictionary:
	return _how.get("story", {}) as Dictionary


## The things of a home, as they are drawn.
func _things(id: String) -> Dictionary:
	return _home(id).get("plan", _words["plan"][id]["things"]) as Dictionary


## Why somebody can't go there today, or "".
func _late(home: Dictionary, by: String) -> String:
	return str((_story().get("late", {}) as Dictionary).get(str(home["id"]), {}).get(by, ""))


func _home(id: String = shown) -> Dictionary:
	for home: Dictionary in _how["places"]:
		if str(home["id"]) == id:
			return home
	return {}


## The player is at one of the homes, and has the papers along.
func _is_away() -> bool:
	return str(_how["at"]) != ""


func _where() -> String:
	return str(_home(str(_how["at"])).get("name", ""))


func _make_tabs() -> void:
	var all: Array = [[PAPER_TAB, _say("tab_paper")]]
	for home: Dictionary in _how["places"]:
		all.append([str(home["id"]), str(home["name"])])
	for one: Array in all:
		var tab := CallSheet.EdgeTab.new(one[1], Color("f3efe3"))
		tab.visible = true
		tab.pressed.connect(turn_to.bind(str(one[0])))
		_table.add_child(tab)
		tabs[one[0]] = tab


## Another paper on top. At a home the others can be read, and only that home can be changed.
func turn_to(id: String) -> void:
	if shown == id:
		return
	shown = id
	_asked = ""
	_wrong = ""
	_telling = ""
	sounded.emit("paper", -8.0)
	_show_all()
	if is_inside_tree():
		(paper if id == PAPER_TAB else drawing as Control).grab_focus()


## What could not be done, in the host's own words.
func show_result(reply: Dictionary) -> void:
	_wrong = "" if bool(reply["ok"]) else str(reply.get("text", ""))
	_show_strip()


## Somebody is on their way there: when the state comes, what they tell is written out and what they did is drawn.
func expect(place: String) -> void:
	_telling = place
	_asked = ""
	if place != "":
		shown = place
		if _lies != place:
			_show_drawing()  # as it was, so that what they do there is what is drawn
	_wrong = ""


func _show_all() -> void:
	for home: Dictionary in _how["places"]:
		(tabs[str(home["id"])] as Button).text = _say("tab_here", {"place": home["name"]}) if str(home["id"]) == str(_how["at"]) else str(home["name"])
	var is_paper: bool = shown == PAPER_TAB
	paper.visible = is_paper
	drawing.visible = not is_paper
	if not is_paper:
		_show_drawing()
	_show_note()
	_show_strip()
	_layout()


func _show_drawing() -> void:
	var home: Dictionary = _home()
	drawing.cables_too = false
	drawing.layout.setup(_things(shown))
	drawing.show_drawing(home["drawing"], _lies != shown)
	_lies = shown
	drawing.pick(_asked)


# ---------------------------------------------------------------------------
# What is said

func _show_strip() -> void:
	# What is being read is not begun again because something else has changed.
	var now: String = JSON.stringify([shown, _wrong, _is_written(), _asked, _telling, _how["at"], _how["version"], _how["over"], _how.has("asked"), _home().get("tells", []), _home().get("hand", false)])
	if now == _said:
		return
	_said = now
	# How to go about it here stays, whatever is said over it.
	strip.foot = _say("there_again") if shown == str(_how["at"]) and (_asked != "" or _wrong != "") else ""
	if _wrong != "":
		strip.show_wrong(_wrong)
		return
	if shown == PAPER_TAB:
		strip.set_who(_say("title"), "")
		_print(_about_the_paper())
		return
	var home: Dictionary = _home()
	if _telling == shown:
		# Whoever went has written it on the back of the paper. Nobody says it.
		strip.set_who(_say("back_of_it"), "")
		strip.whose = str(_how["who"])
		strip.say("", home["tells"])
		return
	strip.set_who(str(home["name"]), "")
	if _asked != "":
		_print([_about(_asked)])
	elif str(_how["at"]) == shown:
		_print([_say("there", {"place": home["name"]})])
	elif shown == str((_how["places"] as Array)[0]["id"]):
		_print([_say("jockes" if bool(((_how["places"] as Array)[0] as Dictionary).get("jockes", false)) else "yours"), _say("ask")])
	else:
		_print([_say("ask")])


## What is said about a thing that has been clicked, or about the cable in a port.
func _about(spot: String) -> String:
	var to: String = _cable_to(spot)
	if to == "":
		return str(_home()["says"].get(spot.get_slice("/", 0), ""))
	var its_name: String = str(_things(shown)[to]["name"])
	return _say("cable", {"thing": its_name if its_name.begins_with("the ") else "the " + its_name})


## What is at the other end of the cable in this port, or "".
func _cable_to(spot: String) -> String:
	for thing: Dictionary in _home()["drawing"]["things"]:
		for end: Dictionary in thing["ends"]:
			if str(end["id"]) == spot:
				return str(end["to"]).get_slice("/", 0)
	return ""


## What Jocke says when he is asked. What he was asked over is still told under it, as long as there is something left to do there.
func jocke_says(line: String) -> void:
	_said = ""
	strip.whose = ""
	var is_there: bool = shown == str(_how["at"])
	strip.foot = "" if shown == PAPER_TAB or is_there and bool(_home()["works"]) else _say("there_again") if is_there else _say("ask")
	strip.say_as(str(CallSheet.words()["how"]["who"]), "", line)


## What there is to do with the paper now.
func _about_the_paper() -> Array:
	if _how.has("asked"):
		return [_say("asked", _how["asked"] as Dictionary)]
	if bool(_how["over"]):
		return [_say("over", {"hours": _how["hours"], "by_hand": _how["by_hand"]})]
	if _is_away():
		return [_say("paper_away", {"place": _where()})]
	if not _is_written():
		var plain: String = str(_story().get("plain", ""))
		return [_say("intro"), _say("how")] + ([] if plain == "" else [plain]) if int(_how["version"]) == 0 else [_say("how")]
	var to: Array = _waiting()
	if to.is_empty():
		return [_say("had_all", {"version": _how["version"], "next": _how["next"]})]
	return [_say("next", {"version": _how["version"]})]


## The paper is as it was written out, and nothing on it has been changed since.
func _is_written() -> bool:
	return int(_how["version"]) > 0 and paper.choices() == _how["paper"]


## The homes that somebody can be sent to with the paper as it was written out.
func _waiting() -> Array:
	return (_how["places"] as Array).slice(1).filter(_can_be_sent)


func _can_be_sent(home: Dictionary) -> bool:
	return int(_how["version"]) > 0 and not bool(home["works"]) and (int(home["version"]) != int(_how["version"]) or not (home["left"] as Array).is_empty())


## It comes up once. After that whoever wants to can turn the paper over and read it again.
func _can_be_read_again(home: Dictionary) -> bool:
	return not (home["tells"] as Array).is_empty() and not bool(home["hand"])


## Nobody says it: it stands there.
func _print(lines: Array) -> void:
	strip.whose = ""
	strip.say("", lines)
	_all_at_once()


func _all_at_once() -> void:
	if strip.is_writing():
		strip.go_further()


func _on_all_said() -> void:
	if _telling != "":
		_telling = ""
		_show_note()


# ---------------------------------------------------------------------------
# The note beside it

func _show_note() -> void:
	var had: String = ""
	for key: String in buttons:
		if is_instance_valid(buttons[key]) and (buttons[key] as Control).has_focus():
			had = key
	for child: Node in _on_note.get_children():
		_on_note.remove_child(child)
		child.queue_free()
	buttons.clear()
	if shown == PAPER_TAB:
		_note_of_the_paper()
	else:
		_note_of_a_home()
	if buttons.has(had) and not (buttons[had] as Button).disabled:
		(buttons[had] as Button).grab_focus()


func _button(key: String, text: String, icon: String, pressed: Callable, why_not: String = "") -> Button:
	var button: Button = make_button(text, icon)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = why_not != ""
	button.pressed.connect(pressed)
	_on_note.add_child(button)
	if why_not != "":
		_on_note.add_child(make_text(why_not, "Small"))
	buttons[key] = button
	return button


func _note_of_the_paper() -> void:
	var first: String = str((_how["places"] as Array)[0]["id"])
	for home: Dictionary in _how["places"]:
		_on_note.add_child(_home_row(home, str(home["id"]) == first))
	if str(_how["hours"]) != "" and not bool(_how["over"]):
		_on_note.add_child(make_text(_say("total", {"hours": _how["hours"], "by_hand": _how["by_hand"]}), "Small"))
	if _can_be_hung():
		_on_note.add_child(HSeparator.new())
		_button("hang", str(StandardDay.value("room")["hang"]), "tick", func() -> void: hang_wanted.emit())
	# Somebody can be waiting on the phone for a line, although every home works.
	var is_asked: bool = _how.has("asked") and not _is_written()
	if bool(_how["over"]) and not is_asked or _is_away():
		return
	_on_note.add_child(HSeparator.new())
	if _story().has("clock") and not bool(_how["over"]):
		_on_note.add_child(make_text(str(StandardDay.value("room")["clock"]).format({"clock": _story()["clock"]})))
	var version: int = _how["version"]
	if _is_written():
		var to: Array = _waiting()
		_say_what_it_takes(to)
		for home: Dictionary in to:
			_button("send:" + str(home["id"]), _say("send_to", {"place": home["name"]}), "arrow", func() -> void: went.emit(str(home["id"]), str(_how["who"])), _late(home, str(_how["who"])))
		return
	_say_what_it_takes((_how["places"] as Array).slice(1).filter(func(home: Dictionary) -> bool: return not bool(home["works"])))
	var left: int = paper.left()
	var why_not: String = "" if left == 0 else (_say("left_one") if left == 1 else _say("left", {"count": left}))
	_button("write", _say("write") if version == 0 else _say("write_again", {"version": _how["next"]}), "note", func() -> void: written.emit(paper.choices()), why_not)


## Every home has what it should, and the paper isn't on the wall yet.
func _can_be_hung() -> bool:
	return bool(_how["over"]) and _story().has("hangs") and not bool(_story()["hangs"]) and int(_how["version"]) > 0 and not _is_away()


## How long somebody would be at these homes with the paper as it stands now, in half hours that can be counted. One answer for them all, as
## long as the same lines are to be done at each.
func _say_what_it_takes(homes: Array) -> void:
	var said: Dictionary = {}  # the lines that take time -> the homes
	for home: Dictionary in homes:
		var due: Array = Standard.due_with(home, paper.choices())
		var key: String = ",".join(PackedStringArray(_looked_up(due)))
		said[key] = (said.get(key, []) as Array) + [home]
	for key: String in said:
		var of: Array = said[key]
		var lines: Array = _looked_up(Standard.due_with(of[0], paper.choices()))
		var hours: String = Standard.hours_text(Standard.takes(paper.choices(), Array(Standard.LINES).filter(func(line: String) -> bool: return lines.has(line))))
		_on_note.add_child(make_text(_say("takes", {"hours": hours}) if said.size() == 1 else _say("takes_at", {"hours": hours, "place": of[0]["name"]})))
		var boxes := HalfHours.new()
		boxes.show_visit(lines.map(func(line: String) -> int: return Standard.LINES.find(line) + 1))
		_on_note.add_child(boxes)
	if not said.is_empty():
		_on_note.add_child(make_text(_say("day", {"day": Standard.hours_text(Standard.day())})))
		_on_note.add_child(make_text(_say("boxes"), "Small"))


func _looked_up(lines: Array) -> Array:
	return lines.filter(func(line: String) -> bool: return Standard.price(str(paper.choices().get(line, ""))) > 0)


## A home in the list: its name in handwriting, and how it stands there under it.
func _home_row(home: Dictionary, is_first: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var mark := CheckMark.new()
	mark.ok = is_first or bool(home["works"])
	mark.is_open = not is_first and (not bool(home["been"]) or not bool(home["works"]) and _other_faults(home) == 0)
	mark.custom_minimum_size.y = 38.0
	row.add_child(mark)
	var under := VBoxContainer.new()
	under.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	under.add_theme_constant_override("separation", 0)
	row.add_child(under)
	var its_name := Label.new()
	its_name.text = str(home["name"])
	its_name.theme_type_variation = "Hand"
	under.add_child(its_name)
	if is_first:
		under.add_child(make_text(_say("jockes_short" if bool(home.get("jockes", false)) else "yours_short")))
	elif not bool(home["been"]):
		under.add_child(make_text(_say("never")))
	else:
		if str(home["hours"]) != "":
			under.add_child(make_text(_hours_at(home)))
		under.add_child(make_text(_faults(home)))
	return row


## "Paper 2. 4 hours here."
func _hours_at(home: Dictionary) -> String:
	return _say("here", {"done": _done_with(home), "hours": home["hours"]})


func _done_with(home: Dictionary) -> String:
	if int(home["version"]) == 0:
		return _say("by_hand")
	return _say("had_hand" if bool(home["hand"]) else "had", {"version": home["version"]})


func _other_faults(home: Dictionary) -> int:
	return (home["checks"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"]) and not (home["left"] as Array).has(str(one["id"]))).size()


## What doesn't work. A line there was no time for is only still to be done.
func _faults(home: Dictionary) -> String:
	if bool(home["works"]):
		return _say("works")
	var left: Array = home["left"]
	var faults: int = _other_faults(home)
	var out := PackedStringArray()
	if faults > 0:
		out.append(_say("faults_one") if faults == 1 else _say("faults", {"count": faults}))
	if not left.is_empty():
		var numbers: Array = left.map(func(line: String) -> int: return Standard.LINES.find(line) + 1)
		out.append(_say("still_one" if numbers.size() == 1 else "still", {"lines": Standard.listed(numbers)}))
	return " ".join(out)


func _note_of_a_home() -> void:
	var home: Dictionary = _home()
	var is_first: bool = shown == str((_how["places"] as Array)[0]["id"])
	var is_there: bool = str(_how["at"]) == shown
	var its_name := Label.new()
	its_name.text = str(home["name"])
	its_name.theme_type_variation = "Hand"
	_on_note.add_child(its_name)
	if not bool(home["been"]):
		_on_note.add_child(make_text(_say("never")))
	elif str(home["hours"]) != "":
		_on_note.add_child(make_text(_hours_at(home)))
	# While it is being told, the list would give away the end.
	if _telling != shown:
		for check: Dictionary in home["checks"]:
			_on_note.add_child(_check_row(check))
	if is_first:
		return  # whose it is stands under the drawing
	_on_note.add_child(HSeparator.new())
	if is_there:
		_button("back", _say("back"), "arrow", func() -> void: went.emit(shown, Standard.BACK))
	elif _telling == shown:
		pass
	elif bool(home["works"]):
		_on_note.add_child(make_text(_say("works")))
	elif _is_away():
		_on_note.add_child(make_text(_say("elsewhere", {"place": _where()})))
	else:
		var version: int = _how["version"]
		var why_not: String = ""
		if version == 0:
			why_not = _say("no_paper")
		elif not _is_written():
			why_not = _say("not_written")
		elif not _can_be_sent(home):
			why_not = _say("had_it", {"version": version})
		else:
			why_not = _late(home, str(_how["who"]))
			_say_what_it_takes([home])
		_button("send", _say("send", {"version": maxi(version, 1)}), "arrow", func() -> void: went.emit(shown, str(_how["who"])), why_not)
		_button("go", _say("mend" if bool(home["been"]) else "go"), "cable", func() -> void: went.emit(shown, Standard.SELF), _late(home, Standard.SELF))
	if _telling != shown and not is_there and _can_be_read_again(home):
		_button("again", _say("again"), "note", read_again)


## What was told about this home, once more.
func read_again() -> void:
	_telling = shown
	_asked = ""
	_wrong = ""
	_show_note()
	_show_strip()


func _check_row(check: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var mark := CheckMark.new()
	mark.ok = check["ok"]
	# There was no time for that line. It is not wrong, it is not done. Whoever stands in that home only sees that it doesn't work.
	var is_left: bool = not bool(check["ok"]) and str(_how["at"]) != shown and (_home()["left"] as Array).has(str(check["id"]))
	mark.is_open = is_left
	row.add_child(mark)
	var text: Label = make_text(str(check["text"]) + (_say("not_yet") if is_left else ""))
	text.custom_minimum_size.x = 120.0
	row.add_child(text)
	if not bool(check["ok"]) and not is_left and not (check["result"] as Dictionary).is_empty():
		var why: Button = make_button(_say("why"))
		why.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		why.pressed.connect(func() -> void: why_wanted.emit(check["result"]))
		row.add_child(why)
		buttons["why:" + str(check["id"])] = why
	return row


# ---------------------------------------------------------------------------
# The drawing

func _on_clicked(spot: String) -> void:
	drawing.hurry()  # nobody clicks on something that is still being drawn
	if spot == "" or spot.begins_with("line:"):
		return
	var id: String = spot.get_slice("/", 0)
	if not (_home()["says"] as Dictionary).has(id):
		return
	var is_there: bool = str(_how["at"]) == shown
	var has_cable: bool = is_there and spot.contains("/") and _cable_to(spot) != ""
	if is_there and not has_cable and _things(shown)[id]["look"] in ["router", "switch"] and not bool((_things(shown)[id] as Dictionary).get("closed", false)):
		thing_opened.emit(id)
		return
	if _telling == shown:
		return
	_asked = spot if has_cable else id
	drawing.pick(_asked)
	_wrong = ""
	_show_strip()


func _on_pulled(from: String, to: String) -> void:
	if from == "" or to == from:
		return
	if str(_how["at"]) == shown:
		_asked = ""
		drawing.pick("")
		pulled.emit(from, to)
	elif _telling != shown:
		_wrong = _say("not_there")
		_show_strip()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.keycode != KEY_F1 or not is_open or covered:
		super(event)
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo:
		return
	drawing.hurry()
	if strip.has_more():
		strip.go_further()  # what is being told is read first
		return
	help_wanted.emit()


func _cancel() -> void:
	if strip.has_more() and _telling != "":
		strip.go_further()
		return
	super()


# ---------------------------------------------------------------------------

func _layout() -> void:
	if _paper == null or _table == null or size.x <= 0.0 or (_tween != null and _tween.is_valid() and _tween.is_running()):
		return
	_paper.position = Vector2.ZERO
	_paper.size = size
	_paper.pivot_offset = size * 0.5
	_margin.position = Vector2.ZERO
	_margin.size = size
	var high: float = size.y - EDGE * 2.0 - TABS - GAP - STRIP
	var column: float = clampf(size.x - EDGE * 2.0 - GAP - CallLayout.SIZE.x * high / CallLayout.SIZE.y, COLUMN, WIDE_COLUMN)
	var part: float = minf(high / CallLayout.SIZE.y, (size.x - EDGE * 2.0 - GAP - column) / CallLayout.SIZE.x)
	var wide: float = CallLayout.SIZE.x * part
	var left: float = roundf((size.x - wide - GAP - column) * 0.5)
	var top: float = EDGE + TABS
	for one: Control in [paper, drawing]:
		one.position = Vector2(left, top)
		one.scale = Vector2(part, part)
	var x: float = left + 26.0
	for id: String in tabs:
		var tab: CallSheet.EdgeTab = tabs[id]
		var is_shown: bool = id == shown
		tab.lay(Rect2(x, EDGE + (2.0 if is_shown else 12.0), 0, TABS - (0.0 if is_shown else 10.0)), false)
		tab.z_index = 1 if is_shown else 0
		tab.modulate = Color.WHITE if is_shown else Color(0.86, 0.84, 0.80)
		x += tab.size.x + 6.0
	var under: float = top + CallLayout.SIZE.y * part + GAP
	strip.position = Vector2(left, under)
	strip.fit(Vector2(wide, size.y - EDGE - under))
	_note.position = Vector2(left + wide + GAP, top)
	_note.size = Vector2(column, _note.size.y)
	_fit_note()


## The note is as long as what stands on it, and no longer than there is room for.
func _fit_note() -> void:
	if size.y > 0.0:
		_note.size.y = clampf(_on_note.get_combined_minimum_size().y + 44.0, 160.0, size.y - EDGE * 2.0 - TABS)


## A visit in half hours: a box for each, in a frame as long as they lend their office. The first two are for the way and for trying it all. In
## the others stands the number of the line they go to, and what falls outside of the frame is outside of the time.
class HalfHours:
	extends Control

	const BOX := 36.0
	const APART := 8.0

	var _lines: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, BOX + 12.0)

	func show_visit(lines: Array) -> void:
		_lines = lines
		queue_redraw()

	func _draw() -> void:
		var way: int = int(Standard.file()["hours"]["visit"])
		var day: int = Standard.day()
		for i: int in maxi(day, way + _lines.size()):
			var is_late: bool = i >= day
			var at := Rect2(5.0 + (BOX + 2.0) * float(i) + (APART if is_late else 0.0), 5.0, BOX, BOX)
			var ink: Color = Pen.RED_PEN if is_late else Pen.INK_BLUE
			if i < way + _lines.size():
				Pen.box(self, at.grow(-2.0), ink, 1.8, i + 3)
			else:
				draw_rect(at.grow(-3.0), Color("7d776a", 0.35), false, 1.0)
			if i < way:
				for k: int in 3:
					var y: float = at.position.y + 11.0 + 8.0 * float(k)
					Pen.line(self, PackedVector2Array([Vector2(at.position.x + 7.0, y + 3.0), Vector2(at.end.x - 7.0, y - 3.0)]), Color(ink, 0.6), 1.6, i * 3 + k)
			elif i < way + _lines.size():
				var text: String = str(_lines[i - way])
				Pen.write(self, Vector2(at.get_center().x - Pen.width_of(text, 27, "pen") * 0.5, at.end.y - 9.0), text, 27, ink, "pen")
		Pen.box(self, Rect2(2.0, 2.0, (BOX + 2.0) * float(day) + 4.0, BOX + 6.0), Pen.INK_BLACK, 2.4, 11)


## A tick or a cross, as on the drawings. A short line where nobody has tried yet.
class CheckMark:
	extends Control

	var ok: bool = false
	var is_open: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(26, 26)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	func _draw() -> void:
		var middle: float = custom_minimum_size.y * 0.5 + 1.0
		if is_open:
			Pen.line(self, PackedVector2Array([Vector2(4, middle), Vector2(20, middle - 1.0)]), Color("7d776a"), 2.6, 3)
		elif ok:
			Pen.tick(self, Vector2(3, middle - 9.0), 18.0, Color("2f5b3c"), 3.0)
		else:
			Pen.cross(self, Vector2(12, middle), 8.0, Pen.RED_PEN, 3.0, 4)
