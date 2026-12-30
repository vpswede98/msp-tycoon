class_name RollGeneratorCommand
extends NetCommand
## Help Jocke roll the generator off the trailer to its place outside the door.

func type_name() -> String:
	return "roll_generator"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	if not sim.firm.night_call.door:
		return refuse("DOOR_SHUT", sim.error_text("NIGHT_DOOR_SHUT"))
	if sim.firm.night_call.rolled:
		return refuse("ALREADY_ROLLED", sim.error_text("NIGHT_ROLLED"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.roll()
	return {}
