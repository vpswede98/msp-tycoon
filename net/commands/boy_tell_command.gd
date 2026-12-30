class_name BoyTellCommand
extends NetCommand
## Tell Lars-Åke whose fault it is, once the city network has said so. That ends it, and nothing is billed. See ZebAway.

func type_name() -> String:
	return "boy_tell"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_tell(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.tell(sim)
