class_name AnswerMumCommand
extends NetCommand
## Answer Zeb's mother, who is on the phone: "two_days" for two afternoons a week until Christmas, "as_now" to go on if he passes his test. See ZebAlone.

var choice: String = ""


func _init(choice_value: String = "") -> void:
	choice = choice_value.strip_edges()


func type_name() -> String:
	return "answer_mum"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "choice": choice}


func read(data: Dictionary) -> void:
	choice = str(data.get("choice", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAlone.check_mum(sim, choice)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAlone.answer_mum(sim, choice)
