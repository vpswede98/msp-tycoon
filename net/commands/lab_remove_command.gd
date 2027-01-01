class_name LabRemoveCommand
extends LabCommand
## Take something off the sheet, with its cables and everything it is set to.

var device: String = ""


func _init(device_value: String = "") -> void:
	device = device_value


func type_name() -> String:
	return "lab_remove"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device}


func read(data: Dictionary) -> void:
	device = str(data["device"])


func check(sheet: LabSim) -> Dictionary:
	return check_there(sheet, device)


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.take_off(device)
	return {}
