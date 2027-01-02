class_name SaveSettingsCommand
extends NetCommand
## Press Save on the page of a box that forgets its settings when the power goes, or type it to one that has no page. What it is
## set to now is what it comes back with.

var device_id: String = ""


func _init(device_id_value: String = "") -> void:
	device_id = device_id_value.strip_edges()


func type_name() -> String:
	return "save_settings"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": device_id}))
	if not Sites.forgets(sim, sim.dev(device_id)):
		return refuse("SAVES_ITSELF", sim.error_text("SAVES_ITSELF" if sim.device_kind(device_id) in ["nat_router", "switch"] else "NOTHING_TO_SAVE", {"device": sim.device_name(device_id)}))
	return Console.check_typing(sim, device_id)


func apply(sim: NetworkSim) -> Dictionary:
	Sites.keep_settings(sim.dev(device_id))
	return {}
