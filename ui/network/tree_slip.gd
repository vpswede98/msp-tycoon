class_name TreeSlip
extends Slip
## Two ways to the same place, on one switch: which switch is the root of spanning tree in each VLAN, and which ports are shut for it, and the ports that are
## in a group with others so that their cables count as one.

const TALLEST := 200.0                 ## of each of the two lists. More than that is scrolled

signal note_wanted(id: String)

var device_id: String = ""
var act: Callable                      ## takes a command, and returns what the host says to it
var _words: Dictionary
var _device: Dictionary = {}
var _trees: VBoxContainer
var _groups: VBoxContainer
var _ports: LineEdit
var _group: LineEdit
var _mode: OptionButton
var _problem: Label


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words["bundles"]
	name = "Tree"
	visible = false
	custom_minimum_size.x = 620.0
	body.add_child(Slip.words(str(_words["line"]), "Small"))
	body.add_child(Slip.words(str(_words["tree"]), "Small"))
	_trees = _list("Trees")
	body.add_child(Slip.words(str(_words["groups"]), "Small"))
	_groups = _list("Groups")
	_build_form()
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	var how: Button = Slip.button(str(_words["how"]), "note")
	how.name = "How"
	how.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	how.pressed.connect(func() -> void: note_wanted.emit("sheet_tree"))
	body.add_child(how)


## A column that is as high as what is in it, and is scrolled when that is too much.
func _list(called: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = called + "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var made: VBoxContainer = _box(scroll, called, 4)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.minimum_size_changed.connect(_fit_lists)
	return made


static func _box(under: Node, called: String, apart: int) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.name = called
	made.add_theme_constant_override("separation", apart)
	under.add_child(made)
	return made


func _build_form() -> void:
	var row := HBoxContainer.new()
	row.name = "Form"
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	_ports = _field(row, "Ports", str(_words["ports"]), 60, 0.0)
	_group = _field(row, "Group", str(_words["number_of"]), 2, 70.0)
	var cell: VBoxContainer = _box(row, "ModeCell", 0)
	cell.add_child(Slip.words(str(_words["mode"]), "Small"))
	_mode = OptionButton.new()
	_mode.name = "Mode"
	_mode.add_item(str(_words["mode_active"]))
	_mode.add_item(str(_words["mode_passive"]))
	cell.add_child(_mode)
	var put: Button = Slip.button(str(_words["put"]), "tick")
	put.name = "Put"
	put.size_flags_vertical = Control.SIZE_SHRINK_END
	put.pressed.connect(_put)
	row.add_child(put)


## `wide` of 0 takes what room there is.
func _field(row: HBoxContainer, called: String, over: String, longest: int, wide: float) -> LineEdit:
	var cell: VBoxContainer = _box(row, called + "Cell", 0)
	cell.add_child(Slip.words(over, "Small"))
	var field := LineEdit.new()
	field.name = called
	field.max_length = longest
	field.custom_minimum_size.x = wide
	if wide == 0.0:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text_submitted.connect(func(_text: String) -> void: _put())
	cell.add_child(field)
	return field


## `device` is what the state says of it.
func show_device(id: String, device: Dictionary) -> void:
	device_id = id
	set_title(str(_words["title"]).format({"name": device["name"]}))
	_ports.text = ""
	_group.text = "1"
	_mode.select(0)
	show_problem("")
	visible = true
	_fill(device)
	_ports.grab_focus.call_deferred()


## The sheet has changed while this lies here.
func follow(device: Dictionary) -> void:
	if visible and device != _device:
		_fill(device)


func _fill(device: Dictionary) -> void:
	_device = device
	_fill_trees()
	_fill_groups()
	_fit_lists.call_deferred()
	_fit.call_deferred()


static func _empty(box: Container) -> void:
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()


static func _wide(label: Label) -> Label:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## As high as what is in them, and no higher than there is room for.
func _fit_lists() -> void:
	for list: VBoxContainer in [_trees, _groups]:
		if list != null:
			(list.get_parent() as ScrollContainer).custom_minimum_size.y = minf(list.get_combined_minimum_size().y, TALLEST)


## "port 3", or "group 1" for one that stands for its group.
func _said(port: String) -> String:
	var its: Dictionary = (_device["grouped"] as Dictionary).get(port, {})
	return str(_words["group_way"]).format({"group": its["group"]}) if its.get("how", "") == LabBundle.IN else str(_words["port_name"]).format({"port": port})


# ---------------------------------------------------------------------------
# Spanning tree

func _fill_trees() -> void:
	_empty(_trees)
	for vlan: Dictionary in _device["vlans"]:
		var id: int = int(vlan["id"])
		var its: Dictionary = _device["tree"][id]
		var row := HBoxContainer.new()
		row.name = "Vlan%d" % id
		row.add_theme_constant_override("separation", 8)
		_trees.add_child(row)
		var says: String = str(_words["off"])
		if bool(its["on"]):
			says = str(_words[_how_it_is(its)]).format({"root": its["root"], "cost": its["cost"], "way": _said(str(its["way"]))})
		row.add_child(_wide(Slip.words(str(_words["vlan"]).format({"vlan": id, "text": says}))))
		if not bool(its["on"]):
			continue
		var choice := OptionButton.new()
		choice.name = "Number"
		choice.tooltip_text = str(_words["first_tip"])
		choice.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		for number: int in range(0, LabTree.HIGHEST + 1, LabTree.STEP):
			choice.add_item(str(_words["ordinary"]).format({"number": number}) if number == LabTree.ORDINARY else str(number), number)
		choice.select(int(its["first"]) / LabTree.STEP)
		choice.item_selected.connect(func(at: int) -> void: _send(LabTreeCommand.new(device_id, id, at * LabTree.STEP)))
		row.add_child(choice)
		if not bool(its["is_root"]):
			var lowest: Button = Slip.button(str(_words["lowest"]))
			lowest.name = "Lowest"
			lowest.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			lowest.pressed.connect(func() -> void: _send(LabTreeCommand.new(device_id, id, LabTree.BE_FIRST)))
			row.add_child(lowest)
		# Where it isn't known which ports wait, none of them is named.
		for port: String in its["ports"] if its["unsure"] == "" else {}:
			var role: String = str(its["ports"][port]["role"])
			if role in ["altn", "back"]:
				_trees.add_child(Slip.words(str(_words["waits" if role == "altn" else "back"]).format({"port": _said(port).capitalize(), "since": _said(_since(port, id))}), "Small"))


## Which of the words fit a VLAN where it is on.
func _how_it_is(its: Dictionary) -> String:
	if its["unsure"] != "":
		return "unsure" if its["unsure"] == LabTree.BETWEEN else "unsure_cost"
	return "is_root" if bool(its["is_root"]) else "root" if int(its["cost"]) != LabTree.NO_NUMBER else "root_no_cost"


## The port that already leads where this one does.
func _since(port: String, vlan: int) -> String:
	for one: Dictionary in (_device["ports"][port] as Dictionary).get("held", []):
		if int(one["vlan"]) == vlan:
			return str(one["since"])
	return port


# ---------------------------------------------------------------------------
# Groups

func _set_groups() -> Dictionary:
	return _device.get("bundles", {})


func _fill_groups() -> void:
	_empty(_groups)
	var before: int = 0
	for group: int in CliLabTree.numbers(_set_groups()):
		for port: String in CliLabTree.members(_set_groups(), group):
			if group != before:
				_groups.add_child(Slip.words(str(_words["group"]).format({"group": group})))
				before = group
			var its: Dictionary = _device["grouped"][port]
			var how: String = str(its["how"])
			if how == LabBundle.ALONE:
				how = str(its["why"])
			elif how == LabBundle.IN and int(its["count"]) < 2:
				how = "in_one"
			var row := HBoxContainer.new()
			row.name = "Port" + port
			_groups.add_child(row)
			row.add_child(_wide(Slip.words(str(_words["port"]).format({"port": str(_words["port_name"]).format({"port": port}).capitalize(), "mode": _words[its["mode"]], "how": str(_words[how]).format(its)}))))
			var take: Button = Slip.button("", "scissors")
			take.name = "Take"
			take.tooltip_text = str(_words["take"])
			var only: Array[String] = [port]
			take.pressed.connect(func() -> void: _send(LabBundleCommand.new(device_id, CliLabTree.changed(_set_groups(), only, 0, false))))
			row.add_child(take)
	if _groups.get_child_count() == 0:
		_groups.add_child(Slip.words(str(_words["groups_none"])))


## "1-2, 5" as the names of ports. The first one that the switch does not have comes alone, after "?".
func _read_ports(text: String) -> Array[String]:
	var out: Array[String] = []
	for part: String in text.replace(" ", "").split(",", false):
		var ends: PackedStringArray = part.split("-")
		var last: String = ends[-1]
		if ends.size() > 2 or not (_device["ports"] as Dictionary).has(ends[0]) or not (_device["ports"] as Dictionary).has(last) or int(last) < int(ends[0]):
			return ["?", part]
		for number: int in range(int(ends[0]), int(last) + 1):
			if not out.has(str(number)):
				out.append(str(number))
	return out


func _put() -> void:
	var ports: Array[String] = _read_ports(_ports.text)
	if not ports.is_empty() and ports[0] == "?":
		show_problem(str(_words["ports_wrong"]).format({"name": _device["name"], "value": ports[1]}))
		_ports.grab_focus.call_deferred()
		return
	if ports.is_empty():
		show_problem(str(_words["ports_none"]))
		_ports.grab_focus.call_deferred()
		return
	# What is no number is refused by the host, which says what is wrong. 0 would take them out of their group.
	var group: int = int(_group.text) if _group.text.is_valid_int() and int(_group.text) > 0 else LabBundle.LAST_GROUP + 1
	if _send(LabBundleCommand.new(device_id, CliLabTree.changed(_set_groups(), ports, group, _mode.selected == 0))):
		_ports.text = ""


func _send(command: NetCommand) -> bool:
	var reply: Dictionary = act.call(command)
	show_problem("" if bool(reply["ok"]) else str(reply["text"]))
	if not bool(reply["ok"]):
		# What was chosen goes back to what it is.
		_fill(_device)
		(_group if str(reply.get("field", "")) == "group" else _ports).grab_focus.call_deferred()
	return bool(reply["ok"])


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""
