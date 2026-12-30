class_name NightAnswerCommand
extends NetCommand
## Take the call when Micke rings. The reply has in "call" what it is about: see NightCall.answer().
## If everybody gets in again by then, that is told him in the same call.

func type_name() -> String:
	return "night_answer"


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	return accept() if sim.firm.night_call.ringing else refuse("NOT_RINGING", sim.error_text("NIGHT_NO_CALL"))


func apply(sim: NetworkSim) -> Dictionary:
	return {"call": sim.firm.night_call.answer()}
