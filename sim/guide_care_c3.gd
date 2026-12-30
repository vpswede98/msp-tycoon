class_name GuideCareC3
extends RefCounted
## What the friend wants next on the evenings after the Monday: the start lamp in our window, and what it sees. GuideCare asks here first. Like
## GuideCare it reads the state, names one step and changes nothing. step() is "" when nothing of this is going on.
## The words are in data/care_steps_c3.json, in the same shape as those of GuideCareC2.

const PATH := "res://data/care_steps_c3.json"
const STEPS: PackedStringArray = ["lamp_ask", "lamp_hang", "lamp_watch", "lamp_try", "lamp_server", "lamp_red", "lamp_call"]
## Where the player can only wait, or may leave everything as it is.
const IDLE: PackedStringArray = ["lamp_try", "lamp_server"]
## The steps that nobody says anything about.
const SILENT: PackedStringArray = []
## The reality note that belongs to a step.
const NOTES: Dictionary = {"lamp_watch": "watching", "lamp_try": "watching", "lamp_red": "watching", "lamp_server": "own_network"}
const NEW_SERVER := "server2"
const ITEM := "g240"
## How many days after the lamp was done he still speaks of a second server that nobody has ordered.
const OFFERS_FOR := 1
## Noted when the player has seen the lamp go dark and come back, with their own cable.
const TRIED := "lamp_tried"
const FIBRE := "o_fibre/lan"


static func file() -> Dictionary:
	return OutWork.read_file(PATH)["c3"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id)


# ---------------------------------------------------------------------------
# What is so

static func _care(state: Dictionary) -> Dictionary:
	return state["firm"]["care"]


static func _at(state: Dictionary) -> String:
	return str(state["place"]["at"])


## The start lamp, or {} before its evening.
static func lamp(state: Dictionary) -> Dictionary:
	return _care(state).get("lamp", {}) if GuideCare.is_on(state) else {}


static func watches(state: Dictionary) -> Array:
	return _care(state).get("watches", []) if GuideCare.is_on(state) else []


## Only the fourth lamp has something to watch. It has no green glass, so nobody sees it light up again.
static func is_only_last(state: Dictionary) -> bool:
	return not watches(state).is_empty() and watches(state).all(func(one: Dictionary) -> bool: return int(one["id"]) == Watch.MOST)


static func _with_state(state: Dictionary, wanted: String) -> Array:
	return watches(state).filter(func(one: Dictionary) -> bool: return str(one.get("state", "")) == wanted)


## Lars-Åke or Zeb is on the phone, or the one who called has not been helped yet. That evening is theirs.
static func _is_zebs_evening(state: Dictionary) -> bool:
	var away: Dictionary = GuideZeb.of(state).get("away", {})
	for key: String in ["boy", "form"]:
		if str((away.get(key, {}) as Dictionary).get("state", "")) in [ZebAway.RINGS, ZebAway.OPEN]:
			return true
	return false


## The last evening began because a lamp turned red. Otherwise nobody watched the clinic, and it began in the morning when they opened.
static func is_seen(state: Dictionary) -> bool:
	return str(_care(state)["stage"]) == Care.WATCHED and CareTalk.is_lamp_day(int(_care(state)["day"]))


## The watch that has turned red because of the clinic, or the first red one, or {}.
static func red_one(state: Dictionary) -> Dictionary:
	var red: Array = _with_state(state, Watch.NO)
	for one: Dictionary in red:
		if str(one["to"]) == GuideCare.clinic_ip(state):
			return one
	return red[0] if not red.is_empty() else {}


## The new server as it stands in the room, or {}.
static func _new_server(state: Dictionary) -> Dictionary:
	var found: Dictionary = (state["devices"] as Dictionary).get(NEW_SERVER, {})
	return found if bool(found.get("present", not found.is_empty())) else {}


static func _order(state: Dictionary) -> String:
	for one: Dictionary in state["firm"]["orders"] as Array:
		if str(one["item"]) == ITEM:
			return str(one["state"])
	return ""


## One end of a cable is in one of its two ports, whichever that is.
static func _has_new_one_a_cable(state: Dictionary) -> bool:
	return (_new_server(state).get("ports", {}) as Dictionary).values().any(func(one: Dictionary) -> bool: return bool(one.get("link", false)) or str(one.get("peer", "")) != "")


## Its own page has an address, and the cable is in that same port. A cable in the other one does not reach the page.
static func _is_new_one_going(state: Dictionary) -> bool:
	var ports: Array = (_new_server(state).get("ports", {}) as Dictionary).values()
	return ports.any(func(one: Dictionary) -> bool: return str(one.get("ip", "")) != "" and bool(one.get("link", false)))


static func _server_ip(state: Dictionary) -> String:
	return str(state["devices"][NetworkSim.SERVER]["ports"][NetworkSim.SERVER_PORT.get_file()]["ip"])


static func _peer(state: Dictionary, port: String) -> String:
	return str(state["devices"][port.get_slice("/", 0)]["ports"][port.get_slice("/", 1)]["peer"])


## Why the lamps in our office are dark, when it is one of the office's own cables: "dark" when one is out, "port" when the one from the fibre box
## is in the wrong port of the router, and otherwise "".
static func office_cut(state: Dictionary) -> String:
	if not _with_state(state, Watch.DARK).any(func(one: Dictionary) -> bool: return str(one.get("code", "")) == "OFFICE_OUT"):
		return ""
	var from_fibre: String = _peer(state, FIBRE)
	if from_fibre == "" or _peer(state, OutWork.OFFICE_PC + "/eth0") == "":
		return "dark"
	return "port" if from_fibre.begins_with(OutWork.OFFICE_ROUTER + "/") and from_fibre != OutWork.OFFICE_ROUTER + "/wan" else ""


## The player has pulled a cable to try the lamp. That is no fault to be told about as one.
static func is_trying(state: Dictionary) -> bool:
	return step(state) == "lamp_try" and office_cut(state) != ""


# ---------------------------------------------------------------------------
# The step

static func step(state: Dictionary) -> String:
	if lamp(state).is_empty() or GuideCareC2.is_in_the_night(state) or _is_zebs_evening(state):
		return ""
	match str(_care(state)["stage"]):
		Care.LAMP:
			return _after_the_lamp(state) if GuideCare._is_done(state, Care.LAMP) else _lamp(state)
		Care.WATCHED:
			return _after_the_lamp(state) if GuideCare._is_done(state, Care.WATCHED) else _watched(state)
	return ""


static func _lamp(state: Dictionary) -> String:
	if not _at(state) in [NetworkSim.GARAGE, OutWork.OFFICE]:
		return ""
	if not bool(lamp(state)["hangs"]):
		return "lamp_hang" if _at(state) == OutWork.OFFICE else "lamp_ask"
	return "lamp_watch"


static func _watched(state: Dictionary) -> String:
	if not is_seen(state):
		return "lamp_call" if bool(_care(state).get("rings", false)) and _at(state) in [NetworkSim.GARAGE, OutWork.OFFICE] else ""
	return str({NetworkSim.GARAGE: "lamp_red", OutWork.OFFICE: "lamp_call"}.get(_at(state), ""))


## None of this has to be done. The lamp is tried where it hangs, on the evening it was hung. The second server is a matter for the garage.
static func _after_the_lamp(state: Dictionary) -> String:
	var is_first: bool = str(_care(state)["stage"]) == Care.LAMP
	if _at(state) == OutWork.OFFICE:
		return "lamp_try" if is_first and GuideCare._is_today(state, Care.LAMP) and _with_state(state, Watch.NO).is_empty() else ""
	if _at(state) != NetworkSim.GARAGE:
		return ""
	if not _new_server(state).is_empty():
		if not _is_new_one_going(state):
			return "lamp_server"
		return "lamp_server" if is_first and _server_ip(state) != "" and not watches(state).any(func(one: Dictionary) -> bool: return str(one["from"]) == NEW_SERVER) else ""
	match _order(state):
		"arrived":
			return "lamp_server"
		"":
			return "lamp_server" if is_first and int(state["firm"]["day"]) - int(_care(state)["done"][Care.LAMP]) <= OFFERS_FOR else ""
	return ""


# ---------------------------------------------------------------------------
# What is said

static func variants(state: Dictionary, step_id: String) -> Array[String]:
	var out: Array[String] = []
	match step_id:
		"lamp_watch":
			if not _with_state(state, Watch.NO).is_empty():
				out.append("private" if Ip.is_private(Ip.parse(str(red_one(state)["to"]))) else "red")
			elif not _with_state(state, Watch.DARK).is_empty():
				out.append("dark")
			if _at(state) == NetworkSim.GARAGE:
				out.append("garage")
		"lamp_try":
			if office_cut(state) != "":
				out.append(office_cut(state))
			elif (state["firm"]["seen"] as Dictionary).has(TRIED):
				out.append("tried")
			if is_only_last(state):
				# The words for that lamp go first: "last_dark", then "dark".
				out.push_front("last" if out.is_empty() else "last_" + out[0])
		"lamp_server":
			if not _new_server(state).is_empty():
				if _is_new_one_going(state):
					out.append("asks")
				else:
					out.append("page" if _has_new_one_a_cable(state) else "ports")
			elif _order(state) == "arrived":
				out.append("arrived")
		"lamp_red":
			if str(red_one(state).get("label", "")) == "":
				out.append("bare")
		"lamp_call":
			if not is_seen(state):
				if _at(state) == OutWork.OFFICE:
					out.append("desk")
				out.append("birgitta")
	return out


## As GuideCare.texts() gives them: "say", "ask", "task", "where", "hints" and "note".
static func texts(state: Dictionary, step_id: String) -> Dictionary:
	var words: Dictionary = file()["steps"][step_id]
	var set_of: Array[String] = variants(state, step_id)
	var filled: Dictionary = values(state, step_id)
	var out: Dictionary = {}
	for key: String in GuideCare.PARTS:
		out[key] = GuideCare.fill(str(GuideCare._pick(words, set_of, key)), filled)
	var hints: Array = []
	for one: String in set_of:
		if hints.is_empty() and words.has(one + "_hints"):
			hints = words[one + "_hints"]
	if hints.is_empty() and words.has("hints") and not set_of.any(func(one: String) -> bool: return words.has(one + "_ask")):
		hints = words["hints"]
	out["hints"] = hints.map(func(one: String) -> String: return GuideCare.fill(one, filled)) if not hints.is_empty() else [out["ask"]]
	var note: String = str(GuideCare._pick(words, set_of, "note"))
	if note == "" and not set_of.has("birgitta"):  # nobody has to dial when somebody else calls
		note = str((file()["notes"] as Dictionary).get(step_id, ""))
	out["note"] = GuideCare.fill(note, filled)
	return out


## The label is in quotation marks, as the player wrote it.
static func values(state: Dictionary, step_id: String) -> Dictionary:
	var out: Dictionary = GuideCare.values(state, step_id)
	var red: Dictionary = red_one(state)
	out.merge({"clinic_phone": CareTalk.clinic_phone(), "g240_price": SchoolWork.kr(GuideCare._price(ITEM)), "server_ip": _server_ip(state),
			"asked": str(red.get("to", "")), "no": str(int(red.get("id", 1))), "label": "\"%s\"" % str(red.get("label", ""))}, true)
	return out


## What somebody who is somewhere else hears about a step that waits for them, or "".
static func waits(step_id: String) -> String:
	return str((file()["waits"] as Dictionary).get(step_id, ""))


## The id of the reality note for a step, or "". There is none about the two ports before the new server can be had.
static func note_of(state: Dictionary, step_id: String) -> String:
	if lamp(state).is_empty():
		return ""
	var id: String = str(NOTES.get(step_id, ""))
	if step_id == "lamp_server" and _new_server(state).is_empty() and _order(state) == "" and not (state["firm"]["price_list"] as Array).has(ITEM):
		return ""
	return id


# ---------------------------------------------------------------------------
# Where it happens

static func targets(state: Dictionary, step_id: String) -> Dictionary:
	var home: bool = _at(state) == NetworkSim.GARAGE
	match step_id:
		"lamp_ask", "lamp_red":
			return {"kind": "map", "place": OutWork.OFFICE}
		"lamp_hang":
			return {"kind": "thing", "thing": "start_lamp"}
		"lamp_watch":
			return {"kind": "pc", "device": "pc1" if home else OutWork.OFFICE_PC, "window": "server", "field": ""}
		"lamp_try":
			match office_cut(state):
				"dark":
					return GuideSites.targets(state, "office_wire_new")
				"port":
					return Guide._move_cable(state, FIBRE, [OutWork.OFFICE_ROUTER + "/wan"], false)
			return {"kind": "thing", "thing": "calendar" if variants(state, step_id).has("tried") else "start_lamp"}
		"lamp_server":
			var now: Array[String] = variants(state, step_id)
			if now.has("arrived"):
				return {"kind": "thing", "thing": "box"}
			if now.has("ports") or now.has("page"):
				return {"kind": "device", "device": NEW_SERVER}
			if now.has("asks"):
				return {"kind": "pc", "device": "pc1", "window": "server", "field": ""}
			return {"kind": "thing", "thing": "pricelist"}
		"lamp_call":
			return {"kind": "thing", "thing": "phone"}
	return {"kind": "none"}
