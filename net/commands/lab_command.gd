class_name LabCommand
extends NetCommand
## Base for what is done to the sheet in network mode. In the story none of these does anything: there is no sheet.

func takes_time() -> bool:
	return false


## The sheet, or null in the story.
static func sheet_of(sim: NetworkSim) -> LabSim:
	return sim as LabSim


func validate(sim: NetworkSim) -> Dictionary:
	if not sim is LabSim:
		return refuse("UNKNOWN_COMMAND", sim.error_text("UNKNOWN_COMMAND"))
	return check(sim as LabSim)


func apply(sim: NetworkSim) -> Dictionary:
	return carry_out(sim as LabSim)


## What validate() and apply() are for the others.
func check(_sheet: LabSim) -> Dictionary:
	return accept()


func carry_out(_sheet: LabSim) -> Dictionary:
	return {}


static func no(sheet: LabSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return refuse(code, sheet.error_text(code, values), field)


static func check_place(sheet: LabSim, x: int, y: int) -> Dictionary:
	return accept() if sheet.is_on_sheet(x, y) else no(sheet, "LAB_OFF_SHEET")


static func check_there(sheet: LabSim, device: String) -> Dictionary:
	return accept() if sheet.has_device(device) else no(sheet, "LAB_UNKNOWN_DEVICE")
