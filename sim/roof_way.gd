class_name RoofWay
extends RefCounted
## What goes over the air between our office and the garage: the numbers for it, how far something from the office gets towards the server in the
## garage, and the copy that is sent there every night. Everything here is asked of the network itself, so any way to do it counts.

const COPY_FROM := OutWork.OFFICE_PC
const GARAGE_ROUTER := "router5"
const NIGHT_DONE := "done"
const NIGHT_PART := "part"
const NIGHT_NONE := "none"


# ---------------------------------------------------------------------------
# The numbers

## The server's address in the garage, or -1.
static func server_ip(sim: NetworkSim) -> int:
	return sim.port_address(NetworkSim.SERVER + "/" + sim.own_port(sim.dev(NetworkSim.SERVER))) if sim.is_present(NetworkSim.SERVER) else -1


## The garage router's network that the server is on, or null.
static func server_net(sim: NetworkSim) -> RouterNet:
	return _net_with(sim.dev(GARAGE_ROUTER), server_ip(sim))


## The network the computer in our office is on. While it has no address it is the router's first.
static func office_net(sim: NetworkSim) -> RouterNet:
	var router: NetworkSim.SimDevice = sim.dev(OutWork.OFFICE_ROUTER)
	var found: RouterNet = _net_with(router, sim.port_address(COPY_FROM + "/eth0"))
	return found if found != null else router.nets[0]


## The server cannot start anything towards our office: the garage's router keeps its network from the antenna's. Answers go back all the same.
static func is_server_shut_in(sim: NetworkSim) -> bool:
	var ours: RouterNet = server_net(sim)
	var theirs: RouterNet = their_net(sim)
	return ours != null and theirs != null and ours != theirs and not ours.reach.has(theirs.id) and not ours.only.has(theirs.id)


static func _net_with(router: NetworkSim.SimDevice, address: int) -> RouterNet:
	for net: RouterNet in router.nets:
		if address >= 0 and net.holds(address):
			return net
	return null


## The garage's network that has the same numbers as the one in our office, or null. A router can't tell two such apart.
static func twin(sim: NetworkSim) -> RouterNet:
	var ours: RouterNet = office_net(sim)
	for net: RouterNet in sim.dev(GARAGE_ROUTER).nets:
		if ours.ip >= 0 and net.ip >= 0 and Ip.overlaps(ours.ip, ours.mask, net.ip, net.mask):
			return net
	return null


static func _mask() -> int:
	return Ip.parse(str(Roofs.value("air")["mask"]))


## 192.168.`third`.`last`, when neither router is on that network yet, or -1.
static func _free(sim: NetworkSim, third: int, last: int) -> int:
	var address: int = Ip.parse("192.168.%d.%d" % [third, last])
	for id: String in [GARAGE_ROUTER, OutWork.OFFICE_ROUTER]:
		for net: RouterNet in sim.dev(id).nets:
			if net.ip >= 0 and Ip.overlaps(address, _mask(), net.ip, net.mask):
				return -1
	return address


static func _first_free(sim: NetworkSim, thirds: Array, last: int) -> int:
	for third: Variant in thirds:
		if _free(sim, int(third), last) >= 0:
			return _free(sim, int(third), last)
	return -1


## The port at the other end of the cable in this one, or "".
static func _other_end(sim: NetworkSim, port_id: String) -> String:
	if not sim.port_in_use(port_id):
		return ""
	var cable: Dictionary = sim._cables[sim._port(port_id).cable_id]
	return str(cable["b"]) if str(cable["a"]) == port_id else str(cable["a"])


## The garage router's network that its antenna is on, or null.
static func their_net(sim: NetworkSim) -> RouterNet:
	var end: String = _other_end(sim, Roofs.THEIRS + "/" + AirLink.LAN)
	if end == "" or sim.device_of(end) != GARAGE_ROUTER:
		return null
	for net: RouterNet in sim.dev(GARAGE_ROUTER).nets:
		if net.ip >= 0 and sim.net_ports(sim.dev(GARAGE_ROUTER), net).has(sim.port_name_of(end)):
			return net
	return null


## The two routers that hear each other on a network of the same numbers: {"ours", "theirs"} as RouterNet, or {}. How that was done does not matter.
static func joined(sim: NetworkSim) -> Dictionary:
	var router: NetworkSim.SimDevice = sim.dev(OutWork.OFFICE_ROUTER)
	for ours: RouterNet in router.nets:
		if ours.ip < 0 or not Wires.segment(sim, router, "", ours).any(func(near: Dictionary) -> bool: return str(near["device"]) == GARAGE_ROUTER):
			continue
		for theirs: RouterNet in sim.dev(GARAGE_ROUTER).nets:
			if theirs.ip >= 0 and theirs.ip != ours.ip and Ip.same_network(ours.ip, theirs.ip, ours.mask) and Ip.same_network(ours.ip, theirs.ip, theirs.mask):
				return {"ours": ours, "theirs": theirs}
	return {}


# ---------------------------------------------------------------------------
# Jocke's end

## The antenna on the garage. Its cable goes into a port of the router that nothing else uses, as a network of its own. Who may start something
## towards our office from there is whoever may already get at the computers in the garage: the customers' machines may not. Without a free port
## the cable hangs loose, and he says so.
static func hang_theirs(sim: NetworkSim) -> void:
	var dish: NetworkSim.SimDevice = sim.dev(Roofs.THEIRS)
	var router: NetworkSim.SimDevice = sim.dev(GARAGE_ROUTER)
	dish.present = true
	var port: String = _free_port(sim, router)
	var ip: int = _first_free(sim, Roofs.value("air")["nets"], int(Roofs.value("air")["garage"]))
	if port == "" or ip < 0 or router.nets.size() >= router.net_limit:
		sim._settle()
		return
	sim._join(GARAGE_ROUTER + "/" + port, Roofs.THEIRS + "/" + AirLink.LAN)
	var id: int = sim.set_net(GARAGE_ROUTER, 0, {"name": str(Roofs.words()["net_name"]), "port": port, "tag": 0, "ip": Ip.to_text(ip), "mask": Ip.to_text(_mask()),
			"dhcp": {"on": false, "first": "", "last": ""}})
	var own: RouterNet = _net_with(router, sim.port_address(NetworkSim.SENDER + "/eth0"))
	for net: RouterNet in router.nets:
		if own != null and net != own and net.id != id and not net.reach.has(own.id):
			net.reach.erase(id)
	sim._settle()


## The last LAN port without a cable that no network has been given.
static func _free_port(sim: NetworkSim, router: NetworkSim.SimDevice) -> String:
	for number: int in range(router.port_order.size() - 1, -1, -1):
		var port: String = str(router.port_order[number])
		if port != NetworkSim.WAN and not sim.port_in_use(router.id + "/" + port) and not router.nets.any(func(net: RouterNet) -> bool: return net.port == port):
			return port
	return ""


# ---------------------------------------------------------------------------
# How far it gets

## Something small from the computer in our office to the server in the garage, and back. Nobody has sent it, so nothing is noted about it.
## {"code", "device": where it stopped, "no_route": the router that lacks a way, or "", "internet", "arrived"}.
static func way(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"code": "NO_IP", "device": NetworkSim.SERVER, "no_route": "", "internet": false, "arrived": false}
	var target: int = server_ip(sim)
	if target < 0 or not sim.is_present(COPY_FROM):
		return out
	var text: String = Ip.to_text(target)
	var result: Dictionary = sim._blank_result(COPY_FROM, text)
	var sent: Dictionary = sim._exchange(result, sim._start_values(COPY_FROM, text), COPY_FROM, target, "ping", "reply")
	return {"code": str(sent["code"]), "device": str(sent["fail_device"]), "no_route": str(result.get("no_route", "")), "internet": bool(result["internet"]),
			"arrived": not (result["back"] as Array).is_empty()}


## Our office reaches the server in the garage, both ways, and the internet has no part in it.
static func is_there(sim: NetworkSim) -> bool:
	var found: Dictionary = way(sim)
	return str(found["code"]) == "OK" and not bool(found["internet"])


## What the player has seen with a ping of their own from the office towards the garage: that it stopped on the way, or that it came there and no
## answer came back.
static func note_ping(sim: NetworkSim, result: Dictionary) -> void:
	var its: Roofs = sim.firm.roofs
	if not its.is_up_there() or str(result["code"]) == "OK" or sim.site_of(str(result["from"])) != OutWork.OFFICE:
		return
	var target: int = Ip.parse(str(result["resolved"]) if str(result["resolved"]) != "" else str(result["target"]))
	if target != server_ip(sim) and _net_with(sim.dev(GARAGE_ROUTER), target) == null:
		return
	var what: String = Roofs.SEEN_BACK if not (result["back"] as Array).is_empty() else Roofs.SEEN_STOP
	if joined(sim).is_empty():
		return  # without the cable in the office it says nothing about routes
	if not its.seen.has(what):
		its.seen.append(what)


## Everything GuideRoofs and the game ask about, with addresses as text.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var link: Dictionary = joined(sim)
	var theirs: RouterNet = link.get("theirs", their_net(sim)) as RouterNet
	var garage: RouterNet = server_net(sim)
	var ours: RouterNet = office_net(sim)
	var same: RouterNet = twin(sim)
	var new_net: int = _first_free(sim, Roofs.value("office_nets"), 1)
	var air_mask: int = theirs.mask if theirs != null else _mask()
	var ours_ip: int = -1
	if not link.is_empty():
		ours_ip = (link["ours"] as RouterNet).ip
	elif theirs != null:
		# The first address there that is not theirs.
		ours_ip = Ip.network_of(theirs.ip, theirs.mask) + int(Roofs.value("air")["office"])
		if ours_ip == theirs.ip:
			ours_ip += 1
	var out: Dictionary = {
		"joined": not link.is_empty(), "their_ip": Ip.to_text(theirs.ip) if theirs != null else "", "our_ip": Ip.to_text(ours_ip) if ours_ip >= 0 else "", "air_mask": Ip.to_text(air_mask),
		"free_net": Ip.to_text(_first_free(sim, Roofs.value("air")["nets"], int(Roofs.value("air")["garage"]))),
		"server_ip": Ip.to_text(server_ip(sim)) if server_ip(sim) >= 0 else "",
		"garage_net": Ip.to_text(Ip.network_of(garage.ip, garage.mask)) if garage != null else "", "garage_mask": Ip.to_text(garage.mask) if garage != null else "",
		"office_net": Ip.to_text(Ip.network_of(ours.ip, ours.mask)) if ours.ip >= 0 else "", "office_mask": Ip.to_text(ours.mask) if ours.ip >= 0 else "",
		"same": same != null, "new_ip": Ip.to_text(new_net) if new_net >= 0 else "", "way": way(sim), "copy": _copy_now(sim),
		# What GuideRoofs chooses between: the new router stands there, the server has a number that belongs to our office too, the computer here is on a network
		# of the router's, and which of the two routers knows the way to the other house.
		"router_ready": sim.dev(OutWork.OFFICE_ROUTER).net_limit > 1, "server_same": same != null and same == garage,
		"pc_fits": _net_with(sim.dev(OutWork.OFFICE_ROUTER), sim.port_address(COPY_FROM + "/eth0")) != null,
		"knows_way": server_ip(sim) >= 0 and _knows(sim, OutWork.OFFICE_ROUTER, server_ip(sim)), "knows_back": ours.ip >= 0 and _knows(sim, GARAGE_ROUTER, ours.ip),
		"lends": _to_lend(ours),
	}
	return out


## Whether this router would send something for that address anywhere but out on the internet.
static func _knows(sim: NetworkSim, router: String, address: int) -> bool:
	return str(Routes.pick(sim, sim.dev(router), address)["side"]) == "lan"


## Addresses our office's router can hand out on this network: the ones it did before, moved along to the new numbers, or 100 to 150.
static func _to_lend(net: RouterNet) -> Dictionary:
	if net.ip < 0:
		return {"first": "", "last": ""}
	var whole: int = Ip.network_of(net.ip, net.mask)
	var first: int = whole + (net.dhcp_first - Ip.network_of(net.dhcp_first, net.mask) if net.dhcp_first >= 0 else 100)
	var last: int = whole + (net.dhcp_last - Ip.network_of(net.dhcp_last, net.mask) if net.dhcp_last >= 0 else 150)
	return {"first": Ip.to_text(first), "last": Ip.to_text(last)}


# ---------------------------------------------------------------------------
# The copy every night

## True for the shared folder on our server. Jocke makes it on the Saturday.
static func listens(sim: NetworkSim, device: NetworkSim.SimDevice, proto: String, port: int) -> bool:
	return device.id == NetworkSim.SERVER and proto == "tcp" and port == int(Roofs.value("copy")["port"]) and sim.firm.roofs.is_up_there()


## Whether the copy would get there now: {"ok", "code", "plain", "check"}.
static func _copy_now(sim: NetworkSim) -> Dictionary:
	if server_ip(sim) < 0:
		return {"ok": false, "code": "NO_IP", "plain": "", "check": ""}
	var result: Dictionary = sim.connect_port(COPY_FROM, server_ip(sim), int(Roofs.value("copy")["port"]))
	return {"ok": str(result["code"]) == "OK" and not bool(result["internet"]), "code": str(result["code"]), "plain": str(result["plain"]), "check": str(result["check"])}


## How long a copy takes when the other end is heard this well.
static func minutes_at(strength: int) -> int:
	var steps: Array = Roofs.value("copy")["minutes"]
	for at: int in range(1, steps.size()):
		if strength <= int(steps[at][0]):
			return roundi(remap(maxi(strength, int(steps[0][0])), int(steps[at - 1][0]), int(steps[at][0]), int(steps[at - 1][1]), int(steps[at][1])))
	return int(steps[-1][1])


## The copy of the night that has just been. It is made every night from the first one after the garage was reached. What is not over in the
## morning is stopped, and the next night it begins again.
static func night(sim: NetworkSim) -> Array[Dictionary]:
	var its: Roofs = sim.firm.roofs
	var out: Array[Dictionary] = []
	if its.state != Roofs.OVER:
		return out
	var facts: Dictionary = Roofs.value("copy")
	var one: Dictionary = {"day": sim.firm.day, "state": NIGHT_NONE, "minutes": 0, "share": 0}
	if bool(_copy_now(sim)["ok"]):
		var needed: int = minutes_at(its.strength()) if _goes_by_air(sim) else int((facts["minutes"] as Array)[0][1])
		var there_is: int = GameDate.minutes_of(str(facts["until"])) - GameDate.minutes_of(str(facts["at"]))
		@warning_ignore("integer_division")
		one.merge({"state": NIGHT_DONE if needed <= there_is else NIGHT_PART, "minutes": mini(needed, there_is), "share": mini(100, 100 * there_is / needed)}, true)
	if one["state"] != NIGHT_NONE and not its.nights.any(func(before: Dictionary) -> bool: return str(before["state"]) == str(one["state"])):
		out.append({"type": "roofs_copied" if one["state"] == NIGHT_DONE else "roofs_slow", "day": sim.firm.day, "took": took(int(one["minutes"]))})
	its.nights.append(one)
	its.nights = its.nights.slice(-int(facts["keeps"]))
	return out


## How long a copy took, the way people write it: "22 minutes", "3 h 40 min".
static func took(minutes: int) -> String:
	var words: Dictionary = Roofs.words()["copies"]
	@warning_ignore("integer_division")
	return str(words["minutes"]).format({"n": minutes}) if minutes < 60 else str(words["hours"]).format({"h": minutes / 60, "m": "%02d" % (minutes % 60)})


static func _goes_by_air(sim: NetworkSim) -> bool:
	return AirLink.is_up(sim, Roofs.OURS)
