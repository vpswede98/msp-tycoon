extends "res://tests/walk_school.gd"
## What is seen on the evenings with the three papers, picture by picture, and a cable that is aimed at a box:
##
##   godot --path . --script res://tests/walk_errands.gd -- <folder for pictures> 1920x1080 look
##
## look     the hooks and the papers. cable: a cable that is aimed at a box. rolf: he is called five times, and then driven to. goodbye: Tomas and Birgitta are called


func _play_on() -> void:
	if mode == "cable":
		await _cable()
		return
	if mode == "goodbye":
		await home_to("office")
		await _say_goodbye()
		return
	if mode == "rolf":
		await _call_rolf()
		return
	await snap("garage")
	await home_to("office")
	var hooks: Node3D = places().current().get_node("Salon/Hooks") as Node3D
	await look(Vector3(0.2, 0, 1.2), hooks.global_position)
	await wait(0.4)
	await snap("hooks_from_afar")
	var paper: Interactable = spot_of("errand", "hook_mill")
	var out: Vector3 = hooks.global_basis.z.normalized()
	for far: float in [1.4, 0.72, 0.55]:
		await look(paper.global_position + out * far, paper.global_position)
		await wait(0.4)
		print("        at %.2f: %s, low %s" % [far, prompt(), (game.get("_hud") as Hud).get("_prompt_low")])
		await snap("paper_at_%d" % int(far * 100.0))
	check("near by, the words are clear of the paper", bool((game.get("_hud") as Hud).get("_prompt_low")) and prompt() != "")
	# The map shows the place that the paper is about.
	await use_spot("errand", "hook_mill")
	await wait(0.4)
	await snap("page_mill")
	await choose_on_page("Drive there")
	check("the map is open", places().outing.map.is_open)
	await wait(0.6)
	await snap("map_from_paper")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	# Tomas by telephone, and his rule.
	await use_spot("errand", "hook_tomas")
	await choose_on_page("Call")
	await until(func() -> bool: return talk().is_open)
	await all_lines()
	await home_to("garage")
	await wait(1.0)
	check("the note names both addresses", step() == "errand_tomas", step())
	await snap("tomas_note")
	await _tomas_errand()
	await wait(1.5)
	await snap("tomas_done")
	print("        ", card_text())
	await home_to("office")
	await wait(1.0)
	await snap("office_two_left")
	print("        ", card_text())


## The card machine is out, and one end of its cable is in the hand. The switch under the desk is aimed at as a whole.
func _cable() -> void:
	var h: GameHost = game.get("_host") as GameHost
	for i: int in 6:
		if bool(firm()["clinic"]["open_tonight"]):
			break
		h.submit(EndDayCommand.new(-1))
		await wait(3.0)
	await home_to("clinic")
	await wait(1.0)
	await snap("clinic")
	var pulled: Array = (game.get("_host") as GameHost)._sim.firm.errands.pulled
	print("        pulled ", pulled, " of ", (game.get("_devices") as Dictionary).keys().filter(func(id: String) -> bool: return id.begins_with("k_")))
	var box: Node3D = (game.get("_devices") as Dictionary)[str(pulled[1]).get_slice("/", 0)] as Node3D
	await use_spot("port", "k_card/eth0")
	check("one end is in the hand", game.get("_held") != null)
	await reach(spot_of("look", "k_desk"))
	print("        stands at ", player.global_position, ", the box is at ", box.global_position)
	await wait(0.3)
	var seen: Interactable = game.call("_look_target") as Interactable
	print("        looks at ", seen.kind if seen != null else "-", " ", seen.target if seen != null else "", ": ", prompt())
	await snap("aimed_at_the_box")
	await click_world()
	await wait(1.0)
	check("it went into a free port", game.get("_held") == null, said())
	await snap("plugged_in")
	print("        cables ", (state()["cables"] as Variant))
	print("        ", card_text())


## Tomas and Birgitta are asked something, and then there is something to say that ends it. Hanging up before that is called something else.
func _say_goodbye() -> void:
	for call: Array in [["tomas", "number"], ["clinic", "restart"], ["clinic", "cable"]]:
		await use_spot("errand", "hook_" + call[0])
		await choose_on_page("Ring" if str(errand_play().call("_say", "ring", {"who": ""})).begins_with("Ring") else "Call")
		await wait(1.0)
		await hear_out()
		var leave: Button = talk().get("_leave") as Button
		check("nothing to say goodbye about yet", not _can_say("goodbye") and leave.text == "Just hang up", leave.text)
		await say(call[1])
		check("now there is", _can_say("goodbye") and leave.text == "Just hang up", leave.text)
		await snap("asked_%s_%s" % call)
		await say("goodbye")
		check("they say goodbye", (talk().get("_said") as Label).text.contains("Bye") and leave.text == "Hang up" and (talk().call("first_choice") == null), (talk().get("_said") as Label).text)
		await snap("goodbye_%s_%s" % call)
		await end_talk()
		await wait(0.6)


func _can_say(id: String) -> bool:
	return (talk().get("_rows") as Node).get_children().any(func(row: Node) -> bool: return str(row.get_meta("id", "")) == id and not (row as Button).disabled)


## Rolf is called from the paper: everything is said, then once more, then nobody hears it. After that he is driven to.
func _call_rolf() -> void:
	await home_to("office")
	var left: int = int(firm()["errands"]["left"])
	for call: int in 5:
		await use_spot("errand", "hook_mill")
		await _on_paper(page(), "Rolf's paper")
		if call < 2:
			await snap("rolf_paper_%d" % call)
		await choose_on_page("Ring" if str(errand_play().call("_say", "ring", {"who": ""})).begins_with("Ring") else "Call")
		check("somebody is on the telephone", talk().is_open)
		await all_lines("rolf_call_%d" % call)
		check("the telephone is down", await until(func() -> bool: return not talk().is_open, 5.0))
		await wait(0.5)
		check("nothing is heard after it", game.find_children("*", "PhoneNoise", true, false).is_empty())
		check("five calls take the time of one", int(firm()["errands"]["left"]) == left - 1, str(firm()["errands"]["left"]))
	await use_spot("errand", "hook_mill")
	await choose_on_page("Drive there")
	await _click_map("mill")
	check("at the sawmill", await until(func() -> bool: return places().at == "mill" and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(1.0)
	await click_on("person", "rolf", Vector3(3.00, 0, -0.95))
	await wait(1.5)
	check("he says that they do have a car", (talk().get("_said") as Label).text.contains("car"), (talk().get("_said") as Label).text)
	await snap("rolf_cross")
	await end_talk()
	await snap("rolf_after")
