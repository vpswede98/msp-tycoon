class_name SignFormCommand
extends NetCommand
## Put a name on the form from Zeb's school: "player" or whoever is employed. A week later the same form is signed. See March.

var who: String = ""


func _init(who_value: String = "") -> void:
	who = who_value.strip_edges()


func type_name() -> String:
	return "sign_form"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return March.check_sign(sim, who)


func apply(sim: NetworkSim) -> Dictionary:
	return March.sign(sim, who)
