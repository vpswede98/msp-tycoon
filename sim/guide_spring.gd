class_name GuideSpring
extends RefCounted
## What Jocke wants next in January: the two letters, the note, those who sit in the office, the home, the price and what the two answer. Like the other
## guides it reads the state, names one step and changes nothing. After that comes the day the first home is done: see HomeDay. step() is "" when nothing of it is
## going on where the player is. The words are with those of GuideSites, in data/site_steps.json. In the home it never says that something has not been seen.

const STEPS: PackedStringArray = ["spring_read", "spring_call", "spring_note", "spring_meet", "spring_go", "spring_look", "spring_pad", "spring_shut", "spring_answer", "spring_shop_rings", "spring_shop",
		"home_go", "home_work", "home_leave",
		"shop_go", "shop_machines", "shop_ways", "shop_names", "shop_move", "shop_notice", "shop_leave",
		"other_read", "other_price", "other_call", "race_call", "work_call", "own_pay", "own_month"]
## Those that come after January, whatever became of it.
const LATER: PackedStringArray = ["other_read", "other_price", "other_call", "race_call", "work_call", "own_pay", "own_month"]
## What can wait: whoever goes home first is not held back by it.
const IDLE: PackedStringArray = ["own_pay", "own_month"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id) or GuideStandard.owns(step_id) or GuideMarch.STEPS.has(step_id) or GuideBill.owns(step_id) or GuidePhone.STEPS.has(step_id) or SecondDesk.STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("spring", {}) as Dictionary


static func _is_ours(state: Dictionary) -> bool:
	return str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]


## On the morning at the home, and there, nothing else is spoken of.
static func is_first(state: Dictionary) -> bool:
	return step(state) in ["spring_go", "spring_look", "home_go", "home_work", "home_leave", "phone_night"] or GuideShop.is_today(state)


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty():
		return ""
	if GuidePhone.is_night(state):
		return "phone_night"
	if SpringTalk.is_home(state):
		return "spring_look"
	if HomeTalk.is_there(state):
		return "home_leave" if bool(its["day_one"]["done"]) else "home_work"
	if GuideShop.is_there(state):
		return GuideShop.step(state)
	if not _is_ours(state):
		return ""
	match str(its["stage"]):
		SpringJob.LETTERS:
			return "spring_read" if not _unread(its).is_empty() else "spring_call" if not unanswered(its).is_empty() else "spring_note"
		SpringJob.NOTE, SpringJob.BEFORE:
			return SecondDesk.step(state)
		SpringJob.CHAIRS:
			return "spring_meet"
		SpringJob.MORNING:
			return "spring_go" if int(its["visit_day"]) == int(state["firm"]["day"]) else ""
		SpringJob.PAD:
			var paper: Dictionary = its["envelope"]
			return "spring_pad" if Array(SpringPrice.FIGURES).any(func(figure: String) -> bool: return int(paper[figure]) == SpringPrice.EMPTY) else "spring_shut"
		SpringJob.ANSWER:
			return "spring_answer"
		SpringJob.SHOP:
			return "spring_shop_rings" if (its["calls"]["shop"] as Array) == [""] else "spring_shop"
		SpringJob.OVER:
			if HomeTalk.is_that_day(state):
				return "home_go"
			for next: String in [GuideShop.step(state), GuideStandard.step(state), GuidePhone.step(state), GuideMarch.step(state), GuideBill.step(state)]:
				if next != "":
					return next
			return _later_on(state)
	return ""


## The page of a month that counts or does not, whoever writes or calls again, and the line about the own pay.
static func _later_on(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if (its["calls"] as Dictionary).has(Customers.MICKE) and not ThirdMonth.is_calling(its):
		return "race_call"
	if ThirdMonth.is_calling(its):
		return "work_call"
	if its.has("other") and str(its["other"]["answer"]) == "":
		return "other_read" if not bool(its["other"]["read"]) else "other_call" if OtherOne.has_figures(its["other"]) else "other_price"
	if GuideMarch.before(state) != "":
		return GuideMarch.BEFORE
	if OwnPay.is_page_new(state):
		return "own_month"
	return "own_pay" if its.has("pay") and str(its["pay"]["answer"]) == "" else ""


## The reality note while we work at the home: about the cable in the pipe from when that pipe is known until a cable has come through, and otherwise about the two switches.
static func note_of(state: Dictionary) -> String:
	var home: Dictionary = of(state)["day_one"]
	var ways: Array = (home["works"] as Array).filter(func(work: Dictionary) -> bool: return str(work["id"]) == "through")
	var knows_pipe: bool = not ways.is_empty() and (ways[0]["hows"] as Array).any(func(how: Dictionary) -> bool: return str(how["id"]).begins_with("pipe"))
	return "old_pulls_new" if knows_pipe and (home["runs"] as Array).is_empty() else "beside_the_old"


## Before what can wait, and not before somebody who is in trouble, on the phone or in the door.
static func goes_before(state: Dictionary, other: String) -> bool:
	var ours: String = step(state)
	return ours != "" and (Guide.is_idle(other) or not IDLE.has(ours) and ours != GuideMarch.BEFORE and GuideAuction.CAN_WAIT.has(other))


## Whoever got the job in January has not been paid yet, and that has been said. What is said instead while the envelope is with her, and after her answer.
static func while_it_waits(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	match str(its.get("stage", "")):
		SpringJob.BEFORE:
			return "visit_" if str(its["letters"][SpringJob.HOMES]["answer"]) == SpringJob.WAIT and int(state["firm"]["rest"]["day"]) == int(its["visit_day"]) else ""
		SpringJob.SENT:
			return "shut_" if bool(its["envelope"]["shut"]) else ""
		SpringJob.OVER:
			return "after_"
	return ""


## What Jocke says on an evening with nothing left to do, when somebody of ours is at work elsewhere or something waits for tomorrow. "" for his ordinary words.
static func meanwhile(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty():
		return ""
	var left: String = str((its.get("shop_day", {}) as Dictionary).get("left", ""))
	if left != "":
		return left
	var march: String = str((its.get("march", {}) as Dictionary).get("meanwhile", ""))
	if march != "" and str(state["place"]["at"]) == OutWork.OFFICE:
		return march
	return str((its.get("other", {}) as Dictionary).get("meanwhile", ""))


static func _unread(its: Dictionary) -> Array:
	return Array(SpringJob.BOTH).filter(func(who: String) -> bool: return not bool(its["letters"][who]["read"]))


static func unanswered(its: Dictionary) -> Array:
	return Array(SpringJob.BOTH).filter(func(who: String) -> bool: return str(its["letters"][who]["answer"]) == "")


## The names and dates in the texts, all from what is so now.
static func values(state: Dictionary) -> Dictionary:
	if GuideStandard.owns(step(state)):
		return GuideStandard.values(state)
	if GuidePhone.STEPS.has(step(state)):
		return GuidePhone.values(state)
	if GuideBill.owns(step(state)):
		return GuideBill.values(state)
	var its: Dictionary = of(state)
	var texts: Dictionary = SpringJob.words("card")
	var is_at_office: bool = str(state["place"]["at"]) == OutWork.OFFICE
	var has_zeb: bool = str((state["firm"].get("zeb", {}) as Dictionary).get("stage", "")) == Zeb.WORKS
	var goes: String = str(its["goes"])
	var called: Dictionary = {"who": str(Staff.info(goes)["called"]) if goes != "" else ""}
	var home: Dictionary = its.get("day_one", {})
	return _later_values(state).merged({"spring_way": "" if is_at_office else str(texts["way_to_office"]),
			"spring_call": GuideAuction._together(unanswered(its).map(func(who: String) -> String: return str(texts["together"][who]))),
			"spring_day": str(texts["in_the_day" if has_zeb else "in_the_day_alone"]), "spring_there": str(texts["three" if int(its["turn"]) < 2 else "one"]),
			"spring_with": str(texts["with" if goes != "" else "alone"]).format(called), "spring_at": str(its["dates"]["at"]), "spring_visit": str(its["dates"]["visit"]),
			"spring_drive": int(SpringJob.value("visit")["drive"]), "spring_open": str(its["dates"]["open"]),
			"home_with": str(texts["home_with" if goes != "" else "home_alone"]).format(called), "home_boxes": str(texts["home_boxes" if int(home.get("nth", 1)) == 1 else "home_rest"]),
			"home_at": str(HomeDay.value("starts")), "home_supper": str(HomeDay.value("supper"))}.merged(SecondDesk.values(state)).merged(GuideShop.values(state)).merged(GuideMarch.values(state)))


static func _later_values(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	var texts: Dictionary = SpringMoney.words("card")
	var out: Dictionary = {"own_way": "" if str(state["place"]["at"]) == NetworkSim.GARAGE else str(texts["way_to_garage"]), "own_kr": SchoolWork.kr(OwnPay.amount()), "own_month": "", "own_big": "", "other_name": "", "other_kind": "", "work_who": "",
			"last_who": str(texts["barbro" if ThirdMonth.knows_her(state["firm"]["clinic"]["heard"]) else "lady"])}
	var first: String = str(its["first"]) if str(its["first"]) != "" else str((its.get("other", {}) as Dictionary).get("who", ""))
	if first != "":
		out["own_big"] = str(texts["big_" + first])
	if not (state["firm"]["months"] as Array).is_empty():
		out["own_month"] = str((state["firm"]["months"] as Array)[-1]["month"])
	if its.has("other"):
		out["other_name"] = str(its["other"]["name"])
		out["other_kind"] = str(texts["no_kind"]) if not texts.has("kind_" + str(its["other"]["who"])) or str(its["first"]) == "" else str(texts["kind"]).format({"kind": texts["kind_" + str(its["other"]["who"])]})
	if ThirdMonth.is_calling(its):
		out["work_who"] = str((ThirdMonth.words("calls") as Dictionary)[(its["third"]["calls"] as Array)[-1]["who"]]["name"])
	return out


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if SecondDesk.STEPS.has(step_id):
		return SecondDesk.targets(state, step_id)
	if GuideStandard.owns(step_id):
		return GuideStandard.targets(state, step_id)
	if GuidePhone.STEPS.has(step_id):
		return GuidePhone.targets(state, step_id)
	if GuideBill.owns(step_id):
		return GuideBill.targets(state, step_id)
	var is_at_office: bool = str(state["place"]["at"]) == OutWork.OFFICE
	if GuideShop.STEPS.has(step_id):
		return GuideShop.targets(state, step_id)
	if GuideMarch.STEPS.has(step_id):
		return GuideMarch.targets(state, step_id)
	match step_id:
		"spring_read" when _unread(of(state)).is_empty():
			return {"kind": "none"}          # the last of them has just been opened, and the next step is not said yet
		"spring_read":
			return {"kind": "thing", "thing": "spring_letter_" + str(_unread(of(state))[0])} if is_at_office else {"kind": "map", "place": OutWork.OFFICE}
		"spring_note":
			return {"kind": "thing", "thing": "spring_note"} if is_at_office else {"kind": "map", "place": OutWork.OFFICE}
		"spring_meet":
			return {"kind": "person", "who": str(of(state)["applicants"][0])} if is_at_office else {"kind": "map", "place": OutWork.OFFICE}
		"spring_call", "spring_answer", "spring_shop_rings", "spring_shop":
			return {"kind": "thing", "thing": "phone"}
		"other_read":
			return {"kind": "thing", "thing": "spring_letter_" + str(of(state)["other"]["who"])} if is_at_office else {"kind": "map", "place": OutWork.OFFICE}
		"other_price":
			return {"kind": "thing", "thing": "spring_pad"}
		"other_call", "race_call", "work_call":
			return {"kind": "thing", "thing": "phone"}
		"own_pay", "own_month":
			return {"kind": "thing", "thing": "cashbook"} if not is_at_office else {"kind": "map", "place": NetworkSim.GARAGE}
		"spring_go":
			return {"kind": "map", "place": SpringJob.SITE}
		"home_go":
			return {"kind": "map", "place": HomeDay.place()}
		"home_work":
			return {"kind": "person", "who": SpringTalk.MANAGER}
		"home_leave":
			return {"kind": "none"}
		"spring_look":
			return {"kind": "person", "who": SpringTalk.MANAGER}
		"spring_pad":
			return {"kind": "thing", "thing": "spring_pad"}
		"spring_shut":
			return {"kind": "thing", "thing": "spring_envelope"}
	return {"kind": "none"}
