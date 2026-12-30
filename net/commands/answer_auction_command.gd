class_name AnswerAuctionCommand
extends NetCommand
## Say yes or no to the auction Jocke has shown the catalogue of. No is an answer like any other. See Auction.

var yes: bool = false


func _init(yes_value: bool = false) -> void:
	yes = yes_value


func type_name() -> String:
	return "answer_auction"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "yes": yes}


func read(data: Dictionary) -> void:
	yes = bool(data.get("yes", false))


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_answer(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.answer(sim, yes)
