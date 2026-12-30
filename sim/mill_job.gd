class_name MillJob
extends RefCounted
## What has been said and done at the sawmill, from the evening Rolf stands in the door on Storgatan until he
## has paid. Whether the order list gets through is never kept here. That is always asked of SiteCheck.
##
## MillWork decides when any of it changes, and MillYard what becomes of the cable over the yard. The values are
## in data/site_work.json, and the words in data/mill_talk.json.

const NONE := "none"
const DOOR := "door"
const ASKED := "asked"
const SEEN := "seen"
const MENDED := "mended"
const PAID := "paid"
const RANG := "rang"
const CALLED := "called"
const OVER := "over"
const STATES: PackedStringArray = ["none", "door", "asked", "seen", "mended", "paid"]
## The storm: Rolf's phone call, the visit he was promised, shown round, put right, and done with. See MillStorm.
const STORMS: PackedStringArray = ["none", "rang", "called", "seen", "mended", "over"]
const WAYS: PackedStringArray = ["", "half", "fibre", "copper"]
const LISTS: PackedStringArray = ["asked", "looked", "brings", "told", "dead", "found"]
## What a save from before the storm does not have. It has not come then.
const ADDED: PackedStringArray = ["glass", "storm", "storm_day", "storm_from", "dead", "hit", "warned", "sent_on", "stood", "lacks", "turn", "run", "lost", "counted", "found", "plan_from", "plan_box"]
const WHOLE := "whole"
const CUT := "cut"

var state: String = NONE
## The day it came to that state.
var day: int = -1
## What the player has asked Rolf or said to him, as the ids of the lines, and what he was told honestly about the way that was chosen.
var asked: Array = []
var told: Array = []
## When Rolf was last told a way: the first order that is no older than that, or -1, and whether something was up already by then.
var plan_from: int = -1
var plan_box: bool = false
## What has been looked at out there: devices, and the numbers on the cable: "mark_office", "mark_shed", "mark_saw".
var looked: Array = []
## The items that were brought along without being bought.
var brings: Array = []
## How the order list gets over the yard. "copper" is a new cable of the same length, and it did not help.
var way: String = ""
## The copper cable over the yard: whole, or cut at the post by the shed. "office" and "saw" are the ports a half still
## sits in at its far end, or a whole one while its other end hangs loose, or "". "new" is true when it is the one from the drum.
var yard: Dictionary = {"copper": WHOLE, "office": "", "saw": "", "new": false}
## Something there has been set or moved since the player came.
var touched: bool = false
## Something the sawmill had was off when the player left, on the morning of this day, or -1.
var off_day: int = -1
## [{"id", "kind", "amount", "work", "parts", "day", "due_day", "paid_day", "visit_day"}]
var invoices: Array = []
## As in ClinicJob: [{"id", "day", "at", "values", "reply", "reply_at"}].
var mails: Array = []
var storm: String = NONE
var storm_day: int = -1
## The first order that is no older than the storm. What was bought before it is on the first bill.
var storm_from: int = -1
## The devices that were hit that day, and whether anything Rolf uses stopped by it.
var dead: Array = []
var hit: bool = false
## Rolf had been told what lightning does to copper before he said yes to it.
var warned: bool = false
## The day he gave our number to the caretaker at the school, or -1. The next part begins from it.
var sent_on: int = -1
## The orders that were up when it struck, as ids. Rolf pays for what is put up after that.
var stood: Array = []
## Something the sawmill needs does not work now. MillWork.follow() keeps it.
var lacks: bool = false
## How far a link that comes and goes has come in its round. See CableLength.
var turn: int = 0
## The fibre that is put up by hand: see MillGlass.
var glass: Dictionary = MillGlass.fresh()
## Pings over the yard with a count, as [sent, came back], or []: the one that is going on, the last one that lost some to a cable
## that is too long, and the last one where all came back since the list was mended.
var run: Array = []
var lost: Array = []
var counted: Array = []
## What the player has found out about a fault that is there now, as "key" in MillFault. It is forgotten when everything works.
var found: Array = []


func reset() -> void:
	var fresh := MillJob.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func come_to(wanted: String, today: int) -> void:
	state = wanted
	day = today


func has_come_to(wanted: String) -> bool:
	return STATES.find(state) >= STATES.find(wanted)


## Rolf waits for somebody to put right what the storm broke.
func is_storm_open() -> bool:
	return hit and storm in [RANG, CALLED, SEEN]


## There is a job there that something can be bought for.
func wants_parts() -> bool:
	return state == SEEN or (hit and storm in [CALLED, SEEN]) or (lacks and storm != RANG and has_come_to(MENDED))


## Rolf has got a bill for this order. A bill from before the orders were written on it names none.
func is_billed(order_id: int) -> bool:
	return invoices.any(func(sent: Dictionary) -> bool: return (sent.get("orders", []) as Array).has(order_id))


func note(list: String, what: String) -> void:
	if not (get(list) as Array).has(what):
		(get(list) as Array).append(what)


## Said once more, so it is the last thing that was said.
func note_last(list: String, what: String) -> void:
	(get(list) as Array).erase(what)
	(get(list) as Array).append(what)


func mail(id: String) -> Dictionary:
	for one: Dictionary in mails:
		if str(one["id"]) == id:
			return one
	return {}


func write(id: String, today: int, values: Dictionary = {}) -> void:
	mails.append({"id": id, "day": today, "at": -1, "values": values, "reply": "", "reply_at": -1})


func snapshot() -> Dictionary:
	return to_save()


func to_save() -> Dictionary:
	return {
		"state": state, "day": day, "asked": asked.duplicate(), "told": told.duplicate(), "looked": looked.duplicate(), "brings": brings.duplicate(),
		"way": way, "yard": yard.duplicate(), "touched": touched, "off_day": off_day, "invoices": invoices.duplicate(true), "mails": mails.duplicate(true),
		"storm": storm, "storm_day": storm_day, "storm_from": storm_from, "dead": dead.duplicate(), "hit": hit, "warned": warned, "sent_on": sent_on,
		"stood": stood.duplicate(), "lacks": lacks, "turn": turn, "glass": glass.duplicate(true),
		"run": run.duplicate(), "lost": lost.duplicate(), "counted": counted.duplicate(), "found": found.duplicate(),
		"plan_from": plan_from, "plan_box": plan_box,
	}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, shape[key] if ADDED.has(key) else null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not STATES.has(str(usable["state"])) or not WAYS.has(str(usable["way"])) or not STORMS.has(str(usable["storm"])):
		return false
	if str(usable["storm"]) != NONE and str(usable["state"]) != PAID:
		return false
	for list: String in LISTS:
		if (usable[list] as Array).any(func(entry: Variant) -> bool: return not entry is String):
			return false
	if int(usable["turn"]) < 0 or not _are_ids(usable["stood"]):
		return false
	for tally: String in ["run", "lost", "counted"]:
		if not _are_ids(usable[tally]) or not (usable[tally] as Array).size() in [0, 2]:
			return false
	if not MillGlass.is_shaped(usable["glass"]):
		return false
	for key: String in yard:
		if not ClinicJob.is_like((usable["yard"] as Dictionary).get(key, null), yard[key]):
			return false
	if not str(usable["yard"]["copper"]) in [WHOLE, CUT]:
		return false
	for sent: Variant in usable["invoices"] as Array:
		if not sent is Dictionary or not ["id", "amount", "work", "parts", "day", "due_day", "paid_day", "visit_day"].all(func(key: String) -> bool: return (sent as Dictionary).get(key, null) is int):
			return false
		if not _are_ids((sent as Dictionary).get_or_add("orders", [])):
			return false
	for one: Variant in usable["mails"] as Array:
		if not one is Dictionary or not (one as Dictionary).get("id", null) is String or not (one as Dictionary).get("day", null) is int \
				or not (one as Dictionary).get("values", null) is Dictionary or not (one as Dictionary).has_all(["at", "reply", "reply_at"]):
			return false
	for key: String in usable:
		set(key, usable[key])
	return true


static func _are_ids(list: Variant) -> bool:
	return list is Array and (list as Array).all(func(id: Variant) -> bool: return id is int)
