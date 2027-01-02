class_name SpringTalk
extends RefCounted
## What is said in the home on the Monday morning, and by those who have come about the note and sit in the office. The words are in data/spring_talk.json,
## in the same shape as everybody else's, and are asked for with "home/" or "chairs/" first: SiteTalk.at("home/manager/first"). What has been said is kept in
## the clinic's "heard" like the rest, under the same name.
##
## The manager has eleven minutes. Every question to her takes some of them, and when they are gone she is. The minutes are worked out from what has been
## said, so they are not kept anywhere.

const PATH := "res://data/spring_talk.json"
const CHAIRS := "chairs"
const MANAGER := "manager"
const NURSE := "nurse"
const ELECTRICIAN := "electrician"
const AUNT := "aunt"
const PEOPLE: PackedStringArray = ["manager", "nurse", "electrician", "aunt"]


static func at(parts: PackedStringArray) -> Variant:
	var found: Variant = OutWork.read_file(PATH)
	for part: String in parts:
		if found is Array:
			var with_id: Array = (found as Array).filter(func(one: Variant) -> bool: return one is Dictionary and str((one as Dictionary).get("id", "")) == part)
			found = null if with_id.is_empty() else with_id[0]
		elif found is Dictionary:
			found = (found as Dictionary).get(part, null)
	return found


## One line of theirs as it is said, with the numbers in it.
static func line(state: Dictionary, who: String, topic_name: String, part: String = SpringJob.SITE) -> String:
	var found: Variant = at(PackedStringArray([part, who, topic_name]))
	return fill(" ".join(PackedStringArray(found as Array)) if found is Array else str(found), state)


## A topic of theirs, sentence by sentence, as TalkCommand's reply names it.
static func lines(state: Dictionary, who: String, topic_name: String) -> Array[String]:
	if HomeTalk.is_there(state):
		return HomeTalk.lines(state, who, topic_name)
	var out: Array[String] = []
	var path: PackedStringArray = [SpringJob.SITE if is_home(state) else CHAIRS, who]
	path.append_array(topic_name.split("/"))
	var found: Variant = at(path)
	if found is Dictionary:
		found = [(found as Dictionary)["answer"]]
	for one: Variant in found as Array if found is Array else [found]:
		out.append(fill(str(one), state))
	return out


## What the player says to get that answer.
static func you(state: Dictionary, who: String, id: String) -> String:
	return fill(str((at(PackedStringArray([SpringJob.SITE, who, "say", id])) as Dictionary)["you"]), state)


static func _of(state: Dictionary) -> Dictionary:
	return (state["firm"] as Dictionary).get("spring", {})


static func is_home(state: Dictionary) -> bool:
	return str(state["place"]["at"]) == SpringJob.SITE


## The morning at the home, from when it begins until the player is back, and the day it is done. Those are working days, and Jocke has a job of his own.
static func is_that_morning(state: Dictionary) -> bool:
	var its: Dictionary = _of(state)
	return HomeTalk.is_that_day(state) or not its.is_empty() and str(its["stage"]) in [SpringJob.MORNING, SpringJob.LOOKING] and int(its["visit_day"]) == int(state["firm"]["day"])


## The ones who have come about the note: in the office, on that evening. Whoever was chosen stays until the player has gone home.
static func in_the_chairs(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var its: Dictionary = _of(state)
	if its.is_empty() or str(state["place"]["at"]) != OutWork.OFFICE:
		return out
	if str(its["stage"]) == SpringJob.CHAIRS:
		out.assign(its["applicants"])
	elif Staff.PEOPLE.has(str(its["hired"])) and int(its["day"]) == int(state["firm"]["day"]) and str(its["note"]) == SpringJob.UP and str(its["stage"]) in [SpringJob.BEFORE, SpringJob.OVER]:
		out.append(str(its["hired"]))
	return out


## Whether this is ours to answer: somebody in the home, on the morning with the tape or on the day it is done, or on one of the chairs.
static func owns(state: Dictionary, who: String) -> bool:
	return is_home(state) or HomeTalk.is_there(state) or in_the_chairs(state).has(who)


## What has been said is kept under this. The same people talk in other places too.
static func key(sim: NetworkSim, who: String, topic_name: String) -> String:
	if HomeDay.is_there(sim.firm):
		return HomeTalk.key(who, topic_name)
	if sim.place == SpringJob.SITE:
		return "home/" + who + "/" + topic_name
	return "chairs/" + who + "/" + topic_name if sim.place == OutWork.OFFICE and Staff.PEOPLE.has(who) else ""


static func _heard(state: Dictionary, what: String) -> bool:
	return SiteTalk.has_heard(state, "home/" + what)


## Those who are in the home: the four who are always there, and whoever came along with the tape.
static func present(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.assign(PEOPLE)
	if str(_of(state).get("goes", "")) != "":
		out.append(str(_of(state)["goes"]))
	return out


## What they talk about now.
static func topic(state: Dictionary, who: String) -> String:
	if HomeTalk.is_there(state):
		return HomeTalk.topic_of(state, who)
	if not is_home(state):
		return _chairs(state, who)
	if who == MANAGER:
		if not _heard(state, MANAGER + "/first"):
			return "first"
		return "gone" if _is_busy(state) else "again"
	if PEOPLE.has(who):
		return "first" if not _heard(state, who + "/first") else "after" if says(state, who).is_empty() else "again"
	# Ours. What they have seen comes with the tape, and in the car at the latest.
	return "before" if not _has_measured(state) else "now"


static func _chairs(state: Dictionary, who: String) -> String:
	if str(_of(state)["stage"]) != SpringJob.CHAIRS:
		return "after"
	if not (state["firm"]["staff"]["met"] as Dictionary).has(who):
		return "before"
	return "now" if not (state["firm"]["staff"]["questions"].get(who, []) as Array).is_empty() else "asked"


static func _has_measured(state: Dictionary) -> bool:
	return (_of(state)["envelope"]["found"] as Dictionary).has("length")


# ---------------------------------------------------------------------------
# Her eleven minutes

static func _questions(who: String) -> Array:
	var all: Variant = at(PackedStringArray([SpringJob.SITE, who, "say"]))
	return all if all is Array else []


## What is left of her time, from what she has been asked.
static func minutes_left(heard: Array) -> int:
	var left: int = int(SpringJob.value("visit")["minutes"])
	for one: Dictionary in _questions(MANAGER):
		if heard.has("home/manager/say/" + str(one["id"])):
			left -= int(one["minutes"])
	return maxi(0, left)


## Nobody gets a question in when there are no minutes left for the shortest of them.
static func _is_busy(state: Dictionary) -> bool:
	return says(state, MANAGER).is_empty()


## What the player can say. What has been answered is not asked again, and to the manager only what there is time for.
static func says(state: Dictionary, who: String) -> Array[String]:
	if HomeTalk.is_there(state):
		return HomeTalk.says(state, who)
	var out: Array[String] = []
	if not is_home(state) or not _heard(state, who + "/first"):
		return out
	var left: int = minutes_left(state["firm"]["clinic"]["heard"])
	for one: Dictionary in _questions(who):
		if _heard(state, who + "/say/" + str(one["id"])) or int(one.get("minutes", 0)) > left:
			continue
		if one.has("seen") and not _has_seen(state, one["seen"]):
			continue
		out.append(str(one["id"]))
	return out


## Some questions come from something one has looked at.
static func _has_seen(state: Dictionary, spots: Array) -> bool:
	return spots.any(func(spot: String) -> bool: return (_of(state)["envelope"]["seen"] as Array).has(spot))


## After every word that has been said: what is learnt from it. The reply gets "minutes_left" from her.
static func note_talk(sim: NetworkSim, who: String, what: String) -> Dictionary:
	if HomeDay.is_there(sim.firm):
		HomeTalk.note_talk(sim, who, what)
	if sim.place != SpringJob.SITE:
		return {}
	var its: SpringJob = sim.firm.spring
	if what.begins_with("say/"):
		var one: Dictionary = at(PackedStringArray([SpringJob.SITE, who, "say", what.substr(4)]))
		if one.has("find"):
			SpringPrice.note_found(its, str(one["find"]), SpringPrice.TOLD)
	if who != MANAGER:
		return {}
	if what == "first" and not (its.envelope["seen"] as Array).has(SpringPrice.PAPER):
		(its.envelope["seen"] as Array).append(SpringPrice.PAPER)
	return {"minutes_left": minutes_left(sim.firm.clinic.heard)}


## Fill in what stands in curly brackets in any of these words.
static func fill(text: String, state: Dictionary) -> String:
	if not text.contains("{"):
		return text
	return text.format(numbers(state))


static func numbers(state: Dictionary) -> Dictionary:
	var its: Dictionary = _of(state)
	var goes: String = str(its.get("goes", ""))
	return {"open_date": str(its["dates"]["open"]), "who": str(Staff.info(goes)["called"]) if goes != "" else "", "today_kr": SchoolWork.kr(int(SpringPrice.value("today")))}
