class_name HomeDayPlay
extends PlacePlay
## The working day at Sippbacken, 28 January: the boxes stand in the hall at ten, and supper is at five. What is done with the hands is in HomeDayHands. Here are those
## who live and work there and whoever came along, the clock that goes with the work, what is said meanwhile, the paper on the pad, and the way home.
##
## The host decides what a piece of work costs and what happens in the house while it is done. The words that are ours are in data/home_day_hands.json.

const MANAGER := "manager"
const ELECTRICIAN := "electrician"
const AUNT := "aunt"
const NEPHEW := "nephew"
const POLISHER := "polisher"
const BIRD := "bird"
const WHO: Dictionary = {MANAGER: [ClinicPeople.Who.MANAGER, "StandManagerHall"], ELECTRICIAN: [ClinicPeople.Who.ELECTRICIAN, "SeatElectrician"], AUNT: [ClinicPeople.Who.AUNT, "StandAuntDoor"]}
const NEPHEW_AT := Transform3D(Basis(Vector3(-0.342, 0, -0.940), Vector3(0, 1, 0), Vector3(0.940, 0, -0.342)), Vector3(-6.55, 0, 4.55))
const ONLY_HEARD: Array[String] = ["alarm_centre", "driver"]
const DRIVER_AT := Vector3(2.9, 1.5, 6.9)
const HER_ROUND: Array = [["StandManagerCorridor", 24.0], ["StandManagerHall", 30.0]]
## He sits on a chair from the kitchen when he feeds the cable in.
const HIS_CHAIR := Transform3D(Basis(Vector3(0.71, 0, 0.71), Vector3(0, 1, 0), Vector3(-0.71, 0, 0.71)), Vector3(2.40, 0, -1.20))
const POLISHES: Array[Vector3] = [Vector3(0.10, 0, -9.2), Vector3(0.10, 0, -3.4)]
## Where the other end is held: [where they stand, which way they look, where the hand is].
const HOLDS: Dictionary[String, Array] = {"lift": [Vector3(1.74, 0, -0.60), 0.0, Vector3(1.62, 2.02, -0.32)], "office": [Vector3(1.70, 0, 0.50), PI, Vector3(1.62, 1.98, 0.12)]}
const RUNS_FOR := 3.2               ## seconds that the clocks take for the work of one piece
const SHORTEST := 4.5
const COFFEE_AT := Transform3D(Basis(Vector3(0.93, 0, 0.37), Vector3(-0.05, 0.99, 0.13), Vector3(-0.36, -0.14, 0.92)), Vector3(-4.42, 1.14, 5.80))
const BENCH_AT := Transform3D(Basis(Vector3(0, 0, -1), Vector3(-0.10, 0.995, 0), Vector3(0.995, 0.10, 0)), Vector3(2.96, 1.16, 5.42))
const HIDES: Array[String] = ["PcToSocket", "PanelToSwitch1", "PanelToSwitch2", "PanelToSwitch3", "PrinterToSwitch", "DayPcToSocket", "MedPcToSocket"]
const COLOURS: Dictionary[String, Color] = {"ha_office": Color("8a8f93"), "ha_day": Color("8a8f93"), "ha_medicine": Color("2f5d9a"), "ha_print": Color("c9a227")}
const FROM_THE_FIBRE := ["address", "mask", "gateway"]

var hands: HomeDayHands
var pad: HomePad
var _w: Dictionary = {}
var _january: Dictionary = {}
var _paths: RoomPaths
var _walkers: Dictionary[String, RoomWalker] = {}
var _with: String = ""
var _pages: Array[Dictionary] = []
var _queue: Array[Dictionary] = []                 ## what is said and seen of the last piece of work, in order: {"who", "text"}
var _clock: float = 0.0                            ## what the clocks on the walls show
var _clock_goes: Tween
var _round: int = 0
var _her_wait: float = 6.0
var _helper_turn: float = 0.0
var _helper_at: Array = []                         ## one of HOLDS, while they hold the other end
var _his_place: String = ""                        ## "lift" while he sits at the reel
var _chair: Node3D
var _cutting: bool = false
var _sits: bool = false
var _drives: bool = false
var _next_talk: Callable = Callable()
var _answers: String = ""
var _lifted: float = 0.0
var _bird: int = 0
var _own_shown: String = ""
var _their_ladder: Node3D
var _reads_page: bool = false                       ## the router's page is open, and the yellow note is about it


func _on_build() -> void:
	_w = GarageGame._read_data("res://data/home_day_hands.json")
	_january = GarageGame._read_data("res://data/place_prompts.json")["home"]
	_game._places.talks.ended.connect(_on_talk_ended)


func words_for(key: String, values: Dictionary = {}) -> String:
	var found: Variant = _w
	for part: String in key.split("."):
		found = (found as Dictionary)[part]
	return str(found).format(values)


func its() -> Dictionary:
	return (_firm()["spring"] as Dictionary)["day_one"] as Dictionary


static func big(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


func name_of(who: String) -> String:
	return "" if who == "" else str((HomeDay.words("who") as Dictionary).get(who, HomeTalk.called(who)))


## How long it takes with somebody at the other end, when that is less.
func shortest(what: String, how: String) -> String:
	var two: int = int((HomeDay.value("works") as Dictionary)[what][how]["two"])
	return HomeEnd.time_text(two) if two < int(hands.how_of(what, how)["halves"]) else ""


func _moment(id: String) -> Dictionary:
	for one: Dictionary in its().get("moments", []) as Array:
		if str(one["id"]) == id:
			return one
	return {}


func _facts() -> Dictionary:
	return HomeNet.info()


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_with = str(its()["with"])
	_queue.clear()
	_round = 0
	_her_wait = 9.0
	_helper_at = []
	_his_place = ""
	_cutting = false
	_sits = false
	_drives = false
	_answers = ""
	_own_shown = ""
	_reads_page = false
	_clock = float(_firm()["clock"])
	for id: String in ["ha_print", "ha_alarm", "ha_lift"]:
		(_devices[id] as DeviceView).rename_port("lan", "eth0")
	for id: String in _own_devices:
		HomeDayHands.lets_be_reached(_devices[id])
	for spot: Interactable in _spots("measure"):
		spot.enabled = false
	for path: String in ["Office/Today/", "DayRoom/Today/", "DayRoom/"]:
		for called: String in HIDES:
			for end: String in ["", "Plug1", "Plug2"]:
				var lies := room.get_node_or_null(path + called + end) as Node3D
				if lies != null:
					lies.visible = false
	_let_them_in()
	_add_spot(BIRD, BIRD, (room.get_node("DayRoom/Cage") as Node3D).global_position + Vector3(0, 0.24, 0), 0.22, 2.0)
	_add_spot("sit", "wait", Vector3(3.10, 0.46, 5.42), 0.34, 2.4)
	_add_spot("sit", "coffee", Vector3(-4.42, 0.46, 5.72), 0.40, 2.4)
	hands = HomeDayHands.new(self, _w)
	hands.enter()
	pad = HomePad.new()
	pad.name = "HomePad"
	room.add_child(pad)
	pad.setup(_player.camera())
	pad.turned_page.connect(func() -> void: _sounds.play("page_turn", -9.0))
	_chair = (load("res://assets/models/kitchen_chair.glb") as PackedScene).instantiate() as Node3D
	room.add_child(_chair)
	_chair.transform = HIS_CHAIR
	_chair.visible = false
	_their_ladder = (load(HomeDayHands.MODELS + "home_ladder.glb") as PackedScene).instantiate() as Node3D
	room.add_child(_their_ladder)
	_their_ladder.visible = false


func _let_them_in() -> void:
	for who: String in WHO:
		var somebody := SippPeople.new()
		somebody.who = WHO[who][0]
		_let_in(who, somebody, (room.get_node("Places/" + str(WHO[who][1])) as Node3D).global_transform)
	for who: String in [NEPHEW, POLISHER]:
		var somebody := SippPeople.new()
		somebody.who = ClinicPeople.Who.NEPHEW if who == NEPHEW else ClinicPeople.Who.POLISHER
		_let_in(who, somebody, NEPHEW_AT if who == NEPHEW else Transform3D(Basis.IDENTITY, POLISHES[0]))
	if _with != "":
		var ours := ApplicantView.new()
		ours.who = HomePlay.OURS[_with]
		_let_in(_with, ours, Transform3D(Basis(Vector3.UP, PI * 0.5), HomePlay.WAITS_AT[0]))
		SippPeople.light_up(ours, 1.55)
	_paths = RoomPaths.new()
	for who: String in [MANAGER, POLISHER, _with]:
		if who != "":
			_walkers[who] = RoomWalker.new(people[who] as ClinicPeople, room, _paths, _door_middles(), _who_is_in_the_way)
	(people[MANAGER] as ClinicPeople).gait().speed = 1.2
	(people[POLISHER] as ClinicPeople).gait().speed = 0.42
	if _with != "":
		(people[_with] as ClinicPeople).gait().speed = 1.25
		_walkers[_with].arrived.connect(_on_ours_is_there)
	_walkers[POLISHER].arrived.connect(func() -> void: _polish_turn = 1.4)
	_paths.find(room.get_node("Solid") as CollisionObject3D, HomePlay.FLOOR, PackedStringArray(HomePlay.DOORS.map(func(which: String) -> String: return "Door_" + which)))


func _let_in(who: String, somebody: ClinicPeople, where: Transform3D) -> void:
	somebody.name = who.to_pascal_case()
	room.add_child(somebody)
	somebody.global_transform = where
	add_person(who, somebody, name_of(who))
	make_solid(who, 0.22)


func _add_spot(kind: String, target: String, at: Vector3, radius: float, reach: float) -> void:
	var spot := Interactable.new()
	spot.name = kind.capitalize() + target.capitalize()
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	room.add_child(spot)
	spot.global_position = at


func _on_leave() -> void:
	hands.leave()
	hands = null
	if pad != null:
		pad.drop()
	pad = null
	_walkers.clear()
	_paths = null
	_queue.clear()
	_player.holding = false


func _door_middles() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	for which: String in HomePlay.DOORS + (["entrance"] as Array[String]):
		var door := room.get_node("Doors/" + which) as Node3D
		var way: float = 1.0 if door.get_meta("hand") == "L" else -1.0
		var at: Vector3 = (door.get_parent() as Node3D).global_transform * ((door.get_meta("shut") as Transform3D) * Vector3(way * float(door.get_meta("wide")) * 0.5, 0, 0))
		out[which] = Vector3(at.x, 0, at.z)
	return out


func _furnish() -> void:
	hands.sync()


func _on_change(before: Dictionary) -> void:
	if HomeTalk.is_there(_state):
		if not before.is_empty():
			hands.sync()
		_write_pages()
		_show_polisher()
		_show_own()
		for spot: Interactable in _spots("sit"):
			spot.enabled = not hands.how_of(spot.target, "sit").is_empty()


## The clocks go with the work, and not in one jump.
func _show_time(at_once: bool) -> void:
	super(at_once)
	_set_clock(_clock if not at_once else float(_firm()["clock"]))


func _set_clock(minutes: float) -> void:
	_clock = minutes
	if room == null:
		return
	@warning_ignore("integer_division")
	room.call("set_clock", int(minutes) / 60, int(minutes) % 60)
	mix.set_hour(minutes / 60.0)


func _colour_of(port_a: String, port_b: String) -> Color:
	for port: String in [port_a, port_b]:
		if COLOURS.has(port.get_slice("/", 0)):
			return COLOURS[port.get_slice("/", 0)]
	return Color.TRANSPARENT


# ---------------------------------------------------------------------------
# Work, and what happens meanwhile

func work(what: String, how: String, who: String) -> Dictionary:
	_let_the_end_go()
	var reply: Dictionary = _host.submit(HomeWorkCommand.new(what, how, who))
	if not bool(reply["ok"]):
		tell(str(reply["text"]), maxf(Hud.reading_time(str(reply["text"])), SHORTEST))
		return reply
	_play_back(reply, what + "/" + how)
	_game._save()
	return reply


## The clocks go, and then it says what the time is and what is done, and what happened in the house.
func _play_back(reply: Dictionary, what: String) -> void:
	var until: int = int(reply["until"])
	if until > int(reply["from"]):
		_run_clock(until)
	var clock: String = GameDate.time_text(until)
	var says: Array = reply["says"]
	if bool(reply.get("done", false)) and (_w["done"] as Dictionary).has(what):
		_queue.append({"who": "", "text": words_for("now", {"clock": clock, "text": words_for("done." + what)})})
	for line: Dictionary in says:
		_queue.append({"who": str(line["who"]), "text": str(line["text"])})
	if not bool(reply.get("done", false)) and until > int(reply["from"]) and what != "":
		_queue.append({"who": "", "text": words_for("not_done", {"clock": clock})})
	refresh()


func _run_clock(until: int) -> void:
	if _clock_goes != null:
		_clock_goes.kill()
	_clock_goes = room.create_tween()
	_clock_goes.tween_method(_set_clock, _clock, float(until), RUNS_FOR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _is_clock_going() -> bool:
	return _clock_goes != null and _clock_goes.is_running()


## One after the other, each for as long as it takes to read.
func _say_the_next() -> void:
	if _queue.is_empty() or _now() < _aloud_until or _is_clock_going() or not _hud.visible or _game._day_busy or _game._places.talks.is_on() or _game._open_sheet != null or pad.is_read():
		return
	var line: Dictionary = _queue.pop_front()
	var seconds: float = maxf(Hud.reading_time(str(line["text"])) * 0.85, SHORTEST)
	if str(line["who"]) == "":
		tell(str(line["text"]), seconds)
		_aloud_until = _now() + seconds
	else:
		if people.has(str(line["who"])) and people[str(line["who"])].visible:
			_look_up(str(line["who"]))
		call_out(str(line["who"]), str(line["text"]), seconds)


func _moment_now(id: String) -> bool:
	var reply: Dictionary = _host.submit(HomeMomentCommand.new(id))
	if not bool(reply["ok"]):
		tell(str(reply["text"]), maxf(Hud.reading_time(str(reply["text"])), SHORTEST))
		return false
	if reply.has("ask"):
		_cutting = true
		_player.holding = true
		var ask: String = str((reply["ask"] as Dictionary)["ask"])
		tell(ask, 60.0)
		return true
	_play_back(reply, "")
	_game._save()
	return true


func tell(text: String, seconds: float) -> void:
	_hud.say(text, seconds)


func nudge() -> void:
	_hud.nudge_prompt()


func refresh() -> void:
	_game._steps._refresh_guide()


func sound(called: String, db: float = 0.0) -> void:
	_sounds.play(called, db)


func sound_at(called: String, where: Vector3, db: float = 0.0) -> void:
	_sounds.play_at(called, where, db)


func look_at_boxes() -> void:
	var reply: Dictionary = _host.submit(LookAtHomeCommand.new("boxes"))
	var text: String = str(reply["text"])
	sound("carton_open", -8.0)
	tell(text, maxf(Hud.reading_time(text), SHORTEST))
	_game._save()
	refresh()


## An hour in the car for a cable. It is dark meanwhile.
func drive_for_cable() -> void:
	_drives = true
	var reply: Array[Dictionary] = [{}]
	await _game._evenings._behind_a_card(words_for("fetch_card"), 2.0, ["car_door", "car_door"], func() -> void:
		reply[0] = _host.submit(HomeWorkCommand.new("fetch", "cable", "")))
	_drives = false
	if room == null:
		return
	if bool(reply[0]["ok"]):
		_set_clock(float(reply[0]["until"]))
		_play_back(reply[0], "fetch/cable")
		_game._save()
	else:
		tell(str(reply[0]["text"]), SHORTEST)
	hands.sync()


# ---------------------------------------------------------------------------
# The one at the other end

## Whoever takes the other end goes there, as soon as it is known which end that is.
func goes_to_hold(what: String, how: String) -> void:
	var one: Dictionary = hands.how_of(what, how)
	var who: String = str(one.get("with", ""))
	var side: String = "lift" if how == "pipe" else "office"
	_his_place = "lift" if who == ELECTRICIAN and side == "lift" else ""
	if who == "" or who != _with:
		return
	if _helper_at == HOLDS[side]:
		return
	_helper_at = HOLDS[side]
	(people[_with] as ApplicantView).hold_at(Vector3.INF)
	set_solid(_with, false)
	_walkers[_with].go(_helper_at[0] as Vector3, float(_helper_at[1]))


func _let_the_end_go() -> void:
	_helper_at = []
	_his_place = ""
	if _with != "":
		(people[_with] as ApplicantView).hold_at(Vector3.INF)
		set_solid(_with, true)
		_helper_turn = 4.0


func _on_ours_is_there() -> void:
	var ours := people[_with] as ApplicantView
	if not _helper_at.is_empty():
		ours.hold_at(_helper_at[2] as Vector3)
	elif _own_shown.begins_with("air/"):
		_step_up()
	elif _own_shown == "fetch":
		ours.visible = false
		set_solid(_with, false)
		_talk_spots[_with].enabled = false


## What they do meanwhile can be seen: they stand on their own ladder in the corridor, or they are out with the car.
func _show_own() -> void:
	if _with == "":
		return
	var own: Dictionary = its()["own"]
	var now: String = "" if own.is_empty() else str(own["what"]) if str(own["what"]) != "air" else "air/" + str(own["how"])
	if now == _own_shown:
		return
	_own_shown = now
	var ours := people[_with] as ApplicantView
	ours.hold_at(Vector3.INF)
	ours.global_position.y = 0.0
	_their_ladder.visible = false
	if not ours.visible:
		ours.visible = true
		ours.global_position = Vector3(0.4, 0, 5.6)
	_talk_spots[_with].enabled = true
	set_solid(_with, true)
	if now == "fetch":
		_walkers[_with].go(Vector3(0.05, 0, 6.1), 0.0)
	elif now.begins_with("air/"):
		var at: Transform3D = HomeDayHands._air_at(now.get_slice("/", 1))
		var there: Vector3 = _paths.nearest(at.origin, 0.42) if _paths.is_ready else Vector3.INF
		if there != Vector3.INF:
			_walkers[_with].go(there, atan2(at.origin.x - there.x, at.origin.z - there.z))
	else:
		_helper_turn = 5.0


func _step_up() -> void:
	var how: String = _own_shown.get_slice("/", 1)
	var ours := people[_with] as ApplicantView
	if HomeDayHands.LADDER.has(how):
		var place_there: Array = HomeDayHands.LADDER[how]
		_their_ladder.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(place_there[1]))), place_there[0] as Vector3)
		_their_ladder.visible = true
		ours.global_position = _their_ladder.global_transform * Vector3(0, 0.235, 0.30)
		ours.rotation.y = _their_ladder.rotation.y + PI
		sound_at("ladder_alu", ours.global_position, -5.0)
	ours.hold_at(HomeDayHands._air_at(how).origin)


## They stand where the player is, and never in the way.
func _ours_waits(delta: float) -> void:
	if _with == "" or not _helper_at.is_empty() or _own_shown != "" or not _paths.is_ready or _answers == _with or not people[_with].visible:
		return
	_helper_turn -= delta
	if _helper_turn > 0.0 or _walkers[_with].is_walking():
		return
	_helper_turn = 1.0
	var here: Vector3 = people[_with].global_position
	var feet: Vector3 = _player.global_position * Vector3(1, 0, 1)
	var best: Vector3 = here
	for there: Vector3 in HomePlay.WAITS_AT:
		if there.distance_to(feet) < best.distance_to(feet) and there.distance_to(feet) > 1.1:
			best = there
	if best != here and here.distance_to(feet) - best.distance_to(feet) > HomePlay.MOVES_ON:
		_walkers[_with].go(best, atan2(feet.x - best.x, feet.z - best.z))


# ---------------------------------------------------------------------------
# Those who live and work there

func _her_round(delta: float) -> void:
	if not _paths.is_ready or _walkers[MANAGER].is_walking() or _answers == MANAGER:
		return
	_her_wait -= delta
	if _her_wait <= 0.0:
		var next: Array = HER_ROUND[_round]
		var there := room.get_node("Places/" + str(next[0])) as Node3D
		_her_wait = float(next[1])
		_round = (_round + 1) % HER_ROUND.size()
		_walkers[MANAGER].go(there.global_position, there.global_rotation.y)


var _polish_turn: float = 0.0
var _polish_to: int = 1
var _hums: float = 0.0


func _is_polishing() -> bool:
	var floor_at: Array = its()["floor"]
	return not floor_at.is_empty() and int(_firm()["clock"]) >= int(floor_at[0]) and int(_firm()["clock"]) < int(floor_at[1])


func _show_polisher() -> void:
	var on: bool = _is_polishing()
	var him: Node3D = people[POLISHER]
	him.visible = on
	_talk_spots[POLISHER].enabled = on
	set_solid(POLISHER, on)
	var machine := room.get_node("StairHall/Polisher") as Node3D
	var with_him := him.get_node_or_null("Machine") as Node3D
	if with_him == null:
		with_him = machine.duplicate() as Node3D
		with_him.name = "Machine"
		him.add_child(with_him)
		with_him.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.52))
	machine.visible = not on


func _polish(delta: float) -> void:
	if not _is_polishing() or not _paths.is_ready:
		return
	_hums -= delta
	if _hums <= 0.0:
		_hums = 2.6
		sound_at("floor_polisher", people[POLISHER].global_position + Vector3(0, 0.3, 0), -14.0)
	if _walkers[POLISHER].is_walking():
		return
	_polish_turn -= delta
	if _polish_turn <= 0.0:
		_polish_turn = 1.4
		_walkers[POLISHER].go(POLISHES[_polish_to])
		_polish_to = 1 - _polish_to


## He goes from his chair to the other one while nobody sees it: he is quicker than one would think.
func _where_he_sits() -> void:
	var in_lift: bool = _chair.visible
	if in_lift == (_his_place == "lift") or _is_seen(people[ELECTRICIAN]) or _speaking == ELECTRICIAN:
		return
	var to: Transform3D = (room.get_node("Places/SeatElectrician") as Node3D).global_transform if in_lift else HIS_CHAIR
	if _sees(to.origin + Vector3(0, 0.9, 0)):
		return
	_chair.visible = not in_lift
	people[ELECTRICIAN].global_transform = to


func _is_seen(somebody: Node3D) -> bool:
	return somebody.visible and _sees(somebody.global_position + Vector3(0, 1.1, 0))


func _sees(at: Vector3) -> bool:
	if not _player.camera().is_position_in_frustum(at):
		return false
	var ray := PhysicsRayQueryParameters3D.create(_player.camera().global_position, at)
	ray.exclude = _bodies_there()
	return _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _who_is_in_the_way(walks: ClinicPeople) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(_player.global_position.x, 0, _player.global_position.z)]
	for who: String in people:
		if people[who] != walks and people[who].visible:
			out.append(people[who].global_position)
	return out


# ---------------------------------------------------------------------------
# What is said

func mouth_of(who: String) -> Vector3:
	return DRIVER_AT if who == "driver" else super(who) if people.has(who) else _player.camera().global_position


func syllable() -> void:
	if _speaking == NetworkSim.PLAYER:
		return
	if _speaking == "alarm_centre":
		mix.say(_speaking, Vector3.ZERO, true)
		return
	super()


func call_out(who: String, text: String, seconds: float) -> void:
	if _speaking != "" and people.has(_speaking) and people[_speaking].has_method("say_ended"):
		people[_speaking].call("say_ended")
	_aloud.clear()
	_speaking = who
	_hud.speak("You" if who == NetworkSim.PLAYER else name_of(who), text, seconds)
	_aloud_until = _now() + seconds
	_game._line_ready_at = maxf(_game._line_ready_at, _aloud_until)
	_game._line_ends_at = maxf(_game._line_ends_at, _aloud_until)
	if people.has(who) and people[who].has_method("say_started"):
		people[who].call("say_started")


func _look_up(who: String) -> void:
	if _answers != "" and people.has(_answers):
		people[_answers].call("look_at_player", false)
	_answers = who
	if who != "":
		people[who].call("look_at_player", true)


## Whoever has something to be asked is asked on the page. The others answer where they are.
func talk_to(who: String) -> void:
	if not people.has(who) or who == POLISHER:
		return
	pad.put_down()
	_queue.clear()
	var reply: Dictionary = _host.submit(TalkCommand.new(who))
	if not bool(reply["ok"]):
		tell(str(reply["text"]), 5.0)
		return
	var opening: Array = HomeTalk.lines(_state, who, str(reply["topic"]))
	if _choices_for(who).is_empty():
		_look_up(who)
		call_out(who, " ".join(PackedStringArray(opening)), maxf(Hud.reading_time(" ".join(PackedStringArray(opening))), SHORTEST))
		return
	_game._places.talks.begin_lines(who, people[who], name_of(who), who, opening, _choices_for.bind(who))


func leave_word(_who: String) -> String:
	return words_for("talk.close")


## Everything that can be said to somebody now. What has to be seen in the room is done when the page is shut.
func _choices_for(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if who == _with:
		for one: Dictionary in its()["own_works"] as Array:
			var hows: Array = (one["hows"] as Array).filter(func(how: Dictionary) -> bool: return str(how["why"]) == "")
			if hows.is_empty():
				continue
			var id: String = str(one["id"])
			var hours: String = words_for("talk.hours", {"hours": hows[0]["hours"]}) if hows.size() == 1 and str(hows[0]["hours"]) != "" else ""
			out.append({"id": id, "text": words_for("talk.ask." + id) + hours, "then": (func() -> void: _next_talk = _ask_where) if id == "air" else (func() -> void: _next_talk = _ask_for.bind(id, str(hows[0]["id"])))})
		return out
	for what: String in ["show", "password"] if who == MANAGER else ["cord"] if who == ELECTRICIAN else []:
		var one: Dictionary = _moment(what)
		if not one.is_empty() and str(one["why"]) == "":
			out.append({"id": what, "text": words_for("talk." + what), "then": func() -> void: _next_talk = _moment_now.bind(what)})
	for choice: Dictionary in PlaceTalk.choices(_state, who):
		if (choice.get("command", {}) as Dictionary).has("say") or choice.has("command"):
			choice["after"] = func() -> Array: return HomeTalk.lines(_state, who, "say/" + str(choice["id"]))
			out.append(choice)
	return out


func _ask_for(what: String, how: String) -> void:
	var reply: Dictionary = _host.submit(HomeAskCommand.new(what, how))
	if not bool(reply["ok"]):
		tell(str(reply["text"]), maxf(Hud.reading_time(str(reply["text"])), SHORTEST))
		return
	_play_back(reply, "")
	if what in ["plugs", "numbers"] and _paths.is_ready:
		_helper_turn = 9.0
		_walkers[_with].go(Vector3(1.75, 0, 0.72), -2.6)
	_game._save()
	hands.sync()


func _ask_where() -> void:
	_game._places.talks.begin_lines(_with, people[_with], name_of(_with), _with, [HomeTalk.voice(_with, words_for("talk.where_line"))], func() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for one: Dictionary in its()["own_works"] as Array:
			if str(one["id"]) == "air":
				for how: Dictionary in one["hows"] as Array:
					if str(how["why"]) == "":
						out.append({"id": str(how["id"]), "text": words_for("talk.where." + str(how["id"])) + words_for("talk.hours", {"hours": how["hours"]}), "then": func() -> void: _next_talk = _ask_for.bind("air", str(how["id"]))})
		return out)


func _on_talk_ended(who: String) -> void:
	if not is_here() or not people.has(who):
		return
	if _next_talk.is_valid():
		var next: Callable = _next_talk
		_next_talk = Callable()
		next.call_deferred()
	refresh()


# ---------------------------------------------------------------------------
# The pad: her paper, the letter with the numbers, and what was found out in January

func _write_pages() -> void:
	var asked: Dictionary = its()["asked"]
	var pages: Array[Dictionary] = [{"head": str(asked["head"]), "demands": (asked["lines"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))}]
	var letter: Dictionary = its()["letter"]
	var lines: Array = [str(letter["text"])]
	for line: Dictionary in letter["lines"] as Array:
		lines.append("%s: %s" % [line["name"], line["value"]])
	pages.append({"head": words_for("pad.letter", {"from": letter["from"]}), "demands": lines})
	var notes: Array = []
	var its_notes: Dictionary = _january["notes"]
	var numbers: Dictionary = SpringTalk.numbers(_state)
	for id: String in _firm()["spring"]["envelope"]["seen"] as Array:
		if its_notes.has(id):
			notes.append(str(its_notes[id]).format(numbers))
	for id: String in _firm()["clinic"]["heard"] as Array:
		var line: String = id.trim_prefix("home/")
		if line != id and its_notes.has(line):
			notes.append(str(its_notes[line]).format(numbers))
	if not notes.is_empty():
		pages.append_array(HomePadDrawing.pages_of(notes, str(_january["pad_head"])))
	if pages != _pages:
		_pages = pages
		pad.show_pages(_pages)


func show_drawing() -> void:
	if hands.is_full() or _drives or _cutting or _player.is_climbing():
		_hud.nudge_prompt()
	elif pad.is_read():
		pad.put_down()
	else:
		pad.read(0 if pad.at_page() >= pad.page_count() else pad.at_page())
		_sounds.play("paper", -8.0)
		_hud.clear_say()


func has_drawing() -> bool:
	return false


func own_keys() -> Array:
	return [["Tab", words_for("pad.key")]]


## The numbers from the letter stand on the yellow note while they are typed in.
func in_the_middle_of() -> Dictionary:
	if _game._open_sheet != _game._router5_sheet or _game._open_sheet == null or _game._router_at != "ha_box":
		return {}
	var lines: PackedStringArray = []
	for line: Dictionary in (its()["letter"] as Dictionary)["lines"] as Array:
		lines.append("%s: %s" % [line["name"], line["value"]])
	return {"note": words_for("note_router", {"lines": "\n".join(lines)})}


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	for who: String in _walkers:
		_walkers[who].hold(_answers == who or _game._places.talks.who == who)
		_walkers[who].process(delta)
	pad.process(delta)
	if not HomeTalk.is_there(_state):
		return
	hands.process(delta)
	_say_the_next()
	if _reads_page != not in_the_middle_of().is_empty():
		_reads_page = not _reads_page
		refresh()
	if _answers != "" and _speaking != _answers:
		_look_up("")
	if _lifted > 0.0 and _now() > _lifted:
		_lifted = 0.0
		room.call("lift_keyboard", false)
		_sounds.play("keyboard_down", -9.0)
	_player.holding = hands.is_full() or _cutting
	if _game._day_busy or _drives:
		return
	_polish(delta)
	_where_he_sits()
	if _game._open_sheet != null or _game._places.talks.is_on():
		return
	_her_round(delta)
	_ours_waits(delta)


func is_hidden(at: Vector3) -> bool:
	var spot: Vector3 = at
	var ray := PhysicsRayQueryParameters3D.create(_player.camera().global_position, spot.move_toward(_player.camera().global_position, 0.25))
	ray.exclude = _bodies_there()
	return not _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and spot.distance_to(_player.camera().global_position) > 2.0


# ---------------------------------------------------------------------------
# What can be clicked

func click() -> bool:
	if _cutting:
		_cutting = false
		_hud.clear_say()
		_sounds.play("plug_out", -3.0)
		_moment_now("cut_it")
		return true
	if pad.is_read():
		if pad.is_up():
			pad.turn()
		return true
	return hands.click_in_the_air(_game._look_target())


func button_up() -> void:
	hands.button_up()


func paper_prompt() -> Array:
	if _cutting:
		return [str(HomeDay.words("cut")["yes"]), true, words_for("cut.let_go")]
	if pad.is_read():
		return [words_for("pad.read"), pad.page_count() > 1, words_for("pad.away")]
	return []


func is_holding() -> bool:
	return hands != null and hands.is_full() or _cutting


func has_hands_full() -> bool:
	return hands != null and hands.is_full()


func _put_back() -> bool:
	if _cutting:
		_cutting = false
		_hud.clear_say()
		return true
	if pad.is_read():
		pad.put_down()
		return true
	return hands.put_back()


func click_port(port_id: String) -> bool:
	if hands.is_full():
		_hud.nudge_prompt()
		return true
	if _is_bare_line(port_id):
		var which: String = port_id.get_slice("/", 0).trim_prefix("ha_")
		if str(hands.how_of(which, "line")["why"]) == "":
			hands.take_line(which)
		else:
			_hud.nudge_prompt()
		return true
	return false


## The alarm box and the lift's box, as long as nothing leads from them to the shelf.
func _is_bare_line(port_id: String) -> bool:
	return port_id == "ha_alarm/eth0" and str(its()["alarm"]) == "" and not hands.how_of("alarm", "line").is_empty() or port_id == "ha_lift/eth0" and not bool(its()["lift"]) and not hands.how_of("lift", "line").is_empty()


## The socket of the alarm box looks at the floor, so whoever stands before it means the socket by the box. It has been looked at first, or they have been called.
func _offers_line(which: String) -> bool:
	return _is_bare_line("ha_%s/eth0" % which) and (bool(its()["called"]) or _has_looked("alarm_box"))


func _line_prompt(which: String) -> Array:
	var why: String = str(hands.how_of(which, "line")["why"])
	return [str(HomeDay.words("works")[which]["name"]), why == "", why if why != "" else hands.cost(which, "line")]


func _prompt(target: Interactable, free_hands: String) -> Array:
	var own: Array = hands.prompt(target)
	if not own.is_empty():
		return own
	if target.kind != "door" and hands.is_full():
		return [words_for("full"), false, words_for("right_end" if hands.has in ["end", "line"] else "right")]
	match target.kind:
		"port":
			if _is_bare_line(target.target):
				return _line_prompt(target.target.get_slice("/", 0).trim_prefix("ha_"))
		"look":
			if target.target == "alarm_box" and not _moment("call_alarm").is_empty():
				return [words_for("alarm.call"), true, words_for("alarm.call_note")]
			if target.target == "alarm_box" and _offers_line("alarm"):
				return _line_prompt("alarm")
			if target.target == "alarm_line" and not _moment("cut").is_empty() and _has_looked("alarm_line"):
				return [words_for("cut.take"), str(_moment("cut")["why"]) == "", str(_moment("cut")["why"])]
			return [_look_words(target.target), free_hands == "", free_hands]
		"door":
			return [_game._places.outing.prompt("door_shut" if bool(room.call("is_door_open", target.target)) else "door_open"), true, ""]
		"leave":
			if not bool(room.call("is_door_open", "entrance")):
				return [words_for("home.door"), true, ""]
			return [words_for("home.go"), true, words_for("home." + ("done" if bool(its()["done"]) else "last" if int(its()["nth"]) > 1 else "not_done"))]
		"sit":
			var one: Dictionary = hands.how_of(target.target, "sit")
			if one.is_empty() or _sits:
				return []
			return [words_for("sit." + target.target), str(one["why"]) == "", str(one["why"]) if str(one["why"]) != "" else big(str(one["hours"])) + "."]
		"person":
			if target.target == POLISHER:
				return [name_of(POLISHER), false, ""]
		BIRD:
			return [words_for("seen.bird"), true, ""]
	return []


func _has_looked(spot: String) -> bool:
	return (its()["looked"] as Array).has(spot)


func _look_words(id: String) -> String:
	var words: Dictionary = _january["looks"]
	for start: String in words:
		if id == start or (start.ends_with("_") and id.begins_with(start)):
			return str(words[start])
	return str(words["other"])


func _use(target: Interactable) -> bool:
	if hands.use(target):
		return true
	if target.kind != "door" and hands.is_full():
		_hud.nudge_prompt()
		return true
	match target.kind:
		"look":
			if target.target == "alarm_box" and not _moment("call_alarm").is_empty():
				sound("phone_pick_up", -6.0)
				_moment_now("call_alarm")
			elif target.target == "alarm_box" and _offers_line("alarm"):
				click_port("ha_alarm/eth0")
			elif target.target == "alarm_line" and not _moment("cut").is_empty() and _has_looked("alarm_line"):
				_moment_now("cut")
			else:
				_look_at_it(target)
		"door":
			if SippbackenRoom.LOCKED.has(target.target):
				tell(words_for("seen.locked"), SHORTEST)
			room.call("set_door", target.target, not bool(room.call("is_door_open", target.target)))
		"leave":
			if not bool(room.call("is_door_open", "entrance")):
				room.call("set_door", "entrance", true)
			else:
				_drive_home()
		"sit":
			if str(hands.how_of(target.target, "sit").get("why", "no")) == "":
				_sit_down(target.target)
			else:
				_hud.nudge_prompt()
		BIRD:
			var answers: Array = _january["bird_says"]
			tell(str(answers[_bird % answers.size()]), SHORTEST)
			_sounds.play("budgie_near", -8.0)
			_bird += 1
		_:
			return target.kind == "person" and target.target == POLISHER
	return true


func _look_at_it(target: Interactable) -> void:
	var reply: Dictionary = _host.submit(LookAtHomeCommand.new(target.target))
	var text: String = str(reply["text"])
	var seconds: float = maxf(Hud.reading_time(text), SHORTEST)
	tell(text, seconds)
	if not bool(reply["ok"]):
		return
	match target.target:
		"keyboard_note":
			room.call("lift_keyboard", true)
			_sounds.play("keyboard_up", -8.0)
			_lifted = _now() + seconds
		"wall_concrete", "wall_concrete_lift":
			_sounds.play("knock_concrete", -5.0)
		"wall_thin":
			_sounds.play("knock_plaster", -4.0)
	_game._save()
	hands.sync()
	refresh()


## The player sits there while half an hour goes by on the wall.
func _sit_down(which: String) -> void:
	_sits = true
	sound("chair_sit", -6.0)
	_player.can_walk = false
	_player.lean_to(BENCH_AT if which == "wait" else COFFEE_AT, Player.FOV, 1.3)
	await _game.get_tree().create_timer(1.4).timeout
	if room == null:
		return
	work(which, "sit", "")
	if which == "coffee":
		sound("coffee_sip", -6.0)
	await _game.get_tree().create_timer(RUNS_FOR + 0.8).timeout
	while room != null and not _queue.is_empty():
		await _game.get_tree().process_frame
	if room == null:
		return
	sound("chair_stand", -6.0)
	_player.lean_back(1.0)
	_player.can_walk = true
	_sits = false


# ---------------------------------------------------------------------------
# At the door

## What is said when the player comes in, as soon as it is light.
func say_at_the_door(reply: Dictionary) -> void:
	for line: Dictionary in reply.get("says", []) as Array:
		_queue.append({"who": str(line["who"]), "text": str(line["text"])})


## The last thing Inger Stavling said, told when the player is home, and then the pad.
func tell_at_home(reply: Dictionary) -> void:
	var said: PackedStringArray = []
	for line: Dictionary in reply["says"] as Array:
		said.append(("%s: %s" % [name_of(str(line["who"])), line["text"]]) if str(line["who"]) != "" else str(line["text"]))
	if not said.is_empty():
		_hud.say("\n".join(said), maxf(Hud.reading_time(" ".join(said)), 7.0))
	_game._places.evening.show_pad(reply["pad"] as Array)


# ---------------------------------------------------------------------------
# Home again

func _drive_home() -> void:
	_drives = true
	pad.put_down()
	_queue.clear()
	await _game._places.outing.go(NetworkSim.GARAGE)
	_drives = false


# ---------------------------------------------------------------------------
# The card and the yellow tags

func card_line() -> String:
	return hands.card() if hands != null and HomeTalk.is_there(_state) else ""


func step_where(step: String) -> String:
	if step != "home_work" or not HomeTalk.is_there(_state):
		return ""
	var rest: String = "card_rest"
	if int(_firm()["clock"]) >= int(its()["supper"]):
		rest = "card_supper"
	elif int(its()["took"]) == 0 and str((its()["at"] as Dictionary)["box"]) == "":
		rest = "card_start"
	return words_for("card_free", {"clock": str(its()["clock_text"]), "rest": words_for(rest)})


func marks_for(target: Dictionary) -> Array[Dictionary]:
	if str(target["kind"]) == "person" and hands != null and HomeTalk.is_there(_state):
		return hands.marks()
	return super(target)


func step_sound() -> String:
	return "lino_step"
