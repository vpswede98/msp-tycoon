extends "res://tests/play_through.gd"
## What the player reads when the saved game cannot be read or written, in the situations where it comes: does it fit, does it cover
## something that is needed, is there time to read it, and how often does it come. Every save it uses is in a folder of its own.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/save_words.gd
##   godot --audio-driver Dummy --path . --script res://tests/save_words.gd -- <folder for screenshots> 1920x1080 words

const LONG_LINE := "Fine. Now see if you can reach me. Ping asks a machine if it's there. In the command prompt, type ping and my address. It is on the yellow note."

var _held: int = -1
var _sum: String = ""
var hud: Hud


func _run() -> void:
	await wait(0.5)
	await stop_game()
	if mode == "leave":
		await _leave()
		return
	await _at_the_start("earlier", "opened the one before it")
	await _at_the_start("newer_and_before", "opened the one before it")
	_empty()
	_put(SAVE, "{ half of a sa")
	await _sent_back("a broken save", "damaged")
	_put(SAVE, JSON.stringify({"version": 999, "day": 3}))
	await _sent_back("one from a newer game", "newer version")
	await _locked()
	await _while_playing()
	await _in_the_night()
	await _at_the_hooks()
	print("SAVE_WORDS passed=%d failed=%d" % [passed, failed])
	_empty()
	DirAccess.remove_absolute(SAVE_DIR)
	DirAccess.remove_absolute(GameSettings.path)
	quit(1 if failed > 0 else 0)


func _empty() -> void:
	if not SAVE_DIR.begins_with("user://play_through_save_"):
		return
	for file: String in DirAccess.get_files_at(SAVE_DIR):
		DirAccess.remove_absolute(SAVE_DIR.path_join(file))


func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _good() -> void:
	var first := GameHost.new(2008)
	first.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	SaveFile.write(first.to_save(), SAVE)


func _open() -> void:
	await start_game()
	hud = game.get("_hud") as Hud
	# The papers that explain the screen to a beginner have been read.
	for which: String in ["jocke", "step", "marks", "note"]:
		(game.get("_host") as GameHost).submit(NoteSeenCommand.new("look_" + which))


func _words() -> String:
	return (hud.get("_line_label") as Label).text


func _strip() -> Control:
	return hud.get("_line") as Control


## True when this can be read on the screen now.
func _is_read(part: String) -> bool:
	var card: Control = game.get("_day_card") as Control
	return _words().contains(part) and _strip().is_visible_in_tree() and _strip().modulate.a > 0.9 and not (card.visible and card.modulate.a > 0.3)


## Seconds that it can be read in all, until it has been away for two.
func _seconds_read(part: String, longest: float = 40.0) -> float:
	var out: float = 0.0
	var away: float = 0.0
	var all: float = 0.0
	while away < 2.0 and all < longest:
		await process_frame
		var delta: float = root.get_process_delta_time()
		all += delta
		if _is_read(part):
			out += delta
			away = 0.0
		else:
			away += delta
	return out


## Nothing of it is outside, and it lies on nothing that is read at the same time.
func _fits(what: String, over: Array[Control] = []) -> void:
	await wait(0.2)
	var strip: Rect2 = _strip().get_global_rect()
	check(what + ": it is inside the screen", hud.get_viewport_rect().encloses(strip), str(strip))
	var label := hud.get("_line_label") as Label
	check(what + ": every row is there", label.get_visible_line_count() == label.get_line_count() and label.get_line_count() <= 4, "%d rows" % label.get_line_count())
	for name: String in ["_card", "_sticky", "_speech", "_note"]:
		var other: Control = hud.get(name) as Control
		if other.is_visible_in_tree() and other.modulate.a > 0.1:
			check("%s: it does not lie on %s" % [what, name], not strip.intersects(other.get_global_rect()), "%s %s" % [strip, other.get_global_rect()])
	check(what + ": the middle of the view is free", not strip.has_point(hud.get_viewport_rect().size * 0.5))
	for other: Control in over:
		check("%s: it does not lie on %s" % [what, other.name], not strip.intersects(other.get_global_rect()), "%s %s" % [strip, other.get_global_rect()])


func _enough(what: String, seconds: float, text: String) -> void:
	var needed: float = Hud.reading_time(text) * 0.9
	check(what + ": there is time to read it", seconds >= needed, "%.1f s, and %.1f s is what Jocke's lines get" % [seconds, needed])


func _at_the_start(kind: String, part: String) -> void:
	_empty()
	_good()
	if kind in ["earlier", "newer_and_before"]:
		DirAccess.rename_absolute(SAVE, SAVE + ".old")
	_put(SAVE, "{ half of a sa" if kind == "earlier" else JSON.stringify({"version": 999, "day": 3}))
	await _open()
	check(kind + ": it is said", _is_read(part), _words())
	var text: String = _words()
	await _fits(kind)
	await shot("start_" + kind)
	var together: bool = false
	var seconds: float = 1.7
	var away: float = 0.0
	while away < 2.0 and seconds < 40.0:
		await process_frame
		away = 0.0 if _is_read(part) else away + root.get_process_delta_time()
		seconds += root.get_process_delta_time() if _is_read(part) else 0.0
		if _is_read(part) and hud.spoken_text() != "" and not together:
			together = true
			await _fits(kind + ", with Jocke")
			await shot("start_%s_and_jocke" % kind)
	_enough(kind, seconds, text)
	check(kind + ": he does not talk while it is read", not together)
	check(kind + ": and he does afterwards", await until(func() -> bool: return hud.spoken_text() != "", 6.0))
	await stop_game()


## Another program has it so that nobody can open it, as a backup does.
func _hold() -> void:
	var file: String = ProjectSettings.globalize_path(SAVE)
	_held = OS.create_process("powershell", ["-NoProfile", "-Command",
			"$f=[IO.File]::Open('%s','Open','ReadWrite','None'); Set-Content '%s.sign' 1; while (Test-Path '%s.sign') {Start-Sleep -Milliseconds 100}; $f.Close()" % [file, file, file]])
	for turn: int in 1800:
		if FileAccess.file_exists(SAVE + ".sign"):
			return
		await wait(0.05)
	check("it is held", false)


func _let_go() -> void:
	DirAccess.remove_absolute(SAVE + ".sign")
	while OS.is_process_running(_held):
		await wait(0.05)


func _files() -> String:
	var out := PackedStringArray()
	for file: String in DirAccess.get_files_at(SAVE_DIR):
		if not file.ends_with(".sign"):
			out.append(file)
	return ", ".join(out)


func _held_sheet() -> SaveHeldSheet:
	for node: Node in game.get_node("Ui").get_children():
		if node is SaveHeldSheet and not node.is_queued_for_deletion():
			return node as SaveHeldSheet
	return null


func _labels(sheet_now: Sheet) -> Array:
	return sheet_now.find_children("*", "Label", true, false).filter(func(node: Node) -> bool: return (node as Label).is_visible_in_tree())


## The save cannot be opened when the game starts: a sheet, and no game behind it, until the file is free.
func _locked() -> void:
	_empty()
	_good()
	var sum: String = FileAccess.get_md5(SAVE)
	await _hold()
	await start_game()
	await wait(0.5)
	var lies: SaveHeldSheet = _held_sheet()
	check("locked: the sheet lies there", lies != null and lies.is_open)
	if lies == null:
		return
	await shot("start_locked")
	var texts: String = " ".join(PackedStringArray(_labels(lies).map(func(label: Label) -> String: return label.text)))
	check("locked: it says what, that nothing is lost, and when it was tried", texts.contains("Another program") and texts.contains("Nothing is lost") and texts.contains("Last tried at"), texts)
	check("locked: all of it is inside", _labels(lies).all(func(label: Label) -> bool:
		return label.get_visible_line_count() == label.get_line_count() and (lies.get("_paper") as Control).get_global_rect().encloses(label.get_global_rect())))
	check("locked: the paper is on the screen", root.get_visible_rect().encloses((lies.get("_paper") as Control).get_global_rect()))
	check("locked: there are two buttons", lies.find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return (node as Button).is_visible_in_tree()).size() == 2)
	check("locked: the mouse is free", not Pointer.is_held())
	check("locked: no game has begun", game.get("_hud") == null and (game.get("_state") as Dictionary).is_empty())
	check("locked: nobody moves or makes a sound", not game.get_node("Player").can_process() and not game.get_node("Firm").can_process() \
			and game.find_children("*", "AudioStreamPlayer", true, false).all(func(node: Node) -> bool: return not (node as AudioStreamPlayer).playing) \
			and game.find_children("*", "AudioStreamPlayer3D", true, false).all(func(node: Node) -> bool: return not (node as AudioStreamPlayer3D).playing))
	# It tries by itself.
	var tried: Label = lies.get("_tried") as Label
	var before: String = tried.text
	check("locked: it tries by itself", await until(func() -> bool: return tried.text != before, 8.0))
	before = tried.text
	await wait(1.2)
	await press(lies, "Try again")
	await wait(0.3)
	check("locked: a click tries at once, and it shows", tried.text != before and lies.is_open, tried.text)
	for key_now: Key in [KEY_TAB, KEY_F1, KEY_W]:
		await tap(key_now)
	check("locked: the keys of the game do nothing", _held_sheet() == lies and lies.is_open)
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	# Esc and Quit are the same way out. Here somebody else listens, or the test would end.
	for connection: Dictionary in lies.quit_wanted.get_connections():
		lies.quit_wanted.disconnect(connection["callable"])
	var left: Array[int] = [0]
	lies.quit_wanted.connect(func() -> void: left[0] += 1)
	await tap(KEY_ESCAPE)
	await wait(0.2)
	await press(lies, "Quit")
	await wait(0.2)
	check("locked: Esc and Quit both leave", left[0] == 2, str(left[0]))
	check("locked: nothing has been written", _files() == "save.json", _files())
	await _let_go()
	check("locked: it goes on by itself when the file is free", await until(func() -> bool: return game.get("_hud") != null and not (game.get("_state") as Dictionary).is_empty(), 12.0))
	check("locked: with the saved game, as it was", (((game.get("_host") as GameHost).get_state()["cables"]) as Array).size() == 1 and bool(game.get("_has_save")) and FileAccess.get_md5(SAVE) == sum)
	await wait(1.0)
	hud = game.get("_hud") as Hud
	check("locked: the sheet is gone, and nothing is left to say", _held_sheet() == null and not _strip().visible and hud.visible)
	check("locked: one can walk", game.get_node("Player").can_process() and game.is_processing() and Pointer.is_held() and game.get("_open_sheet") == null)
	check("locked: Jocke begins", await until(func() -> bool: return hud.spoken_text() != "", 8.0))
	await shot("start_locked_then")
	game.call("_save")
	check("locked: and it can be saved", float(game.get("_save_again_at")) < 0.0)
	await stop_game()
	# Once more, with the button instead of waiting.
	await _hold()
	await start_game()
	lies = _held_sheet()
	await _let_go()
	lies.set("_left", 1000.0)
	await press(lies, "Try again")
	check("locked: the button goes straight into the game", await until(func() -> bool: return game.get("_hud") != null, 5.0))
	await stop_game()


## Esc really ends the program, and the save is as it was. A run of its own: it is over when it works.
##   ... --script res://tests/save_words.gd -- <folder> 1920x1080 leave
func _leave() -> void:
	_empty()
	_good()
	_sum = FileAccess.get_md5(SAVE)
	await _hold()
	await start_game()
	await tap(KEY_ESCAPE)
	await wait(3.0)
	print("SAVE_LEAVE failed: the game is still there")
	await _let_go()
	quit(1)


func _finalize() -> void:
	super()
	if _sum == "":
		return
	DirAccess.remove_absolute(SAVE + ".sign")
	while OS.is_process_running(_held):
		OS.delay_msec(50)
	print("SAVE_LEAVE left, files: %s, as before: %s" % [_files(), FileAccess.get_md5(SAVE) == _sum])


## The night Micke calls. What he says has the screen for itself, and the message comes when he has hung up.
func _in_the_night() -> void:
	_empty()
	var h := GameHost.new(1)
	check("the evening before loads", h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v4_month_done.json")) as Dictionary)))
	for command: NetCommand in [EndDayCommand.new(), NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false),
			PlugCommand.new("pc2", false), GeneratorLeadCommand.new(1), StartGeneratorCommand.new(), WallPlugCommand.new(false), StartGeneratorCommand.new()]:
		check(command.type_name(), bool(h.submit(command)["ok"]))
	SaveFile.write(h.to_save(), SAVE)
	await _open()
	await wait(2.0)
	var part: String = "holding the file"
	var held: FileAccess = FileAccess.open(SAVE, FileAccess.READ)
	await _fail()
	var text: String = _words()
	check("night: it is said", _is_read(part), text)
	await _fits("night")
	await shot("night")
	(game.get("_in_the_night") as Object).call("_phone_micke")
	await wait(0.4)
	check("night: he has the phone", bool(game.get("_on_phone")))
	var over: bool = false
	var pictured: bool = false
	while bool(game.get("_on_phone")):
		await process_frame
		over = over or _is_read(part)
		if not pictured and hud.spoken_text().length() > 20 and not hud.is_writing():
			pictured = true
			await shot("night_micke")
	check("night: nothing stands over what Micke says", pictured and not over)
	_enough("night, after the call", await _seconds_read(part), text)
	held.close()
	held = null
	await stop_game()


## At the hooks in the office the words of the click stand at the foot of the view, where the message is.
func _at_the_hooks() -> void:
	_empty()
	var made: Object = (load("res://tests/case_errands.gd") as GDScript).new()
	var h: GameHost = made.call("begun") as GameHost
	h.submit(GoCommand.new("office"))
	SaveFile.write(h.to_save(), SAVE)
	await _open()
	await until(func() -> bool: return not bool(game.get("_day_busy")), 20.0)
	await wait(1.0)
	var places: Places = game.get("_places") as Places
	check("hooks: at the office", places.at == "office")
	var paper: Interactable = null
	for node: Node in get_nodes_in_group("interactable"):
		var spot := node as Interactable
		if spot.kind == "errand" and spot.target.begins_with("hook_") and spot.enabled and spot.is_visible_in_tree():
			paper = spot
	check("hooks: a paper hangs there", paper != null)
	if paper == null:
		await stop_game()
		return
	var out: Vector3 = (places.current().get_node("Salon/Hooks") as Node3D).global_basis.z.normalized()
	await look(paper.global_position + out * 0.55, paper.global_position)
	await wait(0.4)
	check("hooks: the words stand low", bool(hud.get("_prompt_low")) and prompt() != "", prompt())
	var tag: Control = hud.get("_tag") as Control
	var held: FileAccess = FileAccess.open(SAVE, FileAccess.READ)
	hud.clear_speech()
	for text: String in ["", LONG_LINE]:
		if text != "":
			hud.speak("Jocke, on the phone", text, 30.0)
		await _fail()
		var what: String = "hooks" + (", with Jocke" if text != "" else "")
		check(what + ": it is said", _is_read("holding the file"))
		await _fits(what)
		check(what + ": it does not lie on the words of the click", tag.visible and not _strip().get_global_rect().intersects(tag.get_global_rect()), "%s %s" % [_strip().get_global_rect(), tag.get_global_rect()])
		check(what + ": nor do these leave the screen or reach the middle", hud.get_viewport_rect().encloses(tag.get_global_rect()) and tag.global_position.y > hud.get_viewport_rect().size.y * 0.55)
		await shot("hooks" + ("_jocke" if text != "" else ""))
	var low: float = tag.position.y
	hud.clear_speech()
	hud.keep("")
	await wait(0.3)
	check("hooks: and the words go back to their place", tag.position.y > low, "%s, %s" % [low, tag.position.y])
	held.close()
	held = null
	await stop_game()


## Everything where it can happen that a save is refused in the middle of the game.
func _while_playing() -> void:
	_empty()
	_good()
	await _open()
	await until(func() -> bool: return not bool(game.get("_day_busy")), 20.0)
	await wait(1.0)
	var part: String = "holding the file"
	var held: FileAccess = FileAccess.open(SAVE, FileAccess.READ)

	await _fail()
	var text: String = _words()
	await _fits("held, walking")
	hud.speak("Jocke", LONG_LINE, 20.0)
	await wait(0.6)
	await _fits("held, with Jocke")
	await shot("held_jocke")
	_enough("held", 1.0 + await _seconds_read(part), text)
	hud.clear_speech()

	# Something small happens in the same moment.
	await _fail()
	hud.say("The cable is in.", 2.0)
	await wait(0.5)
	check("held: what one has just done is said too", _words() == "The cable is in.")
	_enough("held, after another line", await _seconds_read(part), text)

	# The day ends in the same moment.
	await _fail()
	var card: ColorRect = game.get("_day_card") as ColorRect
	card.modulate.a = 1.0
	card.visible = true
	await wait(18.0)
	card.visible = false
	card.modulate.a = 0.0
	_enough("held, behind the black card", await _seconds_read(part), text)

	# At the computer.
	game.call("_save")
	(game.get("_pc") as Object).call("_sit_down", "pc1")
	await wait(1.6)
	await _fail()
	await _fits("held, at the computer")
	await shot("held_pc")
	(game.get("_pc") as Object).call("_stand_up")
	await wait(1.2)

	# On the phone. The sheet of the call has the screen for itself.
	await _fail()
	var talks: Conversation = (game.get("_places") as Places).talks
	talks.begin_call("Rolf Grönås", "rolf", [LONG_LINE])
	await wait(0.8)
	await shot("held_phone")
	var on_phone: bool = _is_read(part)
	if on_phone:
		await _fits("held, on the phone", [talks.sheet])
	await wait(15.0)
	talks.sheet.close_sheet()
	_enough("held, after a call", await _seconds_read(part), text)

	# The router's page keeps the column beside it.
	(game.get("_desk") as Desk).call("_show_sheet", game.get("_router_sheet"))
	await wait(0.8)
	await _fail()
	await _fits("held, at the router's page")
	await shot("held_router")
	(game.get("_router_sheet") as Sheet).close_sheet()
	await wait(0.6)

	# The menu, where he asks for it himself.
	(game.get("_pause") as Sheet).call("open_menu")
	await wait(0.6)
	game.call("_save", true)
	await wait(0.4)
	var line: Label = (game.get("_pause") as Sheet).get("_saved_line") as Label
	check("held, in the menu: it is there", line.is_visible_in_tree() and line.text.contains(part))
	check("held, in the menu: all of it", line.get_visible_line_count() == line.get_line_count() and root.get_visible_rect().encloses(line.get_global_rect()))
	await shot("held_menu")
	(game.get("_pause") as Sheet).close_sheet()
	await wait(9.0)

	# How often: five minutes with the file held, on a clock that is moved on by hand.
	var said: int = await _count_told(part, 300)
	check("held for five minutes: said a few times and not each minute", said >= 1 and said <= 3, "%d times" % said)
	held.close()
	held = null
	check("then it is saved", await until(func() -> bool: return float(game.get("_save_again_at")) < 0.0, 12.0))
	await wait(0.3)
	check("and that is said at once", _is_read("Last saved at"), _words())
	await shot("held_over")
	await wait(5.0)
	# A program that takes it again and again.
	var told: int = 0
	for turn: int in 6:
		held = FileAccess.open(SAVE, FileAccess.READ)
		hud.clear_say()
		game.call("_save")
		await wait(0.3)
		told += 1 if _is_read(part) else 0
		held.close()
		held = null
		game.call("_save")
		await wait(0.3)
		told += 1 if _is_read("Last saved at") else 0
	check("held and let go six times in a few seconds: not told each time", told <= 2, "%d lines" % told)
	await stop_game()


## A save that fails, told as if nothing had been told for long.
func _fail() -> void:
	hud.clear_say()
	game.set("_save_told_at", 0.0)
	if hud.has_method("keep"):
		hud.call("keep", "")
	game.call("_save")
	await wait(0.8)


## How often it is told in so many seconds. Only the times that are kept are moved, so that nobody has to wait for them.
func _count_told(part: String, seconds: int) -> int:
	var out: int = 0
	game.set("_save_told_at", 0.0)
	for second: int in seconds:
		hud.clear_say()
		if hud.has_method("keep"):
			hud.call("keep", "")
		_strip().hide()
		var before: float = float(game.get("_save_told_at"))
		game.call("_save")
		if float(game.get("_save_told_at")) != before:
			out += 1
		game.set("_save_told_at", float(game.get("_save_told_at")) - 1.0)
		if second % 20 == 0:
			await process_frame
	return out
