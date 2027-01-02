extends "res://tests/screen_test.gd"
## The start screen, played with the mouse and the keyboard: every control, wrong input, double clicks, Esc, and both ways between it and the game.
## Everything lies in a folder of the test's own.
##
##   godot --audio-driver Dummy --path . --script res://tests/start_smoke.gd -- <folder> 1920x1080 <part>
##
## "controls"  the screen itself, with nothing saved and with many
## "game"      into a playthrough, the pause menu, copies, back, a new one, and from the bed
## "windows"   somebody else has saved the playthrough while it was played: closing, a new name, and staying where one is
## "trouble"   chosen while the card fades, a save the list has not come to, damaged and refused ones, and one from when it was last opened
## "round"     garage, start screen, another playthrough, ten times. Nothing of one is left in the other
## "away"      left from the clinic, the sawmill, the school and the office: the garage of the next game is as it is when it is the only one

const START := "res://game/start/start_screen.tscn"
const CableWay := preload("res://game/cables/cable_way.gd")

var window_size := Vector2i(1920, 1080)
var folder: String
var home: String
var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	home = "user://start_smoke_%d" % OS.get_process_id()
	Playthroughs.keep_in(home)
	GameSettings.path = home + "/settings.cfg"
	DirAccess.make_dir_recursive_absolute(home)
	_run.call_deferred(args[2])


func _run(part: String) -> void:
	match part:
		"controls":
			await _controls()
		"game":
			await _game_and_back()
		"windows":
			await _windows()
		"trouble":
			await _trouble()
		"round":
			await _round()
		"away":
			await _away()
	print("START passed=%d failed=%d" % [passed, failed])
	if current_scene != null:
		current_scene.queue_free()
	await wait(0.3)
	_empty(home)
	quit(1 if failed > 0 else 0)


func _empty(from: String) -> void:
	if not home.begins_with("user://start_smoke_") or not from.begins_with(home):
		return
	for name: String in DirAccess.get_directories_at(from):
		_empty(from.path_join(name))
	for name: String in DirAccess.get_files_at(from):
		DirAccess.remove_absolute(from.path_join(name))
	DirAccess.remove_absolute(from)


# ---------------------------------------------------------------------------

func _controls() -> void:
	print("== nothing saved")
	await _open_start()
	await _paper_holds("with nothing saved")
	check("no Continue and no list when there is nothing", lines() == ["New playthrough", "Settings", "Quit"], str(lines()))
	check("the first line is pointed at", page().pointed_at() == "new")
	await snap("nothing_saved")
	await tap(KEY_DOWN)
	check("down goes to the next one", page().pointed_at() == "settings", page().pointed_at())
	await tap(KEY_ENTER)
	await wait(0.4)
	check("Enter opens the settings", sheet("_settings").is_open and not page().visible)
	await snap("settings")
	await _try_settings()
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("Esc puts them away, and the same line is pointed at", page().visible and page().pointed_at() == "settings")
	await tap(KEY_ESCAPE)
	await wait(0.2)
	check("Esc on the page does nothing", page().visible and is_instance_valid(start()))
	print("== a new one, and thinking better of it")
	await click_line("New playthrough")
	await wait(0.4)
	check("it asks for a name, with one written in", field(sheet("_new")).text == "My firm", field(sheet("_new")).text)
	await snap("new")
	await clear()
	await tap(KEY_ENTER)
	await wait(0.3)
	check("without a name it does not begin", sheet("_new").is_open and has_label(sheet("_new"), "Write a name first."))
	await press(sheet("_new"), "Back")
	await wait(0.3)
	check("Back leads back, and nothing was made", page().visible and Playthroughs.all().is_empty() and not DirAccess.dir_exists_absolute(Playthroughs.root))

	print("== many")
	await _close_start()
	_copy_save("v8_september", Playthroughs.old_save)
	var ids: Dictionary[String, String] = {}
	for name: String in ["Lada Data", "Åsa & Söner i Sandviken, den andra omgången", "Before the sawmill"]:
		ids[name] = Playthroughs.put_down(save_of("v7_july" if name == "Lada Data" else "v10_november"), name)
	await wait(1.1)
	for i: int in 9:
		Playthroughs.put_down(save_of("v5_online"), "Try %d" % (i + 1))
	await wait(1.1)
	var newer: String = Playthroughs.begin("From the other computer")
	_write('{"version": 99, "firm": {}}', Playthroughs.path_of(newer))
	await wait(1.1)
	var broken: String = Playthroughs.begin("Broken")
	_write("{", Playthroughs.path_of(broken))
	var old: String = FileAccess.get_sha256(Playthroughs.old_save)
	await _open_start()
	check("Continue and the list are there", lines().slice(0, 3) == ["Continue", "My playthroughs", "New playthrough"], str(lines()))
	await _paper_holds("with everything on it")
	# The saves are read while the page comes, so it can be filled twice at once.
	page().show_lines([["new", "New playthrough", ""]])
	page().call("_lay_out")
	start().call("_fill_page")
	await _paper_holds("filled twice in one picture")
	check("Continue skips those that cannot be opened", page().lines["continue"].small().begins_with("Try 9"), page().lines["continue"].small())
	check("and says when it is in the game, and the money", page().lines["continue"].small().contains("2008") and page().lines["continue"].small().contains("kr"))
	await snap("many")
	await click_line("My playthroughs")
	await wait(0.5)
	var list: PlaythroughsSheet = sheet("_list") as PlaythroughsSheet
	check("the list is open with the whole of it", list.is_open and rows().size() == 15, str(rows().size()))
	check("the one played last is chosen", list.chosen() == broken, "%s, not %s" % [list.chosen(), broken])
	check("a broken one says so and has no Open", has_label(list, "damaged") and find_button(list, "Open it") == null and find_button(list, "Make a copy") == null)
	await tap(KEY_ENTER)
	await wait(0.2)
	check("Enter on it opens nothing", is_instance_valid(start()) and list.is_open and not SceneChange.is_on(self))
	await tap(KEY_DOWN)
	check("down chooses the next one", list.chosen() == newer and has_label(list, "newer version"))
	await snap("list_newer")
	for i: int in 13:
		await tap(KEY_DOWN)
	check("the last one is the one from before", list.chosen() == Playthroughs.FIRST, list.chosen())
	check("with what is in it", has_label(list, "Norrbo Data") and has_label(list, "25 September 2008") and has_label(list, "15 002 kr".replace(" ", "\u00a0")))
	await snap("list")

	print("== another name")
	await press(list, "Another name")
	check("the name is there to be changed", field(list).text == "Norrbo Data" and field(list).has_focus())
	await clear()
	await press(list, "Use this name")
	check("not without a name", has_label(list, "Write a name first."))
	await tap(KEY_ESCAPE)
	check("Esc backs out of the question, and the list stays", list.is_open and field(list) == null)
	await wait(0.5)
	await press(list, "Another name")
	await clear()
	await write("Norrbo, the real one")
	await tap(KEY_ENTER)
	await wait(0.3)
	check("it has the new name", list.chosen() == Playthroughs.FIRST and has_label(list, "Norrbo, the real one"))
	print("== a copy")
	await wait(0.5)
	await press(list, "Make a copy")
	check("a name for it is written in", field(list).text == "Norrbo, the real one, copy", field(list).text)
	await snap("copy")
	var at: Vector2 = centre_of(find_button(list, "Make the copy"))
	await mouse(at)
	await mouse(at)
	await wait(0.6)
	check("one copy, also with a double click", rows().size() == 16, str(rows().size()))
	check("the copy is the one that is chosen", list.chosen() != Playthroughs.FIRST and has_label(list, "Norrbo, the real one, copy"))
	print("== throwing away")
	var copy: String = list.chosen()
	await press(list, "Throw it away")
	await wait(0.2)
	check("it asks first, by name", has_label(list, "Throw away \"Norrbo, the real one, copy\"?"))
	await snap("throw_away")
	await tap(KEY_ENTER)
	await wait(0.3)
	check("the first answer is to keep it", rows().size() == 16 and list.chosen() == copy)
	await press(list, "Throw it away")
	await wait(0.6)
	at = centre_of(find_button(list, "Throw it away"))
	await mouse(at)
	await mouse(at)
	await wait(0.6)
	check("one is gone, also with a double click", rows().size() == 15 and DirAccess.dir_exists_absolute(Playthroughs.thrown_away.path_join(copy)))
	var held: FileAccess = FileAccess.open(Playthroughs.path_of(ids["Lada Data"]), FileAccess.READ)
	await _choose_row("Lada Data")
	await press(list, "Throw it away")
	await wait(0.6)
	await press(list, "Throw it away")
	await wait(0.3)
	check("one that is held stays, and it says why", rows().size() == 15 and has_label(list, "another program is using the file"))
	await snap("held")
	held.close()
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("Esc leads back to the page", page().visible and page().pointed_at() == "list")
	check("the old save has not been touched", FileAccess.get_sha256(Playthroughs.old_save) == old)
	check("no network mode while there is none", StartScreen.has_network_mode() or not lines().has("Network mode"))
	print("== the last one")
	for entry: Dictionary in Playthroughs.all():
		if str(entry["id"]) != broken:
			Playthroughs.throw_away(str(entry["id"]))
	await _close_start()
	await _open_start()
	check("with only a broken one there is a list and no Continue", lines()[0] == "My playthroughs", str(lines()))
	await click_line("My playthroughs")
	await wait(0.5)
	await press(sheet("_list"), "Throw it away")
	await wait(0.6)
	await press(sheet("_list"), "Throw it away")
	await wait(0.6)
	check("when the last one goes, the page is back without the list", page().visible and lines()[0] == "New playthrough", str(lines()))


## Every line lies on the paper, and not under it.
func _paper_holds(when: String) -> void:
	await process_frame
	await process_frame
	var paper: Control = page().get("_paper") as Control
	var under: float = 0.0
	for line: StartLine in page().lines.values():
		under = maxf(under, (paper.get_global_transform().affine_inverse() * (line.get_global_transform() * line.size)).y)
	check("the paper holds all the lines, " + when, under > 0.0 and under <= paper.size.y, "%.0f of %.0f" % [under, paper.size.y])


func _try_settings() -> void:
	var settings: Sheet = sheet("_settings")
	for preset: String in ["Low", "Medium", "High"]:
		await press(settings, preset)
		check("the level is %s" % preset, GameSettings.graphics_preset == preset and has_label(settings, "In use: " + preset))
	await press(settings, "Half")
	check("half as sharp", is_equal_approx(GameSettings.sharpness, 0.5) or GameSettings.sharpness < 0.6)
	await press(settings, "High")
	var sliders: Array[Node] = settings.find_children("*", "HSlider", true, false)
	(sliders[1] as HSlider).value = 0.0
	check("silent", AudioServer.is_bus_mute(0) and has_label(settings, "off"))
	(sliders[1] as HSlider).value = 0.8
	(sliders[0] as HSlider).value = 1.5
	check("the mouse", is_equal_approx(GameSettings.mouse_sensitivity, 1.5))
	for node: Node in settings.find_children("*", "CheckBox", true, false):
		if (node as CheckBox).text.begins_with("Show where"):
			var was: bool = GameSettings.guidance
			await mouse(centre_of(node as Control))
			check("the marks can be turned off here", GameSettings.guidance != was)
			await mouse(centre_of(node as Control))
	var file := ConfigFile.new()
	check("and it is on the disk", file.load(GameSettings.path) == OK and is_equal_approx(float(file.get_value("settings", "mouse_sensitivity")), 1.5))


# ---------------------------------------------------------------------------

func _game_and_back() -> void:
	_copy_save("v8_september", Playthroughs.old_save)
	var other: String = Playthroughs.put_down(save_of("v5_online"), "The other one")
	Playthroughs.opened(Playthroughs.FIRST)
	await wait(1.1)
	Playthroughs.opened(Playthroughs.FIRST)
	var other_was: String = FileAccess.get_sha256(Playthroughs.path_of(other))
	print("== Continue")
	await _open_start()
	check("Continue is the one played last", page().lines["continue"].small().begins_with("Norrbo Data"), page().lines["continue"].small())
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check("one press is enough", await _in_the_game())
	check("it is that one", int(firm()["day"]) == 241 and str(GarageGame.save_path) == Playthroughs.old_save)
	await snap("in_the_game")
	print("== the pause menu")
	await _open_menu()
	check("no Start over", find_button(menu(), "Start over") == null)
	await snap("pause")
	await press(menu(), "Save now")
	await wait(0.3)
	check("saved", has_label(menu(), "Last saved at"))
	await press(menu(), "Save a copy with a name")
	await wait(0.3)
	check("a name is written in", field(menu()).text == "Norrbo Data, copy", field(menu()).text)
	await snap("pause_copy")
	await clear()
	await tap(KEY_ENTER)
	await wait(0.6)
	check("not without a name", has_label(menu(), "Write a name first."))
	await tap(KEY_ESCAPE)
	await wait(0.2)
	check("Esc puts the question away and not the menu", menu().is_open and field(menu()) == null)
	await press(menu(), "Save a copy with a name")
	await clear()
	await write("Before I tried")
	var send: Vector2 = centre_of(find_button(menu(), "Save the copy"))
	await mouse(send)
	await mouse(send)
	await wait(0.6)
	check("one copy, and it says where", Playthroughs.all().size() == 3 and has_label(menu(), "Before I tried"), str(Playthroughs.all().size()))
	check("the player is still in the same one", GarageGame.save_path == Playthroughs.old_save and int(firm()["day"]) == 241)
	await snap("pause_copied")
	print("== leaving while it cannot be saved")
	var held: FileAccess = FileAccess.open(Playthroughs.old_save, FileAccess.READ)
	host().submit(NoteSeenCommand.new("something_done"))  # with nothing done there is nothing to save, and nobody is asked
	await press(menu(), "To the start screen")
	await wait(2.0)
	check("it says so and stays", menu().is_open and has_label(menu(), "is lost") and not SceneChange.is_on(self))
	await snap("cannot_save")
	await press(menu(), "Stay here")
	await wait(0.3)
	check("staying leads back to the menu", menu().is_open and find_button(menu(), "To the start screen") != null)
	held.close()
	var day_was: int = int(firm()["day"])
	await wait(0.5)
	print("== to the start screen")
	await press(menu(), "To the start screen")
	check("there", await _at_the_start())
	check("the mouse is free", not Pointer.is_held())
	check("with the one that was played on top", page().lines["continue"].small().begins_with("Norrbo Data"), page().lines["continue"].small())
	check("the save is whole", int(((SaveFile.look(Playthroughs.old_save)["data"] as Dictionary)["firm"] as Dictionary)["day"]) == day_was)
	await snap("back")
	print("== another one, from the list with two clicks")
	await click_line("My playthroughs")
	await wait(0.5)
	await _choose_row("The other one")
	await press(sheet("_list"), "Open it")
	check("in the other one", await _in_the_game() and int(firm()["day"]) == 15 and GarageGame.save_path == Playthroughs.path_of(other), str(firm()["day"]))
	check("where nothing of the first is seen", (game().get("_places") as Places).is_garage())
	print("== a new one")
	await _open_menu()
	await press(menu(), "To the start screen")
	check("back again", await _at_the_start())
	var first_was: String = FileAccess.get_sha256(Playthroughs.old_save)
	other_was = FileAccess.get_sha256(Playthroughs.path_of(other))
	await click_line("New playthrough")
	await wait(0.4)
	await clear()
	await write("Third time")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check("begun once", await _in_the_game() and Playthroughs.all().size() == 4, str(Playthroughs.all().size()))
	check("it begins with the owner's note", bool(game().get("_intro_up")) and (game().get("_paper_sheet") as Sheet).is_open)
	await snap("new_game")
	check("nothing is saved before anything has been done", not FileAccess.file_exists(GarageGame.save_path))
	(game().get("_paper_sheet") as Sheet).close_sheet()
	await wait(2.0)
	host().submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	await wait(3.0)
	check("then it saves by itself", FileAccess.file_exists(GarageGame.save_path))
	check("the others are as they were", FileAccess.get_sha256(Playthroughs.old_save) == first_was and FileAccess.get_sha256(Playthroughs.path_of(other)) == other_was)
	await _open_menu()
	await press(menu(), "To the start screen")
	check("back once more", await _at_the_start())
	check("the new one is on top, with its money", page().lines["continue"].small().begins_with("Third time") and page().lines["continue"].small().contains("8\u00a0000"), page().lines["continue"].small())
	print("== from bed")
	var bed: String = Playthroughs.put_down(save_of("v5_night_villa"), "Night")
	await _close_start()
	await _open_start()
	await click_line("My playthroughs")
	await wait(0.5)
	await _choose_row("Night")
	await press(sheet("_list"), "Open it")
	check("in the night", await _in_the_game() and GarageGame.save_path == Playthroughs.path_of(bed))
	(game().get("_evenings") as Evenings).call("_wake_in_bed")
	check("in bed", await until(func() -> bool: return game().get("_bed") != null and (game().get("_bed") as BedroomRoom).phase == BedroomRoom.Phase.RINGING, 30.0))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("Esc opens the menu there", menu().is_open)
	await press(menu(), "To the start screen")
	check("and it leads to the start screen from bed too", await _at_the_start())
	await wait(3.0)
	check("where it is quiet afterwards", page().visible)
	print("== Quit")
	check("Quit is there", lines()[-1] == "Quit")


# ---------------------------------------------------------------------------

## The other window is the same code with a memory of its own.
func _windows() -> void:
	_copy_save("v8_september", Playthroughs.old_save)
	var path: String = Playthroughs.old_save
	var was: String = FileAccess.get_sha256(path)
	var other := GDScript.new()
	other.source_code = (load("res://net/save_file.gd") as GDScript).source_code.replace("class_name SaveFile\n", "")
	other.reload()
	print("== opened and closed, and nothing done")
	await _open_start()
	start().play(Playthroughs.FIRST)
	check("in the game", await _in_the_game())
	await wait(3.0)
	auto_accept_quit = true  # or the test would end here
	game().notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check("an old save is as it was, to the byte", FileAccess.get_sha256(path) == was)
	print("== the other window plays on")
	var theirs: Dictionary = other.call("read", path) as Dictionary
	var there := GameHost.new(1)
	there.load_save(theirs)
	there.submit(EndDayCommand.new())
	check("the other one saves", bool(other.call("write", there.to_save(), path)))
	var sum: String = FileAccess.get_sha256(path)
	game().notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check("this one is closed and writes nothing", FileAccess.get_sha256(path) == sum)
	auto_accept_quit = false
	host().submit(NoteSeenCommand.new("somebody_was_here"))
	await wait(3.0)
	check("something is done here, and it is not saved over the other", FileAccess.get_sha256(path) == sum)
	check("the player is told, and what to press", root.find_children("*", "Label", true, false).any(func(label: Node) -> bool:
		return (label as Label).is_visible_in_tree() and (label as Label).text.contains("somewhere else") and (label as Label).text.contains("Press Esc")))
	await snap("others_told")
	game().notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await wait(0.8)
	check("closing the window asks", menu().is_open and has_label(menu(), "somewhere else") and has_label(menu(), "is lost") and find_button(menu(), "Leave without saving") != null)
	check("it is said once", menu().find_children("*", "Label", true, false).filter(func(label: Node) -> bool: return (label as Label).is_visible_in_tree() and (label as Label).text.contains("somewhere else")).size() == 1)
	check("the paper is on the screen", root.get_visible_rect().encloses((menu().get("_paper") as Control).get_global_rect()), str((menu().get("_paper") as Control).get_global_rect()))
	await snap("others_closing")
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("Esc is staying", menu().is_open and find_button(menu(), "Leave without saving") == null)
	await press(menu(), "Save now")
	await wait(0.6)
	check("saving asks what to do, and not about leaving", find_button(menu(), "Save mine here") != null and find_button(menu(), "Leave without saving") == null)
	print("== a new name")
	await press(menu(), "Save mine with a new name")
	await wait(0.6)
	check("a name is written in", field(menu()) != null and field(menu()).text == "Norrbo Data, copy")
	await snap("others_name")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("Esc leads back to the question", find_button(menu(), "Save mine here") != null and field(menu()) == null)
	await press(menu(), "Save mine with a new name")
	await clear()
	await write("Mine")
	await wait(0.5)  # an Enter in the same moment as the click would be the end of a double click
	await tap(KEY_ENTER)
	await wait(0.6)
	check("it says where one is now", has_label(menu(), "\"Mine\"") and has_label(menu(), "go on in that one") and find_button(menu(), "Save mine here") == null)
	check("the other one is as it was", FileAccess.get_sha256(path) == sum)
	check("and this one is another one", GarageGame.save_path != path and Playthroughs.name_at(GarageGame.save_path) == "Mine", GarageGame.save_path)
	var mine: String = GarageGame.save_path
	await wait(0.5)
	await press(menu(), "Resume")
	host().submit(ConnectCableCommand.new("pc2/eth0", "switch/8"))
	host().submit(NoteSeenCommand.new("and_here"))
	await wait(3.0)
	check("which saves by itself", FileAccess.get_file_as_string(mine).contains("and_here") and FileAccess.get_sha256(path) == sum)
	print("== mine stays here")
	other.call("read", mine)
	check("the other one is there too", bool(other.call("write", there.to_save(), mine)))
	sum = FileAccess.get_sha256(mine)
	host().submit(NoteSeenCommand.new("a_third_time"))
	await _open_menu()
	await press(menu(), "To the start screen")
	await wait(0.6)
	check("leaving asks", menu().is_open and find_button(menu(), "Save mine here") != null)
	var here: Vector2 = centre_of(find_button(menu(), "Save mine here"))
	await wait(0.5)
	await mouse(here)
	await mouse(here)
	check("and then it goes where one was going", await _at_the_start())
	check("mine is under its name", FileAccess.get_file_as_string(mine).contains("a_third_time"))
	var kept: Array = Playthroughs.all().filter(func(entry: Dictionary) -> bool: return str(entry["name"]) == "Mine, the other one")
	check("and the other one has its own, to the byte", kept.size() == 1 and FileAccess.get_sha256(Playthroughs.path_of(str(kept[0]["id"]))) == sum, str(kept.size()))


func _trouble() -> void:
	_copy_save("v10_november", Playthroughs.old_save)
	print("== chosen while the card fades")
	await _open_start()
	var calendar: Node3D = start().get("_bench").find_child("WallCalendar", true, false) as Node3D
	check("the calendar shows the month of the one under Continue", int(calendar.get("year")) == 2008 and int(calendar.get("month")) == 11, "%s %s" % [calendar.get("year"), calendar.get("month")])
	await snap("calendar")
	start().play(Playthroughs.FIRST)
	check("in the game", await _in_the_game())
	game()._to_the_start_screen()
	await until(func() -> bool: return current_scene is StartScreen and page() != null and page().visible, 30.0)
	while is_instance_valid(start()) and not bool(start().get("_is_leaving")):
		await tap(KEY_ENTER)
	check("Enter was taken while the card was there", SceneChange.is_on(self))
	check("and it leads into the game", await until(func() -> bool: return current_scene is GarageGame and not SceneChange.is_on(self), 40.0))
	if start() != null:
		await _close_start()
		await _open_start()
	else:
		game()._to_the_start_screen()
		await until(func() -> bool: return current_scene is StartScreen and page() != null and page().visible, 30.0)
	start().call("_on_begin", "While it fades")
	check("a new one begins too", await until(func() -> bool: return current_scene is GarageGame and not SceneChange.is_on(self), 40.0) and bool(game().get("_intro_up")))
	if game() != null:
		(game().get("_paper_sheet") as Sheet).close_sheet()
		await wait(0.3)
	print("== the list has not come to it yet")
	var newer: String = Playthroughs.begin("Newer")
	var save: Dictionary = save_of("v10_november")
	save["version"] = 99
	_write(JSON.stringify(save), Playthroughs.path_of(newer))
	var refused: String = Playthroughs.begin("Refused")
	save["version"] = 10
	(save["devices"] as Dictionary).erase("switch")
	_write(JSON.stringify(save), Playthroughs.path_of(refused))
	for id: String in [newer, refused]:
		var path: String = Playthroughs.path_of(id)
		var was: String = FileAccess.get_sha256(path)
		if game() != null:
			game()._to_the_start_screen()
			await _at_the_start()
		else:
			await _close_start()
			await _open_start()
		start().call("_finish_looking")
		for entry: Dictionary in start().get("_entries"):
			if str(entry["id"]) == id:
				entry["is_sure"] = false
				entry["how"] = "held"
		start().play(id)
		await wait(1.0)
		var is_told: bool = await until(func() -> bool: return current_scene is StartScreen and not SceneChange.is_on(self) and sheet("_list") != null and sheet("_list").is_open, 15.0)
		var name: String = Playthroughs.name_at(path)
		check(name + ": the start screen, with the list open at it", is_told and (sheet("_list") as PlaythroughsSheet).chosen() == id)
		if is_told:
			check(name + ": and why", has_label(sheet("_list"), "newer version" if id == newer else "can't go on"))
			check(name + ": there is nothing to open", find_button(sheet("_list"), "Open it") == null)
			await snap("sent_back_" + name.to_lower())
		check(name + ": the file is where it was", FileAccess.get_sha256(path) == was and not FileAccess.file_exists(path.get_base_dir().path_join("save_broken.json")))
	print("== the old save is damaged, and the one before it")
	await _to_a_fresh_start()
	start().play(Playthroughs.FIRST)
	check("opened once more", await _in_the_game())
	host().submit(NoteSeenCommand.new("something_done"))
	await wait(3.0)
	game()._to_the_start_screen()
	await _at_the_start()
	for end: String in ["", ".old"]:
		_write("{ half of it", Playthroughs.old_save + end)
	await _to_a_fresh_start()
	await click_line("My playthroughs")
	await wait(1.0)
	await _choose_row(Playthroughs.name_at(Playthroughs.old_save))
	check("there is one from when it was opened", has_label(sheet("_list"), "when you last opened this playthrough") and find_button(sheet("_list"), "Open it") == null)
	await snap("opened_offered")
	await press(sheet("_list"), "Open that one")
	check("and it is played", await _in_the_game() and int(firm()["day"]) == 301 and GarageGame.save_path == Playthroughs.old_save)
	check("beside the old save lies nothing new", Array(DirAccess.get_files_at(home)).filter(func(file: String) -> bool: return file.begins_with("save")) == ["save.json"], str(DirAccess.get_files_at(home)))


## The start screen as after starting the program.
func _to_a_fresh_start() -> void:
	if current_scene is GarageGame:
		game()._to_the_start_screen()
		await _at_the_start()
	await _close_start()
	await _open_start()


func _round() -> void:
	_copy_save("v10_november", Playthroughs.old_save)
	var other: String = Playthroughs.put_down(save_of("v5_online"), "Early")
	var first_look: Dictionary = {}
	var known: Dictionary = {}
	var memory: PackedFloat64Array = PackedFloat64Array()
	var nodes: PackedInt32Array = PackedInt32Array()
	var on_the_card: PackedFloat64Array = PackedFloat64Array()
	for turn: int in 10:
		await _open_start(turn == 0)
		var id: String = Playthroughs.FIRST if turn % 2 == 0 else other
		start().play(id)
		var is_in: bool = await _in_the_game()
		check("round %d: in" % (turn + 1), is_in)
		await wait(0.5)
		var seen: Dictionary = _what_is_seen()
		if first_look.has(id):
			# A lamp that blinks can be out just now. What belongs to another playthrough does not go away by waiting.
			for again: int in 12:
				if seen == first_look[id]:
					break
				await wait(0.25)
				seen = _what_is_seen()
			var differs := PackedStringArray()
			for key: String in seen:
				if seen[key] != (first_look[id] as Dictionary)[key]:
					differs.append("%s: %s, and %s the first time" % [key, seen[key], (first_look[id] as Dictionary)[key]])
			check("round %d: the same as the first time" % (turn + 1), differs.is_empty(), "\n   ".join(differs))
		else:
			first_look[id] = seen
		var parts: Dictionary[String, WeakRef] = {}
		_find_parts(game(), "", parts, {})
		game()._to_the_start_screen()
		check("round %d: back" % (turn + 1), await _at_the_start())
		await wait(0.5)
		var left := PackedStringArray()
		for path: String in parts:
			if parts[path].get_ref() != null:
				left.append(path)
		check("round %d: nothing of it is left (%d parts)" % [turn + 1, parts.size()], left.is_empty(), ", ".join(left).left(1500))
		var alone: PackedStringArray = PackedStringArray()
		for id_of: int in Node.get_orphan_node_ids():
			if not known.has(id_of):
				known[id_of] = true
				var node: Node = instance_from_id(id_of) as Node
				if node.get_parent() == null:
					alone.append("%s %s %s" % [node.get_class(), node.name, (node.get_script() as Script).resource_path if node.get_script() != null else ""])
		if turn > 0 and not alone.is_empty() and turn < 4:
			print("     new without a parent: ", ", ".join(alone).left(600))
		memory.append(float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0)
		nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		on_the_card.append(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0)
		print("     round %d: %.1f MB, %d nodes, %d without a parent, %d objects, video %.0f MB (pictures %.0f, buffers %.0f), %d resources" % [turn + 1, memory[-1], nodes[-1], int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_COUNT)), float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0,
				float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0, float(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)) / 1048576.0,
				int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
	check("no more nodes in the end than after the first two", nodes[-1] <= nodes[1] + 5, str(nodes))
	check("nor on the graphics card", on_the_card[-1] - on_the_card[1] < 20.0, str(on_the_card))
	check("and no more memory", memory[-1] - memory[3] < 12.0, str(memory))


func _away() -> void:
	var home_again := GameHost.new(1)
	check("the save loads, and the player drives to the garage", home_again.load_save(SaveFile.migrate(save_of("v10_november"))) and bool(home_again.submit(GoCommand.new("garage"))["ok"]))
	_write(JSON.stringify(home_again.to_save()), Playthroughs.old_save)
	var ids: Dictionary[String, String] = {}
	for place: String in ["clinic", "mill", "school", "office"]:
		var there := GameHost.new(1)
		check("the save for the %s loads" % place, there.load_save(SaveFile.migrate(save_of("v10_november"))))
		var reply: Dictionary = there.submit(GoCommand.new(place))
		if bool(reply["ok"]):
			ids[place] = Playthroughs.put_down(there.to_save(), "In the " + place)
		else:
			print("     nobody is let in at the %s that evening: %s" % [place, reply["code"]])
	check("there are places to leave from", ids.size() >= 2, str(ids.keys()))
	await _open_start()
	start().play(Playthroughs.FIRST)
	check("the garage, before anything else", await _in_the_game())
	await wait(1.0)
	var first: Dictionary = _what_is_seen()
	var ways: Dictionary = _how_cables_hang()
	check("it is the garage, with cables", str(first["place"]) == "garage" and not ways.is_empty(), "%s, %d" % [first["place"], ways.size()])
	game()._to_the_start_screen()
	await _at_the_start()
	for place: String in ids:
		start().play(ids[place])
		check("%s: in" % place, await _in_the_game())
		await until(func() -> bool: return (game().get("_places") as Places).at == place and (game().get("_places") as Places).play() != null, 30.0)
		await wait(1.0)
		print("     %s: %d holes, %d gates, %d surfaces" % [place, CableMath.holes.size(), CableMath.gates.size(), CableMath.surfaces.size()])
		game()._to_the_start_screen()
		check("%s: back at the start screen" % place, await _at_the_start())
		start().play(Playthroughs.FIRST)
		check("%s: and into the garage" % place, await _in_the_game())
		await wait(1.0)
		var seen: Dictionary = _what_is_seen()
		for again: int in 12:
			if seen == first:
				break
			await wait(0.25)
			seen = _what_is_seen()
		var differs := PackedStringArray()
		for key: String in seen:
			if seen[key] != first[key]:
				differs.append("%s: %s, and %s without it" % [key, seen[key], first[key]])
		check("after the %s the garage is as it was" % place, differs.is_empty(), "\n   ".join(differs))
		var now: Dictionary = _how_cables_hang()
		var moved: Array = ways.keys().filter(func(id: Variant) -> bool: return not now.has(id) or now[id] != ways[id])
		check("after the %s its cables hang as they did" % place, moved.is_empty(), str(moved))
		game()._to_the_start_screen()
		await _at_the_start()


## The way of each cable as it is worked out now, whatever was drawn before: {id: points}.
func _how_cables_hang() -> Dictionary:
	var out: Dictionary = {}
	var cables: Dictionary = game().get("_cables") as Dictionary
	for id: Variant in cables:
		var mesh: Node3D = cables[id] as Node3D
		var boxes: Array = []
		for part: Node in mesh.find_children("*", "MeshInstance3D", true, false):
			if (part as MeshInstance3D).mesh != null:
				boxes.append(str((part as MeshInstance3D).mesh.get_aabb().size.snappedf(0.01)))
		out[id] = str(boxes)
	return out


## Everything a playthrough is made of that nobody frees by hand, by where it stands. What is held in a circle is never let go.
func _find_parts(of: Object, path: String, out: Dictionary[String, WeakRef], seen: Dictionary) -> void:
	if of == null or seen.has(of.get_instance_id()) or path.count("/") > 5:
		return
	seen[of.get_instance_id()] = true
	if of is RefCounted:
		out[path] = weakref(of)
	for property: Dictionary in of.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = of.get(str(property["name"]))
		var inside: Array = (value as Array) if value is Array else (value as Dictionary).values() if value is Dictionary else [value]
		for thing: Variant in inside:
			if typeof(thing) == TYPE_OBJECT and is_instance_valid(thing) and (thing as Object).get_script() != null:
				_find_parts(thing as Object, path + "/" + str(property["name"]), out, seen)


## What the player would see and hear of a playthrough, in numbers.
func _what_is_seen() -> Dictionary:
	var cables: Dictionary = game().get("_cables") as Dictionary
	var shown: int = 0
	for node: Node in game().find_children("*", "GeometryInstance3D", true, false):
		shown += int((node as Node3D).is_visible_in_tree())
	return {
		"day": int(firm()["day"]), "money": int(firm()["money"]), "place": (game().get("_places") as Places).at, "step": str(game().get("_guide_step")),
		"cables": cables.size(), "state": JSON.stringify(host().get_state()).md5_text(), "things in sight": shown,
		"first snow": SeasonLight.first_snow, "surfaces": CableMath.surfaces.size(), "holes": CableMath.holes.size(), "gates": CableMath.gates.size(), "cases": CableMath.cases.size(), "fronts": CableMath.fronts.size(), "walls for a fibre": CableMath.fibre_walls.size(), "drops": CableMath.drops.size(),
		"floors": CableWay.floors.size(), "ways": CableWay.things.size(), "dark in the arms": snappedf(InArms.dark, 0.01), "lamp shadows": LampShadows.level,
		"lamps on the devices": snappedf(DeviceView._lit_green.emission_energy_multiplier, 0.01) if DeviceView._lit_green != null else -1.0,
		"paused": paused, "time": Engine.time_scale, "mute": AudioServer.is_bus_mute(0),
	}


# ---------------------------------------------------------------------------

func _open_start(is_new: bool = true) -> void:
	if not is_new:
		return
	var scene: Node = (load(START) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await until(func() -> bool: return page() != null and page().visible, 10.0)
	await wait(0.2)


func _close_start() -> void:
	current_scene.queue_free()
	await wait(0.2)


func start() -> StartScreen:
	return current_scene as StartScreen


func game() -> GarageGame:
	return current_scene as GarageGame


func host() -> GameHost:
	return game().get("_host") as GameHost


func firm() -> Dictionary:
	return host().get_state()["firm"] as Dictionary


func menu() -> PauseMenu:
	return game().get("_pause") as PauseMenu


func page() -> StartPage:
	return start().get("_page") as StartPage if start() != null else null


func sheet(member: String) -> Sheet:
	return start().get(member) as Sheet


func _in_the_game() -> bool:
	return await until(func() -> bool: return current_scene is GarageGame and not SceneChange.is_on(self), 60.0)


func _at_the_start() -> bool:
	return await until(func() -> bool: return current_scene is StartScreen and not SceneChange.is_on(self) and page().visible, 30.0)


func _open_menu() -> void:
	await until(func() -> bool: return not bool(game().get("_day_busy")) and game().get("_open_sheet") == null, 20.0)
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("Esc opens the menu", menu().is_open)


func lines() -> Array:
	return page().lines.values().map(func(line: StartLine) -> String: return line.words())


func rows() -> Dictionary:
	return sheet("_list").get("_rows") as Dictionary


func click_line(words: String) -> void:
	for line: StartLine in page().lines.values():
		if line.words() == words:
			await mouse(centre_of(line))
			return
	check("found the line " + words, false)


func _choose_row(name: String) -> void:
	for entry: Dictionary in sheet("_list").get("_entries"):
		if str(entry["name"]) == name:
			(rows()[str(entry["id"])] as Control).grab_focus()
			await wait(0.3)
			await mouse(centre_of(rows()[str(entry["id"])] as Control))
			await wait(0.5)
			return
	check("found the row " + name, false)


func save_of(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % file)) as Dictionary


func _copy_save(file: String, to: String) -> void:
	_write(FileAccess.get_file_as_string("res://tests/saves/%s.json" % file), to)


func _write(text: String, to: String) -> void:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func check(what: String, ok: bool, more: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", what, "" if ok or more == "" else ": " + more])


func wait(seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func until(ready: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(ready.call()):
			return true
		await process_frame
	return false


func snap(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await wait(0.4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func tap(code: Key, with_ctrl: bool = false) -> void:
	for is_down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = is_down
		key.ctrl_pressed = with_ctrl
		Input.parse_input_event(key)
		await process_frame
	await process_frame


func write(text: String) -> void:
	for letter: String in text:
		var key := InputEventKey.new()
		key.unicode = letter.unicode_at(0)
		key.keycode = OS.find_keycode_from_string(letter.to_upper())
		key.pressed = true
		Input.parse_input_event(key)
		await process_frame
		key = key.duplicate() as InputEventKey
		key.pressed = false
		Input.parse_input_event(key)
		await process_frame


func clear() -> void:
	await tap(KEY_A, true)
	await tap(KEY_BACKSPACE)


## At a place on the canvas.
func mouse(at: Vector2) -> void:
	var on_screen: Vector2 = root.get_final_transform() * at
	var motion := InputEventMouseMotion.new()
	motion.position = on_screen
	motion.global_position = on_screen
	Input.parse_input_event(motion)
	await process_frame
	for is_down: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = on_screen
		button.global_position = on_screen
		button.pressed = is_down
		Input.parse_input_event(button)
		await process_frame
	await process_frame


func centre_of(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func press(on: Sheet, text: String) -> void:
	var button: Button = find_button(on, text)
	if button == null:
		check("found the button " + text, false)
		return
	await mouse(centre_of(button))
	await process_frame


func find_button(on: Sheet, text: String) -> Button:
	for node: Node in on.find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node as Button
	return null


func field(on: Sheet) -> LineEdit:
	for node: Node in on.find_children("*", "LineEdit", true, false):
		if (node as LineEdit).is_visible_in_tree():
			return node as LineEdit
	return null


func has_label(on: Sheet, text: String) -> bool:
	return on.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return (label as Label).is_visible_in_tree() and (label as Label).text.contains(text))
