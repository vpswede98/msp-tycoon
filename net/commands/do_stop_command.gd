class_name DoStopCommand
extends NetCommand
## The work of a stop that is done by hand: the parts go into the open server, or the server is
## lifted from the tyres to the shelf. It has to be switched off first, and to be moved it must
## hang in no cable. The stop is over once the server runs again: see NetworkSim.finish_stop().


func type_name() -> String:
	return "do_stop"


func validate(sim: NetworkSim) -> Dictionary:
	var stop: Dictionary = sim.firm.upkeep.stop
	if stop.is_empty():
		return refuse("NO_STOP", sim.error_text("STOP_NONE"))
	if str(stop.get("hands", "")) != Upkeep.OPEN:
		return refuse("NOT_BY_HAND", sim.error_text("STOP_NOT_BY_HAND"))
	if sim.hosting.power:
		return refuse("SERVER_RUNNING", sim.error_text("STOP_STILL_ON"))
	if (stop["what"] as Array).has(Upkeep.MOVE) and not sim.peer_of(NetworkSim.SERVER_PORT).is_empty():
		return refuse("CABLE_IN", sim.error_text("STOP_CABLE_IN"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.do_stop()
	return {}
