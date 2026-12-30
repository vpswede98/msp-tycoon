extends "res://tests/case_care.gd"
## The X-ray computer shut in: every way in 6.4 of the plan, from each way the clinic can be since the spring, and what only looks right.

const MASK := "255.255.255.0"
const PICTURES: Array = [{"proto": "tcp", "port": 104}]
## P: the W4 first and the clinic's router behind it, as in the save. Q: the attic's R5 first. R: an R8, with the W4 as an antenna. S: an R8 and an S24V.
## T: something of their own, an R8 first and the W4 behind it as a router.
const LAYOUTS: PackedStringArray = ["P", "Q", "R", "S", "T"]

static var _laid: Dictionary = {}


## The fourth evening at the clinic, laid out in one of the five ways, with no rule from outside left.
func laid(which: String) -> GameHost:
	if not _laid.has(which):
		var h: GameHost = at(4)
		drive_to_clinic(h)
		for id: String in ["k_air", "k_router"]:
			for one: Dictionary in device(h, id)["rules"] as Array:
				does(h, RemoveRuleCommand.new(id, int(one["id"])))
		if which != "P":
			for end: String in ["k_fibre/lan", "k_router/wan", "k_air/wan", "k_air/lan2"]:
				unplug(h, end)
			if which == "Q":
				_q(h)
			else:
				_r8_first(h, which)
		_laid[which] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_laid[which])), which + " loads")
	needs_work(out, which + " to begin with")
	return out


func _q(h: GameHost) -> void:
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	does(h, SetRouterLanCommand.new("k_r5", "192.168.5.1", MASK))
	does(h, SetDhcpCommand.new("k_r5", true, "192.168.5.100", "192.168.5.150"))
	plug(h, [["k_fibre/lan", "k_r5/wan"], ["k_r5/lan1", "k_router/wan"], ["k_r5/lan2", "k_panel/c4"], ["k_panel/r4", "k_air/wan"]])
	does(h, SetInternetCommand.new("k_r5", "fixed", "203.0.113.71", MASK, "203.0.113.1"))
	for id: String in ["k_router", "k_air"]:
		does(h, SetInternetCommand.new(id, "auto"))


func _r8_first(h: GameHost, which: String) -> void:
	r8(h)
	does(h, SetInternetCommand.new("k_router", "fixed", "203.0.113.71", MASK, "203.0.113.1"))
	var tag: int = 0
	if which == "S":
		does(h, SwapDeviceCommand.new(h._sim.firm.bring("s24v", "clinic")))
		tag = 30
		does(h, SetVlanCommand.new("k_switch", 30, "Waiting room"))
		does(h, SetPortVlanCommand.new("k_switch", "20", "access", 30))
		does(h, SetPortVlanCommand.new("k_switch", "1", "trunk", 1, [30]))
	plug(h, [["k_fibre/lan", "k_router/wan"], ["k_switch/20" if which == "S" else "k_router/lan2", "k_panel/c4"], ["k_panel/r4", "k_air/wan" if which == "T" else "k_air/lan1"]])
	if which == "T":
		does(h, SetInternetCommand.new("k_air", "auto"))
	else:
		does(h, SetDhcpCommand.new("k_air", false))
	var guests: int = network(h, "Waiting room", "lan1" if which == "S" else "lan2", "192.168.2", tag, true)
	for pair: Array in [[1, guests], [guests, 1]]:
		does(h, SetReachCommand.new("k_router", pair[0], pair[1], false))


func r8(h: GameHost) -> void:
	does(h, SwapDeviceCommand.new(h._sim.firm.bring("r8", "clinic")))


func plug(h: GameHost, pairs: Array) -> void:
	for pair: Array in pairs:
		does(h, ConnectCableCommand.new(pair[0], pair[1]))


func network(h: GameHost, called: String, port: String, start: String, tag: int = 0, lends: bool = false) -> int:
	var wanted: Dictionary = {"name": called, "port": port, "tag": tag, "ip": start + ".1", "mask": MASK, "dhcp": {"on": lends, "first": start + ".100" if lends else "", "last": start + ".150" if lends else ""}}
	return int(does(h, SetRouterNetCommand.new("k_router", 0, wanted)).get("net_id", 0))


func needs_work(h: GameHost, label: String) -> void:
	for need: Dictionary in firm(h)["clinic"]["needs"]:
		check(bool(need["ok"]), "%s: %s has stopped: %s" % [label, need["id"], need["text"]])


func shut(h: GameHost, label: String) -> void:
	check(bool(c(h)["alone"]), "%s: it is shut in: %s %s %s" % [label, str(c(h)["pictures_ok"]), str(c(h)["gets_at"]), str(c(h)["street"])])
	needs_work(h, label)


func who(h: GameHost) -> Dictionary:
	var out: Dictionary = {}
	for one: Dictionary in c(h)["gets_at"]:
		check(one["text"] != "" and not str(one["text"]).contains("{"), "a whole sentence: " + str(one["text"]))
		out[one["from"]] = (out.get(one["from"], []) as Array) + [one["ask"] if one["proto"] != "udp" else "udp " + one["ask"]]
	return out


## Its cable into the router, or its port on the switch in a VLAN, and a network of its own there. Returns the network's number.
func its_own(h: GameHost, vlan: bool = false) -> int:
	var own: int = network(h, "X-ray", "lan1" if vlan else "lan3", "192.168.30", 40 if vlan else 0)
	if vlan:
		var one: Dictionary = device(h, "k_switch")["ports"]["1"]
		does(h, SetVlanCommand.new("k_switch", 40, "X-ray"))
		does(h, SetPortVlanCommand.new("k_switch", "1", "trunk", 1, (one["allowed"] as Array) + [40]))
		does(h, SetPortVlanCommand.new("k_switch", "5", "access", 40))
	else:
		unplug(h, "k_panel/c2")
		plug(h, [["k_panel/c2", "k_router/lan3"]])
	pc(h, "k_xray", "192.168.30.20", MASK, "192.168.30.1")
	does(h, SetPictureAddressCommand.new("192.168.30.20"))
	return own


## Only the pictures, and only from the clinic's own network.
func only_pictures(h: GameHost, own: int) -> void:
	for net: Dictionary in device(h, "k_router")["nets"]:
		if int(net["id"]) != own:
			does(h, SetReachCommand.new("k_router", int(net["id"]), own, false))
	does(h, SetReachPortsCommand.new("k_router", 1, own, PICTURES))


# ---------------------------------------------------------------------------
# The ways that count

func test_an_r8_and_a_port_of_its_own() -> void:
	for which: String in LAYOUTS:
		var h: GameHost = laid(which)
		if which in ["P", "Q"]:
			r8(h)
		var own: int = its_own(h)
		check(not bool(c(h)["alone"]), which + ": a network of its own is not enough")
		check(bool(c(h)["pictures_work"]), which + ": the pictures come")
		only_pictures(h, own)
		shut(h, which + ", a port of its own")
		reloaded(h)


func test_a_vlan() -> void:
	for which: String in LAYOUTS:
		var h: GameHost = laid(which)
		if which in ["P", "Q"]:
			r8(h)
		if which != "S":
			does(h, SwapDeviceCommand.new(h._sim.firm.bring("s24v", "clinic")))
		only_pictures(h, its_own(h, true))
		shut(h, which + ", a VLAN")
		# The port on the switch that nobody thinks of.
		does(h, SetPortVlanCommand.new("k_switch", "4", "access", 40))
		check(who(h).keys().has("k_treat"), which + ": the treatment room in the same VLAN shares its wires")


func test_an_r5_as_a_wall() -> void:
	for which: String in ["P", "R", "S", "T"]:
		var h: GameHost = laid(which)
		does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
		wall(h)
		shut(h, which + ", an R5 in front of it")
		equal(who(h), {}, which + ": nobody gets there")


## A rule may be for the treatment room alone, which is what Jocke says.
func test_the_wall_for_one_only() -> void:
	var h: GameHost = laid("P")
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	wall(h)
	does(h, ChangeRuleCommand.new("k_r5", int(device(h, "k_r5")["rules"][0]["id"]), rule(104, "192.168.77.20", {"from": address(h, "k_treat")})))
	shut(h, "for one only")
	equal(h._sim.connect_port("k_rec", Ip.parse("192.168.1.21"), 104)["code"], "BLOCKED_BY_FIREWALL", "the reception gets no pictures")
	# Another port outside that leads to the same one inside is as good.
	does(h, ChangeRuleCommand.new("k_r5", int(device(h, "k_r5")["rules"][0]["id"]), rule(104, "192.168.77.20", {"to_port": 5900})))
	equal([who(h), c(h)["pictures_work"]], [{"k_rec": ["104"], "k_card": ["104"], "k_treat": ["104"]}, false], "the port for pictures that leads to its screen")


func test_the_w4_as_a_wall() -> void:
	var h: GameHost = laid("R")
	for end: String in ["k_air/lan1", "k_panel/c2", "k_panel/r2"]:
		unplug(h, end)
	plug(h, [["k_switch/5", "k_air/wan"], ["k_air/lan1", "k_xray/eth0"]])
	does(h, SetInternetCommand.new("k_air", "fixed", "192.168.1.21", MASK, "192.168.1.1"))
	pc(h, "k_xray", "192.168.0.20", MASK, "192.168.0.1")
	does(h, AddRuleCommand.new("k_air", rule(104, "192.168.0.20")))
	does(h, SetPictureAddressCommand.new("192.168.1.21"))
	equal([who(h).keys(), c(h)["pictures_work"]], [["k_guest"], true], "whoever is on its wireless side is inside with it")
	does(h, SetDhcpCommand.new("k_air", false))
	equal(who(h), {"k_guest": ["ping"]}, "without an address too: it is the same wire")
	# Nothing the player can do moves the wireless out of the box: it has no cable to pull, and the clinic has no other wireless.
	for end: String in ["k_guest/wlan", "k_air/air"]:
		check(not bool(unplug(h, end)["ok"]), end + " has no cable")
	equal(Guide.step(h.get_state()), "alone_too_little", "he sees it")
	var said: Dictionary = GuideCare.texts(h.get_state(), "alone_too_little")
	check(str(said["say"]).contains("same network as the wireless") and str(said["where"]).contains("another router"), "and says why: " + str(said["say"]))


## The same thing from the other side: it stays where it is, and everybody else moves.
func test_everybody_else_moved() -> void:
	for which: String in ["R", "T"]:
		var h: GameHost = laid(which)
		var others: int = network(h, "Everybody", "lan3", "192.168.50", 0, true)
		for end: String in ["k_router/lan1", "k_panel/c2"]:
			unplug(h, end)
		plug(h, [["k_router/lan3", "k_switch/1"], ["k_router/lan1", "k_panel/c2"]])
		pc(h, "k_xray", "192.168.1.20", MASK, "192.168.1.1")
		check(bool(c(h)["pictures_work"]) and not bool(c(h)["alone"]), which + ": not yet")
		for net: Dictionary in device(h, "k_router")["nets"]:
			if int(net["id"]) != 1:
				does(h, SetReachCommand.new("k_router", int(net["id"]), 1, false))
		does(h, SetReachPortsCommand.new("k_router", others, 1, PICTURES))
		shut(h, which + ", the others moved")
		equal(c(h)["pictures"], "192.168.1.20", which + ": nobody had to type anything in the picture program")


# ---------------------------------------------------------------------------
# What only looks right

func test_too_much_and_too_little() -> void:
	var h: GameHost = laid("R")
	var own: int = its_own(h)
	equal(who(h).keys(), ["k_rec", "k_card", "k_treat", "k_guest"], "a new network is open to all the others, the waiting room too")
	does(h, SetReachCommand.new("k_router", 1, own, false))
	equal([who(h), c(h)["pictures_work"], c(h)["pictures_ok"]["code"]], [{"k_guest": ["ping", "5900", "445"]}, false, "BLOCKED_BETWEEN_NETWORKS"], "the obvious one: the pictures are stopped too, and the waiting room is forgotten")
	does(h, SetReachPortsCommand.new("k_router", 1, own, PICTURES + [{"proto": "tcp", "port": 5900}, {"proto": "udp", "port": 700}]))
	var found: Dictionary = who(h)
	equal(found["k_rec"], ["5900", "udp 700"], "what else is on the list")
	check((c(h)["gets_at"] as Array).any(func(one: Dictionary) -> bool: return one["code"] == "LET_IN_ON_PORTS" and str(one["text"]).contains("5900") and one["through"] == "k_router"), "and the box that lets it through")
	does(h, SetReachPortsCommand.new("k_router", 1, own, [{"proto": "udp", "port": 104}]))
	equal([who(h).get("k_treat"), c(h)["pictures_work"]], [["udp 104"], false], "the pictures are TCP")


## With no way back it looks closed, and it is not.
func test_no_answer_is_not_shut_in() -> void:
	var h: GameHost = laid("R")
	its_own(h)
	pc(h, "k_xray", "192.168.30.20", MASK, "")
	var line: Dictionary = (c(h)["gets_at"] as Array).filter(func(one: Dictionary) -> bool: return one["from"] == "k_rec")[0]
	equal([line["answers"], line["code"], bool(c(h)["pictures_work"])], [false, "ARRIVES_WITHOUT_ANSWER", false], "it arrives")


func test_the_treatment_room_with_it() -> void:
	var h: GameHost = laid("R")
	var own: int = its_own(h)
	only_pictures(h, own)
	unplug(h, "k_router/lan3")
	plug(h, [["k_router/lan3", "k_panel/c2"]])
	shut(h, "as it was")
	# Its cable goes to the X-ray computer's network as well, on the port that is left.
	unplug(h, "k_panel/c1")
	does(h, RemoveRouterNetCommand.new("k_router", own))
	var both: int = network(h, "X-ray", "lan4", "192.168.30")
	unplug(h, "k_panel/c2")
	plug(h, [["k_router/lan4", "k_panel/c2"], ["k_router/lan3", "k_panel/c1"]])
	does(h, SetReachCommand.new("k_router", 1, both, true))
	equal(who(h).keys().has("k_treat"), true, "let in to everything")


func test_the_cable_pulled() -> void:
	for which: String in LAYOUTS:
		var h: GameHost = laid(which)
		unplug(h, "k_xray/eth0")
		equal([who(h), c(h)["street"], c(h)["pictures_work"], c(h)["alone"]], [{}, [], false, false], which + ": nothing gets there, and no pictures come")


func test_the_same_numbers_on_both_sides() -> void:
	var h: GameHost = laid("P")
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	var socket: String = h._sim.peer_of("k_xray/eth0")
	unplug(h, "k_xray/eth0")
	plug(h, [[socket, "k_r5/wan"], ["k_r5/lan1", "k_xray/eth0"]])
	does(h, SetRouterLanCommand.new("k_r5", "192.168.5.1", MASK))
	does(h, SetInternetCommand.new("k_r5", "fixed", "192.168.1.21", MASK, "192.168.1.1"))
	var reply: Dictionary = h.submit(SetRouterLanCommand.new("k_r5", "192.168.1.1", MASK))
	check(not bool(reply["ok"]) and str(reply["text"]).length() > 20, "refused, with a reason: " + str(reply))


## Each door that is asked about is closed one by one, and a rule for all the rest stands under them.
func test_a_rule_for_everything_under_some_that_say_no() -> void:
	var h: GameHost = laid("P")
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	wall(h)
	for port: int in [445, 5900]:
		does(h, AddRuleCommand.new("k_r5", rule(port, "", {"action": "block"})))
	does(h, AddRuleCommand.new("k_r5", rule(0, "192.168.77.20")))
	equal([who(h).get("k_rec"), c(h)["alone"]], [["1024"], false], "a port that nobody has spoken of")
	does(h, RemoveRuleCommand.new("k_r5", int(device(h, "k_r5")["rules"][-1]["id"])))
	does(h, AddRuleCommand.new("k_r5", rule(500, "192.168.77.20", {"proto": "udp"})))
	equal(who(h).get("k_rec"), ["udp 500"], "and one that is not TCP")


func test_from_the_street() -> void:
	var h: GameHost = laid("R")
	only_pictures(h, its_own(h))
	var no: int = int(does(h, AddRuleCommand.new("k_router", rule(104, "192.168.30.20", {"from": "192.0.2.150"})))["rule_id"])
	equal([who(h), (c(h)["street"] as Array).map(func(one: Dictionary) -> Array: return [one["from"], one["ask"]]), c(h)["alone"]], [{}, [["net:corvane", "104"]], false], "not even the pictures, and not even Corvane")
	does(h, RemoveRuleCommand.new("k_router", no))
	shut(h, "without it")


## Nobody has asked for the way out to be shut. It is only told.
func test_what_it_may_start_by_itself() -> void:
	var h: GameHost = laid("R")
	var own: int = its_own(h)
	only_pictures(h, own)
	equal([c(h)["starts"], c(h)["alone"]], [["k_rec", "k_card", "k_treat", "k_guest", "internet"], true], "it can start whatever it likes")
	does(h, SetReachPortsCommand.new("k_router", own, 1, [{"proto": "tcp", "port": 445}]))
	check((c(h)["starts"] as Array).has("k_rec"), "one port is something")
	does(h, SetReachCommand.new("k_router", own, 1, false))
	does(h, SetReachCommand.new("k_router", own, 2, false))
	equal(c(h)["starts"], ["internet"], "nobody in there")
	shut(h, "and the answers still come")
	pc(h, "k_xray", "192.168.30.20", MASK, "192.168.30.99")
	equal(c(h)["starts"], [], "with a gateway that is nobody")


func test_the_evening_ends_with_it() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	drive_to_clinic(h)
	for id: String in ["k_air", "k_router"]:
		for one: Dictionary in device(h, id)["rules"] as Array:
			does(h, RemoveRuleCommand.new(id, int(one["id"])))
	r8(h)
	var own: int = its_own(h)
	check(not (c(h)["done"] as Dictionary).has("alone"), "not yet")
	only_pictures(h, own)
	equal((c(h)["done"] as Dictionary).get("alone", -1), firm(h)["day"], "the evening's job is done, by the list alone")


# ---------------------------------------------------------------------------
# The names that come with the address

func test_the_w4_tells_whom_to_ask() -> void:
	var h: GameHost = at(4)
	equal([device(h, "k_air")["wan"]["mode"], device(h, "k_air")["dns"], device(h, "k_guest")["dns"]], ["fixed", "198.51.100.53", "198.51.100.53"], "with its address typed in it knows the name server, as the others do")
	equal(h._sim.lookup("k_guest", "uppdatering.example")["code"], "OK", "a name behind it")
	equal(h._sim.lookup("k_treat", "uppdatering.example")["code"], "OK", "and behind the router behind it")
	h = before_care()
	equal(device(h, "k_air")["dns"], "", "before the autumn it is as it was")
