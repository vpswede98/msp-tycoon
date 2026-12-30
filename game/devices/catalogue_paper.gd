class_name CataloguePaper
extends Node3D
## The catalogue from Gävle as a thing: four stapled pages, folded back so that the five lots Jocke has ringed are up. What the player has written in
## it can be seen on it. The node lies under its middle, with +Y out of the paper and the page's right along +X.

const A4 := Vector2(0.210, 0.297)
const PIXELS := 1.0            ## of the page's own size
const CELLS := Vector2i(10, 14)

var _view: SubViewport
var _page: CataloguePage
var _print: StandardMaterial3D
var _shown: int = 0
var _was: String = ""


func _init() -> void:
	name = "CataloguePaper"


func _ready() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(CataloguePage.SIZE * PIXELS)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_page = CataloguePage.new(CataloguePage.Leaf.LOTS)
	_page.scale = Vector2.ONE * PIXELS
	_view.add_child(_page)
	var blank := _paper(CataloguePage.PAGE)
	# The pages under it are not quite edge to edge.
	for one: Array in [[0.0004, 1.1, Vector2(0.0022, -0.0010)], [0.0010, -0.5, Vector2(-0.0014, 0.0012)], [0.0016, 0.3, Vector2(0.0006, 0.0004)]]:
		_add_sheet(float(one[0]), float(one[1]), one[2] as Vector2, 0.0006, blank)
	_print = _paper(Color.WHITE)
	_print.albedo_color = CataloguePage.PAGE
	var top: MeshInstance3D = _add_sheet(0.0022, 0.0, Vector2.ZERO, 0.0095, _print)
	top.name = "Page"
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("9a9ea0")
	steel.metallic = 0.8
	steel.roughness = 0.35
	for along: float in [-0.070, 0.074]:
		var staple := MeshInstance3D.new()
		var wire := BoxMesh.new()
		wire.size = Vector3(0.0006, 0.0006, 0.0115)
		staple.mesh = wire
		staple.material_override = steel
		staple.position = Vector3(-A4.x * 0.5 + 0.0012, 0.0036, along)
		add_child(staple)


static func _paper(colour: Color) -> StandardMaterial3D:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = colour
	paper.roughness = 0.94
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return paper


## One page. It has been read and folded, so it bulges at the fold, and its lower right corner stands up by `curl` metres.
func _add_sheet(high: float, turned: float, aside: Vector2, curl: float, paper: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: int in CELLS.y + 1:
		for x: int in CELLS.x + 1:
			var at := Vector2(float(x) / float(CELLS.x), float(y) / float(CELLS.y))
			var corner: float = pow(clampf(at.x + at.y - 1.25, 0.0, 1.0) / 0.75, 1.7) * curl
			var fold: float = exp(-at.x * 9.0) * 0.0016
			tool.set_uv(at)
			tool.add_vertex(Vector3((at.x - 0.5) * A4.x, high + corner + fold, (at.y - 0.5) * A4.y))
	var wide: int = CELLS.x + 1
	for y: int in CELLS.y:
		for x: int in CELLS.x:
			var a: int = y * wide + x
			for corner: int in [a, a + 1, a + wide, a + 1, a + wide + 1, a + wide]:
				tool.add_index(corner)
	tool.generate_normals()
	var sheet := MeshInstance3D.new()
	sheet.mesh = tool.commit()
	sheet.material_override = paper
	sheet.position = Vector3(aside.x, 0, aside.y)
	sheet.rotation_degrees.y = turned
	add_child(sheet)
	return sheet


## Its picture is taken again when something has been written in it, and kept with smaller copies of itself, so that the print does not flicker.
func show_catalogue(auction: Dictionary) -> void:
	var now: String = str([auction["seen"], auction["password_text"]])
	if now == _was:
		return
	_was = now
	_shown += 1
	var mine: int = _shown
	_page.show_page(auction)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or mine != _shown:
		return
	var picture: Image = _view.get_texture().get_image()
	if picture == null or picture.is_empty():
		return  # nothing is drawn without a screen
	picture.generate_mipmaps()
	_print.albedo_texture = ImageTexture.create_from_image(picture)
	_print.albedo_color = Color.WHITE
