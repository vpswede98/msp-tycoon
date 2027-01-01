class_name WriteWhyCommand
extends NetCommand
## One line beside the paper on the wall: why it was changed. See March.

var text: String = ""


func _init(text_value: String = "") -> void:
	text = text_value.strip_edges()


func type_name() -> String:
	return "write_why"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "text": text}


func read(data: Dictionary) -> void:
	text = str(data.get("text", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return March.check_why(sim, text)


func apply(sim: NetworkSim) -> Dictionary:
	March.write_why(sim, text)
	return {}
