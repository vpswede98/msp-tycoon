class_name SetReachPortsCommand
extends NetCommand
## Let only some ports through from one of a router's networks to another. [] takes it away again.

var device_id: String = ""
var from_id: int = 0
var to_id: int = 0
var ports: Array = []


func _init(device_id_value: String = "", from_id_value: int = 0, to_id_value: int = 0, ports_value: Array = []) -> void:
	device_id = device_id_value.strip_edges()
	from_id = from_id_value
	to_id = to_id_value
	ports = ports_value.duplicate(true)


func type_name() -> String:
	return "set_reach_ports"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "from_id": from_id, "to_id": to_id, "ports": ports.duplicate(true)}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	from_id = int(data.get("from_id", 0))
	to_id = int(data.get("to_id", 0))
	ports = (data.get("ports", []) as Array).duplicate(true)


func validate(sim: NetworkSim) -> Dictionary:
	return ReachPorts.check(sim, device_id, from_id, to_id, ports)


func apply(sim: NetworkSim) -> Dictionary:
	return ReachPorts.apply(sim, device_id, from_id, to_id, ports)
