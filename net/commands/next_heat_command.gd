class_name NextHeatCommand
extends NetCommand
## The next thing that happens while they drive. The game sends it when what is seen is over. The reply has "events". See RaceDay.next_heat().


func type_name() -> String:
	return "next_heat"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_next(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.next_heat(sim)
