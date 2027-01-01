class_name SwitchSheet
extends "res://ui/sheets/sheet.gd"
## The settings of a switch that can be told who belongs together. The front of the switch
## is drawn as it looks, and every port has a strip of tape with its VLAN's number and
## pattern. The player picks a VLAN in the list and clicks the ports that go in it.
##
## The last thing in the list is a trunk: with that picked, a click on a port turns up a page
## for that one port, where several VLANs are ticked.
##
## A port that has a cable, but shares no VLAN with any other cable, gets a ring drawn round
## its tape and is named in the line under the switch.
##
## The sheet only asks. The host decides, and the game answers with show_result() and a
## fresh show_switch(), in either order.

## A new number adds a VLAN. A number that is there gets the new name.
signal vlan_set_requested(id: int, name: String)
signal vlan_remove_requested(id: int)
## `mode` is "access" or "trunk". `vlan` is the one without a tag, `allowed` the ones with
## their tag. For an access port `allowed` is empty.
signal port_vlan_requested(port: String, mode: String, vlan: int, allowed: Array)
signal note_requested(note_id: String)

const NOTE_ID := "vlan"
## While the trunk is picked.
const TRUNK_NOTE_ID := "trunk"
## After looking at a port that is shut, or that something goes round and round in.
const RING_NOTE_ID := "spanning_tree"
const RING_LINES := 3
const PORT_COUNT := 24
const MOST_VLANS := 24
const HIGHEST_ID := 4094
const LONGEST_NAME := 20
## In place of a VLAN's number while the trunk is picked.
const TRUNK := 0
## The list and the page for a trunk are this high, so the ports never move under the mouse.
const LIST_HEIGHT := 184.0
## What a step can point at: a new VLAN, the ports, or the trunk.
const WANTED: PackedStringArray = ["vlan", "ports", "trunk"]

var _state: Dictionary = {}
var _plugged: Dictionary = {}
var _patterns: Dictionary = {}   # VLAN id -> the number of its pattern
var _chosen: int = 1             # the VLAN that ports are put in, or TRUNK
var _choose_next: int = 0        # a VLAN that was asked for, chosen as soon as it is there
var _rule: Label
var _front: SwitchFront
var _ports: Dictionary = {}      # "1" to "24" -> PortFace
var _about: Label                # what is in the port that is pointed at
var _alone: Label
var _lower: HBoxContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _rows: Dictionary = {}       # VLAN id -> VlanRow
var _trunk_row: VlanRow
var _group := ButtonGroup.new()
var _rename: Button
var _remove: Button
var _why_not: Label              # why Remove cannot be used
var _tools: HBoxContainer
var _question: HBoxContainer     # takes the place of the tools while it asks
var _question_text: Label
var _yes: Button
var _no: Button
var _form: VBoxContainer
var _form_title: Label
var _number: LineEdit
var _number_mark: Control
var _name: LineEdit
var _name_mark: Control
var _add: Button
var _form_cancel: Button
var _problem: Label
var _trunk: VBoxContainer        # the page for one port, in the form's place
var _trunk_title: Label
var _trunk_about: Label
var _trunk_part: VBoxContainer   # what there is once a port has been clicked
var _trunk_list: VBoxContainer
var _tagged: Dictionary = {}     # VLAN id -> its box "with a tag"
var _untagged: Dictionary = {}   # VLAN id -> its ring "without"
var _trunk_port: String = ""
var _trunk_apply: Button
var _trunk_cancel: Button
var _status: Label
var _saw_ring: bool = false      # the port last pointed at is part of a ring
var _pointers: Dictionary = {}   # "vlan", "ports", "trunk" -> the drawn arrow
var _wanted: String = ""
var _renaming: int = 0
var _asked: String = ""          # "add", "rename", "remove", "port" or "trunk", until it is answered
var _said: String = ""
var _last_port: String = ""
var _last_port_at: int = -DOUBLE_CLICK_MS


func _init() -> void:
	super()
	sheet_size = Vector2(1240, 860)
	set_title("Switch")
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(RING_NOTE_ID if _saw_ring else TRUNK_NOTE_ID if _chosen == TRUNK else NOTE_ID))
	# Esc first takes back what is half done. The Close control always closes.
	_close_button.pressed.disconnect(_cancel)
	_close_button.pressed.connect(close_sheet)

	_rule = make_text("")
	content.add_child(_rule)
	_front = SwitchFront.new()
	content.add_child(_front)
	for number: int in range(1, PORT_COUNT + 1):
		var face := PortFace.new(number)
		face.position = SwitchFront.place_of(number)
		face.pressed.connect(_on_port.bind(str(number)))
		for change: Signal in [face.mouse_entered, face.mouse_exited, face.focus_entered, face.focus_exited]:
			change.connect(_write_about)
		_front.add_child(face)
		_ports[str(number)] = face
	var strip := PanelContainer.new()
	strip.theme_type_variation = "Strip"
	content.add_child(strip)
	_about = _line("")
	strip.add_child(_about)
	# It keeps its room, so the ports do not move under the mouse when it comes and goes.
	_alone = _line("Problem")
	_alone.add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
	_alone.custom_minimum_size.y = 26.0
	content.add_child(_alone)

	_lower = HBoxContainer.new()
	_lower.add_theme_constant_override("separation", 40)
	content.add_child(_lower)
	_build_list()
	var side := MarginContainer.new()
	side.custom_minimum_size.x = 470.0
	_lower.add_child(side)
	_build_form(side)
	_build_trunk(side)
	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	content.add_child(_status)


## Open the sheet with the switch as the host knows it, or bring an open sheet up to date.
## `plugged` is what each cable leads to: {"1": "PC-1", "24": "Tallnet R8, LAN 1"}.
func show_switch(device: Dictionary, plugged: Dictionary) -> void:
	_state = device.duplicate(true)
	_plugged = plugged.duplicate()
	set_title(str(device.get("name", "Switch")))
	if not is_open:
		_chosen = 1
		_choose_next = 0
		_asked = ""
		_last_port = ""
		_trunk_port = ""
		_empty_form()
		_ask_about_removing(false)
		_say("", false)
	if _renaming > 0 and not _has(_renaming):
		_empty_form()
	_fill()
	_show_wanted()
	refit()
	open_sheet()


## The host's answer to the last thing the sheet asked for: {"ok", "code", "text", "field"}.
## `field` is "id" or "name" when that was wrong.
func show_result(reply: Dictionary) -> void:
	var ok: bool = bool(reply.get("ok", false))
	var text: String = str(reply.get("text", ""))
	var asked: String = _asked
	_asked = ""
	if ok:
		if asked in ["add", "rename"]:
			_empty_form()
			_fill()
		elif asked == "trunk":
			_turn_to_trunk("")
		_say(text if text != "" else _said, false)
	else:
		_choose_next = 0
		if asked in ["add", "rename"]:
			var field: String = str(reply.get("field", ""))
			_mark("number" if field in ["id", "vlan"] and _renaming == 0 else "name" if field == "name" else "", text)
		else:
			_say(text, true)
	refit()


## What the current step is about: "vlan" (a new one), "ports" (who is in which), "trunk", or "".
func set_wanted(field: String) -> void:
	_wanted = field if WANTED.has(field) else ""
	_show_wanted()


## Wrapped lines find their height a frame or two after they get their width.
func refit() -> void:
	super()
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
	if is_inside_tree():
		_layout()


# ---------------------------------------------------------------------------
# Building

func _build_list() -> void:
	var part := VBoxContainer.new()
	part.add_theme_constant_override("separation", 6)
	part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lower.add_child(part)
	part.add_child(_heading_with_arrow("To move ports: pick a VLAN here, then click the ports in the picture", "ports"))
	_scroll = _scroller(LIST_HEIGHT)
	_list = _scroll.get_child(0) as VBoxContainer
	part.add_child(_scroll)
	_trunk_row = VlanRow.new(TRUNK, "Trunk: one cable for several VLANs", [] as Array[int], "")
	_trunk_row.button_group = _group
	_trunk_row.pressed.connect(_on_row.bind(TRUNK))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_trunk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_arrow("trunk"))
	line.add_child(_trunk_row)
	part.add_child(line)

	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 10)
	part.add_child(_tools)
	_rename = make_button("Rename")
	_rename.pressed.connect(_on_rename)
	_tools.add_child(_rename)
	_remove = make_button("Remove")
	_remove.pressed.connect(_on_remove)
	_tools.add_child(_remove)
	_why_not = _line("Small")
	_tools.add_child(_why_not)
	_question = HBoxContainer.new()
	_question.add_theme_constant_override("separation", 10)
	_question.visible = false
	part.add_child(_question)
	_yes = make_button("Remove it")
	_yes.pressed.connect(_on_yes)
	_question.add_child(_yes)
	_no = make_button("Keep it")
	_no.pressed.connect(_on_no)
	_question.add_child(_no)
	_question_text = _line("Small")
	_question.add_child(_question_text)


func _build_form(side: Container) -> void:
	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 8)
	side.add_child(_form)
	var top: HBoxContainer = _heading_with_arrow("New VLAN", "vlan")
	_form_title = top.get_child(1) as Label
	_form.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_form.add_child(row)
	var number: Array = _field(row, "Number", 96.0)
	_number = number[0]
	_number_mark = number[1]
	_number.text_changed.connect(_only_digits)
	var called: Array = _field(row, "Name", 330.0)
	_name = called[0]
	_name_mark = called[1]
	_name.max_length = LONGEST_NAME
	_name.add_theme_font_override("font", Paper.ui_font())
	_form.add_child(make_text("Any free number from 2 to %d. The switch reads only the number, the name is for you." % HIGHEST_ID, "Small"))
	_problem = make_text("", "Problem")
	_problem.visible = false
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	_form.add_child(ends)
	_add = make_button("Add")
	_add.pressed.connect(func() -> void:
		if not is_double_click():
			_send())
	ends.add_child(_add)
	_form_cancel = make_button("Cancel")
	_form_cancel.pressed.connect(_cancel_form)
	ends.add_child(_form_cancel)
	# Under the buttons, so they stay where the mouse is when something is wrong.
	_form.add_child(_problem)
	_number.text_changed.connect(func(_text: String) -> void: _take_back(_number_mark))
	_name.text_changed.connect(func(_text: String) -> void: _take_back(_name_mark))


func _build_trunk(side: Container) -> void:
	_trunk = VBoxContainer.new()
	_trunk.add_theme_constant_override("separation", 6)
	_trunk.visible = false
	side.add_child(_trunk)
	_trunk_title = make_heading("")
	_trunk.add_child(_trunk_title)
	_trunk_about = make_text("", "Small")
	_trunk.add_child(_trunk_about)
	_trunk_part = VBoxContainer.new()
	_trunk_part.add_theme_constant_override("separation", 4)
	_trunk.add_child(_trunk_part)
	var heads := HBoxContainer.new()
	_trunk_part.add_child(heads)
	heads.add_child(_line("Small"))
	for text: String in ["with a tag", "without"]:
		var head: Label = _line("Small")
		head.text = text
		head.size_flags_horizontal = Control.SIZE_FILL
		head.custom_minimum_size.x = 104.0
		heads.add_child(head)
	var room := Control.new()
	room.custom_minimum_size.x = 12.0
	heads.add_child(room)
	var scroll: ScrollContainer = _scroller(121.0)
	_trunk_list = scroll.get_child(0) as VBoxContainer
	_trunk_part.add_child(scroll)
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 10)
	_trunk_part.add_child(ends)
	_trunk_apply = make_button("Apply", "tick")
	_trunk_apply.pressed.connect(_on_trunk_apply)
	ends.add_child(_trunk_apply)
	_trunk_cancel = make_button("Cancel")
	_trunk_cancel.pressed.connect(_on_trunk_cancel)
	ends.add_child(_trunk_cancel)


func _scroller(height: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = height
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return scroll


func _arrow(key: String) -> Control:
	var pointer: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	pointer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pointer.visible = false
	_pointers[key] = pointer
	return pointer


func _heading_with_arrow(text: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_arrow(key))
	row.add_child(make_heading(text))
	return row


## A field with its caption, and beside the caption the place for its cross.
func _field(row: HBoxContainer, caption: String, width: float) -> Array:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	row.add_child(cell)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	cell.add_child(top)
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = "Small"
	top.add_child(label)
	var mark: Control = Icon.new("cross", Paper.FAULT_RED, 18.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.visible = false
	top.add_child(mark)
	var edit := LineEdit.new()
	edit.keep_editing_on_text_submit = true
	edit.custom_minimum_size = Vector2(width, 36.0)
	edit.tooltip_text = caption
	edit.text_submitted.connect(func(_text: String) -> void: _send())
	cell.add_child(edit)
	return [edit, mark]


## One line that is cut short when it is too long, so nothing below it moves.
func _line(variation: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


# ---------------------------------------------------------------------------
# Showing what the switch has

func _fill() -> void:
	var managed: bool = _is_managed()
	_rule.text = "Ports with the same number on them can talk to each other. Others cannot." if managed \
			else "This switch has no settings. Every port on it can talk to every other."
	_lower.visible = managed
	if _choose_next > 0 and _has(_choose_next):
		_chosen = _choose_next
		_choose_next = 0
	if _chosen != TRUNK and not _has(_chosen):
		_chosen = 1
		_ask_about_removing(false)
	_give_patterns()
	_front.show_model(str(_state.get("model", "s24")))
	_front.queue_redraw()

	var alone: PackedStringArray = _alone_ports() if managed else PackedStringArray()
	for port: String in _ports:
		var face: PortFace = _ports[port]
		var ids: Array[int] = vlans_of(port)
		if not managed:
			ids.clear()
		var marks: Array[int] = []
		for id: int in ids:
			marks.append(int(_patterns.get(id, 0)))
		face.vlans = ids
		face.patterns = marks
		face.is_trunk = managed and _is_trunk(port)
		face.has_cable = _plugged.has(port)
		face.has_link = bool(_port_state(port).get("link", false))
		face.waits = bool(_port_state(port).get("waits", false))
		face.is_loud = bool(_port_state(port).get("storm", false))
		face.is_alone = alone.has(port)
		face.z_index = 1 if face.is_alone else 0
	# What is said of a ring needs more than one line. The room for it is there from the start, so that nothing moves under the mouse.
	var in_ring: bool = _ports.keys().any(func(port: String) -> bool: return _port_state(port).has("held") or _port_state(port).has("storm"))
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if in_ring else TextServer.AUTOWRAP_OFF
	_about.custom_minimum_size.y = _about.get_line_height() * RING_LINES if in_ring else 0
	_write_alone(alone)
	_fill_list()
	_trunk_row.set_pressed_no_signal(_chosen == TRUNK)
	_trunk_row.queue_redraw()
	_write_tools()
	_write_form()
	if _chosen == TRUNK:
		_fill_trunk()
	_light_ports()
	_write_about()


## The tape is bright on the ports that are in the VLAN that is picked, or on the one port
## that is being made a trunk.
func _light_ports() -> void:
	for port: String in _ports:
		var face: PortFace = _ports[port]
		face.in_hand = port == _trunk_port or (_chosen == TRUNK and _trunk_port == "" and face.is_trunk) if _chosen == TRUNK else face.vlans.has(_chosen)
		face.queue_redraw()


func _fill_list() -> void:
	# The rows are made anew. The list stays where it was, and so does the cursor.
	var at: int = _scroll.scroll_vertical
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held_id: int = (held as VlanRow).id if held is VlanRow and _list.is_ancestor_of(held) else 0
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	for raw: Variant in _vlans():
		var vlan: Dictionary = raw as Dictionary
		var id: int = int(vlan.get("id", 0))
		var row := VlanRow.new(id, str(vlan.get("name", "")), [int(_patterns.get(id, 0))] as Array[int], ports_in_words(id))
		row.button_group = _group
		row.set_pressed_no_signal(id == _chosen)
		row.pressed.connect(_on_row.bind(id))
		_list.add_child(row)
		_rows[id] = row
		if id == held_id:
			row.grab_focus()
	_stay_at.call_deferred(at)


## Put the list back where it was, but never with the VLAN that is picked out of sight.
func _stay_at(at: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_scroll.scroll_vertical = at
	if _rows.has(_chosen):
		_scroll.ensure_control_visible(_rows[_chosen] as Control)


func _write_tools() -> void:
	_rename.disabled = _chosen == TRUNK
	_remove.disabled = _chosen <= 1
	_why_not.text = "VLAN 1 is built in. It can't be removed." if _chosen == 1 else "Pick a VLAN to change it." if _chosen == TRUNK else ""
	_rename.tooltip_text = _why_not.text if _rename.disabled else ""
	_remove.tooltip_text = _why_not.text


func _write_alone(alone: PackedStringArray) -> void:
	var named := PackedStringArray()
	for port: String in alone.slice(0, 3):
		named.append("port %s (%s)" % [port, _plugged[port]])
	if alone.size() > 3:
		named.append("and %d more" % (alone.size() - 3))
	_alone.text = "" if alone.is_empty() else "Alone in its VLAN so far: %s. Nothing else is plugged in there." % named[0] if alone.size() == 1 \
			else "Each alone in its VLAN so far: %s." % ", ".join(named)


## The line under the switch follows the mouse, and when the mouse is elsewhere, the cursor.
func _write_about() -> void:
	var port: String = ""
	for key: String in _ports:
		var face: PortFace = _ports[key]
		if face.is_hovered():
			port = key
			break
		if face.has_focus():
			port = key
	if port == "":
		_about.text = "Point at a port to see what is plugged in."
		return
	_saw_ring = _port_state(port).has("held") or _port_state(port).has("storm")
	var text: String = "Port %s: %s." % [port, _plugged.get(port, "nothing plugged in")]
	if _is_managed():
		var id: int = vlan_of(port)
		if _is_trunk(port):
			text += " Trunk: %s with a tag, %d without." % [_numbers(_allowed(port)), id]
		elif id == 0:
			text += " In no VLAN. It has an address of its own%s." % ("" if str(_port_state(port).get("ip", "")) == "" else ", %s" % _port_state(port)["ip"])
		else:
			text += " %s." % called(id)
		var others := PackedStringArray()
		for other: String in _ports:
			if other != port and _plugged.has(other) and _share(port, other):
				others.append(str(_plugged[other]))
		var waits: String = _waits_for(port)
		if waits != "":
			text += " " + waits
		elif bool(_port_state(port).get("storm", false)):
			text += " Something goes round and round here, and nothing else gets through. Ping from a computer and press Why: it says which cable to pull."
		elif _plugged.has(port) and not others.is_empty():
			text += " Together with %s." % (", ".join(others) if others.size() < 4 else ", ".join(others.slice(0, 3)) + " and %d more" % (others.size() - 3))
	_about.text = text


## Why the switch has shut this port, or "". On a trunk it can be in some of its VLANs only.
func _waits_for(port: String) -> String:
	var held: Array = _port_state(port).get("held", []) as Array
	if held.is_empty():
		return ""
	var since: String = str(held[0]["since"])
	var ids: Array[int] = []
	for one: Dictionary in held:
		ids.append(int(one["vlan"]))
	if bool(_port_state(port).get("waits", false)):
		return "Its lamp is yellow: the switch has shut it, since port %s already leads to the same place. It opens by itself if that way is lost." % since
	return "The switch lets nothing in %s through here, since port %s already leads to the same place. It opens by itself if that way is lost." % [("VLAN %s" if ids.size() == 1 else "VLANs %s") % _numbers(ids), since]


func _show_wanted() -> void:
	for key: String in _pointers:
		(_pointers[key] as Control).visible = key == _wanted
	var held: Control = get_viewport().gui_get_focus_owner() if is_open and is_inside_tree() else null
	if held != null and is_ancestor_of(held) and held.is_visible_in_tree():
		_first_focus = held
	elif not _is_managed():
		_first_focus = null
	else:
		_first_focus = _number if _wanted == "vlan" and _form.visible and _number.editable else _rows.get(_chosen, _trunk_row) as Control


## A VLAN keeps its pattern for as long as it is there. VLAN 1 is the plain one.
func _give_patterns() -> void:
	var kept: Dictionary = {1: 0}
	for raw: Variant in _vlans():
		var id: int = int((raw as Dictionary).get("id", 0))
		if _patterns.has(id):
			kept[id] = _patterns[id]
	for raw: Variant in _vlans():
		var id: int = int((raw as Dictionary).get("id", 0))
		if kept.has(id):
			continue
		for pattern: int in range(1, MOST_VLANS):
			if not kept.values().has(pattern):
				kept[id] = pattern
				break
	_patterns = kept


func _is_managed() -> bool:
	return bool(_state.get("managed", false))


func _vlans() -> Array:
	return _state.get("vlans", []) as Array


func _has(id: int) -> bool:
	return _vlans().any(func(vlan: Dictionary) -> bool: return int(vlan.get("id", 0)) == id)


func name_of(id: int) -> String:
	for raw: Variant in _vlans():
		if int((raw as Dictionary).get("id", 0)) == id:
			return str((raw as Dictionary).get("name", ""))
	return ""


## "VLAN 10, Sales", or only "VLAN 1" when it has no name. `goes_on` when more of the sentence follows, which then takes a comma after the name.
func called(id: int, goes_on: bool = false) -> String:
	return "VLAN %d" % id if name_of(id) == "" else "VLAN %d, %s%s" % [id, name_of(id), "," if goes_on else ""]


func _port_state(port: String) -> Dictionary:
	return (_state.get("ports", {}) as Dictionary).get(port, {}) as Dictionary


func _is_trunk(port: String) -> bool:
	return str(_port_state(port).get("mode", "access")) == "trunk"


## The VLAN of an access port, or the one that a trunk carries without a tag.
func vlan_of(port: String) -> int:
	return int(_port_state(port).get("vlan", 1))


func _allowed(port: String) -> Array[int]:
	var ids: Array[int] = []
	if _is_trunk(port):
		for id: Variant in _port_state(port).get("allowed", []) as Array:
			if int(id) != vlan_of(port):
				ids.append(int(id))
	ids.sort()
	return ids


## Every VLAN on the port. The one without a tag comes first.
func vlans_of(port: String) -> Array[int]:
	var ids: Array[int] = [vlan_of(port)]
	ids.append_array(_allowed(port))
	return ids


func _share(port: String, other: String) -> bool:
	var there: Array[int] = vlans_of(other)
	return vlans_of(port).any(func(id: int) -> bool: return id > 0 and there.has(id))


## Ports with a cable that no other cable shares a VLAN with.
func _alone_ports() -> PackedStringArray:
	var alone := PackedStringArray()
	for port: String in _ports:
		if _plugged.has(port) and vlan_of(port) > 0 and not _plugged.keys().any(func(other: String) -> bool: return other != port and _share(port, other)):
			alone.append(port)
	return alone


func _numbers(ids: Array[int]) -> String:
	if ids.is_empty():
		return "none"
	return ", ".join(PackedStringArray(ids.map(func(id: int) -> String: return str(id))))


## "ports 1 to 6, 9, 12", or "no ports yet".
func ports_in_words(id: int, access_only: bool = false) -> String:
	var runs := PackedStringArray()
	var count: int = 0
	var first: int = 0
	var ports: int = SwitchFront.SMALL_PORTS if _front.is_small() else PORT_COUNT
	for number: int in range(1, ports + 2):
		var port: String = str(number)
		if number <= ports and vlans_of(port).has(id) and not (access_only and _is_trunk(port)):
			count += 1
			if first == 0:
				first = number
		elif first > 0:
			var last: int = number - 1
			runs.append(str(first) if last == first else "%d, %d" % [first, last] if last == first + 1 else "%d to %d" % [first, last])
			first = 0
	if count == 0:
		return "no ports yet"
	return ("port " if count == 1 else "ports ") + ", ".join(runs)


# ---------------------------------------------------------------------------
# What the player does

func _on_row(id: int) -> void:
	if id == _chosen:
		return
	_chosen = id
	_trunk_port = ""
	_ask_about_removing(false)
	if _renaming > 0:
		_empty_form()
	_say("", false)
	_fill()
	refit()


func _on_port(port: String) -> void:
	if not _is_managed():
		return
	# Many ports are clicked in a row, so only a second click on the same one is dropped.
	var now: int = Time.get_ticks_msec()
	var again: bool = port == _last_port and now - _last_port_at < DOUBLE_CLICK_MS
	_last_port = port
	_last_port_at = now
	if again:
		return
	if _chosen == TRUNK:
		if port != _trunk_port:
			_turn_to_trunk(port)
			_say("", false)
		return
	if vlan_of(port) == _chosen and not _is_trunk(port):
		_say("Port %s is in VLAN %d already. Pick another VLAN to move it." % [port, _chosen], false)
		return
	_asked = "port"
	_said = "Port %s is in %s." % [port, called(_chosen)]
	if _is_trunk(port):
		_said = "Port %s is no longer a trunk. It is in %s and nothing else." % [port, called(_chosen, true)]
	elif vlan_of(port) == 0:
		_said = "Port %s has no address of its own any more. It is in %s." % [port, called(_chosen)]
	_say("", false)
	port_vlan_requested.emit(port, "access", _chosen, [])


func _on_rename() -> void:
	if is_double_click():
		return
	_clear_marks()
	_renaming = _chosen
	_number.text = str(_chosen)
	_name.text = name_of(_chosen)
	_write_form()
	_say("", false)
	if _name.is_visible_in_tree():
		_name.grab_focus()
		_name.select_all()
	refit()


func _on_remove() -> void:
	if is_double_click():
		return
	if _renaming > 0:
		_empty_form()
	var words: String = ports_in_words(_chosen, true)
	var on_trunk: bool = _ports.keys().any(func(port: String) -> bool: return _is_trunk(port) and vlans_of(port).has(_chosen))
	if words == "no ports yet" and not on_trunk:
		_send_remove()
		return
	_question_text.text = "It comes off the trunk." if words == "no ports yet" \
			else "Its %s go%s to VLAN 1." % [words, "es" if words.begins_with("port ") else ""]
	_question_text.tooltip_text = _question_text.text
	_ask_about_removing(true)
	_say("", false)
	if _no.is_visible_in_tree():
		_no.grab_focus()


func _on_yes() -> void:
	if is_double_click():
		return
	_ask_about_removing(false)
	_send_remove()


func _on_no() -> void:
	_ask_about_removing(false)
	_say("VLAN %d stays." % _chosen, false)
	if _remove.is_visible_in_tree():
		_remove.grab_focus()


func _send_remove() -> void:
	_asked = "remove"
	_said = "%s is gone." % called(_chosen, true)
	vlan_remove_requested.emit(_chosen)


func _ask_about_removing(asking: bool) -> void:
	_question.visible = asking
	_tools.visible = not asking


# One port with several VLANs

func _turn_to_trunk(port: String) -> void:
	_trunk_port = port
	_tagged.clear()
	_fill_trunk()
	_light_ports()
	if port != "" and not _tagged.is_empty() and _trunk_list.is_visible_in_tree():
		for id: int in _tagged:
			if not (_tagged[id] as CheckBox).disabled:
				(_tagged[id] as CheckBox).grab_focus()
				break
	refit()


func _fill_trunk() -> void:
	_trunk_part.visible = _trunk_port != ""
	_trunk_title.text = "Now click a port" if _trunk_port == "" else "Port %s carries" % _trunk_port
	_trunk_about.text = "A trunk is for a cable that has to carry more than one VLAN, to a router, a server or another switch. " \
			+ "All traffic gets a tag with its VLAN's number, and the other end has to read the tags." if _trunk_port == "" \
			else "The other end must know the same tags. What comes in without a tag goes to the VLAN marked \"without\"."
	if _trunk_port == "":
		return
	# What has been ticked stays when the switch changes behind it.
	var native: int = vlan_of(_trunk_port)
	var tagged: Array[int] = _allowed(_trunk_port)
	if not _tagged.is_empty():
		native = _picked_native()
		tagged = _ticked()
	if not _has(native):
		native = 1
	for child: Node in _trunk_list.get_children():
		_trunk_list.remove_child(child)
		child.queue_free()
	_tagged.clear()
	_untagged.clear()
	var group := ButtonGroup.new()
	for raw: Variant in _vlans():
		var id: int = int((raw as Dictionary).get("id", 0))
		var row := HBoxContainer.new()
		_trunk_list.add_child(row)
		var called: Label = _line("Small")
		called.text = called(id).trim_prefix("VLAN ")
		row.add_child(called)
		var tag := CheckBox.new()
		tag.custom_minimum_size.x = 104.0
		tag.set_pressed_no_signal(tagged.has(id) and id != native)
		row.add_child(tag)
		_tagged[id] = tag
		var bare := CheckBox.new()
		bare.custom_minimum_size.x = 104.0
		bare.button_group = group
		bare.set_pressed_no_signal(id == native)
		bare.tooltip_text = "VLAN %d goes without a tag on this port" % id
		bare.toggled.connect(func(_on: bool) -> void: _follow_native())
		row.add_child(bare)
		_untagged[id] = bare
	_follow_native()


## The VLAN that goes without a tag cannot go with one too.
func _follow_native() -> void:
	var native: int = _picked_native()
	for id: int in _tagged:
		var tag: CheckBox = _tagged[id]
		tag.disabled = id == native
		if tag.disabled:
			tag.set_pressed_no_signal(false)
		tag.tooltip_text = "VLAN %d already goes without a tag" % id if tag.disabled else "VLAN %d goes with its tag" % id


func _picked_native() -> int:
	for id: int in _untagged:
		if (_untagged[id] as CheckBox).button_pressed:
			return id
	return 1


func _ticked() -> Array[int]:
	var ids: Array[int] = []
	for id: int in _tagged:
		if (_tagged[id] as CheckBox).button_pressed:
			ids.append(id)
	ids.sort()
	return ids


func _on_trunk_apply() -> void:
	if is_double_click():
		return
	var native: int = _picked_native()
	var tagged: Array[int] = _ticked()
	if _is_trunk(_trunk_port) and native == vlan_of(_trunk_port) and tagged == _allowed(_trunk_port):
		_say("Nothing changed.", false)
		return
	_asked = "trunk"
	_said = "Port %s is a trunk: %s with a tag, %d without." % [_trunk_port, _numbers(tagged), native]
	_say("", false)
	var allowed: Array = []
	allowed.assign(tagged)
	port_vlan_requested.emit(_trunk_port, "trunk", native, allowed)


func _on_trunk_cancel() -> void:
	var port: String = _trunk_port
	_turn_to_trunk("")
	_say("Port %s is as it was." % port, false)
	if _trunk_row.is_visible_in_tree():
		_trunk_row.grab_focus()


# A new VLAN, or another name for one

func _send() -> void:
	_clear_marks()
	var called: String = _name.text.strip_edges()
	if _renaming > 0:
		if called == name_of(_renaming):
			_cancel_form()
			return
	else:
		if _is_full():
			_write_form()
			return
		var id: int = int(_number.text)
		if _number.text == "":
			_mark("number", "It needs a number, from 2 to %d." % HIGHEST_ID)
			return
		if _has(id):
			_mark("number", "There is already a VLAN %d%s." % [id, ": " + name_of(id) if name_of(id) != "" else ""])
			return
		if id < 2 or id > HIGHEST_ID:
			_mark("number", "The number has to be from 2 to %d." % HIGHEST_ID)
			return
	if called == "":
		_mark("name", "Give it a name, so you know next month what it was for.")
		return
	_say("", false)
	if _renaming > 0:
		_asked = "rename"
		_said = "VLAN %d is called %s." % [_renaming, called]
		vlan_set_requested.emit(_renaming, called)
	else:
		var added: int = int(_number.text)
		_asked = "add"
		_said = "VLAN %d is added, with the name %s. There are no ports in it yet." % [added, called]
		_choose_next = added
		vlan_set_requested.emit(added, called)
	refit()


func _is_full() -> bool:
	return _vlans().size() >= MOST_VLANS


func _write_form() -> void:
	_form.visible = _chosen != TRUNK
	_trunk.visible = _chosen == TRUNK
	var full: bool = _is_full() and _renaming == 0
	_form_title.text = "Rename VLAN %d" % _renaming if _renaming > 0 else "New VLAN"
	_number.editable = _renaming == 0 and not full
	_name.editable = not full
	_add.text = "Save" if _renaming > 0 else "Add"
	_add.disabled = full
	_form_cancel.visible = _renaming > 0
	if full:
		_problem.theme_type_variation = "Label"
		_problem.text = "The switch holds %d VLANs. Remove one to make room." % MOST_VLANS
		_problem.visible = true
	elif _problem.theme_type_variation == &"Label":
		_clear_marks()


func _empty_form() -> void:
	_renaming = 0
	_number.text = ""
	_name.text = ""
	_clear_marks()
	_write_form()


func _cancel_form() -> void:
	_empty_form()
	_say("Nothing changed.", false)
	if _rename.is_visible_in_tree():
		_rename.grab_focus()
	refit()


func _cancel() -> void:
	if _question.visible:
		_on_no()
	elif _renaming > 0:
		_cancel_form()
	elif _trunk_port != "":
		_on_trunk_cancel()
	else:
		close_sheet()


func _mark(field: String, text: String) -> void:
	_number_mark.visible = field == "number"
	_name_mark.visible = field == "name"
	var edit: LineEdit = _number if field == "number" else _name if field == "name" else null
	if edit != null:
		edit.add_theme_color_override("font_color", Paper.FAULT_RED)
		if is_open and edit.is_visible_in_tree():
			edit.grab_focus()
	_problem.theme_type_variation = "Problem"
	_problem.text = text
	_problem.visible = text != ""
	_problem.modulate.a = 1.0
	_say("Not set. Look for the cross." if edit != null else "Not set.", true)
	refit()


func _clear_marks() -> void:
	_number_mark.visible = false
	_name_mark.visible = false
	_number.remove_theme_color_override("font_color")
	_name.remove_theme_color_override("font_color")
	_problem.theme_type_variation = "Problem"
	_problem.text = ""
	_problem.visible = false
	_problem.modulate.a = 1.0


## What was wrong with a field is taken off the page when something else is typed in it. The sentence
## keeps its room until the next answer, so nothing moves.
func _take_back(mark: Control) -> void:
	if not mark.visible:
		return
	mark.visible = false
	_number.remove_theme_color_override("font_color")
	_name.remove_theme_color_override("font_color")
	_problem.modulate.a = 0.0
	_say("", false)


func _only_digits(text: String) -> void:
	var kept: String = ""
	var caret: int = 0
	for i: int in text.length():
		if text[i] >= "0" and text[i] <= "9" and kept.length() < 4:
			kept += text[i]
			if i < _number.caret_column:
				caret += 1
	if kept != text:
		_number.text = kept
		_number.caret_column = caret


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


# ---------------------------------------------------------------------------
# Drawing

## The marks that tell VLANs apart besides their numbers, drawn with a pen on tape. Seven
## kinds, then the same seven on black, then the same with one half filled in.
static func draw_pattern(on: CanvasItem, area: Rect2, pattern: int) -> void:
	var ink: Color = Paper.MARKER_BLACK
	if pattern >= 22:
		on.draw_rect(area if pattern == 22 else Rect2(area.position, Vector2(area.size.x * 0.5, area.size.y)), ink, true)
		return
	if pattern >= 15:
		on.draw_rect(Rect2(area.position, Vector2(roundf(area.size.x * 0.5), area.size.y)), ink, true)
		area = area.grow_individual(-roundf(area.size.x * 0.5) - 3.0, 0.0, 0.0, 0.0)
	elif pattern >= 8:
		on.draw_rect(area.grow(1.0), ink, true)
		area = area.grow_individual(-2.0, 0.0, -2.0, 0.0)
		ink = Paper.PAPER_LIGHT
	var left: float = area.position.x
	var top: float = area.position.y
	var right: float = area.end.x
	var bottom: float = area.end.y
	var tall: float = area.size.y
	var x: float = left
	match (pattern - 1) % 7 + 1 if pattern > 0 else 0:
		1, 4:
			var leans: bool = (pattern - 1) % 7 == 0
			while x + tall <= right + 0.5:
				on.draw_line(Vector2(x, bottom if leans else top), Vector2(x + tall, top if leans else bottom), ink, 2.0, true)
				x += 7.0
		2:
			x += 4.0
			while x <= right - 2.0:
				on.draw_circle(Vector2(x, area.get_center().y), 2.6, ink, true, -1.0, true)
				x += 9.0
		3:
			x += 2.0
			while x <= right - 1.0:
				on.draw_line(Vector2(x, top), Vector2(x, bottom), ink, 3.0)
				x += 8.0
		5:
			while x + tall <= right + 0.5:
				on.draw_line(Vector2(x, bottom), Vector2(x + tall, top), ink, 1.8, true)
				on.draw_line(Vector2(x, top), Vector2(x + tall, bottom), ink, 1.8, true)
				x += tall + 4.0
		6:
			on.draw_line(Vector2(left, top + 2.0), Vector2(right, top + 2.0), ink, 2.0)
			on.draw_line(Vector2(left, bottom - 2.0), Vector2(right, bottom - 2.0), ink, 2.0)
		7:
			var wave := PackedVector2Array()
			while x <= right:
				wave.append(Vector2(x, top + 1.0 if wave.size() % 2 == 0 else bottom - 1.0))
				x += 6.0
			if wave.size() > 1:
				on.draw_polyline(wave, ink, 2.0, true)


## A strip of tape with a VLAN's number and, on the side of the socket, its pattern. A trunk
## has a second line round it and its numbers in two rows, and how many more there are. No
## two strips are torn off the same way: `torn` picks how.
static func draw_tape(on: CanvasItem, area: Rect2, ids: Array[int], patterns: Array[int], light: bool, number_first: bool, trunk: bool, torn: int) -> void:
	var ink: Color = Paper.MARKER_BLACK
	var hand := RandomNumberGenerator.new()
	hand.seed = 40 + torn
	# Straight along the roll, torn at both ends, and not put on quite level.
	var lean: float = hand.randf_range(-1.0, 1.0)
	var strip := PackedVector2Array()
	for i: int in 4:
		var far: float = float(i) / 3.0
		strip.append(Vector2(area.end.x + hand.randf_range(-1.8, 0.8), lerpf(area.position.y, area.end.y, far) + lean))
	for i: int in 4:
		var far: float = float(i) / 3.0
		strip.append(Vector2(area.position.x + hand.randf_range(-0.8, 1.8), lerpf(area.end.y, area.position.y, far) - lean))
	on.draw_colored_polygon(strip, Paper.PAPER_LIGHT if light else Paper.TAPE)
	strip.append(strip[0])
	on.draw_polyline(strip, ink, 1.0, true)
	var font: Font = Paper.ui_font()
	if trunk:
		on.draw_rect(area.grow(-3.5), ink, false, 1.0)
		var rows: PackedStringArray = _trunk_rows(font, ids, area.size.x - 10.0)
		for i: int in rows.size():
			var top: float = area.position.y + (16.0 if rows.size() == 2 else 24.0) + 14.0 * float(i)
			on.draw_string(font, Vector2(roundf(area.get_center().x - _wide(font, rows[i], 13) * 0.5), top), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
		return
	if ids.is_empty():
		return
	var text: String = str(ids[0]) if ids[0] > 0 else "IP"
	var line: float = area.position.y + (18.0 if number_first else area.size.y - 5.0)
	if patterns[0] == 0:
		line = area.position.y + 26.0
	on.draw_string(font, Vector2(roundf(area.get_center().x - _wide(font, text, 18) * 0.5), line), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	draw_pattern(on, Rect2(area.position.x + 6.0, area.end.y - 14.0 if number_first else area.position.y + 5.0, area.size.x - 12.0, 8.0), patterns[0])


## The numbers on a trunk in one or two rows: "1,10" and "30", or "1,10" and "+3".
static func _trunk_rows(font: Font, ids: Array[int], most: float) -> PackedStringArray:
	if ids.is_empty():
		return PackedStringArray(["trunk"])
	var rows := PackedStringArray([str(ids[0])])
	for i: int in range(1, ids.size()):
		var longer: String = rows[-1] + "," + str(ids[i])
		if _wide(font, longer, 13) <= most:
			rows[-1] = longer
		elif rows.size() == 1:
			rows.append(str(ids[i]))
		else:
			# Too many. The second row says how many the first has no room for.
			rows[1] = "+%d" % (ids.size() - rows[0].split(",").size())
			break
	return rows


static func _wide(font: Font, text: String, side: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, side).x


## The front of the switch: ears, screws, the maker's name and the vent. The ports are its
## children, in two blocks of six columns, odd numbers on top.
class SwitchFront:
	extends Control

	const Colours := preload("res://ui/paper_theme.gd")
	const STEEL := Color("2e2d2f")
	const EAR := Color("3a393b")
	const GROOVE := Color("161517")
	const PRINT := Color("d9d5ca")
	const EAR_WIDE := 30.0
	const PORTS_AT := Vector2(188.0, 12.0)
	const PORT_SIZE := Vector2(64.0, 112.0)
	const BLOCK_GAP := 26.0
	const SMALL_PORTS := 8

	var model: String = "S24"

	func _init() -> void:
		custom_minimum_size = Vector2(1176.0, 248.0)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func is_small() -> bool:
		return model == "S8V"

	## The small one has eight ports in one row, and no ears for a rack.
	func show_model(id: String) -> void:
		model = {"s24v": "S24V", "s8v": "S8V", "m24": "M24"}.get(id, "S24")
		custom_minimum_size = Vector2(PORTS_AT.x + PORT_SIZE.x * float(SMALL_PORTS) + 40.0, 146.0) if is_small() else Vector2(1176.0, 248.0)
		for child: Node in get_children():
			var face := child as PortFace
			face.visible = not is_small() or face.number <= SMALL_PORTS
			face.in_one_row = is_small()
			face.position = PORTS_AT + Vector2(float(face.number - 1) * PORT_SIZE.x, 8.0) if is_small() else place_of(face.number)

	static func place_of(number: int) -> Vector2:
		@warning_ignore("integer_division")
		var column: int = (number - 1) / 2
		var row: int = (number - 1) % 2
		return PORTS_AT + Vector2(float(column) * PORT_SIZE.x + (BLOCK_GAP if column >= 6 else 0.0), float(row) * PORT_SIZE.y)

	func _draw() -> void:
		var font: Font = Colours.ui_font()
		if is_small():
			_draw_small(font)
			return
		draw_rect(Rect2(Vector2.ZERO, size), EAR, true)
		draw_rect(Rect2(EAR_WIDE, 0, size.x - EAR_WIDE * 2.0, size.y), STEEL, true)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Colours.MARKER_BLACK, false, 1.0)
		for x: float in [EAR_WIDE, size.x - EAR_WIDE]:
			draw_line(Vector2(x, 0), Vector2(x, size.y), GROOVE, 2.0)
		# The holes for a rack. It has never sat in one.
		for x: float in [EAR_WIDE * 0.5, size.x - EAR_WIDE * 0.5]:
			for y: float in [36.0, size.y - 36.0]:
				draw_circle(Vector2(x, y), 8.0, GROOVE, true, -1.0, true)
		draw_string(font, Vector2(50, 64), "tallnet", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PRINT)
		draw_string(font, Vector2(52, 94), model, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PRINT)
		draw_string(font, Vector2(112, 94), "10/100", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PRINT)
		draw_rect(Rect2(52, 190, 14, 8), Colours.LINK_GREEN, true)
		draw_string(font, Vector2(74, 200), "PWR", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PRINT)
		var side: float = PORTS_AT.x + PORT_SIZE.x * 12.0 + BLOCK_GAP + 22.0
		var end: float = size.x - EAR_WIDE - 16.0
		if model != "S24":
			# The socket for the cable that came in the box and stays there.
			draw_rect(Rect2(side, 44, 46, 38), GROOVE, true)
			draw_rect(Rect2(side + 14, 36, 18, 9), GROOVE, true)
			draw_rect(Rect2(side, 44, 46, 38), Color("7fa3b5"), false, 2.0)
			draw_string(font, Vector2(side - 2, 102), "CONSOLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PRINT)
		var y: float = 130.0 if model != "S24" else 40.0
		while y < size.y - 34.0:
			draw_rect(Rect2(side, y, end - side, 5), GROOVE, true)
			y += 14.0

	func _draw_small(font: Font) -> void:
		draw_rect(Rect2(Vector2.ZERO, size), STEEL, true)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Colours.MARKER_BLACK, false, 1.0)
		draw_line(Vector2(0, 10), Vector2(size.x, 10), GROOVE, 2.0)
		draw_string(font, Vector2(30, 56), "tallnet", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PRINT)
		draw_string(font, Vector2(32, 84), model, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PRINT)
		draw_string(font, Vector2(82, 84), "10/100", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PRINT)
		draw_rect(Rect2(32, 110, 14, 8), Colours.LINK_GREEN, true)
		draw_string(font, Vector2(54, 120), "PWR", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PRINT)


## One port with the number printed on the steel, its tape and its socket. The upper row
## has the tape above the socket, the lower row below it.
class PortFace:
	extends Button

	const Colours := preload("res://ui/paper_theme.gd")
	const STEEL_EDGE := Color("77747a")
	const HOLE := Color("111012")
	const GOLD := Color("b79a55")
	const PLUG := Color("c9ccc9")
	const CABLE := Color("6f7780")

	var number: int
	var vlans: Array[int] = []       # empty for no tape
	var patterns: Array[int] = []
	var is_trunk: bool = false
	var in_hand: bool = false        # it is in the VLAN that is picked
	var has_cable: bool = false
	var has_link: bool = false
	var waits: bool = false          # the switch has shut it, since another one leads to the same place
	var is_loud: bool = false        # something goes round and round on it
	var is_alone: bool = false
	var in_one_row: bool = false     # on a small switch

	func _init(port_number: int) -> void:
		number = port_number
		name = "Port_%02d" % port_number
		size = SwitchFront.PORT_SIZE
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
			change.connect(queue_redraw)

	func is_upper() -> bool:
		return in_one_row or number % 2 == 1

	func tape_area() -> Rect2:
		return Rect2(3.0, 19.0, 58.0, 38.0) if is_upper() else Rect2(3.0, 55.0, 58.0, 38.0)

	func _draw() -> void:
		var font: Font = Colours.ui_font()
		var text: String = str(number)
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(roundf(32.0 - wide * 0.5), 14.0 if is_upper() else 109.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SwitchFront.PRINT)
		_draw_socket(Rect2(9.0, 66.0, 46.0, 40.0) if is_upper() else Rect2(9.0, 6.0, 46.0, 40.0))
		if not vlans.is_empty():
			SwitchSheet.draw_tape(self, tape_area(), vlans, patterns, in_hand, is_upper(), is_trunk, number)
		if is_hovered() or has_focus():
			draw_rect(Rect2(1.0, 1.0, 62.0, 110.0), Colours.PAPER, false, 4.0 if is_pressed() else 2.0)
		if is_alone:
			_draw_ring()

	func _draw_socket(hole: Rect2) -> void:
		# The tab goes up in the upper row and down in the lower one.
		var up: bool = is_upper()
		var tab := Rect2(hole.position.x + 14.0, hole.position.y - 5.0 if up else hole.end.y - 1.0, 18.0, 6.0)
		draw_rect(hole.grow(1.0), STEEL_EDGE, false, 1.0)
		draw_rect(hole, HOLE, true)
		draw_rect(tab, HOLE, true)
		if not has_cable:
			for pin: int in 8:
				draw_rect(Rect2(hole.position.x + 8.0 + float(pin) * 4.0, hole.end.y - 9.0 if up else hole.position.y + 2.0, 2.0, 7.0), GOLD, true)
		else:
			draw_rect(hole.grow(-4.0), PLUG, true)
			draw_rect(tab.grow_individual(-3.0, 0.0, -3.0, 3.0) if up else tab.grow_individual(-3.0, 3.0, -3.0, 0.0), PLUG, true)
			draw_circle(hole.get_center(), 11.0, CABLE, true, -1.0, true)
			draw_arc(hole.get_center(), 11.0, 0.0, TAU, 24, HOLE, 1.5, true)
		draw_rect(Rect2(hole.position.x + 1.0, tab.position.y + (0.0 if up else 2.0), 9.0, 4.0), (Colours.ACTIVITY_AMBER if waits else Colours.LINK_GREEN) if has_link else HOLE, true)
		if is_loud:
			draw_rect(Rect2(hole.end.x - 10.0, tab.position.y + (0.0 if up else 2.0), 9.0, 4.0), Colours.ACTIVITY_AMBER, true)

	## Gone round once and a bit, as when something is circled in a hurry.
	func _draw_ring() -> void:
		var ring := PackedVector2Array()
		var middle: Vector2 = tape_area().get_center()
		for i: int in 40:
			var part: float = float(i) / 39.0
			var turn: float = -2.0 + float(number) * 0.4 + TAU * 1.12 * part
			ring.append(middle + Vector2(cos(turn) * (34.0 + 4.0 * part), sin(turn + 0.05) * (25.0 + 2.5 * part)))
		draw_polyline(ring, Colours.FAULT_RED, 3.5, true)


## One VLAN in the list: a ring to choose it by, its tape, its name and its ports. The trunk
## has the same line, with the word on its tape.
class VlanRow:
	extends Button

	const Colours := preload("res://ui/paper_theme.gd")

	var id: int
	var patterns: Array[int]

	func _init(vlan_id: int, called: String, marks: Array[int], ports: String) -> void:
		id = vlan_id
		patterns = marks
		toggle_mode = true
		text = called
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		clip_text = true
		custom_minimum_size.y = 46.0
		for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			var box: StyleBoxFlat = Colours.flat(Colours.PAPER_LIGHT, Colours.PENCIL, Vector4i(0, 0, 0, 1), 0.0, 4.0, state in ["hover", "pressed", "hover_pressed"])
			box.content_margin_left = 110.0
			box.content_margin_right = 250.0 if ports != "" else 4.0
			add_theme_stylebox_override(state, box)
		if ports == "":
			return
		var words := Label.new()
		words.text = ports
		words.theme_type_variation = "Small"
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.anchor_left = 1.0
		words.offset_left = -244.0
		words.offset_right = -6.0
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(words)
		words.ready.connect(_make_room_for.bind(words))

	## The row is as high as its ports need. Nothing in it is cut off.
	func _make_room_for(words: Label) -> void:
		var px: int = words.get_theme_font_size("font_size")
		var font: Font = words.get_theme_font("font")
		var rows: float = roundf(font.get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, 234.0, px).y / font.get_height(px))
		custom_minimum_size.y = maxf(46.0, rows * (font.get_height(px) + float(words.get_theme_constant("line_spacing"))) + 8.0)

	func _draw() -> void:
		var ring: Texture2D = get_theme_icon("radio_checked" if button_pressed else "radio_unchecked", "CheckBox")
		draw_texture(ring, Vector2(6.0, 12.0))
		var ids: Array[int] = [id]
		if id == TRUNK:
			ids.clear()
		SwitchSheet.draw_tape(self, Rect2(38.0, 4.0, 58.0, 38.0), ids, patterns, button_pressed, true, id == TRUNK, id + 3)
