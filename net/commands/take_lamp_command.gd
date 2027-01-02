class_name TakeLampCommand
extends NetCommand
## Take the start lamp off its nail in our office, for the race. See RaceDay.


func type_name() -> String:
	return "take_lamp"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_lamp(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.take_lamp(sim)
