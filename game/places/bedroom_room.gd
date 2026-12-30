class_name BedroomRoom
extends Node3D
## Twenty past two, in the owner's bed: the eyes open, a phone lights the room up, and it is Micke.
## It plays by itself, decides nothing and knows nothing of the firm.
##
##   var bed: BedroomRoom = load("res://game/places/bedroom.tscn").instantiate()
##   add_child(bed)
##   var to_the_end: bool = await bed.play(lines, "Micke", "02:20", sensitivity)
##
## It has its own camera, black, speech and sounds, and lies wherever its node is put. It begins and
## ends in black. hold(true) stops everything where it is, for a page on top of it, and stop() ends it.
## The scene is built by tools/godot/build_bedroom.gd.

signal finished(to_the_end: bool)
signal pause_wanted                 ## Escape was pressed
signal phase_changed(phase: Phase)

enum Phase { NONE, ASLEEP, WAKING, RINGING, RISING, READING, TO_EAR, CALL, FROM_EAR, TIME, LEAVING }

const ASLEEP_SECONDS := 1.0
const WAKING_SECONDS := 2.7
const RISING_SECONDS := 1.75
const READING_SECONDS := 1.35
const HAND_SECONDS := 0.62
const TIME_SECONDS := 2.3
const LIGHT_OUT_AT := 1.75           ## the display goes dark a little before the picture does
const LEAVING_SECONDS := 0.55
## The phone rings and is quiet by turns. MobileView shakes at the same pace.
const RING_ON := 1.0
const RING_ROUND := 2.0
const TUNE_ROUND := 6.0              ## the tune is five seconds long, over three turns of the motor
## The feet reach the floor, one and then the other: bed_sit_up has them there too.
const FEET := [1.16, 1.35]
## While the body swings round there is a gap between two rings.
const GAP_FROM := 0.46
const GAP_TO := 0.98

const LYING := Vector3(-0.66, 0.735, -1.34)
const SITTING := Vector3(-0.17, 1.17, -0.93)
const SITTING_LOOKS_AT := Vector3(1.33, 0.93, -0.32)
const LYING_ROLL := 0.17             ## the head on its side in the pillow
const LOOK_LYING := Vector4(-1.15, 1.25, -0.62, 0.95)   ## right, left, down, up
const LOOK_SITTING := Vector4(-1.25, 1.15, -0.85, 0.75)
const ABOVE_THE_PHONE := 0.13        ## where the head comes to rest when it rings: the dot just over it
const TURN_SECONDS := 1.1

const FOV := Player.FOV
const READING_FOV := 50.0
const BEFORE_THE_EYES := Vector3(0.012, -0.030, -0.235)
const AT_THE_EAR := Vector3(0.115, -0.050, 0.03)
const EAR_LIGHT := Vector3(0.27, -0.10, -0.06)

const LIGHT := 0.066
const LIGHT_READING := 0.05
const LIGHT_AT_EAR := 0.060
const BOUNCE := 0.035                ## what walls and ceiling throw back while it shines
const NIGHT := 0.065
const VOICE_DB := -9.0

@export var environment: Environment

var sensitivity: float = 1.0
var phase: Phase = Phase.NONE

var _time: float = 0.0               # in this phase
var _awake: float = 0.0
var _clock: float = 0.0              # of the ringing
var _camera: Camera3D
var _hud: Hud
var _lids: ShaderMaterial
var _phone: MobileView
var _phone_home: Transform3D
var _phone_from: Transform3D
var _light: OmniLight3D
var _sounds: SoundBank
var _ring: AudioStreamPlayer3D
var _lit: float = 0.0
var _look := Vector2.ZERO            # how far the head has been turned from where it rests
var _look_from := Vector2.ZERO
var _turned: bool = false            # by the player
var _lines: Array = []
var _line: int = -1
var _wait: float = 0.0
var _who: String = ""
var _clock_text: String = ""
var _closer: float = 0.0
var _right_down: bool = false
var _tunes: int = 0                  # how many times the tune has begun
var _was_ringing: bool = false
var _taken: bool = false             # the phone, from the table
var _held_until: int = -1


func _ready() -> void:
	_camera = get_node("Eyes") as Camera3D
	_camera.environment = environment
	_phone = get_node("Phone") as MobileView
	_phone_home = _phone.transform
	_light = get_node("PhoneLight") as OmniLight3D
	_light.light_energy = 0.0
	_sounds = SoundBank.new()
	add_child(_sounds)
	_ring = AudioStreamPlayer3D.new()
	_ring.unit_size = 1.6
	_ring.volume_db = -3.0
	_ring.stream = load(SoundBank.FOLDER + "bed_ring.wav") as AudioStream
	_ring.max_distance = 12.0
	_phone.add_child(_ring)

	var lids := CanvasLayer.new()
	lids.layer = 0
	add_child(lids)
	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids = ShaderMaterial.new()
	_lids.shader = load("res://game/places/eyelids.gdshader") as Shader
	black.material = _lids
	lids.add_child(black)
	_hud = Hud.new()
	lids.add_child(_hud)
	_hud.set_dot(false)
	_hud.spoke.connect(func() -> void: _sounds.play("voice_phone", VOICE_DB))
	_show_awake(false)
	set_process(false)
	set_process_input(false)


## The whole of it. Comes back when the picture is black again: true when the call was heard to its
## end, false when stop() was called.
func play(lines: Array, who: String, time: String, turning_speed: float = 1.0) -> bool:
	_lines = lines
	_who = who
	_clock_text = time
	sensitivity = turning_speed
	_camera.fov = FOV
	_camera.make_current()
	_look = Vector2(-0.30, 0.42)
	_look_from = _look
	_turned = false
	_taken = false
	_phone.transform = _phone_home
	_phone.set_screen(_who + "\n" + _clock_text, false)
	_sounds.start_loop("bed_house", -6.0, 1.5)
	Pointer.hold()
	_go(Phase.ASLEEP)
	_show()
	set_process(true)
	set_process_input(true)
	return await finished


func stop() -> void:
	_end(false)


## Stops everything where it is, or lets it go on.
func hold(on: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_hud.visible = not on
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for player: Node in find_children("*", kind, true, false):
			player.set("stream_paused", on)
	if not on:
		_right_down = false
		_held_until = Engine.get_process_frames()


func hud() -> Hud:
	return _hud


func camera() -> Camera3D:
	return _camera


func phone() -> Node3D:
	return _phone


# ---------------------------------------------------------------------------
# The course of it

func _go(to: Phase) -> void:
	phase = to
	_time = 0.0
	match to:
		Phase.RINGING:
			_clock = 0.0
			_tunes = 0
			_look_from = _look
			_hud.set_dot(true)
		Phase.RISING:
			_look_from = _look
			_hud.set_prompt("", false)
			_hud.set_dot(false)
			_sounds.play_at("bed_sheets", global_transform * Vector3(-0.75, 0.60, -0.75), -6.0)
			_once("bed_sit_up", global_transform * Vector3(-0.40, 0.35, -0.80), -4.0)
		Phase.READING:
			_phone.set_screen(_who + "\n" + _clock_text, true)
		Phase.TO_EAR:
			pass
		Phase.CALL:
			_look = Vector2.ZERO
			_line = -1
			_next_line()
		Phase.FROM_EAR:
			_look_from = _look
			_hud.clear_speech()
			_sounds.play("phone_hang_up", -8.0)
			_phone.set_screen(_clock_text.replace(":", "."), true)
		Phase.LEAVING:
			_sounds.stop_loop("bed_house", LEAVING_SECONDS)
	phase_changed.emit(to)


func _process(delta: float) -> void:
	_time += delta
	match phase:
		Phase.ASLEEP:
			if _time >= ASLEEP_SECONDS:
				_go(Phase.WAKING)
		Phase.WAKING:
			if _time >= WAKING_SECONDS:
				_go(Phase.RINGING)
		Phase.RINGING:
			_clock += delta
			_point()
		Phase.RISING:
			_clock += delta
			if _time >= RISING_SECONDS:
				_go(Phase.READING)
		Phase.READING:
			if _time >= READING_SECONDS:
				_go(Phase.TO_EAR)
		Phase.TO_EAR:
			if _time >= HAND_SECONDS:
				_go(Phase.CALL)
		Phase.CALL:
			if not _hud.is_writing():
				_wait -= delta
				if _wait <= 0.0:
					_next_line()
		Phase.FROM_EAR:
			if _time >= HAND_SECONDS:
				_go(Phase.TIME)
		Phase.TIME:
			if _time >= TIME_SECONDS:
				_go(Phase.LEAVING)
		Phase.LEAVING:
			if _time >= LEAVING_SECONDS:
				_end(true)
				return
	_ring_on(delta)
	_look_closer(delta)
	_show()


func _end(to_the_end: bool) -> void:
	if phase == Phase.NONE:
		return
	phase = Phase.NONE
	set_process(false)
	set_process_input(false)
	_ring.stop()
	_hud.clear_speech()
	_hud.set_prompt("", false)
	_hud.set_dot(false)
	_lids.set_shader_parameter("open", 0.0)
	finished.emit(to_the_end)


func _next_line() -> void:
	_line += 1
	if _line >= _lines.size():
		_go(Phase.FROM_EAR)
		return
	var text: String = str(_lines[_line])
	_wait = 1.5 + 0.030 * float(text.length())
	_hud.speak(_who, text, 3600.0)  # it stays until the next one


# ---------------------------------------------------------------------------
# The hands on the mouse

func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if Pointer.is_held():
			_turn_head(motion.relative)
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null:
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE and phase != Phase.LEAVING \
				and Engine.get_process_frames() > _held_until + 1:
			pause_wanted.emit()
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	get_viewport().set_input_as_handled()
	if button.button_index == MOUSE_BUTTON_RIGHT:
		_right_down = button.pressed
	if not button.pressed:
		return
	if not Pointer.is_held():
		Pointer.hold()
	elif button.button_index == MOUSE_BUTTON_LEFT:
		_click()


func _turn_head(by: Vector2) -> void:
	if not phase in [Phase.WAKING, Phase.RINGING, Phase.CALL]:
		return
	var turn: float = 0.0022 * sensitivity * tan(deg_to_rad(_camera.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5))
	var limits: Vector4 = LOOK_SITTING if phase == Phase.CALL else LOOK_LYING
	_look.x = clampf(_look.x - by.x * turn, limits.x, limits.y)
	_look.y = clampf(_look.y - by.y * turn, limits.z, limits.w)
	if by.length() > 2.0:
		_turned = true


func _click() -> void:
	match phase:
		Phase.RINGING:
			var on: Interactable = _under_the_dot()
			if on == null:
				return
			if on.kind == "phone":
				_go(Phase.RISING)
			elif on.kind == "lamp":
				_sounds.play_at("bed_lamp_click", on.global_position, -5.0)
		Phase.READING:
			_time = maxf(_time, READING_SECONDS - 0.15)
		Phase.CALL:
			if _hud.is_writing():
				_hud.finish_line()
			else:
				_next_line()


func _under_the_dot() -> Interactable:
	var best: Interactable = null
	var least: float = INF
	for thing: Node in find_children("*", "Node3D", true, false):
		var spot := thing as Interactable
		if spot == null:
			continue
		var score: float = spot.pick_score(_camera.global_position, -_camera.global_basis.z)
		if score >= 0.0 and score < least:
			least = score
			best = spot
	return best


func _point() -> void:
	var on: Interactable = _under_the_dot()
	_hud.set_prompt("" if on == null else "Answer the phone" if on.kind == "phone" else "Turn on the lamp", on != null)


## Held down, the right button looks closer, as in the garage.
func _look_closer(delta: float) -> void:
	var wanted: float = 1.0 if _right_down and phase in [Phase.WAKING, Phase.RINGING, Phase.CALL] else 0.0
	_closer = lerpf(_closer, wanted, 1.0 - exp(-Player.CLOSE_SPEED * delta))
	if absf(_closer - wanted) < 0.002:
		_closer = wanted


# ---------------------------------------------------------------------------
# What it looks like

func _ring_on(delta: float) -> void:
	var rings: bool = false
	if phase == Phase.RINGING:
		rings = fmod(_clock, RING_ROUND) < RING_ON
		if _clock >= TUNE_ROUND * _tunes:
			_tunes += 1
			_ring.play()
	elif phase == Phase.RISING:
		rings = _time < GAP_FROM
		if _time >= GAP_FROM and not _taken:
			_taken = true
			_ring.stop()
			_phone.set("_off", Vector2.ZERO)  # in the dark it is taken from where it had crept to
			_phone.set("_yaw", 0.0)
			_sounds.play_at("bed_take_phone", _phone.global_position, -5.0)
			_show_awake(true)
	if rings != _was_ringing:
		_was_ringing = rings
		_phone.ring(rings)
		if rings:
			_sounds.play_at("bed_buzz", _phone.global_position, -4.0)
	var shines: bool = rings or (phase == Phase.RISING and _time >= GAP_TO) or phase in [Phase.READING, Phase.TO_EAR,
			Phase.CALL, Phase.FROM_EAR] or (phase == Phase.TIME and _time < LIGHT_OUT_AT)
	if phase >= Phase.RISING:
		_phone.set_screen(_clock_text.replace(":", ".") if phase >= Phase.FROM_EAR else _who + "\n" + _clock_text, shines)
	# A display comes on at once and goes out a little slower.
	_lit = move_toward(_lit, 1.0 if shines else 0.0, delta / (0.07 if shines else 0.20))


## Lying down the duvet is over the legs. Up, it has been thrown to the wall.
func _show_awake(up: bool) -> void:
	for pair: Array in [["DuvetOver", not up], ["DuvetAside", up]]:
		var part: Node3D = find_child(str(pair[0]), true, false) as Node3D
		if part != null:
			part.visible = bool(pair[1])


func _show() -> void:
	var open: float = 1.0
	match phase:
		Phase.ASLEEP:
			open = 0.0
		Phase.WAKING:
			open = _keys(_time, [[0.0, 0.0], [0.75, 0.34], [1.15, 0.30], [1.42, 0.04], [1.62, 0.10], [WAKING_SECONDS, 1.0]])
		Phase.LEAVING:
			open = 1.0 - smoothstep(0.0, LEAVING_SECONDS * 0.85, _time)
	_lids.set_shader_parameter("open", open)

	var up: float = 0.0 if phase < Phase.RISING else 1.0
	var spin: float = up
	if phase == Phase.RISING:
		var t: float = _time / RISING_SECONDS
		up = _ease(clampf(t / 0.80, 0.0, 1.0))
		spin = _ease(clampf((t - 0.10) / 0.72, 0.0, 1.0))
	if phase == Phase.RINGING and not _turned:
		var turned: float = _ease(clampf((_time - 0.22) / TURN_SECONDS, 0.0, 1.0))
		_look = _look_from.lerp(Vector2(0.0, ABOVE_THE_PHONE), turned)
	elif phase == Phase.RISING:
		_look = _look_from.lerp(Vector2.ZERO, _ease(clampf(_time / 0.5, 0.0, 1.0)))
	elif phase == Phase.FROM_EAR:
		_look = _look_from.lerp(Vector2.ZERO, _ease(clampf(_time / HAND_SECONDS, 0.0, 1.0)))

	# Up on the elbow first, then the legs over the edge, and the bed gives a little when one lands.
	var eyes: Vector3 = LYING.lerp(SITTING, spin)
	eyes.y = lerpf(LYING.y, SITTING.y, up)
	if phase >= Phase.RISING:
		var since: float = _time if phase == Phase.RISING else RISING_SECONDS + (_time if phase == Phase.READING else 9.0)
		for foot: float in FEET:
			var landed: float = maxf(0.0, since - foot)
			eyes.y -= 0.017 * sin(landed * 12.0) * exp(-landed * 6.0)
	# Nobody lies or sits quite still.
	_awake += get_process_delta_time()
	var breath: float = sin(_awake * 1.55)
	var sway := Vector2(sin(_awake * 0.61 + 1.0), sin(_awake * 0.43)) * spin
	eyes += Vector3(sway.x * 0.0035, breath * lerpf(0.0022, 0.0040, spin), sway.y * 0.0035)

	var to_phone: Vector2 = _angles(_phone_home.origin - LYING)
	var to_phone_up: Vector2 = _angles(_phone_home.origin - eyes)
	var ahead: Vector2 = _angles(SITTING_LOOKS_AT - SITTING)
	var gaze: Vector2 = to_phone
	if phase == Phase.RISING:
		# The eyes stay with the phone, and lift with it once it is in the hand.
		gaze = to_phone_up.lerp(ahead, _ease(clampf((_time - GAP_FROM) / (RISING_SECONDS - GAP_FROM), 0.0, 1.0)))
	elif phase > Phase.RISING:
		gaze = ahead
	var angles: Vector2 = gaze + _look + Vector2(sway.y * 0.003, breath * 0.0022 * spin)
	var roll: float = LYING_ROLL * (1.0 - spin) + (0.05 * sin(PI * spin) if phase == Phase.RISING else 0.0)
	_camera.transform = Transform3D(Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, angles.y) * Basis(Vector3.BACK, roll), eyes)

	var reading: float = 0.0
	match phase:
		Phase.RISING:
			reading = _ease(clampf((_time - GAP_TO) / (RISING_SECONDS - GAP_TO), 0.0, 1.0))
		Phase.READING, Phase.TIME, Phase.LEAVING:
			reading = 1.0
		Phase.TO_EAR:
			reading = 1.0 - _ease(clampf(_time / HAND_SECONDS, 0.0, 1.0))
		Phase.FROM_EAR:
			reading = _ease(clampf(_time / HAND_SECONDS, 0.0, 1.0))
	_camera.fov = lerpf(lerpf(FOV, READING_FOV, reading), Player.CLOSE_FOV, _closer)
	_place_phone(reading)
	_show_light(reading)


## On the table, before the eyes or at the ear.
func _place_phone(reading: float) -> void:
	if phase < Phase.RISING or (phase == Phase.RISING and _time < GAP_FROM):
		_phone.transform = _phone_home
		_phone_from = _phone_home
		return
	# Its display is its +Y and its top end its +Z.
	var facing := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var seen: Transform3D = _camera.transform * Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, -0.10) * facing, BEFORE_THE_EYES)
	if phase == Phase.RISING:
		var t: float = _ease(clampf((_time - GAP_FROM) / (RISING_SECONDS - GAP_FROM), 0.0, 1.0))
		var way: Transform3D = _phone_from.interpolate_with(seen, t)
		way.origin.y += 0.05 * sin(PI * t)
		_phone.transform = way
		return
	var ear: Transform3D = _camera.transform * Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, 0.35) * facing, AT_THE_EAR)
	_phone.transform = ear.interpolate_with(seen, reading)


func _show_light(reading: float) -> void:
	var over: Vector3 = _phone.transform * Vector3(0, 0.085, 0.025)
	var strong: float = LIGHT
	if phase > Phase.RISING or (phase == Phase.RISING and _time >= GAP_TO):
		var beside: Vector3 = _camera.transform * EAR_LIGHT
		if phase != Phase.RISING:
			over = beside.lerp(over, reading)
		strong = lerpf(LIGHT_AT_EAR, LIGHT_READING, reading)
		# At the ear it is never quite still: what it shines on moves a little.
		over += _camera.basis * Vector3(sin(_awake * 1.1) * 0.008, sin(_awake * 1.55 + 0.6) * 0.010, sin(_awake * 0.7) * 0.012) * (1.0 - reading)
		strong *= 1.0 + 0.06 * sin(_awake * 0.9) * (1.0 - reading)
	_light.position = over
	_light.light_energy = strong * _lit
	_light.visible = _lit > 0.002
	environment.ambient_light_energy = NIGHT + BOUNCE * _lit * strong / LIGHT


# ---------------------------------------------------------------------------
# Small things

static func _angles(direction: Vector3) -> Vector2:
	var d: Vector3 = direction.normalized()
	return Vector2(atan2(-d.x, -d.z), asin(d.y))


static func _ease(t: float) -> float:
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func _keys(at: float, keys: Array) -> float:
	for i: int in range(1, keys.size()):
		if at < float(keys[i][0]):
			var from: float = float(keys[i - 1][0])
			return lerpf(float(keys[i - 1][1]), float(keys[i][1]), smoothstep(0.0, 1.0, (at - from) / (float(keys[i][0]) - from)))
	return float(keys[-1][1])


## A sound with one take only, as it is, at its place.
func _once(sound: String, where: Vector3, volume_db: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = load("%s%s.wav" % [SoundBank.FOLDER, sound]) as AudioStream
	player.volume_db = volume_db
	player.unit_size = 2.5
	player.max_distance = 14.0
	add_child(player)
	player.global_position = where
	player.finished.connect(player.queue_free)
	player.play()
