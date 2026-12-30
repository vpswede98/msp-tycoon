class_name StartSellingCommand
extends NetCommand
## Tell the auctioneer to go ahead. It is eleven, and the first lot comes up. The reply has "lot" and "bid". See Auction.


func type_name() -> String:
	return "start_selling"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_start(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.start_selling(sim)
