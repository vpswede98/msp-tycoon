class_name VisitHomeCommand
extends NetCommand
## Drive to the home on the morning the manager has eleven minutes. The reply has "place". See SpringPrice. On a day the work is done there it also has "clock" and
## "says": what is said at the door. See HomeDay.


func type_name() -> String:
	return "visit_home"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return HomeDay.check_visit(sim) if HomeDay.is_on(sim.firm) else SpringPrice.check_visit(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return HomeDay.visit(sim) if HomeDay.is_on(sim.firm) else SpringPrice.visit(sim)
