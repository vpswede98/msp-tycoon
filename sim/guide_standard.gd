class_name GuideStandard
extends RefCounted
## What Jocke wants next on the day the paper is written: write it, send it with somebody or go there with it, change what did not hold, and put it on the wall. It reads the
## state, names one step and changes nothing. GuideSpring asks it when January is over. While the player is at one of the homes, or has the paper open, the card is
## StandardPlay's. The words are in data/site_steps.json, and those that depend on who goes in data/standard_day.json.

const STEPS: PackedStringArray = ["way_write", "way_send", "way_change", "way_there", "way_hang"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("standard", {}) as Dictionary


static func step(state: Dictionary) -> String:
	var how: Dictionary = of(state)
	if not how.has("story") or not str(state["place"]["at"]) in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ""
	if str(how["at"]) != "":
		return "way_there"
	if str(how["story"]["stage"]) == StandardDay.OVER:
		return "way_hang" if not bool(how["story"]["hangs"]) and int(how["version"]) > 0 else ""
	if open_places(how).is_empty():
		return ""
	if int(how["version"]) == 0:
		return "way_write"
	return "way_send" if open_places(how).any(func(home: Dictionary) -> bool: return needs_paper(how, home)) else "way_change"


## The homes where something is left and somebody has time to go there today.
static func open_places(how: Dictionary) -> Array:
	return (how["places"] as Array).slice(1).filter(func(home: Dictionary) -> bool:
		return not bool(home["works"]) and (how["story"]["late"][home["id"]] as Dictionary).values().has(""))


## The last paper has not been there, or there was no time for all of it.
static func needs_paper(how: Dictionary, home: Dictionary) -> bool:
	return (int(home["version"]) != int(how["version"]) or not (home["left"] as Array).is_empty()) and str(how["story"]["late"][home["id"]][how["who"]]) == ""


static func values(state: Dictionary) -> Dictionary:
	var how: Dictionary = of(state)
	var texts: Dictionary = StandardDay.value("card")
	var alone: bool = bool(how["story"]["alone"])
	var which: Array = open_places(how)
	if step(state) == "way_send":
		which = which.filter(func(home: Dictionary) -> bool: return needs_paper(how, home))
	var names: Array = which.map(func(home: Dictionary) -> String: return str(home["name"]))
	var with: Dictionary = {"who": how["called"], "places": GuideAuction._together(names), "version": how["version"],
			"work": texts["work"]["zeb" if str((state["firm"].get("zeb", {}) as Dictionary).get("stage", "")) == Zeb.WORKS else "none"]}
	var out: Dictionary = {"way_way": "" if str(state["place"]["at"]) == OutWork.OFFICE else str(SpringJob.words("card")["way_to_office"]), "way_places": with["places"], "way_there": _there(how)}
	for key: String in texts["alone"]:
		out["way_" + key] = str(texts["alone" if alone else "ours"][key]).format(with)
	return out


static func _there(how: Dictionary) -> String:
	for home: Dictionary in how["places"]:
		if str(home["id"]) == str(how["at"]):
			return str(home["name"])
	return ""


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	if step_id == "way_there" or str(state["place"]["at"]) == OutWork.OFFICE:
		return {"kind": "thing", "thing": "how_paper"}
	return {"kind": "map", "place": OutWork.OFFICE}
