class_name GuardWindow
extends Panel
## Firewall: the computer's own, which comes with the second update. On or off, and a list of what it lets in all the same.
##
## Nothing is asked of the host before Save, which sends the whole list at once. Cancel, Close and Escape put back what was there. The window says
## nothing about whether a line is wise: it only shows what is so. The words are in data/night_words.json, under "guard".

## open: [{"proto": "tcp" or "udp", "port": 0 for all, "from": "any", "near" or an address}]
signal guard_requested(on: bool, open: Array)
signal undo_requested
signal note_requested(note_id: String)

const Filter := preload("res://ui/address_filter.gd")
const WORDS := "res://data/night_words.json"
const NOTE := "pc_firewall"
const SLOT := "firewall"
const SIZE := Vector2(860, 620)
const ROW := 38.0
const LIST_TOP := 170.0
const QUIET := Color("3b3933")
const PALE := Color("77736a")
const LINE := Color("a19c90")
const DOUBLE_CLICK := 450             ## ms: a second click this soon is the same one
const FROM: PackedStringArray = ["any", "near", "one"]

var _pc: PcScreen
var _words: Dictionary = {}
var _near: String = ""
var _saved: Dictionary = {"on": false, "open": []}
var _on: bool = false
var _open: Array = []
var _asked: String = ""               ## what the host was asked last: "save" or "undo"
var _undoing: bool = false            ## it has asked whether to take the update off
var _pressed_at: int = -DOUBLE_CLICK
var _task: Button
var _choice: Dictionary = {}          ## "on" and "off", each a PcScreen.Radio, as in the two below
var _proto: Dictionary = {}
var _from: Dictionary = {}
var _list: ScrollContainer
var _rows: VBoxContainer
var _port: LineEdit
var _address: LineEdit
var _said: Label
var _buttons: Dictionary[String, Button] = {}


## Give a PC the window. It is closed, and has a button on the task bar.
static func attach(screen: PcScreen) -> GuardWindow:
	var window := GuardWindow.new()
	window._setup(screen)
	return window


func detach() -> void:
	_pc.drop_task(SLOT)
	queue_free()


## `device` is the computer from the state, with its "patch" and "guard". `near` is its own network, as "192.168.1.0/24". What is being changed and has not
## been saved is left alone.
func show_state(device: Dictionary, near: String) -> void:
	_near = _as_read(near)
	var guard: Dictionary = device.get("guard", {"on": false, "open": []})
	var now: Dictionary = {"on": bool(guard["on"]), "open": _whole(guard["open"])}
	var was_changed: bool = _is_changed()
	var is_news: bool = now != _saved
	_saved = now
	if not was_changed or (is_news and not _is_changed()):
		_take_saved()
	_fill()


## The host's answer to what was asked last.
func show_result(reply: Dictionary) -> void:
	var asked: String = _asked
	_asked = ""
	_undoing = false
	if not bool(reply.get("ok", false)):
		_say(str(reply.get("text", "")), PcScreen.BAD)
	elif asked == "undo":
		_say(str(_words["undone"]), PcScreen.GOOD)
	else:
		_saved = {"on": _on, "open": _open.duplicate(true)}
		_say(str(_words["saved"]), PcScreen.GOOD)
	_fill_buttons()


func open() -> void:
	visible = true
	move_to_front()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_say("", PcScreen.INK)
	_fill()
	_paint_task()


## What was not saved is gone.
func close() -> void:
	visible = false
	_undoing = false
	_take_saved()
	_port.text = ""
	_address.text = ""
	_say("", PcScreen.INK)
	_fill()
	_paint_task()


## What stands in the window now, saved or not: {"on", "open"}.
func as_shown() -> Dictionary:
	return {"on": _on, "open": _open.duplicate(true)}


# ---------------------------------------------------------------------------
# Building

func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = (JSON.parse_string(FileAccess.get_file_as_string(WORDS)) as Dictionary)["guard"]
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	position = Vector2(PcScreen.EDGE, PcScreen.EDGE)
	size = Vector2(minf(SIZE.x, screen.size.x - PcScreen.EDGE * 2.0), minf(SIZE.y, screen.size.y - PcScreen.TASKBAR - PcScreen.EDGE * 2.0))
	visible = false
	screen.add_child(self)
	_build_head()
	for key: String in ["on", "off"]:
		var radio: PcScreen.Radio = _radio(str(_words[key]), Vector2(18, 54.0 if key == "on" else 88.0), 560.0)
		radio.pressed.connect(_on_choice.bind(key == "on"))
		_choice[key] = radio
	add_child(screen._label(str(_words["list"]), screen._ui_bold, 20, PcScreen.INK, Vector2(18, LIST_TOP - 32.0)))
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", screen._sunken(PcScreen.FIELD, PcScreen.FRAME_DARK))
	back.position = Vector2(18, LIST_TOP)
	back.size = Vector2(size.x - 36.0, size.y - 212.0 - LIST_TOP)
	add_child(back)
	_list = ScrollContainer.new()
	_list.position = Vector2(2, 2)
	_list.size = back.size - Vector2(4, 4)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	screen._style_scroll_bar(_list.get_v_scroll_bar())
	back.add_child(_list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(_rows)
	_build_let_in(size.y - 202.0)
	_build_foot()
	_task = screen._button(str(_words["title"]), Rect2())
	_task.pressed.connect(_on_task)
	screen.hang_task(SLOT, _task, 128.0)
	_paint_task()


func _build_head() -> void:
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(size.x - 12.0, 38)
	add_child(bar)
	bar.add_child(_pc._label(str(_words["title"]), _pc._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = _pc._button(str(_words["close"]), Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(close)
	bar.add_child(shut)
	var note: Button = _pc._button(str(_words["note"]), Rect2(bar.size.x - 257.0, 3, 148, 32))
	note.add_theme_font_size_override("font_size", 18)
	note.pressed.connect(func() -> void: note_requested.emit(NOTE))
	bar.add_child(note)


## Two rows: what, and who may.
func _build_let_in(y: float) -> void:
	add_child(_pc._label(str(_words["let_in"]), _pc._ui_bold, 20, PcScreen.INK, Vector2(18, y + 4.0)))
	var x: float = 100.0
	for key: String in ["tcp", "udp"]:
		var radio: PcScreen.Radio = _radio(key.to_upper(), Vector2(x, y + 3.0), 92.0)
		radio.pressed.connect(_pick.bind(_proto, key))
		_proto[key] = radio
		x += 98.0
	add_child(_pc._label(str(_words["port"]), _pc._ui_font, 20, PcScreen.INK, Vector2(x + 8.0, y + 4.0)))
	_port = _edit(Rect2(x + 58.0, y, 110, 38))
	_port.max_length = 5
	add_child(_pc._label(str(_words["port_hint"]), _pc._ui_font, 20, QUIET, Vector2(x + 178.0, y + 4.0)))
	var add: Button = _pc._button(str(_words["add"]), Rect2(size.x - 128.0, y - 1.0, 110, 40))
	add.pressed.connect(_on_add)
	add_child(add)
	_buttons["add"] = add
	y += 46.0
	x = 18.0
	for part: Array in [["any", 172.0], ["near", 224.0], ["one", 206.0]]:
		var key: String = part[0]
		var radio: PcScreen.Radio = _radio(str(_words["from_" + key]), Vector2(x, y + 3.0), part[1])
		radio.pressed.connect(func() -> void:
			_pick(_from, key)
			if key == "one":
				_address.grab_focus())
		_from[key] = radio
		x += float(part[1])
	_address = _edit(Rect2(x + 4.0, y, size.x - 18.0 - x - 4.0, 38))
	Filter.attach(_address)
	# Whoever types an address means that one.
	_address.text_changed.connect(func(text: String) -> void:
		if text != "":
			_pick(_from, "one"))
	_pick(_proto, "tcp")
	_pick(_from, "any")


func _build_foot() -> void:
	_said = _pc._label("", _pc._ui_font, 20, PcScreen.INK, Vector2(18, size.y - 112.0))
	_said.size = Vector2(size.x - 36.0, 54)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_said)
	var low: float = size.y - 54.0
	for part: Array in [["undo", 18.0, 220.0], ["undo_yes", 18.0, 150.0], ["undo_no", 180.0, 150.0], ["save", size.x - 280.0, 126.0], ["cancel", size.x - 144.0, 126.0]]:
		var button: Button = _pc._button(str(_words[part[0]]), Rect2(part[1], low, part[2], 42))
		button.pressed.connect(_on_button.bind(str(part[0])))
		add_child(button)
		_buttons[part[0]] = button


func _radio(text: String, at: Vector2, wide: float) -> PcScreen.Radio:
	var radio := PcScreen.Radio.new(text, _pc._ui_font)
	radio.position = at
	radio.size = Vector2(wide, 30)
	radio.pressed.connect(_pc._on_any_click)
	add_child(radio)
	return radio


func _edit(rect: Rect2) -> LineEdit:
	var edit := LineEdit.new()
	edit.keep_editing_on_text_submit = true
	edit.context_menu_enabled = false
	edit.caret_blink = true
	edit.add_theme_font_override("font", _pc._mono_font)
	edit.add_theme_font_size_override("font_size", 20)
	edit.add_theme_color_override("font_color", PcScreen.INK)
	edit.add_theme_color_override("caret_color", PcScreen.INK)
	edit.add_theme_constant_override("caret_width", 2)
	edit.add_theme_stylebox_override("normal", _pc._sunken(PcScreen.FIELD, PcScreen.FRAME_DARK))
	edit.add_theme_stylebox_override("focus", _pc._sunken(PcScreen.FIELD, PcScreen.TITLE))
	edit.position = rect.position
	edit.size = rect.size
	edit.text_changed.connect(_pc._on_typed)
	edit.text_changed.connect(func(_text: String) -> void: _say("", PcScreen.INK))
	edit.text_submitted.connect(func(_text: String) -> void: _on_add())
	add_child(edit)
	return edit


# ---------------------------------------------------------------------------
# Filling

func _take_saved() -> void:
	_on = bool(_saved["on"])
	_open = (_saved["open"] as Array).duplicate(true)


func _is_changed() -> bool:
	return _on != bool(_saved["on"]) or _open != _saved["open"]


## A number that has been through a save or the network is whole again.
static func _whole(lines: Array) -> Array:
	return lines.map(func(one: Dictionary) -> Dictionary: return {"proto": str(one["proto"]), "port": int(one["port"]), "from": str(one["from"])})


## A network is written from its first address to its last everywhere on the screens.
static func _as_read(near: String) -> String:
	var address: int = Ip.parse(near.get_slice("/", 0))
	return Ip.range_text(address, Ip.mask_from_prefix(near.get_slice("/", 1).to_int())) if near.contains("/") and address >= 0 else near


func _fill() -> void:
	_choice["on"].on = _on
	_choice["off"].on = not _on
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	var ink: Color = PcScreen.INK if _on else PALE
	if _open.is_empty():
		var none := Control.new()
		none.custom_minimum_size = Vector2(0, ROW)
		none.add_child(_pc._label(str(_words["empty"]), _pc._ui_font, 20, QUIET if _on else PALE, Vector2(12, 6)))
		_rows.add_child(none)
	for i: int in _open.size():
		_rows.add_child(_row(_open[i], i, ink))
	_fill_buttons()


func _row(one: Dictionary, index: int, ink: Color) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(0, ROW)
	var under := StyleBoxFlat.new()
	under.draw_center = false
	under.border_color = Color(LINE, 0.5)
	under.border_width_bottom = 1
	row.add_theme_stylebox_override("panel", under)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_pc._label(str(_words["all_line" if int(one["port"]) == 0 else "port_line"]).format({"proto": str(one["proto"]).to_upper(), "port": int(one["port"])}), _pc._ui_bold, 20, ink, Vector2(12, 6)))
	row.add_child(_pc._label(_from_text(str(one["from"])), _pc._ui_font, 20, ink, Vector2(170, 6)))
	var away: Button = _pc._button(str(_words["remove"]), Rect2(size.x - 36.0 - 4.0 - 20.0 - 112.0, 3, 104, 32))
	away.pressed.connect(_on_remove.bind(index))
	row.add_child(away)
	return row


func _from_text(from: String) -> String:
	match from:
		"any":
			return str(_words["from_any"])
		"near":
			return str(_words["near_is"]).format({"near": _near}) if _near != "" else str(_words["from_near"])
	return str(_words["one_is"]).format({"address": from})


func _fill_buttons() -> void:
	_buttons["undo"].visible = not _undoing
	_buttons["undo_yes"].visible = _undoing
	_buttons["undo_no"].visible = _undoing


func _say(text: String, colour: Color) -> void:
	_said.text = text
	_said.add_theme_color_override("font_color", colour)


func _paint_task() -> void:
	_task.add_theme_stylebox_override("normal", _pc._sunken(PcScreen.FRAME_LIGHT, PcScreen.FRAME_DARK) if visible else _pc._raised(PcScreen.FRAME))
	_task.add_theme_font_override("font", _pc._ui_bold if visible else _pc._ui_font)


# ---------------------------------------------------------------------------
# Clicks

func _on_task() -> void:
	if visible and _pc.is_in_front(self):
		close()
	else:
		open()


static func _pick(among: Dictionary, key: String) -> void:
	for other: String in among:
		(among[other] as PcScreen.Radio).on = other == key


static func _picked(among: Dictionary) -> String:
	for key: String in among:
		if (among[key] as PcScreen.Radio).on:
			return key
	return ""


func _tell_changed() -> void:
	_undoing = false
	_say(str(_words["unsaved"]) if _is_changed() else "", QUIET)
	_fill()


func _on_choice(on: bool) -> void:
	_on = on
	_tell_changed()


func _on_remove(index: int) -> void:
	# The next row takes the place of the one that went, and is not meant by the same double click.
	if _is_double_click():
		return
	_open.remove_at(index)
	_tell_changed()


func _on_add() -> void:
	if _is_double_click():
		return
	var typed: String = _port.text.strip_edges().to_lower()
	var port: int = 0 if typed == str(_words["all"]) else typed.to_int() if typed.is_valid_int() else -1
	if port < 0 or port > NetworkSim.PORT_MAX or (port == 0 and typed != str(_words["all"])):
		_say(str(_words["bad_port"]), PcScreen.BAD)
		_port.grab_focus()
		return
	var from: String = _picked(_from)
	if from == "one":
		var address: int = Ip.parse(_address.text)
		if address < 0:
			_say(str(_words["bad_address"]), PcScreen.BAD)
			_address.grab_focus()
			return
		from = Ip.to_text(address)
	var line: Dictionary = {"proto": _picked(_proto), "port": port, "from": from}
	var most: int = int(Care.c2("updates")["lines_max"])
	if _open.has(line):
		_say(str(_words["already"]), PcScreen.BAD)
		return
	if _open.size() >= most:
		_say(str(_words["full"]).format({"max": most}), PcScreen.BAD)
		return
	_open.append(line)
	_port.text = ""
	_address.text = ""
	_tell_changed()
	_show_last.call_deferred()


func _show_last() -> void:
	await get_tree().process_frame
	_list.scroll_vertical = int(ROW) * _open.size()


func _on_button(key: String) -> void:
	if key == "cancel":
		close()
		return
	if _is_double_click():
		return
	match key:
		"undo":
			_undoing = true
			_say(str(_words["undo_ask"]), PcScreen.INK)
		"undo_no":
			_undoing = false
			_say("", PcScreen.INK)
		"undo_yes":
			_asked = "undo"
			undo_requested.emit()
		"save":
			_undoing = false
			if _is_changed():
				_asked = "save"
				guard_requested.emit(_on, _open.duplicate(true))
			else:
				_say(str(_words["same"]), QUIET)
	_fill_buttons()


func _is_double_click() -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _pressed_at < DOUBLE_CLICK:
		return true
	_pressed_at = now
	return false


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
