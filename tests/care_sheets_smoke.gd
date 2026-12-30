extends "res://tests/screen_test.gd"
## What the clinic's autumn adds to the router's page, the shop's list, the label maker and the Server window, used with
## the mouse and the keyboard against a real host.
##   godot --headless --audio-driver Dummy --path . --script res://tests/care_sheets_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/care_sheets_smoke.gd -- out=C:/pictures size=3440x1440
## Ports between networks: while the host answers that it cannot be done yet, _ports_stand_in() plays the host for them.

const CaseCare := preload("res://tests/case_care.gd")
const ServerWindow := preload("res://ui/pc_screen/server_window.gd")
const STEP := 2

var window_size := Vector2i(1920, 1080)
var _out: String = "user://care_sheets"
var _case: RefCounted
var _host: GameHost
var _failed: int = 0
var _asked: Array = []
var _only: Dictionary = {}  # what _ports_stand_in() has been told


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
		elif arg.begins_with("size="):
			var parts: PackedStringArray = arg.trim_prefix("size=").split("x")
			window_size = Vector2i(parts[0].to_int(), parts[1].to_int())
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = window_size
	DirAccess.make_dir_recursive_absolute(_out)
	_case = CaseCare.new()
	var back := ColorRect.new()
	back.color = Color("2b2f33")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	_host = _case.call("at", 3)
	await _router()
	await _old_router()
	await _shop()
	await _label()
	await _server()
	for line: String in (_case.get("failures") as PackedStringArray):
		_expect(false, line)
	print("CARE_SHEETS %s, failed %d" % [str(window_size), _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------
# The router's page

func _router() -> void:
	var sheet := Router5Sheet.new()
	_put(sheet)
	sheet.set_features({"dhcp": true, "outside": true, "second": true, "nets": true, "log": true})
	var show: Callable = func() -> void: sheet.show_router(_device("router5"), _firm())
	sheet.password_requested.connect(func() -> void:
		_asked.append("password")
		var reply: Dictionary = _host.submit(SetPasswordCommand.new("router5"))
		show.call()
		sheet.show_result(reply))
	sheet.reach_requested.connect(func(from: int, to: int, on: bool) -> void:
		_asked.append([from, to, on])
		var reply: Dictionary = _host.submit(SetReachCommand.new("router5", from, to, on))
		show.call()
		sheet.show_result(reply))
	sheet.reach_ports_requested.connect(func(from: int, to: int, ports: Array) -> void:
		_asked.append([from, to, ports])
		var reply: Dictionary = _host.submit(SetReachPortsCommand.new("router5", from, to, ports))
		show.call()
		sheet.show_result(reply))
	sheet.log_requested.connect(func() -> void: _asked.append("log"))
	sheet.note_requested.connect(func(id: String) -> void: _asked.append(id))
	show.call()
	await _frames(40)
	_expect(_reads(sheet, "Everybody in Office can open it") and _reads(sheet, "The other networks can't get to it."), "it says who can open the page")
	await _press(sheet, "About this page")
	_expect(_asked == ["router_page"] and FileAccess.file_exists("res://data/notes/router_page.json"), "the note about the page")
	await _picture("router_1_inside")
	if not _reads(sheet, "Password: one of its own."):
		_asked = []
		for one: Array in [["", "too short"], ["kort", "too short"], ["password", "first that anybody"], ["12345678", "first that anybody"]]:
			(sheet.get("_page_word") as LineEdit).text = one[0]
			await create_timer(0.6).timeout  # sooner than that is the same click
			await _press(sheet, "Change the password")
			_expect(_asked == [] and _reads(sheet, one[1]), "nobody gets away with \"%s\"" % one[0])
		await _picture("router_2_password_refused")
		(sheet.get("_page_word") as LineEdit).text = "Planka 3 meter 90"
		await create_timer(0.6).timeout
		await _press(sheet, "Change the password", true)
		_expect(_asked == ["password"], "a double click asks once")
		_expect(_reads(sheet, "Planka 3 meter 90".replace(" ", "\u00a0")) and _reads(sheet, "piece of paper"), "what was typed stands on the paper, and where that is")
	_expect(_device("router5")["password"] == "own" and _reads(sheet, "Password: one of its own.") and _button(sheet, "Change the password") == null, "the router has a password of its own, and the button is gone")
	await _picture("router_2_password")
	await _press(sheet, "From outside")
	await _frames(20)
	_expect(_reads(sheet, "The list was printed on"), "the log is mentioned")
	_asked = []
	await _press(sheet, "Look at the list")
	_expect(_asked == ["log"], "the way to the list")
	await _picture("router_3_outside")
	await _press(sheet, "Networks")
	await _frames(20)
	_expect(sheet.pair_button(1, 2).text == "every port" and sheet.pair_button(2, 1).text == "nothing", "what gets through is said: " + sheet.pair_button(1, 2).text)
	await _picture("router_4_networks")
	await _ports(sheet)
	sheet.queue_free()
	await _frames(4)


func _ports(sheet: Router5Sheet) -> void:
	_asked = []
	await _click(_middle(sheet.pair_button(2, 1)))
	await _frames(10)
	_expect(_reads(sheet, "What gets through from Servers to Office"), "the button opens the choice")
	# A click this soon after the last one is taken as the second half of a double click.
	await _wait(0.5)
	await _press(sheet, "Save")
	_expect(_asked.is_empty() and _reads(sheet, "Nothing changed."), "nothing chosen, nothing asked")
	_expect(root.gui_get_focus_owner() == sheet.pair_button(2, 1), "and the keyboard is back where it was")
	# By keyboard from here.
	await _key(KEY_ENTER)
	await _type("70000")
	await _key(KEY_ENTER)
	_expect(_asked.is_empty() and _reads(sheet, "There is no port 70000"), "a port that does not exist")
	await _picture("router_5_wrong_port")
	await _wipe()
	await _key(KEY_ENTER)
	_expect(_asked.is_empty() and _reads(sheet, "Type at least one port"), "no port at all")
	await _type("tcp")
	await _key(KEY_ENTER)
	_expect(_asked.is_empty() and _reads(sheet, "\"TCP\" is not a port"), "a word without a number")
	await _wipe()
	await _type("443, udp 53")
	await _key(KEY_ENTER)
	_expect(_asked == [[2, 1, [{"proto": "tcp", "port": 443}, {"proto": "udp", "port": 53}]]], "the ports are asked for: " + str(_asked))
	var has_it: bool = not ((_net(2).get("only", {})) as Dictionary).is_empty()
	if not has_it:
		_expect(_reads(sheet, str(_host.submit(SetReachPortsCommand.new("router5", 2, 1, [{"proto": "tcp", "port": 443}]))["text"])), "the host's no is shown")
		await _picture("router_6_refused")
	else:
		# What the host took closed the choice, so it is opened again to be left by Esc.
		await _wait(0.5)
		await _click(_middle(sheet.pair_button(2, 1)))
		await _frames(10)
		_expect(_reads(sheet, "What gets through from Servers to Office"), "the choice opens again")
	await _key(KEY_ESCAPE)
	_expect(sheet.is_open and not _reads(sheet, "What gets through from Servers"), "Esc leaves the choice, not the page")
	if not has_it:
		await _ports_stand_in(sheet)


## The answers the contract speaks of, until the host gives them itself.
func _ports_stand_in(sheet: Router5Sheet) -> void:
	for connected: Dictionary in sheet.reach_ports_requested.get_connections() + sheet.reach_requested.get_connections():
		(connected["signal"] as Signal).disconnect(connected["callable"])
	var show: Callable = func() -> void:
		var device: Dictionary = _device("router5")
		for net: Dictionary in device["nets"]:
			for pair: Array in _only:
				if pair[0] == int(net["id"]) and _only[pair] is Array:
					net["only"] = {str(pair[1]): _only[pair]}
				elif pair[0] == int(net["id"]):
					net["reach"] = [pair[1]] if _only[pair] else []
		sheet.show_router(device, _firm())
	sheet.reach_ports_requested.connect(func(from: int, to: int, ports: Array) -> void:
		_asked.append([from, to, ports])
		_only[[from, to]] = ports if not ports.is_empty() else false
		show.call()
		sheet.show_result({"ok": true}))
	sheet.reach_requested.connect(func(from: int, to: int, on: bool) -> void:
		_asked.append([from, to, on])
		_only[[from, to]] = on
		show.call()
		sheet.show_result({"ok": true}))
	await _click(_middle(sheet.pair_button(2, 1)))
	await _type("80 443, udp 53, 21, 22, 443")
	await _press(sheet, "Save", true)
	_expect(sheet.pair_button(2, 1).text == "only TCP 80, TCP 443, UDP 53 and 2 more" and sheet.reach_box(2, 1).button_pressed, "spaces and doubles are understood: " + sheet.pair_button(2, 1).text)
	await _picture("router_7_ports")
	_asked = []
	await _click(_middle(sheet.reach_box(2, 1)))
	_expect(sheet.pair_button(2, 1).text == "nothing", "the cross off is nothing, ports and all: " + str(_asked))
	await _click(_middle(sheet.pair_button(2, 1)))
	await _press(sheet, "Everything")
	await _press(sheet, "Save")
	_expect(sheet.pair_button(2, 1).text == "every port", "everything: " + str(_asked))
	await _press(sheet, "Inside")
	await _frames(20)
	_expect(_reads(sheet, "Servers can as well"), "and now the servers get to the page")


## Before the autumn nothing of this is there.
func _old_router() -> void:
	var sheet := Router5Sheet.new()
	_put(sheet)
	sheet.set_features({"dhcp": true, "outside": true, "second": true, "nets": true})
	var device: Dictionary = _device("router5")
	device.erase("password")
	var firm: Dictionary = _firm()
	firm.erase("care")
	sheet.show_router(device, firm)
	await _frames(30)
	_expect(not _reads(sheet, "Who can open this page") and _button(sheet, "Change the password") == null, "the old page has no password")
	await _press(sheet, "Networks")
	await _frames(20)
	_expect(sheet.pair_button(1, 2) == null and _button(sheet, "About rules by port") == null, "and no ports between networks")
	await _press(sheet, "From outside")
	await _frames(10)
	_expect(_button(sheet, "Look at the list") == null, "and no log")
	await _picture("router_8_before")
	sheet.queue_free()
	await _frames(4)


# ---------------------------------------------------------------------------
# The shop

func _shop() -> void:
	var sheet := ShopSheet.new()
	_put(sheet)
	var show: Callable = func() -> void: sheet.show_list(OutWork.read_file("res://data/shop.json"), _firm())
	sheet.order_requested.connect(func(item: String) -> void:
		_asked.append(item)
		var reply: Dictionary = _host.submit(OrderItemCommand.new(item))
		show.call()
		sheet.show_result(reply))
	sheet.order_to_requested.connect(func(item: String, site: String) -> void:
		_asked.append([item, site])
		var reply: Dictionary = _host.submit(OrderItemCommand.new(item, site))
		show.call()
		sheet.show_result(reply))
	show.call()
	sheet.open_sheet()
	await _frames(40)
	_expect(_reads(sheet, "A disk in a case of its own") and _reads(sheet, "autumn 2008"), "the list opens on the clinic, in the autumn")
	await _picture("shop_1_clinic")
	var garage: Button = _button(sheet, "garage", true)
	_expect(garage != null, "there is a way to the garage's list")
	if garage != null:
		await _click(_middle(garage))
		await _frames(10)
		_expect(not _reads(sheet, "A disk in a case of its own"), "the disks are not on the garage's list")
		await _picture("shop_2_garage")
		await _click(_middle(_button(sheet, "kvarnbacken", true)))
		await _frames(10)
	_expect(_order_button(sheet, "r5_attic") == null, "in this save the old router went to the office, so it is not offered here")
	# The same firm, had it bought a router for the office instead.
	for order: Dictionary in _host._sim.firm._orders:
		if str(order["item"]) == "r5_attic":
			order["item"] = "r5"
	show.call()
	await _frames(10)
	await _picture("shop_2_attic")
	_expect(sheet.get("_paper").get_global_rect().end.y < 1078.0, "the whole list is on the screen")
	_asked = []
	var money: int = int(_firm()["money"])
	for item: String in ["disk_usb", "r5_attic"]:
		var button: Button = _order_button(sheet, item)
		_expect(button != null, "%s can be had" % item)
		if button != null:
			await _wait(0.6)
			await _click(_middle(button), true)
			await _frames(10)
	_expect(_asked == [["disk_usb", "clinic"], ["r5_attic", "clinic"]], "each is asked for once: " + str(_asked))
	_expect(int(_firm()["money"]) == money - 690, "the disk costs 690 kr, the old router nothing")
	_expect(_reads(sheet, "our old R5 is there"), "the old router is at the clinic")
	_expect(_order_button(sheet, "r5w") == null, "one router is enough")
	await _picture("shop_3_bought")
	sheet.queue_free()
	await _frames(4)


func _order_button(sheet: Node, item: String) -> Button:
	for button: Button in sheet.find_children("*", "Button", true, false):
		if str(button.get_meta("item", "")) == item and button.is_visible_in_tree() and not button.disabled:
			return button
	return null


# ---------------------------------------------------------------------------
# The label maker

func _label() -> void:
	_case.call("go", _host, "clinic")
	var sheet := LabelSheet.new()
	_put(sheet)
	sheet.label_requested.connect(func(label: String, phone: String) -> void:
		_asked.append([label, phone])
		var reply: Dictionary = _host.submit(PutLabelCommand.new(label, phone))
		sheet.show_label(_host.get_state())
		sheet.show_result(reply))
	sheet.show_label(_host.get_state())
	await _frames(40)
	await _picture("label_1_empty")
	_asked = []
	await _click(sheet.place_of("print"))
	_expect(sheet.said() != "" and _up_there().is_empty(), "an empty label is answered: " + sheet.said())
	# The maker's own keys.
	for key: String in ["I", "T", "back", "T", "space", "Å", "&", "B"]:
		await _click(sheet.place_of(key))
	_expect(sheet.field("name").text == "IT Å&B", "its keys type: " + sheet.field("name").text)
	await _key(KEY_ENTER)
	_expect(sheet.field("phone").has_focus(), "Enter goes to the number")
	await _type("ring me")
	await _key(KEY_ENTER)
	_expect(_up_there().is_empty() and sheet.said() != "", "letters are no number: " + sheet.said())
	await _picture("label_2_no_number")
	await _wipe()
	await _type("0701740614")
	await _wait(0.6)
	await _key(KEY_ENTER)
	await _wait(0.8)
	_expect(not _up_there().is_empty() and not bool(_care()["label_right"]) and sheet.said().contains(str(_care()["phone"])), "a wrong number goes up, and it is said: " + sheet.said())
	await _picture("label_3_wrong_number")
	await _wipe()
	await _type(str(_care()["phone"]))
	sheet.field("name").text = "WWWWWWWWWWWWWWWWWWWWWWWWWWWW"
	_asked = []
	await _click(sheet.place_of("print"), true)
	await _wait(0.8)
	_expect(_asked.size() == 1 and bool(_care()["label_right"]), "a double click prints one, and the number is ours")
	await _picture("label_4_longest")
	sheet.field("name").grab_focus()
	await _type("W")
	_expect(sheet.said().contains("28"), "the longest line is full: " + sheet.said())
	await _wipe()
	await _type(str(_firm()["name"]))
	await _wait(0.6)
	await _click(sheet.place_of("print"))
	await _wait(0.8)
	await _picture("label_5_ours")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect(not sheet.is_open, "Esc puts it away")
	sheet.show_label(_host.get_state())
	await _frames(30)
	_expect(sheet.is_open and sheet.said() == "" and sheet.field("name").text == str(_firm()["name"]), "taken out again it is as it was left")
	sheet.queue_free()
	await _frames(4)


func _up_there() -> Dictionary:
	return _care()["label"]


# ---------------------------------------------------------------------------
# The Server window

func _server() -> void:
	_case.call("go", _host, "garage")
	var view := SubViewport.new()
	view.size = Vector2i(1280, 1024)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var screen := PcScreen.new()
	screen.size = Vector2(1280, 1024)
	view.add_child(screen)
	await _frames(6)
	screen.set_features({"dns": true, "server": true})
	screen.set_customers(ServerWindow.owners([{"id": "micke", "name": "Micke"}], _firm()))
	screen.show_server(_device("server"))
	var window: ServerWindow = screen.get("_server")
	var reply: Callable = func(answer: Dictionary) -> void:
		screen.show_server(_device("server"))
		screen.show_server_result(answer)
	screen.machine_create_requested.connect(func(spec: Dictionary) -> void:
		_asked.append(spec)
		reply.call(_host.submit(CreateMachineCommand.new(spec["name"], int(spec["memory"]), int(spec["disk"]), spec["system"], spec["ip"], spec["mask"], spec["gateway"], spec["customer"]))))
	(window.get("_address") as LineEdit).text = str(_case.call("address", _host, "server"))
	await _tap_in(view, (screen.get("_tasks") as Dictionary)["server"])
	screen.show_server_connect({"code": "OK"})
	await _wait(0.6)
	_asked = []
	await _tap_in(view, _button(window, "New machine"))
	var picker: Button = window.get("_for")
	await _tap_in(view, picker)
	var rows: Array = picker.get("_rows")
	var at: int = (window.call("_choices") as Array).find_custom(func(one: Dictionary) -> bool: return one["id"] == "clinic")
	_expect(at == rows.size() - 1 and at > 0, "the clinic is last on the list of whom it can be for")
	_view_picture(view, "server_1_for")
	await _tap_in(view, rows[at])
	_expect(picker.text == "The clinic", "it can be chosen: " + picker.text)
	var edits: Dictionary = window.get("_edits")
	for typed: Array in [["name", "records"], ["ip", "192.168.10.20"], ["mask", "255.255.255.0"], ["gateway", "192.168.10.1"]]:
		(edits[typed[0]] as LineEdit).text = typed[1]
	await _wait(0.6)
	_view_picture(view, "server_2_form")
	await _tap_in(view, _button(window, "Make it"))
	_expect(_asked.size() == 1 and str(_asked[0]["customer"]) == "clinic", "the host is asked for the clinic's machine: " + str(_asked))
	await _frames(6)
	_expect(_reads(window, "The clinic"), "and it is on the list as the clinic's")
	_view_picture(view, "server_3_list")
	await _wait(0.6)
	await _tap_in(view, (window.get("_rows") as Control).get_child((_device("server")["machines"] as Array).size() - 1))
	await _tap_in(view, _button(window, "Delete"))
	_expect(_reads(window, "It is the clinic's."), "to delete it is a question about their copies")
	_view_picture(view, "server_4_delete")


func _view_picture(view: SubViewport, name: String) -> void:
	if DisplayServer.get_name() != "headless":
		view.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _tap_in(view: SubViewport, control: Control) -> void:
	if control == null:
		_expect(false, "something to press in the window")
		return
	for step: int in 3:
		var event: InputEventMouse = InputEventMouseMotion.new() if step == 0 else InputEventMouseButton.new()
		if step > 0:
			(event as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(event as InputEventMouseButton).pressed = step == 1
		event.position = _middle(control)
		event.global_position = event.position
		view.push_input(event)
		await _frames(2)
	await _frames(4)


# ---------------------------------------------------------------------------
# Helpers

func _put(sheet: Sheet) -> void:
	sheet.left_room = 368.0
	root.add_child(sheet)


func _firm() -> Dictionary:
	return (_host.get_state()["firm"] as Dictionary).duplicate(true)


func _care() -> Dictionary:
	return _firm()["care"]


func _device(id: String) -> Dictionary:
	return (_host.get_state()["devices"][id] as Dictionary).duplicate(true)


func _net(id: int) -> Dictionary:
	return (_device("router5")["nets"] as Array).filter(func(net: Dictionary) -> bool: return int(net["id"]) == id)[0]


func _reads(under: Node, text: String) -> bool:
	return under.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.is_visible_in_tree() and label.text.contains(text))


func _button(under: Node, text: String, part: bool = false) -> Button:
	for button: Button in under.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and (button.text == text or (part and button.text.to_lower().contains(text))):
			return button
	return null


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## A button by its words, or a tab.
func _press(under: Node, text: String, twice: bool = false) -> void:
	var button: Button = _button(under, text)
	if button != null:
		await _click(_middle(button), twice)
		return
	for bar: TabBar in under.find_children("*", "TabBar", true, false):
		for tab: int in bar.tab_count:
			if bar.is_visible_in_tree() and bar.get_tab_title(tab) == text:
				await _click(bar.get_global_rect().position + bar.get_tab_rect(tab).get_center())
				return
	_expect(false, "there is a button called " + text)


func _type(text: String) -> void:
	for letter: String in text.split(""):
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.keycode = OS.find_keycode_from_string(letter.to_upper())
		event.pressed = true
		root.push_input(event)
	await _frames(2)


func _wipe() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.ctrl_pressed = true
	event.command_or_control_autoremap = true
	event.pressed = true
	root.push_input(event)
	await _key(KEY_BACKSPACE)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _expect(so: bool, what: String) -> void:
	print(("ok    " if so else "FAIL  ") + what)
	if not so:
		_failed += 1


## `where` is in the design's units, as the sheet gives it.
func _move(where: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	root.push_input(event)
	await _frames(3)


func _click(where: Vector2, twice: bool = false) -> void:
	await _move(where)
	for time: int in 2 if twice else 1:
		for pressed: bool in [true, false]:
			await _mouse(where, MOUSE_BUTTON_LEFT, pressed, time == 1)
	await _frames(2)


func _mouse(where: Vector2, index: MouseButton, pressed: bool, second: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	event.double_click = second and pressed
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	root.push_input(event)
	await _frames(1)


func _wheel(where: Vector2, times: int) -> void:
	for _time: int in times:
		for pressed: bool in [true, false]:
			await _mouse(where, MOUSE_BUTTON_WHEEL_DOWN, pressed)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)
		await _frames(2)
	await _frames(STEP)


func _frames(count: int) -> void:
	for _frame: int in count:
		await process_frame


func _picture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
