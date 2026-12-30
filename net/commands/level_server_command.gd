class_name LevelServerCommand
extends NetCommand
## Put something under the low corner, so the server stands level.



func type_name() -> String:
	return "level_server"


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.is_present(NetworkSim.SERVER):
		return refuse("SERVER_NOT_HERE", sim.error_text("SERVER_NOT_HERE"))
	if sim.hosting.level:
		return refuse("ALREADY_LEVEL", sim.error_text("SERVER_LEVEL_ALREADY"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.level_server()
	return {}
