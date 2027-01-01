class_name CableView
extends Node3D
## One patch cable in the room: two plugs and the cable between them. Either end can be
## in a socket or in the player's hand. The cable hangs, and settles when it is let go.

const PLUG_SCENE := "res://assets/models/rj45_plug.glb"
const RADIUS := 0.0027
const SEAT_DEPTH := 0.011
const TubeScript := preload("res://game/cables/cable_run.gd")

var cable_id: int = -1
var colour: Color = Color("8a8f93"):
	set(value):
		colour = value
		if _material != null:
			_material.albedo_color = value
var port_a: String = ""
var port_b: String = ""

var radius: float = RADIUS

var _plugs: Array[Node3D] = []
var _plug_scene: String = PLUG_SCENE
var _over := Transform3D.IDENTITY
var _goes_over: bool = false
var _bare: Array[bool] = [false, false]  # this end goes on into a wall, or to another house, and has no plug here
var _targets: Array[Transform3D] = [Transform3D(), Transform3D()]
var _seated: Array[bool] = [false, false]
var _pull: Array[float] = [0.0, 0.0]      # how far each plug is out of its socket, metres
var _slack: float = 0.2                   # extra length factor, animated so the cable settles
var _slack_speed: float = 0.0
var _slack_goal: float = 0.16
var _tube: MeshInstance3D
var _material: StandardMaterial3D
var _dirty: bool = true
var _run: PackedVector3Array = PackedVector3Array()   # the way the cable is drawn, from end 0 to end 1
var _laid_out: int = -1                   # which cases it was laid round


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = colour
	_material.roughness = 0.55
	_tube = MeshInstance3D.new()
	_tube.material_override = _material
	_tube.top_level = true
	add_child(_tube)
	_make_plugs()


## What sits on its ends, when it is not a network cable of copper.
func throw_shadow(on: bool) -> void:
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func use_plug(scene: String) -> void:
	if scene == _plug_scene:
		return
	_plug_scene = scene
	for plug: Node3D in _plugs:
		plug.queue_free()
	_plugs.clear()
	if _material != null:
		_make_plugs()
	_dirty = true


func _make_plugs() -> void:
	var scene: PackedScene = load(_plug_scene) as PackedScene
	for i: int in 2:
		var plug: Node3D = scene.instantiate() as Node3D
		plug.visible = not _bare[i]
		plug.top_level = true
		add_child(plug)
		_plugs.append(plug)
		_tint_boot(plug)


func _tint_boot(node: Node) -> void:
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			if material != null and material.resource_name == "CableBoot":
				instance.set_surface_override_material(surface, _material)
	for child: Node in node.get_children():
		_tint_boot(child)


## Put an end in a socket. `mouth` is the socket mouth in world space. With `click`, the
## plug goes in the way a hand does it: latch first, then seated.
func seat(end: int, mouth: Transform3D, click: bool) -> void:
	_goes_over = false
	_set_bare(end, false)
	_targets[end] = mouth
	_seated[end] = true
	if click:
		_pull[end] = 0.03
		var tween: Tween = create_tween()
		tween.tween_method(_set_pull.bind(end), 0.03, 0.004, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.04)
		tween.tween_method(_set_pull.bind(end), 0.004, 0.0, 0.035)
	else:
		_pull[end] = 0.0
	_dirty = true


## This end is somewhere else. What is seen here comes out of the wall at `from`, along its +Z.
func run_out_of(end: int, from: Transform3D) -> void:
	_set_bare(end, true)
	_targets[end] = from
	_seated[end] = true
	_pull[end] = 0.0
	_dirty = true


func _set_bare(end: int, bare: bool) -> void:
	_bare[end] = bare
	if end < _plugs.size():
		_plugs[end].visible = not bare


## While it is held it goes out over this point, along +Z: the front edge of the box it comes from.
func goes_over(edge: Transform3D) -> void:
	_over = edge
	_goes_over = true


## Hold an end in the hand. Call every frame with where the hand is.
func hold(end: int, hand: Transform3D) -> void:
	if _bare[end]:
		_set_bare(end, false)
	if _seated[end]:
		_seated[end] = false
		_slack = 0.03
	_targets[end] = _targets[end].interpolate_with(hand, 0.35) if _targets[end] != Transform3D() else hand
	_dirty = true


## Let the cable drop into its hanging shape with a little bounce.
func settle() -> void:
	_slack = 0.02
	_slack_speed = 0.0
	_dirty = true


## The middle of the plug at this end, in the world.
func plug_middle(end: int) -> Vector3:
	return _plugs[end].global_transform * Vector3(0, 0, 0.026) if end < _plugs.size() else _targets[end].origin


func is_seated(end: int) -> bool:
	return _seated[end]


## The cable's path from end 0 to end 1 in world space, for packets to follow.
func path() -> PackedVector3Array:
	return _points()


## The first bit of the cable as it is seen, from the plug at this end and `long` metres on.
func from_plug(end: int, long: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var left: float = long
	for i: int in _run.size():
		var at: Vector3 = _run[i if end == 0 else _run.size() - 1 - i]
		if not out.is_empty():
			left -= out[-1].distance_to(at)
		out.append(at)
		if left <= 0.0:
			break
	return out


func _set_pull(value: float, end: int) -> void:
	_pull[end] = value
	_dirty = true


func _process(delta: float) -> void:
	# A damped spring on the slack makes the cable swing down and settle.
	# A picture that took long must not throw it: such a spring gets wilder from steps that are too large.
	delta = minf(delta, 0.03)
	var force: float = (_slack_goal - _slack) * 90.0 - _slack_speed * 9.0
	if absf(_slack_goal - _slack) > 0.0005 or absf(_slack_speed) > 0.0005:
		_slack_speed += force * delta
		_slack += _slack_speed * delta
		_dirty = true
	if _laid_out != CableMath.laid_out:
		_laid_out = CableMath.laid_out
		_dirty = true
	if not _dirty or _plugs.size() < 2:
		return
	_dirty = false
	for end: int in 2:
		var xform: Transform3D = _targets[end]
		var depth: float = (_depth(end) if _seated[end] and not _bare[end] else 0.0) - _pull[end]
		xform.origin -= xform.basis.z * depth
		_plugs[end].global_transform = xform
	_run = TubeScript.smooth_path(_points(), 0.02)
	_tube.mesh = _mesh_along(_run)
	_tube.global_transform = Transform3D.IDENTITY


## How far the plug at this end goes into its socket.
func _depth(_end: int) -> float:
	return SEAT_DEPTH


## What the cable itself looks like, along the way it is drawn.
func _mesh_along(run: PackedVector3Array) -> ArrayMesh:
	return TubeScript.build_tube(run, radius, 6)


## Too stiff to hang in a point: out of a wall it falls straight, and goes round in a bow below the plug, unless that hangs loose with its cable upwards.
var falls: bool = false


func _exit(end: int) -> Vector3:
	if _bare[end]:
		return _plugs[end].global_position
	var out: Node3D = _plugs[end].find_child("Cable_Out", true, false) as Node3D
	if out != null:
		return out.global_position
	return _plugs[end].global_position + _plugs[end].global_basis.z * 0.04


func _points() -> PackedVector3Array:
	var a: Vector3 = _exit(0)
	var b: Vector3 = _exit(1)
	if _goes_over:
		var edge: Vector3 = _over.origin
		edge.y = clampf(a.y, edge.y, edge.y + 0.16)
		var way: Vector3 = _over.basis.z
		var middle: Vector3 = a.lerp(edge, 0.5) + Vector3.DOWN * 0.05
		return PackedVector3Array([a, a + _plugs[0].global_basis.z * 0.05, middle, edge + way * 0.03, edge - way * 0.03, b + _plugs[1].global_basis.z * 0.04, b])
	if falls and _bare[1] and _seated[0] and _plugs[0].global_basis.z.y < 0.5:
		return CableMath.fall(a, _plugs[0].global_basis.z, b, _plugs[1].global_basis.z)
	var length: float = a.distance_to(b) * (1.0 + maxf(_slack, 0.0)) + 0.10
	return CableMath.hang(a, _plugs[0].global_basis.z, b, _plugs[1].global_basis.z, length, radius)
