class_name LabBundle
extends RefCounted
## Cables between two switches on a sheet that count as one: link aggregation with LACP, as in 802.1AX.
##
## Somebody puts ports of a switch with settings in a group. Each of them asks the other end for it (active), or only answers when it is asked
## (passive). The cables from one group to one group of another switch are one line then: nothing goes round in it, spanning tree sees one port, and when
## a cable is pulled out the others go on. The number of the group is the switch's own, and need not be the same at the other end.
##
## All ports in a group are to be set alike. One whose VLANs are not those of the lowest port in the group is held back, and nothing gets through it. One
## that gets no answer in LACP is an ordinary port. Many switches do it so, and some keep such a port shut until it is answered. The words for it say so.
##
## A connection goes by one of the cables. Here it is always the first of them that works, since nobody can say which one a switch would choose.

const LAST_GROUP := 24
const MOST := 8  ## ports in one group
## What becomes of a port in a group: it is one of several, it works alone, it is held back, or there is no light in it.
const IN := "in"
const ALONE := "alone"
const APART := "apart"
const DARK := "dark"


static func can_have(sim: LabSim, id: String) -> bool:
	return sim.has_device(id) and sim.dev(id).managed and not sim.dev(id).locked


## What becomes of every port in a group:
## {"ports": {port: {"group", "active", "how": see above, "why": for one that works alone: "nobody" is in a group at the other end, "both_wait", "itself" for a
##           cable back to the same switch, or "held" back at the other end, "peer": the port at the other end, or ""}},
##  "off": {port: true}: nothing gets out or in there by itself, "skip": {cable: true}: the cables of those, "lead": {port: the port of the same switch
##  that stands for it and the others}, "size": {cable: how many it stands for}}
static func find(sim: LabSim) -> Dictionary:
	var out: Dictionary = {"ports": {}, "off": {}, "skip": {}, "lead": {}, "size": {}}
	var ports: Dictionary = out["ports"]
	for id: String in sim.ids():
		var device: NetworkSim.SimDevice = sim.dev(id)
		if device.bundles.is_empty():
			continue
		for port_name: String in device.port_order:
			if device.bundles.has(port_name):
				ports[id + "/" + port_name] = _look_at(sim, device, port_name)
	for port_id: String in ports:
		var its: Dictionary = ports[port_id]
		var peer: String = its["peer"]
		if its["how"] == APART:
			_close(sim, out, port_id)
		if its["how"] != "":
			continue
		var there: Dictionary = ports.get(peer, {})
		if there.is_empty():
			its["why"] = "nobody"
		elif sim.device_of(peer) == sim.device_of(port_id):
			its["why"] = "itself"
		elif there["how"] == APART:
			its["why"] = "held"
		elif not bool(its["active"]) and not bool(there["active"]):
			its["why"] = "both_wait"
		its["how"] = IN if its["why"] == "" else ALONE
	_put_together(sim, out)
	return out


## The cables that lead from one group to the same other one are counted as the first of them.
static func _put_together(sim: LabSim, out: Dictionary) -> void:
	var first: Dictionary = {}  # group and group -> the first port at either end
	for port_id: String in out["ports"]:
		var its: Dictionary = out["ports"][port_id]
		if its["how"] != IN or (out["lead"] as Dictionary).has(port_id):
			continue
		var peer: String = its["peer"]
		var ends: Array = ["%s %d" % [sim.device_of(port_id), its["group"]], "%s %d" % [sim.device_of(peer), out["ports"][peer]["group"]]]
		# The first of the two switches is met first, so a line always has its ends in this order.
		var line: String = "%s %s" % ends
		var is_first: bool = not first.has(line)
		if is_first:
			first[line] = [port_id, peer]
		out["lead"][port_id] = first[line][0]
		out["lead"][peer] = first[line][1]
		var cable: int = sim.port_at(str(first[line][0])).cable_id
		out["size"][cable] = int((out["size"] as Dictionary).get(cable, 0)) + 1
		if not is_first:
			_close(sim, out, port_id)


static func _close(sim: LabSim, out: Dictionary, port_id: String) -> void:
	out["off"][port_id] = true
	var cable: int = sim.port_at(port_id).cable_id
	if cable >= 0:
		out["off"][sim.peer_of(port_id)] = true
		out["skip"][cable] = true


static func _look_at(sim: LabSim, device: NetworkSim.SimDevice, port_name: String) -> Dictionary:
	var its: Dictionary = device.bundles[port_name]
	var peer: String = sim.peer_of(device.id + "/" + port_name)
	var out: Dictionary = {"group": its["group"], "active": its["active"], "how": "", "why": "", "peer": peer}
	if peer == "" or (device.ports[port_name] as NetworkSim.SimPort).shut or sim.port_at(peer).shut or not sim.has_power(device.id) or not sim.has_power(sim.device_of(peer)):
		out["how"] = DARK
	elif differs(device, port_name):
		out["how"] = APART
	return out


## The lowest port in the group that this one is in.
static func lowest(device: NetworkSim.SimDevice, group: int) -> String:
	for port_name: String in device.port_order:
		if device.bundles.has(port_name) and int(device.bundles[port_name]["group"]) == group:
			return port_name
	return ""


## Whether a port carries other VLANs than the lowest one in its group.
static func differs(device: NetworkSim.SimDevice, port_name: String) -> bool:
	var port: NetworkSim.SimPort = device.ports[port_name]
	var first: NetworkSim.SimPort = device.ports[lowest(device, int(device.bundles[port_name]["group"]))]
	if port.trunk != first.trunk or port.vlan != first.vlan:
		return true
	var carried: Array = [port.allowed.duplicate(), first.allowed.duplicate()]
	for ids: Array in carried:
		ids.sort()
	return port.trunk and carried[0] != carried[1]


# ---------------------------------------------------------------------------
# Setting them. Only LabBundleCommand calls these, and whoever reads a sheet

## `raw` is {port: {"group", "active"}}, with every port that is in a group. {} is none.
static func check(sim: LabSim, id: String, raw: Variant) -> Dictionary:
	if not can_have(sim, id):
		return LabCommand.no(sim, "LAB_BUNDLE_NOT_HERE")
	var device: NetworkSim.SimDevice = sim.dev(id)
	if not raw is Dictionary:
		return LabCommand.no(sim, "LAB_BUNDLE_PORTS", {}, "ports")
	var count: Dictionary = {}
	for port_name: Variant in raw as Dictionary:
		var its: Variant = raw[port_name]
		if not port_name is String or not device.port_order.has(port_name) or not its is Dictionary or not (its as Dictionary).get("active", null) is bool:
			return LabCommand.no(sim, "LAB_BUNDLE_PORTS", {}, "ports")
		var group: int = LabSheet.whole((its as Dictionary).get("group", null))
		if group < 1 or group > LAST_GROUP:
			return LabCommand.no(sim, "LAB_BUNDLE_GROUP", {"max": LAST_GROUP}, "group")
		if LabVlanIp.is_alone(device, port_name):
			return LabCommand.no(sim, "LAB_BUNDLE_ALONE", {"port": sim.port_label(device, port_name).capitalize()}, "ports")
		count[group] = int(count.get(group, 0)) + 1
		if count[group] > MOST:
			return LabCommand.no(sim, "LAB_BUNDLE_FULL", {"max": MOST}, "ports")
	return {"ok": true}


## What check() has let through, in the order of the ports.
static func put(device: NetworkSim.SimDevice, raw: Dictionary) -> void:
	device.bundles = {}
	for port_name: String in device.port_order:
		if raw.has(port_name):
			device.bundles[port_name] = {"group": LabSheet.whole(raw[port_name]["group"]), "active": raw[port_name]["active"]}


static func to_plain(device: NetworkSim.SimDevice) -> Dictionary:
	return device.bundles.duplicate(true)


## The same from outside, or {} when no command could have set it so.
static func tidy(sim: NetworkSim, device: NetworkSim.SimDevice, raw: Variant) -> Dictionary:
	if not sim is LabSim or not bool(check(sim as LabSim, device.id, raw)["ok"]):
		return {}
	var out: Dictionary = {}
	for port_name: String in device.port_order:
		if (raw as Dictionary).has(port_name):
			out[port_name] = {"group": LabSheet.whole(raw[port_name]["group"]), "active": raw[port_name]["active"]}
	return out


# ---------------------------------------------------------------------------
# For a screen

## What a screen shows of the ports of one switch that are in a group: {port: {"group", "mode", "how", "why", "other": the name of what is at the other
## end, "other_port", "other_id", "lead": the port of this switch that stands for them, "count": how many cables they are, "like": the port it is to be like}}
static func snapshot(sim: LabSim, joined: Dictionary, id: String) -> Dictionary:
	var out: Dictionary = {}
	var device: NetworkSim.SimDevice = sim.dev(id)
	for port_name: String in device.bundles:
		var its: Dictionary = joined["ports"][id + "/" + port_name]
		var peer: String = its["peer"]
		var there: NetworkSim.SimDevice = sim.dev(sim.device_of(peer)) if peer != "" else null
		out[port_name] = {"group": its["group"], "mode": "active" if bool(its["active"]) else "passive", "how": its["how"], "why": its["why"], "other": there.name if there != null else "",
				"other_id": there.id if there != null else "", "other_port": sim.port_label(there, sim.port_name_of(peer)) if there != null else "", "lead": "", "count": 0,
				"like": sim.port_label(device, lowest(device, int(its["group"])))}
		if (joined["lead"] as Dictionary).has(id + "/" + port_name):
			var lead: String = joined["lead"][id + "/" + port_name]
			out[port_name]["lead"] = sim.port_name_of(lead)
			out[port_name]["count"] = joined["size"][sim.port_at(lead).cable_id]
	return out
