extends "res://tests/case_net.gd"
## Odd setups, where it is easy to blame the wrong thing. What each answer names has to be what
## is really wrong there, and following it has to help.

const HALF := "255.255.255.128"
const WIDE := "255.255.0.0"


func all_text(result: Dictionary) -> String:
	return "%s %s %s %s" % [result["title"], result["text"], result["plain"], result["check"]]


## Set a PC to anything. These setups have masks that no form would suggest.
func host_at(h: GameHost, id: String, ip: String, mask: String, gateway: String = "192.168.1.1") -> void:
	pc(h, id, ip, mask, gateway)


# --- 1: whose mask is wrong ---

func test_a_right_mask_is_not_blamed() -> void:
	var h: GameHost = at("zeb")
	does(h, SetServerAddressCommand.new("192.168.1.200", HALF, ""))
	unplug(h, "server/eth0")
	var result: Dictionary = ping(h, "pc1", "192.168.1.200")
	equal(result["code"], "HOST_UNREACHABLE", "nobody there")
	check(not all_text(result).contains("mask"), "the server has no cable, and no mask is to blame: " + all_text(result))
	h = boxes()
	does(h, SetServerAddressCommand.new("192.168.1.200", HALF, ""))
	vlan(h, 10)
	access(h, "5", 10)
	stops(h, "pc1", "192.168.1.200", "VLAN_MISMATCH", ["VLAN 10"], "the VLAN is what stops it")


func test_a_mask_is_blamed_when_a_router_stands_between() -> void:
	var h: GameHost = boxes()
	office_apart(h)
	host_at(h, "pc1", "10.10.10.10", "255.0.0.0", "10.10.10.1")
	net(h, "10.20.20.1", "lan3", 0, "Third")
	unplug(h, "server/eth0")
	cable(h, "server/eth0", "router5/lan3")
	does(h, SetServerAddressCommand.new("10.20.20.5", M, "10.20.20.1"))
	var result: Dictionary = stops(h, "pc1", "10.20.20.5", "HOST_UNREACHABLE", ["255.0.0.0", "10.20.20.0 to 10.20.20.255", "PC-1"], "the mask is too wide")
	check(str(result["check"]).contains("mask"), "and it says so")
	host_at(h, "pc1", "10.10.10.10", M, "10.10.10.1")
	equal(ping(h, "pc1", "10.20.20.5")["code"], "OK", "with the mask it named")


func test_a_pc_on_the_wrong_wire_has_no_wrong_mask() -> void:
	var h: GameHost = boxes()
	office_apart(h)
	# PC-1 has numbers for the servers' network, and its cable is still in the office's.
	host_at(h, "pc1", "192.168.1.10", M, "192.168.1.1")
	stops(h, "pc1", SERVER, "VLAN_MISMATCH", ["VLAN 20", "VLAN 1"], "the port is wrong, not the mask")


# --- 3: an answer that has nowhere to go ---

func test_no_nat_is_not_blamed_for_a_mask() -> void:
	var h: GameHost = boxes()
	net(h, "10.0.0.1", "lan3", 0, "Third")
	unplug(h, "server/eth0")
	cable(h, "server/eth0", "router5/lan3")
	does(h, SetServerAddressCommand.new("10.0.0.5", M, "10.0.0.1"))
	host_at(h, "pc1", "192.168.77.10", WIDE)
	for nat: bool in [true, false]:
		does(h, SetNatCommand.new("router5", nat))
		var result: Dictionary = stops(h, "pc1", "10.0.0.5", "NO_RETURN_ROUTE", ["192.168.77.10", "192.168.1.0 to 192.168.1.255", "Tallnet R8", "mask"], "to the server, NAT %s" % nat)
		check(not all_text(result).contains("NAT"), "NAT has nothing to do with it: " + all_text(result))
	does(h, SetNatCommand.new("router5", true))
	var out: Dictionary = stops(h, "pc1", "203.0.113.1", "NO_RETURN_ROUTE", ["192.168.77.10", "192.168.1.0 to 192.168.1.255", "Tallnet R8", "mask"], "to the internet")
	check(not all_text(out).contains("NAT"), "NAT is on: " + all_text(out))
	does(h, SetNatCommand.new("router5", false))
	equal(ping(h, "pc1", "203.0.113.1")["code"], "NO_NAT", "with NAT off it never gets that far")
	does(h, SetNatCommand.new("router5", true))
	host_at(h, "pc1", "192.168.1.77", M)
	equal([ping(h, "pc1", "203.0.113.1")["code"], ping(h, "pc1", "10.0.0.5")["code"]], ["OK", "OK"], "an address on the router's network mends both")


# --- 5: the first and the last address of a network ---

func test_the_last_address_is_for_everybody() -> void:
	var h: GameHost = at("zeb")
	host_at(h, "pc1", "192.168.1.10", HALF)
	host_at(h, "pc2", "192.168.1.127", M)
	stops(h, "pc1", "192.168.1.127", "HOST_UNREACHABLE", ["192.168.1.127", "192.168.1.0 to 192.168.1.127", "last", "PC-1"], "PC-1 calls everybody")
	host_at(h, "pc1", "192.168.1.200", HALF, "")
	host_at(h, "pc2", "192.168.1.128", M)
	stops(h, "pc1", "192.168.1.128", "HOST_UNREACHABLE", ["192.168.1.128", "192.168.1.128 to 192.168.1.255", "first"], "the name of the network")
	host_at(h, "pc1", "192.168.1.200", M)
	equal(ping(h, "pc1", "192.168.1.128")["code"], "OK", "with a wider mask it is a number like any other")
	check(all_text(connects(h, "pc1", "192.168.1.255", 80)).contains("192.168.1.0 to 192.168.1.255"), "the same words for a connection")


func test_a_router_passes_nothing_to_everybody() -> void:
	var h: GameHost = boxes()
	does(h, SetRouterNetCommand.new("router5", 1, net_of("192.168.1.1", "", 0, "", HALF)))
	host_at(h, "pc2", "192.168.1.127", M)
	var result: Dictionary = stops(h, "pc2", "203.0.113.1", "NO_RETURN_ROUTE", ["192.168.1.127", "192.168.1.0 to 192.168.1.127", "Tallnet R8"], "the answer is for everybody")
	check(not all_text(result).contains("NAT"), "not NAT: " + all_text(result))
	net(h, "10.0.0.1", "lan3", 0, "Third")
	unplug(h, "pc1/eth0")
	cable(h, "pc1/eth0", "router5/lan3")
	host_at(h, "pc1", "10.0.0.5", M, "10.0.0.1")
	result = stops(h, "pc1", "192.168.1.127", "HOST_UNREACHABLE", ["192.168.1.127", "192.168.1.0 to 192.168.1.127", "Tallnet R8"], "from another network")
	equal(result["fail_device"], "router5", "the router stops it")


# --- 6 and 2: what counts as apart ---

func test_somebody_else_with_the_same_number_is_not_the_pc() -> void:
	var h: GameHost = boxes()
	vlan(h, 20)
	access(h, "2", 20)
	pc_dns(h, "pc2", HOME["gittan"], "192.168.1.1", "")
	for line: Dictionary in firm(h)["net"]["reaches"]:
		check(str(line["pc"]) != "pc2", "%s gets to a machine with that number, not to PC-2" % line["customer"])


func test_a_pc_that_is_pulled_out_proves_nothing() -> void:
	for way: String in ["cable", "address"]:
		var h: GameHost = boxes()
		vlan(h, 20, "PCs")
		access(h, "1", 20)
		access(h, "23", 20)
		net(h, "10.10.10.1", "lan2", 0, "PCs")
		cable(h, "switch/23", "router5/lan2")
		var held: String = str(device(h, "pc2")["ports"]["eth0"]["peer"])
		if way == "cable":
			unplug(h, "pc2/eth0")
		else:
			does(h, SetPcAddressCommand.new("pc2", "", "", ""))
		pc_dns(h, "pc1", "10.10.10.10", "10.10.10.1", "198.51.100.53")
		var reply: Dictionary = reach(h, 1, 2, false)
		equal([reply.get("net_done", false), firm(h)["net"]["state"], firm(h)["net"]["idle"], firm(h)["net"].get("idle_pc", "")],
				[false, "fitted", "office", "PC-2"], "PC-2 without its " + way)
		equal(Guide._apart_step(h.get_state()), "net_own_pc", "and that is what is asked for")
		equal(Guide.net_values(h.get_state()).get("idle_pc", ""), "PC-2", "by its name")
		if way == "cable":
			cable(h, "pc2/eth0", held)
			equal((firm(h)["net"]["reaches"] as Array).size(), 3, "there it is again")


# --- 7 and 8: tags ---

func test_a_tag_that_decides_is_named() -> void:
	var h: GameHost = boxes()
	vlan(h, 10, "Servers")
	trunk(h, "5", 1, [10])
	moved(h, "micke", HOME["micke"], "192.168.1.1", 10)
	var walked: Dictionary = h._sim.connect_port("vm1", Ip.parse("192.168.1.10"), 80)
	equal(walked["code"], "VLAN_MISMATCH", "in 10, and PC-1 in 1")
	var said: String = str(walked["plain"]) + str(walked["text"])
	check(said.contains("tag 10") and not said.contains("port 5 (") and not said.contains("is in VLAN 10 (Servers) and"), "the tag decides, not the port: " + said)
	check(not str(walked["check"]).contains("put port 5"), "a trunk is not moved to a VLAN: " + str(walked["check"]))
	access(h, "1", 10)
	walked = h._sim.connect_port("vm2", Ip.parse("192.168.1.10"), 80)
	said = str(walked["plain"]) + str(walked["text"])
	check(walked["code"] == "VLAN_MISMATCH" and said.contains("without a tag") and said.contains("trunk"), "no tag on a trunk: " + said)


func test_the_native_number_as_a_tag_loses_the_answer() -> void:
	var h: GameHost = boxes()
	vlan(h, 10)
	access(h, "1", 10)
	trunk(h, "5", 10, [1])
	moved(h, "micke", HOME["micke"], "192.168.1.1", 10)
	var walked: Dictionary = h._sim._walk("vm1", Ip.parse(HOME["micke"]), Ip.parse("192.168.1.10"), "ping", false, [], [])
	equal(walked["code"], "OK", "it is let in with the tag")
	var result: Dictionary = h._sim.connect_port("vm1", Ip.parse("192.168.1.10"), 80)
	equal(h._sim._exchange(result, h._sim._start_values("vm1", ""), "vm1", Ip.parse("192.168.1.10"), "ping", "reply")["code"], "NO_RETURN_ROUTE", "and the answer comes without one")
	stops(h, "pc1", HOME["micke"], "VLAN_MISMATCH", ["port 5", "VLAN 10", "without a tag", "tag 10"], "why it cannot be heard")
	trunk(h, "5", 1, [10])
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "with a tag both ways")


func test_a_lease_takes_both_ways() -> void:
	var h: GameHost = boxes()
	vlan(h, 10)
	access(h, "7", 10)
	trunk(h, "24", 10, [1])
	does(h, SetDhcpCommand.new("router5", false))
	var id: int = net(h, "10.0.0.1", "lan1", 10, "Tagged")
	does(h, SetDhcpCommand.new("router5", true, "10.0.0.20", "10.0.0.30", id))
	h._sim._devices["laptop"].present = true
	cable(h, "laptop/eth0", "switch/7")
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "", "the question goes out without the tag, so nobody hears it")


# --- 9: saves ---

func damaged(h: GameHost, change: Callable) -> bool:
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	change.call(save)
	return host().load_save(save)


func test_a_save_no_command_could_have_made() -> void:
	var h: GameHost = boxes()
	check(damaged(h, func(_s: Dictionary) -> void: pass), "untouched it loads")
	for range_now: Array in [["10.0.0.5", "10.0.0.9"], ["192.168.1.1", "192.168.1.9"], ["192.168.1.250", "192.168.1.255"]]:
		check(not damaged(h, func(s: Dictionary) -> void:
			(s["devices"]["router5"]["nets"][0]["dhcp"] as Dictionary).merge({"on": true, "first": range_now[0], "last": range_now[1]}, true)), "range %s" % str(range_now))
	check(not damaged(h, func(s: Dictionary) -> void:
		s["devices"]["router5"]["nets"][0].merge({"ip": "203.0.113.200", "mask": M}, true)), "the same network on both sides")
	for state: String in ["fitted", "done"]:
		for model: Array in [["switch", "s24"], ["router5", "r5"]]:
			check(not damaged(h, func(s: Dictionary) -> void:
				s["firm"]["net"]["state"] = state
				s["devices"][model[0]]["model"] = model[1]), "%s with the old %s" % [state, model[0]])


func test_done_without_a_day_for_tomas_is_healed() -> void:
	var h: GameHost = at("apart")
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	for one: Variant in [save["firm"]["customers"]["tomas"]]:
		one["ask_day"] = -1
	h = host()
	check(h.load_save(save), "it loads")
	check(int(person(h, "tomas")["ask_day"]) > int(firm(h)["day"]), "Tomas has a day")
	until_asked(h, "tomas")


# --- 10: not here, not a switch ---

func test_what_is_said_about_a_switch() -> void:
	var h: GameHost = at("zeb")
	var not_here: Dictionary = h.submit(SetVlanCommand.new("switch8", 10, ""))
	refused(not_here, "NOT_HERE", "it is not in the room")
	check(not str(not_here["text"]).contains("not a switch"), "and is not told that it is no switch: " + str(not_here["text"]))
	refused(h.submit(SetVlanCommand.new("router5", 10, "")), "UNKNOWN_DEVICE", "a router")
	refused(h.submit(SetVlanCommand.new("nonsense", 10, "")), "UNKNOWN_DEVICE", "nothing at all")
	refused(h.submit(SetVlanCommand.new("switch", 10, "")), "NOT_MANAGED", "the old switch")


# --- 4: what the guide says in odd setups ---

func test_one_network_reached_by_way_of_the_router() -> void:
	var h: GameHost = boxes()
	# The machines and the PCs have narrow masks, so they meet at the router, in one network.
	for customer: String in ["micke", "gittan", "zeb"]:
		moved(h, customer, HOME[customer], "192.168.1.1", 0, "255.255.255.192")
	pc_dns(h, "pc1", "192.168.1.100", "192.168.1.1", "")
	pc_dns(h, "pc2", "192.168.1.110", "192.168.1.1", "")
	var line: Dictionary = firm(h)["net"]["reaches"][0]
	equal([line["from_net"], line["to_net"]], ["", ""], "no two networks are involved")
	equal(Guide._apart_step(h.get_state()), "net_vlan", "so it is split first")


func test_a_vlan_for_each_customer_is_not_undone() -> void:
	var h: GameHost = boxes()
	var tags: Dictionary = {"micke": 11, "gittan": 12, "zeb": 13}
	for customer: String in tags:
		vlan(h, tags[customer])
		net(h, "10.0.%d.1" % tags[customer], "lan1", tags[customer], customer)
	trunk(h, "24", 1, [11, 12, 13])
	trunk(h, "5", 1, [11, 12, 13])
	moved(h, "micke", "10.0.11.30", "10.0.11.1", 11)
	for rule: Dictionary in device(h, "router5")["rules"]:
		if str(rule["to_ip"]) == HOME["micke"]:
			var changed: Dictionary = rule.duplicate()
			changed["to_ip"] = "10.0.11.30"
			does(h, ChangeRuleCommand.new("router5", int(rule["id"]), changed))
	for id: int in [2, 3, 4]:
		reach(h, id, 1, false)
	does(h, SetServerAddressCommand.new("192.168.1.5", M, "192.168.1.1"))
	equal(ask(h, "micke")[-1]["code"], "OK", "Micke is done")
	equal(Guide._apart_step(h.get_state()), "net_tag", "the next one gets a tag too")
	var values: Dictionary = Guide.net_values(h.get_state())
	equal([values["customer"], values.get("tag", "")], ["gittan", "12"], "one that has a network")


func test_a_network_without_a_name_is_called_something() -> void:
	var h: GameHost = boxes()
	vlan(h, 10)
	net(h, "10.0.0.1", "lan2", 0, "")
	equal([Guide._apart_step(h.get_state()), Guide.net_values(h.get_state())["net"]], ["net_cable", "Network 2"], "as on the router's sheet")


func test_the_office_first() -> void:
	var h: GameHost = boxes()
	equal([Guide.net_values(h.get_state()).get("for_whom", "")], ["servers"], "from the start it is the servers")
	vlan(h, 20)
	access(h, "1", 20)
	access(h, "2", 20)
	equal([Guide._apart_step(h.get_state()), Guide.net_values(h.get_state()).get("for_whom", "")], ["net_router", "office"], "the PCs' VLAN has no way to the router")
	net(h, "10.10.10.1", "lan2", 0, "PCs")
	equal([Guide._apart_step(h.get_state()), Guide.net_values(h.get_state()).get("for_whom", "")], ["net_cable", "office"], "and then a cable")
	access(h, "23", 20)
	cable(h, "switch/23", "router5/lan2")
	equal(Guide._apart_step(h.get_state()), "net_own_pc", "and then the PC itself")


func test_the_wrong_tick_is_put_back() -> void:
	var h: GameHost = boxes()
	h._sim.firm.net.state = "fitted"
	vlan(h, 20)
	access(h, "1", 20)
	access(h, "2", 20)
	access(h, "23", 20)
	net(h, "10.10.10.1", "lan2", 0, "PCs")
	cable(h, "switch/23", "router5/lan2")
	reach(h, 2, 1, false)
	pc_dns(h, "pc1", "10.10.10.10", "10.10.10.1", "")
	pc_dns(h, "pc2", "10.10.10.20", "10.10.10.1", "")
	var values: Dictionary = Guide.net_values(h.get_state())
	equal([Guide._apart_step(h.get_state()), values["from_net"], values["to_net"]], ["net_open", "PCs", "Office"], "the office has to reach the server")
	reach(h, 2, 1, true)
	equal(Guide._apart_step(h.get_state()), "net_reach", "and then the other way is closed")


func test_nothing_is_done_with_the_old_boxes() -> void:
	var h: GameHost = at("zeb")
	end_day(h)
	h._sim._apart = {"apart": true, "reaches": [], "beside": [], "cut_off": [], "idle": "", "idle_pc": "", "page": true}
	equal([h._sim.after_command("ping"), firm(h)["net"]["state"]], [false, "asked"], "a trick with addresses is not the answer")


func test_a_tag_nobody_needs_is_taken_off_again() -> void:
	var h: GameHost = boxes()
	net(h, "10.20.0.1", "lan3", 0, "Kunder")
	vlan(h, 77, "Kunder")
	cable(h, "router5/lan3", "switch/13")
	access(h, "13", 77)
	access(h, str(device(h, "server")["ports"]["eth0"]["peer"]).get_slice("/", 1), 77)
	does(h, SetServerAddressCommand.new("10.20.0.5", M, "10.20.0.1"))
	moved(h, "zeb", "10.20.0.108", "10.20.0.1", 77)
	equal(Guide._apart_step(h.get_state()), "net_untag", "the network is there already, only the tag is in the way")
	var values: Dictionary = Guide.net_values(h.get_state())
	equal([values["customer"], values["old_tag"], values["vlan_text"]], ["zeb", "77", "VLAN 77 (Kunder)"], "whose tag and which VLAN")
	moved(h, "zeb", "10.20.0.108", "10.20.0.1", 0)
	check(Guide._apart_step(h.get_state()) in ["net_address", "net_rules"], "and then it goes on")


func test_the_routers_cable_pulled_by_mistake_goes_back() -> void:
	var h: GameHost = boxes()
	var before: String = Guide._apart_step(h.get_state())
	var port: String = device(h, "router5")["ports"]["lan1"]["peer"]
	unplug(h, "router5/lan1")
	equal(Guide._apart_step(h.get_state()), "net_back", "first the cable, not a new network")
	var values: Dictionary = Guide.net_values(h.get_state())
	check(str(values["back_port"]) != "", "it says which port")
	cable(h, "router5/lan" + str(values["free_lan"]), "switch/" + str(values["back_port"]))
	equal(Guide._apart_step(h.get_state()), before, "and he goes on where he was, from " + port)
