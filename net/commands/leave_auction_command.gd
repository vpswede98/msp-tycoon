class_name LeaveAuctionCommand
extends NetCommand
## Drive home from the auction, before it begins or when everything is in the car. The reply has "place" and "owns". See Auction.


func type_name() -> String:
	return "leave_auction"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_leave(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.leave(sim)
