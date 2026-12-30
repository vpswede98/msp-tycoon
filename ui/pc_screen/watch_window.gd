extends Control
## The Watch page of the servers: what each of the four lamps in the office asks for, and what came of it. One row for each lamp.
##
## It asks through signals and shows what it is told. The words are Micke's lamp's own, in data/care_talk.json, and what a lamp says comes
## from the host. It is laid out with the fonts and the controls of the Server window it is a page of.

## {"id", "from", "to", "ask", "port", "label"}. With "to" empty the lamp is free again.
signal watch_requested(spec: Dictionary)

const Filter := preload("res://ui/address_filter.gd")
const INK := Color("1b1a18")
const QUIET := Color("55524a")
const BAD := Color("a32a1c")
const GOOD := Color("17481f")
const FRAME_LIGHT := Color("f4f1ea")

const SIDE := 16.0
const GAP := 8.0
const LEAST_ROW := 150.0
const FIELDS_TOP := 32.0
const FIELD_HEIGHT := 36.0
const LINE_TOP := 78.0
const DEFAULT_PORT := 443
const WHY := "Why?"
const SHUT := "Hide"
const NO_ADDRESS := "Type the address the server should ask, for example the clinic's."
const FIRST := NetworkSim.SERVER
## A lamp nobody has chosen anything for, by its key among the words.
const EMPTY := "empty"

var _win: Control                     ## the Server window, for its fonts and its controls
var _words: Dictionary = {}
var _servers: Array = []              ## [{"id", "name"}], those that can ask
var _opened: String = FIRST           ## the one whose page this is on. A lamp that is not used is offered to that one
var _rows: Array[Dictionary] = []     ## what each row is made of, lamp 1 first
var _watches: Dictionary = {}         ## lamp -> what the host says of it


func setup(win: Control) -> void:
	_win = win
	mouse_filter = Control.MOUSE_FILTER_PASS
	_words = Care.words()["pages"]["watch"]
	for id: int in range(1, Watch.MOST + 1):
		_rows.append(_build_row(id))


## The page is there once there is a lamp to show it on.
static func is_wanted(firm: Dictionary) -> bool:
	var care: Dictionary = firm.get("care", {}) as Dictionary
	return Care.C3.has(str(care.get("stage", ""))) or bool((care.get("lamp", {}) as Dictionary).get("hangs", false)) \
			or not (care.get("watches", []) as Array).is_empty()


## `watches` as in the host's state of the firm, and `servers` the ones we have. What is being typed in a row stays until the host has
## something else on that lamp. `opened` is the server whose page is open.
func show_watches(watches: Array, servers: Array, opened: String = FIRST) -> void:
	_watches.clear()
	for one: Variant in watches:
		_watches[int((one as Dictionary)["id"])] = one
	var other: bool = servers != _servers
	var moved: bool = opened != _opened
	_servers = servers.duplicate(true)
	_opened = opened
	for row: Dictionary in _rows:
		var one: Dictionary = _watches.get(int(row["id"]), {}) as Dictionary
		var set_to: Dictionary = _setting(one)
		if set_to != row["set_to"] or not bool(row["filled"]):
			row["set_to"] = set_to
			row["filled"] = true
			_fill(row, set_to)
			_say(row, "", false)
		elif moved and _is_untouched(row):
			row["from"] = _opened
			_offer_servers(row)
		elif other:
			_offer_servers(row)
		_show_state(row, one)
	_lay_out()


## The host's answer to what was asked for a lamp.
func show_result(id: int, reply: Dictionary) -> void:
	if id < 1 or id > _rows.size():
		return
	var row: Dictionary = _rows[id - 1]
	if bool(reply.get("ok", false)):
		_say(row, "", false)
		row["open"] = false
		show_watches(_watches.values(), _servers, _opened)
		return
	_say(row, str(reply.get("text", "")), true)
	var field: String = str(reply.get("field", ""))
	if (row["edits"] as Dictionary).has(field) and is_visible_in_tree():
		(row["edits"][field] as LineEdit).grab_focus()


func place(room: Rect2) -> void:
	position = room.position
	size = room.size
	_lay_out()


## What is in the fields of a lamp now, as it would be sent.
func typed(id: int) -> Dictionary:
	var row: Dictionary = _rows[id - 1]
	var ask: String = str(row["ask"])
	return {"id": id, "from": str(row["from"]), "to": (row["edits"]["to"] as LineEdit).text.strip_edges(), "ask": ask,
			"port": (row["edits"]["port"] as LineEdit).text.to_int() if ask == Watch.TCP else 0, "label": (row["edits"]["label"] as LineEdit).text.strip_edges()}


# ---------------------------------------------------------------------------
# Building

func _build_row(id: int) -> Dictionary:
	var panel: Panel = _win.call("_panel", FRAME_LIGHT) as Panel
	panel.name = "Lamp%d" % id
	add_child(panel)
	var mark := LampMark.new()
	mark.position = Vector2(12, 22)
	mark.is_last = id == Watch.MOST
	panel.add_child(mark)
	var head: Label = _label(str(_words["lamp"]).format({"no": id}), 20, INK)
	head.position = Vector2(52, 36)
	head.add_theme_font_override("font", (_win.get("_pc") as Control).get("_ui_bold") as Font)
	panel.add_child(head)
	var row: Dictionary = {"id": id, "panel": panel, "mark": mark, "captions": {}, "edits": {}, "pickers": {}, "from": FIRST, "ask": Watch.PING,
			"set_to": {}, "filled": false, "open": false, "picked": false}
	for key: String in ["from", "to", "ask", "port", "label"]:
		var caption: Label = _label(str(_words[key]), 17, INK)
		panel.add_child(caption)
		row["captions"][key] = caption
	for key: String in ["from", "ask"]:
		var picker: Button = _win.call("new_picker") as Button
		picker.name = key.capitalize()
		panel.add_child(picker)
		row["pickers"][key] = picker
		picker.connect("picked", func(picked: String) -> void:
			row[key] = picked
			row["picked"] = true
			_say(row, "", false)
			if key == "ask" and picked == Watch.TCP and (row["edits"]["port"] as LineEdit).text == "":
				(row["edits"]["port"] as LineEdit).text = str(DEFAULT_PORT)
			_lay_out())
	row["pickers"]["ask"].call("set_choices", [{"id": Watch.PING, "name": str(_words["ping"])}, {"id": Watch.TCP, "name": str(_words["tcp"])}], Watch.PING)
	for key: String in ["to", "port", "label"]:
		var edit: LineEdit = _win.call("_edit", 18) as LineEdit
		edit.name = key.capitalize()
		edit.placeholder_text = ""
		edit.text_submitted.connect(func(_text: String) -> void: _save(row))
		edit.text_changed.connect(func(_text: String) -> void: _say(row, "", false))
		panel.add_child(edit)
		row["edits"][key] = edit
	Filter.attach(row["edits"]["to"] as LineEdit)
	(row["edits"]["label"] as LineEdit).max_length = Care.WATCH_LABEL_MAX
	var port: LineEdit = row["edits"]["port"] as LineEdit
	port.max_length = 5
	port.text_changed.connect(func(text: String) -> void:
		var digits: String = ""
		for letter: String in text:
			digits += letter if letter >= "0" and letter <= "9" else ""
		if digits != text:
			port.text = digits
			port.caret_column = digits.length())
	for made: Array in [["save", str(_words["set"]), _save, Vector2(84, FIELD_HEIGHT)], ["clear", str(_words["clear"]), _clear, Vector2(132, FIELD_HEIGHT)], ["why", WHY, _turn_why, Vector2(132, 32)]]:
		var button: Button = _win.call("_button", str(made[1]), made[3] as Vector2) as Button
		button.name = str(made[0]).capitalize()
		button.add_theme_font_size_override("font_size", 18)
		button.pressed.connect((made[2] as Callable).bind(row))
		panel.add_child(button)
		row[made[0]] = button
	for key: String in ["state", "more"]:
		var line: Label = _label("", 18 if key == "state" else 17, INK)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.name = key.capitalize()
		panel.add_child(line)
		row[key] = line
	return row


func _label(text: String, font_size: int, colour: Color) -> Label:
	var label: Label = _win.call("_label", "", font_size, colour, Vector2.ZERO) as Label
	label.text = text
	return label


## The rows share the height. One where the player asked why gets what the others can spare.
func _lay_out() -> void:
	if _win == null or size.x <= 0.0:
		return
	var width: float = size.x - SIDE * 2.0
	var height: float = (size.y - SIDE - GAP * float(_rows.size() - 1)) / float(_rows.size())
	var opened: Array = _rows.filter(func(row: Dictionary) -> bool: return bool(row["open"]))
	var spare: float = maxf(height - LEAST_ROW, 0.0) * float(_rows.size() - opened.size())
	var y: float = 0.0
	for row: Dictionary in _rows:
		var tall: float = height
		if not opened.is_empty():
			tall = height + spare / float(opened.size()) if bool(row["open"]) else minf(height, LEAST_ROW)
		var panel: Panel = row["panel"] as Panel
		panel.position = Vector2(SIDE, y)
		panel.size = Vector2(width, tall)
		_lay_row(row, width, tall)
		y += tall + GAP


func _lay_row(row: Dictionary, width: float, tall: float) -> void:
	var asks_which: bool = _servers.size() > 1 or str(row["from"]) != FIRST
	var with_port: bool = str(row["ask"]) == Watch.TCP
	var x: float = 126.0
	var wide: Dictionary = {"from": 178.0, "to": 178.0, "ask": 122.0, "port": 78.0, "label": 186.0}
	for key: String in ["from", "to", "ask", "port", "label"]:
		var is_there: bool = (key != "from" or asks_which) and (key != "port" or with_port)
		var field: Control = (row["pickers"][key] if (row["pickers"] as Dictionary).has(key) else row["edits"][key]) as Control
		var caption: Label = row["captions"][key] as Label
		field.visible = is_there
		caption.visible = is_there
		if not is_there:
			continue
		caption.position = Vector2(x, 7)
		field.position = Vector2(x, FIELDS_TOP)
		field.size = Vector2(float(wide[key]), FIELD_HEIGHT)
		x += float(wide[key]) + GAP
	var clear: Button = row["clear"] as Button
	var save: Button = row["save"] as Button
	var why: Button = row["why"] as Button
	clear.visible = _watches.has(int(row["id"]))
	clear.size = Vector2(132, FIELD_HEIGHT)
	clear.position = Vector2(width - 144.0, FIELDS_TOP)
	save.size = Vector2(84, FIELD_HEIGHT)
	save.position = Vector2(width - 144.0 - 92.0, FIELDS_TOP)
	why.size = Vector2(132, 32)
	why.position = Vector2(width - 144.0, LINE_TOP - 2.0)
	var state: Label = row["state"] as Label
	state.position = Vector2(126, LINE_TOP)
	state.size = Vector2(width - 126.0 - 156.0, 26)
	var more: Label = row["more"] as Label
	more.position = Vector2(126, LINE_TOP + 34.0)
	more.size = Vector2(width - 126.0 - 16.0, maxf(tall - LINE_TOP - 42.0, 22.0))


# ---------------------------------------------------------------------------
# Showing it

func _setting(one: Dictionary) -> Dictionary:
	if one.is_empty():
		return {}
	return {"from": str(one["from"]), "to": str(one["to"]), "ask": str(one["ask"]), "port": int(one["port"]), "label": str(one["label"])}


## Nobody has set this lamp, or begun to.
func _is_untouched(row: Dictionary) -> bool:
	return (row["set_to"] as Dictionary).is_empty() and not bool(row["picked"]) \
			and (row["edits"] as Dictionary).values().all(func(edit: LineEdit) -> bool: return edit.text == "")


func _fill(row: Dictionary, set_to: Dictionary) -> void:
	row["picked"] = false
	row["from"] = str(set_to.get("from", _opened))
	row["ask"] = str(set_to.get("ask", Watch.PING))
	(row["edits"]["to"] as LineEdit).text = str(set_to.get("to", ""))
	(row["edits"]["port"] as LineEdit).text = str(int(set_to["port"])) if int(set_to.get("port", 0)) > 0 else ""
	(row["edits"]["label"] as LineEdit).text = str(set_to.get("label", ""))
	row["pickers"]["ask"].call("set_choices", [{"id": Watch.PING, "name": str(_words["ping"])}, {"id": Watch.TCP, "name": str(_words["tcp"])}], str(row["ask"]))
	_offer_servers(row)


func _offer_servers(row: Dictionary) -> void:
	var known: bool = _servers.any(func(one: Dictionary) -> bool: return str(one["id"]) == str(row["from"]))
	# One that has been taken away can still be what this lamp was set to.
	if not known and (row["set_to"] as Dictionary).get("from", "") != row["from"]:
		row["from"] = FIRST
		known = true
	row["pickers"]["from"].call("set_choices", _servers, str(row["from"]))
	if not known:
		(row["pickers"]["from"] as Button).text = "-"


func _show_state(row: Dictionary, one: Dictionary) -> void:
	var state: String = str(one.get("state", EMPTY)) if not one.is_empty() else EMPTY
	(row["mark"] as LampMark).state = state
	var key: String = "ok_4" if state == Watch.OK and int(row["id"]) == Watch.MOST else state
	row["says"] = str((_words["states"] as Dictionary).get(key, ""))
	if one.is_empty():
		row["open"] = false
	(row["why"] as Button).visible = not one.is_empty()
	(row["why"] as Button).text = SHUT if bool(row["open"]) else WHY
	row["because"] = _because(one)
	_show_lines(row)


## What the host says of it: the answer in short, and what lies behind it when that says more.
static func _because(one: Dictionary) -> String:
	var plain: String = str(one.get("plain", ""))
	var why: String = str(one.get("why", ""))
	return plain if why == "" or plain.contains(why) else (plain + "\n" + why).strip_edges()


func _show_lines(row: Dictionary) -> void:
	var wrong: String = str(row.get("wrong", ""))
	var state: Label = row["state"] as Label
	var more: Label = row["more"] as Label
	state.text = str(row.get("says", ""))
	state.add_theme_color_override("font_color", {Watch.OK: GOOD, Watch.NO: BAD}.get((row["mark"] as LampMark).state, QUIET) as Color)
	more.text = ("X  " + wrong) if wrong != "" else (str(row.get("because", "")) if bool(row["open"]) else "")
	more.add_theme_color_override("font_color", BAD if wrong != "" else INK)


func _say(row: Dictionary, text: String, problem: bool) -> void:
	row["wrong"] = text if problem else ""
	_show_lines(row)


# ---------------------------------------------------------------------------
# What the player does

func _save(row: Dictionary) -> void:
	var spec: Dictionary = typed(int(row["id"]))
	if str(spec["to"]) == "":
		# Without an address the host takes it as Stop asking, and that has a button of its own.
		_say(row, NO_ADDRESS, true)
		(row["edits"]["to"] as LineEdit).grab_focus()
		return
	_say(row, "", false)
	watch_requested.emit(spec)


func _clear(row: Dictionary) -> void:
	row["open"] = false
	watch_requested.emit(typed(int(row["id"])).merged({"to": "", "port": 0}, true))


func _turn_why(row: Dictionary) -> void:
	var wanted: bool = not bool(row["open"])
	for other: Dictionary in _rows:
		other["open"] = false
	row["open"] = wanted
	for other: Dictionary in _rows:
		(other["why"] as Button).text = SHUT if bool(other["open"]) else WHY
		_show_lines(other)
	_lay_out()


## One of Micke's lamps: red above, green below. The one that is lit has rays round it, so it is not told by colour alone. The last one has
## a cross where its green was.
class LampMark:
	extends Control

	var is_last: bool = false
	var state: String = "empty":
		set(value):
			state = value
			queue_redraw()

	func _init() -> void:
		size = Vector2(34, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 34, 58), Color("2b2d2e"), true)
		_glass(Vector2(17, 16), Color("e0402c"), state == Watch.NO)
		_glass(Vector2(17, 42), Color("5cc46a"), state == Watch.OK and not is_last)
		if is_last:
			for way: Vector2 in [Vector2(6, 6), Vector2(6, -6)]:
				draw_line(Vector2(17, 42) - way, Vector2(17, 42) + way, FRAME_LIGHT, 2.0, true)

	func _glass(at: Vector2, colour: Color, lit: bool) -> void:
		draw_circle(at, 8.0, colour if lit else colour.darkened(0.72), true, -1.0, true)
		if not lit:
			return
		for i: int in 8:
			var way: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
			draw_line(at + way * 9.5, at + way * 12.5, colour, 1.6, true)
