class_name ShowWorkCommand
extends NetCommand
## Tell Birgitta that it is finished. She tries everything herself: "mended" is that the reception works, and "apart"
## that the waiting room is by itself. "mill" is said to Rolf, about the order list in the saw house. What does not work yet she names, and the refusal has the trace of the first of it in "connect".

var job: String = ""


func _init(job_value: String = "") -> void:
	job = job_value.strip_edges()


func type_name() -> String:
	return "show_work"


func to_dict() -> Dictionary:
	return {"type": type_name(), "job": job}


func read(data: Dictionary) -> void:
	job = str(data.get("job", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if job == MillWork.MILL:
		return _check_mill(sim)
	var clinic: ClinicJob = sim.firm.clinic
	if sim.place != OutWork.CLINIC or clinic.state in [ClinicJob.NONE, ClinicJob.RANG]:
		return refuse("NOBODY", sim.error_text("NOBODY_THERE"))
	var found: Dictionary = sim.how_site(OutWork.CLINIC)
	var broken: Array = (found["needs"] as Array).filter(func(need: Dictionary) -> bool: return not bool(need["ok"])).map(func(need: Dictionary) -> String: return str(need["id"]))
	match job:
		"mended":
			if not (clinic.state in [ClinicJob.CALLED, ClinicJob.SEEN] or clinic.meter == "off"):
				return refuse("NOT_NOW", sim.error_text("SHOW_NOT_NOW"))
			broken = broken.filter(func(id: String) -> bool: return id != "guest_out" or clinic.meter_lost.has(id))
			return accept() if broken.is_empty() else _not_yet(sim, broken)
		"apart":
			if clinic.state != ClinicJob.AGREED:
				return refuse("NOT_NOW", sim.error_text("SHOW_NOT_NOW"))
			return accept() if bool(found["apart"]) else _not_yet(sim, broken)
	return refuse("UNKNOWN_JOB", sim.error_text("SHOW_NOT_NOW"), "job")


## Rolf goes out to the saw house and looks at the list, and waits a while.
func _check_mill(sim: NetworkSim) -> Dictionary:
	if sim.place != MillWork.MILL:
		return refuse("NOBODY", sim.error_text("NOBODY_THERE"))
	if sim.firm.mill.state != MillJob.SEEN and sim.firm.mill.storm != MillJob.SEEN:
		return refuse("NOT_NOW", sim.error_text("SHOW_NOT_NOW"))
	var off: Array[String] = MillWork.off(sim)
	if off.is_empty():
		return accept()
	return refuse("NOT_WORKING", MillTalk.not_yet(sim), "job").merged({"things": off, "connect": MillWork.trace(sim, off[-1])})


func apply(sim: NetworkSim) -> Dictionary:
	if job == MillWork.MILL:
		var topic_there: String = "mill/storm_mended" if sim.firm.mill.storm == MillJob.SEEN else "mill/mended"
		return {"waited": MillWork.show_mended(sim), "topic": topic_there}
	if job == "apart":
		OutWork.show_apart(sim)
		return {"topic": "evening_3/finished"}
	var topic: String = "evening_6/mended" if sim.firm.clinic.meter == "off" else "evening_1/mended"
	if not OutWork.is_ok(sim.how_site(OutWork.CLINIC), "guest_out"):
		topic += "_guest_off"
	OutWork.show_mended(sim)
	return {"topic": topic}


func _not_yet(sim: NetworkSim, broken: Array) -> Dictionary:
	var text: String = SiteTalk.not_yet(broken, SiteTalk.present(sim.get_state()).has("zeb"))
	var out: Dictionary = {"things": broken}
	if not broken.is_empty():
		out["connect"] = SiteCheck.trace(sim, OutWork.CLINIC, str(broken[0]))
	else:
		var reach: Dictionary = SiteTalk.first_reach(sim.how_site(OutWork.CLINIC))
		text = SiteTalk.still_reached(reach)
		out["things"] = [reach["to"]]
		out["connect"] = sim.ping(str(sim.site_info(OutWork.CLINIC)["guest"]), sim.port_address(SiteTalk.port_of(sim, str(reach["to"]))))
	out.merge(refuse("NOT_WORKING", text + " " + SiteTalk.words("birgitta/not_yet/end"), "job"))
	return out
