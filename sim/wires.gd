class_name Wires
extends RefCounted
## Who can hear whom without a router in between.
##
## What is sent on a cable has a tag with a VLAN's number, or none, which is 0 here. A switch
## with VLANs puts what comes in at a port in a VLAN and only gives it to ports that carry
## that VLAN. A switch without them passes everything on as it came. The server is a switch to
## its machines, and a machine only hears what has its own tag. A server with two network ports is two
## such switches with nothing between them: a machine hangs on one, and so does the server's own page. A router takes what fits one
## of its networks: the port, and the tag.
##
## Nothing here changes anything. NetworkSim walks a packet from one router to the next and
## asks here who is on the piece of network in between.

## Two of the things that follow() finds. The second one begins with this: in a VLAN that the switch does not have.
const SHUT := "shut"
const GONE := "gone"
## The port is in a group of ports that count as one, and is set otherwise than the rest of them. Only on a sheet in network mode.
const APART := "apart"


## Every port with an address of its own that this side of a device can reach without a
## router. A machine that is off is in the list too. Each entry says how to get there:
## {"device", "port", "net": the router's network or 0, "cables": [ids], "passed": [{"device",
## "in", "out", "kind", "vlan", "tag"}], "start": the port it left through}.
##
## `net` is which of a router's inside networks is asked for. With `blind` every VLAN, every tag
## and every port that is shut is ignored: then it is who the cables lead to. A device without power neither hears anything
## nor passes it on. With `dark` that does not count.
##
## While something is worked out that leaves the cables alone, each answer is kept: see remember(). So nobody changes what
## comes from here.
static func segment(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet = null,
		blind: bool = false, dark: bool = false) -> Array[Dictionary]:
	if not sim._keeps_ways:
		return _look_around(sim, device, port_name, net, blind, dark)
	var key: String = _kept_as(sim, device, port_name, net, blind, dark)
	if not sim._ways.has(key):
		sim._met_tags = _reads_tags(device)
		sim._ways[key] = _look_around(sim, device, port_name, net, blind, dark)
		if not blind and not sim._met_tags:
			# Nobody on the way reads tags, so whoever does not care about them comes to the same.
			sim._ways[_kept_as(sim, device, port_name, net, true, dark)] = sim._ways[key]
	return sim._ways[key] as Array[Dictionary]


## What a way is kept under. All ports of a router's inside network lead to the same.
static func _kept_as(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, blind: bool, dark: bool) -> String:
	return "%s/%s/%d/%d/%s%s" % [device.id, port_name if net == null else "", net.id if net != null else 0, int(blind) + 2 * int(dark) + 4 * int(sim._all_lit), sim._awake,
			"" if sim._tried_out == "" else "/" + sim._tried_out]


## True for whoever does something else with one tag than with another: a switch with VLANs, a router with several networks, and a server with its machines.
static func _reads_tags(device: NetworkSim.SimDevice) -> bool:
	return device.managed or device.nets.size() > 1 or device.kind in ["server", "vm"]


## From here on segment() keeps what it finds, or with `on` false it stops. Returns whether it was on already, to put that
## back afterwards. What is kept is who the cables lead to and nothing about addresses, so meanwhile those may be lent, taken back and
## typed in. Nobody may touch a cable, a VLAN, a router's networks, the power, or who is where.
##
## What was found the last time still holds when nothing of all that has changed since, and most of what a player does leaves it alone.
static func remember(sim: NetworkSim, on: bool) -> bool:
	var was: bool = sim._keeps_ways
	sim._keeps_ways = on
	if on and not was:
		look_again(sim)
	return was


## Forgets what was found, the rings too, when something that it goes by has changed since.
static func look_again(sim: NetworkSim) -> void:
	var laid_out: Array = _laid_out(sim)
	if sim._ways_for != laid_out:
		sim._ways_for = laid_out
		sim._ways = {}
		sim._rings = {}


## Everything that segment() goes by: the cables, who has power, the VLANs, the routers' networks, the machines on the servers and the ISP's lines. What
## is asked with another power than there is, as if every light were on, has a key of its own there.
static func _laid_out(sim: NetworkSim) -> Array:
	var firm: Firm = sim.firm
	var night: NightCall = firm.night_call
	var out: Array = [sim._cables.duplicate(), sim._sleepers, sim.people.values(), str(firm.care.lamp.get("off", "")), (firm.care.night["off"] as Array).duplicate() if NightGuest.is_on(firm) else [],
			night.is_on(), night.is_live(), night.plugs.duplicate(), MillGlass.BOX_OF.values().map(func(id: String) -> bool: return sim.has_device(id) and MillGlass.has_lead_in(sim, id)), sim.hosting.second["page_port"], sim.air_up, Rings.is_open()]
	for site: String in sim.known:
		out.append(IspLines.is_open(sim, site))
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		out.append([machine.id, Hosting.host_of(machine), Hosting.nic_of(machine), machine.vlan])
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim._devices[device_id] as NetworkSim.SimDevice
		out.append(device.dead)
		out.append(device.plugged)
		out.append(device.net_limit)
		for net: RouterNet in device.nets:
			out.append([net.id, net.port, net.tag])
		if device.kind == AirLink.KIND:
			out.append(device.present)
		if device.managed:
			# The ports of a VLAN that has been taken away stand still, and so does one that is shut.
			out.append(device.vlans.map(func(known: Dictionary) -> int: return int(known["id"])))
			out.append(device.stp_off.duplicate())
			out.append([device.tree_first.duplicate(), device.bundles.duplicate(true)])
			for port: NetworkSim.SimPort in device.ports.values():
				out.append([port.trunk, port.vlan, port.allowed.duplicate(), port.shut])
	return out


static func _look_around(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet,
		blind: bool, dark: bool) -> Array[Dictionary]:
	if not dark and not sim.has_power(device.id):
		return []
	var queue: Array[Dictionary] = []
	var seen: Dictionary = {}
	if device.kind == "isp":
		# Each of the ISP's lines ends in a fibre box. It is not a cable anyone can pull.
		var box: String = IspLines.box_of(sim, IspLines.site_at(port_name))
		if not IspLines.is_open(sim, IspLines.site_at(port_name)) or not (dark or sim.has_power(box)):
			return []
		var box_port: String = sim.dev(box).port_order[0]
		seen[box + "/" + box_port] = true
		queue.append({"port": box + "/" + box_port, "hole": sim.dev(box).ports[box_port], "tag": 0, "cables": [], "start": port_name,
				"passed": [{"device": box, "in": "", "out": box_port, "kind": "fibre_in"}]})
	elif LabVlanIp.leaves(device, port_name, net):
		LabVlanIp.leave(device, net, blind, Rings.find(sim, dark)["held"] as Dictionary if not blind else {}, queue, seen)
	elif device.kind == "nat_router" and port_name != NetworkSim.WAN:
		var tag: int = net.tag if not blind else 0
		var ports: PackedStringArray = sim.net_ports(device, net)
		for lan_name: String in ports:
			seen[_key(device.id + "/" + lan_name, tag)] = true
		for lan_name: String in ports:
			if (device.ports[lan_name] as NetworkSim.SimPort).cable_id >= 0:
				queue.append({"port": device.id + "/" + lan_name, "hole": device.ports[lan_name], "tag": tag, "cables": [], "passed": [], "start": lan_name})
	elif device.kind in ["vm", "server"]:
		# The server is a switch to its machines: they reach it and each other without a cable.
		var inside: Array[Dictionary] = []
		var out_passed: Array = []
		var tag: int = device.vlan if not blind else 0
		var host: String = device.id
		var nic: String = port_name
		if device.kind == "vm":
			host = Hosting.host_of(device)
			nic = Hosting.nic_of(device)
			if (device.vlan == 0 or blind) and nic == sim.own_port(sim.dev(host)):
				inside.append({"device": host, "port": nic, "net": 0, "cables": [], "passed": [], "start": port_name})
			out_passed.append({"device": host, "in": "", "out": nic, "kind": "server_bridge"})
		for other: NetworkSim.SimDevice in sim.hosting.machines(host):
			if other != device and Hosting.nic_of(other) == nic and (other.vlan == device.vlan or blind):
				inside.append({"device": other.id, "port": Hosting.PORT, "net": 0, "cables": [], "passed": [], "start": port_name})
		seen[_key(host + "/" + nic, tag)] = true
		queue.append({"port": host + "/" + nic, "hole": sim.port_at(host + "/" + nic), "tag": tag, "cables": [], "passed": out_passed, "start": port_name})
		inside.append_array(_spread(sim, queue, seen, blind, dark))
		return inside
	else:
		seen[device.id + "/" + port_name] = true
		queue.append({"port": device.id + "/" + port_name, "hole": sim.port_at(device.id + "/" + port_name), "tag": 0, "cables": [], "passed": [], "start": port_name})
	return _spread(sim, queue, seen, blind, dark)


## True when what the other one sends also comes back to this side. It does not when a trunk
## takes a tag with the number of its native VLAN in, and sends that VLAN without one. `device` is one with an address: nobody hears a switch or a
## wall socket itself.
static func hears_back(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, entry: Dictionary,
		dark: bool = false) -> bool:
	var other: NetworkSim.SimDevice = sim.dev(str(entry["device"]))
	if device.outside or other.outside:
		return true
	# Without anybody who reads tags the way there is the way back. In a room with sixteen computers that is sixteen ways less.
	if not _reads_tags(device) and not _reads_tags(other) and not (entry["passed"] as Array).any(func(step: Dictionary) -> bool: return _reads_tags(sim.dev(str(step["device"])))):
		return true
	return segment(sim, other, str(entry["port"]), sim.net_of(other, int(entry["net"])), false, dark).any(func(found: Dictionary) -> bool:
		return str(found["device"]) == device.id and (int(found["net"]) == net.id if net != null else str(found["port"]) == port_name))


## The box where two devices on the same piece of network come together: the first one on the way from `from`
## that is more than a cable in the wall, and not only the antenna `from` hangs on. "" when they do not.
static func meeting(sim: NetworkSim, from: String, to: String) -> String:
	var device: NetworkSim.SimDevice = sim.dev(from)
	for entry: Dictionary in segment(sim, device, sim.own_port(device)):
		if str(entry["device"]) != to:
			continue
		var last: String = ""
		for step: Dictionary in entry["passed"]:
			if sim.device_kind(str(step["device"])) == "panel":
				continue
			last = str(step["device"])
			if str(sim.dev(last).info.get("wireless", "")) == "":
				return last
		return last
	return ""


## One end of a cable, for one tag. Most of what is sent has none.
static func _key(port_id: String, tag: int) -> String:
	return port_id if tag == 0 else "%s#%d" % [port_id, tag]


## Follows every cable in `queue` to its other end and on from there. "port" is where it goes out, and "hole" is that port itself, so that nobody has
## to look for it by its name again.
static func _spread(sim: NetworkSim, queue: Array[Dictionary], seen: Dictionary, blind: bool, dark: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	# Whoever asks only where the cables lead goes through the ports that the switches have shut to break a ring too.
	var rings: Dictionary = Rings.find(sim, dark) if not blind else Rings.NONE
	var spare: Dictionary = rings["spare"] as Dictionary
	var off: Dictionary = rings.get("off", {})
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front() as Dictionary
		var from_port: String = str(item["port"])
		var tag: int = int(item["tag"])
		var port: NetworkSim.SimPort = item["hole"]
		if port == null or port.cable_id < 0 or (not spare.is_empty() and spare.has(_key(from_port, tag))) or (not off.is_empty() and off.has(from_port)):
			continue
		var peer_id: String = sim.other_end(port.cable_id, from_port)
		var key: String = _key(peer_id, tag)
		if seen.has(key):
			continue
		seen[key] = true
		var cables: Array = (item["cables"] as Array).duplicate()
		cables.append(port.cable_id)
		var device: NetworkSim.SimDevice = sim.dev(sim.device_of(peer_id))
		if not dark and not sim.has_power(device.id):
			continue
		if not sim._met_tags:
			sim._met_tags = _reads_tags(device)
		var port_name: String = sim.port_name_of(peer_id)
		match device.kind:
			"switch":
				if device.ports.has(LabVlanIp.OWN):
					LabVlanIp.hear_own(device, port_name, item, cables, blind, rings["held"] as Dictionary, found)
				_flood(item, cables, device, port_name, device.port_order, "switch", queue, seen, blind, rings["held"] as Dictionary)
			"panel":
				# A wall socket is the same cable going on in the next room, tags and all.
				var out_name: String = other_side(device, port_name)
				var out_id: String = device.id + "/" + out_name
				var out_port: NetworkSim.SimPort = device.ports[out_name]
				if out_port.cable_id >= 0 and not seen.has(_key(out_id, tag)):
					seen[_key(out_id, tag)] = true
					var through: Array = (item["passed"] as Array).duplicate()
					through.append({"device": device.id, "in": port_name, "out": out_name, "kind": "wall"})
					queue.append({"port": out_id, "hole": out_port, "tag": tag, "cables": cables, "passed": through, "start": item["start"]})
			"fibrebox":
				if tag == 0 and IspLines.is_open(sim, sim.line_of(device)):
					var passed: Array = (item["passed"] as Array).duplicate()
					passed.append({"device": device.id, "in": port_name, "out": "", "kind": "fibre_out"})
					found.append(_entry(NetworkSim.ISP, IspLines.port_of(sim.line_of(device)), item, cables, passed))
			AirLink.KIND:
				AirLink.cross(sim, device, item, cables, queue, seen, dark)
			"nat_router":
				if device.managed:
					LabVlanIp.hear(device, port_name, item, cables, queue, seen, blind, rings["held"] as Dictionary, found)
					continue
				if port_name == NetworkSim.WAN:
					if tag == 0:
						found.append(_entry(device.id, port_name, item, cables, item["passed"]))
					continue
				for net: RouterNet in device.nets:
					var ports: PackedStringArray = sim.net_ports(device, net)
					if not ports.has(port_name):
						continue
					if net.tag == tag or blind:
						found.append(_entry(device.id, port_name, item, cables, item["passed"], net.id))
					# The first network's ports are one switch. One that knows of tags drops those it has no network for.
					if net.id == RouterNet.FIRST and (tag == 0 or device.net_limit == 1):
						_flood(item, cables, device, port_name, ports, "bridge", queue, seen, blind)
			"server":
				if tag == 0 and port_name == sim.own_port(device):
					found.append(_entry(device.id, port_name, item, cables, item["passed"]))
				for machine: NetworkSim.SimDevice in sim.hosting.machines(device.id):
					if Hosting.nic_of(machine) != port_name or (machine.vlan != tag and not blind):
						continue
					var into: Array = (item["passed"] as Array).duplicate()
					into.append({"device": device.id, "in": port_name, "out": "", "kind": "server_bridge"})
					found.append(_entry(machine.id, Hosting.PORT, item, cables, into))
			_:
				if tag == 0:
					found.append(_entry(device.id, port_name, item, cables, item["passed"]))
	return found


## What segment() says of one that it found.
static func _entry(device_id: String, port_name: String, item: Dictionary, cables: Array, passed: Array, net_id: int = 0) -> Dictionary:
	return {"device": device_id, "port": port_name, "net": net_id, "cables": cables, "passed": passed, "start": item["start"]}


## Where a wall socket comes out: "c3" in the cupboard is "r3" in the room.
static func other_side(panel: NetworkSim.SimDevice, port_name: String) -> String:
	var pairs: Dictionary = panel.info["pairs"] as Dictionary
	return str(pairs[port_name]) if pairs.has(port_name) else str(pairs.find_key(port_name))


## Who this port is cabled to, through any wall sockets on the way: {"port": the one at the far end,
## or "", "socket": the empty wall socket it comes out at instead, or ""}.
static func far_end(sim: NetworkSim, port_id: String) -> Dictionary:
	var peer: String = sim.peer_of(port_id)
	for step: int in sim._cables.size() + 1:
		if peer.is_empty() or sim.device_kind(sim.device_of(peer)) != "panel":
			return {"port": peer, "socket": ""}
		var panel: NetworkSim.SimDevice = sim.dev(sim.device_of(peer))
		var socket: String = other_side(panel, sim.port_name_of(peer))
		peer = sim.peer_of(panel.id + "/" + socket)
		if peer.is_empty():
			return {"port": "", "socket": sim.port_label(panel, socket)}
	return {"port": "", "socket": ""}


## Out through every other cabled port of a switch that carries it.
static func _flood(item: Dictionary, cables: Array, device: NetworkSim.SimDevice, in_name: String, ports: PackedStringArray, kind: String,
		queue: Array[Dictionary], seen: Dictionary, blind: bool, held: Dictionary = {}) -> void:
	var tag: int = int(item["tag"])
	var reads_tags: bool = device.managed and not blind
	var vlan: int = (device.ports[in_name] as NetworkSim.SimPort).vlan_of(tag) if reads_tags else 0
	if vlan < 0 or (reads_tags and (not device.knows(vlan) or (device.ports[in_name] as NetworkSim.SimPort).shut)):
		return
	if not held.is_empty() and (held.get(device.id + "/" + in_name, {}) as Dictionary).has(vlan):
		return
	for other_name: String in ports:
		var other: NetworkSim.SimPort = device.ports[other_name] as NetworkSim.SimPort
		if other.cable_id < 0 or other_name == in_name or (reads_tags and other.shut):
			continue
		var out_tag: int = other.tag_of(vlan) if reads_tags else tag
		var other_id: String = device.id + "/" + other_name
		var key: String = _key(other_id, out_tag)
		if out_tag < 0 or seen.has(key) or (not held.is_empty() and (held.get(other_id, {}) as Dictionary).has(vlan)):
			continue
		seen[key] = true
		var passed: Array = (item["passed"] as Array).duplicate()
		passed.append({"device": device.id, "in": in_name, "out": other_name, "kind": kind, "vlan": vlan, "tag": out_tag})
		queue.append({"port": other_id, "hole": other, "tag": out_tag, "cables": cables, "passed": passed, "start": item["start"]})


# ---------------------------------------------------------------------------
# Why nobody answered

## Why this side of a device cannot hear the one that has `address`. Returns {} when nobody
## has it, or when no cable leads there. Otherwise {"variant", "at": how many of the entry's
## "passed" it got through, "entry": the way the cables go, "values"}. `variant` names what
## stopped it and picks the words of VLAN_MISMATCH. For a port that is shut it is SHUT, and the words are those of PORT_SHUT.
static func why_not(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, address: int) -> Dictionary:
	for entry: Dictionary in segment(sim, device, port_name, net, true):
		if sim.answers_at(entry, address):
			return follow(sim, device, net, entry)
	return {}


## Send something the way the cables go and say where it stops.
static func follow(sim: NetworkSim, device: NetworkSim.SimDevice, net: RouterNet, entry: Dictionary) -> Dictionary:
	entry = entry.duplicate(true)  # what is written down on the way is only for this one
	var tag: int = net.tag if net != null else device.vlan
	var last: NetworkSim.SimDevice = sim.dev(str(entry["device"]))
	var passed: Array = entry["passed"] as Array
	var values: Dictionary = {"sender": device.name, "other": last.name, "tag": tag}
	var bare: Dictionary = {}  # the last trunk that sent it on without a tag
	if not passed.is_empty() and str(passed[0]["kind"]) == "own":
		# It was to leave a switch that has the address itself.
		var from: String = str(passed[0]["out"])
		var kept_in: String = LabVlanIp.held_in(sim, device, net, from, values)
		if kept_in != "":
			return {"variant": kept_in, "at": 0, "port": from, "entry": entry, "values": values}
		tag = (device.ports[from] as NetworkSim.SimPort).tag_of(net.tag if net != null else (device.ports[LabVlanIp.OWN] as NetworkSim.SimPort).vlan)
		passed.remove_at(0)
	for at: int in passed.size():
		var step: Dictionary = passed[at] as Dictionary
		var between: NetworkSim.SimDevice = sim.dev(str(step["device"]))
		values["at"] = between.name
		if str(step["kind"]) == "bridge" and tag > 0 and between.net_limit > 1:
			values.merge({"tag": tag, "in_port": sim.port_label(between, str(step["in"]))}, true)
			return {"variant": "no_net", "at": at, "entry": entry, "values": values}
		if not between.managed:
			continue
		var in_port: NetworkSim.SimPort = between.ports[str(step["in"])] as NetworkSim.SimPort
		var out_port: NetworkSim.SimPort = between.ports[str(step["out"])] as NetworkSim.SimPort
		var vlan: int = in_port.vlan_of(tag)
		values.merge({"tag": tag, "in_port": in_port.label, "out_port": out_port.label, "in_vlan": sim.vlan_text(between, vlan if vlan >= 0 else in_port.vlan),
				"out_vlan": sim.vlan_text(between, out_port.vlan)}, true)
		if in_port.shut:
			values["shut_port"] = in_port.label
			return {"variant": SHUT, "at": at, "entry": entry, "values": values}
		if sim.is_held_apart(between, in_port.name, values):
			return {"variant": APART, "at": at, "entry": entry, "values": values}
		if vlan < 0:
			var why: String = "tagged"
			if in_port.trunk:
				why = "not_allowed"
			return {"variant": why, "at": at, "entry": entry, "values": values}
		if not between.knows(vlan):
			values["gone"] = values["in_vlan"]
			return {"variant": GONE if not in_port.trunk else GONE + ("_tag" if tag > 0 else "_native"), "at": at, "entry": entry, "values": values}
		if out_port.shut:
			values["shut_port"] = out_port.label
			return {"variant": SHUT, "at": at, "port": out_port.name, "entry": entry, "values": values}
		if sim.is_held_apart(between, out_port.name, values):
			return {"variant": APART, "at": at, "port": out_port.name, "entry": entry, "values": values}
		if not out_port.trunk and not between.knows(out_port.vlan):
			values["gone"] = values["out_vlan"]
			return {"variant": GONE + "_out", "at": at, "port": out_port.name, "entry": entry, "values": values}
		if out_port.tag_of(vlan) < 0:
			# On a trunk it is the tag that says which VLAN it is in, or that there was none.
			var from: String = "" if not in_port.trunk else ("from_tag" if tag > 0 else "from_native")
			return {"variant": "trunk" if out_port.trunk else from, "at": at, "entry": entry, "values": values}
		tag = out_port.tag_of(vlan)
		bare = {"native": vlan, "at": between.name, "out_port": out_port.label} if out_port.trunk and tag == 0 else {}
		step["vlan"] = vlan
		step["tag"] = tag
	if entry.has("came_in"):
		return {"variant": LabVlanIp.refused(sim, last, entry, tag, values), "at": passed.size(), "entry": entry, "values": values}
	values.merge({"tag": tag, "at": last.name, "came": sim.tag_text(tag), "wants": sim.tag_text(0)}, true)
	var variant: String = "host"
	var wanted: int = last.vlan
	if last.kind == "nat_router" and str(entry["port"]) != NetworkSim.WAN:
		variant = "router"
		values["in_port"] = sim.port_label(last, str(entry["port"]))
		wanted = sim.net_of(last, int(entry["net"])).tag
		values["wants"] = sim.tag_text(wanted)
	elif passed.is_empty() and (entry["cables"] as Array).is_empty():
		variant = "inside"
		values["wants"] = sim.tag_text(last.vlan)
	elif last.kind == "vm":
		variant = "machine"
		values["wants"] = sim.tag_text(last.vlan)
	if variant in ["router", "machine"] and wanted > 0 and int(bare.get("native", 0)) == wanted:
		variant = "native"
		values.merge(bare, true)
	return {"variant": variant, "at": passed.size(), "entry": entry, "values": values}
