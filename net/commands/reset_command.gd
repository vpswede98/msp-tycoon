class_name ResetCommand
extends NetCommand
## Start over from day 0: every cable out, every address cleared, the new devices gone,
## the account and the calendar as at the start, every job unticked.


func type_name() -> String:
	return "reset"


func apply(sim: NetworkSim) -> Dictionary:
	sim.reset()
	return {}
