class_name PlugHoodCommand
extends NetCommand
## Put the plug of the drying hood in the wall socket beside it, or pull it out. It runs for as long as
## the plug is in, and what it uses is paid on the 25th. See Hood.
## With Micke in the chair the reply has the "topic" he answers with, as in TalkCommand.

var on: bool = true


func _init(on_value: bool = true) -> void:
	on = on_value


func type_name() -> String:
	return "plug_hood"


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.place != OutWork.OFFICE:
		return refuse("NOT_THERE", sim.error_text("HOOD_NOT_HERE"))
	if not sim.firm.office.has_come_to(OfficeStep.RENTED):
		return refuse("NOT_OURS", sim.error_text("HOOD_NOT_OURS"))
	if bool(sim.firm.office.hood["on"]) == on:
		return refuse("ALREADY_SO", sim.error_text("HOOD_IN" if on else "HOOD_OUT"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	Hood.plug(sim.firm, on)
	# What he says to it, when he sits there.
	return {"topic": "hood_on" if on else "hood_off"} if sim.place == OutWork.OFFICE and SiteTalk.is_micke_seated(sim.get_state()) else {}
