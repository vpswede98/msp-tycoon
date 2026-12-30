class_name UndoUpdateCommand
extends NetCommand
## Take the last update off a computer again.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "undo_update"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PcCare.check_undo(sim, device_id)


func apply(sim: NetworkSim) -> Dictionary:
	return PcCare.undo(sim, device_id)
