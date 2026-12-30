extends "res://tests/screen_test.gd"
## The list about the October update with its paper and its plan, and an invoice of every kind the clinic's autumn has.
##   godot --headless --audio-driver Dummy --path . --script res://tests/night_sheets_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/night_sheets_smoke.gd -- out=C:/pictures size=3440x1440

var window_size := Vector2i(1920, 1080)
var _out: String = ""
var _case: RefCounted
var _host: GameHost
var _failed: int = 0
var _passed: int = 0
var _asked: Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(_out)
		elif arg.begins_with("size="):
			var parts: PackedStringArray = arg.trim_prefix("size=").split("x")
			window_size = Vector2i(parts[0].to_int(), parts[1].to_int())
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = window_size
	_case = (load("res://tests/case_care_c2.gd") as GDScript).new()
	await _list("zeb")
	await _list("nobody")
	await _invoices()
	for line: String in (_case.get("failures") as PackedStringArray):
		_check(false, line)
	print("NIGHT_SHEETS %s %s, %d passed, %d failed" % ["OK" if _failed == 0 else "FAILED", str(window_size), _passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------

func _list(who: String) -> void:
	_host = _case.call("at", "rest", "nobody")
	var sheet := UpdateListSheet.new()
	sheet.left_room = 368.0
	root.add_child(sheet)
	# Who can go is a stand-in: what the rules say about that has its own tests.
	var goer: Dictionary = {"who": "zeb", "kind": "zeb", "called": "Zeb"} if who == "zeb" else {}
	var show: Callable = func() -> void: sheet.show_list(_care()["updates"], goer, [], _care()["plan"], _day())
	sheet.go_requested.connect(func(site: String) -> void: _asked.append(["go", site]))
	sheet.send_requested.connect(func(errand: String, ids: Array) -> void: _asked.append([errand, ids]))
	sheet.office_added.connect(func() -> void: _asked.append("ours"))
	sheet.plan_requested.connect(func(sites: Array, day: int, at: String) -> void:
		_asked.append([sites, day, at])
		var reply: Dictionary = _host.submit(PlanUpdatesCommand.new(sites, day, at))
		show.call()
		sheet.show_result(reply))
	show.call()
	await _frames(20)
	_check((_care()["updates"] as Array).size() == 22, "two, seventeen and three")
	_check(_on_screen(sheet), "all of it is on the screen")
	await _picture("list_%s_1" % who)
	_check(_shown(sheet, "ours", "add") and not _shown(sheet, "ours", "plan"), "ours are not on the list yet")
	_check(_shown(sheet, "mill", "send") == not goer.is_empty(), "somebody can be sent when there is somebody")
	_asked = []
	await _click(_group(sheet, "mill", "go"), true)
	_check(_asked == [["go", "mill"]], "a double click goes once: %s" % str(_asked))
	await _click(_group(sheet, "ours", "add"))
	_check(_asked[-1] == "ours" and _shown(sheet, "ours", "plan"), "now they can be planned as well")
	if not goer.is_empty():
		await _paper(sheet)
	await _plan(sheet, who)
	sheet.close_sheet()
	await create_timer(0.3).timeout
	_check(not sheet.visible, "it goes away")
	sheet.queue_free()
	await _frames(3)


func _paper(sheet: UpdateListSheet) -> void:
	for errand: String in CareErrand.REST_LINES:
		await _click(_group(sheet, errand.trim_prefix("rest_"), "send"))
		var pad: SlipPad = sheet.get("_pad")
		var give: Button = sheet.get("_give")
		_check(pad.is_visible_in_tree() and pad.rows.size() == (CareErrand.REST_LINES[errand] as Array).size() and give.disabled, "%s: an empty paper cannot be given" % errand)
		_check((sheet.get("_paper_problem") as Label).text != "", "and it says why")
		_check(pad.rows.all(func(row: CallRow) -> bool: return not row.text.contains("{") and row.position.y + row.size.y <= pad.size.y), "every line is whole and has room")
		await _picture("paper_%s" % errand)
		await _click(pad.rows[0])
		await _click(pad.rows[1])
		_asked = []
		await _click(give, true)
		_check(_asked.size() == 1 and _asked[0][0] == errand and (_asked[0][1] as Array).size() == 2, "it is given once: %s" % str(_asked))
		sheet.show_result({"ok": false, "text": "Nobody who works for us can go there now."})
		_check(pad.is_visible_in_tree(), "refused, the paper stays")
		await _click(give)
		sheet.show_result({"ok": true, "go_day": _day() + 1})
		_check(not pad.is_visible_in_tree() and (sheet.get("_said") as Label).text.contains("Zeb"), "and then the list says when: " + (sheet.get("_said") as Label).text)


func _plan(sheet: UpdateListSheet, who: String) -> void:
	await _click(_group(sheet, "school", "plan"))
	await _picture("plan_%s" % who)
	_check(not (sheet.get("_day_before") as Button).is_visible_in_tree() or (sheet.get("_day_before") as Button).disabled, "not before tomorrow")
	await _click(sheet.get("_day_after"))
	await _click((sheet.get("_boxes") as Dictionary)["mill"])
	await _key(KEY_ESCAPE)
	_check(sheet.is_open and (sheet.get("_list_page") as Control).visible, "Escape goes back to the list")
	await _click(_group(sheet, "school", "plan"))
	await _click((sheet.get("_boxes") as Dictionary)["school"])
	_asked = []
	await _click(_named(sheet, "Plan it"))
	_check((sheet.get("_plan_page") as Control).visible and (sheet.get("_plan_problem") as Label).text != "", "without a place it is refused: " + (sheet.get("_plan_problem") as Label).text)
	await _click((sheet.get("_boxes") as Dictionary)["school"])
	await _click(_named(sheet, "Plan it"), true)
	_check(_asked.size() == 2 and _asked[-1] == [["school"], _day() + 1, "02:00"], "it is planned once: %s" % str(_asked))
	var school: Dictionary = (sheet.get("_groups") as Dictionary)["school"]
	_check((school["planned"] as Label).visible and not ((sheet.get("_groups") as Dictionary)["mill"]["planned"] as Label).visible, "and stands under the school, and nowhere else")
	await _picture("planned_%s" % who)


# ---------------------------------------------------------------------------

func _invoices() -> void:
	var sheet := InvoiceSheet.new()
	root.add_child(sheet)
	var firm: Dictionary = (_host.get_state()["firm"] as Dictionary).duplicate(true)
	var words: Dictionary = OutWork.read_file("res://data/invoice.json")
	# Only the one from the clinic's autumn, so that it is the page on top.
	firm.merge({"invoices": [], "customers": {}, "current": ""}, true)
	(firm["care"] as Dictionary)["night"] = {"day": _day()}
	var id: int = 900
	for kind: String in InvoiceSheet.CARE_DONE:
		firm["care"]["due"] = []
		firm["care"]["invoices"] = [{"id": id, "kind": kind, "amount": 7425 if kind == "night" else 600, "sent_day": _day(), "due_day": _day() + 10, "paid_day": -1}]
		for other: String in ["clinic", "mill"]:
			if firm.has(other):
				firm[other]["invoices"] = []
				firm[other]["due"] = []
		sheet.show_invoice(words, firm)
		await _frames(4)
		var line: String = str(words["care"][kind + "_line"]).get_slice("{", 0)
		_check(line != "" and _reads(sheet, line), "%s has its line" % kind)
		if kind == "night":
			_check(_reads(sheet, "11") and _reads(sheet, "Hours") and _reads(sheet, "675"), "the night is by the hour")
		_check(_reads(sheet, "Kvarnbackens") == not kind.begins_with("updates"), "%s goes to whoever it was done for" % kind)
		await _picture("invoice_" + kind)
	sheet.queue_free()


# ---------------------------------------------------------------------------

func _check(is_so: bool, what: String) -> void:
	if is_so:
		_passed += 1
	else:
		_failed += 1
		print("  not so: " + what)


func _care() -> Dictionary:
	return _host.get_state()["firm"]["care"]


func _day() -> int:
	return int(_host.get_state()["firm"]["day"])


func _group(sheet: UpdateListSheet, site: String, key: String) -> Button:
	return (sheet.get("_groups") as Dictionary)[site][key]


func _shown(sheet: UpdateListSheet, site: String, key: String) -> bool:
	return _group(sheet, site, key).is_visible_in_tree()


func _on_screen(sheet: Sheet) -> bool:
	return root.get_visible_rect().encloses((sheet.get("_paper") as Control).get_global_rect())


func _reads(under: Node, text: String) -> bool:
	return under.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.is_visible_in_tree() and label.text.contains(text))


func _named(under: Node, text: String) -> Button:
	for button: Button in under.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _click(control: Control, twice: bool = false) -> void:
	_check(control != null and control.is_visible_in_tree(), "there is something to click")
	if control == null:
		return
	await create_timer(0.47).timeout
	var at: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	for _time: int in 2 if twice else 1:
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = at
			click.global_position = at
			root.push_input(click)
	await _frames(3)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
	await _frames(3)


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _picture(called: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("%s_%d.png" % [called, window_size.x]))
