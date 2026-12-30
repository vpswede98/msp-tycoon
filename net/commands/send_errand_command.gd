class_name SendErrandCommand
extends NetCommand
## Send somebody of ours to the school or the sawmill, with these lines on their paper.

var errand: String = ""
var lines: Array = []


func _init(errand_value: String = "", lines_value: Array = []) -> void:
	errand = errand_value.strip_edges()
	lines = lines_value.duplicate(true)


func type_name() -> String:
	return "send_errand"


func to_dict() -> Dictionary:
	return {"type": type_name(), "errand": errand, "lines": lines.duplicate(true)}


func read(data: Dictionary) -> void:
	errand = str(data.get("errand", "")).strip_edges()
	lines = (data.get("lines", []) as Array).duplicate(true)


func validate(sim: NetworkSim) -> Dictionary:
	return CareErrand.check_send(sim, errand, lines)


func apply(sim: NetworkSim) -> Dictionary:
	return CareErrand.send(sim, errand, lines)
