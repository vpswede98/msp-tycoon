extends "res://tests/screen_test.gd"
## Smoke test for the paper interface: builds every sheet, opens it with sample data,
## presses its controls, closes it, and checks the settings file and graphics presets.
##
##   godot --headless --path . --script res://tests/ui_smoke.gd
##
## Prints UI_SMOKE_OK and exits 0, or lists what failed and exits 1. It cannot judge how
## anything looks.

const Paper := preload("res://ui/paper_theme.gd")
const Icon := preload("res://ui/marker_icon.gd")
const SheetBase := preload("res://ui/sheets/sheet.gd")
const Trace := preload("res://ui/sheets/trace_sheet.gd")
const Router := preload("res://ui/sheets/router_sheet.gd")
const Note := preload("res://ui/sheets/note_sheet.gd")
const Jobs := preload("res://ui/sheets/jobs_sheet.gd")
const Isp := preload("res://ui/sheets/isp_sheet.gd")
const Shop := preload("res://ui/sheets/shop_sheet.gd")
const Cash := preload("res://ui/sheets/cashbook_sheet.gd")
const Calendar := preload("res://ui/sheets/calendar_sheet.gd")
const Router5 := preload("res://ui/sheets/router5_sheet.gd")
const PaperPage := preload("res://ui/sheets/paper_sheet.gd")
const Pause := preload("res://ui/pause_menu.gd")
const Screen := preload("res://ui/pc_screen/pc_screen.gd")
const Filter := preload("res://ui/address_filter.gd")
const Settings := preload("res://game/settings/game_settings.gd")
const Presets := preload("res://game/settings/graphics_presets.gd")

const TEST_SETTINGS := "user://ui_smoke_settings.cfg"
## The game is laid out for this size. Without a window the root has no size to ask.
const SCREEN := Vector2(1920, 1080)

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0


func _initialize() -> void:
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
	# Long enough for the drop-in and leave tweens to finish.
	await create_timer(0.3).timeout
	await process_frame


func _open_close(sheet: Control, label: String) -> void:
	_check(bool(sheet.get("is_open")) and sheet.visible, label + " is open and visible")
	await _settle()
	var paper: Control = sheet.get_child(0) as Control
	_check(paper.size.x > 300.0 and paper.size.y > 200.0, label + " paper has a size")
	_check(is_zero_approx(paper.rotation), label + " lies straight, so its text stays sharp")
	var closed_count: Array[int] = [0]
	var on_closed: Callable = func() -> void: closed_count[0] += 1
	sheet.connect("closed", on_closed)
	sheet.call("close_sheet")
	await _settle()
	_check(not sheet.visible and not bool(sheet.get("is_open")), label + " closes")
	_check(closed_count[0] == 1, label + " emits closed once")
	sheet.disconnect("closed", on_closed)


func _press_escape() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)


func _run() -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)

	# Theme and type.
	var theme: Theme = Paper.make()
	_check(theme != null and theme == Paper.make(), "theme is built once")
	_check(theme.has_stylebox("normal", "Button") and theme.has_stylebox("normal", "LineEdit"), "theme styles Button and LineEdit")
	_check(theme.has_icon("grabber", "HSlider") and theme.has_icon("checked", "CheckBox"), "theme styles HSlider and CheckBox")
	_check(theme.has_stylebox("tab_selected", "TabBar"), "theme styles TabBar")
	_check(theme.get_type_variation_base("Hand") == &"Label", "Hand is a Label variation")
	var button_box: StyleBoxFlat = theme.get_stylebox("normal", "Button") as StyleBoxFlat
	_check(button_box.corner_radius_top_left == 0 and button_box.bg_color.a == 1.0, "buttons are square and opaque")
	_check(Paper.font_px(20, 1080.0) == 20 and Paper.font_px(20, 2160.0) == 40, "font size doubles at 4K")
	_check(Paper.font_px(8, 540.0) >= Paper.SMALLEST_READABLE, "font size never drops below readable")

	# Icons.
	for icon_name: String in Icon.NAMES:
		var mark: Control = Icon.new(icon_name)
		holder.add_child(mark)
		_check(not Icon.strokes_for(icon_name).is_empty(), "icon '%s' has strokes" % icon_name)
	_check(Icon.NAMES.size() == 11, "eleven icons")
	_check(Paper.kr(8000) == "8\u00a0000\u00a0kr" and Paper.kr(495) == "495\u00a0kr" and Paper.kr(-1250) == "-1\u00a0250\u00a0kr"
			and Paper.kr(1234567) == "1\u00a0234\u00a0567\u00a0kr" and Paper.kr(0) == "0\u00a0kr", "money is written as 8 000 kr")
	_check(Paper.fill("{a} and {b}, {a}", {"a": "one", "b": 2}) == "one and 2, one", "words have their {names} filled in")
	_check(theme.has_icon("radio_checked", "CheckBox") and theme.has_icon("radio_unchecked", "CheckBox"), "one-of-several boxes are drawn by the theme too")
	await _frames(2)

	# Plain sheet.
	var plain: Control = SheetBase.new()
	holder.add_child(plain)
	var opened_count: Array[int] = [0]
	plain.connect("opened", func() -> void: opened_count[0] += 1)
	plain.call("set_title", "Plain sheet")
	plain.call("open_sheet")
	plain.call("open_sheet")
	_check(opened_count[0] == 1, "sheet emits opened once")
	_check(not Pointer.is_held(), "sheet leaves the mouse mode alone")
	await _open_close(plain, "plain sheet")
	plain.call("open_sheet")
	await _settle()
	await _press_escape()
	await _settle()
	_check(not plain.visible, "Esc closes a sheet")

	# Trace sheet: a failure, then a success.
	var trace: Control = Trace.new()
	holder.add_child(trace)
	var shown: Array = []
	var notes_asked: Array = []
	trace.connect("show_in_room", func(result: Dictionary) -> void: shown.append(result))
	trace.connect("note_requested", func(id: String) -> void: notes_asked.append(id))
	var failed: Dictionary = {
		"code": "NO_GATEWAY", "from": "pc1", "target": "10.0.0.20",
		"title": "PC-1 could not reach 10.0.0.20",
		"text": "10.0.0.20 is on another network, and PC-1 has no default gateway, so it does not know where to send the ping.",
		"check": "Set a default gateway on PC-1. It is the router's address on PC-1's own network.",
		"plain": "The ping never left PC-1: it has no default gateway. Set one in Network settings.",
		"forward": [{"device": "pc1", "name": "PC-1", "in": "", "out": "network port",
				"what": "Has no gateway for an address outside 192.168.1.0/24.", "ok": false}],
		"back": [], "fail_device": "pc1", "fail_port": "eth0", "times_ms": [],
	}
	trace.call("show_result", failed)
	await _frames(3)
	var show_button: Button = _find_button(trace, "Show in the room")
	_check(show_button != null and show_button.is_visible_in_tree(), "trace has a visible 'Show in the room'")
	_check(_find_label(trace, "stopped") != null, "failed hop says 'stopped' in words")
	_check(_find_label(trace, "What to check") != null, "trace has 'What to check'")
	_check(_find_label(trace, "The way back") != null, "trace lists the way back")
	var trace_labels: Array[Label] = []
	_collect_labels(trace, trace_labels)
	var plain_at: int = trace_labels.find(_find_label(trace, str(failed["plain"])))
	var details_at: int = trace_labels.find(_find_label(trace, "The details"))
	var check_at: int = trace_labels.find(_find_label(trace, "What to check"))
	var hops_at: int = trace_labels.find(_find_label(trace, "The way there"))
	_check(plain_at >= 0 and details_at >= 0, "trace has the plain sentence and a details heading")
	_check(plain_at < check_at and check_at < details_at and details_at < hops_at,
			"trace order: plain sentence, what to check, then the details and the hops")
	_check(_find_label(trace, str(failed["plain"])).get_theme_font_size("font_size") > Paper.SIZE_BODY, "the plain sentence is in large type")
	_check(_find_label(trace, "stopped").get_parent().get_parent() is PanelContainer, "the failed hop stands in its own box")
	_check(_find_label_containing(trace, "has no default gateway, so it does not know") != null, "the technical text is still there")
	_find_button(trace, "Reality note").pressed.emit()
	_check(notes_asked == ["ping"], "trace asks for the ping note")
	await _settle()
	show_button.pressed.emit()
	await _settle()
	_check(shown.size() == 1 and (shown[0] as Dictionary).get("code") == "NO_GATEWAY", "'Show in the room' passes the result on")
	_check(not trace.visible, "'Show in the room' closes the sheet")
	var worked: Dictionary = {
		"code": "OK", "from": "pc1", "target": "192.168.1.20", "title": "192.168.1.20 answered PC-1", "text": "", "check": "",
		"forward": [
			{"device": "pc1", "name": "PC-1", "in": "", "out": "network port", "what": "Sent the request.", "ok": true},
			{"device": "switch", "name": "Switch", "in": "port 1", "out": "port 2", "what": "Passed it on.", "ok": true},
			{"device": "pc2", "name": "PC-2", "in": "network port", "out": "", "what": "Has this address.", "ok": true}],
		"back": [
			{"device": "pc2", "name": "PC-2", "in": "", "out": "network port", "what": "Sent the reply.", "ok": true},
			{"device": "switch", "name": "Switch", "in": "port 2", "out": "port 1", "what": "Passed it on.", "ok": true},
			{"device": "pc1", "name": "PC-1", "in": "network port", "out": "", "what": "Got the reply.", "ok": true}],
		"fail_device": "", "fail_port": "", "times_ms": [1, 1, 1, 1],
	}
	trace.call("show_result", worked)
	await _frames(3)
	_check(not _find_button(trace, "Show in the room").visible, "a working ping has no 'Show in the room'")
	_check(_find_label(trace, "stopped") == null, "a working ping has no 'stopped' line")
	_check(_find_label(trace, "192.168.1.20 answered PC-1") != null, "without a plain sentence the title stands in for it")
	await _open_close(trace, "trace sheet")

	# Router sheet.
	var router: Control = Router.new()
	holder.add_child(router)
	var asked: Array = []
	router.connect("apply_requested", func(port: String, ip: String, mask: String) -> void: asked.append([port, ip, mask]))
	router.connect("note_requested", func(id: String) -> void: notes_asked.append(id))
	var state: Dictionary = {"name": "Router", "ports": {
		"eth0": {"ip": "192.168.1.1", "mask": "255.255.255.0", "link": true},
		"eth1": {"ip": "", "mask": "", "link": false}}}
	router.call("open_router", state)
	await _settle()
	var edits: Array[LineEdit] = []
	_collect_edits(router, edits)
	_check(edits.size() == 4, "router has four fields")
	_check(edits[0].text == "192.168.1.1" and edits[1].text == "255.255.255.0", "router shows ETH 0")
	_check(_find_label(router, "link") != null and _find_label(router, "no cable") != null, "router says link and no cable in words")
	_check(edits[0].has_focus(), "the first field has focus")
	for edit: LineEdit in edits:
		var kept: String = edit.text
		edit.grab_focus()
		edit.clear()
		_paste(edit, "ip: 10.o.0,1 /24\n")
		_check(edit.text == "10..0124", "a router field keeps only digits and dots when pasted into (got '%s')" % edit.text)
		edit.clear()
		await _type(root, "a1b.2 c")
		_check(edit.text == "1.2", "a router field keeps only digits and dots when typed into (got '%s')" % edit.text)
		edit.text = kept
	edits[0].grab_focus()
	router.call("close_sheet")
	await _settle()
	router.call("set_wanted_port", "eth1")
	router.call("open_router", state)
	await _settle()
	_check(edits[2].has_focus(), "with ETH 1 wanted, the sheet opens in ETH 1's address field")
	var arrows: Array[Control] = []
	_collect_icons(router, "arrow", arrows)
	_check(arrows.size() == 2 and not arrows[0].visible and arrows[1].visible, "only the wanted row has the drawn arrow")
	router.call("set_wanted_port", "")
	_check(not arrows[0].visible and not arrows[1].visible, "no wanted port, no arrow")
	router.call("close_sheet")
	await _settle()
	router.call("open_router", state)
	await _settle()
	_check(edits[0].find_next_valid_focus() == edits[1], "Tab goes from address to mask")
	_find_button(router, "Apply").pressed.emit()
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "Apply with no change asks for nothing and says so")
	edits[2].text = "10.0.0.1"
	edits[3].text = "255.0.255.0"
	_find_button(router, "Apply").pressed.emit()
	_check(asked == [["eth1", "10.0.0.1", "255.0.255.0"]], "Apply asks once, for the changed row only")
	router.call("show_problem", "eth1", "mask", "255.0.255.0 is not a valid mask. The ones must come first.")
	await _frames(2)
	_check(_find_label(router, "ETH 1: 255.0.255.0 is not a valid mask. The ones must come first.") != null, "router shows the problem sentence")
	_check(edits[3].has_theme_color_override("font_color"), "the wrong field is marked")
	_find_button(router, "Revert").pressed.emit()
	_check(edits[2].text == "" and edits[3].text == "" and not edits[3].has_theme_color_override("font_color"), "Revert puts the fields back")
	edits[2].text = "10.0.0.1"
	edits[3].text = "255.255.255.0"
	edits[3].text_submitted.emit(edits[3].text)
	_check(asked.size() == 2, "Enter in a field applies")
	var after: Dictionary = state.duplicate(true)
	((after["ports"] as Dictionary)["eth1"] as Dictionary)["ip"] = "10.0.0.1"
	((after["ports"] as Dictionary)["eth1"] as Dictionary)["mask"] = "255.255.255.0"
	router.call("show_applied", after)
	_check(_find_label_containing(router, "ETH 1 is 10.0.0.1") != null, "router says what was set")
	_find_button(router, "Reality note").pressed.emit()
	_check(notes_asked.has("router_ports"), "router asks for its note")
	await _open_close(router, "router sheet")

	# Note sheet: every note on disk, a sample, and a missing one.
	var note: Control = Note.new()
	holder.add_child(note)
	var sample: Dictionary = {
		"title": "Sample note", "in_game": "You type an address.",
		"cisco": {"text": "On the router.", "commands": [{"cmd": "show ip interface brief", "does": "Lists the ports."}]},
		"linux": {"text": "On Linux.", "commands": [{"cmd": "ip addr show", "does": "Lists the addresses."}]},
		"left_out": "DHCP.", "read_more": [{"title": "A page", "url": "https://example.invalid/doc"}],
		"verified": false, "verification_note": "Half checked.", "sources": [{"title": "Old source", "url": "https://example.invalid/old"}],
	}
	note.call("open_note_data", sample)
	await _settle()
	_check(_find_label(note, "DHCP.") == null, "'Left out' is on its own tab, not under every page")
	_check(_find_label_containing(note, "checked") == null and _find_label_containing(note, "verif") == null, "nothing about checking is on a note")
	var tabs: TabBar = _find_tab_bar(note)
	_check(tabs != null and tabs.tab_count == 5 and tabs.get_tab_title(1) == "On Cisco equipment" and tabs.get_tab_title(4) == "Read more", "note has five tabs, the last is 'Read more'")
	_check(_find_label(note, "You type an address.") != null, "note opens on 'In the game'")
	tabs.current_tab = 1
	await _frames(2)
	_check(_find_label(note, "show ip interface brief") != null, "Cisco tab shows commands")
	tabs.current_tab = 2
	await _frames(2)
	_check(_find_label(note, "ip addr show") != null, "Linux tab shows commands")
	tabs.current_tab = 3
	await _frames(2)
	_check(_find_label(note, "DHCP.") != null, "'Left out' tab shows what was left out")
	tabs.current_tab = 4
	await _frames(2)
	_check(_find_button(note, "Old source") == null, "the old sources list is not shown")
	_find_button(note, "A page").pressed.emit()
	_check(_find_label(note, "Address copied") != null, "a link says 'Address copied'")
	await _open_close(note, "note sheet")
	var bare: Dictionary = sample.duplicate(true)
	bare.erase("read_more")
	bare["linux"] = {"text": "", "commands": []}
	note.call("open_note_data", bare)
	await _settle()
	tabs = _find_tab_bar(note)
	var tab_names: PackedStringArray = PackedStringArray()
	for i: int in tabs.tab_count:
		tab_names.append(tabs.get_tab_title(i))
	_check(tab_names == PackedStringArray(["In the game", "On Cisco equipment", "Left out"]), "a tab with nothing in it is not there")
	_check(_find_label_containing(note, "None listed") == null and _find_label_containing(note, "nothing for this tab") == null, "no filler text on a note")
	note.call("close_sheet")
	await _settle()
	var note_files: PackedStringArray = PackedStringArray()
	if DirAccess.dir_exists_absolute("res://data/notes"):
		note_files = DirAccess.get_files_at("res://data/notes")
	var opened_notes: int = 0
	for file_name: String in note_files:
		if not file_name.ends_with(".json"):
			continue
		_check(bool(note.call("open_note", file_name.get_basename())), "note '%s' loads" % file_name)
		await _frames(2)
		opened_notes += 1
		note.call("close_sheet")
		await _settle()
	print("  notes on disk opened: %d" % opened_notes)
	print("  (one error about a missing note is expected next)")
	_check(not bool(note.call("open_note", "no_such_note")), "a missing note returns false")
	await _frames(2)
	_check(note.visible and _find_label_containing(note, "is gone") != null, "a missing note says so on the sheet")
	note.call("close_sheet")
	await _settle()

	# Jobs sheet: one page for each stretch of work, the newest on top.
	var jobs: Control = Jobs.new()
	holder.add_child(jobs)
	var first_page: Dictionary = {"heading": "First week.", "jobs": [{"title": "First job", "detail": "Do this."},
			{"title": "Second job", "detail": "Then this."}], "done": [true, true]}
	var second_page: Dictionary = {"heading": "Second week.", "jobs": [{"title": "Third job", "detail": "Now this."},
			{"title": "Fourth job", "detail": "And this."}, {"title": "Fifth job", "detail": "Last."}], "done": [true, false, false]}
	jobs.call("show_jobs", [first_page])
	await _settle()
	_check(_count_labels(jobs, "Done") == 2 and _find_label(jobs, "First week.") != null, "jobs: one page shows its heading and its jobs")
	_check(_visible_button(jobs, "Back to page 1") == null and _find_label_containing(jobs, "Page 1 of") == null,
			"jobs: one page has nothing to turn")
	jobs.call("show_jobs", [first_page, second_page])
	await _settle()
	_check(int(jobs.call("current_page")) == 1 and _find_label(jobs, "Second week.") != null, "jobs: the newest page is on top")
	_check(_count_labels(jobs, "Done") == 1 and _count_labels(jobs, "Not done yet") == 2, "jobs: done and not done are said in words")
	_check(_find_label(jobs, "Page 2 of 2") != null and _visible_button(jobs, "On to page 3") == null, "jobs: the page says which one it is")
	var turn_back: Button = _visible_button(jobs, "Back to page 1")
	_check(turn_back != null, "jobs: the corner turns back to the older page")
	turn_back.pressed.emit()
	await _settle()
	_check(int(jobs.call("current_page")) == 0 and _find_label(jobs, "First week.") != null and _find_label(jobs, "Second week.") == null,
			"jobs: turning back shows the first page")
	_check(_visible_button(jobs, "Back to page 0") == null and _visible_button(jobs, "On to page 2") != null, "jobs: the first page only turns forward")
	second_page["done"] = [true, true, false]
	jobs.call("show_jobs", [first_page, second_page])
	await _frames(3)
	_check(int(jobs.call("current_page")) == 0, "jobs: a job ticked meanwhile does not turn the page under the player")
	var turn_on: Button = _visible_button(jobs, "On to page 2")
	turn_on.pressed.emit()
	turn_on.pressed.emit()
	await _settle()
	_check(int(jobs.call("current_page")) == 1 and _count_labels(jobs, "Done") == 2, "jobs: forward again, and a second click does no harm")
	if FileAccess.file_exists("res://data/jobs.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/jobs.json"))
		if parsed is Dictionary and (parsed as Dictionary).has("jobs"):
			var bench: Array = (parsed as Dictionary)["jobs"] as Array
			jobs.call("show_jobs", [{"heading": str((parsed as Dictionary).get("heading", "")), "jobs": bench, "done": [true]}])
			await _frames(3)
			_check(_count_labels(jobs, "Done") == 1 and _count_labels(jobs, "Not done yet") == bench.size() - 1, "jobs: the list on disk shows")
	await _open_close(jobs, "jobs sheet")

	await _isp_sheet(holder)
	await _shop_sheet(holder)
	await _cashbook_sheet(holder)
	await _calendar_sheet(holder)
	await _router5_sheet(holder)
	await _paper_sheet(holder)

	# Settings file.
	Settings.path = TEST_SETTINGS
	Settings.reset_to_defaults()
	_check(Settings.graphics_preset == "High" and is_equal_approx(Settings.volume, 0.8), "settings defaults")
	Settings.graphics_preset = "Low"
	Settings.mouse_sensitivity = 1.75
	Settings.volume = 0.35
	_check(Settings.save_settings(), "settings save")
	Settings.reset_to_defaults()
	Settings.load_settings()
	_check(Settings.graphics_preset == "Low" and is_equal_approx(Settings.mouse_sensitivity, 1.75)
			and is_equal_approx(Settings.volume, 0.35) and not Settings.fullscreen, "settings load what was saved")
	Settings.apply_audio_and_window()
	_check(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 0.35) < 0.01, "volume reaches the master bus")

	# Pause menu.
	var pause: Control = Pause.new()
	var full_hd := Control.new()  # the room of these tests is larger than a screen
	full_hd.size = SCREEN
	holder.add_child(full_hd)
	full_hd.add_child(pause)
	var events: Array = []
	pause.connect("resume_requested", func() -> void: events.append("resume"))
	pause.connect("start_screen_requested", func() -> void: events.append("start_screen"))
	pause.connect("copy_requested", func(copy_name: String) -> void: events.append("copy:" + copy_name))
	pause.connect("quit_requested", func() -> void: events.append("quit"))
	pause.connect("save_requested", func() -> void: events.append("save"))
	pause.connect("graphics_changed", func(preset: String) -> void: events.append("graphics:" + preset))
	pause.connect("sensitivity_changed", func(value: float) -> void: events.append("sensitivity:%.2f" % value))
	pause.call("open_menu")
	await _settle()
	_check(events.is_empty(), "opening the menu changes nothing")
	# At the switch the list of keys is at its longest. The last buttons stay on the screen.
	pause.call("set_has_drawing", true)
	pause.call("set_own_keys", (JSON.parse_string(FileAccess.get_file_as_string("res://data/place_prompts.json")) as Dictionary)["console"]["keys"])
	pause.call("set_saved_text", "Saved at 10:09 by your own clock. In the game it is Saturday 29 November.")
	pause.call("open_menu")
	await _settle()
	var last: Rect2 = _find_button(pause, "Quit to desktop").get_global_rect()
	_check(last.end.y <= SCREEN.y - 8.0, "'Quit to desktop' is on the screen with all the keys there are: %s of %s" % [last.end.y, SCREEN.y])
	pause.call("set_own_keys", [])
	pause.call("set_has_drawing", false)
	pause.call("set_saved_text", "")
	_check(_find_label_containing(pause, "Saved") == null, "with nothing said about saving there is no line about it")
	_find_button(pause, "Save now").pressed.emit()
	_check(events == ["save"], "'Save now' asks the game to save")
	events.clear()
	pause.call("set_saved_text", "Saved just now, on Monday 28 January.")
	await _frames(2)
	_check(_find_label(pause, "Saved just now, on Monday 28 January.") != null, "the line under 'Save now' says when it was saved")
	_check(_find_label_containing(pause, "In use: Low") != null, "the preset in use is named in words")
	_check((_find_button(pause, "Low").get_node("Mark") as Control).visible and not (_find_button(pause, "High").get_node("Mark") as Control).visible,
			"the preset in use has the tick")
	_find_button(pause, "Ultra").pressed.emit()
	_check(events == ["graphics:Ultra"] and Settings.graphics_preset == "Ultra", "choosing a preset saves it and says so")
	events.clear()
	_find_button(pause, "Two thirds").pressed.emit()
	_check(events == ["graphics:Ultra"] and is_equal_approx(Settings.sharpness, 0.67) and Settings.graphics_preset == "Ultra", "choosing a sharpness keeps the level")
	_find_button(pause, "Two thirds").pressed.emit()
	_check(events.size() == 1, "choosing it again does nothing")
	_check(_find_label_containing(pause, "In use: Two thirds") != null and (_find_button(pause, "Two thirds").get_node("Mark") as Control).visible,
			"the sharpness in use is named in words and has the tick")
	_find_button(pause, "Low").pressed.emit()
	_check(is_equal_approx(Settings.sharpness, Presets.sharpness_of("Low")), "a level brings its own sharpness")
	_find_button(pause, "Half").pressed.emit()
	_find_button(pause, "Ultra").pressed.emit()
	_check(is_equal_approx(Settings.sharpness, 1.0) and (_find_button(pause, "Full").get_node("Mark") as Control).visible, "and Ultra is at full size again")
	var sliders: Array[HSlider] = []
	_collect_sliders(pause, sliders)
	_check(sliders.size() == 2, "two sliders")
	sliders[0].value = 2.0
	_check(events.has("sensitivity:2.00") and is_equal_approx(Settings.mouse_sensitivity, 2.0), "sensitivity slider saves")
	sliders[1].value = 0.0
	_check(Settings.volume == 0.0 and AudioServer.is_bus_mute(0) and _find_label(pause, "off") != null, "volume at zero mutes and says 'off'")
	sliders[1].value = 0.6
	_check(not AudioServer.is_bus_mute(0), "volume back up unmutes")
	var box: CheckBox = _find_check_box(pause)
	_check(box != null and box.text == "Fullscreen: off", "fullscreen says off in words")
	box.button_pressed = true
	_check(Settings.fullscreen and box.text == "Fullscreen: on", "fullscreen toggle saves and says on")
	box.button_pressed = false
	events.clear()
	# A copy with a name.
	_find_button(pause, "Save a copy with a name").pressed.emit()
	await _frames(2)
	_check(events.is_empty() and _find_button(pause, "Save the copy").is_visible_in_tree(), "a copy asks for a name first")
	_find_button(pause, "No copy").pressed.emit()
	await _frames(2)
	_check(events.is_empty() and pause.visible and not _find_button(pause, "No copy").is_visible_in_tree(), "'No copy' backs out")
	_find_button(pause, "Save a copy with a name").pressed.emit()
	await _frames(2)
	await _press_escape()
	_check(events.is_empty() and bool(pause.get("is_open")), "Esc backs out of the name, not out of the menu")
	_find_button(pause, "Save a copy with a name").pressed.emit()
	await _frames(2)
	(pause.get("_copy_name") as LineEdit).text = "Before the sawmill"
	_find_button(pause, "Save the copy").pressed.emit()
	_check(events == ["copy:Before the sawmill"], "the name goes to the game: %s" % str(events))
	pause.call("show_copy", false, "The disk is full.")
	await _frames(2)
	_check(_find_label(pause, "The disk is full.").is_visible_in_tree() and _find_button(pause, "Save the copy").is_visible_in_tree(), "what went wrong is said, and the name can be sent again")
	pause.call("show_copy", true, "Saved as Before the sawmill.")
	await _frames(2)
	_check(_find_label(pause, "Saved as Before the sawmill.").is_visible_in_tree() and not _find_button(pause, "Save the copy").is_visible_in_tree(), "and where it went when it worked")
	events.clear()
	# Leaving when it could not be saved.
	_find_button(pause, "To the start screen").pressed.emit()
	_check(events == ["start_screen"], "'To the start screen' asks the game")
	events.clear()
	pause.call("ask_to_leave", "The game could not be saved.", func() -> void: events.append("left"))
	await _frames(2)
	_check(_find_label_containing(pause, "what you have done since it was last saved is lost") != null
			and _find_button(pause, "Stay here").is_visible_in_tree() and not _find_button(pause, "Quit to desktop").is_visible_in_tree(), "leaving without a save asks first")
	await _press_escape()
	_check(events.is_empty() and bool(pause.get("is_open")) and not _find_button(pause, "Stay here").is_visible_in_tree(), "Esc stays")
	pause.call("ask_to_leave", "The game could not be saved.", func() -> void: events.append("left"))
	await _frames(2)
	_find_button(pause, "Leave without saving").pressed.emit()
	_check(events.is_empty(), "a click that came with the question does not answer it")
	await create_timer(0.6).timeout
	_find_button(pause, "Leave without saving").pressed.emit()
	_check(events == ["left"], "and it leaves when that is what the player wants")
	pause.call("close_sheet")
	await _settle()
	events.clear()
	pause.call("open_menu")
	await _settle()
	_find_button(pause, "Quit to desktop").pressed.emit()
	_check(events == ["quit"], "Quit asks the game to quit")
	events.clear()
	await _press_escape()
	await _settle()
	_check(events == ["resume"] and not pause.visible, "Esc resumes")
	pause.call("open_menu")
	await _settle()
	events.clear()
	_find_button(pause, "Resume").pressed.emit()
	_find_button(pause, "Resume").pressed.emit()
	await _settle()
	_check(events.count("resume") >= 1 and not pause.visible, "Resume closes, and a second click does no harm")
	Settings.load_settings()
	_check(Settings.graphics_preset == "Ultra" and is_equal_approx(Settings.volume, 0.6), "menu changes are on disk")

	# Graphics presets.
	var environment := Environment.new()
	environment.ambient_light_energy = 0.2
	environment.sdfgi_enabled = true
	environment.sdfgi_cascades = 4
	_check(Presets.apply("Low", environment, root), "Low applies")
	_check(not environment.sdfgi_enabled and not environment.ssil_enabled and not environment.volumetric_fog_enabled
			and environment.ssao_enabled, "Low: no SDFGI, SSIL or fog; SSAO stays")
	_check(environment.ambient_light_energy > 0.2, "Low raises the ambient light")
	_check(root.msaa_3d == Viewport.MSAA_DISABLED and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
			and is_equal_approx(root.scaling_3d_scale, Presets.sharpness_of("Low")) and root.positional_shadow_atlas_size == 2048, "Low: FSR 2 from a smaller size, small atlas")
	Presets.apply("Low", null, root, 1.0)
	_check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(root.scaling_3d_scale, 1.0)
			and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, "Low at full size: no FSR 2, FXAA")
	_check(Presets.apply("Medium", environment, root), "Medium applies")
	_check(environment.sdfgi_enabled and not environment.ssil_enabled and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
			and is_equal_approx(root.scaling_3d_scale, Presets.sharpness_of("Medium")), "Medium: SDFGI, no SSIL, FSR 2")
	Presets.apply("Medium", null, root, 1.0)
	_check(root.msaa_3d == Viewport.MSAA_2X, "Medium at full size: MSAA 2x")
	_check(Presets.apply("High", environment, root), "High applies")
	_check(environment.sdfgi_enabled and environment.ssil_enabled and environment.volumetric_fog_enabled
			and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(root.scaling_3d_scale, 1.0)
			and root.msaa_3d == Viewport.MSAA_4X and is_equal_approx(environment.ambient_light_energy, 0.2)
			and environment.sdfgi_cascades == 4, "High: everything on, MSAA 4x, the scene's own ambient and cascades")
	_check(Presets.apply("Ultra", environment, root), "Ultra applies")
	_check(root.msaa_3d == Viewport.MSAA_8X and environment.sdfgi_cascades == 6 and root.positional_shadow_atlas_size == 16384,
			"Ultra: MSAA 8x, more cascades, bigger atlas")
	_check(Presets.apply("High", null, null), "a preset with nothing to apply to does no harm")
	for preset: String in Presets.NAMES:
		_check(Presets.describe(preset) != "", "preset '%s' has a description" % preset)

	await _joined_shadows()
	await _nothing_new_yet()
	await _pc_screen()
	await _pc_features()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	if _failures.is_empty():
		print("UI_SMOKE_OK checks=%d" % _checks)
		quit(0)
	else:
		print("UI_SMOKE_FAILED %d of %d:" % [_failures.size(), _checks])
		for failure: String in _failures:
			print("  - " + failure)
		quit(1)


## The PC's own screen, used with the mouse the way MonitorScreen passes it on.
func _joined_shadows() -> void:
	var model: Node3D = (load("res://assets/models/switch.glb") as PackedScene).instantiate() as Node3D
	var again: Node3D = model.duplicate() as Node3D
	var shadow: JoinedShadow = null
	for node: Node in model.find_children("*", "Node3D", true, false):
		if node is JoinedShadow:
			shadow = node as JoinedShadow
	root.add_child(model)
	await process_frame
	_check(shadow != null and shadow.is_used() and not shadow.parts.any(func(path: NodePath) -> bool:
			return (shadow.get_node(path) as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
			"a switch throws one shadow, and its pieces none of their own")
	root.remove_child(model)
	root.add_child(model)
	model.position.x += 1.0
	await process_frame
	_check(shadow.is_used(), "also when it has been taken out of the room and put back")
	JoinedShadow.none(model)
	_check(not shadow.is_used(), "and none when the thing shall have none")
	model.queue_free()
	# A scene that has said that a piece throws no shadow is obeyed.
	for part: Node in again.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(again)
	await process_frame
	_check(not again.find_children("*", "Node3D", true, false).any(func(node: Node) -> bool: return node is JoinedShadow and (node as JoinedShadow).is_used()),
			"a thing that throws no shadow in a room keeps to it")
	again.queue_free()


func _pc_screen() -> void:
	_check(Filter.clean("192.168.1.20") == "192.168.1.20", "the filter leaves an address alone")
	_check(Filter.clean(" 1a9b2.1x68..1\t") == "192.168..1", "the filter drops everything but digits and dots")
	_check(Filter.clean("1234567890123456789").length() == 15, "the filter stops at fifteen characters")

	var view := SubViewport.new()
	view.size = Vector2i(1280, 1024)
	view.disable_3d = true
	view.gui_embed_subwindows = true
	root.add_child(view)
	var screen: Control = Screen.new()
	screen.size = Vector2(1280, 1024)
	view.add_child(screen)
	await _frames(3)
	var fields: Dictionary = screen.get("_fields") as Dictionary
	var console: LineEdit = screen.get("_input") as LineEdit
	var status: Label = screen.get("_status") as Label
	_check(fields.size() == 3, "the PC has three address fields")
	for key: String in fields:
		var edit: LineEdit = fields[key] as LineEdit
		edit.grab_focus()
		await _type(view, "abc")
		_check(edit.text == "", "letters do not go into the PC's %s field" % key)
		await _type(view, "1q9.x2")
		_check(edit.text == "19.2", "typed digits and dots do go in (got '%s')" % edit.text)
		edit.clear()
		_paste(edit, "192.168.one.1O; DROP 5")
		_check(edit.text == "192.168..15", "pasted junk in the %s field is cut to digits and dots (got '%s')" % [key, edit.text])
		_check(edit.caret_column == edit.text.length(), "the caret ends after the pasted text")
		edit.clear()
		_check(edit.caret_blink, "the %s field has a blinking caret" % key)
	(fields["ip"] as LineEdit).text = "12"
	(fields["ip"] as LineEdit).caret_column = 1
	_paste(fields["ip"] as LineEdit, "x")
	_check((fields["ip"] as LineEdit).text == "12" and (fields["ip"] as LineEdit).caret_column == 1, "a refused key leaves the caret where it was")
	(fields["ip"] as LineEdit).clear()

	# A click on the black of the command prompt, on its output and on its title bar.
	var output: Control = screen.get("_output") as Control
	var bars: Dictionary = screen.get("_bars") as Dictionary
	var titles: Dictionary = screen.get("_titles") as Dictionary
	for spot: Array in [[output.get_global_rect().get_center(), "the output"],
			[output.get_parent_control().get_global_rect().end - Vector2(60, 70), "the black background"],
			[(bars["console"] as Control).get_global_rect().position + Vector2(300, 18), "the title bar"]]:
		(fields["ip"] as LineEdit).grab_focus()
		await _click(view, spot[0] as Vector2)
		_check(console.has_focus(), "a click on %s of the command prompt puts the cursor in it" % str(spot[1]))
	_check((bars["console"] as ColorRect).color == Screen.TITLE and (bars["settings"] as ColorRect).color == Screen.TITLE_IDLE,
			"the window in use has the blue title bar, the other a grey one")
	_check(console.caret_blink and console.get_theme_constant("caret_width") >= 10, "the command line has a blinking block cursor")
	(fields["ip"] as LineEdit).text = "192.168.1.10"
	await _click(view, (bars["settings"] as Control).get_global_rect().position + Vector2(120, 18))
	_check((fields["mask"] as LineEdit).has_focus(), "a click on Network settings goes to the first empty field")
	_check((bars["settings"] as ColorRect).color == Screen.TITLE, "Network settings becomes the window in use")
	await _click(view, (fields["gateway"] as Control).get_global_rect().get_center())
	_check((fields["gateway"] as LineEdit).has_focus(), "a click on a field goes to that field")

	# Every button, with the mouse.
	var seen: Dictionary = {"apply": 0, "note": [], "stand": 0, "why": 0}
	screen.connect("apply_requested", func(_ip: String, _mask: String, _gw: String, dns: String) -> void:
		seen["apply"] += 1
		seen["dns"] = dns)
	screen.connect("note_requested", func(id: String) -> void: (seen["note"] as Array).append(id))
	screen.connect("stand_up_requested", func() -> void: seen["stand"] += 1)
	screen.connect("why_requested", func() -> void: seen["why"] += 1)
	await _click(view, _find_button(screen, "Apply").get_global_rect().get_center())
	_check(seen["apply"] == 1 and seen["dns"] == "", "Apply works with the mouse, and carries no DNS server before the PC has that field")
	(fields["ip"] as LineEdit).text = "10.9.9.9"
	await _click(view, _find_button(screen, "Revert").get_global_rect().get_center())
	_check((fields["ip"] as LineEdit).text == "", "Revert works with the mouse")
	var note_buttons: Array[Button] = []
	_collect_buttons(screen, "Reality note", note_buttons)
	_check(note_buttons.size() == 2, "both windows have a Reality note button")
	for button: Button in note_buttons:
		await _click(view, button.get_global_rect().get_center())
	_check(seen["note"] == ["static_address", "ping"], "both Reality note buttons work with the mouse")
	await _click(view, _find_button(screen, "Stand up").get_global_rect().get_center())
	_check(seen["stand"] == 1, "Stand up works with the mouse")
	screen.call("show_ping", {"code": "NO_LINK", "target": "192.168.1.20", "title": "No cable in PC-1's network port"})
	await create_timer(1.1).timeout
	var why: Button = _find_button(screen, "Why? Show the trace")
	_check(why != null and why.is_visible_in_tree(), "a failed ping offers Why")
	await _click(view, why.get_global_rect().get_center())
	_check(seen["why"] == 1, "Why works with the mouse")

	# After Apply the PC says which network it is on.
	screen.call("set_config", "192.168.0.10", "255.255.255.0", "", true)
	screen.call("show_apply_result", {"ok": true})
	_check(status.text.contains("192.168.0.10") and status.text.contains("192.168.0.0 to 192.168.0.255"),
			"after Apply the status names the PC's network (got '%s')" % status.text)
	await _frames(2)
	_check(status.get_line_count() * status.get_line_height() <= status.size.y, "the network line fits in the status area")
	screen.call("set_config", "172.16.200.130", "255.255.255.128", "172.16.200.129", true)
	screen.call("show_apply_result", {"ok": true})
	await _frames(2)
	_check(status.text.contains("172.16.200.128 to 172.16.200.255"), "the network is worked out from the mask")
	_check(status.get_line_count() * status.get_line_height() <= status.size.y, "the longest network line fits too")
	console.grab_focus()
	console.text = "ipconfig"
	console.text_submitted.emit("ipconfig")
	_check(str((screen.get("_output") as RichTextLabel).text).contains("172.16.200.128 to 172.16.200.255"), "ipconfig shows the network")
	screen.call("show_apply_result", {"ok": false, "field": "mask", "text": "That is not a mask."})
	_check(status.text == "Not set. That is not a mask.", "a refused value keeps the host's explanation")

	# Attention.
	var pointers: Dictionary = screen.get("_pointers") as Dictionary
	console.grab_focus()
	screen.call("set_attention", "settings", "mask")
	_check((pointers["mask"] as Control).visible and not (pointers["ip"] as Control).visible, "the wanted field has the pointer")
	_check(screen.is_processing(), "a wanted window that is not in use calls for attention")
	await create_timer(0.2).timeout
	_check((bars["settings"] as ColorRect).color == Screen.TITLE_CALL, "its title bar flashes")
	screen.call("focus_wanted")
	_check((fields["mask"] as LineEdit).has_focus(), "focus_wanted goes to the wanted field")
	await _frames(2)
	_check(not screen.is_processing() and (bars["settings"] as ColorRect).color == Screen.TITLE, "the flashing stops once the player is there")
	screen.call("set_attention", "console")
	_check(str((titles["console"] as Label).text).contains("type here"), "the wanted command prompt says 'type here' in words")
	_check(not (pointers["mask"] as Control).visible, "the field pointer goes when the step moves on")
	screen.call("focus_wanted")
	_check(console.has_focus(), "focus_wanted goes to the command line")
	(fields["ip"] as LineEdit).grab_focus()
	screen.call("set_guidance", false)
	_check(not screen.is_processing() and (titles["console"] as Label).text == "Command prompt", "guidance off: no flashing and no words")
	screen.call("set_attention", "settings", "ip")
	_check(not (pointers["ip"] as Control).visible, "guidance off: no pointer")
	screen.call("set_guidance", true)
	_check((pointers["ip"] as Control).visible, "guidance on again: the pointer is back")
	screen.call("set_attention", "")
	screen.call("focus_wanted")
	_check(console.has_focus() and not screen.is_processing(), "nothing wanted: focus_wanted falls back to the command line")
	view.queue_free()
	await _frames(2)


## What the PC gets later: the DNS server field, nslookup and the Mail window.
func _pc_features() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 1024)
	view.disable_3d = true
	view.gui_embed_subwindows = true
	root.add_child(view)
	var screen: Control = Screen.new()
	screen.size = Vector2(1280, 1024)
	view.add_child(screen)
	await _frames(3)
	var fields: Dictionary = screen.get("_fields") as Dictionary
	var windows: Dictionary = screen.get("_windows") as Dictionary
	var console: LineEdit = screen.get("_input") as LineEdit
	var output: RichTextLabel = screen.get("_output") as RichTextLabel
	var seen: Dictionary = {"apply": [], "ping": [], "lookup": []}
	screen.connect("apply_requested", func(ip: String, mask: String, gw: String, dns: String) -> void: (seen["apply"] as Array).append([ip, mask, gw, dns]))
	screen.connect("ping_requested", func(target: String) -> void: (seen["ping"] as Array).append(target))
	screen.connect("lookup_requested", func(name: String) -> void: (seen["lookup"] as Array).append(name))

	# Before: none of it is there.
	_check(fields.size() == 3 and windows.size() == 2 and _find_label(screen, "DNS server") == null and _find_label(screen, "Mail") == null,
			"before it is earned there is no DNS field and no Mail window")
	console.text_submitted.emit("nslookup stadsnat.example")
	_check((seen["lookup"] as Array).is_empty() and output.text.contains("'nslookup' is not a command here"), "nslookup is not a command yet")
	console.text_submitted.emit("help")
	_check(not output.text.contains("nslookup <name>"), "help does not list nslookup yet")
	_check_pc_layout(screen, "two windows")

	# The DNS server field.
	screen.call("set_config", "192.168.0.10", "255.255.255.0", "192.168.0.1", true, "")
	screen.call("set_features", {"dns": true, "mail": false})
	await _frames(2)
	_check(fields.size() == 4 and _find_label(screen, "DNS server") != null and windows.size() == 2, "with dns on there is a fourth field and still two windows")
	_check_pc_layout(screen, "two windows and the DNS field")
	var dns: LineEdit = fields["dns"] as LineEdit
	dns.grab_focus()
	await _type(view, "198.x51.100.53")
	_check(dns.text == "198.51.100.53", "the DNS field takes digits and dots only (got '%s')" % dns.text)
	await _click(view, _find_button(screen, "Apply").get_global_rect().get_center())
	_check(seen["apply"] == [["192.168.0.10", "255.255.255.0", "192.168.0.1", "198.51.100.53"]], "Apply carries the DNS server")
	screen.call("show_apply_result", {"ok": false, "field": "dns", "text": "That is not an address."})
	_check(((screen.get("_marks") as Dictionary)["dns"] as Label).text == "X", "a refused DNS server is marked at its field")
	screen.call("set_config", "192.168.0.10", "255.255.255.0", "192.168.0.1", true, "198.51.100.53")
	_check(dns.text == "198.51.100.53", "the field shows the DNS server the PC has")
	dns.text = "9.9.9.9"
	await _click(view, _find_button(screen, "Revert").get_global_rect().get_center())
	_check(dns.text == "198.51.100.53", "Revert puts the DNS server back too")
	screen.call("set_attention", "settings", "dns")
	_check(((screen.get("_pointers") as Dictionary)["dns"] as Control).visible, "the DNS field can have the pointer")
	screen.call("set_attention", "")
	console.grab_focus()
	console.text_submitted.emit("ipconfig")
	_check(output.text.contains("DNS server  . . : 198.51.100.53"), "ipconfig shows the DNS server")
	console.text_submitted.emit("help")
	_check(output.text.contains("nslookup <name>") and output.text.contains("ping <name>"), "help lists nslookup and ping with a name")
	for line: String in output.text.split("\n"):
		_check(line.length() <= 49, "a console line fits the window without wrapping (%d: '%s')" % [line.length(), line])
	console.text_submitted.emit("nslookup")
	_check((seen["lookup"] as Array).is_empty() and output.text.contains("Use it like this: nslookup"), "nslookup alone says how to use it")
	console.text_submitted.emit("nslookup stadsnat.example")
	_check(seen["lookup"] == ["stadsnat.example"] and not console.editable, "nslookup asks the game and waits for the answer")
	screen.call("show_lookup", {"lookup": {"code": "OK", "name": "stadsnat.example", "resolved": "198.51.100.10"}})
	await create_timer(1.1).timeout
	_check(output.text.contains("Asking 198.51.100.53 for stadsnat.example") and output.text.contains("Address  . : 198.51.100.10") and console.editable,
			"the answer to nslookup is printed and the prompt comes back")
	console.text_submitted.emit("nslookup nowhere.example")
	screen.call("show_lookup", {"code": "NAME_NOT_FOUND", "name": "nowhere.example", "resolved": "", "title": "The DNS server does not know nowhere.example"})
	await create_timer(1.1).timeout
	_check(output.text.contains("The DNS server does not know nowhere.example") and _find_button(screen, "Why? Show the trace").is_visible_in_tree(),
			"a failed nslookup says why and offers the trace")
	console.text_submitted.emit("nslookup not_a_name")
	screen.call("show_lookup", {"ok": false, "text": "That is not a name."})
	_check(output.text.contains("That is not a name.") and console.editable, "a refused nslookup prints the host's sentence")
	console.text_submitted.emit("ping stadsnat.example")
	_check(seen["ping"] == ["stadsnat.example"], "ping passes a name on as it was typed")
	screen.call("show_ping", {"code": "OK", "target": "stadsnat.example", "name": "stadsnat.example", "resolved": "198.51.100.10", "times_ms": [4, 3, 3, 4]})
	await create_timer(Screen.PING_STEP * 4.0 + 0.3).timeout
	_check(output.text.contains("Pinging stadsnat.example [198.51.100.10]:") and output.text.contains("Reply from 198.51.100.10: time=4ms"),
			"a ping to a name shows the address it led to")
	var counts: Array = []
	screen.connect("count_requested", func(target: String, count: int) -> void: counts.append([target, count]))
	console.text_submitted.emit("ping -c 3 198.51.100.10")
	_check(counts == [["198.51.100.10", 3]] and not console.editable, "ping -c asks for a count and waits for the answers")
	screen.call("begin_count", {"code": "OK", "target": "198.51.100.10"})
	screen.call("show_one", {"code": "OK", "target": "198.51.100.10", "times_ms": [4, 3, 3, 4]}, 1)
	screen.call("show_one", {"code": "NO_LINK", "target": "198.51.100.10", "title": "No link"}, 2)
	console.gui_input.emit(_ctrl_c())
	_check(bool(screen.call("is_stopped")), "Ctrl+C stops it")
	screen.call("end_count", 2, 1, {"code": "NO_LINK", "title": "No link"})
	_check(output.text.contains("    1  reply from 198.51.100.10: time=4ms\n    2  no reply\n^C\n  2 sent, 1 received, 50% lost.") and console.editable, "and the count is written under it")
	console.text_submitted.emit("ping -c")
	_check(counts.size() == 1 and output.text.contains("ping -c 50 192.168.1.20"), "ping -c alone says how to use it")
	for line: String in output.text.split("\n"):
		_check(line.length() <= 49, "a console line fits the window without wrapping (%d: '%s')" % [line.length(), line])

	# Mail.
	var mails: Array = [
		{"from": "Micke Sandin", "subject": "any news?", "date": "Tue 5 Feb 2008 22:41", "lines": ["tja", "any news?", "/micke"]},
		{"from": "Jocke", "subject": "told you", "date": "Wed 6 Feb 2008 07:02", "lines": ["It works. Answer him."]}]
	screen.call("set_mail", mails)
	_check(windows.size() == 2, "mail that arrives before the window exists does not make one")
	screen.call("set_features", {"dns": true, "mail": true})
	await _frames(3)
	_check(windows.size() == 3 and _find_label(screen, "Mail") != null, "with mail on there is a third window")
	_check_pc_layout(screen, "three windows")
	var bars: Dictionary = screen.get("_bars") as Dictionary
	var rows: Control = screen.get("_mail_rows") as Control
	var subject: Label = screen.get("_mail_subject") as Label
	var body: RichTextLabel = screen.get("_mail_body") as RichTextLabel
	_check(rows.get_child_count() == 2 and subject.text == "told you" and body.text.contains("It works."), "the list has both mails and the newest one is open")
	_check((bars["mail"] as Control).size.y == (bars["console"] as Control).size.y and (bars["mail"] as ColorRect).color == Screen.TITLE_IDLE,
			"Mail has the same title bar as the others, grey while it is not in use")
	_check(body.get_global_rect().end.y <= (windows["mail"] as Control).get_global_rect().end.y, "the reading pane ends inside the window")
	await _click(view, (rows.get_child(1) as Control).get_global_rect().get_center())
	_check(subject.text == "told you" and body.text == "It works. Answer him.", "a click on a mail in the list opens it")
	_check((bars["mail"] as ColorRect).color == Screen.TITLE and (bars["console"] as ColorRect).color == Screen.TITLE_IDLE and not console.has_focus(),
			"Mail becomes the window in use")
	_check(str(((rows.get_child(1) as Control).get_child(0) as Label).text).begins_with(">"), "the open mail is marked in the list with more than colour")
	await _click(view, (bars["mail"] as Control).get_global_rect().position + Vector2(200, 18))
	_check(subject.text == "told you", "a click on Mail's title bar changes nothing in it")
	await _click(view, (screen.get("_output") as Control).get_global_rect().get_center())
	_check(console.has_focus() and (bars["mail"] as ColorRect).color == Screen.TITLE_IDLE, "a click on the command prompt takes it back")
	screen.call("set_attention", "mail")
	_check(screen.is_processing(), "Mail can call for attention")
	screen.call("focus_wanted")
	await _frames(2)
	_check((bars["mail"] as ColorRect).color == Screen.TITLE and not screen.is_processing(), "focus_wanted goes to Mail and the flashing stops")
	screen.call("set_mail", [])
	_check(rows.get_child_count() == 0 and subject.text == "The inbox is empty.", "an empty inbox says so")
	screen.call("set_mail", mails)

	# Starting over takes both away again.
	screen.call("set_features", {"dns": false, "mail": false})
	await _frames(3)
	_check(fields.size() == 3 and windows.size() == 2 and _find_label(screen, "Mail") == null and _find_label(screen, "DNS server") == null,
			"turned off, the field and the window are gone again")
	_check_pc_layout(screen, "two windows again")
	console.text_submitted.emit("ping 192.168.0.1")
	_check((seen["ping"] as Array).back() == "192.168.0.1", "the command prompt still works after that")
	view.queue_free()
	await _frames(2)


## Nothing on the PC's screen may overlap or be cut off: every window lies on the desktop
## above the task bar, no two windows share a pixel, and Network settings holds its parts.
func _check_pc_layout(screen: Control, label: String) -> void:
	var windows: Dictionary = screen.get("_windows") as Dictionary
	var desktop := Rect2(Vector2.ZERO, screen.size - Vector2(0, Screen.TASKBAR))
	var keys: Array = windows.keys()
	for i: int in keys.size():
		var rect: Rect2 = (windows[keys[i]] as Control).get_rect()
		_check(desktop.encloses(rect), "%s: the %s window is on the desktop, above the task bar" % [label, keys[i]])
		for j: int in range(i + 1, keys.size()):
			_check(not rect.intersects((windows[keys[j]] as Control).get_rect()), "%s: %s and %s do not overlap" % [label, keys[i], keys[j]])
	var settings: Control = windows["settings"] as Control
	var status: Label = screen.get("_status") as Label
	var apply: Button = _find_button(screen, "Apply")
	var lowest_field: float = 0.0
	for edit: Variant in (screen.get("_fields") as Dictionary).values():
		lowest_field = maxf(lowest_field, (edit as Control).get_rect().end.y)
	_check(status.position.y >= lowest_field and status.get_rect().end.y <= apply.position.y, "%s: the status text lies between the fields and the buttons" % label)
	_check(apply.get_rect().end.y <= settings.size.y - 6.0, "%s: the buttons are inside Network settings" % label)
	var back: Control = (screen.get("_input") as Control).get_parent_control()
	_check(back.get_rect().end.y <= (windows["console"] as Control).size.y and (screen.get("_input") as Control).get_rect().end.y <= back.size.y,
			"%s: the command line is inside the command prompt" % label)


func _click(view: SubViewport, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		view.push_input(event, true)
		await process_frame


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


func _collect_buttons(node: Node, text: String, into: Array[Button]) -> void:
	if node is Button and (node as Button).text == text:
		into.append(node as Button)
	for child: Node in node.get_children():
		_collect_buttons(child, text, into)


func _collect_icons(node: Node, icon_name: String, into: Array[Control]) -> void:
	if node.get_script() == Icon and str(node.get("icon")) == icon_name:
		into.append(node as Control)
	for child: Node in node.get_children():
		_collect_icons(child, icon_name, into)


func _find_button(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		var button := child as Button
		if button != null and button.text == text and not button is CheckBox:
			return button
		var deeper: Button = _find_button(child, text)
		if deeper != null:
			return deeper
	return null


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


func _collect_sliders(node: Node, into: Array[HSlider]) -> void:
	for child: Node in node.get_children():
		if child is HSlider:
			into.append(child as HSlider)
		_collect_sliders(child, into)


func _find_tab_bar(node: Node) -> TabBar:
	for child: Node in node.get_children():
		if child is TabBar:
			return child as TabBar
		var deeper: TabBar = _find_tab_bar(child)
		if deeper != null:
			return deeper
	return null


func _find_check_box(node: Node) -> CheckBox:
	for child: Node in node.get_children():
		if child is CheckBox:
			return child as CheckBox
		var deeper: CheckBox = _find_check_box(child)
		if deeper != null:
			return deeper
	return null


# ---------------------------------------------------------------------------
# The sheets of the stage where the garage gets online

const ISP_DATA: Dictionary = {
	"plans": [
		{"id": "bas", "name": "Bas", "down": 10, "up": 10, "fixed": false, "price": 249},
		{"id": "villa", "name": "Villa", "down": 100, "up": 10, "fixed": false, "price": 349},
		{"id": "foretag", "name": "Företag", "down": 100, "up": 100, "fixed": true, "price": 495}],
	"connection_fee": 995, "change_fee": 200,
	"words": {
		"title": "Leaflet", "heading": "Fibre here", "intro": "A network.",
		"address_fixed": "one fixed address", "address_changes": "address may change",
		"plans": {"bas": "For mail.", "villa": "For a household.", "foretag": "For firms."},
		"fees": "Connection {connection_fee}. Changing costs {change_fee}.", "small_print": "Ten working days.",
		"slip_heading": "Order slip", "slip_line": "Tick one.", "slip_post": "Post the slip", "slip_none": "No box is ticked.",
		"yours_ordered": "ordered", "yours": "ours", "posted": "Posted.", "ordered": "Posted {plan}. They come {date}.",
		"installed": "In since {day}. We have {plan} at {price}.",
		"change_heading": "Change plan", "change_line": "It costs {change_fee}.", "change_post": "Phone and change",
		"change_waiting": "{plan} from tomorrow."}}

const SHOP_DATA: Dictionary = {
	"items": [
		{"id": "r5", "name": "Tallnet R5", "price": 695, "group": "router"},
		{"id": "r5g", "name": "Tallnet R5G", "price": 1195, "group": "router"},
		{"id": "s8", "name": "Tallnet S8", "price": 249, "group": "switch"}],
	"words": {
		"title": "Price list", "heading": "Network things", "phone": "Orders by phone",
		"items": {"r5": "A router.", "r5g": "A faster router.", "s8": "A switch."},
		"small_print": "Full refund within 14 days.", "account": "In the account: {money}. Owed: {loan}.",
		"order": "Phone it in", "return": "Send it back", "state_ordered": "ordered, comes {date}",
		"state_arrived": "came. back until {date}", "state_placed": "in use. back until {date}",
		"return_over": "ours now since {date}", "state_returned": "sent back", "account_free": "In the account: {money}.", "only_one_ordered": "ordered the {name}", "only_one": "have the {name}"}}


## The firm on a day, with nothing ordered. Day 0 is Monday 28 January 2008.
func _firm(day: int) -> Dictionary:
	return {"day": day, "date": Calendar.date_of(day), "money": 8000, "loan": 0,
		"book": [{"day": 0, "text": "In the account at the start", "amount": 8000, "balance": 8000}],
		"fibre": {"state": "none", "plan": "", "next_plan": "", "install_day": 0, "fixed": false, "price": 0},
		"orders": [], "next": {}, "online": [false, false, false, false], "seen": {}, "price_list": ["r5", "r5g", "s8"]}


func _plan_boxes(sheet: Node) -> Array[Button]:
	var found: Array[Button] = []
	for node: Node in sheet.find_children("*", "Button", true, false):
		if node.has_meta("plan") and (node as Button).is_visible_in_tree():
			found.append(node as Button)
	return found


func _isp_sheet(holder: Control) -> void:
	var isp: Control = Isp.new()
	holder.add_child(isp)
	var asked: Array = []
	isp.connect("order_requested", func(plan: String) -> void: asked.append(["order", plan]))
	isp.connect("change_requested", func(plan: String) -> void: asked.append(["change", plan]))
	isp.connect("note_requested", func(id: String) -> void: asked.append(["note", id]))
	var firm: Dictionary = _firm(0)
	isp.call("show_offer", ISP_DATA, firm)
	await _settle()
	_check(_find_label(isp, "Leaflet") != null and _find_label(isp, "Fibre here") != null, "leaflet: the title and heading come from the words")
	for plan_name: String in ["Bas", "Villa", "Företag"]:
		_check(_find_label(isp, plan_name) != null, "leaflet: plan %s is in the table" % plan_name)
	_check(_find_label(isp, "100/10 Mbit/s") != null and _find_label(isp, Paper.kr(495)) != null and _find_label(isp, "one fixed address") != null
			and _count_labels(isp, "address may change") == 2, "leaflet: speed, price and kind of address for each plan")
	_check(_find_label(isp, "For a household.") != null, "leaflet: each plan has its sentence")
	_check(_find_label(isp, "Connection %s. Changing costs %s." % [Paper.kr(995), Paper.kr(200)]) != null, "leaflet: the fees are filled into the words")
	_check(_find_label_containing(isp, "ordered") == null and _find_label_containing(isp, "ours") == null, "leaflet: nothing is marked before an order")
	var boxes: Array[Button] = _plan_boxes(isp)
	_check(boxes.size() == 3 and boxes[2].text == "Företag, " + Paper.kr(495), "leaflet: the slip has a box for each plan")
	var post: Button = _visible_button(isp, "Post the slip")
	post.pressed.emit()
	await _frames(2)
	_check(asked.is_empty() and _find_label(isp, "No box is ticked.") != null, "leaflet: posting with no box ticked asks for nothing and says why")
	boxes[1].button_pressed = true
	boxes[2].button_pressed = true
	_check(not boxes[1].button_pressed and boxes[2].button_pressed, "leaflet: only one box is ticked at a time")
	boxes[2].pressed.emit()
	_check(_find_label(isp, "No box is ticked.") == null, "leaflet: ticking a box takes the complaint away")
	post.pressed.emit()
	_check(asked == [["order", "foretag"]], "leaflet: posting asks for the ticked plan, once")
	isp.call("show_result", {"ok": false, "code": "X", "text": "They did not get it."})
	await _frames(2)
	_check(_find_label(isp, "They did not get it.") != null and boxes[2].button_pressed, "leaflet: a refusal is said on the slip and the tick stays")
	_visible_button(isp, "Reality note").pressed.emit()
	_check(asked.back() == ["note", "getting_online"], "leaflet: asks for the note about getting online")

	# Posted: the slip is gone, the order is written on the leaflet.
	firm["fibre"] = {"state": "ordered", "plan": "foretag", "next_plan": "", "install_day": 14, "fixed": true, "price": 495}
	firm["next"] = {"day": 14, "text": "fibre installation"}
	isp.call("show_offer", ISP_DATA, firm)
	await _settle()
	_check(_find_label(isp, "Posted.") != null, "leaflet: nobody has rung them yet, so no day is said")
	isp.call("close_sheet")
	await _settle()
	isp.call("show_offer", ISP_DATA, firm)
	isp.call("open_sheet")
	await _settle()
	_check(_find_label(isp, "Posted Företag. They come Monday 11 February.") != null, "leaflet: after posting it says what was ordered and when they come")
	_check(_find_label(isp, "ordered") != null, "leaflet: the ordered plan has a word beside it, not only a tick")
	_check(_plan_boxes(isp).is_empty() and _visible_button(isp, "Post the slip") == null and _find_label(isp, "Order slip") == null,
			"leaflet: the slip is gone once it is posted")
	var ticks: Array[Control] = []
	_collect_icons(isp, "tick", ticks)
	_check(ticks.size() == 1 and ticks[0].is_visible_in_tree(), "leaflet: one plan has the tick in pen")
	var paper: Control = isp.get_child(0) as Control
	var tear: Control = isp.get("_tear") as Control
	_check(tear.get_global_rect().end.y <= paper.get_global_rect().end.y and paper.get_global_rect().end.y - tear.get_global_rect().end.y < 40.0,
			"leaflet: the torn edge is the last thing on the paper")

	# Installed: the plan in use, and changing it.
	firm = _firm(20)
	firm["fibre"] = {"state": "installed", "plan": "villa", "next_plan": "", "install_day": 14, "fixed": false, "price": 349}
	isp.call("show_offer", ISP_DATA, firm)
	await _settle()
	_check(_find_label(isp, "In since 11 Feb. We have Villa at %s." % Paper.kr(349)) != null and _find_label(isp, "ours") != null,
			"leaflet: installed, it says which plan the firm has")
	_check(_find_label(isp, "Change plan") != null and _find_label(isp, "It costs %s." % Paper.kr(200)) != null, "leaflet: changing plan has its own part")
	boxes = _plan_boxes(isp)
	_check(boxes.size() == 2 and boxes[0].get_meta("plan") == "bas" and boxes[1].get_meta("plan") == "foretag", "leaflet: the plan in use is not one to change to")
	asked.clear()
	_visible_button(isp, "Phone and change").pressed.emit()
	_check(asked.is_empty() and _find_label(isp, "No box is ticked.") != null, "leaflet: changing with no box ticked says why not")
	boxes[1].button_pressed = true
	_visible_button(isp, "Phone and change").pressed.emit()
	_check(asked == [["change", "foretag"]], "leaflet: 'Phone and change' asks for the ticked plan")
	(firm["fibre"] as Dictionary)["next_plan"] = "foretag"
	(firm["fibre"] as Dictionary)["plan_day"] = 21
	isp.call("show_offer", ISP_DATA, firm)
	await _settle()
	_check(_find_label(isp, "Ordered: Företag from tomorrow, Monday 18 February. Until then we have Villa.") != null, "leaflet: a change that is on its way is written down")
	_check(_plan_boxes(isp)[1].button_pressed, "leaflet: a refresh keeps the box the player ticked")
	_check(paper.size.y <= SCREEN.y, "leaflet: it fits on the screen")
	await _open_close(isp, "leaflet")
	isp.queue_free()


func _shop_sheet(holder: Control) -> void:
	var shop: Control = Shop.new()
	holder.add_child(shop)
	var asked: Array = []
	shop.connect("order_requested", func(item: String) -> void: asked.append(["order", item]))
	shop.connect("return_requested", func(order_id: int) -> void: asked.append(["return", order_id]))
	var firm: Dictionary = _firm(14)
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_find_label(shop, "Price list") != null and _find_label(shop, "Network things") != null and _find_label(shop, "Orders by phone") != null,
			"price list: title, heading and phone line come from the words")
	_check(_find_label(shop, "Tallnet R5G") != null and _find_label(shop, Paper.kr(1195)) != null and _find_label(shop, "A faster router.") != null,
			"price list: each line has a name, a price and a sentence")
	_check(_find_label(shop, "In the account: %s." % Paper.kr(8000)) != null, "price list: the account is noted on it")
	var phones: Array[Button] = []
	_collect_buttons(shop, "Phone it in", phones)
	_check(phones.size() == 3 and _visible_button(shop, "Send it back") == null, "price list: everything can be ordered, nothing returned")
	_check(phones[0].has_focus(), "price list: the first order button has focus")
	phones[1].pressed.emit()
	_check(asked == [["order", "r5g"]], "price list: phoning asks for that item")
	shop.call("show_result", {"ok": false, "code": "X", "text": "Nobody answered the phone."})
	await _frames(2)
	_check(_find_label(shop, "Nobody answered the phone.") != null, "price list: a refusal is said on the list")

	# Ordered: it says when it comes and there is nothing to press for it.
	firm["orders"] = [{"id": 1, "item": "r5", "name": "Tallnet R5", "price": 695, "state": "ordered", "arrive_day": 15, "return_until": 29}]
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_find_label(shop, "ordered, comes Tuesday 12 February") != null, "price list: an ordered item says the day it comes")
	phones.clear()
	_collect_buttons(shop, "Phone it in", phones)
	_check(phones.size() == 1 and phones[0].get_meta("item") == "s8", "price list: only the switch can still be ordered")
	_check(_find_label(shop, "ordered the Tallnet R5") != null, "price list: the other router says why it cannot be ordered")

	# Arrived: it can go back until a date, and one that was returned can be ordered again.
	firm = _firm(16)
	firm["orders"] = [
		{"id": 1, "item": "s8", "name": "Tallnet S8", "price": 249, "state": "returned", "arrive_day": 15, "return_until": 29},
		{"id": 2, "item": "r5", "name": "Tallnet R5", "price": 695, "state": "arrived", "arrive_day": 16, "return_until": 30}]
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_find_label(shop, "came. back until Wednesday 27 February") != null and _find_label(shop, "sent back") != null,
			"price list: arrived and returned are written beside their lines")
	asked.clear()
	_visible_button(shop, "Send it back").pressed.emit()
	_check(asked.size() == 1 and asked[0][0] == "return" and typeof(asked[0][1]) == TYPE_INT and asked[0][1] == 2, "price list: sending back asks with the order's number")
	phones.clear()
	_collect_buttons(shop, "Phone it in", phones)
	_check(phones.size() == 1 and phones[0].get_meta("item") == "s8", "price list: a returned item can be ordered again")
	((firm["orders"] as Array)[1] as Dictionary)["state"] = "placed"
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_find_label(shop, "in use. back until Wednesday 27 February") != null and _visible_button(shop, "Send it back") != null,
			"price list: a placed item can still go back")

	# Too late: no button, and the date it could have gone back by.
	firm["day"] = 31
	firm["date"] = Calendar.date_of(31)
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_visible_button(shop, "Send it back") == null and _find_label(shop, "ours now since Wednesday 27 February") != null,
			"price list: after the last day there is no return, and it says which day that was")
	firm["day"] = 30
	firm["date"] = Calendar.date_of(30)
	shop.call("show_list", SHOP_DATA, firm)
	await _settle()
	_check(_visible_button(shop, "Send it back") != null, "price list: on the last day it can still go back")
	_check((shop.get_child(0) as Control).size.y <= SCREEN.y, "price list: it fits on the screen")
	await _open_close(shop, "price list")
	shop.queue_free()


func _cashbook_sheet(holder: Control) -> void:
	var cash: Control = Cash.new()
	holder.add_child(cash)
	var firm: Dictionary = _firm(28)
	firm["money"] = 5815
	firm["loan"] = 500
	firm["book"] = [
		{"day": 0, "text": "In the account at the start", "amount": 8000, "balance": 8000},
		{"day": 14, "text": "Connection fee", "amount": -995, "balance": 7005},
		{"day": 14, "text": "Tallnet R5G", "amount": -1195, "balance": 5810},
		{"day": 28, "text": "Fibre for February", "amount": -495, "balance": 5315},
		{"day": 28, "text": "Lent by Jocke", "amount": 500, "balance": 5815}]
	cash.call("show_book", firm)
	await _settle()
	for head: String in ["Date", "What", "In", "Out", "Balance"]:
		_check(_find_label(cash, head) != null, "cash book: column '%s'" % head)
	var labels: Array[Label] = []
	_collect_labels(cash, labels)
	var texts: PackedStringArray = PackedStringArray()
	for label: Label in labels:
		texts.append(label.text)
	var first: int = texts.find("In the account at the start")
	var last: int = texts.find("Lent by Jocke")
	_check(first >= 0 and last > first, "cash book: the oldest line is at the top and the newest at the bottom")
	_check(texts[first - 1] == "28 Jan" and texts[first + 1] == Paper.number(8000) and texts[first + 2] == "" and texts[first + 3] == Paper.number(8000),
			"cash book: money that came in stands under In, with the balance after it")
	var fee: int = texts.find("Tallnet R5G")
	_check(texts[fee - 1] == "11 Feb" and texts[fee + 1] == "" and texts[fee + 2] == Paper.number(1195) and texts[fee + 3] == Paper.number(5810),
			"cash book: money that went out stands under Out, without a minus")
	_check(str(cash.call("owed_text")) == Paper.kr(500), "cash book: what is owed to Jocke is in the margin")
	_check(_find_label(cash, Paper.kr(5815)) != null and _find_label(cash, "In the account on 25 Feb") != null, "cash book: the sum and its date under the lines")
	firm["loan"] = 0
	cash.call("show_book", firm)
	await _frames(2)
	_check(str(cash.call("owed_text")) == "", "cash book: nothing owed, nothing in the margin")

	# A long book scrolls and opens on its newest line.
	var book: Array = []
	for i: int in 30:
		book.append({"day": i, "text": "Line %d" % (i + 1), "amount": -10, "balance": 8000 - 10 * (i + 1)})
	firm["book"] = book
	cash.call("show_book", firm)
	await _settle()
	var scroll: ScrollContainer = cash.get("_scroll") as ScrollContainer
	var newest: Label = _find_label(cash, "Line 30")
	_check(newest != null and scroll.get_global_rect().encloses(newest.get_global_rect()), "cash book: a long book opens with the newest line in view")
	_check(scroll.scroll_vertical > 0 and (cash.get_child(0) as Control).size.y <= SCREEN.y, "cash book: a long book scrolls and still fits on the screen")
	firm["book"] = []
	cash.call("show_book", firm)
	await _frames(2)
	_check(_find_label(cash, "Nothing written yet.") != null, "cash book: an empty book says so")
	await _open_close(cash, "cash book")
	cash.queue_free()


func _calendar_sheet(holder: Control) -> void:
	# The dates themselves.
	_check(Calendar.date_of(0)["text"] == "Monday 28 January" and Calendar.date_of(0)["year"] == 2008, "day 0 is Monday 28 January 2008")
	_check(Calendar.date_of(3)["text"] == "Thursday 31 January" and Calendar.date_of(4)["text"] == "Friday 1 February", "January has 31 days")
	_check(Calendar.date_of(14)["text"] == "Monday 11 February" and Calendar.date_of(14)["short"] == "11 Feb", "ten working days on is Monday 11 February")
	_check(Calendar.date_of(32)["text"] == "Friday 29 February" and Calendar.date_of(33)["text"] == "Saturday 1 March", "2008 is a leap year")
	_check(Calendar.date_of(338)["text"] == "Wednesday 31 December" and Calendar.date_of(339)["text"] == "Thursday 1 January"
			and Calendar.date_of(339)["year"] == 2009, "the year turns")
	_check(Calendar.date_of(397)["text"] == "Saturday 28 February" and Calendar.date_of(398)["text"] == "Sunday 1 March", "2009 is not a leap year")
	_check(Calendar.days_in_month(2008, 2) == 29 and Calendar.days_in_month(2009, 2) == 28 and Calendar.days_in_month(2008, 12) == 31, "month lengths")
	_check(Calendar.week_number(2008, 1, 28) == 5 and Calendar.week_number(2008, 1, 1) == 1 and Calendar.week_number(2008, 12, 29) == 1
			and Calendar.week_number(2008, 2, 11) == 7, "week numbers")
	_check(Calendar.date_of(14, {"day": 2, "date": {"year": 2008, "month": "January", "day": 30}})["text"] == "Monday 11 February",
			"the first day is worked out from the firm's own date, month by name")
	_check(Calendar.date_of(1, {"day": 0, "date": {"year": 2010, "month": 3, "day": 1}})["text"] == "Tuesday 2 March", "and by number, for any start")
	if FileAccess.file_exists("res://sim/game_date.gd") and FileAccess.get_file_as_string("res://data/balance.json").contains("\"calendar\""):
		var engine: GDScript = load("res://sim/game_date.gd") as GDScript
		var same: bool = engine != null
		for day: int in 800:
			same = same and (engine.call("of", day) as Dictionary)["text"] == Calendar.date_of(day)["text"]
		_check(same, "the calendar on the wall and the game's own calendar agree for 800 days")

	var calendar: Control = Calendar.new()
	holder.add_child(calendar)
	var asked: Array = []
	calendar.connect("end_day_requested", func(to_day: int) -> void: asked.append(to_day))
	var page: Control = calendar.get("_page") as Control
	var firm: Dictionary = _firm(2)
	firm["fibre"] = {"state": "ordered", "plan": "foretag", "next_plan": "", "install_day": 14}
	calendar.call("show_days", firm)
	await _settle()
	_check(_find_label(calendar, "January 2008") != null, "calendar: the page is January 2008")
	_check(int(page.get("first_weekday")) == 1 and int(page.get("last_day")) == 31 and int(page.get("weeks")) == 5,
			"calendar: January 2008 starts on a Tuesday and takes five weeks")
	_check(int(page.get("today")) == 30 and (page.get("notes") as Dictionary).is_empty(), "calendar: today is the 30th, and February's day is not on this page")
	_check((page.get("week_numbers") as PackedInt32Array) == PackedInt32Array([1, 2, 3, 4, 5]), "calendar: the weeks are numbered")
	_check(_find_label(calendar, "Monday 11 February: fibre installed") != null, "calendar: a waiting day in another month is written under the page")
	_check(_find_label(calendar, "Today is Wednesday 30 January.") != null, "calendar: today in words")
	_check(_visible_button(calendar, "Go home") != null, "calendar: when it cannot be known until when, it says Go home")
	firm["rest"] = {"day": 14, "text": "Mon 11 February"}
	calendar.call("show_days", firm)
	await _frames(3)
	var home: Button = _visible_button(calendar, "Go home until Mon 11 February")
	_check(home != null and home.has_focus(), "calendar: the button says until when, and Enter is for it")
	home.pressed.emit()
	home.pressed.emit()
	_check(asked == [-1], "calendar: a double click goes home once")
	await create_timer(0.5).timeout
	firm["rest"] = {"day": 3, "text": "Thu 31 January"}
	calendar.call("show_days", firm)
	await _frames(3)
	_check(_visible_button(calendar, "Go home until Thu 31 January") != null and calendar.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text.contains("until")).size() == 1,
			"calendar: there is one way home")

	firm = _firm(9)
	firm["fibre"] = {"state": "ordered", "plan": "foretag", "next_plan": "", "install_day": 14}
	calendar.call("show_days", firm)
	await _settle()
	_check(_find_label(calendar, "February 2008") != null and _find_label(calendar, "January 2008") == null, "calendar: in February the page is February")
	_check(int(page.get("first_weekday")) == 4 and int(page.get("last_day")) == 29 and int(page.get("weeks")) == 5,
			"calendar: February 2008 starts on a Friday and has 29 days")
	_check(int(page.get("today")) == 6 and page.get("notes") == {11: PackedStringArray(["fibre installed"])},
			"calendar: today is ringed and the waiting day has its word")
	var monday: Rect2 = page.call("cell_of", 11) as Rect2
	var friday: Rect2 = page.call("cell_of", 1) as Rect2
	var last: Rect2 = page.call("cell_of", 29) as Rect2
	_check(is_equal_approx(monday.position.x, (page.call("cell_of", 4) as Rect2).position.x) and monday.position.y > friday.position.y
			and friday.position.x > monday.position.x, "calendar: weeks start on Monday")
	_check(Rect2(Vector2.ZERO, page.size).encloses(last) and Rect2(Vector2.ZERO, page.size).encloses(friday), "calendar: every day of the month is on the page")
	_check(not (calendar.get("_beyond_row") as Control).visible,
			"calendar: a waiting day on the page is not written under it as well")

	firm = _firm(13)
	firm["fibre"] = {"state": "ordered", "plan": "foretag", "next_plan": "", "install_day": 14}
	calendar.call("show_days", firm)
	await _frames(3)
	_check((page.get("notes") as Dictionary).keys() == [11], "calendar: tomorrow can be the waiting day")
	firm = _firm(33)
	firm["rest"] = {"day": -1, "text": ""}
	calendar.call("show_days", firm)
	await _frames(3)
	_check(_find_label(calendar, "March 2008") != null and int(page.get("first_weekday")) == 5 and int(page.get("weeks")) == 6 and (page.get("notes") as Dictionary).is_empty(),
			"calendar: March 2008 starts on a Saturday, takes six weeks, and nothing is waiting")
	var skips: Array[Node] = calendar.find_children("*", "Button", true, false)
	var shown: int = 0
	for node: Node in skips:
		if (node as Button).is_visible_in_tree():
			shown += 1
	_check(shown == 2 and _visible_button(calendar, "Go home") != null, "calendar: with nothing known there is Close and one way home, nothing else (got %d)" % shown)
	_check((calendar.get_child(0) as Control).size.y <= SCREEN.y, "calendar: six weeks still fit on the screen")
	await _open_close(calendar, "calendar")
	calendar.queue_free()


func _router5_sheet(holder: Control) -> void:
	var router: Control = Router5.new()
	holder.add_child(router)
	var asked: Array = []
	router.connect("lan_requested", func(ip: String, mask: String) -> void: asked.append(["lan", ip, mask]))
	router.connect("internet_requested", func(mode: String, ip: String, mask: String, gateway: String) -> void: asked.append(["internet", mode, ip, mask, gateway]))
	router.connect("nat_requested", func(on: bool) -> void: asked.append(["nat", on]))
	router.connect("note_requested", func(id: String) -> void: asked.append(["note", id]))
	var device: Dictionary = {"kind": "nat_router", "name": "Tallnet R5", "present": true,
		"ports": {"wan": {"link": false}, "lan1": {"link": true}, "lan2": {"link": false}, "lan3": {"link": false}, "lan4": {"link": false}},
		"lan": {"ip": "192.168.0.1", "mask": "255.255.255.0"},
		"wan": {"mode": "none", "ip": "", "mask": "", "gateway": "", "up": false}, "nat": true}
	router.call("show_router", device)
	await _settle()
	var tabs: TabBar = _find_tab_bar(router)
	var edits: Array[LineEdit] = []
	_collect_edits(router, edits)
	_check(_find_label(router, "Tallnet R5") != null, "new router: the sheet is named after the device")
	_check(tabs != null and tabs.tab_count == 2 and tabs.get_tab_title(0) == "Inside" and tabs.get_tab_title(1) == "Internet", "new router: two pages")
	_check(edits.size() == 5 and edits[0].text == "192.168.0.1" and edits[1].text == "255.255.255.0", "new router: the inside address and mask as shipped")
	_check(edits[0].has_focus() and edits[0].is_visible_in_tree() and not edits[2].is_visible_in_tree(), "new router: it opens on Inside, in the address field")
	_check(_find_label(router, "Ports: LAN 1 link, LAN 2 no cable, LAN 3 no cable, LAN 4 no cable.") != null, "new router: the cables are said in words")
	for edit: LineEdit in edits:
		_check(edit.keep_editing_on_text_submit, "new router: Enter leaves the cursor in the field")
		var kept: String = edit.text
		edit.clear()
		_paste(edit, "ip: 10.o.0,1 /24\\n")
		_check(edit.text == "10..0124", "new router: a field keeps only digits and dots (got '%s')" % edit.text)
		edit.text = kept
	_visible_button(router, "Apply").pressed.emit()
	_check(asked.is_empty() and _find_label(router, "Nothing changed.") != null, "new router: Apply with no change asks for nothing and says so")
	edits[0].text = "192.168.1.1"
	edits[0].text_submitted.emit(edits[0].text)
	_check(asked == [["lan", "192.168.1.1", "255.255.255.0"]], "new router: Enter in the inside address asks for it")
	router.call("show_result", {"ok": false, "code": "BAD", "field": "ip", "text": "That address is taken."})
	await _frames(2)
	_check(_find_label(router, "That address is taken.") != null and edits[0].has_theme_color_override("font_color")
			and _find_label(router, "Not set. Look for the cross.") != null, "new router: a refused inside address is marked and explained")
	router.call("show_router", device)
	_check(edits[0].text == "192.168.1.1", "new router: fresh state does not wipe a value the player still has to mend")
	_visible_button(router, "Revert").pressed.emit()
	_check(edits[0].text == "192.168.0.1" and not edits[0].has_theme_color_override("font_color") and _find_label(router, "That address is taken.") == null,
			"new router: Revert puts the inside address back and clears the mark")
	edits[0].text = "192.168.1.1"
	_visible_button(router, "Apply").pressed.emit()
	(device["lan"] as Dictionary)["ip"] = "192.168.1.1"
	router.call("show_result", {"ok": true})
	router.call("show_router", device)
	_check(_find_label(router, "Set. Inside, the router is 192.168.1.1, mask 255.255.255.0.") != null, "new router: an accepted inside address is said back")
	asked.clear()
	_visible_button(router, "Reality note").pressed.emit()
	_check(asked == [["note", "public_private"]], "new router: the Inside page asks for the note on private addresses")

	# Internet.
	tabs.current_tab = 1
	await _frames(3)
	var boxes: Array[Node] = router.find_children("*", "CheckBox", true, false)
	var auto: CheckBox = boxes[0] as CheckBox
	var fixed: CheckBox = boxes[1] as CheckBox
	var nat: CheckBox = boxes[2] as CheckBox
	_check(auto.text == "Get the address from the ISP" and fixed.text == "Fixed address" and not auto.button_pressed and not fixed.button_pressed,
			"new router: nothing is chosen for the internet side at first")
	_check(_find_label_containing(router, "no address yet. Choose below") != null, "new router: it says the internet side has no address and why")
	_check(not edits[2].is_visible_in_tree(), "new router: no address fields until 'Fixed address' is chosen")
	asked.clear()
	_visible_button(router, "Apply").pressed.emit()
	_check(asked.is_empty() and _find_label(router, "Choose one of the two first.") != null, "new router: Apply with nothing chosen says what to do")
	auto.button_pressed = true
	_visible_button(router, "Apply").pressed.emit()
	_check(asked == [["internet", "auto", "", "", ""]], "new router: 'from the ISP' asks with no addresses")
	(device["wan"] as Dictionary)["mode"] = "auto"
	router.call("show_result", {"ok": true})
	router.call("show_router", device)
	_check(_find_label_containing(router, "no address yet. There is no cable in the INTERNET port") != null, "new router: waiting for an address, it says the cable is missing")
	((device["ports"] as Dictionary)["wan"] as Dictionary)["link"] = true
	router.call("show_router", device)
	_check(_find_label_containing(router, "nothing at the other end hands out addresses") != null, "new router: a link that gives no address is explained")
	device["wan"] = {"mode": "auto", "ip": "203.0.113.100", "mask": "255.255.255.0", "gateway": "203.0.113.1", "up": true}
	router.call("show_router", device)
	_check(_find_label(router, "Right now: 203.0.113.100, mask 255.255.255.0, gateway 203.0.113.1. The ISP handed it out.") != null,
			"new router: it shows the address the ISP handed out")
	fixed.button_pressed = true
	await _frames(2)
	_check(edits[2].is_visible_in_tree() and edits[3].is_visible_in_tree() and edits[4].is_visible_in_tree() and not auto.button_pressed,
			"new router: 'Fixed address' brings the three fields, and only one of the two is chosen")
	edits[2].text = "203.0.113.58"
	edits[3].text = "255.255.255.0"
	edits[4].text = "203.0.114.1"
	asked.clear()
	edits[4].text_submitted.emit(edits[4].text)
	_check(asked == [["internet", "fixed", "203.0.113.58", "255.255.255.0", "203.0.114.1"]], "new router: Enter in a fixed field asks with all three")
	router.call("show_result", {"ok": false, "code": "BAD", "field": "gateway", "text": "The gateway is not on that network."})
	await _frames(2)
	_check(_find_label(router, "The gateway is not on that network.") != null and edits[4].has_theme_color_override("font_color")
			and not edits[2].has_theme_color_override("font_color"), "new router: the wrong one of the three is marked")
	_visible_button(router, "Revert").pressed.emit()
	await _frames(2)
	_check(auto.button_pressed and not edits[2].is_visible_in_tree() and _find_label(router, "The gateway is not on that network.") == null,
			"new router: Revert goes back to what the router is doing")
	device["wan"] = {"mode": "fixed", "ip": "203.0.113.58", "mask": "255.255.255.0", "gateway": "203.0.113.1", "up": true}
	router.call("show_router", device)
	_check(fixed.button_pressed and edits[2].text == "203.0.113.58" and edits[4].text == "203.0.113.1"
			and _find_label_containing(router, "You typed it in yourself.") != null, "new router: a fixed address is shown in the fields and in words")
	((device["ports"] as Dictionary)["wan"] as Dictionary)["link"] = false
	(device["wan"] as Dictionary)["up"] = false
	router.call("show_router", device)
	_check(_find_label_containing(router, "set to 203.0.113.58") != null and _find_label_containing(router, "no cable in the INTERNET port") != null,
			"new router: a fixed address with the cable out says so")
	asked.clear()
	_visible_button(router, "Reality note").pressed.emit()
	_visible_button(router, "About NAT").pressed.emit()
	_check(asked == [["note", "getting_online"], ["note", "nat"]], "new router: the Internet page and the NAT switch each ask for their note")

	# NAT.
	_check(nat.button_pressed and nat.text == "Address translation (NAT): on", "new router: NAT is on, in words")
	_check(_find_label_containing(router, "puts its own internet address on everything your PCs send out") != null, "new router: one sentence says what NAT does")
	asked.clear()
	nat.button_pressed = false
	_check(asked == [["nat", false]] and nat.text == "Address translation (NAT): off", "new router: switching NAT off asks at once and says off")
	router.call("show_result", {"ok": false, "code": "BAD", "text": "Not now."})
	_check(nat.button_pressed and asked.size() == 1 and _find_label(router, "Not now.") != null, "new router: a refused switch goes back, without asking again")
	nat.button_pressed = false
	device["nat"] = false
	router.call("show_result", {"ok": true})
	router.call("show_router", device)
	_check(not nat.button_pressed and asked == [["nat", false], ["nat", false]] and _find_label(router, "Address translation is off.") != null,
			"new router: an accepted switch stays and is said back")

	# The arrow for the step.
	var arrows: Array[Control] = []
	_collect_icons(router, "arrow", arrows)
	_check(arrows.size() == 5, "new router: five places for the drawn arrow")
	for wanted: Array in [["lan", 0, edits[0]], ["internet", 1, auto], ["nat", 1, nat]]:
		var before: int = tabs.current_tab
		router.call("set_wanted", wanted[0])
		await _frames(2)
		_check(tabs.current_tab == before, "new router: an open sheet never turns its own pages")
		tabs.current_tab = int(wanted[1])
		await _frames(2)
		var showing: Array[Control] = arrows.filter(func(arrow: Control) -> bool: return arrow.is_visible_in_tree())
		_check(showing.size() == 1 and tabs.current_tab == int(wanted[1]), "new router: wanted '%s' has the one arrow on its page" % str(wanted[0]))
		_check(showing.size() == 1 and absf(showing[0].get_global_rect().get_center().y - (wanted[2] as Control).get_global_rect().get_center().y) < 30.0
				and showing[0].get_global_rect().end.x <= (wanted[2] as Control).get_global_rect().position.x + 1.0,
				"new router: the arrow stands left of what it points at ('%s')" % str(wanted[0]))
	router.call("set_wanted", "")
	_check(arrows.filter(func(arrow: Control) -> bool: return arrow.visible).is_empty(), "new router: nothing wanted, no arrow")
	router.call("close_sheet")
	await _settle()
	router.call("set_wanted", "nat")
	router.call("show_router", device)
	await _settle()
	_check(tabs.current_tab == 1 and nat.has_focus(), "new router: it opens on the wanted page, on the wanted control")
	router.call("set_wanted", "bogus")
	_check(arrows.filter(func(arrow: Control) -> bool: return arrow.visible).is_empty(), "new router: an unknown name means nothing is wanted")
	await _open_close(router, "new router sheet")
	router.queue_free()


func _paper_sheet(holder: Control) -> void:
	var paper: Control = PaperPage.new()
	holder.add_child(paper)
	paper.call("show_paper", {"title": "Printed mail", "kind": "print", "lines": ["From: Micke", "", "tja {who}", "what would it cost a month?"]}, {"who": "jocke"})
	await _settle()
	_check(_find_label(paper, "Printed mail") != null and _find_label(paper, "tja jocke") != null and _find_label_containing(paper, "{who}") == null,
			"paper: the lines are shown with their {names} filled in")
	_check(_find_label(paper, "tja jocke").get_theme_font("font") == Paper.mono_font(), "paper: a printed mail is in console type")
	paper.call("show_paper", {"title": "Letter", "kind": "letter", "lines": ["THE SENDER", "Enter these values.", "Gateway:  {gateway}", "Name server:\t{dns}"]},
			{"gateway": "203.0.113.1", "dns": "198.51.100.53"})
	await _settle()
	_check((paper.get("_lines") as Node).get_child(0) is PaperSheet.LetterHead, "paper: a letter has the sender's mark at its head")
	_check(_find_label(paper, "Gateway:") != null and _find_label(paper, "203.0.113.1") != null and _find_label(paper, "203.0.113.1").theme_type_variation == &"Mono",
			"paper: a name and a number stand in two columns, the number in console type")
	_check(_find_label(paper, "Name server:") != null and _find_label(paper, "198.51.100.53") != null, "paper: a tab splits a line the same way")
	_check(absf(_find_label(paper, "203.0.113.1").get_global_rect().position.x - _find_label(paper, "198.51.100.53").get_global_rect().position.x) < 1.0,
			"paper: the numbers stand under each other")
	paper.call("show_paper", {"title": "On the tyres", "kind": "hand", "lines": ["We need the tyres by Saturday."]}, {})
	await _settle()
	_check(_find_label(paper, "We need the tyres by Saturday.").get_theme_font("font") == Paper.hand_font()
			and _find_label(paper, "On the tyres").theme_type_variation == &"Hand", "paper: a note in pen is in handwriting")
	_check((paper.get_child(0) as Control).size.y < 400.0, "paper: a short note is a small sheet")
	var long_lines: Array = []
	for i: int in 40:
		long_lines.append("Paragraph %d of a long mail that goes on about tyres, heats and the photo folder for a good while." % (i + 1))
	paper.call("show_paper", {"title": "Long", "kind": "print", "lines": long_lines}, {})
	await _settle()
	var scroll: ScrollContainer = paper.get("_scroll") as ScrollContainer
	_check((paper.get_child(0) as Control).size.y <= SCREEN.y and scroll.get_v_scroll_bar().max_value > scroll.size.y, "paper: a long page fits on the screen and scrolls")
	_check(_find_label_containing(paper, "Paragraph 1 of").get_global_rect().position.y >= scroll.get_global_rect().position.y, "paper: it opens at the top")
	paper.call("show_paper", {"title": "Odd", "kind": "carved in stone", "lines": ["Still readable."]}, {})
	await _settle()
	_check(_find_label(paper, "Still readable.") != null, "paper: an unknown kind is shown as a printed page")
	await _open_close(paper, "paper")
	paper.queue_free()


## With no new keys in the firm or the data, the leaflet and the list are what they were.
func _nothing_new_yet() -> void:
	var firm: Dictionary = {"day": 20, "date": Calendar.date_of(20), "money": 8000, "loan": 0, "orders": [], "book": [], "price_list": ["r5", "r5g", "s8"],
			"fibre": {"state": "installed", "plan": "foretag", "ordered_day": 0, "install_day": 14, "next_plan": "", "fixed": true}}
	var isp: Sheet = Isp.new()
	root.add_child(isp)
	isp.call("show_offer", _read("res://data/isp.json"), firm)
	await _settle()
	_check(isp.sheet_size.x == 1060.0 and _find_label(isp, "One more address") != null, "a second address can be had with the plan that has a fixed one")
	isp.close_sheet()
	await _settle()
	isp.queue_free()
	var shop: Sheet = Shop.new()
	root.add_child(shop)
	shop.call("show_list", _read("res://data/shop.json"), firm)
	await _settle()
	_check(shop.sheet_size.x == 860.0 and _find_label_containing(shop, "146 GB") == null and _find_label_containing(shop, "shelf") == null,
			"the price list keeps its size and has no parts on it")
	_check(not shop.is_double_click() and shop.is_double_click(), "the second of two quick clicks is the same click")
	await create_timer(0.5).timeout
	_check(not shop.is_double_click(), "and half a second later it is a new one")
	shop.close_sheet()
	await _settle()
	shop.queue_free()


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _ctrl_c() -> InputEventKey:
	var out := InputEventKey.new()
	out.keycode = KEY_C
	out.ctrl_pressed = true
	out.pressed = true
	return out
