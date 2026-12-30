extends "res://tests/case_care.gd"
## Base for the tests of the auction in Gävle. at("told"), at("going"), at("looking"), at("selling"), at("paying"), at("yard") and at("over") give a
## host at that point, played there through the host from a real save (tests/saves/v7_nobody.json) with the auction switched on.
##
## The switch is for sale, as when there is a command line. At "selling" three limits are written and the first lot is up. At "paying" lots 21, 23 and 25 are the player's, and lot 24 is the man in the blue
## jacket's. At "yard" they are paid. There is another way to get there with yard_without_switch(), where the jacket has bought lot 21 and offers it.

const STAGES: PackedStringArray = ["told", "going", "looking", "selling", "paying", "yard", "over"]
const LIMITS: Dictionary = {"21": 900, "22": 0, "25": 300}


## case_care switches its own stories. Here only the auction is on, so that every evening before it is free.
func auction_opened(console: bool = true) -> void:
	opened()
	Care.forced = 0
	Auction.forced = 1
	Auction.forced_console = 1 if console else 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Auction.forced = -1
		Auction.forced_console = -1
		Care.forced = -1


func at(stage: Variant, who: String = "nobody") -> GameHost:
	if not STAGES.has(str(stage)):
		return super(stage, who)
	auction_opened(Auction.forced_console != 0)
	var key: String = "auction_%s_%d" % [stage, Auction.forced_console]
	if not _kept.has(key):
		var h: GameHost
		if str(stage) == "told":
			h = host()
			check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
			until_told(h)
		else:
			h = at(STAGES[STAGES.find(str(stage)) - 1])
			call("to_" + str(stage), h)
		equal(auction(h).get("state", "nothing"), str(stage), "the auction has come to it")
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % stage)
	return out


func auction(h: GameHost) -> Dictionary:
	return firm(h).get("auction", {})


## Home every evening until Jocke comes with the catalogue.
func until_told(h: GameHost, days: int = 200) -> void:
	go(h, "garage")
	for _day: int in days:
		if h._sim.firm.auction.is_on():
			return
		does(h, EndDayCommand.new())
	check(false, "he never comes with it: %s" % firm(h)["date"]["text"])


func to_going(h: GameHost) -> void:
	does(h, AnswerAuctionCommand.new(true))


## The Saturday, and the way there.
func to_looking(h: GameHost) -> void:
	for _day: int in 6:
		if h._sim.firm.day == h._sim.firm.auction.day:
			break
		does(h, EndDayCommand.new())
	does(h, GoToAuctionCommand.new())


## Everything has been looked at, three limits are written, and she has been told to begin.
func to_selling(h: GameHost) -> void:
	for spot: String in Auction.spots():
		does(h, LookAtLotCommand.new(spot))
	for lot: String in Auction.lot_ids().filter(func(id: String) -> bool: return LIMITS.has(id)):
		does(h, SetLimitCommand.new(lot, LIMITS[lot]))
	does(h, StartSellingCommand.new())


func to_paying(h: GameHost) -> void:
	bids(h, ["21", "23", "25"])


## Bids on these until they are the player's, and lets the others go.
func bids(h: GameHost, wanted: Array) -> void:
	for lot: String in Auction.lot_ids():
		if wanted.has(lot):
			win(h, lot)
		else:
			let_go(h, lot)


## Raises a hand for this lot until nobody answers, and lets the hammer fall. Returns the price.
func win(h: GameHost, lot: String) -> int:
	for _time: int in 40:
		if str(auction(h)["bid"]["by"]) == "you":
			break
		does(h, BidCommand.new(lot, int(auction(h)["bid"]["next"])))
	return int(does(h, PassLotCommand.new(lot))["sold"]["kr"])


## Lets it go, and lets the others do what they like with it. Returns who got it and for how much.
func let_go(h: GameHost, lot: String) -> Dictionary:
	for _time: int in 3:
		var gone: Dictionary = does(h, PassLotCommand.new(lot))["sold"]
		if not gone.is_empty():
			return gone
	check(false, "lot %s is never sold" % lot)
	return {}


func to_yard(h: GameHost) -> void:
	does(h, PayAuctionCommand.new())


## The other way out there: the jacket has lot 21 and would sell it on.
func yard_without_switch() -> GameHost:
	var h: GameHost = at("selling")
	bids(h, ["25"])
	to_yard(h)
	return h


func to_over(h: GameHost) -> void:
	if not (auction(h)["offer"] as Dictionary).is_empty():
		does(h, BuyFromJacketCommand.new(false))
	for lot: String in auction(h)["to_carry"]:
		does(h, CarryLotCommand.new(lot))
	does(h, LeaveAuctionCommand.new())
