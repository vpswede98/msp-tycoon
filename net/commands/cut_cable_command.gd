class_name CutCableCommand
extends NetCommand
## Cut the long cable over the sawmill's yard at the post by the shed, and put a plug on each new end. It can be
## joined with something in the post box, or replaced by a new one. -1 is the cable when neither end is plugged in.

const AT := "shed"

var cable_id: int = -1
var at: String = AT


func _init(cable_id_value: int = -1, at_value: String = AT) -> void:
	cable_id = cable_id_value
	at = at_value.strip_edges()


func type_name() -> String:
	return "cut_cable"


func to_dict() -> Dictionary:
	return {"type": type_name(), "cable_id": cable_id, "at": at}


func read(data: Dictionary) -> void:
	cable_id = int(data.get("cable_id", -1))
	at = str(data.get("at", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL:
		return refuse("NOT_THERE", sim.error_text("NOTHING_TO_CUT"))
	if MillYard.is_cut_through(sim):
		return refuse("YARD_CUT", sim.error_text("CUT_ALREADY"))
	if at != AT or cable_id != MillYard.between(sim, MillYard.OFFICE, MillYard.SAW):
		return refuse("NOT_THIS_ONE", sim.error_text("NOTHING_TO_CUT"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	MillYard.cut(sim)
	return {}
