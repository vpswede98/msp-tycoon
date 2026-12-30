class_name BoyAnswerCommand
extends NetCommand
## Pick up the phone when Lars-Åke Frid calls the firm, the day Zeb cannot be sent anywhere. See ZebAway.

func type_name() -> String:
	return "boy_answer"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_answer(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.answer(sim)
