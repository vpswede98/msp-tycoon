class_name GeneratorLeadCommand
extends NetCommand
## Put the lead from the power strip in one of the generator's outlets, 1 or 2, or pull it out
## with 0. While the generator runs this can be too much for it: see StartGeneratorCommand.

var outlet: int = 0


func _init(number: int = 0) -> void:
	outlet = number


func type_name() -> String:
	return "generator_lead"


func to_dict() -> Dictionary:
	return {"type": type_name(), "outlet": outlet}


func read(data: Dictionary) -> void:
	outlet = int(data.get("outlet", 0))


func validate(sim: NetworkSim) -> Dictionary:
	var generator: Dictionary = NightRules.check_generator(sim)
	if not bool(generator["ok"]):
		return generator
	var night: NightCall = sim.firm.night_call
	if outlet < 0 or outlet > night.outlets():
		return refuse("BAD_OUTLET", sim.error_text("NIGHT_BAD_OUTLET", {"max": night.outlets()}), "outlet")
	if outlet == night.outlet:
		return refuse("ALREADY_SO", sim.error_text("NIGHT_LEAD_IN" if outlet > 0 else "NIGHT_LEAD_OUT"), "outlet")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return NightRules.load_now(sim, sim.firm.night_call.lead(outlet))
