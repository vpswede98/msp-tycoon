class_name SetDeskCommand
extends NetCommand
## Say where the desk goes in the premises. Jocke puts it there with the computer on it, and it stays.
## With `by_hand` the two of them put it together, part by part: see BuildDeskCommand.

var where: String = ""
var by_hand: bool = false


func _init(where_value: String = "", by_hand_value: bool = false) -> void:
	by_hand = by_hand_value
	where = where_value.strip_edges()


func type_name() -> String:
	return "set_desk"


func to_dict() -> Dictionary:
	return {"type": type_name(), "where": where, "by_hand": by_hand}


func read(data: Dictionary) -> void:
	where = str(data.get("where", "")).strip_edges()
	by_hand = bool(data.get("by_hand", false))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE or not SiteTalk.present(sim.get_state()).has("jocke"):
		return refuse("NOBODY", sim.error_text("DESK_NOT_YET"))
	if sim.firm.office.desk != "":
		return refuse("ALREADY_SO", sim.error_text("DESK_STAYS"))
	if not (OutWork.value(OutWork.OFFICE, "desk") as Array).has(where):
		return refuse("UNKNOWN_PLACE", sim.error_text("DESK_WHERE"), "where")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	OutWork.set_desk(sim, where)
	if by_hand:
		sim.firm.office.desk_left = Array(OfficeStep.DESK_PARTS).duplicate()  # the constant itself would be emptied
	return {"device_id": OutWork.OFFICE_PC}
