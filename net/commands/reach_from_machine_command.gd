class_name ReachFromMachineCommand
extends NetCommand
## See how far something that is sent from a machine on the server gets on its way to one of
## the firm's own PCs. It changes nothing. The reply has the way it took as "trace".

var machine_id: String = ""
var device_id: String = ""


func _init(machine: String = "", device: String = "") -> void:
	machine_id = machine
	device_id = device


func type_name() -> String:
	return "reach_from_machine"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "machine_id": machine_id, "device_id": device_id}


func read(data: Dictionary) -> void:
	machine_id = str(data.get("machine_id", ""))
	device_id = str(data.get("device_id", ""))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.hosting.machine(machine_id) == null:
		return refuse("UNKNOWN_MACHINE", sim.error_text("UNKNOWN_MACHINE"))
	if not sim.has_device(device_id) or sim.device_kind(device_id) != "pc" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": device_id}))
	if sim.port_address(device_id + "/eth0") < 0:
		return refuse("NO_IP", sim.error_text("PC_HAS_NO_ADDRESS", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"trace": sim.ping(machine_id, sim.port_address(device_id + "/eth0"))}
