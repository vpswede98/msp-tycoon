class_name LooseEnds
extends RefCounted
## Where the cables lead, whatever is set in the boxes. A plug that hangs loose can be seen, so nobody has to ask for a ping about it.


## Every device the cables from this one lead to, nearest first and itself with them: on through switches and the wall, and no further than a router.
static func reached(sim: NetworkSim, from: String) -> Array[String]:
	var out: Array[String] = []
	var ends: Array[String] = _ports(sim, from)
	out.append(from)
	while not ends.is_empty():
		var peer: String = sim.peer_of(ends.pop_front())
		if peer == "":
			continue
		var id: String = sim.device_of(peer)
		if sim.device_kind(id) == "panel":
			var other: String = Wires.other_side(sim.dev(id), peer.get_slice("/", 1))
			if other != "":
				ends.append(id + "/" + other)
			continue
		if out.has(id):
			continue
		out.append(id)
		if sim.device_kind(id) == "switch":
			ends.append_array(_ports(sim, id))
	return out


static func _ports(sim: NetworkSim, id: String) -> Array[String]:
	var out: Array[String] = []
	for port_name: String in sim.dev(id).port_order:
		out.append(id + "/" + port_name)
	return out


## The last switch the cables lead to, or "".
static func last_switch(sim: NetworkSim, ids: Array[String]) -> String:
	for at: int in range(ids.size() - 1, -1, -1):
		if sim.device_kind(ids[at]) == "switch":
			return ids[at]
	return ""


## What hangs loose for something the clinic needs, when no router that is set to lead out can be reached: {"title", "check"}, or {}.
static func at_clinic(sim: NetworkSim, need: Dictionary) -> Dictionary:
	for key: String in ["from", "to"]:
		var id: String = str(need.get(key, ""))
		if id == "":
			continue
		if sim.peer_of(id + "/" + sim.dev(id).port_order[0]) == "":
			return _words("device", id)
		var ids: Array[String] = reached(sim, id)
		var other: String = str(need.get("to" if key == "from" else "from", ""))
		var box: String = last_switch(sim, ids)
		var routers: Array = ids.filter(func(one: String) -> bool: return sim.device_kind(one) == "nat_router" and sim.dev(one).wan_mode != "none")
		if routers.is_empty():
			if box != "" and not ids.has(other):
				return _words("apart", box)
		elif other == "" and routers.all(func(one: String) -> bool: return sim.peer_of(one + "/" + NetworkSim.WAN) == ""):
			return _words("line", str(routers[0]))
	return {}


static func _words(what: String, id: String) -> Dictionary:
	var words: Dictionary = OutWork.read_file(OutWork.STEPS_PATH)["clinic_loose"][what]
	return {"title": str(words["what"]).format({"box": OutWork.things_text([id])}), "check": str(words["do"]).format({"box": OutWork.things_text([id])})}
