class_name TryCopyBackCommand
extends NetCommand
## Put one page back from a copy, beside the one that is there. 0 is the disk in Birgitta's drawer. The reply has "night", "old"
## and "connect".

var id: int = -1


func _init(id_value: int = -1) -> void:
	id = id_value


func type_name() -> String:
	return "try_copy_back"


func to_dict() -> Dictionary:
	return {"type": type_name(), "id": id}


func read(data: Dictionary) -> void:
	id = int(data.get("id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	return CopyWork.check_copy(sim, id, true)


func apply(sim: NetworkSim) -> Dictionary:
	return CopyWork.try_back(sim, id)
