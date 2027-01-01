class_name ConnectCableCommand
extends NetCommand
## Plug a new patch cable between two free ports on two different devices.

var port_a: String = ""
var port_b: String = ""


func _init(a: String = "", b: String = "") -> void:
	port_a = a
	port_b = b


func type_name() -> String:
	return "connect_cable"


func to_dict() -> Dictionary:
	return {"type": type_name(), "port_a": port_a, "port_b": port_b}


func read(data: Dictionary) -> void:
	port_a = str(data.get("port_a", ""))
	port_b = str(data.get("port_b", ""))


func validate(sim: NetworkSim) -> Dictionary:
	for port_id: String in [port_a, port_b]:
		if not sim.has_port(port_id):
			return refuse("UNKNOWN_PORT", sim.error_text("UNKNOWN_PORT", {"port": port_id}))
	for port_id: String in [port_a, port_b]:
		if sim.is_wireless(port_id):
			return refuse("WIRELESS", sim.error_text("WIRELESS_NO_SOCKET", {"device": sim.device_name(sim.device_of(port_id))}))
	# Two wall sockets are far apart, and are both called the wall. A cable from a switch back to itself is a mistake that anybody can make, and on
	# a sheet in network mode it can be made whatever the story has come to.
	if port_a == port_b or (sim.device_of(port_a) == sim.device_of(port_b) and sim.device_kind(sim.device_of(port_a)) != "panel" \
			and not (sim.is_switch(sim.device_of(port_a)) and (sim is LabSim or Rings.is_open()))):
		return refuse("SAME_DEVICE", sim.error_text("SAME_DEVICE", {"device": sim.device_name(sim.device_of(port_a))}))
	for port_id: String in [port_a, port_b]:
		if sim.port_in_use(port_id):
			return refuse("PORT_IN_USE", sim.error_text("PORT_IN_USE", {"port": port_id}))
	if CableLength.medium(sim, port_a) != CableLength.medium(sim, port_b):
		return refuse("WRONG_PLUG", sim.error_text("WRONG_PLUG"))
	var why: String = MillYard.why_not(sim, port_a, port_b) + RaceRoads.why_not(sim, port_a, port_b)
	if why != "":
		return refuse(why, sim.error_text(why))
	return accept() if MillGlass.side_of(sim.device_of(port_a)) == "" or CableLength.medium(sim, port_a) == CableLength.COPPER or MillGlass.is_laid(sim) else refuse("GLASS_NOT_IN", sim.error_text("GLASS_NOT_IN"))


func apply(sim: NetworkSim) -> Dictionary:
	return {"cable_id": sim.connect_cable(port_a, port_b)}
