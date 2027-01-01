class_name ReadLetterCommand
extends NetCommand
## Open one of the two letters of January, "homes" or "shop", or the one about the street, "street". The reply is the letter: "from", "how" and "lines". See SpringJob.

var which: String = ""


func _init(which_value: String = "") -> void:
	which = which_value.strip_edges()


func type_name() -> String:
	return "read_letter"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "which": which}


func read(data: Dictionary) -> void:
	which = str(data.get("which", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return PhoneWeek.check_read(sim) if which == PhoneWeek.LETTER else SpringJob.check_read(sim, which)


func apply(sim: NetworkSim) -> Dictionary:
	return PhoneWeek.read_letter(sim) if which == PhoneWeek.LETTER else SpringJob.read_letter(sim, which)
