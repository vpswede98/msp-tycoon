extends "res://tests/case_net.gd"
## Rings of cables: what stands still, what a switch with settings shuts to prevent it, and that nothing of it is by chance or by time.
##
## bench() is the garage on the first evening with more switches in it: "plain1" to "plain3" have no settings, "set1" to "set3" have.

const NEW_PCS: Array[String] = ["pc1", "pc2"]


## The one before is let go of when the next is already made, so the rule is set where a game begins.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1


func host(seed_value: int = 1) -> GameHost:
	Rings.forced = 1
	return super(seed_value)


func bench() -> GameHost:
	var h: GameHost = host()
	for i: int in [1, 2, 3]:
		h._sim._add_device({"id": "plain%d" % i, "name": "Plain %d" % i, "kind": "switch", "model": "s24", "port_count": 8, "label_prefix": "port "}, NetworkSim.GARAGE)
		h._sim._add_device({"id": "set%d" % i, "name": "Set %d" % i, "kind": "switch", "model": "s24v", "port_count": 8, "label_prefix": "port ", "vlan_name": "Default"}, NetworkSim.GARAGE)
	pc(h, "pc1", "192.168.1.10")
	pc(h, "pc2", "192.168.1.20")
	return h


func wire(h: GameHost, a: String, b: String) -> void:
	does(h, ConnectCableCommand.new(a, b))


func tree(h: GameHost, device_id: String, id: int, on: bool) -> void:
	does(h, SetSpanningTreeCommand.new(device_id, id, on))


func on_port(h: GameHost, device_id: String, port: String, mode: String, id: int, allowed: Array = []) -> void:
	does(h, SetPortVlanCommand.new(device_id, port, mode, id, allowed))


func port_of(h: GameHost, port_id: String) -> Dictionary:
	return device(h, port_id.get_slice("/", 0))["ports"][port_id.get_slice("/", 1)]


## Every port with this mark, like "set1/3".
func marked(h: GameHost, mark: String) -> Array:
	var out: Array = []
	var devices: Dictionary = h.get_state()["devices"]
	for id: String in devices:
		for port: String in devices[id]["ports"]:
			if (devices[id]["ports"][port] as Dictionary).has(mark):
				out.append("%s/%s" % [id, port])
	return out


func code(h: GameHost, from: String = "pc1", to: String = "192.168.1.20") -> String:
	return str(ping(h, from, to)["code"])


func test_two_cables_between_two_switches_without_settings() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain2/1")
	wire(h, "plain1/7", "plain2/7")
	equal(code(h), "OK", "one cable")
	equal(marked(h, "storm"), [], "and nothing goes round")
	wire(h, "plain1/8", "plain2/5")
	var result: Dictionary = stops(h, "pc1", "192.168.1.20", "LOOP", ["Plain 1", "Plain 2", "port 7", "port 8", "port 5", "pull out"], "two cables")
	equal([result["fail_device"], result["fail_port"]], ["plain1", "plain1/8"], "the cable to pull")
	equal(hop_keys(result["forward"]), PackedStringArray(["send_direct", "LOOP"]), "it got as far as the first of them")
	equal(result["cables_forward"], [cable_in(h, "pc1/eth0")], "by one cable")
	equal(marked(h, "storm"), ["pc1/eth0", "pc2/eth0", "plain1/1", "plain1/7", "plain1/8", "plain2/1", "plain2/5", "plain2/7"], "every port that it goes through")
	equal(marked(h, "held"), [], "nobody shuts anything")
	unplug(h, "plain1/7")
	equal([code(h), marked(h, "storm")], ["OK", []], "at once when either is pulled")


func test_three_in_a_ring() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain2/1")
	for pair: Array in [["plain1/2", "plain2/2"], ["plain2/3", "plain3/3"], ["plain3/4", "plain1/4"]]:
		equal(code(h), "OK" if h._sim.port_in_use("plain1/2") else "HOST_UNREACHABLE", "before the last one")
		wire(h, pair[0], pair[1])
	stops(h, "pc1", "192.168.1.20", "LOOP", ["Plain 1", "Plain 2", "Plain 3", "port 2", "port 4", "port 3"], "a ring of three")
	unplug(h, "plain3/3")
	equal(code(h), "OK", "any one of them will do")


func test_a_cable_from_a_switch_to_itself() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain1/2")
	wire(h, "plain1/8", "plain1/5")
	var result: Dictionary = stops(h, "pc1", "192.168.1.20", "LOOP", ["port 5", "port 8", "same box"], "back into itself")
	equal(result["fail_port"], "plain1/8", "where")
	unplug(h, "plain1/5")
	unplug(h, "pc1/eth0")
	unplug(h, "pc2/eth0")
	wire(h, "pc1/eth0", "set1/1")
	wire(h, "pc2/eth0", "set1/2")
	wire(h, "set1/8", "set1/5")
	equal([code(h), port_of(h, "set1/8")["held"], marked(h, "waits")], ["OK", [{"vlan": 1, "since": "5"}], ["set1/8"]], "one with settings shuts the higher one")
	on_port(h, "set1", "8", "access", 1)
	does(h, SetVlanCommand.new("set1", 10, ""))
	on_port(h, "set1", "8", "access", 10)
	equal([code(h), marked(h, "held"), marked(h, "storm")], ["OK", [], []], "from one VLAN to another it only joins the two")


func test_only_a_switch_can_be_cabled_to_itself() -> void:
	var h: GameHost = bench()
	Rings.forced = 0
	refused(cable(h, "plain1/1", "plain1/2"), "SAME_DEVICE", "with the rule off")
	Rings.forced = 1
	refused(cable(h, "plain1/1", "plain1/1"), "SAME_DEVICE", "a port to itself")
	refused(cable(h, "router/eth0", "router/eth1"), "SAME_DEVICE", "a router")


func test_through_the_lan_ports_of_a_router() -> void:
	var h: GameHost = boxes()
	equal(code(h), "OK", "as it was")
	equal(str(port_of(h, "switch/24")["peer"]), "router5/lan1", "the router is in port 24")
	wire(h, "router5/lan3", "switch/17")
	# Of two ports of the same switch to the same router the higher one is shut.
	equal([code(h), port_of(h, "switch/24")["held"], marked(h, "waits"), marked(h, "storm")], ["OK", [{"vlan": 1, "since": "17"}], ["switch/24"], []], "the switch shuts one")
	equal(ask(h, "micke")[-1]["code"], "OK", "and Micke still gets in")
	tree(h, "switch", 1, false)
	var result: Dictionary = stops(h, "pc1", "192.168.1.1", "LOOP", ["LAN 1", "LAN 3", "port 17", "port 24", "Tallnet R8"], "with spanning tree off")
	equal(result["fail_device"], "switch", "the first of the two boxes")
	equal(ask(h, "micke")[-1]["code"], "LOOP", "nobody gets in from outside")
	texts_filled(ask(h, "micke")[-1], "Micke")
	tree(h, "switch", 1, true)
	equal([code(h, "pc1", "192.168.1.1"), marked(h, "storm")], ["OK", []], "and on again")


func test_one_vlan_and_not_the_other() -> void:
	var h: GameHost = boxes()
	vlan(h, 10, "Servers")
	h._sim._add_device({"id": "plain", "name": "Plain", "kind": "switch", "model": "s24", "port_count": 8, "label_prefix": "port "}, NetworkSim.GARAGE)
	access(h, "20", 10)
	access(h, "21", 10)
	wire(h, "switch/20", "plain/1")
	wire(h, "switch/21", "plain/2")
	equal([port_of(h, "switch/21")["held"], code(h)], [[{"vlan": 10, "since": "20"}], "OK"], "a ring in 10, and one of its ports waits")
	tree(h, "switch", 10, false)
	equal(marked(h, "storm"), ["switch/20", "switch/21", "plain/1", "plain/2"], "only VLAN 10 stands still")
	equal([code(h), code(h, "pc1", "192.168.1.1"), ask(h, "micke")[-1]["code"]], ["OK", "OK", "OK"], "VLAN 1 goes on")
	access(h, "1", 10)
	stops(h, "pc1", "192.168.1.1", "LOOP", ["Plain"], "whoever is put in 10 is caught")


func test_a_trunk_that_waits_for_one_vlan_carries_the_other() -> void:
	var h: GameHost = bench()
	for id: String in ["set1", "set2"]:
		for number: int in [10, 20]:
			does(h, SetVlanCommand.new(id, number, ""))
		on_port(h, id, "1", "access", 20)
		on_port(h, id, "7", "trunk", 1, [10])
		on_port(h, id, "8", "trunk", 1, [10, 20])
	wire(h, "pc1/eth0", "set1/1")
	wire(h, "pc2/eth0", "set2/1")
	wire(h, "set1/7", "set2/7")
	wire(h, "set1/8", "set2/8")
	equal(port_of(h, "set2/8")["held"], [{"vlan": 1, "since": "7"}, {"vlan": 10, "since": "7"}], "shut in the two that go both ways")
	equal([marked(h, "waits"), code(h)], [[], "OK"], "and open for 20")


func test_a_spare_takes_over_and_gives_back() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "set1/1")
	wire(h, "pc2/eth0", "set2/1")
	wire(h, "set1/2", "set2/2")
	wire(h, "set1/3", "set2/3")
	equal([code(h), marked(h, "waits")], ["OK", ["set2/3"]], "the second one waits")
	var first: int = cable_in(h, "set1/2")
	check((ping(h, "pc1", "192.168.1.20")["cables_forward"] as Array).has(first), "it goes by the first")
	unplug(h, "set1/2")
	equal([code(h), marked(h, "held")], ["OK", []], "the first is pulled")
	wire(h, "set2/2", "set1/2")
	equal([code(h), marked(h, "waits")], ["OK", ["set2/3"]], "and back again")


## Two equally good ways: the port of the switch nearer to the root decides, and then its own.
func test_crossed_cables() -> void:
	var h: GameHost = bench()
	wire(h, "set1/2", "set2/3")
	wire(h, "set1/3", "set2/2")
	equal(marked(h, "waits"), ["set2/2"], "the one that comes from port 3 of the first switch")


func test_a_switch_without_settings_inside_a_tree() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "set1/1")
	wire(h, "pc2/eth0", "plain1/1")
	wire(h, "set1/2", "plain1/2")
	wire(h, "set1/3", "set2/3")
	wire(h, "set2/4", "plain1/4")
	# Both ways are one step from the first switch, since one without settings passes on what it hears. The lower port there wins, and that is 2.
	equal([code(h), marked(h, "waits"), marked(h, "storm")], ["OK", ["set2/3"], []], "three in a ring, and two of them guard it")
	wire(h, "plain1/5", "plain2/5")
	wire(h, "plain1/6", "plain2/6")
	equal(code(h), "LOOP", "a ring without any that guard is not helped by those beside it")
	stops(h, "pc1", "192.168.1.20", "LOOP", ["Plain 1", "Plain 2"], "and those two are named")
	equal(hop_keys(ping(h, "pc1", "192.168.1.20")["forward"]), PackedStringArray(["send_direct", "switch", "LOOP"]), "it came through the first switch")
	unplug(h, "plain2/6")
	equal(code(h), "OK", "and back")
	unplug(h, "set1/2")
	equal([code(h), marked(h, "waits")], ["OK", []], "round the other way when the short one is pulled")


## The same cables and settings are the same network, whatever came first.
func test_any_order_gives_the_same() -> void:
	var cables: Array = [["pc1/eth0", "set2/1"], ["pc2/eth0", "plain1/1"], ["set1/2", "set2/2"], ["set2/3", "set3/3"], ["set3/4", "set1/4"], ["plain1/5", "set3/5"], ["plain1/6", "set2/6"], ["plain2/1", "plain1/7"]]
	var expected: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for turn: int in 24:
		var h: GameHost = bench()
		var left: Array = cables.duplicate()
		var in_between: bool = turn % 2 == 1
		while not left.is_empty():
			var pair: Array = left.pop_at(rng.randi_range(0, left.size() - 1))
			wire(h, pair[0 if turn % 3 == 0 else 1], pair[1 if turn % 3 == 0 else 0])
			if in_between and left.size() == 4:
				wire(h, "plain2/2", "plain1/8")
		if in_between:
			unplug(h, "plain2/2")
		var got: Array = [code(h), marked(h, "waits"), marked(h, "storm"), port_of(h, "set3/4").get("held", []), devices_in(ping(h, "pc1", "192.168.1.20")["forward"])]
		if expected.is_empty():
			expected = got
			equal(got[0], "OK", "it works")
		equal(got, expected, "turn %d" % turn)
	check((expected[1] as Array).size() == 2, "two rings, two ports: %s" % str(expected[1]))


func test_no_time_and_no_chance() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain2/1")
	wire(h, "plain1/7", "plain2/7")
	wire(h, "plain1/8", "plain2/8")
	var was: Array = marked(h, "storm")
	for turn: int in 3:
		end_day(h)
		equal([code(h), marked(h, "storm")], ["LOOP", was], "day %d" % turn)


## Whoever has an address keeps it, nobody gets a new one, and everybody has one when it is over.
func test_who_keeps_an_address() -> void:
	var h: GameHost = boxes()
	does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	h._sim._add_device({"id": "early", "name": "Early", "kind": "pc", "ports": ["eth0"], "auto": true}, NetworkSim.GARAGE)
	h._sim._add_device({"id": "late", "name": "Late", "kind": "pc", "ports": ["eth0"], "auto": true}, NetworkSim.GARAGE)
	wire(h, "early/eth0", "switch/11")
	var ip: String = str(port_of(h, "early/eth0")["ip"])
	check(ip != "", "the first one is there in time")
	tree(h, "switch", 1, false)
	wire(h, "router5/lan3", "switch/17")
	equal(str(port_of(h, "early/eth0")["ip"]), ip, "it keeps its address while nothing gets through")
	wire(h, "late/eth0", "switch/12")
	equal(str(port_of(h, "late/eth0")["ip"]), "", "nobody gets a new one")
	var result: Dictionary = stops(h, "late", "192.168.1.1", "NO_LEASE", ["round and round", "LAN 3", "Late"], "why")
	check(str(result["check"]).contains("Pull out"), "and what to do: " + str(result["check"]))
	equal(code(h, "early", "192.168.1.1"), "LOOP", "an address is no help")
	end_day(h)
	equal([str(port_of(h, "early/eth0")["ip"]), str(port_of(h, "late/eth0")["ip"])], [ip, ""], "the next day as well")
	unplug(h, "router5/lan3")
	equal(str(port_of(h, "early/eth0")["ip"]), ip, "still the same")
	check(str(port_of(h, "late/eth0")["ip"]) != "", "and now the late one has got one")
	equal([code(h, "early", "192.168.1.1"), code(h, "late", "192.168.1.1")], ["OK", "OK"], "both get through")


func test_a_lease_that_runs_out_while_it_lasts() -> void:
	var h: GameHost = boxes()
	does(h, SetDhcpCommand.new("router5", true, "192.168.1.100", "192.168.1.150"))
	h._sim._add_device({"id": "early", "name": "Early", "kind": "pc", "ports": ["eth0"], "auto": true}, NetworkSim.GARAGE)
	wire(h, "early/eth0", "switch/11")
	var router: NetworkSim.SimDevice = h._sim.dev("router5")
	Leases.set_time(h._sim, router, router.nets[0], 600)
	tree(h, "switch", 1, false)
	wire(h, "router5/lan3", "switch/17")
	check(str(port_of(h, "early/eth0")["ip"]) != "", "it is still its own")
	end_day(h)
	h._sim._settle()
	equal(str(port_of(h, "early/eth0")["ip"]), "", "it could not ask for more time, and the time is up")


## A server that nobody reaches because of a ring is not kept apart from the office by that.
func test_a_ring_keeps_nobody_apart() -> void:
	var h: GameHost = at("apart")
	check(bool(h._sim._how_apart()["apart"]), "apart, the way it should be")
	var server_port: String = str(port_of(h, "server/eth0")["peer"])
	var id: int = int(port_of(h, server_port)["vlan"])
	h._sim._add_device({"id": "plain", "name": "Plain", "kind": "switch", "model": "s24", "port_count": 8, "label_prefix": "port "}, NetworkSim.GARAGE)
	for port: String in ["20", "21"]:
		access(h, port, id)
		wire(h, "switch/" + port, "plain/" + port.right(1) if port != "20" else "plain/2")
	check(bool(h._sim._how_apart()["apart"]), "still so while a port waits")
	tree(h, "switch", id, false)
	var found: Dictionary = h._sim._how_apart()
	equal([found["apart"], (found["cut_off"] as Array).is_empty()], [false, false], "nobody gets in, so nothing is proved")
	for line: Dictionary in found["cut_off"]:
		equal(line["code"], "LOOP", str(line["customer"]))
		check(str(line["text"]).contains("Plain") and not str(line["text"]).contains("{"), "in words: " + str(line["text"]))


## The job with two networks in chapter 1, where a second cable from the router comes in before or after its network and its VLAN.
func test_both_orders_of_the_second_cable() -> void:
	for cable_first: bool in [true, false]:
		var h: GameHost = boxes()
		var label: String = "the cable first" if cable_first else "the settings first"
		if cable_first:
			wire(h, "router5/lan2", "switch/10")
			equal([code(h), ask(h, "micke")[-1]["code"], marked(h, "storm")], ["OK", "OK", []], label + ": nothing stops")
			equal(marked(h, "waits").size(), 1, label + ": one of the two waits")
		vlan(h, 10, "Servers")
		access(h, "10", 10)
		net(h, "192.168.10.1", "lan2", 0, "Servers")
		if not cable_first:
			wire(h, "router5/lan2", "switch/10")
		equal([code(h), marked(h, "held"), marked(h, "storm")], ["OK", [], []], label + ": two networks, two cables, no ring")


func test_without_power_there_is_no_ring() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain1/2")
	wire(h, "plain1/3", "plain2/3")
	wire(h, "plain2/4", "plain3/4")
	wire(h, "plain3/5", "plain1/5")
	equal(code(h), "LOOP", "round")
	h._sim.dev("plain3").plugged = false
	equal([code(h), marked(h, "storm")], ["OK", []], "one of the three has its plug out")
	h._sim.dev("plain3").plugged = true
	equal(code(h), "LOOP", "and in again")


## What the switch says at its own prompt, and that it says nothing of it with the rule off.
func test_at_the_prompt() -> void:
	var h: GameHost = bench()
	wire(h, "pc2/eth0", "set2/1")
	wire(h, "set1/2", "set2/2")
	wire(h, "set1/3", "set2/3")
	does(h, SetVlanCommand.new("set2", 10, ""))
	var typed: Callable = func(line: String) -> Array:
		var session := CliSession.new()
		session.open(h.get_state(), "set2")
		return session.enter(line, h.get_state())["lines"] as Array
	equal(typed.call("show spanning-tree vlan 1"), ["VLAN0001", "", "Interface           Sts", "------------------- ---", "Fa0/1               FWD", "Fa0/2               FWD", "Fa0/3               BLK", "",
			"Fa0/3 waits. Fa0/2 leads to the same place, and Fa0/3 takes over if that way", "stops."], "one waits")
	equal(typed.call("sh sp vl 10"), ["Nothing answers at the other end of any port in VLAN 10."], "short, and nobody there")
	equal(typed.call("show spanning-tree vlan 20"), ["There is no VLAN 20."], "not one of its own")
	equal(typed.call("show spanning-tree"), ["% This model wants one more word."], "not the whole line")
	tree(h, "set2", 1, false)
	equal(typed.call("show spanning-tree vlan 1"), ["Spanning tree is off in VLAN 1. Nothing stops a ring of cables there."], "off")
	Rings.forced = 0
	equal(typed.call("show spanning-tree vlan 1"), ["% This model does not know \"spanning-tree\" here."], "with the rule off it is not there")


## What was taken away with a VLAN, or shut down by hand, makes no ring either.
func test_a_port_that_is_shut_down() -> void:
	var h: GameHost = bench()
	wire(h, "pc1/eth0", "set1/1")
	wire(h, "pc2/eth0", "set2/1")
	wire(h, "set1/2", "set2/2")
	wire(h, "set1/3", "set2/3")
	h._sim.dev("set1").ports["2"].shut = true
	equal([code(h), marked(h, "held")], ["OK", []], "the other one takes over")
	for id: String in ["set1", "set2"]:
		tree(h, id, 1, false)
	equal(code(h), "OK", "and nothing goes round")
	h._sim.dev("set1").ports["2"].shut = false
	equal(code(h), "LOOP", "until it is opened")


func test_saving_in_the_middle() -> void:
	var h: GameHost = boxes()
	tree(h, "switch", 1, false)
	wire(h, "router5/lan3", "switch/17")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	equal(JSON.stringify(again.get_state()), JSON.stringify(h.get_state()), "the same state")
	equal(code(again), "LOOP", "and it still goes round")


## Off means that there is no such thing.
func test_off() -> void:
	var h: GameHost = bench()
	Rings.forced = 0
	wire(h, "pc1/eth0", "plain1/1")
	wire(h, "pc2/eth0", "plain2/1")
	wire(h, "plain1/7", "plain2/7")
	wire(h, "plain1/8", "plain2/8")
	equal([code(h), marked(h, "storm"), marked(h, "held"), marked(h, "waits")], ["OK", [], [], []], "as before")


func test_every_shape_has_words() -> void:
	var entry: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary)["codes"]["LOOP"]
	for shape: String in ["", "_self", "_round"]:
		for key: String in ["plain", "text", "check"]:
			check(str(entry.get(key + shape, "")) != "", key + shape)
