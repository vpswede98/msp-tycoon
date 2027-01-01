extends "res://tests/case_lab.gd"
## Routers that tell each other the way, with OSPF in one area. The first ones are networks as they are set in a course, some of them wrong in one place,
## with the answer real equipment gives. What each of them goes by is in docs/NOTE_CHECKS.md.

const HOST := "0.0.0.0"
const LAN := "0.0.0.255"
const LINK := "0.0.0.3"


## Switches OSPF on. `networks` are ["10.0.1.0", "0.0.0.255"], with the area as a third when it is not 0.
func ospf(h: LabHost, id: String, networks: Array, more: Dictionary = {}) -> void:
	does(h, LabOspfCommand.new(id, _told(networks, more)))


func _told(networks: Array, more: Dictionary = {}) -> Dictionary:
	var its: Dictionary = LabOspf.blank()
	for one: Array in networks:
		its["networks"].append({"ip": one[0], "wild": one[1], "area": one[2] if one.size() > 2 else 0})
	return its.merged(more, true)


func side(cost: int = 0, hello: int = 0, dead: int = 0) -> Dictionary:
	return {"cost": cost, "hello": hello, "dead": dead}


func pull(h: LabHost, port_id: String) -> void:
	does(h, DisconnectCableCommand.new(cable_in(h, port_id)))


## The way a router has learned to this network: "10.0.12.2 cost 2", with a comma between two that cost the same, or "".
func way(h: LabHost, id: String, to: String) -> String:
	var out: PackedStringArray = []
	for one: Dictionary in device(h, id)["ospf"]["ways"]:
		if one["to"] == to:
			out.append("%s cost %d" % [one["via"], one["cost"]])
	return ", ".join(out)


## Its neighbours: "2.2.2.2 FULL/DR", one after the other.
func near(h: LabHost, id: String) -> Array:
	return (device(h, id)["ospf"]["neighbours"] as Array).map(func(one: Dictionary) -> String: return "%s %s/%s" % [one["id"], one["state"], one["role"]])


## The routers that the message was passed on by.
func through(result: Dictionary) -> Array:
	return (result["forward"] as Array).filter(func(hop: Dictionary) -> bool: return str(hop["key"]).begins_with("forward")).map(func(hop: Dictionary) -> String: return hop["name"])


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


## Three routers, each joined to both others, and a computer behind each. Router 1 has 10.0.1.0 behind it, and so on.
func _triangle(h: LabHost) -> Dictionary:
	var n: Dictionary = {}
	for number: int in [1, 2, 3]:
		var r: String = put(h, "r40", "R%d" % number)
		n["r%d" % number] = r
		face(h, r, 3, "10.0.%d.1" % number)
		n[number] = at(h, "10.0.%d.10" % number, "10.0.%d.1" % number)
		join(h, n[number] + "/eth0", r + "/port3")
	for pair: Array in [["r1", 1, "10.0.12.1", "r2", 1, "10.0.12.2"], ["r1", 2, "10.0.13.1", "r3", 1, "10.0.13.2"], ["r2", 2, "10.0.23.1", "r3", 2, "10.0.23.2"]]:
		face(h, n[pair[0]], pair[1], pair[2], M30)
		face(h, n[pair[3]], pair[4], pair[5], M30)
		join(h, "%s/port%d" % [n[pair[0]], pair[1]], "%s/port%d" % [n[pair[3]], pair[4]])
	return n


## Three in a row: R1, R2, R3, with a computer at each end.
func _row(h: LabHost) -> Dictionary:
	var n: Dictionary = {"r1": put(h, "r40", "R1"), "r2": put(h, "r40", "R2"), "r3": put(h, "r40", "R3")}
	face(h, n["r1"], 1, "10.0.1.1")
	face(h, n["r1"], 2, "10.0.12.1", M30)
	face(h, n["r2"], 1, "10.0.12.2", M30)
	face(h, n["r2"], 2, "10.0.23.1", M30)
	face(h, n["r3"], 1, "10.0.23.2", M30)
	face(h, n["r3"], 2, "10.0.3.1")
	join(h, n["r1"] + "/port2", n["r2"] + "/port1")
	join(h, n["r2"] + "/port2", n["r3"] + "/port1")
	n["a"] = at(h, "10.0.1.10", "10.0.1.1")
	n["b"] = at(h, "10.0.3.10", "10.0.3.1")
	join(h, n["a"] + "/eth0", n["r1"] + "/port1")
	join(h, n["b"] + "/eth0", n["r3"] + "/port2")
	return n


const EVERYTHING: Array = [["10.0.0.0", "0.255.255.255"]]


# 1. A triangle. Everybody hears of everything, and with a cable out it goes the other way round.
func test_01_a_triangle() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	gives(h, n[1], "10.0.2.10", "NO_ROUTE", "nobody has told them anything yet")
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], EVERYTHING, {"id": "%s.%s.%s.%s" % [r[1], r[1], r[1], r[1]]})
	for from: int in [1, 2, 3]:
		for to: int in [1, 2, 3]:
			if from != to:
				gives(h, n[from], "10.0.%d.10" % to, "OK", "from %d to %d" % [from, to])
	equal(way(h, n["r1"], "10.0.2.0"), "10.0.12.2 cost 2", "one cable and the network behind")
	equal(way(h, n["r1"], "10.0.23.0"), "10.0.12.2 cost 2, 10.0.13.2 cost 2", "the far side of the triangle, two ways as good")
	equal(way(h, n["r1"], "10.0.1.0"), "", "its own network is not learned")
	equal(near(h, n["r1"]), ["2.2.2.2 FULL/DR", "3.3.3.3 FULL/DR"], "on each cable the higher id is DR")
	equal(near(h, n["r3"]), ["1.1.1.1 FULL/BDR", "2.2.2.2 FULL/BDR"], "and the other one BDR")
	finds(h, "ALL_WELL", "all well")
	_same_after(h, "a triangle")
	pull(h, n["r1"] + "/port1")
	equal(way(h, n["r1"], "10.0.2.0"), "10.0.13.2 cost 3", "one more on the way")
	equal(through(gives(h, n[1], "10.0.2.10", "OK", "the other way round")), ["R1", "R3", "R2"], "through R3")
	pull(h, n["r1"] + "/port2")
	gives(h, n[1], "10.0.2.10", "NO_ROUTE", "with both out there is nothing left")
	equal(near(h, n["r1"]), [], "and nobody to talk to")


# 2. A cost on one side. What R1 sends goes round by R3, and the answer comes straight back: each router goes by what it has to pay itself.
func test_02_a_cost_on_one_side() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], EVERYTHING, {"sides": {"1": side(10)}} if r == "r1" else {})
	equal(way(h, n["r1"], "10.0.2.0"), "10.0.13.2 cost 3", "10 to R2 and 1 + 1 round by R3")
	equal(way(h, n["r2"], "10.0.1.0"), "10.0.12.1 cost 2", "R2 pays 1 to R1")
	var result: Dictionary = gives(h, n[1], "10.0.2.10", "OK", "there and back")
	equal(through(result), ["R1", "R3", "R2"], "there")
	equal((result["back"] as Array).filter(func(hop: Dictionary) -> bool: return str(hop["key"]).begins_with("forward")).map(func(hop: Dictionary) -> String: return hop["name"]), ["R2", "R1"], "and back")
	_same_after(h, "a cost")


# 3. Wrong in one place: R3 has the cable to R2 in area 1.
func test_03_another_area() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r1"], EVERYTHING)
	ospf(h, n["r2"], EVERYTHING)
	ospf(h, n["r3"], [["10.0.0.0", "0.255.255.255", 1]])
	equal(near(h, n["r3"]), [], "they are no neighbours")
	gives(h, n["a"], "10.0.3.10", "NO_ROUTE", "R1 has never heard of it")
	writes(h, n["a"], "10.0.3.10", "Reply from 10.0.1.1: Destination net unreachable.", "and says so")
	finds(h, "OSPF_AREA", "the area")
	var apart: Dictionary = device(h, n["r2"])["ospf"]["apart"][0]
	equal([apart["why"], apart["other"], apart["value"], apart["other_value"]], ["area", "R3", "0", "1"], "R2 can say who and why")
	ospf(h, n["r3"], EVERYTHING)
	gives(h, n["a"], "10.0.3.10", "OK", "with the same number everywhere")


# 4. Wrong in one place: the seconds are changed on one side only. The dead time follows the hello time when it has not been typed in itself.
func test_04_other_seconds() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], EVERYTHING, {"sides": {"1": side(0, 5)}} if r == "r3" else {})
	gives(h, n["b"], "10.0.1.10", "NO_ROUTE", "R3 has no neighbour")
	finds(h, "OSPF_TIMERS", "the seconds")
	equal(device(h, n["r3"])["ospf"]["apart"][0]["value"], "5 and 20", "four times the hello")
	ospf(h, n["r2"], EVERYTHING, {"sides": {"2": side(0, 5)}})
	gives(h, n["b"], "10.0.1.10", "OK", "the same on both sides")
	ospf(h, n["r2"], EVERYTHING, {"sides": {"2": side(0, 5, 40)}})
	gives(h, n["b"], "10.0.1.10", "NO_ROUTE", "the second number counts as well")


# 5. Wrong in one place: R3 does not run OSPF on the network behind it, so nobody hears of that one. Everything else works.
func test_05_a_network_left_out() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r1"], EVERYTHING)
	ospf(h, n["r2"], EVERYTHING)
	ospf(h, n["r3"], [["10.0.23.0", LINK]])
	equal(near(h, n["r3"]).size(), 1, "the neighbours are there")
	gives(h, n["a"], "10.0.23.2", "OK", "R3 itself is reached")
	var result: Dictionary = gives(h, n["a"], "10.0.3.10", "NO_ROUTE", "and what is behind it is not")
	check(str(result["check"]).contains("OSPF"), "it says where to look: " + str(result["check"]))
	gives(h, n["b"], "10.0.1.10", "NO_RETURN_ROUTE", "from there it arrives, and the answer has no way back")
	finds(h, "NO_ROUTE", "the network")
	ospf(h, n["r3"], [["10.0.23.0", LINK], ["10.0.3.1", HOST]])
	gives(h, n["a"], "10.0.3.10", "OK", "named by its one address, it is told of")


# 6. The way out is typed in on one router, and it tells the others. Without a cable to the internet it stops telling.
func test_06_the_way_out() -> void:
	var h: LabHost = lab()
	var cloud: String = put(h, "internet")
	var edge: String = put(h, "r8", "Edge")
	join(h, cloud + "/lan", edge + "/wan")
	does(h, SetInternetCommand.new(edge, "auto"))
	does(h, SetRouterLanCommand.new(edge, "10.0.0.1", M30))
	var r: String = put(h, "r40", "R1")
	face(h, r, 1, "10.0.0.2", M30)
	face(h, r, 2, "10.0.1.1")
	join(h, edge + "/lan1", r + "/port1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	join(h, a + "/eth0", r + "/port2")
	ospf(h, edge, EVERYTHING)
	ospf(h, r, EVERYTHING)
	gives(h, a, "10.0.0.1", "OK", "to the router at the edge")
	gives(h, a, "198.51.100.53", "NO_ROUTE", "and no further: nobody has told R1 of the rest")
	ospf(h, edge, EVERYTHING, {"default": "own"})
	equal(way(h, r, "0.0.0.0"), "10.0.0.1 cost 1", "now it has")
	equal(device(h, r)["ospf"]["ways"][-1]["code"], "O*E2", "as something from outside")
	gives(h, a, "198.51.100.53", "OK", "out on the internet and back")
	_same_after(h, "the way out")
	pull(h, edge + "/wan")
	equal(way(h, r, "0.0.0.0"), "", "without a way of its own it tells of none")
	ospf(h, edge, EVERYTHING, {"default": "always"})
	equal(way(h, r, "0.0.0.0"), "10.0.0.1 cost 1", "unless it is to say so whatever happens")


# 7. Quiet towards the computers: the network is still told of. Quiet towards a router: nothing gets through.
func test_07_quiet_sides() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r1"], EVERYTHING, {"passive": [1]})
	ospf(h, n["r2"], EVERYTHING)
	ospf(h, n["r3"], EVERYTHING, {"passive": [2]})
	gives(h, n["a"], "10.0.3.10", "OK", "both ends are quiet and known")
	finds(h, "ALL_WELL", "nothing is wrong with it")
	ospf(h, n["r3"], EVERYTHING, {"passive": [1, 2]})
	gives(h, n["a"], "10.0.3.10", "NO_ROUTE", "R3 says nothing to R2")
	finds(h, "OSPF_PASSIVE", "the wrong side is quiet")


# 8. Four routers on one switch: two of them are everybody's partner, and the other two only know that the other is there.
func test_08_four_on_a_switch() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var all: Array[String] = []
	for number: int in [1, 2, 3, 4]:
		var r: String = put(h, "r40", "R%d" % number)
		face(h, r, 1, "10.0.0.%d" % number)
		face(h, r, 2, "10.0.%d.1" % number)
		join(h, r + "/port1", "%s/%d" % [s, number])
		var a: String = at(h, "10.0.%d.10" % number, "10.0.%d.1" % number)
		join(h, a + "/eth0", r + "/port2")
		ospf(h, r, EVERYTHING, {"id": "%d.%d.%d.%d" % [number, number, number, number]})
		all.append(a)
	equal(near(h, device_called(h, "R1")), ["4.4.4.4 FULL/DR", "3.3.3.3 FULL/BDR", "2.2.2.2 2WAY/DROTHER"], "from the lowest")
	equal(near(h, device_called(h, "R4")), ["3.3.3.3 FULL/BDR", "2.2.2.2 FULL/DROTHER", "1.1.1.1 FULL/DROTHER"], "from the highest")
	gives(h, all[0], "10.0.2.10", "OK", "the two at the bottom reach each other all the same")
	equal(through(pinged(h, all[0], "10.0.2.10")), ["R1", "R2"], "and straight, not by way of R4")


func device_called(h: LabHost, called: String) -> String:
	for id: String in h.sheet().ids():
		if h.sheet().device_name(id) == called:
			return id
	return ""


# 9. Wrong in one place: two neighbours with the same router ID. And two that are not neighbours, where nobody can say what happens.
func test_09_the_same_name() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r1"], EVERYTHING, {"id": "1.1.1.1"})
	ospf(h, n["r2"], EVERYTHING, {"id": "2.2.2.2"})
	ospf(h, n["r3"], EVERYTHING, {"id": "2.2.2.2"})
	gives(h, n["a"], "10.0.3.10", "NO_ROUTE", "R2 and R3 are no neighbours")
	finds(h, "OSPF_ID", "side by side")
	ospf(h, n["r3"], EVERYTHING, {"id": "1.1.1.1"})
	gives(h, n["a"], "10.0.3.10", "NOT_KNOWN", "R1 and R3 are not side by side")
	writes(h, n["a"], "10.0.3.10", "", "so nothing is said of what the computer writes")
	gives(h, n["a"], "10.0.12.1", "OK", "what R1 stands on itself is not in doubt")
	gives(h, n["a"], "10.0.12.2", "NOT_KNOWN", "R2 is reached, and has only heard of the way back")
	finds(h, "OSPF_SAME_ID", "apart")


# 10. More than one area. Real routers manage it, and this sheet does not have the rules, so it says so instead of guessing.
func test_10_two_areas() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r1"], EVERYTHING)
	ospf(h, n["r2"], [["10.0.12.0", LINK], ["10.0.23.0", LINK, 1]])
	ospf(h, n["r3"], [["10.0.0.0", "0.255.255.255", 1]])
	var result: Dictionary = gives(h, n["a"], "10.0.3.10", "NOT_KNOWN", "two areas with R2 between them")
	check(str(result["plain"]).contains("0, 1"), "it says which: " + str(result["plain"]))
	finds(h, "OSPF_AREAS", "two areas")
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], [["10.0.0.0", "0.255.255.255", 7]])
	gives(h, n["a"], "10.0.3.10", "OK", "one area works whatever its number is")


# 11. A switch that routes and a router, as in a small school: two VLANs, a port of its own to the router, and OSPF between the two.
func test_11_with_a_switch_that_routes() -> void:
	var h: LabHost = lab()
	var core: String = put(h, "m24", "D1")
	var r: String = put(h, "r40", "R1")
	var hosts: Array[String] = []
	for vlan: int in [10, 20]:
		does(h, SetVlanCommand.new(core, vlan, "Net %d" % vlan))
		does(h, LabVlanIpCommand.new(core, vlan, {"ip": "192.168.%d.1" % vlan, "mask": M}))
		access(h, core, str(vlan / 10), vlan)
		hosts.append(at(h, "192.168.%d.10" % vlan, "192.168.%d.1" % vlan))
		join(h, hosts[-1] + "/eth0", "%s/%d" % [core, vlan / 10])
	does(h, LabVlanIpCommand.new(core, LabVlanIp.ALONE + 1 + 23, {"ip": "10.10.10.2", "mask": M}))
	face(h, r, 1, "10.10.10.1")
	face(h, r, 2, "10.20.20.1")
	join(h, core + "/24", r + "/port1")
	var far: String = at(h, "10.20.20.254", "10.20.20.1")
	join(h, far + "/eth0", r + "/port2")
	ospf(h, core, [["10.10.10.0", LAN], ["192.168.10.0", LAN], ["192.168.20.0", LAN]])
	ospf(h, r, EVERYTHING)
	equal(way(h, r, "192.168.20.0"), "10.10.10.2 cost 2", "R1 hears of the VLANs")
	for a: String in hosts:
		gives(h, a, "10.20.20.254", "OK", "out of a VLAN")
	gives(h, far, "192.168.20.10", "OK", "and in to one")
	pull(h, core + "/2")
	equal(way(h, r, "192.168.20.0"), "", "nobody is left in VLAN 20, so it is not told of any more")
	_same_after(h, "a switch that routes")
	does(h, LabVlanIpCommand.new(core, 10, {}))
	gives(h, far, "192.168.10.10", "NO_ROUTE", "without an address there is no network to tell of")


# 12. A route that is typed in goes before what is learned, unless it counts as more than 110: then it is a spare.
func test_12_typed_and_learned() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _triangle(h)
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], EVERYTHING)
	route(h, n["r1"], "10.0.2.0", "10.0.13.2")
	equal(through(pinged(h, n[1], "10.0.2.10")), ["R1", "R3", "R2"], "typed in, it counts as 1")
	equal(device(h, n["r1"])["routes"][0]["now"], "used", "and is used")
	does(h, SetRouteCommand.new(n["r1"], 1, "10.0.2.0", M, "10.0.13.2", 120))
	equal(through(pinged(h, n[1], "10.0.2.10")), ["R1", "R2"], "as 120 it waits")
	equal(device(h, n["r1"])["routes"][0]["now"], "waits", "and says so")
	ospf(h, n["r2"], [["10.0.12.0", LINK]])
	equal(device(h, n["r1"])["routes"][0]["now"], "used", "nobody tells of that network any more")
	equal(str(pinged(h, n[1], "10.0.2.10")["code"]), "NO_ROUTE", "the spare leads to R3, which is not told of it either")


## Two on the same cable with different masks reach each other, and are no neighbours.
func test_another_mask() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	face(h, n["r3"], 1, "10.0.23.2", "255.255.255.248")
	for r: String in ["r1", "r2", "r3"]:
		ospf(h, n[r], EVERYTHING)
	equal(near(h, n["r3"]), [], "no neighbours")
	finds(h, "OSPF_MASK", "the mask")


## The settings go with their network, are taken back by an undo, and can be switched off without a trace.
func test_settings_come_and_go() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r8")
	var two: int = net(h, r, "10.0.2.1", "lan2")
	ospf(h, r, EVERYTHING, {"passive": [two], "sides": {str(two): side(20, 5, 15)}, "default": "always", "id": "9.9.9.9", "process": 7})
	equal(device(h, r)["ospf"]["set"]["sides"], {str(two): side(20, 5, 15)}, "as typed")
	_same_after(h, "every setting")
	does(h, RemoveRouterNetCommand.new(r, two))
	equal([device(h, r)["ospf"]["set"]["passive"], device(h, r)["ospf"]["set"]["sides"]], [[], {}], "gone with the network")
	check(h.undo(), "taken back")
	equal(device(h, r)["ospf"]["set"]["passive"], [two], "and there again")
	does(h, LabOspfCommand.new(r, {}))
	equal([device(h, r)["ospf"]["on"], device(h, r)["ospf"]["set"]], [false, {}], "off")
	check(not JSON.stringify(h.sheet().to_save()).contains("ospf"), "and not in the file")


## Ticking one network, by the list the router goes by: the others stay as they were.
func test_ticking_a_network() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _row(h)
	ospf(h, n["r2"], EVERYTHING)
	var sheet: LabSim = h.sheet()
	var r2: NetworkSim.SimDevice = sheet.dev(n["r2"])
	var out: Array = LabOspf.choose(r2, sheet.ospf[n["r2"]]["networks"], r2.nets[0], -1)
	equal([LabOspf.area_in(out, r2.nets[0].ip), LabOspf.area_in(out, r2.nets[1].ip)], [-1, 0], "one out, the other stays")
	out = LabOspf.choose(r2, out, r2.nets[0], 5)
	equal([LabOspf.area_in(out, r2.nets[0].ip), LabOspf.area_in(out, r2.nets[1].ip)], [5, 0], "and in again, in another area")


func test_what_is_refused() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r40")
	var small: String = put(h, "r5")
	says_no(h, LabOspfCommand.new(small, _told(EVERYTHING)), "LAB_NO_OSPF", "an R5")
	says_no(h, LabOspfCommand.new("d99", _told([])), "LAB_NO_OSPF", "nothing at all")
	for wrong: Array in [[{"process": 65536}, "LAB_OSPF_PROCESS"], [{"id": "1.1.1"}, "LAB_OSPF_ID"], [{"id": "0.0.0.0"}, "LAB_OSPF_ID"], [{"default": "maybe"}, "LAB_NOTHING"],
			[{"passive": [9]}, "UNKNOWN_NET"], [{"sides": {"1": side(70000)}}, "LAB_OSPF_COST"], [{"sides": {"1": side(0, -1)}}, "LAB_OSPF_SECONDS"], [{"sides": {"9": side()}}, "UNKNOWN_NET"]]:
		says_no(h, LabOspfCommand.new(r, _told(EVERYTHING, wrong[0])), wrong[1], str(wrong[0]))
	for wrong: Array in [[[["10.0.0", LAN]], "LAB_OSPF_NETWORK"], [[["10.0.0.0", "255.255.255.0"]], "LAB_OSPF_WILD_MASK"], [[["10.0.0.0", "0.0.7.0"]], "LAB_OSPF_WILD"], [[["10.0.0.0", LAN, -1]], "LAB_OSPF_AREA"],
			[[["10.0.0.0", LAN, 4294967296]], "LAB_OSPF_AREA"], [[["10.0.0.0", LAN], ["10.0.0.0", LAN, 1]], "LAB_OSPF_TWICE"]]:
		says_no(h, LabOspfCommand.new(r, _told(wrong[0])), wrong[1], str(wrong[0]))
	does(h, LabOspfCommand.new(r, _told([["10.0.0.0", LAN, 4294967295]])))
	equal(device(h, r)["ospf"]["set"]["networks"][0]["area"], 4294967295, "the highest area there is")
