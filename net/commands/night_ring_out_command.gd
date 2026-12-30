class_name NightRingOutCommand
extends NetCommand
## Nobody took the call. Micke rings once more later, if it is still down then.

func type_name() -> String:
	return "night_ring_out"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	return accept() if sim.firm.night_call.ringing else refuse("NOT_RINGING", sim.error_text("NIGHT_NO_CALL"))


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.ring_out()
	return {}
