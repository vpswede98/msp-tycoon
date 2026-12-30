class_name NightRingCommand
extends NetCommand
## Everybody had got in and then lost it again, and Micke has sat with that for a while. The picture
## counts the seconds. Whether he rings about it at all is decided here.

func type_name() -> String:
	return "night_ring"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	return accept() if sim.firm.night_call.is_call_due() else refuse("NOT_DUE", sim.error_text("NIGHT_NO_CALL"))


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.ring()
	return {}
