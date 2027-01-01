class_name ShopHands
extends RefCounted
## What somebody else makes at ours on the day at Barometerboden: the three machines, their own network, the ways in and the lamps. Whoever is asked stands at the server and
## does it by the same commands as the player, through the same checks. What the player has already done stays. What each of these returns is the key of what is said about it.

const JOCKE := "jocke"


static func _act(sim: NetworkSim, command: NetCommand) -> bool:
	return bool(SlipRunner.act(sim, _who(sim), command)["ok"])


static func _who(sim: NetworkSim) -> String:
	var with: String = str(ShopDay.of(sim.firm)["with"])
	return with if with != "" else JOCKE


## Somebody stands in the garage while this is done.
static func _in_garage(sim: NetworkSim, work: Callable) -> void:
	var who: String = _who(sim)
	var was: String = str(sim.people.get(who, ""))
	sim.add_person(who, NetworkSim.GARAGE)
	work.call()
	if was == "":
		sim.remove_person(who)
	else:
		sim.add_person(who, was)


# ---------------------------------------------------------------------------
# The machines

## The managed switch this server hangs on and the port it hangs in, as "switch/9", or "".
static func _managed_port(sim: NetworkSim, host: String) -> String:
	for nic: String in Hosting.NICS[host]:
		var peer: String = sim.peer_of(host + "/" + nic)
		if peer != "" and bool(sim.check_managed(sim.device_of(peer))["ok"]):
			return peer
	return ""


static func _nic_of(sim: NetworkSim, host: String) -> String:
	for nic: String in Hosting.NICS[host]:
		if sim.peer_of(host + "/" + nic) != "" and (_managed_port(sim, host) == "" or sim.peer_of(host + "/" + nic) == _managed_port(sim, host)):
			return nic
	return Hosting.PORT


## The network the three get: a VLAN of their own where the switch can hold one, and otherwise the one the server is on.
static func _net_for(sim: NetworkSim, host: String) -> Dictionary:
	var own: Dictionary = ShopDay.value("own_net")
	if _managed_port(sim, host) != "":
		return {"tag": int(own["tag"]), "router": Ip.parse(str(own["ip"])), "mask": Ip.parse(str(own["mask"])), "first": int(own["first"])}
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	for net: RouterNet in gate.nets if gate != null else []:
		if Ip.network_of(sim.server_address(host), net.mask) == Ip.network_of(net.ip, net.mask):
			return {"tag": 0, "router": net.ip, "mask": net.mask, "first": int(own["first"])}
	return {"tag": 0, "router": Ip.parse(str(own["ip"])), "mask": Ip.parse(str(own["mask"])), "first": int(own["first"])}


static func _free_address(sim: NetworkSim, net: Dictionary) -> int:
	var taken: Array = sim.hosting.machines().map(func(machine: NetworkSim.SimDevice) -> int: return sim.port_address(machine.id + "/" + Hosting.PORT))
	taken.append_array([sim.server_address(NetworkSim.SERVER), sim.server_address(Hosting.SECOND)])
	var out: int = Ip.network_of(int(net["router"]), int(net["mask"])) + int(net["first"])
	while taken.has(out):
		out += 1
	return out


## The machines that are missing, on this server, and started.
static func machines(sim: NetworkSim, host: String) -> String:
	var all_there: Array = [true]
	_in_garage(sim, func() -> void:
		if host == Hosting.SECOND and _nic_of(sim, host) == Hosting.PORT and sim.peer_of(host + "/" + Hosting.PORT) == "":
			_plug_in(sim, host)
		var net: Dictionary = _net_for(sim, host)
		for owner: String in ShopDay.OWNERS:
			var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
			if machine == null:
				var size: Dictionary = ShopDay.value("machines")[owner]
				all_there[0] = _act(sim, CreateMachineCommand.new(ShopDay.words("machine_names")[owner], int(size["memory"]), int(size["disk"]), str(size["system"]), Ip.to_text(_free_address(sim, net)),
						Ip.to_text(int(net["mask"])), Ip.to_text(int(net["router"])), owner, int(net["tag"]), NetworkSim.SENDER, host, _nic_of(sim, host))) and all_there[0]
				machine = ShopDay.machine_of(sim, owner)
			if machine != null and not machine.on:
				all_there[0] = _act(sim, SetMachinePowerCommand.new(machine.id, true)) and all_there[0])
	return "machines" if bool(all_there[0]) else "machines_no_room"


static func _plug_in(sim: NetworkSim, host: String) -> void:
	for device_id: String in sim._device_order:
		if sim.site_of(device_id) == NetworkSim.GARAGE and sim.is_present(device_id) and bool(sim.check_managed(device_id)["ok"]):
			for port_name: String in sim.dev(device_id).port_order:
				if sim.peer_of(device_id + "/" + port_name) == "" and _act(sim, ConnectCableCommand.new(host + "/" + Hosting.PORT, device_id + "/" + port_name)):
					return


# ---------------------------------------------------------------------------
# The ways

## The VLAN through the switch and into the router, a rule for each of the three, and the second address when we have none.
static func ways(sim: NetworkSim) -> String:
	_in_garage(sim, func() -> void:
		for owner: String in ShopDay.OWNERS:
			_own_net(sim, ShopDay.machine_of(sim, owner))
		_second_address(sim)
		for owner: String in ShopDay.OWNERS:
			_door(sim, owner))
	return "ways" if not ShopEnd.has_closed_door(sim) else "ways_not"


static func _own_net(sim: NetworkSim, machine: NetworkSim.SimDevice) -> void:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var own: Dictionary = ShopDay.value("own_net")
	var port: String = sim.peer_of(sim.host_of(machine.id) + "/" + Hosting.nic_of(machine))
	if gate == null or machine.vlan != int(own["tag"]) or port == "" or not bool(sim.check_managed(sim.device_of(port))["ok"]):
		return
	var switch_id: String = sim.device_of(port)
	var tag: int = int(own["tag"])
	if not sim.dev(switch_id).vlans.any(func(vlan: Dictionary) -> bool: return int(vlan["id"]) == tag):
		_act(sim, SetVlanCommand.new(switch_id, tag, str(own["name"])))
	var to_router: String = _port_to(sim, switch_id, gate, sim.port_at(port).vlan)
	for through: String in [port, to_router]:
		if through != "":
			_carry_tag(sim, through, tag)
	if to_router != "" and not gate.nets.any(func(net: RouterNet) -> bool: return net.tag == tag):
		_act(sim, SetRouterNetCommand.new(gate.id, 0, {"name": str(own["name"]), "ip": str(own["ip"]), "mask": str(own["mask"]), "port": sim.port_name_of(sim.peer_of(to_router)), "tag": tag}))
	# A new network reaches every other, and they reach it, until somebody says no.
	for net: RouterNet in gate.nets.filter(func(one: RouterNet) -> bool: return one.tag == tag):
		for other: RouterNet in gate.nets:
			if other != net and (net.reach.has(other.id) or other.reach.has(net.id)):
				_act(sim, SetReachCommand.new(gate.id, net.id, other.id, false))
				_act(sim, SetReachCommand.new(gate.id, other.id, net.id, false))


## The port on the switch where the router hangs: the one that already carries what the server is on, or any.
static func _port_to(sim: NetworkSim, switch_id: String, gate: NetworkSim.SimDevice, vlan: int) -> String:
	var out: String = ""
	for port_name: String in gate.port_order:
		var peer: String = sim.peer_of(gate.id + "/" + port_name)
		if port_name != NetworkSim.WAN and peer != "" and sim.device_of(peer) == switch_id and (out == "" or sim.port_at(peer).vlan == vlan):
			out = peer
	return out


static func _carry_tag(sim: NetworkSim, port_id: String, tag: int) -> void:
	var port: NetworkSim.SimPort = sim.port_at(port_id)
	if port.trunk and (port.allowed.is_empty() or port.allowed.has(tag)):
		return
	var allowed: Array = port.allowed.duplicate() if port.trunk else [port.vlan]
	allowed.append(tag)
	_act(sim, SetPortVlanCommand.new(sim.device_of(port_id), sim.port_name_of(port_id), "trunk", port.vlan, allowed))


static func _second_address(sim: NetworkSim) -> void:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if gate == null or gate.extra_ip >= 0:
		return
	if sim.firm.extra_state() == "none":
		_act(sim, OrderExtraAddressCommand.new())
	_act(sim, SetExtraAddressCommand.new(gate.id, sim.firm.extra_address()))


## A rule for this one, at an address where the port is free. The list is let in from the packing room only.
static func _door(sim: NetworkSim, owner: String) -> void:
	var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var is_list: bool = owner == ShopDay.LIST
	var inside: int = int(ShopDay.value("port"))
	if gate == null or ShopEnd.gets_in(sim, ShopDay.LAPTOP if is_list else str(ShopDay.value("visitor")), machine):
		return
	var port: int = ShopWork.LIST_PORT if is_list else inside
	for outside: int in range(1, IspLines.own_addresses(sim).size() + 1):
		if gate.rules.any(func(rule: Dictionary) -> bool: return int(rule["outside"]) == outside and int(rule["port"]) in [0, port] and str(rule["from"]) == FirewallRule.ANY and str(rule["action"]) == FirewallRule.ALLOW):
			continue
		_act(sim, AddRuleCommand.new(gate.id, {"from": Ip.to_text(ShopDay.old_address()) if is_list else FirewallRule.ANY, "outside": outside, "proto": "tcp", "port": port,
				"to_ip": Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT)), "to_port": inside}))
		return


# ---------------------------------------------------------------------------
# The lamps

## One of the lamps in our window for each of the shops, as far as there are any left.
static func lamps(sim: NetworkSim) -> String:
	_in_garage(sim, func() -> void:
		for owner: String in ShopDay.SHOPS:
			var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
			var free: int = _free_lamp(sim)
			if free == 0 or machine == null or not ShopEnd.lamps_that_see(sim, machine).is_empty():
				continue
			_let_the_lamp_through(sim, machine)
			for to: String in [Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT)), Ip.to_text(sim.name_memory.address(ShopDay.host_name(owner)))]:
				for from: String in [NetworkSim.SERVER, Hosting.SECOND]:
					if ShopEnd.lamps_that_see(sim, machine).is_empty() and _act(sim, SetWatchCommand.new(free, from, to, Watch.TCP, int(ShopDay.value("port")), str(ShopDay.words("lamp_names")[owner]))) \
							and Watch.state_of(sim, free) != Watch.OK:
						Watch.clear(sim, free))
	return "lamps" if ShopDay.SHOPS.size() <= ShopDay.watched(sim).filter(func(owner: String) -> bool: return owner != ShopDay.LIST).size() else "lamps_not"


## The server asks from the network it is on itself. With the three in one of their own the router lets nothing across, so the port of the shops is opened that way,
## and only that one: everybody in the world can ask there already.
static func _let_the_lamp_through(sim: NetworkSim, machine: NetworkSim.SimDevice) -> void:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	var there: RouterNet = _net_with(gate, sim.port_address(machine.id + "/" + Hosting.PORT))
	var here: RouterNet = _net_with(gate, sim.server_address(sim.host_of(machine.id)))
	if here != null and there != null and here != there and not here.reach.has(there.id) and not here.only.has(there.id):
		_act(sim, SetReachPortsCommand.new(gate.id, here.id, there.id, [{"proto": "tcp", "port": int(ShopDay.value("port"))}]))


static func _net_with(gate: NetworkSim.SimDevice, address: int) -> RouterNet:
	for net: RouterNet in gate.nets if gate != null else []:
		if address >= 0 and net.holds(address):
			return net
	return null


static func _free_lamp(sim: NetworkSim) -> int:
	for id: int in range(1, Watch.MOST + 1):
		if Watch.with_id(sim, id).is_empty():
			return id
	return 0


# ---------------------------------------------------------------------------

## What is left after two days Jocke does, in the plain way.
static func rest(sim: NetworkSim) -> void:
	var its: Dictionary = ShopDay.of(sim.firm)
	var with: String = str(its["with"])
	its["with"] = ""  # it is Jocke who stands there
	var host: String = Hosting.SECOND if sim.is_present(Hosting.SECOND) and sim.hosting.is_powered(Hosting.SECOND) else NetworkSim.SERVER
	if not ShopWork.has_machines(sim):
		machines(sim, host)
	if ShopWork.has_machines(sim):
		_right_size(sim)
		ways(sim)
		if ShopEnd.faults(sim).any(func(fault: Dictionary) -> bool: return str(fault["id"]) in ["apart", "apart_pc", "list_open", "shop", "list"]):
			_all_over(sim)
		_point_names(sim)
	its["copy"] = ShopClock.now(sim.firm)
	its["open"] = true
	for one: Dictionary in its["orders"]:
		one["twice"] = false
	if bool(its["old"]["here"]):
		(its["old"] as Dictionary).merge({"open": false, "on": false, "here": false, "emptied": true}, true)
		HomeWork.unplug(sim, ShopDay.PC)
		sim.dev(ShopDay.PC).present = false
	if sim.peer_of(ShopDay.PRINTER + "/eth0") == "":
		ShopWork._plug_printer(sim)
	sim._settle()
	its["with"] = with


static func _right_size(sim: NetworkSim) -> void:
	_in_garage(sim, func() -> void:
		for owner: String in ShopDay.OWNERS:
			var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
			var size: Dictionary = ShopDay.value("machines")[owner]
			if machine.memory < int(size["memory"]) or machine.disk < int(size["disk"]):
				_act(sim, SetMachinePowerCommand.new(machine.id, false))
				_act(sim, SetMachineCommand.new(machine.id, maxi(machine.memory, int(size["memory"])), maxi(machine.disk, int(size["disk"])), Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT)),
						Ip.to_text((machine.ports[Hosting.PORT] as NetworkSim.SimPort).mask), Ip.to_text(machine.gateway), owner))
				_act(sim, SetMachinePowerCommand.new(machine.id, true)))


## New numbers in the network of their own, and new rules for them.
static func _all_over(sim: NetworkSim) -> void:
	_in_garage(sim, func() -> void:
		var gate: NetworkSim.SimDevice = IspLines._gate(sim)
		for owner: String in ShopDay.OWNERS:
			var machine: NetworkSim.SimDevice = ShopDay.machine_of(sim, owner)
			var ip: String = Ip.to_text(sim.port_address(machine.id + "/" + Hosting.PORT))
			for rule: Dictionary in gate.rules.duplicate() if gate != null else []:
				if str(rule["to_ip"]) == ip:
					_act(sim, RemoveRuleCommand.new(gate.id, int(rule["id"])))
			var net: Dictionary = _net_for(sim, sim.host_of(machine.id))
			_act(sim, SetMachineCommand.new(machine.id, machine.memory, machine.disk, Ip.to_text(_free_address(sim, net)), Ip.to_text(int(net["mask"])), Ip.to_text(int(net["router"])), owner, int(net["tag"]))))
	ways(sim)


static func _point_names(sim: NetworkSim) -> void:
	for owner: String in ShopDay.SHOPS:
		for address: int in IspLines.own_addresses(sim):
			if ShopClock.answers(sim, str(ShopDay.value("visitor")), address) == ShopDay.machine_of(sim, owner).id:
				sim.name_memory.change(ShopDay.host_name(owner), ShopClock.now(sim.firm), address)
