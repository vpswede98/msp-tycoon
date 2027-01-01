class_name MountDishCommand
extends NetCommand
## Put up the next piece on the roof: "band1", "band2" or "dish". The reply has "mounted", how many hang there. See Roofs.

var part: String = ""


func _init(part_value: String = "") -> void:
	part = part_value


func type_name() -> String:
	return "mount_dish"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "part": part}


func read(data: Dictionary) -> void:
	part = str(data.get("part", ""))


func validate(sim: NetworkSim) -> Dictionary:
	return Roofs.check_mount(sim, part)


func apply(sim: NetworkSim) -> Dictionary:
	return Roofs.mount(sim, part)
