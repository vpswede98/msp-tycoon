class_name HomeAskCommand
extends NetCommand
## Ask whoever came along to Sippbacken to do something on their own: `what` as in "own" of data/home_day.json, and `how` for what can be done in several ways. The
## reply is that of HomeOwn.ask(). It takes none of the player's time.

var what: String = ""
var how: String = ""


func _init(what_value: String = "", how_value: String = "") -> void:
	what = what_value.strip_edges()
	how = how_value.strip_edges()


func type_name() -> String:
	return "home_ask"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "what": what, "how": how}


func read(data: Dictionary) -> void:
	what = str(data.get("what", "")).strip_edges()
	how = str(data.get("how", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return HomeOwn.check(sim, what, how)


func apply(sim: NetworkSim) -> Dictionary:
	return HomeOwn.ask(sim, what, how)
