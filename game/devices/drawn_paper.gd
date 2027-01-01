class_name DrawnPaper
extends Node3D
## A sheet of paper with something on it, as a thing in the room: a letter, a note, the side of an envelope. What is on it is drawn once, by a Control that knows
## how, and is a picture on the paper after that. It decides nothing.
##
## Seen from its own +Z, with +Y up along the sheet and its middle at the origin. A letter that has been folded once has its fold across the middle. fold = 1 is
## folded together with the writing inside, and 0 is flat.

const ACROSS := 8
const DOWN := 6                     ## for each half
const FOLDED := deg_to_rad(179.2)
const THICK := 0.00022

var paper_size := Vector2(0.210, 0.297)
## The face and the back, as they lie on the paper. The picture is made when the paper is in the tree.
var face: Control
var reverse: Control
var plain := Color("ebe6d8")
var folds: bool = false
var bow: float = 0.0016              ## how far it stands out in the middle of each half, metres
var fold: float = 0.0:
	set(value):
		fold = clampf(value, 0.0, 1.0)
		if _lower != null:
			_lower.rotation.x = -FOLDED * fold

var _upper: Node3D
var _lower: Node3D
var _face: StandardMaterial3D
var _back: StandardMaterial3D
var _is_drawn: bool = false
var _again: bool = false


static func make(size: Vector2, its_face: Control, its_reverse: Control = null, can_fold: bool = false, colour := Color("ebe6d8")) -> DrawnPaper:
	var paper := DrawnPaper.new()
	paper.paper_size = size
	paper.face = its_face
	paper.reverse = its_reverse
	paper.folds = can_fold
	paper.plain = colour
	return paper


func _ready() -> void:
	_face = _paper_material()
	_back = _paper_material()
	_upper = _half(true)
	_lower = _half(false)
	fold = fold
	draw_again()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for drawing: Control in [face, reverse]:
			if is_instance_valid(drawing) and drawing.get_parent() == null:
				drawing.free()


## Something else stands on it now.
func draw_again() -> void:
	_again = true
	if is_inside_tree() and not _is_drawn:
		_draw_them()


func _paper_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = plain
	material.roughness = 0.92
	material.metallic_specular = 0.25
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	give_fibres(material, 0.10)
	return material


static var _fibres: NoiseTexture2D


## Paper is felt together out of fibres, and up close the light finds them. The same picture is under all of them.
static func give_fibres(material: StandardMaterial3D, strong: float) -> void:
	if _fibres == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.085
		noise.fractal_octaves = 4
		noise.fractal_gain = 0.62
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 18.0
		_fibres = NoiseTexture2D.new()
		_fibres.width = 512
		_fibres.height = 512
		_fibres.seamless = true
		_fibres.as_normal_map = true
		_fibres.bump_strength = 3.0
		_fibres.generate_mipmaps = true
		_fibres.noise = noise
	material.normal_enabled = true
	material.normal_texture = _fibres
	material.normal_scale = strong


## One after the other. What is on them comes a picture or two after the paper itself.
func _draw_them() -> void:
	_is_drawn = true
	while _again and is_inside_tree():
		_again = false
		for pair: Array in [[face, _face], [reverse, _back]]:
			var drawing := pair[0] as Control
			if drawing == null or DisplayServer.get_name() == "headless":
				continue
			var picture: ImageTexture = await _picture_of(drawing)
			if picture != null:
				(pair[1] as StandardMaterial3D).albedo_texture = picture
				(pair[1] as StandardMaterial3D).albedo_color = Color.WHITE
	_is_drawn = false


func _picture_of(drawing: Control) -> ImageTexture:
	var view := SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = false
	view.size = Vector2i(drawing.size)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	view.add_child(drawing)
	drawing.queue_redraw()
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self):
		return null
	var picture: Image = view.get_texture().get_image()
	view.remove_child(drawing)
	view.queue_free()
	if picture == null or picture.is_empty():
		return null
	picture.convert(Image.FORMAT_RGB8)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _half(is_upper: bool) -> Node3D:
	var half := Node3D.new()
	half.name = "Upper" if is_upper else "Lower"
	add_child(half)
	for side: int in 2:
		var part := MeshInstance3D.new()
		part.name = "Face" if side == 0 else "Back"
		part.mesh = _mesh(is_upper, side == 0)
		part.material_override = _face if side == 0 else _back
		half.add_child(part)
	return half


## A half of the sheet. It is a little bent the way paper is that somebody has had in a pocket or an envelope, and flat along the fold.
func _mesh(is_upper: bool, is_face: bool) -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var high: float = paper_size.y * 0.5
	var out_by: float = THICK if is_face else -THICK
	for row: int in DOWN + 1:
		for column: int in ACROSS + 1:
			var u: float = float(column) / float(ACROSS)
			var v: float = float(row) / float(DOWN)          # 0 at the fold, 1 at the edge
			var away: float = bow * (sin(PI * minf(v * 1.1, 1.0)) * (0.6 + 0.4 * sin(PI * u)) + 0.5 * v * v * (u - 0.3))
			var y: float = high * v * (1.0 if is_upper else -1.0)
			var on: float = 0.5 - 0.5 * v * (1.0 if is_upper else -1.0)
			out.set_uv(Vector2(u if is_face else 1.0 - u, on))
			var slope: float = bow * PI * cos(PI * minf(v * 1.1, 1.0)) / high * (1.0 if is_upper else -1.0)
			var normal := Vector3(0.0, -slope, 1.0).normalized()
			out.set_normal(normal if is_face else -normal)
			out.set_tangent(Plane(1.0 if is_face else -1.0, 0.0, 0.0, 1.0))
			out.add_vertex(Vector3((u - 0.5) * paper_size.x, y, away + out_by))
	for row: int in DOWN:
		for column: int in ACROSS:
			var a: int = row * (ACROSS + 1) + column
			var b: int = a + ACROSS + 1
			var turned: bool = is_upper == is_face
			for index: int in ([a, b, b + 1, a, b + 1, a + 1] if turned else [a, b + 1, b, a, a + 1, b + 1]):
				out.add_index(index)
	return out.commit()
