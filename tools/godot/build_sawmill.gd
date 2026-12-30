extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/sawmill.tscn: the sawmill's office outside Sandviken, 2008.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_sawmill.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## An office that the saw is slowly taking over. It is a site hut from 1979 beside the yard. Whatever
## lies flat has turned the colour of wood, and a thing shows its own colour only where a hand goes.
##
## In metres, the hut's floor at y = 0. The window looks to -z, and the evening sun comes from there.
##   Entrance        x -1.50 .. -0.10   z -2.80 .. 0.00   (the door is in the +z wall)
##   Office          x  0.00 ..  4.80   z -2.80 .. 0.00
##   The yard        from the gate at z 11.6 to the saw house's wall, inside the fence of tools/sawmill_yard.json
##   Half way        a post box on the shed's gable at x 14, z -18. The ground is at y = GROUND
##   The shed        x 14.00 .. 26.00   z -22.00 .. -14.00, floor at y = SHED_FLOOR, the door in the +z wall
##   Saw house       x 35.00 .. 37.40   z -49.20 .. -47.00, floor at y = SAW_FLOOR: the room with the computer
##   The hall        x  8.62 .. 37.40   z -56.95 .. -47.00 round that room, floor at y = HALL_FLOOR
## All of it stands where it really is, and is walked through on foot. No ground is solid: how high the feet are
## comes from the metas "floors" and "ground", which sawmill_room.gd reads.

const SCENE := "res://game/places/sawmill.tscn"
const ENVIRONMENT := "res://game/places/sawmill_environment.tres"
const WallCalendarScript := preload("res://game/devices/wall_calendar.gd")
const RoomScript := preload("res://game/places/sawmill_room.gd")

const SHEATH := 0.0047          ## the outdoor cable, half its thickness. In the yard, where it is not read, it is 0.0042
const OLD_SHEATH := 0.0030       ## the one that went to the shed before it: made for indoors
const SHED_DOOR := Vector3(16.82, -0.53, -13.93)   ## the lower corner of the sliding door, as it stands when nobody has touched it
const SHED_LAMP := Vector3(14.78, 1.50, -18.45)
const LEAD_YARD := Color("232529")
## The hole in the side of the saw's cupboard: what comes from the wall beside it goes in there. x and height count.
const SAW_GATE := Vector3(37.020, 0.140, -47.710)

const HIGH := 2.32
const GROUND := -0.55
const CAR_STANDS := -0.585       ## the ground under its wheels
const OFFICE_LAYER := 1 << 12   ## the long wall of the office. The lamp in the entrance drew a pale patch with a straight edge on it
const WOOD_LAYER := 64         ## the wood lies in a layer by itself, so that one lamp can shine through it
const HALL_FLOOR := -0.50       ## the hall of the saw house. Its measures are in tools/blender/mill_hall_plan.py
const SHED_FLOOR := -0.50       ## inside the red shed. Its measures are in tools/blender/mill_shed_plan.py
const SAW_FLOOR := 0.0          ## level with the hut: a cable never lies lower than this
const TUBE := Color("f1efe2")   ## a tube behind a cover that has gone yellow
const DESK := 0.74
const PLAN := "res://tools/sawmill_yard.json"
## The ground is measured on the model of the yard, this far apart: x and z from the first corner to the second.
const GROUND_FROM := Vector2(-15.0, -49.0)
const GROUND_TO := Vector2(41.0, 13.5)
const GROUND_STEP := 0.5

## What stands or lies on something flat gets sawdust on it, except where hands go:
## [middle, how far, how clean]. sawmill_room.gd hands them to the shader.
const HANDS: Array[Array] = [
	[Vector3(1.86, 0.76, -2.23), 0.24, 1.0],    # the keyboard
	[Vector3(2.24, 0.76, -2.22), 0.13, 1.0],    # the mouse and its mat
	[Vector3(1.90, 0.74, -2.05), 0.34, 0.85],   # where his arms rest
	[Vector3(1.30, 0.76, -2.23), 0.17, 0.9],    # the pad he writes on
	[Vector3(1.14, 0.80, -2.52), 0.13, 0.95],   # the telephone
	[Vector3(1.93, 0.48, -1.62), 0.26, 1.0],    # the seat
	[Vector3(1.70, 1.07, -0.24), 0.15, 0.85],   # the coffee
	[Vector3(3.30, 1.02, -0.52), 0.13, 0.8],    # where the paper is torn off
	[Vector3(4.60, 1.46, -1.84), 0.10, 0.8],    # the wall box's lock
	[Vector3(2.58, 0.44, -0.34), 0.20, 0.8],    # the log people sit on
	[Vector3(4.60, 1.52, -0.80), 0.10, 0.8],    # this year's binder
	[Vector3(36.96, 0.99, -48.00), 0.20, 0.9],  # the keys in the saw house
]


func _init() -> void:
	_begin("Sawmill")
	scene_root.set_script(RoomScript)
	for group: String in ["Room", "Outside", "Office", "Entrance", "HalfWay", "SawHouse", "Brought", "Hall", "Shed", "Lights", "Places"]:
		_group(group)
	_house()
	_office()
	_wall_box()
	_entrance()
	_half_way()
	_saw_house()
	_hall()
	_shed()
	_line()
	_brought()
	_fibre_set()
	_way_home()
	_outside()
	_lights()
	_environment()
	_places()
	_collision()
	_cases()
	scene_root.set_meta("cable_surfaces", _surfaces())
	# The open box on the hut's wall with the switch in it, and the fibre company's.
	scene_root.set_meta("cable_fronts", [[AABB(Vector3(4.600, 1.300, -2.300), Vector3(0.200, 0.420, 0.480)), Vector3.LEFT, true, [AABB(Vector3(4.590, 1.312, -2.320), Vector3(0.190, 0.248, 0.040)), AABB(Vector3(4.590, 1.280, -2.320), Vector3(0.040, 0.060, 0.105))],
			AABB(Vector3(4.500, 1.290, -1.840), Vector3(0.150, 0.450, 0.060))],
			[AABB(Vector3(4.740, 1.030, -2.660), Vector3(0.060, 0.170, 0.160)), Vector3.LEFT, false],
			# The box of the emergency stop on the wall, and the hood of planks on the saw's cupboard.
			[AABB(Vector3(37.355, 1.855, -47.720), Vector3(0.045, 0.095, 0.100)), Vector3.LEFT, false],
			[AABB(Vector3(36.990, 0.965, -48.350), Vector3(0.410, 0.660, 0.660)), Vector3.LEFT, false],
			# The paper that is drawn up behind the printer's table. Only a lead that hangs down the wall comes near it.
			[AABB(Vector3(3.170, 0.300, -0.060), Vector3(0.300, 0.440, 0.060)), Vector3.FORWARD, false, [AABB(Vector3(3.0, 0, -0.5), Vector3(0.7, 1.0, 0.5))]]])
	scene_root.set_meta("fibre_walls", _fibre_walls())
	scene_root.set_meta("cable_gates", [[AABB(Vector3(36.60, 0, -48.40), Vector3(0.80, 0.96, SAW_GATE.z + 48.40)), SAW_GATE + Vector3(0, 0, 0.022), SAW_GATE + Vector3(0, 0, -0.022), 0.060]])
	# No cable turns its corner inside a wall: the hut, the saw house, and the wall with the box on it.
	scene_root.set_meta("cable_floors", [Rect2(-1.74, -2.79, 6.53, 2.78), Rect2(35.01, -49.19, 2.38, 2.18), Rect2(11.0, -21.0, 2.95, 5.0)])
	scene_root.set_meta("floors", _floors())
	scene_root.set_meta("walls", PackedStringArray(["WindowWall", "DoorWallA", "DoorWallB", "ShedWest", "ShedEast", "ShedBack", "ShedFrontA", "ShedFrontB", "ShedFrontOver", "ShedDoor", "HallFrontA", "HallFrontB", "HallWest", "HallEast", "HallBack", "HallInnerA", "HallInnerB", "EndEntrance", "EndOffice", "BetweenA", "BetweenB", "EntranceDoor", "WallBoxDoor",
			"SawRight", "SawLeft", "SawFrontA", "SawFrontB"]))
	var hands := PackedVector4Array()
	var clean := PackedFloat32Array()
	for entry: Array in HANDS:
		var at: Vector3 = entry[0]
		hands.append(Vector4(at.x, at.y, at.z, float(entry[1])))
		clean.append(float(entry[2]))
	scene_root.set_meta("hands", hands)
	scene_root.set_meta("hands_clean", clean)
	for group: String in ["Office", "Entrance", "HalfWay", "SawHouse", "Brought"]:
		for thing: Node in _in(group).get_children():
			if not ["Desk", "PrinterCabinet", "CoffeeCabinet", "BinderShelf", "SawCabinet"].has(str(thing.name)):
				_quiet(thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_SAWMILL result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


func _made(file: String) -> bool:
	return ResourceLoader.exists(MODELS + file + ".glb")


## A device whose model may not have been made yet. Without it there is only a grey block.
func _gear(parent: Node, file: String, node_name: String, id: String, ports: PackedStringArray, at: Vector3, yaw: float,
		size: Vector3, flag: Vector3) -> Node3D:
	if _made(file):
		return _device(parent, file, node_name, id, ports, at, yaw, flag)
	return _thing(parent, file, node_name, at, yaw, size)


# ---------------------------------------------------------------------------
# The house

func _house() -> void:
	var room: Node3D = _in("Room")
	var wall: Material = _material("SawmillWall", Color("c9b98f"))
	var floor_material: Material = _material("SawmillFloor", Color("8b7f66"))
	var ceiling: Material = _material("SawmillCeiling", Color("cfc7ae"))
	var west: float = -2.80
	_span(room, "FloorOffice", Vector3(-1.7, -0.12, west - 0.2), Vector3(5.0, 0, 0.2), floor_material)
	_span(room, "Ceiling", Vector3(-1.7, HIGH, west - 0.2), Vector3(5.0, HIGH + 0.12, 0.2), ceiling)
	# The window's wall, round it: x 1.30 .. 2.90, y 0.98 .. 2.02.
	_span(room, "WindowWallA", Vector3(-1.7, 0, west - 0.2), Vector3(1.30, HIGH, west), wall)
	_span(room, "WindowWallB", Vector3(2.90, 0, west - 0.2), Vector3(5.0, HIGH, west), wall)
	_span(room, "WindowWallLow", Vector3(1.30, 0, west - 0.2), Vector3(2.90, 0.98, west), wall)
	_span(room, "WindowWallHigh", Vector3(1.30, 2.02, west - 0.2), Vector3(2.90, HIGH, west), wall)
	# The door's wall: x -1.25 .. -0.35, y to 2.02.
	_span(room, "DoorWallA", Vector3(-1.7, 0, 0), Vector3(-1.25, HIGH, 0.2), wall)
	# In two pieces, which meet inside the wall between the rooms: the lamp of the entrance leaves the office's piece alone.
	_span(room, "DoorWallB", Vector3(-0.35, 0, 0), Vector3(-0.05, HIGH, 0.2), wall)
	_span(room, "DoorWallOffice", Vector3(-0.05, 0, 0), Vector3(5.0, HIGH, 0.2), wall)
	(room.get_node("DoorWallOffice") as MeshInstance3D).layers = OFFICE_LAYER
	_span(room, "DoorWallHigh", Vector3(-1.25, 2.02, 0), Vector3(-0.35, HIGH, 0.2), wall)
	_span(room, "EndEntrance", Vector3(-1.7, 0, west), Vector3(-1.5, HIGH, 0), wall)
	_span(room, "EndOffice", Vector3(4.80, 0, west), Vector3(5.0, HIGH, 0), wall)
	# Between the entrance and the office. The door in it jammed in 1996 and was carried out.
	_span(room, "BetweenA", Vector3(-0.10, 0, west), Vector3(0, HIGH, -1.27), wall)
	_span(room, "BetweenB", Vector3(-0.10, 0, -0.25), Vector3(0, HIGH, 0), wall)
	_span(room, "BetweenHigh", Vector3(-0.10, 2.02, -1.27), Vector3(0, HIGH, -0.25), wall)

	if _made("sawmill_trim"):
		_place(room, "sawmill_trim", "Trim", Vector3.ZERO)
		_place(room, "sawmill_drifts", "Drifts", Vector3.ZERO)
	_thing(room, "sawmill_window", "Window", Vector3(2.10, 0.98, west), 0.0, Vector3(1.6, 1.04, 0.05), Vector3(0, 0.52, -0.12))
	var door: Node3D = _thing(room, "sawmill_door", "EntranceDoor", Vector3(-1.235, 0, 0.02), 0.0, Vector3(0.87, 2.0, 0.045), Vector3(0.435, 1.0, 0))
	_spot(door, "UseEntrance", "door", "entrance", Vector3(0.435, 1.05, 0.0), 0.42, 3.0)
	_wide_door(door.get_node("UseEntrance"), Vector2(0.42, 1.00))


# ---------------------------------------------------------------------------
# The office

func _office() -> void:
	var here: Node3D = _in("Office")
	_thing(here, "sawmill_desk", "Desk", Vector3(2.00, 0, -2.40), 0.0, Vector3(2.10, DESK, 0.75))
	_thing(here, "office_chair", "OwnerChair", Vector3(1.93, 0, -1.60), 172.0, Vector3(0.55, 0.95, 0.55))
	var things: Node3D = _thing(here, "sawmill_desk_things", "DeskThings", Vector3(2.00, DESK, -2.40), 0.0, Vector3(0.1, 0.1, 0.1), Vector3(-0.85, 0.05, -0.1))
	if _made("sawmill_desk_things"):
		_hand(things, "PadText", "Berglund, Hofors\nläkt 25 x 38   600 m\nhämtar lörd.\n(betalar kontant)", _marker(things, "Label_Pad", things), 0.0118, PEN_BLUE, 1.0)
		_hand(things, "SpikeText", "betalt", _marker(things, "Label_Spike", things), 0.020, PEN_RED, -7.0)

	# The computer stands on two offcuts, because of what is drawn in along the floor.
	var blocks: float = 0.0
	if _made("sawmill_offcuts"):
		_place(here, "sawmill_offcuts", "Offcuts", Vector3(2.88, DESK, -2.40), 0.0)
		blocks = 0.045
	var tower: Node3D = _device(here, "pc_tower_b", "OfficePc", "m_pc", PackedStringArray(["eth0"]), Vector3(2.86, DESK + blocks, -2.445), 27.0, Vector3(0, 0.47, 0))
	var monitor: Node3D = _monitor(here, "monitor", "OfficeMonitor", "m_pc", Vector2i(1280, 1024), Vector3(2.38, DESK, -2.50), -13.0)
	var keyboard: Node3D = _place(here, "keyboard", "OfficeKeyboard", Vector3(1.86, DESK, -2.245), 5.0)
	_place(here, "mousepad", "MouseMat", Vector3(2.245, DESK, -2.215), -8.0)
	var mouse: Node3D = _place(here, "mouse", "OfficeMouse", Vector3(2.24, DESK + 0.003, -2.21), 10.0)
	# What the weighbridge says. It stands where it can be read from the yard as well, through the pane.
	var scale: Node3D = _thing(here, "sawmill_scale", "Scale", Vector3(1.62, DESK, -2.60), 9.0, Vector3(0.24, 0.17, 0.12))
	if _made("sawmill_scale"):
		var shown: Label3D = _label(scale, "ScaleText", "0 kg", _marker(scale, "Display", scale), 0.034, mono_font, Color("ff5a34"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		shown.shaded = false
		_spot(scale, "LookScale", "look", "scale", Vector3(0, 0.10, 0.03), 0.12, 1.8)

	_thing(here, "sawmill_cabinet", "PrinterCabinet", Vector3(3.36, 0, -0.29), 180.0, Vector3(0.80, 0.70, 0.52))
	var printer: Node3D = _thing(here, "sawmill_printer", "Printer", Vector3(3.36, 0.70, -0.31), 180.0 + 4.0, Vector3(0.44, 0.18, 0.32))
	_thing(here, "sawmill_shelf_low", "CoffeeCabinet", Vector3(1.72, 0, -0.22), 180.0, Vector3(0.84, 0.84, 0.40))
	_thing(here, "coffee_maker", "CoffeeMaker", Vector3(1.60, 0.84, -0.21), 180.0 + 11.0, Vector3(0.17, 0.33, 0.24))
	_thing(here, "sawmill_mugs", "Mugs", Vector3(1.98, 0.84, -0.22), 180.0, Vector3(0.24, 0.10, 0.16))
	_thing(here, "sawmill_stool", "LogStool", Vector3(2.58, 0, -0.34), 25.0, Vector3(0.36, 0.44, 0.36))
	_thing(here, "sawmill_heater", "Heater", Vector3(0.72, 0.16, 0), 180.0, Vector3(0.80, 0.40, 0.08), Vector3(0, 0.20, 0.05))

	# On the walls: what he saws, what the blade has found, and who has ordered what.
	var samples: Node3D = _thing(here, "sawmill_samples", "SampleBoard", Vector3(1.74, 1.66, 0), 180.0, Vector3(1.20, 0.52, 0.05), Vector3(0, 0, 0.03))
	if _made("sawmill_samples"):
		var kinds: Array[String] = ["Ytterpanel 22 x 120", "Fasspont 20 x 95", "Lockläkt 22 x 45", "Golv 28 x 113", "Vindskiva 22 x 145"]
		for i: int in kinds.size():
			_hand(samples, "Kind%d" % (i + 1), kinds[i], _marker(samples, "Label_%d" % (i + 1), samples), 0.0185, MARKER_BLACK, [0.6, -1.2, 1.5, 0.0, -0.7][i])
	var finds: Node3D = _thing(here, "sawmill_finds", "Finds", Vector3(3.40, 1.62, 0), 180.0, Vector3(0.86, 0.40, 0.05), Vector3(0, 0, 0.03))
	if _made("sawmill_finds"):
		_hand(finds, "FindsHead", "SUTTIT I STOCK", _marker(finds, "Label_Head", finds), 0.034, MARKER_BLACK, 0.4)
		var found: Array[String] = ["-83", "-91", "-91", "-98", "-04", "-07"]
		for i: int in found.size():
			_hand(finds, "Found%d" % (i + 1), found[i], _marker(finds, "Label_%d" % (i + 1), finds), 0.022, MARKER_BLACK, [2.0, -3.0, 1.0, 0.0, -2.0, 4.0][i])
	var orders: Node3D = _thing(here, "sawmill_orders", "OrderBoard", Vector3(0, 1.48, -2.03), 90.0, Vector3(1.05, 0.62, 0.04), Vector3(0, 0, 0.02))
	if _made("sawmill_orders"):
		var heads: Array[String] = ["BESTÄLLT", "SÅGAT", "HÄMTAT"]
		for i: int in heads.size():
			_hand(orders, "Head%d" % (i + 1), heads[i], _marker(orders, "Label_%d" % (i + 1), orders), 0.036, MARKER_BLACK, [0.5, -1.0, 1.2][i])
		_hand(orders, "Order1", "Hedesunda bygd.\nfasspont 95\n140 kvm\nföre midsommar", _marker(orders, "Sheet_1", orders), 0.0150, PEN_BLUE, 1.5)
		_hand(orders, "Order2", "Berglund\nläkt 600 m\nRING", _marker(orders, "Sheet_2", orders), 0.0170, PEN_BLUE, -2.0)
		_hand(orders, "Order3", "Söderberg\nvindskivor\nej betalt", _marker(orders, "Sheet_3", orders), 0.0160, PEN_BLUE, 0.8)
	var shelf: Node3D = _thing(here, "sawmill_binders", "BinderShelf", Vector3(4.80, 0, -0.76), -90.0, Vector3(0.96, 1.86, 0.32), Vector3(0, 0.93, 0.16))
	if _made("sawmill_binders"):
		for i: int in 14:
			if _has(shelf, "Label_%02d" % (i + 1)):
				_hand(shelf, "Year%02d" % (i + 1), str(1994 + i + (1 if i > 5 else 0)), _marker(shelf, "Label_%02d" % (i + 1), shelf), 0.026, [PEN_BLUE, MARKER_BLACK][i % 2], [1.0, -2.0, 0.5, 3.0, -1.0][i % 5])
	_office_leads(here, monitor, tower, keyboard, mouse, scale, printer)


func _office_leads(here: Node3D, monitor: Node3D, tower: Node3D, keyboard: Node3D, mouse: Node3D, scale: Node3D, printer: Node3D) -> void:
	var top: float = DESK
	var rear: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var aside: Vector3 = tower.transform.basis * Vector3(1, 0, 0)      # past the plug of the screen, which sits right under the keyboard's
	# They lie side by side behind everything, and go up in front of the window's sill, which comes out over the desk.
	var video_out: Transform3D = _plug_at(here, monitor, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "VgaInPc")
	_lead(here, "VgaCable", video_out, [Vector3(2.345, top + 0.028, -2.600), Vector3(2.400, top + 0.004, -2.670), Vector3(2.560, top + 0.004, -2.693), Vector3(2.680, top + 0.010, -2.692), Vector3(2.700, 0.900, -2.706),
			video_in.origin + rear * 0.018 + Vector3(-0.030, -0.060, 0)], video_in, 0.0035, LEAD_BLACK, top)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "KeysInPc")
	_lead(here, "KeyboardCable", keys, [Vector3(1.905, top + 0.003, -2.440), Vector3(2.020, top + 0.003, -2.620), Vector3(2.180, top + 0.003, -2.695), Vector3(2.420, top + 0.003, -2.7095), Vector3(2.650, top + 0.004, -2.7115),
			keys_in.origin + rear * 0.014 + aside * 0.027 + Vector3(0, -0.140, 0), keys_in.origin + rear * 0.016 + aside * 0.022 + Vector3(0, -0.030, 0)], keys_in, 0.0022, LEAD_BEIGE, top)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MouseInPc")
	_lead(here, "MouseCable", tail, [Vector3(2.205, top + 0.0065, -2.330), Vector3(2.165, top + 0.003, -2.520), Vector3(2.210, top + 0.003, -2.690), Vector3(2.400, top + 0.003, -2.7165), Vector3(2.620, top + 0.003, -2.7185),
			tail_in.origin + rear * 0.030 + Vector3(-0.012, -0.120, 0)], tail_in, 0.0018, LEAD_BEIGE, top)
	# The strip is screwed to the wall over the desk's end. Below it everything would drown.
	var strip: Node3D = _place(here, "power_strip", "DeskStrip", Vector3(3.36, 1.06, -2.80), 0.0, Vector3(0, 0, -1.6))
	var from: Array[Transform3D] = [_marker(strip, "Cable_1"), _downward(_marker(strip, "Cable_2"))]
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "PowerInPc")
	_lead(here, "PcPowerCable", from[0], [Vector3(3.195, 1.010, -2.690), Vector3(3.150, 0.880, -2.715), Vector3(3.045, top + 0.030, -2.722), Vector3(2.960, top + 0.004, -2.7260), Vector3(2.720, top + 0.004, -2.7270), Vector3(2.648, top + 0.070, -2.735),
			Vector3(2.642, 0.985, -2.735), pc_in.origin + rear * 0.030 + Vector3(-0.010, -0.045, 0)], pc_in, 0.0034, LEAD_BLACK, top)
	var mon_in: Transform3D = _plug_at(here, monitor, "Cable_Power", "PowerInScreen")
	_lead(here, "MonitorPowerCable", from[1], [Vector3(3.262, 0.920, -2.770), Vector3(3.180, 0.800, -2.760), Vector3(3.075, top + 0.020, -2.742), Vector3(2.940, top + 0.004, -2.7345), Vector3(2.620, top + 0.004, -2.7345), Vector3(2.500, top + 0.022, -2.722),
			Vector3(2.462, top + 0.034, -2.660), Vector3(2.440, top + 0.045, -2.580)], mon_in, 0.0032, LEAD_BLACK, top)
	if _has(scale, "Cable_Power"):
		var scale_in: Vector3 = _marker(scale, "Cable_Power").origin
		_powered(here, strip, 4, "a", 3.0, [Vector3(3.42, 0.80, -2.75), Vector3(3.10, 0.66, -2.7840), Vector3(2.30, 0.665, -2.7840), Vector3(1.86, 0.690, -2.7840), Vector3(1.81, top + 0.006, -2.7815), Vector3(1.76, top + 0.006, -2.755), Vector3(1.70, top + 0.004, -2.735)], scale_in, LEAD_BLACK, "ScalePower")
		# The weighbridge's own cable comes up through the floor and has nothing to do with the network.
		var line_in: Vector3 = _marker(scale, "Cable_Line").origin
		# It lies flat on the floor, clear of the printer's lead along the wall.
		var floor_ring: Node3D = _place(here, "cable_floor_ring", "ScaleRing", Vector3(1.05, 0, -2.752))
		var ring: Transform3D = _marker(floor_ring, str(floor_ring.find_children("Bore_*", "Node3D", true, false)[0].name))
		_lead(here, "ScaleLine", Transform3D(Basis.IDENTITY, line_in), [line_in + Vector3(-0.01, 0, -0.04), Vector3(1.44, top + 0.005, -2.735), Vector3(1.33, top + 0.006, -2.752), Vector3(1.27, top + 0.009, -2.776), Vector3(1.232, top - 0.010, -2.7905), Vector3(1.19, 0.60, -2.7910), Vector3(1.08, 0.16, -2.785), Vector3(1.05, 0.05, -2.753)], ring, 0.0042, LEAD_GREY, top, 0.0)
	var trim: Node3D = _in("Room").get_node("Trim") as Node3D
	if _has(printer, "Cable_Power"):
		var into: Vector3 = _marker(printer, "Cable_Power").origin
		# Clear of the paper, which is drawn up behind the table.
		_lead(here, "PrinterPower", Transform3D(Basis.IDENTITY, into), [Vector3(3.168, 0.728, -0.112), Vector3(3.130, 0.7105, -0.075), Vector3(3.115, 0.655, -0.040), Vector3(3.120, 0.400, -0.030), Vector3(3.210, 0.260, -0.030), Vector3(3.500, 0.205, -0.030),
				Vector3(3.800, 0.180, -0.032), Vector3(3.915, 0.205, -0.042)], _marker(trim, "Lead_Printer"), 0.0034, LEAD_BLACK, 0.0, 0.010)
	# An old printer lead, as thick as a finger: along the wall behind the coffee and up under the desk.
	if _has(printer, "Lead_Out"):
		var lead: Transform3D = _marker(printer, "Lead_Out")
		var printer_in: Transform3D = _plug_at(here, tower, "Cable_Printer", "PrinterInPc")
		_lead(here, "PrinterLead", lead, [Vector3(3.010, 0.7065, -0.255), Vector3(2.972, 0.7075, -0.235), Vector3(2.934, 0.682, -0.212), Vector3(2.938, 0.500, -0.150), Vector3(2.920, 0.090, -0.050), Vector3(2.860, 0.005, -0.0220), Vector3(2.70, 0.005, -0.0175),
				Vector3(1.20, 0.005, -0.0165), Vector3(0.34, 0.005, -0.0170), Vector3(0.20, 0.005, -0.0240), Vector3(0.08, 0.005, -0.070), Vector3(0.05, 0.005, -0.25), Vector3(0.05, 0.005, -1.20), Vector3(0.042, 0.005, -1.80), Vector3(0.0190, 0.005, -2.20), Vector3(0.0190, 0.005, -2.60), Vector3(0.050, 0.005, -2.750),
				Vector3(0.22, 0.005, -2.7790), Vector3(1.80, 0.005, -2.7790), Vector3(2.60, 0.02, -2.7820), Vector3(2.700, 0.40, -2.7900), Vector3(2.722, top - 0.03, -2.7900), Vector3(2.724, top + 0.020, -2.7850), Vector3(2.726, top + 0.075, -2.7560), Vector3(2.728, 0.90, -2.7440),
				printer_in.origin + rear * 0.030 + Vector3(-0.006, -0.040, 0)], printer_in, 0.0044, LEAD_BEIGE)
	var coffee: Transform3D = _marker(here.get_node("CoffeeMaker") as Node3D, "Cable_Out")
	_lead(here, "CoffeePower", coffee, [Vector3(1.590, 0.8440, -0.052), Vector3(1.450, 0.8440, -0.040), Vector3(1.315, 0.8445, -0.036), Vector3(1.270, 0.838, -0.036), Vector3(1.180, 0.825, -0.040), Vector3(1.112, 0.870, -0.046)], _marker(trim, "Lead_Coffee"), 0.0030, LEAD_BLACK)


# ---------------------------------------------------------------------------
# The wall box at the end of the room, and the hole the cable goes out by

func _wall_box() -> void:
	var here: Node3D = _in("Office")
	var box: Node3D = _thing(here, "sawmill_wallbox", "WallBox", Vector3(4.80, 1.30, -2.06), -90.0, Vector3(0.48, 0.42, 0.20), Vector3(0, 0.21, 0.10))
	var s8: Node3D = _device(here, "switch8", "Switch", "m_office", _numbers(8), Vector3(4.690, 1.317, -1.955), -90.0 + 3.0, Vector3(0, 0.12, 0))
	_spot(s8, "LookSwitch8", "look", "m_office", Vector3(0, 0.03, 0), 0.09, 1.8)
	var r5: Node3D = _device(here, "router5", "Router", "m_router", PackedStringArray(ROUTER_PORTS), Vector3(4.692, 1.317, -2.172), -90.0 - 2.0, Vector3(0, 0.09, 0))
	_spot(r5, "UseRouter", "router5", "m_router", Vector3(0, 0.04, 0), 0.11, 1.8)
	var isp: Node3D = _device(here, "fibre_box", "Fibre", "m_fibre", PackedStringArray(["lan"]), Vector3(4.80, 1.06, -2.58), -90.0, Vector3(-0.09, 0.07, 0.13))
	_spot(isp, "LookFibre", "look", "m_fibre", Vector3(0, 0.02, 0.04), 0.10, 1.8)
	_thing(here, "sawmill_tin", "DustTin", Vector3(4.80, 1.80, -2.465), -90.0, Vector3(0.12, 0.13, 0.12), Vector3(0, -0.07, 0.07))
	if _made("sawmill_wallbox"):
		_hand(box, "BoxText", "DATA\nrör ej / Conny", _marker(box, "Label_Door", box), 0.021, MARKER_BLACK, -1.5)
		# One socket under the box, and three things that want it: a block of three is screwed to the wall beside it.
		var block: Node3D = _place(here, "extension_block", "WallBlock", Vector3(4.80, 0.80, -2.20))
		block.basis = Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP)
		var plug: Node3D = _place(here, "power_plug", "WallBlockPlug", Vector3.ZERO)
		plug.transform = _marker(box, "Mains")
		_lead(here, "WallBlockLead", _downward(_marker(plug, "Cable_Out")), [Vector3(4.775, 0.900, -1.945), Vector3(4.782, 0.810, -1.985), Vector3(4.785, 0.798, -2.045)], Transform3D(Basis.IDENTITY, _marker(block, "Cable_In").origin), 0.0036, LEAD_WHITE, 0.0, 0.0)
		var power: Vector3 = _marker(s8, "Cable_Power").origin
		_in_the_wall_block(here, block, 1, "a", 2.0, "SwitchPower", [Vector3(4.720, 0.690, -2.120), Vector3(4.762, 0.740, -1.990), Vector3(4.764, 0.900, -1.888), Vector3(4.735, 1.190, -1.872), Vector3(4.692, 1.262, -1.866), Vector3(4.690, 1.285, -1.865), Vector3(4.690, 1.313, -1.865),
				Vector3(4.710, 1.326, -1.862), Vector3(4.752, 1.324, -1.880)], power + Vector3(0.018, 0.0, 0.003), power)
		var r5_in: Vector3 = _marker(r5, "Cable_Power").origin
		# Down past the corner that was snipped off.
		_in_the_wall_block(here, block, 2, "b", -2.0, "RouterPower", [Vector3(4.720, 0.680, -2.225), Vector3(4.742, 0.720, -2.320), Vector3(4.752, 0.900, -2.335), Vector3(4.700, 1.150, -2.300), Vector3(4.625, 1.270, -2.284), Vector3(4.608, 1.302, -2.280), Vector3(4.603, 1.322, -2.268)],
				r5_in + Vector3(-0.032, 0.0, 0.0), r5_in)
		var isp_in: Vector3 = _marker(isp, "Cable_Power").origin
		_in_the_wall_block(here, block, 3, "b", 1.0, "FibrePower", [Vector3(4.740, 0.690, -2.285), Vector3(4.772, 0.680, -2.380), Vector3(4.786, 0.760, -2.500)], isp_in + Vector3(-0.002, -0.050, 0.004), isp_in)


## Something small that gets its power from the block on the wall under the box, its lead hanging down from the plug pack.
func _in_the_wall_block(here: Node3D, block: Node3D, socket: int, variant: String, lean: float, lead_name: String, way: Array, last: Vector3, to: Vector3) -> void:
	var seat: Transform3D = _marker(block, "Socket_%d" % socket)
	var out: Vector3 = seat.basis.z.normalized()
	seat.basis = Basis(Vector3.UP.cross(out), Vector3.UP, out) * Basis(Vector3.BACK, deg_to_rad(lean))
	var pack: Node3D = _put_pack(here, variant, lead_name + "Adapter", seat)
	_lead(here, lead_name, _downward(_marker(pack, "Cable_Out")), way + [last], Transform3D(Basis.IDENTITY, to), 0.0019, LEAD_BLACK, 0.0, 0.0)


func _put_pack(parent: Node, variant: String, pack_name: String, seat: Transform3D) -> Node3D:
	var pack: Node3D = _place(parent, "power_adapter_" + variant, pack_name, Vector3.ZERO)
	pack.transform = seat
	return pack


# ---------------------------------------------------------------------------
# The entrance

func _entrance() -> void:
	var here: Node3D = _in("Entrance")
	_thing(here, "sawmill_pegs", "Pegs", Vector3(-1.50, 1.66, -1.75), 90.0, Vector3(1.10, 0.10, 0.10), Vector3(0, 0, 0.05))
	_thing(here, "sawmill_boots", "Boots", Vector3(-1.29, 0, -1.72), 90.0, Vector3(0.80, 0.34, 0.32))
	_thing(here, "broom", "Broom", Vector3(-0.47, 0, -2.62), 200.0, Vector3(0.38, 1.35, 0.1))
	var air: Node3D = _thing(here, "sawmill_airline", "AirLine", Vector3(-0.80, 1.30, -2.80), 0.0, Vector3(0.36, 0.40, 0.12), Vector3(0, 0, 0.06))
	if _made("sawmill_airline"):
		_hand(air, "AirText", "BLÅS AV DIG\ninnan Du går in", _marker(air, "Label_Sign", air), 0.0230, MARKER_BLACK, -2.0)
	var fuses: Node3D = _thing(here, "sawmill_fuses", "Fuses", Vector3(-0.10, 1.62, -2.10), -90.0, Vector3(0.34, 0.44, 0.10), Vector3(0, 0, 0.05))
	if _made("sawmill_fuses"):
		# What each fuse is for, right under it. The hut hangs on the same box as the saw's lamps.
		var kinds: Array[PackedStringArray] = [["kontor", "värme", "data", "ute"], ["såg, ljus", "bod", "tom", "kaffe"]]
		for row: int in 2:
			for i: int in 4:
				_hand(fuses, "Fuse%d%d" % [row + 1, i + 1], kinds[row][i], _marker(fuses, "Label_%d" % (row + 1), fuses).translated_local(Vector3(-0.108 + 0.072 * i, 0, 0)),
						0.0150, PEN_BLUE, [1.5, -1.0, 0.0, 2.0][(i + row) % 4])
	_thing(here, "door_mat", "Mat", Vector3(-0.80, 0, -0.44), 2.0, Vector3(0.80, 0.012, 0.60))


# ---------------------------------------------------------------------------
# Half way: the shed's gable, where the loader's engine heater gets its power

func _half_way() -> void:
	var here: Node3D = _in("HalfWay")
	var post: Node3D = _thing(here, "sawmill_halfway", "PostBox", Vector3(14.0, 0.72, -18.0), -90.0, Vector3(0.40, 0.44, 0.20), Vector3(0, 0.22, 0.10))
	if _made("sawmill_halfway"):
		_hand(post, "HeaterText", "LASTAREN", _marker(post, "Label_Heater", post), 0.030, MARKER_BLACK, 1.0)
		# The loop is the middle of the cable over the yard. The pieces on each side of it begin in its ends.
		post.find_child("PostLoop", true, false).set_meta("holds_cable", true)
	# Where the knife goes: the loop somebody was wise enough to leave.
	_spot(post, "CutHere", "cut", "shed", Vector3(-0.078, 0.30, 0.06), 0.075, 2.0)
	# There is room for one of these, under the two sockets. They stand there when somebody has put them there.
	for entry: Array in [["HalfSwitch", "m_half", "switch8"], ["NewSwitch", "m_new", "switch8"], ["HalfRouter", "m_r5", "router5"]]:
		var small: bool = str(entry[2]) == "switch8"
		var box: Node3D = _device(here, str(entry[2]), str(entry[0]), str(entry[1]), _numbers(8) if small else PackedStringArray(ROUTER_PORTS),
				Vector3(13.896, 0.743, -17.995) if small else Vector3(13.898, 0.743, -18.055), -90.0 + (2.5 if entry[1] == "m_half" else -1.0), Vector3(0, 0.12, 0))
		_spot(box, "Use", "look" if small else "router5", str(entry[1]), Vector3(0, 0.03, 0), 0.09, 2.0)
		# Its little plug pack sits in the socket with the cover, and the lead goes behind the box.
		var power: Vector3 = _marker(box, "Cable_Power").origin
		var way: Array = [Vector3(13.914, 0.784, -17.850), Vector3(13.930, 0.768, -17.835), Vector3(13.950, 0.760, -17.838), Vector3(13.963, 0.757, -17.872), power + Vector3(-0.002, 0.001, 0.010)] if small \
				else [Vector3(13.850, 0.800, -17.880), Vector3(13.800, 0.775, -17.930), power + Vector3(-0.030, 0.002, 0.030)]
		var hang := Node3D.new()
		_add(here, hang, str(entry[0]) + "Power")
		var pack: Node3D = _place(hang, "power_adapter_b", "Pack", Vector3.ZERO)
		pack.transform = _marker(post, "Socket_1") * Transform3D(Basis(Vector3.BACK, deg_to_rad(-2.0)), Vector3.ZERO)
		_lead(hang, "Lead", _downward(_marker(pack, "Cable_Out")), way, Transform3D(Basis.IDENTITY, power), 0.0019, LEAD_BLACK, 0.0, 0.0)
		box.visible = false
		(here.get_node(str(entry[0]) + "Power") as Node3D).visible = false


# ---------------------------------------------------------------------------
# Inside the saw house's door: the other end

func _saw_house() -> void:
	var here: Node3D = _in("SawHouse")
	var room: Node3D = _in("Room")
	var boards: Material = _material("SawmillBoards", Color("7d6a4c"))
	var low: float = SAW_FLOOR
	var high: float = low + 2.90
	_span(room, "SawFloor", Vector3(34.8, low - 0.15, -49.4), Vector3(37.6, low, -46.8), _material("SawmillConcrete", Color("8a8272")))
	_span(room, "SawCeiling", Vector3(34.8, high, -49.4), Vector3(37.6, high + 0.1, -46.8), boards)
	_span(room, "SawWallCabinet", Vector3(37.4, low, -49.4), Vector3(37.6, high, -46.8), boards)
	_span(room, "SawWallFar", Vector3(34.8, low, -49.4), Vector3(35.0, high, -46.8), boards)
	_span(room, "SawFrontA", Vector3(35.0, low, -47.0), Vector3(35.25, high, -46.8), boards)
	_span(room, "SawFrontB", Vector3(36.35, low, -47.0), Vector3(37.4, high, -46.8), boards)
	_span(room, "SawFrontHigh", Vector3(35.25, low + 2.2, -47.0), Vector3(36.35, high, -46.8), boards)
	_span(room, "SawBackA", Vector3(35.0, low, -49.4), Vector3(35.2, high, -49.2), boards)
	_span(room, "SawBackB", Vector3(36.7, low, -49.4), Vector3(37.4, high, -49.2), boards)
	_span(room, "SawBackHigh", Vector3(35.2, low + 2.25, -49.4), Vector3(36.7, high, -49.2), boards)
	_thing(here, "sawmill_strips", "StripCurtain", Vector3(35.95, low, -49.22), 0.0, Vector3(1.5, 2.25, 0.02))
	var cabinet: Node3D = _thing(here, "sawmill_pc_cabinet", "SawCabinet", Vector3(37.40, low, -48.02), -90.0, Vector3(0.62, 1.62, 0.52), Vector3(0, 0.81, 0.26))
	var things: Node3D = _thing(here, "sawmill_saw_things", "SawThings", Vector3(36.2, low, -48.1), 0.0, Vector3(0.1, 0.1, 0.1))
	if _made("sawmill_saw_things"):
		_hand(things, "HearText", "HÖRSELSKYDD!\näven Du", _marker(things, "Label_Ears", things), 0.052, MARKER_BLACK, -1.0)
	var inside: Transform3D = cabinet.transform
	_device(here, "pc_tower", "SawPc", "m_saw", PackedStringArray(["eth0"]), inside * Vector3(-0.16, 0.0505, 0.26), 90.0 - 4.0, Vector3(0, 0.45, 0))
	var screen: Node3D = _monitor(here, "monitor", "SawMonitor", "m_saw", Vector2i(1280, 1024), inside * Vector3(0.0, 1.075, 0.24), -90.0)
	var keyboard: Node3D = _place(here, "keyboard", "SawKeyboard", inside * Vector3(0.0, 0.985, 0.44), -90.0 + 2.0)
	if _made("sawmill_pc_cabinet"):
		_label(cabinet, "PlateText", "SÅG 1  STYRNING", _marker(cabinet, "Label_Plate", cabinet), 0.020, print_bold, Color("d9d2bf"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		_saw_leads(here, cabinet, here.get_node("SawPc") as Node3D, screen, keyboard)


## Everything the computer in the cupboard hangs on. Its back is turned to the door, so the leads come out toward whoever opens
## it, turn round the side of the case and go to the back wall, or up through a ring in the top.
func _saw_leads(here: Node3D, cabinet: Node3D, tower: Node3D, screen: Node3D, keyboard: Node3D) -> void:
	var inside: Transform3D = cabinet.transform
	var low: float = SAW_FLOOR + 0.050          # what lies on the bottom of the cupboard
	# Through the top, behind the screen, and through the side for the cable from the yard.
	var ring := inside * Vector3(0.160, 0.965, 0.060)
	_hole(here, "cable_grommet_top", "RingTop", ring, Vector3.UP)
	_hole(here, "cable_grommet", "RingSide", Vector3(37.020, SAW_GATE.y, inside.origin.z + 0.310 - 0.0018), Vector3.BACK)
	var beside: float = inside.origin.z + 0.045   # the free side of the case
	var video_out: Transform3D = _plug_at(here, screen, "Cable_Vga", "SawVgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "SawVgaInPc")
	_lead(here, "SawVga", video_out, [Vector3(37.345, 1.075, -47.965), ring + Vector3(0.004, 0.045, -0.008), ring + Vector3(0.004, -0.030, -0.008), Vector3(37.330, 0.720, beside),
			Vector3(37.180, 0.480, beside - 0.004), Vector3(36.960, 0.300, beside - 0.020), Vector3(36.842, 0.262, beside - 0.090), Vector3(36.812, 0.290, video_in.origin.z + 0.045)], video_in, 0.0035, LEAD_BLACK, low)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "SawKeysInPc")
	_lead(here, "SawKeys", keys, [Vector3(37.080, 0.984, -47.900), Vector3(37.230, 0.984, -47.830), ring + Vector3(-0.010, 0.022, 0.003), ring + Vector3(-0.006, -0.030, 0.003), Vector3(37.310, 0.740, beside + 0.012),
			Vector3(37.140, 0.560, beside + 0.012), Vector3(36.950, 0.440, beside), Vector3(36.850, 0.400, beside - 0.075), Vector3(36.836, 0.395, keys_in.origin.z + 0.050)], keys_in, 0.0022, LEAD_BEIGE, low)
	# Power for the two of them.
	var sockets: Array[Transform3D] = []
	for i: int in 2:
		var seat: Transform3D = _marker(cabinet, "Socket_%d" % (i + 1))
		seat.basis = seat.basis * Basis(Vector3.BACK, deg_to_rad([4.0, -3.0][i]))
		sockets.append(_downward(_put_plug(here, "power_plug", ["SawPcPlug", "SawScreenPlug"][i], seat)))
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "SawPowerInPc")
	_lead(here, "SawPcPower", sockets[0], [Vector3(37.350, 0.130, -47.850), Vector3(37.300, low + 0.0036, -47.880), Vector3(37.150, low + 0.0036, -47.940), Vector3(36.990, low + 0.0036, -47.960),
			Vector3(36.915, 0.090, -48.000), Vector3(36.874, 0.250, -48.060), Vector3(36.864, 0.370, -48.115)], pc_in, 0.0034, LEAD_BLACK, low)
	var screen_in: Transform3D = _plug_at(here, screen, "Cable_Power", "SawPowerInScreen")
	_lead(here, "SawScreenPower", sockets[1], [Vector3(37.345, 0.180, -47.770), Vector3(37.325, 0.200, -47.745), Vector3(37.330, 0.330, -47.735), Vector3(37.345, 0.700, -47.780),
			ring + Vector3(0.006, -0.040, 0.007), ring + Vector3(0.006, 0.0, 0.007), ring + Vector3(0.006, 0.030, 0.006), Vector3(37.345, 1.065, -47.930)], screen_in, 0.0032, LEAD_BLACK, low)


# ---------------------------------------------------------------------------
# The hall with the big saw. The models are written in the room's own measures by make_sawmill_hall.py. The saw stands
# still for as long as anybody but Rolf's people are here: it is locked at the main switch.

func _hall() -> void:
	var here: Node3D = _in("Hall")
	var room: Node3D = _in("Room")
	var concrete: Material = _material("SawmillConcrete", Color("8a8272"))
	var boards: Material = _material("SawmillBoards", Color("7d6a4c"))
	_span(room, "HallFloor", Vector3(8.5, HALL_FLOOR - 0.15, -57.0), Vector3(37.6, HALL_FLOOR, -46.90), concrete)
	# The little room with the computer stands in a corner of it, on a foot of concrete.
	_span(room, "HallFootWest", Vector3(34.8, HALL_FLOOR - 0.05, -49.4), Vector3(35.0, SAW_FLOOR - 0.15, -47.0), concrete)
	_span(room, "HallFootNorth", Vector3(35.0, HALL_FLOOR - 0.05, -49.4), Vector3(37.4, SAW_FLOOR - 0.15, -49.2), concrete)
	for part: String in ["shell", "saw", "edger", "pipes", "electric", "things", "drifts"]:
		if _made("sawmill_hall_" + part):
			_place(here, "sawmill_hall_" + part, "Hall" + part.capitalize(), Vector3.ZERO)
	if not _made("sawmill_hall_things"):
		return
	var things: Node3D = here.get_node("HallThings") as Node3D
	_hand(here, "SignText", "RÖR INGET\nsom snurrar", _marker(things, "Label_Sign", things), 0.050, MARKER_BLACK, 0.8)
	_label(here, "MainText", "HUVUDBRYTARE SÅG 1", _marker(things, "Label_Main", things), 0.0135, print_bold, Color("2b2925"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_hand(here, "PostText", "BUNTAR", _marker(things, "Label_Post", things), 0.034, MARKER_BLACK, -2.0)
	# The heap of notes on the desk: what was wanted before the list was on a screen, and still is when it is gone.
	var tilt := Basis(Vector3.UP, PI) * Basis(Vector3(1, 0, 0), deg_to_rad(-66.0))
	_hand(here, "NoteText", "Berglund\nläkt 25x38\n600 m\nIDAG", Transform3D(tilt, Vector3(20.285, 0.4705, -48.955)), 0.0125, PEN_BLUE, 7.0)
	var calendar: Node3D = _place(here, "sawmill_hall_calendar", "HallCalendar", Vector3(20.74, 1.99, -47.004), 180.0)
	calendar.set_script(WallCalendarScript)
	calendar.set("own_words", true)
	_hall_lights()


## Lamps over the places where hands are near blades, and one where the lad stacks. They hang in chains and shine down, so nothing of it gets out
## through the walls. The rest comes from the evening: between the boards at the back, the windows and the big opening.
func _hall_lights() -> void:
	var lights: Node3D = _in("Lights")
	for entry: Array in [["Saw", Vector3(19.3, 3.02, -49.35), 0.0, 7.0, 74.0, true], ["Edger", Vector3(26.6, 3.05, -50.0), 0.0, 5.0, 57.0, false], ["Files", Vector3(10.0, 2.72, -49.85), 90.0, 4.2, 68.0, false], ["Stacks", Vector3(31.9, 3.02, -53.6), 90.0, 4.6, 57.0, false]]:
		var at: Vector3 = entry[1]
		var lamp: Node3D = _thing(lights, "sawmill_ceiling_lamp", "HallLamp" + str(entry[0]), at, float(entry[2]), Vector3(1.28, 0.09, 0.17), Vector3(0, -0.045, 0))
		for side: float in [-0.5, 0.5]:
			_box(lamp, "Chain%d" % int(side * 2.0), Vector3(0.007, 3.86 - at.y, 0.007), Vector3(side, (3.86 - at.y) * 0.5, 0), _plain(Color("4a4643"), 0.5))
		var light := SpotLight3D.new()
		light.light_color = TUBE
		light.light_energy = float(entry[3])
		light.spot_range = 7.5
		light.spot_angle = float(entry[4])
		light.spot_attenuation = 0.9
		light.spot_angle_attenuation = 0.7
		light.light_size = 0.25
		light.shadow_enabled = bool(entry[5])
		light.shadow_blur = 1.6
		light.position = at + Vector3(0, -0.10, 0)
		light.rotation_degrees = Vector3(-90, 0, 0)
		_add(lights, light, "HallLight" + str(entry[0]))
	# The sun behind the wood finds the back wall. From far away it is one light from one side; only the hall gets it.
	var evening := SpotLight3D.new()
	evening.spot_range = 41.0
	evening.spot_angle = 32.0
	evening.spot_attenuation = 0.25
	evening.spot_angle_attenuation = 0.2
	evening.shadow_enabled = true
	evening.shadow_bias = 0.03
	evening.shadow_normal_bias = 0.6
	evening.shadow_blur = 0.5
	evening.light_volumetric_fog_energy = 1.1
	evening.light_energy = 0.0
	evening.light_cull_mask = 0xFFFFF & ~WOOD_LAYER
	evening.shadow_caster_mask = 0xFFFFF & ~WOOD_LAYER
	evening.transform = Transform3D(Basis.looking_at(Vector3(0.24, -0.42, 1.0)), Vector3(16.9, 11.6, -80.4))
	_add(lights, evening, "HallEvening")
	var by_the_steps: OmniLight3D = _omni("HallLightSteps", Vector3(35.9, 1.95, -50.7), Color("ffe9bd"), 0.45, 3.6, false)
	by_the_steps.light_specular = 0.1


## What one walks into in there: [name, one corner, the other], as high as it can be seen.
func _hall_solids(solid: Node3D) -> void:
	var low: float = -1.2
	for entry: Array in [
			["HallFrontA", Vector3(8.5, low, -47.0), Vector3(13.40, 4.0, -46.76)],
			["HallFrontB", Vector3(19.60, low, -47.0), Vector3(34.9, 4.0, -46.76)],
			["HallFrontOver", Vector3(13.40, 2.40, -47.0), Vector3(19.60, 4.0, -46.76)],
			["HallWest", Vector3(8.3, low, -57.2), Vector3(8.62, 4.0, -46.8)],
			["HallEast", Vector3(37.4, low, -57.2), Vector3(37.7, 4.0, -49.2)],
			["HallBack", Vector3(8.3, low, -57.3), Vector3(37.7, 4.0, -56.93)],
			["HallInnerA", Vector3(34.8, low, -49.4), Vector3(35.2, 2.98, -49.2)],
			["HallInnerB", Vector3(36.7, low, -49.4), Vector3(37.6, 2.98, -49.2)],
			["HallInnerWest", Vector3(34.8, low, -49.4), Vector3(35.0, 0.1, -46.8)],
			["LandingRailA", Vector3(34.98, low, -50.36), Vector3(35.08, 1.0, -49.4)],
			["LandingRailB", Vector3(36.82, low, -50.36), Vector3(36.92, 1.0, -49.4)],
			["LogDeck", Vector3(13.45, low, -49.90), Vector3(17.28, 0.80, -47.85)],
			["LogBeams", Vector3(13.97, low, -47.9), Vector3(16.72, 0.80, -44.9)],
			["LogTable", Vector3(13.50, low, -45.0), Vector3(17.20, 0.80, -43.05)],
			["Track", Vector3(12.28, low, -51.44), Vector3(23.72, 0.95, -50.45)],
			["TrackDrum", Vector3(12.70, low, -51.88), Vector3(13.20, 0.1, -51.40)],
			["Bench", Vector3(17.56, low, -50.5), Vector3(19.44, 1.3, -49.45)],
			["Rollers", Vector3(19.30, low, -50.5), Vector3(24.30, 0.6, -49.43)],
			["Desk", Vector3(19.77, low, -49.45), Vector3(20.73, 0.75, -48.83)],
			["PipeUp", Vector3(21.44, low, -49.47), Vector3(21.66, 3.0, -49.27)],
			["Edger", Vector3(24.25, low, -50.58), Vector3(26.45, 0.75, -49.40)],
			["EdgerTable", Vector3(26.4, low, -50.50), Vector3(30.46, 0.35, -49.58)],
			["Edgings", Vector3(25.9, low, -52.06), Vector3(29.5, 0.35, -51.10)],
			["Slabs", Vector3(18.95, low, -53.32), Vector3(22.85, 0.0, -51.85)],
			["StackDone", Vector3(26.28, low, -56.95), Vector3(31.22, 0.6, -55.28)],
			["StackNew", Vector3(28.10, low, -48.42), Vector3(33.20, 0.4, -47.0)],
			["StackTied", Vector3(19.54, low, -56.95), Vector3(23.46, 0.2, -55.55)],
			["Laths", Vector3(32.23, low, -56.95), Vector3(32.85, 1.8, -56.25)],
			["FilingBench", Vector3(8.6, low, -51.02), Vector3(9.36, 0.95, -48.68)],
			["OilDrum", Vector3(8.84, low, -47.96), Vector3(9.47, 0.6, -47.33)],
			["EngineBlock", Vector3(10.33, low, -47.97), Vector3(11.36, 0.2, -47.13)],
			["PostA", Vector3(16.08, low, -52.82), Vector3(16.32, 3.9, -52.58)],
			["PostB", Vector3(23.38, low, -52.82), Vector3(23.62, 3.9, -52.58)],
			["PostC", Vector3(30.58, low, -52.82), Vector3(30.82, 3.9, -52.58)],
			["CountingBox", Vector3(24.68, low, -55.92), Vector3(25.17, 0.0, -55.48)],
			["Trestle", Vector3(24.35, low, -54.58), Vector3(25.65, 0.35, -54.12)],
			["HeapWest", Vector3(9.0, low, -56.95), Vector3(10.9, 0.3, -55.35)],
			["HeapEast", Vector3(35.6, low, -56.95), Vector3(37.4, 0.1, -55.2)],
			["Brooms", Vector3(26.38, low, -47.40), Vector3(27.0, 0.9, -47.0)],
			["Hooks", Vector3(17.35, low, -56.95), Vector3(18.1, 1.0, -56.38)]]:
		var a: Vector3 = entry[1]
		var b: Vector3 = entry[2]
		_solid(solid, str(entry[0]), b - a, (a + b) * 0.5, 0.0)
	_solid(solid, "Wheelbarrow", Vector3(1.35, 1.3, 0.62), Vector3(14.38, 0.0, -54.37), 24.0)
	_solid(solid, "LadsStool", Vector3(0.34, 1.0, 0.34), Vector3(32.9, -0.45, -54.7), 0.0)


# ---------------------------------------------------------------------------
# The shed. The horse went, then there was a workshop, then the computer, and nobody has thrown anything away. The models are written in
# the room's own measures by make_sawmill_shed_inside.py. Nothing in here is needed for the job.

func _shed() -> void:
	var here: Node3D = _in("Shed")
	for part: String in ["shell", "office", "bench", "moped", "horse", "things", "wet"]:
		if _made("sawmill_shed_" + part):
			_place(here, "sawmill_shed_" + part, "Shed" + part.capitalize(), Vector3.ZERO)
	if not _made("sawmill_shed_office"):
		return
	(here.get_node("ShedWet") as Node3D).visible = false
	# The door hangs where the wheels leave it. sawmill_room.gd rolls it, and "Solid/ShedDoor" goes with it.
	var door := Node3D.new()
	door.position = SHED_DOOR
	_add(here, door, "Door")
	_place(door, "sawmill_shed_leaf", "Leaf", Vector3.ZERO)
	_place(door, "sawmill_shed_leaf_in", "LeafIn", Vector3.ZERO)
	_spot(door, "UseShed", "door", "shed", Vector3(1.40, 1.10, 0.0), 0.30, 2.6)
	_wide_door(door.get_node("UseShed"), Vector2(1.38, 0.98))
	_shed_office(here)
	var horse: Node3D = here.get_node("ShedHorse") as Node3D
	_hand(here, "HorseText", "STJÄRNA", _marker(horse, "Label_Horse", horse), 0.082, Color("5a2219"), 0.6)
	# He numbered his blades with a brush.
	var bench: Node3D = here.get_node("ShedBench") as Node3D
	for painted: Array in [[1, "7", 0.105, -5.0], [2, "12", 0.074, 4.0], [3, "4", 0.058, -9.0]]:
		var number: Label3D = _hand(here, "BladeNumber%d" % int(painted[0]), painted[1] as String, _marker(bench, "Label_Blade_%d" % int(painted[0]), bench), painted[2] as float, Color("f6efdc"), painted[3] as float)
		number.outline_size = 7
		number.outline_modulate = Color("f6efdc")
	var bowl: Node3D = _place(here, "sawmill_shed_bowl", "CatBowl", Vector3(16.12, SHED_FLOOR, -15.98), 118.0)
	_label_round(bowl, "BowlText", "FLISAN", Transform3D(Basis.IDENTITY, Vector3(0, 0.0262, 0)), 0.0887, 0.026, hand_font, Color("2d4663"), 20.8, 2.0)
	_spot(bowl, "LookBowl", "look", "cat_bowl", Vector3(0, 0.05, 0.02), 0.09, 2.2)


## The table the computer stood on, and what was left on the wall round it.
func _shed_office(here: Node3D) -> void:
	var office: Node3D = here.get_node("ShedOffice") as Node3D
	_label_round(here, "TinText", "TRÄSKRUV\n4,0 x 40", _marker(office, "Label_Tin", office), 0.0504, 0.0125, print_bold, Color("3a2320"))
	# One list for every working day of the last week, the newest outermost. Of those under it one sees the foot, with the day.
	var top: Transform3D = _marker(office, "Sheet_1", office)
	_label(here, "ListHead", "ORDERLISTA  FREDAG 16 MAJ", top * Transform3D(Basis.IDENTITY, Vector3(0, -0.026, 0.001)), 0.0120, print_bold, Color("2c2a26"), 0.184)
	_label(here, "ListTime", "utskriven kl 06.45", top * Transform3D(Basis.IDENTITY, Vector3(0, -0.046, 0.001)), 0.0084, mono_font, Color("35332f"), 0.184)
	_label(here, "ListRows", "Söderberg  vindskiva 22x145   84 m\n\nHansson    ytterpanel 22x120 210 m\n\nÅlsäter    läkt 25x38        300 m\n\nFalk & Son golv 28x113      46 kvm", top * Transform3D(Basis.IDENTITY, Vector3(0, -0.074, 0.001)), 0.0084, mono_font, Color("35332f"), 0.194)
	var days: Array[String] = ["FREDAG 16 MAJ 2008    4 order", "TORSDAG 15 MAJ 2008    3 order", "ONSDAG 14 MAJ 2008    5 order", "TISDAG 13 MAJ 2008    2 order", "MÅNDAG 12 MAJ 2008    3 order"]
	for i: int in days.size():
		_label(here, "ListFoot%d" % (i + 1), days[i], _marker(office, "Foot_%d" % (i + 1), office), 0.0088, print_bold, Color("2c2a26"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_hand(here, "ListTicks", "klart", _marker(office, "Sheet_1", office) * Transform3D(Basis.IDENTITY, Vector3(0.045, -0.200, 0.001)), 0.026, PEN_BLUE, 9.0)
	_spot(here, "LookLists", "look", "old_lists", Vector3(14.15, 0.76, -19.02), 0.13, 2.4)
	_shed_calendar(here)
	# The switch by the pipe that comes in from the box, and the lamp it lights, on a lead that is far too long.
	var turned: Node3D = _place(here, "sawmill_shed_switch", "LampSwitch", Vector3(14.045, 0.74, -17.24), 90.0)
	_spot(turned, "UseShedLamp", "shed_lamp", "shed", Vector3(0, 0, 0.10), 0.07, 2.2)
	_cable(here, "LampLead", [Vector3(14.075, 2.16, -17.24), Vector3(14.075, 2.60, -17.26), Vector3(14.075, 3.55, -17.36), Vector3(14.12, 3.86, -17.62), Vector3(14.60, 3.98, -18.20), Vector3(14.76, 3.95, -18.42), Vector3(14.775, 3.70, -18.45), Vector3(14.78, 2.60, -18.45), SHED_LAMP + Vector3(0, 0.1420, 0)], 0.0032, Color("a89c80"))
	_old_cable(here)


func _shed_calendar(here: Node3D) -> void:
	var page: Node3D = _place(here, "sawmill_shed_calendar", "Calendar", Vector3(14.047, 1.40, -17.66), 90.0, Vector3(0, 0, 1.6))
	_label(page, "Maker", "HOFSJÖ KÄTTING", Transform3D(Basis.IDENTITY, Vector3(0, -0.092, 0.0042)), 0.0135, print_bold, Color("d9cfb2"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(page, "Month", "MAJ 2008", _marker(page, "Month", page), 0.022, print_bold, Color("35332f"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var ink := Color("4a4741")
	var grid: Transform3D = _marker(page, "Days", page)
	# 1 May 2008 was a Thursday. Every day he had been in here is crossed out.
	for week: int in 5:
		for column: int in 7:
			var day: int = week * 7 + column - 2
			if day < 1 or day > 31:
				continue
			var at := grid * Transform3D(Basis.IDENTITY, Vector3(-0.093 + 0.031 * column, -0.010 - 0.030 * week, 0.0008 + 0.0042 * maxf(0.0, week - 1.0) * 0.6))
			_label(page, "Day%d" % day, str(day), at, 0.0150, print_font, Color("8e2f24") if column == 6 or day == 1 else ink, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
			if day <= 16 and column < 5 and day != 1:
				_hand(page, "Cross%d" % day, "X", at * Transform3D(Basis.IDENTITY, Vector3(0.001 * (day % 3 - 1), 0.001, 0.0010)), 0.030, PEN_BLUE, [3.0, -8.0, 11.0, -2.0, 6.0][day % 5])
			elif day == 17:
				_hand(page, "Moving", "flytt", at * Transform3D(Basis.IDENTITY, Vector3(0.002, -0.0115, 0.0012)), 0.0170, PEN_RED, -7.0)


## The cable that was here before the black one: as thick as an indoor cable, yellow with age. It comes in at the corner nearest the office, goes
## along the gable to the table, and what was left over hangs in a coil on a nail.
func _old_cable(here: Node3D) -> void:
	# Outside it was cut when the black one came: what is left of it stops in its old hole.
	var hole: Transform3D = _hole(here, "cable_rosette", "OldHole", Vector3(14.0452, 2.30, -14.30), Vector3.RIGHT)
	_old_piece(here, "OldCable", [hole.origin, hole.origin + Vector3(0.011, 0, 0), Vector3(14.064, 2.292, -14.306), Vector3(14.063, 2.18, -14.36), Vector3(14.060, 2.12, -14.60), Vector3(14.060, 2.085, -15.30), Vector3(14.060, 2.10, -15.95), Vector3(14.062, 2.10, -16.055), Vector3(14.090, 2.10, -16.079), Vector3(14.155, 2.098, -16.081), Vector3(14.163, 2.096, -16.092), Vector3(14.1635, 2.09, -16.15), Vector3(14.163, 2.087, -16.208), Vector3(14.155, 2.086, -16.219), Vector3(14.090, 2.084, -16.221), Vector3(14.062, 2.08, -16.245), Vector3(14.060, 2.07, -16.36), Vector3(14.060, 1.99, -16.90), Vector3(14.060, 1.93, -17.14), Vector3(14.0685, 1.905, -17.200), Vector3(14.0690, 1.865, -17.250), Vector3(14.0675, 1.83, -17.285), Vector3(14.060, 1.76, -17.34), Vector3(14.060, 1.40, -17.40), Vector3(14.068, 1.18, -17.40)])
	# The coil: eight turns, no two of them alike.
	var turns: Array[Vector3] = [Vector3(14.068, 1.18, -17.40)]
	var nail := Vector3(14.085, 1.115, -17.44)
	for i: int in 8 * 14:
		var angle: float = TAU * float(i) / 14.0
		var turn: float = float(i) / 14.0
		var wide: float = 0.118 + 0.011 * sin(turn * 2.4) + 0.006 * sin(turn * 5.1 + 1.0)
		turns.append(nail + Vector3(-0.012 + 0.0052 * turn + 0.004 * sin(angle * 2.0 + turn), -0.135 + wide * 1.10 * cos(angle) - 0.012 * sin(turn * 3.0), wide * sin(angle)))
	turns.append(Vector3(14.075, 0.86, -17.50))
	_old_piece(here, "OldCoil", turns)
	_box(here, "CoilNail", Vector3(0.095, 0.0055, 0.0055), Vector3(14.092, 1.108, -17.44), _plain(Color("5c4a3a"), 0.6))
	# What is left of the end, stapled over the table. The number is on the part that is level.
	_old_piece(here, "OldEnd", [Vector3(14.075, 0.86, -17.50), Vector3(14.062, 0.70, -17.62), Vector3(14.058, 0.655, -17.74), Vector3(14.058, 0.648, -17.90), Vector3(14.058, 0.650, -18.20), Vector3(14.060, 0.640, -18.31), Vector3(14.075, 0.560, -18.36), Vector3(14.105, 0.420, -18.33), Vector3(14.150, 0.345, -18.27)])
	for staple: Array in [[Vector3(14.060, 2.092, -14.95), 0.0], [Vector3(14.060, 2.093, -15.62), 0.0], [Vector3(14.060, 2.035, -16.60), 8.0], [Vector3(14.060, 1.58, -17.375), 84.0], [Vector3(14.060, 0.6535, -17.755), 0.0], [Vector3(14.060, 0.6495, -18.235), 0.0]]:
		var iron: Node3D = _box(here, "Staple%d" % here.get_child_count(), Vector3(0.0090, 0.0118, 0.0022), staple[0] as Vector3, _plain(Color("8b8984"), 0.4))
		iron.rotation_degrees.x = float(staple[1])
	# The plug, brown as teeth, and the tab long gone.
	var plug := Node3D.new()
	plug.transform = _from(Vector3(14.150, 0.345, -18.27), Vector3(0.45, -0.75, 0.6))
	_add(here, plug, "OldPlug")
	_add(plug, Node3D.new(), "Cable_Out")
	var yellowed: Material = _plain(Color("a98f55"), 0.3)
	# Pressed on to the end of the cable, so it is meant to have it inside.
	_box(plug, "Body", Vector3(0.0117, 0.0082, 0.0215), Vector3(0, 0, 0.009), yellowed).set_meta("holds_cable", true)
	_box(plug, "Gold", Vector3(0.0088, 0.0004, 0.0060), Vector3(0, -0.0043, 0.0165), _plain(Color("9a7a3c"), 0.4))
	_box(plug, "Stump", Vector3(0.0050, 0.0016, 0.0030), Vector3(0, 0.0048, 0.0170), yellowed)
	var level := Basis(Vector3.UP, deg_to_rad(90.0))
	var ink := Color("3a352b")
	var number: Label3D = _label(here, "OldMark", "80 m", Transform3D(level, Vector3(14.0585 + OLD_SHEATH, 0.6522, -17.800)), 0.0078, print_bold, ink, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	number.shaded = true
	_label(here, "OldMarkMaker", "TALLNET 4x2x0,5 CAT 5", Transform3D(level, Vector3(14.0585 + OLD_SHEATH, 0.6481, -17.905)), 0.0054, print_font, ink, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_flag(here, "OldFlag", "KONTORET 80 m", Vector3(14.072, 0.644, -18.050), 90.0, -2.0, 1.9)
	_spot(here, "LookOldCable", "old_cable", "old_cable", Vector3(14.15, 0.648, -17.98), 0.13, 2.4)


func _old_piece(parent: Node, piece: String, points: Array[Vector3]) -> void:
	var cable: MeshInstance3D = CableRunScript.new() as MeshInstance3D
	cable.set("points", PackedVector3Array(points))
	cable.set("radius", OLD_SHEATH)
	cable.set("colour", Color("a39473"))
	_add(parent, cable, piece)


## What one walks into in the shed: [name, one corner, the other]. The walls are as deep as the posts in them.
func _shed_solids(solid: Node3D) -> void:
	var low: float = -1.2
	for entry: Array in [
			["ShedWest", Vector3(14.0, low, -22.0), Vector3(14.11, 2.6, -14.0)],
			["ShedEast", Vector3(25.89, low, -22.0), Vector3(26.0, 2.6, -14.0)],
			["ShedBack", Vector3(14.0, low, -22.0), Vector3(26.0, 2.6, -21.88)],
			["ShedFrontA", Vector3(14.0, low, -14.12), Vector3(16.50, 2.6, -14.0)],
			["ShedFrontB", Vector3(19.10, low, -14.12), Vector3(26.0, 2.6, -14.0)],
			["ShedFrontOver", Vector3(16.50, 1.98, -14.12), Vector3(19.10, 2.6, -14.0)],
			["ShedTable", Vector3(14.0, low, -19.42), Vector3(14.80, 0.26, -17.62)],
			["ShedBench", Vector3(17.45, low, -22.0), Vector3(20.15, 0.42, -21.16)],
			["ShedBlock", Vector3(16.46, low, -21.9), Vector3(17.45, 0.22, -21.18)],
			["ShedVice", Vector3(17.80, low, -21.30), Vector3(18.04, 0.52, -21.06)],
			["ShedMoped", Vector3(20.62, low, -15.10), Vector3(22.40, 0.50, -14.0)],
			["ShedGrindstone", Vector3(23.66, low, -15.42), Vector3(24.64, 0.45, -14.80)],
			["ShedStallFront", Vector3(23.27, low, -19.36), Vector3(24.80, 0.75, -19.20)],
			["ShedStallSide", Vector3(23.27, low, -21.9), Vector3(23.43, 0.75, -19.20)],
			["ShedCollar", Vector3(23.05, low, -19.72), Vector3(23.30, 1.2, -19.05)],
			["ShedManger", Vector3(25.34, low, -21.9), Vector3(25.95, 0.60, -20.08)],
			["ShedWindows", Vector3(25.32, low, -17.90), Vector3(25.95, 0.72, -16.85)],
			["ShedKickSled", Vector3(25.40, low, -15.60), Vector3(25.95, 1.2, -15.0)],
			["ShedPaint", Vector3(20.86, low, -21.9), Vector3(21.74, 0.0, -21.40)],
			["ShedShovel", Vector3(14.1, low, -21.9), Vector3(15.18, 0.8, -21.40)]]:
		var a: Vector3 = entry[1]
		var b: Vector3 = entry[2]
		_solid(solid, str(entry[0]), b - a, (a + b) * 0.5, 0.0)
	_solid(solid, "ShedSack", Vector3(0.80, 1.0, 0.50), Vector3(20.55, -0.87, -17.98), 0.0)
	_solid(solid, "ShedChair", Vector3(0.40, 0.95, 0.40), Vector3(15.27, -0.03, -18.62), 68.0)
	_solid(solid, "ShedDoor", Vector3(2.80, 2.6, 0.06), SHED_DOOR + Vector3(1.40, 1.0, 0.0), 0.0)


# ---------------------------------------------------------------------------
# The cable over the yard. In the network it is one cable. In the room there is a piece of it in each house
# and at the post, fastened to the wall, and what goes on from there to a plug is a CableView that
# game/play/mill_play.gd hangs up: from the marker Places/Yard... of the house, +Z the way it leaves.

func _line() -> void:
	var line := Node3D.new()
	_add(scene_root, line, "Line")
	# Through both walls in glands: one for the black cable, and one that was put in at the same time and stands empty until there is
	# a fibre. In the saw house that one is in the front wall, away from the cupboard.
	_hole(line, "cable_gland_two", "GlandOffice", Vector3(4.80, 1.945, -2.5425), Vector3.LEFT)
	_hole(line, "cable_gland", "GlandSaw", Vector3(37.40, 2.35, -47.420), Vector3.LEFT)
	_hole(line, "cable_gland", "GlandGlass", Vector3(36.60, 2.45, -47.00), Vector3.FORWARD)
	# And where the black one comes out in the yard, on the board between two laths. The fibre's own are in the model of the ladders.
	_hole(line, "cable_gland", "GlandOfficeOut", Vector3(5.018, 1.945, -2.56), Vector3.RIGHT)
	_hole(line, "cable_gland", "GlandSawOut", Vector3(37.62, 2.35, -47.42), Vector3.RIGHT)
	_yard_piece(line, "InOffice", [Vector3(4.790, 1.945, -2.5595), Vector3(4.778, 1.945, -2.5595), Vector3(4.766, 1.937, -2.561), Vector3(4.772, 1.900, -2.572), Vector3(4.788, 1.84, -2.60), Vector3(4.792, 1.74, -2.655), Vector3(4.792, 1.58, -2.665), Vector3(4.792, 1.42, -2.655), Vector3(4.788, 1.33, -2.60), Vector3(4.774, 1.290, -2.535), Vector3(4.772, 1.278, -2.50), Vector3(4.775, 1.275, -2.42)])
	for clip: Array in [[1.84, -2.600, 30.0], [1.63, -2.663, 0.0], [1.41, -2.654, -10.0]]:
		_clip(line, Vector3(4.795, float(clip[0]), float(clip[1])), float(clip[2]))
	_print(line, "MarkOffice", "mark_office", "012", Vector3(4.792, 1.52, -2.6615), -90.0, 90.0, 0.9)
	_flag(line, "FlagOffice", "SÅGEN", Vector3(4.780, 1.700, -2.640), -90.0, 4.0)
	_yard_piece(line, "InSaw", [Vector3(37.390, 2.35, -47.42), Vector3(37.378, 2.35, -47.42), Vector3(37.366, 2.342, -47.421), Vector3(37.369, 2.31, -47.424), Vector3(37.381, 2.25, -47.430), Vector3(37.382, 2.10, -47.44), Vector3(37.382, 1.80, -47.445), Vector3(37.382, 1.40, -47.44), Vector3(37.381, 0.90, -47.46), Vector3(37.380, 0.64, -47.50), Vector3(37.372, 0.56, -47.505)])
	# The boards have gaps, so whoever put it up nailed a lath there first and clipped the cable to that.
	_box(line, "Lath", Vector3(0.012, 1.58, 0.075), Vector3(37.394, 1.49, -47.443), _plain(Color("c8ab7c"), 0.75))
	for y: float in [0.76, 2.22]:
		_box(line, "Nail%d" % int(y * 100.0), Vector3(0.003, 0.007, 0.007), Vector3(37.387, y, -47.468), _plain(Color("7d7b76"), 0.4))
	for clip: Array in [[2.16, -47.437, 0.0], [1.83, -47.445, 0.0], [1.40, -47.440, 0.0], [1.13, -47.448, 4.0], [0.84, -47.466, 14.0]]:
		_clip(line, Vector3(37.388, float(clip[0]), float(clip[1])), float(clip[2]))
	_print(line, "MarkSaw", "mark_saw", "152", Vector3(37.382, 1.60, -47.4425), -90.0, 90.0, 0.9)
	_flag(line, "FlagSaw", "KONTORET", Vector3(37.372, 1.98, -47.442), -90.0, -3.0)
	# Along the gable before it goes down into the box. The number is on the part that is level.
	_yard_piece(line, "AtPost", [Vector3(13.985, 1.1035, -17.710), Vector3(13.978, 1.1000, -17.745), Vector3(13.971, 1.0970, -17.780), Vector3(13.9675, 1.095, -17.811)])
	_print(line, "MarkShed", "mark_shed", "083", Vector3(13.985, 1.300, -17.527), -90.0, 65.0, 0.9)
	_yard_piece(line, "DownThePost", [Vector3(13.985, 1.490, -17.434), Vector3(13.985, 1.38, -17.483), Vector3(13.985, 1.30, -17.527), Vector3(13.985, 1.20, -17.572), Vector3(13.985, 1.147, -17.603), Vector3(13.985, 1.117, -17.650), Vector3(13.985, 1.1035, -17.710)])
	# What is left in the box when the loop has been cut: an end from each side.
	var cut := Node3D.new()
	_add(line, cut, "Cut")
	_yard_piece(cut, "FromOffice", [Vector3(13.9675, 1.095, -17.811), Vector3(13.962, 1.090, -17.840), Vector3(13.940, 1.080, -17.862), Vector3(13.915, 1.060, -17.868)])
	_yard_piece(cut, "FromSaw", [Vector3(13.985, 1.112, -18.360), Vector3(13.979, 1.098, -18.300), Vector3(13.971, 1.086, -18.235), Vector3(13.9675, 1.082, -18.189), Vector3(13.962, 1.085, -18.165), Vector3(13.940, 1.080, -18.142), Vector3(13.915, 1.060, -18.134)])
	_flag(cut, "FlagToOffice", "KONTORET", Vector3(13.918, 1.092, -17.896), -90.0, 5.0)
	_flag(cut, "FlagToSaw", "SÅGEN", Vector3(13.918, 1.092, -18.140), -90.0, -4.0)
	cut.visible = false
	# The two boxes that turn light into copper, and the fibre each of them brings in.
	for entry: Array in [["FibreOffice", "m_fo", Vector3(4.80, 1.50, -2.375), _in("Office")], ["FibreSaw", "m_fs", Vector3(37.40, 1.50, -47.22), _in("SawHouse")]]:
		var box: Node3D = _device(entry[3] as Node, "sawmill_converter", entry[0] as String, entry[1] as String, PackedStringArray(["lan", "fibre"]), entry[2] as Vector3, -90.0, Vector3(0, 0.12, 0.04))
		_spot(box, "Use", "look", entry[1] as String, Vector3(0, 0.06, 0.03), 0.055, 1.8)
		box.visible = false


## A white plastic clip over the cable, with its nail at the side. `lean` is how far the cable leans there.
func _clip(parent: Node, at: Vector3, lean: float) -> void:
	var clip := Node3D.new()
	clip.position = at
	clip.rotation_degrees = Vector3(lean, 0, 0)
	_add(parent, clip, "Clip%d" % int(at.y * 1000.0))
	clip.set_meta("holds_cable", true)
	var white: Material = _plain(Color("dcd8cb"), 0.55)
	_box(clip, "Over", Vector3(0.015, 0.009, 0.017), Vector3(-0.005, 0, 0), white)
	_box(clip, "Foot", Vector3(0.009, 0.009, 0.010), Vector3(-0.0025, 0, 0.012), white)
	_box(clip, "Head", Vector3(0.002, 0.005, 0.005), Vector3(-0.0075, 0, 0.012), _plain(Color("8b8984"), 0.35))


func _yard_piece(parent: Node, piece: String, points: Array[Vector3]) -> void:
	var cable: MeshInstance3D = CableRunScript.new() as MeshInstance3D
	cable.set("points", PackedVector3Array(points))
	cable.set("radius", SHEATH)
	cable.set("colour", LEAD_YARD)
	_add(parent, cable, piece)


## What is printed on the sheath, with the metre number, as large as it can be on a cable. It can be looked at.
func _print(parent: Node, mark: String, target: String, metres: String, at: Vector3, yaw: float, roll: float, _wide: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3(0, 0, 1), deg_to_rad(roll))
	var number: Label3D = _label(parent, mark, metres + " m", Transform3D(turn, at + turn.z * (SHEATH + 0.0006)), 0.0092, print_bold, Color("e9e7dc"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	number.shaded = true
	_label(parent, mark + "Maker", "TALLNET UTE 4x2x0,5 CAT 5e", Transform3D(turn, at + turn * Vector3(-0.084, 0, SHEATH + 0.0006)), 0.0062, print_font, Color("bdbbb2"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_spot(parent, "Look" + mark, "mark", target, at, 0.075, 2.0)


## A piece of tape folded round the cable, with a word on it.
func _flag(parent: Node, flag: String, text: String, at: Vector3, yaw: float, lean: float, size: float = 1.0) -> void:
	var holder := Node3D.new()
	holder.scale = Vector3(size, size, 1.0)
	holder.position = at
	holder.rotation_degrees = Vector3(0, yaw, lean)
	_add(parent, holder, flag)
	holder.set_meta("holds_cable", true)
	var wide: float = 0.016 + 0.0072 * float(text.length())
	_box(holder, "Tape", Vector3(wide, 0.017, 0.0012), Vector3(wide * 0.34, 0, 0.001), _material("MaskingTape", Color("d8c79a")))
	_hand(holder, "Text", text, Transform3D(Basis.IDENTITY, Vector3(wide * 0.34, 0, 0.0034)), 0.0118, MARKER_BLACK, 0.5)
	if size > 1.0:   # a broad pen
		var pen: Label3D = holder.get_node("Text") as Label3D
		pen.outline_size = 5
		pen.outline_modulate = MARKER_BLACK


# ---------------------------------------------------------------------------
# What was brought or delivered. It stands on the floor by the desk's end, and the old switch lies on
# the desk. Each is shown when it is there.

func _brought() -> void:
	var here: Node3D = _in("Brought")
	for entry: Array in [["Bag", "sawmill_bag_down", "s8_rolf", Vector3(1.10, DESK, -2.16), 24.0, Vector3(0.24, 0.17, 0.16)],
			["BoxSwitch", "shop_box_switch", "s8", Vector3(3.74, 0, -2.52), -14.0, Vector3(0.24, 0.09, 0.17)],
			["BoxRouter", "shop_box_router", "r5", Vector3(3.80, 0, -2.18), 21.0, Vector3(0.30, 0.11, 0.22)],
			["BoxFibre", "sawmill_fibre_closed", "fibre_set", Vector3(4.12, 0, -2.56), -6.0, Vector3(0.40, 0.22, 0.30)],
			["Drum", "sawmill_drum", "drum", Vector3(4.20, 0, -1.50), 118.0, Vector3(0.25, 0.38, 0.38)]]:
		var size: Vector3 = entry[5]
		var box: Node3D = _thing(here, entry[1] as String, entry[0] as String, entry[3] as Vector3, entry[4] as float, size)
		_spot(box, "Unpack", "box", entry[2] as String, Vector3(0, size.y * 0.6, 0), maxf(size.x, size.y) * 0.5, 2.3)
		if entry[0] == "Drum" and _has(box, "Label"):
			_label(box, "DrumText", "TALLNET UTE\n4x2x0,5 CAT 5e\n150 m", _marker(box, "Label", box), 0.014, print_bold, Color("2b2925"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
		if entry[0] == "BoxFibre":
			_fibre_label(box)
		box.visible = false


func _fibre_label(carton: Node3D) -> void:
	_label(carton, "Print", "TALLNET FIBER UTE\n200 m  SC-SC\n2 st MC1", _marker(carton, "Label", carton), 0.016, print_bold, Color("2b2925"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)


# ---------------------------------------------------------------------------
# The fibre set, when its carton has been opened, and what one climbs to hang the fibre up. The ladders and the hooks stand there
# from the beginning. Their measures are in make_sawmill_ladders.py, and in LADDERS in game/play/mill_glass_play.gd.

func _fibre_set() -> void:
	var here: Node3D = _in("Brought")
	var carton: Node3D = _thing(here, "sawmill_fibre_carton", "FibreCarton", Vector3(4.12, 0, -2.56), -6.0, Vector3(0.40, 0.22, 0.30))
	for i: int in [1, 2]:
		var lies: Transform3D = _marker(carton, "Box_%d" % i, carton)
		var box: Node3D = _place(carton, "sawmill_converter", "Box%d" % i, Vector3.ZERO)
		box.transform = Transform3D(Basis(Vector3.UP, 0.35 if i == 1 else -0.2) * Basis(Vector3.RIGHT, -PI / 2.0), lies.origin)
	for pair: Array in [["At", _marker(carton, "Box_1", carton).origin], ["DrumAt", _marker(carton, "Drum", carton).origin]]:
		var mark := Marker3D.new()
		mark.position = pair[1]
		_add(carton, mark, pair[0] as String)
	_fibre_label(carton)
	carton.visible = false
	# A socket in the saw house that is not behind the cupboard.
	var saw: Node3D = _in("SawHouse")
	_place(saw, "wall_outlet", "GlassSocket", Vector3(37.40, 1.15, -47.20), -90.0)
	# Two in the hut: what was there has something in it already.
	_place(_in("Office"), "wall_outlet", "GlassSocketBox", Vector3(4.80, 1.00, -1.70), -90.0)
	_place(_in("Office"), "wall_outlet", "GlassSocketSouth", Vector3(4.12, 0.30, 0.0), 180.0)
	var ladders: Node3D = _place(_in("Outside"), "sawmill_ladders", "Ladders", Vector3.ZERO)
	scene_root.set_editable_instance(ladders, true)
	for part: Node in ladders.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## As wide and as thick as the ladder, and leaning as it does: from the foot to over the head of whoever stands by it.
func _ladder_solids(solid: Node3D) -> void:
	var ladders: Dictionary = MillGlassPlay.LADDERS
	for id: String in ladders:
		var foot: Vector3 = ladders[id]["foot"]
		var way: Vector3 = ((ladders[id]["top"] as Vector3) - foot).normalized()
		var out: Vector3 = ladders[id]["out"]
		var along: Vector3 = out.cross(Vector3.UP).normalized()
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(ladders[id]["wide"]), 2.6, 0.06)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = Transform3D(Basis(along, way, along.cross(way)), foot + way * 1.0)
		_add(solid, collider, "Ladder" + id.capitalize())


# ---------------------------------------------------------------------------
# The car. It opens the map.

func _way_home() -> void:
	var ways := Node3D.new()
	_add(scene_root, ways, "Ways")
	_spot(ways, "YardCar", "leave", "mill", Vector3(-2.9, 0.25, 8.1), 1.7, 4.6)


# ---------------------------------------------------------------------------
# The yard

func _outside() -> void:
	var outside: Node3D = _in("Outside")
	if _made("sawmill_yard"):
		var yard: Node3D = _place(outside, "sawmill_yard", "Yard", Vector3.ZERO)
		scene_root.set_editable_instance(yard, true)
		for part: Node in yard.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if str(part.name).begins_with("Wire"):
				(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_measure_ground(yard)
	else:
		_box(outside, "Ground", Vector3(120, 0.2, 120), Vector3(10, GROUND - 0.1, -30), _plain(Color("6c6250"), 0.95))
		_box(outside, "Shed", Vector3(12, 4.2, 8), Vector3(20.0, GROUND + 2.1, -18), _plain(Color("6e2a22")))
		_box(outside, "SawHouseBody", Vector3(26, 5.5, 10), Vector3(21.5, GROUND + 2.75, -52), _plain(Color("6e2a22")))
		for i: int in 5:
			_box(outside, "Stack%d" % i, Vector3(5.0, 2.6, 1.2), Vector3(-9.0 + 6.4 * float(i % 3), GROUND + 1.3, -17.0 - 7.0 * float(i / 3)), _plain(Color("b98a56")))
	if _made("sawmill_fence"):
		var fence: Node3D = _place(outside, "sawmill_fence", "Fence", Vector3.ZERO)
		scene_root.set_editable_instance(fence, true)
		for part: Node in fence.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if _made("sawmill_tractor"):
		var tractor: Node3D = _place(outside, "sawmill_tractor", "Tractor", Vector3(11.2, GROUND - 0.03, -27.4), 208.0)
		for part: Node in [tractor] + tractor.find_children("*", "MeshInstance3D", true, false):
			if part is MeshInstance3D:
				(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_car(outside)
	_sky_at_door(outside)
	_eaves(outside)
	# What the ground outside gives back through the window.
	var lawn: MeshInstance3D = _box(outside, "Bounce", Vector3(9.0, 0.1, 7.0), Vector3(2.1, GROUND - 0.25, -6.7), _plain(Color("6c6250"), 0.95))
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.4
	# No size to the sun: with one, the soft shadow left the ground bare under wheels and blocks, so that things floated,
	# and it was grainy. An even blur is whole, and a little cheaper.
	sun.light_angular_distance = 0.0
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.light_volumetric_fog_energy = 1.4
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_add(outside, sun, "EveningSun")
	sun.look_at_from_position(Vector3(0, 0, 0), Vector3(0.30, -0.36, 1.0), Vector3.UP)


## How high the ground is under the feet: the lowest thing straight up from below is the ground itself.
## The door is made for the room, and the light of the sky is in the yard's own materials only. From outside it stood
## black. This is that light, for the door and nothing else. SawmillRoom gives it the colour of the day.
func _sky_at_door(outside: Node3D) -> void:
	var sky := OmniLight3D.new()
	sky.light_cull_mask = SawmillRoom.DOOR_LAYER
	sky.omni_range = 5.0
	sky.omni_attenuation = 0.6
	sky.light_specular = 0.15
	sky.position = Vector3(-1.0, 2.1, 2.6)
	_add(outside, sky, "SkyAtDoor")


## The family's car, where one stops when one does not know where to. Its own model, so that it is lacquer and glass and
## not made of the same stuff as the yard.
func _car(outside: Node3D) -> void:
	if not _made("sawmill_car"):
		return
	var car: Node3D = _place(outside, "sawmill_car", "Car", Vector3(-2.9, CAR_STANDS, 8.1), 152.0)
	for part: Node in [car] + car.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D:
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _measure_ground(yard: Node3D) -> void:
	var faces := PackedVector3Array()
	for part: Node in yard.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if str(mesh.name).contains("Wood"):
			mesh.layers = WOOD_LAYER
		if str(mesh.name).contains("Wood") or str(mesh.name).contains("Wire") or str(mesh.name).contains("Panes"):
			continue
		var to_scene: Transform3D = mesh.transform
		var up: Node3D = mesh.get_parent_node_3d()
		while up != null and up != yard:
			to_scene = up.transform * to_scene
			up = up.get_parent_node_3d()
		faces.append_array(to_scene * mesh.mesh.get_faces())
	var shape := TriangleMesh.new()
	shape.create_from_faces(faces)
	var wide: int = roundi((GROUND_TO.x - GROUND_FROM.x) / GROUND_STEP) + 1
	var deep: int = roundi((GROUND_TO.y - GROUND_FROM.y) / GROUND_STEP) + 1
	var heights := PackedFloat32Array()
	var missed: int = 0
	for j: int in deep:
		for i: int in wide:
			# A hair beside the lines the model itself is made on.
			var from := Vector3(GROUND_FROM.x + GROUND_STEP * i + 0.003, -4.0, GROUND_FROM.y + GROUND_STEP * j + 0.003)
			var hit: Dictionary = shape.intersect_ray(from, Vector3.UP)
			var y: float = GROUND
			if hit.is_empty() or absf((hit["position"] as Vector3).y - GROUND) > 0.4:
				missed += 1
			else:
				y = (hit["position"] as Vector3).y
			heights.append(snappedf(y, 0.001))
	scene_root.set_meta("ground", {"from": GROUND_FROM, "step": GROUND_STEP, "wide": wide, "deep": deep, "heights": heights})
	print("BUILD_SAWMILL ground %d x %d, without any: %d, %.2f to %.2f" % [wide, deep, missed, Array(heights).min(), Array(heights).max()])


## Water that drips from the roofs after rain: [name, the middle of the edge, half its length along x and z, how far it falls, how many].
func _eaves(outside: Node3D) -> void:
	var eaves := Node3D.new()
	_add(outside, eaves, "Eaves")
	var drop := QuadMesh.new()
	drop.size = Vector2(0.0028, 0.045)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.86, 0.88, 0.86, 0.30)   # sawmill_room.gd gives it the light of the evening
	# One that falls past the nose is out of focus.
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.7
	look.distance_fade_max_distance = 2.0
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = look
	# It hangs as a bead before it lets go, and is only drawn out by the speed.
	var wide := Curve.new()
	wide.add_point(Vector2(0, 1))
	wide.add_point(Vector2(1, 1))
	var long := Curve.new()
	long.max_value = 2.0
	long.add_point(Vector2(0, 0.08))
	long.add_point(Vector2(1, 1.7))
	var shape := CurveXYZTexture.new()
	shape.curve_x = wide
	shape.curve_y = long
	shape.curve_z = wide
	for entry: Array in [["HutDoor", Vector3(1.6, 2.36, 0.42), Vector2(3.4, 0.01), 2.9, 11], ["HutWindow", Vector3(2.1, 2.36, -3.22), Vector2(1.3, 0.01), 2.9, 5],
			["Shed", Vector3(13.56, 3.30, -18.0), Vector2(0.01, 2.6), 3.85, 6], ["SawHouse", Vector3(35.8, 3.75, -46.25), Vector2(1.6, 0.01), 4.3, 6],
			["ShedRoof", Vector3(20.47, 4.05, -18.03), Vector2(0.02, 0.02), 4.40, 2]]:
		var fall := ParticleProcessMaterial.new()
		fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		fall.emission_box_extents = Vector3((entry[2] as Vector2).x, 0.01, (entry[2] as Vector2).y)
		fall.gravity = Vector3(0, -9.81, 0)
		fall.initial_velocity_min = 0.0
		fall.initial_velocity_max = 0.0
		fall.scale_min = 0.6
		fall.scale_max = 1.2
		fall.scale_curve = shape
		var drops := GPUParticles3D.new()
		drops.amount = entry[4] as int
		drops.lifetime = sqrt(2.0 * float(entry[3]) / 9.81)
		drops.randomness = 1.0
		drops.process_material = fall
		drops.draw_pass_1 = drop
		drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drops.position = entry[1] as Vector3
		drops.visibility_aabb = AABB(Vector3(-3.6, -float(entry[3]) - 0.2, -2.8), Vector3(7.2, float(entry[3]) + 0.4, 5.6))
		drops.emitting = false
		drops.visible = false
		_add(eaves, drops, entry[0] as String)


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	var lights: Node3D = _in("Lights")
	_thing(lights, "sawmill_ceiling_lamp", "LampOffice", Vector3(2.15, HIGH, -1.22), 1.0, Vector3(1.28, 0.09, 0.17), Vector3(0, -0.045, 0))
	_omni("OfficeLight", Vector3(1.85, 2.10, -1.22), TUBE, 0.80, 6.5, true, 0.22)
	var other: OmniLight3D = _omni("OfficeLightB", Vector3(2.65, 2.10, -1.22), TUBE, 0.45, 5.0, false, 0.22)
	other.light_specular = 0.0
	_thing(lights, "sawmill_bulkhead", "LampEntrance", Vector3(-0.80, HIGH, -1.55), 0.0, Vector3(0.20, 0.10, 0.20), Vector3(0, -0.05, 0))
	_omni("EntranceLight", Vector3(-0.80, 2.10, -1.55), Color("ffdcae"), 0.42, 3.6, true).light_cull_mask = 0xFFFFF & ~OFFICE_LAYER
	var nook: Node3D = _thing(lights, "sawmill_bulkhead", "LampSaw", Vector3(36.6, SAW_FLOOR + 2.90, -47.9), 0.0, Vector3(0.20, 0.10, 0.20), Vector3(0, -0.05, 0))
	nook.name = "LampSaw"
	_omni("SawLight", Vector3(36.5, SAW_FLOOR + 2.68, -47.9), Color("ffdcae"), 0.85, 5.0, true)
	var shade: Node3D = _thing(lights, "sawmill_shed_lamp", "LampShed", SHED_LAMP, 0.0, Vector3(0.3, 0.2, 0.3))
	for part: Node in shade.find_children("*Glow*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.set_editable_instance(shade, true)
	_omni("ShedLight", SHED_LAMP + Vector3(0, -0.03, 0), Color("ffc98a"), 1.1, 6.0, true, 0.05)
	# What the table and the wall give back, so that whoever lies under the lamp has a face.
	var back: OmniLight3D = _omni("ShedLampBack", Vector3(15.15, 0.50, -18.35), Color("ffc07c"), 0.32, 2.4, false)
	back.light_specular = 0.0
	back.light_cull_mask = SawmillRoom.SHED_LAYER
	_shed_daylight(lights)
	# What the sky and the gravel throw into the post box: it is open to the front.
	var inside: OmniLight3D = _omni("PostLight", Vector3(13.70, 1.02, -18.0), Color("e8dcc4"), 0.16, 0.75, false)
	inside.light_specular = 0.1
	for entry: Array in [["OfficeReflections", Vector3(2.40, 1.16, -1.40), Vector3(4.80, HIGH, 2.80), Vector3(0, 0.35, 0.25)],
			["EntranceReflections", Vector3(-0.80, 1.16, -1.40), Vector3(1.40, HIGH, 2.80), Vector3(0, 0.3, 0)],
			["HallReflectionsWest", Vector3(16.1, 1.9, -51.95), Vector3(15.0, 4.8, 10.0), Vector3(3.0, -0.4, 1.6)],
			["HallReflectionsEast", Vector3(30.5, 1.9, -51.95), Vector3(13.8, 4.8, 10.0), Vector3(-2.0, -0.4, 0.0)],
			["ShedReflections", Vector3(20.0, 1.4, -18.0), Vector3(12.0, 4.2, 8.0), Vector3(-2.5, -0.5, 0.0)],
			["SawReflections", Vector3(36.2, SAW_FLOOR + 1.45, -48.1), Vector3(2.40, 2.90, 2.20), Vector3(-0.3, 0.3, 0)]]:
		var probe := ReflectionProbe.new()
		probe.position = entry[1] as Vector3
		probe.size = (entry[2] as Vector3) + Vector3(0.10, 0.26, 0.26)
		probe.origin_offset = entry[3] as Vector3
		probe.box_projection = true
		probe.blend_distance = 0.04
		probe.interior = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_add(lights, probe, entry[0] as String)
	_dust_in_the_air(lights)


## What the evening gives in the shed beside the stripes of sun: the sky through the doorway, which the door itself lets in or
## keeps out, and what the floor gives back along the wall with the gaps. Only what is in the shed gets it.
func _shed_daylight(lights: Node3D) -> void:
	var sky := SpotLight3D.new()
	sky.spot_range = 13.0
	sky.spot_angle = 40.0
	sky.spot_attenuation = 0.55
	sky.spot_angle_attenuation = 0.6
	sky.light_size = 0.5
	sky.shadow_enabled = true
	sky.shadow_blur = 2.2
	sky.shadow_bias = 0.04
	sky.shadow_normal_bias = 1.0
	sky.light_specular = 0.3
	sky.light_volumetric_fog_energy = 0.4
	sky.light_cull_mask = SawmillRoom.SHED_LAYER
	sky.transform = Transform3D(Basis.looking_at(Vector3(-0.05, -0.16, -1.0)), Vector3(17.85, 1.75, -11.2))
	_add(lights, sky, "ShedSky")
	for entry: Array in [["ShedGapsWest", Vector3(16.9, 0.35, -20.4), 6.5], ["ShedGapsEast", Vector3(21.9, 0.55, -19.6), 7.0]]:
		var back: OmniLight3D = _omni(entry[0] as String, entry[1] as Vector3, Color("ffdfb4"), 0.5, float(entry[2]), false)
		back.light_specular = 0.0
		back.omni_attenuation = 0.7
		back.light_cull_mask = SawmillRoom.SHED_LAYER


## What is seen in the sun over the desk, and what runs out of the hole when the blade bites.
func _dust_in_the_air(lights: Node3D) -> void:
	# Round and soft. Close to the eye it is out of focus and cannot be seen.
	var edge := Gradient.new()
	edge.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var spot := GradientTexture2D.new()
	spot.width = 32
	spot.height = 32
	spot.gradient = edge
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	var speck := QuadMesh.new()
	speck.size = Vector2(0.0030, 0.0030)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("e2c99a")
	look.roughness = 1.0
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = spot
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.45
	look.distance_fade_max_distance = 1.1
	speck.material = look
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(1.3, 0.75, 1.0)
	drift.gravity = Vector3(0, -0.004, 0)
	drift.initial_velocity_min = 0.004
	drift.initial_velocity_max = 0.03
	drift.direction = Vector3(0.3, 0.2, 1.0)
	drift.spread = 90.0
	drift.scale_min = 0.4
	drift.scale_max = 1.2
	drift.turbulence_enabled = true
	drift.turbulence_noise_strength = 0.05
	drift.turbulence_noise_scale = 2.0
	drift.turbulence_influence_min = 0.02
	drift.turbulence_influence_max = 0.06
	var motes := GPUParticles3D.new()
	motes.amount = 150
	motes.lifetime = 14.0
	motes.preprocess = 14.0
	motes.process_material = drift
	motes.draw_pass_1 = speck
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.position = Vector3(2.2, 1.30, -1.7)
	motes.visibility_aabb = AABB(Vector3(-2, -1.2, -1.5), Vector3(4, 2.4, 3))
	_add(lights, motes, "Motes")
	var run := ParticleProcessMaterial.new()
	run.direction = Vector3(-1, 0.1, 0)
	run.spread = 14.0
	run.initial_velocity_min = 0.05
	run.initial_velocity_max = 0.17
	run.gravity = Vector3(0, -4.0, 0)
	run.scale_min = 0.5
	run.scale_max = 1.0
	var grains := GPUParticles3D.new()
	grains.amount = 46
	grains.lifetime = 0.26
	grains.process_material = run
	grains.draw_pass_1 = speck
	grains.emitting = false
	grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grains.position = Vector3(4.782, 1.945, -2.56)
	grains.visibility_aabb = AABB(Vector3(-0.2, -0.4, -0.2), Vector3(0.4, 0.5, 0.4))
	_add(lights, grains, "Trickle")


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
	# Where bounced light is not worked out, thirty metres off and more, a room gets this and not the open sky: seen
	# across the yard the hall was as bright inside as if it had no roof.
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color("a9987a")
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
	env.sdfgi_energy = 1.5
	env.sdfgi_bounce_feedback = 0.5
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	# Fine dust hangs in here all day. It is seen where the sun comes in.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.010
	env.volumetric_fog_albedo = Color("d9c39a")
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
	var floor_saw: float = SAW_FLOOR
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(-0.72, 0, -0.78, -90.0),
		"AtOffice": _at(-0.72, 0, -0.62, -84.0),
		"AtYard": _at(5.60, GROUND, 4.80, 14.0),
		"AtShed": _at(12.75, GROUND, -17.95, -90.0),
		"AtSaw": _at(35.85, floor_saw, -47.60, -104.0),
		# Where the cable over the yard goes on from what is fastened to the wall, and where a loose plug hangs. +Z is the way it leaves.
		"YardOffice": _from(Vector3(4.775, 1.275, -2.42), Vector3(-0.35, -0.25, 0.90)),
		"YardSaw": _from(Vector3(37.372, 0.56, -47.505), Vector3(-0.35, -0.93, -0.05)),
		"YardShedOffice": _from(Vector3(13.915, 1.060, -17.868), Vector3(-0.60, -0.80, 0.0)),
		"YardShedSaw": _from(Vector3(13.915, 1.060, -18.134), Vector3(-0.60, -0.80, 0.0)),
		"LooseOffice": _from(Vector3(4.735, 1.02, -2.36), Vector3(-0.10, 1.0, 0.05)),
		"LooseSaw": _from(Vector3(36.86, 0.13, -47.70), Vector3(0.08, 1.0, 0.10)),
		"LooseShedOffice": _from(Vector3(13.790, 0.885, -17.862), Vector3(0.12, 1.0, 0.02)),
		"LooseShedSaw": _from(Vector3(13.800, 0.865, -18.140), Vector3(0.12, 1.0, -0.04)),
		"FibreOffice": _from(Vector3(4.790, 1.945, -2.5255), Vector3(-1.0, -0.12, 0.0)),
		"FibreSaw": _from(Vector3(36.60, 2.45, -47.010), Vector3(0.0, -0.12, -1.0)),
		"LooseFibreOffice": _from(Vector3(4.770, 1.40, -2.41), Vector3(-0.06, 1.0, 0.0)),
		"LooseFibreSaw": _from(Vector3(36.605, 1.36, -47.030), Vector3(0.0, 1.0, -0.06)),
		"PlayerStartSaw": _at(36.00, floor_saw, -47.75, -90.0),
		"PlayerStartHalfWay": _at(12.55, GROUND, -17.85, -90.0),
		"SeatOwner": _at(1.93, 0.47, -1.62, 172.0),
		# Beside his binders. Everything that has to be clicked is past him, on the way in and on the end wall.
		"StandOwner": _at(4.13, 0, -0.74, -88.0),
		"StandOwnerSaw": _at(35.62, floor_saw, -48.62, 40.0),
		"SeatVisitor": _at(2.58, 0.44, -0.34, 180.0),
		"CameraEntrance": _at(-0.72, 1.62, -0.78, -90.0),
		"CameraRoom": _at(0.35, 1.62, -0.62, -72.0),
		"CameraDesk": _at(1.95, 1.62, -1.15, 0.0),
		"CameraBox": _at(4.02, 1.62, -1.85, -100.0),
		"CameraSaw": _at(36.00, floor_saw + 1.62, -47.95, -90.0),
		"CameraHalfWay": _at(12.75, GROUND + 1.62, -17.95, -90.0),
		"HoleOffice": _at(4.80, 1.945, -2.56),
		"HoleSaw": _at(37.40, 2.35, -47.42),
		"SawBehindWall": _at(4.9, 1.2, -1.6),
		"SawBehindCurtain": _at(35.95, 1.2, -51.0),
		"Boxes": _at(4.35, 0, -2.45, -90.0),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = marks["AtYard"]
	_add(scene_root, start, "Start")


## A point with its +Z along `way`, as a socket's mouth has it.
func _from(at: Vector3, way: Vector3) -> Transform3D:
	var z: Vector3 = way.normalized()
	var x: Vector3 = (Vector3.UP if absf(z.y) < 0.8 else Vector3(0, 0, 1)).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at)


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	var boxes: Array[Array] = [
		["WindowWall", Vector3(-1.7, 0, -3.0), Vector3(5.0, 2.4, -2.8)],
		["DoorWallA", Vector3(-1.7, 0, 0), Vector3(-1.25, 2.4, 0.2)],
		["DoorWallB", Vector3(-0.35, 0, 0), Vector3(5.0, 2.4, 0.2)],
		["EndEntrance", Vector3(-1.7, 0, -3.0), Vector3(-1.5, 2.4, 0.2)],
		["EndOffice", Vector3(4.8, 0, -3.0), Vector3(5.0, 2.4, 0.2)],
		["BetweenA", Vector3(-0.10, 0, -2.8), Vector3(0, 2.4, -1.24)],
		["BetweenB", Vector3(-0.10, 0, -0.28), Vector3(0, 2.4, 0)],
		["Desk", Vector3(0.95, 0, -2.8), Vector3(3.05, 1.2, -2.03)],
		["PrinterCabinet", Vector3(2.96, 0, -0.56), Vector3(3.76, 1.1, 0)],
		["CoffeeCabinet", Vector3(1.30, 0, -0.42), Vector3(2.14, 1.2, 0)],
		["BinderShelf", Vector3(4.48, 0, -1.24), Vector3(4.80, 1.9, -0.28)],
		["WallBox", Vector3(4.59, 1.28, -2.32), Vector3(4.80, 1.75, -1.80)],
		["Heater", Vector3(0.30, 0.1, -0.12), Vector3(1.14, 0.6, 0)],
		["Pegs", Vector3(-1.5, 0, -2.35), Vector3(-1.16, 1.9, -1.15)],
		["SawRight", Vector3(37.4, SAW_FLOOR, -49.4), Vector3(37.6, 2.5, -46.8)],
		["SawLeft", Vector3(34.8, SAW_FLOOR, -49.4), Vector3(35.0, 2.5, -46.8)],
		["SawFrontA", Vector3(34.8, GROUND, -47.0), Vector3(35.25, 2.9, -46.78)],
		["SawFrontB", Vector3(36.35, GROUND, -47.0), Vector3(37.6, 2.9, -46.68)],
		["SawCabinetSolid", Vector3(36.86, SAW_FLOOR, -48.34), Vector3(37.4, 1.65, -47.70)],
		# In the yard: only what is seen there, and as large as it is seen. tests/walk_mill.gd looks for walls that are not.
		["ShedSlabs", Vector3(13.42, -1.2, -21.15), Vector3(14.0, 1.4, -19.9)],
		["ShedTyre", Vector3(13.62, -1.2, -16.25), Vector3(14.0, 0.4, -15.5)],
		["Mailbox", Vector3(-1.7, -1.2, 20.3), Vector3(-1.5, 1.4, 20.5)],
	]
	for entry: Array in boxes:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	_solid(solid, "OwnerChair", Vector3(0.44, 0.9, 0.44), Vector3(1.93, 0.45, -1.60), 0.0)
	# The door of the steel box stands open past square, and nobody is spoken to through it.
	_solid(solid, "WallBoxDoor", Vector3(0.487, 0.42, 0.02), Vector3(4.375, 1.51, -1.73), 21.8)
	_solid(solid, "LogStool", Vector3(0.34, 0.44, 0.34), Vector3(2.58, 0.22, -0.34), 25.0)
	# Thicker on its outside than the leaf is: with the eyes between the jambs one saw through the wall beside them.
	_solid(solid, "EntranceDoor", Vector3(0.87, 2.0, 0.20), Vector3.ZERO, 0.0)
	_yard_solids(solid)
	_ladder_solids(solid)
	_hall_solids(solid)
	_shed_solids(solid)


## What lies and stands in the yard, where make_sawmill_outside.py puts it: [name, x, z, along, across, turned].
func _yard_solids(solid: Node3D) -> void:
	for entry: Array in [["Stack1", -3.6, -15.6, 5.3, 1.45, 4.0], ["Stack2", 3.1, -17.0, 5.0, 1.60, -3.0], ["Stack3", -9.8, -17.2, 5.1, 1.40, 9.0],
			["Stack4", -2.2, -22.8, 5.6, 1.43, 1.0], ["Stack5", 2.6, -26.2, 4.4, 1.41, -5.0], ["Stack6", -9.0, -25.5, 5.3, 1.40, 3.0],
			["Stack7", 30.0, -38.0, 5.2, 1.38, 86.0], ["Stack8", 32.4, -30.0, 5.0, 1.60, 82.0],
			["Firewood1", -6.6, 7.4, 2.9, 1.0, 20.0], ["Firewood2", 8.4, 7.4, 2.7, 1.0, -8.0],
			["Logs1", -4.5, -35.0, 5.3, 4.8, 8.0], ["Logs2", 1.8, -38.5, 3.3, 4.3, 3.0]]:
		_solid(solid, str(entry[0]), Vector3(float(entry[3]), 3.6, float(entry[4])), Vector3(float(entry[1]), 0.4, float(entry[2])), float(entry[5]))
	# The tractor: the big wheels and the cab, the bonnet between the small wheels, and the logs across in the grab.
	var stands := Vector3(11.2, 0.4, -27.4)
	var turn := Basis(Vector3.UP, deg_to_rad(208.0))
	_solid(solid, "TractorBack", Vector3(1.98, 3.6, 1.86), stands + turn * Vector3(0, 0, -0.89), 208.0)
	_solid(solid, "TractorFront", Vector3(1.55, 3.6, 2.0), stands + turn * Vector3(0, 0, 1.0), 208.0)
	_solid(solid, "TractorLogs", Vector3(2.95, 3.6, 1.05), stands + turn * Vector3(0.04, 0, 2.55), 208.0)
	_solid(solid, "Car", Vector3(4.7, 3.0, 1.75), Vector3(-2.9, 0.4, 8.1), 62.0)
	for pole: Array in [["Pole1", 9.2, -8.2, 0.10], ["Pole2", 7.4, -29.0, 0.10], ["Pole3", 6.6, -44.6, 0.10], ["Pipe1A", 24.27, -44.56, 0.07], ["Pipe1B", 25.37, -44.56, 0.07], ["Pipe2A", 24.69, -42.36, 0.07], ["Pipe2B", 25.79, -42.36, 0.07],
			["Birch", 33.0, -22.0, 0.12], ["Sawdust", 25.6, -40.36, 2.6], ["SawdustOld", 26.75, -39.35, 1.3], ["SawdustFront", 24.1, -38.95, 1.0]]:
		var round := CylinderShape3D.new()
		round.radius = float(pole[3])
		round.height = 4.0
		var collider := CollisionShape3D.new()
		collider.shape = round
		collider.position = Vector3(float(pole[1]), 0.6, float(pole[2]))
		_add(solid, collider, str(pole[0]))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN)) as Dictionary
	var line: Array = (plan["fence_west"] as Array) + (plan["fence"] as Array)
	for i: int in line.size() - 1:
		var a := Vector3(float(line[i][0]), 0.6, float(line[i][1]))
		var b := Vector3(float(line[i + 1][0]), 0.6, float(line[i + 1][1]))
		_solid(solid, "Fence%d" % (i + 1), Vector3(a.distance_to(b) + 0.1, 4.0, 0.18), (a + b) * 0.5, rad_to_deg(atan2(-(b.z - a.z), b.x - a.x)))


## Where the feet are when they are not on the ground: [area in x and z, height]. The first one that fits counts.
func _floors() -> Array:
	return [
		[Rect2(-1.70, -3.0, 6.70, 3.26), 0.0],
		[Rect2(-1.45, 0.26, 1.30, 1.02), -0.16],
		[Rect2(-1.475, 1.28, 1.35, 0.55), -0.355],
		[Rect2(34.8, -49.4, 2.80, 2.66), SAW_FLOOR],
		# The landing behind the strips, two steps, and the hall. The corner under the little room is a wall.
		[Rect2(34.98, -50.34, 1.94, 0.94), SAW_FLOOR],
		[Rect2(34.98, -50.65, 1.94, 0.31), -0.17],
		[Rect2(34.98, -50.96, 1.94, 0.31), -0.335],
		[Rect2(8.5, -57.0, 29.1, 10.12), HALL_FLOOR],
		[Rect2(14.0, -22.0, 12.0, 8.0), SHED_FLOOR],
		[Rect2(35.05, -46.75, 1.50, 0.46), GROUND + 0.37],
		[Rect2(34.94, -46.42, 1.66, 0.47), GROUND + 0.19],
	]


## What the cables go round, in the meta that game/cables/cable_math.gd reads.
func _cases() -> void:
	for pair: Array in [["Office/Switch/Model", "switch8"], ["Office/Router/Model", "router5"], ["HalfWay/HalfSwitch/Model", "switch8"],
			["HalfWay/NewSwitch/Model", "switch8"], ["HalfWay/HalfRouter/Model", "router5"], ["SawHouse/SawPc/Model", "tower"]]:
		scene_root.get_node(pair[0] as String).set_meta("cable_case", CASES[pair[1] as String])
	for thing: String in ["Office/OfficePc", "Office/OfficeMonitor", "SawHouse/SawPc", "Office/OfficeKeyboard", "Office/OfficeMouse"]:
		_goes_round(scene_root.get_node(thing) as Node3D)
	for thing: String in ["Office/Printer", "Office/BinderShelf", "Office/Offcuts", "Office/LogStool"]:
		_goes_round(scene_root.get_node(thing) as Node3D)
	# The cupboard and its open door.
	_goes_round(scene_root.get_node("SawHouse/SawCabinet") as Node3D, [AABB(Vector3(-0.31, 0, 0), Vector3(0.62, 0.98, 0.52)), AABB(Vector3(-0.465, 0, 0.52), Vector3(0.160, 0.96, 0.605))])
	scene_root.get_node("SawHouse/SawCabinet").set_meta("cable_open", true)


## Where the fibre is led along the walls, and what is on them that it goes round: see CableMath.fibre_walls. A converter's adapter is
## there as soon as its lead is in a socket. In the saw house the fibre only hangs: over its door there is no wall to lead it on.
func _fibre_walls() -> Array:
	return [
		[AABB(Vector3(-0.05, 0, -2.80), Vector3(4.85, 2.32, 2.80)), 1.90, [
			AABB(Vector3(4.755, 0.930, -2.670), Vector3(0.045, 0.540, 0.180)),  # the fibre company's box
			AABB(Vector3(4.690, 1.660, -2.518), Vector3(0.110, 0.185, 0.113)),  # the tin under the hole
			AABB(Vector3(4.600, 1.280, -2.322), Vector3(0.200, 0.440, 0.502)),  # the box with the switch
			AABB(Vector3(4.150, 1.300, -1.850), Vector3(0.470, 0.420, 0.220)),  # its door, which stands open
			AABB(Vector3(4.712, 0.740, -2.297), Vector3(0.088, 0.090, 0.212)),  # the block with the adapters
			AABB(Vector3(4.756, 1.012, -1.961), Vector3(0.044, 0.069, 0.042)),  # the block's plug
			AABB(Vector3(4.760, 0.963, -1.809), Vector3(0.040, 0.085, 0.218)),  # the converter's socket
			AABB(Vector3(4.781, 1.040, -1.785), Vector3(0.019, 1.070, 0.028)),  # the pipe down to it
			AABB(Vector3(4.712, 0.940, -1.730), Vector3(0.054, 0.082, 0.060)),  # the converter's adapter
			AABB(Vector3(4.486, 0.000, -1.242), Vector3(0.314, 1.862, 0.964)),  # the binders
			AABB(Vector3(4.011, 0.263, -0.040), Vector3(0.218, 0.085, 0.040)),  # the socket by the printer
			AABB(Vector3(4.176, 0.300, -0.020), Vector3(0.030, 1.102, 0.020)),  # the pipe down to it
			AABB(Vector3(4.090, 0.240, -0.090), Vector3(0.060, 0.082, 0.054)),  # the converter's adapter
			AABB(Vector3(3.895, 0.265, -0.058), Vector3(0.070, 0.070, 0.058)),  # the printer's socket
			AABB(Vector3(2.956, 0.000, -0.535), Vector3(0.808, 0.802, 0.517)),  # the printer's table
			AABB(Vector3(3.090, 0.700, -0.477), Vector3(0.520, 0.220, 0.337)),  # the printer
			AABB(Vector3(2.965, 1.432, -0.068), Vector3(0.867, 0.376, 0.068)),  # what the saw found
			AABB(Vector3(3.147, 1.017, -2.800), Vector3(0.658, 0.080, 0.043)),  # the desk's power strip
			AABB(Vector3(3.186, 1.014, -2.800), Vector3(0.104, 0.071, 0.094)),  # its plugs
			AABB(Vector3(3.416, 0.998, -2.800), Vector3(0.052, 0.084, 0.088)),  # the scale's adapter
			AABB(Vector3(3.530, 0.990, -2.800), Vector3(0.056, 0.090, 0.095)),  # the converter's adapter
			AABB(Vector3(2.676, 0.785, -2.725), Vector3(0.369, 0.430, 0.525)),  # the computer
		]],
		[AABB(Vector3(35.00, 0, -49.20), Vector3(2.40, 2.60, 2.20)), 0.0, [
			AABB(Vector3(37.360, 1.113, -47.309), Vector3(0.040, 0.085, 0.218)),  # the converter's socket
			AABB(Vector3(37.379, 1.190, -47.285), Vector3(0.021, 1.070, 0.028)),  # the pipe down to it
			AABB(Vector3(37.312, 1.090, -47.230), Vector3(0.054, 0.082, 0.060)),  # the converter's adapter
		]],
	]


## Flat places a hanging cable can come to rest on: [area in x and z, height].
func _surfaces() -> Array:
	return [
		[Rect2(0.90, -2.80, 2.20, 0.77), DESK],
		[Rect2(2.96, -0.56, 0.80, 0.56), 0.70],
		[Rect2(1.30, -0.42, 0.84, 0.42), 0.84],
		[Rect2(4.60, -2.30, 0.20, 0.48), 1.317],
		[Rect2(13.80, -18.18, 0.20, 0.36), 0.742],
		[Rect2(36.88, -48.33, 0.52, 0.62), 0.050],
	]
