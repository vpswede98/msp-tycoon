extends "res://tests/case_night_orders.gd"
## Half of the orders the night can be done in, and what else can be done before or during it.


func test_every_step_by_the_book() -> void:
	var h: GameHost = woken()
	var path: Array[String] = []
	while night(h)["state"] == "on" and path.size() < 20 and failures.is_empty():
		path.append(step(h))
		h = again(h, path[-1])
		equal(step(h), path[-1], "the same step after loading")
		follow(h)
	equal(path, ["night_look", "night_door", "night_roll", "night_lead", "night_plugs", "night_plugs", "night_start", "night_wall", "night_start", "night_tell", "night_home"] as Array[String], "the steps")
	for id: String in path:
		check(Guide.STEPS.has(id) and not Guide.is_idle(id) and Guide.is_online(id), id)
	check(Guide.stage("night_home") < Guide.stage("keep_on"), "they come before what is left")
	equal([step(h), firm(h)["day"], night(h)["state"], night(h)["plugs"].values().has(false), device(h, "pc2")["powered"]], ["keep_on", 111, "done", false, true], "then the ordinary step, with everything plugged in")
	equal([troubles(h), Guide.night_values(h.get_state())], [{}, {}], "nobody minds")
	again(h, "the morning")


func test_what_was_changed_in_the_dark() -> void:
	for port: String in ["server/eth0", "router5/lan2", "fibre/lan", "router5/wan"]:
		var h: GameHost = woken()
		unplug(h, port)
		lit(h)
		equal([step(h), Guide.targets(h.get_state())["kind"], night(h)["needed"]], ["night_reach", "cable", []], port + " is out")
		check(not cut_off(h).is_empty(), port + ": somebody is cut off")
		to_morning(h, port)
	var moved: GameHost = woken()
	unplug(moved, "server/eth0")
	cable(moved, "server/eth0", "switch/3")
	lit(moved)
	var target: Dictionary = Guide.targets(moved.get_state())
	equal([target["from"], target["to"], target["pull"]], [["switch/3"], ["switch/9"], true], "in the wrong port: which plug, and where to")
	to_morning(moved, "moved")
	var other: GameHost = woken()
	unplug(other, "server/eth0")
	does(other, ConnectCableCommand.new("server/eth0", "switch/11"))
	lit(other)
	does(other, SetPortVlanCommand.new("switch", "11", "access", int(device(other, "switch")["ports"]["9"]["vlan"])))
	equal([step(other), night(other)["loose"]], ["night_tell", []], "another port that works is as good, and nobody asks for the old one")
	var off: GameHost = woken()
	lit(off)
	does(off, SetPowerCommand.new(false))
	equal([step(off), Guide.targets(off.get_state())], ["night_reach", {"kind": "server"}], "switched off by its own button")
	to_morning(off, "the button")
	var rules: GameHost = woken()
	lit(rules)
	does(rules, SetMachinePowerCommand.new(machine_id(rules, "zeb"), false))
	equal([step(rules), cut_off(rules), Guide.targets(rules.get_state())["window"]], ["night_reach", ["zeb"], "console"], "one machine stopped")
	check(Guide.night_values(rules.get_state())["why"].contains("switched off"), "it says why")
	plug(rules, "pc1", false)
	equal([step(rules), Guide.targets(rules.get_state())["thing"]], ["night_reach", "power_strip"], "that takes PC-1, which is dark")
	plug(rules, "pc1", true)
	does(rules, SetMachinePowerCommand.new(machine_id(rules, "zeb"), true))
	equal(step(rules), "night_tell", "and he is in")


## Things done after Micke was told.
func test_told_and_then_dark_again() -> void:
	var h: GameHost = woken()
	lit(h)
	does(h, NightCallMickeCommand.new())
	does(h, StopGeneratorCommand.new())
	refused(h.submit(EndDayCommand.new()), "NOT_WORKING", "they would be cut off until the morning")
	equal(to_morning(h, "told"), ["night_start", "night_home"] as Array[String], "he need not be phoned twice")


## The lead, the plugs, the cord and a cable in every order there is. After each of them the card
## says something that can be done now, and nothing that would make the generator stop.
func test_lead_plugs_cord_and_cable_in_every_order() -> void:
	var from: GameHost = woken()
	does(from, NightDoorCommand.new())
	does(from, RollGeneratorCommand.new())
	var save: Dictionary = from.to_save()
	var orders: Array = []
	_every_order(["lead", "start", "radiator", "server", "cable"], [], orders)
	for order: Array in orders:
		var h: GameHost = host()
		check(h.load_save(save), "loads")
		for part: String in order:
			_do(h, part)  # the cord can be refused, when it runs already
			var lines: FriendLines = _lines(h)
			var card: String = lines.step(step(h), "where")
			var now: Dictionary = night(h)
			if int(now["outlet"]) == 0:
				check(card.contains("lead") or step(h) == "night_lead", "%s, after %s: the lead is not forgotten: %s" % [order, part, card])
			if step(h) == "night_start":
				check(int(now["watts"]) <= int(now["capacity"]) and int(now["outlet"]) > 0 and (now["needed"] as Array).is_empty(), "%s: ready to start" % [order])
			check(not card.contains("{"), card)
		to_morning(h, str(order))
		if not failures.is_empty():
			return
	equal(orders.size(), 120, "every order")


func _every_order(left: Array, so_far: Array, out: Array) -> void:
	if left.is_empty():
		out.append(so_far)
	for part: String in left:
		_every_order(left.filter(func(other: String) -> bool: return other != part), so_far + [part], out)


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(h.get_state(), _json("friend"), _json("isp"), _json("letters"))


func _json(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


## The door went up before the light switch or a screen was tried: he is still on his way.
func test_the_door_first() -> void:
	var h: GameHost = woken()
	refused(h.submit(NightLookCommand.new(NightCall.STREET)), "DOOR_SHUT", "nothing is seen through a shut door", "thing")
	does(h, NightDoorCommand.new())
	equal([step(h), Guide.targets(h.get_state())], ["night_wait", {"kind": "none"}], "he is not here yet")
	does(h, NightLookCommand.new(NightCall.STREET))
	equal(step(h), "night_roll", "and now he is")


## Nobody is told to pull the cord while the server is unplugged, and what has to come out
## first is named with its watts.
func test_what_is_missing_comes_before_the_cord() -> void:
	var h: GameHost = woken()
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	plug(h, "radiator", false)
	plug(h, "server", false)
	does(h, GeneratorLeadCommand.new(1))
	equal(step(h), "night_needed", "the server first")
	check(_lines(h).step("night_needed", "say").contains("Pull out the plug for my PC (190 watts) first"), _lines(h).step("night_needed", "say"))
	check(_lines(h).step("night_needed", "where").contains("First pull out PC-2 and its screen (190 watts)"), _lines(h).step("night_needed", "where"))
	equal(to_morning(h, "word for word"), ["night_needed", "night_start", "night_wall", "night_start", "night_tell", "night_home"] as Array[String], "without a trip")


func test_needed_things_make_room_first() -> void:
	var h: GameHost = woken()
	lit(h, ["radiator", "server"])
	var said: Dictionary = Guide.night_values(h.get_state())
	equal([step(h), said["needed"], said["take_out"]], ["night_needed", "server", ["pc2"]], "PC-2 has to go before the server fits")
	equal(plug(h, "server", true)["tripped"], true, "or it stops")
	to_morning(h, "after that")


func test_a_firm_in_one_network_with_other_boxes() -> void:
	var h: GameHost = at("closed")
	equal(types(end_day(h)), ["night_call"], "it comes for them too")
	check(not (night(h)["plugs"] as Dictionary).has("switch8"), "without a small switch there is no plug for it")
	to_morning(h, "their own way")


## Two needed plugs are out, and the small one fits as it is. He never says that eight watts
## do not fit where there is room for two hundred.
func test_one_missing_plug_at_a_time() -> void:
	var h: GameHost = woken()
	lit(h, ["radiator", "server", "fibre"])
	var facts := NightCall.new()
	for i: int in 2:
		var said: Dictionary = Guide.night_values(h.get_state())
		equal(step(h), "night_needed", "something is missing")
		equal((said["take_out"] as Array).is_empty(), facts.watts_of(str(said["needed"])) <= int(said["room"]), "room is made only for what does not fit: %s" % said["needed"])
		for thing: String in said["take_out"]:
			plug(h, thing, false)
		equal(plug(h, str(said["needed"]), true).get("tripped", false), false, "and then it holds")
	to_morning(h, "with both back in")
