class_name AnswerZebCommand
extends NetCommand
## Pick up the phone when Zeb rings from a customer.

func type_name() -> String:
	return "answer_zeb"


## What he does takes as long as it takes: see "minutes" in data/zeb.json.
func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.zeb.is_ringing(sim.firm):
		return refuse("NOT_RINGING", sim.error_text("ZEB_NOT_RINGING"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var before: int = (sim.firm.zeb.call["said"] as Array).size()
	ZebHands.pick_up(sim)
	# What he says now, and not what he said when he rang from there yesterday.
	var now: Array = (sim.firm.zeb.call["said"] as Array).slice(before).map(func(one: Dictionary) -> String: return str(one["text"]))
	return {"call": sim.firm.zeb.call["id"], "text": "\n".join(PackedStringArray(now))}
