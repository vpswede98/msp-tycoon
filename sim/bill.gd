class_name Bill
extends RefCounted
## Two bills that nobody has paid. Tomas Hedlund pays a bill the day he gets it, and on 25 January and 25 February 2009 he does not. The player finds it on the month's page,
## and decides what to do: a reminder, a call, his post in a carrier bag on our table, his machine switched off, or a line across it in the cash book. Doing nothing is a way
## too. No network fault is part of it, and nobody says which way was right.
##
## The state is the dictionary SpringJob.bill, {} until the first of them is not paid. This class has the dates, the ways and the calls. The evening with the bag is in
## BillBag, what is written and what comes of it in BillAfter, and what comes next in GuideBill. The figures are in data/bill.json and the words in data/bill_words.json.
## internal/BILL_BUILD.md is the contract.

const PATH := "res://data/bill.json"
const WORDS := "res://data/bill_words.json"

const LATE := "late"          ## a bill is not paid, and nobody has said a word about it
const OPEN := "open"          ## Jocke has, and the paper hangs there
const COMES := "comes"        ## he comes with his post
const HERE := "here"          ## the bag is on the table
const DOOR := "door"          ## he comes with the money tonight
const OVER := "over"
const STAGES: PackedStringArray = ["late", "open", "comes", "here", "door", "over"]

const REMINDER := "reminder"
const SLICES := "slices"
const LET_GO := "let_go"
const ON_PAPER: PackedStringArray = ["reminder", "slices", "let_go"]
## How it ended.
const BAG := "bag"
const OFF := "off"
const APRIL := "april"
const WAYS: PackedStringArray = ["", "bag", "off", "let_go", "april"]

const ASKS: PackedStringArray = ["came", "copy", "away", "when"]
const TOLD: PackedStringArray = ["came", "copy", "away", "when", "bring", "slices"]
const WIFE := "solveig"


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return file()[key]


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)


## "months" is what is not paid: [{"month", "amount"}]. "asks" is true while the player has something to decide tonight, and "why" is why: "first", "reminder" or "missed".
## "reminded" is the day the reminder was written, "answer_day" when it should have brought something. "asked" is what he has been asked, and "this_call" how much of it now.
## "off" is the nights without a copy, "wrote" whether he was told what it was about. "piles" is where each letter lies, "read" which are open, "his" what he keeps to himself.
static func blank() -> Dictionary:
	return {"stage": LATE, "day": -1, "months": [], "asks": false, "why": "first", "reminded": -1, "answer_day": -1, "called": -1, "on_phone": false, "asked": [], "this_call": 0,
			"off": 0, "wrote": false, "comes": -1, "missed": 0, "read": [], "piles": {}, "his": [], "valves": false, "pad": false, "invoice": 0, "hat": false, "accepted": "",
			"way": "", "waited": [], "settled": -1, "mails": [], "wife": "", "wife_tries": 0, "wife_said": ""}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.bill


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


## The paper hangs there, and something can be done about it.
static func is_open(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == OPEN


static func date(key: String) -> int:
	var at: Dictionary = value(key)
	return GameDate.day_of(int(at["year"]), int(at["month"]), int(at["day"]))


# ---------------------------------------------------------------------------
# What is not paid

## Whose monthly bill is not paid on this day, although nothing is wrong with what they pay for: Tomas, or "". For Customers.payments().
static func late(firm: Firm) -> String:
	if not SpringJob.is_open() or not firm.spring.is_on() or not _would_pay(firm):
		return ""
	if not is_on(firm):
		return Customers.TOMAS if firm.day == date("first") else ""
	return Customers.TOMAS if int(of(firm)["settled"]) < 0 else ""


static func _would_pay(firm: Firm) -> bool:
	var person: Dictionary = firm.customers.of(Customers.TOMAS)
	return firm.customers.has_come_to("paid", Customers.TOMAS) and (person["trouble"] as Dictionary).is_empty() and int(person["free_months"]) == 0


## On the day bills are paid. `who` is what late() said before the others paid: a free month has been used up by now. What is not paid gets a line on the month's page, each month that it is not.
static func money(firm: Firm, who: String) -> Array[Dictionary]:
	if int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")) or who == "":
		if firm.day == date("first") and SpringJob.is_open() and firm.spring.is_on() and firm.customers.has_come_to("paid", Customers.TOMAS) and firm.customers.of(Customers.TOMAS)["trouble"] == {}:
			firm.spring.bill = blank()  # that month was free, and the next one is not paid
		return []
	if not is_on(firm):
		firm.spring.bill = blank()
	(of(firm)["months"] as Array).append({"month": str(GameDate.of(firm.day)["month_name"]), "amount": int(firm.customers.info("price", Customers.TOMAS))})
	for one: Dictionary in of(firm)["months"]:
		firm._write(0, fill(firm, str(words()["book"]["unpaid"]), {"month": one["month"]}), Firm.IN)
	return []


static func sum(firm: Firm) -> int:
	return (of(firm)["months"] as Array).reduce(func(all: int, one: Dictionary) -> int: return all + int(one["amount"]), 0)


## The money is there, a line for each month.
static func pay(firm: Firm) -> void:
	for one: Dictionary in of(firm)["months"]:
		firm._write(int(one["amount"]), fill(firm, str(words()["book"]["paid"]), {"month": one["month"]}), Firm.IN)
	of(firm)["settled"] = firm.day


# ---------------------------------------------------------------------------
# The days

static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return
	var its: Dictionary = of(firm)
	its["on_phone"] = false
	its["asks"] = false
	match str(its["stage"]):
		LATE:
			_begin(sim, out)
		OPEN:
			BillAfter.night(sim, out)
			if str(its["stage"]) == OPEN and firm.day == int(its["answer_day"]):
				its.merge({"asks": true, "why": "reminder"}, true)
				out.append(_event(firm, "bill_no_answer"))
		COMES, HERE:
			if firm.day == int(its["comes"]):
				out.append(_event(firm, "bill_comes" if str(its["stage"]) == COMES and int(its["missed"]) == 0 else "bill_comes_again"))
			elif firm.day > int(its["comes"]):
				_missed(firm, out)
		DOOR:
			pay(firm)
			_end(firm, OFF)
			out.append({"type": "bill_in_the_slot", "day": firm.day, "amount": sum(firm)})
	if str(its["stage"]) == HERE and bool(its["hat"]):
		BillBag.leave(sim, "nothing")  # he asked at the door, and nobody said anything
	BillAfter.new_day(sim, out)


static func _event(firm: Firm, type: String) -> Dictionary:
	return {"type": type, "day": firm.day, "needs_player": true}


## The day after the page for February. If he does not owe anything, or is no customer any longer, there is no such evening.
static func _begin(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	if firm.day < date("evening") or not GameDate.is_working_day(firm.day):
		return
	if (its["months"] as Array).is_empty() or machine(sim) == null or firm.day > date("evening_last"):
		firm.spring.bill = {}
		return
	if not is_free(sim):
		return
	its.merge({"stage": OPEN, "day": firm.day, "asks": true, "why": "first"}, true)
	PerDoor.hang(sim, out)  # the evening has something for the hands in it too
	out.append(_event(firm, "bill_evening"))


## Nothing else takes this evening.
static func is_free(sim: NetworkSim) -> bool:
	return AuctionDays._is_quiet(sim) and not StandardDay.is_today(sim.firm) and not HomeDay.is_the_morning(sim.firm) and not March.takes(sim.firm, sim.firm.day) and not ShopDay.is_today(sim.firm) and not PhoneWeek.holds(sim.firm, sim.firm.day)


## He stood outside, and nobody came. He takes what is left home again, and tries once more.
static func _missed(firm: Firm, out: Array[Dictionary]) -> void:
	var its: Dictionary = of(firm)
	var was_here: bool = str(its["stage"]) == HERE
	its["missed"] += 0 if was_here else 1
	if int(its["missed"]) >= int(value("bag_tries")) or bag_day(firm, firm.day) < 0:
		if was_here:
			BillBag.put_on_hat(firm)
			BillBag.leave_quietly(firm)
			return
		its.merge({"stage": OPEN, "comes": -1, "asks": true, "why": "missed"}, true)
		out.append(_event(firm, "bill_missed"))
		return
	its["comes"] = bag_day(firm, firm.day)
	if int(its["comes"]) == firm.day:
		out.append(_event(firm, "bill_comes_again"))


## The first evening he can come from this day on: one with nothing in it but papers on the hooks, or -1 when his wife is home before that.
static func bag_day(firm: Firm, from: int) -> int:
	var others: Array = firm._waiting().filter(func(event: Dictionary) -> bool: return not event.has("bill") and not event.has("hook") and int(event.get("then", event["day"])) != -1).map(func(event: Dictionary) -> int: return int(event["day"]))
	var at: int = GameDate.working_day_from(from)
	while at <= date("bag_last"):
		if not others.has(at) and not PhoneWeek.holds(firm, at) or at == firm.day:
			return at
		at = GameDate.working_day_from(at + 1)
	return -1


## The day he would come if he was asked now: tonight when nothing else takes the evening and it is not too late to drive over, and otherwise the first free one after it.
static func next_bag_day(firm: Firm) -> int:
	return firm.day if can_come_tonight(firm) else bag_day(firm, firm.day + 1)


static func can_come_tonight(firm: Firm) -> bool:
	return GameDate.is_working_day(firm.day) and firm.day <= date("bag_last") and firm.clock < GameDate.minutes_of(str(value("tonight_until"))) and not March.takes(firm, firm.day) \
			and not StandardDay.is_today(firm) and not HomeDay.is_the_morning(firm)


static func waiting(firm: Firm) -> Array[Dictionary]:
	if not is_on(firm):
		return []
	var its: Dictionary = of(firm)
	var texts: Dictionary = words()["calendar"]
	var out: Array[Dictionary] = []
	match str(its["stage"]):
		LATE:
			if not (its["months"] as Array).is_empty() and maxi(firm.day + 1, date("evening")) <= date("evening_last"):
				out.append({"day": GameDate.working_day_from(maxi(firm.day + 1, date("evening"))), "text": str(texts["evening"]), "unforeseen": true})
		OPEN:
			if int(its["answer_day"]) > firm.day:
				out.append({"day": int(its["answer_day"]), "text": str(texts["reminder"]), "told": true})
		COMES, HERE:
			out.append({"day": maxi(GameDate.working_day_from(firm.day + 1), int(its["comes"])), "text": fill(firm, str(texts["bag"])), "mark": str(texts["mark_bag"]), "told": true})
	out.append_array(BillAfter.waiting(firm))
	for event: Dictionary in out:
		event["bill"] = true
	return out


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	for event: Dictionary in waiting(firm):
		if int(event.get("then", 0)) != -1:
			out.append(int(event["day"]))
	return out


# ---------------------------------------------------------------------------
# The paper

static func refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


## What there is to choose, each with what it costs: [{"id", "name", "cost", "why"}]. With a "why" it cannot be chosen, and that is the reason.
static func ways(sim: NetworkSim) -> Array:
	var out: Array = []
	if not is_open(sim.firm):
		return out
	for id: String in words()["ways"]:
		var its_words: Dictionary = words()["ways"][id]
		var why: String = ""
		match id:
			REMINDER:
				why = "" if int(of(sim.firm)["reminded"]) < 0 else str(its_words["again"])
			SLICES:
				why = str(its_words["first"]) if int(of(sim.firm)["called"]) < 0 else str(its_words["again"]) if (of(sim.firm)["asked"] as Array).has(SLICES) else ""
			OFF:
				why = str(its_words["again"]) if is_off(sim) else ""
		out.append({"id": id, "name": str(its_words["name"]), "cost": fill(sim.firm, str(its_words["cost"])), "why": fill(sim.firm, why)})
	return out


static func check_way(sim: NetworkSim, way: String) -> Dictionary:
	if not is_open(sim.firm) or not Sites.is_ours(sim, sim.place):
		return refuse(sim, "BILL_NO_PAPER")
	if not ON_PAPER.has(way):
		return refuse(sim, "UNKNOWN_LINE", {}, "way")
	for one: Dictionary in ways(sim):
		if str(one["id"]) == way and str(one["why"]) != "":
			return NetCommand.refuse("BILL_ONCE", str(one["why"]), "way")
	return NetCommand.accept()


## The reply has "says", what is said about it: [{"who", "text"}], and "text" for what is written.
static func take_way(sim: NetworkSim, way: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	its["asks"] = false
	match way:
		REMINDER:
			its["answer_day"] = remind_day(firm)
			its["reminded"] = firm.day
			return {"text": str(words()["reminder"]["sent"]), "says": []}
		SLICES:
			(its["asked"] as Array).append(SLICES)
			firm.clock += int(value("call_minutes"))
			its["asks"] = true
			return {"text": "", "says": [_says(firm, Customers.TOMAS, "slices")]}
	firm._write(0, fill(firm, str(words()["book"]["let_go"])), Firm.IN)
	_end(firm, LET_GO)
	return {"text": "", "says": []}


static func remind_day(firm: Firm) -> int:
	return int(of(firm)["answer_day"]) if int(of(firm)["reminded"]) >= 0 else GameDate.add_working_days(firm.day, int(value("reminder_after")))


static func _end(firm: Firm, way: String) -> void:
	of(firm).merge({"stage": OVER, "way": way, "asks": false, "on_phone": false}, true)


# ---------------------------------------------------------------------------
# The phone

## Who can be called, or calls, and what there is to say: {who: [lines]}. "" is to call him, or to pick it up.
static func calls(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return {}
	var its: Dictionary = of(firm)
	if str(its["wife"]) == "calls":
		return {WIFE: [""]}
	if str(its["wife"]) == "asks":
		return {WIFE: (BillAfter.answers(firm))}
	if str(its["stage"]) != OPEN:
		return {}
	if not bool(its["on_phone"]):
		return {Customers.TOMAS: [""]}
	if not (its["asked"] as Array).has("about"):
		return {Customers.TOMAS: ["about"]}
	var left: Array = []
	if int(its["this_call"]) < int(value("asks_each_call")):
		left = Array(ASKS).filter(func(line: String) -> bool: return not (its["asked"] as Array).has(line))
		# With his machine off there is no copy to say anything good about.
		if is_off(sim):
			left.erase("copy")
	if next_bag_day(firm) >= 0:
		left.append("bring")
	return {Customers.TOMAS: left + ["bye"]}


static func check_call(sim: NetworkSim, who: String, line: String) -> Dictionary:
	if not Sites.is_ours(sim, sim.place):
		return refuse(sim, "AT_OUR_DESK")
	var now: Dictionary = calls(sim)
	if not now.has(who):
		return refuse(sim, "SPRING_NOBODY_TO_CALL", {}, "who")
	return NetCommand.accept() if (now[who] as Array).has(line) else refuse(sim, "UNKNOWN_LINE", {}, "line")


static func call_them(sim: NetworkSim, who: String, line: String) -> Dictionary:
	if who == WIFE:
		return BillAfter.wife(sim, line)
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	if line == "":
		its.merge({"on_phone": true, "this_call": 0, "called": firm.day}, true)
		firm.clock += int(value("call_minutes"))
	elif line == "bye":
		its["on_phone"] = false
		its["asks"] = false
	elif line == "bring":
		var says: Dictionary = _says(firm, who, line)
		(its["asked"] as Array).append(line)
		its.merge({"stage": COMES, "comes": next_bag_day(firm), "on_phone": false, "asks": false}, true)
		return {"says": [says], "over": true}
	else:
		(its["asked"] as Array).append(line)
		its["this_call"] += 1 if line != "about" else 0
	return {"says": [_says(firm, who, line)], "over": line == "bye"}


static func _says(firm: Firm, who: String, line: String) -> Dictionary:
	var entry: Dictionary = words()["call"][line] if line == SLICES else words()["call"][who][line_words(firm, line)]
	return {"who": who, "text": fill(firm, str(entry["answer"]))}


## Under which name the words for it are.
static func line_words(firm: Firm, line: String) -> String:
	return "came_reminder" if line == "came" and int(of(firm)["reminded"]) >= 0 and int(of(firm)["reminded"]) < firm.day else line


# ---------------------------------------------------------------------------
# His machine

static func machine(sim: NetworkSim) -> NetworkSim.SimDevice:
	for one: NetworkSim.SimDevice in sim.hosting.machines():
		if one.customer == Customers.TOMAS:
			return one
	return null


static func is_off(sim: NetworkSim) -> bool:
	return machine(sim) != null and not machine(sim).on


## Somebody who gets no copy because of the bill, or has left us, is not somebody who cannot get in. What he writes about it is in BillAfter.
static func is_quiet(sim: NetworkSim, customer: String) -> bool:
	return customer == Customers.TOMAS and (has_left(sim.firm) or is_on(sim.firm) and str(of(sim.firm)["stage"]) in [OPEN, COMES, HERE, DOOR] and is_off(sim))


static func has_left(firm: Firm) -> bool:
	return bool(firm.customers.of(Customers.TOMAS).get("left", false))


# ---------------------------------------------------------------------------
# The words

## A sentence with everything in it that anybody here can name.
static func fill(firm: Firm, text: String, more: Dictionary = {}) -> String:
	var out: Dictionary = (value("names") as Dictionary).duplicate()
	out["firm"] = firm.customers.firm_name
	if is_on(firm):
		var its: Dictionary = of(firm)
		var count: int = (its["months"] as Array).size()
		var part: int = int(value("part"))
		out.merge({"sum": SchoolWork.kr(sum(firm)), "months_text": GuideAuction._together((its["months"] as Array).map(func(one: Dictionary) -> String: return str(one["month"]))),
				"bills": str((words()["card"]["months"] as Dictionary).get(str(count), "%d bills" % count)), "part": SchoolWork.kr(part), "months": ceili(float(sum(firm)) / part),
				"remind_day": str(GameDate.of(remind_day(firm))["text"]), "reminded": GameDate.short_text(maxi(int(its["reminded"]), 0)), "minds": _minds(firm),
				"why": "" if (its["asked"] as Array).has("away") else str(words()["call"]["why"]), "bag_at": str(value("bag_at")), "cash": SchoolWork.kr(int(value("cash"))),
				"evening_sum": SchoolWork.kr(int(value("evening_hours")) * int(value("hour"))), "at": str(value("bag_at")), "date": GameDate.short_text(firm.day)})
		if text.contains("{bag_when}"):
			var comes: int = int(its["comes"]) if int(its["comes"]) >= firm.day else next_bag_day(firm)
			var when: String = "day" if comes != firm.day else "tonight" if firm.clock < GameDate.minutes_of(str(value("soon_from"))) else "soon"
			out["bag_when"] = str(words()["bag_when"][when]).format({"bag_date": str(GameDate.of(maxi(comes, 0))["text"]), "bag_at": str(value("bag_at"))})
	out.merge(more, true)
	return text.format(out)


## What he says about us, from what has been done to him in this game.
static func _minds(firm: Firm) -> String:
	var texts: Dictionary = words()["call"]["minds"]
	var times: int = firm.upkeep.stops.filter(func(stop: Dictionary) -> bool: return (stop["minded"] as Array).has(Customers.TOMAS)).size()
	if times > 0:
		return str(texts["once" if times == 1 else "twice"])
	return str(texts["told" if firm.upkeep.stops.any(func(stop: Dictionary) -> bool: return bool(stop["told"]) and str(stop["when"]) == Upkeep.TONIGHT) else "never"])


# ---------------------------------------------------------------------------
# In the state and in a save

static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return {}
	var its: Dictionary = of(firm).duplicate(true)
	if str(its["stage"]) == LATE:
		return {"stage": LATE}
	its["sum"] = sum(firm)
	its["ways"] = ways(sim)
	its["calls"] = calls(sim)
	its["say"] = {}
	for who: String in its["calls"]:
		its["say"][who] = {}
		for line: String in its["calls"][who]:
			if line != "":
				its["say"][who][line] = fill(firm, str(words()["call"][who][line_words(firm, line) if who != WIFE else line]["say"]))
	its["paper"] = _paper(firm)
	its["machine_off"] = is_off(sim)
	its["left"] = has_left(firm)
	its["mails"] = BillAfter.mails_text(firm)
	if str(its["stage"]) in [COMES, HERE]:
		its["comes_text"] = str(GameDate.of(int(its["comes"]))["text"])
		its["today"] = int(its["comes"]) == firm.day
	if str(its["stage"]) == HERE:
		its["bag"] = BillBag.snapshot(firm)
	return its


## The lines on the paper that hangs on the hook.
static func _paper(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	var texts: Dictionary = words()["paper"]
	var lines: Array = (its["months"] as Array).map(func(one: Dictionary) -> String: return str(texts["month"]).format({"month": one["month"], "amount": int(one["amount"])}))
	lines.append(fill(firm, str(texts["sum"])))
	lines.append(fill(firm, str(texts["phone"])))
	if int(its["reminded"]) >= 0:
		lines.append(fill(firm, str(texts["reminded"]), {"date": GameDate.short_text(int(its["reminded"]))}))
		if firm.day >= int(its["answer_day"]):
			lines.append(str(texts["no_answer"]))
	if int(its["called"]) >= 0:
		lines.append(fill(firm, str(texts["called"]), {"date": GameDate.short_text(int(its["called"]))}))
	if str(its["stage"]) == COMES:
		lines.append(fill(firm, str(texts["comes_tonight" if int(its["comes"]) == firm.day else "comes"]), {"date": str(GameDate.of(int(its["comes"]))["text"])}))
	return {"heading": fill(firm, str(texts["heading"])), "lines": lines}


## Whether this could have come to be, for a save.
static func is_sound(raw: Dictionary) -> bool:
	if raw.is_empty():
		return true
	if not Care._same_shape(raw, blank()) or not STAGES.has(str(raw["stage"])) or not WAYS.has(str(raw["way"])) or not str(raw["why"]) in ["first", "reminder", "missed", "copy"]:
		return false
	if (str(raw["stage"]) == OVER) != (str(raw["way"]) != "") or not Care._each_like(raw["months"], {"month": "", "amount": 0}) or not str(raw["wife"]) in ["", "calls", "asks", "done"]:
		return false
	if str(raw["stage"]) != LATE and (raw["months"] as Array).is_empty() or str(raw["stage"]) in [COMES, HERE] and int(raw["comes"]) < 0:
		return false
	if not (raw["asked"] as Array).all(func(line: Variant) -> bool: return line is String and (TOLD.has(line) or line == "about")):
		return false
	if not (raw["mails"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"id": "", "day": 0, "at": 0, "lines": [], "replied": -1}) and (words()["mails"] as Dictionary).has(str(one["id"]))):
		return false
	return BillBag.is_sound(raw)
