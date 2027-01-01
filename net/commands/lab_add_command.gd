class_name LabAddCommand
extends LabCommand
## Put something from the shelf in data/lab.json on the sheet. The reply has its id under "device".

var model: String = ""
var x: int = 0
var y: int = 0


func _init(model_value: String = "", x_value: int = 0, y_value: int = 0) -> void:
	model = model_value
	x = x_value
	y = y_value


func type_name() -> String:
	return "lab_add"


func to_dict() -> Dictionary:
	return {"type": type_name(), "model": model, "x": x, "y": y}


func read(data: Dictionary) -> void:
	model = str(data["model"])
	x = int(data["x"])
	y = int(data["y"])


func check(sheet: LabSim) -> Dictionary:
	if sheet.shelf_info(model).is_empty():
		return no(sheet, "LAB_UNKNOWN_MODEL", {}, "model")
	if sheet.room() < 1:
		return no(sheet, "LAB_FULL", {"max": sheet.limit()})
	return check_place(sheet, x, y)


func carry_out(sheet: LabSim) -> Dictionary:
	return {"device": sheet.put_out(model, x, y)}
