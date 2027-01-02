class_name SetPortsShutCommand
extends NetCommand
## Shut ports of a switch that is typed to, or turn them on again. A port that is shut has its cable in and passes nothing on. If it cannot be done
## to one of them it is done to none.

var device_id: String = ""
var ports: Array = []
var shut: bool = true


func _init(device_id_value: String = "", ports_value: Array = [], shut_value: bool = true) -> void:
	device_id = device_id_value.strip_edges()
	ports = ports_value.duplicate()
	shut = shut_value


func type_name() -> String:
	return "set_ports_shut"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "ports": ports.duplicate(), "shut": shut}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	ports = (data["ports"] as Array).duplicate() if data.get("ports", null) is Array else []
	shut = bool(data.get("shut", true))


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "PORTS_STAY_ON")
	if not bool(there["ok"]):
		return there
	var typing: Dictionary = Console.check_typing(sim, device_id)
	if not bool(typing["ok"]):
		return typing
	# More than it has is no list of its ports, and is not gone through.
	if ports.is_empty() or ports.size() > sim.dev(device_id).port_order.size() or not ports.all(func(raw: Variant) -> bool: return raw is String):
		return refuse("UNKNOWN_PORT", sim.error_text("NO_PORTS"), "ports")
	for port: String in ports:
		if not sim.has_port(device_id + "/" + port):
			return refuse("UNKNOWN_PORT", sim.error_text("UNKNOWN_PORT", {"port": port}), "ports")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.shut_ports(device_id, ports, shut)
	return {}
