class_name LabOspf
extends RefCounted
## Routers on a sheet that tell each other of their networks, with OSPF in one area.
##
## A router takes part with the networks that its own list names, as with "network ... area ..." on Cisco. On each of them it says hello, and whoever
## says hello back with the same area, mask and seconds is a neighbour. All who are joined by neighbours know the same map, and each looks for the
## ways on it that cost the least: the sum of what each router on the way asks for sending out through that side.
##
## Everything here is as it is when they have all begun at once and had time to talk. That decides who is called DR on a network, and nothing else.
## With more than one area, or with two routers of the same id that are not neighbours, the sheet does not know: a way found then says so.
##
## What each router is set to is in LabSim.ospf: device id -> {"process": 0 when it is off, "id": a number or -1, "networks": [{"ip", "wild", "area"}],
## "passive": [numbers of its networks], "default": what it says of everything else, "sides": {number: {"cost", "hello", "dead"}}, 0 is what it is
## by itself}. The rules are those of RFC 2328, see docs/NOTE_CHECKS.md.

const DISTANCE := 110
const HELLO := 10
const COST := 1
const TIMES := 4  # how many times the hello the dead time is, when nobody has said otherwise
const NUMBER := 1000000  # for ways, above every route that is typed in
const MOST := 32
const HIGHEST := 65535
const LAST_AREA := 4294967295
## Tell the others of everything else: never, while it has a way there itself, or always.
const DEFAULTS: PackedStringArray = ["", "own", "always"]


static func can_have(sim: LabSim, device: NetworkSim.SimDevice) -> bool:
	return (LabSim.facts()["ospf"] as Array).has(sim.model_of(device.id))


static func is_on(sim: LabSim, id: String) -> bool:
	return int((sim.ospf.get(id, {}) as Dictionary).get("process", 0)) > 0


# ---------------------------------------------------------------------------
# What one router is set to

## The settings of one that has none.
static func blank() -> Dictionary:
	return {"process": 1, "id": "", "networks": [], "passive": [], "default": "", "sides": {}}


static func _side_of(its: Dictionary, net_id: int) -> Dictionary:
	var kept: Dictionary = (its["sides"] as Dictionary).get(net_id, {})
	var hello: int = int(kept.get("hello", 0)) if int(kept.get("hello", 0)) > 0 else HELLO
	return {"cost": int(kept.get("cost", 0)) if int(kept.get("cost", 0)) > 0 else COST, "hello": hello,
			"dead": int(kept.get("dead", 0)) if int(kept.get("dead", 0)) > 0 else TIMES * hello}


## The area this address is in by the list, or -1 when no line of it fits. The line that says the most of the address counts.
static func area_in(networks: Array, address: int) -> int:
	var best: Dictionary = {}
	for one: Dictionary in networks:
		if address >= 0 and _fits(one, address) and (best.is_empty() or int(one["wild"]) < int(best["wild"])):
			best = one
	return -1 if best.is_empty() else int(best["area"])


static func _fits(one: Dictionary, address: int) -> bool:
	var counts: int = Ip.FULL & ~int(one["wild"])
	return (int(one["ip"]) & counts) == (address & counts)


## The list as it is when this network is put in an area, or taken out with -1, and all the others stay as they are. For whoever ticks.
static func choose(device: NetworkSim.SimDevice, networks: Array, net: RouterNet, area: int) -> Array:
	var out: Array = networks.filter(func(one: Dictionary) -> bool: return not _fits(one, net.ip))
	for other: RouterNet in device.nets:
		var was: int = area_in(networks, other.ip)
		if other != net and was >= 0 and area_in(out, other.ip) != was:
			out.append(_line_for(other, was))
	if area >= 0:
		out.append(_line_for(net, area))
	return out


## All the settings, as put() takes them, with this side set so. See LabOspfSideCommand.
static func with_side(sim: LabSim, id: String, net_id: int, its: Dictionary) -> Dictionary:
	var out: Dictionary = to_plain(sim, id)
	var net: RouterNet = sim.net_of(sim.dev(id), net_id)
	var networks: Array = sim.ospf[id]["networks"]
	if area_in(networks, net.ip) != int(its["area"]):
		out["networks"] = _networks_to_plain(choose(sim.dev(id), networks, net, int(its["area"])))
	(out["passive"] as Array).erase(net_id)
	if bool(its.get("quiet", false)):
		(out["passive"] as Array).append(net_id)
	out["sides"][str(net_id)] = {"cost": its.get("cost", 0), "hello": its.get("hello", 0), "dead": its.get("dead", 0)}
	return out


static func _networks_to_plain(networks: Array) -> Array:
	return networks.map(func(one: Dictionary) -> Dictionary: return {"ip": Ip.to_text(one["ip"]), "wild": Ip.to_text(one["wild"]), "area": one["area"]})


static func _line_for(net: RouterNet, area: int) -> Dictionary:
	return {"ip": Ip.network_of(net.ip, net.mask), "wild": Ip.FULL & ~net.mask, "area": area}


## Its id: the one that was typed in, or else the highest address it has in use. -1 when it has none, and then it does not begin.
static func router_id(sim: LabSim, device: NetworkSim.SimDevice) -> int:
	var typed: int = int(sim.ospf[device.id]["id"])
	if typed >= 0:
		return typed
	var best: int = -1
	for net: RouterNet in device.nets:
		if net.ip >= 0 and Routes._has_light(sim, device, net):
			best = maxi(best, net.ip)
	var wan: NetworkSim.SimPort = device.ports.get(NetworkSim.WAN)
	if wan != null and wan.ip >= 0 and Routes._has_light(sim, device, null):
		best = maxi(best, wan.ip)
	return best


# ---------------------------------------------------------------------------
# The map

## {"sides": [side], "roots": {router: the one its piece of the map is known by}, "unsure": {root: {"variant", "names", "value"}}, "apart": [two that hear
## each other and are no neighbours: {"a", "b": sides, "why"}]}. A side is {"router", "net", "area", "cost", "hello", "dead", "passive", "id", "group"}, where those
## with the same group are neighbours of each other.
static func find(sim: LabSim) -> Dictionary:
	var out: Dictionary = {"sides": [] as Array[Dictionary], "roots": {}, "unsure": {}, "apart": [] as Array[Dictionary]}
	var sides: Array[Dictionary] = out["sides"]
	for id: String in sim.ids():
		if is_on(sim, id):
			sides.append_array(_sides(sim, sim.dev(id)))
	var by_place: Dictionary = {}
	for at: int in sides.size():
		sides[at]["group"] = at
		by_place["%s %d" % [sides[at]["router"], (sides[at]["net"] as RouterNet).id]] = at
	for at: int in sides.size():
		var one: Dictionary = sides[at]
		var device: NetworkSim.SimDevice = sim.dev(one["router"])
		for entry: Dictionary in Wires.segment(sim, device, "", one["net"]):
			var there: int = int(by_place.get("%s %d" % [entry["device"], entry["net"]], -1))
			if there <= at or sides[there]["router"] == one["router"] or not Wires.hears_back(sim, device, "", one["net"], entry):
				continue
			var why: String = _why_apart(sim, one, sides[there])
			if why != "":
				(out["apart"] as Array).append({"a": one, "b": sides[there], "why": why})
				continue
			var from: int = sides[there]["group"]
			for other: Dictionary in sides:
				if other["group"] == from:
					other["group"] = one["group"]
	_join_up(sim, out)
	return out


static func _sides(sim: LabSim, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var its: Dictionary = sim.ospf[device.id]
	var own: int = router_id(sim, device)
	if own < 0:
		return out
	for net: RouterNet in device.nets:
		var area: int = area_in(its["networks"], net.ip)
		if area < 0 or not Routes._has_light(sim, device, net):
			continue
		var all: Dictionary = {}
		for one: Dictionary in its["networks"]:
			if _fits(one, net.ip):
				all[one["area"]] = true
		out.append(_side_of(its, net.id).merged({"router": device.id, "net": net, "area": area, "areas": all.keys(), "passive": (its["passive"] as Array).has(net.id), "id": own}))
	return out


## Why these two are no neighbours, by what a router looks at when it gets a hello, or "".
static func _why_apart(sim: LabSim, one: Dictionary, other: Dictionary) -> String:
	var mine: RouterNet = one["net"]
	var its: RouterNet = other["net"]
	if not Ip.same_network(mine.ip, its.ip, mine.mask) or not Ip.same_network(mine.ip, its.ip, its.mask):
		return "net"
	if mine.ip == its.ip:
		return "ip"
	if bool(one["passive"]) or bool(other["passive"]):
		return "passive"
	if not LabAcl.stops_hello(sim, one, other).is_empty():
		return "filter"
	if one["area"] != other["area"]:
		return "area"
	if mine.mask != its.mask:
		return "mask"
	if one["hello"] != other["hello"] or one["dead"] != other["dead"]:
		return "timers"
	return "id" if one["id"] == other["id"] else ""


## Which routers have the same map, and which of the maps nobody can be sure of.
static func _join_up(sim: LabSim, out: Dictionary) -> void:
	var roots: Dictionary = out["roots"]
	var sides: Array[Dictionary] = out["sides"]
	for side: Dictionary in sides:
		roots[side["router"]] = side["router"]
	for one: Dictionary in sides:
		for other: Dictionary in sides:
			if one["group"] == other["group"] and roots[one["router"]] != roots[other["router"]]:
				var from: String = roots[other["router"]]
				for router: String in roots:
					if roots[router] == from:
						roots[router] = roots[one["router"]]
	for root: String in roots:
		if roots[root] != root:
			continue
		var areas: Dictionary = {}
		var holders: Dictionary = {}  # router id -> who has it
		for side: Dictionary in sides:
			if roots[side["router"]] == root:
				for area: int in side["areas"]:
					areas[area] = true
				var both: Dictionary = holders.get_or_add(side["id"], {})
				both[side["router"]] = true
		if areas.size() > 1:
			var numbers: Array = areas.keys()
			numbers.sort()
			out["unsure"][root] = {"variant": "ospf_area", "names": _names(sim, roots.keys().filter(func(router: String) -> bool: return roots[router] == root)),
					"value": ", ".join(numbers.map(func(number: int) -> String: return str(number))), "routers": roots.keys().filter(func(router: String) -> bool: return roots[router] == root)}
			continue
		for number: int in holders:
			if (holders[number] as Dictionary).size() > 1:
				out["unsure"][root] = {"variant": "ospf_id", "names": _names(sim, (holders[number] as Dictionary).keys()), "value": Ip.to_text(number), "routers": (holders[number] as Dictionary).keys()}


static func _names(sim: LabSim, routers: Array) -> String:
	var names: Array = routers.map(func(id: String) -> String: return sim.device_name(id))
	return names[0] if names.size() == 1 else "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


# ---------------------------------------------------------------------------
# The ways

## How far it is from this router to each of the others on its map, and through whom: {router: {"cost", "through": [{"net", "via"}]}}. With two ways that
## cost the same, both are there.
static func distances(found: Dictionary, from: String) -> Dictionary:
	var out: Dictionary = {from: {"cost": 0, "through": []}}
	var left: Dictionary = {from: true}
	while not left.is_empty():
		var near: String = ""
		for router: String in left:
			if near == "" or int(out[router]["cost"]) < int(out[near]["cost"]):
				near = router
		left.erase(near)
		for side: Dictionary in found["sides"]:
			if side["router"] != near:
				continue
			for other: Dictionary in found["sides"]:
				if other["group"] != side["group"] or other["router"] == near:
					continue
				var cost: int = int(out[near]["cost"]) + int(side["cost"])
				var through: Array = out[near]["through"] if near != from else [{"net": side["net"], "via": (other["net"] as RouterNet).ip}]
				if not out.has(other["router"]) or cost < int(out[other["router"]]["cost"]):
					out[other["router"]] = {"cost": cost, "through": through.duplicate()}
					left[other["router"]] = true
				elif cost == int(out[other["router"]]["cost"]):
					_put_together(out[other["router"]]["through"], through)
	return out


static func _put_together(there: Array, more: Array) -> void:
	for one: Dictionary in more:
		if not there.any(func(old: Dictionary) -> bool: return old["net"] == one["net"] and old["via"] == one["via"]):
			there.append(one)


## The ways this router has been told of, as in Routes.ways(), and with "cost", "code": how "show ip route" begins the line, and "unsure" when the sheet
## can't stand for it. A network of its own that has a light is not among them.
static func ways(sim: LabSim, found: Dictionary, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (found["roots"] as Dictionary).has(device.id):
		return out
	var far: Dictionary = distances(found, device.id)
	var best: Dictionary = {}  # [network, mask] -> {"cost", "through"}
	for side: Dictionary in found["sides"]:
		if side["router"] == device.id or not far.has(side["router"]):
			continue
		var net: RouterNet = side["net"]
		_offer(best, [Ip.network_of(net.ip, net.mask), net.mask], int(far[side["router"]]["cost"]) + int(side["cost"]), far[side["router"]]["through"])
	for net: RouterNet in device.nets:
		if net.ip >= 0 and Routes._has_light(sim, device, net):
			best.erase([Ip.network_of(net.ip, net.mask), net.mask])
	var unsure: Dictionary = (found["unsure"] as Dictionary).get(found["roots"][device.id], {})
	for place: Array in best:
		_add_ways(out, place, best[place], "O", unsure)
	_add_default(sim, out, far, device, unsure)
	return out


static func _offer(best: Dictionary, place: Array, cost: int, through: Array) -> void:
	if not best.has(place) or cost < int(best[place]["cost"]):
		best[place] = {"cost": cost, "through": through.duplicate()}
	elif cost == int(best[place]["cost"]):
		_put_together(best[place]["through"], through)


static func _add_ways(out: Array[Dictionary], place: Array, way: Dictionary, code: String, unsure: Dictionary) -> void:
	for through: Dictionary in way["through"]:
		var one: Dictionary = {"side": "lan", "net": through["net"], "to": place[0], "mask": place[1], "distance": DISTANCE, "id": NUMBER + out.size(), "up": true, "via": through["via"],
				"cost": way["cost"], "code": code}
		if not unsure.is_empty():
			one["unsure"] = unsure
		out.append(one)


## Everything else, from the nearest of those who say they have a way there. It is what Cisco calls an external route of type 2, and says 1 whatever the
## way to it costs.
static func _add_default(sim: LabSim, out: Array[Dictionary], far: Dictionary, device: NetworkSim.SimDevice, unsure: Dictionary) -> void:
	var firm: Array[String] = []
	var loose: Array[String] = []  # their own way counts as more than OSPF, so they only tell of it when nobody else does
	for router: String in far:
		var says: String = sim.ospf[router]["default"]
		var own: int = _own_default(sim, sim.dev(router))
		if says == "always" or (says == "own" and own > 0 and own < DISTANCE):
			firm.append(router)
		elif says == "own" and own > 0:
			loose.append(router)
	var tellers: Array[String] = firm if not firm.is_empty() else loose
	var others: Array[String] = tellers.filter(func(router: String) -> bool: return router != device.id)
	if others.is_empty():
		return
	var why: Dictionary = unsure
	if why.is_empty() and ((firm.is_empty() and loose.size() > 1) or (tellers.has(device.id) and _own_default(sim, device) == 0)):
		why = {"variant": "ospf_default", "names": _names(sim, tellers), "value": "", "routers": tellers}
	var best: Dictionary = {}
	for router: String in others:
		_offer(best, [0, 0], int(far[router]["cost"]), far[router]["through"])
	best[[0, 0]]["cost"] = 1
	_add_ways(out, [0, 0], best[[0, 0]], "O*E2", why)


## What its own way to everything else counts as, or 0 when it has none that is in use.
static func _own_default(sim: LabSim, device: NetworkSim.SimDevice) -> int:
	var least: int = 0
	for way: Dictionary in Routes.told(sim, device):
		if int(way["mask"]) == 0 and bool(way["up"]) and (least == 0 or int(way["distance"]) < least):
			least = int(way["distance"])
	return least


# ---------------------------------------------------------------------------
# Neighbours

## [{"id", "ip", "router", "net", "state": "FULL" or "2WAY", "role": "DR", "BDR" or "DROTHER", "dead"}]: the neighbours of this router, side by side.
static func neighbours(found: Dictionary, router: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side: Dictionary in found["sides"]:
		if side["router"] != router:
			continue
		var there: Array[Dictionary] = on_network(found, side)
		for at: int in there.size():
			if there[at]["router"] != router:
				out.append({"id": Ip.to_text(there[at]["id"]), "ip": Ip.to_text((there[at]["net"] as RouterNet).ip), "router": there[at]["router"], "net": (side["net"] as RouterNet).id,
						"state": "FULL" if at < 2 or there.find(side) < 2 else "2WAY", "role": role(there, at), "dead": side["dead"]})
	return out


## Everybody who is a neighbour of this side, and itself, the one with the highest id first: that one is DR when all begin at once, and the next is BDR.
static func on_network(found: Dictionary, side: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for other: Dictionary in found["sides"]:
		if other["group"] == side["group"]:
			out.append(other)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] > b["id"])
	return out


static func role(there: Array[Dictionary], at: int) -> String:
	return ["DR", "BDR"][at] if at < 2 else "DROTHER"


## Two routers that hear each other and both use OSPF, but one of them not on the network between them: [{"a": side, "b": router, "net": its network}].
static func left_out(sim: LabSim, found: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side: Dictionary in found["sides"]:
		var device: NetworkSim.SimDevice = sim.dev(side["router"])
		for entry: Dictionary in Wires.segment(sim, device, "", side["net"]):
			var other: String = entry["device"]
			if int(entry["net"]) == 0 or other == device.id or not is_on(sim, other):
				continue
			var net: RouterNet = sim.net_of(sim.dev(other), int(entry["net"]))
			if net.ip >= 0 and Ip.same_network(net.ip, (side["net"] as RouterNet).ip, net.mask) and area_in(sim.ospf[other]["networks"], net.ip) < 0:
				out.append({"a": side, "b": other, "net": net})
	return out


# ---------------------------------------------------------------------------
# Setting it, and as plain values. Only LabOspfCommand calls these, and whoever reads a sheet

## Whether a router can be set so. {} switches it off and forgets all of it.
static func check(sim: LabSim, id: String, raw: Dictionary) -> Dictionary:
	if not sim.has_device(id) or not can_have(sim, sim.dev(id)):
		return LabCommand.no(sim, "LAB_NO_OSPF")
	if raw.is_empty():
		return {"ok": true}
	var process: int = LabSheet.whole(raw.get("process", null))
	if process < 0 or process > HIGHEST:
		return LabCommand.no(sim, "LAB_OSPF_PROCESS", {}, "process")
	if not raw.get("id", null) is String or (str(raw["id"]) != "" and Ip.parse(str(raw["id"])) <= 0):
		return LabCommand.no(sim, "LAB_OSPF_ID", {"value": str(raw.get("id", "")).left(40)}, "id")
	if not raw.get("default", null) is String or not DEFAULTS.has(raw["default"]) or not raw.get("networks", null) is Array or not raw.get("passive", null) is Array \
			or not raw.get("sides", null) is Dictionary:
		return LabCommand.no(sim, "LAB_NOTHING")
	if (raw["networks"] as Array).size() > MOST:
		return LabCommand.no(sim, "LAB_OSPF_FULL", {"max": MOST}, "networks")
	var seen: Dictionary = {}
	for one: Variant in raw["networks"] as Array:
		var said: Dictionary = _check_network(sim, one)
		if not bool(said["ok"]):
			return said
		if seen.has([one["ip"], one["wild"]]):
			return LabCommand.no(sim, "LAB_OSPF_TWICE", {"value": one["ip"]}, "networks")
		seen[[one["ip"], one["wild"]]] = true
	for number: Variant in raw["passive"] as Array:
		if sim.net_of(sim.dev(id), LabSheet.whole(number)) == null or (raw["passive"] as Array).count(number) > 1:
			return LabCommand.no(sim, "UNKNOWN_NET")
	for number: Variant in raw["sides"] as Dictionary:
		if sim.net_of(sim.dev(id), str(number).to_int()) == null or not raw["sides"][number] is Dictionary:
			return LabCommand.no(sim, "UNKNOWN_NET")
		for key: String in ["cost", "hello", "dead"]:
			var value: int = LabSheet.whole((raw["sides"][number] as Dictionary).get(key, null))
			if value < 0 or value > HIGHEST:
				return LabCommand.no(sim, "LAB_OSPF_COST" if key == "cost" else "LAB_OSPF_SECONDS", {"max": HIGHEST}, key)
	return {"ok": true}


static func _check_network(sim: LabSim, one: Variant) -> Dictionary:
	if not one is Dictionary or not (one as Dictionary).get("ip", null) is String or not (one as Dictionary).get("wild", null) is String:
		return LabCommand.no(sim, "LAB_OSPF_NETWORK", {"value": ""}, "networks")
	var ip: int = Ip.parse(one["ip"])
	var wild: int = Ip.parse(one["wild"])
	if ip < 0:
		return LabCommand.no(sim, "LAB_OSPF_NETWORK", {"value": str(one["ip"]).left(40)}, "networks")
	if wild < 0 or (wild & (wild + 1)) != 0:
		if Ip.is_valid_mask(wild):
			return LabCommand.no(sim, "LAB_OSPF_WILD_MASK", {"value": one["wild"], "right": Ip.to_text(Ip.FULL & ~wild)}, "networks")
		return LabCommand.no(sim, "LAB_OSPF_WILD", {"value": str(one["wild"]).left(40)}, "networks")
	if whole_area((one as Dictionary).get("area", null)) < 0:
		return LabCommand.no(sim, "LAB_OSPF_AREA", {}, "area")
	return {"ok": true}


## An area's number, or -1.
static func whole_area(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floorf(float(value)) or float(value) < 0.0 or float(value) > float(LAST_AREA):
		return -1
	return int(value)


static func put(sim: LabSim, id: String, raw: Dictionary) -> void:
	if raw.is_empty():
		sim.ospf.erase(id)
		return
	var its: Dictionary = {"process": LabSheet.whole(raw["process"]), "id": Ip.parse(str(raw["id"])), "networks": [], "passive": [], "default": raw["default"], "sides": {}}
	for one: Dictionary in raw["networks"]:
		var wild: int = Ip.parse(one["wild"])
		# What the router does not look at is 0 in its list, whatever was typed.
		its["networks"].append({"ip": Ip.parse(one["ip"]) & (Ip.FULL & ~wild), "wild": wild, "area": whole_area(one["area"])})
	for number: Variant in raw["passive"]:
		its["passive"].append(LabSheet.whole(number))
	its["passive"].sort()
	for number: Variant in raw["sides"]:
		var side: Dictionary = {}
		for key: String in ["cost", "hello", "dead"]:
			side[key] = LabSheet.whole(raw["sides"][number][key])
		if side != {"cost": 0, "hello": 0, "dead": 0}:
			its["sides"][str(number).to_int()] = side
	if int(its["process"]) == 0 and (its["sides"] as Dictionary).is_empty():
		sim.ospf.erase(id)
		return
	sim.ospf[id] = its


## A network that is gone takes what was said of it along.
static func tidy(sim: LabSim) -> void:
	for id: String in sim.ospf:
		var its: Dictionary = sim.ospf[id]
		its["passive"] = (its["passive"] as Array).filter(func(number: int) -> bool: return sim.net_of(sim.dev(id), number) != null)
		for number: int in (its["sides"] as Dictionary).keys():
			if sim.net_of(sim.dev(id), number) == null:
				(its["sides"] as Dictionary).erase(number)


## The settings as put() takes them, or {}.
static func to_plain(sim: LabSim, id: String) -> Dictionary:
	if not sim.ospf.has(id):
		return {}
	var its: Dictionary = sim.ospf[id]
	var out: Dictionary = {"process": its["process"], "id": Ip.to_text(its["id"]), "networks": _networks_to_plain(its["networks"]), "passive": (its["passive"] as Array).duplicate(), "default": its["default"], "sides": {}}
	for number: int in its["sides"]:
		out["sides"][str(number)] = (its["sides"][number] as Dictionary).duplicate()
	return out


## What a screen shows of it, beside the settings: the id it goes by, its networks with "area" -1 for those it leaves out, its neighbours, whoever it hears
## without being a neighbour, and the ways it was told of.
static func snapshot(sim: LabSim, found: Dictionary, id: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(id)
	var out: Dictionary = {"set": to_plain(sim, id), "on": is_on(sim, id), "id": "", "nets": {}, "neighbours": [], "apart": [], "ways": []}
	if not is_on(sim, id):
		return out
	out["id"] = Ip.to_text(router_id(sim, device))
	for net: RouterNet in device.nets:
		out["nets"][net.id] = _side_of(sim.ospf[id], net.id).merged({"area": area_in(sim.ospf[id]["networks"], net.ip), "passive": (sim.ospf[id]["passive"] as Array).has(net.id),
				"lit": Routes._has_light(sim, device, net)})
	for one: Dictionary in neighbours(found, id):
		out["neighbours"].append(one.merged({"name": sim.device_name(one["router"])}))
	for two: Dictionary in found["apart"]:
		for pair: Array in [["a", "b"], ["b", "a"]]:
			if two[pair[0]]["router"] == id:
				out["apart"].append(why_values(sim, two[pair[0]], two[pair[1]], two["why"]))
	for way: Dictionary in ways(sim, found, device):
		out["ways"].append({"to": Ip.to_text(way["to"]), "mask": Ip.to_text(way["mask"]), "via": Ip.to_text(way["via"]), "cost": way["cost"], "code": way["code"], "net": (way["net"] as RouterNet).id,
				"unsure": way.has("unsure")})
	return out


## {"why", "other": name, "router", "net", "value": what this one says, "other_value": what the other says}
static func why_values(sim: LabSim, mine: Dictionary, other: Dictionary, why: String) -> Dictionary:
	var out: Dictionary = {"why": why, "device": sim.device_name(mine["router"]), "other": sim.device_name(other["router"]), "router": other["router"], "net": (mine["net"] as RouterNet).id, "value": "",
			"other_value": "", "quiet": sim.device_name((mine if bool(mine["passive"]) else other)["router"])}
	if why == "filter":
		var barred: Dictionary = LabAcl.stops_hello(sim, mine, other)
		out.merge({"barred_by": sim.device_name(barred["router"]), "list": barred["list"]})
	for pair: Array in [["value", mine], ["other_value", other]]:
		var side: Dictionary = pair[1]
		var net: RouterNet = side["net"]
		match why:
			"net", "ip":
				out[pair[0]] = Ip.to_text(net.ip)
			"area":
				out[pair[0]] = str(side["area"])
			"mask":
				out[pair[0]] = Ip.to_text(net.mask)
			"timers":
				out[pair[0]] = "%d and %d" % [side["hello"], side["dead"]]
			"id":
				out[pair[0]] = Ip.to_text(side["id"])
	return out
