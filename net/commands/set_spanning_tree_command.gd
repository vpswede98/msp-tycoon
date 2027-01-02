class_name SetSpanningTreeCommand
extends NetCommand
## Turn spanning tree on or off in one VLAN of a switch. The VLAN need not be there yet: what is set so counts from when it is.

var device_id: String = ""
var vlan: int = 0
var on: bool = true


func _init(device_id_value: String = "", vlan_value: int = 0, on_value: bool = true) -> void:
	device_id = device_id_value.strip_edges()
	vlan = vlan_value
	on = on_value


func type_name() -> String:
	return "set_spanning_tree"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "vlan": vlan, "on": on}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	vlan = int(data.get("vlan", 0))
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	var managed: Dictionary = sim.check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	if vlan < 1 or vlan > NetworkSim.VLAN_MAX:
		return refuse("BAD_VLAN", sim.error_text("BAD_VLAN", {"max": NetworkSim.VLAN_MAX}), "vlan")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var off: Array[int] = sim.dev(device_id).stp_off
	off.erase(vlan)
	if not on:
		off.append(vlan)
		off.sort()
	return {}
