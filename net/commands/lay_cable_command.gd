class_name LayCableCommand
extends NetCommand
## Lay a cable over the field from one port to another, from a drum. `past` is how it gets over what is in its way and `metres` is as far as the player
## walked. `way` is where it lies, as x and z after each other in decimetres, or nothing for the usual way. The reply has "road", "cable_id" and "left", the metres on the drum. See RaceRoads.

var from: String = ""
var to: String = ""
var past: String = ""
var metres: int = 0
var drum: int = 0
var way: Array = []


func _init(from_value: String = "", to_value: String = "", past_value: String = "", metres_value: int = 0, drum_value: int = 0, way_value: Array = []) -> void:
	from = from_value
	to = to_value
	past = past_value
	metres = metres_value
	drum = drum_value
	way = way_value


func type_name() -> String:
	return "lay_cable"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "from": from, "to": to, "past": past, "metres": metres, "drum": drum, "way": way.duplicate()}


func read(data: Dictionary) -> void:
	from = str(data.get("from", ""))
	to = str(data.get("to", ""))
	past = str(data.get("past", ""))
	metres = int(data.get("metres", 0))
	drum = int(data.get("drum", 0))
	way = (data["way"] as Array).duplicate() if data.get("way") is Array else []


func validate(sim: NetworkSim) -> Dictionary:
	return RaceRoads.check_lay(sim, from, to, past, metres, drum, way)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceRoads.lay(sim, from, to, past, metres, drum, way)
