class_name LeaveRaceCommand
extends NetCommand
## Drive home from the gravel pit when the race is over. See RaceDay.


func type_name() -> String:
	return "leave_race"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_leave(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.leave(sim)
