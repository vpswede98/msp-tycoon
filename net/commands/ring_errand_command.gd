class_name RingErrandCommand
extends NetCommand
## Ring a customer whose paper hangs on the wall, and say one of the things there are to say. It takes the room of half an errand.
## The reply has "text": what they answer. Somebody who only talks, see Errands.only_talks(), is rung with no line first. That takes the
## room, and the lines are said after it.

var errand: String = ""
var line: String = ""


func _init(errand_value: String = "", line_value: String = "") -> void:
	errand = errand_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "ring_errand"


func to_dict() -> Dictionary:
	return {"type": type_name(), "errand": errand, "line": line}


func read(data: Dictionary) -> void:
	errand = str(data.get("errand", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if (Errands.file()["papers"] as Dictionary).has(errand) and Errands.only_talks(errand):
		if line == "" and Errands.can_ring(sim, errand):
			return Errands.check_room(sim, Errands.cost_of_call(sim, errand))
		if line != "" and Errands.phone_lines(sim, errand).has(line):
			return accept()
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	if not Errands.phone_lines(sim, errand).has(line):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	return Errands.check_room(sim, Errands.cost_of_call(sim, errand))


func apply(sim: NetworkSim) -> Dictionary:
	return Errands.ring(sim, errand, line)
