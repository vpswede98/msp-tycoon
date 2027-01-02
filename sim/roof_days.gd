class_name RoofDays
extends RefCounted
## When the roof comes: the evening Jocke calls from up there, the Saturday, and what it waits for. It holds nobody up. Where somebody else has that
## evening or that Saturday, or when what was ordered is not here yet, it is another one instead.

## How many Saturdays ahead one is looked for.
const AHEAD := 60


static func first_day() -> int:
	var first: Dictionary = Roofs.value("first")
	return GameDate.day_of(int(first["year"]), int(first["month"]), int(first["day"]))


static func is_its_day(day: int) -> bool:
	return day >= first_day() and GameDate.weekday_of(day) == 5


## When they meet that day, in minutes after midnight: an hour and something before the sun goes down, whatever the month.
static func begins(day: int) -> int:
	return GameDate.minutes_of(str((Roofs.value("begins") as Array)[int(GameDate.of(day)["month"]) - 1]))


## The firm has got as far as customers of its own out in the town, and a house to go up on.
static func _is_ready(firm: Firm) -> bool:
	return firm.office.state == OfficeStep.ONLINE and firm.errands.is_on()


## The auction comes first, if it is going to come, and so does the night at the clinic.
static func _others_first(firm: Firm) -> bool:
	if AuctionDays._waits_for_the_night(firm):
		return true
	return firm.auction.state in [Auction.TOLD, Auction.GOING] or firm.auction.is_there() or not AuctionDays.next(firm, firm.day).is_empty()


## The first evening from this day on that he can call, and the Saturday it is about: {"told", "day"}, or {}.
static func next(firm: Firm, from: int) -> Dictionary:
	if not Roofs.is_open() or firm.roofs.state != Roofs.NONE or not _is_ready(firm) or _others_first(firm):
		return {}
	var taken: Array[int] = AuctionDays._taken_days(firm)
	for day: int in range(maxi(from, first_day()), maxi(from, first_day()) + 7 * AHEAD):
		if not GameDate.is_working_day(day) or taken.has(day):
			continue
		# He calls about the Saturday that comes, when there is time to order something before it.
		var saturday: int = _saturday_from(day + int(Roofs.value("time_to_order")))
		if saturday - day < 7 and AuctionDays._is_free_saturday(firm, saturday, day, taken):
			return {"told": day, "day": saturday}
	return {}


static func _saturday_from(day: int) -> int:
	return day + posmod(5 - GameDate.weekday_of(day), 7)


## The Saturday it is, from what is known tonight: the first one that nobody else has, when all of it is here. What nobody has ordered yet counts
## as if it were ordered tonight.
static func settle(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var its: Roofs = firm.roofs
	if its.state != Roofs.ORDERED:
		return
	var from: int = firm.day + 1
	for part: String in Roofs.missing(sim):
		from = maxi(from, firm.delivery_day(str(Roofs.value("parts")[part]["item"])))
	for part: String in Roofs.coming(sim):
		from = maxi(from, int(Roofs._order_of(firm, part)["arrive_day"]))
	var taken: Array[int] = AuctionDays._taken_days(firm)
	var saturday: int = _saturday_from(from)
	for _week: int in AHEAD:
		if AuctionDays._is_free_saturday(firm, saturday, firm.day, taken):
			break
		saturday += 7
	its.day = saturday


## The Saturday the roof would have if Micke had not named one on the telephone, or -1 when none is agreed.
static func day_without_race(sim: NetworkSim) -> int:
	var firm: Firm = sim.firm
	if firm.roofs.state != Roofs.ORDERED or not Roofs.missing(sim).is_empty():
		return -1
	var its: Dictionary = OtherOne.of(firm)
	var kept: int = int(its.get("race_day", -1))
	its.erase("race_day")
	settle(sim)
	var out: int = firm.roofs.day
	if kept >= 0:
		its["race_day"] = kept
	settle(sim)
	return out


## What Jocke says when the race has taken the Saturday that was agreed for the roof, or "".
static func moved(sim: NetworkSim, was: int) -> String:
	settle(sim)
	var its: Roofs = sim.firm.roofs
	if was < 0 or its.day == was:
		return ""
	return str(Roofs.words()["say"]["moved"]).format({"roofs_date": GameDate.of(its.day)["text"]})


## For Firm._waiting(). Nobody knows that Jocke is going to be up on a roof. After that the Saturday is agreed, once everything is bought.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var its: Roofs = firm.roofs
	match its.state:
		Roofs.NONE:
			var found: Dictionary = next(firm, firm.day + 1)
			if not found.is_empty():
				return [{"day": found["told"], "text": _word("told"), "unforeseen": true}]
		Roofs.TOLD:
			# He calls on working days, and gives up when the Saturday is there. Neither a day without him nor that one is an evening of its own.
			var again: int = GameDate.working_day_from(firm.day + 1)
			if again < its.day:
				return [{"day": again, "text": _word("asked"), "told": true}]
		Roofs.ORDERED:
			if firm.day < its.day and Array(Roofs.PARTS).all(func(part: String) -> bool: return _is_bought(firm, part)):
				return [{"day": its.day, "text": _word("going"), "mark": _word("mark"), "told": true}]
			var last: int = _last_evening(firm)
			if last > firm.day:
				return [{"day": last, "text": _word("buying"), "mark": _word("mark_buying"), "told": true}]
	return []


## The last evening something can be ordered for the Saturday it is about, and when that is tonight, for the one after. Whoever goes home without having
## ordered is back then.
static func _last_evening(firm: Firm) -> int:
	for saturday: int in [firm.roofs.day, firm.roofs.day + 7, firm.roofs.day + 14]:
		for evening: int in range(saturday - 1, firm.day, -1):
			if Array(Roofs.PARTS).all(func(part: String) -> bool: return _is_bought(firm, part) or _here_if_ordered(firm, part, evening) <= saturday):
				return evening
	return -1


static func _here_if_ordered(firm: Firm, part: String, evening: int) -> int:
	return maxi(evening, firm.delivery_day(str(Roofs.value("parts")[part]["item"]), evening))


static func _word(key: String) -> String:
	return str(Roofs.words()["calendar"][key])


## As Roofs.missing(), for whoever has no simulation: the router in the office is asked of its order.
static func _is_bought(firm: Firm, part: String) -> bool:
	var info: Dictionary = Roofs.value("parts")[part]
	return not Roofs._order_of(firm, part).is_empty() or (info.has("lot") and firm.auction.owns_lots.has(str(info["lot"])))


## True for something that is only on its way to the roof. Nobody comes back for it: it is there on the Saturday.
static func is_for_saturday(firm: Firm, order: Dictionary) -> bool:
	return firm.roofs.state == Roofs.ORDERED and str(order.get("site", "")) == OutWork.OFFICE and Roofs.part_of(str(order["item"])) != ""


## What this day brings. Called after everybody else's, so that it knows who has the evening.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var its: Roofs = firm.roofs
	var out: Array[Dictionary] = []
	if its.is_on():
		out.append_array(RoofWay.night(sim))
	if its.state == Roofs.TOLD:
		if firm.day >= its.day:
			its.state = Roofs.NO  # he has called every evening, and nobody picked up
		elif GameDate.is_working_day(firm.day):
			its.last_call = firm.day
			out.append({"type": "roofs_rings", "day": firm.day, "needs_player": true})
	elif its.state == Roofs.NONE and AuctionDays._is_quiet(sim):
		var found: Dictionary = next(firm, firm.day)
		if not found.is_empty() and int(found["told"]) == firm.day:
			its.state = Roofs.TOLD
			its.day = int(found["day"])
			its.told_day = firm.day
			its.last_call = firm.day
			out.append({"type": "roofs_rings", "day": firm.day, "needs_player": true})
	elif its.state == Roofs.ORDERED and firm.day == its.day and Roofs.missing(sim).is_empty() and Roofs.coming(sim).is_empty():
		_begin(sim)
		out.append({"type": "roofs_day", "day": firm.day, "needs_player": true})
	return out


## The Saturday itself. It begins in the office, wherever the evening before ended.
static func _begin(sim: NetworkSim) -> void:
	sim.firm.roofs.state = Roofs.READY
	sim.firm.clock = begins(sim.firm.day)
	sim.place = OutWork.OFFICE
	OutWork.arrive(sim)
	_change_router(sim)


## Nobody does the same change twice: whoever has put an R8 in the place of an old router somewhere finds this one changed.
static func _change_router(sim: NetworkSim) -> void:
	var order: Dictionary = Roofs._order_of(sim.firm, Roofs.R8)
	if str(order.get("state", "")) != "arrived" or not sim.firm._orders.any(func(one: Dictionary) -> bool: return _is_a_change(sim, one)):
		return
	Sites.swap(sim, int(order["id"]))
	sim.firm.roofs.r8_by = Roofs.JOCKE


static func _is_a_change(sim: NetworkSim, order: Dictionary) -> bool:
	return str(order["item"]) == str(Roofs.value("parts")[Roofs.R8]["item"]) and str(order["state"]) == "placed" and order.has("site") \
			and str(order["device"]) == str(Sites.takes(sim, str(order["site"]), str(order["item"])).get("instead_of", "-"))


## Whether this is the Saturday on the roof.
static func is_the_day(firm: Firm) -> bool:
	return firm.roofs.is_up_there() and firm.day == firm.roofs.day
