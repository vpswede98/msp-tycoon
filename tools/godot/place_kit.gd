extends SceneTree
## What the scripts that build the customers' places and the premises have in common: putting models,
## devices, monitors, labels, cables, lamps and solid things into a scene. See build_clinic.gd and
## build_office.gd.

## The cases the cables go round, by model, with the numbers of the scripts in tools/blender. The front is where
## the sockets are. The aerials and what sticks out for the power are not part of it.
const CASES: Dictionary[String, AABB] = {
	"switch": AABB(Vector3(-0.2415, 0, -0.101), Vector3(0.483, 0.0478, 0.202)),     # with the ears for the rack
	"switch_v": AABB(Vector3(-0.220, 0, -0.100), Vector3(0.440, 0.0474, 0.200)),
	"router5": AABB(Vector3(-0.1015, 0, -0.0715), Vector3(0.203, 0.0403, 0.143)),
	"router_r8": AABB(Vector3(-0.137, 0, -0.083), Vector3(0.240, 0.0471, 0.154)),
	"router_w4": AABB(Vector3(-0.0945, 0, -0.0625), Vector3(0.189, 0.0360, 0.125)),
	"k24": AABB(Vector3(-0.241, 0, -0.185), Vector3(0.482, 0.048, 0.285)),            # deeper behind its marks than in front of them
	"switch8": AABB(Vector3(-0.0803, 0, -0.050), Vector3(0.1606, 0.0285, 0.100)),
	"switch8v": AABB(Vector3(-0.115, 0, -0.065), Vector3(0.230, 0.0400, 0.130)),
	"tower": AABB(Vector3(-0.0945, 0, -0.2273), Vector3(0.189, 0.429, 0.4516)),
}
const MODELS := "res://assets/models/"
const MATERIALS := "res://game/materials/"
const CableRunScript := preload("res://game/cables/cable_run.gd")
const MonitorScreenScript := preload("res://game/devices/monitor_screen.gd")
const DeviceViewScript := preload("res://game/devices/device_view.gd")
const InteractableScript := preload("res://game/interact/interactable.gd")

const MARKER_BLACK := Color("1b1a18")
const PRINT_DARK := Color("2a2a29")
const PEN_BLUE := Color("27324f")
const PEN_RED := Color("9c3a2e")
const LEAD_BLACK := Color(0.05, 0.05, 0.055)
const LEAD_GREY := Color(0.16, 0.16, 0.17)
const LEAD_WHITE := Color("cfcbbe")
const LEAD_BEIGE := Color(0.62, 0.60, 0.54)
## What fits in a socket at the back of a computer or a screen.
const PLUG_FOR: Dictionary[String, String] = {"Cable_Vga": "vga_plug", "Cable_Kbd": "ps2_plug_keyboard", "Cable_Mouse": "ps2_plug_mouse",
	"Cable_Power": "iec_plug", "Cable_Printer": "printer_plug"}
const ROUTER_PORTS: Array[String] = ["wan", "lan1", "lan2", "lan3", "lan4"]

var scene_root: Node3D
var hand_font: SystemFont
var print_font: SystemFont
var print_bold: SystemFont
var letter_font: SystemFont
var mono_font: SystemFont
var _missing: PackedStringArray = PackedStringArray()


func _begin(root_name: String) -> void:
	scene_root = Node3D.new()
	scene_root.name = root_name
	hand_font = _system_font(["Ink Free", "Segoe Print"], 400)
	print_font = _system_font(["Tahoma", "Verdana"], 400)
	print_bold = _system_font(["Tahoma", "Verdana"], 700)
	letter_font = _system_font(["Times New Roman", "Georgia"], 400)
	mono_font = _system_font(["Lucida Console", "Consolas"], 400)


func _system_font(names: Array[String], weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(names)
	font.font_weight = weight
	font.generate_mipmaps = true  # small print goes grey at a distance instead of breaking up
	return font


func _quiet(thing: Node) -> void:
	for part: Node in [thing] + thing.find_children("*", "GeometryInstance3D", true, false):
		if part is GeometryInstance3D:
			(part as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if thing.scene_file_path != "":
		scene_root.set_editable_instance(thing, true)
	for inner: Node in thing.find_children("*", "Node3D", true, false):
		if inner.scene_file_path != "" and inner.owner == scene_root:
			scene_root.set_editable_instance(inner, true)


func _count(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count(child)
	return total


func _group(group_name: String) -> Node3D:
	var node := Node3D.new()
	_add(scene_root, node, group_name)
	return node


func _in(group_name: String) -> Node3D:
	return scene_root.get_node(group_name) as Node3D


func _add(parent: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = scene_root


func _material(material_name: String, fallback: Color = Color("a9a9a4")) -> Material:
	var path: String = MATERIALS + material_name + ".tres"
	if ResourceLoader.exists(path):
		return load(path) as Material
	return _plain(fallback)


func _plain(colour: Color, roughness: float = 0.8, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = emission
	return material


func _box(parent: Node, box_name: String, size: Vector3, centre: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	_add(parent, instance, box_name)
	return instance


## A box from its lowest to its highest corner. Walls are easier to read that way.
func _span(parent: Node, box_name: String, low: Vector3, high: Vector3, material: Material) -> MeshInstance3D:
	return _box(parent, box_name, high - low, (low + high) * 0.5, material)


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


## A model that may not have been made yet: then a grey block of its size stands there.
## `middle` is where the block's centre is, relative to the model's origin.
func _thing(parent: Node, file: String, node_name: String, at: Vector3, yaw: float, size: Vector3,
		middle: Vector3 = Vector3.INF, tilt: Vector3 = Vector3.ZERO) -> Node3D:
	if ResourceLoader.exists(MODELS + file + ".glb"):
		return _place(parent, file, node_name, at, yaw, tilt)
	_missing.append(file)
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees = Vector3(tilt.x, yaw, tilt.z)
	_add(parent, holder, node_name)
	_box(holder, "Grey", size, Vector3(0, size.y * 0.5, 0) if middle == Vector3.INF else middle, _plain(Color("a7a8a4")))
	return holder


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


func _numbers(count: int) -> PackedStringArray:
	var ports := PackedStringArray()
	for number: int in range(1, count + 1):
		ports.append(str(number))
	return ports


## A point the player can look at and click.
func _spot(parent: Node, spot_name: String, kind: String, target: String, at: Vector3, radius: float, reach: float = 1.6) -> Node3D:
	var spot := Node3D.new()
	spot.set_script(InteractableScript)
	spot.set("kind", kind)
	spot.set("target", target)
	spot.set("radius", radius)
	spot.set("reach", reach)
	spot.position = at
	_add(parent, spot, spot_name)
	return spot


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


## A named point inside a placed model, relative to `above` (the room when it is left out).
func _marker(instance: Node3D, marker_name: String, above: Node = null) -> Transform3D:
	var stop: Node = scene_root if above == null else above
	var node: Node3D = instance.find_child(marker_name, true, false) as Node3D
	if node == null:
		push_error("No marker %s in %s" % [marker_name, instance.name])
		return Transform3D.IDENTITY
	var xform: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up != null and up != stop:
		if up is Node3D:
			xform = (up as Node3D).transform * xform
		up = up.get_parent()
	return xform.orthonormalized()


func _has(instance: Node3D, marker_name: String) -> bool:
	return instance.find_child(marker_name, true, false) != null


func _cable(parent: Node, cable_name: String, points: Array[Vector3], radius: float, colour: Color) -> void:
	var cable: MeshInstance3D = CableRunScript.new() as MeshInstance3D
	cable.set("points", _on_the_floor(points, radius))
	cable.set("radius", radius)
	cable.set("colour", colour)
	_add(parent, cable, cable_name)


var _on_the_next_lead: Array[Node3D] = []


## The plug on the end of a lead, in the socket at a marker of a screen or a computer. Returns where the lead leaves it: +Z is
## away from the socket.
func _plug_at(parent: Node, instance: Node3D, socket: String, plug_name: String) -> Transform3D:
	# In the frame of what the plug is put under, which need not stand at the room's own zero.
	var seat: Transform3D = _marker(instance, socket, parent if parent.is_ancestor_of(instance) else null)
	if _is_flat_screen(instance):
		# Its sockets point down.
		seat.basis = seat.basis * Basis(Vector3.RIGHT, PI * 0.5)
	elif socket == "Cable_Vga" and not _is_tube(instance):
		# In a computer that socket stands on end.
		seat.basis = seat.basis * Basis(Vector3.BACK, PI * 0.5)
	elif _is_tube(instance):
		seat.basis = seat.basis * Basis(Vector3.UP, PI)
	return _put_plug(parent, PLUG_FOR[socket], plug_name, seat)


## A plug whose face is at `seat`, with +Z out of the socket.
func _put_plug(parent: Node, file: String, plug_name: String, seat: Transform3D) -> Transform3D:
	var plug: Node3D = _place(parent, file, plug_name, Vector3.ZERO)
	plug.transform = seat.orthonormalized()
	_on_the_next_lead.append(plug)
	return plug.transform * _marker(plug, "Cable_Out", plug)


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


## The same place, but the lead leaves it on the other side than its front, or downward.
func _backward(at: Transform3D) -> Transform3D:
	return Transform3D(at.basis * Basis(Vector3.UP, PI), at.origin)


func _downward(at: Transform3D) -> Transform3D:
	return Transform3D(at.basis * Basis(Vector3.RIGHT, PI * 0.5), at.origin)


func _is_flat_screen(instance: Node3D) -> bool:
	return _file_of(instance) == "monitor"


func _is_tube(instance: Node3D) -> bool:
	return _file_of(instance) == "crt_monitor"


func _file_of(instance: Node3D) -> String:
	var model: Node = instance if instance.scene_file_path != "" else instance.get_node("Model")
	return model.scene_file_path.get_file().get_basename()


## A lead between two plugs or holes, each with its +Z the way the lead leaves it. In between it goes through `via`. `lies` is
## the height of what it lies on: it does not dip into that.
func _lead(parent: Node, lead_name: String, from: Transform3D, via: Array, to: Transform3D, radius: float, colour: Color,
		lies: float = 0.0, straight: float = 0.016) -> void:
	var stops: Array[Vector3] = [from.origin]
	if straight > 0.0:
		stops.append(from.origin + from.basis.z.normalized() * straight)
	stops.append_array(via)
	if straight > 0.0:
		stops.append(to.origin + to.basis.z.normalized() * straight)
	stops.append(to.origin)
	var run: MeshInstance3D = _add_run(parent, lead_name, _bent(stops, radius, lies), radius, colour)
	# Its plugs belong to it: where a lead is shown or hidden, they go with it.
	for plug: Node3D in _on_the_next_lead:
		plug.owner = null
		plug.get_parent().remove_child(plug)
		run.add_child(plug)
		plug.owner = scene_root
	_on_the_next_lead.clear()


func _add_run(parent: Node, lead_name: String, points: PackedVector3Array, radius: float, colour: Color) -> MeshInstance3D:
	var cable: MeshInstance3D = CableRunScript.new() as MeshInstance3D
	cable.set("points", points)
	cable.set("radius", radius)
	cable.set("colour", colour)
	_add(parent, cable, lead_name)
	return cable


## A curve through these points that never swings out where a short piece meets a long one, with a point every two centimetres.
func _bent(stops: Array[Vector3], radius: float, lies: float) -> PackedVector3Array:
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
			# Only what comes from above it is held up. A lead that goes down through a hole goes on.
			if minf(b.y, c.y) >= lies - 0.001:
				at.y = maxf(at.y, lies + radius + 0.0004)
			out.append(at)
	out[out.size() - 1] = stops[last]
	return out


## A place where a cable goes through something: a ring, a gland or a rosette, with its +Z along `way`. `at` is where the
## model's origin goes. Returns the middle of its hole, +Z the same way.
func _hole(parent: Node, file: String, hole_name: String, at: Vector3, way: Vector3, which: int = 0) -> Transform3D:
	var z: Vector3 = way.normalized()
	var x: Vector3 = (Vector3.UP if absf(z.y) < 0.8 else Vector3.BACK).cross(z).normalized()
	var ring: Node3D = _place(parent, file, hole_name, at)
	ring.transform = Transform3D(Basis(x, z.cross(x), z), at)
	return ring.transform * _marker(ring, str(ring.find_children("Bore_*", "Node3D", true, false)[which].name), ring)


## A lead that comes down to the floor lies on it. Its curve would dip under between two points.
func _on_the_floor(points: Array[Vector3], radius: float) -> PackedVector3Array:
	var lying := PackedVector3Array()
	var last: int = points.size() - 1
	for i: int in last:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[i]
		var c: Vector3 = points[i + 1]
		var d: Vector3 = points[mini(i + 2, last)]
		var steps: int = maxi(1, int(b.distance_to(c) / 0.03)) if minf(b.y, c.y) < 0.05 else 1
		for k: int in steps:
			var at: Vector3 = b.cubic_interpolate(c, a, d, float(k) / float(steps))
			lying.append(Vector3(at.x, maxf(at.y, radius + 0.0005), at.z))
	lying.append(points[last])
	return lying


## Dust on top of a device. `top` is the middle of its lid, `size` its width and depth.
func _dust(on: Node3D, top: Vector3, size: Vector2, amount: float, heel: float, fingers: float, turn: float) -> void:
	var quad := PlaneMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = load(MATERIALS + "shaders/clinic_dust.gdshader") as Shader
	for entry: Array in [["size", size], ["amount", amount], ["heel", heel], ["fingers", fingers], ["seed", turn]]:
		material.set_shader_parameter(entry[0] as String, entry[1])
	var layer := MeshInstance3D.new()
	layer.mesh = quad
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.position = top
	_add(on, layer, "Dust")


func _label(parent: Node, label_name: String, text: String, at: Transform3D, em: float, font: Font, colour: Color,
		column: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT, top: bool = true) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 64
	label.pixel_size = em / 64.0
	label.modulate = colour
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.horizontal_alignment = align as HorizontalAlignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if top else VERTICAL_ALIGNMENT_CENTER
	if column > 0.0:
		label.width = column / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if align == HORIZONTAL_ALIGNMENT_LEFT:
			at = at * Transform3D(Basis.IDENTITY, Vector3(-column / 2.0, 0, 0))
	label.transform = at
	_add(parent, label, label_name)
	return label


## Words on something round: they follow it, where a flat label stands out in the air at both ends. `axis` is on the axis of the
## thing at the height of the middle of the words, and its z looks out through them. `slope`: how many degrees the side leans in.
func _label_round(parent: Node, label_name: String, text: String, axis: Transform3D, radius: float, em: float, font: Font, colour: Color,
		slope: float = 0.0, lean: float = 0.0) -> MeshInstance3D:
	var words := TextMesh.new()
	words.text = text
	words.font = font
	words.font_size = 64
	words.pixel_size = em / 64.0
	words.depth = 0.0
	words.curve_step = 2.0
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var arrays: Array = words.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var side: float = deg_to_rad(slope)
	for i: int in points.size():
		var flat: Vector3 = Basis(Vector3(0, 0, 1), deg_to_rad(lean)) * points[i]
		var turn: float = flat.x / radius
		var out: float = radius + 0.0004 - flat.y * sin(side)
		points[i] = Vector3(sin(turn) * out, flat.y * cos(side), cos(turn) * out)
		normals[i] = Vector3(sin(turn) * cos(side), sin(side), cos(turn) * cos(side))
	var bent: Array = []
	bent.resize(Mesh.ARRAY_MAX)
	bent[Mesh.ARRAY_VERTEX] = points
	bent[Mesh.ARRAY_NORMAL] = normals
	bent[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bent)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = colour
	ink.roughness = 0.85
	mesh.surface_set_material(0, ink)
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.transform = axis
	_add(parent, made, label_name)
	return made


func _hand(parent: Node, label_name: String, text: String, at: Transform3D, em: float, colour: Color, lean: float = 0.0) -> Label3D:
	return _label(parent, label_name, text, at * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(lean)), Vector3.ZERO), em, hand_font, colour,
			0.0, HORIZONTAL_ALIGNMENT_CENTER, false)


func _at(x: float, y: float, z: float, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))


## Something that plugs into a power strip, with its lead. `socket` counts from the rocker, 0 to 5.
func _powered(parent: Node3D, strip: Node3D, socket: int, variant: String, lean: float, via: Array[Vector3], to: Vector3,
		colour: Color, lead_name: String) -> void:
	var seat := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(lean)), Vector3(-0.150 + 0.058 * float(socket), 0, 0.0402))
	var adapter: Node3D = _place(parent, "power_adapter_" + variant, lead_name + "Adapter", Vector3.ZERO)
	adapter.transform = strip.transform * seat
	var out: Vector3 = _marker(adapter, "Cable_Out").origin
	var points: Array[Vector3] = [out, out + strip.transform.basis * Vector3(0, -0.018, 0)]
	points.append_array(via)
	points.append(to)
	_cable(parent, lead_name, points, 0.0019, colour)


func _omni(light_name: String, at: Vector3, colour: Color, energy: float, reach: float, shadow: bool, size: float = 0.14) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.1
	light.light_size = size
	light.shadow_enabled = shadow
	light.shadow_blur = 1.6
	light.position = at
	_add(_in("Lights"), light, light_name)
	return light


func _solid(solid: Node, solid_name: String, size: Vector3, centre: Vector3, yaw: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = centre
	collider.rotation_degrees = Vector3(0, yaw, 0)
	_add(solid, collider, solid_name)
