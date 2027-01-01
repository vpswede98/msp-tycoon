class_name HomePad
extends Node3D
## The pad in the player's hands at Sippbacken. What has been looked at, measured or asked is written on it with the pen, low in the view to the right, and then it goes
## down again. With Tab it is held up before the eyes, and a click turns the page. It decides nothing: HomePlay says what stands on it.

const MODEL := "res://assets/models/reporter_pad.glb"
const PEN_HAND := "res://assets/models/own_hand_plug.glb"
const HIGH := 0.203                ## metres
const PAGE_AT := Vector2(-0.0635, 0.097)   ## the upper left corner of the page, from the middle of the pad
const READ := 0.86                 ## of the height of the view
const NOTE := 0.60
const COMES := 0.34                ## seconds
const GOES := 0.30
const STAYS := 1.9                 ## after the last letter
const TURN := 0.26

enum Is { AWAY, NOTING, READING, GOING }

signal began_to_write(seconds: float)
signal turned_page

var state: Is = Is.AWAY
var _eye: Camera3D
var _model: Node3D
var _drawing: HomePadDrawing
var _view: SubViewport
var _hands: DeskHands
var _pen_hand: DeskHands
var _pen: MeshInstance3D
var _pages: Array[Dictionary] = []
var _at: int = 0
var _up: float = 0.0
var _until: float = 0.0
var _turning: float = -1.0
var _turn_to: int = 0
var _on_the_page: float = 0.0       ## how far down the pen is on it


func setup(eye: Camera3D) -> void:
	_eye = eye
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.size = Vector2i(HomePadDrawing.PAGE * HomePadDrawing.MM)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_drawing = HomePadDrawing.new()
	_view.add_child(_drawing)
	_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(_model)
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = _view.get_texture()
	paper.roughness = 0.94
	paper.metallic_specular = 0.2
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var page := MeshInstance3D.new()
	page.name = "Writing"
	var quad := QuadMesh.new()
	quad.size = HomePadDrawing.PAGE / 1000.0
	page.mesh = quad
	page.material_override = paper
	page.position = Vector3(0, PAGE_AT.y - quad.size.y * 0.5, 0.0004)
	_model.add_child(page)
	_pen = MeshInstance3D.new()
	_pen.name = "Pen"
	var body := CylinderMesh.new()
	body.top_radius = 0.0036
	body.bottom_radius = 0.0011
	body.height = 0.135
	body.radial_segments = 8
	body.rings = 1
	_pen.mesh = body
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color("2f4a7d")
	blue.roughness = 0.35
	_pen.material_override = blue
	_model.add_child(_pen)
	_hands = DeskHands.new()
	add_child(_hands)
	_pen_hand = DeskHands.new()
	add_child(_pen_hand)
	JoinedShadow.none(_model)
	_model.visible = false


## What stands on it, all of it.
func show_pages(pages: Array[Dictionary]) -> void:
	_pages = pages
	_at = clampi(_at, 0, _pages.size() - 1)
	_draw()


func page_count() -> int:
	return _pages.size()


func at_page() -> int:
	return _at


func is_up() -> bool:
	return state == Is.READING and _up >= 1.0


func is_read() -> bool:
	return state == Is.READING


## The last `letters` of what stands on this page are written now, while whoever it is looks on.
func write(page: int, letters: int) -> void:
	_at = clampi(page, 0, _pages.size() - 1)
	_turning = -1.0
	var all: int = HomePadDrawing.letters_on(_pages[_at])
	_drawing.written = float(maxi(0, all - letters))
	_draw()
	if state != Is.READING:
		_come(Is.NOTING)
	_until = INF
	began_to_write.emit(float(letters) / HomePadDrawing.LETTERS_A_SECOND)


## Held up, open at this page.
func read(page: int) -> void:
	_at = clampi(page, 0, _pages.size() - 1)
	_drawing.written = -1.0
	_draw()
	_come(Is.READING)


func turn() -> void:
	if _turning >= 0.0 or _pages.size() < 2:
		return
	_turn_to = (_at + 1) % _pages.size()
	_turning = 0.0
	turned_page.emit()


func put_down() -> void:
	if state != Is.AWAY:
		state = Is.GOING
		_hands.leave()
		_pen_hand.leave()


## At once, when the room goes.
func drop() -> void:
	state = Is.AWAY
	_up = 0.0
	_model.visible = false
	_hands.drop()
	_pen_hand.drop()


func _come(to: Is) -> void:
	var was: Is = state
	state = to
	if was == Is.AWAY:
		_up = 0.0
		_model.visible = true
		InArms.light(_model)
	var low: float = -HIGH * 0.5 + 0.026
	var grips: Array[Transform3D] = []
	for side: float in [1.0, -1.0] if to == Is.READING else [-1.0]:
		grips.append(Transform3D(Basis(Vector3.BACK, side * 0.30) * Basis(Vector3.RIGHT, deg_to_rad(78.0)), Vector3(side * 0.057, low, 0.004)))
	if to == Is.READING:
		_hands.hold_with(DeskHands.PLUG, grips)
		_pen_hand.drop()
	elif was != Is.NOTING:
		# The left one holds it, and the right one writes. The first hand of a pair is the right one, so the left has one of its own side.
		_hands.hold_with(DeskHands.PLUG, [Transform3D(Basis.IDENTITY, Vector3(0, -3, 0)), grips[0]] as Array[Transform3D])
		_pen_hand.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_pen.visible = to == Is.NOTING


func _draw() -> void:
	_drawing.page = _pages[_at] if _at < _pages.size() else {}
	_drawing.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Where it is held, seen from the eyes.
func _held_at() -> Transform3D:
	var half: float = tan(deg_to_rad(_eye.fov) * 0.5)
	if state == Is.READING or (state == Is.GOING and not _pen.visible):
		var near: float = HIGH / (READ * 2.0 * half)
		return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Vector3(0, 0.045 * 2.0 * half * near, -near))
	# Low to the right: the view ahead stays free, and what is said has its place in the middle.
	var away: float = HIGH / (NOTE * 2.0 * half)
	var high: float = 2.0 * half * away
	var wide: float = high * _eye.get_viewport().get_visible_rect().size.aspect()
	return Transform3D(Basis(Vector3.UP, deg_to_rad(-9.0)) * Basis(Vector3.RIGHT, deg_to_rad(-14.0)) * Basis(Vector3.BACK, deg_to_rad(-3.0)),
			Vector3(minf(wide * 0.5 - 0.115, high * 0.66), -high * 0.17, -away))


func process(delta: float) -> void:
	if state == Is.AWAY:
		return
	_up = clampf(_up + delta / (COMES if state != Is.GOING else -GOES), 0.0, 1.0)
	if state == Is.GOING and _up <= 0.0:
		InArms.let_go(_model)
		drop()
		return
	_write_on(delta)
	_turn_on(delta)
	var held: Transform3D = _held_at()
	held.origin.y -= (1.0 - smoothstep(0.0, 1.0, _up)) * 0.26
	_model.global_transform = _eye.global_transform * held
	var frame: Transform3D = _model.global_transform
	_hands.follow(frame, _up, _eye)
	if _pen.visible:
		# The pen leans over the hand that holds it, with its point where the last letter ended.
		var mm: Vector2 = _drawing.pen_at()
		var point := Vector3(PAGE_AT.x + mm.x / 1000.0, PAGE_AT.y - mm.y / 1000.0, 0.001)
		var way := Vector3(0.52, -0.30, 0.80).normalized()
		var lift: float = 0.004 if _is_writing() else 0.012
		_pen.transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), point + way * (0.0675 + lift))
		_pen_hand.follow(frame * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(52.0)) * Basis(Vector3.UP, deg_to_rad(16.0)), point + way * 0.030 + Vector3(0.004, -0.006, 0.0)), _up, _eye)


func _is_writing() -> bool:
	return _drawing.written >= 0.0


func _write_on(delta: float) -> void:
	if not _is_writing():
		if state == Is.NOTING and _now() > _until:
			put_down()
		return
	if _up < 0.8:
		return
	_drawing.written += delta * HomePadDrawing.LETTERS_A_SECOND
	if _drawing.written >= float(HomePadDrawing.letters_on(_pages[_at])):
		_drawing.written = -1.0
		_until = _now() + STAYS
	_draw()


## The page goes up over the wire, and the next one was under it all the time.
func _turn_on(delta: float) -> void:
	if _turning < 0.0:
		return
	var before: float = _turning
	_turning += delta / TURN
	if before < 0.5 and _turning >= 0.5:
		_at = _turn_to
		_drawing.written = -1.0
		_draw()
	var page := _model.get_node("Writing") as MeshInstance3D
	var bend: float = sin(PI * clampf(_turning, 0.0, 1.0))
	page.position.z = 0.0004 + 0.02 * bend
	page.rotation.x = -0.35 * bend
	if _turning >= 1.0:
		_turning = -1.0
		page.position.z = 0.0004
		page.rotation.x = 0.0


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
