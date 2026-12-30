class_name SetNatCommand
extends NetCommand
## Switch address translation on the new router on or off.

var device_id: String = ""
var on: bool = true


func _init(device: String = "", nat_on: bool = true) -> void:
	device_id = device
	on = nat_on


func type_name() -> String:
	return "set_nat"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "on": on}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", ""))
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_nat(device_id, on)
	return {}
