class_name LineTurnCommand
extends NetCommand
## Time goes by for somebody who stands at the sawmill, until the link over a cable that is too long comes or goes. It carries
## nothing: how far on that is follows from the cable. The room sends it when "seconds_left" in the state have passed, so
## the state is the only one that knows whether there is contact now. It takes none of the evening.


func type_name() -> String:
	return "line_turn"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL or CableLength.turns_left(sim, MillWork.MILL) == 0:
		return refuse("NOTHING_TURNS", sim.error_text("NOTHING_TURNS"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.mill.turn += CableLength.turns_left(sim, MillWork.MILL)
	return {}
