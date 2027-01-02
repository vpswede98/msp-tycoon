class_name EmptyDeviceCommand
extends NetCommand
## Hold in the small button on the front of a switch until its lamps go out. It forgets whose it was, their password and all that was saved on
## it, and starts. It takes a hand and power, and no cable.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "empty_device"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "NO_SUCH_BUTTON")
	if not bool(there["ok"]):
		return there
	if not sim.has_power(device_id):
		return refuse("NO_POWER", sim.error_text("BUTTON_NO_POWER", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	Console.empty(sim, device_id)
	return {}
