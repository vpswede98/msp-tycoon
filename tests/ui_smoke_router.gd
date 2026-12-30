extends "res://tests/screen_test.gd"
## Smoke test for the router's later pages, the server's own screen and the trace of a
## connection: fake state, every control pressed, refusals, long lists and wrong input.
##
##   godot --path . --script res://tests/ui_smoke_router.gd [-- <folder for pictures>]
##
## Prints UI_ROUTER_OK and exits 0, or lists what failed and exits 1. With a folder it also
## saves a picture of each state, at 1920x1080 and at 3840x2160.

const Icon := preload("res://ui/marker_icon.gd")
const Router5 := preload("res://ui/sheets/router5_sheet.gd")
const Server := preload("res://ui/sheets/server_sheet.gd")
const Trace := preload("res://ui/sheets/trace_sheet.gd")

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3840, 2160)]
## Longer than the time in which a second click counts as the same one.
const CLICK_GAP := 0.5

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _folder: String = ""
var _view: SubViewport
var _holder: Control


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


func _press(sheet: Node, text: String) -> void:
	var button: Button = _visible_button(sheet, text)
	_check(button != null, "there is a visible '%s'" % text)
	if button != null:
		button.pressed.emit()
	await _frames(2)


## Everything on the sheet is inside the paper, and the paper is inside the screen.
func _check_fits(sheet: Control, label: String) -> void:
	await _settle()
	var paper := Rect2((sheet.get_child(0) as Control).global_position, (sheet.get_child(0) as Control).size)
	_check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(paper), label + ": the sheet fits the screen (%s)" % paper)
	for raw: Node in sheet.find_children("*", "Control", true, false):
		var control := raw as Control
		if not control.is_visible_in_tree() or not (control is Label or control is BaseButton or control is LineEdit or control is ScrollContainer) or _scrolls(control, sheet):
			continue
		_check(paper.grow(1.0).encloses(control.get_global_rect()), "%s: '%s' is inside the paper" % [label, str(control.get("text")) if not control is ScrollContainer else "the list"])


func _scrolls(control: Control, sheet: Control) -> bool:
	var above: Node = control.get_parent()
	while above != sheet:
		if above is ScrollContainer:
			return true
		above = above.get_parent()
	return false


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
	await _router_off()
	await _router_dhcp()
	await _router_outside()
	await _router_second()
	await _router_networks()
	await _server()
	await _trace()
	if _failures.is_empty():
		print("UI_ROUTER_OK checks=%d" % _checks)
		quit(0)
	else:
		print("UI_ROUTER_FAILED %d of %d" % [_failures.size(), _checks])
		quit(1)


func _device() -> Dictionary:
	return {"kind": "nat_router", "name": "Tallnet R5", "present": true,
		"ports": {"wan": {"link": true}, "lan1": {"link": true}, "lan2": {"link": false}, "lan3": {"link": false}, "lan4": {"link": false}},
		"lan": {"ip": "192.168.1.1", "mask": "255.255.255.0"},
		"wan": {"mode": "fixed", "ip": "203.0.113.58", "mask": "255.255.255.0", "gateway": "203.0.113.1", "up": true}, "nat": true,
		"dhcp": {"on": false, "first": "", "last": "", "leases": []}, "rules": [], "wide_open": false}


func _new_router(asked: Array) -> Control:
	var router: Control = Router5.new()
	_holder.add_child(router)
	router.connect("dhcp_requested", func(on: bool, first: String, last: String) -> void: asked.append(["dhcp", on, first, last]))
	router.connect("rule_add_requested", func(rule: Dictionary) -> void: asked.append(["add", rule]))
	router.connect("rule_change_requested", func(id: int, rule: Dictionary) -> void: asked.append(["change", id, rule]))
	router.connect("rule_remove_requested", func(id: int) -> void: asked.append(["remove", id]))
	router.connect("rule_move_requested", func(id: int, step: int) -> void: asked.append(["move", id, step]))
	router.connect("second_address_requested", func(ip: String) -> void: asked.append(["second", ip]))
	router.connect("net_requested", func(id: int, net: Dictionary) -> void: asked.append(["net", id, net]))
	router.connect("net_remove_requested", func(id: int) -> void: asked.append(["unnet", id]))
	router.connect("reach_requested", func(from: int, to: int, on: bool) -> void: asked.append(["reach", from, to, on]))
	router.connect("note_requested", func(id: String) -> void: asked.append(["note", id]))
	return router


func _router_off() -> void:
	var router: Control = _new_router([])
	router.call("show_router", _device())
	router.call("set_wanted", "rules")
	await _settle()
	_check(_find_tab_bar(router).tab_count == 2 and _find_label_containing(router, "DHCP") == null, "features off: two pages and nothing about DHCP")
	router.call("set_features", {"dhcp": true, "outside": true})
	_check(_find_tab_bar(router).tab_count == 3 and _find_tab_bar(router).current_tab == 0, "switched on, the new page is there and the open one stays")
	router.call("set_features", {"dhcp": false, "outside": false})
	await _frames(3)
	_check(_find_tab_bar(router).tab_count == 2 and _find_label_containing(router, "DHCP") == null, "switched off again, they are gone")
	router.queue_free()


func _router_dhcp() -> void:
	var asked: Array = []
	var router: Control = _new_router(asked)
	var device: Dictionary = _device()
	router.call("set_features", {"dhcp": true, "outside": true})
	router.call("set_wanted", "dhcp")
	router.call("show_router", device)
	await _check_fits(router, "dhcp off")
	await _shot("01_inside_dhcp_off")
	var box: CheckBox = _box(router, "Hand out addresses to machines that ask")
	var part: Node = router.get("_dhcp_part") as Node
	var edits: Array[LineEdit] = []
	_collect_edits(part, edits)
	_check(box.has_focus() and edits.size() == 3 and edits.all(func(one: LineEdit) -> bool: return one.placeholder_text == ""), "dhcp: opens at the box, and an empty field does not look filled in (focus at %s, %d fields %s)" % [router.get_viewport().gui_get_focus_owner(), edits.size(), edits.map(func(one: LineEdit) -> String: return one.placeholder_text)])
	await _press(part, "Apply")
	_check(asked.is_empty() and _find_label_containing(router, "Tick the box") != null, "dhcp: Apply with nothing done says what to do")
	edits[0].text = "192.168.1.90"
	await _press(part, "Apply")
	router.call("show_router", device)
	_check(asked.is_empty() and edits[0].text == "192.168.1.90", "dhcp: a range typed before the box is ticked is not lost")
	edits[0].clear()
	box.button_pressed = true
	edits[0].grab_focus()
	await _type(_view, "a1x")
	_check(edits[0].text == "1", "dhcp: the field takes digits and dots")
	edits[0].text = "192.168.1.150"
	edits[1].text = "192.168.1.100"
	edits[1].text_submitted.emit(edits[1].text)
	_check(asked == [["dhcp", true, "192.168.1.150", "192.168.1.100"]], "dhcp: Enter asks")
	router.call("show_result", {"ok": false, "field": "last", "text": "The last address, 192.168.1.100, comes before the first, 192.168.1.150. Swap them."})
	router.call("show_router", device)
	_check(edits[1].has_theme_color_override("font_color") and box.button_pressed and edits[1].text == "192.168.1.100", "dhcp: a refused range stays to be mended")
	await _shot("02_inside_dhcp_refused")
	await _press(part, "Revert")
	_check(not box.button_pressed and edits[0].text == "" and _find_label_containing(router, "Swap them") == null, "dhcp: Revert puts it back")
	box.button_pressed = true
	edits[0].text = "192.168.1.100"
	edits[1].text = "192.168.1.150"
	await _press(part, "Apply")
	device["dhcp"] = {"on": true, "first": "192.168.1.100", "last": "192.168.1.150", "leases": []}
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	_check(_find_label(router, "Set. The router hands out 192.168.1.100 to 192.168.1.150.") != null and _find_label_containing(router, "No machine has one") != null, "dhcp: on, and nobody has one yet")
	(device["dhcp"] as Dictionary)["leases"] = [{"device": "laptop", "name": "Micke's laptop", "ip": "192.168.1.100"}]
	router.call("show_router", device)
	_check(_find_label(router, "Right now: on. Micke's laptop has 192.168.1.100.") != null, "dhcp: it says who has which")
	await _shot("03_inside_dhcp_on")
	asked.clear()
	await _press(part, "Apply")
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "dhcp: Apply twice asks once")
	box.button_pressed = false
	await _press(part, "Apply")
	await _press(part, "About DHCP")
	_check(asked == [["dhcp", false, "192.168.1.100", "192.168.1.150"], ["note", "dhcp"]], "dhcp: off keeps the range, and it has its note")
	router.queue_free()


func _rule_of(from: String, port: int, to_ip: String, more: Dictionary = {}) -> Dictionary:
	return {"action": "allow", "from": from, "outside": 1, "proto": "tcp", "port": port, "to_ip": to_ip, "to_port": 0}.merged(more, true)


func _typed_in(router: Control, key: String) -> LineEdit:
	return ((router.get("_rule") as Dictionary)[key] as Dictionary)["edit"] as LineEdit


func _pick(router: Control, key: String, value: Variant) -> CheckBox:
	return (((router.get("_rule") as Dictionary)[key] as Dictionary)["boxes"] as Dictionary)[value] as CheckBox


func _on_row(router: Control, id: int, what: String) -> void:
	var button: Button = router.call("row_button", id, what) as Button
	_check(button != null and not button.disabled, "rule %d has a working %s" % [id, what])
	if button != null:
		button.pressed.emit()
	await _frames(2)


func _escape() -> void:
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	_view.push_input(escape)
	await _frames(2)


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		_view.push_input(event, true)
	await _frames(2)


## Every text on the page has the width it needs.
func _check_room(router: Control, label_text: String) -> void:
	var labels: Array[Label] = []
	_collect_labels((router.get("_pages") as Array)[2] as Node, labels)
	for label: Label in labels:
		if not label.is_visible_in_tree() or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		var wide: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_check(wide <= label.size.x + 1.0, "%s: '%s' has room (%d in %d)" % [label_text, label.text, wide, label.size.x])


func _router_outside() -> void:
	var asked: Array = []
	var router: Control = _new_router(asked)
	var device: Dictionary = _device()
	router.call("set_features", {"dhcp": true, "outside": true})
	router.call("set_wanted", "rules")
	router.call("show_router", device)
	await _check_fits(router, "rules, none")
	await _shot("04_rules_none")
	var from: LineEdit = _typed_in(router, "from")
	var port: LineEdit = _typed_in(router, "port")
	var to_ip: LineEdit = _typed_in(router, "to_ip")
	var to_port: LineEdit = _typed_in(router, "to_port")
	_check(from.has_focus() and _find_label_containing(router, "from the top") != null, "rules: opens in the first field, and says how the list is read")
	_check(_find_label(router, "No rules yet.") != null and _find_label(router, "Everything is stopped.") != null, "rules: an empty list says so, and the last line is there")
	_check(_find_label(router, "Came in at") == null and _visible_button(router, "Cancel") == null, "rules: one address, nothing to choose, and nothing to cancel")
	_check(_find_label_containing(router, "22 is SSH") != null and _find_label_containing(router, "80 is web") != null, "rules: the two ports are explained")
	await _press(router, "Add rule")
	_check(asked.is_empty() and _find_label_containing(router, "Type a port number") != null and port.has_focus(), "rules: no port, no question to the router")
	await _gap()
	port.text = "0"
	await _press(router, "Add rule")
	_check(asked.is_empty() and _find_label_containing(router, "There is no port 0") != null, "rules: 0 is not taken for every port")
	for typed: Array in [["a", "a"], ["all", "all"], ["ALL", "all"], ["8o0", "80"], ["123456789", "12345"], ["x", ""], ["-1", "1"]]:
		port.clear()
		_paste(port, str(typed[0]))
		_check(port.text == str(typed[1]), "rules: '%s' in the port field becomes '%s' (got '%s')" % [typed[0], typed[1], port.text])
	for typed: Array in [["any", "any"], ["Anyone", "anyone"], ["anyones", "anyone"], ["b", ""], ["192.0.2.44x", "192.0.2.44"]]:
		from.clear()
		_paste(from, str(typed[0]))
		_check(from.text == str(typed[1]), "rules: '%s' as the source becomes '%s' (got '%s')" % [typed[0], typed[1], from.text])

	# The first rule, typed by hand.
	from.clear()
	from.grab_focus()
	await _type(_view, "anyone")
	port.clear()
	port.grab_focus()
	await _type(_view, "22")
	to_ip.grab_focus()
	await _type(_view, "192.168.1.30")
	await _gap()
	await _press(router, "Add rule")
	await _press(router, "Add rule")
	_check(asked == [["add", _rule_of("any", 22, "192.168.1.30")]], "rules: a double click asks once, with the whole rule (%s)" % str(asked))
	router.call("show_result", {"ok": false, "field": "to_ip", "text": "10.0.0.9 is not on the inside network. The router can only send to an address from 192.168.1.1 to 192.168.1.254."})
	_check(to_ip.has_theme_color_override("font_color") and to_ip.has_focus() and port.text == "22", "rules: the wrong field is marked, and nothing typed is lost")
	await _check_fits(router, "rules, refused")
	await _shot("05_rules_refused")
	asked.clear()
	to_ip.text_submitted.emit(to_ip.text)
	_check(asked.size() == 1, "rules: Enter in a field asks too")
	device["rules"] = [_rule_of("any", 22, "192.168.1.30", {"id": 1})]
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	await _frames(2)
	_check(_find_label(router, "Everything else is stopped.") != null, "rules: the last line stays under the rules")
	_check(port.text == "" and to_ip.text == "" and from.has_focus() and not to_ip.has_theme_color_override("font_color"), "rules: taken, and the form is empty")
	_check(_find_label(router, "Rule 1 is added: port 22 (SSH) from anyone goes to 192.168.1.30.") != null, "rules: said back in words")
	var only: Button = router.call("row_button", 1, "Up") as Button
	_check(only.disabled and only.tooltip_text.contains("first") and (router.call("row_button", 1, "Down") as Button).disabled, "rules: a rule alone goes nowhere, and the buttons say why")
	for field: String in ["proto", "outside", "action"]:
		port.text = "22"
		port.text_submitted.emit("22")
		router.call("show_result", {"ok": false, "field": field, "text": "The router does not know that one."})
		_check((((router.get("_rule") as Dictionary)[field] as Dictionary)["mark"] as Control).visible and _find_label(router, "The router does not know that one.") != null, "rules: a refused '%s' gets the cross" % field)
	port.text_submitted.emit("22")
	router.call("show_result", {"ok": false, "field": "", "text": "That rule is already in the list."})
	_check(_find_label(router, "That rule is already in the list.") != null and port.text == "22", "rules: a refusal with no field still shows its sentence")

	# A copy: only the port is typed.
	asked.clear()
	await _on_row(router, 1, "Copy")
	_check(port.has_focus() and port.get_selected_text() == "22" and to_ip.text == "192.168.1.30" and from.text == "", "rules: a copy has the rule's values, and the port is ready to be typed over")
	_check(_find_label(router, "New rule, a copy of rule 1") != null and _find_label(router, "That rule is already in the list.") == null, "rules: it says what it is a copy of")
	await _shot("06_rules_copy")
	await _type(_view, "80")
	_check(port.text == "80", "rules: typing takes the place of the old port")
	router.call("show_router", device)
	await _frames(2)
	_check(port.has_focus() and port.text == "80", "rules: news from the router does not take the cursor away")
	await _gap()
	await _press(router, "Add rule")
	_check(asked == [["add", _rule_of("any", 80, "192.168.1.30")]], "rules: a copy is added as a new rule")
	(device["rules"] as Array).append(_rule_of("any", 80, "192.168.1.30", {"id": 2}))
	router.call("show_router", device)
	router.call("show_result", {"ok": true, "text": "Rule 2 is added, but rule 1 above it already decides."})
	_check(_find_label(router, "Rule 2 is added, but rule 1 above it already decides.") != null and _find_label(router, "New rule") != null and _visible_button(router, "Cancel") == null, "rules: the router's own words come before the sheet's")

	# Copy, then Edit, then Cancel.
	asked.clear()
	await _on_row(router, 2, "Copy")
	await _on_row(router, 1, "Edit")
	_check(_find_label(router, "Change rule 1") != null and _visible_button(router, "Save") != null and port.text == "22" and port.has_focus(), "rules: Edit after Copy changes the rule itself")
	var arrows: Array[Control] = []
	_collect_icons((router.call("row_of", 1) as Control).get_child(0).get_child(0), "arrow", arrows)
	_check(arrows.size() == 1, "rules: the rule being changed has an arrow")
	port.text = "2222"
	await _shot("07_rules_edit")
	await _gap()
	await _press(router, "Cancel")
	_check(asked.is_empty() and port.text == "" and _find_label(router, "New rule") != null and _find_label(router, "Nothing changed.") != null, "rules: Cancel leaves it as it was")
	await _on_row(router, 1, "Edit")
	port.text = "2222"
	await _escape()
	_check(bool(router.get("is_open")) and port.text == "" and _find_label(router, "New rule") != null, "rules: Esc takes the change back, not the sheet")
	await _on_row(router, 1, "Edit")
	await _gap()
	await _press(router, "Save")
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "rules: Save with nothing changed asks for nothing")
	await _on_row(router, 1, "Edit")
	from.text = "192.0.2.44"
	to_port.text = "2222"
	await _gap()
	await _press(router, "Save")
	await _press(router, "Save")
	_check(asked == [["change", 1, _rule_of("192.0.2.44", 22, "192.168.1.30", {"to_port": 2222})]], "rules: Save asks once for the change (%s)" % str(asked))
	router.call("show_result", {"ok": false, "field": "from", "text": "192.0.2.44 is not an address."})
	_check(from.has_theme_color_override("font_color") and _visible_button(router, "Save") != null, "rules: refused, it is still being changed")
	port.text_submitted.emit("")
	(device["rules"] as Array)[0] = _rule_of("192.0.2.44", 22, "192.168.1.30", {"id": 1, "to_port": 2222})
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	await _frames(2)
	_check(_find_label(router, "192.168.1.30, port 2222") != null and _visible_button(router, "Save") == null and _find_label_containing(router, "Rule 1 is changed") != null, "rules: changed, and said back")

	# Block has no destination.
	asked.clear()
	await _on_row(router, 1, "Copy")
	await _click(_pick(router, "action", "block"))
	_check(not to_ip.is_visible_in_tree() and not to_port.is_visible_in_tree() and _find_label_containing(router, "Nowhere.") != null, "rules: with Block the destination goes away")
	await _shot("08_rules_block")
	await _gap()
	await _press(router, "Add rule")
	_check(asked == [["add", _rule_of("192.0.2.44", 22, "", {"action": "block"})]], "rules: and it is not sent (%s)" % str(asked))
	router.call("show_result", {"ok": true})
	_check(to_ip.is_visible_in_tree() and _pick(router, "action", "allow").button_pressed, "rules: the next one is an Allow again")
	port.text = "all"
	to_ip.text = "192.168.1.30"
	to_port.text = "8080"
	asked.clear()
	to_port.text_submitted.emit("")
	_check(asked.is_empty() and to_port.has_theme_color_override("font_color"), "rules: every port cannot go to one port")
	to_port.text = "0"
	port.text = "80"
	to_port.text_submitted.emit("")
	_check(asked.is_empty() and _find_label_containing(router, "Leave it empty for the same port") != null, "rules: there is no port 0 on the machine either")
	port.text = "all"
	to_port.text = ""
	await _click(_pick(router, "proto", "any"))
	to_port.text_submitted.emit("")
	_check(asked == [["add", _rule_of("any", 0, "192.168.1.30", {"proto": "any"})]], "rules: 'all' and 'both' ask for everything")
	router.call("show_result", {"ok": true})

	# Nine, with the longest there can be, a block and one that is wide open.
	device["rules"] = _nine_rules(1)
	device["wide_open"] = true
	router.call("set_wanted", "")
	router.call("show_router", device)
	await _check_fits(router, "nine rules")
	_check_room(router, "nine rules")
	await _shot("09_rules_nine")
	_check(_count_labels(router, "wide open") == 1 and _find_label_containing(router, "Every port on 192.168.1.30") != null, "rules: one hand-written mark, and what it means")
	_check(_count_labels(router, "Allow") == 8 and _count_labels(router, "Block") == 1 and _find_label(router, "nowhere") != null, "rules: allow and block are words")
	_check(_find_label_containing(router, "is never reached") != null, "rules: what stands under the wide open one is said to be never reached, right there")
	var reached: Array = (_nine_rules(1) as Array).filter(func(line: Dictionary) -> bool: return int(line["port"]) != 0)
	device["rules"] = reached + [_rule_of("any", 0, "192.168.1.30", {"id": 77, "proto": "any"})]
	router.call("show_router", device)
	await _settle()
	_check(_find_label_containing(router, "is never reached") != null or not (router.get("_rule_scroll") as ScrollContainer).get_v_scroll_bar().visible, "rules: nine are seen without scrolling")
	device["rules"] = _nine_rules(1)
	router.call("show_router", device)
	await _settle()
	asked.clear()
	await _gap()
	(router.call("row_button", 3, "Up") as Button).grab_focus()
	await _on_row(router, 3, "Up")
	await _on_row(router, 3, "Up")
	_check(asked == [["move", 3, -1]], "rules: a double click moves it one step")
	var moved: Array = device["rules"] as Array
	moved.insert(1, moved.pop_at(2))
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	_check(_find_label(router, "Rule 3 is now rule 2.") != null and (router.call("row_button", 3, "Up") as Button).has_focus(), "rules: said back, and the cursor went with it")
	await _gap()
	await _on_row(router, 3, "Up")
	moved.insert(0, moved.pop_at(1))
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	_check((router.call("row_button", 3, "Up") as Button).disabled and (router.call("row_button", 3, "Down") as Button).has_focus(), "rules: at the top only Down is left")
	await _gap()
	asked.clear()
	await _on_row(router, 3, "Down")
	_check(asked == [["move", 3, 1]], "rules: and Down goes down")
	await _on_row(router, 9, "Edit")
	await _gap()
	await _on_row(router, 9, "Remove")
	await _on_row(router, 1, "Remove")
	_check(asked[-1] == ["remove", 9], "rules: a double click takes one away")
	moved.pop_back()
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	_check(_find_label_containing(router, "Removed: ") != null and _find_label(router, "New rule") != null, "rules: a rule that is gone is no longer being changed")
	await _gap()
	await _on_row(router, 1, "Remove")
	router.call("show_result", {"ok": false, "text": "That rule is already gone from the list."})
	_check(_find_label(router, "That rule is already gone from the list.") != null, "rules: a refused removal is said")

	# More than there is room for: the list scrolls, and stays where it was.
	for i: int in 6:
		moved.append(_rule_of("any", 9000 + i, "192.168.1.3", {"id": 20 + i}))
	router.call("show_router", device)
	await _check_fits(router, "fourteen rules")
	var scroll: ScrollContainer = router.get("_rule_scroll") as ScrollContainer
	scroll.scroll_vertical = 100
	await _on_row(router, 22, "Copy")
	await _gap()
	port.text = "9999"
	await _press(router, "Add rule")
	moved.append(_rule_of("any", 9999, "192.168.1.3", {"id": 30}))
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	await _settle()
	_check(scroll.scroll_vertical == 100, "rules: the list stays where it was scrolled (%d)" % scroll.scroll_vertical)
	_check_room(router, "fifteen rules")
	asked.clear()
	await _press(router, "Reality note")
	await _press(router, "About forwarding")
	_check(asked == [["note", "firewall"], ["note", "port_forward"]], "rules: both notes are there")

	# The Close control closes also while a rule is being changed, and it is not kept.
	await _on_row(router, 1, "Edit")
	await _press(router, "Close")
	await _settle()
	_check(not router.visible, "rules: Close closes")
	router.call("show_router", device)
	await _settle()
	_check(_find_label(router, "New rule") != null and port.text == "", "rules: opened again, nothing is half changed")
	await _escape()
	await _settle()
	_check(not router.visible, "rules: with nothing to take back, Esc closes")
	router.queue_free()


func _nine_rules(second: int) -> Array:
	return [_rule_of("192.0.2.44", 22, "192.168.1.30", {"id": 1}), _rule_of("any", 80, "192.168.1.30", {"id": 2}),
		_rule_of("any", 80, "192.168.1.31", {"id": 3, "outside": second}), _rule_of("any", 28500, "192.168.1.32", {"id": 4, "proto": "udp"}),
		_rule_of("192.0.2.90", 22, "192.168.1.33", {"id": 5, "outside": second}), _rule_of("any", 8080, "192.168.1.34", {"id": 6, "outside": second, "to_port": 80}),
		_rule_of("192.168.100.200", 65535, "192.168.100.231", {"id": 7, "outside": second, "proto": "any", "to_port": 65535}),
		_rule_of("192.168.100.200", 0, "", {"id": 8, "action": "block", "proto": "any"}), _rule_of("any", 0, "192.168.1.30", {"id": 9, "proto": "any"})]


func _router_second() -> void:
	var asked: Array = []
	var router: Control = _new_router(asked)
	var device: Dictionary = _device()
	router.call("set_features", {"dhcp": true, "outside": true})
	router.call("show_router", device)
	await _settle()
	_check(_find_label_containing(router, "Second address") == null and _find_label_containing(router, "Came in at") == null, "second: nothing of it before it is switched on")
	router.call("set_features", {"second": true})
	router.call("set_wanted", "second")
	_find_tab_bar(router).current_tab = 1
	await _frames(2)
	await _check_fits(router, "second, none yet")
	var edit: LineEdit = ((router.get("_second") as Dictionary)["ip"] as Dictionary)["edit"] as LineEdit
	var part: Node = router.get("_second_part") as Node
	_check(_find_tab_bar(router).current_tab == 1 and _find_label_containing(router, "Right now: none.") != null, "second: on the Internet page, and there is none yet")
	await _press(part, "Apply")
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "second: Apply with nothing typed asks for nothing")
	edit.grab_focus()
	await _type(_view, "203.0.113.5x8")
	_check(edit.text == "203.0.113.58", "second: digits and dots only")
	edit.text_submitted.emit(edit.text)
	router.call("show_result", {"ok": false, "field": "extra_ip", "text": "The router already has 203.0.113.58 as its first address. The second one is another."})
	router.call("show_router", device)
	_check(asked == [["second", "203.0.113.58"]] and edit.has_theme_color_override("font_color") and edit.text == "203.0.113.58", "second: Enter asks, and a refused one stays to be mended")
	await _check_fits(router, "second, refused")
	await _shot("20_second_refused")
	await _press(part, "Revert")
	_check(edit.text == "" and _find_label_containing(router, "already has") == null, "second: Revert empties it")
	edit.text = "203.0.113.59"
	await _press(part, "Apply")
	(device["wan"] as Dictionary)["extra_ip"] = "203.0.113.59"
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	_check(_find_label(router, "Set. The router answers to 203.0.113.59 too.") != null and _find_label_containing(router, "Right now: 203.0.113.59.") != null, "second: said back, and it is there")
	await _shot("21_second_set")
	await _press(part, "About two addresses")
	_check(asked.back() == ["note", "second_address"], "second: it has its note")

	# Which of the two a rule is for.
	router.call("set_wanted", "rules")
	_find_tab_bar(router).current_tab = 2
	await _settle()
	var port: LineEdit = _typed_in(router, "port")
	var first: CheckBox = _pick(router, "outside", 1)
	var other: CheckBox = _pick(router, "outside", 2)
	_check(first.is_visible_in_tree() and first.text == "203.0.113.58" and other.text == "203.0.113.59" and first.button_pressed, "second: a rule is for the first address until told otherwise")
	await _click(other)
	port.text = "80"
	_typed_in(router, "to_ip").text = "192.168.1.31"
	asked.clear()
	await _gap()
	await _press(router, "Add rule")
	_check(asked == [["add", _rule_of("any", 80, "192.168.1.31", {"outside": 2})]] and not first.button_pressed, "second: a rule says which address it is for")
	router.call("show_result", {"ok": true})
	_check(_find_label_containing(router, "from anyone at 203.0.113.59 goes to 192.168.1.31") != null and first.button_pressed, "second: and so does the line that says it back")

	# All five customers and a few more, with the longest addresses there are.
	device["rules"] = _nine_rules(2)
	device["wide_open"] = true
	router.call("show_router", device)
	await _check_fits(router, "second, nine rules")
	_check_room(router, "second, nine rules")
	await _shot("22_second_rules_nine")
	var line: Control = router.call("row_of", 6) as Control
	_check(_find_label(line, "192.168.1.34, port 80") != null and _find_label(line, "web") != null and _find_label(line, "203.0.113.59") != null,
			"second: 8080 outside and 80 on the machine reads as the web, on its address")
	await _on_row(router, 7, "Edit")
	_typed_in(router, "to_ip").text = "192.168.100.1"
	port.text_submitted.emit("")
	router.call("show_result", {"ok": false, "field": "to_ip", "text": "192.168.100.1 is not on the inside network. The router can only send to an address from 192.168.1.1 to 192.168.1.254, and only when a machine there has that address."})
	await _check_fits(router, "second, nine rules, one refused")
	_check_room(router, "second, refused")
	await _shot("23_second_rules_edit")
	await _escape()

	# Taken away again, its forwards are still there and say what is wrong.
	router.call("set_wanted", "second")
	_find_tab_bar(router).current_tab = 1
	await _frames(2)
	edit.text = ""
	asked.clear()
	await _press(part, "Apply")
	_check(asked == [["second", ""]], "second: emptied, Apply takes it away")
	(device["wan"] as Dictionary)["extra_ip"] = ""
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	router.call("set_wanted", "rules")
	_find_tab_bar(router).current_tab = 2
	await _check_fits(router, "second, taken away")
	_check(other.disabled and other.tooltip_text != "" and _count_labels(router, "second, not set") == 4 and absf(other.global_position.x - (router.call("row_of", 3) as Control).find_children("*", "Label", true, false)[2].global_position.x) < 6.0
			and absf(port.global_position.x - (_find_label(router.call("row_of", 3) as Control, "80") as Control).global_position.x) < 2.0, "second: rules for an address that is gone say so, and there can be no more of them (%s, %d words, %.1f and %.1f)" % [other.disabled, _count_labels(router, "second, not set"),
			other.global_position.x - (router.call("row_of", 3) as Control).find_children("*", "Label", true, false)[2].global_position.x, port.global_position.x - (_find_label(router.call("row_of", 3) as Control, "80") as Control).global_position.x])
	await _shot("24_second_gone")
	await _on_row(router, 3, "Edit")
	_check(other.button_pressed, "second: changing one does not move it in silence")
	var fields: Dictionary = router.get("_rule")
	_check((router.call("_edit", fields, "port") as LineEdit).has_focus(), "Edit starts in Port")
	await _press(router, "Cancel")
	router.call("set_wanted", "rules", 3)
	await _on_row(router, 3, "Edit")
	_check((router.call("_edit", fields, "to_ip") as LineEdit).has_focus(), "Edit starts in Destination when that is what the job is about")
	router.call("set_wanted", "rules")
	await _click(first)
	await _gap()
	asked.clear()
	await _press(router, "Save")
	_check(asked == [["change", 3, _rule_of("any", 80, "192.168.1.31")]], "second: it can be moved to the address that is left")
	router.call("show_result", {"ok": true})
	device["rules"] = [_rule_of("any", 80, "192.168.1.30", {"id": 2})]
	device["wide_open"] = false
	router.call("show_router", device)
	await _frames(2)
	_check(not first.is_visible_in_tree() and _find_label(router, "Came in at") == null, "second: with none of them left there is nothing to choose")
	router.queue_free()


func _box(node: Node, text: String) -> CheckBox:
	for raw: Node in node.find_children("*", "CheckBox", true, false):
		if (raw as CheckBox).text == text:
			return raw as CheckBox
	return null


func _net_of(called: String, ip: String, port: String, more: Dictionary = {}) -> Dictionary:
	return {"name": called, "ip": ip, "mask": "255.255.255.0", "port": port, "tag": 0, "dhcp": {"on": false, "first": "", "last": ""}}.merged(more, true)


func _net_part(router: Control, key: String, part: String = "edit") -> Variant:
	return ((router.get("_net") as Dictionary)[key] as Dictionary)[part]


func _net_pick(router: Control, key: String, value: String) -> CheckBox:
	return (_net_part(router, key, "boxes") as Dictionary)[value] as CheckBox


func _router_networks() -> void:
	var asked: Array = []
	var router: Control = _new_router(asked)
	var device: Dictionary = _device()
	device["name"] = "Tallnet R8"
	device["nets"] = [{"id": 1, "name": "Office", "port": "lan1", "tag": 0, "ip": "192.168.1.1", "mask": "255.255.255.0", "reach": []}]
	var tabs: TabBar = _find_tab_bar(router)
	router.call("set_features", {"nets": true})
	router.call("set_wanted", "rules")
	_check(tabs.tab_count == 3 and tabs.get_tab_title(2) == "Networks" and tabs.current_tab == 0, "networks: without rules it is the third page, and a step about rules does not turn it up")
	router.call("set_wanted", "nets")
	router.call("set_features", {"outside": true, "dhcp": true, "second": true})
	_check(tabs.tab_count == 4 and tabs.get_tab_title(2) == "From outside" and tabs.get_tab_title(3) == "Networks" and tabs.current_tab == 3, "networks: always last, and it stays turned up")
	router.call("show_router", device)
	await _check_fits(router, "networks, one")
	await _shot("30_nets_one")
	var called: LineEdit = _net_part(router, "name")
	var ip: LineEdit = _net_part(router, "ip")
	var mask: LineEdit = _net_part(router, "mask")
	var tag: LineEdit = _net_part(router, "tag")
	_check(_find_label(router, "Tallnet R8") != null and called.has_focus(), "networks: the title is the router's, and the cursor is in the form")
	_check(_find_label(router, "LAN 1, 2, 3, 4") != null and router.call("net_button", 1, "Remove") == null, "networks: the first has every port, and cannot go")
	_check(_find_label_containing(router, "may reach") == null and not tag.is_visible_in_tree() and _find_label(router, "First address") == null, "networks: one network has nobody to reach, and the form is short")
	_check(ip.placeholder_text == "" and mask.placeholder_text == "" and called.placeholder_text == "", "networks: no value is put in anybody's mouth")

	# Everything that is missing is said, one thing at a time.
	await _press(router, "Add network")
	_check(_find_label_containing(router, "Give it a name") != null, "networks: no name")
	called.text = "Servers"
	called.text_submitted.emit(called.text)
	_check(_find_label_containing(router, "needs an address in this network") != null and ip.has_focus(), "networks: no address")
	await _type(_view, "10.20.0.1x")
	_check(ip.text == "10.20.0.1", "networks: an address takes digits and dots")
	ip.text_submitted.emit(ip.text)
	_check(_find_label_containing(router, "how big the network is") != null, "networks: no mask")
	mask.text = "255.255.255.240"
	mask.text_submitted.emit(mask.text)
	_check(asked.is_empty() and _find_label_containing(router, "Which LAN port") != null and (_net_part(router, "port", "mark") as Control).visible, "networks: no port")
	await _click(_net_pick(router, "port", "lan3"))
	await _click(_net_pick(router, "how", "shared"))
	_check(tag.is_visible_in_tree(), "networks: a shared port asks for the tag")
	for wrong: String in ["", "0", "4095"]:
		tag.text = wrong
		tag.text_submitted.emit(wrong)
		_check(asked.is_empty() and _find_label_containing(router, "a tag says which of them") != null, "networks: the tag '%s' is not one" % wrong)
	tag.clear()
	tag.grab_focus()
	await _type(_view, "a20b")
	_check(tag.text == "20", "networks: a tag takes digits")
	await _click(_net_part(router, "dhcp", "box") as Control)
	tag.text_submitted.emit(tag.text)
	_check(asked.is_empty() and _find_label_containing(router, "the first and the last") != null, "networks: handing out needs a range")
	await _check_fits(router, "networks, refused")
	await _shot("31_nets_refused")
	(_net_part(router, "first") as LineEdit).text = "10.20.0.5"
	(_net_part(router, "last") as LineEdit).text = "10.20.0.9"
	await _gap()
	await _press(router, "Add network")
	await _press(router, "Add network")
	var full: Dictionary = {"mask": "255.255.255.240", "tag": 20, "dhcp": {"on": true, "first": "10.20.0.5", "last": "10.20.0.9"}}
	_check(asked == [["net", 0, _net_of("Servers", "10.20.0.1", "lan3", full)]], "networks: a double click asks once, with everything (%s)" % str(asked))
	for field: String in ["name", "ip", "mask", "port", "tag", "first", "last"]:
		ip.text_submitted.emit(ip.text)
		router.call("show_result", {"ok": false, "field": field, "text": "The router cannot take that."})
		_check((_net_part(router, field, "mark") as Control).visible and called.text == "Servers" and _find_label(router, "The router cannot take that.") != null, "networks: a refused '%s' gets the cross, and nothing is lost" % field)
	ip.text_submitted.emit(ip.text)
	(device["nets"] as Array).append(_net_of("Servers", "10.20.0.1", "lan3", full.merged({"id": 2.0, "reach": [1.0]})))
	(device["nets"][0] as Dictionary)["reach"] = [2.0]
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	await _settle()
	_check(called.text == "" and called.has_focus() and _find_label_containing(router, "Servers is added") != null, "networks: added, and the form is empty")
	_check(_find_label(router, "LAN 3, tag 20, no cable") != null and _find_label(router, "10.20.0.5 to .9") != null and _find_label(router, "LAN 1, 2, 3, 4") != null, "networks: a shared port is not taken from the first")

	# Who may reach whom.
	router.call("set_wanted", "reach", -1, PackedStringArray(["Servers", "Office"]))
	await _settle()
	var box: CheckBox = router.call("reach_box", 2, 1) as CheckBox
	_check(box.has_node("Ring") and not (router.call("reach_box", 1, 2) as CheckBox).has_node("Ring"), "networks: the cross it is about is ringed in, and only that one")
	router.call("show_router", device)
	await _settle()
	box = router.call("reach_box", 2, 1) as CheckBox
	_check(box.has_node("Ring"), "networks: and still is when the router has news")
	_check(_find_label(router, "Servers may reach:") != null and box.text == "Office" and box.button_pressed, "networks: a new one may reach the others")
	await _check_fits(router, "networks, two")
	await _shot("32_nets_two")
	asked.clear()
	await _click(box)
	_check(asked == [["reach", 2, 1, false]], "networks: the tick asks")
	router.call("show_result", {"ok": false, "text": "The router does not answer."})
	box = router.call("reach_box", 2, 1) as CheckBox
	_check(box.button_pressed and _find_label(router, "The router does not answer.") != null, "networks: refused, the tick is back")
	await _click(box)
	(device["nets"][1] as Dictionary)["reach"] = []
	router.call("show_router", device)
	router.call("show_result", {"ok": true})
	box = router.call("reach_box", 2, 1) as CheckBox
	_check(not box.button_pressed and box.has_focus() and (router.call("reach_box", 1, 2) as CheckBox).button_pressed and _find_label(router, "Servers may no longer start a connection to Office.") != null, "networks: gone one way only, and said back")

	# Changing, and changing one's mind.
	asked.clear()
	(router.call("net_button", 2, "Edit") as Button).pressed.emit()
	await _frames(2)
	_check(_find_label(router, "Change Servers") != null and tag.text == "20" and _net_pick(router, "port", "lan3").button_pressed and (_net_part(router, "first") as LineEdit).text == "10.20.0.5", "networks: Edit has all its values")
	await _escape()
	_check(router.get("is_open") and _find_label(router, "New network") != null and called.text == "", "networks: Esc takes back the change, not the sheet")
	(router.call("net_button", 2, "Edit") as Button).pressed.emit()
	await _gap()
	await _press(router, "Save")
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "networks: Save with nothing changed asks nothing")
	(router.call("net_button", 2, "Edit") as Button).pressed.emit()
	await _gap()
	await _press(router, "Cancel")
	_check(_find_label(router, "New network") != null, "networks: Cancel does the same as Esc")
	(router.call("net_button", 2, "Edit") as Button).pressed.emit()
	await _click(_net_pick(router, "how", "whole"))
	await _click(_net_part(router, "dhcp", "box") as Control)
	await _shot("33_nets_edit")
	await _gap()
	await _press(router, "Save")
	_check(asked.size() == 1 and asked[0][1] == 2 and int(asked[0][2]["tag"]) == 0 and not bool(asked[0][2]["dhcp"]["on"]) and asked[0][2]["reach"] == [], "networks: the whole port has no tag, and what it may reach goes along (%s)" % str(asked))
	(device["nets"][1] as Dictionary).merge(asked[0][2] as Dictionary, true)
	router.call("show_result", {"ok": true})
	router.call("show_router", device)
	await _frames(2)
	_check(_find_label(router, "LAN 1, 2, 4") != null and _find_label(router, "LAN 3, no cable") != null, "networks: a whole port is taken from the first")
	asked.clear()
	(router.call("net_button", 1, "Edit") as Button).pressed.emit()
	await _frames(2)
	_check(_find_label_containing(router, "are on the Inside page") != null and not ip.is_visible_in_tree(), "networks: the first is only renamed here")
	await _check_fits(router, "networks, the first")
	called.text = "Garaget"
	called.text_submitted.emit(called.text)
	_check(asked.size() == 1 and asked[0][1] == 1 and asked[0][2]["name"] == "Garaget" and asked[0][2]["ip"] == "192.168.1.1", "networks: with everything else as it was")
	router.call("show_result", {"ok": true})
	asked.clear()
	await _gap()
	(router.call("net_button", 2, "Remove") as Button).pressed.emit()
	(router.call("net_button", 2, "Remove") as Button).pressed.emit()
	_check(asked == [["unnet", 2]], "networks: a double click removes one")
	await _press(router, "Reality note")
	await _press(router, "About subnets")
	_check(asked.slice(1) == [["note", "between_networks"], ["note", "subnet"]], "networks: both notes")

	# As many as it holds, one for every customer.
	for id: int in range(3, 17):
		(device["nets"] as Array).append(_net_of("Kund %d Myrtorpets Färg" % id, "172.16.%d.1" % (id * 10), "lan4", {"id": id, "tag": id * 10, "reach": [1, 2, 3], "dhcp": {"on": true, "first": "172.16.%d.100" % (id * 10), "last": "172.16.%d.150" % (id * 10)}}))
	router.call("show_router", device)
	await _check_fits(router, "networks, sixteen")
	_check((router.get("_net_go") as Button).disabled and _find_label_containing(router, "holds 16 networks") != null, "networks: full, and it says what to do")
	await _shot("34_nets_sixteen")
	called.text_submitted.emit("x")
	_check(asked.size() == 3, "networks: Enter does not get round it")
	await _escape()
	await _settle()
	_check(not router.visible, "networks: Esc closes the sheet when nothing is being changed")
	router.call("set_features", {"nets": false})
	_check(tabs.tab_count == 3 and tabs.get_tab_title(2) == "From outside", "networks: switched off, the page is gone")
	router.queue_free()


func _server() -> void:
	var asked: Array = []
	var sheet: Control = Server.new()
	_holder.add_child(sheet)
	sheet.connect("power_requested", func(on: bool) -> void: asked.append(["power", on]))
	sheet.connect("address_requested", func(ip: String, mask: String, gateway: String) -> void: asked.append(["address", ip, mask, gateway]))
	sheet.connect("note_requested", func(id: String) -> void: asked.append(["note", id]))
	var device: Dictionary = {"name": "Bergfors G140", "kind": "server", "power": false, "level": false, "ip": "", "mask": "", "gateway": "", "dns": "",
		"memory": {"total": 1024, "own": 192, "used": 0, "free": 832}, "disk": {"total": 73, "own": 8, "used": 0, "free": 65}, "machines": []}
	sheet.call("set_wanted", "power")
	sheet.call("show_server", device)
	await _settle()
	var key: Button = sheet.get("_power") as Button
	var edits: Array[LineEdit] = []
	_collect_edits(sheet, edits)
	_check(not edits[0].is_visible_in_tree() and _find_label(sheet, "Off") != null and key.has_focus(), "server: off, the glass is dark and the button has the focus")
	key.pressed.emit()
	key.pressed.emit()
	_check(asked == [["power", true]], "server: a double click on the power asks once")
	sheet.call("show_result", {"ok": false, "text": "The server stands crooked, and the disks should not spin like that. Put something under the low corner first."})
	_check(_find_label_containing(sheet, "stands crooked") != null, "server: the refusal is beside the button")
	await _check_fits(sheet, "server off")
	await _shot("10_server_refused")
	await _gap()
	key.pressed.emit()
	device["power"] = true
	sheet.call("show_server", device)
	sheet.call("show_result", {"ok": true})
	sheet.call("set_wanted", "address")
	await _settle()
	_check(edits[0].is_visible_in_tree() and _find_label(sheet, "On") != null and _find_label_containing(sheet, "stands crooked") == null, "server: on, the screen shows and the refusal is gone")
	await _shot("11_server_on")
	edits[0].grab_focus()
	await _type(_view, "1a9")
	_check(edits[0].text == "19", "server: the fields take digits and dots")
	edits[0].text = "192.168.1.255"
	edits[1].text = "255.255.255.0"
	edits[2].text = "192.168.1.1"
	asked.clear()
	edits[2].text_submitted.emit("")
	_check(asked == [["address", "192.168.1.255", "255.255.255.0", "192.168.1.1"]], "server: Enter asks with all three")
	sheet.call("show_result", {"ok": false, "field": "ip", "text": "192.168.1.255 is the broadcast address of this network. Pick one from 192.168.1.1 to 192.168.1.254."})
	sheet.call("show_server", device)
	_check(edits[0].text == "192.168.1.255" and _find_label(sheet, "x") != null and _find_label_containing(sheet, "! 192.168.1.255 is the broadcast") != null, "server: a refused address stays, with a mark and a sentence")
	await _check_fits(sheet, "server refused address")
	await _shot("12_server_bad_address")
	edits[0].text = "192.168.1.5"
	await _press(sheet, "Apply")
	device["ip"] = "192.168.1.5"
	device["mask"] = "255.255.255.0"
	device["gateway"] = "192.168.1.1"
	sheet.call("show_server", device)
	sheet.call("show_result", {"ok": true})
	_check(_find_label(sheet, "Saved. Its address is 192.168.1.5.") != null and _find_label(sheet, "x") == null, "server: saved, said back")
	asked.clear()
	await _press(sheet, "Apply")
	_check(asked.is_empty() and _find_label(sheet, "Nothing changed.") != null, "server: Apply twice asks once")
	device["memory"] = {"total": 1024, "own": 192, "used": 768, "free": 64}
	device["disk"] = {"total": 73, "own": 8, "used": 65, "free": 0}
	device["machines"] = [{"id": "vm1", "name": "forum", "on": true}, {"id": "vm2", "name": "x", "on": false}, {"id": "vm3", "name": "y", "on": true}]
	sheet.call("set_wanted", "")
	sheet.call("show_server", device)
	_check(_find_label(sheet, "3 machines on it. Running: 2.") != null and _find_label_containing(sheet, "given to machines 768 MB") != null, "server: the numbers are said")
	var bars: Dictionary = sheet.get("_bars") as Dictionary
	_check(("free" in ((bars["memory"] as Dictionary)["bar"] as Node).get("blocks")) and not ("free" in ((bars["disk"] as Dictionary)["bar"] as Node).get("blocks")), "server: only the full bar looks full")
	await _shot("13_server_nearly_full")
	asked.clear()
	await _gap()
	key.pressed.emit()
	await _frames(2)
	_check(asked.is_empty() and _find_label_containing(sheet, "2 machines are running") != null and not edits[0].is_visible_in_tree(), "server: with machines running it asks first")
	_check(_visible_button(sheet, "Leave it on").has_focus(), "server: the careful answer has the focus")
	await _shot("14_server_switch_off")
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	_view.push_input(escape)
	await _frames(2)
	_check(bool(sheet.get("is_open")) and edits[0].is_visible_in_tree() and asked.is_empty(), "server: Esc takes the question back, not the sheet")
	await _gap()
	key.pressed.emit()
	await _press(sheet, "Leave it on")
	_check(asked.is_empty() and edits[0].is_visible_in_tree(), "server: 'Leave it on' does")
	await _gap()
	key.pressed.emit()
	await _press(sheet, "Switch off")
	_check(asked == [["power", false]], "server: 'Switch off' asks once")
	device["power"] = false
	sheet.call("show_server", device)
	sheet.call("show_result", {"ok": true})
	_check(not edits[0].is_visible_in_tree() and _find_label(sheet, "Off") != null, "server: dark again")
	await _press(sheet, "Reality note")
	_check(asked[-1] == ["note", "server_space"], "server: it has its note")
	sheet.call("close_sheet")
	await _settle()
	_check(not sheet.visible, "server: it closes")
	sheet.queue_free()


func _hop(device: String, name: String, port_in: String, port_out: String, what: String, ok: bool = true) -> Dictionary:
	return {"device": device, "name": name, "in": port_in, "out": port_out, "what": what, "ok": ok, "key": ""}


func _trace() -> void:
	var trace: Control = Trace.new()
	_holder.add_child(trace)
	var notes: Array = []
	trace.connect("note_requested", func(id: String) -> void: notes.append(id))
	var start: Array = [
		_hop("net:micke", "Micke's computer at home", "eth0", "eth0", "Sent the connection to 203.0.113.58, port 22."),
		_hop("isp", "Stadsnät", "", "", "Sent the connection down the fibre to 203.0.113.58."),
		_hop("fibre", "Fibre box", "", "lan", "Carried it in on the fibre from Stadsnät.")]
	var blocked: Dictionary = {"code": "BLOCKED_BY_FIREWALL", "from": "net:micke", "target": "203.0.113.58", "name": "vrangbo.example",
		"port": 22, "proto": "tcp", "service": "SSH", "title": "The firewall stopped port 22", "check": "Open TCP port 22 on the router's page From outside.",
		"plain": "The router's firewall stopped it at the door: nothing from the internet comes in on port 22 until you open it.",
		"text": "The connection reached Tallnet R5, but no line in its firewall list lets TCP port 22 in.",
		"forward": start + [_hop("router5", "Tallnet R5", "wan", "", "No line in the firewall list lets port 22 in. Dropped.", false)],
		"back": [], "fail_device": "router5", "times_ms": []}
	trace.call("show_result", blocked)
	await _check_fits(trace, "trace, blocked")
	await _shot("20_trace_blocked")
	_check(_find_label(trace, "Connection trace") != null and _find_label_containing(trace, "Connection to vrangbo.example, TCP port 22 (SSH)") != null, "trace: it is called a connection, with its port")
	_check(_find_label(trace, "Out on the internet") != null and _find_label(trace, "In the garage") != null, "trace: it says which side each hop is on")
	_check(_find_label(trace, "Micke's computer at home") != null and _find_label_containing(trace, "ping") == null, "trace: a host far away has no socket, and nothing is called a ping")
	_check(_find_label(trace, "Tallnet R5, in at INTERNET") != null, "trace: the router's port by its printed name")
	await _press(trace, "Reality note")
	var long_name: String = "vrangbo-forum-server"
	var there: Array = start + [
		_hop("router5", "Tallnet R5", "wan", "lan1", "The firewall list lets port 22 in. Forwarded it to 192.168.1.30 and put that address on it."),
		_hop("switch", "Switch", "1", "7", "Passed it from port 1 to port 7."),
		_hop("server", "Bergfors G140", "eth0", "", "Passed it on to %s, one of the machines inside it." % long_name),
		_hop("vm1", long_name, "eth0", "", "Port 22 is open. Something is listening.")]
	var home: Array = there.duplicate(true)
	home.reverse()
	for raw: Variant in home:
		(raw as Dictionary)["what"] = "Passed the answer on."
	(home[3] as Dictionary)["what"] = "Knew this answer belongs to a connection it let in. Put its own address, 203.0.113.58, on it as the sender. Passed it on through INTERNET."
	var good: Dictionary = {"code": "OK", "from": "net:micke", "target": "203.0.113.58", "name": "", "port": 22, "proto": "tcp", "service": "SSH",
		"title": "Port 22 answered", "plain": "It worked: Micke reached %s on port 22." % long_name, "text": "", "check": "", "forward": there, "back": home,
		"fail_device": "", "times_ms": []}
	trace.call("show_result", good)
	await _check_fits(trace, "trace, all the way")
	await _shot("21_trace_ok")
	_check(_find_label(trace, long_name) != null and _find_label(trace, "Bergfors G140, in at its network port") != null, "trace: a machine is named without a socket, the server with one")
	await _press(trace, "Reality note")
	var off: Dictionary = good.duplicate(true)
	off["code"] = "MACHINE_OFF"
	off["fail_device"] = "server"
	off["back"] = []
	((off["forward"] as Array)[6] as Dictionary).merge({"ok": false, "what": "Is switched off. Nothing in it answers."}, true)
	off["plain"] = "%s is switched off: start it in the Server window." % long_name
	off["check"] = "Start the machine in the Server window on PC-1."
	trace.call("show_result", off)
	await _settle()
	var line: Control = _find_label(trace, "stopped")
	var scroll: Control = trace.get("_scroll") as Control
	_check(line != null and scroll.get_global_rect().encloses(line.get_global_rect()), "trace: the hop that stopped is in view on a long path")
	await _shot("22_trace_machine_off")
	await _press(trace, "Reality note")
	var inside: Dictionary = {"code": "PORT_CLOSED", "from": "pc1", "target": "192.168.1.5", "name": "", "port": 8080, "proto": "udp", "service": "",
		"title": "Nothing listens on port 8080", "plain": "The server is there, but nothing on it listens on port 8080.", "text": "", "check": "Check the number.",
		"forward": [_hop("pc1", "PC-1", "", "eth0", "Sent it straight to 192.168.1.5. Same subnet."), _hop("server", "Bergfors G140", "eth0", "", "Nothing listens there.", false)],
		"back": [], "fail_device": "server", "times_ms": []}
	trace.call("show_result", inside)
	await _settle()
	_check(_find_label(trace, "In the garage") == null and _find_label_containing(trace, "Connection to 192.168.1.5, UDP port 8080") != null, "trace: a path that stays in the garage has no sides")
	_check(notes == ["firewall", "port_forward", "vps"], "trace: the note goes with how it ended")
	trace.call("show_result", {"code": "NO_LEASE", "from": "laptop", "target": "192.168.1.30", "port": 22, "forward": [], "back": []})
	await _settle()
	_check(_find_label(trace, "The connection never left the sender.") != null, "trace: one with no hops says so")
	await _shot("23_trace_bare")
	trace.queue_free()


## What the engine's own paste does: put the text in, then report the change.
func _paste(edit: LineEdit, text: String) -> void:
	edit.insert_text_at_caret(text)
	edit.text_changed.emit(edit.text)


## Type into whatever has the focus in `view`, one key at a time.
func _type(view: Viewport, text: String) -> void:
	for i: int in text.length():
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.unicode = text.unicode_at(i)
			event.pressed = pressed
			view.push_input(event, true)
	await _frames(2)


func _collect_labels(node: Node, into: Array[Label]) -> void:
	if node is Label:
		into.append(node as Label)
	for child: Node in node.get_children():
		_collect_labels(child, into)


func _collect_icons(node: Node, icon_name: String, into: Array[Control]) -> void:
	if node.get_script() == Icon and str(node.get("icon")) == icon_name:
		into.append(node as Control)
	for child: Node in node.get_children():
		_collect_icons(child, icon_name, into)


func _visible_button(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		var button := child as Button
		if button != null and button.text == text and button.is_visible_in_tree():
			return button
		var deeper: Button = _visible_button(child, text)
		if deeper != null:
			return deeper
	return null


func _find_label(node: Node, text: String) -> Label:
	for child: Node in node.get_children():
		var label := child as Label
		if label != null and label.text == text and label.is_visible_in_tree():
			return label
		var deeper: Label = _find_label(child, text)
		if deeper != null:
			return deeper
	return null


func _find_label_containing(node: Node, text: String) -> Label:
	for child: Node in node.get_children():
		var label := child as Label
		if label != null and label.text.contains(text) and label.is_visible_in_tree():
			return label
		var deeper: Label = _find_label_containing(child, text)
		if deeper != null:
			return deeper
	return null


func _count_labels(node: Node, text: String) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		var label := child as Label
		if label != null and label.text == text and label.is_visible_in_tree():
			total += 1
		total += _count_labels(child, text)
	return total


func _collect_edits(node: Node, into: Array[LineEdit]) -> void:
	for child: Node in node.get_children():
		if child is LineEdit:
			into.append(child as LineEdit)
		_collect_edits(child, into)


func _find_tab_bar(node: Node) -> TabBar:
	for child: Node in node.get_children():
		if child is TabBar:
			return child as TabBar
		var deeper: TabBar = _find_tab_bar(child)
		if deeper != null:
			return deeper
	return null
