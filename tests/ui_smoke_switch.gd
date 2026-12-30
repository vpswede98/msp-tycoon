extends "res://tests/screen_test.gd"
## Smoke test for the switch's settings and for the note about changing the network: fake
## state, real clicks and keys, refusals, wrong input, double clicks and Esc.
##
##   godot --path . --script res://tests/ui_smoke_switch.gd [-- <folder for pictures>]
##
## Prints UI_SWITCH_OK and exits 0, or lists what failed and exits 1. With a folder it also
## saves a picture of each state, at 1920x1080 and at 3840x2160.

const Switch := preload("res://ui/sheets/switch_sheet.gd")
const Stop := preload("res://ui/sheets/stop_sheet.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3840, 2160)]
const CLICK_GAP := 0.5
const PLUGGED: Dictionary = {"1": "PC-1", "2": "PC-2", "7": "Bergfors G140", "8": "Tallnet R8, LAN 2", "24": "Tallnet R8, LAN 1"}

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _folder: String = ""
var _view: SubViewport
var _holder: Control
var _asked: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
	_run.call_deferred()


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
	wall.size = Vector2(1920, 1080)
	_view.add_child(wall)
	_holder = Control.new()
	_holder.size = Vector2(1920, 1080)
	_view.add_child(_holder)
	await _ports()
	await _names()
	await _trunk()
	await _full()
	await _plain()
	await _stop()
	if _failures.is_empty():
		print("UI_SWITCH_OK checks=%d" % _checks)
		quit(0)
	else:
		print("UI_SWITCH_FAILED %d of %d" % [_failures.size(), _checks])
		quit(1)


func _device(vlans: Array = [[1, "Office"]]) -> Dictionary:
	var ports: Dictionary = {}
	for number: int in range(1, 25):
		ports[str(number)] = {"mode": "access", "vlan": 1, "allowed": [], "link": PLUGGED.has(str(number))}
	return {"name": "Tallnet S24V", "model": "s24v", "managed": true, "ports": ports,
		"vlans": vlans.map(func(vlan: Array) -> Dictionary: return {"id": vlan[0], "name": vlan[1]})}


func _new_switch() -> SwitchSheet:
	var sheet: SwitchSheet = Switch.new()
	_holder.add_child(sheet)
	_asked.clear()
	sheet.port_vlan_requested.connect(func(port: String, mode: String, vlan: int, allowed: Array) -> void: _asked.append(["port", port, mode, vlan, allowed]))
	sheet.vlan_set_requested.connect(func(id: int, called: String) -> void: _asked.append(["set", id, called]))
	sheet.vlan_remove_requested.connect(func(id: int) -> void: _asked.append(["remove", id]))
	sheet.note_requested.connect(func(id: String) -> void: _asked.append(["note", id]))
	return sheet


func _face(sheet: SwitchSheet, port: int) -> Control:
	return (sheet.get("_ports") as Dictionary)[str(port)] as Control


func _row(sheet: SwitchSheet, id: int) -> Control:
	return (sheet.get("_rows") as Dictionary)[id] as Control


func _part(sheet: Object, member: String) -> Control:
	return sheet.get(member) as Control


func _text_of(sheet: Object, member: String) -> String:
	return str((sheet.get(member) as Control).get("text"))


func _ports() -> void:
	var sheet: SwitchSheet = _new_switch()
	var device: Dictionary = _device([[1, "Office"], [10, "Servers"]])
	sheet.show_switch(device, PLUGGED)
	await _fits(sheet, "two VLANs")
	await _shot("sw_01_two_vlans")
	_check(_label(sheet, "same number") != null, "the first line says what the numbers mean")
	_check(_face(sheet, 1).position.y < _face(sheet, 2).position.y and _face(sheet, 1).position.x == _face(sheet, 2).position.x and _face(sheet, 3).position.x > _face(sheet, 1).position.x, "odd ports on top, even below")
	_check(_text_of(sheet, "_alone") == "", "with everybody in VLAN 1 nobody is alone")
	_check((_part(sheet, "_remove") as Button).disabled and _label(sheet, "It can't be removed") != null, "VLAN 1 stays, and the sheet says why")
	await _click(_part(sheet, "_remove"))
	_check(_asked.is_empty(), "a click on the dead button asks nothing")
	await _hover(_face(sheet, 7))
	_check(_text_of(sheet, "_about") == "Port 7: Bergfors G140. VLAN 1, Office. Together with PC-1, PC-2, Tallnet R8, LAN 2 and 1 more.", "pointed at, a port says what is in it (%s)" % _text_of(sheet, "_about"))
	await _hover(_face(sheet, 12))
	_check(_text_of(sheet, "_about") == "Port 12: nothing plugged in. VLAN 1, Office.", "an empty one says so")
	await _click(_face(sheet, 7))
	_check(_asked.is_empty() and _text_of(sheet, "_status").contains("already"), "a port in the VLAN that is picked is not asked for")
	await _click(_row(sheet, 10))
	await _gap()
	var before: Vector2 = _face(sheet, 7).global_position
	await _click(_face(sheet, 7))
	await _click(_face(sheet, 7))
	_check(_asked == [["port", "7", "access", 10, []]], "a double click moves it once (%s)" % [_asked])
	((device["ports"] as Dictionary)["7"] as Dictionary)["vlan"] = 10.0
	sheet.show_result({"ok": true})
	sheet.show_switch(device, PLUGGED)
	await _settle()
	_check(_text_of(sheet, "_alone") == "Alone in its VLAN so far: port 7 (Bergfors G140). Nothing else is plugged in there.", "alone, and told so")
	_check(bool(_face(sheet, 7).get("is_alone")) and not bool(_face(sheet, 8).get("is_alone")), "with a ring round it")
	_check(_face(sheet, 7).global_position == before and _text_of(sheet, "_status") == "Port 7 is in VLAN 10, Servers.", "nothing moved under the mouse, and it is said back")
	await _hover(_face(sheet, 7))
	await _fits(sheet, "one alone")
	await _shot("sw_02_alone")
	# Two ports quickly after each other are two wishes.
	_asked.clear()
	await _click(_face(sheet, 8))
	await _click(_face(sheet, 9))
	_check(_asked == [["port", "8", "access", 10, []], ["port", "9", "access", 10, []]], "several ports in a row all count")
	sheet.show_result({"ok": false, "text": "The switch does not answer."})
	_check(_text_of(sheet, "_status") == "The switch does not answer." and sheet.vlan_of("9") == 1, "a refusal is said, and the port is where it was")
	for port: String in ["8", "9"]:
		((device["ports"] as Dictionary)[port] as Dictionary)["vlan"] = 10
	sheet.show_switch(device, PLUGGED)
	await _settle()
	_check(_text_of(sheet, "_alone") == "" and sheet.ports_in_words(10) == "ports 7 to 9" and sheet.ports_in_words(1) == "ports 1 to 6, 10 to 24", "together again (%s)" % sheet.ports_in_words(1))
	_face(sheet, 11).grab_focus()
	await _hover(_part(sheet, "_status"))
	await _gap()
	_asked.clear()
	await _key(KEY_ENTER)
	_check(_asked == [["port", "11", "access", 10, []]] and _text_of(sheet, "_about").begins_with("Port 11"), "the keyboard does the same")
	await _click(_button(sheet, "Reality note"))
	_check(_asked.back() == ["note", "vlan"], "it has its note")
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible, "Esc puts it away")
	sheet.queue_free()


func _names() -> void:
	var sheet: SwitchSheet = _new_switch()
	var device: Dictionary = _device()
	var number: LineEdit = _part(sheet, "_number") as LineEdit
	var called: LineEdit = _part(sheet, "_name") as LineEdit
	sheet.set_wanted("vlan")
	sheet.show_switch(device, PLUGGED)
	await _settle()
	_check(number.has_focus() and number.placeholder_text == "" and called.placeholder_text == "", "opens where the step is, with no number put in anybody's mouth")
	await _shot("sw_03_new_vlan")
	await _click(_part(sheet, "_add"))
	_check(_asked.is_empty() and _label(sheet, "It needs a number") != null, "no number, no question")
	await _gap()
	for wrong: Array in [["1", "already a VLAN 1: Office"], ["0", "from 2 to 4094"], ["4095", "from 2 to 4094"]]:
		number.text = wrong[0]
		number.text_submitted.emit(number.text)
		_check(_asked.is_empty() and _label(sheet, wrong[1]) != null and (_part(sheet, "_number_mark")).visible, "%s is refused in words" % wrong[0])
	number.clear()
	number.grab_focus()
	await _type("a2b0-77788")
	_check(number.text == "2077", "the number takes four digits (%s)" % number.text)
	number.text = "20"
	called.text = "   "
	await _click(_part(sheet, "_add"))
	_check(_asked.is_empty() and _part(sheet, "_name_mark").visible and called.has_focus(), "a name of spaces is no name")
	await _fits(sheet, "refused")
	await _shot("sw_04_no_name")
	called.clear()
	await _type("Zeb")
	await _gap()
	await _click(_part(sheet, "_add"))
	await _click(_part(sheet, "_add"))
	_check(_asked == [["set", 20, "Zeb"]], "added once (%s)" % [_asked])
	sheet.show_result({"ok": false, "field": "id", "text": "The switch keeps 20 for itself."})
	_check(number.text == "20" and called.text == "Zeb" and _part(sheet, "_number_mark").visible, "refused, nothing typed is lost")
	called.text_submitted.emit(called.text)
	(device["vlans"] as Array).append({"id": 20.0, "name": "Zeb"})
	# The answer can come before the news or after it.
	sheet.show_result({"ok": true})
	sheet.show_switch(device, PLUGGED)
	await _settle()
	_check(int(sheet.get("_chosen")) == 20 and number.text == "" and _text_of(sheet, "_status").contains("There are no ports in it yet"), "there, and picked, so the ports can be clicked")
	_asked.clear()
	await _gap()
	await _click(_part(sheet, "_rename"))
	_check(called.has_focus() and called.get_selected_text() == "Zeb" and not number.editable and _label(sheet, "Rename VLAN 20") != null, "rename starts with the old name")
	await _type("Zeb och hans polare i Forsmo")
	_check(called.text.length() == 20, "a name has room for twenty letters")
	await _key(KEY_ESCAPE)
	_check(sheet.is_open and called.text == "" and _text_of(sheet, "_status") == "Nothing changed.", "Esc takes back the renaming, not the sheet")
	await _gap()
	await _click(_part(sheet, "_rename"))
	called.text_submitted.emit(called.text)
	_check(_asked.is_empty() and _label(sheet, "New VLAN") != null, "the same name changes nothing")
	await _gap()
	await _click(_part(sheet, "_rename"))
	await _click(_part(sheet, "_form_cancel"))
	_check(_label(sheet, "New VLAN") != null, "Cancel does what Esc does")
	await _gap()
	await _click(_part(sheet, "_rename"))
	called.text = "Forum"
	await _gap()
	await _click(_part(sheet, "_add"))
	_check(_asked == [["set", 20, "Forum"]], "and a new name is asked for")
	(device["vlans"] as Array)[1]["name"] = "Forum"
	sheet.show_switch(device, PLUGGED)
	sheet.show_result({"ok": true})
	_check(sheet.name_of(20) == "Forum" and int(sheet.get("_renaming")) == 0, "it is called that")
	_asked.clear()
	await _gap()
	await _click(_part(sheet, "_remove"))
	_check(_asked == [["remove", 20]], "an empty VLAN goes without a question")
	for port: String in ["7", "8", "15"]:
		((device["ports"] as Dictionary)[port] as Dictionary)["vlan"] = 20
	sheet.show_switch(device, PLUGGED)
	_asked.clear()
	await _gap()
	await _click(_part(sheet, "_remove"))
	_check(_asked.is_empty() and _text_of(sheet, "_question_text") == "Its ports 7, 8, 15 go to VLAN 1." and _part(sheet, "_no").has_focus(), "one with ports asks first")
	await _fits(sheet, "remove?")
	await _shot("sw_05_remove")
	await _key(KEY_ESCAPE)
	_check(sheet.is_open and not _part(sheet, "_question").visible, "Esc keeps it")
	await _gap()
	await _click(_part(sheet, "_remove"))
	await _click(_part(sheet, "_no"))
	_check(_asked.is_empty() and _text_of(sheet, "_status") == "VLAN 20 stays.", "so does Keep it")
	await _gap()
	await _click(_part(sheet, "_remove"))
	await _gap()
	await _click(_part(sheet, "_yes"))
	_check(_asked == [["remove", 20]], "Remove it asks the switch")
	sheet.show_switch(_device(), PLUGGED)
	sheet.show_result({"ok": true})
	_check(int(sheet.get("_chosen")) == 1 and _text_of(sheet, "_status") == "VLAN 20, Forum, is gone.", "gone, and VLAN 1 is picked")
	await _click(_part(sheet, "_close_button"))
	await _settle()
	_check(not sheet.visible, "Close closes")
	sheet.queue_free()


func _trunk() -> void:
	var sheet: SwitchSheet = _new_switch()
	var device: Dictionary = _device([[1, "Office"], [10, "Micke"], [20, "Gittan"], [30, "Zeb"], [40, "Tomas"]])
	sheet.show_switch(device, PLUGGED)
	await _settle()
	_check(not _part(sheet, "_trunk").visible, "a trunk is not what the player meets first")
	await _click(_part(sheet, "_trunk_row"))
	_check(_part(sheet, "_trunk").visible and not _part(sheet, "_form").visible and _label(sheet, "more than one VLAN") != null, "picked, it says what it is for")
	_check((_part(sheet, "_rename") as Button).disabled and (_part(sheet, "_remove") as Button).disabled, "a trunk has no name to change")
	await _click(_button(sheet, "Reality note"))
	_check(_asked == [["note", "trunk"]], "a trunk has a note of its own")
	_asked.clear()
	await _fits(sheet, "trunk, no port")
	await _shot("sw_06_trunk")
	await _click(_face(sheet, 7))
	_check(_asked.is_empty() and _label(sheet, "Port 7 carries") != null, "a click turns up the port and changes nothing yet")
	var tagged: Dictionary = sheet.get("_tagged") as Dictionary
	_check((tagged[1] as CheckBox).disabled and not (tagged[10] as CheckBox).button_pressed, "it starts from what the port is")
	await _click(tagged[10])
	await _click(tagged[20])
	sheet.show_switch(device, PLUGGED)
	await _frames(2)
	tagged = sheet.get("_tagged") as Dictionary
	_check((tagged[10] as CheckBox).button_pressed and (tagged[20] as CheckBox).button_pressed, "news from the switch leaves the ticks")
	await _click((sheet.get("_untagged") as Dictionary)[20])
	_check((tagged[20] as CheckBox).disabled and not (tagged[20] as CheckBox).button_pressed and not (tagged[1] as CheckBox).disabled, "one VLAN cannot go both with and without")
	await _shot("sw_07_trunk_port")
	await _key(KEY_ESCAPE)
	_check(sheet.is_open and _asked.is_empty() and _text_of(sheet, "_status") == "Port 7 is as it was.", "Esc lets go of the port")
	await _gap()
	await _click(_face(sheet, 7))
	await _click(_part(sheet, "_trunk_cancel"))
	_check(_asked.is_empty() and _label(sheet, "Now click a port") != null, "and so does Cancel")
	await _gap()
	await _click(_face(sheet, 7))
	tagged = sheet.get("_tagged") as Dictionary
	for id: int in [30, 10]:
		await _click(tagged[id])
	await _gap()
	await _click(_part(sheet, "_trunk_apply"))
	await _click(_part(sheet, "_trunk_apply"))
	_check(_asked == [["port", "7", "trunk", 1, [10, 30]]], "Apply asks once, in order (%s)" % [_asked])
	sheet.show_result({"ok": false, "text": "The switch does not answer."})
	_check(_label(sheet, "Port 7 carries") != null and (tagged[30] as CheckBox).button_pressed, "refused, the ticks are still there")
	(device["ports"] as Dictionary)["7"] = {"mode": "trunk", "vlan": 1.0, "allowed": [10.0, 30.0], "link": true}
	(device["ports"] as Dictionary)["8"] = {"mode": "trunk", "vlan": 1, "allowed": [10, 20, 30, 40], "link": true}
	(device["ports"] as Dictionary)["1"] = {"mode": "access", "vlan": 40, "allowed": [], "link": true}
	await _gap()
	await _click(_part(sheet, "_trunk_apply"))
	sheet.show_switch(device, PLUGGED)
	sheet.show_result({"ok": true})
	await _settle()
	_check(_text_of(sheet, "_status") == "Port 7 is a trunk: 10, 30 with a tag, 1 without." and _label(sheet, "Now click a port") != null, "done, and ready for the next")
	await _hover(_face(sheet, 8))
	_check(_text_of(sheet, "_about").contains("Trunk: 10, 20, 30, 40 with a tag, 1 without."), "pointed at, it tells it all (%s)" % _text_of(sheet, "_about"))
	_check(_text_of(sheet, "_alone") == "", "a port that shares a VLAN with a trunk is not alone")
	await _shot("sw_08_trunks")
	await _gap()
	await _click(_face(sheet, 7))
	_asked.clear()
	await _gap()
	await _click(_part(sheet, "_trunk_apply"))
	_check(_asked.is_empty() and _text_of(sheet, "_status") == "Nothing changed.", "Apply with nothing changed asks nothing")
	await _click(_row(sheet, 30))
	_check(_part(sheet, "_form").visible and str(sheet.get("_trunk_port")) == "", "back to the simple way")
	await _gap()
	await _click(_face(sheet, 7))
	_check(_asked == [["port", "7", "access", 30, []]], "there a click makes it an ordinary port")
	sheet.show_result({"ok": true})
	_check(_text_of(sheet, "_status").contains("no longer a trunk"), "and that is said")
	await _gap()
	await _click(_part(sheet, "_remove"))
	_check(_text_of(sheet, "_question_text") == "It comes off the trunk.", "a VLAN that is only on a trunk asks too")
	sheet.queue_free()


func _full() -> void:
	var sheet: SwitchSheet = _new_switch()
	var vlans: Array = [[1, "Office"]]
	for i: int in 23:
		vlans.append([100 + i * 170, "Kund %d" % (i + 1)])
	var device: Dictionary = _device(vlans)
	for number: int in range(2, 25):
		((device["ports"] as Dictionary)[str(number)] as Dictionary)["vlan"] = (vlans[number - 1] as Array)[0]
	sheet.show_switch(device, PLUGGED)
	await _fits(sheet, "24 VLANs")
	_check((_part(sheet, "_add") as Button).disabled and _label(sheet, "holds 24 VLANs") != null, "a full switch says what to do")
	var patterns: Dictionary = sheet.get("_patterns") as Dictionary
	var seen: Dictionary = {}
	for id: int in patterns:
		seen[patterns[id]] = true
	_check(patterns.size() == 24 and seen.size() == 24, "24 VLANs have 24 patterns")
	_check(_text_of(sheet, "_alone").begins_with("Each alone in its VLAN so far: port 1 (PC-1), port 2 (PC-2), port 7") and _text_of(sheet, "_alone").ends_with("and 2 more."), "many alone are told in one line")
	_part(sheet, "_scroll").set("scroll_vertical", 900)
	await _shot("sw_09_full")
	await _click(_row(sheet, 100 + 22 * 170))
	var shown: Rect2 = _part(sheet, "_scroll").get_global_rect()
	await _settle()
	_check(shown.grow(1.0).encloses(_row(sheet, 100 + 22 * 170).get_global_rect()), "the one that is picked stays in sight")
	(device["vlans"] as Array).pop_back()
	sheet.show_switch(device, PLUGGED)
	_check(not (_part(sheet, "_add") as Button).disabled and _label(sheet, "holds 24 VLANs") == null and (sheet.get("_patterns") as Dictionary)[270] == patterns[270], "with room again, and the others keep their patterns")
	sheet.queue_free()


func _plain() -> void:
	var sheet: SwitchSheet = _new_switch()
	sheet.show_switch({"name": "Switch", "ports": {}}, {"1": "PC-1"})
	await _fits(sheet, "no settings")
	await _click(_face(sheet, 1))
	_check(_asked.is_empty() and not _part(sheet, "_lower").visible and _label(sheet, "no settings") != null, "a switch without settings has none")
	sheet.queue_free()


func _stop() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stop.json")) as Dictionary
	var firm: Dictionary = {"customers": {"micke": {"state": "paid"}, "zeb": {"state": "paid"}}}
	var server: Dictionary = {"memory": {"total": 1024}, "disk": {"total": 73}}
	var sheet: StopSheet = Stop.new()
	_holder.add_child(sheet)
	_asked.clear()
	sheet.stop_requested.connect(func(what: Array, when: String, told: bool, _by_hand: bool) -> void: _asked.append([what, when, told]))
	sheet.cancel_requested.connect(func() -> void: _asked.append("cancel"))
	sheet.show_stop(words, firm, server, ["network"])
	await _fits(sheet, "the network")
	_check(_label(sheet, "Take the network down") != null and _label(sheet, "change the switch and the router") != null and _label(sheet, "The lid") == null, "the note is about the network, not the server")
	await _click(_button(sheet, "Do it"))
	_check(_asked.is_empty() and _label(sheet, "Now or tonight?") != null, "it wants a time")
	await _click(_button(sheet, "tonight, after 23:00. Jocke does it"))
	await _click(_button(sheet, "tell the customers first"))
	_check(_label(sheet, "Off for 30 minutes, until 23:30.") != null and _label(sheet, "Micke and Zeb") != null, "half an hour, and who is told")
	await _shot("sw_10_stop")
	await _gap()
	await _click(_button(sheet, "Plan it"))
	await _click(_button(sheet, "Plan it"))
	_check(_asked == [[["network"], "tonight", true]], "asked for once (%s)" % [_asked])
	firm["stop"] = {"what": ["network"], "when": "tonight", "told": true}
	sheet.show_stop(words, firm, server, [])
	await _settle()
	_check(_label(sheet, "They know") != null, "planned")
	await _gap()
	await _click(_button(sheet, "Not tonight"))
	_check(_asked.back() == "cancel", "and called off")
	firm.erase("stop")
	sheet.show_stop(words, firm, server, ["network", "mem2"])
	await _settle()
	_check(_label(sheet, "All in one go") != null and _label(sheet, "The lid") != null and _label(sheet, "With the switch out") != null, "together with the memory it says both")
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible, "Esc puts the note away")
	sheet.queue_free()


# ---------------------------------------------------------------------------
# Tools

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)
		print("  FAIL: " + what)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _settle() -> void:
	await create_timer(0.3).timeout
	await process_frame


func _gap() -> void:
	await create_timer(CLICK_GAP).timeout


func _shot(file: String) -> void:
	await _settle()
	if _folder == "" or DisplayServer.get_name() == "headless":
		return
	for wanted: Vector2i in SIZES:
		_view.size = wanted
		await _frames(3)
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(_folder.path_join("%s_%d.png" % [file, wanted.x]))
	_view.size = SIZES[0]
	await _frames(2)


func _fits(sheet: Control, label: String) -> void:
	await _settle()
	var paper := Rect2((sheet.get_child(0) as Control).global_position, (sheet.get_child(0) as Control).size)
	_check(Rect2(0, 0, 1920, 1080).encloses(paper), "%s: the sheet fits the screen (%s)" % [label, paper])
	for raw: Node in sheet.find_children("*", "Control", true, false):
		var control := raw as Control
		if not control.is_visible_in_tree() or not (control is Label or control is BaseButton or control is LineEdit) or _scrolls(control, sheet):
			continue
		_check(paper.grow(1.0).encloses(control.get_global_rect()), "%s: '%s' is inside the paper" % [label, str(control.get("text"))])
		if control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			_check(control.get_theme_font("font").get_string_size(str(control.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x <= control.size.x + 1.0, "%s: '%s' has room" % [label, str(control.get("text"))])


func _scrolls(control: Control, sheet: Control) -> bool:
	var above: Node = control.get_parent()
	while above != sheet:
		if above is ScrollContainer:
			return true
		above = above.get_parent()
	return false


func _hover(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	_view.push_input(event, true)
	await _frames(2)


## A real click in the middle of a control, where the player would click.
func _click(control: Control) -> void:
	_check(control != null and control.is_visible_in_tree(), "there is something to click")
	if control == null:
		return
	await _hover(control)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		_view.push_input(event, true)
	await _frames(3)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_view.push_input(event, true)
	await _frames(3)


func _type(text: String) -> void:
	for i: int in text.length():
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.unicode = text.unicode_at(i)
			event.pressed = pressed
			_view.push_input(event, true)
	await _frames(2)


func _button(node: Node, text: String) -> Button:
	for raw: Node in node.find_children("*", "Button", true, false):
		if (raw as Button).text == text and (raw as Button).is_visible_in_tree():
			return raw as Button
	return null


func _label(node: Node, text: String) -> Label:
	for raw: Node in node.find_children("*", "Label", true, false):
		if (raw as Label).text.contains(text) and (raw as Label).is_visible_in_tree():
			return raw as Label
	return null
