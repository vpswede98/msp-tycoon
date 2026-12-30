class_name PcPowerCommand
extends NetCommand
## Switch a computer at the clinic off or on, by its own button. Only on the night somebody calls from there.

var device_id: String = ""
var on: bool = false


func _init(device_id_value: String = "", on_value: bool = false) -> void:
	device_id = device_id_value.strip_edges()
	on = on_value


func type_name() -> String:
	return "pc_power"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "on": on}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	on = bool(data.get("on", false))


func validate(sim: NetworkSim) -> Dictionary:
	return NightGuest.check_power(sim, device_id, on)


func apply(sim: NetworkSim) -> Dictionary:
	return NightGuest.set_power(sim, device_id, on)
