class_name BidCommand
extends NetCommand
## Raise a hand. `kr` has to be the next price, so that nobody bids more than they saw. The reply has "replies": who answers, and with what, in that
## order, and "past_note" the first time it is over the player's own note. See Auction.

var lot: String = ""
var kr: int = 0


func _init(lot_value: String = "", kr_value: int = 0) -> void:
	lot = lot_value.strip_edges()
	kr = kr_value


func type_name() -> String:
	return "bid"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "lot": lot, "kr": kr}


func read(data: Dictionary) -> void:
	lot = str(data.get("lot", "")).strip_edges()
	kr = int(data.get("kr", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_bid(sim, lot, kr)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.raise_hand(sim)
