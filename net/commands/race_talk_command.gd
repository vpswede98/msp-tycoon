class_name RaceTalkCommand
extends NetCommand
## Hear what somebody at the gravel pit has to say. The reply has "lines". See RaceTalk.

var who: String = ""


func _init(who_value: String = "") -> void:
	who = who_value


func type_name() -> String:
	return "race_talk"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who}


func read(data: Dictionary) -> void:
	who = str(data.get("who", ""))


func validate(sim: NetworkSim) -> Dictionary:
	return RaceTalk.check(sim, who)


func apply(sim: NetworkSim) -> Dictionary:
	return RaceTalk.hear(sim, who)
