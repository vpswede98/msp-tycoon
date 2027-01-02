class_name MonitorScreen
extends Node3D
## Puts a live PC screen on the "Screen" surface of the monitor model below this node,
## and lets the player use it by sitting in front of it: mouse and keys are passed to
## the screen's own interface.

## What the PCs that are not in the garage are called on their own screens.
const HOST_NAMES: Dictionary[String, String] = {"k_rec": "reception", "k_treat": "treatment", "k_xray": "x-ray", "k_guest": "zeb-laptop", "o_pc": "office-pc", "o_pc2": "gittan", "b_pc": "barbro-pc", "bb_pc": "packbord", "m_pc": "KONTOR", "m_saw": "SAGHUS", "s_office": "kansli", "s_copier": "kopiator", "t_laptop": "micke-pc"}

@export var device_id: String = "pc1"
@export var screen_pixels: Vector2i = Vector2i(1280, 1024)
@export var brightness: float = 1.5
@export var sit_fov: float = 38.0
## False when someone else is sitting at it.
@export var usable: bool = true
## Pixels of the tube the picture does not reach: left and top, then right and bottom.
@export var border: Vector4 = Vector4.ZERO

signal lit_changed(level: float)  ## how bright the picture is, 0 without power to 1

const WAKE_SECONDS := 1.4  ## from the power to a picture
## A picture is drawn again when something on it redraws, moves, comes or goes, which is heard at once. It is
## also drawn this often, should something change that tells nobody.
const LOOK_AGAIN := 0.5
const IN_USE := 1.0  ## seconds it is drawn every frame after the player's mouse or keys

var screen: PcScreen

var _viewport: SubViewport
var _top_left: Vector3
var _top_right: Vector3
var _bottom_left: Vector3
var _surface: MeshInstance3D
var _picture: StandardMaterial3D
var _powered: bool = true
var is_restarting: bool = false        ## dark for a moment, and back by itself. Set by whoever restarts the computer
var _waking: Tween
var _spot: Interactable
var _in_use: float = 0.0
var _since_drawn: float = 0.0
var _level: float = 1.0                ## 0 without power to 1
var _eyes: float = 1.0                 ## how far open the player's eyes are, 1 by day


## What somebody called this PC when it was new. It stands at its prompt and at the foot of its screen.
static func name_of(id: String) -> String:
	return str(HOST_NAMES.get(id, id.replace("s_pc", "sal-").replace("pc", "pc-")))


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = screen_pixels
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.gui_embed_subwindows = true
	add_child(_viewport)
	screen = PcScreen.new()
	screen.host_name = name_of(device_id)
	screen.position = Vector2(border.x, border.y)
	screen.size = Vector2(screen_pixels) - Vector2(border.x + border.z, border.y + border.w)
	_viewport.add_child(screen)
	_listen_to(screen)

	_surface = find_child("Screen", true, false) as MeshInstance3D
	if _surface == null:
		push_error("MonitorScreen: the monitor model has no part called Screen.")
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.02, 0.02, 0.025)
	material.roughness = 0.22
	# The room is mirrored faintly in the glass. The lamps themselves are not: the tubes in the
	# ceiling would lie as a white haze over the title bars for whoever sits here.
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.emission_enabled = true
	material.emission_texture = _viewport.get_texture()
	material.emission_energy_multiplier = brightness
	_surface.material_override = material
	_picture = material
	if is_inside_tree():
		_find_corners()
	set_notify_transform(true)

	if not usable:
		return
	var spot := Interactable.new()
	spot.kind = "pc"
	spot.target = device_id
	spot.radius = 0.2
	spot.reach = 1.7
	spot.faces_out = true
	spot.name = "UseScreen"
	add_child(spot)
	_spot = spot
	var right: Vector3 = (_top_right - _top_left).normalized()
	var up: Vector3 = (_top_left - _bottom_left).normalized()
	spot.global_transform = Transform3D(Basis(right, up, right.cross(up)), centre())
	# The frame round the glass belongs to it.
	var screen := Vector3(_top_right.distance_to(_top_left), _top_left.distance_to(_bottom_left), 0.0) + Vector3(0.14, 0.16, 0.08)
	spot.rest_box = AABB(-screen * 0.5, screen)


## A room has several screens and mostly nothing happens on them, so a quiet one is not drawn every frame.
func _process(delta: float) -> void:
	if _viewport == null:
		return
	_mind_the_eyes()
	if _in_use > 0.0:
		_in_use -= delta
		if _in_use <= 0.0:
			draw_again()
		return
	_since_drawn += delta
	if _since_drawn >= LOOK_AGAIN and _powered and is_visible_in_tree():
		draw_again()


## Eyes that are used to the dark would see the picture so bright that its writing fades, as if nothing on it could be pressed.
func _mind_the_eyes() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or not is_visible_in_tree():
		return
	var env: Environment = camera.environment if camera.environment != null else camera.get_world_3d().environment
	var open: float = maxf(env.tonemap_exposure, 1.0) if env != null else 1.0
	if not is_equal_approx(open, _eyes):
		_eyes = open
		_show_picture()


## Somebody has their hands on it: every frame is drawn for a moment.
func use() -> void:
	_in_use = IN_USE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Draw the picture once more, at the end of this frame.
func draw_again() -> void:
	_since_drawn = 0.0
	if _viewport != null and _in_use <= 0.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Hear of every change on the screen, also in what is built on it later.
func _listen_to(node: Node) -> void:
	if node.child_entered_tree.is_connected(_listen_to):
		return
	node.child_entered_tree.connect(_listen_to)
	node.child_exiting_tree.connect(func(_gone: Node) -> void: draw_again())
	var item := node as CanvasItem
	if item != null:
		item.draw.connect(draw_again)
		item.visibility_changed.connect(draw_again)
		item.item_rect_changed.connect(draw_again)
	for child: Node in node.get_children(true):
		_listen_to(child)


## Without power the screen is black glass. It can still be looked at: whether anybody can sit
## down at it is up to the game.
func set_powered(on: bool, at_once: bool = false) -> void:
	if on == _powered:
		return
	_powered = on
	if not on and screen != null:
		screen.restart()
	if _waking != null:
		_waking.kill()
	if not on or at_once or not is_inside_tree():
		_show_lit(1.0 if on else 0.0)
		return
	_waking = create_tween()
	_waking.tween_interval(WAKE_SECONDS)
	_waking.tween_method(_show_lit, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_lit(level: float) -> void:
	_level = level
	_show_picture()
	lit_changed.emit(level)


func _show_picture() -> void:
	if _picture != null:
		_picture.emission_energy_multiplier = brightness * _level / _eyes


## The desk it stands on can be put somewhere else, and then the picture and the chair are there too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _surface != null and is_inside_tree():
		_find_corners()


func _find_corners() -> void:
	var arrays: Array = _surface.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var to_world: Transform3D = _surface.global_transform
	for i: int in vertices.size():
		var point: Vector3 = to_world * vertices[i]
		if uvs[i].distance_to(Vector2(0, 0)) < 0.1:
			_top_left = point
		elif uvs[i].distance_to(Vector2(1, 0)) < 0.1:
			_top_right = point
		elif uvs[i].distance_to(Vector2(0, 1)) < 0.1:
			_bottom_left = point


func centre() -> Vector3:
	return (_top_right + _bottom_left) * 0.5


## Width of the picture divided by its height.
func screen_aspect() -> float:
	return _top_left.distance_to(_top_right) / maxf(_top_left.distance_to(_bottom_left), 0.001)


## Where the player's eyes are when sitting at this screen. `fill` is how much of the
## view's height the picture takes. `shift` moves the picture right of the middle of the
## view, in view heights, to leave room beside it.
func sit_view(fill: float = 0.86, shift: float = 0.0) -> Transform3D:
	var right: Vector3 = (_top_right - _top_left).normalized()
	var up: Vector3 = (_top_left - _bottom_left).normalized()
	var out: Vector3 = right.cross(up)
	var height: float = _top_left.distance_to(_bottom_left)
	var distance: float = (height * 0.5) / tan(deg_to_rad(sit_fov) * 0.5) / fill
	var seen_height: float = 2.0 * distance * tan(deg_to_rad(sit_fov) * 0.5)
	return Transform3D(Basis(right, up, out), centre() + out * distance - right * (shift * seen_height))


## The middle of the picture's top edge.
func top_edge() -> Vector3:
	return (_top_left + _top_right) * 0.5


## Pass an input event from the game window to the screen's interface.
func forward(event: InputEvent, camera: Camera3D) -> void:
	use()
	var mouse := event as InputEventMouse
	if mouse == null:
		_viewport.push_input(event, true)
		return
	var a: Vector2 = camera.unproject_position(_top_left)
	var ux: Vector2 = camera.unproject_position(_top_right) - a
	var vy: Vector2 = camera.unproject_position(_bottom_left) - a
	var p: Vector2 = mouse.position - a
	var det: float = ux.x * vy.y - ux.y * vy.x
	if absf(det) < 0.0001:
		return
	var u: float = (p.x * vy.y - p.y * vy.x) / det
	var v: float = (ux.x * p.y - ux.y * p.x) / det
	var copy: InputEventMouse = mouse.duplicate() as InputEventMouse
	copy.position = Vector2(u * float(screen_pixels.x), v * float(screen_pixels.y))
	copy.global_position = copy.position
	var motion := copy as InputEventMouseMotion
	if motion != null:
		var scale_x: float = float(screen_pixels.x) / maxf(ux.length(), 1.0)
		motion.relative *= scale_x
	_viewport.push_input(copy, true)
