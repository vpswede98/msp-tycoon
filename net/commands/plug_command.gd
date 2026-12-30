class_name PlugCommand
extends NetCommand
## Put a plug in the power strip, or pull it out. While the generator runs this can be too
## much for it: see StartGeneratorCommand.

var thing: String = ""
var on: bool = false


func _init(what: String = "", is_in: bool = false) -> void:
	thing = what
	on = is_in


func type_name() -> String:
	return "plug"


func to_dict() -> Dictionary:
	return {"type": type_name(), "thing": thing, "on": on}


func read(data: Dictionary) -> void:
	thing = str(data.get("thing", ""))
	on = bool(data.get("on", false))


func validate(sim: NetworkSim) -> Dictionary:
	var now: Dictionary = NightRules.check_night(sim)
	if not bool(now["ok"]):
		return now
	var night: NightCall = sim.firm.night_call
	if not night.plugs.has(thing):
		return refuse("UNKNOWN_THING", sim.error_text("NIGHT_NO_PLUG"), "thing")
	if bool(night.plugs[thing]) == on:
		return refuse("ALREADY_SO", sim.error_text("NIGHT_PLUG_IN" if on else "NIGHT_PLUG_OUT", {"thing": night.label(thing)}), "thing")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return NightRules.load_now(sim, sim.firm.night_call.plug(thing, on))
