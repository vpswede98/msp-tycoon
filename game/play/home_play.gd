class_name HomePlay
extends PlacePlay
## The Monday morning at Sippbacken. The player walks about with a tape measure and a pad, looks at what is on the walls, asks those who live and work there, and
## goes home when they want to. Inger Stavling has eleven minutes and goes on with her work meanwhile. Whoever is employed by us holds the other end of the tape.
##
## What is there to be seen, what is said and how long the tape says it is comes from the host. The words that are ours are in data/place_prompts.json, under "home".

## The house. The day it is wired is a place of its own, HomeDay.place(), with a play of its own in this same room: Places.add_place(HomeDay.place(), HomePlay.SCENE, ...).
const SCENE := "res://game/places/sippbacken.tscn"
const MANAGER := SpringTalk.MANAGER
const NURSE := SpringTalk.NURSE
const ELECTRICIAN := SpringTalk.ELECTRICIAN
const AUNT := SpringTalk.AUNT
const BIRD := "bird"
## Who is who in game/friend, and where they are when the player comes in.
const WHO: Dictionary = {MANAGER: [ClinicPeople.Who.MANAGER, "StandManagerHall"], NURSE: [ClinicPeople.Who.NURSE, "StandNurseKitchen"],
		ELECTRICIAN: [ClinicPeople.Who.ELECTRICIAN, "SeatElectrician"], AUNT: [ClinicPeople.Who.AUNT, "StandAuntDoor"]}
const OURS: Dictionary = {"malin": ClinicPeople.Who.MALIN, "kent_ove": ClinicPeople.Who.KENT_OVE, "dragan": ClinicPeople.Who.DRAGAN, "marita": ClinicPeople.Who.MARITA}
const FLOOR := Rect2(-7.4, -13.6, 14.2, 22.0)      ## x and z, of all that can be walked on
const DOORS: Array[String] = ["lift_room", "office", "kitchen"]
## Where she has something to do, in the order she goes there, and how long she stays, in seconds.
const HER_ROUND: Array = [["StandManagerCorridor", 16.0], ["StandManagerLift", 9.0], ["StandManagerHall", 13.0]]
const HER_LIFT := Vector3(4.55, 0, 0.62)
const TO_THE_LIFT := PI                            ## she looks at its door
## Where whoever came along waits for something to do: beside where people walk. The nearest one is chosen.
const WAITS_AT: Array[Vector3] = [Vector3(-0.72, 0, 5.05), Vector3(0.78, 0, -0.55), Vector3(-0.74, 0, -6.05), Vector3(0.76, 0, -11.2), Vector3(-3.35, 0, 5.75)]
## They come in after the player, so that the first look down the corridor is free.
const COMES_IN_AT := Vector3(1.25, 0, 6.3)
const MOVES_ON := 3.6                              ## metres that the player is nearer to another of them
const FROM_THE_SPOT := 0.34
const SHORTEST := 4.5                              ## seconds that anything stays to be read
const BIRD_AT := AABB(Vector3(-7.02, 1.0, 7.48), Vector3(0.44, 0.52, 0.44))

var tape: HomeTape
var pad: HomePad
var _w: Dictionary = {}                            ## our words
var _paths: RoomPaths
var _walkers: Dictionary[String, RoomWalker] = {}
var _goes: String = ""
var _round: int = 0
var _her_wait: float = 0.0
var _is_leaving: bool = false                      ## her minutes are gone, and she is on her way
var _answers: String = ""
var _notes: Array[String] = []                     ## the ids of what stands on the pad, in order
var _pages: Array[Dictionary] = []
var _lifted: float = 0.0                           ## until when the keyboard is up
var _measured_to: String = ""
var _helper_says: Dictionary = {}
var _helper_turn: float = 0.0
var _wants_paper: bool = false
var _wants_note: bool = false
var _drives: bool = false
var _told_at_door: bool = false


func _on_build() -> void:
	_w = GarageGame._read_data("res://data/place_prompts.json")["home"]
	_game._places.talks.ended.connect(_on_talk_ended)


func say(key: String, values: Dictionary = {}) -> String:
	var found: Variant = _w
	for part: String in key.split("."):
		found = (found as Dictionary)[part]
	return str(found).format(values)


func its() -> Dictionary:
	return _firm().get("spring", {}) as Dictionary


func home() -> Dictionary:
	return its().get("home", {}) as Dictionary


func _heard() -> Array:
	return _firm()["clinic"]["heard"] as Array


func _has_heard(what: String) -> bool:
	return _heard().has("home/" + what)


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_goes = str(its().get("goes", ""))
	_round = 0
	_her_wait = 2.5
	_is_leaving = false
	_answers = ""
	_lifted = 0.0
	_measured_to = ""
	_helper_says = {}
	_wants_paper = false
	_wants_note = false
	_drives = false
	_told_at_door = false
	for who: String in WHO:
		var somebody := SippPeople.new()
		somebody.who = WHO[who][0]
		_let_in(who, somebody, str(WHO[who][1]), str((SpringTalk.at([SpringJob.SITE, who]) as Dictionary)["name"]))
	if _goes != "":
		var ours := ApplicantView.new()
		ours.who = OURS[_goes]
		_let_in(_goes, ours, "", str(Staff.info(_goes)["called"]))
		ours.position = COMES_IN_AT
		ours.rotation.y = PI * 1.2
		SippPeople.light_up(ours, 1.55)
	# What is plugged in and switched on is for the day the work is done. This morning it is only looked at.
	for node: Node in room.find_children("*", "Interactable", true, false):
		var spot := node as Interactable
		if spot.kind == "port" or (spot.target.begins_with("ha_") and not spot.kind in ["look", "pc"]):
			spot.enabled = false
	_paths = RoomPaths.new()
	for who: String in [MANAGER, _goes]:
		if who != "":
			_walkers[who] = RoomWalker.new(people[who] as ClinicPeople, room, _paths, _door_middles(), _who_is_in_the_way)
	_walkers[MANAGER].arrived.connect(_on_she_is_there)
	(people[MANAGER] as ClinicPeople).gait().speed = 1.25
	if _goes != "":
		_walkers[_goes].arrived.connect(_on_ours_is_there)
		(people[_goes] as ClinicPeople).gait().speed = 1.15
	_paths.find(room.get_node("Solid") as CollisionObject3D, FLOOR, PackedStringArray(DOORS.map(func(which: String) -> String: return "Door_" + which)))
	_add_bird()
	pad = HomePad.new()
	pad.name = "HomePad"
	room.add_child(pad)
	pad.setup(_player.camera())
	pad.began_to_write.connect(func(_seconds: float) -> void: _sounds.play("pencil_write", -12.0))
	pad.turned_page.connect(func() -> void: _sounds.play("page_turn", -9.0))
	tape = HomeTape.new()
	tape.name = "HomeTape"
	room.add_child(tape)
	tape.setup(_player.camera(), _paths)
	tape.wound_in.connect(func() -> void: _sounds.play("tape_shut", -7.0))
	_write_pages(false)
	if _has_heard(MANAGER + "/first") and SpringTalk.says(_state, MANAGER).is_empty():
		people[MANAGER].visible = false         # she went up before the game was closed
		(_talk_spots[MANAGER] as Interactable).enabled = false


func _let_in(who: String, somebody: ClinicPeople, where: String, its_name: String) -> void:
	somebody.name = who.to_pascal_case()
	room.add_child(somebody)
	if where != "":
		somebody.global_transform = (room.get_node("Places/" + where) as Node3D).global_transform
	add_person(who, somebody, its_name)
	make_solid(who, 0.22)


func _on_leave() -> void:
	if tape != null:
		tape.drop()
	if pad != null:
		pad.drop()
	tape = null
	pad = null
	_walkers.clear()
	_paths = null
	_player.holding = false


## The middle of each door that somebody can open, on the floor.
func _door_middles() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	for which: String in DOORS:
		var door := room.get_node("Doors/" + which) as Node3D
		var way: float = 1.0 if door.get_meta("hand") == "L" else -1.0
		var at: Vector3 = (door.get_parent() as Node3D).global_transform * ((door.get_meta("shut") as Transform3D) * Vector3(way * float(door.get_meta("wide")) * 0.5, 0, 0))
		out[which] = Vector3(at.x, 0, at.z)
	return out


func _add_bird() -> void:
	var spot := Interactable.new()
	spot.name = "Budgerigar"
	spot.kind = BIRD
	spot.target = BIRD
	spot.radius = 0.22
	spot.reach = 2.0
	room.add_child(spot)
	var cage := room.get_node("DayRoom/Cage") as Node3D
	spot.global_position = cage.global_position + Vector3(0, 0.24, 0)


## Her eleven minutes are the only time that goes by while the player is here, and the clocks on the walls show it.
func _show_time(at_once: bool) -> void:
	super(at_once)
	var left: int = int(home().get("minutes_left", 0))
	var clock: int = int(_firm()["clock"]) + int(SpringJob.value("visit")["minutes"]) - left
	@warning_ignore("integer_division")
	room.call("set_clock", clock / 60, clock % 60)


# ---------------------------------------------------------------------------
# The pad

## What has been seen and measured stands on it in the order it came, then what somebody has said, and last the paper with the four things.
func _find_notes() -> Array[String]:
	var out: Array[String] = []
	var its_notes: Dictionary = _w["notes"]
	for id: String in its()["envelope"]["seen"] as Array:
		if its_notes.has(id):
			out.append(id)
	for id: String in _heard():
		var line: String = id.trim_prefix("home/")
		if line != id and its_notes.has(line):
			out.append(line)
	if _goes != "" and (its()["envelope"]["found"] as Dictionary).values().has(_goes):
		out.append("sees/" + _goes)
	return out


func _write_pages(show_new: bool) -> void:
	var now: Array[String] = _find_notes()
	# What has been written stays where it was written: the new comes after it.
	var kept: Array[String] = []
	kept.assign(_notes.filter(func(id: String) -> bool: return now.has(id)))
	var fresh: Array[String] = []
	fresh.assign(now.filter(func(id: String) -> bool: return not kept.has(id)))
	if fresh.is_empty() and not _pages.is_empty() and kept.size() == _notes.size() and _has_her_paper() == _pages[-1].has("demands"):
		return
	_notes = kept
	_notes.append_array(fresh)
	var numbers: Dictionary = SpringTalk.numbers(_state)
	_pages = HomePadDrawing.pages_of(_notes.map(func(id: String) -> String: return say("notes." + id, numbers) if (_w["notes"] as Dictionary).has(id) else str((_w["sees"] as Dictionary)[id.get_slice("/", 1)])), str(_w["pad_head"]))
	var last: int = _pages.size() - 1
	if _has_her_paper():
		var paper: Dictionary = home()["paper"]
		_pages.append({"head": str(paper["head"]), "demands": (paper["lines"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))})
	pad.show_pages(_pages)
	if show_new and not fresh.is_empty():
		var letters: int = 0
		for id: String in fresh:
			letters += _note_text(id, numbers).length()
		pad.write(last, letters)


func _note_text(id: String, numbers: Dictionary) -> String:
	return say("notes." + id, numbers) if (_w["notes"] as Dictionary).has(id) else str((_w["sees"] as Dictionary)[id.get_slice("/", 1)])


func _has_her_paper() -> bool:
	return not (home().get("paper", {}) as Dictionary).is_empty()


func show_drawing() -> void:
	if tape.is_held() or _drives:
		_hud.nudge_prompt()
	elif pad.is_read():
		pad.put_down()
	else:
		_write_pages(false)
		_open_pad(0 if pad.at_page() >= pad.page_count() else pad.at_page())


func _open_pad(page: int) -> void:
	pad.read(page)
	_sounds.play("paper", -8.0)
	_hud.clear_say()
	_hud.clear_speech()     # it stood across the last line of her paper


func has_drawing() -> bool:
	return false


func own_keys() -> Array:
	return [["Tab", str(_w["key_pad"])]]


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	for who: String in _walkers:
		_walkers[who].hold(_answers == who or _game._places.talks.who == who)
		_walkers[who].process(delta)
	tape.process(delta)
	pad.process(delta)
	if _answers != "" and _speaking != _answers:
		_look_up("")
	if _lifted > 0.0 and _now() > _lifted:
		_lifted = 0.0
		room.call("lift_keyboard", false)
		_sounds.play("keyboard_down", -9.0)
	if _game._day_busy or _game._open_sheet != null or _game._places.talks.is_on() or _drives:
		return
	if _wants_paper:
		_wants_paper = false
		_wants_note = false
		_open_pad(pad.page_count() - 1)
	elif _wants_note:
		_wants_note = false
		_write_pages(true)
	_her_minutes(delta)
	_ours_waits(delta)


## Whoever walks looks out for the player and for everybody else who stands there.
func _who_is_in_the_way(walks: ClinicPeople) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(_player.global_position.x, 0, _player.global_position.z)]
	for who: String in people:
		if people[who] != walks and people[who].visible:
			out.append(people[who].global_position)
	return out


# ---------------------------------------------------------------------------
# Inger Stavling, who goes on with her work

func _her_minutes(delta: float) -> void:
	var her: ClinicPeople = people[MANAGER] as ClinicPeople
	if not her.visible or not _has_heard(MANAGER + "/first") or not _paths.is_ready:
		return
	if _is_leaving:
		# She takes the lift when nobody looks.
		if not _walkers[MANAGER].is_walking() and her.global_position.distance_to(HER_LIFT) < 0.8 and not _is_seen(her):
			her.visible = false
			set_solid(MANAGER, false)
			_talk_spots[MANAGER].enabled = false
			_sounds.play_at("lift_goes", HER_LIFT + Vector3(0.2, 1.2, -0.6), -9.0)
		return
	if SpringTalk.says(_state, MANAGER).is_empty():
		_is_leaving = true
		var gone: String = SpringTalk.line(_state, MANAGER, "gone")
		call_out(MANAGER, gone, maxf(Hud.reading_time(gone), SHORTEST))
		_walkers[MANAGER].go(HER_LIFT, TO_THE_LIFT)
		return
	if _walkers[MANAGER].is_walking() or _answers == MANAGER:
		return
	_her_wait -= delta
	if _her_wait <= 0.0:
		var next: Array = HER_ROUND[_round]
		var there := room.get_node("Places/" + str(next[0])) as Node3D
		_her_wait = float(next[1])
		_round = (_round + 1) % HER_ROUND.size()
		_walkers[MANAGER].go(there.global_position, there.global_rotation.y)


func _on_she_is_there() -> void:
	(people[MANAGER] as ClinicPeople).look_at_player(false)


func _is_seen(somebody: Node3D) -> bool:
	var chest: Vector3 = somebody.global_position + Vector3(0, 1.2, 0)
	if not _player.camera().is_position_in_frustum(chest):
		return false
	var ray := PhysicsRayQueryParameters3D.create(_player.camera().global_position, chest)
	ray.exclude = _bodies_there()
	return _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# ---------------------------------------------------------------------------
# The one who came along

## They stand where the player is, and never in the way: at one of a few places beside where people walk.
func _ours_waits(delta: float) -> void:
	if _goes == "" or tape.is_held() or not _paths.is_ready or _answers == _goes:
		return
	_helper_turn -= delta
	if _helper_turn > 0.0 or _walkers[_goes].is_walking():
		return
	_helper_turn = 1.0
	var here: Vector3 = people[_goes].global_position
	var feet: Vector3 = _player.global_position * Vector3(1, 0, 1)
	var best: Vector3 = here
	for place_there: Vector3 in WAITS_AT:
		if place_there.distance_to(feet) < best.distance_to(feet) and place_there.distance_to(feet) > 1.1:
			best = place_there
	if best != here and here.distance_to(feet) - best.distance_to(feet) > MOVES_ON:
		_walkers[_goes].go(best, atan2(feet.x - best.x, feet.z - best.z))


func _on_ours_is_there() -> void:
	if tape.is_held() and tape.from != "":
		_hold_the_end(tape.from)


## Under the place where the end is, and the hand as near it as it comes. What lies on the floor they put a foot on.
func _go_and_hold(spot: String) -> void:
	var at: Vector3 = _spot_at(spot)
	var there: Vector3 = _paths.nearest(at, FROM_THE_SPOT if at.y > 1.5 else 0.42)
	if there == Vector3.INF:
		return
	if people[_goes].global_position.distance_to(there) < 0.25:
		_hold_the_end(spot)
	else:
		_walkers[_goes].go(there, atan2(at.x - there.x, at.z - there.z))


func _hold_the_end(spot: String) -> void:
	var at: Vector3 = _spot_at(spot)
	if at.y > 0.4:
		(people[_goes] as ApplicantView).hold_at(at)


## Where the end of the tape is: where it was put, or in the hand of whoever holds it up.
func _end_of_tape() -> Vector3:
	var at: Vector3 = _spot_at(tape.from)
	if _goes == "" or at.y < 0.4 or _walkers[_goes].is_walking():
		return at
	var hand: Vector3 = (people[_goes] as ApplicantView).held_at()
	return hand if Vector2(hand.x - at.x, hand.z - at.z).length() < 0.6 and hand.y > 0.8 else at


func _spot_at(id: String) -> Vector3:
	for spot: Interactable in _spots("measure"):
		if spot.target == id:
			return spot.global_position
	return Vector3.ZERO


# ---------------------------------------------------------------------------
# The tape

func _begin_tape(id: String) -> void:
	pad.put_down()
	_player.holding = true
	tape.pull_out(id, _end_of_tape, _bodies_there())
	_sounds.play("tape_pull", -8.0)
	if _goes != "":
		set_solid(_goes, false)          # a small room, and the player has to get out of it
		_go_and_hold(id)
	_game._steps._refresh_guide()


func _end_tape(id: String) -> void:
	var reply: Dictionary = _host.submit(MeasureHomeCommand.new(tape.from, id))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), SHORTEST)
		return
	_measured_to = id
	_helper_says = reply["says"]
	tape.measure(_way_between(tape.from, id), float(reply["metres"]))
	_sounds.play("tape_tight", -8.0)
	_hud.say(str(reply["text"]), maxf(Hud.reading_time(str(reply["text"])), 7.0))
	_game._save()


## The way it lies when it is tight: along what the room has marked for the cable, between these two.
func _way_between(a: String, b: String) -> PackedVector3Array:
	var from: Vector3 = _spot_at(a)
	var to: Vector3 = _spot_at(b)
	var id: String = str(SpringPrice.way(a, b)["id"])
	var points := PackedVector3Array()
	for point: Node in room.get_node("Ways/" + str({"wall": "Office", "corridor": "Corridor", "day": "DayRoom", "floor": "Floor"}[id])).get_children():
		points.append((point as Node3D).global_position)
	var first: int = _nearest_in(points, from)
	var last: int = _nearest_in(points, to)
	var out := PackedVector3Array([_end_of_tape()])
	for i: int in range(first, last, 1 if last >= first else -1):
		if i != first:
			out.append(points[i])
	out.append(to)
	return out


static func _nearest_in(points: PackedVector3Array, at: Vector3) -> int:
	var best: int = 0
	for i: int in points.size():
		if points[i].distance_to(at) < points[best].distance_to(at):
			best = i
	return best


## It is written down, and the tape goes back into its reel.
func _take_down() -> void:
	_let_tape_go()
	_write_pages(true)
	if not _helper_says.is_empty():
		var text: String = str(_helper_says["text"])
		_look_up(str(_helper_says["who"]))
		call_out(str(_helper_says["who"]), text, maxf(Hud.reading_time(text), SHORTEST))
	_helper_says = {}
	_game._steps._refresh_guide()


func _let_tape_go() -> void:
	tape.wind_in()
	_sounds.play("tape_wind", -9.0)
	_player.holding = false
	_measured_to = ""
	if _goes != "":
		(people[_goes] as ApplicantView).hold_at(Vector3.INF)
		_walkers[_goes].stop()
		set_solid(_goes, true)
		_helper_turn = 2.5


# ---------------------------------------------------------------------------
# What is said

## Something that is said where they stand, and does not wait for what somebody else is saying.
func call_out(who: String, text: String, seconds: float) -> void:
	if _speaking != "" and people.has(_speaking) and people[_speaking].has_method("say_ended"):
		people[_speaking].call("say_ended")
	_aloud.clear()
	_speaking = who
	_hud.speak(_names.get(who, ""), text, seconds)
	_aloud_until = _now() + seconds
	_game._line_ready_at = maxf(_game._line_ready_at, _aloud_until)
	_game._line_ends_at = maxf(_game._line_ends_at, _aloud_until)
	if people.has(who) and people[who].has_method("say_started"):
		people[who].call("say_started")


## Whoever answers looks at the player for as long as that takes. "" for nobody.
func _look_up(who: String) -> void:
	if _answers != "" and people.has(_answers):
		people[_answers].call("look_at_player", false)
	_answers = who
	if who != "":
		people[who].call("look_at_player", true)


## Those who have something to be asked about are asked. The others say what they have to say where they stand.
func talk_to(who: String) -> void:
	if not people.has(who):
		return
	var topic: String = SpringTalk.topic(_state, who)
	if topic == "first" or not SpringTalk.says(_state, who).is_empty():
		pad.put_down()
		super(who)
		return
	if _speaking == who:
		return
	var text: String = SpringTalk.line(_state, who, topic)
	_look_up(who)
	call_out(who, text, maxf(Hud.reading_time(text), SHORTEST))


func _on_talk_ended(who: String) -> void:
	if not is_here() or not people.has(who):
		return
	_wants_note = true
	# She hands over the paper as she begins to talk, and it is read when she has finished.
	if who == MANAGER and _has_her_paper() and not _pages.is_empty() and not _was_paper_shown:
		_wants_paper = true
		_was_paper_shown = true
		_write_pages(false)
	_game._steps._refresh_guide()


var _was_paper_shown: bool = false


# ---------------------------------------------------------------------------
# What can be clicked

func click() -> bool:
	if tape.is_read():
		_take_down()
		return true
	if pad.is_read():
		if pad.is_up():
			pad.turn()
		return true
	return false


func paper_prompt() -> Array:
	if tape.is_read():
		return [say("write_down"), true, ""]
	if pad.is_read():
		return [say("turn_page"), pad.page_count() > 1, say("pad_away")]
	return []


func has_hands_full() -> bool:
	return tape != null and tape.is_held()


func _put_back() -> bool:
	if tape.is_read():
		_take_down()          # it has been measured, and stands on the pad whichever button it was
		return true
	if tape.is_out():
		_let_tape_go()
		return true
	if pad.is_read():
		pad.put_down()
		return true
	return false


func card_line() -> String:
	return say("card_tape") if tape != null and tape.is_out() else ""


func _prompt(target: Interactable, free_hands: String) -> Array:
	if tape.is_out() and not target.kind in ["measure", "door"]:
		return [say("tape_held"), false, say("tape_back")]
	match target.kind:
		"look":
			return [_look_words(target.target), free_hands == "" or not tape.is_held(), ""]
		"measure":
			if not tape.is_out():
				return [say("measure_with" if _goes != "" else "measure_hook", {"who": _names.get(_goes, "")}), true, ""]
			return [say("measure_here"), false, say("tape_back")] if tape.from == target.target else [say("measure_to"), true, say("tape_back")]
		"door":
			return [_game._places.outing.prompt("door_shut" if bool(room.call("is_door_open", target.target)) else "door_open"), true, ""]
		"leave":
			return [say("go_home"), true, say("go_home_note")] if bool(room.call("is_door_open", "entrance")) else [say("front_door"), true, ""]
		BIRD:
			return [say("bird"), true, ""]
		"pc":
			return [say("computer"), true, ""] if (_w["computers"] as Dictionary).has(target.target) else []
	return []


func _look_words(id: String) -> String:
	var words: Dictionary = _w["looks"]
	for start: String in words:
		if id == start or (start.ends_with("_") and id.begins_with(start)):
			return str(words[start])
	return str(words["other"])


func _use(target: Interactable) -> bool:
	if tape.is_out() and not target.kind in ["measure", "door"]:
		_hud.nudge_prompt()
		return true
	match target.kind:
		"look":
			_look_at_it(target)
		"measure":
			if not tape.is_out():
				_begin_tape(target.target)
			elif tape.from == target.target:
				_hud.nudge_prompt()
			else:
				_end_tape(target.target)
		"door":
			_use_door(target.target)
		"leave":
			_at_the_front_door()
		BIRD:
			var answers: Array = _w["bird_says"]
			_hud.say(str(answers[_bird % answers.size()]), SHORTEST)
			_sounds.play("budgie_near", -8.0)
			_bird += 1
		"pc":
			if not (_w["computers"] as Dictionary).has(target.target):
				return false
			_hud.say(say("computers." + target.target), SHORTEST)
		_:
			return false
	return true


var _bird: int = 0


func _use_door(which: String) -> void:
	if SippbackenRoom.LOCKED.has(which):
		_hud.say(say("locked"), SHORTEST)
	room.call("set_door", which, not bool(room.call("is_door_open", which)))


func _look_at_it(target: Interactable) -> void:
	var reply: Dictionary = _host.submit(LookAtHomeCommand.new(target.target))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), SHORTEST)
		return
	var text: String = str(reply["text"])
	var seconds: float = maxf(Hud.reading_time(text), SHORTEST)
	_hud.say(text, seconds)
	match target.target:
		"keyboard_note":
			room.call("lift_keyboard", true)
			_sounds.play("keyboard_up", -8.0)
			_lifted = _now() + seconds
		"wall_concrete":
			_sounds.play("knock_concrete", -5.0)
		"wall_thin":
			_sounds.play("knock_plaster", -4.0)
		"door_bell":
			_sounds.play("door_bell", -8.0)
	if bool(reply["first"]):
		_write_pages(true)
		_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# Home again

## The door is opened first, and then it says that nobody comes back here before the price is made. She lets nobody go without her paper.
func _at_the_front_door() -> void:
	if not bool(room.call("is_door_open", "entrance")):
		room.call("set_door", "entrance", true)
		return
	if not _has_her_paper() and not _told_at_door:
		_told_at_door = true
		var wait: String = SpringTalk.line(_state, MANAGER, "door")
		_look_up(MANAGER)
		call_out(MANAGER, wait, maxf(Hud.reading_time(wait), SHORTEST))
		return
	_drive_home()


func _drive_home() -> void:
	_drives = true
	pad.put_down()
	await _game._places.outing.go(OutWork.OFFICE)
	_drives = false


## What whoever came along had seen and not said is told when the player is home, for as long as it takes to read.
func tell_the_rest(says: Array) -> void:
	for one: Dictionary in says:
		if str(one["who"]) != MANAGER:
			var text: String = say("in_the_car", {"who": Staff.info(str(one["who"]))["called"], "text": str(one["text"])})
			_hud.say(text, maxf(Hud.reading_time(text), 7.0))


# ---------------------------------------------------------------------------
# The yellow tags

## She is pointed out until she has been talked to. After that nothing here is: what there is to find out is the player's to see.
func marks_for(target: Dictionary) -> Array[Dictionary]:
	if str(target["kind"]) == "person" and str(target.get("who", "")) == MANAGER and _has_heard(MANAGER + "/first"):
		return []
	return super(target)


func step_sound() -> String:
	return "lino_step"
