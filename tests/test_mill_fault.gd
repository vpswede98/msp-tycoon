extends "res://tests/case_sawmill.gd"
## What Jocke says while something is in the way: a loose plug is named at once, what cannot be seen is asked about once, and
## what has been found out, from whichever computer and with whichever address, is never asked about again.

const PINGS: Array = [["m_pc", "192.168.0.20"], ["m_pc", "192.168.0.1"], ["m_pc", "198.51.100.10"], ["m_saw", "192.168.0.10"], ["m_saw", "192.168.0.1"], ["m_saw", "198.51.100.10"]]
const ASKS: PackedStringArray = ["mill_no_internet", "mill_join_lost", "mill_broken", "storm_left", "storm_look"]

static var _storm: String = ""


## The evening after the storm, shown round, with Rolf's old switch dead in the post box.
func after_the_storm() -> GameHost:
	if _storm == "":
		var first: GameHost = struck(half, ["half", "worse_lightning"])
		pick_up(first)
		does(first, GoCommand.new("mill"))
		does(first, TalkCommand.new("rolf"))
		_storm = JSON.stringify(first.to_save())
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(_storm) as Dictionary), "the save loads")
	return h


## The dead one in the bin, and both plugs hang.
func thrown_away() -> GameHost:
	var h: GameHost = after_the_storm()
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5")))
	does(h, UnplaceDeviceCommand.new(order_of(h, "s8_rolf")))
	return h


func _line(h: GameHost, key: String) -> String:
	return SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), key)


func _ping(h: GameHost, way: Array) -> String:
	return str(does(h, PingCommand.new(way[0], way[1]))["ping"]["code"])


## It is called the same in the bag, on the wall, on the card and in what the game says about it, also in a game saved under its older name.
## Nobody waits for it, so no calendar has it: it lies in the bag when the player comes to the sawmill.
func test_one_name_for_the_old_switch() -> void:
	var called: String = str((OutWork.read_file("res://data/site_steps.json")["names"] as Dictionary)["s8_rolf"])
	var h: GameHost = after_the_storm()
	var saved: Dictionary = h.to_save()
	for order: Dictionary in saved["firm"]["orders"]:
		if str(order["item"]) == "s8_rolf":
			order["name"] = "Tallnet S8 from Rolf"
	var older: GameHost = host()
	check(older.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "the older save loads")
	for game: GameHost in [h, older]:
		equal(firm(game)["orders"].filter(func(order: Dictionary) -> bool: return str(order["item"]) == "s8_rolf").map(func(order: Dictionary) -> String: return str(order["name"])), [called], "in the bag")
		equal(device(game, "m_half")["name"], called, "on the wall")
		check(not JSON.stringify(game.get_state()).contains("S8 from Rolf"), "and nowhere the old name")
	equal(DeviceNames.fill("The {name} is broken.", {"name": called}), called + " is broken.", "in a sentence")
	does(h, GoCommand.new("garage"))
	refused(h.submit(OrderItemCommand.new("s8_rolf", "mill")), "UNKNOWN_ITEM", "nobody can send for it", "item")
	equal(str(h._sim.firm.item_info("s8_rolf").get("arrives", "")), "", "and nothing says that it comes")


## What a player saw: the plugs hang in front of them.
func test_loose_plugs_are_named() -> void:
	var h: GameHost = thrown_away()
	step(h, "mill_loose", "nothing to find out")
	check(_line(h, "say").contains("hang loose in the box on the shed wall") and _line(h, "say").contains("switch"), _line(h, "say"))
	check(_line(h, "where").begins_with("Both plugs hang loose"), "the card says what is wrong: " + _line(h, "where"))
	for way: Array in PINGS + PINGS:
		_ping(h, way)
		step(h, "mill_loose", "after ping %s" % [way])
	check(MillTalk.says(h.get_state()).any(func(line: String) -> bool: return line.begins_with("storm_new")) and MillTalk.says(h.get_state()).has("storm_fibre"), "Rolf can be told of either")
	does(h, TalkCommand.new("rolf", MillTalk.says(h.get_state())[0]))
	step(h, "home_mill_order", "and it can be bought")
	fetch(h, "s8")
	step(h, "mill_box", "there is something to put between them")
	put_up(h, "s8")
	step(h, "mill_join")
	halves(h, "m_new/1", "m_new/2")
	see_it_stay(h)
	step(h, "storm_show")


## Every plug that can be pulled out, on an evening it has worked: he says which, and where it goes.
func test_every_plug() -> void:
	for pulled: Array in [["m_pc/eth0", "office_pc"], ["m_router/wan", "line"], ["m_router/lan1", "office_router"], ["m_saw/eth0", "saw_pc"]]:
		for told: bool in [false, true]:
			var h: GameHost = shown_round()
			half(h)
			if told:
				does(h, ShowWorkCommand.new("mill"))
			var other: String = h._sim.peer_of(pulled[0])
			unplug(h, pulled[0])
			if pulled[1] == "saw_pc":
				step(h, "mill_join", "the whole half hangs loose")
			else:
				step(h, "mill_loose", str(pulled))
				equal(mill(h)["fault"]["loose"], pulled[1], str(pulled))
				check(_line(h, "where").length() > 20 and not _line(h, "where").contains("{"), _line(h, "where"))
			join(h, pulled[0], other)
			equal(mill(h)["mended"], true, "and it does")
			equal(mill(h)["fault"], {}, "nothing is wrong")


## What cannot be seen: [how, which need]. Each on an evening it was mended with a switch.
func _hidden() -> Dictionary:
	return {
		"saw house on another network": func(h: GameHost) -> void: does(h, SetPcAddressCommand.new("m_saw", "192.168.5.20", "255.255.255.0", "192.168.5.1", "")),
		"two with the same address": func(h: GameHost) -> void: does(h, SetPcAddressCommand.new("m_saw", "192.168.0.10", "255.255.255.0", "192.168.0.1", "")),
		"no address in the office": func(h: GameHost) -> void: does(h, SetPcAddressCommand.new("m_pc", "192.168.7.7", "255.255.255.0", "192.168.7.1", "")),
		"NAT off": func(h: GameHost) -> void: does(h, SetNatCommand.new("m_router", false)),
	}


func test_what_cannot_be_seen_is_asked_about_once() -> void:
	var base: Dictionary = {}
	for told: bool in [false, true]:
		var h: GameHost = shown_round()
		half(h)
		if told:
			does(h, ShowWorkCommand.new("mill"))
		base = h.to_save()
		for name: String in _hidden():
			for first: Array in PINGS:
				check(h.load_save(base), "loads")
				(_hidden()[name] as Callable).call(h)
				check(not bool(mill(h)["mended"]), name + ": it is off")
				check(ASKS.has(Guide.step(h.get_state())), "%s: he asks (%s)" % [name, Guide.step(h.get_state())])
				check(not _line(h, "where").contains("{"), _line(h, "where"))
				var knows: bool = false
				for way: Array in [first] + PINGS:
					var code: String = _ping(h, way)
					var is_known: bool = bool(mill(h)["fault"]["known"])
					check(not knows or is_known, "%s: known is known, after %s" % [name, way])
					knows = is_known
					equal(Guide.step(h.get_state()) == "mill_fault", knows, "%s: %s after ping %s, which gave %s" % [name, Guide.step(h.get_state()), way, code])
				check(knows, name + ": one of them showed it")
				check(_line(h, "where").begins_with(str(mill(h)["fault"]["title"])), "the card says what is wrong: " + _line(h, "where"))
				for key: String in ["say", "ask", "where"]:
					check(not _line(h, key).contains("Server window") and not _line(h, key).contains(" rule"), "Rolf has no server: " + _line(h, key))
				var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
				check(h.load_save(saved), "saved")
				step(h, "mill_fault", name + ", and it is remembered")


## The first ping that fails between the houses is enough, whichever end it is sent from.
func test_from_either_house() -> void:
	for way: Array in [["m_pc", "192.168.0.20"], ["m_saw", "192.168.0.10"], ["m_saw", "192.168.0.1"], ["m_saw", "198.51.100.10"]]:
		var h: GameHost = after_the_storm()
		step(h, "storm_look", "nothing lights on it, and nobody has seen that")
		_ping(h, ["m_pc", "198.51.100.10"])
		step(h, "storm_look", "the internet works, and that says nothing")
		check(_ping(h, way) != "OK", "%s does not get there" % [way])
		step(h, "storm_mend", "%s has shown it" % [way])
		check(_line(h, "where").contains("is dead"), _line(h, "where"))
		check(MillTalk.says(h.get_state()).has("storm_new") and MillTalk.says(h.get_state()).has("storm_fibre"), "and Rolf can be told")
	# Looking is as good, and so is pulling its plugs out.
	var h: GameHost = after_the_storm()
	does(h, LookCommand.new("m_half"))
	step(h, "storm_mend")
	h = after_the_storm()
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "m_office/5")))
	step(h, "storm_mend", "whoever has emptied it knows")


## One thing is put right and another is in the way: he asks once more, in other words, and again only until it is known.
func test_one_thing_after_another() -> void:
	var h: GameHost = shown_round()
	half(h)
	does(h, SetPcAddressCommand.new("m_saw", "192.168.5.20", "255.255.255.0", "192.168.5.1", ""))
	var asked: String = _line(h, "say")
	_ping(h, ["m_saw", "192.168.0.10"])
	step(h, "mill_fault")
	does(h, SetPcAddressCommand.new("m_saw", "192.168.0.10", "255.255.255.0", "192.168.0.1", ""))
	step(h, "mill_no_internet", "both have one address, so nothing knows where to go")
	check(_line(h, "say") != asked and not _line(h, "say").contains("{"), "not the same words again: " + _line(h, "say"))
	_ping(h, ["m_saw", "192.168.0.1"])
	step(h, "mill_fault")
	does(h, SetPcAddressCommand.new("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1", ""))
	equal([mill(h)["mended"], mill(h)["found"]], [true, []], "and it is forgotten")
