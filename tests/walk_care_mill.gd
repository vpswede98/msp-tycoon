extends "res://tests/walk_mill.gd"
## Plays the yellow box in the saw house, one of the three papers on the clinic's last evening, with mouse and keyboard.
##
##   godot --path . --script res://tests/walk_care_mill.gd -- <folder for pictures> 1920x1080 yellow [half]
##
## yellow       Rolf, the saw house, the box, and back to Rolf
## tomas        he is rung from the office, and his old rule goes. His paper is not here yet, so the ringing is asked for by its name
## yellow_half  the saw house first, the box clicked away, and the game left and started again between the update and the restart


func _initialize() -> void:
	SAVE_DIR += "_%d" % OS.get_process_id()
	super()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care.gd") as GDScript).new()
	var h: GameHost = story.call("at", 5) as GameHost
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	if mode == "tomas":
		await _tomas()
	else:
		await drive("mill", Vector3(-0.2, 0, 1.7))
	if places().at == "mill":
		await at_spot_now("yard")
		check("the list is hidden by the box", _box().visible)
		await call("_" + mode)
	print("WALK_CARE_MILL %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _box() -> UpdateWindow:
	return places().errands.get("_updates") as UpdateWindow


func _device() -> Dictionary:
	return state()["devices"]["m_saw"]


## The card in the corner has to say what is to be done now, not what was to be done on the way here.
func card_has(words: String) -> void:
	check("the card says '%s'" % words, await until(func() -> bool: return card_text().contains(words), 2.0), card_text())


func _press(what: String) -> void:
	await wait(0.6 * Engine.time_scale)
	await _click_in("m_saw", _box().get(what) as Control)


## A button on a computer's screen, clicked where it is seen.
func _click_in(id: String, control: Control) -> void:
	await screen_click(id, centre_of(control))


func _rolf(lines: Array[String], picture: String) -> void:
	await meet("rolf", Vector3(2.45, 0, -1.25))
	print("        Rolf: ", await hear_out())
	await wait(0.5)
	await snap(picture)
	for line: String in lines:
		print("        Rolf, %s: %s" % [line, await say(line)])
	await snap(picture + "_after")
	await end_talk()


func _yellow() -> void:
	await over_to("office")
	await _rolf(["yellow/since", "yellow/says"], "rolf_first")
	await over_to("yard")
	await over_to("saw")
	await now_at("paper_mill")
	await card_has("Click the computer here to sit down")
	await snap("card_in_the_saw_house")
	await sit("m_saw")
	await wait(0.8)
	await card_has("Press Install in the yellow box")
	await snap("yellow_box")
	await _press("_go")
	await wait(0.7)
	await card_has("It's installing")
	await snap("installing")
	check("it is installed", await until(func() -> bool: return int(_device()["patch"]) == 1, 6.0))
	check("and waits for a restart", bool(_device()["restart"]) and _box().visible)
	await wait(0.4)
	await card_has("Press Restart in the yellow box")
	await snap("wants_a_restart")
	await _press("_go")
	await wait(0.5)
	await card_has("The computer is restarting")
	await snap("restarting")
	check("it has been restarted", await until(func() -> bool: return not bool(_device()["restart"]), 6.0))
	await wait(2.5)
	check("the box is gone", not _box().visible)
	await card_has("Press Esc to stand up")
	await snap("the_last_order")
	await stand()
	await over_to("yard")
	await over_to("office")
	await _rolf(["yellow/you_done", "yellow/back_yes"], "rolf_done")
	check("the paper is done", _paper() == "done", _paper())
	print("        step ", step(), ": ", card_text())
	await snap("card_after")


func _yellow_half() -> void:
	await over_to("saw")
	await sit("m_saw")
	await wait(0.8)
	await _press("_later")
	check("it can be clicked away", not _box().visible)
	await card_has("Click Updates at the bottom")
	await snap("clicked_away")
	await stand()
	await sit("m_saw")
	await wait(0.6)
	check("and there it is again", _box().visible)
	await _press("_go")
	check("it is installed", await until(func() -> bool: return int(_device()["patch"]) == 1, 6.0))
	await stand()
	game.call("_save")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.5)
	check("still at the sawmill", places().at == "mill", places().at)
	check("it still waits for its restart", _box() != null and _box().visible and bool(_device()["restart"]))
	if mill_play().spot != "saw":
		await over_to("saw")
	await sit("m_saw")
	await wait(0.6)
	await snap("after_the_pause")
	await _press("_go")
	check("it has been restarted", await until(func() -> bool: return not bool(_device()["restart"]), 6.0))
	await wait(2.5)
	await stand()
	await over_to("yard")
	await over_to("office")
	await _rolf(["yellow/you_done", "yellow/back_ring"], "rolf_done")
	check("the paper is done", _paper() == "done", _paper())
	print("        step ", step(), ": ", card_text())


func _tomas() -> void:
	await drive("office", Vector3(-0.2, 0, 1.7))
	check("he can be rung", places().errands.can_ring_tomas())
	places().errands.ring_tomas()
	check("he answers", await until(func() -> bool: return talk().is_open))
	await wait(0.6)
	await snap("tomas_answers")
	for line: String in ["tomas/old", "tomas/take"]:
		print("        Tomas: ", await say(line.get_slice("/", 1)))
	await snap("tomas_said")
	if talk().is_open:
		await end_talk()
	# The other papers wait here, and his rule waits in the garage.
	await now_at("papers_left")
	print("        card: ", card_text())
	await drive("garage", BY_DOOR)
	await now_at("paper_tomas")
	await wait(1.0)
	await snap("card_tomas_rang")
	print("        card: ", card_text())
	await use_router5()
	await open_tab(2)
	var page: Sheet = sheet("_router5_sheet")
	await wait(0.5)
	await snap("tomas_two_rules")
	var old: Array = (device("router5")["rules"] as Array).filter(func(one: Dictionary) -> bool: return int(one["port"]) == int(care()["values"]["old_port"]) and str(one["from"]) != "any")
	print("        rules: ", device("router5")["rules"])
	check("his old rule is there", old.size() == 1, str(old))
	await mouse(centre_of(page.call("row_button", int(old[0]["id"]), "Remove") as Control))
	await wait(0.6)
	await snap("tomas_one_rule")
	check("the paper is done", _paper("care_tomas") == "done", _paper("care_tomas"))
	await _shut_page()
	print("        step ", step(), ": ", card_text())


func care() -> Dictionary:
	return firm()["care"] as Dictionary


func _paper(id: String = "care_mill") -> String:
	for one: Dictionary in firm()["errands"]["papers"]:
		if str(one["id"]) == id:
			return str(one["state"])
	return ""
