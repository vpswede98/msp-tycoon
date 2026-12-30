extends "res://tests/walk_night.gd"
## Plays what happens when the player switches the generator off again, or takes the power in another
## way, in the real room with mouse and keyboard. It starts from the night with the generator running.
##
##   godot --path . --script res://tests/walk_night_again.gd -- <folder for screenshots> 3440x1440 again

const BY_STRIP := Vector3(-0.6, 0, -1.7)


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var host := GameHost.new(1)
	check("the evening before loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(START_SAVE)) as Dictionary)))
	for command: NetCommand in [EndDayCommand.new(), NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false),
			PlugCommand.new("pc2", false), GeneratorLeadCommand.new(1), StartGeneratorCommand.new(), WallPlugCommand.new(false), StartGeneratorCommand.new()]:
		check(command.type_name(), bool(host.submit(command)["ok"]))
	check("the night can be saved", SaveFile.write(host.to_save(), SAVE))
	shot_number = 1
	await start_game()
	await wait(1.0)
	await _told_first()
	await _a_moment_off()
	await _switched_off()
	await _too_much()
	await _plug_and_no_answer()
	await _load_while_it_rings()
	await _home()
	print("WALK_NIGHT_AGAIN passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func mobile() -> MobileView:
	return game.get_node("Mobile") as MobileView


func figure_light() -> float:
	return float(game.get_node("FarFigure").call("phone_light"))


func ring_player() -> AudioStreamPlayer3D:
	return (game.get("_night") as NightScene).get("_ring") as AudioStreamPlayer3D


func to_the_generator(what: String) -> void:
	await look(BY_GENERATOR, (game.get_node("Generator/StartGenerator") as Node3D).global_position)
	check("prompt: " + what, prompt() == what, prompt())


func click_plug(thing: String) -> void:
	await look(BY_STRIP, (game.get_node("Firm/PowerStrip/UseStrip") as Node3D).global_position)
	await click_world()
	await wait(0.6)
	check("the strip's sheet is open", sheet("_power_sheet").is_open)
	await mouse(centre_of((sheet("_power_sheet").get("_plugs") as Dictionary)[thing] as Control))
	await wait(0.4)
	await esc_closes("_power_sheet")


## Pull the cord and wait for the engine.
func start_it() -> void:
	await to_the_generator("Pull the cord")
	await click_world()
	check("it runs", await until(func() -> bool: return bool(night()["running"]) and not (game.get("_night") as NightScene).is_starting(), 15.0))


func at_the_phone(what: String) -> void:
	await aim("Mobile", Vector3(0.05, 0, 0.55))
	check("prompt: " + what, prompt() == what, prompt())


## Listens to a whole call and writes down every line of it.
## Meanwhile somebody across the street is on the phone too.
func call_lines(name: String, seconds: float = 60.0) -> String:
	check("his phone is lit", await until(func() -> bool: return figure_light() > 0.9, 1.5))
	var heard := PackedStringArray()
	var began: int = Time.get_ticks_msec()
	while bool(game.get("_on_phone")) and Time.get_ticks_msec() - began < int(seconds * 1000.0):
		var now: String = said()
		if now != "" and (heard.is_empty() or heard[-1] != now):
			heard.append(now)
			await until(func() -> bool: return not (game.get("_hud") as Hud).is_writing(), 9.0)
			await snap("%s_%d" % [name, heard.size()])
		await process_frame
	check(name + ": the call ends", not bool(game.get("_on_phone")))
	check("and it does not go out with the click", figure_light() > 0.9)
	check("but a moment later", await until(func() -> bool: return figure_light() == 0.0, 3.5))
	for line: String in heard:
		print("        | ", line)
	return "\n".join(heard)


func rings_within(from: float, to: float) -> void:
	await wait(from)
	check("not before", not mobile().is_ringing())
	check("the phone rings", await until(func() -> bool: return mobile().is_ringing(), to - from))
	check("with a sound from where it lies", ring_player().playing and ring_player().global_position.distance_to(mobile().global_position) < 0.05)


func _told_first() -> void:
	print("== Micke is told the first time")
	await expect_step("night_tell", "little screen")
	await at_the_phone("Phone Micke")
	await click_world()
	check("the first words", (await call_lines("first_tell")).contains("somebody has bid"))
	await expect_step("night_home", "Go home and sleep")
	check("nobody across the street is on the phone now", figure_light() == 0.0)


func _a_moment_off() -> void:
	print("== off and on again")
	await to_the_generator("Turn the generator off")
	await click_world()
	check("it is off", await until(func() -> bool: return not bool(night()["running"]), 3.0))
	await expect_said("Jocke says what it means, once", "Quiet again")
	await snap("jocke_quiet_again")
	await start_it()
	await wait(11.0)
	check("nobody rings about that", not mobile().is_ringing() and int(night()["calls"]) == 0 and bool(night()["told"]))
	check("and it is time to go home", step() == "night_home", step())


func _switched_off() -> void:
	print("== switched off, and left off")
	await to_the_generator("Turn the generator off")
	await click_world()
	await rings_within(7.0, 13.0)
	check("he does not say it twice", not said().contains("Quiet again"), said())
	await look(BY_GENERATOR, mobile().global_position)
	await snap("rings_from_the_drive")
	check("he lets it ring with the phone at his ear", await until(func() -> bool: return figure_light() > 0.9, 1.0), str(figure_light()))
	await expect_step("night_ringing", "phone's ringing")
	await look(Vector3(-0.3, 0, -0.6), mobile().global_position)
	await snap("rings_in_the_garage")
	await at_the_phone("Answer the phone")
	await snap("rings_close")
	await click_world()
	check("it is quiet", await until(func() -> bool: return not mobile().is_ringing() and not ring_player().playing, 2.0))
	await wait(0.3)
	check("nobody phones somebody they are talking to", prompt() == "Micke is on the phone", prompt())
	# Whoever talks can walk about meanwhile, and look out.
	await look(Vector3(0.6, 0, -1.6), game.get_node("FarFigure").global_position + Vector3(0, 1.5, 0))
	var stood: Vector3 = player.global_position
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	check("nothing holds the player during the call", player.global_position.distance_to(stood) > 1.0 and bool(game.get("_on_phone")))
	await snap("out_through_the_door_while_talking")
	var heard: String = await call_lines("switched_off")
	check("he hears what it was", heard.contains("are you okay") and heard.contains("a generator") and heard.contains("ring me"), heard)
	await wait(2.0)
	await snap("after_the_call")
	check("the step leads back", step() == "night_start", step())
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await mouse(centre_of(button_starting(sheet("_calendar_sheet"), "Go home")))
	await wait(1.0)
	await snap("not_home_when_it_is_off")
	check("nobody goes home from it", str(night()["state"]) == "on" and not bool(game.get("_day_busy")))
	await start_it()
	await expect_step("night_tell", "Everybody gets in again")
	await snap("tell_him_again")
	await at_the_phone("Phone Micke")
	await click_world()
	check("other words", (await call_lines("told_again")).contains("still there"))
	await expect_step("night_home", "Go home")


func _too_much() -> void:
	print("== the radiator goes in, and it is mended while the phone rings")
	await click_plug("radiator")
	check("it stops", await until(func() -> bool: return bool(night()["tripped"]), 3.0))
	await rings_within(6.0, 20.0)
	await click_plug("radiator")
	await start_it()
	check("it still rings", mobile().is_ringing())
	await at_the_phone("Answer the phone")
	await click_world()
	var heard: String = await call_lines("too_much")
	check("what it was, and that it is back", heard.contains("too much plugged in") and heard.contains("now it's back"), heard)
	check("he knows", bool(night()["told"]))
	await expect_step("night_home", "Go home")


func _plug_and_no_answer() -> void:
	print("== a plug, and nobody answers")
	await click_plug("server")
	await rings_within(6.0, 14.0)
	check("it rings out", await until(func() -> bool: return not mobile().is_ringing(), 38.0))
	await expect_said("Jocke says who it was", "That was Micke")
	await snap("rang_out")
	check("the step is about the plug", step() == "night_needed", step())
	await rings_within(18.0, 30.0)
	check("a second time", int(night()["rings"]) == 2)


func _load_while_it_rings() -> void:
	print("== quit and come back while it rings")
	await stop_game()
	await start_game()
	check("it rings again", await until(func() -> bool: return mobile().is_ringing() and ring_player().playing, 4.0))
	await snap("loaded_ringing")
	await at_the_phone("Answer the phone")
	await click_world()
	var heard: String = await call_lines("the_last_call")
	check("he rang before, and it is the last time", heard.contains("i rang before") and heard.contains("the plug for the server") and heard.contains("won't ring any more"), heard)
	await click_plug("server")
	await expect_step("night_tell", "Everybody gets in again")
	await at_the_phone("Phone Micke")
	await click_world()
	await call_lines("told_for_the_last_time")
	await to_the_generator("Turn the generator off")
	await click_world()
	await wait(14.0)
	check("he does not ring any more", not mobile().is_ringing() and not bool(night()["call_due"]))
	await start_it()


func _home() -> void:
	print("== home")
	await expect_step("night_home", "Go home")
	await go_home("Go home", "morning_card")
	check("the night is over", str(night()["state"]) == "done")
	check("the phone is quiet and gone", not mobile().is_ringing() and not mobile().visible and not ring_player().playing)
	await wait(1.0)
	await snap("next_evening")
