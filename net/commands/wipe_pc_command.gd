class_name WipePcCommand
extends NetCommand
## Take everything off a computer and install it again. It comes back as it was when it was new.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "wipe_pc"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return NightGuest.check_wipe(sim, device_id)


func apply(sim: NetworkSim) -> Dictionary:
	return NightGuest.wipe(sim, device_id)
