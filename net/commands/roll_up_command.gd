class_name RollUpCommand
extends NetCommand
## Roll up a cable on the field. The reply has "metres" and "left", how many cables are still out. See RaceRoads.

var road: int = 0


func _init(road_value: int = 0) -> void:
	road = road_value


func type_name() -> String:
	return "roll_up"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "road": road}


func read(data: Dictionary) -> void:
	road = int(data.get("road", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return RaceRoads.check_roll(sim, road)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceRoads.roll_up(sim, road)
