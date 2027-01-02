extends "res://tests/case_spring.gd"
## Base for the tests of the own pay, 1 April and the last 25th. came(first, who) gives a host in the days after January with it decided who got us first and who works
## here. Nobody does anything at the first home or at Barometerboden, since those days have their own tests: Jocke puts it right. to_day() goes home until a day, and letter() until the one of 1 April.

## Whether anybody goes to the first home, or to Barometerboden, on the days we are expected there.
var drives: bool = true

const RIGHT: Dictionary = {"homes": [24000, 8700], "shop": [9500, 6200]}



func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		RaceDay.forced = -1
		Rings.forced = -1
		SpringJob.forced = -1
		Roofs.forced = -1
		Auction.forced = -1
		Care.forced = -1


func sim(h: GameHost) -> NetworkSim:
	return h._sim


func came(first: String = "homes", who: String = "malin", money: int = 28000) -> GameHost:
	if RaceDay.forced == -1:
		RaceDay.forced = 0      # Micke calls about it the same evening. Whoever tests that turns it on first
	var h: GameHost = on("over", who)
	var its_own: SpringJob = rules(h)
	if first != "homes":
		its_own.first = first
		its_own.envelope["monthly"] = 19000
		its_own.envelope["result"] = SpringPrice.judge(its_own.envelope)
		its_own.letters["shop"]["answer"] = "first" if first == "shop" else "april"
	sim(h).firm.money = money
	if who != "nobody":
		sim(h).firm.school.contract = "month"      # as whoever has called Agneta about it
	go(h, "garage")
	return h


## Home until that day. The first of the homes, or Barometerboden, is done on the way there.
func to_day(h: GameHost, year: int, month: int, day: int) -> void:
	goes_on(h, func() -> bool: return sim(h).firm.day >= GameDate.day_of(year, month, day))


func goes_on(h: GameHost, until_when: Callable, days: int = 200) -> void:
	var f: Firm = sim(h).firm
	for _day: int in days:
		if until_when.call():
			return
		if drives and HomeDay.is_the_morning(f):
			does(h, VisitHomeCommand.new())      # there and home again: after two days of that Jocke does the rest
			does(h, LeaveHomeCommand.new())
		if drives and ShopDay.is_today(f) and not bool(ShopDay.of(f)["begun"]):
			does(h, ShopDriveCommand.new(ShopDay.TABLE))      # the same there: nobody touches anything until five, and Jocke does it on the second day
			does(h, ShopWorkCommand.new("five", "", ShopWork.YOU))
		last = sim(h).end_day(f.day + 1)
	check(false, "it never comes: %s" % firm(h)["date"]["text"])


## What the last day brought.
var last: Array[Dictionary] = []


func brought(type: String) -> Array:
	return last.filter(func(event: Dictionary) -> bool: return str(event["type"]) == type)


func letter(h: GameHost) -> void:
	goes_on(h, func() -> bool: return not rules(h).other.is_empty())


func reads(h: GameHost) -> void:
	go(h, "office")
	does(h, ReadLetterCommand.new(str(rules(h).other["who"])))


func figures(h: GameHost, once: int, monthly: int) -> void:
	does(h, WritePadCommand.new("once", once))
	does(h, WritePadCommand.new("monthly", monthly))


## The letter read, a price they can pay, and that answer.
func answers(h: GameHost, line: String) -> void:
	var who: String = str(rules(h).other["who"])
	reads(h)
	figures(h, RIGHT[who][0], RIGHT[who][1])
	calls_up(h, who)
	calls_up(h, who, line)


func said(h: GameHost) -> String:
	return str(its(h)["pay"]["said"])


func pays(h: GameHost, wants: bool = true) -> void:
	does(h, SetOwnPayCommand.new(wants))


func lines_of_month(h: GameHost) -> Array:
	return (firm(h)["months"] as Array)[-1]["lines"] as Array
