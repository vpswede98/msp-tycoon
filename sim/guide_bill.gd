class_name GuideBill
extends RefCounted
## What Jocke wants next about the two bills nobody has paid. It reads the state, names one step and changes nothing. GuideSpring asks it when January is over. Nothing is
## said about what can be found out first, and none of the ways is called the right one. The words are in data/site_steps.json and data/bill_words.json. See Bill.

const STEPS: PackedStringArray = ["bill_wife", "bill_door", "bill_bag", "bill_decide", "bill_on"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return ((state.get("firm", {}) as Dictionary).get("spring", {}) as Dictionary).get("bill", {}) as Dictionary


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty() or str(its["stage"]) == Bill.LATE or not str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ""
	if str(its["wife"]) in ["calls", "asks"]:
		return "bill_wife"
	match str(its["stage"]):
		Bill.DOOR:
			return "bill_door"
		Bill.COMES, Bill.HERE:
			return "bill_bag" if bool(its["today"]) else ""
		Bill.OPEN:
			if str(its["why"]) == "first" and PerDoor.can_be_done(state):
				return ""  # there is another paper on the hooks, and that is done first. Whoever takes this one first can
			return "bill_decide" if bool(its["asks"]) and not (bool(its["machine_off"]) and int(its["off"]) == 0) else ""
		Bill.OVER:
			return "bill_on" if str(its["way"]) == Bill.OFF and bool(its["machine_off"]) and not bool(its["left"]) else ""
	return ""


static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	var texts: Dictionary = Bill.words()["card"]
	var names: Dictionary = Bill.value("names")
	var is_tonight: bool = int(its["called"]) == int(state["firm"]["day"]) and int(its["comes"]) == int(its["called"])
	var out: Dictionary = {"bill_said": str(texts["said_tonight" if is_tonight else "said"]).format(names), "bill_way": "" if str(state["place"]["at"]) == OutWork.OFFICE else str(texts["way_office"]), "bill_his": str(names["his"]), "bill_say": str(texts["decide_" + str(its["why"])]).format(names),
			"bill_months": GuideAuction._together((its["months"] as Array).map(func(one: Dictionary) -> String: return str(one["month"]))), "bill_sum": SchoolWork.kr(int(its["sum"])), "bill_pc": "the computer" if str(state["place"]["at"]) == OutWork.OFFICE else "PC-1"}
	return out


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if step_id == "bill_wife":
		return {"kind": "thing", "thing": "phone"}
	if step_id == "bill_on":
		return {"kind": "pc", "device": OutWork.OFFICE_PC if str(state["place"]["at"]) == OutWork.OFFICE else "pc1", "window": "server", "field": ""}
	if str(state["place"]["at"]) != OutWork.OFFICE:
		return {"kind": "map", "place": OutWork.OFFICE}
	return {"kind": "thing", "thing": "bill_paper"} if step_id == "bill_decide" else {"kind": "person", "who": Customers.TOMAS}
