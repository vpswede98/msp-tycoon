class_name RacePayCommand
extends NetCommand
## Take what Lasse has counted up. The reply has "kr". See RaceDay.


func type_name() -> String:
	return "race_pay"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_pay(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.pay(sim)
