extends "res://tests/screen_test.gd"
## What is seen of a ring of cables: the lamps on the switch, what its page says of a port that waits and of one that something goes round on, and
## the note. Real mouse movements and clicks.
##
##   godot --path . --script res://tests/ui_smoke_rings.gd [-- <folder for pictures>]
##
## Prints UI_RINGS passed=.. failed=.. and exits 1 when something failed.

const PLUGGED: Dictionary = {"1": "PC-1", "2": "PC-2", "10": "Tallnet R8, LAN 2", "24": "Tallnet R8, LAN 1"}
const SWITCH := "Firm/Switch"

var _passed: int = 0
var _failed: int = 0
var _folder: String = ""
var _view: SubViewport
var _asked: Array = []


func _initialize() -> void:
	for word: String in OS.get_cmdline_user_args():
		if word != "watch":
			_folder = word
	_run.call_deferred()


func _run() -> void:
	Rings.forced = 1
	await _lamps()
	await _page()
	await _note()
	Rings.forced = -1
	print("UI_RINGS passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## A part of the screen for one of the pictures.
func _open(flat: bool) -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	_view.disable_3d = flat
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	if flat:
		var wall := ColorRect.new()
		wall.color = Color("4a4d4b")
		wall.size = Vector2(1920, 1080)
		_view.add_child(wall)


func _lamps() -> void:
	_open(false)
	var room: Node3D = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as Node3D
	# The room without the game in it: the game would open a save.
	room.set_script(null)
	room.get_node("Player").free()
	_view.add_child(room)
	(room.get_node(SWITCH) as Node3D).visible = true
	var box: DeviceView = room.get_node(SWITCH) as DeviceView
	box.show_model("s24v")
	await _frames(3)
	var middle: Transform3D = box.mouth("6")
	var camera := Camera3D.new()
	_view.add_child(camera)
	camera.fov = 35.0
	camera.global_position = middle.origin + middle.basis.z.normalized() * 0.42 + Vector3.UP * 0.08
	camera.look_at(middle.origin)
	camera.make_current()
	for port: String in ["1", "2", "9"]:
		box.show_port(port, {"link": true})
	box.show_port("10", {"link": true, "held": [{"vlan": 1, "since": "9"}], "waits": true})
	_check(_lamp(box, "_link_leds", "10") != null and _lamp(box, "_link_leds", "10") != _lamp(box, "_link_leds", "9"), "a port that waits has another lamp than one that is open")
	await _frames(20)
	_check(_lamp(box, "_act_leds", "10") == null, "and it does not flash")
	await _shot("rings_1_waits")
	box.show_port("10", {"link": true, "held": [{"vlan": 1, "since": "9"}]})
	_check(_lamp(box, "_link_leds", "10") == _lamp(box, "_link_leds", "9"), "one that is only shut in some of its VLANs is green")
	for port: String in ["1", "9", "10"]:
		box.show_port(port, {"link": true, "storm": true})
	var lit: int = 0
	var dark: int = 0
	var together: bool = true
	var until: int = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < until:
		await _frames(1)
		var now: bool = _lamp(box, "_act_leds", "1") != null
		lit += int(now)
		dark += int(not now)
		together = together and now == (_lamp(box, "_act_leds", "9") != null) and now == (_lamp(box, "_act_leds", "10") != null)
	_check(lit > 0 and dark > 0 and together, "what goes round makes all its lamps flash together (%d lit, %d dark)" % [lit, dark])
	_check(_lamp(box, "_act_leds", "2") == null, "and nobody else's")
	await _shot("rings_2_storm")
	box.set_powered(false, true)
	await _frames(3)
	_check(_lamp(box, "_act_leds", "1") == null and _lamp(box, "_link_leds", "1") == null, "without power nothing shines")
	box.set_powered(true, true)
	for port: String in ["1", "9", "10"]:
		box.show_port(port, {"link": true})
	await _frames(3)
	_check(_lamp(box, "_act_leds", "1") == null and _lamp(box, "_link_leds", "1") == _lamp(box, "_link_leds", "2"), "steady and green again when it is over")
	_view.queue_free()
	await _frames(2)


func _lamp(box: DeviceView, which: String, port: String) -> Material:
	var led: MeshInstance3D = (box.get(which) as Dictionary)[port] as MeshInstance3D
	return led.material_override if led.material_override in [DeviceView._lit_green, DeviceView._lit_amber] else null


func _page() -> void:
	_open(true)
	var sheet := SwitchSheet.new()
	_view.add_child(sheet)
	sheet.note_requested.connect(func(id: String) -> void: _asked.append(id))
	var ports: Dictionary = {}
	for number: int in range(1, 25):
		ports[str(number)] = {"mode": "access", "vlan": 1, "allowed": [], "link": PLUGGED.has(str(number))}
	var device: Dictionary = {"name": "Tallnet S24V", "model": "s24v", "managed": true, "ports": ports, "vlans": [{"id": 1, "name": "Office"}, {"id": 10, "name": "Servers"}]}
	ports["24"].merge({"held": [{"vlan": 1, "since": "10"}], "waits": true})
	sheet.show_switch(device, PLUGGED)
	await _frames(30)
	await _hover(sheet, "1")
	_check(_said(sheet).contains("Together with"), "an ordinary port says what it always said: " + _said(sheet))
	await _click_note(sheet, "vlan")
	await _hover(sheet, "24")
	_check(_said(sheet) == "Port 24: Tallnet R8, LAN 1. VLAN 1, Office. Its lamp is yellow: the switch has shut it, since port 10 already leads to the same place. It opens by itself if that way is lost.", "why it waits: " + _said(sheet))
	await _all_is_seen(sheet, "why it waits")
	await _shot("rings_3_page")
	await _click_note(sheet, "spanning_tree")
	ports["24"] = {"mode": "trunk", "vlan": 1, "allowed": [10], "link": true, "held": [{"vlan": 1, "since": "10"}, {"vlan": 10, "since": "10"}, {"vlan": 20, "since": "10"}, {"vlan": 4000, "since": "10"}]}
	sheet.show_switch(device, PLUGGED)
	await _hover(sheet, "24")
	_check(_said(sheet).contains("lets nothing in VLANs 1, 10, 20") and _said(sheet).contains("since port 10"), "shut in some of its VLANs: " + _said(sheet))
	await _all_is_seen(sheet, "a trunk")
	for port: String in ["10", "24"]:
		ports[port] = {"mode": "access", "vlan": 1, "allowed": [], "link": true, "storm": true}
	sheet.show_switch(device, PLUGGED)
	await _hover(sheet, "10")
	_check(_said(sheet).contains("goes round and round here") and _said(sheet).contains("press Why"), "what goes round: " + _said(sheet))
	await _click_note(sheet, "spanning_tree")
	await _all_is_seen(sheet, "what goes round")
	await _shot("rings_3b_page_storm")
	_view.queue_free()
	await _frames(2)


func _note() -> void:
	_open(true)
	var sheet := NoteSheet.new()
	_view.add_child(sheet)
	for id: String in ["vlan", "cable_snap", "trunk", "spanning_tree"]:
		for on: int in [0, 1]:
			Rings.forced = on
			_check(sheet.open_note(id), id + " opens")
			await _frames(3)
			var tabs: TabBar = sheet.get("_tabs") as TabBar
			var titles: Array = range(tabs.tab_count).map(func(at: int) -> String: return tabs.get_tab_title(at))
			tabs.current_tab = titles.find("Left out")
			await _frames(2)
			var text: String = " ".join(sheet.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text))
			if id != "spanning_tree":
				_check(text.contains("In the game nothing goes round") == (on == 0 and id != "trunk"), "%s, rule %d: whether anything goes round" % [id, on])
				_check(id == "vlan" or (text.contains("is a ring") or text.contains("are a ring")) == (on == 1), "%s, rule %d: the new words" % [id, on])
			elif on == 1:
				tabs.current_tab = 0
				await _frames(20)
				await _shot("rings_4_note")
				tabs.current_tab = 1
				await _frames(4)
				await _shot("rings_5_note_cisco")
	Rings.forced = 1
	_view.queue_free()
	await _frames(2)


func _said(sheet: SwitchSheet) -> String:
	return (sheet.get("_about") as Label).text


## Nothing of what is said is cut off, and everything has room on the screen.
func _all_is_seen(sheet: SwitchSheet, of: String) -> void:
	var about: Label = sheet.get("_about") as Label
	await _frames(3)
	_check(about.get_visible_line_count() == about.get_line_count() and about.get_line_count() <= SwitchSheet.RING_LINES, "%s: %d of %d lines are seen" % [of, about.get_visible_line_count(), about.get_line_count()])
	if about.autowrap_mode == TextServer.AUTOWRAP_OFF:
		_check(about.get_theme_font("font").get_string_size(about.text, HORIZONTAL_ALIGNMENT_LEFT, -1, about.get_theme_font_size("font_size")).x <= about.size.x, of + ": the line has room")
	var paper: Control = sheet.get_child(0) as Control
	_check(Rect2(0, 0, 1920, 1080).encloses(paper.get_global_rect()) and paper.get_global_rect().encloses(about.get_global_rect()), of + ": the page fits the screen")


func _hover(sheet: SwitchSheet, port: String) -> void:
	_point_at((sheet.get("_ports") as Dictionary)[port] as Control)
	await _frames(3)
	sheet.call("_write_about")


func _click_note(sheet: SwitchSheet, wanted: String) -> void:
	_asked.clear()
	for raw: Node in sheet.find_children("*", "Button", true, false):
		if (raw as Button).text == "Reality note":
			_point_at(raw as Button)
			await _frames(2)
			for pressed: bool in [true, false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = pressed
				event.position = (raw as Button).get_global_rect().get_center()
				event.global_position = event.position
				_view.push_input(event, true)
			break
	await _frames(2)
	_check(_asked == [wanted], "the note that opens is %s: %s" % [wanted, str(_asked)])


func _point_at(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	_view.push_input(event, true)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(ok: bool, what: String) -> void:
	_passed += int(ok)
	_failed += int(not ok)
	if not ok:
		print("  FAILED: " + what)


func _shot(file: String) -> void:
	if _folder == "" or DisplayServer.get_name() == "headless":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_folder.path_join(file + ".png"))
