extends "res://tests/case.gd"
## Every way the host can refuse a command, and what a refusal leaves behind.


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1


func _refused(reply: Dictionary, code: String, field: String, label: String) -> void:
	check(not bool(reply["ok"]), label + ": should be refused")
	equal(str(reply.get("code", "")), code, label + ": code")
	equal(str(reply.get("field", "")), field, label + ": field")
	check(not str(reply.get("text", "")).is_empty(), label + ": needs a sentence for the player")
	check(not str(reply.get("text", "")).contains("{"), label + ": text has an unfilled placeholder: " + str(reply.get("text", "")))


func test_connect_and_state() -> void:
	var h: GameHost = host()
	var reply: Dictionary = cable(h, "pc1/eth0", "switch/7")
	check(bool(reply["ok"]), "a cable between two free ports is accepted")
	equal(int(reply["cable_id"]), 1, "first cable id")
	var state: Dictionary = h.get_state()
	var port: Dictionary = state["devices"]["pc1"]["ports"]["eth0"]
	equal(port["link"], true, "pc1 has link")
	equal(port["peer"], "switch/7", "pc1 peer")
	equal(port["cable_id"], 1, "pc1 cable id")
	equal(state["devices"]["switch"]["ports"]["7"]["peer"], "pc1/eth0", "switch peer")
	equal((state["cables"] as Array).size(), 1, "one cable in the list")
	equal((state["devices"]["switch"]["ports"] as Dictionary).size(), 24, "the switch has 24 ports")
	equal(state["devices"]["pc1"]["gateway"], "", "gateway starts empty")
	equal(state["jobs"], [false, false, false], "no job is done at the start")


func test_port_in_use() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	_refused(cable(h, "pc2/eth0", "switch/1"), "PORT_IN_USE", "", "used switch port")
	_refused(cable(h, "pc1/eth0", "switch/2"), "PORT_IN_USE", "", "used pc port")
	equal((h.get_state()["cables"] as Array).size(), 1, "a refused cable is not added")


func test_same_device() -> void:
	var h: GameHost = host()
	Rings.forced = 0
	_refused(cable(h, "switch/1", "switch/2"), "SAME_DEVICE", "", "switch to itself, as long as nothing counts rings")
	Rings.forced = 1
	_refused(cable(h, "router/eth0", "router/eth1"), "SAME_DEVICE", "", "router to itself")
	_refused(cable(h, "pc1/eth0", "pc1/eth0"), "SAME_DEVICE", "", "one port twice")
	_refused(cable(h, "switch/1", "switch/1"), "SAME_DEVICE", "", "one port of the switch twice")


## On the first bench too: the cable goes in, and the ping says what it does and which one to pull out.
func test_a_switch_cabled_to_itself() -> void:
	Rings.forced = 1
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0")
	pc(h, "pc2", "192.168.1.20", "255.255.255.0")
	equal(ping(h, "pc1", "192.168.1.20")["code"], "OK", "before")
	var id: int = int(cable(h, "switch/5", "switch/8").get("cable_id", -1))
	check(id > 0, "the cable goes in")
	var result: Dictionary = ping(h, "pc1", "192.168.1.20")
	equal(result["code"], "LOOP", "nothing else gets through")
	for words: String in ["port 5", "port 8", "the same box", "pull that cable out"]:
		check(str(result["plain"]).contains(words), "%s: %s" % [words, result["plain"]])
	h.submit(DisconnectCableCommand.new(id))
	equal(ping(h, "pc1", "192.168.1.20")["code"], "OK", "and it is out again")


func test_unknown_port() -> void:
	var h: GameHost = host()
	_refused(cable(h, "pc1/eth0", "switch/25"), "UNKNOWN_PORT", "", "port 25")
	_refused(cable(h, "pc9/eth0", "switch/1"), "UNKNOWN_PORT", "", "unknown device")
	_refused(cable(h, "", "switch/1"), "UNKNOWN_PORT", "", "empty port")
	_refused(router(h, "eth7", "10.0.0.1"), "UNKNOWN_PORT", "", "router port that does not exist")


func test_disconnect() -> void:
	var h: GameHost = host()
	var id: int = int(cable(h, "pc1/eth0", "switch/1")["cable_id"])
	check(bool(h.submit(DisconnectCableCommand.new(id))["ok"]), "pulling a cable is accepted")
	var state: Dictionary = h.get_state()
	equal(state["devices"]["pc1"]["ports"]["eth0"]["link"], false, "link is gone")
	equal(state["devices"]["switch"]["ports"]["1"]["cable_id"], -1, "switch port is free")
	_refused(h.submit(DisconnectCableCommand.new(id)), "UNKNOWN_CABLE", "", "pulling it twice")
	check(bool(cable(h, "pc1/eth0", "switch/1")["ok"]), "the ports can be used again")


func test_bad_address() -> void:
	var h: GameHost = host()
	_refused(pc(h, "pc1", "192.168.1", "255.255.255.0"), "BAD_ADDRESS", "ip", "three numbers")
	_refused(pc(h, "pc1", "192.168.1.300", "255.255.255.0"), "BAD_ADDRESS", "ip", "number over 255")
	_refused(pc(h, "pc1", "", "255.255.255.0"), "BAD_ADDRESS", "ip", "empty address with a mask")
	_refused(pc(h, "pc1", "192.168.1.0", "255.255.255.0"), "BAD_ADDRESS", "ip", "network address")
	_refused(pc(h, "pc1", "192.168.1.255", "255.255.255.0"), "BAD_ADDRESS", "ip", "broadcast address")
	_refused(pc(h, "pc1", "127.0.0.1", "255.0.0.0"), "BAD_ADDRESS", "ip", "loopback")
	_refused(pc(h, "pc1", "224.0.0.5", "255.255.255.0"), "BAD_ADDRESS", "ip", "multicast")
	_refused(router(h, "eth0", "10.0.0.0", "255.255.255.0"), "BAD_ADDRESS", "ip", "router network address")
	equal(h.get_state()["devices"]["pc1"]["ports"]["eth0"]["ip"], "", "a refused address is not set")
	check(bool(pc(h, "pc1", "192.168.0.255", "255.255.254.0")["ok"]), "192.168.0.255 is an ordinary host in a /23")


func test_bad_mask() -> void:
	var h: GameHost = host()
	var reply: Dictionary = pc(h, "pc1", "192.168.1.10", "255.255.0.255")
	_refused(reply, "BAD_MASK", "mask", "ones not first")
	check(str(reply["text"]).contains("255.255.0.255"), "the sentence names the mask")
	_refused(pc(h, "pc1", "192.168.1.10", ""), "BAD_MASK", "mask", "missing mask")
	_refused(pc(h, "pc1", "192.168.1.10", "0.0.0.0"), "BAD_MASK", "mask", "all zeros")
	_refused(pc(h, "pc1", "192.168.1.10", "255.255.255.255"), "BAD_MASK", "mask", "/32 has no room")
	_refused(pc(h, "pc1", "192.168.1.10", "24"), "BAD_MASK", "mask", "prefix number is not a mask here")
	_refused(router(h, "eth1", "10.0.0.1", "255.0.255.0"), "BAD_MASK", "mask", "router mask with a hole")


func test_bad_gateway() -> void:
	var h: GameHost = host()
	_refused(pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1"), "BAD_GATEWAY", "gateway", "not an address")
	_refused(pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.10"), "BAD_GATEWAY", "gateway", "own address")
	var reply: Dictionary = pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.2.1")
	_refused(reply, "GATEWAY_OFF_NETWORK", "gateway", "gateway on another network")
	check(str(reply["text"]).contains("192.168.1.0 to 192.168.1.255"), "the sentence names the PC's network")
	check(bool(pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")["ok"]), "a gateway on the network is accepted")
	equal(h.get_state()["devices"]["pc1"]["gateway"], "192.168.1.1", "gateway is stored")


func test_set_and_clear_pc() -> void:
	var h: GameHost = host()
	check(bool(pc(h, "pc2", " 10.1.2.3 ", "255.255.0.0")["ok"]), "address with spaces is accepted")
	var port: Dictionary = h.get_state()["devices"]["pc2"]["ports"]["eth0"]
	equal(port["ip"], "10.1.2.3", "ip stored")
	equal(port["mask"], "255.255.0.0", "mask stored")
	check(bool(pc(h, "pc2", "", "", "")["ok"]), "all empty clears")
	equal(h.get_state()["devices"]["pc2"]["ports"]["eth0"]["ip"], "", "ip cleared")
	_refused(pc(h, "switch", "10.0.0.5"), "UNKNOWN_DEVICE", "", "a switch has no address")
	_refused(pc(h, "nobody", "10.0.0.5"), "UNKNOWN_DEVICE", "", "unknown pc")


func test_router_same_network() -> void:
	var h: GameHost = host()
	check(bool(router(h, "eth0", "192.168.1.1")["ok"]), "first port is accepted")
	var reply: Dictionary = router(h, "eth1", "192.168.1.2")
	_refused(reply, "SAME_NETWORK", "ip", "second port on the same /24")
	check(str(reply["text"]).contains("ETH 0"), "the sentence names the other port")
	_refused(router(h, "eth1", "192.168.1.129", "255.255.255.128"), "SAME_NETWORK", "ip", "a /25 inside the /24")
	var wide: Dictionary = router(h, "eth1", "192.168.77.1", "255.255.0.0")
	_refused(wide, "SAME_NETWORK", "mask", "the address is all right and the mask is not")
	check(str(wide["text"]).contains("The mask 255.255.0.0") and str(wide["text"]).contains("With 255.255.255.0"), "it says so: " + str(wide["text"]))
	check(not str(reply["text"]).contains("/"), "no short way of writing a network: " + str(reply["text"]))
	check(bool(router(h, "eth1", "192.168.2.1")["ok"]), "a different /24 is accepted")
	check(bool(router(h, "eth0", "192.168.1.254")["ok"]), "changing a port within its own network is accepted")
	check(bool(router(h, "eth1", "", "")["ok"]), "empty clears a router port")
	equal(h.get_state()["devices"]["router"]["ports"]["eth1"]["ip"], "", "router port cleared")


func test_ping_validation() -> void:
	var h: GameHost = host()
	_refused(h.submit(PingCommand.new("pc1", "pc2")), "BAD_ADDRESS", "target", "a name is not an address")
	_refused(h.submit(PingCommand.new("pc1", "")), "BAD_ADDRESS", "target", "empty target")
	_refused(h.submit(PingCommand.new("router", "10.0.0.1")), "NOT_A_PC", "", "ping from the router")
	_refused(h.submit(PingCommand.new("pc7", "10.0.0.1")), "UNKNOWN_DEVICE", "", "ping from nowhere")


func test_other_player_is_refused() -> void:
	var h: GameHost = host()
	var reply: Dictionary = h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"), 2)
	_refused(reply, "NOT_YOURS", "", "player 2 on player 1's bench")
	equal((h.get_state()["cables"] as Array).size(), 0, "nothing changed")
	_refused(h.submit(null), "UNKNOWN_COMMAND", "", "no command")


func test_reset() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	equal(h.get_state()["jobs"][0], true, "job 1 is done before the reset")
	check(bool(h.submit(ResetCommand.new())["ok"]), "reset is accepted")
	var state: Dictionary = h.get_state()
	equal((state["cables"] as Array).size(), 0, "no cables after reset")
	equal(state["jobs"], [false, false, false], "jobs are unticked")
	for device_id: String in state["devices"]:
		var device: Dictionary = state["devices"][device_id]
		if not bool(device["present"]):
			continue  # still in the shop: it keeps the settings it is sold with
		for port_name: String in device["ports"]:
			var port: Dictionary = device["ports"][port_name]
			check(str(port["ip"]) == "" and not bool(port["link"]), "%s/%s is clean" % [device_id, port_name])
	equal(state["devices"]["pc1"]["gateway"], "", "gateway cleared")
	equal(int(cable(h, "pc1/eth0", "switch/1")["cable_id"]), 1, "cable ids start again")


func test_signals() -> void:
	var h: GameHost = host()
	var seen: Array[String] = []
	h.state_changed.connect(func(_state: Dictionary) -> void: seen.append("state"))
	h.ping_done.connect(func(result: Dictionary) -> void: seen.append("ping:" + str(result["code"])))
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc1/eth0", "switch/2")
	equal(seen, ["state"] as Array[String], "one accepted command, one state signal; a refused one is silent")
	h.submit(PingCommand.new("pc1", "10.0.0.1"))
	equal(seen, ["state", "state", "ping:NO_IP"] as Array[String], "a ping emits state and then the result")


func test_commands_survive_a_round_trip() -> void:
	var originals: Array[NetCommand] = [
		ConnectCableCommand.new("pc1/eth0", "switch/3"),
		DisconnectCableCommand.new(4),
		SetPcAddressCommand.new("pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1"),
		SetRouterPortCommand.new("eth1", "10.0.0.1", "255.255.255.0"),
		PingCommand.new("pc1", "10.0.0.20"),
		ResetCommand.new(),
	]
	for original: NetCommand in originals:
		var copy: NetCommand = NetCommand.from_dict(original.to_dict())
		check(copy != null, original.type_name() + " can be rebuilt")
		if copy != null:
			equal(copy.to_dict(), original.to_dict(), original.type_name() + " round trip")
	check(NetCommand.from_dict({"type": "format_disk"}) == null, "an unknown type gives no command")
