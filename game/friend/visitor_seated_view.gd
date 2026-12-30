class_name VisitorSeatedView
extends VisitorView
## Micke in a chair: slid down in it, with his legs straight out over the floor. Put the node on the floor
## under the middle of the seat. He looks round, talks and fidgets as when he stands.

const SEAT := 0.51               ## the height of his hips, a little above the cushion
const BACK := 0.14                ## and how far out he has slid: his head is under the middle of the hood
const SLUMP := deg_to_rad(-15.0) ## his back follows the chair's
## His left arm lies on the arm of the chair, with the hand over the end of it. From the floor under the seat.
const ARM_REST := Vector3(0.290, 0.694, 0.150)
const ELBOW_OUT := Vector3(0.45, -0.35, -1.0)       ## and the elbow stands out behind
const WRIST_L := Vector3(0.020, -0.263, 0.094)      ## from the elbow, as the model holds it
const HAND_BACK_L := Vector3(0.9, 0.0, 0.35)        ## and which way the back of that hand faces there

var _boot_r: Node3D              ## a part of its own that never moves when he stands
var _boot_r_rest: Vector3
var _hair: ShaderMaterial        ## his hair, when it is blown
var _blown: float = 0.0
var _blows: bool = false


func _ready() -> void:
	_boot_r = find_child("BootR", true, false) as Node3D
	_boot_r_rest = _boot_r.position
	super()
	for node: Node in _parts["Head"].find_children("*", "MeshInstance3D", true, false) + [_parts["Head"]]:
		var mesh: Mesh = (node as MeshInstance3D).mesh if node is MeshInstance3D else null
		if mesh == null:
			continue
		for i: int in mesh.get_surface_count():
			var was: Material = (node as MeshInstance3D).get_active_material(i)
			if was != null and was.resource_name == "MickeHair":
				_hair = (load("res://game/friend/materials/MickeHairBlown.tres") as ShaderMaterial).duplicate() as ShaderMaterial
				(node as MeshInstance3D).set_surface_override_material(i, _hair)


## The hood over him runs, or stops. He is startled by it, and then he makes the best of it. `at_once` for a room
## where it has been running all the time.
func set_blown(on: bool, at_once: bool = false) -> void:
	if on == _blows:
		return
	_blows = on
	if at_once:
		_blown = 1.0 if on else 0.0
		return
	# Down with the head and up again, and then a look at whoever did it.
	_pitch.push(3.4 if on else 1.2)
	_sway.push(0.25 if on else -0.1)
	_arm_fwd.goal = -0.45 if on else -0.05
	_elbow.goal = -1.25 if on else -0.3
	_hand_left = 1.7 if on else 0.4
	_look(listener, Vector2.ZERO)
	_next_act = 2.6


func is_blown() -> bool:
	return _blows


func _process(delta: float) -> void:
	super(delta)
	_blown = move_toward(_blown, 1.0 if _blows else 0.0, delta / (1.2 if _blows else 2.4))
	if _hair != null:
		_hair.set_shader_parameter("blown", _blown)


## Nothing hangs down beside him: the chair is there. So he keeps hold of the stopwatch.
func _move_hand() -> void:
	super()
	_hold.goal = 1.0


func _pose() -> void:
	super()
	# The legs have their origins at the ankles, so the hips are a leg's length above them.
	var ankle: float = _rest["LegL"].y
	var hips := Vector3(0, ankle + LEG_LENGTH, 0)
	var seat := Vector3(0, SEAT, BACK)
	# Everything above the hips leans back round them, and comes down with them.
	var upper: Transform3D = Transform3D(Basis(Vector3.RIGHT, SLUMP), seat) * Transform3D(Basis.IDENTITY, -hips)
	for part_name: String in ["Torso", "Head", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "HandR"]:
		_parts[part_name].transform = upper * _parts[part_name].transform
	_pose_left_arm()
	# Straight legs from the hips to the floor, the heels down and the toes up, one foot further out to the side.
	var bent: float = -acos(clampf((SEAT - ankle) / LEG_LENGTH, 0.0, 1.0))
	for side: String in ["L", "R"]:
		var out: float = 0.16 if side == "L" else -0.05
		var turn: Basis = Basis(Vector3.UP, out) * Basis(Vector3.RIGHT, bent)
		var hip: Vector3 = seat + Vector3(_rest["Leg" + side].x * 0.8, 0, 0)
		var leg := Transform3D(turn, hip - turn * Vector3(0, LEG_LENGTH, 0))
		_parts["Leg" + side].transform = leg
		if side == "L":
			_parts["BootL"].transform = leg * Transform3D(Basis(Vector3.RIGHT, minf(_toe.value, 0.0)), _rest["BootL"] - _rest["LegL"])
		else:
			_boot_r.transform = leg * Transform3D(Basis.IDENTITY, _boot_r_rest - _rest["LegR"])


## From the shoulder to the arm of the chair, and up from there when he talks with that hand.
func _pose_left_arm() -> void:
	var shoulder: Vector3 = _parts["UpperArmL"].position
	var lift: float = maxf(-_elbow.value, 0.0)
	var ahead: float = maxf(-_arm_fwd.value, 0.0)
	var wrist: Vector3 = ARM_REST + Vector3(-_elbow_in.value * 0.10 * minf(lift * 2.0, 1.0), lift * 0.20 + ahead * 0.16, ahead * 0.22)
	var upper_rest: Vector3 = _rest["ForearmL"] - _rest["UpperArmL"]
	var first: float = upper_rest.length()
	var second: float = WRIST_L.length()
	var line: Vector3 = wrist - shoulder
	var far: float = clampf(line.length(), absf(first - second) + 0.001, first + second - 0.001)
	var way: Vector3 = line.normalized()
	var side: Vector3 = (ELBOW_OUT - way * ELBOW_OUT.dot(way)).normalized()
	var along: float = (first * first - second * second + far * far) / (2.0 * far)
	var elbow: Vector3 = shoulder + way * along + side * sqrt(maxf(first * first - along * along, 0.0))
	var hand_up: Vector3 = Vector3.UP.lerp(Vector3(0.5, 0.6, 0.6), minf(lift, 1.0))
	_parts["UpperArmL"].transform = Transform3D(_turned(upper_rest, Vector3.RIGHT, elbow - shoulder, Vector3.RIGHT), shoulder)
	_parts["ForearmL"].transform = Transform3D(_turned(WRIST_L, HAND_BACK_L, wrist - elbow, hand_up), elbow)


## Turns what pointed along `was` with `was_side` to one side, so that it points along `now` with `now_side` there.
static func _turned(was: Vector3, was_side: Vector3, now: Vector3, now_side: Vector3) -> Basis:
	return _frame(now, now_side) * _frame(was, was_side).inverse()


static func _frame(line: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = line.normalized()
	var x: Vector3 = (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
