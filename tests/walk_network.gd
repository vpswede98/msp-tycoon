extends "res://tests/screen_test.gd"
## Two offices with a router each, put together with nothing but the mouse and the keys: put out, joined, set up, tried, broken and mended.
## walk.sh <tree> <name> walk_network [1920x1080]

var HOME: String = "user://test_" + (get_script() as Script).resource_path.get_file().get_basename()   ## each walk its own, since they are played at the same time

var out: String = ""
var passed: int = 0
var failed: int = 0
var mode: NetworkMode
var shots: int = 0
var at: Vector2 = Vector2(960, 540)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else HOME
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	for arg: String in args:
		if arg.contains("x") and arg.get_slice("x", 0).is_valid_int():
			root.size = Vector2i(int(arg.get_slice("x", 0)), int(arg.get_slice("x", 1)))
	LabFile.home = HOME.path_join("sheets")
	LabFile.thrown = HOME.path_join("thrown")
	NetworkMode.prefs_path = HOME.path_join("mode.cfg")
	_empty_folder(HOME)
	NetworkMode.open(self)
	for i: int in 12:
		await process_frame
	mode = current_scene as NetworkMode
	if mode == null:
		check(false, "the mode is open")
		return finish()
	await shot("empty")
	await _put_out()
	await _join()
	await _set_up()
	await _try()
	await _break_and_mend()
	await _leave_and_return()
	finish()


func finish() -> void:
	print("walk_network passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(is_right: bool, what: String) -> void:
	if is_right:
		passed += 1
	else:
		failed += 1
		print("FAIL ", what)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(called: String) -> void:
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shots, called])


static func _empty_folder(path: String) -> void:
	if not path.begins_with("user://test_") or not DirAccess.dir_exists_absolute(path):
		return
	for each: String in DirAccess.get_directories_at(path):
		_empty_folder(path.path_join(each))
		DirAccess.remove_absolute(path.path_join(each))
	for each: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(each))


# ---------------------------------------------------------------------------
# A mouse and a keyboard

func _send(event: InputEventMouse, to: Vector2) -> void:
	event.position = root.get_final_transform() * to
	event.global_position = event.position
	root.push_input(event)


func move(to: Vector2, held: bool = false) -> void:
	var from: Vector2 = at
	for i: int in range(1, 7):
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		event.relative = (to - from) / 6.0
		_send(event, from.lerp(to, float(i) / 6.0))
		await process_frame
	at = to


func button(down: bool, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and which == MOUSE_BUTTON_LEFT else 0
	_send(event, at)
	await process_frame


func click(to: Vector2, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await move(to)
	await button(true, which)
	await button(false, which)
	await wait(0.1)


func click_on(control: Control, what: String) -> void:
	if control == null or not control.is_visible_in_tree():
		check(false, "%s can be seen" % what)
		return
	var area: Rect2 = control.get_global_rect()
	check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(area.grow(-2.0)), "%s is inside the screen: %s" % [what, area])
	await click(area.get_center())


func button_with(text: String, inside: Node) -> Button:
	for each: Node in inside.find_children("*", "Button", true, false):
		if (each as Button).text == text and (each as Button).is_visible_in_tree():
			return each as Button
	return null


func type(text: String) -> void:
	for sign: String in text:
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.unicode = sign.unicode_at(0) if down else 0
			event.keycode = OS.find_keycode_from_string(sign.to_upper()) if sign != "." else KEY_PERIOD
			event.pressed = down
			root.push_input(event)
	await process_frame


func key(code: Key, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.ctrl_pressed = ctrl
		root.push_input(event)
	await wait(0.06)


func fill(edit: LineEdit, text: String) -> void:
	await click_on(edit, "the field for " + text)
	await key(KEY_A, true)
	await type(text)
	check(edit.text == text, "typed %s, there stands %s" % [text, edit.text])


func on_sheet(id: String) -> Vector2:
	return mode.canvas.to_screen(mode.canvas.place_of(id))


# ---------------------------------------------------------------------------

func _put_out() -> void:
	var room: Rect2 = mode._free_room()
	var places: Array = [["pc", 0.10, 0.45], ["r40", 0.36, 0.45], ["r40", 0.64, 0.45], ["pc", 0.90, 0.45]]
	for one: Array in places:
		var row: Button = mode.shelf.row_of(str(one[0]))
		var list := row.get_parent().get_parent() as ScrollContainer
		list.ensure_control_visible(row)
		await process_frame
		await move(row.get_global_rect().get_center())
		await button(true)
		await move(room.position + room.size * Vector2(float(one[1]), float(one[2])), true)
		if one[0] == "r40" and shots == 1:
			await shot("dragged_out")
		await button(false)
		await wait(0.1)
	check(mode.canvas.has("d:d4") and not mode.canvas.has("d:d5"), "four things are drawn out from the list")
	# Moved by hand, and back.
	var was: Vector2 = mode.canvas.place_of("d1")
	await move(on_sheet("d1"))
	await button(true)
	await move(at + Vector2(0, 80), true)
	await button(false)
	check(mode.canvas.place_of("d1").y > was.y + 5.0, "a thing is moved")
	check(not mode.windows.is_open(), "and does not open for that")
	await key(KEY_Z, true)
	check(mode.canvas.place_of("d1") == was, "and is back")
	# Nearer, and further away.
	var zoom: float = mode.canvas.zoom
	await move(on_sheet("d2"))
	var seen: Vector2 = mode.canvas.to_mm(at)
	await click(at, MOUSE_BUTTON_WHEEL_UP)
	check(mode.canvas.zoom > zoom and mode.canvas.to_mm(at).distance_to(seen) < 1.0, "the wheel goes nearer to what is under the pointer")
	await click(at, MOUSE_BUTTON_WHEEL_DOWN)


func _join() -> void:
	await key(KEY_C)
	for cable: Array in [["d1", "", "d2", "d2/port1"], ["d2", "d2/port2", "d3", "d3/port2"], ["d3", "d3/port1", "d4", ""]]:
		for end: int in [0, 2]:
			await click(on_sheet(str(cable[end])))
			if str(cable[end + 1]) != "":
				check(mode.sockets.visible, "it asks which socket")
				if end == 2 and cable[0] == "d1":
					await shot("which_socket")
				await click_on(mode.sockets.find_child(str(cable[end + 1]).get_slice("/", 1), true, false) as Control, "the socket " + str(cable[end + 1]))
	check((mode.host.get_state()["cables"] as Array).size() == 3, "three cables")
	await key(KEY_V)


func _set_up() -> void:
	for one: Array in [["d2", "192.168.1.1", "10.0.0.1"], ["d3", "192.168.2.1", "10.0.0.2"]]:
		await click(on_sheet(one[0]))
		await wait(0.5)
		var sheet: Router5Sheet = mode.windows._router
		check(sheet.is_open and sheet.page_name() == "Networks", "the router opens on its networks")
		for net: int in [1, 2]:
			await click_on(sheet.net_button(net, "Edit"), "Edit for network %d" % net)
			await wait(0.1)
			await fill(sheet._edit(sheet._net, "ip"), one[net])
			await fill(sheet._edit(sheet._net, "mask"), "255.255.255.0")
			if net == 1:
				await click_on(sheet._net_box(), "the box for handing out")
				await wait(0.15)
				await fill(sheet._edit(sheet._net, "first"), str(one[1]).trim_suffix("1") + "50")
				await fill(sheet._edit(sheet._net, "last"), str(one[1]).trim_suffix("1") + "99")
			await click_on(sheet._net_go, "Save")
			await wait(0.2)
			check(str(mode.device(one[0])["ports"]["port%d" % net]["ip"]) == str(one[net]), "PORT %d of %s has its address: %s" % [net, one[0], sheet._net_problem.text])
		await shot("router_%s" % one[0])
		await click_on(sheet._close_button, "Close")
		await wait(0.4)
		check(not mode.windows.is_open(), "the window is closed")
	check(str(mode.device("d1")["ports"]["eth0"]["ip"]).begins_with("192.168.1."), "the first computer has got an address")
	check(str(mode.device("d4")["ports"]["eth0"]["ip"]).begins_with("192.168.2."), "and the other")


func _ping(from: String, to: String) -> void:
	await key(KEY_P)
	await click(on_sheet(from))
	await click(on_sheet(to))
	check(mode.tries.visible, "it is sent")
	await wait(1.3 * float(mode.tries.steps()) + 0.5)
	await key(KEY_V)


func _add_route(id: String, to: String, via: String) -> void:
	await click(on_sheet(id))
	await wait(0.5)
	var sheet: Router5Sheet = mode.windows._router
	await click_on(button_with(sheet._own("routes_open"), sheet), "the button for the routes")
	await wait(0.3)
	var part: Control = sheet._routes_part
	var edits: Array = part.find_children("*", "LineEdit", true, false).filter(func(edit: LineEdit) -> bool: return edit.is_visible_in_tree())
	check(edits.size() >= 3, "a form for a route")
	await fill(edits[0] as LineEdit, to)
	await fill(edits[1] as LineEdit, "255.255.255.0")
	await fill(edits[2] as LineEdit, via)
	await key(KEY_ENTER)
	await wait(0.2)
	check((mode.device(id)["routes"] as Array).size() == 1, "%s has a route" % id)
	await shot("route_%s" % id)
	await click_on(sheet._close_button, "Close")
	await wait(0.4)


func _try() -> void:
	await _ping("d1", "d4")
	check(mode.tries.answer() == "It stops at R1", "without a route it stops in the first router")
	check(mode.canvas.pointed == ["d2"], "and that is where the ring is: %s" % [mode.canvas.pointed])
	await shot("no_route")
	await _add_route("d2", "192.168.2.0", "10.0.0.2")
	await _ping("d1", "d4")
	check(mode.tries.answer() == "The answer stops at R2" and mode.canvas.pointed == ["d3"], "with one route it gets there, and the answer stops in the other router: %s" % [mode.canvas.pointed])
	await shot("no_way_back")
	await _add_route("d3", "192.168.1.0", "10.0.0.1")
	await _ping("d1", "d4")
	check(mode.tries.answer() == "It works", "with both it works: " + mode.tries.said())
	await shot("it_works")


func _break_and_mend() -> void:
	mode.drawer.finish()
	mode._look_around()
	var cable: Dictionary = {}
	for one: Dictionary in mode.host.get_state()["cables"]:
		if str(one["a"]) == "d2/port2":
			cable = one
	var way: PackedVector2Array = mode.canvas.cable_way(int(cable["id"]))
	await click(mode.canvas.to_screen(SheetCanvas.along_way(way, 0.5)))
	await key(KEY_DELETE)
	check((mode.host.get_state()["cables"] as Array).size() == 2, "the cable in the middle is pulled out")
	await wait(NetworkMode.CALM + 0.6)
	check(mode.helpers.is_out(), "somebody says so without being asked")
	await _ping("d1", "d4")
	check(mode.tries.answer() == "It stops at R1", "and nothing gets through")
	await shot("cable_out")
	await key(KEY_Z, true)
	await _ping("d1", "d4")
	check(mode.tries.answer() == "It works", "put back, it works again")
	await key(KEY_E)
	await wait(0.8)
	check(mode.table.said() == "All 2 were answered.", "everybody reaches everybody: " + mode.table.said())
	await key(KEY_ESCAPE)


func _leave_and_return() -> void:
	await click_on(mode._name, "the name")
	await key(KEY_A, true)
	await type("Homework")
	await key(KEY_ENTER)
	mode.drawer.finish()
	change_scene_to_file(NetworkMode.SCENE)
	for i: int in 12:
		await process_frame
	mode = current_scene as NetworkMode
	check(mode.drawer.called == "Homework" and mode.canvas.has("d:d4"), "the sheet lies there again, with its name")
	check(mode.device("d2").get("routes", []).size() == 1, "and with what was set")
	await wait(0.3)
	await shot("again")
