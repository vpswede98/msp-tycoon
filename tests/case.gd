extends RefCounted
## Base for the test files: checks that record failures, and short ways to build the
## bench network through the host, the same way the game does.

var failures: PackedStringArray = PackedStringArray()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func equal(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [message, str(expected), str(actual)])


func host(seed_value: int = 1) -> GameHost:
	return GameHost.new(seed_value)


func cable(h: GameHost, a: String, b: String) -> Dictionary:
	return h.submit(ConnectCableCommand.new(a, b))


func pc(h: GameHost, id: String, ip: String, mask: String = "255.255.255.0", gateway: String = "") -> Dictionary:
	return h.submit(SetPcAddressCommand.new(id, ip, mask, gateway))


func router(h: GameHost, port: String, ip: String, mask: String = "255.255.255.0") -> Dictionary:
	return h.submit(SetRouterPortCommand.new(port, ip, mask))


func pc_dns(h: GameHost, id: String, ip: String, gateway: String, dns: String, mask: String = "255.255.255.0") -> Dictionary:
	return h.submit(SetPcAddressCommand.new(id, ip, mask, gateway, dns))


func firm(h: GameHost) -> Dictionary:
	return h.get_state()["firm"] as Dictionary


func device(h: GameHost, id: String) -> Dictionary:
	return h.get_state()["devices"][id] as Dictionary


func cable_in(h: GameHost, port_id: String) -> int:
	return int(device(h, port_id.get_slice("/", 0))["ports"][port_id.get_slice("/", 1)]["cable_id"])


func unplug(h: GameHost, port_id: String) -> Dictionary:
	return h.submit(DisconnectCableCommand.new(cable_in(h, port_id)))


## Go home until tomorrow, or to a given day at the latest.
func end_day(h: GameHost, to_day: int = -1) -> Dictionary:
	return h.submit(EndDayCommand.new(to_day if to_day != -1 else int(firm(h)["day"]) + 1))


## Go home the way the calendar's big button does it: until there is something to do.
func rest(h: GameHost) -> Dictionary:
	return h.submit(EndDayCommand.new())


## Day by day up to a given day, the way a player without anything waiting would.
func days_until(h: GameHost, day: int) -> void:
	while int(firm(h)["day"]) < day:
		end_day(h)


## Skip to the day the next waiting thing happens.
func skip(h: GameHost) -> Dictionary:
	return end_day(h, int(firm(h)["next"]["day"]))


## Order the fibre and skip to the day it is installed.
func fibre(h: GameHost, plan: String = "foretag") -> void:
	check(bool(h.submit(OrderFibreCommand.new(plan))["ok"]), "the fibre order is accepted")
	skip(h)
	equal(firm(h)["fibre"]["state"], "installed", "the fibre is in")


## Order something from the shop, wait for it and unpack it. Returns the order id.
func buy(h: GameHost, item: String = "r5") -> int:
	var reply: Dictionary = h.submit(OrderItemCommand.new(item))
	check(bool(reply["ok"]), "the order for %s is accepted: %s" % [item, str(reply.get("text", ""))])
	var order_id: int = int(reply.get("order_id", -1))
	skip(h)
	check(bool(h.submit(PlaceDeviceCommand.new(order_id))["ok"]), item + " is unpacked")
	return order_id


## The network at the end of "online": both PCs in the big switch, the new router between
## the switch and the fibre box, everything in 192.168.1.0/24 behind 192.168.1.1.
## `mode` is how the router's internet side gets its address: "fixed" types the fixed
## address in, "auto" asks the ISP, "none" leaves it as it came out of the box.
func online(h: GameHost, plan: String = "foretag", mode: String = "fixed", dns: String = "198.51.100.53") -> void:
	fibre(h, plan)
	buy(h, "r5")
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	cable(h, "fibre/lan", "router5/wan")
	cable(h, "router5/lan1", "switch/24")
	check(bool(h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))["ok"]), "the inside address is accepted")
	if mode == "fixed":
		check(bool(internet(h, "203.0.113.58")["ok"]), "the internet side is accepted")
	elif mode == "auto":
		check(bool(h.submit(SetInternetCommand.new("router5", "auto"))["ok"]), "asking the ISP is accepted")
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", dns)
	pc_dns(h, "pc2", "192.168.1.20", "192.168.1.1", dns)


## Type the internet side of the new router in by hand.
func internet(h: GameHost, ip: String, mask: String = "255.255.255.0", gateway: String = "203.0.113.1") -> Dictionary:
	return h.submit(SetInternetCommand.new("router5", "fixed", ip, mask, gateway))


## A command that has to go through. Returns its reply.
## Asked before anybody goes home by the calendar's first button. tests/test_straight_home.gd looks at every evening of the story with it.
static var going_home: Callable = Callable()


func does(h: GameHost, command: NetCommand) -> Dictionary:
	if going_home.is_valid() and command is EndDayCommand and (command as EndDayCommand).to_day == -1:
		going_home.call(h)
	var reply: Dictionary = h.submit(command)
	check(bool(reply["ok"]), "%s was refused: %s %s" % [command.type_name(), reply["code"], reply["text"]])
	return reply


## The server bought, on the tyres, level, on, in the big switch and with an address.
func server(h: GameHost, ip: String = "192.168.1.5", gateway: String = "192.168.1.1") -> void:
	var order_id: int = int(does(h, BuyServerCommand.new())["order_id"])
	skip(h)
	does(h, PlaceDeviceCommand.new(order_id))
	does(h, LevelServerCommand.new())
	does(h, SetPowerCommand.new(true))
	cable(h, "server/eth0", "switch/5")
	does(h, SetServerAddressCommand.new(ip, "255.255.255.0", gateway))


## The server answers, and the next evening Micke is in the garage and has said what he wants.
func micke_here(h: GameHost) -> void:
	server(h)
	equal(ping(h, "pc1", "192.168.1.5")["code"], "OK", "the server answers")
	skip(h)
	equal(firm(h)["visit"]["state"], "here", "Micke is here")
	does(h, NoteSeenCommand.new("micke_talked"))


## Make a machine and start it. Returns its id.
func machine(h: GameHost, name: String = "folkrace", ip: String = "192.168.1.30", memory: int = 256, disk: int = 10,
		gateway: String = "192.168.1.1") -> String:
	var made: Dictionary = does(h, CreateMachineCommand.new(name, memory, disk, "barkbat", ip, "255.255.255.0", gateway))
	var machine_id: String = str(made.get("machine_id", ""))
	does(h, SetMachinePowerCommand.new(machine_id, true))
	return machine_id


## Micke's laptop in the switch and the router handing out addresses.
func dhcp(h: GameHost, first: String = "192.168.1.100", last: String = "192.168.1.150") -> void:
	cable(h, "laptop/eth0", "switch/6")
	does(h, SetDhcpCommand.new("router5", true, first, last))


## Everything up to the evening after Micke went home, with his forum on his machine.
func micke_gone(h: GameHost) -> void:
	micke_here(h)
	dhcp(h)
	machine(h)
	equal(tries(h)[0]["code"], "OK", "Micke gets in from his laptop")
	end_day(h)
	equal(firm(h)["visit"]["state"], "gone", "Micke has gone home")


## A firewall rule that allows a TCP port from anyone to a machine. `more` changes parts of it.
func rule(port: int, to_ip: String = "192.168.1.30", more: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": port, "to_ip": to_ip, "to_port": 0}
	out.merge(more, true)
	return out


## The same, put last in the router's list. Returns its id.
func allow(h: GameHost, port: int, to_ip: String = "192.168.1.30", more: Dictionary = {}) -> int:
	return int(does(h, AddRuleCommand.new("router5", rule(port, to_ip, more))).get("rule_id", -1))


## Rules for SSH and the web page.
func doors(h: GameHost) -> void:
	for port: int in [22, 80]:
		allow(h, port)


func tries(h: GameHost) -> Array:
	return does(h, AskMickeCommand.new()).get("tries", [{"code": ""}]) as Array


func connects(h: GameHost, from: String, target: String, port: int, proto: String = "tcp") -> Dictionary:
	return does(h, ConnectCommand.new(from, target, port, proto)).get("connect", {}) as Dictionary


func hop_keys(hops: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for hop: Variant in hops:
		out.append(str((hop as Dictionary)["key"]))
	return out


## The hop a device made in a path, or {} when it is not in it.
func hop_of(hops: Array, device_id: String) -> Dictionary:
	for hop: Variant in hops:
		if str((hop as Dictionary)["device"]) == device_id:
			return hop as Dictionary
	return {}


## A refused command: the code, the field, and a sentence with nothing left unfilled.
func refused(reply: Dictionary, code: String, label: String, field: String = "") -> void:
	check(not bool(reply["ok"]), label + ": should be refused")
	equal(str(reply.get("code", "")), code, label + ": code")
	equal(str(reply.get("field", "")), field, label + ": field")
	var text: String = str(reply.get("text", ""))
	check(not text.is_empty(), label + ": needs a sentence for the player")
	check(not text.contains("{") and not text.contains("!"), label + ": sentence is not clean: " + text)
	check(text != str(reply.get("code", "")) and text.contains(" "), label + ": sentence is missing from the data: " + text)


## Every text of a result is there and filled in.
func texts_filled(result: Dictionary, label: String) -> void:
	for key: String in ["title", "text", "plain"]:
		check(not str(result[key]).is_empty(), "%s: %s is empty" % [label, key])
	for key: String in ["title", "text", "check", "plain"]:
		check(not str(result[key]).contains("{"), "%s: %s has an unfilled placeholder: %s" % [label, key, str(result[key])])
		check(not str(result[key]).contains("!"), "%s: %s has an exclamation mark" % [label, key])
	for hop: Variant in (result["forward"] as Array) + (result["back"] as Array):
		check(not str((hop as Dictionary)["what"]).contains("{"), label + ": hop text has a placeholder: " + str((hop as Dictionary)["what"]))
		check(not str((hop as Dictionary)["what"]).is_empty(), label + ": hop without a sentence: " + str((hop as Dictionary)["key"]))


func ping(h: GameHost, from: String, target: String) -> Dictionary:
	var reply: Dictionary = h.submit(PingCommand.new(from, target))
	check(bool(reply["ok"]), "ping command was refused: " + str(reply.get("text", "")))
	return reply.get("ping", {}) as Dictionary


## Both PCs and router ETH 0 on the switch, all in 192.168.1.0/24.
func lan(h: GameHost) -> void:
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	cable(h, "router/eth0", "switch/24")
	pc(h, "pc1", "192.168.1.10")
	pc(h, "pc2", "192.168.1.20")
	router(h, "eth0", "192.168.1.1")


## PC-1 behind the switch in 192.168.1.0/24, PC-2 on router ETH 1 in 10.0.0.0/24.
func routed(h: GameHost) -> void:
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "router/eth0", "switch/24")
	cable(h, "pc2/eth0", "router/eth1")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	pc(h, "pc2", "10.0.0.20", "255.255.255.0", "10.0.0.1")
	router(h, "eth0", "192.168.1.1")
	router(h, "eth1", "10.0.0.1")


func devices_in(hops: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for hop: Variant in hops:
		out.append(str((hop as Dictionary)["device"]))
	return out
