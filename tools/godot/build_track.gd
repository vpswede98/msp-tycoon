extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/track.tscn: the race track in the old gravel pit, Saturday 18 April 2009.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_track.gd
##
## This script is the source of the scene. Change a position here and run it again. The shape of the ground is in tools/blender/track_plan.py.
##
## Metres, x east, z south, y up. The track is north of the ditch and people are south of it. The hut is on the slope in the west.
##   The finish    x 0, on the long side that is nearest. They drive toward the west
##   The ditch     along z -5, and the only place where a car gets over it is at x 7
##   The caravan   (26, 6), by the third corner       The hut  (-56, 26)
##   The kiosk     (-18, 4)                           The big screen  (44, 14)
## Trees, straws and tyres are not in the scene: the room plants them when it is made, from track_ground.res.

const SCENE := "res://game/places/track.tscn"
const ENVIRONMENT := "res://game/places/track_environment.tres"
const GROUND := "res://game/places/track_ground.res"
const PLAN := "res://tools/track_plan.json"
const RoomScript := preload("res://game/places/track_room.gd")
const STEP := 0.25
const FROM := Vector2(-92, -86)
const CELLS := Vector2i(701, 521)          ## to x 83 and z 44

const F := 3.36                            ## the hut's floor
const HUT_LOW := Vector3(-59.10, F, 23.90)
const HUT_HIGH := Vector3(-52.90, F + 2.33, 28.10)
const WALL := 0.12
const DOOR := Vector2(-54.65, -53.80)
const SOUTH := 27.98                       ## the hut's inner walls
const NORTH := 24.02
const WEST := -58.98
const EAST := -53.02
const SHELF := F + 1.240

## What was driven and carried out that morning: [x, z, degrees (0 looks south), the model, what it is called]. With no name only the place is
## marked: the ramp and the plank are laid by whoever plays.
const THINGS: Dictionary[String, Array] = {
	"CaravanSpot": [26.0, 6.0, 192.0, "race_caravan", "RaceCaravan"],
	"KioskSpot": [-18.0, 4.0, 158.0, "race_kiosk", "RaceKiosk"],
	"HorseBoxSpot": [44.0, 14.0, 238.0, "race_horsebox", "RaceHorsebox"],
	"FinishA": [0.0, -9.15, 180.0, "race_finish_a", "RaceFinishA"],
	"FinishB": [0.0, -20.95, 0.0, "race_finish_b", "RaceFinishB"],
	"BoxFinish": [1.9, -7.38, 6.0, "race_time_box", "RaceTimeBox"],
	"Generator": [33.6, 14.6, 24.0, "generator", "Generator"],
	"RampSpot": [7.0, 1.4, 0.0, "race_ramp", ""],
	"PlankSpot": [12.35, -4.85, 0.0, "race_plank", ""],
}
## The air under a roof, where no open sky is seen: [size, middle, how much of the light in the hut it has]. The caravan has windows.
const AIR: Dictionary[String, Array] = {
	"CaravanSpot": [Vector3(4.20, 2.20, 1.96), Vector3(0, 1.25, 0), 1.15], "HorseBoxSpot": [Vector3(1.80, 2.10, 2.90), Vector3(0, 1.20, 0.04), 0.8],
}
## What stands open that day.
const OPEN: Dictionary[String, Array] = {"CaravanSpot": ["Door", "Window"], "HorseBoxSpot": ["DoorSide"], "KioskSpot": ["Hatch", "TinLid"]}
## How dirty each car is before the first heat. They were not washed after the last race.
const CAR_MUD: Array[float] = [0.35, 0.55, 0.25, 0.62, 0.30, 0.42, 0.50, 0.28]
const WIRE := 0.0026                       ## the wires of the two eyes at the finish
const WIRE_BLACK := Color("1f2022")
## People. [x, z, what they look at (x, z)]
const PEOPLE: Dictionary[String, Array] = {
	"Micke": [22.6, 3.4, 8.0, -3.0], "Jocke": [32.1, 13.2, 33.6, 14.6], "Rolf": [12.9, -2.35, 7.0, -4.0], "Lasse": [-17.74, 4.30, -17.4, 2.3],
	"Bengan": [16.4, 7.2, 10.5, 6.2], "Zeb": [2.45, -6.45, 0.6, -12.0], "Gittan": [-17.44, 2.34, -17.8, 4.3],
	# Most of them stand along the rope by the third corner, in twos and threes, and leave the way free where a car once came.
	"Crowd01": [21.6, -1.05, 38, -20], "Crowd02": [22.35, -0.80, 38, -20], "Crowd03": [24.9, -1.15, 40, -22], "Crowd04": [25.7, -0.55, 24.9, -1.2],
	"Crowd05": [27.6, -1.30, 40, -22], "Crowd06": [28.35, -1.42, 42, -24], "Crowd07": [29.0, -1.05, 42, -24], "Crowd08": [30.2, 0.25, 42, -24],
	"Crowd09": [32.6, -1.72, 44, -25], "Crowd10": [33.45, -1.60, 32.6, -1.8], "Crowd11": [35.4, -0.55, 44, -26], "Crowd12": [37.3, -1.75, 46, -28],
	"Crowd13": [38.05, -1.45, 46, -28], "Crowd14": [40.2, -1.20, 48, -30], "Crowd15": [40.4, 11.3, 44, 14],
	# By the kiosk, with something in their hands
	"Crowd16": [-15.9, 1.25, -17.2, 3.0], "Crowd17": [-14.6, 1.75, -15.9, 1.1], "Crowd18": [-22.1, 1.05, -21.0, -14],
	# And two who want to see who wins
	"Crowd19": [-3.4, -1.25, 0, -15], "Crowd20": [-4.25, -1.05, 0, -15],
}
## Where the cars stand between the heats: crooked, with the doors free. [x, z, degrees]
const DEPOT: Array[Vector3] = [Vector3(1.9, 6.6, 64), Vector3(1.2, 10.4, 78), Vector3(3.6, 14.2, 49), Vector3(13.2, 4.6, -62), Vector3(16.0, 10.2, -38), Vector3(-1.7, 3.1, 97), Vector3(17.6, 5.5, -81), Vector3(-2.6, 13.1, 112)]
## How far anybody gets: a stride outside the foot of the walls, the first trees of the wood, the hut's own back yard.
const LIMIT: Array[Vector2] = [Vector2(-82.6, 4.5), Vector2(-85.2, -20), Vector2(-84.2, -45.4), Vector2(-78.6, -67.4), Vector2(-57.7, -77.8), Vector2(-36.6, -75.8), Vector2(-14.8, -66.9), Vector2(6.0, -63.8), Vector2(28.6, -77.6),
	Vector2(53.4, -81.4), Vector2(69.8, -70.7), Vector2(72.6, -47.8), Vector2(68.6, -24.2), Vector2(67.6, -4.0), Vector2(70.5, 9.0), Vector2(66.0, 17.0), Vector2(63.4, 30.6), Vector2(51.0, 31.6), Vector2(36.0, 29.8), Vector2(20.0, 27.8),
	Vector2(2.0, 28.6), Vector2(-14.0, 29.6), Vector2(-30.0, 30.8), Vector2(-46.0, 32.2), Vector2(-52.4, 34.2), Vector2(-63.4, 34.6), Vector2(-68.0, 26.0), Vector2(-71.5, 14.0)]

var _plan: Dictionary = {}
var _high: PackedFloat32Array = PackedFloat32Array()
var _room: TrackRoom
var _drawn: Array[Array] = []               ## the ground's own triangles where a wire lies: [a, b, c, colour, uv]


func _init() -> void:
	_begin("Track")
	scene_root.set_script(RoomScript)
	_room = scene_root as TrackRoom
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	for group: String in ["Ground", "Water", "Woods", "Small", "Fence", "Hut", "Net", "Things", "Doors", "Lights", "Places", "Wires"]:
		_group(group)
	_land()
	_measure()
	_fence()
	_hut()
	_net()
	_things_in_the_hut()
	_lights()
	_environment()
	_paths()
	_places()
	_wires()
	_finds()
	_collision()
	for group: String in ["Hut", "Net", "Things", "Doors", "Ground", "Water", "Fence", "Wires", "Places"]:
		for thing: Node in _in(group).get_children():
			_quiet(thing)
	# What is in the hut is not drawn for somebody at the other end of the pit.
	for group: String in ["Net", "Things"]:
		for part: Node in _in(group).find_children("*", "GeometryInstance3D", true, false):
			(part as GeometryInstance3D).visibility_range_end = 34.0
	(_in("Hut").find_child("Inside", true, false) as GeometryInstance3D).visibility_range_end = 60.0
	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_TRACK result=%d nodes=%d" % [result, _count(scene_root)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# The land

func _land() -> void:
	var ground: Node3D = _place(_in("Ground"), "track_ground", "Pit", Vector3.ZERO)
	for part: Node in ground.find_children("*", "MeshInstance3D", true, false):
		# The far wood's floor throws no shadow that anybody sees. The walls and the ruts do.
		var box: AABB = (part as MeshInstance3D).mesh.get_aabb()
		if box.get_center().z > 60.0 or absf(box.get_center().x) > 110.0:
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water: Node3D = _place(_in("Water"), "track_water", "Pools", Vector3.ZERO)
	for part: Node in water.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The height of what is drawn, every quarter of a metre: each triangle of the ground writes the places that it covers, and the highest one counts.
func _measure() -> void:
	_high.resize(CELLS.x * CELLS.y)
	_high.fill(-100.0)
	var pit: Node = _in("Ground").get_node("Pit")
	for part: Node in pit.find_children("*", "MeshInstance3D", true, false):
		if str(part.name) == "Heap":
			continue
		var mesh: Mesh = (part as MeshInstance3D).mesh
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		for t: int in range(0, index.size(), 3):
			_write(points[index[t]], points[index[t + 1]], points[index[t + 2]])
	var empty: int = 0
	for value: float in _high:
		empty += 1 if value < -99.0 else 0
	var image := Image.create_from_data(CELLS.x, CELLS.y, false, Image.FORMAT_RF, _high.to_byte_array())
	image.convert(Image.FORMAT_RH)
	var data := Resource.new()
	var kept: Dictionary = {}
	for key: String in ["trees", "small", "kinds", "bits", "underfoot"]:
		kept[key] = _plan[key]
	# The hut's floor, its threshold and the step before the door
	kept["floors"] = [[Rect2(HUT_LOW.x, HUT_LOW.z - 0.02, 6.2, 4.2), F], [Rect2(-54.84, 23.12, 1.22, 0.78), F - 0.17]]
	var ends: Array = _plan["pipe"]
	kept["pipe"] = [_v(ends[0] as Array), _v(ends[1] as Array)]
	data.set_meta("plan", kept)
	data.set_meta("heights", image)
	data.set_meta("from", FROM)
	data.set_meta("step", STEP)
	ResourceSaver.save(data, GROUND, ResourceSaver.FLAG_COMPRESS)
	data.take_over_path(GROUND)
	_room.ground_data = data
	print("GROUND %d x %d, %d without ground, lowest %.2f" % [CELLS.x, CELLS.y, empty, _low()])


func _low() -> float:
	var low: float = 100.0
	for value: float in _high:
		low = minf(low, value)
	return low


func _write(a: Vector3, b: Vector3, c: Vector3) -> void:
	var i0: int = maxi(0, ceili((minf(a.x, minf(b.x, c.x)) - FROM.x) / STEP - 0.0001))
	var i1: int = mini(CELLS.x - 1, floori((maxf(a.x, maxf(b.x, c.x)) - FROM.x) / STEP + 0.0001))
	var j0: int = maxi(0, ceili((minf(a.z, minf(b.z, c.z)) - FROM.y) / STEP - 0.0001))
	var j1: int = mini(CELLS.y - 1, floori((maxf(a.z, maxf(b.z, c.z)) - FROM.y) / STEP + 0.0001))
	if i0 > i1 or j0 > j1:
		return
	var turn: float = (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
	if absf(turn) < 0.0000001:
		return
	for j: int in range(j0, j1 + 1):
		var z: float = FROM.y + j * STEP
		for i: int in range(i0, i1 + 1):
			var x: float = FROM.x + i * STEP
			var v: float = ((x - a.x) * (c.z - a.z) - (c.x - a.x) * (z - a.z)) / turn
			var w: float = ((b.x - a.x) * (z - a.z) - (x - a.x) * (b.z - a.z)) / turn
			if v < -0.0001 or w < -0.0001 or v + w > 1.0001:
				continue
			var at: int = j * CELLS.x + i
			_high[at] = maxf(_high[at], a.y + v * (b.y - a.y) + w * (c.y - a.y))


static func _v(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _on_ground(x: float, z: float, up: float = 0.0) -> Vector3:
	return Vector3(x, _room.height_at(x, z) + up, z)


func _fence() -> void:
	_place(_in("Fence"), "track_fence", "Ropes", Vector3.ZERO)
	# The board on the rope over the way in, painted by hand on both sides.
	var up: Node3D = _in("Fence").find_child("GateRope", true, false) as Node3D
	var box: AABB = (up as MeshInstance3D).mesh.get_aabb()
	var middle := Vector3(6.99, box.position.y + 0.115, box.get_center().z)
	scene_root.set_editable_instance(_in("Fence").get_node("Ropes"), true)
	for side: int in [0, 1]:
		var at := Transform3D(Basis(Vector3.UP, PI * side), middle + Vector3(0, 0, 0.0) + Vector3(0, 0, 0.0145 if side == 0 else -0.0145))
		_label(up, "Words%d" % side, "INGEN\nPÅ BANAN", at, 0.082, hand_font, Color("22211f"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false).line_spacing = -14.0


# ---------------------------------------------------------------------------
# The hut

func _hut() -> void:
	var hut: Node3D = _place(_in("Hut"), "track_hut", "Hut", Vector3.ZERO)
	(hut.find_child("Panes", true, false) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(hut.find_child("Inside", true, false) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle: float = (DOOR.x + DOOR.y) * 0.5
	_label(_in("Hut"), "Sign", "KLUBBSTUGA", Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, deg_to_rad(-0.7)), Vector3(middle, F + 2.196, HUT_LOW.z - 0.0675)), 0.142, hand_font, Color("24221f"), 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	var holder := Node3D.new()
	holder.position = Vector3(DOOR.y - 0.002, F, HUT_LOW.z + 0.052)
	_add(_in("Doors"), holder, "hut")
	_place(holder, "track_hut_door", "Leaf", Vector3.ZERO)
	holder.set_meta("shut", holder.transform)
	holder.set_meta("middle", Transform3D(Basis.IDENTITY, Vector3(-0.425, 1.0, 0.0)))
	_wide_door(_spot(holder, "UseDoor", "door", "hut", Vector3(-0.425, 1.05, 0.0), 0.4, 1.9), Vector2(0.38, 0.95))
	# What Lasse has written. Five kronor a cup.
	var list: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3(-55.045, 0, SOUTH - 0.0145))
	var here: Node3D = _in("Hut")
	_label(here, "ListHead", "KAFFE 5:-", list.translated_local(Vector3(-0.125, F + 1.662, 0)), 0.030, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	_label(here, "ListWho", "som inte har betalat", list.translated_local(Vector3(-0.125, F + 1.632, 0)), 0.0155, hand_font, MARKER_BLACK, 0.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	var rows: Array[Array] = [["Bengan", "IIII IIII IIII IIII II", "110:-"], ["Micke", "IIII I", "30:-"], ["Bengan igen", "IIII IIII", "45:-"], ["Kjell-Åke", "III", "15:-"], ["Bror i Lasses bil", "II", "10:-"], ["Sören", "I", "5:-"], ["han i röda jackan", "IIII", "20:-"]]
	for i: int in rows.size():
		var y: float = F + 1.590 - 0.040 * i
		var ink: Color = [PEN_BLUE, PEN_BLUE, PEN_RED, PEN_BLUE, MARKER_BLACK, PEN_BLUE, PEN_BLUE][i]
		_label(here, "ListName%d" % i, rows[i][0] as String, list.translated_local(Vector3(-0.125, y, 0)), 0.0185, hand_font, ink, 0.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		_label(here, "ListCups%d" % i, rows[i][1] as String, list.translated_local(Vector3(0.080, y - 0.017, 0)), 0.0110, hand_font, ink, 0.0, HORIZONTAL_ALIGNMENT_RIGHT, false)
		_label(here, "ListSum%d" % i, rows[i][2] as String, list.translated_local(Vector3(0.132, y, 0)), 0.0185, hand_font, ink, 0.0, HORIZONTAL_ALIGNMENT_RIGHT, false)
	_label(here, "ListFoot", "Rolf har betalat i förväg", list.translated_local(Vector3(-0.125, F + 1.297, 0)), 0.0165, hand_font, PEN_RED, 0.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	# On the map: which corner is which
	var wall := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(EAST - 0.0065, F + 1.50, 25.55))
	for entry: Array in [["MapFirst", "1:an", -0.30, 0.02], ["MapSecond", "2:an", 0.37, 0.235], ["MapThird", "3:an", 0.33, -0.085], ["MapFinish", "MÅL", 0.055, -0.205], ["MapMeasured", "340 m, stegat av Sören", -0.24, -0.335]]:
		_label(here, entry[0] as String, entry[1] as String, wall.translated_local(Vector3(float(entry[2]), float(entry[3]), 0)), 0.030 if entry[0] != "MapMeasured" else 0.022, hand_font, PEN_BLUE, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)


func _net() -> void:
	var here: Node3D = _in("Net")
	var router: Node3D = _device(here, "router_r3", "Router", "race_box", PackedStringArray(ROUTER_PORTS), Vector3(-54.235, SHELF, SOUTH - 0.082), 180.0, Vector3(0, 0.22, 0.05))
	var jack: Node3D = _place(here, "baro_tele_jack", "PhoneJack", Vector3(-54.015, F + 1.475, SOUTH), 180.0)
	var mains: Node3D = _place(here, "sipp_mains", "MainsRouter", Vector3(-54.330, F + 1.475, SOUTH), 180.0)
	var by_window: Node3D = _place(here, "sipp_mains", "MainsCoffee", Vector3(-57.845, F + 1.02, NORTH), 0.0)
	var by_heater: Node3D = _place(here, "sipp_mains", "MainsHeater", Vector3(WEST, F + 0.33, 26.72), 90.0)
	# The telephone's line: down from the jack, round the end of the shelf's own things, and into the box from in front.
	var line_out: Transform3D = _marker(jack, "Cable_Line")
	var line_in: Transform3D = _put_plug(here, "baro_line_plug", "LinePlug", _marker(router, "Port_01"))
	_lead(here, "PhoneLine", line_out, [Vector3(-54.013, SHELF + 0.090, SOUTH - 0.038), Vector3(-54.030, SHELF + 0.004, SOUTH - 0.075), Vector3(-54.075, SHELF + 0.004, SOUTH - 0.160), Vector3(-54.130, SHELF + 0.004, SOUTH - 0.200), Vector3(-54.185, SHELF + 0.008, SOUTH - 0.196)],
			line_in, 0.0019, Color("b9b2a0"), SHELF, 0.012)
	var small: Transform3D = _downward(_put_plug(here, "power_adapter_a", "RouterAdapter", _marker(mains, "Socket_1")))
	var feed: Vector3 = _marker(router, "Cable_Power").origin
	_lead(here, "RouterPower", small, [Vector3(-54.360, SHELF + 0.110, SOUTH - 0.034), Vector3(-54.395, SHELF + 0.006, SOUTH - 0.055), Vector3(-54.440, SHELF + 0.004, SOUTH - 0.120), Vector3(-54.400, SHELF + 0.004, SOUTH - 0.196), Vector3(-54.300, SHELF + 0.004, SOUTH - 0.206), Vector3(-54.180, SHELF + 0.010, SOUTH - 0.200)],
			Transform3D(Basis(Vector3.UP, PI), feed), 0.0019, LEAD_BLACK, SHELF, 0.006)
	# The coffee
	var brewer: Node3D = _place(here, "coffee_maker", "CoffeeMaker", Vector3(-57.640, F + 0.735 - 0.003, NORTH + 0.27), 12.0)
	var brew_plug: Transform3D = _downward(_put_plug(here, "power_plug", "CoffeeMains", _marker(by_window, "Socket_1")))
	var brew: Transform3D = _marker(brewer, "Cable_Out")
	var table: float = F + 0.735
	_lead(here, "CoffeeLead", brew, [Vector3(-57.700, table + 0.006, NORTH + 0.085), Vector3(-57.780, table + 0.004, NORTH + 0.075), Vector3(-57.850, table + 0.020, NORTH + 0.070), Vector3(-57.895, table + 0.110, NORTH + 0.050)], brew_plug, 0.0030, LEAD_BLACK, table, 0.010)
	# The radiator under the window to the west
	var warm: Node3D = _place(here, "baro_radiator", "Radiator", Vector3(WEST, F, 25.88), 90.0)
	var warm_plug: Transform3D = _downward(_put_plug(here, "power_plug", "RadiatorMains", _marker(by_heater, "Socket_2")))
	var out: Transform3D = _marker(warm, "Cable_Power")
	_lead(here, "RadiatorLead", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), out.origin), [out.origin + Vector3(0.0, -0.10, 0.02), Vector3(WEST + 0.055, F + 0.006, 25.70), Vector3(WEST + 0.075, F + 0.006, 26.10), Vector3(WEST + 0.070, F + 0.030, 26.52), Vector3(WEST + 0.055, F + 0.150, 26.66)],
			warm_plug, 0.0034, Color("6b665c"), F, 0.014)
	# Bored by somebody years ago, for the loudspeaker. There is room for a cable beside its wire.
	_place(here, "cable_rosette", "HoleInside", Vector3(EAST, F + 0.34, 27.52), -90.0)
	_place(here, "cable_grommet", "HoleOutside", Vector3(HUT_HIGH.x + 0.024, F + 0.34, 27.52), 90.0)


func _things_in_the_hut() -> void:
	var here: Node3D = _in("Things")
	_place(here, "tube_fixture", "Lamp", Vector3(-56.10, F + 2.279, 26.02), 0.0)
	_place(here, "kitchen_chair", "ChairTable", Vector3(-57.22, F, 25.30), 171.0)
	_place(here, "auction_chair", "ChairDoor", Vector3(-56.36, F, 25.42), 203.0)
	_place(here, "stool", "Stool", Vector3(-55.62, F, 24.36), 12.0)
	_place(here, "thermos", "Thermos", Vector3(-57.36, F + 0.735, NORTH + 0.36), 40.0)
	for i: int in 4:
		var at: Array = [[-57.13, 0.66, 30.0], [-56.75, 0.30, 205.0], [-56.33, 0.52, 118.0], [-56.62, 0.38, 80.0]][i]
		_place(here, "mug", "Mug%d" % (i + 1), Vector3(float(at[0]), F + 0.735, NORTH + float(at[1])), float(at[2]))
	_place(here, "paint_tin", "PaintA", Vector3(-53.24, F, 27.20), 20.0)
	_place(here, "paint_tin", "PaintB", Vector3(-53.42, F, 27.30), 140.0)
	_place(here, "door_mat", "Mat", Vector3(-54.215, F + 0.001, 24.52), 88.0)


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	var lights: Node3D = _in("Lights")
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.46
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	sun.light_specular = 0.5
	_add(lights, sun, "Sun")
	# A tube of the cheap kind, which is lit whatever the hour is.
	var lamp: OmniLight3D = _omni("HutLamp", Vector3(-56.10, F + 2.06, 26.02), Color("ffe3bd"), 0.95, 5.5, true, 0.0)
	lamp.omni_attenuation = 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 26.0
	lamp.distance_fade_length = 8.0
	for entry: Array in [["HutDayTrack", Vector3(-56.90, F + 1.55, HUT_LOW.z - 0.35), Vector3(-56.80, F + 0.55, 26.6), 2.6, 62.0], ["HutDayWest", Vector3(HUT_LOW.x - 0.35, F + 1.55, 25.88), Vector3(-56.6, F + 0.5, 26.0), 2.0, 56.0]]:
		var day := SpotLight3D.new()
		day.light_energy = float(entry[3])
		day.spot_range = 5.0
		day.spot_angle = float(entry[4])
		day.spot_angle_attenuation = 0.7
		day.spot_attenuation = 0.8
		day.light_specular = 0.25
		day.distance_fade_enabled = true
		day.distance_fade_begin = 26.0
		day.distance_fade_length = 8.0
		_add(lights, day, entry[0] as String)
		day.transform = Transform3D(Basis.looking_at((entry[2] as Vector3) - (entry[1] as Vector3)), entry[1] as Vector3)
	# Inside the hut there is no open sky: its air has a light of its own, which the room sets.
	var probe := ReflectionProbe.new()
	probe.position = (HUT_LOW + HUT_HIGH) * 0.5
	probe.size = HUT_HIGH - HUT_LOW - Vector3(WALL, 0, WALL) + Vector3(0, 0.02, 0)
	probe.box_projection = true
	probe.blend_distance = 0.05
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.80, 0.78, 0.72)
	probe.max_distance = 30.0
	_add(lights, probe, "HutAir")


func _environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(MATERIALS + "shaders/track_sky.gdshader") as Shader
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.0
	env.volumetric_fog_enabled = false
	env.sdfgi_enabled = false
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))
	# What a cable lies on in the hut. Outside it lies on height_at().
	scene_root.set_meta("cable_surfaces", [[Rect2(HUT_LOW.x, HUT_LOW.z, HUT_HIGH.x - HUT_LOW.x, HUT_HIGH.z - HUT_LOW.z), F], [Rect2(-54.56, SOUTH - 0.215, 0.70, 0.215), SHELF], [Rect2(-57.86, NORTH, 1.84, 0.80), F + 0.735]])
	scene_root.set_meta("cable_floors", [Rect2(WEST + 0.03, NORTH + 0.03, EAST - WEST - 0.06, SOUTH - NORTH - 0.06)])


# ---------------------------------------------------------------------------
# Lines and places

func _paths() -> void:
	# The middle of the track, from the finish the way they drive and round to it again.
	var rows: Array = _plan["track"]
	var count: int = rows.size()
	var first: int = 0
	for i: int in count:
		if absf(float(rows[i][0])) < 1.01 and float(rows[i][2]) > -20.0:
			first = i
			if float(rows[i][0]) <= 0.02:
				break
	var points: Array[Vector3] = [_on_ground(0.0, float(rows[first][2]))]
	for k: int in range(1, count):
		var p: Vector3 = _v(rows[(first + k) % count] as Array)
		if p.distance_to(points[0]) > 1.0:
			points.append(_on_ground(p.x, p.z))
	points.append(points[0])
	_line("TrackPath", points, true)
	# Where the car in the final goes: out of the third corner, through the rope, over the ditch and over whatever lies there.
	var off: Array[Vector3] = []
	for p: Vector2 in [Vector2(41.6, -26.3), Vector2(36.8, -21.4), Vector2(31.0, -17.0), Vector2(25.0, -13.0), Vector2(19.6, -9.4), Vector2(16.4, -6.6), Vector2(15.2, -4.8), Vector2(14.4, -2.9), Vector2(13.7, 0.2), Vector2(13.2, 2.6)]:
		off.append(_on_ground(p.x, p.y))
	_line("RunawayPath", off, false)


func _line(line_name: String, points: Array[Vector3], round: bool) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.4
	var last: int = points.size() - 1
	for i: int in points.size():
		var before: Vector3 = points[i - 1] if i > 0 else (points[last - 1] if round else points[0])
		var after: Vector3 = points[i + 1] if i < last else (points[1] if round else points[last])
		var way: Vector3 = (after - before) / 6.0
		curve.add_point(points[i], -way, way)
	var path := Path3D.new()
	path.curve = curve
	_add(scene_root, path, line_name)


func _mark(mark: String, at: Transform3D) -> Marker3D:
	var node := Marker3D.new()
	node.transform = at
	_add(_in("Places"), node, mark)
	return node


func _places() -> void:
	for mark: String in THINGS:
		var told: Array = THINGS[mark]
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(told[2]))), _on_ground(float(told[0]), float(told[1])))
		if mark == "Generator":
			at = _room.stand_at(float(told[0]), float(told[1]), float(told[2]), 0.4)
		elif mark == "PlankSpot":
			# From bank to bank, with its middle over the water.
			at.origin.y = maxf(_room.height_at(12.35, -7.3), _room.height_at(12.35, -2.4)) + 0.02
		var node: Marker3D = _mark(mark, at)
		if told[4] != "":
			_stand(node, told[3] as String, told[4] as String)
	# On the grid: two and two, the second row a little behind, and nobody quite straight. +Z is the way they drive.
	for i: int in 8:
		var back: float = 4.2 + 5.6 * float(i / 2) + (1.5 if i % 2 == 1 else 0.0)
		var x: float = back
		var z: float = -15.0 + (-1.75 if i % 2 == 1 else 1.55) - 0.0011 * back * back + [0.1, -0.15, 0.2, 0.0, -0.1, 0.18, 0.05, -0.12][i]
		var node: Marker3D = _mark("Car%d" % (i + 1), _room.stand_at(x, z, -90.0 + [1.5, -2.0, 0.5, 3.0, -1.0, 2.0, -3.5, 1.0][i], 1.3))
		var car := RaceCar.new()
		car.number = i + 1
		car.mud = CAR_MUD[i]
		_add(node, car, "Model")
	for i: int in DEPOT.size():
		_mark("Depot%d" % (i + 1), _room.stand_at(DEPOT[i].x, DEPOT[i].y, DEPOT[i].z, 1.3))
	for who: String in PEOPLE:
		var p: Array = PEOPLE[who]
		_mark(who, Transform3D(Basis(Vector3.UP, atan2(float(p[2]) - float(p[0]), float(p[3]) - float(p[1]))), _on_ground(float(p[0]), float(p[1]))))
	# Where a cable goes. +Z is the way out of a hole.
	var ends: Array = _plan["pipe"]
	_mark("PipeWest", Transform3D(Basis(Vector3.UP, -PI * 0.5), _v(ends[0] as Array)))
	_mark("PipeEast", Transform3D(Basis(Vector3.UP, PI * 0.5), _v(ends[1] as Array)))
	_mark("HutHoleOut", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(HUT_HIGH.x + 0.03, F + 0.34, 27.52)))
	_mark("HutHoleIn", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(EAST - 0.006, F + 0.34, 27.52)))
	# Whoever comes, comes by the road through the wood.
	var start := _on_ground(30.5, 20.4)
	_mark("PlayerStart", Transform3D(Basis(Vector3.UP, deg_to_rad(48.0)), start))
	_mark("PlayerHut", _at(-55.0, F, 25.9, 200.0))
	_mark("PlayerEvening", Transform3D(Basis(Vector3.UP, deg_to_rad(82.0)), _on_ground(20.5, 6.5)))
	for entry: Array in [["StandListRouter", -54.28, 27.10, 180.0], ["StandTable", -56.80, 25.20, 0.0], ["StandHutStep", -54.25, 22.6, 180.0]]:
		_mark(entry[0] as String, Transform3D(Basis(Vector3.UP, deg_to_rad(float(entry[3]))), Vector3(float(entry[1]), _room.floor_at(Vector3(float(entry[1]), 0, float(entry[2]))), float(entry[2]))))
	var begin := Marker3D.new()
	begin.transform = (_in("Places").get_node("PlayerStart") as Node3D).transform
	_add(scene_root, begin, "Start")


## A model on its place, with all that belongs to it under one node called Model: what stops a body, what stands open, the air inside.
## Whoever takes Model away takes everything away with it, and may put the thing there anew.
func _stand(place: Marker3D, file: String, thing_name: String) -> void:
	var whole := Node3D.new()
	_add(place, whole, "Model")
	var thing: Node3D = _place(whole, file, thing_name, Vector3.ZERO)
	var body := StaticBody3D.new()
	_add(whole, body, "Body")
	if file == "generator":
		_solid(body, "Generator_1", Vector3(1.05, 0.9, 0.64), Vector3(-0.1, 0.45, 0), 0.0)
	for box: CollisionShape3D in RaceThings.add_solids(body, thing, file, Transform3D.IDENTITY):
		box.owner = scene_root
	for part: String in OPEN.get(str(place.name), []):
		RaceThings.set_open(thing, part, 1.0)
		var shut := body.get_node_or_null("%s_%s" % [thing_name, part]) as CollisionShape3D
		if shut != null:
			shut.disabled = true
	if AIR.has(str(place.name)):
		var told: Array = AIR[str(place.name)]
		var probe := ReflectionProbe.new()
		probe.size = told[0]
		probe.position = told[1]
		probe.box_projection = true
		probe.interior = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = Color(0.80, 0.78, 0.72)
		probe.max_distance = 20.0
		probe.set_meta("share", float(told[2]))
		_add(whole, probe, "Air")


# ---------------------------------------------------------------------------
# The wires at the finish

## From the foot of each pole to the bench. The one from the far pole is dug down under the track, and one sees where it goes in and comes up.
func _wires() -> void:
	var here: Node3D = _in("Wires")
	var places: Node3D = _in("Places")
	var bench: Transform3D = (places.get_node("BoxFinish") as Node3D).transform
	_look_close(Rect2(-1.0, -10.4, 3.6, 3.6))
	_look_close(Rect2(-0.4, -21.8, 1.6, 2.2))
	# The near eye: out of the back of the box, down behind the bench and along the rope.
	var eye: Array = _down_the_bench(bench, [Vector3(-0.262, 0.815, -0.262), Vector3(-0.262, 0.60, -0.285), Vector3(-0.255, 0.06, -0.31)])
	eye.append_array(_on_the_gravel([Vector2(1.504, -7.891), Vector2(1.35, -8.05), Vector2(1.25, -8.40), Vector2(0.70, -8.75), Vector2(0.10, -8.82), Vector2(-0.18, -8.95)]))
	_lead(here, "EyeLead", _marker(places.get_node("BoxFinish/Model/RaceTimeBox") as Node3D, "Cable_Sensor"), eye, _marker(places.get_node("FinishA/Model/RaceFinishA") as Node3D, "LeadOut"), WIRE, WIRE_BLACK, -10.0, 0.0)
	# The far eye: under the track, and up to the battery that stands under the bench.
	var near := Vector2(0.44, -9.68)
	var far := Vector2(0.34, -20.34)
	_dug_down("DugNear", near, 1)
	_dug_down("DugFar", far, 2)
	var out: Array = _on_the_gravel([Vector2(0.36, -20.97), Vector2(0.38, -20.68), far])
	_lead(here, "FarEyeLead", _marker(places.get_node("FinishB/Model/RaceFinishB") as Node3D, "LeadOut"), out.slice(0, -1), Transform3D(Basis.IDENTITY, out[-1]), WIRE, WIRE_BLACK, -10.0, 0.0)
	here.get_node("FarEyeLead").set_meta("loose_ends", [1])          # in the gravel
	var up: Array = _on_the_gravel([near, Vector2(0.46, -9.45), Vector2(0.54, -9.20), Vector2(0.80, -8.90), Vector2(1.40, -8.47), Vector2(1.48, -8.14), Vector2(1.62, -7.93), Vector2(1.72, -7.72)])
	up.append_array(_down_the_bench(bench, [Vector3(-0.125, 0.10, -0.19), Vector3(-0.135, 0.215, -0.115), Vector3(-0.180, 0.207, -0.068), Vector3(-0.207, 0.200, -0.058)]))
	_lead(here, "BatteryLead", Transform3D(Basis.IDENTITY, up[0]), up.slice(1, -1), Transform3D(Basis.IDENTITY, up[-1]), WIRE, WIRE_BLACK, -10.0, 0.0)
	here.get_node("BatteryLead").set_meta("loose_ends", [0, 1])      # in the gravel, and round the battery's post
	for part: Node in here.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).visibility_range_end = 40.0


## From the bench's own metres to the room's.
func _down_the_bench(bench: Transform3D, points: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for at: Vector3 in points:
		out.append(bench * at)
	return out


## Keeps the triangles of the ground that lie in here. height_at() is measured every quarter of a metre, and a wire is thinner than what it leaves out.
func _look_close(area: Rect2) -> void:
	for node: Node in _in("Ground").get_node("Pit").find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		var box: AABB = mesh.get_aabb()
		if str(node.name) == "Heap" or not area.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
			continue
		var told: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = told[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = told[Mesh.ARRAY_INDEX]
		var colours: PackedColorArray = told[Mesh.ARRAY_COLOR]
		var cover: PackedVector2Array = told[Mesh.ARRAY_TEX_UV]
		for t: int in range(0, index.size(), 3):
			var a: Vector3 = points[index[t]]
			var b: Vector3 = points[index[t + 1]]
			var c: Vector3 = points[index[t + 2]]
			var low := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)))
			var high := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))
			if low.x <= area.end.x and high.x >= area.position.x and low.y <= area.end.y and high.y >= area.position.y:
				_drawn.append([a, b, c, colours[index[t]], cover[index[t]]])


## The uppermost triangle there and how high it is: [height, which]. Where none was kept it is height_at().
func _drawn_at(x: float, z: float) -> Array:
	var best: float = -INF
	var which: int = -1
	for i: int in _drawn.size():
		var a: Vector3 = _drawn[i][0]
		var b: Vector3 = _drawn[i][1]
		var c: Vector3 = _drawn[i][2]
		var turn: float = (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		if absf(turn) < 0.0000001:
			continue
		var v: float = ((x - a.x) * (c.z - a.z) - (c.x - a.x) * (z - a.z)) / turn
		var w: float = ((b.x - a.x) * (z - a.z) - (x - a.x) * (b.z - a.z)) / turn
		var y: float = a.y + v * (b.y - a.y) + w * (c.y - a.y)
		if v >= -0.0001 and w >= -0.0001 and v + w <= 1.0001 and y > best:
			best = y
			which = i
	if which < 0:
		push_error("No ground was kept at %.2f, %.2f" % [x, z])
		return [_room.height_at(x, z), -1]
	return [best, which]


## A wire on the ground: soft bends through these places, and on the gravel at every tenth of a metre.
func _on_the_gravel(places: Array[Vector2]) -> Array[Vector3]:
	var flat: Array[Vector3] = []
	for at: Vector2 in places:
		flat.append(Vector3(at.x, 0, at.y))
	var bent: PackedVector3Array = _bent(flat, WIRE, -10.0)
	var out: Array[Vector3] = []
	for i: int in range(0, bent.size() - 1, 5):
		out.append(Vector3(bent[i].x, float(_drawn_at(bent[i].x, bent[i].z)[0]) + WIRE + 0.003, bent[i].z))
	var last: Vector3 = bent[bent.size() - 1]
	out.append(Vector3(last.x, float(_drawn_at(last.x, last.z)[0]) + WIRE + 0.003, last.z))
	return out


## What was shovelled back over a wire, and stamped on: longer the way it was dug than across. It looks as the ground beside it does.
func _dug_down(dug_name: String, at: Vector2, dice: int) -> void:
	const SIDE := 14
	var here: Array = _drawn_at(at.x, at.y)
	var like: Array = _drawn[int(here[1])] if int(here[1]) >= 0 else [null, null, null, Color(0.5, 0.45, 0.4, 1.0), Vector2.ZERO]
	var noise := FastNoiseLite.new()
	noise.seed = dice
	noise.frequency = 5.5
	noise.fractal_octaves = 2
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in SIDE + 1:
		for i: int in SIDE + 1:
			var from := Vector2(i, j) / SIDE * 2.0 - Vector2.ONE
			var place: Vector2 = at + from * Vector2(0.17, 0.30)
			var rough: float = noise.get_noise_2d(place.x, place.y)
			var inside: float = maxf(0.0, 1.0 - from.length_squared() * (1.0 + 0.5 * rough))
			var high: float = 0.058 * pow(inside, 0.8) * (0.85 + 0.6 * rough) - 0.012 * (1.0 - smoothstep(0.0, 0.2, inside))
			made.set_color(like[3])
			made.set_uv(like[4])
			made.set_uv2(Vector2(90.0, 0.0))
			made.add_vertex(Vector3(place.x, float(_drawn_at(place.x, place.y)[0]) + high, place.y))
	for j: int in SIDE:
		for i: int in SIDE:
			var k: int = j * (SIDE + 1) + i
			for corner: int in [k, k + 1, k + SIDE + 1, k + 1, k + SIDE + 2, k + SIDE + 1]:
				made.add_index(corner)
	made.generate_normals()
	made.set_material(_material("TrackGround"))
	var holder := Node3D.new()
	_add(_in("Wires"), holder, dug_name)
	var heap := MeshInstance3D.new()
	heap.mesh = made.commit()
	_add(holder, heap, "Spill")


## What can be pointed at. What each of them says or does is the play's.
func _finds() -> void:
	var finds := Node3D.new()
	_add(_in("Places"), finds, "Finds")
	for entry: Array in [["ReadCoffeeList", "race_coffee_list", Vector3(-55.045, F + 1.475, SOUTH - 0.03), 0.17, 2.0], ["LookExtinguisher", "race_extinguisher", Vector3(-53.50, F + 1.02, SOUTH - 0.10), 0.15, 1.9], ["PhoneJack", "race_phone_jack", Vector3(-54.015, F + 1.475, SOUTH - 0.03), 0.05, 1.9],
			["LookMap", "race_map", Vector3(EAST - 0.02, F + 1.50, 25.55), 0.34, 2.4], ["LookCups", "race_cups", Vector3(-57.75, F + 1.66, SOUTH - 0.10), 0.36, 2.4], ["LookHeap", "race_snow", _on_ground(-57.5, 31.0, 0.8), 1.4, 4.0], ["LookScreen", "race_screen", _on_ground(-47.0, -43.5, 1.6), 1.6, 5.0],
			["LookPipeEast", "race_pipe_east", _v((_plan["pipe"] as Array)[1] as Array), 0.34, 2.6], ["LookPipeWest", "race_pipe_west", _v((_plan["pipe"] as Array)[0] as Array), 0.34, 2.6], ["HutHole", "race_hut_hole", Vector3(EAST - 0.02, F + 0.34, 27.52), 0.06, 1.9]]:
		_spot(finds, entry[0] as String, "look", entry[1] as String, entry[2] as Vector3, float(entry[3]), float(entry[4]))


# ---------------------------------------------------------------------------
# What stops people. The height of the ground is no part of it: that is height_at()

func _wall(solid: Node, wall_name: String, a: Vector2, b: Vector2, high: float, thick: float, out: float = 0.0) -> void:
	var middle: Vector2 = (a + b) * 0.5 + (b - a).normalized().orthogonal() * out
	var base: float = minf(_room.height_at(a.x, a.y), _room.height_at(b.x, b.y)) - 1.5
	var top: float = maxf(_room.height_at(a.x, a.y), _room.height_at(b.x, b.y)) + high
	_solid(solid, wall_name, Vector3(a.distance_to(b) + thick, top - base, thick), Vector3(middle.x, (top + base) * 0.5, middle.y), rad_to_deg(-(b - a).angle()))


func _round(solid: Node, solid_name: String, at: Vector3, radius: float, high: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = high
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at + Vector3(0, high * 0.5 - 0.1, 0)
	_add(solid, collider, solid_name)


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	for i: int in LIMIT.size():
		_wall(solid, "Limit%02d" % i, LIMIT[i], LIMIT[(i + 1) % LIMIT.size()], 4.0, 0.5)
	# The ropes. Between two stakes there is a rope at one's hip.
	var runs: Array = _plan["fence"]
	for r: int in runs.size():
		var run: Array = runs[r]
		for i: int in run.size() - 1:
			var a := Vector2(float(run[i][0]), float(run[i][1]))
			var b := Vector2(float(run[i + 1][0]), float(run[i + 1][1]))
			if r == 0 and i >= run.size() - 4:
				continue
			_wall(solid, "Rope%d_%02d" % [r, i], a, b, 1.6, 0.12)
	# The piece a car goes through one day is one wall: the last four stakes.
	var whole: Array = (runs[0] as Array)[-4]
	_wall(solid, "CornerRope", Vector2(float(whole[0]), float(whole[1])), Vector2(10.45, -8.35), 1.6, 0.30)
	_wall(solid, "Gate", Vector2(3.55, -8.5), Vector2(10.45, -8.55), 1.6, 0.12)
	# The hut: its walls with the way in, and what stands along them.
	var y: float = HUT_LOW.y - 0.6
	var top: float = HUT_HIGH.y
	for entry: Array in [["HutSouth", Vector3(HUT_LOW.x, y, SOUTH), Vector3(HUT_HIGH.x, top, HUT_HIGH.z)], ["HutWest", Vector3(HUT_LOW.x, y, HUT_LOW.z), Vector3(WEST, top, HUT_HIGH.z)], ["HutEast", Vector3(EAST, y, HUT_LOW.z), Vector3(HUT_HIGH.x, top, HUT_HIGH.z)],
			["HutNorthA", Vector3(HUT_LOW.x, y, HUT_LOW.z), Vector3(DOOR.x, top, NORTH)], ["HutNorthB", Vector3(DOOR.y, y, HUT_LOW.z), Vector3(HUT_HIGH.x, top, NORTH)],
			["HutTable", Vector3(-57.86, F, NORTH), Vector3(-56.02, F + 0.75, NORTH + 0.80)], ["HutPew", Vector3(WEST, F, SOUTH - 0.42), Vector3(WEST + 2.46, F + 0.9, SOUTH)], ["HutCrate", Vector3(EAST - 0.40, F, 26.34), Vector3(EAST, F + 0.4, 26.94)], ["HutTins", Vector3(EAST - 0.50, F, 27.10), Vector3(EAST, F + 0.2, 27.40)],
			["HutFlags", Vector3(WEST, F, NORTH), Vector3(WEST + 0.48, F + 1.0, NORTH + 0.80)], ["HutRadiator", Vector3(WEST, F, 25.42), Vector3(WEST + 0.12, F + 0.62, 26.34)], ["HutShelf", Vector3(-54.56, F + 1.0, SOUTH - 0.215), Vector3(-53.86, F + 1.3, SOUTH)], ["HutExtinguisher", Vector3(-53.60, F + 0.7, SOUTH - 0.18), Vector3(-53.40, F + 1.3, SOUTH)],
			["HutPallets", Vector3(HUT_LOW.x + 1.0, F - 1.0, HUT_HIGH.z), Vector3(HUT_LOW.x + 2.4, F + 0.9, HUT_HIGH.z + 0.55)]]:
		_solid(solid, entry[0] as String, (entry[2] as Vector3) - (entry[1] as Vector3), ((entry[1] as Vector3) + (entry[2] as Vector3)) * 0.5, 0.0)
	_solid(solid, "Door_hut", Vector3(0.83, 2.0, 0.05), Vector3.ZERO, 0.0)
	for piece: String in ["ChairTable", "ChairDoor", "Stool"]:
		var thing: Node3D = _in("Things").get_node(piece) as Node3D
		_solid(solid, piece, Vector3(0.40, 0.8, 0.40), thing.position + Vector3(0, 0.4, 0), thing.rotation_degrees.y)
	_round(solid, "WaterButt", _on_ground(-52.48, 27.75), 0.32, 1.0)
	# The old snow, in three rounds
	for i: int in 3:
		var at: Vector3 = [Vector3(-59.9, 0, 31.7), Vector3(-57.4, 0, 31.6), Vector3(-55.0, 0, 31.5)][i]
		_round(solid, "Heap%d" % i, _on_ground(at.x, at.z), [1.5, 1.95, 1.5][i], 2.4)
	# Benches and barrels, and the screen that shook the gravel: the numbers of make_track.py
	for entry: Array in [[30.5, 1.2, 4.0, 3.4], [36.0, 0.8, -7.0, 2.7], [-23.6, 2.4, 58.0, 2.4], [-59.4, 22.6, 0.0, 1.6]]:
		_solid(solid, "Bench%d" % solid.get_child_count(), Vector3(float(entry[3]), 0.55, 0.44), _on_ground(float(entry[0]), float(entry[1]), 0.2), float(entry[2]))
	for at: Vector2 in [Vector2(-13.6, 2.9), Vector2(43.6, 1.6), Vector2(-51.2, 22.9)]:
		_round(solid, "Barrel%d" % solid.get_child_count(), _on_ground(at.x, at.y), 0.31, 1.0)
	_solid(solid, "Screen", Vector3(5.4, 4.0, 3.2), _on_ground(-47.0, -43.5, 1.6), 28.0)
	# Trees, tyres and the big stones inside the limit
	var ring := PackedVector2Array(LIMIT)
	for row: Array in _plan["trees"]:
		var at := Vector2(float(row[1]), float(row[3]))
		if Geometry2D.is_point_in_polygon(at, ring):
			_round(solid, "Tree%d" % solid.get_child_count(), Vector3(at.x, float(row[2]), at.y), 0.20 if int(row[0]) != 8 else 0.26, 3.0 if int(row[0]) != 8 else 0.6)
	var stood: int = 0
	for row: Array in _plan["small"]:
		var kind: String = (_plan["bits"] as Array)[int(row[0])]
		var at := Vector3(float(row[1]), float(row[2]), float(row[3]))
		if not Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), ring):
			continue
		var size: float = float(row[5])
		if kind.begins_with("Tyre") and at.y < _room.height_at(at.x, at.z) + 0.12:
			_round(solid, "Tyre%d" % solid.get_child_count(), at, (0.64 if kind == "TyreTractor" else 0.31) * size, 0.7)
			stood += 1
		elif kind.begins_with("Stone") and size > 0.5:
			_round(solid, "Stone%d" % solid.get_child_count(), at, 0.42 * size, 0.9 * size)
			stood += 1
	print("SOLID %d, of them %d tyres and stones" % [solid.get_child_count(), stood])
