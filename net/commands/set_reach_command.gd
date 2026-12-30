class_name SetReachCommand
extends NetCommand
## Say whether one of a router's networks may start connections to another. Answers always
## come back.

var device_id: String = ""
var from_id: int = 0
var to_id: int = 0
var on: bool = false


func _init(device_id_value: String = "", from_id_value: int = 0, to_id_value: int = 0, on_value: bool = false) -> void:
	device_id = device_id_value.strip_edges()
	from_id = from_id_value
	to_id = to_id_value
	on = on_value


func type_name() -> String:
	return "set_reach"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "from_id": from_id, "to_id": to_id, "on": on}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	from_id = int(data.get("from_id", 0))
	to_id = int(data.get("to_id", 0))
	on = bool(data.get("on", false))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if not sim.has_net(device_id, from_id) or not sim.has_net(device_id, to_id):
		return refuse("UNKNOWN_NET", sim.error_text("UNKNOWN_NET"))
	if from_id == to_id:
		return refuse("SAME_NET", sim.error_text("REACH_SELF"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_reach(device_id, from_id, to_id, on)
	return {}
