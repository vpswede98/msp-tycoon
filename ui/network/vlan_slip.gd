class_name VlanSlip
extends Slip
## The addresses of a switch. An ordinary one has a single one, so that somebody can reach the switch itself. One that routes has one for each VLAN it
## passes things on from, ports with an address of their own, and routes to what is further away.

const OWN_FIELDS: PackedStringArray = ["where", "ip", "mask", "gateway"]
const NET_FIELDS: PackedStringArray = ["where", "ip", "mask", "first", "last"]
const ROUTE_FIELDS: PackedStringArray = ["to", "mask", "via", "distance"]

signal note_wanted(id: String)

## What the form is about.
enum Form { NONE, OWN, VLAN, PORT, ROUTE }

var device_id: String = ""
var act: Callable                      ## takes a command, and returns what the host says to it
var _words: Dictionary
var _device: Dictionary = {}
var _line: Label
var _rows: VBoxContainer
var _new_vlan: Button
var _new_port: Button
var _routes_line: Label
var _routes: VBoxContainer
var _new_route: Button
var _form: VBoxContainer
var _form_title: Label
var _grid: GridContainer
var _fields: Dictionary = {}           ## key -> LineEdit
var _leave: Button
var _away: Button
var _is: Form = Form.NONE
var _changes: int = 0                  ## the number of what is being changed, 0 for a new one
var _problem: Label


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words["own"]
	name = "Vlans"
	visible = false
	custom_minimum_size.x = 540.0
	_line = Slip.words("", "Small")
	body.add_child(_line)
	_rows = _box("Addresses")
	_new_vlan = _starts("new_vlan", "NewVlan", Form.VLAN)
	_new_port = _starts("new_port", "NewPort", Form.PORT)
	_routes_line = Slip.words(str(_words["routes_line"]), "Small")
	body.add_child(_routes_line)
	_routes = _box("Routes")
	_new_route = _starts("new_route", "NewRoute", Form.ROUTE)
	_build_form()
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	var how: Button = Slip.button(str(_words["how"]), "note")
	how.name = "How"
	how.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	how.pressed.connect(func() -> void: note_wanted.emit("routing_switch" if _is_core() else "switch_address"))
	body.add_child(how)


func _box(called: String) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.name = called
	made.add_theme_constant_override("separation", 2)
	body.add_child(made)
	return made


func _starts(words_key: String, called: String, form: Form) -> Button:
	var made: Button = Slip.button(str(_words[words_key]), "pen")
	made.name = called
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	made.pressed.connect(func() -> void: _open_form(form, 0, {}))
	body.add_child(made)
	return made


func _build_form() -> void:
	_form = _box("Form")
	_form_title = Slip.words("")
	_form.add_child(_form_title)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 6)
	_form.add_child(_grid)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_form.add_child(row)
	var keep_it: Button = Slip.button("Keep", "tick")
	keep_it.name = "KeepAddress"
	keep_it.pressed.connect(_keep)
	row.add_child(keep_it)
	_leave = Slip.button(str(_words["leave"]))
	_leave.name = "LeaveAddress"
	_leave.pressed.connect(_close_form)
	row.add_child(_leave)
	_away = Slip.button(str(_words["away"]), "cross")
	_away.name = "TakeAway"
	_away.pressed.connect(func() -> void: _send(LabVlanIpCommand.new(device_id, 1, {})))
	row.add_child(_away)


## `device` is what the state says of it.
func show_device(id: String, device: Dictionary) -> void:
	device_id = id
	set_title(str(_words["title"]).format({"name": device["name"]}))
	_is = Form.NONE
	show_problem("")
	visible = true
	_fill(device)
	(_new_vlan if _is_core() else _fields["where"] as Control).grab_focus.call_deferred()


## The sheet has changed while this lies here.
func follow(device: Dictionary) -> void:
	if visible and device != _device:
		_fill(device)


func _is_core() -> bool:
	return bool(_device.get("core", false))


func _fill(device: Dictionary) -> void:
	var was: Dictionary = _device.get("own", {}) as Dictionary
	_device = device
	_line.text = str(_words["line_core" if _is_core() else "line_own"])
	for one: Control in [_rows, _new_vlan, _new_port, _routes_line, _routes, _new_route]:
		one.visible = _is_core()
	if not _is_core():
		if _is != Form.OWN or was != (device["own"] as Dictionary):
			_open_form(Form.OWN, 0, device["own"] as Dictionary)
		_away.visible = not (device["own"] as Dictionary).is_empty()
		_fit.call_deferred()
		return
	_fill_addresses()
	_fill_routes()
	_show_form()


func _empty(box: Container) -> void:
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()


## One line of the list, with a pen and a cross after it.
func _row(box: VBoxContainer, called: String, text: String, change: Callable, remove: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = called
	box.add_child(row)
	row.add_child(Slip.words(text))
	var pen: Button = Slip.button("", "pen")
	pen.name = "Change"
	pen.tooltip_text = str(_words["change"])
	pen.pressed.connect(change)
	row.add_child(pen)
	var cross: Button = Slip.button("", "cross")
	cross.name = "Remove"
	cross.tooltip_text = str(_words["remove"])
	cross.pressed.connect(remove)
	row.add_child(cross)


func _fill_addresses() -> void:
	_empty(_rows)
	for net: Dictionary in _device["nets"]:
		var id: int = int(net["id"])
		var is_port: bool = id > LabVlanIp.ALONE
		if str(net["ip"]) == "" and not is_port:
			continue
		var values: Dictionary = {"where": where_text(net), "address": SheetCanvas.with_length(net) if str(net["ip"]) != "" else str(_words["no_address"]),
				"first": net["dhcp"]["first"], "last": net["dhcp"]["last"]}
		var text: String = str(_words["row_gives" if bool(net["dhcp"]["on"]) else "row"]).format(values)
		if str(net["ip"]) != "" and not bool(net["up"]):
			text += " " + str(_words["dark_port" if is_port else "dark" if _knows(id) else "no_vlan"])
		_row(_rows, "Net%d" % id, text, _open_form.bind(Form.PORT if is_port else Form.VLAN, id, _of_net(net)), func() -> void:
			_close_form()
			_send(LabVlanIpCommand.new(device_id, id, {})))
	if _rows.get_child_count() == 0:
		_rows.add_child(Slip.words(str(_words["none"])))


## "VLAN 20, Sales" or "Port 24".
func where_text(net: Dictionary) -> String:
	if int(net["id"]) > LabVlanIp.ALONE:
		return str(_words["port"]).format({"number": int(net["id"]) - LabVlanIp.ALONE})
	for vlan: Dictionary in _device["vlans"]:
		if int(vlan["id"]) == int(net["id"]) and str(vlan["name"]) != "":
			return "VLAN %d, %s" % [int(net["id"]), vlan["name"]]
	return "VLAN %d" % int(net["id"])


func _knows(id: int) -> bool:
	return (_device["vlans"] as Array).any(func(vlan: Dictionary) -> bool: return int(vlan["id"]) == id)


static func _of_net(net: Dictionary) -> Dictionary:
	var id: int = int(net["id"])
	return {"where": str(id - LabVlanIp.ALONE if id > LabVlanIp.ALONE else id), "ip": net["ip"], "mask": net["mask"], "first": net["dhcp"]["first"], "last": net["dhcp"]["last"]}


func _fill_routes() -> void:
	_empty(_routes)
	for route: Dictionary in _device["routes"]:
		var id: int = int(route["id"])
		var to: String = str(_words["everything"]) if str(route["mask"]) == "0.0.0.0" else Ip.range_text(Ip.parse(str(route["to"])), Ip.parse(str(route["mask"])))
		var text: String = str(_words["route"]).format({"to": to, "via": route["via"], "distance": route["distance"]})
		if str(route["now"]) != "used":
			text += " " + str(_words["route_" + str(route["now"])])
		_row(_routes, "Route%d" % id, text, _open_form.bind(Form.ROUTE, id, route), func() -> void:
			_close_form()
			_send(RemoveRouteCommand.new(device_id, id)))


# ---------------------------------------------------------------------------
# The form

func _open_form(form: Form, id: int, from: Dictionary) -> void:
	show_problem("")
	_is = form
	_changes = id
	_empty(_grid)
	_fields = {}
	var keys: PackedStringArray = ROUTE_FIELDS if form == Form.ROUTE else OWN_FIELDS if form == Form.OWN else NET_FIELDS
	for key: String in keys:
		var called: String = "port_number" if key == "where" and form == Form.PORT else key
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(cell)
		cell.add_child(Slip.words(str(_words["fields"][called]), "Small"))
		var field := LineEdit.new()
		field.name = key.capitalize()
		field.max_length = 15
		field.text = str(from.get("vlan" if key == "where" and form == Form.OWN else key, _first_said(form, key)))
		field.editable = key != "where" or id == 0
		field.text_submitted.connect(func(_text: String) -> void: _keep())
		cell.add_child(field)
		_fields[key] = field
	_form_title.text = str(_words[{Form.OWN: "form_own", Form.VLAN: "new_vlan", Form.PORT: "new_port", Form.ROUTE: "new_route"}[form] if id == 0 else "change"])
	_show_form()
	if form != Form.OWN:
		(_fields[keys[0] if id == 0 else keys[1]] as LineEdit).grab_focus.call_deferred()


static func _first_said(form: Form, key: String) -> String:
	if key == "mask" and form != Form.ROUTE:
		return "255.255.255.0"
	if key == "distance":
		return str(Routes.LEAST)
	return "1" if key == "where" and form == Form.OWN else ""


func _show_form() -> void:
	_form.visible = _is != Form.NONE
	_leave.visible = _is != Form.OWN
	_away.visible = _is == Form.OWN and not (_device.get("own", {}) as Dictionary).is_empty()
	for one: Button in [_new_vlan, _new_port, _new_route]:
		one.visible = _is_core() and _is == Form.NONE
	_fit.call_deferred()


func _close_form() -> void:
	show_problem("")
	_is = Form.NONE
	_show_form()
	if visible:
		_new_vlan.grab_focus.call_deferred()


func _keep() -> void:
	var its: Dictionary = {}
	for key: String in _fields:
		its[key] = (_fields[key] as LineEdit).text.strip_edges()
	var was: Form = _is
	var command: NetCommand
	if was == Form.ROUTE:
		command = SetRouteCommand.new(device_id, _changes, its["to"], its["mask"], its["via"], int(its["distance"]) if str(its["distance"]).is_valid_int() else 0)
	else:
		# Whatever is no number is no VLAN and no port either, and the host says so.
		var number: int = int(its["where"]) if str(its["where"]).is_valid_int() else 0
		if was == Form.PORT:
			if number < 1 or number > (_device["ports"] as Dictionary).size():
				show_problem(str(_words["bad_port"]).format({"last": (_device["ports"] as Dictionary).size()}))
				(_fields["where"] as LineEdit).grab_focus.call_deferred()
				return
			number += LabVlanIp.ALONE
		elif number > NetworkSim.VLAN_MAX:
			number = 0
		if _changes == 0 and was != Form.OWN and (_device["nets"] as Array).any(func(net: Dictionary) -> bool: return int(net["id"]) == number and str(net["ip"]) != ""):
			show_problem(str(_words["there_already"]))
			(_fields["where"] as LineEdit).grab_focus.call_deferred()
			return
		command = LabVlanIpCommand.new(device_id, number, its)
	if was != Form.OWN:
		_is = Form.NONE  # the new state comes before the answer does
	if _send(command):
		_show_form()
		(_new_vlan if was != Form.OWN else _fields["where"] as Control).grab_focus.call_deferred()
		return
	_is = was
	_show_form()


func _send(command: NetCommand) -> bool:
	var reply: Dictionary = act.call(command)
	show_problem("" if bool(reply["ok"]) else str(reply["text"]))
	if not bool(reply["ok"]) and _fields.has(str(reply["field"])):
		(_fields[str(reply["field"])] as LineEdit).grab_focus.call_deferred()
	return bool(reply["ok"])


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""
