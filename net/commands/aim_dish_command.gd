class_name AimDishCommand
extends NetCommand
## Turn the antenna: `side` and `up` are degrees from straight at the garage, plus to the right and up. The reply has "signal", the number Jocke reads,
## and "hears", whether there is one at all. See Roofs.

var side: float = 0.0
var up: float = 0.0


func _init(side_value: float = 0.0, up_value: float = 0.0) -> void:
	side = side_value
	up = up_value


func type_name() -> String:
	return "aim_dish"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "side": side, "up": up}


func read(data: Dictionary) -> void:
	side = float(data.get("side", 0.0))
	up = float(data.get("up", 0.0))


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_aim(sim, side, up)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.turn(sim, side, up)
