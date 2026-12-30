class_name DeskHands
extends Node3D
## The player's own hands round what is carried to the desk: the same arms in the blue work jacket as round the router.
## They come up from below when something is taken, and sink away when it is set down. They decide nothing.
##
## A box is held between two flat hands. The beam of a trestle, the edge of the door and the pole of the lamp have
## hands of their own, on arms that reach back to the shoulders.

const FLAT: Array[String] = ["res://assets/models/own_hand_right.glb", "res://assets/models/own_hand_left.glb"]
const BEAM := "res://assets/models/own_hand_beam.glb"
const EDGE := "res://assets/models/own_hand_edge.glb"
const POLE := "res://assets/models/own_hand_rung.glb"
const PLUG := "res://assets/models/own_hand_plug.glb"
## Where the wrist is in each of them, as make_own_hands.py has it.
const WRISTS: Dictionary[String, Vector3] = {
	BEAM: Vector3(0.010, 0.024, 0.066), EDGE: Vector3(-0.006, -0.024, 0.058), POLE: Vector3(0.012, 0.026, 0.076),
	PLUG: Vector3(0.048, -0.006, 0.076),
}
const SHOULDER := Vector3(0.21, -0.30, 0.10)
const COMES_UP := 0.42      ## metres they come up from
const SINKS := 0.24         ## seconds
const HELD_LOW := 0.13      ## metres under the top of a tall box

var _hands: Array[Node3D] = []      # with their arms, right and left
var _grips: Array[Transform3D] = [] # in what they hold, right and left
var _model: String = ""
var _lowers: Array[Node3D] = []
var _uppers: Array[Node3D] = []
var _frame := Transform3D.IDENTITY
var _eye: Camera3D
var _on: float = 0.0
var _sinking: bool = false


func _ready() -> void:
	add_to_group(OwnShadow.GROUP)


## For the shadow of who holds it.
func own_hands() -> Array:
	var out: Array = [Vector3.INF, Vector3.INF]
	for side: int in _hands.size() if visible else 0:
		out[side] = _hands[side].global_position
	return out


## Two flat hands against the sides of a box of this size.
func hold_between(size: AABB) -> void:
	_clear()
	var high: float = size.end.y - minf(HELD_LOW, size.size.y * 0.5)
	var along: float = size.get_center().z + minf(size.size.z * 0.12, 0.05)
	for side: int in 2:
		_add((load(FLAT[side]) as PackedScene).instantiate() as Node3D, Transform3D(Basis.IDENTITY, Vector3(size.end.x if side == 0 else size.position.x, high, along)))
	_light_up()


## A hand of its own for each of `grips`, the right one first.
func hold_with(model: String, grips: Array[Transform3D]) -> void:
	_clear()
	_model = model
	for side: int in grips.size():
		_add((load(model) as PackedScene).instantiate() as Node3D, grips[side])
		_lowers.append((load(LadderHands.LOWER) as PackedScene).instantiate() as Node3D)
		_uppers.append((load(LadderHands.UPPER) as PackedScene).instantiate() as Node3D)
		add_child(_lowers[side])
		add_child(_uppers[side])
	_light_up()


## `frame` is what they hold, in the world, with -Z away from the player. `on` is 1 when it is all the way up.
func follow(frame: Transform3D, on: float, eye: Camera3D) -> void:
	_frame = frame
	_eye = eye
	_on = on
	_put()


## It is set down, and they are not in the picture any more.
func leave() -> void:
	_sinking = not _hands.is_empty()


## Away at once, where nothing runs that could let them sink.
func drop() -> void:
	_clear()


func is_holding() -> bool:
	return not _sinking and not _hands.is_empty()


func _process(delta: float) -> void:
	if not _sinking:
		return
	_on -= delta / SINKS
	if _on <= 0.0 or not is_instance_valid(_eye):
		_clear()
	else:
		_put()


func _clear() -> void:
	for node: Node3D in _hands + _lowers + _uppers:
		node.queue_free()
	InArms.let_go(self)
	_hands.clear()
	_grips.clear()
	_lowers.clear()
	_uppers.clear()
	_model = ""
	_on = 0.0
	_sinking = false
	visible = false


func _add(hand: Node3D, grip: Transform3D) -> void:
	add_child(hand)
	_hands.append(hand)
	_grips.append(grip)


func _light_up() -> void:
	JoinedShadow.none(self)
	InArms.light(self)


func _put() -> void:
	visible = _on > 0.02
	global_transform = _frame
	var low := Vector3(0, -COMES_UP * (1.0 - smoothstep(0.0, 1.0, _on)), COMES_UP * 0.4 * (1.0 - _on))
	for side: int in _hands.size():
		var grip: Transform3D = _grips[side].translated(low)
		_hands[side].transform = grip
		if _model == "":
			continue
		var out: float = 1.0 if side == 0 else -1.0
		_hands[side].transform = grip * Transform3D(Basis.from_scale(Vector3(out, 1, 1)), Vector3.ZERO)
		var facing := Basis(Vector3.UP, _eye.global_rotation.y)
		LadderHands.bend(_lowers[side], _uppers[side], _frame * grip * (WRISTS[_model] * Vector3(out, 1, 1)),
				_eye.global_position + facing * (SHOULDER * Vector3(out, 1, 1)), facing.x * out * 0.55)
