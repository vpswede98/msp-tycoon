class_name AuctionDays
extends RefCounted
## When the auction comes: the evening Jocke has the catalogue, the Saturday itself, and what it waits for. It holds nobody up. Where somebody else
## has the Saturday or the evening before it, or may have it, it is another Saturday instead.

## How many Saturdays ahead one is looked for.
const AHEAD := 60


static func first_saturday() -> int:
	var first: Dictionary = Auction.value("first")
	return GameDate.day_of(int(first["year"]), int(first["month"]), int(first["day"]))


static func is_its_day(day: int) -> bool:
	return day >= first_saturday() and GameDate.weekday_of(day) == 5


## The firm has got as far as customers of its own out in the town, and an office to put things in.
static func _is_ready(firm: Firm) -> bool:
	return firm.office.state == OfficeStep.ONLINE and firm.errands.is_on()


## The first evening from this day on that it can be told, and the Saturday it is about: {"told", "day"}, or {}.
static func next(firm: Firm, from: int) -> Dictionary:
	if not Auction.is_open() or firm.auction.state != Auction.NONE or not _is_ready(firm) or _waits_for_the_night(firm):
		return {}
	var taken: Array[int] = _taken_days(firm)  # asked for once: this is looked at every time the calendar is
	var saturday: int = first_saturday()
	while saturday <= from:
		saturday += 7
	for week: int in AHEAD:
		for day: int in range(maxi(from, saturday - int(Auction.value("told_from"))), saturday):
			if GameDate.is_working_day(day) and not taken.has(day) and _is_free_saturday(firm, saturday, day, taken):
				return {"told": day, "day": saturday}
		saturday += 7
	return {}


## Nobody has that Saturday or the evening before it, and the night at the clinic cannot come then either, however quickly the player gets there.
static func _is_free_saturday(firm: Firm, saturday: int, told: int, taken: Array[int]) -> bool:
	return not GameDate.is_holiday(saturday) and not taken.has(saturday) and not taken.has(saturday - 1) and not _may_be_the_night(firm, saturday - 1, told)


## The days somebody else has, as far as they are known.
static func _taken_days(firm: Firm) -> Array[int]:
	var out: Array[int] = [Care.next_day(firm), ZebAlone.mum_day(firm), RaceDay.taken(firm)]
	out.append_array(SpringDays.taken(firm))
	out.append_array(ZebAway.dated_days(firm))
	if firm.care.is_on() and firm.care.day == firm.day:
		out.append(firm.day)  # it has begun this evening
	if Zeb.is_open() and firm.zeb.stage == Zeb.WORKS and firm.zeb.ring_day >= firm.day:
		out.append(Zeb.next_evening(firm) if firm.zeb.call.is_empty() else firm.zeb.ring_day)
	return out


## The night at the clinic is what comes next, on a Friday nobody has been told of. The auction waits until it is over.
static func _waits_for_the_night(firm: Firm) -> bool:
	return Care.is_c2_open() and firm.care.has_come_to(Care.NIGHT) and not firm.care.is_done(Care.NIGHT)


## The night comes on the first Friday that is long enough after the last computer has had its update. From the first of those evenings on it is
## asked how soon that can be.
static func _may_be_the_night(firm: Firm, friday: int, from: int) -> bool:
	var care: Care = firm.care
	if not Care.is_c2_open() or not care.has_come_to(Care.FIX) or care.is_done(Care.NIGHT):
		return false
	var evenings: Dictionary = Care.value("evenings")
	var at: int = int(care.done[Care.REST]) if care.is_done(Care.REST) else from
	if not care.has_come_to(Care.REST):
		at = maxi(at, int(care.done.get(Care.FIX, from)) + int(evenings[Care.REST]["after"]))
	return at + int(evenings[Care.NIGHT]["after"]) <= friday


## Something is broken that only the player can mend, and the catalogue stays in his jacket until it works. _is_quiet() is asked on the evening itself.
static func _is_held(firm: Firm) -> bool:
	return ClinicOutage.is_on(firm.clinic) or firm.customers.ids().any(func(id: String) -> bool:
		var person: Dictionary = firm.customers.of(id)
		return not (person.get("trouble", {}) as Dictionary).is_empty() or str(person.get("want", "")) != "")


## For Firm._waiting(). Nobody knows that Jocke comes with a catalogue. After that the Saturday is agreed. "held" is there while it waits for the player.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var its: Auction = firm.auction
	var words: Dictionary = Auction.words()["calendar"]
	match its.state:
		Auction.NONE:
			var found: Dictionary = next(firm, firm.day + 1)
			if not found.is_empty():
				var event: Dictionary = {"day": found["told"], "text": words["told"], "unforeseen": true}
				if _is_held(firm):
					event["held"] = true
				return [event]
		Auction.TOLD:
			if firm.day + 1 < its.day:
				return [{"day": firm.day + 1, "text": words["asked"], "told": true}]
		Auction.GOING:
			if firm.day < its.day:
				return [{"day": its.day, "text": words["going"], "told": true}]
	return []


## What this day brings. Called after everybody else's, so that it knows who has the evening.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var its: Auction = firm.auction
	var out: Array[Dictionary] = []
	Auction.put_out(sim)
	if its.state in [Auction.TOLD, Auction.GOING] and firm.day > its.day or its.state == Auction.TOLD and firm.day == its.day:
		its.state = Auction.NO  # nobody answered, or nobody went
		Auction._take_off_the_map(sim, NetworkSim.GARAGE)
	if its.state == Auction.GOING and firm.day == its.day:
		Sites.put_in_place(sim, Auction.SITE)
		firm.clock = GameDate.minutes_of(str(Auction.value("opens")))
		out.append({"type": "auction_morning", "day": firm.day, "needs_player": true})
	elif its.state == Auction.NONE and _is_quiet(sim):
		var found: Dictionary = next(firm, firm.day)
		if not found.is_empty() and int(found["told"]) == firm.day:
			out.append_array(tell(sim, int(found["day"])))
	return out


## Jocke has the catalogue in his jacket for some days before he would come with it by itself. On an evening with something else in it he takes it out
## already then: the Saturday it is about, or -1.
static func can_tell_now(sim: NetworkSim) -> int:
	var firm: Firm = sim.firm
	if not Auction.is_open() or firm.auction.state != Auction.NONE or not _is_ready(firm) or _waits_for_the_night(firm) or not _is_quiet(sim):
		return -1
	var saturday: int = first_saturday()
	while saturday <= firm.day:
		saturday += 7
	return saturday if saturday - firm.day <= int(Auction.value("told_with")) and _is_free_saturday(firm, saturday, firm.day, _taken_days(firm)) else -1


static func tell(sim: NetworkSim, saturday: int) -> Array[Dictionary]:
	sim.firm.auction.state = Auction.TOLD
	sim.firm.auction.day = saturday
	sim.firm.auction.told_day = sim.firm.day
	return [{"type": "auction_told", "day": sim.firm.day, "needs_player": true}]


## The morning of the auction. It begins at home, wherever the evening before ended.
static func is_the_morning(firm: Firm) -> bool:
	return firm.auction.state == Auction.GOING and firm.day == firm.auction.day


## Nobody is in trouble, on the phone or in the door this evening.
static func _is_quiet(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	if ZebAlone.mum_takes_evening(firm) or ZebAway.takes_day(firm) or not OutWork._is_quiet(sim) or not ClinicOutage.off(sim).is_empty() or firm.office.page != "":
		return false
	# His letter asking for work is only of the evening it comes. After that it can lie for as long as the player likes.
	return not firm.zeb.asked.has(firm.day) and firm.zeb.call.is_empty() and not NightGuest.is_on(firm) and not WalkIn.is_there({"firm": {"walk_in": firm.walk_in.to_save(), "day": firm.day}})
