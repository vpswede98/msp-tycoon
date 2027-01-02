class_name LabMoveCommand
extends LabCommand
## Move something to another place on the sheet. Its cables follow.

var device: String = ""
var x: int = 0
var y: int = 0


func _init(device_value: String = "", x_value: int = 0, y_value: int = 0) -> void:
	device = device_value
	x = x_value
	y = y_value


func type_name() -> String:
	return "lab_move"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "x": x, "y": y}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	x = int(data["x"])
	y = int(data["y"])


func check(sheet: LabSim) -> Dictionary:
	var there: Dictionary = check_there(sheet, device)
	return there if not bool(there["ok"]) else check_place(sheet, x, y)


func carry_out(sheet: LabSim) -> Dictionary:
	sheet.places[device] = Vector2i(x, y)
	return {}
