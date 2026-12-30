class_name PassLotCommand
extends NetCommand
## Nobody more raises a hand. Before anybody has, one of the others begins and the lot goes on: "sold" is {} in the reply. After that the others go on
## until one is left, and it is sold. With `still_in` it is only the seconds that are over: as long as one of them raises a hand the lot goes on, so
## that the player can answer. The reply has "replies", "sold": {"lot", "to", "kr"} and "next", the lot that comes up. See Auction.

var lot: String = ""
var still_in: bool = false


func _init(lot_value: String = "", still_in_value: bool = false) -> void:
	lot = lot_value.strip_edges()
	still_in = still_in_value


func type_name() -> String:
	return "pass_lot"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "lot": lot, "still_in": still_in}


func read(data: Dictionary) -> void:
	lot = str(data.get("lot", "")).strip_edges()
	still_in = bool(data.get("still_in", false))


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_pass(sim, lot)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.let_go(sim, still_in)
