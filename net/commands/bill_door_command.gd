class_name BillDoorCommand
extends NetCommand
## He stands in the door with the money: "" to hear what he says, and "take" to take it. See BillAfter.

var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "bill_door"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return BillAfter.check_door(sim, line)


func apply(sim: NetworkSim) -> Dictionary:
	return BillAfter.door(sim, line)
