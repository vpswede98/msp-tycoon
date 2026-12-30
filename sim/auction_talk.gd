class_name AuctionTalk
extends RefCounted
## What is said at the auction, by whoever stands there. The words are in data/auction_talk.json, in the same shape as everybody else's, and are
## asked for with "auction/" first: SiteTalk.at("auction/po/first"). What has been said is kept in the clinic's "heard" like the rest, as "auction/po/first".
##
## fill() puts the numbers in. Every number in a line comes from data/auction.json or from the state.

const PATH := "res://data/auction_talk.json"
const LOOKING: PackedStringArray = ["auctioneer", "clerk", "jacket", "harbour", "po", "jocke"]
## What the numbers she calls out are made of. See spoken().
const ONES: PackedStringArray = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen",
		"sixteen", "seventeen", "eighteen", "nineteen"]
const TENS: PackedStringArray = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


static func at(parts: PackedStringArray) -> Variant:
	var found: Variant = OutWork.read_file(PATH)
	for part: String in parts:
		if found is Array:
			var with_id: Array = (found as Array).filter(func(line: Variant) -> bool: return line is Dictionary and str((line as Dictionary).get("id", "")) == part)
			found = null if with_id.is_empty() else with_id[0]
		elif found is Dictionary:
			found = (found as Dictionary).get(part, null)
	return found


## What has been said is kept under this. Jocke talks in other places too, and what he said there is not said here.
static func key(sim: NetworkSim, who: String, topic: String) -> String:
	return ("auction/" if sim.place == Auction.SITE else "") + who + "/" + topic


static func _of(state: Dictionary) -> Dictionary:
	return state["firm"]["auction"]


static func _heard(state: Dictionary, what: String) -> bool:
	return SiteTalk.has_heard(state, "auction/" + what)


## Who can be talked to. While she sells nobody talks.
static func present(state: Dictionary) -> Array[String]:
	match str(_of(state)["state"]):
		Auction.LOOKING:
			return Array(Array(LOOKING), TYPE_STRING, "", null)
		Auction.PAYING:
			return ["clerk", "harbour", "po"]
		Auction.YARD:
			return ["jacket", "jocke", "harbour", "po"]
	return []


static func topic(state: Dictionary, who: String) -> String:
	var its: Dictionary = _of(state)
	var is_sold: bool = str(its["state"]) in [Auction.PAYING, Auction.YARD]
	match who:
		"clerk":
			return "pay" if str(its["state"]) == Auction.PAYING else "first"
		"jacket":
			if str(its["state"]) == Auction.YARD:
				return "bye" if (its["offer"] as Dictionary).is_empty() else "offer_" + str(its["offer"]["lot"])
		"jocke":
			if str(its["state"]) == Auction.YARD:
				return "yard" if (its["sold"] as Dictionary).values().any(func(one: Dictionary) -> bool: return str(one["to"]) == Auction.YOU) else "yard_empty"
		"harbour":
			if is_sold:
				return "after_lost" if _went_to(its, Auction.DISHES) != Auction.HARBOUR else "after_both" if _went_to(its, Auction.POWER_BOXES) == Auction.HARBOUR else "after_dishes"
			if bool(its["told_harbour"]):
				return "told"
		"po":
			if is_sold:
				return "after" if not _heard(state, "po/after") else ""
			# Whoever says nothing and stands there hears one thing more, and then he looks out of the window.
			return "first" if not _heard(state, "po/first") else "coffee" if not _heard(state, "po/coffee") else ""
	return "first" if not _heard(state, who + "/first") else "again"


static func _went_to(its: Dictionary, lot: String) -> String:
	return str((its["sold"].get(lot, {}) as Dictionary).get("to", ""))


## What the player can say. A question that has been answered is not asked again.
static func says(state: Dictionary, who: String) -> Array[String]:
	var its: Dictionary = _of(state)
	var seen: Array = its["seen"]
	var out: Array[String] = []
	if str(its["state"]) == Auction.YARD:
		if who == "jacket" and not (its["offer"] as Dictionary).is_empty():
			out = ["yes", "no"]
		return out
	if str(its["state"]) != Auction.LOOKING:
		return out
	match who:
		"auctioneer":
			return ["ready"]
		"jacket":
			out = ["what", "then"]
		"harbour":
			out = ["what"]
			if bool(its["knows_boxes"]):
				out.append("power")
		"po":
			if seen.has("21/top"):
				out.append("switch")
			if seen.has("wall/rota"):
				out.append("names")
			out.append_array(["now", "mug"])
		"jocke":
			for lot: String in Auction.lot_ids():
				if seen.any(func(spot: String) -> bool: return spot.begins_with(lot + "/")):
					out.append(lot)
	return out.filter(func(line: String) -> bool: return not _heard(state, who + "/say/" + line))


## What a line leads to is asked here first, before anything of it is said.
static func check(sim: NetworkSim, who: String, line: String) -> Dictionary:
	if sim.place == Auction.SITE and who == Auction.JACKET and line in ["yes", "no"]:
		return Auction.check_offer(sim, line == "yes")
	return NetCommand.accept()


## After every word that has been said there. Returns what the reply gets as well: "ready" is the same as StartSellingCommand, and "yes" and "no" to the
## man in the blue jacket the same as BuyFromJacketCommand.
static func note_talk(sim: NetworkSim, who: String, what: String) -> Dictionary:
	if sim.place != Auction.SITE:
		return {}
	var its: Auction = sim.firm.auction
	match who + "/" + what:
		"clerk/first", "clerk/pay":
			its.knows_fee = true
		"harbour/say/power":
			its.told_harbour = true
		"po/say/switch":
			its.password = true
		"auctioneer/say/ready":
			return Auction.start_selling(sim)
		"jacket/say/yes", "jacket/say/no":
			return Auction.answer_jacket(sim, what == "say/yes")
	return {}


# ---------------------------------------------------------------------------
# The numbers in the words

## Fill in what stands in curly brackets in any of the auction's words.
static func fill(text: String, state: Dictionary) -> String:
	var its: Dictionary = _of(state)
	var its_bill: Dictionary = its["bill"]
	return text.format({"date": its["date"], "fee": int(Auction.value("fee")), "percent": int(Auction.value("fee")), "password": str(Auction.value("password")),
			"price": SchoolWork.kr(int(its_bill["price"])), "fee_kr": SchoolWork.kr(int(its_bill["fee"])), "sum": SchoolWork.kr(int(its_bill["sum"])),
			"kr": SchoolWork.kr(int((its["offer"] as Dictionary).get("kr", 0))), "harbour_stop": SchoolWork.kr(int(Auction.lot_info(Auction.DISHES)["stops"][Auction.HARBOUR]))})


## What she says when a lot comes up, when somebody has bid, and when the hammer has fallen. `at` picks one of several ways to say the same.
static func calls(lot: String) -> String:
	return str(_selling()["calls"][lot]).format({"start": spoken(int(Auction.lot_info(lot)["start"]))})


static func calls_bid(who: String, kr: int, at_index: int = 0) -> String:
	var ways: Array = _selling()[who]
	return _with_a_capital(str(ways[at_index % ways.size()]).format({"kr": spoken(kr)}))


static func calls_sold(who: String, kr: int) -> String:
	return str(_selling()["sold"][who]).format({"kr": _with_a_capital(spoken(kr))})


static func _selling() -> Dictionary:
	return Auction.words()["selling"]


static func _with_a_capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## A price as she says it: 1150 is "eleven hundred and fifty".
static func spoken(kr: int) -> String:
	if kr >= 2000 or (kr >= 1000 and kr % 1000 == 0):
		@warning_ignore("integer_division")
		return (_below_hundred(kr / 1000) + " thousand " + (spoken(kr % 1000) if kr % 1000 > 0 else "")).strip_edges()
	@warning_ignore("integer_division")
	var hundreds: int = kr / 100
	if hundreds == 0:
		return _below_hundred(kr)
	return _below_hundred(hundreds) + " hundred" + (" and " + _below_hundred(kr % 100) if kr % 100 > 0 else "")


static func _below_hundred(number: int) -> String:
	if number < 20:
		return ONES[number]
	@warning_ignore("integer_division")
	return TENS[number / 10] + ("-" + ONES[number % 10] if number % 10 > 0 else "")
