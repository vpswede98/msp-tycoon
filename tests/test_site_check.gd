extends "res://tests/case_site.gd"
## The two jobs at the clinic, judged by what gets through. Every way that would work with real
## equipment counts, and every one that only looks right is refused for the real reason.

const TABLE: PackedStringArray = ["k_rec", "k_card", "k_treat", "k_xray"]


func _first_done(h: GameHost, label: String) -> void:
	var found: Dictionary = judged(h)
	check(bool(found["mended"]), "%s: reception is back. %s" % [label, found["stopped"]])


func _both_done(h: GameHost, label: String) -> void:
	var found: Dictionary = judged(h)
	check(bool(found["mended"]) and bool(found["apart"]), "%s: the waiting room is by itself. %s" % [label, found["stopped"]])
	equal(found["stopped"], {}, label + ": nothing is left to say")
	for entry: Dictionary in found["reaches"]:
		equal([entry["arrives"], entry["answers"], entry["way"], entry["code"]], [false, false, "", "KEPT_AWAY"], "%s: %s" % [label, entry["to"]])
	for key: String in found:
		equal(firm(h)["clinic"][key], found[key], "%s: the state says the same about %s" % [label, key])


## Not good enough for the second job, and what the first of the clinic's machines that is reached is told.
func _not_apart(h: GameHost, codes: Dictionary, label: String) -> Dictionary:
	var found: Dictionary = judged(h)
	check(not bool(found["apart"]), label + ": not apart")
	var arrived: Dictionary = {}
	for entry: Dictionary in found["reaches"]:
		if bool(entry["arrives"]):
			arrived[entry["to"]] = entry["code"]
		check(not str(entry["text"]).contains("{") and str(entry["text"]) != "", label + ": words for " + str(entry["to"]))
	equal(arrived, codes, label + ": what it gets at, and how")
	return found


func _all(code: String) -> Dictionary:
	var out: Dictionary = {}
	for device_id: String in TABLE:
		out[device_id] = code
	return out


func _need(found: Dictionary, id: String) -> Dictionary:
	return (found["needs"] as Array).filter(func(need: Dictionary) -> bool: return need["id"] == id)[0]


# ---------------------------------------------------------------------------
# As it is found

func test_as_it_is_found() -> void:
	var h: GameHost = clinic()
	var before: String = JSON.stringify(h.to_save())
	var found: Dictionary = judged(h)
	equal(JSON.stringify(h.to_save()), before, "looking changes nothing")
	equal([found["mended"], found["apart"]], [false, false], "nothing is done")
	equal((found["needs"] as Array).map(func(need: Dictionary) -> Array: return [need["id"], need["ok"]]),
			[["pictures", true], ["journal", false], ["rec_out", false], ["card_out", false], ["guest_out", false]], "what works")
	for need: Dictionary in found["needs"]:
		check(str(need["text"]) != "" and not str(need["text"]).contains("{"), "words for " + str(need["id"]))
	equal([host().get_state()["firm"]["clinic"]["state"], host().get_state()["firm"]["clinic"].has("needs")], ["none", false], "nothing about the clinic before the phone has rung")


func test_the_trace_of_a_need() -> void:
	var h: GameHost = clinic()
	texts_filled(SiteCheck.trace(h._sim, "clinic", "card_out"), "the card machine")
	equal(SiteCheck.trace(h._sim, "clinic", "nonsense"), {}, "no such need")
	unplug(h, "k_rec/eth0")
	var journal: Dictionary = SiteCheck.trace(h._sim, "clinic", "journal")
	equal([journal["code"], journal["fail_device"]], ["NO_IP", "k_rec"], "nobody to connect to")
	texts_filled(journal, "nobody to connect to")
	check(str(journal["plain"]).to_lower().contains("the reception pc has no address"), "it names the one without: " + str(journal["plain"]))


# ---------------------------------------------------------------------------
# Reception is back

func test_a_the_antenna_stops_handing_out() -> void:
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_air", false))
	_first_done(h, "A")
	_not_apart(h, _all("SAME_NETWORK_AS_GUEST"), "A is as it has been since 2006")


func test_b_a_router_of_its_own() -> void:
	var h: GameHost = clinic()
	unplug(h, "k_air/lan1")
	does(h, SetInternetCommand.new("k_air", "auto"))
	_first_done(h, "B")
	var found: Dictionary = _not_apart(h, {"k_rec": "SENT_ON_TO_ITS_OUTSIDE", "k_card": "SENT_ON_TO_ITS_OUTSIDE", "k_treat": "SENT_ON_TO_ITS_OUTSIDE", "k_xray": "SENT_ON_TO_ITS_OUTSIDE"}, "B alone")
	check(bool(_need(found, "guest_out")["ok"]), "the waiting room is on the internet")
	check(str(found["stopped"]["text"]).contains("on that side of it"), "and the clinic is the outside: " + str(found["stopped"]["text"]))


func test_c_pulled_out() -> void:
	var h: GameHost = clinic()
	unplug(h, "k_desk/5")
	_first_done(h, "C")
	var found: Dictionary = _not_apart(h, {}, "C")
	equal([found["stopped"]["id"], _need(found, "guest_out")["ok"]], ["guest_out", false], "the waiting room has nothing")


func test_d_typed_in() -> void:
	var h: GameHost = clinic()
	pc(h, "k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1")
	card(h, "192.168.1.31", "192.168.1.1")
	_first_done(h, "D")
	var found: Dictionary = _not_apart(h, _all("SAME_CABLES_AS_GUEST"), "D: other numbers on the same cables")
	check(str(found["reaches"][0]["text"]).contains("types in another address"), "and why that is not enough")


func test_e_other_ways() -> void:
	# Everybody in the clinic on the W4's network, with the internet through the clinic's router.
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_router", false))
	does(h, SetRouterLanCommand.new("k_router", "192.168.0.2", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_router", true, "192.168.0.10", "192.168.0.50"))
	does(h, SetDhcpCommand.new("k_air", false))
	pc(h, "k_xray", "192.168.0.20", "255.255.255.0", "")
	_first_done(h, "E, another network")
	# The reception past the switch under the desk.
	h = clinic()
	for port: String in ["k_rec/eth0", "k_card/eth0", "k_panel/c4", "k_panel/r4"]:
		unplug(h, port)
	for ends: Array in [["k_panel/c4", "k_switch/20"], ["k_panel/r4", "k_rec/eth0"], ["k_panel/c5", "k_switch/21"], ["k_panel/r5", "k_card/eth0"]]:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))
	unplug(h, "k_desk/1")
	_first_done(h, "E, a socket each")


# ---------------------------------------------------------------------------
# The waiting room to itself

func test_p_the_other_way_round() -> void:
	for typed: bool in [false, true]:
		var h: GameHost = clinic()
		for port: String in ["k_air/lan1", "k_fibre/lan", "k_panel/c4"]:
			unplug(h, port)
		for ends: Array in [["k_fibre/lan", "k_panel/c4"], ["k_air/lan2", "k_panel/r5"], ["k_panel/c5", "k_router/wan"]]:
			does(h, ConnectCableCommand.new(ends[0], ends[1]))
		if typed:
			does(h, SetInternetCommand.new("k_air", "fixed", "203.0.113.71", "255.255.255.0", "203.0.113.1"))
			does(h, SetInternetCommand.new("k_router", "fixed", "192.168.0.2", "255.255.255.0", "192.168.0.1"))
		else:
			does(h, SetInternetCommand.new("k_air", "auto"))
			does(h, SetInternetCommand.new("k_router", "auto"))
		_both_done(h, "P")
		# It hangs on the button.
		h._sim.restart_site("clinic", 400)
		check(not bool(judged(h)["mended"]), "P: gone after a power cut when nobody saved")


func test_q_the_router_from_the_attic() -> void:
	for as_antenna: bool in [true, false]:
		var h: GameHost = clinic()
		attic(h)
		unplug(h, "k_fibre/lan")
		does(h, ConnectCableCommand.new("k_fibre/lan", "k_r5/wan"))
		does(h, SetInternetCommand.new("k_r5", "auto"))
		does(h, ConnectCableCommand.new("k_r5/lan1", "k_router/wan"))
		does(h, SetInternetCommand.new("k_router", "auto"))
		if as_antenna:
			antenna(h, "k_r5/lan2")
		else:
			unplug(h, "k_air/lan1")
			unplug(h, "k_panel/c4")
			does(h, ConnectCableCommand.new("k_r5/lan2", "k_panel/c4"))
			does(h, SetInternetCommand.new("k_air", "auto"))
		_both_done(h, "Q")
		reloaded(h)


func test_r_a_router_with_two_networks() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan2")
	var other: int = waiting_room(h, "lan2")
	no_reach(h, other)
	_both_done(h, "R")
	equal(address(h, "k_guest"), "192.168.2.100", "from its own network")
	reloaded(h)
	# Any numbers will do.
	h = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan4")
	no_reach(h, waiting_room(h, "lan4", 0, "10.77.3.1"))
	_both_done(h, "R with other numbers")


func test_s_vlans() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	swapped(h, "s24v")
	antenna(h, "k_switch/20")
	does(h, SetVlanCommand.new("k_switch", 30, "Waiting room"))
	does(h, SetPortVlanCommand.new("k_switch", "20", "access", 30))
	does(h, SetPortVlanCommand.new("k_switch", "1", "trunk", 1, [1, 30]))
	no_reach(h, waiting_room(h, "lan1", 30))
	_both_done(h, "S")
	reloaded(h)
	# The clinic's machines in the wrong VLAN with the guest.
	does(h, SetPortVlanCommand.new("k_switch", "5", "access", 30))
	_not_apart(h, {"k_xray": "SAME_CABLES_AS_GUEST"}, "the X-ray computer among the guests")


# ---------------------------------------------------------------------------
# What only looks right

func test_the_antenna_still_under_the_desk() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	no_reach(h, waiting_room(h, "lan2"))
	does(h, SetDhcpCommand.new("k_air", false))
	_first_done(h, "the first job still holds")
	_not_apart(h, _all("SAME_NETWORK_AS_GUEST"), "a network of its own, and nobody in it")


func test_a_new_network_that_reaches_the_old_one() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan2")
	var other: int = waiting_room(h, "lan2")
	for pair: Array in [[1, other], [other, 1]]:
		does(h, SetReachCommand.new("k_router", pair[0], pair[1], true))
	var codes: Dictionary = _all("SENT_ON_BY_ROUTER")
	codes["k_xray"] = "ARRIVES_WITHOUT_ANSWER"
	var found: Dictionary = _not_apart(h, codes, "the two networks reach each other")
	var xray: Dictionary = found["reaches"][3]
	equal([xray["arrives"], xray["answers"], xray["way"]], [true, false, "router"], "the X-ray computer only looks closed")
	check(str(xray["text"]).contains("has no gateway") and str(xray["text"]).contains("looks closed"), "it says so: " + str(xray["text"]))
	# With its gateway filled in it answers too.
	pc(h, "k_xray", "192.168.1.20", "255.255.255.0", "192.168.1.1")
	_not_apart(h, _all("SENT_ON_BY_ROUTER"), "with a gateway")
	# One way is closed, and that is the wrong one.
	does(h, SetReachCommand.new("k_router", 1, other, false))
	check(not bool(judged(h)["apart"]), "closed from the clinic to the waiting room only")
	does(h, SetReachCommand.new("k_router", other, 1, false))
	_both_done(h, "closed the other way as well")


func test_only_the_xray_computer_left_open() -> void:
	# The only thing the guest still gets at is the one that cannot answer.
	var h: GameHost = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan2")
	var guests: int = waiting_room(h, "lan2")
	no_reach(h, guests)
	unplug(h, "k_panel/c2")
	does(h, ConnectCableCommand.new("k_panel/c2", "k_router/lan3"))
	var pictures: int = int(does(h, SetRouterNetCommand.new("k_router", 0, net_of("192.168.3.1", "lan3", 0, "Pictures")))["net_id"])
	pc(h, "k_xray", "192.168.3.20", "255.255.255.0", "")
	does(h, SetReachCommand.new("k_router", guests, pictures, true))
	_not_apart(h, {"k_xray": "ARRIVES_WITHOUT_ANSWER"}, "the X-ray computer alone")


func test_the_clinic_behind_the_wrong_box() -> void:
	# The attic's router is first, and the clinic's things are on it with the waiting room.
	var h: GameHost = clinic()
	attic(h)
	for port: String in ["k_fibre/lan", "k_router/lan1"]:
		unplug(h, port)
	for ends: Array in [["k_fibre/lan", "k_r5/wan"], ["k_r5/lan1", "k_router/wan"], ["k_r5/lan2", "k_switch/1"]]:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))
	for device_id: String in ["k_r5", "k_router"]:
		does(h, SetInternetCommand.new(device_id, "auto"))
	pc(h, "k_xray", "192.168.5.20", "255.255.255.0", "")
	antenna(h, "k_r5/lan3")
	var found: Dictionary = _not_apart(h, _all("SAME_NETWORK_AS_GUEST"), "all on the first router")
	check(bool(found["mended"]), "it works, and that is all it does")


func test_a_rule_that_lets_the_waiting_room_in() -> void:
	var h: GameHost = clinic()
	attic(h)
	unplug(h, "k_fibre/lan")
	does(h, ConnectCableCommand.new("k_fibre/lan", "k_r5/wan"))
	does(h, ConnectCableCommand.new("k_r5/lan1", "k_router/wan"))
	for device_id: String in ["k_r5", "k_router"]:
		does(h, SetInternetCommand.new(device_id, "auto"))
	antenna(h, "k_r5/lan2")
	var rule_id: int = int(does(h, AddRuleCommand.new("k_router", rule(104, "192.168.1.20")))["rule_id"])
	var found: Dictionary = _not_apart(h, {"k_xray": "LET_IN_BY_RULE"}, "a rule in the clinic's router")
	check(str(found["reaches"][3]["text"]).contains("104"), "it names the rule: " + str(found["reaches"][3]["text"]))
	does(h, RemoveRuleCommand.new("k_router", rule_id))
	_both_done(h, "without the rule")


func test_the_same_numbers_on_both_sides() -> void:
	var h: GameHost = clinic()
	attic(h)
	unplug(h, "k_fibre/lan")
	does(h, ConnectCableCommand.new("k_fibre/lan", "k_r5/wan"))
	does(h, SetInternetCommand.new("k_r5", "auto"))
	does(h, SetDhcpCommand.new("k_r5", false))
	does(h, SetRouterLanCommand.new("k_r5", "192.168.1.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_r5", true, "192.168.1.100", "192.168.1.150"))
	does(h, SetDhcpCommand.new("k_air", false))
	# The internet side asked for its address before the cable was moved.
	does(h, SetInternetCommand.new("k_router", "auto"))
	does(h, ConnectCableCommand.new("k_r5/lan1", "k_router/wan"))
	var found: Dictionary = judged(h)
	equal([found["mended"], found["stopped"]["id"], found["stopped"]["code"]], [false, "rec_out", "SAME_ON_BOTH_SIDES"], "it stops for the real reason")
	check(str(found["stopped"]["text"]).contains("cannot tell its two sides apart"), "in plain words: " + str(found["stopped"]["text"]))


func test_nothing_plugged_in_proves_nothing() -> void:
	var h: GameHost = clinic()
	for cable_id: Variant in h.get_state()["cables"].duplicate():
		var entry: Dictionary = cable_id if cable_id is Dictionary else h.get_state()["cables"][cable_id]
		if not bool(entry.get("wireless", false)):
			does(h, DisconnectCableCommand.new(int(entry["id"])))
	var found: Dictionary = _not_apart(h, {}, "nothing is reached")
	equal([found["mended"], found["apart"]], [false, false], "and nothing is done")
	equal((found["needs"] as Array).any(func(need: Dictionary) -> bool: return need["ok"]), false, "nothing works")


func test_a_machine_that_is_pulled_out() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan2")
	no_reach(h, waiting_room(h, "lan2"))
	_both_done(h, "R")
	unplug(h, "k_xray/eth0")
	var found: Dictionary = judged(h)
	equal([found["mended"], found["apart"], found["stopped"]["id"]], [false, false, "pictures"], "safe because it is off is not done")


func test_a_waiting_room_without_internet_is_not_done() -> void:
	var h: GameHost = clinic()
	swapped(h, "r8")
	antenna(h, "k_router/lan2")
	no_reach(h, int(does(h, SetRouterNetCommand.new("k_router", 0, net_of("192.168.2.1", "lan2")))["net_id"]))
	var found: Dictionary = _not_apart(h, {}, "a network that hands out nothing")
	equal([found["mended"], found["stopped"]["id"], found["stopped"]["code"]], [true, "guest_out", "NO_LEASE"], "nobody gives the guest an address")
	check(str(found["stopped"]["text"]) != "", "with a reason")
