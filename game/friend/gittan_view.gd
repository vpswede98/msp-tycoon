class_name GittanView
extends ClinicPeople
## Gittan in the empty half of her house. She stands with her arms folded, a hand round each elbow,
## and goes over everything with her eyes before she says yes. Used like ClinicPeople.

## The render layer only she is on, for the light below.
const OWN_LAYER := 1 << 16
## The plait goes with the head where it begins and lies on her shoulder further down. For each place between its
## links, how much of it is the head's.
const WITH_HEAD: Array[float] = [1.0, 0.88, 0.64, 0.36, 0.15, 0.05, 0.0, 0.0, 0.0, 0.0]
const SWING := 0.016     ## how far the loose end is left behind when she turns, for each radian a second

var _plait: Array[Node3D] = []
var _ends: Array[Vector3] = []   ## the places between the links, in the model
var _swing: JockeStandingView.Spring
var _yaw_before: float = 0.0


func _init() -> void:
	who = Who.GITTAN


func _begin() -> void:
	_look_away = Vector2(0.3, 0.05)
	_swing = _spring(1.7, 0.35)
	for i: int in WITH_HEAD.size() - 1:
		_plait.append(_parts["Plait%d" % (i + 1)])
		_ends.append(_plait[i].position)
	_ends.append(_rest["PlaitEnd"])
	# The room has one lamp left. This is what the wallpaper throws back at her, and nothing else
	# receives it (see "Characters" in docs/ART_DIRECTION.md).
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= OWN_LAYER
	var light := OmniLight3D.new()
	light.name = "WallpaperBounce"
	light.light_color = Color("d6d0c2")
	light.light_energy = 0.35
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.light_indirect_energy = 0.0
	light.light_cull_mask = OWN_LAYER
	light.shadow_enabled = false
	light.omni_range = 4.0
	light.omni_attenuation = 0.8
	light.position = Vector3(-0.8, 1.9, 1.6)
	add_child(light)


func _process(delta: float) -> void:
	if delta > 0.0:
		_swing.goal = clampf((_yaw.value - _yaw_before) / delta * SWING, -0.05, 0.05)
	_yaw_before = _yaw.value
	super(delta)


func _pose() -> void:
	super()
	var body: Transform3D = _parts["Torso"].transform * Transform3D(Basis.IDENTITY, -_rest["Torso"])
	var head: Transform3D = _parts["Head"].transform * Transform3D(Basis.IDENTITY, -_rest["Head"])
	var now: Array[Vector3] = []
	for i: int in _ends.size():
		var loose: float = clampf(float(i - 5) / 4.0, 0.0, 1.0)
		now.append((body * _ends[i]).lerp(head * _ends[i], WITH_HEAD[i]) + body.basis.x * _swing.value * loose * loose)
	for i: int in _plait.size():
		var part: float = (WITH_HEAD[i] + WITH_HEAD[i + 1]) / 2.0
		var turn := Basis(body.basis.get_rotation_quaternion().slerp(head.basis.get_rotation_quaternion(), part))
		var was: Vector3 = (turn * (_ends[i + 1] - _ends[i])).normalized()
		_plait[i].transform = Transform3D(Basis(Quaternion(was, (now[i + 1] - now[i]).normalized())) * turn, now[i])


func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.28:
		_shift(0.010, 0.024)
		_next_act = _rng.randf_range(2.4, 6.0)
	elif pick < 0.52:
		# the ceiling, the corners, the floor by the sink: slowly, and one at a time
		_look(null, Vector2(_rng.randf_range(-0.9, 0.9), [-0.34, 0.05, 0.42][_rng.randi_range(0, 2)] as float))
		_next_act = _rng.randf_range(1.8, 4.2)
	elif pick < 0.70:
		_look(player, Vector2(0.0, 0.05))
		_next_act = _rng.randf_range(1.6, 3.8)
	elif pick < 0.86:
		_look(player, Vector2(0.0, 0.5))
		_hug()
		_next_act = _rng.randf_range(1.5, 3.0)
	else:
		_look(beside, Vector2(-0.6, 0.1))
		_next_act = _rng.randf_range(1.4, 3.4)


## She takes a new hold round her elbows: the shoulders come up and are let down again.
func _hug() -> void:
	_shrug.push(0.14)
	for side: String in SIDES:
		var arm: Arm = _arms[side]
		arm.rest()
		arm.push(Vector3(-arm.out * 0.10, 0.02, 0.03))


func _beat() -> void:
	var right: Arm = _arms["R"]
	var pick: float = _rng.randf()
	_next_beat = _rng.randf_range(0.9, 2.2)
	if right.springs[0].goal != right.wrist.x:
		right.rest()                      # said, and folded again
	elif pick < 0.38:
		# One hand comes out, palm up: there it is, take it or leave it.
		right.go(Vector3(-0.150, 1.170 + _rng.randf_range(-0.02, 0.05), 0.330), Vector3(0.12, 0.10, 1.0), Vector3(-0.35, -1.0, 0.1))
		right.push(Vector3(-0.35, 0.0, 0.5))
		_next_beat = _rng.randf_range(0.8, 1.7)
	elif pick < 0.75:
		_pitch.push(_rng.randf_range(0.5, 1.0))
	else:
		_tilt.goal = _rng.randf_range(-0.07, 0.07)
