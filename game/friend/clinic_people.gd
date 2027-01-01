class_name ClinicPeople
extends Node3D
## Somebody at the clinic: Birgitta at her desk, Eva on her feet, or Zeb with his laptop. Set
## `who` before the node enters the tree; it brings its own model.
##
## The models have no skeleton: stiff parts are put together here round their own origins. All
## movement goes through springs, so it starts late, goes a little too far and settles, and what
## somebody does next, and when, comes from their own generator.
##
## Birgitta and Zeb sit: put the node on the floor under the centre of a seat 0.45 high. The edge of
## Birgitta's desk is 0.27 in front of that and its top at 0.72; notebook_spot() is where her notebook
## lies. Everybody faces +Z.

enum Who { BIRGITTA, EVA, ZEB, GITTAN, ROLF, AGNETA, PUPIL, MALIN, KENT_OVE, DRAGAN, MARITA, MOA, LINUS, SARA, JOSEF, ERIK, ALI, TEACHER, BARBRO, MARJA, MARJA_SITS, MALIN_SITS, KENT_OVE_SITS, DRAGAN_SITS, MARITA_SITS, MANAGER, NURSE, ELECTRICIAN, AUNT, SIXTEN, SIXTEN_SITS, TOMAS, TOMAS_SITS, NEPHEW, POLISHER }

const MODELS: Dictionary[Who, String] = {
	Who.BIRGITTA: "res://assets/models/birgitta.glb",
	Who.EVA: "res://assets/models/eva.glb",
	Who.ZEB: "res://assets/models/zeb.glb",
	Who.GITTAN: "res://assets/models/gittan.glb",
	Who.ROLF: "res://assets/models/sawmill_owner.glb",
	Who.AGNETA: "res://assets/models/agneta.glb",
	Who.PUPIL: "res://assets/models/pupil.glb",
	Who.MALIN: "res://assets/models/malin.glb",
	Who.KENT_OVE: "res://assets/models/kent_ove.glb",
	Who.DRAGAN: "res://assets/models/dragan.glb",
	Who.MARITA: "res://assets/models/marita.glb",
	Who.MOA: "res://assets/models/pupil_moa.glb",
	Who.LINUS: "res://assets/models/pupil_linus.glb",
	Who.SARA: "res://assets/models/pupil_sara.glb",
	Who.JOSEF: "res://assets/models/pupil_josef.glb",
	Who.ERIK: "res://assets/models/pupil_erik.glb",
	Who.ALI: "res://assets/models/pupil_ali.glb",
	Who.TEACHER: "res://assets/models/school_teacher.glb",
	Who.BARBRO: "res://assets/models/barbro.glb",
	Who.MARJA: "res://assets/models/marja_standing.glb",
	Who.MARJA_SITS: "res://assets/models/marja_sitting.glb",
	Who.MALIN_SITS: "res://assets/models/malin_sitting.glb",
	Who.KENT_OVE_SITS: "res://assets/models/kent_ove_sitting.glb",
	Who.DRAGAN_SITS: "res://assets/models/dragan_sitting.glb",
	Who.MARITA_SITS: "res://assets/models/marita_sitting.glb",
	Who.MANAGER: "res://assets/models/sipp_manager.glb",
	Who.NURSE: "res://assets/models/sipp_nurse.glb",
	Who.ELECTRICIAN: "res://assets/models/sipp_electrician.glb",
	Who.AUNT: "res://assets/models/sipp_aunt.glb",
	Who.SIXTEN: "res://assets/models/sixten.glb",
	Who.SIXTEN_SITS: "res://assets/models/sixten_sitting.glb",
	Who.TOMAS: "res://assets/models/tomas.glb",
	Who.TOMAS_SITS: "res://assets/models/tomas_sitting.glb",
	Who.NEPHEW: "res://assets/models/sipp_nephew.glb",
	Who.POLISHER: "res://assets/models/sipp_polishman.glb",
}
## How the head is held in the model itself: yaw toward their left, and down.
const HELD: Dictionary[Who, Vector2] = {
	Who.BARBRO: Vector2(0.07, 0.035), Who.BIRGITTA: Vector2(0.07, 0.12), Who.EVA: Vector2(-0.09, 0.0), Who.ZEB: Vector2(-0.07, 0.44), Who.GITTAN: Vector2(0.09, -0.07), Who.ROLF: Vector2(-0.10, 0.03),
	Who.AGNETA: Vector2(0.10, 0.03), Who.PUPIL: Vector2(0.09, 0.14), Who.MALIN: Vector2(-0.10, 0.08), Who.KENT_OVE: Vector2(0.06, 0.04), Who.DRAGAN: Vector2(0.05, 0.0), Who.MARITA: Vector2(-0.08, -0.03),
	Who.MOA: Vector2(0.0, 0.10), Who.LINUS: Vector2(0.0, 0.10), Who.SARA: Vector2(0.0, 0.10), Who.JOSEF: Vector2(0.0, 0.10), Who.ERIK: Vector2(0.0, 0.10), Who.ALI: Vector2(0.0, 0.10), Who.TEACHER: Vector2(0.0, 0.03),
	Who.MARJA: Vector2(0.05, 0.05), Who.MARJA_SITS: Vector2(0.05, 0.05),
	Who.MALIN_SITS: Vector2(-0.10, 0.08), Who.KENT_OVE_SITS: Vector2(0.06, 0.04), Who.DRAGAN_SITS: Vector2(0.05, 0.0), Who.MARITA_SITS: Vector2(-0.08, -0.03),
	Who.MANAGER: Vector2(-0.20, 0.09), Who.NURSE: Vector2(0.10, 0.16), Who.ELECTRICIAN: Vector2(-0.15, 0.035), Who.AUNT: Vector2(0.0, -0.12),
	Who.SIXTEN: Vector2(0.0, 0.0), Who.SIXTEN_SITS: Vector2(0.0, 0.0),
	Who.TOMAS: Vector2(0.0, -0.07), Who.TOMAS_SITS: Vector2(-0.09, 0.05),
	Who.NEPHEW: Vector2(0.0, 0.0), Who.POLISHER: Vector2(0.0, 0.10),
}
const SIDES: Array[String] = ["L", "R"]
const STEP := 1.0 / 120.0
const HIP_HEIGHT := 0.95
const TAG_IN_MODEL := 0.14             ## how far over the hair NameTag is, as tools/blender/make_people_2.py puts it
const HALF_A_HEAD := 0.12
const OVER_HAIR := 0.085
const HEAD_LIMIT := deg_to_rad(62.0)
const UP_LIMIT := deg_to_rad(26.0)
const DOWN_LIMIT := deg_to_rad(30.0)


## One arm: where its wrist is, which way the fingers point and which way the back of the hand
## faces, all as seen from the body, and what they were in the model.
class Arm:
	var out: float
	var shoulder: Vector3
	var elbow: Vector3
	var wrist: Vector3
	var fingers: Vector3
	var back: Vector3
	var bend: Vector3
	var bend_now: Vector3
	var springs: Array[JockeStandingView.Spring] = []

	func go(to_wrist: Vector3, to_fingers: Vector3, to_back: Vector3) -> void:
		for i: int in 3:
			springs[i].goal = to_wrist[i]
			springs[3 + i].goal = to_fingers[i]
			springs[6 + i].goal = to_back[i]

	func rest() -> void:
		go(wrist, fingers, back)

	func push(way: Vector3) -> void:
		for i: int in 3:
			springs[i].push(way[i])

	func now(from: int) -> Vector3:
		return Vector3(springs[from].value, springs[from + 1].value, springs[from + 2].value)


@export var who: Who = Who.BIRGITTA

## Who they turn to while they talk and while look_at_player is on. Set by the game: the camera.
var player: Node3D
## Somebody else in the room who is talking, or empty. They turn to that one instead.
var speaker: Node3D
## What this person looks at of their own accord: for Eva the clock on the wall. May be left empty.
var beside: Node3D

var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _arms: Dictionary[String, Arm] = {}
var _eyes: Vector3
var _rng := RandomNumberGenerator.new()
var _springs: Array[JockeStandingView.Spring] = []
var _clock: float = 0.0
var _left_over: float = 0.0

var _talking: bool = false
var _to_player: bool = false
var _next_act: float = 1.0
var _next_beat: float = 0.0
var _busy: float = 0.0            # seconds left of what the hands are doing
var _next_stroke: float = 0.0
var _look_target: Node3D
var _look_away := Vector2.ZERO
var _side: float = 1.0
var _turned: float = 0.0          # the side the head went to for somebody behind them
var _glance: float = 0.0          # Zeb: seconds left of half a look

var _sway: JockeStandingView.Spring
var _lean: JockeStandingView.Spring
var _roll: JockeStandingView.Spring
var _twist: JockeStandingView.Spring
var _yaw: JockeStandingView.Spring
var _pitch: JockeStandingView.Spring
var _tilt: JockeStandingView.Spring
var _shrug: JockeStandingView.Spring
## For those who walk about in a room. Null for everybody else.
var _gait: Gait


func _ready() -> void:
	_rng.seed = 20080915 + int(who) * 977
	var model: Node3D = (load(MODELS[who]) as PackedScene).instantiate() as Node3D
	add_child(model)
	for node: Node in model.find_child("Torso", true, false).get_parent().get_children():
		if node is Node3D:
			_parts[node.name] = node as Node3D
			_rest[node.name] = (node as Node3D).position
	_eyes = _rest["Eyes"]
	# Heavier and older is slower.
	var pace: float = {Who.BIRGITTA: 0.85, Who.EVA: 1.25, Who.ZEB: 1.0, Who.GITTAN: 0.8, Who.ROLF: 0.72, Who.AGNETA: 0.95, Who.PUPIL: 1.3,
			Who.MALIN: 1.35, Who.KENT_OVE: 0.75, Who.DRAGAN: 0.9, Who.MARITA: 1.2,
			Who.MOA: 0.9, Who.LINUS: 1.5, Who.SARA: 1.2, Who.JOSEF: 0.8, Who.ERIK: 0.95, Who.ALI: 1.25, Who.TEACHER: 0.85, Who.BARBRO: 0.72, Who.MARJA: 0.75, Who.MARJA_SITS: 0.75,
			Who.MALIN_SITS: 1.35, Who.KENT_OVE_SITS: 0.75, Who.DRAGAN_SITS: 0.9, Who.MARITA_SITS: 1.2,
			Who.MANAGER: 1.2, Who.NURSE: 0.8, Who.ELECTRICIAN: 0.7, Who.AUNT: 0.85, Who.SIXTEN: 0.72, Who.SIXTEN_SITS: 0.72, Who.TOMAS: 0.7, Who.TOMAS_SITS: 0.7, Who.NEPHEW: 1.0, Who.POLISHER: 0.8}[who]
	_sway = _spring(0.65 * pace, 0.72, 0.010)
	_lean = _spring(0.70 * pace, 0.78)
	_roll = _spring(0.70 * pace, 0.66)
	_twist = _spring(0.75 * pace, 0.82)
	_yaw = _spring(1.30 * pace, 0.80)
	_pitch = _spring(1.35 * pace, 0.76)
	_tilt = _spring(0.95 * pace, 0.70)
	_shrug = _spring(0.90 * pace, 0.70)
	for side: String in SIDES:
		_arms[side] = _make_arm(side, pace)
	_begin()
	_settle()


func _make_arm(side: String, pace: float) -> Arm:
	var arm := Arm.new()
	arm.out = 1.0 if side == "L" else -1.0
	arm.shoulder = _rest["UpperArm" + side]
	arm.elbow = _rest["Forearm" + side]
	arm.wrist = _rest["Hand" + side]
	arm.fingers = (_rest["Fingers" + side] - arm.wrist).normalized()
	arm.back = (_rest["Back" + side] - arm.wrist).normalized()
	arm.bend = (arm.elbow - (arm.shoulder + arm.wrist) * 0.5).normalized()
	arm.bend_now = arm.bend
	for from: Vector3 in [arm.wrist, arm.fingers, arm.back] as Array[Vector3]:
		for i: int in 3:
			arm.springs.append(_spring(1.15 * pace + 0.12 * arm.out, 0.80, from[i]))
	return arm


func _spring(rate: float, damping: float, start: float = 0.0) -> JockeStandingView.Spring:
	var spring := JockeStandingView.Spring.new(rate, damping, start)
	_springs.append(spring)
	return spring


# ---------------------------------------------------------------------------
# What the game uses

## In the room, or not there at all. Whoever comes in is already standing or sitting still.
func show_person(on: bool) -> void:
	visible = on
	if on and is_node_ready():
		_settle()


## They keep looking at the player, as when they wait for an answer.
func look_at_player(on: bool) -> void:
	if on and not _to_player:
		_glance = 0.9
		_pitch.push(0.6)
	_to_player = on


func say_started() -> void:
	if not _talking:
		_next_beat = 0.2
		_busy = 0.0
		_glance = 1.1
		_pitch.push(1.0)
	_talking = true


func say_ended() -> void:
	_talking = false
	_next_act = _rng.randf_range(0.9, 1.8)
	_hands_back()


func is_talking() -> bool:
	return _talking


## How they get about, made the first time it is asked for. They have to be in the tree, and standing.
func gait() -> Gait:
	if _gait == null:
		_gait = Gait.new(self)
	return _gait


## Where the voice comes from.
func mouth() -> Vector3:
	var head: Node3D = _parts.get("Head") as Node3D
	return head.global_position + Vector3(0, 0.05, 0) if head != null else global_position


## The empty in the middle of the chest, for what is clicked on.
func click_spot() -> Node3D:
	return _parts.get("ClickSpot") as Node3D


## Right above the hair, wherever the head is now: somebody who bends over a desk has it over the desk. The empty in the model is where the hair ends
## when they sit or stand up straight, and does not move.
func over_head() -> Vector3:
	return ((_parts["Head"] as Node3D).get_parent() as Node3D).global_transform * _over_head_in_model()


func _over_head_in_model() -> Vector3:
	var middle: Vector3 = _rest["NameTag"] - _rest["Head"] - Vector3(0, TAG_IN_MODEL + HALF_A_HEAD, 0)
	return (_parts["Head"] as Node3D).transform * middle + Vector3(0, HALF_A_HEAD + OVER_HAIR, 0)


## Where the middle of Birgitta's notebook lies on the desk, seen from this node.
static func notebook_spot() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.20), Vector3(-0.13, 0.72, 0.43))


# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	_clock += delta
	_busy = maxf(_busy - delta, 0.0)
	_glance = maxf(_glance - delta, 0.0)
	if _talking:
		_next_beat -= delta
		if _next_beat <= 0.0:
			_beat()
	else:
		_next_act -= delta
		if _next_act <= 0.0:
			_act()
	_work(delta)
	if _gait != null:
		_gait.process(delta)
	_aim()
	# Springs are stepped in small even slices, so they move the same at any frame rate.
	_left_over += delta
	while _left_over >= STEP:
		_left_over -= STEP
		for spring: JockeStandingView.Spring in _springs:
			spring.step(STEP)
	_pose()


func _settle() -> void:
	_aim()
	for i: int in 300:
		for spring: JockeStandingView.Spring in _springs:
			spring.step(STEP)
	_pose()


# ---------------------------------------------------------------------------
# What each of them does

func _begin() -> void:
	match who:
		Who.BIRGITTA:
			_look_away = Vector2(0.05, 0.10)
		Who.EVA:
			_look_away = Vector2(-0.2, 0.05)
		Who.ZEB:
			_look_away = Vector2(0.0, 0.62)
			var glow := OmniLight3D.new()
			glow.name = "ScreenGlow"
			glow.light_color = Color("b9d0d8")
			glow.light_energy = 0.22
			glow.light_specular = 0.0
			glow.omni_range = 0.9
			glow.omni_attenuation = 1.2
			(_parts["ScreenLight"] as Node3D).add_child(glow)


## The next thing they do of their own accord.
func _act() -> void:
	var pick: float = _rng.randf()
	match who:
		Who.BIRGITTA:
			if pick < 0.46:
				_write(_rng.randf_range(2.4, 6.0))
				_next_act = _busy + _rng.randf_range(0.7, 2.6)
			elif pick < 0.70:
				# back to the screen, chin up to see through the glasses
				_look(null, Vector2(_rng.randf_range(0.0, 0.12), _rng.randf_range(-0.02, 0.12)))
				_next_act = _rng.randf_range(2.0, 5.5)
			elif pick < 0.86:
				# over the glasses, out at the room
				_look(null, Vector2(_rng.randf_range(-0.5, 0.6), _rng.randf_range(-0.02, 0.06)))
				_next_act = _rng.randf_range(1.2, 2.8)
			else:
				# sits up straight again, as she was taught
				_lean.goal = _rng.randf_range(-0.05, 0.0)
				_shrug.push(0.12)
				_next_act = _rng.randf_range(1.5, 3.5)
		Who.EVA:
			if pick < 0.40:
				_shift(0.014, 0.030)
				_next_act = _rng.randf_range(1.1, 3.4)
			elif pick < 0.64:
				_look(beside, Vector2(0.75, -0.30))        # the clock: there is always somebody waiting
				_next_act = _rng.randf_range(0.8, 1.6)
			elif pick < 0.84:
				_look(null, Vector2(_rng.randf_range(-0.7, 0.3), _rng.randf_range(0.0, 0.14)))
				_next_act = _rng.randf_range(1.4, 3.6)
			else:
				_dry_hands()
				_next_act = _busy + _rng.randf_range(0.6, 1.6)
		Who.ZEB:
			if pick < 0.5:
				_lean.goal = _rng.randf_range(-0.02, 0.09)
				_look_away = Vector2(_rng.randf_range(-0.10, 0.10), _rng.randf_range(0.56, 0.70))
			elif pick < 0.75:
				_roll.goal = _rng.randf_range(-0.04, 0.05)
				_tilt.goal = _rng.randf_range(-0.10, 0.10)
			else:
				_pitch.push(-1.0)                          # he died, in the game
				_busy = 0.0
				_next_stroke = _rng.randf_range(0.8, 1.6)
			_next_act = _rng.randf_range(2.2, 7.0)


## While they talk: what goes with the words.
func _beat() -> void:
	_next_beat = _rng.randf_range(0.6, 1.9)
	var pick: float = _rng.randf()
	match who:
		Who.BIRGITTA:
			# She tells it in order, and nods where the commas are.
			if pick < 0.55:
				_pitch.push(_rng.randf_range(0.5, 1.1))
			elif pick < 0.80:
				# the left hand lifts off the desk and is put down again
				var left: Arm = _arms["L"]
				left.go(left.wrist + Vector3(0.03, _rng.randf_range(0.05, 0.09), 0.02), Vector3(-0.25, 0.25, 1.0), Vector3(0.35, 1.0, -0.2))
				_next_beat = _rng.randf_range(0.5, 0.9)
			else:
				_arms["L"].rest()
				_tilt.goal = _rng.randf_range(-0.07, 0.07)
		Who.EVA:
			# She asks with one hand and answers with the other.
			var side: String = SIDES[_rng.randi_range(0, 1)]
			var arm: Arm = _arms[side]
			_hands_back()
			if pick < 0.68:
				arm.go(arm.wrist + Vector3(arm.out * _rng.randf_range(0.03, 0.09), _rng.randf_range(0.0, 0.06), _rng.randf_range(0.02, 0.06)),
						Vector3(-arm.out * 0.05, 0.45, 1.0), Vector3(arm.out * 0.9, -0.55, 0.25))
				_tilt.goal = 0.06 * arm.out
			else:
				_pitch.push(_rng.randf_range(0.7, 1.4))
			_next_beat = _rng.randf_range(0.5, 1.3)
		Who.ZEB:
			if pick < 0.3:
				_glance = _rng.randf_range(0.4, 0.8)
			elif pick < 0.6:
				_shrug.push(0.35)
			_next_beat = _rng.randf_range(0.9, 2.4)


## What the hands go on with, a stroke at a time.
func _work(delta: float) -> void:
	_next_stroke -= delta
	if who == Who.BIRGITTA and _busy > 0.0 and _next_stroke <= 0.0:
		# A line of writing: small strokes to the right, a longer way back, a pause to think.
		_next_stroke = _rng.randf_range(0.09, 0.22)
		var right: Arm = _arms["R"]
		_along_line += _rng.randf_range(0.003, 0.008)
		if _along_line > 0.055:
			_along_line = 0.0
			_next_stroke = _rng.randf_range(0.35, 1.0)
		var line := Vector3(-_along_line + 0.02, _rng.randf_range(0.0, 0.004), _rng.randf_range(-0.004, 0.004))
		right.go(right.wrist + WRITING + line, right.fingers, right.back)
		if _busy < 0.4:
			_hands_back()
			_look(null, Vector2(0.02, 0.10))
	elif who == Who.EVA and _busy > 0.0 and _next_stroke <= 0.0:
		_next_stroke = _rng.randf_range(0.22, 0.38)
		_rub = -_rub
		for side: String in SIDES:
			var arm: Arm = _arms[side]
			arm.go(Vector3(arm.out * 0.052, 1.150 + _rub * arm.out * 0.022, 0.215 - _rub * arm.out * 0.012), Vector3(-arm.out * 0.30, 0.40, 1.0), Vector3(arm.out * 1.0, 0.12, 0.35))
		if _busy < 0.3:
			_hands_back()
	elif who == Who.ZEB and _next_stroke <= 0.0:
		# Four fingers on the keys that steer, the other hand all over the rest. Bursts, never even.
		_next_stroke = _rng.randf_range(0.07, 0.24)
		if _rng.randf() < 0.07:
			_next_stroke = _rng.randf_range(0.5, 1.7)
		var hand: Arm = _arms["L" if _rng.randf() < 0.45 else "R"]
		var reach: float = 0.010 if hand.out > 0.0 else 0.026
		var spot := Vector3(_rng.randf_range(-reach, reach), 0.0, _rng.randf_range(-reach, reach) * 0.7)
		hand.go(hand.wrist + spot, hand.fingers + Vector3(spot.x * 4.0, 0.0, 0.0), hand.back)
		hand.push(Vector3(0, 0.16, 0))
		hand.springs[4].push(1.3)


const WRITING := Vector3(-0.004, 0.0, 0.022)   ## from where the pen rests to the line she writes
var _along_line: float = 0.0
var _rub: float = 1.0


func _write(seconds: float) -> void:
	_busy = seconds
	_next_stroke = 0.55
	_along_line = _rng.randf_range(0.0, 0.03)
	_look(null, Vector2(-0.36, 0.54))
	_lean.goal = 0.05
	_arms["R"].go(_arms["R"].wrist + WRITING, _arms["R"].fingers, _arms["R"].back)


func _dry_hands() -> void:
	_busy = _rng.randf_range(1.0, 2.0)
	_next_stroke = 0.0


func _hands_back() -> void:
	for side: String in SIDES:
		_arms[side].rest()


## The weight goes over to the other leg, hips first and the shoulders the other way.
func _shift(least: float, most: float) -> void:
	_side = -_side
	_sway.goal = _side * _rng.randf_range(least, most)
	_roll.goal = _side * _rng.randf_range(0.010, 0.030)
	_lean.goal = _rng.randf_range(-0.02, 0.025)


func _look(target: Node3D, otherwise: Vector2) -> void:
	_look_target = target if target != null and target.is_visible_in_tree() else null
	_look_away = otherwise
	_tilt.goal = _rng.randf_range(-0.05, 0.05)


## Toward whoever talks to them, or what they look at. A head turns 62 degrees and the shoulders
## help; for somebody behind them they go as far as that and no further.
func _aim() -> void:
	var target: Node3D = _look_target
	if speaker != null and is_instance_valid(speaker) and not _talking:
		target = speaker
	elif _talking or _to_player:
		target = player
	var want: Vector2 = _look_away
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		var to: Vector3 = global_transform.affine_inverse() * target.global_position - _eyes
		var angle: float = atan2(to.x, to.z)
		if absf(angle) > deg_to_rad(140.0) and _turned != 0.0:
			angle = absf(angle) * _turned
		else:
			_turned = signf(angle)
		want = Vector2(angle, -atan2(to.y, Vector2(to.x, to.z).length()))
	if who == Who.ZEB and target != null:
		# He hears who it is. The cap turns a little toward them and goes back. His eyes stay down.
		var part: float = 1.0 if _glance > 0.0 else 0.35
		want = Vector2(clampf(want.x * 0.4, -0.42, 0.42) * part, 0.60 - 0.14 * part)
	var help: float = 0.30 if _parts.has("Legs") else 0.22
	_twist.goal = clampf(want.x * help, -0.34, 0.34)      # more, and the clothes would leave the legs behind
	_yaw.goal = clampf(want.x - _twist.goal - HELD[who].x, -HEAD_LIMIT, HEAD_LIMIT)
	_pitch.goal = clampf(want.y - _lean.goal - HELD[who].y, -UP_LIMIT, DOWN_LIMIT)


# ---------------------------------------------------------------------------
# How the parts follow

func _pose() -> void:
	var breath: float = sin(_clock * (1.35 + 0.17 * float(who)) + float(who))
	var hips := Vector3.ZERO
	if _parts.has("Legs"):
		hips.x = _sway.value + sin(_clock * 0.57 + float(who)) * 0.0025
		var over: float = asin(clampf(hips.x / HIP_HEIGHT, -0.1, 0.1))
		_parts["Legs"].transform = Transform3D(Basis(Vector3.BACK, -over), _rest["Legs"])
		hips.y = -HIP_HEIGHT * (1.0 - cos(over)) - (_gait.sinks() if _gait != null else 0.0)
	var torso := Transform3D(Basis(Vector3.UP, _twist.value) * Basis(Vector3.RIGHT, _lean.value + breath * 0.004)
			* Basis(Vector3.BACK, _roll.value), _rest["Torso"] + hips)
	_parts["Torso"].transform = torso
	var from_rest: Transform3D = torso * Transform3D(Basis.IDENTITY, -_rest["Torso"])
	# Nobody holds their head quite still.
	var drift := Vector2(sin(_clock * 0.43 + float(who)) * 0.014 + sin(_clock * 1.13) * 0.006, sin(_clock * 0.71 + 1.0) * 0.009)
	_parts["Head"].transform = from_rest * Transform3D(Basis(Vector3.UP, _yaw.value + drift.x) * Basis(Vector3.RIGHT, _pitch.value + drift.y - breath * 0.004)
			* Basis(Vector3.BACK, _tilt.value - _roll.value), _rest["Head"])
	for side: String in SIDES:
		_pose_arm(side, from_rest, breath)
	if _gait != null:
		_gait.pose()


func _pose_arm(side: String, from_rest: Transform3D, breath: float) -> void:
	var arm: Arm = _arms[side]
	var shoulder: Vector3 = arm.shoulder + Vector3(0, _shrug.value + breath * 0.0016, 0)
	var wrist: Vector3 = arm.now(0)
	var turn: Basis = _frame(arm.now(3), arm.now(6)) * _frame(arm.fingers, arm.back).inverse()
	if _parts.has("Legs"):
		wrist.y += breath * 0.0014
	else:
		# Hands that rest on something stay where they are when the body moves.
		wrist = from_rest.affine_inverse() * wrist
		turn = from_rest.basis.inverse() * turn
	var upper: float = (arm.elbow - arm.shoulder).length()
	var fore: float = (arm.wrist - arm.elbow).length()
	var elbow: Vector3 = _bend(shoulder, wrist, upper, fore, arm.bend_now)
	var reach: Vector3 = elbow + (wrist - elbow).normalized() * fore
	_parts["UpperArm" + side].transform = from_rest * Transform3D(_along(arm.elbow - arm.shoulder, elbow - shoulder, arm.bend, arm.bend_now), shoulder)
	_parts["Forearm" + side].transform = from_rest * Transform3D(_along(arm.wrist - arm.elbow, reach - elbow, arm.bend, arm.bend_now), elbow)
	_parts["Hand" + side].transform = from_rest * Transform3D(turn, reach)


## The joint between two stiff bars that have to reach from `a` to `b`, bent toward `way`.
func _bend(a: Vector3, b: Vector3, first: float, second: float, way: Vector3) -> Vector3:
	var line: Vector3 = b - a
	var far: float = clampf(line.length(), absf(first - second) + 0.001, first + second - 0.0005)
	var ahead: Vector3 = line.normalized()
	var side: Vector3 = (way - ahead * way.dot(ahead)).normalized()
	var down: float = (first * first - second * second + far * far) / (2.0 * far)
	return a + ahead * down + side * sqrt(maxf(first * first - down * down, 0.0))


## Turns a bar that was made pointing `was` so that it points `now`, and keeps its side.
func _along(was: Vector3, now: Vector3, was_side: Vector3, now_side: Vector3) -> Basis:
	return _frame(now, now_side) * _frame(was, was_side).inverse()


func _frame(line: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = line.normalized()
	var x: Vector3 = (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
