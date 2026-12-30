class_name LookAtLotCommand
extends NetCommand
## Look closely at one place there: "21/back" for a lot, "wall/rota" for what hangs or stands there, and "paper/fee" for the line about the fee
## in the catalogue. The reply has "text", what is written down of it, and "first". See Auction.

var spot: String = ""


func _init(spot_value: String = "") -> void:
	spot = spot_value.strip_edges()


func type_name() -> String:
	return "look_at_lot"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "spot": spot}


func read(data: Dictionary) -> void:
	spot = str(data.get("spot", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_look(sim, spot)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.look(sim, spot)
