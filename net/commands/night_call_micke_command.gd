class_name NightCallMickeCommand
extends NetCommand
## Phone Micke and tell him that it works. Only once every customer gets in. The reply has in
## "tells" how many times he has been told that by now.

func type_name() -> String:
	return "night_call_micke"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	if sim.firm.night_call.ringing:
		return refuse("RINGING", sim.error_text("NIGHT_RINGING"))
	var out: Dictionary = NightRules.check_all_in(sim, "MICKE")
	if not bool(out["ok"]):
		return out
	if sim.firm.night_call.told:
		return refuse("ALREADY_TOLD", sim.error_text("NIGHT_MICKE_TOLD"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.note_told()
	return {"tells": sim.firm.night_call.tells}
