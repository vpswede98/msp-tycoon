class_name RestartDeviceCommand
extends NetCommand
## Tell a switch to start again. One that forgets comes back with what was saved on it.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "restart_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return sim.check_managed(device_id)


func apply(sim: NetworkSim) -> Dictionary:
	Sites.restart_one(sim, device_id, sim.firm.day, sim.firm.clock)
	return {}
