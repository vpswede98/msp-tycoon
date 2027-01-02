class_name SetPortVlanCommand
extends NetCommand
## Say what a switch port carries. An access port is in one VLAN. A trunk carries those in
## `allowed` with a tag, and `vlan` without one. On a switch that is typed to they need not be there yet.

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
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if not Console.takes_vlan(sim, device, vlan):
		return _no_such(sim, vlan, "vlan")
	for raw: Variant in allowed:
		if NetworkSim._whole(raw) < 1:
			return refuse("BAD_VLAN", sim.error_text("BAD_PORT_VLANS"), "allowed")
		if not Console.takes_vlan(sim, device, int(raw)):
			return _no_such(sim, int(raw), "allowed")
	if carried(vlan, allowed).size() >= Console.room_for(sim, device):
		return refuse("TOO_MANY_VLANS", sim.error_text("TRUNK_FULL", {"device": sim.device_name(device_id), "max": Console.room_for(sim, device)}), "allowed")
	return accept()


func _no_such(sim: NetworkSim, id: int, field: String) -> Dictionary:
	if Console.is_typed(sim, sim.dev(device_id)):
		return refuse("BAD_VLAN", sim.error_text("BAD_VLAN", {"max": NetworkSim.VLAN_MAX}), field)
	return refuse("UNKNOWN_VLAN", sim.error_text("UNKNOWN_VLAN", {"vlan": id, "device": sim.device_name(device_id)}), field)


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_port_vlan(device_id + "/" + port, mode == "trunk", vlan, carried(vlan, allowed))
	return {}


## Each VLAN that goes with a tag, once, by number. The one without a tag is not one of them.
static func carried(without_tag: int, asked: Array) -> Array[int]:
	var out: Array[int] = []
	for raw: Variant in asked:
		if int(raw) != without_tag and not out.has(int(raw)):
			out.append(int(raw))
	out.sort()
	return out
