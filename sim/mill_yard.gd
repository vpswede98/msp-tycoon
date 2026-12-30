class_name MillYard
extends RefCounted
## The black cable over the sawmill's yard. There is one, and nobody has another 140 metres in the car. It goes from the
## office straight past the post by the shed to the saw house. Cut at the post it is two cables, and each half
## reaches from the shed to one of the houses. A new one from a drum takes its place.
##
## How long each piece is follows from where its ends are: see CableLength.

const OFFICE := "office"
const SHED := "shed"
const SAW := "saw"


static func spot_of(sim: NetworkSim, port_id: String) -> String:
	return str(sim.dev(sim.device_of(port_id)).info.get("spot", ""))


## The copper cable that lies between two spots at the sawmill, or -1.
static func between(sim: NetworkSim, one: String, other: String) -> int:
	for cable_id: int in sim._cables:
		var cable: Dictionary = sim._cables[cable_id]
		if sim.site_of(sim.device_of(str(cable["a"]))) != MillWork.MILL or CableLength.medium(sim, str(cable["a"])) != CableLength.COPPER:
			continue
		var spots: Array = [spot_of(sim, str(cable["a"])), spot_of(sim, str(cable["b"]))]
		if spots[0] != spots[1] and spots.has(one) and spots.has(other):
			return cable_id
	return -1


## Why there is no cable for these two ports, as a key in data/command_errors.json, or "".
static func why_not(sim: NetworkSim, port_a: String, port_b: String) -> String:
	if sim.site_of(sim.device_of(port_a)) != MillWork.MILL or sim.site_of(sim.device_of(port_b)) != MillWork.MILL or CableLength.medium(sim, port_a) != CableLength.COPPER:
		return ""
	var spots: Array[String] = [spot_of(sim, port_a), spot_of(sim, port_b)]
	if spots[0] == spots[1]:
		return ""
	var is_cut: bool = is_cut_through(sim)
	if spots.has(SHED) != is_cut:
		return "YARD_CUT" if is_cut else "YARD_NOT_CUT"
	return "YARD_IN_USE" if between(sim, spots[0], spots[1]) >= 0 else ""


static func is_cut_through(sim: NetworkSim) -> bool:
	return str(sim.firm.mill.yard["copper"]) == MillJob.CUT


## The port an end hangs in while the rest of its cable is loose, or "" for one that is out or joined.
static func left_in(sim: NetworkSim, side: String) -> String:
	return str(sim.firm.mill.yard[side])


## Whether the end in this house can be moved by itself: its cable is not joined.
static func is_loose(sim: NetworkSim, side: String) -> bool:
	return between(sim, SHED, side) < 0 if is_cut_through(sim) else between(sim, OFFICE, SAW) < 0


## Pull one end of the cable over the yard out. The other end stays in its port.
static func pull(sim: NetworkSim, cable_id: int, port_id: String) -> void:
	var other: String = sim.peer_of(port_id)
	sim.disconnect_cable(cable_id)
	for port: String in [port_id, other]:
		var side: String = spot_of(sim, port)
		if side in [OFFICE, SAW]:
			sim.firm.mill.yard[side] = "" if port == port_id else port


## True for the cable that goes over the yard, or a half of it.
static func is_over(sim: NetworkSim, cable_id: int) -> bool:
	return [[OFFICE, SAW], [OFFICE, SHED], [SHED, SAW]].any(func(pair: Array) -> bool: return between(sim, pair[0], pair[1]) == cable_id)


## Cut it at the post, and put a plug on each new end. The far ends stay where they are.
static func cut(sim: NetworkSim) -> void:
	var yard: Dictionary = sim.firm.mill.yard
	var cable_id: int = between(sim, OFFICE, SAW)
	yard["copper"] = MillJob.CUT
	for side: String in [OFFICE, SAW]:
		if cable_id >= 0:
			yard[side] = _end_at(sim, cable_id, side)
	if cable_id >= 0:
		sim.disconnect_cable(cable_id)


static func _end_at(sim: NetworkSim, cable_id: int, spot: String) -> String:
	var cable: Dictionary = sim._cables[cable_id]
	return str(cable["a"]) if spot_of(sim, str(cable["a"])) == spot else str(cable["b"])


## The host calls this after every command that is given there. A half that is plugged in at the shed sits in that port at
## its far end, and one whose port has got another cable hangs loose.
static func tidy(sim: NetworkSim) -> void:
	var yard: Dictionary = sim.firm.mill.yard
	if between(sim, OFFICE, SAW) >= 0:
		yard.merge({OFFICE: "", SAW: ""}, true)
	for side: String in [OFFICE, SAW]:
		var cable_id: int = between(sim, SHED, side)
		if cable_id >= 0:
			yard[side] = _end_at(sim, cable_id, side)
		elif str(yard[side]) != "" and (sim.port_in_use(str(yard[side])) or not sim.has_port(str(yard[side]))):
			yard[side] = ""


## The new cable from the drum is pulled where the old one was, and the old one is taken away. It goes in the ports
## the old one had. An end that has none, or whose port has something else in it, hangs loose.
static func lay_new(sim: NetworkSim) -> void:
	var yard: Dictionary = sim.firm.mill.yard
	var ends: Dictionary = {OFFICE: str(yard[OFFICE]), SAW: str(yard[SAW])}
	for pair: Array in [[OFFICE, SAW], [OFFICE, SHED], [SHED, SAW]]:
		var cable_id: int = between(sim, pair[0], pair[1])
		if cable_id < 0:
			continue
		for side: String in [OFFICE, SAW]:
			if pair.has(side):
				ends[side] = _end_at(sim, cable_id, side)
		sim.disconnect_cable(cable_id)
	yard.merge({"copper": MillJob.WHOLE, OFFICE: "", SAW: "", "new": true}, true)
	if ends.values().all(func(port: String) -> bool: return port != "" and not sim.port_in_use(port)):
		sim._join(str(ends[OFFICE]), str(ends[SAW]))
	else:
		for side: String in ends:
			yard[side] = str(ends[side]) if str(ends[side]) != "" and not sim.port_in_use(str(ends[side])) else ""
	sim._settle()


## Whether the cables of a save can lie as they do, with the yard as it says.
static func fits(sim: NetworkSim) -> bool:
	var is_cut: bool = is_cut_through(sim)
	for side: String in [OFFICE, SAW]:
		var port: String = str(sim.firm.mill.yard[side])
		if port != "" and ((not is_cut and between(sim, OFFICE, SAW) >= 0) or not sim.has_port(port) or sim.site_of(sim.device_of(port)) != MillWork.MILL or spot_of(sim, port) != side):
			return false
		if between(sim, SHED, side) >= 0 and not is_cut:
			return false
	return not is_cut or between(sim, OFFICE, SAW) < 0
