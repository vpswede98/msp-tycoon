class_name LabTree
extends RefCounted
## How the switches on a sheet agree on one way to each place, and which ports they shut for it: spanning tree, with a tree of its own in each VLAN.
##
## The switch with the lowest number is the root. The number is what somebody has set, 32768 from the start, plus the VLAN, and between equals the lowest
## address of the hardware decides. On a sheet that is the one that was put out first. Every other switch keeps the port where the way to the root costs least.
## Between equal ways the lowest number of the switch at the other end decides, then the lowest port there, then the lowest port of its own. Each cable is
## served from the end that is nearer to the root, and what is left over is shut.
##
## Switches without settings, and routers, take no part in it. Whether they pass on what the switches tell each other depends on the make. So it is worked
## out both ways, and where that makes a difference the answer is that the sheet does not know. Where it would decide whether anything gets through at
## all, LabRings says so.
##
## What one cable costs is known, and what two cost that count as one. For more than two there is no number that can be relied on, only that they cost no
## more than two. So every cost they can have is tried, and where the ports come out differently the sheet does not know which of them wait.

const ORDINARY := 32768
const STEP := 4096
const HIGHEST := 61440
const PRIMARY := 24576
const SECONDARY := 28672
const BE_FIRST := -1  ## in place of a number: whatever it takes to become the root
## What a way costs, by its speed in Mbit/s, for one cable and for two that count as one.
const COSTS: Dictionary = {1000: [4, 3], 100: [19, 12]}
const NO_NUMBER := -1  ## in place of a cost that is not known
const MOST_TRIES := 40
## Why the sheet does not know what a switch does.
const BETWEEN := "between"  ## something without spanning tree stands between the switches
const COST := "cost"        ## it depends on what more than two cables cost
const PAST_THE_PORTS := 1000  ## the ports that several cables make come after all real ones


## All of it in the form that Rings.find() has, so that Wires and the state see what is shut. Beside that:
## {"off": {port: true}: nothing gets out or in there, "joined": what LabBundle found, "trees": {point: {"root": point, "cost", "way": the port that leads
## there, or "", "ports": {port: {"role": "root", "desg", "altn" or "back"}}}}, "unsure": {point: BETWEEN or COST}}. Where it is not known, one of the ways
## it can be is there, and a cost is NO_NUMBER.
static func find(sim: LabSim) -> Dictionary:
	var joined: Dictionary = LabBundle.find(sim)
	var lines: Array[Dictionary] = LabRings.lines(sim, joined)
	var highest: Dictionary = _highest(sim, joined)
	var alone: Dictionary = _grow(sim, lines, joined, false, highest)
	var out: Dictionary = {"held": alone["held"], "spare": {}, "off": joined["off"], "down": {}, "rings": [], "lines": [], "joined": joined, "trees": alone["trees"], "unsure": {}}
	# Where nothing waits there is one way to each place, whatever it costs.
	var may_differ: bool = not highest.is_empty() and not (alone["held"] as Dictionary).is_empty()
	var is_mixed: bool = lines.any(func(line: Dictionary) -> bool: return LabRings._guards(sim, line["a"]) != LabRings._guards(sim, line["b"]))
	var no_number: Dictionary = {}
	for costs_now: Dictionary in _tries(highest, may_differ):
		var now: Dictionary = _grow(sim, lines, joined, false, costs_now) if costs_now != highest else alone
		var through: Dictionary = _grow(sim, lines, joined, true, costs_now) if is_mixed else now
		for point: String in alone["trees"]:
			if through["trees"][point] != now["trees"][point]:
				out["unsure"][point] = BETWEEN
			if now["trees"][point]["cost"] != alone["trees"][point]["cost"]:
				no_number[point] = true
			if may_differ and not (out["unsure"] as Dictionary).has(point) and (now["trees"][point]["way"] != alone["trees"][point]["way"] or now["trees"][point]["ports"] != alone["trees"][point]["ports"]):
				out["unsure"][point] = COST
	for point: String in alone["trees"]:
		if may_differ and _how_many(highest) > MOST_TRIES and alone["trees"][point]["way"] != "":
			(out["unsure"] as Dictionary).get_or_add(point, COST)
		if no_number.has(point):
			alone["trees"][point]["cost"] = NO_NUMBER
	return out


## The most that each kind of more than two cables can cost, which is what two of them do: {kind: cost}
static func _highest(sim: LabSim, joined: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for cable_id: int in joined["size"]:
		var speed: int = _speed(sim, cable_id)
		var count: int = joined["size"][cable_id]
		if cost_of(speed, count) == NO_NUMBER:
			out[_kind(speed, count)] = cost_of(speed, 2)
	return out


static func _kind(speed: int, count: int) -> String:
	return "%d x %d" % [count, speed]


static func _how_many(highest: Dictionary) -> int:
	return highest.values().reduce(func(many: int, cost: int) -> int: return mini(many * cost, MOST_TRIES + 1), 1)


## The costs to try, as {kind: cost}. The highest and the lowest of them are always there.
static func _tries(highest: Dictionary, all: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{}]
	if not all or _how_many(highest) > MOST_TRIES:
		var lowest: Dictionary = {}
		for kind: String in highest:
			lowest[kind] = 1
		out.assign([highest] if highest.is_empty() else [highest, lowest])
		return out
	for kind: String in highest:
		var longer: Array[Dictionary] = []
		for one: Dictionary in out:
			for cost: int in range(1, int(highest[kind]) + 1):
				longer.append(one.merged({kind: cost}))
		out = longer
	return out


## `passes`: those that take no part in it pass on what they hear. `costs_now` is what more than two cables cost this time.
static func _grow(sim: LabSim, lines: Array[Dictionary], joined: Dictionary, passes: bool, costs_now: Dictionary) -> Dictionary:
	var lumps: Dictionary = {}
	for line: Dictionary in lines:
		var roots: Array = [LabRings._root(lumps, line["a"]), LabRings._root(lumps, line["b"])]
		if roots[0] != roots[1] and not LabRings._guards(sim, line["a"]) and not LabRings._guards(sim, line["b"]):
			lumps[roots[0]] = roots[1]
	var order: Dictionary = {}  # point -> [its number, its place among the devices]
	var ends: Array[Dictionary] = []  # {"point", "port", "at": the number of the port, "piece": what it leads to, "cost"}
	for i: int in lines.size():
		var line: Dictionary = lines[i]
		for pair: Array in [["a", "b"], ["b", "a"]]:
			var point: String = line[pair[0]]
			if not LabRings._guards(sim, point):
				continue
			var piece: String = "cable %d" % i
			if passes and not LabRings._guards(sim, line[pair[1]]):
				piece = LabRings._root(lumps, line[pair[1]])
			var port_id: String = line[pair[0] + "_port"]
			ends.append({"point": point, "port": port_id, "at": _port_number(sim, joined, port_id), "piece": piece, "cost": _cost(sim, joined, line["cable"], costs_now)})
			order[point] = [number_at(sim, point) + _vlan_of(point), sim.ids().find(sim.device_of(port_id))]
	var points: Array = order.keys()
	points.sort_custom(func(a: String, b: String) -> bool: return order[a] < order[b])
	var far: Dictionary = {}  # point -> what its way to the root costs
	var root_of: Dictionary = {}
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
				if piece_far.has(end["piece"]) and int(piece_far[end["piece"]]) + int(end["cost"]) < int(far.get(end["point"], 1 << 40)):
					far[end["point"]] = int(piece_far[end["piece"]]) + int(end["cost"])
					changed = true
		for point: String in far:
			root_of.get_or_add(point, root)
	var serves: Dictionary = {}  # piece -> the end it is served from
	for end: Dictionary in ends:
		var best: Dictionary = serves.get(end["piece"], {})
		if best.is_empty() or [far[end["point"]], order[end["point"]], end["at"]] < [far[best["point"]], order[best["point"]], best["at"]]:
			serves[end["piece"]] = end
	var ways: Dictionary = {}  # point -> its end towards the root
	for end: Dictionary in ends:
		var best: Dictionary = ways.get(end["point"], {})
		if int(far[end["point"]]) > 0 and (best.is_empty() or _worth(end, serves, piece_far, order) < _worth(best, serves, piece_far, order)):
			ways[end["point"]] = end
	return _written_down(sim, joined, ends, {"far": far, "root_of": root_of, "serves": serves, "ways": ways})


## How good a way to the root is. The lowest is the best.
static func _worth(end: Dictionary, serves: Dictionary, piece_far: Dictionary, order: Dictionary) -> Array:
	var serving: Dictionary = serves[end["piece"]]
	return [int(piece_far[end["piece"]]) + int(end["cost"]), order[serving["point"]], serving["at"], end["at"]]


static func _written_down(sim: LabSim, joined: Dictionary, ends: Array[Dictionary], grown: Dictionary) -> Dictionary:
	var held: Dictionary = {}
	var trees: Dictionary = {}
	for end: Dictionary in ends:
		var point: String = end["point"]
		var way: Dictionary = (grown["ways"] as Dictionary).get(point, {})
		var its: Dictionary = trees.get_or_add(point, {"root": grown["root_of"][point], "cost": grown["far"][point], "way": str(way.get("port", "")), "ports": {}})
		var serving: Dictionary = grown["serves"][end["piece"]]
		var role: String = "altn"
		if is_same(serving, end):
			role = "desg"
		elif not way.is_empty() and is_same(way, end):
			role = "root"
		elif serving["point"] == point:
			role = "back"
		its["ports"][end["port"]] = {"role": role}
		if role in ["altn", "back"]:
			(held.get_or_add(end["port"], {}) as Dictionary)[_vlan_of(point)] = sim.port_name_of(str(serving["port"] if role == "back" else way["port"]))
	# Cables that count as one wait together.
	for port_id: String in joined["lead"]:
		if held.has(joined["lead"][port_id]):
			held[port_id] = held[joined["lead"][port_id]]
	return {"held": held, "trees": trees}


static func _port_number(sim: LabSim, joined: Dictionary, port_id: String) -> int:
	if (joined["lead"] as Dictionary).has(port_id):
		return PAST_THE_PORTS + int(joined["ports"][port_id]["group"])
	return sim.dev(sim.device_of(port_id)).port_order.find(sim.port_name_of(port_id))


## A cable is as fast as the slower one of its two ends.
static func _speed(sim: LabSim, cable_id: int) -> int:
	return mini(speed_of(sim, sim.device_of(str(sim._cables[cable_id]["a"]))), speed_of(sim, sim.device_of(str(sim._cables[cable_id]["b"]))))


static func _cost(sim: LabSim, joined: Dictionary, cable_id: int, costs_now: Dictionary = {}) -> int:
	var speed: int = _speed(sim, cable_id)
	var count: int = int((joined["size"] as Dictionary).get(cable_id, 1))
	var known: int = cost_of(speed, count)
	return known if known != NO_NUMBER else int(costs_now.get(_kind(speed, count), NO_NUMBER))


static func cost_of(speed: int, count: int = 1) -> int:
	var known: Array = COSTS[speed]
	return int(known[count - 1]) if count <= known.size() else NO_NUMBER


## In Mbit/s, on all ports of the device.
static func speed_of(sim: LabSim, device_id: String) -> int:
	return 100 if (LabSim.facts()["slow"] as Array).has(sim.model_of(device_id)) else 1000


static func _vlan_of(point: String) -> int:
	return point.get_slice("#", 1).to_int()


## The number of a switch in a VLAN, without the VLAN's own.
static func number_at(sim: LabSim, point: String) -> int:
	return int(sim.dev(point.get_slice("#", 0)).tree_first.get(_vlan_of(point), ORDINARY))


## The number that makes a switch the root in a VLAN: 24576, or the next step below the lowest of the others. -1 when there is none.
static func first_for(sim: LabSim, id: String, vlan: int) -> int:
	var trees: Dictionary = Rings.find(sim)["trees"]
	var own: String = LabRings._point(id, vlan)
	var low: int = PRIMARY + STEP
	for point: String in trees:
		if point != own and trees.has(own) and trees[point]["root"] == trees[own]["root"]:
			low = mini(low, number_at(sim, point))
	return low - STEP if low >= STEP else -1


# ---------------------------------------------------------------------------
# Setting it. Only LabTreeCommand calls these, and whoever reads a sheet

static func check(sim: LabSim, id: String, vlan: int, number: int) -> Dictionary:
	if not LabBundle.can_have(sim, id):
		return LabCommand.no(sim, "LAB_TREE_NOT_HERE")
	if vlan < 1 or vlan > NetworkSim.VLAN_MAX:
		return LabCommand.no(sim, "BAD_VLAN", {"max": NetworkSim.VLAN_MAX}, "vlan")
	if number == BE_FIRST:
		return {"ok": true} if first_for(sim, id, vlan) >= 0 else LabCommand.no(sim, "LAB_TREE_TOP", {}, "first")
	return {"ok": true} if number >= 0 and number <= HIGHEST and number % STEP == 0 else LabCommand.no(sim, "LAB_TREE_NUMBER", {"max": HIGHEST}, "first")


## Returns the number that it has now.
static func put(sim: LabSim, id: String, vlan: int, number: int) -> int:
	var its: Dictionary = sim.dev(id).tree_first
	if number == BE_FIRST:
		number = first_for(sim, id, vlan)
	its.erase(vlan)
	if number != ORDINARY:
		its[vlan] = number
	return number


## {"10": 4096}, with only those that are not as from the start.
static func first_to_plain(device: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = {}
	var ids: Array = device.tree_first.keys()
	ids.sort()
	for vlan: int in ids:
		out[str(vlan)] = device.tree_first[vlan]
	return out


## The same from outside, or {} when no command could have set it so.
static func tidy(sim: NetworkSim, raw: Variant) -> Dictionary:
	if not sim is LabSim or not raw is Dictionary:
		return {}
	var out: Dictionary = {}
	for key: Variant in raw as Dictionary:
		var vlan: int = str(key).to_int() if str(key).length() < 5 else 0
		var number: int = LabSheet.whole(raw[key])
		if str(vlan) != str(key) or vlan < 1 or vlan > NetworkSim.VLAN_MAX or number < 0 or number > HIGHEST or number % STEP != 0 or number == ORDINARY:
			return {}
		out[str(vlan)] = number
	return out


static func take(device: NetworkSim.SimDevice, plain: Dictionary) -> void:
	device.tree_first = {}
	for vlan: String in plain:
		device.tree_first[vlan.to_int()] = int(plain[vlan])


# ---------------------------------------------------------------------------
# For a screen

## What it costs to send out at each port with a cable: {port: cost, or NO_NUMBER}
static func costs(sim: LabSim, joined: Dictionary, device: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = {}
	for port_name: String in device.port_order:
		var cable: int = (device.ports[port_name] as NetworkSim.SimPort).cable_id
		if cable >= 0:
			out[port_name] = _cost(sim, joined, cable)
	return out


## What a screen shows of it in each VLAN of a switch: {VLAN: {"on", "first": its number, "root": the name of the root, "is_root", "root_first": the number of the
## root, "cost": NO_NUMBER when it is not known, "way": the port that leads there, or "", "unsure": BETWEEN, COST or "", "ports": {port: {"role"}}}}. Where it is
## off there is only "on".
static func snapshot(sim: LabSim, found: Dictionary, id: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(id)
	var out: Dictionary = {}
	for known: Dictionary in device.vlans:
		var vlan: int = int(known["id"])
		if device.stp_off.has(vlan):
			out[vlan] = {"on": false}
			continue
		var own: String = LabRings._point(id, vlan)
		var its: Dictionary = (found["trees"] as Dictionary).get(own, {"root": own, "cost": 0, "way": "", "ports": {}})
		var ports: Dictionary = {}
		for port_id: String in its["ports"]:
			ports[sim.port_name_of(port_id)] = (its["ports"][port_id] as Dictionary).duplicate()
		out[vlan] = {"on": true, "first": number_at(sim, own), "root": sim.device_name(str(its["root"]).get_slice("#", 0)), "is_root": its["root"] == own, "root_first": number_at(sim, its["root"]),
				"root_vlan": _vlan_of(its["root"]), "cost": its["cost"], "way": sim.port_name_of(its["way"]) if its["way"] != "" else "", "unsure": (found["unsure"] as Dictionary).get(own, ""), "ports": ports}
	return out
