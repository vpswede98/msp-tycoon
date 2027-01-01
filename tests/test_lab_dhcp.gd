extends "res://tests/case_lab.gd"
## Addresses from a server, through a router, and by oneself. The first ones are networks as they are set in a course, some of them wrong in one
## place, with the answer that real equipment gives. What each of them goes by is in docs/NOTE_CHECKS.md.


func has(h: LabHost, id: String) -> Array:
	return [str(device(h, id)["ports"]["eth0"]["ip"]), str(device(h, id)["ports"]["eth0"]["mask"]), str(device(h, id)["gateway"]), str(device(h, id)["dns"])]


func pool(h: LabHost, id: String, network: String, first: String, last: String, gateway: String = "", dns: String = "", mask: String = M) -> int:
	return int(does(h, LabPoolCommand.new(id, 0, {"ip": network, "mask": mask, "first": first, "last": last, "gateway": gateway, "dns": dns})).get("id", 0))


func asking(h: LabHost, at_port: String) -> String:
	var id: String = put(h, "pc")
	join(h, id + "/eth0", at_port)
	return id


## A computer keeps what it was lent until it asks again.
func again(h: LabHost, id: String) -> void:
	does(h, RenewAddressCommand.new(id))


func is_near(h: LabHost, id: String, label: String) -> void:
	var its: Array = has(h, id)
	check(str(its[0]).begins_with("169.254.") and its.slice(1) == ["255.255.0.0", "", ""], "%s: it takes an address by itself: %s" % [label, its])
	check(bool(device(h, id)["by_itself"]), label + ": and that can be seen")


func finds(h: LabHost, what: String, label: String) -> void:
	var all: Array = LabCheck.findings(h.sheet())
	check(all.any(func(one: Dictionary) -> bool: return one["what"] == what), "%s: %s is told of: %s" % [label, what, all.map(func(one: Dictionary) -> String: return one["what"])])
	for turn: int in 3:
		for line: Dictionary in LabCheck.say(h.sheet()):
			check(not str(line["text"]).contains("{"), label + ": a gap in: " + str(line["text"]))


# 1. A server on the same switch gives out address, mask, gateway and name server. One in the range that somebody has typed in is left alone.
func test_01_server_on_the_switch() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var r: String = put(h, "r40")
	face(h, r, 1, "192.168.10.1")
	face(h, r, 2, "192.168.20.1")
	join(h, r + "/port1", s + "/1")
	var d: String = serving(h, "192.168.10.5", "192.168.10.1", ["addresses"])
	join(h, d + "/eth0", s + "/2")
	var typed: String = at(h, "192.168.10.100", "192.168.10.1")
	join(h, typed + "/eth0", s + "/3")
	var far: String = at(h, "192.168.20.10", "192.168.20.1")
	join(h, far + "/eth0", r + "/port2")
	pool(h, d, "192.168.10.0", "192.168.10.100", "192.168.10.110", "192.168.10.1", "192.168.10.5")
	var a: String = asking(h, s + "/4")
	var b: String = asking(h, s + "/5")
	equal(has(h, a), ["192.168.10.101", M, "192.168.10.1", "192.168.10.5"], "the first one that nobody uses")
	equal(has(h, b)[0], "192.168.10.102", "and the next")
	gives(h, a, "192.168.20.10", "OK", "enough to get through the router")
	equal(str(does(h, ConnectCommand.new(a, "192.168.10.5", 67, "udp"))["connect"]["code"]), "OK", "it answers where such questions go")


# 2. One server for two networks. The router passes the questions on from each, and the server goes by the address they were passed on from.
func _central(h: LabHost, gateway: String = "10.0.0.1") -> Dictionary:
	var r: String = put(h, "r40")
	face(h, r, 1, "10.0.0.1")
	face(h, r, 2, "10.0.10.1")
	face(h, r, 3, "10.0.20.1")
	var d: String = serving(h, "10.0.0.5", gateway, ["addresses"])
	join(h, d + "/eth0", r + "/port1")
	pool(h, d, "10.0.10.0", "10.0.10.50", "10.0.10.60", "10.0.10.1")
	pool(h, d, "10.0.20.0", "10.0.20.50", "10.0.20.60", "10.0.20.1")
	does(h, LabRelayCommand.new(r, 2, "10.0.0.5"))
	does(h, LabRelayCommand.new(r, 3, "10.0.0.5"))
	return {"r": r, "d": d, "a": asking(h, r + "/port2"), "b": asking(h, r + "/port3")}


func test_02_one_server_for_two_networks() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	equal(has(h, n["a"]), ["10.0.10.50", M, "10.0.10.1", ""], "from the range of its own network")
	equal(has(h, n["b"]), ["10.0.20.50", M, "10.0.20.1", ""], "and the other from the other")
	gives(h, n["a"], "10.0.20.50", "OK", "and they reach each other")


# 3. Wrong: the relay is missing on the second network. No router passes on what is for everybody.
func test_03_no_relay_on_one() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	does(h, LabRelayCommand.new(n["r"], 3, ""))
	equal(has(h, n["a"])[0], "10.0.10.50", "the first one is as before")
	again(h, n["b"])
	is_near(h, n["b"], "the second")
	var said: Dictionary = gives(h, n["b"], "10.0.0.5", "NO_LEASE", "it gets nowhere")
	check(str(said["text"]).contains(str(has(h, n["b"])[0])) and str(said["plain"]).contains(device(h, n["r"])["name"]), "what it has, and who stopped the question: " + str(said["plain"]))
	finds(h, "NO_LEASE_no_relay", "a missing relay")


## Only a server that could answer is named, and not one that merely hands out something somewhere.
func test_who_the_question_is_to_be_passed_on_to() -> void:
	var h: LabHost = lab()
	var lone: String = serving(h, "10.0.0.6", "10.0.0.1", ["addresses"])
	does(h, SetNameCommand.new(lone, "Nowhere"))
	pool(h, lone, "10.0.20.0", "10.0.20.100", "10.0.20.110", "10.0.20.1")
	var n: Dictionary = _central(h)
	does(h, SetNameCommand.new(n["d"], "Central"))
	does(h, LabRelayCommand.new(n["r"], 3, ""))
	again(h, n["b"])
	var said: String = str(gives(h, n["b"], "10.0.0.5", "NO_LEASE", "not passed on")["plain"])
	check(said.contains("Central") and not said.contains("Nowhere"), "the one without a cable is not named: " + said)
	does(h, SetServerAddressCommand.new("10.0.0.5", M, "", n["d"]))
	said = str(gives(h, n["b"], "10.0.0.5", "NO_LEASE", "nor would the answer get back")["plain"])
	check(said.contains("Central"), "it is still that one, and the way back is the next thing: " + said)
	does(h, SetServerAddressCommand.new("10.0.0.5", M, "10.0.0.1", n["d"]))
	does(h, LabPoolCommand.new(n["d"], 2, {}))
	said = str(gives(h, n["b"], "10.0.0.5", "NO_LEASE", "only the one without a cable has a range")["plain"])
	check(not said.contains("Central") and not said.contains("Nowhere"), "nobody is named: " + said)
	check(not _found(h).has("NO_LEASE_no_relay") and not _found(h).has("NO_LEASE_no_giver") and _found(h).has("NO_LEASE"), "and there is a range for it, so that isn't denied: %s" % [_found(h)])
	does(h, LabPoolCommand.new(lone, 1, {}))
	said = str(gives(h, n["b"], "10.0.0.5", "NO_LEASE", "nobody has a range")["plain"])
	check(said.contains("10.0.20.0 to 10.0.20.255"), "it says for which network: " + said)
	finds(h, "NO_LEASE_no_giver", "no range for this network")


func _found(h: LabHost) -> Array:
	return LabCheck.findings(h.sheet()).map(func(one: Dictionary) -> String: return one["what"])


## "There is a cable in it, and no light" is only for what has a cable. A machine on a server has none, and is always given its address by hand.
func test_a_port_without_a_light() -> void:
	var h: LabHost = lab()
	var d: String = serving(h, "10.0.0.5")
	var s: String = put(h, "k24")  # a port can only be shut by typing
	join(h, d + "/eth0", s + "/1")
	var typist: String = at(h, "10.0.0.7")
	join(h, typist + "/eth0", s + "/3")
	does(h, CreateMachineCommand.new("Web", 128, 4, "tjader", "10.0.0.21", M, "", "", 0, typist, d, "eth0"))
	var machine: String = h.sheet().hosting.machines()[0].id
	var a: String = asking(h, s + "/2")
	does(h, SetPortsShutCommand.new(s, ["1", "2"], true))
	check(not bool(h.submit(SetPcAutoCommand.new(machine))["ok"]), "a machine can't be told to ask")
	var dark: Array = LabCheck.findings(h.sheet()).filter(func(one: Dictionary) -> bool: return one["what"] == "NO_LEASE_dark")
	equal(dark.map(func(one: Dictionary) -> String: return str(one["values"]["device"])), [str(device(h, a)["name"])], "only the computer has a dark port")


# 4. Wrong: the server has no gateway. The question gets there, and the answer is for a router on another network.
func test_04_server_without_a_gateway() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h, "")
	is_near(h, n["a"], "nothing comes back")
	var said: Dictionary = gives(h, n["a"], "10.0.0.5", "NO_LEASE", "without an address")
	check(str(said["text"]).contains("10.0.10.1") and str(said["plain"]).contains(device(h, n["d"])["name"]), "it is the answer that is lost: " + str(said["text"]))
	finds(h, "NO_LEASE_no_way_back", "a server without a gateway")
	does(h, SetServerAddressCommand.new("10.0.0.5", M, "10.0.0.1", n["d"]))
	equal(has(h, n["a"])[0], "10.0.10.50", "with a gateway it comes")


# 5. Wrong: the range is for another network than the router's. The server says nothing.
func test_05_range_for_the_wrong_network() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	does(h, LabPoolCommand.new(n["d"], 1, {"ip": "10.0.11.0", "mask": M, "first": "10.0.11.50", "last": "10.0.11.60", "gateway": "10.0.11.1", "dns": ""}))
	again(h, n["a"])
	is_near(h, n["a"], "there is nothing for it")
	check(str(gives(h, n["a"], "10.0.0.5", "NO_LEASE", "no range")["plain"]).contains("10.0.10.0 to 10.0.10.255"), "which network is missing")
	finds(h, "NO_LEASE_no_range", "a range for another network")


# 6. A router two steps away hands them out, as in the exercise with a pool for each network on one router. It needs a route back.
func test_06_router_further_away() -> void:
	var h: LabHost = lab()
	var near: String = put(h, "r40")
	var far: String = put(h, "r40")
	face(h, near, 1, "192.168.1.1")
	face(h, near, 2, "10.1.1.1", M30)
	face(h, far, 1, "10.1.1.2", M30)
	join(h, near + "/port2", far + "/port1")
	pool(h, far, "192.168.1.0", "192.168.1.10", "192.168.1.20", "192.168.1.1")
	does(h, LabRelayCommand.new(near, 1, "10.1.1.2"))
	var a: String = asking(h, near + "/port1")
	is_near(h, a, "without a route back")
	finds(h, "NO_LEASE_no_way_back", "no route back")
	route(h, far, "192.168.1.0", "10.1.1.1")
	equal(has(h, a)[0], "192.168.1.10", "with one")
	var own: Dictionary = {"ip": "10.1.1.0", "mask": M30, "first": "10.1.1.1", "last": "10.1.1.1", "gateway": "", "dns": ""}
	does(h, SetDhcpCommand.new(far, true, "10.1.1.1", "10.1.1.1", 1))
	says_no(h, LabPoolCommand.new(far, 0, own), "LAB_POOL_OWN_NET", "its own network gives addresses already")
	does(h, SetDhcpCommand.new(far, false, "", "", 1))
	does(h, LabPoolCommand.new(far, 0, own))


# 7. VLANs on one cable to the router, a relay on each, and the server in a VLAN of its own.
func test_07_vlans_and_a_relay() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8v")
	var r: String = put(h, "r40")
	for vlan: int in [10, 20, 99]:
		does(h, SetVlanCommand.new(s, vlan, "V%d" % vlan))
	trunk(h, s, "1", 1, [1, 10, 20, 99])
	join(h, r + "/port1", s + "/1")
	var ten: int = net(h, r, "10.0.10.1", "port1", 10)
	var twenty: int = net(h, r, "10.0.20.1", "port1", 20)
	net(h, r, "10.0.99.1", "port1", 99)
	access(h, s, "2", 10)
	access(h, s, "3", 20)
	access(h, s, "4", 99)
	var d: String = serving(h, "10.0.99.5", "10.0.99.1", ["addresses"])
	join(h, d + "/eth0", s + "/4")
	pool(h, d, "10.0.10.0", "10.0.10.50", "10.0.10.51", "10.0.10.1")
	pool(h, d, "10.0.20.0", "10.0.20.50", "10.0.20.51", "10.0.20.1")
	does(h, LabRelayCommand.new(r, ten, "10.0.99.5"))
	does(h, LabRelayCommand.new(r, twenty, "10.0.99.5"))
	var a: String = asking(h, s + "/2")
	var b: String = asking(h, s + "/3")
	equal([has(h, a)[0], has(h, b)[0]], ["10.0.10.50", "10.0.20.50"], "each from the range of its VLAN")
	gives(h, a, "10.0.20.50", "OK", "and through the router")


# 8. Nobody hands out any. Those that ask reach each other, and nobody who has an ordinary address and stands somewhere else.
func test_08_by_themselves() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var a: String = asking(h, s + "/1")
	var b: String = asking(h, s + "/2")
	is_near(h, a, "one")
	is_near(h, b, "the other")
	check(has(h, a)[0] != has(h, b)[0], "never the same")
	gives(h, a, has(h, b)[0], "OK", "on the same network they reach each other")
	var typed: String = at(h, "192.168.1.10", "192.168.1.1")
	join(h, typed + "/eth0", s + "/3")
	gives(h, a, "192.168.1.10", "NO_LEASE", "one with an ordinary address")
	gives(h, typed, has(h, a)[0], "NOT_KNOWN", "the other way on the same cables")
	var away: String = at(h, "192.168.2.10", "192.168.2.1")
	gives(h, away, has(h, a)[0], "HOST_UNREACHABLE", "from another network")
	finds(h, "NO_LEASE", "nobody hands out any")
	var first: String = has(h, a)[0]
	does(h, DisconnectCableCommand.new(cable_in(h, a + "/eth0")))
	equal(has(h, a)[0], "", "without a cable it has none")
	join(h, a + "/eth0", s + "/4")
	equal(has(h, a)[0], first, "and takes the same one again")


func test_a_full_range_and_a_wrong_address() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	does(h, LabPoolCommand.new(n["d"], 1, {"ip": "10.0.10.0", "mask": M, "first": "10.0.10.50", "last": "10.0.10.50", "gateway": "10.0.10.1", "dns": ""}))
	var s: String = put(h, "s8")
	does(h, DisconnectCableCommand.new(cable_in(h, n["a"] + "/eth0")))
	join(h, s + "/1", n["r"] + "/port2")
	join(h, s + "/2", n["a"] + "/eth0")
	var late: String = asking(h, s + "/3")
	equal(has(h, n["a"])[0], "10.0.10.50", "the first one has the only one")
	is_near(h, late, "the second gets none")
	finds(h, "NO_LEASE_full", "a full range")
	does(h, LabRelayCommand.new(n["r"], 2, "10.0.0.6"))
	again(h, n["a"])
	is_near(h, n["a"], "a relay to nobody")
	finds(h, "NO_LEASE_relay_lost", "a relay to nobody")
	does(h, LabRelayCommand.new(n["r"], 2, "10.0.0.5"))
	does(h, LabServeCommand.new(n["d"], ["web"], {}))
	finds(h, "NO_LEASE_relay_nobody", "a server that hands out none")
	check(not (device(h, n["d"])["gives"] as Array).is_empty(), "the ranges are kept meanwhile")
	does(h, LabServeCommand.new(n["d"], ["addresses"], {}))
	does(h, SetServerAddressCommand.new("", "", "", n["d"]))
	var other: String = asking(h, put(h, "s8") + "/1")
	does(h, DisconnectCableCommand.new(cable_in(h, n["d"] + "/eth0")))
	join(h, n["d"] + "/eth0", h.sheet().device_of(h.sheet().peer_of(other + "/eth0")) + "/2")
	finds(h, "NO_LEASE_server_bare", "a server without an address")
	does(h, SetServerAddressCommand.new("10.0.0.5", M, "", n["d"]))
	finds(h, "NO_LEASE_no_range", "a server without a range for its own network")


func test_two_that_hand_out() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	for number: int in 2:
		var d: String = serving(h, "10.0.0.%d" % (5 + number), "", ["addresses"])
		pool(h, d, "10.0.0.0", "10.0.0.%d" % (50 + 50 * number), "10.0.0.%d" % (60 + 50 * number), "10.0.0.1" if number == 0 else "10.0.0.2")
		join(h, d + "/eth0", s + "/%d" % (1 + number))
	asking(h, s + "/3")
	finds(h, "TWO_GIVERS", "two with different gateways")


func test_what_is_refused() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	var right: Dictionary = {"ip": "10.0.30.0", "mask": M, "first": "10.0.30.5", "last": "10.0.30.9", "gateway": "10.0.30.1", "dns": "10.0.0.5"}
	for wrong: Array in [["LAB_POOL_NETWORK", {"ip": "x"}], ["LAB_POOL_MASK", {"mask": "255.0.255.0"}], ["LAB_POOL_NOT_NETWORK", {"ip": "10.0.30.1"}], ["LAB_POOL_RANGE", {"last": ""}],
			["LAB_POOL_OFF_NETWORK", {"last": "10.0.31.9"}], ["RANGE_BACKWARDS", {"last": "10.0.30.2"}], ["LAB_POOL_GATEWAY", {"gateway": "10.0.31.1"}], ["LAB_BAD_DNS", {"dns": "0.0.0.0"}],
			["LAB_POOL_TWICE", {"ip": "10.0.10.0", "first": "10.0.10.5", "last": "10.0.10.9"}]]:
		says_no(h, LabPoolCommand.new(n["d"], 0, right.merged(wrong[1], true)), wrong[0], str(wrong[1]))
	says_no(h, LabPoolCommand.new(n["a"], 0, right), "LAB_NOT_A_GIVER", "a computer")
	says_no(h, LabPoolCommand.new(n["d"], 9, right), "LAB_POOL_GONE", "a range that is not there")
	says_no(h, LabRelayCommand.new(n["r"], 2, "x"), "LAB_BAD_RELAY", "no address")
	says_no(h, LabRelayCommand.new(n["r"], 2, "10.0.0.1"), "LAB_RELAY_SELF", "the router itself")
	says_no(h, LabRelayCommand.new(n["r"], 4, "10.0.0.5"), "LAB_RELAY_NO_ADDRESS", "a port without an address")
	says_no(h, SetDhcpCommand.new(n["r"], true, "10.0.10.5", "10.0.10.9", 2), "LAB_RELAY_HERE", "both at once")
	does(h, SetDhcpCommand.new(n["r"], true, "10.0.0.50", "10.0.0.60", 1))
	says_no(h, LabRelayCommand.new(n["r"], 1, "10.0.10.9"), "LAB_RELAY_GIVES", "one that hands out itself")


## Written down, taken back, copied and taken away.
func test_it_is_kept() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _central(h)
	var before: Dictionary = h.get_state()["devices"]
	var written: Dictionary = JSON.parse_string(JSON.stringify(h.sheet().to_save()))
	var other: LabHost = lab()
	check(other.load_save(written), "it can be read again")
	equal(other.get_state()["devices"], before, "and is the same")
	does(h, LabPoolCommand.new(n["d"], 1))
	again(h, n["a"])
	is_near(h, n["a"], "without its range")
	h.undo()
	h.undo()
	equal(h.get_state()["devices"], before, "taken back")
	does(h, LabCopyCommand.new([n["r"], n["d"], n["a"], n["b"]], 0, 400))
	var all: PackedStringArray = h.sheet().ids()
	equal(has(h, all[all.size() - 1])[0].get_slice(".", 0), "10", "the copy hands out as well")
	equal(h.sheet().pools.size(), 2, "from ranges of its own")
	does(h, LabRemoveCommand.new(n["d"]))
	equal(h.sheet().pools.size(), 1, "and what is gone hands out nothing")
	again(h, n["a"])
	is_near(h, n["a"], "with the server gone")
	for spoilt: Array in [["first", "10.0.99.1"], ["id", 0], ["mask", 5]]:
		var raw: Dictionary = written.duplicate(true)
		for one: Dictionary in raw["devices"]:
			if one.has("pools"):
				one["pools"][0][spoilt[0]] = spoilt[1]
		check(not lab().load_save(raw), "a range with %s is not read" % [spoilt])


## A router with an internet side takes its address, gateway and name server from a server as well.
func test_a_router_that_asks() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var r: String = put(h, "r40")
	face(h, r, 1, "10.0.0.1")
	join(h, r + "/port1", s + "/1")
	var d: String = serving(h, "10.0.0.5", "10.0.0.1", ["addresses"])
	join(h, d + "/eth0", s + "/2")
	pool(h, d, "10.0.0.0", "10.0.0.50", "10.0.0.60", "10.0.0.1", "10.0.0.5")
	var inner: String = put(h, "r5")
	does(h, SetInternetCommand.new(inner, "auto"))
	join(h, inner + "/wan", s + "/3")
	equal([device(h, inner)["ports"]["wan"]["ip"], device(h, inner)["wan"]["gateway"]], ["10.0.0.50", "10.0.0.1"], "its side towards the server")
	does(h, SetDhcpCommand.new(inner, true, "192.168.0.50", "192.168.0.60"))
	var a: String = asking(h, inner + "/lan1")
	equal(has(h, a)[3], "10.0.0.5", "the name server is passed on")
	gives(h, a, "10.0.0.1", "OK", "through both")
	check(lab().load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "and it can be read again")
