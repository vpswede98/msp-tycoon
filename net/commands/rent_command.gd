class_name RentCommand
extends NetCommand
## Say yes to Gittan about the room. The mirrors stay, so the first month is free.


func type_name() -> String:
	return "rent"


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.office.state == OfficeStep.NONE:
		return refuse("NOT_OFFERED", sim.error_text("RENT_NOT_OFFERED"))
	if sim.firm.office.state != OfficeStep.OFFERED:
		return refuse("ALREADY_SO", sim.error_text("RENT_ALREADY"))
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("RENT_GO_THERE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	OutWork.rent(sim)
	sim.firm.clinic.heard.append("gittan/say/yes")
	return {"topic": "say/yes"}
