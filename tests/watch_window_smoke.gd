extends "res://tests/screen_test.gd"
## The Watch page and the second server in the Server window, used with the mouse and the keyboard against a real host.
##   godot --headless --audio-driver Dummy --path . --script res://tests/watch_window_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/watch_window_smoke.gd -- out=C:/pictures size=3440x1440
## Without a size it runs at 1920x1080 and at 3440x1440.

const CaseCare := preload("res://tests/case_care_c3.gd")
const ServerWindow := preload("res://ui/pc_screen/server_window.gd")
const SCREEN := Vector2i(1280, 1024)

var window_size := Vector2i(1920, 1080)
var _out: String = "user://watch_window"
var _case: RefCounted
var _host: GameHost
var _view: SubViewport
var _screen: PcScreen
var _window: ServerWindow
var _second_ip: String = ""      ## what the new server's own page is given, beside the old one
var _failed: int = 0
var _asked: Array = []
var _notes: Array = []


func _initialize() -> void:
	var sizes: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440)]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
		elif arg.begins_with("size="):
			var parts: PackedStringArray = arg.trim_prefix("size=").split("x")
			sizes = [Vector2i(parts[0].to_int(), parts[1].to_int())]
	window_size = sizes[0]
	_run.call_deferred(sizes)


func _run(sizes: Array[Vector2i]) -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	for wanted: Vector2i in sizes:
		window_size = wanted
		root.size = wanted
		print("at ", wanted)
		_case = CaseCare.new()
		await _before()
		await _lamps()
		await _second()
		for line: String in (_case.get("failures") as PackedStringArray):
			_expect(false, line)
	print("WATCH_WINDOW failed %d" % _failed)
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------
# Before there is a lamp

func _before() -> void:
	_host = _case.call("at", "monday")
	_case.call("go", _host, "garage")
	await _open_screen()
	await _connect_to(str(_case.call("address", _host, "server")))
	for hidden: String in ["TabMachines", "TabWatch", "Which"]:
		_expect(not _named(hidden).is_visible_in_tree(), "nothing of it is seen before: " + hidden)
	await _tap(_button(_window, "New machine"))
	_expect(_window.find_child("Nic", true, false) == null and _window.find_child("TwoNote", true, false) == null, "and a new machine has no port to choose")
	await _picture("1_before")
	await _close_screen()


# ---------------------------------------------------------------------------
# The Watch page

func _lamps() -> void:
	_host = _case.call("at", "lamp")
	_case.call("go", _host, "garage")
	await _open_screen()
	await _connect_to(str(_case.call("address", _host, "server")))
	_expect(_named("TabWatch").is_visible_in_tree() and not _named("Which").is_visible_in_tree(), "there is a page for the lamps, and no choice with one server")
	_tab_can_be_clicked("TabWatch", "New machine")
	await _picture("1b_machines")
	await _tap(_named("TabWatch"))
	_tab_can_be_clicked("TabMachines", "New machine")
	_expect((_named("BrandLine") as Label).text == "The start lamp in our office", "the line under the name is about the lamps")
	_expect(_row(1).is_visible_in_tree() and _row(4).is_visible_in_tree(), "one row for each lamp")
	_expect(not _in(1, "From").visible and not _in(1, "Port").visible, "no server and no port to choose for a ping")
	_expect(not _in(1, "Clear").visible and not _in(1, "Why").visible, "nothing to stop, and nothing to explain")
	_fits("four empty rows")
	await _picture("2_empty")

	_asked = []
	await _tap(_in(1, "Save"))
	_expect(_asked.is_empty() and _says(1, "More") != "", "without an address it says what to type: " + _says(1, "More"))
	await _write(1, "To", str(_case.call("clinic_ip", _host)))
	await _write(1, "Label", "clinic")
	await _wait(0.6)
	await _tap(_in(1, "Save"))
	_expect(_asked.size() == 1 and _state(1) == Watch.OK, "lamp 1 asks the clinic's router: " + str(_asked))
	_expect(_says(1, "State") == "Answers." and _in(1, "Clear").visible, "and the row says that it answers: " + _says(1, "State"))
	await _picture("3_answers")

	# A port that nobody listens on, chosen from the list.
	await _pick(2, "Ask", 1)
	_expect(_in(2, "Port").visible and (_in(2, "Port") as LineEdit).text == "443", "a TCP port has a field of its own")
	await _write(2, "To", str(_case.call("clinic_ip", _host)))
	await _write(2, "Port", "81x")
	_expect((_in(2, "Port") as LineEdit).text == "81", "only digits go in it")
	await _write(2, "Label", "WWWWWWWWWWWWWWWWWWWWWWWW")
	_expect((_in(2, "Label") as LineEdit).text.length() == Care.WATCH_LABEL_MAX, "the tape is only so long")
	await _wait(0.6)
	await _tap(_in(2, "Save"))
	_expect(_state(2) == Watch.NO and _says(2, "State") == "No answer.", "nobody answers there: " + _says(2, "State"))
	_fits("one that answers and one that doesn't")

	await _tap(_in(2, "Why"))
	_expect(_says(2, "More") != "" and (_in(2, "Why") as Button).text == "Hide", "Why says why: " + _says(2, "More"))
	_fits("Why on a lamp in the middle")
	await _picture("4_why")
	await _wait(0.6)
	await _tap(_in(1, "Why"))
	_expect(_says(1, "More") != "" and _says(2, "More") == "", "one at a time")
	await _wait(0.6)
	await _tap(_in(1, "Why"))
	_expect(_says(1, "More") == "", "and it can be put away")

	await _write(4, "To", str(_case.call("clinic_ip", _host)))
	await _wait(0.6)
	await _tap(_in(4, "Save"))
	_expect(_says(4, "State").contains("broken"), "the last one has no green: " + _says(4, "State"))
	await _wait(0.6)
	await _tap(_in(2, "Clear"))
	_expect(_state(2) == "" and (_in(2, "To") as LineEdit).text == "" and _says(2, "State") == "Not used.", "Stop asking frees the lamp")
	_expect(not _in(2, "Clear").visible, "and there is nothing more to stop")

	_notes = []
	await _wait(0.6)
	await _tap(_named("SpaceNote"))
	_expect(_notes == ["watching"] and FileAccess.file_exists("res://data/notes/watching.json"), "the reality note is about watching: " + str(_notes))
	await _wait(0.6)
	await _tap(_named("TabMachines"))
	_expect((_named("BrandLine") as Label).text == "Machines on this server", "and about the machines on their page")
	_expect(not _row(1).is_visible_in_tree() and _button(_window, "New machine") != null, "and back to the machines")
	await _close_screen()


# ---------------------------------------------------------------------------
# Two servers

func _second() -> void:
	_host = _case.call("at", "lamp")
	_case.call("go", _host, "garage")
	_case.call("second", _host)
	var first: Dictionary = _device("server")["ports"]["eth0"]
	_second_ip = str(first["ip"]).get_basename() + ".66"
	_case.call("into_switch", _host, "eth0", "server/eth0")
	await _open_screen()
	await _connect_to(str(first["ip"]))
	_expect(_named("Which").is_visible_in_tree(), "there is a choice between the two")
	await _choose(_named("Which"), 1)
	_expect(not bool(_window.get("connected")) and _reads(_window, "has no address yet"), "the new one has no address, and the window says where to give it one")
	_expect((_named("Which") as Button).text == str(_device(Hosting.SECOND)["name"]), "the new one is the one that is chosen: " + (_named("Which") as Button).text)
	_expect((_window.get("_address") as LineEdit).text == "", "and the old one's address is gone from the field")
	_show_all()
	_expect((_window.get("_address") as LineEdit).text == "" and _reads(_window, "has no address yet"), "nor does it come back by itself")
	await _tap(_button(_window, "Connect"))
	_expect((_named("Which") as Button).text == str(_device(Hosting.SECOND)["name"]) and _reads(_window, "has no address yet"), "Connect with nothing in the field says the same again")
	await _picture("5_no_address")

	_case.call("does", _host, SetServerAddressCommand.new(_second_ip, str(first["mask"]), str(_device("server")["gateway"]), Hosting.SECOND, "eth0"))
	_show_all()
	_expect((_window.get("_address") as LineEdit).text == _second_ip and _reads(_window, "has an address now"), "when it has been given one, it stands in the field")
	await _connect_to(_second_ip)
	_expect(str(_window.get("_at")) == Hosting.SECOND and (_named("Which") as Button).text == str(_device(Hosting.SECOND)["name"]), "the number leads to the new one: " + (_named("Which") as Button).text)
	await _tap(_button(_window, "New machine"))
	var port: Control = _window.find_child("Nic", true, false) as Control
	_expect(port != null and port.is_visible_in_tree(), "a machine on it goes through one of two ports")
	if port != null:
		await _choose(port, 1)
		_expect(str(_window.get("_nic")) == "eth1", "the other port can be chosen")
	await _picture("6_two_ports")
	await _the_choice_stays(str(first["ip"]))
	await _tap(_named("TabWatch"))
	_expect(_in(3, "From").visible, "a lamp can be asked for by either server")
	for id: int in range(1, Watch.MOST + 1):
		if _state(id) == "":
			_expect((_in(id, "From") as Button).text == str(_device(Hosting.SECOND)["name"]), "lamp %d is not used, and is offered to the server whose page this is: %s" % [id, (_in(id, "From") as Button).text])
	await _pick(3, "From", 1)
	await _pick(3, "Ask", 1)
	await _write(3, "To", str(first["ip"]))
	_fits("a row with every field")
	await _pick(3, "Ask", 0)
	await _wait(0.6)
	_asked = []
	await _tap(_in(3, "Save"))
	_expect(_asked.size() == 1 and str(_asked[0]["from"]) == Hosting.SECOND and _state(3) == Watch.OK, "the new one asks the old one: " + str(_asked))
	await _picture("7_new_asks_old")
	await _close_screen()


## The new one is chosen and does not answer: the list goes on saying the new one, like the address and the words below it.
func _the_choice_stays(first_ip: String) -> void:
	var old_name: String = str(_device("server")["name"])
	var new_name: String = str(_device(Hosting.SECOND)["name"])
	for code: String in ["VLAN_MISMATCH", "MACHINE_OFF"]:
		await _connect_to(first_ip)
		_expect(bool(_window.get("connected")) and (_named("Which") as Button).text == old_name, "on the page of the old one: " + (_named("Which") as Button).text)
		await _choose(_named("Which"), 1)
		_expect((_named("Which") as Button).text == new_name, "the new one is chosen before anybody has answered")
		_show_all()
		await _no_connect(code)
		_expect(not bool(_window.get("connected")) and _reads(_window, _second_ip), "%s: no page from %s" % [code, _second_ip])
		_expect((_named("Which") as Button).text == new_name and str(_window.get("_at")) == Hosting.SECOND, "%s: the list still says the new one: %s" % [code, (_named("Which") as Button).text])
		_expect((_window.get("_address") as LineEdit).text == _second_ip, code + ": and its address stands in the field")
		_show_all()
		_expect((_named("Which") as Button).text == new_name, code + ": also when the state comes again")
	# Typed instead of chosen, it is the same.
	(_window.get("_address") as LineEdit).text = first_ip
	await _no_connect("VLAN_MISMATCH")
	_expect((_named("Which") as Button).text == old_name, "the address of the old one, and the list says the old one: " + (_named("Which") as Button).text)
	await _connect_to(_second_ip)
	_expect(bool(_window.get("connected")) and (_named("Which") as Button).text == new_name, "and when it answers, its page is there")


# ---------------------------------------------------------------------------
# The computer

func _open_screen() -> void:
	_view = SubViewport.new()
	_view.size = SCREEN
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_screen = PcScreen.new()
	_screen.size = Vector2(SCREEN)
	_view.add_child(_screen)
	await _frames(6)
	_screen.set_features({"dns": true, "server": true})
	_show_all()
	_window = _screen.get("_server") as ServerWindow
	_window.note_requested.connect(func(id: String) -> void: _notes.append(id))
	_screen.watch_requested.connect(func(spec: Dictionary) -> void:
		_asked.append(spec)
		var reply: Dictionary = _host.submit(SetWatchCommand.new(int(spec["id"]), str(spec["from"]), str(spec["to"]), str(spec["ask"]), int(spec["port"]), str(spec["label"]), "pc1"))
		_show_all()
		_screen.show_watch_result(int(spec["id"]), reply))
	await _tap((_screen.get("_tasks") as Dictionary)["server"] as Control)


func _show_all() -> void:
	var state: Dictionary = _host.get_state()
	_screen.show_server(state["devices"]["server"] as Dictionary)
	_screen.show_second_server((state["devices"] as Dictionary).get(Hosting.SECOND, {}) as Dictionary)
	_screen.show_watches(state["firm"] as Dictionary)


func _close_screen() -> void:
	_view.queue_free()
	await _frames(4)


## What the host answers to Connect, with who answered at the end of the way there.
func _connect_to(ip: String) -> void:
	(_window.get("_address") as LineEdit).text = ip
	var is_second: bool = (_host.get_state()["devices"] as Dictionary).has(Hosting.SECOND) and ip == _second_ip
	_screen.show_server_connect({"code": "OK", "forward": [{"device": Hosting.SECOND if is_second else "server"}]})
	await _wait(0.9)


## What the host answers to Connect when the way there stops.
func _no_connect(code: String) -> void:
	_screen.show_server_connect({"code": code, "title": "No answer", "text": "Nothing came back.", "forward": []})
	await _wait(0.9)


## The page that is not shown has a tab like the other buttons: the same face, and the same black words. Grey words on a flat grey face are for
## what is switched off.
func _tab_can_be_clicked(tab: String, like: String) -> void:
	var other: Button = _named(tab) as Button
	var button: Button = _button_named(like)
	_expect(not other.disabled and other.get_theme_color("font_color").is_equal_approx(button.get_theme_color("font_color")), "%s has black words: %s" % [tab, other.get_theme_color("font_color")])
	var face: StyleBoxFlat = other.get_theme_stylebox("normal") as StyleBoxFlat
	var its: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
	_expect(face.bg_color.is_equal_approx(its.bg_color) and face.border_color.is_equal_approx(its.border_color), "%s has the face of a button" % tab)


## Also while its page is not the one that is shown.
func _button_named(text: String) -> Button:
	for button: Node in _window.find_children("*", "Button", true, false):
		if (button as Button).text == text:
			return button as Button
	return null


func _named(node_name: String) -> Control:
	return _window.find_child(node_name, true, false) as Control


func _row(id: int) -> Control:
	return _named("Lamp%d" % id)


func _in(id: int, node_name: String) -> Control:
	return _row(id).get_node(node_name) as Control


func _says(id: int, node_name: String) -> String:
	return (_in(id, node_name) as Label).text


## What the host says of a lamp, or "" for one that is free.
func _state(id: int) -> String:
	for one: Dictionary in _host.get_state()["firm"]["care"]["watches"]:
		if int(one["id"]) == id:
			return str(one["state"])
	return ""


func _device(id: String) -> Dictionary:
	return _host.get_state()["devices"][id] as Dictionary


func _pick(id: int, node_name: String, at: int) -> void:
	await _choose(_in(id, node_name), at)


## A list is opened, and one of its lines clicked.
func _choose(picker: Control, at: int) -> void:
	await _wait(0.6)
	await _tap(picker)
	var rows: Array = picker.get("_rows")
	_expect(at < rows.size(), "%s opens" % picker.name)
	if at >= rows.size():
		return
	var line: Rect2 = (rows[at] as Control).get_global_rect()
	_expect(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(line), "the whole list of %s is on the screen" % picker.name)
	await _tap(rows[at] as Control)


func _write(id: int, node_name: String, text: String) -> void:
	var edit: LineEdit = _in(id, node_name) as LineEdit
	await _tap(edit)
	edit.select_all()
	for letter: String in text.split(""):
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.keycode = OS.find_keycode_from_string(letter.to_upper())
		event.pressed = true
		_view.push_input(event)
	await _frames(2)


## Nothing lies on anything else or goes outside its row, and every word is whole.
func _fits(what: String) -> void:
	var bad: PackedStringArray = []
	for id: int in range(1, Watch.MOST + 1):
		var row: Control = _row(id)
		var parts: Array = row.get_children().filter(func(one: Node) -> bool: return (one as Control).visible and not (one is Label and (one as Label).text == ""))
		for i: int in parts.size():
			var part: Control = parts[i] as Control
			var box: Rect2 = part.get_global_rect()
			if not row.get_global_rect().grow(1.0).encloses(box):
				bad.append("%s of lamp %d is outside its row" % [part.name, id])
			for other: Control in parts.slice(i + 1):
				if box.grow(-1.0).intersects(other.get_global_rect().grow(-1.0)):
					bad.append("%s and %s of lamp %d" % [part.name, other.name, id])
			var label := part as Label
			if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF and label.get_line_count() > label.get_visible_line_count():
				bad.append("%s of lamp %d is cut off" % [part.name, id])
			var button := part as Button
			if button != null and not button.clip_text and button.get_minimum_size().x > button.size.x + 0.5:
				bad.append("the words on %s of lamp %d" % [part.name, id])
	_expect(bad.is_empty(), "everything has room, with %s: %s" % [what, ", ".join(bad)])


# ---------------------------------------------------------------------------
# Helpers

func _tap(control: Control) -> void:
	if control == null or not control.is_visible_in_tree():
		_expect(false, "something to press in the window")
		return
	for step: int in 3:
		var event: InputEventMouse = InputEventMouseMotion.new() if step == 0 else InputEventMouseButton.new()
		if step > 0:
			(event as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(event as InputEventMouseButton).pressed = step == 1
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		_view.push_input(event)
		await _frames(2)
	await _frames(4)


func _picture(picture: String) -> void:
	if DisplayServer.get_name() != "headless":
		await _frames(2)
		_view.get_texture().get_image().save_png(_out.path_join("%dx%d_%s.png" % [window_size.x, window_size.y, picture]))


func _reads(under: Node, text: String) -> bool:
	return under.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.is_visible_in_tree() and label.text.contains(text))


func _button(under: Node, text: String) -> Button:
	for button: Button in under.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _expect(so: bool, what: String) -> void:
	print(("ok    " if so else "FAIL  ") + what)
	if not so:
		_failed += 1
