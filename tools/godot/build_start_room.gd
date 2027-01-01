extends SceneTree
## Builds res://game/start/start_room.tscn, the bench as it is seen from the start screen, out of the garage itself.
##
## Run from the project root, after build_garage.gd:
##   godot --headless --path . --script res://tools/godot/build_start_room.gd
##
## The garage scene brings the whole game with it, and that takes many seconds to read. This one has only what is seen from where the camera
## stands, with no script but the cables' and the calendar's, so the start screen is there at once. Nothing is kept in two places: when
## something is moved in build_garage.gd, both are built again.
##
## It is an evening at the end of January 2008. The tubes are off, the lamp on the bench is lit, and so are the candles in the window.

const MODELS := "res://assets/models/"
const TO := "res://game/start/start_room.tscn"
const BENCH := "res://game/start/start_bench.gd"
const KEPT_SCRIPTS: PackedStringArray = ["res://game/cables/cable_run.gd", "res://game/devices/wall_calendar.gd"]
const TOP := 0.90
const SHELF := 1.52

const KEEP: Dictionary[String, Array] = {
	"Room": ["Floor", "Ceiling", "WallBack", "WallRight", "WallDoorLeft", "WallDoorRight", "WallDoorTop", "DoorBacking", "WallLeftLow", "WallLeftHigh",
			"WallLeftBack", "WallLeftFront", "Window", "AdventCandlestick", "CandlestickLight"],
	"Outside": ["OutsideYard", "Snow", "StreetLight", "DuskLight", "StreetLightPool"],
	"Firm": ["Workbench", "Pc1Monitor", "Pc1Keyboard", "Mousepad", "Pc1Mouse", "Pc1", "Switch", "RouterShelf", "ArmLamp", "ArmLampLight", "Mug", "Thermos",
			"JarLidPlugs", "CoffeeRing", "PowerStrip", "CableBox", "BoxCables", "Nail1", "PatchCableOnNail1", "Nail2", "PatchCableOnNail2", "Nail3", "PatchCableOnNail3",
			"SwitchTapeText", "BoxCablesText", "KeyboardCable", "MouseCable", "VgaCable", "MonitorPowerCable", "PcPowerCable", "WallOutlet", "StripFeed", "CandleCord",
			"PlugInWall", "ArmLampCable", "Plug7", "InSwitch", "SwitchPowerCable", "Plug8", "RadiatorCable", "WallCalendar"],
	"Family": ["Radiator", "BoxBooks", "BoxChristmas", "BoxBooksText", "BoxChristmasText"],
	"Lights": ["RoomReflections"],
}

var garage: Node3D
var room: Node3D
var ours: Array[Node] = []


func _init() -> void:
	garage = (load("res://game/garage/garage.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	var season := SeasonLight.new()
	season.setup(garage)
	season.set_day(0)
	season.set_tube(false, false)
	# Without a screen to draw on nobody knows how bright the neighbour's window is. Then it is as bright as its shader says.
	var kitchen: MeshInstance3D = garage.find_child("NeighbourWindow", true, false) as MeshInstance3D
	(kitchen.get_active_material(0) as ShaderMaterial).set_shader_parameter("lamp", null)

	room = Node3D.new()
	room.name = "StartRoom"
	for part: Node in garage.find_children("*", "", true, false):
		if part.owner == garage:
			ours.append(part)
	for group_name: String in KEEP:
		var group := Node3D.new()
		var from: Node3D = garage.get_node(group_name) as Node3D
		group.transform = from.transform
		_add(room, group, group_name)
		for thing_name: String in KEEP[group_name]:
			var thing: Node = from.get_node_or_null(thing_name)
			if thing == null:
				push_error("BUILD_START_ROOM the garage has no %s/%s" % [group_name, thing_name])
				continue
			_take(thing, group)
	_take(garage.get_node("WorldEnvironment"), room)
	_new_things()
	_evening_light()
	room.set_script(load(BENCH) as Script)

	var packed := PackedScene.new()
	var result: int = packed.pack(room)
	if result == OK:
		result = ResourceSaver.save(packed, TO)
	print("BUILD_START_ROOM result=%d nodes=%d" % [result, room.find_children("*", "", true, false).size()])
	for node: Node in [room, garage, season]:
		node.free()
	quit(0 if result == OK else 1)


func _add(parent: Node, child: Node, child_name: String) -> void:
	child.name = child_name
	parent.add_child(child)
	child.owner = room


## Moves a thing and all that belongs to it. What only the game needs stays behind.
func _take(thing: Node, to: Node) -> void:
	var parts: Array[Node] = [thing]
	for part: Node in thing.find_children("*", "", true, false):
		if part in ours:
			parts.append(part)
	for part: Node in parts:
		part.owner = null
	thing.get_parent().remove_child(thing)
	to.add_child(thing)
	for part: Node in parts:
		if not is_instance_valid(part) or part.is_queued_for_deletion():
			continue
		part.owner = room
		for group: StringName in part.get_groups():
			part.remove_from_group(group)
		for key: StringName in part.get_meta_list():
			part.remove_meta(key)
		var script: Script = part.get_script() as Script
		if script == null or script.resource_path in KEPT_SCRIPTS:
			continue
		part.set_script(null)
		# A place to click, and nothing else.
		if part.get_child_count() == 0 and part.get_class() == "Node3D":
			parts[parts.find(part)] = part
			part.get_parent().remove_child(part)
			part.queue_free()
	if not is_instance_valid(thing):
		return
	# A model whose colours were changed for the evening keeps them only when it is opened up.
	for part: Node in [thing] + thing.find_children("*", "", true, false):
		if part.scene_file_path != "" and part.owner == room and _is_changed(part):
			room.set_editable_instance(part, true)


func _is_changed(model: Node) -> bool:
	for part: Node in [model] + model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = part as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		if mesh.material_override != null and mesh.material_override.resource_path == "":
			return true
		for surface: int in mesh.mesh.get_surface_count():
			var own: Material = mesh.get_surface_override_material(surface)
			if own != null and own.resource_path == "":
				return true
	return false


func _place(parent: Node, file: String, node_name: String, at: Vector3, turned: Vector3 = Vector3.ZERO) -> Node3D:
	var model: Node3D = (load(MODELS + file + ".glb") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	model.position = at
	model.rotation_degrees = turned
	_add(parent, model, node_name)
	return model


## In the game the tubes light the room and the lamp is a warm spot under them. Here the lamp is alone, and one's eyes have got used to it.
func _evening_light() -> void:
	(room.get_node("WorldEnvironment") as WorldEnvironment).environment.tonemap_exposure = 1.18
	(room.get_node("Firm/ArmLampLight") as Light3D).light_energy = 3.8
	for street: String in ["StreetLight", "StreetLightPool"]:
		(room.get_node("Outside/" + street) as Light3D).light_energy *= 0.3
	# What the wood, the paper and the wall throw back of it, and what is left of the day in the window.
	for one: Array in [["LampThrownBack", Vector3(-1.22, 1.36, -2.42), Color("ffb877"), 0.23, 2.5], ["LeftOfTheDay", Vector3(-1.35, 1.75, -1.55), Color("6f93c6"), 0.17, 3.6]]:
		var light := OmniLight3D.new()
		light.position = one[1] as Vector3
		light.light_color = one[2] as Color
		light.light_energy = float(one[3])
		light.omni_range = float(one[4])
		light.omni_attenuation = 0.9
		light.light_specular = 0.15
		light.light_volumetric_fog_energy = 0.0
		_add(room.get_node("Lights"), light, str(one[0]))


# ---------------------------------------------------------------------------
# What can be chosen

func _new_things() -> void:
	# The mug has moved out of the way of what is read by the lamp.
	(room.get_node("Firm/Mug") as Node3D).position = Vector3(-1.668, TOP, -2.475)
	(room.get_node("Firm/CoffeeRing") as Node3D).position = Vector3(-1.230, TOP + 0.0002, -2.360)

	var things := Node3D.new()
	_add(room, things, "Things")
	# The one that was used last lies by the lamp, with its back to whoever sits here.
	_binder(things, "Latest", Vector3(-1.292, TOP + 0.039, -2.508), Vector3(0, 4.0, 90.0), Color("2e3b47"))
	# The others stand on the shelf. The third leans on the second, and the empty one on that.
	var shelf := Node3D.new()
	_add(things, shelf, "Shelf")
	for one: Array in [["Binder1", -0.700, 0.0, 2.0, Color("6a2f27")], ["Binder2", -0.617, 0.0, -1.5, Color("2b2c2d")], ["Binder3", -0.534, 0.0, 1.0, Color("34503f")]]:
		_binder(shelf, str(one[0]), Vector3(float(one[1]), SHELF, -2.838), Vector3(0, float(one[3]), float(one[2])), one[4] as Color)
	_place(things, "start_binder_new", "Empty", Vector3(-0.372, SHELF + 0.0005, -2.842), Vector3(0, 0, 11.5))
	_place(things, "start_radio", "Radio", Vector3(-0.560, TOP + 0.0445, -2.815), Vector3(0, 6.0, 0))
	_place(things, "start_pad", "Pad", Vector3(-0.360, TOP + 0.0006, -2.500), Vector3(0, -11.0, 0))
	_sign(_place(room, "start_sign", "Sign", Vector3(-1.330, 1.715, -2.9995), Vector3(0, 0, -0.5)))


func _binder(parent: Node, node_name: String, at: Vector3, turned: Vector3, colour: Color) -> void:
	var binder: Node3D = _place(parent, "start_binder", node_name, at, turned)
	# Lying down, it lies on its side with the lower end to the right: the name is read from left to right.
	for part: Node in [binder] + binder.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var material: StandardMaterial3D = mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null and material.resource_name == "StartBinderBack":
				var own: StandardMaterial3D = material.duplicate() as StandardMaterial3D
				own.albedo_color = colour
				mesh.set_surface_override_material(surface, own)
	room.set_editable_instance(binder, true)


## Letters for a boat's registration, cut from a sheet and stuck on one by one. There was room enough, until there was not.
func _sign(board: Node3D) -> void:
	var from: Node3D = board.find_child("Letters", true, false) as Node3D
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "Liberation Sans", "Helvetica"])
	font.font_weight = 700
	var vinyl := StandardMaterial3D.new()
	vinyl.albedo_color = Color("1d3550")
	vinyl.roughness = 0.32
	var x: float = from.position.x
	var luck := RandomNumberGenerator.new()
	luck.seed = 2008
	const WORDS := "MSP-Tycoon"
	for i: int in WORDS.length():
		var letter: String = WORDS[i]
		var narrow: float = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.97, 0.90, 0.80, 0.76][i]
		var wide: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0 * 0.118
		var mesh := TextMesh.new()
		mesh.text = letter
		mesh.font = font
		mesh.font_size = 100
		mesh.pixel_size = 0.118 / 100.0
		mesh.depth = 0.0004
		mesh.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		mesh.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		mesh.material = vinyl
		var stuck := MeshInstance3D.new()
		stuck.mesh = mesh
		stuck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stuck.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(luck.randf_range(-1.6, 1.6))).scaled_local(Vector3(narrow, 1, 1)),
				Vector3(x, from.position.y - 0.0245 + luck.randf_range(-0.0014, 0.0014), from.position.z))
		_add(board, stuck, "Letter%d" % (i + 1))
		x += wide * narrow + [0.007, 0.007, 0.008, 0.009, 0.004, 0.004, 0.004, 0.002, 0.001, 0.0][i]
	print("BUILD_START_ROOM the letters end at %.3f, and the board at 0.400" % x)
