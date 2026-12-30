class_name PinSheetCommand
extends NetCommand
## Put the drawing of a customer's network up on the wall by the desk, out of the pocket it came back in.

var sheet: String = ""


func _init(sheet_value: String = "") -> void:
	sheet = sheet_value.strip_edges()


func type_name() -> String:
	return "pin_sheet"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "sheet": sheet}


func read(data: Dictionary) -> void:
	sheet = str(data.get("sheet", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return accept() if WallSheets.can_pin(sim, sheet) else refuse("NO_SUCH_SHEET", sim.error_text("NO_SUCH_SHEET"), "sheet")


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.pocket.erase(sheet)
	return {}
