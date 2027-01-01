class_name BuildTableCommand
extends NetCommand
## One part of the second place to work in our office is where it belongs, or the table has been turned over on to its legs. See SecondDesk.

var part: String = ""


func _init(part_value: String = "") -> void:
	part = part_value


func type_name() -> String:
	return "build_table"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "part": part}


func read(data: Dictionary) -> void:
	part = str(data.get("part", ""))


func validate(sim: NetworkSim) -> Dictionary:
	return SecondDesk.check(sim, part)


func apply(sim: NetworkSim) -> Dictionary:
	SecondDesk.put(sim, part)
	return {}
