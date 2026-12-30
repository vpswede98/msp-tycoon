class_name CareSayCommand
extends NetCommand
## Say something to one of the people of this part, where they are or on the phone: see CareTalk.lines(). The reply has "text",
## and "ends" when it ends the call.

var who: String = ""
var line: String = ""


func _init(who_value: String = "", line_value: String = "") -> void:
	who = who_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "care_say"


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who, "line": line}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return CareTalk.check(sim, who, line)


func apply(sim: NetworkSim) -> Dictionary:
	return CareTalk.say(sim, who, line)
