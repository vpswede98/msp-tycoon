class_name SetGuardCommand
extends NetCommand
## Set a computer's own firewall: on or off, and the whole list of what it lets in, as in SimDevice.guard.

var device_id: String = ""
var on: bool = false
var open: Array = []


func _init(device_id_value: String = "", on_value: bool = false, open_value: Array = []) -> void:
	device_id = device_id_value.strip_edges()
	on = on_value
	open = open_value.duplicate(true)


func type_name() -> String:
	return "set_guard"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "on": on, "open": open.duplicate(true)}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	on = bool(data.get("on", false))
	open = (data.get("open", []) as Array).duplicate(true)


func validate(sim: NetworkSim) -> Dictionary:
	return PcCare.check_guard(sim, device_id, on, open)


func apply(sim: NetworkSim) -> Dictionary:
	return PcCare.set_guard(sim, device_id, on, open)
