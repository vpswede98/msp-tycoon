class_name PayAuctionCommand
extends NetCommand
## Pay at the table by the door. The reply has "bill". See Auction.


func type_name() -> String:
	return "pay_auction"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return Auction.check_pay(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return Auction.pay(sim)
