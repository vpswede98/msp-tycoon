class_name HangNoteCommand
extends NetCommand
## Put the note in the window of the office: somebody is wanted for ten hours a week.


func type_name() -> String:
	return "hang_note"


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("NOTE_AT_OFFICE"))
	if not Staff.can_hang(sim):
		return refuse("NOT_NOW", sim.error_text("NOTE_NOT_NOW"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if sim.firm.spring.is_on():
		SpringJob.hang(sim)
		return {}
	sim.firm.staff.hang(sim.firm.day)
	if sim.firm.school.stage == SchoolJob.DAYTIME:
		sim.firm.school.come_to(SchoolJob.NOTE, sim.firm.day)
	return {}
