class_name PutCandleCommand
extends NetCommand
## Put a candle down in the churchyard, at one of its places.

var spot: String = ""


func _init(spot_value: String = "") -> void:
	spot = spot_value.strip_edges()


func type_name() -> String:
	return "put_candle"


func to_dict() -> Dictionary:
	return {"type": type_name(), "spot": spot}


func read(data: Dictionary) -> void:
	spot = str(data.get("spot", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return NightGuest.check_candle(sim, spot)


func apply(sim: NetworkSim) -> Dictionary:
	return NightGuest.candle(sim, spot)
