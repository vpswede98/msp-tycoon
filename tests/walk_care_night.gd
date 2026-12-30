extends "res://tests/walk_care_fix.gd"
## Plays the night somebody calls from the clinic, with mouse and keyboard: from the phone in the dark garage to a candle in the snow.
##
##   godot --path . --script res://tests/walk_care_night.gd -- <folder for pictures> 1920x1080 night_card
##
## night_card   the wall first, the plugs, the screen in the reception, both computers installed again, the records put back, and the churchyard
## night_home   nothing but the power buttons, and home when it is held. The rest is there the next evening
## night_half   the game is left and started again with the plugs out, and once more in the morning at the churchyard

const REC := "k_rec"
const TREAT := "k_treat"
const REC_PORT := "k_switch/9"
const TREAT_PORT := "k_switch/4"
const IN_PASSAGE := Vector3(1.35, 0, 0.45)

var _led_to: Dictionary[String, String] = {}      ## where the other end of a pulled cable sits


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
	var h: GameHost = story.call("at", "night") as GameHost
	story.call("go", h, "garage")
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	if has_method("_" + mode):
		await call("_" + mode)
	else:
		check("there is a walk called " + mode, false)
	print("WALK_CARE_NIGHT %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func night() -> Dictionary:
	return care()["night"] as Dictionary


func lamps() -> LampsPlay:
	return (play() as ClinicPlay).get("_lamps") as LampsPlay


func seen(key: String) -> bool:
	return (firm()["seen"] as Dictionary).has(key)


func ill(id: String) -> bool:
	return (night()["has"] as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == id)


func is_quiet() -> bool:
	return not bool(game.get("_day_busy"))


# ---------------------------------------------------------------------------
# Talks and choices

func _has_row(id: String) -> bool:
	return talk().is_open and (talk().get("_rows") as Node).get_children().any(func(row: Node) -> bool: return str(row.get_meta("id", "")) == id)


## A choice on the strip. One can open the next, so each is waited for. What comes after it is up to the caller.
func pick(id: String) -> void:
	if not await until(func() -> bool: return talk().is_open and talk().visible and not bool(talk().get("_waits")), 12.0):
		check("somebody asks about " + id, false)
		return
	await hear_out()
	await wait(0.6 * Engine.time_scale)          # sooner than that is the same click
	for row: Node in (talk().get("_rows") as Node).get_children():
		if str(row.get_meta("id", "")) == id and not (row as Button).disabled:
			await mouse(centre_of(row as Control))
			await wait(0.4)
			return
	check("'%s' can be chosen" % id, false, str((talk().get("_rows") as Node).get_children().map(func(row: Node) -> String: return str(row.get_meta("id", "")))))


func end_talk() -> void:
	await wait(0.6 * Engine.time_scale)
	await super()


func marja(picture: String) -> void:
	await use_spot("person", LampsPlay.MARJA)
	check("she talks", await until(func() -> bool: return talk().is_open))
	print("        Marja-Leena: ", await hear_out())
	await snap(picture)


# ---------------------------------------------------------------------------
# The phone, and the way there

func _called_out() -> void:
	game.get("_evenings").call("_end_day", -1)
	check("the night begins", await until(func() -> bool: return str(night().get("state", "")) == NightGuest.RANG and is_quiet(), 20.0), str(night().get("state", "")))
	await now_at("night_phone")
	var phone: Node3D = game.get_node("Mobile") as Node3D
	check("it rings", await until(func() -> bool: return bool(phone.call("is_ringing")), 14.0))
	var from: Vector3 = phone.global_position + Vector3(0, 0, 0.75)
	await look(from, phone.global_position)
	await snap("garage_in_the_dark")
	# Whoever is called does not go to bed first.
	game.get("_evenings").call("_end_day", -1)
	await wait(1.0)
	check("nobody goes home from it", str(night()["state"]) == NightGuest.RANG and is_quiet())
	await click_on("phone", spot_under(phone).target, from, "Answer")
	check("somebody talks", await until(func() -> bool: return talk().is_open))
	print("        The phone: ", await hear_out())
	await snap("phone")
	for line: String in ["who", "light", "come"]:
		print("        The phone: ", await say(line))
	if talk().is_open:
		await end_talk()
	await now_at("night_go")
	await use_spot("gate", spot_target())
	check("the map is open", places().outing.map.is_open)
	await snap("map_at_night")
	await _click_map("clinic")
	check("at the clinic", await until(func() -> bool: return places().at == "clinic" and is_quiet(), 40.0), places().at)
	await wait(1.0)
	check("and the night knows it", str(night()["state"]) == NightGuest.THERE, str(night()["state"]))
	check("no lamp is lit", lamps().is_shown() and not lamps().dark().has_room_lights())
	check("Birgitta and Eva are at home", not play().people.has("birgitta") and not play().people.has("eva"))


# ---------------------------------------------------------------------------
# The passage

func _look_at_the_wall() -> void:
	await snap("dark_clinic")
	await now_at("guest_wall")
	await marja("marja_first")
	await end_talk()
	var switch_at: Vector3 = (game.get("_devices") as Dictionary)["k_switch"].global_position
	await look(IN_PASSAGE, Vector3(1.35, 1.5, switch_at.z))
	check("the wall is seen", await until(func() -> bool: return seen("guest_wall"), 8.0))
	check("nobody else opens the cupboard", not bool(play().room.call("is_door_open", "cupboard")))
	await use_spot("door", "cupboard")
	await wait(1.2)
	check("the cupboard is open", bool(play().room.call("is_door_open", "cupboard")))
	await snap("lamps_on_the_wall")


func _busy_ports() -> int:
	var out: int = 0
	for id: String in night()["busy"]:
		out += (night()["busy"][id] as Array).size()
	return out


## The plug comes out, and is put down.
func _out(port_id: String) -> void:
	_led_to[port_id] = _other_end(port_id)
	await _away(port_id)


func _other_end(port_id: String) -> String:
	for cable: Dictionary in state()["cables"]:
		if [cable["a"], cable["b"]].has(port_id):
			return str(cable["b"] if str(cable["a"]) == port_id else cable["a"])
	check(port_id + " has a cable", false)
	return ""


func _pull_the_plugs() -> void:
	var before: int = _busy_ports()
	check("the lamps are at it", before > 0, str(night()["busy"]))
	await _out(REC_PORT)
	check("fewer lamps", _busy_ports() < before, str(night()["busy"]))
	await wait(1.0)
	await snap("first_plug_out")
	# The one in the treatment room lets shared files in from the others, so it may have it as well.
	if not (night()["pairs"] as Array).is_empty():
		await _out(TREAT_PORT)
	check("it reaches nobody", (night()["pairs"] as Array).is_empty() and str(night()["state"]) == NightGuest.HELD, str(night()["pairs"]))
	await wait(1.5)
	await snap("quiet")
	check("that is noted", await until(func() -> bool: return seen("night_held"), 3.0))


# ---------------------------------------------------------------------------
# The reception

func list_window() -> SickListWindow:
	return lamps().get("_list") as SickListWindow


func _touch(id: String, wanted: String) -> void:
	var monitor: MonitorScreen = (game.get("_monitors") as Dictionary)[id]
	var view: Transform3D = monitor.sit_view()
	await look(view.origin + view.basis.z * 0.75, monitor.centre())
	await process_frame
	check("the dot over %s: %s" % [id, prompt()], prompt().begins_with(wanted), "wanted " + wanted)
	await click_world()
	await wait(0.6)


func _read_the_screen() -> void:
	# Its plug is out already, so nobody is sent to the screen. It can be read all the same.
	await now_at("night_clean")
	await _touch(REC, "Touch the keyboard")
	check("seated at the reception", await until(func() -> bool: return str(game.get("_seated_at")) == REC, 4.0))
	check("the list is there", list_window() != null and list_window().visible)
	await wait(2.0)
	await snap("names_that_turn")
	check("it is read after a few names", await until(func() -> bool: return seen("night_screen"), 12.0))
	check("it comes to the last name", await until(func() -> bool: return int(list_window().get("_at")) > list_window().last, 60.0))
	await snap("list_turned")
	await stand()


func _light() -> void:
	await use_spot("light", "clinic")
	check("the light is on", lamps().dark().has_room_lights())
	await wait(0.8)
	await snap("light_on")


# ---------------------------------------------------------------------------
# What is done about it

func _install_again(id: String, waits: String) -> void:
	var clock: int = int(firm()["clock"])
	await _touch(id, "Use ")
	await snap("choices_" + id)
	await pick("wipe")
	await pick(waits)
	check("%s is clean" % id, await until(func() -> bool: return not ill(id) and is_quiet(), 20.0))
	check("and it took a while", int(firm()["clock"]) > clock, "%d, %d" % [clock, int(firm()["clock"])])
	await wait(0.6)


func _wipe_both() -> void:
	await now_at("night_clean")
	await _install_again(REC, "with_her")
	check("she has made coffee", seen("night_coffee"))
	check("she talks", await until(func() -> bool: return talk().is_open, 6.0))
	print("        Marja-Leena: ", await hear_out())
	await snap("coffee")
	var topics: Array = (talk().get("_rows") as Node).get_children().map(func(row: Node) -> String: return str(row.get_meta("id", "")))
	print("        she can be asked about ", topics)
	if not topics.is_empty() and str(topics[0]) != "":
		print("        Marja-Leena: ", await say(str(topics[0])))
		await snap("coffee_talk")
	if talk().is_open:
		await end_talk()
	if ill(TREAT):
		await _install_again(TREAT, "by_it")
		check("nobody has to talk", not talk().is_open)


func _plugs_in() -> void:
	for port_id: String in _led_to:
		await _lead(port_id, _led_to[port_id])
	await wait(0.5)
	check("nobody has it again", not ill(REC) and not ill(TREAT), str(night()["has"]))
	await snap("plugs_in")


func _update_both() -> void:
	for id: String in [REC, TREAT]:
		if int(device(id)["patch"]) >= 2:
			continue
		await sit(id)
		await wait(0.8)
		await install(id)
		await restart(id)
		if id == REC:
			await let_in(REC, JOURNAL)
		await stand()
	check("the records open in the treatment room", works("journal"))


func copies() -> CareWindow:
	return ((play() as ClinicPlay).get("_care") as CarePlay).get("_copies") as CareWindow


func _kind_of(one: Dictionary) -> String:
	return "viktor" if str(one["kind"]) == "old" else str(one["kind"])


## In Copies: the place, the day as a leaf of the calendar, and the button. The newest one that can be opened.
func _put_back() -> void:
	await now_at("night_records")
	var best: Dictionary = {}
	for one: Dictionary in night()["nights"]:
		if bool(one["good"]) and (best.is_empty() or int(one["night"]) > int(best["night"])):
			best = one
	print("        there is ", night()["nights"])
	check("something can be put back", not best.is_empty())
	if best.is_empty():
		return
	await sit(REC)
	await wait(0.6)
	await screen_click(REC, centre_of((copies().get("_tasks") as Dictionary)["copies"] as Control))
	await wait(0.5)
	check("Copies is open", copies().visible)
	var kind: String = _kind_of(best)
	if str(copies().get("_chosen")) != kind:
		var table: Control = copies().get("_table")
		await screen_click(REC, table.global_position + Vector2(200, CareWindow.HEAD_ROW + CareWindow.ROW * (float(CareWindow.KINDS.find(kind)) + 0.5)))
		await wait(0.5)
	check("the place is chosen: " + kind, str(copies().get("_chosen")) == kind)
	if int(copies().get("_night")) != int(best["night"]):
		var leaves: CareWindow.Nights = copies().get("_strip") as CareWindow.Nights
		await screen_click(REC, leaves.global_position + leaves.leaf_of(int(best["night"])).get_center())
		await wait(0.4)
	check("the day is picked", int(copies().get("_night")) == int(best["night"]), str(copies().get("_night")))
	await snap("copies_at_night")
	var button: Button = (copies().get("_buttons") as Dictionary)[CareWindow.RESTORE]
	check("it can be put back", button.is_visible_in_tree() and not button.disabled, button.text)
	await screen_click(REC, centre_of(button))
	check("the records are back", await until(func() -> bool: return str(night()["records"]) == NightGuest.BACK, 4.0), str((copies().get("_message") as Label).text))
	await wait(CareWindow.BUSY + 0.4)
	await snap("copies_say_it")
	check("the whole list comes up", await until(func() -> bool: return list_window() != null and list_window().visible, 8.0))
	await snap("list_whole")
	await stand()


func _put_right() -> void:
	await _wipe_both()
	await _plugs_in()
	await _update_both()
	if str(night()["records"]) == NightGuest.LOST:
		await _put_back()
	check("all of it works", str(night()["state"]) == NightGuest.OVER, "%s, %s" % [night()["state"], firm()["clinic"].get("broken", "")])


# ---------------------------------------------------------------------------
# The morning

func _marks_of(kind: String) -> int:
	return ((game.get("_steps") as StepView).marks_now().filter(func(mark: Dictionary) -> bool: return str(mark.get("kind", "")) == kind)).size()


func _look_once_more() -> void:
	await now_at("guest_look")
	if lamps().dark().has_room_lights():
		check("the card asks for the light", await until(func() -> bool: return _marks_of("light") == 1, 3.0))
		await use_spot("light", "clinic")
	check("the light is out", not lamps().dark().has_room_lights())
	check("and nobody asks for it any more", seen("guest_look") or await until(func() -> bool: return _marks_of("light") == 0, 3.0))
	await look(IN_PASSAGE, Vector3(1.35, 1.5, (game.get("_devices") as Dictionary)["k_switch"].global_position.z))
	check("the wall is asleep", await until(func() -> bool: return seen("guest_look"), 8.0))
	await wait(1.0)
	await snap("wall_asleep")
	await now_at("guest_home")


func _leave_at_dawn() -> void:
	await use_spot("leave", spot_target())
	check("it is morning", await until(func() -> bool: return lamps().is_dawn and is_quiet(), 12.0))
	check("she talks at the door", await until(func() -> bool: return talk().is_open, 8.0))
	print("        Marja-Leena: ", await hear_out())
	await snap("dawn")


func _to_the_churchyard() -> void:
	await pick("drive")
	check("at the churchyard", await until(func() -> bool: return places().at == ChurchyardPlay.PLACE and is_quiet(), 40.0), places().at)
	check("the host says so", str(night()["state"]) == NightGuest.DAWN, str(night()["state"]))
	await now_at("night_churchyard")
	await wait(0.6)
	check("nothing on the card before hers are down", _grave_tags() == 0 and not (game.get("_hud") as Hud).step_text().contains("candle"), (game.get("_hud") as Hud).step_text())
	await snap("churchyard")


func _grave_tags() -> int:
	return (game.get("_marks") as GuideMarks).get("_marks").filter(func(one: Node3D) -> bool: return str((one.get_meta("use", {}) as Dictionary).get("kind", "")) == "grave").size()


func _put_candle() -> void:
	check("hers are down, and it is the player's turn", await until(func() -> bool: return spot_of("grave", "low") != null, 20.0))
	check("then the card, and a tag on each grave without a light", await until(func() -> bool: return _grave_tags() == 4, 3.0), str(_grave_tags()))
	await snap("her_candles")
	await use_spot("grave", "low", "a_grave_without_a_light")
	check("the candle is there", (night().get("marja", []) as Array).has("low"), str(night().get("marja", [])))
	await wait(2.0)
	await snap("the_candle")
	check("there is only one", spot_of("grave", "iron") == null)
	check("and then home", await until(func() -> bool: return places().is_garage() and is_quiet(), 40.0), places().at)
	check("the night has been", str(night().get("state", "")) == "" and (care()["done"] as Dictionary).has(Care.NIGHT), str(night().get("state", "")))
	await wait(1.0)
	await snap("home")
	print("        it cost the clinic: ", night().get("outcome", ""))


# ---------------------------------------------------------------------------
# The walks

func _night_card() -> void:
	await _called_out()
	await _look_at_the_wall()
	# Not home while it goes on.
	await use_spot("leave", spot_target())
	check("the door says why not", said() != "" and places().at == "clinic" and not talk().is_open, said())
	await _pull_the_plugs()
	await _read_the_screen()
	await _light()
	await _put_right()
	await _look_once_more()
	await _leave_at_dawn()
	await _to_the_churchyard()
	await _put_candle()


func _night_home() -> void:
	await _called_out()
	await _look_at_the_wall()
	for id: String in [REC, TREAT]:
		if ill(id):
			await use_spot("pc_power", id)
			check(id + " is off", (night()["off"] as Array).has(id))
	check("it is held", str(night()["state"]) == NightGuest.HELD, str(night()["pairs"]))
	await snap("switched_off")
	var day: int = int(firm()["day"])
	await use_spot("leave", spot_target())
	await snap("ask_before_home")
	await pick("home")
	check("home", await until(func() -> bool: return places().is_garage() and is_quiet() and int(firm()["day"]) > day, 40.0), places().at)
	await wait(1.0)
	check("the rest is there the next evening", str(night()["state"]) == NightGuest.HELD, str(night()["state"]))
	print("        the next evening: step ", step())
	await snap("next_evening")
	await home_to("clinic")
	check("she is there again", play().people.has(LampsPlay.MARJA))
	await _touch(REC, "Switch on")
	check("on again", not (night()["off"] as Array).has(REC))


func _night_half() -> void:
	await _called_out()
	await _look_at_the_wall()
	await _pull_the_plugs()
	await _left_and_back("with the plugs out")
	check("it is night there still", lamps().is_shown() and not lamps().dark().has_room_lights())
	check("the cupboard stands open", bool(play().room.call("is_door_open", "cupboard")))
	await _read_the_screen()
	await _put_right()
	await _look_once_more()
	await _leave_at_dawn()
	await _to_the_churchyard()
	game.call("_save")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	check("the game goes on among the graves", await until(func() -> bool: return places().at == ChurchyardPlay.PLACE and is_quiet(), 20.0), places().at)
	await _put_candle()
