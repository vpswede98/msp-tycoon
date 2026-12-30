extends "res://tests/walk_night.gd"
## The night from an evening somebody has played: home, the bed, the garage, and on until the generator
## stands on the drive. Before that everything one can get up to in bed.
##
##   godot --path . --script res://tests/walk_bed.gd -- <pictures> 3440x1440 <a name> <the save, which is only read> [read|pause|new|wild|idle] [Low]

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	shot_number = 1
	var parts: PackedStringArray = args[4].split(",") if args.size() > 4 else PackedStringArray(["read", "pause", "new", "wild", "idle"])
	for part: String in parts:
		await wait(0.3)
		await _evening_before()
		match part:
			"read": await _read_it()
			"pause": await _pause_and_quit()
			"new": await _new_game()
			"wild": await _wildly()
			"idle": await _nothing()
	print("WALK_BED passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _evening_before() -> void:
	await stop_game()
	SaveFile.write(JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[3])) as Dictionary, SAVE)
	await start_game()
	await wait(1.5)
	if OS.get_cmdline_user_args().size() > 5:
		game.call("_on_graphics_changed", OS.get_cmdline_user_args()[5])


func _home() -> void:
	await use_thing("WallCalendar", CALENDAR_FROM, "Look at the calendar", "_calendar_sheet")
	await mouse(centre_of(button_starting(sheet("_calendar_sheet"), "Go home")))


func _up() -> void:
	check("the garage comes up", await until(func() -> bool: return bed() == null and not bool(game.get("_day_busy")), 90.0))
	check("it is the night", str(night()["state"]) == "on")
	check("the camera is the owner's own again", player.camera().current and is_equal_approx(player.camera().fov, Player.FOV))
	check("and so is the paper", (game.get("_hud") as Hud).visible and not (game.get("_day_card") as Control).visible)


func _read_it() -> void:
	print("== read to the end, and on to the generator")
	await _home()
	await _in_bed()
	await _up()
	await _in_the_dark()
	await _outside()
	await look(BY_GENERATOR, (game.get_node("Generator/UseOutlet") as Node3D).global_position)
	check("the generator can be reached", prompt() == "Plug the power strip in here", prompt())


func _pause_and_quit() -> void:
	print("== Escape in bed, and back")
	await _home()
	await until(bed_is(BedroomRoom.Phase.RINGING), 30.0)
	await wait(1.6)
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("Escape opens the pause", sheet("_pause").is_open and not Pointer.is_held())
	await snap("pause_in_bed")
	var stood: float = float(bed().get("_clock"))
	await wait(0.7)
	check("the bed waits meanwhile", is_equal_approx(stood, float(bed().get("_clock"))))
	await tap(KEY_ESCAPE)
	await wait(0.8)
	check("Escape goes back to bed", not sheet("_pause").is_open and Pointer.is_held() and float(bed().get("_clock")) > stood)
	check("and the garage's papers stay away", not (game.get("_hud") as Hud).visible)
	await click_world()
	await until(bed_is(BedroomRoom.Phase.CALL), 10.0)
	await wait(0.7)
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("in the middle of the call as well", sheet("_pause").is_open)
	await snap("pause_in_the_call")
	await mouse(centre_of(button_starting(sheet("_pause"), "Resume")))
	await wait(0.6)
	check("a button leads back too", not sheet("_pause").is_open and bed().phase == BedroomRoom.Phase.CALL)
	await _up()

	print("== quit in bed, and load")
	await _evening_before()
	await _home()
	await until(bed_is(BedroomRoom.Phase.RINGING), 30.0)
	await wait(1.0)
	await stop_game()
	await start_game()
	await wait(1.0)
	check("loaded, it is the night in the garage", str(night()["state"]) == "on" and bed() == null)
	check("by the door", player.global_position.distance_to((game.get_node("NightStart") as Node3D).global_position) < 0.1)
	await snap("loaded_after_bed")
	await expect_step("night_look", "It's Jocke")


func _new_game() -> void:
	print("== a new game from bed")
	await _home()
	await until(bed_is(BedroomRoom.Phase.RINGING), 30.0)
	await tap(KEY_ESCAPE)
	await wait(0.5)
	(game.get("_evenings") as Evenings).call("_start_over")
	check("up from bed", await until(func() -> bool: return bed() == null and not bool(game.get("_day_busy")), 20.0))
	await wait(1.0)
	await snap("started_over_in_bed")
	check("it is the first evening", int(firm()["day"]) == 0 and str(night()["state"]) == "none" and step() == "cable_pc1", step())


func _wildly() -> void:
	print("== clicking wildly")
	await _home()
	var end: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < end and (bool(game.get("_day_busy")) or bed() != null):
		await click_world(MOUSE_BUTTON_RIGHT if randf() < 0.2 else MOUSE_BUTTON_LEFT)
		await tap([KEY_SPACE, KEY_W, KEY_ENTER, KEY_F1, KEY_C][randi_range(0, 4)])
	print("        out of bed %.1f s before the minute was over" % (float(end - Time.get_ticks_msec()) / 1000.0))
	await _up()


func _nothing() -> void:
	print("== nothing for a minute")
	await _home()
	await until(bed_is(BedroomRoom.Phase.RINGING), 30.0)
	await wait(62.0)
	check("it still rings", bed_is(BedroomRoom.Phase.RINGING).call())
	await click_world()
	await _up()
