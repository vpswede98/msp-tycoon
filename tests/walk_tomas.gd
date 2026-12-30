extends "res://tests/walk_school.gd"
## Tomas's new program with mouse and keyboard, as somebody plays it who lets in anyone first: the card and Jocke name the rule that
## is left open, by the number it has on the page, until only he gets in.
##
##   godot --path . --script res://tests/walk_tomas.gd -- <folder for pictures> 1920x1080 tomas


func _run() -> void:
	for one: GDScript in [Errands, OutWork, MillWork]:
		one.set("forced", 1)
	await wait(0.3)
	await stop_game()
	var case: RefCounted = (load("res://tests/case_errands.gd") as GDScript).new()
	var h: GameHost = case.call("begun") as GameHost
	if str(h.get_state()["place"]["at"]) != "office":
		h.submit(GoCommand.new("office"))
	h.submit(RingErrandCommand.new("tomas", "number"))
	h.submit(GoCommand.new("garage"))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	await wait(2.0)
	await now_at("errand_tomas")
	await use_router5()
	await open_tab(2)
	var page: Sheet = sheet("_router5_sheet")
	var ip: String = str(Guide.machine_of(state(), "tomas")["ip"])
	await add_rule({"port": "8730", "to_ip": ip}, false)
	await _told("change", "open_to_anyone")
	await add_rule({"from": str(customer("tomas")["home"]), "port": "8730", "to_ip": ip}, false)
	await _told("remove", "his_own_below")
	var rules: Array = device("router5")["rules"]
	await mouse(centre_of(_up_button(page, int(rules[-1]["id"]))))
	await wait(0.4)
	await _told("remove", "his_own_above")
	rules = device("router5")["rules"]
	check("the open one is the last", str(rules[-1]["from"]) == "any", str(rules[-1]))
	await mouse(centre_of(page.call("row_button", int(rules[-1]["id"]), "Remove") as Control))
	await wait(1.5)
	check("it is done", step() != "errand_tomas", step())
	await snap("done")
	await esc_closes("_router5_sheet")
	print("WALK_TOMAS passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _up_button(page: Sheet, id: int) -> Control:
	return page.call("row_button", id, "Up") as Control


## Jocke says it by himself, the card says it, and so does F1.
func _told(what: String, shot: String) -> void:
	var way: Dictionary = GuideErrands.rule_in_the_way(state())
	check("%s: %s" % [shot, what], str(way.get("do", "")) == what, str(way))
	var number: String = "ule %d" % int(way.get("no", 0))
	check("Jocke names it by himself", await until(func() -> bool: return _spoken().contains(number), 10.0), _spoken())
	await wait(5.0)
	print("        Jocke: ", _spoken())
	var card: String = ((game.get("_hud") as Hud).get("_card_where") as Label).text
	print("        card: ", card)
	check("the card names it", card.contains(number), card)
	await snap(shot)
	await tap(KEY_F1)
	await until(func() -> bool: return _spoken().contains(number), 8.0)
	check("and F1", _spoken().contains(number), _spoken())
	await wait(5.0)
	await tap(KEY_F1)
	await wait(6.0)
	print("        F1 again: ", _spoken())
	check("and F1 once more", _spoken().contains(number), _spoken())
	await snap(shot + "_f1")


func _spoken() -> String:
	return str((game.get("_hud") as Hud).call("spoken_text"))
