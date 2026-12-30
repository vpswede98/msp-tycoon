extends "res://tests/case_care.gd"
## Only some ports from one network to another in a router with several: what gets through, what does not and why, and that the engine agrees with
## another and much slower way of working it out, whatever a player does and in whatever order.

const MASK := "255.255.255.0"
const PICTURES: Array = [{"proto": "tcp", "port": 104}]
const XRAY := "192.168.30.20"
const TREAT := "192.168.1.31"


## Evening 4 at the clinic with an R8 in place of its own router. The X-ray computer is on LAN 3 in a network of its own, number 2, with a
## gateway. The treatment room and the reception have typed addresses, so that nothing here hangs on who lends what.
func with_r8(own_net: bool = true) -> GameHost:
	var h: GameHost = at(4)
	drive_to_clinic(h)
	does(h, SwapDeviceCommand.new(h._sim.firm.bring("r8", "clinic")))
	pc(h, "k_treat", TREAT, MASK, "192.168.1.1")
	pc(h, "k_rec", "192.168.1.32", MASK, "192.168.1.1")
	if own_net:
		equal(int(does(h, SetRouterNetCommand.new("k_router", 0, net("X-ray", "lan3", "192.168.30.1")))["net_id"]), 2, "the new network's number")
		unplug(h, "k_panel/c2")
		cable(h, "k_panel/c2", "k_router/lan3")
		pc(h, "k_xray", XRAY, MASK, "192.168.30.1")
	return h


func net(called: String, port: String, ip: String, tag: int = 0) -> Dictionary:
	return {"name": called, "port": port, "tag": tag, "ip": ip, "mask": MASK, "dhcp": {"on": false, "first": "", "last": ""}}


func only(h: GameHost, from: int, to: int, ports: Array) -> void:
	does(h, SetReachPortsCommand.new("k_router", from, to, ports))


func code(h: GameHost, from: String, to: String, port: int, proto: String = "tcp") -> String:
	return str(h._sim.connect_port(from, Ip.parse(to), port, proto)["code"])


## A ping without the time it takes.
func pings(h: GameHost, from: String, to: String) -> String:
	return str(h._sim._exchange(h._sim._blank_result(from, to), h._sim._start_values(from, to), from, Ip.parse(to), "ping", "reply")["code"])


# ---------------------------------------------------------------------------
# What gets through

func test_only_what_is_on_the_list() -> void:
	var h: GameHost = with_r8()
	equal([code(h, "k_treat", XRAY, 104), code(h, "k_treat", XRAY, 445), pings(h, "k_treat", XRAY)], ["OK", "OK", "OK"], "a new network reaches and is reached")
	only(h, 1, 2, PICTURES)
	equal([code(h, "k_treat", XRAY, 104), code(h, "k_treat", XRAY, 445), code(h, "k_treat", XRAY, 5900), code(h, "k_treat", XRAY, 104, "udp"), pings(h, "k_treat", XRAY)],
			["OK", "BLOCKED_BETWEEN_NETWORKS", "BLOCKED_BETWEEN_NETWORKS", "BLOCKED_BETWEEN_NETWORKS", "BLOCKED_BETWEEN_NETWORKS"], "only TCP 104, although the network as a whole may be reached")
	equal(device(h, "k_router")["nets"][0]["reach"], [2], "which it may")
	# The other way is as it was, and one that is on no list at all is stopped.
	equal([code(h, "k_xray", TREAT, 445), pings(h, "k_xray", TREAT)], ["OK", "OK"], "the X-ray computer still gets out")
	does(h, SetReachCommand.new("k_router", 2, 1, false))
	equal([code(h, "k_xray", TREAT, 445), code(h, "k_treat", XRAY, 104)], ["BLOCKED_BETWEEN_NETWORKS", "OK"], "it may start nothing, and its answers come back")
	only(h, 1, 2, [{"proto": "tcp", "port": 5900}, {"proto": "udp", "port": 104}])
	equal([code(h, "k_treat", XRAY, 104), code(h, "k_treat", XRAY, 5900), code(h, "k_treat", XRAY, 104, "udp")], ["BLOCKED_BETWEEN_NETWORKS", "OK", "PORT_CLOSED"], "another list takes its place")


func test_the_list_and_the_tick() -> void:
	var h: GameHost = with_r8()
	does(h, SetReachCommand.new("k_router", 1, 2, false))
	equal(code(h, "k_treat", XRAY, 104), "BLOCKED_BETWEEN_NETWORKS", "nothing")
	only(h, 1, 2, PICTURES)
	equal([code(h, "k_treat", XRAY, 104), code(h, "k_treat", XRAY, 445)], ["OK", "BLOCKED_BETWEEN_NETWORKS"], "nothing but the pictures")
	only(h, 1, 2, [])
	equal([code(h, "k_treat", XRAY, 104), device(h, "k_router")["nets"][0].has("only")], ["BLOCKED_BETWEEN_NETWORKS", false], "without the list the tick says no, as before")
	only(h, 1, 2, PICTURES)
	does(h, SetReachCommand.new("k_router", 1, 2, true))
	equal([code(h, "k_treat", XRAY, 445), device(h, "k_router")["nets"][0].has("only")], ["OK", false], "everything is everything")
	only(h, 1, 2, PICTURES)
	does(h, SetReachCommand.new("k_router", 1, 2, false))
	equal([code(h, "k_treat", XRAY, 104), device(h, "k_router")["nets"][0].has("only")], ["BLOCKED_BETWEEN_NETWORKS", false], "and nothing is nothing")


func test_a_question_about_a_name_is_udp_53() -> void:
	var h: GameHost = with_r8()
	does(h, SetPcAddressCommand.new("k_treat", TREAT, MASK, "192.168.1.1", XRAY))
	only(h, 1, 2, [{"proto": "tcp", "port": 53}])
	equal(h._sim.lookup("k_treat", "stadsnat.example")["cause"], "BLOCKED_BETWEEN_NETWORKS", "by TCP only")
	only(h, 1, 2, [{"proto": "udp", "port": 53}])
	equal(h._sim.lookup("k_treat", "stadsnat.example")["cause"], "NOT_A_NAME_SERVER", "it gets there, and the X-ray computer knows no names")


## The router has seen the question go one way only, so the answer is no answer to it.
func test_an_answer_it_has_not_seen_the_question_to() -> void:
	var h: GameHost = with_r8()
	# The reception is on the clinic's wires with a number from the X-ray network and a wide mask, and finds the treatment room without the router.
	pc(h, "k_rec", "192.168.30.50", "255.255.0.0", "192.168.1.1")
	equal(_way_back(h), ["NO_RETURN_ROUTE", "HOST_UNREACHABLE", "k_treat"], "the answer is sent into the other network, and nobody is there")
	only(h, 1, 2, [{"proto": "tcp", "port": 445}])
	var result: Dictionary = connects(h, "k_rec", TREAT, 445)
	equal(_way_back(h), ["NO_RETURN_ROUTE", "BLOCKED_BETWEEN_NETWORKS", "k_router"], "the port the question was for does not make the answer a new question")
	check(str(result["text"]).contains("never saw this conversation start"), "it says why: " + str(result["text"]))
	texts_filled(result, "an answer nobody waits for")


func _way_back(h: GameHost) -> Array:
	var result: Dictionary = h._sim.connect_port("k_rec", Ip.parse(TREAT), 445)
	return [result["code"], result["back"][-1]["key"], result["fail_device"]]


## What a rule lets in from outside has its own list. The one between the networks has no say.
func test_from_outside_is_another_list() -> void:
	var h: GameHost = with_r8()
	only(h, 1, 2, PICTURES)
	does(h, AddRuleCommand.new("k_router", rule(6000, XRAY, {"to_port": 5900})))
	var wan: String = str(device(h, "k_router")["ports"]["wan"]["ip"])
	equal(code(h, "k_guest", wan, 6000), "OK", "from the router's outside to another port inside")
	equal(code(h, "k_treat", XRAY, 5900), "BLOCKED_BETWEEN_NETWORKS", "and not from the treatment room")


func test_three_networks_and_one_that_goes() -> void:
	var h: GameHost = with_r8()
	equal(int(does(h, SetRouterNetCommand.new("k_router", 0, net("Guests", "lan4", "192.168.40.1")))["net_id"]), 3, "a third")
	only(h, 1, 2, PICTURES)
	only(h, 3, 2, [{"proto": "tcp", "port": 80}])
	only(h, 1, 3, [{"proto": "tcp", "port": 80}])
	equal(device(h, "k_router")["nets"][0]["only"], {2: PICTURES, 3: [{"proto": "tcp", "port": 80}]}, "a list for each")
	does(h, SetRouterNetCommand.new("k_router", 2, net("Pictures", "lan3", "192.168.30.1")))
	equal(code(h, "k_treat", XRAY, 445), "BLOCKED_BETWEEN_NETWORKS", "a new name changes nothing")
	reloaded(h)
	does(h, RemoveRouterNetCommand.new("k_router", 3))
	equal(device(h, "k_router")["nets"][0]["only"], {2: PICTURES}, "its lists go with it")
	does(h, RemoveRouterNetCommand.new("k_router", 2))
	check(not device(h, "k_router")["nets"][0].has("only"), "and this one's")
	does(h, SetRouterNetCommand.new("k_router", 0, net("X-ray", "lan3", "192.168.30.1")))
	equal(code(h, "k_treat", XRAY, 445), "OK", "a new network is open, also when it gets an old one's number")


# ---------------------------------------------------------------------------
# The words, the command and the save

func test_the_words() -> void:
	var h: GameHost = with_r8()
	only(h, 1, 2, PICTURES + [{"proto": "udp", "port": 53}])
	var result: Dictionary = connects(h, "k_treat", XRAY, 445)
	texts_filled(result, "a port that is not on the list")
	equal([result["code"], result["fail_device"], hop_keys(result["forward"])[-1]], ["BLOCKED_BETWEEN_NETWORKS", "k_router", "BLOCKED_BETWEEN_NETWORKS"], "it stops in the router")
	for key: String in ["plain", "text", "check"]:
		check(str(result[key]).contains("TCP port 445"), "%s names what was stopped: %s" % [key, result[key]])
	for word: String in [str(device(h, "k_router")["name"]), "X-ray", "Clinic", "TCP port 104 (X-ray pictures) and UDP port 53", "Networks page"]:
		check(str(result["plain"]).contains(word), "it says %s: %s" % [word, result["plain"]])
	result = ping(h, "k_treat", XRAY)
	texts_filled(result, "a ping")
	check(str(result["plain"]).contains("a ping has no port"), "a ping can't be on it: " + str(result["plain"]))
	does(h, SetReachCommand.new("k_router", 1, 2, false))
	result = connects(h, "k_treat", XRAY, 445)
	check(str(result["plain"]).contains("nothing on the network"), "with nothing allowed the old words are true: " + str(result["plain"]))


func test_what_the_command_takes() -> void:
	var h: GameHost = with_r8()
	var before: String = JSON.stringify(h.to_save())
	var nine: Array = range(1, 10).map(func(port: int) -> Dictionary: return {"proto": "tcp", "port": port})
	for ports: Array in [nine, [{"proto": "tcp", "port": 0}], [{"proto": "tcp", "port": 65536}], [{"proto": "any", "port": 104}], [{"proto": "icmp", "port": 104}], [{"port": 104}], [{"proto": "tcp", "port": 104.5}],
			[{"proto": "tcp", "port": "104"}], [104], [{"proto": "tcp", "port": 104, "from": "any"}]]:
		refused(h.submit(SetReachPortsCommand.new("k_router", 1, 2, ports)), "BAD_PORT", str(ports), "ports")
	for pair: Array in [[1, 1], [1, 3], [0, 2]]:
		refused(h.submit(SetReachPortsCommand.new("k_router", pair[0], pair[1], PICTURES)), "UNKNOWN_NET", str(pair))
	refused(h.submit(SetReachPortsCommand.new("k_r8", 1, 2, PICTURES)), "UNKNOWN_DEVICE", "one that is not here")
	equal(JSON.stringify(h.to_save()), before, "nothing has changed")
	only(h, 1, 2, [{"proto": "tcp", "port": 104.0}, {"proto": "tcp", "port": 104}, {"proto": "udp", "port": 104}])
	equal(device(h, "k_router")["nets"][0]["only"], {2: [{"proto": "tcp", "port": 104}, {"proto": "udp", "port": 104}]}, "whole numbers, and nothing twice")
	only(h, 1, 2, nine.slice(0, 8))
	go(h, "garage")
	refused(h.submit(SetReachPortsCommand.new("k_router", 1, 2, [])), "NOT_THERE", "from the garage")


func test_in_a_save() -> void:
	var h: GameHost = with_r8()
	check(not JSON.stringify(h.to_save()).contains("\"only\""), "it is only there when there is one")
	only(h, 1, 2, PICTURES)
	h = reloaded(h)
	equal([code(h, "k_treat", XRAY, 104), code(h, "k_treat", XRAY, 445)], ["OK", "BLOCKED_BETWEEN_NETWORKS"], "it still counts")
	equal(Sites.settings(h._sim.dev("k_router"))["nets"][0]["only"], {2: PICTURES}, "and it is one of the router's settings")
	var good: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	var spoils: Dictionary = {"to itself": {"1": PICTURES}, "to nowhere": {"7": PICTURES}, "not a number": {"two": PICTURES}, "an empty one": {}, "nothing on it": {"2": []}, "twice the same": {"2": PICTURES + PICTURES},
			"no such port": {"2": [{"proto": "tcp", "port": 70000}]}, "a word": {"2": "all"}, "no list at all": [2], "half a port": {"2": [{"proto": "tcp", "port": 1.5}]}}
	for what: String in spoils:
		var bad: Dictionary = good.duplicate(true)
		bad["devices"]["k_router"]["nets"][0]["only"] = spoils[what]
		check(not host().load_save(bad), "not taken: " + what)
	check(host().load_save(good), "the good one is")
	# From before the autumn there are none.
	h = before_care()
	var early: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	check(host().load_save(early), "a save from before")
	early["devices"]["router5"]["nets"][0]["only"] = {"2": PICTURES}
	check(not host().load_save(early), "and not with a list in it")


func test_not_before_the_autumn() -> void:
	var h: GameHost = before_care()
	equal((h._sim.dev("router5").nets as Array).size() > 1, true, "the garage has two networks")
	refused(h.submit(SetReachPortsCommand.new("router5", 1, 2, PICTURES)), "NOT_YET", "before it has begun")
	h = at(1)
	does(h, SetReachPortsCommand.new("router5", 1, 2, PICTURES))
	equal(device(h, "router5")["nets"][0]["only"], {2: PICTURES}, "from the first evening, on any router with two")


## The waiting room is not kept away when one port is open to it.
func test_one_port_is_enough_to_get_there() -> void:
	var h: GameHost = with_r8(false)
	var guests: Dictionary = net("Guests", "lan4", "192.168.40.1")
	guests["dhcp"] = {"on": true, "first": "192.168.40.100", "last": "192.168.40.150"}
	does(h, SetRouterNetCommand.new("k_router", 0, guests))
	# The reception goes there for this, since anybody can be asked about.
	for pair: Array in [[1, 2], [2, 1]]:
		does(h, SetReachCommand.new("k_router", pair[0], pair[1], false))
	unplug(h, "k_panel/c3")
	cable(h, "k_panel/c3", "k_router/lan4")
	does(h, SetPcAutoCommand.new("k_rec"))
	var sim: NetworkSim = h._sim
	equal([sim.port_address("k_rec/eth0"), SiteCheck._reach(sim, sim.dev("k_rec"), sim.dev("k_treat"))["code"], sim.gets_to("k_rec", Ip.parse(TREAT))], [Ip.parse("192.168.40.101"), "KEPT_AWAY", {}], "apart")
	does(h, SetReachPortsCommand.new("k_router", 2, 1, [{"proto": "tcp", "port": 445}]))
	var reach: Dictionary = SiteCheck._reach(sim, sim.dev("k_rec"), sim.dev("k_treat"))
	equal([reach["code"], reach["arrives"], reach["answers"], reach["through"]], ["LET_IN_ON_PORTS", true, true, "k_router"], "something gets there")
	check(str(reach["text"]).contains("TCP port 445") and not str(reach["text"]).contains("{"), "and on what: " + str(reach["text"]))
	equal(sim.gets_to("k_rec", Ip.parse(TREAT)), {"way": "router", "from_net": "Guests", "to_net": "Clinic"}, "asked in the other way as well")


# ---------------------------------------------------------------------------
# Another way of working it out

const PLAYERS := 6
const TURNS := 45
const PCS: PackedStringArray = ["k_treat", "k_rec", "k_xray"]
const CORDS: Dictionary = {"k_treat": "k_panel/c1", "k_xray": "k_panel/c2", "k_rec": "k_panel/c3"}
const HOLES: PackedStringArray = ["k_switch/14", "k_switch/15", "k_switch/16", "k_router/lan2", "k_router/lan3", "k_router/lan4"]
const OPEN: Dictionary = {"k_treat": [445], "k_rec": [445, 8400], "k_xray": [445, 104, 5900]}
const PORTS: Array = [["tcp", 104], ["tcp", 445], ["tcp", 5900], ["udp", 104], ["tcp", 8400]]

## What the player has done, as he would write it on a paper: {pc: {"hole", "net", "host", "gate"}}, {net id: {"hole", "third"}} and
## {"1>2": "all", "none" or [["tcp", 104], ..]}. The engine is not asked for any of it.
var _pc: Dictionary = {}
var _nets: Dictionary = {}
var _says: Dictionary = {}


func _area(hole: String) -> int:
	for id: int in _nets:
		if _nets[id]["hole"] == hole:
			return id
	return 1


func _number(third: int, last: int) -> String:
	return "192.168.%d.%d" % [third, last]


func _allowed(from: int, to: int, ask: Array) -> bool:
	var said: Variant = _says["%d>%d" % [from, to]]
	return said == "all" if said is String else (said as Array).has(ask)


## Who gets it: a PC, "router" or "". `seen` holds the pairs of networks the router has passed something between.
func _model_way(from: String, third: int, last: int, ask: Array, seen: Array, is_answer: bool) -> String:
	var me: Dictionary = _pc[from]
	var here: int = _area(me["hole"])
	if int(me["net"]) == third:
		if third == int(_nets[here]["third"]) and last == 1:
			return "router"
		for other: String in PCS:
			if other != from and _area(_pc[other]["hole"]) == here and int(_pc[other]["net"]) == third and int(_pc[other]["host"]) == last:
				return other
		return ""
	if int(me["gate"]) != int(_nets[here]["third"]):
		return ""  # nobody there has the address it has for its gateway
	for id: int in _nets:
		if int(_nets[id]["third"]) != third:
			continue
		if last == 1:
			return "router"
		if id != here:
			if not (is_answer and seen.has([id, here])) and (_says["%d>%d" % [here, id]] is Array and is_answer or not _allowed(here, id, ask)):
				return ""
			seen.append([here, id])
		for other: String in PCS:
			if other != from and _area(_pc[other]["hole"]) == id and int(_pc[other]["net"]) == third and int(_pc[other]["host"]) == last:
				return other
		return ""
	return ""


func _model(from: String, third: int, last: int, ask: Array) -> Array:
	var seen: Array = []
	if int(_pc[from]["net"]) == third and int(_pc[from]["host"]) == last:
		return [from, true]
	var end: String = _model_way(from, third, last, ask, seen, false)
	if not PCS.has(end):
		return [end, false]
	return [end, _model_way(end, _pc[from]["net"], _pc[from]["host"], ask, seen, true) == from]


func _compare(h: GameHost, label: String, seen: Dictionary) -> String:
	var sim: NetworkSim = h._sim
	var all: PackedStringArray = PackedStringArray()
	for from: String in PCS:
		var targets: Array = []
		for id: String in PCS:
			targets.append([_pc[id]["net"], _pc[id]["host"]])
		for id: int in _nets:
			targets.append([_nets[id]["third"], 1])
		for target: Array in targets:
			var ip: String = _number(target[0], target[1])
			for ask: Array in [["ping", 0]] + PORTS:
				var expected: Array = _model(from, target[0], target[1], ask)
				var what: String = "%s, %s to %s %s" % [label, from, ip, str(ask)]
				var got: Array
				if ask[0] == "ping":
					var result: Dictionary = sim._blank_result(from, ip)
					var sent: Dictionary = sim._exchange(result, sim._start_values(from, ip), from, Ip.parse(ip), "ping", "reply")
					got = [str(sent["answerer"]), str(sent["code"]) == "OK"]
					if expected[0] == "router":
						expected[1] = got[1]  # its own answers go by no list
					all.append(str(sent["code"]))
				else:
					var result: Dictionary = sim.connect_port(from, Ip.parse(ip), ask[1], ask[0])
					var last: Dictionary = (result["forward"] as Array)[-1]
					got = [str(last["device"]) if str(result["code"]) in ["OK", "PORT_CLOSED", "NO_RETURN_ROUTE"] else "", str(result["code"]) == "OK"]
					expected[1] = expected[1] and ask[0] == "tcp" and PCS.has(expected[0]) and (OPEN[expected[0]] as Array).has(ask[1])
					all.append(str(result["code"]))
				if got[0] == "k_router":
					got[0] = "router"
				equal(got, expected, what + ": " + all[-1])
				seen[all[-1]] = int(seen.get(all[-1], 0)) + 1
	return ",".join(all).md5_text()


func _one_thing(h: GameHost, rng: RandomNumberGenerator) -> void:
	var pick: Callable = func(from: Array) -> Variant: return from[rng.randi_range(0, from.size() - 1)]
	h._sim.firm.clock = 1000
	match pick.call(["net", "net", "unnet", "tick", "tick", "list", "list", "list", "list", "move", "number", "number", "number", "number"]):
		"net":
			var hole: String = pick.call(["lan2", "lan3", "lan4"])
			var third: int = pick.call([30, 40, 50, 60])
			var id: int = pick.call([0, 0, 2, 3])
			var reply: Dictionary = h.submit(SetRouterNetCommand.new("k_router", id, net("", hole, _number(third, 1))))
			if bool(reply["ok"]):
				if id == 0:
					id = int(reply["net_id"])
					for other: int in _nets:
						_says["%d>%d" % [id, other]] = "all"
						_says["%d>%d" % [other, id]] = "all"
				_nets[id] = {"hole": "k_router/" + hole, "third": third}
		"unnet":
			var id: int = pick.call([2, 3, 4])
			if rng.randf() < 0.5 and bool(h.submit(RemoveRouterNetCommand.new("k_router", id))["ok"]):
				_nets.erase(id)
		"tick":
			var pair: Array = [pick.call(_nets.keys()), pick.call(_nets.keys())]
			var on: bool = rng.randf() < 0.5
			if bool(h.submit(SetReachCommand.new("k_router", pair[0], pair[1], on))["ok"]):
				_says["%d>%d" % pair] = "all" if on else "none"
		"list":
			var pair: Array = [pick.call(_nets.keys()), pick.call(_nets.keys())]
			var ports: Array = PORTS.filter(func(_one: Array) -> bool: return rng.randf() < 0.4)
			var had: bool = _says.get("%d>%d" % pair, "") is Array
			if ports.is_empty() and had:
				return  # what the tick said before is on no paper
			if bool(h.submit(SetReachPortsCommand.new("k_router", pair[0], pair[1], ports.map(func(one: Array) -> Dictionary: return {"proto": one[0], "port": one[1]})))["ok"]) and not ports.is_empty():
				_says["%d>%d" % pair] = ports
		"move":
			var id: String = pick.call(Array(PCS))
			var hole: String = pick.call(Array(HOLES))
			if not h._sim.port_in_use(hole):
				unplug(h, CORDS[id])
				check(bool(cable(h, CORDS[id], hole)["ok"]), "the cable goes in")
				_pc[id]["hole"] = hole
		"number":
			var id: String = pick.call(Array(PCS))
			_give(h, id, _area(_pc[id]["hole"]) if rng.randf() < 0.8 else pick.call(_nets.keys()), rng.randf() < 0.75)


## A number from one of the router's networks, and mostly that one's gateway.
func _give(h: GameHost, id: String, from_net: int, gate: bool) -> void:
	_pc[id]["net"] = _nets[from_net]["third"]
	_pc[id]["gate"] = _nets[from_net]["third"] if gate else -1
	check(bool(pc(h, id, _number(_pc[id]["net"], _pc[id]["host"]), MASK, _number(_pc[id]["net"], 1 if gate else 99))["ok"]), "the number is taken")


func _begin() -> GameHost:
	var h: GameHost = with_r8(false)
	_nets = {1: {"hole": "", "third": 1}}
	_says = {}
	for at_pc: int in PCS.size():
		var id: String = PCS[at_pc]
		_pc[id] = {"hole": HOLES[at_pc], "net": 1, "host": 20 + at_pc, "gate": 1}
		unplug(h, CORDS[id])
		cable(h, CORDS[id], HOLES[at_pc])
		_give(h, id, 1, true)
	return h


func test_the_engine_agrees_with_a_slow_and_simple_check() -> void:
	var start: Dictionary = _begin().to_save()
	var paper: Array = [_pc.duplicate(true), _nets.duplicate(true)]
	var seen: Dictionary = {}
	for player: int in PLAYERS:
		var h: GameHost = host()
		check(h.load_save(JSON.parse_string(JSON.stringify(start))), "it begins")
		_pc = paper[0].duplicate(true)
		_nets = paper[1].duplicate(true)
		_says = {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + player
		for turn: int in TURNS:
			for _more: int in 2:
				_one_thing(h, rng)
			var sum: String = _compare(h, "player %d, turn %d" % [player, turn], seen)
			if turn % 15 == 14:
				h = reloaded(h)
				equal(_compare(h, "player %d, turn %d, loaded" % [player, turn], seen), sum, "the same after loading")
			if failures.size() > 12:
				return
	for wanted: String in ["OK", "PORT_CLOSED", "BLOCKED_BETWEEN_NETWORKS", "NO_RETURN_ROUTE", "HOST_UNREACHABLE", "GATEWAY_UNREACHABLE"]:
		check(int(seen.get(wanted, 0)) > 50, "%s was met often enough: %d" % [wanted, int(seen.get(wanted, 0))])


func test_the_same_every_time() -> void:
	var start: String = JSON.stringify(_begin().to_save())
	var paper: Array = [_pc.duplicate(true), _nets.duplicate(true)]
	var ends: Array = []
	for _time: int in 2:
		var h: GameHost = host()
		h.load_save(JSON.parse_string(start))
		_pc = paper[0].duplicate(true)
		_nets = paper[1].duplicate(true)
		_says = {}
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var sums: Array = []
		for _turn: int in 25:
			_one_thing(h, rng)
			sums.append(_compare(h, "again", {}))
		ends.append([sums, JSON.stringify(h.to_save())])
	equal(ends[0] == ends[1], true, "the same turns end the same")
