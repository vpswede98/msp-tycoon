class_name PhoneSayCommand
extends NetCommand
## Say one thing in the talk that is going on that night. What there is to say is in the state under "spring", "phone", "night" and "choices". The reply has "says", and "over" when they have hung up.

var line: String = ""


func _init(line_value: String = "") -> void:
	line = line_value.strip_edges()


func type_name() -> String:
	return "phone_say"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "line": line}


func read(data: Dictionary) -> void:
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PhoneNight.check_say(sim, line)


func apply(sim: NetworkSim) -> Dictionary:
	return PhoneNight.say(sim, line)
