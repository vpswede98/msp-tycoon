class_name GuideConsole
extends RefCounted
## What the friend wants next with the second-hand switch in our office: its plug, the blue cable, a way in, a name of our own, and whether it
## still has it when the plug has been out. It is told by what the switch is now, never by what was typed or in which order, and once it has
## come back with a name of ours it is never spoken of again. Like the other guides it reads the state, names one step and changes nothing.
## step() is "" when nothing of it is going on where the player is.
##
## GuideCare hands over here for the words, which are in data/console_steps.json. docs/CONSOLE_BUILD.md, section 2, is the contract.

const PATH := "res://data/console_steps.json"
const STEPS: PackedStringArray = ["console_go", "console_plug", "console_cable", "console_open", "console_name", "console_save", "console_restart", "console_done"]
## From the garage it is only offered, so the evenings pass as they do without it.
const IDLE: PackedStringArray = ["console_go", "console_done"]
## What it is offered instead of in the garage: the evenings when nothing else is said. Whatever is waited for has its own words.
const QUIET: PackedStringArray = ["quiet_garage", "quiet_office", "auction_after"]
const NOTE := "command_line"
## The step whose answer is for whoever asks: that the name is not saved is found out by the plug. When it comes back he says what he said the first time.
const FOUND_OUT := "console_save"
const PC := "o_pc"


static func file() -> Dictionary:
	return OutWork.read_file(PATH)["console"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func is_idle(step_id: String) -> bool:
	return IDLE.has(step_id)


static func box(state: Dictionary) -> Dictionary:
	return (state.get("devices", {}) as Dictionary).get(Auction.K24, {}) as Dictionary


static func _has_seen(state: Dictionary, key: String) -> bool:
	return (state["firm"]["seen"] as Dictionary).has(key)


## It has a name of ours, and comes back with the same one when its plug has been out.
static func is_saved(state: Dictionary) -> bool:
	return Console.is_ours(_saved_name(state)) and _saved_name(state) == str(box(state)["called"])


static func _saved_name(state: Dictionary) -> String:
	return str((box(state).get("startup", {}) as Dictionary).get("called", ""))


static func step(state: Dictionary) -> String:
	var its: Dictionary = box(state)
	if not Console.is_open() or not bool(its.get("present", false)):
		return ""
	var at: String = str(state["place"]["at"])
	if _has_seen(state, Console.CAME_BACK):
		return "console_done" if at == OutWork.OFFICE and int(its["started"]["day"]) == int(state["firm"]["day"]) and is_saved(state) and bool(its["plugged"]) else ""
	if at == NetworkSim.GARAGE:
		return "console_go"
	if at != OutWork.OFFICE:
		return ""
	if not bool(its["plugged"]):
		return "console_plug"
	if is_saved(state):
		return "console_restart"  # no cable is needed for that
	if Console.is_ours(str(its["called"])) and Console.is_ours(_saved_name(state)):
		return "console_save"  # it has a new name again, and comes back with one of ours whatever is done next
	if str(its["console_to"]) == "":
		return "console_cable"
	if str(its["console"]) == "locked":
		return "console_open"
	return "console_save" if Console.is_ours(str(its["called"])) else "console_name"


## No other job waits for it. Whoever has put its plug in and stands there is told how it goes on before what lies there until tomorrow, but not
## before a customer who cannot get in.
static func goes_before(state: Dictionary, other: String) -> bool:
	var own: String = step(state)
	if own == "":
		return false
	if QUIET.has(other):
		return own == "console_done" or bool(box(state)["plugged"]) or not _is_end_told(state)
	if IDLE.has(own):
		return false
	return Guide.is_idle(other) or (bool(box(state)["plugged"]) and GuideAuction.CAN_WAIT.has(other) and Guide.in_trouble(state) == "")


## On the evening the story has come as far as it goes that is said, and nothing else. See SiteLines for its words. The evenings after it are free.
static func _is_end_told(state: Dictionary) -> bool:
	var firm: Dictionary = state["firm"]
	return bool((firm.get("rest", {}) as Dictionary).get("over", false)) and not (firm["months"] as Array).is_empty() \
			and int(firm["months"][-1]["day"]) == int(firm["day"]) and not _has_seen(state, Firm.STORY_OVER)


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"console_go":
			return {"kind": "map", "place": OutWork.OFFICE}
		"console_plug", "console_save", "console_restart":
			return {"kind": "thing", "thing": "k24_plug"}
		"console_cable":
			return {"kind": "thing", "thing": "blue_cable"}
		"console_open":
			return {"kind": "device", "device": PC} if knows_password(state) or not _has_seen(state, Console.ASKED) else {"kind": "thing", "thing": "k24_button"}
		"console_name":
			return {"kind": "device", "device": PC}
		"console_done":
			return {"kind": "thing", "thing": "calendar"}
	return {"kind": "none"}


# ---------------------------------------------------------------------------
# What is said

static func knows_password(state: Dictionary) -> bool:
	return bool(GuideAuction.of(state).get("password", false))


## The sets of words that hold now, the one that fits best first, as in GuideCare.variants().
static func variants(state: Dictionary, step_id: String) -> Array[String]:
	var out: Array[String] = []
	match step_id:
		"console_go":
			if _came_today(state):
				out.append("today")
		"console_plug":
			if int(box(state)["started"]["day"]) >= 0:
				out.append("again")
			elif _came_today(state):
				out.append("today")
		"console_open":
			if knows_password(state):
				out.append("known")
			elif _has_seen(state, Console.ASKED):
				out.append("asked")
		"console_name":
			if wants_old_password(state) and str(box(state)["console"]) == "":
				out.append("in")
			if _has_seen(state, Console.FORGOT):
				out.append("forgot")
			if str(box(state)["called"]) == "":
				out.append("blank")
	return out


## The way home from Gävle ends in our office, with the switch already on the counter.
static func _came_today(state: Dictionary) -> bool:
	return GuideAuction.step(state) == "auction_after" and (GuideAuction.of(state)["owns"] as Array).has(Auction.SWITCH_LOT)


## In the shape GuideCare.texts() gives. Why a name is gone is in what he answers, never in what he says by himself.
static func texts(state: Dictionary, step_id: String) -> Dictionary:
	var words: Dictionary = file()["steps"][step_id]
	var set_of: Array[String] = variants(state, step_id)
	var filled: Dictionary = values(state)
	var out: Dictionary = {}
	for key: String in GuideCare.PARTS:
		out[key] = GuideCare.fill(str(GuideCare._pick(words, set_of, key)), filled)
	out["hints"] = [out["ask"]]
	if words.has("hints") and not set_of.any(func(one: String) -> bool: return words.has(one + "_ask")):
		out["hints"] = (words["hints"] as Array).map(func(one: String) -> String: return GuideCare.fill(one, filled))
	out["note"] = GuideCare.fill(str(GuideCare._pick(words, set_of, "note")), filled)
	return out


## What the card says to whoever already sits at that computer. When the window is open it is only what is wanted, never the way there. "" when it
## has nothing else to say than to somebody who stands.
static func where_sitting(state: Dictionary, step_id: String, is_open: bool) -> String:
	if not owns(step_id):
		return ""
	return GuideCare.fill(str(GuideCare._pick(file()["steps"][step_id], variants(state, step_id), "open_where" if is_open else "seated_where")), values(state))


static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = box(state)
	var out: Dictionary = {"called": str(its.get("called", "")), "now": str(its.get("called", "")) if str(its.get("called", "")) != "" else str(its["model"]).to_upper(),
			"password": str(GuideAuction.of(state).get("password_text", "")), "suggested": suggested(state), "auction_brought": "", "enter": "enable", "lost": "", "lost_card": "", "old_way_in": ""}
	if wants_old_password(state):
		# Whoever types on the note's lines is asked for it after the first one, for as long as nobody has taken it away.
		out["enter"] = "enable\n" + CliSession.old_password()
		out["old_way_in"] = out["enter"]
	elif str(its.get("console", "")) == "asks":
		for key: String in ["lost", "lost_card"]:
			out[key] = " " + str(file()[key])
	if not GuideAuction.of(state).is_empty():
		out["auction_brought"] = GuideAuction.values(state)["auction_brought"]
	return out


## We have got in to it with the old firm's password, and it still asks for that one.
static func wants_old_password(state: Dictionary) -> bool:
	return Console.is_old_secret(str(box(state).get("secret", "")))


## A name to begin with on the note: what the firm is called, as far as a switch can say it.
static func suggested(state: Dictionary) -> String:
	var name: String = str(state["firm"]["name"])
	for pair: Array in [["å", "a"], ["ä", "a"], ["ö", "o"], ["é", "e"], ["Å", "A"], ["Ä", "A"], ["Ö", "O"], ["É", "E"], [" ", "-"]]:
		name = name.replace(str(pair[0]), str(pair[1]))
	var out: String = ""
	for letter: String in name:
		# A letter comes first, and no two hyphens after each other.
		if Console.is_name(letter if out == "" else "a" + letter) and not (letter == "-" and out.ends_with("-")):
			out += letter
	out = out.left(Console.LONGEST).trim_suffix("-")
	return out if Console.is_name(out) and Console.is_ours(out) else str(file()["suggested"])


## The reality note that belongs to a step. There is none before there is something to type on.
static func note_of(step_id: String) -> String:
	return NOTE if Console.is_open() and owns(step_id) and step_id != "console_go" else ""
