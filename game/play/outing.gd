class_name Outing
extends GamePart
## The way out of the garage and back: the phone on the bench that rings, the door, the map, and
## the drive behind the black card.

const RING_SECONDS := 26.0       ## before they ring off
const QUIET_SECONDS := 14.0      ## until they try again
const FIRST_RING := 3.5          ## after the evening has begun
const RING_DB := -9.0
const JOCKE_CALLS := "call_jocke"  ## the talk with him when he is on the roof of our office

var map: MapSheet
var words: Dictionary = {}
var _ringing: bool = false
var _rang_off: bool = false       ## it has rung and gone quiet, and rings again in a while
var _next_at: float = -1.0       ## when it rings, or rings off. Below 0: nobody rings


func build() -> void:
	words = GarageGame._read_data("res://data/place_prompts.json")
	map = MapSheet.new()
	map.go_requested.connect(go)
	_game._places.add_sheet(map)
	_game._places.talks.ended.connect(_on_talk_ended)


func prompt(key: String, values: Dictionary = {}) -> String:
	return str(words["prompts"][key]).format(values)


## Who somebody in the room is to the player. Rolf stands in the door at Storgatan before he has said his name.
func has_no_name_yet(who: String) -> bool:
	return who == MillWork.ROLF and _game._places.at == OutWork.OFFICE and not SiteTalk.has_heard(_state, "rolf/door/first")


## "The man in the blue jacket" is somebody without a name, and has a small letter inside a line.
static func in_text(called: String) -> String:
	return "the " + called.trim_prefix("The ") if called.begins_with("The ") else called


func talk_prompt(who: String, called: String) -> String:
	return prompt("talk_unnamed") if has_no_name_yet(who) else prompt("talk", {"name": in_text(called)})


func person_mark(who: String, called: String) -> String:
	return mark("person_unnamed") if has_no_name_yet(who) else mark("person", {"name": in_text(called)})


## A make and model comes first, as on its label. What has an article is asked for in a sentence.
func settings(label: String, is_wireless: bool = false) -> String:
	var called: String = DeviceNames.in_text(label)
	return prompt(("settings" if called == label else "settings_of") + ("_wireless" if is_wireless else ""), {"device": called})


func mark(key: String, values: Dictionary = {}) -> String:
	return str(words["marks"][key]).format(values)


# ---------------------------------------------------------------------------
# The phone

## The one on the bench, or the one on the desk in the office, where somebody calls on a day that begins there. Null while there is none.
func _phone() -> Node3D:
	var office := _game._places.play() as OfficePlay
	return office.lamp.phone() if office != null else _mobile()


func _mobile() -> Node3D:
	return _game.get_node("Mobile") as Node3D


## Where the player is, somebody who calls can be heard.
func _is_in_hearing() -> bool:
	return _game._places.is_garage() or (_game._places.at == OutWork.OFFICE and (CareLines.is_morning_call(_state) or _game._places.spring.rings()) and _phone() != null)


func _is_wanted() -> bool:
	return _is_somebody_else() or RoofTalk.is_calling(_state)


## Somebody other than Jocke. They come first, and then he waits until they have hung up.
func _is_somebody_else() -> bool:
	return str(_firm()["clinic"]["state"]) == ClinicJob.RANG or bool(_firm()["mill"].get("calls", false)) or CareLines.eva_rings(_state) or CareLines.is_night_call(_state) or _game._places.spring.rings()


## "" when it is an evening like others, and otherwise how far the night at the clinic has come: see NightGuest.
func night_state() -> String:
	return str(CareLines.care_night(_state).get("state", "")) if CareLines.is_on(_state) else ""


## Nobody rings, and there is somebody the player can ring.
func _can_ring() -> bool:
	return not _ringing and not _is_wanted() and CareLines.can_ring_micke(_state)


func on_state() -> void:
	if _night.is_on() or _night.is_starting():
		return
	_show_jocke()
	# It stays on the bench in the garage. A call that ends in our office comes by here too, and must not show it there.
	var at_home: bool = _game._places.is_garage()
	var there: bool = at_home and (_is_wanted() or _phone_talks() or _can_ring() or _game._places.spring.is_wanted())
	# It lies on the bench from the first time it has rung there, also when nobody is ringing.
	_mobile().visible = there or (at_home and (str(_firm()["clinic"]["state"]) != ClinicJob.NONE or str(_firm()["mill"]["storm"]) != MillJob.NONE))
	(_mobile().get_node("UsePhone") as Interactable).enabled = there
	(_door().get_node("UseDoor") as Interactable).enabled = (_state["place"]["known"] as Array).size() > 1


## The player has left the garage, and the telephone lies where it lay. on_state() lays it out again when he is back.
func leave_phone() -> void:
	_mobile().visible = false
	(_mobile().get_node("UsePhone") as Interactable).enabled = false


## His chair is empty on the evenings he is somewhere else.
func _show_jocke() -> void:
	var here: bool = SiteTalk.where_is_jocke(_state) == NetworkSim.GARAGE and night_state() != NightGuest.RANG
	_game._friend.visible = here
	_game._friend.process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED


func _phone_talks() -> bool:
	var who: String = _game._places.talks.who
	# Micke can also be talked to face to face. It is a call only when it is made from the garage.
	return who == PlaceTalk.PHONE or who.begins_with("call_") or (who == CareLines.MICKE and _game._places.is_garage())


## Somebody is calling the garage and it can be heard here: it rings, or it will in a moment.
func is_calling() -> bool:
	return not _state.is_empty() and _is_wanted() and _is_in_hearing() and not _game._day_busy and not _game._intro_up and not _phone_talks() and not _night.is_on() and not _night.is_starting()


func is_ringing() -> bool:
	return _ringing


## It has rung for a while, and is quiet until they try again.
func has_rung_off() -> bool:
	return _rang_off


func process() -> void:
	if _state.is_empty():
		return
	if not is_calling():
		_ring(false)
		_rang_off = false
		_next_at = -1.0
		return
	if _next_at < 0.0:
		_next_at = _now() + FIRST_RING
	if _now() < _next_at:
		return
	_rang_off = _ringing
	_ring(not _ringing)
	_next_at = _now() + (RING_SECONDS if _ringing else QUIET_SECONDS)
	if not _ringing:
		var said: String = prompt("not_answered") if _game._places.spring.rings() else str(PlaceTalk.caller(_state)["not_answered"]) if _is_somebody_else() else RoofTalk.hung_up()
		_hud.say(said, 5.0)


func _ring(on: bool) -> void:
	if on == _ringing:
		return
	_ringing = on
	if _phone() != null:
		_phone().call("ring", on)
	if on:
		_sounds.start_loop("phone_ring", RING_DB)
	else:
		_sounds.stop_loop("phone_ring", 0.05)
	_game._steps._refresh_guide()


func _pick_up() -> void:
	# Whoever has rung off can be rung back.
	_ring(false)
	if not _is_somebody_else():
		_answer_jocke()
		return
	var caller: Dictionary = PlaceTalk.caller(_state)
	var reply: Dictionary = _host.submit(AnswerPhoneCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 4.0)
		return
	_sounds.play("phone_pick_up", -4.0)
	_game._on_phone = true
	_game._places.talks.begin_call(str(caller["who"]), str(caller["id"]), PlaceTalk.opening(_state))


## He stands on the roof of our office, and wants a yes or a no.
func _answer_jocke() -> void:
	_sounds.play("phone_pick_up", -4.0)
	_game._on_phone = true
	_game._places.talks.begin_lines(JOCKE_CALLS, null, RoofTalk.who(), "jocke", RoofTalk.opening(_state), _to_jocke)


## A question first, or the answer. When he has it there is nothing left but to hang up.
func _to_jocke() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not RoofTalk.is_calling(_state):
		return out
	for id: String in RoofTalk.asks(_state):
		out.append({"id": id, "text": RoofTalk.question(id), "command": AskRoofsCommand.new(id).to_dict()})
	var date: String = str((_firm()["roofs"] as Dictionary)["date"])
	for yes: bool in [true, false]:
		out.append({"id": "yes" if yes else "no", "text": RoofTalk.says(yes), "command": AnswerRoofsCommand.new(yes).to_dict(),
				"after": func() -> Array: return RoofTalk.after_answer(_state, yes, date)})
	return out


## Micke is at work, and has his phone in his pocket.
func _ring_micke() -> void:
	_sounds.play("phone_pick_up", -4.0)
	_game._on_phone = true
	_game._places.talks.begin_far(CareLines.MICKE, str(CareLines.words()["phone_micke"]["who"]))


func _on_talk_ended(who: String) -> void:
	if who != PlaceTalk.PHONE and who != JOCKE_CALLS and not (who in [CareLines.MICKE, CareLines.TOMAS, LampsPlay.EVA] and _game._on_phone):
		return
	_sounds.play("phone_hang_up", -4.0)
	_game._on_phone = false
	_next_at = _now() + QUIET_SECONDS
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.8)
	on_state()


# ---------------------------------------------------------------------------
# The door and the map

func _door() -> Node3D:
	return _game.get_node("Room/GarageDoor") as Node3D


## In the garage: [text, usable, second line], or [] for what is not about going out.
func prompt_for(target: Interactable, free_hands: String) -> Array:
	match target.kind:
		"gate":
			return [prompt("out"), free_hands == "", free_hands]
		"phone":
			if _can_ring():
				return [prompt("ring_micke"), free_hands == "", free_hands]
			return [prompt("phone_back" if _rang_off else "phone"), free_hands == "", free_hands]
	return []


## What the step card says instead when it is about a phone that has gone quiet: {"task", "where"}, or {}.
func quiet_card(target: Dictionary) -> Dictionary:
	return words["quiet_phone"] as Dictionary if _rang_off and str(target.get("thing", "")) == "phone" and _game._places.is_garage() else {}


func use(target: Interactable) -> bool:
	match target.kind:
		"gate":
			show_map()
			return true
		"phone":
			if _can_ring():
				_ring_micke()
			else:
				_pick_up()
			return true
	return false


## `wanted` is the place the player has just chosen to go to. Without one it is where the step leads.
func show_map(wanted: String = "") -> void:
	var goal: Dictionary = Guide.targets(_state)
	var underlined: String = wanted if wanted != "" else str(goal["place"]) if str(goal["kind"]) == "map" else ""
	if night_state() == "":
		map.show_map(_state, underlined)
		return
	# The clinic is shut for its patients, and Marja-Leena has the key. What an ordinary evening says under the name is not true now.
	var tonight: Dictionary = _state.duplicate(true)
	tonight["firm"]["clinic"]["open_tonight"] = true
	(tonight["firm"]["errands"] as Dictionary)["no_time"] = []
	map.show_map(tonight, underlined)
	map.set_place_note(OutWork.CLINIC, str(words["night"]["map_waits"]) if night_state() == NightGuest.RANG else "")


## The line under the card: what F1 does here, and Tab where there is something to draw.
func foot() -> String:
	return foot_at(words, _game._places.at, _game._places.is_garage(), SiteTalk.is_jocke_beside(_state))


## Among the graves there is nobody to call and nothing to draw, and nothing stands under the card.
static func foot_at(from: Dictionary, place: String, at_home: bool, is_beside: bool) -> String:
	if place == ChurchyardPlay.PLACE:
		return ""
	if place == Roofs.SITE:
		return str(from["foot_ring"])
	if place == RaceDay.SITE:
		return str(from["foot_ask"])
	if at_home:
		return str(from["foot_again" if is_beside else "foot_ring"])
	if place == Auction.SITE:
		return str(from["foot_ask"]) + "    " + str(Auction.words()["play"]["foot"])
	return str(from["foot_ask" if is_beside else "foot_ring"]) + "    " + str(from["foot_drawing"])


func mark_for_door() -> Dictionary:
	var spot: Node3D = _door().get_node("UseDoor") as Node3D
	return {"text": mark("garage_door"), "at": spot.global_position + Vector3(0, 0.35, 0), "kind": "gate", "targets": [""]}


func mark_for_phone() -> Dictionary:
	var key: String = "ring" if _can_ring() else "phone_back" if _rang_off else "phone"
	return {"text": mark(key), "at": _mobile().global_position + Vector3(0, 0.06, 0), "around": _game._steps._around(_mobile()), "kind": "phone", "targets": [""]}


## What the dark says on the way there. Once we rent the office, it is just the office.
static func drive_words(state: Dictionary, place: String) -> String:
	var key: String = place
	if place == OutWork.OFFICE and not str(state["firm"]["office"]["state"]) in ["none", "offered"]:
		key = "office_rented"
	return str((OutWork.read_file(OutWork.CARDS_PATH)["drive"] as Dictionary).get(key, ""))


## Drive there. The car is started while the place is still seen. The host is asked in the dark, when the
## room can be changed at once.
func go(place: String) -> void:
	if not _game._places.can_go(place):
		return
	var reply: Array[Dictionary] = [{"ok": false, "text": ""}]
	var card: String = drive_words(_state, place)
	var trip: CarTrip = CarTrip.begin(_sounds, _game._places.at, place, int(_state["firm"]["day"]))
	var command: NetCommand = GoCommand.new(place)
	if place == OutWork.CLINIC and night_state() != "":
		command = NightDriveCommand.new(place)
	elif place == Auction.SITE:
		command = GoToAuctionCommand.new()
	elif _game._places.at == Auction.SITE:
		command = LeaveAuctionCommand.new()
	elif place == SpringJob.SITE:
		command = VisitHomeCommand.new()
	elif _game._places.at == SpringJob.SITE:
		command = LeaveHomeCommand.new()
	elif place == RaceDay.SITE:
		command = GoToRaceCommand.new()
	elif _game._places.at == RaceDay.SITE:
		command = LeaveRaceCommand.new()
	elif place == ShopDay.SITE or _game._places.at == ShopDay.SITE:
		command = ShopDriveCommand.new(ShopDay.TABLE if place == ShopDay.SITE else ShopDay.OURS)
	elif place == HomeDay.place():
		command = VisitHomeCommand.new()
	elif _game._places.at == HomeDay.place():
		command = LeaveHomeCommand.new()
	await _game._places.go(place, card, func() -> bool:
		reply[0] = _host.submit(command)
		return bool(reply[0]["ok"]), trip.arrive)
	if not bool(reply[0]["ok"]):
		trip.break_off()
		_hud.say(str(reply[0]["text"]), 6.0)
		return
	if place == HomeDay.place():
		(_game._places.plays[place] as HomeDayPlay).say_at_the_door(reply[0])
	elif reply[0].has("pad"):
		(_game._places.plays[HomeDay.place()] as HomeDayPlay).tell_at_home(reply[0])
	elif reply[0].has("says"):
		(_game._places.plays[SpringJob.SITE] as HomePlay).tell_the_rest(reply[0]["says"])
	_game._save()
