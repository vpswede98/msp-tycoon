class_name Auction
extends RefCounted
## The auction in Gävle: a Saturday morning in what was somebody else's firm. Jocke comes with the catalogue on an evening before it, and the
## player looks at the back of things, writes the highest price for each on the catalogue, and raises a hand or does not.
##
## This class holds the state, the bidding and what comes of it. When it happens is in AuctionDays, what is said there in AuctionTalk, and what
## Jocke wants next in GuideAuction. The lots, the stops and the prices are in data/auction.json. Nothing of it is left to chance.

const PATH := "res://data/auction.json"
const WORDS := "res://data/auction_words.json"
## The place on the map, and in "place" of the state while the player is there.
const SITE := "auction"

const NONE := "none"        ## nobody has said anything of it
const TOLD := "told"        ## Jocke has shown the catalogue, and waits for an answer
const NO := "no"            ## the player said no, or did not go
const GOING := "going"      ## agreed, and on that morning the way there
const LOOKING := "looking"
const SELLING := "selling"
const PAYING := "paying"
const YARD := "yard"
const OVER := "over"
const STATES: PackedStringArray = ["none", "told", "no", "going", "looking", "selling", "paying", "yard", "over"]
## While the player is there.
const THERE: PackedStringArray = ["looking", "selling", "paying", "yard"]

const YOU := "you"
const JACKET := "jacket"
const HARBOUR := "harbour"
## Who a lot goes to that nobody wants.
const NOBODY := "nobody"

const SWITCH_LOT := "21"
const DISHES := "22"
const POWER_BOXES := "23"
const COFFEE := "25"
## The switch from lot 21 as it stands in our office. See put_out().
const K24 := "o_k24"
## The line in the catalogue about what is added to every price, as something that has been looked at.
const FEE_LINE := "paper/fee"
## A price that has been rubbed out again.
const RUBBED_OUT := -1

## For a test: 1 lets it come and 0 does not, whatever the data says. -1 asks the data.
static var forced: int = -1
## The same for the switch that only talks, which is in nobody's way until there is something to type on.
static var forced_console: int = -1

var state: String = NONE
## The Saturday it is, and the evening the catalogue came.
var day: int = -1
var told_day: int = -1
## What has been looked at, as "21/back" and "wall/rota".
var seen: Array = []
## The player's own note: {lot: kr}, without the fee. 0 is a line through it.
var limits: Dictionary = {}
## The lots where the player has bid over the note.
var past: Array = []
## What is being sold now, or "", and the bid that stands: "by" is "" until somebody has answered her.
var lot: String = ""
var bid: Dictionary = {}
var sold: Dictionary = {}
var told_harbour: bool = false
var password: bool = false
var knows_fee: bool = false
var paid: bool = false
var carried: Array = []
## What the man in the blue jacket would sell again out in the yard: {} or {"lot", "kr"}.
var offer: Dictionary = {}
## What came home, once it is over.
var owns_lots: Array = []


## Whether it comes at all: "open_auction" in data/site_work.json.
static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_auction", false))


## Whether the switch from the auction can be used: "open_console" in data/site_work.json. Until then it is nowhere to be seen.
static func is_console_open() -> bool:
	return forced_console == 1 if forced_console != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_console", false))


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)


## Those that are still for sale when we come. The switch went at nine, with the furniture, for as long as there is nothing to type to it on.
static func lot_ids() -> Array[String]:
	return every_lot().filter(func(id: String) -> bool: return id != SWITCH_LOT or is_console_open())


static func every_lot() -> Array[String]:
	var out: Array[String] = []
	for one: Dictionary in value("lots") as Array:
		out.append(str(one["id"]))
	return out


## The first page of the catalogue: its words, with what was sold at nine under "before".
static func catalogue_page(date: String) -> Dictionary:
	var page: Dictionary = (words()["catalogue"] as Dictionary).duplicate(true)
	var still: Array[String] = lot_ids()
	for one: Dictionary in value("lots") as Array:
		if not still.has(str(one["id"])):
			(page["before"] as Array).append({"id": str(one["id"]), "name": words()["lots"][one["id"]]["name"]})
	page["when"] = str(page["when"]).format({"date": date, "before": (page["before"] as Array).size(), "first": still[0], "last": still[-1]})
	return page


static func lot_info(id: String) -> Dictionary:
	for one: Dictionary in value("lots") as Array:
		if str(one["id"]) == id:
			return one
	return {}


## Everything there that can be looked at, as the ids in `seen`.
static func spots(lots: Array[String] = lot_ids()) -> Array[String]:
	var out: Array[String] = [FEE_LINE]
	for one: Dictionary in value("lots") as Array:
		if not lots.has(str(one["id"])):
			continue
		for spot: String in one["looks"] as Array:
			out.append(str(one["id"]) + "/" + spot)
	for spot: String in value("walls") as Array:
		out.append("wall/" + spot)
	return out


# ---------------------------------------------------------------------------
# For the rest of the game

## True when this lot came home with the player. For anything in the game that has the state.
static func owns(state_now: Dictionary, id: String) -> bool:
	return ((((state_now["firm"] as Dictionary).get("auction", {}) as Dictionary).get("owns", [])) as Array).has(id)


## True from the evening the catalogue has come.
func is_on() -> bool:
	return state != NONE


func is_there() -> bool:
	return THERE.has(state)


## Nothing more comes of it: turned down, or home again.
func is_past() -> bool:
	return state in [NO, OVER]


## The shop has the switch second-hand once the auction is past without it.
static func is_for_sale(firm: Firm) -> bool:
	return is_console_open() and firm.auction.is_past() and not firm.auction.owns_lots.has(SWITCH_LOT)


## The switch from lot 21 stands in our office when we own it and there is something to type to it on. Asked when it comes home, every morning and
## after a save has been read, so that a game from before there was a command line gets it too.
static func put_out(sim: NetworkSim) -> void:
	if is_console_open() and sim.firm.auction.owns_lots.has(SWITCH_LOT) and sim.has_device(K24) and not sim.is_present(K24):
		sim.dev(K24).present = true
		sim._settle()


# ---------------------------------------------------------------------------
# Money

static func step_over(kr: int) -> int:
	for one: Dictionary in value("steps") as Array:
		if not one.has("under") or kr < int(one["under"]):
			return int(one["by"])
	return 0


static func fee_on(kr: int) -> int:
	@warning_ignore("integer_division")
	return kr * int(value("fee")) / 100


## What the player has bought in the hall so far, without the fee.
func bought() -> int:
	return _from_the_hall().reduce(func(sum: int, id: String) -> int: return sum + int(sold[id]["kr"]), 0)


## The lots that are on the player's bill. What was bought out in the yard is paid there.
func _from_the_hall() -> Array:
	return lot_ids().filter(func(id: String) -> bool: return sold.has(id) and str(sold[id]["to"]) == YOU and not (sold[id] as Dictionary).has("from"))


func _mine() -> Array:
	return lot_ids().filter(func(id: String) -> bool: return sold.has(id) and str(sold[id]["to"]) == YOU)


func bill() -> Dictionary:
	var lines: Array = _from_the_hall().map(func(id: String) -> Dictionary: return {"lot": id, "name": lot_name(id), "kr": int(sold[id]["kr"])})
	var sum: int = bought()
	return {"lines": lines, "price": sum, "percent": int(value("fee")), "fee": fee_on(sum), "sum": sum + fee_on(sum)}


## Whether there is money for this price on top of what has been bought, with the fee on all of it.
func has_money_for(money: int, kr: int) -> bool:
	return bought() + kr + fee_on(bought() + kr) <= money


static func lot_name(id: String) -> String:
	return str((words()["lots"][id] as Dictionary)["short"])


# ---------------------------------------------------------------------------
# Yes or no, and there

static func _refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


static func check_answer(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if sim.firm.auction.state == TOLD else _refuse(sim, "AUCTION_NOT_ASKED")


static func answer(sim: NetworkSim, yes: bool) -> Dictionary:
	sim.firm.auction.state = GOING if yes else NO
	return {}


static func check_go(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	if its.state != GOING:
		return _refuse(sim, "UNKNOWN_PLACE")
	return NetCommand.accept() if sim.firm.day == its.day else _refuse(sim, "AUCTION_NOT_TODAY", {"date": GameDate.of(its.day)["text"]})


static func go(sim: NetworkSim) -> Dictionary:
	OutWork.leave(sim)
	Sites.put_in_place(sim, SITE)
	sim.place = SITE
	sim.firm.clock += int(value("drive"))
	sim.firm.auction.state = LOOKING
	return {"place": SITE}


static func _check_there(sim: NetworkSim, wanted: Array) -> Dictionary:
	var now: String = sim.firm.auction.state
	if sim.place != SITE or not THERE.has(now):
		return _refuse(sim, "AUCTION_NOT_THERE")
	if wanted.has(now):
		return NetCommand.accept()
	return _refuse(sim, "AUCTION_" + now.to_upper(), {"lot": sim.firm.auction.lot})


# ---------------------------------------------------------------------------
# Looking, and the note

static func check_look(sim: NetworkSim, spot: String) -> Dictionary:
	if not spots().has(spot):
		return _refuse(sim, "AUCTION_NOTHING_THERE", {}, "spot")
	# The catalogue is in the player's hand from the evening it came.
	if spot == FEE_LINE and sim.firm.auction.state in [TOLD, GOING]:
		return NetCommand.accept()
	return _check_there(sim, Array(THERE))


## The reply has "text": what is written on the catalogue, or what the player says of the wall. "first" is true the first time.
static func look(sim: NetworkSim, spot: String) -> Dictionary:
	var its: Auction = sim.firm.auction
	var first: bool = not its.seen.has(spot)
	if first:
		its.seen.append(spot)
	if spot == FEE_LINE:
		its.knows_fee = true
	return {"text": its.found_text(spot), "first": first}


## What has been found in one place. The two power boxes are only told for what they are by whoever has seen what they belong to.
func found_text(spot: String) -> String:
	if spot == FEE_LINE:
		return str(words()["catalogue"]["fee"]).format({"fee": int(value("fee"))})
	var part: Dictionary = words()["wall" if spot.begins_with("wall/") else "found"]
	return str(part.get(spot + "+", "") if knows_boxes() and part.has(spot + "+") else part[spot])


## The player has seen that the antennas lack two boxes, and two boxes that nobody knows what they are for.
func knows_boxes() -> bool:
	return seen.has("22/cables") and seen.has("23/box")


static func check_limit(sim: NetworkSim, id: String, kr: int) -> Dictionary:
	var its: Auction = sim.firm.auction
	if not lot_ids().has(id):
		return _refuse(sim, "AUCTION_NO_LOT", {}, "lot")
	if kr < RUBBED_OUT or kr > int(value("most")):
		return _refuse(sim, "AUCTION_BAD_PRICE", {"most": SchoolWork.kr(int(value("most")))}, "kr")
	if its.sold.has(id):
		return _refuse(sim, "AUCTION_SOLD", {"lot": id}, "lot")
	if its.lot == id:
		return _refuse(sim, "AUCTION_IS_UP", {"lot": id}, "lot")
	return NetCommand.accept() if its.state == GOING else _check_there(sim, [LOOKING, SELLING])


static func set_limit(sim: NetworkSim, id: String, kr: int) -> Dictionary:
	if kr == RUBBED_OUT:
		sim.firm.auction.limits.erase(id)
	else:
		sim.firm.auction.limits[id] = kr
	return {}


# ---------------------------------------------------------------------------
# The bidding

static func check_start(sim: NetworkSim) -> Dictionary:
	return _check_there(sim, [LOOKING])


static func start_selling(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	its.state = SELLING
	sim.firm.clock = maxi(sim.firm.clock, GameDate.minutes_of(str(value("begins"))))
	its._call_up(lot_ids()[0])
	return {"lot": its.lot, "bid": its.bid.duplicate()}


func _call_up(id: String) -> void:
	lot = id
	bid = {"by": "", "kr": 0, "next": int(lot_info(id)["start"])} if id != "" else {}


func _raise(who: String) -> Dictionary:
	var kr: int = int(bid["next"])
	bid = {"by": who, "kr": kr, "next": kr + step_over(kr)}
	return {"by": who, "kr": kr}


## The highest this one goes for the lot that is up.
func _stop_of(who: String) -> int:
	var info: Dictionary = lot_info(lot)
	if told_harbour and (info.get("told", {}) as Dictionary).has(who):
		return int(info["told"][who])
	return int((info["stops"] as Dictionary).get(who, 0))


## Everybody but the player and whoever stands highest may raise a hand once, in the order they stand. Returns [{"by", "kr"}].
func _round() -> Array:
	var out: Array = []
	for who: String in value("rivals") as Array:
		if str(bid["by"]) != who and int(bid["next"]) <= _stop_of(who):
			out.append(_raise(who))
	return out


static func check_bid(sim: NetworkSim, id: String, kr: int) -> Dictionary:
	var its: Auction = sim.firm.auction
	var there: Dictionary = _check_there(sim, [SELLING])
	if not bool(there["ok"]):
		return there
	if id != its.lot:
		return _refuse(sim, "AUCTION_OTHER_LOT", {"lot": its.lot}, "lot")
	if str(its.bid["by"]) == YOU:
		return _refuse(sim, "AUCTION_YOURS", {}, "lot")
	if kr != int(its.bid["next"]):
		return _refuse(sim, "AUCTION_NEXT", {"next": SchoolWork.kr(int(its.bid["next"]))}, "kr")
	if not its.has_money_for(sim.firm.money, kr):
		return _refuse(sim, "AUCTION_NO_MONEY" if its.bought() == 0 else "AUCTION_NO_MONEY_LEFT", {"money": SchoolWork.kr(sim.firm.money), "next": SchoolWork.kr(kr),
				"with_fee": SchoolWork.kr(kr + fee_on(kr)), "bought": SchoolWork.kr(its.bought() + fee_on(its.bought()))}, "kr")
	return NetCommand.accept()


## The player raises a hand. The reply has "replies": who answers, in that order, and "past_note" the first time it is over the player's own note.
static func raise_hand(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	its._raise(YOU)
	var over: bool = its.limits.has(its.lot) and int(its.bid["kr"]) > int(its.limits[its.lot]) and not its.past.has(its.lot)
	if over:
		its.past.append(its.lot)
	return {"replies": its._round(), "past_note": over}


static func check_pass(sim: NetworkSim, id: String) -> Dictionary:
	var there: Dictionary = _check_there(sim, [SELLING])
	if not bool(there["ok"]):
		return there
	return NetCommand.accept() if id == sim.firm.auction.lot else _refuse(sim, "AUCTION_OTHER_LOT", {"lot": sim.firm.auction.lot}, "lot")


## Nobody more raises a hand. While nobody has answered her at all it is one of the others who begins, and the lot goes on: then "sold" is {}. After
## that they go on against each other until one is left, and the hammer falls. "replies" has all of it in order, and "next" the lot that comes up.
## `still_in` is true when only the seconds are over and the player has not said no: if one of the others raises a hand then, the lot goes on.
static func let_go(sim: NetworkSim, still_in: bool = false) -> Dictionary:
	var its: Auction = sim.firm.auction
	var opens: bool = str(its.bid["by"]) == ""
	var replies: Array = its._round()
	if (opens or (still_in and str(its.bid["by"]) != YOU)) and not replies.is_empty():
		return {"replies": replies, "sold": {}, "next": its.lot}
	if not opens and str(its.bid["by"]) != YOU:
		var more: Array = replies
		while not more.is_empty():
			more = its._round()
			replies.append_array(more)
	var gone: Dictionary = {"to": NOBODY if str(its.bid["by"]) == "" else str(its.bid["by"]), "kr": int(its.bid["kr"])}
	var id: String = its.lot
	its.sold[id] = gone
	sim.firm.clock += int(value("minutes_a_lot"))
	var at: int = lot_ids().find(id) + 1
	its._call_up(lot_ids()[at] if at < lot_ids().size() else "")
	if its.lot == "":
		its._after_the_last()
	return {"replies": replies, "sold": gone.merged({"lot": id}), "next": its.lot}


## Whoever has bought nothing has nothing to do at the table.
func _after_the_last() -> void:
	state = PAYING if not _from_the_hall().is_empty() else YARD
	paid = state == YARD
	if state == YARD:
		_come_out()


# ---------------------------------------------------------------------------
# The table, the yard, and home

static func check_pay(sim: NetworkSim) -> Dictionary:
	return _check_there(sim, [PAYING])


static func pay(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	var book: Dictionary = words()["book"]
	var its_bill: Dictionary = its.bill()
	for line: Dictionary in its_bill["lines"]:
		sim.firm._pay(int(line["kr"]), str(book["lot"]).format(line), Firm.ONCE)
	sim.firm._pay(int(its_bill["fee"]), str(book["fee"]).format(its_bill), Firm.ONCE)
	its.paid = true
	its.knows_fee = true  # it stands on the paper roll
	its.state = YARD
	its._come_out()
	return {"bill": its_bill}


## The man in the blue jacket has more than he has room for, and sells the first of these that he has.
func _come_out() -> void:
	for one: Dictionary in value("in_the_yard") as Array:
		if str((sold.get(str(one["lot"]), {}) as Dictionary).get("to", "")) == JACKET:
			offer = {"lot": str(one["lot"]), "kr": int(one["kr"])}
			return


static func check_carry(sim: NetworkSim, id: String) -> Dictionary:
	var there: Dictionary = _check_there(sim, [YARD])
	if not bool(there["ok"]):
		return there
	if not sim.firm.auction._mine().has(id):
		return _refuse(sim, "AUCTION_NOT_YOURS", {"lot": id}, "lot")
	return _refuse(sim, "AUCTION_CARRIED", {"lot": id}, "lot") if sim.firm.auction.carried.has(id) else NetCommand.accept()


static func carry(sim: NetworkSim, id: String) -> Dictionary:
	sim.firm.auction.carried.append(id)
	return {"left": sim.firm.auction.to_carry()}


func to_carry() -> Array:
	return _mine().filter(func(id: String) -> bool: return not carried.has(id))


static func check_offer(sim: NetworkSim, yes: bool) -> Dictionary:
	var there: Dictionary = _check_there(sim, [YARD])
	if not bool(there["ok"]):
		return there
	var its: Auction = sim.firm.auction
	if its.offer.is_empty():
		return _refuse(sim, "AUCTION_NO_OFFER")
	if yes and int(its.offer["kr"]) > sim.firm.money:
		return _refuse(sim, "AUCTION_YARD_MONEY", {"kr": SchoolWork.kr(int(its.offer["kr"])), "money": SchoolWork.kr(sim.firm.money)}, "yes")
	return NetCommand.accept()


static func answer_jacket(sim: NetworkSim, yes: bool) -> Dictionary:
	var its: Auction = sim.firm.auction
	var its_offer: Dictionary = its.offer
	its.offer = {}
	if yes:
		its.sold[its_offer["lot"]] = {"to": YOU, "kr": int(its_offer["kr"]), "from": JACKET}
		sim.firm._pay(int(its_offer["kr"]), str(words()["book"]["yard"]).format({"lot": its_offer["lot"], "name": lot_name(str(its_offer["lot"]))}), Firm.ONCE)
	return {}


## The player can go home before it begins as well, but not in the middle of it, and not without what has been bought.
static func check_leave(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = _check_there(sim, [LOOKING, YARD])
	if not bool(there["ok"]):
		return there
	var left: Array = sim.firm.auction.to_carry()
	return NetCommand.accept() if left.is_empty() else _refuse(sim, "AUCTION_CARRY_FIRST", {"name": lot_name(str(left[0]))})


## Where home is from there, from the host's state: the office with what was bought, when it is ours, and otherwise the garage. As leave() has it.
static func home_of(state_now: Dictionary) -> String:
	var its: Dictionary = (state_now["firm"] as Dictionary)["auction"]
	var brings: bool = (its["sold"] as Dictionary).values().any(func(one: Dictionary) -> bool: return str(one["to"]) == YOU)
	return OutWork.OFFICE if brings and not str((state_now["firm"] as Dictionary)["office"]["state"]) in ["none", "offered"] else NetworkSim.GARAGE


## Home: to our office with what was bought, and otherwise to the garage. The evening begins there.
static func leave(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	its.owns_lots = its._mine()
	its.state = OVER
	its.offer = {}
	_take_off_the_map(sim, OutWork.OFFICE if not its.owns_lots.is_empty() and Sites.is_ours(sim, OutWork.OFFICE) else NetworkSim.GARAGE)
	sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())
	put_out(sim)
	return {"place": sim.place, "owns": its.owns_lots.duplicate()}


## It is only on the map that day.
static func _take_off_the_map(sim: NetworkSim, home: String) -> void:
	if sim.place == SITE:
		sim.place = home
		OutWork.arrive(sim)
	sim.known.erase(SITE)


# ---------------------------------------------------------------------------
# In the state and in a save

func to_save() -> Dictionary:
	return {"state": state, "day": day, "told_day": told_day, "seen": seen.duplicate(), "limits": limits.duplicate(), "past": past.duplicate(), "lot": lot, "bid": bid.duplicate(),
			"sold": sold.duplicate(true), "told_harbour": told_harbour, "password": password, "knows_fee": knows_fee, "paid": paid, "carried": carried.duplicate(),
			"offer": offer.duplicate(), "owns": owns_lots.duplicate()}


func reset() -> void:
	_take(Auction.new().to_save())


func _take(data: Dictionary) -> void:
	for key: String in data:
		set("owns_lots" if key == "owns" else key, data[key])


## What the game shows of it. "left" is the most there is money for, fee included, "bill" what has been bought, "to_carry" what still stands inside,
## and "lots" the pages of the catalogue: {"id", "name", "short", "start", "found": [{"spot", "text"}], "limit": kr or -1, "with_fee", "past", "sold": {} or {"to", "kr"}}.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Auction = sim.firm.auction
	var out: Dictionary = its.to_save()
	out["date"] = str(GameDate.of(its.day)["text"])
	out["knows_boxes"] = its.knows_boxes()
	out["password_text"] = str(value("password")) if its.password else ""
	out["fee"] = int(value("fee"))
	out["bill"] = its.bill()
	out["to_carry"] = its.to_carry() if its.state == YARD else []
	@warning_ignore("integer_division")
	out["left"] = maxi(0, sim.firm.money * 100 / (100 + int(value("fee"))) - its.bought())
	out["lots"] = []
	for id: String in lot_ids():
		var text: Dictionary = words()["lots"][id]
		var limit: int = int(its.limits.get(id, RUBBED_OUT))
		var found: Array = its.seen.filter(func(spot: String) -> bool: return spot.begins_with(id + "/")).map(func(spot: String) -> Dictionary: return {"spot": spot, "text": its.found_text(spot)})
		out["lots"].append({"id": id, "name": text["name"], "short": text["short"], "start": int(lot_info(id)["start"]), "found": found, "limit": limit,
				"with_fee": limit + fee_on(limit) if limit > 0 and its.knows_fee else 0, "past": its.past.has(id), "sold": (its.sold.get(id, {}) as Dictionary).duplicate()})
	return out


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = Auction.new().to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not STATES.has(str(usable["state"])) or str(usable["state"]) == NONE or not AuctionDays.is_its_day(int(usable["day"])) or int(usable["told_day"]) < 0 or int(usable["told_day"]) >= int(usable["day"]):
		return false
	var ids: Array[String] = every_lot()
	if not _all_in(usable["seen"], spots(ids)) or not _all_in((usable["limits"] as Dictionary).keys(), ids) or not _all_in((usable["sold"] as Dictionary).keys(), ids) \
			or not _all_in(usable["past"], ids) or not _all_in(usable["carried"], ids) or not _all_in(usable["owns"], ids):
		return false
	for id: String in usable["limits"]:
		if not usable["limits"][id] is int or int(usable["limits"][id]) < 0 or int(usable["limits"][id]) > int(value("most")):
			return false
	for id: String in usable["sold"]:
		var one: Variant = usable["sold"][id]
		if not one is Dictionary or not str((one as Dictionary).get("to", "")) in [YOU, JACKET, HARBOUR, NOBODY] or not (one as Dictionary).get("kr", null) is int or int(one["kr"]) < 0 or not str((one as Dictionary).get("from", JACKET)) == JACKET:
			return false
	if (str(usable["state"]) == SELLING) != (str(usable["lot"]) != "") or (str(usable["lot"]) == "") != (usable["bid"] as Dictionary).is_empty():
		return false
	if str(usable["lot"]) != "":
		var its_bid: Dictionary = usable["bid"]
		if not ids.has(str(usable["lot"])) or (usable["sold"] as Dictionary).has(usable["lot"]) or not Care._same_shape(its_bid, {"by": "", "kr": 0, "next": 0}) \
				or not str(its_bid["by"]) in ["", YOU, JACKET, HARBOUR] or int(its_bid["next"]) <= int(its_bid["kr"]):
			return false
	if not (usable["offer"] as Dictionary).is_empty() and not (Care._same_shape(usable["offer"], {"lot": "", "kr": 0}) and int(usable["offer"]["kr"]) >= 0 and ids.has(str(usable["offer"]["lot"])) and str(usable["state"]) == YARD):
		return false
	_take(usable)
	return true


static func _all_in(list: Array, among: Array) -> bool:
	return list.all(func(one: Variant) -> bool: return one is String and among.has(one))


## Whether the rest of a save agrees with it: the player is there while it goes on and never otherwise, and it is on the map that day only.
static func fits(sim: NetworkSim) -> bool:
	var its: Auction = sim.firm.auction
	var is_known: bool = Sites.is_known(sim, SITE)
	if its.is_there() != (sim.place == SITE) or (its.is_there() and sim.firm.day != its.day):
		return false
	return not is_known or its.is_there() or (its.state == GOING and sim.firm.day == its.day)
