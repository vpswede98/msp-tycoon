class_name GuidePhone
extends RefCounted
## What the card says in the week with the phone: what has been promised that night, and the paper on the Monday after. It reads the state, names one step and changes nothing.
## Nobody is told of the letter, or to look out of the window. The words are in data/site_steps.json and data/phone_week_words.json. See PhoneWeek.

const STEPS: PackedStringArray = ["phone_night", "phone_rota"]


static func of(state: Dictionary) -> Dictionary:
	return ((state.get("firm", {}) as Dictionary).get("spring", {}) as Dictionary).get("phone", {}) as Dictionary


static func is_night(state: Dictionary) -> bool:
	return str(of(state).get("stage", "")) == PhoneWeek.NIGHT


static func step(state: Dictionary) -> String:
	if is_night(state):
		return "phone_night"
	return "phone_rota" if str(of(state).get("stage", "")) == PhoneWeek.MONDAY and str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE] else ""


static func values(state: Dictionary) -> Dictionary:
	if is_night(state):
		return {"phone_task": of(state)["night"]["task"], "phone_where": of(state)["night"]["where"]}
	return {"phone_monday": str(of(state)["paper"]["monday"]), "phone_way": "" if str(state["place"]["at"]) == OutWork.OFFICE else str(PhoneWeek.words()["way_office"])}


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if step_id == "phone_night":
		return {"kind": "none"}
	return {"kind": "thing", "thing": "phone_paper"} if str(state["place"]["at"]) == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
