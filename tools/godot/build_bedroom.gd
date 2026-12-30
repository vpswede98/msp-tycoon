extends SceneTree
## Builds res://game/places/bedroom.tscn: the owner's bedroom, seen once, in the night of the power cut.
##
##   godot --headless --path . --script res://tools/godot/build_bedroom.gd
##
## In metres: x from -1.35 (the wall the bed stands against) to 1.35 (the window), z from -1.75 (the
## wall behind the pillow) to 1.75 (the door), the ceiling at 2.40. The house is a villa from the
## seventies, and this was somebody's room before: nobody has changed the wallpaper.
## What the display of the phone falls on is what is seen. The rest is only felt.

const MODELS := "res://assets/models/"
const MATERIALS := "res://game/materials/"
const RoomScript := preload("res://game/places/bedroom_room.gd")
const MobileScript := preload("res://game/devices/mobile_view.gd")
const InteractableScript := preload("res://game/interact/interactable.gd")

const TABLE := Vector3(-0.03, 0.0, -1.55)
const TABLE_TOP := 0.52
const PHONE := Vector3(-0.095, TABLE_TOP + 0.0012, -1.445)
const BOOK := Vector3(0.095, TABLE_TOP, -1.49)
const COLD := Color("a9cbe0")
const HIGH := 2.40
const ONLY_THE_PHONE := 2

var scene_root: Node3D


func _init() -> void:
	scene_root = Node3D.new()
	scene_root.name = "Bedroom"
	_shell()
	_things()
	_phone()
	_lights()
	var eyes := Camera3D.new()
	eyes.near = 0.03
	eyes.far = 20.0
	eyes.fov = 68.0
	eyes.position = Vector3(-0.66, 0.735, -1.34)
	_add(scene_root, eyes, "Eyes")
	scene_root.set_script(RoomScript)
	scene_root.set("environment", _environment())
	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, "res://game/places/bedroom.tscn")
	print("BUILD_BEDROOM result=%d" % result)
	scene_root.free()
	quit(0 if result == OK else 1)


func _add(parent: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = scene_root


func _plain(colour: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	return material


func _material(material_name: String, fallback: Color) -> Material:
	var path: String = MATERIALS + material_name + ".tres"
	return load(path) as Material if ResourceLoader.exists(path) else _plain(fallback)


## A box from its lowest to its highest corner.
func _span(parent: Node, node_name: String, low: Vector3, high: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = high - low
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = (low + high) * 0.5
	if material is ShaderMaterial and str((material as ShaderMaterial).shader.resource_path).contains("wallpaper"):
		part.set_instance_shader_parameter("middle", part.position)
	_add(parent, part, node_name)


## A model, or a plain box of its size while there is none: [low, high] from its origin.
func _place(parent: Node, file: String, node_name: String, at: Vector3, yaw: float, low: Vector3, high: Vector3) -> Node3D:
	var path: String = MODELS + file + ".glb"
	if not ResourceLoader.exists(path):
		var stand_in := Node3D.new()
		stand_in.position = at
		stand_in.rotation_degrees.y = yaw
		_add(parent, stand_in, node_name)
		_span(stand_in, "Box", low, high, _plain(Color("a7a8a4")))
		return stand_in
	var model: Node3D = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	model.position = at
	model.rotation_degrees.y = yaw
	_add(parent, model, node_name)
	return model


func _shell() -> void:
	var room := Node3D.new()
	_add(scene_root, room, "Room")
	var paper: Material = _material("BedroomWallpaper", Color("a39a80"))
	var out: float = 0.12
	_span(room, "WallHead", Vector3(-1.35 - out, 0, -1.75 - out), Vector3(1.35 + out, HIGH, -1.75), paper)
	_span(room, "WallFoot", Vector3(-1.35 - out, 0, 1.75), Vector3(1.35 + out, HIGH, 1.75 + out), paper)
	_span(room, "WallBed", Vector3(-1.35 - out, 0, -1.75), Vector3(-1.35, HIGH, 1.75), paper)
	# Round the window: 1.00 wide, 1.10 high.
	_span(room, "WallUnder", Vector3(1.35, 0, -1.75), Vector3(1.35 + out, 0.95, 1.75), paper)
	_span(room, "WallOver", Vector3(1.35, 2.05, -1.75), Vector3(1.35 + out, HIGH, 1.75), paper)
	_span(room, "WallLeft", Vector3(1.35, 0.95, -1.75), Vector3(1.35 + out, 2.05, -0.60), paper)
	_span(room, "WallRight", Vector3(1.35, 0.95, 0.40), Vector3(1.35 + out, 2.05, 1.75), paper)
	_span(room, "Ceiling", Vector3(-1.47, HIGH, -1.87), Vector3(1.47, HIGH + 0.1, 1.87), _material("BedroomCeiling", Color("c9c5b8")))
	_span(room, "Floor", Vector3(-1.47, -0.1, -1.87), Vector3(1.47, 0, 1.87), _material("BedroomFloor", Color("8a7a5c")))


func _things() -> void:
	var things := Node3D.new()
	_add(scene_root, things, "Things")
	_place(things, "bedroom_window", "Window", Vector3(1.35, 0.95, -0.10), 0.0, Vector3(0.05, 0, -0.5), Vector3(0.09, 0.05, 0.5))
	_place(things, "bedroom_trim", "Trim", Vector3.ZERO, 0.0, Vector3(1.33, 0, -1.75), Vector3(1.35, 0.07, 1.75))
	_place(things, "bedroom_bed", "Bed", Vector3(-0.825, 0, -0.73), 0.0, Vector3(-0.525, 0, -1.01), Vector3(0.525, 0.50, 1.01))
	_place(things, "bedroom_pillow", "Pillow", Vector3(-0.90, 0.50, -1.42), 0.0, Vector3(-0.35, 0, -0.27), Vector3(0.35, 0.12, 0.27))
	_place(things, "bedroom_duvet_over", "DuvetOver", Vector3(-0.825, 0.50, -0.73), 0.0, Vector3(-0.56, 0, -0.35), Vector3(0.56, 0.22, 1.03))
	_place(things, "bedroom_duvet_aside", "DuvetAside", Vector3(-0.825, 0.50, -0.73), 0.0, Vector3(-0.52, 0, -0.2), Vector3(-0.10, 0.28, 1.03))
	_place(things, "bedroom_table", "Table", TABLE, 0.0, Vector3(-0.21, 0, -0.18), Vector3(0.21, TABLE_TOP, 0.19))
	var lamp: Node3D = _place(things, "bedroom_lamp", "Lamp", TABLE + Vector3(0.045, TABLE_TOP, -0.105), 0.0, Vector3(-0.06, 0, -0.06), Vector3(0.06, 0.34, 0.06))
	_spot(things, "UseLamp", "lamp", lamp.position + Vector3(0, 0.17, 0), 0.10, 1.4)
	_place(things, "bedroom_clock", "ClockRadio", TABLE + Vector3(-0.110, TABLE_TOP, -0.115), 24.0, Vector3(-0.09, 0, -0.05), Vector3(0.09, 0.055, 0.05))
	var glass: Node3D = _place(things, "bedroom_glass", "Glass", BOOK + Vector3(0.022, 0.0395, 0.045), 0.0, Vector3(-0.034, 0, -0.034), Vector3(0.034, 0.11, 0.034))
	for part: Node in glass.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if glass.scene_file_path != "":
		scene_root.set_editable_instance(glass, true)
	_place(things, "bedroom_book", "Book", BOOK, 7.0, Vector3(-0.05, 0, -0.03), Vector3(0.05, 0.02, 0.03))
	_place(things, "bedroom_radiator", "Radiator", Vector3(1.30, 0.16, -0.10), 0.0, Vector3(-0.04, 0, -0.45), Vector3(0.04, 0.55, 0.45))
	_place(things, "bedroom_floor_things", "OnTheFloor", Vector3(0.25, 0, -0.40), 0.0, Vector3(-0.2, 0, -0.3), Vector3(0.5, 0.05, 0.3))
	_place(things, "kitchen_chair", "Chair", Vector3(0.98, 0, 0.92), -112.0, Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.85, 0.2))
	_place(things, "bedroom_fleece", "Fleece", Vector3(0.98, 0, 0.92), -112.0, Vector3(-0.2, 0.5, -0.22), Vector3(0.2, 0.9, -0.16))
	_place(things, "bedroom_wardrobe", "Wardrobe", Vector3(-0.90, 0, 1.45), 0.0, Vector3(-0.45, 0, -0.30), Vector3(0.45, 2.02, 0.30))


func _phone() -> void:
	var phone := Node3D.new()
	phone.set_script(MobileScript)
	phone.position = PHONE
	# Put down by somebody lying in bed: its lower end toward the pillow, not quite.
	phone.rotation_degrees.y = 73.0
	_add(scene_root, phone, "Phone")
	var model: Node3D = (load(MODELS + "mobile.glb") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	_add(phone, model, "Model")
	# Its own light neither falls on it nor is stopped by it: the display is what shines.
	for part: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).layers = ONLY_THE_PHONE
	scene_root.set_editable_instance(model, true)
	_spot(phone, "UsePhone", "phone", Vector3(0, 0.035, 0), 0.15, 1.6)


func _spot(parent: Node, node_name: String, kind: String, at: Vector3, radius: float, reach: float) -> void:
	var spot := Node3D.new()
	spot.set_script(InteractableScript)
	spot.set("kind", kind)
	spot.set("radius", radius)
	spot.set("reach", reach)
	spot.position = at
	_add(parent, spot, node_name)


func _lights() -> void:
	var light := OmniLight3D.new()
	light.light_color = COLD
	light.light_size = 0.012
	light.omni_range = 6.0
	light.omni_attenuation = 1.7
	light.shadow_enabled = true
	light.shadow_bias = 0.015
	light.shadow_normal_bias = 0.6
	light.light_specular = 0.22
	light.light_cull_mask = 0xFFFFF & ~ONLY_THE_PHONE
	light.shadow_caster_mask = 0xFFFFF & ~ONLY_THE_PHONE
	light.position = PHONE + Vector3(0, 0.06, 0)
	_add(scene_root, light, "PhoneLight")

	# What there is of a night without street lights, in through the pane and down on the floor.
	var night := SpotLight3D.new()
	night.light_color = Color("6f8fc4")
	night.light_energy = 0.55
	night.light_specular = 0.2
	night.spot_range = 7.0
	night.spot_angle = 40.0
	night.spot_attenuation = 0.4
	night.shadow_enabled = true
	night.look_at_from_position(Vector3(3.3, 3.0, 0.5), Vector3(0.7, 0.4, -0.25), Vector3.UP)
	_add(scene_root, night, "NightLight")

	var sky := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(9.0, 4.5)
	plane.material = _material("BedroomNight", Color("0a0f18"))
	sky.mesh = plane
	sky.rotation_degrees.y = -90.0
	sky.position = Vector3(4.2, 2.1, -0.1)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(scene_root, sky, "NightSky")


func _environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("04060b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa9c4")
	env.ambient_light_energy = 0.012
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	return env
