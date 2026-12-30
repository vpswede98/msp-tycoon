class_name AnswerStaffCommand
extends NetCommand
## Answer whoever rings from the school: one of Staff.answers(). They go on from there. With "what" the way and the value are said too.
## "let_ring" is an answer too: then they go home, or try again at twelve with a mobile phone in the pocket.
## The reply has "text": what comes of it, or "", "rings": they still want something, and "message": what they said to the answering machine.

var answer: String = ""
var way: String = ""
var value: String = ""


func _init(answer_value: String = "", way_value: String = "", value_value: String = "") -> void:
	answer = answer_value.strip_edges()
	way = way_value.strip_edges()
	value = value_value.strip_edges()


func type_name() -> String:
	return "answer_staff"


func to_dict() -> Dictionary:
	return {"type": type_name(), "answer": answer, "way": way, "value": value}


func read(data: Dictionary) -> void:
	answer = str(data.get("answer", "")).strip_edges()
	way = str(data.get("way", "")).strip_edges()
	value = str(data.get("value", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.staff.answers().has(answer):
		return refuse("NOT_NOW", sim.error_text("NOBODY_RINGS"), "answer")
	if answer == "what" and StaffErrand.bad_line(way, value) != "":
		return refuse("BAD_VALUE", sim.error_text(StaffErrand.bad_line(way, value)), "value")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var said: String = StaffErrand.told(sim.firm.staff)
	StaffErrand.help(sim, answer, way, value)
	var words: Dictionary = Staff.file()["answered"]
	var parts: PackedStringArray = []
	if answer == "vouch":
		parts.append(str(words["vouch_mobile" if sim.firm.staff.things.has("mobile") else "vouch"]))
	if sim.firm.school.stage == SchoolJob.PLANNED:
		parts.append(str(words["tomorrow"]))
	var rings: bool = sim.firm.staff.stuck != ""
	return {"text": "\n".join(parts), "rings": rings, "message": said if answer == "let_ring" and not rings else ""}
