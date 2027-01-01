class_name AnswerRoofsCommand
extends NetCommand
## Say yes or no to what Jocke asks from the roof of our office. No is an answer like any other. The reply has "day" for a yes. See Roofs.

var yes: bool = false


func _init(yes_value: bool = false) -> void:
	yes = yes_value


func type_name() -> String:
	return "answer_roofs"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "yes": yes}


func read(data: Dictionary) -> void:
	yes = bool(data.get("yes", false))


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_answer(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.answer(sim, yes)
