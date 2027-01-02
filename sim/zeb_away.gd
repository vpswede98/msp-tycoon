class_name ZebAway
extends RefCounted
## "Can I have the boy?": the day Zeb has an exam, a customer calls the firm and there is nobody to send. And what Zeb calls about when that customer has been helped.
##
## He is not on the phone from anywhere, so none of it is one of his calls in Zeb.order(). What has been done is kept in Zeb.boy and Zeb.form.
##
## The fault is on the city network's side: one branch of theirs is dead, with the driving school and the sewing machine shop on it. The days, the boxes
## and the minutes are in data/zeb_away.json. The words are under "away" in data/zeb_calls.json, and those of the calendar and the book in data/zeb.json.

const PATH := "res://data/zeb_away.json"

## How the day stands (Zeb.boy), and his call afterwards (Zeb.form), which is never OPEN.
const WAITS := "waits"  # it has a day
const RINGS := "rings"  # somebody is on the phone, and nobody has answered
const OPEN := "open"  # it has been answered, and Lars-Åke has not been told what is wrong
const DONE := "done"
const BOY_STATES: PackedStringArray = ["waits", "rings", "open", "done"]
const FORM_STATES: PackedStringArray = ["waits", "rings", "done"]

## What can have been asked on the phone ("asked"), and what a ping can have shown ("seen"): his router, another customer or the city network, and
## the neighbour on the same branch. Each of them once, in any order.
const ASKED: PackedStringArray = ["lamp", "box", "label", "city"]
const SEEN: PackedStringArray = ["him", "other", "neighbour"]
## What Lars-Åke is asked. The city network is another call.
const QUESTIONS: PackedStringArray = ["lamp", "box", "label"]
const CITY := "city"
const CITY_EARLY := "boy_city_early"  ## a key in the firm's own list: the city network has been called without the numbers
const CITY_ONE_BOX := "boy_city_one"   ## and with his box, before anybody knew that somebody else on the same line is gone too
const LAMP := "lamp"
const BOX := "box"
const LABEL := "label"
## The thing Zeb can have been told to write down that has the box and its branch in it: see ZebAlone.NOTES.
const OUTSIDE := "outside"
## The step of a ping that came to a dead line: see Walk.
const LINE_DOWN := "isp_line_down"

## Whether any of this comes: "open_zeb_e" in data/site_work.json. A test can say otherwise, as with Zeb.forced.
static var forced: int = -1


static func is_open() -> bool:
	return Zeb.is_open() and Zeb.is_autumn_open() \
			and (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_zeb_e", false)))


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words() -> Dictionary:
	return OutWork.read_file(Zeb.CALLS_PATH).get("away", {})


## What stands under these names in the words, one inside the other, or null.
static func _word(way: Array) -> Variant:
	var at: Variant = words()
	for key: String in way:
		at = (at as Dictionary).get(key, null) if at is Dictionary else null
	return at


## One line of them, with the numbers in it.
static func _text(firm: Firm, way: Array) -> String:
	var found: Variant = _word(way)
	return str(found).format(_numbers(firm)) if found is String else ""


## Several lines, or one that stands alone.
static func _lines(firm: Firm, way: Array) -> Array:
	var found: Variant = _word(way)
	var all: Array = found if found is Array else ([found] if found is String and found != "" else [])
	return all.map(func(line: String) -> String: return line.format(_numbers(firm)))


static func _said(firm: Firm, way: Array) -> String:
	return "\n".join(PackedStringArray(_lines(firm, way)))


## The numbers the words can have in them.
static func _numbers(firm: Firm) -> Dictionary:
	var boxes: Dictionary = value("boxes")
	var began: int = int(firm.zeb.boy.get("day", firm.day))
	var kept: Array = (Zeb.file()["write_down"] as Array).filter(func(one: Dictionary) -> bool: return firm.zeb.notes.has(one["id"])).map(func(one: Dictionary) -> String: return str(one["short"]))
	return {"one": kept[0] if kept.size() == 2 else "", "two": kept[1] if kept.size() == 2 else "", "out_day": GameDate.of(began)["text"], "back_day": GameDate.of(_mended_day(began))["text"], "ip": _address(firm, _customer()), "box": boxes[_customer()], "near_ip": _address(firm, _neighbour(firm)), "near_box": boxes[ZebAlone.BEFORE],
			"cost": Zeb.cost_of(int(value("trip_halves")))}


## The day the city network has mended it at the latest, when it went out on this one.
static func _mended_day(began: int) -> int:
	return GameDate.add_working_days(began, int(value("mends_after")))


## The name of a line that is another one when it is not the day it went out any more.
static func _by_day(firm: Firm, key: String) -> String:
	return key + "_later" if firm.day > int(firm.zeb.boy["day"]) else key


# ---------------------------------------------------------------------------
# Who is on the branch

static func _customer() -> String:
	return str(value("customer"))


## The neighbour as they are now: the shop is a place of its own each time Zeb has been there, and the last one counts.
static func _neighbour(firm: Firm) -> String:
	for site: String in value("neighbour"):
		if firm.lines.has(site):
			return site
	return ZebAlone.BEFORE


static func _address(firm: Firm, site: String) -> String:
	return str((firm.lines.get(site, {}) as Dictionary).get("ip", ""))


static func _is_on(firm: Firm) -> bool:
	return str(firm.zeb.boy.get("state", "")) in [RINGS, OPEN]


## Whether the line to this place is down at the city network. It is worked out each time and never kept in Firm.lines, which has no such state.
static func is_down(sim: NetworkSim, site: String) -> bool:
	return _is_on(sim.firm) and is_open() and (site == _customer() or (value("neighbour") as Array).has(site))


## The branch is dead from now on, or whole again. What the routers there have been given by the city network goes and comes with it.
static func _line_changes(sim: NetworkSim) -> void:
	sim._site_found = {}
	sim._settle()


## The box and its branch are known: Zeb wrote them down in the autumn, somebody has read the label aloud, or Zeb has been there and read it.
static func knows_box(firm: Firm) -> bool:
	return firm.zeb.notes.has(OUTSIDE) or (firm.zeb.boy.get("asked", []) as Array).has(LABEL)


# ---------------------------------------------------------------------------
# Days

## He works for us and has been to both of them, so they have us to call.
static func _is_ready(firm: Firm) -> bool:
	return is_open() and firm.zeb.stage == Zeb.WORKS and firm.zeb.done.size() >= Zeb.summer().size() and firm.lines.has(_customer())


## An ordinary day at his school.
static func _is_school_day(day: int) -> bool:
	return GameDate.is_working_day(day) and not ZebDays.is_holiday(day) and not (value("holidays") as Array).any(func(span: Array) -> bool: return SchoolWork._is_between(day, span))


static func _school_day_from(day: int) -> int:
	while not _is_school_day(day):
		day += 1
	return day


## The day of his exam when that is still to come, or else the first ordinary day at school. `from` counts too.
static func _first_from(from: int) -> int:
	for date: String in Zeb.value("exams"):
		if Zeb.day_named(date) >= from:
			return Zeb.day_named(date)
	return _school_day_from(from)


## The day Lars-Åke calls, as far as anybody can know, never before `from`.
static func _boy_day(firm: Firm, from: int) -> int:
	if firm.zeb.boy.is_empty():
		return _first_from(from)
	var day: int = int(firm.zeb.boy["day"])
	return day if day >= from else _school_day_from(from)


## The day Lars-Åke calls when that is still to come, or -1.
static func boy_day(firm: Firm) -> int:
	return _boy_day(firm, firm.day) if _is_ready(firm) and str(firm.zeb.boy.get("state", WAITS)) == WAITS else -1


## The day Zeb calls about his practice weeks. It has a date of its own, and it is never before Lars-Åke has been helped.
static func _form_day(firm: Firm, from: int) -> int:
	if not firm.zeb.form.is_empty():
		return GameDate.working_day_from(maxi(from, int(firm.zeb.form["day"])))
	var facts: Dictionary = value("form")
	var after: int = int(firm.zeb.boy["day"]) if str(firm.zeb.boy.get("state", "")) in [OPEN, DONE] else _boy_day(firm, from)
	return GameDate.working_day_from(maxi(from, maxi(Zeb.day_named(str(facts["date"])), GameDate.add_working_days(after, int(facts["after"])))))


## An evening for the clinic that is not finished comes first, as in Zeb.is_held_back(). The lamp in our window does not: it can hang there for a week
## without being done, and these two days have been told long before.
static func _is_care_first(firm: Firm) -> bool:
	return firm.care.is_on() and firm.care.stage != Care.LAMP and not firm.care.is_done(firm.care.stage)


## The days that are spoken for by these two and still lie ahead, today included, so that nothing else is planned on them.
static func dated_days(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	if not _is_ready(firm):
		return out
	if str(firm.zeb.boy.get("state", "")) != DONE:
		out.append(_boy_day(firm, firm.day))
	if str(firm.zeb.form.get("state", "")) != DONE:
		out.append(_form_day(firm, firm.day))
	return out


## Something else already has this day, or the phone.
static func _is_taken(sim: NetworkSim) -> bool:
	return SchoolWork.is_lesson_day(sim) or _is_care_first(sim.firm) or ZebAlone.is_calling(sim.firm) or ZebAlone._is_monday(sim.firm) or Zeb.customer_calls(sim.firm)


## One of the two is on the phone and nobody has answered, so nothing else begins.
static func takes_day(firm: Firm) -> bool:
	return is_open() and RINGS in [str(firm.zeb.boy.get("state", "")), str(firm.zeb.form.get("state", ""))]


## What the morning brings.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var out: Array[Dictionary] = []
	if not _is_ready(firm):
		return out
	if firm.zeb.boy.is_empty():
		firm.zeb.boy = {"state": WAITS, "day": _boy_day(firm, firm.day), "asked": [], "seen": [], "sent": false}
	var boy: Dictionary = firm.zeb.boy
	match str(boy["state"]):
		WAITS, RINGS:
			if firm.day >= int(boy["day"]):
				_lars_ake_calls(sim, out)
		OPEN:
			# Others on the branch have called the city network by now, and it has been mended.
			if firm.day >= _mended_day(int(boy["day"])):
				_end(sim)
				out.append({"type": "boy_mended", "day": firm.day})
	if str(boy["state"]) == DONE and out.is_empty():
		_zeb_calls(sim, out)
	return out


## It is ten in the morning, and the player has the day off. Whoever did not answer him the last time is called again, on a day Zeb is at school.
static func _lars_ake_calls(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var boy: Dictionary = firm.zeb.boy
	var was_down: bool = _is_on(firm)
	if _is_taken(sim) or not (ZebDays.is_exam(firm.day) or _is_school_day(firm.day)):
		boy["state"] = WAITS
		boy["day"] = _school_day_from(firm.day + 1)
		if was_down:
			_line_changes(sim)
		return
	boy["state"] = RINGS
	boy["day"] = firm.day
	firm.clock = GameDate.minutes_of(str(value("starts")))
	_line_changes(sim)
	out.append({"type": "boy_rings", "day": firm.day, "exam": ZebDays.is_exam(firm.day), "needs_player": true})


static func _zeb_calls(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if firm.zeb.form.is_empty():
		firm.zeb.form = {"state": WAITS, "day": _form_day(firm, firm.day)}
	var form: Dictionary = firm.zeb.form
	if str(form["state"]) == DONE or firm.day < int(form["day"]):
		return
	if _is_taken(sim) or not GameDate.is_working_day(firm.day):
		form["state"] = WAITS
		form["day"] = GameDate.add_working_days(firm.day, 1)
		return
	var latest: int = Zeb.day_named(str(value("form")["date"])) + FullDays.value("small_waits")
	if firm.day < latest and (FullDays.has_company(firm, latest + 1) or Zeb.is_due(sim) or Care.next_stage(firm) != "" and Care.is_day_for(firm, Care.next_stage(firm))):
		return  # he calls when something else has been done that day: see FullDays
	out.append_array(ring_form(firm))


## Lars-Åke has been helped, and it is the day for it.
static func is_form_due(sim: NetworkSim) -> bool:
	var firm: Firm = sim.firm
	return _is_ready(firm) and str(firm.zeb.boy.get("state", "")) == DONE and str(firm.zeb.form.get("state", WAITS)) == WAITS and firm.day >= _form_day(firm, firm.day) and not _is_taken(sim)


static func ring_form(firm: Firm) -> Array[Dictionary]:
	firm.zeb.form = {"state": RINGS, "day": firm.day}
	return [{"type": "boy_form", "day": firm.day, "needs_player": true}]


## What is on its way, for Firm._waiting(). Both are there from the day he works for us and knows his job, so that the story does not end before them.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _is_ready(firm):
		return out
	var from: int = firm.day + 1
	var held: bool = _is_care_first(firm)
	var words_of: Dictionary = Zeb.file()["calendar"]
	match str(firm.zeb.boy.get("state", "")):
		"", WAITS:
			var day: int = _boy_day(firm, from)
			# While an evening is not finished neither of the two begins, so nobody is brought back for a day that brings nothing.
			if not held:
				if day - firm.day <= int(value("told_from")):
					# The day off is known. What it brings is not.
					out.append({"day": day, "text": words_of["boy" if ZebDays.is_exam(day) else "boy_school"], "told": true})
				else:
					out.append({"day": day, "text": words_of["customer"]})
		RINGS:
			out.append({"day": _school_day_from(from), "text": words_of["boy_school"], "told": true})
		OPEN:
			out.append({"day": GameDate.add_working_days(firm.day, 1), "text": words_of["boy_open"], "told": true, "unforeseen": true})
	match str(firm.zeb.form.get("state", "")):
		"", WAITS:
			var day: int = _form_day(firm, from)
			if not held:
				out.append({"day": day, "text": words_of["form"]})
				if FullDays.has_company(firm):
					out[-1]["then"] = -1
		RINGS:
			out.append({"day": GameDate.add_working_days(firm.day, 1), "text": words_of["form"], "told": true, "unforeseen": true})
	return out


# ---------------------------------------------------------------------------
# What the player does

## For all of it while the switch is off.
static func not_open(sim: NetworkSim) -> Dictionary:
	return Care.not_yet(sim)


static func _spend(sim: NetworkSim, on: String) -> void:
	sim.firm.clock += int((value("minutes") as Dictionary)[on])


## Write down something in "asked" or "seen", once.
static func _note(firm: Firm, list: String, what: String) -> void:
	if not (firm.zeb.boy[list] as Array).has(what):
		(firm.zeb.boy[list] as Array).append(what)


## Lars-Åke has been answered, and has not been told what is wrong.
static func _is_helping(firm: Firm) -> bool:
	return str(firm.zeb.boy.get("state", "")) == OPEN


static func _check_helping(sim: NetworkSim) -> Dictionary:
	if not is_open():
		return not_open(sim)
	return NetCommand.accept() if _is_helping(sim.firm) else NetCommand.refuse("NO_CALL", sim.error_text("BOY_NO_CALL"))


static func check_answer(sim: NetworkSim) -> Dictionary:
	if not is_open():
		return not_open(sim)
	return NetCommand.accept() if str(sim.firm.zeb.boy.get("state", "")) == RINGS else NetCommand.refuse("NOT_RINGING", sim.error_text("ZEB_NOT_RINGING"))


static func answer(sim: NetworkSim) -> Dictionary:
	sim.firm.zeb.boy["state"] = OPEN
	_spend(sim, "answer")
	return {"text": _said(sim.firm, ["boy", "goes_on"])}


static func check_ask(sim: NetworkSim, what: String) -> Dictionary:
	var verdict: Dictionary = _check_helping(sim)
	if bool(verdict["ok"]) and not QUESTIONS.has(what):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("BOY_CANNOT_ASK"), "ask")
	return verdict


static func ask(sim: NetworkSim, what: String) -> Dictionary:
	_note(sim.firm, "asked", what)
	_spend(sim, what)
	return {"ask": what, "text": _said(sim.firm, ["boy", "asks", what, "answer"])}


static func check_city(sim: NetworkSim) -> Dictionary:
	var verdict: Dictionary = _check_helping(sim)
	if bool(verdict["ok"]) and _has_city(sim.firm):
		return NetCommand.refuse("ALREADY", _text(sim.firm, ["boy", "city", _by_day(sim.firm, "again")]))
	return verdict


static func _has_city(firm: Firm) -> bool:
	return (firm.zeb.boy["asked"] as Array).has(CITY)


## What the city network wants to hear: a box of theirs, and that somebody else on the branch is silent too.
static func _can_report(firm: Firm) -> bool:
	return knows_box(firm) and (firm.zeb.boy["seen"] as Array).has("neighbour")


## The city network looks at the branch when it is given a box on it, either of the two, and the neighbour has been tried. "found" says whether it has.
static func call_city(sim: NetworkSim, box: String) -> Dictionary:
	var is_theirs: bool = (value("boxes") as Dictionary).values().has(box.to_upper().replace(" ", ""))
	var found: bool = is_theirs and (sim.firm.zeb.boy["seen"] as Array).has("neighbour")
	# Whoever calls once more hears what is missing by now, and not the same words again.
	var one_box: bool = knows_box(sim.firm)
	var key: String = CITY_ONE_BOX if one_box else CITY_EARLY
	var early: String = ("one_box" if one_box else "early") + ("_again" if sim.firm.has_seen(key) else "")
	if found:
		_note(sim.firm, "asked", CITY)
	else:
		sim.firm.note_seen(key)
	_spend(sim, "city" if found else "city_early")
	return {"found": found, "called": _text(sim.firm, ["boy", "city", "called"]), "who": _text(sim.firm, ["boy", "city", "who"]), "text": _said(sim.firm, ["boy", "city", _by_day(sim.firm, "answer") if found else early])}


static func check_tell(sim: NetworkSim) -> Dictionary:
	var verdict: Dictionary = _check_helping(sim)
	if bool(verdict["ok"]) and not _has_city(sim.firm):
		return NetCommand.refuse("NOT_KNOWN", sim.error_text("BOY_NOT_KNOWN"))
	return verdict


## He is told that it is not ours, and when it is mended. There is no bill.
static func tell(sim: NetworkSim) -> Dictionary:
	_spend(sim, "tell")
	_end(sim)
	return {"result": "not_ours", "amount": 0, "you": _text(sim.firm, ["boy", "tell", _by_day(sim.firm, "you")]),
			"text": "\n".join(PackedStringArray(_lines(sim.firm, ["boy", "tell", "answer_sent" if bool(sim.firm.zeb.boy["sent"]) else "answer"]) + _lines(sim.firm, ["boy", "tell", "bye"])))}


static func _end(sim: NetworkSim) -> void:
	sim.firm.zeb.boy["state"] = DONE
	_line_changes(sim)


## Nobody takes him out of school, and his phone is off there.
static func _is_at_school(firm: Firm) -> bool:
	return (ZebDays.is_exam(firm.day) or _is_school_day(firm.day)) and firm.clock < GameDate.minutes_of(str(Zeb.value("school_out")))


static func check_send(sim: NetworkSim) -> Dictionary:
	var verdict: Dictionary = _check_helping(sim)
	if not bool(verdict["ok"]):
		return verdict
	var firm: Firm = sim.firm
	if bool(firm.zeb.boy["sent"]):
		return NetCommand.refuse("ALREADY", sim.error_text("BOY_SENT"))
	if _is_at_school(firm):
		return NetCommand.refuse("AT_SCHOOL", _text(firm, ["boy", "zeb", "off" if ZebDays.is_exam(firm.day) else "off_school"]))
	if str(firm.zeb.call.get("state", "")) == Zeb.OPEN:
		return NetCommand.refuse("BUSY", sim.error_text("BOY_BUSY"))
	if not ZebDays.is_exam(firm.day) and ZebAlone.keeps_him_home(firm, firm.day):
		return NetCommand.refuse("AT_HOME", sim.error_text("BOY_AT_HOME"))
	return verdict


## He goes there and sees what Lars-Åke could have read aloud. The hour is ours to pay.
static func send(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var halves: int = int(value("trip_halves"))
	firm.zeb.boy["sent"] = true
	for what: String in QUESTIONS:
		_note(firm, "asked", what)
	ZebDays.note_hours(firm, halves)
	_spend(sim, "trip")
	# His pay is drawn on the 25th with the rest. The line is there so that the book says where the hour went.
	firm._write(0, str(Zeb.file()["book"]["boy_trip"]).format({"place": _text(firm, ["boy", "place"]), "hours": Zeb.hours_text(halves)}), Firm.OUT)
	var is_paid: bool = firm.zeb.deal != "free"
	var said: Array = _lines(firm, ["boy", "zeb", "answer" if ZebDays.is_exam(firm.day) else "answer_school"]) + _lines(firm, ["boy", "zeb", "lines"])
	return {"cost": Zeb.cost_of(halves) if is_paid else 0, "amount": 0, "text": "\n".join(PackedStringArray(said)), "jocke": _text(firm, ["boy", "zeb", "jocke_known" if _has_city(firm) else "jocke"]) if is_paid else ""}


static func check_form(sim: NetworkSim) -> Dictionary:
	if not is_open():
		return not_open(sim)
	return NetCommand.accept() if str(sim.firm.zeb.form.get("state", "")) == RINGS else NetCommand.refuse("NOT_RINGING", sim.error_text("ZEB_NOT_RINGING"))


static func answer_form(sim: NetworkSim) -> Dictionary:
	sim.firm.zeb.form["state"] = DONE
	_spend(sim, "form")
	return {"text": _said(sim.firm, ["form", "answer"])}


## What a ping has shown, for PingCommand. Only what came to the dead line counts, and an answer from somebody else out there: a ping that never left
## our own network says nothing of anybody.
static func note_ping(sim: NetworkSim, result: Dictionary) -> void:
	if not is_open() or not _is_helping(sim.firm):
		return
	var target: String = str(result["target"])
	var forward: Array = result["forward"]
	if str(result["code"]) == "OK":
		if bool(result["internet"]) and not IspLines.own_addresses(sim).has(Ip.parse(target)):
			_note(sim.firm, "seen", "other")
		return
	if forward.is_empty() or str((forward[-1] as Dictionary)["key"]) != LINE_DOWN:
		return
	if target == _address(sim.firm, _customer()):
		_note(sim.firm, "seen", "him")
	elif (value("neighbour") as Array).any(func(site: String) -> bool: return target == _address(sim.firm, site)):
		_note(sim.firm, "seen", "neighbour")


# ---------------------------------------------------------------------------

## For the state: {"boy", "form"}, each of them {} before its day. {} when there is nothing of it to show.
static func snapshot(sim: NetworkSim) -> Dictionary:
	if not is_open():
		return {}
	var out: Dictionary = {"boy": _boy_snapshot(sim), "form": _form_snapshot(sim.firm)}
	return out if not (out["boy"] as Dictionary).is_empty() or not (out["form"] as Dictionary).is_empty() else {}


## "lines" is what he says when he is picked up, and "again" to whoever comes back to him. "answer" is what the player says to the first of them.
## "asks", "city", "tell" and "send" are what can be said now, and a "button" says whom one calls for it. "folder" is there when the box is known, with the neighbour on its branch, and
## "folder_text" is what the folder says of him.
static func _boy_snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var out: Dictionary = firm.zeb.boy.duplicate(true)
	if out.is_empty() or str(out["state"]) == WAITS:
		return {}
	var helping: bool = _is_helping(firm)
	var is_over: bool = str(out["state"]) == DONE
	var is_exam: bool = ZebDays.is_exam(int(out["day"]))
	var boxes: Dictionary = value("boxes")
	out.merge({
		"who": _text(firm, ["boy", "who"]), "title": _text(firm, ["boy", "who"]), "called": _text(firm, ["boy", "called"]),
		"lines": [] if is_over else _lines(firm, ["boy", "again" if helping else "lines"]), "answer": _text(firm, ["boy", "answer" if is_exam else "answer_school"]) if not helping and not is_over else "",
		"exam": is_exam, "at_school": _is_at_school(firm), "until": Zeb.value("school_out"),
		"asks": [], "city": [], "tell": "", "send": "", "send_button": "", "call_back": _text(firm, ["boy", "call_back"]) if helping else "", "folder": {}, "folder_text": _text(firm, ["boy", "folder", "outside" if knows_box(firm) else "nothing"]),
		"result": _text(firm, ["boy", "not_ours"]) if is_over else "", "later": _text(firm, ["boy", "later"]) if is_over else "",
	})
	if knows_box(firm):
		out["folder"] = {_customer(): {"address": _address(firm, _customer()), "box": boxes[_customer()]}, ZebAlone.BEFORE: {"address": _address(firm, _neighbour(firm)), "box": boxes[ZebAlone.BEFORE]}}
	if not helping:
		return out
	var asked: Array = out["asked"]
	for id: String in QUESTIONS:
		# Whoever has read its lamps or its label aloud has found the box.
		if not asked.has(id) and not (id == BOX and (asked.has(LAMP) or asked.has(LABEL))):
			(out["asks"] as Array).append({"id": id, "text": _text(firm, ["boy", "asks", id, "you"])})
	if _has_city(firm):
		out["tell"] = _text(firm, ["boy", "tell", "button"])
	else:
		var can: bool = _can_report(firm)
		var one_box: bool = knows_box(firm)
		# Once they have said what they need there is no reason to call them before something more is known.
		if can or not firm.has_seen(CITY_ONE_BOX if one_box else CITY_EARLY):
			(out["city"] as Array).append({"box": boxes[_customer()] if can else "", "text": _text(firm, ["boy", "city", "you" if can else "one_box_you" if one_box else "early_you"]),
					"button": _text(firm, ["boy", "city", "button" if can else "early_button"])})
	# While he is at school it can be tried, and then his phone is off. In all other cases it is only there when it can be done,
	# and once the city network has found it there is nothing left for him to look at.
	if not _has_city(firm) and str(check_send(sim)["code"]) in ["OK", "AT_SCHOOL"]:
		out["send"] = _text(firm, ["boy", "zeb", "you"])
		out["send_button"] = _text(firm, ["boy", "zeb", "button"])
	return out


## "shop" is there once he has told about it: whose network he drew by himself, for the folder. "folder_text" goes with it.
static func _form_snapshot(firm: Firm) -> Dictionary:
	var out: Dictionary = firm.zeb.form.duplicate()
	if out.is_empty() or str(out["state"]) == WAITS:
		return {}
	var is_over: bool = str(out["state"]) == DONE
	var lines: Array = _lines(firm, ["form", "lines"]) + (_lines(firm, ["form", "notes"]) if not firm.zeb.notes.is_empty() else []) + _lines(firm, ["form", "school"])
	out.merge({"who": _text(firm, ["form", "who"]), "title": _text(firm, ["form", "who"]), "lines": [] if is_over else lines, "answer": "" if is_over else _text(firm, ["form", "you"]),
			"shop": {}, "folder_text": _text(firm, ["form", "folder"]) if is_over else ""})
	if is_over:
		out["shop"] = (_word(["form", "shop"]) as Dictionary).merged({"date": str(GameDate.of(int(out["day"]))["text"])})
	return out


# ---------------------------------------------------------------------------

## Whether what a save has in Zeb.boy and Zeb.form can be used, whether this is open or not. Whole numbers have to be int already: see ClinicJob.whole().
static func check_save(boy: Variant, form: Variant) -> bool:
	return _is_boy(boy) and _is_form(form)


static func _is_boy(boy: Variant) -> bool:
	if boy is Dictionary and (boy as Dictionary).is_empty():
		return true
	return Care._same_shape(boy, {"state": "", "day": 0, "asked": [], "seen": [], "sent": false}) and BOY_STATES.has(str(boy["state"])) and int(boy["day"]) >= 0 \
			and _are_steps(boy["asked"], ASKED) and _are_steps(boy["seen"], SEEN)


static func _is_form(form: Variant) -> bool:
	if form is Dictionary and (form as Dictionary).is_empty():
		return true
	return Care._same_shape(form, {"state": "", "day": 0}) and FORM_STATES.has(str(form["state"])) and int(form["day"]) >= 0


static func _are_steps(steps: Array, known: PackedStringArray) -> bool:
	return steps.all(func(one: Variant) -> bool: return one is String and known.has(one) and steps.count(one) == 1)
