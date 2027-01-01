class_name ClampDishCommand
extends NetCommand
## Tighten the two bolts of the antenna, or loosen them again. The reply has "signal" and "quality": "good", "slow" or "". See Roofs.

var on: bool = true


func _init(on_value: bool = true) -> void:
	on = on_value


func type_name() -> String:
	return "clamp_dish"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "on": on}


func read(data: Dictionary) -> void:
	on = bool(data.get("on", true))


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_clamp(sim, on)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.clamp_it(sim, on)
