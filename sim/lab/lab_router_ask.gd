class_name LabRouterAsk
extends RefCounted
## What a router on a sheet finds when it sends a ping itself, or looks for the way with one question after the other that is allowed one router more
## each time. The question has the address of the side it goes out through.

const QUESTION := "ping"
const ANSWER := "reply"
const HIGH_PORT := 33434                 ## where the first question of a trace goes
const PASSES: PackedStringArray = ["nat_router", "isp", "nethost"]


## {"kind", "target", "from": its own address, or "", "end", "why", "at"} and for a trace "hops": the address of each router on the way that is heard, and "" for
## one that is not. "end" is "ok", "lost" when nothing is heard, "told" when the router "at" says that it can't get further, "barred" when it says that it may not, "round" when it goes round
## between routers, or "unknown" when the sheet does not know, and then "why" says the reason.
static func of(sim: LabSim, id: String, kind: String, target: int) -> Dictionary:
	sim.hold_rings(true)
	var out: Dictionary = _ask(sim, id, kind, target)
	sim.hold_rings(false)
	return out


static func _ask(sim: LabSim, id: String, kind: String, target: int) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(id)
	var out: Dictionary = {"kind": kind, "target": Ip.to_text(target), "from": "", "end": "lost", "why": "", "at": "", "hops": []}
	if _is_own(sim, device, target):
		out.merge({"from": Ip.to_text(target), "end": "ok", "hops": [Ip.to_text(target)]}, true)
		return out
	var way: Dictionary = Walk._nat_route(sim, device, target)
	if str(way["side"]) == "":
		return out
	var from: int = (way["net"] as RouterNet).ip if str(way["side"]) == "lan" else (device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip
	out["from"] = Ip.to_text(from)
	var translations: Array[Dictionary] = []
	var started: Array[String] = []
	var connection: Dictionary = {"proto": "udp", "port": HIGH_PORT, "at_port": HIGH_PORT, "forwarded": []} if kind == "trace" else {}
	var there: Dictionary = Walk._walk(sim, id, from, target, QUESTION, false, translations, started, connection)
	var hops: Array = there["hops"]
	if kind == "trace":
		out["hops"] = _heard(sim, id, from, hops, translations, started)
	if _is_unknown(str(there["code"]), hops):
		out.merge({"end": "unknown", "why": str(hops[-1]["what"]) if not hops.is_empty() else ""}, true)
		return out
	if str(there["code"]) == "OK":
		# At the end of a trace somebody says that nothing listens on that port.
		sim.fault_word = LabAcl.UNREACHABLE if kind == "trace" else ""
		var back: Dictionary = Walk._walk(sim, str(there["end_device"]), target, int(there["source"]), ANSWER, true, translations, started, connection)
		sim.fault_word = ""
		if _is_unknown(str(back["code"]), back["hops"]):
			out.merge({"end": "unknown", "why": str(back["hops"][-1]["what"])}, true)
		elif str(back["code"]) == "OK" and str(back["end_device"]) == id:
			out["end"] = "ok"
			if kind == "trace":
				(out["hops"] as Array).append(Ip.to_text(target))
		elif kind == "trace":
			(out["hops"] as Array).append("")
		return out
	var last: Dictionary = hops[-1]
	if str(last["key"]) == "too_many_hops":
		out["end"] = "round"
		return out
	if str(last["key"]) in ["NO_ROUTE", "NO_LINK", "HOST_UNREACHABLE", "GATEWAY_UNREACHABLE", LabAcl.CODE] and str(last["device"]) != id and sim.device_kind(str(last["device"])) == "nat_router":
		var heard: String = _answer_of(sim, id, from, hops, hops.size() - 1, translations, started)
		if heard != "":
			out.merge({"end": "barred" if str(last["key"]) == LabAcl.CODE else "told", "at": heard}, true)
			if kind == "trace" and str(last["key"]) == LabAcl.CODE and str(last["barred"]["side"]) == "out":
				# It let the question before this one run out by itself, as any other router does. Only the next one comes to the list.
				(out["hops"] as Array).append(heard)
	return out


static func _is_own(sim: LabSim, device: NetworkSim.SimDevice, address: int) -> bool:
	for net: RouterNet in device.nets:
		if net.ip == address:
			return Routes._has_light(sim, device, net)
	return (device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip == address


static func _is_unknown(code: String, hops: Array) -> bool:
	return LabAnswer.UNKNOWN.has(code) or (not hops.is_empty() and LabAnswer.UNKNOWN.has(str(hops[-1]["key"])))


## The address of each router that something for the target has come to, or "" where its answer does not get back.
static func _heard(sim: LabSim, id: String, from: int, hops: Array, translations: Array[Dictionary], started: Array[String]) -> Array:
	var out: Array = []
	var before: String = id
	for at: int in hops.size():
		var hop: Dictionary = hops[at]
		var here: String = hop["device"]
		if here == before or str(hop["key"]) in Routes.PASSED or not PASSES.has(sim.device_kind(here)) or str(hop["key"]).begins_with("arrive"):
			continue
		if LabAnswer.UNREAD.has(str(hop["key"])) or LabAnswer.UNKNOWN.has(str(hop["key"])) or str(hop["key"]) == "too_many_hops":
			break
		before = here
		out.append(_answer_of(sim, id, from, hops, at, translations, started))
	return out


## What the router at this place on the way answers from, or "" when that never comes back.
static func _answer_of(sim: LabSim, id: String, from: int, hops: Array, at: int, translations: Array[Dictionary], started: Array[String]) -> String:
	var asker: int = from
	var before: String = id
	for hop: Dictionary in hops.slice(0, at):
		if str(hop["key"]) == "nat_out":
			asker = sim.port_address(str(hop["device"]) + "/" + NetworkSim.WAN)
		if PASSES.has(sim.device_kind(str(hop["device"]))) and not str(hop["key"]) in Routes.PASSED:
			before = hop["device"]
	var here: NetworkSim.SimDevice = sim._dev(str(hops[at]["device"]))
	var own: int = _came_in(sim, here, str(hops[at]["in"]), sim._dev(before))
	if own < 0:
		return ""
	sim.fault_word = LabAcl.UNREACHABLE if at == hops.size() - 1 and not bool(hops[at]["ok"]) else LabAcl.TIME_EXCEEDED
	var back: Dictionary = Walk._walk(sim, here.id, own, asker, ANSWER, true, translations.duplicate(true), started.duplicate())
	sim.fault_word = ""
	return Ip.to_text(own) if str(back["code"]) == "OK" and str(back["end_device"]) == id else ""


## The address of the side it came in on: the one on the same network as the router before.
static func _came_in(sim: LabSim, here: NetworkSim.SimDevice, port_name: String, before: NetworkSim.SimDevice) -> int:
	if here.kind != "nat_router":
		return (here.ports[port_name] as NetworkSim.SimPort).ip if here.ports.has(port_name) else -1
	var wan: NetworkSim.SimPort = here.ports[NetworkSim.WAN]
	if port_name == NetworkSim.WAN and wan.ip >= 0:
		return wan.ip
	for net: RouterNet in here.nets:
		if net.ip >= 0 and sim.net_ports(here, net).has(port_name) and before.nets.any(func(other: RouterNet) -> bool: return other.ip >= 0 and net.holds(other.ip)):
			return net.ip
	for net: RouterNet in here.nets:
		if net.ip >= 0 and sim.net_ports(here, net).has(port_name):
			return net.ip
	return -1
