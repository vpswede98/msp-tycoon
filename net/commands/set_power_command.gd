class_name SetPowerCommand
extends NetCommand
## Press a server's power button. The machines on it stop and start with it.

var on: bool = false
var device_id: String = NetworkSim.SERVER


func _init(on_value: bool = false, device_value: String = NetworkSim.SERVER) -> void:
	on = on_value
	device_id = device_value.strip_edges()


func type_name() -> String:
	return "set_power"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "on": on}
	if device_id != NetworkSim.SERVER:
		out["device_id"] = device_id
	return out


func read(data: Dictionary) -> void:
	on = bool(data.get("on", false))
	device_id = str(data.get("device_id", NetworkSim.SERVER)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not Hosting.NICS.has(device_id) or not sim.is_present(device_id):
		return refuse("SERVER_NOT_HERE", sim.error_text(Checks.not_here_key(device_id)))
	if not sim.hosting.is_level(device_id):
		return refuse("NOT_LEVEL", sim.error_text("SERVER_CROOKED"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_power(on, device_id)
	return {}
