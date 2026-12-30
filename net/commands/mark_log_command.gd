class_name MarkLogCommand
extends NetCommand
## Put a ring round a line of the router's log, or take it away. It takes no time.

var line_id: String = ""


func _init(line_id_value: String = "") -> void:
	line_id = line_id_value.strip_edges()


func type_name() -> String:
	return "mark_log"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line_id": line_id}


func read(data: Dictionary) -> void:
	line_id = str(data.get("line_id", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return Knocks.check_mark(sim, line_id)


func apply(sim: NetworkSim) -> Dictionary:
	return Knocks.mark(sim, line_id)
