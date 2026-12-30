class_name GoToAuctionCommand
extends NetCommand
## Drive to Gävle on the morning of the auction. Jocke comes along. See Auction.


func type_name() -> String:
	return "go_to_auction"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_go(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.go(sim)
