class_name GoUpCommand
extends NetCommand
## Climb up on the roof through the hatch over our office. See Roofs.


func type_name() -> String:
	return "go_up"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_up(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.go_up(sim)
