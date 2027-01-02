extends "res://tests/screen_test.gd"
## The papers of the places outside the garage, used the way a player does it: with the mouse and the
## keyboard on a screen of a real size. Every control is pressed, twice in a row as well, with wrong
## input and with Esc. Where a command exists already the state comes from a real host. What the
## rest of the state looks like is in _firm().
##
##   godot --headless --path . --script res://tests/ui_smoke_places.gd [-- <pictures> [<page>]]
##
## Prints UI_PLACES_OK and exits 0, or lists what failed and exits 1. Pictures need a window.

const Paper := preload("res://ui/paper_theme.gd")
const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(3840, 2160)]
const PAGES: PackedStringArray = ["map", "talk", "offer", "notebook", "sketch", "card", "sign", "tell", "router", "pc", "isp", "money"]

var _checks: int = 0
var _failed: int = 0
var _folder: String = ""
var _view: SubViewport
var _holder: Control
var _heard: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 and args[0] != "-" else ""
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.handle_input_locally = true
	root.add_child(_view)
	var wall := ColorRect.new()
	wall.color = Color("77807f")
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(wall)
	_holder = Control.new()
	_view.add_child(_holder)
	await _screen(SIZES[0])
	for page: String in PAGES:
		if (args.size() < 2 or args[1] == page) and has_method("_" + page):
			await call("_" + page)
	print("UI_PLACES_OK checks=%d" % _checks if _failed == 0 else "UI_PLACES_FAILED %d of %d" % [_failed, _checks])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# Hands and eyes

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("  FAIL: " + what)


## The canvas the project makes of a screen: 1920 wide and 1080 high at the least.
func _screen(wanted: Vector2i) -> void:
	var canvas: Vector2 = Vector2(wanted) / minf(float(wanted.x) / 1920.0, float(wanted.y) / 1080.0)
	_view.size = wanted
	_view.size_2d_override = Vector2i(canvas)
	_view.size_2d_override_stretch = true
	_holder.size = canvas
	for i: int in 4:
		await process_frame


func _settle(seconds: float = 0.3) -> void:
	await create_timer(seconds).timeout
	for i: int in 3:
		await process_frame


## A picture on every screen, and a check that everything stays on it.
func _shot(sheet: Control, file: String) -> void:
	await _settle()
	for wanted: Vector2i in SIZES:
		await _screen(wanted)
		await _settle(0.05)
		_fits(sheet, "%s at %d" % [file, wanted.x])
		if _folder != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			_view.get_texture().get_image().save_png(_folder.path_join("%s_%dx%d.png" % [file, wanted.x, wanted.y]))
	await _screen(SIZES[0])


## The paper is on the screen, and every word and every button of it is on the paper.
func _fits(sheet: Control, label: String) -> void:
	var paper: Rect2 = (sheet.get("_paper") as Control).get_global_rect()
	_check(Rect2(Vector2.ZERO, _holder.size).encloses(paper), "%s: the paper is on the screen (%s of %s)" % [label, paper, _holder.size])
	for node: Node in sheet.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and (control is Label or control is BaseButton or control is LineEdit) and not _is_scrolled(control, sheet):
			_check(paper.grow(1.0).encloses(control.get_global_rect()), "%s: '%s' is on the paper (%s in %s)" % [label, control.get("text"), control.get_global_rect(), paper])


func _is_scrolled(control: Control, sheet: Control) -> bool:
	var at: Node = control
	while at != sheet:
		at = at.get_parent()
		if at is ScrollContainer:
			return true
	return false


func _press(at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		_view.push_input(click, true)
	await process_frame


func _move(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_view.push_input(motion, true)
	await process_frame


## A click with the mouse where the control is. Long enough after the last one to be a new one.
func _click(control: Control, again: bool = false) -> void:
	_check(control != null and control.is_visible_in_tree(), "there is something to click")
	if control == null:
		return
	if not again:
		await create_timer(0.47).timeout
	await _move(control.get_global_rect().get_center())
	await _press(control.get_global_rect().get_center())


func _key(code: Key, letter: String = "") -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.unicode = letter.unicode_at(0) if letter != "" and down else 0
		key.pressed = down
		_view.push_input(key, true)
	await process_frame


func _type(text: String) -> void:
	for i: int in text.length():
		await _key(KEY_NONE if not text[i].to_upper() in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"] else (KEY_0 + text[i].to_int()) as Key, text[i])


func _focus() -> Control:
	return _view.gui_get_focus_owner()


func _add(sheet: Control) -> Control:
	_heard.clear()
	_holder.add_child(sheet)
	return sheet


## Everything a signal says is kept in `_heard`.
func _listen(what: Signal, name_of: String, count: int) -> void:
	match count:
		0:
			what.connect(func() -> void: _heard.append([name_of]))
		1:
			what.connect(func(a: Variant) -> void: _heard.append([name_of, a]))
		2:
			what.connect(func(a: Variant, b: Variant) -> void: _heard.append([name_of, a, b]))
		_:
			what.connect(func(a: Variant, b: Variant, c: Variant) -> void: _heard.append([name_of, a, b, c]))


func _count(name_of: String) -> int:
	return _heard.filter(func(entry: Array) -> bool: return entry[0] == name_of).size()


func _last(name_of: String) -> Array:
	for i: int in range(_heard.size() - 1, -1, -1):
		if _heard[i][0] == name_of:
			return _heard[i]
	return []


func _data(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)) as Dictionary


## Esc puts it away, and says so once.
func _esc_closes(sheet: Sheet, label: String) -> void:
	var closed: Array = [0]
	sheet.closed.connect(func() -> void: closed[0] += 1)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _settle(0.15)
	_check(not sheet.is_open and not sheet.visible and closed[0] == 1, "%s: Esc closes it, once" % label)


# ---------------------------------------------------------------------------
# The state

## The clinic as the rules have it now, with the player there.
func _clinic_host() -> GameHost:
	var host := GameHost.new()
	host._sim.put_in_place("clinic")
	host._sim.place = "clinic"
	return host


## The host's state with what the story keeps beside it, in the shapes of 2.7.
func _state(host: GameHost, clinic: Dictionary = {}, office: Dictionary = {}) -> Dictionary:
	var state: Dictionary = host.get_state()
	var firm: Dictionary = state["firm"]
	firm["name"] = "Kabel & Kaffe"
	firm["clinic"] = (firm.get("clinic", {}) as Dictionary).merged({"state": "seen", "day": 100, "contract": "", "brings": [], "looked": [], "seen_ip": {},
			"was_ip": {}, "pause": false, "cut": [], "notebook": [], "invoices": [], "mails": [], "open_tonight": true, "next_open": 101}, true).merged(clinic, true)
	firm["office"] = {"state": "none", "sign": "", "sign_day": -1, "desk": ""}.merged(office, true)
	return state


# ---------------------------------------------------------------------------
# The pages

func _map() -> void:
	var sheet: MapSheet = _add(MapSheet.new())
	_listen(sheet.go_requested, "go", 1)
	var state: Dictionary = _state(_clinic_host())
	state["place"] = {"at": "garage", "known": ["garage", "clinic"]}
	sheet.show_map(state)
	await _settle()
	var spots: Dictionary = sheet.get("_spots")
	_check(not (spots["office"] as Button).visible, "nobody has heard of the room yet")
	_check(_focus() == spots["clinic"], "the keyboard starts at the only place to go to")
	await _shot(sheet, "map_open")
	var close: Rect2 = (sheet.get("_close_button") as Button).get_global_rect()
	_check((sheet.get("_board") as Control).get_global_rect().encloses(close), "Close lies on the envelope")
	for place: String in spots:
		_check(not close.intersects((spots[place] as Button).get_global_rect()), "Close does not lie on %s" % place)
	await _click(spots["garage"])
	_check(_count("go") == 0, "nobody drives to where they are")
	await _click(spots["clinic"])
	await _click(spots["clinic"], true)
	_check(_heard == [["go", "clinic"]], "a click asks to drive there, and a double click is one (%s)" % [_heard])
	sheet.show_result({"ok": false, "text": "The clinic is closed this evening. It is open late again on Monday 5 May, and somebody has to be there to open the door."})
	await _shot(sheet, "map_refused")
	await create_timer(0.47).timeout
	await _key(KEY_ENTER)
	_check(_count("go") == 2 and sheet.get("_problem") == "", "Enter asks again, and what was wrong is gone")
	(state["firm"]["clinic"] as Dictionary).merge({"open_tonight": false, "next_open": 260}, true)
	state["place"]["known"] = ["garage", "clinic", "office"]
	sheet.show_map(state)
	await _shot(sheet, "map_closed")
	await _click(spots["clinic"])
	_check(_count("go") == 2, "a closed place is not a button, and says when it opens")
	state["place"]["at"] = "office"
	state["firm"]["office"]["state"] = "rented"
	sheet.show_map(state)
	await _shot(sheet, "map_office")
	_check(str((sheet.get("_names") as Dictionary)["office"]) == "Our office", "a room that is rented is ours")
	await _click(spots["garage"])
	_check(_last("go") == ["go", "garage"], "home again")
	state["place"] = {"at": "garage", "known": MapSheet.PLACES.keys()}
	sheet.show_map(state, "school")
	await _settle()
	await _shot(sheet, "map_all")
	_map_words_are_free(sheet)
	state["place"]["at"] = "school"
	sheet.show_map(state)
	await _settle()
	await _shot(sheet, "map_school")
	_map_words_are_free(sheet)
	await _esc_closes(sheet, "map")
	sheet.queue_free()


## Nothing that is drawn runs through a name or what stands under it.
func _map_words_are_free(sheet: MapSheet) -> void:
	var drawn: Array[Array] = [["the railway", MapSheet.RAILWAY, 9.0], ["the way to the mill", MapSheet.MILL_ROAD[0], float(MapSheet.MILL_ROAD[1])],
			["the way to the school", MapSheet.SCHOOL_ROAD[0], float(MapSheet.SCHOOL_ROAD[1])]]
	for road: Array in MapSheet.ROADS:
		drawn.append(["a road", road[0], float(road[1])])
	for place: String in MapSheet.PLACES:
		var all: Rect2 = sheet.call("_area", place) as Rect2
		var from: float = (MapSheet.PLACES[place]["text"] as Vector2).x - 2.0
		var words := Rect2(from, all.position.y + 4.0, all.end.x - from - 6.0, all.size.y - 8.0)
		for line: Array in drawn:
			var points: Array = line[1]
			var hit: bool = false
			for i: int in points.size() - 1:
				for step: int in 41:
					hit = hit or words.grow(float(line[2]) + 1.0).has_point((points[i] as Vector2).lerp(points[i + 1], step / 40.0))
			_check(not hit, "%s does not run through the name of %s" % [line[0], place])
		for house: Rect2 in MapSheet.HOUSES:
			_check(not words.intersects(house), "no house stands in the name of %s (%s)" % [place, house])
		for other: String in MapSheet.PLACES:
			_check(other == place or not words.intersects(sheet.call("_area", other) as Rect2), "%s and %s have room beside each other" % [place, other])


func _talk() -> void:
	var sheet: TalkSheet = _add(TalkSheet.new())
	_listen(sheet.line_chosen, "line", 1)
	_listen(sheet.spoke, "spoke", 1)
	sheet.pace = 1.0
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/places_talk.json")) as Dictionary
	var phone: Dictionary = people["phone_eva"]
	var all: Array = (phone["say"] as Array).map(func(line: Dictionary) -> Dictionary: return {"id": line["id"], "text": line["you"]})
	sheet.show_talk({"who": phone["who"], "phone": true, "lines": phone["opening"], "choices": all})
	await _settle(0.8)
	_check(_count("spoke") > 2 and sheet.first_choice() == null, "she is talking, and nothing can be said yet")
	_check((sheet.get("_rows") as Node).get_children().all(func(row: Node) -> bool: return not (row as Control).visible), "an answer is not shown before its question")
	await _shot(sheet, "talk_talking")
	var low: float = (sheet.get("_paper") as Control).size.y
	var go_on: Button = sheet.get("_go_on")
	var said: Label = sheet.get("_said")
	await _click(go_on)
	_check(said.visible_characters == -1 and said.text == phone["opening"][0], "a press shows the whole sentence")
	await _click(said)
	_check(said.text == phone["opening"][1], "a click on the words goes on to the next one")
	var foot: float = (sheet.get("_leave") as Control).get_global_rect().end.y
	await _click(go_on)
	await _settle(0.4)
	_check((sheet.get("_paper") as Control).size.y > low + 60.0, "the paper is higher when there is something to answer (%s, %s)" % [low, (sheet.get("_paper") as Control).size.y])
	_check(absf((sheet.get("_leave") as Control).get_global_rect().end.y - foot) < 1.5, "and grows upwards: what is at the bottom of it stays")
	_check(_focus() == sheet.first_choice() and sheet.first_choice() != null, "when she has finished the keyboard is at the first thing to say")
	_check((sheet.get("_rows") as Node).get_children().all(func(row: Node) -> bool: return (row as Control).visible), "and is there when it has been asked")
	await _shot(sheet, "talk_choices")
	var places: Array = _rows_of(sheet)
	await _click(_row_named(sheet, "else"))
	await _click(_row_named(sheet, "come"), true)
	_check(_heard.filter(func(entry: Array) -> bool: return entry[0] == "line") == [["line", "else"]], "one thing is said at a time")
	sheet.show_result({"ok": false, "text": "That cannot be said here."})
	await _settle(0.1)
	_check(_rows_of(sheet) == places and said.text == "That cannot be said here.", "a no moves nothing")
	await _shot(sheet, "talk_refused")
	await _click(_row_named(sheet, "else"))
	_check(_count("line") == 2, "after a no it can be said again")
	sheet.show_talk({"who": phone["who"], "phone": true, "you": all[1]["text"], "lines": [phone["say"][1]["answer"]], "choices": [all[0], all[2]]})
	await _settle(0.1)
	await _click(go_on)
	await _settle(0.4)
	_check(_rows_of(sheet) == places, "the lines have not moved (%s, %s)" % [_rows_of(sheet), places])
	await _shot(sheet, "talk_answer")
	_check((sheet.get("_you") as Label).text == "", "it is ticked off in the list, and is not written once more beside the name")
	await _click(_row_named(sheet, "else"))
	_check(_count("line") == 2, "what has been said is ticked off and is not said twice")
	await create_timer(0.47).timeout
	sheet.first_choice().grab_focus()
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(_last("line") == ["line", "come"], "the arrow keys pass over it (%s)" % [_last("line")])
	sheet.show_talk({"who": phone["who"], "phone": true, "lines": [phone["say"][2]["answer"]], "choices": []})
	await _click(go_on)
	await _settle(0.4)
	_check(_focus() == sheet.get("_leave") and (sheet.get("_leave") as Button).text == "Hang up", "with nothing more to say there is only hanging up")
	await _esc_closes(sheet, "talk")
	# Five things to say, and the longest thing anybody says.
	var gittan: Dictionary = people["gittan"]
	sheet.show_talk({"who": "Gittan", "lines": gittan["first"], "choices": (gittan["say"] as Array).map(func(line: Dictionary) -> Dictionary: return {"id": line["id"], "text": line["you"]})})
	for i: int in 5:
		await _click(go_on) if not go_on.disabled else await process_frame
	await _settle(0.4)
	await _shot(sheet, "talk_gittan")
	_check((sheet.get("_leave") as Button).text == "Leave", "nobody hangs up on somebody in the room")
	# Three offers. One is made, he asks something back, and nobody has said the other two.
	var offers: Array = [{"id": "half", "text": "I can put a switch half way over."}, {"id": "fibre", "text": "I can put in fibre."}, {"id": "copper", "text": "I can put up a new cable."}]
	sheet.show_talk({"who": "Rolf", "lines": ["It comes and goes."], "choices": offers})
	await _click(go_on)
	await _settle(0.4)
	await _click(_row_named(sheet, "half"))
	sheet.show_talk({"who": "Rolf", "you": offers[0]["text"], "lines": ["What's the catch?"], "choices": [{"id": "none", "text": "There isn't one."}]})
	_check(_rows_of(sheet).map(func(row: Array) -> String: return str(row[0])) == ["half", "none"] and not (_row_named(sheet, "none") as Control).visible, "only what was said is ticked off (%s)" % [_rows_of(sheet)])
	await _click(go_on)
	await _shot(sheet, "talk_offers")
	await create_timer(0.47).timeout
	await _click(_row_named(sheet, "none"))
	sheet.show_talk({"who": "Rolf", "you": "There isn't one.", "lines": ["There's always one."], "choices": offers.slice(1)})
	_check(_rows_of(sheet).map(func(row: Array) -> String: return str(row[0])) == ["half", "none", "fibre", "copper"], "and the others can be said again")
	await _click(go_on)
	await _click(sheet.get("_leave"))
	await _settle(0.15)
	_check(not sheet.is_open, "Leave leaves")
	# The longest thing the player can say, that is not in the list: all of it is written.
	var longest: String = str((JSON.parse_string(FileAccess.get_file_as_string("res://data/care_talk.json")) as Dictionary)["c1"]["eva"]["copy"]["say"][0]["you"])
	sheet.show_talk({"who": "Birgitta", "you": longest, "lines": ["I see."], "choices": [offers[0]]})
	await _settle(0.1)
	await _click(go_on)
	await _settle(0.4)
	await _shot(sheet, "talk_longest")
	for wanted: Vector2i in SIZES:
		await _screen(wanted)
		var you: Label = sheet.get("_you")
		_check(you.text.contains(longest) and you.get_visible_line_count() == you.get_line_count() and you.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "all of the longest reply is there at %d" % wanted.x)
		_check(you.get_global_rect().end.y <= said.get_global_rect().position.y + 1.0, "and it ends above the answer at %d" % wanted.x)
	await _screen(SIZES[0])
	var rows: Array = _rows_of(sheet)
	sheet.show_talk({"who": "Birgitta", "lines": ["Yes."], "choices": [offers[0]]})
	await _click(go_on)
	await _settle(0.4)
	_check(_rows_of(sheet) == rows, "nothing moves when it goes")
	sheet.queue_free()


func _row_named(sheet: TalkSheet, id: String) -> Button:
	for row: Node in (sheet.get("_rows") as Node).get_children():
		if str(row.get_meta("id")) == id:
			return row as Button
	return null


func _rows_of(sheet: TalkSheet) -> Array:
	return (sheet.get("_rows") as Node).get_children().map(func(row: Node) -> Array: return [row.get_meta("id"), (row as Control).global_position])


func _sketch() -> void:
	var sheet: SketchSheet = _add(SketchSheet.new())
	var host: GameHost = _clinic_host()
	var clinic: Dictionary = {}
	sheet.show_sketch("clinic", _state(host, clinic))
	await _shot(sheet, "sketch_empty")
	_check(sheet.lines_on_it().is_empty() and sheet.words_on_it().size() == 2, "nothing looked at, nothing drawn")
	# In the order a player would look: each step puts more on the paper.
	var order: Array = ["k_rec", "k_treat", "k_card", "k_desk", "k_air", "k_guest", "k_panel", "k_switch", "k_router", "k_fibre", "k_xray"]
	for step: int in order.size():
		_look(clinic, host, order[step])
		sheet.show_sketch("clinic", _state(host, clinic))
		_check_sketch(sheet, "after %s" % order[step])
		if step in [0, 1, 4]:
			await _shot(sheet, "sketch_%d" % (step + 1))
	await _shot(sheet, "sketch_full")
	_check(not _has_word(sheet, "?"), "with everything looked at there is no question left (%s)" % [_words_of(sheet)])
	_check(sheet.lines_on_it().size() == host.get_state()["cables"].size(), "every cable is on it")
	_check(_has_word(sheet, "wireless router"), "and what the W4 is")
	# Mended by way A: the reception gets another address, and it is struck out only when somebody looks.
	host.submit(SetDhcpCommand.new("k_air", false))
	sheet.show_sketch("clinic", _state(host, clinic))
	_check(_struck(sheet).is_empty(), "nobody has looked again, so the drawing says what it said")
	for id: String in ["k_rec", "k_card"]:
		_look(clinic, host, id)
	sheet.show_sketch("clinic", _state(host, clinic))
	_check(_struck(sheet).size() == 2 and _has_word(sheet, "192.168.0.100"), "the old addresses are struck out (%s)" % [_struck(sheet)])
	_check_sketch(sheet, "struck out")
	await _shot(sheet, "sketch_struck")
	await _esc_closes(sheet, "sketch")
	await _sketch_other_ways(sheet)
	sheet.queue_free()


## Q: the router from the attic first, with the clinic's and the wireless box behind it.
func _sketch_other_ways(sheet: SketchSheet) -> void:
	var host: GameHost = _clinic_host()
	host.submit(PlaceDeviceCommand.new(Sites.bring_old_router(host._sim, "clinic")))
	host.submit(SetRouterLanCommand.new("k_r5", "192.168.5.1", "255.255.255.0"))
	for port: String in ["k_router/wan", "k_air/lan1", "k_panel/c4"]:
		host.submit(DisconnectCableCommand.new(_cable_in(host, port)))
	for ends: Array in [["k_fibre/lan", "k_r5/wan"], ["k_r5/lan1", "k_router/wan"], ["k_r5/lan2", "k_panel/c4"]]:
		_check(host.submit(ConnectCableCommand.new(ends[0], ends[1]))["ok"], "%s can be joined to %s" % ends)
	var clinic: Dictionary = {}
	for id: String in (host.get_state()["devices"] as Dictionary):
		if id.begins_with("k_") and bool(host.get_state()["devices"][id]["present"]):
			_look(clinic, host, id)
	clinic["was_ip"] = {"k_rec": ["192.168.0.100"], "k_card": ["192.168.0.101"], "k_air": ["192.168.0.1", "192.168.100.254"], "k_r5": ["192.168.0.1"], "k_router": ["192.168.1.254"], "k_guest": ["192.168.100.150"]}
	sheet.show_sketch("clinic", _state(host, clinic))
	_check_sketch(sheet, "two routers in a row")
	await _shot(sheet, "sketch_attic")
	# Any cables at all: 60 networks nobody would build.
	var luck := RandomNumberGenerator.new()
	luck.seed = 2008
	var crossed: int = 0
	for turn: int in 60:
		var odd: GameHost = _clinic_host()
		if turn % 3 == 0:
			odd.submit(PlaceDeviceCommand.new(Sites.bring_old_router(odd._sim, "clinic")))
		for cable: Dictionary in odd.get_state()["cables"]:
			if luck.randf() < 0.5 and not cable.has("wireless"):
				odd.submit(DisconnectCableCommand.new(int(cable["id"])))
		var ports: Array = []
		for id: String in odd.get_state()["devices"]:
			var device: Dictionary = odd.get_state()["devices"][id]
			if id.begins_with("k_") and bool(device["present"]):
				ports.append_array((device["ports"] as Dictionary).keys().map(func(port: String) -> String: return id + "/" + port))
		for i: int in 40:
			odd.submit(ConnectCableCommand.new(ports[luck.randi() % ports.size()], ports[luck.randi() % ports.size()]))
		var seen: Dictionary = {}
		for id: String in odd.get_state()["devices"]:
			if id.begins_with("k_") and luck.randf() < 0.8:
				_look(seen, odd, id)
				_look(seen, odd, id)
				(seen["was_ip"] as Dictionary)[id] = ["192.168.100.%d" % luck.randi_range(100, 254)]
		sheet.show_sketch("clinic", _state(odd, seen))
		crossed += _check_sketch(sheet, "odd network %d" % turn)
		if turn == 3:
			await _shot(sheet, "sketch_odd")
	print("  60 odd networks: %d lines had no room" % crossed)
	sheet.close_sheet()


func _cable_in(host: GameHost, port_id: String) -> int:
	return int(host.get_state()["devices"][port_id.get_slice("/", 0)]["ports"][port_id.get_slice("/", 1)]["cable_id"])


## What LookCommand does: the address is written down as it is, and one that has changed is kept.
func _look(clinic: Dictionary, host: GameHost, id: String) -> void:
	for key: String in ["seen_ip", "was_ip"]:
		if not clinic.has(key):
			clinic[key] = {}
	if not clinic.has("looked"):
		clinic["looked"] = []
	var device: Dictionary = host.get_state()["devices"][id]
	var ip: String = str(device["lan"]["ip"]) if device.has("lan") else str(((device["ports"] as Dictionary).values()[0] as Dictionary)["ip"])
	if not (clinic["looked"] as Array).has(id):
		(clinic["looked"] as Array).append(id)
	elif clinic["seen_ip"][id] != ip:
		clinic["was_ip"][id] = (clinic["was_ip"] as Dictionary).get(id, []) + [clinic["seen_ip"][id]]
	clinic["seen_ip"][id] = ip


## No line goes through a word, and no word through another. Returns how many lines found no way.
func _check_sketch(sheet: SketchSheet, label: String) -> int:
	var words: Array[Dictionary] = sheet.words_on_it()
	for i: int in words.size():
		_check(Rect2(Vector2.ZERO, SketchSheet.SIZE).encloses(words[i]["rect"]), "%s: '%s' is on the paper" % [label, words[i]["text"]])
		for j: int in i:
			_check(not (words[i]["rect"] as Rect2).intersects(words[j]["rect"]), "%s: '%s' is clear of '%s'" % [label, words[i]["text"], words[j]["text"]])
	for cable: Dictionary in sheet.lines_on_it():
		var points: PackedVector2Array = Pen.shaky(cable["points"], int(cable["seed"]), 0.8)
		for word: Dictionary in words:
			for i: int in points.size() - 1:
				# The number of a socket stands inside it, and the line ends at its edge.
				if _goes_through(points[i], points[i + 1], word["rect"]):
					_check(false, "%s: a cable goes through '%s'" % [label, word["text"]])
					break
	_checks += 1
	if not label.begins_with("odd"):
		_check(int(sheet.get("_no_room")) == 0, "%s: there is room for every cable" % label)
	return int(sheet.get("_no_room"))


func _goes_through(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	for i: int in 9:
		if rect.has_point(a.lerp(b, float(i) / 8.0)):
			return true
	return false


func _words_of(sheet: SketchSheet) -> Array:
	return sheet.words_on_it().map(func(word: Dictionary) -> String: return str(word["text"]))


func _has_word(sheet: SketchSheet, text: String) -> bool:
	return _words_of(sheet).has(text)


func _struck(sheet: SketchSheet) -> Array:
	return sheet.words_on_it().filter(func(word: Dictionary) -> bool: return bool(word["struck"])).map(func(word: Dictionary) -> String: return str(word["text"]))


func _offer() -> void:
	var sheet: OfferSheet = _add(OfferSheet.new())
	_listen(sheet.send_requested, "send", 2)
	_listen(sheet.sketch_requested, "sketch", 0)
	var state: Dictionary = _state(_clinic_host(), {"state": "asked"})
	state["devices"]["router5"] = {"model": "r5"}
	sheet.show_offer(state)
	await _shot(sheet, "offer_empty")
	var send: Button = sheet.get("_send")
	await _click(send)
	_check(_count("send") == 0, "nothing goes to Eva before both are chosen")
	await _shot(sheet, "offer_missing")
	var things: Dictionary = sheet.get("_things")
	var pays: Dictionary = sheet.get("_pays")
	_check((things["r5"] as Button).disabled, "a router that is in use is not lent out")
	state["devices"]["router5"]["model"] = "r8"
	state["firm"]["name"] = "Wahlström & Wennergren AB"
	sheet.show_offer(state)
	things = sheet.get("_things")
	pays = sheet.get("_pays")
	send = sheet.get("_send")
	await _settle()
	var at: Vector2 = send.global_position
	await _click(pays["month"])
	await _click(pays["visit"])
	for key: String in ["r5", "nothing", "r8_s24v"]:
		await _click(things[key])
		_check(sheet.get("_bring") == key, "%s is chosen" % key)
	_check((sheet.get("_left") as Label).text.contains(Paper.kr(4800 - 1495 - 1295)), "what is left is counted (%s)" % (sheet.get("_left") as Label).text)
	_check(send.global_position == at, "the button has not moved")
	await _shot(sheet, "offer_filled")
	await _click(sheet.get("_drawing"))
	await _click(sheet.get("_drawing"), true)
	_check(_count("sketch") == 1, "the drawing can be taken out")
	await _click(send)
	await _click(send, true)
	_check(_count("send") == 1 and _last("send") == ["send", "visit", ["r8", "s24v"]], "it is sent once, as chosen (%s)" % [_last("send")])
	for field: String in ["contract", "brings", ""]:
		sheet.show_result({"ok": false, "text": "The old R5 is in use, so we cannot bring it.", "field": field})
		await _settle(0.05)
		_check(send.global_position == at, "an answer about '%s' moves nothing" % field)
	await _shot(sheet, "offer_refused")
	await _key(KEY_ESCAPE)
	await _settle()
	sheet.show_offer(state)
	_check(sheet.get("_contract") == "visit" and sheet.get("_bring") == "r8_s24v", "what was chosen is still there after Esc")
	state["firm"]["clinic"].merge({"state": "agreed", "contract": "visit", "brings": ["r8", "s24v"], "mails": [{"id": "eva_yes_visit", "day": 103, "at": 900, "values": {}, "reply": ""}]}, true)
	sheet.show_offer(state)
	await _shot(sheet, "offer_sent")
	_check(not (sheet.get("_send") as Button).visible and (sheet.get("_pen") as Label).text.begins_with("Sent "), "a copy cannot be sent again")
	await _click((sheet.get("_pays") as Dictionary)["month"])
	_check(sheet.get("_contract") == "visit", "nor changed")
	await _esc_closes(sheet, "offer")
	sheet.queue_free()


func _notebook() -> void:
	var sheet: NotebookSheet = _add(NotebookSheet.new())
	var state: Dictionary = _state(_clinic_host(), {"called_day": 99})
	sheet.show_notebook(state)
	await _shot(sheet, "notebook_morning")
	_check(sheet.text_on_it().contains("06.45 The card machine says NO CONTACT."), "the morning is there")
	_check((sheet.get("_older") as Button).disabled and (sheet.get("_newer") as Button).disabled, "there is one spread, and nothing to leaf to")
	var log: Array = [["visit", 100, 1100, ""], ["cut", 100, 1121, "journal"], ["mended", 100, 1170, ""], ["visit", 107, 1085, ""], ["pause", 107, 1092, ""],
			["cut", 107, 1093, "guest_out"], ["pause_over", 107, 1160, ""], ["tick_apart", 107, 1171, ""], ["visit", 121, 1088, ""], ["meter_over", 121, 1111, ""]]
	state["firm"]["clinic"].merge({"meter": "mended", "meter_day": 121, "notebook": log.map(func(row: Array) -> Dictionary:
		return {"key": row[0], "day": row[1], "minutes": row[2], "thing": row[3]})}, true)
	sheet.show_notebook(state)
	await _shot(sheet, "notebook_later")
	_check(sheet.text_on_it().contains("Everything works again.") or (sheet.get("_pages") as Array).size() > 2, "it opens where she wrote last")
	# The longest name a firm can have, and as much as she could ever write.
	state["firm"]["name"] = "Wahlström & Wennergren AB"
	for i: int in 14:
		(state["firm"]["clinic"]["notebook"] as Array).append({"key": ["visit", "pause", "pause_over", "cut"][i % 4], "day": 121 + int(i / 4.0) * 7, "minutes": 1100 + i, "thing": "card_out"})
	sheet.show_notebook(state)
	await _shot(sheet, "notebook_full")
	var last: String = sheet.text_on_it()
	await _click(sheet.get("_older"))
	_check(sheet.text_on_it() != last, "one can leaf back")
	await _shot(sheet, "notebook_back")
	for i: int in 5:
		if not (sheet.get("_older") as Button).disabled:
			await _click(sheet.get("_older"), true)
	_check(sheet.text_on_it().contains("06.10") and _focus() == sheet.get("_newer"), "to the first page, and then the keyboard is at the other arrow")
	for i: int in 5:
		await _key(KEY_ENTER)
	_check(sheet.text_on_it() == last, "and forward again with Enter")
	_check(not sheet.text_on_it().contains("{"), "nothing is left to fill in")
	await _esc_closes(sheet, "notebook")
	sheet.queue_free()


func _card() -> void:
	var sheet: CardMachineSheet = _add(CardMachineSheet.new())
	var host: GameHost = _clinic_host()
	_listen(sheet.address_requested, "address", 3)
	_listen(sheet.auto_requested, "auto", 0)
	sheet.address_requested.connect(func(ip: String, mask: String, gateway: String) -> void:
		var reply: Dictionary = host.submit(SetCardMachineCommand.new(false, ip, mask, gateway))
		sheet.show_machine(host.get_state()["devices"]["k_card"], false)
		sheet.show_result(reply))
	sheet.auto_requested.connect(func() -> void:
		var reply: Dictionary = host.submit(SetCardMachineCommand.new(true))
		sheet.show_machine(host.get_state()["devices"]["k_card"], false)
		sheet.show_result(reply))
	sheet.show_machine(host.get_state()["devices"]["k_card"], false)
	await _shot(sheet, "card_home")
	var keys: Dictionary = sheet.get("_keys")
	_check(sheet.lines()[1] == "NO CONTACT", "it says what Birgitta said")
	await _click(keys["5"])
	await _click(keys["clear"])
	await _click(keys["ok"])
	_check(sheet.lines()[1] == "NO CONTACT", "other keys do nothing here")
	await _click(keys["menu"])
	_check(sheet.lines()[1] == "192.168.0.101", "the menu has the address it got")
	await _shot(sheet, "card_menu")
	await _click(keys["2"])
	for key: String in ["1", "9", "2", ".", "9", "clear", "1"]:
		await _click(keys[key])
	_check(sheet.lines()[1].begins_with("192.1"), "the keys write, and CLEAR takes one away (%s)" % sheet.lines()[1])
	await _type("68.1.300")
	await _shot(sheet, "card_typing")
	await _type("1111")
	_check((sheet.get("_typed") as Dictionary)["ip"].length() == 15, "there is room for one address")
	await _key(KEY_BACKSPACE)
	await _key(KEY_BACKSPACE)
	await _key(KEY_ENTER)
	await _type("255.255.255.0")
	await _key(KEY_ENTER)
	await _type("192.168.1.1")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _settle(0.6)
	_check(_count("address") == 1, "it is saved once")
	_check(sheet.get("_page") == "ip" and sheet.lines()[1].begins_with("192.168.1.300"), "a no takes one to the wrong line, with what was typed")
	await _shot(sheet, "card_refused")
	await _key(KEY_BACKSPACE)
	await _key(KEY_BACKSPACE)
	await _key(KEY_ENTER)
	await _click(keys["ok"])
	await create_timer(0.47).timeout
	await _click(keys["ok"])
	_check(sheet.lines()[0] == "SAVED" and sheet.lines()[1] == "192.168.1.3", "the right one is saved (%s)" % [sheet.lines()])
	await _shot(sheet, "card_saved")
	await _click(keys["ok"])
	await _click(keys["menu"])
	_check(sheet.lines()[0] == "ADDRESS: TYPED IN", "the menu says it was typed in")
	await _click(keys["1"])
	await _click(keys["1"], true)
	_check(_count("auto") == 1 and host.get_state()["devices"]["k_card"]["auto"], "and back to automatic")
	await _click(keys["menu"])
	await _click(keys["2"])
	await _click(keys["stop"])
	await _click(keys["stop"])
	_check(sheet.get("_page") == "home", "STOP goes back a step at a time")
	sheet.show_machine(host.get_state()["devices"]["k_card"], true)
	_check(sheet.lines()[1] == "INSERT CARD", "with contact it waits for a card")
	for line: String in sheet.lines():
		_check(line.length() <= CardMachineSheet.COLUMNS, "'%s' has room on the display" % line)
	await _key(KEY_TAB)
	await _esc_closes(sheet, "card machine")
	sheet.queue_free()


func _sign() -> void:
	var sheet: SignSheet = _add(SignSheet.new())
	_listen(sheet.sign_requested, "sign", 1)
	var state: Dictionary = _state(_clinic_host(), {}, {"state": "reaches"})
	sheet.show_sign(state)
	await _shot(sheet, "sign_empty")
	var boxes: LineEdit = sheet.get("_boxes")
	var give: Button = sheet.get("_give")
	var said: Label = sheet.get("_said")
	_check(_focus() == boxes, "one can write at once")
	await _click(give)
	_check(_last("sign") == ["sign", ""], "the host is asked, also about nothing")
	sheet.show_result({"ok": false, "text": "Write a line first. Only the firm's name on a window does not tell anybody what goes on behind it.", "field": "text"})
	await _shot(sheet, "sign_refused")
	_check(_focus() == boxes, "and the pen is back at the boxes")
	await _type("Datorer @ nät")
	await _settle(0.05)
	_check(boxes.text == "Datorer  nät", "a sign she does not paint is left out (%s)" % boxes.text)
	boxes.clear()
	await _type("a@")
	await _settle(0.05)
	_check(said.text.contains("@"), "and it says which (%s)" % said.text)
	boxes.clear()
	await _type("Datorer, nät & servrar: 9-17")
	await _type("x")
	await _settle(0.05)
	_check(boxes.text == "Datorer, nät & servrar: 9-17" and said.text.contains("28"), "28 letters and no more (%s)" % boxes.text)
	state["firm"]["name"] = "Wahlström & Wennergren AB"
	sheet.show_sign(state)
	await _shot(sheet, "sign_long")
	await _click(give)
	await _click(give, true)
	_check(_count("sign") == 2 and _last("sign") == ["sign", "Datorer, nät & servrar: 9-17"], "it is left once")
	sheet.show_result({"ok": true, "text": "", "field": ""})
	_check(said.text.contains("left out"), "and what there was no room for is not passed over (%s)" % said.text)
	await _shot(sheet, "sign_given")
	await _key(KEY_ESCAPE)
	await _settle()
	state["firm"]["office"].merge({"sign": "Datorer, nät & servrar: 9-17", "sign_day": 130}, true)
	sheet.show_sign(state)
	_check(boxes.text == "Datorer, nät & servrar: 9-17" and said.text.contains("tomorrow"), "it can be changed until it is painted")
	await _esc_closes(sheet, "sign")
	sheet.queue_free()


## What Jocke is told on the phone: only the rules, and only what can be said about them.
func _tell() -> void:
	var sheet: TellRuleSheet = _add(TellRuleSheet.new())
	_listen(sheet.rule_add_requested, "add", 1)
	_listen(sheet.rule_change_requested, "change", 2)
	var host: GameHost = _clinic_host()
	var state: Dictionary = _state(host)
	var router: Dictionary = (state["devices"]["router5"] as Dictionary).duplicate(true)
	router["rules"] = []
	sheet.show_rules(router, state["firm"])
	await _shot(sheet, "tell_first")
	var form: Dictionary = sheet.get("_rule")
	var go: Button = sheet.get("_rule_go")
	_check(not (sheet.get("_tabs") as Control).visible and go.text == "Tell Jocke", "there is only the page with the rules")
	await _click(go)
	_check(_heard.is_empty() and (sheet.get("_rule_problem") as Label).text != "", "without a port nothing is said to him")
	await _click(form["from"]["edit"])
	await _type("203.0.113.72")
	await _click(form["port"]["edit"])
	await _type("443")
	await _click(form["to_ip"]["edit"])
	await _type("192.168.10.50")
	await _click(go)
	_check(_count("add") == 1 and str(_last("add")[1]["from"]) == "203.0.113.72" and int(_last("add")[1]["port"]) == 443, "he is told it once (%s)" % [_heard])
	sheet.show_result({"ok": false, "text": "Nothing on that network has the address 192.168.10.50.", "field": "to_ip"})
	await _shot(sheet, "tell_refused")
	router["rules"] = [{"id": 1, "action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": 22, "to_ip": "192.168.10.60", "to_port": 0},
			{"id": 2, "action": "allow", "from": "203.0.113.72", "outside": 1, "proto": "tcp", "port": 444, "to_ip": "192.168.10.50", "to_port": 0}]
	sheet.show_rules(router, state["firm"], 2)
	await _shot(sheet, "tell_rules")
	for name_of: String in ["Up", "Down", "Copy", "Remove"]:
		_check(not sheet.row_button(2, name_of).visible, "%s is done at the router" % name_of)
	await _click(sheet.row_button(2, "Edit"))
	await _settle(0.1)
	await _click(form["port"]["edit"])
	await _key(KEY_END)
	await _key(KEY_BACKSPACE)
	await _type("3")
	await _click(go)
	_check(_count("change") == 1 and int(_last("change")[1]) == 2 and int(_last("change")[2]["port"]) == 443, "a rule can be said again (%s)" % [_last("change")])
	await _key(KEY_ESCAPE)
	await _esc_closes(sheet, "tell")
	sheet.queue_free()


func _router() -> void:
	var sheet: Router5Sheet = _add(Router5Sheet.new())
	var host: GameHost = _clinic_host()
	_listen(sheet.save_requested, "save", 0)
	sheet.save_requested.connect(func() -> void:
		var reply: Dictionary = host.submit(SaveSettingsCommand.new("k_air"))
		sheet.show_router(host.get_state()["devices"]["k_air"], host.get_state()["firm"])
		sheet.show_result(reply))
	sheet.set_features({"dhcp": true, "outside": false})
	var show: Callable = func() -> void: sheet.show_router(host.get_state()["devices"]["k_air"], host.get_state()["firm"])
	show.call()
	var save: Button = sheet.get("_save")
	await _shot(sheet, "w4_start")
	_check((sheet.get("_start_line") as Label).text.contains("06:31") and (sheet.get("_start_line") as Label).text.contains("192.168.0.100 to 192.168.0.150"), "since when, and what it hands out (%s)" % (sheet.get("_start_line") as Label).text)
	_check(save.disabled and save.tooltip_text != "", "with nothing to save the button says so")
	# The first page says that it is the wireless, and which one. A router without says nothing of the kind.
	var words: Array = sheet.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text)
	_check(words.has("Tallnet W4, wireless router") and (sheet.get("_start_line") as Label).text.contains("Wireless network for the waiting room: tallnet."), "the W4 says it is the wireless")
	host.submit(SetRouterLanCommand.new("k_air", "192.168.0.2", "255.255.255.0"))
	show.call()
	await _shot(sheet, "w4_moved")
	host.submit(SetRouterLanCommand.new("k_air", "192.168.0.1", "255.255.255.0"))
	host.submit(SetDhcpCommand.new("k_air", false))
	show.call()
	await _shot(sheet, "w4_unsaved")
	_check(not save.disabled and (sheet.get("_start_settings") as Label).text.contains("not saved"), "a change is not saved by itself")
	var at: Vector2 = save.global_position
	(sheet.get("_tabs") as TabBar).current_tab = 1
	await _settle()
	_check(save.is_visible_in_tree(), "Save is there on every page")
	(sheet.get("_tabs") as TabBar).current_tab = 0
	await _settle()
	_check(save.global_position == at, "and does not move (%s, %s)" % [save.global_position, at])
	await _click(save)
	await _click(save, true)
	_check(_count("save") == 1 and save.disabled, "it is saved once")
	await _shot(sheet, "w4_saved")
	# The routers in the garage and in the cupboard keep everything by themselves.
	sheet.show_router(host.get_state()["devices"]["k_router"], host.get_state()["firm"])
	_check(not (sheet.get("_start") as Control).visible, "a router that does not forget has no such strip")
	await _esc_closes(sheet, "router")
	sheet.queue_free()


func _pc() -> void:
	var host: GameHost = _clinic_host()
	var view := SubViewport.new()
	view.size = Vector2i(1280, 1024)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var screen := PcScreen.new()
	screen.host_name = "office-pc"
	screen.position = Vector2(20, 20)
	screen.size = Vector2(1240, 984)
	view.add_child(screen)
	await _settle(0.1)
	var tell: Callable = func() -> void:
		var device: Dictionary = host.get_state()["devices"]["k_rec"]
		var port: Dictionary = device["ports"]["eth0"]
		screen.set_config(port["ip"], port["mask"], device["gateway"], port["link"], device["dns"], device["auto"])
	screen.auto_requested.connect(func() -> void:
		_heard.append(["auto"])
		var reply: Dictionary = host.submit(SetPcAutoCommand.new("k_rec"))
		tell.call()
		screen.show_apply_result(reply))
	screen.apply_requested.connect(func(ip: String, mask: String, gateway: String, dns: String) -> void:
		_heard.append(["apply"])
		var reply: Dictionary = host.submit(SetPcAddressCommand.new("k_rec", ip, mask, gateway, dns))
		tell.call()
		screen.show_apply_result(reply))
	_heard.clear()
	screen.set_features({"dns": true})
	tell.call()
	await _settle(0.1)
	var fields: Dictionary = screen.get("_fields")
	var plain: Vector2 = (fields["ip"] as Control).position
	_check(screen.get("_from_network") == null, "a PC without the choice looks as it did")
	screen.set_features({"dns": true, "mail": true, "auto": true})
	tell.call()
	await _settle(0.1)
	var before: Vector2 = (screen.get("_apply") as Control).position
	await _pc_picture(view, "pc_auto")
	_check(not (fields["ip"] as LineEdit).editable and (screen.get("_status") as Label).text.contains("192.168.0.100"), "it says what the network gave (%s)" % (screen.get("_status") as Label).text)
	await _click_in(view, screen.get("_typed_in"))
	_check((fields["ip"] as LineEdit).editable and view.gui_get_focus_owner() == fields["ip"], "Use this one opens the fields")
	(fields["ip"] as LineEdit).text = "192.168.1.300"
	await _click_in(view, screen.get("_apply"))
	_check((fields["ip"] as LineEdit).text == "192.168.1.300" and (screen.get("_marks")["ip"] as Label).text == "X", "a wrong address is marked and stays")
	_check((screen.get("_apply") as Control).position == before, "Apply has not moved")
	await _pc_picture(view, "pc_wrong")
	(fields["ip"] as LineEdit).text = "192.168.1.30"
	(fields["gateway"] as LineEdit).text = "192.168.1.1"
	await _click_in(view, screen.get("_apply"))
	_check(not host.get_state()["devices"]["k_rec"]["auto"], "it is typed in now")
	await _pc_picture(view, "pc_typed")
	await _click_in(view, screen.get("_from_network"))
	await _click_in(view, screen.get("_revert_button"))
	_check((screen.get("_typed_in") as PcScreen.Radio).on, "Revert takes the choice back too")
	await _click_in(view, screen.get("_from_network"))
	await _click_in(view, screen.get("_apply"))
	_check(_count("auto") == 1 and host.get_state()["devices"]["k_rec"]["auto"], "and from the network again")
	host.submit(SetDhcpCommand.new("k_air", false))
	host.submit(SetDhcpCommand.new("k_router", false))
	tell.call()
	await _pc_picture(view, "pc_none")
	_check((screen.get("_status") as Label).text.begins_with("Nothing on the network"), "with nobody to give one it says so (%s)" % (screen.get("_status") as Label).text)
	screen.set_attention("settings", "auto")
	_check((screen.get("_pointers")["auto"] as Control).visible, "the choice can be pointed at")
	screen.set_features({"dns": true})
	await _settle(0.1)
	_check((fields["ip"] as Control).position == plain and (fields["ip"] as LineEdit).editable, "without the choice everything is back in its place")
	await _server_window(view, screen)
	view.queue_free()


func _server_window(view: SubViewport, screen: PcScreen) -> void:
	_heard.clear()
	_listen(screen.server_connect_requested, "connect", 1)
	_listen(screen.server_connect_to_requested, "connect_to", 2)
	screen.set_features({"dns": true, "server": true})
	await _settle(0.1)
	var window: Control = screen.get("_server")
	var address: LineEdit = window.get("_address")
	var port: LineEdit = window.get("_port")
	var outside: Label = window.get("_outside_text")
	var at_home: String = outside.text
	_check(not port.visible and address.size.x == 240.0, "in the garage the window is as it was")
	screen.set_features({"dns": true, "server": true, "server_port": true})
	_check(outside.text != at_home and not outside.text.contains("own screen"), "somewhere else it does not send anybody to the server's screen (%s)" % outside.text)
	var server: Dictionary = {"power": true, "ports": {"eth0": {"ip": "192.168.1.10", "mask": "255.255.255.0"}}, "machines": [], "memory": {"total": 1024, "own": 128, "free": 896}, "disk": {"total": 73, "own": 8, "free": 65}}
	screen.show_server(server)
	screen.call("_use_window", "server")
	address.text = "203.0.113.58"
	await _pc_picture(view, "server_from_office")
	port.text = ""
	port.grab_focus()
	for letter: String in ["4", "x", "4", "3"]:
		var key := InputEventKey.new()
		key.unicode = letter.unicode_at(0)
		key.pressed = true
		view.push_input(key, true)
		await process_frame
	_check(port.text == "443", "a port is digits only (%s)" % port.text)
	await _click_in(view, window.get("_connect"))
	await _click_in(view, window.get("_connect"))
	_check(_heard == [["connect_to", "203.0.113.58", 443]], "it asks once, for the address and the port (%s)" % [_heard])
	screen.show_server_connect({"code": "BLOCKED_BY_FIREWALL", "title": "Blocked by a firewall", "text": "The router lets nothing in at port 443."})
	await _settle(0.7)
	await _pc_picture(view, "server_blocked")
	_check(address.text == "203.0.113.58" and port.text == "443" and port.editable, "after a no both stay as typed")
	await _click_in(view, window.get("_connect"))
	screen.show_server_connect({"code": "OK"})
	await _settle(0.7)
	screen.show_server(server)
	# After a break the field holds what has worked from this PC, and never the number the server has at home.
	var later: PcScreen = PcScreen.new()
	view.add_child(later)
	later.set_features({"dns": true, "server": true, "server_port": true})
	var filled: Dictionary = server.merged({"machines": [{"ip": "192.168.1.31", "mask": "255.255.255.0", "gateway": "192.168.1.1"}]}, true)
	later.show_server(filled)
	_check((later.get("_server").get("_address") as LineEdit).text == "", "nobody has been in from here, so nothing is filled in")
	later.set_features({"dns": true, "server": true, "server_port": true, "server_door": {"address": "203.0.113.58", "port": 8443}})
	later.show_server(filled)
	_check([(later.get("_server").get("_address") as LineEdit).text, (later.get("_server").get("_port") as LineEdit).text] == ["203.0.113.58", "8443"], "the way in that worked")
	later.queue_free()
	_check(window.get("connected"), "the server's own address is another one than the one outside, and that is not a loss")
	await _pc_picture(view, "server_connected")


func _click_in(view: SubViewport, control: Control) -> void:
	await create_timer(0.47).timeout
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = control.get_global_rect().get_center()
		click.global_position = click.position
		view.push_input(click, true)
	await process_frame


func _pc_picture(view: SubViewport, file: String) -> void:
	await _settle(0.1)
	if _folder != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(_folder.path_join(file + ".png"))


func _isp() -> void:
	var sheet: IspSheet = _add(IspSheet.new())
	_listen(sheet.line_requested, "line", 2)
	_listen(sheet.change_requested, "change", 1)
	var isp: Dictionary = _data("isp")
	var firm: Dictionary = _state(_clinic_host())["firm"]
	firm["fibre"] = {"state": "installed", "plan": "villa", "price": 349, "install_day": 9}
	firm["lines"] = {}
	sheet.show_offer(isp, firm)
	await _settle()
	_check(not (sheet.get("_where") as Control).visible, "with one address there is nothing to choose")
	firm["office"]["state"] = "rented"
	sheet.show_offer(isp, firm)
	await _shot(sheet, "isp_where")
	var post: Button = sheet.get("_post")
	var at: Vector2 = post.get_global_rect().end
	await _click(post)
	_check((sheet.get("_status") as Label).text .begins_with("No box is ticked."), "the plan first (%s)" % (sheet.get("_status") as Label).text)
	await _click(_with_meta(sheet.get("_boxes"), "plan", "foretag"))
	await _click(post)
	await _shot(sheet, "isp_no_address")
	_check(_heard.is_empty() and (sheet.get("_status") as Label).text == "Tick which address the line is for.", "then the address")
	await _click(_with_meta(sheet.get("_where"), "site", "office"))
	await _settle(0.1)
	_check(sheet.call("_chosen") == "foretag", "the plan is still ticked")
	_check(post.get_global_rect().end == at, "the button stays where it is (%s, %s)" % [post.get_global_rect().end, at])
	await _shot(sheet, "isp_office")
	await _click(post)
	await _click(post, true)
	_check(_heard == [["line", "foretag", "office"]], "it is ordered once, for that address (%s)" % [_heard])
	await _click(_with_meta(sheet.get("_where"), "site", "garage"))
	await _click(_with_meta(sheet.get("_boxes"), "plan", "bas"))
	await _click(post)
	_check(_last("change") == ["change", "bas"], "for the garage it is a change of plan")
	firm["lines"] = {"office": {"plan": "foretag", "state": "ordered", "day": 132, "ip": ""}}
	sheet.show_offer(isp, firm)
	await _shot(sheet, "isp_ordered")
	_check(not (sheet.get("_where") as Control).visible and (sheet.get("_line_note") as Label).text.begins_with("Storgatan 18: Företag is ordered"), "what was ordered stands in pen")
	firm["lines"]["office"]["state"] = "active"
	sheet.show_offer(isp, firm)
	_check((sheet.get("_line_note") as Label).text.contains("in use"), "and that it works")
	await _esc_closes(sheet, "leaflet")
	sheet.queue_free()


func _with_meta(box: Node, key: String, value: String) -> Control:
	for child: Node in box.get_children():
		if str(child.get_meta(key, "")) == value:
			return child as Control
	return null


func _money() -> void:
	var month: MonthSheet = _add(MonthSheet.new())
	var firm: Dictionary = _state(_clinic_host())["firm"]
	firm["months"] = [{"day": 118, "in": 8210, "out": 1095, "lines": [
		{"kind": "in", "text": "Micke Sandin, a machine of his own for May", "amount": 210},
		{"kind": "once", "text": "Kvarnbackens Tandvård, visit, invoice no. 6", "amount": 900},
		{"kind": "once", "text": "Kvarnbackens Tandvård, the waiting room, invoice no. 7", "amount": 4800},
		{"kind": "in", "text": "Kvarnbackens Tandvård, September", "amount": 1900},
		{"kind": "out", "text": "Gästrike Stadsnät, Företag at Storgatan 18 for September", "amount": -895},
		{"kind": "out", "text": "Gästrike Stadsnät, opening the line to Storgatan 18", "amount": -200},
		{"kind": "out", "text": "Gittan Lindqvist, rent for September", "amount": 0},
		{"kind": "once", "text": "Datorhallen, Tallnet S24V", "amount": -1295}]}]
	month.show_month(_data("month"), firm, false)
	await _shot(month, "month_lines")
	for label: Node in month.find_children("*", "Label", true, false):
		var cell := label as Label
		if cell.clip_text and cell.is_visible_in_tree() and cell.text != "":
			var wide: float = cell.get_theme_font("font").get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cell.get_theme_font_size("font_size")).x
			_check(wide <= cell.size.x, "'%s' is not cut off (%d of %d)" % [cell.text, int(wide), int(cell.size.x)])
	await _esc_closes(month, "month")
	month.queue_free()

	var sheet: InvoiceSheet = _add(InvoiceSheet.new())
	_listen(sheet.clinic_send_requested, "clinic", 1)
	_listen(sheet.send_requested, "send", 2)
	var words: Dictionary = _data("invoice")
	firm["current"] = ""
	firm["invoices"] = [{"id": 1, "customer": "micke", "amount": 210, "sent_day": 40, "due_day": 50, "paid_day": 52}]
	firm["clinic"].merge({"day": 100, "cut": [{"thing": "journal", "day": 100, "minutes": 1121, "for": "visit", "back": true}], "due": [{"kind": "visit", "amount": 600, "cut": 300}]}, true)
	sheet.show_invoice(words, firm)
	await _shot(sheet, "invoice_visit")
	var post: Button = sheet.get("_post")
	_check(post.visible and not (sheet.get("_note_row") as Control).visible, "it can be posted, and has no line for a note")
	await _click(post)
	await _click(post, true)
	_check(_heard == [["clinic", "visit"]], "it is posted once, to the clinic (%s)" % [_heard])
	sheet.show_result({"ok": false, "code": "TOMORROW", "text": "Send it tomorrow. Eva may have something to say first."})
	await _shot(sheet, "invoice_refused")
	firm["clinic"].merge({"invoices": [{"id": 2, "kind": "visit", "amount": 600, "cut": 300, "day": 101, "visit_day": 100, "due_day": 111, "paid_day": -1}],
			"due": [{"kind": "job", "amount": 4800, "cut": 0}]}, true)
	sheet.show_invoice(words, firm)
	await _shot(sheet, "invoice_job")
	await _click(sheet.get("_older"))
	await _shot(sheet, "invoice_copy")
	_check(not post.visible and (sheet.get("_pen") as Label).text.contains("She pays"), "the copy has when it was posted")
	await _click(sheet.get("_older"))
	_check((sheet.get("_address") as Label).text.begins_with("Micke"), "and under it lie the old ones")
	await _click(sheet.get("_newer"))
	await _click(sheet.get("_newer"))
	await _click(post)
	_check(_last("clinic") == ["clinic", "job"] and _count("send") == 0, "the job is posted from its own page")
	firm["clinic"]["due"] = [{"kind": "visit", "amount": 600, "cut": 0}, {"kind": "job", "amount": 4800, "cut": 0}]
	sheet.show_invoice(words, firm)
	var number: Callable = func() -> String: return ((sheet.get("_facts") as Control).get_child(0).get_child(1) as Label).text
	var numbers: Array[String] = [str(number.call())]
	await _click(sheet.get("_newer"))
	numbers.append(str(number.call()))
	_check(numbers == (["3", "4"] as Array[String]), "two that wait have a number each, in the order they lie (%s)" % [numbers])
	await _esc_closes(sheet, "invoice")
	sheet.queue_free()
