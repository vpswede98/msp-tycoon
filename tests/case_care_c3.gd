extends "res://tests/case_care_c2.gd"
## Base for the tests of what comes after the Monday. at("lamp") and at("watched") give a host on the evening that has just come, with what came
## before it done. Everything up to at("monday") is as before.

const LAST: PackedStringArray = ["lamp", "watched"]


func opened(who: String = "nobody") -> void:
	super(who)
	Care.forced_c3 = 1


func at(evening: Variant, who: String = "nobody") -> GameHost:
	if not LAST.has(str(evening)):
		return super(evening, who)
	opened(who)
	var key: String = "%s_%s" % [who, evening]
	if not _kept.has(key):
		var h: GameHost = at("monday" if str(evening) == "lamp" else "lamp", who)
		if str(evening) == "lamp":
			finish_monday(h)
		else:
			finish_lamp(h)
		come_to(h, str(evening))
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % evening)
	return out


func finish_monday(h: GameHost) -> void:
	go(h, "clinic")
	say(h, "eva", "monday/mail")
	check(care_of(h).is_done("monday"), "Eva has been answered")


## The lamp hangs in the window, and its first lamp shows whether the clinic's router answers.
func finish_lamp(h: GameHost) -> void:
	watch(h, 1, clinic_ip(h), "clinic")
	hang(h)
	equal(Watch.state_of(h._sim, 1), Watch.OK, "the clinic answers: %s" % str(Watch.look(h._sim)))
	check(care_of(h).is_done("lamp"), "the lamp shows the clinic")


func hang(h: GameHost) -> void:
	go(h, "office")
	does(h, HangLampCommand.new())


## A watch set at PC-1. With a port it tries that, and otherwise it pings.
func watch(h: GameHost, id: int, to: String, label: String = "", port: int = 0, from: String = "server") -> void:
	go(h, "garage")
	does(h, SetWatchCommand.new(id, from, to, "tcp" if port > 0 else "ping", port, label))


func clinic_ip(h: GameHost) -> String:
	return Ip.to_text(CareDoor.clinic_address(h._sim))


## The new server out of its box and switched on, without the days it takes to come.
func second(h: GameHost) -> void:
	h._sim.dev("server2").present = true
	h._sim._settle()
	h._sim.after_command("place_device")
	does(h, SetPowerCommand.new(true, "server2"))


## A cable from one of its ports to a free one in the big switch, in the same VLAN as this port there is. Returns that port.
func into_switch(h: GameHost, nic: String, like: String) -> String:
	var big: NetworkSim.SimDevice = h._sim.dev("switch")
	var beside: NetworkSim.SimPort = big.ports[h._sim.port_name_of(h._sim.peer_of(like))]
	for port_name: String in big.port_order:
		if (big.ports[port_name] as NetworkSim.SimPort).cable_id < 0:
			if big.managed:
				does(h, SetPortVlanCommand.new("switch", port_name, "access", beside.vlan))
			check(bool(cable(h, "server2/" + nic, "switch/" + port_name)["ok"]), "%s goes in port %s" % [nic, port_name])
			return port_name
	check(false, "the switch is full")
	return ""


## A machine on the new server, running.
func on_second(h: GameHost, name: String, ip: String, gateway: String, nic: String = "eth0", vlan: int = 0, customer: String = "") -> String:
	var id: String = str(does(h, CreateMachineCommand.new(name, 256, 20, "barkbat", ip, "255.255.255.0", gateway, customer, vlan, NetworkSim.SENDER, "server2", nic)).get("machine_id", ""))
	h._sim.set_machine_power(id, true)
	h._sim.after_command("set_machine_power")
	return id
