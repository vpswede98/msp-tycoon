class_name PlugRoadCommand
extends NetCommand
## Plug one end of a cable that lies on the field into a port, or pull it out when `port` is "". `end` is "a" or "b". See RaceRoads.

var road: int = 0
var end: String = ""
var port: String = ""


func _init(road_value: int = 0, end_value: String = "", port_value: String = "") -> void:
	road = road_value
	end = end_value
	port = port_value


func type_name() -> String:
	return "plug_road"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "road": road, "end": end, "port": port}


func read(data: Dictionary) -> void:
	road = int(data.get("road", 0))
	end = str(data.get("end", ""))
	port = str(data.get("port", ""))


func validate(sim: NetworkSim) -> Dictionary:
	return RaceRoads.check_plug(sim, road, end, port)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceRoads.plug(sim, road, end, port)
