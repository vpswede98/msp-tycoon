class_name CancelStopCommand
extends NetCommand
## Call off the stop that was planned for tonight.


func type_name() -> String:
	return "cancel_stop"


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.upkeep.stop.is_empty():
		return refuse("NO_STOP", sim.error_text("STOP_NONE"))
	if str(sim.firm.upkeep.stop.get("hands", Upkeep.OPEN)) != Upkeep.OPEN:
		return refuse("BEGUN", sim.error_text("STOP_BEGUN"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.upkeep.stop = {}
	return {}
