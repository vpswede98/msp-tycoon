class_name BoySendCommand
extends NetCommand
## Send Zeb to the driving school all the same, when he is out of school. The reply has "cost": what it costs the firm. See ZebAway.

func type_name() -> String:
	return "boy_send"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_send(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.send(sim)
