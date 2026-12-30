class_name SchoolJob
extends RefCounted
## What has been said and agreed with Agneta at the school, and what has been done there. Whether the computers get
## on the internet is never kept here: that is always asked of SchoolDay. SchoolWork decides when any of it changes.

const NONE := "none"
const MAIL := "mail"  # she has written
const DAYTIME := "daytime"  # it has been looked at, and she wants somebody at ten in the morning
const NOTE := "note"  # the note is in the window
const READY := "ready"  # somebody is hired, and has no paper with them yet
const PLANNED := "planned"  # somebody goes there on `go_day`
const RINGS := "rings"  # they are there and cannot get on
const RESULT := "result"  # it is done, and tomorrow shows whether it holds
const AGAIN := "again"
const OVER := "over"
const STAGES: PackedStringArray = ["none", "mail", "daytime", "note", "ready", "planned", "rings", "result", "again", "over"]
const TIMES := ["", "each", "month", "no"]

var stage: String = NONE
var day: int = -1
## Somebody of ours has changed something there. Until then the box's list is worked out from the day.
var touched: bool = false
## Who had no address the last school day, as ids.
var without: Array = []
## What has been said, as "who/line".
var said: Array = []
## The day somebody of ours goes there at ten in the morning, and whether that is the player.
var go_day: int = -1
var self_goes: bool = false
## The school knows who is coming.
var vouched: bool = false
## Agneta has been told that somebody will be without again.
var told: bool = false
## How she pays: "" until she has asked, "each" time or by the "month", or "no" when the player has said no to it. `paid` is the first job, which is paid once.
var contract: String = ""
var paid: bool = false
## Who she has written about, until they have had the internet again.
var wrote_about: Array = []
## [{"id", "day", "values"}]
var mails: Array = []
## How many days the player has been there at ten.
var alone: int = 0
## What is on the player's drawing of the room: device -> {"ip", "was"}, as ClinicJob.looked.
var looked: Dictionary = {}
## The computers in the room that have asked for an address, got none, and wait until somebody lets them ask again.
var gave_up: Array = []


func reset() -> void:
	var fresh := SchoolJob.new()
	for key: String in to_save():
		set(key, fresh.get(key))
	looked = {}
	gave_up = []


func come_to(wanted: String, today: int) -> void:
	stage = wanted
	day = today


func has_said(who: String, line: String) -> bool:
	return said.has(who + "/" + line)


func write(id: String, today: int, values: Dictionary = {}) -> void:
	mails.append({"id": id, "day": today, "values": values})


func look_at(device: String, ip: String) -> void:
	var was: Array = (looked.get(device, {}) as Dictionary).get("was", []) as Array
	var before: String = str((looked.get(device, {}) as Dictionary).get("ip", ""))
	if before != "" and before != ip:
		was.append(before)
	looked[device] = {"ip": ip, "was": was}


## What everybody may see of it, with the drawing the way SketchSheet reads it.
func snapshot() -> Dictionary:
	var out: Dictionary = _all()
	out["looked"] = looked.keys()
	(out["looked"] as Array).sort()
	out["seen_ip"] = {}
	out["was_ip"] = {}
	for device: String in looked:
		out["seen_ip"][device] = str(looked[device]["ip"])
		out["was_ip"][device] = (looked[device]["was"] as Array).duplicate()
	return out


func to_save() -> Dictionary:
	var out: Dictionary = _all()
	if not looked.is_empty():
		out["looked"] = looked.duplicate(true)
	if not gave_up.is_empty():
		out["gave_up"] = gave_up.duplicate()
	return out


func _all() -> Dictionary:
	return {"stage": stage, "day": day, "touched": touched, "without": without.duplicate(), "said": said.duplicate(), "go_day": go_day, "self_goes": self_goes, "vouched": vouched,
			"told": told, "contract": contract, "paid": paid, "wrote_about": wrote_about.duplicate(), "mails": mails.duplicate(true), "alone": alone}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var usable: Dictionary = {}
	var shape: Dictionary = _all()
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not STAGES.has(str(usable["stage"])) or not str(usable["contract"]) in TIMES \
			or ((usable["without"] as Array) + (usable["said"] as Array) + (usable["wrote_about"] as Array)).any(func(one: Variant) -> bool: return not one is String):
		return false
	for one: Variant in usable["mails"] as Array:
		if not one is Dictionary or not (one as Dictionary).get("id", null) is String or not (one as Dictionary).get("day", null) is int or not (one as Dictionary).get("values", null) is Dictionary:
			return false
	# A save from before the drawing was kept has none of it.
	var seen: Variant = data.get("looked", {})
	if not seen is Dictionary:
		return false
	for device: Variant in seen as Dictionary:
		var one: Variant = (seen as Dictionary)[device]
		if not device is String or not one is Dictionary or not (one as Dictionary).get("ip", null) is String or not (one as Dictionary).get("was", null) is Array \
				or ((one as Dictionary)["was"] as Array).any(func(ip: Variant) -> bool: return not ip is String):
			return false
	# Nor has one from before the computers waited.
	var waits: Variant = data.get("gave_up", [])
	if not waits is Array or (waits as Array).any(func(one: Variant) -> bool: return not one is String):
		return false
	for key: String in usable:
		set(key, usable[key])
	gave_up = (waits as Array).duplicate()
	looked = (seen as Dictionary).duplicate(true)
	return true
