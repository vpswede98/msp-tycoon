extends "res://tests/case_office.gd"
## The new office does not get in to the server. Whatever stands in the way first, Jocke says what it is and where, and once it is
## mended he says the next one. A setting has to be found first, with a try from the desk. What he can see in the garage he says at once.

const STEP := "office_server_stopped"
const WAN := "203.0.113.58"


## The office is online, and the way in has been made.
func _way_open() -> GameHost:
	var h: GameHost = wired("foretag")
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	ping(h, "o_pc", "stadsnat.example")
	does(h, GoCommand.new("garage"))
	allow(h, 443, _server(h), {"from": "203.0.113.72"})
	equal(firm(h)["office"]["open_to"], "us", "it is open")
	return h


func _server(h: GameHost) -> String:
	return str(device(h, "server")["ports"]["eth0"]["ip"])


func _rule_id(h: GameHost) -> int:
	return int(device(h, "router5")["rules"][-1]["id"])


func _change(h: GameHost, port: int, to: String, more: Dictionary = {}) -> void:
	does(h, RemoveRuleCommand.new("router5", _rule_id(h)))
	allow(h, port, to, more)


func _line(h: GameHost, key: String) -> String:
	var line: String = SiteLines.step(h.get_state(), {}, STEP, key)
	check(line != "" and not line.contains("{") and not line.contains(".."), "%s: %s" % [key, line])
	return line


func _is_named(h: GameHost, id: String, words: Array) -> void:
	var way: Dictionary = firm(h)["office"]["way"]
	equal(way.get("id", ""), id, "what is wrong")
	for at: String in ["garage", "office"]:
		if place_of(h) != at:
			does(h, GoCommand.new(at))
		var now: String = GuideSites._server_step(h.get_state(), at == "office")
		equal(now, STEP, "%s, %s" % [id, at])
		if not OfficeWay.is_seen(way):
			if at == "garage":
				continue
			var code: String = str(connects(h, "o_pc", WAN, 443)["code"])
			check(code != "OK", "it fails")
		for key: String in ["say", "ask", "where"]:
			var line: String = _line(h, key)
			for word: String in words:
				if key != "ask":
					check(line.contains(word), "%s at %s, %s has %s: %s" % [id, at, key, word, line])
			check(not line.contains("Press Why") and not line.contains("press Why"), "he knows: " + line)
			if OfficeWay.is_seen(way):
				check(not line.contains("rule") or id == "server_address", "it is not the rule: " + line)
	does(h, GoCommand.new("garage"))


func test_what_is_in_the_rule() -> void:
	var h: GameHost = _way_open()
	var server: String = _server(h)
	for one: Array in [
		["rule_from", 443, server, {"from": "203.0.113.99"}, ["203.0.113.99", "203.0.113.72"]],
		["rule_to", 443, "192.168.1.240", {"from": "203.0.113.72"}, ["192.168.1.240"]],
		["rule_proto", 443, server, {"from": "203.0.113.72", "proto": "udp"}, ["TCP"]],
		["rule_port", 444, server, {"from": "203.0.113.72"}, ["444", "443"]],
	]:
		h = _way_open()  # what he has found out about one of them is not known about the next
		_change(h, one[1], one[2], one[3])
		does(h, GoCommand.new("office"))
		check(_line(h, "say").contains("press Why"), "not tried yet, so he asks for a try")
		_is_named(h, one[0], one[4])
	_change(h, 443, server, {"from": "203.0.113.72"})
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["way"]], ["us", {}], "put right")


## The rule is right, and one above it takes what it is for. He names both, and what he says to do is enough.
func test_one_rule_hides_another() -> void:
	for above: Array in [[{"action": "block", "to_ip": ""}, "203.0.113.72", "rule_above"], [{"to_ip": "192.168.1.240"}, "203.0.113.72", "rule_above"],
			[{"to_ip": "192.168.1.240"}, "any", "rule_above_all"], [{"action": "block", "to_ip": "", "port": 0, "proto": "any"}, "any", "rule_above"]]:
		var h: GameHost = _way_open()
		var server: String = _server(h)
		does(h, RemoveRuleCommand.new("router5", _rule_id(h)))
		allow(h, 443, "", above[0])
		var first: int = (device(h, "router5")["rules"] as Array).size()
		allow(h, 443, server, {"from": above[1]})
		equal(firm(h)["office"]["open_to"], "", "it does not get in")
		_is_named(h, above[2], ["ule %d " % first, "rule %d" % (first + 1), "move"] + (["203.0.113.72"] if above[2] == "rule_above_all" else []))
		if above[2] == "rule_above_all":
			var other: int = first
			does(h, RemoveRuleCommand.new("router5", _rule_id(h)))
			allow(h, 443, server, {"from": "203.0.113.72"})
			equal([firm(h)["office"]["way"]["id"], firm(h)["office"]["way"]["above"]], ["rule_above", str(other)], "half done, and he says the other half")
		does(h, GoCommand.new("office"))
		if str(connects(h, "o_pc", WAN, 443)["code"]) != "OK" and above[2] == "rule_above":
			equal(Guide.targets(h.get_state())["kind"], "map", "a rule is not moved over the phone")
			check(_line(h, "say").contains("Drive to the garage") and not _line(h, "where").contains("Call"), _line(h, "where"))
		does(h, GoCommand.new("garage"))
		does(h, MoveRuleCommand.new("router5", _rule_id(h), -1))
		check(str(firm(h)["office"]["open_to"]) != "", "above it, and it works")


## For the second address: wrong while the router has none, and one more way in when it has.
func test_a_rule_for_the_second_address() -> void:
	var h: GameHost = _way_open()
	var server: String = _server(h)
	var second: String = str(device(h, "router5")["wan"]["extra_ip"])
	if second == "":
		second = str(does(h, OrderExtraAddressCommand.new())["ip"])
		does(h, SetExtraAddressCommand.new("router5", second))
	_change(h, 443, server, {"from": "203.0.113.72", "outside": 2})
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["door"]["address"], firm(h)["office"]["way"]], ["us", second, {}], "any way in is a way in")
	(h._sim._devices["router5"] as NetworkSim.SimDevice).extra_ip = -1
	h._sim._settle()
	_is_named(h, "rule_outside", ["second address"])
	check(_line(h, "ask").contains(WAN), "and for which it should be")
	_change(h, 443, server, {"from": "203.0.113.72"})
	equal(firm(h)["office"]["open_to"], "us", "for the first, and it works")


## A rule for something else on the server is left alone, and one that is right is never blamed for what another one says.
func test_the_rule_that_is_meant() -> void:
	var h: GameHost = _way_open()
	var server: String = _server(h)
	does(h, RemoveRuleCommand.new("router5", _rule_id(h)))
	allow(h, 22, server)
	equal(firm(h)["office"]["way"]["id"], "rule_none", "SSH for everybody is not the way in to the page")
	allow(h, 443, server, {"proto": "udp"})
	allow(h, 443, server)
	equal(firm(h)["office"]["open_to"], "everybody", "the last one lets it in")
	does(h, SetPowerCommand.new(false))
	_is_named(h, "server_off", ["switched off"])


func test_no_rule() -> void:
	var h: GameHost = _way_open()
	does(h, RemoveRuleCommand.new("router5", _rule_id(h)))
	equal(firm(h)["office"]["way"]["id"], "rule_none", "it is gone")
	for at: String in ["office", "garage"]:
		if place_of(h) != at:
			does(h, GoCommand.new(at))
		var now: String = GuideSites._server_step(h.get_state(), at == "office")
		equal(now, "office_server" if at == "office" else "office_server_here", "a rule is what is missing")
		check(SiteLines.step(h.get_state(), {}, now, "where").contains("rule"), "and he says so")


## The cables between the router and the server, each at both of its ends, and the line.
func test_cables() -> void:
	var ends: Dictionary = {}
	for port: String in ["server/eth0", "router5/wan"]:
		ends[port] = str(device(_way_open(), port.get_slice("/", 0))["ports"][port.get_slice("/", 1)]["peer"])
	for port: String in ends:
		for end: String in [port, ends[port]]:
			var h: GameHost = _way_open()
			does(h, DisconnectCableCommand.new(cable_in(h, end)))
			if port == "server/eth0":
				_is_named(h, "server_cable", ["plugged into the server", "garage"])
			else:
				_is_named(h, "line_cable", ["INTERNET", "fibre box"])
			does(h, ConnectCableCommand.new(port, ends[port]))
			equal(firm(h)["office"]["open_to"], "us", "back in, and it works: " + end)


## The server is on the switch, and the switch leads nowhere: first every cable to the router is out, and then only the one for the server's network.
func test_the_switch() -> void:
	var h: GameHost = _way_open()
	var peers: Dictionary = {}
	for port_name: String in device(h, "router5")["ports"]:
		var other: String = str(device(h, "router5")["ports"][port_name]["peer"])
		if port_name != "wan" and other != "":
			peers["router5/" + port_name] = other
	check(not peers.is_empty(), "something goes to the router")
	for at_router: bool in [true, false]:
		for port: String in peers:
			does(h, DisconnectCableCommand.new(cable_in(h, port if at_router else peers[port])))
		_is_named(h, "server_apart", ["goes to", "router"])
		for port: String in peers:
			does(h, ConnectCableCommand.new(port, peers[port]))
		equal(firm(h)["office"]["open_to"], "us", "back in")
	if peers.size() == 1:
		return
	for port: String in peers:
		does(h, DisconnectCableCommand.new(cable_in(h, port)))
		if str(firm(h)["office"]["open_to"]) == "":
			_is_named(h, "server_net", ["LAN", "router"])
		does(h, ConnectCableCommand.new(port, peers[port]))


## What the card says with this cable in the hand.
func _in_hand(h: GameHost, held: String) -> String:
	var files: Array = ["friend", "isp", "letters"].map(func(name: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary)
	return FriendLines.new(h.get_state(), files[0], files[1], files[2], {}).in_hand(held)


## Every cable that the way to the server needs is taken out, one at a time. Whichever end is in the hand, the card says where it goes, and never
## that nothing needs it. Put where the card says, it works again.
func test_the_missing_cable_in_the_hand() -> void:
	var h: GameHost = _way_open()
	equal(Guide.missing_links(h.get_state()), [], "nothing is missing")
	var ends: Dictionary = {}
	for port: String in ["router5/wan", "server/eth0"]:
		ends[port] = str(device(h, port.get_slice("/", 0))["ports"][port.get_slice("/", 1)]["peer"])
	for port_name: String in device(h, "router5")["ports"]:
		var other: String = str(device(h, "router5")["ports"][port_name]["peer"])
		if port_name != "wan" and other.begins_with("switch/"):
			ends["router5/" + port_name] = other
	for port: String in ends:
		does(h, DisconnectCableCommand.new(cable_in(h, port)))
		if Guide.missing_links(h.get_state()).is_empty():
			check(str(firm(h)["office"]["open_to"]) == "us", "the server does not need this one: " + port)
			does(h, ConnectCableCommand.new(port, ends[port]))
			continue
		for held: String in [port, ends[port]]:
			var goes: Dictionary = Guide.held_target(h.get_state(), held)
			check(not goes.is_empty() and not (goes["to"] as Array).is_empty(), "%s has somewhere to go" % held)
			var said: String = _in_hand(h, held)
			check(said.contains("Click ") and not said.contains("Nothing needs it"), "%s: %s" % [held, said])
			does(h, ConnectCableCommand.new(held, str(goes["to"][0])))
			equal(firm(h)["office"]["open_to"], "us", "%s in %s, and it works" % [held, goes["to"][0]])
			does(h, DisconnectCableCommand.new(cable_in(h, held)))
		# "This step needs a different one" is only true when the step is about a cable.
		var asked: Dictionary = Guide.targets(h.get_state())
		var is_cable_step: bool = str(asked["kind"]) == "cable" and not (asked["to"] as Array).is_empty()
		check(_in_hand(h, "pc2/eth0").contains("This step needs a different one." if is_cable_step else "Another cable is missing, but not this one."), "one that does not help: " + _in_hand(h, "pc2/eth0"))
		does(h, ConnectCableCommand.new(port, ends[port]))
	equal(firm(h)["office"]["open_to"], "us", "all of it is back")


func test_the_server_itself() -> void:
	var h: GameHost = _way_open()
	does(h, SetPowerCommand.new(false))
	_is_named(h, "server_off", ["switched off"])
	does(h, SetPowerCommand.new(true))
	equal(firm(h)["office"]["open_to"], "us", "on again")
	var server: String = _server(h)
	(h._sim._devices["server"].ports["eth0"] as NetworkSim.SimPort).ip = -1
	h._sim._settle()
	equal(firm(h)["office"]["way"]["id"], "server_address", "it has none")
	_is_named(h, "server_address", ["no address"])
	(h._sim._devices["server"].ports["eth0"] as NetworkSim.SimPort).ip = Ip.parse(server)
	h._sim._settle()
	equal(firm(h)["office"]["open_to"], "us", "it has one")


func test_the_line() -> void:
	var h: GameHost = _way_open()
	does(h, SetInternetCommand.new("router5", "fixed", "203.0.113.222", "255.255.255.0", "203.0.113.1"))
	_is_named(h, "line_wrong", ["203.0.113.222", WAN, "garage"])
	does(h, SetInternetCommand.new("router5", "fixed", WAN, "255.255.255.0", "203.0.113.1"))
	equal(firm(h)["office"]["open_to"], "us", "put right")
	var router: NetworkSim.SimDevice = h._sim._devices["router5"]
	router.wan_mode = "none"
	(router.ports["wan"] as NetworkSim.SimPort).ip = -1
	h._sim._settle()
	_is_named(h, "line_address", ["no address from the ISP"])


## Everything at once: he takes them in the order they stand on the way, and never names one that is mended.
func test_one_after_another() -> void:
	var h: GameHost = _way_open()
	var wan: String = str(device(h, "router5")["ports"]["wan"]["peer"])
	var lan: String = str(device(h, "server")["ports"]["eth0"]["peer"])
	var server: String = _server(h)
	_change(h, 443, server, {"from": "203.0.113.99"})
	does(h, DisconnectCableCommand.new(cable_in(h, "server/eth0")))
	does(h, DisconnectCableCommand.new(cable_in(h, "router5/wan")))
	does(h, SetPowerCommand.new(false))
	equal(firm(h)["office"]["way"]["id"], "line_cable", "first the line")
	does(h, ConnectCableCommand.new("router5/wan", wan))
	equal(firm(h)["office"]["way"]["id"], "rule_from", "then the rule")
	_change(h, 443, server, {"from": "203.0.113.72"})
	equal(firm(h)["office"]["way"]["id"], "server_cable", "then its cable")
	does(h, ConnectCableCommand.new("server/eth0", lan))
	equal(firm(h)["office"]["way"]["id"], "server_off", "then the button")
	does(h, SetPowerCommand.new(true))
	equal(firm(h)["office"]["open_to"], "us", "and then it opens")


## The right rule is there, and another one still lets in anyone: it is a stranger who shows that, and not our own try.
func test_an_open_one_beside_the_right_one() -> void:
	var h: GameHost = _way_open()
	var count: int = (device(h, "router5")["rules"] as Array).size()
	var id: int = allow(h, 443, _server(h))
	equal(firm(h)["office"]["open_to"], "everybody", "a stranger gets in")
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["open_no"], firm(h)["office"]["own_no"]], ["everybody", count + 1, count], "the last one lets in anyone")
	h._sim.firm.office.reached = true
	var due: Array[String] = SiteLines.remarks(h.get_state())
	check(due.has("office_open_still") and not due.has("office_open_us"), "he says so: %s" % [due])
	var line: String = SiteLines.remark(h.get_state(), {}, "office_open_still")
	check(line.contains("Rule %d still" % (count + 1)) and line.contains("Rule %d is enough" % count) and not line.contains("{"), line)
	does(h, MoveRuleCommand.new("router5", id, -1))
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["open_no"], firm(h)["office"]["own_no"]], ["everybody", count, count + 1], "above it as well")
	does(h, RemoveRuleCommand.new("router5", id))
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["open_no"]], ["us", 0], "and then only we get in")
	check(SiteLines.remarks(h.get_state()).has("office_open_us"), "and that is said")


## A Block between the two keeps the others out, and then nothing is wrong.
func test_a_block_between_them() -> void:
	var h: GameHost = _way_open()
	does(h, AddRuleCommand.new("router5", {"action": "block", "from": "any", "outside": 1, "proto": "tcp", "port": 443}))
	allow(h, 443, _server(h))
	equal([firm(h)["office"]["open_to"], firm(h)["office"]["open_no"]], ["us", 0], "nobody else gets there")
