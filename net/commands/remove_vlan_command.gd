class_name RemoveVlanCommand
extends NetCommand
## Take a VLAN off a switch. On one with a page the ports that were in it go back to VLAN 1. On one that is typed to they stay where they are, and
## nothing gets through them.

var device_id: String = ""
var id: int = 0


func _init(device_id_value: String = "", id_value: int = 0) -> void:
	device_id = device_id_value.strip_edges()
	id = id_value


func type_name() -> String:
	return "remove_vlan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = int(data.get("id", 0))


func validate(sim: NetworkSim) -> Dictionary:
	var managed: Dictionary = sim.check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	if id == 1:
		return refuse("VLAN_ONE", sim.error_text("VLAN_ONE_FIXED" if Console.is_typed(sim, sim.dev(device_id)) else "VLAN_ONE_STAYS"), "id")
	if not sim.has_vlan(device_id, id):
		return refuse("UNKNOWN_VLAN", sim.error_text("UNKNOWN_VLAN", {"vlan": id, "device": sim.device_name(device_id)}), "id")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.remove_vlan(device_id, id)
	return {}
