extends "res://tests/screen_test.gd"
## Copies and Patients on the reception computer, used with the mouse against a real host on the third evening. With out= it takes pictures, also
## from the chair at the desk in both screen shapes.
##   godot --audio-driver Dummy --path . --script res://tests/care_windows_smoke.gd -- out=C:/pictures room

const PIXELS := Vector2i(1280, 1024)

var _case: RefCounted
var _host: GameHost
var _view: SubViewport
var _screen: PcScreen
var _window: CareWindow
var _out: String = ""
var _failed: int = 0
var _passed: int = 0
var _why: Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _check(is_so: bool, what: String) -> void:
	if is_so:
		_passed += 1
	else:
		_failed += 1
		print("  not so: " + what)


func _run() -> void:
	_case = (load("res://tests/case_care.gd") as GDScript).new()
	_host = _case.call("at", 3)
	_case.call("drive_to_clinic", _host)
	_view = SubViewport.new()
	_view.size = PIXELS
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_screen = _new_screen(_view)
	_window = _attach(_screen)
	await _settle(0.2)
	await _picture("00_desktop")
	await _click(_task("copies"))
	_check(_window.visible, "the button on the task bar opens Copies")
	await _picture("01_first")
	_check(_shown() == [], "nothing can be done with a disk in a drawer (%s)" % str(_shown()))
	_case.call("say", _host, "birgitta", "copy/disk")
	_tell(_window)
	_check(_shown() == ["back"], "the disk is on the desk: a page can be put back (%s)" % str(_shown()))
	await _click(_button("back"))
	await _picture("02_reading")
	await _settle(1.3)
	_check(_message().contains("14 August 2006"), "it says from when: " + _message())
	await _picture("03_old_page_back")
	await _click(_button("open_page"))
	_check(_window.patients.visible and not _window.visible, "Open the page goes to Patients")
	await _picture("04_patient_old")
	await _click(_task("copies"))
	# A place that is not there yet.
	await _row(1)
	_check(_button("set").disabled, "a disk that is not bought cannot be used")
	await _picture("05_disk_to_buy")
	await _row(4)
	_check(_button("set").disabled, "nor a machine that is not made")
	await _picture("06_no_machine")
	await _row(3)
	await _click(_button("set"))
	_check((_care()["copies"] as Array).size() == 1, "the treatment room is used")
	_check(_shown() == ["now", "stop"], "a copy can be made, and nothing put back before that (%s)" % str(_shown()))
	await _picture("07_used")
	# Its cable is out.
	var socket: String = _host._sim.peer_of("k_treat/eth0")
	_case.call("unplug", _host, "k_treat/eth0")
	_tell(_window)
	await _click(_button("now"))
	await _settle(1.3)
	_check(_shown().has("why"), "when it does not get there it can be asked why")
	await _picture("08_stopped")
	await _click(_button("why"))
	_check(_why.size() == 1 and str(_why[0]["code"]) != "OK", "Why shows the trace")
	_case.call("cable", _host, "k_treat/eth0", socket)
	_tell(_window)
	await _click(_button("now"))
	await _click(_button("now"), true)
	await _settle(1.3)
	_check((_care()["copies"][0]["nights"] as Array).size() == 1 and _message().contains("1 914"), "it is made: " + _message())
	await _click(_button("back"))
	await _settle(1.3)
	_check(int(_care()["copies"][0]["tried_back"]) >= 0, "a page is back")
	await _picture("09_page_back")
	await _click(_button("open_page"))
	await _picture("10_patient_new")
	await _click(_task("copies"))
	await _click(_button("stop"))
	await _picture("11_stop")
	_check(_shown() == ["stop_yes", "stop_no"], "it asks first")
	await _click(_button("stop_no"))
	_check((_care()["copies"] as Array).size() == 1, "no keeps it")
	await _click(_button("stop"))
	await _click(_button("stop_yes"))
	_check((_care()["copies"] as Array).is_empty(), "yes stops it")
	await _many_nights()
	if OS.get_cmdline_user_args().has("room"):
		await _from_the_chair()
	print("CARE_WINDOWS %s  %d passed, %d failed" % ["OK" if _failed == 0 else "FAILED", _passed, _failed])
	quit(0 if _failed == 0 else 1)


## Our server, fourteen nights, three weeks later. Then the rule is gone, and it stops.
func _many_nights() -> void:
	_case.call("go", _host, "garage")
	var vm: String = str(_case.call("does", _host, CreateMachineCommand.new("Tandkopior", 128, 20, "barkbat", "192.168.10.20", "255.255.255.0", "192.168.10.1", "clinic"))["machine_id"])
	_case.call("does", _host, SetMachinePowerCommand.new(vm, true))
	_host._sim.firm.clock = GameDate.minutes_of("17:00")
	_case.call("go", _host, "clinic")
	_tell(_window)
	await _row(5)
	await _click(_button("set"))
	await _click(_button("now"))
	await _settle(1.3)
	var lines: String = (_window.get("_lines") as RichTextLabel).get_parsed_text()
	_check(_message() == "No copy was made." and lines.contains("Mickes"), "it ends up at Micke's, and says so once: %s / %s" % [_message(), lines])
	await _picture("12_wrong_machine")
	_case.call("go", _host, "garage")
	var no: int = int(_case.call("does", _host, AddRuleCommand.new("router5", _case.call("rule", 2222, "192.168.10.20", {"to_port": 22, "from": "203.0.113.71"})))["rule_id"])
	_host._sim.firm.clock = GameDate.minutes_of("17:00")
	_case.call("go", _host, "clinic")
	_tell(_window)
	await _picture("13_computer_off_at_night")
	_host._sim.firm.care.evenings = "night"
	for _day: int in 9:
		_case.call("end_day", _host)
	_case.call("drive_to_clinic", _host)
	_tell(_window)
	await _picture("14_nights")
	_check(_shown() == ["now", "back", "stop"], "all that can be done (%s)" % str(_shown()))
	_case.call("go", _host, "garage")
	_case.call("does", _host, RemoveRuleCommand.new("router5", no))
	_case.call("end_day", _host)
	_case.call("drive_to_clinic", _host)
	_tell(_window)
	await _picture("15_missed")


func _new_screen(into: Node) -> PcScreen:
	var screen := PcScreen.new()
	screen.host_name = "reception"
	screen.position = Vector2(20, 20)
	screen.size = Vector2(PIXELS) - Vector2(40, 40)
	into.add_child(screen)
	return screen


func _attach(screen: PcScreen) -> CareWindow:
	screen.set_features({"dns": true, "auto": true})
	screen.set_config("192.168.1.100", "255.255.255.0", "192.168.1.1", true, "192.168.1.1", true)
	var window: CareWindow = CareWindow.attach(screen)
	window.set_requested.connect(func(to: String, keeps: int) -> void: _send(window, SetCopyCommand.new("k_rec", to, keeps)))
	window.stop_requested.connect(func(id: int) -> void: _send(window, StopCopyCommand.new(id)))
	window.now_requested.connect(func(id: int) -> void: _send(window, CopyNowCommand.new(id)))
	window.back_requested.connect(func(id: int) -> void: _send(window, TryCopyBackCommand.new(id)))
	window.why_requested.connect(func(result: Dictionary) -> void: _why.append(result))
	_tell(window)
	return window


func _send(window: CareWindow, command: NetCommand) -> void:
	var reply: Dictionary = _host.submit(command)
	_tell(window)
	window.show_result(reply)


func _care() -> Dictionary:
	return _host.get_state()["firm"]["care"]


func _tell(window: CareWindow) -> void:
	window.show_state(_care(), int(_host.get_state()["firm"]["day"]))


func _task(key: String) -> Button:
	return (_window.get("_tasks") as Dictionary)[key]


func _button(key: String) -> Button:
	return (_window.get("_buttons") as Dictionary)[key]


func _message() -> String:
	return (_window.get("_message") as Label).text


func _shown() -> Array:
	var out: Array = []
	for key: String in _window.get("_buttons"):
		if _button(key).visible:
			out.append(key)
	return out


func _row(index: int) -> void:
	var table: Control = _window.get("_table")
	await _press(table.global_position + Vector2(200, CareWindow.HEAD_ROW + CareWindow.ROW * (float(index) + 0.5)))


func _click(control: Control, at_once: bool = false) -> void:
	_check(at_once or control.is_visible_in_tree(), "%s can be seen" % str(control.get("text")))
	await _press(control.get_global_rect().get_center(), at_once)


func _press(at: Vector2, at_once: bool = false) -> void:
	if not at_once:
		await create_timer(0.47).timeout
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		_view.push_input(click, true)
	await process_frame


func _settle(seconds: float = 0.05) -> void:
	await create_timer(seconds).timeout
	await process_frame


func _picture(name: String) -> void:
	if _out == "":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join(name + ".png"))


## The same windows on the monitor in the clinic, from the chair.
func _from_the_chair() -> void:
	for shape: Vector2i in [Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		var view := SubViewport.new()
		view.size = shape
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var room: Node3D = (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as Node3D
		view.add_child(room)
		await process_frame
		var monitor: MonitorScreen = null
		for node: Node in room.find_children("*", "Node3D", true, false):
			if node is MonitorScreen and (node as MonitorScreen).device_id == "k_rec":
				monitor = node
		var camera := Camera3D.new()
		camera.fov = monitor.sit_fov
		camera.near = 0.03
		camera.environment = room.get("environment") as Environment
		view.add_child(camera)
		camera.global_transform = monitor.sit_view()
		camera.current = true
		GraphicsPresets.apply("High", camera.environment, view)
		room.call("set_day", 224)
		var window: CareWindow = _attach(monitor.screen)
		window.open("copy_many")
		await _settle(2.0)
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(_out.path_join("chair_%d_copies.png" % shape.x))
		window.patients.put_back(CopyWork.old_day(), true, "Viktor's disk")
		(window.get("_tasks") as Dictionary)["patients"].pressed.emit()
		await _settle(0.6)
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(_out.path_join("chair_%d_patients.png" % shape.x))
		view.queue_free()
		await process_frame
