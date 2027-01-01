class_name LabDhcp
extends RefCounted
## Who gives a computer its address on a sheet, and why nobody does.
##
## A question for an address is for everybody on the asker's own network. A router there answers it from its own network's range, a server from
## the range that its own address is in. A router that has been told of a server passes the question on to it, with the address it has itself on
## the asker's network. The server chooses the range by that address and sends its answer back there, so it needs a way to it.

const SERVICE := "addresses"
const NAME_MOST := 24
const SPARED_MOST := 16
const PORT := 67
## Where a computer that is given nothing takes an address by itself, and what of it can be used: 169.254.1.0 to 169.254.254.255.
const NEAR := 0xA9FE0000
const NEAR_MASK := 0xFFFF0000
const NEAR_COUNT := 65024


## True when this one hands out addresses from ranges of its own.
static func is_giver(sim: LabSim, id: String) -> bool:
	if sim.device_kind(id) == "nat_router":
		return sim.pools.has(id) or sim.dev(id).nets.any(func(net: RouterNet) -> bool: return net.dhcp_on)
	return sim.serves.has(id) and (sim.serves[id]["services"] as Array).has(SERVICE)


## The range for the network that this address is on, or null.
static func pool_for(sim: LabSim, id: String, address: int) -> LabPool:
	for pool: LabPool in sim.pools.get(id, []):
		if pool.holds(address):
			return pool
	return null


static func is_near(address: int) -> bool:
	return address >= 0 and (address & NEAR_MASK) == NEAR


## Everybody who hears this port ask for an address, the nearest first: {"net": what they give from, or null, "router": who gives, "fault": why
## they give nothing, "values"}.
static func offers(sim: LabSim, device: NetworkSim.SimDevice, port_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in Wires.segment(sim, device, port_name):
		var id: String = str(entry["device"])
		if id == device.id or not Wires.hears_back(sim, device, port_name, null, entry):
			continue
		var other: NetworkSim.SimDevice = sim._dev(id)
		if int(entry["net"]) > 0:
			var net: RouterNet = sim.net_of(other, int(entry["net"]))
			var barred: Dictionary = LabAcl.stops_asking(sim, other, net) if net.dhcp_on or (net.ip >= 0 and (net.relay >= 0 or pool_for(sim, id, net.ip) != null)) else {}
			if not barred.is_empty():
				out.append({"net": null, "router": other, "fault": "barred", "values": (barred["values"] as Dictionary).merged({"router": other.name})})
			elif net.dhcp_on:
				out.append({"net": net, "router": other, "fault": "", "values": {}})
			elif net.ip >= 0 and pool_for(sim, id, net.ip) != null:
				out.append({"net": pool_for(sim, id, net.ip), "router": other, "fault": "", "values": {}})
			elif net.relay >= 0 and net.ip >= 0:
				out.append(sim.relayed(other, net))
		elif is_giver(sim, id) and other.kind != "nat_router" and str(entry["port"]) == sim.own_port(other) and sim._is_awake(id):
			var address: int = (other.ports[sim.own_port(other)] as NetworkSim.SimPort).ip
			var pool: LabPool = pool_for(sim, id, address)
			out.append({"net": pool, "router": other, "fault": "" if pool != null else "server_bare" if address < 0 else "server_no_range",
					"values": {"other": other.name, "network": Ip.range_text(address, (other.ports[sim.own_port(other)] as NetworkSim.SimPort).mask) if address >= 0 else ""}})
	return out


## What comes of a question that this router passes on from this network. `to` is where it would pass it on to, when that is not what it is set to.
static func relay(sim: LabSim, router: NetworkSim.SimDevice, net: RouterNet, to: int = -1) -> Dictionary:
	to = to if to >= 0 else net.relay
	var values: Dictionary = {"router": router.name, "relay_to": Ip.to_text(to), "asks_as": Ip.to_text(net.ip), "network": net.range_text()}
	var out: Dictionary = {"net": null, "router": router, "fault": "", "values": values}
	var connection: Dictionary = {"proto": "udp", "port": PORT, "at_port": PORT, "forwarded": []}
	var started: Array[String] = []
	var there: Dictionary = Walk._walk(sim, router.id, net.ip, to, "question", false, [] as Array[Dictionary], started, connection)
	if str(there["code"]) != "OK":
		out["fault"] = "relay_lost"
		_note_stop(there, values)
		return out
	var server: NetworkSim.SimDevice = sim._dev(str(there["end_device"]))
	values["other"] = server.name
	if server.id == router.id or server.outside or not is_giver(sim, server.id):
		out["fault"] = "relay_nobody"
		return out
	out["router"] = server
	var pool: LabPool = pool_for(sim, server.id, net.ip)
	if pool == null:
		out["fault"] = "relay_no_range"
		return out
	var back: Dictionary = Walk._walk(sim, server.id, to, net.ip, "answer", true, [] as Array[Dictionary], started, connection)
	if str(back["code"]) != "OK" or str(back["end_device"]) != router.id:
		out["fault"] = "relay_no_way_back"
		_note_stop(back, values)
		return out
	out["net"] = pool
	return out


static func _note_stop(walked: Dictionary, values: Dictionary) -> void:
	var hops: Array = walked["hops"]
	values["at"] = str(hops[-1]["name"]) if not hops.is_empty() else values["router"]
	values["why"] = str(hops[-1]["what"]) if not hops.is_empty() else ""


## An address in this range that nobody has been lent and that nothing on the asker's own network uses, or -1. The asker calls out for an
## address before it takes it, and says no to one that somebody answers for.
static func free_address(sim: LabSim, giver: RouterNet, asker: NetworkSim.SimDevice, port_name: String) -> int:
	var taken: Dictionary = {}
	for held: int in giver.leases.values():
		taken[held] = true
	for entry: Dictionary in Wires.segment(sim, asker, port_name):
		var other: NetworkSim.SimDevice = sim._dev(str(entry["device"]))
		if other.id == asker.id or not sim._is_awake(other.id):
			continue
		if sim.lent.has(other.id):
			taken[sim.lent[other.id]["ip"]] = true
		taken[sim.net_of(other, int(entry["net"])).ip if int(entry["net"]) > 0 else (other.ports[str(entry["port"])] as NetworkSim.SimPort).ip] = true
	var never: Array = _spared_by(sim, giver)
	# It asks for the one it had.
	var had: int = int((sim.lent.get(asker.id, {}) as Dictionary).get("ip", -1))
	if had >= giver.dhcp_first and had <= giver.dhcp_last and not taken.has(had) and _end_of_spared(never, had) < 0:
		return had
	var address: int = giver.dhcp_first
	while address <= giver.dhcp_last:
		var last: int = _end_of_spared(never, address)
		if last < 0 and not taken.has(address):
			break
		address = maxi(address, last) + 1
	return address if address <= giver.dhcp_last else -1


## The address this one takes by itself when it is given none. It is the same each time, as on a real computer, and nobody else on the sheet has it.
static func near_address(sim: LabSim, device: NetworkSim.SimDevice) -> int:
	var taken: Dictionary = {}
	for id: String in sim.ids():
		for port: NetworkSim.SimPort in sim.dev(id).ports.values():
			if id != device.id and is_near(port.ip):
				taken[port.ip] = true
	var at: int = (device.id.trim_prefix("d").to_int() * 40503 + 7919) % NEAR_COUNT
	while taken.has(NEAR + 256 + at):
		at = (at + 1) % NEAR_COUNT
	return NEAR + 256 + at


## Which of the words for "nobody gave it an address" fit, as a variant of NO_LEASE. Fills in the values they need.
static func why(sim: LabSim, device: NetworkSim.SimDevice, port: NetworkSim.SimPort, values: Dictionary) -> String:
	values["own"] = Ip.to_text(port.ip)
	var kept_out: String = Walk._why_no_lease(sim, device, port, values)
	if kept_out in ["vlan", "gone", "shut"]:
		return kept_out
	if not NightPower._is_lit(sim, device.id + "/" + port.name):
		return "dark"
	var heard: Array[Dictionary] = offers(sim, device, port.name)
	for offer: Dictionary in heard:
		values.merge(offer["values"] as Dictionary, true)
		if offer["fault"] != "":
			return str(offer["fault"])
		values.merge({"other": (offer["router"] as NetworkSim.SimDevice).name, "network": (offer["net"] as RouterNet).range_text(),
				"range": "%s to %s" % [Ip.to_text((offer["net"] as RouterNet).dhcp_first), Ip.to_text((offer["net"] as RouterNet).dhcp_last)]}, true)
		return "full"
	return _not_passed_on(sim, device, port.name, values)


## A router hears the question, hands out nothing there and passes nothing on. "no_relay" when there is one further away with a range for this network
## that would hear it: that one is named, and first of all one whose answer would come back too. "no_giver" when ranges are handed out, and none of
## them is for this network. Otherwise "".
static func _not_passed_on(sim: LabSim, device: NetworkSim.SimDevice, port_name: String, values: Dictionary) -> String:
	var heard_by: Array[Dictionary] = []  # {"router", "net"}
	for entry: Dictionary in Wires.segment(sim, device, port_name):
		if int(entry["net"]) > 0 and sim.net_of(sim.dev(str(entry["device"])), int(entry["net"])).ip >= 0:
			heard_by.append({"router": sim.dev(str(entry["device"])), "net": sim.net_of(sim.dev(str(entry["device"])), int(entry["net"]))})
	for fault: String in ["", "relay_no_way_back"]:
		for one: Dictionary in heard_by:
			for id: String in giving(sim):
				if id == (one["router"] as NetworkSim.SimDevice).id or pool_for(sim, id, (one["net"] as RouterNet).ip) == null:
					continue
				for address: int in _addresses_of(sim, id):
					if relay(sim, one["router"], one["net"], address)["fault"] == fault:
						values.merge({"router": (one["router"] as NetworkSim.SimDevice).name, "other": sim.device_name(id)}, true)
						return "no_relay"
	if heard_by.is_empty() or giving(sim).is_empty() or heard_by.any(func(one: Dictionary) -> bool: return _has_range_for(sim, (one["net"] as RouterNet).ip)):
		return ""
	values.merge({"router": (heard_by[0]["router"] as NetworkSim.SimDevice).name, "network": (heard_by[0]["net"] as RouterNet).range_text()}, true)
	return "no_giver"


## Whether anything on the sheet has a range for the network that this address is on, wherever it stands.
static func _has_range_for(sim: LabSim, address: int) -> bool:
	return giving(sim).any(func(id: String) -> bool: return pool_for(sim, id, address) != null) or Array(sim.ids()).any(func(id: String) -> bool: return \
			sim.dev(id).nets.any(func(net: RouterNet) -> bool: return net.dhcp_on and net.ip >= 0 and Ip.same_network(address, net.ip, net.mask)))


## Every address that somebody can call this one by.
static func _addresses_of(sim: LabSim, id: String) -> Array[int]:
	var out: Array[int] = []
	for port: NetworkSim.SimPort in sim.dev(id).ports.values():
		if port.ip >= 0:
			out.append(port.ip)
	for net: RouterNet in sim.dev(id).nets:
		if net.ip >= 0 and not out.has(net.ip):
			out.append(net.ip)
	return out


## Every server, machine and router with ranges of its own for others.
static func giving(sim: LabSim) -> Array[String]:
	var out: Array[String] = []
	for id: String in sim.pools:
		if is_giver(sim, id) and not (sim.pools[id] as Array).is_empty():
			out.append(id)
	return out


# ---------------------------------------------------------------------------
# Setting it

## {"ok": true, "pool": what it will be}, or what is wrong with it. `its` has the fields of LabPool.to_dict() as text, and {} takes the range away.
static func check(sim: LabSim, device_id: String, id: int, its: Dictionary) -> Dictionary:
	if not sim.device_kind(device_id) in ["server", "vm", "nat_router"]:
		return LabCommand.no(sim, "LAB_NOT_A_GIVER")
	var all: Array = sim.pools.get(device_id, [])
	if id != 0 and not all.any(func(pool: LabPool) -> bool: return pool.id == id):
		return LabCommand.no(sim, "LAB_POOL_GONE")
	if its.is_empty():
		return {"ok": true} if id != 0 else LabCommand.no(sim, "LAB_POOL_GONE")
	if id == 0 and all.size() >= int(facts()["most"]):
		return LabCommand.no(sim, "LAB_POOLS_FULL", {"max": int(facts()["most"])})
	var texts: Dictionary = {}
	for key: String in ["ip", "mask", "first", "last", "gateway", "dns"]:
		texts[key] = str(its.get(key, "")).strip_edges()
	var pool := LabPool.new()
	pool.id = id
	pool.name = str(its.get("name", ""))
	for old: LabPool in all:
		if old.id == id and not its.has("name"):
			pool.name = old.name
	if pool.name.length() > NAME_MOST or (pool.name != "" and all.any(func(old: LabPool) -> bool: return old.id != id and old.name.to_lower() == pool.name.to_lower())):
		return LabCommand.no(sim, "LAB_POOL_NAME", {"value": pool.name.left(NAME_MOST), "max": NAME_MOST}, "name")
	pool.dhcp_on = true
	pool.ip = Ip.parse(texts["ip"])
	pool.mask = Ip.parse(texts["mask"])
	if pool.ip < 0:
		return LabCommand.no(sim, "LAB_POOL_NETWORK", {"value": texts["ip"]}, "ip")
	if pool.mask < 0 or not Ip.is_valid_mask(pool.mask) or Ip.prefix_length(pool.mask) > 30 or Ip.prefix_length(pool.mask) < 8:
		return LabCommand.no(sim, "LAB_POOL_MASK", {"value": texts["mask"]}, "mask")
	if Ip.network_of(pool.ip, pool.mask) != pool.ip or not Ip.is_unicast(pool.ip + 1):
		return LabCommand.no(sim, "LAB_POOL_NOT_NETWORK", {"value": texts["ip"], "right": Ip.to_text(Ip.network_of(pool.ip, pool.mask))}, "ip")
	for other: LabPool in all:
		if other.id != id and Ip.overlaps(pool.ip, pool.mask, other.ip, other.mask):
			return LabCommand.no(sim, "LAB_POOL_TWICE", {"network": other.range_text()}, "ip")
	for net: RouterNet in sim.dev(device_id).nets:
		if net.dhcp_on and Ip.overlaps(pool.ip, pool.mask, net.ip, net.mask):
			return LabCommand.no(sim, "LAB_POOL_OWN_NET", {"network": net.range_text()}, "ip")
	pool.dhcp_first = Ip.parse(texts["first"])
	pool.dhcp_last = Ip.parse(texts["last"])
	for key: String in ["first", "last"]:
		if Ip.parse(texts[key]) < 0:
			return LabCommand.no(sim, "LAB_POOL_RANGE", {"value": texts[key]}, key)
	var found: Dictionary = Checks.check_range(pool.ip, pool.mask, pool.dhcp_first, pool.dhcp_last)
	if str(found["code"]) != "":
		return LabCommand.no(sim, "LAB_POOL_OFF_NETWORK" if found["key"] == "RANGE_OFF_NETWORK" else "RANGE_BACKWARDS", found["values"], found["field"])
	pool.gateway = Ip.parse(texts["gateway"])
	if texts["gateway"] != "" and (not pool.holds(pool.gateway) or pool.gateway in [pool.ip, Ip.broadcast_of(pool.ip, pool.mask)]):
		return LabCommand.no(sim, "LAB_POOL_GATEWAY", {"value": texts["gateway"], "network": pool.range_text()}, "gateway")
	pool.dns = Ip.parse(texts["dns"])
	if texts["dns"] != "" and not Ip.is_unicast(pool.dns):
		return LabCommand.no(sim, "LAB_BAD_DNS", {"value": texts["dns"]}, "dns")
	return {"ok": true, "pool": pool}


## The addresses a router never gives, as [[first, last]] in text. A server has none.
static func spared_text(sim: LabSim, id: String) -> Array:
	return (sim.spared.get(id, []) as Array).map(func(pair: Array) -> Array: return [Ip.to_text(pair[0]), Ip.to_text(pair[1])])


static func check_spared(sim: LabSim, id: String, pairs: Array) -> Dictionary:
	if sim.device_kind(id) != "nat_router":
		return LabCommand.no(sim, "LAB_NOT_A_GIVER")
	if pairs.size() > SPARED_MOST:
		return LabCommand.no(sim, "LAB_SPARED_FULL", {"max": SPARED_MOST}, "spared")
	for pair: Variant in pairs:
		if not pair is Array or (pair as Array).size() != 2 or not pair[0] is String or not pair[1] is String:
			return LabCommand.no(sim, "LAB_SPARED", {"value": ""}, "spared")
		for text: String in pair:
			if not Ip.is_unicast(Ip.parse(text)):
				return LabCommand.no(sim, "LAB_SPARED", {"value": text.left(40)}, "spared")
		if Ip.parse(pair[1]) < Ip.parse(pair[0]):
			return LabCommand.no(sim, "LAB_SPARED_BACKWARDS", {"first": pair[0], "last": pair[1]}, "spared")
	return {"ok": true}


static func spare(sim: LabSim, id: String, pairs: Array) -> void:
	sim.spared.erase(id)
	if not pairs.is_empty():
		sim.spared[id] = pairs.map(func(pair: Array) -> Array: return [Ip.parse(pair[0]), Ip.parse(pair[1])])


static func _spared_by(sim: LabSim, giver: RouterNet) -> Array:
	for id: String in sim.spared:
		if (sim.pools.get(id, []) as Array).has(giver) or sim.dev(id).nets.has(giver):
			return sim.spared[id]
	return []


## The last of the addresses beside this one that are never given, or -1 when this one can be.
static func _end_of_spared(never: Array, address: int) -> int:
	var last: int = -1
	for pair: Array in never:
		if address >= int(pair[0]) and address <= int(pair[1]):
			last = maxi(last, int(pair[1]))
	return last


static func facts() -> Dictionary:
	return LabSim.facts()["pools"]


## Put what check() found right in its place. The addresses that are lent stay so while they are in the range. Returns its id.
static func put(sim: LabSim, device_id: String, id: int, pool: LabPool) -> int:
	var all: Array = sim.pools.get(device_id, [])
	var at: int = all.find_custom(func(one: LabPool) -> bool: return one.id == id) if id != 0 else -1
	if pool == null:
		all.remove_at(at)
	elif at >= 0:
		pool.leases = (all[at] as LabPool).leases
		all[at] = pool
	else:
		pool.id = 1
		for other: LabPool in all:
			pool.id = maxi(pool.id, other.id + 1)
		all.append(pool)
	sim.pools[device_id] = all
	if all.is_empty():
		sim.pools.erase(device_id)
	return pool.id if pool != null else 0


## What this one hands out, for a screen: the fields of each range as text, and "leases" [{"device", "name", "ip"}].
static func told(sim: LabSim, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pool: LabPool in sim.pools.get(id, []):
		var one: Dictionary = pool.to_dict()
		one["leases"] = [] as Array[Dictionary]
		for asker: String in pool.leases:
			(one["leases"] as Array).append({"device": asker, "name": sim.device_name(asker), "ip": Ip.to_text(int(pool.leases[asker]))})
		out.append(one)
	return out
