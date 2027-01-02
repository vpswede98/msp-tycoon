class_name HangStandardCommand
extends NetCommand
## Put the paper with how we do it on the wall in our office, when all three homes work. See StandardDay.


func type_name() -> String:
	return "hang_standard"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	if not StandardDay.is_over(sim.firm) or sim.firm.standard.version() == 0 or bool(StandardDay.of(sim.firm)["hangs"]):
		return refuse("NO_PAPER", sim.error_text("PAPER_STAYS"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	StandardDay.of(sim.firm)["hangs"] = true
	return {}
