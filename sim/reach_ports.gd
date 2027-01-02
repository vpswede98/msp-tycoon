class_name ReachPorts
extends RefCounted
## Only some ports from one network to another in a router with several. It is kept in RouterNet.only, beside `reach`.
##
## `reach` alone says everything or nothing. A list of ports says these and nothing else, also when `reach` would let everything through.
## It is asked when something begins to go from one network to another. An answer to what a router has seen begin comes back whatever the list
## says, and one it has not seen begin does not. The order of the list means nothing: every line lets something in, and all else is stopped.

const PING := "ping"
## What a question to a name server is.
const NAMES := {"proto": "udp", "port": 53}


## `ports` is [{"proto": "tcp" or "udp", "port"}]. [] takes it away, so that `reach` alone says what gets through.
static func check(sim: NetworkSim, device_id: String, from_id: int, to_id: int, ports: Array) -> Dictionary:
	var why: Dictionary = sim.why_no_port_lists()
	if not why.is_empty():
		return why
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return NetCommand.refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	var router: NetworkSim.SimDevice = sim.dev(device_id)
	if from_id == to_id or sim.net_of(router, from_id) == null or sim.net_of(router, to_id) == null:
		return NetCommand.refuse("UNKNOWN_NET", sim.error_text("PORTS_NOT_NETS", {"device": router.name}))
	if not _is_list(ports):
		return NetCommand.refuse("BAD_PORT", sim.error_text("PORTS_BAD", {"max": int(Care.value("reach_ports_max"))}), "ports")
	return NetCommand.accept()


static func apply(sim: NetworkSim, device_id: String, from_id: int, to_id: int, ports: Array) -> Dictionary:
	var net: RouterNet = sim.net_of(sim.dev(device_id), from_id)
	net.only.erase(to_id)
	if not ports.is_empty():
		net.only[to_id] = tidy(ports)
	return {}


## The ports as they are kept: whole numbers, and nothing twice.
static func tidy(ports: Array) -> Array:
	var out: Array = []
	for one: Dictionary in ports:
		var kept: Dictionary = {"proto": str(one["proto"]), "port": int(one["port"])}
		if not out.has(kept):
			out.append(kept)
	return out


static func _is_list(ports: Array) -> bool:
	return ports.size() <= int(Care.value("reach_ports_max")) and ports.all(_is_port)


static func _is_port(one: Variant) -> bool:
	return one is Dictionary and (one as Dictionary).size() == 2 and str((one as Dictionary).get("proto", "")) in ["tcp", "udp"] and NetCommand._is_like((one as Dictionary).get("port", null), 1) \
			and int(one["port"]) >= 1 and int(one["port"]) <= 65535


## The lists of a router in a save. All its networks have to be there already. False when no command could have made them.
static func load_nets(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Array) -> bool:
	for place: int in device.nets.size():
		if not (saved[place] as Dictionary).has("only"):
			continue
		var lists: Variant = saved[place]["only"]
		if not sim.why_no_port_lists().is_empty() or not lists is Dictionary or (lists as Dictionary).is_empty():
			return false
		for key: Variant in lists as Dictionary:
			var to_id: int = FirewallRule.whole(key)
			if to_id == device.nets[place].id or sim.net_of(device, to_id) == null or device.nets[place].only.has(to_id):
				return false
			var ports: Variant = lists[key]
			if not ports is Array or (ports as Array).is_empty() or not _is_list(ports) or tidy(ports).size() != (ports as Array).size():
				return false
			device.nets[place].only[to_id] = tidy(ports)
	return true


# ---------------------------------------------------------------------------
# What the walk asks

## Whether a router passes this on from one of its networks to another when it has not seen it begin. Returns {} when it does. Otherwise
## {"variant", "values"} for the words: "port" when it is a port that is not on the list, "ping" for a ping, which has none, and "" when nothing may pass
## at all or it is an answer.
##
## `what` is as in Walk: "ping", "question" to a name server, or "connection". A connection without a port stands for anything at all, so then one
## open port is enough.
static func stops(sim: NetworkSim, from: RouterNet, to: RouterNet, what: String, returning: bool, connection: Dictionary) -> Dictionary:
	if not from.only.has(to.id):
		return {} if from.reach.has(to.id) else {"variant": "", "values": {}}
	if returning:
		return {"variant": "", "values": {}}
	var asked: Dictionary = {}
	match what:
		PING:
			return {"variant": PING, "values": {"ports": ports_text(sim, from.only[to.id])}}
		"question":
			asked = NAMES
		_:
			if connection.is_empty():
				return {}
			asked = {"proto": str(connection["proto"]), "port": int(connection["at_port"])}
	if (from.only[to.id] as Array).has(asked):
		return {}
	return {"variant": "port", "values": {"ports": ports_text(sim, from.only[to.id]), "asked": TraceWords._door_text(sim, str(asked["proto"]), int(asked["port"]))}}


## "TCP port 104 (X-ray pictures) and UDP port 53"
static func ports_text(sim: NetworkSim, ports: Array) -> String:
	var names: Array = ports.map(func(one: Dictionary) -> String: return TraceWords._door_text(sim, str(one["proto"]), int(one["port"])))
	if names.size() < 2:
		return "".join(PackedStringArray(names))
	return ", ".join(PackedStringArray(names.slice(0, -1))) + " and " + str(names[-1])


## The list that something from this device to this address gets through by. [] when it does not get there, or no list was asked on the way.
static func let_through(sim: NetworkSim, from: String, address: int) -> Array:
	var own: int = SiteCheck._address(sim.dev(from))
	if own < 0 or address < 0 or not _has_lists(sim):
		return []
	var started: Array[String] = []
	if str(sim._walk(from, own, address, "connection", false, [], started)["code"]) != "OK":
		return []
	for passed: String in started:
		var router: NetworkSim.SimDevice = sim.dev(passed.get_slice(" ", 0))
		var list: Array = sim.net_of(router, passed.get_slice(" ", 1).to_int()).only.get(passed.get_slice(" ", 2).to_int(), [])
		if not list.is_empty():
			return list
	return []


static func _has_lists(sim: NetworkSim) -> bool:
	return Array(sim._device_order).any(func(id: String) -> bool: return sim.dev(id).nets.any(func(net: RouterNet) -> bool: return not net.only.is_empty()))
