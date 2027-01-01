class_name SetVlanCommand
extends NetCommand
## Make a VLAN on a switch, or give one that is there another name. The name may be empty.

var device_id: String = ""
var id: int = 0
var name: String = ""


func _init(device_id_value: String = "", id_value: int = 0, name_value: String = "") -> void:
	device_id = device_id_value.strip_edges()
	id = id_value
	name = name_value.strip_edges()


func type_name() -> String:
	return "set_vlan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id, "name": name}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = int(data.get("id", 0))
	name = str(data.get("name", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var managed: Dictionary = sim.check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	var fits: Dictionary = sim.check_vlan(device_id, id, name)
	return fits if not bool(fits["ok"]) else Console.check_vlan_name(sim, device_id, id, name)


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_vlan(device_id, id, name)
	return {}
