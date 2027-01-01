extends "res://tests/screen_test.gd"
## Smoke test for the part "Routes" of a router's page, against a real host: opened from Networks on an R8 and from Internet on an R5, every
## control pressed, what is refused, Esc, and a router that is full.
##
##   godot --path . --script res://tests/ui_smoke_routes.gd [-- <folder for pictures>]
##
## Prints UI_ROUTES_OK and exits 0, or lists what failed and exits 1. With a folder it also saves pictures at 1920x1080 and 3440x1440.

const Router5 := preload("res://ui/sheets/router5_sheet.gd")
const Bench := preload("res://tests/test_routes.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440)]
## Longer than the time in which a second click counts as the same one.
const CLICK_GAP := 0.5
const M := "255.255.255.0"

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _folder: String = ""
var _view: SubViewport
var _holder: Control
var _bench: RefCounted
var _host: GameHost
var _sheet: Sheet
var _notes: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)
		print("  FAIL: " + what)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _settle() -> void:
	await create_timer(0.35).timeout
	await _frames(3)


func _shot(file: String) -> void:
	await _settle()
	if _folder == "" or DisplayServer.get_name() == "headless":
		return
	for wanted: Vector2i in SIZES:
		_view.size = wanted
		_view.size_2d_override = Vector2i(1080 * wanted.x / wanted.y, 1080)
		_holder.size = Vector2(_view.size_2d_override)
		await _frames(4)
		_sheet.refit()
		await _settle()
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(_folder.path_join("%s_%d.png" % [file, wanted.x]))
	_view.size = SIZES[0]
	_view.size_2d_override = Vector2i(1920, 1080)
	_holder.size = Vector2(1920, 1080)
	await _frames(3)


func _button(text: String, within: Node = null) -> Button:
	for node: Node in (within if within != null else _sheet as Node).find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node as Button
	return null


func _press(text: String, within: Node = null) -> void:
	var button: Button = _button(text, within)
	_check(button != null, "there is a '%s' to press" % text)
	if button != null:
		_check(not button.disabled, "'%s' can be pressed" % text)
		button.pressed.emit()
	await create_timer(CLICK_GAP).timeout
	await _frames(2)


func _says(text: String) -> bool:
	return _sheet.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return (label as Label).is_visible_in_tree() and (label as Label).modulate.a > 0.0 and (label as Label).text.contains(text))


func _part() -> Control:
	return _sheet.get("_routes_part") as Control


func _type(values: Dictionary) -> void:
	for key: String in values:
		var edit: LineEdit = ((_part().get("_fields") as Dictionary)[key] as Dictionary)["edit"] as LineEdit
		edit.text = str(values[key])
		edit.text_changed.emit(edit.text)


func _typed(key: String) -> String:
	return (((_part().get("_fields") as Dictionary)[key] as Dictionary)["edit"] as LineEdit).text


func _esc() -> void:
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	_view.push_input(escape)
	await _frames(3)


func _show(device: String) -> void:
	_sheet.call("show_router", _host.get_state()["devices"][device], _host.get_state()["firm"])


## Everything on the sheet is inside the paper, and the paper is inside the screen.
func _fits(label: String) -> void:
	await _settle()
	var paper := Rect2((_sheet.get_child(0) as Control).global_position, (_sheet.get_child(0) as Control).size)
	_check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).grow(2.0).encloses(paper), "%s: the paper is on the screen, %s" % [label, paper])
	for node: Node in _part().find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and (control is Button or control is LineEdit):
			_check(control.global_position.x >= paper.position.x - 4.0 and control.global_position.x + control.size.x <= paper.end.x + 4.0, "%s: %s is on the paper" % [label, control.name])


func _connect(device: String) -> void:
	_sheet = Router5.new()
	_holder.add_child(_sheet)
	_sheet.connect("note_requested", func(id: String) -> void: _notes.append(id))
	# As game/play/desk.gd has it: the answer first, and then the router as it is now.
	_sheet.connect("route_requested", func(id: int, to: String, mask: String, via: String, distance: int) -> void:
		var reply: Dictionary = _host.submit(SetRouteCommand.new(device, id, to, mask, via, distance))
		_show(device)
		_sheet.call("show_result", reply))
	_sheet.connect("route_remove_requested", func(id: int) -> void:
		var reply: Dictionary = _host.submit(RemoveRouteCommand.new(device, id))
		_show(device)
		_sheet.call("show_result", reply))


func _run() -> void:
	_view = SubViewport.new()
	_view.size = SIZES[0]
	_view.size_2d_override = Vector2i(1920, 1080)
	_view.size_2d_override_stretch = true
	_view.disable_3d = true
	_view.gui_embed_subwindows = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var wall := ColorRect.new()
	wall.color = Color("4a4d4b")
	wall.size = Vector2(2600, 1080)
	_view.add_child(wall)
	_holder = Control.new()
	_holder.size = Vector2(1920, 1080)
	_view.add_child(_holder)
	_bench = Bench.new()
	_host = _bench.call("_two")
	_bench.call("_in", _host, "office")
	await _on_an_r8()
	await _on_an_r5()
	await _where_there_is_none()
	_check((_bench.get("failures") as PackedStringArray).is_empty(), "the bench stands: " + str(_bench.get("failures")))
	print("%d checks, %d failed" % [_checks, _failures.size()])
	print("UI_ROUTES_OK" if _failures.is_empty() else "UI_ROUTES_FAILED")
	quit(0 if _failures.is_empty() else 1)


func _on_an_r8() -> void:
	_connect("o_router")
	_sheet.call("set_features", {"dhcp": true, "outside": true, "second": false, "nets": true, "routes": Routes.room_for("r8")})
	_show("o_router")
	await _settle()
	(_sheet.get("_tabs") as TabBar).current_tab = 3
	await _settle()
	_check(str(_sheet.call("page_name")) == "Networks", "on Networks")
	await _shot("1_networks")
	await _press("Routes")
	_check(str(_sheet.call("page_name")) == "Routes" and _part().is_visible_in_tree(), "the part is open")
	_check(_says("192.168.9.0") and _says("the internet line") and _says("its own network, Air"), "what it knows by itself is there")
	_check(_part().get_viewport().gui_get_focus_owner() == _part().call("first_field"), "the cursor is in the first field")
	await _press("Add route")
	_check(_says("Type the network the route leads to"), "nothing typed is refused with a sentence")
	await _press("About routes")
	await _press("Reality note")
	_check(_notes == ["static_routes", "static_routes"], "both lead to the note: " + str(_notes))
	_type({"to": "192.168.1.0", "mask": M, "via": "192.168.9.44x", "distance": "1x"})
	_check(_typed("distance") == "1", "only digits: " + _typed("distance"))
	_type({"via": "192.168.8.1"})
	await _press("Add route")
	_check(_says("can't get to 192.168.8.1 by itself") and _typed("via") == "192.168.8.1", "a router it can't reach is refused, and what was typed stays")
	await _fits("refused")
	await _shot("2_refused")
	_type({"via": "192.168.9.1"})
	_check(not _says("can't get to 192.168.8.1"), "the sentence goes when something else is typed")
	await _press("Add route")
	_check(_says("The way to 192.168.1.0 is added, through 192.168.9.1.") and _says("in use") and _typed("to") == "", "it is added and said")
	_type({"to": "0.0.0.0", "mask": "0.0.0.0", "via": "192.168.9.1"})
	await _press("Add route")
	_check(_says("such as 10"), "like the line it is refused")
	_type({"distance": "10"})
	await _press("Add route")
	_check(_says("waits until a better one is gone"), "the spare one waits")
	_type({"to": "10.0.0.0", "mask": "255.0.0.0", "via": "192.168.2.100"})
	await _press("Add route")
	await _fits("three routes")
	await _shot("3_three")
	var line: Control = _part().call("row", 1)
	await _press("Edit", line)
	_check(_typed("to") == "192.168.1.0" and _says("Change the route to 192.168.1.0") and _button("Cancel") != null, "it is in the form")
	await _shot("4_change")
	await _esc()
	_check(_says("Nothing changed.") and _sheet.get("is_open") and _button("Cancel") == null, "Esc takes the change back and leaves the page")
	await _press("Edit", _part().call("row", 1))
	await _press("Save")
	_check(_says("Nothing changed."), "the same again changes nothing")
	await _press("Edit", _part().call("row", 1))
	_type({"distance": "20"})
	await _press("Save")
	_check(_says("now goes through 192.168.9.1") and int(_host.get_state()["devices"]["o_router"]["routes"][0]["distance"]) == 20, "changed")
	await _press("Remove", _part().call("row", 3))
	_check(_says("The route to 10.0.0.0 is gone") and _part().call("row", 3) == null, "removed")
	await _esc()
	_check(str(_sheet.call("page_name")) == "Networks" and _sheet.get("is_open"), "Esc goes back to Networks")
	await _press("Routes")
	await _press("Back")
	_check(str(_sheet.call("page_name")) == "Networks", "and so does Back")
	await _press("Routes")
	(_sheet.get("_tabs") as TabBar).tab_clicked.emit(3)
	await _frames(3)
	_check(str(_sheet.call("page_name")) == "Networks", "and the tab")
	await _press("Routes")
	(_sheet.get("_tabs") as TabBar).current_tab = 1
	await _frames(3)
	_check(str(_sheet.call("page_name")) == "Internet" and not _part().is_visible_in_tree() and _button("Routes") == null, "another tab shows its own page, and Internet has no way in on an R8")
	_sheet.call("close_sheet")
	await _settle()
	_sheet.call("set_wanted", "routes")
	_show("o_router")
	await _settle()
	_check(str(_sheet.call("page_name")) == "Routes" and ((_sheet.get("_pointers") as Dictionary)["routes"] as Control).is_visible_in_tree(), "asked for, it is turned up with an arrow")
	await _shot("5_wanted")
	_sheet.call("set_wanted", "")
	for i: int in 14:
		_host.submit(SetRouteCommand.new("o_router", 0, "10.%d.0.0" % i, "255.255.0.0", "192.168.9.1", 1))
	_show("o_router")
	await _frames(3)
	_check(_says("This router holds 16 routes") and _button("Add route").disabled, "full, and it says so")
	await _fits("full")
	await _shot("6_full")
	_sheet.queue_free()
	await _frames(2)


func _on_an_r5() -> void:
	_host._sim._become(_host._sim.dev("o_router"), "r5")
	_host._sim.dev("o_router").routes.clear()
	_connect("o_router")
	_sheet.call("set_features", {"dhcp": true, "outside": true, "second": false, "nets": false, "routes": Routes.room_for("r5")})
	_show("o_router")
	await _settle()
	_check(_button("Routes") == null, "not on Inside")
	(_sheet.get("_tabs") as TabBar).current_tab = 1
	await _settle()
	await _shot("7_r5_internet")
	await _press("Routes")
	_check(str(_sheet.call("page_name")) == "Routes", "from Internet on an R5")
	await _fits("on an R5")
	await _shot("8_r5_routes")
	await _press("Back")
	_check(str(_sheet.call("page_name")) == "Internet", "and back there")
	_sheet.queue_free()
	await _frames(2)


func _where_there_is_none() -> void:
	Routes.forced = 0
	_connect("o_router")
	_sheet.call("set_features", {"dhcp": true, "outside": true, "second": false, "nets": true, "routes": Routes.room_for("r8")})
	_sheet.call("set_wanted", "routes")
	_show("o_router")
	await _settle()
	for tab: int in (_sheet.get("_tabs") as TabBar).tab_count:
		(_sheet.get("_tabs") as TabBar).current_tab = tab
		await _frames(2)
		_check(_button("Routes") == null, "shut, no way in on page %d" % tab)
	_check(_part() == null, "and the part is not even built")
	Routes.forced = 1
	_sheet.queue_free()
	await _frames(2)
