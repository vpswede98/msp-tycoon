class_name AskStellanCommand
extends NetCommand
## Say one of the things there are to say to the man from Corvane, on the telephone at the reception desk. "try" makes him connect.
## The reply has "text", "ends" when he has rung off, and for a try "connect" and "tried".

var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "ask_stellan"


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return CareTalk.check_stellan(sim, line)


func apply(sim: NetworkSim) -> Dictionary:
	return CareTalk.ask_stellan(sim, line)
