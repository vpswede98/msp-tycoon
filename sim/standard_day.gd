class_name StandardDay
extends RefCounted
## "The way we do it" as a day in the story. When the first home is done, the other two lend us their offices. It begins at nine in our office: the player writes the paper
## from the home they did themselves, and whoever works for us goes to the other two with it. With nobody employed the player goes with their own paper, and what is
## looked up takes their own time. What there is no time for is done on the next working day.
##
## The paper and the homes are those of Standard. This class says when the day comes, who goes, what the clock is afterwards, and what the homes pay each month. The state is
## the dictionary Standard.story, {} when the paper is only tried. The figures and the words are in data/standard_day.json.

const PATH := "res://data/standard_day.json"

const TODAY := "today"
const WAITING := "waiting"    ## home for the evening, and something is left
const OVER := "over"
const STAGES: PackedStringArray = ["today", "waiting", "over"]
const YOU := "you"


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return file()[key]


## "times" is how many days it has taken, "plain" why the paper did not start from the player's own way, and "done" the day each home worked. "hangs" is true when the paper
## has been put up on the wall.
static func blank() -> Dictionary:
	return {"day": -1, "stage": TODAY, "times": 1, "plain": "", "done": {}, "hangs": false}


static func of(firm: Firm) -> Dictionary:
	return firm.standard.story


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


static func is_today(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == TODAY


static func is_over(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == OVER


# ---------------------------------------------------------------------------
# Who goes

## Whoever works for us, or the player. When the paper is only tried it is always the same one.
static func goes(firm: Firm) -> String:
	if not is_on(firm):
		return Standard.who()
	return firm.staff.hired if firm.staff.works_here() else NetworkSim.PLAYER


## Their name in a sentence.
static func called(firm: Firm) -> String:
	return "" if goes(firm) == NetworkSim.PLAYER else str(Staff.info(goes(firm))["called"])


# ---------------------------------------------------------------------------
# The date

static func _date() -> int:
	var at: Dictionary = value("first")
	return GameDate.day_of(int(at["year"]), int(at["month"]), int(at["day"]))


## The day it comes, from this day on, or -1. Only a home that is done can be written down, by the player or by Jocke. SpringDays.paper_day() is where it is asked.
static func next(firm: Firm, from: int) -> int:
	if firm.standard.is_on() or not HomeDay.is_over(firm) and not HomeDay.is_jockes_turn(firm):
		return -1
	return first_day(firm, from)


## The first day from this one on that they can lend us both offices.
static func first_day(firm: Firm, from: int) -> int:
	return GameDate.working_day_from(maxi(maxi(from, _date()), HomeEnd.jocke_day(firm) + 1))


static func waiting(firm: Firm) -> Array[Dictionary]:
	var at: int = SpringDays.paper_day(firm, firm.day + 1)
	if at >= 0:
		return [{"day": at, "text": str(value("calendar")["first"]), "mark": str(value("calendar")["mark"]), "told": true}]
	if is_on(firm) and not is_over(firm):
		var out: Array[Dictionary] = [{"day": GameDate.working_day_from(firm.day + 1), "text": str(value("calendar")["again"]), "told": true}]
		if int(of(firm)["times"]) >= int(value("most")):
			out[0]["then"] = -1  # somebody else does the rest that day, and to hear of it is no reason to come in
		return out
	return []


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	for one: Dictionary in waiting(firm):
		out.append_array([int(one["day"]), GameDate.working_day_from(int(one["day"]) + 1)])
	return out


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if SpringDays.paper_day(firm, firm.day) == firm.day:
		begin(sim)
		_morning(firm, "paper_morning", out)
		return
	if not is_on(firm):
		return
	var its: Dictionary = of(firm)
	if is_over(firm):
		its["hangs"] = true  # somebody else has put it up
		return
	its["stage"] = WAITING
	if not GameDate.is_working_day(firm.day):
		return
	its["times"] += 1
	if int(its["times"]) > int(value("most")):
		_finish(sim)
		out.append({"type": "paper_finished", "day": firm.day, "who": firm.staff.hired} if firm.staff.works_here() else {"type": "paper_finished_jocke", "day": firm.day})
		return
	its["stage"] = TODAY
	_morning(firm, "paper_again", out)


static func _morning(firm: Firm, event: String, out: Array[Dictionary]) -> void:
	firm.clock = GameDate.minutes_of(str((value("begins_late") as Dictionary).get(goes(firm), value("begins"))))
	out.append({"type": event, "day": firm.day, "needs_player": true})


## The other two homes are there from now on. The first one stays as the player left it.
static func begin(sim: NetworkSim) -> void:
	var its: Dictionary = blank()
	its["day"] = sim.firm.day
	its["plain"] = StandardWay.why_not(sim)
	its["done"] = {Standard.order()[0]: int(HomeDay.of(sim.firm)["day"])}
	sim.firm.standard.story = its
	StandardRun.begin(sim)


# ---------------------------------------------------------------------------
# The clock

## How long it takes to go there now, in half hours.
static func takes(sim: NetworkSim, place: String, by: String) -> int:
	var standard: Standard = sim.firm.standard
	var hours: Dictionary = Standard.file()["hours"]
	if by == Standard.SELF:
		return int(hours["by_hand"] if int(standard.places[place]["halves"]) == 0 else hours["mend"])
	return mini(Standard.day(), Standard.takes(standard.papers[-1], standard.due(place))) if standard.version() > 0 else 0


## Whether there is time to go there today. Nobody has to be back in the evening of another day.
static func check_time(sim: NetworkSim, place: String, by: String) -> Dictionary:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return NetCommand.accept()
	var tomorrow: String = str(GameDate.of(GameDate.working_day_from(firm.day + 1))["text"])
	var with: Dictionary = {"place": Sites.called(sim, place), "date": tomorrow, "who": called(firm)}
	if not is_today(firm) or firm.clock > GameDate.minutes_of(str(value("last"))):
		return NetCommand.refuse("PAPER_LATE", sim.error_text("PAPER_LATE", with))
	if by == "dragan" and HomeClock.is_son_day(firm) and firm.clock + takes(sim, place, by) * int(value("half")) > GameDate.minutes_of(str(value("son"))):
		return NetCommand.refuse("PAPER_SON", sim.error_text("PAPER_SON", with))
	return NetCommand.accept()


## Somebody has been there, and this is how long it took. When all of it works, or nobody can go anywhere more today, it is evening.
static func came_back(sim: NetworkSim, halves: int) -> void:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return
	firm.clock += halves * int(value("half"))
	for site: String in Standard.order():
		if not (of(firm)["done"] as Dictionary).has(site) and Standard.works(sim, site):
			of(firm)["done"][site] = firm.day
	if open_places(sim).is_empty():
		of(firm)["stage"] = OVER
	if is_over(firm) or firm.clock > GameDate.minutes_of(str(value("last"))):
		firm.clock = maxi(firm.clock, firm.evening())


static func open_places(sim: NetworkSim) -> Array:
	return Standard.order().filter(func(site: String) -> bool: return not Standard.works(sim, site))


## The days are over, and what is left is done by hand: everything out of the way, and then the lines that hold in every home.
static func _finish(sim: NetworkSim) -> void:
	for site: String in open_places(sim):
		StandardRun.by_hand(sim, site, goes(sim.firm) if sim.firm.staff.works_here() else YOU)
	came_back(sim, 0)


# ---------------------------------------------------------------------------
# The money

## The homes that are done before this day.
static func done_before(firm: Firm, day: int) -> Array:
	if not HomeDay.is_over(firm) or int(HomeDay.of(firm)["day"]) >= day:
		return []
	return Standard.order().filter(func(site: String) -> bool: return site == HomeDay.place() or is_on(firm) and int((of(firm)["done"] as Dictionary).get(site, day)) < day)


## A third of what we wrote in January for each home that is done.
static func month_sum(firm: Firm, day: int) -> int:
	return roundi(float(firm.spring.envelope["monthly"]) * done_before(firm, day).size() / Standard.order().size())


## One bill a month for the homes that are done.
static func money(firm: Firm) -> Array[Dictionary]:
	if int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return []
	var done: Array = done_before(firm, firm.day)
	var sum: int = month_sum(firm, firm.day)
	if sum <= 0:
		return []
	var texts: Dictionary = value("book")
	var names: Array = done.map(func(site: String) -> String: return str(OutWork.read_file(Standard.SITES_PATH)[site]["name"]))
	firm._write(sum, str(texts["all" if done.size() == Standard.order().size() else "some"]).format({"month": GameDate.of(firm.day)["month_name"], "places": GuideAuction._together(names)}), Firm.IN)
	return [{"type": "homes_paid", "day": firm.day, "amount": sum}]


# ---------------------------------------------------------------------------
# The words

## The lines of the paper: {id: {"before", "value", "after", "same", "look", "leave", "fact"}}, as they are for the player's way and for whoever goes.
static func lines(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = (Standard.file()["lines"] as Dictionary).duplicate(true)
	if not is_on(sim.firm):
		return out
	var values: Dictionary = Standard.values(sim)
	var other: Dictionary = {}
	if str(values["port"]) != "":
		other["visitors"] = "visitors_port"
	if int(values["lift"]) == 0:
		other["lift"] = "lift_shut"
	for id: String in out:
		if other.has(id):
			(out[id] as Dictionary).merge(value("lines")[other[id]], true)
		if goes(sim.firm) == NetworkSim.PLAYER:
			(out[id] as Dictionary).merge(value("you")[other.get(id, id)], true)
	return out


## What somebody writes about a visit, in their own way. Malin has no capitals.
static func told(by: String, id: String) -> String:
	return str((value("voices") as Dictionary).get(by, {}).get(id, Standard.file()["tells"][id]))


static func voice(by: String, text: String) -> String:
	return HomeTalk.voice(by, text)


## For the state, under "standard" and "story".
static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm).duplicate(true)
	its["clock"] = GameDate.time_text(firm.clock)
	its["plain"] = str((value("plain") as Dictionary).get(str(its["plain"]), ""))
	its["alone"] = goes(firm) == NetworkSim.PLAYER
	its["late"] = {}
	for place: String in Standard.order().slice(1):
		its["late"][place] = {}
		for by: String in [goes(firm), Standard.SELF]:
			var why: Dictionary = check_time(sim, place, by)
			its["late"][place][by] = "" if bool(why["ok"]) else str(why["text"])
	return its


## Whether this could have come to be, for a save.
static func is_sound(raw: Variant, places: Dictionary) -> bool:
	if not raw is Dictionary:
		return false
	if (raw as Dictionary).is_empty():
		return true
	if not Care._same_shape(raw, blank()) or places.is_empty():
		return false
	var its: Dictionary = raw
	if not STAGES.has(str(its["stage"])) or int(its["day"]) < 0 or int(its["times"]) < 1 or str(its["plain"]) != "" and not (value("plain") as Dictionary).has(str(its["plain"])):
		return false
	return (its["done"] as Dictionary).keys().all(func(site: Variant) -> bool: return Standard.is_place(str(site)) and its["done"][site] is int)
