extends "res://tests/case_net.gd"
## VLANs on the switch, tags, networks on the router and what they may reach. Every setup
## is made by commands, and every failure has to name what is really wrong with it.


func test_swapping_the_boxes_changes_nothing() -> void:
	var h: GameHost = at("zeb")
	while str(firm(h)["net"]["state"]) == "none":
		end_day(h)
	var before: Dictionary = h.get_state()["devices"]
	new_boxes(h)
	var after: Dictionary = h.get_state()["devices"]
	equal([after["switch"]["model"], after["switch"]["managed"], after["router5"]["model"], after["router5"]["name"]], ["s24v", true, "r8", "Tallnet R8"], "the new ones")
	for id: String in ["switch", "router5"]:
		equal(after[id]["ports"], before[id]["ports"], id + ": every cable and address")
	for key: String in ["rules", "nets", "wan", "nat", "dhcp"]:
		equal(after["router5"][key], before["router5"][key], key + " read over")
	for customer: String in ["micke", "gittan", "zeb"]:
		equal(ask(h, customer)[-1]["code"], "OK", customer + " still gets in")


func test_another_vlan_on_the_same_switch() -> void:
	var h: GameHost = boxes()
	vlan(h, 10, "Servers")
	access(h, "5", 10)
	var result: Dictionary = stops(h, "pc1", SERVER, "VLAN_MISMATCH", ["port 1 ", "port 5", "VLAN 1 (Office)", "VLAN 10 (Servers)", "PC-1", "Bergfors G140"], "PC-1 in 1, the server in 10")
	equal([result["fail_device"], result["fail_port"]], ["switch", "switch/5"], "where")
	equal(result["cables_forward"].size(), 1, "it got as far as the switch")
	access(h, "1", 10)
	equal(ping(h, "pc1", SERVER)["code"], "OK", "both in 10")
	stops(h, "pc1", "203.0.113.1", "VLAN_MISMATCH", ["its gateway, 192.168.1.1", "port 24", "Tallnet R8"], "but then the gateway is in 1")


func test_trunks_and_tags() -> void:
	var h: GameHost = boxes()
	var micke: String = HOME["micke"]
	vlan(h, 10)
	vlan(h, 20)
	moved(h, "micke", micke, "192.168.1.1", 10)
	stops(h, "pc1", micke, "VLAN_MISMATCH", ["the tag 10", "without a tag"], "the machine has a tag and the port is an access port")
	access(h, "1", 10)
	trunk(h, "5", 1, [20])
	stops(h, "pc1", micke, "VLAN_MISMATCH", ["port 5", "VLAN 10"], "the trunk does not carry it")
	trunk(h, "5", 1, [10, 20])
	equal(ping(h, "pc1", micke)["code"], "OK", "now it does")
	var passed: Dictionary = hop_of(ping(h, "pc1", micke)["forward"], "switch")
	check(str(passed["what"]).contains("tag 10"), "and the trace shows the tag: " + str(passed["what"]))
	trunk(h, "5", 10, [20])
	stops(h, "pc1", micke, "VLAN_MISMATCH", ["without a tag", "the tag 10"], "10 is the native one there")
	trunk(h, "1", 10, [20])
	equal(ping(h, "pc1", HOME["gittan"])["code"], "OK", "a machine without a tag is in the native VLAN")


func test_the_way_out_from_a_machine_is_told_too() -> void:
	var h: GameHost = boxes()
	vlan(h, 10)
	vlan(h, 20)
	# Zeb and Micke are on the same server.
	for tags: Array in [[10, 20, "inside"], [10, 0, "inside"], [10, 10, ""]]:
		moved(h, "micke", HOME["micke"], "192.168.1.1", tags[0])
		moved(h, "zeb", HOME["zeb"], "192.168.1.1", tags[1])
		var walked: Dictionary = h._sim._walk("vm1", Ip.parse(HOME["micke"]), Ip.parse(HOME["zeb"]), "ping", false, [], [])
		equal([walked["code"], walked["variant"]], ["VLAN_MISMATCH" if tags[2] != "" else "OK", tags[2]], "tags %s" % str(tags))
	moved(h, "micke", HOME["micke"], "192.168.1.1", 10)
	for setup: Array in [["access", 1, [], "tagged"], ["trunk", 1, [20], "not_allowed"], ["trunk", 10, [20], "from_tag"]]:
		does(h, SetPortVlanCommand.new("switch", "5", setup[0], setup[1], setup[2]))
		var walked: Dictionary = h._sim._walk("vm1", Ip.parse(HOME["micke"]), Ip.parse("192.168.1.10"), "ping", false, [], [])
		equal([walked["code"], walked["variant"]], ["VLAN_MISMATCH", setup[3]], "out of the server: " + setup[3])
	trunk(h, "5", 1, [10])
	trunk(h, "1", 1, [10])
	var walked: Dictionary = h._sim._walk("vm1", Ip.parse(HOME["micke"]), Ip.parse("192.168.1.10"), "ping", false, [], [])
	equal([walked["code"], walked["variant"]], ["VLAN_MISMATCH", "host"], "PC-1 does not read tags")


func test_every_way_a_vlan_stops_it_has_words() -> void:
	var entry: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary)["codes"]["VLAN_MISMATCH"]
	for variant: String in ["", "trunk", "not_allowed", "native", "from_tag", "from_native", "tagged", "host", "machine", "router", "no_net", "inside", "gone", "gone_out", "gone_tag", "gone_native"]:
		for key: String in ["title", "text", "plain", "check", "hop"]:
			check(str(entry.get(key + ("_" + variant if variant != "" else ""), "")) != "", "%s for '%s'" % [key, variant])


func test_the_router_and_its_tags() -> void:
	var h: GameHost = boxes()
	vlan(h, 30)
	access(h, "1", 30)
	trunk(h, "24", 1, [30])
	pc_dns(h, "pc1", "172.16.0.10", "172.16.0.1", "198.51.100.53")
	equal(ping(h, "pc1", "203.0.113.1")["code"], "GATEWAY_UNREACHABLE", "nobody has that gateway yet")
	var id: int = net(h, "172.16.0.1", "lan1", 31, "Us")
	stops(h, "pc1", "203.0.113.1", "VLAN_MISMATCH", ["LAN 1", "the tag 30", "the tag 31", "its gateway, 172.16.0.1"], "another tag on the router")
	does(h, SetRouterNetCommand.new("router5", id, {"tag": 30}))
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "a router on a stick: out on the internet, translated")
	equal(ping(h, "pc1", SERVER)["code"], "OK", "and over to the server")
	equal(ping(h, "pc1", "192.168.1.1")["code"], "OK", "and to the router's other address")
	equal(ask(h, "zeb")[-1]["code"], "OK", "Zeb is not disturbed")


func test_router_drops_a_tag_it_has_no_network_for() -> void:
	var h: GameHost = boxes()
	vlan(h, 30)
	access(h, "1", 30)
	trunk(h, "24", 1, [30])
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "router5/lan2")
	stops(h, "pc1", "192.168.1.20", "VLAN_MISMATCH", ["the tag 30", "Tallnet R8"], "PC-2 is behind the router's own ports")


func test_reach_goes_one_way_and_answers_come_back() -> void:
	var h: GameHost = at("apart")
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "from the office to a machine, and the answer back")
	equal(h._sim.gets_to("vm1", Ip.parse("10.10.10.10")), {}, "not from the machine")
	reach(h, 2, 1, false)
	var result: Dictionary = stops(h, "pc1", HOME["micke"], "BLOCKED_BETWEEN_NETWORKS", ["PCs", "Office", "Tallnet R8"], "neither way")
	equal(result["fail_device"], "router5", "at the router")
	equal(ping(h, "pc1", "192.168.1.1")["code"], "OK", "the router's own addresses answer")
	equal(ping(h, "pc1", "stadsnat.example")["code"], "OK", "and the internet is not one of its networks")
	reach(h, 1, 2, true)
	equal(h._sim.gets_to("vm1", Ip.parse("10.10.10.10")), {"way": "router", "from_net": "Office", "to_net": "PCs"}, "the other way round")


func test_an_answer_the_router_never_saw_the_start_of() -> void:
	var h: GameHost = boxes()
	# On one wire and in two networks: PC-1's wide mask makes it ask the machine straight away,
	# and the machine answers by way of the router.
	var id: int = net(h, "192.168.2.1", "lan2", 0, "Servers")
	cable(h, "router5/lan2", "switch/23")
	moved(h, "micke", "192.168.2.30", "192.168.2.1")
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "", "255.255.0.0")
	equal(ping(h, "pc1", "192.168.2.30")["code"], "OK", "it works by luck")
	reach(h, id, 1, false)
	var result: Dictionary = stops(h, "pc1", "192.168.2.30", "NO_RETURN_ROUTE", [], "until the router says no")
	check(str(result["text"]).contains("never saw this conversation start"), "and says so: " + str(result["text"]))


func test_masks_decide_who_is_a_neighbour() -> void:
	var h: GameHost = at("apart")
	pc_dns(h, "pc1", "10.10.10.10", "10.10.10.1", "", "255.0.0.0")
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "a wide mask that does not hold the target")
	does(h, SetRouterNetCommand.new("router5", 2, {"ip": "192.168.2.1"}))
	pc_dns(h, "pc1", "192.168.2.10", "192.168.2.1", "", "255.255.0.0")
	var result: Dictionary = stops(h, "pc1", HOME["micke"], "HOST_UNREACHABLE", ["255.255.0.0", "192.168.0.0 to 192.168.255.255", "192.168.1.0 to 192.168.1.255"], "one that does")
	check(str(result["text"]).contains("router"), "says that a router is needed")
	pc_dns(h, "pc1", "192.168.2.10", "192.168.2.1", "", M)
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "the right one")
	var narrow: GameHost = boxes()
	pc_dns(narrow, "pc1", "192.168.1.10", "", "", "255.255.255.240")
	stops(narrow, "pc1", HOME["micke"], "NO_GATEWAY", ["255.255.255.240", "192.168.1.0 to 192.168.1.15", HOME["micke"]], "too narrow, and no gateway")


func test_a_vlan_and_a_subnet_for_each_customer() -> void:
	var h: GameHost = boxes()
	var number: int = 0
	trunk(h, "5", 1, [])
	for customer: String in ["micke", "gittan", "zeb"]:
		number += 1
		var tag: int = 100 + number
		var gateway: String = "10.0.%d.9" % number
		vlan(h, tag, customer)
		trunk(h, "5", 1, range(101, tag + 1))
		trunk(h, "24", 1, range(101, tag + 1))
		var id: int = net(h, gateway, "lan1", tag, customer, "255.255.255.248")
		for other: Dictionary in device(h, "router5")["nets"]:
			if int(other["id"]) != id:
				reach(h, id, int(other["id"]), false)
				if int(other["id"]) != 1:
					reach(h, int(other["id"]), id, false)
		var ip: String = "10.0.%d.12" % number
		moved(h, customer, ip, gateway, tag, "255.255.255.248")
		for rule_now: Dictionary in device(h, "router5")["rules"]:
			if str(rule_now["to_ip"]) == HOME[customer]:
				var changed: Dictionary = rule_now.duplicate()
				changed["to_ip"] = ip
				does(h, ChangeRuleCommand.new("router5", int(rule_now["id"]), changed))
	for customer: String in ["micke", "gittan", "zeb"]:
		equal(ask(h, customer)[-1]["code"], "OK", customer + " gets in")
	equal(ping(h, "pc1", "10.0.2.12")["code"], "OK", "the office gets at them")
	equal(h._sim.gets_to("vm1", Ip.parse("10.0.2.12")), {}, "they do not get at each other")
	equal(firm(h)["net"]["state"], "done", "and that is what was asked for")


func test_a_physically_separate_switch() -> void:
	var h: GameHost = boxes()
	buy(h, "s8")
	net(h, "192.168.9.1", "lan3")
	unplug(h, "server/eth0")
	cable(h, "server/eth0", "switch8/1")
	cable(h, "switch8/8", "router5/lan3")
	does(h, SetServerAddressCommand.new("192.168.9.5", M, "192.168.9.1"))
	for customer: String in ["micke", "gittan", "zeb"]:
		moved(h, customer, HOME[customer].replace(".1.", ".9."), "192.168.9.1")
	reach(h, 2, 1, false)
	equal(firm(h)["net"]["state"], "fitted", "the rules still lead to the old addresses")
	equal((firm(h)["net"]["cut_off"] as Array).map(func(line: Dictionary) -> String: return line["code"]), ["HOST_UNREACHABLE", "HOST_UNREACHABLE", "HOST_UNREACHABLE"], "so all three are cut off")
	equal(Guide._apart_step(h.get_state()), "net_rules", "and that is what is left")
	for rule_now: Dictionary in device(h, "router5")["rules"]:
		var changed: Dictionary = rule_now.duplicate()
		changed["to_ip"] = str(rule_now["to_ip"]).replace(".1.", ".9.")
		does(h, ChangeRuleCommand.new("router5", int(rule_now["id"]), changed))
	equal([firm(h)["net"]["state"], (device(h, "switch")["vlans"] as Array).size()], ["done", 1], "without a single VLAN")


func test_the_small_switch_passes_tags_on() -> void:
	var h: GameHost = boxes()
	buy(h, "s8")
	vlan(h, 10)
	unplug(h, "server/eth0")
	cable(h, "server/eth0", "switch8/1")
	cable(h, "switch8/8", "switch/5")
	trunk(h, "5", 1, [10])
	moved(h, "micke", HOME["micke"], "192.168.1.1", 10)
	access(h, "1", 10)
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "with the tag still on")
	stops(h, "pc1", HOME["gittan"], "VLAN_MISMATCH", ["gittan"], "and the one without a tag is in 1")


func test_a_cable_too_many_joins_them_again() -> void:
	var h: GameHost = at("apart")
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "")
	equal(ping(h, "pc1", SERVER)["code"], "VLAN_MISMATCH", "apart")
	does(h, SetPortVlanCommand.new("switch", "20", "access", 20))
	cable(h, "switch/20", "router5/lan3")
	equal(ping(h, "pc1", SERVER)["code"], "OK", "both VLANs in ports of one inside network")


## The switch in the garage made into one that is typed to, with its cable in PC-1. A VLAN that goes leaves its ports where they are.
func _typed(h: GameHost) -> void:
	var its: NetworkSim.SimDevice = h._sim.dev("switch")
	h._sim._become(its, "k24")
	its.plugged = true
	its.console_to = "pc1"


func test_a_vlan_that_is_not_on_the_switch() -> void:
	var h: GameHost = boxes()
	_typed(h)
	vlan(h, 10)
	moved(h, "micke", HOME["micke"], "192.168.1.1", 10)
	access(h, "1", 10)
	trunk(h, "5", 1, [10])
	equal(ping(h, "pc1", HOME["micke"])["code"], "OK", "with a tag over a trunk")
	does(h, RemoveVlanCommand.new("switch", 10))
	stops(h, "pc1", HOME["micke"], "VLAN_MISMATCH", ["port 1 is in VLAN 10, and there is no VLAN 10 on this switch"], "in at an ordinary port")
	stops(h, "pc1", "203.0.113.1", "VLAN_MISMATCH", ["port 1", "no VLAN 10"], "nor out to anywhere else")
	var out_of_it: Dictionary = h._sim._walk("vm1", Ip.parse(HOME["micke"]), Ip.parse("192.168.1.10"), "ping", false, [], [])
	equal([out_of_it["code"], out_of_it["variant"]], ["VLAN_MISMATCH", "gone_tag"], "in with a tag")
	access(h, "1", 1)
	stops(h, "pc1", HOME["micke"], "VLAN_MISMATCH", ["It came without a tag", "with the tag 10"], "PC-1 is in another one now, and goes all the way to the server without a tag")
	trunk(h, "5", 10, [])
	stops(h, "pc1", HOME["gittan"], "VLAN_MISMATCH", ["port 5"], "nothing gets in where the native one is not there")
	out_of_it = h._sim._walk("vm2", Ip.parse(HOME["gittan"]), Ip.parse("192.168.1.10"), "ping", false, [], [])
	equal([out_of_it["code"], out_of_it["variant"]], ["VLAN_MISMATCH", "gone_native"], "nor out")
	vlan(h, 10)
	access(h, "1", 10)
	equal(ping(h, "pc1", HOME["gittan"])["code"], "OK", "made again, and all of it lives")


func test_no_address_through_a_dead_port() -> void:
	var h: GameHost = host()
	online(h)
	micke_here(h)
	_typed(h)
	dhcp(h)
	vlan(h, 10)
	for port: String in ["6", "24"]:
		access(h, port, 10)
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "192.168.1.100", "both ends in 10")
	does(h, RemoveVlanCommand.new("switch", 10))
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "", "gone with the VLAN")
	stops(h, "laptop", "192.168.1.1", "NO_LEASE", ["Tallnet R5", "no VLAN 10 on"], "and the reason is that it is not there")
	for port: String in ["6", "24"]:
		access(h, port, 1)
	does(h, SetPortsShutCommand.new("switch", ["24"], true))
	stops(h, "laptop", "192.168.1.1", "NO_LEASE", ["Tallnet R5", "port 24 is shut down"], "or the port that is shut")
	does(h, SetPortsShutCommand.new("switch", ["24"], false))
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "192.168.1.100", "and it has one again")


func test_dhcp_on_each_network() -> void:
	var h: GameHost = host()
	online(h)
	micke_here(h)
	# The laptop is only here before there is a second box, so the router is made one here.
	h._sim._become(h._sim._devices["router5"], "r8")
	h._sim._become(h._sim._devices["switch"], "s24v")
	dhcp(h)
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "192.168.1.100", "from the first network")
	vlan(h, 10)
	access(h, "6", 10)
	equal(device(h, "laptop")["ports"]["eth0"]["ip"], "", "gone with the VLAN")
	stops(h, "laptop", "192.168.1.1", "NO_LEASE", ["Tallnet R5", "Office", "VLAN 10"], "and the reason is the VLAN")
	var wanted: Dictionary = net_of("172.20.0.1", "lan2", 0, "Guests", "255.255.255.0")
	wanted["dhcp"] = {"on": true, "first": "172.20.0.50", "last": "172.20.0.51"}
	does(h, SetRouterNetCommand.new("router5", 0, wanted))
	access(h, "22", 10)
	cable(h, "switch/22", "router5/lan2")
	var laptop: Dictionary = device(h, "laptop")
	equal([laptop["ports"]["eth0"]["ip"], laptop["gateway"]], ["172.20.0.50", "172.20.0.1"], "from the second")
	equal(device(h, "router5")["nets"][1]["dhcp"]["leases"], [{"device": "laptop", "name": "Micke's laptop", "ip": "172.20.0.50"}], "and it is written down there")
	equal(device(h, "router5")["nets"][0]["dhcp"]["leases"], [], "and not on the first")


func test_no_port_left_for_the_first_network() -> void:
	var h: GameHost = boxes()
	for number: int in [1, 2, 3, 4]:
		net(h, "10.0.%d.1" % number, "lan%d" % number)
	pc_dns(h, "pc1", "10.0.1.10", "10.0.1.1", "")
	stops(h, "pc1", "192.168.1.5", "NO_LINK", ["Office", "Tallnet R8"], "the router has no way to it")


func test_refusals() -> void:
	var h: GameHost = at("zeb")
	refused(h.submit(SetVlanCommand.new("switch", 10)), "NOT_MANAGED", "the old switch")
	refused(h.submit(SetRouterNetCommand.new("router5", 0, net_of("10.0.0.1", "lan2"))), "ONE_NETWORK", "the old router")
	h = boxes()
	refused(h.submit(SetVlanCommand.new("router5", 10)), "UNKNOWN_DEVICE", "not a switch")
	for id: int in [0, -1, 4095]:
		refused(h.submit(SetVlanCommand.new("switch", id)), "BAD_VLAN", "VLAN %d" % id, "id")
	refused(h.submit(SetVlanCommand.new("switch", 10, "x".repeat(21))), "BAD_NAME", "a long name", "name")
	refused(h.submit(RemoveVlanCommand.new("switch", 1)), "VLAN_ONE", "1 stays", "id")
	refused(h.submit(RemoveVlanCommand.new("switch", 7)), "UNKNOWN_VLAN", "none such", "id")
	refused(h.submit(SetPortVlanCommand.new("switch", "25", "access", 1)), "UNKNOWN_PORT", "no such port", "port")
	refused(h.submit(SetPortVlanCommand.new("switch", "1", "hybrid", 1)), "BAD_MODE", "no such mode", "mode")
	refused(h.submit(SetPortVlanCommand.new("switch", "1", "access", 9)), "UNKNOWN_VLAN", "make it first", "vlan")
	refused(h.submit(SetPortVlanCommand.new("switch", "1", "trunk", 1, [9])), "UNKNOWN_VLAN", "make it first", "allowed")
	refused(h.submit(SetPortVlanCommand.new("switch", "1", "trunk", 1, ["x"])), "BAD_VLAN", "not a number", "allowed")
	for id: int in range(2, 25):
		vlan(h, id)
	refused(h.submit(SetVlanCommand.new("switch", 99)), "TOO_MANY_VLANS", "24 is full", "id")
	does(h, SetVlanCommand.new("switch", 1, "Us"))
	var a: int = net(h, "10.0.0.1", "lan2", 5, "A")
	var cases: Array = [
		[net_of("10.0.0.9", "lan3"), "OVERLAPS", "ip"], [net_of("10.0.0.0", "lan3"), "BAD_ADDRESS", "ip"], [net_of("203.0.113.9", "lan3"), "OVERLAPS", "ip"],
		[net_of("10.1.0.1", "wan"), "UNKNOWN_PORT", "port"], [net_of("10.1.0.1", ""), "UNKNOWN_PORT", "port"],
		[net_of("10.1.0.1", "lan2", 5), "PORT_TAKEN", "tag"], [net_of("10.1.0.1", "lan2", 4095), "BAD_VLAN", "tag"],
		[net_of("10.1.0.1", "lan2", 6, "x".repeat(21)), "BAD_NAME", "name"], [net_of("64.0.0.1", "lan3", 0, "", "254.0.0.0"), "BAD_MASK", "mask"],
		[net_of("10.1.0.1", "lan3", 0, "", "255.255.255.255"), "BAD_MASK", "mask"],
	]
	for case: Array in cases:
		refused(h.submit(SetRouterNetCommand.new("router5", 0, case[0])), case[1], str(case[0]), case[2])
	var ranged: Dictionary = net_of("10.1.0.1", "lan3")
	ranged["dhcp"] = {"on": true, "first": "10.1.0.1", "last": "10.2.0.9"}
	refused(h.submit(SetRouterNetCommand.new("router5", 0, ranged)), "OFF_NETWORK", "a range elsewhere", "last")
	refused(h.submit(SetRouterNetCommand.new("router5", 1, {"port": "lan3"})), "FIRST_NET_STAYS", "the first has what is left", "port")
	refused(h.submit(RemoveRouterNetCommand.new("router5", 1)), "FIRST_NET_STAYS", "the first stays")
	refused(h.submit(RemoveRouterNetCommand.new("router5", 77)), "UNKNOWN_NET", "none such")
	refused(h.submit(SetReachCommand.new("router5", a, a, false)), "SAME_NET", "to itself")
	refused(h.submit(SetReachCommand.new("router5", a, 77, false)), "UNKNOWN_NET", "none such")
	refused(h.submit(SetRouterLanCommand.new("router5", "10.0.0.77", M)), "OVERLAPS", "the inside page too", "ip")
	refused(h.submit(SetInternetCommand.new("router5", "fixed", "10.0.0.7", M, "10.0.0.8")), "OVERLAPS", "and the internet page", "ip")
	refused(h.submit(AddRuleCommand.new("router5", rule(25, "10.9.0.5"))), "OFF_NETWORK", "a rule to nowhere", "to_ip")
	does(h, AddRuleCommand.new("router5", rule(25, "10.0.0.5")))
	refused(h.submit(CreateMachineCommand.new("t", 64, 2, "barkbat", "192.168.1.77", M, "", "", 5000)), "BAD_VLAN", "a tag too big", "vlan")
	for number: int in range(3, 17):
		net(h, "10.%d.0.1" % number, "lan2", number + 10)
	refused(h.submit(SetRouterNetCommand.new("router5", 0, net_of("10.99.0.1", "lan2", 99))), "TOO_MANY_NETS", "16 is full")


func test_renaming_the_first_network_loses_nothing() -> void:
	var h: GameHost = boxes()
	does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	net(h, "10.0.0.1", "lan2")
	reach(h, 1, 2, false)
	var before: Dictionary = device(h, "router5")["nets"][0]
	var sent: Dictionary = before.duplicate(true)
	sent.erase("id")
	sent["name"] = "Us"
	does(h, SetRouterNetCommand.new("router5", 1, sent))
	before.merge({"name": "Us", "called": "Us"}, true)
	equal(device(h, "router5")["nets"][0], before, "only the name")
	does(h, SetRouterNetCommand.new("router5", 1, {"name": "We"}))
	before.merge({"name": "We", "called": "We"}, true)
	equal(device(h, "router5")["nets"][0], before, "and with nothing but the name")


func test_removing_puts_things_back() -> void:
	var h: GameHost = boxes()
	vlan(h, 10)
	vlan(h, 20)
	trunk(h, "3", 10, [20])
	trunk(h, "4", 1, [10, 20])
	trunk(h, "6", 10, [1, 20])
	does(h, RemoveVlanCommand.new("switch", 10))
	var ports: Dictionary = device(h, "switch")["ports"]
	equal([ports["3"]["vlan"], ports["3"]["allowed"], ports["4"]["allowed"]], [1, [20], [20]], "off every port")
	equal([ports["6"]["vlan"], ports["6"]["allowed"]], [1, [20]], "1 goes without a tag now, so it is not ticked as well")
	check(host().load_save(h.to_save()), "which can be saved")
	var a: int = net(h, "10.0.0.1", "lan1")
	equal(device(h, "router5")["nets"][0]["ports"], ["lan2", "lan3", "lan4"], "it took a port")
	equal(device(h, "router5")["nets"][0]["reach"], [a], "and may be reached")
	does(h, RemoveRouterNetCommand.new("router5", a))
	equal([device(h, "router5")["nets"][0]["ports"], device(h, "router5")["nets"][0]["reach"]], [["lan1", "lan2", "lan3", "lan4"], []], "all back")
	equal(device(h, "router5")["ports"]["lan1"]["ip"], "192.168.1.1", "with the address")
	equal(ask(h, "zeb")[-1]["code"], "OK", "and all works")


func test_the_longest_prefix_wins() -> void:
	var h: GameHost = at("apart")
	# A fixed internet side with a wide mask that holds the inside network.
	var router_now: NetworkSim.SimDevice = h._sim._devices["router5"]
	router_now.ports["wan"].ip = Ip.parse("10.200.0.2")
	router_now.ports["wan"].mask = Ip.parse("255.0.0.0")
	equal(h._sim._nat_route(router_now, Ip.parse("10.10.10.77"))["side"], "lan", "24 before 8")
	equal(h._sim._nat_route(router_now, Ip.parse("10.10.11.77"))["side"], "wan", "8 for the rest")


func test_commands_travel() -> void:
	for command: NetCommand in [SetVlanCommand.new("switch", 10, "a"), RemoveVlanCommand.new("switch", 10), SetPortVlanCommand.new("switch", "3", "trunk", 1, [2, 3]),
			SetRouterNetCommand.new("router5", 2, net_of("10.0.0.1", "lan2", 4, "n")), RemoveRouterNetCommand.new("router5", 2), SetReachCommand.new("router5", 1, 2, true),
			SetDhcpCommand.new("router5", true, "a", "b", 3), CreateMachineCommand.new("a", 1, 2, "b", "c", "d", "e", "f", 7), SetMachineCommand.new("vm1", 1, 2, "c", "d", "e", "f", 7)]:
		var there: NetCommand = NetCommand.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())) as Dictionary)
		equal(JSON.parse_string(JSON.stringify(there.to_dict())), JSON.parse_string(JSON.stringify(command.to_dict())), command.type_name())
