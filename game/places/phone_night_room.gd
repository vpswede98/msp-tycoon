class_name PhoneNightRoom
extends Node3D
## The night to 21 March, for whoever has the phone. It begins in bed. The room is the one of the power cut (BedroomRoom), and under its window lies the street with
## what happens in it (StreetNight). All of it lies far below the garage.
##
##   var night := PhoneNightRoom.new()
##   night.ask = func(command: NetCommand) -> Dictionary: return host.submit(command)
##   night.read = func() -> Dictionary: return host.get_state()["firm"]["spring"]["phone"]
##   add_child(night)
##   var to_the_end: bool = await night.play()
##
## It decides nothing. Everything the player does is a PhoneNightCommand or a PhoneSayCommand, and what the hour is comes back in the state. It has its own camera, card,
## talk sheet, black and sounds. It begins and ends in black, and begins wherever the state says that the player is. hold(true) stops everything for a page on top of it.
## Nothing here says that there is anything to see outside the window.

signal finished(to_the_end: bool)
signal pause_wanted                 ## Escape was pressed
signal changed                      ## the host took something: time to save

const BEDROOM := "res://game/places/bedroom.tscn"
## The room as it stands over the street. What was +X in it, the window, looks out at +Z.
const ROOM_AT := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0.90, 4.40, 8.60))
const WINDOW := Vector3(1.35, 1.50, -0.10)

const LYING := BedroomRoom.LYING
const LYING_ROLL := 0.15
const STANDING := Vector3(0.22, 1.62, -0.45)
const LOOKS_UP := Vector2(-2.10, 0.74)      ## yaw and pitch in the room, when the eyes open: the ceiling between bed and window, with the window low in the view
const RESTS := Vector2(-1.66, 0.16)         ## and where the head comes to lie after that, with the phone at the lower edge of the view
const BED_YAW := Vector2(-2.75, -0.35)
const BED_PITCH := Vector2(-0.75, 1.15)
const PITCH := Vector2(-1.15, 0.80)
const EYES := 1.62
const WALK := 1.15                          ## m/s in the bedroom, in the dark. Down in the street a little faster
const WALK_STREET := 1.55
const STEP_LONG := 0.62
const DOWN_FROM := Vector3(-0.70, 0.0, 5.1)

## Where the feet can be: rectangles of x and z, and what stands in them, [x, z, how wide].
const IN_THE_ROOM: Array[Rect2] = [Rect2(-0.12, -1.08, 1.13, 2.55)]
const ROOM_THINGS: Array[Vector3] = [Vector3(0.98, 0.92, 0.36)]
const IN_THE_STREET: Array[Rect2] = [Rect2(-1.75, 4.3, 2.60, 9.4), Rect2(-1.95, 13.4, 4.80, 2.7), Rect2(-1.70, 15.9, 6.35, 0.95)]
const STREET_THINGS: Array[Vector3] = [Vector3(0.58, 16.72, 0.28), Vector3(4.26, 16.74, 0.28)]

const FOV := Player.FOV
const LIGHT := BedroomRoom.LIGHT
const LIGHT_AT_EAR := BedroomRoom.LIGHT_AT_EAR
const NIGHT := 0.050
const BOUNCE := 0.035
const NIGHT_COLOUR := Color("8fa9c4")

## The lamp that turns. It shines through the window for a moment on every turn, and the strips of the blind lie across the ceiling as long as it does.
const BEAM := 0.360                         ## its strength. It comes in from below and grazes the ceiling, which gets four tenths of it: two and a half times the light around it
const BEAM_HALF := 9.0                      ## degrees
const BEAM_FOLLOWS := deg_to_rad(8.5)       ## how far to each side of the window it is followed, so that the light goes across the room and not only on and off
const PASSES := deg_to_rad(17.0)
const BEAM_BOUNCE := 0.045
const BEAM_COLOUR := Color("ff8a2a")
const LAMP := 0.040                         ## the street lamp, always there: a warm patch on the wardrobe

const RING_ON := BedroomRoom.RING_ON
const RING_ROUND := BedroomRoom.RING_ROUND
const TUNE_ROUND := BedroomRoom.TUNE_ROUND
const RINGS_FOR := 24.0                     ## seconds. Then whoever it is gives up
const TIME_SHOWN := 4.0
const LAMP_GOES_OUT := 2.6                  ## seconds that the player has been back in the street before the light in the hole goes out
const WHISPER := -15.0
const VOICE := -8.0
const VOICES: Dictionary[String, String] = {"rune": "voice_phone", "homes": "voice_night_nurse", "shop": "voice_lagerlund_phone", "man": "voice_low"}
const TOP := 1.055                          ## of the blind, over the sill
const BLIND_SECONDS := 1.15
const CUP_FOR := 26.0                       ## seconds in the hand
const SECOND_SIP := 13.0

var ask: Callable                           ## gives a command to the host, and gives back its reply
var read: Callable                          ## gives the week as the state has it
var season: Array = []                      ## the materials of the garage's own street
var sensitivity: float = 1.0
var sheet: TalkSheet
var street: StreetNight
var blind_is_up: bool = false

var _its: Dictionary = {}
var _night: Dictionary = {}
var _words: Dictionary = {}
var _at: String = PhoneNight.BED
var _playing: bool = false
var _busy: bool = true                      ## the eyes are shut, or the body is on its way
var _env: Environment
var _camera: Camera3D
var _hud: Hud
var _layer: CanvasLayer
var _lids: ShaderMaterial
var _sounds: SoundBank
var _room: Node3D
var _spots: Dictionary[String, Array] = {}  ## what can be pointed at, for each place
var _phone: MobileView
var _phone_home: Transform3D                ## on the table, as seen from the whole
var _phone_light: OmniLight3D
var _beam: SpotLight3D
var _lamp: SpotLight3D
var _window_yaw: float = 0.0
var _beam_pitch: float = 0.0
var _slats: Node3D
var _slats_home: float = 0.0
var _stack: Node3D
var _tune: AudioStreamPlayer
var _wall: AudioStreamPlayer
var _eyes: Vector3 = LYING
var _turn := LOOKS_UP                       ## yaw and pitch, in the room or in the street
var _roll: float = LYING_ROLL
var _turned: bool = false                   ## by the player, since the eyes opened
var _awake: float = 0.0
var _open_for: float = 0.0                  ## seconds since the eyes opened
var _speed := Vector3.ZERO
var _walked: float = 0.0
var _ear: float = 0.0                       ## 0 on the table or in the pocket, 1 at the ear
var _ear_wanted: float = 0.0
var _lit: float = 0.0
var _ringing: float = -1.0                  ## seconds, or below 0 when it does not ring
var _tunes: int = 0
var _was_on: bool = false
var _time_left: float = 0.0                 ## of the display, when somebody has looked at the time
var _goes_out_in: float = -1.0
var _talks_with: String = ""
var _closer: float = 0.0
var _right_down: bool = false
var _held_until: int = -1
var _cup_for: float = 0.0
var _blind_tween: Tween


func _ready() -> void:
	_words = PhoneWeek.words()
	_build_room()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var paint := ProceduralSkyMaterial.new()
	paint.sun_angle_max = 0.0
	sky.sky_material = paint
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.sky = sky
	street = StreetNight.make(season, paint)
	add_child(street)
	_camera = Camera3D.new()
	_camera.name = "Eyes"
	_camera.near = 0.03
	_camera.far = 140.0
	_camera.fov = FOV
	_camera.environment = _env
	add_child(_camera)
	_build_lights()
	_build_spots()
	_sounds = SoundBank.new()
	add_child(_sounds)
	_tune = AudioStreamPlayer.new()
	_tune.stream = load(SoundBank.FOLDER + "bed_ring.wav") as AudioStream
	add_child(_tune)
	_wall = AudioStreamPlayer.new()
	_wall.stream = StreetNight.round_and_round("digger_idle_wall")
	add_child(_wall)
	_build_screen()
	set_process(false)
	set_process_input(false)


## The whole night, or what is left of it. Comes back when the picture is black: true when it is morning, false when stop() was called.
func play() -> bool:
	_playing = true
	_camera.make_current()
	Pointer.hold()
	_look_up()
	_stand_there(str(_its["at"]))
	_show_hour(true)
	set_process(true)
	set_process_input(true)
	_begin.call_deferred()
	return await finished


func stop() -> void:
	_end(false)


func hold(on: bool) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_layer.visible = not on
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


## Nothing is on its way, and the player can do something.
func is_free() -> bool:
	return _playing and not _busy and not sheet.is_open


func place() -> String:
	return _at


# ---------------------------------------------------------------------------
# Building it

func _build_room() -> void:
	_room = (load(BEDROOM) as PackedScene).instantiate() as Node3D
	_env = (_room.get("environment") as Environment).duplicate() as Environment
	_room.set_script(null)              # here it is only a room
	_room.name = "Room"
	_room.transform = ROOM_AT
	add_child(_room)
	for gone: String in ["Eyes", "NightLight", "NightSky"]:
		var part: Node = _room.get_node(gone)
		_room.remove_child(part)
		part.queue_free()
	_phone = _room.get_node("Phone") as MobileView
	_phone_light = _room.get_node("PhoneLight") as OmniLight3D
	for part: Node3D in [_phone, _phone_light]:
		part.reparent(self, true)       # it goes along down to the street
	_phone_home = _phone.transform
	_phone_light.light_energy = 0.0
	_phone_light.light_cull_mask &= ~StreetNight.OUTSIDE
	_phone_light.shadow_caster_mask &= ~StreetNight.OUTSIDE
	var window: Node3D = _room.find_child("Window", true, false) as Node3D
	var blind: Node3D = (load("res://assets/models/bedroom_blinds.glb") as PackedScene).instantiate() as Node3D
	window.add_child(blind)
	_slats = blind.find_child("Slats", true, false) as Node3D
	_stack = blind.find_child("Stack", true, false) as Node3D
	_slats_home = _slats.position.y
	_stack.visible = false


func _build_lights() -> void:
	var window: Vector3 = ROOM_AT * WINDOW
	_beam = _through_the_window("BeaconInRoom", BEAM_COLOUR, 18.0, BEAM_HALF)
	_beam.spot_angle_attenuation = 0.7
	_beam.position = to_local(street.beacon_position())
	var to: Vector3 = window - _beam.position
	_window_yaw = atan2(-to.x, -to.z)
	_beam_pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_lamp = _through_the_window("StreetLampInRoom", StreetNight.SODIUM, 24.0, 5.0)
	_lamp.light_energy = LAMP
	_lamp.look_at_from_position(to_global(StreetNight.STREET_LAMP), to_global(window), Vector3.UP)


## A light far out in the street, as the room gets it: narrow, so that the shadow of the thinnest strip is still there, and as strong at the bed as at the pane.
func _through_the_window(light_name: String, colour: Color, long: float, half: float) -> SpotLight3D:
	var out := SpotLight3D.new()
	out.name = light_name
	out.light_color = colour
	out.light_energy = 0.0
	out.light_specular = 0.12
	out.spot_attenuation = 0.0
	out.spot_range = long
	out.spot_angle = half
	out.shadow_enabled = true
	out.shadow_bias = 0.012
	out.shadow_normal_bias = 0.4
	out.shadow_blur = 0.6
	out.light_cull_mask = 0xFFFFF & ~StreetNight.OUTSIDE
	out.shadow_caster_mask = 0xFFFFF & ~StreetNight.OUTSIDE
	add_child(out)
	return out


func _build_spots() -> void:
	var phone_spot: Interactable = _phone.get_node("UsePhone") as Interactable
	(_room.find_child("UseLamp", true, false) as Interactable).enabled = false
	_spots[PhoneNight.BED] = [phone_spot, _spot(_room, "sleep", Vector3(-0.98, 0.64, -1.40), 0.20, 1.4), _spot(_room, "sleep", Vector3(-0.80, 0.62, -0.38), 0.34, 2.2),
			_spot(_room, "rise", Vector3(0.36, 0.08, -0.48), 0.34, 2.4), _spot(_room, "rise", WINDOW, 0.42, 3.2)]
	_spots[PhoneNight.UP] = [phone_spot, _spot(_room, "lie_down", Vector3(-0.80, 0.55, -0.55), 0.55, 2.2), _spot(_room, "blind", WINDOW, 0.42, 1.9),
			_spot(_room, "dress", Vector3(0.98, 0.68, 0.92), 0.34, 2.2)]
	# All of the bed is the bed, from the pillow to the foot of it, for somebody who looks for it in the dark.
	var bed: Interactable = _spots[PhoneNight.UP][1]
	bed.rest_box = AABB(Vector3(-0.55, -0.55, -1.19), Vector3(1.05, 0.65, 2.02))
	bed.rest_radius = 0.06
	_spots[PhoneNight.STREET] = [_spot(self, "man", StreetNight.MAN + Vector3(0, 1.62, 0), 0.34, 2.7), _spot(self, "wait", Vector3(4.22, 0.42, 17.28), 0.30, 2.3),
			_spot(self, "home", Vector3(0.0, 1.1, 3.25), 0.9, 2.8)]


func _spot(parent: Node, kind: String, at: Vector3, radius: float, reach: float) -> Interactable:
	var spot := Interactable.new()
	spot.kind = kind
	spot.radius = radius
	spot.reach = reach
	spot.position = at
	parent.add_child(spot)
	return spot


func _build_screen() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 0
	add_child(_layer)
	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lids = ShaderMaterial.new()
	_lids.shader = load("res://game/places/eyelids.gdshader") as Shader
	_lids.set_shader_parameter("open", 0.0)
	black.material = _lids
	_layer.add_child(black)
	_hud = Hud.new()
	_layer.add_child(_hud)
	_hud.set_dot(false)
	sheet = TalkSheet.new()
	_layer.add_child(sheet)
	sheet.line_chosen.connect(_on_line)
	sheet.spoke.connect(func(_who: String) -> void: _sounds.play(VOICES.get(_talks_with, "voice_phone"), VOICE if _talks_with == PhoneNight.MAN else WHISPER))
	sheet.closed.connect(_on_talk_closed)


# ---------------------------------------------------------------------------
# What the host knows

func _look_up() -> void:
	_its = read.call()
	_night = _its.get("night", _night)


## Asks the host for one of the things that are done. The state is read again, and is shown by whoever asked.
func _do(what: String) -> Dictionary:
	var reply: Dictionary = ask.call(PhoneNightCommand.new(what))
	_look_up()
	if bool(reply["ok"]):
		changed.emit()
	else:
		_hud.say(str(reply["text"]), 4.0)
	return reply


## The card, the telephone and the street, after something was done.
func _show_all(at_once: bool) -> void:
	_hud.set_step(str(_night["task"]), str(_night["where"]), "")
	_show_hour(at_once)
	if str(_its["rings"]) == "":
		_stop_ringing()
	elif _ringing < 0.0:
		_ringing = 0.0
		_tunes = 0


## The light in the hole goes out before the eyes of whoever stands there, and not while they are shut.
func _show_hour(at_once: bool) -> void:
	var is_mended: bool = bool(_night["digging"]) and not bool(_night["dark"])
	if is_mended and _at == PhoneNight.STREET and street.digging and not street.mended:
		if _goes_out_in < 0.0:
			_goes_out_in = LAMP_GOES_OUT
		return
	_goes_out_in = -1.0
	street.show_hour(int(_night["minutes"]), bool(_night["digging"]), is_mended, at_once)
	_hear()


func _hear() -> void:
	var inside: bool = _at != PhoneNight.STREET
	street.heard_from_inside(inside)
	var runs: bool = inside and street.digging and not street.mended
	if runs != _wall.playing:
		_wall.playing = runs
	_wall.volume_db = -11.0 if _at == PhoneNight.UP else -14.0


# ---------------------------------------------------------------------------
# From one place to another

func _stand_there(where: String) -> void:
	_at = where
	_room.visible = where != PhoneNight.STREET
	_lamp.visible = _room.visible
	street.show_house(where == PhoneNight.STREET)
	_speed = Vector3.ZERO
	_turned = false
	_show_duvet(where != PhoneNight.BED)
	match where:
		PhoneNight.BED:
			_eyes = LYING
			_turn = LOOKS_UP
			_roll = LYING_ROLL
		PhoneNight.UP:
			_eyes = STANDING
			_turn = Vector2(-1.75, -0.05)
			_roll = 0.0
		PhoneNight.STREET:
			_eyes = DOWN_FROM + Vector3(0, EYES + _ground(DOWN_FROM.z), 0)
			_turn = Vector2(PI + 0.16, -0.06)
			_roll = 0.0
	if where == PhoneNight.STREET:
		_sounds.stop_loop("bed_house", 0.4)
	else:
		_sounds.start_loop("bed_house", -8.0, 1.0)
	_hear()


func _begin() -> void:
	_show_all(true)
	if _at == PhoneNight.BED:
		await _wait(1.1)
	await _open_eyes(2.6 if _at == PhoneNight.BED else 1.2)
	_busy = false
	if not (_its["talk"] as Dictionary).is_empty():
		_show_talk(_night["says"] as Array, "", false)  # it was saved in the middle of it


func _sleep() -> void:
	_busy = true
	await _shut_eyes(1.3)
	if bool(_night["over"]):
		_end(true)
		return
	_do(PhoneNight.WAIT)
	if bool(_night["over"]) and str(_its["rings"]) == "":
		_end(true)                         # nobody called any more, so there is nothing to open them for
		return
	_stand_there(PhoneNight.BED)
	await _wait(1.2)
	_show_all(true)
	await _wait(1.0)
	await _open_eyes(2.6)
	_busy = false


func _rise() -> void:
	_busy = true
	if bool(_do(PhoneNight.RISE)["ok"]):
		_sounds.play("bed_sheets", -9.0)
		_play_once("bed_sit_up", -8.0)
		await _move_body(STANDING, Vector2(-1.75, -0.12), 0.0, 1.9, true)
		_at = PhoneNight.UP
		_show_all(false)
	_busy = false


func _lie_down() -> void:
	_busy = true
	if bool(_do(PhoneNight.LIE_DOWN)["ok"]):
		_sounds.play("bed_sheets", -9.0)
		await _move_body(LYING, RESTS, LYING_ROLL, 1.7, false)
		_at = PhoneNight.BED
		_turned = true
		_show_all(false)
	_busy = false


## Up on the elbow, the legs over the edge and up, or the other way.
func _move_body(to: Vector3, turn_to: Vector2, roll_to: float, seconds: float, up: bool) -> void:
	var from: Vector3 = _eyes
	var turn_from: Vector2 = _turn
	var roll_from: float = _roll
	var sits: Vector3 = BedroomRoom.SITTING
	turn_to.x = turn_from.x + wrapf(turn_to.x - turn_from.x, -PI, PI)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		_eyes = from.lerp(sits, smoothstep(0.0, 0.55, t)).lerp(to, smoothstep(0.45, 1.0, t))
		_turn = turn_from.lerp(turn_to, smoothstep(0.1, 0.9, t))
		_roll = lerpf(roll_from, roll_to, smoothstep(0.0, 0.55, t))
		if t > 0.4:
			_show_duvet(up), 0.0, 1.0, seconds)
	await tween.finished


func _dress() -> void:
	_busy = true
	await _shut_eyes(0.7)
	if bool(_do(PhoneNight.GO_DOWN)["ok"]):
		_sounds.play("get_dressed", -6.0)
		await _wait(3.0)
		_stand_there(PhoneNight.STREET)
		_show_all(true)
	await _open_eyes(1.1)
	_busy = false


func _go_home() -> void:
	_busy = true
	await _shut_eyes(0.7)
	if bool(_do(PhoneNight.GO_UP)["ok"]):
		if _cup_for > 0.0:
			_put_cup_down()
		_sounds.play("get_dressed", -9.0)
		await _wait(2.6)
		_stand_there(PhoneNight.UP)
		_show_all(true)
	await _open_eyes(1.1)
	_busy = false


func _stay() -> void:
	_busy = true
	await _shut_eyes(1.0)
	_do(PhoneNight.WAIT)
	await _wait(1.4)
	_show_all(false)
	await _open_eyes(1.2)
	_busy = false


func _move_blind() -> void:
	blind_is_up = not blind_is_up
	_sounds.play("blind_up" if blind_is_up else "blind_down", -7.0)
	if _blind_tween != null:
		_blind_tween.kill()
	_slats.visible = true
	_stack.visible = false
	_blind_tween = create_tween()
	_blind_tween.tween_method(_draw_blind, _slats.scale.y, 0.10 if blind_is_up else 1.0, BLIND_SECONDS * (1.0 if blind_is_up else 0.7)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blind_tween.tween_callback(func() -> void:
		_slats.visible = not blind_is_up
		_stack.visible = blind_is_up)


## The strips come up from below, one on the other, and the uppermost never moves.
func _draw_blind(down: float) -> void:
	_slats.scale.y = down
	_slats.position.y = _slats_home + TOP * (1.0 - down)


func _show_duvet(aside: bool) -> void:
	(_room.find_child("DuvetOver", true, false) as Node3D).visible = not aside
	(_room.find_child("DuvetAside", true, false) as Node3D).visible = aside


func _shut_eyes(seconds: float) -> void:
	_hud.set_prompt("", false)
	_hud.set_dot(false)
	await _lid(0.0, seconds)


func _open_eyes(seconds: float) -> void:
	_open_for = 0.0
	await _lid(1.0, seconds)
	_hud.set_dot(true)


func _lid(to: float, seconds: float) -> void:
	var from: float = float(_lids.get_shader_parameter("open"))
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void: _lids.set_shader_parameter("open", t), from, to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


## Of its own time: while the pause menu lies on top nothing goes on.
func _wait(seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(seconds)
	await tween.finished


func _end(to_the_end: bool) -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	set_process_input(false)
	_stop_ringing()
	_wall.stop()
	_hud.set_prompt("", false)
	_hud.set_dot(false)
	_lids.set_shader_parameter("open", 0.0)
	finished.emit(to_the_end)


# ---------------------------------------------------------------------------
# The telephone, and the man

func _use_phone() -> void:
	if str(_its["rings"]) != "":
		_stop_ringing()
		_speak_up(PhoneNight.ANSWER, "bed_take_phone" if _at != PhoneNight.STREET else "phone_pick_up")
	elif bool(_night["can_back"]):
		_speak_up(PhoneNight.BACK, "phone_pick_up")
	else:
		_time_left = TIME_SHOWN
		_sounds.play("bed_lamp_click", -18.0)


func _speak_up(what: String, sound: String) -> void:
	var reply: Dictionary = _do(what)
	if bool(reply["ok"]):
		_sounds.play(sound, -10.0)
		_show_talk(reply["says"] as Array, "", false)
	else:
		_show_all(false)


func _talk_to_man() -> void:
	var reply: Dictionary = _do(PhoneNight.MAN)
	if not bool(reply["ok"]):
		return
	_turn_to(street.man.face())
	street.talks(true, _camera)
	_show_talk(reply["says"] as Array, "", false)


## "over" is when they have hung up, or he has gone back to what he does: then there is only leaving.
func _show_talk(says: Array, you: String, over: bool) -> void:
	if not says.is_empty():
		_talks_with = str(says[0]["who"])
	var is_phone: bool = _talks_with != PhoneNight.MAN
	_ear_wanted = 1.0 if is_phone else 0.0
	_hud.set_step(str(_night["task"]), str(_night["where"]), "")
	_hud.set_prompt("", false)
	_hud.set_dot(false)
	Pointer.let_go()
	var choices: Array = []
	if not over:
		for one: Dictionary in _night["choices"]:
			choices.append({"id": one["id"], "text": one["say"], "last": str(one["id"]) in ["bye", "night"]})
	sheet.show_talk({"who": str(_words["names"][_talks_with]["called"]), "lines": says.map(func(one: Dictionary) -> String: return str(one["text"])), "choices": choices, "you": you,
			"phone": is_phone, "early": is_phone and not choices.is_empty()})


func _on_line(id: String) -> void:
	var you: String = ""
	for one: Dictionary in _night["choices"]:
		if str(one["id"]) == id:
			you = str(one["say"])
	var reply: Dictionary = ask.call(PhoneSayCommand.new(id))
	_look_up()
	if not bool(reply["ok"]):
		sheet.show_result(reply)
		return
	changed.emit()
	if id == "coffee" and _talks_with == PhoneNight.MAN:
		_take_cup()
	_show_talk(reply["says"] as Array, you, bool(reply["over"]))
	_hud.set_step(str(_night["task"]), str(_night["where"]), "")


func _on_talk_closed() -> void:
	if not _playing:
		return
	if not (_its["talk"] as Dictionary).is_empty():
		_do(PhoneNight.HANG_UP)
	if _talks_with == PhoneNight.MAN:
		street.talks(false, null)
	else:
		_sounds.play("phone_hang_up", -14.0)
	_talks_with = ""
	_ear_wanted = 0.0
	Pointer.hold()
	_hud.set_dot(true)
	_held_until = Engine.get_process_frames()
	_show_all(false)


func _take_cup() -> void:
	_sounds.play("coffee_sip", -8.0)
	_cup_for = CUP_FOR
	street.cup.reparent(_camera, false)
	street.cup.transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.10), Vector3(0.150, -0.185, -0.330))
	street.hold_cup(true)


func _put_cup_down() -> void:
	_cup_for = 0.0
	street.put_cup_back()


func _turn_to(point: Vector3) -> void:
	var to: Vector3 = point - _camera.global_position
	var yaw: float = _turn.x + wrapf(atan2(-to.x, -to.z) - _turn.x, -PI, PI)
	var pitch: float = clampf(atan2(to.y, Vector2(to.x, to.z).length()) - 0.12, PITCH.x, PITCH.y)
	var tween: Tween = create_tween()
	tween.tween_property(self, "_turn", Vector2(yaw, pitch), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_ringing() -> void:
	_ringing = -1.0
	_tune.stop()
	if _was_on:
		_was_on = false
		_phone.ring(false)


# ---------------------------------------------------------------------------
# The hands on the mouse and the keyboard

func _input(event: InputEvent) -> void:
	if sheet.is_open:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if Pointer.is_held() and not _busy:
			_turn_head(motion.relative)
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null:
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE and Engine.get_process_frames() > _held_until + 1:
				pause_wanted.emit()
			elif key.physical_keycode == KEY_F and is_free():
				_use_phone()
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
	elif button.button_index == MOUSE_BUTTON_LEFT and is_free():
		var on: Interactable = _under_the_dot()
		if on != null:
			use(on.kind)


## What a click on it does.
func use(kind: String) -> void:
	match kind:
		"phone":
			_use_phone()
		"sleep":
			_sleep()
		"rise":
			_rise()
		"lie_down":
			_lie_down()
		"blind":
			_move_blind()
		"dress":
			_dress()
		"man":
			_talk_to_man()
		"wait":
			_stay()
		"home":
			_go_home()


func _turn_head(by: Vector2) -> void:
	_turn -= by * 0.0022 * sensitivity * tan(deg_to_rad(_camera.fov * 0.5)) / tan(deg_to_rad(FOV * 0.5))
	if _at == PhoneNight.BED:
		_turn = Vector2(clampf(_turn.x, BED_YAW.x, BED_YAW.y), clampf(_turn.y, BED_PITCH.x, BED_PITCH.y))
	else:
		_turn.y = clampf(_turn.y, PITCH.x, PITCH.y)
	if by.length() > 2.0:
		_turned = true


func _under_the_dot() -> Interactable:
	var best: Interactable = null
	var least: float = INF
	for spot: Interactable in _spots[_at]:
		var score: float = spot.pick_score(_camera.global_position, -_camera.global_basis.z)
		if score >= 0.0 and score < least and _is_there(spot.kind):
			least = score
			best = spot
	# Nobody who lies on a pillow can look at it. Up at the ceiling, or anywhere else where there is nothing, one shuts one's eyes.
	if best == null and _at == PhoneNight.BED and str(_its["rings"]) == "":
		return _spots[_at][1]
	return best


func _is_there(kind: String) -> bool:
	match kind:
		"man":
			return street.man.visible
		"wait":
			return street.digging and not bool(_night["over"])
	return true


func prompt_for(kind: String) -> String:
	var words: Dictionary = _words["do"]
	match kind:
		"phone":
			return str(words["answer"]) if str(_its["rings"]) != "" else str(_night["back"]) if bool(_night["can_back"]) else str(words["time"])
		"sleep":
			return str(_words["line"]["wait_bed"])
		"wait":
			return str(_words["line"]["wait_street"])
		"blind":
			return str(words["blind_down" if blind_is_up else "blind_up"])
		"man":
			return str(words["man_after" if street.mended else "man"])
	return str(words[kind])


# ---------------------------------------------------------------------------
# From one frame to the next

func _process(delta: float) -> void:
	_awake += delta
	_open_for += delta
	(_spots[PhoneNight.STREET][0] as Interactable).global_position = street.man.face()
	if is_free():
		_walk(delta)
		var on: Interactable = _under_the_dot()
		_hud.set_prompt(prompt_for(on.kind) if on != null else "", on != null)
		_settle_head(delta)
	_ring_on(delta)
	_put_out_the_lamp(delta)
	_drink(delta)
	_closer = lerpf(_closer, 1.0 if _right_down and is_free() else 0.0, 1.0 - exp(-Player.CLOSE_SPEED * delta))
	_time_left = maxf(0.0, _time_left - delta)
	_ear = move_toward(_ear, _ear_wanted, delta / 0.6)
	_show_eyes()
	_show_phone(delta)
	_show_beam()


## Whoever wakes sees the ceiling. After a while the head comes to rest on the pillow, unless the player has turned it.
func _settle_head(delta: float) -> void:
	if _at == PhoneNight.BED and not _turned and _open_for > 4.0:
		_turn = _turn.lerp(RESTS, 1.0 - exp(-1.1 * delta))


func _put_out_the_lamp(delta: float) -> void:
	if _goes_out_in <= 0.0 or not is_free():
		return
	_goes_out_in -= delta
	if _goes_out_in <= 0.0:
		_goes_out_in = -1.0
		street.show_hour(int(_night["minutes"]), true, true, false)
		_hear()


func _drink(delta: float) -> void:
	if _cup_for <= 0.0 or sheet.is_open:
		return
	var before: float = _cup_for
	_cup_for -= delta
	if before > SECOND_SIP and _cup_for <= SECOND_SIP:
		_sounds.play("coffee_sip", -9.0)
	if _cup_for <= 0.0:
		_put_cup_down()


func _walk(delta: float) -> void:
	if _at == PhoneNight.BED:
		return
	var along := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		along += Vector3.FORWARD
	if Input.is_physical_key_pressed(KEY_S):
		along += Vector3.BACK
	if Input.is_physical_key_pressed(KEY_A):
		along += Vector3.LEFT
	if Input.is_physical_key_pressed(KEY_D):
		along += Vector3.RIGHT
	var outside: bool = _at == PhoneNight.STREET
	var wish: Vector3 = (Basis(Vector3.UP, _turn.x) * along).normalized() * (WALK_STREET if outside else WALK)
	_speed = _speed.move_toward(wish, (Player.ACCEL if wish != Vector3.ZERO else Player.BRAKE) * delta)
	var before: Vector3 = _eyes
	for step: Vector3 in [Vector3(_speed.x * delta, 0, 0), Vector3(0, 0, _speed.z * delta)]:
		if step != Vector3.ZERO and _is_room_at(_eyes + step):
			_eyes += step
	_eyes.y = EYES + (_ground(_eyes.z) if outside else 0.0)
	_walked += Vector2(_eyes.x - before.x, _eyes.z - before.z).length()
	if _walked > STEP_LONG:
		_walked = 0.0
		_sounds.play("yard_step" if outside else "carpet_step", -13.0 if outside else -20.0)


func _is_room_at(at: Vector3) -> bool:
	var outside: bool = _at == PhoneNight.STREET
	var flat := Vector2(at.x, at.z)
	var now := Vector2(_eyes.x, _eyes.z)
	var areas: Array[Rect2] = IN_THE_STREET if outside else IN_THE_ROOM
	if not areas.any(func(area: Rect2) -> bool: return area.has_point(flat)):
		return false
	var things: Array[Vector3] = []
	things.append_array(STREET_THINGS if outside else ROOM_THINGS)
	if outside and street.digging:
		for one: StreetMan in [street.man, street.mate]:
			if one.position.y > -0.5:
				things.append(Vector3(one.position.x, one.position.z, 0.48))
	for thing: Vector3 in things:
		var middle := Vector2(thing.x, thing.y)
		if flat.distance_to(middle) < thing.z and flat.distance_to(middle) < now.distance_to(middle):
			return false     # nobody gets caught in something: away from it is always possible
	return true


static func _ground(z: float) -> float:
	return lerpf(-0.030, -0.090, smoothstep(14.5, 16.3, z))


func _show_eyes() -> void:
	var breath: float = sin(_awake * 1.5)
	var up: float = 0.0 if _at == PhoneNight.BED else 1.0
	var bob: float = sin(_walked / STEP_LONG * PI) * 0.014 * clampf(_speed.length(), 0.0, 1.0)
	var eyes: Vector3 = _eyes + Vector3(0, breath * lerpf(0.0022, 0.0040, up) - bob, 0) + Vector3(sin(_awake * 0.61 + 1.0), 0, sin(_awake * 0.43)) * 0.003 * up
	var frame: Transform3D = Transform3D.IDENTITY if _at == PhoneNight.STREET else ROOM_AT
	_camera.transform = frame * Transform3D(Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, _turn.y) * Basis(Vector3.BACK, _roll), eyes)
	_camera.fov = lerpf(FOV, Player.CLOSE_FOV, _closer)


## It rings and is quiet by turns. On the table it is heard in the wood, in a pocket through the cloth.
func _ring_on(delta: float) -> void:
	if _ringing < 0.0:
		return
	_ringing += delta
	var pocket: bool = _at == PhoneNight.STREET
	if _ringing >= TUNE_ROUND * _tunes:
		_tunes += 1
		_tune.volume_db = -19.0 if pocket else -11.0
		_tune.play()
	var on: bool = fmod(_ringing, RING_ROUND) < RING_ON
	if on != _was_on:
		_was_on = on
		_phone.ring(on and not pocket)
		if on:
			_sounds.play("bed_buzz", -20.0 if pocket else -9.0)
	if _ringing > RINGS_FOR and is_free():
		_stop_ringing()
		_do(PhoneNight.LET_RING)
		_show_all(false)


func _show_phone(delta: float) -> void:
	var clock: String = str(_night["clock"])
	var caller: String = str(_night["caller"])
	var calls: bool = caller != "" and (_ringing >= 0.0 or _ear_wanted > 0.0)
	var shines: bool = _was_on or _ear_wanted > 0.0 or _time_left > 0.0
	_phone.set_screen(caller + "\n" + clock if calls else clock.replace(":", "."), shines)
	_lit = move_toward(_lit, 1.0 if shines else 0.0, delta / (0.07 if shines else 0.20))
	var pocket: bool = _at == PhoneNight.STREET
	var looks: bool = pocket and _time_left > 0.0 and _ear_wanted <= 0.0
	_phone.visible = not pocket or _ear > 0.02 or looks
	# Its display is its +Y and its top end its +Z.
	var facing := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var ear: Transform3D = _camera.transform * Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, 0.35) * facing, BedroomRoom.AT_THE_EAR)
	var rest: Transform3D = _phone_home
	if looks:
		rest = _camera.transform * Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, -0.10) * facing, BedroomRoom.BEFORE_THE_EYES)
	elif pocket:
		rest = _camera.transform * Transform3D(facing, Vector3(0.20, -0.42, -0.10))
	_phone.transform = rest.interpolate_with(ear, smoothstep(0.0, 1.0, _ear))
	_phone_light.position = (_phone.transform * Vector3(0, 0.085, 0.025)).lerp(_camera.transform * BedroomRoom.EAR_LIGHT, _ear)
	_phone_light.light_energy = lerpf(LIGHT, LIGHT_AT_EAR, _ear) * _lit
	_phone_light.visible = _lit > 0.002 and not pocket


## How much of the lamp out there looks in through the window just now, 0 to 1.
func beam_now() -> float:
	if not _room.visible or not street.digging or street.mended:
		return 0.0
	return exp(-pow(angle_difference(street.angle, _window_yaw) / PASSES, 2.0))


func _show_beam() -> void:
	var now: float = beam_now()
	_beam.visible = now > 0.01
	_beam.light_energy = BEAM * now
	_beam.rotation = Vector3(_beam_pitch, _window_yaw + clampf(angle_difference(_window_yaw, street.angle), -BEAM_FOLLOWS, BEAM_FOLLOWS), 0)
	# What the ceiling throws back goes round the whole room, as the light of the telephone does.
	var phone_light: float = BOUNCE * _lit if _phone_light.visible else 0.0
	var orange: float = BEAM_BOUNCE * now
	var whole: float = NIGHT + phone_light + orange + 0.10 * street.dawn()
	_env.ambient_light_energy = whole
	_env.ambient_light_color = NIGHT_COLOUR.lerp(BEAM_COLOUR, 0.8 * orange / whole)


func _play_once(sound: String, volume_db: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = load("%s%s.wav" % [SoundBank.FOLDER, sound]) as AudioStream
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
