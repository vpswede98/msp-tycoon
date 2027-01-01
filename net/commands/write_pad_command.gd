class_name WritePadCommand
extends NetCommand
## Write a number on the pad: "hours", "boxes", "driving" or "month", or one of the two figures for the envelope, "once" or "monthly". -1 rubs it out. See SpringPrice.

var line: String = ""
var value: int = 0


func _init(line_value: String = "", value_value: int = 0) -> void:
	line = line_value.strip_edges()
	value = value_value


func type_name() -> String:
	return "write_pad"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line, "value": value}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()
	value = int(data.get("value", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return SpringPrice.check_write(sim, line, value)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringPrice.write(sim, line, value)
