class_name RouterSheet
extends "res://ui/sheets/sheet.gd"
## The router's two ports: an address and a mask each. The sheet only asks. The host
## decides, and the game answers with show_applied() or show_problem().

signal apply_requested(port_name: String, ip: String, mask: String)
signal note_requested(note_id: String)

const Filter := preload("res://ui/address_filter.gd")

const NOTE_ID := "router_ports"
const PORT_COLUMN := 112.0
## Under the two rows there is room from the start for what is wrong with both and how it went,
## so the fields and the buttons stay where they are when something is turned down.
const ANSWER_ROOM := 184.0
const PORT_ORDER: PackedStringArray = ["eth0", "eth1"]
const PORT_LABELS: Dictionary = {"eth0": "ETH 0", "eth1": "ETH 1"}

var _state: Dictionary = {}
var _rows: Dictionary = {}       # port name -> {"ip": LineEdit, "mask": LineEdit, ...}
var _problems: Dictionary = {}   # port name -> true while a problem is shown
var _status: Label
var _done: Label  # what was set, when something else was not
var _answers: VBoxContainer
var _wanted_port: String = ""
var _waiting: Dictionary = {}    # port name -> true while its typed values are on their way to the host
var _said := PackedStringArray() # what this press of Apply has set so far


func _init() -> void:
	super()
	sheet_size = Vector2(820, 440)
	tilt_degrees = -0.5
	set_title("Router ports")
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(NOTE_ID))

	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 12)
	content.add_child(legend)
	legend.add_child(_column_label("Port", PORT_COLUMN))
	legend.add_child(_column_label("IP address", 250.0))
	legend.add_child(_column_label("Subnet mask", 250.0))
	legend.add_child(_column_label("Cable", 100.0))

	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 6)
	for port_name: String in PORT_ORDER:
		_build_row(port_name)
	# Not a container: a sentence that has not found its lines yet must not push the paper open.
	var room := Control.new()
	room.custom_minimum_size.y = ANSWER_ROOM
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(room)
	room.add_child(_answers)
	_answers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	_done = make_text("", "Small")
	_done.visible = false
	_answers.add_child(_done)
	_answers.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	var revert: Button = make_button("Revert")
	revert.pressed.connect(_on_revert)
	buttons.add_child(revert)
	var apply: Button = make_button("Apply", "tick")
	apply.pressed.connect(_on_apply)
	buttons.add_child(apply)


## Open the sheet with the router as the host knows it.
func open_router(device_state: Dictionary) -> void:
	_state = device_state.duplicate(true)
	set_title("%s ports" % str(device_state.get("name", "Router")))
	_problems.clear()
	_fill_all()
	_status.text = "Each port needs its own network."
	_show_wanted()
	refit()
	open_sheet()


## The port the current step is about, "" for none. Its row gets a drawn arrow, and the
## next time the sheet opens the cursor starts in that row. An open sheet keeps the
## cursor where the player has it.
func set_wanted_port(port_name: String) -> void:
	_wanted_port = port_name if _rows.has(port_name) else ""
	_show_wanted()


## Mark one field as wrong, with the sentence that says why. `field` is "ip" or "mask".
func show_problem(port_name: String, field: String, text: String) -> void:
	if not _rows.has(port_name):
		_status.text = text
		_status.theme_type_variation = "Problem"
		return
	var row: Dictionary = _rows[port_name] as Dictionary
	_problems[port_name] = true
	for key: String in ["ip", "mask"]:
		var wrong: bool = key == field or (field != "ip" and field != "mask")
		(row[key + "_mark"] as Control).visible = wrong
		var edit: LineEdit = row[key] as LineEdit
		if wrong:
			edit.add_theme_color_override("font_color", Paper.FAULT_RED)
		else:
			edit.remove_theme_color_override("font_color")
	var sentence: Label = row["problem"] as Label
	sentence.text = "%s: %s" % [PORT_LABELS[port_name], text]
	sentence.visible = true
	_status.text = _outcome()
	_status.theme_type_variation = "Problem"
	var first_wrong: LineEdit = row["mask" if field == "mask" else "ip"] as LineEdit
	if is_open and first_wrong.is_inside_tree():
		first_wrong.grab_focus()
	refit()


## The host accepted a change. Refresh from the new state and say what was set.
func show_applied(device_state: Dictionary) -> void:
	var before: Dictionary = _state.get("ports", {}) as Dictionary
	var after: Dictionary = device_state.get("ports", {}) as Dictionary
	for port_name: String in PORT_ORDER:
		var old: Dictionary = before.get(port_name, {}) as Dictionary
		var now: Dictionary = after.get(port_name, {}) as Dictionary
		if str(old.get("ip", "")) != str(now.get("ip", "")) or str(old.get("mask", "")) != str(now.get("mask", "")):
			if _waiting.has(port_name):
				pass  # emptied for a moment, to let the other port have its network
			elif str(now.get("ip", "")) == "":
				_said.append("%s has no address now." % str(PORT_LABELS[port_name]))
			else:
				_said.append("%s is %s, mask %s." % [PORT_LABELS[port_name], now.get("ip", ""), now.get("mask", "")])
			_clear_problem(port_name)
	_state = device_state.duplicate(true)
	for port_name: String in PORT_ORDER:
		# What is typed in and not set yet stays as it was typed.
		if _problems.has(port_name) or _waiting.has(port_name):
			_fill_link(port_name)
		else:
			_fill_row(port_name)
	_status.theme_type_variation = "Problem" if not _problems.is_empty() else "Small"
	_status.text = _outcome()
	refit()


func _outcome() -> String:
	_done.visible = not _said.is_empty() and not _problems.is_empty()
	_done.text = "Set. " + " ".join(_said)
	var parts := PackedStringArray()
	if not _said.is_empty() and _problems.is_empty():
		parts.append("Set. " + " ".join(_said))
	for port_name: String in PORT_ORDER:
		if _problems.has(port_name):
			parts.append("%s is not set. Look for the cross." % PORT_LABELS[port_name])
	return " ".join(parts) if not parts.is_empty() else "Nothing changed."


func _show_wanted() -> void:
	for port_name: String in PORT_ORDER:
		((_rows[port_name] as Dictionary)["pointer"] as Control).visible = port_name == _wanted_port
	var first: String = _wanted_port if _wanted_port != "" else PORT_ORDER[0]
	_first_focus = (_rows[first] as Dictionary)["ip"] as Control


func _column_label(text: String, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Small"
	label.custom_minimum_size.x = width
	return label


func _build_row(port_name: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	var name_cell := HBoxContainer.new()
	name_cell.add_theme_constant_override("separation", 6)
	name_cell.custom_minimum_size.x = PORT_COLUMN
	row.add_child(name_cell)
	# The arrow keeps its place when it is not shown, so the rows stay in line.
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(24, 24)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_cell.add_child(slot)
	var pointer: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	pointer.visible = false
	slot.add_child(pointer)
	var port_label := Label.new()
	port_label.text = str(PORT_LABELS[port_name])
	port_label.theme_type_variation = "Heading"
	name_cell.add_child(port_label)

	var entry: Dictionary = {"pointer": pointer}
	for key: String in ["ip", "mask"]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		cell.custom_minimum_size.x = 250.0
		row.add_child(cell)
		var edit := LineEdit.new()
		# Enter must not end the typing: the next key belongs in the same place.
		edit.keep_editing_on_text_submit = true
		edit.custom_minimum_size.x = 210.0
		edit.placeholder_text = "not set"
		edit.add_theme_color_override("font_placeholder_color", Color("8c887e"))
		Filter.attach(edit)
		edit.tooltip_text = ("%s IP address" if key == "ip" else "%s subnet mask") % str(PORT_LABELS[port_name])
		edit.text_submitted.connect(func(_text: String) -> void: _on_apply())
		edit.text_changed.connect(func(_text: String) -> void: _take_back(port_name))
		cell.add_child(edit)
		var mark: Control = Icon.new("cross", Paper.FAULT_RED, 22.0)
		mark.visible = false
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(mark)
		entry[key] = edit
		entry[key + "_mark"] = mark

	var link := Label.new()
	link.custom_minimum_size.x = 100.0
	row.add_child(link)
	entry["link"] = link

	var problem: Label = make_text("", "Problem")
	problem.visible = false
	_answers.add_child(problem)
	entry["problem"] = problem
	_rows[port_name] = entry


func _port_state(port_name: String) -> Dictionary:
	return (_state.get("ports", {}) as Dictionary).get(port_name, {}) as Dictionary


func _fill_all() -> void:
	for port_name: String in PORT_ORDER:
		_clear_problem(port_name)
		_fill_row(port_name)


func _fill_row(port_name: String) -> void:
	var row: Dictionary = _rows[port_name] as Dictionary
	var port: Dictionary = _port_state(port_name)
	(row["ip"] as LineEdit).text = str(port.get("ip", ""))
	(row["mask"] as LineEdit).text = str(port.get("mask", ""))
	_fill_link(port_name)


func _fill_link(port_name: String) -> void:
	var row: Dictionary = _rows[port_name] as Dictionary
	(row["link"] as Label).text = "link" if bool(_port_state(port_name).get("link", false)) else "no cable"


func _clear_problem(port_name: String) -> void:
	var row: Dictionary = _rows[port_name] as Dictionary
	_problems.erase(port_name)
	for key: String in ["ip", "mask"]:
		(row[key + "_mark"] as Control).visible = false
		(row[key] as LineEdit).remove_theme_color_override("font_color")
	(row["problem"] as Control).visible = false


## What was wrong with a row is about the old numbers, so it goes when others are typed.
func _take_back(port_name: String) -> void:
	if not _problems.has(port_name):
		return
	_clear_problem(port_name)
	_status.text = "Not set yet. Press Apply."
	_status.theme_type_variation = "Small"


## Both rows are read before anything is asked for. The host takes one port at a time.
func _on_apply() -> void:
	var typed: Dictionary = {}
	_said.clear()
	_done.visible = false
	_waiting.clear()
	_status.theme_type_variation = "Small"
	for port_name: String in PORT_ORDER:
		var row: Dictionary = _rows[port_name] as Dictionary
		var ip: String = (row["ip"] as LineEdit).text.strip_edges()
		var mask: String = (row["mask"] as LineEdit).text.strip_edges()
		var port: Dictionary = _port_state(port_name)
		_clear_problem(port_name)
		if ip != str(port.get("ip", "")) or mask != str(port.get("mask", "")):
			typed[port_name] = {"ip": ip, "mask": mask}
			_waiting[port_name] = true
	if typed.is_empty():
		var empty: bool = PORT_LABELS.keys().all(func(port_name: String) -> bool: return str(_port_state(port_name).get("ip", "")) == "")
		_status.text = "Nothing is typed in yet. Click a field and fill in the address and the mask." if empty else "Nothing changed."
		refit()
		return
	var order: PackedStringArray = PackedStringArray(typed.keys())
	if typed.size() == 2 and _overlap(typed["eth0"], _port_state("eth1")):
		# ETH 1 has to leave that network before ETH 0 can have it.
		order.reverse()
		if _overlap(typed["eth1"], _port_state("eth0")) and _is_sound(typed["eth0"]) and _is_sound(typed["eth1"]) and not _overlap(typed["eth0"], typed["eth1"]):
			apply_requested.emit("eth0", "", "")  # they change places
	for port_name: String in order:
		_waiting.erase(port_name)
		apply_requested.emit(port_name, str(typed[port_name]["ip"]), str(typed[port_name]["mask"]))
	refit()


static func _overlap(a: Dictionary, b: Dictionary) -> bool:
	return Ip.overlaps(Ip.parse(str(a.get("ip", ""))), Ip.parse(str(a.get("mask", ""))), Ip.parse(str(b.get("ip", ""))), Ip.parse(str(b.get("mask", ""))))


## An address and a mask that the router will take. Nothing is emptied for one that it will not.
static func _is_sound(values: Dictionary) -> bool:
	var ip: int = Ip.parse(str(values["ip"]))
	var mask: int = Ip.parse(str(values["mask"]))
	return Ip.is_unicast(ip) and Ip.is_valid_mask(mask) and Ip.prefix_length(mask) <= 30 \
			and ip != Ip.network_of(ip, mask) and ip != Ip.broadcast_of(ip, mask)


func _on_revert() -> void:
	_fill_all()
	_done.visible = false
	_status.theme_type_variation = "Small"
	_status.text = "Put back to what the router is using."
	refit()
