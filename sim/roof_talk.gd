class_name RoofTalk
extends RefCounted
## What Jocke says about the roof when he is not on the step card: the call from up there, and what he can be asked in the evening when it is done. The words are in
## data/roofs_words.json. Nothing here changes anything.

const NEEDS := "needs"
const SAFE := "safe"
const MORE := "more"
const BLOWN := "blown"
## What there is to ask him while he waits for an answer, and when the office has reached the garage.
const ON_THE_PHONE: PackedStringArray = [NEEDS, SAFE]
const AFTERWARDS: PackedStringArray = [MORE, BLOWN]


static func _of(state: Dictionary) -> Dictionary:
	return (state["firm"] as Dictionary).get("roofs", {}) as Dictionary


static func _call() -> Dictionary:
	return Roofs.words()["call"]


static func who() -> String:
	return str(_call()["who"])


static func hung_up() -> String:
	return str(_call()["not_answered"])


static func says(yes: bool) -> String:
	return str(((_call()["choices"] as Dictionary)["yes" if yes else "no"] as Dictionary)["text"])


## True while he is up there with the telephone in his hand.
static func is_calling(state: Dictionary) -> bool:
	return str(_of(state).get("state", "")) == Roofs.TOLD


## What can be asked now, and has not been.
static func asks(state: Dictionary) -> Array[String]:
	var its: Dictionary = _of(state)
	var out: Array[String] = []
	for id: String in ON_THE_PHONE if is_calling(state) else AFTERWARDS if str(its.get("state", "")) == Roofs.OVER else PackedStringArray():
		if not (its["asked"] as Array).has(id):
			out.append(id)
	return out


static func question(id: String) -> String:
	return str(_ask(id)["text"])


static func _ask(id: String) -> Dictionary:
	return ((_call()["choices"] if ON_THE_PHONE.has(id) else Roofs.words()["asked"]) as Dictionary)[id]


## What he says first. An evening that nobody answered he begins with that.
static func opening(state: Dictionary) -> Array[String]:
	var its: Dictionary = _of(state)
	var words: Dictionary = _call()
	var out: Array[String] = []
	out.append_array(words["opening_again" if bool(its["called_before"]) else "opening"] as Array)
	out.append(str(words["without" if (its["needs"] as Array).has(Roofs.DISHES) else "with_lots"]))
	out.append(str(words["why"]))
	out.append(str(words["question"]).format({"date": its["date"], "time": its["time"]}))
	return out


## The answer to a question of asks(), sentence by sentence.
static func answer(state: Dictionary, id: String) -> Array[String]:
	var out: Array[String] = []
	if id != NEEDS:
		out.append_array(_ask(id)["reply"] as Array)
		if id == MORE and bool(_of(state)["server_shut"]):
			out.append(str(_ask(id)["shut"]))  # only while it is so
		return out
	var its: Dictionary = _of(state)
	var words: Dictionary = _ask(NEEDS)
	var needs: Array = its["needs"]
	var here: Array = Array(Roofs.PARTS).filter(func(part: String) -> bool: return not needs.has(part))
	if not here.is_empty():
		out.append(str(words["have"]).format({"have": GuideRoofs.things(here)}))
	if not needs.is_empty():
		var sum: int = 0
		for part: String in needs:
			sum += _price(str(Roofs.value("parts")[part]["item"]))
		out.append(str(words["reply"]).format({"needs": GuideRoofs.things(needs), "kr": SchoolWork.kr(sum) + " kr"}))
	if needs.has(Roofs.R8):
		out.append(str(words["router"]))
	return out


static func _price(item_id: String) -> int:
	for item: Dictionary in OutWork.read_file("res://data/shop.json")["items"]:
		if str(item["id"]) == item_id:
			return int(item["price"])
	return 0


## What he says to a yes or a no. The Saturday can be a later one than he asked for, when what has to be ordered comes too late.
static func after_answer(state: Dictionary, yes: bool, asked_for: String) -> Array[String]:
	var its: Dictionary = _of(state)
	var words: Dictionary = (_call()["choices"] as Dictionary)["yes" if yes else "no"]
	var out: Array[String] = [str(words["reply"])]
	if yes and not (its["needs"] as Array).is_empty():
		out.append(str(words["order" if str(its["date"]) == asked_for else "order_later"]).format({"needs": GuideRoofs.things(its["needs"]), "date": its["date"], "time": its["time"]}))
	return out


# ---------------------------------------------------------------------------
# What he reads out while it is turned

## The number as he says it. `last` is the one before, or -1. A number that is better than the best so far by a good deal is called back to when it gets worse again.
static func reading(now: int, last: int, best: int) -> String:
	var words: Dictionary = Roofs.words()["aim"]
	var nothing: int = int(Roofs.value("signal")["none"])
	if now >= nothing:
		return str(words["lost" if last >= 0 and last < nothing else "nothing"])
	if last < 0 or last >= nothing:
		return str(words["first"]).format({"now": now})
	if now == last:
		return str(words["same"]).format({"now": now})
	if now >= last + 2 and last <= best + 1:
		return str(words["back"]).format({"now": now})
	return str(words["number"]).format({"now": now})
