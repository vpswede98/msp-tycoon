@tool
extends EditorScenePostImport
## Runs on every model in assets/models/ when Godot imports it.
## A surface whose material is called X uses res://game/materials/X.tres if that file
## exists. The colours in the model file are only the fallback.
## Then the pieces of a model get one shadow together: see game/render/joined_shadow.gd.
## And its shapes take less of the graphics card's memory. Every list of points or corners takes at least
## 64 kB there, however short it is, and Godot makes up to twenty of them for one small piece.

const MATERIAL_DIR := "res://game/materials/"
## These were made without the game's materials and look right with the colours in their own files.
const OWN_COLOURS: PackedStringArray = ["birgitta", "carpet_strip", "child_bike", "cupboard_rail", "door_lamp", "eva", "garage_front", "garden_hose",
		"gittan", "jocke_indoors", "leaf_rake", "tool_board", "wall_outlet", "window_sash", "zeb"]
## They breathe. Every part of them gets a shadow of its own kind, because that one does not follow
## each breath: a lamp has nothing to do as long as nothing moves.
const PEOPLE: PackedStringArray = ["agneta", "birgitta", "dragan", "eva", "friend", "gittan", "jocke_indoors", "jocke_standing", "kent_ove", "lineman", "malin", "marita", "marja_sitting", "marja_standing", "micke",
		"pupil", "sawmill_owner", "sawmill_owner_sitting", "sipp_aunt", "sipp_electrician", "sipp_manager", "sipp_nurse", "sixten", "sixten_sitting", "zeb",
		"auction_majvor", "auction_clerk", "auction_jacket", "auction_harbour", "auction_po", "auction_crowd_1", "auction_crowd_2", "auction_crowd_3", "auction_crowd_4",
		"auction_crowd_5", "auction_crowd_6", "auction_crowd_7", "auction_crowd_8"]
## Pieces with fewer triangles than this are drawn as they are, also far away. All the smaller lists of
## corners for that cost more memory than they save work.
const TOO_FEW_TO_SIMPLIFY := 3000
const JoinedShadowScript := preload("res://game/render/joined_shadow.gd")
## Points closer than this are one point in a shadow, in metres.
const SAME := 0.00002
## Small parts that lie in the thing they belong to and never move away from it. They share its shadow.
const FIXED: PackedStringArray = ["Act_", "Led_", "DiskLed", "PowerLed", "Front_", "Notch", "Paint", "KeyPrint", "KeyWorn", "Scratches"]


func _post_import(scene: Node) -> Object:
	if not OWN_COLOURS.has(_model()):
		_apply(scene)
	_join(scene)
	_slim(scene, {})
	return scene


func _model() -> String:
	return get_source_file().get_file().get_basename()


func _apply(node: Node) -> void:
	var instance := node as MeshInstance3D
	if instance != null and instance.mesh != null:
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			if material == null:
				continue
			var path: String = MATERIAL_DIR + material.resource_name + ".tres"
			if ResourceLoader.exists(path):
				instance.mesh.surface_set_material(surface, load(path) as Material)
	for child: Node in node.get_children():
		_apply(child)


# ---------------------------------------------------------------------------
# One shadow for each thing that moves by itself

func _join(scene: Node) -> void:
	var parts: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		parts.push_front(scene)
	# The parts that share a shadow with the first of them, by who that is.
	var together: Dictionary[MeshInstance3D, Array] = {}
	var body: MeshInstance3D = null
	for node: Node in parts:
		var part := node as MeshInstance3D
		if not _is_fixed(part) and (body == null or part.mesh.get_surface_count() > body.mesh.get_surface_count()):
			body = part
	for node: Node in parts:
		var part := node as MeshInstance3D
		var first: MeshInstance3D = body if body != null and _is_fixed(part) and part.get_parent() in [body, body.get_parent()] else part
		if not together.has(first):
			together[first] = []
		together[first].append(part)
	for first: MeshInstance3D in together:
		_join_these(first, together[first], scene)


func _is_fixed(part: Node) -> bool:
	return Array(FIXED).any(func(start: String) -> bool: return str(part.name).begins_with(start))


func _join_these(first: MeshInstance3D, parts: Array, scene: Node) -> void:
	var sides: Dictionary[bool, Dictionary] = {}  # seen from both sides or not: {"at", "points", "corners"}
	var pieces: int = 0
	var to_first: Transform3D = _place(first, scene).affine_inverse()
	for part: MeshInstance3D in parts:
		var place: Transform3D = to_first * _place(part, scene)
		if part.skin != null or place.basis.determinant() < 0.0:
			return
		for surface: int in part.mesh.get_surface_count():
			var kind: int = _kind(part.mesh.surface_get_material(surface))
			if kind == Kind.OWN or part.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				return
			if kind == Kind.NONE:
				continue
			pieces += 1
			var both: bool = kind == Kind.BOTH_SIDES
			if not sides.has(both):
				sides[both] = {"at": {}, "points": PackedVector3Array(), "corners": PackedInt32Array()}
			_add(sides[both], part.mesh.surface_get_arrays(surface), place)
	if pieces == 0 or (pieces <= sides.size() and not PEOPLE.has(_model())):
		return
	var shadow := Node3D.new()
	shadow.set_script(JoinedShadowScript)
	shadow.name = "JoinedShadow"
	shadow.set("shape", _shape(sides))
	first.add_child(shadow)
	shadow.owner = scene
	var paths: Array[NodePath] = []
	for part: MeshInstance3D in parts:
		paths.append(shadow.get_path_to(part))
	shadow.set("parts", paths)


enum Kind { ONE_SIDE, BOTH_SIDES, NONE, OWN }

## How a material throws its shadow. OWN: it moves or cuts the shape itself, and is left alone.
func _kind(material: Material) -> Kind:
	if material == null:
		return Kind.ONE_SIDE
	var plain := material as BaseMaterial3D
	if plain != null:
		if plain.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			return Kind.NONE
		# This one throws the shadow of what is quite opaque in it.
		if plain.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS and plain.albedo_color.a < 0.98 and plain.albedo_texture == null:
			return Kind.NONE
		if plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.grow or plain.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return Kind.OWN
		match plain.cull_mode:
			BaseMaterial3D.CULL_BACK:
				return Kind.ONE_SIDE
			BaseMaterial3D.CULL_DISABLED:
				return Kind.BOTH_SIDES
		return Kind.OWN
	var shader := material as ShaderMaterial
	if shader == null or shader.shader == null:
		return Kind.OWN
	var code: String = shader.shader.code
	if code.contains("blend_mix") and code.contains("ALPHA =") and not code.contains("depth_prepass_alpha"):
		return Kind.NONE
	for word: String in ["ALPHA", "VERTEX =", "VERTEX +=", "VERTEX.", "discard", "POSITION", "cull_front", "blend_"]:
		if code.contains(word):
			return Kind.OWN
	return Kind.BOTH_SIDES if code.contains("cull_disabled") else Kind.ONE_SIDE


func _place(part: Node3D, scene: Node) -> Transform3D:
	var place := Transform3D.IDENTITY
	var node: Node = part
	while node != null and node != scene:
		if node is Node3D:
			place = (node as Node3D).transform * place
		node = node.get_parent()
	return place


func _add(side: Dictionary, arrays: Array, place: Transform3D) -> void:
	var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(from.size()))
	var at: Dictionary = side["at"]
	var points: PackedVector3Array = side["points"]
	var into: PackedInt32Array = side["corners"]
	var became := PackedInt32Array()
	became.resize(from.size())
	for i: int in from.size():
		var point: Vector3 = place * from[i]
		var key := Vector3i((point / SAME).round())
		if not at.has(key):
			at[key] = points.size()
			points.append(point)
		became[i] = at[key]
	for i: int in range(0, corners.size(), 3):
		var a: int = became[corners[i]]
		var b: int = became[corners[i + 1]]
		var c: int = became[corners[i + 2]]
		if a != b and b != c and c != a:
			into.append_array([a, b, c])
	side["points"] = points
	side["corners"] = into


## Farther away it is drawn with fewer corners, as the model itself.
func _shape(sides: Dictionary[bool, Dictionary]) -> ArrayMesh:
	var shape := ArrayMesh.new()
	for both: bool in sides:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = sides[both]["points"]
		arrays[Mesh.ARRAY_INDEX] = sides[both]["corners"]
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.generate_normals()
		var rough := ImporterMesh.new()
		rough.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
		rough.generate_lods(25.0, 60.0, [])
		var made: Array = rough.get_surface_arrays(0)
		var plain: Array = []
		plain.resize(Mesh.ARRAY_MAX)
		plain[Mesh.ARRAY_VERTEX] = made[Mesh.ARRAY_VERTEX]
		plain[Mesh.ARRAY_INDEX] = made[Mesh.ARRAY_INDEX]
		var fewer: Dictionary = {}
		for i: int in rough.get_surface_lod_count(0) if (made[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= TOO_FEW_TO_SIMPLIFY * 3 else 0:
			fewer[rough.get_surface_lod_size(0, i)] = rough.get_surface_lod_indices(0, i)
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain, [], fewer)
		if both:
			var open := StandardMaterial3D.new()
			open.cull_mode = BaseMaterial3D.CULL_DISABLED
			shape.surface_set_material(shape.get_surface_count() - 1, open)
	return shape


# ---------------------------------------------------------------------------
# Less memory

## The same pieces, without a second copy of their points for shadows and without the lists of corners
## that small pieces have no use for.
func _slim(node: Node, done: Dictionary) -> void:
	var part := node as MeshInstance3D
	var mesh: ArrayMesh = part.mesh as ArrayMesh if part != null else null
	if mesh != null and mesh.get_blend_shape_count() == 0:
		if not done.has(mesh):
			done[mesh] = _slim_mesh(mesh)
		part.mesh = done[mesh]
	for child: Node in node.get_children():
		_slim(child, done)


func _slim_mesh(mesh: ArrayMesh) -> ArrayMesh:
	var slim := ArrayMesh.new()
	slim.resource_name = mesh.resource_name
	slim.lightmap_size_hint = mesh.lightmap_size_hint
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var fewer: Dictionary = {}
		if arrays[Mesh.ARRAY_INDEX] != null and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= TOO_FEW_TO_SIMPLIFY * 3:
			var rough := ImporterMesh.new()
			rough.add_surface(mesh.surface_get_primitive_type(surface), arrays)
			rough.generate_lods(25.0, 60.0, [])
			for i: int in rough.get_surface_lod_count(0):
				fewer[rough.get_surface_lod_size(0, i)] = rough.get_surface_lod_indices(0, i)
		slim.add_surface_from_arrays(mesh.surface_get_primitive_type(surface), arrays, [], fewer,
				mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		slim.surface_set_material(surface, mesh.surface_get_material(surface))
		slim.surface_set_name(surface, mesh.surface_get_name(surface))
	return slim
