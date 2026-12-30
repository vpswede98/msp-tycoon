class_name BoyCityCommand
extends NetCommand
## Call the city network, with the number of a fibre box or with "" when it is not known. The reply has "found". See ZebAway.

var box: String = ""


func _init(box_value: String = "") -> void:
	box = box_value.strip_edges()


func type_name() -> String:
	return "boy_city"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "box": box}


func read(data: Dictionary) -> void:
	box = str(data.get("box", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_city(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.call_city(sim, box)
