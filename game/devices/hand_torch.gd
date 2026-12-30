extends Node3D
## The torch in the owner's hand. take() puts it in the lower right of what the camera sees
## and it follows with the lag of an arm. Hidden and dark until then.

const AT := Vector3(0.19, -0.17, -0.40)      ## from the eyes
const FAR := 4.0   ## with nothing closer in front, it points at a spot this far out
const NEAR := 0.7
const OUTSIDE := 1.9   ## and through the open garage door
const DOORWAY := 2.9   ## where the room ends, z

@export var door: NodePath
const LAG := 14.0
const GLASS := 0.23    ## how far the light is in front of the hand
const SPACE := 0.12    ## and how much it needs before a wall

var _camera: Camera3D
var _light: SpotLight3D
var _bulb: MeshInstance3D
var _dark: StandardMaterial3D
var _lit: bool = false
var _turn: Quaternion
var _drawn_in: float = 0.0
var _reach: float = 2.5  # how far away what it points at is


func _ready() -> void:
	_light = get_node("Beam") as SpotLight3D
	_bulb = find_child("Bulb", true, false) as MeshInstance3D
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color("8f8b80")
	_dark.roughness = 0.2
	set_lit(false)
	visible = false
	set_process(false)
	# It is held out in front of the body, and never shines on it.
	_light.shadow_caster_mask &= ~OwnShadow.LAYER
	add_to_group(OwnShadow.GROUP)


## In the right hand.
func own_hands() -> Array:
	return [global_position if visible else Vector3.INF, Vector3.INF]


func take(camera: Camera3D, lit: bool = true) -> void:
	_camera = camera
	_turn = camera.global_basis.get_rotation_quaternion()
	visible = true
	set_lit(lit)
	set_process(true)
	_process(0.0)


func put_away() -> void:
	set_lit(false)
	visible = false
	set_process(false)


func set_lit(on: bool) -> void:
	_lit = on
	_light.visible = on
	_bulb.material_override = null if on else _dark


func is_lit() -> bool:
	return _lit


func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	# The hand is where the body is at once. Where it points comes a little after the eyes.
	_turn = _turn.slerp(_camera.global_basis.get_rotation_quaternion(), 1.0 - exp(-delta * LAG))
	var held := Transform3D(Basis(_turn), _camera.global_position)
	var place: Vector3 = _hand(held, delta)
	# People point a torch at what they look at, near or far.
	_reach = lerpf(_reach, _distance(held), 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0)
	var at: Vector3 = held * Vector3(0, 0, -_reach)
	# The model shines along its own +Z.
	global_transform = Transform3D(Basis.looking_at((at - place).normalized(), Vector3.UP, true), place)


## Close to a wall the arm is drawn in, or the light would be on the other side of it.
func _hand(held: Transform3D, delta: float) -> Vector3:
	var beside: Vector3 = held * Vector3(AT.x, AT.y, 0.0)
	var side: Vector3 = _first_hit(held.origin, beside)
	if side != beside:
		beside = held.origin.lerp(side, 0.5)
	var long: float = GLASS + SPACE - AT.z
	var clear: float = beside.distance_to(_first_hit(beside, beside - held.basis.z * long))
	_drawn_in = lerpf(_drawn_in, long - clear, 1.0 - exp(-delta * LAG) if delta > 0.0 else 1.0)
	return beside + held.basis.z * (AT.z + _drawn_in)


func _first_hit(from: Vector3, to: Vector3) -> Vector3:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return to if hit.is_empty() else hit["position"] as Vector3


func _distance(eyes: Transform3D) -> float:
	var ray := PhysicsRayQueryParameters3D.create(eyes.origin, eyes * Vector3(0, 0, -FAR), 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return FAR
	var at: Vector3 = hit["position"]
	# The player is kept in by something that cannot be seen. The light is not.
	var gate: Node = get_node_or_null(door)
	if gate != null and at.z > DOORWAY and bool(gate.call("is_open")):
		return maxf(eyes.origin.distance_to(at), OUTSIDE)
	return maxf(eyes.origin.distance_to(at), NEAR)
