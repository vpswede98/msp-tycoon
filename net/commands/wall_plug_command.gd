class_name WallPlugCommand
extends NetCommand
## Pull the power strip's own plug out of the wall, or put it back, at any time that night. Whoever pulls it
## before the generator feeds the strip spares the street the current: see NightCall. Putting it back while
## the generator feeds the strip stops it, and the reply says so.

var on: bool = false


func _init(is_in: bool = false) -> void:
	on = is_in


func type_name() -> String:
	return "wall_plug"


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", false))


func validate(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = NightRules.check_night(sim)
	if not bool(night["ok"]):
		return night
	if sim.firm.night_call.wall == on:
		return refuse("ALREADY_SO", sim.error_text("NIGHT_WALL_IN" if on else "NIGHT_WALL_OUT"))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return NightRules.load_now(sim, sim.firm.night_call.plug_in_wall(on))
