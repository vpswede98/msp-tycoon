class_name HangLampCommand
extends NetCommand
## Hang the start lamp on its two hooks in the window of our office, and plug it in.

func type_name() -> String:
	return "hang_lamp"


## Nobody can hang it before its evening has come. Once it hangs it stays there.
func validate(sim: NetworkSim) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.LAMP):
		return Care.not_yet(sim)
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_NOW", sim.error_text("LAMP_NOT_HERE"))
	if bool(sim.firm.care.lamp["hangs"]):
		return refuse("ALREADY", sim.error_text("LAMP_HANGS"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.care.lamp["hangs"] = true
	return {}
