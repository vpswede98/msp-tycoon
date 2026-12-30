class_name LadderHands
extends Node3D
## The player's own hands on the rungs of a ladder. One holds while the other goes up, two rungs at a time. The arms go back past
## the shoulders, whatever way one looks. They have a light of their own, as what is carried has: see InArms.

const FIST := "res://assets/models/own_hand_rung.glb"
const LOWER := "res://assets/models/own_arm.glb"
const UPPER := "res://assets/models/own_arm_upper.glb"
const WRIST := Vector3(0.012, 0.026, 0.076)     ## in the fist, as make_own_hands.py has it
const ABOVE_FEET := 1.16       ## metres along the ladder from the feet to the lower hand
const APART := 0.095           ## from the middle of a rung to a hand
const SECONDS := 0.34          ## from one rung to the next but one
const NEAR_WORK := 1.9         ## metres from the eyes
const REACH := 0.75            ## seconds a hand is away to do something
const SHOULDER := Vector3(0.24, -0.36, 0.14)
const LOWER_LONG := 0.262      ## metres from the wrist to the elbow, as make_own_hands.py has it
const UPPER_LONG := 0.31
const LEAST_BEND := 0.88       ## an arm is never quite straight
const BEHIND := -0.17           ## looking further round than this, the arms are behind the back
const LEAST_LIGHT := 0.42      ## the eyes get used to the dark, and see where the hands go

var _fists: Array[Node3D] = []     # right and left
var _lowers: Array[Node3D] = []
var _uppers: Array[Node3D] = []
var _light: OmniLight3D
var _fills: Array[OmniLight3D] = []     # what the ground and the walls throw back, from below on either side
var _foot: Vector3
var _way: Vector3
var _out: Vector3
var _rung: float = 0.3
var _first: float = 0.0
var _on := PackedInt32Array([0, 1])                          # the rung each hand holds, or is on its way to
var _from := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _moving := PackedFloat32Array([1.0, 1.0])                # how much of the way it has come
## Where the work is, or INF. The hand on that side holds two rungs further down, so that its sleeve is not in front of it.
var work_at: Vector3 = Vector3.INF
var _reach_for: Vector3
var _reaching: float = 0.0


func _ready() -> void:
	for side: float in [1.0, -1.0]:
		var fist: Node3D = (load(FIST) as PackedScene).instantiate() as Node3D
		var lower: Node3D = (load(LOWER) as PackedScene).instantiate() as Node3D
		var upper: Node3D = (load(UPPER) as PackedScene).instantiate() as Node3D
		_fists.append(fist)
		_lowers.append(lower)
		_uppers.append(upper)
		for piece: Node3D in [fist, lower, upper]:
			add_child(piece)
			# Two arms are not somebody's shadow. OwnShadow has all of it.
			JoinedShadow.none(piece)
			for part: Node in piece.find_children("*", "GeometryInstance3D", true, false):
				(part as GeometryInstance3D).layers |= InArms.LAYER
	_light = _lamp()
	_fills = [_lamp(), _lamp()]
	visible = false
	add_to_group(OwnShadow.GROUP)


func _lamp() -> OmniLight3D:
	var light: OmniLight3D = InArms.own_light()
	add_child(light)
	return light


## The ladder gets the light of the hands on it, so that the rungs are seen in the dark too.
func light_up(ladder: Node, on: bool) -> void:
	for part: Node in ladder.find_children("*", "GeometryInstance3D", true, false):
		if on:
			(part as GeometryInstance3D).layers |= InArms.LAYER
		else:
			(part as GeometryInstance3D).layers &= ~InArms.LAYER


func hold(foot: Vector3, top: Vector3, out: Vector3, rung: float, first: float) -> void:
	_foot = foot
	_way = (top - foot).normalized()
	_out = out
	_rung = rung
	_first = first
	_reaching = 0.0
	work_at = Vector3.INF
	for hand: int in 2:
		_on[hand] = _wanted(hand, 0.0)
		_moving[hand] = 1.0
	visible = true


func let_go() -> void:
	visible = false


## On the rungs also when they are behind the back and not in the picture.
func own_hands() -> Array:
	return [_fists[0].global_position, _fists[1].global_position] if visible else [Vector3.INF, Vector3.INF]


## The right hand goes there, does something and comes back.
func reach(point: Vector3) -> void:
	_reach_for = point
	_reaching = REACH


## The right one has the even rungs and the left one the odd ones. Each stays where it is until the body has come up to it.
func _wanted(hand: int, climbed: float) -> int:
	var lowest: float = (climbed + ABOVE_FEET - _first) / _rung
	return 2 * roundi((lowest - hand) / 2.0) + hand


func _place_of(hand: int, turned: Basis) -> Vector3:
	return _foot + _way * (_first + _rung * _on[hand]) + turned.x * APART * (1.0 if hand == 0 else -1.0)


func follow(climbed: float, delta: float, sky: Vector3, eye: Camera3D) -> void:
	var strong: float = maxf(maxf(sky.x, sky.y), maxf(sky.z, 0.001))
	_light.light_color = Color(sky.x / strong, sky.y / strong, sky.z / strong).linear_to_srgb()
	_light.light_energy = maxf(strong * 0.85, LEAST_LIGHT)
	var turned: Basis = Basis.looking_at(-_out)
	_light.global_position = eye.global_position + _out * 0.35 + Vector3(0, 0.25, 0)
	for side: int in 2:
		_fills[side].light_color = _light.light_color
		_fills[side].light_energy = _light.light_energy * 0.4
		_fills[side].global_position = eye.global_position + turned.x * (1.3 if side == 0 else -1.3) + _out * 0.2 + Vector3(0, -0.8, 0)
	_reaching = maxf(0.0, _reaching - delta)
	var ahead: Vector3 = Basis(Vector3.UP, eye.global_basis.get_euler().y) * Vector3.FORWARD
	var in_front: bool = ahead.dot(-_out) > BEHIND
	for hand: int in 2:
		for piece: Node3D in [_fists[hand], _lowers[hand], _uppers[hand]]:
			piece.visible = in_front
	for hand: int in 2:
		var wanted: int = _wanted(hand, climbed)
		if work_at != Vector3.INF and eye.global_position.distance_to(work_at) < NEAR_WORK and ((work_at - _foot).dot(turned.x) > 0.0) == (hand == 0):
			wanted -= 2
		# Only one of them lets go at a time.
		if wanted != _on[hand] and _moving[hand] >= 1.0 and _moving[1 - hand] >= 1.0:
			_from[hand] = _place_of(hand, turned)
			_on[hand] = wanted
			_moving[hand] = 0.0
		_moving[hand] = minf(1.0, _moving[hand] + delta / SECONDS)
		var part: float = smoothstep(0.0, 1.0, _moving[hand])
		var at: Vector3 = _place_of(hand, turned)
		if part < 1.0:
			at = _from[hand].lerp(at, part) + _out * 0.075 * sin(part * PI)
		if hand == 0 and _reaching > 0.0:
			at = at.lerp(_reach_for + _out * 0.03, smoothstep(0.0, 0.35, 1.0 - absf(_reaching / REACH * 2.0 - 1.0)))
		_put(hand, at, turned, eye)


func _put(hand: int, at: Vector3, turned: Basis, eye: Camera3D) -> void:
	var side: float = 1.0 if hand == 0 else -1.0
	_fists[hand].global_transform = Transform3D(turned * Basis.from_scale(Vector3(side, 1, 1)), at)
	var wrist: Vector3 = at + turned * (WRIST * Vector3(side, 1, 1))
	# The shoulders turn with the head, and are always behind it.
	var facing := Basis(Vector3.UP, eye.global_rotation.y)
	var shoulder: Vector3 = eye.global_position + facing * (SHOULDER * Vector3(side, 1, 1))
	# The elbow hangs down, and a little out from the body.
	bend(_lowers[hand], _uppers[hand], wrist, shoulder, facing.x * side * 0.55 + _out * 0.25)


## An arm from the wrist to the shoulder. `out` is where the elbow goes, besides down.
static func bend(lower_arm: Node3D, upper_arm: Node3D, wrist: Vector3, shoulder: Vector3, out: Vector3) -> void:
	var far: float = maxf(wrist.distance_to(shoulder), 0.05)
	var toward: Vector3 = (shoulder - wrist) / far
	# What is longer than an arm is behind the head, where the sleeve goes on.
	var upper: float = maxf(UPPER_LONG, far - LOWER_LONG * LEAST_BEND)
	var along: float = clampf((LOWER_LONG * LOWER_LONG - upper * upper + far * far) / (2.0 * far), -LOWER_LONG * LEAST_BEND, LOWER_LONG * LEAST_BEND)
	var down: Vector3 = Vector3.DOWN + out
	down = (down - toward * down.dot(toward)).normalized()
	var elbow: Vector3 = wrist + toward * along + down * sqrt(LOWER_LONG * LOWER_LONG - along * along)
	lower_arm.global_transform = Transform3D(Basis.looking_at(wrist - elbow, -down), wrist)
	upper_arm.global_transform = Transform3D(Basis.looking_at(elbow - shoulder, -down), elbow)
