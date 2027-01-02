class_name Rings
extends RefCounted
## Where cables make a ring, which ports the switches shut to break it, and what stands still when nobody breaks it.
##
## What is sent to everybody goes out through every port of a switch but the one it came in by. In a ring it comes back and is sent on again, for
## ever, and nothing else gets through. A switch with settings guards against that: together they build a tree, with one way to each place, and shut the
## ports that are left over. That is spanning tree, and it is on in every VLAN from the start.
##
## A point is one VLAN of a switch with settings, or one tag at a box that passes tags on as they come: a switch without settings, and the LAN ports of a
## router's first network. A line is a cable between two points, with everything in the wall and in the air on its way, when what is sent on it is taken
## in at both ends. Two points with two ways between them are a ring.
##
## Everything here follows from how the cables go and what is set. Nothing is by chance, nothing takes time, and the order in which it was done
## does not matter. Nothing here changes anything. Wires asks which ports are shut, and Walk whether a piece of network stands still.

## What find() gives where there is no ring. Nobody changes it.
const NONE: Dictionary = {"held": {}, "spare": {}, "down": {}, "rings": [], "lines": []}
## How much further a link that comes and goes counts as than one that stays, so that it is the one that waits.
const SHAKY := 1000
## The result of a ping that comes to a ring that nothing gets through.
const CODE := "LOOP"

## Whether rings count at all: "open_loops" in data/site_work.json. A test can say otherwise, as with Errands.forced.
static var forced: int = -1


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_loops", false))


## Everything about the rings there are now:
## {"held": {port: {VLAN: the port of the same switch that already leads there}}: shut by a switch,
##  "spare": {port and tag: true}: a cable that nothing gets through, beside another way that works,
##  "down": {point: which of the rings}, "rings": see _name(), "lines": those at the places with a ring}.
##
## Counted once for each change of a cable, a setting or the power, however often it is asked for. `dark` is as in Wires.segment().
static func find(sim: NetworkSim, dark: bool = false) -> Dictionary:
	# A sheet in network mode counts its own rings, in LabRings, whatever the story has come to. What its switches shut is in LabTree.
	if not sim is LabSim and not is_open():
		return NONE
	if not sim._keeps_ways:
		Wires.look_again(sim)
	var key: String = "%d/%s/%s" % [int(dark) + 2 * int(sim._all_lit), sim._awake, sim._tried_out]
	if not sim._rings.has(key):
		sim._rings[key] = LabTree.find(sim as LabSim) if sim is LabSim else _count(sim, dark)
	return sim._rings[key] as Dictionary


# ---------------------------------------------------------------------------
# What the others ask

## The ring that keeps this side of a device from reaching anybody by cable, as in _name(), or {}. `net` is which of a router's inside networks it is.
static func at(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet = null, dark: bool = false) -> Dictionary:
	var found: Dictionary = find(sim, dark)
	if (found["down"] as Dictionary).is_empty():
		return {}
	var start: Dictionary = _start(sim, device, port_name, net, found, dark)
	return {} if start.is_empty() else (found["rings"] as Array)[int(found["down"][start["point"]])] as Dictionary


## The way from this side of a device to the ring that at() found: {"passed", "cables", "start"} as in Wires.segment(), then "device", the first box
## in the ring that it comes to, and "in" and "port", where it comes in and a port there that the ring goes through.
static func way_to(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet = null) -> Dictionary:
	var found: Dictionary = find(sim)
	var start: Dictionary = _start(sim, device, port_name, net, found, false)
	var ring: Dictionary = (found["rings"] as Array)[int(found["down"][start["point"]])] as Dictionary
	var in_ring: Dictionary = {}
	for step: Dictionary in ring["steps"]:
		for end: String in ["a", "b"]:
			in_ring.get_or_add(step[end], str(step[end + "_port"]))
	var queue: Array[Dictionary] = [start]
	var seen: Dictionary = {start["point"]: true}
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front() as Dictionary
		var point: String = str(item["point"])
		if in_ring.has(point):
			return {"passed": item["passed"], "cables": item["cables"], "start": item["start"], "device": point.get_slice("#", 0), "in": item["in"], "port": in_ring[point]}
		for line: Dictionary in found["lines"]:
			for end: Array in [["a", "b"], ["b", "a"]]:
				var next: String = str(line[end[1]])
				if str(line[end[0]]) != point or seen.has(next) or _is_held(found, line):
					continue
				seen[next] = true
				var out_name: String = sim.port_name_of(str(line[end[0] + "_port"]))
				var passed: Array = (item["passed"] as Array).duplicate()
				if str(item["in"]) != "":
					passed.append(_step(sim, point, str(item["in"]), out_name))
				passed.append_array(line["between"] if end[0] == "a" else _turned(line["between"] as Array))
				var cables: Array = (line["cables"] as Array).duplicate()
				if end[0] == "b":
					cables.reverse()
				queue.append({"point": next, "in": sim.port_name_of(str(line[end[1] + "_port"])), "passed": passed, "cables": (item["cables"] as Array) + cables,
						"start": item["start"] if str(item["start"]) != "" else out_name})
	return {"passed": [], "cables": [], "start": port_name, "device": device.id, "in": "", "port": ""}


## A box on the way to a ring, as in Wires.segment().
static func _step(sim: NetworkSim, point: String, in_name: String, out_name: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(point.get_slice("#", 0))
	var number: int = int(point.get_slice("#", 1))
	return {"device": device.id, "in": in_name, "out": out_name, "kind": "switch" if device.kind == "switch" else "bridge", "vlan": number if device.managed else 0,
			"tag": _out_of(sim, number, device.id + "/" + out_name)}


## True for a port that is shut in this VLAN.
static func holds(found: Dictionary, port_id: String, vlan: int) -> bool:
	return (found["held"] as Dictionary).has(port_id) and (found["held"][port_id] as Dictionary).has(vlan)


## What the state says of each port, only where there is something to say: {port: {"held": [{"vlan", "since"}]: the VLANs that a switch has shut it in,
## and the port of the same switch that already leads there; "waits": true when nothing at all gets through it for that reason;
## "storm": true when what is sent on it goes round and round}}.
static func marks(sim: NetworkSim) -> Dictionary:
	var found: Dictionary = find(sim)
	var out: Dictionary = {}
	for port_id: String in found["held"]:
		var held: Array = []
		var ids: Array = (found["held"][port_id] as Dictionary).keys()
		ids.sort()
		for id: int in ids:
			held.append({"vlan": id, "since": found["held"][port_id][id]})
		out[port_id] = {"held": held}
		if not _lets_any(sim, port_id, found["held"][port_id] as Dictionary):
			out[port_id]["waits"] = true
	for port_id: String in _loud(sim, found):
		(out.get_or_add(port_id, {}) as Dictionary)["storm"] = true
	return out


## Every ring that stands still now, as in _name(). For whoever tells the story.
static func storms(sim: NetworkSim) -> Array:
	return find(sim)["rings"] as Array


## What is said of a ring: "shape", which picks the words, is "" for two cables side by side, "self" for one from a switch back to itself, and "round" for
## one that goes by other boxes. The rest are the names in those words.
static func values(sim: NetworkSim, ring: Dictionary) -> Dictionary:
	var steps: Array = ring["steps"] as Array
	var names: Array = (ring["devices"] as Array).map(func(id: String) -> String: return sim.device_name(id))
	var label: Callable = func(port_id: String) -> String: return sim.port_label(sim.dev(sim.device_of(port_id)), sim.port_name_of(port_id))
	var out: Dictionary = {"shape": "self" if steps.size() == 1 else "" if steps.size() == 2 else "round", "ring_a": names[0], "ring_b": names[1 % names.size()],
			"a_first": label.call(str(steps[0]["a_port"])), "b_first": label.call(str(steps[0]["b_port"])),
			"a_second": label.call(str(steps[-1]["b_port"])), "b_second": label.call(str(steps[1 % steps.size()]["a_port"])),
			"by_way": "", "pull": label.call(str(ring["pull"])), "pull_at": names[0]}
	var between: Array = names.slice(2)
	between.reverse()  # told from the first of the two
	out["by_way"] = between[0] if between.size() == 1 else "" if between.is_empty() else "%s and %s" % [", ".join(between.slice(0, -1)), between[-1]]
	return out


## The words for a ring, as in data/result_codes.json: "title", "plain", "check" or "hop".
static func text(sim: NetworkSim, ring: Dictionary, key: String) -> String:
	var said: Dictionary = values(sim, ring)
	return TraceWords._code_text(sim, CODE, key, said, str(said["shape"]))


# ---------------------------------------------------------------------------
# Points and lines

## Where something that this side of a device sends comes in first, when that stands still: {"point", "in", "passed", "cables", "start"}, or {}.
static func _start(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, found: Dictionary, dark: bool) -> Dictionary:
	var down: Dictionary = found["down"] as Dictionary
	var ports: PackedStringArray = [port_name]
	var tag: int = 0
	var from: String = device.id
	var before: Array = []
	if device.kind == "nat_router" and port_name != NetworkSim.WAN:
		if net == null:
			return {}
		tag = net.tag
		var own: String = _point(device.id, tag)
		if net.id == RouterNet.FIRST and down.has(own):
			return {"point": own, "in": "", "passed": [], "cables": [], "start": ""}
		ports = sim.net_ports(device, net)
	elif device.kind == "vm":
		tag = device.vlan
		from = Hosting.host_of(device)
		ports = [Hosting.nic_of(device)]
		before = [{"device": from, "in": "", "out": ports[0], "kind": "server_bridge"}]
	elif device.kind == "isp":
		from = IspLines.box_of(sim, IspLines.site_at(port_name))
		if not IspLines.is_open(sim, IspLines.site_at(port_name)) or not (dark or sim.has_power(from)):
			return {}
		ports = [sim.dev(from).port_order[0]]
		before = [{"device": from, "in": "", "out": ports[0], "kind": "fibre_in"}]
	if not dark and not sim.has_power(from):
		return {}
	for out_name: String in ports:
		var far: Dictionary = _far(sim, from + "/" + out_name, dark)
		if far.is_empty() or bool(far["dead"]):
			continue
		var point: String = _into(sim, str(far["port"]), tag)
		if point != "" and down.has(point):
			return {"point": point, "in": sim.port_name_of(str(far["port"])), "passed": before + (far["between"] as Array), "cables": far["cables"],
					"start": port_name if device.kind in ["vm", "isp"] else out_name}
	return {}


static func _point(device_id: String, number: int) -> String:
	return "%s#%d" % [device_id, number]


## The other end of what is plugged in here, through wall sockets and over the air: {"port", "cables", "between": what is passed on the way, as in
## Wires.segment(), "dead": true when nothing gets that far, "shaky": true when it comes and goes}, or {} when it ends in the wall or in the air.
static func _far(sim: NetworkSim, port_id: String, dark: bool) -> Dictionary:
	var out: Dictionary = {"port": "", "cables": [], "between": [], "dead": false, "shaky": false}
	var at_port: String = port_id
	while true:
		var hole: NetworkSim.SimPort = sim.port_at(at_port)
		if hole == null or hole.cable_id < 0 or (out["cables"] as Array).has(hole.cable_id):
			return {}
		(out["cables"] as Array).append(hole.cable_id)
		var fault: String = CableLength.fault(sim, hole.cable_id, CableLength.View.WORST)
		out["dead"] = bool(out["dead"]) or fault == CableLength.NEVER
		out["shaky"] = bool(out["shaky"]) or fault == CableLength.FLAPS
		var peer: String = sim.other_end(hole.cable_id, at_port)
		var device: NetworkSim.SimDevice = sim.dev(sim.device_of(peer))
		var in_name: String = sim.port_name_of(peer)
		match device.kind:
			"panel":
				var socket: String = Wires.other_side(device, in_name)
				(out["between"] as Array).append({"device": device.id, "in": in_name, "out": socket, "kind": "wall"})
				at_port = device.id + "/" + socket
			AirLink.KIND:
				if not AirLink.is_up(sim, device.id, dark):
					return {}
				var other: String = AirLink.other(sim, device.id)
				(out["between"] as Array).append({"device": device.id, "in": AirLink.LAN, "out": "", "kind": "air_out"})
				(out["between"] as Array).append({"device": other, "in": "", "out": AirLink.LAN, "kind": "air_in"})
				at_port = other + "/" + AirLink.LAN
			_:
				out["port"] = peer
				return out
	return {}


## The same things in the other direction.
static func _turned(between: Array) -> Array:
	var out: Array = []
	for step: Dictionary in between:
		var turned: Dictionary = step.duplicate()
		turned["in"] = step["out"]
		turned["out"] = step["in"]
		turned["kind"] = {"air_out": "air_in", "air_in": "air_out"}.get(step["kind"], step["kind"])
		out.push_front(turned)
	return out


## The ports of a box that are one switch: all that are not shut down, or a router's first network. None for anything else.
static func _bridged(sim: NetworkSim, device: NetworkSim.SimDevice) -> PackedStringArray:
	if device.kind == "switch":
		return device.port_order
	return sim.net_ports(device, device.nets[0]) if device.kind == "nat_router" and not device.nets.is_empty() else PackedStringArray()


## The point that something with this tag is in when it comes in at a port, or "" when it goes no further there.
static func _into(sim: NetworkSim, port_id: String, tag: int) -> String:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var hole: NetworkSim.SimPort = sim.port_at(port_id)
	if device.managed:
		var vlan: int = hole.vlan_of(tag) if not hole.shut else -1
		return _point(device.id, vlan) if vlan >= 0 and device.knows(vlan) else ""
	if device.kind == "switch":
		return _point(device.id, tag)
	return _point(device.id, tag) if (tag == 0 or device.net_limit == 1) and _bridged(sim, device).has(sim.port_name_of(port_id)) else ""


## The tag that something in this point goes out with at a port, or -1.
static func _out_of(sim: NetworkSim, number: int, port_id: String) -> int:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var hole: NetworkSim.SimPort = sim.port_at(port_id)
	if device.managed:
		return hole.tag_of(number) if not hole.shut and device.knows(number) else -1
	return number


## What can be in a box: its VLANs, or the tags that anybody uses.
static func _numbers(device: NetworkSim.SimDevice, tags: Array) -> Array:
	if device.managed:
		return device.vlans.map(func(vlan: Dictionary) -> int: return int(vlan["id"]))
	return tags if device.kind == "switch" or device.net_limit == 1 else [0]


## Every tag that something in the network can have.
static func _tags(sim: NetworkSim) -> Array:
	var out: Dictionary = {0: true}
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		out[machine.vlan] = true
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim.dev(device_id)
		for net: RouterNet in device.nets:
			out[net.tag] = true
		for vlan: Dictionary in device.vlans if device.managed else []:
			out[int(vlan["id"])] = true
	var tags: Array = out.keys()
	tags.sort()
	return tags


## A cable between two boxes for each thing that both ends carry: {"a", "b": the points, "a_port", "b_port", "cables", "between": from a to b, "shaky"}.
static func _lines_of(sim: NetworkSim, edge: Dictionary, tags: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(str(edge["a_port"])))
	for number: int in _numbers(device, tags):
		var tag: int = _out_of(sim, number, str(edge["a_port"]))
		var there: String = _into(sim, str(edge["b_port"]), tag) if tag >= 0 else ""
		if there == "":
			continue
		# What is taken in and never comes back makes no ring, and no way for an answer.
		var back: int = _out_of(sim, int(there.get_slice("#", 1)), str(edge["b_port"]))
		if back >= 0 and _into(sim, str(edge["a_port"]), back) == _point(device.id, number):
			out.append({"a": _point(device.id, number), "b": there}.merged(edge))
	return out


## True when something else than what is shut still gets out at this port to somebody who takes it.
static func _lets_any(sim: NetworkSim, port_id: String, held: Dictionary) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var far: Dictionary = _far(sim, port_id, false)
	if far.is_empty():
		return false
	for vlan: Dictionary in device.vlans:
		var tag: int = _out_of(sim, int(vlan["id"]), port_id) if not held.has(int(vlan["id"])) else -1
		if tag >= 0 and _takes(sim, str(far["port"]), tag):
			return true
	return false


## True when somebody or something behind this port takes what has this tag.
static func _takes(sim: NetworkSim, port_id: String, tag: int) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	var port_name: String = sim.port_name_of(port_id)
	match device.kind:
		"switch":
			return _into(sim, port_id, tag) != ""
		"nat_router":
			return tag == 0 if port_name == NetworkSim.WAN else _into(sim, port_id, tag) != "" or device.nets.any(func(net: RouterNet) -> bool: return net.tag == tag and sim.net_ports(device, net).has(port_name))
		"server":
			return (tag == 0 and port_name == sim.own_port(device)) or sim.hosting.machines(device.id).any(func(machine: NetworkSim.SimDevice) -> bool: return Hosting.nic_of(machine) == port_name and machine.vlan == tag)
	return tag == 0


## Every port that what goes round and round comes out through or in at.
static func _loud(sim: NetworkSim, found: Dictionary) -> Array:
	var out: Dictionary = {}
	for point: String in found["down"]:
		var device: NetworkSim.SimDevice = sim.dev(point.get_slice("#", 0))
		var number: int = int(point.get_slice("#", 1))
		for port_name: String in _bridged(sim, device):
			var port_id: String = device.id + "/" + port_name
			if (device.ports[port_name] as NetworkSim.SimPort).cable_id < 0 or _out_of(sim, number, port_id) < 0 or holds(found, port_id, number):
				continue
			var far: Dictionary = _far(sim, port_id, false)
			if not far.is_empty() and not bool(far["dead"]) and sim.has_power(sim.device_of(str(far["port"]))):
				out[port_id] = true
				if not (found["held"] as Dictionary).has(far["port"]):
					out[far["port"]] = true
	return out.keys()


# ---------------------------------------------------------------------------
# Counting

static func _count(sim: NetworkSim, dark: bool) -> Dictionary:
	var edges: Array[Dictionary] = []
	var dead: Array[Dictionary] = []
	var joined: Dictionary = {}
	var round_here: Dictionary = {}  # the boxes that some second way leads to
	var done: Dictionary = {}
	for device_id: String in sim._device_order:
		var device: NetworkSim.SimDevice = sim.dev(device_id)
		if not device.kind in ["switch", "nat_router"]:
			continue
		for port_name: String in _bridged(sim, device):
			var port_id: String = device_id + "/" + port_name
			if (device.ports[port_name] as NetworkSim.SimPort).cable_id < 0 or done.has(port_id) or not (dark or sim.has_power(device_id)):
				continue
			var far: Dictionary = _far(sim, port_id, dark)
			var other: NetworkSim.SimDevice = sim.dev(sim.device_of(str(far["port"]))) if not far.is_empty() else null
			if other == null or not _bridged(sim, other).has(sim.port_name_of(str(far["port"]))) or not (dark or sim.has_power(other.id)):
				continue
			done[far["port"]] = true
			var edge: Dictionary = {"a_port": port_id, "b_port": far["port"], "cables": far["cables"], "between": far["between"], "shaky": far["shaky"]}
			if bool(far["dead"]):
				dead.append(edge)
				continue
			edges.append(edge)
			if not _join(joined, device_id, other.id):
				round_here[device_id] = true
	if round_here.is_empty() and dead.is_empty():
		return NONE
	# Only where there is a second way at all is it worth looking at each VLAN.
	var here: Dictionary = {}
	for device_id: String in round_here:
		here[_root(joined, device_id)] = true
	var tags: Array = _tags(sim)
	var lines: Array[Dictionary] = []
	for edge: Dictionary in edges:
		if here.has(_root(joined, sim.device_of(str(edge["a_port"])))):
			lines.append_array(_lines_of(sim, edge, tags))
	var out: Dictionary = {"held": _tree(sim, lines), "spare": {}, "down": {}, "rings": [], "lines": lines}
	_what_is_left(sim, out)
	_beside_the_dead(sim, out, edges, dead, tags)
	return out


## The end of the string of others that this one is joined to.
static func _root(joined: Dictionary, one: String) -> String:
	while joined.get(one, one) != one:
		one = joined[one]
	return one


## Joins two. False when they were joined before.
static func _join(joined: Dictionary, a: String, b: String) -> bool:
	var ends: Array[String] = [_root(joined, a), _root(joined, b)]
	joined[ends[0]] = ends[1]
	return ends[0] != ends[1]


## Which ports the switches with spanning tree shut: {port: {VLAN: the port that already leads there}}.
##
## The first of the switches is the root of the tree. Every other one keeps its shortest way there. Each piece between them, which is one cable or
## everything that hangs together without spanning tree, is served by the switch that is nearest to the root. All other ports are shut. Between two that
## are as near, the one that comes first wins, and then the lowest port of whoever is at the other end, and then the lowest of its own.
static func _tree(sim: NetworkSim, lines: Array[Dictionary]) -> Dictionary:
	var order: Dictionary = {}
	var ends: Array[Dictionary] = []  # {"point", "port", "at": which of its ports it is, "piece", "far": how much further it is that way}
	var lumps: Dictionary = {}
	for line: Dictionary in lines:
		if not _guards(sim, str(line["a"])) and not _guards(sim, str(line["b"])):
			_join(lumps, str(line["a"]), str(line["b"]))
	for i: int in lines.size():
		var line: Dictionary = lines[i]
		var guards: Array[bool] = [_guards(sim, str(line["a"])), _guards(sim, str(line["b"]))]
		for side: int in 2:
			if not guards[side]:
				continue
			var end: String = ["a", "b"][side]
			var port_id: String = str(line[end + "_port"])
			var piece: String = "cable %d" % i if guards[1 - side] else _root(lumps, str(line[["b", "a"][side]]))
			ends.append({"point": line[end], "port": port_id, "at": sim.dev(sim.device_of(port_id)).port_order.find(sim.port_name_of(port_id)), "piece": piece,
					"far": SHAKY if bool(line["shaky"]) else 1})
			order[line[end]] = [sim._device_order.find(sim.device_of(port_id)), int(str(line[end]).get_slice("#", 1))]
	var points: Array = order.keys()
	points.sort_custom(func(a: String, b: String) -> bool: return order[a] < order[b])
	var far: Dictionary = {}  # how far each switch is from the root
	var piece_far: Dictionary = {}
	for root: String in points:
		if far.has(root):
			continue
		far[root] = 0
		var changed: bool = true
		while changed:
			changed = false
			for end: Dictionary in ends:
				if far.has(end["point"]) and int(far[end["point"]]) < int(piece_far.get(end["piece"], 1 << 40)):
					piece_far[end["piece"]] = far[end["point"]]
					changed = true
				if piece_far.has(end["piece"]) and int(piece_far[end["piece"]]) + int(end["far"]) < int(far.get(end["point"], 1 << 40)):
					far[end["point"]] = int(piece_far[end["piece"]]) + int(end["far"])
					changed = true
	var serves: Dictionary = {}  # piece -> the port that leads there from the root
	for end: Dictionary in ends:
		var best: Dictionary = serves.get(end["piece"], {}) as Dictionary
		if best.is_empty() or [far[end["point"]], order[end["point"]], end["at"]] < [far[best["point"]], order[best["point"]], best["at"]]:
			serves[end["piece"]] = end
	var ways: Dictionary = {}  # switch -> its port towards the root
	for end: Dictionary in ends:
		if int(far[end["point"]]) == 0:
			continue
		var best: Dictionary = ways.get(end["point"], {}) as Dictionary
		if best.is_empty() or _worth(end, serves, far, piece_far, order) < _worth(best, serves, far, piece_far, order):
			ways[end["point"]] = end
	var held: Dictionary = {}
	for end: Dictionary in ends:
		var serving: Dictionary = serves[end["piece"]] as Dictionary
		if is_same(serving, end) or is_same(ways.get(end["point"]), end):
			continue
		var since: Dictionary = serving if serving["point"] == end["point"] else ways[end["point"]] as Dictionary
		(held.get_or_add(end["port"], {}) as Dictionary)[int(str(end["point"]).get_slice("#", 1))] = sim.port_name_of(str(since["port"]))
	return held


## How good a way to the root is. The lowest is the best.
static func _worth(end: Dictionary, serves: Dictionary, far: Dictionary, piece_far: Dictionary, order: Dictionary) -> Array:
	var serving: Dictionary = serves[end["piece"]] as Dictionary
	return [int(piece_far[end["piece"]]) + int(end["far"]), order[serving["point"]], serving["at"], end["at"]]


## True for a VLAN of a switch that has spanning tree on in it.
static func _guards(sim: NetworkSim, point: String) -> bool:
	var device: NetworkSim.SimDevice = sim.dev(point.get_slice("#", 0))
	return device.managed and not device.stp_off.has(int(point.get_slice("#", 1)))


static func _is_held(found: Dictionary, line: Dictionary) -> bool:
	for end: String in ["a", "b"]:
		if holds(found, str(line[end + "_port"]), int(str(line[end]).get_slice("#", 1))):
			return true
	return false


## A ring that is still there after the switches have shut what they shut. Everything joined to it stands still.
static func _what_is_left(sim: NetworkSim, out: Dictionary) -> void:
	var joined: Dictionary = {}
	var closing: Array[Dictionary] = []
	var open: Array[Dictionary] = []
	for line: Dictionary in out["lines"]:
		if _is_held(out, line):
			continue
		if not _join(joined, str(line["a"]), str(line["b"])):
			closing.append(line)
		open.append(line)
	if closing.is_empty():
		return
	var ring_of: Dictionary = {}
	for line: Dictionary in closing:
		var piece: String = _root(joined, str(line["a"]))
		var steps: Array[Dictionary] = _round(line, open)
		if not ring_of.has(piece) or steps.size() < ((out["rings"] as Array)[ring_of[piece]]["steps"] as Array).size():
			var ring: Dictionary = _name(sim, steps)
			if ring_of.has(piece):
				out["rings"][ring_of[piece]] = ring
			else:
				ring_of[piece] = (out["rings"] as Array).size()
				(out["rings"] as Array).append(ring)
	for line: Dictionary in open:
		for end: String in ["a", "b"]:
			var piece: String = _root(joined, str(line[end]))
			if ring_of.has(piece):
				out["down"][line[end]] = ring_of[piece]


## The shortest way round that this line is a part of, as lines that begin where the last one ended.
static func _round(line: Dictionary, open: Array[Dictionary]) -> Array[Dictionary]:
	if str(line["a"]) == str(line["b"]):
		return [line]
	var queue: Array[Array] = [[line["b"], [line]]]
	var seen: Dictionary = {line["b"]: true}
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		for next: Dictionary in open:
			if is_same(next, line):
				continue
			for turned: bool in [false, true]:
				var from: String = str(next["b" if turned else "a"])
				var to: String = str(next["a" if turned else "b"])
				if from != str(item[0]) or seen.has(to):
					continue
				var way: Array = (item[1] as Array) + [_turned_line(next) if turned else next]
				if to == str(line["a"]):
					var steps: Array[Dictionary] = []
					steps.assign(way)
					return steps
				seen[to] = true
				queue.append([to, way])
	return [line]


static func _turned_line(line: Dictionary) -> Dictionary:
	var out: Dictionary = line.duplicate()
	for pair: Array in [["a", "b"], ["b", "a"], ["a_port", "b_port"], ["b_port", "a_port"]]:
		out[pair[0]] = line[pair[1]]
	out["between"] = _turned(line["between"] as Array)
	var cables: Array = (line["cables"] as Array).duplicate()
	cables.reverse()
	out["cables"] = cables
	return out


## One ring: {"steps": the lines round, from the first of its boxes and out through its lowest port,
##  "devices": the boxes in it, "ports": every port that it goes through, "pull": the port of the first box whose cable to pull}.
static func _name(sim: NetworkSim, steps: Array[Dictionary]) -> Dictionary:
	var first: int = 0
	for i: int in steps.size():
		if sim._device_order.find(str(steps[i]["a"]).get_slice("#", 0)) < sim._device_order.find(str(steps[first]["a"]).get_slice("#", 0)):
			first = i
	var turned: Array[Dictionary] = steps.slice(first) + steps.slice(0, first)
	var order: PackedStringArray = sim.dev(str(turned[0]["a"]).get_slice("#", 0)).port_order
	if order.find(sim.port_name_of(str(turned[-1]["b_port"]))) < order.find(sim.port_name_of(str(turned[0]["a_port"]))):
		turned.reverse()
		turned.assign(turned.map(_turned_line))
	var devices: Array[String] = []
	var ports: Array[String] = []
	for step: Dictionary in turned:
		devices.append(str(step["a"]).get_slice("#", 0))
		ports.append(str(step["a_port"]))
		ports.append(str(step["b_port"]))
	return {"steps": turned, "devices": devices, "ports": ports, "pull": turned[-1]["b_port"]}


## A cable that nothing gets through, because it is too long, has no light and makes no ring. Where there is another way that works, that one is taken.
static func _beside_the_dead(sim: NetworkSim, out: Dictionary, edges: Array[Dictionary], dead: Array[Dictionary], tags: Array) -> void:
	if dead.is_empty():
		return
	var joined: Dictionary = {}
	for edge: Dictionary in edges:
		for line: Dictionary in _lines_of(sim, edge, tags):
			_join(joined, str(line["a"]), str(line["b"]))
	for edge: Dictionary in dead:
		for line: Dictionary in _lines_of(sim, edge, tags):
			if _root(joined, str(line["a"])) == _root(joined, str(line["b"])):
				for end: String in ["a", "b"]:
					var port_id: String = str(line[end + "_port"])
					out["spare"][Wires._key(port_id, _out_of(sim, int(str(line[end]).get_slice("#", 1)), port_id))] = true
