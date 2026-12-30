class_name OfficeStep
extends RefCounted
## How far the firm has come with premises of its own, from Gittan's mail to the letters on the glass.
## Whether the PC there is on the internet and who gets at the server is worked out in OutWork.

const NONE := "none"
const OFFERED := "offered"
const RENTED := "rented"
const ONLINE := "online"
const REACHES := "reaches"
const SIGNED := "signed"
## What the desk is put together of, in an order that works: the trestles, the door on them, and what stands on it.
const DESK_PARTS: PackedStringArray = ["trestle_a", "trestle_b", "leaf", "pc", "monitor", "keyboard", "lamp"]
const KEPT: PackedStringArray = ["none", "offered", "rented", "online"]

## As far as is kept. What is told is said by known_state().
var state: String = NONE
## The day it came to that state.
var day: int = -1
var rented_day: int = -1
## The player has been there, and has told Gittan that they have to count first.
var visited: bool = false
var counted: bool = false
var desk: String = ""
## The parts of it that are not in place yet. Jocke waits with them for as long as it takes. Older saves have no such field, and a desk that is done.
var desk_left: Array = []
## Somebody at the PC there has seen an answer from outside: a ping, or a page. Saves from before this have no such field.
var seen_out: bool = false
## The Server window has been opened from there.
var reached: bool = false
## What stopped it the last time it was tried, or "".
var tried: String = ""
var sign_text: String = ""
## The day the letters are on the glass, or -1.
var sign_day: int = -1
## The page of the month that waits to be read: "", "month", "no_office" or "rent", and those that have been.
var page: String = ""
var pages: Array = []
## Micke has been there and sat down.
var micke: bool = false
var micke_day: int = -1
## The lamp, and how it was the last time the player went out through the door.
var light: bool = true
var light_left: bool = true
## The lamp on the desk has a switch of its own, and the brown paper is up in the window until somebody takes it down. Older saves have neither.
var desk_lamp: bool = true
var paper: bool = true
## Jocke has gone back to the garage: he stays until it is online, and leaves when the player does. Older saves have no such field.
var jocke_left: bool = false
## The drying hood: see Hood. Older saves have none.
var hood: Dictionary = Hood.fresh()


func reset() -> void:
	var fresh := OfficeStep.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func come_to(wanted: String, today: int) -> void:
	state = wanted
	day = today


func has_come_to(wanted: String) -> bool:
	return KEPT.find(state) >= KEPT.find(wanted)


func known_state() -> String:
	if state != ONLINE or not reached:
		return state
	return SIGNED if sign_text != "" else REACHES


## The brown paper is up. Gittan's daughter takes it down before she paints, when nobody else has.
func is_papered(today: int) -> bool:
	return paper and not (sign_text != "" and sign_day >= 0 and sign_day <= today)


## Why this part cannot be put in place now: "", "DONE" when it is there, or "ORDER" when something goes before it.
func why_not_part(part: String) -> String:
	if not desk_left.has(part):
		return "DONE"
	var first: Array = [] if part.begins_with("trestle") else ["trestle_a", "trestle_b"] if part == "leaf" else ["trestle_a", "trestle_b", "leaf"]
	return "ORDER" if first.any(func(other: String) -> bool: return desk_left.has(other)) else ""


func snapshot() -> Dictionary:
	var out: Dictionary = to_save()
	out["state"] = known_state()
	out["sign"] = sign_text
	return out


func to_save() -> Dictionary:
	return {
		"state": state, "day": day, "rented_day": rented_day, "visited": visited, "counted": counted, "desk": desk, "seen_out": seen_out, "reached": reached, "tried": tried,
		"sign_text": sign_text, "sign_day": sign_day, "page": page, "pages": pages.duplicate(), "micke": micke, "micke_day": micke_day,
		"light": light, "light_left": light_left, "jocke_left": jocke_left, "hood": hood.duplicate(),
		"desk_left": desk_left.duplicate(), "desk_lamp": desk_lamp, "paper": paper,
	}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	var later: Dictionary = {"seen_out": false, "jocke_left": false, "hood": Hood.fresh(), "desk_left": [], "desk_lamp": true, "paper": true}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, later.get(key)))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	usable["hood"] = Hood.read(usable["hood"])
	if (usable["hood"] as Dictionary).is_empty() or not KEPT.has(str(usable["state"])) or not str(usable["page"]) in ["", "month", "no_office", "rent"] \
			or (usable["pages"] as Array).any(func(entry: Variant) -> bool: return not entry is String) \
			or (usable["desk_left"] as Array).any(func(part: Variant) -> bool: return not part is String or not DESK_PARTS.has(str(part))) or (str(usable["desk"]) == "" and not (usable["desk_left"] as Array).is_empty()):
		return false
	for key: String in usable:
		set(key, usable[key])
	return true
