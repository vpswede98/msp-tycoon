extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/school.tscn: the computer room of Fallåsskolan, spring and early summer 2008.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_school.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## It was the geography room until 2001 and has not quite stopped. Its one idea: a dim room behind
## curtains bought for the film projector, with one gap, and a yard in full sun on the other side. The sun
## comes through the gap and lies over the second row, and the pupils who sit there have made hoods of
## cardboard for their screens. In the evening the curtains are open, the tubes are on and one buzzes.
##
## In metres, the floor at y = 0. The room is x -4.50 .. 4.50, z -3.30 .. 3.30 and 2.85 high.
##   -x  the chalkboard and the teacher's desk      +x  the bench under the map, and the cabinet
##   +z  the windows and the yard                   -z  the door and the corridor (z -3.42 .. -5.70)
## The class looks towards -x, except the three at the bench.
##
## Sixteen computers in rows is where a room looks made by a machine, so no row is like another: they are
## tables of four kinds, bought or carried in at different times. Every PC of a kind is still one mesh.

const SCENE := "res://game/places/school.tscn"
const ENVIRONMENT := "res://game/places/school_environment.tres"
const LEADS := "res://game/places/school_leads.res"
const RoomScript := preload("res://game/places/school_room.gd")

const X := 4.5
const Z := 3.3
const HIGH := 2.85
const SILL := 0.95
const FAR := -5.70                     ## the corridor's other wall
const WINDOWS: Array[float] = [-2.75, 0.0, 2.75]
const CLOTH_LAYER := 1 << 19
const TUBE := Color("f0ecd4")

## The furniture the computers stand on: [model, x, z, yaw, height of its top, depth].
const TABLES: Dictionary[String, Array] = {
	"TableA1": ["school_table", -2.05, 2.03, 90.0, 0.72, 0.75],
	"TableA2": ["school_table", -2.03, 0.42, 90.6, 0.72, 0.75],
	"TableA3": ["school_table_single", -1.98, -0.79, 88.6, 0.69, 0.70],
	"TableB1": ["school_table", -0.45, 1.93, 89.5, 0.72, 0.75],
	"TableB2": ["school_desk_old", -0.40, 0.41, 91.8, 0.74, 0.64],
	"TableC1": ["school_table", 1.20, 1.72, 90.4, 0.72, 0.75],
	"TableC2": ["school_table", 1.24, 0.09, 89.0, 0.72, 0.75],
	"Bench": ["school_bench", 4.050, 1.35, -90.0, 0.76, 0.72],
}
## number: [table, along it, kind, turn, way back from the edge, tower's side, the socket it is in].
## "a" was bought in 2001 and lies under its screen, "b" in 2005 and stands beside it. Sockets 1 to 10 are
## in the ducts of the tables. 13 to 18 are the boxes of 2005, for the tables that have no duct.
## 7 and 12 have changed places, and nobody has told the switch.
const PCS: Dictionary[int, Array] = {
	1: ["TableA1", -0.41, "a", 2.0, 0.0, 0, 1], 2: ["TableA1", 0.37, "a", -4.0, 0.01, 0, 2],
	3: ["TableA2", -0.44, "b", 5.0, 0.02, 1, 3], 4: ["TableA2", 0.42, "a", 1.0, -0.01, 0, 4],
	5: ["TableA3", -0.06, "b", -6.0, 0.0, 1, 13],
	6: ["TableB1", -0.38, "a", -3.0, 0.0, 0, 5], 12: ["TableB1", 0.40, "a", 6.0, 0.015, 0, 6],
	8: ["TableB2", -0.34, "a", 3.0, 0.0, 0, 14], 9: ["TableB2", 0.35, "b", -9.0, 0.0, -1, 15],
	10: ["TableC1", -0.40, "a", -1.0, 0.0, 0, 7], 11: ["TableC1", 0.36, "b", 4.0, 0.0, 1, 8],
	7: ["TableC2", -0.42, "a", 5.0, 0.0, 0, 9], 13: ["TableC2", 0.41, "a", -5.0, 0.01, 0, 10],
	14: ["Bench", -0.98, "b", 7.0, 0.04, -1, 16], 15: ["Bench", -0.08, "a", -4.0, 0.03, 0, 17], 16: ["Bench", 0.92, "b", -11.0, 0.06, 1, 18],
}
## number: [chair, morning: out from the edge, aside, turn; evening: the same].
const CHAIRS: Dictionary[int, Array] = {
	1: ["school_chair", 0.31, 0.02, 9.0, 0.07, 0.01, 2.0], 2: ["school_chair", 0.24, -0.03, -14.0, 0.05, -0.03, -3.0],
	3: ["school_chair_blue", 0.36, 0.06, 24.0, 0.09, 0.04, 6.0], 4: ["school_chair", 0.28, 0.00, -5.0, 0.06, 0.02, 1.0],
	5: ["school_swivel_low", 0.27, 0.16, 31.0, 0.16, 0.05, 48.0],
	6: ["school_chair", 0.27, -0.02, 0.0, 0.08, 0.00, -4.0], 12: ["school_chair", 0.34, 0.05, -20.0, 0.05, 0.03, 3.0],
	8: ["school_chair_blue", 0.30, 0.02, 12.0, 0.10, 0.00, -2.0], 9: ["school_chair_blue", 0.26, -0.05, -8.0, 0.52, 0.16, 63.0],
	10: ["school_chair", 0.40, -0.04, 17.0, 0.06, -0.02, 2.0], 11: ["school_chair", 0.29, 0.03, -11.0, 0.08, 0.03, -5.0],
	7: ["school_chair_blue", 0.27, 0.0, 4.0, 0.07, 0.01, 0.0], 13: ["school_chair", 0.33, 0.02, -27.0, 0.05, 0.00, 4.0],
	14: ["school_swivel", 0.34, -0.06, 22.0, 0.20, -0.04, -35.0], 15: ["school_swivel", 0.42, 0.10, -40.0, 0.18, 0.02, 12.0], 16: ["school_chair", 0.31, -0.02, 13.0, 0.08, 0.05, -6.0],
}
const DUCTED: Array[String] = ["TableA1", "TableA2", "TableB1", "TableC1", "TableC2"]
## The strip on the floor that a computer on a table without a duct has its two plugs in: [strip, the case's socket, the screen's].
const ON_STRIP: Dictionary[int, Array] = {5: ["StripA", 1, 2], 8: ["StripRowB", 3, 2], 9: ["StripRowB2", 2, 1], 14: ["StripBench", 1, 2], 15: ["StripBenchC", 1, 2], 16: ["StripBenchB", 3, 2]}
const PC_REACH := 2.4                    ## metres: a screen is meant from across its own table too
const PLUG_LONG := 0.036               ## from a socket to where the cable comes out of its plug
## Where somebody sits with their hands on them: the keyboard and the mouse, each [along, in from the edge, turn].
const AT_HAND: Dictionary[int, Array] = {
	12: [[-0.095, 0.125, 3.0], [0.200, 0.180, -6.0]], 10: [[0.0, 0.140, -2.0], [0.300, 0.150, 10.0]], 13: [[0.0, 0.140, 4.0], [0.310, 0.180, 25.0]],
	16: [[-0.140, 0.150, 6.0], [0.186, 0.200, -4.0]],
}
const HOODS: Array[int] = [6, 12]
## What the screens show in the morning: see school_room.gd.
const PAGES: Dictionary[int, String] = {
	1: "words", 2: "web", 3: "login", 4: "web", 5: "off", 6: "none", 12: "words", 8: "desktop", 9: "words", 10: "web", 11: "none", 7: "login", 13: "web", 14: "none", 15: "desktop", 16: "web",
}

var _shapes: Array[Array] = []         # the plugs on them: [mesh, where, colour]
var _pull: Array[Array] = []           # leads waiting to be made into one mesh: [points, radius, colour]
var _sheets: ArrayMesh


func _init() -> void:
	_begin("School")
	scene_root.set_script(RoomScript)
	for group: String in ["Room", "Outside", "Corridor", "Tables", "Computers", "Chairs", "Leads", "Cabinet", "Teacher", "Geography", "Things", "Morning", "Lights", "Places"]:
		_group(group)
	_house()
	_curtains()
	_corridor()
	_teacher()
	_geography()
	_tables()
	_cabinet()
	_computers()
	_chairs()
	_papers()
	_pupils_things()
	_outside()
	_lights()
	_environment()
	_places()
	_collision()
	scene_root.set_meta("cable_surfaces", _surfaces())
	scene_root.set_meta("cable_floors", [Rect2(-X + 0.03, -Z + 0.03, X * 2.0 - 0.06, Z * 2.0 - 0.06)])
	scene_root.set_meta("cable_gates", [[AABB(Vector3(4.02, 1.245, -2.292), Vector3(0.48, 0.56, 0.60)), Vector3(4.099, 1.300, -2.322), Vector3(4.099, 1.300, -2.278)]])
	_in_the_way()
	scene_root.set_meta("cable_drops", _ways_out())
	scene_root.set_meta("walls", PackedStringArray(["DoorWallA", "DoorWallB", "WindowWall", "BoardWall", "MapWall"]))
	for group: String in ["Computers", "Chairs", "Cabinet", "Teacher", "Geography", "Things", "Morning", "Leads"]:
		for thing: Node in _in(group).get_children():
			if not ["Cupboard", "TeacherDesk"].has(str(thing.name)):
				_quiet(thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_SCHOOL result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# The house

func _house() -> void:
	var room: Node3D = _in("Room")
	var wall: Material = _material("SchoolWall", Color("ccc7b3"))
	_span(room, "Floor", Vector3(-X - 0.2, -0.12, -Z - 0.12), Vector3(X + 0.2, 0, Z + 0.32), _material("SchoolFloor", Color("71604a")))
	_span(room, "Ceiling", Vector3(-X - 0.2, HIGH, -Z - 0.12), Vector3(X + 0.2, HIGH + 0.15, Z + 0.32), _material("SchoolCeiling", Color("c4c0b0")))
	_span(room, "BoardWall", Vector3(-X - 0.2, 0, -Z - 0.12), Vector3(-X, HIGH, Z + 0.32), wall)
	_span(room, "MapWall", Vector3(X, 0, -Z - 0.12), Vector3(X + 0.2, HIGH, Z + 0.32), wall)
	# The door's wall: x -3.55 .. -2.65, y to 2.06.
	_span(room, "DoorWallA", Vector3(-X, 0, -Z - 0.12), Vector3(-3.55, HIGH, -Z), wall)
	_span(room, "DoorWallB", Vector3(-2.65, 0, -Z - 0.12), Vector3(X, HIGH, -Z), wall)
	_span(room, "DoorWallHigh", Vector3(-3.55, 2.06, -Z - 0.12), Vector3(-2.65, HIGH, -Z), wall)
	# The windows' wall, 0.32 thick.
	_span(room, "WindowWallLow", Vector3(-X, 0, Z), Vector3(X, SILL - 0.021, Z + 0.32), wall)
	_span(room, "WindowWallHigh", Vector3(-X, SILL + 1.5, Z), Vector3(X, HIGH, Z + 0.32), wall)
	var from: float = -X
	for i: int in 4:
		var to: float = WINDOWS[i] - 1.0 if i < 3 else X
		_span(room, "WindowPost%d" % i, Vector3(from, SILL - 0.021, Z), Vector3(to, SILL + 1.5, Z + 0.32), wall)
		if i < 3:
			from = WINDOWS[i] + 1.0
			_place(room, "school_window", "Window%d" % (i + 1), Vector3(WINDOWS[i], SILL, Z), 180.0)
	# The joints between the pieces would let the sun in.
	for piece: Node in room.get_children():
		if piece is MeshInstance3D:
			(piece as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_place(room, "school_trim", "Trim", Vector3.ZERO)
	_place(room, "panel_radiator_a", "RadiatorA", Vector3(-2.80, 0.075, Z), 180.0)
	_place(room, "panel_radiator_a", "RadiatorB", Vector3(-0.06, 0.082, Z), 180.0)
	_place(room, "panel_radiator_b", "RadiatorC", Vector3(2.72, 0.075, Z), 180.0)
	var door: Node3D = _place(room, "school_door", "Door", Vector3(-3.543, 0, -Z - 0.026), 0.0)
	_spot(door, "UseDoor", "leave", "school", Vector3(0.62, 1.10, 0.03), 0.40, 1.9)
	_label(door, "DoorNote", "Släck. Lås.\nSkärmarna också.\n/Agneta", _at(0.445, 0.86, 0.0228), 0.036, hand_font, PEN_BLUE, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_box(door, "DoorNotePaper", Vector3(0.297, 0.21, 0.0006), Vector3(0.445, 0.86, 0.0220), _material("CopyPaper", Color("d8d6cc")))
	_label(door, "RoomSign", "DATORSAL", Transform3D(Basis(Vector3.UP, PI), Vector3(0.445, 1.905, -0.0225)), 0.062, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_thing(room, "wall_clock", "Clock", Vector3(-X, 2.42, 2.36), 90.0, Vector3(0.26, 0.26, 0.04))
	_place(room, "school_plan", "Plan", Vector3(-4.06, 1.62, -Z), 0.0, Vector3(0, 0, 0.6))


## In the morning they are drawn, but for the gap. In the evening they are open, all but the one whose hooks
## are gone: school_room.gd shows the one or the other.
func _curtains() -> void:
	var room: Node3D = _in("Room")
	_place(room, "school_curtain_rail", "CurtainRail", Vector3(0, 2.665, Z - 0.05), 180.0)
	var hang := Vector3(0, 2.66, Z - 0.056)
	for entry: Array in [["CurtainsDrawn", [["wide", -3.62, 0.0], ["wide", -2.62, 0.4], ["wide", -1.60, 0.0], ["wide", 0.21, -0.3], ["wide", 2.30, 0.0], ["wide", 3.36, 0.3]]],
			["CurtainsOpen", [["gathered", -4.02, 0.0], ["gathered", -1.52, 0.5], ["gathered", -1.24, -0.6], ["gathered", 1.98, 0.3], ["gathered", 3.98, 0.0]]],
			["CurtainStuck", [["loose", 1.27, 0.0]]]]:
		var holder := Node3D.new()
		_add(room, holder, entry[0] as String)
		var number: int = 0
		for one: Array in entry[1]:
			number += 1
			_place(holder, "school_curtain_" + str(one[0]), "Curtain%d" % number, hang + Vector3(float(one[1]), 0, 0), 180.0, Vector3(0, 0, float(one[2])))
	(room.get_node("CurtainsOpen") as Node3D).visible = false


func _corridor() -> void:
	var here: Node3D = _in("Corridor")
	var wall: Material = _material("SchoolCorridorWall", Color("c3bda4"))
	_span(here, "CorridorFloor", Vector3(-8.0, -0.12, FAR - 0.1), Vector3(4.0, 0, -Z - 0.12), _material("SchoolCorridorFloor", Color("77736a")))
	_span(here, "CorridorCeiling", Vector3(-8.0, 2.72, FAR - 0.1), Vector3(4.0, 2.85, -Z - 0.12), _material("SchoolCeiling", Color("c4c0b0")))
	_span(here, "CorridorFar", Vector3(-8.0, 0, FAR - 0.1), Vector3(4.0, 2.72, FAR), wall)
	_span(here, "CorridorNearA", Vector3(-8.0, 0, -Z - 0.135), Vector3(-3.62, 2.72, -Z - 0.121), wall)
	_span(here, "CorridorNearB", Vector3(-2.58, 0, -Z - 0.135), Vector3(4.0, 2.72, -Z - 0.121), wall)
	_span(here, "CorridorNearHigh", Vector3(-3.62, 2.10, -Z - 0.135), Vector3(-2.58, 2.72, -Z - 0.121), wall)
	# They end inside the classroom's wall. Level with its inner side the corridor's yellow paint would show through in the corner by the cabinet.
	_span(here, "CorridorEndA", Vector3(-8.1, 0, FAR), Vector3(-8.0, 2.72, -Z - 0.06), wall)
	_span(here, "CorridorEndB", Vector3(4.0, 0, FAR), Vector3(4.1, 2.72, -Z - 0.06), wall)
	_place(here, "school_corridor", "CorridorThings", Vector3.ZERO)
	_label(here, "NameTags", "7B", _at(-3.55, 1.58, FAR + 0.002), 0.09, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_place(here, "school_lamp", "CorridorLamp", Vector3(-3.4, 2.72, -4.5), 0.0)


# ---------------------------------------------------------------------------
# The teacher's end, and what is left of the geography

func _teacher() -> void:
	var here: Node3D = _in("Teacher")
	var board: Node3D = _place(here, "school_chalkboard", "Chalkboard", Vector3(-X, 0.90, -0.30), 90.0)
	_spot(board, "LookBoard", "look", "board", Vector3(0, 0.62, 0.04), 0.55, 2.4)
	var chalk := Color("d9d8ce")
	var middle: Transform3D = _marker(board, "Chalk_Middle", board)
	_hand(board, "ChalkTitle", "Europas floder", middle * Transform3D(Basis.IDENTITY, Vector3(-0.30, 0.42, 0)), 0.135, chalk, 1.2)
	_label(board, "ChalkTask", "1. Välj en flod.\n2. Var börjar den? Var slutar den?\n3. En sida. Med EGNA ord.", middle * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(0.6)), Vector3(-0.10, 0.26, 0)), 0.088, hand_font, chalk, 1.68)
	_hand(board, "ChalkSave", "Spara i DIN mapp", middle * Transform3D(Basis.IDENTITY, Vector3(-0.34, -0.36, 0)), 0.080, Color("cdb24f"), -1.5)
	var right: Transform3D = _marker(board, "Chalk_Right", board)
	_hand(board, "ChalkKeep", "SUDDAS EJ", right * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.45, 0)), 0.078, Color("c98d93"), 2.0)
	_hand(board, "ChalkRivers", "Donau  285 mil\nRhen  123 mil\nTorne älv  52 mil", right * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, 0)), 0.076, chalk, -1.0)

	var desk: Node3D = _place(here, "school_teacher_desk", "TeacherDesk", Vector3(-3.22, 0, 1.34), 88.0)
	var on: Transform3D = desk.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.74, 0))
	var things: Node3D = _place(here, "school_teacher_things", "TeacherThings", Vector3.ZERO)
	things.transform = on
	_label(things, "TestTitle", "Prov: Nordens huvudstäder\n\nNamn: ______________\n\n1. Sverige\n2. Norge\n3. Finland\n4. Danmark\n5. Island",
			_marker(things, "Label_Top", things) * Transform3D(Basis.IDENTITY, Vector3(0, 0.125, 0)), 0.0105, print_font, PRINT_DARK, 0.17)
	_place(here, "school_swivel", "TeacherChair", Vector3(-3.86, 0, 1.22), 62.0)
	_place(here, "mug", "TeacherMug", on * Vector3(0.12, 0, -0.16), 200.0)
	_place(here, "school_overhead", "Overhead", Vector3(-3.10, 0, -0.52), 82.0)
	_place(here, "school_bin", "Bin", Vector3(-4.22, 0, -2.86), 20.0)
	# The teacher's own computer is only here when the teacher is.
	_place(_in("Morning"), "school_laptop", "TeacherLaptop", on * Vector3(-0.08, 0, 0.02), 88.0 + 176.0)


func _geography() -> void:
	var here: Node3D = _in("Geography")
	var map: Node3D = _place(here, "school_map", "Map", Vector3(X, 2.60, 1.22), -90.0, Vector3(0, 0, -0.7))
	_spot(map, "LookMap", "look", "map", Vector3(0, -0.60, 0.03), 0.50, 2.4)
	_place(here, "school_cupboard", "Cupboard", Vector3(2.62, 0, -Z + 0.225), 0.0)
	_place(here, "school_globe", "Globe", Vector3(2.44, 1.872, -Z + 0.23), 24.0)
	_place(here, "school_lost", "LostBox", Vector3(0.62, SILL + 0.009, Z + 0.075), 186.0)
	_label(here.get_node("LostBox"), "LostText", "KVARGLÖMT", _marker(here.get_node("LostBox") as Node3D, "Label", here.get_node("LostBox")) * Transform3D(Basis(Vector3(0, 0, 1), 0.03), Vector3.ZERO), 0.052, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_place(here, "school_plant", "Geranium", Vector3(-3.38, SILL + 0.009, Z + 0.075), 40.0)
	var other: Node3D = _place(here, "school_plant", "GeraniumSmall", Vector3(3.30, SILL + 0.009, Z + 0.08), 200.0)
	other.scale = Vector3.ONE * 0.8


# ---------------------------------------------------------------------------
# Sixteen computers

func _tables() -> void:
	for table: String in TABLES:
		var entry: Array = TABLES[table]
		_place(_in("Tables"), entry[0] as String, table, Vector3(float(entry[1]), 0, float(entry[2])), float(entry[3]))


## Where the computer with this number stands: the middle of its place, on top of its table, +z towards
## whoever sits there.
func _seat(number: int) -> Transform3D:
	var pc: Array = PCS[number]
	var table: Array = TABLES[str(pc[0])]
	return _at(float(table[1]), float(table[4]), float(table[2]), float(table[3])) * Transform3D(Basis.IDENTITY, Vector3(float(pc[1]), 0, 0))


func _edge(number: int) -> float:
	return float((TABLES[str(PCS[number][0])] as Array)[5]) * 0.5


func _put(node: Node3D, where: Transform3D) -> void:
	node.transform = where


func _turned(x: float, y: float, z: float, yaw: float) -> Transform3D:
	return _at(x, y, z, yaw)


func _computers() -> void:
	var here: Node3D = _in("Computers")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2001
	_sheets = null
	for number: int in PCS:
		var pc: Array = PCS[number]
		var flat: bool = pc[2] == "a"
		var seat: Transform3D = _seat(number)
		var turn: float = float(pc[3])
		var id: String = "s_pc%02d" % number
		var back: float = float(pc[4])
		if str(pc[0]) in DUCTED and flat:
			back = maxf(back, 0.015)                                            # the plugs need room in front of the duct
		var edge: float = _edge(number)
		var side: float = float(pc[5])
		var middle: float = 0.0 if flat else -0.085 * side
		var pc_at: Transform3D = seat * (_turned(0, 0, -0.070 + back, turn) if flat else _turned(0.235 * side, 0, -0.080 + back, turn * -0.7))
		var body: Node3D = _device(here, "school_pc_a" if flat else "school_pc_b", "Pc%02d" % number, id, PackedStringArray(["eth0"]), Vector3.ZERO, 0.0, Vector3(0, 0.62 if flat else 0.45, 0))
		_put(body, pc_at)
		var screen := Node3D.new()
		_add(here, screen, "Screen%02d" % number)
		screen.set_meta("page", PAGES[number])
		screen.set_meta("flat", not flat)
		_put(screen, seat * (_turned(0.0, 0.108, -0.076 + back, turn * 1.3) if flat else _turned(middle, 0, -0.085 + back, turn)))
		var monitor: Node3D = _place(screen, "crt_monitor" if flat else "monitor", "Model", Vector3.ZERO)
		_spot(screen, "UsePc%02d" % number, "pc", id, Vector3(0, 0.23 if flat else 0.27, 0.20 if flat else 0.03), 0.17, PC_REACH)
		# The number, in the teacher's hand: whose turn it is to be without.
		var tag: Node3D = _place(screen, "school_tag", "Tag", Vector3(rng.randf_range(-0.11, 0.11), (0.386 if flat else 0.435) + 0.022, 0.175 if flat else 0.026), 0.0, Vector3(-6, 0, rng.randf_range(-7, 7)))
		_label(tag, "Number", str(number), _marker(tag, "Label", tag), 0.056, hand_font, PEN_RED if number == 7 or number == 12 else MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		if HOODS.has(number):
			_place(screen, "school_hood", "Hood", Vector3(0, 0.388, 0.150), rng.randf_range(-2, 2), Vector3(0, 0, rng.randf_range(-2, 2)))
		var keys: Node3D = _place(here, "school_keyboard" if flat or number == 11 else "school_keyboard_dark", "Keyboard%02d" % number, Vector3.ZERO)
		_put(keys, seat * _turned(middle + rng.randf_range(-0.05, 0.03), 0, edge - rng.randf_range(0.105, 0.135) * (0.84 if flat else 1.0), rng.randf_range(-7, 7)))
		if AT_HAND.has(number):
			var keys_at: Array = AT_HAND[number][0]
			_put(keys, seat * _turned(middle + float(keys_at[0]), 0, edge - float(keys_at[1]), float(keys_at[2])))
		var mouse_x: float = middle + (0.300 if number != 9 else -0.300)       # one of them is left-handed
		var over: bool = number == 15
		var mouse: Node3D = _place(here, "school_mouse_over" if over else "mouse", "Mouse%02d" % number, Vector3.ZERO)
		_put(mouse, seat * _turned(mouse_x + rng.randf_range(-0.02, 0.03), 0, edge - rng.randf_range(0.10, 0.17), rng.randf_range(-22, 16)))
		if AT_HAND.has(number):
			var mouse_at: Array = AT_HAND[number][1]
			_put(mouse, seat * _turned(middle + float(mouse_at[0]), 0, edge - float(mouse_at[1]), float(mouse_at[2])))
		_leads(number, seat, body, monitor, keys, mouse, flat)
	_panel()
	_bind("PcLeads")


## The four leads of one computer and the two of its screen's power. They are only collected here: all of them become one mesh.
## Every one goes from the back of a plug to the back of another. In the frame of the seat: +z is where somebody sits.
func _leads(number: int, seat: Transform3D, body: Node3D, monitor: Node3D, keys: Node3D, mouse: Node3D, flat: bool) -> void:
	var home: Transform3D = seat.affine_inverse()
	var on := func(x: float, y: float, z: float) -> Vector3: return home * (body.transform * Vector3(x, y, z))
	var pc_way: Vector3 = (body.transform.basis * Vector3(0, 0, -1)).normalized()
	var screen_way: Vector3 = ((monitor.get_parent() as Node3D).transform.basis * (Vector3(0, 0, -1) if flat else Vector3(0, -1, -0.12))).normalized()
	var at: Dictionary[String, Vector3] = {"vga": _marker(body, "Cable_Vga").origin, "power": _marker(body, "Cable_Power").origin, "kbd": _marker(body, "Cable_Kbd").origin,
			"mouse": _marker(body, "Cable_Mouse").origin, "screen": _marker(monitor, "Cable_Vga").origin, "mains": _marker(monitor, "Cable_Power").origin}
	var dark: Color = LEAD_BEIGE if flat else LEAD_BLACK
	_plug_shape("d", at["vga"], pc_way, dark.darkened(0.12), not flat)
	_plug_shape("d", at["screen"], screen_way, dark.darkened(0.12))
	_plug_shape("round", at["kbd"], pc_way, Color("6a5a86"))
	_plug_shape("round", at["mouse"], pc_way, Color("4f7d5a"))
	_plug_shape("iec", at["power"], pc_way, LEAD_BLACK)
	_plug_shape("iec", at["mains"], screen_way, LEAD_BLACK)
	var in_plug: Dictionary[String, Vector3] = {}
	for key: String in at:
		in_plug[key] = home * (at[key] + (screen_way if key in ["screen", "mains"] else pc_way) * 0.009)
	var g: Vector3 = in_plug["vga"]
	var v: Vector3 = in_plug["screen"]
	var p: Vector3 = in_plug["power"]
	var w: Vector3 = in_plug["mains"]
	var k: Vector3 = home * _marker(keys, "Cable_Out").origin
	var m: Vector3 = home * _marker(mouse, "Cable_Out").origin
	var back: float = -_edge(number)
	var ends: Array[String] = ["its plug", "its plug"]
	var vga: Array[Vector3] = []
	var kbd: Array[Vector3] = []
	var rat: Array[Vector3] = []
	if flat:
		# The screen stands on it: straight down behind, and the thin ones along the back, over the plug for the mains.
		var z: float = minf(v.z, g.z) - 0.004
		vga = [v, Vector3(v.x, v.y - 0.018, v.z - 0.001), Vector3(v.x, v.y - 0.06, z), Vector3(lerpf(v.x, g.x, 0.5), 0.145, z), Vector3(g.x, 0.085, g.z - 0.004), Vector3(g.x, 0.055, g.z - 0.001), g]
		kbd = [k, Vector3(k.x - 0.03, 0.007, k.z - 0.007), on.call(-0.150, 0.003, 0.2085), on.call(-0.214, 0.003, 0.2070), on.call(-0.2225, 0.003, 0.190), on.call(-0.2225, 0.003, -0.150), on.call(-0.2225, 0.040, -0.190), on.call(-0.214, 0.085, -0.2050),
				on.call(-0.190, 0.090, -0.2070), on.call(-0.088, 0.089, -0.2080), on.call(-0.070, 0.066, -0.2125), in_plug["kbd"]]
		rat = [m, Vector3(m.x - 0.008, 0.005, m.z - 0.016) if m.x > 0.235 else Vector3(m.x + 0.016, 0.004, m.z + 0.002), on.call(0.2300, 0.003, 0.120), on.call(0.2235, 0.003, 0.050), on.call(0.2235, 0.003, -0.150), on.call(0.2225, 0.040, -0.190), on.call(0.214, 0.085, -0.2045),
				on.call(0.190, 0.091, -0.2060), on.call(-0.020, 0.090, -0.2060), on.call(-0.045, 0.084, -0.2070), on.call(-0.052, 0.062, -0.2125), in_plug["mouse"]]
	else:
		var side: float = float(PCS[number][5])
		var foot: float = v.z - 0.108                                               # behind the foot of the screen
		var way: float = signf(g.x - v.x)
		vga = [v, Vector3(v.x, v.y - 0.030, v.z - 0.022), Vector3(v.x, 0.045, foot), Vector3(v.x + way * 0.03, 0.0045, foot - 0.014), Vector3(lerpf(v.x, g.x, 0.45), 0.0040, g.z - 0.010),
				Vector3(g.x - way * 0.040, 0.0050, g.z - 0.016), Vector3(g.x, 0.045, g.z - 0.012), Vector3(g.x, 0.110, g.z - 0.004), g]
		if number == 9:
			# The mouse is on the other side of the case, so this one goes round behind it.
			kbd = [k, Vector3(k.x - 0.03, 0.007, k.z - 0.012), Vector3(lerpf(k.x, -0.14, 0.6), 0.003, 0.070), on.call(0.094, 0.003, 0.100), on.call(0.094, 0.003, -0.170), on.call(0.082, 0.003, -0.1955), on.call(-0.055, 0.003, -0.1955),
					on.call(-0.074, 0.020, -0.1965), on.call(-0.077, 0.100, -0.1970), on.call(-0.074, 0.255, -0.1975), on.call(-0.064, 0.281, -0.2000), in_plug["kbd"]]
			rat = [m, Vector3(m.x - 0.018, 0.004, m.z + 0.003), on.call(-0.096, 0.003, 0.185), on.call(-0.0945, 0.003, 0.120), on.call(-0.0945, 0.003, -0.175)]
		else:
			var lane: float = minf(k.z, m.z) - 0.024
			kbd = [k, Vector3(k.x - 0.03 * side * -1.0, 0.0085, k.z - 0.014), Vector3(lerpf(k.x, (on.call(-0.11 if side > 0.0 else 0.09, 0, 0.2) as Vector3).x, 0.7), 0.0085, lane - 0.008), on.call(-0.1120 if side > 0.0 else 0.070, 0.003, 0.1975 if side < 0.0 else 0.160)]
			rat = [m, Vector3(m.x - 0.014, 0.004, m.z - 0.016), Vector3(lerpf(m.x, k.x, 0.5) if side < 0.0 else m.x - 0.05, 0.003, lane + 0.004), on.call(-0.082 if side > 0.0 else 0.070, 0.003, 0.2045)]
			# The one on the bench that has the mouse drawn in close: both leads go round behind it to the case.
			if number == 16:
				kbd.insert(kbd.size() - 1, Vector3(m.x + 0.040, 0.0085, lane - 0.008))
				rat = [m, Vector3(m.x, 0.004, m.z - 0.022), Vector3(m.x + 0.040, 0.003, m.z - 0.026), rat[rat.size() - 1]]
			if side < 0.0:                                       # past the front of the case, to the side where its sockets are
				kbd.append_array([on.call(-0.080, 0.003, 0.1975), on.call(-0.0945, 0.003, 0.180)] as Array[Vector3])
				rat.append_array([on.call(-0.084, 0.003, 0.2045), on.call(-0.1000, 0.003, 0.186)] as Array[Vector3])
				kbd.append(on.call(-0.0945, 0.003, -0.175) as Vector3)
				rat.append(on.call(-0.1000, 0.003, -0.180) as Vector3)
			else:
				kbd.append_array([on.call(-0.1030, 0.003, 0.080), on.call(-0.1000, 0.003, -0.180)] as Array[Vector3])
				rat.append_array([on.call(-0.0930, 0.003, 0.190), on.call(-0.0945, 0.003, 0.150)] as Array[Vector3])
				rat.append(on.call(-0.0945, 0.003, -0.175) as Vector3)
			var out: float = -0.0045 if side > 0.0 else 0.0
			kbd.append_array([on.call(-0.090 + out, 0.020, -0.1970), on.call(-0.080 + out, 0.100, -0.1975), on.call(-0.074 + out, 0.260, -0.1980), on.call(-0.064, 0.281, -0.2005), in_plug["kbd"]] as Array[Vector3])
		var outer: float = -0.0045 if side < 0.0 else 0.0
		rat.append_array([on.call(-0.090 + outer, 0.020, -0.2030), on.call(-0.080 + outer, 0.100, -0.2035), on.call(-0.074 + outer, 0.240, -0.2035), on.call(-0.064, 0.263, -0.2030), in_plug["mouse"]] as Array[Vector3])
	# Power: into the table's duct where there is one, and else over the edge behind to a strip on the floor.
	var power: Array[Vector3] = [p, Vector3(p.x, p.y - 0.024, p.z - 0.002)]
	var mains: Array[Vector3] = [w, Vector3(w.x, w.y - 0.020, w.z - 0.004) if flat else Vector3(w.x, w.y - 0.030, w.z - 0.022)]
	var table: Node3D = _in("Tables").get_node(str(PCS[number][0])) as Node3D
	var place: int = 1 if float(PCS[number][1]) < 0.0 else 2
	if _has(table, "Mains_1"):
		var sockets: Array[Vector3] = [_marker(table, "Mains_%d" % place).origin, _marker(table, "MainsB_%d" % place).origin]
		if not flat:
			sockets.reverse()                                    # the case stands to the right of its screen here
		for i: int in 2:
			_plug_shape("schuko", sockets[i], seat.basis.z.normalized(), LEAD_BLACK if i == 0 else LEAD_GREY)
		var a: Vector3 = home * sockets[0] + Vector3(0, 0, 0.007)
		var b: Vector3 = home * sockets[1] + Vector3(0, 0, 0.007)
		var from_side: float = signf(p.x - a.x)
		if flat:
			power.append_array([Vector3(p.x - from_side * 0.012, 0.005, -0.292), Vector3(a.x + from_side * 0.036, 0.0042, -0.3010), Vector3(a.x + from_side * 0.005, 0.012, a.z)] as Array[Vector3])
			mains.append_array([Vector3(w.x, 0.180, -0.3055), Vector3(lerpf(w.x, b.x, 0.6), 0.128, -0.3065), Vector3(b.x, 0.096, -0.3055)] as Array[Vector3])
		else:
			power.append_array([Vector3(p.x, 0.080, -0.298), Vector3(p.x - 0.020, 0.006, -0.3055), Vector3(a.x + 0.050, 0.0042, -0.3065), Vector3(a.x + 0.005, 0.012, a.z)] as Array[Vector3])
			mains.append_array([Vector3(w.x, 0.080, w.z - 0.105), Vector3(lerpf(w.x, b.x, 0.6), 0.074, -0.270), Vector3(b.x, 0.092, -0.3000)] as Array[Vector3])
		power.append_array([Vector3(a.x, 0.028, a.z), a] as Array[Vector3])
		mains.append_array([Vector3(b.x, 0.076, b.z), b] as Array[Vector3])
	else:
		var strip: Node3D = _in("Cabinet").get_node(str(ON_STRIP[number][0])) as Node3D
		power.append_array([Vector3(p.x, 0.050, minf(p.z - 0.004, back + 0.030)), Vector3(p.x, 0.010, back + 0.008)] as Array[Vector3])
		if flat:
			mains.append_array([Vector3(w.x + 0.005, 0.110, minf(w.z - 0.002, back + 0.020)), Vector3(w.x + 0.008, 0.012, back + 0.006)] as Array[Vector3])
		else:
			# Over the lead that lies on the table between the screen and the case.
			mains.append_array([Vector3(w.x, 0.034, w.z - 0.108), Vector3(w.x, 0.0125, g.z - 0.010), Vector3(w.x, 0.0058, back + 0.010)] as Array[Vector3])
		for i: int in 2:
			var lead: Array[Vector3] = power if i == 0 else mains
			var x: float = lead[lead.size() - 1].x
			lead.append_array([Vector3(x, 0.0036, back - 0.0030), Vector3(x, -0.0060, back - 0.0085), Vector3(x, -0.030, back - 0.0095), Vector3(x, -0.200, back - 0.0095)] as Array[Vector3])
			var in_it: Transform3D = _marker(strip, "Socket_%d" % int(ON_STRIP[number][i + 1]))
			_plug_shape("schuko", in_it.origin, Vector3.UP, LEAD_BLACK if i == 0 else LEAD_GREY)
			var edge: Vector3 = seat * lead[lead.size() - 1]
			var across: Vector3 = (strip.transform.basis * Vector3(0, 0, 1)).normalized()
			across *= signf((edge - in_it.origin).dot(across))
			for stop: Vector3 in [Vector3(edge.x, 0.20, edge.z).lerp(in_it.origin + across * 0.05 + Vector3(0, 0.16, 0), 0.35), in_it.origin + across * 0.048 + Vector3(0, 0.030, 0), in_it.origin + across * 0.022 + Vector3(0, 0.0085, 0), in_it.origin + Vector3(0, 0.0075, 0)]:
				lead.append(home * stop)
	for entry: Array in [["Vga", vga, 0.0032, dark, ends], ["Kbd", kbd, 0.0020, dark, ["the keyboard", "its plug"]], ["Mouse", rat, 0.0017, dark, ["the mouse", "its plug"]],
			["PcPower", power, 0.0032, LEAD_BLACK, ends], ["ScreenPower", mains, 0.0032, LEAD_GREY, ends]]:
		var stops: Array[Vector3] = []
		for stop: Vector3 in entry[1] as Array:
			stops.append(seat * stop)
		_pull.append([_bent(stops, float(entry[2]), seat.origin.y), entry[2], entry[3], "%s%02d" % [entry[0], number], entry[4]])


## One of the plugs, small and plain: sixteen computers have seven each. `way` is out of the socket.
func _plug_shape(kind: String, at: Vector3, way: Vector3, colour: Color, on_end: bool = false) -> void:
	var z: Vector3 = way.normalized()
	var x: Vector3 = (Vector3.UP if absf(z.y) < 0.8 else Vector3.BACK).cross(z).normalized()
	var frame := Transform3D(Basis(x, z.cross(x), z), at)
	if on_end:
		frame.basis = frame.basis * Basis(Vector3.BACK, PI * 0.5)
	if kind == "d" or kind == "iec":
		for part: Array in [[Vector3(0.031, 0.0125, 0.0020), 0.001], [Vector3(0.0270, 0.0115, 0.0150), 0.0085]] if kind == "d" else [[Vector3(0.0235, 0.0165, 0.0190), 0.0085]]:
			var box := BoxMesh.new()
			box.size = part[0]
			_shapes.append([box, frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, float(part[1]))), colour])
		return
	for part: Array in [[0.0060, 0.0056, 0.0145]] if kind == "round" else [[0.0186, 0.0180, 0.0100], [0.0140, 0.0115, 0.0145]]:
		var turned := CylinderMesh.new()
		turned.bottom_radius = part[0]
		turned.top_radius = part[1]
		turned.height = part[2]
		turned.radial_segments = 14
		turned.rings = 0
		_shapes.append([turned, frame * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, float(part[2]) * 0.5)), colour])


func _pc_lead(points: Array[Vector3], radius: float, colour: Color, lead_name: String, ends: Array) -> void:
	_pull.append([_on_the_floor(points, radius), radius, colour, lead_name, ends])


## All the leads that never move, as one mesh with their colours in it.
func _bind(node_name: String) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var written: Array[Dictionary] = []      # the way of each, for tests/cable_clear.gd, in the axes that Blender writes them in
	for lead: Array in _pull:
		var path: PackedVector3Array = CableRunScript.smooth_path(lead[0] as PackedVector3Array, 0.035)
		var way: Array = []
		for at: Vector3 in path:
			way.append([snappedf(at.x, 0.0001), snappedf(-at.z, 0.0001), snappedf(at.y, 0.0001)])
		written.append({"name": lead[3], "radius": lead[1], "part": "", "ends": lead[4], "path": way})
		var tube: ArrayMesh = CableRunScript.build_tube(path, float(lead[1]), 5)
		var arrays: Array = tube.surface_get_arrays(0)
		var first: int = vertices.size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			colours.append(lead[2] as Color)
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(first + index)
	_pull.clear()
	for shape: Array in _shapes:
		var part: Array = (shape[0] as PrimitiveMesh).get_mesh_arrays()
		var where: Transform3D = shape[1]
		var first: int = vertices.size()
		vertices.append_array(where * (part[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		normals.append_array(Transform3D(where.basis, Vector3.ZERO) * (part[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		for i: int in (part[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			colours.append(shape[2] as Color)
		for index: int in part[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(first + index)
	_shapes.clear()
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = vertices
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colours
	all[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.6
	mesh.surface_set_material(0, material)
	ResourceSaver.save(mesh, LEADS, ResourceSaver.FLAG_COMPRESS)
	var instance := MeshInstance3D.new()
	instance.mesh = load(LEADS) as Mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(_in("Leads"), instance, node_name)
	instance.set_meta("extras", {"leads": JSON.stringify(written)})
	instance.set_meta("holds_cable", true)
	print("LEADS triangles=%d" % (indices.size() / 3))


func _chairs() -> void:
	var here: Node3D = _in("Chairs")
	for number: int in CHAIRS:
		var entry: Array = CHAIRS[number]
		var chair: Node3D = _place(here, entry[0] as String, "Chair%02d" % number, Vector3.ZERO)
		var seat: Transform3D = _seat(number)
		seat.origin.y = 0.0
		var middle: float = 0.0 if PCS[number][2] == "a" else -0.085 * float(PCS[number][5])
		for time: Array in [["morning", 1], ["evening", 4]]:
			var first: int = time[1]
			chair.set_meta(time[0] as String, seat * _turned(middle + float(entry[first + 1]), 0, _edge(number) + float(entry[first]), 180.0 + float(entry[first + 2])))
		if RoomScript.PUPILS.has(number):
			var who: Array = RoomScript.PUPILS[number]
			chair.set_meta("morning", seat * _turned(middle, 0, _edge(number) + float(who[1]), 180.0 + float(who[2])))
			chair.set_meta("aside", seat.basis * Vector3(float(who[3]), 0, RoomScript.ASIDE_BACK))
		chair.transform = chair.get_meta("morning") as Transform3D


# ---------------------------------------------------------------------------
# The cabinet, and what goes to it

func _cabinet() -> void:
	var here: Node3D = _in("Cabinet")
	var rack: Node3D = _place(here, "school_rack", "Rack", Vector3(X, 1.24, -2.0), -90.0)
	_spot(rack, "LookCabinet", "look", "cabinet", Vector3(0, 0.50, 0.40), 0.16, 1.8)
	var switch_at: Vector3 = _marker(rack, "Shelf_Switch").origin
	var switch: Node3D = _device(here, "switch", "Switch", "s_switch", _numbers(24), switch_at, -90.0, Vector3(-0.12, 0.06, 0))
	switch.position = switch_at
	_spot(switch, "UseSwitch", "switch", "s_switch", Vector3(0.19, 0.03, 0.10), 0.05)
	var box: Node3D = _device(here, "router_r3", "Box", "s_box", PackedStringArray(ROUTER_PORTS), _marker(rack, "Shelf_Box").origin + Vector3(-0.06, 0, 0.02), -86.0, Vector3(0, 0.06, 0))
	_spot(box, "UseBox", "router5", "s_box", Vector3(0, 0.04, 0.0), 0.08)
	_newer(rack, switch, box)
	# What it does, for whoever thinks of moving it.
	var note := Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)) * Basis(Vector3(0, 0, 1), deg_to_rad(-1.5)), Vector3(X - 0.3666, 1.24 + 0.1265, -1.90))
	_box(here, "BoxNote", Vector3(0.24, 0.052, 0.0006), Vector3.ZERO, _material("MaskingTape", Color("cdbf94"))).transform = note
	_label(here, "BoxNoteText", "DELAR UT ADRESSER\nStäng inte av  /Agneta", note * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0008)), 0.0205, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var strip: Transform3D = _marker(rack, "Label_Strip")
	for entry: Array in [["rad A", -0.072], ["B", -0.018], ["rad C", 0.036], ["kat", 0.080], ["-", 0.099]]:
		_label(here, "Strip" + str(entry[0]).validate_node_name(), entry[0] as String, strip * Transform3D(Basis.IDENTITY, Vector3(float(entry[1]), 0, 0)), 0.0105, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(here, "StripStaff", "personalrum", _marker(rack, "Label_Staff") * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), 0.0105, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var top: Transform3D = _marker(rack, "Label_Top")
	_label(here, "RackText", "NÄTET  bort med fingrarna", top * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0004)), 0.019, hand_font, Color("d9d8ce"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var line: Node3D = _device(here, "fibre_box", "Line", "s_fibre", PackedStringArray(["lan"]), Vector3(X, 1.52, -2.56), -90.0, Vector3(0, 0.12, 0))
	_spot(line, "LookLine", "look", "s_fibre", Vector3(0, 0.03, 0.04), 0.08)
	# Power for the three: a strip lies in the bottom of the cabinet.
	_place(here, "extension_block", "RackStrip", Vector3(X - 0.10, 1.254, -1.86), 272.0)
	_place(here, "extension_block", "StripBench", Vector3(4.40, 0.0, 0.55), 270.0)
	_place(here, "extension_block", "StripBenchC", Vector3(4.395, 0.0, 1.30), 272.0)
	_place(here, "extension_block", "StripBenchB", Vector3(4.38, 0.0, 2.05), 266.0)
	_place(here, "extension_block", "StripA", Vector3(-2.42, 0.0, -0.78), 268.0)
	_place(here, "extension_block", "StripRowB2", Vector3(-0.815, 0.0, 0.14), 273.0)
	_place(here, "extension_block", "StripRowB", Vector3(-0.80, 0.0, 0.52), 275.0)
	# The sockets on the walls, that make_school.py draws, as places a plug can sit in.
	var mains: Dictionary[String, Transform3D] = {"Socket_A": _at(-2.30, 0.32, -Z + 0.0345), "Socket_B": _at(0.35, 0.32, -Z + 0.0345), "Socket_Rack": _at(X - 0.0345, 1.05, -2.64, -90.0),
			"Socket_Line": _at(X - 0.0345, 1.05, -2.72, -90.0), "Socket_Bench": _at(X - 0.0345, 1.05, -2.80, -90.0)}
	for socket: String in mains:
		var mark := Marker3D.new()
		mark.transform = mains[socket]
		_add(here, mark, socket)
	# A plug that lies on a strip: its lead leaves it toward the wall, or out into the room.
	var to_wall := Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
	var to_room := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	var inlet := func(strip: String) -> Transform3D: return Transform3D(Basis.IDENTITY, _marker(here.get_node(strip) as Node3D, "Cable_In").origin)
	var on_strip := func(strip: String, socket: int, way: Basis) -> Transform3D: return Transform3D(way, _marker(here.get_node(strip) as Node3D, "Socket_%d" % socket).origin)
	var from: Vector3 = (inlet.call("RackStrip") as Transform3D).origin
	var out: Transform3D = _put_plug(here, "power_plug_white", "RackPlug", mains["Socket_Rack"])
	_lead(here, "RackPower", inlet.call("RackStrip") as Transform3D, [from + Vector3(0.002, -0.004, -0.030), Vector3(4.425, 1.262, -2.10), Vector3(4.440, 1.268, -2.22), Vector3(4.440, 1.275, -2.275), Vector3(4.440, 1.275, -2.315), Vector3(4.450, 1.235, -2.375),
			Vector3(4.452, 1.110, -2.460), Vector3(4.452, 0.995, -2.545), Vector3(4.454, 0.955, -2.605), Vector3(4.455, 0.968, -2.636)], out, 0.0034, LEAD_WHITE, 0.0, 0.0)
	# The line's own power goes down between two of the sockets.
	var line_in: Vector3 = _marker(line, "Cable_Power").origin
	out = _put_plug(here, "power_adapter_a", "LineAdapter", mains["Socket_Line"])
	_lead(here, "LinePower", Transform3D(Basis.IDENTITY, line_in), [line_in + Vector3(0, -0.040, 0), Vector3(4.490, 1.260, -2.650), Vector3(4.4945, 1.120, -2.680), Vector3(4.4945, 0.985, -2.680), Vector3(4.480, 0.945, -2.692), out.origin + Vector3(0, -0.030, 0.004)],
			out, 0.0022, LEAD_BLACK, 0.0, 0.0)
	var box_in: Vector3 = _marker(box, "Cable_Power").origin
	out = _put_plug(here, "power_adapter_a", "BoxAdapter", on_strip.call("RackStrip", 2, to_room) as Transform3D)
	_lead(here, "BoxPower", out, [out.origin + Vector3(-0.030, -0.008, -0.004), Vector3(4.240, 1.2575, -1.915), Vector3(4.120, 1.2600, -1.950), Vector3(4.088, 1.300, -1.972), Vector3(4.084, 1.380, box_in.z), box_in + Vector3(-0.014, 0, 0)],
			Transform3D(Basis.IDENTITY, box_in), 0.0022, LEAD_BLACK, 1.2525, 0.0)
	# The big one takes its power in at the back.
	var back_in := Marker3D.new()
	back_in.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.170, 0.0252, -0.1055))
	_add(switch, back_in, "Cable_PowerIn")
	var switch_in: Transform3D = _put_plug(here, "iec_plug", "SwitchPlug", switch.transform * back_in.transform)
	out = _put_plug(here, "power_plug", "SwitchMains", on_strip.call("RackStrip", 1 if (on_strip.call("RackStrip", 1, to_wall) as Transform3D).origin.z > -1.86 else 3, to_wall) as Transform3D)
	_lead(here, "SwitchPower", switch_in, [switch_in.origin + Vector3(0.030, -0.006, 0.002), Vector3(4.440, 1.520, -1.822), Vector3(4.462, 1.440, -1.812), Vector3(4.464, 1.345, out.origin.z), Vector3(4.464, 1.312, out.origin.z)], out, 0.0032, LEAD_BLACK, 0.0, 0.0)
	# How the strips on the floor get theirs.
	from = (inlet.call("StripA") as Transform3D).origin
	out = _put_plug(here, "power_plug_white", "PlugA", mains["Socket_A"])
	_lead(here, "StripAPower", inlet.call("StripA") as Transform3D, [from + Vector3(-0.002, -0.006, -0.035), Vector3(-2.44, 0.004, -1.20), Vector3(-2.50, 0.004, -2.10), Vector3(-2.37, 0.004, -3.08), Vector3(-2.325, 0.020, -3.215), Vector3(-2.302, 0.110, -3.248), out.origin + Vector3(0, -0.040, 0)],
			out, 0.0036, LEAD_WHITE, 0.0, 0.0)
	from = (inlet.call("StripRowB2") as Transform3D).origin
	out = _put_plug(here, "power_plug", "PlugB", mains["Socket_B"])
	_lead(here, "StripBPower", inlet.call("StripRowB2") as Transform3D, [from + Vector3(-0.004, -0.006, -0.035), Vector3(-0.84, 0.004, -0.20), Vector3(-0.74, 0.004, -1.20), Vector3(0.13, 0.004, -2.95), Vector3(0.325, 0.020, -3.200), Vector3(0.348, 0.110, -3.248), out.origin + Vector3(0, -0.040, 0)],
			out, 0.0036, LEAD_BLACK, 0.0, 0.0)
	from = (inlet.call("StripBench") as Transform3D).origin
	out = _put_plug(here, "power_plug_white", "PlugBench", mains["Socket_Bench"])
	_lead(here, "StripBenchPower", inlet.call("StripBench") as Transform3D, [from + Vector3(0.004, -0.006, -0.035), Vector3(4.440, 0.004, 0.10), Vector3(4.462, 0.004, -1.60), Vector3(4.464, 0.012, -2.42), Vector3(4.460, 0.110, -2.660), Vector3(4.456, 0.400, -2.800), Vector3(4.454, 0.850, -2.806),
			out.origin + Vector3(0, -0.040, 0)], out, 0.0036, LEAD_WHITE, 0.0, 0.0)
	# One from the next: there were never enough of them.
	for entry: Array in [["StripRowB", "StripRowB2", 3, to_room, -1.0], ["StripBenchC", "StripBench", 3, to_wall, 1.0], ["StripBenchB", "StripBenchC", 3, to_wall, 1.0]]:
		from = (inlet.call(entry[0]) as Transform3D).origin
		var seat: Transform3D = on_strip.call(entry[1], entry[2], entry[3])
		out = _put_plug(here, "power_plug_white", str(entry[0]) + "Plug", seat)
		var aside: float = entry[4]
		var gone: float = from.z - seat.origin.z
		_lead(here, str(entry[0]) + "Power", inlet.call(entry[0]) as Transform3D, [from + Vector3(aside * 0.004, -0.007, -0.028), Vector3(from.x + aside * 0.040, 0.004, from.z - minf(0.10, gone * 0.45)), Vector3(out.origin.x + aside * 0.030, 0.006, seat.origin.z + minf(0.10, gone * 0.35)),
				Vector3(out.origin.x + aside * 0.034, 0.030, seat.origin.z + 0.022), out.origin + Vector3(aside * 0.018, 0, 0.003)], out, 0.0036, LEAD_WHITE, 0.0, 0.0)


## What can come into the cabinet later. In the old one's place: the same ports, in the same places. A second big one lies on
## top of the first, and an R5 has room beside it on the shelf. The boxes they come in stand on the floor under it.
func _newer(rack: Node3D, switch: Node3D, box: Node3D) -> void:
	var here: Node3D = _in("Cabinet")
	_place(switch, "switch_v", "ModelV", Vector3.ZERO).visible = false
	_place(box, "router_r8", "ModelR8", Vector3.ZERO).visible = false
	var second_switch: Node3D = _device(here, "switch_v", "SwitchV", "s_s24v", _numbers(24), switch.position + Vector3(0.004, 0.049, 0.006), -90.0, Vector3(-0.12, 0.06, 0))
	_spot(second_switch, "UseSwitchV", "switch", "s_s24v", Vector3(0.19, 0.03, 0.10), 0.05)
	var second: Node3D = _device(here, "router_r8", "RouterR8", "s_r8", PackedStringArray(ROUTER_PORTS), box.position + Vector3(0.004, 0.041, 0.008), -88.0, Vector3(0, 0.07, 0))
	_spot(second, "UseRouterR8", "router5", "s_r8", Vector3(0, 0.05, 0), 0.08)
	var r5: Node3D = _device(here, "router5", "RouterR5", "s_r5", PackedStringArray(ROUTER_PORTS), box.position + Vector3(0.006, 0, -0.209), -91.0, Vector3(0, 0.07, 0))
	_spot(r5, "UseRouterR5", "router5", "s_r5", Vector3(0, 0.05, 0), 0.08)
	_label(r5, "ModelLabel", "R5", _marker(r5, "Label_Model", r5) * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)), 0.0058, print_bold, PRINT_DARK)
	for thing: Node3D in [second_switch, second, r5]:
		thing.visible = false
	var brought := Node3D.new()
	_add(scene_root, brought, "Brought")
	# [name, file, item, where, yaw, height]
	for entry: Array in [["BoxSwitch", "net_box_switch", "s24v", Vector3(3.62, 0, -2.72), 78.0, 0.106], ["BoxRouter", "net_box_router", "r8", Vector3(3.60, 0.106, -2.70), 63.0, 0.136],
			["BoxR5", "shop_box_router", "r5", Vector3(3.58, 0, -2.28), 101.0, 0.110]]:
		var parcel: Node3D = _place(brought, entry[1] as String, entry[0] as String, entry[3] as Vector3, float(entry[4]))
		_spot(parcel, "OpenBox", "box", entry[2] as String, Vector3(0, float(entry[5]), 0), 0.20, 2.2)
		parcel.visible = false
	for pair: Array in [["Switch/Model", AABB(Vector3(-0.220, 0, -0.100), Vector3(0.440, 0.0474, 0.200))], ["Switch/ModelV", AABB(Vector3(-0.220, 0, -0.100), Vector3(0.440, 0.0474, 0.200))],
			["SwitchV/Model", AABB(Vector3(-0.220, 0, -0.100), Vector3(0.440, 0.0474, 0.200))], ["Box/Model", AABB(Vector3(-0.103, 0, -0.064), Vector3(0.194, 0.0395, 0.136))],
			["Box/ModelR8", AABB(Vector3(-0.137, 0, -0.083), Vector3(0.240, 0.0471, 0.154))], ["RouterR8/Model", AABB(Vector3(-0.137, 0, -0.083), Vector3(0.240, 0.0471, 0.154))],
			["RouterR5/Model", AABB(Vector3(-0.1015, 0, -0.0715), Vector3(0.203, 0.0403, 0.143))]]:
		here.get_node(pair[0] as String).set_meta("cable_case", pair[1] as AABB)


## The wall sockets as one device: c1 .. c18 in the cabinet and r1 .. r18 out in the room. 1 to 10 are in the
## ducts of the tables, 11 is by the teacher's desk, 12 was wired and never used, 13 to 18 are the boxes of 2005.
func _panel() -> void:
	var mouths: Array[Transform3D] = []
	var rack: Node3D = _in("Cabinet").get_node("Rack") as Node3D
	for number: int in range(1, 19):
		mouths.append(_marker(rack, "Panel_%02d" % number))
	mouths.append(_marker(rack, "Panel_24"))
	var here: Node3D = _in("Computers")
	var out: Dictionary[int, Transform3D] = {}
	for number: int in PCS:
		var socket: int = PCS[number][6]
		if socket <= 10:
			var place: int = 1 if float(PCS[number][1]) < 0.0 else 2
			out[socket] = _marker(_in("Tables").get_node(str(PCS[number][0])) as Node3D, "Mouth_%d" % place)
			continue
		var seat: Transform3D = _seat(number)
		var aside: float = {5: 0.385, 8: -0.262, 9: 0.22, 14: 0.19, 15: 0.26, 16: -0.19}[number]
		var box: Node3D = _place(here, "school_socket_box", "SocketBox%d" % socket, Vector3.ZERO)
		_put(box, seat * _turned(aside, 0, -_edge(number) + 0.045, float(number * 7 % 17) - 8.0))
		out[socket] = _marker(box, "Mouth")
		var tail: Vector3 = _marker(box, "Tail").origin
		var back: Vector3 = (seat.basis * Vector3(0, 0, -1)).normalized()
		var over: Vector3 = seat * Vector3((seat.affine_inverse() * tail).x, 0.004, -_edge(number) - 0.006)
		var route: Array[Vector3] = [tail, tail + back * 0.010, over, over + Vector3(0, -0.10, 0) + back * 0.004]
		var colour: Color = Color("3f5f86") if number % 2 == 0 else LEAD_GREY
		if number == 5:
			route.append_array([Vector3(over.x - 0.008, 0.140, over.z - 0.010), Vector3(over.x + 0.010, 0.030, over.z - 0.060), Vector3(-2.280, 0.004, -1.195), Vector3(-2.15, 0.004, -1.185), Vector3(-2.05, 0.0035, -1.162), Vector3(-2.02, 0.003, -1.17)] as Array[Vector3])
		elif number == 8:
			route.append_array([Vector3(over.x - 0.006, 0.120, over.z + 0.010), Vector3(-0.735, 0.012, over.z + 0.075), Vector3(-0.730, 0.004, over.z + 0.22), Vector3(-0.732, 0.004, 2.10), Vector3(-0.572, 0.004, 2.46), Vector3(-0.532, 0.006, 2.58)] as Array[Vector3])
		elif number == 9:
			# Between the strips and the feet of the table.
			route.append_array([Vector3(over.x + 0.002, 0.120, over.z + 0.010), Vector3(-0.712, 0.012, over.z + 0.070), Vector3(-0.700, 0.004, over.z + 0.18), Vector3(-0.700, 0.004, 1.10), Vector3(-0.716, 0.004, 1.40), Vector3(-0.720, 0.004, 2.10), Vector3(-0.560, 0.004, 2.46), Vector3(-0.520, 0.006, 2.58)] as Array[Vector3])
		else:
			route = [tail, tail + back * 0.008, over, over + Vector3(0, -0.06, 0), Vector3(X - 0.050, 0.64, over.z + 0.02), Vector3(X - 0.050, 0.625, over.z - 0.10)] as Array[Vector3]
		_pc_lead(route, 0.0028, colour, "SocketTail%d" % socket, ["the box", "under the tape" if number == 5 else "under the duct" if number == 8 or number == 9 else "the duct"])
	for entry: Array in [[11, Vector3(-X, 0.30, 2.24), 90.0], [12, Vector3(1.72, 0.30, -Z), 0.0]]:
		var plate: Node3D = _place(_in("Room"), "wall_socket_4", "Socket%d" % int(entry[0]), entry[1] as Vector3, float(entry[2]))
		out[int(entry[0])] = _marker(plate, "Port_09")
	for number: int in range(1, 19):
		mouths.append(out[number])
	var holder := Node3D.new()
	holder.set_script(DeviceViewScript)
	holder.set("device_id", "s_panel")
	var names := PackedStringArray()
	for side: String in ["c", "r"]:
		for number: int in range(1, 19):
			names.append("%s%d" % [side, number])
		if side == "c":
			names.append("c24")
	holder.set("port_names", names)
	holder.set("flag_offset", Vector3(X - 0.45, 1.86, -2.0))
	_add(_in("Cabinet"), holder, "Panel")
	holder.add_to_group("device", true)
	for i: int in mouths.size():
		var port := Marker3D.new()
		port.transform = mouths[i]
		_add(holder, port, "Port_%02d" % (i + 1))
	# What is in what, when nobody has touched it: school_room.gd draws it as one mesh, or leaves it to the game.
	var cables: Array[Array] = []
	var tones: Array[String] = ["8a8f93", "8a8f93", "3f5f86", "8a8f93", "b8a24a", "8a8f93"]
	for number: int in PCS:
		cables.append(["s_pc%02d/eth0" % number, "s_panel/r%d" % int(PCS[number][6]), tones[number % 6]])
		# Port N of the switch goes to computer N, and the sockets were numbered by somebody else. So they cross.
		cables.append(["s_panel/c%d" % int(PCS[number][6]), "s_switch/%d" % number, tones[(number * 5 + 1) % 6]])
	cables.append(["s_box/lan1", "s_switch/24", "a8503e"])
	cables.append(["s_box/lan2", "s_panel/c24", "3f5f86"])
	cables.append(["s_box/wan", "s_fibre/lan", "b8a24a"])
	scene_root.set_meta("net_cables", cables)


# ---------------------------------------------------------------------------
# Paper

func _papers() -> void:
	var here: Node3D = _in("Things")
	var board: Node3D = _place(here, "school_papers", "Papers", Vector3(-1.22, 1.55, -Z), 0.0)
	_spot(board, "LookRules", "look", "rules", Vector3(-0.42, 0.03, 0.02), 0.24, 1.9)
	_spot(board, "LookTurns", "look", "turns", Vector3(0.065, 0.09, 0.02), 0.20, 1.9)
	var rules: Transform3D = _marker(board, "Sheet_Rules", board)
	_label(board, "RulesTitle", "DATORSALEN", rules * Transform3D(Basis.IDENTITY, Vector3(0, -0.030, 0)), 0.044, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(board, "RulesText", "1. Inga jackor på borden.\n2. Ingen mat. Ingen läsk.\n3. Rör inte sladdarna. Säg till.\n4. Byt inte bakgrundsbild.\n5. Kulan i musen ska sitta fast.\n6. Stäng av skärmen när du går.\n7. In med stolen.",
			rules * Transform3D(Basis.IDENTITY, Vector3(-0.178, -0.098, 0)), 0.0245, print_font, PRINT_DARK, 0.0)
	_label(board, "RulesAdded", "8. Den låga stolen går\n    i tur och ordning.", rules * Transform3D(Basis(Vector3(0, 0, 1), 0.02), Vector3(-0.005, -0.500, 0)), 0.029, hand_font, PEN_RED, 0.35)
	var turns: Transform3D = _marker(board, "Sheet_Turns", board)
	_label(board, "TurnsTitle", "UTAN NÄT", turns * Transform3D(Basis(Vector3(0, 0, 1), 0.015), Vector3(0, -0.026, 0)), 0.036, hand_font, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	# The same three every day. What changes is who has to sit there.
	for column: Array in [["TurnsDays", "\nmån\ntis\nons\ntors\nfre", -0.110, PEN_BLUE], ["Turns6", "nr 6\nLinus\nSara\nAli\nMoa\nErik", -0.054, MARKER_BLACK], ["Turns11", "nr 11\nMoa\nErik\nJosef\nLinus\nSara", 0.012, MARKER_BLACK], ["Turns14", "nr 14\nJosef\nIda\nHanna\nAli\nTove", 0.076, MARKER_BLACK]]:
		_label(board, column[0] as String, column[1] as String, turns * Transform3D(Basis(Vector3(0, 0, 1), -0.008), Vector3(float(column[2]), -0.090, 0)), 0.0255, hand_font, column[3] as Color, 0.0)
	_label(board, "TurnsNote", "Byt inte plats!", turns * Transform3D(Basis(Vector3(0, 0, 1), 0.05), Vector3(0.02, -0.355, 0)), 0.028, hand_font, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	var lunch: Transform3D = _marker(board, "Sheet_Lunch", board)
	_label(board, "LunchTitle", "MATSEDEL", lunch * Transform3D(Basis.IDENTITY, Vector3(0, -0.030, 0)), 0.024, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	_label(board, "LunchText", "Måndag: Fiskpinnar\nTisdag: Pannkaka\nOnsdag: Korvgryta\nTorsdag: Ärtsoppa\nFredag: Fiskpinnar", lunch * Transform3D(Basis.IDENTITY, Vector3(0.004, -0.080, 0)), 0.0165, print_font, PRINT_DARK, 0.176)
	_hand(board, "LunchPen", "IGEN?", lunch * Transform3D(Basis.IDENTITY, Vector3(0.036, -0.245, 0)), 0.030, PEN_BLUE, 9.0)
	var lost: Transform3D = _marker(board, "Sheet_Lost", board)
	_label(board, "LostNote", "HITTAD: en svart\nvante, vänster.\nFråga Agneta.", lost * Transform3D(Basis.IDENTITY, Vector3(0.004, -0.030, 0)), 0.0205, hand_font, PEN_BLUE, 0.185)


## What pupils have with them. Nothing of it is here in the evening.
func _pupils_things() -> void:
	var here: Node3D = _in("Morning")
	var floor_at := func(number: int, x: float, z: float, yaw: float) -> Transform3D:
		var seat: Transform3D = _seat(number)
		seat.origin.y = 0.0
		return seat * _turned(x, 0, _edge(number) + z, yaw)
	for entry: Array in [["school_bag", 2, -0.36, -0.16, 200.0], ["school_bag_grey", 12, -0.38, -0.12, 150.0], ["school_bag_grey", 10, 0.40, -0.14, 20.0], ["school_bag", 13, -0.42, -0.06, 95.0], ["school_bag_grey", 16, -0.44, 0.00, -30.0]]:
		_put(_place(here, entry[0] as String, "Bag%d" % int(entry[1]), Vector3.ZERO), floor_at.call(int(entry[1]), float(entry[2]), float(entry[3]), float(entry[4])) as Transform3D)
	for number: int in [3, 7]:
		var jacket: Node3D = _place(here, "school_jacket", "Jacket%d" % number, Vector3.ZERO)
		jacket.transform = _in("Chairs").get_node("Chair%02d" % number).get_meta("morning") as Transform3D
	for entry: Array in [["school_book", 6, -0.02, -0.34, 12.0], ["school_pencils", 12, -0.497, -0.472, 60.0], ["school_book", 10, 0.50, -0.17, -24.0], ["school_pencils", 4, -0.389, -0.408, 0.0]]:
		var number: int = entry[1]
		if entry[0] == "school_book" and number == 6:
			continue
		_put(_place(here, entry[0] as String, "Lying%d" % number, Vector3.ZERO), _seat(number) * _turned(float(entry[2]), 0, _edge(number) + float(entry[3]), float(entry[4])))
	_put(_place(here, "school_book", "OverheadBook", Vector3.ZERO), _at(-3.02, SILL + 0.010, Z + 0.09, 170.0))


# ---------------------------------------------------------------------------
# Outside, and light

func _outside() -> void:
	var outside: Node3D = _in("Outside")
	var yard: Node3D = _place(outside, "outside_school", "Yard", Vector3.ZERO)
	scene_root.set_editable_instance(yard, true)
	for part: Node in yard.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var ground: MeshInstance3D = _box(outside, "Bounce", Vector3(12.0, 0.1, 9.0), Vector3(0, -0.90, 8.4), _plain(Color("77746a"), 0.95))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := DirectionalLight3D.new()
	sun.light_angular_distance = 0.5
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	sun.shadow_blur = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_max_distance = 46.0
	_add(outside, sun, "Sun")
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.19, -0.60, -1.0), Vector3.UP)


func _lights() -> void:
	var lights: Node3D = _in("Lights")
	# Six lamps in two rows, screwed up by two people who measured from different walls.
	for entry: Array in [["LampA", -2.86, 1.42, 90.0], ["LampB", -2.90, -1.52, 90.6], ["LampC", 0.06, 1.44, 89.4], ["LampD", 0.02, -1.50, 90.0], ["LampE", 2.98, 1.40, 90.0], ["LampF", 2.92, -1.58, 91.0]]:
		_place(lights, "school_lamp", entry[0] as String, Vector3(float(entry[1]), HIGH, float(entry[2])), float(entry[3]))
	for entry: Array in [["LightA", -2.88, 1.30, true], ["LightB", -2.88, -1.45, false], ["LightC", 0.05, 1.30, false], ["LightD", 0.05, -1.45, false], ["LightE", 2.95, 1.20, false], ["LightF", 2.95, -1.45, true]]:
		var light: OmniLight3D = _omni(entry[0] as String, Vector3(float(entry[1]), 2.62, float(entry[2])), TUBE, 0.55, 5.4, entry[3] as bool, 0.35)
		light.light_specular = 0.35
	# What comes through the cloth, or in through the glass when the curtains are open: one wide soft light to
	# each window, with no shadow. school_room.gd gives them their colour.
	for i: int in 3:
		var pane: OmniLight3D = _omni("WindowLight%d" % (i + 1), Vector3(WINDOWS[i], 1.75, 2.75), Color("e0b060"), 0.5, 5.6, false, 0.9)
		pane.light_specular = 0.0
		pane.light_cull_mask = 0xFFFFF & ~CLOTH_LAYER      # it stands in for the cloth, and must not shine on it
	var hall: OmniLight3D = _omni("CorridorLight", Vector3(-3.2, 2.45, -4.55), Color("f3e8c8"), 0.9, 5.0, false, 0.3)
	hall.light_specular = 0.2
	for entry: Array in [["RoomReflections", Vector3(0, HIGH * 0.5, 0), Vector3(X * 2.0, HIGH, Z * 2.0), Vector3(0.2, 0.15, 0.3)], ["CorridorReflections", Vector3(-2.0, 1.36, (FAR - Z - 0.12) * 0.5), Vector3(12.0, 2.72, 2.28), Vector3(-1.2, 0.2, 0)]]:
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
	sky_material.sky_curve = 0.12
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
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.0
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.08
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = false
	env.sdfgi_energy = 1.6
	env.sdfgi_bounce_feedback = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	# Chalk hangs in the air, and is seen where the sun comes through the gap.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.005
	env.volumetric_fog_albedo = Color("d8d2c2")
	env.volumetric_fog_length = 12.0
	env.volumetric_fog_ambient_inject = 0.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

## A person's marker has +Z the way they face. For the player and cameras it is -Z.
func _places() -> void:
	var places: Node3D = _in("Places")
	var sitting: Transform3D = _in("Chairs").get_node("Chair12").get_meta("morning") as Transform3D
	var marks: Dictionary[String, Transform3D] = {
		"Start": _at(-3.05, 0, -2.62, 214.0),
		"SeatPupil": sitting,
		"StandAgneta": _at(-0.75, 0, -2.90, -80.0),
		"StandAgnetaCabinet": _at(3.72, 0, -1.10, 212.0),
		"StandAgnetaWindow": _at(-3.62, 0, 2.62, 150.0),
		"StandTeacher": _at(-3.92, 0, 0.18, 78.0),
		"StandPupilA": _at(2.42, 0, 1.92, -142.0),
		"StandPupilB": _at(0.52, 0, -1.42, -168.0),
		"CameraDoor": _at(-3.05, 1.62, -2.75, 215.0),
		"CameraRoom": _at(-3.75, 1.62, -0.90, 252.0),
		"CameraBack": _at(3.10, 1.62, -1.70, 62.0),
		"CameraCabinet": _at(3.35, 1.62, -2.0, -90.0),
		"CameraRow": _at(0.42, 1.55, 1.10, 90.0),
		"RoomMiddle": _at(0, 1.2, 0),
		"HoleBell": _at(-3.10, 2.42, -Z),
		"Boiler": _at(3.9, 0.02, 3.0),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = marks["Start"]
	_add(scene_root, start, "Start")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	for entry: Array in [
		["Floor", Vector3(-X - 0.2, -0.2, FAR - 0.2), Vector3(X + 0.2, 0, Z + 0.4)],
		["BoardWall", Vector3(-X - 0.2, 0, -Z - 0.12), Vector3(-X, HIGH, Z + 0.3)],
		["MapWall", Vector3(X, 0, -Z - 0.12), Vector3(X + 0.2, HIGH, Z + 0.3)],
		["WindowWall", Vector3(-X, 0, Z), Vector3(X, HIGH, Z + 0.3)],
		["DoorWallA", Vector3(-X, 0, -Z - 0.12), Vector3(-3.55, HIGH, -Z)],
		["DoorWallB", Vector3(-2.65, 0, -Z - 0.12), Vector3(X, HIGH, -Z)],
		["Radiators", Vector3(-3.45, 0, Z - 0.17), Vector3(3.25, 0.75, Z)],
		["Cupboard", Vector3(2.15, 0, -Z), Vector3(3.09, 1.9, -Z + 0.45)],
		["Rack", Vector3(X - 0.42, 1.24, -2.30), Vector3(X, 1.80, -1.70)],
		["RackDoor", Vector3(X - 0.16, 0, -2.36), Vector3(X, 0.55, -1.76)],
	]:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	for table: String in TABLES:
		var entry: Array = TABLES[table]
		var wide: float = {"school_table": 1.60, "school_table_single": 0.78, "school_desk_old": 1.40, "school_bench": 2.74}[entry[0]]
		var high: float = float(entry[4])
		_solid(solid, table, Vector3(wide, high, float(entry[5])), Vector3(float(entry[1]), high * 0.5, float(entry[2])), float(entry[3]))
	_solid(solid, "TeacherDesk", Vector3(1.45, 0.74, 0.72), Vector3(-3.22, 0.37, 1.34), 88.0)
	_solid(solid, "Overhead", Vector3(0.52, 1.0, 0.48), Vector3(-3.10, 0.5, -0.52), 82.0)
	_solid(solid, "TeacherChair", Vector3(0.44, 0.8, 0.44), Vector3(-3.86, 0.4, 1.22), 62.0)
	# Only what stands on wheels in the open is walked round. The aisles are 0.85 m, as they are, and one
	# pushes past a school chair without thinking of it.
	for number: int in CHAIRS:
		if not str(CHAIRS[number][0]).begins_with("school_swivel"):
			continue
		var shape := CylinderShape3D.new()
		shape.radius = 0.19
		shape.height = 0.8
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = (_in("Chairs").get_node("Chair%02d" % number) as Node3D).position + Vector3(0, 0.4, 0)
		_add(solid, collider, "Chair%02d" % number)
	var body := CylinderShape3D.new()
	body.radius = 0.17
	body.height = 1.2
	for number: int in RoomScript.PUPILS:
		var pupil := CollisionShape3D.new()
		pupil.shape = body
		pupil.position = (_in("Chairs").get_node("Chair%02d" % number).get_meta("morning") as Transform3D).origin + Vector3(0, 0.6, 0)
		pupil.disabled = true
		_add(solid, pupil, "Pupil%02d" % number)
	var teacher := CollisionShape3D.new()
	teacher.shape = body
	teacher.position = (_in("Places").get_node("StandTeacher") as Node3D).position + Vector3(0, 0.6, 0)
	teacher.disabled = true
	_add(solid, teacher, "Teacher")
	_solid(solid, "Door", Vector3(0.88, 2.03, 0.05), Vector3.ZERO, 0.0)


## Flat places a hanging cable can come to rest on: [area in x and z, height].
## What a cable that is laid by hand goes round: on the tables what stands on them, and the ducts, and on the floor the chairs and the bags.
func _in_the_way() -> void:
	for number: int in PCS:
		var flat: bool = PCS[number][2] == "a"
		var name_of: String = "%02d" % number
		_goes_round(_in("Computers").get_node("Pc" + name_of) as Node3D, [AABB(Vector3(-0.212, 0, -0.200), Vector3(0.424, 0.49, 0.402)) if flat else AABB(Vector3(-0.087, 0, -0.190), Vector3(0.174, 0.36, 0.384))])
		_goes_round(_in("Computers").get_node("Keyboard" + name_of) as Node3D)
		_goes_round(_in("Computers").get_node("Mouse" + name_of) as Node3D)
		if not flat:
			_goes_round(_in("Computers").get_node("Screen%s/Model" % name_of) as Node3D)
		_goes_round(_in("Chairs").get_node("Chair" + name_of) as Node3D)
	for table: String in DUCTED:
		var boxes: Array[AABB] = [AABB(Vector3(-0.750, 0.72, -0.377), Vector3(1.500, 0.107, 0.063))]
		for x: float in [-0.74, 0.74]:
			for z: float in [-0.31, 0.31]:
				boxes.append(AABB(Vector3(x - 0.020, 0, z - 0.020), Vector3(0.040, 0.68, 0.040)))
		_goes_round(_in("Tables").get_node(table) as Node3D, boxes)
	_goes_round(_in("Tables").get_node("TableB2") as Node3D, [AABB(Vector3(-0.620, 0, -0.32), Vector3(0.040, 0.70, 0.64)), AABB(Vector3(0.580, 0, -0.32), Vector3(0.040, 0.70, 0.64))])
	for strip: String in ["StripBench", "StripBenchC", "StripBenchB", "StripA", "StripRowB", "StripRowB2"]:
		_goes_round(_in("Cabinet").get_node(strip) as Node3D)
	for thing: Node in _in("Morning").get_children():
		if str(thing.name).begins_with("Bag") or str(thing.name).begins_with("Lying") or str(thing.name).begins_with("Jacket"):
			_goes_round(thing as Node3D)


## How a cable comes out between a computer and the duct behind it, or out of the duct: up in the narrow gap, over the duct,
## and down behind the table. The one by the teacher's desk goes straight down the wall.
func _ways_out() -> Dictionary:
	var out: Dictionary = {}
	for number: int in PCS:
		var table: String = PCS[number][0]
		if table not in DUCTED:
			continue
		var seat: Transform3D = _seat(number)
		var place: int = 1 if float(PCS[number][1]) < 0.0 else 2
		var port: Transform3D = _marker(_in("Computers").get_node("Pc%02d" % number) as Node3D, "Port_01")
		var mouth: Transform3D = _marker(_in("Tables").get_node(table) as Node3D, "Mouth_%d" % place)
		for entry: Array in [["Pc%02d" % number, port], ["Socket%d" % int(PCS[number][6]), mouth]]:
			var end: Vector3 = _tip(entry[1] as Transform3D)
			var here: Vector3 = seat.affine_inverse() * end
			var top: float = 0.1055 + 0.0045
			var behind: float = -_edge(number)
			out[entry[0]] = [_round_the(end), _down(seat, here.x, behind, [Vector3(here.x, lerpf(here.y, top, 0.45), lerpf(here.z, -0.294, 0.6)), Vector3(here.x, top + 0.010, -0.303), Vector3(here.x, top + 0.001, -0.330),
					Vector3(here.x, top, -0.352), Vector3(here.x, top + 0.001, behind - 0.003), Vector3(here.x, top - 0.014, behind - 0.013)]), table, 3]
	# On a table without a duct: straight over its edge, and from the little box back over its own lid.
	for number: int in [5, 8, 9]:
		var seat: Transform3D = _seat(number)
		var behind: float = -_edge(number)
		var end: Vector3 = _tip(_marker(_in("Computers").get_node("Pc%02d" % number) as Node3D, "Port_01"))
		var here: Vector3 = seat.affine_inverse() * end
		out["Pc%02d" % number] = [_round_the(end), _down(seat, here.x, behind, [Vector3(here.x, maxf(here.y * 0.65, 0.016), minf(here.z - 0.010, behind - 0.006)), Vector3(here.x, -0.015, behind - 0.015)]), "", -1]
		end = _tip(_marker(_in("Computers").get_node("SocketBox%d" % int(PCS[number][6])) as Node3D, "Mouth"))
		here = seat.affine_inverse() * end
		var x: float = here.x - 0.012
		out["Socket%d" % int(PCS[number][6])] = [_round_the(end), _down(seat, x, behind, [Vector3(here.x - 0.002, 0.028, here.z + 0.014), Vector3(here.x - 0.006, 0.050, here.z - 0.004), Vector3(x, 0.044, behind + 0.060), Vector3(x, 0.036, behind + 0.018),
				Vector3(x, 0.010, behind - 0.012)]), "", -1]
	var wall: Transform3D = _marker(_in("Room").get_node("Socket11") as Node3D, "Port_09")
	var tip: Vector3 = _tip(wall)
	out["Socket11"] = [_round_the(tip), PackedVector3Array([tip + Vector3(0.006, -0.05, 0), Vector3(tip.x - 0.004, 0.10, tip.z), Vector3(tip.x + 0.03, 0.006, tip.z)]), "the wall", 0]
	return out


func _tip(port: Transform3D) -> Vector3:
	return port.origin + port.basis.z.normalized() * PLUG_LONG


func _round_the(end: Vector3) -> AABB:
	return AABB(end - Vector3.ONE * 0.028, Vector3.ONE * 0.056)


## These points at a table, and on down behind it to the floor, all in the room's measures.
func _down(seat: Transform3D, x: float, behind: float, first: Array) -> PackedVector3Array:
	var floor_at: float = -seat.origin.y
	var stops := PackedVector3Array()
	for stop: Vector3 in first + [Vector3(x, -0.10, behind - 0.015), Vector3(x, floor_at * 0.55, behind - 0.018), Vector3(x, floor_at + 0.10, behind - 0.028), Vector3(x, floor_at + 0.007, behind - 0.080)]:
		stops.append(seat * stop)
	return stops


func _surfaces() -> Array:
	var flat: Array = []
	for table: String in TABLES:
		var entry: Array = TABLES[table]
		var wide: float = {"school_table": 1.60, "school_table_single": 0.78, "school_desk_old": 1.40, "school_bench": 2.74}[entry[0]]
		var deep: float = float(entry[5])
		flat.append([Rect2(float(entry[1]) - deep * 0.5, float(entry[2]) - wide * 0.5, deep, wide), float(entry[4])])
	flat.append([Rect2(-3.58, 0.62, 0.72, 1.45), 0.74])
	flat.append([Rect2(X - 0.42, -2.29, 0.42, 0.58), 1.252])
	return flat
