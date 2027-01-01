class_name HomeTape
extends Node3D
## The tape measure in the player's right hand at Sippbacken. The end of it is held up by whoever is with us, or hooked where it was clicked when nobody is. The reel
## goes with the player, and the tape lies round the corners between them. At the other end it is drawn tight, held up before the eyes, and read where it goes
## into the reel. How long it is comes from the host.

const CASE := "res://assets/models/measure_case.glb"
const RING := "res://assets/models/measure_ring.glb"
const WIDE := 0.017
const HANGS := 0.018               ## how much it sags, for each metre of a part
const SAGS_MOST := 0.09
const CORNER := 0.03               ## metres it is kept off a corner
const CARRIED := Vector3(0.23, -0.24, -0.48)       ## the handle, seen from the eyes
const READ_AWAY := 0.30
const FOLLOWS := 13.0
const TIGHTENS := 0.55             ## seconds
const WINDS := 0.65
const THROUGH := 2.0               ## nothing hangs higher than this between two rooms, or it would go through what is over the doors
const ROUTE_EVERY := 0.12
const LAYER := 1

enum Is { AWAY, OUT, READ, WINDS_IN }

signal wound_in

var state: Is = Is.AWAY
var from: String = ""              ## where the end of it is
var _eye: Camera3D
var _paths: RoomPaths
var _case: Node3D
var _reel: Node3D
var _mouth: Node3D
var _ring: Node3D
var _band: MeshInstance3D
var _mesh := ImmediateMesh.new()
var _strip: DrawnPaper
var _hands: DeskHands
var _end: Callable                 ## gives where the end is held, in the world
var _up: float = 0.0
var _held := Transform3D.IDENTITY  ## the reel, seen from the eyes
var _route := PackedVector3Array() ## the corners it lies round, from the end
var _shown := PackedVector3Array()
var _next_route: float = 0.0
var _tight := PackedVector3Array() ## the way it was measured, from the end
var _tightened: float = 0.0
var _winds: float = 0.0
var _hidden_ends: Array[RID] = []


func setup(eye: Camera3D, paths: RoomPaths) -> void:
	_eye = eye
	_paths = paths
	_case = (load(CASE) as PackedScene).instantiate() as Node3D
	add_child(_case)
	_reel = _case.find_child("Reel", true, false) as Node3D
	_mouth = _case.find_child("Mouth", true, false) as Node3D
	_ring = (load(RING) as PackedScene).instantiate() as Node3D
	add_child(_ring)
	_band = MeshInstance3D.new()
	_band.name = "Band"
	_band.mesh = _mesh
	_band.top_level = true
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = TapeStrip.CLOTH
	cloth.roughness = 0.8
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_band.material_override = cloth
	add_child(_band)
	_hands = DeskHands.new()
	add_child(_hands)
	JoinedShadow.none(_case)
	_case.visible = false
	_ring.visible = false


func is_out() -> bool:
	return state == Is.OUT


func is_read() -> bool:
	return state == Is.READ


func is_held() -> bool:
	return state in [Is.OUT, Is.READ]


## The end is put here, and the player has the reel. `end` gives where the end is, for as long as somebody holds it. `off` are bodies the tape does not lie on.
func pull_out(spot: String, end: Callable, off: Array[RID]) -> void:
	from = spot
	_end = end
	_hidden_ends = off
	state = Is.OUT
	_up = 0.0
	_route.clear()
	_shown.clear()
	_next_route = 0.0
	_held = Transform3D(Basis.IDENTITY, CARRIED + Vector3(0, -0.35, 0.1))
	_case.visible = true
	_ring.visible = true
	InArms.light(_case)
	_hands.hold_with(DeskHands.POLE, [Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)] as Array[Transform3D])


## The other end of it is here. `way` is how it lies when it is tight, from the end to the reel, and `metres` what it says.
func measure(way: PackedVector3Array, metres: float) -> void:
	state = Is.READ
	_tight = way
	_tightened = 0.0
	if _strip != null:
		_strip.queue_free()
	_strip = DrawnPaper.make(Vector2(TapeStrip.LONG, TapeStrip.HIGH) / 1000.0, TapeStrip.new(metres), null, false, TapeStrip.CLOTH)
	_strip.bow = 0.0004
	add_child(_strip)
	JoinedShadow.none(_strip)
	InArms.light(_strip)


func wind_in() -> void:
	if state in [Is.OUT, Is.READ]:
		state = Is.WINDS_IN
		_winds = 0.0
		_put_strip_away()


func drop() -> void:
	state = Is.AWAY
	from = ""
	_put_strip_away()
	InArms.let_go(_case)
	_case.visible = false
	_ring.visible = false
	_mesh.clear_surfaces()
	_hands.drop()


func _put_strip_away() -> void:
	if _strip != null:
		InArms.let_go(_strip)
		_strip.queue_free()
	_strip = null


# ---------------------------------------------------------------------------

func process(delta: float) -> void:
	if state == Is.AWAY:
		return
	var end: Vector3 = _end.call() as Vector3
	_up = clampf(_up + delta / 0.4, 0.0, 1.0)
	_hold(delta, end)
	match state:
		Is.OUT:
			_next_route -= delta
			if _next_route <= 0.0:
				_next_route = ROUTE_EVERY
				_find_route(end)
			_lay(end, _hanging(end), delta)
		Is.READ:
			_tightened = minf(_tightened + delta / TIGHTENS, 1.0)
			_lay_tight(end)
		Is.WINDS_IN:
			_winds += delta / WINDS
			_reel.rotation.x += delta * 26.0
			if _winds >= 1.0:
				drop()
				wound_in.emit()
				return
			_lay_winding(end)
	var frame: Transform3D = _case.global_transform
	_hands.follow(frame, _up if state != Is.WINDS_IN else 1.0 - smoothstep(0.55, 1.0, _winds), _eye)


## The reel in the hand: low to the right with its mouth towards where the tape goes, or up before the eyes, with its mouth to the left.
func _hold(delta: float, end: Vector3) -> void:
	var goal: Transform3D
	if state == Is.READ:
		var lies := Basis(Vector3.UP, -PI * 0.5)
		goal = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(58.0)) * lies, Vector3.ZERO)
		# So that the mouth, where it is read, is a little to the right of the middle.
		goal.origin = Vector3(0.055, 0.012, -READ_AWAY) - goal.basis * _case.to_local(_mouth.global_position)
	else:
		var to: Vector3 = _eye.global_transform.affine_inverse() * (_route[-1] if not _route.is_empty() else end)
		var turn: float = clampf(atan2(to.x - CARRIED.x, to.z - CARRIED.z), -PI, PI)
		# The mouth looks along +Z in the model. The wrist does not turn further than this from straight ahead.
		var ahead: float = clampf(wrapf(turn - PI, -PI, PI), -0.9, 0.9)
		goal = Transform3D(Basis(Vector3.UP, PI + ahead) * Basis(Vector3.RIGHT, deg_to_rad(8.0)), CARRIED)
		if state == Is.WINDS_IN:
			goal.origin.y -= 0.30 * smoothstep(0.6, 1.0, _winds)
	_held = _held.orthonormalized().interpolate_with(goal, clampf(delta * (FOLLOWS if state != Is.READ else 7.0), 0.0, 1.0))
	var was: Vector3 = _case.global_position
	_case.global_transform = _eye.global_transform * _held
	if state == Is.OUT:
		# It turns as much as the player goes away from the end.
		var out: float = (_case.global_position - was).dot((_case.global_position - end).normalized())
		_reel.rotation.x -= clampf(out, -0.2, 0.2) / 0.047


func _mouth_at() -> Vector3:
	return _mouth.global_position


# ---------------------------------------------------------------------------
# How it lies

## The corners between the end and the reel: the way somebody would walk, drawn tight.
func _find_route(end: Vector3) -> void:
	var mouth: Vector3 = _mouth_at()
	var floor_way: PackedVector3Array = _paths.way(end, mouth)
	_route.clear()
	if _is_free(end, mouth) or floor_way.size() < 2:
		return
	var points := PackedVector3Array([end])
	var long: float = 0.0
	var from_there: Vector3 = Vector3(end.x, 0, end.z)
	for point: Vector3 in floor_way:
		long += from_there.distance_to(point)
		from_there = point
	var gone: float = 0.0
	from_there = Vector3(end.x, 0, end.z)
	for i: int in floor_way.size() - 1:
		gone += from_there.distance_to(floor_way[i])
		from_there = floor_way[i]
		points.append(floor_way[i] + Vector3.UP * minf(lerpf(end.y, mouth.y, gone / maxf(long, 0.01)), THROUGH))
	points.append(mouth)
	for round_again: int in 3:
		for i: int in range(1, points.size() - 1):
			points[i] = _drawn_tight(points[i - 1], points[i], points[i + 1])
	for i: int in range(1, points.size() - 1):
		_route.append(points[i])


## As near the straight line between its neighbours as it comes without going through something.
func _drawn_tight(before: Vector3, point: Vector3, after: Vector3) -> Vector3:
	var straight: Vector3 = Geometry3D.get_closest_point_to_segment(point, before, after)
	straight.y = minf(straight.y, maxf(THROUGH, minf(before.y, after.y)))
	var low: float = 0.0
	var high: float = 1.0
	for i: int in 6:
		var middle: float = (low + high) * 0.5
		var there: Vector3 = point.lerp(straight, middle)
		if _is_free(before, there) and _is_free(there, after):
			low = middle
		else:
			high = middle
	return point.lerp(straight, maxf(low - CORNER / maxf(point.distance_to(straight), 0.05), 0.0))


func _is_free(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < 0.04:
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, b, LAYER)
	ray.exclude = _hidden_ends
	ray.hit_from_inside = false
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Every part of it hangs a little.
func _hanging(end: Vector3) -> PackedVector3Array:
	var corners := PackedVector3Array([end])
	corners.append_array(_route)
	corners.append(_mouth_at())
	var out := PackedVector3Array()
	for i: int in corners.size() - 1:
		var far: float = corners[i].distance_to(corners[i + 1])
		var sag: float = minf(far * HANGS, SAGS_MOST)
		var steps: int = clampi(ceili(far / 0.25), 2, 24)
		for s: int in steps:
			var t: float = float(s) / float(steps)
			out.append(corners[i].lerp(corners[i + 1], t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	out.append(corners[-1])
	return out


func _lay(end: Vector3, points: PackedVector3Array, delta: float) -> void:
	_shown = _even(points)
	_draw_band(_shown)
	_put_ring(end, _shown)
	_reel.rotation.x = fmod(_reel.rotation.x, TAU * 8.0) + delta * 0.0


## It goes from how it hung to how it lies when it is tight, and on to the reel before the eyes.
func _lay_tight(end: Vector3) -> void:
	var there: PackedVector3Array = _even(_tight)
	var now := PackedVector3Array()
	var part: float = smoothstep(0.0, 1.0, _tightened)
	for i: int in there.size():
		now.append(_shown[i].lerp(there[i], part) if _shown.size() == there.size() else there[i])
	if not now.is_empty():
		now[0] = end.lerp(now[0], part)
	# The last bit of it: down from there, past the left edge of what is seen, and into the reel.
	var eye: Transform3D = _eye.global_transform
	var mouth: Vector3 = _mouth_at()
	var along: Vector3 = _mouth.global_basis.z.normalized()
	if _strip != null:
		var face: Vector3 = _mouth.global_basis.y.normalized()
		_strip.global_transform = Transform3D(Basis(-along, face.cross(-along).normalized(), face), mouth + along * (TapeStrip.LONG * 0.0005))
	_draw_band(now)
	_draw_part(PackedVector3Array([now[-1], eye * Vector3(-0.62, 0.10, -0.55), mouth + along * TapeStrip.LONG * 0.001]))
	_put_ring(now[0], now)


## The end comes in along the floor, faster and faster.
func _lay_winding(end: Vector3) -> void:
	var left: PackedVector3Array = _shown if not _shown.is_empty() else PackedVector3Array([end, _mouth_at()])
	var from_index: float = smoothstep(0.0, 1.0, _winds) * float(left.size() - 1)
	var points := PackedVector3Array()
	var first: int = floori(from_index)
	if first + 1 < left.size():
		points.append(left[first].lerp(left[first + 1], from_index - float(first)))
	for i: int in range(first + 1, left.size()):
		points.append(left[i])
	for i: int in points.size():
		points[i].y = lerpf(points[i].y, 0.02, (1.0 - float(i) / float(maxi(points.size() - 1, 1))) * smoothstep(0.0, 0.5, _winds))
	points.append(_mouth_at())
	_draw_band(points)
	_put_ring(points[0], points)


const POINTS := 90
## The same number of points, as far from each other along the whole of it.
static func _even(points: PackedVector3Array) -> PackedVector3Array:
	var long: float = 0.0
	for i: int in points.size() - 1:
		long += points[i].distance_to(points[i + 1])
	var out := PackedVector3Array()
	var i: int = 0
	var gone: float = 0.0
	for p: int in POINTS:
		var want: float = long * float(p) / float(POINTS - 1)
		while i < points.size() - 2 and gone + points[i].distance_to(points[i + 1]) < want:
			gone += points[i].distance_to(points[i + 1])
			i += 1
		var part: float = points[i].distance_to(points[i + 1])
		out.append(points[i].lerp(points[i + 1], clampf((want - gone) / maxf(part, 0.0001), 0.0, 1.0)))
	return out


func _draw_band(points: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	_draw_part(points)


## A flat band, on its edge where it hangs, so that it is seen from the side.
func _draw_part(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
		var up: Vector3 = side.cross(along).normalized()
		_mesh.surface_set_normal(side)
		_mesh.surface_add_vertex(points[i] + up * WIDE * 0.5)
		_mesh.surface_set_normal(side)
		_mesh.surface_add_vertex(points[i] - up * WIDE * 0.5)
	_mesh.surface_end()


func _put_ring(at: Vector3, points: PackedVector3Array) -> void:
	var along: Vector3 = at - points[mini(3, points.size() - 1)]
	if along.length() < 0.001:
		return
	# Its tape goes away along -Z in the game (+Y in the model's script).
	var up: Vector3 = Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.RIGHT
	_ring.global_transform = Transform3D(Basis.looking_at(-along.normalized(), up), at)
