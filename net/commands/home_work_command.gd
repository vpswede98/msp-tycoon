class_name HomeWorkCommand
extends NetCommand
## Work at something with the hands at Sippbacken: `what` and `how` as in "works" of data/home_day.json, and `with_whom` for whoever takes the other end, or "". The
## clock there moves with this and with nothing else. The reply is that of HomeWork.work(): from when to when, what happened in the house meanwhile, and what
## made it longer.

var what: String = ""
var how: String = ""
var with_whom: String = ""


func _init(what_value: String = "", how_value: String = "", with_value: String = "") -> void:
	what = what_value.strip_edges()
	how = how_value.strip_edges()
	with_whom = with_value.strip_edges()


func type_name() -> String:
	return "home_work"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what, "how": how, "with_whom": with_whom}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()
	how = str(data.get("how", "")).strip_edges()
	with_whom = str(data.get("with_whom", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return HomeWork.check(sim, what, how, with_whom)


func apply(sim: NetworkSim) -> Dictionary:
	return HomeWork.work(sim, what, how, with_whom)
