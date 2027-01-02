class_name LabNames
extends RefCounted
## What is said about a name that could not be looked up on a sheet: where the question stopped, and what is missing there. The network says what
## happened. This only finds the words, which are in data/lab.json under "names".

const CODES: PackedStringArray = ["NO_DNS_SERVER", "DNS_NO_ANSWER", "NAME_NOT_FOUND"]
## The story speaks of pings, and this was a question.
const NOT_A_PING: Dictionary = {"The ping": "The question", "the ping": "the question", "A ping": "A question", "a ping": "a question", "the address you pinged": "the address of the name server"}


## Give a failed lookup the words that lead on. result["look_up"] says which ones they are, and what goes into them.
static func lead_on(sim: LabSim, result: Dictionary) -> void:
	var found: Dictionary = _why(sim, result)
	if found.is_empty():
		return
	result["look_up"] = found
	result["plain"] = _say(found["kind"], "plain", found["values"])
	result["check"] = _say(found["kind"], "check", found["values"])
	if result["code"] == "DNS_NO_ANSWER" and result["cause"] == "NOT_A_NAME_SERVER" and (_words()[found["kind"]] as Dictionary).has("hop"):
		(result["forward"] as Array)[-1]["what"] = _say(found["kind"], "hop", found["values"])


static func _words() -> Dictionary:
	return LabSim.facts()["words_for"]["names"]


static func _say(kind: String, key: String, values: Dictionary) -> String:
	return DeviceNames.fill(str(_words()[kind][key]), values).strip_edges()


## {"kind", "values"}, or {} when the words of the network itself say it best.
static func _why(sim: LabSim, result: Dictionary) -> Dictionary:
	var device: NetworkSim.SimDevice = sim._dev(str(result["from"]))
	var code: String = result["code"]
	var last: Dictionary = (result["forward"] as Array)[-1] if not (result["forward"] as Array).is_empty() else {}
	var at: NetworkSim.SimDevice = sim._dev(str(last.get("device", "")))
	var values: Dictionary = {"from": device.name, "name": result["name"], "dns": Ip.to_text(device.dns), "at": at.name if at != null else "", "by": "", "now": "", "text": "",
			"plain": "", "check": "", "know": _who_knows(sim, str(result["name"]), at)}
	var lease: Dictionary = sim.lent.get(device.id, {})
	if not lease.is_empty():
		values["by"] = sim.lender_of(device.id)
		if int(lease.get("now", lease["dns"])) != int(lease["dns"]) and sim.kept_how(device.id) == LabLease.CHANGED:
			values["now"] = Ip.to_text(lease["now"])
			return {"kind": "again" if int(lease["now"]) >= 0 else "again_none", "values": values}
	if code == "NO_DNS_SERVER":
		return {"kind": "none" if lease.is_empty() else "none_lent", "values": values}
	if code == "NAME_NOT_FOUND":
		return {"kind": "unknown" if at != null and not at.outside else "unknown_outside", "values": values}
	match str(result["cause"]):
		"NOT_A_NAME_SERVER":
			if at.kind != "nat_router":
				return {"kind": "no_program" if sim.has_device(at.id) and sim.is_server(at.id) else "no_name_server", "values": values}
			var upstream: int = sim.name_server_of(at)
			if upstream >= 0:
				values["now"] = Ip.to_text(upstream)
				return {"kind": "only_tells", "values": values}
			return {"kind": "router_lent" if not lease.is_empty() else "router", "values": values}
		"NAME_SERVERS_IN_A_CIRCLE", "NAMES_ONLY_INSIDE":
			return {}
	return _stopped(sim, result, values)


## The question never got there, or the answer never got back. It is sent once more by itself, and then the network says why in its own words.
static func _stopped(sim: LabSim, result: Dictionary, values: Dictionary) -> Dictionary:
	var asker: String = result["from"]
	var address: int = Ip.parse(values["dns"])
	for hop: Dictionary in result["forward"]:
		if str(hop["key"]) == "router_asks":  # a router that asks for the others, and its own question is the one that stopped
			asker = hop["device"]
			address = sim.name_server_of(sim.dev(asker))
	var question: Dictionary = TraceWords._start_values(sim, asker, Ip.to_text(address))
	var again: Dictionary = TraceWords._blank_result(asker, Ip.to_text(address))
	var sent: Dictionary = sim._exchange(again, question, asker, address, "question", "answer")
	if str(sent["code"]) == "OK":
		return {}
	question = Routes.with_its_place(sim, asker, str(sent["fail_device"]), (again["forward"] as Array) + (again["back"] as Array), question)
	var place: NetworkSim.SimDevice = sim._dev(LabCheck.where(again))
	values["at"] = place.name if place != null else ""
	values["asker"] = sim._dev(asker).name
	values["dns"] = Ip.to_text(address)
	for key: String in ["plain", "check", "text"]:
		values[key] = _of_a_question(sim, str(sent["code"]), key, question, str(sent["variant"]))
	return {"kind": "stopped" if asker == str(result["from"]) else "stopped_router", "values": values}


static func _of_a_question(sim: LabSim, code: String, key: String, values: Dictionary, variant: String) -> String:
	var entry: Dictionary = sim._codes.get(code, {})
	var text: String = str(entry.get(key + "_" + variant, entry.get(key, "")))
	for word: String in NOT_A_PING:
		text = text.replace(word, NOT_A_PING[word])
	return DeviceNames.fill(text, values)


## A sentence about who else could be asked for this name.
static func _who_knows(sim: LabSim, called: String, but: NetworkSim.SimDevice) -> String:
	var line: String = "nobody"
	var values: Dictionary = {"name": called}
	for id: String in sim.serves:
		var server: NetworkSim.SimDevice = sim._dev(id)
		if server == null or server == but or not (sim.serves[id]["names"] as Dictionary).has(called.to_lower()) or LabCheck.address_of(sim, id) < 0:
			continue
		values.merge({"server": server.name, "address": Ip.to_text(LabCheck.address_of(sim, id))})
		return DeviceNames.fill(str(_words()["know"]), values)
	if Array(sim.ids()).any(func(id: String) -> bool: return sim.device_kind(id) == "fibrebox"):
		for id: String in sim._outside:
			var server: NetworkSim.SimDevice = sim._dev(id)
			if server != but and sim.is_name_server(server) and sim.address_at(server, called.to_lower()) >= 0:
				values["address"] = str(sim.firm.isp_value("dns"))
				return DeviceNames.fill(str(_words()["know_outside"]), values)
	if but != null and sim.is_name_server(but):
		return ""
	return DeviceNames.fill(str(_words()[line]), values)


## One line about how the address of a name was found, before it was used. "" when it was sent to an address, and when it was never found.
static func looked_up(sim: LabSim, result: Dictionary) -> String:
	if str(result.get("resolved", "")) == "" or result.has("lookup") or not sim.has_device(str(result["from"])):
		return ""
	var dns: int = sim.dev(str(result["from"])).dns
	var who: String = ""
	for id: String in sim.ids():
		for one: NetworkSim.SimDevice in [sim.dev(id)] + Array(sim.hosting.machines(id) if sim.device_kind(id) == "server" else []):
			if (one.ports.values() as Array).any(func(port: NetworkSim.SimPort) -> bool: return port.ip == dns) or one.nets.any(func(net: RouterNet) -> bool: return net.ip == dns):
				who = one.name
	return DeviceNames.fill(str(_words()["found" if who != "" else "found_outside"]), {"dns": Ip.to_text(dns), "who": who, "name": result["name"], "address": result["resolved"]})
