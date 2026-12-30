class_name SetPortVlanCommand
extends NetCommand
## Say what a switch port carries. An access port is in one VLAN. A trunk carries those in
## `allowed` with a tag, and `vlan` without one.

var device_id: String = ""
var port: String = ""
var mode: String = "access"
var vlan: int = 1
var allowed: Array = []


func _init(device_id_value: String = "", port_value: String = "", mode_value: String = "access",
		vlan_value: int = 1, allowed_value: Array = []) -> void:
	device_id = device_id_value.strip_edges()
	port = port_value.strip_edges()
	mode = mode_value.strip_edges()
	vlan = vlan_value
	allowed = allowed_value.duplicate()


func type_name() -> String:
	return "set_port_vlan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "port": port, "mode": mode, "vlan": vlan, "allowed": allowed.duplicate()}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	port = str(data.get("port", "")).strip_edges()
	mode = str(data.get("mode", "")).strip_edges()
	vlan = int(data.get("vlan", 1))
	allowed = (data["allowed"] as Array).duplicate() if data.get("allowed", null) is Array else []


func validate(sim: NetworkSim) -> Dictionary:
	var managed: Dictionary = sim.check_managed(device_id)
	if not bool(managed["ok"]):
		return managed
	if not sim.has_port(device_id + "/" + port):
		return refuse("UNKNOWN_PORT", sim.error_text("UNKNOWN_PORT", {"port": port}), "port")
	if not mode in ["access", "trunk"]:
		return refuse("BAD_MODE", sim.error_text("BAD_PORT_MODE"), "mode")
	if not sim.has_vlan(device_id, vlan):
		return refuse("UNKNOWN_VLAN", sim.error_text("UNKNOWN_VLAN", {"vlan": vlan, "device": sim.device_name(device_id)}), "vlan")
	for raw: Variant in allowed:
		if NetworkSim._whole(raw) < 1:
			return refuse("BAD_VLAN", sim.error_text("BAD_PORT_VLANS"), "allowed")
		if not sim.has_vlan(device_id, int(raw)):
			return refuse("UNKNOWN_VLAN", sim.error_text("UNKNOWN_VLAN", {"vlan": int(raw), "device": sim.device_name(device_id)}), "allowed")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var carried: Array[int] = []
	for raw: Variant in allowed:
		if int(raw) != vlan and not carried.has(int(raw)):
			carried.append(int(raw))
	carried.sort()
	sim.set_port_vlan(device_id + "/" + port, mode == "trunk", vlan, carried)
	return {}
