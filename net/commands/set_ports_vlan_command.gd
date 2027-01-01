class_name SetPortsVlanCommand
extends NetCommand
## Say what several ports of a switch carry, all of them the same: what SetPortVlanCommand does for one. If it cannot be done to one of them it
## is done to none.

var device_id: String = ""
var ports: Array = []
var trunk: bool = false
var vlan: int = 1
var allowed: Array = []


func _init(device_id_value: String = "", ports_value: Array = [], trunk_value: bool = false, vlan_value: int = 1, allowed_value: Array = []) -> void:
	device_id = device_id_value.strip_edges()
	ports = ports_value.duplicate()
	trunk = trunk_value
	vlan = vlan_value
	allowed = allowed_value.duplicate()


func type_name() -> String:
	return "set_ports_vlan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "ports": ports.duplicate(), "trunk": trunk, "vlan": vlan, "allowed": allowed.duplicate()}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	ports = (data["ports"] as Array).duplicate() if data.get("ports", null) is Array else []
	trunk = bool(data.get("trunk", false))
	vlan = int(data.get("vlan", 1))
	allowed = (data["allowed"] as Array).duplicate() if data.get("allowed", null) is Array else []


func validate(sim: NetworkSim) -> Dictionary:
	var managed: Dictionary = sim.check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	if ports.is_empty():
		return refuse("UNKNOWN_PORT", sim.error_text("NO_PORTS"), "ports")
	# More than it has is no list of its ports, and is not gone through.
	for raw: Variant in ports.slice(0, sim.dev(device_id).port_order.size() + 1):
		if not raw is String:
			return refuse("UNKNOWN_PORT", sim.error_text("NO_PORTS"), "ports")
		var one: Dictionary = SetPortVlanCommand.new(device_id, str(raw), "trunk" if trunk else "access", vlan, allowed).validate(sim)
		if not bool(one["ok"]):
			return one
	if ports.size() > sim.dev(device_id).port_order.size():
		return refuse("UNKNOWN_PORT", sim.error_text("NO_PORTS"), "ports")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_ports_vlan(device_id, ports.map(func(port: String) -> String: return port.strip_edges()), trunk, vlan, SetPortVlanCommand.carried(vlan, allowed))
	return {}
