extends "res://tests/screen_test.gd"
## The computer's own firewall, the task bar with four programs on it, the yellow box and the list of patients that turns, used with the mouse.
##   godot --headless --audio-driver Dummy --path . --script res://tests/night_windows_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/night_windows_smoke.gd -- out=C:/pictures

const NEAR := "192.168.1.0/24"
const OPEN := {"proto": "tcp", "port": 8400, "from": "near"}

var _view: SubViewport
var _screen: PcScreen
var _out: String = ""
var _failed: int = 0
var _passed: int = 0
var _asked: Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	# The clinic's, the school's, and the one with a tube.
	for pixels: Vector2i in [Vector2i(1280, 1024), Vector2i(1024, 768), Vector2i(1228, 894)]:
		await _new_screen(pixels, "reception")
		await _slots()
		await _guard(pixels)
	await _new_screen(Vector2i(1280, 1024), "pc-1")
	await _beside_server()
	await _new_screen(Vector2i(1280, 1024), "SAGHUS")
	await _yellow()
	await _new_screen(Vector2i(1280, 1024), "reception")
	await _sick()
	await _restore()
	print("NIGHT_WINDOWS %s  %d passed, %d failed" % ["OK" if _failed == 0 else "FAILED", _passed, _failed])
	quit(0 if _failed == 0 else 1)


func _new_screen(pixels: Vector2i, called: String) -> void:
	if _view != null:
		_view.queue_free()
		await process_frame
	_view = SubViewport.new()
	_view.size = pixels
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_screen = PcScreen.new()
	_screen.host_name = called
	_screen.size = Vector2(pixels)
	_view.add_child(_screen)
	await _frames(3)


# ---------------------------------------------------------------------------

func _slots() -> void:
	for key: String in ["firewall", "copies", "updates", "patients"]:
		var button: Button = _screen._button(key, Rect2())
		_screen.hang_task(key, button, 170.0)
	_check(_apart(), "four buttons on the task bar do not meet")
	var before: Rect2 = _screen.task_slot("firewall", 170.0)
	_check(before == _screen.task_slot("firewall", 170.0), "asked again it is the same place")
	_screen.show_task("updates", false)
	_check(_screen.task_slot("firewall", 170.0).position.x < before.position.x and _apart(), "one that is hidden takes no room")
	for key: String in ["firewall", "copies", "updates", "patients"]:
		_screen.drop_task(key)
	await _frames(2)


func _beside_server() -> void:
	_screen.set_features({"dns": true, "mail": true, "server": true})
	_screen.hang_task("updates", _screen._button("Updates", Rect2()), 150.0)
	_screen.set_guard({"patch": 2, "restart": false, "guard": {"on": true, "open": []}}, NEAR)
	await _frames(3)
	_check(_apart(), "nor beside the buttons that come with the Server window")
	await _picture("slots_server")


## No button on the task bar lies over another, or over the clock.
func _apart() -> bool:
	var end: float = 0.0
	var all: Array = (_screen.get("_task_bar") as Control).get_children().filter(func(child: Node) -> bool: return child is Button and (child as Button).visible)
	all.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	for button: Button in all:
		if button.position.x < end - 0.5:
			return false
		end = button.position.x + button.size.x
	return end <= _screen.size.x - 74.0


func _guard(pixels: Vector2i) -> void:
	var device: Dictionary = {"patch": 1, "restart": false, "guard": {"on": false, "open": []}}
	_screen.set_guard(device, NEAR)
	_check(_screen.guard_window() == null, "without the second update there is no firewall")
	device["patch"] = 2
	device["restart"] = true
	_screen.set_guard(device, NEAR)
	_check(_screen.guard_window() == null, "nor before the restart")
	device["restart"] = false
	device["guard"] = {"on": true, "open": []}
	_screen.set_guard(device, NEAR)
	var window: GuardWindow = _screen.guard_window()
	_asked = []
	for one: Array in [[_screen.guard_requested, "save"], [_screen.guard_undo_requested, "undo"], [_screen.note_requested, "note"]]:
		if one[1] == "save":
			(one[0] as Signal).connect(func(on: bool, open: Array) -> void: _asked.append([on, open]))
		elif one[1] == "undo":
			(one[0] as Signal).connect(func() -> void: _asked.append("undo"))
		else:
			(one[0] as Signal).connect(func(id: String) -> void: _asked.append(id))
	await _click(window.get("_task"))
	_check(window.visible and Rect2(Vector2.ZERO, _screen.size).encloses(window.get_rect()), "it opens, and is on the screen")
	await _picture("guard_%d_0" % pixels.x)
	# What is wrong is said, and nothing is asked.
	await _click(_button(window, "add"))
	_check(_said(window) != "", "no port: " + _said(window))
	(window.get("_port") as LineEdit).text = "70000"
	await _click(_button(window, "add"))
	_check(window.as_shown()["open"] == [], "a port that does not exist is not added")
	(window.get("_port") as LineEdit).text = "8400"
	await _click((window.get("_from") as Dictionary)["near"])
	await _click(_button(window, "add"), true)
	_check(window.as_shown()["open"] == [OPEN], "a double click adds one: %s" % str(window.as_shown()))
	_check(_asked.is_empty(), "nothing is asked before Save")
	# The state comes while it is being changed.
	_screen.set_guard(device, NEAR)
	_check(window.as_shown()["open"] == [OPEN], "what has not been saved is left alone")
	await _click(_button(window, "save"))
	_check(_asked == [[true, [OPEN]]], "Save asks once: %s" % str(_asked))
	device["guard"] = {"on": true, "open": [{"proto": "tcp", "port": 8400.0, "from": "near"}]}
	_screen.set_guard(device, NEAR)
	_screen.show_guard_result({"ok": true})
	_check(_said(window) == "Saved.", "and it says so")
	_asked = []
	await _click(_button(window, "save"))
	_check(_asked.is_empty(), "nothing changed, nothing asked")
	await _click((window.get("_choice") as Dictionary)["off"])
	_check(window.as_shown() == {"on": false, "open": [OPEN]}, "off keeps the list")
	await _click(_button(window, "cancel"))
	_check(not window.visible and window.as_shown()["on"], "Cancel puts back what was there")
	for i: int in 6:
		(device["guard"]["open"] as Array).append({"proto": "udp", "port": 0 if i == 0 else 60000 + i, "from": "203.200.213.%d" % (110 + i) if i % 2 == 0 else "near"})
	_screen.set_guard(device, NEAR)
	await _click(window.get("_task"))
	_screen.show_guard_result({"ok": false, "text": "Each line needs TCP or UDP, a port number from 1 to 65535 or all of them, and who it lets in."})
	await _picture("guard_%d_7" % pixels.x)
	await _click(_button(window, "undo"))
	_check(_asked.is_empty(), "it asks before the update is taken off")
	await _click(_button(window, "undo_no"))
	await _click(_button(window, "undo"))
	await _click(_button(window, "undo_yes"))
	_check(_asked == ["undo"], "and then it goes: %s" % str(_asked))
	await _key(KEY_ESCAPE)
	_check(not window.visible, "Escape closes it")
	device["patch"] = 1
	_screen.set_guard(device, NEAR)
	_check(_screen.guard_window() == null, "and the window goes with it")
	await _frames(2)


func _yellow() -> void:
	_screen.set_features({"orders": true})
	var box: UpdateWindow = UpdateWindow.attach(_screen)
	box.show_state(true, false)
	_check(box.position.x == 624.0, "in the saw house it lies over the last order")
	box.detach()
	await _new_screen(Vector2i(1280, 1024), "reception")
	box = UpdateWindow.attach(_screen)
	box.show_state(true, false)
	_check(is_equal_approx(box.position.x + box.size.x, 1280.0 - PcScreen.EDGE), "elsewhere in the corner")
	var low: float = box.get_rect().end.y
	var small: float = box.size.y
	# The longest there is: a title, and what to look at.
	box.show_result({"ok": false, "text": "The reception PC can't fetch the update. The name uppdatering.example can't be looked up because the PC has no DNS server. Look in the letter from the internet provider. The address of the DNS server stands there, and it is typed in under Network settings. Get that working first.",
			"connect": {"code": "NO_DNS_SERVER"}})
	await _frames(2)
	var text: Label = box.get("_text")
	var why: Button = box.get("_why")
	_check(box.size.y > small and is_equal_approx(box.get_rect().end.y, low), "it grows upwards for a long text")
	_check(why.visible and text.position.y + float(text.get_line_count() * text.get_line_height()) <= why.position.y, "the text ends above the buttons")
	await _picture("yellow_long")
	box.show_result({"ok": true})
	_check(is_equal_approx(box.size.y, small), "and it is small again after it")
	var go: Button = box.get("_go")
	var later: Button = box.get("_later")
	box.show_result({"ok": false, "code": "NOT_ALLOWED", "text": "Corvane doesn't allow updates on the X-ray computer while the warranty lasts, and it lasts until 2011."})
	box.show_state(true, false)
	_check(not go.visible and later.visible and text.text.begins_with("Corvane"), "what is forbidden has no Install, and goes on saying why")
	_check(is_equal_approx(later.position.x + later.size.x, go.position.x + go.size.x), "Not now is in the corner then")
	await _picture("yellow_forbidden")
	box.show_state(false, false)
	box.show_state(true, false)
	_check(go.visible and not go.disabled, "another update can be installed")
	var task: Button = box.get("_task")
	var over := Panel.new()
	over.size = _screen.size - Vector2(0, PcScreen.TASKBAR)
	_screen.add_child(over)
	task.pressed.emit()
	_check(box.visible and _screen.is_in_front(box), "its button brings it out from under another window")
	task.pressed.emit()
	_check(not box.visible, "and puts it away when it is in front")
	over.queue_free()
	box.detach()
	await _beside_mail()
	await _over_the_server()


## The Server window has the whole screen, with buttons all the way down. The box never lies on it by itself: it waits in the task bar, and is
## there again when the Server window has been put away.
func _over_the_server() -> void:
	for pixels: Vector2i in [Vector2i(1280, 1024), Vector2i(1228, 894)]:
		await _new_screen(pixels, "pc-1")
		_screen.set_features({"dns": true, "mail": true, "server": true})
		var box: UpdateWindow = UpdateWindow.attach(_screen)
		box.show_state(true, false)
		await _frames(2)
		var task: Button = box.get("_task")
		_check(box.visible, "it is out on the desktop")
		_screen.call("_use_window", "server")
		await _frames(2)
		_check(not box.visible and task.is_visible_in_tree(), "it waits in the task bar beside the Server window, %s" % pixels)
		await _picture("yellow_server_%d" % pixels.x)
		box.show_state(true, true)
		box.come_back()
		_check(not box.visible, "nothing that happens brings it out over that window")
		task.pressed.emit()
		_check(box.visible and _screen.is_in_front(box), "whoever presses its button gets it")
		task.pressed.emit()
		_check(not box.visible, "and puts it away again")
		task.pressed.emit()
		_screen.focus_console()
		await _frames(2)
		_check(box.visible and _screen.is_in_front(box), "it is there on the desktop afterwards")
		_screen.call("_use_window", "server")
		_check(not box.visible, "and waits the next time too")
		_screen.focus_console()
		(box.get("_later") as Button).pressed.emit()
		_screen.call("_use_window", "server")
		_screen.focus_console()
		_check(not box.visible, "Not now is Not now, wherever one has been")
		box.detach()


## The mail that has to be answered, and the box. Neither lies on the other's buttons.
func _beside_mail() -> void:
	for pixels: Vector2i in [Vector2i(1280, 1024), Vector2i(1228, 894)]:
		await _new_screen(pixels, "office")
		_screen.set_features({"dns": true, "mail": true})
		_screen.set_mail([{"id": "zeb", "from": "Zeb", "subject": "work", "date": "Mon 12 May 16:10", "lines": ["can i work for you"], "unread": false, "actions": [{"id": "yes", "text": "Answer Zeb"}]}])
		var box: UpdateWindow = UpdateWindow.attach(_screen)
		box.show_state(true, false)
		var corner: Vector2 = box.position
		_screen.call("_use_mail")
		await _frames(3)
		for long: bool in [false, true]:
			if long:
				box.show_result({"ok": false, "text": "The reception PC can't fetch the update. The name uppdatering.example can't be looked up because the PC has no DNS server. Look in the letter from the internet provider. The address of the DNS server stands there, and it is typed in under Network settings. Get that working first.", "connect": {"code": "NO_DNS_SERVER"}})
				await _frames(2)
			_check(box.visible and Rect2(Vector2.ZERO, _screen.size).encloses(box.get_rect()), "the box is all on the screen above Mail, %s" % pixels)
			_check(not box.get_global_rect().intersects(((_screen.get("_windows") as Dictionary)["mail"] as Control).get_global_rect()), "and on nothing of Mail, %s" % pixels)
		var buttons: Array = (_screen.get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())
		_check(buttons.size() == 1, "Answer Zeb is there")
		for button: Button in buttons:
			_check(not box.get_global_rect().intersects(button.get_global_rect()), "%s can be clicked" % button.text)
		await _picture("yellow_mail_%d" % pixels.x)
		box.show_result({"ok": true})
		_screen.focus_console()
		await _frames(3)
		_check(box.position == corner and _screen.is_in_front(box), "back in the corner, in front, when Mail is not in use")
		box.detach()


func _sick() -> void:
	_check(SickListWindow.turned("Andersson, Birger", 3) == SickListWindow.turned("Andersson, Birger", 3), "the same text turns the same way")
	for text: String in ["Hedlund, Tomas", "Lindgren, Ann-Sofie", "12 May 1995"]:
		var gone: String = SickListWindow.turned(text, 7)
		_check(gone.length() == text.length() and gone.find(",") == text.find(",") and gone.find(" ") == text.find(" ") and gone != text, "as long as it was: %s" % gone)
	var list: SickListWindow = SickListWindow.attach(_screen)
	var said: Array = []
	list.looked.connect(func() -> void: said.append(true))
	_check(list.last == 21 and str(list.rows[0][0]).begins_with("Andersson") and str(list.rows[-1][0]).begins_with("Öberg"), "from Andersson to Öberg, Hedlund on the 22nd row")
	_check(list.rows.any(func(row: Array) -> bool: return row[0] == "Norrby, Elin"), "Elin is in it")
	list.show_list(true, false)
	await _picture("sick_0")
	var shown: Callable = func() -> Array: return (list.get("_list") as Control).get("_rows")
	_check(shown.call()[8][0] != list.rows[8][0] and shown.call()[9][0] == list.rows[9][0], "nine are gone when somebody comes")
	await _settle(0.4)
	_check(shown.call()[9][0] == list.rows[9][0], "nothing turns while nobody sits there")
	list.set_running(true)
	# Whoever stands up early has seen it too.
	for _i: int in 80:
		if said.is_empty():
			list._process(0.1)
	_check(said.size() == 1 and int(list.get("_at")) == SickListWindow.ALREADY + SickListWindow.TELLS and list.is_processing(), "a few names are enough, and it goes on")
	# Its own clock, in steps of a tenth of a second.
	for _i: int in 400:
		if list.is_processing():
			list._process(0.1)
	_check(said.size() == 1 and not list.is_processing(), "it is told once, and nothing moves any more")
	_check(shown.call()[21][0] != "Hedlund, Tomas" and shown.call()[22] == list.rows[22], "Hedlund was the last")
	await _picture("sick_1")
	list.set_running(true)
	_check(not list.is_processing(), "it does not begin again")
	list.show_list(false, true)
	_check(shown.call() == list.rows, "afterwards it is whole")
	await _key(KEY_END)
	_check(int((list.get("_list") as Control).get("first")) > 0, "and can be scrolled")
	await _picture("sick_2")
	list.detach()
	list = SickListWindow.attach(_screen)
	# A function written here keeps the window it saw when it was made.
	shown = func() -> Array: return (list.get("_list") as Control).get("_rows")
	list.show_list(true, true)
	list.set_running(true)
	_check(not list.is_processing() and shown.call()[21][0] != "Hedlund, Tomas", "whoever has seen it finds it as it was left")
	list.detach()
	await _frames(2)


## The night they are gone: a day is picked by its date, and only that is asked for.
func _restore() -> void:
	var case: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
	var h: GameHost = case.call("at", "night")
	case.call("called_out", h)
	var care: Dictionary = h.get_state()["firm"]["care"]
	_check(CareWindow.is_gone(care), "the records are gone")
	var window: CareWindow = CareWindow.attach(_screen)
	window.restore_requested.connect(func(id: int, night: int) -> void: _asked.append([id, night]))
	window.show_state(care, int(h.get_state()["firm"]["day"]))
	_screen.set_features({"mail": true})
	var mail: Control = (_screen.get("_windows") as Dictionary)["mail"]
	for key: String in ["copies", "patients", "copies"]:
		mail.move_to_front()
		((window.get("_tasks") as Dictionary)[key] as Button).pressed.emit()
		_check(_screen.is_in_front(window if key == "copies" else window.patients), key + " opens in front of Mail")
	var nights: Array = care["night"]["nights"]
	_check(not nights.is_empty(), "there is something to choose from")
	for one: Dictionary in nights:
		window.open("viktor" if str(one["kind"]) == "old" else str(one["kind"]))
		await _frames(2)
		var strip: Control = window.get("_strip")
		await _press(strip.global_position + (strip.call("leaf_of", int(one["night"])) as Rect2).get_center())
		_asked = []
		await _click((window.get("_buttons") as Dictionary)["restore"], true)
		_check(_asked == [[int(one["copy_id"]), int(one["night"])]], "%s from day %d is asked for once: %s" % [one["kind"], one["night"], str(_asked)])
		await _picture("restore_%s_%d" % [one["kind"], one["night"]])
	window.detach()


# ---------------------------------------------------------------------------

func _check(is_so: bool, what: String) -> void:
	if is_so:
		_passed += 1
	else:
		_failed += 1
		print("  not so: " + what)


func _button(window: GuardWindow, key: String) -> Button:
	return (window.get("_buttons") as Dictionary)[key]


func _said(window: GuardWindow) -> String:
	return (window.get("_said") as Label).text


func _click(control: Control, twice: bool = false) -> void:
	_check(control.is_visible_in_tree(), "%s can be seen" % str(control.get("text")))
	await _press(control.get_global_rect().get_center(), twice)


func _press(at: Vector2, twice: bool = false) -> void:
	await create_timer(0.47).timeout
	for _time: int in 2 if twice else 1:
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = at
			click.global_position = at
			_view.push_input(click, true)
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_view.push_input(event, true)
	await process_frame


func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _picture(called: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _frames(2)
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join(called + ".png"))
