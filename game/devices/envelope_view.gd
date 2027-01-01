class_name EnvelopeView
extends Node3D
## An envelope: the side with the address is its own +Z, +Y is up, and the flap is hinged along the upper edge and lies over the back. What is in it stands between
## the two sides and can be drawn up out of it. The flap is bent by its fold and has a thickness, and the gum on it is dried and shines. It shows what it is told and
## decides nothing.

const DEEP := 0.0016                 ## between the two sides, metres
const OPEN := deg_to_rad(193.0)      ## leaning away from whoever has its back before them, so that what is in it comes out in front of it
const GAPES := 0.0048               ## and the back stands out so much then
const FLAP_DEEP := 0.42              ## how far down the flap reaches, of the height
const GUM := 0.0125                  ## how wide the gum is, along the edge of the flap, metres
const GUM_IN := 0.0032               ## and how far in from the edge it begins
const CURL := 0.0042                 ## a flap that has been folded does not lie quite flat: how far its tip stands out
const THICK := 0.0005
const STEPS := 26

var envelope_size := Vector2(0.229, 0.162)
var colour := Color("e9e4d4")
var inside := Color("d8d3c4")
var front: Control
var back: Control
var opened: float = 0.0:
	set(value):
		opened = clampf(value, 0.0, 1.0)
		if _flap != null:
			_flap.rotation.x = OPEN * opened
			_behind.position.z = -DEEP * 0.5 - GAPES * opened

var _behind: Node3D
var _flap: Node3D


static func make(size: Vector2, its_front: Control, its_back: Control, its_colour: Color) -> EnvelopeView:
	var view := EnvelopeView.new()
	view.envelope_size = size
	view.front = its_front
	view.back = its_back
	view.colour = its_colour
	view.inside = its_colour.darkened(0.12)
	return view


func _ready() -> void:
	var address := DrawnPaper.make(envelope_size, front, null, false, colour)
	address.name = "Front"
	address.bow = 0.0012
	add_child(address)
	address.position.z = DEEP * 0.5
	var behind := DrawnPaper.make(envelope_size, back, null, false, colour)
	behind.name = "Back"
	behind.bow = 0.0003
	add_child(behind)
	behind.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -DEEP * 0.5))
	_behind = behind
	_flap = Node3D.new()
	_flap.name = "Flap"
	_flap.position = Vector3(0, envelope_size.y * 0.5 - 0.0004, -DEEP * 0.5 - 0.0013)
	add_child(_flap)
	for part_name: String in ["Outside", "Inside", "Edge", "Gum"]:
		var part := MeshInstance3D.new()
		part.name = part_name
		part.mesh = _flap_mesh(part_name)
		part.material_override = _material(part_name)
		_flap.add_child(part)
	# Inside it is dark a little way down, and the lining is seen over the edge of the back.
	var throat := MeshInstance3D.new()
	throat.name = "Throat"
	var plate := QuadMesh.new()
	plate.size = Vector2(envelope_size.x - 0.006, envelope_size.y * 0.5)
	throat.mesh = plate
	throat.material_override = _material("Inside")
	throat.position = Vector3(0, envelope_size.y * 0.25 - 0.0012, DEEP * 0.5 - 0.0005)
	throat.rotation.y = PI
	add_child(throat)
	opened = opened


func _material(part_name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = {"Outside": colour.darkened(0.02), "Inside": inside, "Edge": colour.lightened(0.25), "Gum": inside.lerp(Color("c2b083"), 0.30)}[part_name]
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if part_name == "Edge" else BaseMaterial3D.CULL_BACK
	material.roughness = 0.30 if part_name == "Gum" else 0.9
	material.metallic_specular = 0.5 if part_name == "Gum" else 0.25
	if part_name != "Edge":
		DrawnPaper.give_fibres(material, 0.22 if part_name == "Gum" else 0.12)
	return material


## The edge of the flap at `u`, 0 at the one end of the fold and 1 at the other: blunt corners, rounded as a die cuts them.
func _edge(u: float) -> Vector2:
	var wide: float = envelope_size.x * 0.5
	var down: float = envelope_size.y * FLAP_DEEP
	var side: float = absf(u * 2.0 - 1.0)
	var deep: float = clampf((1.0 - side) / 0.70, 0.0, 1.0)
	# A straight side that is rounded into the straight tip, and a short round shoulder at the fold.
	var soft: float = 1.0 - pow(1.0 - deep, 1.0) if deep < 0.86 else 0.86 + 0.14 * sin((deep - 0.86) / 0.14 * PI * 0.5) * 0.93
	return Vector2(signf(u - 0.5) * wide * side, -down * (soft + 0.05 * minf(deep * 9.0, 1.0) * (1.0 - deep)))


## Strips from the fold down to the edge. The paper is dark right at the fold, where it is bent, and the light catches just past it.
func _flap_mesh(part_name: String) -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	var rows: Array[float] = [0.0, 0.014, 0.05, 0.25, 0.5, 0.75, 1.0]
	var columns: Array = []
	for i: int in STEPS + 1:
		var u: float = float(i) / float(STEPS)
		var edge: Vector2 = _edge(u)
		var column: Array = []
		if part_name == "Gum":
			# Brushed on by a machine and dried: its inner edge wavers a little.
			var long: float = maxf(absf(edge.y), 0.0001)
			for down: float in [maxf(long - GUM - GUM_IN + luck.randf_range(-0.0008, 0.0008), 0.0), maxf(long - GUM_IN, 0.0)]:
				column.append([_on_flap(edge.x, -down, 0.00016), Color.WHITE, Vector2(u, down / envelope_size.y)])
		elif part_name == "Edge":
			for back: float in [0.0, -THICK]:
				column.append([_on_flap(edge.x, edge.y, back), Color.WHITE, Vector2(u, back)])
		else:
			for row: float in rows:
				var shade: float = 0.80 if row == 0.0 else 1.05 if row == 0.014 else 1.0
				column.append([_on_flap(edge.x, edge.y * row, -THICK if part_name == "Outside" else 0.0), Color(shade, shade, shade), Vector2(u, -edge.y * row / envelope_size.y)])
		columns.append(column)
	var turned: bool = part_name == "Outside"
	for i: int in STEPS:
		for row: int in (columns[0] as Array).size() - 1:
			var a: Array = columns[i][row]
			var b: Array = columns[i + 1][row]
			var c: Array = columns[i + 1][row + 1]
			var d: Array = columns[i][row + 1]
			for corner: Array in ([b, a, d, b, d, c] if turned else [a, b, c, a, c, d]):
				out.set_color(corner[1] as Color)
				out.set_uv(corner[2] as Vector2)
				out.add_vertex(corner[0] as Vector3)
	out.generate_normals()
	out.generate_tangents()
	return out.commit()


## A point on it: it leaves the fold flat and bends away a little towards its tip.
func _on_flap(x: float, y: float, lift: float) -> Vector3:
	var part: float = -y / (envelope_size.y * FLAP_DEEP)
	return Vector3(x, y, lift - CURL * part * part * (0.75 + 0.25 * cos(x / envelope_size.x * TAU)))
