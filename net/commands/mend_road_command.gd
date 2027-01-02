class_name MendRoadCommand
extends NetCommand
## Join a cable that has been driven over, and put the ramp over it where the cars drive. See RaceRoads.

var road: int = 0


func _init(road_value: int = 0) -> void:
	road = road_value


func type_name() -> String:
	return "mend_road"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "road": road}


func read(data: Dictionary) -> void:
	road = int(data.get("road", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return RaceRoads.check_mend(sim, road)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceRoads.mend(sim, road)
