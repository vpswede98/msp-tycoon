class_name AskGuestCommand
extends NetCommand
## Ask Zeb what he reaches from the waiting room. The reply holds "tries", one for the internet and one for each
## of the clinic's own things that he gets at, and "said", the words he uses for them.


func type_name() -> String:
	return "ask_guest"


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.CLINIC or not SiteTalk.present(sim.get_state()).has("zeb"):
		return refuse("NOBODY", sim.error_text("NOBODY_THERE"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	var tries: Array[Dictionary] = []
	var internet: Dictionary = SiteCheck.trace(sim, OutWork.CLINIC, "guest_out")
	internet["thing"] = "guest_out"
	tries.append(internet)
	var guest: String = str(sim.site_info(OutWork.CLINIC)["guest"])
	for reach: Dictionary in sim.how_site(OutWork.CLINIC)["reaches"]:
		if bool(reach["arrives"]) and sim.port_address(SiteTalk.port_of(sim, str(reach["to"]))) >= 0:
			var pinged: Dictionary = sim.ping(guest, sim.port_address(SiteTalk.port_of(sim, str(reach["to"]))))
			pinged["thing"] = str(reach["to"])
			tries.append(pinged)
	var said: Array[String] = SiteTalk.guest_says(sim, tries)
	var once: String = " ".join(PackedStringArray(said))
	var same: bool = once == sim.firm.clinic.guest_said
	sim.firm.clinic.guest_said = once
	return {"tries": tries, "said": said, "same": same}
