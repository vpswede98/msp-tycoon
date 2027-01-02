class_name PhoneRotaCommand
extends NetCommand
## Write on the paper on the office wall who has the phone at night: one of PhoneRota.WHO. The reply has "text": what comes of it.

var who: String = ""


func _init(who_value: String = "") -> void:
	who = who_value.strip_edges()


func type_name() -> String:
	return "phone_rota"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PhoneRota.check(sim, who)


func apply(sim: NetworkSim) -> Dictionary:
	return PhoneRota.write(sim, who)
