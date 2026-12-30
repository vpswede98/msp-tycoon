class_name NightScene
extends Node
## The night the power goes out, as it looks and sounds in the garage. It shows what the
## state says and decides nothing: the rules are in sim/night.gd. GarageGame owns one, tells
## it about every new state and asks it for the words of what can be clicked.

const WORDS_FILE := "res://data/night_words.json"
## Who has a light, a fan or a screen. The rest of what SeasonLight knows is not on the strip.
const ON_THE_HOUSE: PackedStringArray = ["street", "tube"]
## Coming in: when the car out on the street has stopped and he has got out, how far down the drive
## the trailer begins, and how long he rolls it.
const OUT_OF_THE_CAR := 5.9
const FROM_THE_STREET := 4.6
const ROLL_IN := 4.4
const WALK_SPEED := 1.45
const HANDS_ON := -2.42        ## where he stands to push the trailer, along it
## Down from the trailer. The sound has the strap, the tailgate, two planks and the wheels in one
## go. The planks take longer to lay out than there, so it is played in parts: [when, from].
const ROLL_PARTS: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(2.02, 1.40), Vector2(3.00, 1.82)]
const GATE_AT := 0.40
const WHEELS_AT := 3.48
const DOWN_SECONDS := 1.56
const RUN_OUT := 0.95          ## how far past the planks it rolls before the picture goes black
const NAME_SECONDS := 1.0      ## between two customers on the server's little screen
## Micke at home, when it has worked and does not any more: how long he gives it before he rings, how
## long after a call that nobody took he tries again, and how long he lets it ring.
const RINGS_AFTER := 10.0
const RINGS_AGAIN_AFTER := 25.0
const RINGS_FOR := 26.0       ## as long as anybody else lets it ring
const WAITS_FOR_THE_HAND := 8.0  ## it does not go quiet just when somebody is there to take it
const BY_THE_PHONE := 2.2

## How long the generator fights the whole street: the first time as long as the arc holds, after that it gives
## up at once. And how long after the flash Jocke says something: by then the man who fell is on his feet.
const SURGE_LABOUR := StreetSurge.HOLDS
const SURGE_LABOUR_AGAIN := 0.55
const QUIET_AFTER := 6.1
## Whoever is out on the drive looks up when it strikes, whatever he was looking at. After he has seen who gets
## up from the hedge he has his eyes back. From inside the pole cannot be seen.
const SEEN_FROM := 3.3          ## along the drive
const LOOKS_UP := 0.42          ## seconds
const LOOKED_ENOUGH := 5.2
const LOOKS_BACK := 0.8

signal gave_up        ## it was overloaded, and it is still now
signal struck                ## the arc is there. Nobody talks about anything else now
signal surged(again: bool)  ## it fed the street, and it is still and quiet now
signal server_starts  ## the server got its power back
signal micke_rings    ## he has waited long enough. Comes again until the state says that it rings
signal rang_out       ## nobody took it. Comes again in the same way

var words: Dictionary = {}

var _once: AudioStreamPlayer3D
var _room: Node3D
var _season: Node
var _ambience: RoomAmbience
var _sounds: SoundBank
var _player: Player
var _on: bool = false
var _pressed: bool = false
var _live: PackedStringArray = PackedStringArray()
var _seated_jocke: Node3D
var _jocke: Node3D
var _trailer: Node3D
var _generator: Node3D
var _torch: Node3D
var _figure: Node3D
var _door: Node3D
var _switch: Node3D
var _phone: Node3D
var _starting: bool = false
var _home: Transform3D   ## where the generator stands on the drive
var _jocke_home: Transform3D
var _trailer_home: Transform3D
var _still_as_loaded: bool = false  ## a saved night is being put back: nothing starts, it runs
var _arriving: bool = false
var _rolling: bool = false
var _way: Tween
var _strip_plugs: StripPlugs
var _surge: StreetSurge
var _surging: bool = false
var _names: PackedStringArray = PackedStringArray()  ## who gets in again, in the order they came as customers
var _named: int = 0
var _name_clock: float = 0.0
var _server_on_at: float = 0.0
var _due: bool = false       ## what the state says about Micke
var _ringing: bool = false
var _talking: bool = false   ## the owner is on the phone with him
var _rang_before: bool = false
var _call_clock: float = 0.0
var _ring: AudioStreamPlayer3D


func setup(room: Node3D, season: Node, ambience: RoomAmbience, sounds: SoundBank, player: Player) -> void:
	_room = room
	_season = season
	_ambience = ambience
	_sounds = sounds
	_player = player
	words = JSON.parse_string(FileAccess.get_file_as_string(WORDS_FILE)) as Dictionary
	_seated_jocke = room.get_node("Firm/Jocke") as Node3D
	_jocke = room.get_node("JockeOutside") as Node3D
	_trailer = room.get_node("Trailer") as Node3D
	_generator = room.get_node("Generator") as Node3D
	_torch = room.get_node("Torch") as Node3D
	_figure = room.get_node("FarFigure") as Node3D
	_door = room.get_node("Room/GarageDoor") as Node3D
	_switch = room.get_node("Room/WallSwitch") as Node3D
	_phone = room.get_node("Mobile") as Node3D
	_jocke.set("listener", player.camera())
	_jocke.visible = false
	_home = _generator.global_transform
	_season.connect("thing_powered", func(thing: String, on: bool) -> void:
		if _on and on and thing == "server" and not _still_as_loaded:
			_server_on_at = _now()
			server_starts.emit())
	_strip_plugs = StripPlugs.new(_room.get_node("Firm") as Node3D)
	_surge = StreetSurge.new()
	add_child(_surge)
	_surge.keep_off(_door)
	_jocke_home = _jocke.global_transform
	_trailer_home = _trailer.global_transform
	_generator.connect("gave_up", func() -> void: _sounds.play_at("switch_relay", _generator.global_position, 5.0))
	_phone.visible = false


func is_on() -> bool:
	return _on


## The one of the two Jockes who is here now.
func jocke() -> Node3D:
	return _jocke if _on else _seated_jocke


# ---------------------------------------------------------------------------
# Going in and out of it, behind a black picture

## The garage at twenty past two. Called behind the black card, and for a save made in the night.
func enter(night: Dictionary) -> void:
	_on = true
	_live.clear()
	_season.call("set_night", true)
	_season.call("set_power", false, PackedStringArray(), true)
	_ambience.set_night(true)
	_switch.call("put_up", false)
	_torch.call("take", _player.camera(), true)
	_figure.call("set_figure", true, true)
	_seated_jocke.visible = false
	_seated_jocke.process_mode = Node.PROCESS_MODE_DISABLED
	_phone.visible = true
	_phone.call("set_screen", str(words["phone_screen"]), true)
	_use(_room.get_node("Firm/PowerStrip"), "UseStrip", true)
	_still_as_loaded = true
	show_state(night, true)
	_still_as_loaded = false


## Morning, or a new game started in the middle of the night. Everything is as on any evening.
func leave() -> void:
	if not _on:
		return
	_on = false
	_show_call({})
	on_the_line(false)
	_stop_moving()
	_strip_plugs.show_plugs({})
	_strip_plugs.show_wall(true)
	_surge.stop()
	_player.turn_back(0.0)
	_surging = false
	_names.clear()
	_named = 0
	_solid(false, false)
	_live.clear()
	_figure.call("set_figure", false, true)
	_torch.call("put_away")
	_generator.call("put_out", false)
	_trailer.call("put_out", false)
	_jocke.visible = false
	_door.call("set_open", false)
	_season.call("set_power", true, PackedStringArray(), true)
	_season.call("set_night", false)
	_ambience.set_night(false)
	_switch.call("take_down")
	_seated_jocke.visible = true
	_seated_jocke.process_mode = Node.PROCESS_MODE_INHERIT
	_phone.call("set_screen", "", false)
	_phone.visible = false
	_generator.global_transform = _home
	_starting = false
	_use(_door, "UseDoor", false)
	_use(_trailer, "UseTrailer", false)
	_use(_phone, "UsePhone", false)
	_use(_room.get_node("Firm/PowerStrip"), "UseStrip", false)
	_use(_room.get_node("Firm/StripFeed"), "UseWallPlug", false)
	_use(_room.get_node("Firm/StripFeed"), "UseLoosePlug", false)


# ---------------------------------------------------------------------------
# What the state says

func show_state(night: Dictionary, at_once: bool = false) -> void:
	if not _on or str(night["state"]) != NightCall.ON:
		return
	_show_call(night)
	if _rolling:
		return
	# He is on his way until somebody has seen that it is the power. When the door goes up before
	# that, he is seen coming.
	var here: bool = bool(night["looked"]) or (bool(night["door"]) and (at_once or _arriving))
	if here and not _arriving and not _jocke.visible and not at_once:
		_sounds.play("trailer_arrive", -4.0)
	var rolled: bool = bool(night["rolled"])
	_jocke.visible = here
	_trailer.call("put_out", here)
	if not _arriving and _way == null:
		_trailer.global_transform = _trailer_home
		_jocke.global_transform = _jocke_home if rolled else (_room.get_node("JockeMeets") as Node3D).global_transform
	_solid(bool(night["door"]), rolled)
	if bool(_trailer.call("is_loaded")) == rolled:
		_trailer.call("set_loaded", not rolled, at_once)
	_use(_trailer, "UseTrailer", bool(night["door"]) and not rolled)
	_use(_door, "UseDoor", not bool(night["door"]))
	_use(_phone, "UsePhone", not bool(night["told"]))
	if bool(night["door"]) != bool(_door.call("is_open")):
		_door.call("set_open", bool(night["door"]), 0.0 if at_once else 2.6)
		if not at_once:
			_sounds.play_at("garage_door_up", _door.global_position + Vector3(0, 1.0, 0), 0.0)
	_generator.global_transform = _home if rolled else _trailer.call("load_place") as Transform3D
	_generator.visible = here
	if rolled:
		_generator.call("put_out", true)
	_generator.call("plug_in", int(night["outlet"]))
	_strip_plugs.show_plugs(night["plugs"] as Dictionary)
	_strip_plugs.show_wall(bool(night["wall"]), not at_once)
	# It can be pulled all night, and put back. Nobody says so before it has gone wrong.
	_use(_room.get_node("Firm/StripFeed"), "UseWallPlug", true)
	_use(_room.get_node("Firm/StripFeed"), "UseLoosePlug", not bool(night["wall"]))
	# The state knows what becomes of him while the cord is still being pulled.
	if not _starting:
		_surge.show_man(not bool(night["surged"]))
	var runs: bool = bool(night["running"])
	if runs and not _starting and not bool(_generator.call("is_running")):
		_generator.call("start", true)
	elif not runs and not _starting and bool(_generator.call("is_running")):
		if bool(night["tripped"]) and not at_once:
			# The lights hold out as long as it does.
			if not bool(_generator.call("is_overloaded")):
				_give_up()
			return
		_generator.call("stop")
	if not _starting:
		_show_power(night, at_once)


func _give_up() -> void:
	_generator.call("overload")
	_season.call("set_flicker", true)
	await Signal(_generator, "stopped")
	_season.call("set_flicker", false)
	if _on:
		_show_power({"running": false, "outlet": 0, "plugs": {}}, false)
		gave_up.emit()


# ---------------------------------------------------------------------------
# He comes, and the generator comes down

## Whether he is still on his way in with the trailer.
func is_arriving() -> bool:
	return _arriving


## The door went up before he was here. A car stops out on the street, and he rolls the trailer up
## the drive by hand. Comes back when it stands.
func arrive(night: Dictionary) -> void:
	_arriving = true
	var far: Transform3D = _trailer_home.translated(_trailer_home.basis.z * -FROM_THE_STREET)
	_sounds.play("trailer_arrive", -7.0)
	await _wait(OUT_OF_THE_CAR)
	if not _on:
		return
	_trailer.global_transform = far
	_jocke.global_transform = _trailer.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, HANDS_ON))
	_jocke.call("set_pushing", true)
	show_state(night)
	_way = create_tween()
	_way.tween_method(func(t: float) -> void:
			_trailer.global_transform = far.interpolate_with(_trailer_home, t)
			_jocke.global_transform = _trailer.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, HANDS_ON)),
			0.0, 1.0, ROLL_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _way.finished
	_arriving = false
	if not _on:
		return
	_jocke.call("set_pushing", false)
	_walk_to([Vector3(0.42, -0.02, 14.1), Vector3(0.46, -0.02, 11.2), Vector3(0.62, -0.02, 8.0)],
			(_room.get_node("JockeMeets") as Node3D).global_transform)


## Along the drive to a place, turning as he goes.
func _walk_to(by: Array[Vector3], place: Transform3D) -> void:
	_way = create_tween()
	var at: Vector3 = _jocke.global_position
	var facing: Basis = _jocke.global_basis.orthonormalized()
	for stop: Vector3 in by + [place.origin]:
		var toward := Basis.looking_at((stop - at) * Vector3(1, 0, 1), Vector3.UP, true)
		var from: Vector3 = at
		var was: Basis = facing
		_way.tween_method(func(t: float) -> void:
				_jocke.global_transform = Transform3D(was.slerp(toward, smoothstep(0.0, 0.35, t)), from.lerp(stop, t)),
				0.0, 1.0, at.distance_to(stop) / WALK_SPEED)
		at = stop
		facing = toward
	_way.tween_method(func(t: float) -> void: _jocke.global_basis = facing.slerp(place.basis, t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_way.tween_callback(func() -> void: _way = null)


func _stop_moving() -> void:
	if _way != null:
		_way.kill()
	_way = null
	_arriving = false
	_rolling = false
	_jocke.call("set_pushing", false)


## The state is about to say that it is down. It is not shown until it has rolled.
func expect_to_roll() -> void:
	_rolling = true


## The two of them take it down the planks, seen from beside them. The state has it down already.
## Comes back while it still rolls: the picture goes black over that, and place_it() ends it.
func roll_down() -> void:
	_stop_moving()
	_rolling = true
	_use(_trailer, "UseTrailer", false)
	_trailer.global_transform = _trailer_home
	var load_at: Transform3D = _trailer.call("load_place") as Transform3D
	_generator.global_transform = load_at
	var top: Vector3 = _trailer.call("ramp_top") as Vector3
	var foot: Vector3 = _trailer.call("ramp_foot") as Vector3
	var way: Vector3 = ((foot - top) * Vector3(1, 0, 1)).normalized()
	var facing := Basis.looking_at(way, Vector3.UP, true)
	# Where the axle is, seen from him, and how far along the way it begins and ends.
	var axle: Vector3 = _jocke.GEN_WHEEL
	var ahead: float = ((_jocke.call("push_place") as Transform3D) * axle).z
	var start: Vector3 = load_at * axle
	var goes_to: float = (foot - start).dot(way) + RUN_OUT
	var ground := func(along: float) -> float:
			var edge: float = (top - start).dot(way)
			var end: float = (foot - start).dot(way)
			return lerpf(load_at.origin.y, foot.y, clampf((along - edge) / (end - edge), 0.0, 1.0))
	var stand := func(along: float) -> void:
			var axle_at: Vector3 = start + way * along
			axle_at.y = float(ground.call(along)) + axle.y
			var his: Vector3 = axle_at - way * ahead
			his.y = minf(float(ground.call(along - ahead)), float(ground.call(along)) + 0.20)
			_jocke.global_transform = Transform3D(facing, his)
			# It leans so much that its handles are where his hands are.
			var hands: float = his.y + ((_jocke.call("push_place") as Transform3D) * _jocke.GEN_GRIP).y - axle_at.y
			var arm: Vector3 = _jocke.GEN_GRIP - axle
			var lean: float = asin(clampf(hands / Vector2(arm.x, arm.y).length(), -1.0, 1.0)) - atan2(arm.y, -arm.x)
			var turn: Basis = facing * Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3(0, 0, 1), -lean)
			_generator.global_transform = Transform3D(turn, axle_at - turn * axle)
	_jocke.call("set_pushing", true)
	stand.call(0.0)
	var level: Transform3D = _generator.global_transform
	_generator.global_transform = load_at
	for part: Vector2 in ROLL_PARTS:
		_play_from("generator_roll_1", part.y, part.x)
	_way = create_tween()
	_way.tween_interval(GATE_AT)
	_way.tween_callback(func() -> void: _trailer.call("set_loaded", false))
	_way.tween_interval(WHEELS_AT - GATE_AT - 0.5)
	_way.tween_method(func(t: float) -> void: _generator.global_transform = load_at.interpolate_with(level, t), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_way.tween_interval(0.05)
	var planks: float = goes_to - RUN_OUT
	_way.tween_method(stand, 0.0, planks, DOWN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_way.tween_method(stand, planks, goes_to, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _wait(WHEELS_AT + DOWN_SECONDS + 0.35)


## Behind the black: turned with its exhaust down the drive, and everybody where they end up.
func place_it(night: Dictionary) -> void:
	_stop_moving()
	show_state(night, true)


## One sound from a point in it, after a while. The next part of the same sound ends it.
func _play_from(file: String, from: float, after: float) -> void:
	await _wait(after)
	if not _rolling:
		return
	if _once == null:
		_once = AudioStreamPlayer3D.new()
		_once.unit_size = 4.0
		_once.volume_db = 1.0
		add_child(_once)
	_once.stream = load("res://assets/sounds/%s.wav" % file) as AudioStream
	_once.global_position = _trailer.call("ramp_top") as Vector3
	_once.play(from)


## What is in the way on the drive. `free` lets the owner out through the door.
func _solid(door_up: bool, rolled: bool) -> void:
	var drive: Node = _room.get_node("DriveSolid")
	for shape: Node in drive.get_children():
		(shape as CollisionShape3D).set_deferred("disabled", not door_up or (shape.name == &"Generator" and not rolled))
	(_room.get_node("Solid/Doorway") as CollisionShape3D).set_deferred("disabled", door_up and not _arriving and _jocke.visible)


## Why somebody who walks into something that cannot be seen is stopped there: "" when nothing does.
func what_stops(at: Vector3, wish: Vector3) -> String:
	if not _on or wish.z < 0.3 or not bool(_door.call("is_open")):
		return ""
	if at.z > 2.55 and at.z < 3.1 and not (_room.get_node("Solid/Doorway") as CollisionShape3D).disabled:
		return str(words["stops"]["arriving"])
	if at.z > 11.5:
		return str(words["stops"]["street"])
	return ""


# ---------------------------------------------------------------------------
# Who gets in again, one after the other, on the server's little screen

## The names of the customers who get in now, or none.
func show_who_is_in(names: PackedStringArray, at_once: bool) -> void:
	if names == _names:
		return
	_names = names
	_named = names.size() if at_once else 0
	_name_clock = 0.0


## What the server's little screen says about them: "" when it has nothing to say.
func server_words() -> String:
	if not _on or _named == 0:
		return ""
	var lines := PackedStringArray([str(words["back_in"])])
	for i: int in range(0, _named, 2):
		lines.append("  ".join(_names.slice(i, mini(i + 2, _named))))
	return "\n".join(lines)


func _process(delta: float) -> void:
	_wait_for_micke(delta)
	if not _on or _named >= _names.size() or not _live.has("server"):
		return
	# It has to start first. Then they come as somebody is there to see it.
	if _now() < _server_on_at + ServerBoot.SECONDS + 0.6 or _player.global_position.z > 1.6:
		return
	_name_clock += delta
	if _name_clock < NAME_SECONDS:
		return
	_name_clock = 0.0
	_named += 1
	var server: Node3D = _room.get_node("Firm/Server") as Node3D
	server.call("set_screen_text", server_words())
	_sounds.play_at("key", server.global_position, -4.0)


# ---------------------------------------------------------------------------
# Micke rings

## What the state says about him. A phone that rang when the game was saved rings from the start.
func _show_call(night: Dictionary) -> void:
	var due: bool = bool(night.get("call_due", false))
	var rings: bool = bool(night.get("ringing", false))
	if due != _due or rings != _ringing:
		_call_clock = 0.0
	_due = due
	_rang_before = int(night.get("rings", 0)) > 0
	if rings == _ringing:
		return
	_ringing = rings
	_figure.call("set_on_phone", _ringing or _talking)
	_phone.call("set_screen", str(words["call_screen"] if rings else words["phone_screen"]), true)
	_phone.call("ring", rings)
	if _ring == null:
		_ring = AudioStreamPlayer3D.new()
		var tune: AudioStreamWAV = (load("res://assets/sounds/phone_ring.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_end = int(tune.get_length() * float(tune.mix_rate)) - 1
		_ring.stream = tune
		_ring.unit_size = 7.0  # it has to be heard by the generator, out on the drive
		_ring.max_db = 0.0
		_ring.volume_db = -3.0
		add_child(_ring)
	if rings:
		_ring.global_position = _phone.global_position
		_ring.play()
	else:
		_ring.stop()


## The call has begun, whoever phoned, or it is over.
func on_the_line(yes: bool) -> void:
	_talking = yes
	_figure.call("set_on_phone", _ringing or _talking)


func _wait_for_micke(delta: float) -> void:
	if not _on or not (_due or _ringing):
		return
	_call_clock += delta
	if _ringing:
		var there: bool = _player.global_position.distance_to(_phone.global_position) < BY_THE_PHONE
		if _call_clock > RINGS_FOR + (WAITS_FOR_THE_HAND if there else 0.0):
			rang_out.emit()
	elif _call_clock > (RINGS_AGAIN_AFTER if _rang_before else RINGS_AFTER):
		micke_rings.emit()


## What he says when he is told that it works, for the `tells`th time that night.
func told_lines(tells: int) -> Array:
	return words["tell" if tells <= 1 else "tell_again" if tells == 2 else "tell_more"] as Array


## What he says when he rang and somebody took it. `call` is from NightCall.answer(), and `missing`
## what the thing without its plug is called. He is told what it was, and says it back.
func call_lines(call: Dictionary, missing: String) -> Array:
	var again: Dictionary = words["again"]
	var last: bool = bool(call["last"])
	var first: bool = bool(call["first"])
	var out: Array = [again["missed"]] if bool(call["missed"]) else []
	out.append(again[("open" if bool(call["told_before"]) else "open_untold") if first else "open_last" if last else "open_second"])
	if first:
		out.append(again["ask"])
	out.append(str(again["why" if first else "why_short"][call["why"]]).format({"missing": missing}))
	if bool(call["works"]):
		out.append(again["works_last" if last else "works"])
	else:
		out.append(again["wait_last" if last else "wait" if first else "wait_second"])
	return out


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


## One thing after the other gets its light back, or everything loses it at once.
func _show_power(night: Dictionary, at_once: bool) -> void:
	var live: PackedStringArray = PackedStringArray()
	if bool(night["running"]) and int(night["outlet"]) > 0:
		live.append("strip")
		for thing: String in night["plugs"] as Dictionary:
			if bool(night["plugs"][thing]):
				live.append(thing)
	var lost: PackedStringArray = PackedStringArray()
	for thing: String in _live:
		if not live.has(thing):
			lost.append(thing)
	var won: PackedStringArray = PackedStringArray()
	for thing: String in live:
		if not _live.has(thing):
			won.append(thing)
	_live = live
	if not lost.is_empty():
		_season.call("set_power", false, lost, true)
		_sounds.play_at("switch_relay", _room.get_node("Firm/PowerStrip").global_position, 0.0)
	if lost.has("server"):
		_named = 0
	if not won.is_empty():
		_season.call("set_power", true, won, at_once)


## `expect_the_engine` comes first. The cord is pulled three times before it catches. The state already says how it went, and
## what is on the strip waits for the engine. With `tripped` it runs for a breath and stops.
## It is put down while the owner sits at the screen: its light in the glass hides the text.
func hold_torch(yes: bool) -> void:
	if not _on:
		return
	if yes:
		_torch.call("take", _player.camera(), true)
	else:
		_torch.call("put_away")


func expect_the_engine(yes: bool = true) -> void:
	_starting = yes


func pull_the_cord(night: Dictionary, reply: Dictionary) -> void:
	var tripped: bool = bool(reply["tripped"])
	_starting = true
	_generator.call("start")
	await Signal(_generator, "running")
	if tripped:
		# It has its speed, and then it is asked for more than it has.
		await _wait(0.9)
		_generator.call("overload")
		await Signal(_generator, "stopped")
		_starting = false
		gave_up.emit()
		return
	await _wait(0.5)
	if bool(reply["surge"]):
		await feed_the_street(bool(reply["surge_again"]))
		return
	_starting = false
	if _on:
		_show_power(night, false)


## The strip has power for a moment, and so has everything behind the plug in the wall. The first time the
## arc strikes on the pole by the street, and somebody is up there. The generator stops from it. Comes
## back when it is quiet. expect_the_engine() comes before the command, here too.
func feed_the_street(again: bool) -> void:
	_surging = true
	_starting = true
	_show_power({"running": true, "outlet": 1, "plugs": {}}, true)
	if not again:
		_surge.strike()
		struck.emit()
		if _player.camera().global_position.z > SEEN_FROM:
			_player.turn_head(_surge.worth_a_look, LOOKS_UP)
	var labour: float = SURGE_LABOUR_AGAIN if again else SURGE_LABOUR
	_generator.call("overload", labour)
	await Signal(_generator, "stopped")
	if not _surging:
		return  # the night was left in the middle of it
	_show_power({"running": false, "outlet": 0, "plugs": {}}, true)
	if not again:
		await _wait(LOOKED_ENOUGH - labour)
		_player.turn_back(LOOKS_BACK)
	await _wait(0.5 if again else QUIET_AFTER - LOOKED_ENOUGH)
	if not _surging:
		return
	_surging = false
	_starting = false
	surged.emit(again)


## The rocker goes over, and nothing else happens.
func press_the_switch() -> void:
	_pressed = not _pressed
	_switch.call("show_on", _pressed)
	_sounds.play_at("wall_switch", _switch.global_position, 0.0)


func dark_text(device: String) -> String:
	return DeviceNames.fill(str(words["dark"]), {"device": device})


## What has a plug in this garage, along the strip, the way its sheet wants it.
static func plugs(night: Dictionary) -> Array:
	var facts := NightCall.new()
	var out: Array = []
	for thing: String in facts.things():
		if (night["plugs"] as Dictionary).has(thing):
			out.append({"id": thing, "label": facts.label(thing), "watts": facts.watts_of(thing), "in": bool(night["plugs"][thing]), "sockets": facts.sockets(thing)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["sockets"][0]) < int(b["sockets"][0]))
	return out


func is_starting() -> bool:
	return _starting


# ---------------------------------------------------------------------------
# What can be clicked

## Whether this kind of spot belongs to the night.
static func owns(kind: String) -> bool:
	return kind in ["gate", "trailer", "generator", "strip", "wall_plug", "phone", "light"]


## [text, usable, second line]
func prompt_for(target: Interactable, night: Dictionary, free_hands: String) -> Array:
	var key: String = target.kind
	if key == "generator":
		key = target.target
		if key == "start" and bool(night["running"]):
			key = "stop"
		elif key == "outlet" and int(night["outlet"]) > 0:
			key = "outlet_used"
	elif key == "phone" and bool(night.get("ringing", false)):
		key = "phone_rings"
	elif key == "gate":
		key = "gate_open" if bool(night["door"]) else "gate_shut"
	elif key == "wall_plug":
		key = "wall_in" if bool(night["wall"]) else "wall_out"
	if _surging:
		return ["", false, ""]
	if _starting:
		return [str(words["pulling"]), false, str(words["wait"])]
	return [str(words["prompts"][key]), free_hands == "", free_hands]


## Where the yellow tag of a step goes, and what it says: {} when there is no such thing.
func mark_for(thing: String) -> Dictionary:
	var spot: Node3D = {
		"light_switch": _switch, "garage_door": _door.get_node("UseDoor"), "trailer": _trailer.get_node("UseTrailer"),
		"generator_outlet": _generator.get_node("UseOutlet"), "generator_start": _generator.get_node("StartGenerator"),
		"power_strip": _room.get_node("Firm/PowerStrip/UseStrip"), "phone": _phone.get_node("UsePhone"),
		"wall_plug": _room.get_node("Firm/StripFeed/UseWallPlug"),
	}.get(thing) as Node3D
	if spot == null:
		return {}
	return {"text": str(words["marks"]["phone_rings" if thing == "phone" and _ringing else thing]), "at": spot.global_position + Vector3(0, 0.12, 0)}


func _use(holder: Node, spot: String, on: bool) -> void:
	holder.get_node(spot).set("enabled", on)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
