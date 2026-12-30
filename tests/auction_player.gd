extends RefCounted
## Somebody who goes to the auction in Gävle and does what Jocke says there, for the tests that play a whole story. They want the switch, the antennas
## and the box of chargers, and no more than there is money for.

const WANTS: Dictionary = {"21": 900, "22": 1500, "23": 300}


## Does what this step asks for. Returns what was done, a line for each. A line that begins with "REFUSED" is a fault.
static func act(h: GameHost, step: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	match step:
		"auction_told":
			_do(h, AnswerAuctionCommand.new(true), out)
		"auction_go":
			_do(h, GoToAuctionCommand.new(), out)
		"auction_look":
			for spot: String in Auction.spots():
				_do(h, LookAtLotCommand.new(spot), out)
		"auction_limits":
			for lot: String in Auction.lot_ids():
				_do(h, SetLimitCommand.new(lot, int(WANTS.get(lot, 0))), out)
		"auction_ready":
			_do(h, TalkCommand.new("auctioneer", "ready"), out)
		"auction_sell":
			var its: Dictionary = h.get_state()["firm"]["auction"]
			var next: int = int(its["bid"]["next"])
			var wants: bool = str(its["bid"]["by"]) != Auction.YOU and next <= int(WANTS.get(str(its["lot"]), 0)) and next <= int(its["left"])
			_do(h, BidCommand.new(str(its["lot"]), next) if wants else PassLotCommand.new(str(its["lot"])), out)
		"auction_pay":
			_do(h, PayAuctionCommand.new(), out)
		"auction_yard":
			_do(h, BuyFromJacketCommand.new(false), out)
		"auction_carry":
			_do(h, CarryLotCommand.new(str(h.get_state()["firm"]["auction"]["to_carry"][0])), out)
		"auction_home":
			_do(h, LeaveAuctionCommand.new(), out)
		_:
			out.append("REFUSED nobody knows what to do at " + step)
	return out


static func _do(h: GameHost, command: NetCommand, out: PackedStringArray) -> void:
	var reply: Dictionary = h.submit(command)
	out.append(("AUCTION  " if bool(reply["ok"]) else "REFUSED ") + JSON.stringify(command.to_dict()) + ("" if bool(reply["ok"]) else " " + str(reply["text"])))
