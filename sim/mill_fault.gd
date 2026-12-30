class_name MillFault
extends RefCounted
## What stands in the way of the first thing that does not work at the sawmill, for what Jocke says about it. A plug that
## hangs loose is there for everybody to see, so it is said at once. A broken box, or an address two devices have, has to
## be found, and it has been found when a ping has failed because of it, whichever computer it was sent from and whatever it was sent to.

## Everything Jocke can say about a loose end, as ids under "loose" in data/site_steps.json.
const LOOSE: PackedStringArray = ["office_pc", "line", "office_router", "saw_pc", "saw_pc_fibre", "shed", "shed_half", "office_end", "mc1_office", "mc1_saw", "fibre"]


## What stands in the way of the first need that is off. {} when everything works, or {"need", "loose": an id from LOOSE or "", "dead": the broken one or "", "key": what it is
## remembered by, "title", "check", "known", and "code", "device" and "twins" as in the try}.
static func of(sim: NetworkSim) -> Dictionary:
	var off: Array[String] = MillWork.off(sim)
	if off.is_empty():
		return {}
	return about(sim, MillWork.INTERNET if off.has(MillWork.INTERNET) else MillWork.ORDERS)


static func about(sim: NetworkSim, need: String) -> Dictionary:
	var way: Dictionary = MillWork.trace(sim, need)
	var loose: String = _loose_to_the_internet(sim) if need == MillWork.INTERNET else _loose_over_the_yard(sim)
	var dead: String = _dead_on(sim, way)
	for box: String in MillWork.POST:
		if loose.begins_with("shed") and sim.is_present(box) and sim.dev(box).dead:
			# The plugs have been pulled out of what is broken. That is what is wrong.
			loose = ""
			dead = box
	var key: String = "%s:%s:%s:%s" % [need, way["code"], way["fail_device"], way["fail_port"]]
	return {"need": need, "loose": loose, "dead": dead, "key": key, "title": way["title"], "check": way["check"], "code": way["code"], "device": way["fail_device"], "twins": way["dup_devices"],
			"known": loose != "" or (sim.firm.mill.looked.has(dead) if dead != "" else sim.firm.mill.found.has(key))}


## The broken one that a try ended in, or "".
static func _dead_on(sim: NetworkSim, way: Dictionary) -> String:
	var ids: Array = [str(way["fail_device"])]
	for hop: Dictionary in (way["forward"] as Array) + (way["back"] as Array):
		ids.append(str(hop["device"]))
	for id: String in ids:
		if sim.has_device(id) and sim.dev(id).dead:
			return id
	return ""


## The plugs have been pulled out of what is broken, so the player knows about it.
static func note_emptied(sim: NetworkSim) -> void:
	for box: String in MillWork.POST:
		if sim.is_present(box) and sim.dev(box).dead and not sim.device_in_use(box):
			sim.firm.mill.note("looked", box)


## A ping that failed has shown what is wrong, when it was about the same thing: about the saw house or about the way out.
static func note_ping(sim: NetworkSim, result: Dictionary) -> void:
	if sim.place != MillWork.MILL or str(result["code"]) == "OK":
		return
	var broken: String = _dead_on(sim, result)
	if broken != "":
		sim.firm.mill.note("looked", broken)
	var saw: String = Ip.to_text(sim.port_address(MillWork.SAW_PC + "/eth0"))
	var is_about_saw: bool = str(result["from"]) == MillWork.SAW_PC or str(result["target"]) == saw
	for need: String in MillWork.off(sim):
		var fault: Dictionary = about(sim, need)
		var is_same: bool = str(result["code"]) == str(fault["code"]) and (str(result["fail_device"]) == str(fault["device"]) or result["dup_devices"] == fault["twins"])
		# One of two with the same address gets nowhere, whatever it is after.
		is_same = is_same or (fault["twins"] as Array).has(str(result["from"]))
		# The saw house gets everything through the office, so from there it can be either of them.
		if not is_same and (need == MillWork.ORDERS) != is_about_saw and not (is_about_saw and bool(result["internet"])):
			continue
		if str(fault["dead"]) != "":
			sim.firm.mill.note("looked", str(fault["dead"]))
		else:
			sim.firm.mill.note("found", str(fault["key"]))


# ---------------------------------------------------------------------------
# What hangs loose

static func _peer(sim: NetworkSim, port_id: String) -> String:
	return sim.peer_of(port_id) if sim.has_port(port_id) else ""


## Everything that hangs together with a device, through switches, routers and what is broken: only the plugs count here.
static func _together(sim: NetworkSim, from: String) -> Array[String]:
	var out: Array[String] = [from]
	var at: int = 0
	while at < out.size():
		var device: NetworkSim.SimDevice = sim.dev(out[at])
		at += 1
		for port_name: String in device.port_order:
			var peer: String = _peer(sim, device.id + "/" + port_name)
			if peer != "" and not out.has(sim.device_of(peer)):
				out.append(sim.device_of(peer))
	return out


static func _loose_to_the_internet(sim: NetworkSim) -> String:
	if _peer(sim, "m_pc/eth0") == "":
		return "office_pc"
	if _peer(sim, "m_router/wan") != "m_fibre/lan":
		return "line"
	return "" if _together(sim, "m_pc").has("m_router") else "office_router"


static func _loose_over_the_yard(sim: NetworkSim) -> String:
	if _peer(sim, "m_pc/eth0") == "":
		return "office_pc"
	var from_saw: Array[String] = _together(sim, MillWork.SAW_PC)
	if from_saw.has(MillWork.OFFICE_PC):
		return ""
	if sim.is_present("m_fs") and _peer(sim, "m_fs/fibre") + _peer(sim, "m_fs/lan") + _peer(sim, "m_fo/lan") != "":
		# They have begun with the fibre.
		if _peer(sim, "m_fs/fibre") == "":
			return "fibre"
		if not from_saw.has("m_fs"):
			return "saw_pc_fibre" if _peer(sim, MillWork.SAW_PC + "/eth0") == "" and str(sim.firm.mill.yard["saw"]) == "" else "mc1_saw"
		return "mc1_office"
	var yard: Dictionary = sim.firm.mill.yard
	if MillYard.is_cut_through(sim):
		var halves: Array = [MillYard.OFFICE, MillYard.SAW].filter(func(side: String) -> bool: return MillYard.between(sim, MillYard.SHED, side) >= 0)
		if halves.size() < 2 and str(yard["office"]) != "" and str(yard["saw"]) != "":
			return "shed" if halves.is_empty() else "shed_half"
	if str(yard["saw"]) == "" and _peer(sim, MillWork.SAW_PC + "/eth0") == "":
		return "saw_pc"
	if str(yard["office"]) == "" and MillYard.between(sim, MillYard.OFFICE, MillYard.SAW) < 0 and MillYard.between(sim, MillYard.OFFICE, MillYard.SHED) < 0:
		return "office_end"
	return "shed" if MillYard.is_cut_through(sim) and str(yard["office"]) + str(yard["saw"]) != "" and MillYard.between(sim, MillYard.SHED, MillYard.SAW) < 0 else ""
