class_name NightSparedCommand
extends NetCommand
## Jocke tells what it was worth that the strip's plug was out in time. The host keeps it only when that is so.

func type_name() -> String:
	return "night_spared"


func validate(sim: NetworkSim) -> Dictionary:
	return NightRules.check_night(sim)


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.note_spared()
	return {}
