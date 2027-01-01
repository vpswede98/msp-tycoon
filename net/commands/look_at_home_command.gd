class_name LookAtHomeCommand
extends NetCommand
## Look closely at one thing in the home. The reply has "text", "first" and "found". See SpringPrice, and HomeDay for the days the work
## is done there.

var spot: String = ""


func _init(spot_value: String = "") -> void:
	spot = spot_value.strip_edges()


func type_name() -> String:
	return "look_at_home"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "spot": spot}


func read(data: Dictionary) -> void:
	spot = str(data.get("spot", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return HomeDay.check_look(sim, spot) if HomeDay.is_on(sim.firm) else SpringPrice.check_look(sim, spot)


func apply(sim: NetworkSim) -> Dictionary:
	return HomeDay.look(sim, spot) if HomeDay.is_on(sim.firm) else SpringPrice.look(sim, spot)
