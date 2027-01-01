class_name LabTextCommand
extends LabCommand
## Words on the sheet. Id 0 writes new ones, and empty words take them away. The reply has the id under "text_id".

var id: int = 0
var text: String = ""
var x: int = 0
var y: int = 0


func _init(id_value: int = 0, text_value: String = "", x_value: int = 0, y_value: int = 0) -> void:
	id = id_value
	text = text_value.strip_edges()
	x = x_value
	y = y_value


func type_name() -> String:
	return "lab_text"


func to_dict() -> Dictionary:
	return {"type": type_name(), "id": id, "text": text, "x": x, "y": y}


func read(data: Dictionary) -> void:
	id = int(data["id"])
	text = str(data["text"]).strip_edges()
	x = int(data["x"])
	y = int(data["y"])


func check(sheet: LabSim) -> Dictionary:
	if id != 0 and not sheet.texts.has(id):
		return no(sheet, "LAB_UNKNOWN_TEXT", {}, "id")
	if text.is_empty():
		return accept() if id != 0 else no(sheet, "LAB_NOTHING", {}, "text")
	if text.length() > sheet.most("longest"):
		return no(sheet, "LAB_TEXT_LONG", {"max": sheet.most("longest")}, "text")
	if id == 0 and sheet.texts.size() >= sheet.most("most"):
		return no(sheet, "LAB_TEXTS_FULL", {"max": sheet.most("most")})
	return check_place(sheet, x, y)


func carry_out(sheet: LabSim) -> Dictionary:
	return {"text_id": sheet.write(id, text, x, y)}
