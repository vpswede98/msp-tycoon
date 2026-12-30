class_name PickNotesCommand
extends NetCommand
## Say which two things Zeb writes down before he leaves a customer. Only their ids are sent. See ZebAlone.

var picks: Array = []


func _init(picks_value: Array = []) -> void:
	picks = picks_value.duplicate(true)


func type_name() -> String:
	return "pick_notes"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "picks": picks.duplicate(true)}


func read(data: Dictionary) -> void:
	picks = (data.get("picks", []) as Array).duplicate(true)


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAlone.check_notes(sim, picks)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAlone.pick_notes(sim, picks)
