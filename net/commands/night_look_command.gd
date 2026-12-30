class_name NightLookCommand
extends NetCommand
## Try the light switch, or look at a device, a screen or the street past the open door, and find
## out that nothing has power.
## The reply says in "powered" whether this thing has any.

var thing: String = ""


func _init(what: String = "") -> void:
	thing = what


func type_name() -> String:
	return "night_look"


func to_dict() -> Dictionary:
	return {"type": type_name(), "thing": thing}


func read(data: Dictionary) -> void:
	thing = str(data.get("thing", ""))


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	if thing == NightCall.STREET and not sim.firm.night_call.door:
		return refuse("DOOR_SHUT", sim.error_text("NIGHT_STREET_SHUT"), "thing")
	if not thing in [NightCall.LIGHT_SWITCH, NightCall.STREET] and not sim.plugged_things().has(thing):
		return refuse("UNKNOWN_THING", sim.error_text("NIGHT_NO_THING"), "thing")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.firm.night_call.note_looked()
	# The light in the ceiling is on the house's own circuit.
	return {"powered": not thing in [NightCall.LIGHT_SWITCH, NightCall.STREET] and sim.has_power(thing)}
