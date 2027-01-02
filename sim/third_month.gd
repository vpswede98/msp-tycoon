class_name ThirdMonth
extends RefCounted
## What comes after the letter of the spring: the 25th that ends it, and until then one small thing on each 25th that did not. On the 25th when the three months that count
## are there, Barbro comes in with a cable that has lost its clip. Nobody is paid for that and nothing is learnt from it: it is an ordinary Saturday.
##
## Whoever never gets three such months, or has nobody big, gets there all the same: at the latest "last_after" months after the first 25th.
## The state is SpringJob.third, empty until then and then not in a save either:
## {"stage", "day", "tries", "worked", "calls": [{"who", "day", "heard", "answer", "paid"}]}.

const NONE := ""
const HERE := "here"                 ## she stands in the office
const COUNTER := "counter"           ## and her computer on the counter
const AWAY := "away"                 ## she was told to come back, or nobody was there
const OVER := "over"
const STAGES: PackedStringArray = ["", "here", "counter", "away", "over"]
const WHO := "barbro"
const PC := "b_pc"
const YES := "yes"
const NO := "no"
const STEPS: PackedStringArray = ["last_page", "last_door", "last_here", "last_cable", "last_no", "last_pull", "last_give"]


static func blank() -> Dictionary:
	return {"stage": NONE, "day": -1, "tries": 0, "worked": false, "calls": []}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.third


static func value(key: String) -> Variant:
	return (SpringMoney.value("third") as Dictionary)[key]


static func words(part: String) -> Variant:
	return (SpringMoney.words("third") as Dictionary)[part]


static func _begin(firm: Firm) -> Dictionary:
	if of(firm).is_empty():
		firm.spring.third = blank()
	return of(firm)


static func is_over(firm: Firm) -> bool:
	return str(of(firm).get("stage", NONE)) == OVER


# ---------------------------------------------------------------------------
# The days

## How many times the month has been added up from the letter to this day, that day too.
static func _months_since(firm: Firm, day: int) -> int:
	var out: int = 0
	var at: int = OutWork._bill_day_from(firm, int(OtherOne.of(firm)["day"]) + 1)
	while at <= day:
		out += 1
		at = OutWork._bill_day_from(firm, at + 1)
	return out


## Whether the next 25th would be the one that ends it, as far as can be known before it.
static func _is_expected(firm: Firm, bill: int) -> bool:
	if OwnPay.is_done(firm) or not OwnPay.can_choose(firm) or _months_since(firm, bill) > int(value("last_after")):
		return true
	return str(OwnPay.of(firm)["answer"]) == OwnPay.YES and OwnPay.counted(OwnPay.of(firm)) + 1 >= OwnPay.needed()


static func _is_due(firm: Firm) -> bool:
	if not SpringMoney._is_bill_day(firm) or not OtherOne.is_over(firm) or firm.day <= int(OtherOne.of(firm)["day"]):
		return false
	return OwnPay.is_done(firm) or not OwnPay.can_choose(firm) or _months_since(firm, firm.day) > int(value("last_after"))


## The day of the next call, or -1. A call is no reason to come in by itself, so it comes on the evening the page of the month is read: one a month, from the first
## 25th after the letter. When something else is wrong that evening it comes on the first working day after it.
static func next_call(firm: Firm, from: int) -> int:
	var calls: Array = of(firm).get("calls", [])
	if calls.size() >= (value("calls") as Array).size():
		return -1
	var bill: int = OutWork._bill_day_from(firm, int(OtherOne.of(firm)["day"]) + 1)
	for one: Dictionary in calls:
		bill = OutWork._bill_day_from(firm, maxi(bill, int(one["day"])) + 1)
	if bill > firm.day and _is_expected(firm, bill):
		return -1
	return bill if bill >= from else GameDate.working_day_from(from)


static func open_call(firm: Firm) -> Dictionary:
	var calls: Array = of(firm).get("calls", [])
	return calls[-1] if not calls.is_empty() and str(calls[-1]["answer"]) == "" else {}


static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not OtherOne.is_over(firm) or is_over(firm):
		return out
	var texts: Dictionary = words("calendar")
	match str(of(firm).get("stage", NONE)):
		HERE, COUNTER, AWAY:
			return [{"day": firm.day + 7 if int(of(firm)["day"]) <= firm.day else int(of(firm)["day"]), "text": str(texts["barbro" if knows_her(firm.clinic.heard) else "lady"]), "told": true}]
	var bill: int = OutWork._bill_day_from(firm, firm.day + 1)
	out.append({"day": bill, "text": str(texts["month"]), "told": true})
	if not _is_expected(firm, bill):
		out[0]["then"] = -1
	if not open_call(firm).is_empty():
		out.append({"day": GameDate.working_day_from(firm.day + 1), "text": str(texts["call"]), "unforeseen": true})
		if _is_last_try(firm):
			out[-1]["then"] = -1  # nobody calls that day, so it is no evening of its own
	elif next_call(firm, firm.day + 1) >= 0:
		out.append({"day": next_call(firm, firm.day + 1), "text": str(texts["call"]), "unforeseen": true})
	return out


static func _is_last_try(firm: Firm) -> bool:
	return int(of(firm)["tries"]) + 1 >= int(OtherOne.value("evenings"))


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	_jobs_done(firm, out)
	if not OtherOne.is_over(firm) or is_over(firm):
		return
	var stage: String = str(of(firm).get("stage", NONE))
	if stage != NONE:
		_comes_back(sim, stage, out)
		return
	if _is_due(firm):
		_begin(firm).merge({"stage": HERE, "day": firm.day, "tries": 1}, true)
		out.append(SpringDays._event(firm, "last_visit" if knows_her(firm.clinic.heard) else "last_visit_new"))
		return
	if not open_call(firm).is_empty():
		if GameDate.is_working_day(firm.day):
			open_call(firm)["day"] = firm.day
			var is_late: bool = _is_last_try(firm)
			of(firm)["tries"] = int(of(firm)["tries"]) + 1
			if is_late:
				open_call(firm)["answer"] = NO
			else:
				out.append(_calls_event(firm))
	elif next_call(firm, firm.day) == firm.day and OtherOne.is_time(sim, next_call(firm, 0)):
		var its: Dictionary = _begin(firm)
		its["tries"] = 0
		(its["calls"] as Array).append({"who": str((value("calls") as Array)[(its["calls"] as Array).size()]["who"]), "day": firm.day, "heard": false, "answer": "", "paid": false})
		out.append(_calls_event(firm))


static func _calls_event(firm: Firm) -> Dictionary:
	return SpringDays._event(firm, "spring_work_call").merged({"for": words("calls")[open_call(firm)["who"]]["name"]})


## She was not seen to that day. A week later she is here again, twice at the most.
static func _comes_back(sim: NetworkSim, stage: String, out: Array[Dictionary]) -> void:
	var its: Dictionary = of(sim.firm)
	if stage in [HERE, COUNTER]:
		_take_away(sim)
		its["stage"] = AWAY
		its["day"] = int(its["day"]) + 7 if int(its["day"]) < sim.firm.day else int(its["day"])
		if int(its["tries"]) >= int(value("visits")):
			its["stage"] = OVER
			return
	if sim.firm.day == int(its["day"]):
		its.merge({"stage": HERE, "tries": int(its["tries"]) + 1}, true)
		out.append(SpringDays._event(sim.firm, "last_visit_back" if knows_her(sim.firm.clinic.heard) else "last_visit_again"))


static func is_today(firm: Firm) -> bool:
	return str(of(firm).get("stage", NONE)) in [HERE, COUNTER] and int(of(firm)["day"]) == firm.day


# ---------------------------------------------------------------------------
# A few hours of work, on the telephone

static func calls(firm: Firm) -> Dictionary:
	var one: Dictionary = open_call(firm)
	if one.is_empty():
		return {}
	return {one["who"]: ["work_yes", "work_no"] if bool(one["heard"]) else [""]}


static func has(firm: Firm, who: String) -> bool:
	return calls(firm).has(who)


static func caller(its: Dictionary) -> String:
	var all: Array = its.get("calls", [])
	return str(all[-1]["who"]) if not all.is_empty() and str(all[-1]["answer"]) == "" and not bool(all[-1]["heard"]) else ""


## In the state: somebody has called about a few hours, and has no answer yet.
static func is_calling(its: Dictionary) -> bool:
	var all: Array = (its.get("third", {}) as Dictionary).get("calls", [])
	return not all.is_empty() and str(all[-1]["answer"]) == ""


static func says_on_phone(who: String, line: String) -> String:
	return str(words("calls")[who][line.trim_prefix("work_")]["say"])


static func hear(firm: Firm, who: String, line: String) -> Dictionary:
	var one: Dictionary = open_call(firm)
	var texts: Dictionary = words("calls")[who]
	if line == "":
		one["heard"] = true
		return {"text": str(texts["asks"]).format({"kr": SchoolWork.kr(_pay_of(who))}), "topic": "work"}
	one["answer"] = line.trim_prefix("work_")
	of(firm)["tries"] = 0
	return {"text": str(texts[one["answer"]]["answer"]), "topic": line}


static func _pay_of(who: String) -> int:
	for one: Dictionary in value("calls"):
		if str(one["who"]) == who:
			return int(one["kr"])
	return 0


## A few days after the yes it is done and paid, and told by whoever went. The player has nobody to tell. Nobody comes in for it.
static func _jobs_done(firm: Firm, out: Array[Dictionary]) -> void:
	for one: Dictionary in of(firm).get("calls", []) as Array:
		if str(one["answer"]) != YES or bool(one["paid"]) or firm.day < GameDate.add_working_days(int(one["day"]), int(value("done_after"))):
			continue
		one["paid"] = true
		var texts: Dictionary = words("calls")[one["who"]]
		var kr: int = _pay_of(str(one["who"]))
		firm._write(kr, str(texts["book"]), Firm.IN, str((Staff.file()["book"] as Dictionary)["work"]))
		out.append({"type": "work_done", "day": firm.day, "amount": kr, "said": texts["done"][firm.staff.hired if firm.staff.works_here() else ""]})


# ---------------------------------------------------------------------------
# Barbro, for WalkIn

static func _shown(state: Dictionary) -> Dictionary:
	return GuideSpring.of(state).get("third", {}) as Dictionary


static func is_there(state: Dictionary) -> bool:
	var its: Dictionary = _shown(state)
	return str(its.get("stage", NONE)) in [HERE, COUNTER] and int(its["day"]) == int(state["firm"]["day"])


static func topic(state: Dictionary) -> String:
	var its: Dictionary = _shown(state)
	if str(its["stage"]) == HERE:
		if not _has_heard(state, "last_"):
			return "last_known" if _has_heard(state, "first") else "last_first"
		return "last_back" if int(its["tries"]) > 1 and not _has_heard(state, "last_back") else "last_again"
	if bool(its["worked"]):
		return "last_works" if WalkIn._is_plugged(state) else "last_out"
	return "last_not_yet" if WalkIn._is_plugged(state) else "last_no_cable"


static func _has_heard(state: Dictionary, what: String) -> bool:
	return (state["firm"]["clinic"]["heard"] as Array).any(func(one: String) -> bool: return one.begins_with(WHO + "/" + what))


## She says her name the first time she speaks, in May or on the last 25th. Until then she is a lady with a shopping trolley.
static func knows_her(heard: Array) -> bool:
	return heard.any(func(one: String) -> bool: return one.begins_with(WHO + "/"))


static func says(state: Dictionary) -> Array[String]:
	var its: Dictionary = _shown(state)
	if str(its["stage"]) == HERE:
		return ["last_yes", "last_later"]
	if not bool(its["worked"]):
		return ["last_try"] as Array[String] if WalkIn._is_plugged(state) else [] as Array[String]
	return [] as Array[String] if WalkIn._is_plugged(state) else ["last_nothing", "last_twenty"] as Array[String]


static func note_talk(sim: NetworkSim, line: String) -> void:
	var its: Dictionary = of(sim.firm)
	match line:
		"last_yes":
			its["stage"] = COUNTER
			var machine: NetworkSim.SimDevice = sim.dev(PC)
			machine.present = true
			machine.auto = true      # her grandson has put that right by now
			sim._settle()
		"last_later":
			its["stage"] = AWAY
			its["day"] = sim.firm.day + 7
			if int(its["tries"]) >= int(value("visits")):
				its["stage"] = OVER
		"last_try", "last_nothing", "last_twenty":
			_take_away(sim)
			its["stage"] = OVER
			if line == "last_twenty":
				sim.firm._write(int(value("cable_kr")), str(words("book")), Firm.ONCE)


static func _take_away(sim: NetworkSim) -> void:
	if sim.dev(PC).present:
		WalkIn._take_away(sim)


## After every command: once her computer has been on the internet with our cable, it is known what was wrong.
static func look(sim: NetworkSim) -> void:
	var its: Dictionary = of(sim.firm)
	if str(its.get("stage", NONE)) == COUNTER and not bool(its["worked"]) and OutWork.gets_out(sim, PC):
		its["worked"] = true


static func step(state: Dictionary, is_office: bool) -> String:
	if not is_there(state):
		return ""
	if not is_office:
		return "last_page" if OwnPay.is_page_new(state) else "last_door"
	var its: Dictionary = _shown(state)
	if str(its["stage"]) == HERE:
		return "last_here"
	if bool(its["worked"]):
		return "last_pull" if WalkIn._is_plugged(state) else "last_give"
	return "last_no" if WalkIn._is_plugged(state) else "last_cable"


## The other versions of what Jocke says at a step. On the way to her, the first time she is there: whether he can still call it a hobby. It is on her day, so it brings nobody in.
static func versions(state: Dictionary, step_id: String) -> Array[String]:
	if step_id == "last_here" and knows_her(state["firm"]["clinic"]["heard"]):
		return ["her_name_"]
	if step_id != "last_door" or int(_shown(state)["tries"]) != 1 or _has_heard(state, "last_"):
		return []
	var pay: Dictionary = GuideSpring.of(state).get("pay", {})
	return ["nobody_big_" if pay.is_empty() else "three_months_" if int(pay["third"]) >= 0 else "not_three_"]


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"last_page":
			return {"kind": "thing", "thing": "cashbook"}
		"last_door":
			return {"kind": "map", "place": OutWork.OFFICE}
		"last_cable":
			return {"kind": "cable", "from": [PC + "/eth0"], "to": Guide.free_ports(state, OutWork.OFFICE_ROUTER, NetworkSim.WAN), "to_group": true, "pull": false}
		"last_no", "last_pull":
			return {"kind": "device", "device": PC}
	return {"kind": "person", "who": WHO}


# ---------------------------------------------------------------------------

static func snapshot(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = of(sim.firm).duplicate(true)
	out["works"] = str(out["stage"]) == COUNTER and OutWork.gets_out(sim, PC)
	return out


static func is_sound(its: Variant) -> bool:
	if not its is Dictionary or not (its as Dictionary).is_empty() and not Care._same_shape(its, blank()):
		return false
	var one: Dictionary = its
	if one.is_empty():
		return true
	if not STAGES.has(str(one["stage"])) or int(one["tries"]) < 0 or (one["calls"] as Array).size() > (value("calls") as Array).size():
		return false
	return (one["calls"] as Array).all(func(call: Variant) -> bool:
		return Care._same_shape(call, {"who": "", "day": 0, "heard": false, "answer": "", "paid": false}) and (words("calls") as Dictionary).has(str(call["who"])) and str(call["answer"]) in ["", YES, NO])
