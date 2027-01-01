class_name RollOutCommand
extends NetCommand
## The alarm centre's number goes out to the homes: by hand, by the paper to all of them, or by the paper to one of them first. `numbers` are typed by the player and
## are not corrected. See MarchRoll.

var way: String = ""
var sites: Array = []
var numbers: Array = []
var who: String = ""


func _init(way_value: String = "", sites_value: Array = [], numbers_value: Array = [], who_value: String = "") -> void:
	way = way_value.strip_edges()
	sites = sites_value.duplicate()
	numbers = numbers_value.duplicate()
	who = who_value.strip_edges()


func type_name() -> String:
	return "roll_out"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "way": way, "sites": sites.duplicate(), "numbers": numbers.duplicate(), "who": who}


func read(data: Dictionary) -> void:
	way = str(data.get("way", "")).strip_edges()
	sites = (data["sites"] as Array).duplicate() if data.get("sites", null) is Array else []
	numbers = (data["numbers"] as Array).duplicate() if data.get("numbers", null) is Array else []
	who = str(data.get("who", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return MarchRoll.check(sim, way, sites, numbers, who)


func apply(sim: NetworkSim) -> Dictionary:
	return MarchRoll.roll(sim, way, sites, numbers, who)
