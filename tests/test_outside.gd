extends "res://tests/case.gd"
## Reaching the garage from the internet: the rules in the router, the answer on
## its way out again, and every result Micke can run into.


func _first(h: GameHost, code: String, fail_device: String = "") -> Dictionary:
	var tried: Array = tries(h)
	equal(tried.size(), 1 if code != "OK" else 2, "how often he tried for " + code)
	equal(tried[0]["code"], code, "the first try")
	if fail_device != "":
		equal(tried[0]["fail_device"], fail_device, code + " stops at")
	_clean(tried[0])
	return tried[0]


func _clean(result: Dictionary) -> void:
	texts_filled(result, str(result["code"]))
	if str(result["code"]) != "OK":
		check(not str(result["check"]).is_empty(), "%s says what to check" % result["code"])
	for key: String in ["title", "text", "check", "plain"]:
		check(not (" " + str(result[key]).to_lower()).contains(" ping"), "%s is not about a ping: %s" % [result["code"], result[key]])


func test_rules() -> void:
	var h: GameHost = host()
	refused(h.submit(AddRuleCommand.new("router5", rule(22))), "UNKNOWN_DEVICE", "no router")
	online(h)
	refused(h.submit(AddRuleCommand.new("router", rule(22))), "UNKNOWN_DEVICE", "the old router")
	var bad: Array = [
		[{"action": "maybe"}, "BAD_ACTION", "action"], [{"from": "micke"}, "BAD_ADDRESS", "from"], [{"from": ""}, "BAD_ADDRESS", "from"],
		[{"outside": 3}, "BAD_OUTSIDE", "outside"], [{"outside": 2}, "NO_SECOND_ADDRESS", "outside"], [{"proto": "icmp"}, "BAD_PROTO", "proto"],
		[{"port": -1}, "BAD_PORT", "port"], [{"port": 65536}, "BAD_PORT", "port"], [{"port": "many"}, "BAD_PORT", "port"],
		[{"to_port": 70000}, "BAD_PORT", "to_port"], [{"port": 0, "to_port": 22}, "BAD_PORT", "to_port"],
		[{"to_ip": ""}, "BAD_ADDRESS", "to_ip"], [{"to_ip": "30"}, "BAD_ADDRESS", "to_ip"], [{"to_ip": "192.168.1.1"}, "BAD_ADDRESS", "to_ip"],
		[{"to_ip": "192.168.2.30"}, "OFF_NETWORK", "to_ip"], [{"to_ip": "192.168.1.255"}, "OFF_NETWORK", "to_ip"],
	]
	for case: Array in bad:
		refused(h.submit(AddRuleCommand.new("router5", rule(22, "192.168.1.30", case[0]))), case[1], str(case[0]), case[2])
	refused(h.submit(AddRuleCommand.new("router5", {"port": 22})), "BAD_ADDRESS", "allow without a destination", "to_ip")
	equal(device(h, "router5")["rules"], [], "nothing was added")
	equal(allow(h, 22, "192.168.1.30", {"from": "192.0.2.44"}), 1, "the first id")
	equal(allow(h, 22), 2, "the same port from anyone is another rule")
	for copy: Dictionary in [rule(22), rule(22, "192.168.1.030"), rule(22, "192.168.1.30", {"to_port": 22}), rule(22, "192.168.1.30", {"from": "192.0.2.044"})]:
		refused(h.submit(AddRuleCommand.new("router5", copy)), "RULE_EXISTS", "an exact copy", "port")
	does(h, AddRuleCommand.new("router5", {"action": "block", "from": "192.0.2.7", "port": 0, "to_ip": "192.168.1.30", "to_port": 5}))
	equal(device(h, "router5")["rules"][2], {"id": 3, "action": "block", "from": "192.0.2.7", "outside": 1, "proto": "tcp", "port": 0,
			"to_ip": "", "to_port": 0}, "a block rule leads nowhere")
	does(h, RemoveRuleCommand.new("router5", 2))
	refused(h.submit(RemoveRuleCommand.new("router5", 2)), "UNKNOWN_RULE", "removing it twice")
	equal(allow(h, 2222, "192.168.1.31", {"to_port": 22}), 4, "ids are not used again")
	equal(_ids(h), [1, 3, 4], "in the order they were added")


func _ids(h: GameHost) -> Array:
	return (device(h, "router5")["rules"] as Array).map(func(found: Dictionary) -> int: return int(found["id"]))


func test_changing_a_rule() -> void:
	var h: GameHost = host()
	refused(h.submit(ChangeRuleCommand.new("router5", 1, rule(22))), "UNKNOWN_DEVICE", "no router")
	online(h)
	refused(h.submit(ChangeRuleCommand.new("router5", 1, rule(22))), "UNKNOWN_RULE", "no rule")
	allow(h, 22)
	allow(h, 80)
	refused(h.submit(ChangeRuleCommand.new("router5", 1, rule(80))), "RULE_EXISTS", "into a copy of the other", "port")
	refused(h.submit(ChangeRuleCommand.new("router5", 1, rule(22, ""))), "BAD_ADDRESS", "without a destination", "to_ip")
	does(h, ChangeRuleCommand.new("router5", 1, rule(22)))
	var reply: Dictionary = does(h, ChangeRuleCommand.new("router5", 1, rule(443, "192.168.1.31", {"from": "192.0.2.90"})))
	equal(reply["text"], "", "nothing to say about it")
	equal(device(h, "router5")["rules"][0], {"id": 1, "action": "allow", "from": "192.0.2.90", "outside": 1, "proto": "tcp", "port": 443,
			"to_ip": "192.168.1.31", "to_port": 0}, "changed, with its id and its place")
	var over: Dictionary = does(h, ChangeRuleCommand.new("router5", 1, rule(0, "192.168.1.31")))
	check(str(over.get("text", "")).contains("TCP port 80 from anyone, is never reached") and str(over["text"]).contains("TCP all ports from anyone"),
			"the one below is never reached now: " + str(over.get("text", "")))


func test_moving_a_rule() -> void:
	var h: GameHost = host()
	refused(h.submit(MoveRuleCommand.new("router5", 1, 1)), "UNKNOWN_DEVICE", "no router")
	online(h)
	refused(h.submit(MoveRuleCommand.new("router5", 1, 1)), "UNKNOWN_RULE", "no rule")
	for port: int in [22, 80, 443]:
		allow(h, port)
	refused(h.submit(MoveRuleCommand.new("router5", 1, -1)), "AT_THE_END", "above the top", "step")
	refused(h.submit(MoveRuleCommand.new("router5", 3, 1)), "AT_THE_END", "below the bottom", "step")
	for step: int in [0, 2, -5]:
		refused(h.submit(MoveRuleCommand.new("router5", 2, step)), "BAD_STEP", "%d steps" % step, "step")
	equal(does(h, MoveRuleCommand.new("router5", 3, -1))["text"], "", "nothing to say about it")
	equal(_ids(h), [1, 3, 2], "up")
	does(h, MoveRuleCommand.new("router5", 1, 1))
	equal(_ids(h), [3, 1, 2], "down")


func test_a_rule_that_is_never_reached() -> void:
	var h: GameHost = host()
	online(h)
	allow(h, 22)
	var hidden: Dictionary = does(h, AddRuleCommand.new("router5", rule(22, "192.168.1.31", {"from": "192.0.2.90"})))
	equal(hidden["rule_id"], 2, "it is taken all the same")
	check(str(hidden["text"]).contains("192.0.2.90") and str(hidden["text"]).contains("TCP port 22 from anyone") and not str(hidden["text"]).contains("{"),
			"and the reply says which one decides: " + str(hidden["text"]))
	equal(does(h, MoveRuleCommand.new("router5", 2, -1))["text"], "", "above the other it counts")
	check(str(does(h, MoveRuleCommand.new("router5", 2, 1))["text"]) != "", "and below it does not")
	for other: Dictionary in [{"proto": "udp"}, {"proto": "any"}, {"port": 23}]:
		equal(does(h, AddRuleCommand.new("router5", rule(22, "192.168.1.31", other)))["text"], "", "reached: " + str(other))


func test_the_first_rule_that_fits_decides() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	allow(h, 80)
	var allowed: int = allow(h, 22)
	var block: int = int(does(h, AddRuleCommand.new("router5", {"action": "block", "from": "192.0.2.44", "port": 22}))["rule_id"])
	_first(h, "OK")
	does(h, MoveRuleCommand.new("router5", block, -1))
	var stopped: Dictionary = _first(h, "BLOCKED_BY_FIREWALL", "router5")
	check(str(stopped["plain"]).contains("blocks TCP port 22 from 192.0.2.44"), "it names the rule: " + str(stopped["plain"]))
	check(str((stopped["forward"] as Array)[-1]["what"]).contains("blocks TCP port 22"), "in the trace too")
	does(h, ChangeRuleCommand.new("router5", block, {"action": "block", "from": "192.0.2.90", "port": 22}))
	_first(h, "OK")
	does(h, ChangeRuleCommand.new("router5", block, rule(22, "192.168.1.77")))
	_first(h, "HOST_UNREACHABLE", "router5")
	does(h, MoveRuleCommand.new("router5", allowed, -1))
	_first(h, "OK")


func test_what_does_not_fit_in_the_closest_rule() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	var id: int = allow(h, 23)
	var stopped: Dictionary = _first(h, "BLOCKED_BY_FIREWALL", "router5")
	check(str(stopped["plain"]).contains("it is for port 23, and this wanted 22"), "the port: " + str(stopped["plain"]))
	does(h, ChangeRuleCommand.new("router5", id, rule(22, "192.168.1.30", {"from": "198.51.100.10"})))
	stopped = _first(h, "BLOCKED_BY_FIREWALL")
	check(str(stopped["plain"]).contains("only lets 198.51.100.10 in, and this came from 192.0.2.44"), "who: " + str(stopped["plain"]))
	does(h, ChangeRuleCommand.new("router5", id, rule(22, "192.168.1.30", {"proto": "udp"})))
	stopped = _first(h, "BLOCKED_BY_FIREWALL")
	check(str(stopped["plain"]).contains("it is for UDP and this came as TCP"), "the kind: " + str(stopped["plain"]))
	does(h, ChangeRuleCommand.new("router5", id, rule(23, "192.168.1.30", {"proto": "udp"})))
	stopped = _first(h, "BLOCKED_BY_FIREWALL")
	check(str(stopped["plain"]).contains("no rule in its list"), "too far off to mention: " + str(stopped["plain"]))


func test_the_way_in_step_by_step() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	var stopped: Dictionary = _first(h, "BLOCKED_BY_FIREWALL", "router5")
	equal(hop_keys(stopped["forward"]), PackedStringArray(["net_start", "isp_deliver", "fibre_in", "BLOCKED_BY_FIREWALL"]), "in from the fibre box and no further")
	equal([stopped["from"], stopped["name"], stopped["resolved"], stopped["port"]], ["net:micke", "vrangbo.example", "203.0.113.58", 22], "by name, for SSH")
	equal(firm(h)["customers"]["micke"]["name_ip"], "203.0.113.58", "the name was set the first time")
	var id: int = allow(h, 22, "192.168.1.77", {"from": "192.0.2.44"})
	var lost: Dictionary = _first(h, "HOST_UNREACHABLE", "router5")
	check(str(lost["plain"]).contains("sent it on to an address nobody has"), "about the rule: " + str(lost["plain"]))
	does(h, ChangeRuleCommand.new("router5", id, rule(22)))
	var half: Array = tries(h)
	equal([half.size(), half[0]["code"], half[1]["code"], half[1]["port"]], [2, "OK", "BLOCKED_BY_FIREWALL", 80], "SSH works, the page does not")
	equal([firm(h)["customers"]["micke"]["ssh"], firm(h)["customers"]["micke"]["web"]], [true, false], "and the state says which")
	equal(firm(h)["first"][3], false, "half is not done")
	equal(hop_keys(half[0]["forward"]), PackedStringArray(["net_start", "isp_deliver", "fibre_in", "port_forward", "switch", "server_bridge", "port_open"]), "all the way in")
	equal(hop_keys(half[0]["back"]), PackedStringArray(["send_gateway", "server_bridge", "switch", "forward_back", "fibre_out", "isp_forward", "arrive_answer"]), "and out again")
	equal(half[0]["forward"][6]["device"], "vm1", "to his machine")
	_clean(half[0])
	allow(h, 80)
	does(h, SetNatCommand.new("router5", false))
	var both: Array = tries(h)
	equal([both[0]["code"], both[1]["code"], both[1]["service"]], ["OK", "OK", "web page"], "both, and the answer needs no NAT for that")
	equal(firm(h)["first"], [true, true, true, true], "the last job")
	equal([firm(h)["customers"]["micke"]["state"], firm(h)["customers"]["micke"]["reached_day"]], ["reached", firm(h)["day"]], "reached, today")
	equal(device(h, "router5")["wide_open"], false, "two doors are not wide open")


func test_from_inside_to_the_outside_address() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	tries(h)
	equal(ping(h, "pc1", "vrangbo.example")["code"], "OK", "the router answers a ping to itself")
	for target: String in ["203.0.113.58", "vrangbo.example"]:
		var own: Dictionary = connects(h, "pc1", target, 80)
		equal([own["code"], own["fail_device"]], ["PORT_CLOSED", "router5"], "a connection ends at the router")
		check(str(own["plain"]).contains("tried from outside"), "and the sentence says why: " + str(own["plain"]))
		check(str(own["forward"][own["forward"].size() - 1]["what"]).contains("from inside"), "so does the hop")
		_clean(own)


func test_the_answer_needs_a_gateway() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	does(h, SetMachineCommand.new("vm1", 256, 10, "192.168.1.30", "255.255.255.0", ""))
	var lost: Dictionary = _first(h, "NO_RETURN_ROUTE", "vm1")
	check(str(lost["text"]).contains("folkrace has no default gateway"), "the reason: " + str(lost["text"]))
	check(str(lost["plain"]).begins_with("It arrived at folkrace"), "plain: " + str(lost["plain"]))
	does(h, SetMachineCommand.new("vm1", 256, 10, "192.168.1.30", "255.255.255.0", "192.168.1.9"))
	_first(h, "NO_RETURN_ROUTE", "vm1")
	does(h, SetMachineCommand.new("vm1", 256, 10, "192.168.1.30", "255.255.255.0", "192.168.1.1"))
	_first(h, "OK")


func test_answers_from_the_internet_need_no_rule() -> void:
	var h: GameHost = host()
	online(h)
	equal(device(h, "router5")["rules"], [], "an empty list")
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "answers to what went out come back in")
	equal(connects(h, "pc1", "198.51.100.10", 80)["code"], "OK", "connections too")


func test_the_machine_at_the_other_end() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	does(h, SetMachinePowerCommand.new("vm1", false))
	_first(h, "MACHINE_OFF", "vm1")
	does(h, SetPowerCommand.new(false))
	_first(h, "MACHINE_OFF", "server")
	does(h, SetPowerCommand.new(true))
	machine(h, "small", "192.168.1.31", 64, 2)
	does(h, ChangeRuleCommand.new("router5", 1, rule(22, "192.168.1.31")))
	_first(h, "MACHINE_TOO_SMALL", "vm2")
	equal(device(h, "server")["machines"][1]["web"], false, "nothing was put on it")
	does(h, SetMachinePowerCommand.new("vm1", true))
	does(h, ChangeRuleCommand.new("router5", 1, rule(22, "192.168.1.30", {"to_port": 2222})))
	var closed: Dictionary = _first(h, "PORT_CLOSED", "vm1")
	check(str(closed["plain"]).contains("2222"), "the port it came to: " + str(closed["plain"]))
	does(h, ChangeRuleCommand.new("router5", 1, rule(22, "192.168.1.5")))
	_first(h, "PORT_CLOSED", "server")


func test_micke_installs_on_the_machine_he_reaches() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	machine(h, "second", "192.168.1.31")
	doors(h)
	does(h, ChangeRuleCommand.new("router5", 1, rule(22, "192.168.1.31")))
	equal(device(h, "server")["machines"][1]["web"], false, "nothing on the second one")
	tries(h)
	equal(device(h, "server")["machines"][1]["web"], true, "now the forum is on it")


func test_wide_open() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	var id: int = allow(h, 0, "192.168.1.30", {"from": "192.0.2.44", "proto": "any"})
	equal(device(h, "router5")["wide_open"], false, "all ports for one address is not wide open")
	_first(h, "OK")
	does(h, ChangeRuleCommand.new("router5", id, rule(0)))
	equal(device(h, "router5")["wide_open"], true, "all ports for anyone is")
	_first(h, "OK")
	var block: int = int(does(h, AddRuleCommand.new("router5", {"action": "block", "port": 0}))["rule_id"])
	equal(device(h, "router5")["wide_open"], true, "a block below it changes nothing")
	does(h, MoveRuleCommand.new("router5", block, -1))
	equal(device(h, "router5")["wide_open"], false, "a block for everything above it does")
	_first(h, "BLOCKED_BY_FIREWALL")
	does(h, RemoveRuleCommand.new("router5", id))
	doors(h)
	for port_id: int in [3, 4]:
		does(h, MoveRuleCommand.new("router5", port_id, -1))
	_first(h, "OK")


func test_a_changed_address() -> void:
	var h: GameHost = host()
	online(h, "bas", "auto")
	micke_gone(h)
	doors(h)
	_first(h, "OK")
	var old_ip: String = str(firm(h)["customers"]["micke"]["name_ip"])
	unplug(h, "router5/wan")
	var none: Dictionary = _first(h, "HOST_UNREACHABLE", "isp")
	check(str(none["plain"]).contains("INTERNET"), "about the way in: " + str(none["plain"]))
	refused(h.submit(PointNameCommand.new()), "NO_INTERNET_ADDRESS", "a name with nothing to point at")
	cable(h, "fibre/lan", "router5/wan")
	var now_ip: String = str(device(h, "router5")["wan"]["ip"])
	check(now_ip != old_ip, "a new address from the ISP")
	var moved: Dictionary = _first(h, "NAME_POINTS_ELSEWHERE", "isp")
	check(str(moved["plain"]).contains(old_ip) and str(moved["plain"]).contains(now_ip), "both addresses: " + str(moved["plain"]))
	equal(hop_keys(moved["forward"]), PackedStringArray(["name_answer", "NAME_POINTS_ELSEWHERE"]), "the trace")
	equal([firm(h)["customers"]["micke"]["ssh"], firm(h)["customers"]["micke"]["state"]], [false, "reached"], "he cannot get in now, but has been in")
	equal(h.submit(LookupCommand.new("pc1", "vrangbo.example"))["lookup"]["resolved"], old_ip, "the name servers still say the old one")
	does(h, PointNameCommand.new())
	equal(firm(h)["customers"]["micke"]["name_ip"], now_ip, "pointed at the new one")
	_first(h, "OK")


func test_no_internet_address_the_first_time() -> void:
	var h: GameHost = host()
	online(h, "bas", "auto")
	micke_gone(h)
	equal(h.submit(LookupCommand.new("pc1", "vrangbo.example"))["lookup"]["code"], "NAME_NOT_FOUND", "no such name yet")
	unplug(h, "router5/wan")
	refused(h.submit(AskMickeCommand.new()), "NO_INTERNET_ADDRESS", "nothing to point the name at")
	equal(firm(h)["customers"]["micke"]["name_ip"], "", "and it is not set")


func test_a_rule_left_behind_by_a_new_inside_network() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	does(h, SetRouterLanCommand.new("router5", "10.0.0.1", "255.255.255.0"))
	var lost: Dictionary = _first(h, "HOST_UNREACHABLE", "router5")
	equal(hop_keys(lost["forward"])[3], "forward_lost", "the rule leads outside the network")


func test_an_answer_by_another_way_out_is_lost() -> void:
	var h: GameHost = host()
	online(h)
	micke_gone(h)
	doors(h)
	cable(h, "router/eth0", "switch/9")
	router(h, "eth0", "192.168.1.2")
	does(h, SetMachineCommand.new("vm1", 256, 10, "192.168.1.30", "255.255.255.0", "192.168.1.2"))
	var lost: Dictionary = _first(h, "NO_RETURN_ROUTE", "vm1")
	check(str(lost["text"]).to_lower().contains("the router has no port"), "the old router knows no way: " + str(lost["text"]))
