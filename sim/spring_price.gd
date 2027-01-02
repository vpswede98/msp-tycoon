class_name SpringPrice
extends RefCounted
## The home that is walked through with a tape measure, the pad the price is made on, and the two envelopes that are opened on the Wednesday. See SpringJob,
## which keeps the state: {"seen": spots and ways, "found": {find: who by}, "lines": the pad, "says": what stands on the paper, "once", "monthly", "shut", "result"}.
##
## Everything there is to see, what it costs in hours when nobody has seen it, the four demands and the other firm's price are in data/envelope.json.
## The names of the spots are those of the room, tools/godot/build_sippbacken.gd. The pad says what is known and what is a guess, and never what is wise.

const PATH := "res://data/envelope.json"
## What is written on the pad, line by line, and the two figures that go in the envelope.
const LINES: PackedStringArray = ["hours", "boxes", "driving", "month"]
const FIGURES: PackedStringArray = ["once", "monthly"]
const EMPTY := -1
## In `seen`: her paper with the four demands.
const PAPER := "paper"

const WON: PackedStringArray = ["won", "won_seen"]
const NO_ENVELOPE := "none"
const ABSENT := "absent"
const RESULTS: PackedStringArray = ["", "won", "won_seen", "lost_dear", "lost_dear_seen", "lost_missing", "none", "absent"]
## How something was found: by looking or measuring, or because somebody there said so. Otherwise it is who of ours saw it.
const LOOKED := "looked"
const TOLD := "told"


static func blank() -> Dictionary:
	return {"seen": [], "found": {}, "lines": {}, "says": [], "once": EMPTY, "monthly": EMPTY, "shut": false, "result": ""}


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func finds() -> Array:
	return value("finds")


static func find(id: String) -> Dictionary:
	for one: Dictionary in finds():
		if str(one["id"]) == id:
			return one
	return {}


static func demand_ids() -> Array:
	return (value("demands") as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


## What she needs and has not asked for, as the ids that can stand on the paper.
static func need_ids() -> Array:
	return finds().filter(func(one: Dictionary) -> bool: return one.has("offer")).map(func(one: Dictionary) -> String: return str(one["id"]))


static func is_won(its: SpringJob) -> bool:
	return WON.has(str(its.envelope["result"]))


static func has_found(its: SpringJob, id: String) -> bool:
	return (its.envelope["found"] as Dictionary).has(id)


## Something about the home is known from now on. Returns whether it is new.
static func note_found(its: SpringJob, id: String, by: String) -> bool:
	if has_found(its, id):
		return false
	its.envelope["found"][id] = by
	return true


# ---------------------------------------------------------------------------
# There and back

static func check_visit(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	if its.stage != SpringJob.MORNING:
		return SpringJob.refuse(sim, "UNKNOWN_PLACE")
	return NetCommand.accept() if SpringDays.is_the_morning(sim.firm) else SpringJob.refuse(sim, "SPRING_NOT_TODAY", {"date": SpringJob._date(its.visit_day)})


static func visit(sim: NetworkSim) -> Dictionary:
	OutWork.leave(sim)
	sim.place = SpringJob.SITE
	sim.firm.clock = GameDate.minutes_of(str(SpringJob.value("visit")["at"]))
	sim.firm.spring.come_to(SpringJob.LOOKING, sim.firm.day)
	return {"place": SpringJob.SITE}


static func check_there(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if sim.place == SpringJob.SITE and sim.firm.spring.stage == SpringJob.LOOKING else SpringJob.refuse(sim, "SPRING_NOT_THERE")


## Back to our office, where the price is written the same evening. "says" is what is said on the way out and in the car: [{"who", "text"}]. She lets nobody go without her paper, and
## whoever holds the tape has kept their eyes open also when nobody asked.
static func leave(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	var said: Array = []
	if not (its.envelope["seen"] as Array).has(PAPER):
		(its.envelope["seen"] as Array).append(PAPER)
		said.append({"who": SpringTalk.MANAGER, "text": SpringTalk.line(sim.get_state(), SpringTalk.MANAGER, "door")})
	var with: String = SpringJob.goes_along(sim.firm)
	if _sees_now(its, with):
		said.append({"who": with, "text": str((value("sees")[with] as Dictionary)["car"])})
	SpringDays._off_the_map(sim, OutWork.OFFICE)
	sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())
	its.come_to(SpringJob.PAD, sim.firm.day)
	return {"place": sim.place, "says": said}


# ---------------------------------------------------------------------------
# Looking, and the tape

static func spots() -> Array:
	return (value("looks") as Dictionary).keys()


static func check_look(sim: NetworkSim, spot: String) -> Dictionary:
	return check_there(sim) if spots().has(spot) else SpringJob.refuse(sim, "SPRING_NOTHING_THERE", {}, "spot")


## The reply has "text": what there is to see, "first": the first time, and "found": what it tells about the job, or "".
static func look(sim: NetworkSim, spot: String) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	var its_look: Dictionary = value("looks")[spot]
	var id: String = str(its_look.get("find", ""))
	if id != "":
		note_found(its, id, LOOKED)
	return {"text": look_text(its, spot), "first": _note_seen(its, spot), "found": id}


## What there is to see there, with the dates that hang on the walls: they are those of the week we come in.
static func look_text(its: SpringJob, spot: String) -> String:
	return str(value("looks")[spot]["text"]).format({"music_date": SpringJob._date(its.visit_day + 3), "week": week_of(its.visit_day), "next_week": week_of(its.visit_day + 7)})


## The number of the week this day is in, counted as a calendar counts it: week 1 is the one with the first Thursday of the year.
static func week_of(day: int) -> int:
	var thursday: int = day - GameDate.weekday_of(day) + 3
	@warning_ignore("integer_division")
	return (thursday - GameDate.day_of(int(GameDate.of(thursday)["year"]), 1, 1)) / 7 + 1


static func _note_seen(its: SpringJob, what: String) -> bool:
	if (its.envelope["seen"] as Array).has(what):
		return false
	(its.envelope["seen"] as Array).append(what)
	return true


## The way the tape lies between these two, whichever end is held first: {"id", ...}, or {}.
static func way(from: String, to: String) -> Dictionary:
	for one: Dictionary in value("ways"):
		if from != to and (one["ends"] as Array).has(from) and (one["ends"] as Array).has(to):
			return one
	return {}


static func check_measure(sim: NetworkSim, from: String, to: String) -> Dictionary:
	var there: Dictionary = check_there(sim)
	if not bool(there["ok"]):
		return there
	var ends: Array = value("tape")
	if not ends.has(from) or not ends.has(to):
		return SpringJob.refuse(sim, "SPRING_NO_TAPE_THERE", {}, "from" if not ends.has(from) else "to")
	if from == to:
		return SpringJob.refuse(sim, "SPRING_SAME_END", {}, "to")
	return NetCommand.accept() if not way(from, to).is_empty() else SpringJob.refuse(sim, "SPRING_ROUND_THE_CORNER", {}, "to")


## The reply has "metres", "text", "first", and "says": what the one who holds the other end has seen from there, the first time, or {}.
static func measure(sim: NetworkSim, from: String, to: String) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	var its_way: Dictionary = way(from, to)
	note_found(its, "length", LOOKED)
	var out: Dictionary = {"metres": float(its_way["metres"]), "text": str(its_way["text"]), "first": _note_seen(its, "way/" + str(its_way["id"])), "says": {}}
	var with: String = SpringJob.goes_along(sim.firm)
	if _sees_now(its, with):
		out["says"] = {"who": with, "text": str((value("sees")[with] as Dictionary)["there"])}
	return out


## Whoever came along has their own one thing to see, and says it once. True when they say it now. Somebody who has seen it already keeps quiet.
static func _sees_now(its: SpringJob, who: String) -> bool:
	return (value("sees") as Dictionary).has(who) and note_found(its, str((value("sees")[who] as Dictionary)["find"]), who)


## What the game shows in the home: "found" is what has been learnt, "holds" who has the other end of the tape.
static func home(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	return {"found": (its.envelope["found"] as Dictionary).keys(), "holds": SpringJob.goes_along(sim.firm), "minutes_left": SpringTalk.minutes_left(sim.firm.clinic.heard),
			"paper": _paper(its), "seen": (its.envelope["seen"] as Array).filter(func(one: String) -> bool: return (value("looks") as Dictionary).has(one)).map(func(one: String) -> Dictionary:
				return {"spot": one, "text": look_text(its, one)})}


## Her paper, when we have it: {"head", "lines": [{"id", "text"}]}, or {}.
static func _paper(its: SpringJob) -> Dictionary:
	if not (its.envelope["seen"] as Array).has(PAPER):
		return {}
	return {"head": str(value("paper_head")), "lines": (value("demands") as Array).map(func(one: Dictionary) -> Dictionary: return {"id": one["id"], "text": one["asks"]})}


# ---------------------------------------------------------------------------
# The pad

static func check_pad(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	if its.stage in [SpringJob.LOOKING, SpringJob.PAD]:
		return NetCommand.accept() if its.stage == SpringJob.LOOKING or Sites.is_ours(sim, sim.place) else SpringJob.refuse(sim, "AT_OUR_DESK")
	return SpringJob.refuse(sim, "SPRING_SHUT" if bool(its.envelope["shut"]) else "SPRING_NO_PAD")


static func check_write(sim: NetworkSim, line: String, number: int) -> Dictionary:
	if OtherOne.is_writing(sim.firm):
		return OtherOne.check_write(sim, line, number)
	if not LINES.has(line) and not FIGURES.has(line):
		return SpringJob.refuse(sim, "SPRING_NO_LINE", {}, "line")
	var most: int = int(value("most_hours" if line == "hours" else "most"))
	if number < EMPTY or number > most:
		return SpringJob.refuse(sim, "SPRING_BAD_HOURS" if line == "hours" else "SPRING_BAD_PRICE", {"most": SchoolWork.kr(most)}, "value")
	return check_pad(sim)


## -1 rubs a number out.
static func write(sim: NetworkSim, line: String, number: int) -> Dictionary:
	if OtherOne.is_writing(sim.firm):
		return OtherOne.write(sim, line, number)
	var its: Dictionary = sim.firm.spring.envelope
	if FIGURES.has(line):
		its[line] = number
		return {}
	if line == "month" and int(its["monthly"]) in [EMPTY, int((its["lines"] as Dictionary).get(line, EMPTY))]:
		its["monthly"] = number            # nobody writes the same number twice: it stands on the last page too, where it can be changed
	if number == EMPTY:
		(its["lines"] as Dictionary).erase(line)
	else:
		its["lines"][line] = number
	return {}


## What can stand on the paper that goes in the envelope: an answer to each demand, once her paper has been read, and what has been found that she needs.
static func can_say(its: SpringJob) -> Array:
	var out: Array = demand_ids() if (its.envelope["seen"] as Array).has(PAPER) else []
	return out + need_ids().filter(func(id: String) -> bool: return has_found(its, id))


static func check_offer(sim: NetworkSim, lines: Array) -> Dictionary:
	var pad_there: Dictionary = check_pad(sim)
	if not bool(pad_there["ok"]):
		return pad_there
	var can: Array = can_say(sim.firm.spring)
	for i: int in lines.size():
		if not can.has(lines[i]) or lines.find(lines[i]) != i:
			return SpringJob.refuse(sim, "SPRING_NO_LINE", {}, "lines")
	return NetCommand.accept() if lines.size() <= int(value("room")) else SpringJob.refuse(sim, "SPRING_PAPER_FULL", {"room": int(value("room"))}, "lines")


static func offer(sim: NetworkSim, lines: Array) -> Dictionary:
	sim.firm.spring.envelope["says"] = lines.duplicate()
	return {}


static func check_shut(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	if its.stage == SpringJob.LOOKING:
		return SpringJob.refuse(sim, "SPRING_SHUT_AT_HOME")
	var pad_there: Dictionary = check_pad(sim)
	if not bool(pad_there["ok"]):
		return pad_there
	for figure: String in FIGURES:
		if int(its.envelope[figure]) == EMPTY:
			return SpringJob.refuse(sim, "SPRING_NO_" + figure.to_upper(), {}, figure)
	return NetCommand.accept()


## Licked and shut. Nobody can change it after that.
static func shut(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	its.envelope["shut"] = true
	its.come_to(SpringJob.SENT, sim.firm.day)
	return {}


## The three lines that are paid once, added together, or -1 while none of them has a number.
static func added(its: SpringJob) -> int:
	var lines: Dictionary = its.envelope["lines"]
	if not ["hours", "boxes", "driving"].any(func(line: String) -> bool: return lines.has(line)):
		return EMPTY
	return int(lines.get("hours", 0)) * int(Staff.value("hour_sold")) + int(lines.get("boxes", 0)) + int(lines.get("driving", 0))


## The pad as it lies there. Each line: {"id", "name", "unit", "known": [texts], "guess": [texts], "value": -1 without one, "kr"}. "added" is the first three
## added together, "offer" what can stand on the paper: {"id", "text", "asked": one of her four, "on"}, and "room" how many lines it has.
static func pad(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	var names: Dictionary = value("pad")
	var written: Dictionary = its.envelope["lines"]
	var numbers: Dictionary = _numbers(firm)
	var lines: Array = []
	for id: String in LINES:
		var number: int = int(written.get(id, EMPTY))
		lines.append({"id": id, "name": str(names[id]["name"]), "unit": str(names[id]["unit"]), "value": number, "kr": number * int(Staff.value("hour_sold")) if id == "hours" and number > 0 else number,
				"known": _texts(firm, names[id]["known"], numbers), "guess": _texts(firm, names[id]["guess"], numbers)})
	var says: Array = its.envelope["says"]
	var offers: Array = can_say(its).map(func(id: String) -> Dictionary: return {"id": id, "text": offer_line(firm, id), "asked": demand_ids().has(id), "on": says.has(id)})
	return {"lines": lines, "added": added(its), "each_hour": int(Staff.value("hour_sold")), "once": int(its.envelope["once"]), "monthly": int(its.envelope["monthly"]), "offer": offers, "room": int(value("room")),
			"paper": _paper(its), "shut": bool(its.envelope["shut"])}


## Those that are so now. A text can lean on something that has been found, on something that has not, on what has been measured or on what somebody has said.
static func _texts(firm: Firm, all: Array, numbers: Dictionary) -> Array:
	return all.filter(func(one: Dictionary) -> bool: return _is_so(firm, one)).map(func(one: Dictionary) -> String: return str(one["text"]).format(numbers))


static func _is_so(firm: Firm, one: Dictionary) -> bool:
	var its: SpringJob = firm.spring
	if one.has("found") and not has_found(its, str(one["found"])) or one.has("not_found") and has_found(its, str(one["not_found"])):
		return false
	if one.has("seen") and not (its.envelope["seen"] as Array).has(str(one["seen"])):
		return false
	if one.has("heard") and not firm.clinic.heard.has(str(one["heard"])) or one.has("not_heard") and firm.clinic.heard.has(str(one["not_heard"])):
		return false
	match str(one.get("when", "")):
		"hired":
			return firm.staff.works_here()
		"alone":
			return not firm.staff.works_here()
		"clinic_month":
			return firm.clinic.contract == "month"
		"school_month":
			return firm.school.contract == "month"
	return true


static func _numbers(firm: Firm) -> Dictionary:
	var home_kr: int = int(value("boxes_home"))
	var km: int = int(value("km_round"))
	return {"hour": int(Staff.value("hour_sold")), "home_kr": SchoolWork.kr(home_kr), "three_kr": SchoolWork.kr(home_kr * 3), "km_kr": int(value("km_kr")), "km": km, "trip_kr": km * int(value("km_kr")),
			"who": str(Staff.info(firm.staff.hired)["called"]) if firm.staff.hired != "" else "", "pay": SchoolWork.kr(firm.staff.pay_each_month()), "today": SchoolWork.kr(int(value("today"))),
			"clinic": SchoolWork.kr(int(OutWork.value(OutWork.CLINIC, "month"))), "school": SchoolWork.kr(int(Staff.value("school_month")))}


## Our own words on the paper, for one of her four or for something she had not asked about.
static func offer_line(firm: Firm, id: String) -> String:
	for one: Dictionary in value("demands"):
		if str(one["id"]) == id:
			return str(one["alone" if one.has("alone") and not firm.staff.works_here() else "offer"]).format(_numbers(firm))
	return str(find(id)["offer"])


# ---------------------------------------------------------------------------
# The Wednesday

static func stay_away(its: SpringJob) -> void:
	its.envelope["result"] = ABSENT


## She opens both.
static func open_both(its: SpringJob) -> void:
	if str(its.envelope["result"]) == "":
		its.envelope["result"] = judge(its.envelope)


static func in_a_year(once: int, monthly: int) -> int:
	return once + 12 * monthly


static func theirs() -> int:
	return in_a_year(int(value("other")["once"]), int(value("other")["monthly"]))


## Whoever answers all four. Of two that do it is the cheaper in a year, except that we may cost up to a tenth more when the paper has something on it that
## she had not asked for and needs. The other firm has answered all four.
static func judge(its: Dictionary) -> String:
	if not bool(its["shut"]):
		return NO_ENVELOPE
	if missing(its) != "":
		return "lost_missing"
	var ours: int = in_a_year(int(its["once"]), int(its["monthly"]))
	var has_seen: bool = seen_on_paper(its) != ""
	if ours <= theirs():
		return "won"
	if has_seen and ours * 100 <= theirs() * (100 + int(value("more_percent"))):
		return "won_seen"
	return "lost_dear_seen" if has_seen else "lost_dear"


## The first of her four that our paper does not answer, or "".
static func missing(its: Dictionary) -> String:
	for id: String in demand_ids():
		if not (its["says"] as Array).has(id):
			return id
	return ""


## The first thing on our paper that she needs and had not asked for, or "".
static func seen_on_paper(its: Dictionary) -> String:
	for id: String in need_ids():
		if (its["says"] as Array).has(id):
			return id
	return ""


## For what she says: the difference in a year, what she misses and what she had not thought of.
static func said_values(its: SpringJob) -> Dictionary:
	var paper: Dictionary = its.envelope
	var ours: int = in_a_year(maxi(0, int(paper["once"])), maxi(0, int(paper["monthly"])))
	var out: Dictionary = {"differs": SchoolWork.kr(absi(ours - theirs())), "once": SchoolWork.kr(maxi(0, int(paper["once"]))), "monthly": SchoolWork.kr(maxi(0, int(paper["monthly"]))), "missing": "", "seen": ""}
	if bool(paper["shut"]) and missing(paper) != "":
		for one: Dictionary in value("demands"):
			if str(one["id"]) == missing(paper):
				out["missing"] = str(one["missed"])
	if seen_on_paper(paper) != "":
		out["seen"] = str(find(seen_on_paper(paper))["hers"])
	return out


## The hours it costs on the day it is wired that some things were never seen. Nobody has to drill who has found the pipe.
static func late_hours(its: SpringJob) -> int:
	var out: int = 0
	for one: Dictionary in finds():
		if not has_found(its, str(one["id"])) and not has_found(its, str(one.get("unless", ""))):
			out += int(one.get("hours", 0))
	return out


# ---------------------------------------------------------------------------
# In a save

## Whether this could have come to be. `stage` is what SpringJob has come to.
static func is_sound(its: Dictionary, stage: String) -> bool:
	if not Care._same_shape(its, blank()) or not RESULTS.has(str(its["result"])):
		return false
	var known: Array = spots() + (value("ways") as Array).map(func(one: Dictionary) -> String: return "way/" + str(one["id"])) + [PAPER]
	if not (its["seen"] as Array).all(func(one: Variant) -> bool: return one is String and known.has(one)):
		return false
	for id: Variant in its["found"] as Dictionary:
		if not id is String or find(id as String).is_empty() or not its["found"][id] is String or not (str(its["found"][id]) in [LOOKED, TOLD] or Staff.PEOPLE.has(str(its["found"][id]))):
			return false
	for line: Variant in its["lines"] as Dictionary:
		if not LINES.has(str(line)) or not its["lines"][line] is int or int(its["lines"][line]) < 0 or int(its["lines"][line]) > int(value("most_hours" if str(line) == "hours" else "most")):
			return false
	for figure: String in FIGURES:
		if int(its[figure]) < EMPTY or int(its[figure]) > int(value("most")) or (bool(its["shut"]) and int(its[figure]) == EMPTY):
			return false
	var can: Array = demand_ids() + need_ids().filter(func(id: String) -> bool: return (its["found"] as Dictionary).has(id))
	var says: Array = its["says"]
	if says.size() > int(value("room")) or not says.all(func(one: Variant) -> bool: return one is String and can.has(one) and says.count(one) == 1):
		return false
	# What has been opened has been judged, and by nobody else than her.
	var is_judged: bool = SpringJob.STAGES.find(stage) >= SpringJob.STAGES.find(SpringJob.ANSWER)
	if bool(its["shut"]) and SpringJob.STAGES.find(stage) < SpringJob.STAGES.find(SpringJob.SENT):
		return false
	if str(its["result"]) == "":
		return true
	return str(its["result"]) == ABSENT and not bool(its["shut"]) or is_judged and str(its["result"]) == judge(its)
