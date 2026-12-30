extends "res://tests/case_site.gd"
## The clinic is put in place when the phone has rung, just as it stands there, and not before.


func test_nothing_of_it_is_there_before() -> void:
	var h: GameHost = at("after")
	equal(h.get_state()["place"], {"at": "garage", "known": ["garage"]}, "one place")
	check(not h.get_state()["devices"].keys().any(func(id: String) -> bool: return id.begins_with("k_")), "none of its things")
	equal(firm(h)["lines"].keys(), ["garage"], "one line")


func test_everything_stands_where_it_should() -> void:
	var h: GameHost = clinic(true)
	var state: Dictionary = h.get_state()
	equal(state["place"]["known"], ["garage", "clinic"], "it is on the map")
	for id: String in ["k_fibre", "k_router", "k_switch", "k_panel", "k_desk", "k_air", "k_rec", "k_card", "k_treat", "k_xray", "k_guest"]:
		check(state["devices"].has(id) and bool(state["devices"][id]["present"]), id + " is there")
		equal(state["devices"][id]["site"], "clinic", id + " stands in the clinic")
	for id: String in ["k_r5", "k_r8", "k_s24v"]:
		equal(state["devices"][id]["present"], false, id + " has not been brought")
	var ends: Array = [["k_fibre/lan", "k_router/wan"], ["k_router/lan1", "k_switch/1"], ["k_switch/4", "k_panel/c1"], ["k_panel/r1", "k_treat/eth0"], ["k_switch/5", "k_panel/c2"],
			["k_panel/r2", "k_xray/eth0"], ["k_switch/9", "k_panel/c3"], ["k_panel/r3", "k_desk/1"], ["k_desk/2", "k_rec/eth0"], ["k_desk/3", "k_card/eth0"],
			["k_desk/5", "k_air/lan1"], ["k_switch/10", "k_panel/c4"], ["k_panel/r4", "k_air/wan"], ["k_air/air", "k_guest/wlan"]]
	for pair: Array in ends:
		equal(h._sim.peer_of(pair[0]), pair[1], "%s leads to %s" % pair)
	var router: Dictionary = device(h, "k_router")
	equal([router["lan"]["ip"], router["wan"]["mode"], router["wan"]["ip"], router["wan"]["gateway"]], ["192.168.1.1", "fixed", "203.0.113.71", "203.0.113.1"], "its router")
	equal([router["dhcp"]["on"], router["dhcp"]["first"], router["dhcp"]["last"]], [true, "192.168.1.100", "192.168.1.150"], "what it hands out")
	var air: Dictionary = device(h, "k_air")
	equal([air["lan"]["ip"], air["dhcp"]["on"], air["dhcp"]["first"], air["wan"]["mode"]], ["192.168.0.1", true, "192.168.0.100", "none"], "Viktor's box, as from the factory")
	equal([address(h, "k_xray"), device(h, "k_xray")["gateway"]], ["192.168.1.20", ""], "the X-ray computer")
	equal(firm(h)["lines"]["clinic"], {"plan": "foretag", "state": "active", "day": -1, "ip": "203.0.113.71"}, "its line")


func test_viktors_box_has_started_in_the_morning_after_the_power_cut() -> void:
	var h: GameHost = clinic(true)
	equal(device(h, "k_air")["started"], {"day": int(firm(h)["night"]["day"]) + 1, "minutes": 391}, "06.31 that morning")
	equal(device(h, "k_air")["unsaved"], false, "nothing on it has been changed since")


func test_the_garage_does_not_notice() -> void:
	var h: GameHost = at("after")
	var before: Dictionary = h.get_state()
	h._sim.put_in_place("clinic")
	var after: Dictionary = h.get_state()
	equal(Guide.step(after), Guide.step(before), "the same step")
	for id: String in before["devices"]:
		equal(after["devices"][id], before["devices"][id], id + " is as it was")
	for key: String in before["firm"]:
		if not key in ["lines", "clinic"]:
			equal(after["firm"][key], before["firm"][key], key + " is as it was")
	for customer: String in ORDER:
		equal(h._sim.stopped_at_door(customer), {}, customer + " gets in")
	h._sim.put_in_place("clinic")
	equal(h.get_state(), after, "twice is once")


func test_it_is_kept_in_the_save() -> void:
	var h: GameHost = clinic(true)
	reloaded(h)
	var broken: Dictionary = {"no places": ["place"], "no such place": ["place", "known", 1], "nowhere": ["place", "at"], "no line": ["firm", "lines", "clinic", "plan"],
			"a device gone": ["devices", "k_rec"], "no settings": ["devices", "k_air", "kept"], "a start": ["devices", "k_air", "started"]}
	for label: String in broken:
		var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
		var at_key: Variant = data
		for key: Variant in (broken[label] as Array).slice(0, -1):
			at_key = at_key[key]
		at_key[broken[label][-1]] = "x"
		check(not host().load_save(data), "a save with a broken part is refused: " + label)


func test_beginning_again_takes_it_away() -> void:
	var h: GameHost = clinic()
	does(h, ResetCommand.new())
	equal(h.get_state(), host().get_state(), "as a new game")
