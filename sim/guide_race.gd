class_name GuideRace
extends RefCounted
## What Jocke wants next about race day: the cable that has to be ordered, the lamp, the morning in the gravel pit, what stopped and what is left when it has
## been won. Like the other guides it reads the state, names one step and changes nothing. step() is "" when nothing of it is going on where the player is.
## The words are with those of GuideSites, in data/site_steps.json.
##
## Every step is read from what is so. A cable that goes another way, or one longer cable instead of a switch, never brings a step for the way he had thought of.
## Nobody says what goes round before the player has looked.

const STEPS: PackedStringArray = ["race_order", "race_lamp", "race_go", "race_meet", "race_hut", "race_laptop", "race_finish", "race_times", "race_kiosk", "race_cards", "race_sheet", "race_plug_back", "race_look",
		"race_start", "race_heats", "race_mend", "race_storm", "race_storm_known", "race_again", "race_both", "race_spare", "race_twice", "race_final", "race_last", "race_stopped", "race_roll", "race_pay", "race_home", "race_yellow"]
const IDLE: PackedStringArray = ["race_heats", "race_again", "race_last"]
const NOTES: Dictionary = {"race_storm_known": "spanning_tree", "race_both": "spanning_tree", "race_spare": "spanning_tree", "race_twice": "spanning_tree", "race_yellow": "spanning_tree"}
## Said once, and then never again. In what the player has seen.
const YELLOW := "yellow_lamp"
## The things that can be cabled at each place, and the hole in the switch that stands there.
const PLACE_OF: Dictionary = {"t_laptop": "caravan", "t_times": "finish", "t_cards": "kiosk"}


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("race", {}) as Dictionary


## The yellow lamp keeps nobody there. It is told when there is nothing else, and going home leads as far as without it.
static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id) or step_id == "race_yellow"


static func is_at_it(state: Dictionary) -> bool:
	return str((state.get("place", {}) as Dictionary).get("at", "")) == RaceDay.SITE


## At the gravel pit nothing else can be done, and that morning nothing else is spoken of.
static func is_first(state: Dictionary) -> bool:
	return is_at_it(state) or str(of(state).get("state", "")) == RaceDay.READY


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if is_at_it(state):
		return _on_the_field(state, its)
	var at: String = str(state["place"]["at"])
	match str(its.get("state", "")):
		RaceDay.READY:
			return "race_go"
		RaceDay.TOLD:
			if bool(its["can_order"]) and at in [NetworkSim.GARAGE, OutWork.OFFICE]:
				return "race_order"
			if at == OutWork.OFFICE and bool(its["has_lamp"]) and str(its["lamp"]) == "":
				return "race_lamp"
	return "race_yellow" if at == NetworkSim.GARAGE and is_yellow_new(state) else ""


## A port in the garage waits with its amber lamp, and he has not told what that is. He does when there is a race day to come: before that it would be an
## answer to something nobody has asked.
static func is_yellow_new(state: Dictionary) -> bool:
	return str(of(state).get("state", RaceDay.NONE)) in [RaceDay.TOLD, RaceDay.OVER] and not (state["firm"]["seen"] as Dictionary).has(YELLOW) and yellow_port(state) != ""


static func yellow_port(state: Dictionary) -> String:
	for id: String in state["devices"]:
		var device: Dictionary = state["devices"][id]
		if str(device["site"]) != NetworkSim.GARAGE or str(device["kind"]) != "switch":
			continue
		for port: String in device["ports"]:
			if (device["ports"][port] as Dictionary).has("waits"):
				return id + "/" + port
	return ""


static func _on_the_field(state: Dictionary, its: Dictionary) -> String:
	var all: bool = bool(its["all"])
	match str(its["state"]):
		RaceDay.MORNING:
			if not (its["said"] as Array).has("micke/" + RaceDay.MORNING) and (its["roads"] as Array).is_empty():
				return "race_meet"
			return "race_start" if all else _what_is_missing(state, its)
		RaceDay.HEATS:
			return "race_heats" if all else _what_is_missing(state, its)
		RaceDay.STORM:
			if (its["ring"] as Array).is_empty():
				return _what_is_missing(state, its)
			return "race_storm_known" if (state["firm"]["seen"] as Dictionary).has(RaceDay.RING_SEEN) else "race_storm"
		RaceDay.MENDED:
			return "race_again" if all else _what_is_missing(state, its)
		RaceDay.BREAK:
			if not (its["ring"] as Array).is_empty():
				return "race_twice"
			if not all:
				return _what_is_missing(state, its)
			if int(its["loose"]) < 0 or not (its["waits"] as Array).is_empty() or int(its["storms"]) > 1 or second_way(its).is_empty():
				return "race_final"
			return "race_spare" if bool(its["big_in"]) else "race_both"
		RaceDay.FINAL:
			if not (its["ring"] as Array).is_empty():
				return "race_twice"
			if all:
				return "race_last"
			return "race_stopped" if int(its["beat"]) == 1 and not _crushed(its).is_empty() and not loose_plug(its).is_empty() else _what_is_missing(state, its)
		RaceDay.EVENING:
			if not (its["roads"] as Array).is_empty():
				return "race_roll"
			return "race_home" if bool(its["paid"]) else "race_pay"
	return "race_look"


static func _what_is_missing(state: Dictionary, its: Dictionary) -> String:
	var works: Dictionary = its["works"]
	var at: Dictionary = its["at"]
	if not (its["ring"] as Array).is_empty() and (str(its["state"]) == RaceDay.MENDED or (state["firm"]["seen"] as Dictionary).has(RaceDay.RING_SEEN)):
		return "race_storm_known"
	if broken_road(its) >= 0:
		return "race_mend"
	# One place at a time: the cable there first, and then what stands there, or the player walks the same way twice.
	for one: Array in [["caravan", "page", RaceDay.LAPTOP, "race_hut", "race_laptop"], ["finish", "times", RaceDay.TIMES, "race_finish", "race_times"], ["kiosk", "cards", RaceDay.CARDS, "race_kiosk", "race_cards"]]:
		if bool(works[one[1]]):
			continue
		if not at.has(one[0]):
			return "race_plug_back" if not loose_plug(its).is_empty() else str(one[3])
		if str(state["devices"][one[2]]["ports"]["eth0"]["peer"]) == "":
			return one[4]
	if not bool(works["sheet"]) and str(state["devices"][RaceDay.SCREEN]["ports"]["eth0"]["peer"]) == "":
		return "race_sheet"
	return "race_look"


## True when this cable leads from where the internet is to a place that has not got it. One that does not would close a ring, or join two places
## that both have nothing, so Jocke never asks for it.
static func _leads_on(its: Dictionary, road: Dictionary) -> bool:
	var at: Dictionary = its["at"]
	if at.has(road["from"]) == at.has(road["to"]):
		return false
	return not bool(its["works"]["sheet"]) or not "sheet" in [road["from"], road["to"]]


## The cable that was driven over and has to be joined now, or -1.
static func broken_road(its: Dictionary) -> int:
	for road: Dictionary in its["roads"]:
		if bool(road["broken"]) and _leads_on(its, road):
			return int(road["id"])
	return -1


## The whole cable with a plug out that brings something back when it goes in: {"road", "end", "spot"}, or {}. One of the player's own first.
static func loose_plug(its: Dictionary) -> Dictionary:
	return _plug_of(its, func(road: Dictionary) -> bool: return _leads_on(its, road))


## The one that would be a second way to somewhere that has one: what the switch with settings is for. Or {}.
static func second_way(its: Dictionary) -> Dictionary:
	return _plug_of(its, func(road: Dictionary) -> bool: return (its["at"] as Dictionary).has(road["from"]) and (its["at"] as Dictionary).has(road["to"]))


## The plug a step is about.
static func plug_of_step(its: Dictionary, step_id: String) -> Dictionary:
	return second_way(its) if step_id == "race_spare" else loose_plug(its) if step_id in ["race_plug_back", "race_stopped"] else {}


static func _plug_of(its: Dictionary, wanted: Callable) -> Dictionary:
	for by: String in [RaceRoads.YOU, RaceRoads.BENGAN]:
		for road: Dictionary in its["roads"]:
			if str(road["by"]) != by or bool(road["broken"]) or int(road["cable"]) >= 0 or not bool(wanted.call(road)):
				continue
			return {"road": int(road["id"]), "end": "a" if str(road["a"]) == "" else "b", "spot": str(road["from" if str(road["a"]) == "" else "to"])}
	return {}


static func _road(its: Dictionary, id: int) -> Dictionary:
	for road: Dictionary in its["roads"]:
		if int(road["id"]) == id:
			return road
	return {}


## The one the car in the final went over, as long as it is not joined.
static func _crushed(its: Dictionary) -> Dictionary:
	var road: Dictionary = _road(its, int(its["crushed"]))
	return road if bool(road.get("broken", false)) else {}


## Before what can wait, and not before somebody who is in trouble or on the phone.
static func goes_before(state: Dictionary, other: String) -> bool:
	var own: String = step(state)
	return own != "" and (Guide.is_idle(other) or (own != "race_yellow" and GuideAuction.CAN_WAIT.has(other)))


# ---------------------------------------------------------------------------
# What the texts say of it

static func _cables_text(count: int) -> String:
	var texts: Array = RaceDay.words()["left"]
	return str(texts[count]) if count < texts.size() else "%d cables" % count


static func values(state: Dictionary, step_id: String) -> Dictionary:
	var its: Dictionary = of(state)
	if step_id == "race_yellow":
		var port: String = yellow_port(state)
		return {"race_port": port.get_slice("/", 1), "race_switch": str(state["devices"][port.get_slice("/", 0)]["name"]) if port != "" else ""}
	var spots: Dictionary = RaceDay.words()["spots"]
	var out: Dictionary = {"race_date": str(its["date"]), "race_kr": SchoolWork.kr(int(its["kr"])), "race_missing": str(its.get("missing", "")), "race_left": _cables_text((its["roads"] as Array).size()), "race_gone": RaceDay.gone_text(its.get("works", {})), "race_spot": "", "race_from": "", "race_to": ""}
	if not RaceDay.THERE.has(str(its["state"])):
		return out
	var plug: Dictionary = plug_of_step(its, step_id)
	var about: Dictionary = _road(its, broken_road(its)) if step_id == "race_mend" else _crushed(its) if step_id == "race_stopped" else _road(its, int(its["loose"])) if step_id == "race_again" else _road(its, int(plug.get("road", -1)))
	if not about.is_empty():
		out.merge({"race_from": spots[about["from"]], "race_to": spots[about["to"]]}, true)
	if not plug.is_empty():
		out["race_spot"] = str(spots[plug["spot"]])
	return out


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"race_order":
			return {"kind": "thing", "thing": "pricelist"} if str(state["place"]["at"]) == NetworkSim.GARAGE else {"kind": "map", "place": NetworkSim.GARAGE}
		"race_lamp":
			return {"kind": "thing", "thing": "race_lamp"}
		"race_go":
			return {"kind": "map", "place": RaceDay.SITE}
		"race_meet", "race_start", "race_final":
			return {"kind": "person", "who": "micke"}
		"race_pay":
			return {"kind": "person", "who": "lasse"}
		"race_yellow":
			return {"kind": "thing", "thing": "race_yellow"}
	return {"kind": "none"} if not owns(step_id) or IDLE.has(step_id) or step_id in ["race_storm", "race_storm_known"] else {"kind": "thing", "thing": step_id}
