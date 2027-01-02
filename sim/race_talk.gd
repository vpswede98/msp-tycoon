class_name RaceTalk
extends RefCounted
## What people at the gravel pit have to say, and the mail on the Monday after. Each of them has a few lines for every part of the day, and says the last
## ones they had when nothing new has come. The words are in data/race_words.json. Nothing here changes anything but what has been heard.

const MICKE := "micke"
const LASSE := "lasse"
## Where in the day something was said is kept as "micke/morning".
const MORNING := "morning"
const READY := "ready"
const CRUSHED := "crushed"
const STOPPED := "stopped"
const PLAIN := "break_plain"
const BOTH := "break_ready"
const PAID := "evening_paid"
## Lasse, when Micke had to buy the cable out of the same tin. Said before the rest of the evening.
const BOUGHT := "evening_bought"
const SPARED := "spared"
## What is said when there is nothing for the part of the day it is.
const BEFORE: Dictionary = {"morning_again": "morning", "ready": "morning", "crushed": "heats", "stopped": "final", "break_plain": "break", "break_ready": "break", "evening_paid": "evening", "spared": "final",
		"mended": "heats", "break": "heats", "final": "break", "storm": "heats", "heats": "morning", "evening": "break"}


static func of(state: Dictionary) -> Dictionary:
	return (state["firm"] as Dictionary).get("race", {}) as Dictionary


static func people() -> Dictionary:
	return RaceDay.words()["people"]


static func called(who: String) -> String:
	return str(people()[who]["name"])


## Which part of the day it is for this one.
static func part(its: Dictionary, who: String) -> String:
	var now: String = str(its["state"])
	match now:
		RaceDay.MORNING:
			if bool(its["all"]):
				return READY
			return "morning_again" if (its["said"] as Array).has(who + "/" + MORNING) else MORNING
		RaceDay.HEATS:
			return CRUSHED if not bool(its["all"]) else now
		RaceDay.FINAL:
			if not bool(its["all"]):
				return STOPPED
			return SPARED if int(its["beat"]) == 1 and bool(its["spare"]) else now
		RaceDay.BREAK:
			if who == MICKE:
				return PLAIN if int(its["loose"]) < 0 else BOTH if has_both(its) else now
		RaceDay.EVENING:
			if who == LASSE and bool(its["paid"]):
				return PAID
	return now


## Two roads lie there, one of them shut, and everything works.
static func has_both(its: Dictionary) -> bool:
	return bool(its["all"]) and not (its["waits"] as Array).is_empty()


static func lines(its: Dictionary, who: String) -> Array:
	var own: Dictionary = people()[who]["says"]
	var at: String = part(its, who)
	while not own.has(at):
		at = str(BEFORE[at])
	if who == LASSE and at == RaceDay.EVENING and str(its["cable_from"]) == RaceDay.MICKE:
		var numbers: Dictionary = {"kr": SchoolWork.kr(int(its["kr"])), "all": SchoolWork.kr(int(RaceDay.value("pay"))), "cost": SchoolWork.kr(int(RaceDay.value("cable_costs")))}
		return (own[BOUGHT] as Array).map(func(line: String) -> String: return line.format(numbers)) + (own[at] as Array)
	return own[at]


## What the player can say to Micke when they may begin, or "".
static func begin_text(its: Dictionary) -> String:
	if not str(its["state"]) in [RaceDay.MORNING, RaceDay.BREAK] or not bool(its["all"]):
		return ""
	return str(people()[MICKE]["begin"][its["state"]])


static func check(sim: NetworkSim, who: String) -> Dictionary:
	if not people().has(who):
		return NetCommand.refuse("UNKNOWN_PERSON", sim.error_text("UNKNOWN_PERSON"), "who")
	return RaceDay.check_there(sim, RaceDay.THERE)


static func hear(sim: NetworkSim, who: String) -> Dictionary:
	var its: Dictionary = RaceDay.snapshot(sim)
	var out: Array = lines(its, who)
	var key: String = who + "/" + str(its["state"])
	if not sim.firm.race.said.has(key):
		sim.firm.race.said.append(key)
	return {"lines": out.duplicate()}


## The mail that Micke writes on the Monday after, or {}: {"id", "day", "at", "from", "subject", "lines"}.
static func mail(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	if its.is_empty() or not bool(its["monday"]):
		return {}
	var id: String = "race_monday" if str(its["state"]) == RaceDay.OVER else "race_without_us"
	var out: Dictionary = (RaceDay.words()["mails"][id] as Dictionary).duplicate(true)
	out.merge({"id": id, "day": int(its["day"]) + 2, "at": GameDate.minutes_of(str(out["time"]))})
	return out
