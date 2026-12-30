class_name AnswerPhoneCommand
extends NetCommand
## Say one of the things there are to say to the dentist on the phone. The last one ends the call, and
## puts the clinic on the map. "" only picks it up. The same goes for Rolf, on the day of the storm, and for Eva when
## her X-ray pictures have become paler.

var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "answer_phone"


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if CareTalk.answers_phone(sim):
		return accept() if line == "" or CareTalk.phone_lines(sim).has(line) else refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	if sim.firm.clinic.state != ClinicJob.RANG and sim.firm.mill.storm != MillJob.RANG:
		return refuse("NOT_RINGING", sim.error_text("NOT_RINGING"))
	if line != "" and not SiteTalk.phone_lines(sim.get_state()).has(line):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var clinic: ClinicJob = sim.firm.clinic
	if CareTalk.answers_phone(sim):
		return CareTalk.on_the_phone(sim, line)
	if clinic.state != ClinicJob.RANG:
		return MillStorm.note_call(sim, line) if line != "" else {}
	if line != "" and not clinic.said.has(line):
		clinic.said.append(line)
	if line != SiteTalk.LAST_ON_PHONE:
		return {}
	clinic.said.append(SiteTalk.TOLD_TWO_HOURS)
	clinic.come_to(ClinicJob.CALLED, sim.firm.day)
	sim.put_in_place(OutWork.CLINIC)
	return {"ends": true}
