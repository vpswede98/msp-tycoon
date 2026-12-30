class_name ChurchyardPlay
extends PlacePlay
## The churchyard on the morning after the night at the clinic. Marja-Leena puts down two candles, and the player one. Then everybody goes home.
##
## It is a room and no place on the map. As far as the network goes the player is still at the clinic, so there are no devices here and no drawing.

const PLACE := "churchyard"
const MARJA := "marja"
const FIRST_AFTER := 2.0        ## seconds, from the light until she bends down
const NEXT_AFTER := 2.4

var _hers: int = 0              ## how many of her two she has put down
var _next_at: float = -1.0
var _is_put: bool = false       ## the player's stands, so nothing more is clicked
var _is_over: bool = false


func _on_enter() -> void:
	_hers = 0
	_next_at = -1.0
	_is_over = false
	# A game that was left after the last candle has nothing more to do here.
	_is_put = _candle_is_down()
	var her := MarjaView.new()
	her.name = "MarjaLeena"
	room.add_child(her)
	her.global_transform = (room.get_node("Places/StandMarja") as Node3D).global_transform
	her._home = her.rotation.y
	her.set_lamps(true)
	add_person(MARJA, her, str(_words()["marja"]))
	room.connect("finished", _on_finished)
	room.connect("candle_put", _on_candle)
	if _is_put:
		_is_over = true


func _words() -> Dictionary:
	return _game._places.outing.words["night"]


func _candle_is_down() -> bool:
	var put: Array = CareLines.care_night(_state).get("marja", [])
	return (Care.c2("night")["spots"] as Array).any(func(spot: String) -> bool: return put.has(spot))


func _on_process(_delta: float) -> void:
	if _game._day_busy:
		return
	if _is_over:
		_is_over = false
		_game._evenings._end_day(-1)
		return
	if _is_put or _hers >= ChurchyardRoom.REIJO.size():
		return
	if _next_at < 0.0:
		_next_at = _now() + FIRST_AFTER
		_say_part(0)
	elif _now() >= _next_at:
		room.call("put_candle", ChurchyardRoom.REIJO[_hers])
		_hers += 1
		_next_at = _now() + NEXT_AFTER
		if _hers == ChurchyardRoom.REIJO.size():
			_say_part(1)


func _say_part(which: int) -> void:
	var lines: Array[String] = CareLines.marja(_state, PLACE)
	if which < lines.size():
		say_aloud(MARJA, lines[which])


## The graves can be chosen from when both of hers stand, and the card and the tags come then.
func _on_candle(_spot: String) -> void:
	_game._steps._refresh_guide.call_deferred()


func _on_finished() -> void:
	_is_over = true


func _is_free(spot: String) -> bool:
	return not _is_put and (room.call("spots") as PackedStringArray).has(spot)


func _prompt(target: Interactable, free_hands: String) -> Array:
	if target.kind == "grave" and _is_free(target.target):
		return [_game._places.outing.prompt("grave"), free_hands == "", free_hands]
	return []


func _use(target: Interactable) -> bool:
	if target.kind != "grave":
		return false
	if not _is_free(target.target):
		return true
	var reply: Dictionary = _host.submit(PutCandleCommand.new(target.target))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return true
	_is_put = true
	room.call("put_candle", target.target)
	_game._steps._refresh_guide()  # the card about it goes at once
	for text: String in CareLines.marja(_state, "goodbye"):
		say_aloud(MARJA, text)
	return true


## Nothing on the card while she puts down hers, and nothing when the last candle stands.
func in_the_middle_of() -> Dictionary:
	return {"task": "", "where": "", "say": ""} if _is_put or (room.call("spots") as PackedStringArray).is_empty() else {}


## She says it again when she is asked. The host has nothing to do with it.
func talk_to(who: String) -> void:
	if who != MARJA or _is_put:
		return
	_game._places.talks.begin_lines(MARJA, people[MARJA], _names[MARJA], MARJA, CareLines.marja(_state, PLACE), func() -> Array[Dictionary]: return [] as Array[Dictionary])


## Each grave that nobody has been to has its own tag.
func marks_for(target: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if str(target["kind"]) != "thing" or str(target["thing"]) != "grave" or _is_put:
		return out
	for spot: Interactable in _spots("grave"):
		if spot.enabled:
			out.append({"text": _game._places.outing.mark("grave"), "at": room.call("top_of", spot.target), "kind": "grave", "targets": [spot.target]})
	return out


# ---------------------------------------------------------------------------
# There is no network here

func _facts() -> Dictionary:
	return {"devices": [], "line": {"box": ""}}


func key(_code: Key) -> bool:
	return false


## From the pause menu it is the drawing of the clinic, where the player has come from.
func show_drawing() -> void:
	_game._sketch_sheet.show_sketch(OutWork.CLINIC, _state)


func step_sound() -> String:
	return "yard_step_snow"
