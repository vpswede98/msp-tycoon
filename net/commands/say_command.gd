class_name SayCommand
extends NetCommand
## Say something to Agneta, to Jocke about the school, or to somebody who has come about the note: see SchoolWork.lines().
## Agneta is also asked whose a machine on the list of lent addresses is, with its id there as the line.
## The reply has "text": the answer.

var who: String = ""
var line: String = ""


func _init(who_value: String = "", line_value: String = "") -> void:
	who = who_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "say"


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who, "line": line}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not SchoolWork.lines(sim, who).has(line) and not SchoolWork.can_ask_whose(sim, who, line):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return SchoolWork.say(sim, who, line)
