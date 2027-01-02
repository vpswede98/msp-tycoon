extends "res://tests/case_phone.gd"
## The same night with a spare road over the roofs. The road is built through the host, after the first home is done, and the network decides who has to call.

const Roof := preload("res://tests/case_roofs.gd")


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_PREDELETE:
		for one: GDScript in [Routes, Roofs, Console]:
			one.forced = -1


## The road stands, and the garage has a way for everything else that counts as 10, which the servers' network may use. `before` is whether it was there when the letter came.
func _with_a_road(first: String = "homes", before: bool = true) -> GameHost:
	var key: String = "phone_roofs_%s_%s" % [first, before]
	if not _kept.has(key):
		Routes.forced = 0          # the way there is played without the antennas, and they come after it
		Roofs.forced = 0
		var h: GameHost = (done() if first == "homes" else on("over")) if before else week(first)
		Routes.forced = 1
		Roofs.forced = 1
		Console.forced = 0
		var builds: Object = Roof.new()
		builds.until_rings(h)
		for step: String in ["agreed", "saturday", "on_roof", "hung", "tight", "down", "joined", "reached"]:
			builds.call("to_" + step, h)
		var its_road: Dictionary = firm(h)["roofs"]
		equal(str(its_road["state"]), "over", "the road works")
		go(h, "garage")
		if str(h.get_state()["devices"]["router5"]["wan"]["mode"] if h.get_state()["devices"]["router5"].has("wan") else "") != "auto":
			does(h, SetInternetCommand.new("router5", "auto"))
		does(h, SetRouteCommand.new("router5", 0, "0.0.0.0", "0.0.0.0", str(its_road["our_ip"]), 10))
		# Jocke has let nothing start from the customers' machines towards the office, so the route alone is no way out for the server.
		equal(PhoneWeek.gets_out_without_the_line(h._sim), false, "the route is there, and the router stops the servers' network")
		does(h, SetReachCommand.new("router5", RoofWay.server_net(h._sim).id, RoofWay.their_net(h._sim).id, true))
		equal(PhoneWeek.gets_out_without_the_line(h._sim), true, "the server gets out through the office with the street dark")
		_kept[key] = JSON.stringify(h.to_save())
	spring_opened()
	Routes.forced = 1
	Roofs.forced = 1
	Console.forced = 0
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "it loads")
	evenings_until(out, func() -> bool: return PhoneWeek.is_on(out._sim.firm), "the letter")
	evenings_until(out, func() -> bool: return out._sim.firm.day == int(phone(out)["night_day"]), "the Friday")
	return out


## Where the server's way to the list ends with the street dark, for whoever reads a red test.
func _stopped_at(h: GameHost) -> String:
	var dark: NetworkSim = PhoneWeek._with_the_street_dark(h._sim)
	var copy: Dictionary = PhoneWeek.value("copy")
	PhoneWeek._reaches_the_list(dark, phone(h)["lets_in"], copy)
	var gate: String = str(copy["gate"])
	var tried: Dictionary = dark.connect_port(str(copy["from"]), dark.port_address(gate + "/" + NetworkSim.WAN), int(copy["port"]))
	return "%s at %s: %s. From outside it is asked by %s, and the rules there are %s" % [tried["code"], tried["fail_device"], tried["text"], Ip.to_text(IspLines.address_of(dark, OutWork.OFFICE)), dark.dev(gate).rules]


func test_a_night_of_sleep() -> void:
	var h: GameHost = _with_a_road()
	equal(phone(h)["lets_in"], ["garage", "office"], "the home knows both ways")
	equal(PhoneWeek.who_notices(h._sim), {"hit": false, "why": "roofs"}, "the list is reached over the roofs: " + _stopped_at(h))
	if not PhoneNight.is_on(h._sim.firm):
		does(h, EndDayCommand.new())
	to_first(h)
	act(h, "answer")
	tells(h, ["ask", "night"])
	act(h, "wait")
	equal([time(h), seen(h)["over"], str(phone(h)["rings"])], ["05:00", true, ""], "nobody calls")
	to_monday(h)
	equal([PhoneRota.how_it_went(phone(h)), its(h)["phone"]["lamp_line"]], ["slept", "The garage, 01:14 to 04:26, through the office"], "one line on the lamp")


## The orange light and the coffee are still there.
func test_down_for_coffee() -> void:
	var h: GameHost = _with_a_road()
	if not PhoneNight.is_on(h._sim.firm):
		does(h, EndDayCommand.new())
	to_first(h)
	act(h, "let_ring")
	equal(seen(h)["digging"], true, "they are there")
	down(h)
	act(h, "man")
	tells(h, ["letter", "coffee", "bye"])
	equal([bool(phone(h)["coffee"]), seen(h)["can_back"]], [true, false], "coffee, and nobody to call")
	act(h, "wait")
	equal(time(h), "04:26", "the lamp goes out while the player looks")


func test_a_road_the_home_does_not_let_in() -> void:
	var h: GameHost = _with_a_road("homes", false)
	equal(phone(h)["lets_in"], ["garage"], "written before there was another way")
	equal(PhoneWeek.who_notices(h._sim), {"hit": true, "why": "rule"}, "it gets out, and is not let in")
	if not PhoneNight.is_on(h._sim.firm):
		does(h, EndDayCommand.new())
	to_third(h)
	equal([time(h), str(phone(h)["rings"])], ["03:45", "third"], "she calls")
	to_monday(h)
	check(str(its(h)["phone"]["paper"]["monday"]).contains("only let in the garage's address"), "and the reason is that rule")
