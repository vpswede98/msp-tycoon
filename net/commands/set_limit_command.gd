class_name SetLimitCommand
extends NetCommand
## Write the highest price for a lot on the back of the catalogue, in kronor and without the fee. 0 is a line through the lot, and -1 rubs it out. See Auction.

var lot: String = ""
var kr: int = 0


func _init(lot_value: String = "", kr_value: int = 0) -> void:
	lot = lot_value.strip_edges()
	kr = kr_value


func type_name() -> String:
	return "set_limit"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "lot": lot, "kr": kr}


func read(data: Dictionary) -> void:
	lot = str(data.get("lot", "")).strip_edges()
	kr = int(data.get("kr", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_limit(sim, lot, kr)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.set_limit(sim, lot, kr)
