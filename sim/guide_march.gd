class_name GuideMarch
extends RefCounted
## What there is to do on the two Mondays in March, for GuideSpring: the form, the paper that goes out, the line that is asked about, and a week later the three who
## call. Until then the card says what the letter in the post asks for, and by which day, when nothing else waits. The words are in data/site_steps.json. See March.

const STEPS: PackedStringArray = ["march_form", "march_send", "march_call", "march_line", "march_answer", "march_mend", "march_wait", "march_friday", "march_tidy", "march_why", "march_before", "march_last"]
## The new address is let in before the day it changes. It comes after everything somebody is waiting for, and is there every evening until it is done.
const BEFORE := "march_before"


static func of(state: Dictionary) -> Dictionary:
	return ((state.get("firm", {}) as Dictionary).get("spring", {}) as Dictionary).get("march", {}) as Dictionary


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty():
		return ""
	if str(its["stage"]) == March.OVER:
		return "march_last" if bool(its["to_sign"]) else ""
	if str(its["rings"]) != "":
		return "march_call" if bool(its["asked"]) else "march_answer"
	if str(its["stage"]) == March.PRACTICE:
		if bool(its["to_sign"]):
			return "march_form"
		if not (its["along"] as Array).is_empty():
			return "march_send"
		if bool(its["asked"]):
			return "march_line" if (its["zeb"]["said"] as Array).has(March.OWN) else "march_call"
	if not (its["jobs"] as Array).is_empty():
		return "march_wait"
	if not (its["off_since"] as Dictionary).is_empty():
		return "march_mend" if not bool(its["late"]) else ""
	if str(its["stage"]) != March.CHANGE:
		return ""
	if bool(its["to_sign"]):
		return "march_last" if bool(its["last_day"]) else "march_friday"
	if is_old_there(its) and not bool(its["late"]):
		return "march_tidy"
	return "march_why" if bool(its["needs_why"]) else ""


## What has to be done before a date, or "". GuideSpring asks it last.
static func before(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	return BEFORE if not its.is_empty() and not (its["not_ready"] as Array).is_empty() and not bool(its["late"]) else ""


## The paper still says the old number, or, when nothing had to be mended today, has both.
static func is_old_there(its: Dictionary) -> bool:
	var paper: Array = its["paper"]
	return not paper.has(MarchPaper.new_number()) or not bool(its["was_off"]) and paper.has(MarchPaper.old_number())


static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	if its.is_empty():
		return {}
	var texts: Dictionary = SpringJob.words("card")
	var finder: String = str(its["finder"])
	var names: Array = (its["homes"] as Array).filter(func(home: Dictionary) -> bool: return bool(home["off"])).map(func(home: Dictionary) -> String: return str(home["name"]))
	var with_job: Array = (its["homes"] as Array).filter(func(home: Dictionary) -> bool: return str(home["until"]) != "")
	var called: String = "Zeb" if finder in ["", Zeb.WHO] else str(Staff.info(finder)["called"])
	var stopped: Dictionary = March.words("stopped")
	return {"march_next": str(March.words("next")["been" if bool(its["been"]) else "new"]).format({"place": its["goes_to"], "who": called}),
			"march_stopped": str(stopped["one"]).format({"homes": GuideAuction._together(names)}) if names.size() == 1 else str(stopped["many"]).format({"homes": "Two houses" if names.size() == 2 else "Three houses"}),
			"march_way": "" if str(state["place"]["at"]) == OutWork.OFFICE else str(texts["way_to_office"]), "march_who": called, "march_place": its["goes_to"],
			"march_send": "Click Zeb, and say who goes along." if finder == Zeb.WHO else "Click the phone, and call %s." % ("" if finder == "" else str(Staff.info(finder)["called"])),
			"march_hangs": " on the wall" if bool((GuideStandard.of(state).get("story", {}) as Dictionary).get("hangs", false)) else "", "march_n": Standard.LINES.find(str(its["zeb"]["line"])) + 1, "march_off": GuideAuction._together(names), "march_until": str(with_job[0]["until"]) if not with_job.is_empty() else "",
			"march_date": its["change_date"], "march_way_in": str(March.words("before")["read" if bool(its["letter_read"]) else "unread"]).format({"new": MarchPaper.new_number(), "hangs": " on the wall" if bool((GuideStandard.of(state).get("story", {}) as Dictionary).get("hangs", false)) else "", "homes": GuideAuction._together(its["not_ready"])}),
			"march_old": " and ".join(PackedStringArray(its["paper"] as Array))}


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if step_id in ["march_call", "march_answer"] or step_id == "march_send" and str(of(state)["finder"]) != Zeb.WHO:
		return {"kind": "thing", "thing": "phone"}
	if str(state["place"]["at"]) != OutWork.OFFICE:
		return {"kind": "map", "place": OutWork.OFFICE}
	match step_id:
		"march_form", "march_friday", "march_last":
			return {"kind": "thing", "thing": "march_form"}
		"march_send":
			return {"kind": "thing", "thing": "march_zeb"}
		BEFORE:
			if not bool(of(state)["letter_read"]):
				return {"kind": "thing", "thing": March.LETTER}
	return {"kind": "thing", "thing": "how"}
