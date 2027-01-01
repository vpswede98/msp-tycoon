extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/roof.tscn, the roof on Storgatan in January 2009, and res://game/places/roof_dish_garage.tscn,
## the other dish on its arm for the front of the garage.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_roof.gd
##
## This script is the source of both scenes. The house, the town and what stands on the roof come from tools/blender/make_roof.py
## and are already where they belong. What is put here: the work with the dish, the cable, the light, where people stand,
## and what stops them.
##
## In metres. x along the ridge and Storgatan, +z over the street (south-west), the deck of the bridge is y 0 and the pavement
## y -9.64. One can walk x -5.95 .. 4.35 on the bridge. The office is 0.48 further in and 9.48 lower than its own numbers.

const SCENE := "res://game/places/roof.tscn"
const GARAGE_SCENE := "res://game/places/roof_dish_garage.tscn"
const ENVIRONMENT := "res://game/places/roof_environment.tres"
const RoomScript := preload("res://game/places/roof_room.gd")
const SkyShader := preload("res://game/materials/shaders/roof_sky.gdshader")
const AIR: PackedStringArray = ["RoofTown", "RoofWindows", "RoofSmoke", "RoofNear", "RoofSnow", "RoofRope", "RoofSkaters"]

## The numbers of tools/blender/make_roof.py and roof_town.py.
const MAST := Vector2(-6.32, -0.12)
const DISH_Y := 1.41
const EYE := Vector3(-5.7, 1.6, -0.3)
const AIM_TURN := 15.0
const AIM_FAR := 480.0
const GARAGE_GROUND := -2.6
const GARAGE_YAW := 114.0
const HATCH := Vector2(2.55, -1.14)
const DECK_LOW := Vector2(-7.40, -0.66)
const DECK_HIGH := Vector2(4.70, -0.06)
const LINE_POSTS: Array[float] = [-5.18, -2.90, -0.55, 1.75]
const CABLE_BLACK := Color("141516")
const CABLE_THICK := 0.0031
const CABLE_POSTS := 3             ## the posts of the line that it follows before it goes under the bridge
const CABLE_EDGE: Array[float] = [1.26, 1.72]
const BODY := 0.24                 ## how wide the player is, from the middle

var _torch_at: Vector3


func _init() -> void:
	_begin("RoofRoom")
	scene_root.set_script(RoomScript)
	for group: String in ["Town", "Own", "Work", "Rope", "Far", "Light", "Places", "Interactables"]:
		_group(group)
	_torch_at = _garage(Vector3(-0.35, 2.36, 3.25))
	_place(_in("Town"), "roof_town", "Houses", Vector3.ZERO)
	_place(_in("Own"), "roof_house", "House", Vector3.ZERO)
	_place(_in("Own"), "roof_things", "Things", Vector3.ZERO)
	for group: String in ["Town", "Own"]:
		for model: Node in _in(group).get_children():
			_quiet(model)
	# Of the town only what stands between us and the sun throws a shadow, and nobody sees that part of it.
	for part: Node in _in("Town").find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part.name == "TownShade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_in("Town").find_child("SnowSkaters", true, false) as MeshInstance3D).custom_aabb = AABB(Vector3(-128, -12, -32), Vector3(164, 6, 112))
	_work()
	_cable_down()
	_rope()
	_far_away()
	_lights()
	_environment()
	_places()
	_interactables()
	_collision()
	var materials: Array[ShaderMaterial] = []
	for air: String in AIR:
		materials.append(_material(air) as ShaderMaterial)
	scene_root.set("materials", materials)
	var good: bool = _save(SCENE, "BUILD_ROOF")
	scene_root.free()
	_begin("RoofDishGarage")
	_garage_dish()
	good = _save(GARAGE_SCENE, "BUILD_ROOF_DISH_GARAGE") and good
	scene_root.free()
	quit(0 if good else 1)


func _save(to: String, word: String) -> bool:
	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, to)
	print("%s result=%d nodes=%d" % [word, result, _count(scene_root)])
	return result == OK


static func _tin(z: float) -> float:
	return -0.14 - 0.70 * absf(z)


## A place by the garage: across its front, up from the ground, out from the middle of it.
func _garage(at: Vector3) -> Vector3:
	var turn: float = deg_to_rad(AIM_TURN)
	var middle := Vector3(EYE.x - cos(turn) * AIM_FAR, GARAGE_GROUND, EYE.z + sin(turn) * AIM_FAR)
	return middle + Basis(Vector3.UP, deg_to_rad(GARAGE_YAW)) * (at - Vector3(0, 0, 3.2))


# ---------------------------------------------------------------------------
# The dish

func _work() -> void:
	var work: Node3D = _in("Work")
	_place(work, "roof_holder", "Holder", Vector3.ZERO)
	_quiet(work.get_node("Holder"))
	var pivot := Vector3(MAST.x, DISH_Y, MAST.y)
	var way: Vector3 = (_torch_at - pivot).normalized()
	var turn := Node3D.new()
	turn.position = pivot
	turn.rotation.y = atan2(way.x, way.z)
	turn.set_meta("yaw", turn.rotation.y)
	_add(work, turn, "DishSide")
	var lift := Node3D.new()
	lift.rotation.x = -asin(way.y)
	lift.set_meta("pitch", lift.rotation.x)
	_add(turn, lift, "DishUp")
	_place(lift, "radio_dish_dent", "Dish", Vector3.ZERO)
	_only(lift, "Sight", "Notch", Vector3.ZERO)
	_only(turn, "Saddle", "Saddle", Vector3.ZERO)
	_only(turn, "BoltSide", "BoltSide", Vector3(0, 0.026, -0.0297))
	_only(lift, "BoltUp", "BoltUp", Vector3(0.0608, 0.006, 0.034))
	# Where an eye has to be for the notch and the other dish to come together.
	var eye := Marker3D.new()
	eye.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.1685, -0.62))
	_add(lift, eye, "Sight")
	var plug: Node3D = _place(lift, "rj45_plug", "TapePlug", Vector3.ZERO)
	plug.transform = _marker(lift.get_node("Dish") as Node3D, "Port_01", lift)


## One part of roof_sight.glb by itself.
func _only(parent: Node3D, part: String, node_name: String, at: Vector3) -> void:
	var model: Node = (load(MODELS + "roof_sight.glb") as PackedScene).instantiate()
	var source := model.find_child(part, true, false) as MeshInstance3D
	var piece := MeshInstance3D.new()
	piece.mesh = source.mesh
	piece.position = at
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_add(parent, piece, node_name)
	model.free()


## Down the pipe, along the ridge from post to post, under the bridge and over the frame into the attic.
func _cable_down() -> void:
	var work: Node3D = _in("Work")
	var out := Vector3(0.45, 0, -0.893)
	var middle := Vector3(MAST.x, 0, MAST.y)
	var points: Array[Vector3] = []
	var ties: Array[Vector3] = []
	for step: Array in [[1.13, 0.0246], [0.99, 0.040], [0.89, 0.040], [0.77, 0.0246], [0.65, 0.040], [0.55, 0.040], [0.47, 0.0250], [0.405, 0.0300]]:
		points.append(middle + out * float(step[1]) + Vector3(0, float(step[0]), 0))
		if float(step[1]) < 0.028:
			ties.append(Vector3(MAST.x, float(step[0]), MAST.y))
	points.append_array([Vector3(-6.285, 0.27, -0.118), Vector3(-6.20, 0.115, -0.066), Vector3(-6.02, 0.050, -0.052), Vector3(-5.60, 0.040, -0.050)] as Array[Vector3])
	for i: int in CABLE_POSTS:
		var x: float = LINE_POSTS[i]
		points.append(Vector3(x - 0.07, 0.050, -0.0440))
		points.append(Vector3(x + 0.07, 0.050, -0.0440))
		if i < CABLE_POSTS - 1:
			var gap: float = LINE_POSTS[i + 1] - x
			points.append(Vector3(x + gap * 0.30, 0.034 - 0.004 * float(i), -0.050))
			points.append(Vector3(x + gap * 0.62, 0.027 + 0.004 * float(i), -0.052))
	# Under the bridge where nobody treads on it, along its other edge where one sees it against the snow, behind the foot of the
	# rail, and over the frame of the hatch.
	points.append_array([Vector3(0.10, 0.030, -0.050), Vector3(0.62, 0.026, -0.050), Vector3(1.02, 0.028, -0.046), Vector3(1.10, -0.045, -0.047), Vector3(1.14, -0.085, -0.16), Vector3(1.17, -0.095, -0.50), Vector3(1.20, -0.055, -0.655),
			Vector3(CABLE_EDGE[0] - 0.02, -0.010, -0.6680), Vector3(CABLE_EDGE[0] + 0.02, -0.008, -0.6680), Vector3(1.40, -0.046, -0.684), Vector3(1.58, -0.050, -0.688), Vector3(CABLE_EDGE[1] - 0.02, -0.008, -0.6680), Vector3(CABLE_EDGE[1] + 0.02, -0.010, -0.6680),
			Vector3(1.88, -0.028, -0.6720), Vector3(1.97, -0.018, -0.6695), Vector3(2.07, -0.016, -0.6695), Vector3(2.13, -0.036, -0.690), Vector3(2.19, -0.150, -0.750), Vector3(2.235, -0.320, -0.825), Vector3(2.262, -0.465, -0.892),
			Vector3(2.273, -0.562, -0.955), Vector3(2.277, -0.70, -1.005), Vector3(2.28, -1.20, -1.03), Vector3(2.27, -1.9, -1.06), Vector3(2.24, -2.7, -1.03)] as Array[Vector3])
	scene_root.set("cable_way", PackedVector3Array(points))
	_hang(work, "Cable", points, CABLE_THICK).set_meta("loose_ends", [1])   # it goes on in the attic
	_hang(work, "TapeLoop", [points[0] + Vector3(0, 0.2, 0), points[0]], CABLE_THICK)
	var cable: Node3D = work.get_node("Cable") as Node3D
	var black: Material = _material("BlackPlastic")
	for i: int in ties.size():
		# Drawn tight round the pipe and the cable together.
		var round_both: Array[Vector3] = []
		for k: int in 25:
			var d: Vector3 = out.normalized().rotated(Vector3.UP, TAU * float(k) / 24.0)
			var lean: float = absf(angle_difference(TAU * float(k) / 24.0, 0.0))
			var far: float = 0.0222 if lean > 0.62 else lerpf(0.0290, 0.0240, lean / 0.62)
			round_both.append(ties[i] + d * far)
		_hang(cable, "TapeTie%d" % (i + 1), round_both, 0.0013).set_meta("loose_ends", [0, 1])   # a ring
		var lock: Vector3 = ties[i] + out.normalized().rotated(Vector3.UP, 1.1) * 0.0245
		_box(cable, "TapeLock%d" % (i + 1), Vector3(0.0050, 0.0062, 0.0050), lock, black)
		_box(cable, "TapeEnd%d" % (i + 1), Vector3(0.0009, 0.0034, 0.030), lock + Vector3(0.002, 0.004, -0.014), black).rotation_degrees = Vector3(18.0 - 14.0 * float(i), 12, 0)
	for i: int in CABLE_EDGE.size():
		_box(cable, "TapeEdge%d" % (i + 1), Vector3(0.0050, 0.046, 0.0020), Vector3(CABLE_EDGE[i], -0.020, -0.6722), black)
		_box(cable, "TapeEdgeEnd%d" % (i + 1), Vector3(0.0034, 0.0010, 0.034), Vector3(CABLE_EDGE[i] + 0.002, 0.004, -0.678), black).rotation_degrees = Vector3(24.0 - 40.0 * float(i), 14, 0)
	for i: int in CABLE_POSTS:
		var at := Vector3(LINE_POSTS[i], 0.050, -0.0385)
		_box(cable, "TapePost%d" % (i + 1), Vector3(0.0050, 0.0050, 0.024), at, black)
		_box(cable, "TapePostEnd%d" % (i + 1), Vector3(0.0030, 0.030, 0.0012), at + Vector3(0.004, 0.012, -0.012), black).rotation_degrees = Vector3(-18, 0, 22.0 - 15.0 * float(i))


## A cable that is where its points say. Those of the kit stay above the floor of a room, and here there is none.
func _hang(parent: Node, cable_name: String, points: Array[Vector3], radius: float) -> CableRun:
	var cable := CableRun.new()
	cable.points = PackedVector3Array(points)
	cable.radius = radius
	cable.colour = CABLE_BLACK
	_add(parent, cable, cable_name)
	return cable


func _rope() -> void:
	var here: Node3D = _in("Rope")
	_place(here, "roof_hook", "Hook", Vector3(1.6, 0.16, -0.032))
	_quiet(here.get_node("Hook"))
	var rope := MeshInstance3D.new()
	rope.material_override = _material("RoofRope")
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(here, rope, "Rope")


func _far_away() -> void:
	var torch := MeshInstance3D.new()
	torch.mesh = QuadMesh.new()
	torch.material_override = (_material("RoofTorch") as ShaderMaterial).duplicate() as ShaderMaterial
	torch.position = _torch_at
	torch.set_meta("rest", _torch_at)
	torch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	torch.visible = false
	_add(_in("Far"), torch, "Torch")


## The other dish, on an arm on a wall. The wall is z -0.24, the pipe stands at z 0 and the dish looks along +Z.
func _garage_dish() -> void:
	_place(scene_root, "roof_holder_garage", "Holder", Vector3.ZERO)
	var turn := Node3D.new()
	_add(scene_root, turn, "DishSide")
	var lift := Node3D.new()
	_add(turn, lift, "DishUp")
	_place(lift, "radio_dish", "Dish", Vector3.ZERO)
	for part: Node in [scene_root.get_node("Holder"), lift.get_node("Dish")]:
		_quiet(part)


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 26.0
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_fade_start = 0.85
	# The same soft edge everywhere. With a real sun's width the shadow of a spruce across the snow is only a grey smear, and grainy.
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 2.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_add(_in("Light"), sun, "Sun")
	# The bulb in the attic. It is seen on the frame and the lid, and on whoever climbs down.
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("ffb063")
	bulb.light_energy = 0.55
	bulb.omni_range = 3.4
	bulb.omni_attenuation = 1.3
	bulb.light_size = 0.03
	bulb.light_specular = 0.6
	bulb.shadow_enabled = true
	bulb.position = Vector3(HATCH.x + 0.03, -1.55, HATCH.y + 0.02)
	_add(_in("Light"), bulb, "Attic")


func _environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.4
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 1.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.14
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.35
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

func _places() -> void:
	var places: Node3D = _in("Places")
	# A marker for the player looks along its -Z: a yaw of 90 is along the ridge to the chimney.
	var marks: Dictionary[String, Transform3D] = {
		"StandPlayer": _at(1.70, 0, -0.36, 84.0),
		"StandChimney": _at(-5.62, 0, -0.38, 104.0),
		"StandHatch": _at(2.50, 0, -0.34, -4.0),
		"LookGarage": Transform3D(Basis.IDENTITY, _torch_at),
	}
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	var start := Marker3D.new()
	start.transform = marks["StandPlayer"]
	_add(scene_root, start, "Start")


## All but the hatch are switched off until the play switches them on.
func _interactables() -> void:
	var here: Node3D = _in("Interactables")
	var front: float = 0.01
	var dish: Node3D = _in("Work").get_node("DishSide") as Node3D
	var spots: Array = [
		["UseHatch", "hatch", Vector3(HATCH.x, _tin(HATCH.y) + 0.12, HATCH.y), 0.42, 3.0],
		["UseBand1", "band", Vector3(-5.72, 0.94, front), 0.17, 1.9],
		["UseBand2", "band", Vector3(-5.72, 0.60, front), 0.17, 1.9],
		["UseDish", "dish", dish.position + dish.basis * Vector3(0, 0, 0.09), 0.21, 1.9],
		["UseBolts", "bolts", dish.position + dish.basis * Vector3(0.02, 0, -0.045), 0.10, 1.7],
		["UseCable", "cable", Vector3(MAST.x + 0.01, 1.17, MAST.y - 0.02), 0.11, 1.9],
	]
	for entry: Array in spots:
		var target: String = {"UseBand1": "1", "UseBand2": "2"}.get(entry[0], "roof") as String
		var spot: Node3D = _spot(here, entry[0] as String, entry[1] as String, target, entry[2] as Vector3, float(entry[3]), float(entry[4]))
		spot.set("enabled", entry[0] == "UseHatch")
	(here.get_node("UseBolts") as Node3D).set("priority", 0)


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	# [name, lowest corner, highest corner]. The walls stand where the rail and the ridge are, and higher than anybody jumps.
	var west: float = -5.95 - BODY
	var east: float = 4.35 + BODY
	for entry: Array in [
			["Bridge", Vector3(-8.0, -0.4, -1.4), Vector3(5.4, 0.0, 0.7)],
			["Rail", Vector3(-8.0, 0, -1.3), Vector3(5.4, 3.2, DECK_LOW.y + 0.02)],
			["Ridge", Vector3(-8.0, 0, DECK_HIGH.y + 0.16), Vector3(5.4, 3.2, 0.7)],
			["Chimney", Vector3(-6.15, 0, 0.0), Vector3(-5.25, 1.3, 0.95)],
			["EndWest", Vector3(west - 0.5, 0, -1.3), Vector3(west, 3.2, 0.7)],
			["EndEast", Vector3(east, 0, -1.3), Vector3(east + 0.5, 3.2, 0.7)]]:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	scene_root.set_meta("walls", PackedStringArray())
