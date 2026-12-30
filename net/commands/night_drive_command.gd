class_name NightDriveCommand
extends NetCommand
## Drive somewhere on the night somebody calls from the clinic: there, or from there when it is over.

var to: String = ""


func _init(to_value: String = "") -> void:
	to = to_value.strip_edges()


func type_name() -> String:
	return "night_drive"


func to_dict() -> Dictionary:
	return {"type": type_name(), "to": to}


func read(data: Dictionary) -> void:
	to = str(data.get("to", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return NightGuest.check_drive(sim, to)


func apply(sim: NetworkSim) -> Dictionary:
	return NightGuest.drive(sim, to)
