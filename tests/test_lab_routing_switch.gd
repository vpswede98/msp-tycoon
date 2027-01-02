extends "res://tests/case_lab.gd"
## Switches with addresses: one that routes between its VLANs, and one that can be reached itself. The first ones are networks as they are set in a
## course, some of them wrong in one place, with the answer real equipment gives. What each of them goes by is in docs/NOTE_CHECKS.md.

const ROUTING := "m24"


## An address in a VLAN of a switch, or a port with one of its own.
func own(h: LabHost, id: String, where: int, ip: String, more: Dictionary = {}) -> void:
	does(h, LabVlanIpCommand.new(id, where, {"ip": ip, "mask": M}.merged(more, true)))


func vlans(h: LabHost, id: String, numbers: Array) -> void:
	for number: int in numbers:
		does(h, SetVlanCommand.new(id, number, "Net %d" % number))


## A computer on a port of a switch, with the address 10 in this VLAN's network and the first one there as its gateway.
func in_vlan(h: LabHost, id: String, port: int, vlan: int, last: int = 10) -> String:
	access(h, id, str(port), vlan)
	var made: String = at(h, "10.0.%d.%d" % [vlan, last], "10.0.%d.1" % vlan)
	join(h, made + "/eth0", "%s/%d" % [id, port])
	return made


func finds(h: LabHost, what: String, label: String) -> void:
	var all: Array = LabCheck.findings(h.sheet())
	check(all.any(func(one: Dictionary) -> bool: return one["what"] == what), "%s: %s is told of: %s" % [label, what, all.map(func(one: Dictionary) -> String: return one["what"])])
	for turn: int in 3:
		for line: Dictionary in LabCheck.say(h.sheet()):
			check(not str(line["text"]).contains("{"), label + ": a gap in: " + str(line["text"]))


func writes(h: LabHost, from: String, to: String, line: String, label: String) -> void:
	equal(LabAnswer.of(h.sheet(), pinged(h, from, to)), line, label)


func _same_after(h: LabHost, label: String) -> void:
	var before: Dictionary = h.get_state()["devices"]
	var other: LabHost = lab()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), label + ": it can be saved and read")
	equal(JSON.stringify(other.get_state()["devices"]), JSON.stringify(before), label + ": and is the same")


# 1. Three VLANs on one switch that routes, with an address in each. Everybody reaches everybody.
func _three(h: LabHost) -> Dictionary:
	var s: String = put(h, ROUTING, "Core")
	vlans(h, s, [10, 20, 30])
	var out: Dictionary = {"s": s}
	for vlan: int in [10, 20, 30]:
		own(h, s, vlan, "10.0.%d.1" % vlan)
		out[vlan] = in_vlan(h, s, vlan / 10, vlan)
	return out


func test_01_three_vlans_in_one_switch() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	for from: int in [10, 20, 30]:
		for to: int in [10, 20, 30]:
			if from != to:
				gives(h, n[from], "10.0.%d.10" % to, "OK", "from VLAN %d to VLAN %d" % [from, to])
			gives(h, n[from], "10.0.%d.1" % to, "OK", "the switch itself, asked from VLAN %d for its address in %d" % [from, to])
	var result: Dictionary = pinged(h, n[10], "10.0.20.10")
	equal((result["forward"] as Array).filter(func(hop: Dictionary) -> bool: return hop["device"] == n["s"]).size(), 1, "it is one thing on the way")
	finds(h, "ALL_WELL", "all well")
	_same_after(h, "three VLANs")
	var b: String = in_vlan(h, n["s"], 11, 10, 11)
	gives(h, n[10], "10.0.10.11", "OK", "inside a VLAN it is an ordinary switch")
	check(not (pinged(h, n[10], "10.0.10.11")["forward"] as Array).any(func(hop: Dictionary) -> bool: return str(hop["key"]).begins_with("forward")), "and nothing is routed there")
	gives(h, b, "10.0.30.10", "OK", "the new one gets out as well")


# 2. The switch that routes stands in the middle: a trunk to a switch on the next floor, and a port of its own to the router. Routes both ways.
func _floors(h: LabHost, carried: Array = [10, 20], back: bool = true) -> Dictionary:
	var core: String = put(h, ROUTING, "Core")
	var floor_two: String = put(h, "s24v", "Floor 2")
	var r: String = put(h, "r40", "R1")
	vlans(h, core, [10, 20])
	vlans(h, floor_two, [10, 20])
	trunk(h, core, "1", 1, carried)
	trunk(h, floor_two, "24", 1, [10, 20])
	join(h, core + "/1", floor_two + "/24")
	own(h, core, 10, "10.0.10.1")
	own(h, core, 20, "10.0.20.1")
	own(h, core, LabVlanIp.ALONE + 24, "10.0.0.2", {"mask": M30})
	face(h, r, 1, "10.0.0.1", M30)
	face(h, r, 2, "10.0.99.1")
	join(h, core + "/24", r + "/port1")
	route(h, core, "0.0.0.0", "10.0.0.1", "0.0.0.0")
	route(h, r, "10.0.10.0", "10.0.0.2")
	if back:
		route(h, r, "10.0.20.0", "10.0.0.2")
	var d: String = serving(h, "10.0.99.5", "10.0.99.1", ["web"])
	join(h, d + "/eth0", r + "/port2")
	return {"core": core, "floor": floor_two, "r": r, "d": d, "a": in_vlan(h, floor_two, 1, 10), "b": in_vlan(h, floor_two, 2, 20)}


func test_02_two_floors_and_a_router() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _floors(h)
	gives(h, n["a"], "10.0.20.10", "OK", "from one VLAN to the other, down the trunk and up again")
	gives(h, n["a"], "10.0.99.5", "OK", "through the port on its own")
	gives(h, n["d"], "10.0.20.10", "OK", "and from the other side")
	equal(str(does(h, ConnectCommand.new(n["b"], "10.0.99.5", 80, "tcp"))["connect"]["code"]), "OK", "a page too")
	gives(h, n["a"], "10.0.0.2", "OK", "the address of the port")
	finds(h, "ALL_WELL", "all well")
	_same_after(h, "two floors")


# 3. Wrong in one place: the trunk on the switch that routes does not carry VLAN 20.
func test_03_the_trunk_leaves_one_out() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _floors(h, [10])
	gives(h, n["a"], "10.0.99.5", "OK", "VLAN 10 gets through")
	gives(h, n["b"], "10.0.20.1", "VLAN_MISMATCH", "VLAN 20 is stopped at the trunk")
	writes(h, n["b"], "10.0.99.5", "Reply from 10.0.20.10: Destination host unreachable.", "nobody answers for the gateway")
	equal(net_of(h, n["core"], 20)["up"], false, "no port carries it, so the address is not in use")
	# The network is gone from what the switch knows, so its route to everything else is used, and R1 sends it back.
	check(LabAnswer.of(h.sheet(), pinged(h, n["a"], "10.0.20.1")).ends_with("TTL expired in transit."), "it goes round between the switch and R1")
	finds(h, "OWN_DARK", "the trunk")
	trunk(h, n["core"], "1", 1, [10, 20])
	gives(h, n["b"], "10.0.99.5", "OK", "ticked, it works")


func net_of(h: LabHost, id: String, number: int) -> Dictionary:
	for one: Dictionary in device(h, id)["nets"]:
		if int(one["id"]) == number:
			return one
	return {}


# 4. Wrong in one place: the address is there, but the VLAN was never made on the switch that routes.
func test_04_the_vlan_was_never_made() -> void:
	var h: LabHost = lab()
	var core: String = put(h, ROUTING, "Core")
	vlans(h, core, [10])
	own(h, core, 10, "10.0.10.1")
	own(h, core, 20, "10.0.20.1")
	var a: String = in_vlan(h, core, 1, 10)
	var b: String = at(h, "10.0.20.10", "10.0.20.1")
	join(h, b + "/eth0", core + "/2")
	gives(h, b, "10.0.10.10", "VLAN_MISMATCH", "it is in VLAN 1, and the address in VLAN 20 is not in use")
	writes(h, a, "10.0.20.10", "Reply from 10.0.10.1: Destination net unreachable.", "the switch knows no such network")
	finds(h, "OWN_GONE", "the VLAN")
	vlans(h, core, [20])
	access(h, core, "2", 20)
	gives(h, b, "10.0.10.10", "OK", "made, and the port put in it")
	does(h, RemoveVlanCommand.new(core, 20))
	equal([net_of(h, core, 20)["ip"], net_of(h, core, 20)["up"]], ["10.0.20.1", false], "taken away, the address stays and is not in use")
	_same_after(h, "a VLAN that is not there")


# 5. Wrong in one place: the router has no route back to one of the VLANs.
func test_05_no_way_back() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _floors(h, [10, 20], false)
	gives(h, n["a"], "10.0.99.5", "OK", "VLAN 10 has one")
	gives(h, n["b"], "10.0.99.5", "NO_RETURN_ROUTE", "VLAN 20 has none")
	writes(h, n["b"], "10.0.99.5", "Request timed out.", "it got there, and nothing came back")
	# Both ways between the two are lost for one reason: R1 has no route to VLAN 20. The server was put out first and is asked first, so what is told of
	# is what R1 throws away on its way to VLAN 20.
	finds(h, "NO_ROUTE", "the way back")
	var lost: Array = LabCheck.findings(h.sheet()).filter(func(one: Dictionary) -> bool: return one["what"] == "NO_ROUTE")
	equal(lost.map(func(one: Dictionary) -> String: return one["about"][0]), [n["r"]], "once, and about the router that has no route")


# 6. Wrong in one place: the computer has the right numbers and is plugged in to a port in another VLAN.
func test_06_the_wrong_port() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	access(h, n["s"], "1", 30)
	var result: Dictionary = gives(h, n[10], "10.0.20.10", "VLAN_MISMATCH", "its gateway is in another VLAN")
	check(str(result["plain"]).contains("10.0.10.1") and str(result["plain"]).contains("Core"), "it says whose address that is: " + str(result["plain"]))
	finds(h, "GATEWAY_ELSEWHERE", "the port")


# 7. An ordinary switch with an address, in a VLAN for those who look after the network. To answer others it needs a gateway.
func test_07_reaching_a_switch() -> void:
	var h: LabHost = lab()
	var core: String = put(h, ROUTING, "Core")
	var s: String = put(h, "s8v", "Floor 2")
	vlans(h, core, [10, 99])
	vlans(h, s, [10, 99])
	trunk(h, core, "24", 1, [10, 99])
	trunk(h, s, "8", 1, [10, 99])
	join(h, core + "/24", s + "/8")
	own(h, core, 10, "10.0.10.1")
	own(h, core, 99, "10.0.99.1")
	var a: String = in_vlan(h, s, 1, 10)
	var near: String = in_vlan(h, core, 2, 99)
	gives(h, near, "10.0.99.2", "HOST_UNREACHABLE", "it has no address yet")
	own(h, s, 99, "10.0.99.2", {"gateway": ""})
	gives(h, near, "10.0.99.2", "OK", "from its own VLAN")
	var result: Dictionary = gives(h, a, "10.0.99.2", "NO_RETURN_ROUTE", "from another network it hears and can't answer")
	check(str(result["plain"]).contains("gateway"), "and that is what it says: " + str(result["plain"]))
	writes(h, a, "10.0.99.2", "Request timed out.", "which is all a computer sees of it")
	own(h, s, 99, "10.0.99.2", {"gateway": "10.0.99.1"})
	gives(h, a, "10.0.99.2", "OK", "with one it answers")
	gives(h, a, "10.0.99.10", "OK", "and what passes through it never needed any of this")
	equal(device(h, s)["own"], {"vlan": 99, "ip": "10.0.99.2", "mask": M, "gateway": "10.0.99.1"}, "it can be seen")
	_same_after(h, "a switch with an address")
	own(h, s, 10, "10.0.10.2", {"gateway": "10.0.10.1"})
	gives(h, near, "10.0.99.2", "HOST_UNREACHABLE", "it has one address, not two")
	gives(h, a, "10.0.10.2", "OK", "in the VLAN it was moved to")
	own(h, s, 77, "10.0.10.2", {"gateway": "10.0.10.1"})
	check(str(pinged(h, a, "10.0.10.2")["code"]) != "OK", "in a VLAN it does not have, it is not in use")
	does(h, LabVlanIpCommand.new(s, 1, {}))
	equal(device(h, s)["own"], {}, "and it can be taken away")


# 8. Two switches that route, with a cable between a port of its own on each, and a route in both.
func test_08_two_that_route() -> void:
	var h: LabHost = lab()
	var one: String = put(h, ROUTING, "Core 1")
	var two: String = put(h, ROUTING, "Core 2")
	for pair: Array in [[one, 10, "10.9.0.1"], [two, 20, "10.9.0.2"]]:
		vlans(h, pair[0], [pair[1]])
		own(h, pair[0], pair[1], "10.0.%d.1" % int(pair[1]))
		own(h, pair[0], LabVlanIp.ALONE + 24, pair[2], {"mask": M30})
	join(h, one + "/24", two + "/24")
	var a: String = in_vlan(h, one, 1, 10)
	var b: String = in_vlan(h, two, 1, 20)
	gives(h, a, "10.0.20.10", "NO_ROUTE", "neither knows the other's network")
	writes(h, a, "10.0.20.10", "Reply from 10.0.10.1: Destination net unreachable.", "and says so")
	finds(h, "NO_ROUTE", "the routes")
	route(h, one, "10.0.20.0", "10.9.0.2")
	gives(h, a, "10.0.20.10", "NO_RETURN_ROUTE", "one way only")
	route(h, two, "10.0.10.0", "10.9.0.1")
	gives(h, a, "10.0.20.10", "OK", "there and back")
	gives(h, b, "10.0.10.10", "OK", "and from the other side")
	says_no(h, LabVlanIpCommand.new(one, 30, {"ip": "10.9.0.2", "mask": M30}), "OVERLAPS", "a VLAN can't have the network of a port")


# 9. Each VLAN is handed its addresses by the switch, or by a server in another VLAN.
func test_09_handing_out() -> void:
	var h: LabHost = lab()
	var s: String = put(h, ROUTING, "Core")
	vlans(h, s, [10, 20, 30])
	own(h, s, 10, "10.0.10.1", {"first": "10.0.10.50", "last": "10.0.10.60"})
	own(h, s, 20, "10.0.20.1")
	own(h, s, 30, "10.0.30.1")
	access(h, s, "1", 10)
	access(h, s, "2", 20)
	access(h, s, "3", 30)
	var d: String = serving(h, "10.0.30.5", "10.0.30.1", ["addresses"])
	join(h, d + "/eth0", s + "/3")
	does(h, LabPoolCommand.new(d, 0, {"ip": "10.0.20.0", "mask": M, "first": "10.0.20.50", "last": "10.0.20.60", "gateway": "10.0.20.1", "dns": ""}))
	does(h, LabRelayCommand.new(s, 20, "10.0.30.5"))
	var a: String = put(h, "pc")
	join(h, a + "/eth0", s + "/1")
	var b: String = put(h, "pc")
	join(h, b + "/eth0", s + "/2")
	equal([device(h, a)["ports"]["eth0"]["ip"], device(h, a)["gateway"]], ["10.0.10.50", "10.0.10.1"], "from the switch itself")
	equal([device(h, b)["ports"]["eth0"]["ip"], device(h, b)["gateway"]], ["10.0.20.50", "10.0.20.1"], "from the server, passed on")
	gives(h, a, "10.0.20.50", "OK", "and they reach each other")
	says_no(h, LabVlanIpCommand.new(s, 20, {"ip": "10.0.20.1", "mask": M, "first": "10.0.20.70", "last": "10.0.20.80"}), "LAB_RELAY_HERE", "both at once")
	_same_after(h, "handing out")


## An address without any light in its VLAN is not in use, and a port that is shut or empty takes its address with it.
func test_an_address_goes_with_the_light() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	does(h, DisconnectCableCommand.new(int(device(h, n[30])["ports"]["eth0"]["cable_id"])))
	equal(net_of(h, n["s"], 30)["up"], false, "nobody is left in VLAN 30")
	check(str(pinged(h, n[10], "10.0.30.1")["code"]) != "OK", "so its address does not answer from VLAN 10 either")
	writes(h, n[10], "10.0.30.1", "Reply from 10.0.10.1: Destination net unreachable.", "the network is gone")
	join(h, n[30] + "/eth0", n["s"] + "/3")
	gives(h, n[10], "10.0.30.1", "OK", "with the cable back it does")


## A port goes from its VLAN to having an address of its own, and back.
func test_a_port_of_its_own_and_back() -> void:
	var h: LabHost = lab()
	var s: String = put(h, ROUTING, "Core")
	vlans(h, s, [10])
	access(h, s, "5", 10)
	own(h, s, LabVlanIp.ALONE + 5, "10.0.5.1")
	var its: Dictionary = device(h, s)["ports"]["5"]
	equal([int(its["vlan"]), its["mode"], its["ip"]], [0, "access", "10.0.5.1"], "it is in no VLAN")
	says_no(h, LabVlanIpCommand.new(s, 10, {"ip": "10.0.5.2", "mask": M}), "OVERLAPS", "no VLAN can have the same network")
	access(h, s, "5", 10)
	its = device(h, s)["ports"]["5"]
	equal([int(its["vlan"]), its["ip"], net_of(h, s, LabVlanIp.ALONE + 5)], [10, "", {}], "put in a VLAN, its address is gone")
	own(h, s, LabVlanIp.ALONE + 5, "10.0.5.1")
	does(h, LabVlanIpCommand.new(s, LabVlanIp.ALONE + 5, {}))
	equal(int(device(h, s)["ports"]["5"]["vlan"]), 1, "taken away, the port is in VLAN 1")
	while h.can_undo():
		check(h.undo(), "taken back")
	while h.can_redo():
		check(h.redo(), "and done again")
	equal(int(device(h, s)["ports"]["5"]["vlan"]), 1, "as it was at the end")


func test_what_is_refused() -> void:
	var h: LabHost = lab()
	var core: String = put(h, ROUTING)
	var page: String = put(h, "s8v")
	var plain: String = put(h, "s8")
	var r: String = put(h, "r40")
	var fine: Dictionary = {"ip": "10.0.1.1", "mask": M}
	says_no(h, LabVlanIpCommand.new(plain, 1, fine), "LAB_NO_OWN_ADDRESS", "a switch without settings")
	says_no(h, LabVlanIpCommand.new(r, 1, fine), "LAB_NO_OWN_ADDRESS", "a router")
	says_no(h, LabVlanIpCommand.new("d99", 1, fine), "LAB_NO_OWN_ADDRESS", "nothing at all")
	for where: int in [0, -3, 4095, 5000]:
		says_no(h, LabVlanIpCommand.new(core, where, fine), "LAB_OWN_WHERE", "VLAN %d" % where)
	says_no(h, LabVlanIpCommand.new(core, LabVlanIp.ALONE + 25, fine), "LAB_OWN_WHERE", "a port it does not have")
	says_no(h, LabVlanIpCommand.new(page, LabVlanIp.ALONE + 1, fine), "LAB_OWN_WHERE", "a port of one that does not route")
	for wrong: Dictionary in [{"ip": "10.0.1", "mask": M}, {"ip": "10.0.1.1", "mask": "255.0.255.0"}, {"ip": "", "mask": M}, {"ip": "10.0.1.0", "mask": M}]:
		for id: String in [core, page]:
			var reply: Dictionary = h.submit(LabVlanIpCommand.new(id, 1, wrong))
			check(not bool(reply["ok"]) and str(reply["text"]) != "" and not str(reply["text"]).contains("{"), "%s is refused: %s" % [wrong, reply.get("text", "")])
	check(not bool(h.submit(LabVlanIpCommand.new(page, 1, fine.merged({"gateway": "10.0.2.1"})))["ok"]), "a gateway on another network")
	check(not bool(h.submit(LabVlanIpCommand.new(core, 1, fine.merged({"first": "10.0.2.5", "last": "10.0.2.9"})))["ok"]), "addresses from another network")
	for command: NetCommand in [SetRouterNetCommand.new(core, 1, fine), SetRouterLanCommand.new(core, "10.0.1.1", M)]:
		check(not bool(h.submit(command)["ok"]), command.type_name() + " is for routers")
	for number: int in range(1, 33):
		own(h, core, number, "10.1.%d.1" % number)
	says_no(h, LabVlanIpCommand.new(core, 33, fine), "LAB_OWN_FULL", "one more than there is room for")


## A copy has the same settings, and a file that no command could have made is not read.
func test_copies_and_strange_files() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	own(h, n["s"], LabVlanIp.ALONE + 24, "10.0.99.1")
	route(h, n["s"], "0.0.0.0", "10.0.99.2", "0.0.0.0")
	var copied: String = does(h, LabCopyCommand.new([n["s"]], 400, 400))["devices"][n["s"]]
	for part: String in ["nets", "routes", "vlans"]:
		equal((device(h, copied)[part] as Array).map(func(one: Dictionary) -> Array: return [one["id"], one.get("ip", one.get("to", one.get("name", "")))]),
				(device(h, n["s"])[part] as Array).map(func(one: Dictionary) -> Array: return [one["id"], one.get("ip", one.get("to", one.get("name", "")))]), part + " of the copy")
	equal(int(device(h, copied)["ports"]["24"]["vlan"]), 0, "and its port by itself")
	var saved: String = JSON.stringify(h.sheet().to_save())
	for change: Array in [["\"10.0.99.1\"", "\"10.0.10.7\""], ["\"id\":5024", "\"id\":5099"], ["\"id\":5024", "\"id\":4999"], ["\"10.0.20.1\"", "\"10.0.20\""]]:
		check(saved.contains(change[0]), "it says %s somewhere" % change[0])
		check(not lab().load_save(JSON.parse_string(saved.replace(change[0], change[1]))), "with %s in place of %s it is not read" % [change[1], change[0]])
	check(lab().load_save(JSON.parse_string(saved)), "as it was it is")


## The rings of the story's rules hold here too: two cables between a switch that routes and one that does not, with spanning tree and without.
func test_a_ring_through_it() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _floors(h)
	trunk(h, n["core"], "2", 1, [10, 20])
	trunk(h, n["floor"], "23", 1, [10, 20])
	join(h, n["core"] + "/2", n["floor"] + "/23")
	gives(h, n["a"], "10.0.20.10", "OK", "spanning tree shuts one of the two")
	var plain: String = put(h, "s8")
	join(h, plain + "/1", n["core"] + "/3")
	join(h, plain + "/2", n["core"] + "/4")
	gives(h, n["a"], "10.0.20.10", "OK", "a ring in VLAN 1 with one that has none is no business of VLAN 10")
	finds(h, "NOT_KNOWN", "but it is told of")
