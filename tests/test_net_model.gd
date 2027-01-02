extends "res://tests/case_firm.gd"
## Random networks, made with a fixed seed, where the engine has to agree with a second way of
## working it out. The model below does not follow a packet port by port. It writes down every
## step a frame can take between two ports as a list, lets that run until nothing new is
## reached, and then only asks who heard it and what the masks say. The list itself is held
## against a third way: every cable is painted once for each tag, and the switches run the
## colours together. That one knows nothing of the one thing that only works one way, a tag
## with the number of a trunk's native VLAN.

const SETUPS := 100
const PCS: PackedStringArray = ["pc1", "pc2"]
const VMS: PackedStringArray = ["vm1", "vm2", "vm3"]
const PREFIXES: Array[int] = [8, 16, 20, 24, 24, 24, 25, 28]
const TAGS: Array[int] = [0, 10, 20, 30]

## The model knows nothing of rings of cables: in the two big runs they are not counted. What they change has a run of its own, the last one here.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1


var _rng := RandomNumberGenerator.new()
var _colour: Dictionary = {}
var _steps: Dictionary = {}  # "in port:tag" -> what goes out of the same device for it
var _heard: Dictionary = {}  # who -> everything that comes in somewhere when they send


func _one(from: Array) -> Variant:
	return from[_rng.randi_range(0, from.size() - 1)]


func _try(sim: NetworkSim, command: NetCommand) -> bool:
	if not bool(command.validate(sim)["ok"]):
		return false
	command.apply(sim)
	return true


## An address in one of a few places, so that things often land beside each other.
func _some_ip() -> int:
	return Ip.parse("%s.%d" % [_one(["192.168.1", "192.168.1", "192.168.2", "10.0.0", "10.0.1"]), _one([1, 2, 5, 9, 10, 17, 30, 127, 128, 129])])


## With `close` everybody gets numbers of the first network, and it is the cables, the VLANs and
## the tags that decide.
func _shuffle(sim: NetworkSim, close: bool = false) -> void:
	for cable_id: Variant in sim._cables.keys():
		if str(sim._cables[cable_id]["a"]) != "fibre/lan" and str(sim._cables[cable_id]["b"]) != "fibre/lan":
			sim.disconnect_cable(int(cable_id))
	for id: int in [10, 20, 30]:
		_try(sim, SetVlanCommand.new("switch", id))
	var sockets: Array = ["switch/1", "switch/2", "switch/3", "switch/4", "switch/5", "switch/6", "switch8/1", "switch8/2", "switch8/3",
			"router5/lan1", "router5/lan2", "router5/lan3", "router5/lan4"]
	for host_port: String in ["pc1/eth0", "pc2/eth0", "server/eth0"]:
		_try(sim, ConnectCableCommand.new(host_port, _one(sockets)))
	for number: int in 4:
		_try(sim, ConnectCableCommand.new(_one(sockets), _one(sockets)))
	for number: int in range(1, 7):
		var native: int = _one([1, 1, 10, 20, 30])
		_try(sim, SetPortVlanCommand.new("switch", str(number), "trunk" if _rng.randf() < 0.4 else "access", native,
				[10, 20, 30].filter(func(id: int) -> bool: return id != native and _rng.randf() < 0.7)))
	for net: Dictionary in sim.get_state()["devices"]["router5"]["nets"]:
		_try(sim, RemoveRouterNetCommand.new("router5", int(net["id"])))
	_try(sim, SetRouterLanCommand.new("router5", _one(["192.168.1.1", "192.168.1.5", "10.0.0.1"]), Ip.to_text(Ip.mask_from_prefix(_one(PREFIXES)))))
	for number: int in 3:
		_try(sim, SetRouterNetCommand.new("router5", 0, net_of(Ip.to_text(_some_ip()), "lan%d" % _rng.randi_range(1, 4), _one(TAGS), "",
				Ip.to_text(Ip.mask_from_prefix(_one(PREFIXES))))))
	var nets: Array = sim._devices["router5"].nets
	for from: RouterNet in nets:
		for to: RouterNet in nets:
			_try(sim, SetReachCommand.new("router5", from.id, to.id, _rng.randf() < 0.7))
	for id: String in ["pc1", "pc2", "server", "vm1", "vm2", "vm3"]:
		var home: RouterNet = _one(nets) if not close else nets[0]
		var ip: int = Ip.network_of(home.ip, home.mask) + _rng.randi_range(1, 12) if close or _rng.randf() < 0.75 else _some_ip()
		var mask: int = home.mask if close or _rng.randf() < 0.75 else Ip.mask_from_prefix(_one(PREFIXES))
		var gateway: int = home.ip if _rng.randf() < 0.85 else -1
		var device_now: NetworkSim.SimDevice = sim.dev(id)
		device_now.ports["eth0"].ip = ip
		device_now.ports["eth0"].mask = mask
		device_now.gateway = gateway if gateway != ip else -1
		device_now.on = true
		if id.begins_with("vm"):
			device_now.vlan = _one(TAGS)
			if close and sim.peer_of("server/eth0").begins_with("switch/") and _rng.randf() < 0.3:
				device_now.vlan = sim.port_at(sim.peer_of("server/eth0")).vlan
	sim._settle()


# --- the other way of working it out ---

func _find(node: String) -> String:
	while str(_colour.get(node, node)) != node:
		node = str(_colour[node])
	return node


func _join(nodes: Array) -> void:
	for node: String in nodes:
		_colour[_find(node)] = _find(str(nodes[0]))


## What a port is painted: its cable and a tag. A port without a cable is alone.
func _paint(sim: NetworkSim, port_id: String, tag: int) -> String:
	var cable_id: int = sim.port_at(port_id).cable_id
	return "%s:%d" % [port_id if cable_id < 0 else "cable%d" % cable_id, tag]


func _paint_all(sim: NetworkSim) -> void:
	_colour = {}
	var big: NetworkSim.SimDevice = sim.dev("switch")
	for known: Dictionary in big.vlans:
		var id: int = int(known["id"])
		var members: Array = []
		for port_name: String in big.port_order:
			var port: NetworkSim.SimPort = big.ports[port_name]
			if port.vlan == id:
				members.append(_paint(sim, "switch/" + port_name, 0))
			elif port.trunk and port.allowed.has(id):
				members.append(_paint(sim, "switch/" + port_name, id))
		if not members.is_empty():
			_join(members)
	for tag: int in TAGS:
		_join(_small(sim, tag))
	var taken: Array = []
	for net: RouterNet in sim.dev("router5").nets:
		if net.id != 1 and net.tag == 0:
			taken.append(net.port)
	var left: Array = ["lan1", "lan2", "lan3", "lan4"].filter(func(name: String) -> bool: return not taken.has(name))
	if not left.is_empty():
		_join(left.map(func(name: String) -> String: return _paint(sim, "router5/" + name, 0)))


func _small(sim: NetworkSim, tag: int) -> Array:
	var out: Array = []
	for port_name: String in sim.dev("switch8").port_order:
		out.append(_paint(sim, "switch8/" + port_name, tag))
	return out


## Every step a frame can take inside a device, from the port and tag it comes in with to those
## it goes out with. `one_way` is whether a trunk takes in the tag it never sends.
func _write_steps(sim: NetworkSim, one_way: bool) -> void:
	_steps = {}
	var big: NetworkSim.SimDevice = sim.dev("switch")
	for in_name: String in big.port_order:
		for tag: int in [0, 1, 10, 20, 30]:
			var from: NetworkSim.SimPort = big.ports[in_name]
			var vlan: int = from.vlan if tag == 0 else (tag if from.trunk and (from.allowed.has(tag) or (one_way and tag == from.vlan)) else -1)
			var out: Array = []
			for out_name: String in big.port_order:
				var to: NetworkSim.SimPort = big.ports[out_name]
				if out_name != in_name and vlan > 0 and (to.vlan == vlan or (to.trunk and to.allowed.has(vlan))):
					out.append("switch/%s:%d" % [out_name, 0 if to.vlan == vlan else vlan])
			_steps["switch/%s:%d" % [in_name, tag]] = out
	var small: Array = Array(sim.dev("switch8").port_order).map(func(name: String) -> String: return "switch8/" + name)
	var first: Array = _first_ports(sim).map(func(name: String) -> String: return "router5/" + name)
	for tag: int in [0, 1, 10, 20, 30]:
		for group: Array in [small, first if tag == 0 else []]:
			for port_id: String in group:
				_steps["%s:%d" % [port_id, tag]] = group.filter(func(other: String) -> bool: return other != port_id).map(func(other: String) -> String: return "%s:%d" % [other, tag])


## The LAN ports the first network has.
func _first_ports(sim: NetworkSim) -> Array:
	return ["lan1", "lan2", "lan3", "lan4"].filter(func(name: String) -> bool:
		return not sim.dev("router5").nets.any(func(other: RouterNet) -> bool: return other.port == name and other.tag == 0))


func _run(sim: NetworkSim, people: Array[Dictionary]) -> void:
	_heard = {}
	for one: Dictionary in people:
		var came: Dictionary = {}
		var going: Array = (one["doors"] as Array).duplicate()
		while not going.is_empty():
			var out: String = going.pop_back()
			var peer: String = sim.peer_of(out.get_slice(":", 0))
			var at: String = "%s:%s" % [peer, out.get_slice(":", 1)]
			if peer != "" and not came.has(at):
				came[at] = true
				going.append_array(_steps.get(at, []))
		_heard[_key(one)] = came


func _key(one: Dictionary) -> String:
	return "%s %s" % [one["who"], one["ip"]]


## True when what `one` sends is heard by `other`.
func _hears(one: Dictionary, other: Dictionary) -> bool:
	if _on_server(one) and _on_server(other) and one["doors"] == other["doors"]:
		return true
	return (other["doors"] as Array).any(func(door: String) -> bool: return (_heard[_key(one)] as Dictionary).has(door))


func _on_server(one: Dictionary) -> bool:
	return str(one["who"]) == "server" or str(one["who"]).begins_with("vm")


## Everybody with an address: {"who", "ip", "mask", "gateway", "colour", "doors", "net"}.
func _people(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in ["pc1", "pc2", "server", "vm1", "vm2", "vm3"]:
		var one: NetworkSim.SimDevice = sim.dev(id)
		var socket: String = "server/eth0" if id.begins_with("vm") else id + "/eth0"
		out.append({"who": id, "ip": one.ports["eth0"].ip, "mask": one.ports["eth0"].mask, "gateway": one.gateway,
				"colour": _find(_paint(sim, socket, one.vlan)), "doors": ["%s:%d" % [socket, one.vlan]], "net": null})
	for net: RouterNet in sim.dev("router5").nets:
		var own: String = "nowhere"
		if net.id != 1:
			own = _paint(sim, "router5/" + net.port, net.tag)
		else:
			for port_name: String in ["lan1", "lan2", "lan3", "lan4"]:
				if not sim.dev("router5").nets.any(func(other: RouterNet) -> bool: return other.port == port_name and other.tag == 0):
					own = _paint(sim, "router5/" + port_name, 0)
		var ports: Array = [net.port] if net.id != 1 else _first_ports(sim)
		out.append({"who": "router5", "ip": net.ip, "mask": net.mask, "gateway": -1, "colour": _find(own), "net": net,
				"doors": ports.map(func(name: String) -> String: return "router5/%s:%d" % [name, net.tag])})
	return out


func _same(a: int, b: int, mask: int) -> bool:
	return (a & mask) == (b & mask)


## The first or the last number under this mask. Nobody can be called by those.
func _means_everybody(ip: int, mask: int) -> bool:
	var rest: int = ip & (~mask & 0xFFFFFFFF)
	return rest == 0 or rest == (~mask & 0xFFFFFFFF)


## One way. Returns who it arrives at, or "". `opened` holds the pairs of networks the router
## has seen something start between.
func _carry(people: Array[Dictionary], start: Dictionary, to: int, opened: Array, back: bool) -> String:
	var asked: int = to
	if start["net"] == null and not _same(int(start["ip"]), to, int(start["mask"])):
		asked = int(start["gateway"])
	if asked < 0 or (start["net"] == null and asked == to and _same(int(start["ip"]), to, int(start["mask"])) and _means_everybody(to, int(start["mask"]))):
		return ""
	var here: Array[Dictionary] = []
	if start["net"] == null:
		here = people.filter(func(one: Dictionary) -> bool: return one != start and _hears(start, one) and int(one["ip"]) == asked)
		if here.size() != 1:
			return ""
		if asked == to:
			return here[0]["who"]
		if here[0]["net"] == null:
			return ""
	var router_nets: Array[Dictionary] = people.filter(func(one: Dictionary) -> bool: return one["net"] != null)
	if router_nets.any(func(one: Dictionary) -> bool: return int(one["ip"]) == to):
		return "router5"
	var into: Array[Dictionary] = router_nets.filter(func(one: Dictionary) -> bool: return _same(int(one["ip"]), to, int(one["mask"])))
	if into.is_empty() or _means_everybody(to, int(into[0]["mask"])):
		return ""  # or out on the internet, where nobody carries a private address
	if not here.is_empty() and here[0] != into[0]:
		var pair: Array = [here[0]["net"].id, into[0]["net"].id]
		if not here[0]["net"].reach.has(pair[1]) and not (back and opened.has([pair[1], pair[0]])):
			return ""
		opened.append(pair)
	var there: Array[Dictionary] = people.filter(func(one: Dictionary) -> bool: return one != into[0] and _hears(into[0], one) and int(one["ip"]) == to)
	return str(there[0]["who"]) if there.size() == 1 else ""


## How far a ping gets: "" when it never arrives, "there", or "back".
func _model_ping(people: Array[Dictionary], from: String, to: int) -> String:
	var start: Dictionary = people.filter(func(one: Dictionary) -> bool: return one["who"] == from)[0]
	if int(start["ip"]) == to:
		return "back"
	if people.any(func(one: Dictionary) -> bool: return one != start and _hears(start, one) and _hears(one, start) and int(one["ip"]) == int(start["ip"])):
		return ""
	var opened: Array = []
	var end: String = _carry(people, start, to, opened, false)
	if end == "":
		return ""
	var other: Dictionary = people.filter(func(one: Dictionary) -> bool: return one["who"] == end and (end != "router5" or int(one["ip"]) == to))[0]
	return "back" if _carry(people, other, int(start["ip"]), opened, true) == from else "there"


func test_the_engine_agrees_with_another_way_of_working_it_out() -> void:
	Rings.forced = 0
	var h: GameHost = at("zeb")
	buy(h, "s8")
	new_boxes(h)
	var sim: NetworkSim = h._sim
	_rng.seed = 5
	var seen: Dictionary = {}
	for setup: int in SETUPS:
		_shuffle(sim, setup % 2 == 0)
		_paint_all(sim)
		var people: Array[Dictionary] = _people(sim)
		_write_steps(sim, false)
		_run(sim, people)
		for one: Dictionary in people:
			for other: Dictionary in people:
				equal(_hears(one, other) or one == other, one["colour"] == other["colour"], "setup %d, %s and %s share a wire" % [setup, _key(one), _key(other)])
		_write_steps(sim, true)
		_run(sim, people)
		for from: String in Array(PCS) + Array(VMS):
			for target: Dictionary in people:
				var result: Dictionary = sim._blank_result(from, Ip.to_text(int(target["ip"])))
				var values: Dictionary = sim._start_values(from, Ip.to_text(int(target["ip"])))
				var sent: Dictionary = sim._exchange(result, values, from, int(target["ip"]), "ping", "reply")
				sim._finish(result, str(sent["code"]), str(sent["fail_device"]), str(sent["fail_port"]), values, str(sent["variant"]), false)
				var key: String = "%s_%s" % [sent["code"], sent["variant"]]
				seen[key] = int(seen.get(key, 0)) + 1
				equal("back" if str(sent["code"]) == "OK" else ("" if (result["back"] as Array).is_empty() else "there"), _model_ping(people, from, int(target["ip"])),
						"setup %d, %s to %s (%s): %s" % [setup, from, Ip.to_text(int(target["ip"])), target["who"], key])
				texts_filled(result, "setup %d, %s" % [setup, key])
				if failures.size() > 5:
					return
	for key: String in ["OK_", "VLAN_MISMATCH_", "VLAN_MISMATCH_machine", "BLOCKED_BETWEEN_NETWORKS_", "VLAN_MISMATCH_from_tag", "NO_RETURN_ROUTE_", "NO_RETURN_ROUTE_no_home", "NO_RETURN_ROUTE_stopped", "NO_GATEWAY_"]:
		check(int(seen.get(key, 0)) >= 2, "%s came up often enough: %s" % [key, str(seen)])


## A switch with VLANs that nobody has touched is the old switch, whatever is plugged in.
func test_untouched_new_boxes_are_the_old_ones() -> void:
	Rings.forced = 0  # the one thing that is not the same: a switch with settings shuts a port that makes a ring
	var h: GameHost = at("zeb")
	buy(h, "s8")
	var sim: NetworkSim = h._sim
	_rng.seed = 7
	for setup: int in 25:
		sim._become(sim.dev("switch"), "s24")
		sim._become(sim.dev("router5"), "r5")
		_shuffle(sim)
		for id: String in VMS:
			sim.dev(id).vlan = 0
		var before: Array = _all_pings(sim)
		sim._become(sim.dev("switch"), "s24v")
		sim._become(sim.dev("router5"), "r8")
		equal(_all_pings(sim), before, "setup %d" % setup)


## Counting rings changes nothing where no cable makes one, and where it says that something goes round there is one. Whether there is one is worked out here
## by joining the boxes cable by cable: a cable between two that are joined already closes a ring.
func test_rings_are_only_found_where_there_are_some() -> void:
	var h: GameHost = at("zeb")
	buy(h, "s8")
	new_boxes(h)
	var sim: NetworkSim = h._sim
	_rng.seed = 9
	var count: Dictionary = {"open": 0, "ring": 0, "loop": 0}
	for setup: int in 60:
		_shuffle(sim, setup % 2 == 0)
		if setup % 4 > 1:
			for vlan: int in [1, 10, 20, 30]:
				_try(sim, SetSpanningTreeCommand.new("switch", vlan, false))
		var ring: bool = _has_ring(sim)
		count["ring" if ring else "open"] += 1
		Rings.forced = 0
		sim._settle()
		var without: Array = _all_pings(sim)
		Rings.forced = 1
		sim._settle()
		var with: Array = _all_pings(sim)
		if not ring:
			equal(with, without, "setup %d has no ring" % setup)
		var loops: int = with.filter(func(one: Variant) -> bool: return one is Dictionary and str(one["code"]) == "LOOP").size()
		check(loops == 0 or ring, "setup %d: nothing can go round" % setup)
		count["loop"] += 1 if loops > 0 else 0
	for key: String in count:
		check(int(count[key]) >= 3, "%s came up often enough: %s" % [key, count])


func _has_ring(sim: NetworkSim) -> bool:
	_colour = {}
	for cable: Dictionary in sim._cables.values():
		var ends: Array = [str(cable["a"]).get_slice("/", 0), str(cable["b"]).get_slice("/", 0)]
		if not ends.all(func(id: String) -> bool: return id in ["switch", "switch8", "router5"]):
			continue
		if _find(ends[0]) == _find(ends[1]):
			return true
		_join(ends)
	return false


func _all_pings(sim: NetworkSim) -> Array:
	var out: Array = []
	for from: String in Array(PCS) + Array(VMS):
		for to: String in ["pc1", "pc2", "server", "vm1", "vm2", "router5"]:
			var result: Dictionary = sim._blank_result(from, "")
			out.append(sim._exchange(result, sim._start_values(from, ""), from, sim.dev(to).ports[sim.dev(to).port_order[-1]].ip, "ping", "reply"))
			out.append([result["forward"], result["back"], result["cables_forward"], result["cables_back"]])
	return out
