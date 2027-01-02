class_name ServeSlip
extends Slip
## What a server answers to, and the names its name server knows. For a router, which name server it tells the others to ask.

signal keep_wanted(device_id: String, services: Array, names: Dictionary)
signal name_server_wanted(device_id: String, ip: String)

var device_id: String = ""
var _words: Dictionary
var _boxes: Dictionary = {}             ## service id -> CheckBox
var _list: VBoxContainer
var _names_head: Label
var _names: TextEdit
var _ip: LineEdit
var _line: Label
var _problem: Label
var _is_router: bool = false


func _init(its_words: Dictionary, services: Array) -> void:
	super(" ")
	_words = its_words
	name = "Serve"
	visible = false
	custom_minimum_size.x = 480.0
	_line = Slip.words("", "Small")
	body.add_child(_line)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	body.add_child(_list)
	for service: Dictionary in services:
		var box := CheckBox.new()
		box.name = str(service["id"]).capitalize()
		box.text = str(service["name"])
		box.tooltip_text = str(service["line"])
		box.toggled.connect(func(_on: bool) -> void: _follow())
		_list.add_child(box)
		_list.add_child(Slip.words(str(service["line"]), "Small"))
		_boxes[str(service["id"])] = box
	_names_head = Slip.words(str(_words["names_line"]), "Small")
	body.add_child(_names_head)
	_names = TextEdit.new()
	_names.name = "Names"
	_names.custom_minimum_size.y = 118.0
	_names.placeholder_text = str(_words["names_example"])
	_names.add_theme_font_override("font", Paper.mono_font())
	_names.add_theme_stylebox_override("normal", Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(1, 1, 1, 2), 8.0, 5.0))
	_names.add_theme_stylebox_override("focus", Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(2, 2, 2, 3), 7.0, 4.0))
	for colour: String in ["font_color", "caret_color"]:
		_names.add_theme_color_override(colour, Paper.MARKER_BLACK)
	_names.add_theme_color_override("font_placeholder_color", Color(Paper.PENCIL, 0.6))
	body.add_child(_names)
	_ip = LineEdit.new()
	_ip.name = "Address"
	_ip.max_length = 15
	_ip.text_submitted.connect(func(_text: String) -> void: keep())
	body.add_child(_ip)
	_problem = Slip.words("", "Problem")
	body.add_child(_problem)
	var keep_it: Button = Slip.button("Keep", "tick")
	keep_it.name = "Keep"
	keep_it.pressed.connect(keep)
	body.add_child(keep_it)


func show_server(id: String, called: String, serves: Dictionary) -> void:
	_begin(id, str(_words["serve_title"]).format({"name": called}), str(_words["serve_line"]), false)
	for service: String in _boxes:
		(_boxes[service] as CheckBox).set_pressed_no_signal((serves.get("services", []) as Array).has(service))
	var rows := PackedStringArray()
	for each: String in serves.get("names", {}) as Dictionary:
		rows.append("%s %s" % [each, serves["names"][each]])
	_names.text = "\n".join(rows)
	_follow()
	(_boxes.values()[0] as CheckBox).grab_focus.call_deferred()


func show_router(id: String, called: String, ip: String) -> void:
	_begin(id, str(_words["name_server_title"]).format({"name": called}), str(_words["name_server_line"]), true)
	_ip.text = ip
	_follow()
	_ip.grab_focus.call_deferred()


func _begin(id: String, title: String, line: String, is_router: bool) -> void:
	device_id = id
	_is_router = is_router
	set_title(title)
	_line.text = line
	show_problem("")
	visible = true


func _follow() -> void:
	_list.visible = not _is_router
	_ip.visible = _is_router
	var knows: bool = not _is_router and (_boxes["names"] as CheckBox).button_pressed
	_names_head.visible = knows
	_names.visible = knows
	if visible and is_inside_tree():
		_fit.call_deferred()


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = text != ""


func keep() -> void:
	show_problem("")
	if _is_router:
		name_server_wanted.emit(device_id, _ip.text.strip_edges())
		return
	var services: Array = _boxes.keys().filter(func(id: String) -> bool: return (_boxes[id] as CheckBox).button_pressed)
	var names: Dictionary = {}
	if services.has("names"):
		for row: String in _names.text.split("\n", false):
			var parts: PackedStringArray = row.replace("\t", " ").replace("=", " ").split(" ", false)
			if parts.is_empty():
				continue
			if parts.size() != 2:
				show_problem(str(_words["names_wrong"]).format({"row": row.strip_edges()}))
				return
			if names.has(parts[0]):
				show_problem(str(_words["names_twice"]).format({"name": parts[0]}))
				return
			names[parts[0]] = parts[1]
	keep_wanted.emit(device_id, services, names)
