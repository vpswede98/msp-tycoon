class_name OspfSlip
extends Slip
## What a router tells the others of its networks, with OSPF: which networks it is about, who its neighbours are and who should have been one, and what
## they have told it.

const FIELDS: PackedStringArray = ["area", "cost", "hello", "dead"]
const DEFAULTS: PackedStringArray = ["", "own", "always"]
const TALLEST := 430.0                 ## of the lists. More than that is scrolled

signal note_wanted(id: String)

var device_id: String = ""
var act: Callable                      ## takes a command, and returns what the host says to it
var _words: Dictionary
var _device: Dictionary = {}
var _on: CheckBox
var _rest: VBoxContainer
var _id: LineEdit
var _id_now: Label
var _scroll: ScrollContainer
var _lists: VBoxContainer
var _nets: VBoxContainer
var _neighbours: VBoxContainer
var _ways: VBoxContainer
var _default: OptionButton
var _form: VBoxContainer
var _form_title: Label
var _fields: Dictionary = {}           ## key -> LineEdit
var _names: Dictionary = {}            ## key -> the Label over it
var _quiet: CheckBox
var _about: int = 0                    ## the network the form is about, 0 while it is away
var _problem: Label


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words["ospf"]
	name = "Ospf"
	visible = false
	custom_minimum_size.x = 600.0
	body.add_child(Slip.words(str(_words["line"]), "Small"))
	_on = CheckBox.new()
	_on.name = "On"
	_on.text = str(_words["on"])
	_on.toggled.connect(_switch)
	body.add_child(_on)
	_rest = _box(body, "Rest", 8)
	_rest.add_child(Slip.words(str(_words["id"]), "Small"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rest.add_child(row)
	_id = LineEdit.new()
	_id.name = "RouterId"
	_id.max_length = 15
	_id.custom_minimum_size.x = 170.0
	_id.text_submitted.connect(func(_text: String) -> void: _keep_id())
	row.add_child(_id)
	var keep_id: Button = Slip.button(str(_words["keep_id"]), "tick")
	keep_id.name = "KeepId"
	keep_id.pressed.connect(_keep_id)
	row.add_child(keep_id)
	_id_now = Slip.words("", "Small")
	row.add_child(_id_now)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_rest.add_child(_scroll)
	_lists = _box(_scroll, "Lists", 8)
	_lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lists.minimum_size_changed.connect(_fit_lists)
	_lists.add_child(Slip.words(str(_words["nets"]), "Small"))
	_nets = _box(_lists, "Nets", 2)
	_lists.add_child(Slip.words(str(_words["neighbours"]), "Small"))
	_neighbours = _box(_lists, "Neighbours", 2)
	_lists.add_child(Slip.words(str(_words["ways"]), "Small"))
	_ways = _box(_lists, "Ways", 2)
	_rest.add_child(Slip.words(str(_words["default_title"]), "Small"))
	_default = OptionButton.new()
	_default.name = "Default"
	_default.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for key: String in DEFAULTS:
		_default.add_item(str(_words["default"][key]))
	_default.item_selected.connect(func(at: int) -> void: _change({"default": DEFAULTS[at]}))
	_rest.add_child(_default)
	_build_form()
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	var how: Button = Slip.button(str(_words["how"]), "note")
	how.name = "How"
	how.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	how.pressed.connect(func() -> void: note_wanted.emit("ospf"))
	body.add_child(how)


static func _box(under: Node, called: String, apart: int) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.name = called
	made.add_theme_constant_override("separation", apart)
	under.add_child(made)
	return made


func _build_form() -> void:
	_form = _box(body, "Form", 6)
	_form_title = Slip.words("")
	_form.add_child(_form_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	_form.add_child(grid)
	for key: String in FIELDS:
		var cell: VBoxContainer = _box(grid, key.capitalize() + "Cell", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_SHRINK_END
		var over: Label = Slip.words("", "Small")
		cell.add_child(over)
		_names[key] = over
		var field := LineEdit.new()
		field.name = key.capitalize()
		field.max_length = 10
		field.text_submitted.connect(func(_text: String) -> void: _keep())
		cell.add_child(field)
		_fields[key] = field
	_quiet = CheckBox.new()
	_quiet.name = "Quiet"
	_quiet.text = str(_words["quiet"])
	_form.add_child(_quiet)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_form.add_child(row)
	var keep_it: Button = Slip.button("Keep", "tick")
	keep_it.name = "KeepSide"
	keep_it.pressed.connect(_keep)
	row.add_child(keep_it)
	var leave: Button = Slip.button(str(_words["leave"]))
	leave.name = "LeaveSide"
	leave.pressed.connect(_close_form)
	row.add_child(leave)


## `device` is what the state says of it.
func show_device(id: String, device: Dictionary) -> void:
	device_id = id
	set_title(str(_words["title"]).format({"name": device["name"]}))
	_about = 0
	show_problem("")
	visible = true
	_fill(device)
	_on.grab_focus.call_deferred()


## The sheet has changed while this lies here.
func follow(device: Dictionary) -> void:
	if visible and device != _device:
		_fill(device)


func _fill(device: Dictionary) -> void:
	var before: String = str((_device.get("ospf", {}) as Dictionary).get("set", {}).get("id", "")) if _device.get("name", "") == device["name"] else "?"
	_device = device
	var its: Dictionary = device["ospf"]
	var is_on: bool = its["on"]
	_on.set_pressed_no_signal(is_on)
	_rest.visible = is_on
	if is_on:
		# What somebody is in the middle of typing is left alone.
		if before != str(its["set"]["id"]) or not _id.has_focus():
			_id.text = str(its["set"]["id"])
		_id_now.text = str(_words["id_now" if str(its["id"]) != "" else "id_none"]).format({"id": its["id"]})
		_default.select(DEFAULTS.find(str(its["set"]["default"])))
		_fill_nets(its)
		_fill_neighbours(its)
		_fill_ways(its)
	if not is_on or _net(_about).is_empty():
		_about = 0
	_show_form()


static func _empty(box: Container) -> void:
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()


func _net(id: int) -> Dictionary:
	for net: Dictionary in _device.get("nets", []):
		if int(net["id"]) == id and str(net["ip"]) != "":
			return net
	return {}


## "VLAN 20", "Port 24", "LAN 2".
func _where(net: Dictionary) -> String:
	return str(net["called"])


func _fill_nets(its: Dictionary) -> void:
	_empty(_nets)
	for net: Dictionary in _device["nets"]:
		var id: int = int(net["id"])
		if str(net["ip"]) == "":
			continue
		var side: Dictionary = its["nets"][id]
		var row := HBoxContainer.new()
		row.name = "Net%d" % id
		_nets.add_child(row)
		var tick := CheckBox.new()
		tick.name = "Runs"
		tick.text = str(_words["net"]).format({"where": _where(net), "address": SheetCanvas.with_length(net)})
		tick.set_pressed_no_signal(int(side["area"]) >= 0)
		tick.toggled.connect(func(on: bool) -> void: _tick(id, on))
		row.add_child(tick)
		if int(side["area"]) < 0:
			continue
		var more: PackedStringArray = [str(_words["net_more"]).format(side)]
		if (its["set"]["sides"] as Dictionary).has(str(id)) and (int(side["hello"]) != LabOspf.HELLO or int(side["dead"]) != LabOspf.HELLO * LabOspf.TIMES):
			more.append(str(_words["net_seconds"]).format(side))
		if bool(side["passive"]):
			more.append(str(_words["net_quiet"]))
		if not bool(side["lit"]):
			more.append(str(_words["net_dark"]))
		row.add_child(Slip.words(" ".join(more), "Small"))
		var pen: Button = Slip.button("", "pen")
		pen.name = "Change"
		pen.tooltip_text = str(_words["change"])
		pen.pressed.connect(_open_form.bind(id))
		row.add_child(pen)
	if _nets.get_child_count() == 0:
		_nets.add_child(Slip.words(str(_words["no_nets"])))


func _fill_neighbours(its: Dictionary) -> void:
	_empty(_neighbours)
	for one: Dictionary in its["neighbours"]:
		_neighbours.add_child(Slip.words(str(_words["neighbour"]).format(one)))
	if _neighbours.get_child_count() == 0:
		_neighbours.add_child(Slip.words(str(_words["neighbours_none"])))
	for one: Dictionary in its["apart"]:
		_neighbours.add_child(Slip.words(str(_words["apart"][one["why"]]).format(one), "Problem"))


func _fill_ways(its: Dictionary) -> void:
	_empty(_ways)
	for one: Dictionary in its["ways"]:
		var to: String = str(_words["everything"]) if str(one["mask"]) == "0.0.0.0" else Ip.range_text(Ip.parse(str(one["to"])), Ip.parse(str(one["mask"])))
		_ways.add_child(Slip.words(str(_words["way_unsure" if bool(one["unsure"]) else "way"]).format(one.merged({"to": to}, true))))
	if _ways.get_child_count() == 0:
		_ways.add_child(Slip.words(str(_words["ways_none"])))


## As high as what is in it, and no higher than there is room for.
func _fit_lists() -> void:
	_scroll.custom_minimum_size.y = minf(_lists.get_combined_minimum_size().y, TALLEST)


# ---------------------------------------------------------------------------
# What is done with it

func _switch(on: bool) -> void:
	# From the start it runs on none of its networks. Which ones is for whoever sets it up.
	_send(LabOspfCommand.new(device_id, LabOspf.blank() if on else {}))
	_fill(_device)


func _change(what: Dictionary) -> bool:
	return _send(LabOspfCommand.new(device_id, (_device["ospf"]["set"] as Dictionary).merged(what, true)))


func _keep_id() -> void:
	if not _change({"id": _id.text.strip_edges()}):
		_id.grab_focus.call_deferred()


func _tick(id: int, on: bool) -> void:
	var its: Dictionary = _typed_side(id)
	_send(LabOspfSideCommand.new(device_id, id, its.merged({"area": 0 if on else -1}, true)))
	_fill(_device)


## What is set for this network, with 0 for what nobody has typed in.
func _typed_side(id: int) -> Dictionary:
	var its: Dictionary = _device["ospf"]
	var kept: Dictionary = (its["set"]["sides"] as Dictionary).get(str(id), {"cost": 0, "hello": 0, "dead": 0})
	return kept.merged({"area": its["nets"][id]["area"], "quiet": its["nets"][id]["passive"]})


func _open_form(id: int) -> void:
	show_problem("")
	_about = id
	var its: Dictionary = _typed_side(id)
	_form_title.text = str(_words["form"]).format({"where": _where(_net(id))})
	for key: String in FIELDS:
		(_names[key] as Label).text = str(_words[key]).format({"cost": LabOspf.COST, "hello": LabOspf.HELLO})
		(_fields[key] as LineEdit).text = str(its[key]) if key == "area" or int(its[key]) > 0 else ""
	_quiet.button_pressed = bool(its["quiet"])
	_show_form()
	(_fields["area"] as LineEdit).grab_focus.call_deferred()


func _show_form() -> void:
	_form.visible = _about != 0
	_fit_lists.call_deferred()
	_fit.call_deferred()


func _close_form() -> void:
	show_problem("")
	_about = 0
	_show_form()


func _keep() -> void:
	var its: Dictionary = {"quiet": _quiet.button_pressed}
	for key: String in FIELDS:
		var text: String = (_fields[key] as LineEdit).text.strip_edges()
		# Whatever is no whole number is refused by the host, which says what is wrong. An empty area is one too.
		its[key] = int(text) if text.is_valid_int() and int(text) >= (0 if key == "area" else 1) else 0 if text == "" and key != "area" else -2
	var id: int = _about
	_about = 0  # the new state comes before the answer does
	if not _send(LabOspfSideCommand.new(device_id, id, its)):
		_about = id
	_show_form()


func _send(command: NetCommand) -> bool:
	var reply: Dictionary = act.call(command)
	show_problem("" if bool(reply["ok"]) else str(reply["text"]))
	if not bool(reply["ok"]) and _fields.has(str(reply["field"])) and _form.visible:
		(_fields[str(reply["field"])] as LineEdit).grab_focus.call_deferred()
	return bool(reply["ok"])


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""
