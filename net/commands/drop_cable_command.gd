class_name DropCableCommand
extends NetCommand
## Put the cable that comes up through the hatch into the antenna. It has power from then on. The reply has "signal". See Roofs.


func type_name() -> String:
	return "drop_cable"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_cable(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.drop_cable(sim)
