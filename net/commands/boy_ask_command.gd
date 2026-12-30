class_name BoyAskCommand
extends NetCommand
## Ask Lars-Åke to look at something: "lamp", "box" or "label". In any order. See ZebAway.

var ask: String = ""


func _init(ask_value: String = "") -> void:
	ask = ask_value.strip_edges()


func type_name() -> String:
	return "boy_ask"


## It takes as long as it takes: see "minutes" in data/zeb_away.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "ask": ask}


func read(data: Dictionary) -> void:
	ask = str(data.get("ask", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ZebAway.check_ask(sim, ask)


func apply(sim: NetworkSim) -> Dictionary:
	return ZebAway.ask(sim, ask)
