class_name TakePaperCommand
extends NetCommand
## Take down the brown paper in the window of the premises. It stays until Gittan has written about the window.


func type_name() -> String:
	return "take_paper"


func to_dict() -> Dictionary:
	return {"type": type_name()}


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("PAPER_NOT_YET"))
	if not sim.firm.office.is_papered(sim.firm.day):
		return refuse("ALREADY_SO", sim.error_text("PAPER_GONE"))
	if sim.firm.clinic.mail("gittan_sign").is_empty():
		return refuse("TOO_EARLY", sim.error_text("PAPER_NOT_YET"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.office.paper = false
	return {}
