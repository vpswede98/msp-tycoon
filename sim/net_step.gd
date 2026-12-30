class_name NetStep
extends RefCounted
## How far the firm has come with keeping its customers' machines away from its own PCs, from
## the customer who tells about it to the day it is so. What is still wrong is worked out in
## Apart. The values are under "net" in data/customers.json.

const NONE := "none"
const ASKED := "asked"
const ORDERED := "ordered"
const HERE := "here"
const FITTED := "fitted"
const DONE := "done"
const STATES: PackedStringArray = ["none", "asked", "ordered", "here", "fitted", "done"]
## What it is called in a planned stop.
const STOP := "network"

var state: String = NONE
## The day it came to that state. While the state is "none": the day somebody will write
## about it, or -1 when that is not known yet.
var day: int = -1
## The day somebody wrote about it, or -1.
var asked_day: int = -1
## The time it was done, in minutes after midnight, or -1.
var done_at: int = -1


func reset() -> void:
	state = NONE
	day = -1
	asked_day = -1
	done_at = -1


func snapshot() -> Dictionary:
	return {"state": state, "day": day, "asked_day": asked_day, "done_at": done_at}


func come_to(wanted: String, today: int) -> void:
	if state != wanted:
		if state == NONE and wanted == ASKED:
			asked_day = today
		state = wanted
		day = today


func is_coming() -> bool:
	return state == NONE and day >= 0


## True from the day it was brought up.
func is_known() -> bool:
	return state != NONE


## True once the new boxes are in.
func is_fitted() -> bool:
	return state in [FITTED, DONE]


## Take over what snapshot() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	if not STATES.has(str(data.get("state", ""))) or not Firm._is_number(data.get("day", null)) \
			or not Firm._is_number(data.get("asked_day", null)):
		return false
	state = str(data["state"])
	day = int(data["day"])
	asked_day = int(data["asked_day"])
	done_at = int(data.get("done_at", -1))
	return true
