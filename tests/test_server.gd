extends "res://tests/case.gd"
## The server on the tyres and the machines on it: buying, levelling, power, its address,
## sizes, and connections to it from inside.


func test_buying_the_server() -> void:
	var h: GameHost = host()
	refused(h.submit(OrderItemCommand.new("t140")), "UNKNOWN_ITEM", "the shop does not sell it", "item")
	var reply: Dictionary = does(h, BuyServerCommand.new())
	equal([reply["order_id"], reply["lent"]], [1, 0], "the reply")
	equal(firm(h)["money"], 6200, "paid now")
	equal((firm(h)["book"] as Array)[1]["text"], "Hammarqvist's Accounts, Bergfors G140", "the cash book line")
	equal(firm(h)["next"], {"day": 1, "text": "the server arrives"}, "it is on its way")
	refused(h.submit(BuyServerCommand.new()), "ALREADY_OWNED", "a second one")
	refused(h.submit(PlaceDeviceCommand.new(1)), "NOT_ARRIVED", "before it has come")
	var events: Array = end_day(h)["events"]
	equal([events[0]["type"], events[0]["item"], events[0]["order_id"]], ["server_arrived", "t140", 1], "the event")
	equal(firm(h)["orders"][0]["return_until"], -1, "no return day")
	refused(h.submit(ReturnItemCommand.new(1)), "NO_RETURN", "sending it back")
	does(h, PlaceDeviceCommand.new(1))
	refused(h.submit(ReturnItemCommand.new(1)), "NO_RETURN", "sending it back from the tyres")
	equal(device(h, "server")["present"], true, "on the tyres")
	equal(device(h, "server")["name"], "Bergfors G140", "its name")


func test_level_power_and_address_come_in_order() -> void:
	var h: GameHost = host()
	refused(h.submit(LevelServerCommand.new()), "SERVER_NOT_HERE", "levelling nothing")
	refused(h.submit(SetPowerCommand.new(true)), "SERVER_NOT_HERE", "switching nothing on")
	refused(h.submit(SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "")), "SERVER_NOT_HERE", "an address for nothing")
	refused(h.submit(CreateMachineCommand.new("a", 64, 2, "barkbat", "192.168.1.30", "255.255.255.0", "")), "SERVER_NOT_HERE", "a machine on nothing")
	does(h, BuyServerCommand.new())
	end_day(h)
	does(h, PlaceDeviceCommand.new(1))
	refused(h.submit(SetPowerCommand.new(true)), "NOT_LEVEL", "power while it stands crooked")
	does(h, LevelServerCommand.new())
	refused(h.submit(LevelServerCommand.new()), "ALREADY_LEVEL", "a second puck")
	refused(h.submit(SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "")), "SERVER_OFF", "a dark screen")
	does(h, SetPowerCommand.new(true))
	refused(h.submit(SetServerAddressCommand.new("", "255.255.255.0", "")), "BAD_ADDRESS", "no address", "ip")
	refused(h.submit(SetServerAddressCommand.new("192.168.1.5", "255.0.255.0", "")), "BAD_MASK", "a bad mask", "mask")
	refused(h.submit(SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "192.168.1.5")), "BAD_GATEWAY", "its own gateway", "gateway")
	refused(h.submit(SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", "10.0.0.1")), "GATEWAY_OFF_NETWORK", "a far gateway", "gateway")
	does(h, SetServerAddressCommand.new(" 192.168.1.5 ", "255.255.255.0", "192.168.1.1"))
	var d: Dictionary = device(h, "server")
	equal([d["ports"]["eth0"]["ip"], d["ports"]["eth0"]["mask"], d["gateway"], d["dns"]], ["192.168.1.5", "255.255.255.0", "192.168.1.1", ""], "the address")
	equal([d["power"], d["level"], d["machines"]], [true, true, []], "power, level, no machines")
	equal(d["memory"], {"total": 1024, "own": 192, "used": 0, "free": 832}, "memory")
	equal(d["disk"], {"total": 73, "own": 8, "used": 0, "free": 65}, "disk")
	does(h, SetServerAddressCommand.new("", "", ""))
	equal(device(h, "server")["ports"]["eth0"]["ip"], "", "all empty clears it")


func test_ping_and_the_first_job() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	equal(firm(h)["first"], [false, false, false, false], "nothing ticked yet")
	ping(h, "pc2", "192.168.1.5")
	equal(firm(h)["first"][0], false, "a ping from PC-2 is not the job")
	does(h, SetPowerCommand.new(false))
	var off: Dictionary = ping(h, "pc1", "192.168.1.5")
	equal([off["code"], off["fail_device"]], ["MACHINE_OFF", "server"], "off does not answer")
	texts_filled(off, "server off")
	equal(firm(h)["first"][0], false, "nor is a failed one")
	does(h, SetPowerCommand.new(true))
	equal(ping(h, "pc1", "192.168.1.5")["code"], "OK", "it answers")
	equal(firm(h)["first"][0], true, "ticked")
	equal(firm(h)["visit"], {"state": "coming", "day": int(firm(h)["day"]) + 1}, "and Micke is coming tomorrow")
	does(h, SetPowerCommand.new(false))
	equal(firm(h)["first"][0], true, "a ticked job stays ticked")


func test_the_page_must_be_reachable() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	var make := CreateMachineCommand.new("a", 64, 2, "barkbat", "192.168.1.30", "255.255.255.0", "")
	unplug(h, "server/eth0")
	var no: Dictionary = h.submit(make)
	refused(no, "SERVER_UNREACHABLE", "no cable")
	equal(no["connect"]["code"], "HOST_UNREACHABLE", "with the connection that failed")
	equal([no["connect"]["port"], no["connect"]["proto"], no["connect"]["service"]], [443, "tcp", "server page"], "and what it was")
	texts_filled(no["connect"], "unreachable")
	cable(h, "server/eth0", "switch/5")
	does(h, SetPowerCommand.new(false))
	equal(h.submit(make)["connect"]["code"], "MACHINE_OFF", "off")
	does(h, SetPowerCommand.new(true))
	does(h, SetServerAddressCommand.new("", "", ""))
	no = h.submit(make)
	refused(no, "SERVER_UNREACHABLE", "no address")
	equal([no["connect"]["code"], no["connect"]["fail_device"]], ["NO_IP", "server"], "the server has none")
	texts_filled(no["connect"], "no address")
	does(h, SetServerAddressCommand.new("192.168.1.5", "255.255.255.0", ""))
	does(h, make)
	unplug(h, "pc1/eth0")
	for command: NetCommand in [SetMachineCommand.new("vm1", 64, 2, "192.168.1.30", "255.255.255.0", ""),
			SetMachinePowerCommand.new("vm1", true), DeleteMachineCommand.new("vm1")]:
		refused(h.submit(command), "SERVER_UNREACHABLE", command.type_name())


func test_making_machines() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	const MASK := "255.255.255.0"
	const IP := "192.168.1.30"
	var bad: Array = [
		["", 256, 10, "tjader", IP, MASK, "", "BAD_NAME", "name"],
		["a".repeat(21), 256, 10, "tjader", IP, MASK, "", "BAD_NAME", "name"],
		["a/b", 256, 10, "tjader", IP, MASK, "", "BAD_NAME", "name"],
		["a", 256, 10, "none", IP, MASK, "", "UNKNOWN_SYSTEM", "system"],
		["a", 0, 10, "tjader", IP, MASK, "", "BAD_MEMORY", "memory"],
		["a", 100, 10, "tjader", IP, MASK, "", "BAD_MEMORY", "memory"],
		["a", 256, 1, "tjader", IP, MASK, "", "BAD_DISK", "disk"],
		["a", 64, 10, "tjader", IP, MASK, "", "SYSTEM_TOO_BIG", "memory"],
		["a", 512, 10, "kontorsrum", IP, MASK, "", "SYSTEM_TOO_BIG", "disk"],
		["a", 896, 10, "tjader", IP, MASK, "", "NOT_ENOUGH_MEMORY", "memory"],
		["a", 256, 66, "tjader", IP, MASK, "", "NOT_ENOUGH_DISK", "disk"],
		["a", 256, 10, "tjader", "", MASK, "", "BAD_ADDRESS", "ip"],
		["a", 256, 10, "tjader", "192.168.1.255", MASK, "", "BAD_ADDRESS", "ip"],
		["a", 256, 10, "tjader", IP, "", "", "BAD_MASK", "mask"],
		["a", 256, 10, "tjader", IP, MASK, "10.0.0.1", "GATEWAY_OFF_NETWORK", "gateway"],
	]
	for b: Array in bad:
		refused(h.submit(CreateMachineCommand.new(b[0], b[1], b[2], b[3], b[4], b[5], b[6])), b[7], str(b), b[8])
	equal(device(h, "server")["machines"], [], "none of them was made")
	equal(does(h, CreateMachineCommand.new(" folkrace ", 256, 10, "tjader", IP, MASK, "192.168.1.1"))["machine_id"], "vm1", "made")
	equal(device(h, "server")["machines"], [{"id": "vm1", "name": "folkrace", "memory": 256, "disk": 10, "system": "tjader", "on": false,
			"ip": IP, "mask": MASK, "gateway": "192.168.1.1", "web": false, "customer": "", "vlan": 0}], "off, and as asked for")
	equal([device(h, "server")["memory"]["used"], device(h, "server")["memory"]["free"]], [256, 576], "a stopped machine counts")
	equal([device(h, "server")["disk"]["used"], device(h, "server")["disk"]["free"]], [10, 55], "its disk too")
	refused(h.submit(CreateMachineCommand.new("Folkrace", 64, 2, "barkbat", "192.168.1.31", MASK, "")), "NAME_TAKEN", "the same name", "name")
	does(h, CreateMachineCommand.new("rest", 576, 55, "kontorsrum", "192.168.1.31", MASK, ""))
	refused(h.submit(CreateMachineCommand.new("more", 64, 2, "barkbat", "192.168.1.32", MASK, "")), "NOT_ENOUGH_MEMORY", "a full server", "memory")


func test_changing_starting_and_deleting() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	for command: NetCommand in [SetMachineCommand.new("vm1", 64, 2, "192.168.1.30", "255.255.255.0", ""),
			SetMachinePowerCommand.new("vm1", true), DeleteMachineCommand.new("vm1")]:
		refused(h.submit(command), "UNKNOWN_MACHINE", command.type_name())
	var id: String = machine(h)
	refused(h.submit(SetMachinePowerCommand.new(id, true)), "ALREADY_SO", "starting it twice")
	refused(h.submit(SetMachineCommand.new(id, 512, 10, "192.168.1.30", "255.255.255.0", "")), "MACHINE_RUNNING", "memory while it runs", "memory")
	refused(h.submit(SetMachineCommand.new(id, 256, 12, "192.168.1.30", "255.255.255.0", "")), "MACHINE_RUNNING", "disk while it runs", "disk")
	refused(h.submit(DeleteMachineCommand.new(id)), "MACHINE_RUNNING", "deleting it while it runs")
	does(h, SetMachineCommand.new(id, 256, 10, "192.168.1.31", "255.255.255.0", "192.168.1.1"))
	equal(ping(h, "pc1", "192.168.1.31")["code"], "OK", "the address changes while it runs")
	does(h, SetMachinePowerCommand.new(id, false))
	refused(h.submit(SetMachinePowerCommand.new(id, false)), "ALREADY_SO", "stopping it twice")
	refused(h.submit(SetMachineCommand.new(id, 256, 9, "192.168.1.31", "255.255.255.0", "")), "DISK_SHRINKS", "a smaller disk", "disk")
	refused(h.submit(SetMachineCommand.new(id, 896, 10, "192.168.1.31", "255.255.255.0", "")), "NOT_ENOUGH_MEMORY", "too much", "memory")
	refused(h.submit(SetMachineCommand.new(id, 256, 10, "x", "255.255.255.0", "")), "BAD_ADDRESS", "a bad address", "ip")
	does(h, SetMachineCommand.new(id, 832, 65, "192.168.1.31", "255.255.255.0", ""))
	equal([device(h, "server")["memory"]["free"], device(h, "server")["disk"]["free"]], [0, 0], "it may take all that is left")
	does(h, DeleteMachineCommand.new(id))
	equal(device(h, "server")["memory"]["free"], 832, "and give it all back")
	equal(machine(h), "vm2", "ids are not used again")


func test_machines_on_the_network() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	var id: String = machine(h)
	var ok: Dictionary = ping(h, "pc1", "192.168.1.30")
	equal(ok["code"], "OK", "a machine answers a ping")
	equal(hop_keys(ok["forward"]), PackedStringArray(["send_direct", "switch", "server_bridge", "arrive_ping"]), "the way there")
	equal(hop_keys(ok["back"]), PackedStringArray(["send_direct", "server_bridge", "switch", "arrive_reply"]), "the way back")
	equal([ok["forward"][3]["device"], ok["forward"][3]["name"]], ["vm1", "folkrace"], "the machine is in the trace by name")
	equal((ok["cables_forward"] as Array).size(), 2, "two cables")
	equal(ok["internet"], false, "nothing left the garage")
	texts_filled(ok, "ping to a machine")
	refused(cable(h, "vm1/eth0", "switch/9"), "UNKNOWN_PORT", "a machine has no socket")
	pc(h, "pc2", "192.168.1.30")
	equal(ping(h, "pc1", "192.168.1.30")["code"], "DUPLICATE_IP", "an address it shares")
	check(str(ping(h, "pc1", "192.168.1.30")["check"]).contains("Server window"), "and one of them gets it there")
	does(h, SetMachinePowerCommand.new(id, false))
	equal(ping(h, "pc1", "192.168.1.30")["code"], "OK", "a stopped machine is not in the way")
	pc(h, "pc2", "192.168.1.20")
	var off: Dictionary = ping(h, "pc1", "192.168.1.30")
	equal([off["code"], off["fail_device"]], ["MACHINE_OFF", "vm1"], "stopped")
	texts_filled(off, "machine off")
	check(str(off["plain"]).contains("folkrace"), "named in the sentence")
	does(h, SetMachinePowerCommand.new(id, true))
	does(h, SetPowerCommand.new(false))
	off = ping(h, "pc1", "192.168.1.30")
	equal([off["code"], off["fail_device"]], ["MACHINE_OFF", "server"], "the whole server off")
	texts_filled(off, "server off")
	check(str(off["plain"]).contains("power button"), "the sentence is about the server: " + str(off["plain"]))
	does(h, SetPowerCommand.new(true))
	equal(ping(h, "pc1", "192.168.1.30")["code"], "OK", "it starts again with the server")


func test_connections_inside() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	machine(h)
	var page: Dictionary = connects(h, "pc1", "192.168.1.5", 443)
	equal([page["code"], page["port"], page["proto"], page["service"]], ["OK", 443, "tcp", "server page"], "the server's page")
	equal(hop_keys(page["forward"]), PackedStringArray(["send_direct", "switch", "port_open"]), "the way there")
	equal(hop_keys(page["back"]), PackedStringArray(["send_direct", "switch", "arrive_answer"]), "the way back")
	texts_filled(page, "server page")
	equal(connects(h, "pc1", "192.168.1.30", 22)["code"], "OK", "SSH on a machine")
	var closed: Dictionary = connects(h, "pc1", "192.168.1.30", 80)
	equal([closed["code"], closed["fail_device"], closed["back"]], ["PORT_CLOSED", "vm1", []], "no web page on it yet")
	texts_filled(closed, "port closed")
	equal(connects(h, "pc1", "192.168.1.5", 22)["code"], "PORT_CLOSED", "no SSH on the server")
	equal(connects(h, "pc1", "192.168.1.30", 22, "udp")["code"], "PORT_CLOSED", "UDP is another door")
	equal(connects(h, "pc1", "192.168.1.20", 80)["code"], "PORT_CLOSED", "PC-2 serves nothing")
	var inner: Dictionary = connects(h, "pc1", "192.168.1.1", 80)
	equal(inner["code"], "PORT_CLOSED", "nor does the router")
	check(not str(inner["plain"]).contains("outside"), "in the ordinary words: " + str(inner["plain"]))
	equal(connects(h, "pc1", "192.168.1.10", 80)["code"], "PORT_CLOSED", "nor PC-1 itself")
	var web: Dictionary = connects(h, "pc1", "stadsnat.example", 80)
	equal([web["code"], web["resolved"], web["internet"]], ["OK", "198.51.100.10", true], "a page out on the internet, by name")
	texts_filled(web, "a page on the internet")
	equal(connects(h, "pc1", "nobody.example", 80)["code"], "NAME_NOT_FOUND", "a name nobody knows")
	var before: Dictionary = h.to_save()
	connects(h, "pc1", "192.168.1.5", 443)
	before["firm"]["clock"] = firm(h)["clock"]
	equal(h.to_save(), before, "a connection changes nothing but the time")
	refused(h.submit(ConnectCommand.new("pc9", "192.168.1.5", 443)), "UNKNOWN_DEVICE", "from nowhere")
	refused(h.submit(ConnectCommand.new("server", "192.168.1.5", 443)), "NOT_A_PC", "from the server")
	refused(h.submit(ConnectCommand.new("laptop", "192.168.1.5", 443)), "NOT_A_PC", "from a laptop that is not here")
	refused(h.submit(ConnectCommand.new("pc1", "the server", 443)), "BAD_ADDRESS", "to nothing", "target")
	refused(h.submit(ConnectCommand.new("pc1", "192.168.1.5", 0)), "BAD_PORT", "port 0", "port")
	refused(h.submit(ConnectCommand.new("pc1", "192.168.1.5", 65536)), "BAD_PORT", "port 65536", "port")
	refused(h.submit(ConnectCommand.new("pc1", "192.168.1.5", 80, "any")), "BAD_PROTO", "any protocol", "proto")


func test_every_code_has_words_for_a_connection() -> void:
	var h: GameHost = host()
	var seen: Array = [connects(h, "pc1", "192.168.1.5", 80)]
	pc(h, "pc1", "192.168.1.10")
	seen.append(connects(h, "pc1", "192.168.1.5", 80))
	lan(h)
	seen.append(connects(h, "pc1", "192.168.1.77", 80))
	seen.append(connects(h, "pc1", "10.0.0.1", 80))
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.9")
	seen.append(connects(h, "pc1", "10.0.0.1", 80))
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	seen.append(connects(h, "pc1", "10.0.0.1", 80))
	pc(h, "pc1", "192.168.1.20")
	seen.append(connects(h, "pc1", "192.168.1.1", 80))
	var net: GameHost = host()
	online(net)
	seen.append(connects(net, "pc1", "198.51.100.99", 80))
	net.submit(SetNatCommand.new("router5", false))
	seen.append(connects(net, "pc1", "198.51.100.10", 80))
	var codes: Array = []
	for result: Dictionary in seen:
		codes.append(result["code"])
		texts_filled(result, "connection " + str(result["code"]))
		check(not str(result["check"]).is_empty(), "%s says what to check" % result["code"])
		for key: String in ["title", "text", "check", "plain"]:
			check(not (" " + str(result[key]).to_lower()).contains(" ping"), "%s is not about a ping: %s" % [result["code"], result[key]])
	equal(codes, ["NO_IP", "NO_LINK", "HOST_UNREACHABLE", "NO_GATEWAY", "GATEWAY_UNREACHABLE", "NO_ROUTE", "DUPLICATE_IP",
			"HOST_UNREACHABLE", "NO_NAT"], "the codes")
