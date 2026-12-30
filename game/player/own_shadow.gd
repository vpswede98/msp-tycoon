class_name OwnShadow
extends Node3D
## The body of the player, as a shadow and nothing else. It stands under the eyes: head, back, arms and legs, in one shape that is
## never drawn itself. It has no collider and is nothing one can click on.
##
## It follows from what is there already. The head is where the eyes are, the feet stay where they were put down until the body has
## gone on, and the hands are where the player's own hands are in the picture. So walking, bending down, a ladder, a chair and a
## box in the arms are not poses of their own. When the eyes have been lent to something that has no body, there is no shadow at all.
##
## Whoever shows own hands is in the group GROUP and has own_hands(): where the right and the left one are, Vector3.INF for none.
## With carried_box() too, what is between them gets its shadow here: [Transform3D, AABB], or empty.

const MODEL := preload("res://assets/models/own_body.glb")
const GROUP := &"own_hands"
const LAYER := 1 << 11         ## what it is on. The torch in the player's own hand leaves it out: see HandTorch
const PIECES: PackedStringArray = ["Hips", "Chest", "Head", "ThighL", "ShinL", "FootL", "UpperL", "LowerL", "HandL", "ThighR", "ShinR", "FootR", "UpperR", "LowerR", "HandR"]

## The lengths, as make_own_body.py has them.
const HIP := 0.92
const SPINE := 0.55            ## from the hips to the base of the neck
const THIGH := 0.42
const SHIN := 0.42
const ANKLE := 0.08
const UPPER := 0.285
const LOWER := 0.262
const PALM := 0.075            ## from the wrist to the middle of the hand
const LEG_OUT := 0.095
const ARM_OUT := 0.200
const SHOULDER_DOWN := 0.06    ## from the base of the neck
const EYES := Vector3(0, 0.15, -0.08)   ## from the base of the neck

const SQUAT := 0.36            ## how high the hips are when he is all the way down
const SQUAT_BACK := 0.22
const SEAT := 0.53
const GIVES := 0.06            ## metres the hips go down for a long stride
const STRETCHES := 1.45        ## on a ladder an arm or a leg gets this much longer, as the arms in the picture do: see LadderHands.bend
const LIFTS := 0.09            ## how high a foot comes in a step
const SHUFFLES := 0.10         ## standing, a foot is moved when it is this far from where it should be
const TURNED := 0.55           ## or turned as much as this
const LOST := 1.1              ## further than this he has been moved, and has not walked
const ON_RUNG := Vector3(0, 0.075, 0.10)   ## the ankle from the rung, up and out
## How far a joint moves before the shadow follows, in metres, from Low to Ultra. A lamp draws its shadows again each time.
const FOLLOWS: Array[float] = [0.012, 0.006, 0.003, 0.0015]


class Foot:
	var at := Vector3.ZERO       # the ankle
	var yaw: float = 0.0
	var from := Vector3.ZERO
	var from_yaw: float = 0.0
	var part: float = 1.0        # of the step. 1 when it stands
	var rung: int = 0

	func lift() -> void:
		from = at
		from_yaw = yaw
		part = 0.0

	func stand(where: Vector3, turned: float) -> void:
		at = where
		yaw = turned
		part = 1.0


## Where each piece is, in the world. X is the body's left, Y up and Z ahead, as the model has them.
var pose: Dictionary[String, Transform3D] = {}

var _player: Player
var _camera: Camera3D
var _skeleton: Skeleton3D
var _shape: MeshInstance3D
var _box: MeshInstance3D
var _feet: Array[Foot] = [Foot.new(), Foot.new()]     # left and right
var _facing: float = 0.0
var _was := Vector3.INF
var _speed := Vector3.ZERO
var _sits: float = 0.0
var _climbs: bool = false
var _shown: Dictionary[String, Transform3D] = {}


func _ready() -> void:
	_player = get_parent() as Player
	_camera = _player.camera()
	top_level = true
	# After everybody who moves the hands.
	process_priority = 100
	_skeleton = Skeleton3D.new()
	add_child(_skeleton)
	_shape = MeshInstance3D.new()
	_shape.mesh = joined()
	_only_a_shadow(_shape)
	_shape.custom_aabb = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 3.6, 2.4))
	var skin := Skin.new()
	for i: int in PIECES.size():
		_skeleton.add_bone(PIECES[i])
		skin.add_bind(i, Transform3D.IDENTITY)
	_skeleton.add_child(_shape)
	_shape.skin = skin
	_shape.skeleton = NodePath("..")
	_box = MeshInstance3D.new()
	_box.mesh = BoxMesh.new()
	_only_a_shadow(_box)
	add_child(_box)
	visible = false


static func _only_a_shadow(what: MeshInstance3D) -> void:
	var both_sides := StandardMaterial3D.new()
	both_sides.cull_mode = BaseMaterial3D.CULL_DISABLED
	what.material_override = both_sides
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	what.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	what.layers = LAYER


## All the pieces as one shape. Each is moved by a bone of its own, so a lamp has one thing to draw and not fifteen.
static func joined() -> ArrayMesh:
	var model: Node = MODEL.instantiate()
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i: int in PIECES.size():
		var part: MeshInstance3D = model.find_child(PIECES[i], true, false) as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			var from: Array = part.mesh.surface_get_arrays(surface)
			var first: int = points.size()
			for point: Vector3 in from[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				points.append(point)
				bones.append_array([i, 0, 0, 0])
				weights.append_array([1.0, 0.0, 0.0, 0.0])
			for corner: int in from[Mesh.ARRAY_INDEX] as PackedInt32Array:
				corners.append(first + corner)
	model.free()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Whether there is a body to see the shadow of: the eyes are the player's own, or he sits.
func is_there() -> bool:
	return _camera.is_current() and _player.is_visible_in_tree() and (not _player.is_away() or _player.is_sitting())


func _process(delta: float) -> void:
	if not is_there():
		visible = false
		_was = Vector3.INF
		return
	update(delta)
	_show()


## Everything but the picture.
func update(delta: float) -> void:
	var eye: Transform3D = _camera.global_transform
	var look: Vector3 = eye.basis.get_euler()
	var is_new: bool = _was == Vector3.INF
	var ladder: Dictionary = _player.ladder()
	_sits = move_toward(_sits, 1.0 if _player.is_away() else 0.0, delta / 0.45)
	var floor_at: Vector3 = _player.global_position
	if _sits > 0.0:
		floor_at = floor_at.lerp(Vector3(eye.origin.x, floor_at.y, eye.origin.z), smoothstep(0.0, 1.0, _sits))
	if delta > 0.0:
		var now: Vector3 = Vector3.ZERO if is_new else (floor_at - _was) / delta
		now.y = 0.0
		_speed = Vector3.ZERO if now.length() > 6.0 else _speed.lerp(now, 1.0 - exp(-14.0 * delta))
	_was = floor_at
	var faces: float = look.y
	if not ladder.is_empty():
		var out: Vector3 = ladder["out"]
		faces = atan2(out.x, out.z)
	_facing = faces if is_new else lerp_angle(_facing, faces, 1.0 - exp(-7.0 * delta))
	var body := Basis(Vector3.UP, _facing)
	var ahead: Vector3 = -body.z
	if ladder.is_empty():
		_walk(floor_at - ahead * 0.08, body, delta, is_new)
	else:
		_step_up(ladder, body, delta, is_new or not _climbs)
	_climbs = not ladder.is_empty()
	_build(eye, look, body, floor_at, ladder)


# ---------------------------------------------------------------------------
# The feet

func _ground(at: Vector3) -> float:
	return float(_player.ground.call(at)) if _player.ground.is_valid() else _player.global_position.y


func _side(foot: int) -> float:
	return -1.0 if foot == 0 else 1.0


func _walk(centre: Vector3, body: Basis, delta: float, is_new: bool) -> void:
	var fast: float = _speed.length()
	var goes: bool = fast > 0.25 and _sits < 0.01
	var stride: float = Player.STEP_LENGTH * clampf(fast / Player.WALK_SPEED, 0.45, 1.25)
	var seconds: float = clampf(stride / maxf(fast, 0.01), 0.22, 0.60) if goes else 0.26
	# Sitting, they are under the edge of the table.
	centre -= body.z * 0.40 * smoothstep(0.0, 1.0, _sits)
	var rest: Array[Vector3] = []
	for i: int in 2:
		var at: Vector3 = centre + body.x * _side(i) * LEG_OUT
		rest.append(Vector3(at.x, _ground(at) + ANKLE, at.z))
	for i: int in 2:
		if is_new or _flat(_feet[i].at - rest[i]).length() > LOST:
			_feet[i].stand(rest[i], _facing)
	if _feet[0].part >= 1.0 and _feet[1].part >= 1.0:
		var next: int = -1
		if goes:
			# The one that is left behind.
			var way: Vector3 = _speed / fast
			next = 0 if (_feet[0].at - rest[0]).dot(way) < (_feet[1].at - rest[1]).dot(way) else 1
		else:
			var most: float = 1.0
			for i: int in 2:
				var off: float = maxf(_flat(_feet[i].at - rest[i]).length() / SHUFFLES, absf(angle_difference(_feet[i].yaw, _facing)) / TURNED)
				if off > most:
					most = off
					next = i
		if next >= 0:
			_feet[next].lift()
	for i: int in 2:
		var foot: Foot = _feet[i]
		if foot.part >= 1.0:
			continue
		foot.part = minf(1.0, foot.part + delta / seconds)
		var to: Vector3 = rest[i]
		if goes:
			to += _speed * seconds * (1.0 - foot.part) + _speed / fast * stride * 0.5
			to.y = _ground(to) + ANKLE
		var part: float = smoothstep(0.0, 1.0, foot.part)
		foot.at = foot.from.lerp(to, part) + Vector3.UP * LIFTS * sin(part * PI)
		foot.yaw = lerp_angle(foot.from_yaw, _facing, part)


## A foot for the even rungs and one for the odd ones, as with the hands.
func _step_up(ladder: Dictionary, body: Basis, delta: float, is_new: bool) -> void:
	var up: float = (_player.climbed_so_far() - float(ladder["first"])) / float(ladder["rung"])
	for i: int in 2:
		var foot: Foot = _feet[i]
		var wanted: int = maxi(2 * roundi((up - i) * 0.5) + i, i)
		if is_new:
			foot.lift()
			foot.rung = wanted
		elif wanted != foot.rung and foot.part >= 1.0 and _feet[1 - i].part >= 1.0:
			foot.lift()
			foot.rung = wanted
		foot.part = minf(1.0, foot.part + delta / 0.34)
		var out: Vector3 = ladder["out"]
		var to: Vector3 = (ladder["foot"] as Vector3) + (ladder["way"] as Vector3) * (float(ladder["first"]) + float(ladder["rung"]) * foot.rung)
		to += body.x * _side(i) * LEG_OUT + out * ON_RUNG.z + Vector3.UP * ON_RUNG.y
		var part: float = smoothstep(0.0, 1.0, foot.part)
		foot.at = foot.from.lerp(to, part) + (out * 0.06 + Vector3.UP * 0.03) * sin(part * PI)
		foot.yaw = lerp_angle(foot.from_yaw, _facing, part)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


# ---------------------------------------------------------------------------
# From the head and the feet to all of it

func _build(eye: Transform3D, look: Vector3, body: Basis, floor_at: Vector3, ladder: Dictionary) -> void:
	var ahead: Vector3 = -body.z
	# A head turns so far on its neck, and bows less than the eyes do.
	var turned: float = clampf(angle_difference(_facing, look.y), -1.5, 1.5)
	var head := Basis(Vector3.UP, _facing + turned) * Basis(Vector3.RIGHT, clampf(look.x * 0.7, -0.9, 0.6))
	var neck: Vector3 = eye.origin - head * EYES
	var down: float = _player.crouch_amount()
	var wish: Vector3 = floor_at - ahead * (0.08 + SQUAT_BACK * down) + Vector3.UP * lerpf(HIP, SQUAT, down)
	if not ladder.is_empty():
		wish = floor_at + ahead * 0.12 + Vector3.UP * (HIP - 0.04)
	wish = wish.lerp(Vector3(neck.x, floor_at.y + SEAT, neck.z) - ahead * 0.03, smoothstep(0.0, 1.0, _sits))
	var hips: Vector3 = neck + (wish - neck).normalized() * SPINE
	hips.y = maxf(hips.y, floor_at.y + 0.20)
	var hang: Vector3 = hips
	for again: int in 3:
		for i: int in 2:
			var socket: Vector3 = hips + body.x * _side(i) * LEG_OUT
			var far: Vector3 = _feet[i].at - socket
			if far.length() > (THIGH + SHIN) * 0.995:
				hips += far.normalized() * (far.length() - (THIGH + SHIN) * 0.995)
	# Never out of the jacket: in a long stride the heel comes off the ground instead.
	hips = hang + (hips - hang).limit_length(GIVES)
	var back: Vector3 = (neck - hips).normalized()
	var chest: Basis = _along(back, Basis(Vector3.UP, turned * 0.25) * ahead)
	pose["Head"] = Transform3D(Basis(-head.x, head.y, -head.z), neck)
	pose["Chest"] = Transform3D(chest, neck)
	pose["Hips"] = Transform3D(_along(back.lerp(Vector3.UP, 0.5).normalized(), ahead), hips)
	var hands: Array = _hands_at()
	for i: int in 2:
		var letter: String = "LR"[i]
		var foot: Foot = _feet[i]
		var toes: Vector3 = -Basis(Vector3.UP, foot.yaw).z
		var socket: Vector3 = hips + body.x * _side(i) * LEG_OUT
		var longer: float = 1.0 if ladder.is_empty() else clampf(socket.distance_to(foot.at) / (THIGH + SHIN) + 0.01, 1.0, STRETCHES)
		var knee: Vector3 = _bend(socket, foot.at, THIGH * longer, SHIN * longer, toes + body.x * _side(i) * 0.12)[0]
		var ankle: Vector3 = knee + (foot.at - knee).limit_length(SHIN * longer)
		pose["Thigh" + letter] = Transform3D(_along(socket - knee, toes, longer), socket)
		pose["Shin" + letter] = Transform3D(_along(knee - ankle, toes, longer), knee)
		# On the way forward the toes hang down a little.
		pose["Foot" + letter] = Transform3D(_along(Vector3.UP + toes * 0.35 * sin(foot.part * PI), toes), ankle)
		var shoulder: Vector3 = neck + chest * Vector3(-_side(i) * ARM_OUT, -SHOULDER_DOWN, 0)
		var palm: Vector3 = hands[i]
		if palm == Vector3.INF:
			palm = _hanging(i, shoulder, body, down, foot, floor_at)
		var reach: Vector3 = (palm - shoulder).normalized()
		var wrist: Vector3 = palm - reach * PALM
		var arm: float = 1.0 if ladder.is_empty() else clampf(shoulder.distance_to(wrist) / (UPPER + LOWER) + 0.01, 1.0, STRETCHES)
		var bent: Array[Vector3] = _bend(shoulder, wrist, UPPER * arm, LOWER * arm, Vector3.DOWN * 0.8 - ahead * 0.5 + body.x * _side(i) * 0.55)
		pose["Upper" + letter] = Transform3D(_along(shoulder - bent[0], ahead, arm), shoulder)
		pose["Lower" + letter] = Transform3D(_along(bent[0] - bent[1], ahead, arm), bent[0])
		var fingers: Vector3 = (palm - bent[1]).normalized().lerp((bent[1] - bent[0]).normalized(), 0.5)
		pose["Hand" + letter] = Transform3D(_along(-fingers, ahead), bent[1])


## Where a hand is that has nothing to do: beside the leg, and ahead when the leg on the other side is. On the knee when he is down,
## and on the table when he sits.
func _hanging(i: int, shoulder: Vector3, body: Basis, down: float, foot: Foot, floor_at: Vector3) -> Vector3:
	var ahead: Vector3 = -body.z
	var swing: float = clampf((foot.at - floor_at).dot(ahead) + 0.08, -0.4, 0.4) * (1.0 - down) * (1.0 - _sits) if not _climbs else 0.0
	var beside: Vector3 = shoulder + Vector3.DOWN * (0.60 - absf(swing) * 0.15) + ahead * (0.05 - swing * 0.75) + body.x * _side(i) * 0.05
	var on_knee: Vector3 = pose["Shin" + "LR"[i]].origin + Vector3.UP * 0.07 + ahead * 0.02
	var on_table: Vector3 = Vector3(shoulder.x, floor_at.y + 0.79, shoulder.z) + ahead * 0.42 - body.x * _side(i) * 0.05
	return beside.lerp(on_knee, down).lerp(on_table, smoothstep(0.0, 1.0, _sits))


## Left and right, where the player's own hands are seen.
func _hands_at() -> Array:
	var out: Array = [Vector3.INF, Vector3.INF]
	for holder: Node in get_tree().get_nodes_in_group(GROUP):
		var there: Array = holder.call("own_hands")
		for i: int in 2:
			if there[1 - i] != Vector3.INF:
				out[i] = there[1 - i]
	if _player.hand_at != Vector3.INF:
		out[1] = _player.hand_at
	return out


## Y along `up`, Z as near to `front` as it gets, and `longer` along Y.
static func _along(up: Vector3, front: Vector3, longer: float = 1.0) -> Basis:
	var y: Vector3 = up.normalized()
	var x: Vector3 = y.cross(front)
	if x.length() < 0.01:
		x = y.cross(front + Vector3(0.03, 0.05, 0.03))
	x = x.normalized()
	return Basis(x, y * longer, x.cross(y))


## Two bones from `a` toward `b`: where the joint is and where the end gets to.
static func _bend(a: Vector3, b: Vector3, first: float, second: float, toward: Vector3) -> Array[Vector3]:
	var way: Vector3 = (b - a).normalized()
	var far: float = clampf(a.distance_to(b), absf(first - second) + 0.02, (first + second) * 0.999)
	var along: float = (first * first - second * second + far * far) / (2.0 * far)
	var out: Vector3 = toward - way * toward.dot(way)
	out = out.normalized() if out.length() > 0.001 else way.cross(Vector3.RIGHT).normalized()
	return [a + way * along + out * sqrt(maxf(first * first - along * along, 0.0)), a + way * far]


# ---------------------------------------------------------------------------

func _show() -> void:
	var box: Array = []
	for holder: Node in get_tree().get_nodes_in_group(GROUP):
		if holder.has_method("carried_box") and box.is_empty():
			box = holder.call("carried_box")
	_box.visible = not box.is_empty()
	if visible and not _has_moved():
		return
	visible = true
	_shown = pose.duplicate()
	var home := Transform3D(Basis.IDENTITY, _player.global_position)
	_skeleton.global_transform = home
	var to_home: Transform3D = home.affine_inverse()
	for i: int in PIECES.size():
		_skeleton.set_bone_pose(i, to_home * pose[PIECES[i]])
	if not box.is_empty():
		# A little smaller than what is carried, and inside it: a shadow on its own cardboard would be black spots from so near.
		var size: AABB = box[1]
		var inside := Vector3(maxf(size.size.x - 0.05, size.size.x * 0.4), maxf(size.size.y - 0.05, size.size.y * 0.4), maxf(size.size.z - 0.05, size.size.z * 0.4))
		_box.global_transform = (box[0] as Transform3D) * Transform3D(Basis.from_scale(inside), size.get_center())


func _has_moved() -> bool:
	for piece: String in PIECES:
		if pose[piece].origin.distance_to(_shown[piece].origin) > FOLLOWS[LampShadows.level]:
			return true
	return pose["Head"].basis.z.distance_to(_shown["Head"].basis.z) > 0.05 or pose["Chest"].basis.z.distance_to(_shown["Chest"].basis.z) > 0.03
