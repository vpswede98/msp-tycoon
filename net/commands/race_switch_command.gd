class_name RaceSwitchCommand
extends NetCommand
## Put the switch with settings in the caravan instead of the small one, or the small one back. Every plug is moved over. See RaceDay.

var on: bool = true


func _init(on_value: bool = true) -> void:
	on = on_value


func type_name() -> String:
	return "race_switch"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	return RaceDay.check_switch(sim, on)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceDay.change_switch(sim, on)
