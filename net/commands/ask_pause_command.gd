class_name AskPauseCommand
extends NetCommand
## Ask Birgitta if they can do without what is about to go off, or tell her that everything is back.

var on: bool = true


func _init(on_value: bool = true) -> void:
	on = on_value


func type_name() -> String:
	return "ask_pause"


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	var clinic: ClinicJob = sim.firm.clinic
	if sim.place != OutWork.CLINIC or clinic.state in [ClinicJob.NONE, ClinicJob.RANG]:
		return refuse("NOBODY", sim.error_text("NOBODY_THERE"))
	if on == clinic.pause:
		return refuse("ALREADY_SO", SiteTalk.words("birgitta/pause/already") if on else sim.error_text("NO_PAUSE"))
	var left: Array = OutWork.still_off(sim) if not on else []
	if not left.is_empty():
		var out: Dictionary = refuse("STILL_OFF", SiteTalk.words("birgitta/pause/end_not").format({"what": SiteTalk.not_yet(left, SiteTalk.present(sim.get_state()).has("zeb"))}))
		out["things"] = left
		out["connect"] = SiteCheck.trace(sim, OutWork.CLINIC, str(left[0]))
		return out
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var was_off: bool = sim.firm.clinic.paused_off
	OutWork.set_pause(sim, on)
	return {"topic": SiteTalk.pause_topic(sim.get_state()) if on else "pause/end_ok" if was_off else "pause/end_none"}
