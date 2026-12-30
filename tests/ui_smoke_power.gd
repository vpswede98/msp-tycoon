extends "res://tests/screen_test.gd"
## Smoke test for the power strip's sheet on the night of the power cut: fake state, every
## control used with the mouse and the keyboard, all four situations, few and many things.
##
##   godot --path . --script res://tests/ui_smoke_power.gd [-- <folder for pictures>]
##
## Prints UI_POWER_OK and exits 0, or lists what failed and exits 1. With a folder it also
## saves pictures at 1920x1080, 3440x1440 and 1920x1200.

const Power := preload("res://ui/sheets/power_sheet.gd")
const Icon := preload("res://ui/marker_icon.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(1920, 1200)]
const CLICK_GAP := 0.5
const CAPACITY := 1000

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _folder: String = ""
var _view: SubViewport
var _wall: ColorRect
var _holder: Control
var _words: Dictionary
var _asked: Array = []
var _sheet: Control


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
	await process_frame


func _gap() -> void:
	await create_timer(CLICK_GAP).timeout


## The canvas the project makes of a screen of this size: 1080 high or 1920 wide at least.
func _screen(wanted: Vector2i) -> Vector2:
	var scale: float = minf(float(wanted.x) / 1920.0, float(wanted.y) / 1080.0)
	return Vector2(wanted) / scale


func _set_screen(wanted: Vector2i) -> void:
	var canvas: Vector2 = _screen(wanted)
	_view.size = wanted
	_view.size_2d_override = Vector2i(canvas)
	_wall.size = canvas
	_holder.size = canvas
	await _frames(4)


## Look at it on every screen: everything inside the paper, the paper inside the screen.
func _look(file: String) -> void:
	await _settle()
	for wanted: Vector2i in SIZES:
		await _set_screen(wanted)
		_check_fits("%s at %dx%d" % [file, wanted.x, wanted.y], _screen(wanted))
		if _folder != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			_view.get_texture().get_image().save_png(_folder.path_join("%s_%dx%d.png" % [file, wanted.x, wanted.y]))
	await _set_screen(SIZES[0])


func _check_fits(label: String, screen: Vector2) -> void:
	var back := _sheet.get_child(0) as Control
	var paper := Rect2(back.global_position, back.size)
	_check(Rect2(Vector2.ZERO, screen).encloses(paper), "%s: the sheet fits the screen (%s)" % [label, paper])
	for raw: Node in _sheet.find_children("*", "Control", true, false):
		var control := raw as Control
		if control.is_visible_in_tree() and control != back:
			_check(paper.grow(1.0).encloses(control.get_global_rect()), "%s: %s '%s' is inside the paper" % [label, control.get_class(), str(control.get("text"))])
	var about: Label = _sheet.get("_about")
	_check(about.get_line_count() * about.get_line_height() <= 60, "%s: the line about a plug has room (%d lines)" % [label, about.get_line_count()])
	_check((_sheet.get("_next") as Label).get_line_count() <= 2, "%s: what to do next is two lines at most" % label)
	var verdict: Label = _sheet.get("_verdict")
	_check(verdict.position.x + verdict.get_combined_minimum_size().x <= Power.DRAWING.x, "%s: the sum has room" % label)


func _thing(id: String, label: String, watts: int, plugged: bool = true) -> Dictionary:
	return {"id": id, "label": label, "watts": watts, "in": plugged, "sockets": NightCall.new().sockets(id)}


## In the order of the strip on the wall, as the game gives them.
func _along(things: Array) -> Array:
	things.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["sockets"][0]) < int(b["sockets"][0]))
	return things


func _five() -> Array:
	return _along([_thing("fibre", "Fibre box", 8), _thing("router", "Router", 12), _thing("server", "Server", 350),
		_thing("pc1", "PC-1", 180), _thing("radiator", "Radiator", 1000)])


func _nine() -> Array:
	return _along([_thing("fibre", "Fibre box", 8), _thing("router", "Old router", 9), _thing("router5", "Router R8", 14),
		_thing("switch", "Old switch", 25), _thing("switch8", "Switch S24V", 45), _thing("server", "Server", 350),
		_thing("pc1", "PC-1", 180), _thing("pc2", "Jocke's PC", 210), _thing("radiator", "Radiator", 1000)])


func _of(things: Array, id: String) -> Dictionary:
	for thing: Dictionary in things:
		if str(thing["id"]) == id:
			return thing
	return {}


func _night(outlet: int, running: bool, tripped: bool, things: Array) -> Dictionary:
	var plugs: Dictionary = {}
	for thing: Dictionary in things:
		plugs[thing["id"]] = thing["in"]
	return {"running": running, "tripped": tripped, "outlet": outlet, "plugs": plugs}


func _spot(id: String) -> Button:
	return (_sheet.get("_plugs") as Dictionary).get(id) as Button


func _text(part: String) -> String:
	return (_sheet.get(part) as Label).text


func _key(code: Key, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = down
		_view.push_input(event, true)
	await _frames(2)


func _point(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	_view.push_input(move, true)
	await _frames(1)


func _click(at: Vector2, times: int = 1) -> void:
	await _point(at)
	for i: int in times:
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = at
			event.global_position = at
			event.pressed = down
			event.double_click = down and i > 0
			_view.push_input(event, true)
		await _frames(1)


func _run() -> void:
	_words = JSON.parse_string(FileAccess.get_file_as_string("res://data/power.json")) as Dictionary
	_view = SubViewport.new()
	_view.size_2d_override_stretch = true
	_view.disable_3d = true
	_view.gui_embed_subwindows = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_wall = ColorRect.new()
	_wall.color = Color("14191f")
	_view.add_child(_wall)
	_holder = Control.new()
	_view.add_child(_holder)
	await _set_screen(SIZES[0])
	_sheet = Power.new()
	_holder.add_child(_sheet)
	_sheet.connect("plug_requested", func(thing: String, on: bool) -> void: _asked.append([thing, on]))
	await _situations()
	await _mouse()
	await _keyboard()
	await _updates()
	await _answers()
	await _odd()
	await _closing()
	_sheet.queue_free()
	await _frames(2)
	if _failures.is_empty():
		print("UI_POWER_OK checks=%d" % _checks)
		quit(0)
	else:
		print("UI_POWER_FAILED %d of %d" % [_failures.size(), _checks])
		quit(1)


func _head_of(key: String) -> String:
	return str((_words[key] as Dictionary)["head"])


## All four, with 5 and 9 things, too much and not too much.
func _situations() -> void:
	var states: Dictionary = {"no_lead": [0, false, false], "stopped": [1, false, false], "running": [2, true, false], "tripped": [1, false, true]}
	for many: bool in [false, true]:
		for key: String in states:
			for over: bool in [true, false]:
				var things: Array = _nine() if many else _five()
				_of(things, "radiator")["in"] = over
				var state: Array = states[key]
				var night: Dictionary = _night(state[0], state[1], state[2], things)
				_sheet.call("show_strip", _words, night, things, CAPACITY)
				var label: String = "%s_%d_%s" % [key, things.size(), "over" if over else "fits"]
				await _look(label)
				_check((_sheet.get("_plugs") as Dictionary).size() == things.size(), label + ": every thing has its plug")
				_check(_text("_head") == _head_of(key), label + ": it says which it is")
				_check(_text("_next") != "" and not _text("_next").contains("{"), label + ": it says what to do next")
				_check(_text("_next").contains("Pull plugs") == over, label + ": pulling plugs is said only when it is too much")
				_check(_text("_verdict").contains("too much") == over, label + ": the sum says if it is too much")
				_check(str((_sheet.get("_verdict_mark") as Control).get("icon")) == ("cross" if over else "tick"), label + ": the sum has a cross or a tick")
				for thing: Dictionary in things:
					var spot: Button = _spot(thing["id"])
					_check(str(spot.get("watts_text")) == "%s W" % PaperTheme.number(thing["watts"]), label + ": the watts of %s are there" % thing["id"])
					_check(bool(spot.get("is_in")) == thing["in"] and float(spot.get("seat")) == (1.0 if thing["in"] else 0.0), label + ": the plug of %s is where it should be" % thing["id"])
	# Low enough, but something the customers need is out: the sheet says what the step card says.
	var lacking: Array = _nine()
	_of(lacking, "radiator")["in"] = false
	_of(lacking, "fibre")["in"] = false
	for key: String in ["stopped", "running", "tripped"]:
		for out: String in ["", "Jocke's PC"]:
			var state: Array = states[key]
			_sheet.call("update_strip", _night(state[0], state[1], state[2], lacking).merged({"missing": "the fibre box", "take_out": out}), lacking, CAPACITY)
			var label: String = "%s without the fibre box%s" % [key, "" if out == "" else ", and no room"]
			await _look("missing_%s%s" % [key, "" if out == "" else "_full"])
			_check(_text("_next").contains("The plug for the fibre box is out"), label + ": it names it")
			_check(_text("_next").contains("First pull out Jocke's PC.") == (out != ""), label + ": and what has to come out")
			_check(_text("_next").contains("pull the cord") == (key != "running"), label + ": the cord comes last")
			_check(not _text("_next").contains("low enough") and not _text("_next").contains("{"), label + ": it is not called ready")
	# Before the generator is there nothing on the sheet is about it.
	_of(lacking, "radiator")["in"] = true
	_sheet.call("update_strip", _night(0, false, false, lacking).merged({"rolled": false}), lacking, CAPACITY)
	for thing: String in ["server", "fibre"]:
		_spot(thing).grab_focus()
		await _look("before_" + thing)
		for raw: Node in _sheet.find_children("*", "Control", true, false):
			var control := raw as Control
			if control.is_visible_in_tree() and control.get("text") != null:
				for word: String in ["generator", "too much", "outlet", "Reality"]:
					_check(not str(control.get("text")).contains(word), "before he comes: '%s' says nothing of it" % control.get("text"))
	for part: String in ["_panel", "_leads", "_rule", "_verdict"]:
		_check(not (_sheet.get(part) as Control).visible, "before he comes: no " + part)
	_sheet.call("update_strip", _night(0, false, false, lacking).merged({"rolled": true}), lacking, CAPACITY)
	_check((_sheet.get("_panel") as Control).visible and (_sheet.get("_rule") as Control).visible, "when it is down the generator is on the sheet")
	# The same plugs as on the wall. The round ones: both computers, the server, and what was there before the adapters.
	for thing: Dictionary in lacking:
		_check((int(_spot(thing["id"]).call("kind")) == 2) == (thing["id"] in ["fibre", "router5", "switch8"]), "the plug of %s is of the right kind" % thing["id"])
	# The engine runs, but nothing leads from it to here.
	var few: Array = _five()
	_sheet.call("update_strip", _night(0, true, false, few), few, CAPACITY)
	_check(_text("_head") == _head_of("no_lead"), "running without the lead: it is the lead that is missing")
	for thing: Dictionary in few:
		thing["in"] = false
	_sheet.call("update_strip", _night(1, true, false, few), few, CAPACITY)
	_check(_text("_next") == str((_words["running"] as Dictionary)["empty"]), "running with no plug in: it says so")
	_check(_text("_verdict").begins_with("Nothing is plugged in."), "with no plug in the sum says nothing is in")
	await _look("running_5_empty")
	# Exactly what it gives is not too much.
	(few[4] as Dictionary)["in"] = true
	_sheet.call("update_strip", _night(1, true, false, few), few, CAPACITY)
	await _look("running_5_full")
	_check(_text("_verdict") == str(_words["sum_full"]).replace("{sum}", "1\u00a0000 W"), "exactly full is not too much")


func _mouse() -> void:
	var things: Array = _nine()
	for state: Array in [[0, false, false], [1, false, false], [2, true, false], [1, false, true]]:
		_sheet.call("update_strip", _night(state[0], state[1], state[2], things), things, CAPACITY)
		await _gap()
		_asked.clear()
		for thing: Dictionary in things:
			await _click(_spot(thing["id"]).get_global_rect().get_center(), 2)
		var wanted: Array = things.map(func(thing: Dictionary) -> Array: return [thing["id"], false])
		_check(_asked == wanted, "mouse, %s: every plug is asked for once with a double click (%s)" % [state, _asked])
	_check(bool(_spot("server").get("is_in")), "the sheet moves no plug by itself")
	await _gap()
	_of(things, "server")["in"] = false
	_sheet.call("update_strip", _night(1, false, false, things), things, CAPACITY)
	_check(float(_spot("server").get("seat")) > 0.0, "a plug is pulled, it does not jump")
	await _settle()
	_check(float(_spot("server").get("seat")) == 0.0, "the plug has come out")
	_asked.clear()
	# The plug itself, its tape and its watts are all the same thing to click.
	for y: float in [40.0, 130.0, 340.0]:
		await _click(_spot("server").global_position + Vector2(60.0, y))
		await _gap()
	_check(_asked == [["server", true], ["server", true], ["server", true]], "a plug that is out is asked in, on its tape, its plug and its watts (%s)" % [_asked])
	await _point(_spot("radiator").get_global_rect().get_center())
	_check(_text("_about").begins_with("Radiator takes 1\u00a0000 W."), "pointing at a plug tells about it")
	_check(_spot("radiator").has_focus(), "the mouse and the keys point at the same plug")
	await _point(Vector2(4, 4))
	_check(_text("_about").begins_with("Radiator takes"), "it stays on the plug that was pointed at last")
	_spot("server").grab_focus()
	_check(_text("_about").begins_with("Server takes 350 W."), "the keys turn to another plug")


func _keyboard() -> void:
	var things: Array = _nine()
	_sheet.call("update_strip", _night(1, false, false, things), things, CAPACITY)
	var close: Button = _sheet.get("_close_button")
	_spot("pc1").grab_focus()
	for i: int in things.size():
		_check(_spot(things[i]["id"]).has_focus(), "the right arrow reaches %s" % things[i]["id"])
		await _key(KEY_RIGHT)
	_check(_spot("pc1").has_focus(), "the right arrow goes round")
	await _key(KEY_LEFT)
	_check(_spot("pc2").has_focus(), "the left arrow goes back round")
	await _key(KEY_DOWN)
	_check(_spot("pc2").has_focus(), "nothing is below the strip")
	await _key(KEY_LEFT)
	await _key(KEY_UP)
	_check(close.has_focus(), "up goes to Close")
	await _key(KEY_DOWN)
	_check(_spot("radiator").has_focus(), "down goes back to the plug it came from")
	close.grab_focus()
	for thing: Dictionary in things:
		await _key(KEY_TAB)
		_check(_spot(thing["id"]).has_focus(), "Tab reaches %s" % thing["id"])
	await _key(KEY_TAB, true)
	_check(_spot("radiator").has_focus(), "Shift and Tab goes back")
	await _gap()
	_asked.clear()
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _key(KEY_LEFT)
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	_check(_asked == [["radiator", false], ["switch", false]], "Enter and Space ask, once each (%s)" % [_asked])
	await _look("focus_on_switch")


func _updates() -> void:
	var things: Array = _nine()
	_spot("pc1").grab_focus()
	var same: Button = _spot("pc1")
	_of(things, "radiator")["in"] = false
	_sheet.call("update_strip", _night(2, true, false, things), things, CAPACITY)
	await _settle()
	_check(same.has_focus() and _spot("pc1") == same, "an update leaves the focus alone")
	_sheet.call("show_strip", _words, _night(2, true, false, things), things, CAPACITY)
	await _settle()
	_check(same.has_focus(), "being shown again while open leaves the focus alone")
	things.erase(_of(things, "fibre"))
	_sheet.call("update_strip", _night(2, true, false, things), things, CAPACITY)
	await _settle()
	_check(_spot("pc1").has_focus() and _spot("fibre") == null, "one thing fewer: the focus is on the same thing")
	var close: Button = _sheet.get("_close_button")
	close.grab_focus()
	_sheet.call("update_strip", _night(1, false, true, _five()), _five(), CAPACITY)
	await _settle()
	_check(close.has_focus(), "an update does not take the focus from Close")
	var elsewhere := LineEdit.new()
	_holder.add_child(elsewhere)
	elsewhere.grab_focus()
	_sheet.call("update_strip", _night(1, true, false, things), things, CAPACITY)
	_check(elsewhere.has_focus(), "an update does not take the focus from outside the sheet")
	elsewhere.queue_free()
	await _frames(2)


func _answers() -> void:
	var things: Array = _nine()
	_sheet.call("show_result", {"ok": true, "tripped": true, "watts": 1841, "capacity": CAPACITY})
	_sheet.call("update_strip", _night(1, false, true, things), things, CAPACITY)
	_check(_text("_said").contains("1\u00a0841 W") and _text("_said").contains("1\u00a0000 W"), "a trip is explained with both numbers, also when the state comes after")
	await _look("answer_tripped")
	_sheet.call("show_result", {"ok": false, "text": "You are not at the bench."})
	_check(_text("_said") == "You are not at the bench.", "a refusal is shown as it was given")
	_sheet.call("show_result", {"ok": false})
	_check(_text("_said") == str(_words["result_no"]), "a refusal without words still says something")
	await _gap()
	await _click(_spot("server").get_global_rect().get_center())
	_check(_text("_said") == "", "the next plug clears the old answer")
	_sheet.call("show_result", {"ok": true})
	_check(_text("_said") == "", "a plug that moved needs no words")


func _odd() -> void:
	await _point(Vector2(4, 4))
	var things: Array = _nine()
	_of(things, "fibre")["label"] = "The fibre box from Stadsnät by the door"
	_of(things, "switch")["label"] = "Tjugofyraportarsswitchen"
	_of(things, "pc2")["label"] = "Jocke's computer and the big screen"
	_of(things, "radiator")["label"] = "Oil-filled radiator on wheels"
	_sheet.call("update_strip", _night(1, false, false, things), things, CAPACITY)
	_spot("fibre").grab_focus()
	await _look("long_labels")
	_check(_text("_about").contains("The fibre box from Stadsnät by the door"), "the whole of a long name is in the line below")
	things = _nine()
	for id: String in ["router", "switch", "switch8", "pc2", "radiator"]:
		_of(things, id)["in"] = false
	_sheet.call("update_strip", _night(2, true, false, things), things, CAPACITY)
	_spot("server").grab_focus()
	await _look("the_way_out")
	_spot("radiator").grab_focus()
	_check(_text("_about").contains("too much") and _text("_about").contains("552 W too much"), "a plug that is out says what it would come to (%s)" % _text("_about"))
	# The longer names and the smaller generator of the night itself.
	things = [_thing("fibre", "Fibre box", 8), _thing("router5", "Router", 12), _thing("router", "Old router", 20, false), _thing("switch", "Big switch", 25),
		_thing("switch8", "Small switch", 6, false), _thing("server", "Server", 290), _thing("pc1", "PC-1 and its screen", 170),
		_thing("pc2", "PC-2 and its screen", 190), _thing("radiator", "Radiator", 1000)]
	_sheet.call("update_strip", _night(1, false, true, things), things, 650)
	await _look("small_generator")
	# A big generator and big things: the marks on the rule stay apart.
	_of(things, "radiator")["watts"] = 2000
	_of(things, "radiator")["in"] = false
	_sheet.call("update_strip", _night(2, true, false, things), things, 4500)
	await _look("big_generator")


func _closing() -> void:
	var closed: Array = []
	_sheet.connect("closed", func() -> void: closed.append(1))
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not _sheet.visible and closed.size() == 1, "Esc closes it")
	var things: Array = _five()
	_sheet.call("show_strip", _words, _night(1, false, false, things), things, CAPACITY)
	await _settle()
	_check(_sheet.visible and _spot("pc1").has_focus(), "opened again, the first plug has the focus")
	_check(_text("_said") == "", "opened again, the old answer is gone")
	await _click((_sheet.get("_close_button") as Button).get_global_rect().get_center(), 2)
	await _settle()
	_check(not _sheet.visible and closed.size() == 2, "Close closes it, once")
