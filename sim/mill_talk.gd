class_name MillTalk
extends RefCounted
## What Rolf talks about, and what there is to say to him. SiteTalk hands over here. The words are in
## data/mill_talk.json under "rolf" and the topic.

const PATH := "res://data/mill_talk.json"
## What he is told about the way that was chosen, and the word it is remembered by.
const HONEST: Dictionary = {"worse_lightning": "lightning", "worse_box": "box", "worse_nothing": "nothing", "gain_lightning": "lightning", "gain_length": "length"}

## The three ways over the yard that Rolf can be offered.
const OFFERS: PackedStringArray = ["half", "fibre", "copper"]


static func is_there(state: Dictionary) -> bool:
	var mill: Dictionary = state["firm"]["mill"]
	match str(state["place"]["at"]):
		OutWork.OFFICE:
			return str(mill["state"]) == MillJob.DOOR and int(mill["day"]) == int(state["firm"]["day"])
		MillWork.MILL:
			return true
	return false


static func _heard(state: Dictionary, topic: String) -> bool:
	return SiteTalk.has_heard(state, "rolf/" + topic)


## The player tried to get out of the drive on the phone, and has come. He says so once.
static func _is_cross(state: Dictionary) -> bool:
	if _heard(state, "mill/drove_after_all"):
		return false
	return ((state["firm"].get("errands", {}) as Dictionary).get("papers", []) as Array).any(func(one: Dictionary) -> bool:
		return str(one["id"]) == "mill" and int(one.get("calls", 0)) > 0 and (str(one["state"]) == Errands.OPEN or Errands.is_done_today(state, "mill")))


## His paper about the computer that he put in the saw house himself hangs open: what is wrong is not our work.
static func _has_new_pc(state: Dictionary) -> bool:
	return ((state["firm"].get("errands", {}) as Dictionary).get("papers", []) as Array).any(func(one: Dictionary) -> bool:
		return str(one["id"]) == "mill" and str(one["state"]) == Errands.OPEN)


static func topic(state: Dictionary) -> String:
	var mill: Dictionary = state["firm"]["mill"]
	if str(state["place"]["at"]) == OutWork.OFFICE:
		return "door/again" if _heard(state, "door/first") else "door/first"
	var today: bool = int(mill["day"]) == int(state["firm"]["day"])
	var ok: bool = bool(mill["mended"])
	if MillGuide.is_storm(state):
		if str(mill["storm"]) != MillJob.SEEN:
			return "mill/storm_first"
		if ok:
			return ""
		if not MillGuide.bought_since(state, "arrived").is_empty():
			return "mill/parts_here"
		return "mill/storm_list" if OutWork.is_ok(mill, MillWork.INTERNET) else "mill/storm_internet"
	match str(mill["state"]):
		MillJob.ASKED:
			return "mill/first"
		MillJob.SEEN:
			if ok:
				# Others have told him that it was done. He wants more than somebody's word for it.
				if not _heard(state, "mill/can_you_test"):
					return "mill/is_it_done" if has_count(state) else "mill/can_you_test"
				return "mill/tested_yet" if not has_count(state) else "mill/is_it_done" if _has_told_count(state) else "mill/how_did_it_go"
			if not OutWork.is_ok(mill, MillWork.INTERNET):
				return "mill/no_internet"
			if str(mill["list"]) == MillWork.GONE:
				return "mill/gone"
			# The player left with his question unanswered.
			var open: String = question(state)
			if open != "":
				return "mill/still_asks_fibre" if open == "fibre" else "mill/still_asks_half"
			if not bool(mill["touched"]) and MillGuide.bought(state, "arrived").is_empty():
				return "mill/look_round"
			if bool(mill["yard"]["new"]):
				return "mill/new_cable"
			return "mill/parts_here" if not MillGuide.bought(state, "arrived").is_empty() else "mill/waiting"
	if _is_cross(state):
		return "mill/drove_after_all"
	if not ok:
		return "mill/off_new_pc" if _has_new_pc(state) else "mill/off"
	if not today or str(mill["state"]) != MillJob.MENDED or not (mill["invoices"] as Array).is_empty():
		return "mill/other_evening"
	if not _has_explained(state):
		return "mill/what_was_it"
	return "mill/after" if _did(state) == "" or (mill["asked"] as Array).has(_did(state)) else "mill/what_did_you_do"


## The lines that can be said to him now.
static func says(state: Dictionary) -> Array[String]:
	var mill: Dictionary = state["firm"]["mill"]
	var asked: Array = mill["asked"]
	var out: Array[String] = []
	if str(state["place"]["at"]) == OutWork.OFFICE:
		if _heard(state, "door/first"):
			out.assign(["which", "far"].filter(func(line: String) -> bool: return not asked.has(line)))
			out.append("look")
		return out
	if MillGuide.is_storm(state):
		return _about_the_storm(state)
	if str(mill["state"]) == MillJob.PAID:
		# He wants to know one more thing on the evening it is put right.
		if int(mill["sent_on"]) == int(state["firm"]["day"]) and bool(mill["hit"]) and bool(mill["mended"]) and not asked.any(func(line: String) -> bool: return line.begins_with("again_")):
			out.assign([_again(state), "again_who"])
		return out
	match str(mill["state"]):
		MillJob.SEEN:
			if bool(mill["mended"]):
				return _about_the_count(state)
			# He asks one thing back. It is answered, or the player thinks again, before anything else is said about it.
			match question(state):
				"half":
					return ["worse_lightning", "worse_box", "worse_nothing", "other_way"]
				"fibre":
					return ["gain_lightning", "gain_length", "other_way"]
			if agreed(state) != "":
				# He has said yes, so the others are not offered. Whoever thinks again says so first, as often as they like.
				out.append("other_way")
			elif MillGuide.knows_fault(state):
				out.assign(Array(OFFERS).filter(func(line: String) -> bool: return line != "copper" or not bool(mill["yard"]["new"])))
			else:
				# Nothing is offered before it has been looked into. Until then he can be asked about it.
				out.assign(["mill_when", "mill_same", "far"].filter(func(line: String) -> bool: return not asked.has(line)))
			if not (mill["lost"] as Array).is_empty() and not asked.has("count_lost"):
				out.push_front("count_lost")
		MillJob.MENDED:
			if not asked.is_empty() and str(asked[-1]) == "too_long_new":
				return ["counted", "worth_trying"]
			if int(mill["day"]) != int(state["firm"]["day"]) or not bool(mill["mended"]):
				return out
			if _has_explained(state):
				if _did(state) != "" and not asked.has(_did(state)):
					out.append(_did(state))
				return out
			out.append("too_long_new" if bool(mill["yard"]["new"]) else "too_long")
			if not asked.has("works_now"):
				out.append("works_now")
	return out


## The offer he has asked something back about and has had no answer to, "half" or "fibre", or "".
static func question(state: Dictionary) -> String:
	var asked: Array = state["firm"]["mill"]["asked"]
	return str(asked[-1]) if not asked.is_empty() and str(asked[-1]) in ["half", "fibre"] else ""


## The way he was told last, as "half", "fibre" or "copper", or "" when the player has thought again since. A new cable that hangs there
## and did not help is no agreement any more, and neither is one whose parts were sent back.
static func agreed(state: Dictionary) -> String:
	var mill: Dictionary = state["firm"]["mill"]
	var said: Array = (mill["asked"] as Array).filter(func(line: String) -> bool: return line in OFFERS or line == "other_way")
	var way: String = "" if said.is_empty() or str(said[-1]) == "other_way" else str(said[-1])
	if way == "copper" and bool(mill["yard"]["new"]):
		return ""
	var item: String = str(MillGuide.BUYS.get(way, ""))
	var orders: Array = (state["firm"]["orders"] as Array).filter(func(order: Dictionary) -> bool:
		return item != "" and str(order["item"]) == item and str(order.get("site", "")) == MillWork.MILL and int(mill["plan_from"]) >= 0 and int(order["id"]) >= int(mill["plan_from"]))
	return "" if not orders.is_empty() and str(orders[-1]["state"]) == "returned" else way


## A ping with a count has gone over the yard since it was mended, and all of it came back.
static func has_count(state: Dictionary) -> bool:
	return not (state["firm"]["mill"]["counted"] as Array).is_empty()


static func _has_told_count(state: Dictionary) -> bool:
	return ["count_all", "count_both"].any(func(line: String) -> bool: return (state["firm"]["mill"]["asked"] as Array).has(line))


## What he can be told about the test, once it is mended.
static func _about_the_count(state: Dictionary) -> Array[String]:
	var mill: Dictionary = state["firm"]["mill"]
	var asked: Array = mill["asked"]
	if has_count(state):
		return [] as Array[String] if _has_told_count(state) else ["count_all" if (mill["lost"] as Array).is_empty() else "count_both"] as Array[String]
	return ["will_test"] as Array[String] if _heard(state, "mill/can_you_test") and not asked.has("will_test") else [] as Array[String]


## He has been told what was wrong with the cable.
static func _has_explained(state: Dictionary) -> bool:
	var asked: Array = state["firm"]["mill"]["asked"]
	return asked.has("too_long") or asked.has("too_long_new")


## What the player can say was done about it, by what hangs there now. "" for a way nobody has words for.
static func _did(state: Dictionary) -> String:
	# What he has agreed to himself he does not ask about.
	match str(state["firm"]["mill"]["way"]):
		"fibre":
			return "" if agreed(state) == "fibre" else "did_fibre"
		"half":
			var box: String = MillGuide._present(state, MillWork.POST)
			if box == "m_half" and agreed(state) == "half":
				return ""
			return "" if box == "" else "did_old" if box == "m_half" else "did_new"
	return ""


## The switch or the router that was bought and hangs half way, as he is told about it.
static func box_kind(state: Dictionary) -> String:
	return SiteTalk.words("rolf/kinds/" + ("r5" if MillGuide._present(state, MillWork.POST) == "m_r5" else "s8"))


## He has said that he wants the bill.
static func has_asked_for_bill(state: Dictionary) -> bool:
	return _heard(state, "mill/after") or ["did_old", "did_new", "did_fibre"].any(func(line: String) -> bool: return _heard(state, "say/" + line)) \
			or (_did(state) == "" and _has_explained(state))


## How he asks for it, as a path in the file.
static func bill(state: Dictionary) -> String:
	var due: Array = state["firm"]["mill"]["due"]
	return "rolf/mill/bill_parts" if not due.is_empty() and int(due[0]["parts"]) > 0 else "rolf/mill/bill"


## What can be done about it is not said before the player has seen what is broken.
static func _about_the_storm(state: Dictionary) -> Array[String]:
	var mill: Dictionary = state["firm"]["mill"]
	var out: Array[String] = []
	if str(mill["storm"]) != MillJob.SEEN or bool(mill["mended"]) or not MillGuide.has_found(state):
		return out
	if MillGuide.dead_now(state) != "" or MillGuide._lacks_a_box(state):
		out.append("storm_new" if not MillGuide.is_glass(state) else "storm_new_glass" if bool(mill["exposed"]) else "storm_new_pulled")
	if not MillGuide.has_fibre(state):
		out.append("storm_fibre")
	if (mill["asked"] as Array).any(func(line: String) -> bool: return line.begins_with("storm_new")):
		out.assign(out.filter(func(line: String) -> bool: return not line.begins_with("storm_new")))
	out.assign(out.filter(func(line: String) -> bool: return not (mill["asked"] as Array).has(line)))
	return out


## The true answer to whether it will happen again.
static func _again(state: Dictionary) -> String:
	if not bool(state["firm"]["mill"]["exposed"]):
		return "again_no"
	return "again_old" if MillGuide.is_joined_by_fibre(state) else "again_can"


# ---------------------------------------------------------------------------
# On the phone, the day of the storm

static func phone_says(state: Dictionary) -> Array[String]:
	var mill: Dictionary = state["firm"]["mill"]
	var out: Array[String] = []
	if str(mill["storm"]) != MillJob.RANG:
		return out
	if not bool(mill["hit"]):
		return ["glass_left" if bool(mill["exposed"]) else "glass_yes", "glass_luck"]
	var saw: String = "storm_saw_office" if OutWork.is_ok(mill, MillWork.ORDERS) else "storm_saw"
	if not (mill["asked"] as Array).has(saw):
		out.append(saw)
	out.append("storm_come" if bool(mill["warned"]) else "storm_come_unpaid")
	return out


## What he says when the phone is answered, as paths under "phone_rolf/opening".
static func opening(state: Dictionary) -> Array[String]:
	var mill: Dictionary = state["firm"]["mill"]
	var asked: Array = mill["asked"]
	var out: Array[String] = ["hit" if bool(mill["hit"]) else "spared"]
	if not MillStorm.WARM.has(int(GameDate.of(int(mill["storm_day"]))["month"])):
		out.append("cold")
	if not bool(mill["hit"]):
		out.append("neighbour")
		return out + (["glass_told"] as Array[String] if asked.has("gain_lightning") else ["glass_length"] as Array[String] if asked.has("gain_length") else ["glass_asks"] as Array[String])
	var list: bool = OutWork.is_ok(mill, MillWork.ORDERS)
	out.append("no_internet" if list else "no_list" if OutWork.is_ok(mill, MillWork.INTERNET) else "neither")
	if bool(mill["warned"]):
		out.append("told_lightning")
	elif asked.has("gain_lightning"):
		out.append("told_glass" if MillGuide.is_glass(state) else "told_other")
	elif MillGuide.is_glass(state):
		out.append("told_nobody")
	else:
		out.append("told_box" if asked.has("worse_box") else "told_nothing" if asked.has("worse_nothing") else "told_nobody")
	return out


## What he goes on to say after a line, as paths under "rolf": the bill, and who he has given our number to.
static func more(state: Dictionary, topic: String) -> Array[String]:
	var out: Array[String] = []
	if topic in ["say/too_long", "say/counted", "say/worth_trying"]:
		var dry: String = _dry(state)
		if dry != "":
			out.append(dry)
		if _did(state) != "":
			out.append("rolf/mill/what_did_you_do")
			return out
	if topic == "mill/after" or topic in ["say/too_long", "say/counted", "say/worth_trying"] or topic.begins_with("say/did_"):
		out.append_array(_about_the_low(state))
		if (state["firm"]["mill"]["invoices"] as Array).is_empty():
			out.append(bill(state))
		return out
	if topic.begins_with("say/again_"):
		var bill: String = "both" if bool(state["firm"]["mill"]["warned"]) else "none" if (state["firm"]["mill"]["due"] as Array).is_empty() else "part"
		# With fibre between the houses it is the old cable nobody told him about.
		var said: Array[String] = _about_the_low(state)
		said.append_array(["rolf/mill/storm_bill_" + bill + ("_glass" if bill != "both" and MillGuide.is_glass(state) else ""), "rolf/sends_on"])
		return said
	return ["rolf/sends_on"] as Array[String] if topic.begins_with("say/glass_") else [] as Array[String]


## Somebody who has read the old cable in the shed hears one thing more when the length is spoken of. The cat is only in it for
## somebody who has seen her bowl.
static func _dry(state: Dictionary) -> String:
	var looked: Array = state["firm"]["mill"]["looked"]
	if not looked.has("old_cable"):
		return ""
	return "rolf/mill/stayed_cat" if looked.has("cat_bowl") else "rolf/mill/stayed"


## The fibre lies in the yard, where he drives.
static func _about_the_low(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if MillGlass.is_low(state):
		out.append("rolf/mill/low_fibre")
	return out


## The day it struck, as he says it.
static func when(state: Dictionary) -> String:
	var ago: int = int(state["firm"]["day"]) - int(state["firm"]["mill"]["storm_day"])
	var words: Dictionary = SiteTalk.at("phone_rolf/when")
	return str(words["today" if ago == 0 else "yesterday" if ago == 1 else "weekday" if ago < 7 else "later"]).format({"weekday": GameDate.of(int(state["firm"]["mill"]["storm_day"]))["weekday_name"]})


## What he says when he is told that it is finished and it is not.
static func not_yet(sim: NetworkSim) -> String:
	if MillWork.off(sim).has(MillWork.INTERNET):
		return SiteTalk.words("rolf/not_yet/internet")
	return SiteTalk.words("rolf/not_yet/" + str(MillWork.facts(sim)["list"]))
