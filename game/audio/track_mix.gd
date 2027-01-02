class_name TrackMix
extends Node3D
## What the old gravel pit sounds like on the day of the race: larks far up, wind in the pines, the water by the pipe, a generator, and tyres in wet gravel.
##
##   var mix := TrackMix.new()
##   room.add_child(mix)
##   mix.setup(room, sounds)
##   mix.set_generator(true)          # Jocke has pulled the cord
##   mix.follow_car(car)              # its tyres are heard for as long as it is in the tree: gravel, stones in the corners, water in the ruts
##   mix.set_race(true)               # it is loud now. The birds are quiet, and come back a while after it
##   mix.step_sound(feet)             # what a foot says there: "mud_step", "yard_step", "straw_step" ..
##
## It decides nothing. Engines, the megaphone and voices are somebody else's.

const WIND_DB := -21.0
const WATER_DB := -20.0
const GENERATOR_DB := -9.0
const GENERATOR_FAR_DB := -1.0           ## the file is made for the other side of a wall, so it is low
const LARK_DB := -17.0
const PECKER_DB := -13.0
const ROLL_DB := -7.0
const SPRAY_DB := -7.0
const SPLASH_DB := -8.0
const SILENT := -60.0
## Seconds between two larks, from and to, in each light. In the fog one hears one that has got above it.
const LARKS: Dictionary[String, Vector2] = {"fog": Vector2(16.0, 34.0), "day": Vector2(3.0, 11.0), "evening": Vector2(14.0, 30.0)}
const PECKERS: Dictionary[String, Vector2] = {"fog": Vector2(38.0, 90.0), "day": Vector2(50.0, 120.0), "evening": Vector2(90.0, 200.0)}
const WIND: Dictionary[String, float] = {"fog": -9.0, "day": 0.0, "evening": -5.0}
## Where they are: over the field that is left of the pit, over the infield, and behind the hut.
const LARK_PLACES: Array[Vector3] = [Vector3(-70, 46, -20), Vector3(-24, 58, -40), Vector3(30, 52, -46), Vector3(-90, 40, 18)]
const PECKER_PLACES: Array[Vector3] = [Vector3(-40, 14, 58), Vector3(66, 12, 32), Vector3(20, 16, 62)]
const UNDER: Dictionary[String, String] = {"gravel": "yard_step", "mud": "mud_step", "straw": "straw_step", "wood": "wood_step", "puddle": "puddle_step", "snow": "yard_step_snow", "floor": "lino_step"}

var _room: TrackRoom
var _bank: SoundBank
var _wind: AudioStreamPlayer
var _water: Array[AudioStreamPlayer3D] = []
var _generator: AudioStreamPlayer3D
var _generator_far: AudioStreamPlayer3D
var _cars: Dictionary[Node3D, Dictionary] = {}
var _next_lark: float = 2.0
var _next_pecker: float = 20.0
var _race: bool = false
var _here: bool = true
var _runs: bool = false
var _rng := RandomNumberGenerator.new()


func setup(room: TrackRoom, bank: SoundBank) -> void:
	if _room != null:
		return
	_room = room
	_bank = bank
	_rng.randomize()
	_wind = AudioStreamPlayer.new()
	_wind.stream = RoomMix.looped("pines_wind")
	_wind.volume_db = WIND_DB + WIND[room.light]
	add_child(_wind)
	_wind.play(_rng.randf() * 50.0)
	for mark: String in ["PipeWest", "PipeEast"]:
		_water.append(_loop("ditch_water", room.spot(mark).global_position, WATER_DB, 1.6, 20.0))
	var at: Vector3 = room.spot("Generator").global_position + Vector3(0, 0.4, 0)
	_generator = _loop("generator_run", at, SILENT, 3.0, 0.0)
	_generator.attenuation_filter_cutoff_hz = 2600.0
	_generator_far = _loop("generator_run_wall", at, SILENT, 26.0, 0.0)
	room.door_moved.connect(func(_which: String, open: bool) -> void: _play("shed_door_" + ("open" if open else "shut"), Vector3(-54.2, 4.4, 24.0), -7.0))


func set_generator(on: bool) -> void:
	_runs = on


func set_race(on: bool) -> void:
	_race = on
	if not on:
		_next_lark = maxf(_next_lark, _rng.randf_range(12.0, 25.0))


## Somebody is here to hear it, or not.
func set_here(on: bool) -> void:
	_here = on
	for player: Node in get_children():
		if player is AudioStreamPlayer:
			(player as AudioStreamPlayer).stream_paused = not on
		elif player is AudioStreamPlayer3D:
			(player as AudioStreamPlayer3D).stream_paused = not on


func follow_car(car: Node3D) -> void:
	if _cars.has(car):
		return
	var roll: AudioStreamPlayer3D = _loop("gravel_roll", car.global_position, SILENT, 5.0, 95.0)
	_cars[car] = {"roll": roll, "was": car.global_position, "way": car.global_basis.z, "speed": 0.0, "spray": 0.0, "splash": 0.0}


func leave_car(car: Node3D) -> void:
	if _cars.has(car):
		(_cars[car]["roll"] as Node).queue_free()
		_cars.erase(car)


func step_sound(feet: Vector3) -> String:
	return UNDER[_room.underfoot_at(feet.x, feet.z)]


func _process(delta: float) -> void:
	if _room == null or not _here or delta <= 0.0:
		return
	var windy: float = WIND_DB + WIND[_room.light] - (6.0 if _in_the_hut() else 0.0)
	_wind.volume_db = move_toward(_wind.volume_db, windy, delta * 2.0)
	_generator.volume_db = move_toward(_generator.volume_db, GENERATOR_DB if _runs else SILENT, delta * (18.0 if _runs else 60.0))
	_generator_far.volume_db = move_toward(_generator_far.volume_db, GENERATOR_FAR_DB if _runs else SILENT, delta * (18.0 if _runs else 60.0))
	_next_lark -= delta
	if _next_lark <= 0.0:
		var pause: Vector2 = LARKS[_room.light]
		_next_lark = 12.0 + _rng.randf_range(pause.x, pause.y)
		if not _race:
			_far("lark", LARK_PLACES[_rng.randi() % LARK_PLACES.size()], LARK_DB - (5.0 if _room.light == "fog" else 0.0), 60.0)
	_next_pecker -= delta
	if _next_pecker <= 0.0:
		var pause: Vector2 = PECKERS[_room.light]
		_next_pecker = _rng.randf_range(pause.x, pause.y)
		if not _race:
			_far("woodpecker", PECKER_PLACES[_rng.randi() % PECKER_PLACES.size()], PECKER_DB, 40.0)
	for car: Node3D in _cars.keys():
		_hear(car, delta)


## Its speed and how fast it turns are seen from how it moves: whoever drives it need not say anything.
func _hear(car: Node3D, delta: float) -> void:
	if not is_instance_valid(car) or not car.is_inside_tree():
		leave_car(car)
		return
	var heard: Dictionary = _cars[car]
	var moved: Vector3 = car.global_position - (heard["was"] as Vector3)
	var speed: float = lerpf(float(heard["speed"]), minf(moved.length() / delta, 40.0), 1.0 - exp(-8.0 * delta))
	var turn: float = (heard["way"] as Vector3).angle_to(car.global_basis.z) / delta
	heard["was"] = car.global_position
	heard["way"] = car.global_basis.z
	heard["speed"] = speed
	var roll: AudioStreamPlayer3D = heard["roll"]
	roll.global_position = car.global_position
	roll.volume_db = lerpf(SILENT, ROLL_DB, clampf(pow(speed / 14.0, 0.35), 0.0, 1.0)) if speed > 0.3 else SILENT
	roll.pitch_scale = clampf(0.72 + speed * 0.028, 0.7, 1.45)
	heard["spray"] = float(heard["spray"]) - delta
	if turn * speed > 4.2 and float(heard["spray"]) <= 0.0:
		heard["spray"] = _rng.randf_range(0.7, 1.6)
		_far("gravel_spray", car.global_position, SPRAY_DB, 6.0)
	heard["splash"] = float(heard["splash"]) - delta
	if speed > 2.0 and float(heard["splash"]) <= 0.0 and _room.underfoot_at(car.global_position.x, car.global_position.z) == "puddle":
		heard["splash"] = _rng.randf_range(0.4, 0.9)
		_far("rut_splash", car.global_position, SPLASH_DB, 5.0)


func _in_the_hut() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and _room.underfoot_at(camera.global_position.x, camera.global_position.z) == "floor" and camera.global_position.z > 24.0


func _loop(sound: String, at: Vector3, volume_db: float, near: float, gone: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = RoomMix.looped(sound)
	player.volume_db = volume_db
	player.unit_size = near
	player.max_distance = gone
	add_child(player)
	player.global_position = at
	player.play(_rng.randf() * player.stream.get_length())
	return player


## Out of a megaphone.
func call_out(sound: String, at: Vector3, volume_db: float) -> void:
	_far(sound, at, volume_db, 16.0)


## SoundBank's own voices end after fourteen metres. Out here things are heard from further off.
func _far(sound: String, at: Vector3, volume_db: float, near: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = _bank.take(sound)
	player.volume_db = volume_db + _rng.randf_range(-2.0, 0.0)
	player.pitch_scale = _rng.randf_range(0.95, 1.05)
	player.unit_size = near
	player.attenuation_filter_cutoff_hz = 9000.0
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


func _play(sound: String, at: Vector3, volume_db: float) -> void:
	if _here:
		_bank.play_at(sound, at, volume_db)
