class_name StartGeneratorCommand
extends NetCommand
## Pull the cord. With too much plugged in it starts and stops again at once. That is not a
## refusal: the reply has "tripped", "watts" and "capacity". With the strip still plugged into the wall
## it stops as well, and the reply says "surge".

func type_name() -> String:
	return "start_generator"


func validate(sim: NetworkSim) -> Dictionary:
	var generator: Dictionary = NightRules.check_generator(sim)
	if not bool(generator["ok"]):
		return generator
	if sim.firm.night_call.running:
		return refuse("ALREADY_SO", sim.error_text("NIGHT_RUNNING"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return NightRules.load_now(sim, sim.firm.night_call.start())
