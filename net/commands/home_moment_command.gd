class_name HomeMomentCommand
extends NetCommand
## Do something at Sippbacken that is done in a moment: "call_alarm", "cord", "password", "cut" (which only asks), "cut_it", or "show", which is to ask Inger Stavling
## to come and look. The reply is that of HomeEnd.moment().

var what: String = ""


func _init(what_value: String = "") -> void:
	what = what_value.strip_edges()


func type_name() -> String:
	return "home_moment"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return HomeEnd.check_moment(sim, what)


func apply(sim: NetworkSim) -> Dictionary:
	return HomeEnd.moment(sim, what)
