class_name LastTry
extends RefCounted
## The last ping or connection the player sent that did not get there. As long as it would still stop at the same place for the
## same reason, the player knows what is wrong, and nobody asks them to find it out. What they have changed since does not matter.


static func note(sim: NetworkSim, result: Dictionary, port: int = 0, proto: String = "") -> void:
	var target: String = str(result["resolved"]) if str(result["resolved"]) != "" else str(result["target"])
	if Ip.parse(target) < 0:
		return  # a name nobody could look up leads to no place
	var last: Dictionary = sim.firm.last_try
	if str(result["code"]) != "OK":
		sim.firm.last_try = {"from": str(result["from"]), "to": target, "port": port, "proto": proto, "code": str(result["code"]), "device": str(result["fail_device"]),
				"title": str(result["title"]), "check": str(result["check"])}
	elif not last.is_empty() and [last["from"], last["to"], last["port"]] == [str(result["from"]), target, port]:
		sim.firm.last_try = {}


## {"site", "title", "check"} for what the player knows is wrong where they are now, or {}: a plug that hangs loose, which can be seen, or what their
## last try stopped at. It has to be what stands in the way there. A try at an address nobody has shows nothing.
static func known(sim: NetworkSim) -> Dictionary:
	if sim.place == OutWork.CLINIC:
		for need: Dictionary in _off_at_clinic(sim):
			var loose: Dictionary = LooseEnds.at_clinic(sim, need)
			if not loose.is_empty():
				return loose.merged({"site": OutWork.CLINIC})
	var last: Dictionary = sim.firm.last_try
	if last.is_empty() or not sim.is_present(str(last["from"])):
		return {}
	var now: Dictionary = _again(sim, last)
	if str(now["code"]) != str(last["code"]) or str(now["fail_device"]) != str(last["device"]):
		return {}
	var site: String = sim.site_of(str(last["from"]))
	if site == OutWork.OFFICE:
		return {"site": site, "title": now["title"], "check": now["check"]} if int(last["port"]) > 0 and sim.own_addresses().has(Ip.parse(str(last["to"]))) else {}
	for way: Dictionary in _ways(sim, site):
		var is_same: bool = str(way["code"]) == str(now["code"]) or _is_somewhere(sim, Ip.parse(str(last["to"])))
		if str(way["fail_device"]) == str(now["fail_device"]) and is_same or not (now["dup_devices"] as Array).is_empty() and now["dup_devices"] == way["dup_devices"]:
			return {"site": site, "title": way["title"], "check": way["check"]}
	return {}


static func _off_at_clinic(sim: NetworkSim) -> Array:
	var facts: Dictionary = sim.site_info(OutWork.CLINIC)
	var works: Array[String] = OutWork.works(sim)
	return (facts["needs"] as Array).filter(func(need: Dictionary) -> bool: return str(need["from"]) != str(facts["guest"]) and not works.has(str(need["id"])))


## What stops the things that do not work there.
static func _ways(sim: NetworkSim, site: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if site == OutWork.CLINIC:
		for need: Dictionary in _off_at_clinic(sim):
			out.append(SiteCheck.trace(sim, site, str(need["id"])))
	elif site == NetworkSim.GARAGE:
		for customer: String in sim.firm.customers.ids():
			var stopped: Dictionary = Tries.stopped_at_door(sim, customer) if sim.firm.night_call.is_on() else {}
			if not stopped.is_empty():
				out.append(stopped)
	return out


static func _is_somewhere(sim: NetworkSim, address: int) -> bool:
	for id: String in sim._devices.keys() + sim._outside.keys():
		if Walk._owns(sim, sim._dev(id), address):
			return true
	return false


## The same thing once more. Nobody has sent it, so nothing is noted about it.
static func _again(sim: NetworkSim, last: Dictionary) -> Dictionary:
	var from: String = str(last["from"])
	if int(last["port"]) > 0:
		return sim.connect_port(from, Ip.parse(str(last["to"])), int(last["port"]), str(last["proto"]))
	var result: Dictionary = sim._blank_result(from, str(last["to"]))
	var sent: Dictionary = sim._exchange(result, sim._start_values(from, str(last["to"])), from, Ip.parse(str(last["to"])), "ping", "reply")
	return sent.merged({"dup_devices": result["dup_devices"]})


## What stands in a save, or {} for one that has none or that cannot be read.
static func read(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).has_all(["from", "to", "port", "proto", "code", "device", "title", "check"]):
		return {}
	var out: Dictionary = {}
	for key: String in ["from", "to", "proto", "code", "device", "title", "check"]:
		out[key] = str(raw[key])
	out["port"] = int(raw["port"]) if raw["port"] is int or raw["port"] is float else 0
	return out if Ip.parse(str(out["to"])) >= 0 else {}
