extends "res://tests/play_through.gd"
## Plays the night the power is out, in the real room with mouse and keyboard, from a garage whose
## month is done.
##
##   godot --path . --script res://tests/walk_night.gd -- <folder for screenshots> 1920x1080 night

const START_SAVE := "res://tests/saves/v4_month_done.json"
const DOORWAY := Vector3(-0.35, 0, 2.55)
const BY_TRAILER := Vector3(-0.2, 0, 9.9)
const BY_GENERATOR := Vector3(-0.75, 0, 7.6)


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var saved: Dictionary = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(START_SAVE)) as Dictionary)
	check("the garage before the night can be saved", SaveFile.write(saved, SAVE))
	shot_number = 1
	await start_game()
	await _go_to_bed()
	await _in_the_dark()
	await _outside()
	await _power()
	await _load_in_the_middle()
	await _tell_and_sleep()
	print("WALK_NIGHT passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func night() -> Dictionary:
	return firm()["night"]


func _go_to_bed() -> void:
	print("== the phone rings")
	await wait(1.5)
	await snap("evening_before")
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await mouse(centre_of(button_starting(sheet("_calendar_sheet"), "Go home")))
	await _in_bed()
	check("the garage comes up", await until(func() -> bool: return not bool(game.get("_day_busy")), 30.0))
	check("it is the night", str(night()["state"]) == "on")


func bed() -> BedroomRoom:
	return game.get("_bed") as BedroomRoom


func bed_prompt() -> String:
	var tag: Control = bed().hud().get("_tag") as Control
	return (bed().hud().get("_tag_label") as Label).text if tag.visible else ""


func bed_is(phase: BedroomRoom.Phase) -> Callable:
	return func() -> bool: return bed() != null and bed().phase == phase


## Awake, the phone, and what Micke says, read to the end.
func _in_bed() -> void:
	check("the owner lies in bed", await until(bed_is(BedroomRoom.Phase.WAKING), 20.0))
	check("nothing of the garage is on the screen", not (game.get("_hud") as Hud).visible and not (game.get("_day_card") as Control).visible)
	check("the phone rings", await until(bed_is(BedroomRoom.Phase.RINGING), 20.0))
	await wait(2.4)
	await snap("phone")
	check("prompt: the phone", bed_prompt() == "Answer the phone", bed_prompt())
	await click_world()
	var said_there: Array = []
	var lines: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/night_words.json")) as Dictionary)["call"]
	for line: Variant in lines:
		if await until(func() -> bool: return bed() != null and bed().hud().spoken_text() == str(line), 30.0):
			said_there.append(line)
		if said_there.size() == 2:
			await wait(2.0)
			await snap("micke_in_bed")
	check("Micke says his four lines", said_there == lines, str(said_there))
	check("the time is shown", await until(bed_is(BedroomRoom.Phase.TIME), 30.0))
	await wait(0.6)
	await snap("time")
	check("and out of bed", await until(func() -> bool: return bed() == null, 20.0))


func _in_the_dark() -> void:
	print("== in the dark")
	await snap("dark_first_look")
	await expect_step("night_look", "It's Jocke")
	await snap("dark_jocke_on_the_phone")
	await look(Vector3(-0.3, 0, 0.4), Vector3(-0.5, 1.1, -2.7))
	await snap("dark_bench")
	await aim("Pc1Monitor", Vector3(0, 0, 0.9))
	check("the screen says it has no power", prompt().contains("no power"), prompt())
	await snap("dark_screen")
	await aim("WallSwitch", Vector3(0.25, 0, -0.9))
	check("prompt: light", prompt() == "Try the light switch", prompt())
	await snap("dark_switch")
	await click_world()
	await wait(0.6)
	check("it was looked at", bool(night()["looked"]))
	await expect_step("night_door", "I'm outside")


func _outside() -> void:
	print("== the door")
	await aim("GarageDoor", Vector3(0, 0, -1.3))
	check("prompt: door", prompt() == "Open the garage door", prompt())
	await snap("door_shut")
	await click_world()
	await wait(1.4)
	await snap("door_moving")
	await wait(2.2)
	check("the door is up", bool(night()["door"]))
	await expect_step("night_roll", "a diesel generator")
	await look(DOORWAY, Vector3(0.4, 1.0, 5.5))
	await snap("outside_loaded")
	await look(Vector3(0.6, 0, 7.0), Vector3(-0.2, 1.4, 2.0))
	await snap("garage_from_the_drive")
	await aim("Trailer", Vector3(0, 0, 0) + BY_TRAILER - (game.get_node("Trailer/UseTrailer") as Node3D).global_position)
	check("prompt: trailer", prompt() == "Roll the generator down with Jocke", prompt())
	await click_world()
	check("it is down in the state at once", await until(func() -> bool: return bool(night()["rolled"]), 3.0))
	for i: int in 9:
		await wait(0.72)
		await snap("roll_%d" % i)
	check("and light again", await until(func() -> bool: return not bool(game.get("_day_busy")), 30.0))
	await wait(0.5)
	await snap("outside_rolled")
	await look(DOORWAY, Vector3(-0.6, 0.7, 9.0))
	await snap("outside_rolled_from_the_door")
	await expect_step("night_lead", "Now the lead")


func _power() -> void:
	print("== power")
	await look(BY_GENERATOR, (game.get_node("Generator/UseOutlet") as Node3D).global_position)
	check("prompt: outlet", prompt() == "Plug the power strip in here", prompt())
	await snap("outlet")
	await click_world()
	await wait(0.6)
	check("the lead is in", int(night()["outlet"]) == 1)
	await expect_step("night_plugs", "650 watts")
	await look(BY_GENERATOR, (game.get_node("Generator/StartGenerator") as Node3D).global_position)
	check("prompt: cord", prompt() == "Pull the cord", prompt())
	await snap("cord")
	await click_world()
	await wait(2.0)
	await snap("pulling")
	await wait(3.6)
	await snap("too_much_for_it")
	await wait(1.6)
	check("too much, so it stopped", bool(night()["tripped"]) and not bool(night()["running"]), str(night()))
	await look(Vector3(-0.6, 0, -1.7), (game.get_node("Firm/PowerStrip/UseStrip") as Node3D).global_position)
	check("prompt: strip", prompt() == "Look at the power strip", prompt())
	await snap("strip_in_the_room")
	await click_world()
	await wait(0.6)
	check("the strip's sheet is open", sheet("_power_sheet").is_open)
	await snap("strip_sheet")
	for thing: String in ["radiator", "pc2"]:
		await mouse(centre_of((sheet("_power_sheet").get("_plugs") as Dictionary)[thing] as Control))
		await wait(0.4)
	await snap("strip_sheet_after")
	check("little enough is plugged in", int(night()["watts"]) <= 650, str(night()["watts"]))
	await esc_closes("_power_sheet")
	await look(Vector3(-0.45, 0, -2.05), Vector3(-0.45, 1.06, -2.96))
	await snap("plugs_hanging")
	await expect_step("night_start", "pull the cord")
	await look(BY_GENERATOR, (game.get_node("Generator/StartGenerator") as Node3D).global_position)
	await click_world()
	await expect_said("the strip was still in the wall", "That was stupid", 16.0)
	await expect_step("night_wall", "went backwards")
	await look(Vector3(-0.95, 0, -1.55), (game.get_node("Firm/StripFeed/UseWallPlug") as Node3D).global_position)
	check("prompt: the plug in the wall", prompt() == "Pull the strip's plug out of the wall", prompt())
	await click_world()
	await wait(0.6)
	check("the plug is out of the wall", not bool(night()["wall"]))
	check("the step is the cord again", await until(func() -> bool: return step() == "night_start", 3.0), step())
	await look(BY_GENERATOR, (game.get_node("Generator/StartGenerator") as Node3D).global_position)
	await click_world()
	await wait(5.6)
	check("it runs", bool(night()["running"]))
	await snap("running")
	await expect_step("night_tell", "little screen")
	await look(Vector3(-0.3, 0, 0.6), Vector3(-0.5, 1.1, -2.7))
	await wait(3.5)
	await snap("bench_with_power")
	await wait(9.0)
	await look(Vector3(-0.8, 0, -0.55), (game.get_node("Firm/Server/Screen/Hinge") as Node3D).global_position)
	await wait(1.0)
	await snap("who_is_in")



func _load_in_the_middle() -> void:
	print("== quit and come back in the middle of the night")
	await stop_game()
	await start_game()
	await wait(1.0)
	check("still the night", str(night()["state"]) == "on" and bool(night()["running"]))
	check("at the door", player.global_position.distance_to((game.get_node("NightStart") as Node3D).global_position) < 0.1)
	await snap("loaded")
	await look(DOORWAY, Vector3(0.4, 0.9, 5.0))
	await snap("loaded_outside")
	await sit("pc1")
	await wait(0.6)
	await snap("pc1_at_night")
	await stand()
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await snap("calendar_at_night")
	await mouse(centre_of(button_starting(sheet("_calendar_sheet"), "Go home")))
	await wait(1.0)
	check("not home before Micke knows", str(night()["state"]) == "on" and not bool(game.get("_day_busy")))
	await snap("not_home_yet")


func _tell_and_sleep() -> void:
	print("== Micke, and home")
	await aim("Mobile", Vector3(0.05, 0, 0.55))
	check("prompt: phone", prompt() == "Phone Micke", prompt())
	await snap("mobile")
	await click_world()
	await wait(3.0)
	await snap("micke_on_the_phone")
	check("he knows", bool(night()["told"]))
	await expect_step("night_home", "Go home and sleep")
	await snap("before_home")
	await go_home("Go home", "morning_card")
	check("the night is over", str(night()["state"]) == "done")
	await wait(1.0)
	await snap("next_evening")
	await expect_step("keep_on", "The power came back at half past six")
	await sit("pc1")
	await snap("morning_after_mail")
	await stand()
	check("the usual step is back", step() in ["keep_on", "box_here"], step())
	check("the generator, the trailer and he are gone", not (game.get_node("Generator") as Node3D).visible
			and not (game.get_node("Trailer") as Node3D).visible and not (game.get_node("JockeOutside") as Node3D).visible)
	check("Jocke is at his PC again", (game.get_node("Firm/Jocke") as Node3D).visible)
