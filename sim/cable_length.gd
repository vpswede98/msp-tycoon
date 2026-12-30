class_name CableLength
extends RefCounted
## How long a cable is, and whether anything gets through it.
##
## A length follows from where the two ends stand: devices have a "spot" and a place has "distances"
## between its spots, both in data/sites.json. Nobody types a length in. What counts is the whole way
## between two things with power: a wall socket only joins two cables, and a switch begins a new one.
##
## Up to "good" metres a cable always works. From "gone" on there is never a link. In between the link
## comes and goes in turns: the longer the cable, the more turns of every "period" it is away. Which turn it is
## is kept in one place, MillJob.turn, and only LineTurnCommand moves it on. So the list, a ping, the trace and the
## lamps say the same at the same moment. The numbers are in data/balance.json.

const COPPER := "copper"
const FIBRE := "fibre"

const FLAPS := "LINK_COMES_AND_GOES"
const NEVER := "CABLE_TOO_LONG"

## What to take a link that comes and goes for: what it is this turn, or away, or there.
enum View { NOW, WORST, BEST }


## What kind of cable goes in this port.
static func medium(sim: NetworkSim, port_id: String) -> String:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	return FIBRE if (device.info.get("fibre_ports", []) as Array).has(sim.port_name_of(port_id)) else COPPER


## The metres between the two ends of a cable, or 0 for one that stays in the room.
static func length(sim: NetworkSim, cable_id: int) -> int:
	var cable: Dictionary = sim._cables[cable_id] as Dictionary
	var a: NetworkSim.SimDevice = sim.dev(sim.device_of(str(cable["a"])))
	var b: NetworkSim.SimDevice = sim.dev(sim.device_of(str(cable["b"])))
	var distances: Dictionary = sim.site_info(a.site).get("distances", {}) as Dictionary
	if distances.is_empty():
		return 0
	var spots: Array[String] = [_spot(sim, a, str(cable["a"])), _spot(sim, b, str(cable["b"]))]
	return int((distances.get(spots[0], {}) as Dictionary).get(spots[1], (distances.get(spots[1], {}) as Dictionary).get(spots[0], 0)))


## Where a port is. The sockets of a panel can be in other rooms than the panel itself.
static func _spot(sim: NetworkSim, device: NetworkSim.SimDevice, port_id: String) -> String:
	return str((device.info.get("spots", {}) as Dictionary).get(sim.port_name_of(port_id), device.info.get("spot", "")))


## The whole way this cable is a part of, from one thing with power to the next: {"length", "medium", "cables": [ids],
## "ends": [port, port]}. An end is a wall socket when nothing is plugged in there.
static func of(sim: NetworkSim, cable_id: int) -> Dictionary:
	var cable: Dictionary = sim._cables[cable_id] as Dictionary
	var out: Dictionary = {"length": length(sim, cable_id), "medium": medium(sim, str(cable["a"])), "cables": [cable_id], "ends": []}
	for end: String in [str(cable["a"]), str(cable["b"])]:
		var at: String = end
		while sim.device_kind(sim.device_of(at)) == "panel":
			var on: String = sim.device_of(at) + "/" + Wires.other_side(sim.dev(sim.device_of(at)), sim.port_name_of(at))
			var next: int = sim.port_at(on).cable_id
			if next < 0 or (out["cables"] as Array).has(next):
				break
			(out["cables"] as Array).append(next)
			out["length"] = int(out["length"]) + length(sim, next)
			at = sim.peer_of(on)
		(out["ends"] as Array).append(at)
	return out


## What is wrong with the way this cable is a part of, as a result code, or "" when something gets through.
static func fault(sim: NetworkSim, cable_id: int, view: View) -> String:
	if not (sim.site_info(sim.site_of(sim.device_of(sim.cable_end(cable_id)))).has("distances")):
		return ""
	var way: Dictionary = of(sim, cable_id)
	var limits: Dictionary = (sim._balance["cables"] as Dictionary)[way["medium"]] as Dictionary
	if int(way["length"]) <= int(limits["good"]):
		return ""
	if int(way["length"]) >= int(limits["gone"]):
		return NEVER
	if view == View.BEST:
		return ""
	return FLAPS if view == View.WORST or not _is_up(sim, int(way["length"]), limits) else ""


## The link is there for the first turns of every period and away for the rest of it.
static func _is_up(sim: NetworkSim, metres: int, limits: Dictionary) -> bool:
	var period: int = _period(sim)
	return sim.firm.mill.turn % period < period - turns_away(metres, limits, period)


static func _period(sim: NetworkSim) -> int:
	return int((sim._balance["cables"] as Dictionary)["period"])


## How many turns are left until a link in this place comes or goes, or 0 when none does.
static func turns_left(sim: NetworkSim, site: String) -> int:
	var period: int = _period(sim)
	var at: int = sim.firm.mill.turn % period
	var out: int = 0
	for cable_id: int in sim._cables:
		if sim.site_of(sim.device_of(sim.cable_end(cable_id))) != site or fault(sim, cable_id, View.WORST) != FLAPS:
			continue
		var way: Dictionary = of(sim, cable_id)
		var there: int = period - turns_away(int(way["length"]), (sim._balance["cables"] as Dictionary)[way["medium"]] as Dictionary, period)
		var left: int = there - at if at < there else period - at
		out = left if out == 0 else mini(out, left)
	return out


## How long those turns last for somebody who stands there, in seconds. They are not equally long, so it never sounds like a clock.
static func seconds_left(sim: NetworkSim, site: String) -> float:
	var each: Array = (sim._balance["cables"] as Dictionary)["turn_seconds"]
	var out: float = 0.0
	for turn: int in turns_left(sim, site):
		out += float(each[(sim.firm.mill.turn + turn) % each.size()])
	return out


static func turns_away(metres: int, limits: Dictionary, period: int) -> int:
	var over: float = float(metres - int(limits["good"])) / float(int(limits["gone"]) - int(limits["good"]))
	return clampi(ceili(over * period), 1, period - 1)


## The first cable on a way from Wires.segment() that nothing gets through: {"code", "cable": how many cables come
## before it, "way": see of()}, or {}.
static func first_fault(sim: NetworkSim, entry: Dictionary, view: View) -> Dictionary:
	var cables: Array = entry["cables"] as Array
	for at: int in cables.size():
		var code: String = fault(sim, int(cables[at]), view)
		if code != "":
			return {"code": code, "cable": at, "way": of(sim, int(cables[at]))}
	return {}


## True when the link at this port is up now, as far as its cable goes.
static func has_link(sim: NetworkSim, port_id: String) -> bool:
	var port: NetworkSim.SimPort = sim.port_at(port_id)
	return port.cable_id >= 0 and fault(sim, port.cable_id, View.NOW) == ""


## The player can work out how long the cable is: the numbers printed at both its ends have been read. Until then nobody says it.
static func is_read(sim: NetworkSim, site: String) -> bool:
	return not sim.site_info(site).has("marks") or Array(MillWork.ENDS).all(func(mark: String) -> bool: return sim.firm.mill.looked.has(mark))


## The words for a fault: how long the cable is and what it lies between.
static func values(sim: NetworkSim, way: Dictionary) -> Dictionary:
	var ends: Array = way["ends"] as Array
	return {
		"length": way["length"],
		"near": sim.device_name(sim.device_of(str(ends[0]))), "far": sim.device_name(sim.device_of(str(ends[1]))),
	}
