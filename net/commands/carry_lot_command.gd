class_name CarryLotCommand
extends NetCommand
## Carry one of the things out to the car. The reply has "left": what still stands inside. See Auction.

var lot: String = ""


func _init(lot_value: String = "") -> void:
	lot = lot_value.strip_edges()


func type_name() -> String:
	return "carry_lot"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "lot": lot}


func read(data: Dictionary) -> void:
	lot = str(data.get("lot", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_carry(sim, lot)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.carry(sim, lot)
