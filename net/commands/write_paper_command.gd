class_name WritePaperCommand
extends NetCommand
## The paper for whoever is sent to the school: which lines are on it, and what to change to what. They go there on the next school day
## at ten in the morning. `way` and `value` are read only when "what" is on it: see StaffErrand.commands().

var lines: Array = []
var way: String = ""
var value: String = ""


func _init(lines_value: Array = [], way_value: String = "", value_value: String = "") -> void:
	lines = lines_value.duplicate()
	way = way_value.strip_edges()
	value = value_value.strip_edges()


func type_name() -> String:
	return "write_paper"


func to_dict() -> Dictionary:
	return {"type": type_name(), "lines": lines.duplicate(), "way": way, "value": value}


func read(data: Dictionary) -> void:
	lines = (data["lines"] as Array).duplicate() if data.get("lines", null) is Array else []
	way = str(data.get("way", "")).strip_edges()
	value = str(data.get("value", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var staff: Staff = sim.firm.staff
	if not staff.works_here() or not sim.firm.school.stage in [SchoolJob.READY, SchoolJob.AGAIN, SchoolJob.PLANNED] or sim.firm.school.self_goes and sim.firm.school.stage == SchoolJob.PLANNED:
		return refuse("NOT_NOW", sim.error_text("PAPER_NOT_NOW"))
	if lines.size() > staff.room():
		return refuse("PAPER_FULL", str((Staff.file()["paper"] as Dictionary)["full"]), "lines")
	for at: int in lines.size():
		if not Staff.can_write(sim).has(lines[at]) or lines.find(lines[at]) != at:
			return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "lines")
	if lines.has("what") and StaffErrand.bad_line(way, value) != "":
		return refuse("BAD_VALUE", sim.error_text(StaffErrand.bad_line(way, value)), "value")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var school: SchoolJob = sim.firm.school
	sim.firm.staff.paper = {"lines": lines.duplicate(), "way": way if lines.has("what") else "", "value": value if lines.has("what") else ""}
	school.come_to(SchoolJob.PLANNED, sim.firm.day)
	school.self_goes = false
	school.go_day = SchoolDay.next_school_day(sim.firm.day)
	return {"go_day": school.go_day}
