class_name LabVlanIp
extends RefCounted
## The addresses a switch on a sheet has.
##
## A switch with settings can have one, in one of its VLANs, so that somebody can reach the switch itself. It passes nothing on with it. It is kept
## as a port that nobody sees, OWN, whose VLAN is the one the address is in.
##
## A switch that routes has one in each VLAN it is to pass things on from, and a port of it can be taken out of the VLANs and have an address of
## its own. To everybody who asks what kind of thing it is, it is a router with networks inside: one RouterNet for each address, with the VLAN's
## number as its id and its tag. A port on its own has 0 in place of a VLAN, and its network has a number above ALONE.
##
## An address in a VLAN is only there while the switch knows the VLAN and some port that carries it has a light, as on a switch from Cisco.

const OWN := "mgmt"
const ALONE := 5000


static func is_core(device: NetworkSim.SimDevice) -> bool:
	return device.kind == "nat_router" and device.managed


## Whether a switch can be given an address at all.
static func can_have(device: NetworkSim.SimDevice) -> bool:
	return is_core(device) or device.ports.has(OWN)


## Fresh from the shelf.
static func prepare(device: NetworkSim.SimDevice) -> void:
	if device.kind == "switch" and device.managed:
		var own := NetworkSim.SimPort.new()
		own.name = OWN
		own.label = "its own address"
		device.ports[OWN] = own
	elif is_core(device):
		var none := NetworkSim.SimPort.new()
		none.name = NetworkSim.WAN
		device.ports[NetworkSim.WAN] = none
		device.vlans.assign([{"id": 1, "name": ""}])
		for port_name: String in device.port_order:
			(device.ports[port_name] as NetworkSim.SimPort).ip = -1
			(device.ports[port_name] as NetworkSim.SimPort).mask = -1
		device.nets = []
		_net_for(device, 1)


static func is_alone(device: NetworkSim.SimDevice, port_name: String) -> bool:
	return is_core(device) and (device.ports[port_name] as NetworkSim.SimPort).vlan == 0


## The number of the network of a port on its own.
static func alone_id(device: NetworkSim.SimDevice, port_name: String) -> int:
	return ALONE + device.port_order.find(port_name) + 1


# ---------------------------------------------------------------------------
# Which ports

## The ports something in this VLAN goes out through, with a cable or not.
static func carriers(device: NetworkSim.SimDevice, vlan: int) -> PackedStringArray:
	var out := PackedStringArray()
	if not device.knows(vlan):
		return out
	for port_name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[port_name]
		if port.vlan > 0 and not port.shut and port.tag_of(vlan) >= 0:
			out.append(port_name)
	return out


static func ports_of(device: NetworkSim.SimDevice, net: RouterNet) -> PackedStringArray:
	return PackedStringArray([net.port]) if net.port != "" else carriers(device, net.tag)


## Whether what this side sends goes out in a VLAN of the switch itself.
static func leaves(device: NetworkSim.SimDevice, port_name: String, net: RouterNet) -> bool:
	return port_name == OWN or (is_core(device) and net != null and net.port == "")


static func _vlan_of(device: NetworkSim.SimDevice, net: RouterNet) -> int:
	return net.tag if net != null else (device.ports[OWN] as NetworkSim.SimPort).vlan


## Puts the ports where something the switch sends itself goes out in `queue`, for Wires. With `blind` it is every port that is in the VLANs at all, and
## the first step of each way is the switch itself, so that _held_in() can say why it was not that one.
static func leave(device: NetworkSim.SimDevice, net: RouterNet, blind: bool, held: Dictionary, queue: Array[Dictionary], seen: Dictionary) -> void:
	var vlan: int = _vlan_of(device, net)
	for port_name: String in _switched(device) if blind else carriers(device, vlan):
		var port: NetworkSim.SimPort = device.ports[port_name]
		var tag: int = 0 if blind else port.tag_of(vlan)
		var id: String = device.id + "/" + port_name
		if (held.get(id, {}) as Dictionary).has(vlan):
			continue
		seen[Wires._key(id, tag)] = true
		if port.cable_id >= 0:
			var passed: Array = [{"device": device.id, "in": "", "out": port_name, "kind": "own"}] if blind else []
			queue.append({"port": id, "hole": port, "tag": tag, "cables": [], "passed": passed, "start": port_name})


static func _switched(device: NetworkSim.SimDevice) -> PackedStringArray:
	return PackedStringArray(Array(device.port_order).filter(func(port_name: String) -> bool: return (device.ports[port_name] as NetworkSim.SimPort).vlan > 0))


## Something has come in at a port of a switch that routes: who of the switch hears it, and where it goes on as in any switch.
static func hear(device: NetworkSim.SimDevice, port_name: String, item: Dictionary, cables: Array, queue: Array[Dictionary], seen: Dictionary, blind: bool,
		held: Dictionary, found: Array[Dictionary]) -> void:
	var port: NetworkSim.SimPort = device.ports[port_name]
	var tag: int = int(item["tag"])
	if port.vlan == 0:
		for net: RouterNet in device.nets:
			if net.port == port_name and (blind or (tag == 0 and not port.shut)):
				found.append(_entry(device, port_name, port_name, item, cables, net.id))
		return
	var vlan: int = _comes_in(device, port, tag)
	for net: RouterNet in device.nets:
		if net.port == "" and (blind or net.tag == vlan) and not (held.get(device.id + "/" + port_name, {}) as Dictionary).has(vlan):
			found.append(_entry(device, port_name, port_name, item, cables, net.id))
	Wires._flood(item, cables, device, port_name, _switched(device), "switch", queue, seen, blind, held)


## The same for a switch with an address of its own. That it goes on is seen to by Wires.
static func hear_own(device: NetworkSim.SimDevice, port_name: String, item: Dictionary, cables: Array, blind: bool, held: Dictionary,
		found: Array[Dictionary]) -> void:
	var own: NetworkSim.SimPort = device.ports[OWN]
	if own.ip >= 0 and (blind or _comes_in(device, device.ports[port_name], int(item["tag"])) == own.vlan) and not (held.get(device.id + "/" + port_name, {}) as Dictionary).has(own.vlan):
		found.append(_entry(device, OWN, port_name, item, cables, 0))


## The VLAN that something with this tag is in when it has come in here, or -1 when it is thrown away.
static func _comes_in(device: NetworkSim.SimDevice, port: NetworkSim.SimPort, tag: int) -> int:
	var vlan: int = port.vlan_of(tag) if not port.shut else -1
	return vlan if vlan > 0 and device.knows(vlan) else -1


static func _entry(device: NetworkSim.SimDevice, port_name: String, came_in: String, item: Dictionary, cables: Array, net_id: int) -> Dictionary:
	var out: Dictionary = Wires._entry(device.id, port_name, item, cables, item["passed"], net_id)
	out["came_in"] = came_in
	return out


# ---------------------------------------------------------------------------
# Why somebody was not heard, for Wires.follow()

## Why what the switch was to send itself does not go out through this port: a variant of VLAN_MISMATCH, or "" when it does.
static func held_in(sim: NetworkSim, device: NetworkSim.SimDevice, net: RouterNet, port_name: String, values: Dictionary) -> String:
	var port: NetworkSim.SimPort = device.ports[port_name]
	var vlan: int = _vlan_of(device, net)
	values.merge({"at": device.name, "out_port": port.label, "own_vlan": sim.vlan_text(device, vlan), "out_vlan": sim.vlan_text(device, port.vlan)}, true)
	if port.shut:
		values["shut_port"] = port.label
		return Wires.SHUT
	if sim.is_held_apart(device, port_name, values):
		return Wires.APART
	if not device.knows(vlan):
		values["gone"] = values["own_vlan"]
		return "own_gone"
	if port.tag_of(vlan) < 0:
		return "own_trunk" if port.trunk else "own_out"
	return ""


## Why the switch at the end does not take what has come to it for one of its own addresses.
static func refused(sim: NetworkSim, last: NetworkSim.SimDevice, entry: Dictionary, tag: int, values: Dictionary) -> String:
	var port: NetworkSim.SimPort = last.ports[str(entry["came_in"])]
	var net: RouterNet = sim.net_of(last, int(entry["net"]))
	var vlan: int = port.vlan_of(tag)
	values.merge({"tag": tag, "at": last.name, "in_port": port.label}, true)
	if port.shut:
		values["shut_port"] = port.label
		return Wires.SHUT
	if sim.is_held_apart(last, port.name, values):
		return Wires.APART
	if port.vlan == 0:
		return "own_alone"
	values.merge({"in_vlan": sim.vlan_text(last, vlan if vlan >= 0 else port.vlan), "own_vlan": sim.vlan_text(last, _vlan_of(last, net))}, true)
	if vlan < 0:
		return "not_allowed" if port.trunk else "tagged"
	if not last.knows(vlan):
		values["gone"] = values["in_vlan"]
		return Wires.GONE if not port.trunk else Wires.GONE + ("_tag" if tag > 0 else "_native")
	return "own"


# ---------------------------------------------------------------------------
# Setting them. Only LabVlanIpCommand calls these, and whoever reads a sheet

## Whether the switch can have this. `id` is a VLAN's number, or alone_id() of a port. `its` has "ip", "mask", "gateway", "first" and "last" as text, and
## {} takes the address away.
static func check(sheet: LabSim, device_id: String, id: int, its: Dictionary) -> Dictionary:
	if not sheet.has_device(device_id) or not can_have(sheet.dev(device_id)):
		return LabCommand.no(sheet, "LAB_NO_OWN_ADDRESS")
	var device: NetworkSim.SimDevice = sheet.dev(device_id)
	if not (id >= 1 and id <= NetworkSim.VLAN_MAX) and not (is_core(device) and id > ALONE and id <= ALONE + device.port_order.size()):
		return LabCommand.no(sheet, "LAB_OWN_WHERE", {}, "where")
	if not its.is_empty() and id > ALONE and device.bundles.has(device.port_order[id - ALONE - 1]):
		return LabCommand.no(sheet, "LAB_BUNDLE_OWN", {"port": sheet.port_label(device, device.port_order[id - ALONE - 1]).capitalize()})
	if its.is_empty() or (id > ALONE and str(its["ip"]) == "" and str(its["mask"]) == ""):
		return {"ok": true}
	var checked: Dictionary = sheet.check_interface(str(its["ip"]), str(its["mask"]))
	if not bool(checked["ok"]):
		return checked
	if not is_core(device):
		return sheet.check_gateway(int(checked["ip"]), int(checked["mask"]), str(its["gateway"]), "_HOST")
	if sheet.net_of(device, id) == null and device.nets.size() >= device.net_limit:
		return LabCommand.no(sheet, "LAB_OWN_FULL", {"max": device.net_limit})
	var clash: Dictionary = sheet.check_overlap(device_id, id, int(checked["ip"]), int(checked["mask"]))
	if not bool(clash["ok"]) or (str(its["first"]) == "" and str(its["last"]) == ""):
		return clash
	if sheet.net_of(device, id) != null and sheet.net_of(device, id).relay >= 0:
		return LabCommand.no(sheet, "LAB_RELAY_HERE", {"to": Ip.to_text(sheet.net_of(device, id).relay)}, "first")
	for key: String in ["first", "last"]:
		if not Ip.is_unicast(Ip.parse(str(its[key]))):
			return LabCommand.no(sheet, "LAB_POOL_RANGE", {"value": str(its[key])}, key)
	return Checks._judge_range(sheet, int(checked["ip"]), int(checked["mask"]), Ip.parse(str(its["first"])), Ip.parse(str(its["last"])))


static func put(sheet: LabSim, device_id: String, id: int, its: Dictionary) -> void:
	var device: NetworkSim.SimDevice = sheet.dev(device_id)
	if not is_core(device):
		_put_own(device, id, its)
		return
	if its.is_empty():
		_take_away(device, id)
		return
	var net: RouterNet = _net_for(device, id)
	net.ip = Ip.parse(str(its["ip"]))
	net.mask = Ip.parse(str(its["mask"]))
	net.dhcp_first = Ip.parse(str(its["first"]))
	net.dhcp_last = Ip.parse(str(its["last"]))
	net.dhcp_on = net.dhcp_first >= 0
	if net.ip < 0:
		net.relay = -1
	_mark(device)


static func _put_own(device: NetworkSim.SimDevice, vlan: int, its: Dictionary) -> void:
	var own: NetworkSim.SimPort = device.ports[OWN]
	own.vlan = vlan if not its.is_empty() else 1
	own.ip = Ip.parse(str(its.get("ip", "")))
	own.mask = Ip.parse(str(its.get("mask", "")))
	device.gateway = Ip.parse(str(its.get("gateway", "")))


## The network with this number. When there is none it is made, and a port on its own is taken out of its VLANs.
static func _net_for(device: NetworkSim.SimDevice, id: int) -> RouterNet:
	for there: RouterNet in device.nets:
		if there.id == id:
			return there
	var net := RouterNet.new()
	net.id = id
	if id > ALONE:
		net.port = device.port_order[id - ALONE - 1]
		var port: NetworkSim.SimPort = device.ports[net.port]
		net.name = port.label.capitalize()
		port.trunk = false
		port.vlan = 0
		port.allowed.clear()
	else:
		net.tag = id
		net.name = "VLAN %d" % id
	device.nets.append(net)
	device.nets.sort_custom(func(a: RouterNet, b: RouterNet) -> bool: return a.id < b.id)
	_open_all(device)
	return net


## VLAN 1 always has its place in the list, with an address or without. A port on its own goes back in VLAN 1.
static func _take_away(device: NetworkSim.SimDevice, id: int) -> void:
	device.nets.assign(device.nets.filter(func(net: RouterNet) -> bool: return net.id != id))
	if id > ALONE:
		(device.ports[device.port_order[id - ALONE - 1]] as NetworkSim.SimPort).vlan = 1
	if id == 1:
		_net_for(device, 1)
	_open_all(device)
	_mark(device)


## A port that is put in a VLAN is no longer on its own.
static func join(device: NetworkSim.SimDevice, port_name: String) -> void:
	if is_alone(device, port_name):
		_take_away(device, alone_id(device, port_name))


## Everybody may start something toward everybody else.
static func _open_all(device: NetworkSim.SimDevice) -> void:
	for net: RouterNet in device.nets:
		net.reach.assign(device.nets.map(func(other: RouterNet) -> int: return other.id).filter(func(id: int) -> bool: return id != net.id))


## A port on its own shows its address, and no other does.
static func _mark(device: NetworkSim.SimDevice) -> void:
	for port_name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[port_name]
		port.ip = -1
		port.mask = -1
	for net: RouterNet in device.nets:
		if net.port != "":
			(device.ports[net.port] as NetworkSim.SimPort).ip = net.ip
			(device.ports[net.port] as NetworkSim.SimPort).mask = net.mask


# ---------------------------------------------------------------------------
# As plain values

## {"vlan", "ip", "mask", "gateway"}, or {} for a switch without an address.
static func own_to_plain(device: NetworkSim.SimDevice) -> Dictionary:
	var own: NetworkSim.SimPort = device.ports.get(OWN)
	if own == null or own.ip < 0:
		return {}
	return {"vlan": own.vlan, "ip": Ip.to_text(own.ip), "mask": Ip.to_text(own.mask), "gateway": Ip.to_text(device.gateway)}


## The same from outside, or {} when no command could have set it so.
static func tidy_own(sim: NetworkSim, device: NetworkSim.SimDevice, raw: Variant) -> Dictionary:
	if not raw is Dictionary or not device.ports.has(OWN) or not sim is LabSim:
		return {}
	for key: String in ["ip", "mask", "gateway"]:
		if not (raw as Dictionary).get(key, null) is String:
			return {}
	var vlan: int = NetworkSim._whole((raw as Dictionary).get("vlan", null))
	if not bool(check(sim as LabSim, device.id, vlan, raw)["ok"]):
		return {}
	return {"vlan": vlan, "ip": raw["ip"], "mask": raw["mask"], "gateway": raw["gateway"]}


static func take_own(device: NetworkSim.SimDevice, its: Dictionary) -> void:
	if device.ports.has(OWN):
		_put_own(device, int(its.get("vlan", 1)), its)


## The settings of the ports and the VLANs of a switch that routes. A port on its own is there as one nobody has touched: its network says the rest.
static func ports_to_plain(device: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = Console.settings(device)
	for port_name: String in device.port_order:
		if is_alone(device, port_name):
			out["ports"][port_name]["vlan"] = 1
	return out


## Puts back the networks that a sheet says a switch that routes has. They have been through LabSheet._are_nets().
static func nets_from_plain(sheet: LabSim, device: NetworkSim.SimDevice, nets: Array) -> bool:
	for raw: Dictionary in nets:
		var id: int = LabSheet.whole(raw.get("id", null))
		var dhcp: Dictionary = raw["dhcp"]
		var its: Dictionary = {"ip": raw["ip"], "mask": raw["mask"], "gateway": "", "first": dhcp["first"], "last": dhcp["last"]}
		if id == 1 and its["ip"] == "" and its["mask"] == "":
			its = {}
		if (id != 1 and sheet.net_of(device, id) != null) or bool(dhcp["on"]) != (str(dhcp["first"]) != "") or not bool(check(sheet, device.id, id, its)["ok"]):
			return false
		if id > ALONE and (device.ports[device.port_order[id - ALONE - 1]] as NetworkSim.SimPort).trunk:
			return false
		put(sheet, device.id, id, its)
	return true


## What a screen needs beside what the state says of a router.
static func add_state(device: NetworkSim.SimDevice, entry: Dictionary, port_vlans: Callable) -> void:
	entry.merge({"core": true, "managed": true, "vlans": device.vlans.duplicate(true)}, true)
	for port_name: String in device.port_order:
		(entry["ports"][port_name] as Dictionary).merge(port_vlans.call(device.ports[port_name]) as Dictionary)
	if not device.stp_off.is_empty():
		entry["stp_off"] = device.stp_off.duplicate()
	if not device.tree_first.is_empty():
		entry["tree_first"] = LabTree.first_to_plain(device)
	if not device.bundles.is_empty():
		entry["bundles"] = LabBundle.to_plain(device)
