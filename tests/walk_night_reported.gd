extends "res://tests/walk_night_wall.gd"
## What somebody who played the night from its pictures ran into, in the real room: a sheet that said something else
## than the card, a generator nobody had heard of, a tank that could not be clicked, a phone that went quiet too soon,
## and a torch on the wrong side of a wall.
##
##   godot --path . --script res://tests/walk_night_reported.gd -- <folder for pictures> 1920x1080 reported


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var host := GameHost.new(1)
	check("the evening before loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(START_SAVE)) as Dictionary)))
	host.submit(EndDayCommand.new())
	var woken: Dictionary = host.to_save()
	for command: NetCommand in [NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false), PlugCommand.new("pc2", false), GeneratorLeadCommand.new(1)]:
		check(command.type_name(), bool(host.submit(command)["ok"]))
	var ready_to_start: Dictionary = host.to_save()
	# As the player had it: only computers in, 650 watts, and the customers' things out.
	for thing: String in ["fibre", "router5", "router", "switch", "switch8"]:
		host.submit(PlugCommand.new(thing, false))
	host.submit(PlugCommand.new("pc2", true))
	var full: Dictionary = host.to_save()
	host.submit(PlugCommand.new("pc2", false))
	var missing: Dictionary = host.to_save()
	shot_number = 1
	await _before_jocke(woken)
	await _sheet_and_card(full, "Make room for", true)
	await _sheet_and_card(missing, "Put one plug back in", false)
	await _the_whole_machine(ready_to_start)
	await _against_a_wall()
	await _stops_again()
	await _the_phone(ready_to_start)
	print("WALK_NIGHT_REPORTED passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func strip_sheet() -> Sheet:
	return sheet("_power_sheet")


## Everything that can be read on the sheet of the strip.
func on_the_sheet() -> String:
	var lines := PackedStringArray()
	for node: Node in strip_sheet().find_children("*", "", true, false):
		if (node is Label or node is Button) and (node as Control).is_visible_in_tree():
			lines.append(str(node.get("text")))
	return "\n".join(lines)


func open_strip() -> void:
	await look(Vector3(-0.55, 0, -1.55), (game.get_node("Firm/PowerStrip/UseStrip") as Node3D).global_position)
	check("prompt: the strip", prompt() == "Look at the power strip", prompt())
	await click_world()
	check("its sheet is open", await until(func() -> bool: return strip_sheet().is_open, 2.0))
	await wait(0.5)


func _before_jocke(save: Dictionary) -> void:
	print("== the strip before anybody has said a word about a generator")
	await _begin_from(save)
	# The lines on the phone in bed have to be over first.
	await until(func() -> bool: return player.can_walk, 90.0)
	await look(Vector3(-0.8, 0, -0.9), (game.get_node("Firm/WallCalendar") as Node3D).global_position + Vector3(0, -0.12, 0))
	await snap("calendar_crossed")
	await open_strip()
	var words: String = on_the_sheet().to_lower()
	check("it says that there is no power", words.contains("has no power"), words)
	check("and nothing about a generator", not words.contains("generator") and not words.contains("too much") and not words.contains("outlet"), words)
	check("no reality note yet", not words.contains("reality note"))
	await snap("strip_before_jocke")
	check("looking is not doing: the step is the same", step() == "night_look", step())
	await esc_closes("_power_sheet")
	await look(Vector3(-0.55, 0, -1.7), (game.get_node("Firm/PowerStrip/UseStrip") as Node3D).global_position)
	await snap("strip_lamp_without_power")


func _sheet_and_card(save: Dictionary, card: String, with_room: bool) -> void:
	print("== the sheet and the card: " + card)
	await _begin_from(save)
	await expect_step("night_needed", "Don't start it yet")
	check("the card", (game.get("_hud") as Hud).get("_card_task").text.begins_with(card))
	await open_strip()
	var words: String = on_the_sheet()
	check("the sheet does not call it ready", not words.contains("low enough"), words)
	check("it names the same thing", words.contains("The plug for the fibre box is out"), words)
	check("and what has to come out first", words.contains("First pull out") == with_room, words)
	await snap("sheet_says_" + ("room" if with_room else "put_in"))
	await esc_closes("_power_sheet")


func _the_whole_machine(save: Dictionary) -> void:
	print("== all of the generator is the generator")
	await _begin_from(save)
	var machine: Node3D = game.get_node("Generator") as Node3D
	for place: Array in [["the tank", Vector3(0.05, 0.56, -0.05)], ["the middle", Vector3(0.0, 0.40, 0.0)], ["the wheel end", Vector3(0.22, 0.30, 0.0)]]:
		await look(BY_GENERATOR, machine.to_global(place[1]))
		check("prompt on " + str(place[0]), prompt() == "Pull the cord", prompt())
	await look(BY_GENERATOR, (machine.get_node("UseOutlet") as Node3D).global_position)
	check("the outlets are still the outlets", prompt() == "Pull the lead out of the generator", prompt())
	await look(BY_GENERATOR, machine.to_global(Vector3(0.05, 0.56, -0.05)))
	await snap("dot_on_the_tank")


## With the face against something the light still falls on it.
func _against_a_wall() -> void:
	print("== the torch with a wall in front of it")
	var torch: Node3D = game.get_node("Torch") as Node3D
	for place: Array in [["back_wall", Vector3(1.0, 0, -2.6), Vector3(1.0, 1.5, -3.0)], ["side_wall", Vector3(-1.45, 0, 0.9), Vector3(-1.8, 1.4, 0.9)], ["corner", Vector3(1.4, 0, -2.6), Vector3(1.8, 1.5, -3.0)]]:
		await look(place[1], place[2])
		await wait(0.6)
		var eyes: Vector3 = player.camera().global_position
		var lamp: Vector3 = (torch.get_node("Beam") as Node3D).global_position
		var between: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, lamp, 1))
		check(str(place[0]) + ": nothing between the eyes and the lamp", between.is_empty(), "eyes %s lamp %s" % [eyes, lamp])
		await snap("torch_" + str(place[0]))
	await look(Vector3(0.0, 0, 0.6), Vector3(-0.5, 1.2, -3.0))
	await wait(0.6)
	await snap("torch_far")


## The second time it stops from the plug in the wall somebody says so, long enough to be read.
func _stops_again() -> void:
	print("== started twice with the strip in the wall")
	await to_the_cord()
	await click_world()
	check("the first time", await until(func() -> bool: return said().contains("That was stupid"), 25.0), said())
	await until(func() -> bool: return said() == "", 40.0)
	await to_the_cord()
	var clicked: int = Time.get_ticks_msec()
	await click_world()
	check("he says why", await until(func() -> bool: return said().contains("plugged into the wall"), 15.0), said())
	var from: int = Time.get_ticks_msec()
	await snap("stopped_again")
	await until(func() -> bool: return not said().contains("plugged into the wall"), 20.0)
	print("        said %.1f s after the click, for %.1f s" % [float(from - clicked) / 1000.0, float(Time.get_ticks_msec() - from) / 1000.0])
	check("long enough to be read", Time.get_ticks_msec() - from > 5000)


func _the_phone(save: Dictionary) -> void:
	print("== the phone waits for the hand")
	await _begin_from(save)
	var host: GameHost = _host()
	for command: NetCommand in [WallPlugCommand.new(false), StartGeneratorCommand.new(), StopGeneratorCommand.new()]:
		check(command.type_name(), bool(host.submit(command)["ok"]))
	var mobile: Node3D = game.get_node("Mobile") as Node3D
	await look(Vector3(-0.2, 0, 1.6), mobile.global_position)
	check("it rings", await until(func() -> bool: return bool(night()["ringing"]), 20.0))
	await wait(24.5)
	check("for as long as it takes to come in from the drive", bool(night()["ringing"]))
	await look(Vector3(-0.1, 0, -1.4), mobile.global_position)
	await wait(4.0)
	check("and it does not go quiet when somebody stands there", bool(night()["ringing"]) and prompt() == "Answer the phone", prompt())
	await click_world()
	check("it is answered", await until(func() -> bool: return not bool(night()["ringing"]) and bool(game.get("_on_phone")), 3.0))
