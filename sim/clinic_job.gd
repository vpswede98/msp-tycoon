class_name ClinicJob
extends RefCounted
## What has been said and agreed with the dentist, from her first call on: how far it has come, what
## the player has looked at, what they were warned of, the offer, and what has been written and paid.
## Whether something works is never kept here. That is always asked of SiteCheck.
##
## OutWork decides when any of it changes. The values are in data/site_work.json.

const NONE := "none"
const RANG := "rang"
const CALLED := "called"
const SEEN := "seen"
const MENDED := "mended"
const ASKED := "asked"
const AGREED := "agreed"
const APART := "apart"
const PAID := "paid"
## "offered" is in the list because she could take her time. For now she answers the same evening.
const STATES: PackedStringArray = ["none", "rang", "called", "seen", "mended", "asked", "offered", "agreed", "apart", "paid"]
const METER: PackedStringArray = ["", "coming", "ok", "off", "mended"]
const LISTS: PackedStringArray = ["brings", "said", "heard", "had", "meter_lost"]
const LOGS: Dictionary = {
	"cut": ["thing", "for"], "trips": ["place"], "notebook": ["key"], "mails": ["id"], "letters": ["id"], "invoices": ["kind"],
}

var state: String = NONE
## The day it came to that state.
var day: int = -1
## The morning they found that the contact was gone, when that was a power cut of their own and not the night in
## the garage. -1 when it was that night.
var lost_day: int = -1
var contract: String = ""
var brings: Array = []
## What is on the sketch: device -> {"ip", "day", "minutes", "was"}, as it was when it was looked at. "was" is
## the addresses it had the times before, oldest first.
var looked: Dictionary = {}
## What the player has said on the phone, and which things people have told: "birgitta/evening_1/first".
var said: Array = []
var heard: Array = []
## Birgitta does without it for now, and what she had when she was asked.
var pause: bool = false
var had: Array = []
var pauses: int = 0
## Something has really been off since she was asked.
var paused_off: bool = false
## What went off without a warning: [{"thing", "day", "minutes", "for": which invoice, "back": bool}].
var cut: Array = []
var told_son: bool = false
## What Zeb said last, as one word for each thing, so that he need not say it twice.
var guest_said: String = ""
## Something here has been set or moved since the player came, and when that was last, or -1.
var touched: bool = false
var changed_at: int = -1
## The first evening everything is there for the second job.
var visit_day: int = -1
var meter: String = ""
var meter_day: int = -1
var meter_lost: Array = []
var ask_day: int = -1
var trips: Array = []
var notebook: Array = []
## What has been written to the firm: [{"id", "day", "at", "values", "reply", "reply_at"}]. "at" is -1 for the time in the mail itself.
var mails: Array = []
var letters: Array = []
var invoices: Array = []


func reset() -> void:
	var fresh := ClinicJob.new()
	for key: String in to_save():
		set(key, fresh.get(key))


func come_to(wanted: String, today: int) -> void:
	state = wanted
	day = today


func has_come_to(wanted: String) -> bool:
	return STATES.find(state) >= STATES.find(wanted)


func look_at(device: String, ip: String, today: int, at: int) -> void:
	var was: Array = (looked.get(device, {}) as Dictionary).get("was", []) as Array
	var before: String = str((looked.get(device, {}) as Dictionary).get("ip", ""))
	if before != "" and before != ip:
		was.append(before)
	looked[device] = {"ip": ip, "day": today, "minutes": at, "was": was}


func mail(id: String) -> Dictionary:
	for one: Dictionary in mails:
		if str(one["id"]) == id:
			return one
	return {}


func write(id: String, today: int, at: int = -1, values: Dictionary = {}) -> void:
	mails.append({"id": id, "day": today, "at": at, "values": values, "reply": "", "reply_at": -1})


func note(key: String, today: int, at: int, thing: String = "") -> void:
	notebook.append({"key": key, "day": today, "minutes": at, "thing": thing})


func invoice(kind: String) -> Dictionary:
	for sent: Dictionary in invoices:
		if str(sent["kind"]) == kind:
			return sent
	return {}


## True when something they were using went off without a word, in the work this invoice is for. The
## waiting room's internet is only mentioned.
func was_cut(kind: String) -> bool:
	return cut.any(func(entry: Dictionary) -> bool: return str(entry["for"]) == kind and str(entry["thing"]) != "guest_out")


func snapshot() -> Dictionary:
	var out: Dictionary = to_save()
	out["seen_ip"] = {}
	out["was_ip"] = {}
	for device: String in looked:
		out["seen_ip"][device] = str(looked[device]["ip"])
		out["was_ip"][device] = (looked[device]["was"] as Array).duplicate()
	out["looked"] = looked.keys()
	(out["looked"] as Array).sort()
	return out


func to_save() -> Dictionary:
	var out: Dictionary = _all()
	if lost_day >= 0:
		out["lost_day"] = lost_day
	if paused_off:
		out["paused_off"] = true
	return out


func _all() -> Dictionary:
	return {
		"state": state, "day": day, "contract": contract, "brings": brings.duplicate(), "looked": looked.duplicate(true), "said": said.duplicate(),
		"heard": heard.duplicate(), "pause": pause, "had": had.duplicate(), "pauses": pauses, "cut": cut.duplicate(true), "told_son": told_son,
		"guest_said": guest_said, "touched": touched, "changed_at": changed_at, "visit_day": visit_day, "meter": meter, "meter_day": meter_day,
		"meter_lost": meter_lost.duplicate(), "ask_day": ask_day, "trips": trips.duplicate(true), "notebook": notebook.duplicate(true),
		"mails": mails.duplicate(true), "letters": letters.duplicate(true), "invoices": invoices.duplicate(true),
	}


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = _all()
	var usable: Dictionary = {}
	var lost: Variant = whole(data.get("lost_day", -1))
	if not lost is int or int(lost) < -1 or not data.get("paused_off", false) is bool:
		return false
	for key: String in shape:
		var value: Variant = whole(data.get(key, null))
		if not ClinicJob.is_like(value, shape[key]):
			return false
		usable[key] = value
	if not STATES.has(str(usable["state"])) or not METER.has(str(usable["meter"])) or not str(usable["contract"]) in ["", "month", "visit"]:
		return false
	for list: String in LISTS:
		if (usable[list] as Array).any(func(entry: Variant) -> bool: return not entry is String):
			return false
	for log: String in LOGS:
		for entry: Variant in usable[log] as Array:
			if not entry is Dictionary or not ClinicJob.is_like((entry as Dictionary).get("day", null), 0):
				return false
			if (LOGS[log] as Array).any(func(key: String) -> bool: return not (entry as Dictionary).get(key, null) is String):
				return false
	for entry: Dictionary in usable["cut"]:
		if not entry.get("back", false) is bool or not ClinicJob.is_like(entry.get("minutes", 0), 0):
			return false
	for device: String in usable["looked"]:
		if not usable["looked"][device] is Dictionary or not (usable["looked"][device] as Dictionary).has_all(["ip", "day", "minutes", "was"]) \
				or not usable["looked"][device]["was"] is Array or (usable["looked"][device]["was"] as Array).any(func(ip: Variant) -> bool: return not ip is String):
			return false
	for sent: Dictionary in usable["invoices"]:
		if not sent.has_all(["id", "amount", "cut", "visit_day", "due_day", "paid_day"]):
			return false
	for key: String in usable:
		set(key, usable[key])
	lost_day = lost
	paused_off = data.get("paused_off", false)
	return true


## Whole numbers come back from JSON as floats.
static func whole(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return (value as Array).map(ClinicJob.whole)
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in value as Dictionary:
			out[key] = whole(value[key])
		return out
	return value


## A value of the same kind as the pattern.
static func is_like(value: Variant, pattern: Variant) -> bool:
	return typeof(value) == typeof(pattern)
