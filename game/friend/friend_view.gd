class_name FriendView
extends Node3D
## The friend at PC-2. The model has no skeleton: the head and the two forearms are
## separate parts, turned here around the neck and the elbows. He types in bursts, and
## turns his head to whoever he is talking to.

signal key_struck  ## one key went down on his keyboard

const HEAD_TURN_LIMIT := deg_to_rad(62.0)
const HEAD_NOD_LIMIT := deg_to_rad(16.0)

## Who he looks at when he talks. Set by the game.
var listener: Node3D

var _head: Node3D
var _arms: Array[Node3D] = []
var _rest: Dictionary[Node3D, Transform3D] = {}
var _pivot: Dictionary[Node3D, Vector3] = {}
var _rng := RandomNumberGenerator.new()
var _talking: float = 0.0      # seconds left of the line he is saying
var _yaw: float = 0.0
var _pitch: float = 0.0
var _glance: Vector2 = Vector2.ZERO
var _glance_left: float = 2.0
var _typing: bool = true
var _burst_left: float = 2.0
var _stroke_left: float = 0.1
var _press: Array[float] = [0.0, 0.0]
var _nod: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	_rng.seed = 20080124
	_head = _part("Head", "Pivot_Head")
	for side: String in ["L", "R"]:
		var arm: Node3D = _part("Forearm" + side, "Pivot_Elbow" + side)
		if arm != null:
			_arms.append(arm)
	if _head == null or _arms.size() != 2:
		push_error("FriendView: the model needs parts Head, ForearmL and ForearmR.")
		set_process(false)


## Find a part and where it turns: a marker of the given name, or else its own origin.
func _part(part_name: String, pivot_name: String) -> Node3D:
	var part: Node3D = find_child(part_name, true, false) as Node3D
	if part == null:
		return null
	_rest[part] = part.transform
	var marker: Node3D = find_child(pivot_name, true, false) as Node3D
	_pivot[part] = marker.position if marker != null and marker.get_parent() == part.get_parent() else part.position
	return part


func _turn(part: Node3D, turn: Basis) -> void:
	var pivot: Vector3 = _pivot[part]
	part.transform = Transform3D(Basis.IDENTITY, pivot) * Transform3D(turn, Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -pivot) * _rest[part]


## He says something that takes this long. He stops typing and looks round.
func speak(seconds: float) -> void:
	_talking = seconds
	_nod = 1.0


func is_talking() -> bool:
	return _talking > 0.0


func _process(delta: float) -> void:
	_clock += delta
	_talking = maxf(_talking - delta, 0.0)

	# Where the head wants to be, as angles in the part's parent space (he faces +Z there).
	var want_yaw: float = 0.0
	var want_pitch: float = 0.0
	if _talking > 0.0 and listener != null:
		var parent: Node3D = _head.get_parent() as Node3D
		var to: Vector3 = parent.global_transform.affine_inverse() * listener.global_position - _pivot[_head]
		want_yaw = clampf(atan2(to.x, to.z), -HEAD_TURN_LIMIT, HEAD_TURN_LIMIT)
		want_pitch = clampf(-atan2(to.y - 0.12, Vector2(to.x, to.z).length()), -HEAD_NOD_LIMIT, HEAD_NOD_LIMIT)
	else:
		_glance_left -= delta
		if _glance_left <= 0.0:
			_glance_left = _rng.randf_range(1.2, 4.5)
			# Mostly the screen, now and then the keys.
			_glance = Vector2(_rng.randf_range(-0.10, 0.10), 0.22 if _rng.randf() < 0.25 else _rng.randf_range(-0.03, 0.05))
		want_yaw = _glance.x
		want_pitch = _glance.y
	# A head has weight: quick to start, slow to arrive.
	var rate: float = 1.0 - exp(-delta * (5.0 if _talking > 0.0 else 3.0))
	_yaw = lerp_angle(_yaw, want_yaw, rate)
	_pitch = lerpf(_pitch, want_pitch, rate)
	_nod = maxf(_nod - delta * 2.2, 0.0)
	var nod: float = sin(_nod * PI) * 0.07
	_turn(_head, Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch + nod))

	# Typing: bursts with pauses. Not while he talks.
	_burst_left -= delta
	if _burst_left <= 0.0:
		_typing = not _typing
		_burst_left = _rng.randf_range(1.5, 5.0) if _typing else _rng.randf_range(0.6, 3.5)
	if _typing and _talking <= 0.0:
		_stroke_left -= delta
		if _stroke_left <= 0.0:
			_stroke_left = _rng.randf_range(0.07, 0.19)
			_press[_rng.randi_range(0, 1)] = 1.0
			key_struck.emit()
	for i: int in 2:
		_press[i] = maxf(_press[i] - delta * 11.0, 0.0)
		var dip: float = -sin(_press[i] * PI) * deg_to_rad(1.6)  # fingers lift, then land
		var drift: float = sin(_clock * (0.7 + 0.2 * float(i)) + float(i) * 2.0) * deg_to_rad(0.8)
		_turn(_arms[i], Basis(Vector3.RIGHT, dip) * Basis(Vector3.UP, drift))
