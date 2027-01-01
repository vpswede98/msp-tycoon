class_name Staff
extends RefCounted
## Somebody who works for the firm: the three who answer the note, what was asked of each, who was chosen, the paper
## they take with them, and what they tell about it afterwards. Nothing here is decided by chance. What goes wrong comes from what was left
## off the paper and what that person does not know: see StaffErrand. The values and the words are in data/staff.json.

const PATH := "res://data/staff.json"
const PEOPLE: PackedStringArray = ["malin", "kent_ove", "dragan", "marita"]
## Those who read the note the first time it hangs there. The fourth writes when all three of them have.
const FIRST: PackedStringArray = ["malin", "kent_ove", "dragan"]
const LINES: PackedStringArray = ["where", "page", "what", "copier", "ask_first", "try_all", "write_down", "vouch"]
## Why somebody rings from the school, and what they can be told: see answers().
const PAGE := "page"
const WHAT := "what"
const REFUSED := "refused"
const STILL := "still"
const TEACHER := "teacher"
const LESSON := "lesson"
const WAYS: PackedStringArray = ["time", "range", "typed", "free"]

## The day the note went up in the window, or -1.
var note_day: int = -1
## The note hangs in the window now, and somebody is still to be chosen.
var looking: bool = false
## Who wrote the times before this one, and what each of them has been asked then: {who: [questions]}.
var before: Dictionary = {}
## Who has written: {who: day}.
var letters: Dictionary = {}
## Who has been to the office to talk, and what they were asked: {who: [questions]}.
var met: Dictionary = {}
var hired: String = ""
var since: int = -1
var hours: int = 0
## The last day they work, once notice has been given, or -1. `was` is who has worked here before.
var end_day: int = -1
var was: Array = []
## The paper: {"lines": [ids], "way", "value"}, or {}.
var paper: Dictionary = {}
## What they have to tell: [{"id", "values"}], and what they could not get past: "" or one of the reasons below.
var tells: Array = []
var stuck: String = ""
## What has been earned and is not paid yet, and how many months have been.
var earned: int = 0
var months: int = 0
## What somebody working here brought last month, less what it cost.
var brought: int = 0
## What was bought for them: "binder", "mobile".
var things: Array = []
## The player has been told that there is not money enough for the pay this month.
var warned: bool = false


## Whether anybody is looked for with a note in the window: "open_applicants" in data/site_work.json. A test can say otherwise, as with OutWork.forced.
static var forced: int = -1


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH)["open_applicants"])


## Whether somebody can work here at all: from the note of July, or from the one of January. See SpringJob.
static func may_hire(firm: Firm) -> bool:
	return is_open() or firm.spring.is_on()


## What somebody says and writes about themselves: about the school in July, and about the homes and the warehouse in January.
static func talk(firm: Firm, who: String) -> Dictionary:
	return SpringJob.person(who) if firm.spring.is_on() else info(who)


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func info(who: String) -> Dictionary:
	return (file()["people"] as Dictionary)[who]


static func value(key: String) -> Variant:
	return (file()["values"] as Dictionary)[key]


func reset() -> void:
	var fresh := Staff.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func to_save() -> Dictionary:
	return {"note_day": note_day, "looking": looking, "before": before.duplicate(true), "letters": letters.duplicate(), "met": met.duplicate(true), "hired": hired, "since": since, "hours": hours, "end_day": end_day, "was": was.duplicate(),
			"paper": paper.duplicate(true), "tells": tells.duplicate(true), "stuck": stuck, "earned": earned, "months": months, "brought": brought, "things": things.duplicate(), "warned": warned}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not (str(usable["hired"]) == "" or PEOPLE.has(str(usable["hired"]))) or ((usable["letters"] as Dictionary).keys() + (usable["met"] as Dictionary).keys() + (usable["before"] as Dictionary).keys()).any(func(who: Variant) -> bool: return not PEOPLE.has(str(who))):
		return false
	if ((usable["met"] as Dictionary).values() + (usable["before"] as Dictionary).values()).any(func(asked: Variant) -> bool: return not asked is Array) or (usable["letters"] as Dictionary).values().any(func(on: Variant) -> bool: return not on is int):
		return false
	var sheet: Dictionary = usable["paper"]
	if not sheet.is_empty() and not (sheet.get("lines", null) is Array and sheet.get("way", null) is String and sheet.get("value", null) is String):
		return false
	if (usable["tells"] as Array).any(func(one: Variant) -> bool: return not one is Dictionary or not (one as Dictionary).get("id", null) is String or not (one as Dictionary).get("values", null) is Dictionary):
		return false
	for key: String in usable:
		set(key, usable[key])
	return true


# ---------------------------------------------------------------------------

func works_here() -> bool:
	return hired != ""


## What can be answered when they ring: ids, or [].
func answers() -> Array:
	match stuck:
		PAGE:
			return ["page", "come_home", "let_ring"]
		WHAT, REFUSED, STILL:
			return ["what", "come_home", "let_ring"]
		TEACHER:
			return ["vouch", "come_home", "let_ring"]
		LESSON:
			return ["lesson", "come_home", "let_ring"]
	return []


## The note can go up whenever nobody works here, from the day the school has asked for somebody in the daytime.
static func can_hang(sim: NetworkSim) -> bool:
	if sim.firm.spring.is_on():
		return SpringJob.can_hang(sim.firm)
	return is_open() and not sim.firm.staff.works_here() and not sim.firm.staff.looking and not sim.firm.school.stage in [SchoolJob.NONE, SchoolJob.MAIL]


## A save from when a note could hang in the window. Nobody is looked for now, so somebody still has to go to the school.
static func put_away(firm: Firm) -> void:
	if may_hire(firm) or not (firm.staff.looking or firm.staff.works_here()):
		return
	firm.staff.reset()
	var school: SchoolJob = firm.school
	if school.stage in [SchoolJob.NOTE, SchoolJob.READY, SchoolJob.RINGS] or (school.stage == SchoolJob.PLANNED and not school.self_goes):
		if school.stage == SchoolJob.RINGS:
			firm.clock = firm.evening()
		school.come_to(SchoolJob.DAYTIME, firm.day)
	if school.contract == "month":
		school.contract = "each"


## The note goes up. Everybody who wrote before can write again, and is asked something else then.
func hang(today: int) -> void:
	for who: String in letters:
		var asked: Array = before.get_or_add(who, [])
		asked.append_array(met.get(who, []))
	letters = {}
	met = {}
	note_day = today
	looking = true


## Who answers the note this time.
func applicants() -> Array:
	var out: Array = []
	out.append_array(FIRST)  # Array(FIRST) is one and the same array every time, because FIRST is a constant
	if out.all(func(who: String) -> bool: return before.has(who)):
		out.append("marita")
	return out


func all_written() -> bool:
	return looking and applicants().all(func(who: String) -> bool: return letters.has(who))


## What somebody costs and whether the work there is now covers it, and what it is to go there oneself. Said before the note goes up and before the choice.
static func costs(sim: NetworkSim) -> Dictionary:
	var words: Dictionary = file()["note"]
	var pay: int = month_of(int(value("hours")))
	var covered: int = covered_from("month")
	var first: int = int((value("sold") as Array)[0]) * int(value("hour_sold"))
	var parts: PackedStringArray = [str(words["cost"]).format({"pay": SchoolWork.kr(pay), "month": SchoolWork.kr(int(value("school_month"))), "each": SchoolWork.kr(int(value("school_each"))), "first": SchoolWork.kr(first),
			"nth": str((words["nth"] as Array)[covered])})]
	if covered_from("each") < 0:
		parts.append(str(words["each"]))
	if not sim.firm._months.is_empty():
		var left: int = int(sim.firm._months[-1]["in"]) - int(sim.firm._months[-1]["out"])
		parts.append(str(words["left" if left >= 0 else "less"]).format({"left": SchoolWork.kr(absi(left))}))
	return {"somebody": " ".join(parts), "nobody": str((file()["nobody"] as Dictionary)["cost"]).format({"each": SchoolWork.kr(int(value("school_each")))})}


## The first month, from 0, that brings in at least what somebody costs in it, or -1: never.
static func covered_from(contract: String) -> int:
	var steps: Array = value("sold")
	for month: int in steps.size():
		if int(value("school_" + contract)) + int(steps[month]) * int(value("hour_sold")) >= month_of(int(value("hours"))):
			return month
	return -1


@warning_ignore("integer_division")
static func month_of(a_week: int) -> int:
	return a_week * int(value("rate")) * 21 / 5


## How many lines there is room for on the paper.
func room() -> int:
	return int(value("lines_binder" if things.has("binder") else "lines"))


## What the player can write on it: only what is on their own sketch, so only what they have seen or been told.
static func can_write(sim: NetworkSim) -> Array:
	var school: SchoolJob = sim.firm.school
	return Array(LINES).filter(func(line: String) -> bool:
		match line:
			"copier":
				return school.has_said("agneta", "copier")
		return true)


## The pay for one working day, and for a whole month, in kronor.
@warning_ignore("integer_division")
func pay_a_day() -> int:
	return hours * int(value("rate")) / 5


func pay_each_month() -> int:
	return month_of(hours)


func set_hours(wanted: int) -> void:
	hours = wanted
	warned = false


## The hours of theirs that others buy in a month: more each month, because people talk.
func sold(firm: Firm = null) -> int:
	if firm != null and OwnPay.can_choose(firm):
		return SpringMoney.hours_sold(firm)
	var steps: Array = value("sold")
	var most: int = int(steps[mini(months, steps.size() - 1)])
	# With five hours a week nearly all of them go to the school.
	@warning_ignore("integer_division")
	return most if hours >= int(value("hours")) else most / int(value("sold_part"))


## A new day. Counts the working days, and sees somebody off whose last day it was.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var staff: Staff = sim.firm.staff
	var out: Array[Dictionary] = []
	var today: int = sim.firm.day
	if staff.looking and not sim.firm.spring.is_on():
		for who: String in staff.applicants():
			if not staff.letters.has(who) and today >= letter_day(staff, who):
				staff.letters[who] = today
				out.append({"type": "letter", "day": today, "who": who, "needs_player": true})
	if not staff.works_here():
		return out
	if staff.end_day >= 0 and today > staff.end_day:
		out.append({"type": "staff_left", "day": today, "who": staff.hired, "needs_player": true})
		staff.was.append(staff.hired)
		sim.remove_person(staff.hired)
		staff.hired = ""
		if sim.firm.school.stage in [SchoolJob.READY, SchoolJob.RINGS] or (sim.firm.school.stage == SchoolJob.PLANNED and not sim.firm.school.self_goes):
			sim.firm.school.come_to(SchoolJob.DAYTIME, today)
		if sim.firm.school.contract == "month":
			sim.firm.school.contract = "each"
		return out
	if GameDate.is_working_day(today) and today >= staff.since:
		staff.earned += staff.pay_a_day()
	# Some days before the 25th it can still be changed.
	var bill: int = OutWork._bill_day_from(sim.firm, today)
	if bill - today == int(value("warns_before")):
		var pay: int = staff.earned
		for day: int in range(today + 1, bill):
			pay += staff.pay_a_day() if GameDate.is_working_day(day) else 0
		var have: int = maxi(0, staff.money_on(sim.firm, bill))
		if have < pay:
			staff.warned = true
			out.append({"type": "pay_is_short", "day": today, "who": staff.hired, "pay": pay, "have": have, "needs_player": true})
	return out


## What there will be in the account that day when everybody else has paid and been paid, if it goes as last month. Zeb's calls are not the same
## every month, so of him only what is known now is in it.
func money_on(firm: Firm, bill: int) -> int:
	var last: int = int(firm._months[-1]["in"]) - int(firm._months[-1]["out"]) - brought - Zeb.part_of(firm._months[-1]) if not firm._months.is_empty() else 0
	return firm.money + last + Zeb.known_now(firm.zeb) + school_fee(firm, bill) + SpringMoney.coming(firm, bill) + sold(firm) * int(value("hour_sold")) - (int(value("mobile_month")) if things.has("mobile") else 0)


static func school_fee(firm: Firm, day: int) -> int:
	return int(value("school_" + firm.school.contract)) if firm.school.contract in ["each", "month"] and firm.school.stage == SchoolJob.OVER and firm.school.day < day else 0


static func letter_day(staff: Staff, who: String) -> int:
	return GameDate.add_working_days(staff.note_day, int(info(who)["writes_after"]))


## The 25th: the pay goes out, and what their hours brought comes in.
static func money(firm: Firm) -> Array[Dictionary]:
	var staff: Staff = firm.staff
	var out: Array[Dictionary] = []
	if int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return out
	var book: Dictionary = file()["book"]
	var month: String = str(GameDate.of(firm.day)["month_name"])
	var fee: int = school_fee(firm, firm.day)
	staff.brought = fee
	if fee > 0:
		var what: String = str(book["school"]).format({"month": month})
		firm._write(fee, what, Firm.IN, str(book["work"]) if firm.school.contract == "each" else "")
		out.append({"type": "school_paid", "day": firm.day, "amount": fee, "for": what})
	if staff.earned == 0:
		return out
	var who: String = staff.hired if staff.hired != "" else str(staff.was[-1])
	var hours_sold: int = maxi(0, staff.sold(firm) - March.hours_less(firm)) if staff.hired != "" else 0
	if hours_sold > 0:
		var sum: int = hours_sold * int(value("hour_sold"))
		staff.brought += sum
		firm._write(sum, str(book["sold"]).format({"month": month, "hours": hours_sold, "who": info(who)["called"]}), Firm.IN, str(book["work"]))
		out.append({"type": "hours_paid", "day": firm.day, "amount": sum, "who": staff.hired})
	var pay: int = staff.earned
	staff.brought -= pay + (int(value("mobile_month")) if staff.things.has("mobile") else 0)
	out.append({"type": "salary", "day": firm.day, "amount": pay, "who": who, "first": staff.months == 0, "lent": firm._pay(pay, str(book["salary"]).format({"month": month, "who": info(who)["called"]}), Firm.OUT), "needs_player": staff.months == 0})
	if staff.things.has("mobile"):
		firm._pay(int(value("mobile_month")), str(book["mobile_month"]).format({"month": month}), Firm.OUT)
	staff.earned = 0
	staff.months += 1
	staff.warned = false
	return out


## For the state.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var staff: Staff = sim.firm.staff
	var out: Dictionary = staff.to_save()
	out.merge({"room": staff.room(), "can_write": can_write(sim), "pay_each_month": staff.pay_each_month(), "sold": staff.sold(sim.firm), "answers": staff.answers(), "can_hang": can_hang(sim), "costs": SpringJob.note_costs(sim) if sim.firm.spring.is_on() else costs(sim), "all_written": staff.all_written(), "questions": {}, "people": {}, "short_each": sim.firm.school.contract == "each"})
	for who: String in staff.letters:
		var again: String = "again" if staff.before.has(who) and not sim.firm.spring.is_on() else ""
		var its: Dictionary = talk(sim.firm, who)
		out["people"][who] = {"name": info(who)["name"], "called": info(who)["called"], "letter": its["again" if again != "" else "letter"], "how": its["again_how" if again != "" else "how"]}
	for who: String in staff.met:
		out["questions"][who] = SchoolWork.questions(sim, who)
	return out
