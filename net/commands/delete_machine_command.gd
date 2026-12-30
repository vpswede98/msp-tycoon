class_name DeleteMachineCommand
extends NetCommand
## Delete a stopped machine. Its memory and disk are free again and what was on it is gone.

var machine_id: String = ""
## The PC the Server window is open on: PC-1, or the one in the firm's own premises.
var from_device: String = NetworkSim.SENDER


func _init(machine_id_value: String = "", from_device_value: String = NetworkSim.SENDER) -> void:
	machine_id = machine_id_value.strip_edges()
	from_device = from_device_value.strip_edges()


func type_name() -> String:
	return "delete_machine"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "machine_id": machine_id}
	if from_device != NetworkSim.SENDER:
		out["from_device"] = from_device
	return out


func read(data: Dictionary) -> void:
	machine_id = str(data.get("machine_id", "")).strip_edges()
	from_device = str(data.get("from_device", NetworkSim.SENDER)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var host: String = sim.host_of(machine_id)
	var page: Dictionary = sim.check_server_page(from_device, host if host != "" else NetworkSim.SERVER)
	if not bool(page["ok"]):
		return page
	var machine: NetworkSim.SimDevice = sim.hosting.machine(machine_id)
	if machine == null:
		return refuse("UNKNOWN_MACHINE", sim.error_text("UNKNOWN_MACHINE"))
	if machine.on:
		return refuse("MACHINE_RUNNING", sim.error_text("MACHINE_RUNNING_DELETE", {"name": machine.name}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.delete_machine(machine_id)
	return {}
