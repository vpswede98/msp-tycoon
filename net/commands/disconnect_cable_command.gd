class_name DisconnectCableCommand
extends NetCommand
## Pull a cable out. Both ends come loose and the cable is gone. The one over the sawmill's yard has its ends in two
## houses: `port` is the end that is pulled, and the other one stays in.

var cable_id: int = -1
var port: String = ""


func _init(id: int = -1, port_value: String = "") -> void:
	cable_id = id
	port = port_value.strip_edges()


func type_name() -> String:
	return "disconnect_cable"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "cable_id": cable_id}
	if port != "":
		out["port"] = port
	return out


func read(data: Dictionary) -> void:
	cable_id = int(data.get("cable_id", -1))
	port = str(data.get("port", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.has_cable(cable_id):
		return refuse("UNKNOWN_CABLE", sim.error_text("UNKNOWN_CABLE"))
	if sim.is_wireless(sim.cable_end(cable_id)):
		return refuse("WIRELESS", sim.error_text("WIRELESS_NO_CABLE"))
	if port != "" and (sim.port_at(port) == null or sim.port_at(port).cable_id != cable_id):
		return refuse("UNKNOWN_CABLE", sim.error_text("UNKNOWN_CABLE"), "port")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if port != "" and MillYard.is_over(sim, cable_id):
		MillYard.pull(sim, cable_id, port)
		return {}
	if port != "" and not RaceRoads.with_cable(sim, cable_id).is_empty():
		RaceRoads.pull(sim, RaceRoads.with_cable(sim, cable_id), port)
		return {}
	if cable_id == MillGlass.cable(sim):
		if port != "":
			MillGlass.pull(sim, port)
			return {}
		MillGlass.unplug_both(sim)
	sim.disconnect_cable(cable_id)
	return {}
