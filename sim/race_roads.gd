class_name RaceRoads
extends RefCounted
## The cables over the field on race day. One is laid by walking with a drum: it lies where the player walked, and is as long as that. It stays there when
## one of its plugs is pulled out, and the plug can go in again, there or in another hole beside it.
##
## A road is {"id", "cable": the cable in the simulation or -1, "a", "b": the port each plug sits in or "", "from", "to": where its two ends lie, "metres",
## "past": how it gets over what is in its way, "by": who laid it, "drum": which one it came from or -1, "broken", "way": where it lies, as x and z in
## decimetres, or nothing for the usual way}. The cable in the simulation is there
## while both plugs sit somewhere and it is whole.

const YOU := "you"
const BENGAN := "bengan"
const TURNED := "turned"
const DARK := "dark"

## Over the ditch or the way the cars come: through the pipe, on Rolf's plank, under the ramp, round behind where the cars stand, or straight over where they drive.
const PIPE := "pipe"
const PLANK := "plank"
const RAMP := "ramp"
const ROUND := "round"
const OPEN := "open"
const PASTS: PackedStringArray = ["", "pipe", "plank", "ramp", "round", "open"]
## The caravan and the horse box are on this side of the way the cars come out. Everything else is on the other.
const EAST := "east"
## How much a way may be: twice as many numbers as points, and how far off any of them may lie, in decimetres.
const WAY_MOST := 600
const WAY_FAR := 1200


# ---------------------------------------------------------------------------
# Where things are

static func spot_of(sim: NetworkSim, port_id: String) -> String:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	return str(device.info.get("spot", "")) if device != null and device.site == RaceDay.SITE else ""


static func _spot(id: String) -> Dictionary:
	return RaceDay.value("spots")[id]


## Whether an ordinary short cable reaches from one to the other.
static func is_beside(one: String, other: String) -> bool:
	return one == other or (RaceDay.value("beside") as Array).any(func(pair: Array) -> bool: return pair.has(one) and pair.has(other))


## Metres straight over the field.
static func straight(one: String, other: String) -> float:
	var a: Array = _spot(one)["at"]
	var b: Array = _spot(other)["at"]
	return Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1])))


## The ways past what lies between two places. The cars come out between the caravan and all the rest, so a cable over there goes through the pipe, under
## the ramp, round behind them or in the open. On one side of them any way is a way, also straight over the ditch.
static func pasts(one: String, other: String) -> Array[String]:
	return [PIPE, RAMP, ROUND, OPEN] as Array[String] if _side(one) != _side(other) else ["", PLANK, PIPE, RAMP, OPEN] as Array[String]


# ---------------------------------------------------------------------------
# Finding one

static func of(sim: NetworkSim, id: int) -> Dictionary:
	for road: Dictionary in sim.firm.race.roads:
		if int(road["id"]) == id:
			return road
	return {}


static func with_cable(sim: NetworkSim, cable_id: int) -> Dictionary:
	for road: Dictionary in sim.firm.race.roads:
		if cable_id >= 0 and int(road["cable"]) == cable_id:
			return road
	return {}


## The road that has a plug in this port, or {}. While its other end is loose the port is taken all the same.
static func with_plug(sim: NetworkSim, port_id: String) -> Dictionary:
	for road: Dictionary in sim.firm.race.roads:
		if str(road["a"]) == port_id or str(road["b"]) == port_id:
			return road
	return {}


static func is_end(road: Dictionary, end: String, port_id: String) -> bool:
	return str(road[end]) == port_id


static func is_live(road: Dictionary) -> bool:
	return int(road["cable"]) >= 0


# ---------------------------------------------------------------------------
# Laying

## An ordinary cable: refused where only one from a drum reaches, and in a hole where the plug of one that lies there sits.
static func why_not(sim: NetworkSim, port_a: String, port_b: String) -> String:
	var spots: Array[String] = [spot_of(sim, port_a), spot_of(sim, port_b)]
	if spots[0] == "" or spots[1] == "":
		return ""
	if not with_plug(sim, port_a).is_empty() or not with_plug(sim, port_b).is_empty():
		return "RACE_PLUG_THERE"
	return "" if is_beside(spots[0], spots[1]) else "RACE_TOO_FAR"


static func _check_port(sim: NetworkSim, port_id: String, field: String) -> Dictionary:
	if not sim.has_port(port_id) or spot_of(sim, port_id) == "" or not sim.is_present(sim.device_of(port_id)):
		return NetCommand.refuse("UNKNOWN_PORT", sim.error_text("UNKNOWN_PORT", {"port": port_id}), field)
	if sim.port_in_use(port_id) or not with_plug(sim, port_id).is_empty():
		return NetCommand.refuse("PORT_IN_USE", sim.error_text("PORT_IN_USE", {"port": port_id}), field)
	return NetCommand.accept()


## The metres are the way the player walked. The host knows how far it is at the least, and what is on the drum.
static func check_lay(sim: NetworkSim, from: String, to: String, past: String, metres: int, drum: int, way: Array = []) -> Dictionary:
	var there: Dictionary = RaceDay.check_there(sim, RaceDay.WORKING)
	if not bool(there["ok"]):
		return there
	for end: Array in [[from, "from"], [to, "to"]]:
		var free: Dictionary = _check_port(sim, end[0], end[1])
		if not bool(free["ok"]):
			return free
	if sim.device_of(from) == sim.device_of(to):
		return NetCommand.refuse("SAME_DEVICE", sim.error_text("SAME_DEVICE", {"device": sim.device_name(sim.device_of(from))}))
	var its: RaceDay = sim.firm.race
	if drum < 0 or drum >= its.drums.size():
		return RaceDay.refuse(sim, "RACE_NO_DRUM", {}, "drum")
	if not pasts(spot_of(sim, from), spot_of(sim, to)).has(past):
		return RaceDay.refuse(sim, "RACE_NO_WAY", {}, "past")
	if not is_way(way):
		return RaceDay.refuse(sim, "RACE_NO_WAY", {}, "way")
	if metres > int(its.drums[drum]):
		return RaceDay.refuse(sim, "RACE_DRUM_OUT", {"left": its.drums[drum]}, "metres")
	if metres < floori(straight(spot_of(sim, from), spot_of(sim, to))) - int(RaceDay.value("slack")):
		return RaceDay.refuse(sim, "RACE_TOO_SHORT", {}, "metres")
	return NetCommand.accept()


static func lay(sim: NetworkSim, from: String, to: String, past: String, metres: int, drum: int, way: Array = []) -> Dictionary:
	var its: RaceDay = sim.firm.race
	its.drums[drum] = int(its.drums[drum]) - metres
	RaceDay.pass_minutes(sim, "laid")
	var road: Dictionary = _add(sim, from, to, past, metres, YOU, drum, way)
	return {"road": road["id"], "cable_id": road["cable"], "left": its.drums[drum]}


static func _add(sim: NetworkSim, a: String, b: String, past: String, metres: int, by: String, drum: int, way: Array = []) -> Dictionary:
	var its: RaceDay = sim.firm.race
	var road: Dictionary = {"id": its.next_road, "cable": sim.connect_cable(a, b), "a": a, "b": b, "from": spot_of(sim, a), "to": spot_of(sim, b), "metres": metres, "past": past, "by": by, "drum": drum, "broken": false, "way": way.map(func(at: Variant) -> int: return int(at))}
	its.next_road += 1
	its.roads.append(road)
	return road


# ---------------------------------------------------------------------------
# Plugs in and out

## One plug is pulled out. The cable stays where it lies, with its other plug in.
static func pull(sim: NetworkSim, road: Dictionary, port_id: String) -> void:
	if is_live(road):
		sim.disconnect_cable(int(road["cable"]))
	road["cable"] = -1
	road["a" if is_end(road, "a", port_id) else "b"] = ""


static func check_plug(sim: NetworkSim, id: int, end: String, port_id: String) -> Dictionary:
	var there: Dictionary = RaceDay.check_there(sim, RaceDay.WORKING)
	if not bool(there["ok"]):
		return there
	var road: Dictionary = of(sim, id)
	if road.is_empty() or not end in ["a", "b"]:
		return NetCommand.refuse("UNKNOWN_CABLE", sim.error_text("UNKNOWN_CABLE"))
	if port_id == "":
		return NetCommand.accept() if str(road[end]) != "" else RaceDay.refuse(sim, "RACE_PLUG_OUT")
	if str(road[end]) != "":
		return RaceDay.refuse(sim, "RACE_PLUG_IN")
	var free: Dictionary = _check_port(sim, port_id, "port")
	if not bool(free["ok"]):
		return free
	if not is_beside(spot_of(sim, port_id), str(road["from" if end == "a" else "to"])):
		return RaceDay.refuse(sim, "RACE_END_ELSEWHERE", {}, "port")
	return NetCommand.accept()


## A plug goes in this port, or out when it is "".
static func plug(sim: NetworkSim, id: int, end: String, port_id: String) -> Dictionary:
	var road: Dictionary = of(sim, id)
	if port_id == "":
		pull(sim, road, str(road[end]))
		return {"cable_id": -1}
	road[end] = port_id
	_join(sim, road)
	return {"cable_id": road["cable"]}


static func _join(sim: NetworkSim, road: Dictionary) -> void:
	if str(road["a"]) != "" and str(road["b"]) != "" and not bool(road["broken"]) and not is_live(road):
		road["cable"] = sim.connect_cable(str(road["a"]), str(road["b"]))


## A cable that somebody has taken out in another way lies there with both its ends loose.
static func tidy(sim: NetworkSim) -> void:
	for road: Dictionary in sim.firm.race.roads:
		if is_live(road) and not sim.has_cable(int(road["cable"])):
			road.merge({"cable": -1, "a": "", "b": ""}, true)


# ---------------------------------------------------------------------------
# Driven over, and mended

## Those that lie where the cars come out.
static func in_the_open(sim: NetworkSim) -> Array:
	return sim.firm.race.roads.filter(func(road: Dictionary) -> bool: return str(road["past"]) == OPEN and not bool(road["broken"])).map(func(road: Dictionary) -> int: return int(road["id"]))


## The one the car in the final goes over: it comes off the track beside the way out, so a cable that goes over to the caravan is under it, however it gets
## past the way out. The one to the finish line first, and ours before the one Bengan plugged in. -1 when all of them lie behind where the cars stand.
static func in_its_way(sim: NetworkSim) -> int:
	var found: Array = sim.firm.race.roads.filter(func(road: Dictionary) -> bool: return is_live(road) and str(road["past"]) != ROUND and _side(road["from"]) != _side(road["to"]))
	found.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _rank(one) < _rank(other))
	return -1 if found.is_empty() else int(found[0]["id"])


static func _rank(road: Dictionary) -> int:
	return int(road["id"]) + (0 if str(road["by"]) == YOU else 1000) + (0 if [road["from"], road["to"]].has("finish") else 10000)


## True for the caravan's side.
static func _side(spot: String) -> bool:
	return str(_spot(spot)["side"]) == EAST


## "had_spare" is true when everything works all the same. "lamp" says what became of the one that waited: TURNED when it took over, DARK when it was that
## cable that was driven over, and "" when none waited or something stopped.
static func crush(sim: NetworkSim, id: int) -> Dictionary:
	var road: Dictionary = of(sim, id)
	var waited: Array = RaceDay.waiting_ports(sim)
	if is_live(road):
		sim.disconnect_cable(int(road["cable"]))
	road.merge({"cable": -1, "broken": true}, true)
	sim.firm.race.crushed = id
	sim.firm.race.spare = RaceDay.all_works(sim)
	return {"type": "race_crushed", "road": id, "had_spare": sim.firm.race.spare, "lamp": _lamp_after(sim, waited) if sim.firm.race.spare else ""}


static func _lamp_after(sim: NetworkSim, waited: Array) -> String:
	var waits: Array = RaceDay.waiting_ports(sim)
	if waited.any(func(port: String) -> bool: return sim.port_in_use(port) and not waits.has(port)):
		return TURNED
	return DARK if waited.any(func(port: String) -> bool: return not sim.port_in_use(port)) else ""


static func check_mend(sim: NetworkSim, id: int) -> Dictionary:
	var there: Dictionary = RaceDay.check_there(sim, RaceDay.WORKING)
	if not bool(there["ok"]):
		return there
	var road: Dictionary = of(sim, id)
	if road.is_empty():
		return NetCommand.refuse("UNKNOWN_CABLE", sim.error_text("UNKNOWN_CABLE"))
	return NetCommand.accept() if bool(road["broken"]) or str(road["past"]) == OPEN else RaceDay.refuse(sim, "RACE_NOTHING_TO_MEND")


## Where it was driven over the two ends are put together again, and what lies where the cars drive gets the ramp over it.
static func mend(sim: NetworkSim, id: int) -> Dictionary:
	var road: Dictionary = of(sim, id)
	road["broken"] = false
	if str(road["past"]) == OPEN:
		road["past"] = RAMP
	_join(sim, road)
	return {"cable_id": road["cable"], "past": road["past"]}


# ---------------------------------------------------------------------------
# The end that Bengan finds

## Two holes that close a ring when a cable goes between them: {"a", "b"}, or {} when there are none. The piece that was left over lies between the
## finish line and the kiosk, so those are looked at first.
static func loose_end(sim: NetworkSim) -> Dictionary:
	if not RaceDay.rings_here(sim).is_empty():
		return {}
	for pair: Array in RaceDay.value("loose")["between"]:
		var a: String = _free_hole(sim, str(pair[0]))
		var b: String = _free_hole(sim, str(pair[1]))
		if a == "" or b == "":
			continue
		var trial: int = sim.connect_cable(a, b)
		var closes: bool = not RaceDay.rings_here(sim).is_empty()
		sim.disconnect_cable(trial)
		if closes:
			return {"a": a, "b": b}
	return {}


## The first hole in the switch that stands there, counted from the end: that is the one nearest to whoever bends down to it.
static func _free_hole(sim: NetworkSim, spot: String) -> String:
	for id: String in [RaceDay.FINISH, RaceDay.KIOSK, RaceDay.VAN]:
		var device: NetworkSim.SimDevice = sim.dev(id)
		if not sim.is_present(id) or str(device.info["spot"]) != spot:
			continue
		for at: int in range(device.port_order.size() - 1, -1, -1):
			var port: String = id + "/" + device.port_order[at]
			if not sim.port_in_use(port) and with_plug(sim, port).is_empty():
				return port
	return ""


static func plug_loose(sim: NetworkSim, ends: Dictionary) -> void:
	var its: Dictionary = RaceDay.value("loose")
	var spots: Array = [spot_of(sim, str(ends["a"])), spot_of(sim, str(ends["b"]))]
	sim.firm.race.loose = int(_add(sim, str(ends["a"]), str(ends["b"]), str(its["past"]) if spots.has("finish") and not spots.has("caravan") else PIPE, maxi(int(its["metres"]), ceili(straight(spots[0], spots[1]))), BENGAN, -1)["id"])


# ---------------------------------------------------------------------------
# Rolling it up

## In the evening all of them. Before that only one of our own that is to be laid in another way.
static func check_roll(sim: NetworkSim, id: int) -> Dictionary:
	var there: Dictionary = RaceDay.check_there(sim, RaceDay.THERE)
	if not bool(there["ok"]):
		return there
	var road: Dictionary = of(sim, id)
	if road.is_empty():
		return NetCommand.refuse("UNKNOWN_CABLE", sim.error_text("UNKNOWN_CABLE"))
	return NetCommand.accept() if sim.firm.race.state == RaceDay.EVENING or str(road["by"]) == YOU else RaceDay.refuse(sim, "RACE_LEAVE_IT")


static func roll_up(sim: NetworkSim, id: int) -> Dictionary:
	var its: RaceDay = sim.firm.race
	var road: Dictionary = of(sim, id)
	if is_live(road):
		sim.disconnect_cable(int(road["cable"]))
	its.roads.erase(road)
	if its.crushed == id:
		its.crushed = -1
	if its.state == RaceDay.EVENING:
		its.rolled += int(road["metres"])
		RaceDay.pass_minutes(sim, "rolled")
	elif int(road["drum"]) >= 0:
		its.drums[int(road["drum"])] = int(its.drums[int(road["drum"])]) + int(road["metres"])
	return {"metres": road["metres"], "left": its.roads.size()}


# ---------------------------------------------------------------------------
# For the guide

## The places that a cable leads to from the hut, by way of others or not: {place: true}. Whether anything gets there is another matter.
static func joined(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"hut": true}
	for _again: int in (RaceDay.value("spots") as Dictionary).size():
		for road: Dictionary in sim.firm.race.roads:
			if is_live(road) and (out.has(road["from"]) or out.has(road["to"])):
				out[road["from"]] = true
				out[road["to"]] = true
	return out


# ---------------------------------------------------------------------------
# In a save

static func is_way(way: Array) -> bool:
	return way.size() <= WAY_MOST and way.size() % 2 == 0 and way.all(func(at: Variant) -> bool: return (at is int or at is float) and absf(float(at)) <= WAY_FAR)


static func are_roads(data: Dictionary) -> bool:
	var ids: Dictionary = {}
	if not (data["drums"] as Array).all(func(metres: Variant) -> bool: return (metres is int or metres is float) and int(metres) >= 0):
		return false
	for road: Variant in data["roads"]:
		if not Care._same_shape(road, {"id": 0, "cable": 0, "a": "", "b": "", "from": "", "to": "", "metres": 0, "past": "", "by": "", "drum": 0, "broken": false, "way": []}) or not is_way(road["way"]):
			return false
		var spots: Dictionary = RaceDay.value("spots")
		if ids.has(road["id"]) or int(road["id"]) >= int(data["next_road"]) or not PASTS.has(str(road["past"])) or not spots.has(road["from"]) or not spots.has(road["to"]) \
				or int(road["metres"]) <= 0 or int(road["drum"]) >= (data["drums"] as Array).size() or not str(road["by"]) in [YOU, BENGAN] or (int(road["cable"]) >= 0 and bool(road["broken"])):
			return false
		ids[road["id"]] = true
	return true


static func fits(sim: NetworkSim) -> bool:
	var ports: Dictionary = {}
	for road: Dictionary in sim.firm.race.roads:
		for end: String in ["a", "b"]:
			var port: String = str(road[end])
			if port == "":
				if is_live(road):
					return false
				continue
			if ports.has(port) or not sim.has_port(port) or not is_beside(spot_of(sim, port), str(road["from" if end == "a" else "to"])):
				return false
			ports[port] = true
			if sim.port_in_use(port) != is_live(road) or (is_live(road) and sim.port_at(port).cable_id != int(road["cable"])):
				return false
	# A cable between two places is one that somebody has laid.
	for id: int in sim._cables:
		var spots: Array[String] = [spot_of(sim, str(sim._cables[id]["a"])), spot_of(sim, str(sim._cables[id]["b"]))]
		if spots[0] != "" and not is_beside(spots[0], spots[1]) and with_cable(sim, id).is_empty():
			return false
	return true
