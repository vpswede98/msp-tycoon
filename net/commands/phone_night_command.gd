class_name PhoneNightCommand
extends NetCommand
## Something done in the night with the phone: one of PhoneNight.DOES. The reply has "says", what is said by it, and "from" and "to", the hour before and after.

var what: String = ""


func _init(what_value: String = "") -> void:
	what = what_value.strip_edges()


func type_name() -> String:
	return "phone_night"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PhoneNight.check(sim, what)


func apply(sim: NetworkSim) -> Dictionary:
	return PhoneNight.act(sim, what)
