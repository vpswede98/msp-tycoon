extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/auction.tscn: the rooms of Dygnsdata AB in Gävle, a Saturday in late November 2008, when
## everything in them is sold.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_auction.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## Its one idea: everything has a number on it. Three people worked here for ten years and left on a Thursday. The desks
## have been pushed to the walls, and where they stood the carpet is cleaner. Nothing says why it ended. It can be read:
## on the rota, on the price list, on the floor under the slot for the post.
##
## In metres, the floor at y = 0. The room is x -4.60 .. 4.60, z -3.50 .. 3.50 and 2.70 high.
##   -z  the windows and the street (north)        +z  the sink, the clerk and the steel door to the yard
##   -x  the rota, the door to the stairs          +x  the little room with the rack, x 4.72 .. 7.72, z -3.50 .. -1.10
## The yard is one step down, at y = -0.17, from z = 3.80.

const SCENE := "res://game/places/auction.tscn"
const ENVIRONMENT := "res://game/places/auction_environment.tres"
const INK := "res://game/places/auction_ink.res"
const NUMBER_Y := 0.0050               ## on a sticker: the number stands high, so that the red word leaves it readable
const NUMBER_EM := 0.0350
const SOLD_Y := -0.0125
const SOLD_EM := 0.0300
const STICKER := 1.45                  ## times the size of the model: 107 by 75 mm
const RoomScript := preload("res://game/places/auction_room.gd")

const X := 4.60
const Z := 3.50
const HIGH := 2.70
const ROOF := 3.24
const THICK := 0.30
const SX0 := 4.72
const SX1 := 7.72
const SZ1 := -1.10
const YARD := -0.17
const DESK := 0.72
const WORKTOP := 0.90
const TUBE := Color("eef0e2")

## The lamps: [x, z, first tube, second tube]. The row by the windows is off, and one tube is dead.
const LAMPS: Dictionary[String, Array] = {
	"LampA": [-3.0, -1.5, false, false], "LampB": [0.0, -1.5, false, false], "LampC": [3.0, -1.5, false, false],
	"LampD": [-3.0, 1.5, true, true], "LampE": [0.0, 1.5, false, true], "LampF": [3.0, 1.5, true, true],
	"LampServer": [5.4, -2.7, true, false],
}
## The weeks of the rota, and who has each of the four: PO, LE or JO. Written in August for the whole autumn.
const FIRST_WEEK := 36
const ROTA: Array[String] = ["PO LE JO PO LE JO PO LE JO PO LE JO", "LE JO PO LE JO PO LE JO PO LE JO PO", "PO PO LE JO PO PO LE JO PO PO LE JO", "JO PO LE PO JO PO LE PO JO PO LE PO"]
const JONNY_LEFT := 3      # columns: the week 39
const LENA_LEFT := 5       # and the week 41
## Where people stand: [the place while they look at things, what they face, the place while it is sold, what they face].
const PEOPLE: Dictionary[String, Array] = {
	"StandAuctioneer": [Vector3(-0.60, 0.144, -2.40), Vector3(-0.35, 0, 0), Vector3(-0.60, 0.144, -2.40), Vector3(-0.35, 0, 0)],
	"StandClerk": [Vector3(2.45, 0, 2.90), Vector3(2.2, 0, 0), Vector3(2.45, 0, 2.90), Vector3(1.0, 0, 0)],
	"StandJacket": [Vector3(2.70, 0, -0.95), Vector3(4.6, 0, -0.80), Vector3(1.55, 0, -0.28), Vector3(-0.6, 0, -2.4)],
	"StandHarbour": [Vector3(3.36, 0, 0.12), Vector3(4.2, 0, 0.75), Vector3(-1.62, 0, 0.42), Vector3(-0.6, 0, -2.4)],
	"StandPO": [Vector3(-3.18, 0, -2.86), Vector3(-1.2, 0, 0.6), Vector3(-3.18, 0, -2.86), Vector3(-0.9, 0, -1.2)],
	"StandJocke": [Vector3(1.18, 0, 1.78), Vector3(-1.0, 0, 0.4), Vector3(1.22, 0, 1.18), Vector3(-0.6, 0, -2.4)],
	"Crowd1": [Vector3(-0.42, 0, 2.28), Vector3(-0.3, 0, 3.4), Vector3(-1.02, 0, -0.46), Vector3(-0.6, 0, -2.4)],
	"Crowd2": [Vector3(0.44, 0, 2.14), Vector3(0.65, 0, 3.3), Vector3(-0.52, 0, -0.16), Vector3(-0.6, 0, -2.4)],
	"Crowd3": [Vector3(-1.42, 0, 0.62), Vector3(-0.8, 0, 0.35), Vector3(0.66, 0, -0.52), Vector3(-0.6, 0, -2.4)],
	"Crowd4": [Vector3(-0.72, 0, 0.30), Vector3(-1.4, 0, 0.66), Vector3(-2.24, 0, 0.18), Vector3(-0.6, 0, -2.4)],
	"Crowd5": [Vector3(1.10, 0, -2.62), Vector3(1.3, 0, -4.0), Vector3(-0.58, 0, 0.74), Vector3(-0.6, 0, -2.4)],
	"Crowd6": [Vector3(0.52, 0, -0.38), Vector3(-0.6, 0, -2.4), Vector3(2.34, 0, 0.46), Vector3(-0.6, 0, -2.4)],
	"Crowd7": [Vector3(5.62, 0, -1.72), Vector3(6.9, 0, -2.4), Vector3(0.98, 0, 0.36), Vector3(-0.6, 0, -2.4)],
	"Crowd8": [Vector3(-2.62, 0, 1.08), Vector3(-3.6, 0, 3.2), Vector3(-2.72, 0, 1.30), Vector3(-0.6, 0, -2.4)],
}

var _ink: Dictionary[Color, Array] = {}     # what is written by hand or stamped, waiting to be made one mesh for each colour
var _faces: Dictionary[Node3D, TriangleMesh] = {}


func _init() -> void:
	_begin("Auction")
	scene_root.set_script(RoomScript)
	for group: String in ["House", "Things", "ServerRoom", "Walls", "Lots", "Numbers", "Lights", "Places", "Yard", "Street"]:
		_group(group)
	_house()
	_yard_door()
	_west()
	_south()
	_east()
	_middle()
	_server_room()
	_lots()
	_yard()
	_lights()
	_environment()
	_places()
	_collision()
	_flush_ink(_in("Numbers"))
	scene_root.set_meta("walls", PackedStringArray(["NorthWall", "WestWall", "SouthWallA", "SouthWallB", "EastWall", "PartitionA", "PartitionB", "ServerSouth", "ServerEast"]))
	for group: String in ["Things", "ServerRoom", "Lots", "Walls"]:
		for thing: Node in _in(group).get_children():
			if not ["DeskRota", "DeskCartons", "DeskDishes", "Kitchen", "Rack", "LooseDoor"].has(str(thing.name)):
				_quiet(thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_AUCTION result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# Writing on things

## Words that are part of a thing and never change. They are drawn as one mesh for each colour.
func _write(text: String, at: Transform3D, em: float, font: Font, colour: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if not _ink.has(colour):
		_ink[colour] = []
	_ink[colour].append([text, at, em, font, align])


## A line drawn with a pen, from one point to another in the plane of `at`.
func _stroke(at: Transform3D, from: Vector2, to: Vector2, wide: float, colour: Color) -> void:
	if not _ink.has(colour):
		_ink[colour] = []
	_ink[colour].append([[from, to], at, wide, null, 0])


func _flush_ink(parent: Node) -> void:
	var mesh := ArrayMesh.new()
	for colour: Color in _ink:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var index := PackedInt32Array()
		for entry: Array in _ink[colour]:
			var at: Transform3D = entry[1] as Transform3D
			var out: Vector3 = at.basis.z.normalized()
			var first: int = points.size()
			if entry[0] is Array:
				var a: Vector2 = entry[0][0] as Vector2
				var b: Vector2 = entry[0][1] as Vector2
				var side: Vector2 = (b - a).normalized().orthogonal() * float(entry[2]) * 0.5
				for corner: Vector2 in [a - side, b - side * 0.6, b + side * 0.6, a + side]:
					points.append(at * Vector3(corner.x, corner.y, 0.0002))
					normals.append(out)
				index.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
				continue
			var words := TextMesh.new()
			words.text = entry[0] as String
			words.font = entry[3] as Font
			words.font_size = 48
			words.pixel_size = float(entry[2]) / 48.0
			words.depth = 0.0
			words.curve_step = 3.0
			words.horizontal_alignment = int(entry[4]) as HorizontalAlignment
			words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var arrays: Array = words.surface_get_arrays(0)
			for point: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				points.append(at * point)
				normals.append(out)
			for one: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				index.append(first + one)
		var all: Array = []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = points
		all[Mesh.ARRAY_NORMAL] = normals
		all[Mesh.ARRAY_INDEX] = index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _plain(colour, 0.7))
	ResourceSaver.save(mesh, INK, ResourceSaver.FLAG_COMPRESS)
	var made := MeshInstance3D.new()
	made.mesh = load(INK) as Mesh
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_add(parent, made, "Ink")


## Where something from `from` toward `toward` meets a thing, in the room: +Z is straight out of its surface and +Y as far up as that allows.
func _touch(thing: Node3D, from: Vector3, toward: Vector3, turn: float = 0.0) -> Transform3D:
	var to_scene: Transform3D = _to_scene(thing)
	if not _faces.has(thing):
		var all := PackedVector3Array()
		for part: Node in [thing] + thing.find_children("*", "MeshInstance3D", true, false):
			var mesh := part as MeshInstance3D
			if mesh == null or mesh.mesh == null:
				continue
			var at := Transform3D.IDENTITY
			var up: Node = mesh
			while up != thing:
				at = (up as Node3D).transform * at if up is Node3D else at
				up = up.get_parent()
			all.append_array(at * mesh.mesh.get_faces())
		var shape := TriangleMesh.new()
		shape.create_from_faces(all)
		_faces[thing] = shape
	var into: Transform3D = to_scene.affine_inverse()
	var hit: Dictionary = _faces[thing].intersect_ray(into * from, (into.basis * (toward - from)).normalized())
	if hit.is_empty():
		push_error("Nothing of %s is met from %s toward %s" % [thing.name, from, toward])
		return Transform3D(Basis.IDENTITY, toward)
	var z: Vector3 = (to_scene.basis * (hit["normal"] as Vector3)).normalized()
	if z.dot(from - toward) < 0.0:
		z = -z
	var high: Vector3 = Vector3.UP if absf(z.y) < 0.8 else (toward - from).slide(Vector3.UP).normalized()
	var x: Vector3 = high.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.BACK, deg_to_rad(turn)), to_scene * (hit["position"] as Vector3))


func _to_scene(node: Node) -> Transform3D:
	var all := Transform3D.IDENTITY
	var up: Node = node
	while up != null and up != scene_root:
		if up is Node3D:
			all = (up as Node3D).transform * all
		up = up.get_parent()
	return all


## A yellow number that has been sold since nine this morning. `red` is how the clerk's word leans.
func _gone(lot: int, at: Transform3D, red: float, part: String = "") -> void:
	var paper: Node3D = _place(_in("Numbers"), "auction_sticker", "Sticker%d%s" % [lot, part], Vector3.ZERO)
	at = at.scaled_local(Vector3.ONE * STICKER)
	paper.transform = at
	_quiet(paper)
	var on: Transform3D = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0009))
	_write("ROP", on * Transform3D(Basis.IDENTITY, Vector3(-0.0265, 0.0175, 0)), 0.0085, print_font, PRINT_DARK)
	_write(str(lot), on * Transform3D(Basis.IDENTITY, Vector3(0.004, NUMBER_Y, 0)), NUMBER_EM, print_bold, PRINT_DARK)
	# A broad felt pen: the same word four times, a hair apart.
	var word: Transform3D = on * Transform3D(Basis(Vector3.BACK, deg_to_rad(red)), Vector3(0.002 * sin(lot * 1.7), SOLD_Y + 0.001 * cos(lot * 2.3), 0.0004))
	for k: int in 4:
		var aside := Vector3(0.0005 * (1.0 if k % 2 == 0 else -1.0), 0.0004 * (1.0 if k < 2 else -1.0), 0.00003 * k)
		_write("SÅLD", word * Transform3D(Basis.IDENTITY, aside), SOLD_EM, hand_font, PEN_RED)


## A yellow number that is not sold yet. The red word is there, and the room shows it when it is.
func _for_sale(lot: int, holder: Node3D, at: Transform3D, red: float) -> void:
	var paper: Node3D = _place(holder, "auction_sticker", "Sticker", Vector3.ZERO)
	paper.transform = _to_scene(holder).affine_inverse() * at.scaled_local(Vector3.ONE * STICKER)
	_label(paper, "Rop", "ROP", _at(-0.0265, 0.0175, 0.0009), 0.0085, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(paper, "Number", str(lot), _at(0.004, NUMBER_Y, 0.0009), NUMBER_EM, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var sold: Label3D = _hand(paper, "Sold", "SÅLD", _at(0, SOLD_Y, 0.0013), SOLD_EM, PEN_RED, red)
	sold.outline_modulate = PEN_RED
	sold.outline_size = 5
	sold.outline_render_priority = 0
	sold.render_priority = 1
	sold.visible = false


# ---------------------------------------------------------------------------
# The house

func _house() -> void:
	var house: Node3D = _in("House")
	var wall: Material = _material("AucWall")
	var small: Material = _material("AucServerWall")
	var out: float = Z + THICK
	_span(house, "Floor", Vector3(-X - THICK, -0.12, -out), Vector3(4.66, 0, out - 0.012), _material("AucFloor"))
	_span(house, "ServerFloor", Vector3(4.66, -0.12, -out), Vector3(SX1 + THICK, 0, SZ1 + THICK), _material("AucServerFloor"))
	_span(house, "Roof", Vector3(-X - THICK, ROOF, -out), Vector3(SX1 + THICK, ROOF + 0.2, out), _material("AucPlenum"))
	# The north wall has a hole as wide as three desks, and goes on into the little room.
	_span(house, "NorthLow", Vector3(-X - THICK, 0, -out), Vector3(4.66, 0.85, -Z), wall)
	_span(house, "NorthHigh", Vector3(-X - THICK, 2.10, -out), Vector3(4.66, ROOF, -Z), wall)
	_span(house, "NorthLeft", Vector3(-X - THICK, 0.85, -out), Vector3(-3.90, 2.10, -Z), wall)
	_span(house, "NorthRight", Vector3(3.30, 0.85, -out), Vector3(4.66, 2.10, -Z), wall)
	_span(house, "NorthServer", Vector3(4.66, 0, -out), Vector3(SX1 + THICK, ROOF, -Z), small)
	# The west wall, with the door to the stairs.
	_span(house, "WestA", Vector3(-X - THICK, 0, -Z), Vector3(-X, ROOF, 1.15), wall)
	_span(house, "WestB", Vector3(-X - THICK, 0, 2.07), Vector3(-X, ROOF, Z), wall)
	_span(house, "WestOver", Vector3(-X - THICK, 2.06, 1.15), Vector3(-X, ROOF, 2.07), wall)
	_span(house, "StairsBack", Vector3(-6.10, 0, 0.6), Vector3(-6.00, ROOF, 2.6), _plain(Color("8b8a80")))
	_span(house, "StairsFloor", Vector3(-6.0, -0.12, 0.6), Vector3(-X - THICK, 0, 2.6), _plain(Color("6a685f")))
	_span(house, "StairsRoof", Vector3(-6.0, 2.5, 0.6), Vector3(-X - THICK, 2.6, 2.6), _plain(Color("8b8a80")))
	_span(house, "StairsA", Vector3(-6.0, 0, 0.5), Vector3(-X - THICK, 2.6, 0.6), _plain(Color("8b8a80")))
	_span(house, "StairsB", Vector3(-6.0, 0, 2.6), Vector3(-X - THICK, 2.6, 2.7), _plain(Color("8b8a80")))
	# The south wall, with the steel door.
	_span(house, "SouthA", Vector3(-X - THICK, 0, Z), Vector3(3.30, ROOF, out - 0.012), wall)
	_span(house, "SouthB", Vector3(4.22, 0, Z), Vector3(X + THICK, ROOF, out - 0.012), wall)
	_span(house, "SouthOver", Vector3(3.30, 2.06, Z), Vector3(4.22, ROOF, out - 0.012), wall)
	# The east wall is brick behind the paint. Only the little room is behind something thin.
	_span(house, "EastWall", Vector3(X, 0, SZ1), Vector3(X + THICK, ROOF, Z), wall)
	for entry: Array in [["A", -Z, -2.80, 0.0], ["B", -1.95, SZ1, 0.0], ["Over", -2.80, -1.95, 2.05]]:
		_span(house, "Partition" + str(entry[0]), Vector3(X, float(entry[3]), float(entry[1])), Vector3(4.66, ROOF, float(entry[2])), wall)
		_span(house, "PartitionBack" + str(entry[0]), Vector3(4.66, float(entry[3]), float(entry[1])), Vector3(SX0, ROOF, float(entry[2])), small)
	_span(house, "ServerSouth", Vector3(4.66 + 0.24, 0, SZ1), Vector3(SX1 + THICK, ROOF, SZ1 + THICK), small)
	_span(house, "ServerSouthEnd", Vector3(4.66, 0, SZ1 - 0.001), Vector3(4.90, ROOF, SZ1 + 0.02), small)
	_span(house, "ServerEast", Vector3(SX1, 0, -Z), Vector3(SX1 + THICK, ROOF, SZ1), small)
	for entry: Array in [["auction_window", "Window"], ["auction_blinds", "Blinds"], ["auction_ceiling", "Ceiling"], ["auction_trim", "Trim"], ["auction_floor_things", "OnTheFloor"]]:
		var part: Node3D = _place(house, entry[0] as String, entry[1] as String, Vector3.ZERO)
		if entry[1] != "Ceiling":
			_quiet(part)
	scene_root.set_editable_instance(house.get_node("Ceiling"), true)
	(house.get_node("Ceiling").find_child("AuctionCeiling", true, false) as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for i: int in 3:
		var radiator: Node3D = _place(house, "panel_radiator_a", "Radiator%d" % (i + 1), Vector3([-2.86, -0.24, 2.34][i], 0.05, -Z))
		_quiet(radiator)
	# The door to the stairs. The letters on the glass are on its other side, and nobody has scraped them off.
	var entrance: Node3D = _place(house, "auction_entrance", "Entrance", Vector3(-X, 0, 1.61), 90.0)
	var name_on_glass: Label3D = _label(entrance, "NameOnGlass", "DYGNSDATA AB", _at(0, 1.52, -0.0345, 180.0), 0.074, print_bold, Color("42515c"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	name_on_glass.double_sided = true
	var under: Label3D = _label(entrance, "LineOnGlass", "Vi är vakna när du sover", _at(0, 1.435, -0.0345, 180.0), 0.036, print_font, Color("42515c"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	under.double_sided = true
	_quiet(entrance)


## The hole, the steel door and what is on both sides of it. "YardDoor/UseDoor" is where it is clicked.
func _yard_door() -> void:
	var door: Node3D = _group("YardDoor")
	door.transform = _at(3.76, 0, Z, 180.0)
	_quiet(_place(door, "auction_yard_frame", "Frame", Vector3.ZERO))
	var leaf: Node3D = _place(door, "auction_yard_leaf", "Leaf", Vector3(-0.41, 0, -0.215))
	var paper: MeshInstance3D = _box(leaf, "NoticeOut", Vector3(0.297, 0.420, 0.0006), Vector3(0.44, 1.52, -0.0262), _material("PaperGloss"))
	paper.rotation_degrees.z = 0.9
	_label(leaf, "NoticeOutHead", "AUKTION", _at(0.44, 1.700, -0.0268, 180.0), 0.058, print_bold, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(leaf, "NoticeOutText", "Dygnsdata AB i konkurs\nLördag 9.00\nKom in, det är öppet", _at(0.44, 1.610, -0.0268, 180.0), 0.0215, print_font, MARKER_BLACK, 0.27, HORIZONTAL_ALIGNMENT_CENTER)
	_hand(leaf, "NoticeOutHand", "inte ringa på\nframsidan!", _at(0.44, 1.395, -0.0270, 180.0), 0.036, PEN_BLUE, 3.0)
	var use: Node3D = _spot(door, "UseDoor", "door", "yard", Vector3(0, 1.03, -0.215), 0.42, 2.2)
	_wide_door(use, Vector2(0.42, 1.0))


# ---------------------------------------------------------------------------
# West: the rota, the desk with the switch, the price list

func _west() -> void:
	var here: Node3D = _in("Things")
	var walls: Node3D = _in("Walls")
	var board: Node3D = _place(walls, "auction_whiteboard", "RotaBoard", Vector3(-X, 1.45, -1.75), 90.0, Vector3(0, 0, 0.35))
	_rota(board)
	_spot(walls, "Rota", "look", "wall/rota", Vector3(-X + 0.02, 1.45, -1.75), 0.55, 2.6)
	_gone(1, _touch(board, Vector3(-3.0, 1.845, -2.29), Vector3(-X, 1.845, -2.29), -3.0), 11.0)

	var desk: Node3D = _place(here, "auction_desk", "DeskRota", Vector3(-X + 0.445, 0, -0.06), 89.2)
	# The number of a desk is on its leg or its drawer. On the top it reads as if it belonged to what stands there and is still for sale.
	_gone(5, _touch(desk, Vector3(-4.215, 0.50, 1.10), Vector3(-4.215, 0.46, 0.60), -87.0), -9.0)
	_place(here, "auction_bin", "BinRota", Vector3(-4.24, 0, 0.22), 40.0)

	var frame: Node3D = _place(walls, "auction_frame", "PriceFrame", Vector3(-X, 1.56, 0.62), 90.0, Vector3(0, 0, -1.4))
	_price_list(frame)
	_spot(walls, "Prices", "look", "wall/prices", Vector3(-X + 0.02, 1.56, 0.62), 0.22, 2.2)

	_place(walls, "auction_letters", "Post", Vector3(-4.17, 0, 1.60), 96.0)
	_spot(walls, "Letters", "look", "wall/letters", Vector3(-4.17, 0.02, 1.60), 0.24, 2.3)
	var clock: Node3D = _place(here, "wall_clock", "Clock", Vector3(-X, 2.40, 1.52), 90.0)
	# It stopped at ten to five, and nobody has changed the battery.
	(clock.find_child("HourHand", true, false) as Node3D).rotation.z = -TAU * (4.0 + 50.0 / 60.0) / 12.0
	(clock.find_child("MinuteHand", true, false) as Node3D).rotation.z = -TAU * 50.0 / 60.0
	(clock.find_child("SecondHand", true, false) as Node3D).rotation.z = -TAU * 37.0 / 60.0
	_gone(10, _at(-X + 0.0004, 2.375, 1.735, 90.0), -16.0)

	var stand: Node3D = _place(here, "auction_coat_stand", "CoatStand", Vector3(-4.22, 0, 2.42), 118.0)
	_gone(2, _touch(stand, Vector3(-3.0, 1.28, 2.10), Vector3(-4.22, 1.28, 2.42), 4.0), 11.0)
	var palm: Node3D = _place(here, "auction_yucca", "Yucca", Vector3(-4.08, 0, -3.04), 24.0)
	_gone(11, _touch(palm, Vector3(-3.0, 0.45, -2.2), Vector3(-4.08, 0.17, -3.04), -5.0), 8.0)


## Written in August for the whole autumn, by somebody who used a ruler. The rest came later.
func _rota(board: Node3D) -> void:
	var on: Transform3D = _to_scene(board) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0144))
	_write("JOUR", on * _at(-0.592, 0.385, 0), 0.100, hand_font, MARKER_BLACK)
	_write("hösten -08", on * _at(-0.268, 0.372, 0), 0.064, hand_font, MARKER_BLACK)
	_write("byt inte utan att fråga!", on * Transform3D(Basis(Vector3.BACK, 0.03), Vector3(0.225, 0.378, 0)), 0.044, hand_font, PEN_BLUE)
	_write("v.", on * _at(-0.63, 0.2575, 0), 0.046, hand_font, MARKER_BLACK)
	var rows: Array[float] = [0.1375, -0.0175, -0.1725, -0.3275]
	for row: int in 4:
		_write(["Dag", "Kväll", "Natt", "Helg"][row], on * _at(-0.632, rows[row], 0), 0.050, hand_font, MARKER_BLACK)
	for column: int in 12:
		var x: float = -0.4925 + 0.105 * column
		_write(str(FIRST_WEEK + column), on * _at(x, 0.2575, 0), 0.046, hand_font, MARKER_BLACK)
		for row: int in 4:
			var who: String = ROTA[row].get_slice(" ", column)
			var wobble := Vector2(sin(column * 2.3 + row * 1.7), cos(column * 1.9 + row * 2.9))
			var gone: bool = (who == "JO" and column >= JONNY_LEFT) or (who == "LE" and column >= LENA_LEFT)
			var at: Transform3D = on * Transform3D(Basis(Vector3.BACK, 0.05 * wobble.y), Vector3(x + 0.004 * wobble.x - (0.010 if gone else 0.0), rows[row] + 0.006 * wobble.y - (0.020 if gone else 0.0), 0))
			_write(who, at, 0.052, hand_font, MARKER_BLACK)
			if not gone:
				continue
			# The first ones neatly, with a line. Then all the way down in one go.
			var ink: Color = PEN_BLUE if column < 7 else PEN_RED
			_stroke(at, Vector2(-0.034, -0.004 - 0.005 * wobble.x), Vector2(0.036, 0.006 + 0.006 * wobble.y), 0.0052, ink)
			_write("PO", on * Transform3D(Basis(Vector3.BACK, 0.10 * wobble.x), Vector3(x + 0.016 + 0.004 * wobble.y, rows[row] + 0.036, 0)), 0.050 if column < 7 else 0.056, hand_font, ink)
	for entry: Array in [["P-O", -0.60, false], ["Lena", -0.44, true], ["Jonny", -0.255, true]]:
		var at: Transform3D = on * _at(float(entry[1]), -0.448, 0)
		_write(entry[0] as String, at, 0.054, hand_font, MARKER_BLACK)
		if entry[2]:
			_stroke(at, Vector2(-0.066, -0.006), Vector2(0.068, 0.006), 0.0056, PEN_BLUE)


func _price_list(frame: Node3D) -> void:
	_label(frame, "Head", "DYGNSDATA AB", _at(0, 0.180, 0.0064), 0.0270, print_bold, Color("2b4a63"), 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Line", "Vi är vakna när du sover", _at(0, 0.146, 0.0064), 0.0140, print_font, Color("2b4a63"), 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Offer", "Support dygnet runt", _at(0, 0.098, 0.0064), 0.0240, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Price", "495 kr", _at(0, 0.066, 0.0064), 0.0560, print_bold, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Per", "i månaden, för hela företaget", _at(0, -0.006, 0.0064), 0.0150, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Text", "Kväll, natt och helg ingår\nUtryckning ingår\nResor ingår\nIngen bindningstid", _at(0, -0.050, 0.0064), 0.0165, print_font, PRINT_DARK, 0.25, HORIZONTAL_ALIGNMENT_CENTER)
	_label(frame, "Foot", "Priser från 1999", _at(0, -0.180, 0.0064), 0.0095, print_font, Color("6a6a66"), 0.0, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------------------
# South: the sink, the desk with the screens, the cabinets, the clerk

func _south() -> void:
	var here: Node3D = _in("Things")
	var kitchen: Node3D = _place(here, "auction_kitchen", "Kitchen", Vector3(-2.74, 0, Z), 180.0)
	kitchen.set_meta("top", WORKTOP)
	var mugs: Node3D = _place(here, "auction_mugs", "Mugs", Vector3(-3.36, 1.44, Z), 180.0, Vector3(0, 0, -0.6))
	for i: int in 3:
		_hand(mugs, "Name%d" % (i + 1), ["P-O", "Lena", "Jonny"][i], _at(-0.155 + 0.155 * i, -0.021, 0.0168), 0.0150, MARKER_BLACK, [1.5, -0.8, -2.0][i])
	var fridge: Node3D = _place(here, "auction_fridge", "Fridge", Vector3(-4.28, 0, Z - 0.30), 180.0)
	_gone(16, _touch(fridge, Vector3(-3.6, 0.80, 1.9), Vector3(-4.30, 0.62, 3.0), 2.0), 12.0)
	# The two mugs that nobody fetched went with it, and got the number too, as far as there was room for one.
	for i: int in 2:
		var x: float = -3.36 - 0.155 * i
		_gone(16, _touch(mugs, Vector3(x + 0.05, 1.42, 2.3), Vector3(x + 0.003, 1.386, Z - 0.05), 4.0 - 9.0 * i).scaled_local(Vector3.ONE * 0.40), 8.0 - 15.0 * i, "Mug%d" % (i + 1))

	var desk: Node3D = _place(here, "auction_desk", "DeskCartons", Vector3(-1.78, 0, Z - 0.45), 180.6)
	_gone(6, _touch(desk, Vector3(-1.2, 1.6, 2.0), Vector3(-1.08, DESK, 2.78), -4.0), 10.0)
	# Two screens that nobody has carried down to the skip. Their leads are wound round them.
	var first: Node3D = _place(here, "crt_monitor", "ScreenA", Vector3(-1.62, DESK, 3.14), 168.0)
	_place(here, "crt_monitor", "ScreenB", Vector3(-1.17, DESK, 3.20), 203.0)
	_gone(9, _touch(first, Vector3(-1.55, 1.2, 2.0), Vector3(-1.52, DESK + 0.30, 3.1), 5.0), -13.0)
	for part: Node in here.find_children("Led_Power", "MeshInstance3D", true, false):
		if str(part.get_parent().name) in ["ScreenA", "ScreenB"]:
			(part as MeshInstance3D).material_override = _plain(Color("2c322c"), 0.4)

	var numbers: Array = [[3, -0.66, 181.0, 9.0], [4, -0.20, 178.6, -12.0]]
	for i: int in 2:
		var cabinet: Node3D = _place(here, "filing_cabinet", "Cabinet%d" % (i + 1), Vector3(float(numbers[i][1]), 0, Z - 0.34 - 0.03 * i), float(numbers[i][2]))
		var x: float = float(numbers[i][1]) + 0.11 - 0.19 * i
		_gone(int(numbers[i][0]), _touch(cabinet, Vector3(x, 1.24 - 0.10 * i, 2.0), Vector3(x, 1.24 - 0.10 * i, Z), 3.0 - 7.0 * i), float(numbers[i][3]))
	var safe: Node3D = _place(here, "auction_safe", "Safe", Vector3(0.62, 0, Z - 0.27), 184.0)
	_gone(19, _touch(safe, Vector3(0.68, 1.7, 2.3), Vector3(0.66, 0.60, 3.14), 6.0), 7.0)
	_place(here, "auction_carton", "Books", Vector3(1.42, 0, 3.10), 169.0)

	var table: Node3D = _group("Table")
	table.transform = _at(2.42, 0, 2.30, -4.0)
	_quiet(_place(table, "auction_table", "Top", Vector3.ZERO))
	_quiet(_place(table, "auction_table_things", "OnIt", Vector3(0, 0.735, 0)))
	_quiet(_place(table, "auction_chair", "Seat", Vector3(0.05, 0, 0.62), 172.0))
	_spot(table, "UseTable", "table", "clerk", Vector3(0, 0.78, -0.05), 0.42, 2.3)


# ---------------------------------------------------------------------------
# East: the door that was taken off, the grey desk, the box of keyboards

func _east() -> void:
	var here: Node3D = _in("Things")
	var loose: Node3D = _place(here, "auction_loose_door", "LooseDoor", Vector3(X - 0.255, 0.004, -0.70), -90.0, Vector3(-6.4, 0, 0.0))
	_gone(14, _touch(loose, Vector3(2.9, 1.46, -0.52), Vector3(X, 1.46, -0.52), -3.0), -11.0)
	var desk: Node3D = _place(here, "auction_desk_grey", "DeskDishes", Vector3(X - 0.42, 0, 0.98), -90.8)
	_gone(7, _touch(desk, Vector3(3.2, 0.72, 1.295), Vector3(3.86, 0.609, 1.295), 2.0), 13.0)
	var keys: Node3D = _place(here, "auction_keys_carton", "Keyboards", Vector3(4.24, 0, 2.18), -78.0)
	_gone(17, _touch(keys, Vector3(3.0, 0.55, 2.05), Vector3(4.2, 0.15, 2.18), -4.0), -8.0)
	_gone(18, _at(3.72, 1.62, -Z + 0.0004, 0.0) * Transform3D(Basis(Vector3.BACK, 0.05), Vector3.ZERO), 15.0)


# ---------------------------------------------------------------------------
# The middle: the pallet, the chairs, the telephone on the sill

func _middle() -> void:
	var here: Node3D = _in("Things")
	var pallet: Node3D = _group("Pallet")
	pallet.transform = _at(-0.60, 0, -2.40, 3.0)
	_quiet(_place(pallet, "auction_pallet", "Boards", Vector3.ZERO))
	# Five chairs in a row for the public, who stand. Somebody has taken the one in the gap.
	var last: Node3D = null
	for entry: Array in [["Chair1", -2.02, -1.16, 184.0], ["Chair2", -1.44, -1.10, 177.0], ["Chair3", -0.28, -1.14, 181.0], ["Chair4", 0.33, -1.02, 166.0]]:
		last = _place(here, "auction_chair", entry[0] as String, Vector3(float(entry[1]), 0, float(entry[2])), float(entry[3]))
	_gone(8, _touch(last, Vector3(0.45, 0.72, 0.6), Vector3(0.33, 0.70, -0.85), -6.0), 9.0)
	_place(_in("Walls"), "auction_phone", "Telephone", Vector3(2.50, 0.850, -3.505), 14.0)
	_gone(20, Transform3D(Basis(Vector3.UP, deg_to_rad(5.0)) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(2.315, 0.8506, -3.485)), -10.0)
	_spot(_in("Walls"), "Phone", "look", "wall/phone", Vector3(2.62, 0.90, -3.46), 0.17, 2.0)


func _server_room() -> void:
	var here: Node3D = _in("ServerRoom")
	var rack: Node3D = _place(here, "auction_rack", "Rack", Vector3(6.90, 0, -2.34), -90.0)
	_gone(12, _touch(rack, Vector3(5.0, 1.40, -2.20), Vector3(6.57, 1.34, -2.20), 2.0), 12.0)
	var battery: Node3D = _place(here, "auction_ups", "Battery", Vector3(6.32, 0, -1.40), -118.0)
	_gone(13, _touch(battery, Vector3(5.2, 0.6, -1.9), Vector3(6.3, 0.33, -1.42), -3.0), -7.0)
	var cooler: Node3D = _place(here, "auction_cooler", "Cooler", Vector3(5.98, 2.24, -Z), 0.0)
	_gone(15, _touch(cooler, Vector3(5.86, 1.9, -2.0), Vector3(5.80, 2.24, -Z), 1.0), 10.0)


# ---------------------------------------------------------------------------
# The five that are left

## The things of a lot, without its number: here, and once more in the back of the car. The first is the one that matters.
func _things_of(lot: int, holder: Node3D) -> Array[Node3D]:
	match lot:
		21:
			return [_place(holder, "k24", "Switch", Vector3.ZERO)]
		22:
			return [_place(holder, "radio_dish_dent", "DishDent", Vector3(-0.30, 0.163, -0.155), 7.0, Vector3(-13.0, 0, 1.5)),
				_place(holder, "radio_dish", "Dish", Vector3(0.10, 0.032, 0.06), -24.0, Vector3(-90.0, 0, 0)),
				_place(holder, "radio_cables", "Cables", Vector3(0.47, 0.002, 0.02), 20.0)]
		23:
			return [_place(holder, "charger_box", "Box", Vector3.ZERO)]
		24:
			return [_place(holder, "rack_server_empty", "Server", Vector3.ZERO)]
	return [_place(holder, "coffee_machine", "Machine", Vector3.ZERO)]


func _lots() -> void:
	var lots: Node3D = _in("Lots")
	var holders: Dictionary[int, Node3D] = {}
	var rack: Node3D = _in("ServerRoom").get_node("Rack") as Node3D
	var where: Dictionary[int, Transform3D] = {
		# Across the desk, so that one can stand at either end of it and see the front or the back.
		21: _at(-4.09, DESK, -0.24, 6.0),
		22: _at(X - 0.42, DESK, 0.94, -90.0),
		23: _at(-2.24, DESK, 3.09, 187.0),
		24: _marker(rack, "Server"),
		25: _at(-3.74, WORKTOP, Z - 0.29, 183.0),
	}
	for lot: int in where:
		var holder := Node3D.new()
		holder.transform = where[lot]
		_add(lots, holder, "Lot%d" % lot)
		holders[lot] = holder
		_things_of(lot, holder)

	var switch: Node3D = holders[21].get_node("Switch") as Node3D
	var tape: Transform3D = _marker(switch, "Label_Tape", switch)
	var words: Label3D = _hand(switch, "TapeText", "lösen: fråga P-O", tape * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.001, 0.0004, 0)), 0.0110, MARKER_BLACK, 1.0)
	words.outline_modulate = MARKER_BLACK
	words.outline_size = 3
	_for_sale(21, holders[21], _touch(switch, Vector3(-3.2, 1.7, 0.1), Vector3(-3.95, DESK + 0.045, -0.24), -84.0), -14.0)
	_spot(holders[21], "Look_front", "look", "21/front", Vector3(-0.05, 0.024, 0.107), 0.15, 2.0)
	_spot(holders[21], "Look_back", "look", "21/back", Vector3(0.08, 0.024, -0.186), 0.13, 2.0)
	_spot(holders[21], "Look_top", "look", "21/top", tape.origin, 0.065, 2.0)
	for side: String in ["Look_front", "Look_back"]:
		(holders[21].get_node(side) as Node3D).set("faces_out", true)
	(holders[21].get_node("Look_back") as Node3D).rotation_degrees.y = 180.0
	(holders[21].get_node("Look_top") as Node3D).set("priority", 0)

	var dent: Node3D = holders[22].get_node("DishDent") as Node3D
	_for_sale(22, holders[22], _touch(dent, Vector3(3.0, 1.25, 0.72), Vector3(X, 0.93, 0.72), 4.0), 12.0)
	_spot(holders[22], "Look_dishes", "look", "22/dishes", Vector3(-0.18, 0.13, -0.05), 0.24, 2.2)
	_spot(holders[22], "Look_cables", "look", "22/cables", Vector3(0.47, 0.03, 0.02), 0.17, 2.2)

	var box: Node3D = holders[23].get_node("Box") as Node3D
	_for_sale(23, holders[23], _touch(box, Vector3(-2.40, 1.3, 2.0), Vector3(-2.38, DESK + 0.155, 2.92), -5.0), 10.0)
	_spot(holders[23], "Look_box", "look", "23/box", Vector3(0, 0.19, 0), 0.24, 2.2)

	var server: Node3D = holders[24].get_node("Server") as Node3D
	_for_sale(24, holders[24], _touch(server, Vector3(5.2, 1.75, -2.52), Vector3(6.62, 1.0, -2.52), 4.0), -9.0)
	_spot(holders[24], "Look_front", "look", "24/front", Vector3(0.15, 0.044, 0.02), 0.11, 2.2)
	_spot(holders[24], "Look_bay", "look", "24/bay", Vector3(-0.09, 0.044, 0.03), 0.13, 2.2)

	var machine: Node3D = holders[25].get_node("Machine") as Node3D
	_for_sale(25, holders[25], _touch(machine, Vector3(-2.4, 1.5, 2.6), Vector3(-3.6, WORKTOP + 0.30, 3.19), 2.0), 13.0)
	_spot(holders[25], "Look_machine", "look", "25/machine", Vector3(0, 0.30, 0.08), 0.27, 2.2)


# ---------------------------------------------------------------------------
# The yard and the street

func _yard() -> void:
	var yard: Node3D = _in("Yard")
	_quiet(_place(yard, "auction_yard", "Ground", Vector3.ZERO))
	_quiet(_place(_in("Street"), "auction_street", "Far", Vector3.ZERO))
	# What the ground gives back in through the windows and the door.
	var ground: MeshInstance3D = _box(yard, "Bounce", Vector3(26.0, 0.1, 30.0), Vector3(1.5, -0.52, 0), _plain(Color("5c5a55"), 0.95))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var car := Node3D.new()
	car.transform = _at(2.0, YARD, 8.5, 12.0)
	_add(yard, car, "Car")
	var body: Node3D = _place(car, "sawmill_car_open", "Body", Vector3.ZERO)
	_spot(car, "UseBoot", "boot", "auction", Vector3(0, 0.80, -2.05), 0.62, 2.6)
	var boot: float = (car.transform.affine_inverse() * _touch(body, car.transform * Vector3(0.05, 1.15, -1.75), car.transform * Vector3(0.05, 0, -1.75)).origin).y
	print("BOOT FLOOR %.3f" % boot)
	var loaded := Node3D.new()
	_add(car, loaded, "Loaded")
	var where: Dictionary[int, Transform3D] = {21: _at(0.26, boot + 0.0, -1.62, 84.0), 22: _at(-0.05, boot + 0.05, -1.28, 180.0), 23: _at(-0.30, boot, -1.95, 192.0),
		24: _at(0.26, boot + 0.052, -2.04, 174.0), 25: _at(-0.30, boot, -1.45, 200.0)}
	for lot: int in where:
		var holder := Node3D.new()
		holder.transform = where[lot]
		_add(loaded, holder, "Lot%d" % lot)
		_things_of(lot, holder)
		holder.visible = false
	_quiet(car)

	var trailer := Node3D.new()
	trailer.transform = _at(-2.6, YARD, 7.6, -6.0)
	_add(yard, trailer, "Trailer")
	var bed: Node3D = _place(trailer, "auction_trailer", "Bed", Vector3.ZERO)
	var floor_y: float = _marker(bed, "Bed", bed).origin.y
	# Thrown in as they came: two piles, and the rest on their sides with the legs in each other.
	for entry: Array in [
		[-0.42, 0.00, 1.02, 0, 178, 0], [-0.42, 0.075, 0.99, 0, 178, 0], [-0.43, 0.150, 0.96, 0, 177, 0], [-0.41, 0.225, 0.93, 0, 179, 1], [-0.42, 0.300, 0.90, -2, 181, 0],
		[0.32, 0.00, 1.06, 0, 164, 0], [0.31, 0.075, 1.03, 0, 165, 0], [0.33, 0.152, 1.00, 1, 166, 0],
		[0.30, 0.31, 0.22, 0, 24, 92], [-0.36, 0.87, 0.26, 180, 14, 0], [0.12, 0.74, 0.48, 0, -52, 97],
	]:
		var chair: Node3D = _place(trailer, "auction_chair", "Chair%d" % trailer.get_child_count(), Vector3(float(entry[0]), floor_y + float(entry[1]), float(entry[2])), float(entry[4]), Vector3(float(entry[3]), 0, float(entry[5])))
		chair.set_meta("on_trailer", true)
	_quiet(trailer)


func _lights() -> void:
	var lights: Node3D = _in("Lights")
	var dead: Material = _plain(Color("c2c6c4"), 0.3)
	for lamp_name: String in LAMPS:
		var entry: Array = LAMPS[lamp_name]
		var lamp: Node3D = _place(lights, "auction_lamp", lamp_name, Vector3(float(entry[0]), HIGH, float(entry[1])))
		scene_root.set_editable_instance(lamp, true)
		for i: int in 2:
			if not entry[2 + i]:
				(lamp.find_child("Tube_%d" % (i + 1), true, false) as MeshInstance3D).material_override = dead
	for entry: Array in [["TubeD", -3.0, 1.5, 0.62, true], ["TubeE", 0.0, 1.55, 0.36, false], ["TubeF", 3.0, 1.5, 0.62, true], ["TubeServer", 5.4, -2.62, 0.40, true]]:
		var light: OmniLight3D = _omni(entry[0] as String, Vector3(float(entry[1]), 2.52, float(entry[2])), TUBE, float(entry[3]), 5.2, entry[4] as bool, 0.35)
		light.light_specular = 0.3
	# All the daylight there is: a window seven metres wide to the north.
	var day := AreaLight3D.new()
	day.area_size = Vector2(6.9, 1.10)
	day.area_range = 9.0
	day.area_attenuation = 1.0
	day.area_normalize_energy = true
	day.light_energy = 12.5
	day.light_specular = 0.5
	day.shadow_enabled = true
	day.shadow_blur = 0.7      # less than this shows steps along the edge, more goes grainy
	day.position = Vector3(-0.30, 1.50, -3.30)
	day.rotation_degrees = Vector3(-8.0, 180.0, 0)
	day.shadow_caster_mask = 0xFFFFF & ~(AuctionRoom.PEOPLE_LAYER | OwnShadow.LAYER)      # why: see AuctionRoom.let_in()
	_add(lights, day, "Daylight")
	# What comes in over the threshold while the door stands open. The room turns it up with the door.
	var step: OmniLight3D = _omni("ThresholdLight", Vector3(3.72, 1.35, 3.55), Color("dfe8ee"), 0.8, 3.6, false, 0.6)
	step.light_specular = 0.2
	# An even light from above for what stands in the yard: the ground and the houses have the sky in their own colours.
	var sky := DirectionalLight3D.new()
	sky.light_color = Color("e3eaee")
	sky.light_energy = 0.45
	sky.light_angular_distance = 0.0
	sky.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sky.shadow_enabled = true
	sky.shadow_bias = 0.04
	sky.shadow_normal_bias = 1.0
	sky.shadow_blur = 5.0
	sky.shadow_opacity = 0.5
	sky.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sky.directional_shadow_max_distance = 26.0
	_add(lights, sky, "YardLight")
	sky.look_at_from_position(Vector3.ZERO, Vector3(-0.18, -1.0, -0.22), Vector3.UP)
	for entry: Array in [
		["RoomReflections", Vector3(0, HIGH * 0.5, 0), Vector3(X * 2.0, HIGH, Z * 2.0), Vector3(0.3, 0.2, 0.2)],
		["ServerReflections", Vector3((SX0 + SX1) * 0.5, HIGH * 0.5, (SZ1 - Z) * 0.5), Vector3(SX1 - SX0, HIGH, SZ1 + Z), Vector3(-0.7, 0.2, 0.1)],
	]:
		var probe := ReflectionProbe.new()
		probe.position = entry[1] as Vector3
		probe.size = (entry[2] as Vector3) + Vector3(0.10, 0.12, 0.10)
		probe.origin_offset = entry[3] as Vector3
		probe.box_projection = true
		probe.blend_distance = 0.04
		probe.interior = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_add(lights, probe, entry[0] as String)


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_curve = 0.35
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.45
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.4
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.08
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = true
	env.sdfgi_energy = 1.4
	env.sdfgi_bounce_feedback = 0.45
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color("cdd3d6")
	env.volumetric_fog_length = 14.0
	env.volumetric_fog_ambient_inject = 0.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

func _facing(at: Vector3, toward: Vector3) -> Transform3D:
	return _at(at.x, at.y, at.z, rad_to_deg(atan2(toward.x - at.x, toward.z - at.z)))


## A person's marker has +Z the way they face. For the player and cameras it is -Z.
func _places() -> void:
	var places: Node3D = _in("Places")
	for who: String in PEOPLE:
		var entry: Array = PEOPLE[who]
		var node := Marker3D.new()
		var looking: Transform3D = _facing(entry[0] as Vector3, entry[1] as Vector3)
		node.transform = looking
		node.set_meta("looking", looking)
		node.set_meta("selling", _facing(entry[2] as Vector3, entry[3] as Vector3))
		_add(places, node, who)
	var marks: Dictionary[String, Transform3D] = {
		"YardJocke": _facing(Vector3(3.72, YARD, 6.55), Vector3(2.4, 0, 5.0)),
		"YardJacket": _facing(Vector3(-1.35, YARD, 5.55), Vector3(1.6, 0, 5.4)),
		"Bidder": _at(0.36, 0, 1.52, 14.0),
		"AtTable": _at(2.36, 0, 1.52, 180.0),
		"AtBoot": _at(1.36, YARD, 5.02, 192.0),
		"CameraDoor": _at(3.60, 1.62, 2.95, 47.0),
		"Middle": _at(0, 1.2, 0),
		"Sink": _at(-2.98, 0.95, 3.2),
		"Fan": _at(6.9, 1.2, -2.3),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = _at(3.66, 0, 2.96, 47.0)
	_add(scene_root, start, "Start")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	var out: float = Z + THICK
	for entry: Array in [
		["Floor", Vector3(-X - THICK, -0.25, -out), Vector3(SX1 + THICK, 0, 3.72)],
		["YardGround", Vector3(-9.0, YARD - 0.25, 3.72), Vector3(12.0, YARD, 16.0)],
		["NorthWall", Vector3(-X, 0, -out), Vector3(SX1, HIGH, -Z)],
		["WestWall", Vector3(-X - THICK, 0, -out), Vector3(-X, HIGH, out)],
		["SouthWallA", Vector3(-X, 0, Z), Vector3(3.345, HIGH, out)],
		["SouthWallB", Vector3(4.175, 0, Z), Vector3(X, HIGH, out)],
		["EastWall", Vector3(X, 0, SZ1), Vector3(X + THICK, HIGH, out)],
		["PartitionA", Vector3(X, 0, -Z), Vector3(SX0, HIGH, -2.80)],
		["PartitionB", Vector3(X, 0, -1.95), Vector3(SX0, HIGH, SZ1)],
		["ServerSouth", Vector3(SX0, 0, SZ1), Vector3(SX1, HIGH, SZ1 + THICK)],
		["ServerEast", Vector3(SX1, 0, -Z), Vector3(SX1 + THICK, HIGH, SZ1)],
		["Radiators", Vector3(-3.5, 0, -Z), Vector3(3.1, 0.85, -Z + 0.15)],
		["Kitchen", Vector3(-X, 0, Z - 0.62), Vector3(-2.74, 2.0, Z)],
		["DeskRota", Vector3(-X, 0, -0.88), Vector3(-3.75, DESK, 0.76)],
		["DeskCartons", Vector3(-2.60, 0, Z - 0.87), Vector3(-0.97, DESK, Z)],
		["DeskDishes", Vector3(X - 0.80, 0, 0.27), Vector3(X, DESK, 1.69)],
		["Cabinets", Vector3(-0.88, 0, Z - 0.68), Vector3(0.02, 1.30, Z)],
		["Safe", Vector3(0.36, 0, Z - 0.52), Vector3(0.90, 0.62, Z)],
		["Books", Vector3(1.10, 0, 2.90), Vector3(1.74, 0.34, 3.32)],
		["Keyboards", Vector3(4.06, 0, 1.92), Vector3(X, 0.40, 2.46)],
		["LooseDoor", Vector3(X - 0.26, 0, -1.12), Vector3(X, 2.0, -0.28)],
		["Yucca", Vector3(-4.30, 0, -3.26), Vector3(-3.86, 1.0, -2.82)],
		["Rack", Vector3(6.48, 0, -2.66), Vector3(7.50, 1.98, -2.02)],
		["Battery", Vector3(6.10, 0, -1.62), Vector3(6.55, 0.46, -1.18)],
		["Dock", Vector3(4.10, YARD, 3.80), Vector3(9.70, 1.8, 5.45)],
		["YardWest", Vector3(-4.8, YARD, 3.80), Vector3(-4.5, 2.0, 12.6)],
		["YardEast", Vector3(7.2, YARD, 5.45), Vector3(7.5, 2.0, 12.6)],
		["YardGate", Vector3(-4.8, YARD, 12.3), Vector3(7.5, 2.0, 12.6)],
	]:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	# The step is a short slope for the feet. floor_at() in the room says the same.
	var ramp := CollisionShape3D.new()
	var slope := BoxShape3D.new()
	slope.size = Vector3(1.4, 0.2, 0.5)
	ramp.shape = slope
	var angle: float = atan2(0.17, RoomScript.STEP_TO - RoomScript.STEP_FROM)
	ramp.transform = Transform3D(Basis(Vector3.RIGHT, angle), Vector3(3.76, YARD * 0.5, (RoomScript.STEP_FROM + RoomScript.STEP_TO) * 0.5) - Basis(Vector3.RIGHT, angle) * Vector3(0, 0.1, 0))
	_add(solid, ramp, "Step")
	_solid(solid, "Pallet", Vector3(1.2, 0.6, 0.8), Vector3(-0.60, 0.3, -2.40), 3.0)
	_solid(solid, "Table", Vector3(1.04, 0.74, 0.50), Vector3(2.42, 0.37, 2.30), -4.0)
	_solid(solid, "CoatStand", Vector3(0.30, 1.7, 0.30), Vector3(-4.22, 0.85, 2.42), 0.0)
	for chair: Array in [["Chair1", -2.02, -1.16], ["Chair2", -1.44, -1.10], ["Chair3", -0.28, -1.14], ["Chair4", 0.33, -1.02]]:
		_solid(solid, str(chair[0]), Vector3(0.40, 0.8, 0.40), Vector3(float(chair[1]), 0.4, float(chair[2])), 0.0)
	_solid(solid, "Car", Vector3(1.80, 1.5, 4.55), Vector3(2.02, YARD + 0.75, 8.58), 12.0)
	_solid(solid, "Trailer", Vector3(1.95, 1.6, 3.10), Vector3(-2.6, YARD + 0.8, 7.62), -6.0)
	_solid(solid, "YardDoor", Vector3(0.825, 2.0, 0.05), Vector3.ZERO, 0.0)
	var body := CylinderShape3D.new()
	body.radius = 0.17
	body.height = 1.7
	for who: String in PEOPLE:
		var feet: Vector3 = PEOPLE[who][0] as Vector3
		var one := CollisionShape3D.new()
		one.shape = body
		one.position = Vector3(feet.x, 0.85, feet.z)
		one.disabled = true
		_add(solid, one, "Body" + who)
