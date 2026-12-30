class_name BuildDeskCommand
extends NetCommand
## One part of the desk in the premises is in its place, or all that is left of it when Jocke does the rest.

const ALL := "all"

var part: String = ""


func _init(part_value: String = ALL) -> void:
	part = part_value


func type_name() -> String:
	return "build_desk"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "part": part}


func read(data: Dictionary) -> void:
	part = str(data.get("part", ""))


func validate(sim: NetworkSim) -> Dictionary:
	var office: OfficeStep = sim.firm.office
	if sim.place != OutWork.OFFICE or not SiteTalk.present(sim.get_state()).has("jocke"):
		return refuse("NOBODY", sim.error_text("DESK_NOT_YET"))
	if office.desk_left.is_empty():
		return refuse("ALREADY_SO", sim.error_text("DESK_DONE"))
	if part == ALL:
		return accept()
	match office.why_not_part(part):
		"DONE":
			return refuse("ALREADY_SO", sim.error_text("DESK_ORDER"))
		"ORDER":
			return refuse("TOO_EARLY", sim.error_text("DESK_ORDER"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if part == ALL:
		sim.firm.office.desk_left.clear()
	else:
		sim.firm.office.desk_left.erase(part)
	return {}
