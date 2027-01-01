class_name ClockWallMix
extends Node3D
## What the packing room at Barometerboden sounds like: thirty clocks, a bell on the door, a bell on the lid of the printer, and an old fan.
##
## One stands in it for half an hour, so it is made to be forgotten. Only the six clocks nearest to the ear are heard one by one, low, each
## of them in time with its own pendulum. All the others are one soft bed. Whoever goes along the wall hears them change.
##
##   var mix := ClockWallMix.new()
##   room.add_child(mix)
##   mix.setup(room, sounds)
##   mix.follow(sixten)       # and what he does with his hands
##   mix.hush(3.0)            # somebody speaks for so long: the clocks draw back a little
##
## It decides nothing. How often something happens comes from the room.

const VOICES := 6
## [dB, metres where it is that loud, metres where it is gone] for each kind. A ship's clock ticks five times a second, so it has to be lower.
const TICKS: Dictionary[String, Array] = {
	"station": [-25.0, 0.9, 5.0], "regulator": [-20.0, 1.1, 6.0], "cuckoo": [-22.0, 1.0, 5.0], "enamel": [-25.0, 0.8, 3.8], "ship": [-27.0, 0.8, 3.6],
	"electric": [-44.0, 0.6, 2.0], "weights": [-23.0, 0.9, 5.0], "mantel": [-25.0, 0.8, 4.2], "drop": [-23.0, 0.9, 5.0], "tall": [-17.0, 1.5, 0.0],
}
## The second take of a kind, for every other clock of it.
const SECOND: Array[String] = ["drop", "enamel", "mantel", "ship"]
const STRIKES: Dictionary[String, float] = {"regulator": -2.0, "cuckoo": -5.0, "weights": -3.0, "drop": -3.0, "mantel": -3.0, "tall": 0.0}
const FAR_DB := -19.0
const FAN_DB := -27.0
const HANDS_DB := -13.0
const STREET_DB := -37.0
const HUSHED := 7.0                ## dB lower while somebody speaks
const CHOOSE := 0.6                ## seconds between two looks at which are the nearest
const STAYS := 0.35                ## metres nearer than the one it takes the place of
const COME := 0.45                 ## seconds for one to come or go
const SILENT := -60.0
const DRIFT := 0.040               ## seconds a tick may be from its pendulum before it is put right

var _room: BarometerbodenRoom
var _bank: SoundBank
var _streams: Dictionary[String, AudioStreamWAV] = {}
var _heard: Dictionary[String, AudioStreamPlayer3D] = {}
var _far: AudioStreamPlayer
var _fan: AudioStreamPlayer3D
var _street: AudioStreamPlayer3D
var _next: float = 0.0
var _hush: float = 0.0
var _down: float = 0.0             # dB, how far down everything is right now
var _here: bool = true
var _levels: Dictionary[AudioStreamPlayer3D, float] = {}


func setup(room: BarometerbodenRoom, bank: SoundBank) -> void:
	if _room != null:
		return
	_room = room
	_bank = bank
	_far = AudioStreamPlayer.new()
	_far.stream = RoomMix.looped("clocks_far")
	_far.volume_db = FAR_DB
	add_child(_far)
	_far.play(randf() * 20.0)
	_fan = _loop("pc_hum", (_room.get_node("Computer/Tower") as Node3D).global_position + Vector3(0.22, 0.38, 0), 0.8, 0.0)
	_street = _loop("outside_low", Vector3(-2.7, 1.6, -0.5), 2.5, 0.0)
	_street.volume_db = STREET_DB
	_show_fan()
	room.computer_changed.connect(_show_fan)
	room.stroke_fell.connect(_on_stroke)
	room.bell_rang.connect(_on_bell)
	room.sheet_begins.connect(func(_n: int) -> void: _play("printer_sheet", _at("Table/Printer", Vector3(0, 0.15, 0)), -8.0))
	room.leaf_moved.connect(func(_up: bool) -> void: _play("table_leaf", _at("Table/Leaf", Vector3.ZERO), -7.0))
	room.door_moved.connect(func(_which: String, open: bool) -> void: _play("clinic_door_" + ("open" if open else "shut"), Vector3(0.65, 1.0, 2.3), -6.0))


## What his hands do is heard where they are: paper, string, wood wool and the stamp.
func follow(sixten: SixtenView) -> void:
	sixten.hand_worked.connect(func(sound: String) -> void: _play(sound, sixten.to_global(Vector3(0, 1.0, 0.35)), HANDS_DB))


## Somebody speaks for so long.
func hush(seconds_: float) -> void:
	_hush = maxf(_hush, seconds_)


## Somebody is here to hear it, or not.
func set_here(on: bool) -> void:
	_here = on
	if on:
		_far.play(randf() * 20.0)
		_street.play()
		_show_fan()
	else:
		for id: String in _heard.keys():
			_let_go(id, 0.1)
		_far.stop()
		_fan.stop()
		_street.stop()


## The clocks that are heard one by one right now, for the test.
func heard() -> Array[String]:
	return _heard.keys()


func _loop(sound: String, at: Vector3, near: float, gone: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = RoomMix.looped(sound)
	player.unit_size = near
	player.max_distance = gone
	add_child(player)
	player.global_position = _room.to_global(at) if sound == "outside_low" else at
	player.play(randf() * player.stream.get_length())
	return player


func _at(path: String, over: Vector3) -> Vector3:
	return (_room.get_node(path) as Node3D).global_position + over


func _play(sound: String, at: Vector3, volume_db: float, pitch: float = 1.0) -> void:
	if _here and _room.is_visible_in_tree():
		_bank.play_at(sound, at, volume_db, pitch)


func _show_fan() -> void:
	_fan.volume_db = FAN_DB
	if _room.is_computer_heard() and _here:
		if not _fan.playing:
			_fan.play(randf() * 30.0)
	else:
		_fan.stop()


func _on_stroke(clock: Dictionary) -> void:
	if not _here or not _room.is_visible_in_tree():
		return
	var kind: String = clock["kind"]
	# A bell has its own note each time, so it is not played through the bank, which would bend it.
	var player := AudioStreamPlayer3D.new()
	player.stream = _bank.take("strike_" + kind)
	player.pitch_scale = clock["pitch"]
	player.volume_db = STRIKES[kind] - _down * 0.4 + randf_range(-1.2, 0.0)
	player.unit_size = 1.8
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = (clock["node"] as Node3D).global_position + Vector3(0, 1.8 if kind == "tall" else 0.0, 0)
	player.play()
	if kind == "cuckoo":
		_play("cuckoo_call", player.global_position, -3.0, clock["pitch"])


func _on_bell(which: String, hard: float) -> void:
	if which == "yard":
		_play("shop_bell", Vector3(0.62, 2.1, 2.15), -5.0)
	else:
		_play("printer_bell", _at("Table/Printer", Vector3(0.1, 0.14, -0.09)), -4.0 + linear_to_db(clampf(hard, 0.2, 1.0)))


func _process(delta: float) -> void:
	if _room == null or not _here or not _room.is_visible_in_tree():
		return
	_hush = maxf(_hush - delta, 0.0)
	_down = move_toward(_down, HUSHED if _hush > 0.0 else 0.0, delta * (22.0 if _hush > 0.0 else 5.0))
	_far.volume_db = FAR_DB - _down
	for player: AudioStreamPlayer3D in _levels:
		player.volume_db = _levels[player] - _down
	_next -= delta
	if _next <= 0.0:
		_next = CHOOSE
		_choose()


func _choose() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear: Vector3 = camera.global_position
	var far: Array[Array] = []
	for clock: Dictionary in _room.clocks():
		var node := clock["node"] as Node3D
		if not node.is_visible_in_tree():
			continue
		var id: String = clock["id"]
		far.append([node.global_position.distance_to(ear) - (STAYS if _heard.has(id) else 0.0), clock])
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wanted: Array[String] = []
	for entry: Array in far.slice(0, VOICES):
		wanted.append((entry[1] as Dictionary)["id"])
		_hear(entry[1] as Dictionary)
	for id: String in _heard.keys():
		if not wanted.has(id):
			_let_go(id, COME)


## Where in its file a clock is now. The room swings the pendulum through the middle at whole numbers of now / beat + phase, and the files have
## their first tick half a beat in.
func _where(clock: Dictionary, long: float) -> float:
	var beat: float = clock["beat"]
	if beat <= 0.0:
		return randf() * long
	return fposmod((Time.get_ticks_msec() / 1000.0 / beat + float(clock["phase"]) + 0.5) * beat, long)


func _hear(clock: Dictionary) -> void:
	var id: String = clock["id"]
	var kind: String = clock["kind"]
	if _heard.has(id):
		var playing: AudioStreamPlayer3D = _heard[id]
		var long: float = playing.stream.get_length()
		if float(clock["beat"]) > 0.0:
			var off: float = fposmod(_where(clock, long) - playing.get_playback_position() - AudioServer.get_time_since_last_mix(), float(clock["beat"]))
			if minf(off, float(clock["beat"]) - off) > DRIFT:
				playing.seek(_where(clock, long))
		return
	var file: String = "clock_" + kind + ("_b" if SECOND.has(kind) and int(id.right(2)) % 2 == 1 else "")
	if not _streams.has(file):
		_streams[file] = RoomMix.looped(file)
	var player := AudioStreamPlayer3D.new()
	player.stream = _streams[file]
	player.unit_size = TICKS[kind][1]
	player.max_distance = TICKS[kind][2]
	add_child(player)
	player.global_position = (clock["node"] as Node3D).global_position + Vector3(0, 1.5 if kind == "tall" else 0.0, 0)
	_heard[id] = player
	_levels[player] = SILENT
	player.volume_db = SILENT
	player.play(_where(clock, player.stream.get_length()))
	_fade(player, TICKS[kind][0] as float, COME)


func _let_go(id: String, seconds_: float) -> void:
	var player: AudioStreamPlayer3D = _heard[id]
	_heard.erase(id)
	_fade(player, SILENT, seconds_).tween_callback(func() -> void:
		_levels.erase(player)
		player.queue_free())


func _fade(player: AudioStreamPlayer3D, to_db: float, seconds_: float) -> Tween:
	var from: float = db_to_linear(_levels[player])
	var fade: Tween = player.create_tween()
	fade.tween_method(func(level: float) -> void: _levels[player] = linear_to_db(maxf(level, 0.0005)), from, db_to_linear(to_db), seconds_)
	return fade
