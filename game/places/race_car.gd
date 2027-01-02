class_name RaceCar
extends Node3D
## One of the eight cars of the race. Its wheels turn as far as it has gone, the front ones point where it goes, and its body leans
## in the bends, dips when it brakes and shakes when the engine is on. Whoever drives it only moves the node; it sees the rest itself.
##
##   var car := RaceCar.new(); car.number = 2; add_child(car)
##   car.global_transform = room.track_at(metres, right)     # every frame, the car looks along its +Z
##   car.start_engine()     car.wont_start()     car.running = true (it goes already)     car.driven = false (nobody in it)     car.mud = 0.7     car.brake()
##
## It drives nothing and decides nothing. `jump()` after it has been put somewhere else, so that it does not think it drove there.

## By number: what the car is, and whose. The names are for whoever writes the lists; the paint has the numbers.
const CARS: Array[Dictionary] = [
	{"on_it": "4", "driver": "MICKE", "body": "saloon"}, {"on_it": "7", "driver": "BENGAN", "body": "estate"}, {"on_it": "11", "driver": "ANKI", "body": "hatch"}, {"on_it": "23", "driver": "TOMPA", "body": "round"},
	{"on_it": "38", "driver": "", "body": "saloon"}, {"on_it": "52", "driver": "ROFFE", "body": "estate"}, {"on_it": "61", "driver": "LILLEN", "body": "hatch"}, {"on_it": "86", "driver": "JIMMY + LINDA", "body": "round"},
]
## [size, middle] of each body, to stop somebody who walks into it.
const SOLIDS: Dictionary[String, Array] = {
	"saloon": [Vector3(1.72, 1.40, 4.75), Vector3(0, 0.72, 0.05)], "estate": [Vector3(1.72, 1.45, 4.70), Vector3(0, 0.74, -0.02)],
	"hatch": [Vector3(1.60, 1.38, 3.86), Vector3(0, 0.70, 0.03)], "round": [Vector3(1.66, 1.45, 4.68), Vector3(0, 0.74, 0.03)],
}
const WHEELS: PackedStringArray = ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]
const BODY := "res://assets/models/race_car_%d.glb"
const LONG := 2.60                  ## from the front wheels to the rear ones, about
const STEER_MOST := 0.52
const LEAN := 0.0060                ## how much it leans for each metre a second a second
const DIP := 0.0042

@export_range(1, 8) var number: int = 1:
	set(value):
		number = value
		if is_inside_tree():
			_build()
@export_range(0.0, 1.0) var mud: float = 0.35:
	set(value):
		mud = value
		if _body != null:
			RaceThings.set_mud(_body, mud, true)
@export var paint: Color = Color.WHITE:       ## times the colour it has. White leaves it as it is
	set(value):
		paint = value
		if _body != null:
			(_body.find_child("RaceCar", true, false) as MeshInstance3D).set_instance_shader_parameter("paint", paint)
@export var driven: bool = true:              ## somebody sits in it
	set(value):
		driven = value
		if _body != null:
			(_body.find_child("Driver", true, false) as Node3D).visible = driven
@export var running: bool = false:            ## the engine is on: it is heard, and shakes a little
	set(value):
		running = value
		if value and _idle == null and is_inside_tree():
			_make_engine()
@export var solid: bool = true                ## nobody walks through it. Read when it is built

const FAR := 170.0                  ## metres until an engine is not heard
const QUIET := -60.0
const START_LAP := 0.42             ## how long the start and the idle are heard together
const ROUND_FASTEST := 17.0         ## metres a second where race_drive is right as it is

var speed: float = 0.0                        ## metres a second along its own nose, backwards below zero

var _body: Node3D
var _wheels: Array[Node3D] = []
var _at: Array[Vector3] = []
var _radius: float = 0.30
var _turned: float = 0.0
var _steer: float = 0.0
var _lean: Vector2 = Vector2.ZERO             # roll, pitch
var _swing: Vector2 = Vector2.ZERO
var _last: Transform3D
var _has_last: bool = false
var _was_speed: float = 0.0
var _brake: float = 0.0
var _shake: float = 0.0
var _idle: AudioStreamPlayer3D
var _drive: AudioStreamPlayer3D
var _once: AudioStreamPlayer3D
var _load: float = 0.0                         # how hard it pulls, 0..1
var _comes: float = 1.0                        # how far the idle has come up after the start


func _ready() -> void:
	_build()


func _build() -> void:
	for old: Node in get_children():
		if old.has_meta("race_car"):
			remove_child(old)
			old.free()
	_wheels.clear()
	_at.clear()
	_body = (load(BODY % number) as PackedScene).instantiate() as Node3D
	_body.set_meta("race_car", true)
	add_child(_body)
	for which: String in WHEELS:
		var wheel := _body.find_child(which, true, false) as Node3D
		_wheels.append(wheel)
		_at.append(wheel.position)
	_radius = _at[0].y
	_shake = float(number) * 1.7
	if _idle != null:
		_idle.queue_free()
		_drive.queue_free()
		_idle = null
	running = running
	mud = mud
	paint = paint
	driven = driven
	RaceThings.set_lamp(_body, "BrakeLight", 0.0)
	if solid:
		var box: Array = SOLIDS[CARS[number - 1]["body"]]
		var stops := AnimatableBody3D.new()
		stops.name = "Solid"
		stops.set_meta("race_car", true)
		stops.sync_to_physics = false
		var shape := BoxShape3D.new()
		shape.size = box[0]
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = box[1]
		stops.add_child(collider)
		add_child(stops)
	jump()


## The starter, it catches, and then it goes. Gives how many seconds until it does.
func start_engine() -> float:
	var long: float = _say("race_start_%d_%d" % [number, randi_range(1, 2)])
	_comes = -(long - START_LAP) / START_LAP
	running = true
	return long - START_LAP


## It turns over and coughs, and that is all. Each time (1 to 4) there is less in the battery. Gives how long it lasts.
func wont_start(time: int = 1) -> float:
	running = false
	return _say("race_wont_start_%d" % clampi(time, 1, 4))


## Into something. `hard` 0..1.
func bang(hard: float = 1.0) -> void:
	_say("race_bang_%d" % randi_range(1, 5), lerpf(-14.0, 2.0, hard))


func _say(sound: String, volume_db: float = 0.0) -> float:
	if _once == null:
		_once = _player(null)
	_once.stream = load("res://assets/sounds/%s.wav" % sound) as AudioStream
	_once.volume_db = volume_db
	_once.play()
	return _once.stream.get_length()


func _make_engine() -> void:
	_idle = _player(RoomMix.looped("race_idle_%d" % number))
	_drive = _player(RoomMix.looped("race_drive_%d" % number))
	for player: AudioStreamPlayer3D in [_idle, _drive]:
		player.volume_db = QUIET
		player.play(randf() * player.stream.get_length())


func _player(stream: AudioStream) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.unit_size = 11.0
	player.max_distance = FAR
	player.attenuation_filter_cutoff_hz = 5200.0
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	player.position = Vector3(-0.5, 0.3, -1.6)
	add_child(player)
	return player


## The idle under the drive, and the drive as high as the wheels ask for: up through second gear, down for third and up again.
func _hear(delta: float, pulls: float) -> void:
	if _idle == null:
		return
	_comes = minf(_comes + delta / START_LAP, 1.0) if running else 0.0
	var fast: float = absf(speed)
	var gear: float = 0.62 + 0.50 * fast / ROUND_FASTEST if fast < ROUND_FASTEST else 0.84 + 0.30 * (fast - ROUND_FASTEST) / ROUND_FASTEST
	var pull: float = clampf(0.55 + pulls * 0.16, 0.12, 1.0) * smoothstep(0.8, 5.0, fast)
	_load = lerpf(_load, pull, 1.0 - exp(-7.0 * delta))
	_drive.pitch_scale = lerpf(_drive.pitch_scale, clampf(gear, 0.45, 1.35), 1.0 - exp(-8.0 * delta))
	_drive.volume_db = linear_to_db(maxf(_load * maxf(_comes, 0.0), 0.001))
	_idle.pitch_scale = 1.0 + 0.6 * smoothstep(0.0, 5.0, fast)
	_idle.volume_db = linear_to_db(maxf((1.0 - smoothstep(1.5, 6.0, fast)) * maxf(_comes, 0.0), 0.001))
	for player: AudioStreamPlayer3D in [_idle, _drive]:
		player.stream_paused = player.volume_db < -55.0


## It stands here now, and did not drive here.
func jump() -> void:
	_has_last = false
	speed = 0.0
	_was_speed = 0.0
	_lean = Vector2.ZERO
	_swing = Vector2.ZERO
	_pose()


## The lamp in the rear window. It goes out by itself when the car no longer slows down.
func brake() -> void:
	_brake = 0.35


func _process(delta: float) -> void:
	if _body == null or delta <= 0.0:
		return
	var now: Transform3D = global_transform.orthonormalized()
	if not _has_last:
		_last = now
		_has_last = true
	var went: Vector3 = now.origin - _last.origin
	var nose: Vector3 = _last.basis.z.slerp(now.basis.z, 0.5).normalized() if not _last.basis.z.is_equal_approx(now.basis.z) else now.basis.z
	var ahead: float = went.dot(nose)
	var turn: float = _last.basis.z.signed_angle_to(now.basis.z, Vector3.UP)
	_last = now
	_turned = fposmod(_turned + ahead / _radius, TAU)
	speed = lerpf(speed, ahead / delta, 1.0 - exp(-14.0 * delta))
	var pulls: float = clampf((speed - _was_speed) / delta, -12.0, 12.0)
	_was_speed = speed
	if pulls < -4.0 and speed > 2.0:
		_brake = 0.25
	_brake = maxf(_brake - delta, 0.0)
	RaceThings.set_lamp(_body, "BrakeLight", 1.6 if _brake > 0.0 else 0.0)
	# The front wheels point where a car of this length has to have them for such a bend.
	var want: float = clampf(atan(LONG * turn / ahead), -STEER_MOST, STEER_MOST) if absf(ahead) > 0.002 else _steer
	_steer = lerpf(_steer, want, 1.0 - exp(-9.0 * delta))
	# A soft spring with too little oil in it: it swings a time or two.
	var pull := Vector2(-speed * turn / delta * LEAN, -pulls * DIP)
	_swing += ((pull - _lean) * 95.0 - _swing * 9.0) * delta
	_lean += _swing * delta
	_lean = _lean.clamp(Vector2(-0.11, -0.07), Vector2(0.11, 0.07))
	_shake += delta
	_hear(delta, pulls)
	_pose()


func _pose() -> void:
	if _wheels.is_empty():
		return
	var tilt := Basis.from_euler(Vector3(_lean.y, 0, -_lean.x))
	var up := Vector3.ZERO
	if running and _comes > 0.0:
		var t: float = _shake * 71.0
		up.y = 0.0011 * sin(t) + 0.0007 * sin(t * 1.53)
		tilt = tilt * Basis(Vector3.BACK, 0.0017 * sin(t * 0.5) + 0.0009 * sin(t * 0.77))
	if absf(speed) > 3.0:
		up.y += 0.010 * sin(_shake * 13.7) * sin(_shake * 5.1) * minf(absf(speed) / 14.0, 1.0)
	# It leans about its springs, a third of a metre up. The wheels stay on the ground.
	var middle := Vector3(0, 0.34, 0)
	_body.transform = Transform3D(tilt, middle - tilt * middle + up)
	var back: Transform3D = _body.transform.affine_inverse()
	for i: int in 4:
		_wheels[i].transform = back * Transform3D(Basis(Vector3.UP, _steer if i < 2 else 0.0) * Basis(Vector3.RIGHT, _turned), _at[i])
