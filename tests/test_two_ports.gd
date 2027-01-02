extends "res://tests/case_care_c3.gd"
## The new server with its two network ports. Each is a small switch of its own: the page is on one of them, and every machine hangs on one.

const M := "255.255.255.0"
const PAGE := "192.168.1.6"
const FIRST := "192.168.1.41"
const OTHER := "192.168.1.42"


## The bench network with both servers in it, and nothing in the ports of the new one.
func bench() -> GameHost:
	var h: GameHost = host()
	online(h)
	server(h)
	second(h)
	return h


func page(h: GameHost, port: String = "eth0", ip: String = PAGE) -> void:
	does(h, SetServerAddressCommand.new(ip, M, "192.168.1.1", "server2", port))


func gets(h: GameHost, to: String) -> String:
	return str(ping(h, "pc1", to)["code"])


func test_the_page_and_the_machines_on_one_port() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	var id: String = on_second(h, "one", FIRST, "192.168.1.1")
	equal([gets(h, PAGE), gets(h, FIRST)], ["OK", "OK"], "both on the port with the cable")
	equal(ping(h, "pc1", "192.168.1.5")["code"], "OK", "and the old one as before")
	equal([h._sim.host_of(id), h._sim.host_of("vm99")], ["server2", ""], "whose it is")
	var shown: Dictionary = device(h, "server2")
	equal([shown["power"], shown["page_port"], (shown["machines"] as Array).size()], [true, "eth0", 1], "what the state says")
	equal([shown["machines"][0]["host"], shown["machines"][0]["nic"]], ["server2", "eth0"], "and of the machine")
	equal((device(h, "server")["machines"] as Array).size(), 0, "which is not on the old one")
	equal([int(shown["memory"]["total"]), int(shown["memory"]["free"])], [4096, 4096 - 192 - 256], "it has its own memory")
	equal(h._sim.hosting.free_size("memory"), 1024 - 192, "and takes none of the old one's")


func test_on_two_ports_and_swapped() -> void:
	for ports: Array in [["eth0", "eth1"], ["eth1", "eth0"]]:
		var h: GameHost = bench()
		cable(h, "server2/" + ports[0], "switch/7")
		page(h, ports[0])
		var id: String = on_second(h, "one", FIRST, "192.168.1.1", ports[1])
		var about: String = "the page on %s" % ports[0]
		equal(gets(h, PAGE), "OK", about)
		check(gets(h, FIRST) != "OK", about + ": the machine has no cable, and nothing goes across inside")
		cable(h, "server2/" + ports[1], "switch/8")
		equal([gets(h, PAGE), gets(h, FIRST)], ["OK", "OK"], about + ": two cables into the same switch")
		equal(h._sim._same_address(h._sim.dev("server2"), h._sim.port_at("server2/" + ports[0])), [], about + ": it does not hear itself")
		unplug(h, "server2/" + ports[0])
		equal(gets(h, FIRST), "OK", about + ": the machine has its own way")
		check(gets(h, PAGE) != "OK", about + ": and the page has none")
		cable(h, "server2/" + ports[0], "switch/7")
		does(h, SetMachineCommand.new(id, 256, 20, FIRST, M, "192.168.1.1", "", -1, NetworkSim.SENDER, ports[0]))
		unplug(h, "server2/" + ports[1])
		equal(gets(h, FIRST), "OK", about + ": moved over to the other port")
		reloaded(h)


func test_the_page_moves_with_its_address() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	cable(h, "server2/eth1", "switch/8")
	page(h)
	page(h, "eth1", "192.168.1.7")
	equal([gets(h, PAGE) == "OK", gets(h, "192.168.1.7")], [false, "OK"], "only the last address")
	equal([device(h, "server2")["ports"]["eth0"]["ip"], device(h, "server2")["page_port"]], ["", "eth1"], "nothing is left on the other")
	refused(h.submit(SetServerAddressCommand.new(PAGE, M, "", "server2", "eth2")), "BAD_VALUE", "a third port", "port")
	refused(h.submit(SetServerAddressCommand.new(PAGE, M, "", "server", "eth1")), "BAD_VALUE", "the old one has one port", "port")


## Machines on one port hear those with their own tag, and never those on the other port.
func test_tags_on_both_ports() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	var ids: Array[String] = []
	for one: Array in [["eth0", 10], ["eth0", 10], ["eth0", 20], ["eth1", 10]]:
		ids.append(on_second(h, "tag %d" % ids.size(), "192.168.1.%d" % (50 + ids.size()), "", one[0], one[1]))
	var heard: Array = Wires.segment(h._sim, h._sim.dev(ids[0]), Hosting.PORT).map(func(entry: Dictionary) -> String: return str(entry["device"]))
	equal([heard.has(ids[1]), heard.has(ids[2]), heard.has(ids[3]), heard.has("server2")], [true, false, false, false], "only the one with the same tag on the same port")
	cable(h, "server2/eth1", "switch/8")
	heard = Wires.segment(h._sim, h._sim.dev(ids[0]), Hosting.PORT).map(func(entry: Dictionary) -> String: return str(entry["device"]))
	check(heard.has(ids[3]), "over the switch, which lets tags through, they do")
	check(gets(h, "192.168.1.50") != "OK", "PC-1 has no tag")


func test_each_has_its_own_power_button() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	on_second(h, "one", FIRST, "192.168.1.1")
	var old: String = machine(h, "two", OTHER)
	does(h, SetPowerCommand.new(false))
	equal([gets(h, "192.168.1.5"), gets(h, OTHER), gets(h, PAGE), gets(h, FIRST)], ["MACHINE_OFF", "MACHINE_OFF", "OK", "OK"], "the old one off")
	does(h, SetPowerCommand.new(true))
	does(h, SetPowerCommand.new(false, "server2"))
	equal([gets(h, "192.168.1.5"), gets(h, OTHER), gets(h, PAGE), gets(h, FIRST)], ["OK", "OK", "MACHINE_OFF", "MACHINE_OFF"], "the new one off")
	equal([ping(h, "pc1", PAGE)["fail_device"], h._sim.host_of(old)], ["server2", "server"], "and it is the one that is blamed")
	refused(h.submit(CreateMachineCommand.new("three", 256, 20, "barkbat", "192.168.1.43", M, "", "", 0, NetworkSim.SENDER, "server2")), "SERVER_UNREACHABLE", "its page is gone with it")


## A machine is run from the page of the server it is on, whatever the other one does.
func test_its_machines_without_the_old_server() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	var old: String = machine(h, "two", OTHER)
	var id: String = on_second(h, "one", FIRST, "192.168.1.1")
	does(h, SetPowerCommand.new(false))
	equal(does(h, ReachFromMachineCommand.new(id, "pc1"))["trace"]["code"], "OK", "it gets to PC-1")
	does(h, SetMachinePowerCommand.new(id, false))
	equal(h._sim.hosting.machine(id).on, false, "stopped")
	does(h, SetMachinePowerCommand.new(id, true))
	equal(gets(h, FIRST), "OK", "started again")
	does(h, SetMachinePowerCommand.new(id, false))
	refused(h.submit(SetMachinePowerCommand.new(old, false)), "SERVER_UNREACHABLE", "one on the server that is off")
	refused(h.submit(DeleteMachineCommand.new(old)), "SERVER_UNREACHABLE", "nor can that be deleted")
	does(h, DeleteMachineCommand.new(id))
	check(h._sim.hosting.machine(id) == null, "deleted")
	refused(h.submit(DeleteMachineCommand.new(id)), "SERVER_UNREACHABLE", "one that is nowhere is asked for at the old server")
	does(h, SetPowerCommand.new(true))
	does(h, SetPowerCommand.new(false, "server2"))
	does(h, SetMachinePowerCommand.new(old, false))
	equal(h._sim.hosting.machine(old).on, false, "and the other way round")


## Jocke sees the machines on both, and the newest is the one made last, wherever it is.
func test_the_guide_sees_both() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	var ids: Array[String] = [machine(h, "a", OTHER), on_second(h, "b", FIRST, "192.168.1.1"), machine(h, "c", "192.168.1.43")]
	var state: Dictionary = h.get_state()
	equal(Guide.all_machines(state).map(func(one: Dictionary) -> String: return str(one["id"])), ids, "in the order they were made")
	equal(Guide.holder_of(state, FIRST).get("id", ""), ids[1], "whose address it is")
	(state["devices"] as Dictionary).erase("server2")
	equal(Guide.all_machines(state), state["devices"]["server"]["machines"], "with one server, only what is on that")


## Nothing is said about the second one in what was there before it.
func test_the_commands_as_they_were() -> void:
	for command: NetCommand in [CreateMachineCommand.new("a"), SetMachineCommand.new("vm1"), SetPowerCommand.new(true), SetServerAddressCommand.new("192.168.1.5", M)]:
		for key: String in ["host", "nic", "device_id", "port"]:
			check(not command.to_dict().has(key), "%s does not mention %s" % [command.type_name(), key])
	for command: NetCommand in [CreateMachineCommand.new("a", 64, 2, "barkbat", "", "", "", "", 0, NetworkSim.SENDER, "server2", "eth1"), SetMachineCommand.new("vm1", 64, 2, "", "", "", "", -1, NetworkSim.SENDER, "eth1"),
			SetPowerCommand.new(true, "server2"), SetServerAddressCommand.new(PAGE, M, "", "server2", "eth1")]:
		equal(NetCommand.from_dict(command.to_dict()).to_dict(), command.to_dict(), command.type_name() + " can be sent")
	var h: GameHost = host()
	online(h)
	server(h)
	machine(h)
	var kept: Dictionary = h.to_save()["server"]
	check(not kept.has("second") and not (kept["machines"][0] as Dictionary).has("host") and not (kept["machines"][0] as Dictionary).has("nic"), "nor does a save")
	check(not (device(h, "server")["machines"][0] as Dictionary).has("host"), "nor the state")
	refused(h.submit(SetPowerCommand.new(true, "server2")), "SERVER_NOT_HERE", "before it has been bought")


func test_a_save_that_cannot_be() -> void:
	var h: GameHost = bench()
	cable(h, "server2/eth0", "switch/7")
	page(h)
	on_second(h, "one", FIRST, "192.168.1.1")
	var good: String = JSON.stringify(h.to_save())
	for change: Callable in [func(d: Dictionary) -> void: d["machines"][0]["host"] = "server3", func(d: Dictionary) -> void: d["machines"][0]["nic"] = "eth2",
			func(d: Dictionary) -> void: d["second"]["page_port"] = "eth2", func(d: Dictionary) -> void: d["second"] = 1, func(d: Dictionary) -> void: d["machines"][0]["memory"] = 4096]:
		var data: Dictionary = JSON.parse_string(good)
		change.call(data["server"])
		check(not host().load_save(data), "it is not loaded")
	check(host().load_save(JSON.parse_string(good) as Dictionary), "and the one that can is")


# ---------------------------------------------------------------------------
# In a firm with networks of its own

func _server_net(h: GameHost) -> Dictionary:
	var own: Dictionary = device(h, "server")
	return {"ip": str(own["ports"]["eth0"]["ip"]).get_basename() + ".240", "gateway": str(own["gateway"])}


## The office stays apart from the customers on both servers, and a machine on the wrong side is seen wherever it is.
func test_the_networks_stay_apart() -> void:
	var h: GameHost = at("lamp")
	var its: Dictionary = _server_net(h)
	var was: bool = bool(h._sim._how_apart()["apart"])
	second(h)
	into_switch(h, "eth0", "server/eth0")
	does(h, SetServerAddressCommand.new(its["ip"], M, its["gateway"], "server2"))
	on_second(h, "Their own", str(its["ip"]).get_basename() + ".241", its["gateway"], "eth0", 0, "clinic")
	equal([was, h._sim._how_apart()["apart"]], [true, true], "a customer's machine among the others")
	into_switch(h, "eth1", "pc1/eth0")
	equal(h._sim._how_apart()["apart"], true, "a cable to the office in the other port changes nothing")
	var office: Dictionary = device(h, "pc1")
	on_second(h, "Astray", str(office["ports"]["eth0"]["ip"]).get_basename() + ".241", str(office["gateway"]), "eth1", 0, "clinic")
	equal(h._sim._how_apart()["apart"], false, "one that hangs there does")
	reloaded(h)


## That is what the box is for.
func test_the_clinics_copy_on_the_new_server() -> void:
	var h: GameHost = at("lamp")
	var its: Dictionary = _server_net(h)
	second(h)
	into_switch(h, "eth0", "server/eth0")
	does(h, SetServerAddressCommand.new(its["ip"], M, its["gateway"], "server2"))
	var ip: String = str(its["ip"]).get_basename() + ".241"
	var id: String = on_second(h, "Tandkopior", ip, its["gateway"], "eth0", 0, "clinic")
	allow(h, 2222, ip, {"to_port": 22})
	h._sim.firm.clock = GameDate.minutes_of("17:00")  # they shut at eight
	go(h, "clinic")
	var copy_id: int = int(does(h, SetCopyCommand.new("k_rec", id, 1)).get("copy_id", -1))
	var made: Dictionary = does(h, CopyNowCommand.new(copy_id))
	# This firm put the disk from 2006 back after the night at the clinic, so the copy is made of the records from then.
	var everybody: int = CopyWork.patients(h._sim.firm.care.night)
	equal([made.get("patients", 0), everybody], [everybody, 1688], "it is made: %s" % str(made))
	h._sim.set_power(false, "server2")
	h._sim.after_command("set_power")
	equal(int((h.submit(CopyNowCommand.new(copy_id))).get("patients", 0)), 0, "and not while that server is off")


# ---------------------------------------------------------------------------
# A cable in the hand

func _in_hand(h: GameHost, held: String) -> String:
	var files: Array = ["friend", "isp", "letters"].map(func(name: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary)
	return FriendLines.new(h.get_state(), files[0], files[1], files[2], {}).in_hand(held)


## A cable for the new server is never one to be put away, whichever end was plugged in first.
func test_a_cable_in_the_hand_for_the_new_server() -> void:
	var h: GameHost = at("lamp")
	finish_lamp(h)
	go(h, "garage")
	var free: Array = Guide.free_ports(h.get_state(), "switch")
	check(not free.is_empty(), "there is room in the switch")
	var from_switch: String = str(free[-1])
	equal(Guide.held_target(h.get_state(), from_switch), {}, "nothing waits for it before the server is there")
	check(_in_hand(h, from_switch).contains("put it away"), "and it is put away")
	second(h)
	equal(GuideCareC3.variants(h.get_state(), "lamp_server"), ["ports"], "the server has no cable yet")
	var both: Array = ["server2/eth0", "server2/eth1"]
	for held: String in [from_switch, "router5/lan4"]:
		equal(Guide.held_target(h.get_state(), held), {"kind": "cable", "from": [held], "to": both, "to_group": false, "pull": false}, held)
		var said: String = _in_hand(h, held)
		check(said.ends_with("Plug it into port 1 or port 2 on the back of the new server."), said)
	equal(Guide.held_target(h.get_state(), "router5/wan"), {}, "the port for the internet is not for a server")
	for held: String in both:
		equal(Guide.held_target(h.get_state(), held), {"kind": "cable", "from": [held], "to": free, "to_group": free.size() > 1, "pull": false}, held)
		var said: String = _in_hand(h, held)
		check(said.contains("port %d on the back of the new server" % (both.find(held) + 1)) and said.ends_with("on the switch to plug it in."), said)
	# One cable is in, and the page has no address: the other port is still free to use.
	var its: Dictionary = _server_net(h)
	into_switch(h, "eth0", "server/eth0")
	equal(Guide.held_target(h.get_state(), "router5/lan4").get("to", []), ["server2/eth1"], "the one that is left")
	check(_in_hand(h, "router5/lan4").contains("Click port 2 on the back of the new server"), _in_hand(h, "router5/lan4"))
	does(h, SetServerAddressCommand.new(its["ip"], M, its["gateway"], "server2"))
	# It can be reached. A second cable may go in the port that is left, and does not have to.
	var room: Array = Guide.free_ports(h.get_state(), "switch")
	check(not room.is_empty(), "there is room in the switch")
	for held: String in [str(room[-1]), "router5/lan4"]:
		var target: Dictionary = Guide.held_target(h.get_state(), held)
		equal(target.get("to", []), ["server2/eth1"], "the port that is left, from " + held)
		check(Guide.is_spare_cable(h.get_state(), target), "and it is up to the player")
		var said: String = _in_hand(h, held)
		check(said.ends_with("You can plug it into port 2 on the back of the new server, or right click to put it away.") and not said.contains("Nothing needs it"), said)
	var back: String = _in_hand(h, "server2/eth1")
	check(back.contains("comes from port 2 on the back of the new server. You can plug it into ") and back.contains("on the switch, or right click"), back)
	equal(Guide.held_target(h.get_state(), "router5/wan"), {}, "still not the port for the internet")
	equal(Guide._new_server_goals(h.get_state(), str(room[-1]), true), [], "a step that asks for another cable goes first")
	into_switch(h, "eth1", "server/eth0")
	equal(Guide.held_target(h.get_state(), "router5/lan4"), {}, "both ports are taken, and nothing waits for one more")
	check(_in_hand(h, "router5/lan4").contains("Nothing needs it now"), _in_hand(h, "router5/lan4"))


# ---------------------------------------------------------------------------
# Money, and the shop

func test_the_electricity_has_a_line_of_its_own() -> void:
	for one: Array in [[false, [180]], [true, [180, 160]]]:
		var firm_now: Firm = at("lamp")._sim.firm
		firm_now.day = GameDate.day_of(2008, 11, 24)
		var events: Array = firm_now.advance_day(true, [], one[0]).filter(func(event: Dictionary) -> bool: return str(event["type"]) == "electricity")
		equal(events.map(func(event: Dictionary) -> int: return int(event["amount"])), one[1], "with the new one %s" % ("on" if one[0] else "off"))
		var lines: Array = firm_now._book.filter(func(line: Dictionary) -> bool: return str(line["text"]) == "Electricity for the new server, November")
		equal(lines.map(func(line: Dictionary) -> int: return int(line["amount"])), [-160] if one[0] else [], "in the cash book")


func test_ordered_unpacked_and_sent_back() -> void:
	var h: GameHost = at("lamp")
	var id: int = int(does(h, OrderItemCommand.new("g240"))["order_id"])
	refused(h.submit(OrderItemCommand.new("g240")), "ALREADY_OWNED", "a second one", "item")
	equal(h.submit(OrderItemCommand.new("g240"))["text"], h._sim.error_text("ALREADY_OWNED_SERVER", {"name": "new server"}), "in words about a server")
	for _day: int in 10:
		if str(h._sim.firm.order_info(id)["state"]) == "arrived":
			break
		end_day(h)
	does(h, PlaceDeviceCommand.new(id))
	equal([device(h, "server2")["power"], device(h, "server2")["machines"]], [false, []], "it stands there, off and empty")
	does(h, SetPowerCommand.new(true, "server2"))
	var its: Dictionary = _server_net(h)
	into_switch(h, "eth0", "server/eth0")
	does(h, SetServerAddressCommand.new(its["ip"], M, its["gateway"], "server2"))
	var machine_id_now: String = on_second(h, "one", str(its["ip"]).get_basename() + ".241", its["gateway"])
	reloaded(h)
	refused(h.submit(ReturnItemCommand.new(id)), "HAS_MACHINES", "with a machine on it")
	equal(h.submit(ReturnItemCommand.new(id))["text"], h._sim.error_text("RETURN_HAS_MACHINES", {"name": "new server"}), "in words about that")
	check(h._sim.hosting.machine(machine_id_now) != null, "which is still there")
	does(h, SetMachinePowerCommand.new(machine_id_now, false))
	refused(h.submit(ReturnItemCommand.new(id)), "HAS_MACHINES", "a stopped one counts too")
	does(h, DeleteMachineCommand.new(machine_id_now))
	refused(h.submit(ReturnItemCommand.new(id)), "HAS_CABLE", "with a cable in it")
	unplug(h, "server2/eth0")
	does(h, ReturnItemCommand.new(id))
	check(not (h.get_state()["devices"] as Dictionary).has("server2"), "it is gone")
	check(not (h.to_save()["server"] as Dictionary).has("second"), "nothing of it is saved")
	reloaded(h)


# ---------------------------------------------------------------------------
# The two sides of a router

## PC-2 is on the network outside the router, and has the router's outside address as its gateway. PC-1 and the server are inside.
func test_nobody_outside_gets_in_without_a_rule() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	unplug(h, "router5/wan")
	unplug(h, "pc2/eth0")
	check(bool(cable(h, "pc2/eth0", "router5/wan")["ok"]), "PC-2 is outside")
	does(h, SetInternetCommand.new("router5", "fixed", "10.0.0.2", M, "10.0.0.1"))
	check(bool(pc(h, "pc2", "10.0.0.20", M, "10.0.0.2")["ok"]), "and has an address there")
	var page_port: int = h._sim.hosting.service_port("page")
	for result: Dictionary in [ping(h, "pc2", "192.168.1.10"), connects(h, "pc2", "192.168.1.5", page_port)]:
		equal([result["code"], result["fail_device"], result["fail_port"]], ["BLOCKED_BY_FIREWALL", "router5", "router5/wan"], "stopped at the router")
		equal([devices_in(result["forward"]), result["back"]], [PackedStringArray(["pc2", "router5"]), []], "and the trace ends there")
		for text: String in [result["title"], result["plain"], result["text"], result["forward"][-1]["what"]]:
			check(text.contains("lets nobody in from outside without a rule"), "it says why: " + text)
		check(str(result["check"]).contains("10.0.0.2 "), "and which address to use: " + str(result["check"]))
		texts_filled(result, "from outside without a rule")
	equal(gets(h, "10.0.0.20"), "OK", "the answer to what began inside comes back")
	allow(h, 8080, "192.168.1.5", {"to_port": page_port})
	equal(connects(h, "pc2", "10.0.0.2", 8080)["code"], "OK", "what a rule lets in gets there, and is answered")
	equal(ping(h, "pc2", "192.168.1.10")["code"], "BLOCKED_BY_FIREWALL", "and nothing else does")
	does(h, SetNatCommand.new("router5", false))
	equal([ping(h, "pc2", "192.168.1.10")["code"], connects(h, "pc2", "192.168.1.5", page_port)["code"]], ["OK", "OK"], "with NAT off it only passes things on")
