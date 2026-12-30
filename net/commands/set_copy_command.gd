class_name SetCopyCommand
extends NetCommand
## Let the patient records be copied, from one computer to a disk, a computer or a machine, and say how many nights are kept.
## The reply has "copy_id".

var from: String = ""
var to: String = ""
var keeps: int = 1


func _init(from_value: String = "", to_value: String = "", keeps_value: int = 1) -> void:
	from = from_value.strip_edges()
	to = to_value.strip_edges()
	keeps = keeps_value


func type_name() -> String:
	return "set_copy"


func to_dict() -> Dictionary:
	return {"type": type_name(), "from": from, "to": to, "keeps": keeps}


func read(data: Dictionary) -> void:
	from = str(data.get("from", "")).strip_edges()
	to = str(data.get("to", "")).strip_edges()
	keeps = int(data.get("keeps", 1))


func validate(sim: NetworkSim) -> Dictionary:
	return CopyWork.check_set(sim, from, to, keeps)


func apply(sim: NetworkSim) -> Dictionary:
	return CopyWork.set_copy(sim, from, to, keeps)
