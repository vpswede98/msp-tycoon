class_name RacePlay
extends PlacePlay
## Race day in the gravel pit. The player takes a drum by its handle and lays the cable by walking, plugs in what stands at each end, finds out why everything
## stopped at once, and rolls it all up again when the others have gone.
##
## This class holds the pieces together: RaceSet puts things where they stand, RaceWays knows the ground, RaceCables draws what lies on it, RaceDrums is the
## drum in the hand, RaceHeats the cars, RacePeople who stands where and RaceBoard what the projector shows. What happens is always the host's: see RaceDay.

## Its room. A test may put another one here before the game starts.
static var scene: String = "res://game/places/track.tscn"

const HUT_DOOR := "hut"
const YARD_PACE := 2.15          ## 3.8 m a second: it is eighty metres to the hut, and nothing happens on the way
const DRUM_PACE := 1.55          ## with a cable that trails behind
## An ordinary cable is laid on the ground from here on, and is this long.
const TRAILS_FROM := 3.2
const PATCH_LONG := 30.0         ## from the horse box to the caravan with room to spare: Jocke says that it is enough
const PLUG_REACH := 5.5           ## metres that a plug can be carried from where its cable lies
const JOINS_IN := 2.6             ## seconds to put a joint on a cable
const CARD_AFTER := 7.0           ## seconds from the winner to the evening
const BIG_HOLD := Vector3(0.0, -0.30, -0.58)
const IN_THE_BOOT := Vector3(0.12, 0.66, -1.75)
const LIFTS_IN := 150.0           ## seconds for the fog to go
## What lies over a free port without being what somebody with a cable in the hand means.
const OVER_A_SOCKET: Array[String] = ["port", "pc", "router", "router5", "switch", "race_road"]
const ONE_PORT := "eth0"
const TOO_FAR := 4.0              ## metres from which a box is still pointed at, and not only looked towards
## The green box alone, in the metres of the bench it stands on.
const TIMES_BOX := AABB(Vector3(-0.44, 0.79, -0.18), Vector3(0.41, 0.17, 0.33))
## What lies on the ground, and is not seen through the kiosk, the caravan, the horse box or the bench at the finish line.
const ON_THE_GROUND: Array[String] = [RaceCables.ROAD, RaceCables.CRUSHED, RaceCables.LOOSE]
## The ropes of the kiosk are as thin as ropes.
const HIDES: Dictionary[String, int] = {"kiosk": 6, "caravan": 9, "sheet": 7, "finish": 1}
## The opening in the front cloth of the kiosk, and how far forward that hangs: in its own metres.
const OPENING := Rect2(-1.2, 1.10, 2.4, 0.9)
const FRONT := 1.05
const AT_A_BOX := 1.9             ## metres from a box where the drum is held further to the side
## Over the door of each, clear of its roof and of what is painted on it: in the metres of the thing.
const WAY_IN: Dictionary[String, Vector3] = {"caravan": Vector3(-0.86, 2.52, 1.05), "sheet": Vector3(0.90, 2.45, -0.71)}
const WATCHES: PackedStringArray = ["race_heats", "race_again", "race_last"]
const CORNER := Vector3(16.1, 1.25, -8.6)
const PIPE_END: Dictionary[String, String] = {"race_pipe_east": "east", "race_pipe_west": "west"}
## What each cable step is from and to.
const LAYS: Dictionary[String, Array] = {"race_hut": ["hut", "caravan"], "race_finish": ["caravan", "finish"], "race_kiosk": ["caravan", "kiosk"]}
const PLUGS: Dictionary[String, Array] = {"race_laptop": [RaceDay.LAPTOP, "caravan"], "race_times": [RaceDay.TIMES, "finish"], "race_cards": [RaceDay.CARDS, "kiosk"],
		"race_sheet": [RaceDay.SCREEN, "caravan"]}

var out: RaceSet
var ways: RaceWays
var cables: RaceCables
var drums: RaceDrums
var heats: RaceHeats
var folk: RacePeople
var board: RaceBoard
var track_mix: TrackMix
var _boxes: Dictionary[String, AABB] = {}        ## each box with ports, in its own metres
var _meant: String = ""            ## the one of them that the dot is on
var _means_plug: bool = false      ## with empty hands it is a plug in it that is meant, and not a free port
var _was_within: String = ""       ## the caravan or the horse box, while he is in it
var _held_road: Dictionary = {}      ## the plug in the hand: {"road", "end"}
var _trail: RaceTrail                ## an ordinary cable that is being taken from one place to another
var _big: Node3D                     ## the switch with settings, before it stands in the caravan
var _big_goes: Interactable          ## where it is put down, while it is in the hands
var _has_big: bool = false
var _lamp: StartLampView
var _is_dusk: bool = false           ## it is shown as evening
var _final_at: float = -1.0          ## when somebody won it
var _joins: bool = false
var _clock_was: String = ""
var _called_until: float = -1.0      ## when what Micke is calling out now has been said
var _sheet_lit: float = -1.0
var _in: Array[Dictionary] = []      ## those who have come in, in this heat


func _on_build() -> void:
	_game._places.talks.ended.connect(_on_talk_ended)


func its() -> Dictionary:
	return _firm().get("race", {}) as Dictionary


func stage() -> String:
	return str(its().get("state", ""))


func say(key: String, values: Dictionary = {}) -> String:
	return RaceErrand.say(key, values)


func _facts() -> Dictionary:
	return OutWork.read_file(RaceDay.SITES_PATH)[RaceDay.SITE] as Dictionary


func _facts_of(device_id: String) -> Dictionary:
	for device: Dictionary in _facts()["devices"]:
		if str(device["id"]) == device_id:
			return device
	return {}


# ---------------------------------------------------------------------------
# Coming and going

func enter(its_room: Node3D) -> void:
	out = RaceSet.new()
	out.set_out(its_room)
	super(its_room)


func _on_enter() -> void:
	ways = RaceWays.new()
	ways.room = room
	for thing: String in ["caravan", "kiosk", "sheet", "finish", "plank"]:
		ways.models[thing] = out.models[thing]
	cables = RaceCables.new()
	cables.name = "RaceCables"
	room.add_child(cables)
	cables.setup(self, ways)
	drums = RaceDrums.new()
	drums.name = "RaceDrums"
	room.add_child(drums)
	drums.setup(self, cables)
	drums.rolled.connect(func(_road: int) -> void: _game._steps._refresh_guide())
	track_mix = TrackMix.new()
	track_mix.name = "TrackMix"
	room.add_child(track_mix)
	track_mix.setup(room as TrackRoom, _sounds)
	track_mix.set_generator(true)
	heats = RaceHeats.new()
	heats.name = "RaceHeats"
	room.add_child(heats)
	heats.setup(self, room, track_mix)
	heats.happened.connect(_on_happened)
	heats.stood_ready.connect(_on_ready)
	heats.went.connect(_on_went)
	heats.passed.connect(_on_passed)
	heats.halfway.connect(func(number: int) -> void: say_aloud("micke", say("calls.half_%d" % number)))
	folk = RacePeople.new(self)
	folk.enter()
	board = RaceBoard.new()
	board.date = str(its()["date"])
	room.add_child(board)
	if str(its()["lamp"]) == RaceDay.TAKEN:
		_lamp = out.hang_the_lamp()
	_player.ground = _floor_at
	_is_dusk = stage() == RaceDay.EVENING
	_show_the_big_one()
	_show_light(true)
	folk.show_evening(_is_dusk)
	if stage() != RaceDay.MORNING:
		_player.place_at((room.call("spot", "PlayerEvening") as Node3D).global_transform)
	else:
		_player.place_at((room.call("spot", "PlayerStart") as Node3D).global_transform)


func _on_leave() -> void:
	drums.leave()
	folk.leave()
	_forget_trail()
	_held_road = {}
	_has_big = false
	_big = null
	_big_goes = null
	_lamp = null
	_in.clear()
	_final_at = -1.0
	_sheet_lit = -1.0
	_clock_was = ""
	_player.ground = Callable()
	_player.pace = 1.0
	_player.carrying = false
	for piece: String in ["out", "ways", "cables", "drums", "heats", "folk", "board", "track_mix"]:
		set(piece, null)


func next_evening() -> void:
	return


func _on_change(before: Dictionary) -> void:
	cables.refresh(_held_road, int(drums.rolling.get("road", -99999)))
	drums.refresh()
	_show_the_big_one()
	_show_light(before.is_empty())
	for spot: Interactable in _spots("leave"):
		spot.enabled = true
	# When the last race is over nothing is plugged in or joined any more. It is only rolled up.
	for kind: String in [RaceCables.CRUSHED, RaceCables.LOOSE]:
		for spot: Interactable in _spots(kind):
			spot.enabled = RaceDay.WORKING.has(stage())


## How high a foot is there: the ground, the floor of the hut, and what was driven out that can be stepped up on.
func _floor_at(feet: Vector3) -> float:
	var things: Array = [[out.models["caravan"], "race_caravan"], [out.models["sheet"], "race_horsebox"], [out.models["plank"], "race_plank"]]
	return RaceThings.floor_over(things + cables.floors(), feet, float(room.call("floor_at", feet)))


func floor_under(at: Vector3) -> float:
	return _floor_at(at)


func is_rolling_up() -> bool:
	return stage() == RaceDay.EVENING


func where_he_stopped() -> Vector2:
	return heats.where_he_stopped() if heats != null else Vector2.ZERO


## Fog when they come, and it is gone before anybody drives.
func _show_light(at_once: bool) -> void:
	var wanted: String = "evening" if _is_dusk else "day"
	if stage() == RaceDay.MORNING and (its()["roads"] as Array).size() < 2:
		wanted = "fog"
	if str(room.get("light")) != wanted or at_once:
		room.call("set_light", wanted, 0.0 if at_once or wanted == "evening" else LIFTS_IN)
		out.show_shade(wanted)
		RaceThings.set_ceiling(out.models["caravan"], true)


# ---------------------------------------------------------------------------
# While the player is there

func _on_process(delta: float) -> void:
	drums.process(delta)
	if not _game._day_busy:
		heats.process(delta)
	folk.process(delta, _game._places.talks.who)
	_mind_the_cable()
	_hold_the_big_one(delta)
	_show_the_time()
	var is_in: bool = ways.is_inside(_player.global_position)
	var within: String = ways.within_what(_player.global_position)
	if within != _was_within:
		_was_within = within
		_game._steps._refresh_guide()
	_player.pace = 1.0 if is_in else DRUM_PACE if _has_big or _joins or drums.is_trailing() else YARD_PACE
	if _final_at > 0.0 and _now() - _final_at > CARD_AFTER and not _game._day_busy and _game._open_sheet == null:
		_final_at = -1.0
		_let_it_be_evening()


## They have loaded up and gone. The sun is over the trees in the west.
func _let_it_be_evening() -> void:
	if _game._held != null:
		_game._hands._put_cable_away()
	drums.put_down(Vector3.INF, true)
	await _game._evenings._behind_a_card(say("card_evening"), 2.6, ["car_start_gravel"], func() -> void:
		_is_dusk = true
		heats._stand_as_it_is()
		folk.show_evening(true)
		_show_light(true)
		cables.refresh()
		_player.place_at((room.call("spot", "PlayerEvening") as Node3D).global_transform))
	_game._talk._friend_check()      # the step was held back until now: see in_the_middle_of()


func step_sound() -> String:
	if ways == null or _floor_at(_player.global_position) > float(room.call("floor_at", _player.global_position)) + 0.05:
		return "step"
	return track_mix.step_sound(_player.global_position)


## The clock in the timing box, on the sheet, and the lamps on the box.
func _show_the_time() -> void:
	var works: Dictionary = its().get("works", {})
	var now: String = heats.clock_text()
	if now != _clock_was:
		_clock_was = now
		RaceThings.show_time(out.models["finish"], now)
		RaceThings.set_lamp(out.models["finish"], "LampClear", 2.6 if heats.is_driving() or heats.is_now == RaceHeats.Is.READY else 0.5)
	var has_laptop: bool = bool(works.get("sheet", false))
	board.heat = maxi(1, heats.heat)
	board.clock = now
	board.note = "" if has_laptop and bool(works.get("times", false)) else str(RaceErrand.say("board.no_time" if has_laptop else "board.waiting"))
	board.rows = _in
	board.winners = _winners()
	board.refresh()
	if _sheet_lit < 0.0:
		_sheet_lit = 1.0
		RaceThings.set_picture(out.models["sheet"], board.get_texture(), 1.0)


## Whoever has won so far, from the host.
func _winners() -> Array[Dictionary]:
	var done: int = {RaceDay.MORNING: 0, RaceDay.HEATS: maxi(0, int(its()["beat"]) - 1), RaceDay.STORM: 2, RaceDay.MENDED: 2, RaceDay.EVENING: 4}.get(stage(), 3)
	var all: Array = RaceDay.words()["heats"]
	var found: Array[Dictionary] = []
	for i: int in done:
		found.append({"heat": all[i]["name"], "winner": all[i]["winner"], "time": all[i]["time"]})
	return found


# ---------------------------------------------------------------------------
# The heats

func _on_ready(number: int) -> void:
	_in = []
	_show_lamp(StartLampView.NO)
	say_aloud("micke", say("calls.line", {"heat": _heat_name(number)}))


## Jocke has something to say that is not read to its end in so many seconds.
func is_explaining(seconds: float) -> bool:
	return _game._pending_line != "" or _game._line_ends_at - _now() > seconds


func _heat_name(number: int) -> String:
	return str((RaceDay.words()["heats"] as Array)[number - 1]["name"])


func _on_went(_number: int) -> void:
	_show_lamp(StartLampView.OK)


func _show_lamp(state: String) -> void:
	if _lamp == null:
		return
	var lamps: Array[Dictionary] = []
	for i: int in range(1, StartLampView.LAMPS + 1):
		lamps.append({"id": i, "state": state})
	_lamp.show_lamps(lamps, false)


## He calls out through the megaphone, and that is heard over the whole pit. The button first.
func syllable() -> void:
	if _speaking != "micke":
		super()
		return
	if _called_until != _aloud_until:
		_called_until = _aloud_until
		track_mix.call_out("megaphone_press", mouth_of("micke"), -8.0)
	track_mix.call_out("voice_horn", mouth_of("micke"), 0.0)


func _on_passed(car: int) -> void:
	_sounds.play_at("time_box_print", out.models["finish"].global_position, -4.0)
	var i: int = (RaceHeats.DRIVE[heats.heat - 1] as Array).find(car)
	var time: float = heats._winner_time() + float(RaceHeats.BEHIND[heats.heat - 1][i])
	_in.append({"car": str(RaceCar.CARS[car - 1]["on_it"]), "driver": say("board.drivers.%d" % car), "time": "%d:%04.1f" % [floori(time / 60.0), fmod(time, 60.0)]})


func _on_happened(events: Array) -> void:
	for event: Dictionary in events:
		match str(event["type"]):
			"race_crushed":
				_sounds.play_at("race_crunch", cables.crushed_place(cables.road(int(event["road"]))), 0.0)
				if not bool(event["had_spare"]):
					say_aloud("micke", say("calls.crushed"))
				elif str(event["lamp"]) != "":
					say_aloud("zeb", say("calls.lamp_" + str(event["lamp"])))
			"race_heat":
				var number: int = int(event["no"])
				var won: Dictionary = (RaceDay.words()["heats"] as Array)[number - 1]
				say_aloud("micke", say("calls.heat", {"heat": won["name"], "winner": won["winner"], "time": won["time"]}))
			"race_storm":
				_show_lamp(StartLampView.NO)
				say_aloud("micke", say("calls.storm"))
			"race_over":
				say_aloud("micke", say("calls.over", {"winner": event["winner"], "time": (RaceDay.words()["heats"] as Array)[-1]["time"]}))
				_final_at = _now()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# People

func talk_to(who: String) -> void:
	if not people.has(who):
		return
	var reply: Dictionary = _host.submit(RaceTalkCommand.new(who))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_game._places.talks.begin_lines(who, people[who], RaceTalk.called(who), who, reply["lines"], _answers_to.bind(who))


func _answers_to(who: String) -> Array[Dictionary]:
	var said: Array[Dictionary] = []
	var begin: String = RaceTalk.begin_text(its()) if who == RaceTalk.MICKE else ""
	if begin != "":
		said.append({"id": "begin", "text": begin, "then": _begin})
	return said


func _begin() -> void:
	var reply: Dictionary = _host.submit(StartRaceCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 6.0)


## He has counted it twice.
func _on_talk_ended(who: String) -> void:
	if not is_here() or who != RaceTalk.LASSE or stage() != RaceDay.EVENING or bool(its()["paid"]):
		return
	var reply: Dictionary = _host.submit(RacePayCommand.new())
	if bool(reply["ok"]):
		_sounds.play("cash_box", -6.0)
		_hud.say(say("paid", {"kr": PaperTheme.number(int(reply["kr"]))}), 4.0)


# ---------------------------------------------------------------------------
# A cable in the hand

func draws(cable: Dictionary) -> bool:
	return cables != null and (cables.is_long(cable) or not RaceCables.road_of_cable(_state, int(cable["id"])).is_empty())


## What it goes between: what each plug sits in, and the place where one lies loose.
func _names_of(road: Dictionary) -> Dictionary:
	return {"from": _end_name(road, "a"), "to": _end_name(road, "b"), "metres": RaceErrand.metres(int(road["metres"]))}


func _end_name(road: Dictionary, end: String) -> String:
	if str(road[end]) != "":
		return _thing_name(str(road[end]))
	return str((RaceDay.words()["spots"] as Dictionary)[road["from" if end == "a" else "to"]])


static func _thing_name(port: String) -> String:
	return str((RaceDay.words()["things"] as Dictionary)[port.get_slice("/", 0)])


## Where the cable of this plug goes, for whoever stands by it. It says so too when it is not one of the player's own.
func _goes_to(port: String) -> String:
	var there: Dictionary = cables.plug_in(port)
	if there.is_empty():
		var id: int = int(_game._port_info(port).get("cable_id", -1))
		for one: Dictionary in _state["cables"]:
			if int(one["id"]) == id:
				return say("goes", {"to": _thing_name(str(one["b"] if str(one["a"]) == port else one["a"]))})
		return ""
	var road: Dictionary = there["road"]
	return say("goes" if str(road["by"]) == RaceRoads.YOU else "goes_grey", {"to": _end_name(road, "b" if str(there["end"]) == "a" else "a")})


func click_port(port: String) -> bool:
	var there: Dictionary = cables.plug_in(port)
	var is_used: bool = int(_game._port_info(port).get("cable_id", -1)) != -1 or not there.is_empty()
	if port.get_slice("/", 0) == RaceDay.LINE or port == RaceDay.ROUTER + "/wan":
		_hud.say(say("line_port"), 4.0)
		return true
	if stage() == RaceDay.EVENING:
		_hud.say(say("port_evening"), 4.0)
		return true
	if not _held_road.is_empty():
		if is_used:
			_hud.say(say("in_use"), 4.0)
			return true
		_plug_road(port)
		return true
	if _game._held == null:
		if not there.is_empty():
			_pull_road(int(there["road"]["id"]), str(there["end"]), port)
			return true
		return is_used and _pull_long(int(_game._port_info(port)["cable_id"]), port)
	if _game._held_fixed_port in ["", port]:
		return false
	if is_used:
		_hud.say(say("in_use"), 4.0)
		return true
	if cables.spot_of(port) == cables.spot_of(_game._held_fixed_port):
		return false
	_plug_long(port)
	return true


## A plug with its bit of cable, up from where the rest of it lies.
func _hold_new(colour: Color, thick: float, from: Transform3D) -> CableView:
	var view: CableView = _game._hands._new_cable_view()
	view.radius = thick
	view.colour = colour
	view.run_out_of(0, from)
	_game._held = view
	_game._held_end = 1
	_game._held_fixed_port = ""
	_game._held_was_in = ""
	return view


static func _up_from(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), at)


func _foot_of(id: int, end: String) -> Vector3:
	var way: PackedVector2Array = cables.on_field[id]
	return ways.on_ground(way[0] if end == "a" else way[-1])


func _pull_road(id: int, end: String, port: String) -> void:
	var where: Vector3 = _game._mouth(port).origin
	var reply: Dictionary = _host.submit(PlugRoadCommand.new(id, end, ""))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("plug_out", where)
	_take_plug(id, end)


func _take_plug(id: int, end: String) -> void:
	_held_road = {"road": id, "end": end}
	_hold_new(RaceCables.colour_of(cables.road(id)), RaceWays.RADIUS, _up_from(_foot_of(id, end)))
	cables.refresh(_held_road)
	_game._steps._refresh_guide()


func _plug_road(port: String) -> void:
	var reply: Dictionary = _host.submit(PlugRoadCommand.new(int(_held_road["road"]), str(_held_road["end"]), port))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 6.0)
		return
	_sounds.play_at("plug_in", _game._mouth(port).origin)
	_drop_held()


func _drop_held() -> void:
	_held_road = {}
	if _game._held != null:
		_game._held.queue_free()
	_game._held = null
	_game._held_fixed_port = ""
	_forget_trail()
	cables.refresh()
	_game._steps._refresh_guide()


## The cable is put away. One that lies over the field stays where it is, and its plug lies in the grass.
func let_go() -> bool:
	if _held_road.is_empty():
		_forget_trail()
		return false
	_sounds.play("cable_drop", -8.0)
	_hud.say(say("plug_down"), 3.0)
	_drop_held()
	return true


func holding() -> Array:
	if _held_road.is_empty():
		return []
	return [say("hold_plug", _names_of(cables.road(int(_held_road["road"])))), say("hold_plug_how")]


# An ordinary cable from one place to another, such as from the horse box to the caravan.

func _forget_trail() -> void:
	if _trail != null and is_instance_valid(_trail):
		_trail.queue_free()
	_trail = null


func _begin_trail(port: String, colour: Color) -> void:
	_trail = RaceTrail.new()
	_trail.radius = CableView.RADIUS
	room.add_child(_trail)
	var spot: String = cables.spot_of(port)
	_trail.begin(ways, port, _game._mouth(port), spot, cables.free_lane(spot), colour)


func _pull_long(id: int, port: String) -> bool:
	var there: Dictionary = {}
	for one: Dictionary in _state["cables"]:
		if int(one["id"]) == id and cables.is_long(one):
			there = one
	if there.is_empty():
		return false
	var other: String = str(there["b"] if str(there["a"]) == port else there["a"])
	var way: PackedVector2Array = cables.on_field[-id - 1].duplicate()
	if str(there["b"]) == other:
		way.reverse()
	var reply: Dictionary = _host.submit(DisconnectCableCommand.new(id))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return true
	_sounds.play_at("plug_out", _game._mouth(port).origin)
	_begin_trail(other, RaceCables.PATCH)
	way.remove_at(way.size() - 1)
	_trail.points = way
	_hold_new(RaceCables.PATCH, CableView.RADIUS, _up_from(_player.global_position))
	_game._held_fixed_port = other
	_game._held_was_in = port
	_game._steps._refresh_guide()
	return true


func _plug_long(port: String) -> void:
	var fixed: String = _game._held_fixed_port
	var reply: Dictionary = _host.submit(ConnectCableCommand.new(fixed, port))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 6.0)
		return
	if _trail != null:
		var spot: String = cables.spot_of(port)
		var way: PackedVector2Array = _trail.way_to(spot, cables.free_lane(spot))
		for one: Dictionary in _state["cables"]:
			if int(one["id"]) == int(reply["cable_id"]) and str(one["a"]) != fixed:
				way.reverse()
		cables.walked[int(reply["cable_id"])] = way
	_sounds.play_at("plug_in", _game._mouth(port).origin)
	_drop_held()


## What is held is never pulled further than it reaches.
func _mind_the_cable() -> void:
	var held: CableView = _game._held
	if held == null:
		if _trail != null or not _held_road.is_empty():
			_drop_held()
		return
	var feet: Vector3 = _player.global_position
	if not _held_road.is_empty():
		if _foot_of(int(_held_road["road"]), str(_held_road["end"])).distance_to(feet) > PLUG_REACH:
			_hud.say(say("no_further"), 5.0)
			_sounds.play("cable_drop", -8.0)
			_drop_held()
		return
	var fixed: String = _game._held_fixed_port
	if fixed == "" or not _game._has_socket(fixed):
		return
	var mouth: Transform3D = _game._mouth(fixed)
	if _trail == null:
		if mouth.origin.distance_to(feet) > TRAILS_FROM:
			_begin_trail(fixed, held.colour)
		return
	_trail.follow(feet)
	var end: int = _game._held_end
	var from: Vector3 = held.plug_middle(end) + Vector3(0, -0.26, 0) + _player.global_basis.z * 0.16
	_trail.show_to(from)
	held.run_out_of(1 - end, _up_from(from))
	if _trail.points.size() == 1 and mouth.origin.distance_to(feet) < TRAILS_FROM - 0.6:
		_forget_trail()
		held.seat(1 - end, mouth, false)
	elif _trail.metres(Vector2(feet.x, feet.z)) > PATCH_LONG:
		_hud.say(say("patch_end"), 5.0)
		_game._hands._put_cable_away()


# ---------------------------------------------------------------------------
# The switch with settings

## It lies in the back of the car from the break on, until somebody carries it to the caravan.
func _show_the_big_one() -> void:
	var kind: String = str(its().get("big", ""))
	if kind != "" and not _devices.has(RaceDay.BIG):
		add_device(out.put_in_the_big_one(kind))
	# On the way home it is out of the network before the room is gone.
	if kind != "" and _devices.has(RaceDay.BIG) and (_state["devices"] as Dictionary).has(RaceDay.BIG):
		_devices[RaceDay.BIG].visible = bool(its()["big_in"])
		for port: String in _devices[RaceDay.BIG].port_names:
			_devices[RaceDay.BIG].show_port(port, _state["devices"][RaceDay.BIG]["ports"][port])
	if kind == "" or bool(its()["big_in"]) or not stage() in [RaceDay.BREAK, RaceDay.FINAL]:
		if _big != null:
			_big.queue_free()
			_big_goes.queue_free()
			_big = null
			_big_goes = null
		if _has_big:
			_has_big = false
			_player.carrying = false
		return
	if _big != null:
		return
	_big = Node3D.new()
	_big.name = "BigSwitch"
	_big.add_child(RacePeople._model(RaceSet.big_file(kind)))
	room.add_child(_big)
	out._spot(_big, "race_big", "race_big", Vector3(0, 0.03, 0), 0.30, 2.6)
	_big_goes = out._spot(out.mark("caravan", "SwitchSpot"), "race_big_goes", "race_big_goes", Vector3(0, 0.02, 0), 0.16, 1.8, 0)
	_put_big_back()


func _put_big_back() -> void:
	_has_big = false
	_big_goes.enabled = false
	_player.carrying = false
	_big.global_transform = out.car.global_transform * Transform3D(Basis(Vector3.UP, 0.4), IN_THE_BOOT)


func _hold_the_big_one(delta: float) -> void:
	if not _has_big or _big == null:
		return
	var camera: Transform3D = _player.camera().global_transform
	_big.global_transform = _big.global_transform.interpolate_with(camera * Transform3D(Basis(Vector3.RIGHT, 0.25), BIG_HOLD), clampf(delta * 13.0, 0.0, 1.0))


func _place_big() -> void:
	var reply: Dictionary = _host.submit(RaceSwitchCommand.new(true))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play("cable_drop", -4.0)
	_hud.say(say("big_in"), 6.0)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# What can be clicked

func has_hands_full() -> bool:
	return drums != null and drums.carried != -1 or _has_big or _joins


func is_holding() -> bool:
	return has_hands_full()


## The end of a cable that goes into a port: the drum's, a plug that was pulled out, or an ordinary cable's.
func _has_an_end() -> bool:
	if stage() == RaceDay.EVENING or _has_big or _joins:
		return false
	return drums.carried != -1 and drums.rolling.is_empty() or not _held_road.is_empty() or _game._held != null


## Empty hands, while there is still something to plug in or pull out.
func _has_empty_hands() -> bool:
	return stage() != RaceDay.EVENING and _game._held == null and _held_road.is_empty() and not has_hands_full()


## With a cable in the hand a box means its free port. With empty hands it means the plug in it that is nearest to the dot, from every side: it is as easy
## to pull one out as it was to put it in.
func means_a_socket(seen: Interactable, origin: Vector3, direction: Vector3) -> bool:
	_means_plug = false
	if drums == null or seen != null and not seen.kind in OVER_A_SOCKET:
		return false
	if _has_empty_hands() and (seen == null or seen.kind == RaceCables.ROAD):
		_means_plug = true
		_meant = _box_under(seen, origin, direction)
		_means_plug = _meant != ""
		return _means_plug
	# With empty hands the laptop is sat down at, except while the next thing to do is to plug it in: its port is behind the screen.
	if not _has_an_end() and not (seen != null and seen.kind == "pc" and _game._held == null and not has_hands_full() and _game._wanted_ports.has(seen.target + "/" + ONE_PORT)):
		return false
	if seen != null and seen.kind == "port" and (_is_free(seen.target) or _is_own_end(seen.target)):
		return false
	_meant = _box_under(seen, origin, direction)
	return _meant != ""


## The port on the box under the dot that is nearest to the dot: a free one, or for empty hands one with a plug in it.
func free_socket(origin: Vector3, direction: Vector3, further: float) -> Interactable:
	var there: Array[Interactable] = []
	for port: String in _devices[_meant].port_names:
		var socket := _devices[_meant].get_node_or_null("Port_" + port) as Interactable
		if socket == null or not socket.enabled or not _can_be_meant(_meant + "/" + port):
			continue
		if socket.global_position.distance_to(origin) <= socket.reach + further and not is_behind_a_wall(socket, origin):
			there.append(socket)
	var at: PackedVector3Array = there.map(func(socket: Interactable) -> Vector3: return socket.global_position + socket.global_basis.z * (Interactable.PLUG_LONG * 0.5 if _means_plug else 0.0))
	return there[nearest_to_the_dot(at, origin, direction)] if not there.is_empty() else null


## Which of these places is nearest to the middle of the view. -1 when there are none.
static func nearest_to_the_dot(places: PackedVector3Array, origin: Vector3, direction: Vector3) -> int:
	var best: int = -1
	for i: int in places.size():
		if best == -1 or direction.angle_to(places[i] - origin) < direction.angle_to(places[best] - origin):
			best = i
	return best


func _can_be_meant(port: String) -> bool:
	return _is_plug(port) if _means_plug else _is_free(port)


## A plug sits in it that can be pulled out.
func _is_plug(port: String) -> bool:
	if port.get_slice("/", 0) == RaceDay.LINE or port == RaceDay.ROUTER + "/wan":
		return false
	return int(_game._port_info(port).get("cable_id", -1)) != -1 or not cables.plug_in(port).is_empty()


## The first bit of a cable that lies over the field, from its plug on. It is a part of the plug for whoever points at it.
func cable_out_of(port: String) -> PackedVector3Array:
	if cables == null:
		return PackedVector3Array()
	var there: Dictionary = cables.plug_in(port)
	return cables.from_plug(int(there["road"]["id"]), str(there["end"])) if not there.is_empty() else PackedVector3Array()


## What lies on the grass behind the kiosk is not seen through the cloth and the table.
func is_behind_a_wall(item: Interactable, eye: Vector3) -> bool:
	if super(item, eye):
		return true
	if out == null:
		return false
	if item.kind == "port":
		return _is_behind_the_cloth(item.global_position, eye)
	if not item.kind in ON_THE_GROUND:
		return false
	var there: Vector3 = item.global_position if item.along.is_empty() else item.point_for(eye, -_player.camera().global_basis.z)
	var ray := PhysicsRayQueryParameters3D.create(eye, there.move_toward(eye, 0.05))
	ray.exclude = [_player.get_rid()]
	for i: int in 4:
		var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return false
		var body := hit["collider"] as CollisionObject3D
		var part := body.shape_owner_get_owner(body.shape_find_owner(int(hit["shape"]))) as Node
		for thing: String in HIDES:
			var its_name: String = str(out.models[thing].name) + "_"
			if part != null and str(part.name).begins_with(its_name) and str(part.name).trim_prefix(its_name).to_int() in range(1, HIDES[thing] + 1):
				return true
		ray.from = (hit["position"] as Vector3).move_toward(ray.to, 0.02)
		ray.hit_from_inside = false
	return false


## The table and the front cloth are one piece for whoever walks into it. A hand reaches in over the table, and not through the cloth beside the opening.
func _is_behind_the_cloth(there: Vector3, eye: Vector3) -> bool:
	var into: Transform3D = out.models["kiosk"].global_transform.affine_inverse()
	return is_through_the_cloth(into * there, into * eye)


static func is_through_the_cloth(there: Vector3, eye: Vector3) -> bool:
	if (there.z < FRONT) == (eye.z < FRONT):
		return false
	var at: Vector3 = eye.lerp(there, (eye.z - FRONT) / (eye.z - there.z))
	return absf(at.x) < 1.5 and at.y < 2.0 and not OPENING.has_point(Vector2(at.x, at.y))


## A box with ports is right in front of him: then the drum is not held before it.
func is_at_a_box() -> bool:
	var eye: Transform3D = _player.camera().global_transform
	return _devices.values().any(func(view: DeviceView) -> bool:
		var to: Vector3 = view.global_position - eye.origin
		return view.is_visible_in_tree() and to.length() < AT_A_BOX and (-eye.basis.z).angle_to(to) < 0.75)


func _is_free(port: String) -> bool:
	if port.get_slice("/", 0) == RaceDay.LINE or port == RaceDay.ROUTER + "/wan" or port == _game._held_fixed_port:
		return false
	return int(_game._port_info(port).get("cable_id", -1)) == -1 and cables.plug_in(port).is_empty() and not _is_own_end(port)


## The other end of what is in the hand sits there.
func _is_own_end(port: String) -> bool:
	return port == _game._held_fixed_port or drums.trails.any(func(one: RaceTrail) -> bool: return one != null and one.port == port)


func _own_box(view: DeviceView) -> AABB:
	var box := AABB()
	for node: Node in view.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh != null and not mesh.top_level:
			var own: AABB = view.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			box = box.merge(own) if box.has_volume() else own
	return box


## Which box with such a port the dot is on, or "".
func _box_under(seen: Interactable, origin: Vector3, direction: Vector3) -> String:
	if seen != null and seen.kind == "pc" and _is_free(seen.target + "/" + ONE_PORT):
		return seen.target
	var best: String = ""
	var least: float = TOO_FAR
	if _means_plug and seen != null:
		# A cable on the ground in front of the box is what is meant, and not the box behind it.
		least = minf(least, origin.distance_to(seen.point_for(origin, direction)))
	for id: String in _devices:
		var view: DeviceView = _devices[id]
		if not view.is_visible_in_tree() or not Array(view.port_names).any(func(port: String) -> bool: return _can_be_meant(id + "/" + port)):
			continue
		if not _boxes.has(id):
			_boxes[id] = TIMES_BOX if id == RaceDay.TIMES else _own_box(view).grow(0.02)
		var to_own: Transform3D = view.global_transform.affine_inverse()
		# The plugs stick out of it, and a hand that pulls one is not as careful as one that looks for a hole.
		var hit: Variant = (_boxes[id] as AABB).grow(0.05 if _means_plug else 0.0).intersects_ray(to_own * origin, to_own.basis * direction)
		if hit != null and origin.distance_to(view.global_transform * (hit as Vector3)) < least:
			least = origin.distance_to(view.global_transform * (hit as Vector3))
			best = id
	return best


func _put_back() -> bool:
	if drums != null and drums.carried != -1:
		drums.put_down()
		return true
	if _has_big:
		_put_big_back()
		_sounds.play("cable_drop", -6.0)
		_game._steps._refresh_guide()
		return true
	return false


func _prompt(target: Interactable, free_hands: String) -> Array:
	var own: Array = _words_for(target)
	if own.is_empty():
		return []
	if own.size() > 2 or not has_hands_full() and free_hands == "":
		return [own[0], own[1], own[2] if own.size() > 2 else ""]
	return [own[0], own[1] and not has_hands_full() and free_hands == "", say("put_drum") if drums.carried != -1 else free_hands]


## [text, usable], and a second line when there is one that comes before "your hands are full".
func _words_for(target: Interactable) -> Array:
	var has_drum: bool = drums.carried != -1
	match target.kind:
		"port":
			return _port_words(target.target)
		RaceDrums.DRUM:
			if has_drum:
				return [say("drum_swap"), true, say("drum_left", {"metres": RaceErrand.metres(floori(drums.left(int(target.target))))})]
			return [say("drum"), true] if has_hands_full() or _game._held != null else [say("drum"), true, say("drum_left", {"metres": RaceErrand.metres(floori(drums.left(int(target.target))))})]
		"person":
			# One can talk with something in one's hands.
			return [_game._places.outing.talk_prompt(target.target, _names.get(target.target, "")), true, ""] if (has_drum or _has_big) and not _joins else []
		RaceCables.ROAD:
			return _road_words(int(target.target))
		RaceCables.CRUSHED:
			return [say("crushed"), true] if has_hands_full() or _game._held != null else [say("crushed"), true, say("crushed_how")]
		RaceCables.LOOSE:
			var id: int = int(target.target.get_slice("/", 0))
			return [say("loose"), true] if has_hands_full() or _game._held != null else [say("loose"), true, say("of_cable", _names_of(cables.road(id)))]
		"race_big":
			return [say("big"), true]
		"race_big_goes":
			return [say("big_place"), true, ""] if _has_big else []
		"door":
			return [say("door_shut" if bool(room.call("is_door_open", HUT_DOOR)) else "door_open"), true, ""]
		"leave":
			return [say("car_evening"), true] if stage() == RaceDay.EVENING and _is_dusk else [say("car"), false, ""]
		"look":
			if PIPE_END.has(target.target) and has_drum:
				return [say("pipe_put"), true, ""] if drums.trails[drums.carried] != null else [say("pipe_put"), false, say("pipe_first")]
			return [str((RaceDay.words()["play"]["looks"] as Dictionary)[target.target][0]), true]
	return []


func _port_words(port: String) -> Array:
	var label: String = port_label(port)
	var there: Dictionary = cables.plug_in(port)
	var is_used: bool = int(_game._port_info(port).get("cable_id", -1)) != -1 or not there.is_empty()
	if port.get_slice("/", 0) == RaceDay.LINE or port == RaceDay.ROUTER + "/wan":
		return [label, false, say("line_port")]
	if stage() == RaceDay.EVENING:
		return [label, false, say("port_evening")]
	if drums.carried != -1:
		var trail: RaceTrail = drums.trails[drums.carried]
		if trail != null and trail.port == port:
			return [say("plug_drum_out", {"port": label}), true, ""]
		if is_used:
			return [label, false, say("in_use")]
		return [say("plug_drum" if trail == null else "plug_drum_last", {"port": label}), true, ""]
	if _has_big:
		return [label, false, say("big_how")]
	if not _held_road.is_empty():
		return [label, false, say("in_use")] if is_used else [say("plug_drum_last", {"port": label}), true, ""]
	if not there.is_empty() and _game._held == null:
		return ["Pull the plug: " + label, true, _goes_to(port)]
	if is_used and _has_empty_hands() and _goes_to(port) != "":
		return ["Pull the plug: " + label, true, _goes_to(port)]
	return []


func _road_words(id: int) -> Array:
	var road: Dictionary = cables.road(id)
	var names: Dictionary = _names_of(road)
	if _can_roll(road):
		return [say("roll_up", names), true, ""]
	return [say("road", names), false, say("roll_at_end") if stage() == RaceDay.EVENING else say("not_yours") if str(road["by"]) != RaceRoads.YOU else say("past." + str(road["past"]))]


## In the evening everything is rolled up. Before that only what lies there with a plug out, so that nobody rolls up what they need.
func _can_roll(road: Dictionary) -> bool:
	if road.is_empty() or not drums.rolling.is_empty() or _game._held != null or _has_big:
		return false
	if stage() == RaceDay.EVENING:
		if not _is_dusk:
			return false
	elif str(road["by"]) != RaceRoads.YOU or str(road["a"]) != "" and str(road["b"]) != "":
		return false
	return drums.end_by(int(road["id"]), _player.global_position) != null


func _use(target: Interactable) -> bool:
	match target.kind:
		"port":
			if drums.carried != -1 and bool(_port_words(target.target)[1]):
				drums.plug_in(target.target)
			else:
				_hud.nudge_prompt()
		RaceCables.ROAD:
			if _can_roll(cables.road(int(target.target))):
				drums.roll_up(int(target.target))
			else:
				_hud.nudge_prompt()
		"door":
			var opens: bool = not bool(room.call("is_door_open", HUT_DOOR))
			room.call("set_door", HUT_DOOR, opens)      # TrackMix hears it
		"race_big_goes":
			if _has_big:
				_place_big()
		"person" when not _joins:
			talk_to(target.target)
		RaceDrums.DRUM when drums.carried != -1:
			# The one in the hand is put down here, with its cable if that is out.
			drums.put_down()
			drums.take(int(target.target))
		"look" when PIPE_END.has(target.target) and drums.carried != -1:
			if not drums.through_pipe(PIPE_END[target.target]):
				_hud.nudge_prompt()
		_:
			if has_hands_full():
				_hud.nudge_prompt()
				return true
			return _use_with_free_hands(target)
	return true


func _use_with_free_hands(target: Interactable) -> bool:
	match target.kind:
		RaceDrums.DRUM:
			drums.take(int(target.target))
		RaceCables.CRUSHED:
			_join(int(target.target), target.global_position)
		RaceCables.LOOSE:
			_sounds.play("cable_take", -6.0)
			_take_plug(int(target.target.get_slice("/", 0)), target.target.get_slice("/", 1))
		"race_big":
			_has_big = true
			_big_goes.enabled = true
			_player.carrying = true
			_sounds.play("cable_take", -5.0)
			_game._steps._refresh_guide()
		"look":
			_hud.say(str((RaceDay.words()["play"]["looks"] as Dictionary)[target.target][1]), 6.0)
		"leave" when stage() != RaceDay.EVENING or not _is_dusk:
			_hud.nudge_prompt()
		_:
			return false
	return true


## Down on one knee with a knife and a joint.
func _join(id: int, at: Vector3) -> void:
	_joins = true
	_player.can_walk = false
	_player.bend_over(at, 0.75)
	_sounds.play_at("cable_take", at, -4.0)
	await _game.get_tree().create_timer(JOINS_IN * 0.55).timeout
	if is_here():
		_sounds.play_at("plug_in", at, -2.0)
	await _game.get_tree().create_timer(JOINS_IN * 0.45).timeout
	_joins = false
	_player.straighten()
	_player.can_walk = true
	if not is_here():
		return
	var reply: Dictionary = _host.submit(MendRoadCommand.new(id))
	_hud.say(say("mended") if bool(reply["ok"]) else str(reply["text"]), 6.0)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# What the card says

func card_line() -> String:
	if drums == null:
		return ""
	if not drums.rolling.is_empty():
		return say("card_rolling", {"metres": RaceErrand.metres(maxi(1, ceili(float(drums.rolling["long"]) - float(drums.rolling["gone"]))))})
	if drums.carried != -1 and stage() != RaceDay.EVENING:
		if drums.trails[drums.carried] != null:
			return _laying_line()
		if LAYS.has(Guide.step(_state)):
			var leg: Array = _too_short()
			return say("card_drum") if leg.is_empty() else say("card_other_drum", {"metres": RaceErrand.metres(floori(drums.left(drums.carried))), "far": RaceErrand.metres(leg[0]), "to": leg[1]})
		# Nothing is laid now. Whoever has something else to plug in needs the hand for it.
		return say("card_hands") if PLUGS.has(Guide.step(_state)) else ""
	if stage() != RaceDay.EVENING and LAYS.has(Guide.step(_state)) and drums.trails.any(func(one: RaceTrail) -> bool: return one != null):
		return say("card_put_down")      # it stands somewhere with its cable out, or has rolled through the pipe
	return say("big_how") if _has_big else ""


## The cable that is to be laid now does not reach on the drum in the hand, and the other one has more: [how far it is, where to]. Or [].
func _too_short() -> Array:
	var leg: Array = LAYS.get(Guide.step(_state), [])
	if leg.is_empty() or drums.carried == -1:
		return []
	var far: float = RaceRoads.straight(leg[0], leg[1])
	return [ceili(far), (RaceDay.words()["spots"] as Dictionary)[leg[1]]] if better_drum(_all_left(), drums.carried, far) != -1 else []


func _all_left() -> Array:
	return range(drums.drums.size()).map(func(i: int) -> float: return drums.left(i))


func _fullest() -> int:
	return better_drum(_all_left(), -1, INF)


## The drum to take when the one in the hand does not reach so far and another one has more on it. -1 when there is no better one.
static func better_drum(left: Array, carried: int, far: float) -> int:
	if carried != -1 and float(left[carried]) >= far:
		return -1
	var best: int = carried
	for i: int in left.size():
		if best == -1 or float(left[i]) > float(left[best]):
			best = i
	return best if best != carried else -1


## What is left on the drum, and how far it is to where the cable goes: whoever looks at it knows in time that the way is too long.
func _laying_line() -> String:
	var left: int = floori(drums.left(drums.carried))
	var from: String = drums.trails[drums.carried].spot
	var leg: Array = LAYS.get(Guide.step(_state), [])
	if not leg.has(from):
		return say("card_laying", {"metres": RaceErrand.metres(left)})
	var to: String = leg[1] if from == leg[0] else leg[0]
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	return say("card_laying_to", {"metres": RaceErrand.metres(left), "far": RaceErrand.metres(ceili(ways.foot(to, 0).distance_to(here))), "to": (RaceDay.words()["spots"] as Dictionary)[to]})


## Until it is evening nobody is told to roll anything up.
func in_the_middle_of() -> Dictionary:
	if stage() == RaceDay.EVENING and not _is_dusk:
		return (RaceDay.words()["play"]["card_final"] as Dictionary).duplicate()
	return {}


func has_drawing() -> bool:
	return false


func key(_code: Key) -> bool:
	return false


# ---------------------------------------------------------------------------
# The yellow tags

func _tag(words: String, at: Vector3, kind: String, targets: Array, around: Node3D = null) -> Dictionary:
	var tag: Dictionary = {"text": say("marks." + words), "at": at, "kind": kind, "targets": targets}
	if around != null:
		tag["around"] = _game._steps._around(around)
	return tag


func _box_at(spot: String) -> String:
	return {"hut": RaceDay.ROUTER, "caravan": RaceDay.BIG if bool(its()["big_in"]) else RaceDay.VAN, "finish": RaceDay.FINISH, "kiosk": RaceDay.KIOSK}.get(spot, "")


func _tag_box(spot: String) -> Dictionary:
	var id: String = _box_at(spot)
	return _tag("end_in", _devices[id].flag_position(), "port", (_state["devices"][id]["ports"] as Dictionary).keys().map(func(port: String) -> String: return id + "/" + port), _devices[id])


func _tag_plug(road: Dictionary) -> Dictionary:
	var end: String = "a" if str(road["a"]) == "" else "b"
	var at: Vector3 = cables.loose_place(cables.on_field[int(road["id"])], end).origin
	return _tag("plug", at + Vector3(0, 0.30, 0), RaceCables.LOOSE, ["%d/%s" % [int(road["id"]), end]])


func marks_for(target: Dictionary) -> Array[Dictionary]:
	if cables == null or stage() == RaceDay.EVENING and not _is_dusk:
		return []
	if WATCHES.has(Guide.step(_state)):
		var there := Vector3(CORNER.x, floor_under(CORNER) + CORNER.y, CORNER.z)
		return [{"text": say("marks.corner"), "far": say("marks.corner"), "at": there}] as Array[Dictionary]
	if str(target["kind"]) != "thing":
		return super(target)
	var tag: Dictionary = _from_outside(_tag_for(str(target["thing"])))
	return [tag] as Array[Dictionary] if not tag.is_empty() else super(target)


## What is in the caravan or the horse box is not pointed at through its wall: from outside the tag hangs over the door, and says where it is.
func _from_outside(tag: Dictionary) -> Dictionary:
	if tag.is_empty():
		return tag
	var within: String = ways.within_what(tag["at"])
	if not WAY_IN.has(within) or ways.within_what(_player.global_position) == within:
		return tag
	return {"text": say("marks.in_" + within), "at": (out.models[within] as Node3D).global_transform * WAY_IN[within]}


func _tag_for(step: String) -> Dictionary:
	if not _held_road.is_empty():
		var road: Dictionary = cables.road(int(_held_road["road"]))
		return _tag_box(str(road["from" if str(_held_road["end"]) == "a" else "to"]))
	if LAYS.has(step):
		return _tag_lay(LAYS[step][0], LAYS[step][1])
	if PLUGS.has(step):
		var id: String = PLUGS[step][0]
		if _game._held == null:
			# Right over the port itself. The bench of the timing box has a roof, and a tag clear of all that stood a metre from what it names.
			if id == RaceDay.TIMES:
				return _tag("socket", _game._mouth(id + "/" + ONE_PORT).origin + Vector3(0, 0.05, 0), "port", [id + "/" + ONE_PORT])
			return _tag("socket", _devices[id].flag_position(), "port", [id + "/" + ONE_PORT], _devices[id])
		return _tag_box(PLUGS[step][1])
	match step:
		"race_plug_back", "race_spare", "race_stopped":
			var plug: Dictionary = GuideRace.plug_of_step(its(), step)
			return _tag_plug(cables.road(int(plug["road"]))) if not plug.is_empty() else {}
		"race_mend":
			var at: Vector3 = cables.crushed_place(cables.road(GuideRace.broken_road(its())))
			return _tag("crushed", at + Vector3(0, 0.35, 0), RaceCables.CRUSHED, [str(GuideRace.broken_road(its()))])
		"race_look":
			return _tag("laptop", _game._monitors[RaceDay.LAPTOP].top_edge(), "pc", [RaceDay.LAPTOP])
		"race_both":
			if _has_big:
				return _tag("big", _devices[RaceDay.VAN].flag_position(), "race_big_goes", ["race_big_goes"], _devices[RaceDay.VAN])
			return _tag("boot", _big.global_position + Vector3(0, 0.25, 0), "race_big", ["race_big"], _big) if _big != null else {}
		"race_roll":
			return _tag_end()
		"race_home":
			return _tag("car", out.car.global_position + Vector3(0, 1.75, 0), "leave", ["race_home"])
	return {}


## First the drum, then the port it begins in, then the one it ends in. Whoever began at the other end goes on to the first.
func _tag_lay(from: String, to: String) -> Dictionary:
	var trailing: int = -1
	for i: int in drums.trails.size():
		if drums.trails[i] != null:
			trailing = i
	if drums.carried == -1:
		return _tag_drum(trailing if trailing != -1 else _fullest())
	if drums.trails[drums.carried] == null and not _too_short().is_empty():
		return _tag_drum(_fullest())
	var trail: RaceTrail = drums.trails[drums.carried]
	return _tag_box(from if trail == null or trail.spot == to else to)


func _tag_drum(i: int) -> Dictionary:
	return _tag("drum", drums.drums[i].global_position + Vector3(0, 0.60, 0), RaceDrums.DRUM, [str(i)], drums.drums[i]) if i != -1 else {}


## The nearest end of a cable that lies there.
func _tag_end() -> Dictionary:
	if not drums.rolling.is_empty():
		return {}
	var best: Dictionary = {}
	var least: float = INF
	for road: Dictionary in cables.roads():
		for at: Vector2 in drums.ends_of(int(road["id"])):
			var away: float = at.distance_to(Vector2(_player.global_position.x, _player.global_position.z))
			if away < least:
				least = away
				best = _tag("roll", cables.seen_at(int(road["id"]), at) + Vector3(0, 0.35, 0), RaceCables.ROAD, [str(int(road["id"]))])
	return best
