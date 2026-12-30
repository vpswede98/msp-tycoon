class_name SetMachinePowerCommand
extends NetCommand
## Start or stop a machine, through the page of the server it is on.

var machine_id: String = ""
var on: bool = false
## The PC the Server window is open on: PC-1, or the one in the firm's own premises.
var from_device: String = NetworkSim.SENDER


func _init(machine_id_value: String = "", on_value: bool = false, from_device_value: String = NetworkSim.SENDER) -> void:
	machine_id = machine_id_value.strip_edges()
	on = on_value
	from_device = from_device_value.strip_edges()


func type_name() -> String:
	return "set_machine_power"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "machine_id": machine_id, "on": on}
	if from_device != NetworkSim.SENDER:
		out["from_device"] = from_device
	return out


func read(data: Dictionary) -> void:
	machine_id = str(data.get("machine_id", "")).strip_edges()
	on = bool(data.get("on", false))
	from_device = str(data.get("from_device", NetworkSim.SENDER)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var host: String = sim.host_of(machine_id)
	var page: Dictionary = sim.check_server_page(from_device, host if host != "" else NetworkSim.SERVER)
	if not bool(page["ok"]):
		return page
	var machine: NetworkSim.SimDevice = sim.hosting.machine(machine_id)
	if machine == null:
		return refuse("UNKNOWN_MACHINE", sim.error_text("UNKNOWN_MACHINE"))
	if machine.on == on:
		var key: String = "MACHINE_ALREADY_ON" if on else "MACHINE_ALREADY_OFF"
		return refuse("ALREADY_SO", sim.error_text(key, {"name": machine.name}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_machine_power(machine_id, on)
	return {}
