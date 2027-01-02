class_name AclSlip
extends Slip
## The access lists of a router: what is in each, where each stands, and the one that says whose addresses are changed on the way to the internet. A line is
## written whole, in the words that a real router takes.

const TALLEST := 380.0                 ## of the lists. More than that is scrolled

signal note_wanted(id: String)

var device_id: String = ""
var label_of: Callable                  ## what stands beside a socket, as NetworkMode.label_of()
var act: Callable                      ## takes a command, and returns what the host says to it
var _words: Dictionary
var _device: Dictionary = {}
var _scroll: ScrollContainer
var _lists: VBoxContainer
var _name: LineEdit
var _rule: LineEdit
var _places: GridContainer
var _nat_box: VBoxContainer
var _nat: OptionButton
var _nat_off: Label
var _problem: Label


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words["lists"]
	name = "Lists"
	visible = false
	custom_minimum_size.x = 620.0
	body.add_child(Slip.words(str(_words["line"]), "Small"))
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_lists = _box(_scroll, "All", 4)
	_lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lists.minimum_size_changed.connect(_fit_lists)
	body.add_child(Slip.words(str(_words["new"]), "Small"))
	_build_line()
	body.add_child(Slip.words(str(_words["help"]), "Small"))
	body.add_child(Slip.words(str(_words["places"]), "Small"))
	_places = GridContainer.new()
	_places.name = "Places"
	_places.columns = 3
	_places.add_theme_constant_override("h_separation", 14)
	_places.add_theme_constant_override("v_separation", 4)
	body.add_child(_places)
	_nat_box = _box(body, "Translation", 4)
	_nat_box.add_child(Slip.words(str(_words["nat"]), "Small"))
	_nat = OptionButton.new()
	_nat.name = "Nat"
	_nat.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_nat.item_selected.connect(func(at: int) -> void: _put_nat(str(_nat.get_item_metadata(at))))
	_nat_box.add_child(_nat)
	_nat_off = Slip.words(str(_words["nat_off"]), "Small")
	_nat_box.add_child(_nat_off)
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	var how: Button = Slip.button(str(_words["how"]), "note")
	how.name = "How"
	how.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	how.pressed.connect(func() -> void: note_wanted.emit("sheet_lists"))
	body.add_child(how)


static func _box(under: Node, called: String, apart: int) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.name = called
	made.add_theme_constant_override("separation", apart)
	under.add_child(made)
	return made


func _build_line() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	var of_name: VBoxContainer = _box(row, "NameCell", 0)
	of_name.add_child(Slip.words(str(_words["list"]), "Small"))
	_name = LineEdit.new()
	_name.name = "List"
	_name.max_length = LabAcl.NAME_MOST
	_name.custom_minimum_size.x = 110.0
	_name.text_submitted.connect(func(_text: String) -> void: _rule.grab_focus())
	of_name.add_child(_name)
	var of_rule: VBoxContainer = _box(row, "RuleCell", 0)
	of_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	of_rule.add_child(Slip.words(str(_words["rule"]), "Small"))
	_rule = LineEdit.new()
	_rule.name = "Rule"
	_rule.max_length = 150
	_rule.text_submitted.connect(func(_text: String) -> void: _write())
	of_rule.add_child(_rule)
	var add: Button = Slip.button(str(_words["add"]), "pen")
	add.name = "Add"
	add.size_flags_vertical = Control.SIZE_SHRINK_END
	add.pressed.connect(_write)
	row.add_child(add)


## `device` is what the state says of it.
func show_device(id: String, device: Dictionary) -> void:
	device_id = id
	set_title(str(_words["title"]).format({"name": device["name"]}))
	_name.text = ""
	_rule.text = ""
	show_problem("")
	visible = true
	_fill(device)
	_name.grab_focus.call_deferred()


## The sheet has changed while this lies here.
func follow(device: Dictionary) -> void:
	if visible and device != _device:
		_fill(device)


func _its() -> Dictionary:
	return _device["lists"]


func _fill(device: Dictionary) -> void:
	_device = device
	_fill_lists()
	_fill_places()
	_nat_box.visible = not bool(device["routed"])
	_nat_off.visible = not bool(device["nat"])
	_fill_choice(_nat, str(_its()["nat"]), str(_words["nat_all"]), str(_words["nat_some"]))
	_fit_lists.call_deferred()
	_fit.call_deferred()


static func _empty(box: Container) -> void:
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()


func _fill_lists() -> void:
	_empty(_lists)
	for list: Dictionary in _its()["lists"]:
		var called: String = list["name"]
		var top := HBoxContainer.new()
		top.name = "List_" + called
		_lists.add_child(top)
		top.add_child(_wide(Slip.words(str(_words["kind_more" if bool(list["extended"]) else "kind_from"]).format({"list": called}))))
		top.add_child(_scissors("Take", str(_words["take_list"]), func() -> void: _send(LabAcl.without_list(_its(), called))))
		for line: String in list["lines"]:
			var row := HBoxContainer.new()
			row.name = "Line_%s_%s" % [called, line.get_slice(" ", 0)]
			_lists.add_child(row)
			var text: Label = _wide(Slip.words(line))
			text.add_theme_font_override("font", Paper.mono_font())
			row.add_child(text)
			row.add_child(_scissors("Take", str(_words["take_line"]), func() -> void: _send(LabAcl.without_line(_its(), called, line.get_slice(" ", 0)))))
	if _lists.get_child_count() == 0:
		_lists.add_child(Slip.words(str(_words["none"])))


static func _wide(label: Label) -> Label:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func _scissors(called: String, tip: String, done: Callable) -> Button:
	var out: Button = Slip.button("", "scissors")
	out.name = called
	out.tooltip_text = tip
	out.pressed.connect(done)
	return out


func _fill_places() -> void:
	_empty(_places)
	for over: String in ["", str(_words["in"]), str(_words["out"])]:
		_places.add_child(Slip.words(over, "Small"))
	var nets: Array = (_device["nets"] as Array).map(func(net: Dictionary) -> Array: return [int(net["id"]), str(net["called"])])
	if not bool(_device["routed"]):
		nets.push_front([0, str(label_of.call(device_id + "/" + NetworkSim.WAN))])
	for net: Array in nets:
		_places.add_child(_wide(Slip.words(net[1])))
		for side: String in LabAcl.SIDES:
			var choice := OptionButton.new()
			choice.name = "%s%d" % [side.capitalize(), net[0]]
			choice.custom_minimum_size.x = 170.0
			_fill_choice(choice, str((_its()["at"].get(str(net[0]), {}) as Dictionary).get(side, "")), str(_words["no_list"]), "{list}")
			choice.item_selected.connect(func(at: int) -> void: _place(net[0], side, str(choice.get_item_metadata(at))))
			_places.add_child(choice)


## All lists to choose from, and `chosen`, which may be one that nobody has written yet.
func _fill_choice(choice: OptionButton, chosen: String, none: String, each: String) -> void:
	choice.clear()
	choice.add_item(none)
	choice.set_item_metadata(0, "")
	for list: Dictionary in _its()["lists"]:
		choice.add_item(each.format({"list": list["name"]}))
		choice.set_item_metadata(choice.item_count - 1, list["name"])
	if chosen != "" and LabAcl.find(_its(), chosen).is_empty():
		choice.add_item(str(_words["gone"]).format({"list": chosen}))
		choice.set_item_metadata(choice.item_count - 1, chosen)
	for at: int in choice.item_count:
		if str(choice.get_item_metadata(at)) == chosen:
			choice.select(at)


## As high as what is in it, and no higher than there is room for.
func _fit_lists() -> void:
	_scroll.custom_minimum_size.y = minf(_lists.get_combined_minimum_size().y, TALLEST)


# ---------------------------------------------------------------------------
# What is done with it

func _write() -> void:
	var called: String = _name.text.strip_edges()
	var text: String = " ".join(_rule.text.strip_edges().split(" ", false))
	var list: Dictionary = LabAcl.find(_its(), called)
	var extended: bool = bool(list["extended"]) if not list.is_empty() else not called.is_valid_int() or int(called) > LabAcl.STANDARD_LAST
	var read: Dictionary = LabAclWords.read_kept(text, extended)
	if not read.is_empty() and LabAcl.has_line(list, str(read["text"])):
		show_problem(str(_words["there"]))
		return
	if not _send(LabAcl.with_line(_its(), called, extended, text)):
		(_name if not LabAcl.is_name(called) else _rule).grab_focus.call_deferred()
		return
	_rule.text = ""
	_rule.grab_focus.call_deferred()
	var mask: Array = LabAclWords.mask_in(read["rule"])
	if not mask.is_empty():
		show_problem(str(_words["mask"]).format({"mask": mask[0], "right": mask[1]}))


func _place(net_id: int, side: String, called: String) -> void:
	if _send(LabAcl.with_place(_its(), net_id, side, called)) and called != "" and LabAcl.find(_its(), called).is_empty():
		show_problem(str(_words["gone_line"]).format({"list": called}))


func _put_nat(called: String) -> void:
	_send(_its().merged({"nat": called}, true))


func _send(its: Dictionary) -> bool:
	var reply: Dictionary = act.call(LabAclCommand.new(device_id, its))
	show_problem("" if bool(reply["ok"]) else str(reply["text"]))
	if not bool(reply["ok"]):
		# What was chosen goes back to what it is.
		_fill(_device)
	return bool(reply["ok"])


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""
