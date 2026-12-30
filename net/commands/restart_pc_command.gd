class_name RestartPcCommand
extends NetCommand
## Restart a computer, which finishes an update.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "restart_pc"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PcCare.check_restart(sim, device_id)


func apply(sim: NetworkSim) -> Dictionary:
	return PcCare.restart(sim, device_id)
