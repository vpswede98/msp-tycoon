extends "res://tests/case_night.gd"
## Version 5 saves, a real version 4 save carried forward, and what cannot be used.


func test_older_games() -> void:
	for name: String in ["v2_inside", "v2_paid", "v3_closed", "v3_month", "v3_tomas", "v3_zeb", "v4_month_done"]:
		var old: Dictionary = _file(name)
		var kept: Dictionary = old.duplicate(true)
		var h: GameHost = host()
		check(h.load_save(old), name + " loads")
		equal(old, kept, name + " is not changed itself")
		equal([night(h)["state"], firm(h)["day"], firm(h)["money"]], ["none", int(old["firm"]["day"]), int(old["firm"]["money"])], name + ": it has not happened, and nothing is lost")
		equal(h.to_save()["version"], SaveFile.VERSION, name + " is saved as the new kind")
		again(h, name)
	equal(SaveFile.migrate({"version": 4}), {}, "an old one with nothing in it")


func test_it_carries_on_the_same() -> void:
	var first: GameHost = woken()
	unplug(first, "server/eth0")
	does(first, NightDoorCommand.new())
	does(first, RollGeneratorCommand.new())
	does(first, GeneratorLeadCommand.new(2))
	does(first, StartGeneratorCommand.new())
	equal(night(first)["tripped"], true, "it has stopped")
	var second: GameHost = again(first, "after the trip")
	for h: GameHost in [first, second]:
		to_morning(h, "on from there")
	equal(second.get_state(), first.get_state(), "the same morning")


func test_what_cannot_be_used() -> void:
	var h: GameHost = woken()
	lit(h)
	var good: Dictionary = h.to_save()
	var state: Dictionary = h.get_state()
	var cases: Dictionary = {
		"no night": func(d: Dictionary) -> void: d["firm"].erase("night"),
		"a state that does not exist": func(d: Dictionary) -> void: d["firm"]["night"]["state"] = "soon",
		"another day": func(d: Dictionary) -> void: d["firm"]["night"]["day"] = 109,
		"before the page was read": func(d: Dictionary) -> void: d["firm"]["chapter"]["seen"] = false,
		"rolled through a shut door": func(d: Dictionary) -> void: d["firm"]["night"]["door"] = false,
		"running on the trailer": func(d: Dictionary) -> void: d["firm"]["night"].merge({"rolled": false, "outlet": 0}, true),
		"a third outlet": func(d: Dictionary) -> void: d["firm"]["night"]["outlet"] = 3,
		"half an outlet": func(d: Dictionary) -> void: d["firm"]["night"]["outlet"] = 1.5,
		"running and stopped": func(d: Dictionary) -> void: d["firm"]["night"]["tripped"] = true,
		"more than it gives": func(d: Dictionary) -> void: d["firm"]["night"]["plugs"]["radiator"] = true,
		"a plug for a lamp": func(d: Dictionary) -> void: d["firm"]["night"]["plugs"]["lamp"] = true,
		"a plug missing": func(d: Dictionary) -> void: d["firm"]["night"]["plugs"].erase("server"),
		"a plug that is a number": func(d: Dictionary) -> void: d["firm"]["night"]["plugs"]["server"] = 1,
		"no flag": func(d: Dictionary) -> void: d["firm"]["night"].erase("told"),
		"a flag that is a word": func(d: Dictionary) -> void: d["firm"]["night"]["looked"] = "yes",
		"a cable from nowhere": func(d: Dictionary) -> void: d["firm"]["night"]["wires"]["pc9/eth0"] = "switch/1",
		"it is over and still runs": func(d: Dictionary) -> void: d["firm"]["night"]["state"] = "done",
	}
	for label: String in cases:
		var broken: Dictionary = good.duplicate(true)
		(cases[label] as Callable).call(broken)
		check(broken != good, label + " is a change")
		check(not h.load_save(broken), label + " is not taken")
	equal(h.get_state(), state, "and the game is as it was")
	check(h.load_save(good), "the good one still loads")
