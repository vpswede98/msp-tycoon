class_name HomeTalk
extends RefCounted
## What is said at Sippbacken on the day it is done. The people are those of January, without Yvonne, who sleeps in the daytime, and with Elsa Rönn's real nephew.
## What nobody asked in January can be asked now, and what they answer is the same: the words of that are in data/spring_talk.json, the rest in
## data/home_day_words.json. SpringTalk asks here when the player is there, so talking to somebody is done in the same way as anywhere else.

const PEOPLE: PackedStringArray = ["manager", "electrician", "aunt", "nephew"]
const HOME := "home"


static func is_there(state: Dictionary) -> bool:
	return str(state["place"]["at"]) == HomeDay.place()


static func _of(state: Dictionary) -> Dictionary:
	return (state["firm"].get("spring", {}) as Dictionary).get("day_one", {})


## The day we are expected there, from the morning until we are home again. Jocke has a job of his own.
static func is_that_day(state: Dictionary) -> bool:
	return str(_of(state).get("stage", "")) in [HomeDay.MORNING, HomeDay.THERE] and int(_of(state)["day"]) == int(state["firm"]["day"])


## Somebody's name in the middle of a sentence.
static func called(who: String) -> String:
	if Staff.PEOPLE.has(who):
		return str(Staff.info(who)["called"])
	return str((SpringTalk.at(PackedStringArray([HOME, who])) as Dictionary)["name"]) if who in ["manager", "electrician", "aunt"] else ""


## Malin writes and talks without any capitals.
static func voice(who: String, text: String) -> String:
	return text.to_lower() if who == "malin" else text


static func said(line: Dictionary, values: Dictionary = {}) -> Dictionary:
	return {"who": line["who"], "text": str(line["text"]).format(values)}


# ---------------------------------------------------------------------------
# At the door

static func at_the_door(sim: NetworkSim) -> Array:
	var firm: Firm = sim.firm
	var its: Dictionary = HomeDay.of(firm)
	var texts: Dictionary = HomeDay.words("arrive")
	var is_first: bool = int(its["nth"]) == 1
	var with: String = str(its["with"])
	var out: Array = (texts["first" if is_first else "second"] as Array).map(func(line: Dictionary) -> Dictionary: return said(line))
	if not is_first and (its["runs"] as Array).is_empty() and HomeDay.learns(firm, "pipe", HomeDay.TOLD):
		# Neither the floor nor the drill is a way any more, so nobody is left without one.
		HomeDay.learns(firm, "concrete", HomeDay.TOLD)
		out.append({"who": HomeDay.HELPER, "text": texts[HomeDay.HELPER]["pipe"]})
	if with == "":
		if not is_first:
			out.append({"who": HomeDay.HELPER, "text": texts[HomeDay.HELPER]["second"]})
		return out
	var topic: String = "first" if is_first else "second"
	if with == "dragan" and not is_first and HomeClock.is_son_day(firm):
		topic = "son"
	if with == "marita" and is_first and str(its["cable"]) == HomeDay.MISSING:
		topic = "no_cable"
		its["cable"] = HomeDay.NOTICED
		HomeDay.learns(firm, "length", with)
	if with == "malin" and is_first:
		out.append({"who": with, "text": _asks(firm)})
	else:
		out.append({"who": with, "text": texts[with][topic]})
	return out


## Malin reads everything, and asks the one thing the player ought to have asked.
static func _asks(firm: Firm) -> String:
	var questions: Dictionary = HomeDay.words("asks_you")
	for id: String in ["alarm", "floor", "medicine"]:
		if HomeDay.learns(firm, id, "malin"):
			return str(questions[id])
	return str(questions["paper"])


# ---------------------------------------------------------------------------
# Talking to them, as SpringTalk asks for it

static func present(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.assign(PEOPLE)
	if str(_of(state)["with"]) != "":
		out.append(str(_of(state)["with"]))
	return out


## The questions of January that are still worth asking: {who: [ids]}. Some of them come from something one has looked at.
static func can_ask(firm: Firm) -> Dictionary:
	var out: Dictionary = {}
	var looked: Array = (firm.spring.envelope["seen"] as Array) + (HomeDay.of(firm)["looked"] as Array)
	for who: String in ["manager", "electrician", "aunt"]:
		var left: Array = SpringTalk._questions(who).filter(func(one: Dictionary) -> bool:
			return one.has("find") and not HomeDay.knows(firm, str(one["find"])) and (not one.has("seen") or (one["seen"] as Array).any(func(spot: String) -> bool: return looked.has(spot))))
		if not left.is_empty():
			out[who] = left.map(func(one: Dictionary) -> String: return str(one["id"]))
	return out


static func says(state: Dictionary, who: String) -> Array[String]:
	var out: Array[String] = []
	out.assign((_of(state)["can_ask"] as Dictionary).get(who, []))
	return out


static func topic_of(state: Dictionary, who: String) -> String:
	if bool(_of(state)["done"]):
		return "done"
	if Staff.PEOPLE.has(who):
		return "again" if (_of(state)["own"] as Dictionary).is_empty() else "busy"
	return "again" if who == "nephew" or not says(state, who).is_empty() else "after"


static func lines(state: Dictionary, who: String, topic_name: String) -> Array[String]:
	var out: Array[String] = []
	if topic_name.begins_with("say/"):
		out.append(SpringTalk.fill(str((SpringTalk.at(PackedStringArray([HOME, who, "say", topic_name.substr(4)])) as Dictionary)["answer"]), state))
	else:
		out.assign(HomeDay.words("people")[who][topic_name])
	return out


## What has been said is kept under this. A question is the same one as in January.
static func key(who: String, topic_name: String) -> String:
	return ("home/" if topic_name.begins_with("say/") else "home_day/") + who + "/" + topic_name


static func note_talk(sim: NetworkSim, who: String, what: String) -> void:
	if what.begins_with("say/"):
		HomeDay.learns(sim.firm, str((SpringTalk.at(PackedStringArray([HOME, who, "say", what.substr(4)])) as Dictionary)["find"]), HomeDay.TOLD)
