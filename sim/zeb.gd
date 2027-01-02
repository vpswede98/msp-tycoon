class_name Zeb
extends RefCounted
## Zeb, the first who works for the firm: how he asks, what is agreed with him, when he rings, and what it
## costs and brings. What is said and done while he is on the phone is in ZebCall.
##
## Nothing here is decided by chance. The values and the words are in data/zeb.json, and the customers he rings from in
## data/zeb_calls.json. Their networks are places like any other, in data/zeb_sites.json. They are not on the player's map.

const PATH := "res://data/zeb.json"
const CALLS_PATH := "res://data/zeb_calls.json"
const SITES_PATH := "res://data/zeb_sites.json"
const WHO := "zeb"

const NONE := "none"
const ASKED := "asked"
const NOT_NOW := "not_now"
const WORKS := "works"
const DEALS: PackedStringArray = ["both", "free", "pay"]
## How many times he asks.
const ASKS := 3
## How a call stands: he rings from there, he is on the phone, or he has gone home and goes back.
const WANTS := "wants"  # the customer has been in touch, and nobody has sent him there yet
const RINGS := "rings"
const OPEN := "open"
const WAITS := "waits"

## Whether anything of this comes at all: "open_zeb" in data/site_work.json. A test can say otherwise, as with OutWork.forced.
static var forced: int = -1
## The same for the calls after the summer's five: "open_zeb_autumn".
static var autumn_forced: int = -1

var stage: String = NONE
## The days he has asked, up to three of them. The third mail is the last one, and it can be answered whenever the player wants.
var asked: Array = []
var deal: String = ""
## The day the deal was made, or -1.
var since: int = -1
## What he said to the last answer.
var said: Array = []
## When that was: the day and the minute, or nothing.
var said_at: Array = []
## The next day he rings, or -1.
var ring_day: int = -1
## The call that is not finished, or {}: see ZebCall.begin().
var call: Dictionary = {}
## The finished ones: [{"id", "day", "halves", "billed", "amount", "parts", "told", "tries", "blind"}]. Hours are counted in halves.
var done: Array = []
## How many times he has been asked for each kind of thing. What he has been asked for often enough he does before he rings.
var knows: Dictionary = {}
## Halves he has worked since he was last paid, and what the customers owe for them: [{"id", "halves", "amount"}].
var worked: int = 0
var owed: Array = []
## The day a customer called whom nobody could go to, because Zeb was told "not now", or -1.
var lost: int = -1
## The errands he has been out with a paper on: [{"id", "day", "halves"}]. See ZebDays.
var papers: Array = []
## The two things he writes down from now on, and what his mother has called about: see ZebAlone. {} before she has anything to say, and then
## {"state": "waits", "rings" or "done", "day", "choice", "until", "test_day", "passed"}.
var notes: Array = []
var mum: Dictionary = {}
## The day he was away and a customer called the firm, and what came of his practice weeks: see ZebAway. {} before there is any of it.
var boy: Dictionary = {}
var form: Dictionary = {}


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_zeb", false))


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return (file()["values"] as Dictionary)[key]


static func order() -> Array:
	if not is_autumn_open():
		return summer()
	return summer() + OutWork.read_file(CALLS_PATH)["autumn"] + (OutWork.read_file(CALLS_PATH)["autumn_b"] if ZebDays.is_open() else []) + (_autumn_c() if ZebAlone.is_open() else []) \
			+ (_autumn_d() if ZebSame.is_open() else [])


## Every call there is, in the same order, whether it is open or not. A save can hold any of them.
static func all_order() -> Array:
	return summer() + OutWork.read_file(CALLS_PATH)["autumn"] + OutWork.read_file(CALLS_PATH)["autumn_b"] + _autumn_c() + _autumn_d()


static func _autumn_c() -> Array:
	return OutWork.read_file(CALLS_PATH).get("autumn_c", [])


static func _autumn_d() -> Array:
	return OutWork.read_file(CALLS_PATH).get("autumn_d", [])


## The call that comes after the last finished one, or "" when there are no more. One that was not open when its turn came is passed over, and
## does not come later either: so what is finished always stands in the order of the story, but there can be gaps in it.
func next_id() -> String:
	var all: Array = all_order()
	var last: int = all.find(str(done[-1]["id"])) if not done.is_empty() else -1
	for id: String in order():
		if all.find(id) > last:
			return id
	return ""


## The first ones. After them he has learned what he needs, and does jobs by himself.
static func summer() -> Array:
	return OutWork.read_file(CALLS_PATH)["order"]


static func is_autumn_open() -> bool:
	return autumn_forced == 1 if autumn_forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_zeb_autumn", false))


## A thing he can have in his bag: from the shop's list, or one that only he comes with ("goods" in data/zeb.json).
static func item(firm: Firm, id: String) -> Dictionary:
	return (file()["goods"] as Dictionary).get(id, firm.item_info(id))


static func info(id: String) -> Dictionary:
	return (OutWork.read_file(CALLS_PATH)["calls"] as Dictionary)[id]


func is_on() -> bool:
	return stage != NONE


func reset() -> void:
	var fresh := Zeb.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func to_save() -> Dictionary:
	return {"stage": stage, "asked": asked.duplicate(), "deal": deal, "since": since, "said": said.duplicate(), "said_at": said_at.duplicate(), "ring_day": ring_day, "call": call.duplicate(true),
			"done": done.duplicate(true), "knows": knows.duplicate(), "worked": worked, "owed": owed.duplicate(true), "lost": lost, "papers": papers.duplicate(true),
			"notes": notes.duplicate(), "mum": mum.duplicate(), "boy": boy.duplicate(true), "form": form.duplicate(true)}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	# A save from before a customer could call in vain does not have that day, one from before he wrote things down has none of that, and one from
	# before the day he was away has nothing of it.
	var later: Dictionary = {"lost": -1, "notes": [], "mum": {}, "boy": {}, "form": {}}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, later.get(key, null)))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not str(usable["stage"]) in [ASKED, NOT_NOW, WORKS] or (str(usable["stage"]) == WORKS) != DEALS.has(str(usable["deal"])):
		return false
	if not (usable["call"] as Dictionary).is_empty() and not ZebCall.is_usable(usable["call"]):
		return false
	var finished: Array = []
	for one: Variant in usable["done"] as Array:
		if not one is Dictionary or not all_order().has(str((one as Dictionary).get("id", ""))) or finished.has(one["id"]) or not ZebCall.is_told(str(one["id"]), one.get("told", null)):
			return false
		if ["day", "halves", "billed", "amount", "parts", "tries"].any(func(key: String) -> bool: return not one.get(key, null) is int) or not one.get("blind", 0) is int:
			return false
		finished.append(one["id"])
	if not _is_in_order(finished, str((usable["call"] as Dictionary).get("id", ""))):
		return false
	if (usable["owed"] as Array).any(func(one: Variant) -> bool: return not one is Dictionary or not (one as Dictionary).get("amount", null) is int or not (one as Dictionary).get("halves", null) is int or not all_order().has(str((one as Dictionary).get("id", ""))) or not ZebCall.are_parts((one as Dictionary).get("parts", null))):
		return false
	if not Care._each_like(usable["papers"], {"id": "", "day": 0, "halves": 0}) or (usable["papers"] as Array).any(func(one: Dictionary) -> bool: return int(one["halves"]) < 0):
		return false
	if (usable["asked"] as Array).any(func(one: Variant) -> bool: return not one is int):
		return false
	if not ZebAlone.are_notes(usable["notes"]) or not ZebAlone.is_mum(usable["mum"]):
		return false
	# He writes nothing down before he is there, and she does not call before he is done.
	if not (usable["mum"] as Dictionary).is_empty() and not finished.has(ZebAlone.ID) \
			or not (usable["notes"] as Array).is_empty() and not finished.has(ZebAlone.ID) and str((usable["call"] as Dictionary).get("id", "")) != ZebAlone.ID:
		return false
	if not ZebAway.check_save(usable["boy"], usable["form"]):
		return false
	for key: String in usable:
		set(key, usable[key])
	return true


## Whether these can have been finished in this order, with the call `now` after them, or "". The summer's calls have no switch of their own, so none of
## those can be missing. A later one can: it was not open when its turn came.
static func _is_in_order(finished: Array, now: String) -> bool:
	if finished.slice(0, summer().size()) != summer().slice(0, finished.size()):
		return false
	var all: Array = all_order()
	var last: int = -1
	for id: String in finished + ([now] if now != "" else []):
		if all.find(id) <= last:
			return false
		last = all.find(id)
	return true


# ---------------------------------------------------------------------------
# Whether he comes, and what is agreed

## The first day he may write, or -1. After the sawmill when there is one, after the dentist when there is not, and with papers on
## the hooks when one of them has been done by hand. The others can hang there. Nobody has to do any: then he writes all the same, later.
static func first_day(firm: Firm) -> int:
	if not is_open() or firm.zeb.is_on() or firm.night_call.state != NightCall.DONE or not firm.clinic.has_come_to(ClinicJob.PAID) \
			or not firm.customers.has(WHO) or not firm.customers.has_come_to("paid", WHO):
		return -1
	if Errands.is_open() and firm.office.has_come_to(OfficeStep.RENTED):
		if not firm.errands.is_on():
			return -1
		var by_hand: Array = firm.errands.papers.filter(func(one: Dictionary) -> bool: return str(one["state"]) == Errands.DONE).map(func(one: Dictionary) -> int: return int(one["done_day"]))
		return maxi(firm.day + 1, int(by_hand.min()) + 1 if not by_hand.is_empty() else firm.errands.began + int(value("after_papers")))
	if firm.mill.state != MillJob.NONE or (MillWork.is_open() and firm.office.has_come_to(OfficeStep.RENTED)):
		return maxi(firm.day + 1, firm.mill.sent_on + int(value("after_mill"))) if firm.mill.sent_on >= 0 else -1
	return maxi(firm.day + 1, firm.clinic.day + int(value("after_clinic")))


static func _may_ask(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	# first_day() is about the days that come, and this one has just begun.
	firm.day -= 1
	var from: int = first_day(firm)
	firm.day += 1
	return from >= 0 and firm.day >= from and OutWork._is_quiet(sim) and firm.clinic.meter != "off" and (ClinicOutage.off(sim).is_empty() or _has_paper(firm, "clinic")) \
			and (not Sites.is_known(sim, MillWork.MILL) or MillWork.off(sim).is_empty() or _has_paper(firm, "mill"))


## What is wrong there hangs on a hook already, and waits for whoever has the time.
static func _has_paper(firm: Firm, id: String) -> bool:
	return firm.errands.is_on() and firm.errands.open_papers().any(func(one: Dictionary) -> bool: return str(one["id"]) == id)


## The day a customer calls whom nobody can go to: half way between the last "not now" and what comes next, when that is more than two weeks. Once,
## and he writes again that evening. -1 when it does not come, or has been.
static func lost_day(firm: Firm) -> int:
	var zeb: Zeb = firm.zeb
	if not is_open() or zeb.stage != NOT_NOW or zeb.asked.size() >= ASKS or zeb.lost >= 0 or not zeb.done.is_empty():
		return -1
	var from: int = int(zeb.asked[-1])
	var to: int = from + int(value("asks_again"))
	var school: int = SchoolWork.first_day(firm)
	if school > from:
		to = mini(to, school)
	@warning_ignore("integer_division")
	var half: int = (to - from) / 2
	return from + half if to - from > int(value("quiet_at_most")) else -1


## The day he writes again after a "not now". The mail that came with a customer who called in vain is followed sooner,
## so that nothing is left empty for more than about two weeks.
static func again_day(zeb: Zeb) -> int:
	var last: int = int(zeb.asked[-1])
	return last + int(value("asks_again_after_lost" if last == zeb.lost else "asks_again"))


## What he writes: by the time of the year, and shorter the second time.
static func mail(zeb: Zeb) -> Dictionary:
	if zeb.asked.is_empty():
		return {}
	var words: Dictionary = file()["mail"]
	var on: int = int(zeb.asked[-1])
	var out: Dictionary = (words["last" if zeb.asked.size() >= ASKS else ("again" if zeb.asked.size() > 1 else season(on))] as Dictionary).duplicate(true)
	# He writes it late in the evening before.
	var eve: Dictionary = GameDate.of(on - 1)
	var midsummer: Array = value("midsummer_eve")
	var at: int = int(eve["month"]) * 100 + int(eve["day"])
	if int(eve["weekday"]) == 4 and at >= int(midsummer[0]) and at <= int(midsummer[1]):
		(out["lines"] as Array).insert(1, file()["midsummer"])
	out["from"] = "Zeb"
	out["day"] = on
	out["id"] = "zeb_work_%d" % zeb.asked.size()
	return out


## "before", "summer" or "term": the school's holidays, from "from" to "until" in data/zeb.json.
static func season(day: int) -> String:
	var date: Dictionary = GameDate.of(day)
	var at: int = int(date["month"]) * 100 + int(date["day"])
	var summer: Array = value("summer")
	if at >= int(summer[0]) and at <= int(summer[1]):
		return "summer"
	return "before" if at >= int(value("spring_from")) and at < int(summer[0]) else "term"


## What can be answered now: [{"id", "text", "month"}]. The hours and the sums are said before the choice. An answer is given once, so there is
## nothing to answer until he has written again. Under his last mail only a yes is left.
static func offers(zeb: Zeb) -> Array:
	var out: Array = []
	if not (zeb.stage == ASKED or (zeb.stage == NOT_NOW and zeb.asked.size() >= ASKS)):
		return out
	for id: String in file()["offers"]:
		if id == NOT_NOW and zeb.stage != ASKED:
			continue
		var words: Dictionary = file()["offers"][id]
		out.append({"id": id, "text": words["text"], "month": str(words["month"]).format(month_of(id))})
	return out


## What an answer gives and costs in a month, once he has been talked through his calls and does jobs by himself. Written out, with a
## space in the thousands.
static func month_of(deal: String) -> Dictionary:
	if deal == NOT_NOW:
		return {}
	var hours: int = own_hours(deal)
	var comes_in: int = hours * int(value("sold"))
	var pay: int = 0 if deal == "free" else cost_of(hours * 2)
	var server: int = 0 if deal == "pay" else int(sums()["server"])
	return {"hours": hours, "in": _thousands(comes_in), "pay": _thousands(pay), "server": _thousands(server), "left": _thousands(comes_in - pay - server)}


static func _thousands(amount: int) -> String:
	@warning_ignore("integer_division")
	return str(amount) if amount < 1000 else "%d %03d" % [amount / 1000, amount % 1000]


## The sums in his work, for the words: what he gets an hour, what it costs with holiday pay and fees, what the customers pay, and
## what his server costs him each month.
static func sums() -> Dictionary:
	var server: int = int((((OutWork.read_file("res://data/customers.json"))["customers"] as Dictionary)[WHO] as Dictionary)["price"])
	return {"rate": int(value("rate")), "cost": cost_of(2), "sold": int(value("sold")), "server": server, "own": own_hours("pay"), "own_free": own_hours("free")}


## What so many half hours of his cost the firm: his pay, holiday pay on it and the fees on both, in whole kronor for each hour. So the
## sums agree with the price of an hour that the player has been told.
static func cost_of(halves: int) -> int:
	var hour: int = roundi(float(value("rate")) * (1.0 + float(value("holiday"))) * (1.0 + float(value("fees"))))
	return roundi(halves * 0.5 * hour)


static func hours_text(halves: int) -> String:
	@warning_ignore("integer_division")
	var whole: int = halves / 2
	return str(whole) if halves % 2 == 0 else "%d.5" % whole


## His answers, with the sums in them.
static func filled(lines: Array) -> Array:
	return lines.map(func(line: String) -> String: return line.format(sums()))


static func settle(sim: NetworkSim, id: String) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var words: Dictionary = file()["offers"][id]
	zeb.said = (words["answer"] as Array).duplicate()
	zeb.said_at = [sim.firm.day, sim.firm.clock]
	if id == NOT_NOW:
		zeb.stage = NOT_NOW
		return {"said": filled(zeb.said)}
	zeb.stage = WORKS
	zeb.deal = id
	zeb.since = sim.firm.day
	zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
	return {"said": filled(zeb.said)}


## True while his server costs him nothing.
func has_free_server() -> bool:
	return deal in ["both", "free"]


# ---------------------------------------------------------------------------
# Days

## The day of a date as the data writes it, such as "2008-10-22".
static func day_named(date: String) -> int:
	var parts: PackedStringArray = date.split("-")
	return GameDate.day_of(int(parts[0]), int(parts[1]), int(parts[2]))


## Somebody who only gets his server for it comes once a month. -1 when there is nobody more, or when nobody can know the day yet.
func next_ring(today: int, firm: Firm = null) -> int:
	if done.is_empty():
		return GameDate.add_working_days(today, 1)
	var next: String = next_id()
	if next == "":
		return -1
	if done.size() >= summer().size():
		# Those have a day of their own, and there is time between them.
		var from: int = day_named(str(info(next)["not_before"]))
		var rest: int = maxi(int(value("autumn_between")), int(value("free_every")) if deal == "free" else 0)
		var day: int = GameDate.working_day_from(maxi(from, maxi(GameDate.add_working_days(today, 1), int(done[-1]["day"]) + rest)))
		if deal == "free" and firm != null:
			day = ZebDays.in_a_free_month(firm, day)
		return ZebSame.fitting_day(firm, day) if next == ZebSame.ID and firm != null else day
	if deal == "free":
		return maxi(GameDate.add_working_days(today, 1), GameDate.working_day_from(int(done[-1]["day"]) + int(value("free_every"))))
	if firm != null and is_last_to_come():
		return last_day(firm)
	return maxi(GameDate.add_working_days(today, 1), GameDate.add_working_days(int(done[-1]["day"]), int((value("between") as Array)[done.size() - 1])))


## The last of the summer's customers. Those of the autumn have a day of their own.
func is_last_to_come() -> bool:
	return stage == WORKS and call.is_empty() and done.size() == summer().size() - 1


## The summer is done with, there is one more call in the autumn, and it has no day yet: a game that was saved before there was one.
func _waits_for_autumn() -> bool:
	return stage == WORKS and call.is_empty() and ring_day < 0 and done.size() >= summer().size() and next_id() != ""


## The last of the customers comes half way between what was before it and the evening the month is added up, so that neither stretch gets long. While the
## school has not got what it needs nobody can know when that is: then -1, and at most so many days.
static func last_day(firm: Firm) -> int:
	var from: int = int(firm.zeb.done[-1]["day"])
	var latest: int = from + int(value("quiet_at_most"))
	var school: SchoolJob = firm.school
	if school.stage == SchoolJob.OVER:
		from = maxi(from, school.day)
	elif firm.day >= latest:
		return GameDate.add_working_days(firm.day, 1)
	elif (school.stage != SchoolJob.NONE or SchoolWork.first_day(firm) >= 0):
		return -1
	var end: int = OutWork._bill_day_from(firm, from + 1)
	@warning_ignore("integer_division")
	var day: int = GameDate.working_day_from(from + maxi(1, (end - from) / 2))
	return maxi(day, GameDate.add_working_days(firm.day, 1))


## Nobody has asked us for this one: he has thought of it himself, is there already, and calls the player. So there is nobody to send him to.
static func calls_first(id: String) -> bool:
	return not info(id).has("wants")


## What NoteSeenCommand is given when a customer's mail or note has been read, or "" for one who calls.
static func read_key(id: String) -> String:
	if calls_first(id):
		return ""
	match str(info(id)["wants"]["how"]):
		"mail":
			return "mail_customer_" + id  # as MailRound keys every mail that is opened, see SiteMail
		"note":
			return "zeb_note_" + id
	return ""


## The customer who has been in touch and waits for somebody: {"id", "how", "who", "place", "day", "heard", "by", "lines", ...}, or {}.
static func wants(firm: Firm) -> Dictionary:
	var its: Dictionary = firm.zeb.call
	if str(its.get("state", "")) != WANTS:
		return {}
	var id: String = str(its["id"])
	var words: Dictionary = info(id)["wants"]
	var heard: String = str((its["told"] as Dictionary).get("heard", ""))
	# A call is heard when it is answered. A mail or a note is heard when it has been read.
	var is_call: bool = str(words["how"]) == "call"
	# Who has called before, when there was nobody to send, does not say who they are all over again.
	var lines: Array = words["again_lines"] if firm.zeb.lost >= 0 and words.has("again_lines") else words["lines"]
	if words.has("late_lines") and int(its["told"]["asked"]) >= day_named(str(words["late_from"])):
		lines = words["late_lines"]
	return {"id": id, "how": words["how"], "who": info(id)["customer"], "called": words["called"], "title": info(id)["title"], "place": info(id).get("sent_to", info(id)["place"]), "day": int(its["told"]["asked"]),
			"heard": heard != "" if is_call else firm.has_seen(read_key(id)), "by": heard if is_call else "", "lines": lines, "answer": words.get("answer", ""), "you": words["you"], "rings": customer_calls(firm), "nth": firm.zeb.done.size()}


## A customer is on the phone now, and nobody has answered.
static func customer_calls(firm: Firm) -> bool:
	var its: Dictionary = firm.zeb.call
	return str(its.get("state", "")) == WANTS and str(info(str(its["id"]))["wants"]["how"]) == "call" and not (its["told"] as Dictionary).has("heard") \
			and firm.clock < GameDate.minutes_of(str(value("rings_until")))


## He is told where to go. When it is too late for that today, he goes there on the next working day.
static func send(sim: NetworkSim) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var words: Dictionary = info(str(zeb.call["id"]))["wants"]
	var there: int = sim.firm.clock + int((value("minutes") as Dictionary)["ride"])
	zeb.call["state"] = RINGS
	if GameDate.is_working_day(sim.firm.day) and there < GameDate.minutes_of(str(value("sent_until"))):
		sim.firm.clock = there
		zeb.ring_day = sim.firm.day
		return {"you": words["you"], "text": words["zeb"], "today": true}
	zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
	return {"you": words["you"], "text": str(file()["home"]["sent_late"]).format({"day": str(GameDate.of(zeb.ring_day)["weekday_name"]).to_lower()}), "today": false}


## Whether the customer's mail can be answered now: it is the one that is waiting or being done, they wrote, and nobody has answered.
func can_reply(id: String) -> bool:
	return str(call.get("id", "")) == id and not calls_first(id) and info(id)["wants"].has("reply") and (call["told"] as Dictionary).has("asked") and not (call["told"] as Dictionary).has("replied")


## The answer goes off. When it went is kept with the rest of what is known of the call.
static func reply(sim: NetworkSim) -> void:
	sim.firm.zeb.call["told"]["replied"] = str(sim.firm.clock)


## The phone rings now: it is the day, and he is still there.
func is_ringing(firm: Firm) -> bool:
	return str(call.get("state", "")) in [RINGS, WAITS] and ring_day == firm.day and firm.clock < GameDate.minutes_of(str(value("rings_until")))


## The evening is over. Whoever is on the phone goes home, and rings from there again on the next working day.
static func night(sim: NetworkSim) -> Array[Dictionary]:
	var zeb: Zeb = sim.firm.zeb
	var out: Array[Dictionary] = []
	ZebAlone.night(sim.firm)
	if str(zeb.call.get("state", "")) == OPEN:
		if ZebCall.works(sim):
			ZebCall.finish(sim)
			out.append({"type": "zeb_done", "day": sim.firm.day, "call": zeb.done[-1]["id"]})
		else:
			ZebCall.go_home(sim)
			out.append({"type": "zeb_home", "day": sim.firm.day, "call": zeb.call["id"]})
	elif str(zeb.call.get("state", "")) == WANTS:
		var waits: Dictionary = wants(sim.firm)
		if str(waits["how"]) == "call" and not bool(waits["heard"]):
			zeb.call["told"]["heard"] = "jocke"  # he has answered it, and knows who it was
	elif zeb.ring_day == sim.firm.day and not zeb.call.is_empty():
		# Nobody answered. He sat there for a while, and that is paid.
		zeb.worked += int(value("waited")) if int(zeb.call["missed"]) == 0 else 0
		zeb.call["missed"] = int(zeb.call["missed"]) + 1
		zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
		ZebSlips.night(sim)
		out.append({"type": "zeb_missed", "day": sim.firm.day, "call": zeb.call["id"]})
	return out


## Nobody could answer him: the player is at the school all day, or busy with one of the evenings of the clinic's autumn.
static func is_held_back(sim: NetworkSim) -> bool:
	return SchoolWork.is_lesson_day(sim) or (sim.firm.care.is_on() and not sim.firm.care.is_done(sim.firm.care.stage))


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var zeb: Zeb = sim.firm.zeb
	var out: Array[Dictionary] = []
	if not is_open():
		return out
	if _may_ask(sim) or (zeb.stage == NOT_NOW and zeb.asked.size() < ASKS and sim.firm.day >= again_day(zeb)):
		out.append(_writes(sim))
		return out
	# Only on the day itself: who is past it in an old save does not hear of it.
	if lost_day(sim.firm) == sim.firm.day:
		zeb.lost = sim.firm.day
		out.append({"type": "zeb_lost", "day": sim.firm.day, "needs_player": true})
		out.append(_writes(sim))
		return out
	out.append_array(ZebAlone.new_day(sim))
	if not out.is_empty():
		# His mother is on the phone, so he is not.
		if zeb.ring_day >= 0 and zeb.ring_day <= sim.firm.day:
			zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
		return out
	out.append_array(ZebAway.new_day(sim))
	if ZebAway.takes_day(sim.firm):
		# The phone is taken, or he is at school all day.
		if zeb.ring_day >= 0 and zeb.ring_day <= sim.firm.day:
			zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
		return out
	if zeb.is_last_to_come() and zeb.ring_day < 0:
		zeb.ring_day = last_day(sim.firm)
	elif zeb._waits_for_autumn():
		# He was done with all there was when this game was saved.
		zeb.ring_day = zeb.next_ring(sim.firm.day, sim.firm)
	ZebDays.make_room(sim.firm)
	if not is_due(sim) or ZebAlone._is_monday(sim.firm):
		return out  # on the Monday after the night they come when the clinic has been seen to
	if is_held_back(sim):
		zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
		return out
	return ring(sim)


## True on the day he calls, or a customer does. Somebody new comes together with the clinic when it has an evening soon: see FullDays.
## With `joins` the day has something in it already, and then there is nothing to wait for but the night at the clinic.
static func is_due(sim: NetworkSim, joins: bool = false) -> bool:
	var firm: Firm = sim.firm
	var zeb: Zeb = firm.zeb
	# One that has waited for the clinic's night has no day yet.
	var at: int = int(zeb.done[-1]["day"]) + int(value("autumn_between")) if zeb._waits_for_autumn() and zeb.next_id() == ZebSame.ID else zeb.ring_day
	if not is_open() or zeb.stage != WORKS or at < 0 or firm.day < at or str(zeb.call.get("state", "")) == WANTS:
		return false
	if not zeb.call.is_empty():
		return true
	if zeb.next_id() == "":
		return false
	var from: int = ZebSame.fitting_day(firm, firm.day) if zeb.next_id() == ZebSame.ID else at
	if joins and Care.next_stage(firm) != Care.NIGHT:
		return from >= 0 and from <= firm.day
	return from >= 0 and from <= firm.day and FullDays.zeb_day(firm, from, true) <= firm.day


## The day the next one comes as far as anybody can know, never before tomorrow, or -1.
static func next_evening(firm: Firm) -> int:
	var zeb: Zeb = firm.zeb
	if not is_open() or zeb.stage != WORKS or not zeb.call.is_empty() or zeb.next_id() == "":
		return -1
	var from: int = maxi(zeb.ring_day, GameDate.add_working_days(firm.day, 1)) if zeb.ring_day >= 0 else zeb.next_ring(firm.day, firm)
	return FullDays.zeb_day(firm, ZebSame.fitting_day(firm, from) if zeb.next_id() == ZebSame.ID and from >= 0 else from)


## It is the day. Returns what happens.
static func ring(sim: NetworkSim) -> Array[Dictionary]:
	var zeb: Zeb = sim.firm.zeb
	var out: Array[Dictionary] = []
	zeb.ring_day = sim.firm.day
	if zeb.call.is_empty():
		ZebCall.begin(sim, zeb.next_id())
		if calls_first(str(zeb.call["id"])):
			out.append({"type": "zeb_rings", "day": sim.firm.day, "call": zeb.call["id"], "needs_player": true})
			return out
		out.append({"type": info(str(zeb.call["id"]))["wants"]["event"], "day": sim.firm.day, "call": zeb.call["id"], "needs_player": true})
		return out
	out.append({"type": "zeb_rings", "day": sim.firm.day, "call": zeb.call["id"], "needs_player": true})
	return out


## His next mail comes. The last one waits for nobody.
static func _writes(sim: NetworkSim) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	zeb.stage = ASKED if zeb.asked.size() < ASKS - 1 else NOT_NOW
	zeb.asked.append(sim.firm.day)
	zeb.said = []
	zeb.said_at = []
	return {"type": "zeb_mail", "day": sim.firm.day, "needs_player": true}


## What is on its way, for Firm._waiting().
static func waiting(firm: Firm) -> Array[Dictionary]:
	var zeb: Zeb = firm.zeb
	var out: Array[Dictionary] = []
	var words: Dictionary = file()["calendar"]
	out.append_array(ZebAlone.waiting(firm))
	out.append_array(ZebAway.waiting(firm))
	if first_day(firm) >= 0:
		out.append({"day": first_day(firm), "text": words["mail"]})
	elif lost_day(firm) > firm.day:
		# He writes that evening as well, so nothing later is said.
		out.append({"day": lost_day(firm), "text": words["lost"]})
	elif zeb.stage == NOT_NOW and zeb.asked.size() < ASKS:
		out.append({"day": maxi(firm.day + 1, again_day(zeb)), "text": words["mail"]})
	elif is_open() and zeb.stage == WORKS and str(zeb.call.get("state", "")) == WANTS:
		var waits: Dictionary = wants(firm)
		# A mail or a note is there to be read, so the day it came can be said. A call that nobody has answered cannot.
		if bool(waits["heard"]) or str(waits["how"]) != "call":
			out.append({"day": GameDate.add_working_days(firm.day, 1), "text": str(words["waits"]).format({"place": waits["place"], "date": GameDate.of(int(waits["day"]))["text"]}), "told": true, "unforeseen": true})
		else:
			out.append({"day": GameDate.add_working_days(firm.day, 1), "text": words["customer"]})
	elif firm.care.is_on() and not firm.care.is_done(firm.care.stage):
		# An unfinished autumn clinic evening holds Zeb's next call back until it is over.
		return out
	elif is_open() and zeb.is_last_to_come() and zeb.ring_day < 0:
		# Once the school is done it is settled when they come, also before the night. Until then it is the first working day after the quiet days: see new_day().
		var settled: int = last_day(firm)
		out.append({"day": settled if settled >= 0 else GameDate.add_working_days(maxi(firm.day, int(zeb.done[-1]["day"]) + int(value("quiet_at_most"))), 1), "text": words["customer"]})
	elif is_open() and zeb._waits_for_autumn():
		# -1 is one that waits for something else, and that is in the calendar itself.
		var its_day: int = next_evening(firm)
		if its_day > firm.day:
			out.append({"day": its_day, "text": words["customer" if zeb.next_id() == ZebSame.ID else "rings"]})
	elif is_open() and zeb.stage == WORKS and zeb.call.is_empty() and zeb.ring_day >= 0 and zeb.next_id() != "":
		# Nobody has called yet, so nobody knows of it.
		var its_day: int = next_evening(firm)
		if its_day >= 0:
			out.append({"day": its_day, "text": words["rings" if calls_first(zeb.next_id()) else "customer"]})
	elif is_open() and zeb.stage == WORKS and not zeb.call.is_empty() and zeb.ring_day > firm.day:
		out.append({"day": zeb.ring_day, "text": words["rings"], "told": true, "unforeseen": true})
	elif is_open() and zeb.stage == WORKS and not zeb.call.is_empty():
		out.append({"day": GameDate.add_working_days(firm.day, 1), "text": words["rings"], "told": true, "unforeseen": true})
	return out


# ---------------------------------------------------------------------------
# Money

## How many hours a month he does by himself once he has been talked through the last of the calls. None before that. With the `day` a month is
## added up, they are fewer in one with exams. With `zeb` too they are fewer while he only works two afternoons a week, and an exam then takes
## nothing more.
static func own_hours(for_deal: String, day: int = -1, zeb: Zeb = null) -> int:
	var key: String = "own_hours"
	if ZebAlone.has_fewer_hours(zeb, day):
		key = "mum_hours"
	elif day >= 0 and ZebDays.has_exams(day):
		key = "exam_hours"
	return int((value(key) as Dictionary)[for_deal])


## What he brought in a month that has been added up, less what he cost, as far as it is in its sum: a month from before his calls were
## counted holds only his pay.
static func part_of(month: Dictionary) -> int:
	var book: Dictionary = file()["book"]
	var signs: Array = [", Zeb, ", str(book["own"]).get_slice("{", 0), str(book["pay"]).get_slice("{", 0)]
	var out: int = 0
	for line: Dictionary in month["lines"]:
		if str(line["kind"]) in [Firm.IN, Firm.OUT] and signs.any(func(one: String) -> bool: return str(line["text"]).contains(one)):
			out += int(line["amount"])
	return out


## What is known of the next 25th: what customers owe for calls that have been done, less his pay for the hours he has worked. A call that
## has not been done is not counted on.
static func known_now(zeb: Zeb) -> int:
	if zeb.stage != WORKS:
		return 0
	var out: int = 0 if zeb.deal == "free" else -cost_of(zeb.worked)
	for one: Dictionary in zeb.owed:
		out += int(one["amount"])
		for part: Dictionary in one["parts"]:
			out += int(part["price"])
	return out


## The 25th: what the customers pay for his hours and the boxes, his pay, and the line that says that his server is free.
static func money(firm: Firm) -> Array[Dictionary]:
	var zeb: Zeb = firm.zeb
	var out: Array[Dictionary] = []
	if zeb.stage != WORKS or int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return out
	var book: Dictionary = file()["book"]
	var month: String = str(GameDate.of(firm.day)["month_name"])
	var comes_in: int = 0
	for one: Dictionary in zeb.owed:
		firm._write(int(one["amount"]), str(book["call"]).format({"place": info(str(one["id"]))["bill_name"], "hours": hours_text(int(one["halves"]))}), Firm.IN, str(book["work"]))
		for part: Dictionary in one["parts"]:
			firm._write(int(part["price"]), str(book["box_paid"]).format({"item": item(firm, str(part["item"]))["name"], "place": info(str(one["id"]))["bill_name"]}), Firm.ONCE)
		comes_in += int(one["amount"])
	var billed_calls: bool = comes_in > 0
	zeb.owed = []
	if zeb.done.size() >= summer().size() and int(zeb.done[summer().size() - 1]["day"]) < firm.day - int(value("own_after")) and not (zeb.deal == "free" and (billed_calls or ZebDays.out_since_last_bill(firm))):
		var halves: int = own_hours(zeb.deal, firm.day, zeb) * 2
		var line: String = "own_mum" if ZebAlone.has_fewer_hours(zeb, firm.day) else ("own_exams" if halves < own_hours(zeb.deal) * 2 else "own")
		zeb.worked += halves
		@warning_ignore("integer_division")
		var own: int = halves * int(value("sold")) / 2
		comes_in += own
		firm._write(own, str(book[line]).format({"month": month, "hours": hours_text(halves)}), Firm.IN, str(book["work"]))
	var pay: int = 0
	if zeb.deal != "free" and zeb.worked > 0:
		pay = cost_of(zeb.worked)
		firm._pay(pay, str(book["pay"]).format({"month": month, "hours": hours_text(zeb.worked)}), Firm.OUT)
	if zeb.has_free_server() and firm.day > zeb.since:
		firm._write(0, str(book["server"]).format({"month": month, "price": sums()["server"]}), Firm.OUT)
	if pay > 0 or comes_in > 0:
		out.append({"type": "zeb_paid", "day": firm.day, "in": comes_in, "out": pay, "hours": hours_text(zeb.worked)})
	zeb.worked = 0
	return out


## For a save: the places he has been to are there, and no others, and he is where he rings from.
static func fits(sim: NetworkSim) -> bool:
	var zeb: Zeb = sim.firm.zeb
	var been: Array = zeb.done.map(func(one: Dictionary) -> String: return str(one["id"]))
	if not zeb.call.is_empty():
		been.append(str(zeb.call["id"]))
	var there: Array = sim.known.filter(func(site: String) -> bool: return Sites.is_by_phone(sim, site) and not Standard.is_place(site) and site != ShopDay.SITE)
	if there.size() != been.size() or not been.all(func(site: String) -> bool: return there.has(site)):
		return false
	if not Array(there).all(func(site: String) -> bool: return sim.firm.lines.has(site)):
		return false
	var open: bool = str(zeb.call.get("state", "")) == OPEN
	return sim.people.has(WHO) == open and (not open or str(sim.people[WHO]) == str(zeb.call["id"])) and not Sites.is_by_phone(sim, str(sim.people[NetworkSim.PLAYER])) \
			and (zeb.stage != WORKS or zeb.ring_day >= 0 or zeb.done.size() >= summer().size() or zeb.is_last_to_come())


# ---------------------------------------------------------------------------

## The customers who have written to us about something: [{"id", "day", "replied": the minute it was answered or -1, "open": it can be
## answered}]. One from before they did has no day.
static func _asked_by_mail(zeb: Zeb) -> Array:
	var all: Array = zeb.done.duplicate()
	if not zeb.call.is_empty():
		all.append(zeb.call)
	return all.filter(func(one: Dictionary) -> bool: return not calls_first(str(one["id"])) and str(info(str(one["id"]))["wants"]["how"]) == "mail" and (one["told"] as Dictionary).has("asked")) \
			.map(func(one: Dictionary) -> Dictionary: return {"id": one["id"], "day": int(one["told"]["asked"]), "replied": int(str(one["told"].get("replied", "-1"))),
					"open": zeb.can_reply(str(one["id"]))})


## For the state.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var out: Dictionary = {"stage": zeb.stage, "deal": zeb.deal, "since": zeb.since, "mail": mail(zeb), "offers": offers(zeb), "said": filled(zeb.said), "said_at": zeb.said_at.duplicate(), "ring_day": zeb.ring_day, "rings": zeb.is_ringing(sim.firm), "lost": {},
			"from": "", "sent_to": "", "wants": wants(sim.firm), "mails": _asked_by_mail(zeb), "call": {}, "calls": [], "drawings": {}, "knows": zeb.knows.duplicate(), "worked": hours_text(zeb.worked), "costs": cost_of(zeb.worked) if zeb.deal != "free" else 0,
			"notes": zeb.notes.duplicate(), "mum": ZebAlone.mum_snapshot(sim.firm), "september_job": ZebAlone.september_job(sim.firm), "away": ZebAway.snapshot(sim)}
	if zeb.lost >= 0:
		var halves: int = ZebCall.agreed(zeb, str(order()[0]))
		@warning_ignore("integer_division")
		out["lost"] = {"day": zeb.lost, "hours": hours_text(halves), "amount": halves * int(value("sold")) / 2}
	if not zeb.call.is_empty():
		out["from"] = info(str(zeb.call["id"]))["place"]
		out["sent_to"] = info(str(zeb.call["id"])).get("sent_to", out["from"])
		if str(zeb.call["state"]) == OPEN:
			out["call"] = ZebCall.snapshot(sim)
		elif not (zeb.call["said"] as Array).is_empty() and not (zeb.call["told"] as Dictionary).has(ZebSlips.RAN):
			# How it went with the paper nobody knows before he has called.
			out["drawings"][zeb.call["id"]] = ZebCall.drawing(sim, str(zeb.call["id"]), zeb.call["told"], {}).merged({"paper": int(zeb.call["paper"]) != ZebCall.BUILT})
	for one: Dictionary in zeb.done:
		(out["calls"] as Array).append({"id": one["id"], "place": info(str(one["id"]))["place"], "who": info(str(one["id"]))["customer"], "day": one["day"], "hours": hours_text(int(one["halves"])),
				"billed": hours_text(int(one["billed"])), "amount": one["amount"], "parts": one["parts"], "tries": one["tries"]})
		out["drawings"][one["id"]] = ZebCall.kept_drawing(sim, str(one["id"]), one["told"])
	return out
