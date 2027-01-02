class_name ShopLookCommand
extends NetCommand
## Look closely at one thing in the packing room. The reply has "text" and "first". See ShopDay.

var spot: String = ""


func _init(spot_value: String = "") -> void:
	spot = spot_value.strip_edges()


func type_name() -> String:
	return "shop_look"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "spot": spot}


func read(data: Dictionary) -> void:
	spot = str(data.get("spot", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return ShopDay.check_look(sim, spot)


func apply(sim: NetworkSim) -> Dictionary:
	return ShopDay.look(sim, spot)
