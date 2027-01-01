class_name SetNameCommand
extends NetCommand
## Give a switch the name that its prompt says. See Console.is_name() for what one can be.

var device_id: String = ""
var name: String = ""


func _init(device_id_value: String = "", name_value: String = "") -> void:
	device_id = device_id_value.strip_edges()
	name = name_value.strip_edges()


func type_name() -> String:
	return "set_name"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "name": name}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	name = str(data.get("name", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return sim.check_name(device_id, name)


func apply(sim: NetworkSim) -> Dictionary:
	sim.give_name(device_id, name)
	return {}
