class_name Routes
extends RefCounted
## The ways a router has been told of by hand, and which way it takes.
##
## A route says: whatever is for these addresses goes to that router over there. It is kept in SimDevice.routes as
## {"id", "to", "mask", "via", "distance"}, with addresses as numbers. A router's own networks and its line to the internet are ways
## too, without anybody having said so.
##
## The longest mask that holds an address wins. Among equals the one that counts as the least wins: a network of its own counts as 0, the
## internet line as 1, and a route as what somebody has written. A way whose port has no light is not there, so one that counts as
## more takes over, and gives back when the light returns.
##
## A router without routes never comes here: Walk._nat_route() has its own lines for that.

const LEAST := 1
const MOST := 254
## What a router does with something it only passes on as a switch does, without reading where it is going.
const PASSED: PackedStringArray = ["bridge", "switch"]

## Whether anybody can give a router a route: "open_routes" in data/site_work.json. A test can say otherwise, as with Errands.forced.
static var forced: int = -1


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_routes", false))


## How many routes a router of this model holds, or 0 for one that cannot be told of any.
static func room_for(model: String) -> int:
	return int(((OutWork.read_file(NetworkSim.DEVICES_PATH)["models"] as Dictionary).get(model, {}) as Dictionary).get("routes", 0)) if is_open() else 0


static func with_id(device: NetworkSim.SimDevice, id: int) -> Dictionary:
	for route: Dictionary in device.routes:
		if int(route["id"]) == id:
			return route
	return {}


# ---------------------------------------------------------------------------
# Changing. Only the commands call these, after Checks.check_route().

## Write a route over the one with this id, or a new one with 0. Returns its id.
static func put(sim: NetworkSim, device_id: String, id: int, to: String, mask: String, via: String, distance: int) -> int:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	var route: Dictionary = with_id(device, id)
	if route.is_empty():
		route["id"] = 1
		for other: Dictionary in device.routes:
			route["id"] = maxi(int(route["id"]), int(other["id"]) + 1)
		device.routes.append(route)
	route.merge({"to": Ip.parse(to), "mask": Ip.parse(mask), "via": Ip.parse(via), "distance": distance}, true)
	sim._settle()
	return int(route["id"])


static func remove(sim: NetworkSim, device_id: String, id: int) -> void:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	device.routes.erase(with_id(device, id))
	sim._settle()


# ---------------------------------------------------------------------------
# Which way

## Where a router with routes sends something for this address: as in Walk._nat_route(), and with "via", the next router, and "route",
## the route's id, when it was a route that decided.
static func pick(sim: NetworkSim, device: NetworkSim.SimDevice, dest: int) -> Dictionary:
	var best: Dictionary = {}
	for way: Dictionary in ways(sim, device):
		if Ip.same_network(int(way["to"]), dest, int(way["mask"])) and (best.is_empty() or _is_better(way, best)):
			best = way
	if best.is_empty():
		return {"side": "", "net": null}
	var out: Dictionary = {"side": best["side"], "net": best["net"]}
	if best.has("via"):
		out.merge({"via": best["via"], "route": best["id"], "to": best["to"], "mask": best["mask"]})
	if best.has("unsure"):
		out["unsure"] = best["unsure"]
	return out


## Every way it has, those that other routers have told it of among them.
static func ways(sim: NetworkSim, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = told(sim, device)
	if sim.learns(device):
		out.append_array(sim.learned(device))
	return out


## The ways it has from its own settings: {"side", "net", "to", "mask", "distance", "id", "up"}, with "via" for a route. The ones it was born with come first.
## A route through somebody who is on none of its networks leads nowhere, and is not among them.
static func told(sim: NetworkSim, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	for net: RouterNet in sim.set_nets(device):
		out.append({"side": "lan", "net": net, "to": Ip.network_of(net.ip, net.mask), "mask": net.mask, "distance": 0, "id": 0, "up": _has_light(sim, device, net)})
	if wan.ip >= 0:
		var up: bool = _has_light(sim, device, null)
		out.append({"side": "wan", "net": null, "to": Ip.network_of(wan.ip, wan.mask), "mask": wan.mask, "distance": 0, "id": 0, "up": up})
		if device.wan_gateway >= 0:
			out.append({"side": "default", "net": null, "to": 0, "mask": 0, "distance": sim.default_distance(device), "id": 0, "up": up})
	for route: Dictionary in device.routes:
		var through: Dictionary = _through(device, int(route["via"]))
		if not through.is_empty():
			var way: Dictionary = route.duplicate()
			way.merge(through)
			way["up"] = _has_light(sim, device, through["net"] as RouterNet)
			out.append(way)
	return out


## The side of the router where this address is, when it is on one of its own networks: {"side", "net"}, or {}.
static func _through(device: NetworkSim.SimDevice, via: int) -> Dictionary:
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	for net: RouterNet in device.nets:
		if net.holds(via):
			return {"side": "lan", "net": net}
	return {"side": "wan", "net": null} if Ip.same_network(wan.ip, via, wan.mask) else {}


static func _has_light(sim: NetworkSim, device: NetworkSim.SimDevice, net: RouterNet) -> bool:
	var ports: PackedStringArray = sim.net_ports(device, net) if net != null else PackedStringArray([NetworkSim.WAN])
	return Array(ports).any(func(port_name: String) -> bool: return NightPower._is_lit(sim, device.id + "/" + port_name))


## One with light goes before one without. When none has any, the best of them says what is wrong.
static func _is_better(way: Dictionary, than: Dictionary) -> bool:
	if bool(way["up"]) != bool(than["up"]):
		return bool(way["up"])
	var longer: int = Ip.prefix_length(int(way["mask"])) - Ip.prefix_length(int(than["mask"]))
	if longer != 0:
		return longer > 0
	if int(way["distance"]) != int(than["distance"]):
		return int(way["distance"]) < int(than["distance"])
	return int(way["id"]) < int(than["id"])


# ---------------------------------------------------------------------------
# As plain values

## For a save, and for what a box keeps when its power goes.
static func to_plain(device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for route: Dictionary in device.routes:
		out.append({"id": route["id"], "to": Ip.to_text(int(route["to"])), "mask": Ip.to_text(int(route["mask"])), "via": Ip.to_text(int(route["via"])), "distance": route["distance"]})
	return out


## The same for a player's screen, with what each one does now under "now": "used", "waits" for a better one to go, or "down" when there is no
## light on the port it goes out through, or "lost" when the next router is on none of its networks any more.
static func snapshot(sim: NetworkSim, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var all: Array[Dictionary] = ways(sim, device)
	var out: Array[Dictionary] = to_plain(device)
	for route: Dictionary in out:
		var own: Array[Dictionary] = all.filter(func(way: Dictionary) -> bool: return way.has("via") and int(way["id"]) == int(route["id"]))
		if own.is_empty():
			route["now"] = "lost"
		elif not bool(own[0]["up"]):
			route["now"] = "down"
		else:
			route["now"] = "waits" if all.any(func(way: Dictionary) -> bool:
				return bool(way["up"]) and int(way["to"]) == int(own[0]["to"]) and int(way["mask"]) == int(own[0]["mask"]) and _is_better(way, own[0])) else "used"
	return out


## Take over what to_plain() wrote. Returns false for what no command could have made. That the next router is on one of its networks is not
## asked: those can have been changed since.
static func load_plain(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	device.routes = []
	if not saved.has("routes"):
		return true
	if not saved["routes"] is Array or (saved["routes"] as Array).size() > int((sim._models.get(device.model, {}) as Dictionary).get("routes", 0)):
		return false
	for raw: Variant in saved["routes"] as Array:
		if not raw is Dictionary or not ["to", "mask", "via"].all(func(key: String) -> bool: return (raw as Dictionary).get(key, null) is String):
			return false
		var route: Dictionary = {"id": SimSave._whole(raw.get("id", null)), "to": Ip.parse(raw["to"]), "mask": Ip.parse(raw["mask"]), "via": Ip.parse(raw["via"]),
				"distance": SimSave._whole(raw.get("distance", null))}
		if int(route["id"]) < 1 or not with_id(device, int(route["id"])).is_empty() or not is_network(int(route["to"]), int(route["mask"])) or not Ip.is_unicast(int(route["via"])) \
				or int(route["distance"]) < LEAST or int(route["distance"]) > MOST or not twin_of(device, int(route["to"]), int(route["mask"]), int(route["distance"])).is_empty():
			return false
		device.routes.append(route)
	return true


## True when these two are the number and the mask of a whole network that can be led to. 0.0.0.0 with 0.0.0.0 is everything.
static func is_network(to: int, mask: int) -> bool:
	return (to == 0 and mask == 0) or (Ip.is_valid_mask(mask) and Ip.is_unicast(to) and Ip.network_of(to, mask) == to)


## Another route to the same network that counts as the same, or {}.
static func twin_of(device: NetworkSim.SimDevice, to: int, mask: int, distance: int, but: int = 0) -> Dictionary:
	for route: Dictionary in device.routes:
		if int(route["id"]) != but and int(route["to"]) == to and int(route["mask"]) == mask and int(route["distance"]) == distance:
			return route
	return {}


# ---------------------------------------------------------------------------
# What a trace says about it

## A network in a sentence: its first and last address, or "everything else".
static func called(sim: NetworkSim, to: int, mask: int) -> String:
	return str(sim._net_texts["everything"]) if mask == 0 else Ip.range_text(to, mask)


## Why something that was sent out on the internet had no business there: {"variant", "router": id, "values"}, or {}. Either the
## router has never been told of that network, or its route there has no light.
static func why_outside(sim: NetworkSim, there: Array, dest: int) -> Dictionary:
	var device: NetworkSim.SimDevice = _last_router(sim, there)
	if device == null or not Ip.is_private(dest) or sim.routes_for(device.model) == 0:
		return {}
	var values: Dictionary = {"router": _said(sim, device, sim.place), "dest": Ip.to_text(dest)}
	for way: Dictionary in ways(sim, device):
		if way.has("via") and int(way["mask"]) != 0 and Ip.same_network(int(way["to"]), dest, int(way["mask"])):
			values.merge({"network": called(sim, int(way["to"]), int(way["mask"])), "next": Ip.to_text(int(way["via"])), "port": _ports_text(sim, device, way["net"] as RouterNet)})
			return {"variant": "route_down", "router": device.id, "values": values}
	return {"variant": "no_route_there", "router": device.id, "values": values}


## The router the answer got lost at because it knows no way back, when a route had led there: {"variant", "router": id, "values"}, or {}.
## `dest` is who the answer was for when it was lost, and `sender` the port of whoever began.
static func no_way_back(sim: NetworkSim, there: Array, back: Array, dest: int, sender: NetworkSim.SimPort) -> Dictionary:
	var led: Array = there.filter(func(hop: Dictionary) -> bool: return str(hop["key"]) == "forward_route")
	var device: NetworkSim.SimDevice = _last_router(sim, back)
	if led.is_empty() or device == null or dest < 0:
		return {}
	var way: Dictionary = Walk._nat_route(sim, device, dest)
	if str(way["side"]) == "lan" or way.has("via") or way.has("unsure"):
		return {}
	var asker: NetworkSim.SimDevice = sim.dev(str((led[-1] as Dictionary)["device"]))
	var values: Dictionary = {"router": _said(sim, device, asker.site), "network": Ip.range_text(sender.ip, sender.mask) if Ip.same_network(sender.ip, dest, sender.mask) else Ip.to_text(dest),
			"inside": Ip.to_text(dest), "other": _said(sim, asker, device.site), "next": ""}
	values["sent"] = str(sim._net_texts["answer_out" if str(way["side"]) != "" else "answer_dropped"]).format({"network": values["network"]})
	for own: Dictionary in ways(sim, device):
		if own.has("via") and int(own["mask"]) != 0 and Ip.same_network(int(own["to"]), dest, int(own["mask"])):
			values.merge({"next": Ip.to_text(int(own["via"])), "port": _ports_text(sim, device, own["net"] as RouterNet)}, true)
			return {"variant": "route_back_down", "router": device.id, "values": values}
	# The number it needs is the one the other router has on the network between the two.
	for net: RouterNet in asker.nets:
		if device.nets.any(func(mine: RouterNet) -> bool: return mine.holds(net.ip)):
			values["next"] = Ip.to_text(net.ip)
	if sim.learns(device):
		return {"variant": "no_route_back_ospf", "router": device.id, "values": values}
	return {"variant": "no_route_back" if str(values["next"]) != "" else "no_route_back_bare", "router": device.id, "values": values}


## The last router something was passed on by, or null.
static func _last_router(sim: NetworkSim, hops: Array) -> NetworkSim.SimDevice:
	for place: int in range(hops.size() - 1, -1, -1):
		var device: NetworkSim.SimDevice = sim.dev(str((hops[place] as Dictionary)["device"]))
		if device.kind == "nat_router" and not str((hops[place] as Dictionary)["key"]) in PASSED:
			return device
	return null


## What a router is called when it matters which one: "Tallnet R8 at our office", unless it stands in this place itself. Two places can have
## the same model. "Clinic's Tallnet R5" says it already.
static func _said(sim: NetworkSim, device: NetworkSim.SimDevice, from: String) -> String:
	var place: String = Sites.called(sim, device.site)
	if device.site == from or device.name.to_lower().begins_with(place.trim_prefix("the ").to_lower() + "'s "):
		return device.name
	return str(sim._net_texts["router_at"]).format({"name": device.name, "place": place})


## Where a route has carried something to another place, the router it stopped at is called by its place too: there can be one just like it on the
## table in front of whoever asks. `values` has the name under "device".
static func with_its_place(sim: NetworkSim, from: String, stopped_at: String, hops: Array, values: Dictionary) -> Dictionary:
	if not sim.has_device(stopped_at) or not sim.has_device(from) or sim.dev(stopped_at).kind != "nat_router" or str(values.get("device", "")) != sim.dev(stopped_at).name:
		return values
	if not hops.any(func(hop: Dictionary) -> bool: return str(hop["key"]) == "forward_route"):
		return values
	var out: Dictionary = values.duplicate()
	out["device"] = _said(sim, sim.dev(stopped_at), sim.dev(from).site)
	return out


static func _ports_text(sim: NetworkSim, device: NetworkSim.SimDevice, net: RouterNet) -> String:
	if net == null:
		return sim.port_label(device, NetworkSim.WAN)
	var ports: PackedStringArray = sim.net_ports(device, net)
	return sim.port_label(device, ports[0]) if ports.size() == 1 else device.lan_label


## The route that would take over if the internet line's port lost its light, as {"next"}, or {}. Behind an address that was typed in it never
## does when only the line is dead.
static func waiting_for_line(sim: NetworkSim, device: NetworkSim.SimDevice, dest: int) -> Dictionary:
	var spare: Dictionary = {}
	for way: Dictionary in ways(sim, device):
		if way.has("via") and bool(way["up"]) and Ip.same_network(int(way["to"]), dest, int(way["mask"])) and (spare.is_empty() or _is_better(way, spare)):
			spare = way
	return {} if spare.is_empty() else {"spare": Ip.to_text(int(spare["via"]))}


## The two routers that sent something back and forth until it was dropped, or [] when no route had a part in it.
static func went_round(sim: NetworkSim, hops: Array) -> Array[String]:
	var out: Array[String] = []
	var two: Array[NetworkSim.SimDevice] = []
	if not hops.any(func(hop: Dictionary) -> bool: return str(hop["key"]) == "forward_route"):
		return out
	for place: int in range(hops.size() - 1, -1, -1):
		var device: NetworkSim.SimDevice = sim.dev(str((hops[place] as Dictionary)["device"]))
		if device.kind == "nat_router" and not str((hops[place] as Dictionary)["key"]) in PASSED and not two.has(device) and two.size() < 2:
			two.append(device)
	if two.size() == 2:
		out.append(_said(sim, two[1], two[0].site))
		out.append(_said(sim, two[0], two[1].site))
	return out
