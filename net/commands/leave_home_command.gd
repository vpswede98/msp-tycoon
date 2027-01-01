class_name LeaveHomeCommand
extends NetCommand
## Drive back from the home. The reply has "place", and "says": what is said at the door and in the car. See SpringPrice. On a day the work
## is done there it also has "pad": what stands on the pad when it is finished. See HomeDay.


func type_name() -> String:
	return "leave_home"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return HomeDay.check_there(sim) if HomeDay.is_on(sim.firm) else SpringPrice.check_there(sim)


func apply(sim: NetworkSim) -> Dictionary:
	if not HomeDay.is_on(sim.firm):
		return SpringPrice.leave(sim)
	var out: Dictionary = HomeDay.wrap_up(sim)
	if not (HomeDay.of(sim.firm)["left"] as Array).is_empty():
		HomeRun.finish(sim)
	return HomeDay.leave(sim, out)
