class_name BuyFromJacketCommand
extends NetCommand
## Answer the man in the blue jacket, who sells one of his things again out in the yard. See Auction.

var yes: bool = false


func _init(yes_value: bool = false) -> void:
	yes = yes_value


func type_name() -> String:
	return "buy_from_jacket"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "yes": yes}


func read(data: Dictionary) -> void:
	yes = bool(data.get("yes", false))


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_offer(sim, yes)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.answer_jacket(sim, yes)
