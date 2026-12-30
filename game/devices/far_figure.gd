extends Node3D
## Somebody far off in the dark while the power is out. Only an outline: one flat, nearly
## black material that no lamp reaches. Nothing in the game mentions him.
##
## set_figure() says whether he should be there. He never comes or goes while the player
## could see it happen: he waits until the garage door is down or the player looks elsewhere.
##
## set_on_phone() says whether he is on the phone. It goes to his ear and its screen gives the only light
## there is on him: a little cold on one cheek and in the hand. It is worked out in his own material, so it
## is the same on every graphics setting and falls on nothing else.

const INK := Color("04060a")
const TALL := 1.95
const WIDE := 0.45
const MARGIN := 1.5            ## metres round him that must be out of the picture too
const SHIFT := deg_to_rad(0.9) ## how far he leans when he changes leg
const SHIFT_SECONDS := 2.8
const REST_MIN := 11.0
const REST_MAX := 26.0

const GLOW := Color("a9c4d6")
const GLOW_STRENGTH := 0.80
const GLOW_LOW := 0.3          ## of that with the arm down, when the screen is turned to his leg
const GLOW_REACH := 0.085      ## metres from the screen where half of it is left
const GLOW_COMES := 0.25       ## seconds
const ARM_LAG := 0.12          ## the forearm follows the upper arm
const LOWERS_AFTER := 0.9      ## the arm goes down first when the call is over, and then the screen goes out
const DARK_AFTER := 1.7
const GLOW_GOES := 0.5
## In the model's own measures: where the middle of the hand is with the phone at the left ear, which way the
## elbow points, and where the hand points on its way up.
const HAND_UP := Vector3(0.142, 1.795, 0.088)
const TO_THE_PALM := 0.10      ## from the wrist
const ELBOW_WAY := Vector3(0.70, -0.45, 0.60)
const WAY_UP := Vector3(0.10, 0.05, 1.0)
const PALM_OUT := Vector3(0.9, 0.0, 0.35)
const PHONE_IN_HAND := Vector3(-0.027, 0.012, 0.0)    ## from there, flat in the palm: out, along, forward
const SCREEN_OUT := Vector3(-0.015, 0.0, 0.095)       ## where its light comes from, seen from the phone
const HEAD_MIDDLE := Vector3(0.0, 0.10, 0.0)          ## from the neck. What is behind it gets no light
const HEAD_TILT := deg_to_rad(-6.0)
const SPRING_STEP := 1.0 / 120.0
const SHADER := "shader_type spatial;
render_mode unshaded;
uniform vec3 ink : source_color;
uniform vec3 glow : source_color;
uniform vec3 screen_at;
uniform vec3 head_at;
uniform float strength = 0.0;
uniform float reach = 0.1;
varying vec3 at;
varying vec3 facing;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 way = screen_at - at;
	float far = length(way) / reach;
	float falls = clamp((dot(normalize(facing), normalize(way)) + 0.25) / 1.25, 0.0, 1.0);
	float behind = dot(at - head_at, normalize(head_at - screen_at));
	falls *= 1.0 - smoothstep(-0.01, 0.06, behind);
	ALBEDO = ink + glow * strength * falls / pow(1.0 + far * far, 1.5);
}
"

@export var door: NodePath     ## the garage door, which hides him when it is down

var _wanted: bool = false
var _model: Node3D
var _side: float = -1.0
var _from: float = -SHIFT
var _clock: float = 0.0
var _rest: float = REST_MIN
var _rng := RandomNumberGenerator.new()

var _on_phone: bool = false
var _since: float = INF        ## since that last changed
var _light: float = 0.0
var _ink: ShaderMaterial
var _phone: MeshInstance3D
var _head: Node3D
var _upper: Node3D
var _fore: Node3D
var _wrist: Vector3            ## from the elbow, with the arm down
var _elbow_from_shoulder: Vector3
var _upper_up: Quaternion
var _fore_mid: Quaternion
var _fore_up: Quaternion
var _arm := VisitorView.Spring.new(0.85, 0.70)
var _elbow := VisitorView.Spring.new(1.05, 0.66)
var _left_over: float = 0.0


func _ready() -> void:
	_model = get_node("Model") as Node3D
	_rng.seed = 2008
	var shader := Shader.new()
	shader.code = SHADER
	_ink = ShaderMaterial.new()
	_ink.shader = shader
	_ink.set_shader_parameter("ink", INK)
	_ink.set_shader_parameter("glow", GLOW)
	_ink.set_shader_parameter("reach", GLOW_REACH)
	_take_the_phone()
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.material_override = _ink
		JoinedShadow.none(mesh)
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visible = false
	set_process(false)


## Should he be out there? `at_once` is for a black screen or a loaded game, when nobody can
## see him come or go.
func set_figure(on: bool, at_once: bool = false) -> void:
	_wanted = on
	if at_once or not _can_be_seen():
		_settle()
	else:
		set_process(true)


## Whether he stands there now. After set_figure(false) this can stay true for a while.
func is_there() -> bool:
	return visible


## Is he talking to somebody, or waiting for an answer? The call ends at once, but not what he does.
func set_on_phone(on: bool) -> void:
	if on == _on_phone:
		return
	_on_phone = on
	_since = 0.0


## How much light there is on him now, from 0 to 1.
func phone_light() -> float:
	return _light if visible else 0.0


## The arm as it hangs and as it is with the phone at the ear, worked out once from the model's joints.
func _take_the_phone() -> void:
	_head = _model.find_child("Head", true, false) as Node3D
	_upper = _model.find_child("UpperArmL", true, false) as Node3D
	_fore = _model.find_child("ForearmL", true, false) as Node3D
	var shoulder: Vector3 = _upper.position
	var elbow: Vector3 = _fore.position
	_wrist = Vector3(0.236, 0.932, 0.058) - elbow
	_elbow_from_shoulder = elbow - shoulder
	var across: Vector3 = HAND_UP - shoulder
	var reaches: float = _wrist.length() + TO_THE_PALM
	var long: float = (elbow - shoulder).length()
	var along: float = (long * long - reaches * reaches + across.length_squared()) / (2.0 * across.length())
	var out: Vector3 = (ELBOW_WAY - across.normalized() * ELBOW_WAY.dot(across.normalized())).normalized()
	var elbow_up: Vector3 = shoulder + across.normalized() * along + out * sqrt(maxf(long * long - along * along, 0.0))
	_upper_up = Quaternion((elbow - shoulder).normalized(), (elbow_up - shoulder).normalized())
	var hangs: Basis = _held(_wrist, PALM_OUT)
	_fore_mid = (_held(WAY_UP, PALM_OUT) * hangs.inverse()).get_rotation_quaternion()
	_fore_up = (_held(HAND_UP - elbow_up, PALM_OUT) * hangs.inverse()).get_rotation_quaternion()
	_phone = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.016, 0.105, 0.046)
	_phone.mesh = box
	_fore.add_child(_phone)
	_phone.transform = Transform3D(hangs, hangs * (PHONE_IN_HAND + Vector3(0, reaches, 0)))
	_phone.visible = false


static func _held(way: Vector3, back: Vector3) -> Basis:
	var y: Vector3 = way.normalized()
	var x: Vector3 = (back - y * back.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _use_the_phone(delta: float) -> void:
	_since += delta
	var up: bool = _on_phone or _since < LOWERS_AFTER
	_arm.goal = 1.0 if up else 0.0
	if _since > ARM_LAG or not _on_phone:
		_elbow.goal = _arm.goal
	_left_over += minf(delta, 0.1)
	while _left_over >= SPRING_STEP:
		_left_over -= SPRING_STEP
		_arm.step(SPRING_STEP)
		_elbow.step(SPRING_STEP)
	var lit: bool = _on_phone or _since < DARK_AFTER
	_light = move_toward(_light, 1.0 if lit else 0.0, delta / (GLOW_COMES if lit else GLOW_GOES))
	_show_the_phone()


func _show_the_phone() -> void:
	_phone.visible = _light > 0.0 or _arm.value > 0.05
	_head.basis = Basis(Vector3.BACK, HEAD_TILT * clampf(_arm.value, 0.0, 1.1))
	var shoulder := Transform3D(Basis(Quaternion.IDENTITY.slerp(_upper_up, clampf(_arm.value, -0.05, 1.05))), _upper.position)
	_upper.basis = shoulder.basis
	var bend: float = clampf(_elbow.value, 0.0, 1.04) * 2.0
	_fore.basis = Basis(Quaternion.IDENTITY.slerp(_fore_mid, bend) if bend < 1.0 else _fore_mid.slerp(_fore_up, bend - 1.0))
	_fore.position = shoulder * _elbow_from_shoulder
	_ink.set_shader_parameter("strength", GLOW_STRENGTH * _light * lerpf(GLOW_LOW, 1.0, clampf(_arm.value, 0.0, 1.0)))
	_ink.set_shader_parameter("screen_at", _phone.global_transform * SCREEN_OUT)
	_ink.set_shader_parameter("head_at", _head.global_transform * HEAD_MIDDLE)


func _settle() -> void:
	visible = _wanted
	set_process(visible)
	if visible:
		_from = _model.rotation.z
		_clock = 0.0


func _process(delta: float) -> void:
	if visible != _wanted and not _can_be_seen():
		_settle()
	if not visible:
		return
	_use_the_phone(delta)
	_clock += delta
	if _clock > _rest + SHIFT_SECONDS:
		_side = -_side
		_from = _model.rotation.z
		_clock = 0.0
		_rest = _rng.randf_range(REST_MIN, REST_MAX)
	elif _clock > _rest:
		var part: float = smoothstep(0.0, 1.0, (_clock - _rest) / SHIFT_SECONDS)
		_model.rotation.z = lerpf(_from, SHIFT * _side, part)


func _can_be_seen() -> bool:
	if not is_inside_tree():
		return false
	var gate: Node3D = get_node_or_null(door) as Node3D
	if gate != null and bool(gate.call("is_shut")):
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	# A box round him against every side of the picture, so it holds for any screen shape.
	for side: Plane in camera.get_frustum():
		var nearest: float = INF
		for x: float in [-WIDE - MARGIN, WIDE + MARGIN]:
			for y: float in [-MARGIN, TALL + MARGIN]:
				nearest = minf(nearest, side.distance_to(global_position + camera.global_basis.x * x + Vector3(0, y, 0)))
		if nearest > 0.0:
			return false
	return true
