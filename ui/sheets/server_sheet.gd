class_name ServerSheet
extends "res://ui/sheets/sheet.gd"
## The front of the server: its power button, and the little text screen that pulls out.
## Not paper. A plastic drawer front with one dark glass in it and one colour of text.
##
## With the power off the glass is dark and only the button does anything. With it on the
## screen shows the server's own address and how much of its memory and disk is promised
## away. The sheet only asks. The host decides, and the game answers with show_result()
## and a fresh show_server().

signal power_requested(on: bool)
signal address_requested(ip: String, mask: String, gateway: String)
## The same from the server with two network ports, with the one its page is to be on.
signal address_on_port_requested(ip: String, mask: String, gateway: String, port: String)
signal server_chosen(device_id: String)  ## the front of the other one is wanted
signal note_requested(note_id: String)
signal boot_skipped               ## a key was pressed while it was starting

const Filter := preload("res://ui/address_filter.gd")

const WORDS_FILE := "res://data/server.json"
const NOTE_ID := "server_space"
const TWO_NOTE_ID := "own_network"
## Only on the front of the server with two network ports.
const PAGE_ON := "NETWORK PORT %d, WITH THE SERVER'S OWN PAGE"
const PORT_WORD := "Port %d"
const PAGE_HERE := "The server's own page is on this port."
const PAGE_THERE := "Put the server's own page on this port."
const TWO_PORTS := "Two ports"
const FIELDS: PackedStringArray = ["ip", "mask", "gateway"]
## How many blocks a bar is long.
const BLOCKS := 48
## A second click this soon is the same click, not a new wish.
const SAME_CLICK_MS := 450

const CASE := Color("b9b3a2")
const CASE_LIGHT := Color("cfcaba")
const CASE_DARK := Color("8f8a7b")
const GLASS := Color("15130e")
const AMBER := Color("f2a93b")
const AMBER_DIM := Color("b98336")
const AMBER_BACK := Color("4a3414")

var _words: Dictionary = {}
var _state: Dictionary = {}
var _wanted: String = ""
var _asked: String = ""
var _keep_typed: bool = false
var _last_click: int = -SAME_CLICK_MS
var _power: PowerKey
var _power_word: Label
var _power_says: Label
var _screen: VBoxContainer       # what is on the glass while it is on
var _question: VBoxContainer     # in its place while it asks about switching off
var _question_text: Label
var _leave_on: Button
var _fields: Dictionary = {}     # key -> {"edit": LineEdit, "mark": Label}
var _line: Label                 # the screen's own message line
var _bars: Dictionary = {}       # "memory", "disk" -> {"head", "bar", "own", "promised", "free"}
var _machines: Label
var _network: Label
var _port_keys: Dictionary = {}  # "eth0", "eth1" -> the button that puts the page there
var _page_port: String = ""      # "" on a server with only one port
var _other: Button               # to the front of the other server
var _other_id: String = ""
var _two_note: Button
var _boot: Label                 # what it writes while it starts
var _boot_words: Dictionary = {}
var _boot_time: float = INF      # seconds since the button
var _pointers: Dictionary = {}   # "power", "address" -> the drawn arrow


func _init() -> void:
	super()
	sheet_size = Vector2(900, 640)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WORDS_FILE))
	if parsed is Dictionary:
		_words = (parsed as Dictionary).get("screen", {}) as Dictionary
		_boot_words = (parsed as Dictionary).get("boot", {}) as Dictionary
	if _words.is_empty():
		push_error("ServerSheet: %s has no \"screen\" words." % WORDS_FILE)

	# The same sheet, with the server's plastic in place of the paper.
	var front := DrawerFront.new()
	_paper.remove_child(_margin)
	remove_child(_paper)
	_paper.free()
	_paper = front
	add_child(_paper)
	_paper.add_child(_margin)
	theme = _case_theme()
	_margin.add_theme_constant_override("margin_top", 22)
	_margin.add_theme_constant_override("margin_bottom", 44)
	(content.get_parent().get_child(1) as Control).visible = false
	# The maker's plate, with the letters set wide.
	var spaced := FontVariation.new()
	spaced.base_font = Paper.ui_font()
	spaced.spacing_glyph = 3
	_title.add_theme_font_override("font", spaced)
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", CASE_LIGHT)
	var plate: StyleBoxFlat = Paper.flat(Color("2b2d2e"), Color("77746a"), Vector4i(1, 1, 1, 1), 16.0, 5.0)
	_title.add_theme_stylebox_override("normal", plate)
	_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header_buttons.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(NOTE_ID))
	_two_note = add_header_button(TWO_PORTS, "note")
	_two_note.pressed.connect(func() -> void: note_requested.emit(TWO_NOTE_ID))
	_two_note.visible = false
	_other = add_header_button("", "arrow")
	_other.pressed.connect(func() -> void: server_chosen.emit(_other_id))
	_other.visible = false

	content.add_child(_build_power())
	var glass := PanelContainer.new()
	glass.theme = _glass_theme()
	glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The glass is as big dark as it is lit.
	glass.custom_minimum_size.y = 500.0
	content.add_child(glass)
	_screen = VBoxContainer.new()
	_screen.add_theme_constant_override("separation", 8)
	glass.add_child(_screen)
	_build_screen()
	_boot = _print("", "Bright")
	_boot.visible = false
	_boot.size_flags_vertical = Control.SIZE_FILL
	glass.add_child(_boot)
	_question = VBoxContainer.new()
	_question.add_theme_constant_override("separation", 18)
	_question.visible = false
	glass.add_child(_question)
	_build_question()


## Other words than those of the story, for the keys that are in `over`.
func set_words(over: Dictionary) -> void:
	_words = _words.merged(over, true)


## A button beside the power button that leads on to something else about this server.
func add_way(text: String, icon: String) -> Button:
	var button: Button = make_button(text, icon)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_power.get_parent().add_child(button)
	return button


## Open the sheet with the server as the host knows it, or bring an open one up to date.
## `device` is the server from the host's "devices".
func show_server(device: Dictionary) -> void:
	var was_open: bool = is_open
	_state = device.duplicate(true)
	# Seconds since it was switched on. Left out, it has been on for long.
	_boot_time = float(device.get("booted", INF))
	set_title(str(device.get("name", "")))
	_two_note.visible = device.has("page_port")
	if not was_open:
		_keep_typed = false
		_asked = ""
		_clear_problem()
		_power_says.text = ""
	if not was_open or not _is_on() or _running() == 0:
		_question.visible = false
	if not _keep_typed:
		for key: String in FIELDS:
			_edit(key).text = str(_state.get(key, ""))
			_edit(key).caret_column = _edit(key).text.length()
		_page_port = str(_state.get("page_port", ""))
	_show_port()
	_fill_bar("memory", "MB")
	_fill_bar("disk", "GB")
	var machines: int = (_state.get("machines", []) as Array).size()
	if machines == 0:
		_machines.text = _word("machines_none")
	else:
		_machines.text = Paper.fill(_word("machines_one" if machines == 1 else "machines"), {"count": machines, "on": _running()})
	if device.has("runs"):
		_machines.text = str(device["runs"]) + (" " + _machines.text if machines > 0 else "")
	_show_power()
	refit()
	open_sheet()


## With two servers there is a way from the front of the one to the front of the other. {} takes it away.
func set_other(server: Dictionary) -> void:
	_other_id = str(server.get("id", ""))
	_other.text = str(server.get("name", ""))
	_other.visible = _other_id != ""


## Another server's front: what was typed on the last one is not about this one.
func change_server(device: Dictionary) -> void:
	_keep_typed = false
	_asked = ""
	_question.visible = false
	_power_says.text = ""
	_clear_problem()
	show_server(device)


## The host's answer to the last thing asked for: {"ok", "text", "field"}. About the power
## it stands beside the button, about the address on the screen under the fields.
func show_result(reply: Dictionary) -> void:
	var asked: String = _asked
	_asked = ""
	var ok: bool = bool(reply.get("ok", false))
	var text: String = str(reply.get("text", ""))
	if asked == "power":
		_power_says.text = text
		_show_power()
		refit()
		return
	if ok:
		_keep_typed = false
		_clear_problem()
		_tell(text if text != "" else Paper.fill(_word("saved"), {"ip": _typed("ip")}), false)
		refit()
		return
	_keep_typed = true
	var wrong: String = str(reply.get("field", ""))
	for key: String in FIELDS:
		((_fields[key] as Dictionary)["mark"] as Label).text = "x" if key == wrong else ""
	if _fields.has(wrong) and is_open and _edit(wrong).is_visible_in_tree():
		_edit(wrong).grab_focus()
	_tell(text, true)
	refit()


## What the current step is about: "power" (the button), "address" (the fields) or "".
func set_wanted(what: String) -> void:
	_wanted = what if what in ["power", "address"] else ""
	_show_power()


## A sentence that has just come onto the sheet is measured as one very narrow column, and
## only finds its height when it has its width. The sheet is fitted again after that.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	# While the sheet is still dropping in it keeps its size.
	while is_inside_tree() and _tween != null and _tween.is_running():
		await get_tree().process_frame
	if is_inside_tree():
		_layout()


# ---------------------------------------------------------------------------
# Building

func _build_power() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 66.0
	_power = PowerKey.new()
	_power.tooltip_text = _word("power")
	_power.pressed.connect(_on_power)
	row.add_child(_power)
	_power_word = Label.new()
	_power_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_power_word)
	row.add_child(_pointer("power", Paper.MARKER_BLACK))
	_power_says = make_text("")
	_power_says.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_power_says)
	return row


func _build_screen() -> void:
	_network = _print(_word("network"), "Bright")
	_screen.add_child(_network)
	for key: String in FIELDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_screen.add_child(row)
		var caption: Label = _print(_word(key), "")
		caption.custom_minimum_size.x = 190.0
		row.add_child(caption)
		var edit := LineEdit.new()
		edit.keep_editing_on_text_submit = true
		edit.custom_minimum_size.x = 240.0
		edit.tooltip_text = _word(key)
		Filter.attach(edit)
		edit.text_submitted.connect(func(_text: String) -> void: _apply())
		edit.text_changed.connect(func(_text: String) -> void: _take_back())
		edit.focus_entered.connect(func() -> void: edit.caret_column = edit.text.length())
		row.add_child(edit)
		var mark: Label = _print("", "Bright")
		mark.custom_minimum_size.x = 20.0
		row.add_child(mark)
		_fields[key] = {"edit": edit, "mark": mark}
		if key == "ip":
			row.add_child(_pointer("address", AMBER))
		elif key == "mask":
			for port: String in Hosting.NICS[Hosting.SECOND]:
				var button := Button.new()
				button.name = port.capitalize()
				button.visible = false
				button.pressed.connect(_on_port.bind(port))
				row.add_child(button)
				_port_keys[port] = button
		elif key == "gateway":
			var apply := Button.new()
			apply.text = _word("apply")
			apply.pressed.connect(_apply)
			row.add_child(apply)
	_line = _print("", "")
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(200.0, 30.0)
	_screen.add_child(_line)
	_screen.add_child(HSeparator.new())
	for what: String in ["memory", "disk"]:
		var head: Label = _print("", "Bright")
		_screen.add_child(head)
		var bar := BlockBar.new(BLOCKS)
		_screen.add_child(bar)
		var parts: Dictionary = {"head": head, "bar": bar}
		var legend := HBoxContainer.new()
		legend.add_theme_constant_override("separation", 10)
		_screen.add_child(legend)
		for kind: String in ["own", "promised", "free"]:
			var sample := BlockBar.new(1)
			sample.blocks = PackedStringArray([kind])
			sample.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			legend.add_child(sample)
			var amount: Label = _print("", "")
			amount.custom_minimum_size.x = 226.0
			legend.add_child(amount)
			parts[kind] = amount
		var gap := Control.new()
		gap.custom_minimum_size.y = 6.0
		_screen.add_child(gap)
		_bars[what] = parts
	_machines = _print("", "Dim")
	_screen.add_child(_machines)


func _build_question() -> void:
	_question.add_child(_print(_word("off_heading"), "Bright"))
	_question_text = _print("", "")
	_question_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question_text.custom_minimum_size.x = 200.0
	_question.add_child(_question_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_question.add_child(row)
	_leave_on = Button.new()
	_leave_on.text = _word("off_no")
	_leave_on.pressed.connect(_drop_question)
	row.add_child(_leave_on)
	var off := Button.new()
	off.text = _word("off_yes")
	off.pressed.connect(func() -> void:
		_question.visible = false
		_ask_power(false))
	row.add_child(off)


func _pointer(key: String, ink: Color) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(30, 28)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var arrow: Control = Icon.new("arrow", ink, 28.0)
	# It points left, back at the thing it stands after.
	arrow.pivot_offset = Vector2(14, 14)
	arrow.rotation = PI
	arrow.visible = false
	slot.add_child(arrow)
	_pointers[key] = arrow
	return slot


func _print(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


func _word(key: String) -> String:
	return str(_words.get(key, ""))


# ---------------------------------------------------------------------------
# Showing it

func _is_on() -> bool:
	return bool(_state.get("power", false))


func _running() -> int:
	var on: int = 0
	for raw: Variant in _state.get("machines", []) as Array:
		if bool((raw as Dictionary).get("on", false)):
			on += 1
	return on


func _show_port() -> void:
	var number: int = _page_port.trim_prefix("eth").to_int() + 1
	_network.text = _word("network") if _page_port == "" else PAGE_ON % number
	for port: String in _port_keys:
		var button: Button = _port_keys[port]
		var is_on: bool = port == _page_port
		button.visible = _page_port != ""
		button.text = ("> " if is_on else "  ") + PORT_WORD % (port.trim_prefix("eth").to_int() + 1)
		button.tooltip_text = PAGE_HERE if is_on else PAGE_THERE


## Nothing is moved before Apply, like the numbers beside it.
func _on_port(port: String) -> void:
	_page_port = port
	_keep_typed = true
	_take_back()
	_show_port()


func _show_power() -> void:
	var on: bool = _is_on()
	_power.lit = on
	_power_word.text = _word("power_on" if on else "power_off")
	if not on and _power_says.text == "":
		_power_says.text = _word("dark")
	elif on and _power_says.text == _word("dark"):
		_power_says.text = ""
	var starting: bool = on and _boot_time < ServerBoot.SECONDS
	_boot.visible = starting and not _question.visible
	set_process(starting)
	_screen.visible = on and not starting and not _question.visible
	for key: String in _pointers:
		(_pointers[key] as Control).visible = key == _wanted
	_first_focus = _edit("ip") if on and not _question.visible and _wanted != "power" else _power
	if _question.visible:
		_first_focus = _leave_on


func _process(delta: float) -> void:
	_boot_time += delta
	if _boot_time < ServerBoot.SECONDS:
		_boot.text = ServerBoot.page(_boot_time, _state, _boot_words)
		return
	_show_power()
	if is_open and _wanted == "address":
		_edit("ip").grab_focus()
	refit()


## Nobody has to watch it twice: a click on the glass or a key goes straight on.
func _input(event: InputEvent) -> void:
	if not is_open or not _boot.visible:
		super(event)
		return
	var key := event as InputEventKey
	var button := event as InputEventMouseButton
	var hurried: bool = key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	hurried = hurried or (button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _boot.get_global_rect().has_point(button.position))
	if hurried and _boot_time > 0.6:
		get_viewport().set_input_as_handled()
		_boot_time = INF
		boot_skipped.emit()
		_process(0.0)
		return
	super(event)


## A bar of blocks: what the server keeps for itself, what is promised to machines, and
## what is free. Each has its own block, so the bar reads without its colour.
func _fill_bar(what: String, unit: String) -> void:
	var numbers: Dictionary = _state.get(what, {}) as Dictionary
	var total: int = maxi(int(numbers.get("total", 0)), 1)
	var own: int = clampi(int(numbers.get("own", 0)), 0, total)
	var free: int = clampi(int(numbers.get("free", 0)), 0, total - own)
	var promised: int = total - own - free
	var own_blocks: int = _blocks(own, total)
	var promised_blocks: int = mini(_blocks(promised, total), BLOCKS - own_blocks)
	# A full one looks full, and one with any room left never does.
	if free == 0:
		promised_blocks = BLOCKS - own_blocks
	elif own_blocks + promised_blocks >= BLOCKS:
		promised_blocks = BLOCKS - own_blocks - 1
	var parts: Dictionary = _bars[what] as Dictionary
	(parts["head"] as Label).text = Paper.fill(_word(what), {"total": "%d %s" % [total, unit]})
	var blocks := PackedStringArray()
	for i: int in BLOCKS:
		blocks.append("own" if i < own_blocks else ("promised" if i < own_blocks + promised_blocks else "free"))
	(parts["bar"] as BlockBar).blocks = blocks
	for kind: Array in [["own", own], ["promised", promised], ["free", free]]:
		(parts[kind[0]] as Label).text = Paper.fill(_word(str(kind[0])), {"amount": "%d %s" % [kind[1], unit]})


static func _blocks(amount: int, total: int) -> int:
	return 0 if amount <= 0 else maxi(1, roundi(float(amount) * float(BLOCKS) / float(total)))


## The message line. A refusal is in reverse, dark on light, and begins with a mark.
func _tell(text: String, problem: bool) -> void:
	_line.text = ("! " + text) if problem and text != "" else text
	_line.theme_type_variation = "Reverse" if problem and text != "" else ""
	_line.modulate.a = 1.0


## What was said about the old numbers goes when others are typed. Its room stays, so nothing moves.
func _take_back() -> void:
	for key: String in FIELDS:
		((_fields[key] as Dictionary)["mark"] as Label).text = ""
	_line.modulate.a = 0.0


func _clear_problem() -> void:
	for key: String in FIELDS:
		((_fields[key] as Dictionary)["mark"] as Label).text = ""
	_tell("", false)


func _edit(key: String) -> LineEdit:
	return (_fields[key] as Dictionary)["edit"] as LineEdit


func _typed(key: String) -> String:
	return _edit(key).text.strip_edges()


# ---------------------------------------------------------------------------
# What the player does

func _on_power() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_click < SAME_CLICK_MS:
		return
	_last_click = now
	if _question.visible:
		_drop_question()
		return
	_power_says.text = ""
	var running: int = _running()
	if _is_on() and running > 0:
		_question_text.text = Paper.fill(_word("off_one" if running == 1 else "off_many"), {"count": running})
		_question.visible = true
		_show_power()
		_leave_on.grab_focus()
		refit()
		return
	_ask_power(not _is_on())


func _ask_power(on: bool) -> void:
	_asked = "power"
	power_requested.emit(on)
	_show_power()


func _drop_question() -> void:
	_question.visible = false
	_show_power()
	_power.grab_focus()
	refit()


func _apply() -> void:
	_clear_problem()
	_keep_typed = false
	var same: bool = true
	for key: String in FIELDS:
		same = same and _typed(key) == str(_state.get(key, ""))
	same = same and _page_port == str(_state.get("page_port", ""))
	if same and _typed("ip") != "":
		_tell(_word("same"), false)
		refit()
		return
	_asked = "address"
	if _page_port == "":
		address_requested.emit(_typed("ip"), _typed("mask"), _typed("gateway"))
	else:
		address_on_port_requested.emit(_typed("ip"), _typed("mask"), _typed("gateway"), _page_port)
	refit()


## Esc takes back the question first, and only then puts the sheet away.
func _cancel() -> void:
	if _question.visible:
		_drop_question()
	else:
		close_sheet()


# ---------------------------------------------------------------------------
# The two looks: old plastic round it, one-colour text inside it

static func _case_theme() -> Theme:
	var made: Theme = Paper.make().duplicate() as Theme
	for kind: String in ["Button", "IconButton"]:
		for state: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = Paper.make().get_stylebox(state, kind).duplicate() as StyleBoxFlat
			box.bg_color = CASE_DARK if state == "pressed" else (CASE_LIGHT if state == "hover" else CASE.lightened(0.1))
			made.set_stylebox(state, kind, box)
	return made


static func _glass_theme() -> Theme:
	var made := Theme.new()
	made.default_font = Paper.mono_font()
	made.default_font_size = 20
	made.set_stylebox("panel", "PanelContainer", Paper.flat(GLASS, Color("4b483f"), Vector4i(5, 6, 4, 4), 30.0, 20.0))
	made.set_color("font_color", "Label", AMBER)
	made.set_constant("line_spacing", "Label", 5)
	for variation: String in ["Bright", "Dim", "Reverse"]:
		made.set_type_variation(variation, "Label")
		made.set_font("font", variation, Paper.mono_font())
		made.set_font_size("font_size", variation, 20)
	made.set_color("font_color", "Bright", Color("ffd08a"))
	made.set_color("font_color", "Dim", AMBER_DIM)
	made.set_color("font_color", "Reverse", GLASS)
	made.set_stylebox("normal", "Reverse", Paper.flat(AMBER, AMBER, Vector4i(0, 0, 0, 0), 8.0, 4.0))
	made.set_stylebox("normal", "LineEdit", Paper.flat(AMBER_BACK, AMBER_DIM, Vector4i(0, 0, 0, 1), 8.0, 4.0))
	made.set_stylebox("focus", "LineEdit", Paper.flat(AMBER_BACK, AMBER, Vector4i(2, 2, 2, 2), 8.0, 4.0, false))
	made.set_color("font_color", "LineEdit", Color("ffd08a"))
	made.set_color("caret_color", "LineEdit", Color(AMBER, 0.6))
	made.set_constant("caret_width", "LineEdit", 11)
	made.set_color("selection_color", "LineEdit", AMBER)
	made.set_color("font_selected_color", "LineEdit", GLASS)
	made.set_stylebox("normal", "Button", Paper.flat(AMBER_BACK, AMBER_DIM, Vector4i(1, 1, 1, 1), 18.0, 4.0))
	made.set_stylebox("hover", "Button", Paper.flat(AMBER, AMBER, Vector4i(1, 1, 1, 1), 18.0, 4.0))
	made.set_stylebox("pressed", "Button", Paper.flat(AMBER_DIM, AMBER, Vector4i(1, 1, 1, 1), 18.0, 4.0))
	made.set_stylebox("focus", "Button", Paper.flat(AMBER, AMBER, Vector4i(2, 2, 2, 2), 18.0, 4.0, false))
	made.set_color("font_color", "Button", AMBER)
	made.set_color("font_focus_color", "Button", AMBER)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.set_color(state, "Button", GLASS)
	var rule := StyleBoxLine.new()
	rule.color = AMBER_DIM
	rule.thickness = 1
	made.set_stylebox("separator", "HSeparator", rule)
	made.set_constant("separation", "HSeparator", 14)
	return made


## The drawer front in place of the paper: yellowed plastic and two screws.
class DrawerFront:
	extends PaperBack

	func _draw() -> void:
		draw_rect(Rect2(Vector2(5, 6), size), PaperColours.SHADOW, true)
		draw_rect(Rect2(Vector2.ZERO, size), CASE, true)
		# Light from above on the top and left edges, shade on the others.
		draw_rect(Rect2(0, 0, size.x, 3), CASE_LIGHT, true)
		draw_rect(Rect2(0, 0, 3, size.y), CASE_LIGHT, true)
		draw_rect(Rect2(0, size.y - 5, size.x, 5), CASE_DARK, true)
		draw_rect(Rect2(size.x - 4, 0, 4, size.y), CASE_DARK, true)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), PaperColours.MARKER_BLACK, false, 1.0)
		_screw(Vector2(17, size.y - 22), 0.5)
		_screw(Vector2(size.x - 18, size.y - 21), 2.0)

	func _screw(at: Vector2, turned: float) -> void:
		draw_circle(at, 7.0, Color("6d695e"))
		draw_circle(at + Vector2(-0.5, -0.7), 5.6, Color("a39e90"))
		for turn: float in [turned, turned + PI * 0.5]:
			var arm: Vector2 = Vector2(cos(turn), sin(turn)) * 3.8
			draw_line(at - arm, at + arm, Color("3f3c34"), 1.6, true)


## A row of blocks on the screen. What the server keeps is chequered, what is promised is
## solid, and what is free is a dot, so they are told apart by shape.
class BlockBar:
	extends Control

	const STEP := 16.0

	var blocks: PackedStringArray = PackedStringArray():
		set(value):
			blocks = value
			queue_redraw()

	func _init(count: int) -> void:
		custom_minimum_size = Vector2(STEP * float(count), 24.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i: int in blocks.size():
			var block := Rect2(STEP * float(i), 1.0, STEP - 4.0, 22.0)
			match blocks[i]:
				"own":
					for row: int in 6:
						for column: int in 3:
							if (row + column) % 2 == 0:
								draw_rect(Rect2(block.position + Vector2(4.0 * column, 4.0 * row - 1.0), Vector2(4, 4)), AMBER, true)
				"promised":
					draw_rect(block, AMBER, true)
				_:
					draw_rect(Rect2(block.get_center() - Vector2(2, 2), Vector2(4, 4)), AMBER_DIM, true)


## The power button: a square key with the usual mark on it and a lamp in its corner. It
## sits lower while the server is on. The word beside it says the same.
class PowerKey:
	extends Button

	var lit: bool = false:
		set(value):
			lit = value
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(66, 58)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _draw() -> void:
		var down: bool = lit or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
		var drop: float = 3.0 if down else 0.0
		draw_rect(Rect2(Vector2.ZERO, size), Color("4b483f"), true)
		var key := Rect2(3, 2 + drop, size.x - 6, size.y - (6 if down else 9))
		draw_rect(key, CASE_LIGHT if is_hovered() else Color("a8a292"), true)
		draw_line(key.position, key.position + Vector2(key.size.x, 0), Color("dcd8ca"), 2.0)
		if not down:
			draw_rect(Rect2(3, size.y - 7, size.x - 6, 4), Color("7b7668"), true)
		var middle: Vector2 = key.get_center() + Vector2(0, 2)
		var ink := Color("2a2822")
		draw_arc(middle, 11.0, -PI * 0.5 + 0.62, PI * 1.5 - 0.62, 24, ink, 2.5, true)
		draw_line(middle + Vector2(0, -14), middle + Vector2(0, -2), ink, 2.5, true)
		draw_circle(key.position + Vector2(key.size.x - 9, 9), 3.6, Color("3d3a32"))
		if lit:
			draw_circle(key.position + Vector2(key.size.x - 9, 9), 2.8, Color("4fe06a"))
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size).grow(2.0), PaperTheme.MARKER_BLACK, false, 2.0)
