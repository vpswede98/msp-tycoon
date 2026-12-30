extends SceneTree
## Builds res://game/garage/garage.tscn: the room, the things in it and the light.
##
## Run from the project root:
##   godot --headless --path . --script res://tools/godot/build_garage.gd
##
## This script is the source of the scene, the same way tools/blender/ is the source of
## the models. Change a position here and run it again. See docs/ART_DIRECTION.md for
## why each thing is where it is.
##
## Room, in metres: x from -1.8 (left wall, with the window) to 1.8, z from -3.0 (back
## wall, where the bench is) to 3.0 (garage door), floor at y = 0, ceiling at 2.4.

const MODELS := "res://assets/models/"
const MATERIALS := "res://game/materials/"
const CableRunScript := preload("res://game/cables/cable_run.gd")
const MonitorScreenScript := preload("res://game/devices/monitor_screen.gd")
const DeviceViewScript := preload("res://game/devices/device_view.gd")
const ServerViewScript := preload("res://game/devices/server_view.gd")
const Server2ViewScript := preload("res://game/devices/server2_view.gd")
const WallCalendarScript := preload("res://game/devices/wall_calendar.gd")
const LitThingsScript := preload("res://game/devices/lit_things.gd")
const InteractableScript := preload("res://game/interact/interactable.gd")
const WallSwitchScript := preload("res://game/devices/wall_switch.gd")
const GarageDoorScript := preload("res://game/devices/garage_door.gd")
const GeneratorScript := preload("res://game/devices/generator_view.gd")
const FarFigureScript := preload("res://game/devices/far_figure.gd")
const JockeStandingScript := preload("res://game/friend/jocke_standing_view.gd")
const TrailerScript := preload("res://game/devices/trailer_view.gd")
const MobileScript := preload("res://game/devices/mobile_view.gd")
const HandTorchScript := preload("res://game/devices/hand_torch.gd")
## The game script is loaded when the scene is built, not preloaded, so that this builder
## still runs on a day when the game script does not compile. See _attach_game_script().
const GAME_SCRIPT := "res://game/garage/garage_game.gd"
const PlayerScript := preload("res://game/player/player.gd")
const SoundBankScript := preload("res://game/audio/sound_bank.gd")
const FriendViewScript := preload("res://game/friend/friend_view.gd")
## Micke is made somewhere else. Without him the rest of the room is still built.
const VISITOR_SCRIPT := "res://game/friend/visitor_view.gd"
const VISITOR_MODEL := "res://assets/models/micke.glb"

const LAMP_WARM := Color("ffb56b")
const TUBE_WHITE := Color("dcebe0")
const SODIUM := Color("ff8a2a")
const MARKER_BLACK := Color("1b1a18")
const CHALK := Color("e8e6de")
const PRINT_DARK := Color("2a2a29")
const PRINT_LIGHT := Color("c4c7c6")
const PEN_BLUE := Color("27324f")
## Where the family's summer tyres stand, in the middle of the stack.
const TYRES_AT := Vector3(-1.42, 0, -0.55)

var scene_root: Node3D
var hand_font: FontVariation
var print_font: SystemFont
var print_bold: SystemFont
var letter_font: SystemFont
var letter_bold: SystemFont
var mail_font: SystemFont


func _init() -> void:
	scene_root = Node3D.new()
	scene_root.name = "Garage"
	hand_font = PaperTheme.spaced_hand(true, 14)
	print_font = _system_font(["Tahoma", "Verdana"], 400)
	print_bold = _system_font(["Tahoma", "Verdana"], 700)
	letter_font = _system_font(["Times New Roman", "Georgia"], 400)
	letter_bold = _system_font(["Times New Roman", "Georgia"], 700)
	mail_font = _system_font(["Courier New", "Lucida Console", "Consolas"], 400)

	scene_root.set_script(load(GAME_SCRIPT) as Script)
	var game_attached: bool = scene_root.get_script() != null
	_room()
	_outside()
	_bench_area()
	_second_desk()
	_family_things()
	_cords()
	_traces()
	_lights()
	_environment()
	_player_and_helpers()
	_collision()
	_online_things()
	_customer_things()
	_move_things()
	_network_things()
	_night_things()
	_power_cut_things()
	_second_server()
	# Flat places a hanging cable can come to rest on: [area in x and z, height].
	scene_root.set_meta("cable_surfaces", [
		# These two reach 45 mm past the wood, so a cable goes over the edge and not through it.
		[Rect2(-1.72, -2.985, 2.045, 0.665), 0.90],
		[Rect2(1.025, -2.10, 0.745, 1.145), 0.72],
		# The mat under the mouse.
		[Rect2(-0.785, -2.635, 0.260, 0.240), 0.9035],
		# The sheet with the last trace on it.
		[Rect2(-0.480, -2.700, 0.280, 0.345), 0.9032],
	])
	scene_root.set_meta("cable_floors", [Rect2(-1.98, -2.98, 3.76, 5.40)])
	for thing: String in ["Pc1", "Pc2", "Pc1Monitor", "Pc2Monitor", "Switch", "Stool", "KitchenChair", "Jocke", "ExtensionLead/Block", "TableBlock", "../Family/Radiator",
			# What somebody has a hand on. Nobody leaves a cable lying over a mouse.
			"Pc1Keyboard", "Pc1Mouse", "Pc2Keyboard", "Pc2Mouse", "JarLidPlugs", "Mug", "Thermos", "Puck", "Server2", "../Family/PaintTin", "../Family/TyreStack", "../Mobile", "../GeneratorLead/Coupling"]:
		var stands: Node3D = scene_root.get_node_or_null("Firm/" + thing) as Node3D
		if stands != null:
			_goes_round(stands)
		else:
			print("BUILD_GARAGE no ", thing)

	var packed := PackedScene.new()
	var result: int = packed.pack(scene_root)
	if result == OK:
		result = ResourceSaver.save(packed, "res://game/garage/garage.tscn")
	if result == OK and not game_attached:
		result = _attach_game_script("res://game/garage/garage.tscn")
	print("BUILD_GARAGE result=%d nodes=%d" % [result, _count(scene_root)])
	scene_root.free()
	quit(0 if result == OK else 1)


# ---------------------------------------------------------------------------
# Helpers

## A script that does not compile cannot be put on a node, so the saved scene would lose
## the game. Write the reference into the scene file instead, the way Godot writes it.
func _attach_game_script(path: String) -> int:
	push_warning("%s does not compile right now. The scene still points at it." % GAME_SCRIPT)
	var text: String = FileAccess.get_file_as_string(path)
	var header_end: int = text.find("\n")
	var root_at: int = text.find("[node name=\"Garage\"")
	var root_end: int = text.find("\n", root_at)
	if header_end < 0 or root_at < 0 or root_end < 0:
		return ERR_FILE_CORRUPT
	text = text.substr(0, root_end + 1) + "script = ExtResource(\"1_game\")\n" + text.substr(root_end + 1)
	text = (text.substr(0, header_end + 1) + "\n[ext_resource type=\"Script\" path=\"%s\" id=\"1_game\"]" % GAME_SCRIPT
			+ text.substr(header_end + 1))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK


func _system_font(names: Array[String], weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.generate_mipmaps = true  # small print goes grey at a distance instead of breaking up
	font.font_names = PackedStringArray(names)
	font.font_weight = weight
	return font


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("Cannot read " + path)
	return {}


func _count(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count(child)
	return total


func _group(group_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = group_name
	scene_root.add_child(node)
	node.owner = scene_root
	return node


func _add(parent: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = scene_root


func _box(parent: Node, box_name: String, size: Vector3, centre: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	_add(parent, instance, box_name)
	return instance


func _plain(colour: Color, roughness: float = 0.8, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = emission
	return material


## Place a model. `yaw` turns it about the vertical axis; a model's front faces +Z.
func _place(parent: Node, file: String, node_name: String, at: Vector3, yaw: float = 0.0,
		tilt: Vector3 = Vector3.ZERO) -> Node3D:
	var scene: PackedScene = load(MODELS + file + ".glb") as PackedScene
	if scene == null:
		push_error("Missing model: " + file)
		quit(1)
		return null
	var instance: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	instance.position = at
	instance.rotation_degrees = Vector3(tilt.x, yaw, tilt.z)
	_add(parent, instance, node_name)
	return instance


## A network device: a holder with the DeviceView script and the model under it.
func _device(parent: Node, file: String, node_name: String, device_id: String, ports: PackedStringArray,
		at: Vector3, yaw: float, flag_offset: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.set_script(DeviceViewScript)
	holder.set("device_id", device_id)
	holder.set("port_names", ports)
	holder.set("flag_offset", flag_offset)
	holder.position = at
	holder.rotation_degrees = Vector3(0, yaw, 0)
	_add(parent, holder, node_name)
	holder.add_to_group("device", true)
	_place(holder, file, "Model", Vector3.ZERO)
	return holder


## A point the player can look at and click.
func _spot(parent: Node, spot_name: String, kind: String, target: String, at: Vector3, radius: float, reach: float = 1.6) -> void:
	var spot := Node3D.new()
	spot.set_script(InteractableScript)
	spot.set("kind", kind)
	spot.set("target", target)
	spot.set("radius", radius)
	spot.set("reach", reach)
	spot.position = at
	_add(parent, spot, spot_name)


## A door is clicked anywhere on it, also from right in front of it. What stands or hangs before it comes first.
func _wide_door(spot: Node, half: Vector2) -> void:
	spot.set("half", half)
	spot.set("radius", 0.12)
	spot.set("priority", 3)


## A monitor with a live screen for one PC.
func _monitor(parent: Node, file: String, node_name: String, device_id: String, pixels: Vector2i, at: Vector3,
		yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.set_script(MonitorScreenScript)
	holder.set("device_id", device_id)
	holder.set("screen_pixels", pixels)
	holder.position = at
	holder.rotation_degrees = Vector3(0, yaw, 0)
	_add(parent, holder, node_name)
	holder.add_to_group("monitor", true)
	_place(holder, file, "Model", Vector3.ZERO)
	return holder


## A named point inside a placed model, as a transform in room space.
func _marker(instance: Node3D, marker_name: String) -> Transform3D:
	var node: Node3D = instance.find_child(marker_name, true, false) as Node3D
	if node == null:
		push_error("No marker %s in %s" % [marker_name, instance.name])
		return instance.transform
	var xform: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up != null and up != scene_root:
		if up is Node3D:
			xform = (up as Node3D).transform * xform
		up = up.get_parent()
	return xform


func _cable(parent: Node, cable_name: String, points: Array[Vector3], radius: float, colour: Color, coiled: bool = false) -> void:
	var cable: MeshInstance3D = CableRunScript.new() as MeshInstance3D
	cable.set("points", PackedVector3Array(points) if coiled else _bent(points))
	cable.set("radius", radius)
	cable.set("colour", colour)
	_add(parent, cable, cable_name)
	# Its plugs belong to it, and are shown and hidden with it.
	for plug: Node3D in _on_the_next_cable:
		plug.owner = null
		plug.get_parent().remove_child(plug)
		cable.add_child(plug)
		plug.owner = scene_root
	_on_the_next_cable.clear()


## A curve through these points that never swings out where a short piece meets a long one, and never sinks lower than the two
## points it goes between: what lies on the floor or the bench stays on it.
func _bent(stops: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array([stops[0]])
	var last: int = stops.size() - 1
	for i: int in last:
		var b: Vector3 = stops[i]
		var c: Vector3 = stops[i + 1]
		var a: Vector3 = stops[i - 1] if i > 0 else b + (b - c)
		var d: Vector3 = stops[i + 2] if i + 2 <= last else c + (c - b)
		var ta: float = -sqrt(maxf(a.distance_to(b), 0.0001))
		var tc: float = sqrt(maxf(b.distance_to(c), 0.0001))
		var td: float = tc + sqrt(maxf(c.distance_to(d), 0.0001))
		var pieces: int = maxi(1, ceili(b.distance_to(c) / 0.02))
		for k: int in range(1, pieces + 1):
			var at: Vector3 = b.cubic_interpolate_in_time(c, a, d, float(k) / float(pieces), tc, ta, td)
			at.y = maxf(at.y, minf(b.y, c.y))
			out.append(at)
	out[out.size() - 1] = stops[last]
	return out


## What fits in a socket at the back of a computer or a screen.
const PLUG_FOR: Dictionary[String, String] = {"Cable_Vga": "vga_plug", "Cable_Kbd": "ps2_plug_keyboard", "Cable_Mouse": "ps2_plug_mouse", "Cable_Power": "iec_plug"}
var _on_the_next_cable: Array[Node3D] = []


## The plug on the end of the cable that is laid next, in the socket at a marker. Returns where the cable leaves the plug.
func _connector(parent: Node, instance: Node3D, socket: String, plug_name: String) -> Vector3:
	var seat: Transform3D = _marker(instance, socket).orthonormalized()
	var file: String = (instance if instance.scene_file_path != "" else instance.get_node("Model") as Node3D).scene_file_path.get_file().get_basename()
	if file == "monitor":
		seat.basis = seat.basis * Basis(Vector3.RIGHT, PI * 0.5)      # its sockets point down
	elif file == "crt_monitor":
		seat.basis = seat.basis * Basis(Vector3.UP, PI)
	elif socket == "Cable_Vga":
		seat.basis = seat.basis * Basis(Vector3.BACK, PI * 0.5)       # in a computer that one stands on end
	var plug: Node3D = _place(parent, PLUG_FOR[socket], plug_name, Vector3.ZERO)
	plug.transform = seat
	_on_the_next_cable.append(plug)
	return seat * _local(plug, "Cable_Out").origin


## A cable on the floor or the table goes round this, and not through it. The box is that of what is drawn, or of these parts of it.
func _goes_round(thing: Node3D, boxes: Array = []) -> void:
	if boxes.is_empty():
		var whole := AABB()
		for mesh: Node in thing.find_children("*", "MeshInstance3D", true, false):
			var at: Transform3D = Transform3D.IDENTITY
			var up: Node = mesh
			while up != thing:
				at = (up as Node3D).transform * at if up is Node3D else at
				up = up.get_parent()
			var box: AABB = at * (mesh as MeshInstance3D).mesh.get_aabb()
			whole = box if not whole.has_volume() else whole.merge(box)
		thing.set_meta("cable_round", whole)
	else:
		thing.set_meta("cable_round", boxes)


## Handwriting. `basis` says which way the writing faces: its +Z is the direction it faces.
func _writing(parent: Node, label_name: String, text: String, at: Vector3, basis: Basis, height: float,
		colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = hand_font
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = colour
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.transform = Transform3D(basis, at)
	_add(parent, label, label_name)


func _flat(yaw_degrees: float) -> Basis:
	# Lying on a surface, readable from the +Z side, turned by yaw.
	return Basis(Vector3.UP, deg_to_rad(yaw_degrees)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))


# ---------------------------------------------------------------------------
# The house

func _room() -> void:
	var shell: Node3D = _group("Room")
	var wall: Material = load(MATERIALS + "WallBlock.tres") as Material
	var floor_material: Material = load(MATERIALS + "FloorConcrete.tres") as Material
	var ceiling: Material = load(MATERIALS + "CeilingBoard.tres") as Material

	_box(shell, "Floor", Vector3(4.0, 0.2, 6.4), Vector3(0, -0.1, 0), floor_material)
	_box(shell, "Ceiling", Vector3(4.0, 0.2, 6.4), Vector3(0, 2.5, 0), ceiling)
	_box(shell, "WallBack", Vector3(4.0, 2.4, 0.2), Vector3(0, 1.2, -3.1), wall)
	_box(shell, "WallRight", Vector3(0.2, 2.4, 6.4), Vector3(1.9, 1.2, 0), wall)
	# The door end, built round an opening 2.4 wide and 2.0 high.
	_box(shell, "WallDoorLeft", Vector3(0.8, 2.4, 0.2), Vector3(-1.6, 1.2, 3.1), wall)
	_box(shell, "WallDoorRight", Vector3(0.8, 2.4, 0.2), Vector3(1.6, 1.2, 3.1), wall)
	_box(shell, "WallDoorTop", Vector3(2.4, 0.4, 0.2), Vector3(0, 2.2, 3.1), wall)
	var gate: Node3D = _place(shell, "garage_door", "GarageDoor", Vector3(0, 0, 3.0), 180.0)
	gate.set_script(GarageDoorScript)
	gate.set("backing", NodePath("../DoorBacking"))
	gate.set("view", NodePath("../../Outside/OutsideStreet"))
	_box(shell, "DoorBacking", Vector3(2.6, 2.1, 0.05), Vector3(0, 1.05, 3.2), _plain(Color("20252b"), 0.7))
	# Left wall, built round the window opening: z from -2.1 to -1.1, y from 1.25 to 1.85.
	_box(shell, "WallLeftLow", Vector3(0.2, 1.25, 6.4), Vector3(-1.9, 0.625, 0), wall)
	_box(shell, "WallLeftHigh", Vector3(0.2, 0.55, 6.4), Vector3(-1.9, 2.125, 0), wall)
	_box(shell, "WallLeftBack", Vector3(0.2, 0.6, 1.1), Vector3(-1.9, 1.55, -2.65), wall)
	_box(shell, "WallLeftFront", Vector3(0.2, 0.6, 4.3), Vector3(-1.9, 1.55, 1.05), wall)

	_place(shell, "window", "Window", Vector3(-1.8, 1.25, -1.6), 90.0)
	var candles: Node3D = _place(shell, "advent_candlestick", "AdventCandlestick", Vector3(-1.812, 1.272, -1.57), 90.0 + 4.0)
	var glow := OmniLight3D.new()
	glow.light_color = LAMP_WARM
	glow.light_energy = 0.28
	glow.omni_range = 1.4
	glow.omni_attenuation = 1.4
	glow.position = candles.position + Vector3(0.06, 0.17, 0)
	_add(shell, glow, "CandlestickLight")


func _outside() -> void:
	var outside: Node3D = _group("Outside")
	# The garden, the footpath, the neighbour's house and the wood: tools/blender/make_outside.py.
	var yard: Node3D = _place(outside, "outside_yard", "OutsideYard", Vector3.ZERO)
	_only_seen(yard, ["YardThings"])
	# The glass of the street lights. Sodium, as they all were in 2008.
	(yard.find_child("StreetLightHead", true, false) as MeshInstance3D).material_override = _plain(SODIUM, 0.5, 6.0)
	# What the window gets back from the ground out there. It lies just under what is seen, and
	# is the one thing in the garden that takes part in the bounced light of the room.
	_box(outside, "Snow", Vector3(40.0, 0.5, 22.0), Vector3(-22.0, -0.17, -8.4), _plain(Color("c3cfdb"), 0.85))

	var street := SpotLight3D.new()
	street.light_color = SODIUM
	street.light_energy = 2.4
	street.spot_range = 30.0
	street.spot_attenuation = 0.05
	street.spot_angle = 5.0
	street.spot_angle_attenuation = 0.6
	street.shadow_enabled = true
	street.shadow_blur = 0.8
	street.light_volumetric_fog_energy = 2.0
	street.position = Vector3(-10.8, 4.5, 4.0)
	_add(outside, street, "StreetLight")
	street.look_at_from_position(street.position, Vector3(-1.8, 1.55, -1.6), Vector3.UP)

	# What is left of the daylight: blue, low, from the west. It lights the snow and comes
	# in through the window. It casts shadows, so the walls keep it out of the room.
	var dusk := DirectionalLight3D.new()
	dusk.light_color = Color("5f86b8")
	dusk.light_energy = 0.32
	dusk.shadow_enabled = true
	dusk.directional_shadow_max_distance = 30.0
	dusk.light_volumetric_fog_energy = 0.0
	_add(outside, dusk, "DuskLight")
	dusk.look_at_from_position(Vector3(-8, 3.2, 0.5), Vector3(-1.8, 1.4, -1.4), Vector3.UP)

	var pool := OmniLight3D.new()
	pool.light_color = SODIUM
	pool.light_energy = 1.2
	pool.omni_range = 9.0
	pool.position = Vector3(-10.6, 3.8, 4.0)
	_add(outside, pool, "StreetLightPool")


# ---------------------------------------------------------------------------
# The firm

func _bench_area() -> void:
	var firm: Node3D = _group("Firm")
	var top: float = 0.90
	_place(firm, "workbench", "Workbench", Vector3(-0.72, 0, -2.675))

	# The monitor carries a live screen.
	var monitor_holder: Node3D = _monitor(firm, "monitor", "Pc1Monitor", "pc1", Vector2i(1280, 1024), Vector3(-1.06, top, -2.80), 11.0)
	var monitor: Node3D = monitor_holder.get_node("Model") as Node3D

	var keyboard: Node3D = _place(firm, "keyboard", "Pc1Keyboard", Vector3(-1.03, top, -2.53), -5.0)
	_place(firm, "mousepad", "Mousepad", Vector3(-0.655, top, -2.515), 7.0)
	var mouse: Node3D = _place(firm, "mouse", "Pc1Mouse", Vector3(-0.64, top + 0.003, -2.50), -14.0)
	# The tower stands with its back out, because cables go in and out of it all day.
	var tower: Node3D = _device(firm, "pc_tower", "Pc1", "pc1", PackedStringArray(["eth0"]),
			Vector3(0.03, top, -2.71), 157.0, Vector3(0, 0.45, 0))
	var switch_ports := PackedStringArray()
	for number: int in range(1, 25):
		switch_ports.append(str(number))
	var switch_model: Node3D = _device(firm, "switch", "Switch", "switch", switch_ports,
			Vector3(-0.515, top, -2.80), 3.0, Vector3(-0.12, 0.06, 0))  # beside the leaflet, not on it
	# The router has its own shelf, because there was no room left on the bench.
	_place(firm, "wall_shelf", "RouterShelf", Vector3(-0.47, 1.52, -3.0), 0.0)
	var router: Node3D = _device(firm, "router", "Router", "router", PackedStringArray(["eth0", "eth1"]),
			Vector3(-0.615, 1.52, -2.850), -4.0, Vector3(0, 0.06, 0))
	_spot(router, "UseRouter", "router", "router", Vector3(0, 0.05, 0.0), 0.12)
	var router_tape: Transform3D = _marker(router, "Label_Tape")
	_writing(firm, "RouterTapeText", "gw  R2", router_tape.origin + Vector3(0, 0.0004, 0),
			router_tape.basis.orthonormalized() * Basis(Vector3.RIGHT, deg_to_rad(-90.0)), 0.0125, MARKER_BLACK)
	_place(firm, "stool", "Stool", Vector3(-0.98, 0, -2.02), 25.0)
	# The job list, and the place where the last trace is put down.
	var clipboard: Node3D = _place(firm, "clipboard", "Clipboard", Vector3(-1.565, top, -2.52), 9.0)
	_spot(clipboard, "ReadJobs", "jobs", "", Vector3(0, 0.02, 0), 0.16)
	# It lies flat, beside the thick leads of the tower. The thin ones and the player's own cables go over it.
	var trace: Node3D = _place(firm, "paper_sheet_flat", "TracePaper", Vector3(-0.340, top + 0.0012, -2.53), -8.0)
	_spot(trace, "ReadTrace", "trace", "", Vector3(0, 0.02, 0), 0.14)
	var summary := Label3D.new()
	summary.font = hand_font
	summary.font_size = 64
	summary.pixel_size = 0.012 / 64.0
	summary.modulate = MARKER_BLACK
	summary.outline_size = 0
	summary.shaded = true
	summary.width = 900.0
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90.0)), Vector3(0, 0.0012, -0.02))
	_add(trace, summary, "Summary")

	var lamp: Node3D = _place(firm, "arm_lamp", "ArmLamp", Vector3(-1.52, top, -2.955), 33.0)
	var lamp_at: Transform3D = _marker(lamp, "Light")
	var spot := SpotLight3D.new()
	spot.light_color = LAMP_WARM
	# The bulb hangs a hand above the keys. A slow fall-off keeps the wood, the keys and the stool
	# from burning out, and what bounces off them still warms the corner.
	spot.light_energy = 2.2
	spot.light_indirect_energy = 3.0
	spot.light_specular = 0.1
	spot.spot_range = 1.9
	spot.spot_angle = 40.0
	spot.spot_angle_attenuation = 0.8
	spot.spot_attenuation = 0.6
	spot.shadow_enabled = true
	spot.shadow_blur = 1.2
	spot.light_size = 0.03
	_add(firm, spot, "ArmLampLight")
	var aim: Vector3 = (lamp.transform.basis * Vector3(0, -0.94, 0.34)).normalized()
	spot.look_at_from_position(lamp_at.origin, lamp_at.origin + aim, Vector3.FORWARD)

	_place(firm, "mug", "Mug", Vector3(-1.325, top, -2.385), 215.0)
	_place(firm, "thermos", "Thermos", Vector3(-1.60, top, -2.74), 40.0)
	_place(firm, "jar_lid_plugs", "JarLidPlugs", Vector3(-0.50, top, -2.43), 25.0)
	# Yesterday's mug stood here.
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.0355
	ring_mesh.outer_radius = 0.0385
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color(0.20, 0.12, 0.06, 0.55)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.roughness = 0.35
	ring.material_override = stain
	ring.position = Vector3(-1.27, top + 0.0002, -2.405)
	ring.scale = Vector3(1.0, 0.02, 1.0)
	_add(firm, ring, "CoffeeRing")

	var strip: Node3D = _place(firm, "power_strip", "PowerStrip", Vector3(-0.60, 1.13, -3.0), 0.0, Vector3(0, 0, -1.5))
	var cable_box: Node3D = _place(firm, "cable_box", "CableBox", Vector3(0.62, 0, -2.74), -12.0)
	_place(firm, "moving_box", "BoxCables", Vector3(-0.28, 0.301, -2.66), 4.0)

	# Patch cables hang on three nails, in the colours a small firm really has.
	var cable_colours: Array[Color] = [Color("8a8f93"), Color("2f5d9a"), Color("c9a227")]
	var nails: Array[Vector3] = [Vector3(-0.065, 1.74, -2.998), Vector3(0.105, 1.755, -2.998), Vector3(0.285, 1.735, -2.998)]
	var drops: Array[float] = [0.36, 0.31, 0.40]
	for i: int in 3:
		var nail_mesh := CylinderMesh.new()
		nail_mesh.top_radius = 0.0016
		nail_mesh.bottom_radius = 0.0016
		nail_mesh.height = 0.045
		var nail := MeshInstance3D.new()
		nail.mesh = nail_mesh
		nail.material_override = _plain(Color("6f7072"), 0.4)
		nail.position = nails[i] + Vector3(0, 0.004, 0.02)
		nail.rotation_degrees = Vector3(78.0, 0, 0)
		_add(firm, nail, "Nail%d" % (i + 1))
		var coil: Array[Vector3] = []
		var turns: float = 4.6 + 0.5 * float(i)
		var steps: int = int(turns * 12.0)
		for step: int in steps + 1:
			var t: float = TAU * turns * float(step) / float(steps)
			var loop: float = floor(t / TAU)
			var width: float = 0.034 + 0.006 * loop + 0.005 * float(i)
			var drop: float = drops[i] - 0.018 * loop
			coil.append(nails[i] + Vector3(width * sin(t), -drop * 0.5 * (1.0 - cos(t)), 0.005 + 0.0056 * loop))
		coil.append(coil[coil.size() - 1] + Vector3(0.012, -0.05, 0.0))
		_cable(firm, "PatchCableOnNail%d" % (i + 1), coil, 0.0027, cable_colours[i], true)
		firm.get_node("PatchCableOnNail%d" % (i + 1)).set_meta("loose_ends", [0, 1])   # it hangs there until somebody needs it

	# Handwriting.
	var tape: Transform3D = _marker(switch_model, "Label_Tape")
	_writing(firm, "SwitchTapeText", "sw-garage  24p", tape.origin + Vector3(0, 0.0004, 0),
			tape.basis.orthonormalized() * Basis(Vector3.RIGHT, deg_to_rad(-90.0)), 0.0108, MARKER_BLACK)
	var box_cables: Node3D = firm.get_node("BoxCables") as Node3D
	var side: Transform3D = _marker(box_cables, "Label_Side")
	_writing(firm, "BoxCablesText", "KABLAR", side.origin + side.basis.orthonormalized() * Vector3(0, 0, 0.001),
			side.basis.orthonormalized() * Basis(Vector3.FORWARD, deg_to_rad(3.0)), 0.075, MARKER_BLACK)

	# Cables that are simply part of the furniture.
	var black := Color(0.05, 0.05, 0.055)
	var beige := Color(0.62, 0.60, 0.54)
	var bench_back: float = -2.97
	var rear: Vector3 = (tower.transform.basis * Vector3(0, 0, -1)).normalized()
	var k_out: Vector3 = _marker(keyboard, "Cable_Out").origin
	var k_in: Vector3 = _connector(firm, tower, "Cable_Kbd", "KeysInPc")
	var aside: Vector3 = tower.transform.basis * Vector3(1, 0, 0)     # past the plug of the screen, which sits right under the keyboard's
	_cable(firm, "KeyboardCable", [k_out, k_out + Vector3(0.02, -0.004, -0.04), Vector3(k_out.x + 0.05, top + 0.0045, k_out.z - 0.10), Vector3(-0.80, top + 0.0045, -2.66),
			Vector3(-0.64, top + 0.0070, -2.625), Vector3(-0.50, top + 0.0070, -2.575), Vector3(-0.42, top + 0.0062, -2.535), Vector3(-0.27, top + 0.0062, -2.44), k_in + rear * 0.055 + aside * 0.045 + Vector3(0, -0.20, 0),
			k_in + rear * 0.030 + aside * 0.034 + Vector3(0, -0.09, 0), k_in + rear * 0.014 + aside * 0.018 + Vector3(0, -0.020, 0), k_in], 0.0022, beige)
	var m_out: Vector3 = _marker(mouse, "Cable_Out").origin
	var m_in: Vector3 = _connector(firm, tower, "Cable_Mouse", "MouseInPc")
	_cable(firm, "MouseCable", [m_out, m_out + Vector3(-0.02, 0.0, -0.07), Vector3(-0.52, top + 0.004, -2.63),
			Vector3(-0.42, top + 0.0060, -2.588), Vector3(-0.22, top + 0.0060, -2.50), Vector3(-0.10, top + 0.004, -2.40), m_in + rear * 0.035 + Vector3(0, -0.25, 0),
			m_in + rear * 0.018 + Vector3(0, -0.012, 0), m_in], 0.0018, beige)
	var v_out: Vector3 = _connector(firm, monitor, "Cable_Vga", "VgaInScreen")
	var v_in: Vector3 = _connector(firm, tower, "Cable_Vga", "VgaInPc")
	_cable(firm, "VgaCable", [v_out, v_out + Vector3(0.0, -0.014, -0.002), Vector3(v_out.x + 0.03, top + 0.03, -2.900),
			Vector3(-1.00, top + 0.0045, bench_back + 0.018), Vector3(-0.80, top + 0.0045, bench_back - 0.002),
			Vector3(-0.45, top + 0.0045, bench_back - 0.003), Vector3(-0.255, top + 0.0045, -2.925), Vector3(-0.185, top + 0.0045, -2.78),
			Vector3(-0.168, top + 0.0045, -2.60), v_in + rear * 0.034 + Vector3(0, -0.15, 0), v_in + rear * 0.016 + Vector3(0, -0.010, 0), v_in], 0.0035, black)
	var p1: Vector3 = _marker(strip, "Cable_1").origin
	var p2: Vector3 = _marker(strip, "Cable_2").origin
	var mon_power: Vector3 = _connector(firm, monitor, "Cable_Power", "PowerInScreen")
	_cable(firm, "MonitorPowerCable", [p1, p1 + Vector3(0, -0.035, 0.014), Vector3(p1.x - 0.012, 0.985, -2.948), Vector3(p1.x - 0.05, top + 0.007, -2.962),
			Vector3(-0.93, top + 0.0045, -2.940), Vector3(mon_power.x + 0.02, top + 0.02, -2.895), mon_power + Vector3(0.0, -0.014, -0.003), mon_power],
			0.0032, black)
	var pc_power: Vector3 = _connector(firm, tower, "Cable_Power", "PowerInPc")
	_cable(firm, "PcPowerCable", [p2, p2 + Vector3(0, -0.03, 0.004), Vector3(p2.x + 0.012, 0.975, -2.950), Vector3(p2.x + 0.05, top + 0.006, -2.972),
			Vector3(-0.42, top + 0.0045, -2.978), Vector3(-0.275, top + 0.0045, -2.950), Vector3(-0.205, top + 0.0045, -2.80), Vector3(-0.190, top + 0.0045, -2.62),
			pc_power + rear * 0.100 + Vector3(0, -0.28, 0), pc_power + rear * 0.020 + Vector3(0, -0.008, 0), pc_power], 0.0034, black)
	# The end of the Cat5e hangs out of its box and lies on the floor in front of it. It stays
	# down there: on the bench it looks like a lead that somebody forgot to plug in.
	var c_out: Vector3 = _marker(cable_box, "Cable_Out").origin
	_cable(firm, "LooseCat5e", [c_out, c_out + Vector3(-0.010, 0.004, 0.045), Vector3(c_out.x - 0.035, 0.075, c_out.z + 0.085),
			Vector3(c_out.x - 0.085, 0.004, c_out.z + 0.120), Vector3(c_out.x - 0.170, 0.004, c_out.z + 0.105),
			Vector3(c_out.x - 0.235, 0.004, c_out.z + 0.145)], 0.0027, Color("7d8794"))
	firm.get_node("LooseCat5e").set_meta("loose_ends", [1])


## A plug in the power strip. `socket` counts from the rocker switch, 0 to 9.
func _plug_in(parent: Node3D, strip: Node3D, socket: int, lean: float, file: String = "power_plug") -> Vector3:
	var seat := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(lean)), Vector3(-0.150 + 0.058 * float(socket), 0, 0.0402))
	var plug: Node3D = _place(parent, file, "Plug%d" % socket, Vector3.ZERO)
	plug.transform = strip.transform * seat
	return plug.transform * _local(plug, "Cable_Out").origin


## A mains plug at a device end: `inlet` is where it goes in, +Z out of the device.
func _iec(parent: Node3D, node_name: String, inlet: Transform3D, depth: float) -> Vector3:
	var iec: Node3D = _place(parent, "iec_plug", node_name, Vector3.ZERO)
	iec.transform = inlet.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -depth))
	return iec.transform * _local(iec, "Cable_Out").origin


## What two months do to a garage: dust under the hole the installers drilled, boxes that have
## been folded flat, and a mug that is never where it was. The game says when each is there.
func _traces() -> void:
	var traces := Node3D.new()
	_add(scene_root.get_node("Firm"), traces, "Traces")
	var fine := NoiseTexture2D.new()
	fine.width = 128
	fine.height = 128
	var grain := FastNoiseLite.new()
	grain.frequency = 0.045
	grain.seed = 11
	fine.noise = grain
	fine.color_ramp = Gradient.new()
	fine.color_ramp.offsets = PackedFloat32Array([0.42, 0.78])
	fine.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	var edge := GradientTexture2D.new()
	edge.fill = GradientTexture2D.FILL_RADIAL
	edge.fill_from = Vector2(0.5, 0.5)
	edge.fill_to = Vector2(0.98, 0.5)
	edge.gradient = Gradient.new()
	edge.gradient.offsets = PackedFloat32Array([0.25, 1.0])
	edge.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var dust := Node3D.new()
	_add(traces, dust, "DrillDust")
	for entry: Array in [["Blown", fine, Vector2(0.62, 0.30), Vector3(0.56, 0.0016, -2.84), 0.75], ["Heap", edge, Vector2(0.20, 0.09), Vector3(0.53, 0.0022, -2.95), 0.65]]:
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.62, 0.61, 0.58, entry[4] as float)
		material.albedo_texture = entry[1] as Texture2D
		material.roughness = 1.0
		var quad := PlaneMesh.new()
		quad.size = entry[2] as Vector2
		quad.material = material
		var patch := MeshInstance3D.new()
		patch.mesh = quad
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.position = entry[3] as Vector3
		_add(dust, patch, entry[0] as String)
	# Folded flat, with the lid towards the room. They lean on the wall by the skis.
	for entry: Array in [["FlatRouter", "shop_box_router", Vector3(1.735, 0.002, 1.44), 0.0], ["FlatSwitch", "shop_box_switch", Vector3(1.715, 0.002, 1.50), 3.0]]:
		var flat: Node3D = _place(traces, entry[1] as String, entry[0] as String, Vector3.ZERO)
		flat.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0 + (entry[3] as float))) * Basis(Vector3.RIGHT, deg_to_rad(82.0))
				* Basis.from_scale(Vector3(1.0, 0.07, 1.0)), entry[2] as Vector3)
		var lowest: float = INF
		for mesh: Node in flat.find_children("*", "MeshInstance3D", true, false):
			var node: Node3D = mesh as Node3D
			var at: Transform3D = Transform3D.IDENTITY
			while node != traces:
				at = node.transform * at
				node = node.get_parent() as Node3D
			lowest = minf(lowest, (at * (mesh as MeshInstance3D).mesh.get_aabb()).position.y)
		flat.position.y -= lowest
	_mark(traces, "MugOnSill", Transform3D(Basis(Vector3.UP, deg_to_rad(150.0)), Vector3(-1.865, 1.272, -1.32)))


## Everything with a plug has it somewhere. The strip feeds what has a line on the sheet of the
## power strip (data/night.json); the outlet on the wall feeds the strip, the lamp and the candles.
func _cords() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	var strip: Node3D = firm.get_node("PowerStrip") as Node3D
	var big_switch: Node3D = firm.get_node("Switch") as Node3D
	var router: Node3D = firm.get_node("Router") as Node3D
	var top: float = 0.90
	var black := Color(0.05, 0.05, 0.055)
	var white := Color("cfcbbe")
	var grey := Color(0.30, 0.30, 0.31)
	var brown := Color("3c1d10")
	# Where it is seen past the monitor: in the night somebody has to find the strip's plug in it. The strip's own cord is the
	# only brown one in the room, and goes the short way up to it over a wall where nothing else hangs.
	var outlet: Node3D = _place(firm, "wall_outlet", "WallOutlet", Vector3(-0.83, 1.30, -3.0))
	var ends: Array[Vector3] = []
	var feed := Node3D.new()
	_add(firm, feed, "StripFeed")
	var candle := Node3D.new()
	_add(firm, candle, "CandleCord")
	for i: int in 3:
		var plug: Node3D = _place([firm, candle, feed][i] as Node3D, "power_plug%s" % ["", "_white", "_brown"][i], "PlugInWall", Vector3.ZERO)
		plug.transform = outlet.transform * _local(outlet, "Socket_%d" % (i + 1)) * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad([-4.0, 3.0, 1.0][i])), Vector3.ZERO)
		ends.append(plug.transform * _local(plug, "Cable_Out").origin)

	# In the night the strip's own plug has to come out of the wall, and may go back.
	_spot(feed, "UseWallPlug", "wall_plug", "", (feed.get_node("PlugInWall") as Node3D).position + Vector3(0.012, -0.004, 0.03), 0.045, 1.9)
	feed.get_node("UseWallPlug").set("enabled", false)
	# Pulled out it lies on top of the strip, on its edge, with the pins toward the room (game/devices/strip_plugs.gd).
	var ledge: Vector3 = strip.transform * Vector3(-0.066, 0.029, 0.022)
	var lies := Transform3D(Basis(Vector3.BACK, deg_to_rad(5.0)) * Basis(Vector3.UP, Vector3(0.707, 0, -0.707), Vector3(-0.707, 0, -0.707)).orthonormalized(), ledge + Vector3(0, 0.0190, 0))
	_mark(feed, "PlugLies", lies)
	_spot(feed, "UseLoosePlug", "wall_plug", "", lies.origin + Vector3(-0.012, 0, 0.012), 0.035, 1.9)
	feed.get_node("UseLoosePlug").set("enabled", false)
	feed.get_node("UseLoosePlug").set("priority", 0)  # before the strip that it lies on

	var lamp_out: Vector3 = _marker(firm.get_node("ArmLamp") as Node3D, "Cable_Out").origin
	_cable(firm, "ArmLampCable", [lamp_out + Vector3(0, 0.0025, 0), lamp_out + Vector3(-0.004, 0.012, -0.006), Vector3(-1.525, 0.965, -2.985), Vector3(-1.470, 1.035, -2.984),
			Vector3(-1.20, 1.030, -2.990), Vector3(-0.985, 1.060, -2.990), Vector3(-0.935, 1.160, -2.990), ends[0] + Vector3(-0.006, -0.040, -0.008), ends[0] + Vector3(0, -0.014, 0), ends[0]], 0.0028, black)

	var strip_in: Vector3 = _marker(strip, "Cable_In").origin
	_cable(feed, "Cable", [strip_in, strip_in + Vector3(0.001, 0.012, 0.001), strip_in + Vector3(0.016, 0.030, 0.004), ends[2] + Vector3(0.010, -0.030, 0.003), ends[2] + Vector3(0.001, -0.012, 0), ends[2]], 0.0036, brown)

	# The candlestick's lead: over the sill, down the wall and along it behind the bench.
	var from: Vector3 = _marker(scene_root.get_node("Room/AdventCandlestick") as Node3D, "Cable_Out").origin
	_cable(candle, "Cable", [from, from + Vector3(0.002, -0.003, -0.022), Vector3(-1.845, 1.2745, -1.86), Vector3(-1.838, 1.2745, -1.90), Vector3(-1.79, 1.2745, -1.985), Vector3(-1.757, 1.2745, -2.01),
			Vector3(-1.750, 1.262, -2.015), Vector3(-1.768, 1.225, -2.03), Vector3(-1.789, 1.165, -2.09), Vector3(-1.7945, 1.10, -2.30), Vector3(-1.7945, 1.075, -2.62),
			Vector3(-1.7940, 1.066, -2.90), Vector3(-1.782, 1.063, -2.970), Vector3(-1.755, 1.061, -2.988), Vector3(-1.700, 1.058, -2.9940), Vector3(-1.58, 1.045, -2.9945), Vector3(-1.25, 1.042, -2.9945), Vector3(-0.960, 1.075, -2.9945),
			Vector3(-0.872, 1.170, -2.9940), ends[1] + Vector3(-0.004, -0.028, -0.006), ends[1]], 0.0018, white)

	# The old router's lead comes down past the end of the shelf, and to its socket from above.
	# It is a node of its own: the game takes it away when that router is put on the upper shelf.
	var old := Node3D.new()
	_add(firm, old, "OldRouterLead")
	var plug: Vector3 = _plug_in(old, strip, 6, 183.0)
	var inlet: Transform3D = _marker(router, "Cable_Power")
	inlet = inlet.orthonormalized() * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var out: Vector3 = _iec(old, "InRouter", inlet, 0.0085)
	_cable(old, "Cable", [out, out + Vector3(-0.010, 0.0, -0.004), Vector3(out.x - 0.06, 1.538, -2.989), Vector3(-0.755, 1.537, -2.989), Vector3(-0.7765, 1.522, -2.989), Vector3(-0.7765, 1.485, -2.989),
			Vector3(-0.736, 1.41, -2.990), Vector3(-0.704, 1.335, -2.990), Vector3(-0.683, 1.300, -2.990), Vector3(-0.620, 1.264, -2.990), Vector3(-0.540, 1.240, -2.988),
			Vector3(plug.x - 0.018, 1.222, -2.972), plug + Vector3(-0.001, 0.014, -0.001), plug], 0.0033, black)

	plug = _plug_in(firm, strip, 7, -2.5)
	out = _iec(firm, "InSwitch", big_switch.transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.170, 0.0252, -0.1015)), 0.004)
	var socket := Marker3D.new()
	socket.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.170, 0.0252, -0.1015))
	_add(big_switch, socket, "Cable_PowerIn")
	_cable(firm, "SwitchPowerCable", [out, out + Vector3(0.002, 0.003, -0.012), Vector3(out.x + 0.012, 0.955, -2.988), Vector3(plug.x + 0.022, 1.01, -2.985),
			plug + Vector3(0.002, -0.022, -0.004), plug], 0.0033, black)

	# The radiator's lead runs behind the bench, along the wall and round the corner.
	plug = _plug_in(firm, strip, 8, 1.5, "power_plug_white")
	var heat: Vector3 = _marker(scene_root.get_node("Family/Radiator") as Node3D, "Cable_Out").origin
	_cable(firm, "RadiatorCable", [plug, plug + Vector3(0.001, -0.03, -0.004), Vector3(plug.x + 0.004, 0.97, -2.982), Vector3(plug.x + 0.002, 0.89, -2.9925),
			Vector3(plug.x - 0.006, 0.45, -2.9925), Vector3(plug.x - 0.03, 0.03, -2.985), Vector3(-0.42, 0.0044, -2.972), Vector3(-0.95, 0.0044, -2.978),
			Vector3(-1.45, 0.0044, -2.970), Vector3(-1.70, 0.0044, -2.962), Vector3(-1.768, 0.0044, -2.88), Vector3(-1.772, 0.0044, -2.50), Vector3(-1.757, 0.0044, -2.22),
			Vector3(-1.690, 0.0044, -2.085), Vector3(-1.610, 0.014, -2.015), heat + Vector3(-0.004, -0.045, -0.030), heat + Vector3(0, -0.006, -0.012), heat], 0.0036, white)

	# An extension lead to the kitchen table, for PC-2 and its screen: along the back wall
	# behind the boxes, to a block on the floor by the wall.
	plug = _plug_in(firm, strip, 9, -1.0)
	var block: Node3D = _place(firm, "extension_block", "TableBlock", Vector3(1.692, 0, -1.845), -86.0)
	var into: Vector3 = block.transform * _local(block, "Cable_In").origin
	_cable(firm, "TableLead", [plug, plug + Vector3(0.001, -0.03, -0.004), Vector3(plug.x + 0.006, 0.97, -2.980), Vector3(plug.x + 0.008, 0.89, -2.9925),
			Vector3(plug.x + 0.012, 0.45, -2.9925), Vector3(plug.x + 0.03, 0.03, -2.985), Vector3(-0.02, 0.0044, -2.970), Vector3(0.50, 0.0044, -2.978),
			Vector3(1.10, 0.0044, -2.972), Vector3(1.62, 0.0044, -2.965), Vector3(1.745, 0.0044, -2.90), Vector3(1.752, 0.0044, -2.55), Vector3(1.742, 0.0044, -2.22), Vector3(1.738, 0.0044, -2.08), Vector3(1.728, 0.0044, -2.00),
			into + Vector3(0.006, -0.008, -0.020), into], 0.0036, grey)
	_table_cables(firm)


## PC-2 and everything on Jocke's table. Its back is to the room, as on the bench.
func _table_cables(firm: Node3D) -> void:
	var wood: float = 0.72
	var black := Color(0.05, 0.05, 0.055)
	var beige := Color(0.62, 0.60, 0.54)
	var tower: Node3D = firm.get_node("Pc2") as Node3D
	var tube: Node3D = firm.get_node("Pc2Monitor/Model") as Node3D
	var block: Node3D = firm.get_node("TableBlock") as Node3D
	var rear: Vector3 = (tower.transform.basis * Vector3(0, 0, -1)).normalized()
	var away: Vector3 = tower.transform.basis * Vector3(1, 0, 0)
	var spots: Array[Vector3] = []
	for i: int in 2:
		var plug: Node3D = _place(firm, "power_plug", "TablePlug%d" % (i + 1), Vector3.ZERO)
		plug.transform = block.transform * _local(block, "Socket_%d" % (i + 1)) * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad([45.0, 225.0][i])), Vector3.ZERO)
		var at: Vector3 = plug.transform * _local(plug, "Cable_Out").origin
		spots.append(at)
		spots.append(at + (plug.transform.basis * Vector3(0, -1, 0)).normalized() * 0.03 + Vector3(0, -0.004, 0))

	var out: Vector3 = _iec(firm, "InTube", _marker(tube, "Cable_Power") * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 0.006)
	_cable(firm, "TubePowerCable", [out, out + Vector3(0.012, -0.010, 0.0), Vector3(1.7855, out.y - 0.05, out.z - 0.004), Vector3(1.7855, 0.60, out.z - 0.03),
			Vector3(1.783, 0.25, out.z - 0.02), Vector3(1.776, 0.075, out.z - 0.04), spots[1] + Vector3(0.026, 0.022, 0.0), spots[1] + Vector3(0.006, 0.004, 0.0), spots[0]], 0.0033, black)

	out = _iec(firm, "InPc2", _marker(tower, "Cable_Power"), 0.0)
	_cable(firm, "Pc2PowerCable", [out, out + rear * 0.02 + Vector3(0, -0.012, 0), out + rear * 0.035 + Vector3(0, -0.15, 0.012), Vector3(1.165, wood + 0.02, -1.065),
			Vector3(1.23, wood + 0.0045, -1.040), Vector3(1.45, wood + 0.0045, -1.045), Vector3(1.70, wood + 0.0045, -1.085), Vector3(1.776, wood + 0.002, -1.115),
			Vector3(1.785, 0.66, -1.13), Vector3(1.784, 0.30, -1.24), Vector3(1.776, 0.03, -1.42), Vector3(1.760, 0.0045, -1.62), spots[3] + Vector3(0.0, 0.0, 0.04), spots[3], spots[2]],
			0.0033, black)

	var screen_in: Vector3 = _connector(firm, tower, "Cable_Vga", "VgaInPc2")
	var screen_out: Vector3 = _connector(firm, tube, "Cable_Vga", "VgaInTube")
	_cable(firm, "Pc2VgaCable", [screen_in, screen_in + rear * 0.014, screen_in + rear * 0.030 + Vector3(0, -0.10, -0.006), Vector3(1.170, wood + 0.014, -1.250),
			Vector3(1.220, wood + 0.0045, -1.272), Vector3(1.32, wood + 0.0045, -1.306), Vector3(1.47, wood + 0.0045, -1.345), Vector3(1.62, wood + 0.0045, -1.420), Vector3(1.730, wood + 0.010, -1.580), Vector3(1.768, wood + 0.060, -1.690),
			Vector3(1.775, screen_out.y - 0.060, screen_out.z + 0.040), Vector3(minf(screen_out.x + 0.012, 1.793), screen_out.y - 0.010, screen_out.z + 0.003), screen_out], 0.0035, black)

	var keys: Vector3 = _marker(firm.get_node("Pc2Keyboard") as Node3D, "Cable_Out").origin
	var keys_in: Vector3 = _connector(firm, tower, "Cable_Kbd", "KeysInPc2")
	_cable(firm, "Pc2KeyboardCable", [keys, keys + Vector3(0.018, -0.006, 0.02), Vector3(1.365, wood + 0.0035, -1.62), Vector3(1.358, wood + 0.0035, -1.46),
			Vector3(1.295, wood + 0.0035, -1.345), Vector3(1.215, wood + 0.010, -1.300), keys_in + rear * 0.026 + away * 0.046 + Vector3(0, -0.18, 0), keys_in + rear * 0.012 + away * 0.022 + Vector3(0, -0.026, 0), keys_in],
			0.0022, beige)
	var hand: Vector3 = _marker(firm.get_node("Pc2Mouse") as Node3D, "Cable_Out").origin
	var hand_in: Vector3 = _connector(firm, tower, "Cable_Mouse", "MouseInPc2")
	_cable(firm, "Pc2MouseCable", [hand, hand + Vector3(0.024, -0.003, 0.008), Vector3(1.308, wood + 0.0032, -1.425), Vector3(1.240, wood + 0.0032, -1.365),
			Vector3(1.150, wood + 0.0032, -1.300), Vector3(1.125, wood + 0.012, -1.225), hand_in + rear * 0.042 + Vector3(0, -0.19, -0.005), hand_in + rear * 0.016 + Vector3(0, -0.010, 0), hand_in], 0.0018, beige)


# ---------------------------------------------------------------------------
# The family

func _family_things() -> void:
	var family: Node3D = _group("Family")
	_place(family, "radiator", "Radiator", Vector3(-1.52, 0, -1.72), 90.0 + 6.0)
	# Summer tyres, stacked in October and not touched since.
	var marks: Array[String] = ["VB", "HF", "HB", "VF"]
	var offsets: Array[Vector2] = [Vector2(0, 0), Vector2(0.012, -0.02), Vector2(-0.018, 0.008), Vector2(0.02, 0.026)]
	var turns: Array[float] = [10.0, 143.0, 261.0, 48.0]
	var chalk_at: Array[float] = [62.0, 48.0, 71.0, 55.0]
	# One node for all four, because one Saturday the family fetches them.
	var stack := Node3D.new()
	stack.position = TYRES_AT
	_add(family, stack, "TyreStack")
	for i: int in 4:
		var at := Vector3(offsets[i].x, 0.207 * float(i), offsets[i].y)
		_place(stack, "tyre", "Tyre" + marks[i], at, turns[i])
		var angle: float = deg_to_rad(chalk_at[i])
		var outward := Vector3(sin(angle), 0, cos(angle))
		var facing := Basis(Vector3.UP, angle) * Basis(Vector3.FORWARD, deg_to_rad(-6.0 + 5.0 * float(i)))
		_writing(stack, "Chalk" + marks[i], marks[i], at + outward * 0.3175 + Vector3(0, 0.104, 0), facing, 0.07, CHALK)
	_place(family, "paint_tin", "PaintTin", Vector3(-1.58, 0, 0.12), 70.0)
	_place(family, "kicksled", "Kicksled", Vector3(1.29, 0, 1.99), 196.0)
	_place(family, "snow_shovel", "SnowShovel", Vector3(-1.66, 0, 2.55), 80.0, Vector3(0, 0, 9.0))
	# Leaning so that the tips rest on the wall.
	_place(family, "skis", "Skis", Vector3(1.58, 0, 1.52), -90.0, Vector3(-6.0, 0, 0))
	_family_wall(family)
	var box_a: Node3D = _place(family, "moving_box", "BoxBooks", Vector3(1.38, 0, -2.74), -3.0)
	var box_b: Node3D = _place(family, "moving_box", "BoxChristmas", Vector3(1.35, 0.342, -2.71), 9.0)
	var side_a: Transform3D = _marker(box_a, "Label_Side")
	_writing(family, "BoxBooksText", "BÖCKER PAPPA", side_a.origin + side_a.basis.orthonormalized() * Vector3(0, 0, 0.001),
			side_a.basis.orthonormalized() * Basis(Vector3.FORWARD, deg_to_rad(-2.0)), 0.06, MARKER_BLACK)
	var side_b: Transform3D = _marker(box_b, "Label_Side")
	_writing(family, "BoxChristmasText", "JULSAKER", side_b.origin + side_b.basis.orthonormalized() * Vector3(0, 0, 0.001),
			side_b.basis.orthonormalized() * Basis(Vector3.FORWARD, deg_to_rad(4.0)), 0.07, MARKER_BLACK)


## What a family with a car, a garden and winters keeps along the wall nobody works at. Each has
## ended up where it is used or where there was room, and none of it can be clicked.
func _family_wall(family: Node3D) -> void:
	# Hall carpet at the height of the car door, from when the car still stood in here.
	_place(family, "carpet_strip", "CarpetStrip", Vector3(1.8, 0.69, 0.98), -90.0)
	# The tools went one by one, to the house and to the workbench.
	_place(family, "tool_board", "ToolBoard", Vector3(1.8, 1.60, 0.56), -90.0, Vector3(0, 0, 1.1))
	# Outgrown. It leans on the wall with the handlebar, and nobody has pumped the tyre.
	_place(family, "child_bike", "ChildBike", Vector3(1.536, 0.0034, 0.74), -90.0 + 2.5)
	_place(family, "garden_hose", "GardenHose", Vector3(1.8, 1.64, 1.93), -90.0)
	_place(family, "window_sash", "WindowSash", Vector3(1.685, 0.0015, 2.27), -90.0 - 3.0, Vector3(-5.2, 0, 0))
	# Where a cupboard hung, the paint is the colour it was, and the dust has drawn its edge.
	var ghost: Node3D = _place(family, "cupboard_rail", "CupboardGhost", Vector3(1.8, 1.62, 2.60), -90.0)
	var fill := GradientTexture2D.new()
	fill.width = 128
	fill.height = 128
	fill.fill = GradientTexture2D.FILL_SQUARE
	fill.fill_from = Vector2(0.5, 0.5)
	fill.fill_to = Vector2(1.0, 0.5)
	fill.gradient = Gradient.new()
	# Clean inside, and outside it thirty years of dirt that thins out. No line round it: a line
	# makes it a hatch that somebody wants to open.
	fill.gradient.offsets = PackedFloat32Array([0.0, 0.80, 0.83, 1.0])
	fill.gradient.colors = PackedColorArray([Color(0.82, 0.78, 0.62, 0.40), Color(0.80, 0.76, 0.60, 0.34),
			Color(0.30, 0.27, 0.22, 0.24), Color(0.30, 0.27, 0.22, 0.0)])
	var stain := StandardMaterial3D.new()
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.albedo_texture = fill
	stain.roughness = 0.9
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.80)
	quad.material = stain
	var mark := MeshInstance3D.new()
	mark.mesh = quad
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.position = Vector3(0, 0, 0.0012)
	mark.rotation_degrees = Vector3(0, 0, -0.6)
	_add(ghost, mark, "Mark")
	# Comes in from the shed when the snow has gone. The game says when.
	_place(family, "leaf_rake", "LeafRake", Vector3(1.645, 0.001, 1.60), -90.0 + 4.0, Vector3(-5.0, 0, 1.5))


# ---------------------------------------------------------------------------
# Light

func _lights() -> void:
	var lights: Node3D = _group("Lights")
	_place(lights, "tube_fixture", "TubeFixture", Vector3(-0.55, 2.4, -1.95), 2.0)
	# Two lights along the fitting stand in for the tubes. Only one casts shadows.
	for i: int in 2:
		var tube := OmniLight3D.new()
		tube.light_color = TUBE_WHITE
		tube.light_energy = 0.21
		# Far enough that the door end is dim, not black: a parcel left there can be seen.
		tube.omni_range = 9.0
		tube.omni_attenuation = 1.0
		tube.light_size = 0.35
		tube.shadow_enabled = i == 0
		tube.shadow_blur = 2.5
		tube.position = Vector3(-0.85 + 0.6 * float(i), 2.31, -1.95)
		_add(lights, tube, "TubeLight%d" % (i + 1))
	# The fitting hangs across the room from the wall with the drawings, and its own housing shades it. What the tubes throw
	# there from the ceiling is this one.
	var spill := SpotLight3D.new()
	spill.light_color = TUBE_WHITE
	spill.light_energy = 0.55
	spill.light_indirect_energy = 0.0
	spill.light_specular = 0.0
	spill.spot_range = 4.5
	spill.spot_attenuation = 0.8
	spill.spot_angle = 34.0
	spill.spot_angle_attenuation = 0.5
	_add(lights, spill, "ByTheDrawingsLight")
	spill.look_at_from_position(Vector3(-0.35, 2.30, -1.55), Vector3(1.8, 1.72, -0.90), Vector3.UP)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(3.6, 2.4, 6.0)
	probe.position = Vector3(0, 1.2, 0)
	probe.origin_offset = Vector3(-0.6, 0.1, -1.6)
	probe.box_projection = true
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_add(lights, probe, "RoomReflections")
	# The monitor lights whoever sits in front of it.
	var screen := OmniLight3D.new()
	screen.light_color = Color("a9c0de")
	screen.light_energy = 0.22
	screen.omni_range = 1.1
	screen.light_specular = 0.0
	screen.position = Vector3(-1.02, 1.17, -2.62)
	_add(lights, screen, "ScreenLight")
	# The old tube lights the face of whoever sits at it.
	var tube := OmniLight3D.new()
	tube.light_color = Color("b7c9df")
	tube.light_energy = 0.55
	tube.omni_range = 1.5
	tube.omni_attenuation = 1.4
	tube.light_specular = 0.0
	tube.shadow_enabled = true
	tube.position = Vector3(1.22, 1.02, -1.79)
	_add(lights, tube, "TubeScreenLight")


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("142743")
	sky_material.sky_horizon_color = Color("4a74a3")
	sky_material.sky_curve = 0.12
	sky_material.ground_bottom_color = Color("0c1420")
	sky_material.ground_horizon_color = Color("4a74a3")
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.background_energy_multiplier = 1.5
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.08
	env.sdfgi_use_occlusion = true
	# The sky does not light the room through the walls: only what comes in at the window.
	env.sdfgi_read_sky_light = false
	env.sdfgi_energy = 2.2
	env.sdfgi_bounce_feedback = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color("a9b8c8")
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 24.0
	env.volumetric_fog_ambient_inject = 0.2

	var world := WorldEnvironment.new()
	world.environment = env
	_add(scene_root, world, "WorldEnvironment")


func _second_desk() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	var top: float = 0.72
	# An old kitchen table along the right wall, for the second PC.
	_place(firm, "side_table", "SideTable", Vector3(1.42, 0, -1.55), 90.0)
	var crt: Node3D = _monitor(firm, "crt_monitor", "Pc2Monitor", "pc2", Vector2i(1280, 960), Vector3(1.50, top, -1.80), -90.0 + 6.0)
	crt.set("border", Vector4(26, 22, 26, 44))  # a tube never fills its glass
	crt.set("usable", false)  # Jocke is sitting at it
	_place(firm, "keyboard", "Pc2Keyboard", Vector3(1.24, top, -1.76), -90.0 - 3.0)
	_place(firm, "mouse", "Pc2Mouse", Vector3(1.21, top, -1.47), -90.0 + 12.0)
	_device(firm, "pc_tower_b", "Pc2", "pc2", PackedStringArray(["eth0"]), Vector3(1.47, top, -1.20), 104.0, Vector3(0, 0.45, 0))
	# Jocke, on the kitchen chair. Blender front (-Y) is Godot +Z; +90 turns it to +X.
	_place(firm, "kitchen_chair", "KitchenChair", Vector3(0.80, 0, -1.76), 90.0 - 4.0)
	var jocke := Node3D.new()
	jocke.set_script(FriendViewScript)
	jocke.position = Vector3(0.80, 0, -1.76)
	jocke.rotation_degrees = Vector3(0, 90.0 - 2.0, 0)
	_add(firm, jocke, "Jocke")
	_place(jocke, "friend", "Model", Vector3.ZERO)
	_spot(jocke, "AskFriend", "friend", "", Vector3(0, 0.95, 0), 0.30, 3.2)


func _player_and_helpers() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(0.45, 0, 0.9)
	player.collision_layer = 2
	player.collision_mask = 1
	_add(scene_root, player, "Player")
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.7
	body.shape = capsule
	body.position = Vector3(0, 0.85, 0)
	_add(player, body, "Body")
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.03
	camera.far = 80.0
	camera.position = Vector3(0, 1.62, 0)
	camera.current = true
	_add(player, camera, "Camera")

	var sounds := Node.new()
	sounds.set_script(SoundBankScript)
	_add(scene_root, sounds, "Sounds")
	var cables := Node3D.new()
	_add(scene_root, cables, "Cables")
	var ui := CanvasLayer.new()
	_add(scene_root, ui, "Ui")


func _collision() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "Solid")
	# [name, size, centre]
	var boxes: Array[Array] = [
		["Floor", Vector3(4.0, 0.2, 6.4), Vector3(0, -0.1, 0)],
		["WallBack", Vector3(4.0, 2.4, 0.2), Vector3(0, 1.2, -3.1)],
		["WallDoorLeft", Vector3(0.8, 2.4, 0.2), Vector3(-1.6, 1.2, 3.1)],
		["WallDoorRight", Vector3(0.8, 2.4, 0.2), Vector3(1.6, 1.2, 3.1)],
		# Off while the garage door is up and there is something to walk out for.
		["Doorway", Vector3(2.4, 2.4, 0.2), Vector3(0, 1.2, 3.1)],
		["WallLeft", Vector3(0.2, 2.4, 6.4), Vector3(-1.9, 1.2, 0)],
		["WallRight", Vector3(0.2, 2.4, 6.4), Vector3(1.9, 1.2, 0)],
		["Bench", Vector3(2.0, 0.95, 0.62), Vector3(-0.72, 0.475, -2.675)],
		["SideTable", Vector3(0.70, 0.80, 1.10), Vector3(1.42, 0.40, -1.55)],
		["Jocke", Vector3(0.62, 1.3, 0.74), Vector3(0.80, 0.65, -1.76)],
		["Stool", Vector3(0.28, 0.6, 0.28), Vector3(-0.98, 0.3, -2.02)],
		["TyreStack", Vector3(0.60, 0.9, 0.60), Vector3(-1.42, 0.45, -0.55)],
		["Radiator", Vector3(0.26, 0.65, 0.42), Vector3(-1.52, 0.32, -1.72)],
		["Boxes", Vector3(0.62, 0.7, 0.36), Vector3(1.37, 0.35, -2.73)],
		["CableBox", Vector3(0.36, 0.36, 0.24), Vector3(0.62, 0.18, -2.74)],
		["Sled", Vector3(0.45, 0.9, 1.3), Vector3(1.33, 0.45, 2.1)],
		["AlongTheWall", Vector3(0.40, 0.8, 1.15), Vector3(1.60, 0.4, 0.75)],
	]
	for entry: Array in boxes:
		var shape := BoxShape3D.new()
		shape.size = entry[1] as Vector3
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = entry[2] as Vector3
		_add(solid, collider, entry[0] as String)


# ---------------------------------------------------------------------------
# Stage (a), "Online": the papers, the calendar, and the things that arrive later.
# What arrives later is in the scene from the start, hidden. The game shows it when the
# state says so. A hidden thing cannot be clicked (Interactable checks visibility), and
# the two boxes on the floor have their own colliders under Solid, disabled until then.

## A named point inside a placed model, as a transform relative to that model's node.
func _local(instance: Node3D, marker_name: String) -> Transform3D:
	var node: Node3D = instance.find_child(marker_name, true, false) as Node3D
	if node == null:
		push_error("No marker %s in %s" % [marker_name, instance.name])
		return Transform3D.IDENTITY
	var xform: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up != null and up != instance:
		if up is Node3D:
			xform = (up as Node3D).transform * xform
		up = up.get_parent()
	return xform.orthonormalized()


## Printed text on a model. `at` is the top of the column, in the frame of the print: the
## text faces +Z, runs along +X and goes down -Y. `em` is the height of the type in metres.
## With a column width the text wraps, and `at` is the top centre of the column.
func _printed(parent: Node, label_name: String, text: String, at: Transform3D, em: float, font: Font,
		colour: Color, column: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 48
	label.pixel_size = em / 48.0
	label.modulate = colour
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.horizontal_alignment = align as HorizontalAlignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if column > 0.0:
		label.width = column / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# A Label3D starts at its origin when it is set left, so step back half a column.
		at = at * Transform3D(Basis.IDENTITY, Vector3(-column / 2.0, 0, 0))
	label.transform = at
	_add(parent, label, label_name)
	return label


## Something that plugs into the power strip, with its lead. `socket` counts from the
## rocker switch, 0 to 5. The lead runs from the plug-in adapter through `via` (room
## space) to `to` (room space). Everything is put under `owner_node`, so it hides with it.
func _powered(owner_node: Node3D, strip: Node3D, socket: int, variant: String, lean: float,
		via: Array[Vector3], to: Vector3, colour: Color) -> void:
	var seat := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(lean)), Vector3(-0.150 + 0.058 * float(socket), 0, 0.0402))
	var room: Transform3D = strip.transform * seat
	var inverse: Transform3D = owner_node.transform.affine_inverse()
	var adapter: Node3D = _place(owner_node, "power_adapter_" + variant, "PowerAdapter", Vector3.ZERO)
	adapter.transform = inverse * room
	var points: Array[Vector3] = [inverse * (room * _local(adapter, "Cable_Out").origin)]
	points.append(points[0] + inverse.basis * Vector3(0, -0.018, 0))
	for point: Vector3 in via:
		points.append(inverse * point)
	points.append(inverse * to)
	_cable(owner_node, "PowerLead", points, 0.0019, colour)


func _price(amount: int) -> String:
	var digits: String = str(amount)
	if digits.length() > 3:
		digits = digits.substr(0, digits.length() - 3) + " " + digits.substr(digits.length() - 3)
	return digits + ":-"


func _online_things() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	var top: float = 0.90
	var strip: Node3D = firm.get_node("PowerStrip") as Node3D
	var big_switch: Node3D = firm.get_node("Switch") as Node3D
	var lead_black := Color(0.05, 0.05, 0.055)
	var lead_grey := Color(0.16, 0.16, 0.17)

	# --- On the bench from the first day -------------------------------------------------
	# The ISP's leaflet came through the letter box and was dropped on the switch.
	var on_switch: Vector3 = big_switch.transform * Vector3(0.036, 0.0474, -0.022)
	var leaflet: Node3D = _place(firm, "leaflet", "Leaflet", on_switch, 3.0 + 98.0)
	_spot(leaflet, "ReadLeaflet", "leaflet", "", Vector3(0, 0.02, 0), 0.10)

	# Datorhallen's price list lies where a hand gets at it, beside the keyboard, with the cash book behind it.
	var price_list: Node3D = _place(firm, "price_list", "PriceList", Vector3(-1.352, top, -2.572), 5.0)
	_spot(price_list, "ReadPriceList", "pricelist", "", Vector3(0, 0.01, -0.02), 0.075)
	var shop: Dictionary = _json("res://data/shop.json")
	var what: Dictionary = {"r5": "Bredbandsrouter. 1 internet, 4 LAN.", "r5g": "Samma router med gigabit.",
			"s8": "Switch, 8 portar 10/100."}
	var names: String = ""
	var prices: String = ""
	for item: Variant in shop.get("items", []) as Array:
		var entry: Dictionary = item as Dictionary
		if entry.has("from") or entry.has("sold_by"):
			continue  # The shop looks these up when somebody asks. They are not on the printed list.
		names += "%s\n    %s\n" % [str(entry.get("name", "")), str(what.get(str(entry.get("id", "")), ""))]
		prices += _price(int(entry.get("price", 0))) + "\n\n"
	var items_at: Transform3D = _local(price_list, "Text_Items")
	_printed(price_list, "Items", names.strip_edges(false, true), items_at * Transform3D(Basis.IDENTITY, Vector3(-0.085, 0, 0)),
			0.0052, print_font, PRINT_DARK)
	_printed(price_list, "Prices", prices.strip_edges(false, true), items_at * Transform3D(Basis.IDENTITY, Vector3(0.085, 0, 0)),
			0.0052, print_font, PRINT_DARK, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)

	var cash_book: Node3D = _place(firm, "cash_book", "CashBook", Vector3(-1.335, top + 0.0011, -2.812), -14.0)
	_spot(cash_book, "ReadCashBook", "cashbook", "", Vector3(0, 0.02, 0.01), 0.10)
	var year_at: Transform3D = _local(cash_book, "Label_Year")
	_writing(cash_book, "YearText", "2008", year_at.origin, year_at.basis * Basis(Vector3(0, 0, 1), deg_to_rad(-3.0)),
			0.0085, PEN_BLUE)

	# Micke's mail. Jocke printed it at work, carried it folded, and put the corner under
	# the tower so the door would not blow it off the bench.
	var mail: Node3D = _place(firm, "micke_mail", "MickeMail", Vector3(0.155, top, -2.545), -19.0)
	# The rest of it lies on the cables from the wall, so it slopes up from the tower.
	var held := Vector3(0.06, top, -2.68)
	var sloped := Basis(Vector3(1, 0, 1).normalized().cross(Vector3.UP), deg_to_rad(2.0))
	mail.transform = Transform3D(sloped, held - sloped * held) * mail.transform
	_spot(mail, "ReadMail", "mail", "", Vector3(0.02, 0.02, 0.03), 0.12)
	var mail_text: String = ("Från: Micke Sandin <micke@vrangbomk.example>\nTill: Jocke\nSkickat: to 24 jan 2008 23:12\n"
			+ "Ämne: server?? (långt, sorry)\n\ntja jocke\n"
			+ "webbhotellet har raderat bildmappen igen. andra gången. \"för mycket disk\" skriver dom.\n"
			+ "och resultatscriptet får jag fortfarande inte köra.\n"
			+ "jag vill ha en egen burk där jag är root. har din polare i garaget plats för en till? "
			+ "vad kostar det i månaden? och hur snart, första tävlingen går i maj.\n"
			+ "grön flagg när ni är klara\n/micke")
	_printed(mail, "Text", mail_text, _local(mail, "Text_Top"), 0.0034, mail_font, PRINT_DARK, 0.172)

	# The calendar from the tyre workshop, on a nail beside the bench. It hangs a little off.
	var calendar: Node3D = _place(firm, "wall_calendar", "WallCalendar", Vector3(-1.8, 1.745, -2.47), 90.0, Vector3(0, 0, 1.3))
	calendar.set_script(WallCalendarScript)
	_spot(calendar, "UseCalendar", "calendar", "", Vector3(0, -0.21, 0.01), 0.20, 2.4)

	# Until there is an office the drawings of our customers' networks hang over Jocke's table: data/wall.json says where.
	var drawings: Node3D = PaperWall.new()
	drawings.set("which", "garage")
	drawings.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(1.7985, 0, 0))
	_add(firm, drawings, "Papers")

	# A second shelf for what is not in use: an offcut of the bench's chipboard on two
	# angle brackets. So far it holds the roll of tape every label was torn from. The old
	# router goes here when the new one takes its place.
	_place(firm, "store_shelf", "StoreShelf", Vector3(-0.62, 1.88, -3.0), 0.0, Vector3(0, 0, 0.6))
	_place(firm, "tape_roll", "TapeRoll", Vector3(-0.432, 1.8795, -2.878), 140.0)
	var put_away := Marker3D.new()
	put_away.position = Vector3(-0.70, 1.88, -2.895)
	put_away.rotation_degrees = Vector3(0, 6.0, 0)
	_add(firm, put_away, "OldRouterShelf")

	# --- Hidden until the game shows them ------------------------------------------------
	# The fibre box, where the installer drilled through the back wall, past the end of the bench.
	var fibre: Node3D = _device(firm, "fibre_box", "FibreBox", "fibre", PackedStringArray(["lan"]),
			Vector3(0.52, 1.50, -3.0), 0.0, Vector3(-0.09, 0.07, 0.13))
	fibre.rotation_degrees = Vector3(0, 0, -0.7)
	var fibre_in: Vector3 = fibre.transform * _local(fibre, "Cable_Power").origin
	_powered(fibre, strip, 5, "b", 2.0, [Vector3(-0.458, 0.915, -2.962), Vector3(-0.36, 0.9032, -2.974),
			Vector3(-0.05, 0.9032, -2.977), Vector3(0.22, 0.9032, -2.972), Vector3(0.275, 0.9040, -2.974),
			Vector3(0.325, 0.888, -2.978), Vector3(0.405, 0.95, -2.984), Vector3(0.455, 1.12, -2.988),
			fibre_in + Vector3(-0.002, -0.07, 0)], fibre_in, lead_grey)
	# The installer signed it off with the pen from his breast pocket.
	_writing(fibre, "InstallerMark", "ok /BL", Vector3(0.034, 0.0675, 0.0404),
			Basis(Vector3(0, 0, 1), deg_to_rad(7.0)), 0.0075, PEN_BLUE)
	fibre.visible = false

	var letter: Node3D = _place(firm, "isp_letter", "IspLetter", Vector3(0.805, 1.475, -3.0), 0.0, Vector3(0, 0, -2.6))
	_spot(letter, "ReadLetter", "letter", "", Vector3(0, 0.0, 0.01), 0.15, 2.0)
	var isp: Dictionary = _json("res://data/isp.json")
	var body_at: Transform3D = _local(letter, "Text_Body")
	var left := Transform3D(Basis.IDENTITY, Vector3(-0.086, 0, 0))
	_printed(letter, "Title", "Anslutningsuppgifter", body_at * left, 0.0058, letter_bold, PRINT_DARK)
	_printed(letter, "Body", "Lämnas av installatören.\n\nTill abonnenten.\nFastigheten har i dag anslutits till stadsnätet. "
			+ "Fiberboxen tillhör Gästrike Stadsnät. Öppna den inte, flytta den inte och böj inte den gula fibern.\n"
			+ "Egen utrustning ansluts i nätverksuttaget under boxen.",
			body_at * Transform3D(Basis.IDENTITY, Vector3(0, -0.0085, 0)), 0.0042, letter_font, PRINT_DARK, 0.172)
	_printed(letter, "Values", "IP-adress     %s\nNätmask       %s\nGateway       %s\nNamnserver    %s" % [
			str(isp.get("fixed_address", "")), str(isp.get("mask", "")), str(isp.get("gateway", "")), str(isp.get("dns", ""))],
			_local(letter, "Text_Values") * left, 0.0040, mail_font, PRINT_DARK)
	_printed(letter, "Foot", "Felanmälan 08-465 004 60, vardagar 08.00 till 11.30 och 13.00 till 15.00.\nSpara detta brev.\n\n"
			+ "Kundtjänst, Gästrike Stadsnät", _local(letter, "Text_Foot"), 0.0042, letter_font, PRINT_DARK, 0.172)
	letter.visible = false

	# The new router, on the bench shelf beside the old one, with the sockets turned to the
	# room.
	var router5: Node3D = _device(firm, "router5", "Router5", "router5",
			PackedStringArray(["wan", "lan1", "lan2", "lan3", "lan4"]), Vector3(-0.300, 1.52, -2.878), 3.0, Vector3(0, 0.07, 0))
	_spot(router5, "UseRouter5", "router5", "router5", Vector3(0, 0.05, 0), 0.11)
	_printed(router5, "ModelLabel", "R5", _local(router5, "Label_Model") * Transform3D(Basis.IDENTITY, Vector3(-0.0058, 0.0034, 0)),
			0.0058, print_bold, PRINT_DARK)
	var router5_in: Vector3 = router5.transform * _local(router5, "Cable_Power").origin
	_powered(router5, strip, 4, "a", -1.5, [Vector3(-0.508, 0.990, -2.898), Vector3(-0.478, 0.972, -2.872), Vector3(-0.438, 1.03, -2.850),
			Vector3(-0.385, 1.36, -2.800), Vector3(-0.350, 1.505, -2.776), router5_in + Vector3(0, -0.004, 0.022)],
			router5_in, lead_black)
	router5.visible = false

	# The small switch, in the gap between the monitor and the big switch.
	var switch8_ports := PackedStringArray()
	for number: int in range(1, 9):
		switch8_ports.append(str(number))
	var switch8: Node3D = _device(firm, "switch8", "Switch8", "switch8", switch8_ports,
			Vector3(-0.860, top, -2.832), -5.0, Vector3(0, 0.05, 0))
	var switch8_in: Vector3 = switch8.transform * _local(switch8, "Cable_Power").origin
	_powered(switch8, strip, 2, "b", -2.5, [Vector3(-0.692, 1.010, -2.926), Vector3(-0.704, 0.97, -2.924), Vector3(-0.740, 0.912, -2.930),
			Vector3(-0.790, 0.9032, -2.930), switch8_in + Vector3(0.004, -0.004, -0.020)], switch8_in, lead_grey)
	switch8.visible = false

	# Datorhallen leaves the boxes just inside the garage door when nobody is in.
	var solid: Node = scene_root.get_node("Solid")
	var boxes: Array[Array] = [
		["ShopBoxRouter", "shop_box_router", "router5", Vector3(-0.56, 0, 2.47), 13.0, Vector3(0.300, 0.110, 0.220), "2217"],
		["ShopBoxSwitch", "shop_box_switch", "switch8", Vector3(-0.07, 0, 2.61), -24.0, Vector3(0.240, 0.085, 0.170), "2219"],
	]
	for entry: Array in boxes:
		var size: Vector3 = entry[5] as Vector3
		var box: Node3D = _place(firm, entry[1] as String, entry[0] as String, entry[3] as Vector3, entry[4] as float)
		_spot(box, "OpenBox", "shopbox", entry[2] as String, Vector3(0, size.y, 0), 0.19, 2.6)
		var order_at: Transform3D = _local(box, "Label_Order")
		_writing(box, "OrderText", entry[6] as String, order_at.origin,
				order_at.basis * Basis(Vector3(0, 0, 1), deg_to_rad(4.0)), 0.0085, MARKER_BLACK)
		if box.find_child("Label_Model", true, false) != null:
			_printed(box, "ModelLabel", "R5", _local(box, "Label_Model") * Transform3D(Basis.IDENTITY, Vector3(-0.006, 0.0058, 0)),
					0.0098, print_bold, PRINT_DARK)
		box.visible = false
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = (entry[3] as Vector3) + Vector3(0, size.y / 2.0, 0)
		collider.rotation_degrees = Vector3(0, entry[4] as float, 0)
		collider.disabled = true
		_add(solid, collider, entry[0] as String)


# ---------------------------------------------------------------------------
# Stage (b), "The first customer": the server on the tyres, what it takes to get it there,
# Micke and his laptop, and the paper. As in stage (a) it is all here from the start,
# hidden, and what is solid has its collider under Solid, disabled.

## A solid box under Solid with the name of the node it belongs to, off until it is shown.
func _late_solid(node_name: String, size: Vector3, centre: Vector3, yaw: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = centre
	collider.rotation_degrees = Vector3(0, yaw, 0)
	collider.disabled = true
	_add(scene_root.get_node("Solid"), collider, node_name)


func _mark(parent: Node, mark_name: String, at: Transform3D) -> void:
	var mark := Marker3D.new()
	mark.transform = at
	_add(parent, mark, mark_name)


## A strip of masking tape over a lead on the floor: it climbs the lead and comes down again.
func _floor_tape(parent: Node3D, tape_name: String, at: Vector3, yaw: float, length: float) -> void:
	var tape: Material = load(MATERIALS + "MaskingTape.tres") as Material
	var strip := Node3D.new()
	strip.position = at
	strip.rotation_degrees = Vector3(0, yaw, 0)
	_add(parent, strip, tape_name)
	_box(strip, "Over", Vector3(0.009, 0.0005, 0.048), Vector3(0, 0.0074, 0), tape)
	for side: int in 2:
		var direction: float = -1.0 if side == 0 else 1.0
		var slope: float = atan2(0.0068, 0.020)
		var piece: MeshInstance3D = _box(strip, "Slope%d" % (side + 1), Vector3(0.0212, 0.0005, 0.048),
				Vector3(direction * 0.0143, 0.0040, 0), tape)
		piece.rotation.z = -direction * slope
		var flat: float = length / 2.0 - 0.024 + (0.012 if side == 0 else 0.0)
		_box(strip, "Flat%d" % (side + 1), Vector3(flat, 0.0005, 0.048), Vector3(direction * (0.024 + flat / 2.0), 0.0005, 0), tape)


func _customer_things() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	_server_things(firm)
	_visitor_things(firm)
	_paper_things(firm)


func _server_things(firm: Node3D) -> void:
	# Where the top tyre carries it. The feet stand on the crown of the sidewall, 264 mm
	# from the middle, and 27 kilos press them 3 mm into the rubber.
	var tyre: Node3D = scene_root.get_node("Family/TyreStack/TyreVF") as Node3D
	var level := Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), TYRES_AT + tyre.position + Vector3(0, 0.200, 0))
	# One foot is gone, front right. Without it the case tips over the line between the two
	# feet next to it, until the bottom of the case meets the tyre 25 mm down.
	var foot := Vector2(0.085, 0.250)
	var across: float = 2.0 * foot.x * foot.y / foot.length()
	var tip: float = atan(0.025 / across)
	var hinge := Vector3(foot.x, 0, -foot.y).normalized()
	var crooked := level * Transform3D(Basis(hinge, tip), Vector3.ZERO)
	_mark(firm, "ServerLevel", level)
	_mark(firm, "ServerCrooked", crooked)
	_mark(firm, "PuckSpot", level * Transform3D(Basis(Vector3.UP, deg_to_rad(34.0)), Vector3(foot.x + 0.004, 0, foot.y - 0.003)))

	var puck: Node3D = _place(firm, "puck", "Puck", Vector3(-0.935, 0.9012, -2.412), 24.0)
	_spot(puck, "TakePuck", "thing", "puck", Vector3(0, 0.02, 0), 0.06)
	puck.visible = false

	var server: Node3D = _device(firm, "server", "Server", "server", PackedStringArray(["eth0"]), level.origin, 8.0, Vector3(0, 0.52, 0))
	server.set_script(ServerViewScript)
	server.set("device_id", "server")
	server.set("port_names", PackedStringArray(["eth0"]))
	server.set("flag_offset", Vector3(0, 0.52, 0))
	server.set("crooked_mark", NodePath("../ServerCrooked"))
	server.set("level_mark", NodePath("../ServerLevel"))
	server.set("puck_mark", NodePath("../PuckSpot"))
	server.set("puck", NodePath("../Puck"))
	server.set("cord", NodePath("../ExtensionLead/ServerCord"))
	server.transform = crooked
	_spot(server, "UseServer", "server", "server", Vector3(0, 0.29, 0.10), 0.26, 1.9)
	# The pull-out screen: the tray slides, the screen turns up on its hinge.
	var tray := Node3D.new()
	tray.transform = _local(server, "Screen")
	_add(server, tray, "Screen")
	_place(tray, "server_tray", "Tray", Vector3.ZERO)
	var turn := Node3D.new()
	_add(tray, turn, "Hinge")
	var glass: Node3D = _place(turn, "server_screen", "Model", Vector3.ZERO)
	var words: Label3D = _printed(turn, "Text", "BERGFORS G140\nNO ADDRESS",
			_local(glass, "Text_Screen") * Transform3D(Basis.IDENTITY, Vector3(-0.049, 0.0175, 0)), 0.0072,
			_system_font(["Lucida Console", "Consolas"], 400), Color("ffb347"))
	words.shaded = false
	words.visible = false
	_writing(server, "SoldText", "SÅLD", _local(server, "Label_Sold").origin, _local(server, "Label_Sold").basis
			* Basis(Vector3(0, 0, 1), deg_to_rad(9.0)), 0.017, MARKER_BLACK)
	_writing(server, "NoteText", "RÖR EJ   /Birgit", _local(server, "Label_Note").origin, _local(server, "Label_Note").basis
			* Basis(Vector3(0, 0, 1), deg_to_rad(1.5)), 0.0155, PEN_BLUE)
	_writing(server, "TapeText", "fredag", _local(server, "Label_Tape").origin, _local(server, "Label_Tape").basis
			* Basis(Vector3(0, 0, 1), deg_to_rad(-2.0)), 0.0105, PEN_BLUE)
	server.visible = false
	_late_solid("Server", Vector3(0.24, 0.50, 0.58), level.origin + Vector3(0, 0.25, 0), 8.0)

	# As it was delivered: set down just inside the garage door, the buckle to the room.
	var box: Node3D = _place(firm, "server_box", "ServerBox", Vector3(0.42, 0, 2.22), 207.0)
	_spot(box, "PickUp", "shopbox", "server", Vector3(0, 0.30, 0), 0.30, 2.2)
	# It is taller and longer than the shop's boxes: carried low and broadside, against the stomach, so that the owner sees over it to the
	# floor where it goes.
	box.set_meta("carry_offset", Vector3(0.0, -1.15, -0.42))
	box.set_meta("carry_turned", deg_to_rad(90.0))
	box.visible = false
	_late_solid("ServerBox", Vector3(0.28, 0.48, 0.62), Vector3(0.42, 0.24, 2.22), 207.0)

	# The extension lead: out of the last free socket, down behind the bench, across the floor
	# round the stool, and up to the tyres. Two bits of tape where people walk.
	var lead := Node3D.new()
	_add(firm, lead, "ExtensionLead")
	var strip: Node3D = firm.get_node("PowerStrip") as Node3D
	var seat := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(3.0)), Vector3(-0.150 + 0.058 * 3.0, 0, 0.0402))
	var plug: Node3D = _place(lead, "power_plug_white", "Plug", Vector3.ZERO)
	plug.transform = strip.transform * seat
	var cord_white := Color("cfcbbe")
	var block: Node3D = _place(lead, "extension_block", "Block", Vector3(-1.555, 0, -1.075), -141.0)
	var out: Vector3 = plug.transform * _local(plug, "Cable_Out").origin
	var into: Vector3 = block.transform * _local(block, "Cable_In").origin
	var into_dir: Vector3 = block.transform.basis * Vector3(-1, 0, 0)
	_cable(lead, "Lead", [out, out + Vector3(0.002, -0.030, 0.0), Vector3(out.x + 0.010, 0.99, -2.970), Vector3(out.x + 0.016, 0.915, -2.9922),
			Vector3(out.x + 0.014, 0.60, -2.9925), Vector3(out.x + 0.002, 0.12, -2.990), Vector3(out.x - 0.012, 0.012, -2.960),
			Vector3(-0.62, 0.0044, -2.86), Vector3(-0.74, 0.0044, -2.66), Vector3(-1.00, 0.0044, -2.44), Vector3(-1.215, 0.0044, -2.22),
			Vector3(-1.265, 0.0036, -1.95), Vector3(-1.225, 0.0036, -1.68), Vector3(-1.215, 0.0036, -1.45), Vector3(-1.265, 0.0036, -1.27),
			into + into_dir * 0.07 + Vector3(0, -0.008, 0), into], 0.0036, cord_white)
	# This side of where a cable from the bench to the server on the shelf crosses the lead: nobody lays that one over the tape.
	_floor_tape(lead, "Tape1", Vector3(-1.238, 0, -1.76), 6.0, 0.13)
	_floor_tape(lead, "Tape2", Vector3(-1.214, 0, -1.50), -9.0, 0.11)
	# Its own lead, in the back of the server when it stands level.
	var cord := Node3D.new()
	_add(lead, cord, "ServerCord")
	var inlet: Transform3D = level * _local(server, "Cable_Power")
	var iec: Node3D = _place(cord, "iec_plug", "InServer", Vector3.ZERO)
	iec.transform = inlet
	var in_block: Node3D = _place(cord, "power_plug", "InBlock", Vector3.ZERO)
	in_block.transform = block.transform * _local(block, "Socket_2") * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(225.0)), Vector3.ZERO)
	var from: Vector3 = inlet * _local(iec, "Cable_Out").origin
	var to: Vector3 = in_block.transform * _local(in_block, "Cable_Out").origin
	var away: Vector3 = inlet.basis * Vector3(0, 0, 1)
	var side: Vector3 = (in_block.transform.basis * Vector3(0, -1, 0)).normalized()
	_cable(cord, "Cable", [from, from + away * 0.030 + Vector3(0, -0.010, 0), from + away * 0.058 + Vector3(-0.012, -0.085, 0),
			from + away * 0.050 + Vector3(-0.035, -0.42, 0), from + away * 0.060 + Vector3(-0.030, -0.80, -0.01),
			Vector3(from.x - 0.05, 0.05, from.z - 0.10), to + side * 0.07 + Vector3(0, -0.012, 0), to + side * 0.022, to], 0.0036, Color(0.05, 0.05, 0.055))
	cord.visible = false
	# The front of the server is turned away from every light in the room. The hand lamp from
	# the car hangs over it on a nail, in the socket that was left. Cool, so the bench stays
	# the only warm place.
	var lamp: Node3D = _place(lead, "hand_lamp", "HandLamp", Vector3(-1.8, 1.83, -0.02), 90.0)
	var tube := OmniLight3D.new()
	tube.light_color = TUBE_WHITE
	tube.light_energy = 0.12
	tube.omni_range = 1.7
	tube.omni_attenuation = 1.3
	tube.light_size = 0.05
	tube.shadow_enabled = true
	tube.shadow_blur = 1.5
	tube.position = lamp.transform * _local(lamp, "Light").origin + Vector3(0.02, 0, 0)
	_add(lead, tube, "HandLampLight")
	var lamp_plug: Node3D = _place(lead, "power_plug", "LampPlug", Vector3.ZERO)
	lamp_plug.transform = block.transform * _local(block, "Socket_3") * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(45.0)), Vector3.ZERO)
	var lamp_out: Vector3 = lamp.transform * _local(lamp, "Cable_Out").origin
	var lamp_in: Vector3 = lamp_plug.transform * _local(lamp_plug, "Cable_Out").origin
	var lamp_side: Vector3 = (lamp_plug.transform.basis * Vector3(0, -1, 0)).normalized()
	_cable(lead, "LampLead", [lamp_out, lamp_out + Vector3(0, -0.05, 0), Vector3(-1.780, 0.95, 0.00), Vector3(-1.788, 0.30, -0.04),
			Vector3(-1.775, 0.02, -0.12), Vector3(-1.768, 0.0034, -0.28), Vector3(-1.782, 0.0034, -0.60), Vector3(-1.770, 0.0034, -0.90),
			lamp_in + lamp_side * 0.07 + Vector3(0, -0.02, 0), lamp_in + lamp_side * 0.022, lamp_in], 0.0032, Color(0.05, 0.05, 0.055))
	lead.visible = false


func _visitor_things(firm: Node3D) -> void:
	# There was no table left, so he fetched three crates from the van. They stand past the
	# end of Jocke's table, with the side with the network socket toward the room.
	var laptop: Node3D = _device(firm, "laptop", "Laptop", "laptop", PackedStringArray(["eth0"]),
			Vector3(1.405, 0.825, -0.640), 8.0, Vector3(0, 0.34, 0))
	_place(laptop, "crate_stack", "Crates", Vector3(0.012, -0.825, -0.004), -11.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color("a9c4b6")
	glow.light_energy = 0.30
	glow.omni_range = 1.2
	glow.omni_attenuation = 1.3
	glow.light_specular = 0.0
	glow.position = Vector3(0, 0.16, 0.10)
	_add(laptop, glow, "ScreenGlow")
	laptop.visible = false
	_late_solid("Laptop", Vector3(0.42, 0.95, 0.34), Vector3(1.41, 0.475, -0.640), -3.0)

	var micke := Node3D.new()
	# Half turned to the laptop, half to the room and the lamp on the bench.
	var at := Vector3(1.270, 0, -0.095)
	micke.position = at
	micke.rotation_degrees = Vector3(0, 180.0 + 42.0, 0)
	_add(firm, micke, "Micke")
	if ResourceLoader.exists(VISITOR_SCRIPT):
		micke.set_script(load(VISITOR_SCRIPT) as Script)
	if ResourceLoader.exists(VISITOR_MODEL):
		_place(micke, "micke", "Model", Vector3.ZERO)
	else:
		push_warning("Micke's model is not there yet. Build the garage again when it is.")
	_spot(micke, "AskMicke", "micke", "micke", Vector3(0, 1.45, 0), 0.34, 3.0)
	micke.visible = false
	_late_solid("Micke", Vector3(0.55, 1.95, 0.50), at + micke.transform.basis * Vector3(0, 0, 0.08) + Vector3(0, 0.975, 0), 42.0)


func _paper_things(firm: Node3D) -> void:
	# The top of PC-1 is where paper ends up when the bench is full.
	var tower: Node3D = firm.get_node("Pc1") as Node3D
	var toward_room: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var lid: Vector3 = tower.position + Vector3(0, 0.4294, 0)

	var advert: Node3D = _place(firm, "advert", "Advert", lid + toward_room * 0.100, -19.0)
	_spot(advert, "ReadAdvert", "thing", "advert", Vector3(0, 0.02, 0), 0.13)
	var page: Dictionary = _json("res://data/advert.json")
	for entry: Array in [["Ad_Server", "server", 0.076, 0.0056], ["Ad_Freezer", "freezer", 0.076, 0.0050],
			["Ad_Choir", "choir", 0.076, 0.0044], ["Ad_Shovel", "shovel", 0.074, 0.0052], ["Ad_Sled", "sled", 0.074, 0.0050]]:
		var ad: Dictionary = (page.get("ads", {}) as Dictionary).get(entry[1], {}) as Dictionary
		var column: float = entry[2] as float
		var top_left: Transform3D = _local(advert, entry[0] as String)
		_printed(advert, str(entry[1]).capitalize() + "Head", str(ad.get("head", "")), top_left, 0.0056, letter_bold, PRINT_DARK)
		var body: String = " ".join(PackedStringArray(ad.get("lines", []) as Array)).format(
				{"price": _price(int(ad.get("price", 0))).trim_suffix(":-") + " kr"})
		for more: String in [str(ad.get("sign", "")), str(ad.get("phone", ""))]:
			if more != "":
				body += "\n" + more
		_printed(advert, str(entry[1]).capitalize() + "Text", body,
				top_left * Transform3D(Basis.IDENTITY, Vector3(column / 2.0, -0.0076, 0)), entry[3] as float, letter_font, PRINT_DARK, column)
	advert.visible = false

	var pad: Node3D = _place(firm, "invoice_pad", "InvoicePad", lid - toward_room * 0.124 + Vector3(0, 0.0012, 0), -31.0)
	_spot(pad, "WriteInvoice", "thing", "invoicepad", Vector3(0, 0.02, 0), 0.12)
	pad.visible = false

	# The firm's own copy, on a nail beside the ISP's letter.
	var copy: Node3D = _place(firm, "invoice_copy", "InvoiceCopy", Vector3(1.075, 1.622, -3.0), 0.0, Vector3(0, 0, 1.7))
	_spot(copy, "ReadInvoice", "thing", "invoicecopy", Vector3(0, -0.10, 0.01), 0.13, 2.2)
	var invoice: Dictionary = _json("res://data/invoice.json")
	var micke: Dictionary = (invoice.get("customers", {}) as Dictionary).get("micke", {}) as Dictionary
	var written: Array[Array] = [
		["Firm", "", "Text_Firm", 0.0072, 0.0], ["Customer", "\n".join(PackedStringArray((micke.get("address", []) as Array).slice(0, 2))), "Text_Customer", 0.0062, 0.0],
		["Number", "1", "Text_Number", 0.0072, 0.0], ["Date", "", "Text_Date", 0.0066, 0.0],
		["Line", str(micke.get("line", "")), "Text_Line", 0.0060, 0.090],
	]
	for line: Array in written:
		var place: Transform3D = _local(copy, line[2] as String)
		var wide: float = line[4] as float
		_printed(copy, line[0] as String, line[1] as String, place * Transform3D(Basis.IDENTITY, Vector3(wide / 2.0, 0, 0)),
				line[3] as float, hand_font, PEN_BLUE, wide)
	_printed(copy, "Sum", "199", _local(copy, "Text_Sum"), 0.0082, hand_font, PEN_BLUE, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var paid: Label3D = _printed(copy, "Paid", str(invoice.get("stamp", "")), _local(copy, "Text_Paid")
			* Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(14.0)), Vector3.ZERO), 0.019, print_bold, Color("a8392b"), 0.0,
			HORIZONTAL_ALIGNMENT_CENTER)
	paid.visible = false
	copy.visible = false


# ---------------------------------------------------------------------------
# Stage (c), "A firm": what the shop sends, Ingegerd's letter, the copies of the later
# invoices, and the end of the summer tyres as furniture. Hidden until the game shows it,
# as before, with colliders of the same names under Solid.

func _move_things() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	_late_papers(firm)
	_clinic_papers(firm)
	_by_the_door(firm)
	_wall_shelf(firm)
	_tyre_things()


## What the work for the clinic leaves in here. Shown from when Eva has asked for something.
func _clinic_papers(firm: Node3D) -> void:
	# The offer lies where the page from the newspaper did, on top of PC-1, with the drawing of the clinic under it.
	var tower: Node3D = firm.get_node("Pc1") as Node3D
	var toward_room: Vector3 = tower.transform.basis * Vector3(0, 0, -1)
	var lid: Vector3 = tower.position + Vector3(0, 0.4294, 0) + toward_room * 0.085
	var words: Dictionary = _json("res://data/offer.json")
	var offer: Node3D = _place(firm, "paper_sheet", "Offer", lid + Vector3(0, 0.0030, 0), -11.0)
	_spot(offer, "WriteOffer", "thing", "offer", Vector3(0, 0.02, 0), 0.13)
	_place(offer, "paper_sheet", "Drawing", Vector3(0.030, -0.0014, -0.012), 9.0)
	var flat := Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	_printed(offer, "Firm", "", Transform3D(flat, Vector3(-0.080, 0.0010, -0.125)), 0.0120, letter_bold, PRINT_DARK)
	_printed(offer, "Heading", str(words["heading"]), Transform3D(flat, Vector3(-0.080, 0.0010, -0.092)), 0.0098, letter_bold, PRINT_DARK)
	_printed(offer, "Text", "%s\n\n%s\n\n%s\n\n%s" % [words["to"], words["job"], words["price"], words["after_heading"]],
			Transform3D(flat, Vector3(0, 0.0010, -0.074)), 0.0052, letter_font, PRINT_DARK, 0.160)
	offer.visible = false

	# Eva's letter stands where Ingegerd's did. That one is in the folder by now.
	var letter: Node3D = _place(firm, "letter", "EvaLetter", Vector3(-1.600, 0.9048, -2.648), 13.0)
	_spot(letter, "ReadEvaLetter", "thing", "letter_eva", Vector3(0, 0.06, 0), 0.10, 2.0)
	_printed(letter, "Address", "", _local(letter, "Text_Address"), 0.0070, _system_font(["Courier New", "Consolas"], 400), PRINT_DARK)
	letter.visible = false

	# The copies of her two invoices, on the nail outside the others.
	var first: Node3D = firm.get_node("InvoiceCopy") as Node3D
	var printed: Dictionary = _json("res://data/invoice.json").get("clinic", {}) as Dictionary
	for at: int in 2:
		var kind: String = ["visit", "job"][at]
		var copy: Node3D = _place(first, "invoice_copy_more", "Clinic_" + kind, Vector3(0.0004, -0.0010 * float(at), 0.0034 * float(at + 5)), 0.0, Vector3(0, 0, [3.4, -2.6][at]))
		for line: Array in [["Firm", "", "Text_Firm", 0.0072, 0.0], ["Customer", "\n".join(PackedStringArray((printed["address"] as Array).slice(0, 2))), "Text_Customer", 0.0062, 0.0],
				["Number", "", "Text_Number", 0.0072, 0.0], ["Date", "", "Text_Date", 0.0066, 0.0], ["Line", str(printed[kind + "_line"]).get_slice(".", 0).get_slice(",", 0).get_slice(" on {", 0), "Text_Line", 0.0060, 0.090]]:
			var wide: float = line[4] as float
			_printed(copy, line[0] as String, line[1] as String, _local(copy, line[2] as String) * Transform3D(Basis.IDENTITY, Vector3(wide / 2.0, 0, 0)),
					line[3] as float, hand_font, PEN_BLUE, wide)
		_printed(copy, "Sum", "", _local(copy, "Text_Sum"), 0.0082, hand_font, PEN_BLUE, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		var paid: Label3D = _printed(copy, "Paid", str(_json("res://data/invoice.json").get("stamp", "")), _local(copy, "Text_Paid")
				* Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad([11.0, 16.0][at])), Vector3.ZERO), 0.019, print_bold, Color("a8392b"), 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		paid.visible = false
		copy.visible = false


func _late_papers(firm: Node3D) -> void:
	# Ingegerd's letter, read and put back in its envelope, stood on the job list and leant
	# against the thermos.
	var letter: Node3D = _place(firm, "letter", "Letter", Vector3(-1.600, 0.9048, -2.648), 9.0)
	_spot(letter, "ReadLetter", "thing", "ingegerd", Vector3(0, 0.06, 0), 0.10, 2.0)
	_printed(letter, "Address", "Datafirman i garaget\nSkogsvägen 12\n811 60 Sandviken", _local(letter, "Text_Address")
			* Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(1.2)), Vector3.ZERO), 0.0088, hand_font, PEN_BLUE)
	letter.visible = false

	# The copies of the next four invoices, pushed onto the nail over the first.
	var first: Node3D = firm.get_node("InvoiceCopy") as Node3D
	var invoice: Dictionary = _json("res://data/invoice.json")
	var prices: Dictionary = _json("res://data/customers.json").get("customers", {}) as Dictionary
	var turns: Array[float] = [-4.2, 2.1, -1.3, 4.6]
	var customers: Array[String] = ["gittan", "zeb", "tomas", "ingegerd"]
	for i: int in 4:
		var who: Dictionary = (invoice.get("customers", {}) as Dictionary).get(customers[i], {}) as Dictionary
		# Each is a little further out on the nail, and hung a little lower or higher.
		var copy: Node3D = _place(first, "invoice_copy_more", "Copy_%d" % (i + 2), Vector3(0.0006 * float(i % 2), -0.0008 * float(i % 3), 0.0034 * float(i + 1)),
				0.0, Vector3(0, 0, turns[i]))
		var lines: Array[Array] = [
			["Firm", "", "Text_Firm", 0.0072, 0.0],
			["Customer", "\n".join(PackedStringArray((who.get("address", []) as Array).slice(0, 2))), "Text_Customer", 0.0062, 0.0],
			["Number", str(i + 2), "Text_Number", 0.0072, 0.0], ["Date", "", "Text_Date", 0.0066, 0.0],
			["Line", str(who.get("line", "")), "Text_Line", 0.0060, 0.090],
		]
		for line: Array in lines:
			var wide: float = line[4] as float
			_printed(copy, line[0] as String, line[1] as String, _local(copy, line[2] as String)
					* Transform3D(Basis.IDENTITY, Vector3(wide / 2.0, 0, 0)), line[3] as float, hand_font, PEN_BLUE, wide)
		_printed(copy, "Sum", str(int((prices.get(customers[i], {}) as Dictionary).get("price", 0))), _local(copy, "Text_Sum"), 0.0082,
				hand_font, PEN_BLUE, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		var stamp_turn: float = [9.0, 19.0, 12.0, 6.0][i]
		var paid: Label3D = _printed(copy, "Paid", str(invoice.get("stamp", "")), _local(copy, "Text_Paid")
				* Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(stamp_turn)), Vector3(0.004 * float(i) - 0.006, 0.003 * float(i % 3), 0)), 0.019,
				print_bold, Color("a8392b"), 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		paid.visible = false
		copy.visible = false


func _by_the_door(firm: Node3D) -> void:
	# Memory comes in a padded envelope, disks in a box. The driver put the one down on the
	# floor and dropped the other beside it.
	var parts := Node3D.new()
	parts.position = Vector3(-0.92, 0, 2.52)
	parts.rotation_degrees = Vector3(0, 9.0, 0)
	_add(firm, parts, "ShopBoxParts")
	var box: Node3D = _place(parts, "parts_box", "ForDisks", Vector3(-0.115, 0, -0.030), 166.0)
	var envelope: Node3D = _place(parts, "parts_envelope", "ForMemory", Vector3(0.140, 0, -0.060), 199.0)
	for entry: Array in [[box, "2263"], [envelope, "2262"]]:
		var holder: Node3D = entry[0] as Node3D
		var at: Transform3D = _local(holder, "Label_Order")
		_writing(holder, "OrderText", entry[1] as String, at.origin, at.basis * Basis(Vector3(0, 0, 1), deg_to_rad(3.0)), 0.0085, MARKER_BLACK)
	_spot(parts, "OpenBox", "shopbox", "parts", Vector3(0.02, 0.06, -0.03), 0.22, 2.6)
	parts.visible = false
	_late_solid("ShopBoxParts", Vector3(0.24, 0.095, 0.20), parts.transform * Vector3(-0.115, 0.0475, -0.030), 9.0 - 14.0)

	# The wall shelf, flat in its box, stood on end against the garage door.
	var pack: Node3D = _place(firm, "shelf_box", "ShelfBox", Vector3(0.74, 0.004, 2.795), 180.0 - 7.0, Vector3(-9.0, 0, 0))
	_spot(pack, "PickUp", "shopbox", "shelf", Vector3(0, 0.38, 0), 0.30, 2.4)
	var order_at: Transform3D = _local(pack, "Label_Order")
	_writing(pack, "OrderText", "2281", order_at.origin, order_at.basis * Basis(Vector3(0, 0, 1), deg_to_rad(4.0)), 0.0085, MARKER_BLACK)
	pack.set_meta("carry_offset", Vector3(0.0, -0.98, -0.52))
	pack.visible = false
	_late_solid("ShelfBox", Vector3(0.46, 0.70, 0.20), Vector3(0.74, 0.35, 2.86), -7.0)

	# The lamp over the place where parcels are left. SeasonLight sees to it that the
	# globe does not shade the room.
	var room: Node3D = scene_root.get_node("Room") as Node3D
	var cellar: Node3D = _place(room, "door_lamp", "DoorLamp", Vector3(-1.8, 1.95, 2.12), 90.0)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("ffcf9e")
	bulb.light_energy = 0.55
	bulb.light_specular = 0.3
	bulb.omni_range = 3.6
	bulb.omni_attenuation = 0.55
	bulb.light_size = 0.05
	bulb.shadow_enabled = true
	bulb.shadow_blur = 1.6
	bulb.position = _marker(cellar, "Light").origin + Vector3(0.12, -0.03, 0)
	_add(scene_root.get_node("Lights"), bulb, "DoorLampLight")

	# The lamp is weak. This only reaches what has been left there, so that
	# a parcel is a parcel and not a dark lump. The door and the floor do not receive it.
	var light := OmniLight3D.new()
	light.set_script(LitThingsScript)
	light.light_color = Color("c3d0d6")
	light.light_energy = 1.1
	light.omni_range = 3.0
	light.omni_attenuation = 0.9
	light.light_specular = 0.15
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_volumetric_fog_energy = 0.0
	light.position = Vector3(-0.35, 1.75, 0.95)
	var lit: Array[NodePath] = []
	for thing: String in ["ShopBoxRouter", "ShopBoxSwitch", "ServerBox", "ShopBoxParts", "ShelfBox"]:
		lit.append(NodePath("../../Firm/" + thing))
	light.set("things", lit)
	_add(scene_root.get_node("Lights"), light, "ByTheDoorLight")
	# The boxes along the wall stand further from the door than the lamp above reaches.
	var along: OmniLight3D = light.duplicate() as OmniLight3D
	along.light_energy = 1.0
	along.position = Vector3(-0.60, 1.55, 1.55)
	var by_wall: Array[NodePath] = [NodePath("../../Firm/NetBoxes")]
	along.set("things", by_wall)
	_add(scene_root.get_node("Lights"), along, "AlongTheWallLight")


## What it takes to have two networks: a switch that can be told who belongs together, and a
## router that keeps them apart. The new boxes stand hidden in the old ones' places.
## DeviceView.show_model() changes over, and the cables never notice.
func _network_things() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	var switch_v: Node3D = _place(firm.get_node("Switch"), "switch_v", "ModelV", Vector3.ZERO)
	switch_v.visible = false
	# Anywhere on the box but a port. It does something once there is something to set.
	_spot(firm.get_node("Switch"), "UseSwitch", "switch", "switch", Vector3(0, 0.03, 0), 0.17)
	firm.get_node("Switch/UseSwitch").set("enabled", false)
	var r8: Node3D = _place(firm.get_node("Router5"), "router_r8", "ModelR8", Vector3.ZERO)
	var tape: Transform3D = _local(r8, "Label_Tape")
	_writing(r8, "TapeText", "gw  R8", tape.origin, tape.basis * Basis(Vector3(0, 0, 1), deg_to_rad(1.0)), 0.0115, MARKER_BLACK)
	r8.visible = false

	# Too much for the spot inside the door, so the driver put them along the wall, past the
	# snow shovel: the long one first, and the other where it landed.
	var boxes := Node3D.new()
	boxes.position = Vector3(-1.45, 0, 1.70)
	boxes.rotation_degrees = Vector3(0, 90.0, 0)
	_add(firm, boxes, "NetBoxes")
	var long_box: Node3D = _place(boxes, "net_box_switch", "ForSwitch", Vector3(-0.230, 0, 0.005), -5.0)
	var small_box: Node3D = _place(boxes, "net_box_router", "ForRouter", Vector3(0.250, 0, 0.030), 14.0)
	for entry: Array in [[long_box, "2296", 3.0], [small_box, "2297", 5.5]]:
		var holder: Node3D = entry[0] as Node3D
		var at: Transform3D = _local(holder, "Label_Order")
		_writing(holder, "OrderText", entry[1] as String, at.origin, at.basis * Basis(Vector3(0, 0, 1), deg_to_rad(entry[2] as float)), 0.0085, MARKER_BLACK)
	_spot(boxes, "OpenBox", "shopbox", "network", Vector3(0.0, 0.11, 0.0), 0.36, 2.6)
	boxes.visible = false
	_late_solid("NetBoxes", Vector3(0.95, 0.125, 0.36), boxes.transform * Vector3(-0.02, 0.0625, 0.010), 90.0)


## The switch for the ceiling light, beside the garage door, and its pipe to the fitting.
## Hidden until the game calls put_up() on it.
func _night_things() -> void:
	var wall_switch: Node3D = _place(scene_root.get_node("Room"), "wall_switch", "WallSwitch", Vector3(-1.42, 1.10, 3.0), 180.0)
	wall_switch.set_script(WallSwitchScript)
	_spot(wall_switch, "UseLight", "light", "tube", Vector3(0, 0, 0.03), 0.13, 1.9)
	wall_switch.get_node("UseLight").set("enabled", false)
	# What the neon lamp in the rocker throws on its own box and the wall round it.
	var neon := OmniLight3D.new()
	neon.light_color = Color("ff7a34")
	neon.light_energy = 0.014
	neon.omni_range = 0.45
	neon.omni_attenuation = 1.2
	neon.light_specular = 0.0
	neon.position = Vector3(0, -0.014, 0.062)
	_add(wall_switch, neon, "NeonLight")
	wall_switch.visible = false
	# Where the owner stands after coming in at night: just inside the door, the bench ahead.
	_mark(scene_root, "NightStart", Transform3D(Basis(Vector3.UP, deg_to_rad(6.0)), Vector3(-0.30, 0, 2.30)))


## The power cut: the drive outside the door, Jocke's generator on it, its lead to the power
## strip, and the torch. All of it is hidden until the game takes it out.
func _power_cut_things() -> void:
	_drive()
	var generator: Node3D = Node3D.new()
	generator.set_script(GeneratorScript)
	# Outside, always: the exhaust kills people indoors. It points away from the door.
	# Six metres down the drive: the fumes drift in through a door that is closer.
	generator.position = Vector3(-0.95, -0.02, 8.95)
	generator.rotation_degrees = Vector3(0, 180.0 - 8.0, 0)
	_add(scene_root, generator, "Generator")
	var model: Node3D = _place(generator, "generator", "Model", Vector3.ZERO)
	generator.set("door", NodePath("../Room/GarageDoor"))
	generator.set("lead", NodePath("../GeneratorLead"))
	# He runs it on the first of every month, and writes that down.
	var tape: Transform3D = _local(generator, "Label_Tape")
	_writing(generator, "TapeText", "JOCKE  provk. 1/2  1/3  1/4", tape.origin + tape.basis * Vector3(0.088, 0, 0.0004), tape.basis, 0.0135, MARKER_BLACK)
	var cap: Transform3D = _local(generator, "Label_Fuel")
	_writing(generator, "CapText", "ej bensin", cap.origin + Vector3(0, 0.0006, -0.058), cap.basis * Basis(Vector3(0, 0, 1), deg_to_rad(9.0)), 0.013, CHALK)
	_spot(generator, "StartGenerator", "generator", "start", _local(generator, "Start").origin, 0.16, 2.4)
	_spot(generator, "UseOutlet", "generator", "outlet", _local(generator, "Outlet_1").origin.lerp(_local(generator, "Outlet_2").origin, 0.5), 0.14, 2.4)
	for spot: String in ["StartGenerator", "UseOutlet"]:
		generator.get_node(spot).set("enabled", false)
	_smoke(generator, _local(generator, "Exhaust").origin)
	generator.visible = false

	# The outdoor lead: out of the outlet, under the door, along the floor clear of where people
	# walk to the bench. Under the bench sits the plug of the second cord in it, that Jocke put on the power strip:
	# as orange as the lead, in at the bottom with black tape round it. The strip's own is brown and goes up to the wall.
	var lead := Node3D.new()
	_add(scene_root, lead, "GeneratorLead")
	var orange := Color("b5541c")
	var meet := Vector3(-1.39, -0.014, 8.37)
	# In neither outlet it lies on the drive beside the generator.
	var loose := Node3D.new()
	_add(lead, loose, "End_0")
	var lying: Node3D = _place(loose, "power_plug", "Plug", Vector3.ZERO)
	lying.set_meta("hangs", true)
	lying.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(28.0)) * Basis(Vector3.RIGHT, PI * 0.5), meet + Vector3(0.10, 0.0135, 0.075))
	var tail: Vector3 = lying.transform * _local(lying, "Cable_Out").origin
	_cable(loose, "Cable", [tail, tail - lying.transform.basis.y * 0.03 + Vector3(0, -0.004, 0), meet + Vector3(0.012, 0, 0.10), meet], 0.0055, orange)
	for n: int in [1, 2]:
		var end := Node3D.new()
		_add(lead, end, "End_%d" % n)
		var plug: Node3D = _place(end, "power_plug", "Plug", Vector3.ZERO)
		plug.transform = generator.transform * _local(generator, "Outlet_%d" % n)
		var out: Vector3 = plug.transform * _local(plug, "Cable_Out").origin
		var away: Vector3 = plug.transform.basis * Vector3(0, 0, 1)
		var down: Array[Vector3] = [out, out + Vector3(0, -0.045, 0) + away * 0.012, Vector3(out.x - 0.03, 0.05, out.z - 0.07),
				Vector3(out.x - 0.10, -0.014, out.z - 0.16), meet]
		# The second outlet sits over more of the generator: its lead goes out from it before it drops.
		if n == 2:
			down = [out, out + Vector3(0, -0.020, 0) + away * 0.085, Vector3(out.x - 0.03, 0.06, out.z - 0.15),
					Vector3(out.x - 0.10, -0.014, out.z - 0.20), meet]
		_cable(end, "Cable", down, 0.0055, orange)
	var coupling: Node3D = _place(lead, "rubber_coupling", "Coupling", Vector3(-0.700, 0.0248, -1.99), 86.0)
	var into: Vector3 = coupling.transform * _local(coupling, "Lead_In").origin
	var along: Array[Vector3] = [meet, Vector3(-1.52, -0.014, 7.60), Vector3(-1.30, -0.014, 6.55), Vector3(-1.44, -0.014, 5.50),
			Vector3(-1.08, -0.014, 4.45), Vector3(-0.84, -0.010, 3.46), Vector3(-0.822, 0.0085, 3.225), Vector3(-0.82, 0.0062, 3.12), Vector3(-0.90, 0.0055, 2.62),
			Vector3(-0.83, 0.0055, 1.95), Vector3(-0.97, 0.0055, 1.15), Vector3(-0.89, 0.0055, 0.25), Vector3(-1.01, 0.0055, -0.62),
			Vector3(-0.90, 0.0055, -1.32), Vector3(-0.74, 0.0055, -1.68), into + Vector3(-0.004, -0.012, 0.055), into]
	_cable(lead, "Lead", along, 0.0055, orange)
	var strip: Node3D = scene_root.get_node("Firm/PowerStrip") as Node3D
	var second: Vector3 = strip.transform * _local(strip, "Second_In").origin
	var from: Vector3 = coupling.transform * _local(coupling, "Cable_Out").origin
	# Along the wall to where the brace under the bench ends, and down behind the bench there.
	_cable(lead, "StripCord", [second, second + Vector3(0, -0.045, 0), Vector3(-0.800, 1.00, -2.985), Vector3(-0.775, 0.945, -2.9935), Vector3(-0.715, 0.922, -2.9940), Vector3(-0.692, 0.89, -2.9917),
			Vector3(-0.690, 0.45, -2.9917), Vector3(-0.692, 0.06, -2.984), Vector3(-0.695, 0.016, -2.945), Vector3(-0.690, 0.0130, -2.70), Vector3(-0.680, 0.0130, -2.61), Vector3(-0.665, 0.0047, -2.36),
			from + Vector3(0.004, -0.013, -0.060), from], 0.0042, orange)
	# Black tape, round and round by hand: no two turns as thick, as long or as straight.
	for turn: int in 3:
		var round_it := CylinderMesh.new()
		round_it.top_radius = [0.0086, 0.0098, 0.0066][turn]
		round_it.bottom_radius = [0.0094, 0.0084, 0.0060][turn]
		round_it.height = [0.012, 0.015, 0.013][turn]
		round_it.radial_segments = 14
		round_it.rings = 1
		var wound := MeshInstance3D.new()
		wound.mesh = round_it
		wound.material_override = _plain(Color(0.03, 0.03, 0.033), 0.5)
		wound.position = second + Vector3([0.0004, -0.0004, 0.0002][turn], [-0.006, -0.018, -0.031][turn], 0)
		wound.rotation_degrees = Vector3([3.0, -5.0, 4.0][turn], 0, [4.0, -6.0, 7.0][turn])
		_add(lead, wound, "Tape%d" % (turn + 1))
	lead.visible = false

	# He backed it up the drive as far as the length of the planks lets him.
	var trailer := Node3D.new()
	trailer.set_script(TrailerScript)
	trailer.position = Vector3(-0.72, -0.02, 12.60)
	trailer.rotation_degrees = Vector3(0, 180.0 + 5.0, 0)
	_add(scene_root, trailer, "Trailer")
	_place(trailer, "trailer", "Model", Vector3.ZERO)
	_spot(trailer, "UseTrailer", "trailer", "", Vector3(0, 0.95, 0.75), 0.75, 3.4)
	trailer.get_node("UseTrailer").set("enabled", false)
	trailer.visible = false

	# Outside the door when it goes up, and after that beside the generator, out of the way of the cord.
	_mark(scene_root, "JockeMeets", Transform3D(Basis(Vector3.UP, deg_to_rad(180.0 + 12.0)), Vector3(0.86, -0.02, 5.35)))
	# Where the two of them are left standing when it is down, and where that is seen from.
	_mark(scene_root, "AfterRoll", Transform3D(Basis(Vector3.UP, deg_to_rad(180.0 + 14.0)), Vector3(-0.35, 0, 7.05)))
	_mark(scene_root, "RollView", Transform3D(Basis.IDENTITY, Vector3(0.86, 1.18, 8.05)).looking_at(Vector3(-0.72, 0.42, 10.95), Vector3.UP))
	var jocke := Node3D.new()
	jocke.set_script(JockeStandingScript)
	jocke.position = Vector3(0.11, -0.02, 9.10)
	jocke.rotation_degrees = Vector3(0, 180.0 + 16.0, 0)
	_add(scene_root, jocke, "JockeOutside")
	_place(jocke, "jocke_standing", "Model", Vector3.ZERO)
	_spot(jocke, "AskFriend", "friend", "", Vector3(0, 1.25, 0), 0.34, 3.6)
	jocke.visible = false

	# The owner's own phone, put down on the bench on the way in.
	var mobile := Node3D.new()
	mobile.set_script(MobileScript)
	mobile.position = Vector3(-0.34, 0.9012, -2.46)
	mobile.rotation_degrees = Vector3(0, 180.0 + 21.0, 0)  # its top end is away from who reads it
	_add(scene_root, mobile, "Mobile")
	_place(mobile, "mobile", "Model", Vector3.ZERO)
	_spot(mobile, "UsePhone", "phone", "", Vector3(0, 0.02, 0), 0.10, 1.9)
	mobile.get_node("UsePhone").set("enabled", false)
	mobile.visible = false

	_spot(scene_root.get_node("Room/GarageDoor"), "UseDoor", "gate", "", Vector3(0, 1.05, 0.04), 0.55, 2.4)
	_wide_door(scene_root.get_node("Room/GarageDoor/UseDoor"), Vector2(1.18, 0.98))
	scene_root.get_node("Room/GarageDoor/UseDoor").set("enabled", false)
	_spot(scene_root.get_node("Firm/PowerStrip"), "UseStrip", "strip", "", Vector3(0.05, 0, 0.04), 0.16, 2.0)
	scene_root.get_node("Firm/PowerStrip/UseStrip").set("enabled", false)

	# By the corner of the house across the street, against the last of the sky.
	var figure := Node3D.new()
	figure.set_script(FarFigureScript)
	figure.set("door", NodePath("../Room/GarageDoor"))
	figure.position = Vector3(-6.1, -0.08, 26.0)
	figure.rotation_degrees = Vector3(0, 180.0 - 16.0, 0)
	_add(scene_root, figure, "FarFigure")
	_place(figure, "micke", "Model", Vector3.ZERO)
	figure.visible = false

	var torch: Node3D = _place(scene_root, "hand_torch", "Torch", Vector3(0, -1.0, 0))
	torch.set_script(HandTorchScript)
	torch.set("door", NodePath("../Room/GarageDoor"))
	var words: Transform3D = _local(torch, "Label_Tape")
	_writing(torch, "TapeText", "proppskåpet", words.origin, words.basis * Basis(Vector3(0, 0, 1), deg_to_rad(90.0)), 0.0085, MARKER_BLACK)
	var beam := SpotLight3D.new()
	beam.light_color = Color("ffdfae")   # a small bulb on batteries that are not new
	beam.light_energy = 3.4
	beam.spot_range = 11.0
	beam.spot_angle = 37.0
	beam.spot_attenuation = 0.75
	beam.spot_angle_attenuation = 0.5
	beam.light_projector = _torch_pattern()
	beam.shadow_enabled = true
	beam.shadow_blur = 0.6
	beam.light_volumetric_fog_energy = 1.4
	beam.position = _local(torch, "Light").origin
	beam.rotation_degrees = Vector3(0, 180.0, 0)
	_add(torch, beam, "Beam")
	torch.visible = false


## What a cheap reflector throws: a hot middle, a dark ring, a brighter ring, and a weak edge.
func _torch_pattern() -> GradientTexture2D:
	var rings := Gradient.new()
	rings.offsets = PackedFloat32Array([0.0, 0.16, 0.30, 0.42, 0.52, 0.64, 0.80, 1.0])
	var levels: Array[float] = [1.0, 0.88, 0.60, 0.52, 0.58, 0.42, 0.26, 0.0]
	var colours := PackedColorArray()
	for level: float in levels:
		colours.append(Color(level, level, level))
	rings.colors = colours
	var pattern := GradientTexture2D.new()
	pattern.gradient = rings
	pattern.fill = GradientTexture2D.FILL_RADIAL
	pattern.fill_from = Vector2(0.49, 0.51)   # the bulb does not sit quite in the middle
	pattern.fill_to = Vector2(0.99, 0.51)
	pattern.width = 256
	pattern.height = 256
	return pattern


func _smoke(generator: Node3D, at: Vector3) -> void:
	var puff := ParticleProcessMaterial.new()
	puff.direction = Vector3(0, 0.25, -1)
	puff.spread = 9.0
	puff.initial_velocity_min = 0.7
	puff.initial_velocity_max = 1.2
	puff.damping_min = 0.5
	puff.damping_max = 0.9
	puff.gravity = Vector3(0.05, 0.22, 0)
	puff.scale_min = 0.7
	puff.scale_max = 1.3
	puff.angle_min = 0.0
	puff.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.15))
	grow.add_point(Vector2(1, 1.0))
	var growing := CurveTexture.new()
	growing.curve = grow
	puff.scale_curve = growing
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	puff.color_ramp = fading
	var round_edge := Gradient.new()
	round_edge.offsets = PackedFloat32Array([0.0, 1.0])
	round_edge.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = round_edge
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var smoke := StandardMaterial3D.new()
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = Color(0.34, 0.33, 0.32, 0.11)
	smoke.albedo_texture = soft
	smoke.vertex_color_use_as_albedo = true
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.roughness = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	quad.material = smoke
	var particles := GPUParticles3D.new()
	particles.amount = 26
	particles.lifetime = 2.4
	particles.process_material = puff
	particles.draw_pass_1 = quad
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-1.5, -0.6, -4.0), Vector3(3.0, 3.0, 5.0))
	particles.position = at
	_add(generator, particles, "Smoke")
	# A cough of thick black smoke when more is asked of it than it can give.
	var thick: GPUParticles3D = particles.duplicate() as GPUParticles3D
	var dark: StandardMaterial3D = smoke.duplicate() as StandardMaterial3D
	dark.albedo_color = Color(0.09, 0.085, 0.08, 0.34)
	var dark_quad: QuadMesh = quad.duplicate() as QuadMesh
	dark_quad.size = Vector2(0.8, 0.8)
	dark_quad.material = dark
	thick.draw_pass_1 = dark_quad
	thick.amount = 34
	thick.lifetime = 2.8
	thick.one_shot = true
	thick.explosiveness = 0.35
	thick.position = Vector3.ZERO
	_add(particles, thick, "Black")


## What is seen when the garage door is up: the drive, the hedge, the family's car under its
## cover, the street and the house across it (tools/blender/make_outside.py). It is only ever
## seen at night, and it is not there at all while the door is shut.
func _drive() -> void:
	var outside: Node3D = scene_root.get_node("Outside") as Node3D
	var street: Node3D = _place(outside, "outside_street", "OutsideStreet", Vector3.ZERO)
	_only_seen(street, ["StreetNear"])
	# Whoever goes out and turns round sees the garage from the outside (make_garage_front.py).
	_only_seen(_place(street, "garage_front", "GarageFront", Vector3.ZERO), ["DriveFence"])
	_drive_solid()
	# The lamp on that side burns until the power goes. Its glass goes out with the others.
	(street.find_child("StreetLampGlass", true, false) as MeshInstance3D).material_override = (
			outside.find_child("StreetLightHead", true, false) as MeshInstance3D).material_override
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ff9d4a")
	lamp.light_energy = 27.0
	lamp.omni_range = 36.0
	lamp.omni_attenuation = 0.6
	lamp.light_indirect_energy = 0.25  # what it throws in under the ceiling is a hint, no more
	lamp.light_specular = 0.0  # the car stands in the way of what the wet drive would mirror
	lamp.light_cull_mask = 2  # it has no shadow, so it must not reach into the room
	lamp.position = Vector3(8.7, 5.75, 21.8)
	_add(street, lamp, "StreetLampLight")
	street.visible = false
	# Under it, what the torch and the work light bounce off. See _outside().
	_box(outside, "Drive", Vector3(5.4, 0.2, 10.4), Vector3(0.6, -0.19, 8.4), load(MATERIALS + "FloorConcrete.tres") as Material)
	_box(outside, "LawnByDrive", Vector3(9.0, 0.2, 10.4), Vector3(7.8, -0.25, 8.4), _plain(Color("35332c"), 0.95))


## What stops somebody who walks out: the fence, the hedge and the little gate, the house, the car
## and what Jocke brings. Past the trailer there is only the street, and the game says so.
func _drive_solid() -> void:
	var solid := StaticBody3D.new()
	_add(scene_root, solid, "DriveSolid")
	var boxes: Array[Array] = [
		["Fence", Vector3(0.2, 2.0, 12.0), Vector3(-2.36, 1.0, 9.2), 0.0],
		["Front", Vector3(0.6, 2.0, 0.2), Vector3(-2.3, 1.0, 3.1), 0.0],
		["Hedge", Vector3(0.9, 2.0, 10.0), Vector3(4.25, 1.0, 10.2), 0.0],
		["GardenGate", Vector3(0.12, 2.0, 4.0), Vector3(3.62, 1.0, 3.3), 0.0],
		["House", Vector3(2.4, 2.0, 0.2), Vector3(2.9, 1.0, 1.25), 0.0],
		["Car", Vector3(1.80, 1.6, 4.60), Vector3(2.28, 0.8, 10.6), 1.6],
		["Street", Vector3(7.0, 2.0, 0.2), Vector3(1.0, 1.0, 12.1), 0.0],
		["Trailer", Vector3(1.66, 1.4, 2.16), Vector3(-0.72, 0.7, 12.60), 5.0],
		["Generator", Vector3(0.95, 1.0, 0.62), Vector3(-0.95, 0.5, 8.95), -8.0],
	]
	for entry: Array in boxes:
		var shape := BoxShape3D.new()
		shape.size = entry[1] as Vector3
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = entry[2] as Vector3
		collider.rotation_degrees.y = float(entry[3])
		collider.disabled = true  # until the door goes up
		_add(solid, collider, entry[0] as String)


## These models are lit by their own shader and by lamps. They give nothing to the bounced light,
## and only the parts named in `casting` throw shadows.
func _only_seen(model: Node3D, casting: Array[String]) -> void:
	scene_root.set_editable_instance(model, true)  # or the scene forgets what is set here
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.layers = 3  # the second is for the lamp across the street
		mesh.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casting.has(String(mesh.name))
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _wall_shelf(firm: Node3D) -> void:
	# Over the tyres, just high enough to go up while the server still stands on them. The
	# spirit level was right. The drill was not: the left end hangs four millimetres.
	var shelf: Node3D = _place(firm, "server_shelf", "WallShelf", Vector3(-1.8, 1.336, -0.55), 90.0, Vector3(0, 0, 0.65))
	_spot(shelf, "UseShelf", "place", "shelf", Vector3(0, -0.02, 0.36), 0.26, 2.2)
	var stand: Transform3D = _local(shelf, "Server") * Transform3D(Basis(Vector3.UP, deg_to_rad(-1.4)), Vector3.ZERO)
	_mark(shelf, "ServerOnShelf", stand)
	shelf.visible = false
	_late_solid("WallShelf", Vector3(0.64, 0.36, 0.41), Vector3(-1.48, 1.156, -0.55))

	# The server's own lead, the way it runs from up there: down behind the shelf to the same socket.
	var lead: Node3D = firm.get_node("ExtensionLead") as Node3D
	var server: Node3D = firm.get_node("Server") as Node3D
	var low_plug: Node3D = lead.get_node("ServerCord/InBlock") as Node3D
	var cord := Node3D.new()
	_add(lead, cord, "ServerCordShelf")
	var room: Transform3D = shelf.transform * stand
	var inlet: Transform3D = room * _local(server, "Cable_Power")
	var iec: Node3D = _place(cord, "iec_plug", "InServer", Vector3.ZERO)
	iec.transform = inlet
	var in_block: Node3D = _place(cord, "power_plug", "InBlock", Vector3.ZERO)
	in_block.transform = low_plug.transform
	var from: Vector3 = inlet * _local(iec, "Cable_Out").origin
	var to: Vector3 = in_block.transform * _local(in_block, "Cable_Out").origin
	var side: Vector3 = (in_block.transform.basis * Vector3(0, -1, 0)).normalized()
	_cable(cord, "Cable", [from, from + Vector3(-0.007, -0.016, 0.0), Vector3(-1.784, from.y - 0.10, from.z - 0.004), Vector3(-1.778, 1.30, from.z - 0.012),
			Vector3(-1.782, 0.95, from.z - 0.030), Vector3(-1.776, 0.50, from.z - 0.018), Vector3(-1.768, 0.12, from.z - 0.080),
			Vector3(-1.715, 0.006, from.z - 0.200), to + side * 0.075 + Vector3(0, -0.012, 0), to + side * 0.022, to], 0.0036, Color(0.05, 0.05, 0.055))
	cord.visible = false
	server.set("shelf_mark", NodePath("../WallShelf/ServerOnShelf"))
	server.set("shelf_cord", NodePath("../ExtensionLead/ServerCordShelf"))
	server.set("solid", NodePath("../../Solid/Server"))


## The server with two network ports. The shelf holds one, and the tyres may still be there, so it has the floor by the wall
## on the door's side of them, past the paint tin. Its back is turned a little to the room, as with everything here that
## somebody puts cables in, and its front looks toward the door.
func _second_server() -> void:
	var firm: Node3D = scene_root.get_node("Firm") as Node3D
	var thick: float = 0.022
	var server: Node3D = _device(firm, "g240", "Server2", "server2", PackedStringArray(["eth0", "eth1"]), Vector3(-1.530, thick, 0.800), -20.0, Vector3(0, 0.50, 0))
	server.set_script(Server2ViewScript)
	server.set("device_id", "server2")
	server.set("port_names", PackedStringArray(["eth0", "eth1"]))
	server.set("flag_offset", Vector3(0, 0.50, 0))
	server.set("lead", NodePath("../Server2Lead"))
	server.set("solid", NodePath("../../Solid/Server2"))
	# The front is on +Z, and the two sockets are in the back at z -0.30. Server2View makes it answer on the case and nowhere beside it.
	_spot(server, "UseServer", "server", "server2", Vector3(0, 0.26, 0.14), 0.24, 2.5)
	# The floor is wet in the spring. Two ends of the bench's top keep it off, one a little longer than the other.
	var wood: Material = load(MATERIALS + "Chipboard.tres") as Material
	for entry: Array in [["Offcut1", Vector3(0.292, thick, 0.094), Vector3(0.012, -thick / 2.0, 0.238), 1.8], ["Offcut2", Vector3(0.258, thick, 0.108), Vector3(-0.004, -thick / 2.0, -0.242), -3.1]]:
		var piece: MeshInstance3D = _box(server, entry[0] as String, entry[1] as Vector3, entry[2] as Vector3, wood)
		piece.rotation_degrees = Vector3(0, entry[3] as float, 0)
	# The lamp over the workbench does not reach round to its back, and that is where the sockets are. This is what the wall and the floor
	# there throw back, a little more than they do. It comes and goes with the server.
	var back := OmniLight3D.new()
	back.light_color = TUBE_WHITE
	back.light_energy = 0.30
	back.light_specular = 0.4
	back.omni_range = 1.5
	back.omni_attenuation = 1.0
	back.light_volumetric_fog_energy = 0.0
	back.position = Vector3(-0.10, 0.62, -0.95)
	_add(server, back, "BackLight")
	server.visible = false
	_late_solid("Server2", Vector3(0.24, 0.46, 0.65), server.transform * Vector3(0, 0.21, 0.01), -20.0)

	# Its lead: the socket that is left in the block on the floor, then along the foot of the wall behind the tyres, where
	# nobody walks. The hand lamp's lead lies there too, a finger further out.
	var lead := Node3D.new()
	_add(firm, lead, "Server2Lead")
	var block: Node3D = firm.get_node("ExtensionLead/Block") as Node3D
	var plug: Node3D = _place(lead, "power_plug", "InBlock", Vector3.ZERO)
	plug.transform = block.transform * _local(block, "Socket_1") * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(45.0)), Vector3.ZERO)
	var iec: Node3D = _place(lead, "iec_plug", "InServer", Vector3.ZERO)
	iec.transform = server.transform * _local(server, "Cable_Power")
	var from: Vector3 = plug.transform * _local(plug, "Cable_Out").origin
	var side: Vector3 = (plug.transform.basis * Vector3(0, -1, 0)).normalized()
	var to: Vector3 = iec.transform * _local(iec, "Cable_Out").origin
	var away: Vector3 = iec.transform.basis * Vector3(0, 0, 1)
	_cable(lead, "Cable", [from, from + side * 0.022, from + side * 0.070 + Vector3(0, -0.012, 0), Vector3(-1.700, 0.0040, -1.132), Vector3(-1.770, 0.0040, -1.105), Vector3(-1.7890, 0.0040, -1.030), Vector3(-1.7935, 0.0040, -0.90),
			Vector3(-1.7935, 0.0040, -0.60), Vector3(-1.7935, 0.0040, -0.15), Vector3(-1.7910, 0.0040, 0.06), Vector3(-1.760, 0.0040, 0.215), Vector3(-1.660, 0.0040, 0.310), Vector3(-1.530, 0.0045, 0.352),
			to + away * 0.062 + Vector3(-0.036, -0.330, 0), to + away * 0.050 + Vector3(-0.014, -0.110, 0), to + away * 0.022 + Vector3(-0.002, -0.014, 0), to], 0.0036, Color(0.05, 0.05, 0.055))
	lead.visible = false


func _tyre_things() -> void:
	var family: Node3D = scene_root.get_node("Family") as Node3D
	var stack: Node3D = family.get_node("TyreStack") as Node3D
	# What the floor looks like where they stood every winter.
	var marks := MeshInstance3D.new()
	var square := PlaneMesh.new()
	square.size = Vector2(1.0, 1.0)
	marks.mesh = square
	var stain := ShaderMaterial.new()
	stain.shader = load(MATERIALS + "shaders/tyre_marks.gdshader") as Shader
	marks.material_override = stain
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.position = TYRES_AT + Vector3(0, 0.0008, 0)
	_add(family, marks, "TyreMarks")
	marks.visible = false

	# The family's note, taped to the top tyre on the side toward the room. It goes with them.
	var top: Node3D = stack.get_node("TyreVF") as Node3D
	var toward := Basis(Vector3.UP, deg_to_rad(74.0))
	var note: Node3D = _place(stack, "tyre_note", "TyreNote", top.position + toward * Vector3(0, 0, 0.175) + Vector3(0, 0.2005, 0), 74.0)
	_spot(note, "ReadNote", "thing", "tyrenote", Vector3(0, 0.01, 0.075), 0.14, 2.2)
	var lines: PackedStringArray = ["We need the tyres", "by Saturday. All four.", "The car, you", "remember it.", "/ M"]
	var leans: Array[float] = [1.2, 0.3, 1.0, -0.6, 2.5]
	for i: int in lines.size():
		var at: Transform3D = _local(note, "Line_%d" % (i + 1))
		var label: Label3D = _printed(note, "Line%d" % (i + 1), lines[i], at * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(leans[i])), Vector3.ZERO),
				0.0215, hand_font, MARKER_BLACK)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.visible = false
