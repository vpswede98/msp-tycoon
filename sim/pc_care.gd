class_name PcCare
extends RefCounted
## Updates on a customer's or our own computer: whether there is one, whether it is installed and whether it still waits for a restart.
##
## An update is fetched over the network, so the computer has to get an answer from where updates come from, by its name. It counts when the
## computer has been restarted as well. Installing disturbs nobody. A restart does: what goes through that computer stops for a moment, and at the clinic that is
## the same as pulling a cable out without asking Birgitta. The first update changes nothing else on the computer. The second one, from the evening
## Care.FIX on, brings a firewall of its own that is switched on by the restart and lets nobody in.

const FROM: PackedStringArray = ["net"]


## A computer of ours or a customer's. Not a visitor's laptop, and nothing out on the internet.
static func can_have_updates(_sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	return device.kind == "pc" and not device.outside and device.id != NetworkSim.LAPTOP and not bool(device.info.get("theirs", false))


static func is_forbidden(device_id: String) -> bool:
	return device_id == XrayAlone.machine()


## How many updates there have been by now.
static func level(sim: NetworkSim) -> int:
	return safe() if sim.firm.care.has_come_to(Care.FIX) else 1


## With this many nobody gets in to a computer by its shared files alone.
static func safe() -> int:
	return int(Care.c2("updates")["safe"])


static func wants_update(sim: NetworkSim, device_id: String) -> bool:
	return sim.has_device(device_id) and sim.is_present(device_id) and can_have_updates(sim, sim.dev(device_id)) and not is_forbidden(device_id) and sim.dev(device_id).patch < level(sim)


## `want` is how many updates it takes. One that waits for its restart does not count yet, and those before it do.
static func is_up_to_date(sim: NetworkSim, device_id: String, want: int = 1) -> bool:
	return sim.has_device(device_id) and (sim.dev(device_id).patch > want or (sim.dev(device_id).patch == want and not sim.dev(device_id).restart))


## The yellow box lies over the last order in the saw house until the update is in and the computer has been restarted.
static func has_yellow_box(sim: NetworkSim) -> bool:
	return not sim.firm.errands.paper("care_mill").is_empty() and not is_up_to_date(sim, str(Care.value("updates")["machine"]))


static func check_install(sim: NetworkSim, device_id: String, from: String) -> Dictionary:
	var found: Dictionary = _check_computer(sim, device_id)
	if not bool(found["ok"]):
		return found
	if not FROM.has(from):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("UNKNOWN_LINE"), "from")
	var values: Dictionary = {"device": sim.device_name(device_id)}
	if sim.dev(device_id).patch >= level(sim):
		return NetCommand.refuse("ALREADY", sim.error_text("UPDATE_WAITS" if sim.dev(device_id).restart else "UPDATE_NONE", values))
	var tried: Dictionary = fetch(sim, device_id)
	if str(tried["code"]) != "OK":
		var off: Dictionary = _off_the_network(sim, device_id)
		if not off.is_empty():
			return off
		# As when the server's page can't be opened: the connection comes along, so that Why can show where it stopped.
		values.merge({"title": tried["title"], "check": tried["check"]})
		var out: Dictionary = NetCommand.refuse("NO_UPDATE_SERVER", sim.error_text("UPDATE_NOT_FETCHED", values))
		out["connect"] = tried
		return out
	return NetCommand.accept()


## Without a cable, or without an address, the computer has not even got to asking for a name. Then that is what is said, and what Why shows.
## {} when it is on the network.
static func _off_the_network(sim: NetworkSim, device_id: String) -> Dictionary:
	var facts: Dictionary = Care.value("updates")
	var tried: Dictionary = sim.connect_port(device_id, (sim.dev(str(facts["host"])).ports["eth0"] as NetworkSim.SimPort).ip, int(facts["port"]))
	var key: String = ""
	match str(tried["code"]):
		"NO_LINK" when str(tried["fail_device"]) == device_id:
			key = "UPDATE_NO_CABLE"
		"NO_IP", "NO_LEASE":
			key = "UPDATE_NO_ADDRESS"
		_:
			return {}
	var out: Dictionary = NetCommand.refuse("NO_UPDATE_SERVER", sim.error_text(key, {"device": sim.device_name(device_id)}))
	out["connect"] = tried
	return out


## The computer asks for its update, by name as it does by itself: a connection with the way it took.
## A small router can tell its computers to ask it about names and know nobody to ask itself, as the clinic's W4 does, and there is no field on
## its page where that could be put right. That is nobody's fault, so then the address is taken as known. A name server somebody has typed in has to be one.
static func fetch(sim: NetworkSim, device_id: String) -> Dictionary:
	var facts: Dictionary = Care.value("updates")
	var out: Dictionary = sim.connect_name(device_id, sim.device_name(str(facts["host"])), int(facts["port"]))
	if str(out.get("cause", "")) == "NOT_A_NAME_SERVER" and sim.dev(device_id).auto and sim.device_kind(str(out["fail_device"])) == "nat_router":
		return sim.connect_port(device_id, (sim.dev(str(facts["host"])).ports["eth0"] as NetworkSim.SimPort).ip, int(facts["port"]))
	return out


static func install(sim: NetworkSim, device_id: String, _from: String) -> Dictionary:
	sim.dev(device_id).patch = level(sim)
	sim.dev(device_id).restart = true
	if level(sim) == safe():
		UpdatePlan.note(sim, device_id, "waits_restart", sim.who)
	return {}


## Any computer that gets updates can be restarted, also when nothing waits for it.
static func check_restart(sim: NetworkSim, device_id: String) -> Dictionary:
	return _check_computer(sim, device_id)


## Returns {"cut": [ids]} when it stopped something at the clinic that nobody there had been told about, as GameHost.submit() has it.
static func restart(sim: NetworkSim, device_id: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	# Only the restart that finishes the update switches the firewall on. Whoever has switched it off keeps it off.
	if device.restart and device.patch == safe():
		device.guard = {"on": true, "open": []}
		UpdatePlan.note(sim, device_id, "done", sim.who)
	device.restart = false
	return _stopped_for_a_moment(sim, device_id)


static func _stopped_for_a_moment(sim: NetworkSim, device_id: String) -> Dictionary:
	var clinic: ClinicJob = sim.firm.clinic
	if sim.site_of(device_id) != OutWork.CLINIC or clinic.state == ClinicJob.NONE:
		return {}
	var stopped: Array[String] = used_by(sim, device_id)
	if stopped.is_empty():
		return {}
	if clinic.pause:
		clinic.paused_off = true
		return {}
	var told: Array = OutWork._cut_off(sim.firm, stopped, sim.firm.day, sim.firm.clock)
	# The computer is on again before anybody has got up from their chair.
	for entry: Dictionary in clinic.cut:
		if told.has(entry["thing"]) and int(entry["day"]) == sim.firm.day:
			entry["back"] = true
	return {"cut": told} if not told.is_empty() else {}


## What works at the clinic now and needs this computer to be on: what it does itself, and what others get from it.
static func used_by(sim: NetworkSim, device_id: String) -> Array[String]:
	var out: Array[String] = []
	var works: Array[String] = OutWork.works(sim)
	for need: Dictionary in sim.site_info(OutWork.CLINIC)["needs"] as Array:
		if works.has(str(need["id"])) and device_id in [str(need["from"]), str(need.get("to", ""))]:
			out.append(str(need["id"]))
	return out


# ---------------------------------------------------------------------------
# The computer's own firewall

## True for something a computer's firewall can be set to: see SimDevice.guard.
static func is_a_guard(value: Variant) -> bool:
	if not value is Dictionary or (value as Dictionary).size() != 2 or not (value as Dictionary).get("on", null) is bool or not (value as Dictionary).get("open", null) is Array:
		return false
	return (value["open"] as Array).all(func(one: Variant) -> bool:
		return one is Dictionary and (one as Dictionary).size() == 3 and (one as Dictionary).get("proto", null) in ["tcp", "udp"] and (one as Dictionary).get("port", null) is int \
				and int(one["port"]) >= 0 and int(one["port"]) <= NetworkSim.PORT_MAX and (one as Dictionary).get("from", null) is String \
				and (str(one["from"]) in ["any", "near"] or Ip.parse(str(one["from"])) >= 0))


## Why this computer does not let in a connection from `source`: {"variant", "values"} for the words, or {} when it does. With the variant "from" it lets
## in that port, and from somebody else.
static func guard_stops(device: NetworkSim.SimDevice, source: int, proto: String, port: int) -> Dictionary:
	if not bool(device.guard["on"]):
		return {}
	var own: NetworkSim.SimPort = device.ports[device.port_order[0]]
	var others := PackedStringArray()
	for one: Dictionary in device.guard["open"]:
		if str(one["proto"]) != proto or not int(one["port"]) in [0, port]:
			continue
		var from: String = str(one["from"])
		if from == "any" or (from == "near" and Ip.same_network(own.ip, source, own.mask)) or Ip.parse(from) == source:
			return {}
		others.append(Ip.range_text(own.ip, own.mask) if from == "near" else from)
	return {"variant": "from" if not others.is_empty() else "", "values": {"visitor": Ip.to_text(source), "allowed": " and ".join(others)}}


## It came with the second update, and it is there once the computer has been restarted.
static func has_guard(sim: NetworkSim, device_id: String) -> bool:
	return is_up_to_date(sim, device_id, safe())


## The lines as they are kept. A number that has been through JSON is whole again.
static func _lines(open: Array) -> Array:
	return ClinicJob.whole(open)


static func check_guard(sim: NetworkSim, device_id: String, on: bool, open: Array) -> Dictionary:
	var found: Dictionary = _check_computer(sim, device_id)
	if not bool(found["ok"]):
		return found
	if not has_guard(sim, device_id):
		return NetCommand.refuse("NO_FIREWALL", sim.error_text("GUARD_NOT_THERE", {"device": sim.device_name(device_id)}))
	var most: int = int(Care.c2("updates")["lines_max"])
	if open.size() > most:
		return NetCommand.refuse("LIST_FULL", sim.error_text("GUARD_FULL", {"max": most}), "open")
	if not is_a_guard({"on": on, "open": _lines(open)}):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("GUARD_LINE"), "open")
	return NetCommand.accept()


static func set_guard(sim: NetworkSim, device_id: String, on: bool, open: Array) -> Dictionary:
	var was_missed: bool = device_id == MillWork.OFFICE_PC and MillWork.off(sim).has(MillWork.ORDERS) and UpdatePlan.is_from_before(sim, device_id)
	sim.dev(device_id).guard = {"on": on, "open": _lines(open)}
	sim._site_found = {}
	if was_missed and not MillWork.off(sim).has(MillWork.ORDERS):
		sim.firm.note_seen(MillGuide.LET_IN)
	return {}


## The second update can be taken off again, and its firewall goes with it. The first one stays.
static func check_undo(sim: NetworkSim, device_id: String) -> Dictionary:
	var found: Dictionary = _check_computer(sim, device_id)
	if not bool(found["ok"]):
		return found
	if sim.dev(device_id).patch < safe():
		return NetCommand.refuse("NOTHING_THERE", sim.error_text("UPDATE_NOT_THERE", {"device": sim.device_name(device_id)}))
	return NetCommand.accept()


## The computer is restarted for it.
static func undo(sim: NetworkSim, device_id: String) -> Dictionary:
	var out: Dictionary = _stopped_for_a_moment(sim, device_id)
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	device.patch = safe() - 1
	device.restart = false
	device.guard = {"on": false, "open": []}
	sim._site_found = {}
	return out


static func _check_computer(sim: NetworkSim, device_id: String) -> Dictionary:
	if not sim.has_device(device_id) or not sim.is_present(device_id) or not can_have_updates(sim, sim.dev(device_id)) or not sim.firm.care.is_on():
		return NetCommand.refuse("UNKNOWN_DEVICE", sim.error_text("NO_UPDATE_HERE", {"device": sim.device_name(device_id) if sim.has_device(device_id) else "That"}))
	if is_forbidden(device_id):
		return NetCommand.refuse("NOT_ALLOWED", sim.error_text("NO_UPDATE_XRAY"))
	if NightGuest.is_off(sim, device_id):
		return NetCommand.refuse("NO_POWER", Care.c2_text("is_off", {"device": sim.device_name(device_id)}))
	return NetCommand.accept()
