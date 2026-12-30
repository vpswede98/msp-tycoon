class_name SketchPaper
extends Node3D
## The player's drawing of a place, as it lies there on a clipboard: the same drawing as the sheet that opens,
## made by the sheet itself. The node lies on the paper, with +Y out of it and the drawing's right along +X.

const WIDE := 0.262            ## the drawing on the paper, in metres. Its height follows
const PIXELS := 0.75           ## of the sheet's own size

var _sheet: SketchSheet
var _view: SubViewport
var _ink: ShaderMaterial
var _shown: int = 0


func _ready() -> void:
	_sheet = SketchSheet.new()
	_view = SubViewport.new()
	_view.size = Vector2i(SketchSheet.SIZE * PIXELS)
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var board: Control = _sheet.board_alone()
	board.scale = Vector2.ONE * PIXELS
	board.size = SketchSheet.SIZE
	_view.add_child(board)
	var quad := PlaneMesh.new()
	quad.size = Vector2(WIDE, WIDE * SketchSheet.SIZE.y / SketchSheet.SIZE.x)
	_ink = ShaderMaterial.new()
	_ink.shader = preload("res://game/materials/shaders/pen_on_paper.gdshader")
	var page := MeshInstance3D.new()
	page.name = "Page"
	page.mesh = quad
	page.material_override = _ink
	page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	page.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	page.visible = false
	add_child(page)


func _exit_tree() -> void:
	_shown += 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_sheet):
		_sheet.free()


## Draw the place as it is now. The picture is taken once and kept with smaller copies of itself, so that the
## thin lines do not flicker from across the room.
func show_place(place: String, state: Dictionary) -> void:
	_sheet.lay_out(place, state)
	_shown += 1
	var mine: int = _shown
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or mine != _shown:
		return
	var picture: Image = _view.get_texture().get_image()
	if picture == null or picture.is_empty():
		return  # nothing is drawn without a screen
	picture.generate_mipmaps()
	_ink.set_shader_parameter("drawing", ImageTexture.create_from_image(picture))
	(get_node("Page") as Node3D).visible = true


## Every word that is on the paper.
func words() -> Array[Dictionary]:
	return _sheet.words_on_it()
