class_name Walk
extends RefCounted
## The way of one packet, from router to router, and the way of its answer.
##
## _exchange() sends something and walks the answer back. _walk() is one of the two ways. Who
## is on the piece of network between two routers is asked of Wires. Nothing here changes anything
## in the network.

## Send it off the way `sent_key` says, toward a device without power.
static func _go_into_the_dark(sim: NetworkSim, out: Dictionary, dark: Dictionary, device: NetworkSim.SimDevice, in_port: String, out_name: String, lan_side: bool,
		sent_key: String, hops: Array[Dictionary], cables: Array[int]) -> Dictionary:
	var values: Dictionary = out["values"] as Dictionary
	out["variant"] = ""
	if lan_side:
		out_name = str(dark["entry"]["start"])
		values["port"] = sim.port_label(device, out_name)
	hops.append(TraceWords._hop(device, in_port, out_name, DeviceNames.fill(str(sim._hop_texts.get(sent_key, "")), values), true, sent_key))
	return _stop_in_the_dark(sim, out, dark, hops, cables)


## Write down how far something got before it came to a device without power, and end the walk there.
static func _stop_in_the_dark(sim: NetworkSim, out: Dictionary, dark: Dictionary, hops: Array[Dictionary], cables: Array[int]) -> Dictionary:
	var values: Dictionary = out["values"] as Dictionary
	var way: Dictionary = dark["entry"] as Dictionary
	var passed: Array = way["passed"] as Array
	var at: int = int(dark["at"])
	var pulled: int = _hops_before(sim, passed, at, hops)
	var in_name: String = str(passed[at]["in"]) if at < passed.size() else str(way["port"])
	for cable_id: Variant in (way["cables"] as Array).slice(0, pulled) if at < passed.size() else (way["cables"] as Array):
		cables.append(int(cable_id))
	var stopper: NetworkSim.SimDevice = sim._dev(sim.host_of(str(dark["device"])) if sim.hosting.machine(str(dark["device"])) != null else str(dark["device"]))
	values["device"] = stopper.name
	out["variant"] = sim.no_power_key(stopper.id).trim_prefix("_")
	hops.append(TraceWords._hop(stopper, in_name, "", TraceWords._code_text(sim, "NO_POWER", "hop", values, str(out["variant"])), false, "NO_POWER"))
	return _stop(out, "NO_POWER", stopper.id, "")


## Add a hop for each of the first `at` things on a way. Returns how many cables it takes to
## come to the next one.
static func _hops_before(sim: NetworkSim, passed: Array, at: int, hops: Array[Dictionary]) -> int:
	var pulled: int = 0
	for place: int in passed.size():
		var step: Dictionary = passed[place] as Dictionary
		if place <= at and not str(step["in"]).is_empty():
			pulled += 1
		if place < at:
			var between: NetworkSim.SimDevice = sim._dev(str(step["device"]))
			var passed_values: Dictionary = {"in": step["in"], "out": step["out"], "isp": sim.firm.isp_name()}
			if str(step["kind"]) == "bridge":
				passed_values["in"] = sim.port_label(between, str(step["in"]))
				passed_values["out"] = sim.port_label(between, str(step["out"]))
			hops.append(TraceWords._hop(between, str(step["in"]), str(step["out"]), TraceWords._passed_text(sim, between, step, passed_values), true, str(step["kind"])))
	return pulled


## True when a program on this device answers on the port.
static func _listens(sim: NetworkSim, device: NetworkSim.SimDevice, proto: String, port: int) -> bool:
	if sim.answers_more(device, proto, port):
		return true
	if device.kind == "vm" and Errands.listens(sim, device.customer, proto, port):
		return true
	if sim.firm.care.is_on() and Care.listens(sim, device, proto, port):
		return true
	if ShopDay.listens(sim, device, proto, port):
		return true
	if sim.firm.roofs.is_on() and RoofWay.listens(sim, device, proto, port):
		return true
	match device.kind:
		"vm":
			if proto == "tcp" and (port == sim.hosting.service_port("ssh") or (device.web and port == sim.hosting.service_port("web"))):
				return true
			# What the others need is on their machine from the start.
			return not device.customer in ["", Customers.MICKE] and sim.firm.customers.has(device.customer) and sim.firm.customers.doors(device.customer, true).any(
					func(door: Dictionary) -> bool: return str(door["proto"]) == proto and int(door["inside"]) == port)
		"server":
			return proto == "tcp" and port == sim.hosting.service_port("page")
	for raw: Variant in device.listens:
		if str((raw as Dictionary)["proto"]) == proto and int((raw as Dictionary)["port"]) == port:
			return true
	return false


## Send one thing from a PC, or from a host on the internet, to an address and walk the
## answer back. Fills the paths in the result and the words in the values. For a connection
## `connection` holds {"proto", "port", "at_port", "forwarded"}: the port it has now, and
## what a router changed when it let it in from outside. Returns {"code", "fail_device", "fail_port",
## "answerer", "routers", "local", "variant"}. When the answer was lost because a router passed a private address
## on with its translation off, the result gets that router's id as "nat_off".
static func _exchange(sim: NetworkSim, result: Dictionary, values: Dictionary, from_device: String, target: int, ask: String, answer: String,
		connection: Dictionary = {}) -> Dictionary:
	var source: NetworkSim.SimDevice = sim._dev(from_device)
	var from_outside: bool = _is_outside(sim, from_device)
	var source_port: NetworkSim.SimPort = source.ports[sim.own_port(source)] as NetworkSim.SimPort
	var source_port_id: String = from_device + "/" + source_port.name
	var out: Dictionary = {
		"code": "OK", "fail_device": "", "fail_port": "", "answerer": "", "routers": 0, "local": false, "variant": "",
	}
	values["what"] = ask

	if not sim.has_power(from_device):
		out["variant"] = sim.no_power_key(from_device).trim_prefix("_")
		result["forward"] = [TraceWords._hop(source, "", "", TraceWords._code_text(sim, "NO_POWER", "hop", values, str(out["variant"])), false, "NO_POWER")]
		return _failed(out, "NO_POWER", from_device, "")

	if source.auto and (source_port.ip < 0 or (target != source_port.ip and sim.is_by_itself(source, target))):
		var asked_code: String = "NO_LEASE" if source_port.cable_id >= 0 else "NO_LINK"
		if _ends_in_the_wall(sim, source_port_id, values):
			asked_code = "NO_LINK"
			out["variant"] = "wall"
		if asked_code == "NO_LEASE":
			out["variant"] = sim.why_no_lease(source, source_port, values)
		result["forward"] = [TraceWords._hop(source, "", source_port.name, TraceWords._code_text(sim, asked_code, "hop", values, str(out["variant"])), false, asked_code)]
		return _failed(out, asked_code, from_device, source_port_id)

	if source_port.ip < 0:
		result["forward"] = [TraceWords._hop(source, "", "", TraceWords._code_text(sim, "NO_IP", "hop", values), false, "NO_IP")]
		return _failed(out, "NO_IP", from_device, "")

	if target == source_port.ip:
		result["forward"] = [TraceWords._hop(source, "", "", str(sim._hop_texts.get("self", "")), true, "self")]
		out["answerer"] = from_device
		out["local"] = true
		if not connection.is_empty() and not _listens(sim, source, str(connection["proto"]), int(connection["at_port"])):
			TraceWords._rewrite(result["forward"][0] as Dictionary, "PORT_CLOSED", TraceWords._code_text(sim, "PORT_CLOSED", "hop", values), false)
			return _failed(out, "PORT_CLOSED", from_device, "")
		return out

	# Someone else on this network with our own address makes every answer unreliable.
	var twins: Array[String] = sim._same_address(source, source_port)
	if not twins.is_empty():
		var dup: Array[String] = [from_device]
		dup.append_array(twins)
		values["address"] = Ip.to_text(source_port.ip)
		values["names"] = TraceWords._name_list(sim, dup)
		result["dup_devices"] = dup
		out["variant"] = _twin_words(sim, dup)
		result["forward"] = [TraceWords._hop(source, "", source_port.name, TraceWords._code_text(sim, "DUPLICATE_IP", "hop", values), false, "DUPLICATE_IP")]
		return _failed(out, "DUPLICATE_IP", from_device, source_port_id)

	var near_only: Dictionary = sim.never_passed_on(source, source_port, target)
	if not near_only.is_empty():
		out["variant"] = near_only["variant"]
		result["forward"] = [TraceWords._hop(source, "", source_port.name, TraceWords._code_text(sim, near_only["code"], "hop", values, near_only["variant"]), false, near_only["code"])]
		return _failed(out, near_only["code"], from_device, source_port_id)

	var translations: Array[Dictionary] = []
	var started: Array[String] = []
	var forward: Dictionary = _walk(sim, from_device, source_port.ip, target, ask, false, translations, started, connection)
	result["forward"] = forward["hops"]
	result["cables_forward"] = forward["cables"]
	result["internet"] = bool(forward["internet"])
	if str(forward["code"]) != "OK":
		values.merge(forward["values"] as Dictionary, true)
		result["dup_devices"] = forward["dup"]
		out["variant"] = str(forward["variant"])
		if _is_outside(sim, str(forward["fail_device"])) and str(forward["code"]) == "HOST_UNREACHABLE" and str(forward["variant"]) != "line_down":
			out["variant"] = "in" if from_outside else "far"
			var told: Dictionary = Routes.why_outside(sim, forward["hops"] as Array, Ip.parse(str(values["dest"]))) if not from_outside else {}
			if not told.is_empty():
				values.merge(told["values"] as Dictionary, true)
				out["variant"] = told["variant"]
				result["no_route"] = told["router"]
		return _failed(out, str(forward["code"]), str(forward["fail_device"]), str(forward["fail_port"]))

	# It arrived. Now the answer has to find its own way home, to the sender address the
	# far end saw on it.
	var answerer: String = str(forward["end_device"])
	out["answerer"] = answerer
	var answer_from: int = target
	if not connection.is_empty():
		var arrival: Dictionary = (forward["hops"] as Array)[(forward["hops"] as Array).size() - 1] as Dictionary
		var at_values: Dictionary = values.duplicate()
		at_values["device"] = sim.device_name(answerer)
		at_values["door"] = TraceWords._door_text(sim, str(connection["proto"]), int(connection["at_port"]))
		if not _listens(sim, sim._dev(answerer), str(connection["proto"]), int(connection["at_port"])):
			if not from_outside and sim.device_kind(answerer) == "nat_router" and sim._answers_to(sim._dev(answerer), NetworkSim.WAN, target):
				# Its rules are only for what comes in from the internet.
				out["variant"] = "own"
			TraceWords._rewrite(arrival, "PORT_CLOSED", TraceWords._code_text(sim, "PORT_CLOSED", "hop", at_values, str(out["variant"])), false)
			values["device"] = at_values["device"]
			values["door"] = at_values["door"]
			return _failed(out, "PORT_CLOSED", answerer, "")
		# Its own firewall is asked last, and only about a connection: a ping is still answered.
		var guard: Dictionary = PcCare.guard_stops(sim._dev(answerer), int(forward["source"]), str(connection["proto"]), int(connection["at_port"]))
		if not guard.is_empty():
			at_values.merge(guard["values"] as Dictionary, true)
			out["variant"] = guard["variant"]
			TraceWords._rewrite(arrival, "BLOCKED_BY_THE_COMPUTER", TraceWords._code_text(sim, "BLOCKED_BY_THE_COMPUTER", "hop", at_values, str(out["variant"])), false)
			values.merge(at_values, true)
			return _failed(out, "BLOCKED_BY_THE_COMPUTER", answerer, "")
		TraceWords._rewrite(arrival, "port_open", DeviceNames.fill(str(sim._hop_texts.get("port_open", "")), at_values), true)
		for changed: Dictionary in connection["forwarded"] as Array:
			answer_from = int(changed["inside"])
	var back: Dictionary = _walk(sim, answerer, answer_from, int(forward["source"]), answer, true, translations, started, connection)
	result["back"] = back["hops"]
	result["cables_back"] = back["cables"]
	var back_code: String = str(back["code"])
	if back_code == "OK" and str(back["end_device"]) != from_device:
		back_code = "WRONG_DEVICE"
	if back_code == "OK" and from_outside and int(back["source"]) != target:
		back_code = "WRONG_SENDER"
	if back_code == "NOT_KNOWN":
		# Nobody can say that the answer is lost either.
		values.merge(back["values"] as Dictionary, true)
		out["variant"] = back["variant"]
		return _failed(out, "NOT_KNOWN", str(back["fail_device"]), "")
	if back_code != "OK":
		var lost: Dictionary = Routes.no_way_back(sim, forward["hops"] as Array, back["hops"] as Array, Ip.parse(str((back["values"] as Dictionary).get("dest", ""))), source_port)
		if not lost.is_empty():
			values.merge(lost["values"] as Dictionary, true)
			values["device"] = sim.device_name(answerer)
			out["variant"] = lost["variant"]
			result["no_route"] = lost["router"]
			return _failed(out, "NO_RETURN_ROUTE", str(lost["router"]), "")
	var no_home: NetworkSim.SimDevice = _has_no_home_on(sim, back["hops"] as Array, translations, source_port.ip) if not back_code in ["OK", LabAcl.CODE] and not from_outside else null
	if back_code == "NO_NAT" and bool(forward["internet"]) and Ip.is_private(int(forward["source"])):
		values["inside"] = Ip.to_text(int(forward["source"]))
		values["router"] = TraceWords._sent_it_out(sim, forward["hops"] as Array)
		_note_nat_off(sim, result, forward["hops"] as Array)
		out["variant"] = sim.why_unchanged(str(result.get("nat_off", "")))
		return _failed(out, "NO_NAT", str(back["fail_device"]), str(back["fail_port"]))
	var unchanged: Dictionary = {}
	if not from_outside and (no_home != null or back_code in ["NO_ROUTE", "NO_NAT"]):
		unchanged = _passed_on_unchanged(sim, forward["hops"] as Array, back["hops"] as Array, translations, source_port.ip)
	if not unchanged.is_empty():
		# Past that router nobody knows the address, so nobody there can send the answer back to it.
		values.merge({"device": sim.device_name(answerer), "router": sim.device_name(str(unchanged["device"])), "inside": Ip.to_text(int(unchanged["inside"]))}, true)
		out["variant"] = "_".join(PackedStringArray(["no_nat", sim.why_unchanged(str(unchanged["device"]))])).trim_suffix("_")
		result["nat_off"] = unchanged["device"]
		return _failed(out, "NO_RETURN_ROUTE", str(unchanged["device"]), "")
	if no_home != null:
		# The router has nowhere inside to take the answer. That is about the sender's own numbers.
		var ranges: PackedStringArray = PackedStringArray()
		for net: RouterNet in sim.set_nets(no_home):
			ranges.append(net.range_text())
		values.merge({"device": sim.device_name(answerer), "router": no_home.name, "inside": Ip.to_text(source_port.ip), "mask": Ip.to_text(source_port.mask),
				"network": TraceWords._range_text(source_port.ip, source_port.mask), "homes": str(sim._net_texts.get("home" if ranges.size() == 1 else "homes", "")).format({"ranges": " and ".join(ranges)})}, true)
		values["reason"] = DeviceNames.fill(str(sim._return_reasons.get("NO_HOME", "")), values)
		out["variant"] = "no_home"
		return _failed(out, "NO_RETURN_ROUTE", no_home.id, "")
	if back_code != "OK":
		var back_values: Dictionary = values.duplicate()
		back_values.merge(back["values"] as Dictionary, true)
		if back_code == "WRONG_DEVICE":
			back_values["device"] = sim.device_name(str(back["end_device"]))
		back_values["reply_from"] = Ip.to_text(int(back["source"]))
		var back_hops: Array = back["hops"] as Array
		back_values["hop"] = str((back_hops[back_hops.size() - 1] as Dictionary)["what"]) if not back_hops.is_empty() else ""
		var reason_key: String = str(back["reason"]) if not str(back["reason"]).is_empty() else back_code
		if sim._return_reasons.has("%s_%s" % [reason_key, back["variant"]]):
			reason_key += "_" + str(back["variant"])
		back_values = Routes.with_its_place(sim, str(result["from"]), str(back["fail_device"]), (forward["hops"] as Array) + back_hops, back_values)
		values["reason"] = DeviceNames.fill(str(sim._return_reasons.get(reason_key, "")), back_values)
		values["device"] = sim.device_name(answerer)
		result["dup_devices"] = back["dup"]
		if _is_outside(sim, answerer):
			# The far end is not the player's to mend: point at the place the answer stopped.
			out["variant"] = "far"
			return _failed(out, "NO_RETURN_ROUTE", str(back["fail_device"]), str(back["fail_port"]))
		if back_code in ["VLAN_MISMATCH", "PORT_SHUT", "BLOCKED_BETWEEN_NETWORKS", "NO_POWER", CableLength.FLAPS, CableLength.NEVER, Rings.CODE, LabAcl.CODE] or str(back["variant"]) in ["first", "last", "route", "route_host", "round", "spare_waits"]:
			# The answerer did its part. Something on the way stopped it.
			out["variant"] = "stopped"
			return _failed(out, "NO_RETURN_ROUTE", str(back["fail_device"]), str(back["fail_port"]))
		out["variant"] = sim.lost_answer(back_code, str(back["variant"]))
		return _failed(out, "NO_RETURN_ROUTE", answerer, str(back["fail_port"]))

	out["routers"] = int(forward["routers"]) + int(back["routers"])
	return out


## The router an answer came to that has no network inside for the one it is for, or null.
## A router that still has its translation written down has not seen the answer.
static func _has_no_home_on(sim: NetworkSim, hops: Array, translations: Array[Dictionary], sender: int) -> NetworkSim.SimDevice:
	if translations.any(func(changed: Dictionary) -> bool: return int(changed["inside"]) == sender):
		return null
	for place: int in range(hops.size() - 1, -1, -1):
		var device: NetworkSim.SimDevice = sim._dev(str((hops[place] as Dictionary)["device"]))
		if device.kind == "nat_router" and not str((hops[place] as Dictionary)["key"]) in Routes.PASSED:
			return device if str(_nat_route(sim, device, sender)["side"]) != "lan" else null
	return null


## The first router on the way there that passed something on with an address from its own inside still on it,
## because its translation is off, and that the answer never came back to: {"device", "inside"}, or {}. When the
## address is not from its inside, the sender's own numbers are what is wrong.
static func _passed_on_unchanged(sim: NetworkSim, there: Array, back: Array, translations: Array[Dictionary], sender: int) -> Dictionary:
	var source: int = sender
	for hop: Dictionary in there:
		var id: String = str(hop["device"])
		if str(hop["key"]) == "nat_out":
			source = sim.port_address(id + "/" + NetworkSim.WAN)
		if str(hop["key"]) != "no_nat_out" or str(_nat_route(sim, sim._dev(id), source)["side"]) != "lan":
			continue
		if translations.any(func(changed: Dictionary) -> bool: return int(changed["inside"]) == source) or back.any(func(other: Dictionary) -> bool: return str(other["device"]) == id):
			continue
		return {"device": id, "inside": source}
	return {}


## The router that faces the fibre is the one whose translation is off.
static func _note_nat_off(sim: NetworkSim, result: Dictionary, there: Array) -> void:
	for hop: Dictionary in there:
		if str(hop["key"]) == "no_nat_out" and sim._dev(str(hop["device"])).kind == "nat_router":
			result["nat_off"] = hop["device"]


## True when the cable in this port only leads to a wall socket with nothing in it. Names the socket.
static func _ends_in_the_wall(sim: NetworkSim, port_id: String, values: Dictionary) -> bool:
	var socket: String = str(Wires.far_end(sim, port_id)["socket"])
	if socket.is_empty():
		return false
	values["socket"] = socket
	return true


## "vlan" when there is a router that would hand out an address, but VLANs keep it out of reach, or "gone" or "shut" when it is a VLAN that the
## switch does not have, or a port of it that is shut. "full" when the
## nearest one lends for a time and has none left.
static func _why_no_lease(sim: NetworkSim, device: NetworkSim.SimDevice, port: NetworkSim.SimPort, values: Dictionary) -> String:
	var ring: Dictionary = Rings.at(sim, device, port.name)
	if not ring.is_empty():
		values["why"] = Rings.text(sim, ring, "plain")
		values.merge(Rings.values(sim, ring), true)
		return "loop"
	if SchoolDay.can_ask_again(sim).has(device.id):
		return "again"
	for entry: Dictionary in Wires.segment(sim, device, port.name, null, true):
		if int(entry["net"]) == 0:
			continue
		var net: RouterNet = sim.net_of(sim._dev(str(entry["device"])), int(entry["net"]))
		if net.dhcp_on and Wires.segment(sim, device, port.name).all(
				func(near: Dictionary) -> bool: return str(near["device"]) != str(entry["device"]) or int(near["net"]) != net.id):
			values["looked"] = ""
			var stopped: Dictionary = Wires.follow(sim, device, null, entry)
			values.merge(stopped["values"] as Dictionary, true)
			values["net"] = net.called()
			values["why"] = TraceWords._code_text(sim, _code_of(stopped), "hop", values, str(stopped["variant"]))
			values["device"] = device.name
			return "vlan" if not values.has("gone") and not values.has("shut_port") else "gone" if values.has("gone") else "shut"
	var found: Dictionary = sim._giver_near(device, port.name)
	if not found.is_empty() and (found["net"] as RouterNet).lease_minutes > 0:
		var pool: Dictionary = Leases.full(sim, found["router"] as NetworkSim.SimDevice, found["net"] as RouterNet)
		if not pool.is_empty():
			values.merge({"other": (found["router"] as NetworkSim.SimDevice).name, "count": pool["count"], "silent": pool["silent"]}, true)
			return "full"
	return ""


static func _failed(out: Dictionary, code: String, fail_device: String, fail_port: String) -> Dictionary:
	out["code"] = code
	out["fail_device"] = fail_device
	out["fail_port"] = fail_port
	return out


## Follow one packet from a device toward an address, hop by hop.
##
## `source` is the sender address on the packet. A router doing address translation
## changes it on the way out and writes that down in `translations`. On the way back
## (`returning`) the same list tells that router who the answer is really for.
##
## A `connection` that comes in from the internet has to pass the router's firewall. The
## rule that lets it in also changes where it is going. The router remembers that too, under
## "forwarded", and puts its own address back on the answer.
##
## `started` is what the routers remember of who began: which of its networks a router passed
## it from, and to which. An answer may always go back that way.
##
## Returns {"code", "hops", "cables", "fail_device", "fail_port", "dup", "end_device",
## "end_port", "routers", "values", "source", "internet", "reason", "variant"}.
static func _walk(sim: NetworkSim, start_device: String, source_address: int, dest_address: int, what: String, returning: bool,
		translations: Array[Dictionary], started: Array[String], connection: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {
		"code": "OK", "hops": [], "cables": [], "fail_device": "", "fail_port": "", "dup": [],
		"end_device": "", "end_port": "", "routers": 0, "values": {}, "source": source_address, "internet": false,
		"reason": "", "variant": "",
	}
	var hops: Array[Dictionary] = []
	var cables: Array[int] = []
	out["hops"] = hops
	out["cables"] = cables
	var device_id: String = start_device
	var in_port: String = ""
	var in_net: int = 0  # the router's inside network it came in on
	var source: int = source_address
	var dest: int = dest_address
	var undone: Dictionary = {}  # the translation this device has just put back
	var let_in: Dictionary = {}  # what this router has just let in from outside
	var max_hops: int = int((sim._balance.get("ping", {}) as Dictionary).get("max_hops", 8))

	for step: int in max_hops:
		var device: NetworkSim.SimDevice = sim._dev(device_id)
		var values: Dictionary = {"device": device.name, "dest": Ip.to_text(dest), "what": what, "isp": sim.firm.isp_name()}
		out["values"] = values
		var next_hop: int = dest
		var out_name: String = ""
		var out_port_id: String = ""
		var lan_side: bool = false
		var out_net: RouterNet = null
		var sent_key: String = "forward"
		var by_route: bool = false  # it goes to another router because a route says so

		match device.kind:
			"nethost":
				# A host out on the internet answers through the ISP's network.
				var net_key: String = "net_send" if returning else "net_start"
				hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get(net_key, "")), values), true, net_key))
				out["routers"] = int(out["routers"]) + 1
				out["internet"] = true
				device_id = NetworkSim.ISP
				in_port = ""
				continue
			"isp":
				out["internet"] = true
				var line: NetworkSim.SimPort = device.ports[in_port if device.ports.has(in_port) else NetworkSim.ISP_PORT] as NetworkSim.SimPort
				values["port"] = line.label
				if Ip.is_private(dest):
					if returning:
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_NAT", "hop", values), false, "NO_NAT"))
						return _stop(out, "NO_NAT", device_id, "")
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("isp_private", "")), values), false, "isp_private"))
					return _stop(out, "HOST_UNREACHABLE", device_id, "")
				var host: NetworkSim.SimDevice = IspLines._host_with(sim, dest)
				if host != null:
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("isp_forward", "")), values), true, "isp_forward"))
					hops.append(TraceWords._hop(host, "", "", str(sim._hop_texts.get("arrive_" + what, "")), true, "arrive_" + what))
					out["end_device"] = host.id
					out["end_port"] = host.id + "/eth0"
					out["source"] = source
					return out
				if not Ip.same_network(dest, line.ip, line.mask):
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("isp_unknown", "")), values), false, "isp_unknown"))
					return _stop(out, "HOST_UNREACHABLE", device_id, "")
				var to_site: String = IspLines.line_for(sim, dest)
				if to_site.is_empty() and IspLines.is_fault_on_way(sim, dest):
					# It is one of the ISP's customers, and the fault is on the ISP's own side.
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("isp_line_down", "")), values), false, "isp_line_down"))
					out["variant"] = "line_down"
					return _stop(out, "HOST_UNREACHABLE", device_id, "")
				if to_site.is_empty():
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("isp_not_yours", "")), values), false, "isp_not_yours"))
					out["reason"] = "NOT_YOUR_ADDRESS"
					return _stop(out, "HOST_UNREACHABLE", device_id, "")
				out_name = IspLines.port_of(to_site)
				out_port_id = NetworkSim.ISP + "/" + out_name
				values["port"] = sim.port_label(device, out_name)
				sent_key = "isp_deliver"
			"router":
				var routed: NetworkSim.SimPort = _route(device, dest)
				if routed == null:
					hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_ROUTE", "hop", values), false, "NO_ROUTE"))
					return _stop(out, "NO_ROUTE", device_id, "")
				values["port"] = routed.label
				out_name = routed.name
				out_port_id = device_id + "/" + routed.name
				if routed.cable_id < 0:
					hops.append(TraceWords._hop(device, in_port, out_name, TraceWords._code_text(sim, "NO_LINK", "hop", values), false, "NO_LINK"))
					return _stop(out, "NO_LINK", device_id, out_port_id)
			"nat_router":
				var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
				var way: Dictionary = _nat_route(sim, device, dest)
				var side: String = str(way["side"])
				if not let_in.is_empty() and side != "lan":
					# The inside network was changed after the rule was written.
					hops.append(TraceWords._hop(device, in_port, "", DeviceNames.fill(str(sim._hop_texts.get("forward_lost", "")), values), false, "forward_lost"))
					out["variant"] = "forward"
					values["door"] = let_in["door"]
					return _stop(out, "HOST_UNREACHABLE", device_id, "")
				if side.is_empty():
					var clash: Dictionary = sim.same_on_both_sides(device)
					if not clash.is_empty():
						values.merge(clash, true)
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "SAME_ON_BOTH_SIDES", "hop", values), false, "SAME_ON_BOTH_SIDES"))
						return _stop(out, "SAME_ON_BOTH_SIDES", device_id, device_id + "/" + NetworkSim.WAN)
					if sim.learns(device):
						out["variant"] = "ospf"
					elif not device.routes.is_empty() or sim.may_have_no_address(device):
						out["variant"] = "routes"
					elif device.site != NetworkSim.GARAGE and wan.ip < 0:
						out["variant"] = "no_way_out"
					hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_ROUTE", "hop", values, str(out["variant"])), false, "NO_ROUTE"))
					return _stop(out, "NO_ROUTE", device_id, "")
				if way.has("unsure"):
					# Nobody can say which way it goes from here.
					out["variant"] = way["unsure"]["variant"]
					values.merge({"names": way["unsure"]["names"], "value": way["unsure"]["value"]}, true)
					hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NOT_KNOWN", "hop", values, str(out["variant"])), false, "NOT_KNOWN"))
					return _stop(out, "NOT_KNOWN", device_id, "")
				if way.has("via"):
					by_route = true
					next_hop = int(way["via"])
					sent_key = "forward_route"
					values["network"] = Routes.called(sim, int(way["to"]), int(way["mask"]))
				if side == "lan":
					lan_side = true
					out_net = way["net"] as RouterNet
					var has_ports: PackedStringArray = sim.net_ports(device, out_net)
					values["to_net"] = out_net.called()
					values["port"] = device.lan_label if has_ports.size() != 1 else sim.port_label(device, has_ports[0])
					if in_port == NetworkSim.WAN and device.nat and let_in.is_empty() and not returning:
						# It began on the outside, and no rule has let it in.
						values["at"] = Ip.to_text(wan.ip)
						out["variant"] = "unasked"
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "BLOCKED_BY_FIREWALL", "hop", values, str(out["variant"])), false, "BLOCKED_BY_FIREWALL"))
						return _stop(out, "BLOCKED_BY_FIREWALL", device_id, device_id + "/" + in_port)
					if in_net > 0 and in_net != out_net.id and not (returning and started.has("%s %d %d" % [device_id, out_net.id, in_net])):
						var between: Dictionary = ReachPorts.stops(sim, sim.net_of(device, in_net), out_net, what, returning, connection)
						if not between.is_empty():
							values["from_net"] = sim.net_of(device, in_net).called()
							values.merge(between["values"] as Dictionary, true)
							out["variant"] = between["variant"]
							hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "BLOCKED_BETWEEN_NETWORKS", "hop", values, str(out["variant"])), false, "BLOCKED_BETWEEN_NETWORKS"))
							return _stop(out, "BLOCKED_BETWEEN_NETWORKS", device_id, device_id + "/" + in_port)
					if has_ports.is_empty():
						out["variant"] = "no_port" if not LabVlanIp.is_core(device) else "no_vlan_port"
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_LINK", "hop", values, str(out["variant"])), false, "NO_LINK"))
						return _stop(out, "NO_LINK", device_id, "")
					var cabled: PackedStringArray = sim._cabled_ports(device, out_net)
					out_name = cabled[0] if not cabled.is_empty() else has_ports[0]
					out_port_id = device_id + "/" + out_name
					if cabled.is_empty():
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_LINK", "hop", values), false, "NO_LINK"))
						return _stop(out, "NO_LINK", device_id, out_port_id)
					if in_net > 0 and in_net != out_net.id and not returning:
						started.append("%s %d %d" % [device_id, in_net, out_net.id])
					if not undone.is_empty():
						values["inside"] = Ip.to_text(int(undone["inside"]))
						sent_key = "nat_back"
					if not let_in.is_empty():
						values.merge(let_in, true)
						sent_key = "port_forward"
				else:
					values["port"] = wan.label
					out_name = NetworkSim.WAN
					out_port_id = device_id + "/" + NetworkSim.WAN
					if _ends_in_the_wall(sim, out_port_id, values):
						out["variant"] = "wall"
					if wan.cable_id < 0 or str(out["variant"]) == "wall":
						hops.append(TraceWords._hop(device, in_port, out_name, TraceWords._code_text(sim, "NO_LINK", "hop", values, str(out["variant"])), false, "NO_LINK"))
						return _stop(out, "NO_LINK", device_id, out_port_id)
					if side == "default":
						next_hop = device.wan_gateway
						values["gateway"] = Ip.to_text(device.wan_gateway)
						sent_key = "forward_default"
					# Only what is passed on for others is translated, never the router's own answers.
					if not in_port.is_empty() and source != wan.ip:
						values["inside"] = Ip.to_text(source)
						var opened: Dictionary = {}
						if returning:
							for changed: Dictionary in connection.get("forwarded", []) as Array:
								if str(changed["device"]) == device_id and int(changed["inside"]) == source:
									opened = changed
						if not opened.is_empty():
							values["outside"] = Ip.to_text(int(opened["outside"]))
							source = int(opened["outside"])
							sent_key = "forward_back"
						elif device.nat and sim.is_translated(device, what, returning, source, dest, connection):
							values["outside"] = Ip.to_text(wan.ip)
							translations.append({"device": device_id, "inside": source, "outside": wan.ip})
							source = wan.ip
							sent_key = "nat_out"
						elif Ip.is_private(source):
							sent_key = "no_nat_out"
							values["nat_is"] = str(sim._hop_texts.get("nat_is_" + sim.why_unchanged(device_id), ""))
			_:
				var own: NetworkSim.SimPort = device.ports[sim.own_port(device)] as NetworkSim.SimPort
				values["port"] = own.label
				values["gateway"] = Ip.to_text(device.gateway)
				out_name = own.name
				out_port_id = device_id + "/" + own.name
				if own.ip < 0:
					hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_IP", "hop", values), false, "NO_IP"))
					return _stop(out, "NO_IP", device_id, "")
				sent_key = "send_direct"
				if not Ip.same_network(own.ip, dest, own.mask):
					if device.gateway < 0:
						out["variant"] = _why_not_near(sim, device, own, dest, values)
						hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, "NO_GATEWAY", "hop", values, str(out["variant"])), false, "NO_GATEWAY"))
						return _stop(out, "NO_GATEWAY", device_id, "")
					next_hop = device.gateway
					sent_key = "send_gateway"
				if _ends_in_the_wall(sim, out_port_id, values):
					out["variant"] = "wall"
				if (own.cable_id < 0 and own.name != LabVlanIp.OWN and not device.kind in ["vm", NetworkSim.SERVER]) or str(out["variant"]) == "wall":
					hops.append(TraceWords._hop(device, in_port, out_name, TraceWords._code_text(sim, "NO_LINK", "hop", values, str(out["variant"])), false, "NO_LINK"))
					return _stop(out, "NO_LINK", device_id, out_port_id)
		undone = {}
		if device.kind == "nat_router" and not in_port.is_empty():
			var kept_in: Dictionary = sim.barred_by(device, out_net.id if out_net != null else 0, false, what, returning, source, dest, connection)
			if not kept_in.is_empty():
				return _stop_at_list(sim, out, kept_in, device, in_port, hops)
		var was_let_in: bool = not let_in.is_empty()
		var let_in_door: String = str(let_in.get("door", ""))
		let_in = {}

		# Who on this piece of network has the address we are sending to? Nobody has one that means everybody.
		var for_all: bool = next_hop == dest and _is_for_everybody(sim, device, out_name, out_net, dest, {})
		var matches: Array[Dictionary] = []
		for entry: Dictionary in Wires.segment(sim, device, out_name, out_net):
			if sim.answers_at(entry, next_hop) and not for_all:
				matches.append(entry)
		var stuck: Dictionary = sim.stuck_at(device, out_name, out_net)
		if not stuck.is_empty() and not matches.any(func(entry: Dictionary) -> bool: return (entry["cables"] as Array).is_empty()):
			values["next"] = Ip.to_text(next_hop)
			values.merge(stuck["values"] as Dictionary, true)
			hops.append(TraceWords._hop(device, in_port, out_name, DeviceNames.fill(str(sim._hop_texts.get(sent_key, "")), values), true, sent_key))
			hops.append(TraceWords._hop(sim._dev(str(stuck["device"])), "", "", TraceWords._code_text(sim, str(stuck["code"]), "hop", values), false, str(stuck["code"])))
			return _stop(out, str(stuck["code"]), str(stuck["device"]), "")
		var ring: Dictionary = Rings.at(sim, device, out_name, out_net)
		if not ring.is_empty() and not matches.any(func(entry: Dictionary) -> bool: return (entry["cables"] as Array).is_empty()):
			values["next"] = Ip.to_text(next_hop)
			return _stop_at_ring(sim, out, ring, device, in_port, out_name, out_net, sent_key, hops, cables)
		# A machine that is off holds its address on paper only. It counts when nobody else has it.
		var awake: Array[Dictionary] = matches.filter(func(entry: Dictionary) -> bool: return sim._is_awake(str(entry["device"])))
		if awake.is_empty() and matches.size() > 1:
			matches = [matches[0]]
		elif not awake.is_empty():
			matches = awake
		values["next"] = Ip.to_text(next_hop)
		if matches.size() > 1:
			# One that nothing gets through to does not answer, so it is no twin of the one that does.
			var linked: Array[Dictionary] = matches.filter(func(entry: Dictionary) -> bool: return CableLength.first_fault(sim, entry, sim._links).is_empty())
			matches = linked if not linked.is_empty() else ([matches[0]] as Array[Dictionary])
		var by_isp: Dictionary = _isp_answers_for(sim, device, out_name, dest) if matches.is_empty() and next_hop == dest and not for_all else {}
		if not by_isp.is_empty():
			matches = [by_isp]
		if matches.is_empty():
			var code: String = "GATEWAY_UNREACHABLE" if next_hop != dest else "HOST_UNREACHABLE"
			if was_let_in:
				values["door"] = let_in_door
				out["variant"] = "forward"
			if for_all:
				_is_for_everybody(sim, device, out_name, out_net, dest, values)
				out["variant"] = "last" if dest == Ip.broadcast_of(dest, Ip.parse(str(values["mask"]))) else "first"
				hops.append(TraceWords._hop(device, in_port, "" if lan_side else out_name, TraceWords._code_text(sim, code, "hop", values, str(out["variant"])), false, code))
				return _stop(out, code, device_id, out_port_id)
			var dark: Dictionary = NightPower._dark_way(sim, device, out_name, out_net, next_hop, false)
			if not dark.is_empty():
				return _go_into_the_dark(sim, out, dark, device, in_port, out_name, lan_side, sent_key, hops, cables)
			if sent_key == "send_direct" and _is_behind_router(sim, device, dest, values):
				out["variant"] = "mask"
				hops.append(TraceWords._hop(device, in_port, out_name, TraceWords._code_text(sim, code, "hop", values, "mask"), false, code))
				return _stop(out, code, device_id, out_port_id)
			var missed: Dictionary = Wires.why_not(sim, device, out_name, out_net, next_hop)
			if not missed.is_empty():
				values["looked"] = str(sim._net_texts.get("next_router" if by_route else "gateway" if next_hop != dest else "address", "")).format({"next": Ip.to_text(next_hop)})
				values.merge(missed["values"] as Dictionary, true)
				out["variant"] = missed["variant"]
				var way: Dictionary = missed["entry"] as Dictionary
				if lan_side:
					out_name = str(way["start"])
					values["port"] = sim.port_label(device, out_name)
				hops.append(TraceWords._hop(device, in_port, out_name, DeviceNames.fill(str(sim._hop_texts.get(sent_key, "")), values), true, sent_key))
				return _stop_at_vlan(sim, out, missed, hops, cables)
			dark = NightPower._dark_way(sim, device, out_name, out_net, next_hop, true)
			if not dark.is_empty():
				return _go_into_the_dark(sim, out, dark, device, in_port, out_name, lan_side, sent_key, hops, cables)
			if by_route:
				code = "GATEWAY_UNREACHABLE"
				out["variant"] = "route"
			elif not device.routes.is_empty() and next_hop == device.wan_gateway and out_name == NetworkSim.WAN and next_hop != dest:
				var spare: Dictionary = Routes.waiting_for_line(sim, device, dest)
				if not spare.is_empty():
					values.merge(spare, true)
					out["variant"] = "spare_waits"
			hops.append(TraceWords._hop(device, in_port, "" if lan_side else out_name, TraceWords._code_text(sim, code, "hop", values,
					str(out["variant"]) if not device.routes.is_empty() else ""), false, code))
			return _stop(out, code, device_id, out_port_id)
		if matches.size() > 1:
			var dup: Array[String] = []
			for entry: Dictionary in matches:
				dup.append(str(entry["device"]))
			values["address"] = Ip.to_text(next_hop)
			values["names"] = TraceWords._name_list(sim, dup)
			out["dup"] = dup
			out["variant"] = _twin_words(sim, dup)
			hops.append(TraceWords._hop(device, in_port, "" if lan_side else out_name, TraceWords._code_text(sim, "DUPLICATE_IP", "hop", values), false, "DUPLICATE_IP"))
			return _stop(out, "DUPLICATE_IP", device_id, out_port_id)

		var found: Dictionary = matches[0]
		if lan_side:
			out_name = str(found["start"])
			out_port_id = device_id + "/" + out_name
			values["port"] = (device.ports[out_name] as NetworkSim.SimPort).label
		elif out_name == LabVlanIp.OWN:
			out_name = str(found["start"])
		hops.append(TraceWords._hop(device, in_port, out_name, DeviceNames.fill(str(sim._hop_texts.get(sent_key, "")), values), true, sent_key))
		var fault: Dictionary = CableLength.first_fault(sim, found, sim._links)
		if not fault.is_empty():
			return _stop_at_cable(sim, out, fault, found, hops, cables)
		for raw: Variant in found["passed"] as Array:
			var passed: Dictionary = raw as Dictionary
			var between: NetworkSim.SimDevice = sim._devices[str(passed["device"])] as NetworkSim.SimDevice
			var passed_key: String = str(passed["kind"])
			if passed_key == "server_bridge" and not sim.hosting.is_powered(between.id):
				values["device"] = between.name
				out["variant"] = "server"
				hops.append(TraceWords._hop(between, str(passed["in"]), "", TraceWords._code_text(sim, "MACHINE_OFF", "hop", values, "server"), false, "MACHINE_OFF"))
				return _stop(out, "MACHINE_OFF", between.id, "")
			var passed_values: Dictionary = {"in": passed["in"], "out": passed["out"], "isp": sim.firm.isp_name()}
			if passed_key == "bridge":
				passed_values["in"] = (between.ports[str(passed["in"])] as NetworkSim.SimPort).label
				passed_values["out"] = (between.ports[str(passed["out"])] as NetworkSim.SimPort).label
			elif passed_key.begins_with("fibre"):
				out["internet"] = true
			hops.append(TraceWords._hop(between, str(passed["in"]), str(passed["out"]), TraceWords._passed_text(sim, between, passed, passed_values), true, passed_key))
		for cable_id: Variant in found["cables"] as Array:
			cables.append(int(cable_id))

		var next_device: NetworkSim.SimDevice = sim._dev(str(found["device"]))
		var arrived_port: String = str(found["port"])
		if not sim._is_awake(next_device.id):
			values["device"] = next_device.name
			out["variant"] = "server" if next_device.kind == "server" or not sim.hosting.is_powered(sim.host_of(next_device.id)) else ""
			hops.append(TraceWords._hop(next_device, arrived_port, "", TraceWords._code_text(sim, "MACHINE_OFF", "hop", values, str(out["variant"])), false, "MACHINE_OFF"))
			return _stop(out, "MACHINE_OFF", next_device.id, "")
		if next_device.kind == "nat_router":
			var kept_out: Dictionary = sim.barred_by(next_device, int(found["net"]), true, what, returning, source, dest, connection)
			if not kept_out.is_empty():
				return _stop_at_list(sim, out, kept_out, next_device, arrived_port, hops)
		if (next_hop == dest and by_isp.is_empty()) or _owns(sim, next_device, dest):
			if not returning and not connection.is_empty() and next_device.kind == "nat_router" and arrived_port == NetworkSim.WAN:
				values["device"] = next_device.name
				let_in = _let_in(sim, next_device, connection, source, dest)
				var stopped: String = str(let_in["code"])
				if stopped != "OK":
					values.merge(let_in, true)
					out["variant"] = str(let_in.get("variant", ""))
					hops.append(TraceWords._hop(next_device, arrived_port, "", TraceWords._code_text(sim, stopped, "hop", values, str(out["variant"])), false, stopped))
					return _stop(out, stopped, next_device.id, next_device.id + "/" + NetworkSim.WAN)
				dest = int(let_in["to"])
				out["routers"] = int(out["routers"]) + 1
				device_id = next_device.id
				in_port = arrived_port
				in_net = int(found["net"])
				continue
			if not translations.is_empty():
				var last: Dictionary = translations[translations.size() - 1]
				if returning and str(last["device"]) == next_device.id and dest == int(last["outside"]):
					# The router remembers who it sent this out for, and passes the answer on inside.
					translations.pop_back()
					undone = last
					dest = int(last["inside"])
					out["routers"] = int(out["routers"]) + 1
					device_id = next_device.id
					in_port = arrived_port
					in_net = int(found["net"])
					continue
			hops.append(TraceWords._hop(next_device, arrived_port, "", str(sim._hop_texts.get("arrive_" + what, "")), true, "arrive_" + what))
			out["end_device"] = next_device.id
			out["end_port"] = next_device.id + "/" + arrived_port
			out["source"] = source
			return out
		if not NetworkSim.ROUTING_KINDS.has(next_device.kind):
			values["device"] = next_device.name
			if by_route:
				values.merge({"gateway": Ip.to_text(next_hop), "other": next_device.name}, true)
				out["variant"] = "route_host"
			hops.append(TraceWords._hop(next_device, arrived_port, "", DeviceNames.fill(str(sim._hop_texts.get("not_a_router", "")), values), false, "not_a_router"))
			values["device"] = device.name
			return _stop(out, "GATEWAY_UNREACHABLE", device_id, out_port_id)
		out["routers"] = int(out["routers"]) + 1
		device_id = next_device.id
		in_port = arrived_port
		in_net = int(found["net"])

	hops.append(TraceWords._hop(sim._dev(device_id), in_port, "", str(sim._hop_texts.get("too_many_hops", "")), false, "too_many_hops"))
	var two: Array[String] = Routes.went_round(sim, hops)
	if not two.is_empty():
		out["variant"] = "round"
		(out["values"] as Dictionary).merge({"router": two[0], "other": two[1], "dest": Ip.to_text(dest)}, true)
	return _stop(out, "HOST_UNREACHABLE", device_id, "")


## What a router does with a new connection from outside: the first rule in its list that fits
## decides, and says where it goes. Nothing that fits means stop. Returns {"code", "door"} and,
## when it was let in, {"to", "inside", "inside_door"}, with the change written down in the
## connection. When it was not, "variant" is "rule" for a rule that says block, "close" when a
## rule nearly fits, with what does not in "differs", and otherwise "".
static func _let_in(sim: NetworkSim, device: NetworkSim.SimDevice, connection: Dictionary, source: int, dest: int) -> Dictionary:
	var proto: String = str(connection["proto"])
	var port: int = int(connection["at_port"])
	var from: String = Ip.to_text(source)
	var outside: int = _outside_of(device, dest)
	var out: Dictionary = {"code": "BLOCKED_BY_FIREWALL", "door": TraceWords._door_text(sim, proto, port), "number": port, "proto": proto.to_upper(),
			"at": Ip.to_text(dest), "visitor": from}
	var rule: Dictionary = FirewallRule.deciding(device.rules, from, outside, proto, port)
	if rule.is_empty():
		var close: Dictionary = _closest_rule(device, from, outside, proto, port)
		if not close.is_empty():
			var differs: PackedStringArray = PackedStringArray()
			for part: String in FirewallRule.misses(close, from, outside, proto, port):
				differs.append(str(sim._rule_texts.get("differs_" + part, "")).format({"from": close["from"], "visitor": from,
						"address": TraceWords._outside_text(sim, device, int(close["outside"])), "at": out["at"], "other": str(close["proto"]).to_upper(),
						"proto": out["proto"], "port": close["port"], "number": port}))
			out["variant"] = "close"
			out["rule"] = TraceWords._rule_text(sim, device, close)
			out["differs"] = str(sim._rule_texts.get("and", " ")).join(differs)
		return out
	out["rule"] = TraceWords._rule_text(sim, device, rule)
	if str(rule["action"]) == FirewallRule.BLOCK:
		out["variant"] = "rule"
		return out
	var to_port: int = FirewallRule.inside_port(rule, port)
	connection["at_port"] = to_port
	(connection["forwarded"] as Array).append({"device": device.id, "outside": dest, "port": port, "inside": Ip.parse(str(rule["to_ip"]))})
	out["code"] = "OK"
	out["to"] = Ip.parse(str(rule["to_ip"]))
	out["inside"] = str(rule["to_ip"])
	out["inside_door"] = "port %d" % to_port
	return out


## Which of a router's public addresses this is, 1 or 2.
static func _outside_of(device: NetworkSim.SimDevice, address: int) -> int:
	return 1 if address == (device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip else 2


## The allow rule that comes nearest to letting this in, or {}. A rule for the same port is
## near even when more than one other thing is wrong. A rule for another port is only near
## when the port is all that is wrong.
static func _closest_rule(device: NetworkSim.SimDevice, from: String, outside: int, proto: String, port: int) -> Dictionary:
	var best: Dictionary = {}
	var best_count: int = 99
	for rule: Dictionary in device.rules:
		var wrong: PackedStringArray = FirewallRule.misses(rule, from, outside, proto, port)
		if str(rule["action"]) != FirewallRule.ALLOW or (wrong.has("port") and wrong.size() > 1):
			continue
		# One with an old source is likely theirs. Then the right port on our other address, and
		# last a rule for another port, which is often there for something else.
		var count: int = wrong.size() * 2 + (2 if wrong.has("port") else (1 if wrong.has("outside") else 0))
		if count < best_count:
			best = rule
			best_count = count
	return best


## An access list of this router says no, and the walk ends there.
static func _stop_at_list(sim: NetworkSim, out: Dictionary, barred: Dictionary, device: NetworkSim.SimDevice, in_port: String, hops: Array[Dictionary]) -> Dictionary:
	var values: Dictionary = out["values"] as Dictionary
	values.merge(barred["values"] as Dictionary, true)
	values["device"] = device.name
	out["variant"] = barred["variant"]
	hops.append(TraceWords._hop(device, in_port, "", TraceWords._code_text(sim, LabAcl.CODE, "hop", values, str(out["variant"])), false, LabAcl.CODE))
	hops[-1]["barred"] = barred["values"]
	return _stop(out, LabAcl.CODE, device.id, device.id + "/" + in_port)


## The code for what Wires.follow() found.
static func _code_of(missed: Dictionary) -> String:
	return "PORT_SHUT" if str(missed["variant"]) in [Wires.SHUT, Wires.APART] else "VLAN_MISMATCH"


## Write down how far something got before a VLAN, a tag or a port that is shut stopped it, and end the walk there.
static func _stop_at_vlan(sim: NetworkSim, out: Dictionary, missed: Dictionary, hops: Array[Dictionary], cables: Array[int]) -> Dictionary:
	var values: Dictionary = out["values"] as Dictionary
	var way: Dictionary = missed["entry"] as Dictionary
	var passed: Array = way["passed"] as Array
	var at: int = int(missed["at"])
	var pulled: int = _hops_before(sim, passed, at, hops)
	var stopper: NetworkSim.SimDevice = sim._dev(str((passed[at] as Dictionary)["device"]) if at < passed.size() else str(way["device"]))
	var fail_port: String = str(way["port"])
	var all_cables: Array = way["cables"] as Array
	var in_name: String = fail_port
	if at < passed.size():
		in_name = str((passed[at] as Dictionary)["in"])
		fail_port = str((passed[at] as Dictionary)["out"]) if str(missed["variant"]) in ["", "trunk", "from_tag", "from_native"] else str(missed.get("port", in_name))
		all_cables = all_cables.slice(0, pulled)
	for cable_id: Variant in all_cables:
		cables.append(int(cable_id))
	var code: String = _code_of(missed)
	hops.append(TraceWords._hop(stopper, in_name, "", TraceWords._code_text(sim, code, "hop", values, str(missed["variant"])), false, code))
	return _stop(out, code, stopper.id, stopper.id + "/" + fail_port)


## Write down how far something got before it came to a cable that is too long, and end the walk at whoever
## sent it out there.
static func _stop_at_cable(sim: NetworkSim, out: Dictionary, fault: Dictionary, way: Dictionary, hops: Array[Dictionary], cables: Array[int]) -> Dictionary:
	var passed: Array = way["passed"] as Array
	var at: int = passed.size()
	var pulled: int = 0
	for place: int in passed.size():
		if not str(passed[place]["in"]).is_empty():
			pulled += 1
			if pulled > int(fault["cable"]):
				at = place
				break
	_hops_before(sim, passed, at, hops)
	for cable_id: Variant in (way["cables"] as Array).slice(0, int(fault["cable"])):
		cables.append(int(cable_id))
	var values: Dictionary = out["values"] as Dictionary
	values.merge(CableLength.values(sim, fault["way"] as Dictionary), true)
	var code: String = str(fault["code"])
	var last: Dictionary = hops[-1]
	out["variant"] = "read" if CableLength.is_read(sim, sim.site_of(str(last["device"]))) else ""
	TraceWords._rewrite(last, code, TraceWords._code_text(sim, code, "hop", values, str(out["variant"])), false)
	return _stop(out, code, str(last["device"]), "%s/%s" % [last["device"], last["out"]])


## Write down how far something got before it came to a ring that nothing gets through, and end the walk there.
static func _stop_at_ring(sim: NetworkSim, out: Dictionary, ring: Dictionary, device: NetworkSim.SimDevice, in_port: String, out_name: String, out_net: RouterNet,
		sent_key: String, hops: Array[Dictionary], cables: Array[int]) -> Dictionary:
	var values: Dictionary = out["values"] as Dictionary
	var way: Dictionary = Rings.way_to(sim, device, out_name, out_net)
	var passed: Array = way["passed"] as Array
	var stopper: NetworkSim.SimDevice = sim._dev(str(way["device"]))
	values.merge(Rings.values(sim, ring), true)
	out["variant"] = values["shape"]
	if stopper != device:
		if out_net != null:
			out_name = str(way["start"])
			values["port"] = sim.port_label(device, out_name)
		hops.append(TraceWords._hop(device, in_port, out_name, DeviceNames.fill(str(sim._hop_texts.get(sent_key, "")), values), true, sent_key))
		_hops_before(sim, passed, passed.size(), hops)
		in_port = str(way["in"])
	for cable_id: Variant in way["cables"] as Array:
		cables.append(int(cable_id))
	values["at"] = stopper.name
	hops.append(TraceWords._hop(stopper, in_port, "", TraceWords._code_text(sim, Rings.CODE, "hop", values, str(out["variant"])), false, Rings.CODE))
	return _stop(out, Rings.CODE, sim.device_of(str(ring["pull"])), str(ring["pull"]))


## Everything in a place with this address, awake or not: {"device", "ip", "mask"}.
static func _holders_of(sim: NetworkSim, address: int, site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var devices: Array[NetworkSim.SimDevice] = []
	if site == NetworkSim.GARAGE:
		devices = sim.hosting.machines().duplicate()
	for device_id: String in sim._device_order:
		if sim.is_present(device_id) and sim.site_of(device_id) == site:
			devices.append(sim._devices[device_id] as NetworkSim.SimDevice)
	for device: NetworkSim.SimDevice in devices:
		for net: RouterNet in device.nets:
			if net.ip == address:
				out.append({"device": device, "ip": net.ip, "mask": net.mask})
		if device.nets.is_empty():
			for port_name: String in device.port_order:
				var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
				if port.ip == address and address >= 0:
					out.append({"device": device, "ip": port.ip, "mask": port.mask})
	return out


## True when the sender's own mask is what kept it from its gateway: a router it can hear, on
## the network the sender really is on, has the target on another one. In every other case
## there is something else to blame first.
static func _is_behind_router(sim: NetworkSim, device: NetworkSim.SimDevice, dest: int, values: Dictionary) -> bool:
	var own: NetworkSim.SimPort = device.ports[sim.own_port(device)] as NetworkSim.SimPort
	for entry: Dictionary in Wires.segment(sim, device, own.name):
		var router: NetworkSim.SimDevice = sim._dev(str(entry["device"]))
		if not NetworkSim.ROUTING_KINDS.has(router.kind) or (router.kind == "nat_router" and int(entry["net"]) == 0):
			continue
		var side: Array = _side_of(sim, router, str(entry["port"]), int(entry["net"]))
		if not Ip.same_network(side[0], own.ip, side[1]) or Ip.same_network(side[0], dest, side[1]):
			continue
		var far_net: RouterNet = null
		var far_port: String = ""
		if router.kind == "nat_router":
			far_net = _nat_route(sim, router, dest)["net"] as RouterNet
		else:
			var port: NetworkSim.SimPort = _route(router, dest)
			far_port = port.name if port != null else ""
		if far_net == null and far_port.is_empty():
			continue
		for found: Dictionary in Wires.segment(sim, router, far_port, far_net):
			if sim.answers_at(found, dest):
				var far: Array = _side_of(sim, router, far_port, far_net.id if far_net != null else 0)
				values.merge({"other": sim.device_name(str(found["device"])), "mask": Ip.to_text(own.mask), "network": TraceWords._range_text(own.ip, own.mask),
						"other_network": TraceWords._range_text(far[0], far[1])}, true)
				return true
	return false


## A router's address and mask on one of its networks or ports, as [address, mask].
static func _side_of(sim: NetworkSim, router: NetworkSim.SimDevice, port_name: String, net_id: int) -> Array:
	if net_id > 0:
		return [sim.net_of(router, net_id).ip, sim.net_of(router, net_id).mask]
	return [(router.ports[port_name] as NetworkSim.SimPort).ip, (router.ports[port_name] as NetworkSim.SimPort).mask]


## The ISP's customers are all on one network by their numbers, but each has a line of its own.
## So when one asks for another's address the ISP answers in its place, and carries it on. {} when
## that is not what this is. It does so for a line that is down as well, and then it is there the way ends.
static func _isp_answers_for(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, dest: int) -> Dictionary:
	var site: String = IspLines.line_for(sim, dest)
	if device.outside or (site.is_empty() and not IspLines.is_fault_on_way(sim, dest)):
		return {}
	for entry: Dictionary in Wires.segment(sim, device, port_name, null) if port_name == NetworkSim.WAN or device.kind != "nat_router" else []:
		if str(entry["device"]) == NetworkSim.ISP and IspLines.site_at(str(entry["port"])) != site:
			return entry
	return {}


## True for the first and the last address of the network this is sent out on: the first names
## the network and the last means everybody there. It is the sender's mask that decides.
static func _is_for_everybody(sim: NetworkSim, device: NetworkSim.SimDevice, port_name: String, net: RouterNet, dest: int, values: Dictionary) -> bool:
	if device.outside:
		return false
	var side: Array = _side_of(sim, device, port_name, net.id if net != null else 0)
	if side[0] < 0 or Ip.prefix_length(side[1]) > 30 or not Ip.same_network(side[0], dest, side[1]):
		return false
	values.merge({"mask": Ip.to_text(side[1]), "network": TraceWords._range_text(side[0], side[1])}, true)
	return dest in [Ip.network_of(side[0], side[1]), Ip.broadcast_of(side[0], side[1])]


## "mask" when the target is on the same wire and thinks it is a neighbour, so it is only the
## sender's own mask that makes it ask for a gateway. Otherwise "".
static func _why_not_near(sim: NetworkSim, device: NetworkSim.SimDevice, own: NetworkSim.SimPort, dest: int, values: Dictionary) -> String:
	for entry: Dictionary in Wires.segment(sim, device, own.name):
		if not sim.answers_at(entry, dest):
			continue
		for holder: Dictionary in _holders_of(sim, dest, device.site):
			if (holder["device"] as NetworkSim.SimDevice).id == str(entry["device"]) and Ip.same_network(int(holder["ip"]), own.ip, int(holder["mask"])):
				_note_masks(sim, device, holder, values)
				return "mask"
	return ""


static func _note_masks(sim: NetworkSim, device: NetworkSim.SimDevice, holder: Dictionary, values: Dictionary) -> void:
	var own: NetworkSim.SimPort = device.ports[sim.own_port(device)] as NetworkSim.SimPort
	values.merge({"other": (holder["device"] as NetworkSim.SimDevice).name, "mask": Ip.to_text(own.mask), "other_mask": Ip.to_text(int(holder["mask"])),
			"network": TraceWords._range_text(own.ip, own.mask), "other_network": TraceWords._range_text(int(holder["ip"]), int(holder["mask"]))}, true)


## The Server window and the router's rules only help when one of them is on the server.
static func _twin_words(sim: NetworkSim, ids: Array[String]) -> String:
	return "hosted" if ids.any(func(id: String) -> bool: return sim.device_kind(id) in ["vm", "server"]) else ""


static func _stop(out: Dictionary, code: String, fail_device: String, fail_port: String) -> Dictionary:
	out["code"] = code
	out["fail_device"] = fail_device
	out["fail_port"] = fail_port
	return out


static func _owns(sim: NetworkSim, device: NetworkSim.SimDevice, address: int) -> bool:
	if device.nets.any(func(net: RouterNet) -> bool: return net.ip == address and sim.is_up(device, net)):
		return true
	for port_name: String in device.port_order:
		if sim._answers_to(device, port_name, address):
			return true
	return false


static func _is_outside(sim: NetworkSim, device_id: String) -> bool:
	return sim._outside.has(device_id)


## The router port whose network contains the address. Longest prefix wins.
static func _route(device: NetworkSim.SimDevice, dest: int) -> NetworkSim.SimPort:
	var best: NetworkSim.SimPort = null
	var best_prefix: int = -1
	for port_name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
		if port.ip < 0 or not Ip.same_network(port.ip, dest, port.mask):
			continue
		var prefix: int = Ip.prefix_length(port.mask)
		if prefix > best_prefix:
			best = port
			best_prefix = prefix
	return best


## Where a router with address translation sends something for this address: {"side", "net"}.
## "side" is "lan" or "wan" when the address is on one of its own networks (longest prefix
## wins), with "net" the inside one, "default" for everything else once the internet side has
## an address and a gateway, "" for no route. One that has been told of other networks asks Routes, and then there can be
## "via", the next router, as well.
static func _nat_route(sim: NetworkSim, device: NetworkSim.SimDevice, dest: int) -> Dictionary:
	if not device.routes.is_empty() or sim.learns(device):
		return Routes.pick(sim, device, dest)
	var wan: NetworkSim.SimPort = device.ports[NetworkSim.WAN] as NetworkSim.SimPort
	var best: RouterNet = null
	for net: RouterNet in device.nets:
		if net.holds(dest) and (best == null or Ip.prefix_length(net.mask) > Ip.prefix_length(best.mask)):
			best = net
	var on_wan: bool = wan.ip >= 0 and Ip.same_network(wan.ip, dest, wan.mask)
	if best != null and (not on_wan or Ip.prefix_length(best.mask) >= Ip.prefix_length(wan.mask)):
		return {"side": "lan", "net": best}
	if on_wan:
		return {"side": "wan", "net": null}
	return {"side": "default" if wan.ip >= 0 and device.wan_gateway >= 0 else "", "net": null}
