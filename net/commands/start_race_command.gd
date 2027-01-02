class_name StartRaceCommand
extends NetCommand
## Tell Micke that they can begin: in the morning the heats, after the break the final. See RaceDay.


func type_name() -> String:
	return "start_race"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_start(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.start(sim)
