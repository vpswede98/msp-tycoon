class_name CopyNowCommand
extends NetCommand
## Make a copy now and not tonight. The reply has "patients".

var id: int = -1


func _init(id_value: int = -1) -> void:
	id = id_value


func type_name() -> String:
	return "copy_now"


func to_dict() -> Dictionary:
	return {"type": type_name(), "id": id}


func read(data: Dictionary) -> void:
	id = int(data.get("id", -1))


func validate(sim: NetworkSim) -> Dictionary:
	return CopyWork.check_copy(sim, id)


func apply(sim: NetworkSim) -> Dictionary:
	return CopyWork.make_now(sim, id)
