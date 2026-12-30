extends "res://tests/case.gd"
## The friend at PC-2 always asks for the next thing that is really missing.


func _friend() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary


## Do what the game does for him: put his PC on the settings his plan names.
func _jocke(h: GameHost) -> void:
	var wanted: Dictionary = _friend()[Guide.pc2_plan(h.get_state())] as Dictionary
	if not Guide.pc2_matches(h.get_state(), wanted):
		check(bool(pc(h, "pc2", wanted["ip"], wanted["mask"], wanted["gateway"])["ok"]), "his own settings are accepted")


func test_walks_through_every_step_in_order() -> void:
	var h: GameHost = host()
	_jocke(h)
	equal(Guide.step(h.get_state()), "cable_pc1", "starts with the first cable")
	cable(h, "pc1/eth0", "switch/1")
	equal(Guide.step(h.get_state()), "cable_pc2", "then his cable")
	cable(h, "pc2/eth0", "switch/2")
	equal(Guide.step(h.get_state()), "address_pc1", "then the address")
	pc(h, "pc1", "192.168.1.10")
	equal(Guide.step(h.get_state()), "ping_pc2", "then the ping")
	ping(h, "pc1", "192.168.1.20")
	equal(Guide.step(h.get_state()), "cable_router", "then the router cable")
	cable(h, "router/eth0", "switch/3")
	equal(Guide.step(h.get_state()), "address_router", "then the router address")
	router(h, "eth0", "192.168.1.1")
	equal(Guide.step(h.get_state()), "ping_router", "then the router ping")
	ping(h, "pc1", "192.168.1.1")
	equal(Guide.step(h.get_state()), "move_pc2", "then his cable moves")
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["cable_id"])))
	equal(Guide.step(h.get_state()), "move_pc2", "still moving while the cable is in the hand")
	cable(h, "pc2/eth0", "router/eth1")
	equal(Guide.pc2_plan(h.get_state()), "pc2_on_router", "his PC changes network with its cable")
	_jocke(h)
	equal(Guide.step(h.get_state()), "address_eth1", "then ETH 1")
	router(h, "eth1", "192.168.2.1")
	equal(Guide.step(h.get_state()), "gateway_pc1", "then the gateway")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(Guide.step(h.get_state()), "ping_far", "then the ping through the router")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "his settings make the last ping work")
	equal(Guide.step(h.get_state()), "request", "the bench is done, the request comes next")


func test_goes_back_when_something_is_undone() -> void:
	var h: GameHost = host()
	_jocke(h)
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10")
	equal(Guide.step(h.get_state()), "ping_pc2", "ready to ping")
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc1"]["ports"]["eth0"]["cable_id"])))
	equal(Guide.step(h.get_state()), "cable_pc1", "asks for the cable again")


func test_his_pc_goes_back_with_its_cable() -> void:
	var h: GameHost = host()
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	equal(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["ip"], "192.168.2.20", "on the router side")
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["cable_id"])))
	cable(h, "pc2/eth0", "switch/5")
	_jocke(h)
	equal(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["ip"], "192.168.1.20", "back on the switch side")
	equal(str(h.get_state()["devices"]["pc2"].get("gateway", "")), "", "and no gateway")


func test_every_step_and_ping_code_has_lines() -> void:
	var friend: Dictionary = _friend()
	var names: Array = Array(Guide.STEPS)
	names.append_array(Guide.DETOURS.keys())
	for step_name: String in names:
		var book: String = "online" if Guide.is_online(step_name) else "steps"
		var lines: Dictionary = (friend[book] as Dictionary).get(Guide.words_key(step_name), {}) as Dictionary
		for key: String in ["say", "ask", "task", "where"]:
			check(str(lines.get(key, "")) != "", "%s for %s" % [key, step_name])
		check(str(lines.get("task", "")).length() <= 40, "a short task line for " + step_name)
	for once: String in ["plan_not_fixed", "loan", "wait_plan"]:
		check(str(((friend["online"] as Dictionary).get(once, {}) as Dictionary).get("say", "")) != "", "a line for " + once)
	var codes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary
	for code: String in (codes["codes"] as Dictionary).keys():
		check(str((friend["ping"] as Dictionary).get(code, "")) != "", "a ping line for " + code)
	for text: String in _all_text(friend):
		check(not text.contains("!"), "no exclamation marks: " + text)


func _all_text(value: Variant) -> PackedStringArray:
	var found := PackedStringArray()
	if value is String:
		found.append(value)
	elif value is Dictionary:
		for inner: Variant in (value as Dictionary).values():
			found.append_array(_all_text(inner))
	return found


## Both PCs on the switch with his settings, PC-1 with the address given.
func _two_pcs(h: GameHost, ip: String, mask: String = "255.255.255.0") -> void:
	_jocke(h)
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", ip, mask)


## The whole first run, ending with every job ticked.
func _all_jobs(h: GameHost) -> void:
	_two_pcs(h, "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	ping(h, "pc1", "192.168.1.1")
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["cable_id"])))
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	ping(h, "pc1", "192.168.2.20")


func test_his_own_address_is_caught_before_the_ping() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.1.20")
	equal(Guide.step(h.get_state()), "same_address_pc1", "taking his address")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "settings", "field": "ip"}, "fixed in the IP field")
	check(Guide.compare(h.get_state()).is_empty(), "nothing to compare: they are the same")
	pc(h, "pc1", "192.168.1.11")
	equal(Guide.step(h.get_state()), "ping_pc2", "a free address moves on")


func test_another_network_is_caught_and_compared() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.0.10")
	equal(Guide.step(h.get_state()), "wrong_network_pc1", "192.168.0 is not his network")
	var seen: Dictionary = Guide.compare(h.get_state())
	equal(seen["a"], "192.168.0.10", "my address")
	equal(seen["b"], "192.168.1.20", "his address")
	equal(seen["octet"], 2, "the third number differs")
	equal(seen["what"], "network", "it is the network that differs")
	equal(seen["a_part"], "192.168.0", "my part up to the difference")
	equal(seen["b_part"], "192.168.1", "his part up to the difference")
	equal(seen["a_label"], "me now", "my label")
	equal(seen["b_label"], "Jocke", "his label")
	equal(ping(h, "pc1", "192.168.1.20")["code"], "NO_GATEWAY", "and the ping really fails")
	equal(Guide.step(h.get_state()), "wrong_network_pc1", "still the same problem after the ping")
	pc(h, "pc1", "10.168.1.10")
	equal(Guide.compare(h.get_state())["octet"], 0, "the first number can be the one")
	equal(Guide.compare(h.get_state())["a_part"], "10", "then the part is one number")
	pc(h, "pc1", "192.168.1.10")
	equal(Guide.step(h.get_state()), "ping_pc2", "the right network moves on")


func test_another_mask_is_caught_and_compared() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.1.10", "255.255.0.0")
	equal(Guide.step(h.get_state()), "wrong_mask_pc1", "a different mask")
	var seen: Dictionary = Guide.compare(h.get_state())
	equal(seen["a"], "255.255.0.0", "my mask")
	equal(seen["b"], "255.255.255.0", "his mask")
	equal(seen["octet"], 2, "the third number differs")
	equal(seen["what"], "mask", "it is the mask that differs")
	equal(Guide.targets(h.get_state())["field"], "mask", "fixed in the mask field")


func test_router_on_another_network_is_caught() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.0.1")
	equal(Guide.step(h.get_state()), "wrong_network_router", "the router is somewhere else")
	var seen: Dictionary = Guide.compare(h.get_state())
	equal(seen["a"], "192.168.1.10", "my address")
	equal(seen["b"], "192.168.0.1", "the router's address")
	equal(seen["b_label"], "router now", "the router's label")
	equal(seen["b_part"], "192.168.0", "the router's part")
	equal(Guide.targets(h.get_state()), {"kind": "router", "port": "eth0"}, "fixed on ETH 0")
	router(h, "eth0", "192.168.1.1")
	equal(Guide.step(h.get_state()), "ping_router", "the right network moves on")
	check(Guide.compare(h.get_state()).is_empty(), "nothing to compare when nothing is wrong")


func test_detour_lines_take_the_compared_values() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.0.10")
	var seen: Dictionary = Guide.compare(h.get_state())
	var lines: Dictionary = _friend()["steps"]["wrong_network_pc1"] as Dictionary
	for key: String in ["say", "ask"]:
		var text: String = str(lines[key]).format(seen)
		check(not text.contains("{"), "no placeholder left in: " + text)
	check(str(lines["say"]).format(seen).contains("192.168.0") and str(lines["say"]).format(seen).contains("192.168.1"),
			"he names both networks")


func test_the_request_follows_the_bench_jobs() -> void:
	var h: GameHost = host()
	_all_jobs(h)
	equal(Guide.step(h.get_state()), "request", "the request comes when the bench works")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "mail"}, "it points at the printed mail")
	check(Guide.is_online("request") and not Guide.is_online("ping_far"), "the online steps start at the request")
	check(Guide.is_online("bought_switch"), "an online detour counts as online")
	equal(Guide.words_key("cable_pc2_back"), "cable_pc2", "his cable going back has its words under cable_pc2")


func test_stage_counts_detours_as_their_step() -> void:
	equal(Guide.stage("cable_pc1"), 0, "first")
	equal(Guide.stage("address_pc1"), 2, "third")
	equal(Guide.stage("wrong_network_pc1"), 2, "a detour is where its step is")
	equal(Guide.stage("wrong_mask_pc1"), 2, "mask detour")
	equal(Guide.stage("same_address_pc1"), 2, "address detour")
	equal(Guide.stage("wrong_network_router"), Guide.stage("address_router"), "router detour")
	equal(Guide.stage("done") + 1, Guide.stage(Guide.FIRST_ONLINE), "getting online follows the bench")
	equal(Guide.stage("tomas_moved"), Guide.STEPS.size() - 1, "last")
	equal(Guide.stage("fibre_in_switch"), Guide.stage("router_full"), "an online detour")
	for detour: String in Guide.DETOURS:
		check(Guide.STEPS.has(str(Guide.DETOURS[detour])), "the detour %s belongs to a real step" % detour)


func test_targets_for_the_cable_steps() -> void:
	var h: GameHost = host()
	_jocke(h)
	var first: Dictionary = Guide.targets(h.get_state())
	equal(first["kind"], "cable", "a cable")
	equal(first["from"], ["pc1/eth0"], "from PC-1")
	equal((first["to"] as Array).size(), 24, "to any of the switch ports")
	check(bool(first["to_group"]) and not bool(first["pull"]), "a group, nothing to pull")
	cable(h, "pc1/eth0", "switch/7")
	var second: Dictionary = Guide.targets(h.get_state())
	equal(second["from"], ["pc2/eth0"], "then from PC-2")
	equal((second["to"] as Array).size(), 23, "one port fewer")
	check(not (second["to"] as Array).has("switch/7"), "the used port is not offered")
	equal((second["to"] as Array)[0], "switch/1", "in the switch's own order")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "console", "field": ""}, "the ping is typed at PC-1")
	ping(h, "pc1", "192.168.1.20")
	var third: Dictionary = Guide.targets(h.get_state())
	equal(third["from"], ["router/eth0"], "then from the router")
	equal((third["to"] as Array).size(), 22, "two ports used")


func test_targets_for_moving_his_cable() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "console", "field": ""}, "ping the router from PC-1")
	ping(h, "pc1", "192.168.1.1")
	equal(Guide.targets(h.get_state()), {"kind": "cable", "from": ["switch/2"], "to": ["router/eth1"], "to_group": false, "pull": true},
			"pull his plug out of the switch")
	h.submit(DisconnectCableCommand.new(int(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["cable_id"])))
	equal(Guide.targets(h.get_state()), {"kind": "cable", "from": ["pc2/eth0"], "to": ["router/eth1"], "to_group": false, "pull": false},
			"with the cable out, it is PC-2 to ETH 1")
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	equal(Guide.targets(h.get_state()), {"kind": "router", "port": "eth1"}, "then ETH 1's address")
	router(h, "eth1", "192.168.2.1")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "settings", "field": "gateway"}, "then the gateway field")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(Guide.targets(h.get_state()), {"kind": "pc", "device": "pc1", "window": "console", "field": ""}, "then the last ping")


func test_targets_when_eth1_is_taken() -> void:
	var h: GameHost = host()
	_two_pcs(h, "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	ping(h, "pc1", "192.168.1.1")
	cable(h, "router/eth1", "switch/9")
	equal(Guide.targets(h.get_state())["to"], [], "ETH 1 is not offered while something is in it")


func _note(h: GameHost, step: String) -> String:
	return "\n".join(FriendLines.new(h.get_state(), _friend(), {}, {}).note(step))


## The yellow note holds what this step needs typed in, and nothing from the steps before.
func test_the_note_is_about_this_step() -> void:
	var h: GameHost = host()
	_jocke(h)
	equal(_note(h, "cable_pc1"), "", "a cable needs no numbers")
	var note: String = _note(h, "address_pc1")
	check(note.contains("192.168.1.20") and note.contains("255.255.255.0"), "his address and mask")
	var whole := RegEx.create_from_string("192\\.168\\.1\\.\\d+")
	equal(whole.search_all(note).size(), 1, "his is the only whole address: the player picks a number")
	check(note.contains("1 to 254, not 20"), "and it says which numbers there are to pick from")
	equal(_note(h, "ping_pc2"), "ping 192.168.1.20", "only the ping")
	equal(_note(h, "cable_router"), "", "gone again")
	equal(_note(h, "gateway_pc1"), "my gateway\n192.168.1.1", "only the gateway")
	equal(str(_friend()["router_eth0"]), "192.168.1.1", "the router address he gives")


func test_every_note_belongs_to_something() -> void:
	var friend: Dictionary = _friend()
	for key: String in friend["notes"] as Dictionary:
		if key.ends_with("_brief"):
			# What is on the note until the player has asked how. The step has its own words for afterwards.
			key = key.trim_suffix("_brief")
		var hint: String = key.trim_prefix(key.get_slice("_", 0) + "_")
		var known: bool = Guide.stage(key) >= 0 or (friend["steps"] as Dictionary).has(key) or (friend["online"] as Dictionary).has(key) \
				or FriendLines.PARTS.has(hint)
		check(known, key + " is a step or a hint")




func _bench_says(h: GameHost, key: String) -> String:
	return FriendLines.new(h.get_state(), _friend(), {}, {}).step(Guide.step(h.get_state()), key)


func _bench_note(h: GameHost) -> String:
	return "\n".join(FriendLines.new(h.get_state(), _friend(), {}, {}).note(Guide.step(h.get_state())))


## The first cable went into ETH 1. That works, so it counts, and Jocke gets ETH 0.
func test_the_router_the_other_way_round() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	unplug(h, "router/eth0")
	router(h, "eth0", "", "")
	cable(h, "router/eth1", "switch/9")
	equal(Guide.step(h.get_state()), "address_router", "the cable counts")
	equal(Guide.targets(h.get_state()), {"kind": "router", "port": "eth1"}, "and that port is set")
	check(_bench_says(h, "where").contains("in ETH 1, and that works too"), "the card says what is so: " + _bench_says(h, "where"))
	check(_bench_says(h, "say").contains("ETH 0 is for me"), "and he says what it means: " + _bench_says(h, "say"))
	equal(_bench_note(h), "router ETH 1\n192.168.1.1\nmask  255.255.255.0", "the note names it")
	router(h, "eth1", "192.168.1.1")
	equal(Guide.step(h.get_state()), "ping_router", "it answers now")
	ping(h, "pc1", "192.168.1.1")
	equal(Guide.step(h.get_state()), "move_pc2", "ticked, and the next step is the next step")
	check(_bench_says(h, "task") != "" and _bench_says(h, "say").contains("the router's ETH 0"), "the other port: " + _bench_says(h, "say"))
	equal(Guide.targets(h.get_state())["to"], ["router/eth0"], "marked in the room")
	unplug(h, "pc2/eth0")
	check(not _bench_says(h, "where").contains("pull it out"), "nothing to pull out any more: " + _bench_says(h, "where"))
	cable(h, "pc2/eth0", "router/eth0")
	pc(h, "pc2", "192.168.2.20", "255.255.255.0", "192.168.2.1")
	equal(Guide.targets(h.get_state()), {"kind": "router", "port": "eth0"}, "his gateway goes there")
	router(h, "eth0", "192.168.2.1")
	equal(Guide.step(h.get_state()), "gateway_pc1", "then the gateway")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(Guide.step(h.get_state()), "ping_far", "then the ping")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "through the router")


## ETH 1 answered already when a cable went into ETH 0 as well. ETH 0 was on a network of its own.
func test_a_port_that_works_is_not_taken_back() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	unplug(h, "router/eth0")
	router(h, "eth0", "10.0.0.1")
	router(h, "eth1", "192.168.1.1")
	cable(h, "router/eth1", "switch/9")
	ping(h, "pc1", "192.168.1.1")
	cable(h, "router/eth0", "switch/11")
	equal(Guide.step(h.get_state()), "eth1_taken", "only the extra cable is in the way")
	equal(Guide.targets(h.get_state())["from"], ["router/eth0"], "and it is the one in ETH 0")
	check(_bench_says(h, "task").begins_with("ETH 0 has to be free"), _bench_says(h, "task"))


func test_an_address_typed_into_the_wrong_row() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	router(h, "eth0", "", "")
	router(h, "eth1", "192.168.1.1")
	equal(Guide.step(h.get_state()), "eth1_in_the_way", "the cable is in ETH 0 and the address on ETH 1")
	equal(_bench_says(h, "task"), "ETH 1 has the network ETH 0 needs", "said as it is")
