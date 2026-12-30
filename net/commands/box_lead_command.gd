class_name BoxLeadCommand
extends NetCommand
## Put the power lead of one of the sawmill's converters in the socket it reaches, or pull it out.

var device: String = ""
var on: bool = true


func _init(device_value: String = "", on_value: bool = true) -> void:
	device = device_value.strip_edges()
	on = on_value


func type_name() -> String:
	return "box_lead"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "on": on}


func read(data: Dictionary) -> void:
	device = str(data.get("device", "")).strip_edges()
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or not MillGlass.BOX_OF.values().has(device) or not sim.is_present(device):
		return refuse("NOT_THERE", sim.error_text("GLASS_NO_BOX"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.mill.glass["boxes"][device]["power"] = on
	sim._settle()
	return {}
