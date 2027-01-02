class_name GuideZeb
extends RefCounted
## What the friend wants next when Zeb has written, rings, or is on the phone. Like GuideSites it reads the state, names one step and changes
## nothing. The words are in data/site_steps.json. step() is "" when there is nothing of it now.

const STEPS: PackedStringArray = ["zeb_asks", "zeb_rings", "zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road", "zeb_works", "zeb_left", "zeb_wait", "zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send", "zeb_lost", "zeb_notes", "zeb_mum",
		"zeb_boy_rings", "zeb_boy_left", "zeb_boy_him", "zeb_boy_other", "zeb_boy_box", "zeb_boy_lamp", "zeb_boy_label", "zeb_boy_neighbour", "zeb_boy_city", "zeb_boy_tell", "zeb_form"]
## Whoever does not want him goes home from "zeb_lost" as well.
const IDLE: PackedStringArray = ["zeb_wait", "zeb_lost"]
## The paper with what a customer has written down, as a thing in the room.
const NOTE := "zeb_note"
## The papers on the hooks can wait until he has got his answer.
const PAPERS: PackedStringArray = ["errands_read", "errands_pick", "errands_left", "errand_tomas", "errand_ingegerd"]


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("zeb", {}) as Dictionary


## He has been talked through a customer today, and has gone home.
static func has_helped_today(state: Dictionary) -> bool:
	return (of(state).get("calls", []) as Array).any(func(one: Dictionary) -> bool: return int(one["day"]) == int(state["firm"]["day"]))


## He has been at a customer's for us at some time, or one of them has called while he was away.
static func has_worked(state: Dictionary) -> bool:
	return not (of(state).get("calls", []) as Array).is_empty() or not _boy(state).is_empty()


## Lars-Åke has been told today that the city network is mending his line.
static func is_line_being_mended(state: Dictionary) -> bool:
	return str(_boy(state).get("state", "")) == ZebAway.DONE and int(_boy(state).get("day", -1)) == int(state["firm"]["day"])


static func _boy(state: Dictionary) -> Dictionary:
	return (of(state).get("away", {}) as Dictionary).get("boy", {}) as Dictionary


static func step(state: Dictionary) -> String:
	var zeb: Dictionary = of(state)
	if zeb.is_empty():
		return ""
	var call: Dictionary = zeb["call"]
	if not call.is_empty():
		if not str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]:
			return "zeb_left"
		if bool(call["works"]):
			return "zeb_works"
		if bool(call.get("notes_pick", false)):
			return "zeb_notes"
		if bool(call["paper"]):
			return "zeb_his_drawing" if bool(call["idea"]) else "zeb_on_paper"
		return "zeb_on_road" if str(call["at"]) == "" and str(call["id"]) == "two" else "zeb_on_phone"
	# His mother calls the firm on an evening of her own.
	if str((zeb.get("mum", {}) as Dictionary).get("state", "")) == "rings":
		return "zeb_mum"
	var away: String = _while_he_is_away(state)
	if away != "":
		return away
	if not (zeb.get("wants", {}) as Dictionary).is_empty():
		var wants: Dictionary = zeb["wants"]
		if bool(wants["heard"]):
			return "zeb_send"
		if str(wants["how"]) == "call":
			return "zeb_customer" if bool(wants["rings"]) else ""
		return "zeb_read_" + str(wants["how"])
	if bool(zeb["rings"]):
		return "zeb_rings"
	# The evening a customer called in vain, while his mail can be answered.
	if int((zeb.get("lost", {}) as Dictionary).get("day", -1)) == int(state["firm"]["day"]) and str(zeb["stage"]) != Zeb.WORKS and not (zeb["offers"] as Array).is_empty():
		return "zeb_lost"
	if str(zeb["stage"]) == Zeb.ASKED:
		return "zeb_asks"
	return "zeb_wait" if str(zeb["stage"]) == Zeb.WORKS and int(zeb["ring_day"]) > int(state["firm"]["day"]) else ""


## The day of his exam, when Lars-Åke calls, and what Zeb calls about before Christmas: see ZebAway. "" while there is nothing of it.
static func _while_he_is_away(state: Dictionary) -> String:
	var away: Dictionary = of(state).get("away", {})
	var boy: Dictionary = away.get("boy", {})
	match str(boy.get("state", "")):
		ZebAway.RINGS:
			return "zeb_boy_rings"
		ZebAway.OPEN:
			return _outside_in(state, boy)
	return "zeb_form" if str((away.get("form", {}) as Dictionary).get("state", "")) == ZebAway.RINGS else ""


## From our end to theirs. With the address and the box in the folder nobody has to look for them. The city network wants to hear of the neighbour
## too, so nobody is sent there before that.
static func _outside_in(state: Dictionary, boy: Dictionary) -> String:
	var asked: Array = boy["asked"]
	var seen: Array = boy["seen"]
	if not _is_at_a_phone(state):
		return "zeb_boy_left"
	if asked.has(ZebAway.CITY):
		return "zeb_boy_tell"
	if (boy["folder"] as Dictionary).is_empty():
		# Whoever has read the lamps aloud has found the box.
		if asked.has(ZebAway.LAMP):
			return "zeb_boy_label"
		return "zeb_boy_lamp" if asked.has(ZebAway.BOX) else "zeb_boy_box"
	var ping: String = ""
	if not seen.has("him"):
		ping = "zeb_boy_him"
	elif not seen.has("other") and not (of(state)["notes"] as Array).has(ZebAway.OUTSIDE):
		ping = "zeb_boy_other"
	elif not seen.has("neighbour"):
		ping = "zeb_boy_neighbour"
	if ping == "":
		return "zeb_boy_city"
	return ping if str(state["place"]["at"]) == NetworkSim.GARAGE or _has_desk(state) else "zeb_boy_left"


static func _is_at_a_phone(state: Dictionary) -> bool:
	return str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]


## Whether this goes before `other`. While he is on the phone nothing else does. He rings when there is nothing to do but wait.
static func goes_before(own: String, other: String) -> bool:
	if own == "":
		return false
	if own in ["zeb_asks", "zeb_rings", "zeb_mum", "zeb_customer", "zeb_read_mail", "zeb_read_note", "zeb_send", "zeb_lost"] and PAPERS.has(other):
		return true
	if (own.begins_with("zeb_boy_") or own == "zeb_form") and PAPERS.has(other):
		return true
	if own == "zeb_lost":
		return Guide.is_idle(other)
	return own in ["zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road", "zeb_notes", "zeb_works", "zeb_left"] or (Guide.is_idle(other) and (not IDLE.has(own) or other in ["stage_end", "quiet_garage", "quiet_office", "quiet_clinic"]))


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"zeb_asks", "zeb_lost":
			return {"kind": "pc", "device": "pc1" if str(state["place"]["at"]) == NetworkSim.GARAGE else "o_pc", "window": "mail", "field": ""}
		"zeb_rings", "zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road", "zeb_notes", "zeb_works", "zeb_mum", "zeb_customer", "zeb_send", \
				"zeb_boy_rings", "zeb_boy_box", "zeb_boy_lamp", "zeb_boy_label", "zeb_boy_city", "zeb_boy_tell", "zeb_form":
			return {"kind": "thing", "thing": "phone"}
		"zeb_boy_him", "zeb_boy_other", "zeb_boy_neighbour":
			return {"kind": "pc", "device": "pc1" if str(state["place"]["at"]) == NetworkSim.GARAGE else OutWork.OFFICE_PC, "window": "console", "field": ""}
		"zeb_left", "zeb_boy_left":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"zeb_read_mail":
			if GuideSites.has_mail_here(state):
				return {"kind": "pc", "device": "pc1" if str(state["place"]["at"]) == NetworkSim.GARAGE else "o_pc", "window": "mail", "field": ""}
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"zeb_read_note":
			if str(state["place"]["at"]) == NetworkSim.GARAGE or _has_desk(state):
				return {"kind": "thing", "thing": NOTE}
			return {"kind": "map", "place": NetworkSim.GARAGE}
	return {"kind": "thing", "thing": "calendar"} if GuideSites.has_calendar(state) else {"kind": "none"}


## We are at our rented office and there is a desk there, so what Jocke has written down lies on it.
static func _has_desk(state: Dictionary) -> bool:
	return str(state["place"]["at"]) == OutWork.OFFICE and str(((state["firm"] as Dictionary).get("office", {}) as Dictionary).get("desk", "")) != ""


static func values(state: Dictionary) -> Dictionary:
	var zeb: Dictionary = of(state)
	if zeb.is_empty():
		return {}
	var prices: Dictionary = {}
	for one: Dictionary in (zeb["call"] as Dictionary).get("bag", []) as Array:
		prices[str(one["item"])] = int(one["price"])
	var hint: Dictionary = (zeb["call"] as Dictionary).get("hint", {})
	var wants: Dictionary = zeb.get("wants", {})
	if not wants.is_empty():
		prices.merge({"wants_who": wants["called"], "wants_place": wants["place"], "wants_day": str(GameDate.of(int(wants["day"]))["text"]),
				"wants_at": "on the desk" if str(state["place"]["at"]) != NetworkSim.GARAGE and _has_desk(state) else "on the bench"})
	prices.merge(_numbers_outside(zeb))
	var lost: Dictionary = zeb.get("lost", {})
	return prices.merged({"lost_hours": str(lost.get("hours", "")), "lost_pays": str(int(lost.get("amount", 0))), "hint_thing": str(hint.get("thing", "")), "hint_box": str(hint.get("box", "")), "zeb_place": str(zeb["from"]), "zeb_sent": str(zeb["sent_to"]), "zeb_day": str(GameDate.of(int(zeb["ring_day"]))["text"]) if int(zeb["ring_day"]) >= 0 else ""})


## What is typed in while Lars-Åke waits: his address and the neighbour's, once they are known, and the city network's own.
static func _numbers_outside(zeb: Dictionary) -> Dictionary:
	var boy: Dictionary = (zeb.get("away", {}) as Dictionary).get("boy", {})
	if str(boy.get("state", "")) != ZebAway.OPEN:
		return {}
	var his: Dictionary = (boy["folder"] as Dictionary).get(str(ZebAway.value("customer")), {})
	var near: Dictionary = (boy["folder"] as Dictionary).get(ZebAlone.BEFORE, {})
	return {"city_ip": OutWork.read_file("res://data/isp.json")["gateway"], "ip": str(his.get("address", "")), "box": str(his.get("box", "")),
			"near_ip": str(near.get("address", "")), "near_box": str(near.get("box", ""))}
