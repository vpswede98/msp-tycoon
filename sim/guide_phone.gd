class_name GuidePhone
extends RefCounted
## What the card says in the week with the phone: what has been promised that night, and the paper that hangs on the wall after it. It reads the state, names one step and changes nothing.
## Nobody is told of the letter, or to look out of the window. The words are in data/site_steps.json and data/phone_week_words.json. See PhoneWeek.

const PAPER := "phone_rota"
const STEPS: PackedStringArray = ["phone_night", "phone_rota"]


static func of(state: Dictionary) -> Dictionary:
	return ((state.get("firm", {}) as Dictionary).get("spring", {}) as Dictionary).get("phone", {}) as Dictionary


static func is_night(state: Dictionary) -> bool:
	return str(of(state).get("stage", "")) == PhoneWeek.NIGHT


static func step(state: Dictionary) -> String:
	if is_night(state):
		return "phone_night"
	return PAPER if hangs(state) and str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE] else ""


## The paper about who has the phone hangs there, and nobody has written on it.
static func hangs(state: Dictionary) -> bool:
	return str(of(state).get("stage", "")) == PhoneWeek.MONDAY


## The same state with that night behind us and the paper written, for whoever asks what else there is: it is no reason to come in, and none to stay. Only for asking.
static func without(state: Dictionary) -> Dictionary:
	if not is_night(state) and not hangs(state):
		return state
	var then: Dictionary = state.duplicate()
	then["firm"] = (state["firm"] as Dictionary).duplicate()
	then["firm"]["spring"] = (state["firm"]["spring"] as Dictionary).duplicate()
	then["firm"]["spring"]["phone"] = of(state).duplicate()
	then["firm"]["spring"]["phone"]["stage"] = PhoneWeek.AFTER
	return then


## It is one of this evening's things, and the black card says so. Not on a day that is somewhere else from the morning on.
static func is_for_today(state: Dictionary) -> bool:
	return step(state) == PAPER and not GuideAuction.is_first(state) and not GuideSpring.is_first(state) and not GuideRoofs.is_first(state) and not GuideRace.is_first(state)


static func values(state: Dictionary) -> Dictionary:
	if is_night(state):
		return {"phone_task": of(state)["night"]["task"], "phone_where": of(state)["night"]["where"]}
	return {"phone_monday": str(of(state)["paper"]["monday"]), "phone_way": "" if str(state["place"]["at"]) == OutWork.OFFICE else str(PhoneWeek.words()["way_office"])}


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if step_id == "phone_night":
		return {"kind": "none"}
	return {"kind": "thing", "thing": "phone_paper"} if str(state["place"]["at"]) == OutWork.OFFICE else {"kind": "map", "place": OutWork.OFFICE}
