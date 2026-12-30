class_name PutBackCommand
extends NetCommand
## Put the patient records back on a computer, from one night of one copy.

var device_id: String = ""
var copy_id: int = -1
var night: int = -1


func _init(device_id_value: String = "", copy_id_value: int = -1, night_value: int = -1) -> void:
	device_id = device_id_value.strip_edges()
	copy_id = copy_id_value
	night = night_value


func type_name() -> String:
	return "put_back"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "copy_id": copy_id, "night": night}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	copy_id = int(data.get("copy_id", -1))
	night = int(data.get("night", -1))


func validate(sim: NetworkSim) -> Dictionary:
	return NightGuest.check_put_back(sim, device_id, copy_id, night)


func apply(sim: NetworkSim) -> Dictionary:
	return NightGuest.put_back(sim, device_id, copy_id, night)
