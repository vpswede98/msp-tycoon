extends "res://tests/screen_test.gd"
## Pictures of the router's log and the pen, and the same sheet used by mouse and keyboard.
##   godot --audio-driver Dummy --path . --script res://tests/log_pictures.gd -- out=C:/pictures size=3440x1440
## With --headless only the mouse and the keyboard are tried. The state is the host's, on the evening of the log.

const CaseCare := preload("res://tests/case_care.gd")
const STEP := 26

var window_size := Vector2i(1920, 1080)
var _out: String = "user://log"
var _case: RefCounted
var _host: GameHost
var _sheet: LogSheet
var _asked: int = 0
var _failed: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
		elif arg.begins_with("size="):
			var parts: PackedStringArray = arg.trim_prefix("size=").split("x")
			window_size = Vector2i(parts[0].to_int(), parts[1].to_int())
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = window_size
	DirAccess.make_dir_recursive_absolute(_out)
	_case = CaseCare.new()
	_host = _case.call("at", 2)
	var back := ColorRect.new()
	back.color = Color("2b2f33")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	_sheet = LogSheet.new()
	_sheet.left_room = 368.0
	root.add_child(_sheet)
	_sheet.mark_requested.connect(func(id: String) -> void:
		_asked += 1
		_sheet.show_result(_host.submit(MarkLogCommand.new(id)))
		_sheet.show_log(_host.get_state()))
	await _frames(10)
	_sheet.show_log(_host.get_state())
	await _frames(40)
	await _picture("1_first")
	await _by_hiding()
	await _by_mouse()
	await _by_keyboard()
	for line: String in (_case.get("failures") as PackedStringArray):
		_no(line)
	print("LOG_PICTURES %s, failed %d" % [str(window_size), _failed])
	quit(1 if _failed > 0 else 0)


## The two boxes that hide lines, and then all of it back.
func _by_hiding() -> void:
	for one: Array in [["_hide_known", "known"], ["_hide_web", "both"]]:
		await _click((_sheet.get(one[0]) as Control).get_global_rect().get_center())
		await _frames(40)
		_expect(_sheet.shown().size() < _lines().size(), "%d lines are left" % _sheet.shown().size())
		await _picture("0_hidden_" + str(one[1]))
	var first: Dictionary = _sheet.shown()[1]
	await _click(_sheet.place_of(1))
	_expect(_marks() == [first["id"]], "the ring goes round the line that is seen")
	await _frames(40)
	await _click(_sheet.place_of(1))
	for box: String in ["_hide_known", "_hide_web"]:
		await _click((_sheet.get(box) as Control).get_global_rect().get_center())
	_expect(_sheet.shown().size() == _lines().size() and _marks().is_empty(), "all of it is back")
	await _key(KEY_HOME)


func _by_mouse() -> void:
	await _move(_sheet.place_of(4))
	_expect(_marks().is_empty(), "to point is not to ring")
	await _click(_sheet.place_of(4))
	_expect(_marks().size() == 1 and _sheet.said() != "", "a click rings a line and is answered: " + _sheet.said())
	await _frames(40)
	await _picture("2_wrong_ring")
	await _click(_sheet.place_of(4))
	_expect(_marks().is_empty() and _sheet.said() == "", "once more takes it away")
	await _frames(40)
	# A double click is one ring.
	await _click(_sheet.place_of(6), true)
	_expect(_marks().size() == 1, "a double click is one ring, not a ring and no ring")
	await _frames(40)
	await _click(_sheet.place_of(6))
	await _frames(40)
	# Between the pages and on the heading there is nothing to ring.
	await _click(_sheet.place_of(0) - Vector2(0, 45.0 * root.get_final_transform().get_scale().y))
	_expect(_marks().is_empty(), "the heading is no line")
	for who: String in ["known", "tries", "got"]:
		_sheet.go_to(_first(who))
		await _frames(40)
		await _click(_sheet.place_of(_first(who)))
		await _frames(40)
		await _picture("3_" + who)
	_expect(_done(), "the evening's job is done by mouse")
	await _wheel(_sheet.place_of(_first("got")), 5)
	await _picture("4_wheel")


func _by_keyboard() -> void:
	var asked: int = _asked
	await _key(KEY_HOME)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_expect(_asked == asked + 1 and _marks().has(_lines()[2]["id"]), "two down and a ring")
	await _key(KEY_PAGEDOWN)
	await _key(KEY_SPACE)
	_expect(_marks().has(_lines()[2 + LogSheet.PER_PAGE]["id"]), "a page down and a ring")
	await _picture("5_keys")
	await _key(KEY_END)
	await _frames(40)
	_expect(_sheet.text_on_it().contains("23:"), "the end")
	await _picture("6_end")
	for _time: int in 3:
		await _key(KEY_DOWN)
	await _key(KEY_HOME)
	await _key(KEY_UP)
	await _key(KEY_ESCAPE)
	await _frames(30)
	_expect(not _sheet.is_open, "Esc puts it away")
	_sheet.show_log(_host.get_state())
	await _frames(30)
	_expect(_sheet.is_open and _sheet.said() == "", "it can be taken out again, with its rings and nothing said")
	await _picture("7_again")
	# Another address on the slip, the longest answer there is, and what the paper has been through on the way.
	for line: String in ["up", "from", "work_address"]:
		_host.submit(CareSayCommand.new("micke", line))
	_sheet.show_log(_host.get_state())
	for page: int in [2, 16]:
		_sheet.go_to(page * LogSheet.PER_PAGE + 6)
		await _frames(40)
		await _picture("8_page_%d" % (page + 1))
	var before: String = _sheet.said()
	_sheet.mark_requested.emit("nobody")
	_expect(_sheet.said() != before and _sheet.said() != "", "a line that is not there is answered: " + _sheet.said())


func _lines() -> Array:
	return _host.get_state()["firm"]["care"]["log"]["lines"]


func _marks() -> Array:
	return _host.get_state()["firm"]["care"]["log"]["marks"]


func _done() -> bool:
	return bool(_host.get_state()["firm"]["care"]["log"]["read"])


func _first(who: String) -> int:
	var lines: Array = _lines()
	for number: int in lines.size():
		if str(lines[number]["who"]) == who:
			return number
	return -1


func _expect(so: bool, what: String) -> void:
	print(("ok    " if so else "FAIL  ") + what)
	if not so:
		_failed += 1


func _no(what: String) -> void:
	_expect(false, what)


## `where` is in the design's units, as the sheet gives it.
func _move(where: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	root.push_input(event)
	await _frames(3)


func _click(where: Vector2, twice: bool = false) -> void:
	await _move(where)
	for time: int in 2 if twice else 1:
		for pressed: bool in [true, false]:
			await _button(where, MOUSE_BUTTON_LEFT, pressed, time == 1)
	await _frames(2)


func _button(where: Vector2, index: MouseButton, pressed: bool, second: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	event.double_click = second and pressed
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	root.push_input(event)
	await _frames(1)


func _wheel(where: Vector2, times: int) -> void:
	for _time: int in times:
		for pressed: bool in [true, false]:
			await _button(where, MOUSE_BUTTON_WHEEL_DOWN, pressed)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)
		await _frames(2)
	await _frames(STEP)


func _frames(count: int) -> void:
	for _frame: int in count:
		await process_frame


func _picture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
