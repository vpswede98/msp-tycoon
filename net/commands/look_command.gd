class_name LookCommand
extends NetCommand
## Look closely at something in the place the player is in, so that it is on the drawing of it. It takes no time. At
## the sawmill the numbers on the cable can be read as well: "mark_office", "mark_shed" and "mark_saw". Then the reply has "metres".
## So can what was left in the shed: "old_cable", which has a number of its own, "old_lists" and "cat_bowl". Nothing depends on them.
## MillWork.LAST_LOG is the saw that was heard in the evening. It is written down with them, so that it is heard once.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "look"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place == MillWork.MILL and (_metres(sim) >= 0 or _in_the_shed(sim).has(device_id) or device_id == MillWork.LAST_LOG):
		return accept()
	if not sim.has_device(device_id) or not sim.place in WallSheets.VISITED:
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOTHING_TO_LOOK_AT"))
	if sim.site_of(device_id) != sim.place or not sim.is_present(device_id):
		return refuse("NOT_THERE", sim.error_text("NOT_THERE", {"device": sim.device_name(device_id), "place": Sites.called(sim, sim.site_of(device_id))}))
	if SiteTalk.is_shut_in(sim, device_id):
		return refuse("DOOR_SHUT", sim.error_text("DOOR_SHUT"))
	return accept()


## The number printed on the cable there, or -1 for anything else.
func _metres(sim: NetworkSim) -> int:
	var marks: Dictionary = sim.site_info(MillWork.MILL)["marks"]
	return int(marks.get(device_id, _in_the_shed(sim).get(device_id, -1)))


func _in_the_shed(sim: NetworkSim) -> Dictionary:
	return sim.site_info(MillWork.MILL)["in_the_shed"]


func apply(sim: NetworkSim) -> Dictionary:
	if sim.place == MillWork.MILL:
		sim.firm.mill.note("looked", device_id)
		if _metres(sim) >= 0:
			return {"metres": _metres(sim)}
		if _in_the_shed(sim).has(device_id) or device_id == MillWork.LAST_LOG:
			return {}
		if device_id == MillWork.SAW_PC:
			MillWork.note_list(sim)
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	var port: String = str(device.port_order[0]) if device.kind != "nat_router" else ""
	var ip: String = Ip.to_text((device.ports[port] as NetworkSim.SimPort).ip) if port != "" else Ip.to_text(device.nets[0].ip)
	if sim.place == OutWork.CLINIC:
		sim.firm.clinic.look_at(device_id, ip, sim.firm.day, sim.firm.clock)
		_read_the_list(sim, device)
	elif sim.place == SchoolDay.SITE:
		sim.firm.school.look_at(device_id, ip)
	return {"ip": ip, "dead": true} if device.dead else {"ip": ip}


## A router has a list of what it has lent. Whoever looks at it sees what those on the drawing have now. Only
## what is drawn already is corrected, and the day it was first looked at stays.
func _read_the_list(sim: NetworkSim, router: NetworkSim.SimDevice) -> void:
	for net: RouterNet in router.nets:
		for asker: String in net.leases:
			var drawn: Dictionary = sim.firm.clinic.looked.get(asker, {})
			var other: NetworkSim.SimDevice = sim.dev(asker)
			if drawn.is_empty() or other == null or other.kind == "nat_router" or not sim.is_present(asker):
				continue
			var now: int = (other.ports[str(other.port_order[0])] as NetworkSim.SimPort).ip
			if now == int(net.leases[asker]):
				sim.firm.clinic.look_at(asker, Ip.to_text(now), int(drawn["day"]), int(drawn["minutes"]))
