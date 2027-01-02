class_name JudgeLineCommand
extends NetCommand
## What becomes of the line that somebody asked about: "his" takes what was suggested, "keep" leaves it, and "same", "look" or "leave" is an answer of the player's own.
## `words` is why it is so, or "". See March.

var line: String = ""
var how: String = ""
var words: String = ""


func _init(line_value: String = "", how_value: String = "", words_value: String = "") -> void:
	line = line_value.strip_edges()
	how = how_value.strip_edges()
	words = words_value.strip_edges()


func type_name() -> String:
	return "judge_line"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line, "how": how, "words": words}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()
	how = str(data.get("how", "")).strip_edges()
	words = str(data.get("words", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return March.check_judge(sim, line, how, words)


func apply(sim: NetworkSim) -> Dictionary:
	return March.judge(sim, line, how, words)
