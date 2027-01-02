extends "res://tests/walk_tomas.gd"
## The second-hand switch on the counter in our office, with mouse and keyboard in the real room.
##
##   godot --path . --script res://tests/walk_console.gd -- <folder for pictures> 1920x1080 <part>
##
## password  the plug, the blue cable, Terminal, P-O's password, what they had in it, a name of our own, saved, and the plug again
## button    nobody has the password: the button, let go too soon, held until it forgets, and the same end
## unsaved   the name is not saved, the plug is pulled, and the old name is back; and then it is done as it should
## ours      it has a password of our own and the old name: the card, the note and what he answers all at once
## desks     the desk in its two other places: where the cable goes, and that the computer takes it there
## wires     a network cable from the router to one of its 24 ports, by hand, and what can be clicked beside what
## half      the end of the cable put back, the button before the cable, a save in the middle, home half way and there again, and the evening after

const CASE := "res://tests/case_console.gd"
const K24 := "o_k24"
const PC := "o_pc"
const WORD := "Siv1998"
const GIVEN := "Garaget"
const SAVING := "copy running-config startup-config"
## Where somebody stands who does something with it: before the counter, round at its end, and at the desk.
const FRONT := Vector3(1.55, 0, 2.05)
const BACK := Vector3(1.22, 0, 0.62)
const DOOR := Vector3(1.30, 0, 2.30)

var _case: RefCounted


func _run() -> void:
	await wait(0.3)
	await stop_game()
	_case = (load(CASE) as GDScript).new()
	Console.forced = 1
	await call("_part_" + mode)
	for line: String in (_case.get("failures") as PackedStringArray):
		check("the start", false, line)
	print("WALK_CONSOLE %s passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------------------
# Helpers

func _begin(h: GameHost, knows: bool) -> void:
	h._sim.firm.auction.password = knows
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await _come_in()


func _come_in() -> void:
	await start_game()
	player = game.get_node("Player") as Player
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not bool(game.get("_intro_up")), 30.0)
	await wait(1.0)


func _part_of_it() -> ConsolePlay:
	return (play() as OfficePlay).console


func _its() -> Dictionary:
	return device(K24)


func _screen() -> PcScreen:
	return ((game.get("_monitors") as Dictionary)[PC] as MonitorScreen).screen


func _window() -> TerminalWindow:
	return _screen().terminal()


func _card() -> String:
	var hud: Hud = game.get("_hud") as Hud
	return (hud.get("_card_task") as Label).text + " | " + (hud.get("_card_where") as Label).text


func _note() -> String:
	return str(GuideCare.texts(state(), step()).get("note", ""))


func _tell(what: String) -> void:
	print("        [%s] %s\n        card: %s\n        Jocke: %s\n        tags: %s" % [what, step(), _card(), _spoken(), str(mark_texts())])


func _sees() -> String:
	var hit: Interactable = game.call("_look_target") as Interactable
	return (hit.kind + " " + hit.target if hit != null else "nothing") + " [" + prompt() + "]"


func _tag(part: String) -> void:
	check("a tag says '%s'" % part, await until(func() -> bool: return Array(mark_texts()).any(func(text: String) -> bool: return text.contains(part)), 3.0), str(mark_texts()))


## Look at one of its things from here, and see that it is the one that answers.
func _aim_at(target: String, from: Vector3, wanted: String) -> bool:
	var spot: Interactable = null
	for one: Node in get_nodes_in_group("interactable"):
		var its := one as Interactable
		if its.kind == ConsolePlay.KIND and its.target == target and its.enabled and its.is_visible_in_tree():
			spot = its
	if spot == null:
		check("k24 %s is there" % target, false)
		return false
	await look(from, spot.global_position)
	await wait(0.15)
	check("%s: %s" % [target, prompt()], prompt().begins_with(wanted), _sees())
	return true


## The button is hit where it is seen, from where people stand, and not where its spot happens to be. A little beside it does as well.
func _button_where_it_is_seen() -> void:
	var button: MeshInstance3D = root.find_child("K24", true, false).find_child("Button", true, false) as MeshInstance3D
	var at: Vector3 = button.global_transform * button.get_aabb().get_center()
	for from: Vector3 in [FRONT + Vector3(-0.35, 0, 0), FRONT + Vector3(0.35, 0.1, 0.1), FRONT]:
		for beside: Vector3 in [Vector3(0, 0.014, 0), Vector3(0.014, 0, 0), Vector3(-0.012, -0.008, 0), Vector3.ZERO]:
			await look(from, at + beside)
			await wait(0.12)
			check("the button from %s, %s beside it: %s" % [from, beside, prompt()], prompt().begins_with("Hold in the button"), _sees())


func _use(target: String, from: Vector3, wanted: String) -> void:
	if await _aim_at(target, from, wanted):
		await click_world()
		await wait(0.3)


## The mouse button goes down in the middle of the picture, and up again after so long.
func _hold(seconds: float, picture: String = "") -> void:
	var at: Vector2 = root.get_final_transform() * (root.get_visible_rect().size * 0.5)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		if not down:
			break
		var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
		await wait(seconds * 0.45)
		if picture != "":
			# While its lamps are lit, and once more when they are not.
			var switch: K24View = _part_of_it().get("_k24") as K24View
			for half: Array in [["", 0.0], ["_dark", 0.5]]:
				await until(func() -> bool: return absf(fmod(float(switch.get("_held_for")) * K24View.BLINKS, 1.0) - float(half[1]) - 0.08) < 0.08, 1.0)
				await snap(picture + str(half[0]))
		while Time.get_ticks_msec() < end:
			await process_frame
	await process_frame
	await wait(0.2)


func _to_the_desk() -> void:
	var tower: Node3D = play().room.get_node("Desk/Pc") as Node3D
	var out: Vector3 = tower.global_basis.z.normalized()
	await look(tower.global_position + out * 1.0, tower.global_position + Vector3(0, 0.25, 0))
	await wait(0.2)


## The loose end into the computer.
func _plug_the_cable(pictures: bool = false) -> void:
	await _use(ConsolePlay.CABLE, BACK, "Take the loose end")
	check("it is in the hand", _part_of_it().is_held(), _sees())
	if pictures:
		await look(Vector3(0.9, 0, 0.3), Vector3(1.85, 0.95, 1.2))
		await snap("held")
		_tell("in the hand")
		await _tag("in the back of this")
	await _to_the_desk()
	check("the computer takes it: " + prompt(), prompt().begins_with("Put the blue cable in the back"), _sees())
	if pictures:
		await snap("held_at_the_computer")
	await click_world()
	await wait(0.5)
	check("it is in", str(_its()["console_to"]) == PC and not _part_of_it().is_held(), str(_its()["console_to"]))


func _open() -> void:
	if str(game.get("_seated_at")) != PC:
		await sit(PC)
	var task: Button = find_button(_screen(), "Terminal")
	check("Terminal is among the programs", task != null)
	if task == null:
		return
	if _window() == null or not _window().visible:
		await screen_click(PC, centre_of(task))
	check("the black window is open", await until(func() -> bool: return _window() != null and _window().visible, 2.0))


func _line() -> String:
	var read: Array[String] = _window().as_read()
	return read[-1] if not read.is_empty() else ""


func _enter(lines: Array) -> void:
	for line: String in lines:
		await type(line)
		await tap(KEY_ENTER)
		await wait(0.12)


func _says(wanted: String, seconds: float = 6.0) -> void:
	check("the line says " + wanted, await until(func() -> bool: return _line() == wanted, seconds), _line())


func _on_the_screen(part: String) -> void:
	await until(func() -> bool: return not _window().text().is_writing(), 4.0)
	check("the window shows '%s'" % part, "\n".join(_window().as_read()).contains(part), "\n".join(_window().as_read().slice(-12)))


func _out_and_in(pictures: bool = false) -> void:
	await _use(ConsolePlay.PLUG, FRONT, "Pull the plug of the switch")
	await wait(0.6)
	check("it is off", not bool(_its()["powered"]))
	if pictures:
		await snap("plug_out")
		_tell("out")
	await wait(1.0)
	await _use(ConsolePlay.PLUG, FRONT, "Put the plug of the switch")
	check("it is on", bool(_its()["powered"]))


## Named and saved, and the plug has been out: the end is the same for everybody.
func _the_end(picture: String) -> void:
	await now_at("console_done")
	await wait(3.0)
	_tell("done")
	check("he says what it is called", await until(func() -> bool: return _spoken().contains(GIVEN), 10.0), _spoken())
	await _open()
	await _says(GIVEN + ">")
	await wait(0.4)
	await snap(picture)
	await stand()


# ---------------------------------------------------------------------------

func _part_password() -> void:
	await _begin(_case.call("counter") as GameHost, true)
	await now_at("console_plug")
	await look(Vector3(1.36, 0, 2.75), Vector3(1.55, 0.95, 0.4))
	await wait(2.5)
	await snap("from_the_door")
	_tell("in at the door")
	await _tag("put this in the wall")
	for view: Array in [["counter_front", FRONT, Vector3(1.88, 0.96, 1.30)], ["counter_side", Vector3(0.95, 0, 1.35), Vector3(1.85, 0.95, 1.25)], ["counter_back", BACK, Vector3(1.85, 0.97, 1.18)]]:
		await look(view[1] as Vector3, view[2] as Vector3)
		await wait(0.4)
		await snap(view[0])
	for one: Array in [[ConsolePlay.BOX, FRONT, "Look at the second-hand"], [ConsolePlay.BUTTON, FRONT, "Hold in the button"], [ConsolePlay.SOCKET_END, BACK, "Take the loose end"], [ConsolePlay.CABLE, BACK, "Take the loose end"],
			[ConsolePlay.PLUG, BACK, "Put the plug"]]:
		await _aim_at(one[0], one[1] as Vector3, one[2])
	await _use(ConsolePlay.BOX, FRONT, "Look at the second-hand")
	await wait(0.3)
	await snap("looked_at")
	await _use(ConsolePlay.PLUG, FRONT, "Put the plug of the switch")
	await look(FRONT, Vector3(1.86, 0.97, 1.40))
	await wait(0.35)
	await snap("all_lamps")
	await wait(0.9)
	await snap("half_the_lamps")
	await wait(2.0)
	await snap("lamps_out")
	await now_at("console_cable")
	_tell("plugged in")
	await _tag("take this end")
	await _plug_the_cable(true)
	await now_at("console_open")
	await look(BACK, Vector3(1.85, 0.97, 1.18))
	await wait(0.5)
	await snap("back_with_both")
	await look(Vector3(1.0, 0, 0.1), (play().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.75, 0))
	await wait(0.4)
	await snap("cable_across_the_room")
	_tell("the cable is in")
	await sit(PC)
	await wait(0.6)
	await snap("seated")
	check("the card from the chair", _card().contains("Click Terminal at the bottom") and not _card().contains("Sit down"), _card())
	await _open()
	await _says("DYGNET>")
	await wait(0.8)
	await snap("dygnet")
	_tell("at the window")
	check("and at the open window", _card().contains("Type enable") and not _card().contains("Click Terminal"), _card())
	check("the note has the password", _note().contains(WORD), _note())
	await type("?")
	await wait(0.3)
	await _on_the_screen("enable")
	await snap("question")
	await _enter(["enable", WORD])
	await _says("DYGNET#")
	await now_at("console_name")
	await _enter(["show vlan brief"])
	await _on_the_screen("VARDHEM")
	await wait(0.5)
	await snap("vlans")
	_tell("in")
	check("nobody says their name any more", not _card().contains("DYGNET"), _card())
	check("the password stays on the note, and the card says that it is done", _note().contains(WORD) and _card().contains("first two lines on the note are done"), _card())
	await _enter(["configure terminal", "hostname Siv"])
	# Another name before he has come to speak. Nobody types that fast, but he often waits longer for his turn than this.
	(game.get("_host") as GameHost).submit(SetNameCommand.new(K24, GIVEN))
	await now_at("console_save")
	await _says(GIVEN + "(config)#")
	check("he reads the name that is there when he speaks", await until(func() -> bool: return _spoken().contains("It says " + GIVEN), 15.0) and not _spoken().contains("Siv"), _spoken())
	check("the note still has all its lines", ["hostname " + GIVEN, "end", SAVING].all(func(line: String) -> bool: return _note().contains(line)), _note())
	await wait(0.5)
	await snap("named")
	_tell("named")
	await _enter(["end", SAVING])
	await now_at("console_restart")
	await wait(0.5)
	await snap("saved")
	_tell("saved")
	await stand()
	await _tag("pull this out")
	await _out_and_in(true)
	await _the_end("still_ours")
	check("the way in stays on the note", _note().contains(WORD), _note())
	await _open()
	await _enter(["enable"])
	await _says("Password: ")
	await wait(0.4)
	await snap("asks_again")
	_tell("it asks again")
	await _enter([WORD, "show running-config"])
	await _on_the_screen("enable secret 5 $1$")
	await _enter(["show version"])
	await _on_the_screen("has been on for")
	await snap("version")
	await _enter(["configure terminal", "no enable secret", "end", "disable", "enable"])
	await _says(GIVEN + "#")
	check("and goes with it", not _note().contains(WORD), _note())
	await stand()


func _part_button() -> void:
	var h: GameHost = _case.call("counter") as GameHost
	await _begin(h, false)
	await _use(ConsolePlay.PLUG, FRONT, "Put the plug of the switch")
	await wait(3.2)
	await _plug_the_cable()
	await now_at("console_open")
	await _open()
	await _says("DYGNET>")
	check("nobody speaks of the button before it has asked for a password", not _card().contains("button") and _card().contains("enable"), _card())
	await _enter(["enable", "gissning"])
	await wait(0.5)
	await snap("wrong_password")
	_tell("no password")
	check("the card speaks of the button", _card().contains("button"), _card())
	await stand()
	await _tag("hold this in")
	await _button_where_it_is_seen()
	await snap("button")
	await _hold(1.2)
	check("too soon, and nothing happened", str(_its()["called"]) == "DYGNET" and line_text().contains("too soon"), line_text())
	await snap("too_soon")
	await _aim_at(ConsolePlay.BUTTON, FRONT, "Hold in the button")
	await _hold(3.4, "held_in")
	check("it has forgotten them", str(_its()["called"]) != "DYGNET", str(_its()["called"]))
	await wait(0.4)
	await snap("forgets")
	await now_at("console_name")
	_tell("empty")
	await wait(3.0)
	await _open()
	await _says("K24>")
	await wait(0.4)
	await snap("empty")
	await _enter(["enable", "configure terminal", "hostname " + GIVEN, "end", SAVING])
	await now_at("console_restart")
	await stand()
	await _out_and_in()
	await _the_end("ours")
	await _open()
	await _enter(["enable", "configure terminal", "enable secret hemligt", "end", "disable", "enable"])
	await _says("Password: ")
	await wait(0.4)
	await snap("asks_for_ours")
	check("and the card says what to do for whoever has forgotten it", _card().contains("forgotten the password you gave it"), _card())
	await _enter(["gissning", "enable", "hemligt"])
	await _says(GIVEN + "#")
	await stand()


func _part_unsaved() -> void:
	await _begin(_case.call("opened_up") as GameHost, true)
	await now_at("console_name")
	await _open()
	await _says("DYGNET>")
	await wait(0.5)
	await snap("the_note")
	_tell("in once, and loaded")
	check("whoever comes back is asked again", str(_its()["console"]) == "asks", str(_its()["console"]))
	await _enter(["enable", WORD, "configure terminal", "enable secret hemligt", "hostname " + GIVEN, "end"])
	await _says(GIVEN + "#")
	await now_at("console_save")
	await stand()
	await _out_and_in()
	await now_at("console_name")
	await wait(3.0)
	_tell("forgotten")
	check("the card says it first", _card().contains("The switch says DYGNET again"), _card())
	check("it says so, and not why", _spoken().contains("DYGNET again") and not _spoken().contains("sav"), _spoken())
	await _open()
	await _says("DYGNET>")
	await wait(0.4)
	await snap("their_name_again")
	await tap(KEY_F1)
	check("F1 says why", await until(func() -> bool: return _spoken().contains("Nobody saved"), 10.0), _spoken())
	await _enter(["enable", WORD, "configure terminal", "hostname " + GIVEN, "end", SAVING])
	await now_at("console_restart")
	await _enter(["reload", "y"])
	await _the_end("told_to_restart")


func _part_ours() -> void:
	var h: GameHost = _case.call("opened_up") as GameHost
	for command: NetCommand in [SetSecretCommand.new(K24, "hemligt"), SaveSettingsCommand.new(K24), RestartDeviceCommand.new(K24)] as Array[NetCommand]:
		check(command.type_name() + " before it begins", bool(h.submit(command)["ok"]))
	await _begin(h, true)
	await now_at("console_name")
	await _open()
	check("the note has not their password, which is no good", not _note().contains(WORD) and _note().contains("hostname "), _note())
	check("the card tells of the button", _card().contains("forgotten the password you gave it"), _card())
	await tap(KEY_F1)
	check("and he tells how", await until(func() -> bool: return _spoken().contains("three seconds"), 15.0), _spoken())
	await wait(6.0)
	await snap("card_note_and_answer")
	await _enter(["enable", WORD])
	await _on_the_screen("That is not the password")
	await _enter(["enable", "hemligt", "configure terminal", "hostname " + GIVEN, "end", SAVING])
	await now_at("console_restart")
	await stand()


func _part_half() -> void:
	await _begin(_case.call("counter") as GameHost, true)
	await _use(ConsolePlay.CABLE, BACK, "Take the loose end")
	check("in the hand", _part_of_it().is_held())
	_tell("the cable before the plug")
	await _to_the_desk()
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("put back", not _part_of_it().is_held() and str(_its()["console_to"]) == "")
	await _aim_at(ConsolePlay.CABLE, BACK, "Take the loose end")
	await _aim_at(ConsolePlay.BUTTON, FRONT, "Hold in the button")
	await click_world()
	await wait(0.4)
	check("it has no power, and is as it was", str(_its()["called"]) == "DYGNET" and not _part_of_it().has_hands_full(), _sees())
	await _plug_the_cable()
	await _open()
	await wait(0.6)
	await snap("no_power")
	_tell("typing to a switch without power")
	await stand()
	await _use(ConsolePlay.PLUG, FRONT, "Put the plug of the switch")
	await wait(3.2)
	await _open()
	await _enter(["enable", WORD, "configure terminal", "hostname " + GIVEN])
	await now_at("console_save")
	await stand()
	await stop_game()
	await _come_in()
	check("the game is as it was left", str(_its()["called"]) == GIVEN and str(_its()["console_to"]) == PC and bool(_its()["powered"]))
	await now_at("console_save")
	await look(BACK, Vector3(1.85, 0.97, 1.18))
	await wait(0.5)
	await snap("loaded")
	await drive("garage", DOOR)
	await wait(1.5)
	_tell("home half way")
	await snap("home")
	await drive("office", Vector3(0.0, 0, 2.2))
	await now_at("console_save")
	check("he says the same as before", await until(func() -> bool: return _spoken().contains("When you're sure"), 12.0) and not _spoken().contains("saved"), _spoken())
	await look(FRONT, Vector3(1.86, 0.97, 1.40))
	await wait(0.4)
	await snap("there_again")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("its keys are in the pause menu", sheet("_pause").is_open and has_label(sheet("_pause"), "in Terminal"))
	await snap("pause")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await _open()
	await wait(0.4)
	await _enter(["enable", WORD, "configure terminal", "end", SAVING])
	await now_at("console_restart")
	await stand()
	await _use(ConsolePlay.CABLE, _behind_the_computer(), "Pull the blue cable out")
	check("out of the computer, in the hand", _part_of_it().is_held() and str(_its()["console_to"]) == "")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc puts it back, and opens nothing", not _part_of_it().is_held() and not sheet("_pause").is_open)
	await sit(PC)
	check("the window that was open says that the cable is out", _window() != null and has_label(_window(), "Nothing is connected"))
	await snap("nothing_connected")
	await screen_click(PC, centre_of(find_button(_window(), "Close")))
	await wait(0.3)
	check("and when it is shut, the program is gone with the cable", find_button(_screen(), "Terminal") == null)
	await stand()
	await _plug_the_cable()
	await _out_and_in()
	await _the_end("after_all_that")
	await drive("garage", DOOR)
	await wait(1.0)
	_tell("home")
	print("        ", await go_home("Go home", ""))
	_tell("the evening after")


func _part_desks() -> void:
	for desk: String in ["mirrors", "sink"]:
		if game != null:
			await stop_game()
		var h: GameHost = _case.call("counter") as GameHost
		h._sim.firm.office.desk = desk
		var number: int = shot_number
		await _begin(h, true)
		shot_number = 1 if desk == "mirrors" else number
		await _use(ConsolePlay.PLUG, FRONT, "Put the plug of the switch")
		await _plug_the_cable()
		await look(Vector3(1.0, 0, 2.6), Vector3(0.6, 0.4, -0.6))
		await wait(0.4)
		await snap("room_" + desk)
		var tower: Node3D = play().room.get_node("Desk/Pc") as Node3D
		await look(tower.global_position + tower.global_basis.z.normalized() * 0.95 + tower.global_basis.x.normalized() * 0.45, tower.global_position + Vector3(0, 0.1, 0))
		await wait(0.4)
		await snap("computer_" + desk)
		await look(BACK, Vector3(1.75, 0.95, 1.10))
		await snap("counter_" + desk)
		await _open()
		await _says("DYGNET>")
		await stand()


func _part_wires() -> void:
	await _begin(_case.call("opened_up") as GameHost, true)
	for port: String in ["1", "2", "12", "23", "24"]:
		await look_at_port(K24 + "/" + port, 0.55)
		print("        port ", port, ": ", _sees())
		check("port %s answers" % port, _sees().begins_with("port " + K24 + "/" + port + " "), _sees())
	await snap("ports")
	await _aim_at(ConsolePlay.BUTTON, Vector3(1.75, 0, 2.05), "Hold in the button")
	await snap("button_close")
	var free: String = ""
	for port: String in device("o_router")["ports"] as Dictionary:
		if str(((device("o_router")["ports"] as Dictionary)[port] as Dictionary)["peer"]) == "":
			free = port
	print("        the router's free port: ", free)
	await cable("o_router/" + free, K24 + "/5")
	check("the cable is in", str(((_its()["ports"] as Dictionary)["5"] as Dictionary)["peer"]) == "o_router/" + free, str((_its()["ports"] as Dictionary)["5"]))
	await wait(1.0)
	await look(FRONT, Vector3(1.86, 0.97, 1.40))
	await snap("wired")
	await _open()
	await _enter(["enable", WORD, "configure terminal", "int ra fa0/5-6", "shutdown"])
	await _says("DYGNET(config-if-range)#")
	check("a port that is shut has no lamp", not bool(((_its()["ports"] as Dictionary)["5"] as Dictionary)["lit"]))
	await _enter(["do show interfaces status"])
	await _on_the_screen("disabled")
	await snap("shut_in_the_window")
	await stand()
	await look(FRONT, Vector3(1.86, 0.97, 1.40))
	await wait(0.4)
	await snap("wired_and_shut")
	await _open()
	await _enter(["no shutdown"])
	check("and has it again", await until(func() -> bool: return bool(((_its()["ports"] as Dictionary)["5"] as Dictionary)["lit"]), 2.0))
	await stand()
	await _use(ConsolePlay.BOX, FRONT, "Look at the second-hand")
	await _use(ConsolePlay.PLUG, FRONT, "Pull the plug of the switch")
	await wait(1.2)
	await snap("wired_and_off")
	await _open()
	check("Terminal still says that there is no power", _window().text().prompt == "", _line())
	await stand()


func _behind_the_computer() -> Vector3:
	var tower: Node3D = play().room.get_node("Desk/Pc") as Node3D
	return tower.global_position + tower.global_basis.z.normalized() * 0.9
