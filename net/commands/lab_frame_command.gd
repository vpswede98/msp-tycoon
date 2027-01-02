class_name LabFrameCommand
extends LabCommand
## A ring round a group, with a name on it. Id 0 draws a new one, and a width of 0 takes it away. The reply has the id under "frame_id".

var id: int = 0
var name: String = ""
var x: int = 0
var y: int = 0
var w: int = 0
var h: int = 0


func _init(id_value: int = 0, name_value: String = "", x_value: int = 0, y_value: int = 0, w_value: int = 0, h_value: int = 0) -> void:
	id = id_value
	name = name_value.strip_edges()
	x = x_value
	y = y_value
	w = w_value
	h = h_value


func type_name() -> String:
	return "lab_frame"


func to_dict() -> Dictionary:
	return {"type": type_name(), "id": id, "name": name, "x": x, "y": y, "w": w, "h": h}


func read(data: Dictionary) -> void:
	id = int(data["id"])
	name = str(data["name"]).strip_edges()
	x = int(data["x"])
	y = int(data["y"])
	w = int(data["w"])
	h = int(data["h"])


func check(sheet: LabSim) -> Dictionary:
	if id != 0 and not sheet.frames.has(id):
		return no(sheet, "LAB_UNKNOWN_FRAME", {}, "id")
	if w == 0:
		return accept() if id != 0 else no(sheet, "LAB_NOTHING", {}, "w")
	if name.length() > sheet.most("longest"):
		return no(sheet, "LAB_TEXT_LONG", {"max": sheet.most("longest")}, "name")
	if id == 0 and sheet.frames.size() >= sheet.most("frames"):
		return no(sheet, "LAB_FRAMES_FULL", {"max": sheet.most("frames")})
	if w < 0 or h <= 0:
		return no(sheet, "LAB_OFF_SHEET")
	var corner: Dictionary = check_place(sheet, x, y)
	return corner if not bool(corner["ok"]) else check_place(sheet, x + w, y + h)


func carry_out(sheet: LabSim) -> Dictionary:
	return {"frame_id": sheet.ring(id, name, Rect2i(x, y, w, h))}
