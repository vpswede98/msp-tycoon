class_name JockeStandingView
extends Node3D
## Jocke outside the garage in the night, for once on his feet. The model has no skeleton: its
## stiff parts are put together here round their own origins. The hips, the shoulders and the head
## go through springs, so a heavy man starts late, goes a little too far and settles. The arms and
## legs are bent to reach where the hands and feet have to be.
##
## speak(seconds) and is_talking() are the ones of FriendView. set_pushing(true) puts his hands on
## the generator's handles: push_place() is where the generator has to stand for that. Whoever
## moves him while he pushes only moves this node. He takes the steps himself, by the distance.

const PARTS: Array[String] = ["Torso", "Head", "LampGlass", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR",
	"HandL", "HandR", "ThighL", "ThighR", "ShinL", "ShinR", "BootL", "BootR"]
const SIDES: Array[String] = ["L", "R"]
const STEP := 1.0 / 120.0
## The render layer only he is on, for the light below.
const OWN_LAYER := 1 << 17
const LOOK_LIMIT := deg_to_rad(95.0)   ## head and shoulders together
const HEAD_LIMIT := deg_to_rad(62.0)
const NOD_LIMIT := deg_to_rad(26.0)

## The generator's own measures, from tools/blender/make_generator.py.
const GEN_WHEEL := Vector3(0.300, 0.118, 0.0)      ## what it tips round
const GEN_GRIP := Vector3(-0.555, 0.4445, 0.190)   ## the middle of a handle
const GEN_TILT := deg_to_rad(18.0)                 ## how far he lifts that end
const GEN_SLOPE := deg_to_rad(18.0 - 3.9)          ## how the handles then lean, up toward him
const GRIP_AHEAD := 0.45                           ## from his feet to his hands
const STEP_LENGTH := 0.42
const STEP_HEIGHT := 0.055
const TURN_AT := deg_to_rad(38.0)      ## further round than this he turns with his feet, and not only his head
const TURN_IDLE := deg_to_rad(75.0)    ## the same when he only looks up from what he thinks about
const TURN_STEP := deg_to_rad(42.0)    ## the most a foot turns in one step
const TURN_SECONDS := 0.34             ## one such step in the air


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
## What he looks at now and then when he does not: the door, the generator. May be left empty.
var beside: Node3D

## Set before he enters the tree: he is in a warm room, so no lamp, no light from the snow, and his hands are not cold.
var indoors: bool = false

var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _eyes: Vector3
var _grip: Dictionary[String, Vector3] = {}       # what a hand holds, seen from its wrist
var _rng := RandomNumberGenerator.new()
var _springs: Array[Spring] = []
var _clock: float = 0.0
var _left_over: float = 0.0
var _lamp: SpotLight3D
var _lamp_at: Vector3

var _talking: float = 0.0
var _pushing: bool = false
var _next_act: float = 1.2
var _next_beat: float = 0.0
var _look_target: Node3D
var _look_away := Vector2(0.1, 0.12)
var _side: float = 1.0
var _claps_left: int = 0
var _next_clap: float = 0.0
var _hands_left: float = 0.0
var _walked: float = 0.0
var _was_at: Vector3
var _going: float = 0.0          # 1 while he is on his way, and back to 0 when he stands

## He is on his way with something to do, and does not turn round to whoever he talks to.
var at_work: bool = false
var _facing: Spring                    # which way the hips face, in the world. null: he stays as he was put
var _planted: Dictionary[String, float] = {}   # which way each foot points on the floor
var _stepping: String = ""             # the foot that is in the air while he turns
var _step_at: float = 0.0              # how far it has come, 0 to 1
var _step_from: float = 0.0
var _step_to: float = 0.0
var _set_yaw: float = 0.0

var _sway: Spring
var _sink: Spring
var _lean: Spring
var _roll: Spring
var _twist: Spring
var _yaw: Spring
var _pitch: Spring
var _tilt: Spring
var _hold: Spring                # 0 his hands are his own, 1 they are on the handles
var _carry: Spring               # 1 when he has the end of something wide in his hands
var _carry_high: float = 0.86    # how high he holds it
var _meet: Spring                # the gloves in front of the belly
var _part: Spring                # and how far apart they are
var _lift: Spring                # the hand that joins in when he talks
var _swing: Spring


func _ready() -> void:
	_rng.seed = 20080302
	for part_name: String in PARTS:
		var part: Node3D = find_child(part_name, true, false) as Node3D
		if part == null:
			push_error("JockeStandingView: the model needs a part named %s." % part_name)
			set_process(false)
			return
		_parts[part_name] = part
		_rest[part_name] = part.position
	_eyes = _marker("Eyes")
	_lamp_at = _marker("LampLight")
	for side: String in SIDES:
		_grip[side] = _marker("Grip" + side) - _rest["Hand" + side]
	_sway = _spring(0.55, 0.70, 0.016)
	_sink = _spring(0.8, 0.75)
	_lean = _spring(0.65, 0.72)
	_roll = _spring(0.6, 0.62)
	_twist = _spring(0.7, 0.8)
	_yaw = _spring(1.3, 0.80)
	_pitch = _spring(1.4, 0.75)
	_tilt = _spring(1.0, 0.7)
	_hold = _spring(0.95, 0.88)
	_carry = _spring(1.3, 0.85)
	_meet = _spring(1.0, 0.85)
	_part = _spring(2.6, 0.75, 1.0)
	_lift = _spring(1.0, 0.65)
	_swing = _spring(0.8, 0.45)
	_light()
	_was_at = global_position
	if indoors:
		_stand_as_put()
	_pose()


func _marker(marker_name: String) -> Vector3:
	var marker: Node3D = find_child(marker_name, true, false) as Node3D
	return marker.position if marker != null else Vector3.ZERO


func _spring(rate: float, damping: float, start: float = 0.0) -> Spring:
	var spring := Spring.new(rate, damping, start)
	_springs.append(spring)
	return spring


## The lamp on his forehead, and a weak cool light from in front that only he receives, for what
## the snow and the sky give back (see "Characters" in docs/ART_DIRECTION.md).
func _light() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	var sky := OmniLight3D.new()
	sky.name = "SnowBounce"
	sky.light_color = Color("a9bccb") if not indoors else Color("e6dccb")
	sky.light_energy = 0.55 if not indoors else 0.2
	sky.light_specular = 0.0
	sky.light_volumetric_fog_energy = 0.0
	sky.light_indirect_energy = 0.0
	sky.light_cull_mask = OWN_LAYER
	sky.shadow_enabled = false
	sky.omni_range = 4.5
	sky.omni_attenuation = 0.8
	sky.position = Vector3(-0.7, 2.1, 1.8)
	add_child(sky)
	_lamp = SpotLight3D.new()
	_lamp.name = "HeadLampBeam"
	_lamp.light_color = Color("e9f1ee")
	_lamp.light_energy = 1.1
	_lamp.light_volumetric_fog_energy = 0.8
	_lamp.light_cull_mask = 0xFFFFF & ~OWN_LAYER
	_lamp.spot_range = 5.5
	_lamp.spot_angle = 26.0
	_lamp.spot_attenuation = 1.0
	_lamp.spot_angle_attenuation = 0.8
	_lamp.shadow_enabled = true
	_lamp.shadow_blur = 1.2
	_parts["Head"].add_child(_lamp)
	_lamp.position = _lamp_at - _rest["Head"]
	_lamp.rotation = Vector3(deg_to_rad(-24.0), PI, 0)   # down, at what he works with
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("dde6e4")
	glass.emission_enabled = true
	glass.emission = Color("e9f1ee")
	glass.emission_energy_multiplier = 2.6
	(_parts["LampGlass"] as MeshInstance3D).material_override = glass
	if indoors:
		set_lamp(false)
		(_parts["LampGlass"] as MeshInstance3D).visible = false


## The torch on his forehead, on or off.
func set_lamp(on: bool) -> void:
	_lamp.visible = on
	((_parts["LampGlass"] as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled = on


## He says something that takes this long: he turns to the owner, and one hand joins in.
func speak(seconds: float) -> void:
	if _talking <= 0.0:
		_next_beat = 0.25
	_talking = seconds
	_claps_left = 0
	_pitch.push(1.1)


func is_talking() -> bool:
	return _talking > 0.0


## Where his voice comes from.
func mouth() -> Vector3:
	var head: Node3D = _parts.get("Head") as Node3D
	return head.global_position + Vector3(0, 0.05, 0) if head != null else global_position + Vector3(0, 1.6, 0)


## His hands on the generator's handles, his weight behind them, or upright again.
func set_pushing(on: bool) -> void:
	if on == _pushing:
		return
	_pushing = on
	_claps_left = 0
	_meet.goal = 0.0
	_lift.goal = 0.0
	_hold.goal = 1.0 if on else 0.0
	_lean.goal = deg_to_rad(36.0) if on else 0.0
	_sink.goal = 0.072 if on else 0.0
	_sway.goal = 0.0 if on else 0.016 * _side
	_roll.goal = 0.0
	_was_at = global_position


## His hands under the end of something wide in front of his belly, a table top, `high` over the floor.
func set_carrying(on: bool, high: float = 0.86) -> void:
	_carry_high = high
	if on == (_carry.goal > 0.5):
		return
	_carry.goal = 1.0 if on else 0.0
	_claps_left = 0
	_meet.goal = 0.0
	_lift.goal = 0.0
	_lean.goal = -0.05 if on else 0.0
	_sink.goal = 0.018 if on else 0.0
	_was_at = global_position


## He leans on it with his hip, once.
func shove() -> void:
	_lean.push(1.3)
	_sway.push(0.5 * _side)


func is_pushing() -> bool:
	return _pushing


## Where the generator stands while he pushes, seen from him: tipped onto its wheels with the
## handles in his hands. Multiply with his own transform, and blend to it as he takes hold.
func push_place(lifted: float = 1.0) -> Transform3D:
	# The generator's long side is +X. His way forward is +Z.
	var turn := Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3(0, 0, 1), -GEN_TILT * lifted)
	var level := Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3(0, 0, 1), -GEN_TILT)
	var arm: Vector3 = level * (GEN_GRIP - GEN_WHEEL)
	var wheel := Vector3(0, GEN_WHEEL.y, GRIP_AHEAD - arm.z)
	return Transform3D(turn, wheel - turn * GEN_WHEEL)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_was_at = global_position
		return
	delta = minf(delta, 0.1)
	_clock += delta
	if _talking > 0.0:
		_talking = maxf(_talking - delta, 0.0)
		_talk(delta)
	elif not _pushing and _carry.goal < 0.5:
		_idle(delta)
	_clap(delta)
	_turn(delta)
	_aim()
	_walk(delta)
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
	_next_beat -= delta
	if _pushing or _next_beat > 0.0:
		return
	_next_beat = _rng.randf_range(0.7, 1.7)
	# He does not wave. The hand comes up, says its part and drops.
	if _lift.goal > 0.1:
		_lift.goal = 0.0
	elif _rng.randf() < 0.6:
		_lift.goal = _rng.randf_range(0.55, 1.0)
	else:
		_pitch.push(_rng.randf_range(0.6, 1.2))
	if _talking <= 0.4:
		_lift.goal = 0.0


func _idle(delta: float) -> void:
	_lift.goal = 0.0
	_next_act -= delta
	if _next_act > 0.0:
		return
	_next_act = _rng.randf_range(1.6, 4.8)
	var pick: float = _rng.randf()
	if pick < 0.38:
		_shift()
	elif pick < 0.58 and not indoors:
		# It is cold. The gloves are knocked together a few times.
		_meet.goal = 1.0
		_claps_left = _rng.randi_range(3, 5)
		_next_clap = 0.75
		_look(null, Vector2(_rng.randf_range(-0.1, 0.1), 0.25))
		_next_act = 3.8
	elif pick < 0.78:
		_look(beside, Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.0, 0.3)))
	else:
		_look(listener, Vector2(0.0, 0.05))


## A hundred and forty kilos go over to the other leg: down first, then across, then the coat after.
func _shift() -> void:
	_side = -_side
	_sway.goal = _side * _rng.randf_range(0.020, 0.036)
	_roll.goal = -_side * _rng.randf_range(0.010, 0.026)
	_lean.goal = _rng.randf_range(-0.015, 0.025)
	_sink.push(0.09)
	_swing.push(_side * 0.9)


func _clap(delta: float) -> void:
	_next_clap -= delta
	if _claps_left > 0 and _next_clap <= 0.0:
		_claps_left -= 1
		_next_clap = _rng.randf_range(0.40, 0.52)
		_part.goal = 0.0
	elif _part.goal == 0.0 and _next_clap < 0.24:
		_part.goal = 1.0
		if _claps_left == 0:
			_meet.goal = 0.0


func _look(target: Node3D, otherwise: Vector2) -> void:
	_look_target = target if target != null and target.is_visible_in_tree() else null
	_look_away = otherwise
	_tilt.goal = _rng.randf_range(-0.05, 0.05)


## Eyes, head and shoulders toward what he looks at. Angles are in his own space.
func _aim() -> void:
	var want: Vector2 = Vector2(0.0, 0.20) if _pushing else _look_away
	if _look_target != null and is_instance_valid(_look_target) and _look_target.is_inside_tree() and (not _pushing or _talking > 0.0):
		var to: Vector3 = global_transform.affine_inverse() * _look_target.global_position - _eyes
		want = Vector2(atan2(to.x, to.z), -atan2(to.y, Vector2(to.x, to.z).length()))
	var yaw: float = clampf(want.x, -LOOK_LIMIT, LOOK_LIMIT)
	_twist.goal = 0.0 if _pushing else clampf(yaw * 0.25, -0.40, 0.40)
	_yaw.goal = clampf(yaw - _twist.goal, -HEAD_LIMIT, HEAD_LIMIT)
	# Bent over the handles he still looks where he is going.
	_pitch.goal = clampf(want.y - _lean.goal, -NOD_LIMIT if not _pushing else deg_to_rad(-36.0), NOD_LIMIT)


# ---------------------------------------------------------------------------
# Turning round. Outside he stands by his generator and does not.

## Somebody has put him somewhere: both feet point the way he does.
func _stand_as_put() -> void:
	var yaw: float = global_basis.get_euler().y
	_facing = Spring.new(0.55, 0.88, yaw)
	_set_yaw = yaw
	_stepping = ""
	for side: String in SIDES:
		_planted[side] = yaw


## How far round somebody is from the way his hips face.
func _round_to(who: Node3D) -> float:
	var to: Vector3 = who.global_position - global_position
	return angle_difference(_facing.goal, atan2(to.x, to.z))


## The hips go round slowly, and the feet follow one at a time: the one on the inside first. A heavy man
## does not spin on the spot.
func _turn(delta: float) -> void:
	if _facing == null:
		return
	if absf(angle_difference(global_basis.get_euler().y, _set_yaw)) > 0.01:
		_stand_as_put()
	if not at_work and _carry.goal < 0.5 and listener != null and _look_target == listener and Vector2(listener.global_position.x - global_position.x, listener.global_position.z - global_position.z).length() > 0.45:
		var off: float = _round_to(listener)
		if absf(off) > (TURN_AT if _talking > 0.0 else TURN_IDLE):
			_facing.goal += off * 0.92
	# The feet hold the hips back, so he is never wrung further round than a man can be.
	var before: float = _facing.value
	_facing.step(delta * 0.5)
	_facing.step(delta * 0.5)
	for side: String in SIDES:
		if side != _stepping:
			_facing.value = clampf(_facing.value, minf(before, _planted[side] - 0.62), maxf(before, _planted[side] + 0.62))
	if _stepping != "":
		_step_at += delta / TURN_SECONDS
		_planted[_stepping] = lerpf(_step_from, _step_to, smoothstep(0.0, 1.0, minf(_step_at, 1.0)))
		if _step_at >= 1.0:
			_sink.push(0.10)
			_sway.goal = (1.0 if _stepping == "L" else -1.0) * 0.022
			_stepping = ""
	else:
		var way: float = signf(_facing.goal - _facing.value)
		var next: String = "L" if way > 0.0 else "R"
		if absf(_facing.goal - _planted[next]) < absf(_facing.goal - _planted["R" if next == "L" else "L"]) - 0.02:
			next = "R" if next == "L" else "L"
		var left: float = _facing.goal - _planted[next]
		if absf(left) > 0.09:
			_stepping = next
			_step_at = 0.0
			_step_from = _planted[next]
			_step_to = _step_from + clampf(left, -TURN_STEP, TURN_STEP)
			_sway.goal = (-1.0 if next == "L" else 1.0) * 0.030
			_swing.push(signf(left) * 0.5)
	_set_yaw = wrapf(_facing.value, -PI, PI)
	global_basis = Basis(Vector3.UP, _facing.value)


## How far he has been moved, forward or back. The feet follow it, so they never slide.
func _walk(delta: float) -> void:
	var moved: Vector3 = global_position - _was_at
	_was_at = global_position
	var ahead: float = moved.dot(global_basis.z.normalized())
	if _carry.goal > 0.5:
		ahead = Vector2(moved.x, moved.z).length() * (-1.0 if ahead < 0.0 else 1.0)   # sideways is steps too
	if absf(ahead) > 0.5:
		return   # put somewhere else, not walking
	_walked += ahead
	var speed: float = absf(ahead) / maxf(delta, 0.0001)
	_going = move_toward(_going, 1.0 if speed > 0.03 else 0.0, delta / 0.35)


# ---------------------------------------------------------------------------
# How the parts follow

## Where a foot is: x how far ahead of its place, y how high, z how much the heel is up.
func _foot(side: String) -> Vector3:
	var planted: float = (-0.13 if side == "L" else 0.15) * clampf(_hold.value, 0.0, 1.0)
	if _going <= 0.0:
		return Vector3(planted, 0, 0)
	var part: float = fposmod(_walked / (2.0 * STEP_LENGTH) + (0.0 if side == "L" else 0.5), 1.0)
	var stride: Vector3
	if part < 0.5:      # on the ground, left behind as he goes on
		stride = Vector3(STEP_LENGTH * (0.5 - 2.0 * part), 0, maxf(part - 0.38, 0.0) * 2.2)
	else:               # and brought forward
		var air: float = (part - 0.5) * 2.0
		stride = Vector3(STEP_LENGTH * (smoothstep(0.0, 1.0, air) - 0.5), sin(air * PI) * STEP_HEIGHT, 0.26 * (1.0 - air) - 0.16 * sin(air * PI) * air)
	return Vector3(planted, 0, 0).lerp(stride, _going)


func _pose() -> void:
	var breath: float = sin(_clock * 1.55)
	var hold: float = clampf(_hold.value, 0.0, 1.05)
	# Every step carries him over the foot he stands on.
	var gait: float = sin(_walked / (2.0 * STEP_LENGTH) * TAU) * _going
	var bob: float = -absf(cos(_walked / (2.0 * STEP_LENGTH) * TAU)) * 0.014 * _going
	var sway: float = _sway.value + sin(_clock * 0.61) * 0.003 + gait * 0.022
	var hips := Vector3(sway, -_sink.value + bob - absf(_sway.value) * 0.12, -0.100 * hold)

	var torso := Transform3D(Basis(Vector3.UP, _twist.value) * Basis(Vector3.RIGHT, _lean.value - breath * 0.006)
			* Basis(Vector3.BACK, _roll.value - gait * 0.03), _rest["Torso"] + hips)
	# The coat and what is under it fill and empty. Mostly the belly.
	var full := Vector3(1.0 + breath * 0.004, 1.0, 1.0 + breath * 0.009)
	_parts["Torso"].transform = torso.scaled_local(full)
	var head: Transform3D = torso * Transform3D(Basis(Vector3.UP, _yaw.value) * Basis(Vector3.RIGHT, _pitch.value + breath * 0.006)
			* Basis(Vector3.BACK, _tilt.value - _roll.value), _rest["Head"] - _rest["Torso"])
	_parts["Head"].transform = head
	_parts["LampGlass"].transform = head

	for side: String in SIDES:
		var out: float = 1.0 if side == "L" else -1.0
		_leg(side, out, hips, torso)
		_arm(side, out, torso, hold)


func _leg(side: String, out: float, hips: Vector3, torso: Transform3D) -> void:
	var foot: Vector3 = _foot(side)
	var hip: Vector3 = _rest["Thigh" + side] + hips
	var ankle_rest: Vector3 = _rest["Boot" + side]
	# While he turns, a foot stays where it is on the floor until it is lifted.
	var turned := Basis.IDENTITY
	if _facing != null:
		turned = Basis(Vector3.UP, _planted[side] - _facing.value)
		if side == _stepping:
			foot.y += sin(clampf(_step_at, 0.0, 1.0) * PI) * STEP_HEIGHT
	var ankle: Vector3 = turned * ankle_rest + Vector3(0, foot.y, foot.x)
	# The heel comes up round the ball of the foot, 0.13 in front of the ankle.
	ankle += Vector3(0, sin(maxf(foot.z, 0.0)) * 0.13, 0)
	var knee_way: Vector3 = Basis.IDENTITY.slerp(turned, 0.6) * Vector3(out * 0.12, 0, 1.0)
	var knee: Vector3 = _bend(hip, ankle, (_rest["Shin" + side] - _rest["Thigh" + side]).length(),
			(ankle_rest - _rest["Shin" + side]).length(), knee_way)
	_parts["Thigh" + side].transform = Transform3D(_along(_rest["Shin" + side] - _rest["Thigh" + side], knee - hip, Vector3.BACK, knee_way), hip)
	_parts["Shin" + side].transform = Transform3D(_along(ankle_rest - _rest["Shin" + side], ankle - knee, Vector3.BACK, knee_way), knee)
	_parts["Boot" + side].transform = Transform3D(turned * Basis(Vector3.RIGHT, foot.z), ankle)


func _arm(side: String, out: float, torso: Transform3D, hold: float) -> void:
	var shoulder_rest: Vector3 = _rest["UpperArm" + side]
	var elbow_rest: Vector3 = _rest["Forearm" + side]
	var wrist_rest: Vector3 = _rest["Hand" + side]
	var shoulder: Vector3 = torso * (shoulder_rest - _rest["Torso"])
	# Hanging: they go with the body, a little behind it.
	var wrist: Vector3 = torso * (wrist_rest - _rest["Torso"]) + Vector3(_swing.value * 0.05, 0, sin(_clock * 0.61 + out) * 0.004)
	var elbow_way := Vector3(out * 1.0, -0.15, -0.55)
	# In front of the belly, palm to palm.
	var meet: float = clampf(_meet.value, 0.0, 1.0)
	var apart: float = 0.052 + maxf(_part.value, -0.1) * 0.15
	wrist = wrist.lerp(torso * (Vector3(out * apart, 1.205, 0.455) - _rest["Torso"]), meet) + Vector3(out * 0.09, 0, 0.05) * sin(meet * PI)
	# His left hand joins in when he talks.
	if side == "L":
		wrist += Vector3(-0.01, 0.20, 0.27) * _lift.value
		elbow_way.x = lerpf(1.0, 0.5, clampf(_lift.value, 0.0, 1.0))
	# On the handles. The palm comes from outside and the fingers close under.
	var held := Basis(Vector3.RIGHT, GEN_SLOPE)
	var grip_at: Vector3 = push_place() * Vector3(GEN_GRIP.x, GEN_GRIP.y, GEN_GRIP.z * -out)
	var on_handle: Vector3 = Vector3(out * GEN_GRIP.z, grip_at.y, grip_at.z) - held * _grip[side]
	wrist = wrist.lerp(on_handle, hold) + Vector3(out * 0.05, 0.04, 0.0) * sin(clampf(hold, 0.0, 1.0) * PI)
	# Under the end of a table top, the thumbs over its edge.
	var carry: float = clampf(_carry.value, 0.0, 1.05)
	var under := Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	wrist = wrist.lerp(Vector3(out * 0.29, _carry_high - 0.02, 0.47) - under * _grip[side], carry) + Vector3(out * 0.05, 0.0, 0.0) * sin(clampf(carry, 0.0, 1.0) * PI)
	var upper: float = (elbow_rest - shoulder_rest).length()
	var fore: float = (wrist_rest - elbow_rest).length()
	var elbow: Vector3 = _bend(shoulder, wrist, upper, fore, elbow_way)
	_parts["UpperArm" + side].transform = Transform3D(_along(elbow_rest - shoulder_rest, elbow - shoulder, Vector3(out, 0, 0), elbow_way), shoulder)
	var reach: Vector3 = elbow + (wrist - elbow).normalized() * fore
	var fore_turn: Basis = _along(wrist_rest - elbow_rest, reach - elbow, Vector3(out, 0, 0), elbow_way)
	_parts["Forearm" + side].transform = Transform3D(fore_turn, elbow)
	# The hand is a stiff end to the forearm, until it holds something.
	var flat := Basis(Vector3.RIGHT, deg_to_rad(-72.0))
	var turn := Basis(fore_turn.orthonormalized().get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), meet).slerp(held.get_rotation_quaternion(), clampf(hold, 0.0, 1.0))
			.slerp(under.get_rotation_quaternion(), clampf(carry, 0.0, 1.0)))
	_parts["Hand" + side].transform = Transform3D(turn, reach)


## The joint between two stiff bars that have to reach from `a` to `b`, bent toward `way`.
func _bend(a: Vector3, b: Vector3, first: float, second: float, way: Vector3) -> Vector3:
	var line: Vector3 = b - a
	var far: float = clampf(line.length(), absf(first - second) + 0.001, first + second - 0.0005)
	var ahead: Vector3 = line.normalized()
	var side: Vector3 = (way - ahead * way.dot(ahead)).normalized()
	var down: float = (first * first - second * second + far * far) / (2.0 * far)
	return a + ahead * down + side * sqrt(maxf(first * first - down * down, 0.0))


## Turns a bar that was made pointing `was` so that it points `now`, and keeps the side it had
## toward `was_side` toward `now_side`.
func _along(was: Vector3, now: Vector3, was_side: Vector3, now_side: Vector3) -> Basis:
	return _frame(now, now_side) * _frame(was, was_side).inverse()


func _frame(line: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = line.normalized()
	var x: Vector3 = (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
