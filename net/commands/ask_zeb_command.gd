class_name AskZebCommand
extends NetCommand
## Ask Zeb about something on the drawing, about the place or about what the customer has told him. See ZebCall.can_ask().

var about: String = ""
var what: String = ""
var to: String = ""


func _init(about_value: String = "", what_value: String = "", to_value: String = "") -> void:
	about = about_value.strip_edges()
	what = what_value.strip_edges()
	to = to_value.strip_edges()


func type_name() -> String:
	return "ask_zeb"


## What he does takes as long as it takes: see "minutes" in data/zeb.json.
func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "about": about, "what": what, "to": to}


func read(data: Dictionary) -> void:
	about = str(data.get("about", "")).strip_edges()
	what = str(data.get("what", "")).strip_edges()
	to = str(data.get("to", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if not ZebCall.is_open(sim):
		return refuse("NO_CALL", sim.error_text("ZEB_NO_CALL"))
	if not ZebCall.can_ask(sim).any(func(one: Dictionary) -> bool: return [one["about"], one["what"], one["to"]] == [about, what, to]):
		return refuse("CANNOT_ASK", sim.error_text("ZEB_CANNOT_ASK"), "about")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return ZebCall.ask(sim, about, what, to)
