extends "res://tests/screen_test.gd"
## The Terminal window on the computer in our office, used with the mouse and the keyboard against a real host.
##   godot --headless --audio-driver Dummy --path . --script res://tests/terminal_smoke.gd
##   godot --audio-driver Dummy --path . --script res://tests/terminal_smoke.gd -- out=C:/pictures

const CaseConsole := preload("res://tests/case_console.gd")
const SCREEN := Vector2i(1280, 1024)
const K24 := CaseConsole.K24
const PC := CaseConsole.OFFICE_PC

var window_size := Vector2i(1280, 1024)
var _out: String = ""
var _case: RefCounted
var _host: GameHost
var _view: SubViewport
var _screen: PcScreen
var _failed: int = 0
var _notes: Array = []
var _heavy: int = 0
var _light: int = 0


func _initialize() -> void:
	Console.forced = 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.trim_prefix("out=")
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = window_size
	_case = CaseConsole.new()
	await _the_program_and_its_cable()
	await _keys()
	await _the_whole_afternoon()
	await _plug_and_button()
	await _a_long_answer()
	_expect(is_equal_approx(TerminalWindow.START, K24View.STARTS), "the window waits as long as the lamps go")
	for line: String in (_case.get("failures") as PackedStringArray):
		_expect(false, line)
	print("TERMINAL failed %d" % _failed)
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------------------

func _the_program_and_its_cable() -> void:
	_host = _case.call("counter")
	await _open_screen()
	_expect(_screen.terminal() == null and _task() == null, "no program without the cable")
	_does(PlugConsoleCommand.new(K24, PC))
	_expect(_task() != null and not _screen.terminal().visible, "it is there when the cable is in, and closed")
	await _frames(3)
	for other: Button in _tasks():
		_expect(other == _task() or not other.get_global_rect().intersects(_task().get_global_rect()), "its button lies over no other: " + other.text)
	_screen.terminal().set_wanted(true)
	await _wait(0.2)
	await _picture("1_task")
	await _tap(_task())
	_expect(_screen.terminal().visible and _text().has_focus(), "it opens, and the keys go there")
	_expect(_foot().contains("no power"), "the switch has no power, and that is said: " + _foot())
	await _type("enable\n")
	_expect(_read().size() <= 1 and _read()[-1] == "", "nobody writes back what is typed: " + str(_read()))
	_fits()
	_does(PlugConsoleCommand.new(K24, ""))
	_expect(_screen.terminal() != null and _foot().begins_with("Nothing is connected"), "the cable is pulled while it is open: " + _foot())
	await _picture("2_nothing")
	await _tap(_button(_screen.terminal(), "Close"))
	await _frames(2)
	_expect(_screen.terminal() == null and _task() == null, "closed, it is gone")
	_does(PlugConsoleCommand.new(K24, PC))
	_does(PowerPlugCommand.new(K24, true))
	await _tap(_task())
	_expect(_text().is_waiting() and "".join(_read()) == "", "it says nothing while it starts")
	await _started()
	_expect(str(_read()) == str(["DYGNET>"]), "now it says whose it was: " + str(_read()))
	await _tap(_task())
	for on: bool in [false, true]:
		_does(PowerPlugCommand.new(K24, on))
	await _started()
	await _tap(_task())
	_expect(not _text().is_waiting() and _read()[-1] == "DYGNET>", "it has started while nobody looked: " + str(_read()))
	_screen.terminal().forget()
	await _tap(_task())
	_expect(_foot().contains("goes to the switch"), "and at the foot, where the letters go: " + _foot())
	await _tap(_button(_screen.terminal(), "Reality note"))
	_expect(_notes == ["command_line"], "the note about it")
	_expect(str(_in_use()) == str(["Terminal"]), "one program is in use: " + str(_in_use()))
	await _tap(_tasks().filter(func(one: Button) -> bool: return one.text == "Command prompt")[0])
	_expect(str(_in_use()) == str(["Command prompt"]) and _screen.terminal().visible, "another one is brought to the front: " + str(_in_use()))
	await _tap(_task())
	_expect(str(_in_use()) == str(["Terminal"]) and _text().has_focus(), "and Terminal again, which was not shut: " + str(_in_use()))
	await _tap(_task())
	_expect(not _screen.terminal().visible and str(_in_use()) == str(["Command prompt"]), "its button puts it away: " + str(_in_use()))
	await _tap(_task())
	_expect(str(_read()) == str(["DYGNET>"]), "and it is as it was")
	await _close_screen()


func _keys() -> void:
	await _sit_at("connected")
	await _type("?")
	_expect(_shows("  enable") and _read()[0] == "DYGNET>?" and _read()[-1] == "DYGNET>", "a question mark answers at once, without Enter: " + str(_read()))
	await _picture("3_question")
	await _type("en")
	await _key(KEY_TAB)
	_expect(_line() == "DYGNET>enable " and _text().has_focus(), "Tab writes the word out, and stays in the window: " + _line())
	await _key(KEY_BACKSPACE)
	await _type("\n")
	_expect(_line() == "Password: " and _foot().contains("isn't shown"), "it asks for the password: " + _line())
	await _type("Siv1998?")
	_expect(_line() == "Password: " and _text().typed == "Siv1998?", "which is not shown, and a question mark is a letter like any other")
	await _key(KEY_BACKSPACE)
	await _type("\n")
	_expect(_line() == "DYGNET#" and not "\n".join(_read()).contains("Siv1998"), "in, and it stands nowhere")
	await _type("show vlan brief\n")
	_expect(_shows("VARDHEM"), "what they had")
	await _picture("4_vlans")
	await _type("shw")
	await _key(KEY_LEFT)
	await _type("o")
	_expect(_line() == "DYGNET#show", "a letter in the middle: " + _line())
	await _key(KEY_HOME)
	await _key(KEY_DELETE)
	await _key(KEY_END)
	await _type("s")
	_expect(_line() == "DYGNET#hows", "Home, Delete and End: " + _line())
	await _key(KEY_C, true)
	_expect(_line() == "DYGNET#" and _read()[-2] == "DYGNET#hows^C", "Ctrl and C throws it away")
	await _key(KEY_UP)
	_expect(_line() == "DYGNET#show vlan brief", "the line before: " + _line())
	await _key(KEY_UP)
	_expect(_line() == "DYGNET#enable", "and the one before that, but never the password: " + _line())
	await _key(KEY_UP)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_expect(_line() == "DYGNET#", "down again to an empty one: " + _line())
	await _type("conf t\nvlan 10\n")
	_expect(_line() == "DYGNET(config-vlan)#", "in a VLAN")
	await _key(KEY_Z, true)
	_expect(_line() == "DYGNET#" and _read()[-2] == "DYGNET(config-vlan)#^Z", "Ctrl and Z, as it says itself")
	await _key(KEY_Z, true)
	_expect(_line() == "DYGNET#", "and nothing where there is nothing to leave")
	_text().typed = ""
	var press := InputEventKey.new()
	press.keycode = KEY_X
	press.unicode = "x".unicode_at(0)
	press.pressed = true
	_view.push_input(press)
	for i: int in 5:
		var held: InputEventKey = press.duplicate()
		held.echo = true
		_view.push_input(held)
	await _frames(1)
	_expect(_line() == "DYGNET#xxxxxx", "a key that is held down repeats: " + _line())
	for i: int in 200:
		_view.push_input(press.duplicate())
	await _frames(2)
	_expect(_text().typed.length() == TerminalWindow.LONGEST, "a line is only so long")
	_expect(_text().in_sight()[-1].begins_with("xxxx") and _read()[-3].length() == TerminalText.COLUMNS, "and goes on in the next row")
	await _key(KEY_C, true)
	_expect(_heavy >= 5 and _light > 20, "Enter and the other keys are heard: %d and %d" % [_heavy, _light])
	await _type("exit\n")
	_expect(not _screen.terminal().visible, "exit from the first place shuts the window")
	await _tap(_task())
	_expect(_line() == "DYGNET>", "and it waits as before: " + _line())
	await _close_screen()


func _the_whole_afternoon() -> void:
	await _sit_at("connected")
	await _type("enable\nSiv1998\nconfigure terminal\nhostname 4711\n")
	_expect(_shows("begins with a letter") and _line() == "DYGNET(config)#", "what the host refuses is said, and one stays there")
	await _type("hostname Garaget\nend\n")
	_expect(_line() == "Garaget#", "the new name at once: " + _line())
	await _picture("5_named")
	await _type("copy running-config startup-config\n")
	_expect(_shows("Saved."), "saved")
	await _type("reload\n")
	_expect(_line().begins_with("Proceed with reload?"), "it asks: " + _line())
	await _type("no\n")
	_expect(_line() == "Garaget#", "no")
	await _type("reload\n")
	_view.push_input(_pressed(KEY_ENTER, "\n"))
	await _frames(2)
	_expect(_text().is_waiting(), "it takes a moment to start")
	await _type("show")
	_expect(_text().typed == "", "and hears nothing meanwhile")
	await _started()
	_expect(_line() == "Garaget>" and _shows("It has started again."), "and it is back: " + str(_read().slice(-3)))
	await _close_screen()


func _plug_and_button() -> void:
	await _sit_at("opened_up")
	await _type("enable\n")
	_expect(_line() == "Password: " and _foot().contains("old firm's password, Siv1998"), "it asks again, and at the foot is which one it wants: " + _foot())
	await _picture("5b_asks_again")
	await _type("Siv1998\nconfigure terminal\nenable secret Nora 5\nend\ndisable\nenable\n")
	_expect(_line() == "Password: " and _foot().contains("the password you gave it"), "now it is one of our own: " + _foot())
	await _picture("5c_asks_for_ours")
	await _type("Nora 5\nconfigure terminal\nhostname Garaget\nvlan 7")
	_does(PowerPlugCommand.new(K24, false))
	_expect(_read()[-1] == "" and _shows("Garaget(config)#vlan 7") and _foot().contains("no power"), "quiet, and what was said stays: " + str(_read().slice(-3)))
	await _type("vlan 8\n")
	_expect(_read()[-1] == "", "nothing is heard")
	await _picture("6_quiet")
	_does(PowerPlugCommand.new(K24, true))
	await _started()
	_expect(_line() == "DYGNET>", "it has kept the name that was saved on it: " + str(_read().slice(-4)))
	_expect(_read()[-2] == "" and _read()[-3] != "", "with one blank row above it")
	await _type("enable\nSiv1998\nconf t\n")
	_expect(_line() == "DYGNET(config)#", "and their password, since nobody saved ours: " + _line())
	_does(EmptyDeviceCommand.new(K24))
	await _started()
	_expect(_line() == "K24>", "somebody has held the button in: " + _line())
	_does(SetNameCommand.new(K24, "Siv"))
	_expect(_line() == "Siv>", "named from somewhere else, it says so in the line that waits")
	_screen.restart()
	await _frames(2)
	_expect(not _screen.terminal().visible, "the computer has been without power: the window is shut")
	await _tap(_task())
	_expect(str(_read()) == str(["Siv>"]), "and empty: " + str(_read()))
	_screen.focus_wanted()
	_expect(_text().has_focus(), "whoever sits down again goes on in it")
	await _close_screen()


func _a_long_answer() -> void:
	await _sit_at("opened_up")
	await _type("enable\nSiv1998\n")
	for letter: String in "show running-config":
		_view.push_input(_pressed(KEY_NONE, letter))
	_view.push_input(_pressed(KEY_ENTER, "\n"))
	_expect(_text().is_writing(), "it comes a row at a time")
	await _wait(3.5)
	_expect(not _text().is_writing(), "and all of it has come after a moment")
	_expect(_text().in_sight()[-1] == "DYGNET#", "the last row is in sight")
	_expect(_shows("no spanning-tree vlan 1"), "somebody turned something off once")
	_expect(_read().all(func(row: String) -> bool: return row.length() <= TerminalText.COLUMNS), "no row is wider than the window")
	var at_end: Array[String] = _text().in_sight()
	await _wheel(MOUSE_BUTTON_WHEEL_UP, 40)
	_expect(_text().in_sight().has("Building configuration..."), "the wheel goes back to its first row")
	await _picture("7_wheel")
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN, 3)
	_expect(_text().in_sight() != at_end, "part of the way down")
	await _type("s")
	_expect(_text().in_sight()[-1] == "DYGNET#s", "and whoever types is taken to the line")
	await _key(KEY_PAGEUP)
	_expect(_text().in_sight()[-1] != "DYGNET#s", "Page Up")
	await _key(KEY_PAGEDOWN)
	_expect(_text().in_sight()[-1] == "DYGNET#s", "and Page Down")
	await _close_screen()


# ---------------------------------------------------------------------------
# The computer

func _sit_at(how: String) -> void:
	_host = _case.call(how)
	await _open_screen()
	await _tap(_task())


func _open_screen() -> void:
	_view = SubViewport.new()
	_view.size = SCREEN
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.gui_embed_subwindows = true
	root.add_child(_view)
	_screen = PcScreen.new()
	_screen.host_name = "office-pc"
	_screen.size = Vector2(SCREEN)
	_view.add_child(_screen)
	var show := TextureRect.new()
	show.texture = _view.get_texture()
	root.add_child(show)
	_view.set_meta("show", show)
	_screen.set_features({"dns": true, "mail": true, "server": true})
	_screen.note_requested.connect(func(id: String) -> void: _notes.append(id))
	_screen.key_typed.connect(func(heavy: bool) -> void:
		if heavy:
			_heavy += 1
		else:
			_light += 1)
	_screen.terminal_commands_wanted.connect(func(commands: Array) -> void: ConsolePlay.carry_out(_host, _screen, commands))
	_host.state_changed.connect(_show)
	_show(_host.get_state())
	await _frames(3)


func _show(state: Dictionary) -> void:
	_screen.set_terminal(state, PC)


func _close_screen() -> void:
	_host.state_changed.disconnect(_show)
	(_view.get_meta("show") as Node).queue_free()
	_view.queue_free()
	await _frames(2)


## The box at the other end has started, and has said so.
func _started() -> void:
	await _wait(TerminalWindow.START + 0.3)
	_text().finish()


func _does(command: NetCommand) -> void:
	var reply: Dictionary = _host.submit(command)
	_expect(bool(reply["ok"]), command.type_name() + " is accepted")


func _text() -> TerminalText:
	return _screen.terminal().text()


## Everything in the window, when all of it has come.
func _read() -> Array[String]:
	if not _text().is_waiting():
		_text().finish()
	return _screen.terminal().as_read()


func _line() -> String:
	return _read()[-1]


func _shows(text: String) -> bool:
	return _read().any(func(row: String) -> bool: return row.contains(text))


func _foot() -> String:
	return (_screen.terminal().get("_foot") as Label).text


func _tasks() -> Array:
	return (_screen.get("_task_bar") as Node).get_children().filter(func(node: Node) -> bool: return node is Button and (node as Button).visible)


## What the bar at the bottom says is in use: the heavier names.
func _in_use() -> Array:
	return _tasks().filter(func(one: Button) -> bool: return one.get_theme_font("font") == _screen.get("_ui_bold") and one.text != "Stand up").map(func(one: Button) -> String: return one.text)


func _task() -> Button:
	for button: Button in _tasks():
		if button.text == "Terminal":
			return button
	return null


## No words reach outside what they stand on.
func _fits() -> void:
	var window: TerminalWindow = _screen.terminal()
	_expect(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(window.get_global_rect()), "the window is on the screen")
	var foot: Label = window.get("_foot")
	_expect(foot.get_minimum_size().x < window.size.x - 28.0, "the words at its foot have room")
	_expect(_text().size.x >= _text().wanted_width() - 0.5, "eighty letters have room: %s of %s" % [_text().size.x, _text().wanted_width()])


# ---------------------------------------------------------------------------
# Hands

func _pressed(code: Key, letter: String, ctrl: bool = false) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.unicode = letter.unicode_at(0) if letter != "" and letter != "\n" and not ctrl else 0
	key.ctrl_pressed = ctrl
	key.pressed = true
	return key


func _key(code: Key, ctrl: bool = false) -> void:
	_view.push_input(_pressed(code, "", ctrl))
	await _frames(1)


func _type(text: String) -> void:
	for letter: String in text:
		if letter == "\n":
			_view.push_input(_pressed(KEY_ENTER, letter))
		else:
			_view.push_input(_pressed(OS.find_keycode_from_string(letter.to_upper()), letter))
	await _frames(1)


func _tap(control: Control) -> void:
	_expect(control != null and control.is_visible_in_tree(), "there is something to click")
	if control == null:
		return
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = control.get_global_rect().get_center()
		click.global_position = click.position
		_view.push_input(click, true)
	await _frames(2)


func _wheel(way: MouseButton, times: int) -> void:
	for i: int in times:
		var turn := InputEventMouseButton.new()
		turn.button_index = way
		turn.pressed = true
		turn.position = _text().get_global_rect().get_center()
		turn.global_position = turn.position
		_view.push_input(turn, true)
	await _frames(2)


func _button(under: Node, text: String) -> Button:
	for node: Node in under.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
	return null


func _picture(picture: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png("%s/%s.png" % [_out, picture])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _expect(so: bool, what: String) -> void:
	print(("ok    " if so else "FAIL  ") + what)
	if not so:
		_failed += 1
