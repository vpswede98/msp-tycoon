class_name SpringCallCommand
extends NetCommand
## Call somebody in January, or pick up when they call, and say one thing. `line` is "" for the first word. The reply has "text", what they say, and "topic".
## Who can be called, and what there is to say, is in the state under "spring" and "calls". See SpringJob.

var who: String = ""
var line: String = ""


func _init(who_value: String = "", line_value: String = "") -> void:
	who = who_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "spring_call"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who, "line": line}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return SpringJob.check_call(sim, who, line)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringJob.call_them(sim, who, line)
