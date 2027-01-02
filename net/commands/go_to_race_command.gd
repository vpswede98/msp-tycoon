class_name GoToRaceCommand
extends NetCommand
## Drive to the gravel pit on the morning of the race. Jocke comes along. See RaceDay.


func type_name() -> String:
	return "go_to_race"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_go(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.go(sim)
