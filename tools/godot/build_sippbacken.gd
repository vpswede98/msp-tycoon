extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/sippbacken.tscn: Sippbacken, a home for nine old people, January 2009.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_sippbacken.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## Its one idea: a long floor with the sun at its end. Everything in here has two owners: it is somebody's home and somebody's
## place of work. A brick house from 1971 with two floors, painted yellow in 1996. The office was taken out of a corner of the hall
## then, with plasterboard, against the old concrete round the lift.
##
## In metres, the floor at y = 0. -z is the way the corridor's window looks, about south-east.
##   Corridor       x -1.10 .. 1.10   z -14.00 .. 0.00   2.40 high, nine doors: W1..W5 to the left, E1..E4 to the right
##   Neck           x -1.10 .. 1.10   z   0.00 .. 2.10   between the kitchen and the office
##   Entrance hall  x -1.10 .. 3.20   z   2.10 .. 6.60   the front door in the south wall, at x 0
##   Office         x  1.20 .. 3.20   z   0.05 .. 2.05   four square metres
##   Lift room      x  1.20 .. 3.20   z  -2.30 .. -0.25  concrete toward the office and the shaft
##   Stair hall     x  3.30 .. 6.00   z   0.05 .. 3.60   the lift, and the stairs with their gate
##   Kitchen        x -5.20 .. -1.20  z   0.10 .. 3.00
##   Day room       x -7.20 .. -1.20  z   3.10 .. 8.10   with the medicine room in its corner, x -2.90 .. -1.20, z 6.50 .. 8.10

const SCENE := "res://game/places/sippbacken.tscn"
const ENVIRONMENT := "res://game/places/sippbacken_environment.tres"
const RoomScript := preload("res://game/places/sippbacken_room.gd")

const HIGH := 2.50
const LOW := 2.40            ## the corridor's ceiling
const END := -14.0
const DOOR_WIDE := 1.0       ## the hole in the wall
const DOOR_HIGH := 2.10
const WARM := Color("ffe9cf")
const SKY := Color("cfdcec")
const TUBE := Color("e6ebe2")

## The nine rooms: [middle of the door, which side of the corridor, which way its hinge is, the name on it].
const ROOMS: Dictionary[String, Array] = {
	"W1": [-2.30, -1, "R", "Ingrid Sjödin"], "W2": [-3.72, -1, "L", "Nils Åhs"], "W3": [-7.78, -1, "R", "Märta Wiklund"],
	"W4": [-9.22, -1, "L", "Evert Norin"], "W5": [-12.08, -1, "R", "Gunborg Hed"],
	"E1": [-4.52, 1, "L", "Elsa Rönn"], "E2": [-5.98, 1, "R", "Karl-Erik Ström"], "E3": [-10.36, 1, "L", "Signe Ödman"], "E4": [-11.82, 1, "R", "Tyra Lindh"],
}

var _solids: Array[Array] = []        # [name, lowest corner, highest corner]
## What nobody walks through.
const FURNITURE: Dictionary[String, Array] = {
	"Corridor": ["EndChair", "EndTable", "Wheelchair", "LinenCart"], "Hall": ["Coats", "Rollator", "Bench"], "Office": ["Desk", "Chair", "PrinterTable"], "LiftRoom": ["LiftPump", "Christmas"],
	"StairHall": ["Gate", "Stairs", "Plant", "Polisher"], "Kitchen": ["Line", "Fridge", "Table"], "RoomE1": ["Bed", "Dresser"],
	"DayRoom": ["ArmchairHis", "SideTable", "ReadingLamp", "Sofa", "Tv", "Cage", "Dining", "Radio", "Bookshelf", "DayDesk", "DayChair", "MedicineDesk"],
}
var _see_stop: PackedStringArray = PackedStringArray()


func _init() -> void:
	_begin("Sippbacken")
	scene_root.set_script(RoomScript)
	for group: String in ["House", "Outside", "Corridor", "Hall", "Office", "LiftRoom", "StairHall", "Kitchen", "DayRoom", "Medicine", "RoomE1", "Doors", "Lights", "Places"]:
		_group(group)
	_house()
	_doors()
	_outside()
	_corridor()
	_hall()
	_office()
	_lift_room()
	_stair_hall()
	_kitchen()
	_day_room()
	_medicine()
	_room_e1()
	_lights()
	_environment()
	_places()
	_collision()
	_shades()
	for words: Node in scene_root.find_children("*", "Label3D", true, false):
		if (words as Label3D).font == hand_font and (words as Label3D).outline_size == 0:
			_firm(words as Label3D, 4)
	_for_cables()
	for group: String in ["Corridor", "Hall", "Office", "LiftRoom", "StairHall", "Kitchen", "DayRoom", "Medicine", "RoomE1", "Doors"]:
		for thing: Node in _in(group).get_children():
			_quiet(thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_SIPPBACKEN result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# The house

## A wall with holes in it, from its lowest to its highest corner. It runs along x or z, whichever is longer, and each hole is
## [from, to, lowest, highest] along it. What is left of it stops the player and the look.
func _wall(wall_name: String, low: Vector3, high: Vector3, material: Material, holes: Array = [], solid: bool = true) -> void:
	var house: Node3D = _in("House")
	var along_x: bool = high.x - low.x > high.z - low.z
	var from: float = low.x if along_x else low.z
	var to: float = high.x if along_x else high.z
	var count: int = 0
	var piece := func(a: float, b: float, y0: float, y1: float) -> void:
		if b - a < 0.001 or y1 - y0 < 0.001:
			return
		var p := Vector3(a, y0, low.z) if along_x else Vector3(low.x, y0, a)
		var q := Vector3(b, y1, high.z) if along_x else Vector3(high.x, y1, b)
		var part: String = "%s%d" % [wall_name, house.get_child_count()]
		_span(house, part, p, q, material)
		if solid:
			_solids.append([part, p, q])
			_see_stop.append(part)
	holes.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for hole: Array in holes:
		piece.call(from, float(hole[0]), low.y, high.y)
		piece.call(float(hole[0]), float(hole[1]), low.y, float(hole[2]))
		piece.call(float(hole[0]), float(hole[1]), float(hole[3]), high.y)
		from = float(hole[1])
		count += 1
	piece.call(from, to, low.y, high.y)


func _hole_for(middle: float, wide: float = DOOR_WIDE, high: float = DOOR_HIGH) -> Array:
	return [middle - wide * 0.5, middle + wide * 0.5, 0.0, high]


func _house() -> void:
	var house: Node3D = _in("House")
	var wall: Material = _material("SippWall")
	var hall: Material = _material("SippWallHall")
	var plain: Material = _material("SippWallPlain")
	var day: Material = _material("SippWallDay")
	var kitchen: Material = _material("SippWallKitchen")
	var own_room: Material = _material("SippWallRoom")
	var concrete: Material = _material("SippConcrete")
	var bare: Material = _material("SippConcreteBare")
	var lift: Material = _material("SippWallLift")
	var ceiling: Material = _material("SippCeiling")
	var floor_material: Material = _material("SippFloor")

	# The floor lies in the corridor, the hall and the day room. The kitchen and the lift room have their own.
	_span(house, "FloorCorridor", Vector3(-1.22, -0.2, END - 0.3), Vector3(5.5, 0, -2.36), floor_material)
	_span(house, "FloorCorridorB", Vector3(-1.22, -0.2, -2.36), Vector3(1.16, 0, 2.10), floor_material)
	_span(house, "FloorWest", Vector3(-7.5, -0.2, END - 0.3), Vector3(-1.22, 0, 0.0), floor_material)
	_span(house, "FloorLift", Vector3(1.16, -0.2, -2.36), Vector3(3.3, 0, -0.1), _material("SippFloorLift"))
	_span(house, "FloorOffice", Vector3(1.16, -0.2, -0.1), Vector3(3.3, 0, 2.10), floor_material)
	_span(house, "FloorStairs", Vector3(3.3, -0.2, -2.4), Vector3(6.3, 0, 2.10), floor_material)
	_span(house, "FloorHall", Vector3(-1.16, -0.2, 2.10), Vector3(6.3, 0, 6.9), floor_material)
	_span(house, "FloorKitchen", Vector3(-5.5, -0.2, 0.0), Vector3(-1.22, 0, 3.05), _material("SippFloorKitchen"))
	_span(house, "FloorDay", Vector3(-7.5, -0.2, 3.05), Vector3(-1.16, 0, 8.4), floor_material)
	_span(house, "CeilingCorridor", Vector3(-1.22, LOW, END - 0.3), Vector3(1.22, LOW + 0.3, -0.25), ceiling)
	_span(house, "CeilingWest", Vector3(-7.5, HIGH, END - 0.3), Vector3(-1.10, HIGH + 0.2, 8.4), ceiling)
	_span(house, "CeilingEast", Vector3(1.10, HIGH, END - 0.3), Vector3(5.5, HIGH + 0.2, -2.36), ceiling)
	_span(house, "CeilingMiddle", Vector3(-1.22, HIGH, -0.25), Vector3(4.95, HIGH + 0.2, 6.9), ceiling)
	_span(house, "CeilingLift", Vector3(1.10, HIGH, -2.36), Vector3(3.45, HIGH + 0.2, -0.25), ceiling)
	_span(house, "CeilingStairs", Vector3(4.95, HIGH, 1.15), Vector3(6.3, HIGH + 0.2, 3.7), ceiling)

	# The corridor. Its right side is plasterboard on studs all the way, and its end is brick with a window.
	var west: Array = []
	var east: Array = [_hole_for(-1.36, 0.90)]
	for room: String in ROOMS:
		(west if int(ROOMS[room][1]) < 0 else east).append(_hole_for(float(ROOMS[room][0])))
	_wall("CorridorWest", Vector3(-1.22, 0, END), Vector3(-1.10, LOW + 0.02, 0.05), wall, west)
	_wall("CorridorEast", Vector3(1.10, 0, END), Vector3(1.20, LOW + 0.02, -0.25), wall, east)
	_wall("CorridorEnd", Vector3(-1.22, 0, END - 0.3), Vector3(1.22, LOW + 0.02, END), wall, [[-0.70, 0.70, 0.70, 2.16]])
	_wall("OuterWest", Vector3(-5.5, 0, END - 0.3), Vector3(-5.2, HIGH, 3.05), kitchen, [[0.95, 2.25, 1.02, 2.12]])
	_wall("OuterWestEnd", Vector3(-5.2, 0, END - 0.3), Vector3(-1.22, HIGH, END), plain)
	_wall("OuterEast", Vector3(5.2, 0, END - 0.3), Vector3(5.5, HIGH, -2.0), own_room, [[-4.55, -3.15, 0.72, 2.05]])
	_wall("OuterEastEnd", Vector3(1.22, 0, END - 0.3), Vector3(5.2, HIGH, END), plain)
	# The beam where the old house's concrete goes over the corridor, and the wall it belongs to.
	_span(house, "Beam", Vector3(-1.22, 2.16, -0.25), Vector3(1.22, HIGH, 0.05), concrete)
	_wall("ConcreteOffice", Vector3(1.10, 0, -0.10), Vector3(3.45, HIGH, 0.05), concrete)
	_wall("ConcreteLift", Vector3(1.10, 0, -0.25), Vector3(3.45, HIGH, -0.10), bare)
	_wall("ConcreteShaft", Vector3(3.20, 0, -2.36), Vector3(3.40, HIGH, -0.25), bare)
	_wall("LiftNorth", Vector3(1.20, 0, -2.36), Vector3(3.20, HIGH, -2.30), lift)
	_wall("LiftFront", Vector3(1.1995, 0, -2.30), Vector3(1.23, HIGH, -0.25), lift, [_hole_for(-1.36, 0.90)], false)
	_wall("RoomE1North", Vector3(1.20, 0, -2.40), Vector3(5.2, HIGH, -2.36), own_room)
	_wall("RoomE1South", Vector3(1.20, 0, -5.32), Vector3(5.2, HIGH, -5.26), own_room)
	_wall("RoomE1Front", Vector3(1.1995, 0, -5.26), Vector3(1.23, HIGH, -2.40), own_room, [_hole_for(-4.52)], false)

	# The office: three thin walls. The one to the neck has a pane, so that one of them sees who comes.
	_wall("OfficeWest", Vector3(1.10, 0, 0.05), Vector3(1.20, HIGH, 2.05), hall, [[0.62, 1.62, 1.12, 2.02]])
	_wall("OfficeSouth", Vector3(1.10, 0, 2.05), Vector3(3.30, HIGH, 2.15), hall, [_hole_for(2.55, 0.90)])
	_wall("OfficeEast", Vector3(3.20, 0, 0.05), Vector3(3.30, HIGH, 2.05), hall)

	# The kitchen's wall to the neck, and on past the coats to the day room.
	_wall("HallWest", Vector3(-1.16, 0, 0.05), Vector3(-1.10, HIGH, 6.6), hall, [_hole_for(1.42, 0.90), [3.95, 5.45, 0.0, DOOR_HIGH]])
	_wall("KitchenEast", Vector3(-1.20, 0, 0.05), Vector3(-1.16, HIGH, 3.05), kitchen, [_hole_for(1.42, 0.90)], false)
	_wall("DayEast", Vector3(-1.20, 0, 3.05), Vector3(-1.16, HIGH, 8.4), day, [[3.95, 5.45, 0.0, DOOR_HIGH]], false)
	_wall("KitchenNorth", Vector3(-5.2, 0, 0.0), Vector3(-1.22, HIGH, 0.10), kitchen)
	_wall("KitchenSouth", Vector3(-5.2, 0, 3.0), Vector3(-1.2, HIGH, 3.05), kitchen, [[-3.70, -2.30, 0.98, 1.68]])
	_wall("DayNorth", Vector3(-7.5, 0, 3.05), Vector3(-1.2, HIGH, 3.10), day, [[-3.70, -2.30, 0.98, 1.68]])
	_wall("DayWest", Vector3(-7.5, 0, 3.10), Vector3(-7.2, HIGH, 8.4), day, [[3.75, 5.35, 0.72, 2.12], [5.95, 7.55, 0.72, 2.12]])
	_wall("DaySouth", Vector3(-7.2, 0, 8.1), Vector3(-1.2, HIGH, 8.4), day, [[-6.35, -4.35, 0.72, 2.12]])
	_wall("HallSouth", Vector3(-1.16, 0, 6.6), Vector3(3.5, HIGH, 6.9), hall, [[-0.52, 0.52, 0.0, 2.10], [0.86, 1.86, 0.90, 2.05]])
	_wall("HallEast", Vector3(3.20, 0, 2.15), Vector3(3.30, HIGH, 6.6), hall, [[2.15, 3.62, 0.0, 2.16]])
	_wall("StairSouth", Vector3(3.30, 0, 3.62), Vector3(6.3, HIGH, 3.72), hall)
	_wall("StairEast", Vector3(6.0, 0, -2.4), Vector3(6.3, 5.2, 3.62), hall, [[-1.62, -0.72, 2.55, 3.75]])
	_wall("LiftFace", Vector3(3.40, 0, -0.10), Vector3(4.90, HIGH, 0.05), concrete, [[3.70, 4.60, 0.0, 2.06]])
	_solids.append(["LiftLeaf", Vector3(3.70, 0, -0.10), Vector3(4.60, 2.06, 0.02)])       # its door, which never opens here
	_see_stop.append("LiftLeaf")
	_wall("ShaftEast", Vector3(4.80, 0, -2.4), Vector3(4.95, 5.2, 0.05), concrete)
	_span(house, "StairOverhang", Vector3(4.90, HIGH, 0.05), Vector3(4.95, 5.2, 1.15), plain)
	_span(house, "StairOverhangSouth", Vector3(4.95, HIGH + 0.2, 1.15), Vector3(6.0, 5.2, 1.25), plain)
	_span(house, "StairNorth", Vector3(4.95, 0, -2.5), Vector3(6.0, 5.2, -2.4), plain)
	_span(house, "StairRoof", Vector3(4.8, 5.2, -2.5), Vector3(6.3, 5.3, 1.25), ceiling)
	_span(house, "ShaftBack", Vector3(3.40, 0, -2.4), Vector3(4.80, HIGH, -2.36), bare)

	# The medicine room: two thin walls in the corner of the day room.
	_wall("MedicineWest", Vector3(-3.0, 0, 6.40), Vector3(-2.90, HIGH, 8.1), day, [_hole_for(7.16, 0.90)])
	_wall("MedicineNorth", Vector3(-2.90, 0, 6.40), Vector3(-1.2, HIGH, 6.50), day)

	for model: Array in [["sipp_trim", "Trim"], ["sipp_rail", "Handrails"], ["sipp_trunks", "Trunking"]]:
		_thing(house, model[0] as String, model[1] as String, Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(house, "sipp_window_end", "WindowEnd", Vector3(0, 0.70, END), 0.0, Vector3(1.4, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_kitchen", "WindowKitchen", Vector3(-5.2, 1.02, 1.60), 90.0, Vector3(1.3, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_day", "WindowDayA", Vector3(-7.2, 0.72, 4.55), 90.0, Vector3(1.6, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_day", "WindowDayB", Vector3(-7.2, 0.72, 6.75), 90.0, Vector3(1.6, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_south", "WindowDayC", Vector3(-5.35, 0.72, 8.1), 180.0, Vector3(2.0, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_room", "WindowE1", Vector3(5.2, 0.72, -3.85), -90.0, Vector3(1.4, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_hall", "WindowHall", Vector3(1.36, 0.90, 6.6), 180.0, Vector3(1.0, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_window_stairs", "WindowStairs", Vector3(6.0, 2.55, -1.17), -90.0, Vector3(0.9, 0.05, 0.3), Vector3(0, 0, -0.15))
	_thing(house, "sipp_office_pane", "OfficePane", Vector3(1.10, 1.12, 1.12), -90.0, Vector3(1.0, 0.03, 0.1), Vector3(0, 0, -0.05))


# ---------------------------------------------------------------------------
# The doors. A leaf turns round its own origin, at the hinge. "L" goes from there along its own +x, "R" along -x, and its front, the
# side with the sign, faces its own +z.

func _hang(door_name: String, file: String, at: Vector3, yaw: float, hand: String, wide: float) -> Node3D:
	var hinge := Vector3(-wide * 0.5 if hand == "L" else wide * 0.5, 0, 0)
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at) * Transform3D(Basis.IDENTITY, hinge)
	_add(_in("Doors"), holder, door_name)
	var way: float = 1.0 if hand == "L" else -1.0
	_thing(holder, file + ("_r" if hand == "R" else ""), "Leaf", Vector3.ZERO, 0.0, Vector3(wide - 0.07, 2.06, 0.04), Vector3(way * wide * 0.5, 1.03, 0))
	holder.set_meta("hand", hand)
	holder.set_meta("wide", wide)
	return holder


func _doors() -> void:
	for room: String in ROOMS:
		var entry: Array = ROOMS[room]
		var side: float = float(entry[1])
		var door: Node3D = _hang(room, "sipp_door_room", Vector3(side * 1.128, 0, float(entry[0])), 90.0 if side < 0.0 else -90.0, entry[2] as String, DOOR_WIDE)
		_spot(door, "LookDoor", "look", "room_" + room.to_lower(), Vector3((0.48 if entry[2] == "L" else -0.48), 1.42, 0.02), 0.20, 1.9)
	_hang("lift_room", "sipp_door_plain", Vector3(1.128, 0, -1.36), -90.0, "R", 0.90)
	_hang("office", "sipp_door_plain", Vector3(2.55, 0, 2.122), 0.0, "R", 0.90)
	_hang("kitchen", "sipp_door_kitchen", Vector3(-1.128, 0, 1.42), 90.0, "L", 0.90)
	_hang("medicine", "sipp_door_glass", Vector3(-2.972, 0, 7.16), -90.0, "R", 0.90)
	_hang("day_left", "sipp_door_double", Vector3(-1.172, 0, 5.075), 90.0, "L", 0.75)
	_hang("day_right", "sipp_door_double", Vector3(-1.172, 0, 4.325), 90.0, "R", 0.75)
	_hang("entrance", "sipp_door_entrance", Vector3(0, 0, 6.64), 180.0, "L", 1.04)
	for entry: Array in [["lift_room", 1.9], ["office", 1.9], ["kitchen", 1.9], ["medicine", 1.9], ["entrance", 2.0]]:
		var door: Node3D = _in("Doors").get_node(entry[0] as String) as Node3D
		var wide: float = float(door.get_meta("wide"))
		var middle: float = wide * 0.5 if door.get_meta("hand") == "L" else -wide * 0.5
		var spot: Node3D = _spot(door, "UseDoor", "leave" if entry[0] == "entrance" else "door", "sippbacken" if entry[0] == "entrance" else entry[0] as String, Vector3(middle, 1.05, 0.0), 0.4, float(entry[1]))
		_wide_door(spot, Vector2(wide * 0.5 - 0.12, 0.92))


# ---------------------------------------------------------------------------

func _outside() -> void:
	var outside: Node3D = _in("Outside")
	if ResourceLoader.exists(MODELS + "sipp_outside.glb"):
		var around: Node3D = _place(outside, "sipp_outside", "Garden", Vector3.ZERO)
		scene_root.set_editable_instance(around, true)
		for part: Node in around.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What the windows get back from the snow.
	_box(outside, "Bounce", Vector3(60.0, 0.2, 60.0), Vector3(0, -0.75, -4.0), _plain(Color("c3cfdb"), 0.95))
	var sun := DirectionalLight3D.new()
	sun.light_energy = 3.0
	sun.light_angular_distance = 0.0      # an angle makes every shadow of it dearer. The blur does for a sun this low
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.8
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 24.0
	_add(outside, sun, "Sun")


func _corridor() -> void:
	var here: Node3D = _in("Corridor")
	_thing(here, "sipp_curtains_end", "Curtains", Vector3(0, 0, END), 0.0, Vector3(1.9, 1.5, 0.05), Vector3(0, 1.45, 0.05))
	_thing(here, "sipp_end_chair", "EndChair", Vector3(-0.66, 0, -13.36), 38.0, Vector3(0.58, 0.85, 0.58))
	_thing(here, "sipp_end_table", "EndTable", Vector3(-0.02, 0, -13.70), 3.0, Vector3(0.44, 0.55, 0.36))
	var chair: Node3D = _thing(here, "sipp_wheelchair", "Wheelchair", Vector3(0.74, 0, -8.66), -174.0, Vector3(0.64, 0.92, 1.02))
	_label(chair, "Whose", "SIPPBACKEN 2", _marker(chair, "Name", chair), 0.0135, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_thing(here, "sipp_linen_cart", "LinenCart", Vector3(-0.83, 0, -10.62), 90.0, Vector3(0.92, 1.05, 0.44))
	var things: Node3D = _thing(here, "sipp_corridor_things", "Things", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_label(things, "Caption", "Invigningen 12 september 1971", _marker(things, "Caption_1971", things), 0.0115, letter_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var times: Node3D = _thing(here, "sipp_floor_times", "FloorTimes", Vector3(-1.10, 1.50, 0.24), 90.0, Vector3(0.21, 0.30, 0.002), Vector3.ZERO)
	var sheet: Transform3D = _marker(times, "Text", times)
	_label(times, "Head", "GOLVET I KORRIDOREN", sheet * Transform3D(Basis.IDENTITY, Vector3(0, 0.112, 0)), 0.0135, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(times, "Days", "Måndag   kl. 12–14\nOnsdag     kl. 12–14\nFredag     kl. 12–14", sheet * Transform3D(Basis.IDENTITY, Vector3(-0.075, 0.080, 0)), 0.0140, letter_font, PRINT_DARK)
	_label(times, "Why", "Golvet är halt medan det\npoleras. Inga vagnar, inga\nstegar, inga sladdar.\nDagrummet är öppet.", sheet * Transform3D(Basis.IDENTITY, Vector3(-0.082, 0.004, 0)), 0.0112, letter_font, PRINT_DARK)
	_hand(times, "Added", "Gäller ALLA!  /Kontoret", sheet * Transform3D(Basis.IDENTITY, Vector3(0.012, -0.100, 0)), 0.0150, PEN_RED, 3.0)
	_spot(times, "ReadTimes", "look", "floor_times", Vector3(0, 0, 0.01), 0.15, 2.0)
	# What is on each door: the name in its frame, and the one thing of their own. W4 came on the second of January, and has nothing yet.
	for room: String in ROOMS:
		var leaf: Node3D = _in("Doors").get_node(room + "/Leaf") as Node3D
		if not _has(leaf, "Name"):
			continue
		var plate: Transform3D = _marker(leaf, "Name", leaf)
		if room == "W4":
			_hand(leaf, "Who", ROOMS[room][3] as String, plate, 0.0235, PEN_BLUE, 1.5)
		else:
			_label(leaf, "Who", ROOMS[room][3] as String, plate, 0.0172, letter_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
			var hung: Node3D = _place(leaf, "sipp_on_" + room.to_lower(), "Own", _marker(leaf, "Hang", leaf).origin + Vector3(0, 0.22 if room in ["W2", "W3", "E4"] else 0.27, 0))
			if room == "W3":
				_hand(hung, "Words", "MORMOR", _marker(hung, "Text", hung) * Transform3D(Basis.IDENTITY, Vector3(0.020, 0.062, 0)), 0.0150, Color("3d74a8"), 4.0)
			elif room == "E2":
				_label(hung, "Words", "RING PÅ", _marker(hung, "Text", hung), 0.0110, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
				_spot(hung, "RingBell", "look", "door_bell", _marker(hung, "Button", hung).origin, 0.05, 1.6)


## Thin letters go pale a few steps away. These are written with a thicker pen.
func _firm(words: Label3D, more: int) -> void:
	words.outline_size = more
	words.outline_modulate = words.modulate


func _hall() -> void:
	var here: Node3D = _in("Hall")
	_thing(here, "sipp_mat", "Mat", Vector3(0, 0, 5.86), 0.0, Vector3(1.6, 0.012, 1.3))
	_thing(here, "sipp_coats", "Coats", Vector3(-1.10, 0, 2.99), 90.0, Vector3(1.6, 1.9, 0.34), Vector3(0, 0.95, 0.17))
	_thing(here, "sipp_rollator", "Rollator", Vector3(-0.76, 0, 6.16), 64.0, Vector3(0.58, 0.86, 0.66))
	_thing(here, "sipp_hall_bench", "Bench", Vector3(3.20, 0, 5.42), -90.0, Vector3(1.20, 0.80, 0.42), Vector3(0, 0.40, 0.21))
	var board: Node3D = _thing(here, "sipp_board", "Board", Vector3(3.20, 1.52, 4.36), -90.0, Vector3(1.10, 0.80, 0.03), Vector3(0, 0, 0.015))
	if _has(board, "Paper_1"):
		var menu: Transform3D = _marker(board, "Paper_1", board)
		_label(board, "MenuHead", "MATSEDEL  V. 4", menu * _at(0, 0.165, 0), 0.0200, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		_firm(_label(board, "Menu", "Måndag\n   Köttbullar, potatis, lingon\nTisdag\n   Kalops, rödbetor\nOnsdag\n   Stekt strömming, mos\nTorsdag\n   Ärtsoppa, pannkaka\nFredag\n   Fisk i ugn, dillsås\nLördag\n   Gröt till den som vill,\n   annars pytt\nSöndag\n   Stekt kyckling, gelé",
				menu * _at(-0.122, 0.140, 0), 0.0150, letter_font, PRINT_DARK), 3)
		var music: Transform3D = _marker(board, "Paper_2", board)
		_label(board, "MusicHead", "DRAGSPEL", music * _at(0, 0.092, 0), 0.0270, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		_firm(_label(board, "Music", "i dagrummet\ntorsdag 22 januari\nkl. 14.00\n\nBerggrens spelar.\nKaffe och bulle.", music * _at(0, 0.055, 0), 0.0160, letter_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER), 3)
		_firm(_hand(board, "Mitten", "Vem har fått\nmed sig min\nblåa vante?\nDen vänstra.\nSigne, rum E3", _marker(board, "Paper_3", board) * _at(0, 0.004, 0), 0.0152, PEN_BLUE, 1.0), 6)
		_firm(_hand(board, "Barber", "Hårfrisörskan\nkommer tisdag.\nSkriv upp er.", _marker(board, "Paper_4", board) * _at(0, -0.006, 0), 0.0140, PEN_RED, -2.0), 6)
	_spot(board, "ReadBoard", "look", "board", Vector3(0, 0, 0.02), 0.45, 2.2)
	var air: Node3D = _thing(here, "sipp_aerial", "FromTheAir", Vector3(3.20, 1.62, 5.52), -90.0, Vector3(0.62, 0.46, 0.02))
	_hand(air, "Caption", "Sippbacken från luften, 1974", _marker(air, "Caption", air), 0.0155, PEN_BLUE, 0.4)
	_thing(here, "sipp_slippers", "Slippers", Vector3(2.93, 0, 5.22), -84.0, Vector3(0.50, 0.19, 0.34))
	_thing(here, "sipp_sign", "Sign", Vector3(1.66, 2.02, 2.15), 0.0, Vector3(0.74, 0.30, 0.03), Vector3(0, 0, 0.015))
	var visitors: Node3D = _thing(here, "sipp_visitors", "Visitors", Vector3(-0.80, 1.52, 6.6), 180.0, Vector3(0.24, 0.33, 0.004), Vector3.ZERO)
	var paper: Transform3D = _marker(visitors, "Text", visitors)
	_label(visitors, "Head", "TILL ER SOM HÄLSAR PÅ", paper * _at(0, 0.076, 0), 0.0142, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(visitors, "Words", "Kom när ni vill. Efter kl. 20 är\ndörren låst: ring på.\n\nTa av skorna. Tofflor finns\ni korgen.\n\nKaffet i köket är till för er\nockså.\n\nFråga den ni besöker, inte oss,\ninnan ni tar kort.", paper * _at(-0.100, 0.055, 0), 0.0130, letter_font, PRINT_DARK)
	_hand(visitors, "Added", "Internet: nej, tyvärr", paper * _at(0.012, -0.136, 0), 0.0165, PEN_BLUE, 2.0)
	_spot(visitors, "ReadVisitors", "look", "visitors_notice", Vector3(0, 0, 0.01), 0.17, 2.0)
	_place(here, "wall_clock", "Clock", Vector3(3.20, 2.10, 3.84), -90.0)
	_place(here, "sipp_switch_wall", "SwitchHall", Vector3(0.70, 1.08, 6.6), 180.0)
	_place(here, "sipp_mains", "MainsHall", Vector3(-1.10, 0.30, 5.92), 90.0)


func _office() -> void:
	var here: Node3D = _in("Office")
	var top: float = 0.73
	var desk := Vector3(2.02, 0, 0.46)
	_thing(here, "sipp_office_desk", "Desk", desk, 0.0, Vector3(1.60, 0.73, 0.70))
	var things: Node3D = _thing(here, "sipp_office_things", "Things", desk + Vector3(0, top, 0), 0.0, Vector3(1.4, 0.1, 0.5))
	_label(things, "Day", "DAG", _marker(things, "Tray_1", things), 0.0170, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(things, "Night", "NATT", _marker(things, "Tray_2", things), 0.0170, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var chair: Node3D = _thing(here, "office_chair", "Chair", Vector3(2.62, 0, 1.23), 214.0, Vector3(0.55, 0.95, 0.55))
	_thing(chair, "sipp_cardigan", "Cardigan", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(here, "sipp_printer_table", "PrinterTable", Vector3(1.46, 0, 1.24), 90.0, Vector3(0.50, 0.60, 0.44))
	var shelf: Node3D = _thing(here, "sipp_office_shelf", "Shelf", Vector3(2.40, 1.50, 0.05), 0.0, Vector3(1.24, 0.35, 0.29), Vector3(0, 0.17, 0.14))
	var words: PackedStringArray = ["BEMANNING\n2008", "BEMANNING\n2009", "BRAND", "NYCKLAR", "MAT\nALLERGI", "Hissen"]
	for i: int in words.size():
		var back: Transform3D = _marker(shelf, "Back_%d" % (i + 1), shelf) * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
		if i == 5:
			_hand(shelf, "Word%d" % i, words[i], back, 0.0300, PEN_BLUE, 1.0)
		else:
			_label(shelf, "Word%d" % i, words[i], back, 0.0190 if i != 3 else 0.0165, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var keys: Node3D = _thing(here, "sipp_key_cabinet", "KeyCabinet", Vector3(3.20, 1.52, 0.62), -90.0, Vector3(0.30, 0.40, 0.07), Vector3(0, 0, 0.035))
	_label(keys, "Word", "NYCKLAR", _marker(keys, "Label", keys), 0.0180, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var weeks: Node3D = _thing(here, "sipp_schedule", "Schedule", Vector3(1.66, 1.52, 2.05), 180.0, Vector3(0.42, 0.30, 0.003), Vector3.ZERO)
	_label(weeks, "Word", "BEMANNING  V. 4–5", _marker(weeks, "Text", weeks), 0.0150, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_spot(weeks, "ReadSchedule", "look", "schedule", Vector3(0, 0, 0.01), 0.16, 1.8)
	_thing(here, "school_bin", "Bin", Vector3(2.98, 0, 0.42), 20.0, Vector3(0.28, 0.38, 0.28))
	_thing(here, "sipp_dead_cable", "DeadCable", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_the_eight(here)

	# The one computer in here. Both of them use it, and neither has written the password down, says the paper on the wall.
	var screen: Node3D = _monitor(here, "monitor", "OfficeMonitor", "ha_office", Vector2i(1280, 1024), Vector3(2.02, top, 0.34), 0.0)
	var tower: Node3D = _device(here, "pc_tower_b", "OfficePc", "ha_office", PackedStringArray(["eth0"]), Vector3(2.245, 0, 0.50), 0.0, Vector3(0, 0.45, 0))
	var printer: Node3D = _device(here, "sipp_printer", "Printer", "ha_print", PackedStringArray(["lan"]), Vector3(1.475, 0.60, 1.24), 90.0, Vector3(0, 0.27, 0))
	_label(printer, "Sticker", "192.168.10.20", _marker(printer, "Label", printer), 0.0120, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var mouse: Node3D = _place(here, "mouse", "Mouse", Vector3(2.335, top, 0.66), 4.0)
	# The keyboard turns up on its far edge, and there is the note.
	var lid := Node3D.new()
	lid.position = Vector3(2.03, top, 0.565)
	lid.rotation_degrees.y = -2.0
	_add(here, lid, "KeyboardLid")
	var keyboard: Node3D = _place(lid, "keyboard", "Keyboard", Vector3(0, 0, 0.092))
	var note := MeshInstance3D.new()
	var square := BoxMesh.new()
	square.size = Vector3(0.076, 0.0004, 0.076)
	note.mesh = square
	note.material_override = _plain(Color("d9c45a"), 0.85)
	note.position = Vector3(2.115, top + 0.0003, 0.690)
	note.rotation_degrees.y = 7.0
	_add(here, note, "Note")
	_hand(note, "Words", "Dator kontoret\nsippbacken\nblåsippa71", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0005, 0)), 0.0112, PEN_BLUE, 1.0)
	_spot(lid, "LiftKeyboard", "look", "keyboard_note", Vector3(0, 0.02, 0.10), 0.14, 1.5)
	_office_leads(here, screen, tower, keyboard, mouse, printer)


## The eight sockets are one device with their other ends under the desk: c1 .. c8 there, r1 .. r8 on the walls.
func _the_eight(here: Node3D) -> void:
	var panel := Node3D.new()
	panel.set_script(DeviceViewScript)
	panel.set("device_id", "ha_panel")
	var ports := PackedStringArray()
	for side: String in ["c", "r"]:
		for i: int in range(1, 9):
			ports.append(side + str(i))
	panel.set("port_names", ports)
	panel.set("flag_offset", Vector3(1.36, 0.46, 0.13))
	_add(here, panel, "Sockets")
	panel.add_to_group("device", true)
	var board: Node3D = _place(panel, "sipp_panel8", "OfficeEnd", Vector3(1.360, 0.36, 0.05), 0.0)
	_hand(panel, "Strip", "kont kont med dag  dag kök hall korr", _marker(board, "Label_Strip", panel), 0.0074, PEN_BLUE, 0.0)
	# [where, which way it looks]
	var walls: Array[Array] = [[Vector3(2.34, 0.982, 0.05), 0.0], [Vector3(2.70, 0.982, 0.05), 0.0], [Vector3(-2.640, 0.33, 6.40), 180.0], [Vector3(-7.20, 0.33, 5.66), 90.0],
			[Vector3(-4.95, 0.33, 3.10), 0.0], [Vector3(-1.62, 1.12, 0.10), 0.0], [Vector3(-1.10, 0.40, 5.76), 90.0], [Vector3(-1.10, 0.40, -13.20), 90.0]]
	for i: int in walls.size():
		_place(panel, "sipp_outlet_%d" % (i + 1), "Socket%d" % (i + 1), walls[i][0] as Vector3, walls[i][1] as float)
	# The old switch, on the floor since the first computer came. Six years of dust, and a warm place for a spider.
	var old: Node3D = _device(here, "switch8", "OldSwitch", "ha_old", _numbers(8), Vector3(1.415, 0, 0.270), 7.0, Vector3(0, 0.05, 0))
	_dust(old, Vector3(0, 0.0291, 0), Vector2(0.158, 0.097), 0.9, 1.0, 0.0, 5.0)
	_spot(old, "LookOldSwitch", "look", "ha_old", Vector3(0, 0.03, 0), 0.12, 2.0)


## A patch lead between two sockets, with its plugs.
func _patch(parent: Node, lead_name: String, a: Node3D, a_port: String, via: Array, b: Node3D, b_port: String, colour: Color) -> void:
	var ends: Array[Transform3D] = []
	for end: Array in [[a, a_port], [b, b_port]]:
		var seat: Transform3D = _marker(end[0] as Node3D, "Port_" + (end[1] as String))
		if (seat.affine_inverse() * _marker(end[0] as Node3D, "Tab_" + (end[1] as String)).origin).y < 0.0:
			seat.basis = seat.basis * Basis(Vector3.BACK, PI)
		ends.append(_put_plug(parent, "rj45_plug", "%sPlug%d" % [lead_name, ends.size() + 1], seat))
	_lead(parent, lead_name, ends[0], via, ends[1], 0.0026, colour, 0.0, 0.020)


## A lead that comes along a desk and goes down behind it: over the edge and not through it. `way` is where the wall is.
func _over(x: float, top: float, edge: float, way: float, radius: float) -> Array:
	return [Vector3(x, top + radius + 0.003, edge - way * 0.018), Vector3(x, top + radius + 0.003, edge), Vector3(x, top - 0.002, edge + way * (radius + 0.006)), Vector3(x, top - 0.036, edge + way * (radius + 0.007))]


## The same, coming up.
func _back_over(x: float, top: float, edge: float, way: float, radius: float) -> Array:
	var down: Array = _over(x, top, edge, way, radius)
	down.reverse()
	return down


## The leads of the office. Those of the network are in Today, which is what the player finds on the nineteenth.
func _office_leads(here: Node3D, screen: Node3D, tower: Node3D, keyboard: Node3D, mouse: Node3D, printer: Node3D) -> void:
	var top: float = 0.73
	var gap: float = 0.082       # between the desk and the wall
	var edge: float = 0.110
	var strip: Node3D = _place(here, "power_strip", "Strip", Vector3(1.830, 0.300, 0.05), 0.0)
	var today := Node3D.new()
	_add(here, today, "Today")
	var panel: Node3D = here.get_node("Sockets") as Node3D
	var old: Node3D = here.get_node("OldSwitch") as Node3D
	var out: Vector3 = _marker(panel, "Port_09").origin
	var pc: Vector3 = _marker(tower, "Port_01").origin
	_patch(today, "PcToSocket", panel, "09", [out + Vector3(0.004, -0.030, 0.064), Vector3(out.x + 0.012, 0.900, 0.112), Vector3(out.x + 0.014, 0.800, gap + 0.004), Vector3(out.x + 0.012, 0.600, gap + 0.006), Vector3(pc.x + 0.02, 0.320, 0.130), pc + Vector3(0.006, 0.030, -0.078)],
			tower, "01", Color("8a8f93"))
	var from: Array[int] = [1, 3, 5]
	for i: int in from.size():
		var a: Vector3 = _marker(panel, "Port_%02d" % from[i]).origin
		var b: Vector3 = _marker(old, "Port_%02d" % (i + 2)).origin
		_patch(today, "PanelToSwitch%d" % (i + 1), panel, "%02d" % from[i], [a + Vector3(0.002 * i, -0.040, 0.090 + 0.010 * i), Vector3(b.x + 0.010 * (i - 1), 0.150 - 0.012 * i, b.z + 0.130 + 0.012 * i), b + Vector3(0.004 * (i - 1), 0.014, 0.088)],
				old, "%02d" % (i + 2), [Color("8a8f93"), Color("2f5d9a"), Color("8a8f93")][i])
	var paper: Vector3 = _marker(printer, "Port_01").origin
	var last: Vector3 = _marker(old, "Port_08").origin
	_patch(today, "PrinterToSwitch", printer, "01", [paper + Vector3(-0.050, -0.030, 0.008), Vector3(1.216, 0.50, 1.385), Vector3(1.214, 0.060, 1.360), Vector3(1.228, 0.004, 1.250), Vector3(1.258, 0.003, 0.960), Vector3(1.292, 0.003, 0.810), Vector3(1.297, 0.003, 0.700), Vector3(1.322, 0.003, 0.560), Vector3(1.420, 0.003, 0.470), last + Vector3(0.010, -0.004, 0.090)],
			old, "08", Color("c9a227"))

	# The computer's own. They go down behind the desk.
	var rear := Vector3(0, 0, -1)
	var video: Transform3D = _plug_at(here, screen, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "VgaInPc")
	_lead(here, "VgaCable", video, [Vector3(1.968, top + 0.040, 0.262), Vector3(1.975, top + 0.008, 0.190)] + _over(1.980, top, edge, -1.0, 0.0035) + [Vector3(2.010, 0.620, 0.094), Vector3(2.080, 0.500, 0.094), Vector3(2.200, 0.360, 0.105), video_in.origin + rear * 0.060 + Vector3(-0.020, 0.012, 0)],
			video_in, 0.0035, LEAD_BLACK, 0.0)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "KeysInPc")
	_lead(here, "KeyboardCable", keys, [Vector3(2.075, top + 0.003, 0.515), Vector3(2.180, top + 0.003, 0.400), Vector3(2.268, top + 0.003, 0.230), Vector3(2.276, top + 0.004, 0.150)] + _over(2.278, top, edge, -1.0, 0.0022) + [Vector3(2.286, 0.520, gap + 0.006), keys_in.origin + rear * 0.050 + Vector3(-0.006, 0.050, 0)],
			keys_in, 0.0022, LEAD_BEIGE, 0.0)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MouseInPc")
	_lead(here, "MouseCable", tail, [Vector3(2.330, top + 0.003, 0.520), Vector3(2.300, top + 0.003, 0.300), Vector3(2.293, top + 0.004, 0.150)] + _over(2.294, top, edge, -1.0, 0.0018) + [Vector3(2.310, 0.520, gap), tail_in.origin + rear * 0.036 + Vector3(0.030, 0.060, 0)],
			tail_in, 0.0018, LEAD_BEIGE, 0.0)
	# The strip has its own two plugs, and its own lead to the wall.
	var pc_plug: Transform3D = _marker(strip, "Cable_1")
	var screen_plug: Transform3D = _downward(_marker(strip, "Cable_2"))
	var office_mains: Node3D = _place(here, "sipp_mains", "MainsOffice", Vector3(1.555, 0.140, 0.05), 0.0)
	var strip_plug: Transform3D = _downward(_put_plug(here, "power_plug_brown", "StripMains", _marker(office_mains, "Socket_2")))
	var strip_in: Transform3D = _marker(strip, "Cable_In")
	strip_in.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_lead(here, "StripLead", strip_in, [Vector3(1.622, 0.386, 0.070), Vector3(1.596, 0.372, 0.069), Vector3(1.574, 0.300, 0.068), Vector3(1.556, 0.200, 0.086), Vector3(1.553, 0.110, 0.092), Vector3(1.566, 0.064, 0.084)], strip_plug, 0.0034, Color("4a3426"), 0.0, 0.012)
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "PowerInPc")
	_lead(here, "PcPower", pc_plug, [Vector3(1.694, 0.215, 0.186), Vector3(1.745, 0.105, 0.196), Vector3(1.880, 0.062, 0.182), Vector3(2.040, 0.105, 0.150), Vector3(2.150, 0.250, 0.150), pc_in.origin + rear * 0.050 + Vector3(-0.012, -0.050, 0)], pc_in, 0.0034, LEAD_BLACK, 0.0)
	var screen_in: Transform3D = _plug_at(here, screen, "Cable_Power", "PowerInScreen")
	_lead(here, "ScreenPower", screen_plug, [screen_plug.origin + Vector3(0.012, -0.050, 0.004), Vector3(1.812, 0.190, 0.130), Vector3(1.900, 0.420, 0.130), Vector3(1.965, 0.560, 0.070), Vector3(2.045, 0.655, 0.067)]
			+ _back_over(2.064, top, edge, -1.0, 0.0032) + [Vector3(2.072, top + 0.007, 0.200), Vector3(2.074, top + 0.040, 0.262)], screen_in, 0.0032, LEAD_BLACK, 0.0)
	var box_plug: Transform3D = _put_plug(here, "power_adapter_b", "SwitchAdapter", _marker(strip, "Socket_4"))
	var switch_in: Vector3 = _marker(old, "Cable_Power").origin
	_lead(here, "SwitchPower", box_plug, [box_plug.origin + Vector3(-0.010, -0.050, 0.004), Vector3(1.780, 0.060, 0.120), Vector3(1.700, 0.003, 0.110), Vector3(1.560, 0.003, 0.090), switch_in + Vector3(0.010, -0.004, -0.050)], Transform3D(Basis(Vector3.UP, PI), switch_in), 0.0019, LEAD_GREY, 0.0, 0.0)
	# The printer's goes to a socket of its own, in the thin wall behind it, and so does the strip's in the concrete.
	var wall_socket: Node3D = _place(here, "sipp_mains", "PrinterOutlet", Vector3(1.20, 0.33, 1.02), 90.0)
	var printer_plug: Transform3D = _put_plug(here, "power_plug", "PrinterMains", _marker(wall_socket, "Socket_2"))
	var printer_in: Transform3D = _put_plug(here, "iec_plug", "PowerInPrinter", _marker(printer, "Cable_Power"))
	_lead(here, "PrinterPower", printer_in, [printer_in.origin + Vector3(-0.010, -0.030, -0.004), Vector3(1.222, 0.560, 1.110), Vector3(1.226, 0.420, 1.080), Vector3(1.236, 0.220, 1.010)], printer_plug, 0.0032, LEAD_BLACK, 0.0, 0.0)


func _lift_room() -> void:
	var here: Node3D = _in("LiftRoom")
	var cabinet: Node3D = _device(here, "sipp_lift_cabinet", "LiftCabinet", "ha_lift", PackedStringArray(["lan"]), Vector3(3.20, 0.95, -0.86), -90.0, Vector3(-0.05, 0.36, 0.30))
	_label(cabinet, "Sticker", "192.168.10.77", _marker(cabinet, "Label", cabinet), 0.0105, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_thing(here, "sipp_lift_pump", "LiftPump", Vector3(2.82, 0, -1.72), -90.0, Vector3(0.80, 0.86, 0.56))
	var stored: Node3D = _thing(here, "sipp_christmas", "Christmas", Vector3(2.10, 0, -0.25), 180.0, Vector3(1.55, 1.95, 0.46), Vector3(0, 0.97, 0.23))
	for entry: Array in [["Label_Tree", "GRANFOT"], ["Label_Gnomes", "tomtar"], ["Label_Lights", "ljusslingor\n(1 trasig)"], ["Label_Cloths", "löpare jul"]]:
		_hand(stored, "Word" + (entry[0] as String), entry[1] as String, _marker(stored, entry[0] as String, stored), 0.0520 if entry[0] != "Label_Lights" else 0.040, MARKER_BLACK, 2.0)
	_thing(here, "sipp_net_shelf", "NetShelf", Vector3(2.02, 1.22, -2.30), 0.0, Vector3(0.90, 0.02, 0.30), Vector3(0, 0, 0.15))

	# The alarm, and the telephone it calls out on.
	var alarm: Node3D = _device(here, "sipp_alarm_box", "AlarmBox", "ha_alarm", PackedStringArray(["lan"]), Vector3(3.20, 1.60, -1.52), -90.0, Vector3(0, 0.17, 0.08))
	_label(alarm, "Sticker", "192.168.10.50\nport 5200", _marker(alarm, "Label", alarm), 0.0150, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var line: Node3D = _place(here, "sipp_phone_terminal", "PhoneTerminal", Vector3(3.20, 1.64, -2.06), -90.0)
	_hand(line, "Whose", "Larmet! Dra ej ur", _marker(line, "Label", line), 0.0104, PEN_RED, 1.0)
	var out: Transform3D = _marker(alarm, "Cable_Line")
	var jack: Transform3D = _marker(line, "Cable_Line")
	_lead(here, "AlarmLine", out, [out.origin + Vector3(-0.004, -0.060, -0.004), Vector3(3.176, 1.355, -1.640), Vector3(3.172, 1.350, -1.780), Vector3(3.150, 1.420, -1.880), jack.origin + Vector3(-0.045, -0.030, 0)], jack, 0.0021, Color("b9b2a0"), 0.0, 0.012)
	var mains: Node3D = _place(here, "sipp_mains", "MainsEast", Vector3(3.20, 1.12, -1.44), -90.0)
	var power: Transform3D = _marker(alarm, "Cable_Power")
	var plug: Transform3D = _put_plug(here, "power_adapter_b", "AlarmAdapter", _marker(mains, "Socket_2"))
	_lead(here, "AlarmPower", power, [power.origin + Vector3(-0.004, -0.070, 0.006), Vector3(3.160, 1.280, -1.330), Vector3(3.150, 1.080, -1.325), Vector3(3.158, 1.010, -1.360)], plug, 0.0019, LEAD_BLACK, 0.0, 0.012)

	# Where the fibre comes in, since the week before Christmas. It has its power, and nobody has put anything in it.
	var fibre: Node3D = _device(here, "fibre_box", "Fibre", "ha_fibre", PackedStringArray(["lan"]), Vector3(1.72, 1.66, -2.30), 0.0, Vector3(-0.09, 0.07, 0.13))
	var stuck: MeshInstance3D = _box(fibre, "Tape", Vector3(0.084, 0.018, 0.0004), Vector3(-0.012, 0.0265, 0.0362), _plain(Color("d8d2bd"), 0.8))
	stuck.rotation_degrees.z = 1.2
	_label(fibre, "Number", "203.0.113.131", stuck.transform * _at(0, 0, 0.0005), 0.0112, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var north: Node3D = _place(here, "sipp_mains", "MainsNorth", Vector3(1.44, 1.42, -2.30), 0.0)
	var feed: Transform3D = _marker(fibre, "Cable_Power")
	var box_plug: Transform3D = _put_plug(here, "power_adapter_a", "FibreAdapter", _marker(north, "Socket_1"))
	_lead(here, "FibrePower", box_plug, [box_plug.origin + Vector3(0.004, -0.050, 0.004), Vector3(1.480, 1.300, -2.276), Vector3(1.600, 1.330, -2.276), Vector3(1.662, 1.430, -2.282), feed.origin + Vector3(0.0, -0.040, 0.0)], _downward(feed), 0.0021, LEAD_BLACK, 0.0, 0.012)
	_place(here, "sipp_switch_wall", "SwitchLift", Vector3(1.23, 1.08, -0.78), 90.0)

	# What is put here on the twenty-eighth. Hidden until then.
	var later := Node3D.new()
	_add(here, later, "Later")
	_device(later, "router_r8", "Router", "ha_box", PackedStringArray(ROUTER_PORTS), Vector3(1.78, 1.242, -2.150), 3.0, Vector3(0, 0.07, 0))
	_device(later, "switch8v", "Switch", "ha_switch", _numbers(8), Vector3(2.110, 1.242, -2.160), -2.0, Vector3(-0.06, 0.06, 0))
	later.visible = false


func _stair_hall() -> void:
	var here: Node3D = _in("StairHall")
	var lift: Node3D = _thing(here, "sipp_lift_door", "LiftDoor", Vector3(4.15, 0, 0.05), 0.0, Vector3(0.90, 2.06, 0.06), Vector3(0, 1.03, -0.06))
	_label(lift, "Words", "Plan 2: tvätt, personalrum\nHögst 6 personer, 450 kg", _marker(lift, "Label", lift) * _at(0, 0.016, 0), 0.0118, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_hand(lift, "Added", "Skakar till. Det gör ingenting.", _marker(lift, "Label", lift) * _at(0, -0.026, 0), 0.0122, PEN_BLUE, 1.0)
	_spot(lift, "CallLift", "look", "lift_button", _marker(lift, "Button", lift).origin, 0.08, 1.8)
	_thing(here, "sipp_stairs", "Stairs", Vector3(5.475, 0, 1.0), 0.0, Vector3(1.05, 1.5, 3.3), Vector3(0, 0.75, -1.7))
	var gate: Node3D = _thing(here, "sipp_gate", "Gate", Vector3(4.99, 0, 1.12), 0.0, Vector3(1.0, 0.95, 0.03), Vector3(0.5, 0.55, 0))
	_label(gate, "Words", "Stäng grinden efter dig.\nÄven om du bara ska upp en sväng.", _marker(gate, "Text", gate), 0.0128, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_thing(here, "sipp_plant_tall", "Plant", Vector3(5.58, 0, 3.20), 30.0, Vector3(0.5, 1.4, 0.5))
	var out: Node3D = _thing(here, "sipp_evacuation", "WayOut", Vector3(6.0, 1.50, 2.20), -90.0, Vector3(0.44, 0.32, 0.01))
	_label(out, "Head", "UTRYMNINGSPLAN", _marker(out, "Head", out), 0.0170, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(out, "Here", "Du är här", _marker(out, "Here", out), 0.0095, print_bold, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	_label(out, "Rules", "Gå ut. Hissen får inte användas. Vi samlas vid flaggstången.", _marker(out, "Out", out), 0.0095, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_thing(here, "sipp_polisher", "Polisher", Vector3(3.62, 0, 0.44), 158.0, Vector3(0.42, 1.15, 0.50))
	_place(here, "sipp_mains", "MainsStairs", Vector3(3.30, 0.30, 0.86), 90.0)
	_place(here, "panel_radiator_b", "Radiator", Vector3(4.50, 0, 3.62), 180.0)


func _kitchen() -> void:
	var here: Node3D = _in("Kitchen")
	_thing(here, "sipp_kitchen_line", "Line", Vector3(-3.35, 0, 0.10), 0.0, Vector3(3.70, 0.90, 0.62), Vector3(0, 0.45, 0.31))
	var upper: Node3D = _thing(here, "sipp_kitchen_upper", "Upper", Vector3(-3.35, 1.42, 0.10), 0.0, Vector3(3.70, 0.72, 0.35), Vector3(0, 0.36, 0.17))
	var list: Transform3D = _marker(upper, "Text", upper)
	_label(upper, "Head", "VIKTIGT", list * _at(0, 0.122, 0), 0.0270, print_bold, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(upper, "List", "Ingen mjölk:\n   Nils, Tyra\nInga nötter:\n   Evert\nMalet:\n   Gunborg\nSaltar själv:\n   Karl-Erik. Låt honom.", list * _at(-0.086, 0.092, 0), 0.0165, letter_font, PRINT_DARK)
	var fridge: Node3D = _thing(here, "sipp_fridge", "Fridge", Vector3(-4.86, 0, 2.66), 180.0, Vector3(0.62, 1.85, 0.62))
	_hand(fridge, "List", "HANDLA\nkaffe  (mycket)\npärlsocker\nmjölk 12 l\nfiskbullar\nlampor E14\nfågelfrö", _marker(fridge, "Text", fridge) * _at(0, -0.010, 0), 0.0270, PEN_BLUE, 1.0)
	_thing(here, "sipp_kitchen_table", "Table", Vector3(-3.05, 0, 1.92), 2.0, Vector3(1.40, 0.74, 0.80))
	_place(here, "sipp_kitchen_things", "Sill", Vector3(-5.31, 1.045, 1.60), 90.0)
	_place(here, "sipp_curtains_kitchen", "Curtains", Vector3(-5.20, 1.02, 1.60), 90.0)
	var lamp: Node3D = _place(here, "sipp_lamp_kitchen", "Lamp", Vector3(-3.05, HIGH, 1.86))
	for part: Node in lamp.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.set_editable_instance(lamp, true)
	var cloth: Node3D = _thing(here, "sipp_bonad", "Bonad", Vector3(-1.72, 1.72, 3.0), 180.0, Vector3(0.70, 0.40, 0.02))
	_firm(_label(cloth, "Words", "EGEN HÄRD\nÄR GULD VÄRD", _marker(cloth, "Text", cloth), 0.0420, letter_font, Color("8f3329"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false), 5)
	_place(here, "wall_clock", "Clock", Vector3(-1.20, 2.12, 2.42), -90.0)
	_place(here, "sipp_mains", "MainsKitchen", Vector3(-1.86, 1.12, 0.106), 0.0)
	_place(here, "sipp_switch_wall", "SwitchKitchen", Vector3(-1.20, 1.08, 0.80), -90.0)


func _day_room() -> void:
	var here: Node3D = _in("DayRoom")
	# His corner: the chair, the lamp behind it, and what he had in his hands before breakfast.
	_thing(here, "sipp_armchair", "ArmchairHis", Vector3(-5.95, 0, 6.05), 51.0, Vector3(0.78, 1.08, 0.80))
	_thing(here, "sipp_side_table", "SideTable", Vector3(-5.55, 0, 5.47), 20.0, Vector3(0.46, 0.52, 0.46))
	var lamp: Node3D = _thing(here, "sipp_reading_lamp", "ReadingLamp", Vector3(-6.24, 0, 5.40), 40.0, Vector3(0.40, 1.50, 0.40))
	scene_root.set_editable_instance(lamp, true)
	var shade: Node = lamp.find_child("Shade", true, false)
	if shade is GeometryInstance3D:
		(shade as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thing(here, "sipp_sofa", "Sofa", Vector3(-4.42, 0, 5.62), -3.0, Vector3(1.86, 0.82, 0.78))
	var tv: Node3D = _thing(here, "sipp_tv", "Tv", Vector3(-3.98, 0, 7.64), 205.0, Vector3(0.80, 1.15, 0.46))
	scene_root.set_editable_instance(tv, true)
	var screen: MeshInstance3D = tv.find_child("Screen", true, false) as MeshInstance3D
	var picture := ShaderMaterial.new()
	picture.shader = load(MATERIALS + "shaders/sippbacken_tv.gdshader") as Shader
	screen.material_override = picture
	_thing(here, "sipp_cage", "Cage", Vector3(-6.80, 0, 7.68), 52.0, Vector3(0.46, 1.52, 0.32))
	_place(here.get_node("Cage"), "sipp_budgie", "Bird", _marker(here.get_node("Cage") as Node3D, "Perch_A", here.get_node("Cage")).origin, -30.0)
	_thing(here, "sipp_dining", "Dining", Vector3(-3.30, 0, 3.96), 0.0, Vector3(1.20, 0.74, 0.80))
	_thing(here, "sipp_radio", "Radio", Vector3(-1.84, 0, 3.10), 0.0, Vector3(0.98, 0.86, 0.39), Vector3(0, 0.43, 0.195))
	_thing(here, "sipp_bookshelf", "Bookshelf", Vector3(-6.62, 0, 3.10), 0.0, Vector3(0.80, 1.42, 0.29), Vector3(0, 0.71, 0.145))
	for entry: Array in [["CurtainsA", "sipp_curtains_day_a", Vector3(-7.20, 0.72, 4.55), 90.0], ["CurtainsB", "sipp_curtains_day_b", Vector3(-7.20, 0.72, 6.75), 90.0], ["CurtainsC", "sipp_curtains_day_c", Vector3(-5.35, 0.72, 8.10), 180.0],
			["RadiatorA", "panel_radiator_a", Vector3(-7.20, 0, 4.55), 90.0], ["RadiatorB", "panel_radiator_a", Vector3(-7.20, 0, 6.75), 90.0], ["RadiatorC", "panel_radiator_b", Vector3(-5.35, 0, 8.10), 180.0],
			["Flowers", "sipp_window_flowers", Vector3(-7.31, 0.745, 4.55), 90.0], ["MainsWest", "sipp_mains", Vector3(-7.20, 0.33, 5.52), 90.0], ["MainsSouth", "sipp_mains", Vector3(-3.42, 0.33, 8.10), 180.0],
			["MainsNorth", "sipp_mains", Vector3(-5.28, 0.33, 3.10), 0.0], ["MainsRadio", "sipp_mains", Vector3(-1.20, 0.33, 3.42), -90.0], ["SwitchDay", "sipp_switch_wall", Vector3(-1.20, 1.08, 5.62), -90.0]]:
		_place(here, entry[1] as String, entry[0] as String, entry[2] as Vector3, entry[3] as float)
	_thing(here, "sipp_elk", "Elk", Vector3(-5.40, 1.72, 3.10), 0.0, Vector3(0.96, 0.66, 0.03), Vector3.INF, Vector3(0, 0, -1.1))
	# What day it is. The room script turns the cards: see set_day().
	var today: Node3D = _thing(here, "sipp_calendar", "Calendar", Vector3(-4.42, 1.56, 3.10), 0.0, Vector3(0.36, 0.47, 0.02))
	_label(today, "Head", "I DAG ÄR DET", _marker(today, "Head", today), 0.0230, print_bold, Color("d9cfb4"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	for card: Array in [["Day", "MÅNDAG", 0.0460], ["Number", "19", 0.1150], ["Month", "JANUARI", 0.0400], ["Name", "Henrik har namnsdag", 0.0210]]:
		_label(today, card[0] as String, card[1] as String, _marker(today, card[0] as String, today), float(card[2]), print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_day_computer(here)
	_medicine_computer(here)
	# Where the visitors' box stands on the twenty-eighth. Hidden until then.
	var later := Node3D.new()
	_add(here, later, "Later")
	_device(later, "router_w4", "Air", "ha_air", PackedStringArray(ROUTER_PORTS), _marker(here.get_node("Radio") as Node3D, "Top").origin + Vector3(0.02, 0, 0.01), 176.0, Vector3(0, 0.09, 0))
	later.visible = false


## Everybody's computer, with the cards. A tower and a tube that the office had before.
func _day_computer(here: Node3D) -> void:
	var desk: Node3D = _thing(here, "sipp_day_desk", "DayDesk", Vector3(-5.50, 0, 3.10), 0.0, Vector3(1.0, 0.72, 0.60), Vector3(0, 0.36, 0.36))
	_label(desk, "HowHead", "KORTEN", _marker(desk, "Text", desk) * _at(-0.02, 0.052, 0), 0.0190, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_hand(desk, "How", "Tryck på knappen på lådan.\nVänta. Vänta lite till.\nKlicka på korten:\ntvå snabba.", _marker(desk, "Text", desk) * _at(0, -0.012, 0), 0.0145, PEN_BLUE, 0.0)
	_thing(here, "sipp_day_chair", "DayChair", Vector3(-5.40, 0, 4.06), 188.0, Vector3(0.56, 0.88, 0.52))
	var top: float = 0.72
	var screen: Node3D = _monitor(here, "crt_monitor", "DayMonitor", "ha_day", Vector2i(1024, 768), Vector3(-5.44, top, 3.42), 0.0)
	var tower: Node3D = _device(here, "pc_tower", "DayPc", "ha_day", PackedStringArray(["eth0"]), Vector3(-5.835, 0, 3.44), 0.0, Vector3(0, 0.45, 0))
	var keyboard: Node3D = _place(here, "keyboard", "DayKeyboard", Vector3(-5.46, top, 3.677), 1.5)
	var mouse: Node3D = _place(here, "school_mouse_over", "DayMouse", Vector3(-5.15, top, 3.60), -8.0) if ResourceLoader.exists(MODELS + "school_mouse_over.glb") else _place(here, "mouse", "DayMouse", Vector3(-5.15, top, 3.60), -8.0)
	var gap: float = 3.130
	var edge: float = 3.160
	var video: Transform3D = _plug_at(here, screen, "Cable_Vga", "DayVga")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "DayVgaIn")
	_lead(here, "DayVgaCable", video, [Vector3(-5.486, top + 0.110, gap + 0.004), Vector3(-5.500, top - 0.040, gap - 0.008), Vector3(-5.590, 0.520, gap - 0.008), Vector3(-5.700, 0.360, gap + 0.002)], video_in, 0.0035, LEAD_BLACK, 0.0)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "DayKeysIn")
	_lead(here, "DayKeys", keys, [Vector3(-5.500, top + 0.006, 3.577), Vector3(-5.580, top + 0.003, 3.566), Vector3(-5.690, top + 0.003, 3.460), Vector3(-5.715, top + 0.003, 3.260)] + _over(-5.724, top, edge, -1.0, 0.0022) + [Vector3(-5.740, 0.520, gap + 0.008)], keys_in, 0.0022, LEAD_BEIGE, 0.0, 0.006)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "DayMouseIn")
	_lead(here, "DayMouseCable", tail, [Vector3(-5.180, top + 0.003, 3.440), Vector3(-5.215, top + 0.003, 3.240), Vector3(-5.330, top + 0.003, 3.188), Vector3(-5.560, top + 0.003, 3.190)] + _over(-5.662, top, edge, -1.0, 0.0018) + [Vector3(-5.690, 0.630, 3.114), Vector3(-5.765, 0.570, 3.114), Vector3(-5.798, 0.480, 3.122)], tail_in, 0.0018, LEAD_BEIGE, 0.0)
	var mains: Node3D = here.get_node("MainsNorth") as Node3D
	var screen_in: Transform3D = _plug_at(here, screen, "Cable_Power", "DayScreenPower")
	var screen_plug: Transform3D = _put_plug(here, "power_plug", "DayScreenMains", _marker(mains, "Socket_2"))
	_lead(here, "DayScreenLead", screen_in, [Vector3(-5.392, top + 0.110, gap + 0.004), Vector3(-5.370, top - 0.040, gap - 0.006), Vector3(-5.190, 0.520, gap - 0.004), Vector3(-5.178, 0.300, gap + 0.004), Vector3(-5.200, 0.220, gap + 0.006), Vector3(-5.236, 0.222, gap + 0.006)], screen_plug, 0.0032, LEAD_BLACK, 0.0, 0.012)
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "DayPcPower")
	var pc_plug: Transform3D = _put_plug(here, "power_plug", "DayPcMains", _marker(mains, "Socket_1"))
	_lead(here, "DayPcLead", pc_in, [Vector3(-5.880, 0.280, gap + 0.004), Vector3(-5.780, 0.110, gap + 0.002), Vector3(-5.480, 0.090, gap + 0.002), Vector3(-5.340, 0.150, gap + 0.004)], pc_plug, 0.0034, LEAD_BLACK, 0.0, 0.012)
	var out: Vector3 = _marker(_in("Office").get_node("Sockets/Socket5") as Node3D, "Port_13" if _has(_in("Office").get_node("Sockets/Socket5") as Node3D, "Port_13") else "Port_01").origin
	var pc: Vector3 = _marker(tower, "Port_01").origin
	_patch(here, "DayPcToSocket", _in("Office").get_node("Sockets") as Node3D, "13", [out + Vector3(0.0, -0.030, 0.060), Vector3(out.x - 0.020, 0.120, 3.170), Vector3(out.x - 0.110, 0.004, 3.170), Vector3(-5.420, 0.004, 3.172), Vector3(-5.690, 0.020, 3.176), pc + Vector3(0.020, -0.090, -0.050), pc + Vector3(0.002, -0.020, -0.070)], tower, "01", Color("8a8f93"))


## The computer with the medicine list. One stands at it. It has been moved twice, and its lead was cut to length the first time.
func _medicine_computer(here: Node3D) -> void:
	var desk: Node3D = _thing(here, "sipp_medicine_desk", "MedicineDesk", Vector3(-2.15, 0, 6.40), 180.0, Vector3(0.70, 1.0, 0.52), Vector3(0, 0.5, 0.31))
	var top: float = 1.0
	var screen: Node3D = _monitor(here, "monitor", "MedicineMonitor", "ha_medicine", Vector2i(1280, 1024), Vector3(-2.11, top, 6.14), 176.0)
	var tower: Node3D = _device(here, "pc_tower_b", "MedicinePc", "ha_medicine", PackedStringArray(["eth0"]), Vector3(-1.97, 0.130, 6.065), 180.0, Vector3(0, 0.45, 0))
	var tape: MeshInstance3D = _box(tower, "Tape", Vector3(0.112, 0.019, 0.0004), Vector3(0.0, 0.392, 0.2262), _plain(Color("d8d2bd"), 0.8))
	tape.rotation_degrees.z = -1.4
	_label(tower, "Number", "192.168.10.30  :8080", tape.transform * _at(0, 0, 0.0005), 0.0105, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var keyboard: Node3D = _place(here, "keyboard", "MedicineKeyboard", Vector3(-2.10, top, 5.93), 181.0)
	var mouse: Node3D = _place(here, "mouse", "MedicineMouse", Vector3(-2.40, top, 5.97), 176.0)
	var gap: float = 6.374
	var edge: float = 6.350
	var video: Transform3D = _plug_at(here, screen, "Cable_Vga", "MedVga")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "MedVgaIn")
	_lead(here, "MedVgaCable", video, [Vector3(-2.056, top + 0.030, 6.235), Vector3(-2.072, top + 0.006, 6.290)] + _over(-2.086, top, edge, 1.0, 0.0035) + [Vector3(-2.096, 0.600, gap), Vector3(-2.090, 0.440, gap - 0.004)], video_in, 0.0035, LEAD_BLACK, 0.0, 0.012)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "MedKeysIn")
	_lead(here, "MedKeys", keys, [Vector3(-2.020, top + 0.003, 6.080), Vector3(-1.985, top + 0.003, 6.200)] + _over(-1.992, top, edge, 1.0, 0.0022) + [Vector3(-2.030, 0.600, gap)], keys_in, 0.0022, LEAD_BEIGE, 0.0, 0.012)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MedMouseIn")
	_lead(here, "MedMouseCable", tail, [Vector3(-2.390, top + 0.003, 6.120), Vector3(-2.330, top + 0.003, 6.270)] + _over(-2.318, top, edge, 1.0, 0.0018) + [Vector3(-2.290, 0.900, 6.390), Vector3(-2.120, 0.838, 6.393), Vector3(-1.990, 0.800, 6.392), Vector3(-1.950, 0.740, 6.386), Vector3(-1.958, 0.600, gap)], tail_in, 0.0018, LEAD_GREY, 0.0, 0.012)
	var mains: Node3D = _place(here, "sipp_mains", "MainsMedicine", Vector3(-2.330, 0.330, 6.40), 180.0)
	var screen_in: Transform3D = _plug_at(here, screen, "Cable_Power", "MedScreenPower")
	var screen_plug: Transform3D = _put_plug(here, "power_plug", "MedScreenMains", _marker(mains, "Socket_2"))
	_lead(here, "MedScreenLead", screen_in, [Vector3(-2.166, top + 0.030, 6.235), Vector3(-2.186, top + 0.006, 6.290)] + _over(-2.198, top, edge, 1.0, 0.0032) + [Vector3(-2.240, 0.600, gap), Vector3(-2.440, 0.480, gap), Vector3(-2.455, 0.260, gap - 0.008), Vector3(-2.400, 0.200, gap - 0.010)], screen_plug, 0.0032, LEAD_BLACK, 0.0, 0.012)
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "MedPcPower")
	var pc_plug: Transform3D = _put_plug(here, "power_plug", "MedPcMains", _marker(mains, "Socket_1"))
	_lead(here, "MedPcLead", pc_in, [Vector3(-1.900, 0.420, gap - 0.004), Vector3(-1.920, 0.230, gap), Vector3(-2.120, 0.180, gap), Vector3(-2.270, 0.190, gap - 0.006)], pc_plug, 0.0034, LEAD_BLACK, 0.0, 0.012)
	var out: Vector3 = _marker(_in("Office").get_node("Sockets") as Node3D, "Port_11").origin
	var pc: Vector3 = _marker(tower, "Port_01").origin
	_patch(here, "MedPcToSocket", _in("Office").get_node("Sockets") as Node3D, "11", [out + Vector3(0.0, -0.030, -0.060), Vector3(out.x + 0.030, 0.140, 6.345), Vector3(out.x + 0.130, 0.090, 6.345), Vector3(-2.140, 0.092, 6.345), Vector3(-2.060, 0.200, 6.350), pc + Vector3(-0.004, -0.030, 0.070)], tower, "01", Color("2f5d9a"))


func _medicine() -> void:
	var here: Node3D = _in("Medicine")
	var cabinets: Node3D = _thing(here, "sipp_medicine_room", "Cabinets", Vector3(-1.20, 0, 7.30), -90.0, Vector3(1.60, 2.10, 0.42), Vector3(0, 1.05, 0.21))
	_label(cabinets, "Rule", "Nycklarna\nlämnas från hand\ntill hand.\nAldrig i lådan.", _marker(cabinets, "Text", cabinets), 0.0155, print_bold, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var names: PackedStringArray = ["Ingrid", "Nils", "Märta", "Evert", "Gunborg", "Elsa", "Karl-Erik", "Signe", "Tyra"]
	for i: int in names.size():
		_hand(cabinets, "Box%d" % (i + 1), names[i], _marker(cabinets, "Name_%d" % (i + 1), cabinets), 0.0190, PEN_BLUE, 0.5 * float(i % 3))


func _room_e1() -> void:
	var here: Node3D = _in("RoomE1")
	_thing(here, "sipp_bed", "Bed", Vector3(4.08, 0, -4.74), 90.0, Vector3(0.92, 0.95, 2.06))
	_thing(here, "sipp_room_things", "Things", Vector3(0, 0, 0), 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(here, "sipp_dresser", "Dresser", Vector3(2.86, 0, -2.40), 180.0, Vector3(1.0, 0.86, 0.48), Vector3(0, 0.43, 0.24))
	_place(here, "sipp_curtains_room", "Curtains", Vector3(5.20, 0.72, -3.85), -90.0)
	_place(here, "panel_radiator_b", "Radiator", Vector3(5.20, 0, -3.85), -90.0)
	_place(here, "sipp_mains", "Mains", Vector3(4.02, 0.33, -2.40), 180.0)


# ---------------------------------------------------------------------------
# Light

func _area(light_name: String, at: Vector3, yaw: float, size: Vector2, energy: float, reach: float, shadow: bool = false) -> AreaLight3D:
	var light := AreaLight3D.new()
	light.area_size = size
	light.area_range = reach
	light.area_attenuation = 1.0
	light.area_normalize_energy = true
	light.light_color = SKY
	light.light_energy = energy
	light.light_specular = 0.15
	light.shadow_enabled = shadow
	light.shadow_blur = 1.6
	light.position = at
	light.rotation_degrees = Vector3(-6.0, yaw, 0)   # it shines along its own -z
	_add(_in("Lights"), light, light_name)
	return light


func _lights() -> void:
	var lights: Node3D = _in("Lights")
	# Four domes in the corridor. The two by the window are off when the sun is there.
	for entry: Array in [["LampA", "sipp_dome", Vector3(0.05, LOW, -2.15)], ["LampB", "sipp_dome", Vector3(-0.04, LOW, -5.90)], ["LampC", "sipp_dome_off", Vector3(0.02, LOW, -9.70)],
			["LampD", "sipp_dome_off", Vector3(0.06, LOW, -12.72)], ["LampHallA", "sipp_dome", Vector3(0.62, HIGH, 4.62)], ["LampHallB", "sipp_dome", Vector3(4.30, HIGH, 2.05)],
			["LampOffice", "sipp_dome", Vector3(2.20, HIGH, 1.20)], ["LampRoomE1", "sipp_dome_off", Vector3(3.10, HIGH, -3.80)]]:
		_thing(lights, entry[1] as String, entry[0] as String, entry[2] as Vector3, 0.0, Vector3(0.32, 0.12, 0.32), Vector3(0, -0.06, 0))
	# By day nobody has these on. And what the box in the lift room listens to.
	_thing(_in("DayRoom"), "sipp_dome_off", "LampDayA", Vector3(-5.52, HIGH, 5.62), 0.0, Vector3(0.32, 0.12, 0.32), Vector3(0, -0.06, 0))
	_thing(_in("DayRoom"), "sipp_dome_off", "LampDayB", Vector3(-2.72, HIGH, 5.02), 0.0, Vector3(0.32, 0.12, 0.32), Vector3(0, -0.06, 0))
	_thing(_in("Medicine"), "sipp_dome", "LampMedicine", Vector3(-2.05, HIGH, 7.30), 0.0, Vector3(0.32, 0.12, 0.32), Vector3(0, -0.06, 0))
	for entry: Array in [["Corridor", Vector3(0.34, LOW, -4.10)], ["Corridor", Vector3(-0.28, LOW, -11.35)], ["Hall", Vector3(2.02, HIGH, 3.48)], ["DayRoom", Vector3(-4.08, HIGH, 6.74)], ["Kitchen", Vector3(-1.92, HIGH, 2.44)],
			["Office", Vector3(1.62, HIGH, 1.72)], ["LiftRoom", Vector3(2.62, HIGH, -1.86)], ["RoomE1", Vector3(3.86, HIGH, -3.02)]]:
		_place(_in(entry[0] as String), "sipp_smoke", "Smoke%d" % _in(entry[0] as String).get_child_count(), entry[1] as Vector3, 0.0)
	# No size: the soft edge that comes from one costs a third of all the light, in rooms where six lamps reach each other.
	_omni("CorridorLightA", Vector3(0.05, 2.12, -2.15), WARM, 0.62, 5.2, true, 0.0)
	_omni("CorridorLightB", Vector3(-0.04, 2.12, -5.90), WARM, 0.62, 5.2, true, 0.0)
	_omni("HallLight", Vector3(0.62, 2.20, 4.62), WARM, 1.0, 5.0, true, 0.0)
	_omni("StairLight", Vector3(4.30, 2.20, 2.05), WARM, 0.70, 4.2, true, 0.0)
	_omni("OfficeLight", Vector3(2.20, 2.20, 1.20), WARM, 0.60, 3.2, true, 0.0)
	_omni("DeskLight", Vector3(1.62, 1.12, 0.42), Color("ffc98a"), 0.35, 1.3, false, 0.0)
	_omni("KitchenLight", Vector3(-3.05, 1.84, 1.86), Color("ffd9a8"), 1.10, 4.1, true, 0.0)
	_omni("HoodLight", Vector3(-3.95, 1.36, 0.42), Color("ffcf94"), 0.35, 1.7, false, 0.05)
	_omni("ReadingLight", Vector3(-6.24, 1.40, 5.40), Color("ffc588"), 0.40, 2.8, false, 0.0)
	_omni("TvLight", Vector3(-4.13, 0.86, 7.32), Color("a9c4e6"), 0.58, 2.6, false, 0.0)
	_omni("MedicineLight", Vector3(-2.05, 2.25, 7.30), Color("e4edf4"), 0.58, 2.1, true, 0.0)
	# By day the panes would show each lamp as a white disc.
	for low: String in ["KitchenLight", "ReadingLight", "TvLight", "MedicineLight", "HallLight", "OfficeLight", "StairLight", "DeskLight"]:
		(lights.get_node(low) as OmniLight3D).light_specular = 0.0
	var tube: OmniLight3D = _omni("LiftRoomLight", Vector3(2.10, 2.30, -1.28), TUBE, 0.95, 3.6, true, 0.0)
	tube.visible = false
	# All the daylight there is.
	_area("DayEnd", Vector3(0, 1.43, END + 0.12), 180.0, Vector2(1.3, 1.36), 5.0, 9.0)
	_area("DayKitchen", Vector3(-5.05, 1.57, 1.60), -90.0, Vector2(1.2, 1.0), 3.7, 4.3)
	_area("DayRoomA", Vector3(-7.05, 1.42, 5.65), -90.0, Vector2(3.7, 1.3), 9.0, 5.7)     # both windows to the west; its shadow cost 1.7 ms and hardly showed
	_area("DayRoomC", Vector3(-5.35, 1.42, 7.95), 0.0, Vector2(1.9, 1.3), 4.1, 3.7)
	_area("DayRoomE1", Vector3(5.05, 1.38, -3.85), 90.0, Vector2(1.3, 1.2), 5.0, 6.0, true)
	_area("DayHall", Vector3(0.66, 1.46, 6.45), 0.0, Vector2(2.3, 1.2), 5.0, 4.0)      # the window and the pane of the door
	_area("DayStairs", Vector3(5.85, 3.15, -1.17), 90.0, Vector2(0.85, 1.1), 4.2, 5.0)

	for entry: Array in [
		["CorridorReflections", Vector3(-1.10, 0, END), Vector3(1.10, LOW, 0.0), Vector3(0, 0.25, 3.0)],
		["HallReflections", Vector3(-1.10, 0, 0.0), Vector3(3.20, HIGH, 6.60), Vector3(-0.4, 0.2, 0.6)],
		["OfficeReflections", Vector3(1.20, 0, 0.05), Vector3(3.20, HIGH, 2.05), Vector3(0, 0.3, 0.2)],
		["LiftRoomReflections", Vector3(1.20, 0, -2.30), Vector3(3.20, HIGH, -0.25), Vector3(-0.2, 0.3, 0)],
		["StairReflections", Vector3(3.30, 0, 0.05), Vector3(6.0, HIGH, 3.62), Vector3(-0.4, 0.2, 0.4)],
		["KitchenReflections", Vector3(-5.20, 0, 0.10), Vector3(-1.20, HIGH, 3.0), Vector3(0.6, 0.2, 0)],
		["DayReflections", Vector3(-7.20, 0, 3.10), Vector3(-1.20, HIGH, 8.10), Vector3(0.6, 0.2, 0)],
		["RoomReflections", Vector3(1.20, 0, -5.26), Vector3(5.20, HIGH, -2.40), Vector3(-0.6, 0.2, 0.5)],
	]:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		var probe := ReflectionProbe.new()
		probe.position = (low + high) * 0.5
		probe.size = high - low + Vector3(0.12, 0.12, 0.12)
		probe.origin_offset = entry[3] as Vector3
		probe.box_projection = true
		probe.blend_distance = 0.05
		probe.interior = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_add(lights, probe, entry[0] as String)


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_curve = 0.22
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.18
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.10
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = false
	env.sdfgi_energy = 1.5
	env.sdfgi_bounce_feedback = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.2
	# There is no fog in a home. The presets switch it on all the same: then it is as good as none.
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_length = 8.0
	env.volumetric_fog_ambient_inject = 0.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

func _places() -> void:
	var places: Node3D = _in("Places")
	var chair: Node3D = _in("DayRoom").get_node("ArmchairHis") as Node3D
	var seat: Transform3D = _marker(chair, "Seat")
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(0.05, 0, 5.75, 0.0),
		"StandManagerHall": _at(1.02, 0, 4.05, -62.0),
		"StandManagerCorridor": _at(-0.42, 0, -5.90, 14.0),
		"StandManagerLift": _at(0.62, 0, -2.30, 24.0),
		"StandNurseKitchen": _at(-2.12, 0, 2.38, 150.0),
		"StandNurseMedicine": _at(-2.42, 0, 5.40, 20.0),
		"SeatElectrician": _at(seat.origin.x, 0, seat.origin.z, 51.0),       # on the floor under the seat, as for everybody who sits
		"StandAuntDoor": _at(1.44, 0, -4.24, -96.0),
		"StandAuntHall": _at(2.30, 0, 5.36, -112.0),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = marks["PlayerStart"]
	_add(scene_root, start, "Start")
	_findable()
	_ways()


## What there is to find out by looking and measuring. Each is a spot of its own: aim, and it says which. `kind` is "measure" for a
## place where the tape is put, and "look" for the rest.
func _findable() -> void:
	var finds := Node3D.new()
	_add(scene_root, finds, "Finds")
	for entry: Array in [
		["CeilingOffice", "measure", "ceiling_office", Vector3(1.36, 2.42, 0.10), 0.14, 2.6],
		["CeilingLift", "measure", "ceiling_lift", Vector3(1.72, 2.42, -2.24), 0.14, 2.6],
		["FloorOffice", "measure", "floor_office", Vector3(1.32, 0.06, 0.12), 0.14, 2.4],
		["FloorLift", "measure", "floor_lift", Vector3(1.50, 0.06, -2.22), 0.14, 2.4],
		["CorridorCeiling", "measure", "ceiling_corridor", Vector3(0.0, 2.38, -7.0), 0.16, 2.6],
		["RadioTop", "measure", "radio_top", _marker(_in("DayRoom").get_node("Radio") as Node3D, "Top").origin + Vector3(0, 0.03, 0), 0.14, 2.2],
		["WallConcrete", "look", "wall_concrete", Vector3(2.90, 1.24, 0.06), 0.16, 2.2],
		["WallConcreteLift", "look", "wall_concrete", Vector3(1.36, 1.40, -0.26), 0.16, 2.2],
		["WallThinOffice", "look", "wall_thin", Vector3(3.19, 1.05, 1.42), 0.16, 2.2],
		["WallThinCorridor", "look", "wall_thin", Vector3(1.09, 1.50, -3.10), 0.18, 2.2],
		["WallThinLift", "look", "wall_thin", Vector3(2.60, 1.70, -2.29), 0.16, 2.2],
		["PipeOffice", "look", "pipe_through", Vector3(1.62, 2.13, 0.06), 0.10, 2.4],
		["PipeLift", "look", "pipe_through", Vector3(1.62, 2.13, -0.26), 0.10, 2.4],
		["AlarmBox", "look", "alarm_box", Vector3(3.12, 1.60, -1.52), 0.16, 2.2],
		["AlarmLine", "look", "alarm_line", Vector3(3.16, 1.37, -1.76), 0.10, 2.2],
		["PhoneJack", "look", "alarm_line", Vector3(3.14, 1.60, -1.90), 0.08, 2.2],
		["FibreIn", "look", "ha_fibre", Vector3(1.72, 1.66, -2.27), 0.13, 2.2],
		["LiftSocket", "look", "ha_lift", Vector3(2.93, 1.18, -0.91), 0.14, 2.2],
		["AirCeiling", "look", "air_ceiling", Vector3(0.02, 2.36, -7.90), 0.20, 2.6],
		["AirWallHigh", "look", "air_wall_high", Vector3(-1.09, 2.02, -6.75), 0.18, 2.4],
		["AirWallLow", "look", "air_wall_low", Vector3(-1.09, 0.70, -6.75), 0.20, 2.2],
	]:
		_spot(finds, entry[0] as String, entry[1] as String, entry[2] as String, entry[3] as Vector3, float(entry[4]), float(entry[5]))
	# Each of the eight sockets on the walls, by its own number.
	var panel: Node3D = _in("Office").get_node("Sockets") as Node3D
	for i: int in 8:
		var at: Vector3 = _marker(panel, "Port_%02d" % (9 + i)).origin
		_spot(finds, "Outlet%d" % (i + 1), "look", "outlet_%d" % (i + 1), at, 0.07, 1.9)
	_spot(finds, "OutletPanel", "look", "outlet_panel", Vector3(1.36, 0.36, 0.08), 0.12, 1.8)


## Four ways a cable can go on the twenty-eighth, and the one along the floor. Each is a row of points P01 .. in the order a cable
## goes, with a hook at those that have one: Hook05 belongs to P05, and is hidden until it has been put up.
func _ways() -> void:
	var ways := Node3D.new()
	_add(scene_root, ways, "Ways")
	var top: Vector3 = _marker(_in("DayRoom").get_node("Radio") as Node3D, "Top").origin
	var box: Vector3 = _marker(_in("LiftRoom").get_node("AlarmBox") as Node3D, "Port_01").origin
	# [the point, which way the wall it hangs on looks, or nothing for no hook]
	var rows: Dictionary[String, Array] = {
		# From the shelf over the door of the lift room, through the pipe in the concrete, down to the panel under the desk.
		"Office": [[Vector3(1.70, 1.30, -2.03)], [Vector3(1.32, 1.36, -2.27)], [Vector3(1.32, 2.30, -2.26), Vector3.BACK], [Vector3(1.27, 2.32, -1.98), Vector3.RIGHT], [Vector3(1.27, 2.32, -1.36), Vector3.RIGHT], [Vector3(1.27, 2.32, -0.62), Vector3.RIGHT],
				[Vector3(1.44, 2.20, -0.29), Vector3.FORWARD], [Vector3(1.62, 2.13, -0.27)], [Vector3(1.62, 2.13, 0.07)], [Vector3(1.40, 2.06, 0.09), Vector3.BACK], [Vector3(1.25, 1.60, 0.09), Vector3.BACK], [Vector3(1.25, 0.90, 0.09), Vector3.BACK], [Vector3(1.30, 0.44, 0.10)]],
		# Through the plaster over the door, and along the corridor to where everybody hears it.
		"Corridor": [[Vector3(1.86, 1.30, -2.03)], [Vector3(1.36, 1.36, -2.27)], [Vector3(1.36, 2.26, -2.26), Vector3.BACK], [Vector3(1.27, 2.26, -1.86), Vector3.RIGHT], [Vector3(1.20, 2.26, -1.62)], [Vector3(1.07, 2.26, -1.62)], [Vector3(1.06, 2.20, -2.60), Vector3.LEFT], [Vector3(1.06, 2.20, -3.75), Vector3.LEFT],
				[Vector3(1.06, 2.20, -5.24), Vector3.LEFT], [Vector3(1.06, 2.20, -6.80), Vector3.LEFT], [Vector3(1.06, 2.20, -7.90), Vector3.LEFT], [Vector3(0.62, 2.37, -7.90), Vector3.DOWN], [Vector3(0.08, 2.37, -7.90)]],
		# The other way along the corridor, under the beam, past the coats and through the wall to the radio.
		"DayRoom": [[Vector3(1.90, 1.30, -2.03)], [Vector3(1.40, 1.36, -2.27)], [Vector3(1.40, 2.22, -2.26), Vector3.BACK], [Vector3(1.27, 2.22, -1.10), Vector3.RIGHT], [Vector3(1.20, 2.22, -1.02)], [Vector3(1.07, 2.22, -1.02)], [Vector3(1.02, 2.14, -0.40), Vector3.LEFT], [Vector3(0.40, 2.13, -0.10), Vector3.DOWN],
				[Vector3(-0.60, 2.13, -0.10), Vector3.DOWN], [Vector3(-1.07, 2.20, 0.40), Vector3.RIGHT], [Vector3(-1.07, 2.20, 1.42), Vector3.RIGHT], [Vector3(-1.07, 2.20, 2.40), Vector3.RIGHT], [Vector3(-1.07, 2.20, 3.24)], [Vector3(-1.23, 2.20, 3.24)], [Vector3(-1.24, 1.50, 3.16), Vector3.LEFT], [top + Vector3(0.12, 0.02, -0.08)]],
		# Inside the lift room, from the alarm box and the lift's cabinet to the shelf.
		"Alarm": [[box + Vector3(0, -0.02, 0)], [Vector3(3.17, 1.40, -1.60)], [Vector3(3.17, 1.86, -1.80), Vector3.LEFT], [Vector3(3.17, 1.90, -2.24), Vector3.LEFT], [Vector3(2.90, 1.88, -2.27), Vector3.BACK], [Vector3(2.56, 1.70, -2.27), Vector3.BACK], [Vector3(2.44, 1.30, -2.10)]],
		# Along the floor: shorter to put down, and in the way of everything that has wheels.
		"Floor": [[Vector3(1.30, 0.40, 0.10)], [Vector3(1.24, 0.01, 0.14)], [Vector3(1.24, 0.01, 2.00)], [Vector3(2.14, 0.01, 2.03)], [Vector3(2.14, 0.01, 2.18)], [Vector3(1.08, 0.01, 2.17)], [Vector3(1.08, 0.01, 0.02)], [Vector3(1.08, 0.01, -0.94)], [Vector3(1.26, 0.01, -0.94)], [Vector3(1.26, 0.01, -2.26)], [Vector3(1.70, 1.30, -2.10)]],
	}
	for way: String in rows:
		var row := Node3D.new()
		_add(ways, row, way)
		var long: float = 0.0
		var last: Vector3 = Vector3.INF
		for i: int in (rows[way] as Array).size():
			var entry: Array = rows[way][i]
			var at: Vector3 = entry[0] as Vector3
			var point := Marker3D.new()
			point.position = at
			_add(row, point, "P%02d" % (i + 1))
			long += last.distance_to(at) if last != Vector3.INF else 0.0
			last = at
			if entry.size() > 1:
				_put_hook(row, "Hook%02d" % (i + 1), at, entry[1] as Vector3)
		row.set_meta("metres", snappedf(long, 0.1))
		print("WAY %s %.1f m" % [way, long])


## A hook that a cable at `at` lies in. `look` is the way its wall looks.
func _put_hook(row: Node3D, hook_name: String, at: Vector3, look: Vector3) -> void:
	var hook: Node3D = _place(row, "sipp_hook", hook_name, Vector3.ZERO)
	var z: Vector3 = look.normalized()
	var up: Vector3 = Vector3.UP if absf(z.y) < 0.5 else Vector3.BACK
	var x: Vector3 = up.cross(z).normalized()
	hook.basis = Basis(x, z.cross(x), z)
	hook.position = at - hook.basis * _marker(hook, "Lies", hook).origin
	hook.visible = false


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	_solids.append(["Floor", Vector3(-7.5, -0.2, -14.3), Vector3(6.3, 0, 8.4)])
	for entry: Array in _solids:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	for group: String in FURNITURE:
		for piece: String in FURNITURE[group]:
			var thing: Node3D = _in(group).get_node(piece) as Node3D
			var box: AABB = _box_of(thing)
			_solid(solid, group + piece, box.size, thing.transform * box.get_center(), thing.rotation_degrees.y)
	# The doors: the room script moves these with the leaves.
	for door: Node in _in("Doors").get_children():
		_solid(solid, "Door_" + str(door.name), Vector3(float(door.get_meta("wide")) - 0.04, 2.06, 0.05), Vector3.ZERO, 0.0)
		_see_stop.append("Door_" + str(door.name))
	# Nothing is clicked through these.
	scene_root.set_meta("walls", _see_stop)


## The dark place under each piece of furniture. What stands on its whole foot has more of it than what stands on legs.
func _shades() -> void:
	var shader: Shader = load("res://game/materials/shaders/floor_shade.gdshader") as Shader
	var on_legs: PackedStringArray = ["EndChair", "EndTable", "Wheelchair", "Rollator", "Bench", "Desk", "Chair", "SideTable", "ReadingLamp", "Cage", "Dining", "DayDesk", "DayChair", "Table", "Gate"]
	for group: String in FURNITURE:
		for piece: String in FURNITURE[group]:
			if piece in ["Stairs", "Coats", "Line"]:
				continue
			var thing: Node3D = _in(group).get_node(piece) as Node3D
			var box: AABB = _box_of(thing)
			var legs: bool = on_legs.has(piece)
			var soft: float = 0.26 if legs else 0.22
			var size := Vector2(box.size.x, box.size.z) - (Vector2(0.10, 0.10) if legs else Vector2.ZERO)
			var paint := ShaderMaterial.new()
			paint.shader = shader
			paint.set_shader_parameter("thing", size)
			paint.set_shader_parameter("soft", soft)
			paint.set_shader_parameter("deep", 0.40 if legs else 0.66)
			var flat := QuadMesh.new()
			flat.orientation = PlaneMesh.FACE_Y
			flat.size = size + Vector2(soft, soft) * 2.0
			flat.material = paint
			var shade := MeshInstance3D.new()
			shade.mesh = flat
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var middle: Vector3 = thing.transform * box.get_center()
			shade.position = Vector3(middle.x, 0.0003, middle.z)      # under the cables that lie there
			shade.rotation.y = thing.rotation.y
			_add(_in(group), shade, piece + "Shade")


## How big a thing is, in its own directions.
func _box_of(thing: Node3D) -> AABB:
	var box := AABB()
	for node: Node in thing.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var place: Transform3D = part.transform
		var up: Node = part.get_parent()
		while up != thing:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var own: AABB = place * part.mesh.get_aabb()
		box = own if not box.has_volume() else box.merge(own)
	return box


## What the check of the cables has to know: what is flat enough to lie on, and where the floor is.
func _for_cables() -> void:
	var top: Callable = func(group: String, piece: String, high: float) -> Array:
		var thing: Node3D = _in(group).get_node(piece) as Node3D
		var box: AABB = thing.transform * _box_of(thing)
		return [Rect2(box.position.x, box.position.z, box.size.x, box.size.z), high]
	scene_root.set_meta("cable_surfaces", [top.call("Office", "Desk", 0.73), top.call("Office", "PrinterTable", 0.60), top.call("DayRoom", "DayDesk", 0.72), top.call("DayRoom", "MedicineDesk", 1.0),
			[Rect2(1.57, -2.30, 0.90, 0.30), 1.242]])
	scene_root.set_meta("cable_floors", [Rect2(1.22, 0.06, 1.96, 1.98), Rect2(1.22, -2.29, 1.96, 2.03), Rect2(-7.18, 3.12, 5.96, 4.96), Rect2(-1.09, 0.0, 2.18, 6.58), Rect2(-1.09, -13.98, 2.18, 14.0)])
	for pair: Array in [["Office/OldSwitch", "switch8"], ["LiftRoom/Later/Router", "router_r8"], ["LiftRoom/Later/Switch", "switch8v"], ["DayRoom/Later/Air", "router_w4"]]:
		scene_root.get_node(pair[0] as String).set_meta("cable_case", CASES[pair[1] as String])
