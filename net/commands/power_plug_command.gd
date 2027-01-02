class_name PowerPlugCommand
extends NetCommand
## Put the plug of the second-hand switch in the wall socket, or pull it out. What nobody saved on it is gone when it is pulled.

var device_id: String = ""
var on: bool = true


func _init(device_id_value: String = "", on_value: bool = true) -> void:
	device_id = device_id_value.strip_edges()
	on = on_value


func type_name() -> String:
	return "power_plug"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "on": on}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = Console.check_by_hand(sim, device_id, "PLUG_STAYS")
	if not bool(there["ok"]):
		return there
	if sim.dev(device_id).plugged == on:
		return refuse("ALREADY_SO", sim.error_text("PLUG_IS_IN" if on else "PLUG_IS_OUT", {"device": sim.device_name(device_id)}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	Console.set_plug(sim, device_id, on)
	return {}
