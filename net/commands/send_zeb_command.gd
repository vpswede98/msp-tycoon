class_name SendZebCommand
extends NetCommand
## Call Zeb and send him to the customer who waits for somebody. He calls from there the same day, unless it has got too late.

func type_name() -> String:
	return "send_zeb"


func validate(sim: NetworkSim) -> Dictionary:
	var wants: Dictionary = Zeb.wants(sim.firm)
	if wants.is_empty():
		return refuse("NOBODY_WAITS", sim.error_text("ZEB_NOBODY_WAITS"))
	if not bool(wants["heard"]):
		var asked: Dictionary = Zeb.info(str(wants["id"]))["wants"]
		return refuse("NOT_HEARD", str(asked["first"]) if asked.has("first") else sim.error_text("ZEB_NOT_HEARD"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return Zeb.send(sim)
