class_name MeasureHomeCommand
extends NetCommand
## Put the tape measure between two places in the home. The reply has "metres", "text", "first" and "says": what the one with the other end has seen from there.
## See SpringPrice.

var from: String = ""
var to: String = ""


func _init(from_value: String = "", to_value: String = "") -> void:
	from = from_value.strip_edges()
	to = to_value.strip_edges()


func type_name() -> String:
	return "measure_home"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "from": from, "to": to}


func read(data: Dictionary) -> void:
	from = str(data.get("from", "")).strip_edges()
	to = str(data.get("to", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return SpringPrice.check_measure(sim, from, to)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringPrice.measure(sim, from, to)
