class_name K24View
extends DeviceView
## The second-hand switch on our counter. When it starts its fans come up, all 24 lamps light, and they go out one after the other. While the
## small button on its front is held in they blink, all of them. It is loud: it was made for a room where nobody sits.

const FAN := "res://assets/sounds/k24_fan.wav"
const ALL_FROM := 0.40              ## seconds from the power until all of them are lit
const OUT_FROM := 1.15              ## until the first goes out
const OUT_EACH := 0.065             ## and from one to the next
const STARTS := 2.9                 ## until it answers. TerminalWindow.START is the same
const BLINKS := 2.6                 ## times a second, while the button is held in
const PRESSED := 0.0017             ## metres the button goes in
const UP := 1.9                     ## seconds until the fans are up, and until they stand still
const DOWN := 3.2
const STARTING := 1.14              ## faster while it starts, and then they settle
const FAN_DB := -3.0

var _clock_in: float = -1.0         ## how long ago it began to start, or below 0
var _held_for: float = -1.0         ## how long the button has been held in, or below 0
var _button: Node3D
var _button_out: float = 0.0
var _button_moves: Tween
var _button_middle: Vector3          ## the middle of what is seen of it: its own zero point is the switch's
var _fan: AudioStreamPlayer3D
var _spin: float = 0.0              ## how fast the fans go, 1 when they are up


func _ready() -> void:
	super()
	_button = find_child("Button", true, false) as Node3D
	_button_out = _button.position.z
	_button_middle = (_button as MeshInstance3D).get_aabb().get_center()
	var sound: AudioStreamWAV = (load(FAN) as AudioStreamWAV).duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = int(sound.get_length() * float(sound.mix_rate)) - 1
	_fan = AudioStreamPlayer3D.new()
	_fan.stream = sound
	_fan.unit_size = 2.5
	_fan.max_distance = 16.0
	add_child(_fan)
	_fan.position = Vector3(-0.14, 0.03, -0.18)


## Where the button is seen, in the world.
func button_at() -> Vector3:
	return _button.global_transform * _button_middle


func is_starting() -> bool:
	return _clock_in >= 0.0


## It has power and begins again: told to on its line, or emptied.
func restart() -> void:
	if not _powered:
		return
	_held_for = -1.0
	_clock_in = 0.0
	_spin = minf(_spin, 0.62)
	_show_the_start()


## Somebody has a finger on the button, or lets go of it. It goes in whether it has power or not.
func hold_button(on: bool) -> void:
	if on == (_held_for >= 0.0):
		return
	_held_for = 0.0 if on else -1.0
	if _button_moves != null:
		_button_moves.kill()
	_button_moves = create_tween()
	_button_moves.tween_property(_button, "position:z", _button_out - (PRESSED if on else 0.0), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not on and _clock_in < 0.0:
		_as_it_is()


func _switch_power(on: bool, at_once: bool) -> void:
	if on == _powered:
		return
	super(on, true)
	_clock_in = 0.0 if on and not at_once else -1.0
	if at_once:
		_spin = 1.0 if on else 0.0
	_as_it_is()


## What the state says about the links is shown when it has started, and not while the button is held in.
func _is_waking() -> bool:
	return _clock_in >= 0.0 or (_held_for >= 0.0 and _powered)


func _process(delta: float) -> void:
	super(delta)
	_turn_the_fans(delta)
	if _held_for >= 0.0:
		_held_for += delta
		if _powered:
			_all(fmod(_held_for * BLINKS, 1.0) < 0.5)
	elif _clock_in >= 0.0:
		_clock_in += delta
		_show_the_start()


func _show_the_start() -> void:
	if _clock_in >= STARTS:
		_clock_in = -1.0
		_as_it_is()
		return
	show_front("Led_Sys", fmod(_clock_in * 3.0, 1.0) < 0.5)
	show_front("Led_Mode", _clock_in >= ALL_FROM)
	for i: int in port_names.size():
		_light(_link_leds.get(port_names[i]), _lit_green if _clock_in >= ALL_FROM and _clock_in < OUT_FROM + OUT_EACH * float(i) else null)


func _all(on: bool) -> void:
	for port_name: String in port_names:
		_light(_link_leds.get(port_name), _lit_green if on else null)


func _as_it_is() -> void:
	_light_steady(self)
	_show_links()


## They are heavier than they look: up in two seconds, and longer until they stand still. What is heard follows how fast they go.
func _turn_the_fans(delta: float) -> void:
	var wanted: float = 0.0 if not _powered else STARTING if _clock_in >= 0.0 else 1.0
	_spin = move_toward(_spin, wanted, delta / (UP if wanted > _spin and _spin < 1.0 else DOWN))
	if _spin <= 0.01 or not is_visible_in_tree():
		if _fan.playing:
			_fan.stop()
		return
	_fan.pitch_scale = lerpf(0.30, 1.0, _spin)
	_fan.volume_db = FAN_DB + linear_to_db(pow(minf(_spin, 1.2), 1.8))
	if not _fan.playing:
		_fan.play()
