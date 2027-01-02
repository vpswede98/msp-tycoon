class_name MeetCommand
extends NetCommand
## Ask somebody who has written to come to the office. It takes the room of half an errand, and then there is time for two questions.

var who: String = ""


func _init(who_value: String = "") -> void:
	who = who_value.strip_edges()


func type_name() -> String:
	return "meet"


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("NOTE_AT_OFFICE"))
	if not sim.firm.staff.letters.has(who) or sim.firm.staff.met.has(who) or not sim.firm.staff.looking:
		return refuse("NOT_NOW", sim.error_text("NOBODY_TO_MEET"), "who")
	return Errands.check_room(sim, _room(sim))


## In January they are sitting there already.
static func _room(sim: NetworkSim) -> int:
	return 0 if sim.firm.spring.is_on() else int(Errands.file()["desk"])


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.errands.used += _room(sim)
	sim.firm.staff.met[who] = []
	return {}
