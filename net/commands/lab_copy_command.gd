class_name LabCopyCommand
extends LabCommand
## Put out the same things once more, this far to the side of the first ones: with all that they are set to, and with the cables that go between
## them. The reply has the new ids under "devices", {old id: new id}.

var devices: Array = []
var dx: int = 0
var dy: int = 0


func _init(devices_value: Array = [], dx_value: int = 0, dy_value: int = 0) -> void:
	devices = devices_value.duplicate()
	dx = dx_value
	dy = dy_value


func type_name() -> String:
	return "lab_copy"


func to_dict() -> Dictionary:
	return {"type": type_name(), "devices": devices.duplicate(), "dx": dx, "dy": dy}


func read(data: Dictionary) -> void:
	devices = (data["devices"] as Array).duplicate()
	dx = int(data["dx"])
	dy = int(data["dy"])


func check(sheet: LabSim) -> Dictionary:
	if devices.is_empty():
		return no(sheet, "LAB_NOTHING", {}, "devices")
	if devices.size() > sheet.room():
		return no(sheet, "LAB_FULL", {"max": sheet.limit()})
	var seen: Dictionary = {}
	for one: Variant in devices:
		if not one is String or seen.has(one) or not sheet.has_device(str(one)):
			return no(sheet, "LAB_UNKNOWN_DEVICE", {}, "devices")
		seen[one] = true
		var at: Vector2i = sheet.places[one] + Vector2i(dx, dy)
		if not sheet.is_on_sheet(at.x, at.y):
			return no(sheet, "LAB_OFF_SHEET")
	return accept()


func carry_out(sheet: LabSim) -> Dictionary:
	return {"devices": sheet.copy(devices, Vector2i(dx, dy))}
