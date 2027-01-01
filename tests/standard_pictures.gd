extends "res://tests/screen_test.gd"
## How we do it, tried with the mouse and the keyboard: only the sheet, and a host behind it. Every control is used on the way.
##
##   godot --path . --script res://tests/standard_pictures.gd -- <folder> 1920x1080 <which>
##
## "wrong"  the lines get what one would think first, somebody goes to both homes, and it is mended with a second paper
## "hand"   the third home by hand, with cables pulled on the drawing
## "homes"  only the drawings
## "trace"  the way a connection took, on a page that is too low for it
## "day"    everything is looked up, and there is not time for it all

const StandardSheet := preload("res://ui/sheets/standard_sheet.gd")
const StandardPaper := preload("res://ui/sheets/standard_paper.gd")
const Pen := preload("res://ui/pen.gd")
const TWO := "krakvilan"
const THREE := "lindvreten"

var window_size := Vector2i(1920, 1080)
var folder: String
var h: GameHost
var sheet: StandardSheet
var number: int = 0
var passed: int = 0
var failed: int = 0
var why: Dictionary = {}
var opened: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	_run.call_deferred(args[2])


func check(what: String, ok: bool, more: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", what, "" if ok or more == "" else ": " + more])


func state() -> Dictionary:
	return h.get_state()["firm"]["standard"]


func home(id: String) -> Dictionary:
	return (state()["places"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id)[0]


func _run(which: String) -> void:
	h = GameHost.new()
	StandardRun.begin(h._sim, true)
	h._sim.after_command("reset")
	var back := ColorRect.new()
	back.color = Color("6b5138")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	sheet = StandardSheet.new()
	root.add_child(sheet)
	sheet.written.connect(func(lines: Dictionary) -> void: _heard(h.submit(MakeStandardCommand.new(lines) if int(state()["version"]) == 0 else ChangeStandardCommand.new(lines))))
	sheet.went.connect(func(place: String, by: String) -> void:
		sheet.expect(place if by == Standard.who() else "")
		_heard(h.submit(UseStandardCommand.new(place, by))))
	sheet.why_wanted.connect(func(result: Dictionary) -> void: why = result)
	sheet.thing_opened.connect(func(id: String) -> void: opened = id)
	sheet.pulled.connect(_on_pulled)
	sheet.help_wanted.connect(func() -> void: sheet.jocke_says(str(Standard.file()["desk"]["card"]["say_there" if str(state()["at"]) != "" else "say"]).format({"who": state()["called"]})))
	sheet.show_how(state())
	sheet.open_sheet()
	await wait(0.6)
	await call("_" + which)
	print("STANDARD_PICTURES %s passed=%d failed=%d" % [which, passed, failed])
	quit(1 if failed > 0 else 0)


func _heard(reply: Dictionary) -> void:
	sheet.show_how(state())
	sheet.show_result(reply)


## Only the simplest line: from the box in the window to a free hole in the router. standard_play.gd does the rest in the game.
func _on_pulled(from: String, to: String) -> void:
	h.submit(DisconnectCableCommand.new(h._sim.port_at(from).cable_id))
	_heard(h.submit(ConnectCableCommand.new(from, to)))


func _wrong() -> void:
	check("nothing can be written out before every line has been decided", (sheet.buttons["write"] as Button).disabled)
	await snap("empty")
	for i: int in (state()["lines"] as Array).size():
		var line: Dictionary = state()["lines"][i]
		check("line %d ends before the margin" % (i + 1), 102.0 + Pen.width_of(str(line["before"]) + str(line["value"]) + str(line["after"]), 36, "pen") < StandardPaper.MARGIN_AT - 6.0)
		if line.has("fact"):
			for how: String in Standard.CHOICES:
				check("%s of line %d leaves room for what is written under it" % [how, i + 1], StandardPaper._in_print(str(line[how]), StandardPaper.MARGIN_AT - StandardPaper.LEFT - 16.0).size() == 1, str(line[how]))
	# A click on a line only opens it. Then one of the three is clicked, or chosen with the keyboard.
	for one: Array in [[0, "look"], [1, "same"], [2, "same"], [3, "same"]]:
		await mouse(sheet.paper.get_global_transform() * (sheet.paper.row_rect(one[0]).position + Vector2(300, 30)))
		check("a click on line %d changes nothing" % (int(one[0]) + 1), sheet.paper.choices().size() == int(one[0]))
		await mouse(sheet.paper.get_global_transform() * sheet.paper.choice_rect(one[0], one[1]).get_center())
	check("four lines are chosen with the mouse", sheet.paper.choices() == {"outside": "look", "inside": "same", "visitors": "same", "apart": "same"}, str(sheet.paper.choices()))
	sheet.paper.grab_focus()
	for key: Key in [KEY_DOWN, KEY_RIGHT]:
		await type(key)
	check("an arrow only points", not sheet.paper.choices().has("alarm"), str(sheet.paper.choices()))
	for key: Key in [KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER]:
		await type(key)
	check("and Enter chooses", sheet.paper.choices().get("alarm", "") == "same" and sheet.paper.choices().get("lift", "") == "same", str(sheet.paper.choices()))
	await wait(0.5)
	await snap("paper")
	await press("write")
	check("it is the first paper", int(state()["version"]) == 1)
	check("and it is not written twice, but sent", not sheet.buttons.has("write") and sheet.buttons.has("send:" + TWO) and sheet.buttons.has("send:" + THREE))
	check("which is said", sheet.strip.shown_text().contains("Send Malin"), sheet.strip.shown_text())
	await snap("written")
	await tab(TWO)
	await click("hb_alarm")
	await snap("before")
	check("the alarm box can be asked about", sheet.strip.shown_text().contains("192.168.10.60"), sheet.strip.shown_text())
	await press("send")
	await wait(1.2)
	await snap("telling")
	check("while it is told the list is not there yet", not sheet.buttons.has("why:alarm"))
	await settle()
	await snap("told_two")
	check("the alarm box is not reached", home(TWO)["faults"] == 1, str(home(TWO)["checks"]))
	await press("why:alarm")
	check("Why shows where it ended", str(why["forward"][-1]["device"]) == "hb_print", str(why.get("plain", "")))
	await tab(THREE)
	await press("send")
	await settle()
	await snap("told_three")
	check("the third home has more against it", int(home(THREE)["faults"]) >= 3)
	check("it is not sent twice with the same paper", (sheet.buttons["send"] as Button).disabled)
	await tab("paper")
	await snap("list")
	await choose([[1, "look"], [2, "look"], [4, "look"], [5, "leave"]])
	await wait(0.4)
	await press("write")
	check("the second paper", int(state()["version"]) == 2)
	await snap("second")
	for site: String in [TWO, THREE]:
		await tab(site)
		await press("send")
		await settle()
		check(site + " works", bool(home(site)["works"]), str(home(site)["tells"]))
	await snap("works_three")
	await tab("paper")
	await snap("over")
	check("and that is all of it", bool(state()["over"]))


## The three drawings, as they are before anybody has been there and when everything works. Every cable is to be followed with the eyes.
func _homes() -> void:
	for site: String in [TWO, THREE]:
		await tab(site)
		is_on_paper(site)
		await snap("before_" + site)
	h.submit(MakeStandardCommand.new({"outside": "look", "inside": "look", "visitors": "look", "apart": "same", "alarm": "look", "lift": "leave"}))
	for site: String in [TWO, THREE]:
		h.submit(UseStandardCommand.new(site, Standard.who()))
	sheet.show_how(state())
	for site: String in Standard.order():
		await tab(site)
		is_on_paper(site)
		await snap("after_" + site)
	for site: String in [TWO, THREE]:
		await mouse((sheet.tabs[site] as Control).get_global_rect().get_center())
		check("%s has been seen, and nobody draws it once more" % site, sheet.shown == site and not sheet.drawing.is_busy())


## A name beside its thing is not broken, and no cable goes round the outside of the house.
func is_on_paper(site: String) -> void:
	var layout: CallLayout = sheet.drawing.layout
	var walls := Rect2()
	for room: String in layout.rooms:
		walls = layout.rooms[room] if walls.size == Vector2.ZERO else walls.merge(layout.rooms[room])
	for id: String in layout.things.keys().filter(func(one: String) -> bool: return not layout._is_over(layout.things[one])):
		check("the name of %s is on one line" % id, layout._name_lines(layout.things[id]).size() == 1, str(layout._name_lines(layout.things[id])))
	for key: String in layout._ways:
		check("the cable %s stays inside of %s" % [key, site], Array(layout._ways[key] as PackedVector2Array).all(func(at: Vector2) -> bool: return walls.grow(1.0).has_point(at)), str(layout._ways[key]))


## A long way that stopped far down: the list is turned to where it stopped, and still begins with a whole line.
func _trace() -> void:
	h.submit(MakeStandardCommand.new({"outside": "look", "inside": "same", "visitors": "same", "apart": "same", "alarm": "same", "lift": "same"}))
	h.submit(UseStandardCommand.new(TWO, Standard.who()))
	var failed_one: Dictionary = (home(TWO)["checks"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"]))[0]
	var trace: Sheet = (load("res://ui/sheets/trace_sheet.gd") as GDScript).new()
	root.add_child(trace)
	var list: ScrollContainer = trace.get("_scroll")
	for high: float in [0.0, 150.0, 190.0, 230.0]:
		trace.call("show_result", failed_one["result"], false)
		if high > 0.0:
			# As on a screen where there is no room for the whole way.
			await wait(0.5)
			list.custom_minimum_size.y = high
			list.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			list.scroll_vertical = 0
			trace.call("_show_where_it_stopped")
		await wait(0.8)
		var tops: Array = (trace.get("_hops") as Control).get_children().map(func(one: Node) -> int: return int((one as Control).position.y))
		var stopped: Control = trace.get("_stopped_at")
		check("with %d high it begins with a whole line" % int(high), tops.has(list.scroll_vertical), "%d of %s" % [list.scroll_vertical, tops])
		check("and shows where it stopped", stopped.position.y >= list.scroll_vertical and stopped.position.y + stopped.size.y <= list.scroll_vertical + list.size.y + 1.0, "%s in %s" % [stopped.get_rect(), list.size])
		await snap("trace_%d" % int(high))


## Everything is looked up: she has to go home before she is done, and goes there again for the rest.
func _day() -> void:
	check("what it is about and what to do are read at once", sheet.strip.shown_text().contains("care home") and sheet.strip.shown_text().contains("Click a line") and not sheet.strip.has_more(), sheet.strip.shown_text())
	await snap("first")
	await tab(THREE)
	await snap("door")
	await tab("paper")
	await choose([[0, "look"], [1, "look"], [2, "look"], [3, "look"], [4, "look"], [5, "look"]])
	await wait(0.4)
	await snap("too_long")
	await press("write")
	await press("send:" + THREE)
	check("the drawing of the home comes up by itself", sheet.shown == THREE)
	await settle()
	await snap("time_is_out")
	check("two lines are left", home(THREE)["left"] == ["alarm", "lift"])
	check("it is written, and it says by whom", sheet.strip.whose == "malin" and str(sheet.strip.get("_name")).contains("Malin's handwriting"), str(sheet.strip.get("_name")))
	check("she says how far she got", sheet.strip.shown_text().contains("line 4"), sheet.strip.shown_text())
	check("what is left is no fault, and nobody asks why", not sheet.buttons.has("why:alarm"))
	await tab("paper")
	await snap("compared")
	await tab(THREE)
	check("it is told once", not sheet.strip.shown_text().contains("closed the door"), sheet.strip.shown_text())
	await press("again")
	await settle()
	check("and can be read again", sheet.strip.shown_text().contains("line 4"), sheet.strip.shown_text())
	await press("go")
	await settle()
	check("whoever stands there can ask why, also about what there was no time for", sheet.buttons.has("why:alarm"), str(sheet.buttons.keys()))
	await snap("there_asks")
	await press("back")
	await settle()
	check("and in our office it is only still to be done", not sheet.buttons.has("why:alarm"), str(sheet.buttons.keys()))
	await press("send")
	await settle()
	check("the same paper does the rest", bool(home(THREE)["works"]))
	await snap("the_rest")


func _hand() -> void:
	await tab(THREE)
	check("nobody can be sent without a paper", (sheet.buttons["send"] as Button).disabled)
	await press("go")
	check("the player is there", str(state()["at"]) == THREE)
	await snap("there")
	await every_word(THREE)
	await tab(TWO)
	check("the other papers are along", sheet.shown == TWO)
	await click("hb_box")
	check("and can only be read", opened == "" and not sheet.buttons.has("go") and sheet.strip.shown_text().contains("Tallnet R8"), sheet.strip.shown_text())
	await snap("read_there")
	await tab("paper")
	await mouse(sheet.paper.get_global_transform() * (sheet.paper.row_rect(1).position + Vector2(300, 30)))
	await mouse(sheet.paper.get_global_transform() * sheet.paper.choice_rect(1, "same").get_center())
	check("so can the paper", sheet.shown == "paper" and sheet.paper.choices().is_empty() and not sheet.buttons.has("write"))
	await snap("paper_there")
	await tab(THREE)
	await type(KEY_F1)
	await settle()
	check("Jocke is asked with F1", str(sheet.strip.get("_speaker")) == "Jocke" and sheet.strip.shown_text().contains("Why?") and sheet.strip.foot_text().contains("Drag"), sheet.strip.shown_text())
	await snap("jocke")
	await click_port("hc_switch/6")
	check("a cable in a port says where it goes", sheet.strip.shown_text().contains("visitors' box"), sheet.strip.shown_text())
	await snap("port")
	await click("hc_box")
	check("the router opens", opened == "hc_box")
	opened = ""
	await click("hc_switch")
	check("the old switch has no page, and says so", opened == "" and sheet.strip.shown_text().contains("no settings"), sheet.strip.shown_text())
	var from: Vector2 = sheet.drawing.get_global_transform() * (sheet.drawing.spot("hc_air/lan1")["rect"] as Rect2).get_center()
	var to: Vector2 = sheet.drawing.get_global_transform() * (sheet.drawing.spot("hc_box/lan2")["rect"] as Rect2).get_center()
	await drag(from, to)
	check("the cable is moved", h._sim.peer_of("hc_air/lan1") == "hc_box/lan2", h._sim.peer_of("hc_air/lan1"))
	await settle()
	is_on_paper(THREE)
	await snap("moved")
	for command: NetCommand in [SetInternetCommand.new("hc_box", "auto"), SetRouterLanCommand.new("hc_box", "192.168.10.1", "255.255.255.0"), SetDhcpCommand.new("hc_box", true, "192.168.10.110", "192.168.10.200"),
			SetRouterNetCommand.new("hc_box", 0, {"name": "Visitors", "ip": "192.168.30.1", "mask": "255.255.255.0", "port": "lan2", "tag": 0, "dhcp": {"on": true, "first": "192.168.30.100", "last": "192.168.30.200"}}),
			SetReachCommand.new("hc_box", 2, 1, false), SetReachCommand.new("hc_box", 1, 2, false),
			AddRuleCommand.new("hc_box", {"action": "allow", "from": "192.0.2.171", "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.50"})]:
		_heard(h.submit(command))
	await settle()
	await snap("by_hand")
	await press("back")
	check("home again, and it works", str(state()["at"]) == "" and bool(home(THREE)["works"]))
	await snap("home")


# ---------------------------------------------------------------------------

## A line is opened, and one of its three is clicked.
func choose(all: Array) -> void:
	for one: Array in all:
		await mouse(sheet.paper.get_global_transform() * (sheet.paper.row_rect(one[0]).position + Vector2(300, 30)))
		await mouse(sheet.paper.get_global_transform() * sheet.paper.choice_rect(one[0], one[1]).get_center())


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func settle() -> void:
	while sheet.strip.has_more() or sheet.drawing.is_busy():
		sheet.strip.go_further()
		sheet.drawing.hurry()
		await process_frame
	await wait(0.2)


func snap(what: String) -> void:
	await process_frame
	await process_frame
	number += 1
	root.get_texture().get_image().save_png(folder.path_join("%02d_%s.png" % [number, what]))
	if sheet != null:
		check("what stands under the paper keeps clear of its edge in %s" % what, under_it() >= 10.0, "%.0f left" % under_it())


## What is free under the last line on the strip.
func under_it() -> float:
	var print_on_it: RichTextLabel = sheet.strip.get("_shown")
	var foot: Label = sheet.strip.get("_foot")
	return sheet.strip.size.y - maxf(print_on_it.position.y + print_on_it.get_content_height(), foot.position.y + foot.size.y if foot.text != "" else 0.0)


## Everything that can be clicked at a home: it is read at once, with the line about cables under it.
func every_word(site: String) -> void:
	for thing: Dictionary in home(site)["drawing"]["things"]:
		for spot: String in [str(thing["id"])] + (thing["ends"] as Array).map(func(end: Dictionary) -> String: return str(end["id"])):
			sheet.drawing.clicked.emit(spot)
			await process_frame
			var foot: Label = sheet.strip.get("_foot")
			check("%s is said in one go, and clear of the edge" % spot, not sheet.strip.has_more() and under_it() >= 10.0 and foot.position.x + foot.size.x < sheet.strip.size.x - 20.0, "%.0f left, %s" % [under_it(), sheet.strip.shown_text()])
	opened = ""


func click_port(spot: String) -> void:
	await mouse(sheet.drawing.get_global_transform() * (sheet.drawing.spot(spot)["rect"] as Rect2).get_center())
	await wait(0.2)


func tab(id: String) -> void:
	await mouse((sheet.tabs[id] as Control).get_global_rect().get_center())
	await settle()


func click(spot: String) -> void:
	await mouse(sheet.drawing.get_global_transform() * ((sheet.drawing.spot(spot)["rect"] as Rect2).position + Vector2(26, 9)))
	await wait(0.2)


func press(key: String) -> void:
	if not sheet.buttons.has(key):
		check("there is a button for " + key, false, str(sheet.buttons.keys()))
		return
	await mouse((sheet.buttons[key] as Control).get_global_rect().get_center())
	await wait(0.1)


func type(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _move(at: Vector2, held: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0 as MouseButtonMask
	Input.parse_input_event(motion)
	await process_frame


func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await process_frame


func mouse(where: Vector2) -> void:
	var at: Vector2 = root.get_final_transform() * where
	await _move(at)
	await _button(at, true)
	await _button(at, false)
	await process_frame


func drag(from: Vector2, to: Vector2) -> void:
	var a: Vector2 = root.get_final_transform() * from
	var b: Vector2 = root.get_final_transform() * to
	await _move(a)
	await _button(a, true)
	for i: int in 8:
		await _move(a.lerp(b, float(i + 1) / 8.0), true)
	await _button(b, false)
	await process_frame
