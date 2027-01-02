class_name HireCommand
extends NetCommand
## Choose one of those who have been to the office. "nobody" is an answer too: then the player goes there.
## The reply has "text": what they say.

var who: String = ""


func _init(who_value: String = "") -> void:
	who = who_value.strip_edges()


func type_name() -> String:
	return "hire"


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var staff: Staff = sim.firm.staff
	if not staff.looking or (sim.firm.spring.is_on() and sim.firm.spring.stage != SpringJob.CHAIRS):
		return refuse("NOT_NOW", sim.error_text("HIRE_NOT_NOW"))
	if who == "nobody":
		return accept()
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("NOTE_AT_OFFICE"))
	if not staff.met.has(who):
		return refuse("NOT_MET", sim.error_text("HIRE_NOT_MET"), "who")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if sim.firm.spring.is_on():
		return SpringJob.chosen(sim, who)
	var staff: Staff = sim.firm.staff
	staff.looking = false
	if who == "nobody":
		if sim.firm.school.stage == SchoolJob.NOTE:
			sim.firm.school.come_to(SchoolJob.DAYTIME, sim.firm.day)
			if not sim.firm.school.has_said("note", "nobody"):
				sim.firm.school.said.append("note/nobody")
		return {"text": ""}
	staff.hired = who
	staff.since = GameDate.working_day_from(sim.firm.day + 1)
	staff.hours = int(Staff.value("hours"))
	staff.months = 0
	staff.end_day = -1
	if sim.firm.school.stage == SchoolJob.NOTE:
		sim.firm.school.come_to(SchoolJob.READY, sim.firm.day)
	return {"text": str(((Staff.file()["hire"] as Dictionary)["yes"] as Dictionary)[who])}
