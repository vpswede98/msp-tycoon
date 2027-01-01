class_name LabRings
extends RefCounted
## Where cables on a sheet make a ring, and what can be said about it.
##
## A ring of switches that all have spanning tree on works: they shut what is left over, and LabTree says which port that is. One where nobody has it stops everything on that piece
## of network. When some have it and some do not, it depends on whether the others pass on what spanning tree sends, and nobody can say that of a
## switch without knowing the make. Then the answer is that the sheet does not know.
##
## A point is one VLAN of a switch with settings, or one tag at a box that passes tags on as they come. A line is a cable that carries something
## between two points in both directions.

const LOOP := "LOOP"
const NOT_KNOWN := "NOT_KNOWN"


## {"rings": [{"code", "devices", "cables", "pull": a port in it}], "stuck": {point: which of the rings}}
static func find(sim: LabSim) -> Dictionary:
	var out: Dictionary = {"rings": [], "stuck": {}}
	var sorted: Array[Array] = [[], [], []]  # nobody at either end guards, both do, one does
	for line: Dictionary in lines(sim, LabBundle.find(sim)):
		var guards: int = int(_guards(sim, line["a"])) + int(_guards(sim, line["b"]))
		sorted[[0, 2, 1][guards]].append(line)
	var joined: Dictionary = {}
	var laid: Array[Dictionary] = []
	var found: Array[Dictionary] = []
	for kind: int in 3:
		for line: Dictionary in sorted[kind]:
			var ends: Array[String] = [_root(joined, line["a"]), _root(joined, line["b"])]
			if ends[0] != ends[1]:
				joined[ends[0]] = ends[1]
			elif kind != 1:
				found.append(_ring(sim, line, laid).merged({"code": LOOP if kind == 0 else NOT_KNOWN, "point": line["a"]}))
			laid.append(line)
	var of_piece: Dictionary = {}
	for ring: Dictionary in found:
		# The ones that surely stop everything come first, so they are what is said of a piece with both.
		of_piece.get_or_add(_root(joined, ring["point"]), (out["rings"] as Array).size())
		(out["rings"] as Array).append(ring)
	for line: Dictionary in laid:
		for end: String in ["a", "b"]:
			if of_piece.has(_root(joined, line[end])):
				out["stuck"][line[end]] = of_piece[_root(joined, line[end])]
	return out


## The ring that this side of a device sends into, or {}.
static func at(sim: LabSim, found: Dictionary, device: NetworkSim.SimDevice, port_name: String, net: RouterNet) -> Dictionary:
	var stuck: Dictionary = found["stuck"]
	if stuck.is_empty():
		return {}
	var ports: PackedStringArray = [port_name]
	var tag: int = 0
	var from: String = device.id
	if LabVlanIp.leaves(device, port_name, net):
		var its_own: String = _point(device.id, LabVlanIp._vlan_of(device, net))
		return found["rings"][stuck[its_own]] if stuck.has(its_own) else {}
	if device.kind == "nat_router" and port_name != NetworkSim.WAN:
		if net == null:
			return {}
		tag = net.tag
		if net.id == RouterNet.FIRST and stuck.has(_point(device.id, 0)):
			return found["rings"][stuck[_point(device.id, 0)]]
		ports = sim.net_ports(device, net)
	elif device.kind == "vm":
		tag = device.vlan
		from = Hosting.host_of(device)
		ports = [Hosting.nic_of(device)]
	elif device.kind == "isp":
		from = IspLines.site_at(port_name)
		ports = ["lan"]
	for name: String in ports:
		var peer: String = sim.peer_of(from + "/" + name)
		var point: String = _into(sim, peer, tag) if peer != "" else ""
		if stuck.has(point):
			return found["rings"][stuck[point]]
	return {}


## The names in the words for a ring.
static func values(sim: LabSim, ring: Dictionary) -> Dictionary:
	var names: Array = (ring["devices"] as Array).map(func(id: String) -> String: return sim.device_name(id))
	var box: NetworkSim.SimDevice = sim.dev(sim.device_of(ring["pull"]))
	return {"names": names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]], "pull": sim.port_label(box, sim.port_name_of(ring["pull"])), "pull_at": box.name}


## The shortest way round that this line closes.
static func _ring(sim: LabSim, line: Dictionary, laid: Array[Dictionary]) -> Dictionary:
	var queue: Array[Array] = [[line["b"], [line["cable"]], [line["b"]]]]
	var seen: Dictionary = {line["b"]: true}
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		if item[0] == line["a"]:
			return _named(sim, item[2], item[1], line["a_port"])
		for next: Dictionary in laid:
			for way: Array in [["a", "b"], ["b", "a"]]:
				if next[way[0]] == item[0] and not seen.has(next[way[1]]):
					seen[next[way[1]]] = true
					queue.append([next[way[1]], item[1] + [next["cable"]], item[2] + [next[way[1]]]])
	return _named(sim, [line["a"], line["b"]], [line["cable"]], line["a_port"])


static func _named(sim: LabSim, points: Array, cables: Array, pull: String) -> Dictionary:
	var devices: Array = []
	for id: String in sim.ids():
		if points.any(func(point: String) -> bool: return point.get_slice("#", 0) == id):
			devices.append(id)
	return {"devices": devices, "cables": cables, "pull": pull}


static func _root(joined: Dictionary, one: String) -> String:
	while joined.has(one):
		one = joined[one]
	return one


static func _point(device_id: String, number: int) -> String:
	return "%s#%d" % [device_id, number]


static func _guards(sim: LabSim, point: String) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(point.get_slice("#", 0))
	return device.managed and not device.stp_off.has(point.get_slice("#", 1).to_int())


## Every line there is. Cables that count as one, as in LabBundle, are one.
static func lines(sim: LabSim, joined: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tags: Array = _tags(sim)
	for cable_id: int in sim._cables:
		if not (joined["skip"] as Dictionary).has(cable_id):
			out.append_array(_lines_of(sim, cable_id, tags))
	return out


static func _tags(sim: LabSim) -> Array:
	var out: Dictionary = {0: true}
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		out[machine.vlan] = true
	for id: String in sim.ids():
		for net: RouterNet in sim.dev(id).nets:
			out[net.tag] = true
		for vlan: Dictionary in sim.dev(id).vlans if sim.dev(id).managed else []:
			out[int(vlan["id"])] = true
	return out.keys()


static func _lines_of(sim: LabSim, cable_id: int, tags: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a_port: String = str(sim._cables[cable_id]["a"])
	var b_port: String = str(sim._cables[cable_id]["b"])
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(a_port))
	var other: NetworkSim.SimDevice = sim.dev(sim.device_of(b_port))
	if not device.kind in ["switch", "nat_router"] or not other.kind in ["switch", "nat_router"] or not sim.has_power(device.id) or not sim.has_power(other.id):
		return out
	var numbers: Array = device.vlans.map(func(vlan: Dictionary) -> int: return int(vlan["id"])) if device.managed else tags
	for number: int in numbers:
		var tag: int = _out_of(sim, number, a_port)
		var there: String = _into(sim, b_port, tag) if tag >= 0 else ""
		if there == "":
			continue
		var back: int = _out_of(sim, there.get_slice("#", 1).to_int(), b_port)
		if back >= 0 and _into(sim, a_port, back) == _point(device.id, number):
			out.append({"a": _point(device.id, number), "b": there, "cable": cable_id, "a_port": a_port, "b_port": b_port})
	return out


## The point that something with this tag is in when it comes in here, or "" when it goes no further.
static func _into(sim: LabSim, port_id: String, tag: int) -> String:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var hole: NetworkSim.SimPort = sim.port_at(port_id)
	if device.managed:
		var vlan: int = hole.vlan_of(tag) if not hole.shut else -1
		return _point(device.id, vlan) if vlan >= 0 and device.knows(vlan) else ""
	if device.kind == "switch":
		return _point(device.id, tag)
	if device.kind != "nat_router" or (tag != 0 and device.net_limit > 1) or sim.is_routed(device) or not sim.net_ports(device, device.nets[0]).has(sim.port_name_of(port_id)):
		return ""
	return _point(device.id, tag)


## The tag that something in this point goes out with here, or -1.
static func _out_of(sim: LabSim, number: int, port_id: String) -> int:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var hole: NetworkSim.SimPort = sim.port_at(port_id)
	if device.managed:
		return hole.tag_of(number) if not hole.shut and device.knows(number) else -1
	if device.kind == "switch":
		return number
	return number if _into(sim, port_id, number) != "" else -1
