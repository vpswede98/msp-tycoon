class_name Upkeep
extends RefCounted
## The work on the server that customers can notice: the stop that is planned, the stops
## there have been and who minded, and how far the move from the tyres to the wall has come.
##
## Firm owns one of these. NetworkSim carries a stop out.

const NOW := "now"
const TONIGHT := "tonight"
const MOVE := "move"

const MOVE_STATES: PackedStringArray = ["none", "note", "shelf_up", "done"]

## How far a stop has come that the player does with their own hands: the server is to be switched
## off and opened, everything is in and it is to be started, and it runs again while the disks copy.
const OPEN := "open"
const IN := "in"
const STARTED := "started"

## {} or {"what", "when", "told"}. Done by hand it also has "hands", one of the three above, and
## "port": where the server's network cable was when the work began, "" without one.
var stop: Dictionary = {}
var stops: Array[Dictionary] = []
var move_state: String = "none"
## The day it came to that state. While the state is "none": the day the note will lie
## there, or -1 when nobody has thought of it yet.
var move_day: int = -1


func reset() -> void:
	stop = {}
	stops = []
	move_state = "none"
	move_day = -1


func snapshot() -> Dictionary:
	return {"stop": stop.duplicate(true), "stops": stops.duplicate(true), "move": {"state": move_state, "day": move_day}}


## The player stands there with the server off, or is about to switch it off.
func is_in_hand() -> bool:
	return str(stop.get("hands", "")) in [OPEN, IN]


func note_is_coming() -> bool:
	return move_state == "none" and move_day >= 0


func come_to(state: String, today: int) -> void:
	move_state = state
	move_day = today


## Take over what snapshot() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	if not (data.get("stop", null) is Dictionary and data.get("stops", null) is Array and data.get("move", null) is Dictionary):
		return false
	var planned: Dictionary = data["stop"] as Dictionary
	if not planned.is_empty() and not _is_stop(planned):
		return false
	var done: Array[Dictionary] = []
	for raw: Variant in data["stops"] as Array:
		if not raw is Dictionary or not _is_stop(raw as Dictionary) or not _are_names((raw as Dictionary).get("minded", null)):
			return false
		# Older saves have no list of who had been told.
		if (raw as Dictionary).has("late_told") and not _are_names(raw["late_told"]):
			return false
		var line: Dictionary = raw as Dictionary
		done.append({"day": int(line.get("day", 0)), "what": (line["what"] as Array).duplicate(), "when": str(line["when"]),
				"told": bool(line.get("told", false)), "minded": (line["minded"] as Array).duplicate(), "minutes": int(line.get("minutes", 0)),
				"planned": int(line.get("planned", line.get("minutes", 0))), "took": int(line.get("took", line.get("minutes", 0))),
				"late_told": (line.get("late_told", []) as Array).duplicate(),
				"back_at": int(line.get("back_at", -1)), "minded_at": int(line.get("minded_at", -1))})
		if bool(line.get("by_hand", false)):
			done[-1]["by_hand"] = true
	var move: Dictionary = data["move"] as Dictionary
	if not MOVE_STATES.has(str(move.get("state", ""))):
		return false
	stop = {} if planned.is_empty() else {"what": (planned["what"] as Array).duplicate(), "when": TONIGHT, "told": bool(planned.get("told", false))}
	# Not in saves from before the player did it.
	if str(planned.get("hands", "")) in [OPEN, IN, STARTED]:
		stop.merge({"when": str(planned["when"]), "hands": str(planned["hands"]), "port": str(planned.get("port", ""))}, true)
	stops = done
	move_state = str(move["state"])
	move_day = int(move.get("day", -1))
	return true


static func _are_names(list: Variant) -> bool:
	return list is Array and (list as Array).all(func(who: Variant) -> bool: return who is String)


static func _is_stop(data: Dictionary) -> bool:
	return data.get("told", false) is bool and data.get("what", null) is Array and not (data["what"] as Array).is_empty() and str(data.get("when", "")) in [NOW, TONIGHT]
