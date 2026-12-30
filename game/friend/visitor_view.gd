class_name VisitorView
extends Node3D
## Micke, who has come to the garage and cannot stand still. The model has no skeleton: the
## legs, the torso, the head and the arms are separate stiff parts, put together here around
## their own origins. Every movement goes through a spring, so it starts, overshoots a little
## and settles. What he does next, and when, is drawn from his own generator.

const MATERIALS := "res://game/friend/materials/"
## The sound of his voice in the sound bank.
const VOICE := "voice_high"
## The render layer only he is on, for the light below.
const OWN_LAYER := 1 << 18
const PARTS: Array[String] = ["LegL", "LegR", "BootL", "Torso", "Head", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "HandR"]
const LOOK_LIMIT := deg_to_rad(100.0)   # head and shoulders together
const HEAD_LIMIT := deg_to_rad(66.0)
const NOD_LIMIT := deg_to_rad(24.0)
const LEG_LENGTH := 0.87
const STEP := 1.0 / 120.0

enum Act { SHIFT, SERVER, LAPTOP, AROUND, TAP, WATCH, HAND, LISTENER }
const ACT_WEIGHT: Dictionary[Act, float] = {
	Act.SHIFT: 4.0, Act.SERVER: 3.0, Act.LAPTOP: 1.5, Act.AROUND: 1.5,
	Act.TAP: 2.5, Act.WATCH: 2.0, Act.HAND: 2.5, Act.LISTENER: 2.0,
}


## One moving value with weight.
class Spring:
	var value: float = 0.0
	var goal: float = 0.0
	var _speed: float = 0.0
	var _stiffness: float
	var _drag: float

	## `rate` is how fast it answers (turns per second), `damping` below 1 overshoots.
	func _init(rate: float, damping: float, start: float = 0.0) -> void:
		var omega: float = TAU * rate
		_stiffness = omega * omega
		_drag = 2.0 * damping * omega
		value = start
		goal = start

	func step(delta: float) -> void:
		_speed += ((goal - value) * _stiffness - _speed * _drag) * delta
		value += _speed * delta

	func push(speed: float) -> void:
		_speed += speed


## Who he looks at when he talks. Set by the game.
var listener: Node3D
## What he keeps looking at when he does not. Both may be left empty or hidden.
var server: Node3D
var laptop: Node3D

var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _eyes: Vector3 = Vector3(0, 1.8, 0.15)
var _rng := RandomNumberGenerator.new()
var _springs: Array[Spring] = []
var _clock: float = 0.0
var _left_over: float = 0.0

var _talking: float = 0.0        # seconds left of the line he is saying
var _waiting: float = 0.0        # seconds he still looks at the owner for an answer
var _next_beat: float = 0.0      # until the next movement of the hand while he talks
var _next_act: float = 0.4
var _last_act: Act = Act.AROUND
var _side: float = 1.0           # +1 when his weight is on his left leg
var _look_target: Node3D
var _look_away := Vector2(0.3, 0.1)
var _yaw_side: float = 1.0
var _taps_left: int = 0
var _next_tap: float = 0.0
var _tap_down: float = 0.0
var _clicks_left: int = 0
var _next_click: float = 0.0
var _hand_left: float = 0.0      # seconds until the free hand goes back down
var _hang: Quaternion            # turns the forearm from the stopwatch to hanging down
var _hang_hand: Quaternion       # and straightens the wrist on the way

var _sway: Spring
var _lean: Spring
var _roll: Spring
var _twist: Spring
var _yaw: Spring
var _pitch: Spring
var _tilt: Spring
var _toe: Spring
var _arm_out: Spring
var _arm_fwd: Spring
var _elbow: Spring
var _elbow_in: Spring
var _hold: Spring
var _thumb: Spring


func _ready() -> void:
	_rng.seed = 20080212
	for part_name: String in PARTS:
		var part: Node3D = find_child(part_name, true, false) as Node3D
		if part == null:
			push_error("VisitorView: the model needs a part named %s." % part_name)
			set_process(false)
			return
		_parts[part_name] = part
		_rest[part_name] = part.position
	var eyes: Node3D = find_child("Eyes", true, false) as Node3D
	if eyes != null:
		_eyes = eyes.position
	_dress()
	_light_front()
	_sway = _spring(0.75, 0.72, -0.012)
	_lean = _spring(0.8, 0.8)
	_roll = _spring(0.8, 0.65)
	_twist = _spring(0.9, 0.8)
	_yaw = _spring(1.7, 0.78)
	_pitch = _spring(1.8, 0.75)
	_tilt = _spring(1.2, 0.7)
	_toe = _spring(7.0, 0.75)
	_arm_out = _spring(1.3, 0.62)
	_arm_fwd = _spring(1.4, 0.62)
	_elbow = _spring(1.7, 0.58)
	_elbow_in = _spring(1.5, 0.7)
	_hold = _spring(1.2, 0.8, 1.0)
	_thumb = _spring(6.0, 0.7)
	_hang = Quaternion(Vector3(0.158, 0.009, 0.222).normalized(), Vector3(-0.05, -1.0, 0.24).normalized())
	_hang_hand = Quaternion(Vector3(0.92, 0.30, -0.20).normalized(), _hang.inverse() * Vector3(0.04, -1.0, 0.16).normalized())
	_pose()


func _spring(rate: float, damping: float, start: float = 0.0) -> Spring:
	var spring := Spring.new(rate, damping, start)
	_springs.append(spring)
	return spring


## The cloth and skin materials are written by tools/blender/make_micke.py, one per colour.
func _dress() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var from: Material = mesh.mesh.surface_get_material(surface)
			if from == null or not from.resource_name.begins_with("Micke"):
				continue
			var path: String = MATERIALS + from.resource_name + ".tres"
			if ResourceLoader.exists(path):
				mesh.set_surface_override_material(surface, load(path) as Material)


## Every lamp in the garage is at the bench end, so a standing man seen from the door is a
## black cut-out. This is the light the pale walls and the door throw back at him: weak,
## cool, without shadow or shine, and seen by nothing in the room but him.
func _light_front() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	var light := OmniLight3D.new()
	light.name = "WallBounce"
	light.light_color = Color("cfd8dc")
	light.light_energy = 0.55
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.light_cull_mask = OWN_LAYER
	light.shadow_enabled = false
	light.omni_range = 4.5
	light.omni_attenuation = 0.8
	light.position = Vector3(0.7, 1.9, 1.7)
	add_child(light)


## He says something that takes this long: he turns to the owner and his free hand joins in.
func speak(seconds: float) -> void:
	if _talking <= 0.0:
		_next_beat = 0.1
	_talking = seconds
	_waiting = 0.0
	_taps_left = 0
	_clicks_left = 0
	_pitch.push(1.6)


func is_speaking() -> bool:
	return _talking > 0.0


## The same question under the name FriendView uses.
func is_talking() -> bool:
	return is_speaking()


## Where his voice comes from.
func mouth() -> Vector3:
	var head: Node3D = _parts.get("Head") as Node3D
	return head.global_position + Vector3(0, 0.05, 0) if head != null else global_position + Vector3(0, 1.75, 0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	_clock += delta
	if _talking > 0.0:
		_talking -= delta
		if _talking <= 0.0:
			_finish_line()
		else:
			_talk(delta)
	else:
		_waiting = maxf(_waiting - delta, 0.0)
		_fidget(delta)
	_tap(delta)
	_click(delta)
	_aim()
	# Springs are stepped in small even slices, so he moves the same at any frame rate.
	_left_over += delta
	while _left_over >= STEP:
		_left_over -= STEP
		for spring: Spring in _springs:
			spring.step(STEP)
	_pose()


# ---------------------------------------------------------------------------
# What he does

func _talk(delta: float) -> void:
	_look_target = listener
	_lean.goal = 0.055
	_next_beat -= delta
	if _next_beat > 0.0:
		return
	_next_beat = _rng.randf_range(0.28, 0.95)
	var beat: float = _rng.randf()
	if beat < 0.62:
		# The free hand: open, out in front, never twice the same height.
		_arm_fwd.goal = _rng.randf_range(-0.45, -0.12)
		_arm_out.goal = _rng.randf_range(0.04, 0.20)
		_elbow.goal = _rng.randf_range(-1.05, -0.50)
		_elbow_in.goal = _rng.randf_range(-0.10, 0.35)
		_hand_left = _rng.randf_range(0.8, 1.6)
	elif beat < 0.80:
		_pitch.push(_rng.randf_range(1.0, 2.0))
		_tilt.goal = _rng.randf_range(-0.10, 0.10)
	else:
		_shift()


## He has said it. He stands there looking at the owner, waiting for the answer.
func _finish_line() -> void:
	_talking = 0.0
	_waiting = _rng.randf_range(1.6, 2.8)
	_lean.goal = 0.02
	_tilt.goal = 0.07 * (1.0 if _rng.randf() < 0.5 else -1.0)
	_hand_left = 0.35
	_next_act = _rng.randf_range(0.5, 1.1)


func _fidget(delta: float) -> void:
	_hand_left -= delta
	if _hand_left <= 0.0:
		_arm_fwd.goal = 0.0
		_arm_out.goal = 0.0
		_elbow.goal = 0.0
		_elbow_in.goal = 0.0
		_hand_left = 1000.0
	_next_act -= delta
	if _next_act > 0.0:
		return
	# Mostly short gaps, now and then a longer one: a restless man, not a clock.
	_next_act = 0.35 + 2.0 * pow(_rng.randf(), 1.8)
	var act: Act = _choose()
	_last_act = act
	match act:
		Act.SHIFT:
			_shift()
		Act.SERVER:
			_look(server, Vector2(-0.9, 0.5))
		Act.LAPTOP:
			_look(laptop, Vector2(0.5, 0.6))
		Act.AROUND:
			_look(null, Vector2(_rng.randf_range(-1.1, 1.1), _rng.randf_range(-0.22, 0.30)))
		Act.LISTENER:
			_look(listener, Vector2.ZERO)
		Act.TAP:
			if _side < 0.0:
				_taps_left = _rng.randi_range(3, 9)
				_next_tap = 0.0
			else:
				_shift()   # he stands on that foot: get off it first
		Act.WATCH:
			if _hold.goal > 0.5:
				_look(null, Vector2(0.03, 0.42))
				_clicks_left = _rng.randi_range(1, 3)
				_next_click = _rng.randf_range(0.35, 0.6)
				_next_act = maxf(_next_act, 1.1)
			else:
				_hold.goal = 1.0
		Act.HAND:
			_move_hand()


func _choose() -> Act:
	var acts: Array[Act] = []
	var total: float = 0.0
	for act: Act in ACT_WEIGHT:
		# While he waits for an answer he keeps his eyes on the owner.
		var looks: bool = act in [Act.SERVER, Act.LAPTOP, Act.AROUND, Act.WATCH]
		if act == _last_act or (_waiting > 0.0 and looks):
			continue
		acts.append(act)
		total += ACT_WEIGHT[act]
	var pick: float = _rng.randf() * total
	for act: Act in acts:
		pick -= ACT_WEIGHT[act]
		if pick <= 0.0:
			return act
	return acts.back()


## The weight goes over to the other leg, hips first and shoulders the other way.
func _shift() -> void:
	_side = -_side
	_sway.goal = _side * _rng.randf_range(0.018, 0.040)
	_roll.goal = _side * _rng.randf_range(0.015, 0.045)
	_lean.goal = _rng.randf_range(-0.03, 0.04)
	if _side > 0.0:
		_taps_left = 0


func _move_hand() -> void:
	var pick: float = _rng.randf()
	if pick < 0.40:
		# Hand on the hip, elbow out.
		_arm_out.goal = _rng.randf_range(0.46, 0.56)
		_arm_fwd.goal = 0.16
		_elbow.goal = -0.30
		_elbow_in.goal = -1.45
		_hand_left = _rng.randf_range(1.8, 4.5)
	elif pick < 0.75:
		# The hand slaps the thigh, once or twice.
		_arm_fwd.push(-1.2)
		_elbow.push(-5.0)
		_hand_left = _rng.randf_range(0.2, 0.6)
	else:
		# He lets go of the stopwatch, or takes it back.
		_hold.goal = 0.0 if _hold.goal > 0.5 else 1.0


func _look(target: Node3D, otherwise: Vector2) -> void:
	_look_target = target if target != null and target.is_visible_in_tree() else null
	_look_away = otherwise + Vector2(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.04, 0.04))
	_tilt.goal = _rng.randf_range(-0.06, 0.06)


func _tap(delta: float) -> void:
	_tap_down -= delta
	_next_tap -= delta
	if _taps_left > 0 and _next_tap <= 0.0:
		_taps_left -= 1
		_next_tap = _rng.randf_range(0.17, 0.30)
		_tap_down = _next_tap * 0.5
	_toe.goal = -0.17 if _tap_down > 0.0 else 0.0


func _click(delta: float) -> void:
	_next_click -= delta
	if _clicks_left > 0 and _next_click <= 0.0:
		_clicks_left -= 1
		_next_click = _rng.randf_range(0.18, 0.55)
		_thumb.push(2.2)


# ---------------------------------------------------------------------------
# How the parts follow

## Turn eyes, head and shoulders toward what he looks at. Angles are in his own space.
func _aim() -> void:
	var want: Vector2 = _look_away
	if (_talking > 0.0 or _waiting > 0.0) and listener != null:
		_look_target = listener
	if _look_target != null and is_instance_valid(_look_target) and _look_target.is_inside_tree():
		var parent: Node3D = _parts["Head"].get_parent() as Node3D
		var to: Vector3 = parent.global_transform.affine_inverse() * _look_target.global_position - _eyes
		var angle: float = atan2(to.x, to.z)
		# Straight behind him either way round is as good: stay with the side he is on.
		if absf(angle) > deg_to_rad(150.0):
			angle = absf(angle) * _yaw_side
		else:
			_yaw_side = 1.0 if angle >= 0.0 else -1.0
		want = Vector2(angle, -atan2(to.y, Vector2(to.x, to.z).length()))
	var yaw: float = clampf(want.x, -LOOK_LIMIT, LOOK_LIMIT)
	_twist.goal = clampf(yaw * 0.30, -0.55, 0.55)
	_yaw.goal = clampf(yaw - _twist.goal, -HEAD_LIMIT, HEAD_LIMIT)
	_pitch.goal = clampf(want.y - _lean.goal, -NOD_LIMIT, NOD_LIMIT)


func _pose() -> void:
	var breath: float = sin(_clock * 1.9) * 0.006
	var sway: float = _sway.value + sin(_clock * 0.83) * 0.003
	var legs := Basis(Vector3.BACK, -asin(clampf(sway / LEG_LENGTH, -0.2, 0.2)))
	for side: String in ["L", "R"]:
		_parts["Leg" + side].transform = Transform3D(legs, _rest["Leg" + side])
	_parts["BootL"].transform = Transform3D(Basis(Vector3.RIGHT, minf(_toe.value, 0.0)), _rest["BootL"])

	var torso := Transform3D(Basis(Vector3.UP, _twist.value) * Basis(Vector3.RIGHT, _lean.value + breath)
			* Basis(Vector3.BACK, _roll.value), _rest["Torso"] + Vector3(sway, 0, 0))
	_parts["Torso"].transform = torso
	_parts["Head"].transform = _joined(torso, "Torso", "Head", Basis(Vector3.UP, _yaw.value)
			* Basis(Vector3.RIGHT, _pitch.value - breath) * Basis(Vector3.BACK, _tilt.value - _roll.value))

	var upper_l: Transform3D = _joined(torso, "Torso", "UpperArmL",
			Basis(Vector3.BACK, _arm_out.value - _roll.value) * Basis(Vector3.RIGHT, _arm_fwd.value - _lean.value))
	_parts["UpperArmL"].transform = upper_l
	_parts["ForearmL"].transform = _joined(upper_l, "UpperArmL", "ForearmL",
			Basis(Vector3.BACK, _elbow_in.value) * Basis(Vector3.RIGHT, _elbow.value))

	var hang: float = 1.0 - _hold.value
	var upper_r: Transform3D = _joined(torso, "Torso", "UpperArmR",
			Basis(Vector3.BACK, 0.10 * hang) * Basis(Vector3.RIGHT, breath * 2.0))
	_parts["UpperArmR"].transform = upper_r
	var reach: float = clampf(hang, 0.0, 1.05)
	var fore_r: Transform3D = _joined(upper_r, "UpperArmR", "ForearmR", Basis(Quaternion.IDENTITY.slerp(_hang, reach)))
	_parts["ForearmR"].transform = fore_r
	_parts["HandR"].transform = _joined(fore_r, "ForearmR", "HandR",
			Basis(Vector3.RIGHT, _thumb.value) * Basis(Quaternion.IDENTITY.slerp(_hang_hand, reach)))


## Where a part goes that hangs on another one, turned by `turn` in its own joint.
func _joined(parent: Transform3D, parent_name: String, part_name: String, turn: Basis) -> Transform3D:
	return parent * Transform3D(turn, _rest[part_name] - _rest[parent_name])
