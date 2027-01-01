class_name SpringJob
extends RefCounted
## January 2009 and on: two letters in one week, three chairs in the office, and a price in an envelope. Both customers want somebody in the daytime,
## and one of the two gets us first. Every evening of it can end in a no, and it goes on from there.
##
## This class holds the state and what comes of the letters, the note and the chairs. When each evening comes is in SpringDays, what is found in the
## home and what goes in the envelope in SpringPrice, what is said there in SpringTalk, and what comes next in GuideSpring. The values are in
## data/spring.json and data/envelope.json, the words in data/spring_words.json and data/spring_talk.json. Nothing is left to chance.
## docs/CHAPTER_2D_BUILD.md, sections 2, 3 and 7, is the contract.

const PATH := "res://data/spring.json"
const WORDS := "res://data/spring_words.json"
## The home we look at, as a place on the map. It is there on that morning only.
const SITE := "home"

const NONE := "none"
const LETTERS := "letters"    ## two letters on the desk, and the note
const NOTE := "note"          ## the note hangs, and an evening is named on it
const CHAIRS := "chairs"      ## those who read it are here
const BEFORE := "before"      ## the next thing has a date
const MORNING := "morning"    ## the day we are expected at the home, before we have gone
const LOOKING := "looking"
const PAD := "pad"            ## home again, and nothing is shut yet
const SENT := "sent"          ## the envelope is with her, or she has given up on us
const ANSWER := "answer"      ## she calls
const SHOP := "shop"          ## Barometerboden gets its answer
const OVER := "over"
const STAGES: PackedStringArray = ["none", "letters", "note", "chairs", "before", "morning", "looking", "pad", "sent", "answer", "shop", "over"]

const LATER_ON: PackedStringArray = ["pay", "other", "third"]
const HOMES := "homes"
const BOTH: PackedStringArray = ["homes", "shop"]
const WAIT := "wait"
const NO := "no"
const FIRST := "first"
const APRIL := "april"
## What each of the two can have been told.
const ANSWERS: Dictionary = {"homes": ["", "wait", "no"], "shop": ["", "wait", "no", "first", "april"]}

const UP := "up"
const NOBODY := "nobody"
const NO_NOTE := "none"
const HAS := "has"            ## somebody works here already
const NOTES: PackedStringArray = ["", "up", "none", "has"]
const AGNETA := "agneta"
## The names of what is said when somebody picks up: in the evening of the letters, and when they call for an answer.
const HELLO := "hello"
const EVENING := "evening"

## For a test: 1 lets it come and 0 does not, whatever the data says. -1 asks the data.
static var forced: int = -1

var stage: String = NONE
## The day this stage came.
var day: int = -1
## The evening the two letters lay there.
var letters_day: int = -1
var letters: Dictionary = _blank_letters()
var note: String = ""
var zeb_told: bool = false
## 1 is the three who read the note first, and 2 is the one who writes after them.
var turn: int = 0
var chairs_day: int = -1
var visit_day: int = -1
var open_day: int = -1
## Who was chosen: one of Staff.PEOPLE, "nobody", or "" until then.
var hired: String = ""
var envelope: Dictionary = SpringPrice.blank()
## Who gets us first: "homes", "shop", or "" when neither does.
var first: String = ""
## How many evenings somebody has called without an answer.
var tries: int = 0
var mails: Array = []
## Later evenings: the customer who stops paying, and the week with the phone.
var bill: Dictionary = {}
var phone: Dictionary = {}
## The first of the three homes, on the day it is done: see HomeDay.blank(). Empty until that morning, and then not in a save either.
var day_one: Dictionary = {}
## The second place to work in our office: see SecondDesk. Empty until the evening of the letters, and then not in a save either.
var desk: Dictionary = {}
## The Wednesday at Barometerboden: see ShopDay.blank(). Empty until that morning, and then not in a save either.
var shop_day: Dictionary = {}
## Two Mondays in March: see March.blank(). Empty until the first of them, and then not in a save either.
var march: Dictionary = {}
## The own pay and the months that count, the one who writes again, and what comes after that: see OwnPay, OtherOne and ThirdMonth. Empty until then, like the first home.
var pay: Dictionary = {}
var other: Dictionary = {}
var third: Dictionary = {}


static func _blank_letters() -> Dictionary:
	return {"homes": {"read": false, "said": [], "answer": ""}, "shop": {"read": false, "said": [], "answer": ""}}


## Whether it comes at all: "open_d" in data/site_work.json.
static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_d", false))


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words(part: String) -> Dictionary:
	return OutWork.read_file(WORDS)[part]


## True from the evening the two letters came.
func is_on() -> bool:
	return stage != NONE


func is_there() -> bool:
	return stage == LOOKING


func has_come_to(wanted: String) -> bool:
	return STAGES.find(stage) >= STAGES.find(wanted)


func come_to(wanted: String, today: int) -> void:
	stage = wanted
	day = today
	tries = 0


## Who comes along to the home, and holds the other end of the tape: one of ours, or "".
static func goes_along(firm: Firm) -> String:
	return firm.staff.hired


# ---------------------------------------------------------------------------
# The two letters, and the phone

static func refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


static func check_read(sim: NetworkSim, which: String) -> Dictionary:
	if OtherOne.has_letter(sim.firm, which):
		return OtherOne.check_read(sim)
	if which == March.LETTER:
		return March.check_read(sim)
	if not sim.firm.spring.is_on() or not BOTH.has(which):
		return refuse(sim, "SPRING_NO_LETTER", {}, "which")
	return NetCommand.accept() if Sites.is_ours(sim, sim.place) and (sim.place == OutWork.OFFICE or bool(sim.firm.spring.letters[which]["read"])) else refuse(sim, "SPRING_LETTER_AT_OFFICE")


static func read_letter(sim: NetworkSim, which: String) -> Dictionary:
	if OtherOne.has_letter(sim.firm, which):
		return OtherOne.read_letter(sim)
	if which == March.LETTER:
		return March.read_letter(sim)
	sim.firm.spring.letters[which]["read"] = true
	return letter(sim, which)


## A letter as it lies there: {"from", "how", "lines"}.
static func letter(sim: NetworkSim, which: String) -> Dictionary:
	var out: Dictionary = (words("letters")[which] as Dictionary).duplicate(true)
	out["lines"] = (out["lines"] as Array).map(func(line: String) -> String: return line.format(said_values(sim.firm)))
	return out


## Who can be called, or calls, this evening, and what there is to say: {who: [lines]}. "" is to pick the phone up.
static func calls(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	var out: Dictionary = {}
	match its.stage:
		LETTERS:
			for who: String in BOTH:
				if bool(its.letters[who]["read"]) and str(its.letters[who]["answer"]) == "":
					out[who] = its._letter_lines(who)
			if can_tell_zeb(sim.firm):
				out[Zeb.WHO] = ["tell"]
		NOTE:
			if can_tell_zeb(sim.firm):
				out[Zeb.WHO] = ["tell"]
		ANSWER:
			out[HOMES] = [""]
		SHOP:
			out["shop"] = [""] if not (its.letters["shop"]["said"] as Array).has(EVENING) else shop_answers(sim.firm)
	if can_ask_agneta(sim.firm):
		out[AGNETA] = ["month"]
	out.merge(OtherOne.calls(sim.firm))
	out.merge(ThirdMonth.calls(sim.firm))
	out.merge(MarchTalk.calls(sim.firm))
	return out


## Picked up first, then the questions that are left, then yes or no.
func _letter_lines(who: String) -> Array:
	var said: Array = letters[who]["said"]
	if not said.has(HELLO):
		return [""]
	return (value("asks")[who] as Array).filter(func(line: String) -> bool: return not said.has(line)) + [WAIT, NO]


## Whoever has won the homes has nobody left to give before April.
static func shop_answers(firm: Firm) -> Array:
	return ([] if SpringPrice.is_won(firm.spring) else [FIRST]) + [APRIL, NO]


## He hears of it before he sees a note in a window, if somebody tells him.
static func can_tell_zeb(firm: Firm) -> bool:
	return Zeb.is_open() and firm.zeb.stage == Zeb.WORKS and firm.spring.stage in [LETTERS, NOTE] and not firm.spring.zeb_told and firm.spring.note != HAS


## The school pays by the month for somebody who can come at ten.
static func can_ask_agneta(firm: Firm) -> bool:
	return firm.spring.has_come_to(BEFORE) and firm.staff.works_here() and firm.staff.end_day < 0 and firm.school.stage == SchoolJob.OVER and firm.school.contract == "each"


static func check_call(sim: NetworkSim, who: String, line: String) -> Dictionary:
	if not Sites.is_ours(sim, sim.place):
		return refuse(sim, "AT_OUR_DESK")
	var now: Dictionary = calls(sim)
	if not now.has(who):
		return refuse(sim, "SPRING_NOBODY_TO_CALL", {}, "who")
	return NetCommand.accept() if (now[who] as Array).has(line) else refuse(sim, "UNKNOWN_LINE", {}, "line")


## The reply has "text": what they say, and "topic": the name of it in data/spring_words.json.
static func call_them(sim: NetworkSim, who: String, line: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	if OtherOne.has(firm, who):
		return OtherOne.hear(sim, who, line)
	if ThirdMonth.has(firm, who):
		return ThirdMonth.hear(firm, who, line)
	var topics: PackedStringArray = []
	if MarchTalk.owns(who):
		return MarchTalk.call_them(sim, who, line)
	var numbers: Dictionary = said_values(firm)  # as they are when it is said, whatever comes of it
	match who:
		Zeb.WHO:
			topics.append("tell_late" if its.note == UP else "tell")
			its.zeb_told = true
		AGNETA:
			topics.append(line)
			firm.school.contract = "month"
		_:
			topics = its._hear(sim, who, line)
	var texts: PackedStringArray = []
	for topic: String in topics:
		texts.append(str(words("calls")[who][topic]["answer"]).format(numbers))
	return {"text": " ".join(texts), "topic": topics[-1]}


## What one of the two answers to this, and what comes of it. Returns the names of their lines.
func _hear(sim: NetworkSim, who: String, line: String) -> PackedStringArray:
	var entry: Dictionary = letters[who]
	if line == "":
		(entry["said"] as Array).append(HELLO if stage == LETTERS else EVENING)
		if stage == ANSWER:
			SpringDays.after_answer(sim)
			return [EVENING, result_topic()]
		return [HELLO] if stage == LETTERS else ["evening_won" if SpringPrice.is_won(self) else EVENING]
	if stage == SHOP:
		entry["answer"] = line
		if line == FIRST:
			first = "shop"
		come_to(OVER, sim.firm.day)
		return [_say_topic(who, line)]
	(entry["said"] as Array).append(line)
	if line in [WAIT, NO]:
		entry["answer"] = line
		SpringDays.go_on(sim)
	return [line]


## Her words for how it went. Nobody is nought kronor cheaper.
func result_topic() -> String:
	var how: String = str(envelope["result"])
	return "won_same" if how == "won" and SpringPrice.in_a_year(int(envelope["once"]), int(envelope["monthly"])) == SpringPrice.theirs() else how


## He is told no in January in other words than on the evening of the letters.
func _say_topic(who: String, line: String) -> String:
	return "no_now" if who == "shop" and line == NO and has_come_to(SHOP) else line


# ---------------------------------------------------------------------------
# The note, and the chairs

## The note can go up on the evenings the letters are answered, when nobody works here.
static func can_hang(firm: Firm) -> bool:
	return firm.spring.stage == LETTERS and firm.spring.note in ["", NO_NOTE] and not firm.staff.works_here()


static func hang(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	firm.staff.hang(firm.day)
	firm.spring.note = UP
	firm.spring.hired = ""
	firm.spring.turn = 1
	firm.spring.chairs_day = SpringDays.chairs_after(firm.day)
	SpringDays.go_on(sim)


static func check_skip(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	if not Sites.is_ours(sim, sim.place):
		return refuse(sim, "AT_OUR_DESK")
	var is_undecided: bool = its.stage == LETTERS and its.note == ""
	return NetCommand.accept() if is_undecided or (its.note == UP and its.stage in [LETTERS, NOTE, CHAIRS] and sim.firm.staff.looking) else refuse(sim, "SPRING_NO_NOTE")


## "I'll do it myself", before the note has gone up and after. Those who have come about it already are told: the reply has "others", as chosen() has.
static func skip_note(sim: NetworkSim) -> Dictionary:
	var its: SpringJob = sim.firm.spring
	var others: Dictionary = its._others(NOBODY)
	its.note = NO_NOTE
	sim.firm.staff.looking = false
	its.hired = NOBODY
	if its.stage == LETTERS:
		SpringDays.go_on(sim)
	else:
		SpringDays.after_chairs(sim)
	return {"others": others}


## Who answers the note this time.
func applicants() -> Array:
	return Array(Staff.FIRST).duplicate() if turn < 2 else ["marita"]


## What somebody is like in January: {"name", "called", "how", "letter", "questions", "yes"}. In July it was about a school, and that stays in July.
static func person(who: String) -> Dictionary:
	return (words("people")[who] as Dictionary).merged({"name": Staff.info(who)["name"], "called": Staff.info(who)["called"]})


## What those say who are there and do not get it.
func _others(who: String) -> Dictionary:
	var out: Dictionary = {}
	if stage == CHAIRS:
		for one: String in applicants():
			if one != who:
				out[one] = str(SpringTalk.at(["chairs", one, "not_you" if who != NOBODY else "nobody"]))
	return out


## One of them has been chosen, or nobody. The reply has "text": what they say, and "others": what those say who were not.
static func chosen(sim: NetworkSim, who: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	var others: Dictionary = its._others(who)
	if who == NOBODY and SpringDays.can_marita_come(firm):
		firm.staff.hang(firm.staff.note_day)  # it stays where it is, and those three have answered it
		its.turn = 2
		its.chairs_day = GameDate.add_working_days(firm.day, int(value("marita_after")))
		its.come_to(NOTE, firm.day)
		return {"text": "", "others": others}
	firm.staff.looking = false
	its.hired = who
	SpringDays.after_chairs(sim)
	if who == NOBODY:
		return {"text": "", "others": others}
	firm.staff.hired = who
	firm.staff.since = GameDate.working_day_from(firm.day + 1)
	firm.staff.hours = int(Staff.value("hours"))
	firm.staff.months = 0
	firm.staff.end_day = -1
	return {"text": str(person(who)["yes"]), "others": others}


## What somebody costs, what it brings from those who have asked, and what it is to go oneself: read before the note goes up. The same two that
## Staff.costs() gives.
static func note_costs(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = words("note")
	var firm: Firm = sim.firm
	var numbers: Dictionary = {"pay": SchoolWork.kr(Staff.month_of(int(Staff.value("hours")))), "each": SchoolWork.kr(int(Staff.value("school_each"))), "month": SchoolWork.kr(int(Staff.value("school_month"))),
			"sold": SchoolWork.kr(int((Staff.value("sold") as Array)[0]) * int(Staff.value("hour_sold")))}
	var parts: PackedStringArray = [str(its["cost"]).format(numbers)]
	if firm.school.stage == SchoolJob.OVER and firm.school.contract == "each":
		parts.append(str(its["school"]).format(numbers))
	if not firm._months.is_empty():
		var left: int = int(firm._months[-1]["in"]) - int(firm._months[-1]["out"])
		parts.append(str((Staff.file()["note"] as Dictionary)["left" if left >= 0 else "less"]).format({"left": SchoolWork.kr(absi(left))}))
	return {"somebody": " ".join(parts), "nobody": str(its["myself"])}


# ---------------------------------------------------------------------------
# The numbers in the words

## Dates and sums that anybody here can name. All of them are from the state or from data/.
static func said_values(firm: Firm) -> Dictionary:
	var its: SpringJob = firm.spring
	var shop: Dictionary = value("shop")
	var out: Dictionary = {"firm": firm.customers.firm_name, "visit_date": _date(its.visit_day), "open_date": _date(its.open_day), "chairs_date": _date(its.chairs_day),
			"start_date": _date(SpringDays.start_day(its)),
			"at": str(value("visit")["at"]),
			"shop_once": SchoolWork.kr(int(shop["once"])), "shop_month": SchoolWork.kr(int(shop["month"])), "shop_today": SchoolWork.kr(int(shop["today"])),
			"school_month": SchoolWork.kr(int(Staff.value("school_month"))), "school_each": SchoolWork.kr(int(Staff.value("school_each"))), "who": str(Staff.info(firm.staff.hired)["called"]) if firm.staff.hired != "" else ""}
	out.merge(SpringPrice.said_values(its))
	return out


static func _date(at: int) -> String:
	return str(GameDate.of(at)["text"]) if at >= 0 else ""


# ---------------------------------------------------------------------------
# In the state and in a save

func to_save() -> Dictionary:
	var out: Dictionary = _plain()
	if not day_one.is_empty():
		out["day_one"] = day_one.duplicate(true)
	if not desk.is_empty():
		out["desk"] = desk.duplicate(true)
	if not shop_day.is_empty():
		out["shop_day"] = shop_day.duplicate(true)
	for key: String in LATER_ON:
		if not (get(key) as Dictionary).is_empty():
			out[key] = (get(key) as Dictionary).duplicate(true)
	if not march.is_empty():
		out["march"] = march.duplicate(true)
	return out


func _plain() -> Dictionary:
	return {"stage": stage, "day": day, "letters_day": letters_day, "letters": letters.duplicate(true), "note": note, "zeb_told": zeb_told, "turn": turn, "chairs_day": chairs_day,
			"visit_day": visit_day, "open_day": open_day, "hired": hired, "envelope": envelope.duplicate(true), "first": first, "tries": tries, "mails": mails.duplicate(true),
			"bill": bill.duplicate(true), "phone": phone.duplicate(true)}


func reset() -> void:
	_take(SpringJob.new().to_save())
	day_one = {}
	desk = {}
	shop_day = {}
	for key: String in LATER_ON:
		set(key, {})
	march = {}


func _take(data: Dictionary) -> void:
	for key: String in data:
		set(key, data[key])


static func _line_of(its: SpringJob, who: String, line: String) -> String:
	if who == Zeb.WHO:
		return "tell_late" if its.note == UP else "tell"
	return its._say_topic(who, line)


## What came by mail, as it is read: [{"id", "day", "at", "from", "subject", "lines"}].
static func mails_text(firm: Firm) -> Array:
	return ShopDay.mails(firm) + firm.spring.mails.map(func(one: Dictionary) -> Dictionary:
		var its_words: Dictionary = words("mails")[one["id"]]
		var lines: Array = (its_words["lines"] as Array) + [str(words("calls")[HOMES][firm.spring.result_topic()]["answer"]).format(said_values(firm))] + (its_words["ends"] as Array)
		return {"id": one["id"], "day": one["day"], "at": one["at"], "from": its_words["from"], "subject": its_words["subject"], "lines": lines})


## What the game shows of it. "calls" is who can be called and what there is to say, "say" the player's own words for each line, "chairs" who sits in
## the office, "goes" who comes along to the home, and "letter" what the two wrote. "home" and "pad" are from SpringPrice.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	var out: Dictionary = its._plain()
	if HomeDay.is_on(firm):
		out["day_one"] = HomeDay.snapshot(sim)
	if SecondDesk.is_on(firm):
		out["desk"] = SecondDesk.snapshot(sim)
	if ShopDay.is_on(firm):
		out["shop_day"] = ShopDay.snapshot(sim)
	if March.is_on(firm):
		out["march"] = March.snapshot(sim)
	if OwnPay.can_choose(firm):
		out["pay"] = OwnPay.snapshot(firm)
	if not its.other.is_empty():
		out["other"] = OtherOne.snapshot(firm)
	if not its.third.is_empty():
		out["third"] = ThirdMonth.snapshot(sim)
	var shown: Dictionary = its.envelope.duplicate(true)
	out["envelope"] = shown
	var numbers: Dictionary = said_values(firm)
	out["dates"] = {"chairs": numbers["chairs_date"], "visit": numbers["visit_date"], "open": numbers["open_date"], "at": numbers["at"]}
	out["calls"] = calls(sim)
	out["say"] = {}
	for who: String in out["calls"]:
		out["say"][who] = {}
		for line: String in out["calls"][who]:
			if line != "":
				out["say"][who][line] = OtherOne.says(firm, who, line) if OtherOne.has(firm, who) else ThirdMonth.says_on_phone(who, line) if ThirdMonth.has(firm, who) else MarchTalk.say(sim, line) if MarchTalk.owns(who) else str(words("calls")[who][_line_of(its, who, line)]["say"]).format(numbers)
	out["letter"] = {}
	for which: String in BOTH:
		if bool(its.letters[which]["read"]):
			out["letter"][which] = letter(sim, which)
	out["can_hang"] = can_hang(firm)
	out["note_text"] = str(words("note")["text"]).format({"chairs_date": _date(its.chairs_day if its.note == UP else SpringDays.chairs_after(firm.day))})
	out["mails"] = mails_text(firm)
	out["bill"] = Bill.snapshot(sim)
	out["phone"] = PhoneWeek.snapshot(sim)
	out["applicants"] = its.applicants() if its.stage == CHAIRS else []
	out["goes"] = goes_along(firm) if its.stage in [BEFORE, MORNING, LOOKING, PAD] or HomeDay.is_on(firm) and not HomeDay.is_over(firm) or ShopDay.is_on(firm) and not ShopDay.is_over(firm) else ""
	out["home"] = SpringPrice.home(sim) if its.stage == LOOKING else {}
	out["pad"] = SpringPrice.pad(sim) if its.stage in [LOOKING, PAD] or bool(its.envelope["shut"]) else {}
	return out


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = SpringJob.new().to_save()
	var usable: Dictionary = {}
	var the_shop: Variant = ClinicJob.whole(data.get("shop_day", {}))
	var first_home: Variant = ClinicJob.whole(data.get("day_one", {}))
	var later: Dictionary = {}
	for key: String in LATER_ON:
		later[key] = ClinicJob.whole(data.get(key, {}))
	var in_march: Variant = ClinicJob.whole(data.get("march", {}))
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not STAGES.has(str(usable["stage"])) or str(usable["stage"]) == NONE or not NOTES.has(str(usable["note"])) or not str(usable["first"]) in ["", HOMES, "shop"] \
			or not (str(usable["hired"]) in ["", NOBODY] or Staff.PEOPLE.has(str(usable["hired"]))) or not int(usable["turn"]) in [0, 1, 2] or int(usable["tries"]) < 0:
		return false
	if not SpringDays.are_days(usable) or not _are_letters(usable["letters"]) or not SpringPrice.is_sound(usable["envelope"], str(usable["stage"])):
		return false
	if not (usable["mails"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"id": "", "day": 0, "at": 0}) and words("mails").has(str(one["id"]))):
		return false
	# Whoever gets us first has been told so.
	if str(usable["first"]) == HOMES and not str(usable["envelope"]["result"]) in SpringPrice.WON or str(usable["first"]) == "shop" and str(usable["letters"]["shop"]["answer"]) != FIRST:
		return false
	if not Bill.is_sound(usable["bill"]):
		return false
	if not PhoneWeek.is_sound(usable["phone"]):
		return false
	if data.has("day_one") and not HomeDay.is_sound(first_home, str(usable["stage"])):
		return false
	var second: Variant = data.get("desk", {})
	if not SecondDesk.is_sound(second):
		return false
	if data.has("shop_day") and not ShopDay.is_sound(the_shop, str(usable["stage"]), str(usable["first"])):
		return false
	if not OwnPay.is_sound(later["pay"]) or not OtherOne.is_sound(later["other"]) or not ThirdMonth.is_sound(later["third"]):
		return false
	if data.has("march") and not March.is_sound(in_march, str(usable["stage"])):
		return false
	_take(usable)
	day_one = first_home
	_take(later)
	march = in_march
	desk = (second as Dictionary).duplicate(true)
	shop_day = the_shop
	return true


static func _are_letters(both: Dictionary) -> bool:
	if both.size() != BOTH.size():
		return false
	for who: String in BOTH:
		var one: Variant = both.get(who, null)
		if not Care._same_shape(one, {"read": false, "said": [], "answer": ""}) or not (ANSWERS[who] as Array).has(str(one["answer"])):
			return false
		var known: Array = [HELLO, EVENING, WAIT, NO] + (value("asks")[who] as Array)
		if not (one["said"] as Array).all(func(line: Variant) -> bool: return line is String and known.has(line)):
			return false
	return true


## Whether the rest of a save agrees with it: the player is in the home while it goes on and never otherwise, and it is on the map on that day only. The
## note hangs for as long as somebody can answer it.
static func fits(sim: NetworkSim) -> bool:
	var its: SpringJob = sim.firm.spring
	var is_known: bool = Sites.is_known(sim, SITE)
	if not PhoneWeek.fits(sim):
		return false
	if its.is_there() != (sim.place == SITE) or (its.is_there() and sim.firm.day != its.visit_day):
		return false
	if its.is_on() and (not sim.firm.errands.is_on() or (its.stage in [NOTE, CHAIRS] and not sim.firm.staff.looking) or its.day > sim.firm.day):
		return false
	if not March.fits(sim):
		return false
	return not is_known or its.is_there() or (its.stage == MORNING and sim.firm.day == its.visit_day)
