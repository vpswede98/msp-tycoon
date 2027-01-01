extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/barometerboden.tscn: the packing room at Barometerboden in Gävle, January 2009.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_barometerboden.gd
##
## This script is the source of the scene. Change a position here and run it again.
##
## Its one idea: a wall of clocks that all go, and a gap in the middle of it. The tall clock stood there until the computer came.
## A house from the 1890s with walls half a metre thick. The shop in front closed in 1994; this is the room behind it.
##
## In metres, the floor at y = 0. -z is toward the old shop and the street, +z is the yard.
##   The room     x -2.40 .. 2.40   z -2.60 .. 2.30   2.80 high
##   West wall    the deep window, z -1.10 .. 0.10
##   South wall   the door from the yard, x 0.20 .. 1.10. It opens into the room
##   North wall   the clocks, and on the right the way to the shop behind a curtain, x 0.95 .. 1.75
##   East wall    shelves from floor to ceiling, z -2.50 .. 1.40
##   The table    x -1.45 .. -0.55, z -2.08 .. -0.38, and on hinges its last half metre, z -2.58 .. -2.08
## Model scripts that are made for this room use its own numbers: see `r()` in tools/blender/baro_kit.py.

const SCENE := "res://game/places/barometerboden.tscn"
const ENVIRONMENT := "res://game/places/barometerboden_environment.tres"
const RoomScript := preload("res://game/places/barometerboden_room.gd")
const CLOCKS := "res://data/shop_clocks.json"

const LOW := Vector3(-2.40, 0, -2.60)
const HIGH := Vector3(2.40, 2.80, 2.30)
const THICK := 0.55
const LAMP := Color("ffd39a")
const SNOW := Color("d3deea")
const TABLE := Vector3(-1.0, 0, -1.23)
const TOP := 0.94
const HINGE := -2.08
const NORTH_END := -2.577        ## where the leaf ends when it is up. Then come two centimetres, and the wall
const WEST_EDGE := -1.449
const TALL_STANDS := Vector3(-0.93, 0, -2.455)

## Where each clock hangs: [wall, along it, how high the middle of its dial is, how crooked in degrees, which colour of its kind].
## The kinds, and how wrong each of them is, are in data/shop_clocks.json.
const HANGS: Dictionary[String, Array] = {
	"Clock_01": ["N", -0.915, 2.505, 0.0, 0], "Clock_02": ["N", -2.085, 2.075, 0.0, 0], "Clock_03": ["N", -1.655, 2.415, -1.2, 0],
	"Clock_04": ["N", -1.560, 1.945, 0.6, 0], "Clock_05": ["N", -1.300, 2.225, 0.0, 0], "Clock_06": ["N", -1.340, 1.600, 0.0, 0],
	"Clock_07": ["N", -0.410, 2.140, 0.0, 0], "Clock_08": ["N", -0.070, 2.470, 1.0, 1], "Clock_09": ["N", 0.285, 2.180, 0.0, 0],
	"Clock_10": ["N", 0.655, 2.330, -0.8, 1], "Clock_11": ["N", 0.545, 1.720, 0.0, 0], "Clock_12": ["N", 0.725, 1.445, 0.0, 1],
	"Clock_13": ["W", -2.215, 2.260, 0.0, 2], "Clock_14": ["W", -1.850, 2.320, 0.0, 1], "Clock_15": ["W", -1.450, 2.440, 0.0, 2],
	"Clock_16": ["W", -1.520, 1.520, 1.6, 2],
	"Clock_17": ["W", 0.470, 2.120, 0.0, 1], "Clock_18": ["W", 0.925, 2.390, 0.0, 1], "Clock_19": ["W", 0.880, 1.900, -0.5, 3],
	"Clock_20": ["W", 0.775, 1.395, 0.0, 1], "Clock_21": ["W", 1.385, 2.180, 0.0, 1], "Clock_22": ["W", 1.790, 2.400, 0.7, 3],
	"Clock_23": ["S", -2.020, 1.720, 0.0, 0], "Clock_24": ["S", -1.555, 1.720, 0.0, 1], "Clock_25": ["S", 0.655, 2.460, 0.0, 2],
	"Clock_26": ["S", -0.170, 2.115, 0.9, 4], "Clock_27": ["S", -0.590, 2.440, 0.0, 3], "Clock_28": ["S", -1.050, 2.385, -1.4, 4],
	"Clock_29": ["S", -0.560, 1.890, 0.0, 2], "Clock_30": ["E", 0.930, 1.478, 0.0, 2],
}
## How big a kind is for a grey block: [size, where its middle is from the middle of the dial].
const KINDS: Dictionary[String, Array] = {
	"station": [Vector3(0.40, 0.40, 0.10), Vector3(0, 0, 0.05)], "regulator": [Vector3(0.34, 1.12, 0.17), Vector3(0, -0.27, 0.085)],
	"cuckoo": [Vector3(0.32, 0.46, 0.18), Vector3(0, 0.05, 0.09)], "enamel": [Vector3(0.21, 0.24, 0.055), Vector3(0, 0, 0.027)],
	"ship": [Vector3(0.20, 0.20, 0.08), Vector3(0, 0, 0.04)], "electric": [Vector3(0.27, 0.27, 0.05), Vector3(0, 0, 0.025)],
	"weights": [Vector3(0.19, 0.27, 0.12), Vector3(0, 0.02, 0.06)], "mantel": [Vector3(0.40, 0.23, 0.13), Vector3(0, -0.01, 0)],
	"drop": [Vector3(0.30, 0.46, 0.10), Vector3(0, -0.08, 0.05)], "tall": [Vector3(0.44, 2.14, 0.27), Vector3(0, 1.07, 0)],
}
## The barometers agree with each other. The hygrometer over the coffee agrees with nobody. [model, wall, along it, height, crooked]
const GLASSES: Dictionary[String, Array] = {
	"Barometer_1": ["baro_banjo", "N", 0.015, 1.765, 0.0], "Barometer_2": ["baro_aneroid", "N", -0.585, 1.500, 0.0], "Barometer_3": ["baro_aneroid", "W", -1.480, 1.960, 0.0],
	"Barometer_4": ["baro_carved", "W", 1.820, 1.905, 0.0], "Barometer_5": ["baro_banjo", "W", 1.420, 1.440, 0.0], "Barometer_6": ["baro_carved", "S", -1.050, 1.905, 0.0],
	"Barometer_7": ["baro_aneroid", "S", -0.225, 1.590, 0.0], "Barometer_8": ["baro_aneroid", "W", 0.240, 1.620, 0.0], "Hygrometer": ["baro_hygrometer", "S", -2.170, 2.180, 1.5],
}
const GLASS_SIZES: Dictionary[String, Vector3] = {
	"baro_banjo": Vector3(0.20, 0.72, 0.05), "baro_aneroid": Vector3(0.17, 0.17, 0.05), "baro_carved": Vector3(0.25, 0.30, 0.06), "baro_hygrometer": Vector3(0.13, 0.13, 0.03),
}
const FURNITURE: Dictionary[String, Array] = {
	"Table": ["Table", "WoodWool"], "Things": ["Cupboard", "Parcels", "Stool", "Radiator", "Coat"], "Shelves": ["Shelves"], "TallClock": ["Behind"],
}

var _solids: Array[Array] = []
var _see_stop: PackedStringArray = PackedStringArray()


func _init() -> void:
	_begin("Barometerboden")
	scene_root.set_script(RoomScript)
	for group: String in ["House", "Outside", "Doors", "Clocks", "Barometers", "Table", "Net", "Computer", "Shelves", "Things", "TallClock", "Lights", "Places"]:
		_group(group)
	_house()
	_outside()
	_clocks()
	_table()
	_things()
	_net()
	_computer()
	_shelves()
	_tall_clock()
	_lights()
	_environment()
	_places()
	_finds()
	_collision()
	_shades()
	_for_cables()
	for group: String in ["Doors", "Clocks", "Barometers", "Table", "Net", "Computer", "Shelves", "Things", "TallClock"]:
		for thing: Node in _in(group).get_children():
			_quiet(thing)
	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_BAROMETERBODEN result=%d nodes=%d grey=%s" % [result, _count(scene_root), ",".join(_missing)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# The house

func _wall(wall_name: String, low: Vector3, high: Vector3, material: Material, hole: Array = []) -> void:
	var house: Node3D = _in("House")
	var along_x: bool = high.x - low.x > high.z - low.z
	var from: float = low.x if along_x else low.z
	var to: float = high.x if along_x else high.z
	var piece := func(a: float, b: float, y0: float, y1: float) -> void:
		if b - a < 0.001 or y1 - y0 < 0.001:
			return
		var p := Vector3(a, y0, low.z) if along_x else Vector3(low.x, y0, a)
		var q := Vector3(b, y1, high.z) if along_x else Vector3(high.x, y1, b)
		var part: String = "%s%d" % [wall_name, house.get_child_count()]
		_span(house, part, p, q, material)
		_solids.append([part, p, q])
		_see_stop.append(part)
	if hole.is_empty():
		piece.call(from, to, low.y, high.y)
		return
	piece.call(from, float(hole[0]), low.y, high.y)
	piece.call(float(hole[0]), float(hole[1]), low.y, float(hole[2]))
	piece.call(float(hole[0]), float(hole[1]), float(hole[3]), high.y)
	piece.call(float(hole[1]), to, low.y, high.y)


func _house() -> void:
	var house: Node3D = _in("House")
	var wall: Material = _material("BaroWall")
	_span(house, "Floor", Vector3(LOW.x - 0.05, -0.2, LOW.z - 0.15), Vector3(HIGH.x + 0.05, 0, HIGH.z + 0.14), _material("BaroFloor"))
	_span(house, "Ceiling", Vector3(LOW.x - 0.1, HIGH.y, LOW.z - 0.1), Vector3(HIGH.x + 0.1, HIGH.y + 0.2, HIGH.z + 0.1), _material("BaroCeiling"))
	_wall("North", Vector3(LOW.x, 0, LOW.z - 0.15), Vector3(HIGH.x, HIGH.y, LOW.z), wall, [0.95, 1.75, 0.0, 2.46])
	_wall("West", Vector3(LOW.x - THICK, 0, LOW.z - 0.15), Vector3(LOW.x, HIGH.y, HIGH.z), wall, [-1.10, 0.10, 0.82, 2.24])
	_wall("South", Vector3(LOW.x - THICK, 0, HIGH.z), Vector3(HIGH.x + 0.15, HIGH.y, HIGH.z + THICK), wall, [0.20, 1.10, 0.0, 2.06])
	_wall("East", Vector3(HIGH.x, 0, LOW.z - 0.15), Vector3(HIGH.x + 0.15, HIGH.y, HIGH.z), wall)
	_thing(house, "baro_trim", "Trim", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(house, "baro_window", "Window", Vector3(LOW.x, 0.82, -0.50), 90.0, Vector3(1.2, 0.04, 0.42), Vector3(0, 0, -0.21))
	_thing(house, "baro_curtain", "Curtain", Vector3(1.35, 0, LOW.z), 0.0, Vector3(0.84, 2.0, 0.05), Vector3(0, 1.0, 0.03))
	_thing(house, "baro_sign", "Sign", Vector3(1.35, 2.265, LOW.z - 0.075), 0.0, Vector3(0.74, 0.08, 0.004), Vector3.ZERO)
	_solids.append(["Curtain", Vector3(0.95, 0, LOW.z - 0.1), Vector3(1.75, 2.46, LOW.z)])
	_see_stop.append("Curtain")
	# The old shop, as far as one sees it over the curtain: a ceiling, and a window to the street with brown paper over it.
	_span(house, "ShopCeiling", Vector3(0.2, 2.75, -5.4), Vector3(2.5, 2.85, LOW.z - 0.15), _material("BaroCeiling"))
	_span(house, "ShopSideA", Vector3(0.1, 0, -5.4), Vector3(0.2, 2.8, LOW.z - 0.15), wall)
	_span(house, "ShopSideB", Vector3(2.5, 0, -5.4), Vector3(2.6, 2.8, LOW.z - 0.15), wall)
	_span(house, "ShopWindow", Vector3(0.1, 0, -5.5), Vector3(2.6, 2.8, -5.4), _plain(Color("8f7a58"), 0.9, 0.55))
	# The door from the yard. Its front looks out, and it opens into the room.
	var holder := Node3D.new()
	holder.position = Vector3(1.10, 0, HIGH.z + 0.045)
	_add(_in("Doors"), holder, "yard")
	_thing(holder, "baro_door", "Leaf", Vector3.ZERO, 0.0, Vector3(0.86, 2.0, 0.045), Vector3(-0.45, 1.02, 0))
	holder.set_meta("hand", "R")
	holder.set_meta("wide", 0.90)
	_wide_door(_spot(holder, "UseDoor", "door", "yard", Vector3(-0.45, 1.05, -0.02), 0.4, 1.9), Vector2(0.34, 0.92))
	_thing(_in("Doors"), "baro_door_bell", "DoorBell", Vector3(0.62, 2.115, HIGH.z), 180.0, Vector3(0.05, 0.14, 0.16), Vector3(0, 0.05, 0.08))


func _outside() -> void:
	var outside: Node3D = _in("Outside")
	if ResourceLoader.exists(MODELS + "baro_outside.glb"):
		var around: Node3D = _place(outside, "baro_outside", "Yard", Vector3.ZERO)
		scene_root.set_editable_instance(around, true)
		for part: Node in around.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_missing.append("baro_outside")
	# What the window gets back from the snow.
	_box(outside, "Bounce", Vector3(24.0, 0.2, 24.0), Vector3(0, -0.42, 0), _plain(Color("c3cfdb"), 0.95))


# ---------------------------------------------------------------------------
# The clocks

## A place on a wall, with +z out of it.
func _on_wall(wall: String, along: float, high: float, crooked: float = 0.0) -> Transform3D:
	var yaw: float = {"N": 0.0, "W": 90.0, "S": 180.0, "E": -90.0}[wall]
	var at: Vector3 = {"N": Vector3(along, high, LOW.z), "W": Vector3(LOW.x, high, along), "S": Vector3(along, high, HIGH.z), "E": Vector3(2.13, high, along)}[wall]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(crooked)), at)


func _clocks() -> void:
	var here: Node3D = _in("Clocks")
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLOCKS))
	for entry: Dictionary in told["clocks"]:
		var id: String = entry["id"]
		if not HANGS.has(id):
			continue
		var place: Array = HANGS[id]
		var kind: String = entry["kind"]
		var clock := Node3D.new()
		clock.transform = _on_wall(place[0] as String, float(place[1]), float(place[2]), float(place[3]))
		if kind == "mantel" and place[0] == "S":
			clock.position.z = HIGH.z - 0.105       # on its shelf
		_add(here, clock, id)
		clock.set_meta("kind", kind)
		clock.set_meta("tone", int(place[4]))
		_thing(clock, "baro_clock_" + kind, "Model", Vector3.ZERO, 0.0, KINDS[kind][0] as Vector3, KINDS[kind][1] as Vector3)
	for glass: String in GLASSES:
		var place: Array = GLASSES[glass]
		var size: Vector3 = GLASS_SIZES[place[0]]
		var hung: Node3D = _thing(_in("Barometers"), place[0] as String, glass, Vector3.ZERO, 0.0, size, Vector3(0, 0, size.z * 0.5))
		hung.transform = _on_wall(place[1] as String, float(place[2]), float(place[3]), float(place[4]))
	_thing(here, "baro_shelf_mantel", "Shelf", Vector3(-1.79, 1.60, HIGH.z), 180.0, Vector3(0.98, 0.025, 0.19), Vector3(0, -0.0125, 0.095))


# ---------------------------------------------------------------------------
# The table, and what is on it

func _table() -> void:
	var here: Node3D = _in("Table")
	_thing(here, "baro_table", "Table", TABLE, 0.0, Vector3(0.90, 0.05, 1.70), Vector3(0, TOP - 0.025, 0))
	var leaf := Node3D.new()
	# It turns round the lower edge of the boards, so that it hangs free of the table's end.
	leaf.position = Vector3(TABLE.x, TOP - 0.045, HINGE)
	_add(here, leaf, "Leaf")
	_thing(leaf, "baro_table_leaf", "Model", Vector3(0, 0.025, 0), 0.0, Vector3(0.90, 0.04, 0.50), Vector3(0, 0, -0.25))
	_thing(here, "baro_paper_roll", "PaperRoll", Vector3(-1.265, TOP, -1.50), 90.0, Vector3(0.84, 0.19, 0.24))
	_thing(here, "baro_string", "String", Vector3(-1.13, TOP, -0.985), 24.0, Vector3(0.13, 0.17, 0.13))
	_thing(here, "baro_scales", "Scales", Vector3(-1.25, TOP, -1.995), 78.0, Vector3(0.22, 0.30, 0.26))
	_thing(here, "baro_packing", "Packing", Vector3(-0.83, TOP, -1.36), 86.0, Vector3(0.38, 0.22, 0.30))
	_thing(here, "baro_bench_things", "Bench", Vector3(TABLE.x, TOP, TABLE.z), 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(here, "baro_stamp_pad", "StampPad", Vector3(-0.665, TOP, -0.955), 74.0, Vector3(0.12, 0.02, 0.085))
	_thing(here, "baro_stamp", "Stamp", Vector3(-0.675, TOP + 0.017, -0.950), 60.0, Vector3(0.07, 0.10, 0.03))
	_device(here, "baro_printer", "Printer", "bb_printer", PackedStringArray(["eth0"]), Vector3(-1.02, TOP, -0.615), 90.0, Vector3(0, 0.40, 0))
	_thing(here, "baro_wood_wool", "WoodWool", Vector3(-1.10, 0, -0.085), 4.0, Vector3(0.56, 0.42, 0.38))


## A lead that comes along a table and goes over its north end: over the edge and not through it.
func _over(x: float, radius: float) -> Array:
	return [Vector3(x, TOP + radius + 0.003, NORTH_END + 0.020), Vector3(x, TOP + radius + 0.003, NORTH_END), Vector3(x, TOP - 0.004, NORTH_END - radius - 0.006), Vector3(x, TOP - 0.050, NORTH_END - radius - 0.007)]


## The same, coming up.
func _back_over(x: float, radius: float) -> Array:
	var down: Array = _over(x, radius)
	down.reverse()
	return down


## A lead that comes out at the back of the printer, goes over the edge toward the window and along under it in its clips.
## The one that comes second goes in under the first.
func _along_edge(z: float, high: float, radius: float, under: bool = false) -> Array:
	return [Vector3(WEST_EDGE + 0.030, TOP + radius + 0.003, z), Vector3(WEST_EDGE, TOP + radius + 0.003, z - 0.004), Vector3(WEST_EDGE - radius - 0.006, TOP - 0.006, z - 0.012), Vector3(WEST_EDGE - radius - 0.005, TOP - 0.045, z - 0.030),
			Vector3(-1.4400 if under else -1.4380, high - (0.004 if under else -0.004), z - 0.080), Vector3(-1.4245, high, z - 0.150), Vector3(-1.4228, high, z - 0.260), Vector3(-1.4228, high, -1.26), Vector3(-1.4228, high, -1.52), Vector3(-1.4228, high, -1.84),
			Vector3(-1.4310, high, -1.965), Vector3(-1.4560, high, -2.060), Vector3(-1.4590, high - 0.004, -2.150)]


func _patch(parent: Node, lead_name: String, a: Node3D, a_port: String, via: Array, b: Node3D, b_port: String, colour: Color) -> void:
	var ends: Array[Transform3D] = []
	for end: Array in [[a, a_port], [b, b_port]]:
		var seat: Transform3D = _marker(end[0] as Node3D, "Port_" + (end[1] as String))
		if (seat.affine_inverse() * _marker(end[0] as Node3D, "Tab_" + (end[1] as String)).origin).y < 0.0:
			seat.basis = seat.basis * Basis(Vector3.BACK, PI)
		ends.append(_put_plug(parent, "rj45_plug", "%sPlug%d" % [lead_name, ends.size() + 1], seat))
	_lead(parent, lead_name, ends[0], via, ends[1], 0.0026, colour, 0.0, 0.020)


## What the world comes in by. It stays when the computer goes: the printer needs it, and so does the telephone.
func _net() -> void:
	var here: Node3D = _in("Net")
	var router: Node3D = _device(here, "baro_router", "Router", "bb_box", PackedStringArray(ROUTER_PORTS), Vector3(-0.330, 0.190, -2.514), 0.0, Vector3(0, 0.22, 0.05))
	_thing(here, "baro_net_shelf", "RouterShelf", Vector3(-0.330, 0.190, LOW.z), 0.0, Vector3(0.23, 0.018, 0.11), Vector3(0, -0.009, 0.077))
	var jack: Node3D = _thing(here, "baro_tele_jack", "PhoneJack", Vector3(-0.115, 0.335, LOW.z), 0.0, Vector3(0.066, 0.066, 0.05), Vector3(0, 0, 0.025))
	var by_router: Node3D = _place(here, "sipp_mains", "MainsRouter", Vector3(-0.475, 0.400, LOW.z), 0.0)
	var by_table: Node3D = _place(here, "sipp_mains", "MainsTable", Vector3(-1.340, 0.520, LOW.z), 0.0)
	var by_window: Node3D = _place(here, "sipp_mains", "MainsWindow", Vector3(LOW.x, 0.330, -1.300), 90.0)
	var by_coffee: Node3D = _place(here, "sipp_mains", "MainsCoffee", Vector3(-1.660, 1.140, HIGH.z), 180.0)
	if not _has(router, "Port_01"):
		return
	# The telephone line, down from the jack and up again in front of the shelf.
	var line_out: Transform3D = _marker(jack, "Cable_Line")
	var line_in: Transform3D = _put_plug(here, "baro_line_plug", "LinePlug", _marker(router, "Port_01"))
	_lead(here, "PhoneLine", line_out, [Vector3(-0.119, 0.225, -2.545), Vector3(-0.150, 0.120, -2.485), Vector3(-0.235, 0.085, -2.425), Vector3(-0.325, 0.120, -2.400)], line_in, 0.0019, Color("b9b2a0"), 0.0, 0.014)
	var small: Transform3D = _downward(_put_plug(here, "power_adapter_a", "RouterAdapter", _marker(by_router, "Socket_1")))
	var feed: Vector3 = _marker(router, "Cable_Power").origin
	_lead(here, "RouterPower", small, [Vector3(-0.496, 0.300, -2.560), Vector3(-0.478, 0.225, -2.480), Vector3(-0.440, 0.180, -2.430), Vector3(-0.408, 0.186, -2.425)], Transform3D(Basis.IDENTITY, feed), 0.0019, LEAD_BLACK, 0.0, 0.010)
	# The printer's own.
	var printer: Node3D = _in("Table").get_node("Printer") as Node3D
	var ink_in: Transform3D = _put_plug(here, "iec_plug", "PowerInPrinter", _marker(printer, "Cable_Power"))
	var ink_plug: Transform3D = _downward(_put_plug(here, "power_plug", "PrinterMains", _marker(by_table, "Socket_1")))
	_lead(here, "PrinterPower", ink_in, [Vector3(-1.290, TOP + 0.030, -0.738), Vector3(-1.360, TOP + 0.010, -0.746)] + _along_edge(-0.752, 0.8545, 0.0032, true)
			+ [Vector3(-1.470, 0.770, -2.240), Vector3(-1.474, 0.600, -2.380), Vector3(-1.440, 0.462, -2.510), Vector3(-1.392, 0.425, -2.566)], ink_plug, 0.0032, LEAD_BLACK, 0.0, 0.012)
	# The radiator under the window, and the coffee.
	var warm_plug: Transform3D = _downward(_put_plug(here, "power_plug", "RadiatorMains", _marker(by_window, "Socket_2")))
	var warm: Transform3D = _marker(_in("Things").get_node("Radiator") as Node3D, "Cable_Power")
	_lead(here, "RadiatorLead", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), warm.origin), [Vector3(-2.350, 0.085, -0.875), Vector3(-2.355, 0.030, -0.960), Vector3(-2.358, 0.0045, -1.080), Vector3(-2.360, 0.030, -1.240), Vector3(-2.368, 0.110, -1.315)], warm_plug, 0.0034, Color("6b665c"), 0.0, 0.014)
	var brew_plug: Transform3D = _downward(_put_plug(here, "power_plug", "CoffeeMains", _marker(by_coffee, "Socket_2")))
	var brew: Transform3D = _marker(_in("Things").get_node("CoffeeMaker") as Node3D, "Cable_Out")
	_lead(here, "CoffeeLead", _backward(brew) if brew.basis.z.z < 0.0 else brew, [Vector3(-1.975, 0.868, 2.268), Vector3(-1.900, 0.872, 2.272), Vector3(-1.790, 0.905, 2.256), Vector3(-1.718, 0.985, 2.246), Vector3(-1.698, 1.050, 2.250)], brew_plug, 0.0030, LEAD_BLACK, 0.0, 0.010)


## All of it goes when the computer goes.
func _computer() -> void:
	var here: Node3D = _in("Computer")
	var tower: Node3D = _device(here, "baro_tower", "Tower", "bb_pc", PackedStringArray(["eth0"]), Vector3(-0.92, 0.0, -2.33), -90.0, Vector3(0, 0.62, 0))
	_thing(here, "baro_carton_front", "Carton", Vector3(-1.318, 0, -2.31), 86.0, Vector3(0.36, 0.40, 0.23))
	var screen: Node3D = _monitor(here, "crt_monitor", "Screen", "bb_pc", Vector2i(1024, 768), Vector3(-1.13, TOP, -2.345), 84.0)
	var keyboard: Node3D = _place(here, "keyboard", "Keyboard", Vector3(-0.690, TOP, -2.315), 88.0)
	# He is right-handed, but there is no room on that side.
	var mouse: Node3D = _place(here, "mouse", "Mouse", Vector3(-0.698, TOP, -2.062), 98.0)
	var router: Node3D = _in("Net").get_node("Router") as Node3D
	var printer: Node3D = _in("Table").get_node("Printer") as Node3D
	var mains: Node3D = _in("Net").get_node("MainsTable") as Node3D
	if not _has(tower, "Port_01") or not _has(router, "Port_02"):
		return
	var strip: Node3D = _place(here, "power_strip", "Strip", Vector3(-1.020, 0.300, LOW.z), 0.0)
	var east := Vector3.RIGHT
	var video: Transform3D = _plug_at(here, screen, "Cable_Vga", "VgaInScreen")
	var video_in: Transform3D = _plug_at(here, tower, "Cable_Vga", "VgaInPc")
	_lead(here, "VgaCable", video, [Vector3(-1.402, TOP + 0.066, -2.346), Vector3(-1.398, TOP + 0.010, -2.430)] + _over(-1.392, 0.0035) + [Vector3(-1.370, 0.775, -2.586), Vector3(-1.250, 0.735, -2.586), Vector3(-0.950, 0.705, -2.566), Vector3(-0.760, 0.665, -2.548), Vector3(-0.655, 0.550, -2.530), Vector3(-0.610, 0.400, -2.490), Vector3(-0.606, 0.270, -2.445)],
			video_in, 0.0035, LEAD_BLACK, 0.0)
	var keys: Transform3D = _backward(_marker(keyboard, "Cable_Out"))
	var keys_in: Transform3D = _plug_at(here, tower, "Cable_Kbd", "KeysInPc")
	_lead(here, "KeyboardCable", keys, [Vector3(-0.806, TOP + 0.004, -2.350), Vector3(-0.800, TOP + 0.004, -2.460)] + _over(-0.790, 0.0022) + [Vector3(-0.745, 0.640, -2.586), Vector3(-0.676, 0.460, -2.548), keys_in.origin + east * 0.040 + Vector3(0, 0.036, -0.030)],
			keys_in, 0.0022, LEAD_BEIGE, 0.0, 0.012)
	var tail: Transform3D = _backward(_marker(mouse, "Cable_Out"))
	var tail_in: Transform3D = _plug_at(here, tower, "Cable_Mouse", "MouseInPc")
	_lead(here, "MouseCable", tail, [Vector3(-0.800, TOP + 0.004, -2.092), Vector3(-0.836, TOP + 0.004, -2.190), Vector3(-0.826, TOP + 0.004, -2.460)] + _over(-0.822, 0.0018) + [Vector3(-0.795, 0.580, -2.586), Vector3(-0.700, 0.420, -2.530), tail_in.origin + east * 0.040 + Vector3(0.004, 0.008, -0.040)],
			tail_in, 0.0018, LEAD_BEIGE, 0.0, 0.010)
	# From the printer, the long way round.
	var paper: Transform3D = _plug_at(here, printer, "Cable_Printer", "PrinterEnd")
	var paper_in: Transform3D = _plug_at(here, tower, "Cable_Printer", "PrinterInPc")
	_lead(here, "PrinterCable", paper, [Vector3(-1.300, TOP + 0.026, -0.602), Vector3(-1.370, TOP + 0.010, -0.612)] + _along_edge(-0.622, 0.8690, 0.0032)
			+ [Vector3(-1.462, 0.852, -2.400), Vector3(-1.450, 0.838, -2.520), Vector3(-1.395, 0.826, -2.550), Vector3(-1.200, 0.815, -2.552), Vector3(-0.950, 0.812, -2.552), Vector3(-0.700, 0.800, -2.545), Vector3(-0.590, 0.680, -2.520), Vector3(-0.560, 0.450, -2.465), Vector3(-0.580, 0.310, -2.410)], paper_in, 0.0032, Color("55564f"), 0.0, 0.018)
	# The strip has its own two plugs, and its own lead to the wall.
	var strip_plug: Transform3D = _downward(_put_plug(here, "power_plug_brown", "StripMains", _marker(mains, "Socket_2")))
	var strip_in: Transform3D = _marker(strip, "Cable_In")
	strip_in.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_lead(here, "StripLead", strip_in, [Vector3(-1.224, 0.392, -2.576), Vector3(-1.262, 0.408, -2.570), Vector3(-1.296, 0.428, -2.572)], strip_plug, 0.0034, Color("4a3426"), 0.0, 0.010)
	var pc_plug: Transform3D = _marker(strip, "Cable_1")
	var pc_in: Transform3D = _plug_at(here, tower, "Cable_Power", "PowerInPc")
	_lead(here, "PcPower", pc_plug, [Vector3(-1.166, 0.225, -2.480), Vector3(-1.110, 0.115, -2.498), Vector3(-0.980, 0.070, -2.510), Vector3(-0.720, 0.075, -2.505), Vector3(-0.610, 0.085, -2.450), Vector3(-0.552, 0.145, -2.365), Vector3(-0.568, 0.300, -2.300)], pc_in, 0.0034, LEAD_BLACK, 0.0)
	var screen_in: Transform3D = _plug_at(here, screen, "Cable_Power", "PowerInScreen")
	_lead(here, "ScreenPower", _downward(_marker(strip, "Cable_2")), [Vector3(-1.100, 0.205, -2.540), Vector3(-1.052, 0.215, -2.528), Vector3(-1.034, 0.330, -2.530), Vector3(-1.075, 0.520, -2.570), Vector3(-1.200, 0.640, -2.586), Vector3(-1.340, 0.660, -2.586), Vector3(-1.415, 0.740, -2.587)]
			+ _back_over(-1.430, 0.0032) + [Vector3(-1.432, TOP + 0.012, -2.505), Vector3(-1.430, TOP + 0.090, -2.440)], screen_in, 0.0032, LEAD_BLACK, 0.0, 0.012)
	# The one that matters.
	var from: Vector3 = _marker(tower, "Port_01").origin
	var to: Vector3 = _marker(router, "Port_02").origin
	_patch(here, "PcToRouter", tower, "01", [from + Vector3(0.080, -0.030, 0.004), Vector3(-0.570, 0.020, -2.335), Vector3(-0.500, 0.0036, -2.290), Vector3(-0.400, 0.0036, -2.268), Vector3(-0.338, 0.040, -2.300), to + Vector3(0.002, -0.050, 0.095)],
			router, "02", Color("c9a227"))
	var clean := QuadMesh.new()
	clean.orientation = PlaneMesh.FACE_Y
	clean.size = Vector2(0.470, 0.214)
	clean.material = _material("BaroClean")
	var square := MeshInstance3D.new()
	square.mesh = clean
	square.position = Vector3(-0.92, 0.0012, -2.33)
	square.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	square.visible = false
	_add(_in("Table"), square, "CleanSquare")


func _shelves() -> void:
	var here: Node3D = _in("Shelves")
	_thing(here, "baro_shelves", "Shelves", Vector3.ZERO, 0.0, Vector3(0.40, 2.70, 3.90), Vector3(2.20, 1.35, -0.55))
	_thing(here, "baro_cartons", "Cartons", Vector3.ZERO, 0.0, Vector3(0.01, 0.01, 0.01))
	_thing(here, "baro_shelf_list", "ShelfList", Vector3(1.985, 1.44, -0.16), -90.0, Vector3(0.23, 0.32, 0.012), Vector3(0, 0, 0.006))


func _things() -> void:
	var here: Node3D = _in("Things")
	_thing(here, "baro_cupboard", "Cupboard", Vector3(-1.80, 0, 2.085), 180.0, Vector3(0.84, 0.86, 0.42))
	_place(here, "coffee_maker", "CoffeeMaker", Vector3(-2.02, 0.86, 2.10), 172.0)
	_thing(here, "baro_cups", "Cups", Vector3(-1.62, 0.86, 2.03), 180.0, Vector3(0.24, 0.09, 0.10))
	_thing(here, "baro_parcels", "Parcels", Vector3(-0.42, 0, 2.06), 180.0, Vector3(0.62, 0.62, 0.40))
	_thing(here, "baro_stool", "Stool", Vector3(0.10, 0, -2.02), -60.0, Vector3(0.34, 0.60, 0.34))
	_thing(here, "baro_radiator", "Radiator", Vector3(LOW.x, 0, -0.50), 90.0, Vector3(0.92, 0.46, 0.09), Vector3(0, 0.38, 0.06))
	_thing(here, "baro_calendar", "Calendar", Vector3(LOW.x, 1.50, -2.17), 90.0, Vector3(0.24, 0.36, 0.01), Vector3(0, 0, 0.005))
	_thing(here, "baro_coat", "Coat", Vector3(LOW.x, 1.62, 2.10), 90.0, Vector3(0.34, 1.0, 0.16), Vector3(0, -0.45, 0.08))
	_thing(here, "baro_keys", "Keys", Vector3(-2.60, 1.52, 0.10), 180.0, Vector3(0.24, 0.30, 0.02), Vector3(0, 0, 0.01))
	_thing(here, "baro_barograph", "Barograph", Vector3(-2.575, 0.835, -0.78), 82.0, Vector3(0.30, 0.17, 0.15))
	_thing(here, "baro_mat", "Mat", Vector3(0.63, 0, 1.96), 3.0, Vector3(0.72, 0.012, 0.44))


func _tall_clock() -> void:
	var here: Node3D = _in("TallClock")
	var behind: Node3D = _thing(here, "baro_tall_cloth", "Behind", Vector3(1.70, 0, 2.005), 188.0, Vector3(0.48, 2.10, 0.32), Vector3.INF, Vector3(0, 0, 0))
	behind.rotation_degrees.x = -5.0
	var stands := Node3D.new()
	stands.position = TALL_STANDS
	_add(here, stands, "Clock_31")
	stands.set_meta("kind", "tall")
	stands.set_meta("tone", 0)
	_thing(stands, "baro_clock_tall", "Model", Vector3.ZERO, 0.0, KINDS["tall"][0] as Vector3, KINDS["tall"][1] as Vector3)
	stands.visible = false


# ---------------------------------------------------------------------------
# Light

func _area(light_name: String, at: Vector3, yaw: float, tip: float, size: Vector2, energy: float, reach: float, shadow: bool) -> AreaLight3D:
	var light := AreaLight3D.new()
	light.area_size = size
	light.area_range = reach
	light.area_attenuation = 1.0
	light.area_normalize_energy = true
	light.light_color = SNOW
	light.light_energy = energy
	light.light_specular = 0.25
	light.shadow_enabled = shadow
	light.shadow_blur = 1.6
	light.position = at
	light.rotation_degrees = Vector3(tip, yaw, 0)   # it shines along its own -z
	_add(_in("Lights"), light, light_name)
	return light


func _lights() -> void:
	var lights: Node3D = _in("Lights")
	_thing(lights, "baro_lamp", "Lamp", Vector3(-1.0, HIGH.y, -1.18), 0.0, Vector3(0.34, 0.20, 0.34), Vector3(0, -1.10, 0))
	var cone := SpotLight3D.new()
	cone.light_color = LAMP
	cone.light_energy = 2.9
	cone.spot_range = 3.4
	cone.spot_angle = 64.0
	cone.spot_attenuation = 0.5
	cone.spot_angle_attenuation = 0.55
	cone.light_size = 0.0
	cone.shadow_enabled = true
	cone.shadow_blur = 1.5
	cone.position = Vector3(-1.0, 1.665, -1.18)
	cone.rotation_degrees = Vector3(-90, 0, 0)
	_add(lights, cone, "TableLight")
	# What the paper on the table throws back up.
	var back: OmniLight3D = _omni("TableBack", Vector3(-1.0, 1.42, -1.18), Color("ffcb8e"), 0.46, 3.6, false, 0.0)
	back.light_specular = 0.0
	# All the daylight there is.
	_area("DayWindow", Vector3(LOW.x + 0.02, 1.55, -0.50), -90.0, -4.0, Vector2(1.06, 1.24), 8.5, 6.5, true)
	_area("DayDoor", Vector3(0.65, 1.15, HIGH.z + 0.10), 0.0, -4.0, Vector2(0.8, 1.7), 4.5, 4.5, false)
	var probe := ReflectionProbe.new()
	probe.position = (LOW + HIGH) * 0.5
	probe.size = HIGH - LOW + Vector3(0.12, 0.12, 0.12)
	probe.origin_offset = Vector3(0.45, 0.15, 0.35)
	probe.box_projection = true
	probe.blend_distance = 0.05
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_add(lights, probe, "Reflections")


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
	env.ambient_light_energy = 0.16
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 0.5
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
	env.glow_hdr_threshold = 2.6
	# No fog indoors. The presets switch it on all the same: then it is as good as none.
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
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(0.62, 0, 4.30, 0.0),              # in the yard, with the door before one
		"PlayerInside": _at(0.55, 0, 1.45, 12.0),
		"StandSixten": _at(-0.28, 0, -1.24, -90.0),           # at the table, his back to the shelves
		"StandSixtenPrinter": _at(-0.18, 0, -0.66, -96.0),
		"StandSixtenDoor": _at(-0.05, 0, 0.95, 38.0),
		"StandSixtenEnd": _at(-0.10, 0, -1.62, -132.0),       # before the tall clock, when it stands
		"SeatSixten": _at(0.10, 0, -2.02, -60.0),             # on the stool, its seat 0.56 high. He sees the printer and the screen
		"StandHelper": _at(0.42, 0, -1.55, -118.0),
		"StandUnderTable": _at(-0.34, 0, -1.84, -118.0),      # who has the computer to do with, on their knees
		"StandRouter": _at(-0.30, 0, -1.95, 180.0),
		"StandPrinter": _at(-0.25, 0, -0.45, -105.0),
		"StandHelperShelves": _at(1.45, 0, 0.35, 82.0),
	}
	# Where things are put, and what lies there faces +z.
	marks["PutUnderTable"] = _at(TALL_STANDS.x + 0.02, 0, -2.33, -90.0)
	marks["PutTallClock"] = _at(TALL_STANDS.x, 0, TALL_STANDS.z)
	marks["PutParcel"] = _at(-0.78, TOP, -1.36, 86.0)          # on the table before him, where he packs
	marks["PutDoneParcel"] = _at(-0.40, 0.52, 2.06, 180.0)     # on top of those that wait for the van
	marks["PutLaptop"] = _at(-0.72, TOP, -1.86, 84.0)
	marks["PutDrive"] = _at(-0.76, TOP, -1.98, 100.0)
	marks["PutNoteByRouter"] = _at(-0.20, 0.52, LOW.z + 0.004)
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = marks["PlayerStart"]
	_add(scene_root, start, "Start")


## What can be pointed at. What each of them says or does is the play's.
func _finds() -> void:
	var finds := Node3D.new()
	_add(_in("Places"), finds, "Finds")
	for entry: Array in [
		["ReadCalendar", "look", "b_calendar", Vector3(LOW.x + 0.02, 1.50, -2.17), 0.16, 2.2], ["ReadShelfList", "look", "b_shelf_list", Vector3(1.965, 1.44, -0.16), 0.15, 1.9],
		["ReadPrinterSheet", "look", "b_sheet", Vector3(-0.80, 1.06, -0.615), 0.12, 1.8], ["LookPrinterBell", "look", "b_printer_bell", Vector3(-0.885, 1.075, -0.705), 0.05, 1.6],
		["LookParcels", "look", "b_parcels", Vector3(-0.42, 0.34, 1.98), 0.26, 2.0], ["LookPacking", "look", "b_packing", Vector3(-0.83, TOP + 0.10, -1.36), 0.16, 1.6],
		["LookBarograph", "look", "b_barograph", Vector3(-2.56, 0.92, -0.78), 0.13, 2.0], ["LookHygrometer", "look", "b_hygrometer", Vector3(-2.17, 2.18, HIGH.z - 0.03), 0.08, 2.4],
		["LookBarometer", "look", "b_barometer", Vector3(0.015, 1.765, LOW.z + 0.05), 0.14, 2.4], ["LookKeys", "look", "b_keys", Vector3(-2.60, 1.52, 0.08), 0.12, 2.2],
		["LookSign", "look", "b_sign", Vector3(1.35, 2.265, LOW.z - 0.05), 0.20, 3.0], ["LookCurtain", "look", "b_shop", Vector3(1.35, 1.35, LOW.z + 0.04), 0.35, 1.8],
		["LookTallCloth", "look", "b_tall", Vector3(1.70, 1.25, 1.90), 0.28, 1.9], ["LookTallClock", "look", "b_tall", Vector3(TALL_STANDS.x, 1.55, TALL_STANDS.z + 0.14), 0.24, 2.4],
		["LookGap", "look", "b_gap", Vector3(-0.90, 1.62, LOW.z + 0.02), 0.22, 2.4], ["LookCleanSquare", "look", "b_clean_square", Vector3(-0.92, 0.02, -2.33), 0.16, 2.0],
		["OutletRouter", "look", "b_outlet_router", Vector3(-0.440, 0.400, LOW.z + 0.02), 0.05, 1.9], ["OutletTable", "look", "b_outlet_table", Vector3(-1.340, 0.520, LOW.z + 0.02), 0.07, 1.9],
		["OutletWindow", "look", "b_outlet_window", Vector3(LOW.x + 0.02, 0.330, -1.27), 0.06, 1.9], ["PhoneJack", "look", "b_phone_jack", Vector3(-0.115, 0.335, LOW.z + 0.04), 0.05, 1.9],
		["TowerButton", "look", "b_pc_button", _marker(_in("Computer").get_node("Tower") as Node3D, "Button").origin if _has(_in("Computer").get_node("Tower") as Node3D, "Button") else Vector3(-1.15, 0.23, -2.29), 0.05, 1.7],
		["UnderTable", "look", "b_under_table", Vector3(-1.00, 0.30, -1.98), 0.20, 1.9],
	]:
		_spot(finds, entry[0] as String, entry[1] as String, entry[2] as String, entry[3] as Vector3, float(entry[4]), float(entry[5]))


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	_solids.append(["Floor", Vector3(-3.0, -0.2, -2.8), Vector3(2.6, 0, 2.9)])
	# The shovelled way across the yard, and the snow beside it that nobody wades through.
	_solids.append(["YardPath", Vector3(-2.0, -0.2, 2.8), Vector3(3.2, 0, 6.6)])
	_solids.append(["YardWest", Vector3(-2.2, 0, 2.85), Vector3(-0.45, 2.4, 6.6)])
	_solids.append(["YardEast", Vector3(1.75, 0, 2.85), Vector3(3.4, 2.4, 6.6)])
	_solids.append(["YardEnd", Vector3(-0.45, 0, 5.4), Vector3(1.75, 2.4, 6.6)])
	_solids.append(["TableTop", Vector3(-1.45, 0.2, HINGE), Vector3(-0.55, TOP, -0.38)])
	_solids.append(["TableEnd", Vector3(-1.45, 0, LOW.z), Vector3(-0.55, TOP, HINGE)])
	for entry: Array in _solids:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	for group: String in FURNITURE:
		for piece: String in FURNITURE[group]:
			if piece == "Table":
				continue
			var thing: Node3D = _in(group).get_node(piece) as Node3D
			var box: AABB = _box_of(thing)
			_solid(solid, group + piece, box.size, thing.transform * box.get_center(), thing.rotation_degrees.y)
	for door: Node in _in("Doors").get_children():
		if door.has_meta("wide"):
			_solid(solid, "Door_" + str(door.name), Vector3(float(door.get_meta("wide")) - 0.04, 2.02, 0.05), Vector3.ZERO, 0.0)
			_see_stop.append("Door_" + str(door.name))
	scene_root.set_meta("walls", _see_stop)


## The dark place under each piece of furniture.
func _shades() -> void:
	var shader: Shader = load("res://game/materials/shaders/floor_shade.gdshader") as Shader
	var under: Array[Array] = [["Table", Vector3(-1.0, 0, -1.48), Vector2(0.86, 2.16), 0.0, 0.62, 0.34]]
	for entry: Array in [["Things", "Cupboard", 0.66], ["Things", "Parcels", 0.62], ["Things", "Stool", 0.38], ["Table", "WoodWool", 0.62], ["TallClock", "Behind", 0.60]]:
		var thing: Node3D = _in(entry[0] as String).get_node(entry[1] as String) as Node3D
		var box: AABB = _box_of(thing)
		under.append([entry[1], thing.transform * box.get_center(), Vector2(box.size.x, box.size.z), thing.rotation.y, entry[2], 0.20])
	under.append(["Shelves", Vector3(2.20, 0, -0.55), Vector2(0.40, 3.90), 0.0, 0.62, 0.24])
	for entry: Array in under:
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter("thing", entry[2])
		paint.set_shader_parameter("soft", entry[5])
		paint.set_shader_parameter("deep", entry[4])
		var flat := QuadMesh.new()
		flat.orientation = PlaneMesh.FACE_Y
		flat.size = (entry[2] as Vector2) + Vector2.ONE * float(entry[5]) * 2.0
		flat.material = paint
		var shade := MeshInstance3D.new()
		shade.mesh = flat
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var middle: Vector3 = entry[1] as Vector3
		shade.position = Vector3(middle.x, 0.0004, middle.z)
		shade.rotation.y = float(entry[3])
		_add(_in("House"), shade, str(entry[0]) + "Shade")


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


## What the check of the cables has to know: what is flat enough to lie on, where the floor is, and what a cable goes round.
func _for_cables() -> void:
	scene_root.set_meta("cable_surfaces", [[Rect2(-1.45, -2.58, 0.90, 2.20), TOP], [Rect2(-2.22, 1.875, 0.84, 0.42), 0.86]])
	scene_root.set_meta("cable_floors", [Rect2(LOW.x, LOW.z, HIGH.x - LOW.x, HIGH.z - LOW.z)])
	for path: String in ["Table/Printer", "Table/Scales", "Table/PaperRoll", "Table/Packing", "Computer/Keyboard", "Computer/Mouse", "Computer/Tower", "Computer/Carton", "Computer/Screen", "Things/CoffeeMaker", "Things/Cups", "Things/Stool"]:
		_goes_round(scene_root.get_node(path) as Node3D)
	for name_: String in ["Net/Router", "Computer/Tower", "Table/Printer"]:
		var model: Node3D = scene_root.get_node(name_ + "/Model") as Node3D if scene_root.has_node(name_ + "/Model") else null
		if model != null:
			var box := AABB()
			for node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var own: AABB = _within(model, node as MeshInstance3D)
				box = own if not box.has_volume() else box.merge(own)
			scene_root.get_node(name_).set_meta("cable_case", box)


func _within(model: Node3D, mesh: MeshInstance3D) -> AABB:
	var place: Transform3D = mesh.transform
	var up: Node = mesh.get_parent()
	while up != model:
		place = (up as Node3D).transform * place
		up = up.get_parent()
	return place * mesh.mesh.get_aabb()
