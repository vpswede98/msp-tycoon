extends "res://tests/walk_night.gd"
## The strip is still plugged into the wall when the generator first feeds it, in the real room with mouse and
## keyboard: the flash and the man on the ladder seen from the generator, from the doorway and from the bench,
## what is heard of him, the plug, and putting it back. And the plug pulled in time, when nothing happens to him.
##
##   godot --path . --script res://tests/walk_night_wall.gd -- <folder for screenshots> 1920x1080 wall
##   the same with WALL_ONLY=in_time in the environment: only the plug pulled in time

const PLUG := "Firm/StripFeed/UseWallPlug"
const LOOSE_PLUG := "Firm/StripFeed/UseLoosePlug"
const BY_THE_PLUG := Vector3(-0.95, 0, -1.55)


func _run() -> void:
	await wait(0.3)
	await stop_game()
	var host := GameHost.new(1)
	check("the evening before loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(START_SAVE)) as Dictionary)))
	for command: NetCommand in [EndDayCommand.new(), NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false), PlugCommand.new("pc2", false)]:
		check(command.type_name(), bool(host.submit(command)["ok"]))
	var before: Dictionary = host.to_save()
	host.submit(GeneratorLeadCommand.new(1))
	var ready_to_start: Dictionary = host.to_save()
	shot_number = 1
	if OS.get_environment("WALL_ONLY") == "in_time":
		await _pulled_in_time(ready_to_start)
		await _done()
		return
	for view: String in ["drive", "door", "bench"]:
		await _begin_from(ready_to_start)
		await _cord_seen_from(view)
	await _plug_out_and_start()
	await _put_back()
	await _left_in_the_middle(ready_to_start)
	await _begin_from(before)
	await _lead_last()
	await _pulled_in_time(ready_to_start)
	await _done()


func _done() -> void:
	print("WALK_NIGHT_WALL passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _begin_from(save: Dictionary) -> void:
	if game != null:
		await stop_game()
	check("the night can be saved", SaveFile.write(save, SAVE))
	await start_game()
	await wait(1.0)


func surge() -> StreetSurge:
	return (game.get("_night") as NightScene).get("_surge") as StreetSurge


func plug_spot() -> Node3D:
	return game.get_node(PLUG) as Node3D


func to_the_cord() -> void:
	await look(BY_GENERATOR, (game.get_node("Generator/StartGenerator") as Node3D).global_position)
	check("prompt: cord", prompt() == "Pull the cord", prompt())


func man() -> Lineman:
	return surge().get("_man") as Lineman


func facing() -> Vector3:
	return -player.camera().global_basis.z


## Degrees between where the eyes point and where he is.
func off_him() -> float:
	return rad_to_deg(facing().angle_to(man().hips() - player.camera().global_position))


func _scream() -> AudioStreamPlayer3D:
	return surge().get("_scream") as AudioStreamPlayer3D


## Pictures while it strikes, for as long as he falls and gets up again. They are kept until it is over: to
## write one takes longer than the time between two.
func _flash(name: String, before: Vector3) -> void:
	var heard: Array[String] = []
	for sound: String in ["shouts", "screams", "lands", "grumbles"]:
		man().connect(sound, func() -> void: heard.append(sound), CONNECT_ONE_SHOT)
	check(name + ": it strikes", await until(func() -> bool: return surge().is_striking(), 12.0))
	var screamed: Array[bool] = []  # does it sound, a moment after it began and when he lands
	man().screams.connect(func() -> void: create_timer(0.3).timeout.connect(func() -> void: screamed.append(_scream().playing)), CONNECT_ONE_SHOT)
	man().lands.connect(func() -> void: screamed.append(_scream().playing), CONNECT_ONE_SHOT)
	var film: Array[Image] = []
	var times: Array[float] = []
	var from: int = Time.get_ticks_msec()
	var next: float = 0.0
	var looked_to: float = INF
	var at_the_landing: float = INF
	var landed: bool = false
	var where := Vector3.ZERO
	var said_then: String = ""
	while true:
		await process_frame
		var now: float = float(Time.get_ticks_msec() - from) / 1000.0
		if looked_to == INF and now > 0.7:
			looked_to = off_him()
		if not landed and heard.has("lands"):
			landed = true
			where = man().hips()
			at_the_landing = off_him()
		if said_then.is_empty() and now > 0.2 and now < 4.0 and not said().is_empty():
			said_then = said()
		if now > 7.0:
			break
		if now >= next:
			next = now + (0.12 if now < 3.4 else 0.4)
			times.append(now)
			film.append(root.get_texture().get_image())
	check(name + ": he shouts, screams, lands and gets up", heard == ["shouts", "screams", "lands", "grumbles"], ", ".join(heard))
	check(name + ": the scream is heard as he falls, and is over when he lands", screamed == [true, false], str(screamed))
	check(name + ": and it comes from him", _scream().global_position.distance_to(man().mouth()) < 0.5)
	check(name + ": he is behind the hedge", where.z > 14.4 and where.z < 15.6 and where.x > -9.5 and where.x < -6.2, str(where))
	check(name + ": Jocke's box is gone while it happens", said_then.is_empty(), said_then)
	if name in ["bench", "door"]:  # from the doorway the raised door is in front of him
		check(name + ": the head stays where it was", facing().angle_to(before) < 0.01)
	else:
		check(name + ": the head has turned to him", looked_to < 25.0, "%.1f degrees off" % looked_to)
		check(name + ": and follows him down", at_the_landing < 25.0, "%.1f degrees off" % at_the_landing)
		check(name + ": and is back", facing().angle_to(before) < 0.01, "%.3f" % facing().angle_to(before))
	check(name + ": the generator is still", not bool(game.get_node("Generator").call("is_running")))
	for i: int in film.size():
		film[i].save_png(shots.path_join("%02d_fall_%s_%03d.png" % [shot_number, name, roundi(times[i] * 100.0)]))
	shot_number += 1


func _cord_seen_from(view: String) -> void:
	print("== the first start, seen from the ", view)
	await look(Vector3(-0.95, 0, -1.75), plug_spot().global_position)
	check("no tag on the plug in the wall", not _is_marked())
	await snap("plug_before_" + view)
	await look(BY_GENERATOR, man().hips())
	check("he is up at the pole", man().is_up_there())
	await snap("man_before_" + view)
	await to_the_cord()
	await expect_step("night_start", "pull the cord")
	await click_world()
	# On the drive he has the cord in his hand and looks down at it, as anybody does.
	if view == "door":
		await look(DOORWAY, Vector3(0.6, 0.6, 9.0))
	elif view == "bench":
		await look(Vector3(0.2, 0, -1.3), Vector3(0.5, 1.2, 10.0))
	await _flash(view, facing())
	await expect_said("Jocke says that it was stupid", "That was stupid")
	await snap("jocke_after_" + view)
	await expect_step("night_wall", "went backwards")
	await snap("step_wall_" + view)
	check("nobody rings about it", not bool(night()["call_due"]) and not bool(night()["running"]))


func _plug_out_and_start() -> void:
	print("== started again with the plug in, and then without")
	await to_the_cord()
	await click_world()
	check("it stops again", await until(func() -> bool: return said().contains("plugged into the wall"), 15.0), said())
	check("without the flash", not surge().is_striking() and not man().is_up_there())
	check("the same step", step() == "night_wall", step())
	await look(Vector3(-0.95, 0, -1.55), plug_spot().global_position)
	check("prompt: the plug", prompt() == "Pull the strip's plug out of the wall", prompt())
	await snap("plug_in_the_wall")
	await _pull_it("plug_comes_out")
	check("it is out", not bool(night()["wall"]))
	await expect_said("Jocke says to let it lie", "That's the one")
	await snap("plug_out_of_the_wall")
	check("it can go back", prompt() == "Put the strip's plug back in the wall", prompt())
	check("the step is the cord again", await until(func() -> bool: return step() == "night_start", 3.0), step())
	await to_the_cord()
	await click_world()
	check("now it runs", await until(func() -> bool: return bool(night()["running"]) and not (game.get("_night") as NightScene).is_starting(), 15.0))
	await expect_step("night_tell", "little screen")


func _put_back() -> void:
	print("== put back while it runs")
	await look(Vector3(-0.95, 0, -1.55), plug_spot().global_position)
	await click_world()
	check("it stops", await until(func() -> bool: return said().contains("plugged into the wall"), 8.0), said())
	check("no flash", not surge().is_striking() and bool(night()["wall"]) and step() == "night_wall")
	await click_world()
	check("and out again", await until(func() -> bool: return not bool(night()["wall"]), 3.0))


## Whoever quits while he falls, and goes on from a save after it: he is not up there a second time.
func _left_in_the_middle(ready_to_start: Dictionary) -> void:
	print("== the game is closed while he falls, and a save from after it")
	await _begin_from(ready_to_start)
	await to_the_cord()
	await click_world()
	check("it strikes", await until(func() -> bool: return surge().is_striking(), 12.0))
	await wait(0.25)
	check("his head is turning", bool(player.call("is_turning")))
	var push := InputEventMouseMotion.new()
	push.relative = Vector2(40, 12)
	root.push_input(push)
	await physics_frame
	await physics_frame
	check("the mouse takes the view back at once", not bool(player.call("is_turning")))
	var there: Vector3 = facing()
	await wait(1.4)
	check("and it stays with the mouse", facing().angle_to(there) < 0.01)
	await stop_game()
	var host := GameHost.new(1)
	host.load_save(ready_to_start)
	check("it surges", bool(host.submit(StartGeneratorCommand.new())["surge"]))
	await _begin_from(host.to_save())
	check("only his ladder is there", man().visible and not man().is_up_there() and not (man().get("_body") as Node3D).visible)
	await look(BY_GENERATOR, Vector3(-7.6, 0.8, 14.1))
	await snap("ladder_in_the_garden")
	(game.get("_night") as NightScene).leave()
	check("and in the morning nothing", not man().visible)


func _lead_last() -> void:
	print("== the engine first, and then the lead")
	await to_the_cord()
	await click_world()
	check("it runs with nothing on it", await until(func() -> bool: return bool(night()["running"]) and not (game.get("_night") as NightScene).is_starting(), 15.0))
	await look(BY_GENERATOR, (game.get_node("Generator/UseOutlet") as Node3D).global_position)
	var before: Vector3 = facing()  # it strikes as soon as the lead is in
	await click_world()
	await _flash("lead_last", before)
	await expect_said("Jocke says that it was stupid", "That was stupid")
	await expect_step("night_wall", "went backwards")


## Is there a yellow tag at the plug in the wall?
func _is_marked() -> bool:
	return step() == "night_wall"


## A click on the plug, and pictures of it on its way. They are written when it lies still.
func _pull_it(name: String) -> void:
	var film: Array[Image] = []
	await click_world()
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < from + 1500:
		film.append(root.get_texture().get_image())
		await wait(0.12)
	for i: int in film.size():
		film[i].save_png(shots.path_join("%02d_%s_%02d.png" % [shot_number, name, i]))
	shot_number += 1


## Somebody thinks of it before the generator is started. Out, back in by the plug itself, and out again. Then
## everything runs, he is still up there, and Jocke says what nearly happened.
func _pulled_in_time(ready_to_start: Dictionary) -> void:
	print("== the plug pulled in time")
	await _begin_from(ready_to_start)
	var shouts: int = surge().get("_shout")
	await look(BY_THE_PLUG, plug_spot().global_position)
	check("prompt: the plug, before anything has gone wrong", prompt() == "Pull the strip's plug out of the wall", prompt())
	check("and no tag on it", not _is_marked())
	await _pull_it("in_time_comes_out")
	check("it is out", not bool(night()["wall"]) and step() == "night_start", step())
	check("Jocke says nothing about it", not said().contains("the one") and not said().contains("own plug"), said())
	await snap("in_time_out")
	await look(BY_THE_PLUG, (game.get_node(LOOSE_PLUG) as Node3D).global_position)
	check("the loose plug can be clicked too", prompt() == "Put the strip's plug back in the wall", prompt())
	await click_world()
	await wait(0.8)
	check("it is back in", bool(night()["wall"]) and not bool(game.get_node(LOOSE_PLUG).get("enabled")))
	await snap("in_time_back_in")
	await look(BY_THE_PLUG, plug_spot().global_position)
	await click_world()
	await wait(1.3)
	check("and out again", not bool(night()["wall"]))
	await to_the_cord()
	await click_world()
	check("it runs", await until(func() -> bool: return bool(night()["running"]) and not (game.get("_night") as NightScene).is_starting(), 15.0))
	check("no flash", not surge().is_striking() and not bool(night()["surged"]))
	await look(BY_GENERATOR, man().hips())
	await expect_said("he sees that everything is lit", "only light")
	check("he goes on with his work", man().is_up_there())
	await until(func() -> bool: return said().contains("live now"), 25.0)
	check("and says what nearly happened", said().contains("working on the line"), said())
	await snap("in_time_he_works_on")
	check("the step is night_tell", step() == "night_tell", step())
	await expect_said("and then what to do", "little screen", 30.0)
	await look(BY_THE_PLUG, plug_spot().global_position)
	await snap("in_time_runs")
	check("nobody has fallen, and nobody was heard", surge().get("_shout") == shouts and man().is_up_there() and not _scream().playing)
	print("== and put back while it runs")
	await click_world()
	check("now it strikes", await until(func() -> bool: return surge().is_striking(), 6.0))
	await expect_said("Jocke says whose doing it was", "the man on the line got our current")
	check("the step is night_wall", step() == "night_wall", step())
	# Micke may ring in the middle of it: everything he pays for has gone dark again.
	check("Jocke leads on", await until(func() -> bool: return said().contains("went backwards") or said().contains("phone's ringing"), 30.0), said())
