extends "res://tests/walk_spring.gd"
## The week with the phone with mouse and keyboard: the letter, the night, the paper on the wall.
##
##   godot --path . --script res://tests/walk_phone_week.gd -- <folder for pictures> 1920x1080 <part>
##
## letter   the desk with two bills and an envelope, the letter read and laid back, and nobody who points at it
## bed      from the garage to bed, the two calls about the outboard, the pause menu, and the light on the ceiling
## street   a quarter to four: the call, the blind, down, the man, the coffee, the call back, the lamp that goes out, light, and the evening after
## loaded   closed in the middle of a call and opened again, no call back, and home
## asleep   nobody answers at all, and the night ends all the same
## monday   the paper: every name with the mouse on it, one that is chosen, another one, and after a load
## shop     the same night when Barometerboden came first, as far as his kitchen
## roofs    a spare road: nobody calls, coffee all the same, and the strip under the lamp
##
## With _low after the name (street_low) the graphics are on Low.

const PHONE := "res://tests/case_phone.gd"
const ROOFS := "res://tests/test_phone_roofs.gd"

var _low: bool = false


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	_low = mode.ends_with("_low")
	var part: String = mode.trim_suffix("_low")
	_case = (load(ROOFS if part == "roofs" else PHONE) as GDScript).new()
	await call("_part_" + part)
	for line: String in fps_lines:
		print("        ", line)
	print("WALK_PHONE_WEEK %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func its() -> Dictionary:
	return spring()["phone"]


func on_call() -> PhoneDesk:
	return (play() as OfficePlay).on_call


func start_game() -> void:
	await super()
	if _low:
		game.call("_on_graphics_changed", "Low")


# ---------------------------------------------------------------------------
# In the night there is another camera, another card and another sheet to talk in

func night() -> PhoneNightRoom:
	var its_play: PhoneNightPlay = game.get("_phone_night") as PhoneNightPlay if game != null else null
	return its_play.room if its_play != null else null


func talk() -> TalkSheet:
	return night().sheet if night() != null else super()


func prompt() -> String:
	if night() == null:
		return super()
	var tag: Control = night().hud().get("_tag") as Control
	return (night().hud().get("_tag_label") as Label).text if tag.visible else ""


func _card() -> String:
	if night() == null:
		return super()
	return (night().hud().get("_card_task") as Label).text + " | " + (night().hud().get("_card_where") as Label).text


func clock() -> String:
	return str(its()["night"]["clock"])


func _is_free(seconds: float = 20.0) -> void:
	check("the player can do something at %s" % clock(), await until(func() -> bool: return night() != null and night().is_free(), seconds))


## A game that was closed in the night begins there, behind the card all the time.
func _begin_at_night(h: GameHost) -> void:
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	check("it goes on in the night", await until(func() -> bool: return night() != null, 20.0))


## Turns the head to one of the things that can be clicked there, and sees that it is the one that answers.
func _aim_there(kind: String, wanted: String) -> bool:
	var spots: Array = (night().get("_spots") as Dictionary)[night().place()]
	for spot: Interactable in spots:
		if spot.kind != kind:
			continue
		night().set("_turned", true)
		for i: int in 3:
			var frame: Transform3D = Transform3D.IDENTITY if night().place() == PhoneNight.STREET else PhoneNightRoom.ROOM_AT
			var to: Vector3 = frame.affine_inverse() * night().to_local(spot.global_position) - (night().get("_eyes") as Vector3)
			await _by_mouse(Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())))
		await wait(0.15)
		var on: Interactable = night().call("_under_the_dot") as Interactable
		if on != null and on.kind == kind and prompt().begins_with(wanted):
			check("%s: %s" % [kind, prompt()], true)
			return true
	check("%s can be clicked from here" % kind, false, "[%s] at %s, card %s" % [prompt(), night().place(), _card()])
	return false


## The head is turned by the mouse itself, as the player does it, so a room that does not listen to the mouse is found out.
func _by_mouse(wanted: Vector2) -> void:
	var lens: float = tan(deg_to_rad((night().get("_camera") as Camera3D).fov * 0.5)) / tan(deg_to_rad(PhoneNightRoom.FOV * 0.5))
	var by: Vector2 = night().get("_turn") as Vector2 - wanted
	by.x = wrapf(by.x, -PI, PI)
	var motion := InputEventMouseMotion.new()
	motion.relative = by / (0.0022 * night().sensitivity * lens)
	Input.parse_input_event(motion)
	await process_frame
	await process_frame


func _click_there(kind: String, wanted: String) -> void:
	if await _aim_there(kind, wanted):
		await click_world()
	else:
		night().use(kind)          # so that the rest can be seen all the same
	await wait(0.3)


func _eyes_to(x: float, z: float) -> void:
	night().set("_eyes", Vector3(x, (night().get("_eyes") as Vector3).y, z))
	await wait(0.2)


func _look_to(yaw: float, pitch: float) -> void:
	night().set("_turned", true)
	night().set("_turn", Vector2(yaw, pitch))
	await wait(0.25)


func _answers(picture: String = "") -> void:
	check("it rings at " + clock(), await until(func() -> bool: return str(its()["rings"]) != "" and night().is_free(), 20.0), str(its()["rings"]))
	if picture != "":
		await snap(picture + "_rings")
	if night().place() == PhoneNight.STREET:
		await tap(KEY_F)
	else:
		await _click_there("phone", "Answer")
	check("somebody is there", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(0.6)
	print("        %s: %s" % [clock(), await hear_out()])
	if picture != "":
		await snap(picture + "_talk")


func _says(line: String) -> void:
	print("        you: %s\n        %s" % [line, await say(line)])


func _hangs_up() -> void:
	if talk().is_open:
		await end_talk()
	await wait(0.6)


## The eyes shut, and open again at another hour.
func _sleeps(wanted: String) -> void:
	await _click_there("sleep", "Sleep")
	await until(func() -> bool: return not night().is_free(), 2.0)
	await _is_free()
	check("it is %s" % wanted, clock() == wanted, "%s, said: %s, in the night: %s" % [clock(), (night().hud().get("_line") as Label).text if night().hud().get("_line") is Label else "", its()])


## Waits until the lamp on the digger looks in through the window.
func _light_on_the_ceiling(picture: String) -> void:
	check("orange light in the room", await until(func() -> bool: return night().beam_now() > 0.9, 12.0), str(night().beam_now()))
	await snap(picture)
	await until(func() -> bool: return night().beam_now() < 0.05, 12.0)
	await snap(picture + "_between")


func _until_monday() -> void:
	check("the next evening comes", await until(func() -> bool: return night() == null and not bool(game.get("_day_busy")), 60.0), step())
	await wait(1.5)
	check("the paper hangs there", str(its()["stage"]) == "monday", step())
	check("the player can walk", player.can_walk and player.can_look and Pointer.is_held())
	_where_we_are("the evening after the night")


# ---------------------------------------------------------------------------
# Before and after

func _part_letter() -> void:
	await _begin(_in_office(_case.call("week") as GameHost))
	_where_we_are("6 March")
	check("no tag points at the post", not Array(mark_texts()).any(func(text: String) -> bool: return text.contains("letter") or text.contains("Stadsn")), str(mark_texts()))
	check("nor does anybody say so", not said().contains("letter") and not _card().contains("Stadsn"), said() + _card())
	await look(at_desk(0.1, 0, 1.15), at_desk(0.15, 0.74, 0.05))
	await wait(0.5)
	await snap("desk")
	await look(at_desk(0.60, 0, 0.70), at_desk(0.61, 0.74, 0.0))
	await wait(0.4)
	await snap("post")
	await _click_thing("thing", PhoneDesk.LETTER, at_desk(0.60, 0, 0.72), "Pick up the letter from Stadsn")
	await _in_the_hand("the envelope")
	await snap("envelope")
	await click_world()
	check("it is read", await until(func() -> bool: return bool(its()["letter_read"]) and desk().hand.is_up() and str(desk().get("_doing")) == "reading", 4.0))
	await wait(0.6)
	await snap("letter")
	await click_world()
	await _is_down()
	await look(at_desk(0.60, 0, 0.70), at_desk(0.61, 0.74, 0.0))
	await wait(0.4)
	await snap("post_after")
	await _click_thing("thing", PhoneDesk.LETTER, at_desk(0.60, 0, 0.72), "Read the letter from Stadsn")
	await _in_the_hand("the letter")
	await click_world(MOUSE_BUTTON_RIGHT)
	await _is_down()
	await _saved_here()
	check("it lies there after a load, and has been read", spot_of("thing", PhoneDesk.LETTER) != null and bool(its()["opened"]))
	await look(at_desk(0.60, 0, 0.70), at_desk(0.61, 0.74, 0.0))
	await wait(0.4)
	await snap("post_after_load")


func _part_monday() -> void:
	var h: GameHost = _case.call("night") as GameHost
	h.submit(EndDayCommand.new())
	await _begin(_in_office(h))
	_where_we_are("that evening in the office")
	_tag("who has the phone")
	await look(Vector3(0.75, 0, 2.2), Vector3(2.08, 1.72, 1.72))
	await wait(0.4)
	await snap("wall")
	await _click_thing("thing", PhoneDesk.PAPER, Vector3(1.15, 0, 2.05), "Decide who has the phone")
	var sheet_there: RotaSheet = on_call().sheet
	check("the paper is up", await until(func() -> bool: return sheet_there.is_open, 2.0))
	await wait(0.6)
	await _on_paper(sheet_there, "who has the phone")
	await snap("paper")
	check("nobody can choose Zeb", not sheet_there.buttons.has("zeb") and sheet_there.buttons.size() >= 4, str(sheet_there.buttons.keys()))
	for who: String in sheet_there.buttons:
		await _over(sheet_there.buttons[who] as Control)
		await snap("pencil_" + who)
	for who: String in ["staff", "nobody", "jocke", "player"]:
		await mouse(centre_of(sheet_there.buttons[who] as Control))
		await wait(0.7)
		check(who + " is written there", str(its()["rota"]) == who and not sheet_there.buttons.has(who), str(its()["rota"]))
		await _on_paper(sheet_there, who)
		await snap("written_" + who)
	await mouse(centre_of(sheet_there.buttons["jocke"] as Control))
	await wait(0.7)
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("the paper is put away", not sheet_there.is_open and Pointer.is_held())
	_where_we_are("decided")
	await look(Vector3(1.15, 0, 2.05), Vector3(2.08, 1.79, 1.682))
	await wait(0.4)
	await snap("wall_after")
	await _saved_here()
	await _click_thing("thing", PhoneDesk.PAPER, Vector3(1.15, 0, 2.05), "See who has the phone")
	await wait(0.5)
	await snap("after_load")
	check("it holds after a load", str(its()["rota"]) == "jocke" and on_call().sheet.is_open)


func _over(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * centre_of(control)
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await wait(0.25)


# ---------------------------------------------------------------------------
# The night

func _part_bed() -> void:
	await _begin(_case.call("friday") as GameHost)
	_where_we_are("Friday 20 March")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await wait(0.4)
	await snap("calendar")
	var home: Button = button_starting(sheet("_calendar_sheet"), "Go home")
	check("there is a way home", home != null)
	if home == null:
		return
	await mouse(centre_of(home))
	check("the card says who has the phone", await until(func() -> bool: return (game.get("_day_label") as Label).text.contains("This week"), 12.0), (game.get("_day_label") as Label).text)
	await wait(0.4)
	await snap("card")
	check("then it is night", await until(func() -> bool: return night() != null, 20.0))
	await _is_free()
	await snap("eyes_open")
	print("        card: ", _card())
	await _answers("rune")
	await _says("outboard")
	await _says("wrong")
	await _hangs_up()
	print("        card: ", _card())
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("the pause menu", sheet("_pause").is_open)
	await snap("pause")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("and back in bed", not sheet("_pause").is_open and night().is_free() and Pointer.is_held())
	await _click_there("phone", "Look at the time")
	await wait(0.3)
	await snap("time")
	await _sleeps("22:54")
	await _answers()
	await _says("missing")
	await _says("other")
	await _says("swapped")
	await _hangs_up()
	await _sleeps("01:20")
	await _answers("first")
	await _says("ask")
	await _says("asked_what")
	await snap("first_asked")
	await _says("night")
	await _hangs_up()
	check("nothing says that there is a light outside", not _card().contains("light") and not _card().contains("window"), _card())
	await _look_to(PhoneNightRoom.LOOKS_UP.x, PhoneNightRoom.LOOKS_UP.y)
	await _light_on_the_ceiling("ceiling")
	await _look_to(PhoneNightRoom.RESTS.x, PhoneNightRoom.RESTS.y)
	await _light_on_the_ceiling("from_the_pillow")
	await measure("in bed, with the light")
	await _look_to(-1.5, 0.0)
	await _click_there("rise", "Get up")
	await _is_free()
	await _click_there("lie_down", "Lie down again")
	await _is_free()
	check("in bed again", night().place() == PhoneNight.BED)


func _part_street() -> void:
	var h: GameHost = _case.call("night") as GameHost
	_case.call("to_third", h)
	await _begin_at_night(h)
	await _is_free()
	await _answers("third")
	await _says("find_out")
	await _hangs_up()
	print("        card: ", _card())
	await snap("promised")
	await _click_there("rise", "Get up")
	await _is_free()
	check("on two feet", night().place() == PhoneNight.UP)
	await snap("up")
	await _aim_there("blind", "Pull up the blind")
	await click_world()
	await wait(1.6)
	await snap("window")
	await _eyes_to(0.80, -0.20)
	await _look_to(-PI * 0.5, -0.45)
	await snap("down_from_the_window")
	await measure("at the window")
	await _click_there("dress", "Put on your trousers")
	check("down in the street", await until(func() -> bool: return night().place() == PhoneNight.STREET and night().is_free(), 20.0))
	await snap("street")
	print("        card: ", _card())
	var was: Vector3 = night().get("_eyes")
	key(KEY_W, true)
	await wait(2.0)
	key(KEY_W, false)
	check("it can be walked", (night().get("_eyes") as Vector3).distance_to(was) > 1.0, str(night().get("_eyes")))
	await _eyes_to(-0.6, 13.6)
	await _look_to(PI + 0.55, -0.12)
	await snap("the_hole_from_the_pavement")
	await _eyes_to(1.7, 16.2)
	await _look_to(PI + 0.42, -0.62)
	await snap("the_hole")
	await _look_to(0.02, 0.18)
	await snap("our_house")
	await measure("in the street")
	await _click_there("man", "Talk to the man in the hole")
	await wait(0.7)
	await snap("man")
	print("        ", await hear_out())
	for line: String in ["letter", "long", "drops", "coffee"]:
		await _says(line)
	await snap("coffee")
	await _says("bye")
	await _hangs_up()
	await snap("cup_in_the_hand")
	check("before four: " + clock(), clock() < "04:00")
	await tap(KEY_F)
	check("the call back", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(0.6)
	print("        ", await hear_out())
	await snap("calls_back")
	for line: String in ["what", "half_past", "write_no", "bye"]:
		await _says(line)
	await _hangs_up()
	print("        card: ", _card())
	await _eyes_to(3.6, 15.9)
	await _click_there("wait", "Stay for a while")
	await until(func() -> bool: return night().is_free(), 12.0)
	await _eyes_to(1.7, 16.2)
	await _look_to(PI + 0.10, -0.38)
	check("the lamp still burns when the eyes open", not night().street.mended and clock() == "04:26", clock())
	await snap("before_it_goes_out")
	check("and then it goes out", await until(func() -> bool: return night().street.mended, 8.0))
	await wait(1.2)
	await snap("the_green_light")
	await _click_there("man", "Talk to him")
	await wait(0.6)
	print("        ", await hear_out())
	await snap("man_after")
	await _says("bye")
	await _hangs_up()
	await _eyes_to(3.6, 15.9)
	await _click_there("wait", "Stay for a while")
	await until(func() -> bool: return night().is_free(), 12.0)
	check("it is five", clock() == "05:00", clock())
	await _look_to(0.35, 0.25)
	await snap("light_over_the_house")
	print("        card: ", _card())
	check("nobody says that the player may go to bed", not _card().to_lower().contains("bed"), _card())
	await _eyes_to(-0.7, 5.1)
	await _click_there("home", "Go in and up again")
	check("up again", await until(func() -> bool: return night().place() == PhoneNight.UP and night().is_free(), 12.0))
	await _click_there("lie_down", "Lie down again")
	await _is_free()
	await snap("bed_in_the_morning")
	await _click_there("sleep", "Sleep")
	await _until_monday()
	await snap("monday")


func _part_loaded() -> void:
	var h: GameHost = _case.call("night", "homes", "malin", true) as GameHost
	_case.call("to_third", h)
	h.submit(PhoneNightCommand.new("answer"))
	await _begin_at_night(h)
	check("the call goes on where it was", await until(func() -> bool: return night() != null and talk().is_open, 15.0))
	await wait(0.6)
	print("        ", await hear_out())
	await snap("in_the_middle")
	await _says("knew")
	await _hangs_up()
	print("        card: ", _card())
	await stop_game()
	await start_game()
	check("in the night again", await until(func() -> bool: return night() != null and night().is_free(), 20.0))
	check("at the same hour", clock() < "04:00" and str(its()["rings"]) == "", clock())
	await _click_there("sleep", "Sleep")
	await until(func() -> bool: return not night().is_free(), 2.0)
	await _is_free()
	for i: int in 4:
		if night() == null or bool(its()["night"]["over"]):
			break
		if str(its()["rings"]) != "":
			await _answers()
			await _says("dont_know" if (its()["night"]["choices"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "dont_know") else "bye")
			await _hangs_up()
		await _click_there("sleep", "Sleep")
		await until(func() -> bool: return not night().is_free(), 2.0)
		await _is_free()
	check("it is morning", bool(its()["night"]["over"]), clock())
	await snap("morning_in_bed")
	await _click_there("sleep", "Sleep")
	await _until_monday()
	await snap("monday")
	check("the weekend is not announced once more", (game.get("_after_day") as PackedStringArray).is_empty(), str(game.get("_after_day")))


## Nobody touches the mouse but to sleep: every call rings out by itself.
func _part_asleep() -> void:
	Engine.time_scale = 4.0
	await _begin_at_night(_case.call("night") as GameHost)
	for i: int in 8:
		await _is_free(30.0)
		if bool(its()["night"]["over"]):
			break
		if str(its()["rings"]) != "":
			check("it stops by itself at " + clock(), await until(func() -> bool: return str(its()["rings"]) == "" and night().is_free(), 30.0))
		print("        %s card: %s" % [clock(), _card()])
		await _click_there("sleep", "Sleep")
		await until(func() -> bool: return not night().is_free(), 2.0)
	await _is_free(30.0)
	check("it is morning", bool(its()["night"]["over"]), clock())
	await _click_there("sleep", "Sleep")
	await _until_monday()


func _part_shop() -> void:
	var h: GameHost = _case.call("night", "shop") as GameHost
	_case.call("to_first", h)
	await _begin_at_night(h)
	await _is_free()
	await _answers("lagerlund")
	for line: String in ["ask", "asked_what", "night"]:
		await _says(line)
	await _hangs_up()
	await _sleeps("03:45")
	await _answers("bergen")
	await _says("find_out")
	await _hangs_up()
	print("        card: ", _card())


func _part_roofs() -> void:
	var h: GameHost = _case.call("_with_a_road") as GameHost
	h.submit(EndDayCommand.new())
	_case.call("to_first", h)
	h.submit(PhoneNightCommand.new("let_ring"))
	await _begin_at_night(h)
	await _is_free()
	await _look_to(PhoneNightRoom.LOOKS_UP.x, PhoneNightRoom.LOOKS_UP.y)
	await _light_on_the_ceiling("ceiling")
	await _click_there("sleep", "Sleep")
	await until(func() -> bool: return not night().is_free(), 2.0)
	await _is_free()
	check("nobody has called: it is five", clock() == "05:00" and str(its()["rings"]) == "", clock())
	await _click_there("sleep", "Sleep")
	await _until_monday()
	await stop_game()
	var file: GameHost = _case.call("host") as GameHost
	check("it is saved", file.load_save(SaveFile.read(SAVE)))
	await _begin(_in_office(file))
	print("        the lamp hangs at: ", (play().room as OfficeRoom).start_lamp_at)
	check("the strip is under the lamp", (play().room as OfficeRoom).start_lamp_at != "window" or play().room.get_node_or_null("UnderTheLamp") != null)
	await look(Vector3(0.1, 0, 2.3), Vector3(0.105, 2.0, 3.35))
	await wait(0.5)
	await snap("strip")
	await look(Vector3(0.1, 0, 0.6), Vector3(0.105, 1.7, 3.35))
	await wait(0.5)
	await snap("window_from_the_room")
