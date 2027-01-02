extends "res://tests/network_smoke.gd"
## The homework of tests/test_lab_names.gd in the running mode: the way in to what a server does, a name that stays as it was typed, the lookup among
## the stops, and the sheet lying as it did when the paper is gone. Run it in a hidden window: walk.sh <tree> <name> network_homework_smoke [1920x1080]

const Homework := preload("res://tests/test_lab_names.gd")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else HOME
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	for arg: String in args:
		if arg.contains("x") and arg.get_slice("x", 0).is_valid_int():
			root.size = Vector2i(int(arg.get_slice("x", 0)), int(arg.get_slice("x", 1)))
	NetworkMode.prefs_path = HOME.path_join("mode.cfg")
	LabFile.home = HOME.path_join("sheets")
	LabFile.thrown = HOME.path_join("thrown")
	_empty_folder(HOME)
	DirAccess.make_dir_recursive_absolute(HOME)
	NetworkMode.open(self)
	for i: int in 12:
		await process_frame
	mode = current_scene as NetworkMode
	var n: Dictionary = Homework.new()._homework(mode.host)
	var places: Dictionary = {"r1": [300, 120], "r2": [620, 120], "s1": [240, 240], "s2": [620, 240], "guest": [420, 220], "pc1": [140, 360], "server": [340, 360], "pc3": [560, 360], "pc4": [700, 360]}
	for who: String in places:
		mode.host.submit(LabMoveCommand.new(n[who], places[who][0], places[who][1]))
	mode.helpers.put_away()
	mode.canvas.see_all(mode._free_room())
	await wait(0.3)
	await _the_name_of_the_sheet()
	await _into_the_server(n["server"])
	await _by_its_name(n)
	await _what_they_say(n)
	await _typed_ahead(n["pc1"])
	finish()


func _the_name_of_the_sheet() -> void:
	mode._name.text = "Homework office and warehouse, 2nd"
	mode._on_sheet_named()
	await wait(0.2)
	var wide: float = mode._name.get_theme_font("font").get_string_size(mode._name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mode._name.get_theme_font_size("font_size")).x
	check(mode._name.size.x > wide, "the whole name of the sheet is seen")
	check((mode.find_child("ShowKeys", true, false) as Button).get_global_rect().end.x < mode.size.x, "and the buttons beside it too")


func _into_the_server(id: String) -> void:
	for pair: Array in [["Web page and names", mode.serve], ["The addresses it gives", mode.give]]:
		mode.open_gear(id)
		await wait(0.5)
		await shot("server_window")
		var way: Array = mode.windows._server.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == pair[0])
		check(way.size() == 1 and (way[0] as Button).is_visible_in_tree(), "%s is on the server itself" % pair[0])
		(way[0] as Button).pressed.emit()
		await wait(0.5)
		check((pair[1] as Slip).visible and not mode.windows.is_open(), "and leads there: " + pair[0])
		await shot("server_way")
		(pair[1] as Slip).put_away()


func _by_its_name(n: Dictionary) -> void:
	var lay: Array = [mode.canvas.zoom, mode.canvas.to_screen(Vector2.ZERO)]
	(mode.tries.find_child("Web", true, false) as CheckBox).button_pressed = true
	(mode.tries.find_child("To", true, false) as LineEdit).text = Homework.PAGE
	mode.take_tool("ping")
	mode._on_used("d:" + n["pc1"], Vector2.ZERO, Vector2.ZERO)
	mode._on_used("d:" + n["server"], Vector2.ZERO, Vector2.ZERO)
	equal(mode.tries.typed(), Homework.PAGE, "the name stays, since it is that server's")
	check(str(mode._stops[0]["what"]).contains(Homework.SERVER) and str(mode._stops[0]["what"]).begins_with("Asked"), "the lookup is the first stop")
	mode.tries.show_step(mode.tries.steps() - 1)
	await wait(0.9)
	await shot("by_name")
	check(lay[0] != mode.canvas.zoom or root.size.x > 2400, "the sheet makes way for the paper, where there is no room for both")
	mode.tries.put_away()
	await wait(0.2)
	equal([mode.canvas.zoom, mode.canvas.to_screen(Vector2.ZERO)], lay, "and lies as before when it is gone")
	mode.take_tool("ping")
	mode._on_used("d:" + n["pc1"], Vector2.ZERO, Vector2.ZERO)
	mode._on_used("d:" + n["pc3"], Vector2.ZERO, Vector2.ZERO)
	check(mode.tries.typed().begins_with("192.168.20."), "somebody else is not called that")
	mode.canvas.zoom_to(mode.canvas.zoom * 1.3, mode.canvas.size * 0.5)
	var own: float = mode.canvas.zoom
	mode.tries.put_away()
	equal(mode.canvas.zoom, own, "moved by hand, it stays where it was put")
	mode.canvas.see_all(mode._free_room())


func _what_they_say(n: Dictionary) -> void:
	mode._set_up_try(n["pc3"], Homework.PAGE)
	(mode.tries.find_child("Web", true, false) as CheckBox).button_pressed = true
	mode.tries.send()
	mode.tries.show_step(mode.tries.steps() - 1)
	await wait(0.8)
	mode.tries.tell_why()
	await wait(0.3)
	check(mode.tries.said().contains("R2"), "why is about R2: " + mode.tries.said())
	await shot("why")
	for i: int in 3:
		mode.ask_helpers()
		await wait(0.4)
		check((mode.helpers.said("zeb") + mode.helpers.said("jocke")).contains("R2"), "what was tried is what they talk about")
		await shot("they_say")
	mode.helpers.put_away()
	mode.tries.put_away()
	await wait(0.3)


## The next line is begun while the answers are still coming.
func _typed_ahead(id: String) -> void:
	mode.take_tool("hand")
	mode.open_gear(id)
	await wait(0.4)
	var screen: PcScreen = mode.windows.front_of(id).screen
	screen.focus_console()
	await _keys_of("ping 192.168.10.10\n")
	check(screen.is_busy(), "it is answering")
	await _keys_of("ipconfig\nping 192.168.50.1")
	for i: int in 60:
		if not screen.is_busy() and screen._waiting.is_empty():
			break
		await wait(0.1)
	await wait(0.3)
	check("\n".join(screen._lines).contains("> ipconfig"), "what was typed ahead is done")
	check("\n".join(screen._lines).find("4 sent") < "\n".join(screen._lines).find("> ipconfig"), "after what came before it")
	equal(screen._input.text, "ping 192.168.50.1", "and what has no Enter yet stands there, whole")
	await shot("typed_ahead")
	mode.windows.close()
	await wait(0.3)


func _keys_of(line: String) -> void:
	for letter: String in line:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER if letter == "\n" else OS.find_keycode_from_string(letter.to_upper())
		event.physical_keycode = event.keycode
		event.unicode = 0 if letter == "\n" else letter.unicode_at(0)
		for down: bool in [true, false]:
			event = event.duplicate()
			event.pressed = down
			root.push_input(event)
		await process_frame
