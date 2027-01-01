class_name SendPaperCommand
extends NetCommand
## Somebody goes to the third place with the paper, alone or with whoever is named. Where that is, and who goes, is worked out by the host. See March.

var with: String = ""


func _init(with_value: String = "") -> void:
	with = with_value.strip_edges()


func type_name() -> String:
	return "send_paper"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "with": with}


func read(data: Dictionary) -> void:
	with = str(data.get("with", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return March.check_send(sim, with)


func apply(sim: NetworkSim) -> Dictionary:
	return March.send(sim, with)
