class_name March
extends RefCounted
## Two Mondays in March 2009 that belong together. On the first Zeb is here in the daytime, with a form, and does with the paper what it says until he comes to a
## line he doesn't believe. The post that day has a letter in it about an address that changes a week later. On the second it has changed, everywhere at once.
##
## This class holds the state, a dictionary in SpringJob.march, and says when the days come and what they bring. How the change goes out is in MarchRoll, what is
## said on the phone in MarchTalk, and all that is asked of the paper and the homes in MarchPaper. The figures are in data/march.json, the words in
## data/march_words.json, and the address with its day in data/standard.json. Nothing is left to chance: what stops follows from the rules in each router.
## internal/MARCH_BUILD.md is the contract.

const PATH := "res://data/march.json"
const WORDS := "res://data/march_words.json"
const LETTER := "march"        ## for ReadLetterCommand

const PRACTICE := "practice"   ## the first Monday
const BETWEEN := "between"
const CHANGE := "change"       ## the second one, and every day after it until it is quiet
const OVER := "over"
const STAGES: PackedStringArray = ["practice", "between", "change", "over"]

const PLAYER := "player"
const HIS := "his"
const KEEP := "keep"
const OWN := "own"
const NOBODY := "none"         ## nobody picked up
const ALL_SIGNED := 2          ## in "signed": 1 is the first week, 2 all three
const ANSWERS: PackedStringArray = ["", "his", "keep", "own", "none"]


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words(part: String) -> Variant:
	return OutWork.read_file(WORDS)[part]


static func minutes(key: String) -> int:
	return GameDate.minutes_of(str(value(key)))


## "sites" are the homes that were set up. "finder" is who goes with the paper: Zeb, or whoever is employed when he is at school. "zeb" is what came of it: where,
## with whom, the line, what has been said on the phone, and the answer. "numbers" are what the paper says of the alarm centre when it has been changed, and "put"
## every number that has been typed for it. "off_since" is since when it beeps in a home, in minutes, and "jobs" are those who are on their way. "notes" is what stands
## on the paper beside each version: who changed it, and why.
static func blank() -> Dictionary:
	return {"stage": PRACTICE, "day": -1, "change_day": -1, "sites": [], "finder": "", "form": "", "signed": 0, "zeb": {"place": "", "with": "", "line": "", "kind": "", "said": [], "answer": "", "right": false, "well": false},
			"letter_read": false, "numbers": [], "put": [], "changed": {}, "off_since": {}, "was_off": false, "heard": [], "jobs": [], "way": "", "first": "", "notes": [], "nights": 0, "beeps": 0}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.march


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


static func stage(firm: Firm) -> String:
	return str(of(firm)["stage"]) if is_on(firm) else ""


## The three weeks he is here instead of at school.
static func is_practice(day: int) -> bool:
	var weeks: Array = value("practice")
	return SpringJob.is_open() and Zeb.is_open() and day >= Zeb.day_named(str(weeks[0])) and day <= Zeb.day_named(str(weeks[1]))


## He is here in the daytime, and has a form to be signed.
static func has_zeb(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["finder"]) == Zeb.WHO and is_practice(firm.day) and GameDate.is_working_day(firm.day)


static func can_send(firm: Firm) -> bool:
	var its: Dictionary = of(firm)
	return str(its["stage"]) == PRACTICE and str(its["finder"]) != "" and (its["sites"] as Array).size() >= 2 and MarchPaper.has_paper(firm) and str(its["zeb"]["place"]) == ""


# ---------------------------------------------------------------------------
# The dates

static func _first_day() -> int:
	var at: Dictionary = value("date")
	return GameDate.day_of(int(at["year"]), int(at["month"]), int(at["day"]))


static func _finder(firm: Firm, day: int) -> String:
	if is_practice(day) and firm.zeb.stage == Zeb.WORKS:
		return Zeb.WHO
	return firm.staff.hired


static func _is_ready(firm: Firm) -> bool:
	return SpringJob.is_open() and firm.spring.stage == SpringJob.OVER and not is_on(firm) and not HomeDay.is_awaited(firm) and not ShopDay.is_awaited(firm) and not MarchPaper.is_busy(firm)


## Somebody else sits at our table that evening, with his post, or it is the weekend the player has the phone. The second Monday has to be free of that too.
static func _is_taken(firm: Firm, day: int) -> bool:
	if PhoneWeek.holds(firm, day) or PhoneWeek.holds(firm, GameDate.working_day_from(day + int(Standard.file()["moves"][MarchPaper.ALARM]["after_days"]))):
		return true
	if Bill.is_open(firm) and int(Bill.of(firm)["day"]) == day:
		return true  # Jocke has just found it on the month's page
	return Bill.is_on(firm) and str(Bill.of(firm)["stage"]) in [Bill.COMES, Bill.HERE, Bill.DOOR] and maxi(int(Bill.of(firm)["comes"]), firm.day) == day


## Whether this day is one of the two, or it still beeps somewhere: for whoever looks for an evening of their own.
static func takes(firm: Firm, day: int) -> bool:
	if not is_on(firm):
		return next(firm, day) == day
	return int(of(firm)["day"]) == day or int(of(firm)["change_day"]) == day or not (of(firm)["off_since"] as Dictionary).is_empty()


## The first Monday, or the first working day after it that is free, from this day on. -1 when there is nobody to do any of it.
static func next(firm: Firm, from: int) -> int:
	if not _is_ready(firm):
		return -1
	var at: int = GameDate.working_day_from(maxi(from, _first_day()))
	while _is_taken(firm, at):
		at = GameDate.working_day_from(at + 1)
	return at if _finder(firm, at) == Zeb.WHO or _finder(firm, at) != "" and MarchPaper.has_paper(firm) else -1


static func waiting(firm: Firm) -> Array[Dictionary]:
	var texts: Dictionary = words("calendar")
	var tomorrow: int = GameDate.working_day_from(firm.day + 1)
	if not is_on(firm):
		var at: int = next(firm, firm.day + 1)
		return [{"day": at, "text": str(texts["first"]), "unforeseen": true}] as Array[Dictionary] if at >= 0 else [] as Array[Dictionary]
	var its: Dictionary = of(firm)
	if str(its["stage"]) == OVER:
		return []
	if not (its["off_since"] as Dictionary).is_empty():
		return [{"day": firm.day + 1, "text": str(texts["beeps"]), "told": true}]
	if int(its["change_day"]) <= firm.day:
		return []
	var knows: bool = is_told(firm)
	return [{"day": maxi(tomorrow, int(its["change_day"])), "text": str(texts["change" if knows else "first"]), "mark": str(texts["mark"]) if knows else "", ("told" if knows else "unforeseen"): true}]


## The day of the new address is known: the letter has been read, or the first Monday's own things are done, and then Jocke speaks of it and the card names it.
static func is_told(firm: Firm) -> bool:
	var its: Dictionary = of(firm)
	if not has_letter(firm) or str(its["stage"]) != PRACTICE:
		return has_letter(firm)
	return bool(its["letter_read"]) or not is_to_sign(firm) and not can_send(firm) and not is_asked(firm)


## The homes that don't let in the new address yet, while there is still time. Those are named on the card with the date: see GuideMarch.BEFORE.
static func not_ready(sim: NetworkSim) -> Array:
	var its: Dictionary = of(sim.firm)
	if not has_letter(sim.firm) or not str(its["stage"]) in [PRACTICE, BETWEEN] or sim.firm.day >= int(its["change_day"]):
		return []
	return (its["sites"] as Array).filter(func(site: String) -> bool: return not MarchPaper.is_ready(sim, site))


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	for one: Dictionary in waiting(firm):
		out.append(int(one["day"]))
	return out


# ---------------------------------------------------------------------------
# What a day brings

static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if not is_on(firm):
		_maybe_begin(sim, out)
		return
	_last_day(firm, out)
	var its: Dictionary = of(firm)
	if str(its["stage"]) == OVER:
		return
	if str(its["stage"]) == PRACTICE:
		_settle(sim)
		its["stage"] = BETWEEN
	MarchRoll.finish_jobs(sim)
	var event: String = _nights(sim)
	if str(its["stage"]) == CHANGE and event == "":
		its["stage"] = OVER
		return
	follow(sim)
	if str(its["stage"]) == BETWEEN:
		if int(its["change_day"]) < 0:
			its["stage"] = OVER
			return
		if firm.day >= int(its["change_day"]) and GameDate.is_working_day(firm.day):
			its["stage"] = CHANGE
			event = ""
			firm.clock = minutes("noon")
			look(sim)
			its["was_off"] = not (its["off_since"] as Dictionary).is_empty()
			event = "march_calls" if not bool(its["was_off"]) else "march_off" if (its["off_since"] as Dictionary).size() > 1 else "march_off_one"
	if event != "":
		var said: Dictionary = SpringDays._event(firm, event)
		out.append(said)


static func _maybe_begin(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if not _is_ready(firm) or firm.day < _first_day() or not GameDate.is_working_day(firm.day) or not AuctionDays._is_quiet(sim) or HomeDay.is_the_morning(firm) or _is_taken(firm, firm.day):
		return
	var finder: String = _finder(firm, firm.day)
	var sites: Array = MarchPaper.places(sim)
	var goes: bool = sites.size() >= 2 and MarchPaper.has_paper(firm)
	if finder != Zeb.WHO and sites.size() < 2:
		return
	firm.spring.march = blank()
	var its: Dictionary = of(firm)
	its["day"] = firm.day
	its["sites"] = sites
	its["finder"] = finder
	if sites.size() >= 2:
		its["change_day"] = GameDate.working_day_from(firm.day + int(Standard.file()["moves"][MarchPaper.ALARM]["after_days"]))
	if finder == Zeb.WHO or finder != "" and goes:
		firm.clock = minutes("starts")
		out.append(SpringDays._event(firm, "march_practice" if finder == Zeb.WHO else "march_ours"))


## Nobody told him anything. The paper goes to the third place all the same, and he looks up what doesn't hold.
static func _settle(sim: NetworkSim) -> void:
	var its: Dictionary = of(sim.firm)
	if str(its["form"]) == "" and str(its["finder"]) == Zeb.WHO:
		its["form"] = PLAYER
	if can_send(sim.firm):
		send(sim, "")
	if str(its["zeb"]["place"]) != "" and str(its["zeb"]["answer"]) == "":
		its["zeb"]["answer"] = NOBODY
		its["zeb"]["right"] = MarchPaper.is_right(sim, its["zeb"], MarchPaper.now(sim.firm, str(its["zeb"]["line"])))
		_does_it(sim)


## A home where it beeps has somebody by the panel at night. After a few of those the alarm centre sends their own fitter. Returns the event, or "".
static func _nights(sim: NetworkSim) -> String:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	var off: Array = (its["off_since"] as Dictionary).keys()
	if off.is_empty():
		return ""
	var book: Dictionary = words("book")
	its["nights"] += 1
	for site: String in off:
		firm._pay(int(value("watch")), str(book["watch"]).format({"place": Sites.called(sim, site)}), Firm.OUT)
	if int(its["nights"]) < int(value("nights_most")):
		its["heard"] = []
		return "march_again"
	follow(sim)
	for site: String in off:
		firm._pay(int(value("fitter")), str(book["fitter"]).format({"place": Sites.called(sim, site)}), Firm.OUT)
		MarchPaper.let_in(sim, site, [here_now(firm)] if not firm.day < int(its["change_day"]) else [MarchPaper.old_number(), MarchPaper.new_number()])
	look(sim)
	its["nights"] = 0
	return "march_fitter"


## The number the alarm centre comes from today.
static func here_now(firm: Firm) -> String:
	return MarchPaper.new_number() if is_on(firm) and int(of(firm)["change_day"]) >= 0 and firm.day >= int(of(firm)["change_day"]) else MarchPaper.old_number()


## The one outside has moved, or has not yet. Asked again whenever the internet is put together: see IspLines.add_more().
static func follow(sim: NetworkSim) -> void:
	if is_on(sim.firm):
		MarchPaper.move_to(sim, here_now(sim.firm))


## What the paper says the alarm centre has: the number that was there when it was written, or what the player has typed over it.
static func on_paper(firm: Firm) -> Array:
	if not is_on(firm):
		return []
	return (of(firm)["numbers"] as Array).duplicate() if not (of(firm)["numbers"] as Array).is_empty() else [MarchPaper.old_number()]


## Every number that has been the alarm centre's in somebody's eyes, so that what the paper put in a router is found there again.
static func known_numbers(firm: Firm) -> Array:
	return [] if not is_on(firm) else [MarchPaper.old_number(), MarchPaper.new_number()] + (of(firm)["put"] as Array)


# ---------------------------------------------------------------------------
# In which homes it beeps

## Looks at every home and keeps since when it beeps there. Returns those that have become quiet.
static func look(sim: NetworkSim) -> Array:
	var its: Dictionary = of(sim.firm)
	var out: Array = []
	if not str(its["stage"]) in [BETWEEN, CHANGE, PRACTICE]:
		return out
	for site: String in its["sites"]:
		if not MarchPaper.is_quiet(sim, site):
			if not (its["off_since"] as Dictionary).has(site):
				its["off_since"][site] = sim.firm.clock
				its["changed"].erase(site)
		else:
			if (its["off_since"] as Dictionary).has(site):
				@warning_ignore("integer_division")
				its["beeps"] = maxi(1, (sim.firm.clock - int(its["off_since"][site])) / int(value("beep_every"))) if sim.firm.clock > int(its["off_since"][site]) else 1
				its["off_since"].erase(site)
				out.append(site)
			if not (its["changed"] as Dictionary).has(site) and MarchPaper.lets_in(sim, site).has(MarchPaper.new_number()):
				its["changed"][site] = sim.firm.day
	return out


static func is_all_quiet(firm: Firm) -> bool:
	return (of(firm)["off_since"] as Dictionary).is_empty()


# ---------------------------------------------------------------------------
# The form, the paper that goes out, and the letter

static func refuse(sim: NetworkSim, code: String, with: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, with), field)


## Who can have their name on it.
static func can_sign(firm: Firm) -> Array:
	return [PLAYER] + ([firm.staff.hired] if firm.staff.works_here() else [])


## The Friday the three weeks are over.
static func is_last_day(firm: Firm) -> bool:
	return has_zeb(firm) and firm.day == Zeb.day_named(str((value("practice") as Array)[1]))


## The first Monday it is whose name it is, and on the second it is only signed. On the last Friday what is left is signed.
static func is_to_sign(firm: Firm) -> bool:
	if not has_zeb(firm):
		return false
	var its: Dictionary = of(firm)
	if is_last_day(firm):
		return int(its["signed"]) < ALL_SIGNED
	return str(its["stage"]) == PRACTICE and str(its["form"]) == "" or str(its["stage"]) == CHANGE and int(its["signed"]) == 0


static func check_sign(sim: NetworkSim, who: String) -> Dictionary:
	if not Sites.is_ours(sim, sim.place):
		return refuse(sim, "AT_OUR_DESK")
	if not is_on(sim.firm) or not is_to_sign(sim.firm):
		return refuse(sim, "MARCH_NO_FORM")
	return NetCommand.accept() if can_sign(sim.firm).has(who) else refuse(sim, "MARCH_WHO", {}, "who")


static func sign(sim: NetworkSim, who: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	if str(its["stage"]) == PRACTICE:
		its["form"] = who
	else:
		its["signed"] = ALL_SIGNED if is_last_day(sim.firm) else 1
	return {}


static func check_send(sim: NetworkSim, with: String) -> Dictionary:
	if not Sites.is_ours(sim, sim.place):
		return refuse(sim, "AT_OUR_DESK")
	if not is_on(sim.firm) or not can_send(sim.firm) or MarchPaper.is_busy(sim.firm):
		return refuse(sim, "MARCH_NOT_NOW")
	return NetCommand.accept() if can_come_along(sim.firm).has(with) else refuse(sim, "MARCH_WHO", {}, "with")


## "" is for going alone.
static func can_come_along(firm: Firm) -> Array:
	return [""] + ([firm.staff.hired] if str(of(firm)["finder"]) == Zeb.WHO and firm.staff.works_here() else [])


## He goes with the paper, and stops at the first line he does not believe.
static func send(sim: NetworkSim, with: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var place: String = MarchPaper.third(sim)
	var asked: Dictionary = MarchPaper.question(sim, place, sim.firm.standard.papers[-1])
	(its["zeb"] as Dictionary).merge({"place": place, "with": with, "line": asked["line"], "kind": asked["kind"]}, true)
	sim.firm.clock = maxi(sim.firm.clock, GameDate.minutes_of(str(value("asks_at")["with" if with != "" else "alone"])))
	return {"place": place, "text": str(words("zeb" if str(its["finder"]) == Zeb.WHO else "ours")["goes"]["alone" if with == "" else "with"])}


static func is_asked(firm: Firm) -> bool:
	return stage(firm) == PRACTICE and str(of(firm)["zeb"]["place"]) != "" and str(of(firm)["zeb"]["answer"]) == ""


## Who waits for which line, and where: for the page with the whole paper.
static func asked_about(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	return {"called": "Zeb" if str(its["finder"]) == Zeb.WHO else str(Staff.info(str(its["finder"]))["called"]), "place": Sites.called(sim, str(its["zeb"]["place"])), "n": Standard.LINES.find(str(its["zeb"]["line"])) + 1}


static func check_judge(sim: NetworkSim, line: String, how: String, said: String) -> Dictionary:
	if not is_on(sim.firm) or not is_asked(sim.firm):
		return refuse(sim, "MARCH_NOT_NOW")
	if line != str(of(sim.firm)["zeb"]["line"]) or not Standard.LINES.has(line):
		return refuse(sim, "UNKNOWN_LINE", {}, "line")
	if not how in [HIS, KEEP] and not Standard.CHOICES.has(how):
		return refuse(sim, "PAPER_LINES", {}, "how")
	return check_why_text(sim, said) if said != "" else NetCommand.accept()


static func check_why_text(sim: NetworkSim, text: String) -> Dictionary:
	var most: int = int(value("why_most"))
	return NetCommand.accept() if text.strip_edges() != "" and text.length() <= most and not text.contains("\n") else refuse(sim, "MARCH_WHY", {"count": most}, "text")


## What the line says from now on, by whoever changed it. Then he does the rest, and the reply says how it went.
static func judge(sim: NetworkSim, line: String, how: String, said: String = "") -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	var zeb: Dictionary = its["zeb"]
	var before: String = MarchPaper.now(firm, line)
	var after: String = before
	var why: String = said
	if how == HIS:
		if str(zeb["kind"]) == MarchPaper.WHY:
			why = MarchTalk.reason(line) if said == "" else said
		else:
			after = str(MarchPaper.SUGGESTS[line])
			why = str(words("zeb" if str(its["finder"]) == Zeb.WHO else "ours")["wrote"][after]) if said == "" else said
	elif how != KEEP:
		after = how
	if after != before or why != "":
		note(firm, MarchPaper.change(firm, line, after), str(its["finder"]) if how == HIS else PLAYER, line, why)
	return _answered(sim, how, after)


## The player has written the whole paper again while he waited on the phone.
static func wrote(sim: NetworkSim) -> void:
	if not is_on(sim.firm) or not is_asked(sim.firm):
		return
	var line: String = str(of(sim.firm)["zeb"]["line"])
	note(sim.firm, sim.firm.standard.version(), PLAYER, line, "")
	_answered(sim, OWN, MarchPaper.now(sim.firm, line))


static func _answered(sim: NetworkSim, how: String, now: String) -> Dictionary:
	var zeb: Dictionary = of(sim.firm)["zeb"]
	zeb["answer"] = how if how in [HIS, KEEP] else OWN
	zeb["right"] = MarchPaper.is_right(sim, zeb, now)
	_does_it(sim)
	sim.firm.clock = maxi(sim.firm.clock, GameDate.minutes_of(str(value("ready_at")["with" if str(zeb["with"]) != "" else "alone"])))
	return {"text": MarchTalk.after(sim.firm), "right": zeb["right"], "well": zeb["well"]}


static func _does_it(sim: NetworkSim) -> void:
	var its: Dictionary = of(sim.firm)
	var place: String = its["zeb"]["place"]
	its["zeb"]["well"] = MarchPaper.do_it(sim, place)
	if not (its["sites"] as Array).has(place):
		(its["sites"] as Array).append(place)


static func note(firm: Firm, version: int, by: String, line: String, why: String) -> void:
	(of(firm)["notes"] as Array).append({"version": version, "day": firm.day, "by": by, "line": line, "why": why})


## The last change that nobody has said why of, or {}.
static func without_why(firm: Firm) -> Dictionary:
	var notes: Array = of(firm)["notes"] if is_on(firm) else []
	return notes[-1] if not notes.is_empty() and str(notes[-1]["why"]) == "" else {}


static func check_why(sim: NetworkSim, text: String) -> Dictionary:
	if without_why(sim.firm).is_empty():
		return refuse(sim, "MARCH_NO_LINE")
	return check_why_text(sim, text)


static func write_why(sim: NetworkSim, text: String) -> void:
	without_why(sim.firm)["why"] = text.strip_edges()


## The letter is there from the first Monday on, where there are homes that the alarm centre has to get in to.
static func has_letter(firm: Firm) -> bool:
	return is_on(firm) and int(of(firm)["change_day"]) >= 0


static func check_read(sim: NetworkSim) -> Dictionary:
	if not has_letter(sim.firm):
		return refuse(sim, "SPRING_NO_LETTER", {}, "which")
	return NetCommand.accept() if Sites.is_ours(sim, sim.place) and (sim.place == OutWork.OFFICE or bool(of(sim.firm)["letter_read"])) else refuse(sim, "SPRING_LETTER_AT_OFFICE")


static func read_letter(sim: NetworkSim) -> Dictionary:
	of(sim.firm)["letter_read"] = true
	return letter(sim.firm)


static func letter(firm: Firm) -> Dictionary:
	var out: Dictionary = (words("letter") as Dictionary).duplicate(true)
	var at: int = int(of(firm)["change_day"])
	var with: Dictionary = {"weekday": GameDate.of(at)["weekday"], "date": SpringJob._date(at), "new": MarchPaper.new_number(), "old": MarchPaper.old_number()}
	out["lines"] = (out["lines"] as Array).map(func(line: String) -> String: return line.format(with))
	return out


# ---------------------------------------------------------------------------
# What it costs

## The hours of whoever is employed that nobody can buy in the month that is added up today: they have looked after Zeb.
static func hours_less(firm: Firm) -> int:
	if not is_on(firm) or not firm.staff.works_here() or int(of(firm)["day"]) < CareWork._last_bill_day(firm) or int(of(firm)["day"]) >= firm.day:
		return 0
	var less: Dictionary = value("hours_less")
	return (int(less["form"]) if str(of(firm)["form"]) == firm.staff.hired else 0) + (int(less["with"]) if str(of(firm)["zeb"]["with"]) == firm.staff.hired else 0)


# ---------------------------------------------------------------------------
# In the state and in a save

## What the game shows of it. "form" with "can_sign" and what each choice means, "send" who can go along, "homes" how it is in each, "ways" what each way of
## sending the change out takes, and "changes" what stands beside the paper on the wall.
## What Jocke says at the office when the first Monday is done and there is no paper to go with: where Zeb goes.
static func meanwhile(sim: NetworkSim) -> String:
	var its: Dictionary = of(sim.firm)
	if sim.firm.day != int(its["day"]) or str(its["stage"]) != PRACTICE:
		return ""
	var texts: Dictionary = words("meanwhile")
	if int(its["change_day"]) >= 0 or str(its["finder"]) != Zeb.WHO:
		return ""
	return str(texts["zeb_shop" if sim.firm.spring.first == "shop" else "zeb_here"])


## The last of the three weeks is told on the day, and brings nobody in.
static func _last_day(firm: Firm, out: Array[Dictionary]) -> void:
	if str(of(firm)["finder"]) == Zeb.WHO and firm.day == Zeb.day_named(str((value("practice") as Array)[1])):
		out.append({"type": "march_last_shop" if firm.spring.first == "shop" and int(of(firm)["change_day"]) < 0 else "march_last", "day": firm.day})


static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = of(firm)
	var out: Dictionary = its.duplicate(true)
	out["has_zeb"] = has_zeb(firm)
	out["to_sign"] = is_to_sign(firm)
	out["can_sign"] = can_sign(firm) if bool(out["to_sign"]) and str(its["stage"]) == PRACTICE else []
	out["along"] = can_come_along(firm) if can_send(firm) else []
	var place: String = str(its["zeb"]["place"]) if str(its["zeb"]["place"]) != "" else MarchPaper.third(sim) if can_send(firm) else ""
	out["goes_to"] = Sites.called(sim, place) if place != "" else ""
	out["been"] = place != "" and MarchPaper.has_been(sim, place)
	out["asked"] = is_asked(firm)
	out["rings"] = MarchTalk.rings(firm)
	out["letter"] = letter(firm) if has_letter(firm) and bool(its["letter_read"]) else {}
	out["has_letter"] = has_letter(firm)
	out["not_ready"] = not_ready(sim).map(func(site: String) -> String: return Sites.called(sim, site))
	out["change_date"] = SpringJob._date(int(its["change_day"]))
	out["paper"] = on_paper(firm)
	out["needs_why"] = not without_why(firm).is_empty()
	out["changes"] = MarchTalk.changes(firm)
	out["meanwhile"] = meanwhile(sim)
	out["last_day"] = is_last_day(firm)
	out["friday"] = MarchTalk.friday(sim)
	out["last_weeks"] = MarchTalk.last_weeks(firm)
	out.merge(MarchRoll.snapshot(sim))
	return out


## Whether this could have come to be.
static func is_sound(raw: Variant, spring_stage: String) -> bool:
	if not Care._same_shape(raw, blank()) or spring_stage != SpringJob.OVER:
		return false
	var its: Dictionary = raw
	if not STAGES.has(str(its["stage"])) or int(its["day"]) < _first_day() or int(its["change_day"]) != -1 and int(its["change_day"]) <= int(its["day"]) or int(its["nights"]) < 0 or not int(its["signed"]) in [0, 1, ALL_SIGNED] or int(its["beeps"]) < 0:
		return false
	if not str(its["form"]) in ["", PLAYER] and not Staff.PEOPLE.has(str(its["form"])) or not str(its["finder"]) in ["", Zeb.WHO] and not Staff.PEOPLE.has(str(its["finder"])):
		return false
	for part: String in ["sites", "heard"]:
		if not (its[part] as Array).all(func(site: Variant) -> bool: return site is String and Standard.is_place(str(site))):
			return false
	for part: String in ["changed", "off_since"]:
		if not (its[part] as Dictionary).keys().all(func(site: Variant) -> bool: return site is String and (its["sites"] as Array).has(site) and its[part][site] is int):
			return false
	for part: String in ["numbers", "put"]:
		if not (its[part] as Array).all(func(number: Variant) -> bool: return number is String and Ip.parse(str(number)) >= 0):
			return false
	var zeb: Dictionary = its["zeb"]
	if not Care._same_shape(zeb, blank()["zeb"]) or not ANSWERS.has(str(zeb["answer"])) or str(zeb["place"]) != "" and not (Standard.is_place(str(zeb["place"])) and Standard.LINES.has(str(zeb["line"]))):
		return false
	if not str(zeb["with"]) in [""] and not Staff.PEOPLE.has(str(zeb["with"])) or not (zeb["said"] as Array).all(func(line: Variant) -> bool: return line is String):
		return false
	if not (its["jobs"] as Array).all(func(job: Variant) -> bool: return MarchRoll.is_a_job(job, its)) or not str(its["way"]) in [""] + Array(MarchRoll.WAYS) or str(its["first"]) != "" and not (its["sites"] as Array).has(its["first"]):
		return false
	return (its["notes"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"version": 0, "day": 0, "by": "", "line": "", "why": ""}) and Standard.LINES.has(str(one["line"])))


## The homes it is about are there, and the one outside is where they are from this day on.
static func fits(sim: NetworkSim) -> bool:
	if not is_on(sim.firm):
		return true
	var its: Dictionary = of(sim.firm)
	if int(its["day"]) > sim.firm.day or not (its["sites"] as Array).is_empty() and not sim.firm.standard.is_on():
		return false
	if (its["notes"] as Array).any(func(one: Dictionary) -> bool: return int(one["version"]) > sim.firm.standard.version()):
		return false
	follow(sim)
	return true
