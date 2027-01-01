class_name ShopDriveCommand
extends NetCommand
## Drive to the other end of the telephone: "table" for the packing room at Barometerboden, or "ours". Whoever is with us takes the other end. The reply has "place" and "clock".

var to: String = ""


func _init(to_value: String = "") -> void:
	to = to_value.strip_edges()


func type_name() -> String:
	return "shop_drive"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "to": to}


func read(data: Dictionary) -> void:
	to = str(data.get("to", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ShopDay.check_drive(sim, to)


func apply(sim: NetworkSim) -> Dictionary:
	return ShopDay.drive(sim, to)
