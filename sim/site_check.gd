class_name SiteCheck
extends RefCounted
## Whether a customer's network does what it is there for, worked out from what really gets through and
## from nothing else. How it was done does not matter, and which addresses it was done with
## does not either. What each place needs is in data/sites.json.
##
## The first job is done when everything the place itself needs works: "mended". The second when
## the guest is on the internet as well and nothing the guest sends arrives at any of the place's own
## things: "apart". A thing that gets it and cannot answer has still got it.
##
## A link that comes and goes is no link when something has to work, and is one when nothing may get through.
##
## It changes nothing.


## {"needs": [{"id", "ok", "code", "text", and "nat_off" with a router's id when its translation is why no answer comes}],
##  "reaches": [{"to", "way": "switch", "router" or "", "arrives", "answers", "code", "text",
##       "through": the device where they meet, or that passed it on}]: what the guest gets at,
##  "mended": bool, "apart": bool,
##  "stopped": {"id", "code", "text"}: the first thing that is not as it should be, a need's id or
##       the id of what the guest gets at, or {}}
static func judge(sim: NetworkSim, site: String) -> Dictionary:
	var out: Dictionary = {"needs": [], "reaches": [], "mended": true, "apart": true, "stopped": {}}
	var facts: Dictionary = sim.site_info(site)
	var guest: String = str(facts["guest"])
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.WORST
	for need: Dictionary in facts["needs"] as Array:
		var result: Dictionary = trace(sim, site, str(need["id"]))
		var works: bool = str(result["code"]) == "OK"
		(out["needs"] as Array).append({"id": need["id"], "ok": works, "code": result["code"], "text": result["plain"]})
		if not works and result.has("nat_off"):
			(out["needs"] as Array)[-1]["nat_off"] = result["nat_off"]
		if not works:
			out["apart"] = false
			if str(need["from"]) != guest:
				out["mended"] = false
			_note(out, str(need["id"]), result["code"], result["plain"])
	sim._links = CableLength.View.BEST
	for device_id: Variant in facts["own"] as Array:
		var reach: Dictionary = _reach(sim, sim.dev(guest), sim.dev(str(device_id)))
		(out["reaches"] as Array).append(reach)
		if bool(reach["arrives"]):
			out["apart"] = false
			_note(out, str(device_id), reach["code"], reach["text"])
	sim._links = before
	return out


static func _note(out: Dictionary, id: String, code: Variant, text: Variant) -> void:
	if (out["stopped"] as Dictionary).is_empty():
		out["stopped"] = {"id": id, "code": code, "text": text}


## Try one of the things in "needs", and say what happened with the whole way there and back, as for a
## connection. With an address nobody has yet there is no way to show. What stands behind a router is also
## tried from the outside of it, through each opening somebody has made there: any way in is a way in.
static func trace(sim: NetworkSim, site: String, need_id: String) -> Dictionary:
	for need: Dictionary in sim.site_info(site)["needs"] as Array:
		if str(need["id"]) != need_id:
			continue
		var from: String = str(need["from"])
		if need.has("address"):
			return sim.connect_port(from, Ip.parse(str(need["address"])), int(need["port"]))
		if need_id == XrayAlone.NEED and sim.firm.care.pictures != "":
			# The program asks the address somebody has typed in, and no other.
			return XrayAlone.trace_pictures(sim)
		var to: NetworkSim.SimDevice = sim.dev(str(need["to"]))
		var address: int = _address(to)
		if address < 0:
			var blank: Dictionary = TraceWords._blank_connect(sim, from, "", int(need["port"]), "tcp")
			return sim._finish(blank, "NO_IP", to.id, "", {"device": to.name, "from": sim.device_name(from)}, "there", false)
		var straight: Dictionary = sim.connect_port(from, address, int(need["port"]))
		return straight if str(straight["code"]) == "OK" else _through_opening(sim, from, to, int(need["port"]), straight)
	return {}


## The way in through a rule in one of the place's routers. When none works: the one that was meant for it, so
## that Why shows where it stops, or `straight` when there is none.
static func _through_opening(sim: NetworkSim, from: String, to: NetworkSim.SimDevice, port: int, straight: Dictionary) -> Dictionary:
	var out: Dictionary = straight
	for device_id: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(device_id)
		if router.kind != "nat_router" or router.site != to.site or not sim.is_present(device_id):
			continue
		for rule: Dictionary in router.rules:
			var outside: int = sim.port_address(device_id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else router.extra_ip
			if str(rule["action"]) != FirewallRule.ALLOW or outside < 0:
				continue
			var tried: Dictionary = sim.connect_port(from, outside, int(rule["port"]) if int(rule["port"]) > 0 else port)
			var way: Array = tried["forward"]
			if str(tried["code"]) == "OK" and not way.is_empty() and str(way[-1]["device"]) == to.id:
				return tried
			if Ip.parse(str(rule["to_ip"])) == _address(to):
				out = tried
	return out


static func _address(device: NetworkSim.SimDevice) -> int:
	return (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip


## Whether anything the guest sends arrives at this one. Only the way there is asked for first.
static func _reach(sim: NetworkSim, guest: NetworkSim.SimDevice, to: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = {"to": to.id, "way": "", "arrives": false, "answers": false, "through": ""}
	var values: Dictionary = {"guest": guest.name, "to": to.name, "router": ""}
	var code: String = "KEPT_AWAY"
	var walked: Dictionary = _send(sim, guest, _address(to), {})
	if str(walked.get("end_device", "")) == to.id:
		values["router"] = sim.device_name(_passed_on_by(sim, walked["hops"] as Array))
		out["through"] = _passed_on_by(sim, walked["hops"] as Array) if int(walked["routers"]) > 0 else Wires.meeting(sim, guest.id, to.id)
		out["way"] = "router" if int(walked["routers"]) > 0 else "switch"
		out["answers"] = _answers(sim, guest, to)
		if str(out["way"]) == "switch":
			code = "SAME_NETWORK_AS_GUEST"
		elif not bool(out["answers"]):
			code = "ARRIVES_WITHOUT_ANSWER"
			values["why"] = DeviceNames.fill(str(sim._site_texts["no_gateway" if to.gateway < 0 else "answer_lost"]), values)
		else:
			code = "SENT_ON_TO_ITS_OUTSIDE" if (walked["hops"] as Array).any(func(hop: Dictionary) -> bool: return str(hop["key"]) == "nat_out") else "SENT_ON_BY_ROUTER"
		var ports: Array = ReachPorts.let_through(sim, guest.id, _address(to))
		if not ports.is_empty():
			code = "LET_IN_ON_PORTS"
			values["ports"] = ReachPorts.ports_text(sim, ports)
			out["answers"] = ports.any(func(one: Dictionary) -> bool: return str(sim.connect_port(guest.id, _address(to), int(one["port"]), str(one["proto"]))["code"]) in ["OK", "PORT_CLOSED"])
	elif Wires.segment(sim, guest, guest.port_order[0]).any(func(entry: Dictionary) -> bool:
			return str(entry["device"]) == to.id and CableLength.first_fault(sim, entry, sim._links).is_empty()):
		# Other numbers, and the same cables. Whoever sits there only has to type in one of the others.
		out["way"] = "switch"
		out["through"] = Wires.meeting(sim, guest.id, to.id)
		code = "SAME_CABLES_AS_GUEST"
	else:
		var door: Dictionary = _open_door(sim, guest, to)
		if not door.is_empty():
			out["way"] = "router"
			out["answers"] = door["answers"]
			values["router"] = door["router"]
			out["through"] = door["device"]
			values["rule"] = door["rule"]
			code = "LET_IN_BY_RULE"
	out["arrives"] = code != "KEPT_AWAY"
	out["code"] = code
	out["text"] = DeviceNames.fill(str(sim._site_texts[code]), values)
	return out


## The way there alone. {} for a guest that cannot send anything.
static func _send(sim: NetworkSim, guest: NetworkSim.SimDevice, address: int, connection: Dictionary) -> Dictionary:
	if _address(guest) < 0 or address < 0:
		return {}
	var started: Array[String] = []
	var walked: Dictionary = sim._walk(guest.id, _address(guest), address, "connection", false, [], started, connection)
	return walked if str(walked["code"]) == "OK" else {}


static func _answers(sim: NetworkSim, guest: NetworkSim.SimDevice, to: NetworkSim.SimDevice) -> bool:
	var result: Dictionary = sim._blank_result(guest.id, "")
	return str(sim._exchange(result, sim._start_values(guest.id, ""), guest.id, _address(to), "ping", "reply")["code"]) == "OK"


## The last router on the way, as its id.
static func _passed_on_by(sim: NetworkSim, hops: Array) -> String:
	var last: String = ""
	for hop: Dictionary in hops:
		if sim.device_kind(str(hop["device"])) == "nat_router" and not str(hop["key"]).begins_with("bridge"):
			last = str(hop["device"])
	return last


## A rule in one of the routers that lets the guest in to this one from the router's internet side:
## {"router", "rule", "answers"}, or {}.
static func _open_door(sim: NetworkSim, guest: NetworkSim.SimDevice, to: NetworkSim.SimDevice) -> Dictionary:
	for device_id: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(device_id)
		if router.kind != "nat_router" or router.site != to.site or not sim.is_present(device_id):
			continue
		for rule: Dictionary in router.rules:
			if str(rule["action"]) != FirewallRule.ALLOW or Ip.parse(str(rule["to_ip"])) != _address(to):
				continue
			var port: int = int(rule["port"]) if int(rule["port"]) > 0 else (int(to.listens[0]["port"]) if not to.listens.is_empty() else 1)
			var proto: String = str(rule["proto"]) if str(rule["proto"]) != NetworkSim.ANY else "tcp"
			var outside: int = sim.port_address(device_id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else router.extra_ip
			var walked: Dictionary = _send(sim, guest, outside, {"proto": proto, "port": port, "at_port": port, "forwarded": []})
			if str(walked.get("end_device", "")) == to.id:
				return {"router": router.name, "device": device_id, "rule": TraceWords._rule_text(sim, router, rule),
						"answers": str(sim.connect_port(guest.id, outside, port, proto)["code"]) in ["OK", "PORT_CLOSED"]}
	return {}
