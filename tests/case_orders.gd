extends "res://tests/case.gd"
## Base for the tests where a player does exactly what the yellow marks and the yellow note
## say, from any state the room can be in.

const M := "255.255.255.0"

var _count: int = 0  ## see _is_left_out()
var _friend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary
var _address := RegEx.create_from_string("\\d+\\.\\d+\\.\\d+\\.\\d+")
var _mask := RegEx.create_from_string("mask +(\\d+\\.\\d+\\.\\d+\\.\\d+)")
var _held: String = ""  ## where the cable in his hand is still plugged in


## A plain run takes one combination in so many and is done within a minute. With the environment
## variable ORDERS set to "all" every one of them is tried, which takes several minutes.
func _is_left_out(one_in: int) -> bool:
	_count += 1
	return _count % one_in != 0 and OS.get_environment("ORDERS") != "all"


## What the game does for him: Jocke sets his own PC. Returns the state after that.
func _jocke(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state()
	var wanted: Dictionary = Guide.pc2_settings(state, _friend)
	if Guide.pc2_matches(state, wanted):
		return state
	check(bool(pc(h, "pc2", wanted["ip"], wanted["mask"], wanted["gateway"])["ok"]), "his own settings are accepted")
	return h.get_state()


## Pull the marked plug, or draw a cable from the first mark to the second.
func _plug(h: GameHost, target: Dictionary) -> void:
	var from: Array = target["from"]
	var to: Array = target["to"]
	if _held != "":
		var goals: Array = to if from.has(_held) else (from if to.has(_held) else [])
		if not goals.is_empty():
			check(bool(cable(h, _held, str(goals[0]))["ok"]), "the marked socket is free: %s" % str(goals[0]))
		_held = ""  # plugged in, or put away as the card says
	elif bool(target["pull"]):
		var port_id: String = str(from[0])
		_held = str(device(h, port_id.get_slice("/", 0))["ports"][port_id.get_slice("/", 1)]["peer"])
		check(_held != "", "there is a plug to pull in " + port_id)
		unplug(h, port_id)
		if to.is_empty():
			_held = ""  # that one is put away
	else:
		check(not to.is_empty() and bool(cable(h, str(from[0]), str(to[0]))["ok"]), "the two marks can be joined: %s" % target)
