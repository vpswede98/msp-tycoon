extends "res://tools/godot/place_kit.gd"
## Builds res://game/places/churchyard.tscn: the churchyard the morning after the first snow, November 2008.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_churchyard.gd
##
## This script is the source of the scene. The ground, the wall, the gate, the stones and the trees come from
## tools/blender/make_churchyard.py and are already where they belong. What is put here: the candles, the light, and people.
##
## In metres. The gate is at z 0, the road toward +z, the graves toward -z. One can walk x -7.5 .. 7.5, z -13 .. 3.2.

const SCENE := "res://game/places/churchyard.tscn"
const ENVIRONMENT := "res://game/places/churchyard_environment.tres"
const RoomScript := preload("res://game/places/churchyard_room.gd")
const FlameShader := preload("res://game/places/grave_flame.gdshader")

## The candles that burn when one comes, by stone. [across, out from the stone, which way it is turned, how much is left].
## Everybody puts theirs down where there is room, and the wind and the snow have moved some.
const CANDLES: Dictionary[String, Array] = {
	"A1": [[-0.21, 0.43, 12, 1.0], [0.16, 0.37, 80, 0.94]],
	"A2": [[0.18, 0.44, 200, 1.0]],
	"A3": [[-0.24, 0.40, 31, 1.0], [0.05, 0.52, 140, 0.90], [0.27, 0.36, 260, 1.0]],
	"A5": [[-0.15, 0.62, 45, 0.96], [0.19, 0.55, 310, 1.0]],
	"A6": [[0.13, 0.38, 15, 1.0]],
	"A7": [[-0.23, 0.39, 100, 1.0], [0.20, 0.46, 190, 0.92]],
	"A8": [[0.26, 0.41, 70, 0.98]],
	"B1": [[-0.14, 0.45, 220, 1.0], [0.23, 0.38, 15, 0.42]],
	"B2": [[0.29, 0.40, 125, 1.0]],
	"B4": [[-0.25, 0.37, 60, 0.95], [-0.10, 0.47, 5, 1.0], [0.21, 0.40, 280, 1.0]],
	"B5": [[-0.19, 0.43, 170, 1.0]],
	"B7": [[-0.16, 0.38, 240, 0.97], [0.22, 0.45, 33, 1.0]],
	"B8": [[-0.31, 0.58, 90, 1.0], [0.24, 0.71, 145, 0.94]],
	"C1": [[0.18, 0.41, 20, 1.0]],
	"C2": [[-0.22, 0.46, 300, 0.96], [0.17, 0.39, 110, 1.0]],
	"C3": [[-0.26, 0.38, 75, 1.0]],
	"C5": [[-0.24, 0.42, 10, 1.0], [0.02, 0.36, 215, 0.93], [0.25, 0.47, 160, 1.0]],
	"C6": [[0.20, 0.37, 35, 1.0]],
	"C7": [[-0.18, 0.40, 130, 0.38], [0.19, 0.44, 290, 1.0]],
	"C8": [[-0.27, 0.41, 55, 1.0]],
	"D1": [[-0.20, 0.39, 180, 1.0], [0.25, 0.46, 25, 0.95]],
	"D2": [[0.22, 0.42, 265, 1.0]],
	"D3": [[-0.17, 0.44, 95, 1.0], [0.20, 0.37, 340, 0.97]],
	"D4": [[-0.30, 0.40, 50, 1.0]],
	"D6": [[-0.23, 0.38, 205, 0.96], [0.18, 0.45, 80, 1.0]],
	"E1": [[-0.20, 0.36, 10, 1.0], [0.27, 0.43, 95, 0.92]], "E2": [[-0.05, 0.41, 150, 1.0], [0.25, 0.33, 20, 1.0]], "E3": [[-0.29, 0.34, 70, 0.95], [0.14, 0.44, 235, 1.0]],
	"E4": [[-0.17, 0.43, 300, 1.0], [0.21, 0.35, 45, 0.36]], "E5": [[0.02, 0.38, 115, 1.0], [0.33, 0.42, 190, 0.94]], "E6": [[-0.26, 0.40, 30, 1.0], [0.11, 0.35, 260, 0.97]],
	"E7": [[-0.12, 0.44, 85, 1.0], [0.24, 0.37, 170, 1.0]], "E8": [[-0.24, 0.34, 320, 0.40], [0.07, 0.42, 60, 1.0]], "E9": [[-0.19, 0.42, 200, 1.0], [0.28, 0.36, 15, 0.93]],
}
## The graves without a light: [the stone, across, out from it].
const OPEN: Dictionary[String, Array] = {"low": ["A4", 0.10, 0.40], "iron": ["B3", -0.12, 0.40], "number": ["C4", 0.13, 0.24], "leaning": ["D5", 0.09, 0.42]}
const REIJO: Dictionary[String, Vector2] = {"reijo_1": Vector2(2.84, -4.44), "reijo_2": Vector2(3.17, -4.49)}
const PEG_BLACK := Color("141517")   ## stove enamel, blacker than ink: it is read before the sun is up
const POOL := 0.42         ## how far the snow round a candle is lit, metres

var _ground: TriangleMesh
var _stones: Node3D


func _init() -> void:
	_begin("ChurchyardRoom")
	scene_root.set_script(RoomScript)
	for group: String in ["Churchyard", "Candles", "Lights", "Places"]:
		_group(group)
	_grounds()
	_words()
	_candles()
	_lights()
	_environment()
	_places()
	_collision()

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, SCENE)
	print("BUILD_CHURCHYARD result=%d nodes=%d candles=%d" % [result, _count(scene_root), (scene_root.get("candles") as Array).size()])
	scene_root.free()
	quit(0 if result == OK else 1)


func _grounds() -> void:
	var here: Node3D = _in("Churchyard")
	for entry: Array in [["churchyard_ground", "Ground"], ["churchyard_wall", "Wall"], ["churchyard_gate", "Gate"], ["churchyard_stones", "Stones"], ["churchyard_trees", "Trees"]]:
		_place(here, entry[0] as String, entry[1] as String, Vector3.ZERO)
	_stones = here.get_node("Stones") as Node3D
	# What is small or thin only makes the bounced light blotchy.
	for thing: String in ["Gate", "Stones"]:
		_quiet(here.get_node(thing))
	var ground: MeshInstance3D = here.get_node("Ground").find_child("Ground", true, false) as MeshInstance3D
	var to_scene: Transform3D = ground.transform
	_ground = TriangleMesh.new()
	_ground.create_from_faces(to_scene * ground.mesh.get_faces())


## Where the snow is, at a place, and which way it slopes.
func _on_snow(x: float, z: float) -> Array[Vector3]:
	# A hair beside the lines the model itself is made on.
	var hit: Dictionary = _ground.intersect_ray(Vector3(x + 0.0007, 4.0, z + 0.0007), Vector3.DOWN)
	if hit.is_empty():
		push_error("No ground at %.2f %.2f" % [x, z])
		return [Vector3(x, 0, z), Vector3.UP]
	var normal: Vector3 = hit["normal"]
	return [Vector3(x, (hit["position"] as Vector3).y, z), normal if normal.y > 0.0 else -normal]


func _stone(stone: String) -> Node3D:
	return _stones.find_child(stone, true, false) as Node3D


## The stone's place without its lean.
func _before(stone: String, across: float, out: float, turn: float) -> Transform3D:
	var part: Node3D = _stone(stone)
	var front: Vector3 = part.transform.basis.z
	var yaw: float = atan2(front.x, front.z)
	var at: Vector3 = part.transform.origin + Basis(Vector3.UP, yaw) * Vector3(across, 0, out)
	return _candle_at(at.x, at.z, turn)


func _candle_at(x: float, z: float, turn: float) -> Transform3D:
	var snow: Array[Vector3] = _on_snow(x, z)
	# It is pressed down a little, and leans half as much as the snow does.
	var up: Vector3 = (snow[1] + Vector3.UP).normalized()
	var side: Vector3 = up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(side, up, side.cross(up)).orthonormalized() * Basis(Vector3.UP, deg_to_rad(turn)), snow[0] - Vector3(0, 0.006, 0))


# ---------------------------------------------------------------------------
# What is cut in the stones

func _words() -> void:
	var gilt := Color("b79a5c")
	var his: Transform3D = _marker(_stones, "B6_Text")
	_label(_in("Churchyard"), "ReijoName", "REIJO KOSKELA", his * Transform3D(Basis.IDENTITY, Vector3(0, 0.030, 0.001)), 0.046, letter_font, gilt, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(_in("Churchyard"), "ReijoYear", "2003", his * Transform3D(Basis.IDENTITY, Vector3(0, -0.036, 0.001)), 0.040, letter_font, gilt, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)
	_label(_in("Churchyard"), "PegNumber", "114", _marker(_stones, "C4_Text") * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.001)), 0.043, print_bold, PEG_BLACK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, false)


# ---------------------------------------------------------------------------
# The candles

func _candles() -> void:
	var stand: Array[Transform3D] = []
	var left := PackedFloat32Array()
	for stone: String in CANDLES:
		for entry: Array in CANDLES[stone]:
			stand.append(_before(stone, float(entry[0]), float(entry[1]), float(entry[2])))
			left.append(float(entry[3]))
	scene_root.set("candles", stand)
	scene_root.set("candles_left", left)
	scene_root.set("body_mesh", _candle_body())
	scene_root.set("flame_mesh", _candle_flame())
	var flame := ShaderMaterial.new()
	flame.shader = FlameShader
	scene_root.set("flame_material", flame)
	var here: Node3D = _in("Candles")
	for group: String in ["Bodies", "Flames"]:
		var many := MultiMeshInstance3D.new()
		many.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(here, many, group)
	var pools := MeshInstance3D.new()
	pools.mesh = _pools(stand, left)
	pools.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(here, pools, "Pools")


## [radius, height, brightness, how far up in the flame] round an axis.
func _lathe(tool: SurfaceTool, rings: Array, sides: int, axis := Vector2.ZERO) -> void:
	for i: int in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var slope := Vector2(float(b[1]) - float(a[1]), float(a[0]) - float(b[0])).normalized()
		for k: int in sides:
			var corner: Array[Vector3] = []
			var normal: Array[Vector3] = []
			var colour: Array[Color] = []
			for pick: Array in [[a, k], [b, k], [b, k + 1], [a, k + 1]]:
				var turn: float = TAU * float(pick[1]) / float(sides)
				var ring: Array = pick[0]
				corner.append(Vector3(axis.x + float(ring[0]) * cos(turn), float(ring[1]), axis.y + float(ring[0]) * sin(turn)))
				normal.append(Vector3(slope.x * cos(turn), slope.y, slope.x * sin(turn)))
				colour.append(Color(float(ring[2]), float(ring[3]), 0) if ring.size() > 2 else Color.WHITE)
			for j: int in [0, 2, 1, 0, 3, 2]:
				tool.set_color(colour[j])
				tool.set_normal(normal[j])
				tool.add_vertex(corner[j])


## The candle of tools/blender/make_care_night_things.py, as it is seen from standing height: the pot and the tin lid.
func _candle_body() -> ArrayMesh:
	var pot := SurfaceTool.new()
	pot.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(pot, [[0.0262, 0.0], [0.0275, 0.004], [0.0284, 0.020], [0.0270, 0.030], [0.0284, 0.040], [0.0270, 0.049], [0.0284, 0.060], [0.0270, 0.079]], 12)
	var mesh: ArrayMesh = pot.commit()
	var lid := SurfaceTool.new()
	lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(lid, [[0.0258, 0.107], [0.0290, 0.108], [0.0290, 0.110], [0.0272, 0.118], [0.0215, 0.1205], [0.0190, 0.1275], [0.0060, 0.1292], [0.0, 0.1293]], 12)
	lid.commit(mesh)
	mesh.surface_set_material(0, _plain(Color("ddd8ca"), 0.45))
	var tin := StandardMaterial3D.new()
	tin.albedo_color = Color("a88f55")
	tin.metallic = 0.8
	tin.roughness = 0.4
	mesh.surface_set_material(1, tin)
	return mesh


func _candle_flame() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The clear plastic at the top, brightest at the height of the flame.
	_lathe(tool, [[0.0270, 0.079, 0.20, 0.0], [0.0281, 0.086, 0.36, 0.0], [0.0281, 0.094, 0.40, 0.0], [0.0266, 0.101, 0.28, 0.0], [0.0254, 0.108, 0.16, 0.0]], 12)
	return tool.commit()


## What each of them lays on the snow round it. The patches follow the snow.
func _pools(stand: Array[Transform3D], left: PackedFloat32Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells: int = 8
	for i: int in stand.size():
		var middle: Vector3 = stand[i].origin
		var rows: Array[PackedVector3Array] = []
		for j: int in cells + 1:
			var row := PackedVector3Array()
			for k: int in cells + 1:
				var off := Vector2(float(k) / float(cells) - 0.5, float(j) / float(cells) - 0.5) * 2.0 * POOL
				row.append(_on_snow(middle.x + off.x, middle.z + off.y)[0] + Vector3(0, 0.006, 0))
			rows.append(row)
		for j: int in cells:
			for k: int in cells:
				for pick: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
					tool.set_color(Color(1, 1, 1, left[i]))
					tool.set_uv(Vector2(float(k + pick.x), float(j + pick.y)) / float(cells))
					tool.add_vertex(rows[j + pick.y][k + pick.x])
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.10, 0.28, 0.58, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.80), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.albedo_color = Color(0.60, 0.33, 0.115, 0.60)
	material.disable_fog = true
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	# Low, among the graves: what many small flames together lay on the stones and on whoever walks there.
	var at: Array[Vector2] = [Vector2(-3.1, -2.0), Vector2(4.4, -4.7), Vector2(-2.3, -4.6), Vector2(2.5, -8.9), Vector2(-4.6, -8.8)]
	for i: int in at.size():
		var light: OmniLight3D = _omni("PathLight%d" % (i + 1), Vector3(at[i].x, 0.35, at[i].y), Color("ffb56b"), 0.16, 2.6, false, 0.0)
		light.light_indirect_energy = 0.0
		light.light_specular = 0.0
	# Where the sun is going to come up, in the gap in the wood toward the village. It lights nothing yet but the sky.
	var dawn := DirectionalLight3D.new()
	dawn.light_color = Color("d99a6c")
	dawn.light_energy = 0.5
	dawn.light_angular_distance = 0.0
	dawn.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	dawn.shadow_enabled = false
	_add(_in("Lights"), dawn, "Dawn")
	dawn.look_at_from_position(Vector3(-0.616, 0.018, -0.788) * 10.0, Vector3.ZERO, Vector3.UP)


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("1b2a42")
	sky_material.sky_horizon_color = Color("6b7c92")
	sky_material.ground_horizon_color = Color("6b7c92")
	sky_material.ground_bottom_color = Color("141b26")
	sky_material.sky_curve = 0.12
	sky_material.sun_angle_max = 35.0
	sky_material.sun_curve = 0.35
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = true
	env.sdfgi_energy = 2.2   # snow gives back nearly all it gets
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.010
	env.volumetric_fog_albedo = Color("aab6c6")
	env.volumetric_fog_length = 40.0
	ResourceSaver.save(env, ENVIRONMENT)
	scene_root.set("environment", load(ENVIRONMENT))
	scene_root.set_meta("environment", load(ENVIRONMENT))


# ---------------------------------------------------------------------------
# Where people are, and what stops them

## A person's marker has +Z the way they face. For the player and cameras it is -Z.
func _places() -> void:
	var places: Node3D = _in("Places")
	var marks: Dictionary[String, Transform3D] = {
		"PlayerStart": _at(-0.35, 0, 1.7, -4.0),
		"StandMarja": _at(2.75, _on_snow(2.75, -3.95)[0].y, -3.95, 172.0),
		"CameraGate": _at(-0.35, 1.62, 1.7, -4.0),
	}
	for spot: String in REIJO:
		marks[spot] = _candle_at(REIJO[spot].x, REIJO[spot].y, 24.0 if spot == "reijo_1" else 160.0)
	for spot: String in OPEN:
		marks[spot] = _before(OPEN[spot][0] as String, float(OPEN[spot][1]), float(OPEN[spot][2]), 40.0)
	for mark: String in marks:
		var node := Marker3D.new()
		node.transform = marks[mark]
		_add(places, node, mark)
	for spot: String in OPEN:
		# Whoever means a grave looks at the stone, at the snow in front of it or at where the candle would stand. The room lets the stone itself answer too.
		var use: Interactable = _spot(places.get_node(spot), "UseGrave", "grave", spot, Vector3.ZERO, 0.60, 2.8) as Interactable
		use.enabled = false
		var stone: Node3D = _stone(OPEN[spot][0] as String)
		var front: Vector3 = stone.transform.basis.z
		var upright := Basis(Vector3.UP, atan2(front.x, front.z))
		var middle: Vector3 = stone.transform.origin + upright * Vector3(float(OPEN[spot][1]) * 0.5, 0, float(OPEN[spot][2]) * 0.5)
		middle.y = marks[spot].origin.y + 0.15
		use.transform = marks[spot].affine_inverse() * Transform3D(upright, middle)
	var start := Marker3D.new()
	start.transform = marks["PlayerStart"]
	_add(scene_root, start, "Start")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	# [name, lowest corner, highest corner]. The last four are where the walk ends, behind stones and past the road's edge.
	for entry: Array in [
			["Floor", Vector3(-14, -0.4, -16), Vector3(14, 0.02, 5)],
			["WallLeft", Vector3(-14, 0, -0.30), Vector3(-0.93, 1.3, 0.30)], ["WallRight", Vector3(0.93, 0, -0.30), Vector3(14, 1.3, 0.30)],
			["EndWest", Vector3(-8.0, 0, -14), Vector3(-7.5, 2.5, 4)], ["EndEast", Vector3(7.5, 0, -14), Vector3(8.0, 2.5, 4)],
			["EndNorth", Vector3(-8, 0, -13.5), Vector3(8, 2.5, -13.0)], ["EndSouth", Vector3(-8, 0, 3.2), Vector3(8, 2.5, 3.7)]]:
		var low: Vector3 = entry[1] as Vector3
		var high: Vector3 = entry[2] as Vector3
		_solid(solid, entry[0] as String, high - low, (low + high) * 0.5, 0.0)
	# The leaves. The left one is where it ends up when somebody has pushed it.
	for entry: Array in [["LeafL", 85.0, 1.0], ["LeafR", -11.0, -1.0]]:
		var turn: float = float(entry[1])
		var side: float = float(entry[2])
		_solid(solid, entry[0] as String, Vector3(0.90, 1.2, 0.05), Vector3(-side * 0.955, 0.6, 0) + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(side * 0.46, 0, 0), turn)
	for stone: String in CANDLES.keys() + ["A4", "B3", "B6", "C4", "D5"]:
		if stone.begins_with("E"):
			continue
		var part: MeshInstance3D = _stone(stone) as MeshInstance3D
		var box: AABB = part.mesh.get_aabb()
		if box.size.z > 0.8:   # a kerb can be stepped over, the stone cannot
			box.end = Vector3(box.end.x, box.end.y, 0.16)
		var front: Vector3 = part.transform.basis.z
		_solid(solid, "Stone" + stone, box.size, part.transform * box.get_center(), rad_to_deg(atan2(front.x, front.z)))
	scene_root.set_meta("walls", PackedStringArray())
