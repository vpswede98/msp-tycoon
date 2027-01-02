class_name GiveSlip
extends Slip
## Which addresses a server or a router gives to those who ask: a range for each network. On a router also where it passes questions on to.

const FIELDS: PackedStringArray = ["ip", "mask", "first", "last", "gateway", "dns"]

var device_id: String = ""
var act: Callable                      ## takes a command, and returns what the host says to it
var _words: Dictionary
var _device: Dictionary = {}
var _on: CheckBox
var _on_line: Label
var _relays: VBoxContainer
var _relay_fields: Dictionary = {}     ## id of a network -> LineEdit
var _spare: VBoxContainer
var _spared: LineEdit
var _ranges: VBoxContainer
var _new: Button
var _form: VBoxContainer
var _form_title: Label
var _fields: Dictionary = {}
var _form_for: int = -1                ## the range that is being changed, 0 for a new one, -1 for none
var _problem: Label


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words
	name = "Give"
	visible = false
	custom_minimum_size.x = 520.0
	_on = CheckBox.new()
	_on.name = "HandsOut"
	_on.text = str(_words["gives_on"])
	_on.toggled.connect(_on_ticked)
	body.add_child(_on)
	_on_line = Slip.words("", "Small")
	body.add_child(_on_line)
	_relays = VBoxContainer.new()
	_relays.name = "Relays"
	_relays.add_theme_constant_override("separation", 6)
	body.add_child(_relays)
	_ranges = VBoxContainer.new()
	_ranges.name = "Ranges"
	_ranges.add_theme_constant_override("separation", 2)
	body.add_child(_ranges)
	_spare = VBoxContainer.new()
	_spare.name = "Spare"
	_spare.add_child(Slip.words(str(_words["spare_line"])))
	_spared = _field("Spared", _keep_spared)
	_spared.max_length = 400
	_spared.placeholder_text = str(_words["spare_example"])
	_spared.focus_exited.connect(_keep_spared)
	_spare.add_child(_spared)
	_new = Slip.button(str(_words["range_new"]), "pen")
	_new.name = "NewRange"
	_new.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_new.pressed.connect(func() -> void: _open_form(0, {}))
	body.add_child(_new)
	body.add_child(_spare)
	_build_form()
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)


func _build_form() -> void:
	_form = VBoxContainer.new()
	_form.name = "Form"
	body.add_child(_form)
	_form_title = Slip.words("")
	_form.add_child(_form_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	_form.add_child(grid)
	for key: String in FIELDS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		cell.add_child(Slip.words(str(_words["range_fields"][key]), "Small"))
		_fields[key] = _field(key.capitalize(), _keep_range)
		cell.add_child(_fields[key])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_form.add_child(row)
	var keep_it: Button = Slip.button("Keep", "tick")
	keep_it.name = "KeepRange"
	keep_it.pressed.connect(_keep_range)
	row.add_child(keep_it)
	var leave: Button = Slip.button(str(_words["range_leave"]))
	leave.name = "LeaveRange"
	leave.pressed.connect(_close_form)
	row.add_child(leave)


func _field(called: String, enter: Callable) -> LineEdit:
	var made := LineEdit.new()
	made.name = called
	made.max_length = 15
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.text_submitted.connect(func(_text: String) -> void: enter.call())
	return made


## `device` is what the state says of it.
func show_device(id: String, device: Dictionary) -> void:
	device_id = id
	set_title(str(_words["gives_title"]).format({"name": device["name"]}))
	_form_for = -1
	_form.visible = false
	show_problem("")
	visible = true
	_fill(device)
	_first_control().grab_focus.call_deferred()


func _first_control() -> Control:
	if _on.visible:
		return _on
	return _relay_fields.values()[0] if not _relay_fields.is_empty() else _new


## The sheet has changed while this lies here.
func follow(device: Dictionary) -> void:
	if visible and device != _device:
		_fill(device)


func _fill(device: Dictionary) -> void:
	_device = device
	var is_router: bool = str(device["kind"]) == "nat_router"
	var is_on: bool = is_router or (device["serves"]["services"] as Array).has(LabDhcp.SERVICE)
	_on.visible = not is_router
	_on.set_pressed_no_signal(is_on)
	_on_line.text = str(_words["gives_line_router" if is_router else "gives_line" if is_on else "gives_off"])
	_spare.visible = is_router
	if is_router and not _spared.has_focus():
		_spared.text = spared_line(device["spared"])
	_fill_relays(device if is_router else {"nets": []})
	_fill_ranges(device["gives"] as Array, is_on)
	_new.visible = is_on and _form_for < 0
	_form.visible = is_on and _form_for >= 0
	_fit.call_deferred()


func _empty_box(box: VBoxContainer) -> void:
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()


func _fill_relays(device: Dictionary) -> void:
	var typed: Dictionary = {}
	for id: int in _relay_fields:
		typed[id] = (_relay_fields[id] as LineEdit).text if (_relay_fields[id] as LineEdit).has_focus() else ""
	_empty_box(_relays)
	_relay_fields = {}
	var nets: Array = (device["nets"] as Array).filter(func(net: Dictionary) -> bool: return str(net["ip"]) != "")
	_relays.visible = str(device.get("kind", "")) == "nat_router"
	if not _relays.visible:
		return
	_relays.add_child(Slip.words(str(_words["relay_line"] if not nets.is_empty() else _words["relay_none"])))
	for net: Dictionary in nets:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_relays.add_child(row)
		var called: Label = Slip.words("%s  %s" % [str(net["name"]) if str(net["name"]) != "" else _words["net_inside"] if int(net["id"]) == RouterNet.FIRST else str(_words["net_other"]).format({"id": net["id"]}),
				Ip.range_text(Ip.parse(str(net["ip"])), Ip.parse(str(net["mask"])))])
		called.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(called)
		if bool(net["dhcp"]["on"]):
			row.add_child(Slip.words(str(_words["relay_gives"]), "Small"))
			continue
		var id: int = int(net["id"])
		var field: LineEdit = _field("Relay%d" % id, _keep_relay.bind(id))
		field.text = typed[id] if str(typed.get(id, "")) != "" else str(net["relay"])
		field.placeholder_text = str(_words["relay_nowhere"])
		field.custom_minimum_size.x = 190.0
		field.size_flags_horizontal = Control.SIZE_SHRINK_END
		field.focus_exited.connect(_keep_relay.bind(id))
		row.add_child(field)
		_relay_fields[id] = field
	_relays.add_child(HSeparator.new())


func _keep_relay(id: int) -> void:
	if not visible or not _relay_fields.has(id):
		return
	var wanted: String = (_relay_fields[id] as LineEdit).text.strip_edges()
	for net: Dictionary in _device["nets"]:
		if int(net["id"]) == id and str(net["relay"]) == wanted:
			return
	_send(LabRelayCommand.new(device_id, id, wanted))


## The stretches as one line, "10.0.1.1 - 10.0.1.10, 10.0.1.254", and such a line as the stretches.
static func spared_line(pairs: Array) -> String:
	return ", ".join(pairs.map(func(pair: Array) -> String: return str(pair[0]) if pair[0] == pair[1] else "%s - %s" % pair))


static func spared_in(line: String) -> Array:
	var out: Array = []
	for part: String in line.split(",", false):
		if part.strip_edges() == "":
			continue
		var ends: PackedStringArray = part.split("-")
		out.append([ends[0].strip_edges(), "-".join(ends.slice(1)).strip_edges() if ends.size() > 1 else ends[0].strip_edges()])
	return out


func _keep_spared() -> void:
	if not visible or not _spare.visible:
		return
	var wanted: Array = spared_in(_spared.text)
	if wanted != _device["spared"] and _send(LabSpareCommand.new(device_id, wanted)):
		_spared.text = spared_line(wanted)


func _fill_ranges(ranges: Array, is_on: bool) -> void:
	_empty_box(_ranges)
	_ranges.visible = is_on
	if ranges.is_empty():
		_ranges.add_child(Slip.words(str(_words["ranges_none_router" if str(_device["kind"]) == "nat_router" else "ranges_none"]), "Small"))
	for range: Dictionary in ranges:
		var id: int = int(range["id"])
		var row := HBoxContainer.new()
		row.name = "Range%d" % id
		_ranges.add_child(row)
		var count: int = (range["leases"] as Array).size()
		var values: Dictionary = range.merged({"network": Ip.range_text(Ip.parse(str(range["ip"])), Ip.parse(str(range["mask"]))), "count": count})
		var line: Label = Slip.words(str(_words["range_line_one" if count == 1 else "range_line"]).format(values))
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.tooltip_text = "\n".join((range["leases"] as Array).map(func(lent: Dictionary) -> String: return "%s  %s" % [lent["ip"], lent["name"]]))
		row.add_child(line)
		var change: Button = Slip.button("", "pen")
		change.name = "Change"
		change.tooltip_text = str(_words["range_change"])
		change.pressed.connect(_open_form.bind(id, range))
		row.add_child(change)
		var away: Button = Slip.button("", "cross")
		away.name = "Remove"
		away.tooltip_text = str(_words["range_remove"])
		away.pressed.connect(func() -> void:
			_close_form()
			_send(LabPoolCommand.new(device_id, id)))
		row.add_child(away)


func _open_form(id: int, range: Dictionary) -> void:
	show_problem("")
	_form_for = id
	_form_title.text = str(_words["range_new" if id == 0 else "range_change"])
	for key: String in FIELDS:
		(_fields[key] as LineEdit).text = str(range.get(key, "255.255.255.0" if key == "mask" else ""))
	_form.visible = true
	_new.visible = false
	_fit.call_deferred()
	(_fields["ip"] as LineEdit).grab_focus.call_deferred()


func _close_form() -> void:
	show_problem("")
	_form_for = -1
	_form.visible = false
	_new.visible = true
	_fit.call_deferred()


func _keep_range() -> void:
	var range: Dictionary = {}
	for key: String in FIELDS:
		range[key] = (_fields[key] as LineEdit).text.strip_edges()
	var id: int = _form_for
	_form_for = -1
	if not _send(LabPoolCommand.new(device_id, id, range)):
		_form_for = id
		_form.visible = true
		_new.visible = false


func _on_ticked(on: bool) -> void:
	var services: Array = (_device["serves"]["services"] as Array).filter(func(id: String) -> bool: return id != LabDhcp.SERVICE)
	if on:
		services.append(LabDhcp.SERVICE)
	_send(LabServeCommand.new(device_id, services, _device["serves"]["names"]))


func _send(command: NetCommand) -> bool:
	var reply: Dictionary = act.call(command)
	show_problem("" if bool(reply["ok"]) else str(reply["text"]))
	if not bool(reply["ok"]) and _fields.has(str(reply["field"])) and command is LabPoolCommand:
		(_fields[str(reply["field"])] as LineEdit).grab_focus.call_deferred()
	return bool(reply["ok"])


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""
