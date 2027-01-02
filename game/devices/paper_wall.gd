class_name PaperWall
extends Node3D
## The wall where the firm hangs its papers: the drawing of every network it looks after, each the same drawing as
## on the sheet that opens, and what a customer has signed. Which sheets there are is decided by WallSheets, and
## where each hangs is in data/wall.json. Later parts of the game can ask for a customer's sheet with has_sheet()
## and at(); Desk.open_wall_sheet() opens it from anywhere, also on the phone.
##
## The node stands on the floor against the wall: +X to the right, +Y up and +Z out into the room.
##
## A drawing is made once and kept as a picture until something on it changes. So the wall costs no more
## than any other papers.

const WALL_PATH := "res://data/wall.json"
const SHEET := "sheet:"      ## what the target of a sheet that hangs there begins with
const PIN := "pin:"          ## and that of the empty place for one that is in the pocket
const CONTRACT := "contract"
const DRAWING_HIGH := 794.0  ## the sheet of paper within the picture of a drawing: the rest is its shadow
const PAD_BARE := 0.935       ## how light the paper of the pad is that the calls are drawn on
const LETTER := Vector2(900, 1272)
const LETTER_PIXELS := 0.75
const APART := 0.0024        ## between two papers that lie on each other
const PUT_UP := 0.42         ## seconds from the hand to the wall
const ACROSS := 14
const DOWN := 9

@export var which: String = "office"   ## the part of data/wall.json it is

## Made pictures: {sheet: [what it was made from, what is drawn, the picture]}. Whoever makes the wall gives it the
## same one every time, so that nothing is drawn again because the player has been out.
var pictures: Dictionary = {}

static var _places: Dictionary = {}

var _hung: Dictionary[String, MeshInstance3D] = {}
var _tape: MeshInstance3D
var _shade: MeshInstance3D
var _sheet: SketchSheet
var _view: SubViewport
var _letter: LetterPage
var _pad: CallPaper
var _letters: Dictionary = {}
var _state: Dictionary = {}
var _todo: Array[String] = []
var _drawing: bool = false
var _was: int = 0
var _tween: Tween


func _init() -> void:
	_tape = MeshInstance3D.new()
	_tape.name = "Tape"
	_tape.material_override = preload("res://game/materials/MaskingTape.tres")
	_shade = MeshInstance3D.new()
	_shade.name = "Shade"
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.vertex_color_use_as_albedo = true
	_shade.material_override = dark
	for part: MeshInstance3D in [_tape, _shade]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(part)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for thing: Object in [_sheet, _letter, _pad]:
			if is_instance_valid(thing):
				thing.free()


# ---------------------------------------------------------------------------
# What hangs there

## Show what hangs there now. `letters` is what customers have signed: {customer: {"id", "heading", "to", "date", "lines"}}.
func show_wall(state: Dictionary, letters: Dictionary = {}) -> void:
	_state = state
	_letters = letters
	visible = WallSheets.wall_place(state["firm"]) == which
	if not visible:
		return
	var hang: Array[String] = []
	for sheet: String in WallSheets.pinned(state):
		if letters.has(sheet):
			hang.append(CONTRACT + ":" + sheet)
		hang.append(sheet)
	var empty: Array = WallSheets.pocket(state)
	var now: int = hash([hang, empty])
	if now != _was:
		_was = now
		_hang(hang, empty)
	for sheet: String in hang:
		if not _todo.has(sheet) and (pictures.get(sheet, [0]) as Array)[0] != _made_from(sheet):
			_todo.append(sheet)
	if not _drawing and not _todo.is_empty() and is_inside_tree():
		_draw_them()


func has_sheet(sheet: String) -> bool:
	return _hung.has(sheet)


func sheets() -> Array[String]:
	return _hung.keys()


## The middle of a sheet, or of the empty place for it, in the room.
func at(sheet: String) -> Vector3:
	return to_global(_transform_of(sheet).origin)


## True when every sheet shows what it should.
func is_drawn() -> bool:
	return not _drawing and _todo.is_empty()


## It is put up by hand: it comes from where the player holds it, and the tape is pressed on last.
func put_up(sheet: String, from: Vector3) -> void:
	if not _hung.has(sheet):
		return
	var paper: MeshInstance3D = _hung[sheet]
	var there: Transform3D = paper.transform
	var hand := Transform3D(there.basis.rotated(Vector3.UP, 0.25).rotated(Vector3.RIGHT, -0.5), to_local(from))
	paper.transform = hand
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(way: float) -> void: paper.transform = hand.interpolate_with(there, way), 0.0, 1.0, PUT_UP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: paper.transform = there)


# ---------------------------------------------------------------------------
# Where, and how

static func _data() -> Dictionary:
	if _places.is_empty():
		_places = JSON.parse_string(FileAccess.get_file_as_string(WALL_PATH)) as Dictionary
	return _places


## {"at": [right, up], "wide", "lean", "tape", "curl"} for a sheet. One that has no place of its own hangs in the next free one.
func _spot_of(sheet: String) -> Dictionary:
	var part: Dictionary = _data()[which]
	if (part["papers"] as Dictionary).has(sheet):
		return part["papers"][sheet]
	# The strips with one machine have places of their own, so that a drawing never gets one that is too small for it.
	var strip: bool = WallSheets.is_customer(_state, sheet)
	var free: Array = part["next" if strip else "drawings"]
	var others: Array[String] = WallSheets.sheets(_state).filter(func(one: String) -> bool: return WallSheets.is_customer(_state, one) == strip and not (part["papers"] as Dictionary).has(one))
	return free[maxi(others.find(sheet), 0) % free.size()]


func _transform_of(sheet: String) -> Transform3D:
	var spot: Dictionary = _spot_of(sheet)
	return Transform3D(Basis(Vector3.BACK, deg_to_rad(float(spot["lean"]))), Vector3(float(spot["at"][0]), float(spot["at"][1]), 0.0))


func _size_of(sheet: String) -> Vector2:
	var wide: float = float(_spot_of(sheet)["wide"])
	return Vector2(wide, wide * (LETTER.y / LETTER.x if sheet.begins_with(CONTRACT) else _high(sheet) / SketchSheet.SIZE.x))


func _high(sheet: String) -> float:
	if sheet.begins_with(WallSheets.CALL):
		return SketchSheet.SIZE.x * CallPaper.SIZE.y / CallPaper.SIZE.x
	return SketchSheet.STRIP_HIGH if WallSheets.is_customer(_state, sheet) else DRAWING_HIGH


## The room a sheet takes on the wall with its tape and its shadow, and the tape stands up over its upper edge.
static func box_of(spot: Dictionary, size: Vector2) -> Rect2:
	var turned := Transform2D(deg_to_rad(float(spot["lean"])), Vector2(float(spot["at"][0]), float(spot["at"][1])))
	return (turned * Rect2(-size * 0.5, size)).grow_individual(0.012, 0.012, 0.012, 0.045)


## How many papers out from the wall each of them is: only those that reach over others are further out than the first.
static func layers(boxes: Array[Rect2]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in boxes.size():
		var layer: int = 1
		for j: int in i:
			if boxes[i].intersects(boxes[j]):
				layer = maxi(layer, out[j] + 1)
		out.append(layer)
	return out


## The papers it is on, as parts of the whole. It is one, but two customers in the same call have one each.
func _papers_of(sheet: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if sheet.begins_with(WallSheets.CALL):
		for room: Dictionary in _call_drawing(sheet)["rooms"]:
			if room.has("sheet"):
				var rect: Rect2 = CallLayout.rect_of(room["sheet"])
				out.append(Rect2(rect.position / CallPaper.SIZE, rect.size / CallPaper.SIZE))
	return out if not out.is_empty() else [Rect2(0, 0, 1, 1)] as Array[Rect2]


## What is on the paper from one of Zeb's calls, or on the one he made by himself.
func _call_drawing(sheet: String) -> Dictionary:
	return WallSheets.call_drawing(_state["firm"]["zeb"] as Dictionary, sheet.trim_prefix(WallSheets.CALL))


func _hang(hang: Array[String], empty: Array) -> void:
	for sheet: String in _hung.keys():
		if not hang.has(sheet):
			_hung[sheet].queue_free()
			_hung.erase(sheet)
	for old: Node in get_children():
		if old is Interactable:
			old.queue_free()
	var tape := SurfaceTool.new()
	tape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade := SurfaceTool.new()
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boxes: Array[Rect2] = []
	for sheet: String in hang:
		boxes.append(box_of(_spot_of(sheet), _size_of(sheet)))
	var layer: PackedInt32Array = layers(boxes)
	for i: int in hang.size():
		var sheet: String = hang[i]
		var where: Transform3D = _transform_of(sheet).translated(Vector3(0, 0, APART * float(layer[i])))
		if not _hung.has(sheet):
			_hung[sheet] = _make(sheet)
		_hung[sheet].transform = where
		var whole: Vector2 = _size_of(sheet)
		for part: Rect2 in _papers_of(sheet):
			var off: Vector2 = (part.get_center() - Vector2(0.5, 0.5)) * whole
			var there: Transform3D = where.translated_local(Vector3(off.x, -off.y, 0))
			_shade_of(shade, there, part.size * whole)
			_tape_of(tape, there, part.size * whole, _spot_of(sheet), i)
	for i: int in empty.size():
		var sheet: String = str(empty[i])
		# The tape is there already. The paper is not.
		var where: Transform3D = _transform_of(sheet).translated(Vector3(0, 0, 0.0012))
		_tape_of(tape, where, _size_of(sheet), {"tape": "corners"}, i + 40)
		_spot(self, PIN + sheet, where.translated(Vector3(0, 0, 0.01)), _size_of(sheet) * 0.5).name = "Pin_" + sheet
	_tape.mesh = tape.commit() if not hang.is_empty() or not empty.is_empty() else null
	_shade.mesh = shade.commit() if not hang.is_empty() else null


func _make(sheet: String) -> MeshInstance3D:
	var paper := MeshInstance3D.new()
	paper.name = sheet.replace(":", "_").capitalize().replace(" ", "")
	var size: Vector2 = _size_of(sheet)
	paper.mesh = _paper_mesh(size, _spot_of(sheet), Vector2(2.0, 0.5) if sheet.begins_with(CONTRACT) else Vector2(0.377, 2.0) if WallSheets.is_customer(_state, sheet) else Vector2(0.377, 0.494),
			1.0 if sheet.begins_with(CONTRACT) or sheet.begins_with(WallSheets.CALL) else _high(sheet) / SketchSheet.SIZE.y)
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://game/materials/shaders/wall_paper_sheet.gdshader")
	if sheet.begins_with(WallSheets.CALL):
		skin.shader = preload("res://game/materials/shaders/wall_paper_cut.gdshader")
		skin.set_shader_parameter("bare", PAD_BARE)
	if sheet.begins_with(CONTRACT):
		skin.set_shader_parameter("paper", PaperLooks.PAPER)
	elif _spot_of(sheet).has("tone"):
		skin.set_shader_parameter("paper", Color(str(_spot_of(sheet)["tone"])))
	if pictures.has(sheet):
		skin.set_shader_parameter("drawing", pictures[sheet][2])
	paper.material_override = skin
	# It is as good as flat against the wall. What it shades is drawn: see _shade_of().
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(paper)
	_spot(paper, SHEET + sheet, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.004)), size * 0.5).name = "Read"
	return paper


func _spot(parent: Node, target: String, where: Transform3D, half: Vector2) -> Interactable:
	var spot := Interactable.new()
	spot.kind = "thing"
	spot.target = target
	spot.radius = 0.015
	spot.reach = 2.7
	spot.half = half
	spot.faces_out = true
	spot.rest_box = AABB(Vector3(-half.x, -half.y, 0), Vector3(half.x * 2.0, half.y * 2.0, 0.002))
	spot.transform = where
	parent.add_child(spot)
	return spot


## `fold` is where it was folded, across and down, and `shown` how much of the height of the picture is on it.
## A sheet that has been folded and does not lie quite flat: it stands out a little at the folds and between the
## pieces of tape, and a corner that nothing holds curls.
static func _paper_mesh(size: Vector2, spot: Dictionary, fold: Vector2, shown: float) -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curl: String = str(spot.get("curl", ""))
	var tall: Callable = func(u: float, v: float) -> float:
		var z: float = 0.0010 * sin(PI * u) * sin(PI * minf(v * 1.2, 1.0))
		z += 0.0009 * maxf(0.0, 1.0 - absf(u - fold.x) * 5.0) + 0.0009 * maxf(0.0, 1.0 - absf(v - fold.y) * 5.0)
		for corner: Array in [["l", 0.0], ["r", 1.0]]:
			if curl.contains(str(corner[0])):
				var off: float = Vector2((u - float(corner[1])) * size.x, (v - 1.0) * size.y).length()
				z += 0.020 * pow(maxf(0.0, 1.0 - off / 0.10), 1.7)
		return z
	for row: int in DOWN + 1:
		for column: int in ACROSS + 1:
			var u: float = float(column) / float(ACROSS)
			var v: float = float(row) / float(DOWN)
			var high: float = tall.call(u, v)
			var slope := Vector2(tall.call(u + 0.02, v) - tall.call(u - 0.02, v), tall.call(u, v + 0.02) - tall.call(u, v - 0.02)) / 0.04
			out.set_uv(Vector2(u, v * shown))
			out.set_normal(Vector3(-slope.x / size.x, slope.y / size.y, 1.0).normalized())
			out.add_vertex(Vector3((u - 0.5) * size.x, (0.5 - v) * size.y, high))
	for row: int in DOWN:
		for column: int in ACROSS:
			var a: int = row * (ACROSS + 1) + column
			for index: int in [a, a + 1, a + ACROSS + 2, a, a + ACROSS + 2, a + ACROSS + 1]:
				out.add_index(index)
	return out.commit()


## The shadow under the edge of a paper, that nothing else in the room is fine enough to give it.
static func _shade_of(out: SurfaceTool, where: Transform3D, size: Vector2) -> void:
	var inner: Vector2 = size * 0.5 - Vector2(0.004, 0.004)
	var outer: Vector2 = size * 0.5 + Vector2(0.011, 0.011)
	var shift := Vector3(0.002, -0.005, -0.0014)
	var ring: Array[Vector2] = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i: int in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 4]
		for corner: Array in [[a, outer, 0.0], [b, outer, 0.0], [b, inner, 0.42], [a, outer, 0.0], [b, inner, 0.42], [a, inner, 0.42]]:
			var on: Vector2 = (corner[0] as Vector2) * (corner[1] as Vector2)
			out.set_color(Color(0.06, 0.05, 0.04, float(corner[2])))
			out.add_vertex(where * (Vector3(on.x, on.y, 0) + shift))


## Pieces torn off by hand. "corners": one over each upper corner. "top": one in the middle. "side": one above, one at
## the right side. No two are alike.
static func _tape_of(out: SurfaceTool, where: Transform3D, size: Vector2, spot: Dictionary, which_one: int) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 77 + which_one * 31
	var half: Vector2 = size * 0.5
	var pieces: Array[Vector3] = []  # x, y and how it leans
	match str(spot.get("tape", "corners")):
		"corners":
			pieces = [Vector3(-half.x + 0.003, half.y - 0.002, 42.0), Vector3(half.x - 0.005, half.y - 0.003, -38.0)]
		"top":
			pieces = [Vector3(luck.randf_range(-0.02, 0.02), half.y + 0.012, 88.0)]
		"side":
			pieces = [Vector3(half.x * 0.35, half.y + 0.012, 86.0), Vector3(half.x - 0.002, half.y * 0.45, 3.0)]
	for piece: Vector3 in pieces:
		var long: float = luck.randf_range(0.040, 0.056) * 0.5
		var wide: float = 0.0095
		var turned := where * Transform3D(Basis(Vector3.BACK, deg_to_rad(piece.z + luck.randf_range(-7.0, 7.0))), Vector3(piece.x, piece.y, 0.0021))
		var left: Array[Vector3] = []
		var right: Array[Vector3] = []
		for i: int in 5:
			var up: float = -wide + wide * 0.5 * float(i)
			left.append(turned * Vector3(-long + luck.randf_range(-0.0016, 0.0016), up, 0))
			right.append(turned * Vector3(long + luck.randf_range(-0.0016, 0.0016), up, 0))
		out.set_normal(where.basis.z)
		for i: int in 4:
			for corner: Vector3 in [left[i + 1], right[i + 1], right[i], left[i + 1], right[i], left[i]]:
				out.add_vertex(corner)


# ---------------------------------------------------------------------------
# The pictures

## All of the state that can change what stands on a sheet. Whether it did is only known when it has been laid out.
func _made_from(sheet: String) -> int:
	if sheet.begins_with(CONTRACT):
		return hash(_letters[sheet.get_slice(":", 1)])
	if sheet.begins_with(WallSheets.CALL):
		return hash(_call_drawing(sheet))
	var devices: Dictionary = _state["devices"]
	if WallSheets.is_customer(_state, sheet):
		return hash([_state["cables"], _steady(devices[SketchSheet.ROUTER]), _steady(devices[SketchSheet.SERVER]), _state["firm"]["customers"][sheet]["host_name"]])
	var here: Array = []
	for id: String in devices:
		if str(devices[id]["site"]) == sheet:
			here.append([id, _steady(devices[id])])
	var notes: Dictionary = (_state["firm"] as Dictionary).get(sheet, {}) as Dictionary
	return hash([here, _state["cables"], notes.get("looked", []), notes.get("seen_ip", {}), notes.get("was_ip", {})])


## What is set on a device, without what runs with the clock: who has borrowed which address, and since when it is on.
static func _steady(device: Dictionary) -> Array:
	var nets: Array = []
	for net: Dictionary in device.get("nets", []):
		nets.append([net.get("ip", ""), net.get("called", ""), net.get("ports", [])])
	return [device["present"], device.get("name", ""), device.get("model", ""), nets, device["ports"], device.get("wan", {}), device.get("rules", []), device.get("machines", [])]


## One after the other, one in each picture of the game.
func _draw_them() -> void:
	_drawing = true
	if _view == null:
		_get_ready()
	while not _todo.is_empty():
		var sheet: String = _todo.pop_front()
		if not _hung.has(sheet):
			continue
		var from: int = _made_from(sheet)
		var is_letter: bool = sheet.begins_with(CONTRACT)
		var looks: int = from
		var page: CanvasItem = _view.get_child(0)
		if sheet.begins_with(WallSheets.CALL):
			var id: String = sheet.trim_prefix(WallSheets.CALL)
			var drawing: Dictionary = _call_drawing(sheet)
			page = _pad
			_pad.layout.setup(WallSheets.call_things(id))
			_pad.layout.on_paper = bool(drawing.get("paper", false))
			_pad.show_drawing(drawing, true)
		elif is_letter:
			page = _letter
			_letter.show_letter(_letters[sheet.get_slice(":", 1)])
		else:
			_sheet.lay_out(sheet, _state)
			looks = _sheet.looks_like()
		if pictures.has(sheet) and pictures[sheet][1] == looks:
			pictures[sheet][0] = from
			continue
		if DisplayServer.get_name() == "headless":
			pictures[sheet] = [from, looks, null]
			continue
		_view.size = Vector2i(LETTER * LETTER_PIXELS if is_letter else CallPaper.SIZE if page == _pad else SketchSheet.SIZE)
		_view.transparent_bg = page == _pad
		for child: CanvasItem in _view.get_children():
			child.visible = child == page
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			break
		var picture: Image = _view.get_texture().get_image()
		picture.convert(Image.FORMAT_LA8 if page == _pad else Image.FORMAT_L8)
		picture.generate_mipmaps()
		pictures[sheet] = [from, looks, ImageTexture.create_from_image(picture)]
		if _hung.has(sheet):
			(_hung[sheet].material_override as ShaderMaterial).set_shader_parameter("drawing", pictures[sheet][2])
	_drawing = false


func _get_ready() -> void:
	_view = SubViewport.new()
	_view.name = "Drawer"
	_view.transparent_bg = false
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_sheet = SketchSheet.new()
	var board: Control = _sheet.board_alone(true)
	board.size = SketchSheet.SIZE
	_view.add_child(board)
	_letter = LetterPage.new()
	_letter.scale = Vector2.ONE * LETTER_PIXELS
	_letter.size = LETTER
	_view.add_child(_letter)
	_pad = CallPaper.new()
	_pad.layout.words = CallSheet.words()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.focus_mode = Control.FOCUS_NONE
	_view.add_child(_pad)


## A typed letter, with every word it has when it is read.
class LetterPage:
	extends Control

	var _words: Dictionary = {}

	func show_letter(words: Dictionary) -> void:
		_words = words
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5 - 3.0), Color(0.86, 0.86, 0.86), 3.0)
		if _words.is_empty():
			return
		var font: Font = PaperTheme.typewriter_font()
		var dark := Color(0.08, 0.08, 0.08)
		var side: float = 84.0
		var wide: float = size.x - side * 2.0
		draw_string(PaperTheme.ui_font(), Vector2(side, 120), str(_words["heading"]), HORIZONTAL_ALIGNMENT_LEFT, wide, 40, dark)
		draw_line(Vector2(side, 142), Vector2(size.x - side, 142), dark, 2.0)
		var y: float = 206.0
		for line: String in [str(_words["to"]), str(_words["date"]), ""] + (_words["lines"] as Array):
			if line != "":
				draw_multiline_string(font, Vector2(side, y), line, HORIZONTAL_ALIGNMENT_LEFT, wide, 25, -1, dark)
				y += font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, wide, 25).y
			y += 8.0 if line == str(_words["to"]) else 26.0
