class_name GoDownCommand
extends NetCommand
## Climb down from the roof into our office. What has been done up there stays as it is. See Roofs.


func type_name() -> String:
	return "go_down"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_there(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.go_down(sim)
