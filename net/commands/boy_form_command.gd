class_name BoyFormCommand
extends NetCommand
## Pick up the phone when Zeb calls about his practice weeks. See ZebAway.

func type_name() -> String:
	return "boy_form"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_form(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.answer_form(sim)
