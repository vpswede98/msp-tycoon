class_name GuideUpdates
extends RefCounted
## What is next with an update for whoever is at the computer: the yellow box that lies there, put away, installing, stuck, or waiting for a restart.
##
## GuideCare and GuideCareC2 say which computers a step is about and how to get there. They know the state and nothing else. What the player has on the
## screen is not in the state, so the game says so in `here`:
##   "seat"   the computer the player sits at, or ""
##   "box"    how the yellow box there is: one of BOXES, or "" when there is none
##   "at_it"  the player stands in the same room as the computer, somewhere the card first has to lead to
## The words are "updates" in data/care_steps_c2.json.

const OPEN := "open"
const AWAY := "away"          ## clicked away, or under another window
const BUSY := "busy"          ## it is installing
const STUCK := "stuck"        ## it could not be fetched, and Why shows where that stopped
const REFUSED := "refused"    ## it was not installed, and the box says why
const DARK := "dark"          ## the computer is restarting
const BOXES: PackedStringArray = [OPEN, AWAY, BUSY, STUCK, REFUSED, DARK]
## The steps where our own computers are on the list as well, and nobody has to get up to do the one they sit at.
const ON_THE_LIST: PackedStringArray = ["rest_list", "rest_paper", "rest_plan", "rest_sent", "rest_missed", "rest_here"]


## The computers a step wants the update on, or a restart after it. [] when the step is about something else now.
static func devices_of(state: Dictionary, step_id: String) -> Array:
	match step_id:
		"paper_mill":
			return [saw()]
		"fix_one", "fix_two":
			return GuideCareC2._left_of(state, Array(GuideCareC2.PAIR))
		"rest_here":
			return [] if GuideCareC2._is_office_left(state) else GuideCareC2._left_at(state, str(state["place"]["at"]))
		"night_clean":
			var id: String = GuideCareC2._device_of(state, step_id)
			return [id] if id != "" and not GuideCareC2._is_ill(state, id) and not (GuideCareC2._is_to_fetch(state, id) and GuideCareC2._is_shut_off(state, id)) else []
	return GuideCareC2._left_at(state, str(state["place"]["at"])) if ON_THE_LIST.has(step_id) else []


static func saw() -> String:
	return str(Care.value("updates")["machine"])


## The first update, in the saw house, is one and the later one is two. Either of them waits for its own restart.
static func _waits(state: Dictionary, step_id: String, id: String) -> bool:
	return GuideCare.variants(state, step_id).has("restart") if step_id == "paper_mill" else GuideCareC2._waits(state, id)


## Birgitta wants to hear of it before anything there is restarted, and has not.
static func is_to_be_told(state: Dictionary, step_id: String) -> bool:
	return step_id in ["fix_one", "fix_two"] and not bool(state["firm"]["clinic"]["pause"])


## Which words are said now, or "" when those of the step are right as they are.
static func phase(state: Dictionary, step_id: String, here: Dictionary) -> String:
	if not GuideCare.is_on(state):
		return ""
	var seat: String = str(here.get("seat", ""))
	var box: String = str(here.get("box", ""))
	if seat != "" and box == DARK:
		return "dark"      # also when that was the last of it, and the step is another one already
	var devices: Array = devices_of(state, step_id)
	if devices.is_empty():
		return ""
	if seat == "":
		# What stops it from being fetched may be right there, and the step says what that is.
		if step_id != "paper_mill" or not bool(here.get("at_it", false)) or GuideCare.variants(state, step_id).has("online"):
			return ""
		return "sit_restart" if _waits(state, step_id, saw()) else "sit"
	var is_beside_it: bool = ON_THE_LIST.has(step_id) and step_id != "rest_here"
	if not devices.has(seat):
		return "" if is_beside_it else "up"
	if box == "" or (is_beside_it and box == AWAY):
		return ""
	if box == AWAY:
		return "away"
	if box == BUSY:
		return "busy"
	if _waits(state, step_id, seat):
		if is_to_be_told(state, step_id):
			return "tell"
		return "restart_told" if step_id in ["fix_one", "fix_two"] else "restart"
	return {STUCK: "stuck", REFUSED: "refused"}.get(box, "install")


## {"where", "ask"}: the card, and what Jocke says when he is asked. {} when those of the step are right as they are. `where` is what the card would say.
static func texts(state: Dictionary, step_id: String, here: Dictionary, where: String = "") -> Dictionary:
	var now: String = phase(state, step_id, here)
	if now == "":
		return {}
	var words: Dictionary = GuideCareC2.file()["updates"]
	if now == "up":
		# Somebody to talk to has been put after the way out of the chair already.
		var up: String = str(words["up_where"])
		return {"where": where if where.begins_with(up.get_slice(" {", 0)) else up.format({"where": where}), "ask": ""}
	var filled: Dictionary = {"device": GuideCareC2._name(str(here["seat"])) if str(here.get("seat", "")) != "" else ""}
	return {"where": GuideCare.fill(str(words[now + "_where"]), filled), "ask": GuideCare.fill(str(words[now + "_ask"]), filled)}
