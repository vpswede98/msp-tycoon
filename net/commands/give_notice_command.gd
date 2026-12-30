class_name GiveNoticeCommand
extends NetCommand
## Tell somebody that it does not carry itself. They work and are paid for one more month.
## The reply has "text": what they say, and "end_day".


func type_name() -> String:
	return "give_notice"


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.staff.works_here() or sim.firm.staff.end_day >= 0:
		return refuse("NOT_NOW", sim.error_text("NOBODY_WORKS_HERE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var staff: Staff = sim.firm.staff
	staff.end_day = sim.firm.day + int(Staff.value("notice_days"))
	return {"text": str((Staff.file()["notice"] as Dictionary)[staff.hired]), "end_day": staff.end_day}
