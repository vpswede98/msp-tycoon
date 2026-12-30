class_name NightDoorCommand
extends NetCommand
## Open the garage door. Jocke stands outside with the generator on his trailer.

func type_name() -> String:
	return "night_door"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	if sim.firm.night_call.door:
		return refuse("ALREADY_OPEN", sim.error_text("NIGHT_DOOR_OPEN"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.open_door()
	return {}
