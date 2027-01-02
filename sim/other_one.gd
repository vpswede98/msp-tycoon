class_name OtherOne
extends RefCounted
## "The other one": some weeks after the winter whoever did not get us writes again, or the three homes do when they went to somebody else. The letter lies on the desk in the
## office, the price is made on the same pad as in the winter and said on the telephone, and yes, no and "only the first one" are all decided that evening. The work is done
## by whoever works here in the days after, and is not played.
##
## The state is SpringJob.other, empty until the letter comes and then not in a save either:
## {"who", "day", "read", "said", "lines", "once", "monthly", "tries", "answer", "with", "done", "bought", "billed", "told", "race"}.
## "race_day" is there only from when Micke has asked until he has had an answer: the Saturday he named.
## The words are in data/april_words.json and the figures in data/april.json.

const HOMES := "homes"
const SHOP := "shop"
const YES := "yes"
const FIRST := "first"
const NO := "no"
const LEFT := "left"                 ## nobody called, and that was an answer too
const ANSWERS: PackedStringArray = ["", "yes", "first", "no", "left"]
const PRICE := "price"
const ASK := "ask"
const HELLO := "hello"
const EMPTY := -1
const LINES: PackedStringArray = ["hours", "boxes", "driving", "month"]
## In "race": whether Micke has called about his race day.
const RINGS := "rings"
const RACE: PackedStringArray = ["", "rings", "yes", "no"]


static func blank() -> Dictionary:
	return {"who": "", "day": -1, "read": false, "said": [], "lines": {}, "once": EMPTY, "monthly": EMPTY, "tries": 0, "answer": "", "with": "", "done": -1, "bought": false, "billed": -1, "told": false, "race": ""}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.other


static func value(key: String) -> Variant:
	return (SpringMoney.value("other") as Dictionary)[key]


static func words(part: String) -> Variant:
	return (SpringMoney.words("other") as Dictionary)[part]


# ---------------------------------------------------------------------------
# When it comes, and from whom

## Whoever did not get us. When neither did, it is the one who was asked to wait, and otherwise the homes.
static func who_writes(its: SpringJob) -> String:
	if its.first == HOMES:
		return SHOP
	return HOMES if its.first == SHOP or str(its.letters[SHOP]["answer"]) != SpringJob.APRIL else SHOP


## The day it lies there, from this day on, or -1. The work at the one who got us first is over by then, and the money for a month has come.
static func next(firm: Firm, from: int) -> int:
	var its: SpringJob = firm.spring
	var begins: int = SpringMoney.begins(firm)
	if its.stage != SpringJob.OVER or not of(firm).is_empty() or its.first != "" and begins < 0:
		return -1
	var at: Dictionary = value("letter")
	var after: int = GameDate.add_working_days(maxi(its.day, begins), int(value("after")))
	return GameDate.working_day_from(maxi(maxi(from, after), GameDate.day_of(int(at["year"]), int(at["month"]), int(at["day"]))))


static func is_open(firm: Firm) -> bool:
	return not of(firm).is_empty() and str(of(firm)["answer"]) == ""


static func is_taken(firm: Firm) -> bool:
	return str(of(firm).get("answer", "")) in [YES, FIRST]


## Everything about it has been said, also about the race.
static func is_over(firm: Firm) -> bool:
	return not of(firm).is_empty() and not is_open(firm) and str(of(firm)["race"]) != RINGS


static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var texts: Dictionary = words("calendar")
	var tomorrow: int = GameDate.working_day_from(firm.day + 1)
	if of(firm).is_empty():
		var at: int = next(firm, firm.day + 1)
		if at >= 0:
			out.append({"day": at, "text": str(texts["letter"]), "unforeseen": true})
	elif is_open(firm):
		out.append({"day": tomorrow, "text": str(texts["again"]).format({"who": words("names")[of(firm)["who"]]}), "told": true})
		if is_last_try(firm) and not _micke_calls_from(tomorrow):
			out[-1]["then"] = -1
	elif str(of(firm)["race"]) == RINGS:
		out.append({"day": tomorrow, "text": str(texts["race"]), "unforeseen": true})
		if is_last_try(firm):
			out[-1]["then"] = -1
	elif is_taken(firm) and int(of(firm)["done"]) >= firm.day + 1:
		out.append({"day": int(of(firm)["done"]), "text": str(texts["done"]).format({"who": words("names")[of(firm)["who"]]}), "told": true, "then": -1})
	return out


## The next time would be one too many: whoever waits for an answer gives up that day. It brings nothing, so it is no evening of its own.
static func is_last_try(firm: Firm) -> bool:
	return int(of(firm)["tries"]) + 1 >= int(value("evenings"))


## Micke asks about the race as soon as the letter has its answer, unless it is too late in April for it.
static func _micke_calls_from(day: int) -> bool:
	return RaceDay.is_open() and day <= GameDate.day_of(2009, 4, int(value("race_last")))


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	for one: Dictionary in waiting(firm):
		if not one.has("then"):
			out.append(int(one["day"]))
	return out


## Not on an evening when something else is wrong, or on one of the Mondays in March when they come late, or in the weekend with the phone. What the player has left as it is for a week does not keep it away any longer.
static func is_time(sim: NetworkSim, planned: int) -> bool:
	if PhoneWeek.holds(sim.firm, sim.firm.day):
		return false
	return AuctionDays._is_quiet(sim) and not March.takes(sim.firm, sim.firm.day) or sim.firm.day >= GameDate.add_working_days(planned, int(value("waits"))) and not ZebAway.takes_day(sim.firm)


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if of(firm).is_empty():
		if next(firm, firm.day) == firm.day and is_time(sim, next(firm, 0)):
			firm.spring.other = blank().merged({"who": who_writes(firm.spring), "day": firm.day}, true)
			out.append(SpringDays._event(firm, "other_letter").merged({"for": words("names")[of(firm)["who"]]}))
		return
	var its: Dictionary = of(firm)
	if not GameDate.is_working_day(firm.day) or PhoneWeek.holds(firm, firm.day):
		return  # whoever tries again waits until the weekend with the phone is over
	var is_late: bool = is_last_try(firm)
	if is_open(firm):
		its["tries"] = int(its["tries"]) + 1
		if is_late:
			_decide(sim, LEFT)
		else:
			out.append(SpringDays._event(firm, "other_again").merged({"for": words("names")[its["who"]]}))
	elif str(its["race"]) == RINGS:
		its["tries"] = int(its["tries"]) + 1
		if is_late:
			_race_said(sim, false)
		else:
			out.append(SpringDays._event(firm, "race_calls"))
	if is_taken(firm) and not bool(its["told"]) and firm.day >= int(its["done"]):
		its["told"] = true
		out.append({"type": "other_done", "day": firm.day, "said": _report(firm)})


## Whoever did it tells it, in their own words. The player has nobody to tell.
static func _report(firm: Firm) -> String:
	var its: Dictionary = of(firm)
	var by: Dictionary = words("done")[_job(its)]
	return str(by.get(str(its["with"]), by[""]))


## "homes", "homes_first", "shop" or "shop_first".
static func _job(its: Dictionary) -> String:
	return str(its["who"]) + ("_first" if str(its["answer"]) == FIRST else "")


# ---------------------------------------------------------------------------
# The letter

static func has_letter(firm: Firm, which: String) -> bool:
	return is_open(firm) and str(of(firm)["who"]) == which


static func check_read(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if sim.place == OutWork.OFFICE else SpringJob.refuse(sim, "SPRING_LETTER_AT_OFFICE")


static func read_letter(sim: NetworkSim) -> Dictionary:
	of(sim.firm)["read"] = true
	return letter(sim.firm)


static func letter(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	var text: Dictionary = words("letters")[its["who"]]
	var lines: Array = (text["how_it_was"] as Dictionary)[_how_it_was(firm.spring, str(its["who"]))]
	return {"from": SpringJob.words("letters")[its["who"]]["from"], "how": SpringJob.words("letters")[its["who"]]["how"],
			"lines": ((text["begins"] as Array) + lines + (text["ends"] as Array)).map(func(line: String) -> String: return line.format(_numbers(firm)))}


## What came of the letter in the winter: the homes chose between two, or got a no from us. He was asked to wait, or got a no.
static func _how_it_was(its: SpringJob, who: String) -> String:
	if who == SHOP:
		return "waited" if str(its.letters[SHOP]["answer"]) == SpringJob.APRIL else "no"
	return "lost" if str(its.envelope["result"]).begins_with("lost") else "no"


# ---------------------------------------------------------------------------
# The pad

static func is_writing(firm: Firm) -> bool:
	return is_open(firm) and bool(of(firm)["read"])


static func check_write(sim: NetworkSim, line: String, number: int) -> Dictionary:
	if not (line in _lines(str(of(sim.firm)["who"])) or SpringPrice.FIGURES.has(line)):
		return SpringJob.refuse(sim, "SPRING_NO_LINE", {}, "line")
	var most: int = int(SpringPrice.value("most_hours" if line == "hours" else "most"))
	if number < EMPTY or number > most:
		return SpringJob.refuse(sim, "SPRING_BAD_HOURS" if line == "hours" else "SPRING_BAD_PRICE", {"most": SchoolWork.kr(most)}, "value")
	return NetCommand.accept() if Sites.is_ours(sim, sim.place) else SpringJob.refuse(sim, "AT_OUR_DESK")


static func write(sim: NetworkSim, line: String, number: int) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	if SpringPrice.FIGURES.has(line):
		its[line] = number
		return {}
	if line == "month" and int(its["monthly"]) in [EMPTY, int((its["lines"] as Dictionary).get(line, EMPTY))]:
		its["monthly"] = number            # nobody writes the same number twice: it stands on the last page too, where it can be changed
	if number == EMPTY:
		(its["lines"] as Dictionary).erase(line)
	else:
		its["lines"][line] = number
	return {}


static func has_figures(its: Dictionary) -> bool:
	return int(its["once"]) >= 0 and int(its["monthly"]) >= 0


static func _lines(who: String) -> Array:
	return Array(LINES).filter(func(line: String) -> bool: return (words("pad")[who] as Dictionary).has(line))


## In the shape PriceSheet wants, as SpringPrice.pad() gives it, with "words" for what is called something else than in the winter.
static func pad(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	var who: String = str(its["who"])
	var text: Dictionary = words("pad")[who]
	var names: Dictionary = SpringPrice.value("pad")
	var written: Dictionary = its["lines"]
	var each: int = int(Staff.value("hour_sold"))
	var lines: Array = []
	var sum: int = EMPTY
	for id: String in _lines(who):
		var number: int = int(written.get(id, EMPTY))
		if number >= 0 and id != "month":
			sum = maxi(sum, 0) + number * (each if id == "hours" else 1)
		lines.append({"id": id, "name": str(text[id].get("name", names[id]["name"])), "unit": str(names[id]["unit"]), "value": number, "kr": number * each if id == "hours" and number > 0 else number,
				"known": _texts(firm, text[id]["known"]), "guess": _texts(firm, text[id]["guess"])})
	return {"lines": lines, "added": sum, "each_hour": each, "once": int(its["once"]), "monthly": int(its["monthly"]), "offer": [], "room": 0, "paper": {}, "shut": false,
			"words": {"figures_head": text["figures_head"], "added": text["added"], "shut": words("pad")["call"], "letter_head": text["letter_head"]}}


## Those that are so now. "when" is who works here, or who got us first.
static func _texts(firm: Firm, all: Array) -> Array:
	return all.filter(func(one: Dictionary) -> bool:
		match str(one.get("when", "")):
			"hired":
				return firm.staff.works_here()
			"alone":
				return not firm.staff.works_here()
			"second":
				return firm.spring.first != ""
			"only":
				return firm.spring.first == ""
		return true).map(func(one: Dictionary) -> String: return str(one["text"]).format(_numbers(firm)))


## The most each of them can pay in a year. It is less for only one of the homes or one of the pages.
static func most(who: String, only_first: bool) -> int:
	return share(int((value("most") as Dictionary)[who]), who) if only_first else int((value("most") as Dictionary)[who])


@warning_ignore("integer_division")
static func share(kr: int, who: String) -> int:
	return roundi(float(kr) / int((value("parts") as Dictionary)[who]) / 50.0) * 50


static func _numbers(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	var who: String = str(its["who"])
	var once: int = maxi(0, int(its["once"]))
	var monthly: int = maxi(0, int(its["monthly"]))
	var box: int = int(SpringPrice.value("boxes_home"))
	var trip: int = int(SpringPrice.value("km_round"))
	var hours: Dictionary = value("job_hours")
	var kr: Callable = SchoolWork.kr
	var goes: String = str(words("goes")["hired" if firm.staff.works_here() else "alone"]).format({"who": Staff.info(firm.staff.hired)["called"] if firm.staff.works_here() else ""})
	return {"goes": goes, "firm": firm.customers.firm_name, "hour": int(Staff.value("hour_sold")), "home_kr": kr.call(box), "three_kr": kr.call(box * 3), "km": trip, "km_kr": int(SpringPrice.value("km_kr")), "trip_kr": trip * int(SpringPrice.value("km_kr")),
			"disks_kr": kr.call(int(SpringMoney.value("disks"))), "paper_hours": int(hours["paper"]), "each_hours": int(hours["each_home"]), "homes_hours": int(hours["each_home"]) * 3, "move_hours": int(hours["move"]),
			"month_hours": int((SpringMoney.value("hours") as Dictionary)[who]["then"]) if who != "" else 0,
			"who": str(Staff.info(firm.staff.hired)["called"]) if firm.staff.hired != "" else "", "pay": kr.call(firm.staff.pay_each_month()), "shop_today": kr.call(int(SpringJob.value(SHOP)["today"])),
			"homes_today": kr.call(int(SpringPrice.value("other")["monthly"])), "homes_once": kr.call(int(SpringPrice.value("other")["once"])),
			"most": kr.call(most(who, false)) if who != "" else "", "first_most": kr.call(most(who, true)) if who != "" else "", "year": kr.call(SpringPrice.in_a_year(once, monthly)),
			"once": kr.call(once), "monthly": kr.call(monthly), "first_once": kr.call(share(once, who)) if who != "" else "", "first_monthly": kr.call(share(monthly, who)) if who != "" else "",
			"first_year": kr.call(SpringPrice.in_a_year(share(once, who), share(monthly, who))) if who != "" else "", "begins": SpringJob._date(GameDate.add_working_days(firm.day, int(value("begins"))))}


## What Micke's words need. He names the Saturday it really is, and gives a reason only when something of ours moved it.
static func _race_numbers(firm: Firm) -> Dictionary:
	var moved: String = ""
	if RaceDay.is_first_taken(firm):
		moved = " " + str(words("race")["moved"]).format({"race_first": RaceDay.spoken(RaceDay.first_day()).trim_prefix("saturday ")})
	return {"race_date": RaceDay.date_text(firm), "race_day": RaceDay.spoken(RaceDay.saturday(firm), firm.day), "moved": moved}


# ---------------------------------------------------------------------------
# On the telephone

## For SpringJob.calls(): who can be called this evening, or calls, and what there is to say.
static func calls(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	if its.is_empty():
		return {}
	if is_writing(firm):
		var said: Array = its["said"]
		if not said.has(HELLO):
			return {its["who"]: [""]}
		return {its["who"]: ([] if said.has(ASK) else [ASK]) + ([PRICE, FIRST] if has_figures(its) else []) + [NO]}
	if str(its["race"]) == RINGS:
		return {Customers.MICKE: ["race_yes", "race_no"] if (its["said"] as Array).has(RINGS) else [""]}
	return {}


## Whoever calls us now, or "".
static func caller(its: Dictionary) -> String:
	return Customers.MICKE if str(its.get("race", "")) == RINGS and not (its["said"] as Array).has(RINGS) and str(its["answer"]) != "" else ""


static func has(firm: Firm, who: String) -> bool:
	return calls(firm).has(who)


## The player's own words for a line.
static func says(firm: Firm, who: String, line: String) -> String:
	var numbers: Dictionary = _race_numbers(firm) if who == Customers.MICKE else _numbers(firm)
	return str(words("race" if who == Customers.MICKE else "calls")[line.trim_prefix("race_") if who == Customers.MICKE else who][_kind(line, who)]).format(numbers)


static func _kind(line: String, who: String) -> String:
	return "say" if who == Customers.MICKE else line


## What comes of it: {"text", "topic"}, as SpringJob.call_them() gives it.
static func hear(sim: NetworkSim, who: String, line: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	if who == Customers.MICKE:
		return _hear_micke(sim, line)
	var numbers: Dictionary = _numbers(firm)
	var texts: Dictionary = words("answers")[who]
	var topic: String = HELLO if line == "" else line
	match line:
		"":
			(its["said"] as Array).append(HELLO)
		ASK:
			(its["said"] as Array).append(ASK)
		PRICE, FIRST:
			var kr: Array = [int(its["once"]), int(its["monthly"])]
			if line == FIRST:
				kr = [share(kr[0], who), share(kr[1], who)]
			if SpringPrice.in_a_year(kr[0], kr[1]) > most(who, line == FIRST):
				topic = "dear" if line == PRICE else "first_dear"
			else:
				its["once"] = kr[0]
				its["monthly"] = kr[1]
				_decide(sim, YES if line == PRICE else FIRST)
		NO:
			_decide(sim, NO)
	return {"text": str(texts[topic]).format(numbers), "topic": topic}


static func _decide(sim: NetworkSim, answer: String) -> void:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	its["answer"] = answer
	its["tries"] = 0
	its["with"] = firm.staff.hired
	if is_taken(firm):
		its["done"] = GameDate.add_working_days(firm.day, int((value("done_after") as Dictionary)[_job(its)]))
		OwnPay._begin(firm)
	if _micke_calls_from(firm.day):
		its["race"] = RINGS


static func _hear_micke(sim: NetworkSim, line: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var numbers: Dictionary = _race_numbers(sim.firm)
	if line == "":
		its["race_day"] = RaceDay.saturday(sim.firm)      # kept for him until he has an answer, whatever else is agreed meanwhile
		(its["said"] as Array).append(RINGS)
		return {"text": str(words("race")["asks"]).format(numbers), "topic": "race"}
	var is_yes: bool = line == "race_yes"
	var roof_day: int = RoofDays.day_without_race(sim)
	_race_said(sim, is_yes)
	return {"text": str(words("race")["yes" if is_yes else "no"]["answer"]).format(numbers), "topic": line, "jocke": RoofDays.moved(sim, roof_day) if is_yes else ""}


## What he was told is kept here, whatever the day of the race makes of it. Otherwise he would call for ever.
static func _race_said(sim: NetworkSim, yes: bool) -> void:
	of(sim.firm)["race"] = YES if yes else NO
	RaceDay.told(sim, yes)
	of(sim.firm).erase("race_day")


# ---------------------------------------------------------------------------
# The money

static func done_day(firm: Firm) -> int:
	return int(of(firm).get("done", -1)) if is_taken(firm) else -1


static func is_paying(firm: Firm) -> bool:
	return done_day(firm) >= 0 and done_day(firm) < firm.day


static func hours_taken(firm: Firm) -> int:
	return int((SpringMoney.value("hours") as Dictionary)[_job(of(firm))][SpringMoney._which(firm, done_day(firm))]) if is_paying(firm) else 0


## The boxes or the disks, on the day the work is done.
static func once(firm: Firm) -> void:
	var its: Dictionary = of(firm)
	if done_day(firm) < 0 or firm.day < done_day(firm) or bool(its["bought"]):
		return
	its["bought"] = true
	var texts: Dictionary = SpringMoney.words("book")
	if str(its["who"]) == SHOP:
		firm._pay(int(SpringMoney.value("disks")), str(texts["disks"]), Firm.ONCE)
	else:
		firm._pay(int(SpringPrice.value("boxes_home")) * (1 if str(its["answer"]) == FIRST else 3), str(texts["boxes_one" if str(its["answer"]) == FIRST else "boxes_all"]), Firm.ONCE)


## On the 25th: the first time also what is paid once.
static func month(firm: Firm, out: Array[Dictionary]) -> void:
	if not is_paying(firm):
		return
	var its: Dictionary = of(firm)
	var texts: Dictionary = SpringMoney.words("book")
	var name: Dictionary = {"month": str(GameDate.of(firm.day)["month_name"])}
	if int(its["billed"]) < 0:
		its["billed"] = firm.day
		if int(its["once"]) > 0:
			firm._write(int(its["once"]), str(texts["once_" + _job(its)]), Firm.ONCE, str((Staff.file()["book"] as Dictionary)["work"]))
			out.append({"type": "other_once", "day": firm.day, "amount": int(its["once"]), "said": words("once")[_job(its)]})
	if int(its["monthly"]) > 0:
		firm._write(int(its["monthly"]), str(texts[_job(its)]).format(name), Firm.IN)
		out.append({"type": "other_paid", "day": firm.day, "amount": int(its["monthly"])})
	if str(its["who"]) == HOMES:
		SpringMoney.drive(firm, int((SpringMoney.value("driving") as Dictionary)[_job(its)][SpringMoney._which(firm, done_day(firm))]), name)


static func coming(firm: Firm, bill: int) -> int:
	if done_day(firm) < 0 or done_day(firm) >= bill:
		return 0
	return int(of(firm)["monthly"]) + (int(of(firm)["once"]) if int(of(firm)["billed"]) < 0 else 0)


# ---------------------------------------------------------------------------
# In the state and in a save

static func snapshot(firm: Firm) -> Dictionary:
	var out: Dictionary = of(firm).duplicate(true)
	if is_writing(firm):
		out["pad"] = pad(firm)
		out["letter"] = letter(firm)
	out["name"] = words("names")[out["who"]]
	out["meanwhile"] = meanwhile(firm)
	return out


## What there is to tell of the work before it is done: on the evening of the yes who begins and when, and then how it goes. Each line is for one day, so that
## nobody hears the same twice, and "" is for the days between them.
static func meanwhile(firm: Firm) -> String:
	if not is_taken(firm) or firm.day >= done_day(firm) or not GameDate.is_working_day(firm.day):
		return ""
	var its: Dictionary = of(firm)
	var job: String = _job(its)
	var by: String = str(its["with"])
	var begins: int = begin_day(firm)
	var texts: Dictionary = words("meanwhile")
	var line: String = ""
	if firm.day < begins:
		if GameDate.add_working_days(firm.day, int(value("begins"))) == begins:
			line = str(texts["before" if by != "" else "before_alone"][job])
	else:
		var nth: int = 0
		while GameDate.add_working_days(begins, nth) < firm.day:
			nth += 1
		if by == "":
			line = str(texts["alone"][str(its["who"])]) if nth % 2 == 0 else ""
		elif nth == 0:
			line = str(texts["begins"][job])
		else:
			var call: String = str((texts["calls"][job] as Dictionary).get(str(nth), ""))
			line = "%s %s" % [texts["said"][call][by], texts["until"][job]] if call != "" else ""
	return line.format({"who": str(Staff.info(by)["called"]) if by != "" else "", "begins": SpringJob._date(begins), "done": SpringJob._date(done_day(firm))})


## The day somebody begins there, as it was said on the telephone.
static func begin_day(firm: Firm) -> int:
	var days: int = int((value("done_after") as Dictionary)[_job(of(firm))]) - int(value("begins"))
	var at: int = done_day(firm)
	while days > 0:
		at = GameDate.working_day_before(at)
		days -= 1
	return at


static func is_sound(its: Variant) -> bool:
	if not its is Dictionary:
		return false
	var one: Dictionary = (its as Dictionary).duplicate()
	if one.is_empty():
		return true
	if one.has("race_day"):
		if str(one.get("race", "")) != RINGS or not one["race_day"] is int or not RaceDay.is_its_day(int(one["race_day"])):
			return false
		one.erase("race_day")
	if not Care._same_shape(one, blank()):
		return false
	if not str(one["who"]) in [HOMES, SHOP] or int(one["day"]) < 0 or not ANSWERS.has(str(one["answer"])) or not RACE.has(str(one["race"])) or not (str(one["with"]) == "" or Staff.PEOPLE.has(str(one["with"]))):
		return false
	if not (one["said"] as Array).all(func(said: Variant) -> bool: return said is String and said in [HELLO, ASK, RINGS]) or int(one["tries"]) < 0:
		return false
	for figure: String in SpringPrice.FIGURES:
		if int(one[figure]) < EMPTY or int(one[figure]) > int(SpringPrice.value("most")):
			return false
	for line: Variant in one["lines"] as Dictionary:
		if not LINES.has(str(line)) or not one["lines"][line] is int or int(one["lines"][line]) < 0:
			return false
	return (int(one["done"]) >= int(one["day"]) and has_figures(one)) == (str(one["answer"]) in [YES, FIRST])
