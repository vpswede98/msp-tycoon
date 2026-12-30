class_name RoomAmbience
extends Node3D
## What the garage sounds like when nobody does anything. There is no sound of "a room": each
## sound comes from a thing that stands somewhere. The ballast in the lamp hums while it is lit.
## The radiator ticks as it warms and then says nothing for a long while. A car goes by on what
## lies on the street that week. The eaves drip in the thaw, and in spring a blackbird sings.
##
## The server's fans are in server_view.gd, since they follow its own power. How loud and how
## often everything is stands in room_mix.gd.

signal happened(source: String, stream: AudioStream)  ## one sound began

## How light it is outside decides these two. What lies on the street, and whether it thaws, is asked for in season_light.gd.
const BIRD_FROM := 0.50
const HEATING_TO := 0.80  ## from here the radiator is seldom needed

## Seconds between two events, or between two rows of them: from, to.
const PAUSE: Dictionary[String, Vector2] = {
	"radiator": Vector2(55, 170), "car": Vector2(50, 190), "wind": Vector2(22, 95),
	"drip": Vector2(18, 70), "bird": Vector2(45, 140), "disk": Vector2(6, 25),
}
const NIGHT_CARS := 5.0   ## that many times longer between them
const NIGHT_WIND := 1.8

const DOOR := Vector3(0.0, 0.9, 2.95)
const WINDOW := Vector3(-1.95, 1.5, -1.6)
const TUBES := Vector3(-0.55, 2.35, -1.95)
const STREET_Z := 14.0
const STREET_X := 15.0
const EAVES: Array[Vector3] = [Vector3(-2.15, 1.25, -1.22), Vector3(-2.25, 0.5, -1.75), Vector3(-2.15, 1.25, -2.05)]
const TREES: Array[Vector3] = [Vector3(-9.0, 5.0, -5.5), Vector3(-7.0, 4.5, 4.5)]

var _room: Node
var _season: Node
var _bank: SoundBank
var _rng := RandomNumberGenerator.new()
var _loops: Dictionary[String, AudioStreamPlayer3D] = {}
var _wait: Dictionary[String, float] = {}  # seconds until each source is heard from again
var _row: Dictionary[String, Array] = {}   # and what is left of the row it is in: [sound, seconds after it]
var _place: Dictionary[String, Vector3] = {}
var _amount: float = 0.0
var _road: String = "snow"
var _thaws: bool = false
var _night: bool = false
var _hush: float = 0.0
var _paused: bool = false


## `room` is the garage scene and `season` its SeasonLight, both ready. Calling it again changes
## nothing.
func setup(room: Node, season: Node, bank: SoundBank) -> void:
	if _room != null:
		return
	_room = room
	_season = season
	_bank = bank
	_rng.randomize()
	_season.connect("tube_changed", func(_on: bool) -> void: _follow_power())
	_season.connect("thing_powered", func(_thing: String, _on: bool) -> void: _follow_power())
	var server: Node = room.get_node_or_null("Firm/Server")
	if server != null and server.has_signal("disks_worked"):
		server.connect("disks_worked", _on_disks_worked.bind(server))
	for source: String in PAUSE:
		# Not everything at once when the door has just been closed behind one.
		_wait[source] = _pause(source) * _rng.randf_range(0.15, 0.7)
	_follow_power()


func set_day(day: int) -> void:
	_amount = SeasonLight.amount_for(day)
	_road = SeasonLight.road_for(day)
	_thaws = SeasonLight.is_thawing(day)


## Twenty past two instead of the evening: hardly a car, no bird, and the drip has frozen.
func set_night(on: bool) -> void:
	_night = on
	if on:
		_row.erase("drip")
		_row.erase("bird")
	_follow_power()


## Somebody speaks for this long. Nothing new begins in the meantime.
func hush(seconds: float) -> void:
	_hush = maxf(_hush, seconds)


## The player is somewhere else. Every sound stops where it is, and no time passes. Afterwards it
## goes on from there. The power can still change in the meantime.
func set_paused(on: bool) -> void:
	_paused = on
	# The car's way past the drive waits as well.
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for child: Node in get_children():
		if child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stream_paused = on


func is_paused() -> bool:
	return _paused


func is_looping(sound: String) -> bool:
	return _loops.has(sound)


func loop_count() -> int:
	return _loops.size()


## Let a source be heard now, whatever its pause says.
func let_happen(source: String) -> void:
	_wait[source] = 0.0
	_hush = 0.0


func _process(delta: float) -> void:
	advance(delta)


## Time passes. The tests let it pass faster.
func advance(seconds: float) -> void:
	if _room == null or _paused:
		return
	_hush = maxf(_hush - seconds, 0.0)
	for source: String in _wait:
		_wait[source] -= seconds
		if _wait[source] <= 0.0 and _hush <= 0.0 and source != "disk":
			_next(source)


# ---------------------------------------------------------------------------
# What goes on

func _follow_power() -> void:
	_set_loop("tube_hum", bool(_season.call("is_tube_on")), TUBES)
	var tower: Node3D = _room.get_node_or_null("Firm/Pc1") as Node3D
	if tower != null:
		_set_loop("pc_hum", _has_power("pc1"), tower.global_position + Vector3(0, 0.2, 0))
	_set_loop("outside_low", true, WINDOW, RoomMix.NIGHT_OUTSIDE if _night else 0.0)
	if not _has_power("radiator"):
		_row.erase("radiator")


func _set_loop(sound: String, on: bool, where: Vector3, more_db: float = 0.0) -> void:
	var level: float = RoomMix.loop_db(sound)
	on = on and level > RoomMix.OFF
	if on and not _loops.has(sound):
		var player: AudioStreamPlayer3D = RoomMix.voice(sound, RoomMix.looped(sound), level + more_db)
		add_child(player)
		player.global_position = where
		# Not from the same place in it every time the game starts.
		player.play(_rng.randf() * player.stream.get_length())
		player.stream_paused = _paused
		_loops[sound] = player
	elif on:
		_loops[sound].volume_db = level + more_db
	elif _loops.has(sound):
		_loops[sound].stop()
		_loops[sound].queue_free()
		_loops.erase(sound)


func _has_power(thing: String) -> bool:
	return bool(_season.call("has_power", thing))


# ---------------------------------------------------------------------------
# What happens

func _next(source: String) -> void:
	if not _can(source):
		_row.erase(source)
		_wait[source] = _pause(source)
		return
	if not _row.has(source):
		_row[source] = _new_row(source)
	var row: Array = _row[source]
	var now: Array = row.pop_front()
	_sound(source, str(now[0]))
	_wait[source] = float(now[1])
	if row.is_empty():
		_row.erase(source)
		_wait[source] += _pause(source)


func _can(source: String) -> bool:
	match source:
		"radiator":
			return _has_power("radiator")
		"drip":
			return not _night and _thaws
		"bird":
			return not _night and _amount > BIRD_FROM
	return true


func _pause(source: String) -> float:
	var span: Vector2 = PAUSE[source]
	var seconds: float = _rng.randf_range(span.x, span.y) / RoomMix.OFTEN[RoomMix.use]
	if source == "car" and _night:
		seconds *= NIGHT_CARS
	elif source == "wind" and _night:
		seconds *= NIGHT_WIND
	elif source == "radiator":
		seconds *= lerpf(1.0, 4.0, clampf(_amount / HEATING_TO, 0.0, 1.0))
	return seconds


## What a source does before it is quiet again: sounds, each with the seconds after it.
func _new_row(source: String) -> Array:
	var row: Array = []
	match source:
		"radiator":
			# The thermostat goes in, the steel warms fast and then slower and slower.
			row.append(["radiator_click", _rng.randf_range(3.0, 9.0)])
			var gap: float = _rng.randf_range(1.2, 3.0)
			for i: int in _rng.randi_range(4, 11):
				row.append(["radiator_tick", gap * _rng.randf_range(0.35, 1.9)])
				gap *= _rng.randf_range(1.05, 1.45)
		"car":
			row.append(["car_" + _road, 0.0])
		"wind":
			for i: int in _rng.randi_range(1, 3):
				row.append(["wind_gust", _rng.randf_range(5.0, 13.0)])
		"drip":
			# One place on the eaves at a time. It drips almost evenly, and slower towards the end.
			_place["drip"] = EAVES[_rng.randi_range(0, EAVES.size() - 1)]
			var beat: float = _rng.randf_range(0.9, 2.4)
			for i: int in _rng.randi_range(6, 22):
				row.append(["drip", beat * _rng.randf_range(0.82, 1.22)])
				beat *= _rng.randf_range(0.99, 1.07)
		"bird":
			_place["bird"] = TREES[_rng.randi_range(0, TREES.size() - 1)]
			for i: int in _rng.randi_range(3, 9):
				row.append(["blackbird", _rng.randf_range(4.0, 8.5)])
	return row


func _where(source: String) -> Vector3:
	match source:
		"radiator":
			var radiator: Node3D = _room.get_node_or_null("Family/Radiator") as Node3D
			if radiator != null:
				# Not always the same fin.
				return radiator.to_global(Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf_range(0.15, 0.55), _rng.randf_range(-0.16, 0.16)))
		"wind":
			return DOOR + Vector3(_rng.randf_range(-1.0, 1.0), 0, 0)
	return _place.get(source, DOOR)


func _sound(source: String, sound: String, where: Vector3 = Vector3.INF) -> void:
	var stream: AudioStream = _bank.take(sound)
	if stream == null:
		return
	var player: AudioStreamPlayer3D = RoomMix.voice(source, stream, RoomMix.event_db(source) + _rng.randf_range(-3.0, 0.0))
	player.pitch_scale = _rng.randf_range(0.95, 1.05)
	add_child(player)
	player.global_position = _where(source) if where == Vector3.INF else where
	player.finished.connect(player.queue_free)
	player.play()
	if source == "car":
		# Past the drive, one way or the other. The tween belongs to the sound and ends with it.
		var side: float = STREET_X if _rng.randf() < 0.5 else -STREET_X
		player.global_position = Vector3(side, 0.6, STREET_Z)
		player.create_tween().tween_property(player, "global_position:x", -side, stream.get_length())
	happened.emit(source, stream)


## Both lamps on the server's disks came on after a rest. Now and then the heads are heard.
func _on_disks_worked(server: Node3D) -> void:
	if _paused or _wait["disk"] > 0.0 or _hush > 0.0:
		return
	_wait["disk"] = _pause("disk")
	_sound("disk", "disk_seek", server.global_position + Vector3(0, 0.2, 0))
