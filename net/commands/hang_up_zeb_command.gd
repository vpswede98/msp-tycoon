class_name HangUpZebCommand
extends NetCommand
## End the call: "done" when everything works, "tomorrow" when he should go home and ring from there again.

var how: String = ""


func _init(how_value: String = "") -> void:
	how = how_value.strip_edges()


func type_name() -> String:
	return "hang_up_zeb"


## What he does takes as long as it takes: see "minutes" in data/zeb.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "how": how}


func read(data: Dictionary) -> void:
	how = str(data.get("how", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not ZebCall.is_open(sim):
		return refuse("NO_CALL", sim.error_text("ZEB_NO_CALL"))
	if not ZebCall.can_end(sim).any(func(one: Dictionary) -> bool: return str(one["how"]) == how):
		return refuse("NOT_DONE", sim.error_text("ZEB_NOT_DONE" if how == "done" else "ZEB_IS_DONE"), "how")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return ZebCall.hang_up(sim, how)
