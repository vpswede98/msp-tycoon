class_name StopGeneratorCommand
extends NetCommand
## Switch the generator off.

func type_name() -> String:
	return "stop_generator"


func validate(sim: NetworkSim) -> Dictionary:
	var generator: Dictionary = NightRules.check_generator(sim)
	if not bool(generator["ok"]):
		return generator
	if not sim.firm.night_call.running:
		return refuse("ALREADY_SO", sim.error_text("NIGHT_NOT_RUNNING"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.stop()
	return {}
